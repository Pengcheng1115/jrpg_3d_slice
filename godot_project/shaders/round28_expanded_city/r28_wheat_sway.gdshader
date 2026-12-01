shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

uniform float u_anim_time = -1.0;
uniform float u_wind_freq = 2.15;
uniform float u_gust_amp = 0.16;
uniform vec3 u_root_color : source_color = vec3(0.20, 0.12, 0.025);
uniform vec3 u_mid_color : source_color = vec3(0.46, 0.27, 0.045);
uniform vec3 u_tip_color : source_color = vec3(0.67, 0.42, 0.088);

void vertex() {
	float t = (u_anim_time >= 0.0) ? u_anim_time : TIME;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float top_w = 1.0 - UV.y;
	float gust = sin(t * u_wind_freq + wp.x * 0.26 + wp.z * 0.20) * u_gust_amp
		+ cos(t * 3.45 - wp.x * 0.46) * 0.07;
	VERTEX.x += gust * top_w;
	VERTEX.z += gust * 0.45 * top_w;
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float tip = 1.0 - UV.y;
	float stalk = step(0.18, fract(UV.x * 4.0));
	vec3 col = mix(u_root_color, u_mid_color, smoothstep(0.0, 0.45, tip));
	col = mix(col, u_tip_color, smoothstep(0.45, 0.95, tip)) * mix(0.80, 1.00, stalk);
	ALBEDO = col;
	ROUGHNESS = 0.92;
	SPECULAR = 0.04;
	BACKLIGHT = col * 0.14;
}
