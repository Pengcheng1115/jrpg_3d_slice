shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, blend_mix;

// Round 38 Occluded Character Rim Silhouette Shader (Reverse-Z Safe in Godot 4.7.2 Forward+)
// - Uses identical foot-anchored tilted billboard vertex() math as r38_hd2d_sprite.gdshader.
// - Reconstructs linear opaque scene depth via INV_PROJECTION_MATRIX and draws a tasteful
//   translucent fill + crisp 1.6px inner rim ONLY where solid geometry (walls/towers/houses)
//   occludes the character (frag_dist > scene_dist + depth_bias_m), keeping buildings 100% solid.

uniform sampler2D sprite_tex : source_color, filter_nearest, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;

uniform int hframes = 8;
uniform int vframes = 4;
uniform int frame_col = 0;
uniform int frame_row = 0;
uniform bool flip_h = false;
uniform bool billboard_y = true;
uniform float tilt_back_rad : hint_range(0.0, 0.45) = 0.0;
uniform float hit_shake_x : hint_range(-0.35, 0.35) = 0.0;
uniform float action_lean : hint_range(-0.6, 0.6) = 0.0;
uniform float action_squash : hint_range(0.7, 1.35) = 1.0;

uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.5;
uniform vec4 fill_color : source_color = vec4(0.32, 0.84, 1.0, 0.38);
uniform vec4 rim_color : source_color = vec4(1.0, 0.90, 0.52, 0.88);
uniform float depth_bias_m : hint_range(0.05, 2.5) = 1.25;

void vertex() {
	float sy_act = clamp(action_squash, 0.97, 1.03);
	float sx_act = clamp(1.0 / sqrt(sy_act), 0.985, 1.016);
	float lean_c = clamp(action_lean, -0.04, 0.04);
	float shake_c = clamp(hit_shake_x, -0.35, 0.35);

	float foot_factor = clamp(1.0 - UV.y, 0.0, 1.0);
	float uv_span = abs(0.5 - UV.y);
	float quad_h = (uv_span > 0.01) ? (abs(VERTEX.y) / uv_span) : (abs(VERTEX.y) * 2.0);

	VERTEX.x = VERTEX.x * sx_act + lean_c * quad_h * foot_factor + shake_c;
	VERTEX.y += (sy_act - 1.0) * quad_h * foot_factor;

	if (billboard_y) {
		float t_tilt = clamp(tilt_back_rad, 0.0, 0.45);
		vec3 cam_pos = INV_VIEW_MATRIX[3].xyz;
		vec3 obj_pos = MODEL_MATRIX[3].xyz;
		vec3 to_cam = cam_pos - obj_pos;
		to_cam.y = 0.0;
		if (dot(to_cam, to_cam) < 0.0001) {
			to_cam = vec3(0.0, 0.0, 1.0);
		} else {
			to_cam = normalize(to_cam);
		}
		vec3 world_up = vec3(0.0, 1.0, 0.0);
		vec3 right = normalize(cross(world_up, to_cam));

		vec3 tilted_up = normalize(vec3(0.0, cos(t_tilt), 0.0) - to_cam * sin(t_tilt));
		vec3 tilted_fwd = normalize(cross(right, tilted_up));

		float sx = length(MODEL_MATRIX[0].xyz);
		float sy = length(MODEL_MATRIX[1].xyz);
		float sz = length(MODEL_MATRIX[2].xyz);

		float half_h = quad_h * 0.5;
		vec3 foot_world = obj_pos - vec3(0.0, half_h * sy, 0.0);
		VERTEX.y += half_h;

		mat4 bb_model = mat4(
			vec4(right * sx, 0.0),
			vec4(tilted_up * sy, 0.0),
			vec4(tilted_fwd * sz, 0.0),
			vec4(foot_world, 1.0)
		);
		MODELVIEW_MATRIX = VIEW_MATRIX * bb_model;
	}
}

