shader_type spatial;
render_mode cull_back, depth_draw_never, blend_mix, diffuse_burley, specular_disabled;

// Wave 6 World-XZ Seamless Stele & North Road-Verge Blend Shader
// - Dissolves the straight z = -5.54 / -5.50 step & color jump south of the Organ Stele into
//   an organic domain-warped verge of world-XZ flagstones, mossy grit, ochre earth, and meadow grass.
// - Also fades cleanly outside the West Boss Sanctuary circular slate plaza (r <= 18.0m).

uniform sampler2D dirt_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D flagstone_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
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

float fbm3(vec2 p) {
	float v = 0.54 * noise2(p);
	vec2 p1 = vec2(0.80 * p.x - 0.60 * p.y, 0.60 * p.x + 0.80 * p.y) * 2.05 + vec2(13.7, 7.1);
	v += 0.30 * noise2(p1);
	vec2 p2 = vec2(0.80 * p1.x - 0.60 * p1.y, 0.60 * p1.x + 0.80 * p1.y) * 2.10 + vec2(-9.3, 19.4);
	v += 0.16 * noise2(p2);
	return v;
}

varying vec3 v_wpos;

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float n_macro = fbm3(v_wpos.xz * 0.28);
	float n_micro = fbm3(v_wpos.xz * 0.95 + vec2(21.4, -8.6));

	// Keep Boss Sanctuary slate plaza (center (-304, 0), r = 18m) completely clear
	float plaza_d = length(v_wpos.xz - vec2(-304.0, 0.0));
	float plaza_clear = smoothstep(18.08, 19.35, plaza_d);

	// Soft pad perimeter fade so mesh borders never appear
	float edge_x = smoothstep(0.02, 0.16, min(UV.x, 1.0 - UV.x));
	float edge_y_n = smoothstep(0.03, 0.24, UV.y + (n_macro - 0.5) * 0.08);
	float edge_y_s = smoothstep(0.02, 0.22, (1.0 - UV.y) + (n_macro - 0.5) * 0.06);
	float edge_mask = edge_x * edge_y_n * edge_y_s;

	// World-XZ textures matching D1_CobbleApproach_Road & r41_wilderness_terrain_blend
	vec3 flag_col = texture(flagstone_tex, v_wpos.xz * 0.25).rgb * vec3(0.98, 0.97, 0.92);
	float wave = sin(v_wpos.x * 0.13 + sin(v_wpos.z * 0.11) * 1.4) * 0.5 + 0.5;
	flag_col *= mix(vec3(0.95, 0.96, 0.93), vec3(1.03, 1.01, 0.97), wave);

	vec3 dirt_col = texture(dirt_tex, v_wpos.xz * 0.236).rgb * vec3(1.02, 0.93, 0.78);
	vec3 moss_col = texture(moss_tex, v_wpos.xz * 0.24).rgb * vec3(0.76, 0.84, 0.62);
	vec3 grass_col = texture(grass_tex, v_wpos.xz * 0.20).rgb * vec3(0.84, 0.88, 0.69);
	grass_col *= mix(vec3(0.84, 0.88, 0.74), vec3(1.02, 0.95, 0.79), smoothstep(0.24, 0.80, n_macro));

	// Organic domain-warped road verge straddling z = -5.52 (100% opaque right over the z=-5.54..-5.50 step)
	float z_warp = (n_macro - 0.5) * 2.9 + (n_micro - 0.5) * 0.95;
	float verge_z = v_wpos.z + z_warp;
	float to_road = smoothstep(-6.3, -3.9, verge_z);
	float verge_band = smoothstep(-9.8, -6.2, verge_z) * (1.0 - smoothstep(-5.2, -2.9, verge_z));

	// Organic clearing around the Organ Stele (-284, -12.6)
	float d_stele = length((v_wpos.xz - vec2(-284.0, -12.6)) * vec2(0.86, 1.05)) + (n_macro - 0.5) * 2.6;
	float stele_clearing = 1.0 - smoothstep(2.4, 6.2, d_stele);

	vec3 verge_col = mix(dirt_col, moss_col, smoothstep(0.38, 0.74, n_micro) * 0.62);
	vec3 meadow_col = mix(grass_col, verge_col, clamp(stele_clearing * 0.72 + verge_band * 0.76, 0.0, 1.0));
	vec3 out_col = mix(meadow_col, flag_col, to_road);

	// 100% alpha across the seam band z = -7.0..-4.0 (guarantees full occlusion of z=-5.54..-5.50 step), dissolving organically into meadow & road
	float seam_cover = smoothstep(-11.5 + z_warp * 0.5, -7.2, v_wpos.z) * (1.0 - smoothstep(-3.8, -1.6 + z_warp * 0.4, v_wpos.z));
	float stele_alpha = stele_clearing * smoothstep(0.24, 0.62, n_macro * 0.6 + n_micro * 0.4) * 0.86;
	float raw_alpha = max(seam_cover, stele_alpha);

	ALBEDO = out_col;
	ALPHA = clamp(raw_alpha * edge_mask * plaza_clear, 0.0, 1.0);
	ROUGHNESS = 0.95;
}
