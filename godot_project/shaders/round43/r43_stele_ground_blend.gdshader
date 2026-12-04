shader_type spatial;
render_mode cull_back, depth_draw_never, blend_mix, diffuse_burley, specular_disabled;

uniform sampler2D dirt_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D flagstone_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec2 stele_center = vec2(-284.0, -13.5);
uniform vec2 plaza_center = vec2(-304.0, 0.0);
uniform float world_uv_scale = 0.24;

varying vec2 world_xz;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.52;
	for (int i = 0; i < 4; i++) {
		v += amp * value_noise(p);
		p = p * 2.08 + vec2(17.3, 9.2);
		amp *= 0.48;
	}
	return v;
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	world_xz = wp.xz;
}

void fragment() {
	vec2 uv_w = world_xz * world_uv_scale;
	vec3 dirt_c = texture(dirt_tex, uv_w * 1.15).rgb * vec3(0.95, 0.90, 0.80);
	vec3 moss_c = texture(moss_tex, uv_w * 1.35).rgb * vec3(0.86, 0.95, 0.80);
	vec3 grass_c = texture(grass_tex, uv_w * 0.95).rgb * vec3(0.90, 0.98, 0.84);
	vec3 stone_c = texture(flagstone_tex, uv_w * 1.10).rgb * vec3(0.93, 0.94, 0.88);

	float n_macro = fbm(world_xz * 0.24);
	float n_edge = fbm(world_xz * 0.52 + vec2(5.1, -3.7));
	float n_micro = fbm(world_xz * 1.35 + vec2(-9.4, 4.2));
	float n_detail = value_noise(world_xz * 2.35);

	// Organic elliptical earth clearing around Organ Stele (-284, -13.5) with wide multi-frequency ragged boundary
	vec2 rel = world_xz - stele_center;
	vec2 el = vec2(rel.x * 0.66, rel.y * 1.02);
	float d = length(el) + (n_macro - 0.5) * 4.2 + (n_edge - 0.5) * 2.3 + (n_micro - 0.5) * 0.95;

	// Taper dirt strictly inside meadow clearing before road edge so no rectangular mud band hits z=-5.5
	float pad_mask = 1.0 - smoothstep(1.8, 8.8, d);
	float core_dirt = 1.0 - smoothstep(1.0, 4.6, d);
	float moss_belt = smoothstep(1.2, 4.2, d) * (1.0 - smoothstep(4.8, 9.2, d));
	float gravel_speck = smoothstep(0.46, 0.78, n_edge * 0.65 + n_micro * 0.35) * smoothstep(1.8, 6.8, d);

	// Broad jagged transition across circular plaza rim (r ~ 18.0m) & north cobble edge (z ~ -5.54m)
	float edge_warp = (n_macro - 0.5) * 2.2 + (n_edge - 0.5) * 1.55 + (n_micro - 0.5) * 0.75;
	float plaza_d = length(world_xz - plaza_center) + edge_warp * 0.85;
	float road_z = world_xz.y + edge_warp;

	float plaza_clear = smoothstep(17.55, 19.75, plaza_d);
	float road_clear = 1.0 - smoothstep(-7.75, -4.35, road_z);

	// Mossy grass & pale limestone gravel veil gently bridging the outer road/plaza border tiles (0 dark square tile edge!)
	float border_dist = min(abs(plaza_d - 18.18), abs(road_z + 5.58));
	float north_of_road = 1.0 - smoothstep(-5.8, -3.6, world_xz.y + edge_warp * 0.55);
	float border_band = (1.0 - smoothstep(0.0, 1.35, border_dist))
		* smoothstep(16.9, 18.2, length(world_xz - plaza_center))
		* north_of_road;

	// Dissolve dirt edge into grassy tufts/moss instead of sharp ochre border
	float grass_overtake = smoothstep(3.8, 7.6, d) * smoothstep(0.36, 0.72, n_edge);
	vec3 col = mix(grass_c, moss_c, clamp(0.45 + moss_belt * 0.55 + n_detail * 0.16, 0.0, 1.0));
	col = mix(col, dirt_c, clamp(core_dirt * 0.86 + pad_mask * (1.0 - grass_overtake) * 0.24, 0.0, 1.0));
	col = mix(col, stone_c * vec3(0.92, 0.94, 0.86), clamp(gravel_speck * 0.44 + border_band * 0.48, 0.0, 1.0));
	col *= mix(0.93, 1.05, n_detail);

	float uv_fade = smoothstep(0.0, 0.14, UV.x) * (1.0 - smoothstep(0.86, 1.0, UV.x))
		* smoothstep(0.0, 0.16, UV.y) * (1.0 - smoothstep(0.84, 1.0, UV.y));
	float dirt_alpha = clamp(pad_mask * (0.28 + 0.58 * core_dirt) * (0.38 + 0.62 * n_macro), 0.0, 0.86);
	float veil_alpha = border_band * (0.38 + 0.40 * n_edge) * smoothstep(0.28, 0.74, n_micro + 0.25);
	float alpha = max(dirt_alpha * plaza_clear * road_clear, veil_alpha) * uv_fade;

	ALBEDO = col;
	ROUGHNESS = mix(0.96, 0.86, core_dirt * 0.5);
	SPECULAR = 0.02;
	ALPHA = clamp(alpha, 0.0, 0.88);
}
