extends R30PlayerController
class_name R31PlayerController

## Round 31 Dual-Camera HD-2D & Multi-Floor Isolated Hall Party Controller.
## - Default Mode 0 ("overhead"):
##     Exterior FOV 26.0 deg, pitch -42.0 deg (-56..-30), dist 19.5m (13.0..28.0m)
##     Interior FOV 28.0 deg, pitch -42.0 deg (-55..-32), dist 15.5m (11.0..21.0m)
##     Overhead SpringArm skips solid/roof/wall pullback so camera never snaps into player.
##     Gentle sprite height compensation keeps Mip-0 characters tall and sharp at -42 deg.
## - Mode 1 ("free_3d", [V] toggle):
##     Unified FOV 45.0 deg Exterior & Interior.
##     Exterior pitch -14.0 deg (unlocked upward tilt -45.0..+22.0 deg), dist 8.5m (4.5..16.0m).
##     Interior pitch -10.0 deg (unlocked upward tilt -38.0..+22.0 deg), dist 6.2m (3.5..10.5m)
##     with active 3D SpringArm collision (LAYER_SOLID | LAYER_CAMERA_WALL + floor protection)
##     keeping camera strictly inside 4 walls, below vaulted ceilings, and above floor slabs.
## - Horizontal orbit: KEY_Q = smooth -45 deg, KEY_R = smooth +45 deg, KEY_C = align behind player,
##   RMB drag = 360 deg orbit + pitch adjust. KEY_E remains 100% Interact.
## - Isolated multi-floor halls at Y = -120.0: fall-safety only triggers below Y = -145.0,
##   and KEY_1..KEY_0 emit exterior_teleport_requested(spot_id) for clean fade transitions.

const R31_CONTRACT_PATH: String = "res://data/round31/r31_city_contract.json"
const R31_EXT_FALL_LIMIT_Y: float = -12.0
const R31_INT_FALL_LIMIT_Y: float = -145.0
const R31_INT_CAM_NEAR: float = 0.28
const MODE_BLEND_SEC: float = 0.16

signal camera_mode_changed(mode_name: String, label_zh: String)
signal exterior_teleport_requested(spot_id: String)

var _camera_mode: String = "overhead"
var _default_camera_mode: String = "overhead"
var _mode_cfg: Dictionary = {}
var _mode_user_state: Dictionary = {}

var _cam_yaw_target: float = 0.0
var _in_isolated_hall: bool = false
var _isolated_hall_id: String = ""
var _isolated_floor_label: String = ""

var _mode_blend_active: bool = false
var _mode_blend_t: float = 1.0
var _blend_from_fov: float = 26.0
var _blend_from_pitch: float = -42.0
var _blend_from_dist: float = 19.5
var _blend_from_sprite: float = 0.0

var _visual_fov: float = 26.0
var _visual_pitch: float = -42.0
var _visual_dist: float = 19.5
var _sprite_comp_blend: float = 0.0

var _cam_attrs: CameraAttributesPractical = null
var _user_tilt_shift_pref: bool = true

var _r31_initializing: bool = false


func _init() -> void:
	_ensure_default_mode_cfg()


func _ensure_default_mode_cfg() -> void:
	if not _mode_cfg.is_empty():
		return
	_mode_cfg = {
		"overhead": {
			"label_zh": "HD-2D 长焦俯视角",
			"exterior": {
				"fov": 26.0, "dist": 19.5, "pitch": -42.0,
				"pitch_min": -56.0, "pitch_max": -30.0,
				"zoom_min": 13.0, "zoom_max": 28.0,
			},
			"interior": {
				"fov": 28.0, "dist": 15.5, "pitch": -42.0,
				"pitch_min": -55.0, "pitch_max": -32.0,
				"zoom_min": 11.0, "zoom_max": 21.0,
			},
		},
		"free_3d": {
			"label_zh": "自由 3D（可仰视）",
			"exterior": {
				"fov": 45.0, "dist": 8.5, "pitch": -14.0,
				"pitch_min": -45.0, "pitch_max": 22.0,
				"zoom_min": 4.5, "zoom_max": 16.0,
			},
			"interior": {
				"fov": 45.0, "dist": 6.2, "pitch": -10.0,
				"pitch_min": -38.0, "pitch_max": 22.0,
				"zoom_min": 3.5, "zoom_max": 10.5,
			},
		},
	}
	_reset_mode_user_states()


func _reset_mode_user_states(space_filter: String = "") -> void:
	for mode_k: String in ["overhead", "free_3d"]:
		var mdict: Dictionary = _mode_cfg.get(mode_k, {}) as Dictionary
		for space_k: String in ["exterior", "interior"]:
			if not space_filter.is_empty() and space_k != space_filter:
				continue
			var sdict: Dictionary = mdict.get(space_k, {}) as Dictionary
			var skey: String = "%s|%s" % [mode_k, space_k]
			_mode_user_state[skey] = {
				"pitch": float(sdict.get("pitch", -42.0)),
				"dist": float(sdict.get("dist", 19.5)),
			}


func reset_camera_user_state() -> void:
	_reset_mode_user_states()
	_load_slot_user_state_into_targets()
	_mode_blend_active = false
	_mode_blend_t = 1.0
	_visual_pitch = _cam_pitch_deg
	_cam_target_dist = _cam_dist
	_cam_smooth_dist = _cam_dist
	_visual_dist = _cam_dist
	if player_body != null and player_cam != null:
		_instant_spring_snap = true
		_probe_camera_spring_arm()
		_instant_spring_snap = false
		_cam_smooth_dist = _cam_target_dist
		_visual_dist = _cam_target_dist
		_update_camera_transform(1.0, true)


