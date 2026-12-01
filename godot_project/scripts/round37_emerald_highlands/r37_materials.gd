extends R36Materials
class_name R37Materials

## Round 37 Windchime Emerald Valley & Cloudcliff Highlands Materials.
## - Prioritizes Round 37 8-column monster sprite sheets in `R37_CHARS_DIR` with
##   strict Mip-0 (`clear_mipmaps()`) ImageTexture loading, falling back to `super`.
## - Exposes golden-amber & sky-blue windbell flower MultiMesh materials plus lush
##   emerald highland grass materials built on `r33_grass_blades_3d.gdshader`.

const R37_CHARS_DIR: String = "res://assets/round37_emerald_highlands/sprites/chars"

var _r37_flower_mats: Dictionary = {}


func get_char_sheet_texture(char_key: String) -> Texture2D:
	_ensure_fallbacks()
	var fn: String = char_key + "_sheet.png"
	var p37: String = R37_CHARS_DIR.path_join(fn)
	if _res_exists_on_disk(p37):
		var tex: Texture2D = _load_texture_robust(p37, _fallback_white, false)
		if tex != null and not tex.has_mipmaps():
			return tex
		var abs_p: String = ProjectSettings.globalize_path(p37)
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
				clean_tex.set_meta(META_TEX_PATH, p37)
				_tex_cache[p37 + "|nomip"] = clean_tex
				return clean_tex
		return tex
	return super.get_char_sheet_texture(char_key)


func get_highlands_flower_blades_3d_mat(color_variant: String = "amber") -> ShaderMaterial:
	var key: String = color_variant.strip_edges().to_lower()
	if key == "blue":
		key = "sky"
	elif key != "sky" and key != "meadow":
		key = "amber"

	if _r37_flower_mats.has(key):
		return _r37_flower_mats[key] as ShaderMaterial

	_ensure_fallbacks()
	var sh: Shader = _get_shader(SHADER_R33_GRASS_BLADES)
	var mat: ShaderMaterial = ShaderMaterial.new()
	if sh != null:
		mat.shader = sh

	var grass_p: String = _resolve_world_tex_path("r36_outskirts_meadow_grass.png")
	var grass_tex: Texture2D = _load_texture_robust(grass_p, _fallback_white, true)
	var is_flower: bool = (key != "meadow")

	mat.set_shader_parameter("is_flower_mode", is_flower)
	mat.set_shader_parameter("ground_grass_tex", grass_tex)
	mat.set_shader_parameter("ground_tile_m", 4.4)
	if key == "sky":
		mat.set_shader_parameter("tip_tint", Color(0.44, 0.76, 0.98))
		mat.set_shader_parameter("wind_strength", 0.074)
		mat.set_shader_parameter("wind_speed", 1.72)
	elif key == "meadow":
		mat.set_shader_parameter("tip_tint", Color(0.42, 0.74, 0.28))
		mat.set_shader_parameter("wind_strength", 0.090)
		mat.set_shader_parameter("wind_speed", 1.88)
	else:
		mat.set_shader_parameter("tip_tint", Color(0.98, 0.80, 0.24))
		mat.set_shader_parameter("wind_strength", 0.074)
		mat.set_shader_parameter("wind_speed", 1.72)

	mat.set_shader_parameter("fade_start", 68.0)
	mat.set_shader_parameter("fade_end", 104.0)
	mat.set_meta(META_MAT_KEY, "R37_HIGHLANDS_%s_3D" % key.to_upper())
	_r37_flower_mats[key] = mat
	return mat


func get_highlands_bronze_mat(dark_patina: bool = false) -> ShaderMaterial:
	_ensure_fallbacks()
	var col: Color = Color(0.36, 0.31, 0.24) if dark_patina else Color(0.62, 0.49, 0.29)
	return get_world_mat("r36_ruins_carved_stone", Vector2.ONE, col, false, false, 0.0, Color.BLACK)
