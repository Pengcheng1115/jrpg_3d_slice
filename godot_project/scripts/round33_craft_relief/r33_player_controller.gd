extends R32PlayerController
class_name R33PlayerController

## Round 33 Architectural Relief, 3C Dual Interior Camera & 4-Layer All-Layer Anti-Stuck Controller.
## - Loads res://data/round33/r33_city_contract.json (fallback to passed contract).
## - Enforces 4-Layer All-Layer Anti-Stuck:
##     * player_body.collision_mask = LAYER_WALKABLE | LAYER_SOLID | LAYER_NPC | LAYER_GUARDRAIL (NEVER LAYER_COMPANION)
##     * max_slides = 6, wall_min_slide_angle = 0.0, floor_block_on_wall = false, safe_margin = 0.015
##     * floor_stop_on_slope = (wish_dir.length_squared() < 0.001) every physics tick
##     * Soft NPC Yield: clears LAYER_NPC for 0.65s after 0.22s blocked intent, restores once clear
##     * Anti-Clump Companion Catch-up & Spacing: 4-ring x 12-angle search (>=0.72m Aren, >=0.60m peers)
##       + gentle outward steering when < 0.58m horizontally on same floor
##     * All-Layer Watchdog (LAYER_SOLID | LAYER_GUARDRAIL | LAYER_WALKABLE | LAYER_NPC):
##       Stage 1 (>0.28s): 12-dir waist+ankle rays + shape rest info tangent glide
##       Stage 2 (>0.85s & net_disp < 0.08m): smooth same-floor recovery from _safe_pos_history (0.6..3.2m)
##     * Manual Emergency Unstuck (KEY_U / KEY_BACKSPACE): trigger_manual_unstuck() -> bool
## - 3C Dual Interior Camera System:
##     * Mode 3A (overhead interior): dist 17.6m (8.5..28.0), pitch -40 (-64..-20), FOV 38,
##       gentle shortest-delta yaw alignment to building front cutaway (cancelled on RMB drag or Q/R),
##       45% room_center_world bias (clamped <= 4.2m), HUD warm radial edge vignette
##     * Mode 3B ([I] Auto-3D Interior): auto transitions overhead <-> free_3d on door enter/exit
##       (dist 6.2m, pitch -12, FOV 48), respecting manual [V] override indoors.
## - Strict G2 Compliance: ZERO overhead spring-arm pullback, PHYSICS_INTERPOLATION_MODE_OFF on pivot & cam.

const R33_CONTRACT_PATH: String = "res://data/round33/r33_city_contract.json"
const R33_PLAYER_COLLISION_MASK: int = LAYER_WALKABLE | LAYER_SOLID | LAYER_NPC | LAYER_GUARDRAIL
const R33_WATCHDOG_MASK: int = LAYER_SOLID | LAYER_GUARDRAIL | LAYER_WALKABLE | LAYER_NPC

const R33_MAX_SLIDES: int = 6
const R33_SAFE_MARGIN: float = 0.015
const R33_NPC_YIELD_TRIGGER_SEC: float = 0.22
const R33_NPC_YIELD_DURATION_SEC: float = 0.65
const R33_WATCHDOG_SLIDE_SEC: float = 0.28
const R33_WATCHDOG_RECOVER_SEC: float = 0.85
const R33_COMP_MIN_SEP_M: float = 0.72
const R33_COMP_OTHER_SEP_M: float = 0.65
const R33_COMP_SPREAD_TRIGGER_M: float = 0.64
const R33_COMP_SPREAD_TARGET_M: float = 0.95
const R33_COMP_REPEL_AREN_M: float = 0.78
const R33_COMP_REPEL_PEER_M: float = 0.68
const R33_SAFE_HIST_STEP_M: float = 0.45
const R33_SAFE_HIST_MAX: int = 36
const R33_ROOM_CENTER_BIAS: float = 0.45
const R33_ROOM_CENTER_MAX_M: float = 4.2

var _r33_max_slides: int = R33_MAX_SLIDES
var _r33_watchdog_slide_sec: float = R33_WATCHDOG_SLIDE_SEC
var _r33_watchdog_recover_sec: float = R33_WATCHDOG_RECOVER_SEC
var _r33_npc_yield_sec: float = R33_NPC_YIELD_TRIGGER_SEC
var _r33_comp_min_sep: float = R33_COMP_MIN_SEP_M
var _r33_room_center_bias: float = R33_ROOM_CENTER_BIAS
var _r33_auto_align_yaw: bool = true

var _auto_3d_interior: bool = false
var _auto_3d_engaged: bool = false
var _auto_3d_prev_mode: String = "overhead"
var _auto_3d_transitioning: bool = false

var _indoor_align_active: bool = false
var _room_center_world: Vector3 = Vector3.ZERO
var _has_room_center: bool = false
var _room_center_offset: Vector3 = Vector3.ZERO

var _r33_initializing: bool = false
var _r33_building_state_guard: bool = false

var _safe_pos_history: Array[Vector3] = []
var _disp_ring: Array[Dictionary] = []
var _sim_time_sec: float = 0.0
var _watchdog_slide_cooldown: float = 0.0

var _npc_yield_timer: float = 0.0
var _npc_yield_active_timer: float = 0.0
var _npc_yield_suppressed: bool = false

var _diag_watchdog_slides: int = 0
var _diag_auto_recoveries: int = 0
var _diag_manual_unstucks: int = 0
var _diag_npc_yields: int = 0

var _npc_probe_cap: CapsuleShape3D = CapsuleShape3D.new()
var _npc_probe_sq: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _safe_cap: CapsuleShape3D = CapsuleShape3D.new()
var _safe_sq: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()


func _init() -> void:
	_mode_cfg.clear()
	_ensure_default_mode_cfg()


func _ensure_default_mode_cfg() -> void:
	if not _mode_cfg.is_empty():
		return
	_mode_cfg = {
		"overhead": {
			"label_zh": "HD-2D 广域俯视角",
			"interior_label_zh": "HD-2D 舞台剖切",
			"zoom_factor": 0.88,
			"exterior": {
				"fov": 34.0, "dist": 24.0, "pitch": -45.0,
				"pitch_min": -72.0, "pitch_max": -16.0,
				"zoom_min": 10.0, "zoom_max": 58.0,
			},
			"interior": {
				"fov": 38.0, "dist": 17.6, "pitch": -40.0,
				"pitch_min": -64.0, "pitch_max": -20.0,
				"zoom_min": 8.5, "zoom_max": 28.0,
			},
		},
		"free_3d": {
			"label_zh": "自由 3D 实墙",
			"interior_label_zh": "自由 3D 实墙室内",
			"zoom_factor": 0.88,
			"exterior": {
				"fov": 48.0, "dist": 9.0, "pitch": -14.0,
				"pitch_min": -65.0, "pitch_max": 38.0,
				"zoom_min": 4.0, "zoom_max": 32.0,
			},
			"interior": {
				"fov": 48.0, "dist": 6.2, "pitch": -12.0,
				"pitch_min": -58.0, "pitch_max": 32.0,
				"zoom_min": 3.5, "zoom_max": 14.0,
			},
		},
	}
	_reset_mode_user_states()


func _load_r33_contract_from_disk() -> Dictionary:
	var abs_p: String = ProjectSettings.globalize_path(R33_CONTRACT_PATH)
	var raw: String = ""
	if FileAccess.file_exists(abs_p):
		raw = FileAccess.get_file_as_string(abs_p)
	elif FileAccess.file_exists(R33_CONTRACT_PATH):
		raw = FileAccess.get_file_as_string(R33_CONTRACT_PATH)
	if raw.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


