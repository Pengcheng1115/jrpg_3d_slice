extends R34LightingRig
class_name R36LightingRig

## Round 36 Dynamic Combat & Chain Attack Theater Lighting Rig.
## - Preserves R34's exact golden-hour lighting, sky, sea ring, distant islands, birds,
##   and horizon clearance during exploration (`combat_t = 0, cinema_t = 0`).
## - Attaches `r36_hd2d_battle_post_grade.gdshader` to the post-process CanvasLayer.
## - Exposes `set_combat_atmosphere(combat_t, cinema_t, focus_uv, impact_flash, dt)` to
##   smoothly shift film grading, dramatic key/ambient balance, and spotlight focus during
##   live battle & Chain Attack cinema while guaranteeing exact golden-hour restoration.

const R36_POST_GRADE_SHADER_PATH: String = "res://shaders/round36_battle_cinema/r36_hd2d_battle_post_grade.gdshader"

var _post_shader_active: bool = false
var _r36_combat_t: float = 0.0
var _r36_cinema_t: float = 0.0
var _r36_focus_uv: Vector2 = Vector2(0.5, 0.52)
var _r36_impact_flash: float = 0.0

var _base_sun_energy: float = 1.44
var _base_fill_energy: float = 0.60
var _base_bounce_energy: float = 0.18
var _base_ambient_energy: float = 0.86
var _base_ambient_sky: float = 0.60
var _base_glow_intensity: float = 0.18
var _base_glow_threshold: float = 1.32
var _base_fog_energy: float = 0.94


func _configure_golden_hour_lighting() -> void:
	super._configure_golden_hour_lighting()
	if sun_light != null:
		_base_sun_energy = sun_light.light_energy
	if fill_light != null:
		_base_fill_energy = fill_light.light_energy
	if bounce_light != null:
		_base_bounce_energy = bounce_light.light_energy
	if env != null:
		_base_ambient_energy = env.ambient_light_energy
		_base_ambient_sky = env.ambient_light_sky_contribution
		_base_glow_intensity = env.glow_intensity
		_base_glow_threshold = env.glow_hdr_threshold
		_base_fog_energy = env.fog_light_energy


func _ensure_post_layer() -> void:
	super._ensure_post_layer()
	var sh: Shader = ResourceLoader.load(R36_POST_GRADE_SHADER_PATH) as Shader
	if sh == null:
		var abs_p: String = ProjectSettings.globalize_path(R36_POST_GRADE_SHADER_PATH)
		if FileAccess.file_exists(abs_p):
			var code: String = FileAccess.get_file_as_string(abs_p)
			if not code.is_empty():
				sh = Shader.new()
				sh.code = code
	if sh != null and _post_rect != null:
		if _post_mat == null:
			_post_mat = ShaderMaterial.new()
		_post_mat.shader = sh
		_post_rect.material = _post_mat
		_post_shader_active = true
	else:
		_post_shader_active = false
	_update_post_uniforms()


func _update_post_uniforms() -> void:
	super._update_post_uniforms()
	if _post_mat == null or not _post_shader_active:
		return
	_post_mat.set_shader_parameter("combat_blend", _r36_combat_t)
	_post_mat.set_shader_parameter("cinema_blend", _r36_cinema_t)
	_post_mat.set_shader_parameter("cinema_focus_uv", _r36_focus_uv)
	_post_mat.set_shader_parameter("impact_flash", _r36_impact_flash)


func set_indoor_blend(b: float) -> void:
	super.set_indoor_blend(b)
	_apply_r36_atmosphere_to_lights_and_env()


