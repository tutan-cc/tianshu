shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform sampler2D behind:hint_screen_texture,filter_linear_mipmap,repeat_disable;
uniform float night=0.;
uniform bool rib=true;
varying vec3 W;
varying vec3 N;
void vertex(){W=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;N=MODEL_NORMAL_MATRIX*NORMAL;}
void fragment(){
 vec3 v=normalize(CAMERA_POSITION_WORLD-W);
 vec3 n=normalize(N);
 float fresnel=pow(1.-abs(dot(v,n)),3.);
 float x=W.x+W.z;
 float ridge=sin(x*246.);
 float slope=cos(x*246.);
 float strength=1.-smoothstep(.0035,.012,fwidth(x));
 vec2 shift=vec2(ridge*.0021*strength,0.);
 vec3 c=textureLod(behind,SCREEN_UV+shift,rib?3.85:0.).rgb;
 if(rib){
  vec3 frost=mix(vec3(.783,.766,.73),vec3(.435,.39,.335),night);
  c=mix(c,frost,.292+.171*fresnel);
  c+=.019*ridge*strength+.086*fresnel+.059*strength*pow(max(slope,0.),5.);
 }else{c=c*.9+.04+.143*fresnel+.054*ridge*strength;}
 float head=pow(max(0.,dot(reflect(-v,n),normalize(vec3(-.45,.24,.856)))),6.);
 if(rib)c+=vec3(.048,.051,.057)*head*(.42+.58*max(slope,0.)*strength)*(1.-.76*night);
 ALBEDO=c;ALPHA=.985;
}
