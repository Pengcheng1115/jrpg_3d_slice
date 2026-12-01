shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

// Round 28 Seamless Alpine Mountain & Coastal Headland Shader
// - Multi-scale procedural pixel-rock striations + stepped rocky strata noise (eliminates smooth clay look)
// - Rich dark-pine forest belt on lower slopes (Y < 32m, #2D4838)
// - Weathered warm-grey granite mid-cliffs (#645E58 / #827970)
// - Sunlit alpine snow / limestone crest streaks (Y > 56m)
// - Honors Blender crevice/valley vertex AO (COLOR.rgb)
// - Distance-based sky-horizon fog melting (#B0D0DC -> #E8D2B4) into golden-hour atmosphere
// - Strictly opaque Early-Z (NO ALPHA assignment!)

uniform vec3 pine_dark_color : source_color = vec3(0.118, 0.196, 0.157);      // #1E3228
uniform vec3 pine_forest_color : source_color = vec3(0.176, 0.282, 0.220);    // #2D4838
uniform vec3 pine_moss_color : source_color = vec3(0.239, 0.349, 0.247);      // #3D593F

uniform vec3 granite_dark_color : source_color = vec3(0.392, 0.369, 0.345);   // #645E58
uniform vec3 granite_light_color : source_color = vec3(0.510, 0.475, 0.439);  // #827970
uniform vec3 snow_crest_color : source_color = vec3(0.840, 0.818, 0.778);     // soft alpine ivory (non-clipping)
uniform vec3 limestone_streak_color : source_color = vec3(0.735, 0.708, 0.662); // #BBB4A9

uniform vec3 horizon_cool_mist : source_color = vec3(0.690, 0.816, 0.863);    // #B0D0DC
uniform vec3 horizon_warm_mist : source_color = vec3(0.910, 0.824, 0.706);    // #E8D2B4

uniform float rock_pixel_size : hint_range(0.4, 4.0) = 1.45;
uniform float strata_scale : hint_range(0.05, 0.6) = 0.16;
uniform float normal_perturbation : hint_range(0.0, 1.0) = 0.44;
uniform float ao_strength : hint_range(0.0, 1.0) = 0.86;
uniform float forest_max_y : hint_range(12.0, 48.0) = 32.0;
uniform float snow_min_y : hint_range(36.0, 80.0) = 56.0;
uniform float fog_start_dist : hint_range(120.0, 500.0) = 240.0;
uniform float fog_end_dist : hint_range(350.0, 1200.0) = 680.0;
uniform float max_horizon_fog : hint_range(0.0, 0.92) = 0.68;
uniform float rim_strength : hint_range(0.0, 0.6) = 0.12;
uniform vec3 sun_dir_world = vec3(0.62, -0.34, -0.71);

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

float ridged3(vec3 p) {
	float n = noise3(p);
	float r = 1.0 - abs(n * 2.0 - 1.0);
	return r * r;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_vert_col = COLOR;
}

