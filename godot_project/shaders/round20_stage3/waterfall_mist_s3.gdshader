shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

// Stage 3C Soft Feathered Waterfall Mist, Foam Spray & Plunge Basin Ripples
// Softens rectangular cascade edges and eliminates blocky splash cubes around 0m waterfall basin.

group_uniforms mist_palette;
uniform vec3 aqua_mist_color : source_color = vec3(0.460, 0.865, 0.915);
uniform vec3 foam_white_color : source_color = vec3(0.945, 0.990, 0.996);
uniform float flow_speed : hint_range(0.0, 3.0) = 1.15;
uniform float mist_opacity : hint_range(0.1, 1.0) = 0.78;

varying vec3 v_world_pos;
varying vec3 v_vert_col;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 34.45);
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
	v_vert_col = COLOR.rgb;
}

void fragment() {
	vec2 centered = UV * 2.0 - vec2(1.0);
	float radial = length(centered);
	float edge_fade = 1.0 - smoothstep(0.32, 0.98, radial);

	float n1 = noise2(vec2(UV.x * 5.0 + v_world_pos.x * 0.2, UV.y * 4.5 + TIME * flow_speed));
	float n2 = noise2(vec2(UV.x * 9.0 - v_world_pos.z * 0.3, UV.y * 8.0 + TIME * flow_speed * 1.4));
	float wisp = smoothstep(0.24, 0.82, n1 * 0.6 + n2 * 0.4);

	vec3 col = mix(aqua_mist_color, foam_white_color, clamp(wisp * 0.85 + 0.15, 0.0, 1.0));
	col *= mix(vec3(1.0), v_vert_col, 0.25);

	ALBEDO = clamp(col, vec3(0.2), vec3(0.98));
	ALPHA = clamp(edge_fade * (0.35 + wisp * 0.65) * mist_opacity, 0.0, 0.92);
	ROUGHNESS = 0.72;
	EMISSION = col * 0.10;
}