func _normalize_mode_name(mode_name: String) -> String:
	var clean: String = mode_name.strip_edges().to_lower()
	if clean in ["free_3d", "free3d", "free", "3d"]:
		return "free_3d"
	return "overhead"


func _is_interior_space() -> bool:
	return _in_isolated_hall or _in_interior


func _get_slot_key(mode_name: String = "", space_name: String = "") -> String:
	var m: String = _normalize_mode_name(_camera_mode if mode_name.is_empty() else mode_name)
	var sp: String = ("interior" if _is_interior_space() else "exterior") if space_name.is_empty() else space_name
	return "%s|%s" % [m, sp]


func _get_active_cam_slot(mode_name: String = "", force_space: String = "") -> Dictionary:
	_ensure_default_mode_cfg()
	var m: String = _normalize_mode_name(_camera_mode if mode_name.is_empty() else mode_name)
	var sp: String = ("interior" if _is_interior_space() else "exterior") if force_space.is_empty() else force_space
	var mdict: Dictionary = _mode_cfg.get(m, _mode_cfg["overhead"]) as Dictionary
	return mdict.get(sp, mdict.get("exterior", {})) as Dictionary


func _save_current_slot_user_state() -> void:
	var skey: String = _get_slot_key()
	var slot: Dictionary = _get_active_cam_slot()
	_mode_user_state[skey] = {
		"pitch": clampf(_cam_pitch_deg, float(slot.get("pitch_min", -56.0)), float(slot.get("pitch_max", 22.0))),
		"dist": clampf(_cam_dist, float(slot.get("zoom_min", 3.5)), float(slot.get("zoom_max", 28.0))),
	}


func _load_slot_user_state_into_targets() -> void:
	var skey: String = _get_slot_key()
	var slot: Dictionary = _get_active_cam_slot()
	var saved: Dictionary = _mode_user_state.get(skey, {}) as Dictionary
	var p_min: float = float(slot.get("pitch_min", -56.0))
	var p_max: float = float(slot.get("pitch_max", 22.0))
	var z_min: float = float(slot.get("zoom_min", 3.5))
	var z_max: float = float(slot.get("zoom_max", 28.0))
	var raw_p: float = float(saved.get("pitch", slot.get("pitch", -42.0)))
	var raw_d: float = float(saved.get("dist", slot.get("dist", 19.5)))
	_cam_pitch_deg = clampf(raw_p, p_min, p_max)
	_cam_dist = clampf(raw_d, z_min, z_max)


func _parse_contract(contract: Dictionary) -> void:
	_ensure_default_mode_cfg()
	var use_contract: Dictionary = contract
	if use_contract.is_empty():
		var abs_p: String = ProjectSettings.globalize_path(R31_CONTRACT_PATH)
		var raw: String = ""
		if FileAccess.file_exists(abs_p):
			raw = FileAccess.get_file_as_string(abs_p)
		elif FileAccess.file_exists(R31_CONTRACT_PATH):
			raw = FileAccess.get_file_as_string(R31_CONTRACT_PATH)
		if not raw.is_empty():
			var parsed: Variant = JSON.parse_string(raw)
			if parsed is Dictionary:
				use_contract = parsed as Dictionary

	super._parse_contract(use_contract)

	var cam_modes_v: Variant = use_contract.get("camera_modes", {})
	if cam_modes_v is Dictionary and not (cam_modes_v as Dictionary).is_empty():
		var cm: Dictionary = cam_modes_v as Dictionary
		_default_camera_mode = _normalize_mode_name(str(cm.get("default_mode", "overhead")))
		for mode_k: String in ["overhead", "free_3d"]:
			var src_v: Variant = cm.get(mode_k, null)
			if not (src_v is Dictionary):
				continue
			var src: Dictionary = src_v as Dictionary
			var dst_m: Dictionary = (_mode_cfg.get(mode_k, {}) as Dictionary).duplicate(true)
			if src.has("label_zh"):
				dst_m["label_zh"] = str(src["label_zh"])
			for sp_k: String in ["exterior", "interior"]:
				var dst_sp: Dictionary = (dst_m.get(sp_k, {}) as Dictionary).duplicate(true)
				var pfx: String = sp_k + "_"
				if src.has(pfx + "fov"):
					dst_sp["fov"] = float(src[pfx + "fov"])
				if src.has(pfx + "dist"):
					dst_sp["dist"] = float(src[pfx + "dist"])
				if src.has(pfx + "pitch_deg"):
					dst_sp["pitch"] = float(src[pfx + "pitch_deg"])
				if src.has(pfx + "pitch_min"):
					dst_sp["pitch_min"] = float(src[pfx + "pitch_min"])
				if src.has(pfx + "pitch_max"):
					dst_sp["pitch_max"] = float(src[pfx + "pitch_max"])
				if src.has(pfx + "zoom_min"):
					dst_sp["zoom_min"] = float(src[pfx + "zoom_min"])
				if src.has(pfx + "zoom_max"):
					dst_sp["zoom_max"] = float(src[pfx + "zoom_max"])
				dst_m[sp_k] = dst_sp
			_mode_cfg[mode_k] = dst_m

	_camera_mode = _default_camera_mode
	_reset_mode_user_states()


func _spawn_party() -> void:
	_r31_initializing = true
	super._spawn_party()
	_r31_initializing = false

	_in_isolated_hall = false
	_isolated_hall_id = ""
	_isolated_floor_label = ""
	_in_interior = false
	_interior_building_id = ""
	_interior_floor_idx = -1
	_interior_room_title = ""
	_interior_blend_raw = 0.0
	_interior_blend = 0.0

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


