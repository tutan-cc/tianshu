shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene:hint_screen_texture,filter_linear;
void fragment(){
 vec2 q=SCREEN_UV-.5;
 vec3 rgb=texture(scene,SCREEN_UV).rgb;
 rgb=rgb*.955+.018;
 rgb=mix(vec3(dot(rgb,vec3(.27,.63,.10))),rgb,.94);
 float grain=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.005837))));
 COLOR=vec4(rgb*(1.014-.184*dot(q,q))+(grain-.5)*.014,1.);
}
