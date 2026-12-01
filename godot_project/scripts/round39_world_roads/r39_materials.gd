extends R38Materials
class_name R39Materials

## Round 39 2.5D Normal-Relief & Close-Up Soft-Outline Sprite Material Library.
## - Overrides `get_battle_sprite_mat(...)` to bind `r39_hd2d_sprite.gdshader` with
##   procedural 2.5D cylindrical/alpha-edge normal relief, close-up outline softening,
##   and embossed relief thickness uniforms, preserving full R38 Mip-0 & silhouette support.

const SHADER_R39_SPRITE: String = "res://shaders/round39_world_roads/r39_hd2d_sprite.gdshader"
const PRELOAD_R39_SPRITE_SHADER: Shader = preload("res://shaders/round39_world_roads/r39_hd2d_sprite.gdshader")


func get_battle_sprite_mat(
	tex: Texture2D,
	hframes: int = -1,
	vframes: int = 4,
	emissive: float = 0.0
) -> ShaderMaterial:
	var mat: ShaderMaterial = super.get_battle_sprite_mat(tex, hframes, vframes, emissive)
	var use_tex: Texture2D = tex if tex != null else _fallback_white
	var vf: int = maxi(1, vframes)
	var det_hf: int = _detect_sheet_hframes(use_tex, hframes, vf)

	var sh: Shader = PRELOAD_R39_SPRITE_SHADER
	if sh == null:
		sh = _get_shader(SHADER_R39_SPRITE)
	if sh != null and mat != null:
		mat.shader = sh
		mat.set_shader_parameter("sprite_tex", use_tex)
		mat.set_shader_parameter("hframes", maxi(1, det_hf))
		mat.set_shader_parameter("vframes", vf)
		mat.set_shader_parameter("normal_relief_strength", 0.58)
		mat.set_shader_parameter("cam_distance_m", 20.0)
		mat.set_shader_parameter("near_outline_soften", 0.42)
		mat.set_shader_parameter("layer_depth_offset", 0.0)
		mat.set_shader_parameter("relief_shade_mult", 1.0)
	return mat


func get_r39_material_info() -> Dictionary:
	var info: Dictionary = get_r38_material_info()
	info["r39_sprite_shader_ok"] = (PRELOAD_R39_SPRITE_SHADER != null) or (_get_shader(SHADER_R39_SPRITE) != null)
	info["r39_sprite_shader_path"] = SHADER_R39_SPRITE
	return info
