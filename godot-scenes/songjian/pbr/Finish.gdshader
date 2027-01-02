shader_type spatial;
render_mode cull_disabled,ambient_light_disabled,shadows_disabled,fog_disabled,diffuse_burley,specular_schlick_ggx;
#include "res://pbr/Probe.gdshaderinc"
uniform sampler2D base_map: source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D normal_map: filter_linear_mipmap,repeat_enable;
uniform sampler2D orm_map: filter_linear_mipmap,repeat_enable;
uniform float level=1.;
uniform float flash=0.;
uniform float normal_depth=1.;
uniform float rough_bias=0.;
uniform vec2 metres=vec2(1.);
uniform vec3 reflectance=vec3(.7);
uniform vec3 lamp_a;
uniform vec3 lamp_b;
uniform float radiance=.12;
uniform int mode=1;
uniform int special=0; // 1 bucket, 2 marble, 3 plaster, 4 woven, 5 leather, 6 bronze, 7 sign
uniform vec3 tone=vec3(1.);
varying vec3 w;
varying vec3 ng;
void vertex(){
 w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 ng=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
// Original scene uses metre UVs. Derive the tangent frame from them, including mirrored islands.
vec3 perturb(vec3 n,vec3 p,vec2 coords,vec2 bump) {
 vec3 px=dFdx(p),py=dFdy(p);
 vec2 dx=dFdx(coords),dy=dFdy(coords);
 vec3 x=cross(py,n),y=cross(n,px);
 vec3 t=x*dx.x+y*dy.x,b=x*dx.y+y*dy.y;
 t*=inversesqrt(max(dot(t,t),1e-18));
 b*=inversesqrt(max(dot(b,b),1e-18));
 return normalize(n+t*bump.x+b*bump.y);
}
void fragment(){
 vec3 v=normalize(CAMERA_POSITION_WORLD-w);
 vec3 n=normalize(ng);
 n*=dot(n,v)<0.?-1.:1.;
 vec3 p=to_room(w);
 vec2 uv=UV/metres;
 if(special==2 && abs(ng.y)>.7){uv=vec2(.859*w.x+.512*w.z,-.512*w.x+.859*w.z)/metres;}
 if(special==1){
  if(p.x>3.)uv.x+=3./13.;
  if(p.y<.049 && abs(ng.y)>.38)uv=p.xz/metres;
  else if(abs(ng.y)>.77)uv.y+=length(p.xz-vec2(p.x>3.?3.811:2.216,-6.339))*.98;
 }
 if(special==9 || ((special==8 || special==10) && abs(ng.y)>.75))uv=p.xz/metres;
 bool band=special==6 && p.y<.27 && abs(p.z+6.339)<.234;
 if(band){
  vec2 d=p.xz-vec2(p.x>3.?3.811:2.216,-6.339);
  uv=vec2(atan(d.y*1.31579,d.x)*1.27323954,p.y/.155);
 }
 vec3 tint=texture(base_map,uv).rgb;
 vec3 orm=texture(orm_map,uv).rgb;
 float rough=clamp(orm.g+rough_bias,.085,.97);
 float ao=orm.r;
 float metal=orm.b;
 vec2 bump=(texture(normal_map,uv).rg*2.-1.)*normal_depth;
 // Capillary darkening is confined to wood facing into a full basin.
 float wet=0.;
 if(special==1){
  vec2 d=p.xz-vec2(p.x>3.?3.811:2.216,-6.339);
  float bore=length(d*vec2(1.,1.31579));
  wet=(1.-smoothstep(.245,.267,bore))*(1.-smoothstep(.222,.251+.005*tint.r,p.y));
  rough=mix(rough,.145,wet);
 }
 // A tiny bevel on rolled bronze catches the practical lamps at both edges.
 if(band && abs(n.y)<.8){
  float side=p.y>.148?p.y-.241:p.y-.069;
  vec2 d=(p.xz-vec2(p.x>3.?3.811:2.216,-6.339))*vec2(prototype.x,1.7313);
  n=normalize(mix(n,vec3(normalize(d).x,0.,normalize(d).y),.73));
  n=normalize(n+vec3(0.,sign(side)*.62*smoothstep(.008,.016,abs(side)),0.));
 }
 vec3 n2=perturb(n,w,uv,bump);
 float nv=clamp(dot(n2,v),.015,1.);
 vec3 r=reflect(-v,n2);
 vec3 dye=clamp(tint/.793,vec3(.62),vec3(1.32))*tone;
 vec3 base=COLOR.rgb*dye;
 base*=1.-.185*wet;
 // A contrasting, subdued grout avoids black subpixel seams in the distance.
 if(special==11)base=min(base*3.85+vec3(.016,.014,.012),vec3(.188,.156,.122));
 vec3 amber=vec3(1.,.793,.556);
 // Original baked occlusion and lamp bounce live in vertex colours.
 if(special==3){
  if(w.z< -4.04){
   float z=w.z+(w.x<0.?1.65:0.);
   if(z< -8.04)z+=4.042;
   if(abs(w.x)>1.1){
    vec2 q=vec2(abs(abs(w.x)-3.038)-1.36,w.y-1.67)*vec2(1.2,.62);
    base+=vec3(.255,.151,.053)*max(.0,1.-abs(z+7.966)*2.6)*exp(-7.8*dot(q,q));
    if(abs(w.x)>3.9 && abs(z+4.1)<.13){
     vec2 dl=vec2(abs(w.x)-4.53,w.y-1.73);
     base+=vec3(.211,.131,.052)*exp(-6.4*dot(dl,dl));
    }
   }else{
    vec2 q=vec2(z+5.817,w.y-1.69);
    base+=vec3(.212,.135,.058)*exp(-6.3*dot(q,q)-4.*abs(abs(w.x)-1.0));
   }
  }
 }
 if(w.z>.28 && w.z<.42 && w.y>2.84 && abs(w.x)<4.72 && special==3){
  vec2 q=vec2(min(abs(abs(w.x)-1.038),abs(abs(w.x)-3.182)),w.y-3.89);
  base+=vec3(.45,.306,.123)*exp(-6.4*dot(q,q));
 }
 if(mode==4 && abs(w.x)>4.78 && w.z< -4.15){
  base=mix(base,base*vec3(.685,.834,1.14)+vec3(.024,.049,.10),smoothstep(4.819,4.931,abs(w.x)));
 }
 // Tangent-scale normal response to the primary practical. Baked diffuse already includes N.L.
 vec3 l=normalize(lamp_a-p);
 l.x*=prototype.x;
 base*=clamp(1.+.65*dot(n2-n,l),.83,1.18);
 vec3 f0=mix(vec3(.04),reflectance*reflectance,metal);
 vec3 env=env_radiance(w,r,rough);
 vec3 brdf=env_brdf(f0,rough,nv);
 vec3 direct=vec3(0.);
 if(radiance>0.){
  vec3 nr=n2*vec3(prototype.x,1.,1.);
  vec3 vr=v*vec3(prototype.x,1.,1.);
  direct=lamp_brdf(nr,vr,lamp_a-p,rough,f0)+.84*lamp_brdf(nr,vr,lamp_b-p,rough,f0);
 }
 float cavity=smoothstep(.012,.32,dot(COLOR.rgb,vec3(.34,.46,.2)));
 vec3 shiny=env*brdf+amber*min(direct*radiance,vec3(.78));
 shiny*=reflection_gain*ao*(.37+.63*cavity);
 vec3 diffuse=base*base*ao*(1.-metal*.72);
 if(band)diffuse+=base*vec3(.135,.088,.031);
 // Preserve the bronze sign's baked key light. Metal sees the local environment too.
 if(special==7){
  diffuse=base*base*ao*1.12;
  shiny*=.70;
 }
 if(special==4)diffuse+=base*vec3(.068,.061,.053)*pow(1.-nv,3.);
 if(special==5 || special==8)diffuse+=base*vec3(.118,.093,.069)*pow(1.-nv,2.);
 if(special==9){
  // Thin tea meniscus in the two cups beside the chairs.
  if(abs(p.z+6.803)<.06 && abs(p.x-3.01)<.17 && p.y>.85 && p.y<.87){
   vec2 center=vec2(p.x<3.01?2.916:3.105,-6.803);
   float rr=length(p.xz-center)/.04582;
   float lip=smoothstep(.89,1.,rr);
   diffuse*=vec3(.87,.53,.26)*(1.-lip*.45);
   vec3 curved=normalize(n+vec3((p.x-center.x)*prototype.x,0.,p.z-center.y)*lip*8.);
   shiny=mix(shiny,env_radiance(w,reflect(-v,curved),.145)*(.06+.21*lip),lip);
  }else diffuse*=vec3(.82,.57,.33);
 }
 if((special==10 || special==9 || band || special==5) && p.x>1. && p.z< -4.){
  vec3 flip=vec3(prototype.x,1.,1.);
  vec3 cove=lamp_brdf(n2*flip,v*flip,vec3(2.99,2.83,-7.48)-p,rough,f0);
  shiny+=min(cove*vec3(.32,.264,.178),vec3(.51))*ao;
 }
 vec3 indirect=sqrt(max(diffuse*(1.-brdf*.55)+shiny,vec3(.00001)));
 // Compatibility uses display space. Feed the physical channels to Godot as well;
 // the environment/baked term carries the shop's authored light, without a second ambient pass.
 ALBEDO=clamp(reflectance*dye,vec3(0.),vec3(1.));
 ROUGHNESS=rough;
 METALLIC=metal;
 AO=ao;
 SPECULAR=.5;
 NORMAL=normalize((VIEW_MATRIX*vec4(n2,0.)).xyz);
 EMISSION=clamp(level*indirect+flash*amber,vec3(.001),vec3(1.));
}
