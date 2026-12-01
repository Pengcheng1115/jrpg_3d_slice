extends R31PlayerController
class_name R32PlayerController

## Round 32 Seamless In-Place Multi-Floor & Xenoblade-2 Verticality Controller.
## - 100% IME-Immune Physical Keycodes: uses Input.is_physical_key_pressed() and
##   event.physical_keycode (fallback keycode) for ALL movement & hotkeys.
## - R4-Grade Wide Dual Camera (loaded from r32_city_contract.json):
##     * overhead (default): FOV 34.0 deg; ext dist 24.0m (10..58m, x0.88 / /0.88),
##       pitch -45.0 deg (-72..-16); int dist 18.5m (9..38m), pitch -45.0 deg (-70..-18).
##       ZERO spring-arm pullback in overhead mode; gentle terrain-clearance pitch-lift only.
##     * free_3d ([V]): FOV 48.0 deg; ext dist 9.0m (4..32m), pitch -14.0 deg (-65..+38);
##       int dist 6.8m (3.5..16m), pitch -10.0 deg (-58..+32) with active 3D spring-arm.
##     * MMB drag (or Shift+RMB) free-pans _cam_pan_offset 1:1 on ground plane [-118..118];
##       Home / C / WASD smoothly lerp _cam_pan_offset back to Vector3.ZERO.
## - Zero-fade seamless building state (set_seamless_building_state) with smooth camera
##   distance & interior lighting blending, preserving _cam_yaw_deg and zero teleport.
## - XC2 jump feel (JUMP_SPEED 7.75, GRAVITY 24.0, Coyote 0.12s, Jump Buffer 0.14s) +
##   smart companion ledge hops & rooftop/bridge vertical catch-up (> 1.3m).
## - 4-Layer Anti-Stuck Defense: safe_margin = 0.015, walkable-only step-up (<= 0.30m),
##   pure move_and_slide() on LAYER_SOLID, and runtime depenetration + tangent slide watchdog.

const R32_CONTRACT_PATH: String = "res://data/round32/r32_city_contract.json"
const R32_EXT_FALL_LIMIT_Y: float = -12.0
const R32_CAM_NEAR_EXT_OVERHEAD: float = 0.38
const R32_CAM_NEAR_CLOSE: float = 0.24
const R32_CAM_TERRAIN_CLEARANCE: float = 1.15
const R32_PAN_LIMIT_M: float = 118.0
const R32_INTERIOR_BLEND_SEC: float = 0.28

const R32_WALK_SPEED: float = 4.8
const R32_SPRINT_SPEED: float = 11.4
const R32_INT_SPRINT_SPEED: float = 8.6
const R32_JUMP_SPEED: float = 7.75
const R32_GRAVITY: float = 24.0
const R32_COYOTE_SEC: float = 0.12
const R32_JUMP_BUFFER_SEC: float = 0.14
const R32_SAFE_MARGIN: float = 0.015

var _r32_walk_speed: float = R32_WALK_SPEED
var _r32_sprint_speed: float = R32_SPRINT_SPEED
var _r32_int_sprint_speed: float = R32_INT_SPRINT_SPEED
var _r32_jump_speed: float = R32_JUMP_SPEED
var _r32_gravity: float = R32_GRAVITY
var _r32_coyote_sec: float = R32_COYOTE_SEC
var _r32_jump_buffer_sec: float = R32_JUMP_BUFFER_SEC
var _r32_safe_margin: float = R32_SAFE_MARGIN
var _r32_zoom_factor: float = 0.88

var _r32_initializing: bool = false

var _mmb_dragging: bool = false
var _cam_pan_offset: Vector3 = Vector3.ZERO
var _pan_y_offset: float = 0.0
var _pan_recentering: bool = false

var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _prev_jump_down: bool = false

var _stuck_move_timer: float = 0.0
var _watchdog_cap: CapsuleShape3D = CapsuleShape3D.new()
var _watchdog_sq: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _lens_probe_sphere: SphereShape3D = SphereShape3D.new()
var _lens_probe_sq: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()


func _init() -> void:
	_mode_cfg.clear()
	_ensure_default_mode_cfg()


func _ensure_default_mode_cfg() -> void:
	if not _mode_cfg.is_empty():
		return
	_mode_cfg = {
		"overhead": {
			"label_zh": "HD-2D 广域俯视角",
			"zoom_factor": 0.88,
			"exterior": {
				"fov": 34.0, "dist": 24.0, "pitch": -45.0,
				"pitch_min": -72.0, "pitch_max": -16.0,
				"zoom_min": 10.0, "zoom_max": 58.0,
			},
			"interior": {
				"fov": 34.0, "dist": 18.5, "pitch": -45.0,
				"pitch_min": -70.0, "pitch_max": -18.0,
				"zoom_min": 9.0, "zoom_max": 38.0,
			},
		},
		"free_3d": {
			"label_zh": "自由 3D（大仰俯角）",
			"zoom_factor": 0.88,
			"exterior": {
				"fov": 48.0, "dist": 9.0, "pitch": -14.0,
				"pitch_min": -65.0, "pitch_max": 38.0,
				"zoom_min": 4.0, "zoom_max": 32.0,
			},
			"interior": {
				"fov": 48.0, "dist": 6.8, "pitch": -10.0,
				"pitch_min": -58.0, "pitch_max": 32.0,
				"zoom_min": 3.5, "zoom_max": 16.0,
			},
		},
	}
	_reset_mode_user_states()


func _parse_contract(contract: Dictionary) -> void:
	_mode_cfg.clear()
	_ensure_default_mode_cfg()

	var use_contract: Dictionary = contract
	if use_contract.is_empty():
		var abs_p: String = ProjectSettings.globalize_path(R32_CONTRACT_PATH)
		var raw: String = ""
		if FileAccess.file_exists(abs_p):
			raw = FileAccess.get_file_as_string(abs_p)
		elif FileAccess.file_exists(R32_CONTRACT_PATH):
			raw = FileAccess.get_file_as_string(R32_CONTRACT_PATH)
		if not raw.is_empty():
			var parsed: Variant = JSON.parse_string(raw)
			if parsed is Dictionary:
				use_contract = parsed as Dictionary

	super._parse_contract(use_contract)

	var mv_v: Variant = use_contract.get("movement", {})
	if mv_v is Dictionary and not (mv_v as Dictionary).is_empty():
		var mv: Dictionary = mv_v as Dictionary
		_r32_walk_speed = float(mv.get("walk_speed", R32_WALK_SPEED))
		_r32_sprint_speed = float(mv.get("sprint_speed", R32_SPRINT_SPEED))
		_r32_int_sprint_speed = float(mv.get("interior_sprint_speed", R32_INT_SPRINT_SPEED))
		_r32_jump_speed = float(mv.get("jump_speed", R32_JUMP_SPEED))
		_r32_gravity = float(mv.get("gravity", R32_GRAVITY))
		_r32_coyote_sec = float(mv.get("coyote_time_sec", R32_COYOTE_SEC))
		_r32_jump_buffer_sec = float(mv.get("jump_buffer_sec", R32_JUMP_BUFFER_SEC))
		_r32_safe_margin = float(mv.get("safe_margin", R32_SAFE_MARGIN))

	var cm_v: Variant = use_contract.get("camera_modes", {})
	if cm_v is Dictionary:
		var cm: Dictionary = cm_v as Dictionary
		for mode_k: String in ["overhead", "free_3d"]:
			var src_v: Variant = cm.get(mode_k, null)
			if src_v is Dictionary:
				var src_d: Dictionary = src_v as Dictionary
				if src_d.has("zoom_factor"):
					var zf: float = clampf(float(src_d["zoom_factor"]), 0.70, 0.96)
					(_mode_cfg[mode_k] as Dictionary)["zoom_factor"] = zf
					if mode_k == "overhead":
						_r32_zoom_factor = zf

	_camera_mode = _default_camera_mode
	_reset_mode_user_states()


