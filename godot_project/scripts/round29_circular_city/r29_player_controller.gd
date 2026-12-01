extends R26PlayerController
class_name R29PlayerController

## Round 29 Circular High-Craft Windbell Town Playable Party & Camera Controller.
## - Extends R26PlayerController so R26InteractionManager type checks pass seamlessly.
## - Generic set_active_interior_state(state: Dictionary) works across ALL 10 enterable buildings.
## - Tightens player_body.safe_margin = 0.04 and tunes camera clip (near = 0.45, far = 1200.0).
## - Refines exterior spring arm with multi-depth LAYER_SOLID thick-wall pullback (no wall clip, no jumps).
## - Loads KEY_1..KEY_9, KEY_0 quick teleports from res://data/round29/r29_city_contract.json.
## - Keeps companions clear of walls/doorframes/furniture via _is_capsule_clear fallback to player position.

const R29_CONTRACT_PATH := "res://data/round29/r29_city_contract.json"
const R29_SPRINT_SPEED := 10.8
const R29_CAM_NEAR := 0.45
const R29_CAM_FAR := 1200.0

var _instant_spring_snap: bool = false


func _parse_contract(contract: Dictionary) -> void:
	var use_contract := contract
	if use_contract.is_empty():
		var abs_p := ProjectSettings.globalize_path(R29_CONTRACT_PATH)
		var raw := ""
		if FileAccess.file_exists(abs_p):
			raw = FileAccess.get_file_as_string(abs_p)
		elif FileAccess.file_exists(R29_CONTRACT_PATH):
			raw = FileAccess.get_file_as_string(R29_CONTRACT_PATH)
		if not raw.is_empty():
			var parsed: Variant = JSON.parse_string(raw)
			if parsed is Dictionary:
				use_contract = parsed as Dictionary

	super._parse_contract(use_contract)

	var fallbacks := {
		"1": {"label": "中央风铃圆形广场", "pos": Vector3(0.0, 0.0, 11.5), "yaw": 180.0, "cam_yaw": 0.0},
		"2": {"label": "晨风老酒馆门前 (西南内环)", "pos": Vector3(-17.5, 0.0, 15.5), "yaw": -135.0, "cam_yaw": 45.0},
		"3": {"label": "米娅蜂蜜面包坊门前 (东南内环)", "pos": Vector3(18.5, 0.0, 16.0), "yaw": 135.0, "cam_yaw": -45.0},
		"4": {"label": "霍克锻造工坊门前 (西内环)", "pos": Vector3(-27.5, 0.0, -1.6), "yaw": -90.0, "cam_yaw": 90.0},
		"5": {"label": "晨风冒险者行会门前 (东内环)", "pos": Vector3(27.5, 0.0, -1.6), "yaw": 90.0, "cam_yaw": -90.0},
		"6": {"label": "星露炼金与风铃工坊 (北内环)", "pos": Vector3(-18.5, 0.0, -16.5), "yaw": -45.0, "cam_yaw": 135.0},
		"7": {"label": "主角艾伦的家与西花园", "pos": Vector3(-39.5, 0.0, 13.0), "yaw": -108.0, "cam_yaw": 72.0},
		"8": {"label": "北半月高台·圣堂与镇长官邸", "pos": Vector3(0.0, 3.6, -45.0), "yaw": 180.0, "cam_yaw": 0.0},
		"9": {"label": "南半月翡翠海湾与海港商行", "pos": Vector3(8.0, -2.4, 46.5), "yaw": 160.0, "cam_yaw": -15.0},
		"0": {"label": "东外环演武圆场与高台风车", "pos": Vector3(43.0, 0.0, 16.0), "yaw": 90.0, "cam_yaw": -60.0},
	}
	for k in fallbacks.keys():
		if not _teleport_spots.has(k) or use_contract.is_empty():
			_teleport_spots[k] = fallbacks[k]
	if use_contract.is_empty():
		_default_spawn = {"pos": Vector3(0.0, 0.0, 11.5), "yaw": 180.0, "cam_yaw": 0.0}


func _configure_body(body: CharacterBody3D) -> void:
	super._configure_body(body)
	body.safe_margin = 0.04


func _spawn_party() -> void:
	super._spawn_party()
	if player_body != null:
		player_body.safe_margin = 0.04
	if player_cam != null:
		player_cam.near = R29_CAM_NEAR
		player_cam.far = R29_CAM_FAR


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
	_interior_rec_dist = clampf(float(state.get("recommended_cam_dist", 8.0)), 5.0, 12.5)
	_interior_rec_pitch = clampf(float(state.get("recommended_cam_pitch", -21.0)), -34.0, -10.0)
	_interior_rec_fov = clampf(float(state.get("recommended_cam_fov", 50.0)), 44.0, 58.0)


