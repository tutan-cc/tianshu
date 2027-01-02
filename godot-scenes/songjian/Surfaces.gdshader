shader_type spatial;
render_mode unshaded,cull_disabled;
#include "res://pbr/Probe.gdshaderinc"
// Self-lit fittings, artwork, door numbers and the display. PBR finishes are in pbr/Finish.
uniform sampler2D ink : source_color,filter_linear_mipmap;
uniform sampler2D channel2 : source_color,filter_linear_mipmap;
uniform int mode;
uniform int program=1;
uniform float level=1.;
uniform int room_code=0;
uniform float flash=0.;
varying vec3 W;
varying vec3 N;
void vertex(){
 W=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 N=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
 vec3 c=COLOR.rgb;
 vec3 n=normalize(N),v=normalize(CAMERA_POSITION_WORLD-W);
 vec3 hl=vec3(1.,.84,.628);
 if(mode==8){
  c*=.992;
  if(W.x< -4.1 && W.z> -3. && W.z< -1.7)c*=.834+.115*clamp(n.y+.5,0.,1.);
 }else if(mode==10){
  c*=texture(ink,UV).rgb;
 }else if(mode==11){
  vec2 digit=UV;
  if(room_code==2)digit.x=.125-UV.x;
  digit.x+=.125*float(room_code);
  if(texture(ink,digit).r<.27)discard;
 }else if(mode==13){
  c=vec3(.031,.041,.045);
  if(program==1)c=texture(ink,UV).rgb;
  if(program==2)c=texture(channel2,vec2(.451+clamp((UV.x-.31)*3.83,.0,1.)*.174,.043+clamp((UV.y-.115)*3.35,.0,1.)*.34)).rgb*1.12;
  if(program==3){
   c=vec3(.023,.031,.029);
   float d=length((UV-vec2(.45,.25))*vec2(1.76,1));
   c+=hl*exp(-350.*abs(d-.065-.022*sin(TIME*.95)))*.73;
  }
  float edge=pow(1.-abs(clamp(dot(n,v),-1.,1.)),5.);
  vec3 glass=env_radiance(W,reflect(-v,n),.105);
  float f=clamp((program==0?.084:.026)+.28*edge,0.,.34);
  c=sqrt(max(vec3(.0001),mix(c*c,glass,f)));
 }
 ALBEDO=clamp(c*level+flash*hl,vec3(.002),vec3(1.));
}