func _parse_contract(contract: Dictionary) -> void:
	var disk_contract: Dictionary = _load_r33_contract_from_disk()
	var use_contract: Dictionary = disk_contract if not disk_contract.is_empty() else contract
	if not disk_contract.is_empty() and not contract.is_empty():
		if str(contract.get("schema_version", "")) == "r33_craft_relief_v1":
			use_contract = contract
		elif contract.has("default_spawn"):
			use_contract = disk_contract.duplicate(true)
			use_contract["default_spawn"] = contract["default_spawn"]

	super._parse_contract(use_contract)

	_r33_max_slides = R33_MAX_SLIDES
	_r33_watchdog_slide_sec = R33_WATCHDOG_SLIDE_SEC
	_r33_watchdog_recover_sec = R33_WATCHDOG_RECOVER_SEC
	_r33_npc_yield_sec = R33_NPC_YIELD_TRIGGER_SEC
	_r33_comp_min_sep = R33_COMP_MIN_SEP_M
	_r33_room_center_bias = R33_ROOM_CENTER_BIAS
	_r33_auto_align_yaw = true
	_auto_3d_interior = false

	var mv_v: Variant = use_contract.get("movement", {})
	if mv_v is Dictionary and not (mv_v as Dictionary).is_empty():
		var mv: Dictionary = mv_v as Dictionary
		_r32_safe_margin = float(mv.get("safe_margin", R33_SAFE_MARGIN))
		_r33_max_slides = maxi(4, int(mv.get("max_slides", R33_MAX_SLIDES)))
		_r33_watchdog_slide_sec = clampf(float(mv.get("watchdog_slide_sec", R33_WATCHDOG_SLIDE_SEC)), 0.12, 0.60)
		_r33_watchdog_recover_sec = clampf(float(mv.get("watchdog_recover_sec", R33_WATCHDOG_RECOVER_SEC)), 0.45, 1.80)
		_r33_npc_yield_sec = clampf(float(mv.get("npc_yield_sec", R33_NPC_YIELD_TRIGGER_SEC)), 0.12, R33_NPC_YIELD_TRIGGER_SEC)
		_r33_comp_min_sep = clampf(float(mv.get("companion_min_sep_m", R33_COMP_MIN_SEP_M)), 0.50, 1.50)

	var cm_v: Variant = use_contract.get("camera_modes", {})
	if cm_v is Dictionary and not (cm_v as Dictionary).is_empty():
		var cm: Dictionary = cm_v as Dictionary
		_auto_3d_interior = bool(cm.get("auto_3d_interior_default", false))
		for mode_k: String in ["overhead", "free_3d"]:
			var src_v: Variant = cm.get(mode_k, null)
			if src_v is Dictionary:
				var src_d: Dictionary = src_v as Dictionary
				var dst_m: Dictionary = (_mode_cfg.get(mode_k, {}) as Dictionary).duplicate(true)
				if src_d.has("interior_label_zh"):
					dst_m["interior_label_zh"] = str(src_d["interior_label_zh"])
				if mode_k == "overhead":
					_r33_room_center_bias = clampf(float(src_d.get("interior_room_center_bias", R33_ROOM_CENTER_BIAS)), 0.0, 0.75)
					_r33_auto_align_yaw = bool(src_d.get("interior_auto_align_yaw", true))
				_mode_cfg[mode_k] = dst_m

	_camera_mode = _default_camera_mode
	_reset_mode_user_states()


func _configure_body(body: CharacterBody3D) -> void:
	super._configure_body(body)
	body.safe_margin = _r32_safe_margin
	body.max_slides = _r33_max_slides
	body.wall_min_slide_angle = 0.0
	body.floor_block_on_wall = false


func _enforce_player_safety_props() -> void:
	if player_body == null:
		return
	var want_mask: int = (R33_PLAYER_COLLISION_MASK & (~LAYER_NPC)) if _npc_yield_suppressed else R33_PLAYER_COLLISION_MASK
	if player_body.collision_mask != want_mask:
		player_body.collision_mask = want_mask
	player_body.max_slides = _r33_max_slides
	player_body.wall_min_slide_angle = 0.0
	player_body.floor_block_on_wall = false
	player_body.safe_margin = _r32_safe_margin


func _spawn_party() -> void:
	_r33_initializing = true
	super._spawn_party()
	_r33_initializing = false

	_auto_3d_engaged = false
	_auto_3d_prev_mode = "overhead"
	_auto_3d_transitioning = false
	_indoor_align_active = false
	_room_center_world = Vector3.ZERO
	_has_room_center = false
	_room_center_offset = Vector3.ZERO
	_safe_pos_history.clear()
	_disp_ring.clear()
	_sim_time_sec = 0.0
	_watchdog_slide_cooldown = 0.0
	_npc_yield_timer = 0.0
	_npc_yield_active_timer = 0.0
	_npc_yield_suppressed = false
	_diag_watchdog_slides = 0
	_diag_auto_recoveries = 0
	_diag_manual_unstucks = 0
	_diag_npc_yields = 0

	_enforce_player_safety_props()
	for comp: Dictionary in companions:
		var cb: CharacterBody3D = comp.get("body", null) as CharacterBody3D
		if cb != null:
			cb.max_slides = _r33_max_slides
			cb.wall_min_slide_angle = 0.0
			cb.floor_block_on_wall = false
			cb.safe_margin = _r32_safe_margin

	if _camera_pivot != null:
		_camera_pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if player_cam != null:
		player_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

	_camera_mode = _default_camera_mode
	_reset_mode_user_states()
	_load_slot_user_state_into_targets()
	_sprite_comp_blend = 0.0 if _camera_mode == "overhead" else 1.0

	var spawn_pos: Vector3 = _default_spawn.get("pos", Vector3(2.8, 18.0, 44.5)) as Vector3
	var spawn_yaw: float = float(_default_spawn.get("yaw", 180.0))
	var spawn_cam_yaw: float = float(_default_spawn.get("cam_yaw", 0.0))
	teleport_clean_with_party(spawn_pos, spawn_yaw, spawn_cam_yaw, true)
	_sync_camera_dof_and_tilt_shift()
	_sync_hud_camera_badge()
	_sync_hud_auto_3d_badge()


func bind_ui_hud(hud: Node) -> void:
	super.bind_ui_hud(hud)
	_sync_hud_auto_3d_badge()
	_sync_hud_vignette()


func _sync_hud_auto_3d_badge() -> void:
	if _ui_hud != null and is_instance_valid(_ui_hud) and _ui_hud.has_method("set_auto_3d_interior_badge"):
		_ui_hud.call("set_auto_3d_interior_badge", _auto_3d_interior)


func _sync_hud_vignette() -> void:
	var vig_t: float = _interior_blend if (_camera_mode == "overhead") else 0.0
	if _ui_hud != null and is_instance_valid(_ui_hud) and _ui_hud.has_method("set_indoor_focus_vignette"):
		_ui_hud.call("set_indoor_focus_vignette", vig_t)


func get_camera_mode_label(mode_name: String = "") -> String:
	var m: String = _normalize_mode_name(_camera_mode if mode_name.is_empty() else mode_name)
	var mdict: Dictionary = _mode_cfg.get(m, {}) as Dictionary
	if _is_interior_space():
		if m == "overhead":
			return str(mdict.get("interior_label_zh", "HD-2D 舞台剖切"))
		return str(mdict.get("interior_label_zh", "自由 3D 实墙室内"))
	return str(mdict.get("label_zh", "HD-2D 广域俯视角" if m == "overhead" else "自由 3D 实墙"))


func set_auto_3d_interior(enabled: bool) -> void:
	_auto_3d_interior = enabled
	_sync_hud_auto_3d_badge()


func is_auto_3d_interior() -> bool:
	return _auto_3d_interior


func toggle_auto_3d_interior() -> void:
	set_auto_3d_interior(not _auto_3d_interior)
	if _ui_hud != null and is_instance_valid(_ui_hud) and _ui_hud.has_method("show_toast"):
		var state_txt: String = "已开启" if _auto_3d_interior else "已关闭"
		_ui_hud.call("show_toast", "进门自动3D室内：%s" % state_txt, 2.0)


