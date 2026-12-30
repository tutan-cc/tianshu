shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D grain : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D ink : source_color,filter_linear_mipmap;
uniform sampler2D channel2 : source_color,filter_linear_mipmap;
uniform int mode;
uniform int program=1;
uniform float level=1.;
uniform float serving=0.;
uniform int room_code=0;
uniform float flash=0.;
varying vec3 W;
varying vec3 N;
void vertex(){
 W=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 N=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
float sheen(vec3 n,vec3 l,vec3 v,float shininess){
 return pow(clamp(dot(n,normalize(l+v)),0.,1.),shininess);
}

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
 vec3 c=COLOR.rgb;
 vec3 n=normalize(N),v=normalize(CAMERA_POSITION_WORLD-W);
 vec2 st=UV;
 vec3 b=texture(grain,st*vec2(1.19,.89)).rgb-.5;
 vec3 f=texture(grain,st*vec2(4.25,4.25)).rgb-.5;
 vec3 l=normalize(vec3(-.28,1.,.42));
 vec3 hl=vec3(1.,.84,.628);
 float edge=pow(1.-abs(clamp(dot(n,v),-1.,1.)),3.);
 if(mode==1){
  c*=1.+b.r*1.31+f.r*.33;
  c+=hl*(.049*sheen(n,l,v,33.)+.061*edge);
 }else if(mode==2){
  c*=1.+b.g*.49+f.g*.22;
 }else if(mode==3){
  c*=1.+b.g*.46+f.g*.603;
  c+=hl*.071*pow(max(.0,1.-abs(dot(n,v))),1.12);
  c+=hl*(.10*sheen(n,l,v,16.)+.056*sheen(n,normalize(vec3(.8,.75,-.18)),v,23.)+.042*edge);
 }else if(mode==4){
  c*=1.+b.g*.46+f.g*.941;
 }else if(mode==5){
  c*=1.+b.b*1.36+f.b*.30;
  float reflectivity=.066;
  if(W.z>0.0){reflectivity=.025;}
  vec3 r=reflect(-v,n);
  vec3 p=W+r*(2.82-W.y)/max(.08,r.y);
  vec2 dd=abs(fract((p.xz-.31)/vec2(2.41,2.56))-.5);
  c+=hl*reflectivity*(edge*1.3+exp(-11.0*dot(dd,dd)))*max(n.y,0.);
 }else if(mode==6){
  vec3 r=reflect(-v,n);
  float lum=sin(r.x*9.0+r.y*4.1)*.5+.5;
  c=c*(.84+lum*.32)+hl*(.106*edge+.18*sheen(n,l,v,32.)+.059*pow(lum,6.));
 }else if(mode==7){
  c+=hl*(.09*edge+.23*sheen(n,l,v,46.));
 }else if(mode==8){
  c*=.992;
 }else if(mode==9){
  float t=TIME;float wave=sin(W.z*124.+W.x*37.+t*1.71)*.48+sin(W.x*97.+W.z*15.+t)*.32;
  vec3 r=reflect(-v,normalize(vec3(wave*.061,1.,cos(W.x*97.+t)*.035)));
  c=mix(c,vec3(.161,.42,.305),.60*serving)+vec3(.031,.017,0.);
  c+=hl*(edge*.23+.67*pow(max(0.,dot(r,normalize(vec3(.195,.687,-.55)))),90.)+.032*wave+.23*smoothstep(.93,.99,sin(r.x*14.))*smoothstep(.52,.76,r.y));
 }else if(mode==10){
  c*=texture(ink,UV).rgb;
 }else if(mode==11){
  vec2 digit=UV; if(room_code==2){digit.x=.125-UV.x;}digit.x+=.125*float(room_code); if(texture(ink,digit).r<.27){discard;}
 }else if(mode==12){
  c+=hl*(.065*edge+.089*sheen(n,l,v,9.));
 }else if(mode==13){
  c=mix(vec3(.043,.049,.057)+edge*.053,texture(ink,UV).rgb,float(program==1));
  if(program==2){c=texture(channel2,vec2(.451+clamp((UV.x-.31)*3.83,.0,1.)*.174,.043+clamp((UV.y-.115)*3.35,.0,1.)*.34)).rgb*1.12;}
  if(program==3){c=vec3(.023,.031,.029)+.035*b.g;float d=length((UV-vec2(.45,.25))*vec2(1.76,1));c+=hl*exp(-350.*abs(d-.065-.022*sin(TIME*.95)))*.73;}
 }
 if(mode==2 || mode==5 || mode==1){
  if(W.z< -4.04){
   float rz=W.z+(W.x<0.?1.65:0.);
   if(rz< -8.04){rz+=4.042;}
   if(abs(W.x)>1.1){
    vec2 q=vec2(abs(abs(W.x)-3.038)-1.36,W.y-1.67);
    float back=max(.0,1.-abs(rz+7.966)*2.6);
    float glow=exp(-7.8*dot(q*vec2(1.2,.62),q*vec2(1.2,.62)));
    c+=vec3(.26,.161,.045)*back*glow;
    if(abs(W.x)>3.9 && abs(rz+4.1)<.13){
     vec2 dl=vec2(abs(W.x)-4.53,W.y-1.73);
     c+=vec3(.229,.132,.047)*exp(-6.4*dot(dl,dl));
    }
   }else{
    float hw=abs(abs(W.x)-1.0);
    vec2 q=vec2(rz+5.817,W.y-1.69);
    c+=vec3(.213,.137,.047)*exp(-6.3*dot(q,q)-4.*hw);
   }
  }
  if(W.z>0.28 && W.z<.42 && W.y>2.84 && abs(W.x)<4.72){
   float x=abs(W.x);
   vec2 q=vec2(min(abs(x-1.038),abs(x-3.182)),W.y-3.89);
   c+=vec3(.45,.306,.123)*exp(-6.4*dot(q,q));
  }
 }
 if(mode==4 && abs(W.x)>4.78 && W.z< -4.15){
  float x=abs(W.x);
  c=mix(c,c*vec3(.685,.834,1.14)+vec3(.024,.049,.10),smoothstep(4.819,4.931,x));
 }
 if(mode==9){
  vec3 r=reflect(-v,n);
  c+=hl*.24*smoothstep(.883,.98,abs(r.x*.7+r.z*.7))*pow(.5+.5*sin(36.*r.y+TIME*.8),5.);
 }
 if(mode==8 && W.x< -4.1 && W.z> -3. && W.z< -1.7){
  c*=.834+.115*clamp(n.y+.5,0.,1.)+.028*f.g;
 }
 c*=level;
 c+=flash*hl;

 vec2 surface_uv=abs(n.y)>.65?W.xz:(abs(n.x)>.6?W.zy:W.xy);
 if(mode==1)c*=1.+oak_detail(surface_uv)*.82;
 if(mode==5){
  c*=1.+.102*tile_detail(W.xz*.63)+stone_detail(surface_uv)*.65;
  if(W.y<.061)c*=.82+.18*smoothstep(.0,.52,distance(W.xz,CAMERA_POSITION_WORLD.xz));
 }
 if(mode==3){
  float pores=texture(tile_orm,surface_uv*3.).g-.54;
  c+=vec3(.045,.032,.017)*(1.-abs(dot(n,v)))*level;
  c*=1.+.123*pores;
 }
 if(mode==6)c+=machine(surface_uv)*hl*.083*level;
 if(mode==9 && serving>.0){
  float caustic=sin(W.x*78.+TIME*1.3+cos(W.z*54.-TIME))*sin(W.z*67.+TIME*1.2+sin(W.x*36.));
  c+=hl*.047*pow(abs(caustic),3.)*level;
 }
 ALBEDO=clamp(c,vec3(.002),vec3(1.));
}
