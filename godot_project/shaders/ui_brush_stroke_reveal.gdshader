shader_type canvas_item;

// True stroke-order calligraphy reveal shader for MaShanZheng stroke maps:
//   R = normalized reveal_time in [0.02, 0.98] (char -> stroke -> tip trajectory)
//   G = normalized interior distance to glyph boundary (0.0 edge .. 1.0 core ridge)
//   B = normalized character index within skill name
//   A = supersampled MaShanZheng anti-aliased alpha mask

uniform float u_progress : hint_range(0.0, 1.25) = 1.15;
uniform float u_softness : hint_range(0.004, 0.12) = 0.032;
uniform vec4 u_ink_color : source_color = vec4(0.165, 0.118, 0.106, 1.0);
uniform vec4 u_ink_color_bottom : source_color = vec4(0.165, 0.118, 0.106, 1.0);
uniform vec4 u_outline_color : source_color = vec4(0.118, 0.071, 0.047, 0.95);
uniform float u_outline_px : hint_range(0.0, 10.0) = 2.5;
uniform vec4 u_tip_glow_color : source_color = vec4(1.0, 0.88, 0.45, 0.90);
uniform float u_tip_width : hint_range(0.005, 0.15) = 0.045;
uniform float u_core_bevel : hint_range(0.0, 1.0) = 0.25;

float eval_stroke_reveal(float reveal_t, float progress, float softness) {
	float start_gate = smoothstep(0.0, max(0.006, softness * 0.6), progress);
	float stroke_mask = smoothstep(reveal_t - softness, reveal_t + softness * 0.35, progress);
	return stroke_mask * start_gate;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float rev_t = tex.r;
	float core_strength = tex.g;
	float base_alpha = tex.a;

	float reveal_vis = eval_stroke_reveal(rev_t, u_progress, u_softness);
	float ink_alpha = base_alpha * reveal_vis;

	// Dynamic stroke-aware outer outline: only outlines portions of strokes already written.
	float outline_max = ink_alpha;
	if (u_outline_px > 0.05 && u_outline_color.a > 0.001) {
		vec2 px = TEXTURE_PIXEL_SIZE * u_outline_px;
		// 12-direction ring + 4 half-radius cardinal taps for smooth thick outlines
		for (int i = 0; i < 12; i++) {
			float ang = float(i) * 0.5235987756;
			vec2 dir = vec2(cos(ang), sin(ang));
			vec4 ntex = texture(TEXTURE, UV + dir * px);
			float n_vis = eval_stroke_reveal(ntex.r, u_progress, u_softness);
			outline_max = max(outline_max, ntex.a * n_vis);
		}
		if (u_outline_px > 2.2) {
			vec2 px_mid = px * 0.55;
			for (int j = 0; j < 4; j++) {
				float ang2 = float(j) * 1.5707963268;
				vec2 dir2 = vec2(cos(ang2), sin(ang2));
				vec4 ntex2 = texture(TEXTURE, UV + dir2 * px_mid);
				float n_vis2 = eval_stroke_reveal(ntex2.r, u_progress, u_softness);
				outline_max = max(outline_max, ntex2.a * n_vis2);
			}
		}
	}

	// Vertical gradient + subtle calligraphic core ridge bevel (e.g. gold relief for Limit Burst)
	float grad_t = clamp((UV.y - 0.14) / 0.72, 0.0, 1.0);
	vec3 ink_rgb = mix(u_ink_color.rgb, u_ink_color_bottom.rgb, grad_t);
	float ridge = smoothstep(0.18, 0.92, core_strength);
	ink_rgb = mix(
		ink_rgb,
		ink_rgb * (1.0 + 0.34 * u_core_bevel) + vec3(0.09 * u_core_bevel),
		ridge * u_core_bevel
	);

	// Wet ink / golden shimmer right at the active moving brush tip
	float active_gate = smoothstep(0.0, 0.025, u_progress) * (1.0 - smoothstep(1.0, 1.09, u_progress));
	float tip_dist = (u_progress - rev_t) / max(0.005, u_tip_width * 0.55);
	float tip_band = exp(-(tip_dist * tip_dist)) * active_gate;
	float tip_strength = tip_band * u_tip_glow_color.a;
	ink_rgb = mix(ink_rgb, u_tip_glow_color.rgb, clamp(tip_strength * 0.92, 0.0, 1.0));

	// Composite ink body over dynamic outline (outline shows around ink edge & gently glows near active tip)
	float fill_blend = smoothstep(0.15, 0.85, ink_alpha);
	vec3 out_rgb = mix(u_outline_color.rgb, ink_rgb, fill_blend);
	float out_edge_alpha = clamp(outline_max * u_outline_color.a, 0.0, 1.0);
	float final_alpha = clamp(max(ink_alpha, out_edge_alpha), 0.0, 1.0) * COLOR.a;

	// Subtle soft luminous bloom halo right outside the moving tip
	float tip_halo = max(0.0, outline_max - ink_alpha) * tip_band * u_tip_glow_color.a * 0.65;
	out_rgb = mix(out_rgb, u_tip_glow_color.rgb, clamp(tip_halo, 0.0, 1.0));

	COLOR = vec4(out_rgb, final_alpha);
}
