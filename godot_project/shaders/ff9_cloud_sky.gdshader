shader_type sky;

// FF9 / Storybook Hand-Painted Flowing Cumulus Sky Dome
// Rich turquoise-teal zenith, luminous seafoam-aqua horizon, open central azure sky breath,
// sculpted left/right golden-cream cumulus towers drifting smoothly, and diagonal morning sunbeams.

group_uniforms sky_palette;
uniform vec3 sky_zenith_color : source_color = vec3(0.063, 0.333, 0.408);   // #105568
uniform vec3 sky_mid_color : source_color = vec3(0.122, 0.447, 0.490);      // #1F727D
uniform vec3 sky_horizon_color : source_color = vec3(0.427, 0.761, 0.690);  // #6DC2B0
uniform vec3 sky_sun_glow_color : source_color = vec3(0.953, 0.875, 0.647); // #F3DFA5
uniform vec3 ground_color : source_color = vec3(0.306, 0.533, 0.298);       // #4E884C

group_uniforms painted_clouds;
uniform vec3 cloud_lit_color : source_color = vec3(1.000, 0.961, 0.816);    // #FFF5D0
uniform vec3 cloud_mid_color : source_color = vec3(0.929, 0.792, 0.549);    // #EDCA8C
uniform vec3 cloud_shadow_color : source_color = vec3(0.498, 0.553, 0.569); // #7F8D91
uniform float cloud_drift_speed : hint_range(0.0, 0.08) = 0.011;
uniform float cloud_coverage : hint_range(0.25, 0.75) = 0.46;

group_uniforms sunbeams;
uniform vec3 sunbeam_color : source_color = vec3(1.000, 0.914, 0.686);      // #FFE9AF
uniform float sunbeam_strength : hint_range(0.0, 0.8) = 0.20;
uniform vec3 sunbeam_source_dir = vec3(-0.62, 0.40, -0.67);

float hash31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);

	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));

	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	float nxy0 = mix(nx00, nx10, f.y);
	float nxy1 = mix(nx01, nx11, f.y);
	return mix(nxy0, nxy1, f.z);
}

float fbm3(vec3 p) {
	float v = 0.0;
	float a = 0.52;
	for (int i = 0; i < 4; i++) {
		v += a * noise3(p);
		p = p * 2.03 + vec3(13.1, 7.7, 5.3);
		a *= 0.48;
	}
	return v;
}

float billow3(vec3 p) {
	float n = noise3(p);
	float b = 1.0 - abs(n * 2.0 - 1.0);
	return b * b;
}

