shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D tex:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec4 col:source_color;
uniform float lighting=1.;
uniform int mode=0;
uniform vec4 top;
uniform vec4 bottom;
varying vec3 pos;
varying vec3 norm;
void vertex(){if(mode==6){MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(INV_VIEW_MATRIX[0].xyz,0.),vec4(0.,1.,0.,0.),vec4(INV_VIEW_MATRIX[2].xyz,0.),MODEL_MATRIX[3]);}pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz; norm=normalize(MODEL_NORMAL_MATRIX*NORMAL);}

uniform sampler2D timber_orm : repeat_enable,filter_linear_mipmap;
uniform sampler2D tile_orm : repeat_enable,filter_linear_mipmap;
uniform sampler2D stone_orm : repeat_enable,filter_linear_mipmap;
uniform sampler2D brushed : repeat_enable,filter_linear_mipmap;
float oak_detail(vec2 st){
 vec3 t=texture(timber_orm,st*vec2(.78,.42)).rgb;
 return clamp((t.g-.57)*3.+(t.b-.24)*.26,-.085,.085);
}
float stone_detail(vec2 st){
 vec3 t=texture(stone_orm,st*.42).rgb;
 return clamp((t.g-.143)*1.29+t.b*.044,-.05,.085);
}
float tile_detail(vec2 st){return texture(tile_orm,st).g-.537;}
float machine(vec2 st){return length(texture(brushed,st*2.6).rg-.5);}

