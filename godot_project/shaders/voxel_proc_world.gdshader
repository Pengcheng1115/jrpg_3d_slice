shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

uniform float mortar_strength : hint_range(0.0, 1.0) = 0.22;
uniform float paver_strength : hint_range(0.0, 1.0) = 0.16;
uniform float wood_plank_strength : hint_range(0.0, 1.0) = 0.16;

varying vec3 v_world_pos;
varying vec3 v_world_n;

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

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 base = COLOR.rgb;
	vec3 vp = floor(v_world_pos / 0.04 + 0.001) * 0.04;
	float max_c = max(base.r, max(base.g, base.b));
	float min_c = min(base.r, min(base.g, base.b));
	float chroma = max_c - min_c;
	float r_safe = max(base.r, 0.005);
	float g_over_r = base.g / r_safe;
	float b_over_r = base.b / r_safe;

	// Linear-space classification tuned for srgb_to_linear() vertex colors
	float is_green_hue = smoothstep(0.025, 0.095, base.g - max(base.r, base.b) * 1.18) * step(0.085, base.g);
	float is_rug_fabric = step(0.05, base.r) * (1.0 - smoothstep(0.18, 0.26, g_over_r)) * (1.0 - smoothstep(0.18, 0.26, b_over_r)) * (1.0 - is_green_hue);
	float is_wood = smoothstep(0.22, 0.28, g_over_r) * (1.0 - smoothstep(0.59, 0.66, g_over_r)) * (1.0 - smoothstep(0.26, 0.34, b_over_r)) * (1.0 - smoothstep(0.56, 0.68, base.r)) * (1.0 - is_green_hue) * (1.0 - is_rug_fabric);
	float is_neutral_stone = (1.0 - is_green_hue) * (1.0 - is_rug_fabric) * (1.0 - is_wood) * (1.0 - smoothstep(0.36, 0.46, chroma));

	vec3 col = base;
	float rough = 0.88;
	float spec = 0.18;

	// 1) Meadow Grass -> sunlit natural alpine olive + 0.16m/0.64m tufts + steep slope earth blend
	if (is_green_hue > 0.001) {
		float luma = dot(base, vec3(0.299, 0.587, 0.114));
		vec3 olive_meadow = vec3(
			mix(luma * 0.88, base.r * 1.48 + 0.048, 0.74),
			mix(luma * 0.98, base.g * 0.72 + 0.038, 0.78),
			mix(luma * 0.30, base.b * 0.94 + 0.015, 0.70)
		);
		vec2 q16 = floor(v_world_pos.xz / 0.16);
		vec2 q64 = floor(v_world_pos.xz / 0.64);
		float n16 = hash21(q16);
		float n64 = hash21(q64);
		olive_meadow *= (0.88 + 0.20 * n16 + 0.12 * n64);
		// Rare dry straw/clover fleck
		float dry_fleck = step(0.92, n16) * step(0.55, n64);
		olive_meadow = mix(olive_meadow, vec3(0.22, 0.19, 0.075), dry_fleck * 0.38);

		// Slope dirt/stone transition on steep meadow ledges
		float slope_t = 1.0 - smoothstep(0.68, 0.90, v_world_n.y);
		float n_slope = hash21(floor(vp.xz / 0.08 + vp.y * 0.5));
		vec3 slope_dirt = vec3(0.14, 0.10, 0.065) * (0.85 + 0.26 * n_slope);
		vec3 grass_col = mix(olive_meadow, slope_dirt, slope_t * 0.90);
		col = mix(col, grass_col, is_green_hue);
		rough = mix(rough, 0.94, is_green_hue);
		spec = mix(spec, 0.09, is_green_hue);
	}

	// 2) Wood Planks (tavern floors, benches, bridge timber)
	if (is_wood > 0.001) {
		float micro = (hash31(vp / 0.04) - 0.5) * 0.06;
		vec3 wood_col = col;
		if (v_world_n.y >= 0.55) {
			float plank_w = 0.24;
			float row = floor(vp.z / plank_w);
			float row_f = vp.z - row * plank_w;
			float x_sh = vp.x + mod(row, 3.0) * 0.64;
			float col_id = floor(x_sh / 1.92);
			float col_f = x_sh - col_id * 1.92;
			float seam = max(step(row_f, 0.041), step(col_f, 0.041));
			float plank_var = (hash21(vec2(row, col_id)) - 0.5) * 0.16;
			float grain = (hash21(vec2(floor(vp.x / 0.12), row)) - 0.5) * 0.05;
			wood_col *= (1.0 + plank_var + grain + micro);
			wood_col *= mix(1.0, 1.0 - wood_plank_strength, seam);
			rough = mix(rough, seam > 0.5 ? 0.92 : 0.78, is_wood);
		} else {
			float grain = (hash21(vec2(floor((vp.x + vp.z) / 0.08), floor(vp.y / 0.24))) - 0.5) * 0.10;
			wood_col *= (1.0 + grain + micro);
			rough = mix(rough, 0.82, is_wood);
		}
		col = mix(col, wood_col, is_wood);
		spec = mix(spec, 0.22, is_wood);
	}

	// 3) Woven Carpets / Banners (deep matte fabric weave)
	if (is_rug_fabric > 0.001) {
		float weave = ((mod(floor(vp.x / 0.04) + floor(vp.z / 0.04), 2.0) - 0.5) * 0.05);
		col = mix(col, col * (1.0 + weave), is_rug_fabric);
		rough = mix(rough, 0.96, is_rug_fabric);
		spec = mix(spec, 0.07, is_rug_fabric);
	}

	// 4) Neutral / Warm / Cool Stone Masonry & Flagstone Decks (0.04m voxel quantized)
	if (is_neutral_stone > 0.001) {
		float micro = (hash31(vp / 0.04) - 0.5) * 0.06;
		vec3 stone_col = col;
		// Ground overly bright limestone/marble highlights (~14% glare reduction)
		float white_tame = mix(1.0, 0.85, smoothstep(0.45, 0.78, max_c));
		stone_col *= white_tame;

		if (abs(v_world_n.y) < 0.55) {
			float wall_u = (abs(v_world_n.x) > abs(v_world_n.z)) ? vp.z : vp.x;
			float row = floor(vp.y / 0.32);
			float row_f = vp.y - row * 0.32;
			float u_sh = wall_u + mod(row, 2.0) * 0.32;
			float col_id = floor(u_sh / 0.64);
			float col_f = u_sh - col_id * 0.64;
			float mortar = max(step(row_f, 0.042), step(col_f, 0.042));
			float b_var = (hash21(vec2(col_id, row)) - 0.5) * 0.14;
			float patch_var = (hash21(floor(vec2(u_sh, vp.y) / 1.28)) - 0.5) * 0.07;
			stone_col *= (1.0 + b_var + patch_var + micro);
			stone_col *= mix(1.0, 1.0 - mortar_strength, mortar);
			rough = mix(rough, mix(0.89, 0.97, mortar), is_neutral_stone);
		} else {
			float row = floor(vp.z / 0.64);
			float row_f = vp.z - row * 0.64;
			float x_sh = vp.x + mod(row, 2.0) * 0.32;
			float col_id = floor(x_sh / 0.64);
			float col_f = x_sh - col_id * 0.64;
			float seam = max(step(row_f, 0.042), step(col_f, 0.042));
			float t_var = (hash21(vec2(col_id, row)) - 0.5) * 0.11;
			stone_col *= (1.0 + t_var + micro);
			stone_col *= mix(1.0, 1.0 - paver_strength, seam);
			rough = mix(rough, mix(0.85, 0.95, seam), is_neutral_stone);
		}
		col = mix(col, stone_col, is_neutral_stone);
		spec = mix(spec, 0.15, is_neutral_stone);
	}

	ALBEDO = clamp(col, vec3(0.015), vec3(0.92));
	ROUGHNESS = rough;
	SPECULAR = spec;
}
