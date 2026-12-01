extends R34PlayerController
class_name R35PlayerController

## Round 35 Windbell Resonance Combat & Party-Switch Player Controller.
## - Preserves 100% of R33/R34 4-layer anti-stuck, PHYSICS_INTERPOLATION_MODE_OFF
##   on _camera_pivot and player_cam, and [V]/[I]/[U]/[1..0] exploration hotkeys.
## - Adds hot-swap party visuals (`sync_active_party_visuals`) across
##   aren / baron / lina / mia without rebuilding CharacterBody3D capsules.
## - Adds Non-Forced Combat Camera (`force_3d_on_combat = false` default):
##   preserves HD-2D `overhead` or `free_3d` mode upon entering/exiting combat,
##   keeping user free to zoom, orbit, or toggle `[V]` anytime.
## - Calibrates party heights (`baron` 1.70m, `aren`/`lina`/`mia` 1.62m) on spawn & swap.
## - Adds real-time decaying trauma screen shake (`add_combat_trauma`) writing ONLY
##   camera visual offset (never moving CharacterBody3D), plus combat dodge impulse
##   and companion AI steering hooks for live 3D encounters.

const COMBAT_CAM_FOV: float = 48.0
const COMBAT_CAM_PITCH_DEG: float = -15.0
const COMBAT_CAM_DIST: float = 7.6
const COMBAT_FREE3D_SHOULDER_YAW_DEG: float = 18.0
const COMBAT_FREE3D_RIGHT_OFFSET_M: float = 0.85
const COMBAT_OVERHEAD_DIST_MIN: float = 13.5
const COMBAT_OVERHEAD_DIST_MAX: float = 19.5
const COMBAT_OVERHEAD_PITCH_DEG: float = -40.0
const COMBAT_FOCUS_BIAS: float = 0.25
const COMBAT_FOCUS_MAX_OFFSET_M: float = 2.6
const COMBAT_TRAUMA_DECAY: float = 2.2
const COMBAT_SHAKE_MAX_OFFSET: Vector2 = Vector2(0.24, 0.16)
const COMBAT_SHAKE_MAX_ROLL_RAD: float = 0.024

const HERO_TARGET_HEIGHTS_M: Dictionary = {
	"aren": 1.62,
	"baron": 1.70,
	"lina": 1.62,
	"mia": 1.62,
}

const R35_SPRITE_SEARCH_DIRS: Array[String] = [
	"res://assets/round35_xc_systems/sprites/chars",
	"res://assets/round34_harbor_outskirts/sprites/chars",
	"res://assets/round32_seamless_xc2/sprites/chars",
	"res://assets/round28_city_textures/sprites/chars",
	"res://assets/round26_hd2d_full/sprites/chars",
	"res://assets/round25_hd2d_xc2/sprites/chars",
]

var force_3d_on_combat: bool = false

var _combat_camera_active: bool = false
var _pre_combat_camera_mode: String = "overhead"
var _pre_combat_yaw_deg: float = 0.0
var _pre_combat_pitch_deg: float = -45.0
var _pre_combat_dist: float = 24.0
var _pre_combat_pan_offset: Vector3 = Vector3.ZERO
var _pre_combat_pan_y: float = 0.0
var _pre_combat_slot_backup: Dictionary = {}

var _combat_target_world_pos: Vector3 = Vector3.ZERO
var _has_combat_target_pos: bool = false
var _combat_focus_offset: Vector3 = Vector3.ZERO
var _combat_manual_orbit_cooldown: float = 0.0

var _combat_trauma: float = 0.0
var _combat_trauma_clock: float = 0.0
var _combat_shake_strength: float = 1.0

var _combat_movement_override: bool = false
var _combat_dodge_vel: Vector3 = Vector3.ZERO
var _combat_suppress_jump: bool = false
var _combat_companion_override: bool = false
var _companion_combat_targets: Array[Dictionary] = []

var _active_leader_id: String = "aren"
var _active_companion_ids: Array[String] = ["baron", "lina"]


func _spawn_party() -> void:
	super._spawn_party()
	if _camera_pivot != null:
		_camera_pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if player_cam != null:
		player_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_active_leader_id = "aren"
	_active_companion_ids = ["lina", "mia"]