func _ensure_cam_attrs() -> CameraAttributesPractical:
	if _cam_attrs == null:
		_cam_attrs = CameraAttributesPractical.new()
		_cam_attrs.exposure_multiplier = 1.0
		_cam_attrs.auto_exposure_enabled = false
	return _cam_attrs


func _sync_camera_dof_and_tilt_shift() -> void:
	var ca: CameraAttributesPractical = _ensure_cam_attrs()
	if _camera_mode == "free_3d":
		# Mode B ("free_3d"): NEVER blur foreground party on upward/low-angle shots;
		# disable DoF completely indoors and push far DoF >= 110m outdoors.
		ca.dof_blur_near_enabled = false
		ca.dof_blur_near_distance = 1.0
		if _is_interior_space():
			ca.dof_blur_far_enabled = false
		else:
			ca.dof_blur_far_enabled = true
			ca.dof_blur_far_distance = 120.0
			ca.dof_blur_far_transition = 60.0
			ca.dof_blur_amount = 0.04
		if _lighting_rig != null and _lighting_rig.has_method("set_tilt_shift_enabled"):
			_lighting_rig.call("set_tilt_shift_enabled", false)
	else:
		# Mode A ("overhead"): keep near DoF clear of party & restore user tilt-shift preference.
		ca.dof_blur_near_enabled = false
		ca.dof_blur_near_distance = maxf(2.0, _effective_dist - 7.5)
		ca.dof_blur_near_transition = 1.5
		ca.dof_blur_far_enabled = false
		if _lighting_rig != null and _lighting_rig.has_method("set_tilt_shift_enabled"):
			_lighting_rig.call("set_tilt_shift_enabled", _user_tilt_shift_pref)

	if player_cam != null and player_cam.attributes != ca:
		player_cam.attributes = ca
	if _lighting_rig != null:
		var hcam_v: Variant = _lighting_rig.get("hero_cam")
		if hcam_v is Camera3D and (hcam_v as Camera3D).attributes != ca:
			(hcam_v as Camera3D).attributes = ca


func bind_ui_hud(hud: Node) -> void:
	super.bind_ui_hud(hud)
	_sync_hud_camera_badge()
	if _ui_hud != null and _ui_hud.has_method("set_isolated_pocket_mode"):
		_ui_hud.call("set_isolated_pocket_mode", _in_isolated_hall)


func get_camera_mode() -> String:
	return _camera_mode


func get_camera_mode_label(mode_name: String = "") -> String:
	var m: String = _normalize_mode_name(_camera_mode if mode_name.is_empty() else mode_name)
	var mdict: Dictionary = _mode_cfg.get(m, {}) as Dictionary
	return str(mdict.get("label_zh", "HD-2D 长焦俯视角" if m == "overhead" else "自由 3D（可仰视）"))


func set_camera_mode(mode_name: String, instant: bool = false) -> void:
	var target_mode: String = _normalize_mode_name(mode_name)
	var prev_mode: String = _camera_mode
	if prev_mode != target_mode:
		_save_current_slot_user_state()

	_camera_mode = target_mode
	_load_slot_user_state_into_targets()

	var slot: Dictionary = _get_active_cam_slot()
	var target_fov: float = float(slot.get("fov", 26.0))
	var target_sprite_b: float = 0.0 if _camera_mode == "overhead" else 1.0

	_instant_spring_snap = true
	_probe_camera_spring_arm()
	_instant_spring_snap = false

	if instant or not _has_cam_smooth or player_cam == null:
		_mode_blend_active = false
		_mode_blend_t = 1.0
		_cam_smooth_dist = _cam_target_dist
		_visual_fov = target_fov
		_visual_pitch = _cam_pitch_deg
		_visual_dist = _cam_target_dist
		_sprite_comp_blend = target_sprite_b
		_update_camera_transform(1.0, true)
		if player_cam != null:
			player_cam.reset_physics_interpolation()
	else:
		_blend_from_fov = _visual_fov
		_blend_from_pitch = _visual_pitch
		_blend_from_dist = _visual_dist
		_blend_from_sprite = _sprite_comp_blend
		_mode_blend_t = 0.0
		_mode_blend_active = true

	var lbl: String = get_camera_mode_label(_camera_mode)
	_sync_camera_dof_and_tilt_shift()
	_sync_hud_camera_badge()
	if prev_mode != _camera_mode:
		camera_mode_changed.emit(_camera_mode, lbl)


func toggle_camera_mode() -> String:
	var next_mode: String = "free_3d" if _camera_mode == "overhead" else "overhead"
	set_camera_mode(next_mode, false)
	var lbl: String = get_camera_mode_label(next_mode)
	if _ui_hud != null and _ui_hud.has_method("show_toast"):
		_ui_hud.call("show_toast", "视角切换：%s" % lbl, 1.8)
	return next_mode


func _sync_hud_camera_badge() -> void:
	if _ui_hud != null and is_instance_valid(_ui_hud) and _ui_hud.has_method("set_camera_mode_badge"):
		_ui_hud.call("set_camera_mode_badge", _camera_mode, get_camera_mode_label(_camera_mode))


func is_inside_isolated_hall() -> bool:
	return _in_isolated_hall


