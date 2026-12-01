shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_lambert_wrap, specular_schlick_ggx;

// Round 38 Mip-0 Locked Anti-Distortion & Foot-Anchored Tilted Billboard HD-2D Sprite Shader
// - Full superset of r36_hd2d_battle_sprite.gdshader (Mip-0 textureLod(..., 0.0), sub-texel clamp,
//   highlight shoulder <= 0.85, bottom 16% foot AO, custom light() shoulder preventing OmniLight3D bleach).
// - Anti-Distortion: clamps action_lean to [-0.04, 0.04] and action_squash to [0.97, 1.03], plus
//   horizontal hit_shake_x pixel vibration without aspect-ratio stretching.
// - Foot-Anchored Tilted Billboard: pivots billboard backward around the quad's bottom foot line
//   (UV.y == 1.0) by tilt_back_rad so overhead cameras see natural heroic proportions with zero
//   foot sinking, floating, or vertical stretch distortion.
// - Enhanced ink-preserving hit_flash (interior <= 0.34, crisp rim <= 0.78) preserving dark outlines.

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
uniform vec3 hit_flash_color : source_color = vec3(1.0, 0.94, 0.78);
uniform float action_lean : hint_range(-0.6, 0.6) = 0.0;
uniform float action_squash : hint_range(0.7, 1.35) = 1.0;
uniform float aura_rim_strength : hint_range(0.0, 2.5) = 0.0;
uniform vec3 aura_rim_color : source_color = vec3(0.32, 0.95, 1.0);

void vertex() {
	// Tight anti-distortion bounds so combat sprites NEVER shear or stretch into skinny boards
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

		// Tilt upper body backward (away from horizontal to_cam) so the card face pitches UPWARD
		// toward the overhead camera, eliminating foreshortening while staying right-handed.
		vec3 tilted_up = normalize(vec3(0.0, cos(t_tilt), 0.0) - to_cam * sin(t_tilt));
		vec3 tilted_fwd = normalize(cross(right, tilted_up));

		float sx = length(MODEL_MATRIX[0].xyz);
		float sy = length(MODEL_MATRIX[1].xyz);
		float sz = length(MODEL_MATRIX[2].xyz);

		// Pivot tilt cleanly around the quad's bottom foot anchor (UV.y == 1.0 -> local y == -quad_h * 0.5)
		// so at tilt_back_rad == 0.0 this reduces identically to R36, and for any tilt > 0 feet remain glued.
		float half_h = quad_h * 0.5;
		vec3 foot_world = obj_pos - vec3(0.0, half_h * sy, 0.0);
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
		MODELVIEW_MATRIX = VIEW_MATRIX * bb_model;
		MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX * bb_rot);
		NORMAL = normalize(vec3(0.0, 0.52, 0.854));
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
	if (!billboard_y && !FRONT_FACING) {
		NORMAL = -NORMAL;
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

	// Softly compress bright white cloth highlights above 0.78 (capped around 0.85)
	float emissive_keep = clamp(emissive_strength * 2.0, 0.0, 1.0);
	float max_c = max(base_rgb.r, max(base_rgb.g, base_rgb.b));
	if (max_c > 0.78) {
		float ex = max_c - 0.78;
		float shoulder = 0.78 + 0.07 * (ex / (ex + 0.07));
		vec3 comp_rgb = base_rgb * (shoulder / max(max_c, 0.0001));
		base_rgb = mix(comp_rgb, base_rgb, emissive_keep);
	}

	// Grounded foot-contact AO gradient over bottom 16% of sprite cell
	float ao_raw = mix(0.64, 1.0, smoothstep(0.0, 0.16, 1.0 - clamped_uv.y));
	float foot_ao = mix(ao_raw, 1.0, emissive_keep);
	vec3 lit_rgb = base_rgb * foot_ao;

	// Alpha-neighbor rim detection (sampled only when hit_flash or aura_rim is active)
	float edge_rim = 0.0;
	if (aura_rim_strength > 0.001 || hit_flash > 0.001) {
		vec2 px_step = vec2(1.0) / cell_px;
		float a_l = _sample_cell_alpha(cell_uv - vec2(px_step.x, 0.0), frame_origin, grid_dims, inset);
		float a_r = _sample_cell_alpha(cell_uv + vec2(px_step.x, 0.0), frame_origin, grid_dims, inset);
		float a_u = _sample_cell_alpha(cell_uv - vec2(0.0, px_step.y), frame_origin, grid_dims, inset);
		float a_d = _sample_cell_alpha(cell_uv + vec2(0.0, px_step.y), frame_origin, grid_dims, inset);
		float min_nb = min(min(a_l, a_r), min(a_u, a_d));
		edge_rim = clamp((1.0 - min_nb * 2.0), 0.0, 1.0) * step(alpha_scissor, tex.a);
	}

	// Punchy ink-preserving hit flash: clean interior pop + gentle non-jagged rim so dark outlines stay crisp
	float luma = dot(base_rgb, vec3(0.299, 0.587, 0.114));
	float ink_keep = smoothstep(0.05, 0.22, luma);
	float hf_amt = clamp(hit_flash, 0.0, 1.0);
	lit_rgb = mix(lit_rgb, hit_flash_color, min(0.32, hf_amt * 0.38) * ink_keep);

	if (aura_rim_strength > 0.001) {
		lit_rgb = mix(lit_rgb, aura_rim_color, clamp(edge_rim * aura_rim_strength * 0.08, 0.0, 0.14));
	}

	ALBEDO = lit_rgb;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;

	ROUGHNESS = 0.90;
	METALLIC = 0.0;
	SPECULAR = 0.03;

	BACKLIGHT = lit_rgb * (backlight_wrap * 0.60);
	RIM = rim_strength * 0.65;
	RIM_TINT = 0.50;

	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.6);
	vec3 warm_rim = lit_rgb * vec3(1.03, 0.93, 0.78) * (fres * rim_strength * 0.03);
	vec3 flash_emit = hit_flash_color * (min(0.22, hf_amt * 0.26) * ink_keep + min(0.24, hf_amt * 0.30) * edge_rim * smoothstep(0.06, 0.18, luma));
	vec3 aura_emit = aura_rim_color * (aura_rim_strength * (edge_rim * 0.14 + fres * 0.12));
	EMISSION = lit_rgb * (emissive_strength + ambient_lift) + warm_rim + flash_emit + aura_emit;
}

void light() {
	// Lambert wrap diffuse with tight highlight shoulder so healing/combat OmniLight3D bursts never wash out light robes or faces
	float ndotl_wrap = max(dot(NORMAL, LIGHT) * 0.65 + 0.35, 0.0);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * ndotl_wrap / PI;
	float lum = dot(DIFFUSE_LIGHT, vec3(0.299, 0.587, 0.114));
	float knee = 0.48;
	if (lum > knee) {
		float ex = lum - knee;
		float compressed_lum = knee + 0.20 * (ex / (ex + 0.20));
		DIFFUSE_LIGHT *= (compressed_lum / max(lum, 0.0001));
	}
}
