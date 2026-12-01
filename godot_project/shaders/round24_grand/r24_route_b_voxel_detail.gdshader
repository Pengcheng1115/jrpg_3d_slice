shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// Round 24 Route B Voxel Material Micro-Detail Shader (Task 4 Lookdev)
// Non-destructive surface enhancement preserving exact palette_v5 albedo_texture (filter_nearest)
// and vertex AO shade without altering voxel geometry.
// Adds procedural micro-detail & normal perturbation for:
//   - Terracotta Roof Tiles (staggered curved shingle rows + edge lip + tile normal)
//   - Wood / Timber / Planks (fine directional grain + plank seams + warm satin roughness)
//   - Stone / Cobble / Masonry (mortar lines + granular stone bump + roughness 0.84..0.96)
//   - Cream Plaster (warm troweled stucco micro-grain)
// Toggle cleanly via `detail_strength` (0.0 = Round 23 baseline, 1.0 = Round 24 lookdev).

uniform sampler2D albedo_texture : source_color, filter_nearest, repeat_enable;
uniform bool has_albedo_tex = true;
uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform bool use_vertex_color = true;

uniform float detail_strength : hint_range(0.0, 1.0) = 1.0;
uniform float base_roughness : hint_range(0.0, 1.0) = 0.88;
uniform float base_metallic : hint_range(0.0, 1.0) = 0.0;
uniform float base_specular : hint_range(0.0, 1.0) = 0.14;