func sync_active_party_visuals(leader_id: String, companion_ids: Array[String]) -> void:
	var clean_leader: String = leader_id.strip_edges().to_lower()
	if clean_leader.is_empty():
		clean_leader = "aren"
	_active_leader_id = clean_leader
	_active_companion_ids = []
	for cid_raw: String in companion_ids:
		var cid: String = cid_raw.strip_edges().to_lower()
		if not cid.is_empty():
			_active_companion_ids.append(cid)

	if player_body != null and is_instance_valid(player_body):
		player_body.set_meta("hero_id", clean_leader)
	if aren_actor != null and is_instance_valid(aren_actor):
		if aren_actor.char_key != clean_leader:
			_swap_sprite_actor_identity(aren_actor, clean_leader)

	for ci: int in range(companions.size()):
		var comp: Dictionary = companions[ci]
		var cb: CharacterBody3D = comp.get("body", null) as CharacterBody3D
		var cactor: R25HD2DSpriteActor = comp.get("actor", null) as R25HD2DSpriteActor
		if ci < _active_companion_ids.size():
			var c_id: String = _active_companion_ids[ci]
			comp["key"] = c_id
			if cb != null and is_instance_valid(cb):
				cb.visible = true
				cb.set_meta("hero_id", c_id)
			if cactor != null and is_instance_valid(cactor):
				if cactor.char_key != c_id:
					_swap_sprite_actor_identity(cactor, c_id)
		else:
			if cb != null and is_instance_valid(cb):
				cb.visible = false

	_apply_overhead_sprite_scale(_effective_pitch, _sprite_comp_blend)


func get_active_party_visual_ids() -> Dictionary:
	return {
		"leader": _active_leader_id,
		"companions": _active_companion_ids.duplicate(),
	}


func _resolve_char_sheet_tex(char_key: String) -> Texture2D:
	if _mats != null and _mats.has_method("get_char_sheet_texture"):
		var t_v: Variant = _mats.call("get_char_sheet_texture", char_key)
		if t_v is Texture2D:
			return t_v as Texture2D

	var fn: String = char_key + "_sheet.png"
	for dir_p: String in R35_SPRITE_SEARCH_DIRS:
		var res_p: String = dir_p.path_join(fn)
		var abs_p: String = ProjectSettings.globalize_path(res_p)
		if ResourceLoader.exists(res_p):
			var loaded: Resource = ResourceLoader.load(res_p)
			if loaded is Texture2D:
				return loaded as Texture2D
		elif FileAccess.file_exists(abs_p):
			var img: Image = Image.new()
			if img.load(abs_p) == OK:
				return ImageTexture.create_from_image(img)
	return null


func _get_hero_target_height_m(char_key: String) -> float:
	var clean_k: String = char_key.strip_edges().to_lower()
	return float(HERO_TARGET_HEIGHTS_M.get(clean_k, 1.62))


func _measure_char_sheet_span(tex: Texture2D, fallback_px_h: int = 81) -> Dictionary:
	var px_h: int = fallback_px_h
	var foot_y: float = 94.0
	if tex != null:
		var img: Image = tex.get_image()
		if img != null and not img.is_empty():
			var cw: int = mini(96, img.get_width())
			var ch: int = mini(96, img.get_height())
			var min_y: int = ch
			var max_y: int = -1
			for py: int in range(ch):
				for px: int in range(cw):
					if img.get_pixel(px, py).a > 0.5:
						if py < min_y:
							min_y = py
						if py > max_y:
							max_y = py
						break
			if max_y >= min_y and (max_y - min_y + 1) >= 16:
				px_h = max_y - min_y + 1
				foot_y = float(max_y + 1)
	return {"px_h": px_h, "foot_y": foot_y}


func _configure_party_sprite_actor(actor: R25HD2DSpriteActor, char_key: String, enable_badge: bool) -> void:
	var clean_k: String = char_key.strip_edges().to_lower()
	var tex: Texture2D = _resolve_char_sheet_tex(clean_k)
	var mat: ShaderMaterial = null
	if _mats != null and _mats.has_method("make_sprite_shader_mat"):
		var m_v: Variant = _mats.call("make_sprite_shader_mat", tex, 6, 4, 0.0)
		if m_v is ShaderMaterial:
			mat = m_v as ShaderMaterial
	if mat == null:
		var sh: Shader = ResourceLoader.load("res://shaders/round25_hd2d_xc2/r25_hd2d_sprite.gdshader") as Shader
		mat = ShaderMaterial.new()
		if sh != null:
			mat.shader = sh

	var span: Dictionary = _measure_char_sheet_span(tex, 84 if clean_k == "baron" else 81)
	var px_h: int = int(span.get("px_h", 81))
	var foot_y: float = float(span.get("foot_y", 94.0))
	var target_h: float = _get_hero_target_height_m(clean_k)
	var px_size_m: float = clampf(target_h / float(maxi(16, px_h)), 0.012, 0.032)
	var shadow_r: float = 0.46 if clean_k == "baron" else 0.42

	actor.setup_character(clean_k, tex, mat, {
		"cols": 6,
		"rows": 4,
		"cell_px": Vector2i(96, 96),
		"foot_anchor_y_px": foot_y,
		"world_pixel_size_m": px_size_m,
		"shadow_radius": shadow_r,
		"auto_ground_foot": true,
		"enable_prompt_badge": enable_badge,
	})
	actor.set_meta("target_height_m", target_h)
	actor.set_meta("visual_h_m", float(px_h) * px_size_m)