float _sample_cell_alpha(vec2 cell_coord, vec2 frame_origin, vec2 grid_dims, vec2 inset) {
	if (cell_coord.x < 0.0 || cell_coord.x > 1.0 || cell_coord.y < 0.0 || cell_coord.y > 1.0) {
		return 0.0;
	}
	vec2 clamped_c = clamp(cell_coord, inset, vec2(1.0) - inset);
	vec2 atlas_uv = (frame_origin + clamped_c) / grid_dims;
	return textureLod(sprite_tex, atlas_uv, 0.0).a;
}

void fragment() {
	float hf = float(max(hframes, 1));
	float vf = float(max(vframes, 1));
	vec2 grid_dims = vec2(hf, vf);
	vec2 frame_origin = vec2(float(frame_col), float(frame_row));

	vec2 cell_uv = UV;
	if (flip_h) {
		cell_uv.x = 1.0 - cell_uv.x;
	}

	vec2 tex_px = vec2(textureSize(sprite_tex, 0));
	vec2 cell_px = max(tex_px / grid_dims, vec2(1.0));
	vec2 inset = vec2(0.12) / cell_px;
	vec2 clamped_uv = clamp(cell_uv, inset, vec2(1.0) - inset);

	vec2 uv = (frame_origin + clamped_uv) / grid_dims;
	float tex_a = textureLod(sprite_tex, uv, 0.0).a;
	if (tex_a < alpha_scissor) {
		discard;
	}

	// Reconstruct linear scene depth safely under Godot 4.7.2 Forward+ Reverse-Z
	float raw_d = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	if (raw_d <= 0.000001) {
		discard;
	}
	vec4 ndc = vec4(SCREEN_UV * 2.0 - 1.0, raw_d, 1.0);
	vec4 view_p = INV_PROJECTION_MATRIX * ndc;
	float scene_dist = -view_p.z / max(abs(view_p.w), 0.00001);
	// In Godot 4 spatial fragment(), VERTEX is already in view space (-z = positive distance from camera)
	float frag_dist = -VERTEX.z;
	if (frag_dist <= scene_dist + depth_bias_m) {
		discard;
	}

	// Crisp 1.6px 8-neighbor inner silhouette rim border
	vec2 px_step = vec2(1.6) / cell_px;
	vec2 diag_step = px_step * 0.70710678;
	float a_l = _sample_cell_alpha(cell_uv - vec2(px_step.x, 0.0), frame_origin, grid_dims, inset);
	float a_r = _sample_cell_alpha(cell_uv + vec2(px_step.x, 0.0), frame_origin, grid_dims, inset);
	float a_u = _sample_cell_alpha(cell_uv - vec2(0.0, px_step.y), frame_origin, grid_dims, inset);
	float a_d = _sample_cell_alpha(cell_uv + vec2(0.0, px_step.y), frame_origin, grid_dims, inset);
	float a_lu = _sample_cell_alpha(cell_uv + vec2(-diag_step.x, -diag_step.y), frame_origin, grid_dims, inset);
	float a_ru = _sample_cell_alpha(cell_uv + vec2(diag_step.x, -diag_step.y), frame_origin, grid_dims, inset);
	float a_ld = _sample_cell_alpha(cell_uv + vec2(-diag_step.x, diag_step.y), frame_origin, grid_dims, inset);
	float a_rd = _sample_cell_alpha(cell_uv + vec2(diag_step.x, diag_step.y), frame_origin, grid_dims, inset);
	float min_nb = min(min(min(a_l, a_r), min(a_u, a_d)), min(min(a_lu, a_ru), min(a_ld, a_rd)));
	float edge_rim = clamp(1.0 - smoothstep(0.15, 0.55, min_nb), 0.0, 1.0);

	ALBEDO = mix(fill_color.rgb, rim_color.rgb, edge_rim);
	ALPHA = clamp(mix(fill_color.a, rim_color.a, edge_rim), 0.0, 1.0);
}