func set_inside_isolated_hall(hall_id: String, floor_label: String, is_inside: bool) -> void:
	var was_inside: bool = _in_isolated_hall
	_in_isolated_hall = is_inside
	if is_inside:
		_isolated_hall_id = hall_id
		_isolated_floor_label = floor_label
		_in_interior = true
		_interior_building_id = hall_id
		_interior_room_title = floor_label
		_interior_blend_raw = 1.0
		_interior_blend = 1.0
	else:
		_isolated_hall_id = ""
		_isolated_floor_label = ""
		_in_interior = false
		_interior_building_id = ""
		_interior_floor_idx = -1
		_interior_room_title = ""
		_interior_blend_raw = 0.0
		_interior_blend = 0.0

	if was_inside != is_inside:
		if is_inside:
			_reset_mode_user_states("interior")
		_load_slot_user_state_into_targets()
		var slot: Dictionary = _get_active_cam_slot()
		_mode_blend_active = false
		_mode_blend_t = 1.0
		_visual_fov = float(slot.get("fov", 26.0))
		_visual_pitch = _cam_pitch_deg
		_instant_spring_snap = true
		_probe_camera_spring_arm()
		_instant_spring_snap = false
		_cam_smooth_dist = _cam_target_dist
		_visual_dist = _cam_target_dist
		if _ui_hud != null and is_instance_valid(_ui_hud) and _ui_hud.has_method("set_isolated_pocket_mode"):
			_ui_hud.call("set_isolated_pocket_mode", is_inside)
		_sync_camera_dof_and_tilt_shift()
		_update_camera_transform(1.0, true)
	elif is_inside and _ui_hud != null and is_instance_valid(_ui_hud) and _ui_hud.has_method("set_isolated_pocket_mode"):
		_ui_hud.call("set_isolated_pocket_mode", true)


func set_active_interior_state(state: Dictionary) -> void:
	if _in_isolated_hall:
		return
	super.set_active_interior_state(state)


func get_camera_pose() -> Dictionary:
	var d: Dictionary = super.get_camera_pose()
	d["cam_mode"] = _camera_mode
	d["in_isolated_hall"] = _in_isolated_hall
	d["hall_id"] = _isolated_hall_id
	return d


func teleport_to_spot(spot_id: String) -> void:
	if not _teleport_spots.has(spot_id):
		return
	if _in_isolated_hall:
		set_inside_isolated_hall("", "", false)
	var sp: Dictionary = _teleport_spots[spot_id] as Dictionary
	var pos: Vector3 = sp["pos"] as Vector3
	var yaw: float = float(sp["yaw"])
	var cyaw: float = float(sp["cam_yaw"])
	_riding_elevator = false
	teleport_clean_with_party(pos, yaw, cyaw, true)
	landmark_teleported.emit(spot_id, str(sp["label"]))
	if _ui_hud != null and _ui_hud.has_method("show_toast"):
		_ui_hud.call("show_toast", "已前往：%s" % str(sp["label"]), 2.0)


func teleport_clean_with_party(
	world_pos: Vector3,
	player_yaw_deg: float,
	cam_yaw_deg: float,
	instant_cam: bool = true
) -> void:
	_snap_party_and_camera_internal(world_pos, player_yaw_deg, cam_yaw_deg, NAN, NAN, instant_cam)


func snap_player_and_camera(
	world_pos: Vector3,
	player_yaw_deg: float,
	cam_yaw_deg: float,
	cam_pitch_deg: float = NAN,
	cam_dist: float = NAN
) -> void:
	if _r31_initializing:
		# Let R31._spawn_party perform the final R31 overhead snap cleanly.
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
	if player_body == null:
		return

	var slot: Dictionary = _get_active_cam_slot()
	var p_min: float = float(slot.get("pitch_min", -56.0))
	var p_max: float = float(slot.get("pitch_max", 22.0))
	var z_min: float = float(slot.get("zoom_min", 3.5))
	var z_max: float = float(slot.get("zoom_max", 28.0))
	var slot_fov: float = float(slot.get("fov", 26.0))
	var slot_pitch: float = float(slot.get("pitch", -42.0))
	var slot_dist: float = float(slot.get("dist", 19.5))

	var saved: Dictionary = _mode_user_state.get(_get_slot_key(), {}) as Dictionary
	var use_pitch: float = float(saved.get("pitch", slot_pitch)) if is_nan(pitch_override) else pitch_override
	var use_dist: float = float(saved.get("dist", slot_dist)) if is_nan(dist_override) else dist_override
	_cam_pitch_deg = clampf(use_pitch, p_min, p_max)
	_cam_dist = clampf(use_dist, z_min, z_max)

	var g: Dictionary = _probe_ground(world_pos.x, world_pos.z, world_pos.y)
	var grounded: Vector3 = world_pos
	if bool(g.get("hit", false)) and absf(float(g["y"]) - world_pos.y) <= 1.85:
		grounded = Vector3(world_pos.x, float(g["y"]), world_pos.z)

	player_body.velocity = Vector3.ZERO
	player_body.global_position = grounded
	_last_facing_yaw_deg = player_yaw_deg
	if aren_actor != null:
		aren_actor.set_facing_yaw_deg(player_yaw_deg)
		aren_actor.set_motion_state("idle", Vector3.ZERO)
	player_body.reset_physics_interpolation()

	_cam_yaw_target = cam_yaw_deg
	if instant_cam:
		_cam_yaw_deg = cam_yaw_deg
		_cam_yaw_vel = 0.0
		_mode_blend_active = false
		_mode_blend_t = 1.0
		_visual_fov = slot_fov
		_visual_pitch = _cam_pitch_deg
		_sprite_comp_blend = 0.0 if _camera_mode == "overhead" else 1.0
		_cam_smooth_y = grounded.y + _get_active_pivot_y(_cam_pitch_deg)
		_has_cam_smooth = true

	_instant_spring_snap = true
	_cam_target_dist = _cam_dist
	_probe_camera_spring_arm()
	_instant_spring_snap = false

	if instant_cam:
		_cam_smooth_dist = _cam_target_dist
		_visual_dist = _cam_target_dist

	_seed_trail_behind(grounded, player_yaw_deg)
	place_party_triangle_formation(grounded, player_yaw_deg)
	_pending_formation_recheck = true
	_player_idle_anchor = grounded
	_player_was_moving = false

	if instant_cam:
		_update_camera_transform(1.0, true)
		reset_actor_interpolation()
		if player_cam != null:
			player_cam.near = R31_INT_CAM_NEAR if _is_interior_space() else R30_CAM_NEAR
			player_cam.far = R30_CAM_FAR


