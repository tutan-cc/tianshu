shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic;
uniform float light_level=1.;
uniform float shut;
uniform vec2 glance;
uniform mat3 turn;
uniform float lift;
uniform int detail;
void vertex() {
 // Leave the base of the neck inside the collar while following the visitor.
 float w=smoothstep(1.538,1.627,VERTEX.y);
 vec3 center=vec3(0.0,1.592,0.008);
 VERTEX=mix(VERTEX,turn*(VERTEX-center)+center,w);
 VERTEX.xz*=mix(.80,1.,smoothstep(1.51,1.56,VERTEX.y)); VERTEX.y+=lift;
}
void fragment(){
 if (detail==2) {
  vec3 strand=max(vec3(0.001),COLOR.rgb);
  ALBEDO=OUTPUT_IS_SRGB ? pow(strand,vec3(.454545)) : strand;
 } else if (detail==1){
  ALBEDO=texture(atlas,UV).rgb;
 } else {
  vec2 eye=vec2(UV.x<.5?.428:.571,.3342);
  vec2 q=(UV-eye)/vec2(.041,.0181);
  q.y+=abs(q.x)*.07+(UV.x<.5?-1.:1.)*q.x*.27;
  float mask=1.-smoothstep(.78,1.15,length(q));
  vec2 uv=UV-glance*mask*vec2(.0023,.00095);
  vec3 base=texture(atlas,uv).rgb;
  vec3 lid=texture(atlas,vec2(UV.x,eye.y+.031+.004*q.y)).rgb;
  float line=1.-smoothstep(.025,.145,abs(q.y-.23+.22*q.x*q.x));
  ALBEDO=mix(base,lid*(1.-.55*line),shut*mask);
 }
 ALBEDO*=light_level;
}
