extends Node3D
class_name C3PlayerTraversalController

## Round 20 Stage 3 Playable Cast & Traversal Controller (Fixed for 3.1/3.2/3.3/3.4)
##   - Native Godot 4 Physics Interpolation (project.godot) + _process interpolated camera
##   - SpringArm3D + immediate cast_motion anti-clipping + occluder transparency fade
##   - Smooth lerp_angle turning & shared physics Step-Up for Aren & CharacterBody3D companions
##   - Continuous arc-length trail following with hysteresis, separation & safe Layer-1 floor raycast
##   - E / F reserved for interaction; Q / C / RMB drag for camera orbit

signal interact_pressed
signal bag_toggle_pressed

const VoxelTownBuilderScript := preload("res://scripts/voxel_r11/voxel_town_builder.gd")
const PlazaBuilderScript := preload("res://scripts/round20_stage3/c3_plaza_and_horizon_builder.gd")
const VoxelProceduralRigScript := preload("res://scripts/voxel_r11/voxel_procedural_rig.gd")
const C2WhiteboxBuilderScript := preload("res://scripts/round20_stage2/c2_whitebox_builder.gd")

const GLB_AREN := "res://assets/round20_stage2/chars_chibi/voxel_aren_chibi_rigged.glb"
const GLB_LINA := "res://assets/round20_stage2/chars_chibi/voxel_lina_chibi.glb"
const GLB_MIA := "res://assets/round20_stage2/chars_chibi/voxel_mia_chibi.glb"

const ANIMS_7: Array[String] = ["idle", "walk", "run", "attack", "hit", "jump", "glide"]

const LAYER_WALKABLE := 1
const LAYER_SOLID := 2
const LAYER_NPC := 4
const LAYER_PLAYER := 8
const LAYER_COMPANION := 16
const LAYER_GUARDRAIL := 32

const MAX_STEP_HEIGHT := 0.36
const COMP_MIN_AREN_DIST := 1.15
const COMP_MIN_PAIR_DIST := 1.10
const COMP_START_MOVE_DIST := 1.18
const COMP_STOP_MOVE_DIST := 0.58

var player_body: CharacterBody3D = null
var aren_model: Node3D = null
var aren_rig: VoxelProceduralRigScript = null

var companions: Dictionary = {} # "lina" / "mia" -> dict
var _path_points: Array[Vector3] = []
var _actors_root: Node3D = null
var _summit_links: Node = null
var _interactive_enabled: bool = false
var _movement_locked: bool = false
var _companions_visible: bool = true
var _in_interior_mode: bool = false
var _scripted_input_active: bool = false
var _scripted_dir: Vector3 = Vector3.ZERO
var _scripted_spd: float = 0.0
var _scripted_jump: bool = false

var _play_camera: Camera3D = null
var _cam_pivot: Node3D = null
var _cam_spring_arm: SpringArm3D = null
var _cam_probe_sphere: SphereShape3D = null
var _cam_yaw: float = 0.0
var _cam_pitch: float = -20.0
var _cam_dist: float = 8.8
var _cam_target_dist: float = 8.8
var _cam_current_dist: float = 8.8
var _rmb_dragging: bool = false

var _faded_occluders: Dictionary = {} # instance_id -> {mesh: MeshInstance3D, alpha: float}
var _active_occluder_ids: Dictionary = {} # instance_id -> bool

var _hud_layer: CanvasLayer = null
var _hud_label: Label = null
var _hud_visible: bool = true
var _custom_zone_override: String = ""
var _teleport_blocked_fn: Callable = Callable()
var asset_load_status: Dictionary = {}


