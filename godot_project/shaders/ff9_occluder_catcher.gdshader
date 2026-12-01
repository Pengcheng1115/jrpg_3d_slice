shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, ambient_light_disabled, fog_disabled;

// FF9 Pre-Rendered Background Projection + Depth Occluder + Dynamic Shadow & Contact Shadow Shader
// Stage A: supports crisp neutral gray whitebox preview (`use_whitebox_preview = true`)
// Stage B: projects 1920x1080 painted background via SCREEN_UV, keeps 1:1 sRGB color fidelity under ACES,
//          writes hardware depth for character occlusion, catches primary SunLight character shadows
//          as warm lavender (#6E607A) without fill-light washout, and draws soft foot contact shadows.

uniform sampler2D bg_tex : source_color, filter_linear, repeat_disable;
uniform bool use_whitebox_preview = true;
uniform vec4 whitebox_color : source_color = vec4(0.76, 0.75, 0.73, 1.0);
uniform float whitebox_grid_scale : hint_range(0.0, 4.0) = 0.0;

uniform vec4 shadow_tint : source_color = vec4(0.4314, 0.3765, 0.4784, 1.0); // #6E607A warm purple shadow
uniform float shadow_strength : hint_range(0.0, 1.0) = 0.56;
uniform float contact_shadow_strength : hint_range(0.0, 1.0) = 0.58;

uniform bool compensate_aces_tonemap = true;
uniform float bg_saturation : hint_range(0.5, 1.5) = 1.0;
uniform float bg_exposure : hint_range(0.5, 1.6) = 1.0;
uniform float tonemap_white_val : hint_range(0.8, 2.5) = 1.25;

uniform int foot_count = 0;
uniform vec4 foot_positions[8]; // xyz = world position, w = shadow radius

varying vec3 v_world_pos;
varying vec3 v_world_normal;

vec3 invert_godot_aces(vec3 target_linear) {
	// Exact analytic inverse of Godot 4.7 ACESFitted (pre-exposure 1.8, Hill RRT+ODT, tonemap_white_val)
	const float kA = 0.0245786;
	const float kB = 0.000090537;
	const float kC = 0.983729;
	const float kD = 0.4329510;
	const float kE = 0.238081;
	float vw = tonemap_white_val * 1.8;
	float ws = (vw * (vw + kA) - kB) / (vw * (kC * vw + kD) + kE);
	mat3 m2_inv = mat3(
		vec3(0.643038, 0.059269, 0.005962),
		vec3(0.311187, 0.931436, 0.063929),
		vec3(0.045775, 0.009295, 0.930118)
	);
	mat3 m1_inv = mat3(
		vec3(1.764741, -0.147028, -0.036337),
		vec3(-0.675778, 1.160252, -0.162436),
		vec3(-0.088963, -0.013224, 1.198773)
	);
	vec3 t = clamp(target_linear, vec3(0.0), vec3(0.996));
	vec3 u = m2_inv * (t * ws);
	u = clamp(u, vec3(-0.0002), vec3(1.0 / kC - 0.001));
	vec3 qa = vec3(1.0) - kC * u;
	vec3 qb = vec3(kA) - kD * u;
	vec3 qc = -(vec3(kB) + kE * u);
	vec3 disc = max(qb * qb - 4.0 * qa * qc, vec3(0.0));
	vec3 v = (-qb + sqrt(disc)) / (2.0 * qa);
	return max((m1_inv * v) / 1.8, vec3(0.0));
}

vec3 lavender_shadow_mul(float mask) {
	// Normalize #6E607A linear hue so shadow brightness sits naturally around ~0.46 linear (~0.71 sRGB) instead of black
	float tint_luma = max(dot(shadow_tint.rgb, vec3(0.2126, 0.7152, 0.0722)), 0.001);
	vec3 norm_tint = shadow_tint.rgb / tint_luma;
	vec3 target_mul = clamp(norm_tint * 0.44, vec3(0.24), vec3(0.68));
	return mix(vec3(1.0), target_mul, clamp(mask, 0.0, 1.0));
}

float compute_contact_shadow(vec3 wpos, vec3 wnorm) {
	if (wnorm.y < 0.55 || foot_count <= 0) {
		return 0.0;
	}
	float max_c = 0.0;
	int n = min(foot_count, 8);
	for (int i = 0; i < n; i++) {
		vec4 f = foot_positions[i];
		if (f.w <= 0.01) {
			continue;
		}
		float dy = abs(wpos.y - f.y);
		if (dy > 0.28) {
			continue;
		}
		float h_fade = 1.0 - smoothstep(0.06, 0.28, dy);
		vec2 d_xz = (wpos.xz - f.xz) * vec2(1.0, 1.18);
		float r_norm = length(d_xz) / f.w;
		float oval = (1.0 - smoothstep(0.22, 1.0, r_norm)) * h_fade;
		max_c = max(max_c, oval);
	}
	return clamp(max_c * contact_shadow_strength, 0.0, 0.90);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	if (use_whitebox_preview) {
		vec3 base_col = whitebox_color.rgb;
		if (whitebox_grid_scale > 0.01 && v_world_normal.y > 0.7) {
			vec2 g = abs(fract(v_world_pos.xz * whitebox_grid_scale - 0.5) - 0.5) / fwidth(v_world_pos.xz * whitebox_grid_scale);
			float line = 1.0 - min(min(g.x, g.y), 1.0);
			base_col = mix(base_col, base_col * 0.78, line * 0.45);
		}
		float contact = compute_contact_shadow(v_world_pos, normalize(v_world_normal));
		ALBEDO = base_col * lavender_shadow_mul(contact);
	} else {
		// Godot multiplies DIFFUSE_LIGHT by ALBEDO at the end of lighting; keep ALBEDO = 1.0 so DIFFUSE_LIGHT outputs exact pre-inverted color!
		ALBEDO = vec3(1.0);
	}
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.0;
}

void light() {
	if (use_whitebox_preview) {
		if (LIGHT_IS_DIRECTIONAL) {
			float ndotl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
			float lit = mix(0.46, 1.05, smoothstep(0.0, 0.25, ndotl) * ATTENUATION);
			DIFFUSE_LIGHT += vec3(lit) * (LIGHT_COLOR / PI) * 1.15;
		} else {
			float ndotl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
			DIFFUSE_LIGHT += vec3(ndotl) * ATTENUATION * (LIGHT_COLOR / PI) * 0.35;
		}
	} else {
		// Respond ONLY to primary shadow-casting SunLight (ignore secondary fill lights!)
		if (LIGHT_IS_DIRECTIONAL && dot(LIGHT_COLOR, vec3(0.3333)) > 1.2) {
			vec3 bg_lin = texture(bg_tex, SCREEN_UV).rgb * bg_exposure;
			float luma = dot(bg_lin, vec3(0.2126, 0.7152, 0.0722));
			bg_lin = clamp(mix(vec3(luma), bg_lin, bg_saturation), vec3(0.0), vec3(1.0));

			float contact = compute_contact_shadow(v_world_pos, normalize(v_world_normal));
			float facing = smoothstep(-0.08, 0.18, dot(NORMAL, LIGHT));
			float dir_shadow = (1.0 - ATTENUATION) * facing * shadow_strength;
			float total_shadow = clamp(max(contact, dir_shadow), 0.0, 1.0);

			vec3 target_lin = bg_lin * lavender_shadow_mul(total_shadow);
			DIFFUSE_LIGHT = compensate_aces_tonemap ? invert_godot_aces(target_lin) : target_lin;
		}
	}
}
