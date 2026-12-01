shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, fog_disabled;

// Hand-painted JRPG / FF9 Storybook Water & Waterfall Shader
// Mode A (is_waterfall = false): Calm shimmering pool / stone trough water with scrolling caustics & rim foam
// Mode B (is_waterfall = true): Vertical translucent falling fountain stream ribbons with edge sparkle

uniform bool is_waterfall = false;
uniform vec4 shallow_color : source_color = vec4(0.376, 0.780, 0.776, 0.78); // #60C7C6
uniform vec4 deep_color : source_color = vec4(0.212, 0.569, 0.616, 0.86);    // #36919D
uniform vec4 caustic_color : source_color = vec4(0.878, 0.988, 0.976, 0.95); // #E0FCF9
uniform float scroll_speed : hint_range(0.05, 3.0) = 0.55;
uniform float ripple_scale : hint_range(1.0, 20.0) = 6.5;
uniform float opacity_mul : hint_range(0.1, 1.2) = 0.88;
uniform bool compensate_aces = true;

vec3 invert_godot_aces(vec3 target_linear) {
	const float kA = 0.0245786;
	const float kB = 0.000090537;
	const float kC = 0.983729;
	const float kD = 0.4329510;
	const float kE = 0.238081;
	const float vw = 1.25 * 1.8;
	const float ws = (vw * (vw + kA) - kB) / (vw * (kC * vw + kD) + kE);
	mat3 m2_inv = mat3(
		vec3(0.643038, 0.059269, 0.005962),
		vec3(0.311187, 0.931436, 0.063929),
		vec3(0.045775, 0.009295, 0.930118)
	);
	mat3 m1_inv = mat3(
		vec3(1.764741, -0.147028, -0.036337),
		vec3(-0.675778, 1.160252, -0.162436),
		vec3(-0.088963, -0.013224, 1.198773)
	);
	vec3 t = clamp(target_linear, vec3(0.0), vec3(0.996));
	vec3 u = clamp(m2_inv * (t * ws), vec3(-0.0002), vec3(1.0 / kC - 0.001));
	vec3 qa = vec3(1.0) - kC * u;
	vec3 qb = vec3(kA) - kD * u;
	vec3 qc = -(vec3(kB) + kE * u);
	vec3 disc = max(qb * qb - 4.0 * qa * qc, vec3(0.0));
	vec3 v = (-qb + sqrt(disc)) / (2.0 * qa);
	return max((m1_inv * v) / 1.8, vec3(0.0));
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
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

void fragment() {
	float t = TIME * scroll_speed;
	vec3 out_col = shallow_color.rgb;
	float out_alpha = shallow_color.a;

	if (!is_waterfall) {
		vec2 centered = UV * 2.0 - 1.0;
		float radial = length(centered);
		float n1 = value_noise(UV * ripple_scale + vec2(t * 0.45, t * 0.30));
		float n2 = value_noise(UV * (ripple_scale * 1.35) - vec2(t * 0.35, -t * 0.50));
		float caustic_field = abs(n1 - n2);
		float caustic_line = 1.0 - smoothstep(0.04, 0.16, caustic_field);
		float ring_wave = sin(radial * 18.0 - t * 3.8 + n1 * 2.4) * 0.5 + 0.5;
		float ring_hi = smoothstep(0.76, 0.96, ring_wave) * 0.42;
		float rim_foam = smoothstep(0.78, 0.98, radial) * 0.55;

		out_col = mix(deep_color.rgb, shallow_color.rgb, clamp(0.45 + 0.45 * n1 + 0.15 * radial, 0.0, 1.0));
		out_col = mix(out_col, caustic_color.rgb, clamp(caustic_line * 0.65 + ring_hi + rim_foam, 0.0, 0.92));
		out_alpha = mix(deep_color.a, caustic_color.a, clamp(caustic_line * 0.5 + rim_foam, 0.0, 1.0)) * opacity_mul;
	} else {
		float edge_fade = sin(clamp(UV.x, 0.0, 1.0) * 3.14159265);
		float streak_a = value_noise(vec2(UV.x * 11.0, UV.y * 4.5 - t * 3.2));
		float streak_b = value_noise(vec2(UV.x * 18.0 + 3.1, UV.y * 7.0 - t * 4.8));
		float foam_lip = (1.0 - smoothstep(0.0, 0.22, UV.y)) * 0.70 + smoothstep(0.76, 1.0, UV.y) * 0.80;
		float ribbon = smoothstep(0.28, 0.85, streak_a * 0.6 + streak_b * 0.45 + foam_lip * 0.55);

		out_col = mix(shallow_color.rgb, caustic_color.rgb, clamp(ribbon * 0.85 + foam_lip * 0.35, 0.0, 1.0));
		out_alpha = clamp((0.25 + ribbon * 0.72) * edge_fade * opacity_mul, 0.0, 0.94);
	}

	ALBEDO = compensate_aces ? invert_godot_aces(out_col) : out_col;
	ALPHA = out_alpha;
}
