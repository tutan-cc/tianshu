shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
uniform float level=1.;
void fragment(){
 ALBEDO=COLOR.rgb*level;
}
