shader_type sky;

// Stage 3 Golden-Hour Sky Dome with Rich Left/Right Volumetric Cumulus Banks
// Works uniformly in 360 degrees for all Stage 3 cameras (3A Plaza -> 3E Aerial/Walkthrough)
// without any double-cloud ghosting against the distant horizon valley curtain.

group_uniforms sky_palette;
uniform vec3 sky_zenith_color : source_color = vec3(0.055, 0.400, 0.710);   // #0E66B5
uniform vec3 sky_mid_color : source_color = vec3(0.278, 0.651, 0.859);      // #47A6DB
uniform vec3 sky_aqua_horizon : source_color = vec3(0.737, 0.898, 0.918);   // #BCE5EA
uniform vec3 sky_peach_mist : source_color = vec3(0.949, 0.871, 0.753);     // #F2DEC0
uniform vec3 ground_color : source_color = vec3(0.220, 0.320, 0.420);

group_uniforms cumulus_clouds;
uniform vec3 cloud_lit_color : source_color = vec3(1.000, 0.976, 0.894);    // #FFF9E4
uniform vec3 cloud_mid_color : source_color = vec3(0.953, 0.886, 0.769);    // #F3E2C4
uniform vec3 cloud_shadow_color : source_color = vec3(0.561, 0.659, 0.776); // #8FA8C6
uniform float cloud_coverage : hint_range(0.0, 0.85) = 0.64;
uniform float cloud_drift_speed : hint_range(0.0, 0.05) = 0.003;

group_uniforms sun_scatter;
uniform vec3 sunbeam_source_dir = vec3(-0.88, 0.36, 0.30);
uniform vec3 cam_forward_xz = vec3(0.276, 0.0, -0.961);
uniform float sunbeam_strength : hint_range(0.0, 0.6) = 0.11;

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

float puff_lobe(vec2 uv, vec2 center, vec2 radii) {
	vec2 d = (uv - center) / max(radii, vec2(0.01));
	return clamp(1.0 - dot(d, d), 0.0, 1.0);
}

