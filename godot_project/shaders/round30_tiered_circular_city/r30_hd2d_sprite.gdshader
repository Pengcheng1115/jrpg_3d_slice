shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_lambert_wrap, specular_schlick_ggx;

// Round 30 Mip-0 Locked Razor-Sharp HD-2D Character & Sprite Shader
// - Strict filter_nearest + textureLod(..., 0.0) so faces NEVER drop to blurred Mip 1/2 at any distance
// - Sub-texel cell clamping (zero atlas bleed between adjacent animation frames)
// - Cylindrical Y-axis billboard with gently upward-tilted normal for natural golden-hour light response
// - Zero ambient self-emission (ambient_lift = 0.00), restrained backlight (0.10) & rim (0.10)
// - Soft white-cloth highlight shoulder compression above 0.78 (capped <= 0.85)
// - Deepened foot-contact grounding AO over bottom 14% of sprite cell (mix 0.68 -> 1.0)

uniform sampler2D sprite_tex : source_color, filter_nearest, repeat_disable;

uniform int hframes = 6;
uniform int vframes = 4;
uniform int frame_col = 0;
uniform int frame_row = 0;
uniform bool flip_h = false;
uniform bool billboard_y = true;

uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.5;
uniform float emissive_strength : hint_range(0.0, 8.0) = 0.0;
uniform float backlight_wrap : hint_range(0.0, 1.0) = 0.10;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.10;
uniform float ambient_lift : hint_range(0.0, 0.4) = 0.00;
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
		NORMAL = normalize(vec3(0.0, 0.52, 0.854));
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
	// Force Mip 0 sampling so character faces remain razor-sharp at every camera distance.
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

	// Grounded foot-contact AO gradient over bottom 14% of sprite cell
	float ao_raw = mix(0.68, 1.0, smoothstep(0.0, 0.14, 1.0 - cell_uv.y));
	float foot_ao = mix(ao_raw, 1.0, emissive_keep);
	vec3 lit_rgb = base_rgb * foot_ao;

	ALBEDO = lit_rgb;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;

	ROUGHNESS = 0.88;
	METALLIC = 0.0;
	SPECULAR = 0.04;

	BACKLIGHT = lit_rgb * backlight_wrap;
	RIM = rim_strength;
	RIM_TINT = 0.55;

	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.4);
	vec3 warm_rim = lit_rgb * vec3(1.04, 0.93, 0.76) * (fres * rim_strength * 0.05);
	EMISSION = lit_rgb * (emissive_strength + ambient_lift) + warm_rim;
}