func _make_sprite_actor(char_key: String, enable_badge: bool) -> R25HD2DSpriteActor:
	var actor: R25HD2DSpriteActor = R25HD2DSpriteActor.new()
	actor.name = "Actor_%s" % char_key
	_configure_party_sprite_actor(actor, char_key, enable_badge)
	return actor


func get_calibrated_party_heights() -> Dictionary:
	var leader_h: float = 1.62
	if aren_actor != null and is_instance_valid(aren_actor):
		leader_h = float(aren_actor.get_meta("visual_h_m", _get_hero_target_height_m(aren_actor.char_key)))
	var comp_h: Dictionary = {}
	for comp: Dictionary in companions:
		var ca: R25HD2DSpriteActor = comp.get("actor", null) as R25HD2DSpriteActor
		if ca != null and is_instance_valid(ca):
			comp_h[ca.char_key] = snappedf(float(ca.get_meta("visual_h_m", _get_hero_target_height_m(ca.char_key))), 0.001)
	return {
		"targets_m": HERO_TARGET_HEIGHTS_M.duplicate(),
		"leader_id": _active_leader_id,
		"leader_height_m": snappedf(leader_h, 0.001),
		"companion_heights_m": comp_h,
	}


func _swap_sprite_actor_identity(actor: R25HD2DSpriteActor, char_key: String) -> void:
	if actor == null or not is_instance_valid(actor):
		return
	var prev_facing: Vector3 = actor.facing_dir
	var prev_state: String = actor.motion_state
	var prev_scale: Vector3 = actor.scale

	_configure_party_sprite_actor(actor, char_key, false)
	actor.set_facing_dir(prev_facing)
	actor.set_motion_state(prev_state, Vector3.ZERO)
	actor.scale = prev_scale


func set_camera_mode(mode_name: String, instant: bool = false) -> void:
	super.set_camera_mode(mode_name, instant)
	if _combat_camera_active:
		_apply_combat_framing_for_current_mode(_combat_target_world_pos, instant)


func _apply_combat_framing_for_current_mode(target_world_pos: Vector3, instant: bool) -> void:
	if _camera_mode == "free_3d":
		_cam_pitch_deg = COMBAT_CAM_PITCH_DEG
		_cam_dist = COMBAT_CAM_DIST
		_cam_target_dist = COMBAT_CAM_DIST
		var ideal_yaw: float = _compute_combat_ideal_yaw(target_world_pos, false)
		_cam_yaw_target = ideal_yaw
		if instant or player_body == null or player_cam == null:
			_cam_yaw_deg = ideal_yaw
			_cam_yaw_vel = 0.0
			_cam_smooth_dist = COMBAT_CAM_DIST
			_visual_fov = COMBAT_CAM_FOV
			_visual_pitch = COMBAT_CAM_PITCH_DEG
			_visual_dist = COMBAT_CAM_DIST
			_effective_fov = COMBAT_CAM_FOV
			_effective_pitch = COMBAT_CAM_PITCH_DEG
			_effective_dist = COMBAT_CAM_DIST
			_sprite_comp_blend = 1.0
			_mode_blend_active = false
		else:
			_instant_spring_snap = false
			_probe_camera_spring_arm()
	else:
		_cam_dist = clampf(_cam_dist, COMBAT_OVERHEAD_DIST_MIN, COMBAT_OVERHEAD_DIST_MAX)
		_cam_target_dist = _cam_dist
		_cam_pitch_deg = COMBAT_OVERHEAD_PITCH_DEG
		if instant or player_body == null or player_cam == null:
			var slot: Dictionary = _get_active_cam_slot("overhead")
			var oh_fov: float = float(slot.get("fov", 34.0))
			_cam_smooth_dist = _cam_dist
			_visual_fov = oh_fov
			_visual_pitch = COMBAT_OVERHEAD_PITCH_DEG
			_visual_dist = _cam_dist
			_effective_fov = oh_fov
			_effective_pitch = COMBAT_OVERHEAD_PITCH_DEG
			_effective_dist = _cam_dist
			_sprite_comp_blend = 0.0
			_mode_blend_active = false

	if (instant or player_body == null or player_cam == null) and player_body != null and player_cam != null and player_body.is_inside_tree() and player_cam.is_inside_tree():
		_update_camera_transform(1.0, true)
		player_cam.reset_physics_interpolation()