float sample_hero_cumulus(vec3 dir, vec3 p, float y, float side_offset, float fwd_align) {
	// Hero painterly cumulus towers flanking Left (X_screen 6..35%) & Right (X_screen 66..100%)
	// while keeping central sky behind the Giant Windmill open azure blue.
	vec2 sky_uv = vec2(side_offset, y);
	float front_hemi = smoothstep(-0.10, 0.45, fwd_align);

	// Left billowing cumulus tower + low shelf trailing toward valley
	float l_main = puff_lobe(sky_uv, vec2(-0.43, 0.21), vec2(0.14, 0.16));
	float l_head = puff_lobe(sky_uv, vec2(-0.42, 0.30), vec2(0.09, 0.10));
	float l_wing_l = puff_lobe(sky_uv, vec2(-0.56, 0.14), vec2(0.16, 0.10));
	float l_wing_r = puff_lobe(sky_uv, vec2(-0.29, 0.11), vec2(0.14, 0.075));

	// Right billowing towering cumulus framing top-right corner above mountains
	float r_main = puff_lobe(sky_uv, vec2(0.56, 0.29), vec2(0.18, 0.19));
	float r_crest = puff_lobe(sky_uv, vec2(0.62, 0.41), vec2(0.14, 0.13));
	float r_mid = puff_lobe(sky_uv, vec2(0.42, 0.22), vec2(0.13, 0.12));
	float r_shelf = puff_lobe(sky_uv, vec2(0.28, 0.12), vec2(0.16, 0.065));

	float hero_lobes = max(
		max(max(l_main, l_head), max(l_wing_l, l_wing_r)),
		max(max(r_main, r_crest), max(r_mid, r_shelf))
	) * front_hemi;

	// Ambient 360-degree cumulus envelope for walkthrough / side views
	float side_abs = abs(side_offset);
	float center_clear = mix(1.0, smoothstep(0.10, 0.32, side_abs), front_hemi);
	float band_env = smoothstep(0.015, 0.065, y) * smoothstep(0.48, 0.16, y);

	float macro = fbm3(p * 1.15 + vec3(1.7, 0.4, 2.3));
	float puffs = billow3(p * 2.45 + vec3(0.3, 1.2, -0.5));
	float fine = billow3(p * 5.20 + vec3(4.1, 1.5, -1.8));
	float cloud_noise = macro * 0.54 + puffs * 0.32 + fine * 0.14;

	float hero_field = hero_lobes * 0.46 + (cloud_noise - 0.32) * 0.92 * smoothstep(0.02, 0.35, hero_lobes);
	float ambient_field = (cloud_noise * band_env * 0.88 - (1.0 - cloud_coverage) * 0.56) * center_clear;
	return max(hero_field, ambient_field) - (1.0 - cloud_coverage) * 0.22;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float y = dir.y;

	// Deep cerulean zenith -> crisp azure sky -> luminous aqua -> warm peach-cream horizon mist
	float t_aqua = smoothstep(0.0, 0.08, max(y, 0.0));
	float t_mid = smoothstep(0.06, 0.22, max(y, 0.0));
	float t_zenith = smoothstep(0.18, 0.48, max(y, 0.0));

	vec3 horizon_mix = mix(sky_peach_mist, sky_aqua_horizon, smoothstep(0.0, 0.06, max(y, 0.0)));
	vec3 sky_col = mix(horizon_mix, sky_mid_color, t_mid);
	sky_col = mix(sky_col, sky_zenith_color, t_zenith);
	sky_col = mix(sky_col, sky_aqua_horizon, (1.0 - t_aqua) * 0.32);

	vec3 sun_src = normalize(sunbeam_source_dir);
	float sun_align = clamp(dot(dir, sun_src) * 0.5 + 0.5, 0.0, 1.0);
	float horizon_mist = exp(-max(y, 0.0) * 15.0) * smoothstep(-0.08, 0.02, y);
	sky_col = mix(sky_col, sky_peach_mist, horizon_mist * (0.38 + 0.32 * pow(sun_align, 2.0)));

	if (y < 0.0) {
		float g_t = smoothstep(0.0, -0.22, y);
		sky_col = mix(sky_peach_mist * 0.70, ground_color, g_t);
	}

	if (!AT_CUBEMAP_PASS && y > -0.02) {
		vec2 fwd2 = normalize(cam_forward_xz.xz);
		vec2 right2 = vec2(-fwd2.y, fwd2.x);
		float side_offset = dot(dir.xz, right2);
		float fwd_align = dot(dir.xz, fwd2);

		if (cloud_coverage > 0.01) {
			vec3 drift = vec3(-TIME * cloud_drift_speed, 0.0, TIME * cloud_drift_speed * 0.15);
			vec3 cloud_p = vec3(dir.x * 2.2, y * 5.8, dir.z * 2.2) + drift;
			float raw_shape = sample_hero_cumulus(dir, cloud_p, y, side_offset, fwd_align);
			float edge_wisp = (fbm3(cloud_p * 3.4 + vec3(2.3, 1.1, 4.7)) - 0.5) * 0.14;
			float shape = raw_shape + edge_wisp;
			float cloud_alpha = smoothstep(0.16, 0.28, shape) * smoothstep(0.015, 0.06, y);

			if (cloud_alpha > 0.002) {
				vec3 sun_off = normalize(vec3(sun_src.x, 0.72, sun_src.z)) * 0.16;
				float shape_sun = sample_hero_cumulus(dir + sun_off * 0.08, cloud_p + sun_off, y + 0.018, side_offset + dot(sun_off.xz, right2) * 0.06, fwd_align);
				float puff_detail = billow3(cloud_p * 2.85 + vec3(1.1, 0.7, -0.4));
				float grad_lit = clamp((shape - shape_sun) * 4.8 + 0.34, 0.0, 1.0);
				float alt_lit = smoothstep(0.05, 0.28, y);
				float sun_side = clamp(dot(dir, sun_src) * 0.5 + 0.5, 0.0, 1.0);
				float lit_factor = clamp(grad_lit * 0.42 + alt_lit * 0.28 + puff_detail * 0.20 + sun_side * 0.10, 0.0, 1.0);

				vec3 c_col = mix(cloud_shadow_color * 0.92, cloud_mid_color, smoothstep(0.18, 0.54, lit_factor));
				c_col = mix(c_col, cloud_lit_color, smoothstep(0.56, 0.86, lit_factor));
				float base_mist = (1.0 - smoothstep(0.03, 0.11, y)) * 0.34;
				c_col = mix(c_col, sky_peach_mist * 0.95, base_mist);
				sky_col = mix(sky_col, c_col, cloud_alpha * 0.94);
			}
		}

		// Subtle warm golden twilight glow rays
		float beam_cone = pow(max(dot(dir, sun_src), 0.0), 3.2);
		float beam_vert = smoothstep(-0.01, 0.04, y) * (1.0 - smoothstep(0.18, 0.38, y));
		sky_col += sky_peach_mist * beam_cone * beam_vert * sunbeam_strength;
	}

	COLOR = sky_col;
}
