extends R25HD2DSpriteActor
class_name R36BattleSpriteActor

## Round 36 HD-2D Combat Action, Ink-Preserving Hit-Flash, Charge Aura & Grounded Shadow Actor.
## - Auto-detects 8-column battle sprite sheets (`tex.get_width() >= 700 -> cols = 8`) while remaining
##   100% compatible with 6-column town NPC sheets.
## - Upgrades the contact shadow disc into a grounded warm-charcoal shadow ellipse (peak alpha ~0.64)
##   that rotates with the billboard horizon and stretches subtly with combat lunges & hops.
## - Drives `r36_hd2d_battle_sprite.gdshader` parameters: `hit_flash`, `hit_flash_color`,
##   `action_lean`, `action_squash`, `aura_rim_strength`, `aura_rim_color`, plus pooled fading
##   afterimage ghost echoes for `heavy_slash`, `dodge`, and `parry`.

const R36_SPRITE_SHADER_PATH: String = "res://shaders/round36_battle_cinema/r36_hd2d_battle_sprite.gdshader"
const GHOST_POOL_MAX: int = 3
const GHOST_LIFETIME_SEC: float = 0.28

static var _r36_battle_shader: Shader = null
static var _r36_shadow_tex: Texture2D = null
static var _r36_shadow_mat: StandardMaterial3D = null

var _shadow_radius_cfg: float = 0.44
var _base_shadow_w: float = 1.04
var _base_shadow_d: float = 0.68

var _action_active: bool = false
var _action_type: String = "none"
var _action_dir: Vector3 = Vector3(0.0, 0.0, 1.0)
var _action_duration: float = 0.42
var _action_elapsed: float = 0.0
var _action_ghosts_spawned: int = 0
var _action_want_ghosts: bool = false
var _action_ghost_color: Color = Color(0.45, 0.92, 1.0, 1.0)

var _cur_lean: float = 0.0
var _cur_squash: float = 1.0
var _visual_offset: Vector3 = Vector3.ZERO
var _action_rim_strength: float = 0.0
var _action_rim_color: Color = Color(1.0, 0.88, 0.48)

var _hit_flash_timer: float = 0.0
var _hit_flash_duration: float = 0.16
var _hit_flash_color: Color = Color(1.0, 0.94, 0.78)
var _cur_hit_flash: float = 0.0

var _charge_aura_active: bool = false
var _charge_aura_color: Color = Color(0.32, 0.95, 1.0)
var _charge_aura_intensity: float = 0.85
var _aura_pulse_clock: float = 0.0
var _cur_aura_strength: float = 0.0
var _cur_aura_color: Color = Color(0.32, 0.95, 1.0)

var _ghost_pool: Array[Dictionary] = []
var _ghost_cursor: int = 0
var _saved_pos_for_ghost: Vector3 = Vector3.ZERO


static func _get_r36_sprite_shader() -> Shader:
	if _r36_battle_shader == null:
		var loaded: Resource = ResourceLoader.load(R36_SPRITE_SHADER_PATH)
		if loaded is Shader:
			_r36_battle_shader = loaded as Shader
	return _r36_battle_shader