func set_camera_mode(mode_name: String, instant: bool = false) -> void:
	var target_mode: String = _normalize_mode_name(mode_name)
	var prev_mode: String = _camera_mode
	if not _auto_3d_transitioning:
		if _in_interior and prev_mode != target_mode:
			_auto_3d_engaged = false
		if target_mode != "overhead":
			_indoor_align_active = false

	# Preserve current slot during auto-3D transition so old-space targets don't overwrite the new space's slot.
	var backup_key: String = _get_slot_key(prev_mode)
	var has_backup: bool = _auto_3d_transitioning and _mode_user_state.has(backup_key)
	var backup_val: Dictionary = (_mode_user_state.get(backup_key, {}) as Dictionary).duplicate(true) if has_backup else {}

	super.set_camera_mode(mode_name, instant)

	if has_backup:
		_mode_user_state[backup_key] = backup_val

	if _camera_mode == "overhead":
		_cam_target_dist = _cam_dist
		_indoor_align_active = _indoor_align_active and _is_interior_space()
	else:
		_room_center_offset = Vector3.ZERO
	_sync_hud_vignette()


func set_seamless_building_state(
	bid: String,
	floor_idx: int,
	floor_label: String,
	is_inside: bool,
	bld_yaw_deg: float = NAN,
	room_center_world: Vector3 = Vector3.ZERO
) -> void:
	if _r33_building_state_guard:
		return
	_r33_building_state_guard = true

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
		if room_center_world != Vector3.ZERO:
			_room_center_world = room_center_world
			_has_room_center = true
		else:
			_has_room_center = false
	else:
		_interior_building_id = ""
		_interior_floor_idx = -1
		_interior_room_title = floor_label
		_room_center_world = Vector3.ZERO
		_has_room_center = false
		if _indoor_align_active:
			_indoor_align_active = false
			_cam_yaw_target = _cam_yaw_deg

	if not was_inside and is_inside:
		if _auto_3d_interior and _camera_mode == "overhead":
			_auto_3d_prev_mode = "overhead"
			_auto_3d_engaged = true
			_auto_3d_transitioning = true
			set_camera_mode("free_3d", false)
			_auto_3d_transitioning = false
		else:
			_load_slot_user_state_into_targets()
			if _camera_mode == "overhead":
				_cam_target_dist = _cam_dist
				if _r33_auto_align_yaw and not is_nan(bld_yaw_deg):
					var delta: float = wrapf(bld_yaw_deg - _cam_yaw_deg, -180.0, 180.0)
					_cam_yaw_target = _cam_yaw_deg + delta
					_indoor_align_active = true
			else:
				_probe_camera_spring_arm()
			_sync_camera_dof_and_tilt_shift()
			_sync_hud_camera_badge()
			camera_mode_changed.emit(_camera_mode, get_camera_mode_label(_camera_mode))
	elif was_inside and not is_inside:
		_indoor_align_active = false
		if _auto_3d_engaged:
			var restore_mode: String = _auto_3d_prev_mode if not _auto_3d_prev_mode.is_empty() else "overhead"
			_auto_3d_engaged = false
			_auto_3d_transitioning = true
			set_camera_mode(restore_mode, false)
			_auto_3d_transitioning = false
		else:
			_load_slot_user_state_into_targets()
			if _camera_mode == "overhead":
				_cam_target_dist = _cam_dist
			else:
				_probe_camera_spring_arm()
			_sync_camera_dof_and_tilt_shift()
			_sync_hud_camera_badge()
			camera_mode_changed.emit(_camera_mode, get_camera_mode_label(_camera_mode))

	_r33_building_state_guard = false


func set_active_interior_state(state: Dictionary) -> void:
	if state.is_empty():
		set_seamless_building_state("", -1, "", false)
		return
	var in_int: bool = bool(state.get("in_seamless_interior", state.get("in_tavern", state.get("in_guild", false))))
	var bid: String = str(state.get("building_id", ""))
	var fidx: int = int(state.get("floor_idx", 0 if in_int else -1))
	var rtitle: String = str(state.get("room_title", ""))
	var byaw: float = float(state.get("bld_yaw_deg", state.get("yaw_deg", NAN)))
	var rc_v: Variant = state.get("room_center_world", Vector3.ZERO)
	var rc: Vector3 = rc_v as Vector3 if (rc_v is Vector3) else Vector3.ZERO
	set_seamless_building_state(bid, fidx, rtitle, in_int, byaw, rc)


func get_camera_pose() -> Dictionary:
	var d: Dictionary = super.get_camera_pose()
	d["cam_mode_label_zh"] = get_camera_mode_label(_camera_mode)
	d["auto_3d_interior"] = _auto_3d_interior
	d["auto_3d_engaged"] = _auto_3d_engaged
	d["indoor_align_active"] = _indoor_align_active
	d["room_center_offset"] = _room_center_offset
	return d


func snap_player_and_camera(
	world_pos: Vector3,
	player_yaw_deg: float,
	cam_yaw_deg: float,
	cam_pitch_deg: float = NAN,
	cam_dist: float = NAN
) -> void:
	if _r33_initializing or _r32_initializing:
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
	_indoor_align_active = false
	_npc_yield_timer = 0.0
	_npc_yield_active_timer = 0.0
	_npc_yield_suppressed = false
	_watchdog_slide_cooldown = 0.0
	_disp_ring.clear()
	_safe_pos_history.clear()

	super._snap_party_and_camera_internal(world_pos, player_yaw_deg, cam_yaw_deg, pitch_override, dist_override, instant_cam)

	_enforce_player_safety_props()
	_record_safe_pos_if_valid(true)
	if instant_cam:
		_sync_hud_vignette()


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return

	if event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		var kc: Key = ke.physical_keycode if ke.physical_keycode != KEY_NONE else ke.keycode
		var vp: Viewport = get_viewport()

		if not _input_locked:
			match kc:
				KEY_I:
					toggle_auto_3d_interior()
					if vp != null:
						vp.set_input_as_handled()
					return
				KEY_U, KEY_BACKSPACE:
					trigger_manual_unstuck()
					if vp != null:
						vp.set_input_as_handled()
					return
				KEY_Q:
					if _indoor_align_active:
						_indoor_align_active = false
						_cam_yaw_target = _cam_yaw_deg - 45.0
					else:
						_cam_yaw_target -= 45.0
					if vp != null:
						vp.set_input_as_handled()
					return
				KEY_R:
					if _indoor_align_active:
						_indoor_align_active = false
						_cam_yaw_target = _cam_yaw_deg + 45.0
					else:
						_cam_yaw_target += 45.0
					if vp != null:
						vp.set_input_as_handled()
					return
		super._unhandled_input(event)
		return

	if _input_locked:
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed and _indoor_align_active:
			_indoor_align_active = false
			_cam_yaw_target = _cam_yaw_deg
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var shift_held: bool = mm.shift_pressed or Input.is_physical_key_pressed(KEY_SHIFT)
		var doing_pan: bool = _mmb_dragging or (_rmb_dragging and shift_held)
		if not doing_pan and (_mouse_captured or _rmb_dragging) and _indoor_align_active:
			_indoor_align_active = false
			_cam_yaw_target = _cam_yaw_deg

	super._unhandled_input(event)


