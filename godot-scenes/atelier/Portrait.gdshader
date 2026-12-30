shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform float shut;
uniform vec2 glance;
uniform mat3 turn;
uniform float lift;
uniform int detail;
varying float head_y;
void vertex() {
 head_y=VERTEX.y;
 if(detail==1) VERTEX.x-=sign(VERTEX.x)*.0026;
 // Leave the base of the neck inside the collar while following the visitor.
 float w=smoothstep(1.542,1.603,VERTEX.y);
 vec3 center=vec3(0.0,1.605,0.002);
 VERTEX=mix(VERTEX,turn*(VERTEX-center)+center,w);
 VERTEX.y+=lift;
}
void fragment(){
 if (detail==2) {
  vec3 strand=max(vec3(0.001),COLOR.rgb);
  ALBEDO=OUTPUT_IS_SRGB ? pow(strand,vec3(.454545)) : strand;
 } else if (detail==1){
  vec3 auricle=texture(atlas,clamp(UV,vec2(.003),vec2(.997))).rgb;
  float exposure=.935+.039*smoothstep(1.625,1.679,head_y);
  ALBEDO=auricle*vec3(exposure,exposure+.009,exposure+.016);
 } else {
  float side=UV.x<.5?-1.:1.;
  vec2 eye=vec2(side<0.?.428:.571,.3342);
  vec2 q=(UV-eye)/vec2(.043,.0186);
  q.y+=side*q.x*.23;
  float r=length(q*vec2(.96,1.03));
  float mask=1.-smoothstep(.64,1.14,r);
  vec3 base=texture(atlas,UV-glance*mask*vec2(.0023,.00095)).rgb;
  float arc=.38-.40*q.x*q.x;
  float edge=mix(-.84+.58*q.x*q.x,arc,shut);
  float coverage=(1.-smoothstep(edge-.08,edge+.09,q.y))*smoothstep(.01,.32,shut);
  coverage=mix(coverage,1.,smoothstep(.79,1.,shut));
  float mx=1.-smoothstep(.86,1.32,length(q*vec2(.99,.94)));
  vec3 upper=texture(atlas,vec2(UV.x,eye.y-.028+.003*q.y-.003*side*q.x)).rgb;
  vec3 lower=texture(atlas,vec2(UV.x,eye.y+.043+.003*q.y-.003*side*q.x)).rgb;
  vec3 skin=mix(upper,lower,.43+.21*clamp(q.y,-1.,1.));
  skin*=.98+.042*cos(3.7*(q.y+.12))-.035*abs(q.x);
  float lash=(1.-smoothstep(.025,.14,abs(q.y-edge)))*(1.-smoothstep(.58,1.,abs(q.x)));
  float crease=exp(-pow(abs(q.y-edge+.34)*6.,2.))*(1.-smoothstep(.38,.92,abs(q.x)));
  ALBEDO=mix(base,skin,coverage*mx)*(1.-shut*(.56*lash+.06*crease));
  float jaw=(1.-smoothstep(1.532,1.619,head_y))*smoothstep(1.483,1.535,head_y);
  ALBEDO*=1.-.082*jaw;
 }
}