static func _ensure_r36_shadow_resources() -> void:
	if _r36_shadow_mat != null:
		return
	var sz: int = 64
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz - 1) * 0.5
	for y: int in range(sz):
		for x: int in range(sz):
			var dx: float = (float(x) - half) / half
			var dy: float = (float(y) - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			var core: float = clampf(1.0 - smoothstep(0.08, 0.88, r), 0.0, 1.0)
			var soft: float = pow(core, 1.30)
			img.set_pixel(x, y, Color(0.075, 0.045, 0.028, soft * 0.68))
	_r36_shadow_tex = ImageTexture.create_from_image(img)
	_r36_shadow_mat = StandardMaterial3D.new()
	_r36_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_r36_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_r36_shadow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_r36_shadow_mat.albedo_texture = _r36_shadow_tex
	_r36_shadow_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_r36_shadow_mat.no_depth_test = false
	_r36_shadow_mat.render_priority = 1


func setup_character(
	key: String,
	tex: Texture2D,
	base_mat: ShaderMaterial,
	opts: Dictionary = {}
) -> void:
	var opts2: Dictionary = opts.duplicate(true)
	var cell_px: Vector2i = opts2.get("cell_px", Vector2i(96, 96)) as Vector2i
	var resolved_cols: int = int(opts2.get("cols", 6))
	if tex != null and tex.get_width() >= 700:
		resolved_cols = maxi(8, int(round(float(tex.get_width()) / float(maxi(1, cell_px.x)))))
	opts2["cols"] = resolved_cols

	var mat_in: ShaderMaterial = base_mat
	var sh_r36: Shader = _get_r36_sprite_shader()
	if mat_in == null:
		mat_in = ShaderMaterial.new()
		if sh_r36 != null:
			mat_in.shader = sh_r36

	_shadow_radius_cfg = clampf(float(opts2.get("shadow_radius", 0.44)), 0.18, 1.4)
	_base_shadow_w = _shadow_radius_cfg * 2.38
	_base_shadow_d = _shadow_radius_cfg * 1.50

	_ghost_pool.clear()
	_action_active = false
	_action_type = "none"
	_cur_lean = 0.0
	_cur_squash = 1.0
	_visual_offset = Vector3.ZERO
	_hit_flash_timer = 0.0
	_cur_hit_flash = 0.0
	_charge_aura_active = false
	_action_rim_strength = 0.0

	super.setup_character(key, tex, mat_in, opts2)

	# Disable self-shadowing on the un-billboarded SpriteQuad so directional light never casts a horizontal shadow stripe across faces!
	if _sprite_mesh != null and is_instance_valid(_sprite_mesh):
		_sprite_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if _mat != null and sh_r36 != null and _mat.shader != sh_r36:
		_mat.shader = sh_r36
		if tex != null:
			_mat.set_shader_parameter("sprite_tex", tex)
		_mat.set_shader_parameter("hframes", _cols)
		_mat.set_shader_parameter("vframes", _rows)
		_mat.set_shader_parameter("frame_col", 0)
		_mat.set_shader_parameter("frame_row", 0)
		_mat.set_shader_parameter("flip_h", false)
		_mat.set_shader_parameter("billboard_y", bool(opts2.get("billboard_y", true)))
		_mat.set_shader_parameter("alpha_scissor", 0.5)
		_mat.set_shader_parameter("backlight_wrap", 0.10)
		_mat.set_shader_parameter("rim_strength", 0.10)
		_mat.set_shader_parameter("ambient_lift", 0.0)

	_sync_r36_shader_uniforms()
	apply_r36_contact_shadow()


func apply_r36_contact_shadow() -> void:
	if _shadow_disc == null or not is_instance_valid(_shadow_disc):
		return
	_ensure_r36_shadow_resources()
	if _shadow_disc.mesh is PlaneMesh:
		var pm: PlaneMesh = _shadow_disc.mesh as PlaneMesh
		if absf(pm.size.x - _base_shadow_w) > 0.01 or absf(pm.size.y - _base_shadow_d) > 0.01:
			var new_pm: PlaneMesh = PlaneMesh.new()
			new_pm.size = Vector2(_base_shadow_w, _base_shadow_d)
			_shadow_disc.mesh = new_pm
	if _shadow_disc.material_override != _r36_shadow_mat:
		_shadow_disc.material_override = _r36_shadow_mat
	_shadow_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow_disc.gi_mode = GeometryInstance3D.GI_MODE_DISABLED


func play_combat_action(action_type: String, toward_dir: Vector3 = Vector3.ZERO, duration: float = 0.42) -> void:
	var act: String = action_type.strip_edges().to_lower()
	var dir_xz: Vector3 = Vector3(toward_dir.x, 0.0, toward_dir.z)
	if dir_xz.length_squared() > 0.0001:
		dir_xz = dir_xz.normalized()
		if act != "hit_recoil":
			set_facing_dir(dir_xz)
	else:
		dir_xz = Vector3(facing_dir.x, 0.0, facing_dir.z)
		if dir_xz.length_squared() < 0.0001:
			dir_xz = Vector3(0.0, 0.0, 1.0)
		else:
			dir_xz = dir_xz.normalized()

	_action_active = true
	_action_type = act
	_action_dir = dir_xz
	_action_duration = maxf(0.12, duration)
	_action_elapsed = 0.0
	_action_ghosts_spawned = 0
	# Keep sprite silhouettes 100% clean: never spawn full-body afterimage ghost clones behind characters.
	_action_want_ghosts = false
	for g: Dictionary in _ghost_pool:
		if bool(g.get("active", false)):
			g["active"] = false
			var gm: MeshInstance3D = g.get("mesh", null) as MeshInstance3D
			if gm != null and is_instance_valid(gm):
				gm.visible = false

	_update_camera_relative_row(0.016)
	_evaluate_action_pose(0.0)
	_apply_action_visuals(0.0)


func trigger_hit_flash(col: Color = Color(1.0, 0.94, 0.78), duration: float = 0.16) -> void:
	_hit_flash_color = col
	_hit_flash_duration = maxf(0.05, duration)
	_hit_flash_timer = _hit_flash_duration
	_cur_hit_flash = 0.72
	_sync_r36_shader_uniforms()


func set_charge_aura(active: bool, col: Color = Color(0.32, 0.95, 1.0), intensity: float = 0.85) -> void:
	_charge_aura_active = active
	_charge_aura_color = col
	_charge_aura_intensity = clampf(intensity, 0.0, 2.5)
	if not active:
		_aura_pulse_clock = 0.0
	_refresh_combined_aura()
	_sync_r36_shader_uniforms()


func get_combat_action_state() -> Dictionary:
	var active_ghosts: int = 0
	for g: Dictionary in _ghost_pool:
		if bool(g.get("active", false)):
			active_ghosts += 1
	return {
		"char_key": char_key,
		"cols": _cols,
		"rows": _rows,
		"action_type": _action_type if _action_active else "none",
		"action_active": _action_active,
		"action_progress": clampf(_action_elapsed / maxf(0.001, _action_duration), 0.0, 1.0) if _action_active else 0.0,
		"frame_col": _cur_col,
		"frame_row": _cur_row,
		"action_lean": _cur_lean,
		"action_squash": _cur_squash,
		"visual_offset": _visual_offset,
		"hit_flash": _cur_hit_flash,
		"charge_aura_active": _charge_aura_active,
		"aura_rim_strength": _cur_aura_strength,
		"active_ghosts": active_ghosts,
	}


func set_alpha_fade(alpha: float) -> void:
	super.set_alpha_fade(alpha)
	if _r36_shadow_mat != null and _shadow_disc != null:
		_shadow_disc.transparency = 1.0 - clampf(alpha, 0.0, 1.0)


func _process(dt: float) -> void:
	if _mat == null or _sprite_mesh == null:
		return
	var step_dt: float = clampf(dt, 0.0, 0.1)
	if is_pigeon_mode:
		_update_pigeon_frame(step_dt)
		return

	if _shadow_disc != null and _shadow_disc.material_override != _r36_shadow_mat:
		apply_r36_contact_shadow()

	_update_camera_relative_row(step_dt)

	var hop_offset_y: float = 0.0
	if _action_active:
		_action_elapsed += step_dt
		if _action_elapsed >= _action_duration:
			_reset_action_to_rest()
			hop_offset_y = _update_char_anim(step_dt)
		else:
			var t: float = clampf(_action_elapsed / maxf(0.001, _action_duration), 0.0, 1.0)
			hop_offset_y = _evaluate_action_pose(t)
			if _action_want_ghosts and _action_ghosts_spawned < 2 and t >= 0.30:
				_spawn_afterimage_ghost()
				_action_ghosts_spawned = 2
	else:
		_cur_lean = 0.0
		_cur_squash = 1.0
		_visual_offset = Vector3.ZERO
		_action_rim_strength = 0.0
		hop_offset_y = _update_char_anim(step_dt)

	if _speech_bounce_t > 0.0:
		_speech_bounce_t = maxf(0.0, _speech_bounce_t - step_dt)
		var bt: float = 1.0 - (_speech_bounce_t / 0.28)
		hop_offset_y += sin(bt * PI) * 0.075

	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - step_dt)
		var ft: float = _hit_flash_timer / maxf(0.01, _hit_flash_duration)
		_cur_hit_flash = 0.72 * pow(clampf(ft, 0.0, 1.0), 0.72)
	else:
		_cur_hit_flash = 0.0

	if _charge_aura_active:
		_aura_pulse_clock += step_dt
	_refresh_combined_aura()

	_apply_action_visuals(hop_offset_y)
	_step_afterimage_ghosts(step_dt)

	if _prompt_badge != null and _interact_highlighted:
		_badge_bob_t += step_dt
		var quad_h: float = float(_cell_px.y) * _pixel_size_m
		_prompt_badge.position.y = quad_h * 0.88 + 0.16 + sin(_badge_bob_t * 4.5) * 0.035

	_sync_r36_shader_uniforms()