func _process(dt: float) -> void:
	if _active and player_body != null and not _input_locked and _scripted_enabled:
		if bool(_scripted_keys.get("Q", false)) or bool(_scripted_keys.get("R", false)):
			if _indoor_align_active:
				_indoor_align_active = false
	super._process(dt)
	if _active and _indoor_align_active:
		if absf(_cam_yaw_target - _cam_yaw_deg) < 0.08 and absf(_cam_yaw_vel) < 0.5:
			_indoor_align_active = false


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

	if not _pan_recentering and _cam_pan_offset.length_squared() > 0.04 and not in_int_now:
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

	# 3A Room-Center Framing Bias (strictly 0.0 outdoors or in free_3d; smoothly zeroed on exit -> 0 jerk)
	var desired_rc_off: Vector3 = Vector3.ZERO
	if in_int_now and _camera_mode == "overhead" and _has_room_center and _r33_room_center_bias > 0.0:
		var rc_delta: Vector3 = Vector3(_room_center_world.x - body_origin.x, 0.0, _room_center_world.z - body_origin.z) * _r33_room_center_bias
		var rc_len: float = Vector2(rc_delta.x, rc_delta.z).length()
		if rc_len > R33_ROOM_CENTER_MAX_M:
			rc_delta *= (R33_ROOM_CENTER_MAX_M / rc_len)
		desired_rc_off = rc_delta * _interior_blend
	if force_raw:
		_room_center_offset = desired_rc_off
	else:
		_room_center_offset = _room_center_offset.lerp(desired_rc_off, 1.0 - exp(-9.0 * c_dt))
		if desired_rc_off == Vector3.ZERO and _room_center_offset.length_squared() < 0.000004:
			_room_center_offset = Vector3.ZERO

	var target_pt: Vector3 = Vector3(
		body_origin.x + _cam_pan_offset.x + _room_center_offset.x,
		_cam_smooth_y + _pan_y_offset,
		body_origin.z + _cam_pan_offset.z + _room_center_offset.z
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

	_sync_hud_vignette()


func _physics_process(dt: float) -> void:
	if not _active or player_body == null:
		return
	_sim_time_sec += dt
	_enforce_player_safety_props()
	_tick_npc_yield_recovery(dt)
	if _input_locked:
		player_body.floor_stop_on_slope = true
	super._physics_process(dt)


func _tick_npc_yield_recovery(dt: float) -> void:
	if not _npc_yield_suppressed or player_body == null:
		return
	_npc_yield_active_timer -= dt
	if _npc_yield_active_timer <= 0.0:
		if _is_npc_capsule_clear(player_body.global_position):
			_npc_yield_suppressed = false
			_npc_yield_active_timer = 0.0
			player_body.collision_mask = R33_PLAYER_COLLISION_MASK


func _is_npc_capsule_clear(foot_pos: Vector3) -> bool:
	if player_body == null or not player_body.is_inside_tree():
		return true
	var world: World3D = player_body.get_world_3d()
	if world == null or world.direct_space_state == null:
		return true
	_npc_probe_cap.radius = 0.31
	_npc_probe_cap.height = CHAR_HEIGHT_M - 0.04
	_npc_probe_sq.shape = _npc_probe_cap
	_npc_probe_sq.transform = Transform3D(Basis.IDENTITY, foot_pos + Vector3(0.0, CHAR_HEIGHT_M * 0.5 + 0.02, 0.0))
	_npc_probe_sq.collision_mask = LAYER_NPC
	_npc_probe_sq.collide_with_areas = false
	_npc_probe_sq.collide_with_bodies = true
	_npc_probe_sq.exclude = [player_body.get_rid()]
	return world.direct_space_state.intersect_shape(_npc_probe_sq, 1).is_empty()


func _is_capsule_clear_solid(body: CharacterBody3D, foot_pos: Vector3) -> bool:
	if body == null or not body.is_inside_tree():
		return true
	var world: World3D = body.get_world_3d()
	if world == null or world.direct_space_state == null:
		return true
	_safe_cap.radius = 0.295
	_safe_cap.height = CHAR_HEIGHT_M - 0.04
	_safe_sq.shape = _safe_cap
	_safe_sq.transform = Transform3D(Basis.IDENTITY, foot_pos + Vector3(0.0, CHAR_HEIGHT_M * 0.5 + 0.02, 0.0))
	_safe_sq.collision_mask = LAYER_SOLID | LAYER_GUARDRAIL
	_safe_sq.collide_with_areas = false
	_safe_sq.collide_with_bodies = true
	_safe_sq.exclude = [body.get_rid()]
	return world.direct_space_state.intersect_shape(_safe_sq, 1).is_empty()


func _has_solid_floor_underfoot(foot_pos: Vector3) -> bool:
	if player_body == null or not player_body.is_inside_tree():
		return true
	var world: World3D = player_body.get_world_3d()
	if world == null or world.direct_space_state == null:
		return false
	var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		foot_pos + Vector3(0.0, 0.28, 0.0),
		foot_pos - Vector3(0.0, 0.30, 0.0),
		LAYER_WALKABLE | LAYER_SOLID,
		[player_body.get_rid()]
	)
	rq.collide_with_areas = false
	rq.collide_with_bodies = true
	rq.hit_from_inside = false
	var hit: Dictionary = world.direct_space_state.intersect_ray(rq)
	if hit.is_empty():
		return false
	var n: Vector3 = hit.get("normal", Vector3.UP) as Vector3
	return n.y >= 0.65


func _is_los_clear_solid(from_foot: Vector3, to_foot: Vector3) -> bool:
	if player_body == null or not player_body.is_inside_tree():
		return true
	var world: World3D = player_body.get_world_3d()
	if world == null or world.direct_space_state == null:
		return true
	# Only check closed structural walls (LAYER_SOLID), NOT stair guardrails (LAYER_GUARDRAIL),
	# so Stage 2 & [U] can cleanly step back out of a stair-rail corner while NEVER crossing closed walls.
	var p_from: Vector3 = to_foot + Vector3(0.0, 0.88, 0.0)
	var p_to: Vector3 = from_foot + Vector3(0.0, 0.88, 0.0)
	var seg_len: float = p_from.distance_to(p_to)
	if seg_len < 0.05:
		return true
	var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		p_from, p_to, LAYER_SOLID, [player_body.get_rid()]
	)
	rq.collide_with_areas = false
	rq.collide_with_bodies = true
	rq.hit_from_inside = false
	var hit: Dictionary = world.direct_space_state.intersect_ray(rq)
	if hit.is_empty():
		return true
	var hp: Vector3 = hit.get("position", p_to) as Vector3
	return p_from.distance_to(hp) >= (seg_len - 0.35)


func _record_safe_pos_if_valid(force: bool = false) -> void:
	if player_body == null or not player_body.is_inside_tree():
		return
	var ppos: Vector3 = player_body.global_position
	if not force and not _safe_pos_history.is_empty():
		if ppos.distance_to(_safe_pos_history[0]) < R33_SAFE_HIST_STEP_M:
			return
	if not player_body.is_on_floor() and not _has_solid_floor_underfoot(ppos):
		return
	if not _is_capsule_clear_solid(player_body, ppos):
		return
	if not _has_solid_floor_underfoot(ppos):
		return
	_safe_pos_history.push_front(ppos)
	if _safe_pos_history.size() > R33_SAFE_HIST_MAX:
		_safe_pos_history.pop_back()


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

	var has_wish: bool = wish_dir.length_squared() > 0.001
	if has_wish:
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

	# Keep slope catch zero when moving onto/off ramps, stop firmly when idle
	player_body.floor_stop_on_slope = (wish_dir.length_squared() < 0.001)

	var before_pos: Vector3 = player_body.global_position
	_move_body_with_step_up(player_body, dt)

	if player_body.global_position.y < R32_EXT_FALL_LIMIT_Y:
		teleport_to_spot("1")
		return

	var pre_watchdog_hspd: float = Vector2(player_body.global_position.x - before_pos.x, player_body.global_position.z - before_pos.z).length() / maxf(dt, 0.001)

	# 1. Soft NPC Yield / Anti-Block
	_step_soft_npc_yield(dt, wish_dir, pre_watchdog_hspd)

	# 2. Displacement Ring Buffer + Safe Position Ring Buffer
	_disp_ring.append({"t": _sim_time_sec, "pos": player_body.global_position})
	while _disp_ring.size() > 2 and (_sim_time_sec - float(_disp_ring[1]["t"])) > (_r33_watchdog_recover_sec + 0.05):
		_disp_ring.pop_front()
	var net_disp_recover: float = 999.0
	var disp_span_ok: bool = false
	if not _disp_ring.is_empty():
		var oldest_t: float = float(_disp_ring[0]["t"])
		if (_sim_time_sec - oldest_t) >= (_r33_watchdog_recover_sec - 0.04):
			disp_span_ok = true
			net_disp_recover = player_body.global_position.distance_to(_disp_ring[0]["pos"] as Vector3)

	# 3. 4-Layer All-Layer Anti-Stuck Watchdog (Stage 1 slide + Stage 2 safe-history recovery)
	if _watchdog_slide_cooldown > 0.0:
		_watchdog_slide_cooldown = maxf(0.0, _watchdog_slide_cooldown - dt)

	if wish_dir.length() > 0.01:
		if pre_watchdog_hspd < 0.12:
			_stuck_move_timer += dt
		elif pre_watchdog_hspd < 0.45 and disp_span_ok and net_disp_recover < 0.08:
			_stuck_move_timer += dt
		elif pre_watchdog_hspd >= 0.45:
			_stuck_move_timer = 0.0
		else:
			_stuck_move_timer = maxf(0.0, _stuck_move_timer - dt * 2.0)

		if _stuck_move_timer > _r33_watchdog_recover_sec and disp_span_ok and net_disp_recover < 0.08:
			if _apply_r33_stage2_safe_recovery():
				_stuck_move_timer = 0.0
				_watchdog_slide_cooldown = 0.0
		elif _stuck_move_timer > _r33_watchdog_slide_sec and _watchdog_slide_cooldown <= 0.0:
			if _apply_r33_all_layer_watchdog_slide(wish_dir):
				_watchdog_slide_cooldown = 0.14
	else:
		_stuck_move_timer = 0.0

	_record_safe_pos_if_valid(false)

	var moved_step: float = player_body.global_position.distance_to(before_pos)
	var prev_crumb: Vector3 = _breadcrumbs[0] if not _breadcrumbs.is_empty() else player_body.global_position
	if _breadcrumbs.is_empty() or player_body.global_position.distance_to(prev_crumb) >= TRAIL_STEP_M:
		_breadcrumbs.push_front(player_body.global_position)
		if _breadcrumbs.size() > TRAIL_MAX_PTS:
			_breadcrumbs.pop_back()

	var actual_hspd: float = Vector2(player_body.global_position.x - before_pos.x, player_body.global_position.z - before_pos.z).length() / maxf(dt, 0.001)
	var want_moving: bool = has_wish and actual_hspd > 0.35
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


