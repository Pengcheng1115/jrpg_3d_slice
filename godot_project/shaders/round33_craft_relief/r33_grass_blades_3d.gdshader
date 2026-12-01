shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_lambert, specular_disabled, skip_vertex_transform;

// Round 33 True-3D MultiMesh Grass & Wildflower Spatial Shader (60+ FPS Grazing-Optimized)
// - Strictly opaque depth_draw_opaque + cull_disabled + diffuse_lambert (zero specular/backlight cluster overhead)
// - Ground color & single-octave meadow tint evaluated once per vertex via textureLod(mip=1.6)
// - Pinned cleanly at root (COLOR.r == 0.0), traveling multi-wave wind sway
// - Smooth vertex scale-down shrink between fade_start (30m) and fade_end (48m) + near-plane clip when faded

uniform bool is_flower_mode = false;
uniform sampler2D ground_grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float ground_tile_m = 4.2;

uniform vec3 tip_tint : source_color = vec3(0.54, 0.70, 0.26);
uniform float wind_strength : hint_range(0.0, 0.35) = 0.085;
uniform float wind_speed : hint_range(0.2, 5.0) = 1.85;
uniform float fade_start : hint_range(10.0, 100.0) = 30.0;
uniform float fade_end : hint_range(15.0, 140.0) = 48.0;

varying float v_height_t;
varying float v_dist_fade;
varying vec3 v_root_col;
varying vec3 v_tip_col;

float r33_hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float r33_noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(r33_hash21(i), r33_hash21(i + vec2(1.0, 0.0)), f.x),
		mix(r33_hash21(i + vec2(0.0, 1.0)), r33_hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

vec3 r33_pick_flower_palette(float sel) {
	float s = fract(sel);
	if (s < 0.30) {
		return vec3(0.96, 0.94, 0.84);
	} else if (s < 0.60) {
		return vec3(0.98, 0.80, 0.24);
	} else if (s < 0.84) {
		return vec3(0.46, 0.72, 0.95);
	}
	return vec3(0.95, 0.66, 0.76);
}

void vertex() {
	vec3 inst_world = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 cam_pos = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	float cam_dist = length(inst_world - cam_pos);
	v_dist_fade = 1.0 - smoothstep(fade_start, fade_end, cam_dist);

	if (v_dist_fade <= 0.02) {
		VERTEX = vec3(0.0, 0.0, 10.0);
		NORMAL = vec3(0.0, 1.0, 0.0);
		v_height_t = 0.0;
		v_root_col = vec3(0.0);
		v_tip_col = vec3(0.0);
	} else {
		float pin_r = clamp(COLOR.r, 0.0, 1.0);
		float geom_h = clamp(VERTEX.y / 0.28, 0.0, 1.0);
		bool col_is_rgb = (abs(COLOR.g - COLOR.r) > 0.04 || abs(COLOR.b - COLOR.r) > 0.04) && (COLOR.g + COLOR.b > 0.08);
		v_height_t = col_is_rgb ? max(pin_r, geom_h) : pin_r;
		if (VERTEX.y <= 0.002 && pin_r <= 0.001) {
			v_height_t = 0.0;
		}

		float h_seed = r33_hash21(inst_world.xz * 1.37);
		float inst_rand = (INSTANCE_CUSTOM.r > 0.001) ? clamp(INSTANCE_CUSTOM.r, 0.0, 1.0) : h_seed;

		vec2 g_uv = inst_world.xz / max(ground_tile_m, 0.5);
		vec3 ground_tex = textureLod(ground_grass_tex, g_uv, 1.6).rgb * vec3(0.98, 1.02, 0.94);
		float meadow_n = r33_noise2(inst_world.xz * 0.11);
		vec3 meadow_tint = mix(vec3(0.84, 0.90, 0.81), vec3(1.14, 1.12, 0.97), smoothstep(0.18, 0.84, meadow_n));
		vec3 ground_col = ground_tex * meadow_tint;

		vec2 wind_dir = vec2(0.84, 0.54);
		float gust_phase = dot(inst_world.xz, wind_dir) * 0.34 - TIME * wind_speed + h_seed * 2.1;
		float wave1 = sin(gust_phase);
		float wind_sheen = smoothstep(0.22, 0.92, wave1 * 0.5 + 0.5);

		vec3 local_pos = VERTEX * v_dist_fade;
		vec3 world_v = (MODEL_MATRIX * vec4(local_pos, 1.0)).xyz;
		float sway_pin = v_height_t * v_height_t;
		if (sway_pin > 0.0005) {
			float bend = wave1 * wind_strength * sway_pin * v_dist_fade;
			world_v.x += bend * wind_dir.x;
			world_v.z += bend * wind_dir.y;
			world_v.y -= abs(bend) * 0.14;
		}

		if (is_flower_mode) {
			bool custom_has_rgb = (INSTANCE_CUSTOM.g + INSTANCE_CUSTOM.b) > 0.06;
			vec3 flower_col = custom_has_rgb ? INSTANCE_CUSTOM.rgb : (col_is_rgb ? COLOR.rgb : r33_pick_flower_palette(inst_rand * 0.73 + h_seed * 0.27));
			v_root_col = ground_col * 0.98;
			v_tip_col = flower_col * 1.08 * meadow_tint;
		} else {
			v_root_col = ground_col * 0.96;
			vec3 tip_base = mix(ground_col * 1.28, tip_tint * meadow_tint, 0.44) * mix(0.95, 1.08, inst_rand);
			v_tip_col = mix(tip_base, tip_base * vec3(1.14, 1.16, 0.96), wind_sheen * 0.28);
		}

		VERTEX = (VIEW_MATRIX * vec4(world_v, 1.0)).xyz;
		vec3 blade_raw = mat3(MODEL_MATRIX) * NORMAL;
		vec3 blade_wn = dot(blade_raw, blade_raw) > 0.0001 ? normalize(blade_raw) : vec3(0.0, 1.0, 0.0);
		vec3 w_n = normalize(mix(vec3(0.0, 1.0, 0.0), blade_wn, 0.20 + 0.18 * v_height_t));
		NORMAL = normalize((VIEW_MATRIX * vec4(w_n, 0.0)).xyz);
	}
}

void fragment() {
	if (v_dist_fade < 0.02) {
		discard;
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}

	float shade_t = is_flower_mode ? smoothstep(0.48, 0.76, v_height_t) : smoothstep(0.06, 0.94, v_height_t);
	ALBEDO = mix(v_root_col, v_tip_col, shade_t);
	ROUGHNESS = is_flower_mode ? 0.74 : 0.84;
	METALLIC = 0.0;
}
