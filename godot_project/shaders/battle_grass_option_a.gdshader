shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, ambient_light_disabled, skip_vertex_transform;

// Round 7 Option A Battle Grass Shader:
// - 4 shades from yellow-green to dark olive matching painted battle backdrop (#394B23 .. #B2BA56)
// - Darkened roots (ground AO integration) & lightened sunlit tips
// - Traveling wind gust sweep: bends blades AND sweeps a brighter sunlit chartreuse sheen across the meadow
// - Backlit & grazing sun translucency so light shines through thin curved blades
// - Optimized with skip_vertex_transform (zero inverse(MODEL_MATRIX))

uniform vec3 shade_dark : source_color = vec3(0.224, 0.294, 0.137);       // #394B23
uniform vec3 shade_moss : source_color = vec3(0.349, 0.427, 0.169);       // #596D2B
uniform vec3 shade_meadow : source_color = vec3(0.506, 0.580, 0.224);     // #819439
uniform vec3 shade_yellow_green : source_color = vec3(0.698, 0.729, 0.337); // #B2BA56
uniform vec3 tip_bright_tint : source_color = vec3(0.824, 0.855, 0.467);  // #D2DA77
uniform vec3 root_shadow_tint : source_color = vec3(0.149, 0.204, 0.086); // #263416

uniform float wind_strength : hint_range(0.0, 0.35) = 0.075;
uniform float wind_speed : hint_range(0.2, 5.0) = 1.95;

uniform int player_pos_count = 0;
uniform vec3 player_positions[12];
uniform float crush_radius : hint_range(0.3, 2.0) = 0.92;
uniform float fade_start : hint_range(8.0, 40.0) = 17.5;
uniform float fade_end : hint_range(12.0, 55.0) = 24.5;

uniform float shadow_min_brightness : hint_range(0.35, 0.85) = 0.54;
uniform vec4 shadow_tint : source_color = vec4(0.4157, 0.3529, 0.5098, 1.0); // #6A5A82
uniform float shadow_tint_mix : hint_range(0.0, 0.5) = 0.26;
uniform float backlit_strength : hint_range(0.0, 1.5) = 0.62;

varying float v_height_t;
varying vec2 v_world_xz;
varying float v_dist_fade;
varying float v_wind_sheen;
varying float v_inst_rand;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise(vec2 p) {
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
	v_height_t = clamp(COLOR.r, 0.0, 1.0);
	v_inst_rand = clamp(INSTANCE_CUSTOM.r, 0.0, 1.0);

	vec3 inst_world = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 cam_pos = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	float cam_dist = length(inst_world.xz - cam_pos.xz);
	v_dist_fade = 1.0 - smoothstep(fade_start, fade_end, cam_dist);

	vec3 local_pos = VERTEX * v_dist_fade;
	vec3 world_v = (MODEL_MATRIX * vec4(local_pos, 1.0)).xyz;
	v_world_xz = inst_world.xz;

	// Traveling directional wind gust wave across the meadow
	vec2 wind_dir = vec2(0.866, 0.500);
	float patch_n = value_noise(inst_world.xz * 0.14);
	float gust_phase = dot(inst_world.xz, wind_dir) * 0.42 - TIME * 2.15 + patch_n * 2.6;
	float gust_field = value_noise(inst_world.xz * 0.16 - wind_dir * (TIME * 0.85));
	float wind_gust = smoothstep(0.38, 0.90, (sin(gust_phase) * 0.5 + 0.5) * 0.56 + gust_field * 0.44);
	v_wind_sheen = wind_gust;

	if (v_dist_fade > 0.01 && v_height_t > 0.01) {
		float t = TIME * wind_speed + v_inst_rand * 2.1;
		float flutter_a = sin(t + inst_world.x * 0.72 + inst_world.z * 0.48);
		float flutter_b = cos(t * 1.65 + inst_world.x * 1.15 - inst_world.z * 0.83);
		float bend = (flutter_a * 0.42 + flutter_b * 0.22 + wind_gust * 0.95) * wind_strength * (v_height_t * v_height_t);
		world_v.x += bend * wind_dir.x;
		world_v.z += bend * wind_dir.y;
		world_v.y -= abs(bend) * 0.18;

		// Gentle trample/flattening near moving units (keeps feet clean even mid-action)
		float total_crush = 0.0;
		vec2 push_dir = vec2(0.0);
		for (int i = 0; i < 12; i++) {
			if (i >= player_pos_count) {
				break;
			}
			vec3 ppos = player_positions[i];
			vec2 delta = inst_world.xz - ppos.xz;
			float d2 = dot(delta, delta);
			if (d2 < crush_radius * crush_radius && abs(inst_world.y - ppos.y) < 1.5) {
				float d = sqrt(max(d2, 0.0001));
				float c = smoothstep(crush_radius, 0.14, d);
				total_crush = max(total_crush, c);
				push_dir += (delta / d) * c;
			}
		}
		if (total_crush > 0.001) {
			float lp = length(push_dir);
			vec2 dir_n = lp > 0.001 ? (push_dir / lp) : vec2(0.7, 0.7);
			float bh = max(world_v.y - inst_world.y, 0.0);
			world_v.y = inst_world.y + bh * (1.0 - total_crush * 0.72);
			world_v.xz += dir_n * (total_crush * 0.14 * v_height_t);
		}
	}

	VERTEX = (VIEW_MATRIX * vec4(world_v, 1.0)).xyz;
	vec3 w_blade_n = normalize((mat3(MODEL_MATRIX) * NORMAL));
	vec3 w_n = normalize(mix(vec3(0.0, 1.0, 0.0), w_blade_n, 0.28 + 0.22 * v_height_t));
	NORMAL = normalize((VIEW_MATRIX * vec4(w_n, 0.0)).xyz);
}

