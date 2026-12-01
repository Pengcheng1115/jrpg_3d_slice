shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// Stage 2.5 Main Plaza Warm Sandstone Cobblestone Shader (0.04m World-Space Voxel Quantized)
// Fixes washed-out white plaza floor with rich golden sandstone bricks, deep warm-brown mortar,
// concentric cobblestone rings around the octagonal fountain, and organic west-edge moss/grass.

group_uniforms sandstone_palette;
uniform vec3 stone_warm_a : source_color = vec3(0.788, 0.643, 0.431);      // #C9A46E
uniform vec3 stone_warm_b : source_color = vec3(0.875, 0.741, 0.518);      // #DFBD84
uniform vec3 stone_weathered : source_color = vec3(0.667, 0.525, 0.341);   // #AA8657
uniform vec3 mortar_color : source_color = vec3(0.416, 0.294, 0.204);      // #6A4B34
uniform vec3 moss_color_dark : source_color = vec3(0.286, 0.435, 0.180);   // #496F2E
uniform vec3 moss_color_lit : source_color = vec3(0.443, 0.588, 0.251);    // #719640

group_uniforms plaza_layout;
uniform vec2 fountain_center_xz = vec2(-0.3, -1.7);
uniform float fountain_ring_inner_r = 1.95;
uniform float fountain_ring_outer_r = 5.65;
uniform float west_moss_x = -12.5;
uniform float west_moss_band = 1.8;
uniform vec2 balustrade_p0 = vec2(-11.4, 9.0);
uniform vec2 balustrade_p1 = vec2(-9.4, -2.5);
uniform vec2 balustrade_p2 = vec2(-5.8, -13.0);
uniform float bevel_strength : hint_range(0.0, 0.45) = 0.22;

