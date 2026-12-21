#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#import <MetalPerformanceShaders/MetalPerformanceShaders.h>
#include "AEConfig.h"
#include "entry.h"
#include "AE_Effect.h"
#include "AE_EffectCB.h"
#include "AE_EffectCBSuites.h"
#include "AE_Macros.h"
#include "SPBasic.h"
#include "PrSDKAESupport.h"
#include "Param_Utils.h"
#include "Engine.hpp"
#include "Controls.hpp"
#include <cstring>
#include <limits>
namespace {
constexpr int N=35+sizeof(items)/sizeof(items[0]);
PF_Err setup(PF_InData *in_data,PF_OutData *out_data){
 PF_ParamDef def{};
 def.flags=PF_ParamFlag_SUPERVISE|PF_ParamFlag_CANNOT_TIME_VARY;PF_ADD_POPUP("Look",13,1,const_cast<char*>(LookNames),1);
 def={};PF_ADD_POPUP("Film Stock",27,1,(char*)"From Look|Neutral|VISION3 50D|VISION3 250D|VISION3 200T|VISION3 500T|Ektachrome 100D|Double-X|HILO Print|Eterna 250D|Eterna 500T|Portra 160|Portra 400|Portra 800|Gold 200|ColorPlus 200|Ektar 100|Pro 400H|Superia 400|CineStill 800T|CineStill 400D|CineStill 50D|Expired 500T|Cross Process|Bleach Bypass|Aerochrome Inspired|Reversal Film",2);
 def={};def.flags=PF_ParamFlag_SUPERVISE|PF_ParamFlag_CANNOT_TIME_VARY;PF_ADD_POPUP("Film Transport",6,1,(char*)"From Look|Locked|65 mm|35 mm|16 mm|Super 8",3);
 def={};def.flags=PF_ParamFlag_SUPERVISE|PF_ParamFlag_CANNOT_TIME_VARY;PF_ADD_POPUP("Lens",8,1,(char*)"From Look|Neutral|Speed Panchro|K35|Super Speed|C-Series|Hawk|Super Baltar",4);
 def={};def.flags=PF_ParamFlag_SUPERVISE|PF_ParamFlag_CANNOT_TIME_VARY;PF_ADD_POPUP("Diffusion Filter",11,1,(char*)"From Look|Clear|Black Pro-Mist|White Pro-Mist|Glimmerglass|Hollywood Black Magic|Classic Soft|Vintage Low Contrast|CineBloom|Black Satin|Pearlescent",5);
 def={};PF_ADD_POPUP("View",4,1,(char*)"Full Image|Bloom Only|Halation Only|Diffusion Only",6);
 def={};PF_ADD_POPUP("Processing",3,2,(char*)"CPU|Metal Batch - CPU Fallback|Metal Test - Green if active",7);
 def={};PF_ADD_FLOAT_SLIDER("Mix",0,100,0,100,0,100,1,0,0,8);
 def={};PF_ADD_POPUP("Pass",5,1,(char*)"All|Light Only|Color and Print|Grain and Motion|Lens Only",9);
 def={};PF_ADD_FLOAT_SLIDER("Filter Strength",0,200,0,200,0,100,1,0,0,10);
 def={};PF_ADD_POPUP("Filter Grade",5,2,(char*)"1/8|1/4|1/2|1|2",11);
 def={};PF_ADD_POPUP("CineBloom Grade",3,2,(char*)"5%|10%|20%",12);
 def={};PF_ADD_FLOAT_SLIDER("Lens Strength",0,200,0,200,0,100,1,0,0,13);
 def={};PF_ADD_FLOAT_SLIDER("Film Stock Strength",0,200,0,200,0,100,1,0,0,14);
 def={};PF_ADD_POPUP("Camera Input",6,1,(char*)"Rec.709 Gamma 2.4|Sony S-Log3 / S-Gamut3.Cine|ARRI LogC3 / AWG3 EI800|ARRI LogC4 / AWG4|Blackmagic Film Gen 5|RED Log3G10 / RWG",15);
 def={};PF_ADD_POPUP("Print Film",8,1,(char*)"Original|2383 Inspired|2393 Inspired|3513 Inspired|Low Contrast|Vintage Release|Silver Retention|Skip Bleach",16);
 def={};PF_ADD_FLOAT_SLIDER("Print Strength",0,100,0,100,0,100,1,0,0,17);
 def={};PF_ADD_FLOAT_SLIDER("Highlight Compression",0,100,0,100,0,0,1,0,0,18);
 def={};PF_ADD_FLOAT_SLIDER("Shoulder Start",0,100,0,100,0,65,1,0,0,19);
 def={};PF_ADD_FLOAT_SLIDER("Highlight Desaturation",0,100,0,100,0,15,1,0,0,20);
 def={};PF_ADD_FLOAT_SLIDER("Highlight Diffusion",0,200,0,200,0,100,1,0,0,21);
 def={};PF_ADD_FLOAT_SLIDER("Filter Shadow Protection",0,100,0,100,0,0,1,0,0,22);
 def={};PF_ADD_FLOAT_SLIDER("Skin Softening",0,100,0,100,0,0,1,0,0,23);
 def={};PF_ADD_FLOAT_SLIDER("Contrast Loss",0,100,0,100,0,0,1,0,0,24);
 def={};PF_ADD_CHECKBOX("Enable Diffusion","",1,0,25);
 def={};PF_ADD_CHECKBOX("Enable Lens","",1,0,26);
 def={};PF_ADD_CHECKBOX("Enable Film Stock","",1,0,27);
 def={};PF_ADD_CHECKBOX("Enable Print","",1,0,28);
 def={};PF_ADD_CHECKBOX("Enable Bloom","",1,0,29);
 def={};PF_ADD_CHECKBOX("Enable Halation","",1,0,30);
 def={};PF_ADD_CHECKBOX("Enable Grain","",1,0,31);
 def={};PF_ADD_CHECKBOX("Enable Motion","",1,0,32);
 def={};PF_ADD_CHECKBOX("Enable Wear","",1,0,33);
 def={};PF_ADD_CHECKBOX("Enable Development","",1,0,34);
 int idx=35;
 for(const auto &q:items){
  def={};
  if(q.key==-1){def.flags=PF_ParamFlag_START_COLLAPSED;PF_ADD_TOPIC(q.name,idx);}
  else if(q.key==-2){PF_END_TOPIC(idx);}
  else {float scale=((q.key==10||q.key==64)?10.f:1.f);
   PF_ADD_FLOAT_SLIDER(q.name,q.low/scale,q.high/scale,q.low/scale,q.high/scale,0,Looks[0][q.key]/scale,1,0,0,idx);}
  idx++;
 }
 out_data->num_params=idx;return PF_Err_NONE;
}
int pop(PF_ParamDef **p,int i,int high){return clamp(int(p[i]->u.pd.value)-1,0,high);}
void recipe(PF_ParamDef **p,float *v){
 const auto &look=Looks[pop(p,1,12)];copy(look,look+67,v);
 int stock=pop(p,2,26),motion=pop(p,3,5),lens=pop(p,4,7),filter=pop(p,5,10);
 if(stock)v[9]=stock==1?7:stock==8?0:stock-1;
 const int tr[][8]={{},{},{3,1,1,2,1,1,0,0},{10,4,4,6,3,4,0,0},{29,15,12,17,8,15,9,3},{65,35,34,41,23,48,38,19}};
 if(motion)for(int j=0;j<8;j++)v[j==0?8:j+12]=tr[motion][j];
 const int lensData[][5]={{},{},{16,48,23,9,10},{22,37,21,16,13},{10,25,17,7,6},{21,69,34,37,38},{12,35,27,17,21},{36,64,44,25,22}};
 if(lens)for(int j=0;j<5;j++)v[j==4?53:43+j]=lensData[lens][j];
 const int filters[][3]={{},{},{37,44,21},{47,56,74},{32,16,40},{34,35,26},{38,12,34},{56,76,88},{44,62,54},{29,29,18},{41,51,61}};
 if(filter){v[41]=filters[filter][0];v[42]=filters[filter][1];v[47]=filters[filter][2];}
}
void applyRecipe(PF_ParamDef **p,PF_OutData *o,int menu){
 if(menu!=1&&menu!=3&&menu!=4&&menu!=5)return;
 if(menu==1)for(int j=2;j<=5;j++){
  p[j]->u.pd.value=1;
  p[j]->uu.change_flags=PF_ChangeFlag_CHANGED_VALUE;
 }
 float v[80];recipe(p,v);
 int idx=34;
 for(auto &q:items){
  ++idx;int i=q.key;if(i<0)continue;
  if(menu==3&&!(i==8||(i>=13&&i<=19)))continue;
  if(menu==4&&!((i>=43&&i<=46)||i==53))continue;
  if(menu==5&&!(i==41||i==42||i==47))continue;
  p[idx]->u.fs_d.value=v[i]/((i==10||i==64)?10.f:1.f);
  p[idx]->uu.change_flags=PF_ChangeFlag_CHANGED_VALUE;
 }
 o->out_flags|=PF_OutFlag_REFRESH_UI|PF_OutFlag_FORCE_RERENDER;
}
void grade(PF_ParamDef **p,float *v){
 recipe(p,v);
 v[60]=pop(p,6,3);v[0]=clamp(float(p[8]->u.fs_d.value),0.f,100.f);
 int idx=35;
 for(const auto &q:items){
  int i=q.key;
  if(i>=0)v[i]=clamp(float(p[idx]->u.fs_d.value)*((i==10||i==64)?10.f:1.f),float(q.low),float(q.high));
  idx++;
 }
 auto slider=[&](int i){return float(p[i]->u.fs_d.value)*.01f;};
 auto on=[&](int i){return p[i]->u.bd.value!=0;};
 const float gradeScale[]={.52f,1,1.52f,2.1f,2.8f},cineScale[]={.5f,1,2};
 float strength=on(25)?slider(10)*(pop(p,5,10)==8?cineScale[pop(p,12,2)]:gradeScale[pop(p,11,4)]):0;
 v[41]*=strength;
 for(int k:{43,44,45,46,53})v[k]*=on(26)?slider(13):0;
 v[67]=on(27)?slider(14):0;v[68]=pop(p,15,5);v[69]=pop(p,16,7);v[70]=on(28)?slider(17):0;
 for(int i=18;i<=24;i++)v[71+i-18]=slider(i);
 v[76]*=strength;v[77]*=strength;
 if(pop(p,5,10)==1)v[41]=v[76]=v[77]=0;
 if(!on(29))v[1]=0;
 if(!on(30))v[2]=0;
 if(!on(31))v[4]=0;
 if(!on(32))for(int j:{8,13,14,15,16,17})v[j]=0;
 if(!on(33))v[18]=v[19]=0;
 if(!on(34)){for(int j:{10,11,48,49,52})v[j]=0;v[12]=100;}
 int pass=pop(p,9,4);
 if(pass&&pass!=1)v[1]=v[2]=0;
 if(pass&&pass!=3)for(int j:{4,8,13,14,15,16,17,18,19})v[j]=0;
 if(pass&&pass!=4)v[76]=v[77]=0;
 if(pass&&pass!=4)for(int j:{41,43,44,45,46,53})v[j]=0;
 if(pass&&pass!=2){for(int j:{6,7,10,11,48,49,50,51,52,61,62,63,64,65,66})v[j]=0;v[12]=100;v[9]=7;v[67]=v[70]=v[71]=v[73]=0;}
}
struct Formats{
 SPBasicSuite *basic;const PF_PixelFormatSuite1 *api=nullptr;
 explicit Formats(PF_InData *d):basic(d->pica_basicP){
 if(basic&&d->appl_id==kAppID_Premiere){const void *ptr=nullptr;
 if(!basic->AcquireSuite(kPFPixelFormatSuite,kPFPixelFormatSuiteVersion1,&ptr))api=(const PF_PixelFormatSuite1*)ptr;}}
 ~Formats(){if(api)basic->ReleaseSuite(kPFPixelFormatSuite,kPFPixelFormatSuiteVersion1);}
};
PF_Err start(PF_InData*d,PF_OutData*o){
 o->my_version=PF_VERSION(6,1,0,PF_Stage_DEVELOP,1);
 o->out_flags=PF_OutFlag_DEEP_COLOR_AWARE|PF_OutFlag_NON_PARAM_VARY;
 o->out_flags2=PF_OutFlag2_PARAM_GROUP_START_COLLAPSED_FLAG;
 if(d->appl_id==kAppID_Premiere){Formats suite(d);auto s=suite.api;if(!s)return PF_Err_INVALID_CALLBACK;
 PF_Err err=s->ClearSupportedPixelFormats(d->effect_ref);
 if(!err)err=s->AddSupportedPixelFormat(d->effect_ref,PrPixelFormat_BGRA_4444_32f);
 if(!err)err=s->AddSupportedPixelFormat(d->effect_ref,PrPixelFormat_BGRA_4444_8u);
 return err;}
 return PF_Err_NONE;
}
template<class T,bool bgra,int ceiling>
PF_Err frame(PF_LayerDef &in,PF_LayerDef &out,float *v,unsigned time,int gpu){
 int w=out.width,h=out.height;
 if(w==0||h==0)return PF_Err_NONE;
 if(!in.data||!out.data||w<0||h<0||in.width!=w||in.height!=h||int64_t(w)*h>38000000||
 abs(int64_t(in.rowbytes))<int64_t(w)*4*sizeof(T)||abs(int64_t(out.rowbytes))<int64_t(w)*4*sizeof(T))return PF_Err_BAD_CALLBACK_PARAM;
 auto row=[](PF_LayerDef&l,int y){return reinterpret_cast<T*>(reinterpret_cast<char*>(l.data)+ptrdiff_t(y)*l.rowbytes);};
 if(v[0]==0&&v[60]==0){for(int y=0;y<h;y++)memmove(row(out,y),row(in,y),w*4*sizeof(T));return PF_Err_NONE;}
 F src(3*w*h);constexpr int alpha=bgra?3:0;
 rows(h,[&](int y){auto c=row(in,y);for(int x=0;x<w;x++,c+=4){
 for(int j=0;j<3;j++){float z=c[bgra?2-j:1+j]/float(ceiling);src[(y*w+x)*3+j]=isfinite(z)?z:0.f;}
 }});
 Engine engine(w,h,gpu);auto result=engine.process(src,v,time);
 rows(h,[&](int y){auto a=row(in,y);auto b=row(out,y);
 for(int x=0;x<w;x++,a+=4,b+=4){
 b[alpha]=a[alpha];
 for(int j=0;j<3;j++){float z=result[(y*w+x)*3+j];if(gpu==2 && y<max(4,h/30) && x<max(12,w/7)){
   z=engine.metal.used?(j==1?1.f:0.f):(j==0?1.f:j==1?.38f:0.f);
  }
  if(!a[alpha])z=0;
 if constexpr(ceiling==1)b[2-j]=z;
 else b[bgra?2-j:1+j]=T(roundf(unit(z)*ceiling));}
 }});
 return PF_Err_NONE;
}
PF_Err render(PF_InData *d,PF_ParamDef **p,PF_LayerDef *out){
 float v[80];grade(p,v);
 int gpu=pop(p,7,2);
 auto &in=p[0]->u.ld;unsigned t=d->time_step?unsigned(int64_t(d->current_time)/d->time_step):0;
 if(d->appl_id==kAppID_Premiere){
 Formats suite(d);PrPixelFormat f=PrPixelFormat_BGRA_4444_8u;
 if(!suite.api||suite.api->GetPixelFormat(out,&f))return PF_Err_INVALID_CALLBACK;
 if(f==PrPixelFormat_BGRA_4444_32f)return frame<float,true,1>(in,*out,v,t,gpu);
 if(f==PrPixelFormat_BGRA_4444_8u)return frame<uint8_t,true,255>(in,*out,v,t,gpu);
 return PF_Err_BAD_CALLBACK_PARAM;
 }
 if(PF_WORLD_IS_DEEP(out))return frame<uint16_t,false,32768>(in,*out,v,t,gpu);
 return frame<uint8_t,false,255>(in,*out,v,t,gpu);
}
}
extern "C" DllExport PF_Err PluginDataEntryFunction2(PF_PluginDataPtr p,PF_PluginDataCB2 cb,SPBasicSuite*,const char*,const char*){
 PF_Err result=PF_Err_INVALID_CALLBACK;
 PF_REGISTER_EFFECT_EXT2(p,cb,"HILO Analog 6.1","HILO Analog 6.1 Native","HILO",AE_RESERVED_INFO,"EffectMain","");
 return result;
}
extern "C" DllExport PF_Err EffectMain(PF_Cmd cmd,PF_InData*d,PF_OutData*o,PF_ParamDef**p,PF_LayerDef*out,void*extra){
 try{
 switch(cmd){
 case PF_Cmd_ABOUT:snprintf(o->return_msg,sizeof(o->return_msg),"HILO Analog 6.1\rSliders show actual values. SDR Rec.709.");break;
 case PF_Cmd_GLOBAL_SETUP:return start(d,o);
 case PF_Cmd_PARAMS_SETUP:return setup(d,o);
 case PF_Cmd_USER_CHANGED_PARAM:
  if(extra)applyRecipe(p,o,static_cast<PF_UserChangedParamExtra*>(extra)->param_index);
  break;
 case PF_Cmd_RENDER:return render(d,p,out);
 default:break;
 }
 return PF_Err_NONE;
 }catch(const std::bad_alloc&){return PF_Err_OUT_OF_MEMORY;}catch(...){return PF_Err_INTERNAL_STRUCT_DAMAGED;}
}
