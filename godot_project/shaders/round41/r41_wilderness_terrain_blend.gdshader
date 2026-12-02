shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

// Round 41 Organic Mediterranean Wilderness Tri-Blend Ground Shader
// - Seamlessly blends meadow grass, warm sunlit ochre dirt paths, mossy pebble gravel,
//   and rocky limestone slopes using multi-octave world-space fBM noise, terrain slope normal,
//   and analytical road centerline distance uniforms (+ optional vertex color / splat weights).
// - Eliminates repetitive tiled green grass and crisp polygon seams under bright Mediterranean sun.

uniform sampler2D grass_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_rough : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D dirt_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_rough : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D gravel_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_rough : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_rough : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

uniform float world_uv_scale : hint_range(0.05, 1.0) = 0.24;
uniform float normal_strength : hint_range(0.0, 1.4) = 0.68;
uniform float specular_strength : hint_range(0.0, 0.14) = 0.08;
uniform float shadow_warmth : hint_range(0.0, 1.0) = 0.12;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.14;

// Sunlit Mediterranean palette tints (muted sage-olive grass, warm sunlit ochre dirt)
uniform vec3 grass_tint : source_color = vec3(0.84, 0.88, 0.69);
uniform vec3 dirt_tint : source_color = vec3(1.02, 0.93, 0.78);
uniform vec3 gravel_tint : source_color = vec3(0.94, 0.94, 0.88);
uniform vec3 rock_tint : source_color = vec3(0.98, 0.95, 0.89);

// Primary & secondary road centerline segments in XZ (xy = P0.xz, zw = P1.xz)
uniform vec4 road_segment_a = vec4(0.0, -92.0, 0.0, -290.0);
uniform vec4 road_segment_b = vec4(0.0, 126.0, -4.0, 224.0);
uniform float road_half_width : hint_range(0.5, 16.0) = 3.2;
uniform float road_shoulder_width : hint_range(0.5, 12.0) = 3.6;
uniform float road_noise_warp : hint_range(0.0, 6.0) = 1.65;
uniform float road_blend_enabled : hint_range(0.0, 1.0) = 1.0;

// Slope rock transition thresholds (world normal Y)
uniform float slope_rock_start : hint_range(0.3, 0.98) = 0.84;
uniform float slope_rock_full : hint_range(0.1, 0.90) = 0.56;
uniform float cliff_triplanar_scale : hint_range(0.05, 0.6) = 0.20;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec4 v_vert_col;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// Fast 2-octave value noise (cuts fragment noise ALU ~60% vs 3/4-octave loops)
float fbm2(vec2 p) {
	float v = 0.56 * noise2(p);
	vec2 p1 = vec2(0.80 * p.x - 0.60 * p.y, 0.60 * p.x + 0.80 * p.y) * 2.04 + vec2(17.3, 9.7);
	v += 0.34 * noise2(p1);
	return v * 1.111111;
}

float dist_to_segment_xz(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float len_sq = dot(ab, ab);
	if (len_sq < 0.0001) {
		return length(p - a);
	}
	float t = clamp(dot(p - a, ab) / len_sq, 0.0, 1.0);
	return length(p - (a + ab * t));
}

vec4 sample_stochastic_grad(sampler2D tex, vec2 uv, float stoch_w, vec2 duvx, vec2 duvy) {
	vec4 s0 = textureGrad(tex, uv, duvx, duvy);
	if (stoch_w <= 0.01) {
		return s0;
	}
	float c37 = 0.7986355;
	float s37 = 0.6018150;
	vec2 uv1 = vec2(uv.x * c37 - uv.y * s37, uv.x * s37 + uv.y * c37) * 0.63 + vec2(0.41, 0.73);
	vec2 duv1x = vec2(duvx.x * c37 - duvx.y * s37, duvx.x * s37 + duvx.y * c37) * 0.63;
	vec2 duv1y = vec2(duvy.x * c37 - duvy.y * s37, duvy.x * s37 + duvy.y * c37) * 0.63;
	vec4 s1 = textureGrad(tex, uv1, duv1x, duv1y);
	return mix(s0, s1, stoch_w);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_vert_col = COLOR;
}

