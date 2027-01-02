shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D scene:hint_screen_texture,repeat_disable,filter_linear_mipmap;
uniform float ev=0.;
uniform float warmth=0.;
uniform float night=0.;
float lum(vec3 x){return dot(x,vec3(.23,.683,.087));}
float dither(vec2 p){
 vec3 q=fract(vec3(p.xyx)*vec3(.1031,.1093,.1137));
 q+=dot(q,q.yzx+19.19);
 return fract((q.x+q.y)*q.z)-.5;
}
void fragment(){
 vec2 st=SCREEN_UV;
 vec2 r=(st-.5)*vec2(1.66,1.0);
 float r2=dot(r,r);
 vec2 center=.5+(st-.5)*(.998+.002*r2);
 vec3 raw=textureLod(scene,center,0.).rgb;
 vec3 close=textureLod(scene,center,1.).rgb;
 vec3 mid=textureLod(scene,center,3.3).rgb;
 vec3 wide=textureLod(scene,center,5.65).rgb;
 float y=lum(raw);
 float nearY=lum(close);
 vec3 pic=mix(raw,close,.074+.126*(1.-smoothstep(.06,.43,y)));
 // Slight edge response after suppression of low contrast sensor texture.
 float variance=abs(nearY-lum(mid));
 float fine=1.-smoothstep(.035,.128,abs(y-nearY))*(1.-smoothstep(.012,.048,variance));
 float edge=clamp((y-nearY)*mix(.145,.278,fine),-.016,.019);
 pic+=edge*smoothstep(.015,.182,y);
 float local=lum(mix(wide,mid,.22));
 pic+=clamp((y-local)*.065,-.027,.027);
 float gain=exp2(ev+.009-.231*r2*r2+clamp((.53-local)*.223,-.089,.094));
 pic*=inversesqrt(max(vec3(.07),pic*pic+(1.-pic*pic)/gain));
 pic*=vec3(1.+warmth,1.,1.-warmth*.94);
 float l=lum(pic);
 vec3 fringe=max(vec3(0.),wide-.77)*.078+max(vec3(0.),mid-.829)*.147;
 pic+=fringe+vec3(.024,.028,.035)*smoothstep(.62,.912,local)*(1.-l);
 pic=mix(vec3(l),pic,1.038);
 pic=mix(pic,vec3(.874,.852,.815)+.61*(pic-vec3(.874,.852,.815)),smoothstep(.763,1.,l)*.418);
 pic=(pic-.47)*1.137+.453;
 pic+=vec3(.004,.001,-.001)*smoothstep(.31,.77,l);
 pic+=vec3(.013,.017,.025)*(1.-smoothstep(.0,.282,l));
 pic+=dither(FRAGCOORD.xy)*(.005+.005*(1.-l)+.003*night);
 COLOR=vec4(clamp(pic,0.,1.),1.);
}
