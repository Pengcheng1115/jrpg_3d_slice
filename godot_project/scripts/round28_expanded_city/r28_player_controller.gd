extends R26PlayerController
class_name R28PlayerController

## Round 28 Grand Capital 5.5x 5-Tier HD-2D Playable Party, Elevator & Camera Controller.
## - Extends R26PlayerController so R26InteractionManager type checks pass seamlessly.
## - Adds KEY_7, KEY_8, KEY_9, KEY_0 quick teleports (reading teleport_spots from r28_city_contract.json).
## - Bumps sprint speed to 12.0 m/s for fluid exploration across the 320m x 320m 5.5x capital.
## - Expands camera far clip to 1650.0m for the pushed-out 365-520m 360-degree mountain & sea horizon.
## - Enhances spring-arm occlusion probing with thick-wall LAYER_SOLID checks while keeping G2
##   camera smoothness (max_cam_dist_jump_m < 0.25, camera_jerk_spikes == 0).

const R28_SPRINT_SPEED := 12.0
const R28_CAM_FAR := 1650.0

var _instant_spring_snap: bool = false


func _parse_contract(contract: Dictionary) -> void:
	super._parse_contract(contract)
	var fallbacks := {
		"6": {"label": "+54m 皇家观星塔与三风车高地", "pos": Vector3(0.0, 54.0, -118.0), "yaw": 180.0, "cam_yaw": 0.0},
		"7": {"label": "+26.4m 西城钟楼与风铃学院", "pos": Vector3(-96.0, 26.4, -14.0), "yaw": 180.0, "cam_yaw": 15.0},
		"8": {"label": "+26.4m 星光温室公园与石剧场", "pos": Vector3(94.0, 26.4, -18.0), "yaw": 180.0, "cam_yaw": -20.0},
		"9": {"label": "0m 东港灯塔与海关海鲜集市", "pos": Vector3(116.0, 0.0, 88.0), "yaw": -90.0, "cam_yaw": -45.0},
		"0": {"label": "0m 西谷风车麦田与葡萄梯田", "pos": Vector3(-120.0, 0.0, 82.0), "yaw": 90.0, "cam_yaw": 45.0},
	}
	for k in fallbacks.keys():
		if not _teleport_spots.has(k):
			_teleport_spots[k] = fallbacks[k]


func _spawn_party() -> void:
	super._spawn_party()
	if player_cam != null:
		player_cam.far = R28_CAM_FAR
		player_cam.near = 0.35


func snap_player_and_camera(
	world_pos: Vector3,
	player_yaw_deg: float,
	cam_yaw_deg: float,
	cam_pitch_deg: float = EXTERIOR_DEFAULT_PITCH,
	cam_dist: float = EXTERIOR_DEFAULT_DIST
) -> void:
	_instant_spring_snap = true
	super.snap_player_and_camera(world_pos, player_yaw_deg, cam_yaw_deg, cam_pitch_deg, cam_dist)
	_instant_spring_snap = false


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
			var excl: Array[RID] = [player_body.get_rid()]
			for er in _camera_exclude_rids:
				excl.append(er)

			# 1. Explicit camera blocker walls (LAYER_CAMERA_WALL)
			_q_cam_sphere.radius = 0.22
			_q_cam_shape.shape = _q_cam_sphere
			_q_cam_shape.transform = Transform3D(Basis.IDENTITY, target_pt)
			_q_cam_shape.motion = back_dir * _cam_dist
			_q_cam_shape.collision_mask = LAYER_CAMERA_WALL
			_q_cam_shape.collide_with_areas = false
			_q_cam_shape.collide_with_bodies = true
			_q_cam_shape.exclude = excl
			var m_res := world.direct_space_state.cast_motion(_q_cam_shape)
			if m_res.size() >= 2 and float(m_res[0]) < 0.999 and float(m_res[0]) > 0.12:
				var hit_d := float(m_res[0]) * _cam_dist
				desired = clampf(hit_d - 0.28, 2.2, desired)

			# 2. Thick solid building walls / cliffs (LAYER_SOLID >= 0.85m thick along view arm)
			# Point-probe behind the first solid hit so thin overhead beams/columns/balustrades never snag.
			var end_pt := target_pt + back_dir * desired
			var rq := PhysicsRayQueryParameters3D.create(target_pt, end_pt, LAYER_SOLID, excl)
			rq.collide_with_areas = false
			rq.collide_with_bodies = true
			rq.hit_from_inside = false
			var ray_hit := world.direct_space_state.intersect_ray(rq)
			if not ray_hit.is_empty():
				var hit_pos := ray_hit.get("position", end_pt) as Vector3
				var d_enter := target_pt.distance_to(hit_pos)
				if d_enter > 1.8 and d_enter < desired - 0.55:
					var thick_probe_d := minf(desired - 0.05, d_enter + 0.90)
					var pq := PhysicsPointQueryParameters3D.new()
					pq.position = target_pt + back_dir * thick_probe_d
					pq.collision_mask = LAYER_SOLID
					pq.collide_with_areas = false
					pq.collide_with_bodies = true
					pq.exclude = excl
					var end_pq := PhysicsPointQueryParameters3D.new()
					end_pq.position = end_pt
					end_pq.collision_mask = LAYER_SOLID
					end_pq.collide_with_areas = false
					end_pq.collide_with_bodies = true
					end_pq.exclude = excl
					var is_thick := (not world.direct_space_state.intersect_point(pq, 1).is_empty()) or (not world.direct_space_state.intersect_point(end_pq, 1).is_empty())
					if is_thick:
						desired = clampf(d_enter - 0.36, 2.4, desired)

	if _instant_spring_snap or not _has_cam_smooth:
		_cam_target_dist = desired
	else:
		# Rate-limit spring-arm distance target changes so G2 distance delta & jerk stay silky-smooth.
		var dt_phys := clampf(get_physics_process_delta_time(), 0.004, 0.033)
		var max_step := clampf(4.2 * dt_phys, 0.04, 0.11)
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

	var spd := (_scripted_speed_override if (_scripted_enabled and _scripted_speed_override > 0.0) else (R28_SPRINT_SPEED if sprinting else WALK_SPEED))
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

		if absf(cpos.y - ppos.y) > 5.0 or c_xz.distance_to(player_xz) > 14.0:
			var safe_sample := _sample_trail_at_arc_dist(COMP_ARC_DISTS[ci % COMP_ARC_DISTS.size()])
			var sp := safe_sample["pos"] as Vector3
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
		var target := slot_pos
		if not on_stairs:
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
			var max_spd := (R28_SPRINT_SPEED * 1.12) if (dist > 3.2 or on_stairs) else (R28_SPRINT_SPEED * 1.02)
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
				elif int(comp["still_ticks"]) >= 55 and dist > 4.5:
					cb.velocity = Vector3.ZERO
					cb.global_position = slot_pos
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
