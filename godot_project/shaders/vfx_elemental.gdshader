shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, fog_disabled;

// Multi-mode Procedural Elemental Hit VFX Shader
// u_mode:
//   0 = Wind Vortex Funnel / Wind Blades (TAU-periodic spiral mint-emerald & gold ribbons)
//   1 = Fire Flame Pillar / Scorch Ring (TAU-periodic rising turbulent crimson-amber flames)
//   2 = Ice Crystal Prism (translucent faceted glacial cyan + Fresnel frost rim)
//   3 = Lightning Bolt / Electric Arc (high-voltage jagged golden-violet plasma)
//   4 = Light Sunburst / Radiant Column (soft center-translucent golden god-ray beam preserving character clarity)

uniform int u_mode : hint_range(0, 4) = 0;
uniform float u_progress : hint_range(0.0, 1.0) = 0.35;
uniform vec4 u_color_a : source_color = vec4(0.28, 0.84, 0.64, 1.0);
uniform vec4 u_color_b : source_color = vec4(0.98, 0.88, 0.45, 1.0);
uniform float u_intensity : hint_range(0.5, 5.0) = 2.2;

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
	float fade_in = smoothstep(0.0, 0.12, u_progress);
	float fade_out = 1.0 - smoothstep(0.62, 1.0, u_progress);
	float env = fade_in * fade_out;

	vec3 col = u_color_a.rgb;
	float alpha = 0.0;
	float eff_intensity = u_intensity;

	if (u_mode == 0) {
		// WIND: strictly TAU-periodic spiraling diagonal ribbons (zero vertical UV=0/1 seam)
		float ang1 = (UV.x * 2.0 + UV.y * 1.45 - u_progress * 2.6) * 6.2831853;
		float ang2 = (UV.x * 3.0 + UV.y * 2.10 - u_progress * 3.9) * 6.2831853;
		float n1 = noise2(vec2(cos(ang1) * 2.2 + 3.1, sin(ang1) * 2.2 + UV.y * 5.2 - u_progress * 4.5));
		float n2 = noise2(vec2(cos(ang2) * 2.8 - 1.7, sin(ang2) * 2.8 + UV.y * 8.5 - u_progress * 6.8));
		float ribbon = smoothstep(0.30, 0.82, n1 * 0.65 + n2 * 0.35);
		float ends = smoothstep(0.0, 0.16, UV.y) * (1.0 - smoothstep(0.76, 1.0, UV.y));
		alpha = ribbon * ends * env * 0.82;
		col = mix(u_color_a.rgb, u_color_b.rgb, smoothstep(0.50, 0.90, n1));
		eff_intensity = min(u_intensity, 1.45);
	} else if (u_mode == 1) {
		// FIRE: strictly TAU-periodic roaring upward flame tongues eroding as u_progress completes
		float rise = UV.y * 4.2 - u_progress * 6.5;
		float a1 = UV.x * 6.2831853;
		float a2 = UV.x * 12.5663706;
		float f1 = noise2(vec2(cos(a1) * 2.4, sin(a1) * 2.4) + vec2(0.0, rise));
		float f2 = noise2(vec2(cos(a2) * 3.4 + 3.4, sin(a2) * 3.4) + vec2(0.0, rise * 1.65));
		float flame = f1 * 0.62 + f2 * 0.38;
		float height_mask = (1.0 - smoothstep(0.25, 0.98, UV.y)) * smoothstep(0.0, 0.12, UV.y);
		float erode = smoothstep(u_progress * 0.55, u_progress * 0.55 + 0.38, flame + height_mask * 0.52);
		alpha = erode * height_mask * fade_in * 0.92;
		col = mix(u_color_a.rgb, u_color_b.rgb, clamp(flame * 0.85 + (1.0 - UV.y) * 0.30, 0.0, 1.0));
	} else if (u_mode == 2) {
		// ICE: translucent faceted crystal with bright Fresnel frost rim & internal fracture glints
		float fresnel = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.1);
		float facet = noise2(vec2(UV.x * 9.0, UV.y * 9.0));
		float sparkle = smoothstep(0.78, 0.96, noise2(vec2(UV.x * 18.0 + 2.1, UV.y * 18.0 - u_progress * 2.0)));
		float ice_body = 0.52 + 0.34 * fresnel + 0.28 * facet;
		alpha = clamp(ice_body * fade_in * (1.0 - smoothstep(0.70, 1.0, u_progress)), 0.0, 0.92);
		col = mix(u_color_a.rgb, u_color_b.rgb, clamp(fresnel * 0.78 + sparkle * 0.85, 0.0, 1.0));
	} else if (u_mode == 3) {
		// LIGHTNING: high-voltage crackling plasma bolt with fast flicker
		float flicker = 0.72 + 0.28 * sin(u_progress * 52.0 + UV.y * 12.0);
		float crackle = noise2(vec2(UV.x * 10.0 + u_progress * 18.0, UV.y * 14.0 - u_progress * 22.0));
		float core = 1.0 - smoothstep(0.12, 0.50, abs(UV.x - 0.5));
		alpha = clamp((core * 0.88 + crackle * 0.35) * flicker * fade_in * (1.0 - smoothstep(0.55, 1.0, u_progress)), 0.0, 0.98);
		col = mix(u_color_a.rgb, u_color_b.rgb, clamp(core * 0.85 + crackle * 0.25, 0.0, 1.0));
	} else {
		// LIGHT: gentle golden sunbeam column with translucent core (0.14..0.38) & luminous outer rim streaks
		float ang = UV.x * 6.2831853;
		float ray_a = 0.5 + 0.5 * sin(ang * 6.0 + u_progress * 2.5);
		float ray_b = noise2(vec2(cos(ang) * 2.5, sin(ang) * 2.5 + UV.y * 2.8 + u_progress * 3.0));
		float vert_fade = smoothstep(0.0, 0.14, UV.y) * (1.0 - smoothstep(0.68, 1.0, UV.y));
		float rays = smoothstep(0.28, 0.90, ray_a * 0.55 + ray_b * 0.45);
		float rim = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.45);
		float center_soft = mix(0.16, 0.48, rim);
		alpha = clamp((center_soft * 0.55 + rays * mix(0.16, 0.42, rim)) * vert_fade * env, 0.0, 0.50);
		col = mix(u_color_a.rgb, u_color_b.rgb, clamp(rays * 0.52 + rim * 0.35, 0.0, 0.82));
		eff_intensity = min(u_intensity, 1.25);
	}

	if (alpha <= 0.005) {
		discard;
	}

	ALBEDO = col * eff_intensity;
	ALPHA = alpha;
}
