shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, fog_disabled;

// Original Morningwind Astrolabe & Compass-Rose Geometric Floor Sigil Shader
// No commercial game motifs — concentric astrolabe ticks, 12-petal wind-vane arcs,
// counter-rotating diamond filigree, and an 8-point sunlit compass rose.

uniform float u_progress : hint_range(0.0, 1.0) = 0.5;
uniform vec4 u_color_main : source_color = vec4(0.28, 0.82, 0.65, 1.0);
uniform vec4 u_color_accent : source_color = vec4(0.98, 0.82, 0.36, 1.0);
uniform float u_intensity : hint_range(0.5, 4.5) = 2.0;
uniform float u_spin_speed : hint_range(-4.0, 4.0) = 1.0;

vec2 rot2(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

float ring_band(float r, float radius, float half_w) {
	return 1.0 - smoothstep(half_w * 0.45, half_w, abs(r - radius));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 0.99) {
		discard;
	}

	// Unfurl inward->outward cleanly and fade at end
	float appear = smoothstep(0.0, 0.18, u_progress);
	float vanish = 1.0 - smoothstep(0.76, 1.0, u_progress);
	float env = appear * vanish;
	if (env <= 0.005) {
		discard;
	}

	float expand_r = mix(0.32, 1.0, smoothstep(0.0, 0.22, u_progress));
	vec2 q = p / max(expand_r, 0.01);
	float rq = length(q);
	if (rq > 0.99) {
		discard;
	}

	float t_spin = u_progress * 3.14159265 * u_spin_speed;
	float ang_out = atan(q.y, q.x) + t_spin * 0.65;
	float ang_in = atan(q.y, q.x) - t_spin * 1.15;

	// 1. Outer astrolabe double rim + 24 compass degree notches
	float r_outer = ring_band(rq, 0.91, 0.026);
	float r_mid_rim = ring_band(rq, 0.81, 0.016);
	float notch_wave = smoothstep(0.55, 0.88, cos(ang_out * 24.0));
	float notches = smoothstep(0.81, 0.83, rq) * (1.0 - smoothstep(0.89, 0.91, rq)) * notch_wave;

	// 2. 12-petal Morningwind wind-vane filigree band (r ~ 0.60 .. 0.79)
	float petal_r = 0.69 + 0.08 * cos(ang_out * 12.0);
	float petal_arc = ring_band(rq, petal_r, 0.018);

	// 3. Counter-rotating octagram astrolabe diamond frames (0 deg & 45 deg)
	vec2 d1 = rot2(q, t_spin * 0.45);
	vec2 d2 = rot2(q, -t_spin * 0.45 + 0.785398);
	float sq1 = ring_band(max(abs(d1.x), abs(d1.y)), 0.54, 0.017);
	float sq2 = ring_band(max(abs(d2.x), abs(d2.y)), 0.54, 0.017);

	// 4. Inner circle + 8-point Morningwind Compass Rose star
	float r_inner = ring_band(rq, 0.41, 0.018);
	float star_spike = pow(0.5 + 0.5 * cos(ang_in * 8.0), 4.0);
	float compass_star = (1.0 - smoothstep(0.08 + 0.31 * star_spike, 0.12 + 0.31 * star_spike, rq)) * 0.72;
	float hub_ring = ring_band(rq, 0.14, 0.016);

	// Soft ground floor halo
	float base_halo = (1.0 - smoothstep(0.10, 0.92, rq)) * 0.22;

	float main_lines = clamp(r_outer + r_mid_rim + notches * 0.85 + petal_arc + r_inner, 0.0, 1.0);
	float accent_lines = clamp(sq1 + sq2 + compass_star + hub_ring, 0.0, 1.0);
	float alpha = clamp((main_lines * 0.92 + accent_lines * 0.96 + base_halo) * env, 0.0, 0.95);
	if (alpha <= 0.005) {
		discard;
	}

	vec3 col = mix(u_color_main.rgb, u_color_accent.rgb, clamp(accent_lines * 0.88 + base_halo * 0.35, 0.0, 1.0));
	float pulse = 0.90 + 0.16 * sin(u_progress * 14.0);

	ALBEDO = col * (u_intensity * pulse);
	ALPHA = alpha;
}