func _step_soft_npc_yield(dt: float, wish_dir: Vector3, actual_hspd: float) -> void:
	if player_body == null or _npc_yield_suppressed:
		return
	if wish_dir.length() <= 0.01 or actual_hspd >= 0.35:
		_npc_yield_timer = 0.0
		return

	var hit_npc: bool = false
	for ci: int in range(player_body.get_slide_collision_count()):
		var kcol: KinematicCollision3D = player_body.get_slide_collision(ci)
		if kcol != null:
			var col_obj: Object = kcol.get_collider()
			if col_obj is CollisionObject3D and (((col_obj as CollisionObject3D).collision_layer & LAYER_NPC) != 0):
				hit_npc = true
				break

	if not hit_npc and player_body.is_inside_tree():
		var world: World3D = player_body.get_world_3d()
		if world != null and world.direct_space_state != null:
			_npc_probe_cap.radius = 0.32
			_npc_probe_cap.height = CHAR_HEIGHT_M - 0.04
			_npc_probe_sq.shape = _npc_probe_cap
			_npc_probe_sq.transform = Transform3D(Basis.IDENTITY, player_body.global_position + wish_dir * 0.14 + Vector3(0.0, CHAR_HEIGHT_M * 0.5 + 0.02, 0.0))
			_npc_probe_sq.collision_mask = LAYER_NPC
			_npc_probe_sq.collide_with_areas = false
			_npc_probe_sq.collide_with_bodies = true
			_npc_probe_sq.exclude = [player_body.get_rid()]
			if not world.direct_space_state.intersect_shape(_npc_probe_sq, 1).is_empty():
				hit_npc = true

	if hit_npc:
		_npc_yield_timer += dt
		if _npc_yield_timer >= _r33_npc_yield_sec:
			player_body.collision_mask = R33_PLAYER_COLLISION_MASK & (~LAYER_NPC)
			_npc_yield_suppressed = true
			_npc_yield_active_timer = R33_NPC_YIELD_DURATION_SEC
			_npc_yield_timer = 0.0
			_diag_npc_yields += 1
	else:
		_npc_yield_timer = 0.0


func _apply_r33_all_layer_watchdog_slide(wish_dir: Vector3) -> bool:
	if player_body == null or not player_body.is_inside_tree():
		return false
	var world: World3D = player_body.get_world_3d()
	if world == null or world.direct_space_state == null:
		return false
	var space: PhysicsDirectSpaceState3D = world.direct_space_state
	var excl: Array[RID] = [player_body.get_rid()]
	var ppos: Vector3 = player_body.global_position

	# Radius > 0.30 + safe_margin (0.015) so get_rest_info() reliably detects flush/wedged rail & wall contacts
	_watchdog_cap.radius = 0.34
	_watchdog_cap.height = CHAR_HEIGHT_M - 0.02
	_watchdog_sq.shape = _watchdog_cap
	_watchdog_sq.transform = Transform3D(Basis.IDENTITY, ppos + Vector3(0.0, CHAR_HEIGHT_M * 0.5 + 0.01, 0.0))
	_watchdog_sq.collision_mask = R33_WATCHDOG_MASK
	_watchdog_sq.collide_with_areas = false
	_watchdog_sq.collide_with_bodies = true
	_watchdog_sq.exclude = excl

	var rest_n: Vector3 = Vector3.ZERO
	var rest: Dictionary = space.get_rest_info(_watchdog_sq)
	if not rest.is_empty():
		var rn: Vector3 = rest.get("normal", Vector3.ZERO) as Vector3
		rest_n = Vector3(rn.x, 0.0, rn.z)
		if rest_n.length_squared() > 0.0001:
			rest_n = rest_n.normalized()

	if rest_n.length_squared() < 0.0001:
		var slide_sum: Vector3 = Vector3.ZERO
		for ci: int in range(player_body.get_slide_collision_count()):
			var sc: KinematicCollision3D = player_body.get_slide_collision(ci)
			if sc != null:
				var sn: Vector3 = sc.get_normal()
				if sn.y < 0.65:
					slide_sum += Vector3(sn.x, 0.0, sn.z)
		if slide_sum.length_squared() > 0.0001:
			rest_n = slide_sum.normalized()

	var waist: Vector3 = ppos + Vector3(0.0, 0.88, 0.0)
	var ankle: Vector3 = ppos + Vector3(0.0, 0.34, 0.0)
	var shin: Vector3 = ppos + Vector3(0.0, 0.16, 0.0)
	var ray_len: float = 0.78
	var best_dir: Vector3 = Vector3.ZERO
	var best_score: float = -1e9
	var found_open: bool = false

	for ai: int in range(12):
		var ang: float = float(ai) * (TAU / 12.0)
		var dir: Vector3 = Vector3(cos(ang), 0.0, sin(ang))
		var min_frac: float = 1.0
		for orig_idx: int in range(3):
			var orig: Vector3 = waist if orig_idx == 0 else (ankle if orig_idx == 1 else shin)
			var mask_use: int = (LAYER_SOLID | LAYER_GUARDRAIL | LAYER_NPC) if orig_idx == 2 else R33_WATCHDOG_MASK
			var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(orig, orig + dir * ray_len, mask_use, excl)
			rq.collide_with_areas = false
			rq.collide_with_bodies = true
			rq.hit_from_inside = true
			var rh: Dictionary = space.intersect_ray(rq)
			if not rh.is_empty():
				var col_obj: Object = rh.get("collider", null)
				var is_walk_only: bool = (col_obj is CollisionObject3D) and (((col_obj as CollisionObject3D).collision_layer & (LAYER_SOLID | LAYER_GUARDRAIL | LAYER_NPC)) == 0)
				var hn: Vector3 = rh.get("normal", Vector3.ZERO) as Vector3
				if is_walk_only and hn.y >= 0.65:
					continue
				var hp: Vector3 = rh.get("position", orig + dir * ray_len) as Vector3
				var frac: float = clampf(orig.distance_to(hp) / ray_len, 0.0, 1.0)
				min_frac = minf(min_frac, frac)

		var floor_ok: bool = _has_solid_floor_underfoot(ppos + dir * 0.48)
		var score: float = dir.dot(wish_dir) * 0.65 + (dir.dot(rest_n) * 0.55 if rest_n.length_squared() > 0.001 else 0.0)
		if min_frac >= 0.94:
			score += 2.2
			found_open = true
		else:
			score += min_frac * 1.2 - 1.5
		if not floor_ok:
			score -= 1.2

		if score > best_score:
			best_score = score
			best_dir = dir

	var escape: Vector3 = best_dir if (found_open or rest_n.length_squared() < 0.001) else rest_n
	if escape.length_squared() < 0.0001:
		return false
	escape = escape.normalized()

	if rest_n.length_squared() > 0.001:
		player_body.move_and_collide(rest_n * 0.06)
	player_body.move_and_collide(escape * 0.10)

	player_body.velocity.x = escape.x * 3.6
	player_body.velocity.z = escape.z * 3.6
	player_body.move_and_slide()
	_diag_watchdog_slides += 1
	return true


