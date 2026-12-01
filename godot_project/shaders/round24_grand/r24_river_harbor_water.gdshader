shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// Round 24 Living River & Harbor Water Shader
// Features:
//  - Smooth current ripples & multi-octave vertex/normal waves (via u_anim_time or TIME)
//  - Sparkling warm golden-hour sun wave glints
//  - Crisp animated shoreline white foam hugging wharves, bridge abutments/piers,
//    cliff bases, shoreline boulders, moored boats, waterfall plunge (22, 14.8),
//    and spinning waterwheel millrace (-29.8, 19.5)

group_uniforms harbor_water_palette;
uniform vec3 deep_water_color : source_color = vec3(0.092, 0.365, 0.460);     // #175D75
uniform vec3 mid_water_color : source_color = vec3(0.165, 0.620, 0.700);      // #2A9EB3
uniform vec3 shallow_ripple_color : source_color = vec3(0.451, 0.875, 0.914); // #73DFE9
uniform vec3 foam_crest_color : source_color = vec3(0.945, 0.992, 1.000);     // #F1FDFF
uniform vec3 sun_glint_color : source_color = vec3(1.000, 0.885, 0.640);      // #FFE2A3
uniform float time_flow_speed : hint_range(0.0, 2.5) = 0.56;
uniform float u_anim_time = -1.0;

group_uniforms landmarks;
uniform vec2 waterfall_plunge_xz = vec2(22.0, 14.8);
uniform vec2 waterwheel_xz = vec2(-29.8, 19.5);
uniform vec2 harbor_center_xz = vec2(-10.0, 35.0);

varying vec3 v_world_pos;

float anim_t() {
	return ((u_anim_time >= 0.0) ? u_anim_time : TIME) * time_flow_speed;
}

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 43.21);
	return fract(p.x * p.y);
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

float sd_box2(vec2 p, vec2 c, vec2 h) {
	vec2 d = abs(p - c) - h;
	return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0);
}

float sd_obb2(vec2 p, vec2 c, vec2 h, float yaw_rad) {
	float cs = cos(yaw_rad);
	float sn = sin(yaw_rad);
	vec2 q = p - c;
	vec2 lp = vec2(cs * q.x - sn * q.y, sn * q.x + cs * q.y);
	vec2 d = abs(lp) - h;
	return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0);
}

float shore_signed_dist(vec2 p) {
	// WestWharfMain [-59..-28, 25..44] & WestWharfMillTerrace [-59..-31, 14..25]
	float d = sd_box2(p, vec2(-43.5, 34.5), vec2(15.5, 9.5));
	d = min(d, sd_box2(p, vec2(-45.0, 19.5), vec2(14.0, 5.5)));

	// EastQuayMainPlaza [-14..20, 22.5..45.5] & EastQuayWaterfrontSE [20..39, 20..32]
	d = min(d, sd_box2(p, vec2(3.0, 34.0), vec2(17.0, 11.5)));
	d = min(d, sd_box2(p, vec2(29.5, 26.0), vec2(9.5, 6.0)));

	// 0m Arch Bridge abutments (-28.4, 35.0) & (-13.6, 35.0)
	d = min(d, sd_box2(p, vec2(-28.4, 35.0), vec2(0.75, 2.55)));
	d = min(d, sd_box2(p, vec2(-13.6, 35.0), vec2(0.75, 2.55)));

	// Causeway0mElev & ElevHall0m [30.2..37.8, 9.8..20.5]
	d = min(d, sd_box2(p, vec2(34.0, 15.15), vec2(3.8, 5.35)));

	// SouthCliffTerrace lower rock ledges & waterfall flanking piers
	d = min(d, sd_box2(p, vec2(-4.0, 16.5), vec2(21.5, 3.2)));
	d = min(d, sd_box2(p, vec2(17.8, 18.7), vec2(0.85, 3.2)));
	d = min(d, sd_box2(p, vec2(26.2, 18.7), vec2(0.85, 3.2)));

	// 7-Arch Bridge river piers spanning (-64, 14) -> (-32.5, -10)
	vec2 b0 = vec2(-64.0, 14.0);
	vec2 b1 = vec2(-32.5, -10.0);
	float byaw = atan(-(b1.y - b0.y), b1.x - b0.x);
	for (int i = 0; i <= 5; i++) {
		vec2 pier_p = mix(b0, b1, float(i) / 7.0);
		d = min(d, sd_obb2(p, pier_p, vec2(0.95, 4.1), byaw));
	}

	// Shoreline boulders & East/West cliff crags
	d = min(d, sd_obb2(p, vec2(-64.5, 32.0), vec2(3.8, 6.0), 0.31));
	d = min(d, sd_obb2(p, vec2(-63.0, 16.5), vec2(4.2, 5.2), -0.24));
	d = min(d, sd_obb2(p, vec2(44.5, 24.5), vec2(4.7, 6.2), -0.38));
	d = min(d, sd_obb2(p, vec2(43.0, 12.0), vec2(5.5, 5.0), 0.21));

	// 3 Moored Sailboats hull waterline
	d = min(d, sd_obb2(p, vec2(-24.0, 51.5), vec2(1.3, 2.9), -0.42));
	d = min(d, sd_obb2(p, vec2(-4.5, 53.8), vec2(1.4, 3.2), 0.24));
	d = min(d, sd_obb2(p, vec2(26.5, 41.5), vec2(1.2, 2.8), 0.56));
	return d;
}

