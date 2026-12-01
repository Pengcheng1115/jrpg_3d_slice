shader_type spatial;
render_mode cull_front, unshaded, depth_draw_opaque;

// Round 3 Tuned Inverted-Hull Outline Shader
// Color locked to #2A1E1B (Warm Umber Ink); widths tuned to 0.0032m (chars), 0.007m (props), and 0.010m (buildings)

uniform vec4 outline_color : source_color = vec4(0.1647, 0.1176, 0.1059, 1.0); // #2A1E1B
uniform float outline_width : hint_range(0.0, 0.05) = 0.0032;
uniform bool use_vertex_color_normals = false;
uniform float distance_ref : hint_range(2.0, 30.0) = 9.0;
uniform float depth_bias : hint_range(0.0, 0.05) = 0.014;

uniform float dissolve_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 dissolve_edge_color : source_color = vec4(1.0, 0.62, 0.18, 1.0);
uniform float dissolve_scale : hint_range(0.5, 24.0) = 5.5;

varying vec3 v_dissolve_pos;

float hash31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float value_noise_3d(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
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
	float nxy0 = mix(nx00, nx10, f.y);
	float nxy1 = mix(nx01, nx11, f.y);
	return mix(nxy0, nxy1, f.z);
}

void vertex() {
	v_dissolve_pos = VERTEX;
	vec3 extrude_normal = NORMAL;
	if (use_vertex_color_normals && COLOR.a > 0.1) {
		vec3 decoded = COLOR.rgb * 2.0 - 1.0;
		float len_d = length(decoded);
		if (len_d > 0.25) {
			extrude_normal = decoded / len_d;
		}
	}

	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float cam_dist = length(view_pos.xyz);
	float dist_scale = clamp(distance_ref / max(cam_dist, 2.5), 0.45, 1.12);
	VERTEX += extrude_normal * (outline_width * dist_scale);

	// Push inverted-hull slightly away from camera along view ray so shallow facial creases
	// (recessed mouths/nose overhangs) never draw a dark strip across the front face.
	vec4 out_view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float push = depth_bias * dist_scale;
	out_view.xyz += normalize(out_view.xyz) * push;
	POSITION = PROJECTION_MATRIX * out_view;
}

void fragment() {
	if (dissolve_amount > 0.001) {
		float n1 = value_noise_3d(v_dissolve_pos * dissolve_scale);
		float n2 = value_noise_3d(v_dissolve_pos * (dissolve_scale * 2.13) + vec3(7.3, 1.9, 4.1));
		float n = n1 * 0.68 + n2 * 0.32;
		float pattern = clamp(n * 0.84 + clamp((1.6 - v_dissolve_pos.y) * 0.08, 0.0, 0.16), 0.0, 1.0);
		float thresh = mix(-0.08, 1.08, dissolve_amount);
		if (pattern < thresh) {
			discard;
		}
		float edge_band = 1.0 - smoothstep(thresh, thresh + 0.085, pattern);
		ALBEDO = mix(outline_color.rgb, dissolve_edge_color.rgb * 1.9, edge_band);
	} else {
		ALBEDO = outline_color.rgb;
	}
}