void fragment(){
 vec2 uv=UV;
 if(mode==1)uv=pos.xz/.64;
 if(mode==2)uv=abs(norm.x)>.5?pos.zy:abs(norm.y)>.5?pos.xz:pos.xy;
 if(mode==8){
  vec4 edge=mix(top,bottom,UV.y);
  uv=mix(edge.xy,edge.zw,UV.x)*vec2(1.,1672./941.);
 }
 vec4 c=texture(tex,uv)*col;
 if(c.a<.43)discard;
 float wall=min(2.51-abs(pos.x),3.51-abs(pos.z));
 float ao=.76+.24*smoothstep(0.,.46,wall+(abs(norm.y)<.5?.48:0.));
 if(abs(norm.y)<.5)ao*=.78+.22*smoothstep(0.,.38,min(pos.y,2.96-pos.y));
 float g=0.;
 for(int i=0;i<6;i++){
 vec2 d=pos.xz-vec2(float(i%2)*2.4-1.2,float(i/2)*2.3-2.3);
 g+=.20/(1.+dot(d,d)*.95);
 }
  float value=(.59+.23*norm.y+.09*norm.x+.055*norm.z+g*1.24)*ao;
 if(abs(norm.y)<.5){
 value*=.78+.22*smoothstep(.0,.38,abs(norm.x)>.6?3.52-abs(pos.z):2.52-abs(pos.x));
 if(pos.x< -2.37)value*=.6+.4*smoothstep(.0,.3,abs(pos.y-.86));
 if(pos.z< -3.4)value*=1.07;
 }
 if(mode==1){
 vec3 rd=reflect(normalize(pos-INV_VIEW_MATRIX[3].xyz),vec3(0.,1.,0.));
 vec2 pt=pos.xz+rd.xz*2.92/max(rd.y,.01);
 for(int j=0;j<6;j++){
 vec2 delta=pt-vec2(float(j%2)*2.4-1.2,float(j/2)*2.3-2.3);
 value+=lighting*.15*exp(-dot(delta,delta)*3.);
 }
 value*=.53+.47*smoothstep(.1,.58,length(pos.xz-vec2(2.17,1.68)));
 }
 if(mode==1){
 float shadow=1.;
 for(int i=0;i<3;i++){
 vec2 delta=pos.xz-vec2(i==2?-1.574:-1.685,-1.243+float(i)*1.132);
 shadow*=.58+.42*smoothstep(.03,.44,length(delta));
 shadow*=.51+.49*smoothstep(.013,.072,length(abs(delta)-vec2(.146)));
 }
 shadow*=.49+.51*smoothstep(.1,.85,length(max(abs(pos.xz-vec2(-1.886,2.262))-vec2(.54,.34),vec2(0.))));
 shadow*=.31+.69*smoothstep(.0,.082,length(abs(pos.xz-vec2(-1.886,2.262))-vec2(.505,.283)));
 shadow*=.33+.67*smoothstep(.01,.085,length(abs(pos.xz-vec2(-1.697,2.89))-vec2(.186,.196)));
 shadow*=.33+.67*smoothstep(.01,.085,length(abs(pos.xz-vec2(-1.167,2.12))-vec2(.196,.186)));

 shadow*=.58+.42*smoothstep(-2.,-1.32,pos.z);
 shadow*=.7+.3*smoothstep(-2.35,-1.72,pos.x);
 value*=shadow;
 }
 vec3 light=mix(vec3(.24,.30,.41)+.20*smoothstep(-2.,3.,pos.z),vec3(1.04,1.02,1.),lighting);
 if(abs(pos.y-.9975)<.002 && norm.y>.5){
 float s=1.;
 s*=smoothstep(.0,.095,length(max(abs(pos.xz-vec2(-1.235,-2.34))-vec2(.98,.272),vec2(0.))));
 s*=smoothstep(.0,.115,length(max(abs(pos.xz-vec2(.91,-2.26))-vec2(.158,.102),vec2(0.))));
 s*=smoothstep(.0,.11,length(max(abs(pos.xz-vec2(1.43,-2.27))-vec2(.12,.11),vec2(0.))));
 s*=smoothstep(.0,.065,length(max(abs(pos.xz-vec2(1.315,-2.064))-vec2(.146,.062),vec2(0.))));
 s*=smoothstep(.04,.114,length(pos.xz-vec2(1.68,-2.27)));
 s*=smoothstep(.04,.092,length(pos.xz-vec2(.107,-2.078)));
 value*=.49+.365*s;
 }
 if(mode==2)value*=.95+.04*sin(pos.x*8.+pos.z*4.);
 if(mode==1){
 value*=.78;
 if(pos.z>3.5)value=1.24+.15*sin(pos.z*3.+pos.x*2.)*sin(pos.x*4.+pos.z*2.);
 else{
 vec3 r=reflect(normalize(pos-INV_VIEW_MATRIX[3].xyz),vec3(0,1,0));
 vec2 proj=pos.xy+r.xy*(3.5-pos.z)/max(.001,r.z);
 value+=.14*(1.-smoothstep(1.8,2.7,abs(proj.x)))*(1.-smoothstep(2.55,3.24,proj.y))*step(.0,r.z);
 }
 }
 if(mode==2 && abs(norm.y)<.5 && c.g<c.r-.045){
 c.rgb=mix(c.rgb,vec3(.822,.692,.555),.4);
 }
 if(pos.y<1. && pos.x< -1.27 && pos.z>1.88)value*=.68+.32*smoothstep(0.,.4,abs(pos.y-.613));
 if(pos.z< -3.44 && mode==2)value*=1.04-.26*smoothstep(2.44,3.,pos.y);

 if(pos.x>2.46){
  value*=.52+.48*smoothstep(0.,.22,length(max(abs(pos.zy-vec2(-.155,1.06))-vec2(.93,.65),vec2(0.))));
  value*=.61+.39*smoothstep(0.,.14,length(max(abs(pos.zy-vec2(-.155,2.23))-vec2(.74,.42),vec2(0.))));
 }
 if(pos.x< -2.46 && pos.y<1.2)value*=.45+.55*smoothstep(.0,.42,abs(pos.y-.8));
 if(pos.z< -1.945 && pos.z> -2. && pos.y<.96)value*=.58+.42*smoothstep(.0,.1,.97-pos.y);
 if(mode==1){
  value*=.72+.28*smoothstep(0.,.7,wall);
  value*=.48+.52*smoothstep(.0,.27,length(max(abs(pos.xz-vec2(2.03,1.33))-vec2(.18),vec2(0.))));
 }
 if(mode==7){
  vec3 rr=reflect(normalize(pos-INV_VIEW_MATRIX[3].xyz),normalize(norm));
  float shine=sin(rr.x*8.+rr.z*3.)*.5+.5;
  value=.32+shine*.61+pow(shine,8.)*.56+.34*pow(max(0.,rr.y),8.);
 }
 ALBEDO=c.rgb*value*light;
 if(mode==6)ALBEDO=c.rgb*light*.91; if(mode==8){
 ALBEDO=c.rgb*light;
 if(pos.z< -3.44){
 vec2 q=min(UV,1.-UV);
 float blend=smoothstep(0.,.105,min(q.x,q.y));
 ALBEDO=mix(vec3(.68,.558,.451)*light,ALBEDO,blend);
 }
 if(pos.z> -2.65)ALBEDO*=.87;
 if(pos.x>1. && pos.z>1.7)ALBEDO*=.80;
 }
 if(mode==9){ALBEDO*=.86+.2*norm.y;ALBEDO+=vec3(.14)*pow(max(dot(reflect(normalize(pos-INV_VIEW_MATRIX[3].xyz),normalize(norm)),normalize(vec3(.3,.8,.44))),0.),23.)*lighting;}
 if(mode==5)ALBEDO=c.rgb*light;
 if(mode==3)ALBEDO=c.rgb;
 if(mode==2 && abs(norm.y)<.1 && pos.z< -3.44)ALBEDO=mix(ALBEDO,vec3(.68,.558,.451)*light,.80);
 if(mode==2 && abs(norm.y)>.8 && pos.y<1. && c.r>c.b+.1){
 ALBEDO*=.76+.24*smoothstep(.02,.21,distance(pos.xz,vec2(-1.937,2.055)));
 }
 if(mode==0 && abs(pos.x-2.21)<.19 && pos.y>1. && abs(pos.z-1.679)<.185){
 ALBEDO+=light*.16*pow(abs(dot(norm,vec3(.52,0.,.85))),18.);
 }
 if(mode==0 && pos.y>1. && pos.z< -2.18 && pos.z> -2.65)ALBEDO*=.79+.14*norm.y+.085*norm.x;


 vec2 matuv=abs(norm.y)>.6?pos.xz:(abs(norm.x)>.6?pos.zy:pos.xy);
 if(mode==1){
  ALBEDO*=1.+.112*tile_detail(pos.xz/.64)+stone_detail(pos.xz)*.53;
  ALBEDO*=.83+.17*smoothstep(0.,.43,length(pos.xz-CAMERA_POSITION_WORLD.xz));
  ALBEDO+=vec3(.038,.048,.071)*exp(-abs(pos.z-3.2)*1.62);
 }
 if(mode==2 && c.r>c.b+.04)ALBEDO*=1.+oak_detail(matuv)*.82;
 if(mode==9)ALBEDO+=vec3(.066,.078,.09)*machine(matuv)*lighting;
 if(mode==0 && pos.y<1.1 && pos.z< -1.9){
  ALBEDO+=vec3(.15,.10,.043)*exp(-abs(pos.y-.91)*11.)*lighting;
 }
 if(mode==5 && pos.z< -1.7)ALBEDO*=1.+.035*sin(pos.x*118.)*sin(pos.y*88.);
 if(mode==4)ALBEDO=c.rgb*(.57+.43*lighting);
}
