extends R37Materials
class_name R38Materials

## Round 38 Heroic Sprite, Anti-Distortion Tilted Billboard & Occluded Silhouette Material Library.
## - Prioritizes Round 38 1024x512 (8x4 x 128px) hero sprite sheets in `R38_CHARS_DIR` with strict
##   Mip-0 (`clear_mipmaps()`) RGBA8 ImageTexture loading, falling back cleanly to `super` (R37..R25).
## - Upgrades `get_battle_sprite_mat(tex)` to use `r38_hd2d_sprite.gdshader` (foot-anchored tilt-back,
##   tight anti-distortion clamps, horizontal hit-shake, punchy ink-preserving hit-flash).
## - Provides `get_occluded_silhouette_mat(tex)` using `r38_occluded_silhouette.gdshader` (Reverse-Z
##   safe opaque depth comparison + 1.6px inner rim silhouette behind solid buildings/towers).

const R38_CHARS_DIR: String = "res://assets/round38_heroes/sprites/chars"
const R38_SOUTH_CHARS_DIR: String = "res://assets/round38_south_bay/sprites/chars"
const SHADER_R38_SPRITE: String = "res://shaders/round38_polish/r38_hd2d_sprite.gdshader"
const SHADER_R38_OCCLUDED_SILHOUETTE: String = "res://shaders/round38_polish/r38_occluded_silhouette.gdshader"

const PRELOAD_R38_SPRITE_SHADER: Shader = preload("res://shaders/round38_polish/r38_hd2d_sprite.gdshader")
const PRELOAD_R38_SILHOUETTE_SHADER: Shader = preload("res://shaders/round38_polish/r38_occluded_silhouette.gdshader")


func _detect_sheet_hframes(tex: Texture2D, hframes: int, vframes: int) -> int:
	if hframes > 0:
		return hframes
	if tex == null:
		return 6
	var vf: int = maxi(1, vframes)
	var th: int = tex.get_height()
	var tw: int = tex.get_width()
	if th >= vf * 48 and tw >= 48:
		var cell_h: int = maxi(48, int(round(float(th) / float(vf))))
		return maxi(1, int(round(float(tw) / float(cell_h))))
	return 8 if tw >= 700 else 6


func get_char_sheet_texture(char_key: String) -> Texture2D:
	_ensure_fallbacks()
	var fn: String = char_key + "_sheet.png"
	for dir_cand: String in [R38_CHARS_DIR, R38_SOUTH_CHARS_DIR]:
		var p38: String = dir_cand.path_join(fn)
		var cache_key: String = p38 + "|nomip"
		if _tex_cache.has(cache_key):
			return _tex_cache[cache_key] as Texture2D

		var abs_p: String = ProjectSettings.globalize_path(p38)
		if FileAccess.file_exists(abs_p):
			var img: Image = Image.load_from_file(abs_p)
			if img != null and not img.is_empty():
				if img.is_compressed():
					img.decompress()
				if img.has_mipmaps():
					img.clear_mipmaps()
				if img.get_format() != Image.FORMAT_RGBA8:
					img.convert(Image.FORMAT_RGBA8)
				var clean_tex: ImageTexture = ImageTexture.create_from_image(img)
				clean_tex.set_meta(META_TEX_PATH, p38)
				_tex_cache[cache_key] = clean_tex
				return clean_tex

		if _res_exists_on_disk(p38):
			var tex: Texture2D = _load_texture_robust(p38, _fallback_white, false)
			if tex != null and not tex.has_mipmaps():
				_tex_cache[cache_key] = tex
				return tex
			if tex != null:
				var rimg: Image = tex.get_image()
				if rimg != null and not rimg.is_empty():
					if rimg.is_compressed():
						rimg.decompress()
					if rimg.has_mipmaps():
						rimg.clear_mipmaps()
					if rimg.get_format() != Image.FORMAT_RGBA8:
						rimg.convert(Image.FORMAT_RGBA8)
					var clean_rtex: ImageTexture = ImageTexture.create_from_image(rimg)
					clean_rtex.set_meta(META_TEX_PATH, p38)
					_tex_cache[cache_key] = clean_rtex
					return clean_rtex
				return tex

	return super.get_char_sheet_texture(char_key)


