shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

// Round 27 Next-Gen Triplanar Cliff & Mountain Shader
// - Zero UV stretch on sculpted Blender cliffs, boulders, and mountain peaks
// - World-space 2-octave macro weathering noise (0.84..1.14) eliminates wallpaper tiling
// - Automatic slope top-cap moss/grass blend above top_grass_threshold
// - Waterline wet darkening & glossy roughness below wet_waterline_y
// - Honors Blender baked crevice AO vertex colors (COLOR.rgb) + optional twilight haze

uniform sampler2D cliff_albedo : source_color, filter_nearest, repeat_enable;
uniform sampler2D cliff_normal : hint_normal, filter_nearest, repeat_enable;
uniform sampler2D cliff_rough : hint_default_white, filter_nearest, repeat_enable;

uniform sampler2D grass_albedo : source_color, filter_nearest, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_nearest, repeat_enable;
uniform sampler2D grass_rough : hint_default_white, filter_nearest, repeat_enable;

uniform float triplanar_scale : hint_range(0.02, 1.0) = 0.17;
uniform float triplanar_sharpness : hint_range(1.0, 16.0) = 6.0;
uniform float top_grass_threshold : hint_range(0.0, 0.95) = 0.58;
uniform float top_grass_blend : hint_range(0.01, 0.25) = 0.08;
uniform float macro_mountain_mode = 0.0;

uniform vec4 rock_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 grass_tint : source_color = vec4(0.74, 0.88, 0.56, 1.0);
uniform float wet_waterline_y = 1.6;
uniform float wet_darken : hint_range(0.2, 1.0) = 0.58;
uniform float wet_roughness : hint_range(0.1, 0.9) = 0.28;

uniform float normal_strength : hint_range(0.0, 2.5) = 1.32;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.16;
uniform float shadow_warmth : hint_range(0.0, 1.0) = 0.08;
uniform vec3 sun_dir_world = vec3(0.62, -0.34, -0.71);

uniform vec3 distance_haze_color : source_color = vec3(0.45, 0.58, 0.72);
uniform float distance_haze_mix : hint_range(0.0, 0.85) = 0.0;
uniform float macro_noise_scale : hint_range(0.01, 0.3) = 0.065;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec4 v_vert_col;

float hash31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i);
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

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_vert_col = COLOR;
}

