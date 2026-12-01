extends R27HD2DMaterials
class_name R29Materials

## Round 29 Anti-Shimmer Smooth-Pixel Material Library & Circular Town Geometry Kit.
## - Upgrades ALL single, batched Texture2DArray, and prop shaders to
##   filter_linear_mipmap_anisotropic + derivative-aware sharp-bilinear pixel_aa_uv.
## - Clamps normal strength (<= 0.50, distance-faded), low specular (<= 0.14),
##   and matte roughness (>= 0.48) for zero shimmer at any orbit angle or distance.
## - Forces mipmap generation on all loaded textures and Texture2DArray layers.
## - Provides circular sector/wall & rotated solid-collision geometry primitives:
##   add_annulus_sector, add_curved_wall, add_solid_prop_box, add_solid_cylinder.

const SHADER_R29_WORLD_SMOOTH := "res://shaders/round29_circular_city/r29_world_smooth_pixel.gdshader"
const SHADER_R29_FOLIAGE := "res://shaders/round29_circular_city/r29_foliage_3d.gdshader"

const LAYER_WALKABLE := 1
const LAYER_SOLID := 2
const LAYER_GUARDRAIL := 32
const LAYER_CAMERA_WALL := 128

const _PIXEL_AA_GLSL := """
vec2 pixel_aa_uv(vec2 uv, vec2 tex_size) {
	vec2 px = uv * tex_size;
	vec2 fw = max(fwidth(px), vec2(0.0001));
	vec2 i = floor(px);
	vec2 f = fract(px);
	vec2 half_w = 0.5 * clamp(fw, vec2(0.001), vec2(1.0));
	vec2 f_aa = clamp(f / (2.0 * half_w), vec2(0.0), vec2(0.5))
		+ clamp((f - (1.0 - half_w)) / (2.0 * half_w), vec2(0.0), vec2(0.5));
	return (i + f_aa) / tex_size;
}
"""

var _world_cutout_cb_shader: Shader = null
var _world_cutout_db_shader: Shader = null
var _smooth_prop_single_shader: Shader = null
var _foliage_shader: Shader = null


func _init() -> void:
	r28_enhanced_mode = true


func _load_texture_robust(res_path: String, fallback: Texture2D = null, _want_mipmaps: bool = true) -> Texture2D:
	return super._load_texture_robust(res_path, fallback, true)


func _tex_to_rgba8_image(tex: Texture2D, target_w: int, target_h: int, fit_resize: bool) -> Image:
	var img: Image = tex.get_image() if tex != null else null
	if img == null or img.is_empty():
		var empty_img := Image.create(target_w, target_h, false, Image.FORMAT_RGBA8)
		empty_img.fill(Color(0.76, 0.70, 0.60, 1.0 if fit_resize else 0.0))
		empty_img.generate_mipmaps()
		return empty_img
	img = img.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	if img.has_mipmaps():
		img.clear_mipmaps()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	if fit_resize:
		if img.get_width() != target_w or img.get_height() != target_h:
			img.resize(target_w, target_h, Image.INTERPOLATE_BILINEAR)
		img.generate_mipmaps()
		return img

	var canvas := Image.create(target_w, target_h, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0.0, 0.0, 0.0, 0.0))
	var cw := mini(img.get_width(), target_w)
	var ch := mini(img.get_height(), target_h)
	canvas.blit_rect(img, Rect2i(0, 0, cw, ch), Vector2i(0, 0))
	if cw < target_w and cw > 0:
		for py in range(ch):
			var c_edge := canvas.get_pixel(cw - 1, py)
			canvas.set_pixel(cw, py, Color(c_edge.r, c_edge.g, c_edge.b, 0.0))
	if ch < target_h and ch > 0:
		for px in range(cw):
			var c_edge := canvas.get_pixel(px, ch - 1)
			canvas.set_pixel(px, ch, Color(c_edge.r, c_edge.g, c_edge.b, 0.0))
	canvas.generate_mipmaps()
	return canvas


