#define HILO_VALIDATE
#include "HILO.mm"
#include <cassert>
#include <dlfcn.h>
#include <set>
#include <chrono>
static PF_ParamDef defs[N];static PF_ParamDef* params[N];static int countP=1;
static PrPixelFormat fmt=PrPixelFormat_BGRA_4444_32f;
static PF_PixelFormatSuite1 pf{};static SPBasicSuite basic{};
static PF_InData d{};static PF_OutData o{};
static decltype(&EffectMain) entry;
static PF_Err add(PF_ProgPtr,PF_ParamIndex,PF_ParamDef* p){
 assert(countP<N&&p->uu.id==countP);
 defs[countP]=*p;countP++;return PF_Err_NONE;
}
template<class T> void check(int w,int h,int alpha,int scale, bool ae=false){
 int stride=w*4+12;
 vector<T>a(stride*h),b(stride*h);
 for(int y=0;y<h;y++)for(int x=0;x<w;x++){
 T* c=a.data()+y*stride+x*4;
 for(int k=0;k<4;k++)c[k]=T(scale*((x>w/2)?.95:.07)*(1-.05*k));c[alpha]=T(scale*(x%4?.875:1.));
 }
 auto &in=defs[0].u.ld;in.width=w;in.height=h;in.rowbytes=stride*sizeof(T);in.data=(PF_Pixel*)a.data();
 in.world_flags=sizeof(T)==2?PF_WorldFlag_DEEP:0;
 PF_LayerDef out=in;out.data=(PF_Pixel*)b.data();
 d.appl_id=ae?'FXTC':kAppID_Premiere;
 auto renderOne=[&](){auto err=entry(PF_Cmd_RENDER,&d,&o,params,&out,nullptr);assert(!err);};
 defs[8].u.fs_d.value=0;renderOne();assert(a==b);
 defs[8].u.fs_d.value=100;
 defs[7].u.pd.value=3;renderOne();
 assert(b[alpha]==a[alpha]);
 int red=ae?1:2,green=ae?2:1,blue=ae?3:0;
 assert(b[blue]==0);
 assert((b[green]==scale&&b[red]==0)||(b[red]==scale&&abs(b[green]/float(scale)-.38f)<.003f));
 defs[7].u.pd.value=2;
 set<size_t> seen;
 for(int m=1;m<=13;m++){
  defs[1].u.pd.value=m;
  PF_UserChangedParamExtra e{};e.param_index=1;
  assert(!entry(PF_Cmd_USER_CHANGED_PARAM,&d,&o,params,nullptr,&e));
  float v[80];grade(params,v);
  for(auto q:items)if(q.key>=0)assert(abs(v[q.key]-Looks[m-1][q.key])<.001);
  renderOne();size_t hash=0;
  for(int y=0;y<h;y++)for(int x=0;x<w;x++){
   auto i=y*stride+4*x;assert(a[i+alpha]==b[i+alpha]);for(int k=0;k<4;k++){assert(isfinite(b[i+k]));hash=(hash*31337)^std::hash<float>{}(b[i+k]);}
  }seen.insert(hash);
 }
 assert(seen.size()==13);
 auto old=b;renderOne();assert(b==old);
 d.current_time+=1;renderOne();assert(b!=old);
 printf("pass: %s %zu-bit, stride %d, 13 looks, alpha, bypass, timing\n",ae?"AE":"Premiere",8*sizeof(T),stride);
}
int main(){@autoreleasepool{
 void *lib=dlopen("./HILO Analog 6.1.plugin/Contents/MacOS/HILO Analog 6.1",RTLD_NOW);
 if(!lib){puts(dlerror());return 2;}entry=(decltype(entry))dlsym(lib,"EffectMain");assert(entry);
 pf.ClearSupportedPixelFormats=[](PF_ProgPtr)->PF_Err{return 0;};
 pf.AddSupportedPixelFormat=[](PF_ProgPtr,PrPixelFormat)->PF_Err{return 0;};
 pf.GetPixelFormat=[](PF_EffectWorld*,PrPixelFormat* out)->PF_Err{*out=fmt;return 0;};
 basic.AcquireSuite=[](const char*,int32,const void** out)->SPErr{*out=&pf;return 0;};
 basic.ReleaseSuite=[](const char*,int32)->SPErr{return 0;};
 d.pica_basicP=&basic;d.appl_id=kAppID_Premiere;d.inter.add_param=add;d.time_step=1;
 assert(!entry(PF_Cmd_GLOBAL_SETUP,&d,&o,nullptr,nullptr,nullptr));
 assert(o.my_version==3178497&&o.out_flags==0x02000004&&o.out_flags2==8);
 assert(!entry(PF_Cmd_PARAMS_SETUP,&d,&o,nullptr,nullptr,nullptr));assert(countP==N&&o.num_params==N);
 printf("registered %d parameters incl. groups\n",N);
 for(int i=0;i<N;i++)params[i]=&defs[i];
 Engine probe(64,48,false);F tile(64*48*3);
 for(int i=0;i<64*48;i++)for(int j=0;j<3;j++)tile[i*3+j]=(i%13==0?1.f:.8f*(i%64)/63)*(1-.18f*j);
 auto renderTest=[&](){float v[80];grade(params,v);auto b=probe.process(tile,v,15);for(float x:b)assert(isfinite(x));return b;};
 auto change=[&](int i,int val){defs[i].u.pd.value=val;PF_UserChangedParamExtra e{};e.param_index=i;assert(!entry(PF_Cmd_USER_CHANGED_PARAM,&d,&o,params,nullptr,&e));};
 change(1,2);change(5,3);change(4,4);
 for(auto pair:vector<pair<int,int>>{{10,25},{13,26},{14,27},{17,28}}){
  auto normal=renderTest();defs[pair.first].u.fs_d.value=0;auto off=renderTest();assert(off!=normal);
  defs[pair.first].u.fs_d.value=100;defs[pair.second].u.bd.value=0;assert(off==renderTest());defs[pair.second].u.bd.value=1;
 }
 for(int j:{2,5,11,12,16}){
  if(j==11)change(5,3);
  if(j==12)change(5,9);
  int first=j==2||j==5?3:1;
  set<F> images;
  for(int n=first;n<=defs[j].u.pd.num_choices;n++){change(j,n);images.insert(renderTest());}
  printf("menu %d distinct outputs %zu\n",j,images.size());
  assert(images.size()==defs[j].u.pd.num_choices-first+1);change(j,1);
 }
 float gray[]={0,420.f/1023,.391007,.278396,.383562,.333333};
 for(int m=1;m<=5;m++){
  float v[]={gray[m],gray[m],gray[m]},lin[3];linearize(v,lin,m);
  printf("camera %d gray %.6f\n",m,lin[0]);for(float x:lin)assert(abs(x-.18f)<.001f);
  change(15,m+1);renderTest();
 }
 change(15,1);change(11,2);change(12,2);change(1,1);
 assert(defs[1].flags&PF_ParamFlag_SUPERVISE);
 assert(defs[36].u.fs_d.value==39);
 defs[36].u.fs_d.value=17;
 for(int j:{3,4,5}){
  PF_UserChangedParamExtra e{};e.param_index=j;defs[j].u.pd.value=4;
  assert(!entry(PF_Cmd_USER_CHANGED_PARAM,&d,&o,params,nullptr,&e));
  float v[80];grade(params,v);assert(v[1]==17);
  assert(v[j==3?8:j==4?43:41]==(j==3?10:j==4?22:47));
 }
 check<float>(237,131,3,1);fmt=PrPixelFormat_BGRA_4444_8u;check<uint8_t>(157,89,3,255);check<uint8_t>(113,71,0,255,true);check<uint16_t>(117,81,0,32768,true);
 double worst=0,avg=0;size_t samples=0;int hardware=0;
 for(auto size:vector<pair<int,int>>{{157,89},{641,365},{1104,474}}){
  int w=size.first,h=size.second;
  Engine cpu(w,h,false),emu(w,h,false),gpu(w,h,true);emu.metal.simulate=true;
  F pixels(3*w*h);
  for(int i=0;i<w*h;i++)for(int j=0;j<3;j++)
   pixels[3*i+j]=(i%w<w/3?.015f:i%w>w*2/3?.8f:.37f)+.03f*randf(i*7+j)+(i%43==0?.33f:0);
  for(int m=1;m<=13;m++){
   change(1,m);float v[80];grade(params,v);
   if(m==2){v[24]=100;v[1]=220;v[41]=95;v[43]=30;v[44]=100;v[76]=.8f;}
   if(m==5)v[60]=1;
   if(m==6)v[60]=2;
   if(m==7){v[41]=50;v[60]=3;}
   if(m==9)v[68]=1;
   if(m==10)v[68]=3;
   auto ref=cpu.process(pixels,v,321);
   auto compare=[&](const F& y){for(size_t i=0;i<ref.size();i++){
    double d=abs(ref[i]-y[i]);assert(isfinite(d));worst=max(worst,d);avg+=d;samples++;
   }};
   compare(emu.process(pixels,v,321));
   auto actual=gpu.process(pixels,v,321);
   if(gpu.metal.used){hardware++;compare(actual);}else assert(actual==ref);
  }
 }
 fprintf(stderr,"39 light comparisons, peak %.8f mean %.9f, hardware frames %d\n",worst,avg/samples,hardware);
 assert(worst<.006&&avg/samples<.00005);
 change(1,1);
 Engine engine(960,540,true);F img(960*540*3,.2f);auto t=std::chrono::steady_clock::now();
 float settings[80];grade(params,settings);
 auto result=engine.process(img,settings,0);
 printf("960x540 %.1f ms, Metal used: %d\n",std::chrono::duration<double,std::milli>(std::chrono::steady_clock::now()-t).count(),engine.metal.used);
}}