func _reset_action_to_rest() -> void:
	_action_active = false
	_action_type = "none"
	_action_elapsed = 0.0
	_cur_lean = 0.0
	_cur_squash = 1.0
	_visual_offset = Vector3.ZERO
	_action_rim_strength = 0.0


func _compute_screen_lean_sign(dir_world: Vector3) -> float:
	var vp: Viewport = get_viewport()
	var cam: Camera3D = vp.get_camera_3d() if vp != null else null
	if cam == null:
		return 1.0 if dir_world.x >= 0.0 else -1.0
	var cb: Basis = cam.global_transform.basis
	var cam_right: Vector3 = Vector3(cb.x.x, 0.0, cb.x.z)
	if cam_right.length_squared() < 0.0001:
		cam_right = Vector3(1.0, 0.0, 0.0)
	else:
		cam_right = cam_right.normalized()
	var d: float = dir_world.dot(cam_right)
	if absf(d) > 0.12:
		return 1.0 if d > 0.0 else -1.0
	return 1.0


func _evaluate_action_pose(t: float) -> float:
	var col_atk: int = mini(6, maxi(0, _cols - 1))
	var col_grd: int = mini(7, maxi(0, _cols - 1))
	var lean_sign: float = _compute_screen_lean_sign(_action_dir)
	var hop_y: float = 0.0
	_action_rim_strength = 0.0

	match _action_type:
		"slash", "heavy_slash":
			var is_h: bool = (_action_type == "heavy_slash")
			_cur_col = col_atk if t < 0.84 else (2 if _cols >= 3 else 0)
			var wind_end: float = 0.22 if is_h else 0.18
			var peak_t: float = 0.50 if is_h else 0.45
			var lunge_m: float = 0.62 if is_h else 0.40
			var pull_m: float = 0.18 if is_h else 0.11
			var lean_peak: float = (0.36 if is_h else 0.25) * lean_sign

			var lunge_dist: float = 0.0
			if t < wind_end:
				var wt: float = t / wind_end
				var ease_w: float = sin(wt * PI * 0.5)
				lunge_dist = -pull_m * ease_w
				_cur_lean = -0.18 * lean_sign * ease_w
				_cur_squash = lerpf(1.0, 0.86 if is_h else 0.91, ease_w)
			elif t < peak_t:
				var st: float = (t - wind_end) / maxf(0.01, peak_t - wind_end)
				var snap: float = 1.0 - pow(1.0 - st, 3.0)
				lunge_dist = lerpf(-pull_m, lunge_m, snap)
				_cur_lean = lerpf(-0.18 * lean_sign, lean_peak, snap)
				_cur_squash = lerpf(0.88, 1.18 if is_h else 1.11, sin(st * PI * 0.65))
				hop_y = sin(st * PI) * (0.09 if is_h else 0.05)
				if is_h:
					_action_rim_strength = 0.85 * (1.0 - st * 0.3)
					_action_rim_color = Color(0.45, 0.92, 1.0)
			else:
				var rt: float = (t - peak_t) / maxf(0.01, 1.0 - peak_t)
				var ease_r: float = 1.0 - pow(1.0 - rt, 2.0)
				lunge_dist = lerpf(lunge_m, 0.0, ease_r)
				_cur_lean = lerpf(lean_peak, 0.0, ease_r)
				# Subtle squash settle before springing back to 1.0
				var squash_bounce: float = sin(rt * PI) * (0.08 if is_h else 0.05)
				_cur_squash = lerpf(1.08, 1.0, ease_r) - squash_bounce
				if is_h:
					_action_rim_strength = 0.55 * (1.0 - rt)
					_action_rim_color = Color(0.45, 0.92, 1.0)

			_visual_offset = _action_dir * lunge_dist

		"cast":
			_cur_col = col_atk
			var rise: float = sin(t * PI)
			_cur_squash = 1.0 + 0.19 * sin(minf(t * 1.4, 1.0) * PI) - 0.05 * maxf(0.0, (t - 0.6) / 0.4)
			_cur_lean = 0.08 * lean_sign * sin(t * PI)
			_visual_offset = Vector3.ZERO
			hop_y = 0.075 * rise
			_action_rim_strength = 1.15 * sin(t * PI)
			_action_rim_color = Color(0.42, 0.98, 0.92)

		"shoot":
			_cur_col = col_atk
			if t < 0.38:
				var dt_s: float = t / 0.38
				_cur_lean = -0.16 * lean_sign * sin(dt_s * PI * 0.5)
				_cur_squash = lerpf(1.0, 0.92, dt_s)
				_visual_offset = -_action_dir * (0.12 * dt_s)
			elif t < 0.65:
				var ft_s: float = (t - 0.38) / 0.27
				_cur_lean = lerpf(-0.16 * lean_sign, 0.12 * lean_sign, ft_s)
				_cur_squash = lerpf(0.92, 1.12, sin(ft_s * PI))
				_visual_offset = -_action_dir * lerpf(0.12, 0.04, ft_s)
			else:
				var rt_s: float = (t - 0.65) / 0.35
				_cur_lean = lerpf(0.12 * lean_sign, 0.0, rt_s)
				_cur_squash = lerpf(1.04, 1.0, rt_s)
				_visual_offset = -_action_dir * lerpf(0.04, 0.0, rt_s)
			_action_rim_strength = 0.72 * (1.0 - t)
			_action_rim_color = Color(0.46, 0.98, 0.74)

		"taunt":
			_cur_col = col_atk
			var th: float = sin(t * PI)
			_cur_squash = lerpf(0.88, 1.16, sin(minf(t * 1.5, 1.0) * PI))
			_cur_lean = 0.16 * lean_sign * th
			_visual_offset = _action_dir * (0.24 * th)
			hop_y = 0.05 * th
			_action_rim_strength = 1.25 * (1.0 - t * 0.7)
			_action_rim_color = Color(1.0, 0.78, 0.26)

		"guard":
			_cur_col = col_grd
			var brace: float = 1.0 - pow(1.0 - minf(t * 2.5, 1.0), 2.0)
			var tail_r: float = clampf((t - 0.72) / 0.28, 0.0, 1.0)
			_cur_squash = lerpf(lerpf(1.0, 0.87, brace), 1.0, tail_r)
			_cur_lean = lerpf(0.10 * lean_sign * brace, 0.0, tail_r)
			_visual_offset = _action_dir * lerpf(0.12 * brace, 0.0, tail_r)
			_action_rim_strength = 1.15 * (1.0 - tail_r)
			_action_rim_color = Color(0.88, 0.92, 1.0)

		"parry":
			_cur_col = col_grd
			var snap_p: float = 1.0 - pow(1.0 - minf(t / 0.26, 1.0), 3.0)
			var rec_p: float = clampf((t - 0.48) / 0.52, 0.0, 1.0)
			_visual_offset = _action_dir * lerpf(0.36 * snap_p, 0.0, rec_p)
			_cur_lean = lean_sign * lerpf(0.24 * snap_p, 0.0, rec_p)
			_cur_squash = lerpf(1.14, 0.92, minf(t / 0.35, 1.0)) if t < 0.5 else lerpf(0.92, 1.0, (t - 0.5) * 2.0)
			hop_y = 0.06 * sin(minf(t * 2.0, 1.0) * PI)
			_action_rim_strength = 1.95 * (1.0 - t * 0.85)
			_action_rim_color = Color(1.0, 0.88, 0.38)

		"charge":
			_cur_col = col_atk
			var tension: float = sin(t * TAU * 3.0) * 0.035
			var ramp_out: float = clampf((t - 0.82) / 0.18, 0.0, 1.0)
			_cur_squash = lerpf(0.85 + tension, 1.0, ramp_out)
			_cur_lean = lerpf(-0.14 * lean_sign, 0.0, ramp_out)
			_visual_offset = -_action_dir * lerpf(0.12, 0.0, ramp_out)
			_action_rim_strength = lerpf(1.45 + 0.45 * sin(t * TAU * 4.0), 0.0, ramp_out)
			_action_rim_color = Color(0.32, 0.95, 1.0)

		"dodge":
			_cur_col = col_grd if _cols >= 8 else mini(4, _cols - 1)
			var dash_p: float = sin(t * PI)
			_visual_offset = _action_dir * (0.58 * dash_p)
			_cur_lean = 0.30 * lean_sign * dash_p
			_cur_squash = lerpf(1.0, 1.12, dash_p)
			hop_y = 0.11 * dash_p
			_action_rim_strength = 0.95 * (1.0 - t)
			_action_rim_color = Color(0.38, 0.96, 0.86)

		"hit_recoil":
			_cur_col = col_grd
			var hit_peak: float = sin(minf(t / 0.32, 1.0) * PI * 0.5)
			var rec_h: float = clampf((t - 0.28) / 0.72, 0.0, 1.0)
			var damp: float = 1.0 - rec_h * rec_h
			_visual_offset = -_action_dir * (0.30 * hit_peak * damp)
			_cur_lean = -0.30 * lean_sign * hit_peak * damp
			_cur_squash = lerpf(1.0, 0.80, hit_peak * damp)
			hop_y = 0.035 * sin(minf(t * 2.2, 1.0) * PI) * damp

		_:
			_cur_col = col_atk
			var pulse_o: float = sin(t * PI)
			_visual_offset = _action_dir * (0.28 * pulse_o)
			_cur_lean = 0.18 * lean_sign * pulse_o
			_cur_squash = 1.0 + 0.10 * pulse_o

	return hop_y