func _configure_body(body: CharacterBody3D) -> void:
	super._configure_body(body)
	body.safe_margin = _r32_safe_margin


func _spawn_party() -> void:
	_r32_initializing = true
	super._spawn_party()
	_r32_initializing = false

	if player_body != null:
		player_body.safe_margin = _r32_safe_margin
		player_body.wall_min_slide_angle = 0.0
		player_body.floor_block_on_wall = false
	for comp: Dictionary in companions:
		var cb: CharacterBody3D = comp.get("body", null) as CharacterBody3D
		if cb != null:
			cb.safe_margin = _r32_safe_margin
			cb.wall_min_slide_angle = 0.0
			cb.floor_block_on_wall = false

	if _camera_pivot != null:
		_camera_pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if player_cam != null:
		player_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

	_in_isolated_hall = false
	_isolated_hall_id = ""
	_isolated_floor_label = ""
	_in_interior = false
	_interior_building_id = ""
	_interior_floor_idx = -1
	_interior_room_title = ""
	_interior_blend_raw = 0.0
	_interior_blend = 0.0
	_cam_pan_offset = Vector3.ZERO
	_pan_y_offset = 0.0
	_pan_recentering = false
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	_prev_jump_down = false
	_stuck_move_timer = 0.0

	_camera_mode = _default_camera_mode
	_reset_mode_user_states()
	_load_slot_user_state_into_targets()
	_sprite_comp_blend = 0.0 if _camera_mode == "overhead" else 1.0

	var spawn_pos: Vector3 = _default_spawn.get("pos", Vector3(0.0, 18.0, 44.5)) as Vector3
	var spawn_yaw: float = float(_default_spawn.get("yaw", 180.0))
	var spawn_cam_yaw: float = float(_default_spawn.get("cam_yaw", 0.0))
	teleport_clean_with_party(spawn_pos, spawn_yaw, spawn_cam_yaw, true)
	_sync_camera_dof_and_tilt_shift()
	_sync_hud_camera_badge()


func _is_interior_space() -> bool:
	return _in_interior


func _get_active_zoom_factor() -> float:
	var mdict: Dictionary = _mode_cfg.get(_normalize_mode_name(_camera_mode), {}) as Dictionary
	return clampf(float(mdict.get("zoom_factor", _r32_zoom_factor)), 0.70, 0.96)


func _get_active_pivot_y(pitch_deg: float) -> float:
	if _camera_mode == "overhead":
		return EXTERIOR_PIVOT_Y
	var up_t: float = clampf(pitch_deg / 38.0, 0.0, 1.0)
	return lerpf(1.15, 1.38, up_t)


func reset_camera_user_state() -> void:
	_cam_pan_offset = Vector3.ZERO
	_pan_y_offset = 0.0
	_pan_recentering = false
	super.reset_camera_user_state()


func set_free_pan_offset(offset: Vector3) -> void:
	_cam_pan_offset = Vector3(
		clampf(offset.x, -R32_PAN_LIMIT_M, R32_PAN_LIMIT_M),
		0.0,
		clampf(offset.z, -R32_PAN_LIMIT_M, R32_PAN_LIMIT_M)
	)
	_pan_recentering = false


func get_free_pan_offset() -> Vector3:
	return _cam_pan_offset


func recenter_camera(instant: bool = false) -> void:
	if instant:
		_cam_pan_offset = Vector3.ZERO
		_pan_y_offset = 0.0
		_pan_recentering = false
		if player_body != null and player_cam != null:
			_update_camera_transform(0.0, true)
	else:
		_pan_recentering = true


func set_camera_zoom_dist(dist_m: float, instant: bool = false) -> void:
	var slot: Dictionary = _get_active_cam_slot()
	var z_min: float = float(slot.get("zoom_min", 3.5))
	var z_max: float = float(slot.get("zoom_max", 58.0))
	_cam_dist = clampf(dist_m, z_min, z_max)
	_save_current_slot_user_state()

	if _camera_mode == "overhead":
		_cam_target_dist = _cam_dist
	else:
		_instant_spring_snap = instant
		_probe_camera_spring_arm()
		_instant_spring_snap = false

	if instant:
		_mode_blend_active = false
		_mode_blend_t = 1.0
		_cam_smooth_dist = _cam_target_dist
		_visual_dist = _cam_target_dist
		_update_camera_transform(0.0, true)


func set_camera_pitch_deg(pitch_deg: float, instant: bool = false) -> void:
	var slot: Dictionary = _get_active_cam_slot()
	var p_min: float = float(slot.get("pitch_min", -72.0))
	var p_max: float = float(slot.get("pitch_max", 38.0))
	_cam_pitch_deg = clampf(pitch_deg, p_min, p_max)
	_save_current_slot_user_state()

	if instant:
		_mode_blend_active = false
		_mode_blend_t = 1.0
		_visual_pitch = _cam_pitch_deg
		_instant_spring_snap = true
		_probe_camera_spring_arm()
		_instant_spring_snap = false
		_cam_smooth_dist = _cam_target_dist
		_visual_dist = _cam_target_dist
		_update_camera_transform(0.0, true)


func set_seamless_building_state(
	bid: String,
	floor_idx: int,
	floor_label: String,
	is_inside: bool
) -> void:
	var was_inside: bool = _in_interior
	if was_inside != is_inside:
		_save_current_slot_user_state()

	_in_isolated_hall = false
	_isolated_hall_id = ""
	_isolated_floor_label = ""
	_in_interior = is_inside

	if is_inside:
		_interior_building_id = bid
		_interior_floor_idx = floor_idx
		_interior_room_title = floor_label
	else:
		_interior_building_id = ""
		_interior_floor_idx = -1
		_interior_room_title = floor_label

	if was_inside != is_inside:
		_load_slot_user_state_into_targets()
		if _camera_mode == "overhead":
			_cam_target_dist = _cam_dist
		else:
			_probe_camera_spring_arm()
		_sync_camera_dof_and_tilt_shift()


func set_inside_isolated_hall(hall_id: String, floor_label: String, is_inside: bool) -> void:
	set_seamless_building_state(hall_id, 0 if is_inside else -1, floor_label, is_inside)


func set_active_interior_state(state: Dictionary) -> void:
	if state.is_empty():
		set_seamless_building_state("", -1, "", false)
		return
	var in_int: bool = bool(state.get("in_seamless_interior", state.get("in_tavern", state.get("in_guild", false))))
	var bid: String = str(state.get("building_id", ""))
	var fidx: int = int(state.get("floor_idx", 0 if in_int else -1))
	var rtitle: String = str(state.get("room_title", ""))
	set_seamless_building_state(bid, fidx, rtitle, in_int)


func set_seamless_interior_state(primary_state: Dictionary, secondary_state: Dictionary = {}) -> void:
	if bool(primary_state.get("in_seamless_interior", primary_state.get("in_tavern", false))):
		set_active_interior_state(primary_state)
	elif bool(secondary_state.get("in_seamless_interior", secondary_state.get("in_guild_hall", secondary_state.get("in_guild", false)))):
		set_active_interior_state(secondary_state)
	else:
		var fallback_title: String = str(primary_state.get("room_title", secondary_state.get("room_title", "")))
		set_seamless_building_state("", -1, fallback_title, false)


func get_camera_pose() -> Dictionary:
	var d: Dictionary = super.get_camera_pose()
	d["pan_offset"] = _cam_pan_offset
	d["pan_y_offset"] = _pan_y_offset
	return d


func teleport_to_spot(spot_id: String) -> void:
	if not _teleport_spots.has(spot_id):
		return
	if _in_interior:
		set_seamless_building_state("", -1, "", false)
	var sp: Dictionary = _teleport_spots[spot_id] as Dictionary
	var pos: Vector3 = sp["pos"] as Vector3
	var yaw: float = float(sp["yaw"])
	var cyaw: float = float(sp["cam_yaw"])
	_riding_elevator = false
	teleport_clean_with_party(pos, yaw, cyaw, true)
	landmark_teleported.emit(spot_id, str(sp["label"]))
	if _ui_hud != null and _ui_hud.has_method("show_toast"):
		_ui_hud.call("show_toast", "已前往：%s" % str(sp["label"]), 2.0)


