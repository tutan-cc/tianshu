shader_type spatial;
render_mode unshaded,cull_disabled;
uniform vec3 dye;
uniform bool evening=false;
uniform bool skin;
varying vec3 pos;
void vertex(){pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
 vec3 v=normalize(CAMERA_POSITION_WORLD-pos);
 if(dot(n,v)<0.)n=-n;
 float day=exp(-abs(pos.z)*.165);
 vec3 key=normalize(vec3(-.46,.68,1.));
 float soft=clamp(.33+.67*dot(n,key),0.,1.);
 float top=clamp(n.y*.73+.27,0.,1.);
 float rim=pow(1.-clamp(dot(n,v),0.,1.),3.);
 vec3 c=dye*(vec3(.51,.465,.425)+vec3(.42,.389,.36)*top+vec3(.52,.55,.61)*soft*day);
 float grain=fract(sin(dot(floor(UV*1200.),vec2(34.91,3.76)))*982.53)-.5;
 c*=1.+grain*(skin?.046:.095);
 c+=vec3(.08,.074,.071)*rim*(soft+.4);
 if(skin){
  c+=vec3(.053,.017,.009)*(1.-top);
  c+=vec3(.066,.049,.04)*pow(max(0.,dot(normalize(v+key),n)),14.);
 }
 if(evening){
  float near_desk=1.-smoothstep(.25,.78,abs(pos.y-.87));
  c*=vec3(.41,.43,.54)+vec3(.18,.29,.46)*top*near_desk;
 }
 c*=.65+.35*smoothstep(0.,.32,pos.y);
 ALBEDO=OUTPUT_IS_SRGB?c:pow(max(c,vec3(0.)),vec3(2.2));
}
