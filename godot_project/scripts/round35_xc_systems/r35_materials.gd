extends R34Materials
class_name R35Materials

## Round 35 Material Library:
## - Prioritizes Round 35 Mip-0 character & elite monster sprite sheets in `R35_CHARS_DIR`
##   (`baron`, `mon_ruin_knight`) with strict `want_mipmaps = false`,
##   falling back cleanly to R34 -> R32 -> R30 -> R28 -> R26 -> R25 for all other characters.

const R35_CHARS_DIR: String = "res://assets/round35_xc_systems/sprites/chars"


func get_char_sheet_texture(char_key: String) -> Texture2D:
	_ensure_fallbacks()
	var fn: String = char_key + "_sheet.png"
	var p35: String = R35_CHARS_DIR.path_join(fn)
	if _res_exists_on_disk(p35):
		return _load_texture_robust(p35, _fallback_white, false)
	return super.get_char_sheet_texture(char_key)