func _apply_action_visuals(hop_offset_y: float) -> void:
	if _sprite_mesh != null:
		_sprite_mesh.position = Vector3(
			_visual_offset.x,
			_base_mesh_y + hop_offset_y + _visual_offset.y,
			_visual_offset.z
		)

	if _shadow_disc != null and is_instance_valid(_shadow_disc):
		_shadow_disc.position = Vector3(_visual_offset.x, 0.015, _visual_offset.z)
		var vp: Viewport = get_viewport()
		var cam: Camera3D = vp.get_camera_3d() if vp != null else null
		if cam != null:
			var cb: Basis = cam.global_transform.basis
			var to_cam: Vector3 = Vector3(cb.z.x, 0.0, cb.z.z)
			if to_cam.length_squared() > 0.0001:
				_shadow_disc.rotation.y = atan2(to_cam.x, to_cam.z)
		var hop_shrink: float = clampf(hop_offset_y * 1.15, 0.0, 0.20)
		var squash_w: float = clampf(1.0 / sqrt(maxf(0.7, _cur_squash)), 0.85, 1.18)
		var lunge_ext: float = clampf(_visual_offset.length() * 0.22, 0.0, 0.16)
		_shadow_disc.scale = Vector3(
			maxf(0.65, squash_w + lunge_ext - hop_shrink),
			1.0,
			maxf(0.65, 1.0 - hop_shrink * 0.85)
		)