func set_combat_atmosphere(
	combat_t: float,
	cinema_t: float,
	focus_uv: Vector2 = Vector2(0.5, 0.52),
	impact_flash: float = 0.0,
	dt: float = 0.016
) -> void:
	var tgt_combat: float = clampf(combat_t, 0.0, 1.0)
	var tgt_cinema: float = clampf(cinema_t, 0.0, 1.0)
	var tgt_flash: float = clampf(impact_flash, 0.0, 1.0)
	var tgt_uv: Vector2 = Vector2(clampf(focus_uv.x, 0.08, 0.92), clampf(focus_uv.y, 0.08, 0.92))

	if dt <= 0.0 or dt >= 0.45:
		_r36_combat_t = tgt_combat
		_r36_cinema_t = tgt_cinema
		_r36_focus_uv = tgt_uv
		_r36_impact_flash = tgt_flash
	else:
		var a_combat: float = 1.0 - exp(-8.5 * dt)
		var a_cinema: float = 1.0 - exp(-13.5 * dt)
		var a_uv: float = 1.0 - exp(-18.0 * dt)
		var a_flash: float = 1.0 - exp((-42.0 if tgt_flash > _r36_impact_flash else -11.5) * dt)
		_r36_combat_t = lerpf(_r36_combat_t, tgt_combat, a_combat)
		_r36_cinema_t = lerpf(_r36_cinema_t, tgt_cinema, a_cinema)
		_r36_focus_uv = _r36_focus_uv.lerp(tgt_uv, a_uv)
		_r36_impact_flash = lerpf(_r36_impact_flash, tgt_flash, a_flash)

	if _r36_combat_t < 0.0005 and tgt_combat <= 0.0:
		_r36_combat_t = 0.0
	if _r36_cinema_t < 0.0005 and tgt_cinema <= 0.0:
		_r36_cinema_t = 0.0
	if _r36_impact_flash < 0.0005 and tgt_flash <= 0.0:
		_r36_impact_flash = 0.0

	_apply_r36_atmosphere_to_lights_and_env()
	_update_post_uniforms()


func _apply_r36_atmosphere_to_lights_and_env() -> void:
	var ct: float = _r36_combat_t
	var cin_t: float = _r36_cinema_t
	var at_rest: bool = (ct <= 0.0001 and cin_t <= 0.0001)

	if sun_light != null:
		sun_light.light_energy = _base_sun_energy if at_rest else (
			_base_sun_energy * lerpf(1.0, 1.04, ct) * lerpf(1.0, 0.24, cin_t)
		)
	if fill_light != null:
		fill_light.light_energy = _base_fill_energy if at_rest else (
			_base_fill_energy * lerpf(1.0, 0.90, ct) * lerpf(1.0, 0.22, cin_t)
		)
	if bounce_light != null:
		bounce_light.light_energy = _base_bounce_energy if at_rest else (
			_base_bounce_energy * lerpf(1.0, 0.24, cin_t)
		)
	if env != null:
		var base_exp: float = lerpf(0.94, 0.98, _indoor_blend)
		if at_rest:
			env.ambient_light_energy = _base_ambient_energy
			env.ambient_light_sky_contribution = _base_ambient_sky
			env.glow_intensity = _base_glow_intensity
			env.glow_hdr_threshold = _base_glow_threshold
			env.fog_light_energy = _base_fog_energy
			env.tonemap_exposure = base_exp
		else:
			env.ambient_light_energy = _base_ambient_energy * lerpf(1.0, 0.92, ct) * lerpf(1.0, 0.14, cin_t)
			env.ambient_light_sky_contribution = lerpf(_base_ambient_sky, 0.24, cin_t)
			env.glow_intensity = lerpf(_base_glow_intensity * lerpf(1.0, 1.18, ct), 0.38, cin_t)
			env.glow_hdr_threshold = lerpf(_base_glow_threshold, 1.02, cin_t)
			env.fog_light_energy = _base_fog_energy * lerpf(1.0, 0.32, cin_t)
			env.tonemap_exposure = base_exp * lerpf(1.0, 0.94, cin_t)


func get_r36_atmosphere_state() -> Dictionary:
	return {
		"combat_t": snappedf(_r36_combat_t, 0.001),
		"cinema_t": snappedf(_r36_cinema_t, 0.001),
		"focus_uv": _r36_focus_uv,
		"impact_flash": snappedf(_r36_impact_flash, 0.001),
		"post_shader_active": _post_shader_active and _post_mat != null and _post_mat.shader != null,
		"ambient_energy": snappedf(env.ambient_light_energy, 0.001) if env != null else 0.0,
		"sun_energy": snappedf(sun_light.light_energy, 0.001) if sun_light != null else 0.0,
	}


func get_lighting_summary() -> Dictionary:
	var summary: Dictionary = super.get_lighting_summary()
	summary["r36_post_shader_active"] = _post_shader_active
	summary["combat_t"] = snappedf(_r36_combat_t, 0.001)
	summary["cinema_t"] = snappedf(_r36_cinema_t, 0.001)
	return summary