func _find_best_recovery_spot(ppos: Vector3, min_dist: float, max_dist: float, prefer_recent: bool) -> Dictionary:
	var best_pt: Vector3 = Vector3.ZERO
	var best_d: float = 1e9
	var found: bool = false

	# 1. Check verified safe history first (with 0.42m fallback if nothing >= min_dist yet)
	for pass_idx: int in range(2):
		var use_min: float = min_dist if pass_idx == 0 else minf(min_dist, 0.42)
		for cand: Vector3 in _safe_pos_history:
			if absf(cand.y - ppos.y) >= 1.2:
				continue
			var d: float = cand.distance_to(ppos)
			if d < use_min or d > max_dist:
				continue
			if not _is_capsule_clear_solid(player_body, cand):
				continue
			if not _has_solid_floor_underfoot(cand):
				continue
			if not _is_los_clear_solid(ppos, cand):
				continue
			if prefer_recent:
				return {"found": true, "pos": cand}
			if d < best_d:
				best_d = d
				best_pt = cand
				found = true
		if found:
			return {"found": true, "pos": best_pt}

	# 2. 16-angle search ring on the same floor (0.8..2.6m)
	var rings: Array[float] = [0.8, 1.2, 1.6, 2.1, 2.6]
	for r: float in rings:
		if r < min_dist or r > max_dist:
			continue
		for ai: int in range(16):
			var ang: float = float(ai) * (TAU / 16.0)
			var wx: float = ppos.x + cos(ang) * r
			var wz: float = ppos.z + sin(ang) * r
			var g: Dictionary = _probe_ground(wx, wz, ppos.y)
			if not bool(g.get("hit", false)):
				continue
			var gy: float = float(g["y"])
			if absf(gy - ppos.y) >= 1.2:
				continue
			var cand: Vector3 = Vector3(wx, gy, wz)
			if not _is_capsule_clear_solid(player_body, cand):
				continue
			if not _has_solid_floor_underfoot(cand):
				continue
			if not _is_npc_capsule_clear(cand):
				continue
			if not _is_los_clear_solid(ppos, cand):
				continue
			var d: float = cand.distance_to(ppos)
			if d < best_d:
				best_d = d
				best_pt = cand
				found = true
		if found:
			return {"found": true, "pos": best_pt}

	return {"found": found, "pos": best_pt}


func _apply_r33_stage2_safe_recovery() -> bool:
	if player_body == null or not player_body.is_inside_tree():
		return false
	var ppos: Vector3 = player_body.global_position
	var res: Dictionary = _find_best_recovery_spot(ppos, 0.6, 3.2, true)
	if not bool(res.get("found", false)):
		return false
	var target: Vector3 = res["pos"] as Vector3
	player_body.velocity = Vector3.ZERO
	player_body.global_position = target
	player_body.reset_physics_interpolation()
	_disp_ring.clear()
	_breadcrumbs.push_front(target)
	if _breadcrumbs.size() > TRAIL_MAX_PTS:
		_breadcrumbs.pop_back()
	_reposition_companions_clear(target, 0.85)
	_diag_auto_recoveries += 1
	return true


func trigger_manual_unstuck() -> bool:
	if player_body == null or not player_body.is_inside_tree():
		return false
	var ppos: Vector3 = player_body.global_position
	var res: Dictionary = _find_best_recovery_spot(ppos, 0.5, 3.2, false)
	if not bool(res.get("found", false)):
		res = _find_best_recovery_spot(ppos, 0.05, 3.6, false)

	var target: Vector3 = (res["pos"] as Vector3) if bool(res.get("found", false)) else ppos
	if not bool(res.get("found", false)):
		var g: Dictionary = _probe_ground(ppos.x, ppos.z, ppos.y)
		if bool(g.get("hit", false)) and absf(float(g["y"]) - ppos.y) < 1.2:
			target = Vector3(ppos.x, float(g["y"]), ppos.z)

	player_body.velocity = Vector3.ZERO
	player_body.global_position = target
	player_body.reset_physics_interpolation()
	_stuck_move_timer = 0.0
	_npc_yield_timer = 0.0
	_disp_ring.clear()
	if _npc_yield_suppressed and _is_npc_capsule_clear(target):
		_npc_yield_suppressed = false
		_npc_yield_active_timer = 0.0
		player_body.collision_mask = R33_PLAYER_COLLISION_MASK

	_seed_trail_behind(target, _last_facing_yaw_deg)
	_reposition_companions_clear(target, 0.85)
	_record_safe_pos_if_valid(true)
	_diag_manual_unstucks += 1

	if _ui_hud != null and is_instance_valid(_ui_hud) and _ui_hud.has_method("show_toast"):
		_ui_hud.call("show_toast", "已自动脱离卡点", 2.4)
	return true


func _is_spot_spaced_from_party(
	cb: CharacterBody3D,
	cand: Vector3,
	ppos: Vector3,
	min_player_sep: float,
	min_peer_sep: float
) -> bool:
	if absf(cand.y - ppos.y) < 1.2:
		if Vector2(cand.x - ppos.x, cand.z - ppos.z).length() < min_player_sep:
			return false
	for other: Dictionary in companions:
		var ocb: CharacterBody3D = other.get("body", null) as CharacterBody3D
		if ocb == null or ocb == cb or not ocb.visible:
			continue
		var opos: Vector3 = ocb.global_position
		if absf(cand.y - opos.y) < 1.2:
			if Vector2(cand.x - opos.x, cand.z - opos.z).length() < min_peer_sep:
				return false
	return true


func _find_companion_catchup_spot(cb: CharacterBody3D, ppos: Vector3, arc_dist: float) -> Vector3:
	var sample: Dictionary = _sample_trail_at_arc_dist(arc_dist)
	var sp: Vector3 = sample.get("pos", ppos) as Vector3
	if absf(sp.y - ppos.y) <= 0.95:
		var sg: Dictionary = _probe_ground(sp.x, sp.z, ppos.y)
		if bool(sg.get("hit", false)) and absf(float(sg["y"]) - ppos.y) <= 0.95:
			var sc: Vector3 = Vector3(sp.x, float(sg["y"]), sp.z)
			if _is_capsule_clear(cb, sc) and _is_spot_spaced_from_party(cb, sc, ppos, _r33_comp_min_sep, R33_COMP_OTHER_SEP_M):
				return sc

	for crumb: Vector3 in _breadcrumbs:
		if absf(crumb.y - ppos.y) <= 0.95 and _is_capsule_clear(cb, crumb) and _is_spot_spaced_from_party(cb, crumb, ppos, _r33_comp_min_sep, R33_COMP_OTHER_SEP_M):
			return crumb

	var p_fwd: Vector3 = Vector3(sin(deg_to_rad(_last_facing_yaw_deg)), 0.0, cos(deg_to_rad(_last_facing_yaw_deg))).normalized()
	var rings: Array[float] = [0.95, 1.35, 1.75, 2.20]
	var angles_12: Array[float] = [150.0, -150.0, 180.0, 120.0, -120.0, 90.0, -90.0, 60.0, -60.0, 30.0, -30.0, 0.0]

	for r: float in rings:
		for ang: float in angles_12:
			var dir: Vector3 = p_fwd.rotated(Vector3.UP, deg_to_rad(ang))
			var wx: float = ppos.x + dir.x * r
			var wz: float = ppos.z + dir.z * r
			var g: Dictionary = _probe_ground(wx, wz, ppos.y)
			if bool(g.get("hit", false)) and absf(float(g["y"]) - ppos.y) <= 0.95:
				var cand: Vector3 = Vector3(wx, float(g["y"]), wz)
				if _is_capsule_clear(cb, cand) and _is_spot_spaced_from_party(cb, cand, ppos, _r33_comp_min_sep, R33_COMP_OTHER_SEP_M):
					return cand

	# Relaxed peer-spacing fallback (still strictly >= 0.72m from Aren and clear of walls!)
	for r: float in rings:
		for ang: float in angles_12:
			var dir: Vector3 = p_fwd.rotated(Vector3.UP, deg_to_rad(ang))
			var wx: float = ppos.x + dir.x * r
			var wz: float = ppos.z + dir.z * r
			var g: Dictionary = _probe_ground(wx, wz, ppos.y)
			if bool(g.get("hit", false)) and absf(float(g["y"]) - ppos.y) <= 0.95:
				var cand: Vector3 = Vector3(wx, float(g["y"]), wz)
				if _is_capsule_clear(cb, cand) and _is_spot_spaced_from_party(cb, cand, ppos, _r33_comp_min_sep, 0.0):
					return cand

	return ppos


