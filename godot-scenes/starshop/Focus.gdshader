shader_type canvas_item;
uniform sampler2D view:hint_screen_texture,repeat_disable,filter_linear_mipmap;
void fragment(){
 vec2 u=SCREEN_UV;
 vec3 rgb=textureLod(view,u,2.25).rgb;
 rgb*=.94-.29*dot(u-.5,u-.5);
 COLOR=vec4(rgb,1.);
}
