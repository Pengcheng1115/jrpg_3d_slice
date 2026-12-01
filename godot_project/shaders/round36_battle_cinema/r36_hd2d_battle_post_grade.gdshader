shader_type canvas_item;

// Round 36 Battle Cinema & Outskirts HD-2D Post-Grade Shader
// - Preserves R28's razor-sharp central band [0.18, 0.84] & clean outdoor/indoor grade at rest (combat_blend=0, cinema_blend=0)
// - Smoothly applies combat atmosphere (warmer key / cooler shadow split, framing vignette, subtle tilt-shift tightening)
// - Adds Chain Attack / Ultimate theater mode: radial spotlight centered on cinema_focus_uv,
//   dimmed & subtly desaturated outer arena, crisp glowing clash center, and subtle golden corner speed-streaks
// - Adds crisp golden-white impact flash with highlight shoulder protection (never washes out)

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;

uniform float tilt_shift_enabled : hint_range(0.0, 1.0) = 1.0;
uniform float grade_enabled : hint_range(0.0, 1.0) = 1.0;
uniform float indoor_blend : hint_range(0.0, 1.0) = 0.0;

uniform float focus_top : hint_range(0.05, 0.19) = 0.18;
uniform float focus_bot : hint_range(0.81, 0.95) = 0.84;
uniform float blur_radius_px : hint_range(0.0, 8.0) = 3.8;
uniform float vignette_outdoor : hint_range(0.0, 0.25) = 0.055;
uniform float vignette_indoor : hint_range(0.0, 0.25) = 0.075;