func _refresh_combined_aura() -> void:
	var charge_rim: float = 0.0
	if _charge_aura_active:
		var pulse: float = 0.78 + 0.22 * sin(_aura_pulse_clock * 7.5)
		charge_rim = _charge_aura_intensity * pulse
	if _action_rim_strength >= charge_rim and _action_rim_strength > 0.001:
		_cur_aura_strength = _action_rim_strength
		_cur_aura_color = _action_rim_color
	else:
		_cur_aura_strength = charge_rim
		_cur_aura_color = _charge_aura_color


func _sync_r36_shader_uniforms() -> void:
	if _mat == null:
		return
	_mat.set_shader_parameter("frame_row", _cur_row)
	_mat.set_shader_parameter("frame_col", _cur_col)
	_mat.set_shader_parameter("flip_h", false)
	_mat.set_shader_parameter("hit_flash", _cur_hit_flash)
	_mat.set_shader_parameter("hit_flash_color", _hit_flash_color)
	_mat.set_shader_parameter("action_lean", clampf(_cur_lean, -0.58, 0.58))
	_mat.set_shader_parameter("action_squash", clampf(_cur_squash, 0.70, 1.35))
	_mat.set_shader_parameter("aura_rim_strength", clampf(_cur_aura_strength, 0.0, 2.5))
	_mat.set_shader_parameter("aura_rim_color", _cur_aura_color)


