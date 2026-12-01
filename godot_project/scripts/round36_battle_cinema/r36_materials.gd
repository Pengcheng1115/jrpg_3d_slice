extends R35Materials
class_name R36Materials

## Round 36 Outskirts 1K CC0 PBR, 8-Col Mip-0 Battle Sprite & Battle Shader Material Library.
## - Prioritizes Round 36 8-column combat sprite sheets in `R36_CHARS_DIR` with strict
##   Mip-0 (`clear_mipmaps()`) ImageTexture loading, falling back cleanly to `super` (R35->R34...).
## - Registers 6 R36 Outskirts 1K CC0 PBR texture triplets in `R36_TEX_DIR` so they flow
##   through `r33_world_relief.gdshader` (parallax stone/cliff + stochastic meadow/dirt)
##   AND keep full 1024x1024 resolution across spatial batch chunks (not downscaled to 128px!).
## - Gracefully falls back to matching R33 textures if any R36 PNG is not yet present on disk.
## - Exposes `get_battle_sprite_mat(tex)` loading `r36_hd2d_battle_sprite.gdshader`
##   (falling back cleanly to `r30_hd2d_sprite.gdshader` if absent).

const R36_CHARS_DIR: String = "res://assets/round36_battle_cinema/sprites/chars"
const R36_TEX_DIR: String = "res://assets/round36_battle_cinema/textures"
const SHADER_R36_BATTLE_SPRITE: String = "res://shaders/round36_battle_cinema/r36_hd2d_battle_sprite.gdshader"

const R36_OUTSKIRTS_TEXTURE_KEYS: Array[String] = [
	"r36_outskirts_meadow_grass",
	"r36_outskirts_dirt_edge",
	"r36_outskirts_cobble_road",
	"r36_ruins_flagstone_weathered",
	"r36_ruins_carved_stone",
	"r36_outskirts_cliff_rock",
]

const R36_TEX_FALLBACKS: Dictionary = {
	"r36_outskirts_meadow_grass": "grass_terrace_wheat",
	"r36_outskirts_dirt_edge": "dirt_path_moss",
	"r36_outskirts_cobble_road": "cobble_street",
	"r36_ruins_flagstone_weathered": "plaza_flagstone",
	"r36_ruins_carved_stone": "stone_foundation",
	"r36_outskirts_cliff_rock": "cliff_rock_strata",
}

const R36_STONE_PARALLAX_KEYS: Dictionary = {
	"r36_outskirts_cobble_road": 0.036,
	"r36_ruins_flagstone_weathered": 0.030,
	"r36_ruins_carved_stone": 0.034,
	"r36_outskirts_cliff_rock": 0.034,
}

var _r36_loaded_base_keys: Dictionary = {}
var _r36_grass_blades_mat: ShaderMaterial = null
var _r36_wildflowers_mat: ShaderMaterial = null


func get_char_sheet_texture(char_key: String) -> Texture2D:
	_ensure_fallbacks()
	var fn: String = char_key + "_sheet.png"
	var p36: String = R36_CHARS_DIR.path_join(fn)
	if _res_exists_on_disk(p36):
		var tex: Texture2D = _load_texture_robust(p36, _fallback_white, false)
		if tex != null and not tex.has_mipmaps():
			return tex
		var abs_p: String = ProjectSettings.globalize_path(p36)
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
				clean_tex.set_meta(META_TEX_PATH, p36)
				_tex_cache[p36 + "|nomip"] = clean_tex
				return clean_tex
		return tex
	return super.get_char_sheet_texture(char_key)


func _strip_world_tex_suffix(filename: String) -> Array[String]:
	var stem: String = filename.trim_suffix(".png")
	var suffix: String = ".png"
	if stem.ends_with("_normal"):
		stem = stem.trim_suffix("_normal")
		suffix = "_normal.png"
	elif stem.ends_with("_rough"):
		stem = stem.trim_suffix("_rough")
		suffix = "_rough.png"
	return [stem, suffix]


func _resolve_world_tex_path(filename: String) -> String:
	var parts: Array[String] = _strip_world_tex_suffix(filename)
	var base_k: String = parts[0]
	var suffix: String = parts[1]

	var p36: String = R36_TEX_DIR.path_join(filename)
	if _res_exists_on_disk(p36):
		_r36_loaded_base_keys[base_k] = true
		return p36

	if R36_TEX_FALLBACKS.has(base_k):
		var fb_key: String = str(R36_TEX_FALLBACKS[base_k])
		return super._resolve_world_tex_path(fb_key + suffix)

	return super._resolve_world_tex_path(filename)


func _classify_for_mega_batch(mat: Material) -> Dictionary:
	# Preserve full 1024x1024 CC0 PBR resolution on R36 outskirts materials by routing them
	# through flush_batch()'s same-material chunk merging (`kind: "fallback"`) instead of
	# downscaling into the 128x128 Texture2DArray.
	if mat is ShaderMaterial:
		var sm: ShaderMaterial = mat as ShaderMaterial
		var atex: Texture2D = sm.get_shader_parameter("albedo_tex") as Texture2D
		if atex != null:
			var ap: String = str(atex.get_meta(META_TEX_PATH, atex.resource_path))
			if R36_TEX_DIR in ap:
				return {"kind": "fallback", "mat": mat, "mkey": _canonical_mat_key(mat)}
	return super._classify_for_mega_batch(mat)


