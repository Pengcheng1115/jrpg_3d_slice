shader_type spatial;
render_mode blend_mix, cull_back, specular_schlick_ggx;

uniform float is_sea = 0.0;
uniform float time_mood_dim = 1.0;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

varying vec3 v_world_pos;
varying vec3 v_world_n;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.17);
	return fract(p.x * p.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	if (abs(v_world_n.y) > 0.5) {
		float freq = mix(1.15, 0.58, is_sea);
		float amp = mix(0.012, 0.032, is_sea);
		VERTEX.y += sin(v_world_pos.x * freq + TIME * 1.45) * cos(v_world_pos.z * freq * 0.8 + TIME * 1.1) * amp;
	}
}

void fragment() {
	float is_vertical = 1.0 - smoothstep(0.35, 0.65, abs(v_world_n.y));
	// Quantized 0.12m voxel water cells (scroll vertically on waterfall plunges)
	vec2 horiz_q = floor(v_world_pos.xz / 0.12) * 0.12;
	vec2 fall_q = floor(vec2(v_world_pos.z, v_world_pos.y + TIME * 2.2) / 0.12) * 0.12;
	vec2 q = mix(horiz_q, fall_q, is_vertical);

	float scale = mix(1.35, 0.72, is_sea);
	float w1 = sin(q.x * scale * 1.6 + q.y * scale * 0.8 + TIME * 1.35);
	float w2 = cos(q.x * scale * 0.9 - q.y * scale * 1.5 - TIME * 1.05);
	float cell_n = hash21(q) * 0.35;
	float wave = (w1 + w2) * 0.25 + 0.5 + cell_n * 0.28 + is_vertical * 0.18;
	// Stepped stylized bands
	float band = floor(clamp(wave, 0.0, 0.999) * 4.0) / 3.0;

	// Scene depth lookup for shoreline foam
	float depth_raw = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth_raw * 2.0 - 1.0);
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth_raw);
#endif
	vec4 view_pos = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float safe_w = abs(view_pos.w) > 0.0001 ? view_pos.w : 0.0001;
	view_pos.xyz /= safe_w;
	float water_depth = max(0.0, (-view_pos.z) - (-VERTEX.z));

	float edge_foam = step(0.002, water_depth) * (1.0 - smoothstep(0.18, 0.52, water_depth));
	float crest_foam = step(0.84, band) * mix(0.55, 0.35, is_sea);
	float fall_streak = is_vertical * step(0.72, wave);
	float foam = clamp(edge_foam * step(0.32, wave + 0.25) + crest_foam * 0.45 + fall_streak * 0.55, 0.0, 1.0);

	vec3 base = mix(vec3(0.12, 0.42, 0.54), COLOR.rgb, is_sea);
	vec3 deep_teal = mix(vec3(0.06, 0.22, 0.34), vec3(0.04, 0.16, 0.28), is_sea);
	vec3 mid_azure = mix(vec3(0.12, 0.40, 0.52), mix(base * 0.82, vec3(0.13, 0.42, 0.56), 0.42), is_sea);
	vec3 crest_col = mix(vec3(0.22, 0.54, 0.66), vec3(0.20, 0.50, 0.66), is_sea);
	vec3 foam_col = vec3(0.72, 0.86, 0.90);

	vec3 water_col = mix(deep_teal, mid_azure, smoothstep(0.0, 0.65, band));
	water_col = mix(water_col, crest_col, smoothstep(0.65, 1.0, band) * 0.65);
	water_col = mix(water_col, foam_col, foam);
	water_col *= mix(0.30, 1.0, clamp(time_mood_dim, 0.0, 1.0));

	ALBEDO = water_col;
	ROUGHNESS = mix(0.16, 0.72, foam);
	SPECULAR = mix(0.68, 0.22, foam);
	ALPHA = mix(mix(0.84, 0.90, is_sea), 0.95, foam);
}