func snap_player_and_camera(
	world_pos: Vector3,
	player_yaw_deg: float,
	cam_yaw_deg: float,
	cam_pitch_deg: float = NAN,
	cam_dist: float = NAN
) -> void:
	if _r32_initializing:
		super.snap_player_and_camera(world_pos, player_yaw_deg, cam_yaw_deg, cam_pitch_deg, cam_dist)
		return
	_snap_party_and_camera_internal(world_pos, player_yaw_deg, cam_yaw_deg, cam_pitch_deg, cam_dist, true)


func _snap_party_and_camera_internal(
	world_pos: Vector3,
	player_yaw_deg: float,
	cam_yaw_deg: float,
	pitch_override: float,
	dist_override: float,
	instant_cam: bool
) -> void:
	_cam_pan_offset = Vector3.ZERO
	_pan_y_offset = 0.0
	_pan_recentering = false
	_stuck_move_timer = 0.0
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0

	super._snap_party_and_camera_internal(world_pos, player_yaw_deg, cam_yaw_deg, pitch_override, dist_override, instant_cam)

	if instant_cam and player_cam != null:
		player_cam.near = R32_CAM_NEAR_CLOSE if (_in_interior or _camera_mode == "free_3d") else R32_CAM_NEAR_EXT_OVERHEAD
		player_cam.far = R30_CAM_FAR


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return

	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		var kc: Key = ke.physical_keycode if ke.physical_keycode != KEY_NONE else ke.keycode
		var vp: Viewport = get_viewport()

		if kc == KEY_H:
			if _ui_hud != null and _ui_hud.has_method("toggle_controls_help"):
				_ui_hud.call("toggle_controls_help")
			if vp != null:
				vp.set_input_as_handled()
			return

		if kc == KEY_ESCAPE:
			if _mouse_captured or not _input_locked:
				_mouse_captured = not _mouse_captured
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED if _mouse_captured else Input.MOUSE_MODE_VISIBLE)
			if vp != null:
				vp.set_input_as_handled()
			return

		if kc == KEY_E:
			if not _input_locked or ke.keycode == KEY_NONE:
				interact_pressed.emit()
				if vp != null:
					vp.set_input_as_handled()
			return

		if _input_locked:
			if ke.keycode == KEY_NONE and kc in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
				interact_pressed.emit()
				if vp != null:
					vp.set_input_as_handled()
			return

		match kc:
			KEY_V:
				toggle_camera_mode()
				if vp != null:
					vp.set_input_as_handled()
				return
			KEY_Q:
				_cam_yaw_target -= 45.0
				if vp != null:
					vp.set_input_as_handled()
				return
			KEY_R:
				_cam_yaw_target += 45.0
				if vp != null:
					vp.set_input_as_handled()
				return
			KEY_C:
				recenter_camera(false)
				_align_camera_behind_player(false)
				if vp != null:
					vp.set_input_as_handled()
				return
			KEY_HOME:
				recenter_camera(false)
				if vp != null:
					vp.set_input_as_handled()
				return
			KEY_B:
				bag_pressed.emit()
				if vp != null:
					vp.set_input_as_handled()
				return
			KEY_T:
				_user_tilt_shift_pref = not _user_tilt_shift_pref
				_sync_camera_dof_and_tilt_shift()
				if _ui_hud != null and _ui_hud.has_method("show_toast"):
					var ts_txt: String = "已开启" if _user_tilt_shift_pref else "已关闭"
					if _camera_mode == "free_3d":
						ts_txt = "自由视角全屏清晰"
					_ui_hud.call("show_toast", "移轴边缘景深：%s" % ts_txt, 2.2)
				if vp != null:
					vp.set_input_as_handled()
				return
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0:
				teleport_to_spot(_spot_id_for_keycode(kc))
				if vp != null:
					vp.set_input_as_handled()
				return
		return

	if _input_locked:
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_rmb_dragging = mb.pressed
			return
		if mb.button_index == MOUSE_BUTTON_MIDDLE:
			_mmb_dragging = mb.pressed
			if _mmb_dragging:
				_pan_recentering = false
			return
		var slot: Dictionary = _get_active_cam_slot()
		var z_min: float = float(slot.get("zoom_min", 4.0))
		var z_max: float = float(slot.get("zoom_max", 58.0))
		var zf: float = _get_active_zoom_factor()
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_cam_dist = clampf(_cam_dist * zf, z_min, z_max)
			_save_current_slot_user_state()
			return
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_cam_dist = clampf(_cam_dist / zf, z_min, z_max)
			_save_current_slot_user_state()
			return
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var delta_px: Vector2 = mm.screen_relative if mm.screen_relative.length_squared() > 0.0001 else mm.relative
		var shift_held: bool = mm.shift_pressed or Input.is_physical_key_pressed(KEY_SHIFT)
		if _mmb_dragging or (_rmb_dragging and shift_held):
			_pan_recentering = false
			_apply_mouse_pan(delta_px)
			return
		if _mouse_captured or _rmb_dragging:
			var slot_m: Dictionary = _get_active_cam_slot()
			var p_min: float = float(slot_m.get("pitch_min", -72.0))
			var p_max: float = float(slot_m.get("pitch_max", 38.0))
			_cam_yaw_target -= delta_px.x * 0.24
			_cam_pitch_deg = clampf(_cam_pitch_deg - delta_px.y * 0.16, p_min, p_max)
			_save_current_slot_user_state()
		return


func _apply_mouse_pan(delta_px: Vector2) -> void:
	if delta_px.length_squared() < 0.0001:
		return
	var yaw_r: float = deg_to_rad(_cam_yaw_deg)
	var cam_fwd: Vector3 = Vector3(-sin(yaw_r), 0.0, -cos(yaw_r))
	var cam_right: Vector3 = Vector3(cos(yaw_r), 0.0, -sin(yaw_r))
	var vp: Viewport = get_viewport()
	var vp_h: float = maxf(360.0, vp.get_visible_rect().size.y if vp != null else 1080.0)
	var fov_now: float = _effective_fov if _effective_fov > 1.0 else 34.0
	var dist_now: float = maxf(2.0, _effective_dist)
	var pitch_abs: float = absf(_effective_pitch)
	var pan_scale: float = (2.0 * tan(deg_to_rad(fov_now * 0.5)) * dist_now) / vp_h
	var pitch_comp: float = 1.0 / maxf(0.45, sin(deg_to_rad(pitch_abs)))
	var pan_world: Vector3 = (
		-cam_right * (delta_px.x * pan_scale)
		+ cam_fwd * (delta_px.y * pan_scale * pitch_comp)
	)
	_cam_pan_offset = Vector3(
		clampf(_cam_pan_offset.x + pan_world.x, -R32_PAN_LIMIT_M, R32_PAN_LIMIT_M),
		0.0,
		clampf(_cam_pan_offset.z + pan_world.z, -R32_PAN_LIMIT_M, R32_PAN_LIMIT_M)
	)


func _sample_terrain_y_under_cam(
	space: PhysicsDirectSpaceState3D,
	cam_pos: Vector3,
	ref_y: float,
	excl: Array[RID]
) -> float:
	if space == null:
		return -999.0
	var from_p: Vector3 = Vector3(cam_pos.x, maxf(cam_pos.y + 28.0, ref_y + 42.0), cam_pos.z)
	var to_p: Vector3 = Vector3(cam_pos.x, minf(ref_y - 36.0, -16.0), cam_pos.z)
	var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from_p, to_p, LAYER_WALKABLE, excl)
	rq.collide_with_areas = false
	rq.collide_with_bodies = true
	rq.hit_from_inside = false
	var hit: Dictionary = space.intersect_ray(rq)
	if not hit.is_empty():
		return (hit["position"] as Vector3).y
	return -999.0


