shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_lambert_wrap, specular_schlick_ggx;

// Round 41 Unified-Outline, Contact-AO & Hit-Flash HD-2D Sprite Shader
// - Superset of r39_hd2d_sprite.gdshader: cylindrical 2.5D normal relief, Mip-0 locked nearest
//   sampling with sub-texel inset clamp, foot-anchored tilt_back_rad, near-range outline soften,
//   embossed thickness backing quads, highlight shoulder <= 0.85, and custom light() shoulder.
// - Adds `hit_flash_amount` (ORed with legacy `hit_flash`) with warm white-gold `hit_flash_color`.
// - Adds `foot_ao_strength` for grounded bottom-edge contact darkening.
// - Adds `outline_unify_mode` (0=source, 1=unified 1.5px warm-ink outline, 2=unified 0.8px sel-out)
//   and `outline_tint` so heroes and NPCs share cohesive pixel-art line weight across distances.

uniform sampler2D sprite_tex : source_color, filter_nearest, repeat_disable;

uniform int hframes = 8;
uniform int vframes = 4;
uniform int frame_col = 0;
uniform int frame_row = 0;
uniform bool flip_h = false;
uniform bool billboard_y = true;
uniform float tilt_back_rad : hint_range(0.0, 0.45) = 0.0;
uniform float hit_shake_x : hint_range(-0.35, 0.35) = 0.0;

uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.5;
uniform float emissive_strength : hint_range(0.0, 8.0) = 0.0;
uniform float backlight_wrap : hint_range(0.0, 1.0) = 0.10;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.10;
uniform float ambient_lift : hint_range(0.0, 0.4) = 0.00;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);

uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform float hit_flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec3 hit_flash_color : source_color = vec3(1.0, 0.96, 0.85);
uniform float foot_ao_strength : hint_range(0.0, 1.0) = 0.28;
uniform int outline_unify_mode = 2;
uniform vec3 outline_tint : source_color = vec3(0.16, 0.12, 0.10);

uniform float action_lean : hint_range(-0.6, 0.6) = 0.0;
uniform float action_squash : hint_range(0.7, 1.35) = 1.0;
uniform float aura_rim_strength : hint_range(0.0, 2.5) = 0.0;
uniform vec3 aura_rim_color : source_color = vec3(0.32, 0.95, 1.0);

uniform float normal_relief_strength : hint_range(0.0, 1.0) = 0.58;
uniform float cam_distance_m : hint_range(1.0, 80.0) = 20.0;
uniform float near_outline_soften : hint_range(0.0, 1.0) = 0.42;
uniform float layer_depth_offset : hint_range(-0.15, 0.15) = 0.0;
uniform float relief_shade_mult : hint_range(0.3, 1.0) = 1.0;

varying vec3 v_sprite_right_vs;
varying vec3 v_sprite_up_vs;
varying vec3 v_sprite_fwd_vs;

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
		vec3 foot_world = obj_pos - vec3(0.0, half_h * sy, 0.0) + tilted_fwd * layer_depth_offset;
		VERTEX.y += half_h;

		mat4 bb_model = mat4(
			vec4(right * sx, 0.0),
			vec4(tilted_up * sy, 0.0),
			vec4(tilted_fwd * sz, 0.0),
			vec4(foot_world, 1.0)
		);
		mat4 bb_rot = mat4(
			vec4(right, 0.0),
			vec4(tilted_up, 0.0),
			vec4(tilted_fwd, 0.0),
			vec4(0.0, 0.0, 0.0, 1.0)
		);
		mat3 mv_rot = mat3(VIEW_MATRIX * bb_rot);
		v_sprite_right_vs = normalize(mv_rot[0]);
		v_sprite_up_vs = normalize(mv_rot[1]);
		v_sprite_fwd_vs = normalize(mv_rot[2]);

		MODELVIEW_MATRIX = VIEW_MATRIX * bb_model;
		MODELVIEW_NORMAL_MATRIX = mv_rot;
		NORMAL = normalize(vec3(0.0, 0.52, 0.854));
	} else {
		VERTEX.z += layer_depth_offset;
		mat3 mv_rot_local = mat3(MODELVIEW_MATRIX);
		vec3 rx = mv_rot_local[0];
		vec3 ry = mv_rot_local[1];
		vec3 rz = mv_rot_local[2];
		v_sprite_right_vs = (dot(rx, rx) > 0.0001) ? normalize(rx) : vec3(1.0, 0.0, 0.0);
		v_sprite_up_vs = (dot(ry, ry) > 0.0001) ? normalize(ry) : vec3(0.0, 1.0, 0.0);
		v_sprite_fwd_vs = (dot(rz, rz) > 0.0001) ? normalize(rz) : vec3(0.0, 0.0, 1.0);
	}
}

