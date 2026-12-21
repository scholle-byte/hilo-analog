#include <cstdio>
#include <cstdlib>
#include <vector>
#include <cmath>
#include <algorithm>
#include <dispatch/dispatch.h>
using namespace std;
using F=vector<float>;

// Contrast, pivot, shoulder start, RGB shadow/highlight biases and a neutral-preserving dye matrix.
struct Stock {float contrast,pivot,knee,shadow[3],light[3],dye[9];};
const Stock profiles[]={
 {1.20,.42,.69,{-.022,.006,.035},{.068,.006,-.060},{1,0,0,0,1,0,0,0,1}},
 {1.07,.43,.80,{-.005,.002,.006},{.016,.005,-.014},{1.035,-.028,-.007,-.012,1.025,-.013,-.012,.025,.987}},
 {1.10,.42,.76,{-.008,.007,.012},{.034,.009,-.026},{1.04,-.015,-.025,.018,.997,-.015,-.032,.073,.959}},
 {1.12,.43,.77,{-.012,.001,.025},{.022,.003,-.012},{1.022,.017,-.039,-.012,.991,.021,-.016,-.016,1.032}},
 {1.13,.40,.73,{-.022,.009,.040},{.049,.005,-.035},{1.045,.012,-.057,-.038,1.006,.032,-.03,.059,.971}},
 {1.29,.445,.88,{-.008,-.006,.012},{.001,.003,.012},{1.12,-.065,-.055,-.05,1.088,-.038,-.045,-.063,1.108}},
 {1.24,.42,.77,{0,0,0},{0,0,0},{1,0,0,0,1,0,0,0,1}}
};
template<class T> void rows(int n,T fn){dispatch_apply(n,dispatch_get_global_queue(0,0),^(size_t j){fn((int)j);});}
void blur(F &a,F &b,int rx,int ry,int w,int h){int r=rx;
 for(int pass=0;pass<3;pass++){r=rx;
 rows(h,[&](int y){int j=y*w;float sum=0;for(int i=-r;i<=r;i++)sum+=a[j+clamp(i,0,w-1)];
 for(int x=0;x<w;x++){b[j+x]=sum/(2*r+1);sum+=a[j+min(w-1,x+r+1)]-a[j+max(0,x-r)];}});
 r=ry;rows((w+63)/64,[&](int k){int l=k*64,u=min(w,l+64);float s[64]={};
 for(int i=-r;i<=r;i++)for(int x=l;x<u;x++)s[x-l]+=b[clamp(i,0,h-1)*w+x];
 for(int y=0;y<h;y++){int hi=min(h-1,y+r+1)*w,lo=max(0,y-r)*w;for(int x=l;x<u;x++){a[y*w+x]=s[x-l]/(2*r+1);s[x-l]+=b[hi+x]-b[lo+x];}}});
 }}