void fragment() {
	vec3 wn = normalize(v_world_normal);

	// Multi-scale quantized pixel-rock coordinates (breaks up clay-like smoothness)
	vec3 q_pos = floor(v_world_pos / rock_pixel_size) * rock_pixel_size;
	vec3 q_fine = floor(v_world_pos / (rock_pixel_size * 0.45)) * (rock_pixel_size * 0.45);

	float n_macro = noise3(v_world_pos * 0.024);
	float n_mid = noise3(q_pos * 0.075 + vec3(13.7, 5.3, 19.1));
	float n_fine = noise3(q_fine * 0.24 + vec3(7.1, 21.3, 3.7));
	float r_crag = ridged3(q_pos * 0.055 + vec3(4.2, 9.7, 15.1));
	float r_fissure = ridged3(q_fine * 0.14 + vec3(2.9, 17.5, 8.3));

	// Stepped geological strata & diagonal rock striation bands
	float strata_coord = v_world_pos.y * strata_scale + (n_macro - 0.5) * 3.8 + (q_pos.x + q_pos.z) * 0.028;
	float strata_idx = floor(strata_coord);
	float strata_frac = fract(strata_coord);
	float strata_step = smoothstep(0.08, 0.24, strata_frac) * (1.0 - 0.35 * smoothstep(0.76, 0.96, strata_frac));
	float strata_tone = hash31(vec3(strata_idx, floor(n_mid * 4.0), 17.0));

	// Vertical / diagonal pixel-rock striations along cliff faces
	float striation = ridged3(vec3(q_fine.x * 0.19, q_fine.y * 0.065, q_fine.z * 0.19));
	float rock_val = clamp(
		n_mid * 0.34 + r_crag * 0.26 + strata_step * 0.22 + strata_tone * 0.10 + striation * 0.08,
		0.0,
		1.0
	);
	float rock_q = floor(rock_val * 5.0 + 0.5) / 5.0;
	vec3 rock_col = mix(granite_dark_color, granite_light_color, rock_q);
	rock_col *= mix(0.84, 1.14, n_fine * 0.65 + (1.0 - r_fissure) * 0.35);
	// Darken sharp geological strata undercuts
	float undercut = (1.0 - smoothstep(0.0, 0.18, strata_frac)) * (1.0 - abs(wn.y));
	rock_col *= mix(1.0, 0.72, undercut * 0.65);

	// 1. Rich Dark-Pine Forest Belt on Lower Slopes (Y < 32m, #2D4838)
	float forest_alt = 1.0 - smoothstep(forest_max_y - 10.0 + n_macro * 6.0, forest_max_y + n_mid * 4.0, v_world_pos.y);
	float forest_slope = smoothstep(0.28, 0.56, wn.y + (n_mid - 0.5) * 0.20);
	float forest_mask = clamp(forest_alt * forest_slope, 0.0, 1.0);
	float canopy_grain = floor((n_fine * 0.6 + r_fissure * 0.4) * 3.0 + 0.5) / 3.0;
	vec3 pine_col = mix(pine_dark_color, pine_forest_color, clamp(canopy_grain * 1.1, 0.0, 1.0));
	pine_col = mix(pine_col, pine_moss_color, smoothstep(0.62, 0.95, n_mid) * 0.45);
	vec3 col = mix(rock_col, pine_col, forest_mask);

	// 2. Sunlit Alpine Snow / Limestone Crest Streaks (Y > 56m)
	float snow_alt = smoothstep(snow_min_y - 6.0 + n_mid * 7.0, snow_min_y + 14.0 + n_macro * 6.0, v_world_pos.y);
	float snow_shelf = smoothstep(0.32, 0.66, wn.y + (r_crag - 0.35) * 0.26);
	float couloir_streak = smoothstep(0.56, 0.88, 1.0 - r_fissure) * smoothstep(snow_min_y - 8.0, snow_min_y + 6.0, v_world_pos.y);
	float snow_mask = clamp(max(snow_alt * snow_shelf, couloir_streak * 0.75), 0.0, 0.92);
	vec3 crest_col = mix(limestone_streak_color, snow_crest_color, smoothstep(0.35, 0.80, snow_alt));
	col = mix(col, crest_col, snow_mask);

	// 3. Honor Blender Crevice & Valley Baked Vertex AO (COLOR.rgb)
	col *= mix(vec3(1.0), v_vert_col.rgb, ao_strength);

	// Crisp crag & strata normal perturbation for chiaroscuro rock facets
	vec3 rock_n_pert = vec3(
		(n_fine - 0.5) * 0.75 + (striation - 0.5) * 0.45,
		(strata_step - 0.5) * 0.55 + (r_crag - 0.5) * 0.35,
		(n_mid - 0.5) * 0.75 + (r_fissure - 0.5) * 0.45
	) * normal_perturbation;
	vec3 world_n = normalize(wn + rock_n_pert * mix(1.0, 0.45, forest_mask));

	// 4. Distance-Based Sky-Horizon Fog Melting (#B0D0DC -> #E8D2B4)
	vec3 view_from_cam = v_world_pos - CAMERA_POSITION_WORLD;
	float cam_dist = length(view_from_cam);
	vec3 view_dir_xz = normalize(vec3(view_from_cam.x, 0.0, view_from_cam.z) + vec3(0.0001));
	vec3 sun_to_sky = normalize(vec3(-sun_dir_world.x, 0.0, -sun_dir_world.z) + vec3(0.0001));
	float sun_align = clamp(dot(view_dir_xz, sun_to_sky) * 0.5 + 0.5, 0.0, 1.0);

	float dist_fog = smoothstep(fog_start_dist, fog_end_dist, cam_dist);
	float base_veil = (1.0 - smoothstep(0.0, 34.0, v_world_pos.y)) * smoothstep(160.0, 360.0, cam_dist);
	float fog_mix = clamp(max(dist_fog * max_horizon_fog, base_veil * 0.58), 0.0, 0.82);

	vec3 mist_col = mix(horizon_cool_mist, horizon_warm_mist, pow(sun_align, 1.45) * 0.78 + base_veil * 0.18);
	col = mix(col, mist_col, fog_mix);

	ALBEDO = col;
	ROUGHNESS = mix(0.92, 0.78, snow_mask * (1.0 - fog_mix));
	METALLIC = 0.0;
	SPECULAR = mix(0.22, 0.06, fog_mix);
	NORMAL = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);

	float sun_face = smoothstep(0.30, 0.88, clamp(dot(world_n, normalize(-sun_dir_world)) * 0.5 + 0.5, 0.0, 1.0));
	RIM = rim_strength * sun_face * (1.0 - fog_mix * 0.7);
	RIM_TINT = 0.65;
	BACKLIGHT = col * 0.08;
	// Gentle sky-scattered atmospheric luminance in distant mist without blowing out into fog
	EMISSION = mist_col * (fog_mix * 0.18);
}