func _is_cam_lens_overlapping(
	space: PhysicsDirectSpaceState3D,
	cam_pos: Vector3,
	excl: Array[RID]
) -> bool:
	if space == null:
		return false
	_lens_probe_sphere.radius = 0.25
	_lens_probe_sq.shape = _lens_probe_sphere
	_lens_probe_sq.transform = Transform3D(Basis.IDENTITY, cam_pos)
	_lens_probe_sq.collision_mask = LAYER_WALKABLE | LAYER_SOLID
	_lens_probe_sq.collide_with_areas = false
	_lens_probe_sq.collide_with_bodies = true
	_lens_probe_sq.exclude = excl
	return not space.intersect_shape(_lens_probe_sq, 1).is_empty()


func _compute_overhead_safe_pitch_deg(
	focus: Vector3,
	yaw_deg: float,
	user_pitch_deg: float,
	dist: float
) -> float:
	if _camera_mode != "overhead" or _is_interior_space():
		return user_pitch_deg
	if player_body == null or not player_body.is_inside_tree():
		return user_pitch_deg
	var world: World3D = player_body.get_world_3d()
	var space: PhysicsDirectSpaceState3D = world.direct_space_state if world != null else null
	if space == null:
		return user_pitch_deg

	var slot: Dictionary = _get_active_cam_slot()
	var p_min: float = float(slot.get("pitch_min", -72.0))
	var p_max: float = float(slot.get("pitch_max", -16.0))
	var excl: Array[RID] = [player_body.get_rid()]
	for comp: Dictionary in companions:
		var cb: CharacterBody3D = comp.get("body", null) as CharacterBody3D
		if cb != null:
			excl.append(cb.get_rid())
	for er: RID in _camera_exclude_rids:
		excl.append(er)

	var yaw_r: float = deg_to_rad(yaw_deg)
	var test_pitch: float = user_pitch_deg
	var result_pitch: float = user_pitch_deg
	for step_i: int in range(14):
		var pitch_r: float = deg_to_rad(test_pitch)
		var back_dir: Vector3 = Vector3(sin(yaw_r) * cos(pitch_r), -sin(pitch_r), cos(yaw_r) * cos(pitch_r)).normalized()
		var cam_pos: Vector3 = focus + back_dir * dist
		var ty: float = _sample_terrain_y_under_cam(space, cam_pos, focus.y, excl)
		var terrain_ok: bool = (ty < -500.0) or (cam_pos.y >= ty + R32_CAM_TERRAIN_CLEARANCE)
		var lens_ok: bool = not _is_cam_lens_overlapping(space, cam_pos, excl)
		if terrain_ok and lens_ok:
			result_pitch = test_pitch
			break
		var step_deg: float = 2.5 if step_i < 4 else 5.2
		test_pitch -= step_deg
		if test_pitch <= p_min:
			result_pitch = p_min
			break
		result_pitch = clampf(test_pitch, p_min, p_max)
	return result_pitch


func _probe_camera_spring_arm() -> void:
	if player_body == null:
		return

	# Overhead mode: ZERO spring-arm pullback (max_uncommanded_dist_drift_m == 0.0!).
	if _camera_mode == "overhead":
		_cam_target_dist = _cam_dist
		return

	var ppos: Vector3 = player_body.global_position
	var pivot_y: float = _cam_smooth_y if _has_cam_smooth else (ppos.y + _get_active_pivot_y(_cam_pitch_deg))
	var target_pt: Vector3 = Vector3(ppos.x + _cam_pan_offset.x, pivot_y + _pan_y_offset, ppos.z + _cam_pan_offset.z)
	var yaw_r: float = deg_to_rad(_cam_yaw_deg)
	var pitch_r: float = deg_to_rad(_cam_pitch_deg)
	var back_dir: Vector3 = Vector3(sin(yaw_r) * cos(pitch_r), -sin(pitch_r), cos(yaw_r) * cos(pitch_r)).normalized()
	var desired: float = _cam_dist
	var min_pull_dist: float = 1.45 if _is_interior_space() else 2.20

	if player_body.is_inside_tree():
		var world: World3D = player_body.get_world_3d()
		if world != null and world.direct_space_state != null:
			var space: PhysicsDirectSpaceState3D = world.direct_space_state
			var excl: Array[RID] = [player_body.get_rid()]
			for comp: Dictionary in companions:
				var cb: CharacterBody3D = comp.get("body", null) as CharacterBody3D
				if cb != null:
					excl.append(cb.get_rid())
			for er: RID in _camera_exclude_rids:
				excl.append(er)

			_q_cam_sphere.radius = 0.22
			_q_cam_shape.shape = _q_cam_sphere
			_q_cam_shape.transform = Transform3D(Basis.IDENTITY, target_pt)
			_q_cam_shape.motion = back_dir * _cam_dist
			_q_cam_shape.collision_mask = LAYER_CAMERA_WALL | LAYER_SOLID
			_q_cam_shape.collide_with_areas = false
			_q_cam_shape.collide_with_bodies = true
			_q_cam_shape.exclude = excl
			var m_res: PackedFloat32Array = space.cast_motion(_q_cam_shape)
			if m_res.size() >= 2 and float(m_res[0]) < 0.999 and float(m_res[0]) > 0.08:
				var hit_d: float = float(m_res[0]) * _cam_dist
				desired = clampf(hit_d - 0.28, min_pull_dist, desired)

			var end_pt: Vector3 = target_pt + back_dir * desired
			var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				target_pt, end_pt, LAYER_CAMERA_WALL | LAYER_SOLID, excl
			)
			rq.collide_with_areas = false
			rq.collide_with_bodies = true
			rq.hit_from_inside = false
			var ray_hit: Dictionary = space.intersect_ray(rq)
			if not ray_hit.is_empty():
				var hit_pos: Vector3 = ray_hit.get("position", end_pt) as Vector3
				var d_enter: float = target_pt.distance_to(hit_pos)
				if d_enter > 0.75 and d_enter < desired - 0.30:
					var hit_col: Object = ray_hit.get("collider", null)
					var is_cam_wall: bool = (hit_col is CollisionObject3D) and (((hit_col as CollisionObject3D).collision_layer & LAYER_CAMERA_WALL) != 0)
					var is_thick: bool = is_cam_wall or _is_interior_space()
					if not is_thick:
						for probe_off: float in [0.16, 0.38, 0.75]:
							var pd: float = minf(desired - 0.04, d_enter + probe_off)
							var pq: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
							pq.position = target_pt + back_dir * pd
							pq.collision_mask = LAYER_SOLID
							pq.collide_with_areas = false
							pq.collide_with_bodies = true
							pq.exclude = excl
							if not space.intersect_point(pq, 1).is_empty():
								is_thick = true
								break
					if is_thick:
						desired = clampf(d_enter - 0.32, min_pull_dist, desired)

			if back_dir.y < -0.02:
				var floor_end: Vector3 = target_pt + back_dir * desired
				var frq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
					target_pt, floor_end, LAYER_WALKABLE, excl
				)
				frq.collide_with_areas = false
				frq.collide_with_bodies = true
				frq.hit_from_inside = false
				var floor_hit: Dictionary = space.intersect_ray(frq)
				if not floor_hit.is_empty():
					var f_pos: Vector3 = floor_hit.get("position", floor_end) as Vector3
					var d_floor: float = target_pt.distance_to(f_pos)
					if d_floor > 0.60 and d_floor < desired:
						desired = clampf(d_floor - 0.36, min_pull_dist, desired)

	if _instant_spring_snap or not _has_cam_smooth:
		_cam_target_dist = desired
	else:
		var dt_phys: float = clampf(get_physics_process_delta_time(), 0.004, 0.033)
		var max_step: float = clampf((14.0 if desired < _cam_target_dist else 5.0) * dt_phys, 0.04, 0.38)
		_cam_target_dist = move_toward(_cam_target_dist, desired, max_step)


