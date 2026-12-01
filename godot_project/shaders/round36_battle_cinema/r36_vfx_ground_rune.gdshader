shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

// Round 36 Ultra-Clean Minimalist Ground Projection Shader
// - mode 0: ONLY 4 minimalist corner brackets + small front chevron (NO 360 full base ring!)
// - mode 1: delicate positional side/back whisper / aggro holder dashed hairline
// - mode 2: crisp etched crimson-amber Boss telegraph rune (>= 85% stone texture visible underneath!)
// - mode 3: high-contrast charred charcoal soot + glowing ember crack fissures
// - mode 4: delicate arcane wind-cancel / sanctuary floor sigil

uniform int mode = 0;
uniform float fill_progress : hint_range(0.0, 1.0) = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 0.65;
uniform vec4 core_color : source_color = vec4(1.0, 0.85, 0.45, 1.0);
uniform vec4 edge_color : source_color = vec4(0.95, 0.25, 0.16, 1.0);
uniform int sector_id = 0; // 0=front, 1=flank, 2=rear
uniform bool use_decal_tex = false;
uniform sampler2D decal_tex : source_color, filter_linear, repeat_disable;

float _hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 41.7);
	return fract(p.x * p.y);
}

float _vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(_hash21(i), _hash21(i + vec2(1.0, 0.0)), u.x),
		mix(_hash21(i + vec2(0.0, 1.0)), _hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float _hairline(float d, float target_r, float half_w, float aa) {
	return 1.0 - smoothstep(max(half_w - aa, 0.0), half_w + aa, abs(d - target_r));
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float aa = max(fwidth(r), 0.004);
	float angle = atan(p.x, p.y);

	vec3 out_col = edge_color.rgb;
	float out_alpha = 0.0;

	if (mode == 0) {
		// Minimalist Target Lock: ONLY 4 crisp vivid gold-amber corner brackets + small front directional chevron (zero 360 ring!)
		float ang_45 = abs(sin(angle * 2.0));
		float bracket_mask = smoothstep(0.62, 0.80, ang_45);
		float brackets = _hairline(r, 0.90, 0.016, aa) * bracket_mask * 1.18;
		float corner_caps = _hairline(r, 0.865, 0.014, aa) * smoothstep(0.84, 0.95, ang_45) * 0.92;

		// Crisp small front chevron tick at +Z (cos(angle) > 0.92)
		float front_tip_r = 0.935 + 0.062 * smoothstep(0.92, 1.0, cos(angle));
		float front_chevron = _hairline(r, front_tip_r, 0.016, aa) * smoothstep(0.91, 0.97, cos(angle));

		// Subtle sector whisper ONLY along active quadrant corner bracket edge (no full ring!)
		float flank_arc = smoothstep(0.72, 0.88, abs(sin(angle))) * bracket_mask;
		float rear_arc = smoothstep(0.68, 0.86, -cos(angle)) * bracket_mask;
		float sector_glow = 0.0;
		vec3 sector_tint = edge_color.rgb;
		if (sector_id == 2) {
			sector_glow = _hairline(r, 0.845, 0.015, aa) * rear_arc * 0.96;
			sector_tint = vec3(0.24, 0.98, 0.80);
		} else if (sector_id == 1) {
			sector_glow = _hairline(r, 0.845, 0.015, aa) * flank_arc * 0.92;
			sector_tint = vec3(1.0, 0.86, 0.30);
		}

		float sum_a = clamp(brackets + corner_caps + front_chevron + sector_glow, 0.0, 1.0);
		out_col = mix(edge_color.rgb, core_color.rgb, clamp(brackets * 0.68 + front_chevron * 0.92, 0.0, 1.0)) * 1.28;
		out_col = mix(out_col, sector_tint * 1.22, clamp(sector_glow, 0.0, 1.0));
		out_alpha = sum_a * opacity * (1.0 - smoothstep(0.97, 1.0, r));
	} else if (mode == 1) {
		// Broken 4-arc Aggro / Positional Whisper (ZERO closed 360 thin circle!)
		float pulse = 0.86 + 0.14 * sin(TIME * 4.2);
		float arc_seg = smoothstep(0.45, 0.75, cos(angle * 4.0 - TIME * 0.8));
		float r_outer = _hairline(r, 0.86, 0.012, aa) * arc_seg;
		float ticks = _hairline(r, 0.79, 0.008, aa) * smoothstep(0.72, 0.92, cos(angle * 8.0 + TIME * 1.2)) * 0.75;
		float ring_a = clamp(r_outer + ticks, 0.0, 1.0);
		out_col = mix(edge_color.rgb, core_color.rgb, clamp(ticks * 0.75 + r_outer * 0.40, 0.0, 1.0));
		out_alpha = ring_a * pulse * opacity * (1.0 - smoothstep(0.95, 1.0, r));
	} else if (mode == 2) {
		// Ultra-Crisp Etched Boss Telegraph Rune (>= 88% stone texture visible underneath!)
		float fp = clamp(fill_progress, 0.04, 0.96);
		float wave_r = mix(0.12, 0.94, fp);
		float seg8 = smoothstep(0.10, 0.45, cos(angle * 8.0));
		float outer_rim = _hairline(r, 0.94, 0.008, aa);
		float broken_inner = _hairline(r, 0.88, 0.006, aa) * seg8 * 0.90;
		float ticks = _hairline(r, 0.83, 0.010, aa) * smoothstep(0.65, 0.88, cos(angle * 32.0 + TIME * 0.6)) * 0.78;
		float compass = _hairline(r, 0.91, 0.022, aa) * smoothstep(0.92, 0.98, abs(cos(angle * 4.0)));

		// Ultra-faint radial whisper fill capped at 0.055 (zero red donut pancake!)
		float in_wave = 1.0 - smoothstep(wave_r - aa * 2.0, wave_r + aa * 2.0, r);
		float radial_mist = mix(0.01, 0.058, pow(clamp(r / max(wave_r, 0.05), 0.0, 1.0), 2.2)) * in_wave;
		float wave_crest = _hairline(r, wave_r, 0.011, aa) * 1.15;

		float sweet = smoothstep(0.76, 0.90, fp);
		float pulse = mix(1.0, 0.74 + 0.26 * sin(TIME * 26.0), sweet);
		float rune_lines = clamp(outer_rim + broken_inner + ticks + compass * 0.90 + wave_crest, 0.0, 1.0);

		out_col = mix(edge_color.rgb, core_color.rgb, clamp(wave_crest * 0.85 + compass * 0.65 + sweet * 0.40, 0.0, 1.0));
		out_alpha = clamp(radial_mist + rune_lines * 0.92, 0.0, 0.92) * pulse * opacity * (1.0 - smoothstep(0.97, 1.0, r));
	} else if (mode == 3) {
		// Deep Charred Charcoal Soot (#0B0705) + Bright Glowing Radial Ember Cracks
		float radial_falloff = 1.0 - smoothstep(0.50, 0.97, r);
		float n1 = _vnoise(p * 7.5);
		float n2 = _vnoise(vec2(angle * 6.5, r * 12.0));
		float cracks = smoothstep(0.64, 0.86, n2 * 0.74 + n1 * 0.42) * (1.0 - smoothstep(0.18, 0.90, r));
		float soot = clamp((1.0 - smoothstep(0.12, 0.88, r + (n1 - 0.5) * 0.24)) * 0.95, 0.0, 0.96);

		vec3 charcoal = vec3(0.018, 0.011, 0.008) * mix(0.75, 1.15, n1);
		float ember_heat = (1.0 - smoothstep(0.0, 0.58, fill_progress)) * cracks;
		vec3 final_scorch = mix(charcoal, core_color.rgb * 2.55, clamp(ember_heat, 0.0, 1.0));
		float proc_a = clamp(soot + cracks * 0.70, 0.0, 0.96) * radial_falloff;

		if (use_decal_tex) {
			vec4 dtex = texture(decal_tex, UV);
			vec3 tex_charcoal = mix(dtex.rgb * vec3(0.06, 0.04, 0.03), charcoal, 0.55);
			final_scorch = mix(tex_charcoal, core_color.rgb * 2.55, clamp(ember_heat * 0.95, 0.0, 1.0));
			proc_a = clamp(max(dtex.a * 1.25, soot * 0.92) * radial_falloff + ember_heat * 0.55, 0.0, 0.96);
		}
		float age_fade = 1.0 - smoothstep(0.70, 1.0, fill_progress);
		out_col = final_scorch;
		out_alpha = proc_a * age_fade * opacity;
	} else {
		// Mode 4: Crisp Radiant Arcane / Prayer Floor Sigil (thin luminous hairlines + star polygon)
		float r1 = _hairline(r, 0.92, 0.013, aa);
		float r2 = _hairline(r, 0.78, 0.009, aa);
		float r3 = _hairline(r, 0.58, 0.008, aa);
		float rune_dashes = smoothstep(0.10, 0.58, cos(angle * 16.0 - TIME * 3.0));
		float inner_star = _hairline(r, 0.68 + 0.08 * cos(angle * 6.0 + TIME * 2.0), 0.011, aa);
		float soft_rim = exp(-pow((r - 0.84) / 0.075, 2.0)) * 0.22;

		float arc_sum = clamp(r1 + r2 * rune_dashes + r3 * 0.78 + inner_star * 0.95 + soft_rim, 0.0, 1.0);
		out_col = mix(edge_color.rgb, core_color.rgb, clamp(r1 * 0.68 + inner_star * 0.85, 0.0, 1.0)) * 1.24;
		out_alpha = arc_sum * opacity * (1.0 - smoothstep(0.96, 1.0, r));
	}

	ALBEDO = out_col;
	ALPHA = clamp(out_alpha, 0.0, 0.95);
}
