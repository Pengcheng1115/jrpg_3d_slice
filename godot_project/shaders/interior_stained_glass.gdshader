shader_type spatial;
render_mode blend_mix, cull_disabled, specular_schlick_ggx;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec3 base = COLOR.rgb;
	float is_stained = step(0.62, COLOR.a);

	if (is_stained > 0.5) {
		// Stained glass lancet pattern with dark lead mullions
		vec2 grid = vec2(4.0, 7.0);
		vec2 cell = floor(UV * grid);
		vec2 f = fract(UV * grid);
		float border = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
		float lead = 1.0 - smoothstep(0.055, 0.095, border);

		// Jewel palette indexed by cell hash (amber, sapphire, deep teal, ruby)
		float id = hash21(cell);
		vec3 jewel = vec3(0.86, 0.62, 0.22); // warm gold
		if (id < 0.26) {
			jewel = vec3(0.18, 0.44, 0.74); // sapphire
		} else if (id < 0.52) {
			jewel = vec3(0.16, 0.52, 0.46); // deep teal
		} else if (id < 0.74) {
			jewel = vec3(0.66, 0.21, 0.25); // ruby
		}
		// Warm rose medallion focus in upper window arch
		float d_rose = length((UV - vec2(0.5, 0.74)) * vec2(1.0, 1.4));
		if (d_rose < 0.24) {
			jewel = mix(vec3(0.95, 0.76, 0.34), vec3(0.26, 0.60, 0.86), step(0.13, d_rose));
			float ring_lead = smoothstep(0.115, 0.13, d_rose) * (1.0 - smoothstep(0.145, 0.16, d_rose));
			lead = max(lead, ring_lead);
		}
		vec3 lead_col = vec3(0.11, 0.10, 0.12);
		vec3 col = mix(jewel * 0.92, lead_col, lead);
		ALBEDO = col;
		EMISSION = mix(jewel * 0.88, vec3(0.0), lead);
		ROUGHNESS = 0.22;
		ALPHA = mix(0.88, 0.96, lead);
	} else {
		// Mullioned translucent interior window (cool daylight sky + subtle warmth)
		vec2 f = fract(UV * vec2(2.0, 3.0));
		float border = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
		float mullion = 1.0 - smoothstep(0.045, 0.08, border);
		vec3 frame_col = vec3(0.18, 0.14, 0.11);
		vec3 pane_col = mix(vec3(0.48, 0.66, 0.84), base, 0.35);
		ALBEDO = mix(pane_col, frame_col, mullion);
		EMISSION = mix(pane_col * 0.52, vec3(0.0), mullion);
		ROUGHNESS = 0.28;
		ALPHA = mix(0.62, 0.92, mullion);
	}
}
