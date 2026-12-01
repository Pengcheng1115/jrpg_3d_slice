shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_lambert, specular_disabled, skip_vertex_transform;

// Round 34 GPU-Friendly Golden Swaying 3D Wheat Stalk Shader
// - Zero fragment texture reads, zero ALPHA_HASH / screen-door dither
// - Root warm-ochre -> mid amber-gold -> tip sunlit wheat-gold shading with wind sheen
// - Smooth vertex scale-to-zero distance taper over 36..62m + near-plane cull

uniform vec3 root_color : source_color = vec3(0.46, 0.30, 0.09);
uniform vec3 mid_color : source_color = vec3(0.78, 0.54, 0.14);
uniform vec3 tip_color : source_color = vec3(0.96, 0.80, 0.30);

uniform float stalk_height_m : hint_range(0.25, 2.5) = 0.80;
uniform float wind_strength : hint_range(0.0, 0.45) = 0.14;
uniform float wind_speed : hint_range(0.2, 5.0) = 2.10;
uniform float fade_start : hint_range(10.0, 120.0) = 36.0;
uniform float fade_end : hint_range(15.0, 160.0) = 62.0;

varying float v_height_t;
varying float v_dist_fade;
varying vec3 v_root_col;
varying vec3 v_mid_col;
varying vec3 v_tip_col;

float r34_hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float r34_noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(r34_hash21(i), r34_hash21(i + vec2(1.0, 0.0)), f.x),
		mix(r34_hash21(i + vec2(0.0, 1.0)), r34_hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	vec3 inst_world = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 cam_pos = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	float cam_dist = length(inst_world - cam_pos);
	v_dist_fade = 1.0 - smoothstep(fade_start, fade_end, cam_dist);

	if (v_dist_fade <= 0.015) {
		VERTEX = vec3(0.0, 0.0, 10.0);
		NORMAL = vec3(0.0, 1.0, 0.0);
		v_height_t = 0.0;
		v_root_col = vec3(0.0);
		v_mid_col = vec3(0.0);
		v_tip_col = vec3(0.0);
	} else {
		float geom_t = clamp(VERTEX.y / max(stalk_height_m, 0.25), 0.0, 1.0);
		float pin_r = clamp(COLOR.r, 0.0, 1.0);
		bool has_vert_grad = (COLOR.r < 0.99);
		v_height_t = has_vert_grad ? pin_r : geom_t;
		if (VERTEX.y <= 0.015) {
			v_height_t = 0.0;
		}

		float h_seed = r34_hash21(inst_world.xz * 1.43);
		float inst_rand = (INSTANCE_CUSTOM.r > 0.001) ? clamp(INSTANCE_CUSTOM.r, 0.0, 1.0) : h_seed;

		float field_patch = r34_noise2(inst_world.xz * 0.09);
		vec3 patch_tint = mix(vec3(0.92, 0.88, 0.86), vec3(1.08, 1.04, 0.95), smoothstep(0.20, 0.82, field_patch));

		vec2 wind_dir = vec2(0.86, 0.51);
		float gust_phase = dot(inst_world.xz, wind_dir) * 0.28 - TIME * wind_speed + h_seed * 2.4;
		float wave = sin(gust_phase) * 0.72 + cos(gust_phase * 1.65 + inst_world.x * 0.22) * 0.28;
		float sheen = smoothstep(0.18, 0.92, wave * 0.5 + 0.5);

		// Smooth scale-to-zero distance taper over 36..62m (zero screen-door dither)
		vec3 local_pos = VERTEX * v_dist_fade;
		vec3 world_v = (MODEL_MATRIX * vec4(local_pos, 1.0)).xyz;
		float sway_pin = v_height_t * v_height_t;
		if (sway_pin > 0.0005) {
			float bend = wave * wind_strength * sway_pin * v_dist_fade;
			world_v.x += bend * wind_dir.x;
			world_v.z += bend * wind_dir.y;
			world_v.y -= abs(bend) * 0.16;
		}

		float var_mul = mix(0.93, 1.07, inst_rand);
		v_root_col = root_color * patch_tint * var_mul;
		v_mid_col = mid_color * patch_tint * var_mul;
		vec3 base_tip = tip_color * patch_tint * var_mul;
		v_tip_col = mix(base_tip, base_tip * vec3(1.13, 1.10, 0.95), sheen * 0.36);

		VERTEX = (VIEW_MATRIX * vec4(world_v, 1.0)).xyz;
		vec3 blade_raw = mat3(MODEL_MATRIX) * NORMAL;
		vec3 blade_wn = dot(blade_raw, blade_raw) > 0.0001 ? normalize(blade_raw) : vec3(0.0, 1.0, 0.0);
		vec3 w_n = normalize(mix(vec3(0.0, 1.0, 0.0), blade_wn, 0.24 + 0.20 * v_height_t));
		NORMAL = normalize((VIEW_MATRIX * vec4(w_n, 0.0)).xyz);
	}
}

void fragment() {
	if (v_dist_fade <= 0.015) {
		discard;
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}

	vec3 col = mix(v_root_col, v_mid_col, smoothstep(0.04, 0.48, v_height_t));
	col = mix(col, v_tip_col, smoothstep(0.46, 0.94, v_height_t));
	ALBEDO = col;
	ROUGHNESS = 0.82;
	METALLIC = 0.0;
}
