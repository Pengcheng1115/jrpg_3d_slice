extends R33Materials
class_name R34Materials

## Round 34 Material Library:
## - Prioritizes Round 34 Mip-0 character & monster sprite sheets in `R34_CHARS_DIR`
##   (`aren`, `mon_slime`, `mon_wolf`, `mon_skeleton`) with `want_mipmaps = false`,
##   falling back cleanly to R32 -> R28 -> R26 -> R25 for all other characters.
## - Exposes `get_wheat_blades_3d_mat()` for golden swaying 3D wheat stalks in the
##   North Outskirts terraced farms (`r34_wheat_blades_3d.gdshader`, zero dither).

const R34_CHARS_DIR: String = "res://assets/round34_harbor_outskirts/sprites/chars"
const SHADER_R34_WHEAT_BLADES: String = "res://shaders/round34_harbor_outskirts/r34_wheat_blades_3d.gdshader"

var _wheat_blades_mat: ShaderMaterial = null


func get_char_sheet_texture(char_key: String) -> Texture2D:
	_ensure_fallbacks()
	var fn: String = char_key + "_sheet.png"
	var p34: String = R34_CHARS_DIR.path_join(fn)
	if _res_exists_on_disk(p34):
		return _load_texture_robust(p34, _fallback_white, false)
	return super.get_char_sheet_texture(char_key)


func get_wheat_blades_3d_mat() -> ShaderMaterial:
	if _wheat_blades_mat != null:
		return _wheat_blades_mat
	_ensure_fallbacks()
	var sh: Shader = _get_shader(SHADER_R34_WHEAT_BLADES)
	var mat: ShaderMaterial = ShaderMaterial.new()
	if sh != null:
		mat.shader = sh
	mat.set_shader_parameter("root_color", Color(0.46, 0.30, 0.09))
	mat.set_shader_parameter("mid_color", Color(0.78, 0.54, 0.14))
	mat.set_shader_parameter("tip_color", Color(0.96, 0.80, 0.30))
	mat.set_shader_parameter("stalk_height_m", 0.80)
	mat.set_shader_parameter("wind_strength", 0.14)
	mat.set_shader_parameter("wind_speed", 2.10)
	mat.set_shader_parameter("fade_start", 36.0)
	mat.set_shader_parameter("fade_end", 62.0)
	mat.set_meta(META_MAT_KEY, "R34_WHEAT_BLADES_3D")
	_wheat_blades_mat = mat
	return mat
