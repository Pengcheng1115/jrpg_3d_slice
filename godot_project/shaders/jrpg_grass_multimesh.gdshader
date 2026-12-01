shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, ambient_light_disabled;

// MultiMesh Dynamic JRPG Grass Sea Shader
// - Root samples identical grass/flower macro color as terrain underneath for seamless grounding
// - Tip transitions smoothly to sunlit tender meadow green
// - Multi-frequency traveling wind wave + real-time character proximity flattening (crush)
// - Smooth distance shrink & fade beyond 26m - 36m for 1080p >= 60 FPS

uniform sampler2D tex_grass : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_flower : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D splat_map : filter_linear, repeat_disable;
uniform float world_span = 256.0;

uniform vec3 tip_tint : source_color = vec3(0.46, 0.78, 0.24); // Sunlit tender green tip
uniform float wind_strength : hint_range(0.0, 0.5) = 0.14;
uniform float wind_speed : hint_range(0.2, 5.0) = 1.9;

uniform int player_pos_count = 0;
uniform vec3 player_positions[12];
uniform float crush_radius : hint_range(0.4, 2.5) = 1.10;
uniform float fade_start : hint_range(10.0, 50.0) = 26.0;
uniform float fade_end : hint_range(15.0, 70.0) = 36.0;

uniform float shadow_min_brightness : hint_range(0.4, 0.85) = 0.56;
uniform vec4 shadow_tint : source_color = vec4(0.4314, 0.3843, 0.4706, 1.0); // #6E6278
uniform float shadow_tint_mix : hint_range(0.0, 0.5) = 0.22;

varying float v_height_t;
varying vec2 v_world_xz;
varying float v_dist_fade;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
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

	vec3 inst_world = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 cam_pos = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	float cam_dist = length(inst_world.xz - cam_pos.xz);
	v_dist_fade = 1.0 - smoothstep(fade_start, fade_end, cam_dist);

	vec3 local_pos = VERTEX;
	// Shrink gently into ground beyond fade_start to maintain 60+ FPS smoothly
	local_pos *= mix(0.0, 1.0, v_dist_fade);

	vec3 world_v = (MODEL_MATRIX * vec4(local_pos, 1.0)).xyz;
	v_world_xz = inst_world.xz;

	if (v_dist_fade > 0.005 && v_height_t > 0.005) {
		// Multi-wave wind sway anchored cleanly at root (t^2)
		float t = TIME * wind_speed;
		float w1 = sin(t + inst_world.x * 0.42 + inst_world.z * 0.31);
		float w2 = cos(t * 1.65 + inst_world.x * 0.85 - inst_world.z * 0.67);
		float sway = (w1 * 0.65 + w2 * 0.35) * wind_strength * (v_height_t * v_height_t);
		world_v.x += sway;
		world_v.z += sway * 0.55;

		// Real-time character flattening / trampling within crush_radius
		float total_crush = 0.0;
		vec2 push_dir = vec2(0.0);
		for (int i = 0; i < 12; i++) {
			if (i >= player_pos_count) {
				break;
			}
			vec3 ppos = player_positions[i];
			if (abs(inst_world.y - ppos.y) < 1.8) {
				vec2 delta = inst_world.xz - ppos.xz;
				float d = length(delta);
				if (d < crush_radius) {
					float c = smoothstep(crush_radius, 0.14, d);
					if (c > total_crush) {
						total_crush = c;
					}
					vec2 dir = d > 0.02 ? (delta / d) : vec2(0.7, 0.7);
					push_dir += dir * c;
				}
			}
		}

		if (total_crush > 0.001) {
			float len_p = length(push_dir);
			vec2 dir_n = len_p > 0.001 ? (push_dir / len_p) : vec2(0.7, 0.7);
			float blade_h = max(world_v.y - inst_world.y, 0.0);
			world_v.y = inst_world.y + blade_h * (1.0 - total_crush * 0.78);
			world_v.xz += dir_n * (total_crush * 0.44 * v_height_t);
		}
	}

	VERTEX = (inverse(MODEL_MATRIX) * vec4(world_v, 1.0)).xyz;
	// Keep grass lighting normal pointing world-up (skyward) so root shading matches terrain underneath 1:1
	NORMAL = normalize((inverse(MODEL_MATRIX) * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}

void fragment() {
	if (v_dist_fade < 0.02) {
		discard;
	}
	// Restore unflipped skyward normal for double-sided blades so backfaces never turn black
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec2 p = v_world_xz;
	float n_macro = value_noise(p * 0.075);

	// Sample exact same grass & flower meadow layers as jrpg_terrain_4layer.gdshader
	vec2 uv_a = p * 0.24;
	vec2 uv_b = vec2(p.x * 0.8660 - p.y * 0.5, p.x * 0.5 + p.y * 0.8660) * (0.24 * 0.63);
	vec3 grass_c = mix(texture(tex_grass, uv_a).rgb, texture(tex_grass, uv_b).rgb, n_macro * 0.52);

	vec2 splat_uv = clamp((p + vec2(world_span * 0.5)) / world_span, vec2(0.002), vec2(0.998));
	float w_flower = clamp(texture(splat_map, splat_uv).b + (n_macro - 0.45) * 0.35, 0.0, 1.0);
	float macro_shade = mix(0.91, 1.08, n_macro);

	// Blend grass base with slight meadow warmth so blades match ground without petal color bleed
	vec3 root_ground_col = mix(grass_c, grass_c * vec3(1.03, 1.04, 0.96), w_flower * 0.4) * macro_shade;
	vec3 blade_tip_col = mix(root_ground_col * 1.18, tip_tint * macro_shade, 0.62);

	ALBEDO = mix(root_ground_col, blade_tip_col, smoothstep(0.05, 0.95, v_height_t));
	ROUGHNESS = 0.90;
	METALLIC = 0.0;
	SPECULAR = 0.04;
}

void light() {
	float ndotl = dot(NORMAL, LIGHT);
	float toon_lit = smoothstep(0.02, 0.14, ndotl) * ATTENUATION;
	vec3 light_col = (LIGHT_COLOR / PI) * 1.26;
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 dark_shade = mix(vec3(1.0), shadow_tint.rgb * 2.45, shadow_tint_mix) * shadow_min_brightness;
		vec3 shade = mix(dark_shade, light_col, toon_lit);
		DIFFUSE_LIGHT += ALBEDO * shade;
	} else {
		DIFFUSE_LIGHT += ALBEDO * smoothstep(0.0, 0.25, ndotl) * ATTENUATION * light_col * 0.45;
	}
}
