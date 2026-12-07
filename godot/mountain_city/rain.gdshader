shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	float scale = length(MODEL_MATRIX[0].xyz);
	VERTEX.x += VERTEX.y * 0.15;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(INV_VIEW_MATRIX[0].xyz * scale, 0.0),
		vec4(0.0, scale, 0.0, 0.0),
		vec4(INV_VIEW_MATRIX[2].xyz * scale, 0.0),
		MODEL_MATRIX[3]);
}

void fragment() {
	ALBEDO = vec3(0.76,0.91,1.0);
	float distance_fade = smoothstep(1.4,6.0,length(VERTEX)) * (1.0 - smoothstep(32.0,56.0,length(VERTEX)));
	float edge = clamp(1.0 - abs(UV.x * 2.0 - 1.0),0.0,1.0);
	ALPHA = intensity * edge * max(0.0,sin(UV.y * 3.14159)) * distance_fade * 0.66;
}
