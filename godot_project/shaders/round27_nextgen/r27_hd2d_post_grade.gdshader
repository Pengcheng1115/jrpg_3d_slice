shader_type canvas_item;

// Round 27 Next-Gen HD-2D Split-Tone Film Grade & Edge-Only Tilt-Shift DOF
// - Central 60%+ band (v in [0.18, 0.84]) is 100.0% pixel-sharp (0 blur!)
// - Subtle optical edge bokeh ONLY outside [0.18, 0.84] ([T] toggleable, attenuated indoors)
// - Octopath II / S1-S6 split-tone grade: cool twilight-slate shadows, warm honey-gold highlights,
//   restrained S-curve film contrast (1.07), and warm chiaroscuro vignette (0.085 outdoor / 0.11 indoor).

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;

uniform float tilt_shift_enabled : hint_range(0.0, 1.0) = 1.0;
uniform float grade_enabled : hint_range(0.0, 1.0) = 1.0;
uniform float indoor_blend : hint_range(0.0, 1.0) = 0.0;

uniform float focus_top : hint_range(0.05, 0.19) = 0.18;
uniform float focus_bot : hint_range(0.81, 0.95) = 0.84;
uniform float blur_radius_px : hint_range(0.0, 8.0) = 4.2;
uniform float vignette_outdoor : hint_range(0.0, 0.25) = 0.075;
uniform float vignette_indoor : hint_range(0.0, 0.25) = 0.095;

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

	// Central [0.18, 0.84] band stays 100.0% pixel-sharp (zero blur!)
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
		vec3 cool_sh = col * vec3(0.94, 0.97, 1.06);
		vec3 warm_hi = col * vec3(1.06, 1.01, 0.92);
		vec3 graded = mix(cool_sh, warm_hi, smoothstep(0.14, 0.76, luma));

		// Preserve rich cool twilight-slate shadow toe (never crush shadows < 0.04 to pitch black)
		float shadow_toe = 1.0 - smoothstep(0.0, 0.22, luma);
		graded += vec3(0.016, 0.019, 0.028) * shadow_toe;

		// Restrained filmic S-curve contrast (1.07) protected by shadow toe so blacks never clip
		float g_luma = dot(graded, vec3(0.299, 0.587, 0.114));
		graded = mix(vec3(g_luma), graded, 1.04);
		vec3 s_curve = graded * graded * (3.0 - 2.0 * graded);
		float mid_hi_w = smoothstep(0.05, 0.28, g_luma);
		graded = mix(graded, s_curve, 0.12 * mid_hi_w);
		graded = clamp(graded + (graded - vec3(0.5)) * (0.07 * mid_hi_w), vec3(0.0), vec3(1.0));

		// Gentle warm chiaroscuro vignette (0.075 outdoor / 0.095 indoor) without crushing dark corners
		vec2 vig_d = (uv - vec2(0.5)) * vec2(1.0, 0.88);
		float vig_t = smoothstep(0.36, 0.84, length(vig_d));
		float vig_str = mix(vignette_outdoor, vignette_indoor, clamp(indoor_blend, 0.0, 1.0));
		graded *= (1.0 - vig_t * vig_str * smoothstep(0.02, 0.14, g_luma) * vec3(0.90, 0.98, 1.12));

		col = mix(col, graded, grade_enabled);
	}

	COLOR = vec4(col, 1.0);
}