func enter_combat_camera(target_world_pos: Vector3, instant: bool = false) -> void:
	if not _combat_camera_active:
		_pre_combat_camera_mode = _camera_mode
		_pre_combat_yaw_deg = _cam_yaw_deg
		_pre_combat_pitch_deg = _cam_pitch_deg
		_pre_combat_dist = _cam_dist
		_pre_combat_pan_offset = _cam_pan_offset
		_pre_combat_pan_y = _pan_y_offset
		_pre_combat_slot_backup.clear()
		for m_name: String in ["overhead", "free_3d"]:
			var sk: String = _get_slot_key(m_name)
			if _mode_user_state.has(sk):
				_pre_combat_slot_backup[sk] = (_mode_user_state[sk] as Dictionary).duplicate(true)

	_combat_camera_active = true
	_combat_suppress_jump = true
	_combat_target_world_pos = target_world_pos
	_has_combat_target_pos = true
	_combat_manual_orbit_cooldown = 0.0
	_cam_pan_offset = Vector3.ZERO
	_pan_y_offset = 0.0
	_pan_recentering = false
	_indoor_align_active = false

	if force_3d_on_combat and _camera_mode != "free_3d":
		super.set_camera_mode("free_3d", instant)

	_apply_combat_framing_for_current_mode(target_world_pos, instant)


func update_combat_camera_target(target_world_pos: Vector3, dt: float) -> void:
	_combat_target_world_pos = target_world_pos
	_has_combat_target_pos = true
	if not _combat_camera_active:
		return

	var c_dt: float = clampf(dt, 0.0, 0.05)
	if _combat_manual_orbit_cooldown > 0.0:
		_combat_manual_orbit_cooldown = maxf(0.0, _combat_manual_orbit_cooldown - c_dt)
		return

	if _rmb_dragging or _mouse_captured:
		_combat_manual_orbit_cooldown = 1.4
		return

	if player_body == null or _camera_mode != "free_3d":
		return

	var ideal_yaw: float = _compute_combat_ideal_yaw(target_world_pos, false)
	var diff: float = wrapf(ideal_yaw - _cam_yaw_target, -180.0, 180.0)
	if absf(diff) > 3.5:
		var max_step: float = 34.0 * c_dt
		var step_deg: float = clampf(diff * 2.2 * c_dt, -max_step, max_step)
		_cam_yaw_target += step_deg


func exit_combat_camera(instant: bool = false) -> void:
	if not _combat_camera_active:
		return

	var active_mode_now: String = _camera_mode
	var restore_mode: String = _pre_combat_camera_mode if not _pre_combat_camera_mode.is_empty() else "overhead"
	_combat_camera_active = false
	_combat_suppress_jump = false
	_combat_movement_override = false
	_combat_dodge_vel = Vector3.ZERO
	_has_combat_target_pos = false

	for sk_v: Variant in _pre_combat_slot_backup.keys():
		var sk: String = str(sk_v)
		_mode_user_state[sk] = (_pre_combat_slot_backup[sk] as Dictionary).duplicate(true)
	_pre_combat_slot_backup.clear()

	if force_3d_on_combat and active_mode_now != restore_mode:
		super.set_camera_mode(restore_mode, instant)
	else:
		_load_slot_user_state_into_targets()

	if _camera_mode == _pre_combat_camera_mode:
		_cam_pitch_deg = _pre_combat_pitch_deg
		_cam_dist = _pre_combat_dist
		_cam_target_dist = _pre_combat_dist

	_cam_pan_offset = _pre_combat_pan_offset
	_pan_y_offset = _pre_combat_pan_y
	_pan_recentering = false
	if _camera_mode == "free_3d":
		_probe_camera_spring_arm()
	else:
		_cam_target_dist = _cam_dist

	if instant:
		_combat_focus_offset = Vector3.ZERO
		_visual_pitch = _cam_pitch_deg
		_visual_dist = _cam_target_dist
		_cam_smooth_dist = _cam_target_dist
		if player_body != null and player_cam != null and player_body.is_inside_tree() and player_cam.is_inside_tree():
			_update_camera_transform(1.0, true)
			player_cam.reset_physics_interpolation()


