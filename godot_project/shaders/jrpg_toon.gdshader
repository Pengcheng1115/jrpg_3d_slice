shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, ambient_light_disabled;

// Unified Round 3 Stylized JRPG Toon Shader
// Supports 2-band (buildings/props) & crisp 3-band (characters/monsters) cel shading,
// upgraded Fresnel Rim Light, and Row 3 4-tile facial expression UV atlas hook.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float roughness_val : hint_range(0.85, 1.0) = 0.90;
uniform float specular_val : hint_range(0.0, 0.3) = 0.10;

uniform float sat_adjust : hint_range(0.5, 1.5) = 1.02;
uniform float val_adjust : hint_range(0.5, 1.5) = 1.00;
uniform vec3 tone_tint : source_color = vec3(1.0, 0.99, 0.97);
uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.0;

uniform bool use_three_band = false;
uniform float shadow_min_brightness : hint_range(0.4, 0.85) = 0.58;
uniform vec4 shadow_tint : source_color = vec4(0.4314, 0.3843, 0.4706, 1.0); // #6E6278
uniform float shadow_tint_mix : hint_range(0.0, 0.5) = 0.22;

uniform float rim_power : hint_range(1.0, 8.0) = 3.3;
uniform float rim_intensity : hint_range(0.0, 0.6) = 0.20;
uniform vec4 rim_color : source_color = vec4(1.0, 0.9529, 0.8627, 1.0); // #FFF3DC

uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy : hint_range(0.0, 4.0) = 0.0;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec2 uv_scale = vec2(1.0, 1.0);

uniform bool enable_face_atlas = false;
uniform int face_expr_index : hint_range(0, 3) = 0;

uniform float dissolve_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 dissolve_edge_color : source_color = vec4(1.0, 0.62, 0.18, 1.0);
uniform float dissolve_scale : hint_range(0.5, 24.0) = 5.5;

varying vec3 v_dissolve_pos;

float hash31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float value_noise_3d(vec3 p) {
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

void vertex() {
	v_dissolve_pos = VERTEX;
}

vec3 adjust_sat_val(vec3 c, float sat, float val) {
	float luma = dot(c, vec3(0.2126, 0.7152, 0.0722));
	vec3 saturated = mix(vec3(luma), c, sat);
	return clamp(saturated * val, vec3(0.0), vec3(1.0));
}

void fragment() {
	vec2 base_uv = UV * uv_scale;
	vec2 sample_uv = base_uv;
	if (enable_face_atlas && sample_uv.y > 0.752 && sample_uv.x >= 0.0 && sample_uv.x < 0.25) {
		sample_uv.x += float(clamp(face_expr_index, 0, 3)) * 0.25;
	}
	vec4 tex = textureGrad(albedo_tex, sample_uv, dFdx(base_uv), dFdy(base_uv));
	if (alpha_scissor > 0.01 && tex.a < alpha_scissor) {
		discard;
	}
	vec3 base = tex.rgb * albedo_color.rgb * tone_tint;
	base = adjust_sat_val(base, sat_adjust, val_adjust);
	vec3 final_albedo = mix(base, vec3(1.0, 0.88, 0.72), hit_flash * 0.65);
	vec3 dissolve_glow = vec3(0.0);

	if (dissolve_amount > 0.001) {
		float n1 = value_noise_3d(v_dissolve_pos * dissolve_scale);
		float n2 = value_noise_3d(v_dissolve_pos * (dissolve_scale * 2.13) + vec3(7.3, 1.9, 4.1));
		float n = n1 * 0.68 + n2 * 0.32;
		float pattern = clamp(n * 0.84 + clamp((1.6 - v_dissolve_pos.y) * 0.08, 0.0, 0.16), 0.0, 1.0);
		float thresh = mix(-0.08, 1.08, dissolve_amount);
		if (pattern < thresh) {
			discard;
		}
		float edge_band = 1.0 - smoothstep(thresh, thresh + 0.085, pattern);
		final_albedo = mix(final_albedo, dissolve_edge_color.rgb, edge_band * 0.75);
		dissolve_glow = dissolve_edge_color.rgb * (edge_band * 3.0);
	}

	ALBEDO = final_albedo;
	ROUGHNESS = max(roughness_val, 0.86);
	METALLIC = 0.0;
	SPECULAR = specular_val;
	EMISSION = emission_color.rgb * emission_energy + vec3(1.0, 0.75, 0.55) * (hit_flash * 0.45) + dissolve_glow;
}

void light() {
	float ndotl = dot(NORMAL, LIGHT);
	vec3 light_col = (LIGHT_COLOR / PI) * 1.26;
	vec3 dark_shade = mix(vec3(1.0), shadow_tint.rgb * 2.45, shadow_tint_mix) * shadow_min_brightness;

	if (LIGHT_IS_DIRECTIONAL) {
		if (use_three_band) {
			// Crisp 3-band JRPG character cel shading: lit > 0.38, warm midtone halftone ~0.80, cool #6E6278 shadow ~0.58
			float mid_step = smoothstep(0.00, 0.08, ndotl) * ATTENUATION;
			float lit_step = smoothstep(0.35, 0.41, ndotl) * ATTENUATION;
			vec3 mid_shade = light_col * vec3(0.79, 0.74, 0.70);
			vec3 shade = mix(dark_shade, mid_shade, mid_step);
			shade = mix(shade, light_col, lit_step);
			DIFFUSE_LIGHT += ALBEDO * shade;

			// Upgraded crisp lit-edge Fresnel Rim Light
			float fresnel_raw = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
			float rim_band = smoothstep(0.24, 0.52, fresnel_raw);
			float lit_mask = smoothstep(-0.04, 0.22, ndotl) * ATTENUATION;
			SPECULAR_LIGHT += rim_color.rgb * rim_band * rim_intensity * lit_mask * light_col;
		} else {
			float toon_lit = smoothstep(0.02, 0.14, ndotl) * ATTENUATION;
			vec3 shade = mix(dark_shade, light_col, toon_lit);
			DIFFUSE_LIGHT += ALBEDO * shade;

			float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
			float lit_mask = smoothstep(0.05, 0.25, ndotl) * ATTENUATION;
			SPECULAR_LIGHT += rim_color.rgb * fresnel * rim_intensity * lit_mask * light_col;
		}
	} else {
		float atten_band = smoothstep(0.0, 0.25, ndotl) * ATTENUATION;
		DIFFUSE_LIGHT += ALBEDO * atten_band * light_col * 0.55;
	}
}