func _update_camera_transform(dt: float, force_raw: bool = false) -> void:
	if player_body == null or player_cam == null or _camera_pivot == null:
		return

	var in_int_now: bool = _is_interior_space()
	var target_b: float = 1.0 if in_int_now else 0.0
	if force_raw and dt >= 0.99:
		_interior_blend_raw = target_b
	else:
		_interior_blend_raw = move_toward(_interior_blend_raw, target_b, clampf(dt, 0.0, 0.1) / R32_INTERIOR_BLEND_SEC)
	var tb: float = clampf(_interior_blend_raw, 0.0, 1.0)
	_interior_blend = tb * tb * (3.0 - 2.0 * tb)

	if _camera_mode == "overhead":
		_cam_target_dist = _cam_dist

	var slot: Dictionary = _get_active_cam_slot()
	var target_fov: float = float(slot.get("fov", 34.0))
	var target_sprite_b: float = 0.0 if _camera_mode == "overhead" else 1.0

	var c_dt: float = clampf(dt, 0.0, 0.05)
	if _pan_recentering and not force_raw:
		if _cam_pan_offset.length_squared() < 0.00001:
			_cam_pan_offset = Vector3.ZERO
			_pan_y_offset = 0.0
			_pan_recentering = false
		else:
			var pan_k: float = 1.0 - exp(-14.0 * c_dt)
			_cam_pan_offset = _cam_pan_offset.lerp(Vector3.ZERO, pan_k)
			_pan_y_offset = lerpf(_pan_y_offset, 0.0, pan_k)
			if _cam_pan_offset.length() < 0.002:
				_cam_pan_offset = Vector3.ZERO
				_pan_y_offset = 0.0
				_pan_recentering = false

	var body_origin: Vector3 = player_body.global_position if force_raw else player_body.get_global_transform_interpolated().origin
	var pivot_off: float = _get_active_pivot_y(_cam_pitch_deg)
	var raw_y: float = body_origin.y + pivot_off
	if force_raw or not _has_cam_smooth or absf(raw_y - _cam_smooth_y) > 4.0:
		_cam_smooth_y = raw_y
		_has_cam_smooth = true
	else:
		var y_rate: float = 24.0 if _riding_elevator else 18.0
		_cam_smooth_y = lerpf(_cam_smooth_y, raw_y, 1.0 - exp(-y_rate * c_dt))

	if not _pan_recentering and _cam_pan_offset.length_squared() > 0.04 and not _is_interior_space():
		var w3d: World3D = player_body.get_world_3d()
		var sp: PhysicsDirectSpaceState3D = w3d.direct_space_state if w3d != null else null
		if sp != null:
			var gx: float = body_origin.x + _cam_pan_offset.x
			var gz: float = body_origin.z + _cam_pan_offset.z
			var pan_ground_y: float = _sample_terrain_y_under_cam(sp, Vector3(gx, _cam_smooth_y, gz), body_origin.y, [player_body.get_rid()])
			if pan_ground_y > -500.0 and pan_ground_y <= body_origin.y + 8.0:
				var desired_py: float = clampf(pan_ground_y - body_origin.y, -24.0, 10.0)
				_pan_y_offset = desired_py if force_raw else lerpf(_pan_y_offset, desired_py, 1.0 - exp(-10.0 * c_dt))
	elif _cam_pan_offset.length_squared() <= 0.04:
		_pan_y_offset = 0.0 if force_raw else lerpf(_pan_y_offset, 0.0, 1.0 - exp(-12.0 * c_dt))

	var target_pt: Vector3 = Vector3(
		body_origin.x + _cam_pan_offset.x,
		_cam_smooth_y + _pan_y_offset,
		body_origin.z + _cam_pan_offset.z
	)

	var safe_pitch_goal: float = _cam_pitch_deg
	if _camera_mode == "overhead":
		var check_dist: float = _cam_dist if force_raw else _cam_smooth_dist
		safe_pitch_goal = _compute_overhead_safe_pitch_deg(target_pt, _cam_yaw_deg, _cam_pitch_deg, check_dist)

	if force_raw:
		_cam_smooth_dist = _cam_target_dist
		_mode_blend_active = false
		_mode_blend_t = 1.0
		_visual_fov = target_fov
		_visual_pitch = safe_pitch_goal
		_visual_dist = _cam_target_dist
		_sprite_comp_blend = target_sprite_b
	else:
		var d_rate: float = 12.0 if _cam_target_dist < _cam_smooth_dist else 8.0
		_cam_smooth_dist = lerpf(_cam_smooth_dist, _cam_target_dist, 1.0 - exp(-d_rate * c_dt))
		if _mode_blend_active:
			_mode_blend_t = minf(1.0, _mode_blend_t + c_dt / MODE_BLEND_SEC)
			var ms: float = _mode_blend_t * _mode_blend_t * (3.0 - 2.0 * _mode_blend_t)
			_visual_fov = lerpf(_blend_from_fov, target_fov, ms)
			_visual_pitch = lerpf(_blend_from_pitch, safe_pitch_goal, ms)
			_visual_dist = lerpf(_blend_from_dist, _cam_smooth_dist, ms)
			_sprite_comp_blend = lerpf(_blend_from_sprite, target_sprite_b, ms)
			if _mode_blend_t >= 1.0:
				_mode_blend_active = false
		else:
			_visual_fov = target_fov
			var p_rate: float = 16.0 if safe_pitch_goal < _cam_pitch_deg else 24.0
			_visual_pitch = lerpf(_visual_pitch, safe_pitch_goal, 1.0 - exp(-p_rate * c_dt))
			_visual_dist = _cam_smooth_dist
			_sprite_comp_blend = target_sprite_b

	_effective_fov = _visual_fov
	_effective_pitch = _visual_pitch
	_effective_dist = _visual_dist

	_camera_pivot.global_position = target_pt

	var yaw_r: float = deg_to_rad(_cam_yaw_deg)
	var pitch_r: float = deg_to_rad(_effective_pitch)
	var back_dir: Vector3 = Vector3(sin(yaw_r) * cos(pitch_r), -sin(pitch_r), cos(yaw_r) * cos(pitch_r)).normalized()
	var cam_pos: Vector3 = target_pt + back_dir * _effective_dist

	player_cam.near = R32_CAM_NEAR_CLOSE if (in_int_now or _camera_mode == "free_3d") else R32_CAM_NEAR_EXT_OVERHEAD
	player_cam.far = R30_CAM_FAR
	player_cam.fov = _effective_fov
	player_cam.global_position = cam_pos
	player_cam.look_at(target_pt, Vector3.UP)

	_apply_overhead_sprite_scale(_effective_pitch, _sprite_comp_blend)

	if _cam_attrs != null and _camera_mode == "overhead":
		_cam_attrs.dof_blur_near_distance = maxf(2.0, _effective_dist - 7.5)

	if _lighting_rig != null:
		if _lighting_rig.has_method("sync_sky_camera_dir"):
			_lighting_rig.call("sync_sky_camera_dir", cam_pos, target_pt)
		if _lighting_rig.has_method("set_indoor_blend"):
			_lighting_rig.call("set_indoor_blend", _interior_blend)


func _apply_overhead_sprite_scale(pitch_deg: float, sprite_blend: float) -> void:
	var steep_t: float = clampf((-pitch_deg - 42.0) / 30.0, 0.0, 1.0)
	var overhead_sy: float = lerpf(1.14, 1.34, steep_t)
	var b: float = clampf(sprite_blend, 0.0, 1.0)
	var s_xz: float = lerpf(1.04, 1.0, b)
	var s_y: float = lerpf(overhead_sy, 1.0, b)
	var actor_scale: Vector3 = Vector3(s_xz, s_y, s_xz)
	if aren_actor != null:
		aren_actor.scale = actor_scale
	for comp: Dictionary in companions:
		var ca: R25HD2DSpriteActor = comp.get("actor", null) as R25HD2DSpriteActor
		if ca != null:
			ca.scale = actor_scale


