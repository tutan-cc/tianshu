shader_type spatial;
render_mode cull_disabled;

uniform float after_dark : hint_range(0.0, 1.0) = 0.0;
uniform float rain_wetness : hint_range(0.0, 1.0) = 0.0;
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1,311.7))) * 43758.5453);
}

float noise2(vec2 p) {
	vec2 cell = floor(p);
	vec2 u = fract(p);
	u = u*u*(3.0-2.0*u);
	return mix(mix(hash(cell),hash(cell+vec2(1.,0.)),u.x),
		mix(hash(cell+vec2(0.,1.)),hash(cell+vec2(1.)),u.x),u.y);
}

// Integrate a repeating window shape across a pixel. Narrow frames remain
// stable while the glazing retains its contrast into the middle distance.
float interval_integral(float at, float lo, float hi) {
	return floor(at)*(hi-lo) + clamp(fract(at)-lo,0.0,hi-lo);
}

float coverage(float at, float size, float lo, float hi) {
	float span = max(size,0.004);
	return (interval_integral(at+span*0.5,lo,hi)-interval_integral(at-span*0.5,lo,hi))/span;
}

void fragment() {
	float type = UV2.x;
	float identity = UV2.y;
	vec3 pigment = COLOR.rgb;
	float luminance = dot(pigment, vec3(0.2126,0.7152,0.0722));
	pigment = clamp(mix(vec3(luminance),pigment,1.24),0.0,1.0);
	if (OUTPUT_IS_SRGB) {
		pigment *= 0.78;
	}
	vec2 plaster_uv = UV*vec2(1.0,0.88);
	float plaster = noise2(plaster_uv*0.55);
	float grit_fade = 1.0-smoothstep(0.025,0.145,length(fwidth(plaster_uv)));
	float grain = noise2(plaster_uv*10.0);
	ALBEDO = pigment * (0.94 + 0.13*plaster + (grain-0.5)*0.055*grit_fade);
	ROUGHNESS = 0.91;
	bool brick = type > 8.5 && type < 9.5;
	if (brick) {
		float row = floor(UV.y * 7.0);
		vec2 t = fract(vec2(UV.x * 3.7 + mod(row, 2.0) * 0.5, UV.y * 7.0));
		float joint = smoothstep(0.008, 0.09, min(min(t.x, 1.0 - t.x), min(t.y, 1.0 - t.y)));
		float fade = min(1.0, max(length(fwidth(UV)), 0.01) * 3.5);
		ALBEDO *= mix(mix(1.15, 0.83 + hash(vec2(floor(UV.x * 3.7), row)) * 0.26, joint), 0.99, fade);
		type = 1.0;
	}
	if (type > 0.49 && type < 4.5) {
		vec2 grid = UV / vec2(type > 3.5 ? 3.8 : 2.38, type > 3.5 ? 3.8 : 3.05);
		vec2 local = fract(grid);
		vec2 cell = floor(grid) + vec2(identity, identity * 4.39);
		float variation = hash(cell);
		float window_x = type > 3.5 ? 0.39 : 0.28;
		float window_y = type > 3.5 ? 0.38 : 0.30;
		vec2 pixel = max(fwidth(grid),vec2(0.006));
		float win = coverage(grid.x,pixel.x,0.5-window_x,0.5+window_x)
			* coverage(grid.y,pixel.y,0.54-window_y,0.54+window_y);
		float pane = coverage(grid.x,pixel.x,0.534-window_x,0.466+window_x)
			* coverage(grid.y,pixel.y,0.568-window_y,0.512+window_y);
		float rail_x = coverage(grid.x,pixel.x,0.486,0.514);
		float rail_y = coverage(grid.y,pixel.y,0.60,0.62);
		float glazing = pane*(1.0-rail_x)*(1.0-rail_y);
		float course = coverage(grid.y,pixel.y,0.942,0.984);
		float sill = coverage(grid.x,pixel.x,0.465-window_x,0.535+window_x)
			* coverage(grid.y,pixel.y,0.507-window_y,0.530-window_y);
		vec3 glass = type > 3.5 ? vec3(0.075,0.129,0.158) : vec3(0.045,0.059,0.064);
		glass *= 0.81+0.45*variation+local.y*0.27;
		ALBEDO *= 1.0-course*0.15;
		ALBEDO = mix(ALBEDO,pigment*1.13,win);
		ALBEDO = mix(ALBEDO,glass,glazing);
		ALBEDO = mix(ALBEDO,pigment*0.67,sill*0.89);
		EMISSION = vec3(0.90,0.53,0.23)*glazing*step(0.76,variation)*after_dark*0.55;
		ROUGHNESS = mix(0.90,0.44,glazing);
	} else if (type > 4.5 && type < 5.5) {
		float row = floor(UV.y / 0.55);
		vec2 t = fract(vec2(UV.x / 0.9 + mod(row,2.0)*0.5, UV.y/0.55));
		float joint = smoothstep(0.0, 0.04, min(min(t.x,1.0-t.x),min(t.y,1.0-t.y)));
		ALBEDO *= mix(0.71, 0.88 + hash(vec2(floor(UV.x / 0.9),row))*0.22, joint);
	} else if (type > 15.5 && type < 16.5) {
		float reflection = pow(1.0-abs(dot(normalize(NORMAL),normalize(VIEW))),2.0);
		vec2 grid = UV/vec2(2.15,3.65);
		vec2 pixel = max(fwidth(grid),vec2(0.005));
		float pane = coverage(grid.x,pixel.x,0.035,0.965)
			* coverage(grid.y,pixel.y,0.030,0.970);
		ALBEDO = mix(pigment*0.47,pigment*(0.72+reflection*0.43),pane);
		ROUGHNESS = mix(0.50,0.24,pane);
		METALLIC = mix(0.25,0.45,pane);
		EMISSION = pigment*pane*after_dark*0.14;
	} else if (type > 16.5 && type < 17.5) {
		vec2 grid = UV/vec2(1.10,1.75);
		vec2 pixel = max(fwidth(grid),vec2(0.005));
		float panels = coverage(grid.x,pixel.x,0.13,0.87)
			* coverage(grid.y,pixel.y,0.12,0.88);
		float mullion = coverage(grid.x,pixel.x,0.46,0.54);
		panels *= 1.0-mullion;
		ALBEDO = mix(pigment*0.57,pigment*1.15,panels);
		EMISSION = pigment*panels*after_dark*0.43;
	} else if (type > 17.5 && type < 18.5) {
		ALBEDO = pigment * 0.68;
		EMISSION = vec3(1.0,0.48,0.14) * after_dark * 2.4;
	} else if (type > 12.5 && type < 15.5) {
		vec2 at = world_pos.xz;
		float gravel = noise2(at*8.5);
		float patch = noise2(at*0.62)*0.66 + noise2(at*0.13)*0.34;
		float fine = 1.0-smoothstep(0.045,0.30,length(fwidth(at)));
		ALBEDO = pigment*(0.85+patch*0.29+(gravel-0.5)*fine*0.105);
		float pavement = step(type,14.5);
		float pools = smoothstep(0.49,0.65,noise2(at*0.72)*0.59 + noise2(at*0.26)*0.41);
		float wetness = rain_wetness * pavement;
		float fresnel = pow(1.0-abs(dot(normalize(NORMAL), normalize(VIEW))),3.0);
		ALBEDO *= 1.0 - wetness * (0.24 + pools*0.13);
		ALBEDO += vec3(0.12,0.16,0.20) * wetness * pools * (0.28 + fresnel*0.67);
		ROUGHNESS = mix(ROUGHNESS,0.35-pools*0.19,wetness);
		SPECULAR = mix(0.30,0.7,wetness);
		if (type > 13.5 && type < 14.5) {
			vec2 grid = at/vec2(1.45,0.85);
			vec2 pixel = max(fwidth(grid),vec2(0.005));
			float mortar = coverage(grid.x,pixel.x,0.018,0.982)
				* coverage(grid.y,pixel.y,0.028,0.972);
			ALBEDO *= mix(0.74,1.0,mortar);
		}
	} else if (type > 10.5 && type < 12.5) {
		bool lobby = type > 11.5;
		vec2 cell = UV / (lobby ? vec2(1.85,4.60) : vec2(1.42,3.56));
		vec2 tile = fract(cell);
		vec2 aa = max(fwidth(cell),vec2(0.005));
		float vertical = coverage(cell.x,aa.x,0.044,0.956);
		float horizontal = coverage(cell.y,aa.y,0.040,0.96);
		float pane = vertical * horizontal;
		float reflection = pow(1.0-abs(dot(normalize(NORMAL),normalize(VIEW))),2.0);
		float sky_tint = mix(0.22,0.71,smoothstep(0.0,1.0,tile.y));
		vec3 glass = mix(vec3(0.038,0.107,0.155),vec3(0.08,0.29,0.38),sky_tint + reflection*0.19);
		float floor_style = hash(floor(cell) + vec2(identity));
		glass *= 0.79 + floor_style*0.39;
		if (lobby) {
			float interior = smoothstep(0.22,0.68,tile.y) * (0.21+0.31*floor_style);
			glass = mix(glass,vec3(0.42,0.24,0.105),interior);
		}
		ALBEDO = mix(pigment*0.70,glass,pane);
		METALLIC = mix(0.52,lobby ? 0.22 : 0.49,pane);
		ROUGHNESS = mix(0.47,0.21,pane);
		float lights = lobby ? 0.48 : step(0.79,floor_style)*0.45;
		EMISSION = vec3(0.85,0.47,0.19) * lights * pane * after_dark;
	} else if (type > 9.5 && type < 10.5) {
		ALBEDO *= 0.94 + cos(UV.y * 132.0) * 0.075;
	} else if (type > 5.5 && type < 6.5) {
		vec2 t = UV * vec2(2.1, 1.45);
		float rib = sin(t.x * 6.2831) * 0.07 + sin(t.y * 6.2831) * 0.035;
		ALBEDO *= 1.0 + rib;
	}
}