float wave_height(vec2 p, float t) {
	// Primary current flowing North->South (+Z) down the canyon & millrace into the harbor
	vec2 fp = vec2(p.x - t * 0.45, p.y - t * 2.45);
	float w1 = sin(fp.x * 0.42 + fp.y * 0.34 + t * 1.25);
	float w2 = cos(fp.x * 0.86 - fp.y * 0.72 - t * 1.05);
	float w3 = sin(p.x * 1.58 - p.y * 1.42 + t * 1.62) * 0.48;
	float w4 = cos((fp.x * 0.78 + fp.y * 0.66) * 2.35 + t * 1.90) * 0.30;
	float w5 = sin((p.x * 0.64 - p.y * 0.82) * 3.45 - t * 1.45) * 0.22;
	float fine = (noise2(fp * 0.62 + vec2(t * 0.5, -t * 1.2)) - 0.5) * 0.95;
	return (w1 + w2 + w3 + w4 + w5 + fine) * 0.24 + 0.5;
}

void vertex() {
	float t = anim_t();
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float dist_far = 1.0 - smoothstep(65.0, 155.0, length(wp.xz - harbor_center_xz));
	float gentle_swell = (sin(wp.x * 0.32 + t * 1.6) + cos(wp.z * 0.28 - t * 1.9)) * 0.022 * dist_far;
	VERTEX.y += gentle_swell;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = anim_t();
	vec2 wp = v_world_pos.xz;
	float h = wave_height(wp, t);
	float hx = wave_height(wp + vec2(0.18, 0.0), t);
	float hz = wave_height(wp + vec2(0.0, 0.18), t);

	// 1. Waterfall plunge pool (22.0, 14.8) radial turbulent rings
	float wf_dist = length(wp - waterfall_plunge_xz);
	float wf_glow = exp(-pow(wf_dist / 17.0, 2.0));
	float wf_n = noise2(wp * 0.95 + vec2(0.0, -t * 2.6));
	float wf_ring_wave = 0.5 + 0.5 * sin(wf_dist * 2.4 - t * 5.2 + wf_n * 2.6);
	float wf_core = smoothstep(3.4, 0.8, wf_dist);
	float wf_outer = smoothstep(5.6, 2.1, wf_dist) * smoothstep(0.32, 0.82, wf_ring_wave);
	float wf_foam = clamp(wf_core * 0.86 + wf_outer * 0.78, 0.0, 1.0);

	// 2. Spinning 16-blade waterwheel (-29.8, 19.5) + downstream millrace foam wake (+Z)
	vec2 ww_rel = wp - waterwheel_xz;
	float ww_dist = length(ww_rel);
	float millrace_wake = smoothstep(1.9, 0.4, abs(ww_rel.x))
		* smoothstep(-2.4, 0.5, ww_rel.y)
		* (1.0 - smoothstep(2.2, 8.2, ww_rel.y));
	float ww_chop = 0.5 + 0.5 * sin(ww_rel.y * 3.2 - t * 6.4 + wf_n * 2.2);
	float ww_foam = clamp(
		smoothstep(3.4, 1.1, ww_dist) * (0.45 + 0.55 * ww_chop)
		+ millrace_wake * smoothstep(0.30, 0.78, ww_chop) * 0.85,
		0.0, 1.0
	);

	// 3. Shoreline white foam (岸边白沫) hugging quays, piers, bridge abutments, boulders & cliff bases
	float sd = shore_signed_dist(wp);
	float shore_noise = noise2(wp * 1.15 + vec2(t * 0.35, -t * 0.48));
	float shore_lap = 0.5 + 0.5 * sin(sd * 5.2 - t * 3.4 + shore_noise * 3.4);
	float shore_inner = smoothstep(0.75, 0.0, sd) * (0.68 + 0.32 * shore_noise);
	float shore_ripple = smoothstep(1.85, 0.25, sd) * smoothstep(0.42, 0.86, shore_lap) * (0.55 + 0.45 * shore_noise);
	float shore_foam = clamp(max(shore_inner, shore_ripple * 0.88), 0.0, 0.94) * step(-0.25, sd);

	// 4. River canyon current streaks (flowing around 7-arch piers into harbor)
	float flow_noise = noise2(vec2(wp.x * 0.65, wp.y * 0.35 - t * 2.1));
	float current_streak = smoothstep(0.70, 0.92, h * 0.58 + flow_noise * 0.42) * smoothstep(0.4, 10.0, wf_dist);

	// Base water depth palette
	float harbor_bright = clamp(wf_glow * 0.52 + exp(-pow(length(wp - harbor_center_xz) / 30.0, 2.0)) * 0.44, 0.0, 1.0);
	vec3 base_col = mix(deep_water_color, mid_water_color, clamp(0.32 + harbor_bright * 0.58, 0.0, 1.0));
	float ripple_band = smoothstep(0.54, 0.85, h);
	vec3 col = mix(base_col, shallow_ripple_color, clamp(ripple_band * (0.28 + harbor_bright * 0.22) + current_streak * 0.22, 0.0, 0.62));

	float foam_mask = clamp(max(max(wf_foam, ww_foam), shore_foam) + current_streak * 0.10, 0.0, 0.94);
	col = mix(col, foam_crest_color, foam_mask);

	// 5. Crisp golden-hour specular wave glints & sky Fresnel reflection
	vec3 wn = normalize(vec3((h - hx) * 1.05, 1.0, (h - hz) * 1.05));
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 sun_dir = normalize(vec3(-0.66, 0.42, 0.62));
	vec3 half_vec = normalize(view_dir + sun_dir);
	float spec_broad = pow(max(dot(wn, half_vec), 0.0), 42.0);
	float spec_sparkle = pow(max(dot(wn, half_vec), 0.0), 140.0);
	float sparkle_gate = smoothstep(0.52, 0.84, noise2(wp * 2.4 + vec2(t * 1.4, -t * 1.8)));
	float fresnel = pow(1.0 - max(dot(wn, view_dir), 0.0), 4.0);

	col = mix(col, vec3(0.48, 0.72, 0.86), fresnel * 0.22 * (1.0 - foam_mask));
	col += sun_glint_color * (spec_broad * 0.16 + spec_sparkle * (0.55 + 0.75 * sparkle_gate)) * (1.0 - foam_mask * 0.75);

	// Blend far sea edge smoothly into canyon atmospheric mist before reaching the 265m horizon backdrop
	float far_dist = length(wp - vec2(-10.0, -8.0));
	float far_mist = smoothstep(140.0, 260.0, far_dist);
	col = mix(col, vec3(0.24, 0.46, 0.56), far_mist * 0.78);

	ALBEDO = clamp(col, vec3(0.04), vec3(0.98));
	ROUGHNESS = mix(mix(0.18, 0.58, foam_mask), 0.78, far_mist);
	METALLIC = 0.04;
	SPECULAR = mix(0.42, 0.18, foam_mask);
	EMISSION = sun_glint_color * (spec_sparkle * sparkle_gate * 0.18 * (1.0 - far_mist))
		+ foam_crest_color * (wf_foam * 0.06);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
