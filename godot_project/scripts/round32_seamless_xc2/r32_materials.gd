extends R30Materials
class_name R32Materials

## Round 32 Seamless In-Place Multi-Floor & Xenoblade-2 Verticality Material Library.
## - Prioritizes Round 32 pixel-rebuilt Mip-0 character sheets in `R32_CHARS_DIR`
##   with strict `want_mipmaps = false`, falling back cleanly to R30 -> R28 -> R26 -> R25.
## - Provides `get_clear_window_glass_mat()` for true transparent architectural glass
##   so real outdoor town daylight, streets, and landmarks shine straight through windows.
## - Provides `get_stained_glass_mat()` for translucent cathedral stained glass that
##   softly tints while still letting real outdoor daylight & scenery show through.

const R32_CHARS_DIR: String = "res://assets/round32_seamless_xc2/sprites/chars"

var _clear_glass_mats: Dictionary = {}
var _stained_glass_mats: Dictionary = {}


func get_char_sheet_texture(char_key: String) -> Texture2D:
	_ensure_fallbacks()
	var fn: String = char_key + "_sheet.png"
	var p32: String = R32_CHARS_DIR.path_join(fn)
	if _res_exists_on_disk(p32):
		return _load_texture_robust(p32, _fallback_white, false)
	return super.get_char_sheet_texture(char_key)


func get_clear_window_glass_mat(tint: Color = Color(0.84, 0.93, 1.0, 0.14)) -> StandardMaterial3D:
	var eff_tint: Color = Color(tint.r, tint.g, tint.b, clampf(tint.a, 0.06, 0.16))
	var key: String = eff_tint.to_html(true)
	if _clear_glass_mats.has(key):
		return _clear_glass_mats[key] as StandardMaterial3D

	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = eff_tint
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.roughness = 0.08
	m.metallic = 0.0
	m.metallic_specular = 0.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_fog = true
	m.set_meta(META_MAT_KEY, "R32_CLEAR_GLASS_" + key)
	_clear_glass_mats[key] = m
	return m


func get_stained_glass_mat(tint: Color = Color(0.42, 0.68, 0.96, 0.28)) -> StandardMaterial3D:
	var eff_a: float = 0.28 if tint.a >= 0.99 else clampf(tint.a, 0.16, 0.34)
	var eff_tint: Color = Color(tint.r, tint.g, tint.b, eff_a)
	var key: String = eff_tint.to_html(true)
	if _stained_glass_mats.has(key):
		return _stained_glass_mats[key] as StandardMaterial3D

	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = eff_tint
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.roughness = 0.14
	m.metallic = 0.0
	m.metallic_specular = 0.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_fog = true
	m.emission_enabled = false
	m.set_meta(META_MAT_KEY, "R32_STAINED_GLASS_" + key)
	_stained_glass_mats[key] = m
	return m