func _build_smooth_world_shader_code(cull_mode: String, nrm_s: String, spec_s: String, flip_s: String, has_sway: bool, alpha_cut: bool) -> String:
	var sway_u := "uniform float wind_sway : hint_range(0.0, 0.25) = 0.0;" if has_sway else ""
	var sway_v := """
	if (wind_sway > 0.0001) {
		float pin = clamp(UV.y, 0.0, 1.0);
		float gust = sin(TIME * 2.6 + v_world_pos.x * 0.75 + v_world_pos.z * 0.55) * 0.65
			+ cos(TIME * 4.3 + v_world_pos.x * 1.4 - v_world_pos.z * 0.9) * 0.35;
		VERTEX.x += gust * wind_sway * pin;
		VERTEX.z += gust * wind_sway * 0.55 * pin;
	}""" if has_sway else ""
	var cut_u := "uniform bool alpha_cutout = true;\nuniform float alpha_scissor : hint_range(0.0, 1.0) = 0.5;" if alpha_cut else ""
	var cut_frag := "ALPHA = alpha_cutout ? tex.a : 1.0;\n\tALPHA_SCISSOR_THRESHOLD = alpha_scissor;" if alpha_cut else ""

	return """shader_type spatial;
render_mode %s, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float normal_strength : hint_range(0.0, 0.50) = %s;
uniform float specular_strength : hint_range(0.0, 0.14) = %s;
uniform float roughness_min : hint_range(0.48, 0.98) = 0.48;
uniform float emissive_strength : hint_range(0.0, 8.0) = 0.0;
uniform vec3 emissive_color : source_color = vec3(1.0, 0.86, 0.56);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.18;
uniform float shadow_warmth : hint_range(0.0, 1.0) = 0.11;
uniform float fade_alpha : hint_range(0.0, 1.0) = 1.0;
%s
%s
varying vec3 v_world_pos;
varying vec3 v_world_normal;
%s
%s
void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);%s
}
void fragment() {
	%s
	vec2 uv = UV * uv_scale;
	vec2 tsize = max(vec2(textureSize(albedo_tex, 0)), vec2(1.0));
	vec2 aa_uv = pixel_aa_uv(uv, tsize);
	vec2 duv_x = dFdx(uv);
	vec2 duv_y = dFdy(uv);
	vec4 tex = textureGrad(albedo_tex, aa_uv, duv_x, duv_y) * tint * COLOR;
	float mn = r27_noise3(v_world_pos * 0.14) * 0.65 + r27_noise3(v_world_pos * 0.37 + vec3(5.3, 2.1, 9.7)) * 0.35;
	tex.rgb *= mix(0.91, 1.08, mn);
	tex.rgb *= mix(0.88, 1.0, clamp(fade_alpha, 0.0, 1.0));
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float nrm_fade = 1.0 - smoothstep(14.0, 52.0, cam_dist);
	ALBEDO = tex.rgb;
	%s
	NORMAL_MAP = textureGrad(normal_tex, aa_uv, duv_x, duv_y).rgb;
	NORMAL_MAP_DEPTH = clamp(normal_strength, 0.0, 0.50) * mix(0.28, 1.0, nrm_fade);
	ROUGHNESS = clamp(textureGrad(rough_tex, aa_uv, duv_x, duv_y).r, max(0.48, roughness_min), 0.98);
	METALLIC = 0.0;
	SPECULAR = clamp(specular_strength, 0.0, 0.14) * mix(0.55, 1.0, nrm_fade);
	float sun_face = smoothstep(0.32, 0.88, clamp(dot(normalize(v_world_normal), normalize(-vec3(0.62, -0.34, -0.71))) * 0.5 + 0.5, 0.0, 1.0));
	RIM = rim_strength * sun_face;
	RIM_TINT = 0.68;
	BACKLIGHT = tex.rgb * shadow_warmth;
	float fres = pow(max(0.0001, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0)), 3.2);
	vec3 warm_rim_add = vec3(1.0, 0.86, 0.62) * (fres * rim_strength * sun_face * 0.06);
	EMISSION = tex.rgb * emissive_color * emissive_strength + warm_rim_add;
}
""" % [cull_mode, nrm_s, spec_s, sway_u, cut_u, _NOISE_GLSL, _PIXEL_AA_GLSL, sway_v, flip_s, cut_frag]


func _ensure_single_world_shaders() -> void:
	if _world_single_cb_shader != null and _world_single_db_shader != null and _single_shaders_enhanced:
		return
	_single_shaders_enhanced = true

	_world_single_cb_shader = _get_shader(SHADER_R29_WORLD_SMOOTH)
	if _world_single_cb_shader == null:
		_world_single_cb_shader = Shader.new()
		_world_single_cb_shader.code = _build_smooth_world_shader_code("cull_back", "0.48", "0.12", "", false, false)

	_world_single_db_shader = Shader.new()
	_world_single_db_shader.code = _build_smooth_world_shader_code(
		"cull_disabled", "0.44", "0.10", "if (!FRONT_FACING) { NORMAL = -NORMAL; }", true, false
	)

	_world_cutout_cb_shader = Shader.new()
	_world_cutout_cb_shader.code = _build_smooth_world_shader_code("cull_back", "0.48", "0.12", "", false, true)

	_world_cutout_db_shader = Shader.new()
	_world_cutout_db_shader.code = _build_smooth_world_shader_code(
		"cull_disabled", "0.44", "0.10", "if (!FRONT_FACING) { NORMAL = -NORMAL; }", true, true
	)