void fragment() {
	vec3 wn = normalize(v_world_normal);
	vec3 albedo = vec3(0.35);
	float rough = 0.88;
	vec3 world_n = wn;
	float wet_t = 0.0;

	if (macro_mountain_mode > 0.5) {
		// Organic procedural ridged alpine rock + forested lower slopes + crest limestone/snow (ZERO brick rows)
		float m1 = noise3(v_world_pos * 0.032);
		float m2 = noise3(v_world_pos * 0.085 + vec3(11.3, 4.7, 19.1));
		float m3 = noise3(v_world_pos * 0.210 + vec3(3.1, 17.9, 7.3));
		float r1 = 1.0 - abs(noise3(v_world_pos * 0.055 + vec3(2.4, 8.1, 13.7)) * 2.0 - 1.0);
		float strata_w = 0.5 + 0.5 * sin(v_world_pos.y * 0.19 + m1 * 4.2 + m2 * 1.6);
		float rock_mix = clamp(m1 * 0.42 + r1 * 0.34 + m2 * 0.16 + strata_w * 0.08, 0.0, 1.0);
		float rock_q = floor(rock_mix * 6.0 + 0.5) / 6.0;

		// Linear equivalents of #5D5852 -> #7C7266 alpine rock
		vec3 rock_lo = vec3(0.110, 0.098, 0.085);
		vec3 rock_hi = vec3(0.205, 0.168, 0.133);
		vec3 mtn_rock = mix(rock_lo, rock_hi, rock_q) * mix(0.90, 1.10, m3);

		// Forested lower alpine slopes (#3A5442) where height < 24m and slope faces upward
		float forest_h = 1.0 - smoothstep(14.0 + m1 * 9.0, 26.0 + m2 * 8.0, v_world_pos.y);
		float forest_s = smoothstep(0.30, 0.58, wn.y + (m2 - 0.5) * 0.16);
		float forest_mask = clamp(forest_h * forest_s, 0.0, 1.0);
		vec3 forest_col = mix(vec3(0.038, 0.075, 0.048), vec3(0.068, 0.125, 0.072), m3);
		albedo = mix(mtn_rock, forest_col, forest_mask);

		// Subtle sunlit limestone/snow crest highlights above Y > 36m
		float crest_h = smoothstep(34.0 + m2 * 8.0, 58.0 + m1 * 10.0, v_world_pos.y);
		float crest_s = smoothstep(0.36, 0.72, wn.y + r1 * 0.24);
		float crest_mask = clamp(crest_h * crest_s * 0.72, 0.0, 0.85);
		vec3 crest_col = vec3(0.46, 0.47, 0.49);
		albedo = mix(albedo, crest_col, crest_mask);

		// Honor Blender baked AO & subtle rocky crag normal perturbation
		albedo *= mix(vec3(1.0), v_vert_col.rgb, 0.78);
		world_n = normalize(wn + vec3((m2 - 0.5) * 0.30, (r1 - 0.5) * 0.22, (m3 - 0.5) * 0.30));
		rough = mix(0.92, 0.82, crest_mask);

		float low_mist = 1.0 - smoothstep(0.0, 22.0, v_world_pos.y);
		float haze_amt = clamp(distance_haze_mix + low_mist * 0.18, 0.0, 0.82);
		albedo = mix(albedo, distance_haze_color, haze_amt);
	} else {
		vec3 blend_w = pow(abs(wn), vec3(triplanar_sharpness));
		blend_w /= max(blend_w.x + blend_w.y + blend_w.z, 0.0001);

		vec2 uv_x = vec2(v_world_pos.z, -v_world_pos.y) * triplanar_scale;
		vec2 uv_y = v_world_pos.xz * triplanar_scale;
		vec2 uv_z = vec2(v_world_pos.x, -v_world_pos.y) * triplanar_scale;

		vec3 cx = texture(cliff_albedo, uv_x).rgb;
		vec3 cy = texture(cliff_albedo, uv_y).rgb;
		vec3 cz = texture(cliff_albedo, uv_z).rgb;
		vec3 rock_col = (cx * blend_w.x + cy * blend_w.y + cz * blend_w.z) * rock_tint.rgb;

		vec2 dom_uv = (blend_w.y >= blend_w.x && blend_w.y >= blend_w.z) ? uv_y : ((blend_w.x >= blend_w.z) ? uv_x : uv_z);
		float rock_rough = texture(cliff_rough, dom_uv).r;

		vec3 tnx = texture(cliff_normal, uv_x).xyz * 2.0 - 1.0;
		vec3 tny = texture(cliff_normal, uv_y).xyz * 2.0 - 1.0;
		vec3 tnz = texture(cliff_normal, uv_z).xyz * 2.0 - 1.0;
		tnx.xy *= normal_strength;
		tny.xy *= normal_strength;
		tnz.xy *= normal_strength;

		vec3 n_wx = normalize(vec3(wn.x, tnx.y + wn.y, -tnx.x * sign(wn.x + 0.0001) + wn.z));
		vec3 n_wy = normalize(vec3(tny.x + wn.x, wn.y, -tny.y + wn.z));
		vec3 n_wz = normalize(vec3(tnz.x * sign(wn.z + 0.0001) + wn.x, tnz.y + wn.y, wn.z));
		vec3 rock_nrm_w = normalize(n_wx * blend_w.x + n_wy * blend_w.y + n_wz * blend_w.z);

		// 2-octave world-space macro weathering noise (0.84..1.14)
		float n1 = noise3(v_world_pos * macro_noise_scale);
		float n2 = noise3(v_world_pos * (macro_noise_scale * 2.35) + vec3(7.1, 3.7, 11.3));
		float macro_f = n1 * 0.65 + n2 * 0.35;
		rock_col *= mix(0.84, 1.14, macro_f);

		// Automatic slope top-cap moss/grass blending
		float slope_perturbed = wn.y + (macro_f - 0.5) * 0.14;
		float wet_suppress = smoothstep(wet_waterline_y + 0.15, wet_waterline_y + 0.95, v_world_pos.y);
		float raw_grass = smoothstep(
			top_grass_threshold - top_grass_blend * 0.5,
			top_grass_threshold + top_grass_blend * 0.5,
			slope_perturbed
		) * wet_suppress;
		float grass_mask = floor(raw_grass * 3.0 + 0.5) / 3.0;

		vec3 g_col = texture(grass_albedo, uv_y * 1.15).rgb * grass_tint.rgb * mix(0.88, 1.12, n2);
		float g_rough = 0.88;
		vec3 tng = texture(grass_normal, uv_y * 1.15).xyz * 2.0 - 1.0;
		tng.xy *= (normal_strength * 0.78);
		vec3 grass_nrm_w = normalize(vec3(tng.x + wn.x, wn.y, -tng.y + wn.z));

		albedo = mix(rock_col, g_col, grass_mask);
		rough = mix(rock_rough, g_rough, grass_mask);
		world_n = normalize(mix(rock_nrm_w, grass_nrm_w, grass_mask));

		// Honor Blender baked crevice/height AO vertex color
		albedo *= v_vert_col.rgb;

		// Waterline wet darkening & specular gloss below wet_waterline_y
		wet_t = 1.0 - smoothstep(wet_waterline_y - 0.75, wet_waterline_y, v_world_pos.y);
		albedo *= mix(1.0, wet_darken, wet_t);
		rough = mix(rough, wet_roughness, wet_t);

		if (distance_haze_mix > 0.001) {
			albedo = mix(albedo, distance_haze_color, clamp(distance_haze_mix, 0.0, 0.85));
		}
	}

	ALBEDO = albedo;
	ROUGHNESS = clamp(rough, 0.20, 0.98);
	METALLIC = 0.0;
	SPECULAR = mix(0.28, 0.48, wet_t);
	NORMAL = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);

	BACKLIGHT = albedo * shadow_warmth;
	float sun_face = smoothstep(0.32, 0.88, clamp(dot(world_n, normalize(-sun_dir_world)) * 0.5 + 0.5, 0.0, 1.0));
	RIM = rim_strength * sun_face;
	RIM_TINT = 0.65;
	float fres = pow(max(0.0001, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0)), 3.2);
	EMISSION = vec3(1.0, 0.86, 0.62) * (fres * rim_strength * sun_face * 0.05);
}
