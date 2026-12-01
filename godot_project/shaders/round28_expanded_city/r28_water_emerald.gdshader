shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

// Round 28 Shimmer-Free Emerald Canyon Water Shader
// - Zero random white hash21 snow dots!
// - Distance-attenuated pixel quantization (fwidth + cam_dist) eliminates far moire/aliasing
// - Temporally coherent, sun-aligned golden specular wave ribbons (EMISSION <= 0.14, fading past 75m)
// - Real hardware depth buffer absorption + crisp shoreline contact foam

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

uniform vec3 shallow_color : source_color = vec3(0.176, 0.482, 0.447); // #2D7B72
uniform vec3 mid_color : source_color = vec3(0.078, 0.314, 0.337);     // #145056
uniform vec3 deep_color : source_color = vec3(0.027, 0.137, 0.173);    // #07232C
uniform vec3 foam_color : source_color = vec3(0.92, 0.97, 0.96);
uniform vec3 sun_glint_color : source_color = vec3(1.000, 0.886, 0.596); // #FFE298
uniform vec3 sky_reflect_color : source_color = vec3(0.46, 0.65, 0.72);

uniform float pixel_density : hint_range(4.0, 64.0) = 20.0;
uniform bool world_space_pixels = true;
uniform bool radial_mode = false;
uniform vec2 flow_dir = vec2(0.0, 1.0);
uniform float flow_speed : hint_range(0.0, 4.0) = 0.85;
uniform float foam_depth : hint_range(0.05, 1.5) = 0.42;
uniform float foam_edge_width : hint_range(0.0, 0.35) = 0.08;
uniform float water_alpha : hint_range(0.4, 1.0) = 0.94;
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
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	vec2 base_coord = world_space_pixels ? v_world_pos.xz : (UV * 4.0);

	// Distance- & derivative-aware quantization prevents sub-pixel boiling at oblique/far angles
	float dist_scale = mix(1.0, 0.18, smoothstep(14.0, 75.0, cam_dist));
	float fw = max(fwidth(base_coord.x), fwidth(base_coord.y));
	float max_safe_density = 0.55 / max(fw, 0.001);
	float eff_density = clamp(min(pixel_density * dist_scale, max_safe_density), 1.5, pixel_density);
	vec2 q_raw = floor(base_coord * eff_density) / eff_density;
	float crisp_w = 1.0 - smoothstep(18.0, 54.0, cam_dist);
	vec2 q_coord = mix(base_coord, q_raw, crisp_w);

	// Reconstruct true vertical water depth from opaque scene depth buffer
	float raw_depth = texture(depth_tex, SCREEN_UV).r;
	float water_depth = 3.6;
	if (raw_depth > 0.00001) {
		vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth);
		vec4 view_p = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
		view_p.xyz /= max(abs(view_p.w), 0.0001) * sign(view_p.w);
		vec3 world_bed = (INV_VIEW_MATRIX * vec4(view_p.xyz, 1.0)).xyz;
		water_depth = clamp(v_world_pos.y - world_bed.y, 0.0, 20.0);
	}

	float ripple = 0.0;
	float edge_foam = 0.0;
	vec2 n_grad = vec2(0.0);
	vec2 fdir = normalize(flow_dir + vec2(0.0001));

	if (radial_mode) {
		vec2 q_uv = mix(UV, floor(UV * eff_density) / eff_density, crisp_w);
		vec2 d_uv = q_uv - vec2(0.5);
		float r = length(d_uv) * 2.0;
		float n_r = noise2(q_coord * 1.9 + vec2(t * 0.4, -t * 0.5));
		float ring = 0.5 + 0.5 * sin(r * 16.0 - t * 4.2 + n_r * 2.6);
		ripple = ring * 0.65 + n_r * 0.35;
		float center_splash = 1.0 - smoothstep(0.10, 0.28, r);
		float rim_foam = smoothstep(1.0 - foam_edge_width, 0.98, r);
		edge_foam = clamp(max(center_splash * 0.82, rim_foam * 0.85), 0.0, 1.0);
		n_grad = normalize(d_uv + vec2(0.0001)) * cos(r * 16.0 - t * 4.2) * 0.14;
		fdir = vec2(0.0, 1.0);
	} else {
		vec2 p1 = q_coord * 1.35 - fdir * t * 1.05;
		vec2 p2 = q_coord * 2.65 + vec2(-fdir.y, fdir.x) * t * 0.45 - fdir * t * 0.72;
		float n1 = noise2(p1);
		float n2 = noise2(p2);
		ripple = n1 * 0.58 + n2 * 0.42;

		float depth_rim = 1.0 - smoothstep(0.04, max(0.08, foam_depth), water_depth);
		float foam_noise = 0.52 + 0.48 * n2;
		edge_foam = clamp(depth_rim * foam_noise, 0.0, 1.0);
		n_grad = vec2(n1 - 0.5, n2 - 0.5) * mix(0.12, 0.22, crisp_w);
	}

	// Real depth-based emerald absorption with smooth distant transition
	float depth_t = clamp((water_depth + (ripple - 0.5) * 0.35) / 2.8, 0.0, 1.0);
	float q_depth = mix(depth_t, floor(depth_t * 5.0 + 0.5) / 5.0, crisp_w);
	vec3 col = mix(shallow_color, mid_color, smoothstep(0.0, 0.44, q_depth));
	col = mix(col, deep_color, smoothstep(0.42, 0.96, q_depth));

	// Anti-aliased emerald wave crests (crisp near camera, silky smooth afar)
	float band_aa = mix(0.14, 0.02, crisp_w);
	float wave_band = smoothstep(0.62 - band_aa, 0.62 + band_aa, ripple);
	col *= mix(0.93, mix(1.08, 1.20, crisp_w), wave_band);

	vec3 wn = normalize(vec3(n_grad.x, 1.0, n_grad.y));
	vec3 view_n = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	NORMAL = view_n;

	// Fresnel twilight-gold / sky reflection
	float fres = pow(max(0.0001, 1.0 - clamp(dot(view_n, VIEW), 0.0, 1.0)), 3.5);
	vec3 refl_col = mix(sky_reflect_color, sun_glint_color, 0.30);
	col = mix(col, refl_col, clamp(fres * 0.48, 0.0, 0.52));

	// Smooth, temporally coherent golden specular wave ribbons (NO random white hash dots!)
	vec3 sun_to_surface = normalize(sun_dir_world);
	vec3 view_world = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 half_w = normalize(-sun_to_surface + view_world);
	float spec_streak = pow(max(dot(wn, half_w), 0.0), 36.0);
	float spec_core = smoothstep(0.14, 0.58, spec_streak);
	float ribbon_wave = noise2(q_coord * 1.45 - fdir * t * 0.95 + vec2(t * 0.25, -t * 0.18));
	float ribbon_mask = smoothstep(0.54, 0.78, ripple * 0.60 + ribbon_wave * 0.40) * spec_core;
	float glint_dist_fade = 1.0 - smoothstep(28.0, 75.0, cam_dist);
	float glint_mask = clamp(ribbon_mask * glint_dist_fade, 0.0, 1.0);
	col = mix(col, sun_glint_color, glint_mask * 0.72);

	// Contact foam along shallow banks, piers & fountain edges
	float foam_aa = mix(0.12, 0.02, crisp_w);
	float foam_step = smoothstep(0.46 - foam_aa, 0.46 + foam_aa, edge_foam);
	col = mix(col, foam_color, foam_step * 0.90);

	float shallow_fade = smoothstep(0.01, 0.55, water_depth);
	ALBEDO = col;
	ALPHA = clamp(mix(water_alpha * 0.80, water_alpha, shallow_fade) + foam_step * 0.14, 0.0, 1.0);
	ROUGHNESS = mix(0.16, 0.52, foam_step);
	METALLIC = 0.03;
	SPECULAR = 0.50;
	EMISSION = sun_glint_color * (glint_mask * 0.14) + foam_color * (foam_step * 0.03);
}
