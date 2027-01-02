shader_type spatial;
render_mode unshaded;
uniform float hits=0.;
varying vec2 panel_uv;
void vertex(){panel_uv=vec2(.5+VERTEX.x/.596,.5-VERTEX.y/.33);}
void fragment(){
 vec2 p=panel_uv*vec2(1.8,1.)-vec2(.9,.5);
 vec2 g=abs(fract(p*10.+.5)-.5);
 float grid=1.-smoothstep(.003,.022,min(g.x,g.y));
 float ring=1.-smoothstep(.001,.005,abs(length(p)-.245));
 vec3 base=mix(vec3(.024,.065,.136),vec3(.055,.17,.274),exp(-4.*dot(p,p)));
 base+=vec3(.16,.46,.55)*(.12*grid+.36*ring);
 if(panel_uv.y<.12)base=vec3(.017,.036,.076);
 if(panel_uv.y>.902 && panel_uv.y<.929 && panel_uv.x>.05 && panel_uv.x<.95){
  float u=(panel_uv.x-.05)/.9*10.;
  if(fract(u)<.94)base=u<hits?vec3(.98,.74,.15):vec3(.20,.41,.57);
 }
 ALBEDO=base;
}
