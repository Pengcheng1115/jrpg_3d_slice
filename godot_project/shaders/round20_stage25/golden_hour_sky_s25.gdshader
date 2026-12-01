shader_type sky;

// Stage 2.5 C2_03 Golden-Hour Evening Sky Dome
// Deep cerulean zenith (#0C66B8) -> crisp sky blue (#47A7DC) -> bright aqua-lake (#BCE5EA)
// blending into warm peach-gold twilight mist (#F3DFB5) near horizon, flanked by left/right
// hand-painted volumetric cumulus clouds with warm cream-gold sunlit rims (#FFF8DE)
// and cool periwinkle-grey-blue undersides (#9DB3CC).

group_uniforms sky_palette;
uniform vec3 sky_zenith_color : source_color = vec3(0.047, 0.400, 0.722);   // #0C66B8
uniform vec3 sky_mid_color : source_color = vec3(0.278, 0.655, 0.863);      // #47A7DC
uniform vec3 sky_aqua_horizon : source_color = vec3(0.737, 0.898, 0.918);   // #BCE5EA
uniform vec3 sky_peach_mist : source_color = vec3(0.953, 0.875, 0.710);     // #F3DFB5
uniform vec3 ground_color : source_color = vec3(0.240, 0.340, 0.440);

group_uniforms cumulus_clouds;
uniform vec3 cloud_lit_color : source_color = vec3(1.000, 0.973, 0.871);    // #FFF8DE
uniform vec3 cloud_mid_color : source_color = vec3(0.961, 0.902, 0.788);
uniform vec3 cloud_shadow_color : source_color = vec3(0.616, 0.702, 0.800); // #9DB3CC
uniform float cloud_coverage : hint_range(0.0, 0.78) = 0.0;
uniform float cloud_drift_speed : hint_range(0.0, 0.05) = 0.004;

group_uniforms sun_scatter;
uniform vec3 sunbeam_source_dir = vec3(-0.88, 0.36, 0.30);
uniform vec3 cam_forward_xz = vec3(0.272, 0.0, -0.962);
uniform float sunbeam_strength : hint_range(0.0, 0.6) = 0.14;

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
	return mix(mix(nx00, nx10, f.y), mix(nx01, nx11, f.y), f.z);
}

float fbm3(vec3 p) {
	float v = 0.0;
	float a = 0.52;
	for (int i = 0; i < 4; i++) {
		v += a * noise3(p);
		p = p * 2.04 + vec3(13.1, 7.7, 5.3);
		a *= 0.48;
	}
	return v;
}

float billow3(vec3 p) {
	float n = noise3(p);
	float b = 1.0 - abs(n * 2.0 - 1.0);
	return b * b;
}

