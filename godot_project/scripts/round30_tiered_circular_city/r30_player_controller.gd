extends R29PlayerController
class_name R30PlayerController

## Round 30 Concentric 4-Tier Mountain Capital Playable Party & Camera Controller.
## - Extends R29PlayerController (and R26PlayerController) for full R26InteractionManager compatibility.
## - Upgrades exterior camera to crisp medium-telephoto:
##     EXTERIOR_FOV = 38.0 deg, EXTERIOR_DEFAULT_DIST = 9.8m, EXTERIOR_DEFAULT_PITCH = -21.0 deg,
##     scroll zoom 5.5m..17.5m -> characters appear ~40% larger with sharp Mip-0 faces.
## - Preserves near = 0.45m, far = 1350.0m, safe_margin = 0.04m, and generous interior framing
##   (dist 8.0..15.0m, fov 40..52 deg) for all 7 massive 18x14m ~ 24x18m flagship halls.
## - Loads KEY_1..KEY_9, KEY_0 quick teleports from res://data/round30/r30_city_contract.json.

const R30_CONTRACT_PATH := "res://data/round30/r30_city_contract.json"
const R30_EXTERIOR_FOV := 38.0
const R30_EXTERIOR_DEFAULT_DIST := 9.8
const R30_EXTERIOR_DEFAULT_PITCH := -21.0
const R30_MIN_ZOOM_DIST := 5.5
const R30_MAX_ZOOM_DIST := 17.5
const R30_SPRINT_SPEED := 11.4
const R30_CAM_NEAR := 0.45
const R30_CAM_FAR := 1350.0

var _r30_ext_fov: float = R30_EXTERIOR_FOV
var _r30_ext_dist: float = R30_EXTERIOR_DEFAULT_DIST
var _r30_ext_pitch: float = R30_EXTERIOR_DEFAULT_PITCH
var _r30_zoom_min: float = R30_MIN_ZOOM_DIST
var _r30_zoom_max: float = R30_MAX_ZOOM_DIST


func _parse_contract(contract: Dictionary) -> void:
	var use_contract: Dictionary = contract
	if use_contract.is_empty():
		var abs_p := ProjectSettings.globalize_path(R30_CONTRACT_PATH)
		var raw := ""
		if FileAccess.file_exists(abs_p):
			raw = FileAccess.get_file_as_string(abs_p)
		elif FileAccess.file_exists(R30_CONTRACT_PATH):
			raw = FileAccess.get_file_as_string(R30_CONTRACT_PATH)
		if not raw.is_empty():
			var parsed: Variant = JSON.parse_string(raw)
			if parsed is Dictionary:
				use_contract = parsed as Dictionary

	var cam_defs := use_contract.get("camera_defaults", {}) as Dictionary
	_r30_ext_fov = clampf(float(cam_defs.get("exterior_fov", R30_EXTERIOR_FOV)), 32.0, 54.0)
	_r30_ext_dist = clampf(float(cam_defs.get("exterior_dist", R30_EXTERIOR_DEFAULT_DIST)), 5.5, 17.5)
	_r30_ext_pitch = clampf(float(cam_defs.get("exterior_pitch_deg", R30_EXTERIOR_DEFAULT_PITCH)), -38.0, -8.0)
	_r30_zoom_min = clampf(float(cam_defs.get("zoom_min", R30_MIN_ZOOM_DIST)), 4.0, 9.0)
	_r30_zoom_max = clampf(float(cam_defs.get("zoom_max", R30_MAX_ZOOM_DIST)), 12.0, 22.0)

	super._parse_contract(use_contract)

	var r30_fallbacks := {
		"1": {"label": "+18m 中央风铃喷泉大广场", "pos": Vector3(0.0, 18.0, 44.5), "yaw": 0.0, "cam_yaw": 0.0},
		"2": {"label": "+24m 顶冠大圣堂与巨风车", "pos": Vector3(0.0, 24.0, 12.0), "yaw": 180.0, "cam_yaw": 0.0},
		"3": {"label": "+18m 冒险者总行会与图书馆门前", "pos": Vector3(35.5, 18.0, 26.5), "yaw": 45.0, "cam_yaw": -45.0},
		"4": {"label": "+18m 镇长莫里斯议事官邸门前", "pos": Vector3(-35.5, 18.0, 23.0), "yaw": -45.0, "cam_yaw": 45.0},
		"5": {"label": "+9m 晨风双层大酒馆门前", "pos": Vector3(-59.0, 9.0, 28.5), "yaw": -115.0, "cam_yaw": 65.0},
		"6": {"label": "+9m 米娅蜂蜜面包工坊门前", "pos": Vector3(11.5, 9.0, 66.5), "yaw": 0.0, "cam_yaw": 180.0},
		"7": {"label": "+9m 霍克重型锻造厂门前", "pos": Vector3(-63.0, 9.0, -21.0), "yaw": -72.0, "cam_yaw": 108.0},
		"8": {"label": "+9m 星露炼金奇珍馆与东演武场", "pos": Vector3(65.0, 9.0, 17.0), "yaw": 75.0, "cam_yaw": -105.0},
		"9": {"label": "0m 半月海湾码头与大水车鱼市", "pos": Vector3(38.0, 0.0, 92.0), "yaw": 60.0, "cam_yaw": -20.0},
		"0": {"label": "0m 瀑布海湾全景眺望台", "pos": Vector3(-12.0, 0.0, 102.0), "yaw": 180.0, "cam_yaw": 0.0},
	}
	if use_contract.is_empty():
		_teleport_spots = r30_fallbacks
		_default_spawn = {"pos": Vector3(0.0, 18.0, 44.5), "yaw": 180.0, "cam_yaw": 0.0}
	else:
		for k in r30_fallbacks.keys():
			if not _teleport_spots.has(k):
				_teleport_spots[k] = r30_fallbacks[k]
		if _default_spawn.is_empty():
			_default_spawn = {"pos": Vector3(0.0, 18.0, 44.5), "yaw": 180.0, "cam_yaw": 0.0}


