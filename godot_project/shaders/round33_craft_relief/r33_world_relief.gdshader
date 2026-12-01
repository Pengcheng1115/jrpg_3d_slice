shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

// Round 33 Architectural Relief, Height Parallax & De-Striped Stochastic World Shader (60+ FPS Tuned)
// - Strictly opaque (NO ALPHA assignment -> full Early-Z)
// - Reads R33 packing flag in rough_tex.a via L1-cached mip 5:
//     * [0.66..0.88] (A=200): 2-step steep parallax (early-out >= 26m or grazing view_ts.z <= 0.25,
//       smooth 14..26m fade) + cavity_ao (rough.b 0.68..1.04) + 0.80 normal depth (32..64m fade) + sunlit bevel rim
//     * [0.38..0.62] (A=128): Dual-scale ~37-deg rotated stochastic grass albedo blend (early-out >= 32m,
//       smooth 20..32m fade) + sunlit/moss macro meadow variation (0.84..1.14)
//     * [> 0.90]     (A=255): Legacy smooth-pixel shading (normal_strength <= 0.58, fade 28..58m)

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float normal_strength : hint_range(0.0, 1.20) = 0.58;
uniform float specular_strength : hint_range(0.0, 0.14) = 0.12;
uniform float roughness_min : hint_range(0.48, 0.98) = 0.48;
uniform float emissive_strength : hint_range(0.0, 8.0) = 0.0;
uniform vec3 emissive_color : source_color = vec3(1.0, 0.86, 0.56);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.18;
uniform float shadow_warmth : hint_range(0.0, 1.0) = 0.11;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float parallax_depth : hint_range(0.0, 0.08) = 0.028;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float r33_hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float r33_noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(r33_hash21(i), r33_hash21(i + vec2(1.0, 0.0)), f.x),
		mix(r33_hash21(i + vec2(0.0, 1.0)), r33_hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

vec2 pixel_aa_uv_grad(vec2 uv_in, vec2 tex_size, vec2 duv_x, vec2 duv_y) {
	vec2 px = uv_in * tex_size;
	vec2 fw = max((abs(duv_x) + abs(duv_y)) * tex_size, vec2(0.0001));
	vec2 i = floor(px);
	vec2 f = fract(px);
	vec2 half_w = 0.5 * clamp(fw, vec2(0.001), vec2(1.0));
	vec2 f_aa = clamp(f / (2.0 * half_w), vec2(0.0), vec2(0.5))
		+ clamp((f - (1.0 - half_w)) / (2.0 * half_w), vec2(0.0), vec2(0.5));
	return (i + f_aa) / tex_size;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = UV * uv_scale;
	vec2 tsize = max(vec2(textureSize(albedo_tex, 0)), vec2(1.0));
	vec2 duv_x = dFdx(uv);
	vec2 duv_y = dFdy(uv);

	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float r_flag = textureLod(rough_tex, uv, 5.0).a;

	bool is_stone_relief = (r_flag >= 0.66 && r_flag <= 0.88);
	bool is_grass_stochastic = (r_flag >= 0.38 && r_flag <= 0.62);

	vec3 sun_dir = normalize(-vec3(0.62, -0.34, -0.71));
	float sun_face = smoothstep(0.32, 0.88, clamp(dot(normalize(v_world_normal), sun_dir) * 0.5 + 0.5, 0.0, 1.0));
	vec2 wp2 = v_world_pos.xz + vec2(v_world_pos.y * 0.43, v_world_pos.y * 0.71);

	vec4 tex;
	vec3 nrm_rgb;
	float eff_nrm_depth;
	float eff_rough;
	float eff_spec;
	vec3 bevel_rim_add = vec3(0.0);

	if (is_stone_relief) {
		vec2 uv_eff = uv;
		if (cam_dist < 26.0) {
			vec3 n_vs = normalize(NORMAL);
			vec3 t_fb = normalize(cross(n_vs, abs(n_vs.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
			vec3 t_vs = length(TANGENT) > 0.001 ? normalize(TANGENT) : t_fb;
			vec3 b_vs = length(BINORMAL) > 0.001 ? normalize(BINORMAL) : normalize(cross(n_vs, t_vs));
			vec3 view_ts = vec3(dot(VIEW, t_vs), dot(VIEW, b_vs), dot(VIEW, n_vs));

			if (view_ts.z > 0.25) {
				float p_fade = 1.0 - smoothstep(14.0, 26.0, cam_dist);
				float p_scale = parallax_depth * p_fade * smoothstep(0.25, 0.48, view_ts.z);
				if (p_scale > 0.0006) {
					vec2 p_dir = clamp(view_ts.xy / max(view_ts.z, 0.34), vec2(-1.3), vec2(1.3)) * p_scale;
					float layer_depth = 0.50;
					float cur_layer = 0.0;
					float prev_d = 1.0;
					vec2 delta_uv = p_dir * layer_depth;
					vec2 cur_uv = uv;
					float d_cur = 1.0 - textureGrad(rough_tex, cur_uv, duv_x, duv_y).g;
					for (int si = 0; si < 2; si++) {
						if (cur_layer < d_cur) {
							prev_d = d_cur - cur_layer;
							cur_uv -= delta_uv;
							cur_layer += layer_depth;
							d_cur = 1.0 - textureGrad(rough_tex, cur_uv, duv_x, duv_y).g;
						}
					}
					float after_d = d_cur - cur_layer;
					float denom_d = prev_d - after_d;
					float interp_w = (after_d < 0.0 && denom_d > 0.0001) ? clamp(-after_d / denom_d, 0.0, 1.0) : 0.0;
					vec2 final_uv = mix(cur_uv, cur_uv + delta_uv, interp_w);
					vec2 max_off = vec2(max(parallax_depth, 0.028) * 1.35);
					uv_eff = uv + clamp(final_uv - uv, -max_off, max_off);
				}
			}
		}

		vec2 aa_uv = pixel_aa_uv_grad(uv_eff, tsize, duv_x, duv_y);
		tex = textureGrad(albedo_tex, aa_uv, duv_x, duv_y) * tint * COLOR;
		nrm_rgb = textureGrad(normal_tex, aa_uv, duv_x, duv_y).rgb;
		vec4 r_sample = textureGrad(rough_tex, aa_uv, duv_x, duv_y);

		float mn = r33_noise2(wp2 * 0.16);
		tex.rgb *= mix(0.92, 1.07, mn);
		tex.rgb *= mix(0.68, 1.04, smoothstep(0.37, 0.96, r_sample.b));

		float nrm_fade_stone = 1.0 - smoothstep(32.0, 64.0, cam_dist);
		eff_nrm_depth = clamp(max(normal_strength, 0.80), 0.0, 0.86) * mix(0.32, 1.0, nrm_fade_stone);
		eff_rough = clamp(r_sample.r, clamp(roughness_min, 0.48, 0.98), 0.98);
		eff_spec = clamp(specular_strength, 0.0, 0.14) * mix(0.55, 1.0, nrm_fade_stone);

		if (cam_dist < 48.0) {
			float top_rim = smoothstep(0.64, 0.92, r_sample.g) * sun_face * nrm_fade_stone;
			bevel_rim_add = tex.rgb * vec3(0.08, 0.065, 0.045) * top_rim;
		}
	} else if (is_grass_stochastic) {
		vec2 aa_uv_a = pixel_aa_uv_grad(uv, tsize, duv_x, duv_y);
		vec4 tex_a = textureGrad(albedo_tex, aa_uv_a, duv_x, duv_y);
		nrm_rgb = textureGrad(normal_tex, aa_uv_a, duv_x, duv_y).rgb;
		eff_rough = clamp(textureGrad(rough_tex, aa_uv_a, duv_x, duv_y).r, 0.76, 0.98);

		float stoch_fade = 1.0 - smoothstep(20.0, 32.0, cam_dist);
		if (cam_dist < 32.0 && stoch_fade > 0.01) {
			float c37 = 0.7986355;
			float s37 = 0.6018150;
			vec2 uv_rot = vec2(uv.x * c37 - uv.y * s37, uv.x * s37 + uv.y * c37) * 0.61 + vec2(0.37, 0.71);
			vec2 duv_bx = vec2(duv_x.x * c37 - duv_x.y * s37, duv_x.x * s37 + duv_x.y * c37) * 0.61;
			vec2 duv_by = vec2(duv_y.x * c37 - duv_y.y * s37, duv_y.x * s37 + duv_y.y * c37) * 0.61;
			vec2 aa_uv_b = pixel_aa_uv_grad(uv_rot, tsize, duv_bx, duv_by);
			float stoch_w = smoothstep(0.22, 0.78, r33_noise2(v_world_pos.xz * 0.22 + vec2(1.7, 4.3))) * stoch_fade;
			vec4 tex_b = textureGrad(albedo_tex, aa_uv_b, duv_bx, duv_by);
			tex = mix(tex_a, tex_b, stoch_w) * tint * COLOR;
		} else {
			tex = tex_a * tint * COLOR;
		}

		float meadow_n = r33_noise2(v_world_pos.xz * 0.085) * 0.68
			+ r33_noise2(v_world_pos.xz * 0.22 + vec2(7.1, 13.3)) * 0.32;
		tex.rgb *= mix(vec3(0.84, 0.90, 0.81), vec3(1.14, 1.12, 0.97), smoothstep(0.18, 0.84, meadow_n));

		float nrm_fade_g = 1.0 - smoothstep(22.0, 48.0, cam_dist);
		eff_nrm_depth = 0.42 * mix(0.25, 1.0, nrm_fade_g);
		eff_spec = clamp(specular_strength * 0.55, 0.0, 0.08) * mix(0.45, 1.0, nrm_fade_g);
	} else {
		vec2 aa_uv = pixel_aa_uv_grad(uv, tsize, duv_x, duv_y);
		tex = textureGrad(albedo_tex, aa_uv, duv_x, duv_y) * tint * COLOR;
		float mn = r33_noise2(wp2 * 0.16);
		tex.rgb *= mix(0.92, 1.08, mn);

		nrm_rgb = textureGrad(normal_tex, aa_uv, duv_x, duv_y).rgb;
		float nrm_fade_leg = 1.0 - smoothstep(28.0, 58.0, cam_dist);
		eff_nrm_depth = clamp(normal_strength, 0.0, 0.58) * mix(0.28, 1.0, nrm_fade_leg);
		eff_rough = clamp(textureGrad(rough_tex, aa_uv, duv_x, duv_y).r, clamp(roughness_min, 0.48, 0.98), 0.98);
		eff_spec = clamp(specular_strength, 0.0, 0.14) * mix(0.55, 1.0, nrm_fade_leg);
	}

	tex.rgb *= mix(0.88, 1.0, clamp(fade_alpha, 0.0, 1.0));

	ALBEDO = tex.rgb + bevel_rim_add;
	NORMAL_MAP = nrm_rgb;
	NORMAL_MAP_DEPTH = eff_nrm_depth;
	ROUGHNESS = eff_rough;
	METALLIC = 0.0;
	SPECULAR = eff_spec;

	RIM = rim_strength * sun_face;
	RIM_TINT = 0.68;
	BACKLIGHT = tex.rgb * shadow_warmth;

	float ndv_inv = max(0.0, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0));
	float fres = ndv_inv * ndv_inv * ndv_inv;
	vec3 warm_rim_add = vec3(1.0, 0.86, 0.62) * (fres * rim_strength * sun_face * 0.06);
	EMISSION = tex.rgb * emissive_color * emissive_strength + warm_rim_add;
}
