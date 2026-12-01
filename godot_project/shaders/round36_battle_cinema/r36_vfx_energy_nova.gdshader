shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

// Round 36 Swirling Volumetric Elemental Vortex / Ribbon / Hex-Shield Shader
// - elem_style: 0=wind ribbons, 1=molten flame tongues, 2=earth shock strata, 3=holy light shafts
// - Supports u_edge_softness for horizontal left/right feathering on open shield domes & quads
// - Aggressive jagged FBM upper-rim erosion for v > 0.28 so cones NEVER look like flat plastic lampshades!
// - Optional hexagonal energy grid (shield_grid) for Baron's compact energy buckler

uniform vec4 base_color : source_color = vec4(0.18, 0.86, 0.72, 1.0);
uniform vec4 core_color : source_color = vec4(0.95, 1.0, 0.96, 1.0);
uniform int elem_style = 0;
uniform float progress : hint_range(0.0, 1.0) = 0.35;
uniform float intensity : hint_range(0.0, 4.0) = 1.85;
uniform float swirl_speed : hint_range(-8.0, 8.0) = 2.8;
uniform float twist_amount : hint_range(-6.0, 6.0) = 2.4;
uniform float fresnel_power : hint_range(0.5, 6.0) = 2.0;
uniform float opacity : hint_range(0.0, 1.0) = 0.58;
uniform float edge_softness : hint_range(0.02, 0.48) = 0.22;
uniform float u_edge_softness : hint_range(0.0, 0.48) = 0.0;
uniform float shield_grid : hint_range(0.0, 1.0) = 0.0;

float _hash21_periodic(vec2 p, vec2 period) {
	vec2 w = mod(p, period);
	w = fract(w * vec2(127.1, 311.7));
	w += dot(w, w + 34.23);
	return fract(w.x * w.y);
}

float _periodic_noise(vec2 p, vec2 period) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = _hash21_periodic(i, period);
	float b = _hash21_periodic(i + vec2(1.0, 0.0), period);
	float c = _hash21_periodic(i + vec2(0.0, 1.0), period);
	float d = _hash21_periodic(i + vec2(1.0, 1.0), period);
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float _periodic_fbm(vec2 p, vec2 period) {
	float sum = 0.0;
	float amp = 0.52;
	vec2 per = period;
	vec2 q = p;
	for (int k = 0; k < 3; k++) {
		sum += amp * _periodic_noise(q, per);
		q *= 2.0;
		per *= 2.0;
		amp *= 0.48;
	}
	return sum;
}

float _hex_edge(vec2 uv_p) {
	vec2 r = vec2(1.0, 1.7320508);
	vec2 h = r * 0.5;
	vec2 a = mod(uv_p, r) - h;
	vec2 b = mod(uv_p - h, r) - h;
	vec2 gv = dot(a, a) < dot(b, b) ? a : b;
	float d = max(abs(gv.x), dot(abs(gv), normalize(r)));
	return smoothstep(0.41, 0.49, d);
}

