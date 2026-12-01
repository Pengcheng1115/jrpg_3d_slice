shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

// Round 36 Razor-Slender Animated Crescent Slash Trail Shader
// - Narrow radial crescent concentrated in v = 0.52..0.90 so monster silhouettes stay clear
// - Sweeping head/tail mask + procedural FBM brush filaments + bright incandescent leading edge

uniform vec4 base_color : source_color = vec4(0.14, 0.72, 0.96, 1.0);
uniform vec4 core_color : source_color = vec4(0.98, 0.99, 1.0, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.35;
uniform float intensity : hint_range(0.0, 4.0) = 2.05;
uniform float noise_scale : hint_range(1.0, 20.0) = 7.5;
uniform float opacity : hint_range(0.0, 1.0) = 0.70;
uniform float blend_mode : hint_range(0.0, 1.0) = 0.0;
uniform float flip_dir : hint_range(-1.0, 1.0) = 1.0;

float _hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float _vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = _hash21(i);
	float b = _hash21(i + vec2(1.0, 0.0));
	float c = _hash21(i + vec2(0.0, 1.0));
	float d = _hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float _fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int k = 0; k < 3; k++) {
		v += amp * _vnoise(p);
		p = p * 2.07 + vec2(13.1, 7.7);
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	float u = (flip_dir < 0.0) ? (1.0 - UV.x) : UV.x;
	float v = clamp(UV.y, 0.0, 1.0);
	float p = clamp(progress, 0.0, 1.0);

	vec2 streak_uv = vec2(u * noise_scale * 0.45 - p * 2.1, v * noise_scale * 2.6);
	float n_main = _fbm(streak_uv);
	float n_fine = _vnoise(vec2(u * noise_scale * 1.25 - p * 3.5, v * noise_scale * 5.2));
	float streak = mix(n_main, n_fine, 0.44);

	float head_u = clamp(p * 2.65 + 0.12, 0.0, 1.25);
	float tail_u = smoothstep(0.16, 0.98, p) * 1.08;
	float head_mask = 1.0 - smoothstep(head_u - 0.10, head_u + 0.02, u);
	float tail_mask = smoothstep(tail_u - 0.30, tail_u + 0.05, u + (streak - 0.5) * 0.20);
	float arc_ends = smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.88, 1.0, u));
	float sweep_mask = clamp(head_mask * tail_mask * arc_ends, 0.0, 1.0);

	// Hollow-center slender crescent concentrated in outer v = 0.58..0.90 so target stays 100% crisp inside!
	float inner_feather = smoothstep(0.56, 0.78, v + (streak - 0.5) * 0.10);
	float outer_feather = 1.0 - smoothstep(0.86, 0.98, v);
	float radial_mask = inner_feather * outer_feather;

	float blade_rim = exp(-pow((v - 0.82) / 0.068, 2.0)) * smoothstep(0.14, 0.82, streak + 0.36);
	float head_flare = exp(-pow((u - clamp(head_u - 0.04, 0.0, 1.0)) / 0.12, 2.0)) * step(p, 0.55);
	float filament = smoothstep(0.34, 0.86, streak + 0.24 * sin(v * 26.0 + n_main * 5.0));

	float late_fade = 1.0 - smoothstep(0.42, 1.0, p);
	float erode_mask = smoothstep(smoothstep(0.38, 1.0, p) * 0.85 - 0.10, 0.92, streak + blade_rim * 0.55);

	float body_a = sweep_mask * radial_mask * mix(0.16, 0.62, filament) * late_fade * erode_mask * opacity;
	float edge_a = sweep_mask * blade_rim * late_fade * min(0.90, opacity * 1.32);
	float alpha = clamp(max(body_a, edge_a) + body_a * 0.25, 0.0, 0.92);

	float hot_mix = clamp(blade_rim * 0.96 + head_flare * 0.55 + blend_mode * 0.25, 0.0, 1.0);
	vec3 saturated_outer = base_color.rgb * (0.95 + 0.45 * filament);
	vec3 hdr_core = core_color.rgb * intensity;

	ALBEDO = mix(saturated_outer, hdr_core, hot_mix);
	ALPHA = alpha;
}
