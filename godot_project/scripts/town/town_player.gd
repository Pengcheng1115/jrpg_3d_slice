extends CharacterBody3D
class_name TownPlayer

signal scripted_move_finished

const V3_AREN_AI_PATH := "res://assets/chars_v3/v3_aren_ai.glb"
const LEGACY_AREN_PATH := "res://assets/models/chars/char_aren.glb"

const TARGET_PLAYER_HEIGHT := 1.72
const WALK_SPEED := 3.6
const RUN_SPEED := 6.8
const TURN_SPEED := 12.0
const GRAVITY := 20.0

var input_locked: bool = false
var demo_move_dir: Vector2 = Vector2.ZERO
var demo_sprint: bool = false
var is_running: bool = false
var active_model_path: String = ""
var active_camera: Camera3D = null

var _visual_root: Node3D = null
var _anim_player: AnimationPlayer = null
var _latch_active: bool = false
var _latch_cam_right: Vector3 = Vector3.RIGHT
var _latch_cam_fwd: Vector3 = Vector3.FORWARD
var _latch_raw_input: Vector2 = Vector2.ZERO

var _scripted_move_active: bool = false
var _scripted_move_target: Vector3 = Vector3.ZERO
var _scripted_face_target: Vector3 = Vector3.ZERO
var _scripted_move_timer: float = 0.0
var _scripted_move_max_time: float = 0.26

var _footstep_timer: float = 0.0
var _footstep_toggle: bool = false
var _was_moving: bool = false

var _prev_phys_pos: Vector3 = Vector3.ZERO
var _curr_phys_pos: Vector3 = Vector3.ZERO
var _phys_pos_initialized: bool = false


func _ready() -> void:
	floor_snap_length = 0.55
	floor_max_angle = deg_to_rad(52.0)
	_ensure_collider()
	_mount_model()


func _ensure_collider() -> void:
	if get_node_or_null("CollisionShape3D") != null:
		return
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.68
	col.shape = cap
	col.position = Vector3(0.0, 0.84, 0.0)
	add_child(col)


func _mount_model() -> void:
	_visual_root = get_node_or_null("VisualRoot") as Node3D
	if _visual_root == null:
		_visual_root = Node3D.new()
		_visual_root.name = "VisualRoot"
		add_child(_visual_root)

	for ch in _visual_root.get_children():
		_visual_root.remove_child(ch)
		ch.queue_free()

	var chosen_path := ""
	for cand in [V3_AREN_AI_PATH, LEGACY_AREN_PATH]:
		if ResourceLoader.exists(cand):
			chosen_path = cand
			break

	if not chosen_path.is_empty():
		var packed := ResourceLoader.load(chosen_path) as PackedScene
		if packed != null:
			var inst := packed.instantiate() as Node3D
			inst.name = "ArenModel"
			active_model_path = chosen_path

			# Align model front to -Z inside _visual_root:
			# Legacy char_aren already faces -Z; Rig_Medium AI character v3_aren_ai faces +Z.
			if chosen_path != LEGACY_AREN_PATH:
				inst.rotation_degrees.y = 180.0

			var aabb := _compute_mesh_aabb(inst)
			if aabb.size.y > 0.2:
				# Use uniform 0.74x scale for ~2.3m AI Rig_Medium character (~1.74m in town)
				var s := 0.74 if aabb.size.y > 1.95 else 1.0
				inst.scale = Vector3.ONE * s
				inst.position.y = -aabb.position.y * s

			_visual_root.add_child(inst)
			MaterialStylizer.stylize_node(inst, "character", true)
			if chosen_path == V3_AREN_AI_PATH:
				MaterialStylizer.enable_face_atlas(inst, false)
			_anim_player = MaterialStylizer.setup_character_animations(inst, true)
			MaterialStylizer.play_anim(_anim_player, "idle")
			MaterialStylizer.attach_contact_shadow_disc(_visual_root, 0.44, 0.36)
			return

	push_warning("[TownPlayer] No Aren model found!")


func reload_v3_model_if_available() -> void:
	if ResourceLoader.exists(V3_AREN_AI_PATH) and active_model_path != V3_AREN_AI_PATH:
		_mount_model()


func set_active_camera(cam: Camera3D, allow_latch: bool = true) -> void:
	if not allow_latch:
		_latch_active = false
	elif active_camera != null and cam != null and active_camera != cam:
		if not input_locked and demo_move_dir.length_squared() <= 0.001:
			var raw_in := Input.get_vector("move_left", "move_right", "move_up", "move_down")
			if raw_in.length_squared() > 0.04:
				var basis_pair := _extract_cam_horiz_basis(active_camera)
				_latch_cam_right = basis_pair[0]
				_latch_cam_fwd = basis_pair[1]
				_latch_raw_input = raw_in.normalized()
				_latch_active = true
	active_camera = cam


