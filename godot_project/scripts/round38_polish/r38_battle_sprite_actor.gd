extends R36BattleSpriteActor
class_name R38BattleSpriteActor

## Round 38 Anti-Distortion, Foot-Anchored Tilted Billboard & Occluded Rim Silhouette Actor.
## - Dynamically auto-detects cell_px from texture height when not explicitly overridden
##   (e.g. 1024x512 4-row hero sheets -> 128x128 x 8 cols; 768x384 / 576x384 -> 96x96).
## - Uses `r38_hd2d_sprite.gdshader` on `SpriteQuad` with tight anti-distortion clamps
##   (`action_lean in [-0.03, 0.03]`, `action_squash in [0.97, 1.03]`), crisp horizontal
##   `hit_shake_x` vibration on impact, and overhead `tilt_back_rad`.
## - Adds a synced `SilhouetteQuad` child (`r38_occluded_silhouette.gdshader`, `render_priority = 4`,
##   `cast_shadow = OFF`, `gi_mode = DISABLED`) so occluded heroes/actors glow clearly behind solid walls.

const R38_SPRITE_SHADER_PATH: String = "res://shaders/round38_polish/r38_hd2d_sprite.gdshader"
const R38_SILHOUETTE_SHADER_PATH: String = "res://shaders/round38_polish/r38_occluded_silhouette.gdshader"

const R38_MAX_LEAN: float = 0.03
const R38_MIN_SQUASH: float = 0.97
const R38_MAX_SQUASH: float = 1.03

static var _r38_sprite_shader: Shader = null
static var _r38_silhouette_shader: Shader = null

var _silhouette_mesh: MeshInstance3D = null
var _silhouette_mat: ShaderMaterial = null
var _silhouette_enabled: bool = true
var _silhouette_fill_color: Color = Color(0.32, 0.84, 1.0, 0.38)
var _silhouette_rim_color: Color = Color(1.0, 0.90, 0.52, 0.88)

var _tilt_back_rad: float = 0.0
var _billboard_y_cfg: bool = true

var _hit_shake_amp: float = 0.0
var _hit_shake_duration: float = 0.16
var _hit_shake_timer: float = 0.0
var _hit_shake_clock: float = 0.0
var _cur_hit_shake_x: float = 0.0


static func _get_r38_sprite_shader() -> Shader:
	if _r38_sprite_shader == null:
		var loaded: Resource = ResourceLoader.load(R38_SPRITE_SHADER_PATH)
		if loaded is Shader:
			_r38_sprite_shader = loaded as Shader
	return _r38_sprite_shader


static func _get_r38_silhouette_shader() -> Shader:
	if _r38_silhouette_shader == null:
		var loaded: Resource = ResourceLoader.load(R38_SILHOUETTE_SHADER_PATH)
		if loaded is Shader:
			_r38_silhouette_shader = loaded as Shader
	return _r38_silhouette_shader