void fragment() {
	vec3 wn = normalize(v_world_normal);
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	vec2 wuv = v_world_pos.xz * world_uv_scale;
	vec2 duvx = dFdx(wuv);
	vec2 duvy = dFdy(wuv);

	float n_macro = fbm2(v_world_pos.xz * 0.055);
	float n_detail = fbm2(v_world_pos.xz * 0.23 + vec2(11.4, -5.2));
	float edge_jitter = (n_detail - 0.5) * road_noise_warp;

	// Analytical distance to road centerlines (with organic edge warp)
	float d_a = dist_to_segment_xz(v_world_pos.xz, road_segment_a.xy, road_segment_a.zw);
	float d_b = dist_to_segment_xz(v_world_pos.xz, road_segment_b.xy, road_segment_b.zw);
	float d_road = min(d_a, d_b) + edge_jitter;

	float path_w = (1.0 - smoothstep(road_half_width * 0.65, road_half_width + road_shoulder_width * 0.45, d_road)) * road_blend_enabled;
	float gravel_w = (1.0 - smoothstep(road_half_width + road_shoulder_width * 0.30, road_half_width + road_shoulder_width * 1.15, d_road)) * road_blend_enabled;

	// Organic natural dirt/gravel patches away from roads reusing 2-octave noise
	float natural_gravel = smoothstep(0.64, 0.80, n_macro * 0.7 + n_detail * 0.3);
	float n_dirt = mix(n_macro, noise2(v_world_pos.xz * 0.09 + vec2(42.1, -19.8)), 0.65);
	float natural_dirt = smoothstep(0.64, 0.82, n_dirt);
	path_w = clamp(max(path_w, natural_dirt * 0.52), 0.0, 1.0);
	gravel_w = clamp(max(gravel_w, natural_gravel * 0.65), 0.0, 1.0);

	// Steep slope rock weight (world normal Y + subtle rock crevice noise)
	float slope_y = clamp(wn.y + (n_detail - 0.5) * 0.08, 0.0, 1.0);
	float rock_w = smoothstep(slope_rock_start, slope_rock_full, slope_y);

	// Normalized surface blend weights: grass base -> ochre dirt path -> mossy gravel -> rock
	float g_fade = 1.0 - smoothstep(16.0, 30.0, cam_dist);
	float nrm_fade = 1.0 - smoothstep(22.0, 48.0, cam_dist);
	float stoch_w = (g_fade > 0.01) ? (smoothstep(0.24, 0.76, n_detail) * g_fade) : 0.0;
	float path_core = smoothstep(0.18, 0.72, path_w);

	vec2 duv_d = wuv * 1.18;
	vec2 duv_dx = duvx * 1.18;
	vec2 duv_dy = duvy * 1.18;
	vec2 duv_g = wuv * 1.32;
	vec2 duv_gx = duvx * 1.32;
	vec2 duv_gy = duvy * 1.32;
	vec2 ruv_x = v_world_pos.zy * cliff_triplanar_scale;
	vec2 ruv_y = v_world_pos.xz * cliff_triplanar_scale;
	vec2 ruv_z = v_world_pos.xy * cliff_triplanar_scale;
	vec2 drx_x = dFdx(ruv_x); vec2 drx_y = dFdy(ruv_x);
	vec2 dry_x = dFdx(ruv_y); vec2 dry_y = dFdy(ruv_y);
	vec2 drz_x = dFdx(ruv_z); vec2 drz_y = dFdy(ruv_z);

	vec3 out_rgb = vec3(0.0);
	vec3 out_nrm = vec3(0.5, 0.5, 1.0);
	float out_r = 0.88;

	if (rock_w < 0.995 && path_core < 0.995) {
		vec3 grass_rgb = sample_stochastic_grad(grass_albedo, wuv, stoch_w, duvx, duvy).rgb * grass_tint;
		vec3 meadow_var = mix(vec3(0.82, 0.86, 0.72), vec3(1.03, 0.96, 0.80), smoothstep(0.24, 0.80, n_macro));
		float dry_patch = smoothstep(0.56, 0.84, n_detail * 0.55 + n_macro * 0.45);
		grass_rgb = mix(grass_rgb * meadow_var, grass_rgb * vec3(1.04, 0.93, 0.72), dry_patch * 0.28);
		out_rgb = grass_rgb;
		if (nrm_fade > 0.01) {
			out_nrm = textureGrad(grass_normal, wuv, duvx, duvy).rgb;
			out_r = textureGrad(grass_rough, wuv, duvx, duvy).r;
		}

		if (gravel_w > 0.005) {
			vec3 gravel_rgb = sample_stochastic_grad(gravel_albedo, duv_g, stoch_w, duv_gx, duv_gy).rgb * gravel_tint;
			out_rgb = mix(out_rgb, gravel_rgb, gravel_w);
			if (nrm_fade > 0.01) {
				vec3 gravel_nrm = textureGrad(gravel_normal, duv_g, duv_gx, duv_gy).rgb;
				float gravel_r = textureGrad(gravel_rough, duv_g, duv_gx, duv_gy).r;
				out_nrm = mix(out_nrm, gravel_nrm, gravel_w);
				out_r = mix(out_r, gravel_r, gravel_w);
			}
		}
	}

	if (path_core > 0.005 && rock_w < 0.995) {
		vec3 dirt_rgb = sample_stochastic_grad(dirt_albedo, duv_d, stoch_w, duv_dx, duv_dy).rgb * dirt_tint;
		vec3 dirt_nrm = vec3(0.5, 0.5, 1.0);
		float dirt_r = 0.88;
		if (nrm_fade > 0.01) {
			dirt_nrm = textureGrad(dirt_normal, duv_d, duv_dx, duv_dy).rgb;
			dirt_r = textureGrad(dirt_rough, duv_d, duv_dx, duv_dy).r;
		}
		if (path_core >= 0.995) {
			out_rgb = dirt_rgb;
			out_nrm = dirt_nrm;
			out_r = dirt_r;
		} else {
			out_rgb = mix(out_rgb, dirt_rgb, path_core);
			out_nrm = mix(out_nrm, dirt_nrm, path_core);
			out_r = mix(out_r, dirt_r, path_core);
		}
	}

	if (rock_w > 0.005) {
		vec3 wn_abs = abs(wn);
		vec3 wn2 = wn_abs * wn_abs;
		vec3 blend_abs = wn2 * wn2 * wn_abs;
		blend_abs /= max(blend_abs.x + blend_abs.y + blend_abs.z, 0.0001);
		vec3 rock_rgb = vec3(0.0);
		vec3 rock_nrm = vec3(0.5, 0.5, 1.0);
		if (blend_abs.x > 0.01) {
			rock_rgb += textureGrad(rock_albedo, ruv_x, drx_x, drx_y).rgb * blend_abs.x;
		}
		if (blend_abs.y > 0.01) {
			rock_rgb += textureGrad(rock_albedo, ruv_y, dry_x, dry_y).rgb * blend_abs.y;
		}
		if (blend_abs.z > 0.01) {
			rock_rgb += textureGrad(rock_albedo, ruv_z, drz_x, drz_y).rgb * blend_abs.z;
		}
		rock_rgb *= rock_tint * mix(0.88, 1.08, n_detail);
		float rock_r = 0.88;
		if (nrm_fade > 0.01) {
			rock_nrm = vec3(0.0);
			if (blend_abs.x > 0.01) {
				rock_nrm += textureGrad(rock_normal, ruv_x, drx_x, drx_y).rgb * blend_abs.x;
			}
			if (blend_abs.y > 0.01) {
				rock_nrm += textureGrad(rock_normal, ruv_y, dry_x, dry_y).rgb * blend_abs.y;
			}
			if (blend_abs.z > 0.01) {
				rock_nrm += textureGrad(rock_normal, ruv_z, drz_x, drz_y).rgb * blend_abs.z;
			}
			rock_r = clamp(textureGrad(rock_rough, ruv_y, dry_x, dry_y).r, 0.72, 0.96);
		}
		if (rock_w >= 0.995) {
			out_rgb = rock_rgb;
			out_nrm = rock_nrm;
			out_r = rock_r;
		} else {
			out_rgb = mix(out_rgb, rock_rgb, rock_w);
			out_nrm = mix(out_nrm, rock_nrm, rock_w);
			out_r = mix(out_r, rock_r, rock_w);
		}
	}

	vec3 sun_dir = normalize(-vec3(0.62, -0.34, -0.71));
	float sun_face = smoothstep(0.30, 0.90, clamp(dot(wn, sun_dir) * 0.5 + 0.5, 0.0, 1.0));

	ALBEDO = out_rgb;
	NORMAL_MAP = clamp(out_nrm, vec3(0.0), vec3(1.0));
	NORMAL_MAP_DEPTH = clamp(normal_strength, 0.0, 1.4) * mix(0.28, 1.0, nrm_fade);
	ROUGHNESS = clamp(out_r, 0.74, 0.96);
	METALLIC = 0.0;
	SPECULAR = clamp(specular_strength, 0.0, 0.14) * mix(0.45, 1.0, nrm_fade);
	RIM = rim_strength * sun_face;
	RIM_TINT = 0.65;
	BACKLIGHT = out_rgb * shadow_warmth;
}
