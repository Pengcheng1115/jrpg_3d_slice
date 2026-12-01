shader_type canvas_item;

// Original "Morningwind Vortex" Battle Transition Shader
// Phase A (u_progress 0.00 -> 0.55): Swirling Morningwind spiral gusts, radial speed streaks,
// drifting stylized wind-leaf silhouettes, and soft golden-turquoise cream iris wipe covering the town view.
// Phase B (u_progress 0.55 -> 1.00): Luminous vortex veil sweeps outward and fades cleanly,
// revealing the live 3D grassland battle underneath without any hard cut.
// Strictly TAU-periodic in angular space -> zero radial branch cut at -PI/+PI.

uniform sampler2D screen_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform sampler2D live_screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform bool u_use_live_screen = false;
uniform float u_progress : hint_range(0.0, 1.0) = 0.0;
uniform float u_swirl_strength : hint_range(0.0, 8.0) = 2.85;
uniform vec4 u_wind_color_a : source_color = vec4(0.2784, 0.7216, 0.6039, 1.0); // #47B89A
uniform vec4 u_wind_color_b : source_color = vec4(0.9608, 0.7804, 0.3765, 1.0); // #F5C760
uniform vec4 u_cream_color : source_color = vec4(0.9882, 0.9529, 0.8588, 1.0);  // #FCF3DB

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

// Stylized curved Morningwind leaf silhouette in strictly TAU-periodic polar cells
float eval_wind_leaves(float dist_r, float spiral_ang, float time_scroll) {
	const float ANG_SECTORS = 6.0;
	float norm_ang = fract(spiral_ang / 6.28318530718);
	vec2 grid = vec2(dist_r * 4.8 - time_scroll * 2.2, norm_ang * ANG_SECTORS);
	vec2 cell = floor(grid);
	cell.y = mod(cell.y, ANG_SECTORS);
	vec2 f = fract(grid) - 0.5;

	float rnd = hash21(cell);
	if (rnd < 0.40) {
		return 0.0;
	}

	// Keep jitter + leaf bounds strictly inside cell [-0.45, +0.45] so no leaf clips a border
	vec2 jitter = vec2(hash21(cell + 17.1) - 0.5, hash21(cell + 31.7) - 0.5) * 0.28;
	vec2 p = f - jitter;

	float tilt = (rnd - 0.5) * 0.95 + 0.30;
	float ct = cos(tilt);
	float st = sin(tilt);
	p = vec2(ct * p.x - st * p.y, st * p.x + ct * p.y);

	float leaf_len = 0.14 + 0.06 * hash21(cell + 5.3);
	float leaf_w = leaf_len * 0.42;
	float nx = p.x / leaf_len;
	float ny = (p.y - 0.04 * sin(clamp(nx, -1.0, 1.0) * 3.14159)) / leaf_w;
	float shape = abs(nx) + pow(abs(ny), 1.35) * 0.88;
	return 1.0 - smoothstep(0.56, 0.88, shape);
}