func _find_companion_spread_slot(cb: CharacterBody3D, ci: int, ppos: Vector3, min_p_sep: float = 0.85) -> Dictionary:
	var cpos: Vector3 = cb.global_position
	var away2: Vector2 = Vector2(cpos.x - ppos.x, cpos.z - ppos.z)
	var has_away: bool = away2.length_squared() > 0.0025
	var p_fwd: Vector3 = Vector3(sin(deg_to_rad(_last_facing_yaw_deg)), 0.0, cos(deg_to_rad(_last_facing_yaw_deg))).normalized()
	var sgn: float = -1.0 if (ci % 2 == 0) else 1.0
	var base_angles: Array[float] = [135.0, 105.0, 165.0, -135.0, -105.0, 75.0, -75.0, 180.0, 45.0, -45.0, 15.0, -15.0]
	var best_pos: Vector3 = ppos
	var best_score: float = -1e9
	var found: bool = false

	for r: float in [R33_COMP_SPREAD_TARGET_M, 1.25, 1.55]:
		for ba: float in base_angles:
			var ang: float = ba * sgn
			var dir: Vector3 = p_fwd.rotated(Vector3.UP, deg_to_rad(ang))
			var wx: float = ppos.x + dir.x * r
			var wz: float = ppos.z + dir.z * r
			var g: Dictionary = _probe_ground(wx, wz, ppos.y)
			if not bool(g.get("hit", false)):
				continue
			var gy: float = float(g["y"])
			if absf(gy - ppos.y) > 0.55:
				continue
			var cand: Vector3 = Vector3(wx, gy, wz)
			if _is_capsule_clear(cb, cand) and _is_spot_spaced_from_party(cb, cand, ppos, min_p_sep, R33_COMP_OTHER_SEP_M):
				var align_sc: float = Vector2(dir.x, dir.z).dot(away2.normalized()) * 2.0 if has_away else 0.0
				var rear_sc: float = -dir.dot(p_fwd) * 0.4
				var ring_sc: float = -r * 0.5
				var sc: float = align_sc + rear_sc + ring_sc
				if sc > best_score:
					best_score = sc
					best_pos = cand
					found = true
		if found:
			return {"found": true, "pos": best_pos}
	return {"found": false, "pos": ppos}


func _reposition_companions_clear(anchor: Vector3, min_p_sep: float) -> void:
	for ci: int in range(companions.size()):
		var comp: Dictionary = companions[ci]
		var cb: CharacterBody3D = comp.get("body", null) as CharacterBody3D
		var cactor: R25HD2DSpriteActor = comp.get("actor", null) as R25HD2DSpriteActor
		if cb == null or not cb.visible:
			continue
		var sp_res: Dictionary = _find_companion_spread_slot(cb, ci, anchor, min_p_sep)
		var dest: Vector3 = (sp_res["pos"] as Vector3) if bool(sp_res.get("found", false)) else _find_companion_catchup_spot(cb, anchor, float(COMP_ARC_DISTS[ci % COMP_ARC_DISTS.size()]))
		cb.velocity = Vector3.ZERO
		cb.global_position = dest
		cb.reset_physics_interpolation()
		comp["vert_lag_t"] = 0.0
		comp["settled"] = true
		comp["settle_anchor"] = anchor
		comp["last_pos"] = dest
		comp["still_ticks"] = 0
		if cactor != null:
			cactor.set_motion_state("idle", Vector3.ZERO)


func place_party_triangle_formation(anchor_pos: Vector3, facing_yaw_deg: float) -> void:
	super.place_party_triangle_formation(anchor_pos, facing_yaw_deg)
	if _compute_live_companion_min_sep_m() < _r33_comp_min_sep:
		_reposition_companions_clear(anchor_pos, 0.85)


func _min_peer_xz_dist(cb: CharacterBody3D, cpos: Vector3) -> Dictionary:
	var min_d: float = 999.0
	var nearest_xz: Vector2 = Vector2.ZERO
	var c_xz: Vector2 = Vector2(cpos.x, cpos.z)
	for other: Dictionary in companions:
		var ocb: CharacterBody3D = other.get("body", null) as CharacterBody3D
		if ocb == null or ocb == cb or not ocb.visible:
			continue
		var opos: Vector3 = ocb.global_position
		if absf(cpos.y - opos.y) < 0.75:
			var d: float = c_xz.distance_to(Vector2(opos.x, opos.z))
			if d < min_d:
				min_d = d
				nearest_xz = Vector2(opos.x, opos.z)
	return {"dist": min_d, "peer_xz": nearest_xz}