void fragment() {
	if (v_dist_fade < 0.02) {
		discard;
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}

	// Noise-driven 4-shade palette mixing matching painted battle backdrop
	float n_macro = value_noise(v_world_xz * 0.13);
	float n_clump = value_noise(v_world_xz * 0.58 + vec2(9.2, 4.7));
	float n_micro = value_noise(v_world_xz * 1.45 + vec2(3.1, 14.3));
	float shade_sel = clamp(n_macro * 0.58 + n_clump * 0.27 + (v_inst_rand - 0.5) * 0.22 + (n_micro - 0.5) * 0.12, 0.0, 1.0);

	vec3 col_4;
	if (shade_sel < 0.34) {
		col_4 = mix(shade_dark, shade_moss, smoothstep(0.0, 0.34, shade_sel));
	} else if (shade_sel < 0.68) {
		col_4 = mix(shade_moss, shade_meadow, smoothstep(0.34, 0.68, shade_sel));
	} else {
		col_4 = mix(shade_meadow, shade_yellow_green, smoothstep(0.68, 1.0, shade_sel));
	}

	// Darken roots (AO grounding) and lighten tips
	float root_factor = mix(0.46, 1.0, smoothstep(0.0, 0.42, v_height_t));
	vec3 base_shaded = mix(root_shadow_tint, col_4 * root_factor, smoothstep(0.0, 0.34, v_height_t));

	float tip_factor = smoothstep(0.45, 1.0, v_height_t);
	vec3 tipped = mix(base_shaded, mix(col_4 * 1.18, tip_bright_tint, 0.55), tip_factor * 0.85);

	// Sweep of brighter golden-lime colour when the wind gust passes
	float sheen_mask = v_wind_sheen * smoothstep(0.18, 0.95, v_height_t);
	vec3 gust_col = max(tipped * vec3(1.26, 1.30, 0.90), tip_bright_tint * 1.12);
	ALBEDO = mix(tipped, gust_col, sheen_mask * 0.84);
	ROUGHNESS = 0.86;
	METALLIC = 0.0;
	SPECULAR = 0.04;
}

void light() {
	float ndotl = dot(NORMAL, LIGHT);
	float toon_lit = smoothstep(-0.04, 0.16, ndotl) * ATTENUATION;
	vec3 light_col = (LIGHT_COLOR / PI) * 1.24;

	if (LIGHT_IS_DIRECTIONAL) {
		vec3 dark_shade = mix(vec3(1.0), shadow_tint.rgb * 2.45, shadow_tint_mix) * shadow_min_brightness;
		vec3 base_light = mix(dark_shade, light_col, toon_lit);

		// Subsurface backlit glow + grazing sun transmission on thin blade tips
		float view_back = pow(clamp(dot(-VIEW, LIGHT), 0.0, 1.0), 2.1);
		float wrap_sun = clamp((dot(NORMAL, LIGHT) + 0.55) / 1.55, 0.0, 1.0);
		float rim_glow = pow(clamp(1.0 - abs(dot(NORMAL, VIEW)), 0.0, 1.0), 1.45);
		float tip_trans = smoothstep(0.16, 1.0, v_height_t);
		float sss = (view_back * 0.72 + rim_glow * wrap_sun * 0.48) * tip_trans * ATTENUATION * backlit_strength;

		vec3 trans_tint = vec3(1.12, 1.16, 0.62) * light_col;
		DIFFUSE_LIGHT += ALBEDO * base_light + ALBEDO * trans_tint * sss;
	} else {
		DIFFUSE_LIGHT += ALBEDO * smoothstep(0.0, 0.28, ndotl) * ATTENUATION * light_col * 0.42;
	}
}