func get_smooth_position() -> Vector3:
	if not is_inside_tree():
		return position
	if not is_physics_processing() or not _phys_pos_initialized or global_position.distance_squared_to(_curr_phys_pos) > 0.09:
		return global_position
	var frac := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	return _prev_phys_pos.lerp(_curr_phys_pos, frac)


func _process(_delta: float) -> void:
	if not is_physics_processing() or not _phys_pos_initialized or global_position.distance_squared_to(_curr_phys_pos) > 0.09:
		_prev_phys_pos = global_position
		_curr_phys_pos = global_position
		_phys_pos_initialized = true
		if _visual_root != null:
			_visual_root.position = Vector3.ZERO
		return
	if _visual_root != null:
		var frac := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
		_visual_root.global_position = _prev_phys_pos.lerp(_curr_phys_pos, frac)


func _extract_cam_horiz_basis(cam: Camera3D) -> Array[Vector3]:
	if cam == null:
		return [Vector3.RIGHT, Vector3.FORWARD]
	var fwd := Vector3(-cam.global_basis.z.x, 0.0, -cam.global_basis.z.z)
	if fwd.length_squared() < 0.0001:
		fwd = Vector3.FORWARD
	else:
		fwd = fwd.normalized()
	var right := Vector3(-fwd.z, 0.0, fwd.x).normalized()
	return [right, fwd]


func set_facing_yaw(yaw_rad: float) -> void:
	if _visual_root != null:
		_visual_root.rotation.y = yaw_rad


func face_toward_point(target_pos: Vector3) -> void:
	var dir := target_pos - global_position
	dir.y = 0.0
	if dir.length_squared() > 0.001 and _visual_root != null:
		# VisualRoot local front is -Z: yaw = atan2(-dx, -dz)
		_visual_root.rotation.y = atan2(-dir.x, -dir.z)


func start_scripted_dialogue_step(target_pos: Vector3, face_target: Vector3, duration_sec: float = 0.26) -> void:
	input_locked = true
	demo_move_dir = Vector2.ZERO
	demo_sprint = false
	_latch_active = false
	_scripted_move_active = true
	_scripted_move_target = target_pos
	_scripted_face_target = face_target
	_scripted_move_timer = 0.0
	_scripted_move_max_time = clampf(duration_sec, 0.22, 0.34)


func cancel_scripted_dialogue_step() -> void:
	_scripted_move_active = false
	velocity.x = 0.0
	velocity.z = 0.0


func is_scripted_move_active() -> bool:
	return _scripted_move_active