func is_combat_camera_active() -> bool:
	return _combat_camera_active


func get_pre_combat_camera_mode() -> String:
	return _pre_combat_camera_mode


func add_combat_trauma(amount: float) -> void:
	_combat_trauma = clampf(_combat_trauma + amount, 0.0, 1.0)


func set_combat_shake_strength(strength: float) -> void:
	_combat_shake_strength = clampf(strength, 0.0, 1.0)


func get_combat_trauma() -> float:
	return _combat_trauma


func set_combat_movement_override(active: bool, dodge_vel: Vector3 = Vector3.ZERO) -> void:
	_combat_movement_override = active
	_combat_dodge_vel = dodge_vel if active else Vector3.ZERO


func set_combat_suppress_jump(suppress: bool) -> void:
	_combat_suppress_jump = suppress


func _get_n3d_pos(n: Node3D) -> Vector3:
	if n == null:
		return Vector3.ZERO
	return n.global_position if n.is_inside_tree() else n.position


func _set_n3d_pos(n: Node3D, p: Vector3) -> void:
	if n == null:
		return
	if n.is_inside_tree():
		n.global_position = p
	else:
		n.position = p


func set_combat_companion_override(active: bool) -> void:
	_combat_companion_override = active
	if not active:
		_companion_combat_targets.clear()
		if player_body != null and is_instance_valid(player_body):
			_seed_trail_behind(_get_n3d_pos(player_body), _last_facing_yaw_deg)
		for comp: Dictionary in companions:
			comp["settled"] = false
			comp["still_ticks"] = 0


func steer_companion_to(comp_slot: int, target_pos: Vector3, max_speed: float, face_pos: Vector3, dt: float) -> void:
	if comp_slot < 0 or comp_slot >= companions.size():
		return
	while _companion_combat_targets.size() <= comp_slot:
		_companion_combat_targets.append({})
	_companion_combat_targets[comp_slot] = {
		"target_pos": target_pos,
		"max_speed": max_speed,
		"face_pos": face_pos,
		"ttl": maxf(0.18, dt * 3.0),
	}


func get_companion_world_pos(comp_slot: int) -> Vector3:
	if comp_slot < 0 or comp_slot >= companions.size():
		return Vector3.ZERO
	var cb: CharacterBody3D = companions[comp_slot].get("body", null) as CharacterBody3D
	if cb != null and is_instance_valid(cb):
		return _get_n3d_pos(cb)
	return Vector3.ZERO


func swap_live_leader_with_companion_slot(comp_slot: int, new_leader_id: String, new_companion_ids: Array[String]) -> void:
	if player_body != null and is_instance_valid(player_body) and comp_slot >= 0 and comp_slot < companions.size():
		var cb: CharacterBody3D = companions[comp_slot].get("body", null) as CharacterBody3D
		if cb != null and is_instance_valid(cb):
			var old_leader_pos: Vector3 = _get_n3d_pos(player_body)
			var old_comp_pos: Vector3 = _get_n3d_pos(cb)
			player_body.velocity = Vector3.ZERO
			cb.velocity = Vector3.ZERO
			_set_n3d_pos(player_body, old_comp_pos)
			_set_n3d_pos(cb, old_leader_pos)
			player_body.reset_physics_interpolation()
			cb.reset_physics_interpolation()
			_seed_trail_behind(old_comp_pos, _last_facing_yaw_deg)
	sync_active_party_visuals(new_leader_id, new_companion_ids)


func _compute_combat_ideal_yaw(target_world_pos: Vector3, prefer_nearest_shoulder: bool) -> float:
	if player_body == null:
		return _cam_yaw_deg
	var origin: Vector3 = _get_n3d_pos(player_body)
	var delta_xz: Vector2 = Vector2(target_world_pos.x - origin.x, target_world_pos.z - origin.z)
	if delta_xz.length_squared() < 0.04:
		return _cam_yaw_deg
	var base_yaw: float = rad_to_deg(atan2(-delta_xz.x, -delta_xz.y))
	if not prefer_nearest_shoulder:
		return _cam_yaw_deg + wrapf((base_yaw + COMBAT_FREE3D_SHOULDER_YAW_DEG) - _cam_yaw_deg, -180.0, 180.0)
	var cand_pos: float = _cam_yaw_deg + wrapf((base_yaw + COMBAT_FREE3D_SHOULDER_YAW_DEG) - _cam_yaw_deg, -180.0, 180.0)
	var cand_neg: float = _cam_yaw_deg + wrapf((base_yaw - COMBAT_FREE3D_SHOULDER_YAW_DEG) - _cam_yaw_deg, -180.0, 180.0)
	return cand_pos if absf(cand_pos - _cam_yaw_deg) <= absf(cand_neg - _cam_yaw_deg) else cand_neg


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return

	if _combat_camera_active and not _input_locked:
		if event is InputEventKey:
			var ke: InputEventKey = event as InputEventKey
			var kc: Key = ke.physical_keycode if ke.physical_keycode != KEY_NONE else ke.keycode
			if kc in [KEY_Q, KEY_R, KEY_I, KEY_U, KEY_BACKSPACE, KEY_SPACE, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0]:
				return
		elif event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
				_combat_manual_orbit_cooldown = 1.6
		elif event is InputEventMouseMotion:
			var mm: InputEventMouseMotion = event as InputEventMouseMotion
			if (_mouse_captured or _rmb_dragging) and mm.relative.length_squared() > 0.25:
				_combat_manual_orbit_cooldown = 1.6

	super._unhandled_input(event)