func set_seamless_interior_state(primary_state: Dictionary, secondary_state: Dictionary = {}) -> void:
	if bool(primary_state.get("in_seamless_interior", false)):
		set_active_interior_state(primary_state)
	elif bool(secondary_state.get("in_seamless_interior", false)):
		set_active_interior_state(secondary_state)
	else:
		var fallback_title := str(primary_state.get("room_title", secondary_state.get("room_title", "")))
		set_active_interior_state({"in_seamless_interior": false, "room_title": fallback_title})


func snap_player_and_camera(
	world_pos: Vector3,
	player_yaw_deg: float,
	cam_yaw_deg: float,
	cam_pitch_deg: float = EXTERIOR_DEFAULT_PITCH,
	cam_dist: float = EXTERIOR_DEFAULT_DIST
) -> void:
	_instant_spring_snap = true
	super.snap_player_and_camera(world_pos, player_yaw_deg, cam_yaw_deg, cam_pitch_deg, cam_dist)
	_probe_camera_spring_arm()
	_cam_smooth_dist = _cam_target_dist
	_has_cam_smooth = true
	_instant_spring_snap = false
	if player_cam != null:
		player_cam.near = R29_CAM_NEAR
		player_cam.far = R29_CAM_FAR


func _probe_camera_spring_arm() -> void:
	if player_body == null:
		return
	if _in_interior or _interior_blend > 0.08:
		_cam_target_dist = _cam_dist
		return
	var ppos := player_body.global_position
	var pivot_y := _cam_smooth_y if _has_cam_smooth else (ppos.y + EXTERIOR_PIVOT_Y)
	var target_pt := Vector3(ppos.x, pivot_y, ppos.z)
	var yaw_r := deg_to_rad(_cam_yaw_deg)
	var pitch_r := deg_to_rad(_cam_pitch_deg)
	var back_dir := Vector3(sin(yaw_r) * cos(pitch_r), -sin(pitch_r), cos(yaw_r) * cos(pitch_r)).normalized()
	var desired := _cam_dist

	if player_body.is_inside_tree():
		var world := player_body.get_world_3d()
		if world != null and world.direct_space_state != null:
			var space := world.direct_space_state
			var excl: Array[RID] = [player_body.get_rid()]
			for er in _camera_exclude_rids:
				excl.append(er)

			# 1. Explicit camera blocker walls (LAYER_CAMERA_WALL)
			_q_cam_sphere.radius = 0.24
			_q_cam_shape.shape = _q_cam_sphere
			_q_cam_shape.transform = Transform3D(Basis.IDENTITY, target_pt)
			_q_cam_shape.motion = back_dir * _cam_dist
			_q_cam_shape.collision_mask = LAYER_CAMERA_WALL
			_q_cam_shape.collide_with_areas = false
			_q_cam_shape.collide_with_bodies = true
			_q_cam_shape.exclude = excl
			var m_res := space.cast_motion(_q_cam_shape)
			if m_res.size() >= 2 and float(m_res[0]) < 0.999 and float(m_res[0]) > 0.12:
				var hit_d := float(m_res[0]) * _cam_dist
				desired = clampf(hit_d - 0.30, 2.2, desired)

			# 2. Thick solid building walls / curtain walls / cliffs (LAYER_SOLID >= 0.24m thick)
			var end_pt := target_pt + back_dir * desired
			var rq := PhysicsRayQueryParameters3D.create(target_pt, end_pt, LAYER_SOLID, excl)
			rq.collide_with_areas = false
			rq.collide_with_bodies = true
			rq.hit_from_inside = false
			var ray_hit := space.intersect_ray(rq)
			if not ray_hit.is_empty():
				var hit_pos := ray_hit.get("position", end_pt) as Vector3
				var d_enter := target_pt.distance_to(hit_pos)
				if d_enter > 1.5 and d_enter < desired - 0.40:
					var is_thick := false
					for probe_off in [0.22, 0.44, 0.85]:
						var pd := minf(desired - 0.04, d_enter + float(probe_off))
						var pq := PhysicsPointQueryParameters3D.new()
						pq.position = target_pt + back_dir * pd
						pq.collision_mask = LAYER_SOLID
						pq.collide_with_areas = false
						pq.collide_with_bodies = true
						pq.exclude = excl
						if not space.intersect_point(pq, 1).is_empty():
							is_thick = true
							break
					if not is_thick:
						var end_pq := PhysicsPointQueryParameters3D.new()
						end_pq.position = end_pt
						end_pq.collision_mask = LAYER_SOLID
						end_pq.collide_with_areas = false
						end_pq.collide_with_bodies = true
						end_pq.exclude = excl
						is_thick = not space.intersect_point(end_pq, 1).is_empty()
					if is_thick:
						desired = clampf(d_enter - 0.38, 2.4, desired)

	if _instant_spring_snap or not _has_cam_smooth:
		_cam_target_dist = desired
	else:
		var dt_phys := clampf(get_physics_process_delta_time(), 0.004, 0.033)
		var max_step := clampf(4.0 * dt_phys, 0.035, 0.105)
		_cam_target_dist = move_toward(_cam_target_dist, desired, max_step)


