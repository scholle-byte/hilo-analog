// Shared by Metal and the deterministic C++ validation path.
struct Job {
 int w,h,W,H,step,rx,ry,mode,channel,layer;
 float exposure,weight,edge;
};
inline void reduceLight(RO float *src,RO float *key,RO float *light,RW float *dst,Job q,int x,int y){
 int endX=min(q.w,(x+1)*q.step),endY=min(q.h,(y+1)*q.step);
 float sum=0;
 for(int yy=y*q.step;yy<endY;yy++)for(int xx=x*q.step;xx<endX;xx++){
  int i=yy*q.w+xx;
  float v=q.mode<3?src[i]:src[i*3+q.channel]*q.exposure;
  if(q.mode==4)v*=key[i]/max(.0001f,light[i]);
  sum+=v;
 }
 dst[y*q.W+x]=sum/float((endX-x*q.step)*(endY-y*q.step));
}
inline void boxLight(RO float *src,RW float *dst,Job q,int x,int y,int vertical){
 int r=vertical?q.ry:q.rx;
 float sum=0;
 for(int k=-r;k<=r;k++){
  int pos=vertical?clamp(y+k,0,q.H-1)*q.W+x:y*q.W+clamp(x+k,0,q.W-1);
  sum+=src[pos];
 }
 dst[y*q.W+x]=sum/float(2*r+1);
}
inline void expandLight(RO float *src,RO float *hk,RW float *dst,RW float *fine,Job q,int x,int y){
 float u=max(0.f,(x+.5f)/q.step-.5f),v=max(0.f,(y+.5f)/q.step-.5f);
 int a=int(v)*q.W,b=min(q.H-1,int(v)+1)*q.W,l=int(u),r=min(q.W-1,l+1);
 float g=mix(mix(src[a+l],src[a+r],u-int(u)),mix(src[b+l],src[b+r],u-int(u)),v-int(v));
 int i=y*q.w+x;
 if(q.mode==0)dst[i]+=g*q.weight;
 else if(q.mode==1){
  float spill=max(0.f,g-hk[i]-.006f);
  float z=clamp(spill*10.f,0.f,1.f);
  float e=spill*q.weight*mix(1.f,z*z*(3.f-2.f*z),q.edge);
  dst[i]+=e;
  fine[i]+=e*(q.layer==0?1.f:q.layer==1?.36f:q.layer==2?.085f:.018f);
 }else dst[i]=g;
}