func _process(dt: float) -> void:
	super._process(dt)
	# Ensure real-time trauma decays and combat camera updates cleanly even if _active is false or player_body is null
	if not _active or player_body == null:
		if _combat_camera_active and player_body != null:
			_update_camera_transform(dt, false)
		elif _combat_trauma > 0.0:
			var real_dt: float = clampf(dt / maxf(Engine.time_scale, 0.0001), 0.0, 0.1)
			_combat_trauma = maxf(_combat_trauma - COMBAT_TRAUMA_DECAY * real_dt, 0.0)
			_combat_trauma_clock += real_dt * 30.0


func _update_camera_transform(dt: float, force_raw: bool = false) -> void:
	super._update_camera_transform(dt, force_raw)
	if player_body == null or player_cam == null or _camera_pivot == null:
		return

	var real_dt: float = clampf(dt / maxf(Engine.time_scale, 0.0001), 0.0, 0.1)
	if _combat_trauma > 0.0:
		_combat_trauma = maxf(_combat_trauma - COMBAT_TRAUMA_DECAY * real_dt, 0.0)
		_combat_trauma_clock += real_dt * 30.0

	var body_origin: Vector3 = _get_n3d_pos(player_body) if (force_raw or not player_body.is_inside_tree()) else player_body.get_global_transform_interpolated().origin
	var desired_focus: Vector3 = Vector3.ZERO
	if _combat_camera_active and _has_combat_target_pos:
		var delta_f: Vector3 = (_combat_target_world_pos - body_origin) * COMBAT_FOCUS_BIAS
		var h_len: float = Vector2(delta_f.x, delta_f.z).length()
		if h_len > COMBAT_FOCUS_MAX_OFFSET_M:
			var scale_k: float = COMBAT_FOCUS_MAX_OFFSET_M / h_len
			delta_f.x *= scale_k
			delta_f.z *= scale_k
		delta_f.y = clampf(delta_f.y, -0.8, 1.1)
		if _camera_mode == "free_3d":
			var yaw_r_sh: float = deg_to_rad(_cam_yaw_deg)
			var cam_right_sh: Vector3 = Vector3(cos(yaw_r_sh), 0.0, -sin(yaw_r_sh)).normalized()
			delta_f += cam_right_sh * (COMBAT_FREE3D_RIGHT_OFFSET_M * clampf(_sprite_comp_blend, 0.0, 1.0))
		desired_focus = delta_f

	if force_raw:
		_combat_focus_offset = desired_focus
	else:
		_combat_focus_offset = _combat_focus_offset.lerp(desired_focus, 1.0 - exp(-8.5 * real_dt))
		if desired_focus == Vector3.ZERO and _combat_focus_offset.length_squared() < 0.00001:
			_combat_focus_offset = Vector3.ZERO

	if _combat_camera_active and _camera_mode == "free_3d" and not _mode_blend_active:
		_effective_fov = COMBAT_CAM_FOV
		player_cam.fov = COMBAT_CAM_FOV

	if _combat_focus_offset == Vector3.ZERO and _combat_trauma <= 0.0:
		return

	var base_pivot: Vector3 = _get_n3d_pos(_camera_pivot) + _combat_focus_offset
	_set_n3d_pos(_camera_pivot, base_pivot)

	var yaw_r: float = deg_to_rad(_cam_yaw_deg)
	var pitch_r: float = deg_to_rad(_effective_pitch)
	var back_dir: Vector3 = Vector3(sin(yaw_r) * cos(pitch_r), -sin(pitch_r), cos(yaw_r) * cos(pitch_r)).normalized()
	var cam_pos: Vector3 = base_pivot + back_dir * _effective_dist
	var look_pt: Vector3 = base_pivot

	var roll_rad: float = 0.0
	if _combat_trauma > 0.0:
		var shake: float = _combat_trauma * _combat_trauma * _combat_shake_strength
		var cam_right: Vector3 = Vector3(cos(yaw_r), 0.0, -sin(yaw_r)).normalized()
		var cam_up: Vector3 = back_dir.cross(cam_right).normalized()
		var off_x: float = COMBAT_SHAKE_MAX_OFFSET.x * shake * sin(_combat_trauma_clock * 1.7)
		var off_y: float = COMBAT_SHAKE_MAX_OFFSET.y * shake * sin(_combat_trauma_clock * 2.3)
		var shake_vec: Vector3 = cam_right * off_x + cam_up * off_y
		cam_pos += shake_vec
		look_pt += shake_vec * 0.65
		roll_rad = COMBAT_SHAKE_MAX_ROLL_RAD * shake * sin(_combat_trauma_clock * 1.1)

	_set_n3d_pos(player_cam, cam_pos)
	if player_cam.is_inside_tree():
		player_cam.look_at(look_pt, Vector3.UP)
	else:
		var look_dir: Vector3 = look_pt - cam_pos
		if look_dir.length_squared() > 0.0001:
			player_cam.basis = Basis.looking_at(look_dir.normalized(), Vector3.UP)
	if absf(roll_rad) > 0.0001:
		player_cam.rotate_object_local(Vector3.FORWARD, roll_rad)


