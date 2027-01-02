shader_type spatial;
render_mode unshaded,cull_disabled;
varying vec3 w;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 vec3 r=reflect(-VIEW,NORMAL);
 vec3 d=mat3(INV_VIEW_MATRIX)*r;
 vec2 p=w.xz+d.xz*(2.94-w.y)/max(.02,d.y);
 vec2 v=abs(fract(p/vec2(2.4,2.3)+vec2(0.,.5))-.5);
 float h=(1.-smoothstep(.098,.137,max(v.x,v.y)))*smoothstep(.08,.6,d.y);
 float flick=.5+.5*sin(50.*UV.x+11.*UV.y);
 float fres=pow(1.-abs(dot(NORMAL,VIEW)),3.);
 if(w.z< -1.98 && w.x<-.19 && w.y>1.0){
 vec2 gl=vec2(d.x*.88+d.y*.6,d.y*.95-d.x*.19);
 vec2 spec=abs(fract(gl*vec2(2.4,3.6)+vec2(.22,.14))-.5);
 h=max(h,(1.-smoothstep(.068,.112,max(spec.x,spec.y)))*.85);
 }
 if(w.x<-.19 && w.z< -1.93 && w.y>1.) h*=.32+.26*fres;
 ALBEDO=vec3(.87,.94,1.);
 ALPHA=.035+.49*h+.13*fres+.06*smoothstep(.06,.18,fract(d.x*1.91))*(1.-smoothstep(.19,.31,fract(d.x*1.91)))+.007*flick;
}