varying vec3 v_world_pos;
varying vec3 v_world_n;
varying vec3 v_vert_col;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float hash31(vec3 p) {
	p = fract(p * vec3(443.897, 441.423, 437.195));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

float dist_point_to_seg(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float denom = max(dot(ab, ab), 0.0001);
	float t = clamp(dot(p - a, ab) / denom, 0.0, 1.0);
	return length(p - (a + ab * t));
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_vert_col = COLOR.rgb;
}

void fragment() {
	// 0.04m voxel quantization in world space
	vec3 vp = floor(v_world_pos / 0.04 + 0.0005) * 0.04;
	float micro_n = hash31(vp / 0.04);

	// Top horizontal pavers vs vertical curb/step masonry
	float is_top = smoothstep(0.45, 0.72, v_world_n.y);

	// 1. Staggered running-bond rectangular sandstone cobbles (0.56m x 0.36m)
	float brick_w = 0.56;
	float brick_d = 0.36;
	float groove_w = 0.056;
	float row_id = floor(vp.z / brick_d);
	float row_f = vp.z - row_id * brick_d;
	float x_shift = vp.x + mod(row_id, 2.0) * (brick_w * 0.5);
	float col_id = floor(x_shift / brick_w);
	float col_f = x_shift - col_id * brick_w;

	float rect_seam_z = 1.0 - smoothstep(0.0, groove_w, min(row_f, brick_d - row_f));
	float rect_seam_x = 1.0 - smoothstep(0.0, groove_w, min(col_f, brick_w - col_f));
	float rect_mortar = clamp(max(rect_seam_z, rect_seam_x), 0.0, 1.0);
	float rect_id_hash = hash21(vec2(col_id, row_id));

	vec2 rect_bevel = vec2(
		smoothstep(groove_w * 2.2, 0.0, col_f) - smoothstep(brick_w - groove_w * 2.2, brick_w, col_f),
		smoothstep(groove_w * 2.2, 0.0, row_f) - smoothstep(brick_d - groove_w * 2.2, brick_d, row_f)
	);

	// 2. Concentric radial cobblestone rings around the octagonal fountain
	vec2 d_ft = vp.xz - fountain_center_xz;
	float r_ft = length(d_ft);
	float ring_band_w = 0.40;
	float ring_id = floor(r_ft / ring_band_w);
	float ring_f = r_ft - ring_id * ring_band_w;
	float ang = atan(d_ft.y, d_ft.x) + 3.14159265;
	float ring_circum = max(6.2831853 * max(r_ft, 1.2), 1.0);
	float arc_count = max(10.0, floor(ring_circum / 0.44));
	float arc_step = 6.2831853 / arc_count;
	float ang_sh = mod(ang + mod(ring_id, 2.0) * (arc_step * 0.5), 6.2831853);
	float arc_id = floor(ang_sh / arc_step);
	float arc_f_m = (ang_sh - arc_id * arc_step) * max(r_ft, 1.0);
	float arc_len_m = arc_step * max(r_ft, 1.0);

	float rad_seam_r = 1.0 - smoothstep(0.0, 0.056, min(ring_f, ring_band_w - ring_f));
	float rad_seam_a = 1.0 - smoothstep(0.0, 0.056, min(arc_f_m, arc_len_m - arc_f_m));
	float rad_mortar = clamp(max(rad_seam_r, rad_seam_a), 0.0, 1.0);
	float rad_id_hash = hash21(vec2(arc_id + 17.0, ring_id + 31.0));

	vec2 rad_dir = r_ft > 0.01 ? (d_ft / r_ft) : vec2(1.0, 0.0);
	vec2 tan_dir = vec2(-rad_dir.y, rad_dir.x);
	float bevel_r = smoothstep(0.11, 0.0, ring_f) - smoothstep(ring_band_w - 0.11, ring_band_w, ring_f);
	float bevel_a = smoothstep(0.11, 0.0, arc_f_m) - smoothstep(arc_len_m - 0.11, arc_len_m, arc_f_m);
	vec2 rad_bevel = rad_dir * bevel_r + tan_dir * bevel_a;

	float conc_mask = smoothstep(fountain_ring_inner_r - 0.25, fountain_ring_inner_r + 0.15, r_ft)
		* (1.0 - smoothstep(fountain_ring_outer_r - 0.45, fountain_ring_outer_r + 0.35, r_ft));

	// Vertical wall masonry fallback for curb edges / steps
	float wall_u = (abs(v_world_n.x) > abs(v_world_n.z)) ? vp.z : vp.x;
	float w_row = floor(vp.y / 0.28);
	float w_row_f = vp.y - w_row * 0.28;
	float w_u_sh = wall_u + mod(w_row, 2.0) * 0.24;
	float w_col = floor(w_u_sh / 0.48);
	float w_col_f = w_u_sh - w_col * 0.48;
	float wall_mortar = max(step(w_row_f, 0.044), step(w_col_f, 0.044));
	float wall_hash = hash21(vec2(w_col, w_row));

	float mortar = mix(wall_mortar, mix(rect_mortar, rad_mortar, conc_mask), is_top);
	float brick_h = mix(wall_hash, mix(rect_id_hash, rad_id_hash, conc_mask), is_top);
	vec2 bevel_xz = mix(vec2(0.0), mix(rect_bevel, rad_bevel, conc_mask), is_top);

	// Warm sandstone cobble coloration with subtle weathering patches
	float macro_weather = hash21(floor(vp.xz / 1.92));
	vec3 stone_col = mix(stone_warm_a, stone_warm_b, brick_h);
	stone_col = mix(stone_col, stone_weathered, smoothstep(0.58, 0.96, macro_weather) * 0.48);
	stone_col *= (0.94 + (micro_n - 0.5) * 0.12);

	// 3. West parapet & building-footing moss / edge-grass transition
	float d_west_band = 1.0 - smoothstep(0.35, west_moss_band, abs(vp.x - west_moss_x));
	float d_bal = min(
		dist_point_to_seg(vp.xz, balustrade_p0, balustrade_p1),
		dist_point_to_seg(vp.xz, balustrade_p1, balustrade_p2)
	);
	float d_bal_band = 1.0 - smoothstep(0.20, 1.45, d_bal);
	// Vertex green boost (optional paint hint on building roots / wall edges)
	float vert_moss_hint = clamp((v_vert_col.g - max(v_vert_col.r, v_vert_col.b)) * 2.5, 0.0, 1.0);
	float edge_prox = max(max(d_west_band, d_bal_band), vert_moss_hint);

	float moss_noise = hash21(floor(vp.xz / 0.16)) * 0.65 + hash21(floor(vp.xz / 0.48)) * 0.35;
	// Prefer growing moss in mortar seams and near west wall edge
	float moss_mask = smoothstep(0.32, 0.78, edge_prox * (0.58 + 0.55 * moss_noise + mortar * 0.35)) * is_top;
	vec3 moss_col = mix(moss_color_dark, moss_color_lit, hash21(floor(vp.xz / 0.12)));

	vec3 lit_paver = mix(stone_col, mortar_color * (0.92 + 0.14 * micro_n), mortar * 0.92);
	vec3 final_albedo = mix(lit_paver, moss_col, moss_mask * 0.85);

	// Crisp stepped normal bevel along cobble rims to catch low-angle golden sunlight
	vec3 world_n_perturbed = normalize(v_world_n + vec3(bevel_xz.x, 0.0, bevel_xz.y) * bevel_strength * (1.0 - moss_mask));
	NORMAL = normalize((VIEW_MATRIX * vec4(world_n_perturbed, 0.0)).xyz);

	// Strictly matte sandstone (zero bleached glare!)
	float rough = mix(0.84, 0.91, brick_h);
	rough = mix(rough, 0.96, clamp(mortar + moss_mask * 0.8, 0.0, 1.0));
	float spec = mix(0.16, 0.10, clamp(mortar * 0.9 + moss_mask * 0.85, 0.0, 1.0));

	ALBEDO = clamp(final_albedo, vec3(0.02), vec3(0.88));
	ROUGHNESS = clamp(rough, 0.84, 0.96);
	SPECULAR = clamp(spec, 0.10, 0.16);
	METALLIC = 0.0;
}