varying vec3 v_world_pos;
varying vec3 v_local_pos;
varying vec3 v_world_n;
varying vec3 v_local_n;
varying vec3 v_world_x_axis;
varying vec3 v_world_z_axis;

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
	v_local_pos = VERTEX;
	v_local_n = NORMAL;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_world_x_axis = normalize((MODEL_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	v_world_z_axis = normalize((MODEL_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
}

void fragment() {
	vec3 tex_col = has_albedo_tex ? texture(albedo_texture, UV).rgb : vec3(1.0);
	vec3 vc = use_vertex_color ? COLOR.rgb : vec3(1.0);
	vec3 base = tex_col * albedo_color.rgb * vc;

	if (detail_strength <= 0.001) {
		ALBEDO = base;
		ROUGHNESS = base_roughness;
		METALLIC = base_metallic;
		SPECULAR = base_specular;
	} else {
		// Classify pure palette surface color (unaffected by vertex AO darkness)
		vec3 cls = has_albedo_tex ? tex_col : vc;
		float max_c = max(cls.r, max(cls.g, cls.b));
		float min_c = min(cls.r, min(cls.g, cls.b));
		float chroma = max_c - min_c;
		float r_over_g = cls.r / max(cls.g, 0.004);
		float g_over_b = cls.g / max(cls.b, 0.004);
		float r_over_b = cls.r / max(cls.b, 0.004);

		float is_green = smoothstep(0.018, 0.065, cls.g - max(cls.r, cls.b) * 1.08);
		float is_blue = smoothstep(0.018, 0.065, cls.b - cls.r * 1.12);
		float is_pink = smoothstep(0.45, 0.62, cls.r) * (1.0 - smoothstep(0.10, 0.24, cls.g)) * smoothstep(0.16, 0.28, cls.b);
		float skip = clamp(max(max(is_green, is_blue), is_pink), 0.0, 1.0);

		// 1) Terracotta Roof Tiles (屋瓦层次) on upward/sloped faces (v_world_n.y > 0.25)
		//    All terracotta_bright/mid/dark have r/g >= 5.22 (while oak/walnut <= 2.56);
		//    bakery_amber has cls.r >= 0.72 (while oak_light <= 0.48).
		float roof_slope = smoothstep(0.22, 0.42, v_world_n.y);
		float red_terra = smoothstep(3.40, 4.60, r_over_g) * smoothstep(1.80, 2.40, r_over_b) * smoothstep(0.11, 0.23, cls.r);
		float amber_roof = smoothstep(0.64, 0.72, cls.r) * smoothstep(1.85, 2.05, r_over_g) * smoothstep(4.20, 4.90, g_over_b);
		float terra_hue = clamp(max(red_terra, amber_roof), 0.0, 1.0);
		float is_roof = terra_hue * roof_slope * (1.0 - skip);

		// 2) Wood / Timber / Planks (oak_light, oak_mid, walnut_timber, dirt_road)
		float wood_hue = smoothstep(1.48, 1.72, r_over_g) * (1.0 - smoothstep(2.85, 3.30, r_over_g))
			* smoothstep(1.28, 1.65, g_over_b) * (1.0 - smoothstep(0.56, 0.68, cls.r));
		float is_wood = wood_hue * (1.0 - is_roof) * (1.0 - skip);

		// 3) Cream Plaster (plaster_cream, plaster_warm, ivory_bone, bone_shadow)
		float plaster_hue = smoothstep(0.38, 0.48, cls.r) * smoothstep(0.24, 0.34, cls.b)
			* smoothstep(1.02, 1.08, r_over_g) * (1.0 - smoothstep(1.30, 1.42, r_over_g))
			* (1.0 - smoothstep(0.30, 0.40, chroma));
		float is_plaster = plaster_hue * (1.0 - is_roof) * (1.0 - is_wood) * (1.0 - skip);

		// 4) Stone / Cobble / Masonry
		float is_stone = (1.0 - skip) * (1.0 - terra_hue) * (1.0 - is_wood) * (1.0 - is_plaster)
			* (1.0 - smoothstep(0.32, 0.46, chroma));

		vec3 vp = floor(v_world_pos / 0.04 + 0.0005) * 0.04;
		float micro_vox = (hash31(vp / 0.04) - 0.5);

		vec3 col_mod = base;
		float rough = base_roughness;
		float spec = base_specular;
		vec3 world_dn = vec3(0.0);

		// --- A. Terracotta Roof Tiles ---
		if (is_roof > 0.01) {
			float row_h = 0.12;
			float row_id = floor((v_local_pos.y + 0.002) / row_h);
			float row_f = fract((v_local_pos.y + 0.002) / row_h);
			float stagger = mod(row_id, 2.0) * 0.5;
			float tile_w = 0.24;
			float ux = v_local_pos.x / tile_w + stagger;
			float uz = v_local_pos.z / tile_w + stagger;
			float tx = fract(ux);
			float tz = fract(uz);

			float arch_x = sin(tx * 3.14159265);
			float arch_z = sin(tz * 3.14159265);
			float arch = mix(max(arch_x, arch_z), arch_x * arch_z, 0.45);
			float seam_x = 1.0 - smoothstep(0.0, 0.14, min(tx, 1.0 - tx));
			float seam_z = 1.0 - smoothstep(0.0, 0.14, min(tz, 1.0 - tz));
			float course_lip = 1.0 - smoothstep(0.0, 0.24, row_f);
			float tile_var = (hash21(vec2(floor(ux) + floor(uz) * 19.0, row_id)) - 0.5) * 0.18;

			float shade_r = (1.0 + tile_var + micro_vox * 0.05) * mix(0.90, 1.08, arch)
				* mix(1.0, 0.78, clamp(max(seam_x, seam_z) * 0.65 + course_lip * 0.72, 0.0, 1.0));
			vec3 roof_col = base * shade_r;

			vec3 local_dn = vec3(cos(tx * 3.14159265) * 0.24, 0.0, cos(tz * 3.14159265) * 0.24);
			vec3 roof_dn = v_world_x_axis * local_dn.x + v_world_z_axis * local_dn.z;

			col_mod = mix(col_mod, roof_col, is_roof);
			rough = mix(rough, mix(0.76, 0.90, max(course_lip, max(seam_x, seam_z))), is_roof);
			spec = mix(spec, 0.22, is_roof);
			world_dn += roof_dn * is_roof;
		}

		// --- B. Wood / Timber / Planks ---
		if (is_wood > 0.01) {
			float is_horiz = step(0.55, abs(v_world_n.y));
			float u_plank = mix(v_local_pos.x, v_local_pos.y, 1.0 - is_horiz);
			float v_plank = mix(v_local_pos.z, v_local_pos.x + v_local_pos.z, 1.0 - is_horiz);
			float plank_w = 0.22;
			float p_id = floor(v_plank / plank_w);
			float p_f = fract(v_plank / plank_w);
			float p_seam = 1.0 - smoothstep(0.0, 0.11, min(p_f, 1.0 - p_f));
			float p_var = (hash21(vec2(p_id, floor(u_plank / 1.4))) - 0.5) * 0.12;
			float grain = (noise2(vec2(u_plank * 3.5, v_plank * 26.0)) - 0.5) * 0.14;
			float grain_grad = noise2(vec2(u_plank * 3.5, v_plank * 26.0 + 0.35)) - noise2(vec2(u_plank * 3.5, v_plank * 26.0 - 0.35));

			vec3 wood_col = base * (1.0 + p_var + grain + micro_vox * 0.04) * mix(1.0, 0.80, p_seam * 0.78);
			vec3 wood_dn = (v_world_x_axis + v_world_z_axis) * (grain_grad * 0.16);

			col_mod = mix(col_mod, wood_col, is_wood);
			rough = mix(rough, mix(0.72, 0.86, clamp(p_seam + abs(grain) * 2.0, 0.0, 1.0)), is_wood);
			spec = mix(spec, 0.22, is_wood);
			world_dn += wood_dn * is_wood;
		}

		// --- C. Cream Plaster ---
		if (is_plaster > 0.01) {
			float stucco_med = noise2(v_world_pos.xz * 4.5 + v_world_pos.y * 3.2) - 0.5;
			float stucco_fine = noise2(v_world_pos.xz * 14.0 - v_world_pos.y * 9.5) - 0.5;
			float dx = noise2(v_world_pos.xz * 14.0 + vec2(0.18, 0.0) + v_world_pos.y) - stucco_fine - 0.5;
			float dz = noise2(v_world_pos.xz * 14.0 + vec2(0.0, 0.18) + v_world_pos.y) - stucco_fine - 0.5;

			vec3 plaster_col = base * (1.0 + stucco_med * 0.055 + stucco_fine * 0.045 + micro_vox * 0.025);
			vec3 plaster_dn = vec3(dx, stucco_fine * 0.3, dz) * 0.10;

			col_mod = mix(col_mod, plaster_col, is_plaster);
			rough = mix(rough, clamp(0.90 + stucco_fine * 0.08, 0.86, 0.96), is_plaster);
			spec = mix(spec, 0.10, is_plaster);
			world_dn += plaster_dn * is_plaster;
		}

		// --- D. Stone / Cobble / Masonry ---
		if (is_stone > 0.01) {
			float is_top = step(0.55, abs(v_world_n.y));
			float wall_u = (abs(v_local_n.x) > abs(v_local_n.z)) ? v_local_pos.z : v_local_pos.x;
			float row = floor(mix(v_local_pos.y, v_local_pos.z, is_top) / 0.28);
			float row_f = fract(mix(v_local_pos.y, v_local_pos.z, is_top) / 0.28);
			float u_sh = mix(wall_u, v_local_pos.x, is_top) + mod(row, 2.0) * 0.26;
			float col_id = floor(u_sh / 0.52);
			float col_f = fract(u_sh / 0.52);

			float seam_r = 1.0 - smoothstep(0.0, 0.09, min(row_f, 1.0 - row_f));
			float seam_c = 1.0 - smoothstep(0.0, 0.06, min(col_f, 1.0 - col_f));
			float mortar = clamp(max(seam_r, seam_c), 0.0, 1.0);
			float block_var = (hash21(vec2(col_id, row)) - 0.5) * 0.12;
			float gran = noise2(v_world_pos.xz * 12.0 + v_world_pos.y * 8.0) - 0.5;

			vec3 stone_col = base * (1.0 + block_var + gran * 0.08 + micro_vox * 0.04) * mix(1.0, 0.80, mortar * 0.78);
			float bevel_u = smoothstep(0.14, 0.0, col_f) - smoothstep(0.86, 1.0, col_f);
			float bevel_v = smoothstep(0.16, 0.0, row_f) - smoothstep(0.84, 1.0, row_f);
			vec3 stone_dn = vec3(bevel_u * 0.16 + gran * 0.12, bevel_v * 0.16 * (1.0 - is_top), bevel_v * 0.16 * is_top + gran * 0.12);

			col_mod = mix(col_mod, stone_col, is_stone);
			rough = mix(rough, mix(0.84, 0.96, clamp(mortar + abs(gran), 0.0, 1.0)), is_stone);
			spec = mix(spec, mix(0.17, 0.09, mortar), is_stone);
			world_dn += stone_dn * is_stone;
		}

		ALBEDO = clamp(mix(base, col_mod, detail_strength), vec3(0.015), vec3(0.96));
		ROUGHNESS = mix(base_roughness, rough, detail_strength);
		METALLIC = base_metallic;
		SPECULAR = mix(base_specular, spec, detail_strength);

		vec3 wn = normalize(v_world_n + world_dn * detail_strength);
		NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	}
}