func _ensure_batch_world_shaders() -> void:
	if _batch_world_cull_back_mat != null and _batch_shaders_enhanced:
		return
	_batch_shaders_enhanced = true

	var make_code := func(cull_mode: String, nrm_s: String, spec_s: String, flip_s: String, radd_s: String) -> String:
		return """shader_type spatial;
render_mode %s, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_arr : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rough_arr : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float normal_strength : hint_range(0.0, 0.50) = %s;
uniform float specular_strength : hint_range(0.0, 0.14) = %s;
uniform vec3 emissive_color : source_color = vec3(1.0, 0.86, 0.56);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.18;
uniform float shadow_warmth : hint_range(0.0, 1.0) = 0.11;
varying float v_layer;
varying float v_emissive;
varying vec3 v_world_pos;
varying vec3 v_world_normal;
%s
%s
void vertex() {
	v_layer = UV2.x;
	v_emissive = UV2.y;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	%s
	float layer_i = round(v_layer);
	vec2 tsize = max(vec2(textureSize(albedo_arr, 0).xy), vec2(1.0));
	vec2 aa_uv = pixel_aa_uv(UV, tsize);
	vec2 duv_x = dFdx(UV);
	vec2 duv_y = dFdy(UV);
	vec3 uvw = vec3(aa_uv, layer_i);
	vec4 tex = textureGrad(albedo_arr, uvw, duv_x, duv_y) * COLOR;
	float mn = r27_noise3(v_world_pos * 0.14) * 0.65 + r27_noise3(v_world_pos * 0.37 + vec3(5.3, 2.1, 9.7)) * 0.35;
	tex.rgb *= mix(0.91, 1.08, mn);
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float nrm_fade = 1.0 - smoothstep(14.0, 52.0, cam_dist);
	ALBEDO = tex.rgb;
	NORMAL_MAP = textureGrad(normal_arr, uvw, duv_x, duv_y).rgb;
	NORMAL_MAP_DEPTH = clamp(normal_strength, 0.0, 0.50) * mix(0.28, 1.0, nrm_fade);
	ROUGHNESS = clamp(textureGrad(rough_arr, uvw, duv_x, duv_y).r, 0.48, 0.98);
	METALLIC = 0.0;
	SPECULAR = clamp(specular_strength, 0.0, 0.14) * mix(0.55, 1.0, nrm_fade);
	float sun_face = smoothstep(0.32, 0.88, clamp(dot(normalize(v_world_normal), normalize(-vec3(0.62, -0.34, -0.71))) * 0.5 + 0.5, 0.0, 1.0));
	RIM = rim_strength * sun_face;
	RIM_TINT = 0.68;
	BACKLIGHT = tex.rgb * shadow_warmth;
	float fres = pow(max(0.0001, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0)), 3.2);
	vec3 warm_rim_add = vec3(1.0, 0.86, 0.62) * (fres * rim_strength * sun_face * %s);
	EMISSION = tex.rgb * emissive_color * v_emissive + warm_rim_add;
}
""" % [cull_mode, nrm_s, spec_s, _NOISE_GLSL, _PIXEL_AA_GLSL, flip_s, radd_s]

	var sh_cb := Shader.new()
	sh_cb.code = make_code.call("cull_back", "0.48", "0.12", "", "0.06")
	_batch_world_cull_back_mat = ShaderMaterial.new()
	_batch_world_cull_back_mat.shader = sh_cb
	_batch_world_cull_back_mat.set_meta(META_MAT_KEY, "R29_MEGA_WORLD_CB")

	var sh_db := Shader.new()
	sh_db.code = make_code.call("cull_disabled", "0.44", "0.10", "if (!FRONT_FACING) { NORMAL = -NORMAL; }", "0.02")
	_batch_world_double_mat = ShaderMaterial.new()
	_batch_world_double_mat.shader = sh_db
	_batch_world_double_mat.set_meta(META_MAT_KEY, "R29_MEGA_WORLD_DB")


func _ensure_batch_prop_shader() -> void:
	if _batch_prop_mat != null and _prop_shaders_enhanced:
		return
	_prop_shaders_enhanced = true

	var make_prop_code := func(is_bb: bool) -> String:
		var bb_vert := """
	vec3 cam_right_w = vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z);
	float cr_len = length(cam_right_w);
	vec3 right_w = cr_len > 0.0001 ? (cam_right_w / cr_len) : vec3(1.0, 0.0, 0.0);
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + right_w * CUSTOM0.x;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world_pos, 1.0)).xyz;
	vec3 cam_fwd_w = vec3(INV_VIEW_MATRIX[2].x, 0.0, INV_VIEW_MATRIX[2].z);
	float cf_len = length(cam_fwd_w);
	vec3 fwd_w = cf_len > 0.0001 ? (cam_fwd_w / cf_len) : vec3(0.0, 0.0, 1.0);
	NORMAL = (inverse(MODEL_MATRIX) * vec4(normalize(vec3(fwd_w.x, 0.35, fwd_w.z)), 0.0)).xyz;""" if is_bb else ""

		return """shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_lambert_wrap, specular_schlick_ggx;
uniform sampler2DArray prop_arr : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.5;
uniform float backlight_wrap : hint_range(0.0, 1.0) = 0.10;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.10;
uniform float ambient_lift : hint_range(0.0, 0.4) = 0.0;
varying float v_layer;
varying float v_emissive;
%s
void vertex() {
	v_layer = UV2.x;
	v_emissive = UV2.y;%s
}
void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec2 tsize = max(vec2(textureSize(prop_arr, 0).xy), vec2(1.0));
	vec2 aa_uv = pixel_aa_uv(UV, tsize);
	vec4 tex = textureGrad(prop_arr, vec3(aa_uv, round(v_layer)), dFdx(UV), dFdy(UV)) * COLOR;
	ALBEDO = tex.rgb;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;
	ROUGHNESS = 0.88;
	METALLIC = 0.0;
	SPECULAR = 0.06;
	BACKLIGHT = tex.rgb * backlight_wrap;
	RIM = rim_strength;
	RIM_TINT = 0.65;
	float fres = pow(max(0.0001, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0)), 3.0);
	vec3 warm_rim = tex.rgb * vec3(1.05, 0.92, 0.72) * (fres * rim_strength * 0.14);
	EMISSION = tex.rgb * (v_emissive + ambient_lift) + warm_rim;
}
""" % [_PIXEL_AA_GLSL, bb_vert]

	var sh := Shader.new()
	sh.code = make_prop_code.call(false)
	_batch_prop_mat = ShaderMaterial.new()
	_batch_prop_mat.shader = sh
	_batch_prop_mat.set_meta(META_MAT_KEY, "R29_MEGA_PROP")

	var sh_bb := Shader.new()
	sh_bb.code = make_prop_code.call(true)
	_batch_prop_bb_mat = ShaderMaterial.new()
	_batch_prop_bb_mat.shader = sh_bb
	_batch_prop_bb_mat.set_meta(META_MAT_KEY, "R29_MEGA_PROP_BB")


