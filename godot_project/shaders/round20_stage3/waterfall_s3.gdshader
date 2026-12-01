shader_type spatial;
render_mode blend_mix, cull_disabled, specular_schlick_ggx;

// Stage 3 Stylized Flowing Waterfall Ribbon Shader (Dual-Speed Parallax + Pulsing Splash Foam)
// Renders semi-translucent layered rushing cascades, shimmering cyan streaks & organic foam plumes.

group_uniforms waterfall_palette;
uniform vec3 deep_aqua_color : source_color = vec3(0.118, 0.545, 0.655);   // #1E8BA7
uniform vec3 mid_cyan_color : source_color = vec3(0.322, 0.816, 0.882);    // #52D0E1
uniform vec3 foam_white_color : source_color = vec3(0.945, 0.992, 1.000);  // #F1FDFF
uniform float flow_speed : hint_range(0.0, 4.0) = 1.75;

varying vec3 v_world_pos;
varying vec3 v_world_n;
varying vec3 v_vert_col;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 43.21);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_vert_col = COLOR.rgb;
}

void fragment() {
	vec3 vp = floor(v_world_pos / 0.04 + 0.0005) * 0.04;
	float flow_fast = vp.y + TIME * flow_speed * 2.85;
	float flow_slow = vp.y + TIME * flow_speed * 1.45;
	float sway_x = sin(vp.y * 0.9 - TIME * 3.8) * 0.18;

	// Dual-speed scrolling rushing water streaks + churning horizontal foam ribbons
	float streak_a = noise2(vec2((vp.x + sway_x) * 2.6 + vp.z * 0.8, flow_fast * 0.44));
	float streak_b = noise2(vec2((vp.x - sway_x) * 5.2 - vp.z * 1.2, flow_slow * 0.95 + 3.1));
	float veil_n = noise2(vec2(vp.x * 1.8 + 1.4, flow_slow * 0.62));
	float rib = pow(clamp(streak_a * 0.56 + streak_b * 0.44, 0.0, 1.0), 1.25);

	// Crest lip, stepped cascade ledge splash (Y~13.5), & pulsing harbor plunge pool foam (Y<2.6)
	float crest_foam = smoothstep(20.0, 21.8, vp.y);
	float mid_foam = exp(-pow((vp.y - 13.4) / 1.15, 2.0));
	float base_pulse = 0.85 + 0.15 * sin(TIME * 4.2 + vp.x * 1.7);
	float base_foam = (1.0 - smoothstep(0.0, 2.8, vp.y)) * base_pulse;
	float foam_mask = clamp(smoothstep(0.52, 0.78, rib) * 0.88 + crest_foam * 0.58 + mid_foam * 0.78 + base_foam * 0.84, 0.0, 1.0);

	vec3 water_col = mix(deep_aqua_color, mid_cyan_color, clamp(rib * 1.2 + veil_n * 0.2, 0.0, 1.0));
	vec3 final_col = mix(water_col, foam_white_color, foam_mask);
	final_col = mix(final_col, final_col * v_vert_col, 0.15);

	float edge_fade = smoothstep(0.0, 0.16, abs(UV.x - 0.5) < 0.5 ? (0.5 - abs(UV.x - 0.5)) * 2.0 : 1.0);
	ALBEDO = clamp(final_col, vec3(0.06), vec3(0.98));
	ALPHA = clamp(mix(0.62, 0.95, foam_mask) * (0.72 + 0.28 * edge_fade) * (0.80 + 0.20 * veil_n), 0.40, 0.96);
	ROUGHNESS = mix(0.16, 0.56, foam_mask);
	METALLIC = 0.0;
	SPECULAR = 0.56;
	EMISSION = final_col * mix(0.06, 0.16, foam_mask);

	vec3 wn = normalize(v_world_n + vec3((streak_a - 0.5) * 0.28, (streak_b - 0.5) * 0.18, (veil_n - 0.5) * 0.12));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
