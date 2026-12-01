shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// Stage 3 Stylized Sculpted Warm-Ochre Sandstone Shader (0.04m World-Space Quantized)
// High-relief 3D sedimentary strata, vertical sandstone joints/cracks, and lush shelf moss
// preventing flat "butter-cake" cliff walls while staying crisp in warm sunset & cool shadow.

group_uniforms sandstone_palette;
uniform vec3 warm_lit_ochre : source_color = vec3(0.816, 0.573, 0.306);    // #D0924E
uniform vec3 warm_mid_ochre : source_color = vec3(0.706, 0.447, 0.212);    // #B47236
uniform vec3 deep_amber_rock : source_color = vec3(0.549, 0.333, 0.157);   // #8C5528
uniform vec3 ledge_moss_color : source_color = vec3(0.329, 0.494, 0.216);  // #547E37
uniform float voxel_step : hint_range(0.02, 0.12) = 0.04;
uniform float strata_contrast : hint_range(0.0, 0.55) = 0.36;
uniform float strata_scale_y : hint_range(0.2, 3.0) = 1.35;
uniform float relief_strength : hint_range(0.0, 0.60) = 0.48;

varying vec3 v_world_pos;
varying vec3 v_world_n;
varying vec3 v_vert_col;

float hash31(vec3 p) {
	p = fract(p * vec3(443.897, 441.423, 437.195));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i);
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	return mix(
		mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
		mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y),
		f.z
	);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_vert_col = COLOR.rgb;
}

void fragment() {
	vec3 vp = floor(v_world_pos / voxel_step + 0.0005) * voxel_step;
	vec3 vp_block = floor(v_world_pos / 0.08 + 0.0005) * 0.08;
	float micro_n = hash31(vp / voxel_step);
	float block_grain = hash31(vp_block / 0.08);

	float is_top = smoothstep(0.58, 0.84, v_world_n.y);
	float slope_wall = 1.0 - is_top;
	float is_grass_vert = smoothstep(0.02, 0.08, v_vert_col.g - v_vert_col.r * 1.05);

	// Dual-scale sculpted 3D sedimentary bedding, chipped block ledges & vertical canyon fissures
	float macro_n = noise3(vp_block * vec3(0.14, 0.24, 0.14));
	float detail_n = noise3(vp * 0.68);
	float fine_n = noise3(vp * 1.55);
	float warp_y = vp_block.y * strata_scale_y + macro_n * 2.9 + noise3(vp_block * 0.36) * 1.4;
	float band_id = floor(warp_y * 1.85);
	float band_f = fract(warp_y * 1.85);
	float band_hash = hash31(vec3(band_id, floor(macro_n * 5.0), 1.0));

	float h_seam = pow(1.0 - abs(band_f - 0.5) * 2.0, 2.8);
	float v_fracture = smoothstep(0.62, 0.90, noise3(vp * vec3(0.36, 0.10, 0.36) + vec3(2.1, 0.0, 5.7)));
	float diag_joint = smoothstep(0.68, 0.94, noise3(vp_block * vec3(0.28, 0.28, 0.28) + vec3(7.4, 1.3, 3.2)));
	float crack = clamp(h_seam * 0.72 + v_fracture * 0.55 + diag_joint * 0.35, 0.0, 1.0) * slope_wall;

	vec3 strata_base = mix(deep_amber_rock, warm_lit_ochre, clamp(band_hash * 0.55 + detail_n * 0.45, 0.0, 1.0));
	strata_base = mix(strata_base, warm_mid_ochre, 0.30);
	float rock_top_mask = is_top * (1.0 - is_grass_vert);
	vec3 col = mix(v_vert_col, strata_base, clamp(0.72 * slope_wall + 0.38 * rock_top_mask, 0.0, 1.0));
	col *= 1.0 + slope_wall * strata_contrast * ((band_hash - 0.5) * 0.95 + (detail_n - 0.5) * 0.75);
	col = mix(col, col * 0.60, crack * 0.62);

	// Sunlit horizontal mossy shelves (leaves already-green grass patches rich & vibrant)
	float moss_patch = smoothstep(0.42, 0.72, noise3(vp * 0.42 + vec3(4.2, 0.0, 1.9)));
	col = mix(col, ledge_moss_color, is_top * moss_patch * mix(0.55, 0.22, is_grass_vert));

	col *= 1.0 + (micro_n - 0.5) * 0.08 + (block_grain - 0.5) * 0.06;
	float wet_base = 1.0 - smoothstep(0.0, 2.2, vp.y);
	col = mix(col, col * 0.62, wet_base * 0.58);

	ALBEDO = clamp(col, vec3(0.03), vec3(0.92));
	ROUGHNESS = mix(mix(0.89, 0.80, is_top), 0.52, wet_base * 0.65);
	METALLIC = 0.0;
	SPECULAR = mix(0.11, 0.24, wet_base * 0.65);

	float bump_s = min(relief_strength, 0.48) * (1.0 - is_grass_vert * 0.65);
	vec3 wn = normalize(v_world_n + vec3(
		((detail_n - 0.5) * 0.65 + (fine_n - 0.5) * 0.35 + (v_fracture - 0.3) * 0.35) * bump_s,
		((band_f - 0.5) * 0.72 + (detail_n - 0.5) * 0.38) * bump_s * slope_wall,
		((macro_n - 0.5) * 0.65 + (fine_n - 0.5) * 0.35) * bump_s
	));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
