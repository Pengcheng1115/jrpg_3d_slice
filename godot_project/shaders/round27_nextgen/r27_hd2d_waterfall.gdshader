shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

// Round 27 Next-Gen Lacy Jade & White Waterfall Shader
// - Dual-layer fast downward-scrolling lacy foam streaks driven by u_anim_time
// - Solid jade-and-foam core with frothy top crest, bottom plunge spray & lacy edges

uniform float flow_speed : hint_range(0.1, 5.0) = 1.45;
uniform float pixel_density : hint_range(8.0, 64.0) = 26.0;
uniform vec3 jade_deep : source_color = vec3(0.082, 0.345, 0.365);
uniform vec3 jade_mid : source_color = vec3(0.220, 0.560, 0.530);
uniform vec3 foam_white : source_color = vec3(0.94, 0.98, 0.98);
uniform vec3 sun_sheen : source_color = vec3(1.00, 0.88, 0.64);
uniform float u_anim_time = -1.0;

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

void fragment() {
	float t = anim_t() * flow_speed;
	vec2 q_uv = floor(UV * vec2(pixel_density, pixel_density * 2.4)) / vec2(pixel_density, pixel_density * 2.4);

	// Dual-layer vertically stretched scrolling water ribbons
	float s1 = noise2(vec2(q_uv.x * 13.0, q_uv.y * 3.8 - t * 2.6));
	float s2 = noise2(vec2(q_uv.x * 23.0 + 4.2, q_uv.y * 5.6 - t * 3.8));
	float stream = s1 * 0.56 + s2 * 0.44;

	float edge_dist = abs(UV.x - 0.5) * 2.0;
	float top_crest = 1.0 - smoothstep(0.02, 0.16, UV.y);
	float bot_spray = smoothstep(0.78, 0.98, UV.y);
	float edge_foam = smoothstep(0.58, 0.92, edge_dist);

	float foam_signal = clamp(stream * 0.88 + top_crest * 0.62 + bot_spray * 0.55 + edge_foam * 0.42, 0.0, 1.2);
	float foam_band = step(0.56, foam_signal);
	float high_crest = step(0.76, foam_signal);

	vec3 col = mix(jade_deep, jade_mid, step(0.36, stream));
	col = mix(col, mix(jade_mid, foam_white, 0.62), foam_band * 0.80);
	col = mix(col, foam_white, high_crest);
	col = mix(col, mix(col, sun_sheen, 0.30), (1.0 - UV.y) * 0.35 * high_crest);

	float side_lacy = 1.0 - smoothstep(0.68, 1.0, edge_dist + (0.5 - stream) * 0.24);
	float spray_fade = 1.0 - smoothstep(0.90, 1.0, UV.y) * (1.0 - high_crest) * 0.45;
	float alpha = clamp(mix(0.68, 0.96, max(foam_band, 0.45)) * side_lacy * spray_fade, 0.0, 1.0);

	ALBEDO = col;
	ALPHA = alpha;
	ROUGHNESS = mix(0.24, 0.58, high_crest);
	METALLIC = 0.0;
	SPECULAR = 0.46;
	EMISSION = mix(foam_white, sun_sheen, 0.35) * (high_crest * 0.14);
}