void fragment() {
	vec2 uv = UV;
	float aspect = (SCREEN_PIXEL_SIZE.y > 0.00001) ? (SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x) : 1.77778;
	vec2 center = vec2(0.5, 0.5);
	vec2 delta = uv - center;
	vec2 delta_asp = vec2(delta.x * aspect, delta.y);
	float dist = length(delta_asp);
	float angle = atan(delta_asp.y, delta_asp.x);

	float p_in = clamp(u_progress / 0.55, 0.0, 1.0);
	float p_out = clamp((u_progress - 0.55) / 0.45, 0.0, 1.0);
	bool in_phase_b = (u_progress > 0.55);

	// Progressive swirl intensity peaks around midpoint (0.55) and eases gently out
	float swirl_env = in_phase_b ? (1.0 - smoothstep(0.0, 0.85, p_out)) : pow(p_in, 1.45);
	float twist = u_swirl_strength * swirl_env * (1.25 - smoothstep(0.0, 1.25, dist * 0.85));
	float cs = cos(twist);
	float sn = sin(twist);
	vec2 twisted_asp = vec2(cs * delta_asp.x - sn * delta_asp.y, sn * delta_asp.x + cs * delta_asp.y);
	vec2 warped_uv = center + vec2(twisted_asp.x / aspect, twisted_asp.y);

	// Slight inward radial wind pull near transition peak
	warped_uv = mix(warped_uv, center + (warped_uv - center) * (1.0 - 0.24 * swirl_env), 0.72);
	vec2 clamped_uv = clamp(warped_uv, vec2(0.002), vec2(0.998));

	// Zero-stall live screen sampling during Phase A; screen_tex retained for preview_battle_transition()
	vec4 bg_sample;
	if (u_use_live_screen) {
		vec2 live_uv = clamp(SCREEN_UV + (clamped_uv - uv), vec2(0.002), vec2(0.998));
		bg_sample = texture(live_screen_tex, live_uv);
	} else {
		ivec2 stex_sz = textureSize(screen_tex, 0);
		bg_sample = (stex_sz.x > 8) ? texture(screen_tex, clamped_uv) : texture(TEXTURE, clamped_uv);
	}

	// Strictly TAU-periodic spiral wind gusts & radial speed streaks (zero -PI/+PI branch seam)
	float spiral_ang = angle + dist * (4.2 + 2.4 * swirl_env) - u_progress * 6.5;
	vec2 s_dir1 = vec2(cos(spiral_ang * 2.0), sin(spiral_ang * 2.0));
	vec2 s_dir2 = vec2(cos(spiral_ang * 3.0), sin(spiral_ang * 3.0));
	float gust_a = value_noise(vec2(dist * 6.8 - u_progress * 5.0, 0.0) + s_dir1 * 2.4 + s_dir2 * 1.1);
	float gust_b = value_noise(vec2(dist * 11.5 - u_progress * 7.6, 4.3) + vec2(cos(spiral_ang * 4.0), sin(spiral_ang * 4.0)) * 2.6);
	float spiral_ribbons = smoothstep(0.34, 0.86, gust_a * 0.64 + gust_b * 0.36);

	vec2 unit_rad = (dist > 0.0001) ? (delta_asp / dist) : vec2(1.0, 0.0);
	float streak_wave = value_noise(unit_rad * 7.5 + vec2(dist * 1.8 - u_progress * 5.2, u_progress * 2.4));
	float speed_streaks = smoothstep(0.58, 0.94, streak_wave) * smoothstep(0.14, 0.72, dist);

	float leaf_mask = eval_wind_leaves(dist, spiral_ang, u_progress * 1.65);

	// Build rich Morningwind palette mix: turquoise #47B89A, sunlit gold #F5C760, warm cream #FCF3DB
	vec3 vortex_col = mix(u_wind_color_a.rgb, u_wind_color_b.rgb, clamp(spiral_ribbons * 0.72 + speed_streaks * 0.45, 0.0, 1.0));
	vortex_col = mix(vortex_col, u_cream_color.rgb, clamp(gust_b * 0.48 + smoothstep(0.35, 0.88, p_in) * (1.0 - p_out) * 0.42, 0.0, 0.86));
	vec3 leaf_col = mix(u_wind_color_a.rgb * 0.82, u_wind_color_b.rgb * 1.08, 0.42);
	vortex_col = mix(vortex_col, leaf_col, leaf_mask * 0.78);
	vortex_col += u_wind_color_b.rgb * (speed_streaks * 0.32);

	if (!in_phase_b) {
		// Iris/vortex cover sweeps smoothly to 100% opaque at u_progress = 0.55 (and softly covers center pinch)
		float edge_iris = smoothstep(mix(1.38, -0.22, smoothstep(0.10, 0.96, p_in)), mix(1.52, -0.05, smoothstep(0.10, 0.96, p_in)), dist + (gust_a - 0.5) * 0.24);
		float center_pinch_cover = (1.0 - smoothstep(0.05, 0.24, dist)) * smoothstep(0.32, 0.82, p_in);
		float ribbon_alpha = (spiral_ribbons * 0.52 + speed_streaks * 0.38 + leaf_mask * 0.65) * smoothstep(0.02, 0.35, p_in);
		float veil_alpha = clamp(max(max(edge_iris, center_pinch_cover), ribbon_alpha * 0.78), 0.0, 1.0);
		veil_alpha = max(veil_alpha, smoothstep(0.76, 0.96, p_in));

		vec3 out_rgb = mix(bg_sample.rgb, vortex_col, veil_alpha);
		COLOR = vec4(out_rgb, 1.0);
	} else {
		// Phase B: open outward with swirling cream-turquoise iris wipe so Battle scene appears seamlessly
		float clear_r = mix(-0.18, 1.48, smoothstep(0.0, 0.92, p_out));
		float iris_keep = smoothstep(clear_r - 0.22, clear_r + 0.16, dist + (gust_a - 0.5) * 0.18);
		float trail_gusts = (spiral_ribbons * 0.45 + speed_streaks * 0.36 + leaf_mask * 0.72) * (1.0 - smoothstep(0.25, 1.0, p_out));
		float out_alpha = clamp(max(iris_keep, trail_gusts), 0.0, 1.0) * (1.0 - smoothstep(0.86, 1.0, p_out));
		COLOR = vec4(vortex_col, out_alpha);
	}
}