vec4 _sample_cell_rgba(vec2 cell_coord, vec2 frame_origin, vec2 grid_dims, vec2 inset) {
	if (cell_coord.x < 0.0 || cell_coord.x > 1.0 || cell_coord.y < 0.0 || cell_coord.y > 1.0) {
		return vec4(0.0);
	}
	vec2 clamped_c = clamp(cell_coord, inset, vec2(1.0) - inset);
	vec2 atlas_uv = (frame_origin + clamped_c) / grid_dims;
	return textureLod(sprite_tex, atlas_uv, 0.0);
}

void fragment() {
	vec3 sp_right = (dot(v_sprite_right_vs, v_sprite_right_vs) > 0.0001) ? normalize(v_sprite_right_vs) : vec3(1.0, 0.0, 0.0);
	vec3 sp_up = (dot(v_sprite_up_vs, v_sprite_up_vs) > 0.0001) ? normalize(v_sprite_up_vs) : vec3(0.0, 1.0, 0.0);
	vec3 sp_fwd = (dot(v_sprite_fwd_vs, v_sprite_fwd_vs) > 0.0001) ? normalize(v_sprite_fwd_vs) : vec3(0.0, 0.0, 1.0);
	if (!billboard_y && !FRONT_FACING) {
		NORMAL = -NORMAL;
		sp_fwd = -sp_fwd;
	}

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
	vec4 tex = textureLod(sprite_tex, uv, 0.0) * tint;
	vec3 base_rgb = tex.rgb;
	float eff_alpha = tex.a;

	float relief_k = clamp(normal_relief_strength, 0.0, 1.0);
	float near_t = clamp(1.0 - smoothstep(6.0, 14.0, cam_distance_m), 0.0, 1.0);
	float near_soft = near_t * clamp(near_outline_soften, 0.0, 1.0);
	float shade_mult = clamp(relief_shade_mult, 0.3, 1.0);
	bool is_relief_back = (shade_mult < 0.99);

	float hf_amt = clamp(max(hit_flash, hit_flash_amount), 0.0, 1.0);
	float edge_rim = 0.0;
	vec2 alpha_grad = vec2(0.0);
	vec2 luma_grad = vec2(0.0);
	vec3 nb_avg_rgb = base_rgb;

	bool need_neighbors = (
		outline_unify_mode != 0
		|| aura_rim_strength > 0.001
		|| hf_amt > 0.001
		|| (!is_relief_back && (relief_k > 0.001 || near_soft > 0.001))
	);
	if (need_neighbors) {
		vec2 px_step = vec2(1.0) / cell_px;
		vec4 s_l = _sample_cell_rgba(cell_uv - vec2(px_step.x, 0.0), frame_origin, grid_dims, inset);
		vec4 s_r = _sample_cell_rgba(cell_uv + vec2(px_step.x, 0.0), frame_origin, grid_dims, inset);
		vec4 s_u = _sample_cell_rgba(cell_uv - vec2(0.0, px_step.y), frame_origin, grid_dims, inset);
		vec4 s_d = _sample_cell_rgba(cell_uv + vec2(0.0, px_step.y), frame_origin, grid_dims, inset);

		float min_nb = min(min(s_l.a, s_r.a), min(s_u.a, s_d.a));
		edge_rim = clamp((1.0 - min_nb * 2.0), 0.0, 1.0) * step(alpha_scissor, eff_alpha);

		float w_sum = max(s_l.a + s_r.a + s_u.a + s_d.a, 0.001);
		nb_avg_rgb = (s_l.rgb * s_l.a + s_r.rgb * s_r.a + s_u.rgb * s_u.a + s_d.rgb * s_d.a) * (tint.rgb / w_sum);

		// Unified silhouette outline modes (1: crisp 1.5px warm-ink medium; 2: fine 0.8px sel-out)
		if (!is_relief_back && outline_unify_mode == 1) {
			vec2 half_step = px_step * 0.55;
			float o_l = _sample_cell_rgba(cell_uv - vec2(half_step.x, 0.0), frame_origin, grid_dims, inset).a;
			float o_r = _sample_cell_rgba(cell_uv + vec2(half_step.x, 0.0), frame_origin, grid_dims, inset).a;
			float o_u = _sample_cell_rgba(cell_uv - vec2(0.0, half_step.y), frame_origin, grid_dims, inset).a;
			float o_d = _sample_cell_rgba(cell_uv + vec2(0.0, half_step.y), frame_origin, grid_dims, inset).a;
			float o_lu = _sample_cell_rgba(cell_uv + vec2(-half_step.x, -half_step.y), frame_origin, grid_dims, inset).a;
			float o_ru = _sample_cell_rgba(cell_uv + vec2(half_step.x, -half_step.y), frame_origin, grid_dims, inset).a;
			float o_ld = _sample_cell_rgba(cell_uv + vec2(-half_step.x, half_step.y), frame_origin, grid_dims, inset).a;
			float o_rd = _sample_cell_rgba(cell_uv + vec2(half_step.x, half_step.y), frame_origin, grid_dims, inset).a;
			float max_outer_nb = max(max(max(o_l, o_r), max(o_u, o_d)), max(max(o_lu, o_ru), max(o_ld, o_rd)));

			if (tex.a < alpha_scissor && max_outer_nb >= alpha_scissor) {
				base_rgb = outline_tint;
				eff_alpha = 1.0;
				edge_rim = 1.0;
			} else if (tex.a >= alpha_scissor && min_nb < alpha_scissor) {
				base_rgb = mix(base_rgb, outline_tint, 0.88);
			}
		} else if (!is_relief_back && outline_unify_mode == 2 && tex.a >= alpha_scissor && min_nb < alpha_scissor) {
			// Sel-out: sample 1.35..2.15px inward along alpha gradient for rich garment/skin color-keyed rim
			vec2 grad_in = normalize(vec2(s_r.a - s_l.a, s_d.a - s_u.a) + vec2(0.0001));
			vec4 s_in1 = _sample_cell_rgba(cell_uv + grad_in * px_step * 1.35, frame_origin, grid_dims, inset);
			vec4 s_in2 = _sample_cell_rgba(cell_uv + grad_in * px_step * 2.15, frame_origin, grid_dims, inset);
			vec3 in_col = nb_avg_rgb;
			if (s_in2.a >= alpha_scissor && dot(s_in2.rgb, vec3(0.299, 0.587, 0.114)) > 0.08) {
				in_col = s_in2.rgb * tint.rgb;
			} else if (s_in1.a >= alpha_scissor) {
				in_col = s_in1.rgb * tint.rgb;
			}
			float in_luma = dot(in_col, vec3(0.299, 0.587, 0.114));
			vec3 selout_ink = mix(outline_tint, in_col * 0.42, 0.72);
			vec3 final_edge = mix(selout_ink, in_col, 0.22);
			if (in_luma > 0.72) {
				float edge_luma = dot(final_edge, vec3(0.299, 0.587, 0.114));
				if (edge_luma > 0.42) {
					final_edge *= 0.42 / max(edge_luma, 0.001);
				}
				final_edge = max(final_edge, outline_tint * 0.85);
			}
			base_rgb = mix(base_rgb, final_edge, 0.90);
		}

		if (!is_relief_back && (relief_k > 0.001 || near_soft > 0.001)) {
			vec2 step2 = px_step * 2.2;
			float a_l2 = _sample_cell_rgba(cell_uv - vec2(step2.x, 0.0), frame_origin, grid_dims, inset).a;
			float a_r2 = _sample_cell_rgba(cell_uv + vec2(step2.x, 0.0), frame_origin, grid_dims, inset).a;
			float a_u2 = _sample_cell_rgba(cell_uv - vec2(0.0, step2.y), frame_origin, grid_dims, inset).a;
			float a_d2 = _sample_cell_rgba(cell_uv + vec2(0.0, step2.y), frame_origin, grid_dims, inset).a;

			float flip_sign = flip_h ? -1.0 : 1.0;
			alpha_grad.x = ((s_l.a - s_r.a) * 0.45 + (a_l2 - a_r2) * 0.55) * flip_sign;
			alpha_grad.y = ((s_d.a - s_u.a) * 0.45 + (a_d2 - a_u2) * 0.55);

			vec3 w_luma = vec3(0.299, 0.587, 0.114);
			float lum_l = dot(s_l.rgb * tint.rgb, w_luma) * s_l.a;
			float lum_r = dot(s_r.rgb * tint.rgb, w_luma) * s_r.a;
			float lum_u = dot(s_u.rgb * tint.rgb, w_luma) * s_u.a;
			float lum_d = dot(s_d.rgb * tint.rgb, w_luma) * s_d.a;
			luma_grad.x = (lum_l - lum_r) * flip_sign;
			luma_grad.y = (lum_d - lum_u);
		}
	}

	// Highlight shoulder compression above 0.78 (capped around 0.85)
	float emissive_keep = clamp(emissive_strength * 2.0, 0.0, 1.0);
	float max_c = max(base_rgb.r, max(base_rgb.g, base_rgb.b));
	if (max_c > 0.78) {
		float ex = max_c - 0.78;
		float shoulder = 0.78 + 0.07 * (ex / (ex + 0.07));
		vec3 comp_rgb = base_rgb * (shoulder / max(max_c, 0.0001));
		base_rgb = mix(comp_rgb, base_rgb, emissive_keep);
	}

	// Procedural 2.5D normal relief
	if (!is_relief_back && relief_k > 0.001) {
		vec3 base_n = normalize(sp_up * 0.52 + sp_fwd * 0.854);
		float cyl_x = clamp((UV.x - 0.5) / 0.26, -1.0, 1.0);
		float cyl_y = clamp((0.56 - UV.y) * 0.72, -0.35, 0.45);
		vec3 relief_dir = normalize(
			sp_right * (cyl_x * 0.52 + alpha_grad.x * 0.54 + luma_grad.x * 0.16)
			+ sp_up * (0.44 + cyl_y * 0.28 + alpha_grad.y * 0.44 + luma_grad.y * 0.14)
			+ sp_fwd * 0.78
		);
		NORMAL = normalize(mix(base_n, relief_dir, relief_k));
	}

	float luma = dot(base_rgb, vec3(0.299, 0.587, 0.114));

	// Close-up outline softening when camera approaches (< 14.0m) in source mode
	if (!is_relief_back && outline_unify_mode == 0 && near_soft > 0.001) {
		float dark_ink_mask = (1.0 - smoothstep(0.05, 0.22, luma)) * clamp(edge_rim * 0.85 + 0.15, 0.0, 1.0);
		vec3 softened_ink = max(nb_avg_rgb * 0.44, vec3(0.11, 0.09, 0.105));
		base_rgb = mix(base_rgb, softened_ink, near_soft * 0.58 * dark_ink_mask);
	}

	// Grounded foot-contact AO gradient over bottom 16% of sprite cell
	float ao_floor = clamp(1.0 - foot_ao_strength, 0.25, 1.0);
	float ao_raw = mix(ao_floor, 1.0, smoothstep(0.0, 0.16, 1.0 - clamped_uv.y));
	if (!is_relief_back && near_soft > 0.001) {
		ao_raw = mix(ao_raw, max(ao_raw, 1.0 - foot_ao_strength * 0.65), near_soft * 0.65);
	}
	float foot_ao = mix(ao_raw, 1.0, emissive_keep);
	vec3 lit_rgb = base_rgb * foot_ao;

	if (!is_relief_back && near_soft > 0.001) {
		float shadow_mask = 1.0 - smoothstep(0.06, 0.28, luma);
		lit_rgb = mix(lit_rgb, max(lit_rgb, vec3(0.095, 0.086, 0.102)), near_soft * 0.36 * shadow_mask);
	}

	// Crisp ink-preserving combat hit-flash & aura rim
	float ink_keep = smoothstep(0.05, 0.22, luma);
	if (!is_relief_back) {
		lit_rgb = mix(lit_rgb, hit_flash_color, clamp(hf_amt * 0.72, 0.0, 0.78) * ink_keep);
		if (aura_rim_strength > 0.001) {
			lit_rgb = mix(lit_rgb, aura_rim_color, clamp(edge_rim * aura_rim_strength * 0.08, 0.0, 0.14));
		}
	} else {
		lit_rgb *= shade_mult;
	}

	ALBEDO = lit_rgb;
	ALPHA = eff_alpha;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;

	ROUGHNESS = 0.90;
	METALLIC = 0.0;
	SPECULAR = 0.03;

	BACKLIGHT = lit_rgb * (backlight_wrap * 0.60);
	RIM = is_relief_back ? 0.0 : (rim_strength * 0.65);
	RIM_TINT = 0.50;

	if (is_relief_back) {
		EMISSION = lit_rgb * (emissive_strength * shade_mult);
	} else {
		float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.6);
		vec3 warm_rim = lit_rgb * vec3(1.03, 0.93, 0.78) * (fres * rim_strength * 0.03);
		vec3 flash_emit = hit_flash_color * (hf_amt * 0.55 * ink_keep + hf_amt * 0.28 * edge_rim * smoothstep(0.06, 0.18, luma));
		vec3 aura_emit = aura_rim_color * (aura_rim_strength * (edge_rim * 0.14 + fres * 0.12));
		float close_ambient = near_soft * 0.045;
		EMISSION = lit_rgb * (emissive_strength + ambient_lift + close_ambient) + warm_rim + flash_emit + aura_emit;
	}
}

void light() {
	float near_t = clamp(1.0 - smoothstep(6.0, 14.0, cam_distance_m), 0.0, 1.0);
	float wrap_floor = mix(0.14, 0.24, near_t * clamp(near_outline_soften, 0.0, 1.0));
	float ndotl_wrap = max(dot(NORMAL, LIGHT) * 0.56 + 0.44, wrap_floor);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * ndotl_wrap / PI;
	float lum = dot(DIFFUSE_LIGHT, vec3(0.299, 0.587, 0.114));
	float knee = 0.48;
	if (lum > knee) {
		float ex = lum - knee;
		float compressed_lum = knee + 0.20 * (ex / (ex + 0.20));
		DIFFUSE_LIGHT *= (compressed_lum / max(lum, 0.0001));
	}
}