func place_party_triangle_formation(anchor_pos: Vector3, facing_yaw_deg: float) -> void:
	if companions.is_empty():
		return
	var ag: Dictionary = _probe_ground(anchor_pos.x, anchor_pos.z, anchor_pos.y)
	var anchor: Vector3 = Vector3(anchor_pos.x, float(ag["y"]), anchor_pos.z) if (bool(ag.get("hit", false)) and absf(float(ag["y"]) - anchor_pos.y) <= 1.85) else anchor_pos
	var cam_pos: Vector3 = _compute_ideal_cam_pos(anchor, _cam_dist)
	var cam_xz: Vector2 = Vector2(cam_pos.x, cam_pos.z)
	var anchor_xz: Vector2 = Vector2(anchor.x, anchor.z)
	var seg: Vector2 = anchor_xz - cam_xz
	var seg_len: float = seg.length()
	var view_dir: Vector2 = (seg / seg_len) if seg_len > 0.05 else Vector2(0.0, -1.0)
	var cam_right: Vector2 = Vector2(-view_dir.y, view_dir.x)

	var p_fwd: Vector3 = Vector3(sin(deg_to_rad(facing_yaw_deg)), 0.0, cos(deg_to_rad(facing_yaw_deg))).normalized()
	var placed: Array[Vector3] = []
	var radii: Array[float] = [1.20, 1.45, 0.98, 1.75, 2.05]
	var angle_offsets: Array[float] = [0.0, 18.0, -18.0, 36.0, -36.0, 60.0, -60.0, 90.0, -90.0, 125.0, -125.0, 160.0, -160.0]

	for ci: int in range(companions.size()):
		var comp: Dictionary = companions[ci]
		var cb: CharacterBody3D = comp.get("body", null) as CharacterBody3D
		var cactor: R25HD2DSpriteActor = comp.get("actor", null) as R25HD2DSpriteActor
		if cb == null:
			continue

		var side_sign: float = -1.0 if (ci % 2 == 0) else 1.0
		var pref_deg: float = 132.0 if (ci % 2 == 0) else -132.0
		var chosen: Vector3 = Vector3.ZERO
		var fallback_clear: Vector3 = Vector3.ZERO
		var has_clear_fallback: bool = false
		var found: bool = false

		for r: float in radii:
			for d_ang: float in angle_offsets:
				var dir3: Vector3 = p_fwd.rotated(Vector3.UP, deg_to_rad(pref_deg + side_sign * d_ang))
				var wx: float = anchor.x + dir3.x * r
				var wz: float = anchor.z + dir3.z * r
				var cg: Dictionary = _probe_ground(wx, wz, anchor.y)
				if not bool(cg.get("hit", false)) or absf(float(cg["y"]) - anchor.y) > 0.85:
					continue
				var cand: Vector3 = Vector3(wx, float(cg["y"]), wz)
				if Vector2(cand.x - anchor.x, cand.z - anchor.z).length() < 0.78:
					continue
				var too_close: bool = false
				for p_prev: Vector3 in placed:
					if Vector2(cand.x - p_prev.x, cand.z - p_prev.z).length() < 0.75:
						too_close = true
						break
				if too_close or not _is_capsule_clear(cb, cand):
					continue
				if not has_clear_fallback:
					fallback_clear = cand
					has_clear_fallback = true
				var cor: Dictionary = _eval_cam_corridor(Vector2(cand.x, cand.z), cam_xz, anchor_xz, view_dir, cam_right, seg_len)
				if bool(cor.get("blocking", false)):
					continue
				chosen = cand
				found = true
				break
			if found:
				break

		if not found:
			if has_clear_fallback:
				chosen = fallback_clear
			else:
				var fdir: Vector3 = p_fwd.rotated(Vector3.UP, deg_to_rad(pref_deg))
				chosen = anchor + Vector3(fdir.x * 1.15, 0.0, fdir.z * 1.15)
				var fg: Dictionary = _probe_ground(chosen.x, chosen.z, anchor.y)
				if bool(fg.get("hit", false)) and absf(float(fg["y"]) - anchor.y) < 1.2:
					chosen.y = float(fg["y"])
				if not _is_capsule_clear(cb, chosen):
					chosen = anchor - p_fwd * 0.95

		cb.velocity = Vector3.ZERO
		cb.global_position = chosen
		cb.reset_physics_interpolation()
		comp["facing_yaw"] = facing_yaw_deg
		comp["stuck_ticks"] = 0
		comp["settled"] = true
		comp["settle_anchor"] = anchor
		comp["last_pos"] = chosen
		comp["still_ticks"] = 0
		if cactor != null:
			cactor.set_facing_yaw_deg(facing_yaw_deg)
			cactor.set_motion_state("idle", Vector3.ZERO)
		placed.append(chosen)


func _align_camera_behind_player(instant: bool = false) -> void:
	var target_behind: float = _last_facing_yaw_deg + 180.0
	var delta: float = wrapf(target_behind - _cam_yaw_deg, -180.0, 180.0)
	_cam_yaw_target = _cam_yaw_deg + delta
	if instant:
		_cam_yaw_deg = _cam_yaw_target
		_cam_yaw_vel = 0.0