func build_actors(summit_links_builder: Node, start_pos: Vector3 = Vector3(-1.0, 24.05, 4.2)) -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()

	companions.clear()
	_path_points.clear()
	_faded_occluders.clear()
	_active_occluder_ids.clear()
	_summit_links = summit_links_builder
	asset_load_status.clear()

	_actors_root = Node3D.new()
	_actors_root.name = "PlayableCastActors"
	add_child(_actors_root)

	# 1. Playable Aren CharacterBody3D + CapsuleShape3D + VoxelProceduralRig
	player_body = CharacterBody3D.new()
	player_body.name = "ArenPlayerBody"
	player_body.position = start_pos
	player_body.collision_layer = LAYER_PLAYER
	player_body.collision_mask = LAYER_WALKABLE | LAYER_SOLID | LAYER_NPC | LAYER_GUARDRAIL
	player_body.floor_max_angle = deg_to_rad(62.0)
	player_body.floor_snap_length = 0.40
	player_body.wall_min_slide_angle = deg_to_rad(15.0)
	player_body.platform_floor_layers = LAYER_WALKABLE
	player_body.platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
	_actors_root.add_child(player_body)

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.25
	cap.height = 1.42
	col.shape = cap
	col.position = Vector3(0.0, 0.71, 0.0)
	player_body.add_child(col)

	var ground_cb := Callable(self, "_sample_walkable_ground_y")

	aren_model = PlazaBuilderScript.load_glb_node(GLB_AREN)
	var aren_loaded := aren_model != null
	if aren_model != null:
		aren_model.name = "ArenChibiModel"
		player_body.add_child(aren_model)
		VoxelTownBuilderScript.apply_voxel_material_standards(aren_model, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		_stop_animation_players(aren_model)
		aren_rig = VoxelProceduralRigScript.new()
		aren_rig.name = "ArenProceduralRig"
		aren_model.add_child(aren_rig)
		aren_rig.setup(aren_model, C2WhiteboxBuilderScript.load_rig_meta(GLB_AREN), ground_cb)
		aren_rig.reset_foot_locks(player_body.global_position)
		aren_rig.set_motion_state("idle")
		aren_rig.update_rig(0.016, player_body.global_position, player_body.rotation.y)
	asset_load_status["aren"] = {"path": GLB_AREN, "loaded": aren_loaded}

	# 2. Companion Lina & Mia upgraded to CharacterBody3D with collisions + continuous path follow
	var comp_specs := [
		{"id": "lina", "path": GLB_LINA, "offset": Vector3(-1.15, 0.0, -1.10), "lag_dist": 1.65, "side_off": -0.82},
		{"id": "mia",  "path": GLB_MIA,  "offset": Vector3(1.15,  0.0, -1.30), "lag_dist": 2.35, "side_off": 0.82},
	]
	for cs in comp_specs:
		var cid := str(cs["id"])
		var cpath := str(cs["path"])
		var holder := CharacterBody3D.new()
		holder.name = "Companion_%s" % cid
		holder.position = start_pos + (cs["offset"] as Vector3)
		holder.collision_layer = LAYER_COMPANION
		holder.collision_mask = LAYER_WALKABLE | LAYER_SOLID | LAYER_GUARDRAIL
		holder.floor_max_angle = deg_to_rad(62.0)
		holder.floor_snap_length = 0.40
		holder.wall_min_slide_angle = deg_to_rad(15.0)
		holder.platform_floor_layers = LAYER_WALKABLE
		holder.platform_on_leave = CharacterBody3D.PLATFORM_ON_LEAVE_DO_NOTHING
		_actors_root.add_child(holder)

		var ccol := CollisionShape3D.new()
		var ccap := CapsuleShape3D.new()
		ccap.radius = 0.22
		ccap.height = 1.36
		ccol.shape = ccap
		ccol.position = Vector3(0.0, 0.68, 0.0)
		holder.add_child(ccol)

		var model := PlazaBuilderScript.load_glb_node(cpath)
		var anim_list: Array[String] = []
		var ap: AnimationPlayer = null
		var rig: VoxelProceduralRigScript = null
		if model != null:
			model.name = "%sChibiModel" % cid.capitalize()
			holder.add_child(model)
			VoxelTownBuilderScript.apply_voxel_material_standards(model, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
			ap = _find_animation_player(model)
			if ap != null:
				for aname in ap.get_animation_list():
					anim_list.append(str(aname))
				ap.stop()
			rig = VoxelProceduralRigScript.new()
			rig.name = "%sProceduralRig" % cid.capitalize()
			model.add_child(rig)
			rig.setup(model, C2WhiteboxBuilderScript.load_rig_meta(cpath), ground_cb)
			rig.reset_foot_locks(holder.global_position)
			rig.set_motion_state("idle")
			rig.update_rig(0.016, holder.global_position, holder.rotation.y)

		companions[cid] = {
			"holder": holder,
			"model": model,
			"rig": rig,
			"anim_player": ap,
			"anims": anim_list,
			"offset": cs["offset"] as Vector3,
			"lag_dist": float(cs["lag_dist"]),
			"side_off": float(cs["side_off"]),
			"is_moving": false,
			"stall_sec": 0.0,
			"last_pos": holder.position,
		}
		asset_load_status[cid] = {"path": cpath, "loaded": model != null, "animations": anim_list}

	# 3. SpringArm3D rig for anti-wall camera clipping
	_cam_probe_sphere = SphereShape3D.new()
	_cam_probe_sphere.radius = 0.28

	_cam_pivot = Node3D.new()
	_cam_pivot.name = "CameraSpringPivot"
	_cam_pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_actors_root.add_child(_cam_pivot)

	_cam_spring_arm = SpringArm3D.new()
	_cam_spring_arm.name = "CameraSpringArm"
	_cam_spring_arm.shape = _cam_probe_sphere
	_cam_spring_arm.spring_length = _cam_dist
	_cam_spring_arm.collision_mask = LAYER_WALKABLE | LAYER_SOLID
	_cam_spring_arm.margin = 0.16
	_cam_spring_arm.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cam_pivot.add_child(_cam_spring_arm)

	_reset_path_trail(start_pos, 180.0)


func set_interactive_enabled(enabled: bool) -> void:
	_interactive_enabled = enabled


func set_movement_locked(locked: bool) -> void:
	_movement_locked = locked
	if locked and player_body != null:
		player_body.velocity.x = 0.0
		player_body.velocity.z = 0.0
		if aren_rig != null:
			aren_rig.set_motion_state("idle", Vector3.ZERO, player_body.is_on_floor())


func set_in_interior_mode(in_int: bool, override_zone_label: String = "") -> void:
	_in_interior_mode = in_int
	_custom_zone_override = override_zone_label
	set_companions_visible(not in_int)
	if in_int:
		_clear_all_occluder_fades()


func set_companions_visible(vis: bool) -> void:
	_companions_visible = vis
	for cid in companions.keys():
		var cd := companions[cid] as Dictionary
		var h := cd.get("holder", null) as CharacterBody3D
		if h != null and is_instance_valid(h):
			h.visible = vis
			h.collision_layer = LAYER_COMPANION if vis else 0
			h.collision_mask = (LAYER_WALKABLE | LAYER_SOLID | LAYER_GUARDRAIL) if vis else 0
			h.process_mode = Node.PROCESS_MODE_INHERIT if vis else Node.PROCESS_MODE_DISABLED


func set_camera_distance(dist: float, yaw_deg: float = NAN) -> void:
	_cam_dist = clampf(dist, 3.8, 22.0)
	_cam_target_dist = _cam_dist
	_cam_current_dist = _cam_dist
	if not is_nan(yaw_deg):
		_cam_yaw = yaw_deg
	if _play_camera != null:
		snap_camera_immediate()


func reset_actor_interpolation() -> void:
	if player_body != null and is_instance_valid(player_body):
		player_body.reset_physics_interpolation()
		if aren_rig != null:
			aren_rig.reset_foot_locks(player_body.global_position)
	for cid in companions.keys():
		var cd := companions[cid] as Dictionary
		var h := cd.get("holder", null) as CharacterBody3D
		if h != null and is_instance_valid(h):
			h.reset_physics_interpolation()
	if _cam_pivot != null and is_instance_valid(_cam_pivot):
		_cam_pivot.reset_physics_interpolation()
	if _play_camera != null and is_instance_valid(_play_camera):
		snap_camera_immediate()


func set_teleport_blocked_callback(cb: Callable) -> void:
	_teleport_blocked_fn = cb


func set_scripted_input(active: bool, move_dir: Vector3 = Vector3.ZERO, spd: float = 6.2, jump: bool = false) -> void:
	_scripted_input_active = active
	_scripted_dir = move_dir
	_scripted_spd = spd
	_scripted_jump = jump


func step_qa_frame(move_dir: Vector3, spd: float, jump: bool, dt: float) -> float:
	step_player_move(move_dir, spd, jump, dt)
	_update_aren_rig(dt)
	if _companions_visible and not _in_interior_mode:
		return _update_companions_follow(dt)
	return 0.0


func steer_camera_yaw(target_yaw_deg: float, delta: float, rate: float = 2.6) -> void:
	var cur_rad := deg_to_rad(_cam_yaw)
	var tgt_rad := deg_to_rad(target_yaw_deg)
	_cam_yaw = rad_to_deg(lerp_angle(cur_rad, tgt_rad, clampf(delta * rate, 0.0, 1.0)))


func add_camera_yaw(delta_deg: float) -> void:
	_cam_yaw += delta_deg


func update_play_camera_manual(delta: float) -> void:
	if _play_camera == null or player_body == null:
		return
	_probe_camera_spring_arm()
	if _cam_target_dist < _cam_current_dist:
		_cam_current_dist = lerpf(_cam_current_dist, _cam_target_dist, 1.0 - exp(-28.0 * delta))
	else:
		_cam_current_dist = lerpf(_cam_current_dist, _cam_target_dist, 1.0 - exp(-8.0 * delta))
	var focus := player_body.global_position + Vector3(0.0, 1.48, 0.0)
	var cam_pos := focus + _compute_camera_unit_offset() * _cam_current_dist
	_play_camera.global_position = cam_pos
	_play_camera.look_at(focus, Vector3.UP)
	_update_occluder_ray()
	_step_occluder_fades(delta)
	_update_play_hud()
	player_body.reset_physics_interpolation()


func enable_play_mode(cam: Camera3D) -> void:
	_play_camera = cam
	_interactive_enabled = true
	_movement_locked = false
	_cam_yaw = 0.0
	_cam_pitch = -20.0
	_cam_dist = 8.8
	_cam_target_dist = 8.8
	_cam_current_dist = 8.8
	_rmb_dragging = false
	if _summit_links != null and _summit_links.has_method("set_elevator_target_y"):
		_summit_links.call("set_elevator_target_y", 12.56, false)
	set_actors_visible(true)
	set_companions_visible(true)
	teleport_trio(Vector3(-1.0, 24.05, 4.2), 180.0, 0.0)
	_ensure_play_hud()
	if _play_camera != null:
		_play_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_play_camera.fov = 56.0
		_play_camera.current = true
		snap_camera_immediate()


func set_play_hud_visible(vis: bool) -> void:
	_hud_visible = vis
	if _hud_layer != null and is_instance_valid(_hud_layer):
		_hud_layer.visible = vis


func _ensure_play_hud() -> void:
	if _hud_layer != null and is_instance_valid(_hud_layer):
		_hud_layer.visible = _hud_visible
		return
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "Stage3PlayHUD"
	_hud_layer.layer = 10
	add_child(_hud_layer)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_top", 14)
	_hud_layer.add_child(margin)

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.07, 0.06, 0.74)
	sb.border_color = Color(0.76, 0.63, 0.42, 0.72)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", sb)
	margin.add_child(panel)

	_hud_label = Label.new()
	var font := load("res://assets/fonts/round5_ui/LXGWWenKaiGB-Regular.ttf") as Font
	if font != null:
		_hud_label.add_theme_font_override("font", font)
	_hud_label.add_theme_font_size_override("font_size", 15)
	_hud_label.add_theme_color_override("font_color", Color("#F5EEDF"))
	_hud_label.text = "晨风镇 · 阶段 3 新全城漫游"
	panel.add_child(_hud_label)
	_hud_layer.visible = _hud_visible


func _unhandled_input(event: InputEvent) -> void:
	if not _interactive_enabled or player_body == null:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_rmb_dragging = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP and not _movement_locked:
			_cam_dist = clampf(_cam_dist - 0.9, 3.8, 22.0)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and not _movement_locked:
			_cam_dist = clampf(_cam_dist + 0.9, 3.8, 22.0)
	elif event is InputEventMouseMotion and _rmb_dragging and not _movement_locked:
		var mm := event as InputEventMouseMotion
		_cam_yaw -= mm.relative.x * 0.28
		_cam_pitch = clampf(_cam_pitch - mm.relative.y * 0.22, -62.0, 10.0)
	elif event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo:
			match kev.keycode:
				KEY_E, KEY_F:
					interact_pressed.emit()
					return
				KEY_B:
					bag_toggle_pressed.emit()
					return
				KEY_H:
					_hud_visible = not _hud_visible
					if _hud_layer != null:
						_hud_layer.visible = _hud_visible
					return
				KEY_ESCAPE:
					if not _movement_locked:
						get_tree().quit(0)
					return

			if _movement_locked or _in_interior_mode:
				return
			if _teleport_blocked_fn.is_valid() and bool(_teleport_blocked_fn.call()):
				return

			match kev.keycode:
				KEY_1:
					teleport_trio(Vector3(-2.0, 0.30, 19.6), 180.0, 0.0)
				KEY_2:
					teleport_trio(Vector3(2.0, 12.55, 11.4), 180.0, 0.0)
				KEY_3:
					teleport_trio(Vector3(-1.0, 24.05, 4.2), 180.0, 0.0)
				KEY_4:
					teleport_trio(Vector3(14.2, 34.05, -30.6), 180.0, 22.0)
				KEY_5:
					teleport_trio(Vector3(4.2, 46.05, -34.0), 0.0, 0.0)


func set_actors_visible(vis: bool) -> void:
	if _actors_root != null:
		_actors_root.visible = vis


func _physics_process(delta: float) -> void:
	if not _interactive_enabled or player_body == null:
		return

	if not _movement_locked:
		if Input.is_key_pressed(KEY_Q):
			_cam_yaw += 95.0 * delta
		if Input.is_key_pressed(KEY_C):
			_cam_yaw -= 95.0 * delta

	var forward_in := 0.0
	var right_in := 0.0
	var jump_pressed := false
	var spd := 4.8
	if not _movement_locked:
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			forward_in += 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			forward_in -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			right_in += 1.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			right_in -= 1.0
		spd = 8.2 if Input.is_key_pressed(KEY_SHIFT) else 4.8
		jump_pressed = Input.is_key_pressed(KEY_SPACE)

	var yaw_rad := deg_to_rad(_cam_yaw)
	var cam_fwd := Vector3(-sin(yaw_rad), 0.0, -cos(yaw_rad))
	var cam_right := Vector3(cos(yaw_rad), 0.0, -sin(yaw_rad))
	var move_dir := cam_fwd * forward_in + cam_right * right_in
	if _scripted_input_active and not _movement_locked:
		move_dir = _scripted_dir
		spd = _scripted_spd
		jump_pressed = _scripted_jump

	step_player_move(move_dir, spd, jump_pressed, delta)

	if not _in_interior_mode and player_body.global_position.y < -2.2:
		teleport_trio(Vector3(-2.0, 0.30, 19.6), 180.0, 0.0)

	_update_aren_rig(delta)
	if _companions_visible and not _in_interior_mode:
		_update_companions_follow(delta)

	_probe_camera_spring_arm()
	_update_occluder_ray()
	_update_play_hud()


func _process(delta: float) -> void:
	if _interactive_enabled and _play_camera != null and player_body != null:
		_update_play_camera_interpolated(delta)
	_step_occluder_fades(delta)


func step_player_move(move_dir: Vector3, spd: float, jump_pressed: bool, delta: float) -> void:
	if player_body == null:
		return
	if move_dir.length_squared() > 0.01:
		var dn := Vector3(move_dir.x, 0.0, move_dir.z).normalized()
		player_body.velocity.x = dn.x * spd
		player_body.velocity.z = dn.z * spd
		var target_yaw := atan2(dn.x, dn.z)
		player_body.rotation.y = lerp_angle(player_body.rotation.y, target_yaw, 1.0 - exp(-12.0 * delta))
	else:
		player_body.velocity.x = move_toward(player_body.velocity.x, 0.0, 22.0 * delta)
		player_body.velocity.z = move_toward(player_body.velocity.z, 0.0, 22.0 * delta)

	if player_body.is_on_floor() and jump_pressed:
		player_body.velocity.y = 7.6
	else:
		player_body.velocity.y = clampf(player_body.velocity.y - 24.0 * delta, -22.0, 12.0)

	_move_body_with_step_up(player_body, delta)


func _move_body_with_step_up(body: CharacterBody3D, delta: float) -> void:
	if body == null:
		return
	var was_grounded := body.is_on_floor() or _is_near_walkable_floor(body, 0.14)
	var horiz_vel := Vector3(body.velocity.x, 0.0, body.velocity.z)
	var step_applied := false

	if was_grounded and body.velocity.y <= 0.15 and horiz_vel.length_squared() > 0.02:
		var probe_motion := horiz_vel * delta
		if probe_motion.length() < 0.06:
			probe_motion = horiz_vel.normalized() * 0.06
		var col := KinematicCollision3D.new()
		if body.test_move(body.global_transform, probe_motion, col):
			if absf(col.get_normal().y) < 0.50:
				var fwd_dir := horiz_vel.normalized()
				var probe_dists: Array[float] = [maxf(probe_motion.length(), 0.08), 0.14, 0.22]
				for p_dist in probe_dists:
					var dy := _compute_step_up_dy(body, fwd_dir * p_dist)
					if dy > 0.015:
						body.global_position.y += dy
						step_applied = true
						break

	body.move_and_slide()
	if was_grounded and body.velocity.y <= 0.0 and not step_applied:
		body.apply_floor_snap()


func _is_near_walkable_floor(body: CharacterBody3D, max_dist: float) -> bool:
	if not body.is_inside_tree() or body.get_world_3d() == null:
		return false
	var space := body.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(
		body.global_position + Vector3(0.0, 0.10, 0.0),
		body.global_position + Vector3(0.0, -max_dist, 0.0),
		LAYER_WALKABLE
	)
	var hit := space.intersect_ray(q)
	return not hit.is_empty() and (hit["normal"] as Vector3).y >= 0.50


func _compute_step_up_dy(body: CharacterBody3D, fwd_step: Vector3) -> float:
	if not body.is_inside_tree():
		return 0.0
	var rid := body.get_rid()
	var xf0 := body.global_transform
	var p := PhysicsTestMotionParameters3D.new()
	var res := PhysicsTestMotionResult3D.new()

	# 1. Test moving up MAX_STEP_HEIGHT
	p.from = xf0
	p.motion = Vector3(0.0, MAX_STEP_HEIGHT, 0.0)
	p.margin = 0.004
	var hit_up := PhysicsServer3D.body_test_motion(rid, p, res)
	var up_dist := res.get_travel().y if hit_up else MAX_STEP_HEIGHT
	if up_dist < 0.05:
		return 0.0

	# 2. Test moving horizontally forward at elevated height
	var xf_up := xf0
	xf_up.origin.y += up_dist
	p.from = xf_up
	p.motion = fwd_step
	var hit_fwd := PhysicsServer3D.body_test_motion(rid, p, res)
	var fwd_travel := res.get_travel() if hit_fwd else fwd_step
	if Vector2(fwd_travel.x, fwd_travel.z).length() < 0.025:
		return 0.0

	# 3. Cast downward to find walkable tread
	var xf_fwd := xf_up
	xf_fwd.origin += fwd_travel
	p.from = xf_fwd
	p.motion = Vector3(0.0, -(up_dist + 0.06), 0.0)
	var hit_down := PhysicsServer3D.body_test_motion(rid, p, res)
	if not hit_down:
		return 0.0
	if res.get_collision_normal().y < 0.55:
		return 0.0
	var collider_obj := res.get_collider()
	if collider_obj is CollisionObject3D:
		if ((collider_obj as CollisionObject3D).collision_layer & LAYER_WALKABLE) == 0:
			return 0.0
	var land_y := xf_fwd.origin.y + res.get_travel().y
	var dy := land_y - xf0.origin.y
	if dy <= 0.015 or dy > MAX_STEP_HEIGHT + 0.02:
		return 0.0
	return dy + 0.008


func _sample_walkable_ground_y(world_pt: Vector3, fallback_y: float) -> float:
	if not is_inside_tree() or get_world_3d() == null:
		return fallback_y
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(
		world_pt + Vector3(0.0, 0.55, 0.0),
		world_pt + Vector3(0.0, -0.65, 0.0),
		LAYER_WALKABLE
	)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return fallback_y
	return float((hit["position"] as Vector3).y)


func _compute_camera_unit_offset() -> Vector3:
	var yaw_rad := deg_to_rad(_cam_yaw)
	var pitch_rad := deg_to_rad(_cam_pitch)
	var cos_p := cos(pitch_rad)
	return Vector3(
		sin(yaw_rad) * cos_p,
		-sin(pitch_rad),
		cos(yaw_rad) * cos_p
	).normalized()


func _probe_camera_spring_arm() -> void:
	if player_body == null:
		return
	var focus := player_body.global_position + Vector3(0.0, 1.48, 0.0)
	var dir := _compute_camera_unit_offset()
	if _cam_pivot != null and _cam_spring_arm != null:
		_cam_pivot.global_position = focus
		_cam_spring_arm.rotation = Vector3(deg_to_rad(_cam_pitch), deg_to_rad(_cam_yaw), 0.0)
		_cam_spring_arm.spring_length = _cam_dist

	var safe_dist := _cam_dist
	if is_inside_tree() and get_world_3d() != null and _cam_probe_sphere != null:
		var space := get_world_3d().direct_space_state
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = _cam_probe_sphere
		q.transform = Transform3D(Basis.IDENTITY, focus)
		q.motion = dir * _cam_dist
		q.collision_mask = LAYER_WALKABLE | LAYER_SOLID
		var res := space.cast_motion(q)
		if res.size() >= 1 and res[0] < 1.0:
			safe_dist = clampf(res[0] * _cam_dist - 0.14, 1.15, _cam_dist)
	if _cam_spring_arm != null:
		var arm_len := _cam_spring_arm.get_hit_length()
		if arm_len > 0.05 and arm_len < safe_dist:
			safe_dist = maxf(1.15, arm_len)
	_cam_target_dist = clampf(safe_dist, 1.15, _cam_dist)


func snap_camera_immediate() -> void:
	if _play_camera == null or player_body == null:
		return
	_probe_camera_spring_arm()
	_cam_current_dist = _cam_target_dist
	var focus := player_body.global_position + Vector3(0.0, 1.48, 0.0)
	var pos := focus + _compute_camera_unit_offset() * _cam_current_dist
	_play_camera.global_position = pos
	_play_camera.look_at(focus, Vector3.UP)
	_play_camera.reset_physics_interpolation()


func _update_play_camera_interpolated(delta: float) -> void:
	if _play_camera == null or player_body == null:
		return
	var interp_xf := player_body.get_global_transform_interpolated()
	var focus := interp_xf.origin + Vector3(0.0, 1.48, 0.0)
	if _cam_target_dist < _cam_current_dist:
		_cam_current_dist = lerpf(_cam_current_dist, _cam_target_dist, 1.0 - exp(-28.0 * delta))
	else:
		_cam_current_dist = lerpf(_cam_current_dist, _cam_target_dist, 1.0 - exp(-8.0 * delta))
	var cam_pos := focus + _compute_camera_unit_offset() * _cam_current_dist
	_play_camera.global_position = cam_pos
	_play_camera.look_at(focus, Vector3.UP)


func _update_occluder_ray() -> void:
	_active_occluder_ids.clear()
	if _play_camera == null or player_body == null or _in_interior_mode:
		return
	if not is_inside_tree() or get_world_3d() == null:
		return
	var space := get_world_3d().direct_space_state
	var cam_pos := _play_camera.global_position
	var torso_pos := player_body.global_position + Vector3(0.0, 0.95, 0.0)
	if cam_pos.distance_to(torso_pos) < 0.8:
		return
	var q := PhysicsRayQueryParameters3D.create(cam_pos, torso_pos, LAYER_SOLID)
	q.hit_from_inside = true
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return
	var col_obj: Variant = hit.get("collider", null)
	var shape_idx := int(hit.get("shape", -1))
	if col_obj is CollisionObject3D and shape_idx >= 0:
		var cobj := col_obj as CollisionObject3D
		var owner_id := cobj.shape_find_owner(shape_idx)
		var owner_node := cobj.shape_owner_get_owner(owner_id)
		if owner_node != null and owner_node.has_meta("occluder_meshes"):
			var arr: Variant = owner_node.get_meta("occluder_meshes")
			if arr is Array:
				for m_v in (arr as Array):
					if m_v is MeshInstance3D and is_instance_valid(m_v):
						var mi := m_v as MeshInstance3D
						var iid := mi.get_instance_id()
						_active_occluder_ids[iid] = true
						if not _faded_occluders.has(iid):
							_faded_occluders[iid] = {"mesh": mi, "alpha": 0.0}


func _step_occluder_fades(delta: float) -> void:
	if _faded_occluders.is_empty():
		return
	var to_remove: Array = []
	for iid in _faded_occluders.keys():
		var rec := _faded_occluders[iid] as Dictionary
		var mi := rec.get("mesh", null) as MeshInstance3D
		if mi == null or not is_instance_valid(mi):
			to_remove.append(iid)
			continue
		var target_t := 0.68 if _active_occluder_ids.has(iid) else 0.0
		var cur_t := lerpf(float(rec["alpha"]), target_t, 1.0 - exp(-14.0 * delta))
		if absf(cur_t - target_t) < 0.01:
			cur_t = target_t
		rec["alpha"] = cur_t
		mi.transparency = cur_t
		if cur_t <= 0.005 and not _active_occluder_ids.has(iid):
			mi.transparency = 0.0
			to_remove.append(iid)
	for iid in to_remove:
		_faded_occluders.erase(iid)


func _clear_all_occluder_fades() -> void:
	for iid in _faded_occluders.keys():
		var rec := _faded_occluders[iid] as Dictionary
		var mi := rec.get("mesh", null) as MeshInstance3D
		if mi != null and is_instance_valid(mi):
			mi.transparency = 0.0
	_faded_occluders.clear()
	_active_occluder_ids.clear()


func _update_play_hud() -> void:
	if _hud_label == null or player_body == null:
		return
	var py := player_body.global_position.y
	var zone := _custom_zone_override
	if zone.is_empty():
		zone = "0m 河港下城"
		if py >= 43.0:
			zone = "+46m 巨风车观景台"
		elif py >= 31.5:
			zone = "+34m 悬崖圣堂"
		elif py >= 21.5:
			zone = "+24m 主广场"
		elif py >= 9.5:
			zone = "+12m 崖壁中城"
	var elev_y := 12.55
	if _summit_links != null and _summit_links.has_method("get_elevator_y"):
		elev_y = float(_summit_links.call("get_elevator_y"))
	var elev_tag := "0m" if elev_y < 6.0 else ("+12m" if elev_y < 18.0 else "+24m")
	_hud_label.text = "当前：%s (海拔 %.1fm) ｜ 升降梯：%s 停靠层\nWASD 移动 · Shift 冲刺 · Space 跳跃 ｜ 右键拖拽 / Q·C 旋转 · 滚轮缩放\nE 交互（对话 / 进门 / 商店 / 升降梯选层） · B 行囊 · 1~5 瞬移各层 · H 隐藏提示 · Esc 退出" % [zone, py, elev_tag]


func teleport_trio(aren_pos: Vector3, yaw_deg: float = 16.0, cam_yaw_override: float = NAN) -> void:
	if player_body == null:
		return
	if not is_nan(cam_yaw_override):
		_cam_yaw = cam_yaw_override

	var landed_aren := _snap_point_to_floor(aren_pos, aren_pos.y)
	player_body.global_position = landed_aren
	player_body.velocity = Vector3.ZERO
	player_body.rotation.y = deg_to_rad(yaw_deg)
	player_body.reset_physics_interpolation()
	if aren_rig != null:
		aren_rig.reset_foot_locks(player_body.global_position)
		aren_rig.set_motion_state("idle")
		aren_rig.update_rig(0.016, player_body.global_position, player_body.rotation.y)

	_reset_path_trail(landed_aren, yaw_deg)

	var placed_pts: Array[Vector3] = [landed_aren]
	var basis_y := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	for cid in ["lina", "mia"]:
		if not companions.has(cid):
			continue
		var cd := companions[cid] as Dictionary
		var h := cd["holder"] as CharacterBody3D
		var r := cd["rig"] as VoxelProceduralRigScript
		var off := cd["offset"] as Vector3
		var ideal_pos := landed_aren + basis_y * off
		var safe_pos := find_safe_floor_near(ideal_pos, landed_aren.y, placed_pts)
		placed_pts.append(safe_pos)
		h.global_position = safe_pos
		h.velocity = Vector3.ZERO
		h.rotation.y = deg_to_rad(yaw_deg)
		h.reset_physics_interpolation()
		cd["is_moving"] = false
		cd["stall_sec"] = 0.0
		cd["last_pos"] = safe_pos
		if r != null:
			r.reset_foot_locks(h.global_position)
			r.set_motion_state("idle")
			r.update_rig(0.016, h.global_position, h.rotation.y)

	if _interactive_enabled and _play_camera != null:
		snap_camera_immediate()


func _snap_point_to_floor(pt: Vector3, ref_y: float) -> Vector3:
	if not is_inside_tree() or get_world_3d() == null:
		return pt
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(
		Vector3(pt.x, ref_y + 1.6, pt.z),
		Vector3(pt.x, ref_y - 2.4, pt.z),
		LAYER_WALKABLE
	)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return pt
	var hy := float((hit["position"] as Vector3).y)
	return Vector3(pt.x, hy + 0.02, pt.z)


func find_safe_floor_near(
	origin: Vector3,
	ref_y: float,
	exclude_pts: Array[Vector3],
	min_normal_y: float = 0.76,
	min_sep_m: float = 0.92,
	allow_fallback: bool = true
) -> Vector3:
	if not is_inside_tree() or get_world_3d() == null:
		return origin if allow_fallback else Vector3.ZERO
	var space := get_world_3d().direct_space_state
	var shape := CylinderShape3D.new()
	shape.radius = 0.24
	shape.height = 1.24

	var candidate_offsets: Array[Vector2] = [Vector2.ZERO]
	for rad in [0.55, 0.85, 1.25, 1.75, 2.35, 3.0]:
		for ai in range(12):
			var ang := float(ai) / 12.0 * TAU
			candidate_offsets.append(Vector2(cos(ang) * rad, sin(ang) * rad))

	var best_pos := Vector3.ZERO
	var best_score := INF
	var p_pos := player_body.global_position if player_body != null else origin

	for off in candidate_offsets:
		var cand_xz := Vector3(origin.x + off.x, ref_y, origin.z + off.y)
		var ray_q := PhysicsRayQueryParameters3D.create(
			Vector3(cand_xz.x, ref_y + 1.5, cand_xz.z),
			Vector3(cand_xz.x, ref_y - 2.4, cand_xz.z),
			LAYER_WALKABLE
		)
		var hit := space.intersect_ray(ray_q)
		if hit.is_empty():
			continue
		var nrm := hit["normal"] as Vector3
		if nrm.y < min_normal_y:
			continue
		var hp := hit["position"] as Vector3
		if absf(hp.y - ref_y) > 2.2:
			continue

		# Check spacing from Aren & other companions
		var too_close := false
		for ex in exclude_pts:
			if Vector2(hp.x - ex.x, hp.z - ex.z).length() < min_sep_m and absf(hp.y - ex.y) < 1.8:
				too_close = true
				break
		if too_close:
			continue

		# Check overlap against LAYER_SOLID | LAYER_GUARDRAIL (buildings, counters, stalls, fences)
		var sq := PhysicsShapeQueryParameters3D.new()
		sq.shape = shape
		sq.transform = Transform3D(Basis.IDENTITY, hp + Vector3(0.0, 0.72, 0.0))
		sq.collision_mask = LAYER_SOLID | LAYER_GUARDRAIL
		var overlaps := space.intersect_shape(sq, 2)
		if not overlaps.is_empty():
			continue

		# Prefer candidates with unobstructed line-of-sight from player
		var los_q := PhysicsRayQueryParameters3D.create(
			p_pos + Vector3(0.0, 0.85, 0.0),
			hp + Vector3(0.0, 0.85, 0.0),
			LAYER_SOLID | LAYER_GUARDRAIL
		)
		var los_hit := space.intersect_ray(los_q)
		var penalty := 0.0 if los_hit.is_empty() else 12.0
		var score := off.length() + penalty + absf(hp.y - ref_y) * 0.5
		if score < best_score:
			best_score = score
			best_pos = hp + Vector3(0.0, 0.02, 0.0)
			if penalty == 0.0 and off.length() < 0.1:
				return best_pos

	if best_score < INF:
		return best_pos
	if not allow_fallback:
		return Vector3.ZERO
	# Secondary pass centered strictly around player_body with relaxed slope/sep so fallback NEVER stacks on Aren!
	for off in candidate_offsets:
		var cand_p := Vector3(p_pos.x + off.x, ref_y, p_pos.z + off.y)
		var ray_q2 := PhysicsRayQueryParameters3D.create(
			Vector3(cand_p.x, ref_y + 1.5, cand_p.z),
			Vector3(cand_p.x, ref_y - 2.4, cand_p.z),
			LAYER_WALKABLE
		)
		var hit2 := space.intersect_ray(ray_q2)
		if hit2.is_empty() or (hit2["normal"] as Vector3).y < 0.45:
			continue
		var hp2 := hit2["position"] as Vector3
		if absf(hp2.y - ref_y) > 2.4:
			continue
		var close2 := false
		for ex in exclude_pts:
			if Vector2(hp2.x - ex.x, hp2.z - ex.z).length() < 0.48 and absf(hp2.y - ex.y) < 1.8:
				close2 = true
				break
		if close2:
			continue
		var sq2 := PhysicsShapeQueryParameters3D.new()
		sq2.shape = shape
		sq2.transform = Transform3D(Basis.IDENTITY, hp2 + Vector3(0.0, 0.72, 0.0))
		sq2.collision_mask = LAYER_SOLID | LAYER_GUARDRAIL
		if space.intersect_shape(sq2, 2).is_empty():
			return hp2 + Vector3(0.0, 0.02, 0.0)
	return origin


func play_companion_anim(cid: String, anim_name: String, sample_frac: float = 0.42) -> bool:
	if not companions.has(cid):
		return false
	var cd := companions[cid] as Dictionary
	var ap := cd.get("anim_player", null) as AnimationPlayer
	if ap == null or not ap.has_animation(anim_name):
		return false
	var clip := ap.get_animation(anim_name)
	var clip_len := clip.length if clip != null else 0.8
	var t := clampf(clip_len * sample_frac, 0.04, maxf(0.05, clip_len - 0.04))
	ap.play(anim_name)
	ap.seek(t, true)
	ap.advance(0.0)
	ap.pause()
	return true


func _update_aren_rig(dt: float) -> void:
	if aren_rig == null or player_body == null:
		return
	var hspd := Vector2(player_body.velocity.x, player_body.velocity.z).length()
	var state := "idle"
	if not player_body.is_on_floor() and player_body.velocity.y > 0.8:
		state = "jump"
	elif hspd > 5.8:
		state = "run"
	elif hspd > 0.25:
		state = "walk"
	aren_rig.set_motion_state(state, player_body.velocity, player_body.is_on_floor())
	aren_rig.update_rig(dt, player_body.global_position, player_body.rotation.y, player_body.velocity, player_body.is_on_floor())


func _reset_path_trail(pos: Vector3, yaw_deg: float = 180.0) -> void:
	_path_points.clear()
	var back_dir := -(Basis(Vector3.UP, deg_to_rad(yaw_deg)) * Vector3.BACK)
	back_dir.y = 0.0
	if back_dir.length_squared() < 0.01:
		back_dir = Vector3.BACK
	else:
		back_dir = back_dir.normalized()
	for i in range(16):
		_path_points.append(pos + back_dir * (float(i) * 0.25))


func _append_path_point(ap: Vector3) -> void:
	if _path_points.is_empty():
		_path_points.append(ap)
		return
	if _path_points[0].distance_to(ap) >= 0.14:
		_path_points.push_front(ap)
		var total_len := 0.0
		for i in range(_path_points.size() - 1):
			total_len += _path_points[i].distance_to(_path_points[i + 1])
			if total_len > 28.0:
				_path_points.resize(i + 2)
				break


func _sample_path_at_distance(dist_back: float) -> Dictionary:
	if _path_points.is_empty():
		return {"pos": player_body.global_position, "tangent": Vector3.FORWARD}
	if _path_points.size() == 1 or dist_back <= 0.0:
		var t0 := Vector3.FORWARD
		if _path_points.size() >= 2:
			t0 = (_path_points[0] - _path_points[1]).normalized()
		return {"pos": _path_points[0], "tangent": t0}

	var accum := 0.0
	for i in range(_path_points.size() - 1):
		var p_a := _path_points[i]
		var p_b := _path_points[i + 1]
		var seg_len := p_a.distance_to(p_b)
		if seg_len < 0.0001:
			continue
		if accum + seg_len >= dist_back:
			var frac := (dist_back - accum) / seg_len
			var pos := p_a.lerp(p_b, frac)
			var tan := (p_a - p_b) / seg_len
			return {"pos": pos, "tangent": tan}
		accum += seg_len
	var last := _path_points[_path_points.size() - 1]
	var prev := _path_points[maxi(0, _path_points.size() - 2)]
	var tan_last := (prev - last).normalized() if prev.distance_to(last) > 0.001 else Vector3.FORWARD
	return {"pos": last, "tangent": tan_last}


func _update_companions_follow(dt: float) -> float:
	if player_body == null:
		return 0.0
	var ap := player_body.global_position
	_append_path_point(ap)

	var max_gap := 0.0
	var placed_positions: Array[Vector3] = [ap]
	var comp_order := ["lina", "mia"]

	for cid in comp_order:
		if not companions.has(cid):
			continue
		var cd := companions[cid] as Dictionary
		var holder := cd["holder"] as CharacterBody3D
		var rig := cd["rig"] as VoxelProceduralRigScript
		var lag_dist := float(cd["lag_dist"])
		var side_off := float(cd["side_off"])

		var sample := _sample_path_at_distance(lag_dist)
		var path_pt := sample["pos"] as Vector3
		var tan := sample["tangent"] as Vector3
		var right_xz := Vector3(-tan.z, 0.0, tan.x)
		if right_xz.length_squared() < 0.01:
			right_xz = Vector3(cos(player_body.rotation.y), 0.0, -sin(player_body.rotation.y))
		else:
			right_xz = right_xz.normalized()

		var desired := path_pt + right_xz * side_off
		var cur := holder.global_position
		var vdiff := absf(ap.y - cur.y)
		var dist_to_aren := cur.distance_to(ap)

		# Catch-up teleport only when far away or separated vertically (> 3.2m), always landing safely on Layer 1
		if vdiff > 3.2 or dist_to_aren > 10.5:
			var safe := find_safe_floor_near(desired, ap.y, placed_positions)
			holder.global_position = safe
			holder.velocity = Vector3.ZERO
			holder.reset_physics_interpolation()
			cd["is_moving"] = false
			cd["stall_sec"] = 0.0
			cd["last_pos"] = safe
			if rig != null:
				rig.reset_foot_locks(safe)
				rig.set_motion_state("idle", Vector3.ZERO, true)
				rig.update_rig(dt, safe, holder.rotation.y, Vector3.ZERO, true)
			placed_positions.append(safe)
			max_gap = maxf(max_gap, safe.distance_to(ap))
			continue

		# Hysteresis walk/idle gate so companions never jitter between walk & idle
		var to_target_xz := Vector2(desired.x - cur.x, desired.z - cur.z)
		var dist_xz := to_target_xz.length()
		var is_moving := bool(cd.get("is_moving", false))
		if not is_moving and dist_xz > COMP_START_MOVE_DIST:
			is_moving = true
		elif is_moving and dist_xz < COMP_STOP_MOVE_DIST:
			is_moving = false
		cd["is_moving"] = is_moving

		var move_vec_xz := Vector2.ZERO
		if is_moving and dist_xz > 0.05:
			var spd := clampf(dist_xz * 3.6, 3.0, 8.8)
			move_vec_xz = (to_target_xz / dist_xz) * spd

		# Strong separation repulsion against Aren & earlier companions (never overlap!)
		for pi in range(placed_positions.size()):
			var other := placed_positions[pi]
			if absf(other.y - cur.y) > 1.8:
				continue
			var min_sep := COMP_MIN_AREN_DIST if pi == 0 else COMP_MIN_PAIR_DIST
			var away := Vector2(cur.x - other.x, cur.z - other.z)
			var d := away.length()
			if d < min_sep:
				var push_dir := away / maxf(0.01, d) if d > 0.01 else Vector2(side_off, -1.0).normalized()
				var push_spd := (min_sep - d) * 14.0
				move_vec_xz += push_dir * push_spd

		if move_vec_xz.length() > 0.08:
			holder.velocity.x = move_vec_xz.x
			holder.velocity.z = move_vec_xz.y
			var tgt_yaw := atan2(move_vec_xz.x, move_vec_xz.y)
			holder.rotation.y = lerp_angle(holder.rotation.y, tgt_yaw, 1.0 - exp(-10.0 * dt))
		else:
			holder.velocity.x = move_toward(holder.velocity.x, 0.0, 22.0 * dt)
			holder.velocity.z = move_toward(holder.velocity.z, 0.0, 22.0 * dt)
			if is_moving:
				holder.rotation.y = lerp_angle(holder.rotation.y, player_body.rotation.y, 1.0 - exp(-6.0 * dt))

		holder.velocity.y = clampf(holder.velocity.y - 24.0 * dt, -20.0, 10.0)
		_move_body_with_step_up(holder, dt)

		# Hard collision-checked separation so rapid 180-deg player sprints never overlap companions (works even on steep ramps!)
		for _sep_pass in range(2):
			var any_pushed := false
			for pi in range(placed_positions.size()):
				var other := placed_positions[pi]
				if absf(other.y - holder.global_position.y) > 1.6:
					continue
				var req_sep := 0.62 if pi == 0 else 0.58
				var diff_xz := Vector2(holder.global_position.x - other.x, holder.global_position.z - other.z)
				var d_now := diff_xz.length()
				if d_now < req_sep:
					any_pushed = true
					var pdir := (diff_xz / d_now) if d_now > 0.02 else Vector2(side_off, 1.0).normalized()
					var tangent := Vector2(-pdir.y, pdir.x) * (1.0 if side_off >= 0.0 else -1.0)
					var candidates: Array[Vector2] = [pdir, (pdir + tangent).normalized(), tangent, -tangent, (pdir - tangent).normalized(), -pdir]
					for cand in candidates:
						var need := req_sep - d_now + 0.06
						var orig_p := holder.global_position
						# Step up before lateral push so 45-deg stair ramps never block horizontal move_and_collide
						holder.move_and_collide(Vector3(0.0, 0.42, 0.0))
						holder.move_and_collide(Vector3(cand.x * need, 0.0, cand.y * need))
						holder.move_and_collide(Vector3(0.0, -0.65, 0.0))
						if _sample_walkable_ground_y(holder.global_position, 0.0) == null:
							holder.global_position = orig_p
							continue
						var new_d := Vector2(holder.global_position.x - other.x, holder.global_position.z - other.z).length()
						if new_d >= req_sep - 0.03:
							break
						d_now = new_d
					# Dead-end corner fallback if all local slides stayed < 0.42m (search inside valid trail/deck, never off cliff!)
					var d_final := Vector2(holder.global_position.x - other.x, holder.global_position.z - other.z).length()
					if d_final < 0.42:
						var alt := find_safe_floor_near(ap, other.y, placed_positions, 0.50, 0.56, false)
						if alt == Vector3.ZERO:
							alt = find_safe_floor_near(ap, other.y, placed_positions, 0.45, 0.45, false)
						if alt != Vector3.ZERO:
							holder.global_position = alt
							holder.velocity = Vector3.ZERO
							holder.reset_physics_interpolation()
			if not any_pushed:
				break

		var after := holder.global_position
		if _sample_walkable_ground_y(after, 0.0) == null:
			var safe_step := find_safe_floor_near(desired, ap.y, placed_positions, 0.50, 0.60, true)
			holder.global_position = safe_step
			after = safe_step
		var actual_disp := Vector2(after.x - (cd["last_pos"] as Vector3).x, after.z - (cd["last_pos"] as Vector3).z).length()
		cd["last_pos"] = after

		# If stuck against obstacle while far from Aren, rescue cleanly via safe floor ray
		if is_moving and dist_to_aren > 4.6 and actual_disp < 0.015:
			cd["stall_sec"] = float(cd["stall_sec"]) + dt
			if float(cd["stall_sec"]) > 0.9:
				var rescue := find_safe_floor_near(desired, ap.y, placed_positions, 0.50, 0.60, true)
				holder.global_position = rescue
				holder.velocity = Vector3.ZERO
				holder.reset_physics_interpolation()
				cd["stall_sec"] = 0.0
				cd["last_pos"] = rescue
				if rig != null:
					rig.reset_foot_locks(rescue)
				after = rescue
		else:
			cd["stall_sec"] = 0.0

		# Guarantee final tick separation > 0.42m from Aren & earlier companion even if rescue fired
		for pi_end in range(placed_positions.size()):
			var ex_end := placed_positions[pi_end]
			if absf(ex_end.y - after.y) < 1.6 and Vector2(after.x - ex_end.x, after.z - ex_end.z).length() < 0.44:
				var nudged := find_safe_floor_near(ap, ap.y, placed_positions, 0.45, 0.48, false)
				if nudged != Vector3.ZERO:
					holder.global_position = nudged
					holder.reset_physics_interpolation()
					after = nudged
					cd["last_pos"] = after
				break

		var real_vel := Vector3(actual_disp / maxf(0.001, dt), holder.velocity.y, 0.0)
		var hspd := actual_disp / maxf(0.001, dt)
		if rig != null:
			var st_name := "run" if hspd > 5.4 else ("walk" if (is_moving and hspd > 0.35) else "idle")
			rig.set_motion_state(st_name, holder.velocity, holder.is_on_floor())
			rig.update_rig(dt, after, holder.rotation.y, holder.velocity, holder.is_on_floor())

		placed_positions.append(after)
		max_gap = maxf(max_gap, after.distance_to(ap))
	return max_gap


func get_companion_positions() -> Dictionary:
	var out: Dictionary = {}
	for cid in companions.keys():
		var h := (companions[cid] as Dictionary).get("holder", null) as Node3D
		if h != null and is_instance_valid(h):
			out[cid] = h.global_position
	return out


func _stop_animation_players(root: Node) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		if cur is AnimationPlayer:
			(cur as AnimationPlayer).stop()
		for ch in cur.get_children():
			stack.append(ch)


func _find_animation_player(root: Node) -> AnimationPlayer:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		if cur is AnimationPlayer:
			return cur as AnimationPlayer
		for ch in cur.get_children():
			stack.append(ch)
	return null


# ---------------------------------------------------------------------------
# Deterministic Legacy Traversal Verification (updated to unified grounded stairs)
# ---------------------------------------------------------------------------
func run_traversal_verification(town_builder: Node, scene_tree: SceneTree) -> Dictionary:
	var errors: Array[String] = []
	var tier_hits: Dictionary = {"0m": false, "+12m": false, "+24m": false, "+34m": false, "+46m": false}
	var reached_tiers: Array[String] = []
	var falls := 0
	var stuck_count := 0
	var max_companion_gap := 0.0
	var elevator_stops_ok: Array[float] = []
	var gatehouse_crossed := false
	var returned_to_0m := false
	var steps_taken := 0
	var prev_interactive := _interactive_enabled
	_interactive_enabled = false

	for _pi in range(4):
		await scene_tree.physics_frame

	teleport_trio(Vector3(-2.0, 0.30, 19.0), -90.0)
	for _i in range(6):
		player_body.velocity = Vector3(0.0, -4.0, 0.0)
		player_body.move_and_slide()
		await scene_tree.physics_frame

	var dt := 1.0 / 60.0

	var seg_0m: Array[Vector3] = [
		Vector3(-12.2, 0.30, 16.5),
		Vector3(-18.2, 1.80, 16.5),
		Vector3(-24.2, 0.30, 16.5),
		Vector3(-27.2, 0.30, 15.0),
		Vector3(-24.2, 0.30, 16.5),
		Vector3(-18.2, 1.80, 16.5),
		Vector3(-12.2, 0.30, 16.5),
		Vector3(-4.0,  0.30, 16.7),
		Vector3(3.0,   0.30, 16.5),
		Vector3(11.8,  0.30, 14.4),
		Vector3(14.0,  0.30, 13.9),
		Vector3(21.4,  0.30, 12.2),
		Vector3(23.0,  0.30, 12.2),
		Vector3(23.0,  0.35, 9.8),
	]
	if _summit_links != null and _summit_links.has_method("set_elevator_target_y"):
		_summit_links.call("set_elevator_target_y", 0.28, false)
	var p1_res := await _walk_waypoints(seg_0m, 7.2, dt, town_builder, scene_tree, tier_hits, reached_tiers, "P1_0m")
	falls += int(p1_res["falls"])
	stuck_count += int(p1_res["stuck"])
	steps_taken += int(p1_res["steps"])
	max_companion_gap = maxf(max_companion_gap, float(p1_res["max_comp_gap"]))

	if _summit_links != null:
		elevator_stops_ok.append(snappedf(float(_summit_links.call("get_elevator_y")), 0.05))
		var r1 := await _ride_elevator_to(12.56, dt, town_builder, scene_tree, tier_hits, reached_tiers)
		falls += int(r1["falls"])
		elevator_stops_ok.append(snappedf(float(_summit_links.call("get_elevator_y")), 0.05))
		var r2 := await _ride_elevator_to(24.00, dt, town_builder, scene_tree, tier_hits, reached_tiers)
		falls += int(r2["falls"])
		elevator_stops_ok.append(snappedf(float(_summit_links.call("get_elevator_y")), 0.05))
		var r3 := await _ride_elevator_to(12.56, dt, town_builder, scene_tree, tier_hits, reached_tiers)
		falls += int(r3["falls"])

	# Unified +12m boardwalk -> Gatehouse Arch -> 7-Arch Bridge -> North Grounded Switchback Stairs -> +24m Plaza
	var seg_12m_24m: Array[Vector3] = [
		Vector3(20.6, 12.65, 10.6),
		Vector3(15.2, 12.60, 11.8),
		Vector3(9.5,  12.50, 11.6),
		Vector3(0.0,  12.50, 11.6),
		Vector3(-8.2, 12.50, 11.4),
		Vector3(-11.0, 12.50, 5.4),
		Vector3(-11.4, 12.40, -1.0),
		Vector3(-12.2, 12.20, -7.8),
		Vector3(-10.2, 12.35, -11.1),
		Vector3(-13.0, 12.25, -9.3),
		Vector3(-28.0, 11.95, 0.4),
		Vector3(-13.0, 12.25, -9.3),
		Vector3(-10.2, 12.35, -11.1),
		Vector3(-11.8, 12.35, -12.4),
		Vector3(-11.6, 15.20, -17.0),
		Vector3(-11.4, 18.20, -22.0),
		Vector3(-9.6,  18.20, -22.2),
		Vector3(-8.2,  18.20, -22.0),
		Vector3(-8.0,  21.10, -18.2),
		Vector3(-7.8,  24.00, -15.6),
		Vector3(-6.8,  24.00, -14.6),
		Vector3(-5.2,  24.00, -13.2),
		Vector3(-3.6,  24.00, -8.0),
		Vector3(-3.0,  24.00, 0.2),
		Vector3(-1.0,  24.00, 3.6),
		Vector3(2.0,   24.00, 2.4),
		Vector3(2.0,   24.00, -2.5),
	]
	var p3_res := await _walk_waypoints(seg_12m_24m, 7.6, dt, town_builder, scene_tree, tier_hits, reached_tiers, "P3_12_24")
	falls += int(p3_res["falls"])
	stuck_count += int(p3_res["stuck"])
	steps_taken += int(p3_res["steps"])
	max_companion_gap = maxf(max_companion_gap, float(p3_res["max_comp_gap"]))
	gatehouse_crossed = bool(p3_res["crossed_bridge_west"])

	# Unified Grounded Summit Route -> Grounded +46m Windmill Observation Tower -> Back down South Switchback to 0m
	var seg_summit_down: Array[Vector3] = [
		Vector3(3.0,  24.00, -5.2),
		Vector3(4.8,  24.00, -8.8),
		Vector3(4.8,  24.00, -11.2),
		Vector3(8.5,  24.00, -11.5),
		Vector3(11.6, 24.00, -12.6),
		Vector3(14.2, 26.10, -14.9),
		Vector3(14.6, 26.10, -16.8),
		Vector3(15.0, 28.00, -20.0),
		Vector3(15.2, 30.00, -22.2),
		Vector3(15.2, 30.00, -23.6),
		Vector3(14.8, 30.00, -24.8),
		Vector3(14.2, 34.00, -29.2),
		Vector3(14.2, 34.00, -30.6),
		Vector3(12.2, 34.00, -31.2),
		Vector3(7.6,  37.60, -32.8),
		Vector3(5.8,  37.60, -33.2),
		Vector3(4.0,  37.60, -33.0),
		Vector3(-0.6, 41.80, -33.0),
		Vector3(-1.7, 41.80, -33.0),
		Vector3(-1.7, 41.80, -35.3),
		Vector3(-0.5, 41.80, -35.3),
		Vector3(4.2,  46.00, -35.3),
		Vector3(5.6,  46.00, -33.6),
		Vector3(4.2,  46.00, -35.3),
		Vector3(-0.5, 41.80, -35.3),
		Vector3(-1.7, 41.80, -35.3),
		Vector3(-1.7, 41.80, -33.0),
		Vector3(-0.6, 41.80, -33.0),
		Vector3(4.0,  37.60, -33.0),
		Vector3(7.6,  37.60, -32.8),
		Vector3(12.2, 34.00, -31.2),
		Vector3(14.2, 34.00, -30.6),
		Vector3(14.8, 30.00, -24.8),
		Vector3(15.2, 30.00, -23.4),
		Vector3(15.0, 28.00, -20.0),
		Vector3(14.6, 26.10, -16.8),
		Vector3(14.2, 26.10, -14.9),
		Vector3(11.6, 24.00, -12.6),
		Vector3(8.5,  24.00, -11.5),
		Vector3(4.8,  24.00, -11.2),
		Vector3(4.8,  24.00, -8.8),
		Vector3(3.0,  24.00, -5.2),
		Vector3(2.0,  24.00, -2.5),
		Vector3(2.8,  24.00, 0.2),
		Vector3(0.4,  24.00, 4.4),
		Vector3(-4.8, 24.00, 4.4),
		Vector3(-7.8, 24.00, 7.6),
		Vector3(-7.8, 24.00, 10.7),
		Vector3(-9.4, 24.00, 10.7),
		Vector3(-13.8, 18.25, 10.7),
		Vector3(-15.2, 18.25, 10.7),
		Vector3(-15.2, 18.25, 7.6),
		Vector3(-13.8, 18.25, 7.6),
		Vector3(-3.2,  12.50, 7.6),
		Vector3(-2.2,  12.50, 8.8),
		Vector3(-2.2,  12.50, 11.2),
		Vector3(-5.8,  12.50, 11.2),
		Vector3(-5.8,  12.50, 9.8),
		Vector3(-5.8,  6.25,  5.2),
		Vector3(-8.0,  6.25,  4.0),
		Vector3(-10.4, 6.25,  5.2),
		Vector3(-10.4, 0.25,  14.0),
		Vector3(-4.0,  0.25,  17.5),
	]
	var p4_res := await _walk_waypoints(seg_summit_down, 7.6, dt, town_builder, scene_tree, tier_hits, reached_tiers, "P4_SummitDown")
	falls += int(p4_res["falls"])
	stuck_count += int(p4_res["stuck"])
	steps_taken += int(p4_res["steps"])
	max_companion_gap = maxf(max_companion_gap, float(p4_res["max_comp_gap"]))

	if player_body.global_position.y <= 1.2 and player_body.global_position.y >= -0.1:
		returned_to_0m = true
	else:
		errors.append("Did not return cleanly to 0m harbor (end_y=%.2f)" % player_body.global_position.y)

	for tk in ["0m", "+12m", "+24m", "+34m", "+46m"]:
		if not bool(tier_hits.get(tk, false)):
			errors.append("Missed tier: " + tk)
	if falls > 0:
		errors.append("Detected %d falls" % falls)
	if stuck_count > 0:
		errors.append("Detected %d stuck events" % stuck_count)
	if not gatehouse_crossed:
		errors.append("Did not verify Gatehouse Arch -> 7-Arch Bridge pass-through")

	_interactive_enabled = prev_interactive
	return {
		"passed": errors.is_empty(),
		"reached_tiers": reached_tiers,
		"tier_flags": tier_hits,
		"falls": falls,
		"stuck_count": stuck_count,
		"steps_simulated": steps_taken,
		"elevator_stops_verified": elevator_stops_ok,
		"gatehouse_arch_traversed": gatehouse_crossed,
		"returned_to_0m_via_stairs": returned_to_0m,
		"final_player_pos": [snappedf(player_body.global_position.x, 0.02), snappedf(player_body.global_position.y, 0.02), snappedf(player_body.global_position.z, 0.02)],
		"companion_max_gap_m": snappedf(max_companion_gap, 0.05),
		"companion_animations": {
			"lina": (companions.get("lina", {}) as Dictionary).get("anims", []),
			"mia": (companions.get("mia", {}) as Dictionary).get("anims", []),
		},
		"errors": errors,
	}


func _walk_waypoints(
	waypoints: Array[Vector3],
	speed_mps: float,
	dt: float,
	town_builder: Node,
	scene_tree: SceneTree,
	tier_hits: Dictionary,
	reached_tiers: Array[String],
	phase_tag: String = "WP"
) -> Dictionary:
	var falls := 0
	var stuck := 0
	var steps := 0
	var max_gap := 0.0
	var crossed_west := false

	for wp_idx in range(waypoints.size()):
		var wp: Vector3 = waypoints[wp_idx]
		var stall_frames := 0
		var max_frames := 340
		for _fi in range(max_frames):
			var cur := player_body.global_position
			var horiz := Vector2(wp.x - cur.x, wp.z - cur.z)
			var h_dist := horiz.length()
			if h_dist < 0.72 and absf(wp.y - cur.y) < 1.35:
				break
			var dir2 := horiz / maxf(0.001, h_dist)
			step_player_move(Vector3(dir2.x, 0.0, dir2.y), speed_mps, false, dt)

			if town_builder != null:
				if town_builder.has_method("step_physics_animations"):
					town_builder.call("step_physics_animations", dt)
				elif town_builder.has_method("update_animations"):
					town_builder.call("update_animations", dt)
			_update_aren_rig(dt)
			max_gap = maxf(max_gap, _update_companions_follow(dt))

			var after := player_body.global_position
			if after.y < -0.6:
				print("[VERIFY][%s] wp[%d]=%s FALL at %s" % [phase_tag, wp_idx, str(wp), str(after)])
				falls += 1
				break
			if after.x < -22.0 and after.y > 10.5:
				crossed_west = true
			_record_tier_hit(after.y, tier_hits, reached_tiers)

			if Vector2(after.x - cur.x, after.z - cur.z).length() < 0.004:
				stall_frames += 1
				if stall_frames > 50:
					var hit_desc := ""
					for ci in range(player_body.get_slide_collision_count()):
						var col := player_body.get_slide_collision(ci)
						var cname := str(col.get_collider())
						var cobj := col.get_collider()
						if cobj is CollisionObject3D:
							var co := cobj as CollisionObject3D
							var sid := co.shape_find_owner(col.get_collider_shape_index())
							var owner_n := co.shape_owner_get_owner(sid)
							if owner_n != null:
								cname = str(co.name) + "/" + str(owner_n.name)
						hit_desc += "[%s n=%s p=%s]" % [cname, str(col.get_normal()), str(col.get_position())]
					var space := player_body.get_world_3d().direct_space_state
					var pq := PhysicsShapeQueryParameters3D.new()
					var scap := CapsuleShape3D.new()
					scap.radius = 0.28
					scap.height = 1.46
					pq.shape = scap
					pq.transform = Transform3D(Basis.IDENTITY, after + Vector3(0.0, 0.75, 0.0))
					pq.collision_mask = 0xFFFFFFFF
					pq.exclude = [player_body.get_rid()]
					var ov_names: Array[String] = []
					for oh in space.intersect_shape(pq, 16):
						var oco: Variant = oh.get("collider", null)
						var sh_i := int(oh.get("shape", -1))
						if oco is CollisionObject3D and sh_i >= 0:
							var co2 := oco as CollisionObject3D
							var ow := co2.shape_owner_get_owner(co2.shape_find_owner(sh_i))
							ov_names.append("%s/%s(L%d)" % [str(co2.name), str(ow.name) if ow != null else "?", co2.collision_layer])
					print("[VERIFY][%s] wp[%d]=%s STUCK at %s v=%s fl=%s wl=%s cl=%s ov=%s hits=%s" % [
						phase_tag, wp_idx, str(wp), str(after), str(player_body.velocity),
						str(player_body.is_on_floor()), str(player_body.is_on_wall()), str(player_body.is_on_ceiling()),
						str(ov_names), hit_desc
					])
					stuck += 1
					break
			else:
				stall_frames = 0

			steps += 1
			if steps % 3 == 0:
				await scene_tree.physics_frame

	return {"falls": falls, "stuck": stuck, "steps": steps, "max_comp_gap": max_gap, "crossed_bridge_west": crossed_west}


func _ride_elevator_to(
	target_y: float,
	dt: float,
	town_builder: Node,
	scene_tree: SceneTree,
	tier_hits: Dictionary,
	reached_tiers: Array[String]
) -> Dictionary:
	var falls := 0
	if _summit_links == null:
		return {"falls": 1}
	_summit_links.call("set_elevator_target_y", target_y, false)
	for _fi in range(360):
		var cur_e := float(_summit_links.call("get_elevator_y"))
		if absf(cur_e - target_y) < 0.04:
			break
		if town_builder != null:
			if town_builder.has_method("step_physics_animations"):
				town_builder.call("step_physics_animations", dt)
			elif town_builder.has_method("update_animations"):
				town_builder.call("update_animations", dt)
		# Gently keep player near center of platform using horizontal velocity only (vertical carried by AnimatableBody3D!)
		var to_center := Vector2(23.0 - player_body.global_position.x, 9.8 - player_body.global_position.z)
		if to_center.length() > 0.25:
			var n2 := to_center.normalized() * 1.8
			player_body.velocity.x = n2.x
			player_body.velocity.z = n2.y
		else:
			player_body.velocity.x = 0.0
			player_body.velocity.z = 0.0
		player_body.velocity.y = clampf(player_body.velocity.y - 24.0 * dt, -18.0, 4.0)
		player_body.move_and_slide()
		await scene_tree.physics_frame
		_update_aren_rig(dt)
		_update_companions_follow(dt)
		if player_body.global_position.y < -0.6:
			print("[VERIFY][ELEV] target=%.2f FALL at %s" % [target_y, str(player_body.global_position)])
			falls += 1
			break
		_record_tier_hit(player_body.global_position.y, tier_hits, reached_tiers)
	await scene_tree.physics_frame
	print("[VERIFY][ELEV] reached target=%.2f elev_y=%.2f player_pos=%s" % [
		target_y, float(_summit_links.call("get_elevator_y")), str(player_body.global_position)
	])
	return {"falls": falls}


func _record_tier_hit(py: float, tier_hits: Dictionary, reached_tiers: Array[String]) -> void:
	var hit_key := ""
	if py >= -0.05 and py <= 1.2:
		hit_key = "0m"
	elif py >= 11.4 and py <= 13.5:
		hit_key = "+12m"
	elif py >= 23.4 and py <= 25.2:
		hit_key = "+24m"
	elif py >= 33.4 and py <= 35.5:
		hit_key = "+34m"
	elif py >= 45.2:
		hit_key = "+46m"
	if not hit_key.is_empty() and not bool(tier_hits.get(hit_key, false)):
		tier_hits[hit_key] = true
		reached_tiers.append(hit_key)
