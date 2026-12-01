shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

// Stage 3 Harbor & Canyon River Water Shader
// Replaces voxel_water_r19's square checkerboard mosaic with smooth, richly tinted
// stylized JRPG teal-turquoise water, organic gentle ripples, and sunset specular shimmer.

group_uniforms water_palette;
uniform vec3 deep_water_color : source_color = vec3(0.114, 0.416, 0.502);     // #1D6A80
uniform vec3 mid_water_color : source_color = vec3(0.184, 0.643, 0.714);      // #2FA4B6
uniform vec3 shallow_ripple_color : source_color = vec3(0.494, 0.886, 0.918); // #7EE2EA
uniform vec3 sun_glint_color : source_color = vec3(1.000, 0.910, 0.720);      // #FFE8B8
uniform float time_flow_speed : hint_range(0.0, 2.0) = 0.35;

varying vec3 v_world_pos;

float wave_height(vec2 p, float t) {
	float w1 = sin(p.x * 0.42 + p.y * 0.28 + t * 1.15);
	float w2 = cos(p.x * 0.78 - p.y * 0.64 - t * 0.92);
	float w3 = sin(p.x * 1.55 + p.y * 1.35 + t * 1.40) * 0.45;
	float w4 = cos((p.x - p.y) * 2.25 + t * 1.65) * 0.25;
	return (w1 + w2 + w3 + w4) * 0.34 + 0.5;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME * time_flow_speed;
	vec2 wp = v_world_pos.xz;
	float h = wave_height(wp, t);
	float hx = wave_height(wp + vec2(0.18, 0.0), t);
	float hz = wave_height(wp + vec2(0.0, 0.18), t);

	// Distance-friendly organic depth shift: deeper cool teal in open canyon, brighter turquoise near waterfall/quays
	float wf_dist = length(wp - vec2(16.0, 8.8));
	float harbor_bright = exp(-pow(wf_dist / 16.0, 2.0));
	float bridge_shade = smoothstep(-28.0, 18.0, wp.x) * smoothstep(-24.0, 26.0, wp.y);

	vec3 base_col = mix(deep_water_color, mid_water_color, clamp(0.32 + harbor_bright * 0.46 + bridge_shade * 0.18, 0.0, 1.0));
	float ripple_band = smoothstep(0.58, 0.86, h);
	vec3 col = mix(base_col, shallow_ripple_color, ripple_band * (0.24 + harbor_bright * 0.22));

	// Warm sunset specular sparkle along wave crests facing SW sun
	vec3 wn = normalize(vec3((h - hx) * 1.35, 1.0, (h - hz) * 1.35));
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 sun_dir = normalize(vec3(-0.62, 0.48, 0.62));
	vec3 half_vec = normalize(view_dir + sun_dir);
	float spec = pow(max(dot(wn, half_vec), 0.0), 42.0);
	col += sun_glint_color * spec * 0.38;

	ALBEDO = clamp(col, vec3(0.04), vec3(0.95));
	ROUGHNESS = 0.22;
	METALLIC = 0.06;
	SPECULAR = 0.55;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