func _unhandled_input(event: InputEvent) -> void:
	if _active and not _input_locked and event is InputEventKey and event.pressed and not event.echo:
		var kc := (event as InputEventKey).keycode
		match kc:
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
	super._unhandled_input(event)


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

	var max_sprint := 8.2 if _in_interior else R29_SPRINT_SPEED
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


func place_party_triangle_formation(anchor_pos: Vector3, facing_yaw_deg: float) -> void:
	super.place_party_triangle_formation(anchor_pos, facing_yaw_deg)
	if player_body == null:
		return
	var safe_p := player_body.global_position
	for comp in companions:
		var cb := comp.get("body", null) as CharacterBody3D
		if cb == null:
			continue
		if not _is_capsule_clear(cb, cb.global_position):
			cb.velocity = Vector3.ZERO
			cb.global_position = safe_p
			cb.reset_physics_interpolation()
			comp["last_pos"] = safe_p
			comp["settle_anchor"] = safe_p
			comp["settled"] = true


func _find_clear_trail_fallback(cb: CharacterBody3D, preferred: Vector3, fallback_pos: Vector3) -> Vector3:
	if _is_capsule_clear(cb, preferred):
		return preferred
	for crumb in _breadcrumbs:
		if absf(crumb.y - fallback_pos.y) <= 2.0 and _is_capsule_clear(cb, crumb):
			return crumb
	return fallback_pos