func _process(dt: float) -> void:
	if _active:
		super._process(dt)
		return
	if player_body == null or aren_actor == null:
		return
	var vp: Viewport = get_viewport()
	var vp_cam: Camera3D = vp.get_camera_3d() if vp != null else null
	if vp_cam != null and vp_cam != player_cam and is_instance_valid(vp_cam):
		var bz_y: float = clampf(vp_cam.global_transform.basis.z.y, -1.0, 1.0)
		var cam_pitch_deg: float = -rad_to_deg(asin(bz_y))
		var use_blend: float = 0.0 if (_camera_mode == "overhead" and cam_pitch_deg < -10.0) else 1.0
		_apply_overhead_sprite_scale(cam_pitch_deg, use_blend)


func _step_player_movement(dt: float) -> void:
	var wish_dir: Vector3 = Vector3.ZERO
	var sprinting: bool = false
	var jump_down: bool = false

	if _scripted_enabled:
		sprinting = bool(_scripted_keys.get("Shift", false))
		jump_down = bool(_scripted_keys.get("Space", false))
		if _scripted_use_world_dir:
			wish_dir = _scripted_world_dir
		else:
			var mx: float = (1.0 if bool(_scripted_keys.get("D", false)) else 0.0) - (1.0 if bool(_scripted_keys.get("A", false)) else 0.0)
			var mz: float = (1.0 if bool(_scripted_keys.get("S", false)) else 0.0) - (1.0 if bool(_scripted_keys.get("W", false)) else 0.0)
			var inp: Vector2 = Vector2(mx, mz)
			if inp.length_squared() > 1.0:
				inp = inp.normalized()
			wish_dir = Basis(Vector3.UP, deg_to_rad(_cam_yaw_deg)) * Vector3(inp.x, 0.0, inp.y)
			wish_dir.y = 0.0
	else:
		# 100% IME-immune physical keycodes
		var mx: float = (1.0 if (Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) else 0.0) - (1.0 if (Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)) else 0.0)
		var mz: float = (1.0 if (Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) else 0.0) - (1.0 if (Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)) else 0.0)
		var inp: Vector2 = Vector2(mx, mz)
		if inp.length_squared() > 1.0:
			inp = inp.normalized()
		wish_dir = Basis(Vector3.UP, deg_to_rad(_cam_yaw_deg)) * Vector3(inp.x, 0.0, inp.y)
		wish_dir.y = 0.0
		sprinting = Input.is_physical_key_pressed(KEY_SHIFT)
		jump_down = Input.is_physical_key_pressed(KEY_SPACE)

	var jump_just_pressed: bool = jump_down and not _prev_jump_down
	_prev_jump_down = jump_down

	if wish_dir.length_squared() > 0.001:
		wish_dir = wish_dir.normalized()
		if not _mmb_dragging and _cam_pan_offset.length_squared() > 0.0001:
			_pan_recentering = true
		var target_yaw: float = rad_to_deg(atan2(wish_dir.x, wish_dir.z))
		_last_facing_yaw_deg = _lerp_angle_deg(_last_facing_yaw_deg, target_yaw, minf(1.0, dt * 16.0))
		if aren_actor != null:
			aren_actor.set_facing_dir(wish_dir)

	var max_sprint: float = _r32_int_sprint_speed if _is_interior_space() else _r32_sprint_speed
	var spd: float = _scripted_speed_override if (_scripted_enabled and _scripted_speed_override > 0.0) else (max_sprint if sprinting else _r32_walk_speed)
	var target_vx: float = wish_dir.x * spd
	var target_vz: float = wish_dir.z * spd
	var cur_h: Vector2 = Vector2(player_body.velocity.x, player_body.velocity.z)
	var tgt_h: Vector2 = Vector2(target_vx, target_vz)
	var on_floor_now: bool = player_body.is_on_floor()
	var rate: float = (MOVE_ACCEL if on_floor_now else MOVE_ACCEL * 0.88) if tgt_h.length_squared() > 0.01 else (MOVE_DECEL if on_floor_now else 14.0)
	var next_h: Vector2 = cur_h.move_toward(tgt_h, rate * dt)
	player_body.velocity.x = next_h.x
	player_body.velocity.z = next_h.y

	# XC2 Coyote Time (0.12s) + Jump Buffer (0.14s)
	if on_floor_now:
		_coyote_timer = _r32_coyote_sec
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - dt)

	if jump_just_pressed or (_scripted_enabled and jump_down and on_floor_now):
		_jump_buffer_timer = _r32_jump_buffer_sec
	else:
		_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - dt)

	if _coyote_timer > 0.0 and _jump_buffer_timer > 0.0:
		player_body.velocity.y = _r32_jump_speed
		_coyote_timer = 0.0
		_jump_buffer_timer = 0.0
	elif on_floor_now:
		player_body.velocity.y = 0.0
	else:
		player_body.velocity.y -= _r32_gravity * dt

	var before_pos: Vector3 = player_body.global_position
	_move_body_with_step_up(player_body, dt)

	if player_body.global_position.y < R32_EXT_FALL_LIMIT_Y:
		teleport_to_spot("1")
		return

	var moved_step: float = player_body.global_position.distance_to(before_pos)
	var actual_hspd: float = Vector2(player_body.global_position.x - before_pos.x, player_body.global_position.z - before_pos.z).length() / maxf(dt, 0.001)

	# Layer 4 Runtime Anti-Stuck Watchdog
	if wish_dir.length_squared() > 0.001 and actual_hspd < 0.08:
		_stuck_move_timer += dt
		if _stuck_move_timer > 0.35:
			if _apply_runtime_depenetration_watchdog(wish_dir):
				_stuck_move_timer = 0.16
	else:
		_stuck_move_timer = 0.0

	var prev_crumb: Vector3 = _breadcrumbs[0] if not _breadcrumbs.is_empty() else player_body.global_position
	if _breadcrumbs.is_empty() or player_body.global_position.distance_to(prev_crumb) >= TRAIL_STEP_M:
		_breadcrumbs.push_front(player_body.global_position)
		if _breadcrumbs.size() > TRAIL_MAX_PTS:
			_breadcrumbs.pop_back()

	actual_hspd = Vector2(player_body.global_position.x - before_pos.x, player_body.global_position.z - before_pos.z).length() / maxf(dt, 0.001)
	var want_moving: bool = wish_dir.length_squared() > 0.001 and actual_hspd > 0.35
	if want_moving:
		_player_was_moving = true
		_player_idle_anchor = player_body.global_position
	elif _player_was_moving and moved_step < 0.005:
		_player_was_moving = false
		_player_idle_anchor = player_body.global_position

	if aren_actor != null:
		var anim_vel: Vector3 = Vector3(
			(player_body.global_position.x - before_pos.x) / maxf(dt, 0.001),
			player_body.velocity.y,
			(player_body.global_position.z - before_pos.z) / maxf(dt, 0.001)
		)
		var hspd: float = Vector2(anim_vel.x, anim_vel.z).length()
		if not player_body.is_on_floor():
			aren_actor.set_motion_state("jump", anim_vel)
		elif hspd > _r32_walk_speed + 0.9:
			aren_actor.set_motion_state("sprint", anim_vel)
		elif hspd > 0.35:
			aren_actor.set_motion_state("walk", anim_vel)
		else:
			aren_actor.set_motion_state("idle", Vector3.ZERO)