func _spot_id_for_keycode(kc: Key) -> String:
	match kc:
		KEY_1: return "1"
		KEY_2: return "2"
		KEY_3: return "3"
		KEY_4: return "4"
		KEY_5: return "5"
		KEY_6: return "6"
		KEY_7: return "7"
		KEY_8: return "8"
		KEY_9: return "9"
		KEY_0: return "0"
		_: return "1"


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return

	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc: Key = (event as InputEventKey).keycode
		if kc == KEY_H or kc == KEY_ESCAPE:
			super._unhandled_input(event)
			return
		if _input_locked:
			return
		match kc:
			KEY_V:
				toggle_camera_mode()
				var vp_v: Viewport = get_viewport()
				if vp_v != null:
					vp_v.set_input_as_handled()
				return
			KEY_Q:
				_cam_yaw_target -= 45.0
				var vp_q: Viewport = get_viewport()
				if vp_q != null:
					vp_q.set_input_as_handled()
				return
			KEY_R:
				_cam_yaw_target += 45.0
				var vp_r: Viewport = get_viewport()
				if vp_r != null:
					vp_r.set_input_as_handled()
				return
			KEY_C:
				_align_camera_behind_player(false)
				var vp_c: Viewport = get_viewport()
				if vp_c != null:
					vp_c.set_input_as_handled()
				return
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0:
				var spot_id: String = _spot_id_for_keycode(kc)
				if _in_isolated_hall:
					exterior_teleport_requested.emit(spot_id)
				else:
					teleport_to_spot(spot_id)
				var vp_s: Viewport = get_viewport()
				if vp_s != null:
					vp_s.set_input_as_handled()
				return
			KEY_T:
				_user_tilt_shift_pref = not _user_tilt_shift_pref
				_sync_camera_dof_and_tilt_shift()
				if _ui_hud != null and _ui_hud.has_method("show_toast"):
					var ts_txt: String = "已开启" if _user_tilt_shift_pref else "已关闭"
					if _camera_mode == "free_3d":
						ts_txt = "自由视角全屏清晰"
					_ui_hud.call("show_toast", "移轴边缘景深：%s" % ts_txt, 2.2)
				var vp_t: Viewport = get_viewport()
				if vp_t != null:
					vp_t.set_input_as_handled()
				return
		# KEY_E (Interact), KEY_B (Bag) fall through cleanly to R26.
		super._unhandled_input(event)
		return

	if _input_locked:
		return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_rmb_dragging = mb.pressed
			return
		var slot: Dictionary = _get_active_cam_slot()
		var z_min: float = float(slot.get("zoom_min", 4.5))
		var z_max: float = float(slot.get("zoom_max", 28.0))
		var zoom_step: float = 1.0 if _camera_mode == "overhead" else 0.65
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_cam_dist = clampf(_cam_dist - zoom_step, z_min, z_max)
			_save_current_slot_user_state()
			return
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_cam_dist = clampf(_cam_dist + zoom_step, z_min, z_max)
			_save_current_slot_user_state()
			return
	elif event is InputEventMouseMotion:
		if _mouse_captured or _rmb_dragging:
			var mm: InputEventMouseMotion = event as InputEventMouseMotion
			var slot_m: Dictionary = _get_active_cam_slot()
			var p_min: float = float(slot_m.get("pitch_min", -45.0))
			var p_max: float = float(slot_m.get("pitch_max", 22.0))
			_cam_yaw_target -= mm.relative.x * 0.24
			_cam_pitch_deg = clampf(_cam_pitch_deg - mm.relative.y * 0.16, p_min, p_max)
			_save_current_slot_user_state()
		# CRITICAL: Never call super on MouseMotion so R26's -6.0 deg pitch ceiling never runs!
		return

	super._unhandled_input(event)


func _process(dt: float) -> void:
	if not _active or player_body == null:
		return
	var step_dt: float = clampf(dt, 0.001, 0.05)

	if not _input_locked and _scripted_enabled:
		var q_down: bool = bool(_scripted_keys.get("Q", false))
		var r_down: bool = bool(_scripted_keys.get("R", false))
		if q_down:
			_cam_yaw_target -= 85.0 * step_dt
		if r_down:
			_cam_yaw_target += 85.0 * step_dt

	var diff: float = _cam_yaw_target - _cam_yaw_deg
	var rmb_active: bool = _rmb_dragging or _mouse_captured
	if rmb_active:
		var max_spd: float = 360.0
		var max_accel: float = 2400.0
		var desired_vel: float = clampf(diff * 10.0, -max_spd, max_spd)
		if absf(diff) < 0.03 and absf(_cam_yaw_vel) < 0.5:
			_cam_yaw_deg = _cam_yaw_target
			_cam_yaw_vel = 0.0
		else:
			_cam_yaw_vel = move_toward(_cam_yaw_vel, desired_vel, max_accel * step_dt)
			var next_yaw: float = _cam_yaw_deg + _cam_yaw_vel * step_dt
			if (diff > 0.0 and next_yaw > _cam_yaw_target) or (diff < 0.0 and next_yaw < _cam_yaw_target):
				_cam_yaw_deg = _cam_yaw_target
				_cam_yaw_vel = 0.0
			else:
				_cam_yaw_deg = next_yaw
	else:
		var desired_v: float = clampf(diff * 5.0, -66.0, 66.0)
		_cam_yaw_vel = lerpf(_cam_yaw_vel, desired_v, 1.0 - exp(-10.5 * step_dt))
		if absf(diff) < 0.04 and absf(_cam_yaw_vel) < 0.4:
			_cam_yaw_deg = _cam_yaw_target
			_cam_yaw_vel = 0.0
		else:
			_cam_yaw_deg += _cam_yaw_vel * step_dt

	_update_camera_transform(dt, false)