uniform float combat_blend : hint_range(0.0, 1.0) = 0.0;
uniform float cinema_blend : hint_range(0.0, 1.0) = 0.0;
uniform vec2 cinema_focus_uv = vec2(0.5, 0.52);
uniform float impact_flash : hint_range(0.0, 1.0) = 0.0;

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

	float c_t = clamp(combat_blend, 0.0, 1.0);
	float cin_t = clamp(cinema_blend, 0.0, 1.0);
	float in_t = clamp(indoor_blend, 0.0, 1.0);

	float aspect = SCREEN_PIXEL_SIZE.y / max(SCREEN_PIXEL_SIZE.x, 0.0001);
	vec2 focus_delta = (uv - cinema_focus_uv) * vec2(aspect, 1.0);
	float focus_dist = length(focus_delta);

	// Central [0.18, 0.84] band stays 100.0% pixel-sharp at rest; combat subtly tightens framing,
	// while cinema mode keeps a razor-sharp radial window around the clash focus.
	float eff_focus_top = mix(focus_top, min(focus_top + 0.03, 0.22), c_t);
	float eff_focus_bot = mix(focus_bot, max(focus_bot - 0.03, 0.78), c_t);
	float top_mask = smoothstep(eff_focus_top, 0.01, uv.y);
	float bot_mask = smoothstep(eff_focus_bot, 0.99, uv.y);
	float edge_band = max(top_mask, bot_mask);
	float radial_edge = smoothstep(0.18, 0.52, focus_dist);
	float eff_blur_mask = mix(edge_band, max(edge_band * 0.45, radial_edge), cin_t);
	float indoor_atten = mix(1.0, 0.15, in_t);
	float blur_amt = eff_blur_mask * tilt_shift_enabled * indoor_atten;

	if (blur_amt > 0.002) {
		float eff_radius = mix(mix(blur_radius_px, blur_radius_px + 0.75, c_t), blur_radius_px + 1.45, cin_t);
		vec2 px = SCREEN_PIXEL_SIZE * eff_radius * blur_amt;
		vec3 acc = col * 1.15;
		float w_sum = 1.15;
		for (int i = 0; i < 12; i++) {
			vec2 suv = clamp(uv + DISC_TAPS[i] * px, vec2(0.001), vec2(0.999));
			vec3 s = texture(screen_tex, suv).rgb;
			float luma_s = dot(s, vec3(0.299, 0.587, 0.114));
			float w = 1.0 + smoothstep(0.68, 0.98, luma_s) * 0.35;
			acc += s * w;
			w_sum += w;
		}
		col = acc / w_sum;
	}

	if (grade_enabled > 0.001) {
		float luma = dot(col, vec3(0.299, 0.587, 0.114));
		vec3 sh_tint = mix(vec3(0.975, 0.992, 1.032), vec3(0.948, 0.980, 1.056), c_t);
		vec3 hi_tint = mix(vec3(1.022, 1.004, 0.968), vec3(1.046, 1.010, 0.946), c_t);
		vec3 cool_sh = col * sh_tint;
		vec3 warm_hi = col * hi_tint;
		vec3 graded = mix(cool_sh, warm_hi, smoothstep(0.16, 0.78, luma));

		// Clean shadow toe so dark recesses retain detail and never crush below ~0.04
		float shadow_toe = 1.0 - smoothstep(0.0, 0.22, luma);
		graded += vec3(0.024, 0.026, 0.034) * shadow_toe;

		// Subtle midtone micro-contrast & color punch during combat
		float g_luma = dot(graded, vec3(0.299, 0.587, 0.114));
		graded = mix(vec3(g_luma), graded, mix(1.025, 1.068, c_t));
		float mid_band = smoothstep(0.08, 0.26, g_luma) * (1.0 - smoothstep(0.66, 0.90, g_luma));
		graded += (graded - vec3(0.5)) * (mix(0.025, 0.056, c_t) * mid_band);

		// Chain Attack / Ultimate theater mode: tight radial spotlight + outer twilight desat/dim + subtle corner wind-streaks
		if (cin_t > 0.002) {
			float spot_mask = 1.0 - smoothstep(0.15, 0.46, focus_dist);
			float outer_w = (1.0 - spot_mask) * cin_t;
			float c_lum = dot(graded, vec3(0.299, 0.587, 0.114));
			vec3 outer_desat = mix(vec3(c_lum), graded, mix(1.0, 0.44, outer_w));
			vec3 outer_dimmed = outer_desat * mix(vec3(1.0), vec3(0.14, 0.17, 0.26), outer_w);
			graded = outer_dimmed * mix(1.0, 1.12, spot_mask * cin_t);

			float corner_mask = smoothstep(0.28, 0.78, focus_dist);
			if (corner_mask > 0.002) {
				float ang = atan(focus_delta.y, focus_delta.x);
				float streak_a = pow(max(0.0, sin(ang * 26.0 + TIME * 5.2) * 0.5 + 0.5), 4.0);
				float streak_b = pow(max(0.0, cos(ang * 42.0 - TIME * 3.8) * 0.5 + 0.5), 5.0);
				float streak = streak_a * 0.65 + streak_b * 0.35;
				graded += vec3(1.0, 0.85, 0.44) * (streak * corner_mask * 0.065 * cin_t);
			}
		}

		// Crisp brief golden-white impact boost capped cleanly so highlights never wash out
		float fl = clamp(impact_flash, 0.0, 1.0);
		if (fl > 0.001) {
			float spot_boost = mix(0.75, 1.10, 1.0 - smoothstep(0.18, 0.75, focus_dist));
			graded += vec3(1.0, 0.95, 0.84) * (fl * 0.19 * spot_boost);
		}

		// Gentle highlight shoulder rolloff preserving bright stone/roof detail
		float max_c = max(graded.r, max(graded.g, graded.b));
		float hi_excess = max_c - 0.84;
		if (hi_excess > 0.0) {
			float shoulder = 0.84 + hi_excess / (1.0 + hi_excess * 2.4);
			graded *= shoulder / max(max_c, 0.0001);
		}
		graded = clamp(graded, vec3(0.0), vec3(1.0));

		// Soft breathable edge vignette (0.055 explore -> 0.135 combat -> deeper theater rim)
		vec2 vig_d = (uv - vec2(0.5)) * vec2(1.0, 0.88);
		float vig_t = smoothstep(0.38, 0.86, length(vig_d));
		float combat_vig = mix(vignette_outdoor, 0.135, c_t);
		float vig_str = mix(combat_vig, vignette_indoor, in_t);
		vig_str = mix(vig_str, max(vig_str, 0.175), cin_t);
		float vig_luma = dot(graded, vec3(0.299, 0.587, 0.114));
		graded *= (1.0 - vig_t * vig_str * smoothstep(0.02, 0.14, vig_luma) * vec3(0.92, 0.98, 1.08));

		col = mix(col, graded, grade_enabled);
	}

	COLOR = vec4(col, 1.0);
}