func _physics_process(delta: float) -> void:
	if not _phys_pos_initialized or global_position.distance_squared_to(_curr_phys_pos) > 0.09:
		_prev_phys_pos = global_position
		_curr_phys_pos = global_position
		_phys_pos_initialized = true
	else:
		_prev_phys_pos = _curr_phys_pos

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0

	if _scripted_move_active:
		_scripted_move_timer += delta
		var face_dir := Vector2(_scripted_face_target.x - global_position.x, _scripted_face_target.z - global_position.z)
		if face_dir.length_squared() > 0.0004 and _visual_root != null:
			var face_yaw := atan2(-face_dir.x, -face_dir.y)
			_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, face_yaw, clampf(20.0 * delta, 0.0, 1.0))

		var diff := Vector2(_scripted_move_target.x - global_position.x, _scripted_move_target.z - global_position.z)
		var rem_t := maxf(0.05, _scripted_move_max_time - _scripted_move_timer)
		if diff.length() <= 0.045 or _scripted_move_timer >= _scripted_move_max_time:
			velocity.x = 0.0
			velocity.z = 0.0
			_scripted_move_active = false
			face_toward_point(_scripted_face_target)
			if _anim_player != null:
				MaterialStylizer.play_anim(_anim_player, "idle", 0.08)
			_was_moving = false
			_footstep_timer = 0.0
			_curr_phys_pos = global_position
			scripted_move_finished.emit()
		else:
			var step_dir := diff.normalized()
			var from_npc := Vector2(global_position.x - _scripted_face_target.x, global_position.z - _scripted_face_target.z)
			if from_npc.length() > 0.001 and from_npc.length() < 0.92:
				var out_n := from_npc.normalized()
				var inward := -step_dir.dot(out_n)
				if inward > 0.0:
					# Steer tangentially + slightly outward around NPC cylinder instead of scraping against it
					var tang := Vector2(-out_n.y, out_n.x)
					if tang.dot(step_dir) < 0.0:
						tang = -tang
					step_dir = (tang * 0.82 + out_n * 0.58).normalized()
			var step_spd := clampf(diff.length() / rem_t, 2.1, 4.3)
			velocity.x = step_dir.x * step_spd
			velocity.z = step_dir.y * step_spd
			move_and_slide()
			_curr_phys_pos = global_position
			if _anim_player != null:
				MaterialStylizer.play_anim(_anim_player, "walk", 0.08)
			_update_footsteps(delta, Vector2(velocity.x, velocity.z).length(), false)
		return

	var move_vec := Vector2.ZERO
	var sprint_pressed := false
	var using_demo := false

	if not input_locked:
		if demo_move_dir.length_squared() > 0.001:
			move_vec = demo_move_dir.normalized()
			sprint_pressed = demo_sprint
			using_demo = true
			_latch_active = false
		else:
			move_vec = Input.get_vector("move_left", "move_right", "move_up", "move_down")
			sprint_pressed = Input.is_action_pressed("sprint") or Input.is_key_pressed(KEY_SHIFT)
	else:
		_latch_active = false

	is_running = sprint_pressed and move_vec.length_squared() > 0.01
	var target_speed := RUN_SPEED if is_running else WALK_SPEED

	if move_vec.length_squared() > 0.01:
		var world_dir := Vector3.ZERO
		if using_demo:
			world_dir = Vector3(move_vec.x, 0.0, move_vec.y).normalized()
		else:
			if _latch_active and move_vec.normalized().dot(_latch_raw_input) < 0.85:
				_latch_active = false
			var basis_right := Vector3.RIGHT
			var basis_fwd := Vector3.FORWARD
			if _latch_active:
				basis_right = _latch_cam_right
				basis_fwd = _latch_cam_fwd
			else:
				var ref_cam := active_camera if active_camera != null else get_viewport().get_camera_3d()
				var pair := _extract_cam_horiz_basis(ref_cam)
				basis_right = pair[0]
				basis_fwd = pair[1]
			world_dir = (basis_right * move_vec.x + basis_fwd * (-move_vec.y)).normalized()

		velocity.x = world_dir.x * target_speed
		velocity.z = world_dir.z * target_speed

		if _visual_root != null:
			var target_yaw := atan2(-world_dir.x, -world_dir.z)
			_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, target_yaw, clamp(TURN_SPEED * delta, 0.0, 1.0))
	else:
		_latch_active = false
		velocity.x = move_toward(velocity.x, 0.0, 22.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 22.0 * delta)

	move_and_slide()
	_curr_phys_pos = global_position

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if _anim_player != null:
		if horiz_speed > 4.6:
			MaterialStylizer.play_anim(_anim_player, "run", 0.12)
		elif horiz_speed > 0.25:
			MaterialStylizer.play_anim(_anim_player, "walk", 0.12)
		else:
			MaterialStylizer.play_anim(_anim_player, "idle", 0.15)
	_update_footsteps(delta, horiz_speed, horiz_speed > 4.6)


func _update_footsteps(delta: float, horiz_speed: float, running: bool) -> void:
	if is_on_floor() and horiz_speed > 0.45:
		var interval := clampf(1.38 / horiz_speed, 0.22, 0.42)
		if not _was_moving:
			_footstep_timer = interval * 0.60
		_footstep_timer -= delta
		if _footstep_timer <= 0.0:
			_footstep_timer = interval
			_play_footstep_sfx(running)
		_was_moving = true
	else:
		_was_moving = false
		_footstep_timer = 0.0


func _is_on_wood_surface() -> bool:
	var p := global_position
	var on_south_boardwalk := (p.z >= 10.0 and p.z <= 16.8 and absf(p.x) < 3.6 and p.y >= 0.05)
	var on_sw_inn_deck := (p.x < -10.0 and p.z >= 8.2 and p.z <= 14.0 and p.y >= 0.05)
	return on_south_boardwalk or on_sw_inn_deck


func _play_footstep_sfx(running: bool) -> void:
	_footstep_toggle = not _footstep_toggle
	var key := "footstep_wood" if _is_on_wood_surface() else ("footstep_stone_1" if _footstep_toggle else "footstep_stone_2")
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.call("play_sfx", key, 0.05, -2.0 if running else -5.0)


func _compute_mesh_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var has_any := false
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				var aabb := mi.mesh.get_aabb()
				var xf := Transform3D.IDENTITY
				var p: Node = mi
				while p != null and p != root:
					if p is Node3D:
						xf = (p as Node3D).transform * xf
					p = p.get_parent()
				for i in range(8):
					var pt := xf * aabb.get_endpoint(i)
					if not has_any:
						result = AABB(pt, Vector3.ZERO)
						has_any = true
					else:
						result = result.expand(pt)
		for c in cur.get_children():
			stack.append(c)
	return result
