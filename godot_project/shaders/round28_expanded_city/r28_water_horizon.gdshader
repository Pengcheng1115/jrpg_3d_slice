shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

// Round 28 Seamless Horizon Sea Shader (+-1450m Outer Ocean)
// - Matches r27_hd2d_water_emerald.gdshader near town (r < 340m): #07232C -> #145056 -> #2D7B72
// - Smoothly attenuates ripples, normal perturbation, and sun glints beyond 340m
// - Blends seamlessly into golden-aqua horizon mist (#B8D6DC / #ECCEA6) between 380m and 1150m
//   eliminating any sharp horizontal beige cutoff edge on the horizon!

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

uniform vec3 shallow_color : source_color = vec3(0.176, 0.482, 0.447); // #2D7B72
uniform vec3 mid_color : source_color = vec3(0.078, 0.314, 0.337);     // #145056
uniform vec3 deep_color : source_color = vec3(0.027, 0.137, 0.173);    // #07232C
uniform vec3 foam_color : source_color = vec3(0.92, 0.97, 0.96);
uniform vec3 sun_glint_color : source_color = vec3(1.000, 0.886, 0.596); // #FFE298
uniform vec3 sky_reflect_color : source_color = vec3(0.46, 0.65, 0.72);

uniform vec3 horizon_aqua_mist : source_color = vec3(0.722, 0.839, 0.863); // #B8D6DC
uniform vec3 horizon_gold_mist : source_color = vec3(0.925, 0.808, 0.651); // #ECCEA6

uniform float pixel_density : hint_range(4.0, 64.0) = 16.0;
uniform vec2 flow_dir = vec2(0.0, 1.0);
uniform float flow_speed : hint_range(0.0, 4.0) = 0.85;
uniform float foam_depth : hint_range(0.05, 1.5) = 0.36;
uniform float water_alpha : hint_range(0.4, 1.0) = 0.96;
uniform float mist_start_radius : hint_range(200.0, 600.0) = 380.0;
uniform float mist_end_radius : hint_range(700.0, 1400.0) = 1150.0;
uniform vec3 sun_dir_world = vec3(0.62, -0.34, -0.71);
uniform float u_anim_time = -1.0;

varying vec3 v_world_pos;

