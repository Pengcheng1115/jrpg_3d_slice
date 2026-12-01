shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// Round 21 Harbor & Canyon River Water Shader (Adapted to R21 waterfall (22, 14.8) & waterwheel (-29.8, 19.5))

group_uniforms harbor_water_palette;
uniform vec3 deep_water_color : source_color = vec3(0.098, 0.392, 0.486);     // #19647C
uniform vec3 mid_water_color : source_color = vec3(0.173, 0.639, 0.714);      // #2CA3B6
uniform vec3 shallow_ripple_color : source_color = vec3(0.451, 0.875, 0.914); // #73DFE9
uniform vec3 foam_crest_color : source_color = vec3(0.910, 0.984, 0.996);     // #E8FBFE
uniform vec3 sun_glint_color : source_color = vec3(1.000, 0.914, 0.740);      // #FFE9BD
uniform float time_flow_speed : hint_range(0.0, 2.0) = 0.42;
uniform vec2 waterfall_plunge_xz = vec2(22.0, 14.8);
uniform vec2 waterwheel_xz = vec2(-29.8, 19.5);
uniform vec2 harbor_center_xz = vec2(-10.0, 35.0);

varying vec3 v_world_pos;

float wave_height(vec2 p, float t) {
	vec2 fp = vec2(p.x, p.y - t * 2.0);
	float w1 = sin(fp.x * 0.38 + fp.y * 0.28 + t * 1.15);
	float w2 = cos(fp.x * 0.74 - fp.y * 0.62 - t * 0.90);
	float w3 = sin(p.x * 1.32 - p.y * 1.18 + t * 1.38) * 0.45;
	float w4 = cos((fp.x * 0.80 + fp.y * 0.60) * 2.15 + t * 1.60) * 0.28;
	float w5 = sin((p.x * 0.62 - p.y * 0.78) * 2.95 - t * 1.25) * 0.20;
	return (w1 + w2 + w3 + w4 + w5) * 0.26 + 0.5;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME * time_flow_speed;
	vec2 wp = v_world_pos.xz;
	float h = wave_height(wp, t);
	float hx = wave_height(wp + vec2(0.22, 0.0), t);
	float hz = wave_height(wp + vec2(0.0, 0.22), t);

	float wf_dist = length(wp - waterfall_plunge_xz);
	float wf_glow = exp(-pow(wf_dist / 16.0, 2.0));
	float ripple_mod = 0.5 + 0.5 * sin(wp.x * 1.6 + wp.y * 1.4 - t * 1.8);

	float wf_ring = smoothstep(4.6, 2.2, wf_dist) * smoothstep(0.25, 0.78, ripple_mod);
	float ww_dist = length(wp - waterwheel_xz);
	float ww_foam = smoothstep(4.0, 1.6, ww_dist) * smoothstep(0.28, 0.80, ripple_mod);

	float harbor_bright = clamp(wf_glow * 0.50 + exp(-pow(length(wp - harbor_center_xz) / 28.0, 2.0)) * 0.42, 0.0, 1.0);
	vec3 base_col = mix(deep_water_color, mid_water_color, clamp(0.30 + harbor_bright * 0.56, 0.0, 1.0));
	float ripple_band = smoothstep(0.58, 0.86, h);
	vec3 col = mix(base_col, shallow_ripple_color, ripple_band * (0.24 + harbor_bright * 0.20));

	float foam_mask = clamp(wf_ring * 0.76 + ww_foam * 0.62, 0.0, 0.86);
	col = mix(col, foam_crest_color, foam_mask);

	vec3 wn = normalize(vec3((h - hx) * 0.78, 1.0, (h - hz) * 0.78));
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 sun_dir = normalize(vec3(-0.66, 0.42, 0.62));
	vec3 half_vec = normalize(view_dir + sun_dir);
	float spec = pow(max(dot(wn, half_vec), 0.0), 56.0);
	col += sun_glint_color * spec * 0.16 * (1.0 - foam_mask * 0.7);

	// Blend far sea edge softly into canyon atmospheric mist before reaching the 265m horizon backdrop
	float far_dist = length(wp - vec2(-10.0, -8.0));
	float far_mist = smoothstep(140.0, 260.0, far_dist);
	col = mix(col, vec3(0.24, 0.46, 0.56), far_mist * 0.78);

	ALBEDO = clamp(col, vec3(0.04), vec3(0.95));
	ROUGHNESS = mix(mix(0.26, 0.62, foam_mask), 0.78, far_mist);
	METALLIC = 0.04;
	SPECULAR = 0.32;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