func _spawn_party() -> void:
	super._spawn_party()
	if player_body != null:
		player_body.safe_margin = 0.04
	_cam_dist = _r30_ext_dist
	_cam_pitch_deg = _r30_ext_pitch
	if player_cam != null:
		player_cam.near = R30_CAM_NEAR
		player_cam.far = R30_CAM_FAR
		player_cam.fov = _r30_ext_fov
	var spawn_pos := _default_spawn.get("pos", Vector3(0.0, 18.0, 44.5)) as Vector3
	var spawn_yaw := float(_default_spawn.get("yaw", 180.0))
	var spawn_cam_yaw := float(_default_spawn.get("cam_yaw", 0.0))
	snap_player_and_camera(spawn_pos, spawn_yaw, spawn_cam_yaw, _r30_ext_pitch, _r30_ext_dist)


func set_active_interior_state(state: Dictionary) -> void:
	if state.is_empty() or not bool(state.get("in_seamless_interior", false)):
		_in_interior = false
		_interior_building_id = ""
		_interior_floor_idx = -1
		_interior_room_title = str(state.get("room_title", ""))
		return
	_in_interior = true
	_interior_building_id = str(state.get("building_id", "building"))
	_interior_floor_idx = int(state.get("floor_idx", 0))
	_interior_room_title = str(state.get("room_title", _interior_building_id))
	_interior_rec_dist = clampf(float(state.get("recommended_cam_dist", 12.2)), 8.0, 15.0)
	_interior_rec_pitch = clampf(float(state.get("recommended_cam_pitch", -22.0)), -34.0, -10.0)
	_interior_rec_fov = clampf(float(state.get("recommended_cam_fov", 44.0)), 40.0, 52.0)


func teleport_to_spot(spot_id: String) -> void:
	if not _teleport_spots.has(spot_id):
		return
	var sp := _teleport_spots[spot_id] as Dictionary
	var pos := sp["pos"] as Vector3
	var yaw := float(sp["yaw"])
	var cyaw := float(sp["cam_yaw"])
	_riding_elevator = false
	snap_player_and_camera(pos, yaw, cyaw, _r30_ext_pitch, _cam_dist)
	landmark_teleported.emit(spot_id, str(sp["label"]))
	if _ui_hud != null and _ui_hud.has_method("show_toast"):
		_ui_hud.call("show_toast", "已前往：%s" % str(sp["label"]), 2.0)


func snap_player_and_camera(
	world_pos: Vector3,
	player_yaw_deg: float,
	cam_yaw_deg: float,
	cam_pitch_deg: float = R30_EXTERIOR_DEFAULT_PITCH,
	cam_dist: float = R30_EXTERIOR_DEFAULT_DIST
) -> void:
	_instant_spring_snap = true
	super.snap_player_and_camera(world_pos, player_yaw_deg, cam_yaw_deg, cam_pitch_deg, cam_dist)
	_instant_spring_snap = true
	_cam_dist = clampf(cam_dist, _r30_zoom_min, _r30_zoom_max)
	_cam_target_dist = _cam_dist
	_probe_camera_spring_arm()
	_cam_smooth_dist = _cam_target_dist
	_has_cam_smooth = true
	_instant_spring_snap = false
	_update_camera_transform(1.0, true)
	if player_cam != null:
		player_cam.near = R30_CAM_NEAR
		player_cam.far = R30_CAM_FAR