float anim_t() {
	return (u_anim_time >= 0.0) ? u_anim_time : TIME;
}

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 37.91);
	return fract(p.x * p.y);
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

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = anim_t() * flow_speed;
	float r_world = length(v_world_pos.xz);
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);

	// Smoothly fade ripples & wave normals beyond 340m so horizon sea stays velvety & shimmer-free
	float ripple_fade = 1.0 - smoothstep(340.0, 900.0, r_world);
	float mist_t = smoothstep(mist_start_radius, mist_end_radius, r_world);

	// Distance- & derivative-aware quantization eliminates sub-pixel boiling/aliasing on far ocean
	vec2 base_coord = v_world_pos.xz;
	float dist_scale = mix(1.0, 0.16, smoothstep(16.0, 75.0, cam_dist));
	float fw = max(fwidth(base_coord.x), fwidth(base_coord.y));
	float max_safe_density = 0.55 / max(fw, 0.001);
	float eff_density = clamp(min(pixel_density * dist_scale, max_safe_density), 1.25, pixel_density);
	vec2 q_raw = floor(base_coord * eff_density) / eff_density;
	float crisp_w = 1.0 - smoothstep(18.0, 54.0, cam_dist);
	vec2 q_coord = mix(base_coord, q_raw, crisp_w);

	// Depth buffer sampling near town/coastal headlands; smoothly clamped to deep ocean past 480m
	float raw_depth = texture(depth_tex, SCREEN_UV).r;
	float water_depth = 5.0;
	if (raw_depth > 0.00001 && r_world < 580.0) {
		vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth);
		vec4 view_p = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
		view_p.xyz /= max(abs(view_p.w), 0.0001) * sign(view_p.w);
		vec3 world_bed = (INV_VIEW_MATRIX * vec4(view_p.xyz, 1.0)).xyz;
		float measured = clamp(v_world_pos.y - world_bed.y, 0.0, 20.0);
		water_depth = mix(measured, 5.0, smoothstep(340.0, 560.0, r_world));
	}

	vec2 fdir = normalize(flow_dir + vec2(0.0001));
	vec2 p1 = q_coord * 1.35 - fdir * t * 1.05;
	vec2 p2 = q_coord * 2.65 + vec2(-fdir.y, fdir.x) * t * 0.45 - fdir * t * 0.72;
	float n1 = noise2(p1);
	float n2 = noise2(p2);
	float ripple = mix(0.5, n1 * 0.58 + n2 * 0.42, ripple_fade);

	// Near-town emerald color ramp (#2D7B72 -> #145056 -> #07232C)
	float depth_t = clamp((water_depth + (ripple - 0.5) * 0.35) / 2.8, 0.0, 1.0);
	float q_depth = mix(depth_t, floor(depth_t * 5.0 + 0.5) / 5.0, crisp_w);
	vec3 col = mix(shallow_color, mid_color, smoothstep(0.0, 0.44, q_depth));
	col = mix(col, deep_color, smoothstep(0.42, 0.96, q_depth));

	float band_aa = mix(0.14, 0.02, crisp_w);
	float wave_band = smoothstep(0.62 - band_aa, 0.62 + band_aa, ripple);
	col *= mix(1.0, mix(0.93, mix(1.08, 1.20, crisp_w), wave_band), ripple_fade);

	vec2 n_grad = vec2(n1 - 0.5, n2 - 0.5) * (mix(0.12, 0.22, crisp_w) * ripple_fade);
	vec3 wn = normalize(vec3(n_grad.x, 1.0, n_grad.y));
	vec3 view_n = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	NORMAL = view_n;

	// Fresnel sky reflection & golden-aqua horizon mist directionality
	vec3 view_from_cam = v_world_pos - CAMERA_POSITION_WORLD;
	vec3 view_dir_xz = normalize(vec3(view_from_cam.x, 0.0, view_from_cam.z) + vec3(0.0001));
	vec3 sun_to_sky = normalize(vec3(-sun_dir_world.x, 0.0, -sun_dir_world.z) + vec3(0.0001));
	float sun_align = clamp(dot(view_dir_xz, sun_to_sky) * 0.5 + 0.5, 0.0, 1.0);
	vec3 horizon_mist = mix(horizon_aqua_mist, horizon_gold_mist, pow(sun_align, 1.35) * 0.78);

	float fres = pow(max(0.0001, 1.0 - clamp(dot(view_n, VIEW), 0.0, 1.0)), 3.5);
	vec3 refl_col = mix(sky_reflect_color, sun_glint_color, 0.30);
	col = mix(col, refl_col, clamp(fres * 0.48, 0.0, 0.52) * (1.0 - mist_t * 0.65));

	// Smooth, temporally coherent golden specular wave ribbons (NO random white hash dots!)
	vec3 sun_to_surface = normalize(sun_dir_world);
	vec3 view_world = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 half_w = normalize(-sun_to_surface + view_world);
	float spec_streak = pow(max(dot(wn, half_w), 0.0), 36.0);
	float spec_core = smoothstep(0.14, 0.58, spec_streak);
	float ribbon_wave = noise2(q_coord * 1.45 - fdir * t * 0.95 + vec2(t * 0.25, -t * 0.18));
	float ribbon_mask = smoothstep(0.54, 0.78, ripple * 0.60 + ribbon_wave * 0.40) * spec_core;
	float glint_dist_fade = 1.0 - smoothstep(28.0, 75.0, cam_dist);
	float glint_mask = clamp(ribbon_mask * glint_dist_fade * ripple_fade, 0.0, 1.0);
	col = mix(col, sun_glint_color, glint_mask * 0.72);

	// Subtle contact foam where coastal islands / cliffs meet water near town (r < 420m)
	float depth_rim = (1.0 - smoothstep(0.04, max(0.08, foam_depth), water_depth)) * (1.0 - smoothstep(320.0, 440.0, r_world));
	float foam_aa = mix(0.12, 0.02, crisp_w);
	float foam_step = smoothstep(0.46 - foam_aa, 0.46 + foam_aa, clamp(depth_rim * (0.52 + 0.48 * n2), 0.0, 1.0));
	col = mix(col, foam_color, foam_step * 0.88);

	// Seamless horizon atmospheric melt into golden-aqua mist (380m -> 1150m)
	col = mix(col, horizon_mist, mist_t);

	float shallow_fade = smoothstep(0.01, 0.55, water_depth);
	float near_alpha = clamp(mix(water_alpha * 0.82, water_alpha, shallow_fade) + foam_step * 0.14, 0.0, 1.0);
	ALBEDO = col;
	ALPHA = mix(near_alpha, 1.0, smoothstep(380.0, 680.0, r_world));
	ROUGHNESS = mix(mix(0.16, 0.52, foam_step), 0.92, mist_t);
	METALLIC = mix(0.03, 0.0, mist_t);
	SPECULAR = mix(0.50, 0.05, mist_t);
	EMISSION = sun_glint_color * (glint_mask * 0.14) + foam_color * (foam_step * 0.03) + horizon_mist * (mist_t * 0.34);
}
