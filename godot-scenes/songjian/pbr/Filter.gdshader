shader_type canvas_item;
render_mode unshaded,blend_disabled;
uniform sampler2D frame : hint_screen_texture,repeat_disable,filter_linear_mipmap;
void fragment(){
 // Soften at the target resolution, no second full-resolution pass.
 vec3 c=textureLod(frame,SCREEN_UV,1.24).rgb;
 COLOR=vec4(c,1.);
}