func _step_companions(dt: float) -> void:
	if _breadcrumbs.is_empty() or player_body == null:
		return
	var ppos: Vector3 = player_body.global_position
	var player_xz: Vector2 = Vector2(ppos.x, ppos.z)
	var player_vel_xz: Vector2 = Vector2(player_body.velocity.x, player_body.velocity.z)
	var player_hspd: float = player_vel_xz.length()
	var player_moving: bool = player_hspd > 0.35
	var player_slow_or_stopped: bool = player_hspd < 1.35
	var p_fwd_xz: Vector2 = player_vel_xz.normalized() if player_hspd > 0.2 else Vector2(sin(deg_to_rad(_last_facing_yaw_deg)), cos(deg_to_rad(_last_facing_yaw_deg))).normalized()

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
		var peer_info: Dictionary = _min_peer_xz_dist(cb, cpos)
		var d_peer: float = float(peer_info["dist"])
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

		var too_close_to_aren: bool = (d_xz < R33_COMP_SPREAD_TRIGGER_M and dy_abs < 0.60)
		var too_close_to_peer: bool = (d_peer < R33_COMP_REPEL_PEER_M)
		if too_close_to_aren or too_close_to_peer or (d_xz < R33_COMP_REPEL_AREN_M and dy_abs < 0.60):
			comp["settled"] = false

		var settled: bool = bool(comp.get("settled", false))
		var settle_anchor: Vector3 = comp.get("settle_anchor", ppos) as Vector3
		if settled:
			var aren_moved: float = Vector2(ppos.x - settle_anchor.x, ppos.z - settle_anchor.z).length() + absf(ppos.y - settle_anchor.y)
			if aren_moved < 0.45 and dy_abs < 0.55:
				cb.velocity.x = 0.0
				cb.velocity.z = 0.0
				cb.floor_stop_on_slope = true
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

		if (too_close_to_aren or too_close_to_peer) and player_slow_or_stopped:
			var sp_res: Dictionary = _find_companion_spread_slot(cb, ci, ppos, 0.88)
			if bool(sp_res.get("found", false)):
				target = sp_res["pos"] as Vector3
			else:
				var away_xz: Vector2 = c_xz - player_xz
				var away_dir: Vector3 = Vector3(away_xz.x, 0.0, away_xz.y).normalized() if away_xz.length_squared() > 0.0001 else Vector3(-slot_tang.z if (ci % 2 == 0) else slot_tang.z, 0.0, slot_tang.x if (ci % 2 == 0) else -slot_tang.x).normalized()
				target = ppos + away_dir * R33_COMP_SPREAD_TARGET_M
		elif not on_stairs:
			var path_right: Vector3 = Vector3(-slot_tang.z, 0.0, slot_tang.x)
			var side: float = -0.36 if (ci % 2 == 0) else 0.36
			var nudged: Vector3 = slot_pos + path_right * side
			if _is_capsule_clear(cb, nudged):
				target = nudged
			if player_slow_or_stopped and (Vector2(target.x - ppos.x, target.z - ppos.z).length() < _r33_comp_min_sep or too_close_to_peer):
				var sp2: Dictionary = _find_companion_spread_slot(cb, ci, ppos, 0.85)
				if bool(sp2.get("found", false)):
					target = sp2["pos"] as Vector3

		# Active personal-space & reversal dodge vector (prevents clumping during sharp U-turns!)
		var repel_xz: Vector2 = Vector2.ZERO
		if dy_abs < 0.75 and d_xz < R33_COMP_REPEL_AREN_M:
			var away_p: Vector2 = (c_xz - player_xz).normalized() if d_xz > 0.03 else Vector2(-p_fwd_xz.y, p_fwd_xz.x) * (-1.0 if ci % 2 == 0 else 1.0)
			var side_p: Vector2 = Vector2(-p_fwd_xz.y, p_fwd_xz.x) * (-1.0 if ci % 2 == 0 else 1.0)
			var heading_into: float = maxf(0.0, -away_p.dot(p_fwd_xz))
			var dodge_dir: Vector2 = (away_p * (0.65 - 0.25 * heading_into) + side_p * (0.45 + 0.75 * heading_into)).normalized()
			var str_p: float = clampf((R33_COMP_REPEL_AREN_M - d_xz) / R33_COMP_REPEL_AREN_M, 0.2, 1.0)
			repel_xz += dodge_dir * (5.2 * str_p)

		if d_peer < R33_COMP_REPEL_PEER_M:
			var peer_xz: Vector2 = peer_info["peer_xz"] as Vector2
			var away_peer: Vector2 = (c_xz - peer_xz).normalized() if d_peer > 0.03 else Vector2(-p_fwd_xz.y, p_fwd_xz.x) * (-1.0 if ci % 2 == 0 else 1.0)
			var str_c: float = clampf((R33_COMP_REPEL_PEER_M - d_peer) / R33_COMP_REPEL_PEER_M, 0.2, 1.0)
			repel_xz += away_peer * (4.6 * str_c)

		var diff_xz: Vector2 = Vector2(target.x - cpos.x, target.z - cpos.z)
		var dist: float = diff_xz.length()
		var arrive_r: float = 0.20 if not player_moving else 0.14

		var prev_p: Vector3 = comp.get("last_pos", cpos) as Vector3
		var step_moved: float = Vector2(cpos.x - prev_p.x, cpos.z - prev_p.z).length()
		comp["last_pos"] = cpos

		var sep_safe: bool = (d_xz >= _r33_comp_min_sep or dy_abs >= 0.75) and (d_peer >= R33_COMP_OTHER_SEP_M)
		if dist <= arrive_r and sep_safe and repel_xz.length_squared() < 0.01:
			cb.velocity.x = lerpf(cb.velocity.x, 0.0, minf(1.0, dt * 18.0))
			cb.velocity.z = lerpf(cb.velocity.z, 0.0, minf(1.0, dt * 18.0))
			if not player_moving and absf(target.y - cpos.y) <= 0.45:
				cb.velocity.x = 0.0
				cb.velocity.z = 0.0
				cb.floor_stop_on_slope = true
				comp["settled"] = true
				comp["settle_anchor"] = ppos
				comp["still_ticks"] = 0
				if cactor != null:
					cactor.set_motion_state("idle", Vector3.ZERO)
				continue
		else:
			var dir: Vector3 = Vector3(diff_xz.x, 0.0, diff_xz.y).normalized() if dist > 0.001 else Vector3.ZERO
			var max_spd: float = (_r32_sprint_speed * 1.12) if (dist > 3.2 or on_stairs) else (_r32_sprint_speed * 1.02)
			var spd: float = clampf(dist * 4.8, 1.4, max_spd) if dist > 0.05 else 0.0
			if (too_close_to_aren or too_close_to_peer) and player_slow_or_stopped:
				spd = clampf(dist * 5.2, 1.8, 4.4)
			elif not player_moving and dist < 0.8:
				spd = minf(spd, dist * 4.2)
			var trail_weight: float = 1.0
			if repel_xz.length_squared() > 0.04:
				var min_local_sep: float = minf(d_xz if dy_abs < 0.75 else 999.0, d_peer)
				trail_weight = clampf((min_local_sep - 0.48) / 0.28, 0.15, 1.0)
			var want_vx: float = dir.x * spd * trail_weight + repel_xz.x
			var want_vz: float = dir.z * spd * trail_weight + repel_xz.y
			var want_v2: Vector2 = Vector2(want_vx, want_vz)
			if want_v2.length() > max_spd:
				want_v2 = want_v2.normalized() * max_spd
			var k: float = minf(1.0, dt * (22.0 if repel_xz.length_squared() > 0.04 else 16.0))
			cb.velocity.x = lerpf(cb.velocity.x, want_v2.x, k)
			cb.velocity.z = lerpf(cb.velocity.z, want_v2.y, k)

			if step_moved < 0.008 and dist > arrive_r:
				comp["still_ticks"] = int(comp.get("still_ticks", 0)) + 1
				if not player_moving and sep_safe and int(comp["still_ticks"]) >= 18 and d_xz <= 3.6 and dy_abs <= 0.8:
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

		cb.floor_stop_on_slope = (Vector2(cb.velocity.x, cb.velocity.z).length_squared() < 0.002)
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


func _compute_live_companion_min_sep_m() -> float:
	if player_body == null:
		return 0.0
	var ppos: Vector3 = player_body.global_position
	var vis_bodies: Array[CharacterBody3D] = []
	for comp: Dictionary in companions:
		var cb: CharacterBody3D = comp.get("body", null) as CharacterBody3D
		if cb != null and cb.visible:
			vis_bodies.append(cb)
	if vis_bodies.is_empty():
		return 0.0

	var min_sep: float = 999.0
	for cb: CharacterBody3D in vis_bodies:
		var cp: Vector3 = cb.global_position
		var d: float = Vector2(cp.x - ppos.x, cp.z - ppos.z).length() if absf(cp.y - ppos.y) < 1.2 else cp.distance_to(ppos)
		min_sep = minf(min_sep, d)
	for i: int in range(vis_bodies.size()):
		for j: int in range(i + 1, vis_bodies.size()):
			var pa: Vector3 = vis_bodies[i].global_position
			var pb: Vector3 = vis_bodies[j].global_position
			var d_cc: float = Vector2(pa.x - pb.x, pa.z - pb.z).length() if absf(pa.y - pb.y) < 1.2 else pa.distance_to(pb)
			min_sep = minf(min_sep, d_cc)
	return snappedf(min_sep, 0.001)


func get_antistuck_diagnostics() -> Dictionary:
	return {
		"watchdog_slides": _diag_watchdog_slides,
		"auto_recoveries": _diag_auto_recoveries,
		"manual_unstucks": _diag_manual_unstucks,
		"npc_yields": _diag_npc_yields,
		"companion_min_sep_m": _compute_live_companion_min_sep_m(),
		"auto_3d_interior": _auto_3d_interior,
		"indoor_align_active": _indoor_align_active,
		"safe_history_count": _safe_pos_history.size(),
		"npc_yield_suppressed": _npc_yield_suppressed,
	}
