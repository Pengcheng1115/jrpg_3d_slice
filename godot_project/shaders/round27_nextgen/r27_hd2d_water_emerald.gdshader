shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

// Round 27 Next-Gen Emerald Canyon Water Shader (Octopath II / S3 Look)
// - Reads hardware depth buffer via INV_PROJECTION_MATRIX for real water depth absorption
// - Deep emerald palette: shallow #2D7B72 -> mid #145056 -> deep #07232C
// - Dual-layer pixel-quantized ripples (pixel_density = 20.0)
// - Golden-hour sun specular streaks + crisp golden pixel glints (#FFE298)
// - Automatic white pixel contact foam where water_depth < foam_depth (0.42m) or at mesh edges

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
	vec2 base_coord = world_space_pixels ? v_world_pos.xz : (UV * 4.0);
	vec2 q_coord = floor(base_coord * pixel_density) / pixel_density;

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

	if (radial_mode) {
		vec2 d_uv = (floor(UV * pixel_density) / pixel_density) - vec2(0.5);
		float r = length(d_uv) * 2.0;
		float n_r = noise2(q_coord * 1.9 + vec2(t * 0.4, -t * 0.5));
		float ring = 0.5 + 0.5 * sin(r * 16.0 - t * 4.2 + n_r * 2.6);
		ripple = ring * 0.65 + n_r * 0.35;
		float center_splash = 1.0 - smoothstep(0.10, 0.28, r);
		float rim_foam = smoothstep(1.0 - foam_edge_width, 0.98, r);
		edge_foam = clamp(max(center_splash * 0.82, rim_foam * 0.85), 0.0, 1.0);
		n_grad = normalize(d_uv + vec2(0.0001)) * cos(r * 16.0 - t * 4.2) * 0.16;
	} else {
		vec2 fdir = normalize(flow_dir + vec2(0.0001));
		vec2 p1 = q_coord * 1.35 - fdir * t * 1.05;
		vec2 p2 = q_coord * 2.65 + vec2(-fdir.y, fdir.x) * t * 0.45 - fdir * t * 0.72;
		float n1 = noise2(p1);
		float n2 = noise2(p2);
		ripple = n1 * 0.58 + n2 * 0.42;

		float depth_rim = 1.0 - smoothstep(0.04, max(0.08, foam_depth), water_depth);
		float foam_noise = 0.52 + 0.48 * n2;
		edge_foam = clamp(depth_rim * foam_noise, 0.0, 1.0);
		n_grad = vec2(n1 - 0.5, n2 - 0.5) * 0.24;
	}

	// Real depth-based emerald absorption + crisp pixel-quantized ripple bands
	float depth_t = clamp((water_depth + (ripple - 0.5) * 0.35) / 2.8, 0.0, 1.0);
	float q_depth = floor(depth_t * 5.0 + 0.5) / 5.0;
	vec3 col = mix(shallow_color, mid_color, smoothstep(0.0, 0.44, q_depth));
	col = mix(col, deep_color, smoothstep(0.42, 0.96, q_depth));

	// Subtle quantized emerald wave crests
	float wave_band = step(0.62, ripple);
	col *= mix(0.92, 1.24, wave_band);

	vec3 wn = normalize(vec3(n_grad.x, 1.0, n_grad.y));
	vec3 view_n = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	NORMAL = view_n;

	// Fresnel twilight-gold / sky reflection
	float fres = pow(max(0.0001, 1.0 - clamp(dot(view_n, VIEW), 0.0, 1.0)), 3.5);
	vec3 refl_col = mix(sky_reflect_color, sun_glint_color, 0.34);
	col = mix(col, refl_col, clamp(fres * 0.52, 0.0, 0.58));

	// Directional golden-hour sun specular streaks + crisp golden pixel glints (#FFE298)
	vec3 sun_to_surface = normalize(sun_dir_world);
	vec3 view_world = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 half_w = normalize(-sun_to_surface + view_world);
	float spec_streak = pow(max(dot(wn, half_w), 0.0), 42.0);
	float streak_band = step(0.48, ripple + spec_streak * 1.15) * step(0.18, spec_streak);
	float glint_cell = hash21(floor(q_coord * pixel_density * 0.65) + floor(vec2(t * 2.8, -t * 2.1)));
	float glint_mask = clamp(max(step(0.945, glint_cell) * step(0.56, ripple), streak_band * 0.72), 0.0, 1.0);
	col = mix(col, sun_glint_color, glint_mask * 0.88);

	// Automatic crisp white contact foam along shallow banks, piers & mesh edges
	float foam_step = step(0.46, edge_foam);
	col = mix(col, foam_color, foam_step * 0.92);

	float shallow_fade = smoothstep(0.01, 0.55, water_depth);
	ALBEDO = col;
	ALPHA = clamp(mix(water_alpha * 0.80, water_alpha, shallow_fade) + foam_step * 0.14, 0.0, 1.0);
	ROUGHNESS = mix(0.14, 0.52, foam_step);
	METALLIC = 0.04;
	SPECULAR = 0.58;
	EMISSION = sun_glint_color * (glint_mask * 0.42) + foam_color * (foam_step * 0.06);
}