func _step_player_movement(dt: float) -> void:
	if _combat_movement_override and player_body != null:
		_step_combat_dodge_movement(dt)
		return

	if _combat_suppress_jump and not _scripted_enabled:
		# Keep Space free for combat Dodge-Roll without breaking WASD / Shift / anti-stuck
		var prev_scripted: bool = _scripted_enabled
		var saved_keys: Dictionary = _scripted_keys.duplicate()
		var saved_world_use: bool = _scripted_use_world_dir
		var saved_world_dir: Vector3 = _scripted_world_dir
		var saved_spd: float = _scripted_speed_override

		var mx: float = (1.0 if (Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) else 0.0) - (1.0 if (Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)) else 0.0)
		var mz: float = (1.0 if (Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) else 0.0) - (1.0 if (Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)) else 0.0)
		var inp: Vector2 = Vector2(mx, mz)
		if inp.length_squared() > 1.0:
			inp = inp.normalized()
		var wish: Vector3 = Basis(Vector3.UP, deg_to_rad(_cam_yaw_deg)) * Vector3(inp.x, 0.0, inp.y)
		wish.y = 0.0

		_scripted_enabled = true
		_scripted_use_world_dir = true
		_scripted_world_dir = wish
		_scripted_speed_override = -1.0
		_scripted_keys["Shift"] = Input.is_physical_key_pressed(KEY_SHIFT)
		_scripted_keys["Space"] = false
		super._step_player_movement(dt)

		_scripted_enabled = prev_scripted
		_scripted_keys = saved_keys
		_scripted_use_world_dir = saved_world_use
		_scripted_world_dir = saved_world_dir
		_scripted_speed_override = saved_spd
		return

	super._step_player_movement(dt)


func _step_combat_dodge_movement(dt: float) -> void:
	var before_pos: Vector3 = _get_n3d_pos(player_body)
	var h_vel: Vector3 = Vector3(_combat_dodge_vel.x, 0.0, _combat_dodge_vel.z)
	player_body.velocity.x = h_vel.x
	player_body.velocity.z = h_vel.z
	if player_body.is_on_floor():
		player_body.velocity.y = 0.0
	else:
		player_body.velocity.y -= _r32_gravity * dt
	player_body.floor_stop_on_slope = false

	_move_body_with_step_up(player_body, dt)
	var after_pos: Vector3 = _get_n3d_pos(player_body)
	if after_pos.y < R32_EXT_FALL_LIMIT_Y:
		teleport_to_spot("1")
		return

	_record_safe_pos_if_valid(false)
	if h_vel.length_squared() > 0.01:
		var dir: Vector3 = h_vel.normalized()
		_last_facing_yaw_deg = rad_to_deg(atan2(dir.x, dir.z))
		if aren_actor != null:
			aren_actor.set_facing_dir(dir)
	if aren_actor != null:
		var actual_vel: Vector3 = Vector3(
			(after_pos.x - before_pos.x) / maxf(dt, 0.001),
			player_body.velocity.y,
			(after_pos.z - before_pos.z) / maxf(dt, 0.001)
		)
		aren_actor.set_motion_state("sprint", actual_vel)