func setup_character(
	key: String,
	tex: Texture2D,
	base_mat: ShaderMaterial,
	opts: Dictionary = {}
) -> void:
	var opts2: Dictionary = opts.duplicate(true)
	var rows: int = maxi(1, int(opts2.get("rows", 4)))
	_billboard_y_cfg = bool(opts2.get("billboard_y", true))

	if not opts2.has("cell_px") and tex != null and tex.get_height() >= rows * 48:
		var cell_h: int = maxi(48, int(round(float(tex.get_height()) / float(rows))))
		opts2["cell_px"] = Vector2i(cell_h, cell_h)
		if not opts2.has("foot_anchor_y_px"):
			opts2["foot_anchor_y_px"] = float(cell_h - 4)
		if not opts2.has("cols") and tex.get_width() >= cell_h:
			opts2["cols"] = maxi(1, int(round(float(tex.get_width()) / float(cell_h))))

	var mat_in: ShaderMaterial = base_mat
	var sh_r38: Shader = _get_r38_sprite_shader()
	if mat_in == null:
		mat_in = ShaderMaterial.new()
		if sh_r38 != null:
			mat_in.shader = sh_r38

	# Parent _rebuild_visuals frees all children; clear cached references first.
	_silhouette_mesh = null
	_silhouette_mat = null
	_hit_shake_amp = 0.0
	_hit_shake_timer = 0.0
	_hit_shake_clock = 0.0
	_cur_hit_shake_x = 0.0

	super.setup_character(key, tex, mat_in, opts2)

	# Re-bind R38 sprite shader because R36BattleSpriteActor.setup_character forces sh_r36.
	if _mat != null and sh_r38 != null:
		if _mat.shader != sh_r38:
			_mat.shader = sh_r38
		if tex != null:
			_mat.set_shader_parameter("sprite_tex", tex)
		_mat.set_shader_parameter("hframes", _cols)
		_mat.set_shader_parameter("vframes", _rows)
		_mat.set_shader_parameter("frame_col", _cur_col)
		_mat.set_shader_parameter("frame_row", _cur_row)
		_mat.set_shader_parameter("flip_h", false)
		_mat.set_shader_parameter("billboard_y", _billboard_y_cfg)
		_mat.set_shader_parameter("alpha_scissor", 0.5)
		_mat.set_shader_parameter("backlight_wrap", 0.10)
		_mat.set_shader_parameter("rim_strength", 0.10)
		_mat.set_shader_parameter("ambient_lift", 0.0)
		_mat.set_shader_parameter("tilt_back_rad", _tilt_back_rad)
		_mat.set_shader_parameter("hit_shake_x", 0.0)

	_rebuild_silhouette_quad(tex)
	_sync_r36_shader_uniforms()


func _rebuild_silhouette_quad(tex: Texture2D) -> void:
	if _sprite_mesh == null or not is_instance_valid(_sprite_mesh):
		return
	var sil_sh: Shader = _get_r38_silhouette_shader()
	_silhouette_mat = ShaderMaterial.new()
	if sil_sh != null:
		_silhouette_mat.shader = sil_sh
	_silhouette_mat.render_priority = 4
	if tex != null:
		_silhouette_mat.set_shader_parameter("sprite_tex", tex)
	elif _mat != null:
		var st_v: Variant = _mat.get_shader_parameter("sprite_tex")
		if st_v is Texture2D:
			_silhouette_mat.set_shader_parameter("sprite_tex", st_v as Texture2D)
	_silhouette_mat.set_shader_parameter("hframes", _cols)
	_silhouette_mat.set_shader_parameter("vframes", _rows)
	_silhouette_mat.set_shader_parameter("frame_col", _cur_col)
	_silhouette_mat.set_shader_parameter("frame_row", _cur_row)
	_silhouette_mat.set_shader_parameter("flip_h", false)
	_silhouette_mat.set_shader_parameter("billboard_y", _billboard_y_cfg)
	_silhouette_mat.set_shader_parameter("tilt_back_rad", _tilt_back_rad)
	_silhouette_mat.set_shader_parameter("hit_shake_x", _cur_hit_shake_x)
	_silhouette_mat.set_shader_parameter("action_lean", clampf(_cur_lean, -R38_MAX_LEAN, R38_MAX_LEAN))
	_silhouette_mat.set_shader_parameter("action_squash", clampf(_cur_squash, R38_MIN_SQUASH, R38_MAX_SQUASH))
	_silhouette_mat.set_shader_parameter("alpha_scissor", 0.5)
	_silhouette_mat.set_shader_parameter("fill_color", _silhouette_fill_color)
	_silhouette_mat.set_shader_parameter("rim_color", _silhouette_rim_color)
	_silhouette_mat.set_shader_parameter("depth_bias_m", 1.25)

	_silhouette_mesh = MeshInstance3D.new()
	_silhouette_mesh.name = "SilhouetteQuad"
	_silhouette_mesh.mesh = _sprite_mesh.mesh
	_silhouette_mesh.material_override = _silhouette_mat
	_silhouette_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_silhouette_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_silhouette_mesh.position = _sprite_mesh.position
	_silhouette_mesh.visible = _silhouette_enabled and (sil_sh != null)
	add_child(_silhouette_mesh)


