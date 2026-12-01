shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, ambient_light_disabled;

// Stylized Town & Battle Ground Shader (no outline pass per style guide 7.1)
// Mode 0 = Town (84m x 78m Morningwind Hamlet layout), Mode 1 = Battle (Meadow + Dirt Path)
uniform int scene_mode = 0;

// Linear-space defaults matching palette C08, C03, C02, C10
uniform vec4 grass_col : source_color = vec4(0.184, 0.479, 0.093, 1.0); // #78B856
uniform vec4 grass_alt_col : source_color = vec4(0.130, 0.361, 0.070, 1.0);
uniform vec4 cobble_col : source_color = vec4(0.479, 0.434, 0.361, 1.0); // #B8AFA2
uniform vec4 sandstone_col : source_color = vec4(0.716, 0.604, 0.434, 1.0); // #DECBB1
uniform vec4 dirt_col : source_color = vec4(0.584, 0.371, 0.184, 1.0); // #C9A477

uniform float shadow_min_brightness : hint_range(0.4, 0.8) = 0.54;
uniform vec4 shadow_tint : source_color = vec4(0.156, 0.122, 0.188, 1.0); // #6E6278
uniform float shadow_tint_mix : hint_range(0.0, 0.5) = 0.22;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float sd_segment(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
}

float cobble_pattern(vec2 uv) {
	vec2 grid = uv * 1.15;
	float row = floor(grid.y);
	grid.x += mod(row, 2.0) * 0.5;
	vec2 cell = floor(grid);
	vec2 f = fract(grid) - 0.5;
	float edge = max(abs(f.x), abs(f.y));
	float mortar = smoothstep(0.43, 0.48, edge);
	float tone = (hash21(cell) - 0.5) * 0.05;
	return mortar * -0.09 + tone;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	float grass_noise = sin(p.x * 0.16) * cos(p.y * 0.18) * 0.5 + 0.5;
	vec3 col = mix(grass_col.rgb, grass_alt_col.rgb, grass_noise * 0.42);

	if (scene_mode == 0) {
		// Central elliptical plaza 28m x 26m around (0,0)
		float plaza_r = length(vec2(p.x / 14.0, p.y / 13.0));
		float plaza_mask = 1.0 - smoothstep(0.985, 1.005, plaza_r);
		float plaza_ring = (1.0 - smoothstep(0.985, 1.005, plaza_r)) * smoothstep(0.925, 0.945, plaza_r);

		// South & North cobblestone avenues using crisp capsule SDF
		float d_s_ave = sd_segment(p, vec2(0.0, 11.0), vec2(0.0, 44.0));
		float s_ave = 1.0 - smoothstep(2.95, 3.15, d_s_ave);

		float d_n_ave = sd_segment(p, vec2(0.0, -34.0), vec2(0.0, -11.0));
		float n_ave = 1.0 - smoothstep(2.95, 3.15, d_n_ave);

		// North dirt road continuing beyond gate
		float d_n_dirt = sd_segment(p, vec2(0.0, -68.0), vec2(0.0, -33.0));
		float n_dirt = 1.0 - smoothstep(2.8, 3.15, d_n_dirt);

		// Smooth capsule dirt lanes to the 4 side zones
		float d_sw = sd_segment(p, vec2(-10.5, 6.0), vec2(-17.5, 11.5));
		float d_nw = sd_segment(p, vec2(-10.5, -5.5), vec2(-16.0, -13.5));
		float d_w_mid = sd_segment(p, vec2(-12.5, 0.0), vec2(-25.0, -1.5));
		float d_se = sd_segment(p, vec2(10.5, 6.5), vec2(15.5, 11.5));
		float d_ne = sd_segment(p, vec2(10.5, -5.5), vec2(14.5, -7.0));
		float d_lane_min = min(min(d_sw, d_nw), min(min(d_w_mid, d_se), d_ne));
		float side_dirt = 1.0 - smoothstep(2.2, 2.55, d_lane_min);

		float stone_mask = clamp(max(plaza_mask, max(s_ave, n_ave)), 0.0, 1.0);
		float dirt_mask = clamp(max(n_dirt, side_dirt), 0.0, 1.0);

		float cob = cobble_pattern(p);
		vec3 stone_col = mix(cobble_col.rgb + vec3(cob), sandstone_col.rgb, plaza_ring * 0.85);
		vec3 path_col = dirt_col.rgb * (0.96 + 0.05 * sin(p.x * 0.7 + p.y * 0.6));

		col = mix(col, path_col, dirt_mask * 0.92);
		col = mix(col, stone_col, stone_mask);
	} else {
		// Battle scene: East-West dirt road curving behind the combatants toward North Gate
		float road_center_z = -5.2 + sin(p.x * 0.06) * 0.8;
		float road_mask = 1.0 - smoothstep(2.3, 2.75, abs(p.y - road_center_z));
		float d_spur = sd_segment(p, vec2(0.0, -28.0), vec2(0.0, -4.5));
		float north_spur = 1.0 - smoothstep(2.3, 2.75, d_spur);
		float dirt_mask = clamp(max(road_mask, north_spur), 0.0, 1.0);
		vec3 path_col = dirt_col.rgb * (0.96 + 0.05 * cos(p.x * 0.6 + p.y * 0.9));
		col = mix(col, path_col, dirt_mask * 0.92);
	}

	ALBEDO = col;
	ROUGHNESS = 0.94;
	METALLIC = 0.0;
	SPECULAR = 0.04;
}

void light() {
	float ndotl = dot(NORMAL, LIGHT);
	float toon_lit = smoothstep(0.02, 0.14, ndotl) * ATTENUATION;
	vec3 light_col = (LIGHT_COLOR / PI) * 1.58;
	if (LIGHT_IS_DIRECTIONAL) {
		vec3 dark_shade = mix(vec3(1.0), shadow_tint.rgb * 2.5, shadow_tint_mix) * shadow_min_brightness;
		vec3 shade = mix(dark_shade, light_col, toon_lit);
		DIFFUSE_LIGHT += ALBEDO * shade;
	} else {
		DIFFUSE_LIGHT += ALBEDO * smoothstep(0.0, 0.25, ndotl) * ATTENUATION * light_col * 0.45;
	}
}
