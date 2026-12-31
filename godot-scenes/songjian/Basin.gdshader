shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
#include "res://pbr/Probe.gdshaderinc"
uniform float light_level=1.;
uniform float serving=0.;
uniform vec2 immersion;
uniform bool live_water=false;
uniform vec2 tub_center;
uniform sampler2D wave_map : filter_linear,repeat_disable;
uniform sampler2D behind : hint_screen_texture,filter_linear,repeat_disable;
uniform vec3 left_ankle;
uniform vec3 right_ankle;
uniform float activity=0.;
uniform vec3 lamp_a;
uniform vec3 lamp_b;
varying vec3 w;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 if(w.y<.224)discard;
 vec3 pos=to_room(w);
 vec2 delta=pos.xz-vec2(pos.x>3.?3.811:2.216,-6.339);
 vec2 rim=delta*vec2(1.,1.31579);
 float radius=length(rim);
 float edge=smoothstep(.229,.255,radius);
 vec2 a=w.xz-left_ankle.xz;
 vec2 b=w.xz-right_ankle.xz;
 a+=vec2(3.*(1.-step(.001,immersion.x)),0.);
 b+=vec2(3.*(1.-step(.001,immersion.y)),0.);
 float wet=dot(a,a)<dot(b,b)?immersion.x:immersion.y;
 vec2 ankle=dot(a,a)<dot(b,b)?a:b;
 float dist=length(ankle*vec2(1.07,.94));
 float t=TIME;
 float inside=wet*(1.-smoothstep(.089,.231,dist));
 // Short, capillary waves on the two independent ellipses. The live solver drives the occupied one.
 float phase=dot(delta,vec2(58.2,22.4))+sin(dot(delta,vec2(-11.,23.))+t*.55);
 float cross_phase=dot(delta,vec2(-21.3,39.8))+cos(phase*.33+t*.35);
 vec2 slope=vec2(.012*sin(phase+t*1.05)+.009*cos(cross_phase-t*.73),
                 .008*cos(phase*.81+t*.89)+.015*sin(cross_phase-t*.61));
 slope*=1.45;
 slope.x*=prototype.x;
 float motion=sin(156.*dist-t*4.4)*inside*(1.-smoothstep(.005,.025,fwidth(dist)));
 slope+=normalize(ankle+vec2(.00001))*.042*motion;
 vec2 uv=(w.xz-tub_center)/vec2(.544,.416)+.5;
 if(live_water && all(greaterThanEqual(uv,vec2(0.))) && all(lessThanEqual(uv,vec2(1.)))){
  vec3 field=texture(wave_map,uv).rgb*2.-1.;
  slope=slope*.56+field.rg*.39;
  motion=field.b;
 }
 // Meniscus at the wooden wall and around both ankles.
 vec2 inward=-normalize(rim+vec2(.00001))*vec2(prototype.x,1.);
 float wall=exp(-154.*abs(.249-radius));
 float meniscus=exp(-265.*abs(dist-.05-.0018*motion))*wet;
 slope+=inward*.28*wall+.205*normalize(ankle+vec2(.00001))*meniscus;
 vec3 n=normalize(vec3(slope.x,1.,slope.y));
 vec3 v=normalize(CAMERA_POSITION_WORLD-w);
 float nv=clamp(dot(n,v),.025,1.);
 vec3 r=reflect(-v,n);
 vec3 room=env_radiance(w,r,.074+.029*abs(motion));
 // Reflect the visible staves when the reflected ray intersects wood before it clears the rim.
 vec2 d=vec2(r.x*prototype.x,r.z*1.31579);
 float k=dot(rim,d);
 float reach=(-k+sqrt(max(0.,k*k-dot(d,d)*(dot(rim,rim)-.255*.255))))/max(.0001,dot(d,d));
 float hit_height=.2245+r.y*reach;
 float wood=1.-smoothstep(.289,.304,hit_height);
 room=mix(room,vec3(.237,.105,.036)*(.80+.17*edge),wood);
 vec3 nr=n*vec3(prototype.x,1.,1.),vr=v*vec3(prototype.x,1.,1.);
 vec3 lamp=lamp_brdf(nr,vr,lamp_a-pos,.121,vec3(.0204))+lamp_brdf(nr,vr,lamp_b-pos,.131,vec3(.0204));
 lamp+=lamp_brdf(nr,vr,vec3(2.99,2.83,-7.48)-pos,.146,vec3(.0204));
 // Soft daylight behind the fabric on the east wall. Only visible when the reflected
 // vector falls within the physical window aperture, never a highlight fixed to the screen.
 vec3 rr=r*vec3(prototype.x,1.,1.);
 vec3 at_window=pos+rr*max(0.,(4.926-pos.x)/max(.003,rr.x));
 float curtain=smoothstep(.02,.18,rr.x)*(1.-smoothstep(1.04,1.65,abs(at_window.z+6.012)));
 curtain*=smoothstep(.61,1.14,at_window.y)*(1.-smoothstep(2.07,2.77,at_window.y))*(1.-wood);
 room+=vec3(.36,.56,.85)*curtain*(.76+.22*sin((at_window.z+6.)*23.4));
 float fresnel=.0204+.9796*pow(1.-nv,5.);
 float path=(1.-.7*inside)/(nv*.26+.74);
 vec3 extinction=mix(vec3(.56,.91,1.38),vec3(1.33,1.05,1.82),serving);
 vec3 transmission=exp(-path*extinction);
 // Read only opaque colour, limiting distortion by the rim and the projected footprint.
 vec2 offset=(VIEW_MATRIX*vec4(n-vec3(0.,1.,0.),0.)).xy;
 offset.y=-offset.y;
 vec2 refract_uv=clamp(SCREEN_UV+offset*(.031-.026*edge)/max(.62,length(CAMERA_POSITION_WORLD-w)),vec2(.001),vec2(.999));
 vec3 under=texture(behind,refract_uv).rgb;
 vec3 tint=mix(vec3(.12,.084,.048),vec3(.072,.107,.036),serving);
 float contact=wet*(1.-smoothstep(.041,.081,dist));
 vec3 c=under*under*transmission+tint*(1.-transmission)*light_level*light_level;
 // Estimate the focusing of overhead light from the area change under refraction.
 vec2 projected=w.xz-slope*.044;
 vec2 ax=dFdx(projected),ay=dFdy(projected),bx=dFdx(w.xz),by=dFdy(w.xz);
 float ratio=abs(ax.x*ay.y-ax.y*ay.x)/max(1e-11,abs(bx.x*by.y-bx.y*by.x));
 float caustic=clamp(1./max(.53,ratio)-1.,-.46,.46)*(1.-edge);
 c*=(1.-.20*contact-.225*edge)*(.998+.066*motion+.40*caustic);
 vec3 spec=room*fresnel*2.56+min(lamp*.61,vec3(.67))*vec3(1.,.835,.62)*(1.-wood);
 spec+=vec3(1.,.805,.566)*(.091*meniscus+.073*wall+.065*activity*abs(motion)*inside);
 // Light collected by near-ankle waves, in world units rather than a repeating caustic tile.
 float crest=max(0.,dot(slope,normalize(lamp_b.xz-pos.xz)*vec2(prototype.x,1.)));
 spec+=vec3(.95,.872,.691)*pow(min(1.,crest*4.2),3.)*.23*inside;
 c=c*(1.-fresnel)+spec*light_level*light_level;
 ALBEDO=sqrt(clamp(c,vec3(.0001),vec3(1.)));
 ALPHA=.998;
}