func _step_companions(dt: float) -> void:
	if _breadcrumbs.is_empty() or player_body == null:
		return
	var ppos := player_body.global_position
	var player_xz := Vector2(ppos.x, ppos.z)
	var player_moving := Vector2(player_body.velocity.x, player_body.velocity.z).length() > 0.35

	for ci in range(companions.size()):
		var comp := companions[ci]
		var cb := comp["body"] as CharacterBody3D
		var cactor := comp["actor"] as R25HD2DSpriteActor
		if cb == null or not cb.visible:
			continue

		var cpos := cb.global_position
		var c_xz := Vector2(cpos.x, cpos.z)

		# Keep companions clear of walls/doorframes/furniture if stranded or blocked
		if absf(cpos.y - ppos.y) > 5.0 or c_xz.distance_to(player_xz) > 14.0 or not _is_capsule_clear(cb, cpos):
			var safe_sample := _sample_trail_at_arc_dist(COMP_ARC_DISTS[ci % COMP_ARC_DISTS.size()])
			var sp := _find_clear_trail_fallback(cb, safe_sample["pos"] as Vector3, ppos)
			cb.velocity = Vector3.ZERO
			cb.global_position = sp
			cb.reset_physics_interpolation()
			comp["settled"] = not player_moving
			comp["settle_anchor"] = ppos
			comp["last_pos"] = sp
			comp["still_ticks"] = 0
			if cactor != null:
				cactor.set_motion_state("idle", Vector3.ZERO)
			continue

		var settled := bool(comp.get("settled", false))
		var settle_anchor := comp.get("settle_anchor", ppos) as Vector3
		if settled:
			var aren_moved_since_settle := Vector2(ppos.x - settle_anchor.x, ppos.z - settle_anchor.z).length() + absf(ppos.y - settle_anchor.y)
			if aren_moved_since_settle < 0.45:
				cb.velocity.x = 0.0
				cb.velocity.z = 0.0
				if cb.is_on_floor():
					cb.velocity.y = 0.0
				else:
					cb.velocity.y -= GRAVITY * dt
					cb.move_and_slide()
				if cactor != null:
					cactor.set_motion_state("idle", Vector3.ZERO)
				continue
			else:
				comp["settled"] = false
				comp["still_ticks"] = 0

		var arc_dist := float(COMP_ARC_DISTS[ci % COMP_ARC_DISTS.size()])
		var sample := _sample_trail_at_arc_dist(arc_dist)
		var slot_pos := sample["pos"] as Vector3
		var slot_tang := sample["tangent"] as Vector3
		var on_stairs := absf(ppos.y - cpos.y) > 0.28 or absf(slot_pos.y - ppos.y) > 0.28
		var target := _find_clear_trail_fallback(cb, slot_pos, ppos)
		if not on_stairs and not _in_interior:
			var path_right := Vector3(-slot_tang.z, 0.0, slot_tang.x)
			var side := -0.22 if (ci % 2 == 0) else 0.22
			var nudged := slot_pos + path_right * side
			if _is_capsule_clear(cb, nudged):
				target = nudged

		var diff_xz := Vector2(target.x - cpos.x, target.z - cpos.z)
		var dist := diff_xz.length()
		var arrive_r := 0.20 if not player_moving else 0.14

		var prev_p := comp.get("last_pos", cpos) as Vector3
		var step_moved := Vector2(cpos.x - prev_p.x, cpos.z - prev_p.z).length()
		comp["last_pos"] = cpos

		if dist <= arrive_r:
			cb.velocity.x = lerpf(cb.velocity.x, 0.0, minf(1.0, dt * 18.0))
			cb.velocity.z = lerpf(cb.velocity.z, 0.0, minf(1.0, dt * 18.0))
			if not player_moving:
				cb.velocity.x = 0.0
				cb.velocity.z = 0.0
				comp["settled"] = true
				comp["settle_anchor"] = ppos
				comp["still_ticks"] = 0
				if cactor != null:
					cactor.set_motion_state("idle", Vector3.ZERO)
				continue
		else:
			var dir := Vector3(diff_xz.x, 0.0, diff_xz.y).normalized()
			var max_spd := (R29_SPRINT_SPEED * 1.12) if (dist > 3.2 or on_stairs) else (R29_SPRINT_SPEED * 1.02)
			var spd := clampf(dist * 4.8, 1.2, max_spd)
			if not player_moving and dist < 0.8:
				spd = minf(spd, dist * 4.2)
			var want_vx := dir.x * spd
			var want_vz := dir.z * spd
			var k := minf(1.0, dt * 16.0)
			cb.velocity.x = lerpf(cb.velocity.x, want_vx, k)
			cb.velocity.z = lerpf(cb.velocity.z, want_vz, k)

			if step_moved < 0.008 and dist > arrive_r:
				comp["still_ticks"] = int(comp.get("still_ticks", 0)) + 1
				if not player_moving and int(comp["still_ticks"]) >= 18 and c_xz.distance_to(player_xz) <= 3.6:
					cb.velocity.x = 0.0
					cb.velocity.z = 0.0
					comp["settled"] = true
					comp["settle_anchor"] = ppos
					comp["still_ticks"] = 0
					if cactor != null:
						cactor.set_motion_state("idle", Vector3.ZERO)
					continue
				elif int(comp["still_ticks"]) >= 45 and dist > 3.5:
					var recover := _find_clear_trail_fallback(cb, slot_pos, ppos)
					cb.velocity = Vector3.ZERO
					cb.global_position = recover
					cb.reset_physics_interpolation()
					comp["still_ticks"] = 0
					continue
			else:
				comp["still_ticks"] = 0

		if cb.is_on_floor():
			cb.velocity.y = 0.0
		else:
			cb.velocity.y -= GRAVITY * dt

		var c_before := cb.global_position
		_move_body_with_step_up(cb, dt)

		var actual_vel := Vector3(
			(cb.global_position.x - c_before.x) / maxf(dt, 0.001),
			cb.velocity.y,
			(cb.global_position.z - c_before.z) / maxf(dt, 0.001)
		)
		var hspd := Vector2(actual_vel.x, actual_vel.z).length()
		if cactor != null:
			if hspd > 0.55:
				var target_yaw := rad_to_deg(atan2(actual_vel.x, actual_vel.z))
				var smooth_yaw := _lerp_angle_deg(float(comp.get("facing_yaw", target_yaw)), target_yaw, minf(1.0, dt * 12.0))
				comp["facing_yaw"] = smooth_yaw
				cactor.set_facing_yaw_deg(smooth_yaw)
			if not cb.is_on_floor():
				cactor.set_motion_state("jump", actual_vel)
			elif hspd > WALK_SPEED + 0.9:
				cactor.set_motion_state("sprint", actual_vel)
			elif hspd > 0.40:
				cactor.set_motion_state("walk", actual_vel)
			else:
				cactor.set_motion_state("idle", Vector3.ZERO)