func _apply_runtime_depenetration_watchdog(wish_dir: Vector3) -> bool:
	if player_body == null or not player_body.is_inside_tree():
		return false
	var world: World3D = player_body.get_world_3d()
	if world == null or world.direct_space_state == null:
		return false
	var space: PhysicsDirectSpaceState3D = world.direct_space_state

	_watchdog_cap.radius = 0.302
	_watchdog_cap.height = CHAR_HEIGHT_M - 0.04
	_watchdog_sq.shape = _watchdog_cap
	_watchdog_sq.transform = Transform3D(Basis.IDENTITY, player_body.global_position + Vector3(0.0, CHAR_HEIGHT_M * 0.5 + 0.02, 0.0))
	_watchdog_sq.collision_mask = LAYER_SOLID
	_watchdog_sq.collide_with_areas = false
	_watchdog_sq.collide_with_bodies = true
	_watchdog_sq.exclude = [player_body.get_rid()]

	var hits: Array[Dictionary] = space.intersect_shape(_watchdog_sq, 4)
	if hits.is_empty():
		return false

	var n_xz: Vector3 = Vector3.ZERO
	var rest: Dictionary = space.get_rest_info(_watchdog_sq)
	if not rest.is_empty():
		var rn: Vector3 = rest.get("normal", Vector3.ZERO) as Vector3
		n_xz = Vector3(rn.x, 0.0, rn.z)

	if n_xz.length_squared() < 0.0001:
		var waist: Vector3 = player_body.global_position + Vector3(0.0, 0.72, 0.0)
		var best_d: float = 1e9
		for ai: int in range(8):
			var ang: float = float(ai) * (TAU / 8.0)
			var dir: Vector3 = Vector3(cos(ang), 0.0, sin(ang))
			var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(waist, waist + dir * 0.58, LAYER_SOLID, [player_body.get_rid()])
			rq.collide_with_areas = false
			rq.collide_with_bodies = true
			rq.hit_from_inside = true
			var rh: Dictionary = space.intersect_ray(rq)
			if not rh.is_empty():
				var hp: Vector3 = rh.get("position", waist) as Vector3
				var hd: float = waist.distance_to(hp)
				if hd < best_d:
					best_d = hd
					var hn: Vector3 = rh.get("normal", -dir) as Vector3
					var cand_n: Vector3 = Vector3(hn.x, 0.0, hn.z)
					n_xz = cand_n if cand_n.length_squared() > 0.0001 else -dir

	if n_xz.length_squared() < 0.0001:
		return false
	n_xz = n_xz.normalized()

	player_body.move_and_collide(n_xz * 0.06)

	var tang: Vector3 = Vector3(-n_xz.z, 0.0, n_xz.x)
	if tang.dot(wish_dir) < 0.0:
		tang = -tang
	player_body.velocity.x += tang.x * 2.4
	player_body.velocity.z += tang.z * 2.4
	player_body.move_and_slide()
	return true


func _move_body_with_step_up(body: CharacterBody3D, dt: float) -> void:
	# Layer 3 Safe Step-Up: NEVER step up on LAYER_SOLID walls/furniture/pedestals,
	# and NEVER roll back global_transform (eliminates box-corner deadlock).
	var hvel: Vector3 = Vector3(body.velocity.x, 0.0, body.velocity.z)
	if not body.is_on_floor() or body.velocity.y > 0.25 or hvel.length_squared() < 0.01:
		body.move_and_slide()
		return

	var orig_tf: Transform3D = body.global_transform
	var orig_vel: Vector3 = body.velocity
	_q_motion0.from = orig_tf
	_q_motion0.motion = hvel * dt
	_q_motion0.margin = body.safe_margin
	if not PhysicsServer3D.body_test_motion(body.get_rid(), _q_motion0, _r_motion0):
		body.move_and_slide()
		return

	var n0: Vector3 = _r_motion0.get_collision_normal(0)
	if n0.y >= 0.72:
		body.move_and_slide()
		return

	var col0: Object = _r_motion0.get_collider(0)
	var is_walkable_hit: bool = (col0 is CollisionObject3D) and (((col0 as CollisionObject3D).collision_layer & LAYER_WALKABLE) != 0)
	if not is_walkable_hit:
		body.move_and_slide()
		return

	if _try_safe_step_up_r32(body, orig_tf, hvel.normalized(), hvel.length() * dt, _r_motion0.get_travel()):
		body.velocity = Vector3(orig_vel.x, 0.0, orig_vel.z)
		body.move_and_slide()
		return

	body.move_and_slide()


func _try_safe_step_up_r32(
	body: CharacterBody3D,
	orig_tf: Transform3D,
	cand_dir: Vector3,
	horiz_dist: float,
	base_travel: Vector3
) -> bool:
	_q_motion_up.from = orig_tf
	_q_motion_up.motion = Vector3(0.0, 0.32, 0.0)
	_q_motion_up.margin = body.safe_margin
	var hit_up: bool = PhysicsServer3D.body_test_motion(body.get_rid(), _q_motion_up, _r_motion_up)
	var up_avail: float = _r_motion_up.get_travel().y if hit_up else 0.32
	if up_avail < 0.08:
		return false
	var up_tf: Transform3D = orig_tf.translated(Vector3(0.0, up_avail, 0.0))

	var probe_dist: float = maxf(horiz_dist + 0.04, 0.14)
	_q_motion_fwd.from = up_tf
	_q_motion_fwd.motion = cand_dir * probe_dist
	_q_motion_fwd.margin = body.safe_margin
	var hit_fwd: bool = PhysicsServer3D.body_test_motion(body.get_rid(), _q_motion_fwd, _r_motion_fwd)
	if hit_fwd:
		var fwd_moved: float = _r_motion_fwd.get_travel().dot(cand_dir)
		if _r_motion_fwd.get_collision_normal(0).y < 0.60 and fwd_moved <= base_travel.dot(cand_dir) + 0.03:
			return false
		if fwd_moved < 0.04:
			return false
	var fwd_travel: Vector3 = _r_motion_fwd.get_travel() if hit_fwd else (cand_dir * probe_dist)
	var top_tf: Transform3D = up_tf.translated(fwd_travel)

	_q_motion_down.from = top_tf
	_q_motion_down.motion = Vector3(0.0, -(up_avail + 0.04), 0.0)
	_q_motion_down.margin = body.safe_margin
	if not PhysicsServer3D.body_test_motion(body.get_rid(), _q_motion_down, _r_motion_down):
		return false
	if _r_motion_down.get_collision_normal(0).y < 0.72:
		return false
	var col_down: Object = _r_motion_down.get_collider(0)
	if not (col_down is CollisionObject3D) or (((col_down as CollisionObject3D).collision_layer) & LAYER_WALKABLE) == 0:
		return false
	var landing_y: float = top_tf.origin.y + _r_motion_down.get_travel().y
	var dy: float = landing_y - orig_tf.origin.y
	if dy <= 0.015 or dy > 0.305:
		return false
	body.global_position.y = landing_y + 0.004
	return true


func _find_companion_catchup_spot(cb: CharacterBody3D, ppos: Vector3, arc_dist: float) -> Vector3:
	var sample: Dictionary = _sample_trail_at_arc_dist(arc_dist)
	var sp: Vector3 = sample.get("pos", ppos) as Vector3
	if absf(sp.y - ppos.y) <= 0.95 and _is_capsule_clear(cb, sp):
		var sg: Dictionary = _probe_ground(sp.x, sp.z, ppos.y)
		if bool(sg.get("hit", false)) and absf(float(sg["y"]) - ppos.y) <= 0.95:
			return Vector3(sp.x, float(sg["y"]), sp.z)

	for crumb: Vector3 in _breadcrumbs:
		if absf(crumb.y - ppos.y) <= 0.95 and _is_capsule_clear(cb, crumb):
			return crumb

	var p_fwd: Vector3 = Vector3(sin(deg_to_rad(_last_facing_yaw_deg)), 0.0, cos(deg_to_rad(_last_facing_yaw_deg))).normalized()
	for r: float in [1.10, 1.45, 0.85]:
		for ang: float in [135.0, -135.0, 165.0, -165.0, 90.0, -90.0, 0.0]:
			var dir: Vector3 = p_fwd.rotated(Vector3.UP, deg_to_rad(ang))
			var wx: float = ppos.x + dir.x * r
			var wz: float = ppos.z + dir.z * r
			var g: Dictionary = _probe_ground(wx, wz, ppos.y)
			if bool(g.get("hit", false)) and absf(float(g["y"]) - ppos.y) <= 0.85:
				var cand: Vector3 = Vector3(wx, float(g["y"]), wz)
				if _is_capsule_clear(cb, cand):
					return cand
	return ppos


