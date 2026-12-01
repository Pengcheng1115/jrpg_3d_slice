shader_type spatial;
render_mode blend_mix, cull_disabled, specular_schlick_ggx;

// Round 24 Living Waterfall Cascade Shader (crest_y = 22.2m, mid_ledge = 12.6m, plunge_y = -0.25m)
// Features:
//  - Layered fast-falling translucent aqua/white foam streaks
//  - Animated crest rollover lip & mid-cliff splash ledge white spray
//  - Glowing plunge basin foam + subtle volumetric surge motion

group_uniforms waterfall_palette;
uniform vec3 deep_aqua_color : source_color = vec3(0.106, 0.525, 0.640);   // #1B86A3
uniform vec3 mid_cyan_color : source_color = vec3(0.322, 0.824, 0.890);    // #52D2E3
uniform vec3 foam_white_color : source_color = vec3(0.955, 0.996, 1.000);  // #F4FEFF
uniform vec3 sunlit_spray_tint : source_color = vec3(1.000, 0.945, 0.840); // #FFF1D6
uniform float flow_speed : hint_range(0.0, 4.0) = 2.05;
uniform float crest_y = 22.2;
uniform float mid_ledge_y = 12.8;
uniform float u_anim_time = -1.0;

varying vec3 v_world_pos;
varying vec3 v_world_n;
varying vec3 v_vert_col;

float anim_t() {
	return (u_anim_time >= 0.0) ? u_anim_time : TIME;
}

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
	float t = anim_t();
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Lock crest top so waterfall never pulls off weir lip; gently surge falling curtain outward (+Z)
	float fall_mask = smoothstep(crest_y, crest_y - 4.0, wp.y);
	float surge = sin(wp.y * 0.65 + t * flow_speed * 3.8 + wp.x * 1.1) * 0.055 * fall_mask;
	vec3 w_delta = vec3(0.0, 0.0, surge);
	VERTEX += (inverse(MODEL_MATRIX) * vec4(w_delta, 0.0)).xyz;

	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_vert_col = COLOR.rgb;
}

void fragment() {
	float t = anim_t();
	vec3 vp = floor(v_world_pos / 0.04 + 0.0005) * 0.04;
	float flow_fast = vp.y + t * flow_speed * 3.10;
	float flow_med = vp.y + t * flow_speed * 1.95;
	float flow_fine = vp.y + t * flow_speed * 4.25;
	float sway_x = sin(vp.y * 0.85 - t * 3.6) * 0.19;

	float streak_a = noise2(vec2((vp.x + sway_x) * 2.5 + vp.z * 0.7, flow_fast * 0.42));
	float streak_b = noise2(vec2((vp.x - sway_x) * 5.0 - vp.z * 1.1, flow_med * 0.90 + 3.1));
	float streak_c = noise2(vec2(vp.x * 7.8 + 2.3, flow_fine * 1.25));
	float veil_n = noise2(vec2(vp.x * 1.7 + 1.4, flow_med * 0.56));

	float rib = pow(clamp(streak_a * 0.46 + streak_b * 0.36 + streak_c * 0.18, 0.0, 1.0), 1.18);

	// Crest rollover white water (Y ~ 20.5..22.2)
	float crest_pulse = 0.82 + 0.18 * sin(t * 5.2 + vp.x * 2.4);
	float crest_foam = smoothstep(crest_y - 2.0, crest_y - 0.1, vp.y) * crest_pulse;

	// Mid-cliff splash shelf white spray (Y ~ 12.6)
	float mid_pulse = 0.80 + 0.20 * cos(t * 6.0 - vp.x * 3.1);
	float mid_foam = exp(-pow((vp.y - mid_ledge_y) / 1.35, 2.0)) * mid_pulse;

	// Plunge basin churning foam (Y <= 3.2)
	float base_pulse = 0.82 + 0.18 * sin(t * 4.8 + vp.x * 1.9);
	float base_foam = (1.0 - smoothstep(0.0, 3.3, vp.y)) * base_pulse;

	float streak_foam = smoothstep(0.49, 0.77, rib) * 0.92;
	float foam_mask = clamp(streak_foam + crest_foam * 0.66 + mid_foam * 0.86 + base_foam * 0.90, 0.0, 1.0);

	vec3 water_col = mix(deep_aqua_color, mid_cyan_color, clamp(rib * 1.25 + veil_n * 0.22, 0.0, 1.0));
	vec3 foam_lit = mix(foam_white_color, sunlit_spray_tint, (crest_foam * 0.35 + mid_foam * 0.25));
	vec3 final_col = mix(water_col, foam_lit, foam_mask);
	final_col = mix(final_col, final_col * v_vert_col, 0.12);

	float edge_fade = smoothstep(0.0, 0.16, abs(UV.x - 0.5) < 0.5 ? (0.5 - abs(UV.x - 0.5)) * 2.0 : 1.0);
	ALBEDO = clamp(final_col, vec3(0.06), vec3(0.99));
	ALPHA = clamp(mix(0.64, 0.96, foam_mask) * (0.74 + 0.26 * edge_fade) * (0.82 + 0.18 * veil_n), 0.42, 0.97);
	ROUGHNESS = mix(0.14, 0.52, foam_mask);
	METALLIC = 0.0;
	SPECULAR = 0.58;
	EMISSION = final_col * mix(0.08, 0.24, foam_mask);

	vec3 wn = normalize(v_world_n + vec3((streak_a - 0.5) * 0.32, (streak_b - 0.5) * 0.22, (streak_c - 0.5) * 0.16));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