void fragment() {
	float u = fract(UV.x);
	float v = clamp(UV.y, 0.0, 1.0);
	float p = clamp(progress, 0.0, 1.0);
	float t_anim = TIME * swirl_speed + p * 2.5;

	float u_twisted = fract(u + v * twist_amount * 0.16 - t_anim * 0.16);
	float pattern = 0.0;
	float hot_vein = 0.0;

	if (elem_style == 1) {
		vec2 q = vec2(u_twisted * 6.0, v * 3.5 - TIME * abs(swirl_speed) * 0.88);
		float n = _periodic_fbm(q, vec2(6.0, 128.0));
		float tongues = 0.5 + 0.5 * sin(u_twisted * TAU * 6.0 + n * 5.6 - v * 3.6);
		pattern = clamp(mix(n, tongues, 0.52) * (1.16 - v * 0.34), 0.0, 1.0);
		hot_vein = smoothstep(0.54, 0.90, pattern);
	} else if (elem_style == 2) {
		vec2 q = vec2(u * 8.0 + sin(v * 6.0) * 0.3, v * 5.5 - p * 2.2);
		float n = _periodic_fbm(q, vec2(8.0, 128.0));
		float strata = 0.5 + 0.5 * sin(v * 18.0 - p * 9.0 + n * 4.0);
		pattern = clamp(mix(n, strata, 0.55), 0.0, 1.0);
		hot_vein = smoothstep(0.60, 0.92, strata * 0.65 + n * 0.55);
	} else if (elem_style == 3) {
		vec2 q = vec2(u * 10.0, v * 2.0 - TIME * 0.7);
		float n = _periodic_fbm(q, vec2(10.0, 128.0));
		float beams = pow(0.5 + 0.5 * sin(u * TAU * 8.0 + TIME * 1.4), 1.6);
		pattern = clamp(mix(beams, n, 0.42), 0.0, 1.0);
		hot_vein = smoothstep(0.55, 0.88, beams * 0.75 + n * 0.35);
	} else {
		vec2 q = vec2(u_twisted * 6.0, v * 3.0 - t_anim * 0.45);
		float n = _periodic_fbm(q, vec2(6.0, 128.0));
		float ribbons = 0.5 + 0.5 * sin(u_twisted * TAU * 5.0 + n * 4.8);
		pattern = clamp(mix(n, ribbons, 0.58), 0.0, 1.0);
		hot_vein = smoothstep(0.56, 0.92, ribbons * 0.68 + n * 0.46);
	}

	float soft = clamp(edge_softness, 0.02, 0.48);
	float v_mask = smoothstep(0.0, soft, v) * (1.0 - smoothstep(1.0 - soft, 1.0, v));

	// Horizontal u edge feathering for open shield arcs / flat ribbon quads (eliminates rectangle borders!)
	float u_mask = 1.0;
	if (u_edge_softness > 0.001) {
		float us = clamp(u_edge_softness, 0.01, 0.48);
		u_mask = smoothstep(0.0, us, UV.x) * (1.0 - smoothstep(1.0 - us, 1.0, UV.x));
	}

	// Aggressive jagged FBM flame/wind-tongue upper erosion for v > 0.28 (zero truncated plastic cone rims!)
	if (shield_grid < 0.1) {
		float upper_t = smoothstep(0.28, 0.95, v);
		float tongue_n = _periodic_fbm(vec2(u_twisted * 7.0, v * 2.2 - TIME * 1.4), vec2(7.0, 128.0));
		float tongue_w = 0.5 + 0.5 * sin(u_twisted * TAU * 7.0 + tongue_n * 5.2);
		float tip_erode = smoothstep(upper_t * 0.92 - 0.06, upper_t * 0.92 + 0.16, tongue_n * 0.58 + tongue_w * 0.52);
		v_mask *= mix(1.0, tip_erode, smoothstep(0.24, 0.46, v));
	}

	// Optional crisp hexagonal energy shield pattern with soft elliptical vignette
	float shield_mod = 1.0;
	if (shield_grid > 0.01) {
		vec2 dome_c = (UV - 0.5) * 2.0;
		float dome_r = length(vec2(dome_c.x * 1.02, dome_c.y * 1.08));
		float dome_env = 1.0 - smoothstep(0.55, 0.98, dome_r);
		float hx = _hex_edge(UV * vec2(8.5, 5.5) + vec2(0.0, -TIME * 0.4));
		float rim_arc = exp(-pow((dome_r - 0.80) / 0.10, 2.0));
		shield_mod = dome_env * mix(1.0, 0.26 + 0.74 * hx + rim_arc * 0.85, shield_grid);
		hot_vein = max(hot_vein, clamp(hx * 0.72 + rim_arc * 0.90, 0.0, 1.0) * shield_grid * dome_env);
	}

	float ndotv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fresnel = pow(1.0 - clamp(ndotv, 0.0, 1.0), fresnel_power);
	float rim_gain = mix(0.68, 1.32, fresnel);

	float bloom_in = smoothstep(0.0, 0.14, p);
	float dissolve_thresh = smoothstep(0.38, 1.0, p);
	float dissolve_mask = smoothstep(dissolve_thresh - 0.18, dissolve_thresh + 0.14, pattern + hot_vein * 0.35);
	float late_alpha = 1.0 - smoothstep(0.50, 1.0, p);

	// Keep non-vein interior airy so heroes & monsters inside vortex remain crystal clear
	float body_density = mix(0.18, 0.92, pattern * pattern);
	float alpha = v_mask * u_mask * shield_mod * bloom_in * dissolve_mask * late_alpha * body_density * opacity;
	alpha = clamp(alpha + v_mask * u_mask * shield_mod * hot_vein * bloom_in * late_alpha * 0.36 * opacity, 0.0, 0.92);

	vec3 col_body = base_color.rgb * (0.90 + 0.45 * pattern);
	vec3 col_hot = core_color.rgb * intensity * rim_gain;
	ALBEDO = mix(col_body, col_hot, clamp(hot_vein * 0.85 + fresnel * 0.40, 0.0, 1.0));
	ALPHA = alpha;
}
