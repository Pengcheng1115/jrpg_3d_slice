shader_type spatial;
render_mode cull_front, unshaded, depth_draw_opaque;

// Round 24 Hero Inverted-Hull Outline Next-Pass Shader
// Warm dark espresso ink (#2A1C16), 0.0065m softened base width for crisp 0.02m hair tufts
// with smooth TANGENT corner extrusion and view-ray depth bias.

uniform vec4 outline_color : source_color = vec4(0.1647, 0.1098, 0.0863, 1.0); // #2A1C16
uniform float outline_width : hint_range(0.0, 0.03) = 0.0065;
uniform float distance_ref : hint_range(1.5, 20.0) = 5.5;
uniform float depth_bias : hint_range(0.0, 0.05) = 0.014;

void vertex() {
	vec3 extrude_n = NORMAL;
	// If build_aren_v02_r24.py baked smoothed corner normals into TANGENT, they share the NORMAL hemisphere.
	if (length(TANGENT) > 0.5) {
		vec3 tn = normalize(TANGENT);
		if (dot(tn, NORMAL) > 0.35) {
			extrude_n = tn;
		}
	}

	vec4 view_pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float cam_dist = length(view_pos.xyz);
	float dist_scale = clamp(cam_dist / max(distance_ref, 1.0), 0.48, 1.12);
	VERTEX += extrude_n * (outline_width * dist_scale);

	vec4 out_view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	out_view.xyz += normalize(out_view.xyz) * (depth_bias * dist_scale);
	POSITION = PROJECTION_MATRIX * out_view;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