func get_battle_sprite_mat(
	tex: Texture2D,
	hframes: int = -1,
	vframes: int = 4,
	emissive: float = 0.0
) -> ShaderMaterial:
	_ensure_fallbacks()
	var use_tex: Texture2D = tex if tex != null else _fallback_white
	var vf: int = maxi(1, vframes)
	var det_hf: int = _detect_sheet_hframes(use_tex, hframes, vf)

	var sh: Shader = PRELOAD_R38_SPRITE_SHADER
	if sh == null:
		sh = _get_shader(SHADER_R38_SPRITE)
	var using_r38: bool = (sh != null)
	if sh == null:
		sh = _get_shader(SHADER_R36_BATTLE_SPRITE)
	if sh == null:
		sh = _get_shader(SHADER_R30_SPRITE)
	if sh == null:
		sh = _get_shader(SHADER_R28_SPRITE)

	var mat: ShaderMaterial = ShaderMaterial.new()
	if sh != null:
		mat.shader = sh
	mat.set_shader_parameter("sprite_tex", use_tex)
	mat.set_shader_parameter("hframes", maxi(1, det_hf))
	mat.set_shader_parameter("vframes", vf)
	mat.set_shader_parameter("frame_col", 0)
	mat.set_shader_parameter("frame_row", 0)
	mat.set_shader_parameter("flip_h", false)
	mat.set_shader_parameter("billboard_y", true)
	mat.set_shader_parameter("alpha_scissor", 0.5)
	mat.set_shader_parameter("emissive_strength", emissive)
	mat.set_shader_parameter("backlight_wrap", 0.10)
	mat.set_shader_parameter("rim_strength", 0.10)
	mat.set_shader_parameter("ambient_lift", 0.0)
	mat.set_shader_parameter("tint", Color.WHITE)
	mat.set_shader_parameter("hit_flash", 0.0)
	mat.set_shader_parameter("hit_flash_color", Color(1.0, 0.94, 0.78))
	mat.set_shader_parameter("action_lean", 0.0)
	mat.set_shader_parameter("action_squash", 1.0)
	mat.set_shader_parameter("aura_rim_strength", 0.0)
	mat.set_shader_parameter("aura_rim_color", Color(0.32, 0.95, 1.0))
	if using_r38:
		mat.set_shader_parameter("tilt_back_rad", 0.0)
		mat.set_shader_parameter("hit_shake_x", 0.0)
	return mat


func get_occluded_silhouette_mat(
	tex: Texture2D,
	hframes: int = -1,
	vframes: int = 4,
	fill_col: Color = Color(0.32, 0.84, 1.0, 0.38),
	rim_col: Color = Color(1.0, 0.90, 0.52, 0.88)
) -> ShaderMaterial:
	_ensure_fallbacks()
	var use_tex: Texture2D = tex if tex != null else _fallback_white
	var vf: int = maxi(1, vframes)
	var det_hf: int = _detect_sheet_hframes(use_tex, hframes, vf)

	var sh: Shader = PRELOAD_R38_SILHOUETTE_SHADER
	if sh == null:
		sh = _get_shader(SHADER_R38_OCCLUDED_SILHOUETTE)

	var mat: ShaderMaterial = ShaderMaterial.new()
	if sh != null:
		mat.shader = sh
	mat.render_priority = 4
	mat.set_shader_parameter("sprite_tex", use_tex)
	mat.set_shader_parameter("hframes", maxi(1, det_hf))
	mat.set_shader_parameter("vframes", vf)
	mat.set_shader_parameter("frame_col", 0)
	mat.set_shader_parameter("frame_row", 0)
	mat.set_shader_parameter("flip_h", false)
	mat.set_shader_parameter("billboard_y", true)
	mat.set_shader_parameter("tilt_back_rad", 0.0)
	mat.set_shader_parameter("hit_shake_x", 0.0)
	mat.set_shader_parameter("action_lean", 0.0)
	mat.set_shader_parameter("action_squash", 1.0)
	mat.set_shader_parameter("alpha_scissor", 0.5)
	mat.set_shader_parameter("fill_color", fill_col)
	mat.set_shader_parameter("rim_color", rim_col)
	mat.set_shader_parameter("depth_bias_m", 0.30)
	return mat


func get_r38_material_info() -> Dictionary:
	var r38_heroes_on_disk: int = 0
	for hk: String in ["aren", "baron", "lina", "mia"]:
		var abs_p: String = ProjectSettings.globalize_path(R38_CHARS_DIR.path_join(hk + "_sheet.png"))
		if FileAccess.file_exists(abs_p):
			r38_heroes_on_disk += 1
	return {
		"r38_hero_sheets_on_disk": r38_heroes_on_disk,
		"r38_sprite_shader_ok": PRELOAD_R38_SPRITE_SHADER != null,
		"r38_silhouette_shader_ok": PRELOAD_R38_SILHOUETTE_SHADER != null,
	}