func _step_companions(dt: float) -> void:
	if _breadcrumbs.is_empty() or player_body == null:
		return
	var ppos: Vector3 = player_body.global_position
	var player_xz: Vector2 = Vector2(ppos.x, ppos.z)
	var player_moving: bool = Vector2(player_body.velocity.x, player_body.velocity.z).length() > 0.35

	for ci: int in range(companions.size()):
		var comp: Dictionary = companions[ci]
		var cb: CharacterBody3D = comp.get("body", null) as CharacterBody3D
		var cactor: R25HD2DSpriteActor = comp.get("actor", null) as R25HD2DSpriteActor
		if cb == null or not cb.visible:
			continue

		var cpos: Vector3 = cb.global_position
		var c_xz: Vector2 = Vector2(cpos.x, cpos.z)
		var dy_abs: float = absf(ppos.y - cpos.y)
		var d_xz: float = c_xz.distance_to(player_xz)
		var arc_dist: float = float(COMP_ARC_DISTS[ci % COMP_ARC_DISTS.size()])

		var vert_lag_t: float = (float(comp.get("vert_lag_t", 0.0)) + dt) if dy_abs > 1.30 else 0.0
		comp["vert_lag_t"] = vert_lag_t

		var need_catchup: bool = (
			dy_abs > 4.2
			or d_xz > 13.0
			or (dy_abs > 1.30 and player_body.is_on_floor() and (vert_lag_t >= 0.55 or int(comp.get("still_ticks", 0)) >= 14))
			or not _is_capsule_clear(cb, cpos)
		)
		if need_catchup:
			var catch_pos: Vector3 = _find_companion_catchup_spot(cb, ppos, arc_dist)
			cb.velocity = Vector3.ZERO
			cb.global_position = catch_pos
			cb.reset_physics_interpolation()
			comp["vert_lag_t"] = 0.0
			comp["settled"] = not player_moving
			comp["settle_anchor"] = ppos
			comp["last_pos"] = catch_pos
			comp["still_ticks"] = 0
			if cactor != null:
				cactor.set_motion_state("idle", Vector3.ZERO)
			continue

		var settled: bool = bool(comp.get("settled", false))
		var settle_anchor: Vector3 = comp.get("settle_anchor", ppos) as Vector3
		if settled:
			var aren_moved: float = Vector2(ppos.x - settle_anchor.x, ppos.z - settle_anchor.z).length() + absf(ppos.y - settle_anchor.y)
			if aren_moved < 0.45 and dy_abs < 0.55:
				cb.velocity.x = 0.0
				cb.velocity.z = 0.0
				if cb.is_on_floor():
					cb.velocity.y = 0.0
				else:
					cb.velocity.y -= _r32_gravity * dt
					cb.move_and_slide()
				if cactor != null:
					cactor.set_motion_state("idle", Vector3.ZERO)
				continue
			else:
				comp["settled"] = false
				comp["still_ticks"] = 0

		var sample: Dictionary = _sample_trail_at_arc_dist(arc_dist)
		var slot_pos: Vector3 = sample.get("pos", ppos) as Vector3
		var slot_tang: Vector3 = sample.get("tangent", Vector3(0.0, 0.0, -1.0)) as Vector3
		var on_stairs: bool = absf(ppos.y - cpos.y) > 0.28 or absf(slot_pos.y - ppos.y) > 0.28
		var target: Vector3 = slot_pos
		if not on_stairs:
			var path_right: Vector3 = Vector3(-slot_tang.z, 0.0, slot_tang.x)
			var side: float = -0.22 if (ci % 2 == 0) else 0.22
			var nudged: Vector3 = slot_pos + path_right * side
			if _is_capsule_clear(cb, nudged):
				target = nudged

		var diff_xz: Vector2 = Vector2(target.x - cpos.x, target.z - cpos.z)
		var dist: float = diff_xz.length()
		var arrive_r: float = 0.20 if not player_moving else 0.14

		var prev_p: Vector3 = comp.get("last_pos", cpos) as Vector3
		var step_moved: float = Vector2(cpos.x - prev_p.x, cpos.z - prev_p.z).length()
		comp["last_pos"] = cpos

		if dist <= arrive_r:
			cb.velocity.x = lerpf(cb.velocity.x, 0.0, minf(1.0, dt * 18.0))
			cb.velocity.z = lerpf(cb.velocity.z, 0.0, minf(1.0, dt * 18.0))
			if not player_moving and absf(target.y - cpos.y) <= 0.45:
				cb.velocity.x = 0.0
				cb.velocity.z = 0.0
				comp["settled"] = true
				comp["settle_anchor"] = ppos
				comp["still_ticks"] = 0
				if cactor != null:
					cactor.set_motion_state("idle", Vector3.ZERO)
				continue
		else:
			var dir: Vector3 = Vector3(diff_xz.x, 0.0, diff_xz.y).normalized()
			var max_spd: float = (_r32_sprint_speed * 1.12) if (dist > 3.2 or on_stairs) else (_r32_sprint_speed * 1.02)
			var spd: float = clampf(dist * 4.8, 1.2, max_spd)
			if not player_moving and dist < 0.8:
				spd = minf(spd, dist * 4.2)
			var want_vx: float = dir.x * spd
			var want_vz: float = dir.z * spd
			var k: float = minf(1.0, dt * 16.0)
			cb.velocity.x = lerpf(cb.velocity.x, want_vx, k)
			cb.velocity.z = lerpf(cb.velocity.z, want_vz, k)

			if step_moved < 0.008 and dist > arrive_r:
				comp["still_ticks"] = int(comp.get("still_ticks", 0)) + 1
				if not player_moving and int(comp["still_ticks"]) >= 18 and d_xz <= 3.6 and dy_abs <= 0.8:
					cb.velocity.x = 0.0
					cb.velocity.z = 0.0
					comp["settled"] = true
					comp["settle_anchor"] = ppos
					comp["still_ticks"] = 0
					if cactor != null:
						cactor.set_motion_state("idle", Vector3.ZERO)
					continue
				elif int(comp["still_ticks"]) >= 50 and (dist > 4.5 or dy_abs > 1.0):
					var unstuck_pos: Vector3 = _find_companion_catchup_spot(cb, ppos, arc_dist)
					cb.velocity = Vector3.ZERO
					cb.global_position = unstuck_pos
					cb.reset_physics_interpolation()
					comp["still_ticks"] = 0
					continue
			else:
				comp["still_ticks"] = 0

		# Smart hop onto crates/ledges when target rises 0.30..1.32m above companion
		if cb.is_on_floor():
			var ledge_dy: float = target.y - cpos.y
			if ledge_dy > 0.30 and ledge_dy <= 1.32 and dist < 2.4:
				cb.velocity.y = _r32_jump_speed * 0.95
			else:
				cb.velocity.y = 0.0
		else:
			cb.velocity.y -= _r32_gravity * dt

		var c_before: Vector3 = cb.global_position
		_move_body_with_step_up(cb, dt)

		var actual_vel: Vector3 = Vector3(
			(cb.global_position.x - c_before.x) / maxf(dt, 0.001),
			cb.velocity.y,
			(cb.global_position.z - c_before.z) / maxf(dt, 0.001)
		)
		var hspd: float = Vector2(actual_vel.x, actual_vel.z).length()
		if cactor != null:
			if hspd > 0.55:
				var target_yaw: float = rad_to_deg(atan2(actual_vel.x, actual_vel.z))
				var smooth_yaw: float = _lerp_angle_deg(float(comp.get("facing_yaw", target_yaw)), target_yaw, minf(1.0, dt * 12.0))
				comp["facing_yaw"] = smooth_yaw
				cactor.set_facing_yaw_deg(smooth_yaw)
			if not cb.is_on_floor():
				cactor.set_motion_state("jump", actual_vel)
			elif hspd > _r32_walk_speed + 0.9:
				cactor.set_motion_state("sprint", actual_vel)
			elif hspd > 0.40:
				cactor.set_motion_state("walk", actual_vel)
			else:
				cactor.set_motion_state("idle", Vector3.ZERO)
