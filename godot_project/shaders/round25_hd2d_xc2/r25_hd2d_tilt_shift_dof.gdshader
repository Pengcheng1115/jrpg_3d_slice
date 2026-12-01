shader_type canvas_item;

// Round 25 HD-2D Golden-Hour Grade & Toggleable Extreme-Edge Tilt-Shift DOF
// Placed strictly on CanvasLayer 0 (below HUD).
// - Central 60%+ band (v in [0.18, 0.84], strictly containing [0.20, 0.80]) is 100.0% RAZOR-SHARP PIXEL-PERFECT (0 blur!)
// - Whisper-soft optical bokeh ONLY on extreme top (v < 0.18) and bottom (v > 0.84) edges
// - Auto-attenuates to 0.15x inside Grand Tavern (indoor_blend -> 1.0)
// - Toggleable via tilt_shift_enabled ([T] key)

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;

uniform float tilt_shift_enabled : hint_range(0.0, 1.0) = 1.0;
uniform float grade_enabled : hint_range(0.0, 1.0) = 1.0;
uniform float indoor_blend : hint_range(0.0, 1.0) = 0.0;

uniform float focus_top : hint_range(0.05, 0.19) = 0.18;
uniform float focus_bot : hint_range(0.81, 0.95) = 0.84;
uniform float blur_radius_px : hint_range(0.0, 8.0) = 4.0;
uniform float vignette_strength : hint_range(0.0, 0.08) = 0.048;

const vec2 DISC_TAPS[12] = vec2[12](
	vec2( 0.500,  0.000),
	vec2( 0.250,  0.433),
	vec2(-0.250,  0.433),
	vec2(-0.500,  0.000),
	vec2(-0.250, -0.433),
	vec2( 0.250, -0.433),
	vec2( 0.866,  0.500),
	vec2( 0.000,  1.000),
	vec2(-0.866,  0.500),
	vec2(-0.866, -0.500),
	vec2( 0.000, -1.000),
	vec2( 0.866, -0.500)
);

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 col = textureLod(screen_tex, uv, 0.0).rgb;

	// Zero blur anywhere in v in [0.18, 0.84] (guarantees v in [0.20, 0.80] is 100% pixel-sharp)
	float top_mask = smoothstep(focus_top, 0.01, uv.y);
	float bot_mask = smoothstep(focus_bot, 0.99, uv.y);
	float edge_band = max(top_mask, bot_mask);
	float indoor_atten = mix(1.0, 0.15, clamp(indoor_blend, 0.0, 1.0));
	float blur_amt = edge_band * tilt_shift_enabled * indoor_atten;

	if (blur_amt > 0.002) {
		vec2 px = SCREEN_PIXEL_SIZE * blur_radius_px * blur_amt;
		vec3 acc = col * 1.15;
		float w_sum = 1.15;
		for (int i = 0; i < 12; i++) {
			vec2 suv = clamp(uv + DISC_TAPS[i] * px, vec2(0.001), vec2(0.999));
			vec3 s = texture(screen_tex, suv).rgb;
			float luma_s = dot(s, vec3(0.299, 0.587, 0.114));
			float w = 1.0 + smoothstep(0.68, 0.98, luma_s) * 0.45;
			acc += s * w;
			w_sum += w;
		}
		col = acc / w_sum;
	}

	if (grade_enabled > 0.001) {
		float luma = dot(col, vec3(0.299, 0.587, 0.114));
		vec3 warm_hi = col * vec3(1.036, 1.012, 0.960);
		vec3 cool_sh = col * vec3(0.964, 0.988, 1.036);
		vec3 graded = mix(cool_sh, warm_hi, smoothstep(0.15, 0.78, luma));

		float g_luma = dot(graded, vec3(0.299, 0.587, 0.114));
		graded = mix(vec3(g_luma), graded, 1.035);
		graded = clamp(graded * 1.008 - vec3(0.002), vec3(0.0), vec3(1.0));

		vec2 vig_d = (uv - vec2(0.5)) * vec2(1.0, 0.88);
		float vig_t = smoothstep(0.36, 0.82, length(vig_d));
		graded *= (1.0 - vig_t * vignette_strength * mix(1.0, 0.40, indoor_blend));

		col = mix(col, graded, grade_enabled);
	}

	COLOR = vec4(col, 1.0);
}