float sample_cumulus_shape(vec3 dir, vec3 p, float y_clamped) {
	float macro = fbm3(p * 0.92 + vec3(1.4, 0.25, 2.7));
	float puffs = billow3(p * 2.05 + vec3(0.0, 1.2, 0.0));
	float fine_puffs = billow3(p * 4.10 + vec3(4.2, 1.3, -2.1));

	// Vertical cumulus towers sitting nicely in the visible upper battle sky (y = 0.04 .. 0.24)
	float base_cut = smoothstep(0.025, 0.058, y_clamped);
	float top_taper = smoothstep(0.27, 0.095, y_clamped);
	float envelope = base_cut * (0.40 + 0.60 * top_taper);

	// Carve open turquoise sky window in the center-upper sky while framing left & right cumulus banks
	float bank_bias = smoothstep(0.14, 0.44, abs(dir.x + 0.04)) * 0.24 - (1.0 - smoothstep(0.04, 0.24, abs(dir.x + 0.04))) * 0.16;
	float raw = (macro * 0.58 + puffs * 0.28 + fine_puffs * 0.14) + bank_bias;
	return raw * envelope - (1.0 - cloud_coverage) * 0.62;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float y = dir.y;

	// Clear rich turquoise-teal sky gradient matching r4_target_02_grassland_battle
	float t_horizon = smoothstep(0.0, 0.11, max(y, 0.0));
	float t_zenith = smoothstep(0.09, 0.36, max(y, 0.0));
	vec3 sky_col = mix(sky_horizon_color, sky_mid_color, t_horizon);
	sky_col = mix(sky_col, sky_zenith_color, t_zenith);

	// Subtle warm horizon glow toward upper-left sun scatter
	vec3 sun_src = normalize(sunbeam_source_dir);
	float sun_align = clamp(dot(dir, sun_src) * 0.5 + 0.5, 0.0, 1.0);
	float horizon_band = exp(-max(y, 0.0) * 14.0) * smoothstep(-0.08, 0.02, y);
	sky_col = mix(sky_col, sky_sun_glow_color, pow(sun_align, 2.8) * horizon_band * 0.38);

	if (y < 0.0) {
		float g_t = smoothstep(0.0, -0.22, y);
		sky_col = mix(sky_horizon_color * 0.85, ground_color, g_t);
	}

	if (!AT_CUBEMAP_PASS && y > -0.02) {
		// 1. Subtle drifting high cirrus wisps
		vec3 cirrus_p = vec3(dir.x * 1.35 - TIME * cloud_drift_speed * 0.45, y * 13.0, dir.z * 1.35);
		float cirrus_n = fbm3(cirrus_p);
		float cirrus_mask = smoothstep(0.60, 0.75, cirrus_n) * smoothstep(0.05, 0.11, y) * smoothstep(0.40, 0.14, y);
		sky_col = mix(sky_col, mix(sky_horizon_color, cloud_lit_color, 0.48), cirrus_mask * 0.22);

		// 2. Sculpted hand-painted cumulus towers drifting gently across left/right sky
		vec3 cloud_p = vec3(dir.x * 2.5 - TIME * cloud_drift_speed, y * 8.2, dir.z * 2.5 + TIME * cloud_drift_speed * 0.18);
		float shape = sample_cumulus_shape(dir, cloud_p, y);
		float cloud_alpha = smoothstep(0.24, 0.30, shape) * smoothstep(0.020, 0.052, y);

		if (cloud_alpha > 0.002) {
			vec3 sun_off = normalize(vec3(-0.72, 0.62, -0.32)) * 0.16;
			float shape_sun = sample_cumulus_shape(dir, cloud_p + sun_off, y + 0.014);
			float grad_lit = clamp((shape - shape_sun) * 3.8 + 0.52, 0.0, 1.0);
			float alt_lit = smoothstep(0.042, 0.145, y);
			float sun_side = clamp(dot(dir, sun_src) * 0.5 + 0.5, 0.0, 1.0);
			float lit_factor = clamp(grad_lit * 0.56 + alt_lit * 0.32 + sun_side * 0.16, 0.0, 1.0);

			vec3 c_col = mix(cloud_shadow_color, cloud_mid_color, smoothstep(0.22, 0.50, lit_factor));
			c_col = mix(c_col, cloud_lit_color * 1.08, smoothstep(0.52, 0.78, lit_factor));

			float base_mist = (1.0 - smoothstep(0.032, 0.085, y)) * 0.24;
			c_col = mix(c_col, sky_horizon_color * 1.02, base_mist);
			sky_col = mix(sky_col, c_col, cloud_alpha * 0.96);
		}

		// 3. Crisp diagonal morning sunbeams from upper-left sky
		vec3 u_ax = normalize(cross(vec3(0.0, 1.0, 0.0), sun_src));
		vec3 v_ax = cross(sun_src, u_ax);
		float ray_ang = atan(dot(dir, v_ax), dot(dir, u_ax));
		float rays_a = sin(ray_ang * 9.0 + 0.35) * 0.5 + 0.5;
		float rays_b = sin(ray_ang * 17.0 - TIME * 0.14 + 1.2) * 0.5 + 0.5;
		float ray_pattern = smoothstep(0.38, 0.92, rays_a * 0.62 + rays_b * 0.38);
		float beam_cone = pow(max(dot(dir, sun_src), 0.0), 3.4);
		float beam_vert = smoothstep(-0.01, 0.035, y) * (1.0 - smoothstep(0.18, 0.40, y));
		sky_col += sunbeam_color * ray_pattern * beam_cone * beam_vert * sunbeam_strength;
	}

	COLOR = sky_col;
}
