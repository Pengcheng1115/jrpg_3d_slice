shader_type canvas_item;

// Round 24 C2_03 Golden-Hour Filmic Polish & Toggleable Miniature Tilt-Shift DOF
// Placed on CanvasLayer 0 (strictly below UI Style A HUD layers >= 10).
// - Keeps central focus band (v in [0.28, 0.72]) 100% razor sharp
// - Soft multi-tap optical tilt-shift bokeh only on top (v < 0.28) and bottom (v > 0.72) edges
// - Smart indoor attenuation via indoor_blend -> 1.0 scales blur down to 0.25x
// - Subtle warm-golden highlight & cool shadow fill grading + whisper-light vignette (<= 6.5%)

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;

uniform float tilt_shift_enabled : hint_range(0.0, 1.0) = 1.0;
uniform float grade_enabled : hint_range(0.0, 1.0) = 1.0;
uniform float indoor_blend : hint_range(0.0, 1.0) = 0.0;

uniform float focus_top : hint_range(0.10, 0.45) = 0.28;
uniform float focus_bot : hint_range(0.55, 0.90) = 0.72;
uniform float blur_radius_px : hint_range(0.0, 10.0) = 4.2;
uniform float vignette_strength : hint_range(0.0, 0.08) = 0.062;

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
	vec3 col = texture(screen_tex, uv).rgb;

	// 1. Toggleable Miniature Tilt-Shift DOF (0.0 blur inside v in [0.28, 0.72])
	float top_mask = smoothstep(focus_top, 0.02, uv.y);
	float bot_mask = smoothstep(focus_bot, 0.98, uv.y);
	float edge_band = max(top_mask, bot_mask);
	float indoor_atten = mix(1.0, 0.25, clamp(indoor_blend, 0.0, 1.0));
	float blur_amt = edge_band * tilt_shift_enabled * indoor_atten;

	if (blur_amt > 0.002) {
		vec2 px = SCREEN_PIXEL_SIZE * blur_radius_px * blur_amt;
		vec3 acc = col * 1.15;
		float w_sum = 1.15;
		for (int i = 0; i < 12; i++) {
			vec2 suv = clamp(uv + DISC_TAPS[i] * px, vec2(0.001), vec2(0.999));
			vec3 s = texture(screen_tex, suv).rgb;
			float luma_s = dot(s, vec3(0.299, 0.587, 0.114));
			// Gentle optical highlight bloom weight for authentic miniature lens bokeh
			float w = 1.0 + smoothstep(0.68, 0.98, luma_s) * 0.45;
			acc += s * w;
			w_sum += w;
		}
		col = acc / w_sum;
	}

	// 2. Unified C2_03 Warm Golden-Hour Filmic Grade (without clipping whites or muddying shadows)
	if (grade_enabled > 0.001) {
		float luma = dot(col, vec3(0.299, 0.587, 0.114));
		// Honey-gold highlight warmth + subtle cool-indigo sky fill in shadow regions
		vec3 warm_hi = col * vec3(1.042, 1.014, 0.955);
		vec3 cool_sh = col * vec3(0.958, 0.986, 1.042);
		vec3 graded = mix(cool_sh, warm_hi, smoothstep(0.14, 0.78, luma));

		// Gentle midtone vibrancy & clean contrast polish
		float g_luma = dot(graded, vec3(0.299, 0.587, 0.114));
		graded = mix(vec3(g_luma), graded, 1.045);
		graded = clamp(graded * 1.012 - vec3(0.004), vec3(0.0), vec3(1.0));

		// Whisper-light vignette (strictly <= 6.2% so zero dark corners)
		vec2 vig_d = (uv - vec2(0.5)) * vec2(1.0, 0.88);
		float vig_t = smoothstep(0.32, 0.78, length(vig_d));
		graded *= (1.0 - vig_t * vignette_strength * mix(1.0, 0.45, indoor_blend));

		col = mix(col, graded, grade_enabled);
	}

	COLOR = vec4(col, 1.0);
}
