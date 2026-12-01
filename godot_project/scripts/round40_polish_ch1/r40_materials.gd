extends R39Materials
class_name R40Materials

## Round 40 Harmonized 128px NPC & Chapter 1 Monster Material Library.
## - Prioritizes Round 40 128x128 NPC sheets in `R40_CHARS_DIR` and Chapter 1
##   monster sheets in `R40_MONSTERS_DIR`, loaded strictly with `Image.load_from_file`,
##   `clear_mipmaps()`, `FORMAT_RGBA8`, and dictionary caching (0 mipmaps guaranteed),
##   falling back cleanly to `super.get_char_sheet_texture(char_key)`.
## - Ensures both `get_battle_sprite_mat(...)` and `make_sprite_shader_mat(...)` bind
##   `r39_hd2d_sprite.gdshader` seamlessly with accurate column detection for 6x4
##   (768x512) and 8x4 (1024x512 / 768x384) sheets while preserving 1x1 single props.

const R40_CHARS_DIR: String = "res://assets/round40_polish_ch1/sprites/chars"
const R40_MONSTERS_DIR: String = "res://assets/round40_polish_ch1/sprites/monsters"

const R40_NPC_KEYS: Array[String] = [
	"morris",
	"mia",
	"hawk",
	"marta",
	"owen",
	"clara",
	"guard_rain",
	"harold",
	"bard",
	"merchant",
	"patron_a",
	"patron_b",
	"villager_f",
]


func get_char_sheet_texture(char_key: String) -> Texture2D:
	_ensure_fallbacks()
	var clean_k: String = char_key.strip_edges().to_lower()
	if clean_k.is_empty():
		return super.get_char_sheet_texture(char_key)

	var fn: String = clean_k + "_sheet.png"
	for dir_cand: String in [R40_CHARS_DIR, R40_MONSTERS_DIR]:
		var p40: String = dir_cand.path_join(fn)
		var cache_key: String = p40 + "|nomip"
		if _tex_cache.has(cache_key):
			return _tex_cache[cache_key] as Texture2D

		var abs_p: String = ProjectSettings.globalize_path(p40)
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
				clean_tex.set_meta(META_TEX_PATH, p40)
				_tex_cache[cache_key] = clean_tex
				return clean_tex

		if _res_exists_on_disk(p40):
			var tex: Texture2D = _load_texture_robust(p40, _fallback_white, false)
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
					clean_rtex.set_meta(META_TEX_PATH, p40)
					_tex_cache[cache_key] = clean_rtex
					return clean_rtex
				if not tex.has_mipmaps():
					_tex_cache[cache_key] = tex
					return tex

	return super.get_char_sheet_texture(clean_k)


func _is_sprite_shader_path(sh_path: String) -> bool:
	if sh_path == SHADER_R39_SPRITE or sh_path == SHADER_R38_SPRITE or sh_path == SHADER_R36_BATTLE_SPRITE:
		return true
	return super._is_sprite_shader_path(sh_path)


func make_sprite_shader_mat(
	tex: Texture2D,
	hframes: int = 6,
	vframes: int = 4,
	emissive: float = 0.0
) -> ShaderMaterial:
	_ensure_fallbacks()
	if hframes == 1 and vframes == 1:
		return super.make_sprite_shader_mat(tex, hframes, vframes, emissive)

	var vf: int = maxi(1, vframes)
	var eff_hf: int = hframes
	if tex != null and tex.get_height() >= vf * 48 and tex.get_width() >= 48:
		var auto_hf: int = _detect_sheet_hframes(tex, -1, vf)
		if eff_hf <= 0 or (eff_hf == 6 and auto_hf != 6):
			eff_hf = auto_hf
	return get_battle_sprite_mat(tex, eff_hf, vf, emissive)


func get_r40_material_info() -> Dictionary:
	var info: Dictionary = get_r39_material_info()
	var npc_on_disk: int = 0
	var npc_mip0_ok: int = 0
	var npc_128_ok: int = 0
	for nk: String in R40_NPC_KEYS:
		var abs_p: String = ProjectSettings.globalize_path(R40_CHARS_DIR.path_join(nk + "_sheet.png"))
		if FileAccess.file_exists(abs_p):
			npc_on_disk += 1
			var t: Texture2D = get_char_sheet_texture(nk)
			if t != null:
				if not t.has_mipmaps():
					npc_mip0_ok += 1
				if t.get_height() == 512:
					npc_128_ok += 1
	info["r40_npc_sheets_on_disk"] = npc_on_disk
	info["r40_npc_sheets_mip0_ok"] = npc_mip0_ok
	info["r40_npc_sheets_128px_ok"] = npc_128_ok
	info["r40_sprite_shader_path"] = SHADER_R39_SPRITE
	return info
