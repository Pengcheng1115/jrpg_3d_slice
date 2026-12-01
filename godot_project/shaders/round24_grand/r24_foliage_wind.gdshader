shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// Round 24 Unified Vegetation Wind Sway Shader
// Works cleanly on BOTH:
//  1) Route B textured voxel props (oak_tree_vox, pine_tree_vox, wheat_field_vox,
//     grass_patch_vox, barrel_flowers_vox, plaza_stone_flowerbed)
//  2) Procedural vertex-colored foliage (R21UpperGrassAndWheatMesh, R21MidCliffMossShrubsMesh)
// Supports both MeshInstance3D and MultiMeshInstance3D batches with zero root floating.

uniform sampler2D albedo_texture : source_color, filter_nearest, repeat_enable;
uniform bool has_albedo_tex = false;
uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform bool use_vertex_color = true;
uniform float roughness_base : hint_range(0.0, 1.0) = 0.88;
uniform float specular_base : hint_range(0.0, 1.0) = 0.12;

uniform float u_anim_time = -1.0;
uniform float sway_base_y = 0.05;
uniform float sway_height_ref = 1.0;
uniform float sway_amp_xz = 0.085;
uniform float sway_amp_y = 0.015;
uniform float sway_freq = 1.65;
uniform bool world_space_foliage = false;
uniform float gust_wave_tint : hint_range(0.0, 0.35) = 0.15;

varying float v_gust;
varying float v_sway_weight;
varying vec3 v_world_pos;
varying vec3 v_world_n;

float anim_t() {
	return (u_anim_time >= 0.0) ? u_anim_time : TIME;
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	float t = anim_t();
	vec3 inst_world = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;

	float inst_phase = hash21(inst_world.xz * 0.73 + vec2(3.1, 7.7)) * 6.2831853;
	float gust_a = 0.55 + 0.45 * sin(t * 0.75 + dot(world_pos.xz, vec2(0.08, 0.06)));
	float gust_b = 0.78 + 0.22 * cos(t * 1.15 - dot(world_pos.xz, vec2(0.05, -0.09)));
	v_gust = clamp(gust_a * gust_b, 0.18, 1.35);

	vec2 wind_dir = vec2(0.82, 0.57);
	vec2 perp_dir = vec2(-wind_dir.y, wind_dir.x);

	if (!world_space_foliage) {
		float h_mask = clamp((VERTEX.y - sway_base_y) / max(sway_height_ref, 0.05), 0.0, 1.5);
		float h_bend = h_mask * h_mask;
		v_sway_weight = clamp(h_mask, 0.0, 1.0);

		if (h_bend > 0.0005) {
			float primary = sin(t * sway_freq + inst_phase + world_pos.x * 0.18 + world_pos.z * 0.14);
			float flutter = cos(t * (sway_freq * 2.25) + inst_phase * 1.7 + VERTEX.x * 3.4 + VERTEX.z * 2.9) * 0.28;
			float disp = (primary * 0.68 + 0.28 + flutter) * v_gust * sway_amp_xz * h_bend;
			float side = sin(t * (sway_freq * 1.37) + inst_phase * 2.1 + VERTEX.y * 1.5) * v_gust * sway_amp_xz * 0.34 * h_bend;
			vec3 world_delta = vec3(
				wind_dir.x * disp + perp_dir.x * side,
				-abs(disp) * 0.16 * (sway_amp_y / max(sway_amp_xz, 0.01)),
				wind_dir.y * disp + perp_dir.y * side
			);
			VERTEX += mat3(inverse(MODEL_MATRIX)) * world_delta;
		}
	} else {
		// World-space terrain grass/wheat caps & cliff moss/ivy: keep horizontal terrain caps 100% locked
		// against rock cliffs while gently whispering hanging cliff ivy and sweeping sunlit wind-gust waves!
		float is_ivy = 1.0 - smoothstep(0.35, 0.65, abs(NORMAL.y));
		v_sway_weight = 1.0;
		if (is_ivy > 0.05) {
			float ivy_wave = sin(t * 1.85 + world_pos.x * 0.7 + world_pos.y * 1.1) * v_gust * 0.016 * is_ivy;
			VERTEX.x += ivy_wave * wind_dir.x;
			VERTEX.z += ivy_wave * wind_dir.y;
		}
	}

	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 tex_col = has_albedo_tex ? texture(albedo_texture, UV).rgb : vec3(1.0);
	vec3 vc = use_vertex_color ? COLOR.rgb : vec3(1.0);
	vec3 col = tex_col * albedo_color.rgb * vc;

	// Subtle leaf/wheat micro-grain + sunlit wind-gust shimmer
	vec2 q = floor(v_world_pos.xz / 0.08 + 0.001);
	float leaf_grain = (hash21(q + floor(v_world_pos.y / 0.08) * 3.1) - 0.5) * 0.07;
	float gust_sun = (v_gust - 0.62) * gust_wave_tint * v_sway_weight;
	col *= clamp(1.0 + leaf_grain * 0.7 + gust_sun, 0.78, 1.24);

	ALBEDO = clamp(col, vec3(0.015), vec3(0.95));
	ROUGHNESS = clamp(roughness_base + leaf_grain * 0.4, 0.76, 0.96);
	METALLIC = 0.0;
	SPECULAR = specular_base;
}