func _get_active_pivot_y(pitch_deg: float) -> float:
	if _camera_mode == "overhead":
		return EXTERIOR_PIVOT_Y
	var up_t: float = clampf(pitch_deg / 22.0, 0.0, 1.0)
	return lerpf(1.15, 1.38, up_t)


func _probe_camera_spring_arm() -> void:
	if player_body == null:
		return

	# Overhead diorama mode must NEVER collide with roofs or outer walls so camera never snaps into player.
	if _camera_mode == "overhead":
		_cam_target_dist = _cam_dist
		return

	var ppos: Vector3 = player_body.global_position
	var pivot_y: float = _cam_smooth_y if _has_cam_smooth else (ppos.y + _get_active_pivot_y(_cam_pitch_deg))
	var target_pt: Vector3 = Vector3(ppos.x, pivot_y, ppos.z)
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
			for comp in companions:
				var cb: CharacterBody3D = comp.get("body", null) as CharacterBody3D
				if cb != null:
					excl.append(cb.get_rid())
			for er: RID in _camera_exclude_rids:
				excl.append(er)

			# 1. Sphere sweep against camera walls & solid walls/ceilings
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

			# 2. Raycast verification against structural walls/ceilings (LAYER_SOLID | LAYER_CAMERA_WALL)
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

			# 3. Floor slab & terrain protection when tilting camera UPWARD (+pitch -> back_dir.y < 0)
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
	if _in_isolated_hall or (force_raw and dt >= 0.99):
		_interior_blend_raw = target_b
	else:
		_interior_blend_raw = move_toward(_interior_blend_raw, target_b, clampf(dt, 0.0, 0.1) / INTERIOR_BLEND_SEC)
	var tb: float = clampf(_interior_blend_raw, 0.0, 1.0)
	_interior_blend = tb * tb * (3.0 - 2.0 * tb)

	var slot: Dictionary = _get_active_cam_slot()
	var target_fov: float = float(slot.get("fov", 26.0))
	var target_sprite_b: float = 0.0 if _camera_mode == "overhead" else 1.0

	var c_dt: float = clampf(dt, 0.0, 0.05)
	if force_raw:
		_cam_smooth_dist = _cam_target_dist
		_mode_blend_active = false
		_mode_blend_t = 1.0
		_visual_fov = target_fov
		_visual_pitch = _cam_pitch_deg
		_visual_dist = _cam_target_dist
		_sprite_comp_blend = target_sprite_b
	else:
		var d_rate: float = 12.0 if _cam_target_dist < _cam_smooth_dist else 6.0
		_cam_smooth_dist = lerpf(_cam_smooth_dist, _cam_target_dist, 1.0 - exp(-d_rate * c_dt))
		if _mode_blend_active:
			_mode_blend_t = minf(1.0, _mode_blend_t + c_dt / MODE_BLEND_SEC)
			var ms: float = _mode_blend_t * _mode_blend_t * (3.0 - 2.0 * _mode_blend_t)
			_visual_fov = lerpf(_blend_from_fov, target_fov, ms)
			_visual_pitch = lerpf(_blend_from_pitch, _cam_pitch_deg, ms)
			_visual_dist = lerpf(_blend_from_dist, _cam_smooth_dist, ms)
			_sprite_comp_blend = lerpf(_blend_from_sprite, target_sprite_b, ms)
			if _mode_blend_t >= 1.0:
				_mode_blend_active = false
		else:
			_visual_fov = target_fov
			_visual_pitch = lerpf(_visual_pitch, _cam_pitch_deg, 1.0 - exp(-28.0 * c_dt))
			_visual_dist = _cam_smooth_dist
			_sprite_comp_blend = target_sprite_b

	_effective_fov = _visual_fov
	_effective_pitch = _visual_pitch
	_effective_dist = _visual_dist

	var body_origin: Vector3 = player_body.global_position if force_raw else player_body.get_global_transform_interpolated().origin
	var pivot_off: float = _get_active_pivot_y(_effective_pitch)
	var raw_y: float = body_origin.y + pivot_off
	if force_raw or not _has_cam_smooth or absf(raw_y - _cam_smooth_y) > 4.0:
		_cam_smooth_y = raw_y
		_has_cam_smooth = true
	else:
		var y_rate: float = 24.0 if _riding_elevator else 18.0
		_cam_smooth_y = lerpf(_cam_smooth_y, raw_y, 1.0 - exp(-y_rate * c_dt))

	var target_pt: Vector3 = Vector3(body_origin.x, _cam_smooth_y, body_origin.z)
	_camera_pivot.global_position = target_pt

	var yaw_r: float = deg_to_rad(_cam_yaw_deg)
	var pitch_r: float = deg_to_rad(_effective_pitch)
	var back_dir: Vector3 = Vector3(sin(yaw_r) * cos(pitch_r), -sin(pitch_r), cos(yaw_r) * cos(pitch_r)).normalized()
	var cam_pos: Vector3 = target_pt + back_dir * _effective_dist

	player_cam.near = R31_INT_CAM_NEAR if in_int_now else R30_CAM_NEAR
	player_cam.far = R30_CAM_FAR
	player_cam.fov = _effective_fov
	player_cam.global_position = cam_pos
	player_cam.look_at(target_pt, Vector3.UP)

	# Gentle HD-2D height compensation in overhead mode so Mip-0 characters stay tall & non-squashed at -42 deg
	var s_xz: float = lerpf(1.04, 1.0, _sprite_comp_blend)
	var s_y: float = lerpf(1.18, 1.0, _sprite_comp_blend)
	var actor_scale: Vector3 = Vector3(s_xz, s_y, s_xz)
	if aren_actor != null:
		aren_actor.scale = actor_scale
	for comp in companions:
		var ca: R25HD2DSpriteActor = comp.get("actor", null) as R25HD2DSpriteActor
		if ca != null:
			ca.scale = actor_scale

	if _cam_attrs != null and _camera_mode == "overhead":
		_cam_attrs.dof_blur_near_distance = maxf(2.0, _effective_dist - 7.5)

	if _lighting_rig != null:
		if _lighting_rig.has_method("sync_sky_camera_dir"):
			_lighting_rig.call("sync_sky_camera_dir", cam_pos, target_pt)
		if _lighting_rig.has_method("set_indoor_blend"):
			_lighting_rig.call("set_indoor_blend", _interior_blend)