func _ensure_ghost_pool() -> void:
	if not _ghost_pool.is_empty() or _sprite_mesh == null or _mat == null:
		return
	for i: int in range(GHOST_POOL_MAX):
		var gm: MeshInstance3D = MeshInstance3D.new()
		gm.name = "AfterimageGhost_%d" % i
		gm.mesh = _sprite_mesh.mesh
		var gmat: ShaderMaterial = _mat.duplicate() as ShaderMaterial
		gmat.set_shader_parameter("emissive_strength", 0.42)
		gmat.set_shader_parameter("hit_flash", 0.0)
		gmat.set_shader_parameter("aura_rim_strength", 0.65)
		gm.material_override = gmat
		gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gm.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		gm.visible = false
		gm.top_level = true
		add_child(gm)
		_ghost_pool.append({
			"mesh": gm,
			"mat": gmat,
			"age": 0.0,
			"duration": GHOST_LIFETIME_SEC,
			"active": false,
		})


func _spawn_afterimage_ghost() -> void:
	if _sprite_mesh == null:
		return
	_ensure_ghost_pool()
	if _ghost_pool.is_empty():
		return
	var slot: Dictionary = _ghost_pool[_ghost_cursor]
	_ghost_cursor = (_ghost_cursor + 1) % _ghost_pool.size()
	var gm: MeshInstance3D = slot["mesh"] as MeshInstance3D
	var gmat: ShaderMaterial = slot["mat"] as ShaderMaterial
	gm.mesh = _sprite_mesh.mesh
	if is_inside_tree() and _sprite_mesh.is_inside_tree():
		gm.top_level = true
		gm.global_position = _sprite_mesh.global_position
		gm.scale = _sprite_mesh.global_transform.basis.get_scale()
	else:
		gm.top_level = false
		gm.position = _sprite_mesh.position
		gm.scale = _sprite_mesh.scale
	gm.transparency = 0.78
	gm.visible = true

	gmat.set_shader_parameter("sprite_tex", _mat.get_shader_parameter("sprite_tex"))
	gmat.set_shader_parameter("hframes", _cols)
	gmat.set_shader_parameter("vframes", _rows)
	gmat.set_shader_parameter("frame_row", _cur_row)
	gmat.set_shader_parameter("frame_col", _cur_col)
	gmat.set_shader_parameter("action_lean", clampf(_cur_lean, -0.58, 0.58))
	gmat.set_shader_parameter("action_squash", clampf(_cur_squash, 0.70, 1.35))
	gmat.set_shader_parameter("tint", _action_ghost_color)
	gmat.set_shader_parameter("aura_rim_color", _action_ghost_color)
	gmat.set_shader_parameter("aura_rim_strength", 0.80)

	slot["age"] = 0.0
	slot["duration"] = GHOST_LIFETIME_SEC
	slot["active"] = true


func _step_afterimage_ghosts(dt: float) -> void:
	for slot: Dictionary in _ghost_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		var gm: MeshInstance3D = slot["mesh"] as MeshInstance3D
		if age >= dur or gm == null or not is_instance_valid(gm):
			slot["active"] = false
			if gm != null and is_instance_valid(gm):
				gm.visible = false
			continue
		slot["age"] = age
		var t: float = age / dur
		gm.transparency = lerpf(0.78, 0.98, t * t)
