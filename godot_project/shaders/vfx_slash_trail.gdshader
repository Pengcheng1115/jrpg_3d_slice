shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, fog_disabled;

// Stylized Morningwind Slash Trail Shader
// UV.x: 0.0 (arc start) -> 1.0 (arc tip); UV.y: 0.0 (inner trailing edge) -> 1.0 (outer blade edge)

uniform float u_progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 u_color_primary : source_color = vec4(0.32, 0.88, 0.72, 1.0);
uniform vec4 u_color_core : source_color = vec4(1.0, 0.96, 0.82, 1.0);
uniform float u_intensity : hint_range(0.5, 5.0) = 2.1;
uniform float u_tail_len : hint_range(0.15, 0.95) = 0.52;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void fragment() {
	float head = mix(-0.08, 1.28, u_progress);
	float dist_behind = head - UV.x;

	float head_cut = 1.0 - smoothstep(0.0, 0.06, -dist_behind);
	float tail_fade = 1.0 - smoothstep(0.02, u_tail_len, dist_behind);
	float life_fade = 1.0 - smoothstep(0.72, 1.0, u_progress);
	float arc_mask = clamp(head_cut * tail_fade * life_fade, 0.0, 1.0);

	// Painterly brush streaks running along the curved blade
	float streak = noise2(vec2(UV.x * 7.5 - u_progress * 2.0, UV.y * 16.0));
	float blade_profile = smoothstep(0.05, 0.62, UV.y) * (1.0 - smoothstep(0.86, 1.0, UV.y));
	float edge_core = smoothstep(0.58, 0.86, UV.y) * (1.0 - smoothstep(0.88, 0.99, UV.y));

	float brush = clamp(blade_profile * (0.58 + 0.55 * streak) + edge_core * 0.75, 0.0, 1.0);
	float alpha = clamp(arc_mask * brush * 1.15, 0.0, 0.96);
	if (alpha <= 0.005) {
		discard;
	}

	float hot_mix = clamp(edge_core * 0.85 + (1.0 - clamp(dist_behind / 0.16, 0.0, 1.0)) * 0.45, 0.0, 1.0);
	vec3 col = mix(u_color_primary.rgb, u_color_core.rgb, hot_mix);

	ALBEDO = col * u_intensity;
	ALPHA = alpha;
}
