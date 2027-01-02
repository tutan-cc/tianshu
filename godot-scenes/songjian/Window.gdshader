shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
#include "res://pbr/Probe.gdshaderinc"
uniform sampler2D behind : hint_screen_texture,filter_linear_mipmap,repeat_disable;
uniform sampler2D outside : source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D street_map : filter_linear_mipmap,repeat_enable;
uniform sampler2D base_map : source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D normal_map : filter_linear_mipmap,repeat_enable;
uniform sampler2D orm_map : filter_linear_mipmap,repeat_enable;
uniform vec2 metres;
uniform bool rib;
varying vec3 W;
varying vec3 N;
void vertex(){
 W=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 N=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
 vec3 v=normalize(CAMERA_POSITION_WORLD-W);
 vec3 n=normalize(N);
 n*=dot(v,n)<0.?-1.:1.;
 vec3 tangent=normalize(cross(vec3(0.,1.,0.),n));
 vec2 uv=vec2(dot(W,tangent),W.y)/metres;
 vec3 orm=texture(orm_map,uv).rgb;
 vec2 bump=texture(normal_map,uv).rg*2.-1.;
 vec3 tint=texture(base_map,uv).rgb/.793;
 float arg=(W.x+W.z)*228.;
 float wave=sin(arg)*(1.-smoothstep(.75,3.1,fwidth(arg)));
 n=normalize(n+tangent*(bump.x+(rib?.135*wave:0.))+vec3(0.,bump.y,0.));
 float nv=clamp(dot(v,n),.02,1.);
 float fresnel=.045+.955*pow(1.-nv,5.);
 vec3 r=reflect(-v,n);
 vec2 u=SCREEN_UV+bump*.013;
 if(rib)u.x+=wave*.009;
 vec3 env=textureLod(behind,u,rib?4.25:0.).rgb;
 bool inside=CAMERA_POSITION_WORLD.z<.06;
 vec2 p=vec2(.552+.075*sin(2.08*v.x+.654*W.x),.401-.355*clamp((W.y-.904)*.485-.32*v.y,.0,1.));
 vec3 tree=texture(outside,p).rgb;
 if(W.x< -2.085)tree=texture(outside,vec2(.459+.167*clamp((-W.x-2.09)/2.606,0.,1.),clamp((2.823-W.y)*.219,.034,.552))).rgb;
 if(inside && W.z>-.05 && (W.x< -2.09 || W.x>2.46))env=mix(env,tree,clamp((W.y-.10)*1.96,.0,.88));
 vec3 c=mix(env,tree,W.z>-.06?.125:.036);
 float rough=orm.g+(rib?.205:0.);
 vec3 refl;
 if(!inside && W.z>-.1){
  vec2 s=vec2(.5+atan(r.x,r.z)*.159154943,.5-asin(clamp(r.y,-1.,1.))*.318309886);
  vec3 sky=textureLod(street_map,s,rough*8.5+.5).rgb;
  refl=8.*sky*sky;
  vec2 q=vec2(.549+.084*sin(W.x*.91+v.x*2.2),.39-.332*clamp((W.y-1.46)*.78,0.,1.));
  vec3 outside_tree=texture(outside,q).rgb;
  refl=mix(refl,outside_tree*outside_tree,.38*smoothstep(.4,2.6,W.y));
 }else refl=env_radiance(W,r,rough);
 float strength=clamp(fresnel*(inside?1.65:2.36),.035,.68);
 c=sqrt(max(vec3(.0001),mix(c*c*vec3(.949,.981,.982),refl*orm.r,strength)))*tint;
 if(rib)c=c*.774+vec3(.073,.065,.055)+wave*.021;
 ALBEDO=c;
 ALPHA=.987;
}