func _compute_ideal_cam_pos(anchor_pos: Vector3, dist_m: float) -> Vector3:
	var yaw_r: float = deg_to_rad(_cam_yaw_deg)
	var pitch_r: float = deg_to_rad(_cam_pitch_deg)
	var back_dir: Vector3 = Vector3(sin(yaw_r) * cos(pitch_r), -sin(pitch_r), cos(yaw_r) * cos(pitch_r)).normalized()
	return anchor_pos + Vector3(0.0, _get_active_pivot_y(_cam_pitch_deg), 0.0) + back_dir * dist_m


func _step_player_movement(dt: float) -> void:
	var wish_dir: Vector3 = Vector3.ZERO
	var sprinting: bool = false
	var jump_pressed: bool = false

	if _scripted_enabled:
		sprinting = bool(_scripted_keys.get("Shift", false))
		jump_pressed = bool(_scripted_keys.get("Space", false))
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
		var mx: float = (1.0 if (Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) else 0.0) - (1.0 if (Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)) else 0.0)
		var mz: float = (1.0 if (Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) else 0.0) - (1.0 if (Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)) else 0.0)
		var inp: Vector2 = Vector2(mx, mz)
		if inp.length_squared() > 1.0:
			inp = inp.normalized()
		wish_dir = Basis(Vector3.UP, deg_to_rad(_cam_yaw_deg)) * Vector3(inp.x, 0.0, inp.y)
		wish_dir.y = 0.0
		sprinting = Input.is_key_pressed(KEY_SHIFT)
		jump_pressed = Input.is_key_pressed(KEY_SPACE)

	if wish_dir.length_squared() > 0.001:
		wish_dir = wish_dir.normalized()
		var target_yaw: float = rad_to_deg(atan2(wish_dir.x, wish_dir.z))
		_last_facing_yaw_deg = _lerp_angle_deg(_last_facing_yaw_deg, target_yaw, minf(1.0, dt * 16.0))
		if aren_actor != null:
			aren_actor.set_facing_dir(wish_dir)

	var max_sprint: float = 8.6 if _is_interior_space() else R30_SPRINT_SPEED
	var spd: float = _scripted_speed_override if (_scripted_enabled and _scripted_speed_override > 0.0) else (max_sprint if sprinting else WALK_SPEED)
	var target_vx: float = wish_dir.x * spd
	var target_vz: float = wish_dir.z * spd
	var cur_h: Vector2 = Vector2(player_body.velocity.x, player_body.velocity.z)
	var tgt_h: Vector2 = Vector2(target_vx, target_vz)
	var rate: float = MOVE_ACCEL if tgt_h.length_squared() > 0.01 else MOVE_DECEL
	var next_h: Vector2 = cur_h.move_toward(tgt_h, rate * dt)
	player_body.velocity.x = next_h.x
	player_body.velocity.z = next_h.y

	if player_body.is_on_floor():
		player_body.velocity.y = JUMP_SPEED if jump_pressed else 0.0
	else:
		player_body.velocity.y -= GRAVITY * dt

	var before_pos: Vector3 = player_body.global_position
	_move_body_with_step_up(player_body, dt)

	# CRITICAL: Isolated building pockets live at Y = -120.0 (B1 down to -124.2m),
	# so fall-safety triggers at Y < -145.0 inside halls, and Y < -12.0 outdoors.
	var fall_limit_y: float = R31_INT_FALL_LIMIT_Y if _in_isolated_hall else R31_EXT_FALL_LIMIT_Y
	if player_body.global_position.y < fall_limit_y:
		if _in_isolated_hall:
			exterior_teleport_requested.emit("1")
		else:
			teleport_to_spot("1")
		return

	var moved_step: float = player_body.global_position.distance_to(before_pos)
	var prev_crumb: Vector3 = _breadcrumbs[0] if not _breadcrumbs.is_empty() else player_body.global_position
	if _breadcrumbs.is_empty() or player_body.global_position.distance_to(prev_crumb) >= TRAIL_STEP_M:
		_breadcrumbs.push_front(player_body.global_position)
		if _breadcrumbs.size() > TRAIL_MAX_PTS:
			_breadcrumbs.pop_back()

	var actual_hspd: float = Vector2(player_body.global_position.x - before_pos.x, player_body.global_position.z - before_pos.z).length() / maxf(dt, 0.001)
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
		elif hspd > WALK_SPEED + 0.9:
			aren_actor.set_motion_state("sprint", anim_vel)
		elif hspd > 0.35:
			aren_actor.set_motion_state("walk", anim_vel)
		else:
			aren_actor.set_motion_state("idle", Vector3.ZERO)