func get_world_mat(
	tex_key: String,
	uv_scale: Vector2 = Vector2.ONE,
	tint: Color = Color.WHITE,
	alpha_cutout: bool = false,
	double_sided: bool = false,
	emissive: float = 0.0,
	emissive_color: Color = Color(1.0, 0.86, 0.56)
) -> ShaderMaterial:
	var mat: ShaderMaterial = super.get_world_mat(
		tex_key, uv_scale, tint, alpha_cutout, double_sided, emissive, emissive_color
	)
	var clean_key: String = tex_key.trim_suffix(".png")
	if mat != null and R36_STONE_PARALLAX_KEYS.has(clean_key):
		mat.set_shader_parameter("normal_strength", 0.80)
		mat.set_shader_parameter("parallax_depth", float(R36_STONE_PARALLAX_KEYS[clean_key]))
	return mat


func get_cutaway_world_mat(
	tex_key: String,
	uv_scale: Vector2 = Vector2.ONE,
	tint: Color = Color.WHITE,
	double_sided: bool = false,
	emissive: float = 0.0
) -> ShaderMaterial:
	var mat: ShaderMaterial = super.get_cutaway_world_mat(
		tex_key, uv_scale, tint, double_sided, emissive
	)
	var clean_key: String = tex_key.trim_suffix(".png")
	if mat != null and R36_STONE_PARALLAX_KEYS.has(clean_key):
		mat.set_shader_parameter("normal_strength", 0.80)
		mat.set_shader_parameter("parallax_depth", float(R36_STONE_PARALLAX_KEYS[clean_key]))
	return mat


func get_outskirts_grass_blades_3d_mat(is_flower: bool = false) -> ShaderMaterial:
	if is_flower and _r36_wildflowers_mat != null:
		return _r36_wildflowers_mat
	if not is_flower and _r36_grass_blades_mat != null:
		return _r36_grass_blades_mat

	_ensure_fallbacks()
	var sh: Shader = _get_shader(SHADER_R33_GRASS_BLADES)
	var mat: ShaderMaterial = ShaderMaterial.new()
	if sh != null:
		mat.shader = sh

	var grass_p: String = _resolve_world_tex_path("r36_outskirts_meadow_grass.png")
	var grass_tex: Texture2D = _load_texture_robust(grass_p, _fallback_white, true)
	mat.set_shader_parameter("is_flower_mode", is_flower)
	mat.set_shader_parameter("ground_grass_tex", grass_tex)
	mat.set_shader_parameter("ground_tile_m", 4.4)
	mat.set_shader_parameter("tip_tint", Color(0.56, 0.72, 0.25))
	mat.set_shader_parameter("wind_strength", 0.068 if is_flower else 0.090)
	mat.set_shader_parameter("wind_speed", 1.75 if is_flower else 1.90)
	mat.set_shader_parameter("fade_start", 34.0)
	mat.set_shader_parameter("fade_end", 54.0)
	mat.set_meta(META_MAT_KEY, "R36_OUTSKIRTS_FLOWERS_3D" if is_flower else "R36_OUTSKIRTS_GRASS_3D")

	if is_flower:
		_r36_wildflowers_mat = mat
	else:
		_r36_grass_blades_mat = mat
	return mat


func get_battle_sprite_mat(
	tex: Texture2D,
	hframes: int = -1,
	vframes: int = 4,
	emissive: float = 0.0
) -> ShaderMaterial:
	_ensure_fallbacks()
	var use_tex: Texture2D = tex if tex != null else _fallback_white
	var det_hf: int = hframes
	if det_hf <= 0:
		det_hf = 8 if (use_tex != null and use_tex.get_width() >= 700) else 6

	var sh: Shader = _get_shader(SHADER_R36_BATTLE_SPRITE)
	var using_r36: bool = (sh != null)
	if sh == null:
		sh = _get_shader(SHADER_R30_SPRITE)
	if sh == null:
		sh = _get_shader(SHADER_R28_SPRITE)

	var mat: ShaderMaterial = ShaderMaterial.new()
	if sh != null:
		mat.shader = sh
	mat.set_shader_parameter("sprite_tex", use_tex)
	mat.set_shader_parameter("hframes", maxi(1, det_hf))
	mat.set_shader_parameter("vframes", maxi(1, vframes))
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
	if using_r36:
		mat.set_shader_parameter("hit_flash", 0.0)
		mat.set_shader_parameter("hit_flash_color", Color(1.0, 0.94, 0.78))
		mat.set_shader_parameter("action_lean", 0.0)
		mat.set_shader_parameter("action_squash", 1.0)
		mat.set_shader_parameter("aura_rim_strength", 0.0)
		mat.set_shader_parameter("aura_rim_color", Color(0.32, 0.95, 1.0))
	return mat


func get_r36_material_info() -> Dictionary:
	var pbr_on_disk: int = 0
	for k: String in R36_OUTSKIRTS_TEXTURE_KEYS:
		if _res_exists_on_disk(R36_TEX_DIR.path_join(k + ".png")):
			pbr_on_disk += 1
	var battle_sh: Shader = _get_shader(SHADER_R36_BATTLE_SPRITE)
	return {
		"r36_pbr_on_disk": pbr_on_disk,
		"r36_pbr_loaded": _r36_loaded_base_keys.size(),
		"r36_battle_sprite_shader_ok": battle_sh != null,
	}