func _ensure_smooth_prop_single_shader() -> Shader:
	if _smooth_prop_single_shader != null:
		return _smooth_prop_single_shader
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_lambert_wrap, specular_schlick_ggx;
uniform sampler2D sprite_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform int hframes = 1;
uniform int vframes = 1;
uniform int frame_col = 0;
uniform int frame_row = 0;
uniform bool flip_h = false;
uniform bool billboard_y = true;
uniform float alpha_scissor : hint_range(0.0, 1.0) = 0.5;
uniform float emissive_strength : hint_range(0.0, 8.0) = 0.0;
uniform float backlight_wrap : hint_range(0.0, 1.0) = 0.10;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.10;
uniform float ambient_lift : hint_range(0.0, 0.4) = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
%s
void vertex() {
	if (billboard_y) {
		vec3 cam_pos = INV_VIEW_MATRIX[3].xyz;
		vec3 obj_pos = MODEL_MATRIX[3].xyz;
		vec3 to_cam = cam_pos - obj_pos;
		to_cam.y = 0.0;
		to_cam = (dot(to_cam, to_cam) < 0.0001) ? vec3(0.0, 0.0, 1.0) : normalize(to_cam);
		vec3 up = vec3(0.0, 1.0, 0.0);
		vec3 right = normalize(cross(up, to_cam));
		float sx = length(MODEL_MATRIX[0].xyz);
		float sy = length(MODEL_MATRIX[1].xyz);
		float sz = length(MODEL_MATRIX[2].xyz);
		mat4 bb_model = mat4(vec4(right * sx, 0.0), vec4(up * sy, 0.0), vec4(to_cam * sz, 0.0), vec4(obj_pos, 1.0));
		mat4 bb_rot = mat4(vec4(right, 0.0), vec4(up, 0.0), vec4(to_cam, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
		MODELVIEW_MATRIX = VIEW_MATRIX * bb_model;
		MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX * bb_rot);
		NORMAL = normalize(vec3(0.0, 0.52, 0.854));
	}
}
void fragment() {
	if (!billboard_y && !FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec2 cell_uv = UV;
	if (flip_h) {
		cell_uv.x = 1.0 - cell_uv.x;
	}
	vec2 tsize = max(vec2(textureSize(sprite_tex, 0)), vec2(1.0));
	vec2 inset = vec2(0.12) / tsize;
	vec2 clamped_uv = clamp(cell_uv, inset, vec2(1.0) - inset);
	vec2 aa_uv = clamp(pixel_aa_uv(clamped_uv, tsize), inset, vec2(1.0) - inset);
	vec4 tex = textureGrad(sprite_tex, aa_uv, dFdx(clamped_uv), dFdy(clamped_uv)) * tint;
	ALBEDO = tex.rgb;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor;
	ROUGHNESS = 0.88;
	METALLIC = 0.0;
	SPECULAR = 0.06;
	BACKLIGHT = tex.rgb * backlight_wrap;
	RIM = rim_strength;
	RIM_TINT = 0.55;
	float fres = pow(max(0.0001, 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0)), 3.2);
	vec3 warm_rim = tex.rgb * vec3(1.04, 0.93, 0.76) * (fres * rim_strength * 0.08);
	EMISSION = tex.rgb * (emissive_strength + ambient_lift) + warm_rim;
}
""" % [_PIXEL_AA_GLSL]
	_smooth_prop_single_shader = sh
	return sh


func _is_sprite_shader_path(sh_path: String) -> bool:
	if sh_path == SHADER_SPRITE or sh_path == SHADER_R28_SPRITE:
		return true
	return false


func _classify_for_mega_batch(mat: Material) -> Dictionary:
	if mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		if _smooth_prop_single_shader != null and sm.shader == _smooth_prop_single_shader:
			var ptex := sm.get_shader_parameter("sprite_tex") as Texture2D
			var pinfo := _register_prop_tex_layer(ptex)
			if not pinfo.is_empty():
				var tint_v: Variant = sm.get_shader_parameter("tint")
				var tint_c: Color = tint_v as Color if tint_v is Color else Color.WHITE
				var bb := _sp_bool(sm, "billboard_y", true)
				var em_s := _sp_float(sm, "emissive_strength", 0.0)
				return {
					"kind": "mega_prop_bb" if bb else "mega_prop",
					"layer": int(pinfo["layer"]),
					"pw": int(pinfo["w"]),
					"ph": int(pinfo["h"]),
					"tint": _srgb_to_linear_color(tint_c),
					"emissive": em_s,
				}
	return super._classify_for_mega_batch(mat)


func _is_auto_batchable_material(mat: Material) -> bool:
	if mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		if _smooth_prop_single_shader != null and sm.shader == _smooth_prop_single_shader:
			return true
	return super._is_auto_batchable_material(mat)


func make_sprite_shader_mat(
	tex: Texture2D,
	hframes: int = 6,
	vframes: int = 4,
	emissive: float = 0.0
) -> ShaderMaterial:
	if hframes == 1 and vframes == 1:
		var mat := ShaderMaterial.new()
		mat.shader = _ensure_smooth_prop_single_shader()
		mat.set_shader_parameter("sprite_tex", tex if tex != null else _fallback_white)
		mat.set_shader_parameter("hframes", 1)
		mat.set_shader_parameter("vframes", 1)
		mat.set_shader_parameter("frame_col", 0)
		mat.set_shader_parameter("frame_row", 0)
		mat.set_shader_parameter("flip_h", false)
		mat.set_shader_parameter("billboard_y", true)
		mat.set_shader_parameter("alpha_scissor", 0.5)
		mat.set_shader_parameter("emissive_strength", emissive)
		mat.set_shader_parameter("backlight_wrap", 0.10)
		mat.set_shader_parameter("rim_strength", 0.10)
		mat.set_shader_parameter("ambient_lift", 0.0)
		return mat
	return super.make_sprite_shader_mat(tex, hframes, vframes, emissive)


func get_world_mat(
	tex_key: String,
	uv_scale: Vector2 = Vector2.ONE,
	tint: Color = Color.WHITE,
	alpha_cutout: bool = false,
	double_sided: bool = false,
	emissive: float = 0.0,
	emissive_color: Color = Color(1.0, 0.86, 0.56)
) -> ShaderMaterial:
	_ensure_fallbacks()
	_ensure_single_world_shaders()
	var clean_key := tex_key.trim_suffix(".png")
	var cache_key := "R29|%s|%.3f,%.3f|%s|%s|%s|%.3f|%s" % [
		clean_key, uv_scale.x, uv_scale.y, tint.to_html(true),
		str(alpha_cutout), str(double_sided), emissive, emissive_color.to_html(false)
	]
	if _mat_cache.has(cache_key):
		return _mat_cache[cache_key] as ShaderMaterial

	var sh: Shader
	if alpha_cutout:
		sh = _world_cutout_db_shader if double_sided else _world_cutout_cb_shader
	else:
		sh = _world_single_db_shader if double_sided else _world_single_cb_shader

	var mat := ShaderMaterial.new()
	if sh != null:
		mat.shader = sh

	var base_p := _resolve_world_tex_path(clean_key + ".png")
	var nrm_p := _resolve_world_tex_path(clean_key + "_normal.png")
	var rgh_p := _resolve_world_tex_path(clean_key + "_rough.png")

	mat.set_shader_parameter("albedo_tex", _load_texture_robust(base_p, _fallback_white, true))
	mat.set_shader_parameter("normal_tex", _load_texture_robust(nrm_p, _fallback_normal, true))
	mat.set_shader_parameter("rough_tex", _load_texture_robust(rgh_p, _fallback_rough, true))
	mat.set_shader_parameter("uv_scale", uv_scale)
	mat.set_shader_parameter("tint", tint)
	if alpha_cutout:
		mat.set_shader_parameter("alpha_cutout", true)
	mat.set_shader_parameter("normal_strength", 0.44 if double_sided else 0.48)
	mat.set_shader_parameter("specular_strength", 0.10 if double_sided else 0.12)
	mat.set_shader_parameter("roughness_min", 0.48)
	mat.set_shader_parameter("shadow_warmth", 0.11)
	mat.set_shader_parameter("emissive_strength", emissive)
	mat.set_shader_parameter("emissive_color", emissive_color)
	mat.set_shader_parameter("fade_alpha", 1.0)
	mat.set_meta(META_MAT_KEY, cache_key)
	_mat_cache[cache_key] = mat
	return mat


func get_cutaway_world_mat(
	tex_key: String,
	uv_scale: Vector2 = Vector2.ONE,
	tint: Color = Color.WHITE,
	double_sided: bool = false,
	emissive: float = 0.0
) -> ShaderMaterial:
	_ensure_fallbacks()
	_ensure_single_world_shaders()
	var clean_key := tex_key.trim_suffix(".png")
	var mat := ShaderMaterial.new()
	mat.shader = _world_single_db_shader if double_sided else _world_single_cb_shader
	var base_p := _resolve_world_tex_path(clean_key + ".png")
	var nrm_p := _resolve_world_tex_path(clean_key + "_normal.png")
	var rgh_p := _resolve_world_tex_path(clean_key + "_rough.png")
	mat.set_shader_parameter("albedo_tex", _load_texture_robust(base_p, _fallback_white, true))
	mat.set_shader_parameter("normal_tex", _load_texture_robust(nrm_p, _fallback_normal, true))
	mat.set_shader_parameter("rough_tex", _load_texture_robust(rgh_p, _fallback_rough, true))
	mat.set_shader_parameter("uv_scale", uv_scale)
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("normal_strength", 0.44 if double_sided else 0.46)
	mat.set_shader_parameter("specular_strength", 0.10 if double_sided else 0.12)
	mat.set_shader_parameter("roughness_min", 0.48)
	mat.set_shader_parameter("shadow_warmth", 0.11)
	mat.set_shader_parameter("emissive_strength", emissive)
	mat.set_shader_parameter("fade_alpha", 1.0)
	mat.set_meta(META_MAT_KEY, "R29CUT_%s_%s" % [clean_key, str(double_sided)])
	return mat


func get_foliage_mat(
	albedo_tex: Texture2D,
	normal_tex: Texture2D = null,
	rough_tex: Texture2D = null,
	tint: Color = Color.WHITE,
	alpha_cutout: bool = true,
	wind_sway: float = 0.010
) -> ShaderMaterial:
	_ensure_fallbacks()
	if _foliage_shader == null:
		_foliage_shader = _get_shader(SHADER_R29_FOLIAGE)
	var mat := ShaderMaterial.new()
	if _foliage_shader != null:
		mat.shader = _foliage_shader
	mat.set_shader_parameter("albedo_tex", albedo_tex if albedo_tex != null else _fallback_white)
	mat.set_shader_parameter("normal_tex", normal_tex if normal_tex != null else _fallback_normal)
	mat.set_shader_parameter("rough_tex", rough_tex if rough_tex != null else _fallback_rough)
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("alpha_cutout", alpha_cutout)
	mat.set_shader_parameter("normal_strength", 0.46)
	mat.set_shader_parameter("roughness_base", 0.86)
	mat.set_shader_parameter("wind_sway", wind_sway)
	return mat


# ---------------------------------------------------------------------------
# Round 29 Circular Town & Rotated Solid-Collision Geometry Helpers
# Angle convention: ang_deg = 0 (+X), 90 (+Z South), -90 (-Z North), 180 (-X West)
# x = r * cos(rad), z = r * sin(rad)
# ---------------------------------------------------------------------------
func _build_annulus_sector_mesh(
	r_inner: float,
	r_outer: float,
	y_bot: float,
	y_top: float,
	ang0_rad: float,
	ang1_rad: float,
	segs: int,
	tile_m: float,
	uv_radial: bool,
	mat: Material
) -> ArrayMesh:
	var r_in := maxf(0.0, minf(r_inner, r_outer))
	var r_out := maxf(r_in + 0.04, maxf(r_inner, r_outer))
	var safe_tile := maxf(0.25, tile_m)
	var n_segs := maxi(3, segs)
	var span := ang1_rad - ang0_rad
	var full_circle := absf(span - TAU) < 0.002

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var arc_len_mid := ((r_in + r_out) * 0.5) * absf(span)
	var rad_span := r_out - r_in
	var height := y_top - y_bot
	var v_h := maxf(0.10, height / safe_tile)

	for i in range(n_segs):
		var t0 := float(i) / float(n_segs)
		var t1 := float(i + 1) / float(n_segs)
		var a0 := lerpf(ang0_rad, ang1_rad, t0)
		var a1 := lerpf(ang0_rad, ang1_rad, t1)
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))

		var o0_t := Vector3(d0.x * r_out, y_top, d0.z * r_out)
		var o1_t := Vector3(d1.x * r_out, y_top, d1.z * r_out)
		var o0_b := Vector3(d0.x * r_out, y_bot, d0.z * r_out)
		var o1_b := Vector3(d1.x * r_out, y_bot, d1.z * r_out)

		var u_arc0 := t0 * (arc_len_mid / safe_tile)
		var u_arc1 := t1 * (arc_len_mid / safe_tile)
		var u_out0 := t0 * (r_out * absf(span) / safe_tile)
		var u_out1 := t1 * (r_out * absf(span) / safe_tile)
		var u_in0 := t0 * (r_in * absf(span) / safe_tile)
		var u_in1 := t1 * (r_in * absf(span) / safe_tile)

		if r_in <= 0.001:
			var c_t := Vector3(0.0, y_top, 0.0)
			var c_b := Vector3(0.0, y_bot, 0.0)
			var uv_c := Vector2(u_arc0, 0.0) if uv_radial else Vector2(0.0, 0.0)
			var uv_o0 := Vector2(u_arc0, rad_span / safe_tile) if uv_radial else Vector2(o0_t.x / safe_tile, o0_t.z / safe_tile)
			var uv_o1 := Vector2(u_arc1, rad_span / safe_tile) if uv_radial else Vector2(o1_t.x / safe_tile, o1_t.z / safe_tile)
			_emit_tri_uv(st, c_t, o0_t, o1_t, Vector3(0.0, 1.0, 0.0), uv_c, uv_o0, uv_o1)
			_emit_tri_uv(st, c_b, o1_b, o0_b, Vector3(0.0, -1.0, 0.0), uv_c, uv_o1, uv_o0)
		else:
			var i0_t := Vector3(d0.x * r_in, y_top, d0.z * r_in)
			var i1_t := Vector3(d1.x * r_in, y_top, d1.z * r_in)
			var i0_b := Vector3(d0.x * r_in, y_bot, d0.z * r_in)
			var i1_b := Vector3(d1.x * r_in, y_bot, d1.z * r_in)

			var uv_i0 := Vector2(u_arc0, 0.0) if uv_radial else Vector2(i0_t.x / safe_tile, i0_t.z / safe_tile)
			var uv_o0 := Vector2(u_arc0, rad_span / safe_tile) if uv_radial else Vector2(o0_t.x / safe_tile, o0_t.z / safe_tile)
			var uv_o1 := Vector2(u_arc1, rad_span / safe_tile) if uv_radial else Vector2(o1_t.x / safe_tile, o1_t.z / safe_tile)
			var uv_i1 := Vector2(u_arc1, 0.0) if uv_radial else Vector2(i1_t.x / safe_tile, i1_t.z / safe_tile)

			_emit_quad_uv(st, i0_t, o0_t, o1_t, i1_t, Vector3(0.0, 1.0, 0.0), uv_i0, uv_o0, uv_o1, uv_i1)
			_emit_quad_uv(st, i1_b, o1_b, o0_b, i0_b, Vector3(0.0, -1.0, 0.0), uv_i1, uv_o1, uv_o0, uv_i0)

			var n_in := -((d0 + d1) * 0.5).normalized()
			_emit_quad_uv(
				st, i0_b, i0_t, i1_t, i1_b, n_in,
				Vector2(u_in0, v_h), Vector2(u_in0, 0.0), Vector2(u_in1, 0.0), Vector2(u_in1, v_h)
			)

		var n_out := ((d0 + d1) * 0.5).normalized()
		_emit_quad_uv(
			st, o1_b, o1_t, o0_t, o0_b, n_out,
			Vector2(u_out1, v_h), Vector2(u_out1, 0.0), Vector2(u_out0, 0.0), Vector2(u_out0, v_h)
		)

	if not full_circle:
		var d_s := Vector3(cos(ang0_rad), 0.0, sin(ang0_rad))
		var d_e := Vector3(cos(ang1_rad), 0.0, sin(ang1_rad))
		var n_start := Vector3(sin(ang0_rad), 0.0, -cos(ang0_rad)).normalized()
		var n_end := Vector3(-sin(ang1_rad), 0.0, cos(ang1_rad)).normalized()
		var v_r := maxf(0.10, rad_span / safe_tile)

		var si_t := Vector3(d_s.x * r_in, y_top, d_s.z * r_in)
		var si_b := Vector3(d_s.x * r_in, y_bot, d_s.z * r_in)
		var so_t := Vector3(d_s.x * r_out, y_top, d_s.z * r_out)
		var so_b := Vector3(d_s.x * r_out, y_bot, d_s.z * r_out)
		_emit_quad_uv(st, so_b, so_t, si_t, si_b, n_start,
			Vector2(0.0, v_h), Vector2(0.0, 0.0), Vector2(v_r, 0.0), Vector2(v_r, v_h))

		var ei_t := Vector3(d_e.x * r_in, y_top, d_e.z * r_in)
		var ei_b := Vector3(d_e.x * r_in, y_bot, d_e.z * r_in)
		var eo_t := Vector3(d_e.x * r_out, y_top, d_e.z * r_out)
		var eo_b := Vector3(d_e.x * r_out, y_bot, d_e.z * r_out)
		_emit_quad_uv(st, ei_b, ei_t, eo_t, eo_b, n_end,
			Vector2(0.0, v_h), Vector2(0.0, 0.0), Vector2(v_r, 0.0), Vector2(v_r, v_h))

	st.generate_tangents()
	var mesh := st.commit()
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)
	return mesh


func add_annulus_sector(
	parent: Node3D,
	node_name: String,
	center_y: float,
	r_inner: float,
	r_outer: float,
	thickness: float,
	ang0_deg: float,
	ang1_deg: float,
	segs: int,
	tex_key: String,
	tile_m: float = 4.0,
	tint: Color = Color.WHITE,
	add_col: bool = true,
	col_layer: int = LAYER_WALKABLE,
	uv_radial: bool = false
) -> MeshInstance3D:
	var a_min_deg := minf(ang0_deg, ang1_deg)
	var a_max_deg := maxf(ang0_deg, ang1_deg)
	if absf(a_max_deg - a_min_deg) < 0.1:
		a_max_deg = a_min_deg + 1.0
	var ang0 := deg_to_rad(a_min_deg)
	var ang1 := deg_to_rad(a_max_deg)
	var thick := maxf(0.04, thickness)
	var r_in := maxf(0.0, minf(r_inner, r_outer))
	var r_out := maxf(r_in + 0.04, maxf(r_inner, r_outer))
	var n_segs := maxi(3, segs)

	var mat := get_world_mat(tex_key, Vector2.ONE, tint, false, false)
	var mesh := _build_annulus_sector_mesh(r_in, r_out, -thick, 0.0, ang0, ang1, n_segs, tile_m, uv_radial, mat)

	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = Vector3(0.0, center_y, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	_register_mesh_for_batch(mi, true)

	if add_col:
		var sb := StaticBody3D.new()
		sb.name = node_name + "_Col"
		sb.collision_layer = col_layer
		sb.collision_mask = 0
		var full_circle := absf((ang1 - ang0) - TAU) < 0.002
		if r_in <= 0.001 and full_circle:
			var cs := CollisionShape3D.new()
			var cy := CylinderShape3D.new()
			cy.radius = r_out
			cy.height = thick
			cs.shape = cy
			cs.position = Vector3(0.0, -thick * 0.5, 0.0)
			sb.add_child(cs)
		else:
			for i in range(n_segs):
				var t0 := float(i) / float(n_segs)
				var t1 := float(i + 1) / float(n_segs)
				var a0 := lerpf(ang0, ang1, t0)
				var a1 := lerpf(ang0, ang1, t1)
				var d0 := Vector3(cos(a0), 0.0, sin(a0))
				var d1 := Vector3(cos(a1), 0.0, sin(a1))
				var pts := PackedVector3Array()
				if r_in <= 0.001:
					pts = PackedVector3Array([
						Vector3(0.0, 0.0, 0.0), d0 * r_out, d1 * r_out,
						Vector3(0.0, -thick, 0.0), d0 * r_out + Vector3(0.0, -thick, 0.0), d1 * r_out + Vector3(0.0, -thick, 0.0)
					])
				else:
					pts = PackedVector3Array([
						d0 * r_in, d0 * r_out, d1 * r_out, d1 * r_in,
						d0 * r_in + Vector3(0.0, -thick, 0.0),
						d0 * r_out + Vector3(0.0, -thick, 0.0),
						d1 * r_out + Vector3(0.0, -thick, 0.0),
						d1 * r_in + Vector3(0.0, -thick, 0.0),
					])
				var shp := ConvexPolygonShape3D.new()
				shp.points = pts
				var cs := CollisionShape3D.new()
				cs.name = "SecCol_%d" % i
				cs.shape = shp
				sb.add_child(cs)
		mi.add_child(sb)
		_register_collider_for_batch(sb, true)

	return mi


func add_curved_wall(
	parent: Node3D,
	node_name: String,
	base_y: float,
	radius: float,
	wall_thickness: float,
	height: float,
	ang0_deg: float,
	ang1_deg: float,
	segs: int,
	tex_key: String,
	tile_m: float = 4.0,
	tint: Color = Color.WHITE,
	add_col: bool = true,
	col_layer: int = LAYER_SOLID,
	with_cap: bool = true,
	cap_tex: String = "curb_stone"
) -> Node3D:
	var a_min_deg := minf(ang0_deg, ang1_deg)
	var a_max_deg := maxf(ang0_deg, ang1_deg)
	if absf(a_max_deg - a_min_deg) < 0.1:
		a_max_deg = a_min_deg + 1.0
	var ang0 := deg_to_rad(a_min_deg)
	var ang1 := deg_to_rad(a_max_deg)
	var n_segs := maxi(3, segs)
	var h := maxf(0.10, height)
	var wt := maxf(0.12, wall_thickness)
	var r_in := maxf(0.10, radius - wt * 0.5)
	var r_out := radius + wt * 0.5

	var root := Node3D.new()
	root.name = node_name
	root.position = Vector3(0.0, base_y, 0.0)
	parent.add_child(root)

	var cap_h := 0.16 if (with_cap and h > 0.36) else 0.0
	var body_top := h - cap_h

	var wall_mat := get_world_mat(tex_key, Vector2.ONE, tint, false, false)
	var wall_mesh := _build_annulus_sector_mesh(r_in, r_out, 0.0, body_top, ang0, ang1, n_segs, tile_m, true, wall_mat)
	var mi := MeshInstance3D.new()
	mi.name = "WallBody"
	mi.mesh = wall_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	root.add_child(mi)
	_register_mesh_for_batch(mi, true)

	if cap_h > 0.001:
		var cap_mat := get_world_mat(cap_tex, Vector2.ONE, tint, false, false)
		var cap_mesh := _build_annulus_sector_mesh(maxf(0.05, r_in - 0.06), r_out + 0.06, body_top, h, ang0, ang1, n_segs, tile_m, true, cap_mat)
		var cap_mi := MeshInstance3D.new()
		cap_mi.name = "WallCap"
		cap_mi.mesh = cap_mesh
		cap_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		cap_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		root.add_child(cap_mi)
		_register_mesh_for_batch(cap_mi, true)

	if add_col:
		var eff_layer := col_layer
		if (col_layer & LAYER_SOLID) != 0 and h >= 2.6:
			eff_layer = col_layer | LAYER_CAMERA_WALL
		var sb := StaticBody3D.new()
		sb.name = node_name + "_Col"
		sb.collision_layer = eff_layer
		sb.collision_mask = 0
		for i in range(n_segs):
			var a_s := lerpf(ang0, ang1, float(i) / float(n_segs))
			var a_e := lerpf(ang0, ang1, float(i + 1) / float(n_segs))
			var a_mid := (a_s + a_e) * 0.5
			var da := a_e - a_s
			var chord := 2.0 * r_out * sin(da * 0.5)
			var bx := BoxShape3D.new()
			bx.size = Vector3(wt, h, maxf(0.12, chord))
			var cs := CollisionShape3D.new()
			cs.name = "SegCol_%d" % i
			cs.shape = bx
			cs.position = Vector3(cos(a_mid) * radius, h * 0.5, sin(a_mid) * radius)
			cs.rotation.y = -a_mid
			sb.add_child(cs)
		root.add_child(sb)
		_register_collider_for_batch(sb, true)

	return root


func add_solid_prop_box(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	rot_deg: Vector3,
	tex_key: String,
	tile_m: float = 2.5,
	tint: Color = Color.WHITE,
	col_layer: int = LAYER_SOLID,
	static_batch: bool = true
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = make_box_mesh(size, tex_key, tile_m, tint)
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	_register_mesh_for_batch(mi, static_batch)

	var eff_layer := col_layer
	if (col_layer & LAYER_SOLID) != 0 and size.y >= 2.6:
		eff_layer = col_layer | LAYER_CAMERA_WALL
	var sb := add_box_collider(mi, size, eff_layer, node_name + "_Col")
	_register_collider_for_batch(sb, static_batch)
	return mi


func add_solid_cylinder(
	parent: Node3D,
	node_name: String,
	base_pos: Vector3,
	radius: float,
	height: float,
	tex_key: String,
	segs: int = 10,
	tile_m: float = 2.5,
	tint: Color = Color.WHITE,
	col_layer: int = LAYER_SOLID,
	static_batch: bool = true
) -> MeshInstance3D:
	var eff_layer := col_layer
	if (col_layer & LAYER_SOLID) != 0 and height >= 2.6:
		eff_layer = col_layer | LAYER_CAMERA_WALL
	return add_cylinder_pillar(
		parent, node_name, base_pos, radius, height,
		tex_key, segs, tile_m, tint, true, eff_layer, static_batch
	)