func set_tilt_back_rad(rad: float) -> void:
	var clamped: float = clampf(rad, 0.0, 0.45)
	if absf(clamped - _tilt_back_rad) < 0.00005:
		return
	_tilt_back_rad = clamped
	if _mat != null:
		_mat.set_shader_parameter("tilt_back_rad", _tilt_back_rad)
	if _silhouette_mat != null:
		_silhouette_mat.set_shader_parameter("tilt_back_rad", _tilt_back_rad)


func get_tilt_back_rad() -> float:
	return _tilt_back_rad


func trigger_hit_shake(amplitude_m: float = 0.11, duration: float = 0.16) -> void:
	_hit_shake_amp = clampf(amplitude_m, 0.0, 0.35)
	_hit_shake_duration = maxf(0.04, duration)
	_hit_shake_timer = _hit_shake_duration
	# Start near peak phase so immediate impact frame shows crisp horizontal recoil
	_hit_shake_clock = 0.025
	_cur_hit_shake_x = sin(_hit_shake_clock * 58.0) * _hit_shake_amp
	_sync_r36_shader_uniforms()


func set_silhouette_config(enabled: bool, fill_col: Color, rim_col: Color) -> void:
	_silhouette_enabled = enabled
	_silhouette_fill_color = fill_col
	_silhouette_rim_color = rim_col
	if _silhouette_mat != null:
		_silhouette_mat.set_shader_parameter("fill_color", _silhouette_fill_color)
		_silhouette_mat.set_shader_parameter("rim_color", _silhouette_rim_color)
	if _silhouette_mesh != null and is_instance_valid(_silhouette_mesh):
		var alpha_ok: bool = (_sprite_mesh == null) or (_sprite_mesh.visible and _sprite_mesh.transparency < 0.95)
		_silhouette_mesh.visible = _silhouette_enabled and alpha_ok and (_silhouette_mat != null and _silhouette_mat.shader != null)


func play_combat_action(action_type: String, toward_dir: Vector3 = Vector3.ZERO, duration: float = 0.42) -> void:
	super.play_combat_action(action_type, toward_dir, duration)
	if action_type.strip_edges().to_lower() == "hit_recoil":
		trigger_hit_shake(0.11, 0.16)


func set_alpha_fade(alpha: float) -> void:
	super.set_alpha_fade(alpha)
	var a: float = clampf(alpha, 0.0, 1.0)
	if _silhouette_mesh != null and is_instance_valid(_silhouette_mesh):
		_silhouette_mesh.transparency = 1.0 - a
		_silhouette_mesh.visible = _silhouette_enabled and a > 0.05 and (_silhouette_mat != null and _silhouette_mat.shader != null)


func _process(dt: float) -> void:
	var step_dt: float = clampf(dt, 0.0, 0.1)
	if _hit_shake_timer > 0.0:
		_hit_shake_timer = maxf(0.0, _hit_shake_timer - step_dt)
		_hit_shake_clock += step_dt
		var decay: float = clampf(_hit_shake_timer / maxf(0.01, _hit_shake_duration), 0.0, 1.0)
		_cur_hit_shake_x = sin(_hit_shake_clock * 58.0) * _hit_shake_amp * decay
	else:
		_cur_hit_shake_x = 0.0

	super._process(dt)


func _evaluate_action_pose(t: float) -> float:
	# Preserve crisp directional lunges, Col 6/7 poses, hop accents, and aura rims from R36,
	# while tightly bounding lean & squash so heroes/monsters NEVER warp or stretch.
	var hop_y: float = super._evaluate_action_pose(t)
	_cur_lean = clampf(_cur_lean * 0.12, -R38_MAX_LEAN, R38_MAX_LEAN)
	_cur_squash = clampf(1.0 + (_cur_squash - 1.0) * 0.18, R38_MIN_SQUASH, R38_MAX_SQUASH)
	return hop_y


func _apply_action_visuals(hop_offset_y: float) -> void:
	super._apply_action_visuals(hop_offset_y)
	if _silhouette_mesh != null and is_instance_valid(_silhouette_mesh) and _sprite_mesh != null and is_instance_valid(_sprite_mesh):
		_silhouette_mesh.position = _sprite_mesh.position


