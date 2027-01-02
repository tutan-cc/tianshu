shader_type canvas_item;
render_mode unshaded;
uniform sampler2D frame : hint_screen_texture,filter_linear_mipmap,repeat_disable;
void fragment(){
 vec3 raw=textureLod(frame,SCREEN_UV,0.).rgb;
 vec3 soft=textureLod(frame,SCREEN_UV,2.65).rgb;
 vec3 wide=textureLod(frame,SCREEN_UV,4.38).rgb;
 vec3 bloom=max(soft-.64,vec3(0.))*.165+max(wide-.59,vec3(0.))*.119;
 vec3 rgb=raw+clamp(raw-soft,vec3(-.14),vec3(.14))*.087+bloom;
 vec2 delta=SCREEN_UV-.5;
 rgb=(rgb-.40)*1.044+.40;
 COLOR=vec4(rgb*(1.018-.17*dot(delta,delta)),1.);
}