func _unhandled_input(event: InputEvent) -> void:
	if _active and not _input_locked:
		if event is InputEventKey and event.pressed and not event.echo:
			var kc := (event as InputEventKey).keycode
			match kc:
				KEY_1:
					teleport_to_spot("1")
					return
				KEY_2:
					teleport_to_spot("2")
					return
				KEY_3:
					teleport_to_spot("3")
					return
				KEY_4:
					teleport_to_spot("4")
					return
				KEY_5:
					teleport_to_spot("5")
					return
				KEY_6:
					teleport_to_spot("6")
					return
				KEY_7:
					teleport_to_spot("7")
					return
				KEY_8:
					teleport_to_spot("8")
					return
				KEY_9:
					teleport_to_spot("9")
					return
				KEY_0:
					teleport_to_spot("0")
					return
		elif event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
				_cam_dist = clampf(_cam_dist - 0.65, _r30_zoom_min, _r30_zoom_max)
				return
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
				_cam_dist = clampf(_cam_dist + 0.65, _r30_zoom_min, _r30_zoom_max)
				return
	super._unhandled_input(event)


func _update_camera_transform(dt: float, force_raw: bool = false) -> void:
	if player_body == null or player_cam == null or _camera_pivot == null:
		return

	var target_b := 1.0 if _in_interior else 0.0
	if force_raw and dt >= 0.99:
		_interior_blend_raw = target_b
	else:
		_interior_blend_raw = move_toward(_interior_blend_raw, target_b, clampf(dt, 0.0, 0.1) / INTERIOR_BLEND_SEC)
	var t := clampf(_interior_blend_raw, 0.0, 1.0)
	_interior_blend = t * t * (3.0 - 2.0 * t)

	var body_origin := player_body.global_position if force_raw else player_body.get_global_transform_interpolated().origin
	var pivot_off := lerpf(EXTERIOR_PIVOT_Y, INTERIOR_PIVOT_Y, _interior_blend)
	var raw_y := body_origin.y + pivot_off
	if force_raw or not _has_cam_smooth or absf(raw_y - _cam_smooth_y) > 4.0:
		_cam_smooth_y = raw_y
		_has_cam_smooth = true
	else:
		var y_rate := 24.0 if _riding_elevator else 18.0
		_cam_smooth_y = lerpf(_cam_smooth_y, raw_y, 1.0 - exp(-y_rate * clampf(dt, 0.0, 0.05)))

	var target_pt := Vector3(body_origin.x, _cam_smooth_y, body_origin.z)
	_camera_pivot.global_position = target_pt

	if force_raw:
		_cam_smooth_dist = _cam_target_dist
	else:
		var c_dt := clampf(dt, 0.0, 0.05)
		var rate := 9.5 if _cam_target_dist < _cam_smooth_dist else 5.0
		_cam_smooth_dist = lerpf(_cam_smooth_dist, _cam_target_dist, 1.0 - exp(-rate * c_dt))

	_effective_dist = lerpf(_cam_smooth_dist, _interior_rec_dist, _interior_blend)
	_effective_pitch = lerpf(_cam_pitch_deg, _interior_rec_pitch, _interior_blend)
	_effective_fov = lerpf(_r30_ext_fov, _interior_rec_fov, _interior_blend)

	var yaw_r := deg_to_rad(_cam_yaw_deg)
	var pitch_r := deg_to_rad(_effective_pitch)
	var back_dir := Vector3(sin(yaw_r) * cos(pitch_r), -sin(pitch_r), cos(yaw_r) * cos(pitch_r)).normalized()
	var cam_pos := target_pt + back_dir * _effective_dist

	player_cam.near = R30_CAM_NEAR
	player_cam.far = R30_CAM_FAR
	player_cam.fov = _effective_fov
	player_cam.global_position = cam_pos
	player_cam.look_at(target_pt, Vector3.UP)

	if _lighting_rig != null:
		if _lighting_rig.has_method("sync_sky_camera_dir"):
			_lighting_rig.call("sync_sky_camera_dir", cam_pos, target_pt)
		if _lighting_rig.has_method("set_indoor_blend"):
			_lighting_rig.call("set_indoor_blend", _interior_blend)