func _sync_r36_shader_uniforms() -> void:
	var safe_lean: float = clampf(_cur_lean, -R38_MAX_LEAN, R38_MAX_LEAN)
	var safe_squash: float = clampf(_cur_squash, R38_MIN_SQUASH, R38_MAX_SQUASH)
	var safe_shake: float = clampf(_cur_hit_shake_x, -0.35, 0.35)
	_cur_lean = safe_lean
	_cur_squash = safe_squash

	if _mat != null:
		var is_hero_sprite: bool = char_key in ["aren", "baron", "lina", "mia"]
		var eff_aura: float = 0.0 if is_hero_sprite else clampf(_cur_aura_strength, 0.0, 0.65)
		_mat.set_shader_parameter("frame_row", _cur_row)
		_mat.set_shader_parameter("frame_col", _cur_col)
		_mat.set_shader_parameter("flip_h", false)
		_mat.set_shader_parameter("hit_flash", _cur_hit_flash)
		_mat.set_shader_parameter("hit_flash_color", _hit_flash_color)
		_mat.set_shader_parameter("action_lean", safe_lean)
		_mat.set_shader_parameter("action_squash", safe_squash)
		_mat.set_shader_parameter("aura_rim_strength", eff_aura)
		_mat.set_shader_parameter("aura_rim_color", _cur_aura_color)
		_mat.set_shader_parameter("tilt_back_rad", _tilt_back_rad)
		_mat.set_shader_parameter("hit_shake_x", safe_shake)

	if _silhouette_mat != null:
		_silhouette_mat.set_shader_parameter("hframes", _cols)
		_silhouette_mat.set_shader_parameter("vframes", _rows)
		_silhouette_mat.set_shader_parameter("frame_row", _cur_row)
		_silhouette_mat.set_shader_parameter("frame_col", _cur_col)
		_silhouette_mat.set_shader_parameter("flip_h", false)
		_silhouette_mat.set_shader_parameter("tilt_back_rad", _tilt_back_rad)
		_silhouette_mat.set_shader_parameter("hit_shake_x", safe_shake)
		_silhouette_mat.set_shader_parameter("action_lean", safe_lean)
		_silhouette_mat.set_shader_parameter("action_squash", safe_squash)

	if _silhouette_mesh != null and is_instance_valid(_silhouette_mesh) and _sprite_mesh != null and is_instance_valid(_sprite_mesh):
		_silhouette_mesh.position = _sprite_mesh.position
		var show_sil: bool = _silhouette_enabled and _sprite_mesh.visible and _sprite_mesh.transparency < 0.95 and (_silhouette_mat != null and _silhouette_mat.shader != null)
		if _silhouette_mesh.visible != show_sil:
			_silhouette_mesh.visible = show_sil


func get_r38_actor_diagnostics() -> Dictionary:
	var q_size: Vector2 = Vector2.ZERO
	if _sprite_mesh != null and is_instance_valid(_sprite_mesh) and _sprite_mesh.mesh is QuadMesh:
		q_size = (_sprite_mesh.mesh as QuadMesh).size
	return {
		"char_key": char_key,
		"cols": _cols,
		"rows": _rows,
		"cell_px": _cell_px,
		"pixel_size_m": snappedf(_pixel_size_m, 0.0001),
		"quad_size_m": q_size,
		"tilt_back_rad": snappedf(_tilt_back_rad, 0.0001),
		"tilt_back_deg": snappedf(rad_to_deg(_tilt_back_rad), 0.01),
		"hit_shake_x": snappedf(_cur_hit_shake_x, 0.0001),
		"action_lean": snappedf(_cur_lean, 0.0001),
		"action_squash": snappedf(_cur_squash, 0.0001),
		"silhouette_enabled": _silhouette_enabled,
		"silhouette_mesh_valid": _silhouette_mesh != null and is_instance_valid(_silhouette_mesh),
		"silhouette_visible": _silhouette_mesh != null and is_instance_valid(_silhouette_mesh) and _silhouette_mesh.visible,
		"sprite_shader_ok": _mat != null and _mat.shader == _get_r38_sprite_shader(),
		"silhouette_shader_ok": _silhouette_mat != null and _silhouette_mat.shader == _get_r38_silhouette_shader(),
		"fill_color": _silhouette_fill_color,
		"rim_color": _silhouette_rim_color,
	}
