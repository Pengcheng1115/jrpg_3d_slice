shader_type canvas_item;

// Round 5 Warm Parchment & Brass Limit Gauge Shimmer Shader
// Uses vertex local position normalized by bar_size so NinePatchRect slices never cause UV seams.

uniform vec2 bar_size = vec2(260.0, 24.0);
uniform float fill_ratio : hint_range(0.0, 1.0) = 0.0;
uniform bool is_full = false;
uniform float shimmer_speed : hint_range(0.1, 3.0) = 0.68;
uniform float shimmer_width : hint_range(0.04, 0.45) = 0.16;
uniform float shimmer_intensity : hint_range(0.0, 1.5) = 0.62;
uniform float pulse_speed : hint_range(0.5, 8.0) = 3.8;
uniform vec4 shimmer_color : source_color = vec4(1.0, 0.968, 0.80, 1.0);
uniform vec4 full_glow_color : source_color = vec4(1.0, 0.86, 0.34, 1.0);

varying vec2 v_local_pos;

void vertex() {
	v_local_pos = VERTEX;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV) * COLOR;
	if (tex.a <= 0.002) {
		COLOR = tex;
	} else {
		vec2 p = clamp(v_local_pos / max(bar_size, vec2(1.0)), vec2(0.0), vec2(1.0));
		float diag = p.x * 0.82 - p.y * 0.22;

		// Primary diagonal highlight sweep across 0-99% charging and 100% full
		float spd = is_full ? (shimmer_speed * 1.35) : shimmer_speed;
		float cyc = fract(TIME * spd);
		float center1 = mix(-0.32, 1.28, cyc);
		float band1 = smoothstep(shimmer_width, 0.0, abs(diag - center1));
		band1 *= band1;

		vec3 rgb = tex.rgb;
		// Subtle warm golden energy gradient toward leading edge while charging
		float edge_glow = 0.0;
		if (!is_full && fill_ratio > 0.015) {
			edge_glow = smoothstep(0.055, 0.0, abs(p.x - fill_ratio)) * 0.36;
		}

		if (is_full) {
			float pulse = 0.5 + 0.5 * sin(TIME * pulse_speed);
			float cyc2 = fract(TIME * spd + 0.5);
			float center2 = mix(-0.32, 1.28, cyc2);
			float band2 = smoothstep(shimmer_width * 0.85, 0.0, abs(diag - center2));
			band2 *= band2;

			float sheen = max(band1, band2 * 0.80) * (shimmer_intensity * 1.15);
			rgb = mix(rgb, full_glow_color.rgb, 0.18 + 0.22 * pulse);
			rgb += full_glow_color.rgb * (0.14 + 0.22 * pulse);
			rgb += shimmer_color.rgb * sheen;
		} else {
			float sheen = band1 * shimmer_intensity;
			rgb += shimmer_color.rgb * (sheen + edge_glow);
		}

		COLOR = vec4(clamp(rgb, vec3(0.0), vec3(1.0)), tex.a);
	}
}
