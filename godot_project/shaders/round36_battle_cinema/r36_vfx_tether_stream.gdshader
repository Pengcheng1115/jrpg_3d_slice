shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

// Round 36 Razor-Crisp Flowing Light-Silk Aggro Tether Shader
// - Thin luminous silk filament core + high-contrast flowing light motes anchored at chest height

uniform vec4 base_color : source_color = vec4(0.95, 0.28, 0.14, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.88, 0.48, 1.0);
uniform float scroll_speed : hint_range(-10.0, 10.0) = 2.8;
uniform float pulse_freq : hint_range(1.0, 16.0) = 5.5;
uniform float opacity : hint_range(0.0, 1.0) = 0.76;
uniform float intensity : hint_range(0.0, 4.0) = 2.15;

float _hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float _vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(_hash21(i), _hash21(i + vec2(1.0, 0.0)), u.x),
		mix(_hash21(i + vec2(0.0, 1.0)), _hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	float u = clamp(UV.x, 0.0, 1.0);
	float v_wave = sin(u * 14.0 - TIME * scroll_speed * 2.4) * 0.055;
	float v_dist = abs((UV.y + v_wave) - 0.5) * 2.0;

	float end_taper = smoothstep(0.0, 0.14, u) * (1.0 - smoothstep(0.86, 1.0, u));

	// Razor-sharp luminous central silk filament + delicate gossamer outer sheath
	float core_silk = exp(-v_dist * v_dist * 18.0);
	float outer_silk = smoothstep(0.88, 0.14, v_dist) * 0.28;

	// High-contrast traveling light motes & energy pulses flowing enemy -> tank
	float wisp = _vnoise(vec2(u * 9.0 - TIME * scroll_speed * 1.3, UV.y * 3.0));
	float pulse = pow(0.5 + 0.5 * sin((u * pulse_freq - TIME * scroll_speed * 0.65) * TAU + wisp * 1.2), 4.0);
	float motes = pow(0.5 + 0.5 * sin((u * 8.5 - TIME * scroll_speed * 0.95) * TAU), 8.0) * exp(-v_dist * v_dist * 10.0);

	vec3 col = mix(base_color.rgb, core_color.rgb * intensity, clamp(core_silk * 0.85 + pulse * 0.45 + motes * 0.90, 0.0, 1.0));
	float alpha = end_taper * (outer_silk + core_silk * (0.62 + 0.38 * pulse) + motes * 0.45) * opacity;

	ALBEDO = col;
	ALPHA = clamp(alpha, 0.0, 0.94);
}