float sample_cumulus(vec3 dir, vec3 p, float y_clamped, float side_offset) {
	float macro = fbm3(p * 0.90 + vec3(1.2, 0.3, 2.4));
	float puffs = billow3(p * 2.10 + vec3(0.0, 1.1, 0.0));
	float fine_puffs = billow3(p * 4.20 + vec3(4.0, 1.4, -1.9));

	// Frame left & right edges with towering cumulus banks while keeping central windmill sky clear
	float base_cut = smoothstep(0.015, 0.055, y_clamped);
	float top_taper = smoothstep(0.36, 0.11, y_clamped);
	float envelope = base_cut * (0.42 + 0.58 * top_taper);

	float side_abs = abs(side_offset);
	float bank_bias = smoothstep(0.18, 0.46, side_abs) * 0.28 - (1.0 - smoothstep(0.05, 0.24, side_abs)) * 0.22;
	float raw = (macro * 0.56 + puffs * 0.30 + fine_puffs * 0.14) + bank_bias;
	return raw * envelope - (1.0 - cloud_coverage) * 0.60;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float y = dir.y;

	// Deep cobalt zenith -> crisp sky blue -> luminous aqua -> warm peach-gold horizon mist
	float t_aqua = smoothstep(0.0, 0.075, max(y, 0.0));
	float t_mid = smoothstep(0.05, 0.19, max(y, 0.0));
	float t_zenith = smoothstep(0.16, 0.42, max(y, 0.0));

	vec3 horizon_mix = mix(sky_peach_mist, sky_aqua_horizon, smoothstep(0.0, 0.055, max(y, 0.0)));
	vec3 sky_col = mix(horizon_mix, sky_mid_color, t_mid);
	sky_col = mix(sky_col, sky_zenith_color, t_zenith);
	sky_col = mix(sky_col, sky_aqua_horizon, (1.0 - t_aqua) * 0.35);

	// Warm golden-peach horizon band intensified slightly toward the left sun azimuth
	vec3 sun_src = normalize(sunbeam_source_dir);
	float sun_align = clamp(dot(dir, sun_src) * 0.5 + 0.5, 0.0, 1.0);
	float horizon_mist = exp(-max(y, 0.0) * 14.5) * smoothstep(-0.08, 0.02, y);
	sky_col = mix(sky_col, sky_peach_mist, horizon_mist * (0.42 + 0.36 * pow(sun_align, 2.0)));

	if (y < 0.0) {
		float g_t = smoothstep(0.0, -0.20, y);
		sky_col = mix(sky_peach_mist * 0.72, ground_color, g_t);
	}

	if (!AT_CUBEMAP_PASS && y > -0.02) {
		// Compute lateral azimuth relative to hero camera look direction so cloud banks frame left & right cleanly
		vec2 fwd2 = normalize(cam_forward_xz.xz);
		vec2 right2 = vec2(-fwd2.y, fwd2.x);
		float side_offset = dot(dir.xz, right2);

		// Sculpted cumulus banks (disabled when cloud_coverage <= 0.01 so panorama backdrop holds single unified clouds)
		if (cloud_coverage > 0.01) {
			vec3 cloud_p = vec3(dir.x * 2.4 - TIME * cloud_drift_speed, y * 7.8, dir.z * 2.4 + TIME * cloud_drift_speed * 0.15);
			float shape = sample_cumulus(dir, cloud_p, y, side_offset);
			float cloud_alpha = smoothstep(0.24, 0.30, shape) * smoothstep(0.015, 0.052, y);

			if (cloud_alpha > 0.002) {
				vec3 sun_off = normalize(vec3(sun_src.x, 0.65, sun_src.z)) * 0.15;
				float shape_sun = sample_cumulus(dir, cloud_p + sun_off, y + 0.012, side_offset);
				float grad_lit = clamp((shape - shape_sun) * 3.8 + 0.54, 0.0, 1.0);
				float alt_lit = smoothstep(0.035, 0.16, y);
				float sun_side = clamp(dot(dir, sun_src) * 0.5 + 0.5, 0.0, 1.0);
				float lit_factor = clamp(grad_lit * 0.56 + alt_lit * 0.28 + sun_side * 0.20, 0.0, 1.0);

				vec3 c_col = mix(cloud_shadow_color, cloud_mid_color, smoothstep(0.22, 0.48, lit_factor));
				c_col = mix(c_col, cloud_lit_color * 1.05, smoothstep(0.50, 0.78, lit_factor));
				float base_mist = (1.0 - smoothstep(0.025, 0.095, y)) * 0.32;
				c_col = mix(c_col, sky_peach_mist * 0.96, base_mist);
				sky_col = mix(sky_col, c_col, cloud_alpha * 0.95);
			}
		}

		// Subtle warm golden twilight glow rays
		float beam_cone = pow(max(dot(dir, sun_src), 0.0), 3.0);
		float beam_vert = smoothstep(-0.01, 0.04, y) * (1.0 - smoothstep(0.18, 0.40, y));
		sky_col += sky_peach_mist * beam_cone * beam_vert * sunbeam_strength;
	}

	COLOR = sky_col;
}
