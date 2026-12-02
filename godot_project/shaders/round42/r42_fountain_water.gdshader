shader_type spatial;
render_mode cull_back, depth_draw_never, blend_mix, specular_schlick_ggx;

// Wave 3 Crisp Mediterranean Fountain Basin Water Shader
// - Smooth aqua-teal radial depth gradient, delicate hairline animated concentric ripple rings,
//   soft caustic light threads, and tiny crisp specular glints (zero chunky white blobs!).

varying vec2 v_loc;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	v_loc = VERTEX.xz;
}

void fragment() {
	float r_norm = clamp(length(UV - vec2(0.5)) * 2.0, 0.0, 1.0);
	float r_m = length(v_loc);
	float ang = atan(v_loc.y, v_loc.x);

	// Crisp hairline concentric ripple crests (sharp power curve prevents wide white polka-dots)
	float wave_a = sin(r_m * 28.0 - TIME * 4.2 + sin(ang * 5.0 + TIME * 1.1) * 0.35);
	float wave_b = sin(r_m * 42.0 - TIME * 5.8 - cos(ang * 3.0) * 0.25);
	float hairline_a = pow(clamp(wave_a, 0.0, 1.0), 10.0) * (1.0 - smoothstep(0.75, 0.98, r_norm));
	float hairline_b = pow(clamp(wave_b, 0.0, 1.0), 14.0) * (1.0 - smoothstep(0.55, 0.92, r_norm));

	// Delicate underwater caustic filigree threads
	float c1 = sin(v_loc.x * 7.5 + sin(v_loc.y * 5.2 + TIME * 1.6) * 1.2);
	float c2 = cos(v_loc.y * 7.8 - sin(v_loc.x * 4.8 - TIME * 1.4) * 1.2);
	float caustic = pow(clamp(1.0 - abs(c1 * c2), 0.0, 1.0), 12.0) * 0.36;

	// Tiny sharp sun glints dancing across shallow basin
	float glint_wave = sin(v_loc.x * 19.0 + TIME * 2.6) * cos(v_loc.y * 21.0 - TIME * 2.1);
	float sun_glint = pow(clamp(glint_wave, 0.0, 1.0), 28.0) * 0.95;

	// Fine splash ring tightly hugging central pillar + subtle stone basin rim meniscus
	float center_splash = exp(-pow((r_norm - 0.21) / 0.032, 2.0)) * 0.42;
	float rim_meniscus = smoothstep(0.925, 0.995, r_norm) * 0.48;

	// Rich Mediterranean depth tinting
	vec3 deep_teal = vec3(0.08, 0.42, 0.56);
	vec3 mid_aqua = vec3(0.18, 0.62, 0.74);
	vec3 bright_shallow = vec3(0.46, 0.84, 0.90);
	float depth_t = smoothstep(0.16, 0.52, r_norm) * (1.0 - smoothstep(0.72, 0.98, r_norm) * 0.55);

	vec3 col = mix(deep_teal, mid_aqua, depth_t);
	col = mix(col, bright_shallow, clamp(caustic + hairline_a * 0.35, 0.0, 0.75));
	float white_accent = clamp(hairline_a * 0.42 + hairline_b * 0.30 + center_splash + rim_meniscus + sun_glint, 0.0, 0.92);
	col = mix(col, vec3(0.96, 0.99, 1.0), white_accent);

	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.2);
	ALBEDO = col;
	ALPHA = clamp(0.68 + fresnel * 0.18 + white_accent * 0.24, 0.64, 0.94);
	ROUGHNESS = 0.04;
	SPECULAR = 0.92;
}
