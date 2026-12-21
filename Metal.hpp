#include "Shader.hpp"
#include <cstring>
#define RO const
#define RW
#include "Light.inc"
#undef RO
#undef RW
static_assert(sizeof(Job)==52);
struct LightPlan{
 vector<Job> jobs;
 const F* inputs[4];
 F *outputs[10];
 static int dest(Job q){return q.mode<2?q.mode:q.mode==2?3:(q.mode==3?4:7)+q.channel;}
 static int source(Job q){return min(q.mode,3);}
 void add(int mode,int w,int h,float radius,float stretch,float exposure,float weight,float edge,int layer,int channel){
  int step=clamp(int(radius*.26f),1,16);
  jobs.push_back({w,h,(w+step-1)/step,(h+step-1)/step,step,max(1,int(round(radius*stretch/step))),max(1,int(round(radius/step))),mode,channel,layer,exposure,weight,edge});
 }
#ifdef HILO_VALIDATE
 void emulate(){
  for(auto q:jobs){
   F a(q.W*q.H),b(a.size());
   F &out=*outputs[dest(q)];out.resize(q.w*q.h);
   for(int y=0;y<q.H;y++)for(int x=0;x<q.W;x++)reduceLight(inputs[source(q)]->data(),inputs[0]->data(),inputs[2]->data(),a.data(),q,x,y);
   for(int k=0;k<6;k++){
    for(int y=0;y<q.H;y++)for(int x=0;x<q.W;x++)boxLight(a.data(),b.data(),q,x,y,k%2);
    a.swap(b);
   }
   for(int y=0;y<q.h;y++)for(int x=0;x<q.w;x++)expandLight(a.data(),inputs[1]->data(),out.data(),outputs[2]->data(),q,x,y);
  }
 }
#endif
};
struct MetalContext{
 id<MTLDevice> dev=nil;
 id<MTLCommandQueue> queue=nil;
 id<MTLComputePipelineState> down=nil,box=nil,up=nil;
 MetalContext(){
  dev=MTLCreateSystemDefaultDevice();
  if(!dev||![dev supportsFamily:MTLGPUFamilyApple7])return;
  NSError *err=nil;
  auto lib=[dev newLibraryWithSource:[NSString stringWithUTF8String:lightSource] options:nil error:&err];
  if(!lib){NSLog(@"HILO Metal compile: %@",err);return;}
  auto compile=[&](NSString *name){
   auto fn=[lib newFunctionWithName:name];if(!fn)return (id<MTLComputePipelineState>)nil;
   return [dev newComputePipelineStateWithFunction:fn error:&err];
  };
  down=compile(@"downLight");box=compile(@"blurLight");up=compile(@"upLight");
  if(down&&box&&up)queue=[dev newCommandQueue];
  else NSLog(@"HILO Metal pipeline: %@",err);
 }
 bool run(LightPlan &plan){
  if(!queue||plan.jobs.empty())return false;
  size_t bytes=plan.inputs[0]->size()*sizeof(float);
  if(bytes>48*1024*1024||bytes*18>dev.recommendedMaxWorkingSetSize/3)return false;
  id<MTLBuffer> in[4]={},out[10]={};
  bool active[10]={};
  for(auto q:plan.jobs)active[plan.dest(q)]=true;
  active[2]=true;
  for(int j=0;j<4;j++){
   const F& a=*plan.inputs[j];
   in[j]=[dev newBufferWithBytes:a.data() length:a.size()*sizeof(float) options:MTLResourceStorageModeShared];
   if(!in[j])return false;
  }
  for(int j=0;j<10;j++)if(active[j]){
   out[j]=[dev newBufferWithLength:bytes options:MTLResourceStorageModeShared];
   if(!out[j])return false;
   if(j<3)memset(out[j].contents,0,bytes);
  }
  auto a=[dev newBufferWithLength:bytes options:MTLResourceStorageModePrivate];
  auto b=[dev newBufferWithLength:bytes options:MTLResourceStorageModePrivate];
  if(!a||!b)return false;
  auto cmd=[queue commandBuffer];auto enc=[cmd computeCommandEncoder];if(!enc)return false;
  cmd.label=@"HILO 6.1 Light";
  auto dispatch=[&](int w,int h){[enc dispatchThreads:MTLSizeMake(w,h,1) threadsPerThreadgroup:MTLSizeMake(16,8,1)];};
  for(auto q:plan.jobs){
   [enc setComputePipelineState:down];
   [enc setBuffer:in[plan.source(q)] offset:0 atIndex:0];
   [enc setBuffer:in[0] offset:0 atIndex:1];
   [enc setBuffer:in[2] offset:0 atIndex:2];
   [enc setBuffer:a offset:0 atIndex:3];
   [enc setBytes:&q length:sizeof(q) atIndex:4];dispatch(q.W,q.H);
   [enc setComputePipelineState:box];
   [enc setBytes:&q length:sizeof(q) atIndex:2];
   for(int k=0;k<6;k++){
    int axis=k%2;
    [enc setBuffer:axis?b:a offset:0 atIndex:0];
    [enc setBuffer:axis?a:b offset:0 atIndex:1];
    [enc setBytes:&axis length:sizeof(axis) atIndex:3];dispatch(q.W,q.H);
   }
   [enc setComputePipelineState:up];
   [enc setBuffer:a offset:0 atIndex:0];
   [enc setBuffer:in[1] offset:0 atIndex:1];
   [enc setBuffer:out[plan.dest(q)] offset:0 atIndex:2];
   [enc setBuffer:out[2] offset:0 atIndex:3];
   [enc setBytes:&q length:sizeof(q) atIndex:4];dispatch(q.w,q.h);
  }
  [enc endEncoding];[cmd commit];[cmd waitUntilCompleted];
  if(cmd.status!=MTLCommandBufferStatusCompleted)return false;
  for(int j=0;j<10;j++)if(active[j]){
   auto data=static_cast<const float*>(out[j].contents);
   plan.outputs[j]->assign(data,data+bytes/sizeof(float));
  }
  return true;
 }
};
struct MetalBlur{
 bool enabled,used=false;
 explicit MetalBlur(bool on):enabled(on){}
#ifdef HILO_VALIDATE
 bool simulate=false;
#endif
 bool run(LightPlan &plan){
#ifdef HILO_VALIDATE
  if(simulate){plan.emulate();return true;}
#endif
  if(!enabled||plan.jobs.empty())return false;
  @autoreleasepool { @try{
   static MetalContext context;
   return used=context.run(plan);
  }@catch(NSException *exception){return false;} }
 }
};
