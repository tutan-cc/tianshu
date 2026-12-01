shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// 赌石原石：photogrammetry PBR + 两套“手术”裁剪
// 1) hole_*  ：开窗——在石头表面挖掉一个球缺，露出里面的翡翠芯
// 2) cut_*   ：切开——沿局部 X=平面 丢弃半边，配合剖面网格得到两半

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D orm_tex : filter_linear_mipmap, repeat_enable;

uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float rough_mul = 1.0;
uniform float rough_add = 0.0;
uniform float ao_amount : hint_range(0.0, 1.0) = 0.85;

uniform vec3 hole_center = vec3(0.0, 9999.0, 0.0);
uniform float hole_radius = 0.0;

uniform float cut_x = 9999.0;    // 丢弃 x > cut_x
uniform float cut_x2 = -9999.0;  // 丢弃 x < cut_x2

varying vec3 v_pos;

void vertex() {
	v_pos = VERTEX;
}

void fragment() {
	if (v_pos.x > cut_x || v_pos.x < cut_x2) {
		discard;
	}
	if (hole_radius > 0.0001 && distance(v_pos, hole_center) < hole_radius) {
		discard;
	}

	vec4 base = texture(albedo_tex, UV);
	vec3 orm = texture(orm_tex, UV).rgb;

	ALBEDO = base.rgb * tint.rgb;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0;
	ROUGHNESS = clamp(orm.g * rough_mul + rough_add, 0.05, 1.0);
	METALLIC = orm.b;
	AO = mix(1.0, orm.r, ao_amount);
	AO_LIGHT_AFFECT = 0.0;
}
