shader_type canvas_item;

// Plan A PaperPuppet2D Sprite Shader
// Supports:
//  - Crisp unblurred original texture when u_outline_width == 0 and u_dissolve == 0
//  - Target selection warm gold outer outline (u_outline_width > 0)
//  - Hit white flash / Guard gold flash (u_flash_amount, u_flash_color)
//  - Death dissolve with luminous turquoise-gold edge (u_dissolve, u_dissolve_edge_color)

uniform vec4 u_outline_color : source_color = vec4(1.0, 0.85, 0.44, 1.0);
uniform float u_outline_width : hint_range(0.0, 8.0) = 0.0;
uniform vec4 u_flash_color : source_color = vec4(1.0, 0.98, 0.90, 1.0);
uniform float u_flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform float u_dissolve : hint_range(0.0, 1.0) = 0.0;
uniform vec4 u_dissolve_edge_color : source_color = vec4(0.36, 0.92, 0.72, 1.0);

varying vec4 v_vertex_color;

void vertex() {
	v_vertex_color = COLOR;
}

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 3; i++) {
		v += amp * value_noise(p);
		p *= 2.07;
		amp *= 0.5;
	}
	return v;
}

float sample_alpha_safe(sampler2D tex, vec2 suv) {
	if (suv.x < 0.0 || suv.x > 1.0 || suv.y < 0.0 || suv.y > 1.0) {
		return 0.0;
	}
	return texture(tex, suv).a;
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	vec3 out_rgb = base.rgb;
	float out_a = base.a;

	// Hit flash / guard flash
	if (u_flash_amount > 0.001) {
		out_rgb = mix(out_rgb, u_flash_color.rgb, clamp(u_flash_amount, 0.0, 1.0));
	}

	// Target selection outer outline (disabled while dissolving)
	if (u_outline_width > 0.001 && u_dissolve < 0.15) {
		vec2 px = TEXTURE_PIXEL_SIZE * u_outline_width;
		float max_a = base.a;
		for (int i = 0; i < 12; i++) {
			float ang = float(i) * 0.5235987756;
			vec2 dir = vec2(cos(ang), sin(ang));
			max_a = max(max_a, sample_alpha_safe(TEXTURE, UV + dir * px));
		}
		if (u_outline_width > 2.2) {
			vec2 px_mid = px * 0.55;
			for (int j = 0; j < 4; j++) {
				float ang2 = float(j) * 1.5707963268;
				vec2 dir2 = vec2(cos(ang2), sin(ang2));
				max_a = max(max_a, sample_alpha_safe(TEXTURE, UV + dir2 * px_mid));
			}
		}
		float outline_fade = 1.0 - smoothstep(0.0, 0.15, u_dissolve);
		float edge_a = smoothstep(0.10, 0.62, max_a) * u_outline_color.a * outline_fade;
		float body_blend = smoothstep(0.10, 0.72, base.a);
		out_rgb = mix(u_outline_color.rgb, out_rgb, body_blend);
		out_a = max(out_a, edge_a);
	}

	// Death dissolve with turquoise-gold glowing edge
	if (u_dissolve > 0.001) {
		float n_main = fbm(UV * 13.0 + vec2(0.0, u_dissolve * 1.25));
		float n_grain = hash21(floor(UV * 68.0));
		float noise_val = clamp(n_main * 0.74 + n_grain * 0.12 + (1.0 - UV.y) * 0.14, 0.0, 1.0);

		float cutoff = mix(-0.14, 1.14, clamp(u_dissolve, 0.0, 1.0));
		float keep_mask = smoothstep(cutoff - 0.028, cutoff + 0.036, noise_val);
		float edge_band = smoothstep(cutoff - 0.020, cutoff + 0.030, noise_val) * (1.0 - smoothstep(cutoff + 0.036, cutoff + 0.145, noise_val));

		vec3 gold_core = vec3(1.0, 0.91, 0.52);
		vec3 edge_glow = mix(u_dissolve_edge_color.rgb, gold_core, edge_band * 0.42) * 1.32;
		out_rgb = mix(out_rgb, edge_glow, clamp(edge_band * 0.96, 0.0, 1.0));
		out_a *= keep_mask;
	}

	COLOR = vec4(clamp(out_rgb * v_vertex_color.rgb, vec3(0.0), vec3(1.5)), clamp(out_a * v_vertex_color.a, 0.0, 1.0));
}
