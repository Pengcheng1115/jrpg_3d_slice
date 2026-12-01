shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_lambert_wrap, specular_schlick_ggx;

// Round 25 True Octopath-Style HD-2D Character & Cutout Sprite Shader
// - Strict filter_nearest (0 blur) with sub-texel cell clamping (0 atlas bleed)
// - Optional cylindrical Y-axis billboard staying upright in 3D & casting 3D shadows
// - ALPHA_SCISSOR_THRESHOLD = 0.5 + depth_draw_opaque
// - Warm golden rim light + soft backlight wrap so pixel sprites stay crisp & vivid

uniform sampler2D sprite_tex : source_color, filter_nearest, repeat_disable;

uniform int hframes = 6;
uniform int vframes = 4;
uniform int frame_col = 0;
uniform int frame_row = 0;
uniform bool flip_h = false;
uniform bool billboard_y = true;

uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.5;
uniform float emissive_strength : hint_range(0.0, 8.0) = 0.0;
uniform float backlight_wrap : hint_range(0.0, 1.0) = 0.50;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.36;
uniform float ambient_lift : hint_range(0.0, 0.4) = 0.14;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void vertex() {
	if (billboard_y) {
		vec3 cam_pos = INV_VIEW_MATRIX[3].xyz;
		vec3 obj_pos = MODEL_MATRIX[3].xyz;
		vec3 to_cam = cam_pos - obj_pos;
		to_cam.y = 0.0;
		if (dot(to_cam, to_cam) < 0.0001) {
			to_cam = vec3(0.0, 0.0, 1.0);
		} else {
			to_cam = normalize(to_cam);
		}
		vec3 up = vec3(0.0, 1.0, 0.0);
		vec3 right = normalize(cross(up, to_cam));

		float sx = length(MODEL_MATRIX[0].xyz);
		float sy = length(MODEL_MATRIX[1].xyz);
		float sz = length(MODEL_MATRIX[2].xyz);

		mat4 bb_model = mat4(
			vec4(right * sx, 0.0),
			vec4(up * sy, 0.0),
			vec4(to_cam * sz, 0.0),
			vec4(obj_pos, 1.0)
		);
		mat4 bb_rot = mat4(
			vec4(right, 0.0),
			vec4(up, 0.0),
			vec4(to_cam, 0.0),
			vec4(0.0, 0.0, 0.0, 1.0)
		);
		MODELVIEW_MATRIX = VIEW_MATRIX * bb_model;
		MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX * bb_rot);
		NORMAL = normalize(vec3(0.0, 0.42, 0.908));
	}
}

void fragment() {
	if (!billboard_y && !FRONT_FACING) {
		NORMAL = -NORMAL;
	}

	float hf = float(max(hframes, 1));
	float vf = float(max(vframes, 1));
	vec2 cell_uv = UV;
	if (flip_h) {
		cell_uv.x = 1.0 - cell_uv.x;
	}

	vec2 tex_px = vec2(textureSize(sprite_tex, 0));
	vec2 cell_px = max(tex_px / vec2(hf, vf), vec2(1.0));
	vec2 inset = vec2(0.12) / cell_px;
	cell_uv = clamp(cell_uv, inset, vec2(1.0) - inset);

	vec2 uv = (vec2(float(frame_col), float(frame_row)) + cell_uv) / vec2(hf, vf);
	vec4 tex = texture(sprite_tex, uv) * tint;

	ALBEDO = tex.rgb;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;

	ROUGHNESS = 0.88;
	METALLIC = 0.0;
	SPECULAR = 0.06;

	BACKLIGHT = tex.rgb * backlight_wrap;
	RIM = rim_strength;
	RIM_TINT = 0.65;

	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 warm_rim = tex.rgb * vec3(1.05, 0.92, 0.72) * (fres * rim_strength * 0.16);
	EMISSION = tex.rgb * (emissive_strength + ambient_lift) + warm_rim;
}