func _step_player_movement(dt: float) -> void:
	var wish_dir := Vector3.ZERO
	var sprinting := false
	var jump_pressed := false

	if _scripted_enabled:
		sprinting = bool(_scripted_keys.get("Shift", false))
		jump_pressed = bool(_scripted_keys.get("Space", false))
		if _scripted_use_world_dir:
			wish_dir = _scripted_world_dir
		else:
			var mx := (1.0 if bool(_scripted_keys.get("D", false)) else 0.0) - (1.0 if bool(_scripted_keys.get("A", false)) else 0.0)
			var mz := (1.0 if bool(_scripted_keys.get("S", false)) else 0.0) - (1.0 if bool(_scripted_keys.get("W", false)) else 0.0)
			var inp := Vector2(mx, mz)
			if inp.length_squared() > 1.0:
				inp = inp.normalized()
			wish_dir = Basis(Vector3.UP, deg_to_rad(_cam_yaw_deg)) * Vector3(inp.x, 0.0, inp.y)
			wish_dir.y = 0.0
	else:
		var mx := (1.0 if (Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) else 0.0) - (1.0 if (Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)) else 0.0)
		var mz := (1.0 if (Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) else 0.0) - (1.0 if (Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)) else 0.0)
		var inp := Vector2(mx, mz)
		if inp.length_squared() > 1.0:
			inp = inp.normalized()
		wish_dir = Basis(Vector3.UP, deg_to_rad(_cam_yaw_deg)) * Vector3(inp.x, 0.0, inp.y)
		wish_dir.y = 0.0
		sprinting = Input.is_key_pressed(KEY_SHIFT)
		jump_pressed = Input.is_key_pressed(KEY_SPACE)

	if wish_dir.length_squared() > 0.001:
		wish_dir = wish_dir.normalized()
		var target_yaw := rad_to_deg(atan2(wish_dir.x, wish_dir.z))
		_last_facing_yaw_deg = _lerp_angle_deg(_last_facing_yaw_deg, target_yaw, minf(1.0, dt * 16.0))
		if aren_actor != null:
			aren_actor.set_facing_dir(wish_dir)

	var max_sprint := 8.6 if _in_interior else R30_SPRINT_SPEED
	var spd := (_scripted_speed_override if (_scripted_enabled and _scripted_speed_override > 0.0) else (max_sprint if sprinting else WALK_SPEED))
	var target_vx := wish_dir.x * spd
	var target_vz := wish_dir.z * spd
	var cur_h := Vector2(player_body.velocity.x, player_body.velocity.z)
	var tgt_h := Vector2(target_vx, target_vz)
	var rate := MOVE_ACCEL if tgt_h.length_squared() > 0.01 else MOVE_DECEL
	var next_h := cur_h.move_toward(tgt_h, rate * dt)
	player_body.velocity.x = next_h.x
	player_body.velocity.z = next_h.y

	if player_body.is_on_floor():
		player_body.velocity.y = JUMP_SPEED if jump_pressed else 0.0
	else:
		player_body.velocity.y -= GRAVITY * dt

	var before_pos := player_body.global_position
	_move_body_with_step_up(player_body, dt)

	if player_body.global_position.y < -12.0:
		teleport_to_spot("1")
		return

	var moved_step := player_body.global_position.distance_to(before_pos)
	var prev_crumb := _breadcrumbs[0] if not _breadcrumbs.is_empty() else player_body.global_position
	if _breadcrumbs.is_empty() or player_body.global_position.distance_to(prev_crumb) >= TRAIL_STEP_M:
		_breadcrumbs.push_front(player_body.global_position)
		if _breadcrumbs.size() > TRAIL_MAX_PTS:
			_breadcrumbs.pop_back()

	var actual_hspd := Vector2(player_body.global_position.x - before_pos.x, player_body.global_position.z - before_pos.z).length() / maxf(dt, 0.001)
	var want_moving := wish_dir.length_squared() > 0.001 and actual_hspd > 0.35
	if want_moving:
		_player_was_moving = true
		_player_idle_anchor = player_body.global_position
	elif _player_was_moving and moved_step < 0.005:
		_player_was_moving = false
		_player_idle_anchor = player_body.global_position

	if aren_actor != null:
		var anim_vel := Vector3(
			(player_body.global_position.x - before_pos.x) / maxf(dt, 0.001),
			player_body.velocity.y,
			(player_body.global_position.z - before_pos.z) / maxf(dt, 0.001)
		)
		var hspd := Vector2(anim_vel.x, anim_vel.z).length()
		if not player_body.is_on_floor():
			aren_actor.set_motion_state("jump", anim_vel)
		elif hspd > WALK_SPEED + 0.9:
			aren_actor.set_motion_state("sprint", anim_vel)
		elif hspd > 0.35:
			aren_actor.set_motion_state("walk", anim_vel)
		else:
			aren_actor.set_motion_state("idle", Vector3.ZERO)
