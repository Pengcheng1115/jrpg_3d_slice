shader_type spatial;
render_mode cull_back, depth_draw_never, blend_mix, unshaded;

// Wave 3 Infinite-Sharpness Analytical Wind-Seal Altar Mandala
// - Pure smoothstep / fwidth SDF rings, compass spokes, astrolabe ticks, and rotating rune arcs.
// - Zero texture sampling => zero pixelation or blocky mosaic at any camera distance or zoom.

uniform vec3 cyan_glow : source_color = vec3(0.36, 0.94, 0.96);
uniform vec3 bronze_inlay : source_color = vec3(0.92, 0.76, 0.38);
uniform vec3 slate_aura : source_color = vec3(0.10, 0.34, 0.42);
uniform float anim_speed : hint_range(0.0, 1.5) = 0.22;
uniform float overall_alpha : hint_range(0.2, 1.0) = 0.90;

float ring_band(float r, float rad, float half_w, float aa) {
	return smoothstep(rad - half_w - aa, rad - half_w + aa, r)
		* (1.0 - smoothstep(rad + half_w - aa, rad + half_w + aa, r));
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	float aa = max(fwidth(r) * 1.15, 0.0022);
	float ang = atan(p.y, p.x);
	float t = TIME * anim_speed;

	// Silky radial outer feathering so outer boundary dissolves seamlessly into slate altar stone
	float outer_mask = 1.0 - smoothstep(0.84, 0.985, r);

	// Crisp concentric bronze & cyan-teal structural rings
	float ring_inner = ring_band(r, 0.18, 0.0085, aa);
	float ring_mid_a = ring_band(r, 0.34, 0.0065, aa);
	float ring_mid_b = ring_band(r, 0.52, 0.0095, aa);
	float ring_track_in = ring_band(r, 0.67, 0.0060, aa);
	float ring_track_out = ring_band(r, 0.79, 0.0080, aa);
	float ring_outer = ring_band(r, 0.87, 0.0110, aa);

	// Fine double hairline trim inside outer ring
	float trim_a = ring_band(r, 0.42, 0.0035, aa);
	float trim_b = ring_band(r, 0.83, 0.0040, aa);

	// 8 primary compass rays (extend r = 0.18..0.87) & 8 secondary astrolabe rays (r = 0.34..0.79)
	float spoke8_d = abs(sin(ang * 4.0)) * max(r, 0.05);
	float spoke8 = (1.0 - smoothstep(0.0045 - aa, 0.0045 + aa, spoke8_d))
		* smoothstep(0.16, 0.20, r) * (1.0 - smoothstep(0.85, 0.88, r));

	float spoke16_d = abs(cos(ang * 4.0 + 0.392699)) * max(r, 0.05);
	float spoke16 = (1.0 - smoothstep(0.0032 - aa, 0.0032 + aa, spoke16_d))
		* smoothstep(0.33, 0.36, r) * (1.0 - smoothstep(0.77, 0.80, r));

	// Precision 48-tick compass dial notches between r = 0.68..0.78
	float tick_ang = abs(sin(ang * 24.0)) * r;
	float ticks = (1.0 - smoothstep(0.0042 - aa, 0.0042 + aa, tick_ang))
		* smoothstep(0.675, 0.695, r) * (1.0 - smoothstep(0.755, 0.780, r));

	// Rotating Wind-Vein harmonic glyph arcs (8-lobe wave + segmented outer wind blades)
	float a_rot1 = ang + t;
	float a_rot2 = ang - t * 1.35;
	float wave_r = 0.42 + 0.048 * sin(a_rot1 * 8.0);
	float wind_wave = ring_band(r, wave_r, 0.0055, aa);

	float seg_mask = smoothstep(0.20, 0.46, sin(a_rot2 * 4.0));
	float seg_arc = ring_band(r, 0.73, 0.0150, aa) * seg_mask;

	// 8 crisp inlaid rune nodes seated along r = 0.52 ring
	float node_ang = mod(ang + PI / 8.0, PI * 0.25) - PI / 8.0;
	vec2 node_p = vec2(r - 0.52, node_ang * 0.52);
	float diamond_d = abs(node_p.x) + abs(node_p.y);
	float node_fill = 1.0 - smoothstep(0.028 - aa, 0.028 + aa, diamond_d);
	float node_rim = ring_band(diamond_d, 0.032, 0.0050, aa);

	// 12 crisp outer wind-vane chevrons around r = 0.60
	float chv_ang = mod(ang + t * 0.4, 6.2831853 / 12.0) - (6.2831853 / 24.0);
	vec2 chv_p = vec2(r - 0.60, chv_ang * 0.60);
	float chv_d = abs(chv_p.x) * 1.25 + abs(chv_p.y);
	float chv_mark = ring_band(chv_d, 0.024, 0.0045, aa);

	// Soft luminous cyan-teal aura filling center -> rim
	float base_aura = pow(1.0 - smoothstep(0.0, 0.95, r), 1.35) * 0.34;
	float ring_glow = (ring_band(r, 0.87, 0.055, aa * 4.0) * 0.28 + ring_band(r, 0.52, 0.045, aa * 4.0) * 0.20);
	float pulse = 0.90 + 0.10 * sin(TIME * 2.4 - r * 5.0);

	float cyan_line = clamp(ring_mid_b + ring_outer + wind_wave + seg_arc + spoke8 * 0.65 + node_fill * 0.92 + trim_b * 0.75, 0.0, 1.0);
	float bronze_line = clamp(ring_inner + ring_mid_a + ring_track_in + ring_track_out + trim_a + spoke16 * 0.85 + ticks * 0.85 + node_rim + chv_mark, 0.0, 1.0);

	vec3 col = slate_aura * (base_aura + ring_glow) * 1.45;
	col = mix(col, bronze_inlay, clamp(bronze_line, 0.0, 1.0));
	col = mix(col, cyan_glow * (1.12 * pulse), clamp(cyan_line, 0.0, 1.0));

	float line_alpha = max(cyan_line * 0.95, bronze_line * 0.88);
	float alpha = clamp(max(base_aura + ring_glow, line_alpha) * outer_mask * overall_alpha, 0.0, 0.96);

	ALBEDO = col;
	ALPHA = alpha;
}
