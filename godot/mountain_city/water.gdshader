shader_type spatial;
render_mode cull_disabled;

uniform float rain_amount : hint_range(0.0, 1.0) = 0.0;
uniform float night_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 sky_tint : source_color = vec4(0.61,0.73,0.81,1.0);

varying vec3 world_pos;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
float cell_random(vec2 p) {
	return fract(sin(dot(p,vec2(61.71,94.17)))*28193.853);
}

void fragment() {
	vec2 p = world_pos.xz;
	float wave = sin(dot(p, vec2(0.37, 0.92)) + TIME * 0.65);
	float ripple = sin(dot(p, vec2(-0.60, 1.61)) - TIME * 1.1);
	ALBEDO = mix(vec3(0.027, 0.145, 0.184), vec3(0.084, 0.312, 0.349),
		0.56 + wave * 0.08 + ripple * 0.043);
	vec2 grid = p*1.8;
	vec2 cell = floor(grid);
	vec2 drift = vec2(cell_random(cell),cell_random(cell+17.0))*0.48+0.26;
	float age = fract(TIME*1.45+cell_random(cell+7.0));
	float dist = length(fract(grid)-drift);
	float ring = (1.0-smoothstep(0.018,0.05,abs(dist-age*0.28)))*(1.0-age);
	float detail = 1.0-smoothstep(0.10,0.52,length(fwidth(grid)));
	float reflection = pow(1.0-abs(dot(normalize(NORMAL),normalize(VIEW))),2.0);
	ALBEDO = mix(ALBEDO,sky_tint.rgb*0.50,rain_amount*(0.30+reflection*0.30));
	ALBEDO += vec3(0.26,0.33,0.38)*ring*rain_amount*detail;
	ALBEDO *= 1.0-night_amount*0.28;
	ROUGHNESS = mix(0.68,0.49,rain_amount);
	SPECULAR = rain_amount*0.35;
}