func _step_companions(dt: float) -> void:
	if not _combat_companion_override or player_body == null:
		super._step_companions(dt)
		return

	var ppos: Vector3 = _get_n3d_pos(player_body)
	for ci: int in range(companions.size()):
		var comp: Dictionary = companions[ci]
		var cb: CharacterBody3D = comp.get("body", null) as CharacterBody3D
		var cactor: R25HD2DSpriteActor = comp.get("actor", null) as R25HD2DSpriteActor
		if cb == null or not cb.visible:
			continue

		var cpos: Vector3 = _get_n3d_pos(cb)
		if absf(ppos.y - cpos.y) > 5.0 or Vector2(ppos.x - cpos.x, ppos.z - cpos.z).length() > 26.0:
			var catch_pos: Vector3 = _find_companion_catchup_spot(cb, ppos, float(COMP_ARC_DISTS[ci % COMP_ARC_DISTS.size()]))
			cb.velocity = Vector3.ZERO
			_set_n3d_pos(cb, catch_pos)
			cb.reset_physics_interpolation()
			continue

		var cmd: Dictionary = _companion_combat_targets[ci] if ci < _companion_combat_targets.size() else {}
		var ttl: float = float(cmd.get("ttl", 0.0))
		if ttl <= 0.0:
			cb.velocity.x = 0.0
			cb.velocity.z = 0.0
			cb.velocity.y = 0.0 if cb.is_on_floor() else (cb.velocity.y - _r32_gravity * dt)
			cb.floor_stop_on_slope = true
			if not cb.is_on_floor():
				cb.move_and_slide()
			if cactor != null:
				cactor.set_motion_state("idle", Vector3.ZERO)
			continue

		cmd["ttl"] = ttl - dt
		var tgt: Vector3 = cmd.get("target_pos", cpos) as Vector3
		var max_spd: float = float(cmd.get("max_speed", 5.8))
		var face_pos: Vector3 = cmd.get("face_pos", tgt) as Vector3
		var diff_xz: Vector2 = Vector2(tgt.x - cpos.x, tgt.z - cpos.z)
		var dist: float = diff_xz.length()

		if dist > 0.22:
			var dir_xz: Vector2 = diff_xz / dist
			var want_spd: float = minf(max_spd, dist * 5.2)
			var k: float = minf(1.0, dt * 14.0)
			cb.velocity.x = lerpf(cb.velocity.x, dir_xz.x * want_spd, k)
			cb.velocity.z = lerpf(cb.velocity.z, dir_xz.y * want_spd, k)
			cb.floor_stop_on_slope = false
		else:
			cb.velocity.x = lerpf(cb.velocity.x, 0.0, minf(1.0, dt * 18.0))
			cb.velocity.z = lerpf(cb.velocity.z, 0.0, minf(1.0, dt * 18.0))
			cb.floor_stop_on_slope = true

		if cb.is_on_floor():
			cb.velocity.y = 0.0
		else:
			cb.velocity.y -= _r32_gravity * dt

		var before_c: Vector3 = _get_n3d_pos(cb)
		_move_body_with_step_up(cb, dt)
		var after_c: Vector3 = _get_n3d_pos(cb)

		var actual_v: Vector3 = Vector3(
			(after_c.x - before_c.x) / maxf(dt, 0.001),
			cb.velocity.y,
			(after_c.z - before_c.z) / maxf(dt, 0.001)
		)
		var hspd: float = Vector2(actual_v.x, actual_v.z).length()
		if cactor != null:
			var f_xz: Vector2 = Vector2(face_pos.x - after_c.x, face_pos.z - after_c.z)
			if hspd > 0.65:
				var move_yaw: float = rad_to_deg(atan2(actual_v.x, actual_v.z))
				cactor.set_facing_yaw_deg(move_yaw)
			elif f_xz.length_squared() > 0.01:
				var face_yaw: float = rad_to_deg(atan2(f_xz.x, f_xz.y))
				cactor.set_facing_yaw_deg(face_yaw)
			if not cb.is_on_floor():
				cactor.set_motion_state("jump", actual_v)
			elif hspd > _r32_walk_speed + 0.9:
				cactor.set_motion_state("sprint", actual_v)
			elif hspd > 0.35:
				cactor.set_motion_state("walk", actual_v)
			else:
				cactor.set_motion_state("idle", Vector3.ZERO)