float randf(unsigned x){x^=x>>16;x*=0x7feb352d;x^=x>>15;x*=0x846ca68b;x^=x>>16;return (x&65535)/65535.f-.5f;}
float mix(float a,float b,float t){return a+(b-a)*t;}
float unit(float a){return clamp(a,0.f,1.f);}
float smooth(float v){v=unit(v);return v*v*(3-2*v);}
float encode(float v){return powf(max(0.f,v),1/2.4f);}
#include "Color.hpp"
#include "Metal.hpp"
struct Engine{
 int w,h;
 MetalBlur metal;
 Engine(int width,int height,bool gpu):w(width),h(height),metal(gpu){}
// Box prefilter, separable Gaussian approximation and bilinear reconstruction.
F scatter(const F &in,float radius,float stretch=1){
 int step=clamp(int(radius*.26f),1,16),W=(w+step-1)/step,H=(h+step-1)/step;
 F grid(W*H),tmp(W*H);
 if(step==1)grid=in;else rows(H,[&](int y){for(int x=0;x<W;x++){
 int x2=min(w,(x+1)*step),y2=min(h,(y+1)*step);float sum=0;
 for(int k=y*step;k<y2;k++)for(int l=x*step;l<x2;l++)sum+=in[k*w+l];
 grid[y*W+x]=sum/((x2-x*step)*(y2-y*step));}});
 blur(grid,tmp,max(1,int(round(radius*stretch/step))),max(1,int(round(radius/step))),W,H);
 if(step==1)return grid;
 F result(w*h);
 rows(h,[&](int y){float v=max(0.f,(y+.5f)/step-.5f);int a=int(v)*W,b=min(H-1,int(v)+1)*W;
 for(int x=0;x<w;x++){float u=max(0.f,(x+.5f)/step-.5f);int l=int(u),r=min(W-1,l+1);
 result[y*w+x]=mix(mix(grid[a+l],grid[a+r],u-l),mix(grid[b+l],grid[b+r],u-l),v-int(v));}});
 return result;
}
F process(const F& pix,const float *settings,unsigned frame){
 int n=w*h;
 float t[67],p[9];
 for(int i=0;i<67;i++)t[i]=clamp(settings[i],-200.f,400.f)*.01f;
 int solo=int(settings[60]);if(solo){t[8]=0;for(int j=13;j<=19;j++)t[j]=0;t[0]=1;t[53]=0;}
 for(int j=0;j<9;j++)p[j]=unit(t[j]);
 if(p[0]==0)return pix;
 int camera=int(settings[68]);
 const PrintCurve &print=prints[int(settings[69])];
 float printMix=settings[70],skin=settings[76],loss=settings[77];
 float stockMix=settings[9]==7?0:settings[67];

 int stock=clamp(int(settings[9]),0,25);
 Stock st=profiles[min(stock,6)];
 if(stock>=8){
  auto r=recipes[stock-8];st.contrast=r[0];st.knee=r[8];
  for(int j=0;j<3;j++){
   st.shadow[j]=r[2+j]*.001f;st.light[j]=r[5+j]*.001f;
   for(int k=0;k<3;k++)st.dye[3*j+k]=(j==k?r[1]:0)+(1-r[1])*(k==0?.2126f:k==1?.7152f:.0722f);
  }
 }
 float exposure=exp2f(t[10]*10),temp=t[11]*.2f,sat=t[12];bool mono=stock==6&&stockMix>=1;
 float rotation=t[13],breath=t[14],flick=t[15],tint=t[16],jitter=t[17],dust=t[18],scratch=t[19];
 F out(3*n),lin(3*n);
 float scale=w/1920.f;
 F key(n),hk(n),light(n);
 float knee=.012f+t[21]*.40f;
 rows(h,[&](int y){for(int i=y*w;i<(y+1)*w;i++){
 auto c=&lin[3*i];linearize(&pix[3*i],c,camera);
 float L=light[i]=exposure*(.2126f*c[0]+.7152f*c[1]+.0722f*c[2]);
 float brightness=encode(.75f*L+.25f*exposure*max({c[0],c[1],c[2]}));
 key[i]=L*smooth((brightness-p[3]+knee)/(2*knee));
 hk[i]=L*smooth((brightness-t[30]+.12f)/.22f)*(1+t[39]*max(0.f,brightness-.6f)*2);
 }});
 float br=scale*(.24f+2.7f*t[20]),stretch=1+4*t[24];
 F bloom(n),halo(n),fine(n),mist(n),chroma[3],soft[3];
 LightPlan plan{{},{&key,&hk,&light,&lin},{&bloom,&halo,&fine,&mist,&soft[0],&soft[1],&soft[2],&chroma[0],&chroma[1],&chroma[2]}};
 auto add=[&](int mode,float radius,float aspect,float weight,int layer,int channel){
  plan.add(mode,w,h,radius,aspect,exposure,weight,t[31],layer,channel);
 };
 if(t[1]>0)for(int layer=0;layer<3;layer++){
  float amount=t[26+layer]*(layer==0?.23f:layer==1?.34f:.42f)*exp2f((.5f-t[22])*(layer+1));
  if(layer==2)amount+=.38f*t[29];
  if(amount>0)add(0,br*(layer==0?3:layer==1?17:74),stretch,amount,layer,0);
 }
 if(t[2]>0)for(int layer=0;layer<4;layer++){
  float spread=scale*(.26f+2.45f*t[33]);
  float radius=layer==0?scale*(.7f+6*t[32]):spread*(layer==1?7:layer==2?22:70);
  float weight=layer==0?.94f:layer==1?.69f:layer==2?.39f:.19f*t[40]*2;
  if(weight>0)add(1,radius,1,weight,layer,0);
 }
 if(t[41]>0)add(2,scale*(2+28*t[42]),1,1,0,0);
 for(int j=0;j<3;j++){
  if(skin>0||t[43]>0||t[44]>0)add(3,scale*(1+4*t[44]),1,1,0,j);
  if(t[23]>0&&t[1]>0)add(4,br*14,stretch,1,0,j);
 }
 if(!metal.run(plan)){
 if(t[1]>0){
 for(int layer=0;layer<3;layer++){
 float amount=t[26+layer]*(layer==0?.23f:layer==1?.34f:.42f)*exp2f((.5f-t[22])*(layer+1));
 if(layer==2)amount+=.38f*t[29];
 if(amount<=0)continue;
 F g=scatter(key,br*(layer==0?3:layer==1?17:74),stretch);
 rows(h,[&](int y){for(int i=y*w;i<(y+1)*w;i++)bloom[i]+=g[i]*amount;});
 }}
 if(t[2]>0){
 float spread=scale*(.26f+2.45f*t[33]);
 for(int layer=0;layer<4;layer++){
 float radius=layer==0?scale*(.7f+6*t[32]):spread*(layer==1?7:layer==2?22:70);
 F g=scatter(hk,radius);
 float weight=layer==0?.94f:layer==1?.69f:layer==2?.39f:.19f*t[40]*2;
 rows(h,[&](int y){for(int i=y*w;i<(y+1)*w;i++){
 float spill=max(0.f,g[i]-hk[i]-.006f);
 float e=spill*weight*mix(1.f,smooth(spill*10),t[31]);
 halo[i]+=e;fine[i]+=e*(layer==0?1.f:layer==1?.36f:layer==2?.085f:.018f);
 }});
 }}
 if(t[41]>0)mist=scatter(light,scale*(2+28*t[42]));
 for(int j=0;j<3;j++){
 if((t[23]>0&&t[1]>0)||skin>0||t[43]>0||t[44]>0){
 F a(n);rows(h,[&](int y){for(int i=y*w;i<(y+1)*w;i++)a[i]=lin[3*i+j]*exposure;});
 if(skin>0||t[43]>0||t[44]>0)soft[j]=scatter(a,scale*(1+4*t[44]));
 if(t[23]>0&&t[1]>0){rows(h,[&](int y){for(int i=y*w;i<(y+1)*w;i++)a[i]*=key[i]/max(.0001f,light[i]);});
 chroma[j]=scatter(a,br*14,stretch);}
 }}
 }
 unsigned f=frame++,seed=f*2654435761u;
 auto noise=[&](unsigned period,unsigned salt){unsigned k=f/period;float t=float(f%period)/period;t=t*t*(3-2*t);return mix(randf(salt+k),randf(salt+k+1),t);};
 float dx=scale*p[0]*(p[8]*(9*noise(10,413)+3*noise(3,923))+jitter*5*randf(seed+2));
 float dy=scale*p[0]*(p[8]*(12*noise(12,513)+4*noise(4,994))+jitter*8*randf(seed+3));
 float angle=rotation*p[0]*.012f*noise(9,201);
 float pad=2*max((abs(dx)+abs(angle)*h*.5f)/w,(abs(dy)+abs(angle)*w*.5f)/h);
 float mag=1.f-max(pad,p[0]*(.011f*p[8]+.008f*jitter+.012f*rotation))-breath*p[0]*.021f*(.5f+noise(17,519));
 float gain=exp2f(flick*(.19f*noise(5,721)+.105f*randf(seed+7)));
 float cast=tint*(.088f*noise(8,532)+.03f*randf(seed+194));
 float lineX=w*(.5f+.93f*randf(721+f/27))+scale*2*noise(6,23);
 bool line=randf(672+f/27)+.5f<scratch*.82f;
 float freq=1/max(1.f,scale*(.52f+2.7f*p[5]));
 rows(h,[&](int y){for(int x=0;x<w;x++){
 int i=y*w+x;
 auto c=&pix[3*i];float l=unit(.2126f*c[0]+.7152f*c[1]+.0722f*c[2]);
 if(camera)l=unit(encode(light[i]));
 float skinMask=skin*smooth((c[0]-c[1])*10)*smooth((c[1]-c[2])*14)*smooth((l-.12f)*4)*smooth((.96f-l)*5);
 float U=(x+.5f)/w-.5f,V=(y+.5f)/h-.5f,r2=2*(U*U+V*V);
 float protect=mix(1.f,.10f+.90f*smooth(l*4),t[25]);
 float glow=t[1]*bloom[i]*protect*(1-.83f*unit(light[i]));
 float red=t[2]*(1-t[38])*(1.f-t[37]*smooth(l))*(.5f+1.6f*t[34]);
 float H=red*halo[i],G=red*fine[i]*(.08f+.53f*t[35]),B0=red*fine[i]*.026f;
 float hl=.2126f*H+.7152f*G+.0722f*B0;
 float rgb[3];
 for(int j=0;j<3;j++){
 int off=round((1-j)*t[46]*scale*8*U*r2);
 float orig=lin[3*(y*w+clamp(x+off,0,w-1))+j]*exposure;
 float source=soft[j].empty()?orig:mix(orig,soft[j][i],unit(.6f*t[43]+t[44]*r2+.72f*skinMask));
 float diffuse=t[41]*(mist[i]*settings[74]*(.07f+.22f*t[47])*(1-unit(source))-.075f*source)*mix(1.f,smooth(l*3),settings[75]);
 diffuse+=unit(loss)*(.16f-.28f*source);
 float ratio=1;
 if(!chroma[j].empty()){float sum=.2126f*chroma[0][i]+.7152f*chroma[1][i]+.0722f*chroma[2][i];
 ratio=mix(1.f,(chroma[j][i]+.0001f)/(sum+.0001f),t[23]);}
 float scatterB=glow*ratio,scatterH=mix(hl,j==0?H:j==1?G:B0,t[36]);
 float lit=solo==1?scatterB:solo==2?scatterH:solo==3?max(0.f,diffuse):(source+diffuse+scatterB+scatterH)*max(.12f,1-t[45]*r2);
 if(!solo){
 float start=.05f+.9f*settings[72];
 float amount=camera?1.f:settings[71];
 if(camera)start*=1-.7f*settings[71];
 if(lit>start)lit=mix(lit,start+(1-start)*(lit-start)/(lit-start+1-start),amount);
 }
 rgb[j]=encode(max(0.f,lit));
 }
 float lumin=.2126f*rgb[0]+.7152f*rgb[1]+.0722f*rgb[2];
 if(!solo&&(camera||settings[71]>0))for(float &v:rgb)v=mix(v,lumin,settings[73]*smooth((lumin-.65f)*3));
 float X=x*freq,Y=y*freq;unsigned id=seed+int(Y)*19441+int(X);
 float grain=mix(mix(randf(id),randf(id+1),X-int(X)),mix(randf(id+19441),randf(id+19442),X-int(X)),Y-int(Y));
 float gx=X*.37f,gy=Y*.37f;unsigned block=seed+int(gy)*41047+int(gx)+993;
 float clump=mix(mix(randf(block),randf(block+1),gx-int(gx)),mix(randf(block+41047),randf(block+41048),gx-int(gx)),gy-int(gy));
 grain=mix(grain,clump,t[55]*.74f)+t[56]*.63f*randf(seed+unsigned(i)*17u);
 float amp=p[4]*(.065f+.205f*4*l*(1-l))*mix(1.f,mix(t[57],t[58],l)*2,t[59]);

 float lum=lumin;
 for(int j=0;j<3;j++){
 float o=c[j];const float *m=st.dye+j*3;
 float color=stock==6?.32f*rgb[0]+.57f*rgb[1]+.11f*rgb[2]:rgb[0]*m[0]+rgb[1]*m[1]+rgb[2]*m[2];
 float neg=(color-st.pivot)*st.contrast+st.pivot+mix(st.shadow[j],st.light[j],l);
 if(stock==24)neg+=max(0.f,rgb[1]-rgb[0])*(j==0?1.45f:j==1?-.82f:.24f);
 if(neg>st.knee){float u=neg-st.knee;neg=mix(neg,st.knee+(1-st.knee)*u/(1-st.knee+u),.42f);}
 float z=mix(rgb[j],neg,stockMix);
 z=lum+(z-lum)*sat;
 z=mix(z,lum,t[49]*.55f);
 z-=t[48]*.57f*unit(z)*(1-unit(z))*(1+.65f*(lum-z));
 z=(z-.42f)*(1+t[52]*.45f)+.42f;
 if(!mono)z+=temp*(1-j)*4*l*(1-l);
 float dev=z;
 z=mix(z,(lum-.44f)*1.32f+.44f,t[51]*.78f);
 float q=z+.32f*(z-.5f)*unit(z)*(1-unit(z));
 if(q<.10f)q=.1f*expf(10.f*q-1.f);
 z=mix(z,q,p[6]);z+=p[7]*(1-l)*(1-l)*(!mono&&j==2?.155f:.13f);
 z*=exp2f(t[64]*10+(mono?0.f:t[61+j]*2));
 z+=t[65]*(.15f-.11f*unit(z));
 z=mix(z,(z*.73f+.12f)*(mono?1.f:1.07f-.095f*j),t[66]);
 z=mix(z,lum,print.retention);
 z=(lum+(z-lum)*print.sat-.42f)*print.contrast+.42f+print.floor+(mono?0.f:print.bias[j]*4*l*(1-l));
 float knee0=.90f-.37f*t[50];
 if(z>knee0){float u=z-knee0;z=mix(z,knee0+(1-knee0)*u/(u+1-knee0),unit(t[50]*2));}
 z=mix(dev,z,printMix);
 z+=amp*(grain+(mono?0.f:t[54]*.52f*randf(seed+3*i+j+197)));
 if(solo)z=rgb[j];
 out[3*(y*w+x)+j]=mix(o,z,p[0]);
 }}});
 // Warp the developed image with subpixel sampling. Keep the ungraded frame available for a synced wipe.
 F final(3*n);
 rows(h,[&](int y){for(int x=0;x<w;x++){
 float lens=solo?1.f:1.f-t[53]*.22f*(powf(x/float(w)-.5f,2)+powf(y/float(h)-.5f,2));
 float u=clamp((x-w*.5f)*mag*lens-(y-h*.5f)*angle+w*.5f+dx,0.f,float(w-1));
 float v0=clamp((y-h*.5f)*mag*lens+(x-w*.5f)*angle+h*.5f+dy,0.f,float(h-1));
 int x0=int(u),y0=int(v0),x1=min(w-1,x0+1),y1=min(h-1,y0+1);
 float mark=line?max(0.f,1.f-abs(x-lineX-scale*.55f*sinf(.025f*y))/max(.84f,1.3f*scale))*scratch*.52f:0.f;
 for(int j=0;j<3;j++){
 auto read=[&](int xx,int yy){return out[3*(yy*w+xx)+j];};
 float val=mix(mix(read(x0,y0),read(x1,y0),u-x0),mix(read(x0,y1),read(x1,y1),u-x0),v0-y0);
 val=val*(1+p[0]*(gain-1+(mono?0.f:cast*(1-j))))+mark*p[0];
 final[3*(y*w+x)+j]=val;
 } }});
 for(unsigned k=0;k<32;k++){
 unsigned sd=seed+53*k;
 if(randf(sd+9)+.5f>=dust*.60f)continue;
 int cx=w*(randf(sd+10)+.5f),cy=h*(randf(sd+11)+.5f);
 float r=max(.8f,scale*(2.5f+4*randf(sd+12))),target=randf(sd+13)>0?.96f:.02f;
 int R=ceil(r*2);
 for(int y=max(0,cy-R);y<=min(h-1,cy+R);y++)for(int x=max(0,cx-R);x<=min(w-1,cx+R);x++){
 float t=clamp(1-((x-cx)*(x-cx)+.53f*(y-cy)*(y-cy))/(r*r),0.f,1.f)*p[0]*.78f;
 for(int j=0;j<3;j++){auto &v0=final[3*(y*w+x)+j];v0=mix(v0,target,t);}
 }}
 return final;
}
};
