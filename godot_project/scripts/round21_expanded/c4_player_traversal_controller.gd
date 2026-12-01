extends Node
class_name C4PlayerTraversalController

## Round 21 Stage C4 Playable Third-Person Traversal Controller (Task B Upgraded)
## Drives Aren (CharacterBody3D + VoxelProceduralRig), Lina & Mia trail followers,
## safe read-only body_test_motion step-up, scripted key input & live Key HUD indicator.

const H := preload("res://scripts/round21_expanded/c4_layout_helpers.gd")
const VoxelProceduralRigScript := preload("res://scripts/voxel_r11/voxel_procedural_rig.gd")
const VoxelTownBuilderScript := preload("res://scripts/voxel_r11/voxel_town_builder.gd")

const GLB_AREN := "res://assets/round20_stage2/chars_chibi/voxel_aren_chibi_rigged.glb"
const GLB_LINA := "res://assets/round20_stage2/chars_chibi/voxel_lina_chibi.glb"
const GLB_MIA := "res://assets/round20_stage2/chars_chibi/voxel_mia_chibi.glb"

const HERO_HEIGHT_M := 1.50
const WALK_SPEED := 5.6
const SPRINT_SPEED := 9.2
const JUMP_SPEED := 6.8
const GRAVITY := 20.0

const TIER_SPAWNS := {
	"0m": {"pos": Vector3(-4.0, 0.25, 36.0), "yaw": 180.0, "cam_yaw": 180.0, "label": "0m 河港商业码头"},
	"+12m": {"pos": Vector3(-34.0, 12.5, -10.5), "yaw": -52.0, "cam_yaw": -52.0, "label": "+12m 半山崖道门楼"},
	"+24m": {"pos": Vector3(-4.5, 24.0, 2.5), "yaw": 0.0, "cam_yaw": 0.0, "label": "+24m 风铃镇主广场"},
	"+34m": {"pos": Vector3(26.5, 34.0, -37.5), "yaw": -15.0, "cam_yaw": -15.0, "label": "+34m 东高台圣堂"},
	"+46m": {"pos": Vector3(9.5, 46.0, -51.5), "yaw": 180.0, "cam_yaw": 180.0, "label": "+46m 山顶观景平台"},
}

var player_body: CharacterBody3D = null
var player_cam: Camera3D = null
var hud_layer: CanvasLayer = null
var key_hud_layer: CanvasLayer = null
var companions: Array[Dictionary] = []

var _actors_root: Node3D = null
var _lighting_rig: C4GoldenLightingRig = null
var _collision_builder: C4CollisionBuilder = null
var _camera_pivot: Node3D = null
var _aren_visual: Node3D = null
var _aren_rig: VoxelProceduralRig = null

var _cam_yaw_deg: float = 0.0
var _cam_pitch_deg: float = -14.0
var _cam_dist: float = 6.0
var _cam_fov: float = 56.0
var _active: bool = false
var _manual_physics_only: bool = false
var _manual_armed_ticks: int = 0
var _manual_town_builder: Node = null
var _input_locked: bool = false
var _hud_visible: bool = true
var _key_hud_visible: bool = false
var _mouse_captured: bool = false
var _rmb_dragging: bool = false
var _last_step_y: float = 24.0
var _in_interior_mode: bool = false
var _interior_room_title: String = ""
var _interior_fallback_pos: Vector3 = Vector3(0.0, -80.0, 4.0)
var _cam_target_dist: float = 6.0
var _cam_smooth_dist: float = 6.0
var _cam_smooth_y: float = 24.0
var _has_cam_smooth: bool = false
var _hud_update_accum: float = 0.0
var _prev_key_states: Dictionary = {}
var _occ_states: Dictionary = {}

var _q_motion0: PhysicsTestMotionParameters3D = PhysicsTestMotionParameters3D.new()
var _r_motion0: PhysicsTestMotionResult3D = PhysicsTestMotionResult3D.new()
var _q_motion_up: PhysicsTestMotionParameters3D = PhysicsTestMotionParameters3D.new()
var _r_motion_up: PhysicsTestMotionResult3D = PhysicsTestMotionResult3D.new()
var _q_motion_fwd: PhysicsTestMotionParameters3D = PhysicsTestMotionParameters3D.new()
var _r_motion_fwd: PhysicsTestMotionResult3D = PhysicsTestMotionResult3D.new()
var _q_motion_down: PhysicsTestMotionParameters3D = PhysicsTestMotionParameters3D.new()
var _r_motion_down: PhysicsTestMotionResult3D = PhysicsTestMotionResult3D.new()
var _q_shape: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _q_cap: CapsuleShape3D = CapsuleShape3D.new()
var _q_ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()

var _scripted_enabled: bool = false
var _scripted_keys: Dictionary = {
	"W": false, "A": false, "S": false, "D": false,
	"Shift": false, "Space": false, "E": false,
}
var _scripted_world_dir: Vector3 = Vector3.ZERO
var _scripted_use_world_dir: bool = false
var _scripted_speed_override: float = -1.0
var _key_hud_action_text: String = ""

var _breadcrumbs: Array[Vector3] = []
var _occluders: Array[Dictionary] = []
var _faded_meshes: Array[MeshInstance3D] = []

var _lbl_tier: Label = null
var _lbl_pos: Label = null
var _lbl_hint: Label = null
var _hud_panel: Control = null

var _key_boxes: Dictionary = {}
var _key_labels: Dictionary = {}
var _key_style_idle: StyleBoxFlat = null
var _key_style_active: StyleBoxFlat = null
var _lbl_key_status: Label = null
var _lbl_key_action: Label = null


func setup(
	actors_parent: Node3D,
	lighting_rig: C4GoldenLightingRig,
	collision_builder: C4CollisionBuilder,
	spawn_tier: String = "+24m"
) -> void:
	_actors_root = actors_parent
	_lighting_rig = lighting_rig
	_collision_builder = collision_builder
	if _collision_builder != null:
		_occluders = _collision_builder.registered_occluders

	_clear_existing()
	_spawn_aren_party(spawn_tier)
	_build_hud()
	_build_key_hud()


func set_active(enabled: bool) -> void:
	_active = enabled
	if player_cam != null and enabled:
		player_cam.current = true
	if hud_layer != null:
		hud_layer.visible = enabled and _hud_visible


func set_manual_physics_only(enabled: bool) -> void:
	_manual_physics_only = enabled
	if not enabled:
		_manual_armed_ticks = 0
		_manual_town_builder = null
	if key_hud_layer != null:
		key_hud_layer.visible = enabled and _key_hud_visible


func queue_manual_physics_step(town_builder: Node, ticks: int = 2) -> void:
	_manual_town_builder = town_builder
	_manual_armed_ticks = maxi(0, ticks)


func has_pending_manual_physics_ticks() -> bool:
	return _manual_armed_ticks > 0


func set_input_locked(locked: bool) -> void:
	_input_locked = locked
	if locked and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		_mouse_captured = false


func set_hud_visible(vis: bool) -> void:
	_hud_visible = vis
	if hud_layer != null:
		hud_layer.visible = vis and _active
	if vis:
		_update_hud_labels(0.0, true)


func set_key_hud_visible(vis: bool) -> void:
	_key_hud_visible = vis
	if key_hud_layer != null:
		key_hud_layer.visible = vis
	if vis:
		_update_key_hud()


func set_key_hud_action(action_label: String) -> void:
	_key_hud_action_text = action_label
	_update_key_hud()


func set_scripted_keys(
	enabled: bool,
	keys: Dictionary = {},
	world_dir: Vector3 = Vector3.ZERO,
	use_world_dir: bool = false,
	speed_override: float = -1.0
) -> void:
	_scripted_enabled = enabled
	_scripted_use_world_dir = use_world_dir
	_scripted_world_dir = Vector3(world_dir.x, 0.0, world_dir.z)
	if _scripted_world_dir.length_squared() > 0.0001:
		_scripted_world_dir = _scripted_world_dir.normalized()
	_scripted_speed_override = speed_override
	for k in _scripted_keys.keys():
		_scripted_keys[k] = bool(keys.get(k, false))
	if use_world_dir and _scripted_world_dir.length_squared() > 0.001 and not _has_any_wasd(_scripted_keys):
		var auto_k := compute_keys_from_world_dir(_scripted_world_dir)
		for wk in ["W", "A", "S", "D"]:
			_scripted_keys[wk] = bool(auto_k.get(wk, false))
	_update_key_hud()


func _has_any_wasd(keys: Dictionary) -> bool:
	return bool(keys.get("W", false)) or bool(keys.get("A", false)) or bool(keys.get("S", false)) or bool(keys.get("D", false))


func compute_keys_from_world_dir(world_dir: Vector3) -> Dictionary:
	var out := {"W": false, "A": false, "S": false, "D": false}
	var wd := Vector3(world_dir.x, 0.0, world_dir.z)
	if wd.length_squared() < 0.001:
		return out
	wd = wd.normalized()
	var inv_cam := Basis(Vector3.UP, deg_to_rad(-_cam_yaw_deg))
	var local := inv_cam * wd
	# Forward in camera local is -Z (W), Back is +Z (S), Right is +X (D), Left is -X (A)
	if local.z < -0.30:
		out["W"] = true
	elif local.z > 0.30:
		out["S"] = true
	if local.x > 0.30:
		out["D"] = true
	elif local.x < -0.30:
		out["A"] = true
	return out


func get_active_key_states() -> Dictionary:
	if _scripted_enabled:
		return _scripted_keys.duplicate()
	return {
		"W": Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP),
		"A": Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT),
		"S": Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN),
		"D": Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT),
		"Shift": Input.is_key_pressed(KEY_SHIFT),
		"Space": Input.is_key_pressed(KEY_SPACE),
		"E": Input.is_key_pressed(KEY_E),
	}


func get_current_speed_mps() -> float:
	if player_body == null:
		return 0.0
	return Vector2(player_body.velocity.x, player_body.velocity.z).length()


func set_camera_pose(cam_yaw_deg: float, cam_pitch_deg: float = -14.0, cam_dist: float = 6.0) -> void:
	_cam_yaw_deg = cam_yaw_deg
	_cam_pitch_deg = clampf(cam_pitch_deg, -45.0, 20.0)
	var max_d := 13.5 if _in_interior_mode else 11.5
	_cam_dist = clampf(cam_dist, 3.2, max_d)
	_cam_target_dist = _cam_dist
	_cam_smooth_dist = _cam_dist
	_probe_camera_spring_arm()
	_cam_smooth_dist = _cam_target_dist
	if player_body != null:
		_cam_smooth_y = player_body.global_position.y + 1.32
		_has_cam_smooth = true
	_update_camera_transform(1.0, true)


func steer_camera_yaw(target_yaw_deg: float, dt: float, rate: float = 3.0) -> void:
	_cam_yaw_deg = _lerp_angle_deg(_cam_yaw_deg, target_yaw_deg, minf(1.0, dt * rate))


func set_in_interior_mode(
	in_int: bool,
	room_title: String = "",
	fallback_pos: Vector3 = Vector3(0.0, -80.0, 4.0)
) -> void:
	_in_interior_mode = in_int
	_interior_room_title = room_title
	if in_int:
		_interior_fallback_pos = fallback_pos
		_clear_occluder_fades()
	set_companions_visible(not in_int)
	_update_hud_labels(0.0, true)
	if key_hud_layer != null and key_hud_layer.visible:
		_update_key_hud()


func reset_actor_interpolation() -> void:
	if player_body != null:
		player_body.reset_physics_interpolation()
		_cam_smooth_y = player_body.global_position.y + 1.32
		_has_cam_smooth = true
	for c in companions:
		var cb := c.get("body", null) as CharacterBody3D
		if cb != null:
			cb.reset_physics_interpolation()
	if _camera_pivot != null:
		_camera_pivot.reset_physics_interpolation()
	if player_cam != null:
		player_cam.reset_physics_interpolation()


func step_physics_manual(dt: float, step_companions_flag: bool = true) -> void:
	if player_body == null:
		return
	if not _input_locked:
		_step_player_movement(dt)
	if step_companions_flag and not _in_interior_mode:
		_step_companions(dt)
	_probe_camera_spring_arm()
	_update_camera_transform(dt, true)
	_update_hud_labels(dt)
	_update_key_hud()


func set_companions_visible(vis: bool) -> void:
	for c in companions:
		var cb := c.get("body", null) as CharacterBody3D
		if cb != null:
			cb.visible = vis
			cb.velocity = Vector3.ZERO
			cb.collision_layer = C4CollisionBuilder.LAYER_COMPANION if vis else 0
			cb.collision_mask = (
				C4CollisionBuilder.LAYER_WALKABLE
				| C4CollisionBuilder.LAYER_SOLID
				| C4CollisionBuilder.LAYER_GUARDRAIL
				| C4CollisionBuilder.LAYER_PLAYER
				| C4CollisionBuilder.LAYER_COMPANION
			) if vis else 0


func teleport_to_tier(tier_key: String) -> void:
	var t := TIER_SPAWNS.get(tier_key, TIER_SPAWNS["+24m"]) as Dictionary
	var pos := t["pos"] as Vector3
	var yaw := float(t["yaw"])
	var cyaw := float(t["cam_yaw"])
	snap_player_and_camera(pos, yaw, cyaw, -13.5, 6.0)


func snap_player_and_camera(
	world_pos: Vector3,
	player_yaw_deg: float,
	cam_yaw_deg: float,
	cam_pitch_deg: float = -13.5,
	cam_dist: float = 5.8
) -> void:
	if player_body == null:
		return
	var grounded_pos := _ray_snap_to_floor(world_pos)
	player_body.velocity = Vector3.ZERO
	player_body.global_position = grounded_pos
	player_body.rotation_degrees.y = player_yaw_deg
	player_body.reset_physics_interpolation()
	_last_step_y = grounded_pos.y

	_cam_yaw_deg = cam_yaw_deg
	_cam_pitch_deg = clampf(cam_pitch_deg, -45.0, 20.0)
	var max_d := 13.5 if _in_interior_mode else 11.5
	_cam_dist = clampf(cam_dist, 3.2, max_d)
	_cam_target_dist = _cam_dist
	_cam_smooth_dist = _cam_dist
	_cam_smooth_y = grounded_pos.y + 1.32
	_has_cam_smooth = true
	_clear_occluder_fades()

	if _aren_rig != null:
		_aren_rig.set_motion_state("idle", Vector3.ZERO, true)
		_aren_rig.reset_foot_locks(grounded_pos)

	if not _in_interior_mode:
		var fwd := Basis(Vector3.UP, deg_to_rad(player_yaw_deg)) * Vector3.BACK
		var right := Basis(Vector3.UP, deg_to_rad(player_yaw_deg)) * Vector3.RIGHT
		var candidate_offsets: Array[Vector3] = [
			(-fwd * 1.35) - (right * 0.80),
			(-fwd * 2.05) + (right * 0.85),
			(-fwd * 1.15),
			(fwd * 1.15),
			(right * 1.10),
			(-right * 1.10),
			Vector3.ZERO,
		]
		for ci in range(companions.size()):
			var comp := companions[ci]
			var cb := comp.get("body", null) as CharacterBody3D
			if cb == null:
				continue
			var chosen := grounded_pos
			var start_idx := ci % 2
			for attempt in range(candidate_offsets.size()):
				var off := candidate_offsets[(start_idx + attempt) % candidate_offsets.size()]
				var test_pt := grounded_pos + off
				var hit := _ray_floor_only(Vector3(test_pt.x, test_pt.y + 1.2, test_pt.z), 2.6)
				if not bool(hit["hit"]):
					continue
				var cand := Vector3(test_pt.x, float(hit["y"]), test_pt.z)
				if absf(cand.y - grounded_pos.y) > 1.2:
					continue
				if _is_capsule_clear(cb, cand):
					chosen = cand
					break
			cb.velocity = Vector3.ZERO
			cb.global_position = chosen
			cb.rotation_degrees.y = player_yaw_deg
			cb.reset_physics_interpolation()
			comp["stuck_ticks"] = 0
			var crig := comp.get("rig", null) as VoxelProceduralRig
			if crig != null:
				crig.set_motion_state("idle", Vector3.ZERO, true)
				crig.reset_foot_locks(chosen)

	_breadcrumbs.clear()
	for i in range(12):
		_breadcrumbs.append(grounded_pos)

	_probe_camera_spring_arm()
	_cam_smooth_dist = _cam_target_dist
	_update_camera_transform(1.0, true)
	reset_actor_interpolation()
	_update_hud_labels(0.0, true)


func get_player_camera_pose() -> Dictionary:
	if player_cam == null:
		return {}
	return {
		"cam_pos": player_cam.global_position,
		"player_pos": player_body.global_position if player_body != null else Vector3.ZERO,
		"cam_yaw_deg": _cam_yaw_deg,
		"cam_pitch_deg": _cam_pitch_deg,
		"cam_dist": _cam_dist,
		"fov_deg": player_cam.fov,
	}


func get_tier_label(y: float) -> String:
	if _in_interior_mode or y < -20.0:
		if not _interior_room_title.is_empty():
			return "室内 · %s" % _interior_room_title
		return "建筑室内 (切墙透视)"
	elif y < 6.0:
		return "0m 河港码头"
	elif y < 18.0:
		return "+12m 半山崖道"
	elif y < 30.0:
		return "+24m 主广场"
	elif y < 41.0:
		return "+34m 圣堂高台"
	return "+46m 山顶观景台"


func _clear_existing() -> void:
	for c in companions:
		var cb := c.get("body", null) as Node
		if is_instance_valid(cb):
			cb.queue_free()
	companions.clear()
	if is_instance_valid(player_body):
		player_body.queue_free()
	player_body = null
	player_cam = null
	if is_instance_valid(hud_layer):
		hud_layer.queue_free()
	hud_layer = null
	if is_instance_valid(key_hud_layer):
		key_hud_layer.queue_free()
	key_hud_layer = null
	_occ_states.clear()
	_prev_key_states.clear()
	_faded_meshes.clear()


func _configure_character_body(body: CharacterBody3D) -> void:
	body.wall_min_slide_angle = 0.0
	body.floor_max_angle = deg_to_rad(48.0)
	body.floor_snap_length = 0.28
	body.safe_margin = 0.015
	body.floor_stop_on_slope = true
	body.floor_block_on_wall = false


func _spawn_aren_party(spawn_tier: String) -> void:
	var sp := TIER_SPAWNS.get(spawn_tier, TIER_SPAWNS["+24m"]) as Dictionary
	var spawn_pos := sp["pos"] as Vector3
	var spawn_yaw := float(sp["yaw"])

	player_body = CharacterBody3D.new()
	player_body.name = "PlayerAren"
	player_body.collision_layer = C4CollisionBuilder.LAYER_PLAYER
	player_body.collision_mask = C4CollisionBuilder.LAYER_WALKABLE | C4CollisionBuilder.LAYER_SOLID | C4CollisionBuilder.LAYER_NPC | C4CollisionBuilder.LAYER_GUARDRAIL
	_configure_character_body(player_body)
	player_body.position = spawn_pos
	player_body.rotation_degrees.y = spawn_yaw
	_actors_root.add_child(player_body)

	var pcol := CollisionShape3D.new()
	var pcap := CapsuleShape3D.new()
	pcap.radius = 0.34
	pcap.height = HERO_HEIGHT_M
	pcol.shape = pcap
	pcol.position = Vector3(0.0, HERO_HEIGHT_M * 0.5, 0.0)
	player_body.add_child(pcol)

	var aren_res := _load_and_scale_char_glb(GLB_AREN, "ArenVisual")
	_aren_visual = aren_res["node"] as Node3D
	if _aren_visual != null:
		player_body.add_child(_aren_visual)
		_aren_rig = VoxelProceduralRigScript.new()
		_aren_rig.name = "ArenProceduralRig"
		_aren_visual.add_child(_aren_rig)
		_aren_rig.setup(_aren_visual, aren_res["meta"] as Dictionary, Callable(self, "_sample_ground_y_for_rig"))

	_camera_pivot = Node3D.new()
	_camera_pivot.name = "PlayerCameraPivot"
	_camera_pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_actors_root.add_child(_camera_pivot)

	player_cam = Camera3D.new()
	player_cam.name = "PlayerThirdPersonCamera"
	player_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	player_cam.fov = _cam_fov
	player_cam.near = 0.12
	player_cam.far = 640.0
	_camera_pivot.add_child(player_cam)

	var comp_defs := [
		["LinaCompanion", GLB_LINA],
		["MiaCompanion", GLB_MIA],
	]
	for cd in comp_defs:
		var cbody := CharacterBody3D.new()
		cbody.name = str(cd[0])
		cbody.collision_layer = C4CollisionBuilder.LAYER_COMPANION
		cbody.collision_mask = C4CollisionBuilder.LAYER_WALKABLE | C4CollisionBuilder.LAYER_SOLID | C4CollisionBuilder.LAYER_GUARDRAIL | C4CollisionBuilder.LAYER_PLAYER | C4CollisionBuilder.LAYER_COMPANION
		_configure_character_body(cbody)
		cbody.position = spawn_pos + Vector3(1.4, 0.0, 1.4)
		_actors_root.add_child(cbody)

		var ccol := CollisionShape3D.new()
		var ccap := CapsuleShape3D.new()
		ccap.radius = 0.28
		ccap.height = HERO_HEIGHT_M
		ccol.shape = ccap
		ccol.position = Vector3(0.0, HERO_HEIGHT_M * 0.5, 0.0)
		cbody.add_child(ccol)

		var cres := _load_and_scale_char_glb(str(cd[1]), "%sVisual" % str(cd[0]))
		var cvis := cres["node"] as Node3D
		var crig: VoxelProceduralRig = null
		if cvis != null:
			cbody.add_child(cvis)
			crig = VoxelProceduralRigScript.new()
			crig.name = "%sRig" % str(cd[0])
			cvis.add_child(crig)
			crig.setup(cvis, cres["meta"] as Dictionary, Callable(self, "_sample_ground_y_for_rig"))
		companions.append({"name": str(cd[0]), "body": cbody, "visual": cvis, "rig": crig, "stuck_ticks": 0})

	snap_player_and_camera(spawn_pos, spawn_yaw, float(sp["cam_yaw"]), -14.0, 6.0)


func _load_and_scale_char_glb(res_path: String, node_name: String) -> Dictionary:
	var inst := H.load_glb_node(res_path)
	if inst == null:
		return {"node": null, "meta": {}}
	inst.name = node_name
	VoxelTownBuilderScript.apply_voxel_material_standards(inst, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	var aabb := H.compute_node_aabb(inst)
	if aabb.size.y > 0.1:
		var sc := HERO_HEIGHT_M / aabb.size.y
		inst.scale = Vector3.ONE * sc
		inst.position.y -= aabb.position.y * sc
	var meta: Dictionary = {}
	var meta_path := res_path.get_basename() + ".meta.json"
	if FileAccess.file_exists(meta_path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
		if parsed is Dictionary:
			meta = parsed as Dictionary
	return {"node": inst, "meta": meta}


func _sample_ground_y_for_rig(world_pt: Vector3, fallback_y: float) -> float:
	if player_body == null or not player_body.is_inside_tree():
		return fallback_y
	var hit := _ray_floor_only(Vector3(world_pt.x, world_pt.y + 0.65, world_pt.z), 1.4)
	return float(hit["y"]) if bool(hit["hit"]) else fallback_y


func _ray_snap_to_floor(world_pos: Vector3) -> Vector3:
	if player_body == null or not player_body.is_inside_tree():
		return world_pos
	var hit := _ray_floor_only(Vector3(world_pos.x, world_pos.y + 1.4, world_pos.z), 3.2)
	if bool(hit["hit"]):
		return Vector3(world_pos.x, float(hit["y"]), world_pos.z)
	return world_pos


func _ray_floor_only(origin: Vector3, dist_m: float) -> Dictionary:
	var world := player_body.get_world_3d()
	if world == null:
		return {"hit": false, "y": origin.y}
	var space := world.direct_space_state
	if space == null:
		return {"hit": false, "y": origin.y}
	_q_ray.from = origin
	_q_ray.to = origin + Vector3.DOWN * dist_m
	_q_ray.collision_mask = C4CollisionBuilder.LAYER_WALKABLE | C4CollisionBuilder.LAYER_SOLID
	_q_ray.collide_with_areas = false
	_q_ray.collide_with_bodies = true
	_q_ray.hit_from_inside = false
	_q_ray.exclude = []
	var res := space.intersect_ray(_q_ray)
	if res.is_empty():
		return {"hit": false, "y": origin.y}
	return {"hit": true, "y": (res["position"] as Vector3).y}


func _is_capsule_clear(body: CharacterBody3D, foot_pos: Vector3) -> bool:
	var world := body.get_world_3d()
	if world == null or world.direct_space_state == null:
		return true
	var cap := _get_body_capsule_shape(body)
	if cap == null:
		return true
	_q_cap.radius = maxf(0.10, cap.radius)
	_q_cap.height = maxf(0.50, cap.height - 0.04)
	_q_shape.shape = _q_cap
	_q_shape.transform = Transform3D(Basis.IDENTITY, foot_pos + Vector3(0.0, cap.height * 0.5 + 0.02, 0.0))
	_q_shape.collision_mask = C4CollisionBuilder.LAYER_SOLID | C4CollisionBuilder.LAYER_GUARDRAIL
	_q_shape.exclude = [body.get_rid()]
	return world.direct_space_state.intersect_shape(_q_shape, 1).is_empty()


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_H:
			set_hud_visible(not _hud_visible)
			return
		if kc == KEY_ESCAPE:
			_mouse_captured = not _mouse_captured
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED if _mouse_captured else Input.MOUSE_MODE_VISIBLE)
			return
		if _input_locked:
			return
		match kc:
			KEY_1:
				if not _in_interior_mode:
					teleport_to_tier("0m")
			KEY_2:
				if not _in_interior_mode:
					teleport_to_tier("+12m")
			KEY_3:
				if not _in_interior_mode:
					teleport_to_tier("+24m")
			KEY_4:
				if not _in_interior_mode:
					teleport_to_tier("+34m")
			KEY_5:
				if not _in_interior_mode:
					teleport_to_tier("+46m")
			KEY_B:
				if not _in_interior_mode:
					teleport_to_tier("+24m")
			KEY_C:
				if player_body != null:
					_cam_yaw_deg = player_body.rotation_degrees.y
	if _input_locked:
		return
	var max_cam_d := 13.5 if _in_interior_mode else 11.5
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_rmb_dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_cam_dist = clampf(_cam_dist - 0.55, 3.2, max_cam_d)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_cam_dist = clampf(_cam_dist + 0.55, 3.2, max_cam_d)
	elif event is InputEventMouseMotion and (_mouse_captured or _rmb_dragging):
		var mm := event as InputEventMouseMotion
		_cam_yaw_deg -= mm.relative.x * 0.24
		_cam_pitch_deg = clampf(_cam_pitch_deg - mm.relative.y * 0.18, -42.0, 18.0)


func _physics_process(dt: float) -> void:
	if _manual_physics_only:
		if _manual_armed_ticks > 0 and _active and player_body != null:
			_manual_armed_ticks -= 1
			if _manual_town_builder != null and _manual_town_builder.has_method("step_physics_animations"):
				_manual_town_builder.call("step_physics_animations", dt)
			step_physics_manual(dt, true)
		return
	if not _active or player_body == null:
		return
	if not _input_locked:
		_step_player_movement(dt)
	if not _in_interior_mode:
		_step_companions(dt)
	_probe_camera_spring_arm()
	_update_hud_labels(dt)
	_update_key_hud()


func _process(dt: float) -> void:
	if not _active or _manual_physics_only or player_body == null:
		return
	if not _input_locked and not _scripted_enabled:
		if Input.is_key_pressed(KEY_Q):
			_cam_yaw_deg += 85.0 * dt
		if Input.is_key_pressed(KEY_R):
			_cam_yaw_deg -= 85.0 * dt
	_update_camera_transform(dt, false)


func _step_player_movement(dt: float) -> void:
	if _manual_physics_only and not _scripted_enabled:
		if Input.is_key_pressed(KEY_Q):
			_cam_yaw_deg += 85.0 * dt
		if Input.is_key_pressed(KEY_R):
			_cam_yaw_deg -= 85.0 * dt

	var wish_dir := Vector3.ZERO
	var sprinting := false
	var jump_pressed := false

	if _scripted_enabled:
		sprinting = bool(_scripted_keys.get("Shift", false))
		jump_pressed = bool(_scripted_keys.get("Space", false))
		if _scripted_use_world_dir:
			wish_dir = _scripted_world_dir
		else:
			var smx := 0.0
			var smz := 0.0
			if bool(_scripted_keys.get("A", false)):
				smx -= 1.0
			if bool(_scripted_keys.get("D", false)):
				smx += 1.0
			if bool(_scripted_keys.get("W", false)):
				smz -= 1.0
			if bool(_scripted_keys.get("S", false)):
				smz += 1.0
			var sinp := Vector2(smx, smz)
			if sinp.length_squared() > 1.0:
				sinp = sinp.normalized()
			var scb := Basis(Vector3.UP, deg_to_rad(_cam_yaw_deg))
			wish_dir = scb * Vector3(sinp.x, 0.0, sinp.y)
			wish_dir.y = 0.0
	else:
		var move_x := 0.0
		var move_z := 0.0
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			move_x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			move_x += 1.0
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			move_z -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			move_z += 1.0
		var input_dir := Vector2(move_x, move_z)
		if input_dir.length_squared() > 1.0:
			input_dir = input_dir.normalized()
		var cam_basis := Basis(Vector3.UP, deg_to_rad(_cam_yaw_deg))
		wish_dir = cam_basis * Vector3(input_dir.x, 0.0, input_dir.y)
		wish_dir.y = 0.0
		sprinting = Input.is_key_pressed(KEY_SHIFT)
		jump_pressed = Input.is_key_pressed(KEY_SPACE)

	if wish_dir.length_squared() > 0.001:
		wish_dir = wish_dir.normalized()
		var target_yaw := rad_to_deg(atan2(wish_dir.x, wish_dir.z))
		player_body.rotation_degrees.y = _lerp_angle_deg(player_body.rotation_degrees.y, target_yaw, minf(1.0, dt * 12.0))

	var spd := (_scripted_speed_override if (_scripted_enabled and _scripted_speed_override > 0.0) else (SPRINT_SPEED if sprinting else WALK_SPEED))
	player_body.velocity.x = wish_dir.x * spd
	player_body.velocity.z = wish_dir.z * spd

	if player_body.is_on_floor():
		if jump_pressed:
			player_body.velocity.y = JUMP_SPEED
		else:
			player_body.velocity.y = 0.0
	else:
		player_body.velocity.y -= GRAVITY * dt

	_move_body_with_step_up(player_body, dt)

	if not _in_interior_mode:
		if player_body.global_position.y < -6.0:
			teleport_to_tier("+24m")
			return
	else:
		if player_body.global_position.y < -95.0:
			snap_player_and_camera(_interior_fallback_pos, 180.0, 0.0, -34.0, _cam_dist)
			return

	var prev_crumb := _breadcrumbs[0] if not _breadcrumbs.is_empty() else Vector3.ZERO
	if player_body.global_position.distance_to(prev_crumb) > 0.35:
		if _is_capsule_clear(player_body, player_body.global_position):
			_breadcrumbs.push_front(player_body.global_position)
			if _breadcrumbs.size() > 36:
				_breadcrumbs.pop_back()

	if _aren_rig != null:
		var hspeed := Vector2(player_body.velocity.x, player_body.velocity.z).length()
		if not player_body.is_on_floor():
			_aren_rig.set_motion_state("jump", player_body.velocity, false)
		elif hspeed > SPRINT_SPEED * 0.72:
			_aren_rig.set_motion_state("run", player_body.velocity, true)
		elif hspeed > 0.25:
			_aren_rig.set_motion_state("walk", player_body.velocity, true)
		else:
			_aren_rig.set_motion_state("idle", Vector3.ZERO, true)
		_aren_rig.update_rig(dt, player_body.global_position, player_body.rotation_degrees.y, player_body.velocity, player_body.is_on_floor())


func _get_body_capsule_shape(body: CharacterBody3D) -> CapsuleShape3D:
	for ch in body.get_children():
		if ch is CollisionShape3D and (ch as CollisionShape3D).shape is CapsuleShape3D:
			return (ch as CollisionShape3D).shape as CapsuleShape3D
	return null


func _move_body_with_step_up(body: CharacterBody3D, dt: float) -> void:
	## Safe read-only PhysicsServer3D.body_test_motion step-up:
	##   - Only steps up onto LAYER_WALKABLE with floor normal ny >= 0.72 and 0.015 < dy <= 0.30m
	##   - Aborts immediately if upward 0.32m collides, elevated forward collides (wall!), or landing overlaps SOLID|GUARDRAIL
	##   - Every frame executes AT MOST ONE clean move_and_slide() (never pushes player into walls)
	var hvel := Vector3(body.velocity.x, 0.0, body.velocity.z)
	if not body.is_on_floor() or hvel.length_squared() < 0.01:
		body.move_and_slide()
		return

	var orig_tf := body.global_transform
	var orig_vel := body.velocity
	var h_motion := hvel * dt
	var step_dir := hvel.normalized()

	_q_motion0.from = orig_tf
	_q_motion0.motion = h_motion
	_q_motion0.margin = body.safe_margin
	if not PhysicsServer3D.body_test_motion(body.get_rid(), _q_motion0, _r_motion0):
		body.move_and_slide()
		return

	var n0 := _r_motion0.get_collision_normal(0)
	if n0.y >= 0.72:
		body.move_and_slide()
		return

	var try_dirs: Array[Vector3] = [step_dir]
	var col0_obj := _r_motion0.get_collider(0)
	var col0_layer := (col0_obj as CollisionObject3D).collision_layer if col0_obj is CollisionObject3D else 0
	if (col0_layer & C4CollisionBuilder.LAYER_WALKABLE) == 0:
		var n_flat := Vector3(n0.x, 0.0, n0.z).normalized()
		if n_flat.length_squared() > 0.01:
			var slide_v := hvel - n_flat * hvel.dot(n_flat)
			if slide_v.length() > hvel.length() * 0.25:
				try_dirs.append(slide_v.normalized())

	for cand_dir in try_dirs:
		if _try_safe_step_up_motion(body, orig_tf, cand_dir, hvel.length() * dt, _r_motion0.get_travel()):
			body.velocity = Vector3(orig_vel.x, 0.0, orig_vel.z)
			body.move_and_slide()
			return

	body.global_transform = orig_tf
	body.velocity = orig_vel
	body.move_and_slide()


func _try_safe_step_up_motion(
	body: CharacterBody3D,
	orig_tf: Transform3D,
	cand_dir: Vector3,
	horiz_dist: float,
	base_travel: Vector3
) -> bool:
	_q_motion_up.from = orig_tf
	_q_motion_up.motion = Vector3(0.0, 0.32, 0.0)
	_q_motion_up.margin = body.safe_margin
	var hit_up := PhysicsServer3D.body_test_motion(body.get_rid(), _q_motion_up, _r_motion_up)
	var up_avail := _r_motion_up.get_travel().y if hit_up else 0.32
	if up_avail < 0.08:
		return false
	var up_tf := orig_tf.translated(Vector3(0.0, up_avail, 0.0))

	var probe_dist := maxf(horiz_dist + 0.04, 0.14)
	_q_motion_fwd.from = up_tf
	_q_motion_fwd.motion = cand_dir * probe_dist
	_q_motion_fwd.margin = body.safe_margin
	var hit_fwd := PhysicsServer3D.body_test_motion(body.get_rid(), _q_motion_fwd, _r_motion_fwd)
	if hit_fwd:
		var fwd_moved := _r_motion_fwd.get_travel().dot(cand_dir)
		var base_moved := base_travel.dot(cand_dir)
		if _r_motion_fwd.get_collision_normal(0).y < 0.60 and fwd_moved <= base_moved + 0.03:
			return false
		if fwd_moved < 0.04:
			return false
	var fwd_travel := _r_motion_fwd.get_travel() if hit_fwd else (cand_dir * probe_dist)
	var top_tf := up_tf.translated(fwd_travel)

	_q_motion_down.from = top_tf
	_q_motion_down.motion = Vector3(0.0, -(up_avail + 0.04), 0.0)
	_q_motion_down.margin = body.safe_margin
	if not PhysicsServer3D.body_test_motion(body.get_rid(), _q_motion_down, _r_motion_down):
		return false
	var dn_norm := _r_motion_down.get_collision_normal(0)
	if dn_norm.y < 0.72:
		return false
	var col_down := _r_motion_down.get_collider(0)
	if not (col_down is CollisionObject3D):
		return false
	if (((col_down as CollisionObject3D).collision_layer) & C4CollisionBuilder.LAYER_WALKABLE) == 0:
		return false

	var landing_y := top_tf.origin.y + _r_motion_down.get_travel().y
	var dy := landing_y - orig_tf.origin.y
	if dy <= 0.015 or dy > 0.30:
		return false

	var world := body.get_world_3d()
	if world == null or world.direct_space_state == null:
		return false
	var cand_land := Vector3(orig_tf.origin.x + fwd_travel.x, landing_y + 0.005, orig_tf.origin.z + fwd_travel.z)
	var cap_shape := _get_body_capsule_shape(body)
	if cap_shape != null:
		_q_cap.radius = maxf(0.10, cap_shape.radius)
		_q_cap.height = maxf(0.50, cap_shape.height - 0.02)
		_q_shape.shape = _q_cap
		_q_shape.transform = Transform3D(Basis.IDENTITY, cand_land + Vector3(0.0, cap_shape.height * 0.5, 0.0))
		_q_shape.collision_mask = C4CollisionBuilder.LAYER_SOLID | C4CollisionBuilder.LAYER_GUARDRAIL
		_q_shape.exclude = [body.get_rid()]
		if not world.direct_space_state.intersect_shape(_q_shape, 1).is_empty():
			return false

	body.global_position.y = landing_y + 0.004
	return true


func _step_companions(dt: float) -> void:
	if _breadcrumbs.is_empty() or player_body == null:
		return
	var crumb_indices := [3, 6]
	var ppos := player_body.global_position

	for ci in range(companions.size()):
		var comp := companions[ci]
		var cb := comp.get("body", null) as CharacterBody3D
		if cb == null or not cb.visible:
			continue
		var idx := mini(crumb_indices[ci % crumb_indices.size()], _breadcrumbs.size() - 1)
		var base_target := _breadcrumbs[idx]
		var p_fwd := Vector3(sin(deg_to_rad(player_body.rotation_degrees.y)), 0.0, cos(deg_to_rad(player_body.rotation_degrees.y))).normalized()
		var p_right := Vector3(p_fwd.z, 0.0, -p_fwd.x).normalized()
		var flank_sgn := -1.0 if (ci % 2 == 0) else 1.0
		var target := base_target - p_fwd * (0.55 + float(ci) * 0.35) + p_right * (flank_sgn * 0.72)
		var diff := target - cb.global_position
		var horiz := Vector2(diff.x, diff.z)
		var dist := horiz.length()

		if absf(diff.y) > 4.2 or dist > 11.0 or not _is_capsule_clear(cb, cb.global_position):
			var safe_pt := _ray_snap_to_floor(target)
			if not _is_companion_spot_clear(cb, ci, safe_pt, ppos, 0.56):
				safe_pt = _find_clear_companion_spot(cb, ci, ppos, (p_right * flank_sgn - p_fwd * 0.6).normalized(), 0.56, safe_pt)
			cb.global_position = safe_pt
			cb.velocity = Vector3.ZERO
			cb.reset_physics_interpolation()
			comp["stuck_ticks"] = 0
			continue

		var to_aren_v := Vector2(cb.global_position.x - ppos.x, cb.global_position.z - ppos.z)
		var d_aren := to_aren_v.length()
		var desired_vel := Vector3.ZERO
		if dist > 0.82 and d_aren > 1.05:
			var dir := Vector3(horiz.x, 0.0, horiz.y).normalized()
			var spd := clampf(dist * 4.2, 2.6, SPRINT_SPEED * 1.02)
			desired_vel = dir * spd

		# Smooth personal-space avoidance without sudden reversal velocity whips
		var sep := Vector3.ZERO
		if d_aren < 0.88 and absf(cb.global_position.y - ppos.y) < 1.1:
			var push_a := to_aren_v.normalized() if d_aren > 0.0001 else Vector2(p_right.x * flank_sgn, p_right.z * flank_sgn)
			var push_spd := clampf((0.88 - d_aren) * 8.0 + 1.6, 1.6, 4.5)
			sep += Vector3(push_a.x, 0.0, push_a.y) * push_spd
		for cj in range(companions.size()):
			if cj == ci:
				continue
			var ob := companions[cj].get("body", null) as CharacterBody3D
			if ob == null or not ob.visible:
				continue
			var to_other := Vector2(cb.global_position.x - ob.global_position.x, cb.global_position.z - ob.global_position.z)
			var d_oth := to_other.length()
			if d_oth < 0.72 and absf(cb.global_position.y - ob.global_position.y) < 1.1:
				var push_o := to_other.normalized() if d_oth > 0.0001 else Vector2(-p_right.x if ci == 0 else p_right.x, -p_right.z if ci == 0 else p_right.z)
				sep += Vector3(push_o.x, 0.0, push_o.y) * clampf((0.72 - d_oth) * 7.5 + 1.4, 1.4, 4.0)

		var combined_h := Vector3(desired_vel.x + sep.x, 0.0, desired_vel.z + sep.z)
		var vel_k := minf(1.0, dt * 14.0)
		cb.velocity.x = lerpf(cb.velocity.x, combined_h.x, vel_k)
		cb.velocity.z = lerpf(cb.velocity.z, combined_h.z, vel_k)
		# Rotate facing ONLY along genuine follow travel (desired_vel), never 180-deg whip-spins from separation nudges
		if desired_vel.length_squared() > 0.25:
			cb.rotation_degrees.y = _lerp_angle_deg(cb.rotation_degrees.y, rad_to_deg(atan2(desired_vel.x, desired_vel.z)), minf(1.0, dt * 9.0))

		if cb.is_on_floor():
			cb.velocity.y = 0.0
		else:
			cb.velocity.y -= GRAVITY * dt

		var before_p := cb.global_position
		_move_body_with_step_up(cb, dt)

		# If Aren abruptly turned/sprinted onto companion, slide companion cleanly to clear walkable space (>= 0.46m from Aren & siblings)
		var min_sep := 0.46
		if not _is_companion_spot_clear(cb, ci, cb.global_position, ppos, min_sep):
			var to_a2 := Vector2(cb.global_position.x - ppos.x, cb.global_position.z - ppos.z)
			var base_dir := Vector3(to_a2.x, 0.0, to_a2.y).normalized() if to_a2.length_squared() > 0.0001 else (p_right * flank_sgn - p_fwd * 0.6).normalized()
			cb.global_position = _find_clear_companion_spot(cb, ci, ppos, base_dir, min_sep, cb.global_position)
			cb.reset_physics_interpolation()

		if dist > 1.35 and cb.global_position.distance_to(before_p) < 0.01:
			var st_k := int(comp.get("stuck_ticks", 0)) + 1
			comp["stuck_ticks"] = st_k
			if st_k > 32:
				cb.global_position = _find_clear_companion_spot(cb, ci, ppos, (p_right * flank_sgn - p_fwd * 0.6).normalized(), 0.54, cb.global_position)
				cb.reset_physics_interpolation()
				comp["stuck_ticks"] = 0
		else:
			comp["stuck_ticks"] = 0

		var crig := comp.get("rig", null) as VoxelProceduralRig
		if crig != null:
			var chs := Vector2(cb.velocity.x, cb.velocity.z).length()
			if chs > WALK_SPEED * 1.1:
				crig.set_motion_state("run", cb.velocity, cb.is_on_floor())
			elif chs > 0.25:
				crig.set_motion_state("walk", cb.velocity, cb.is_on_floor())
			else:
				crig.set_motion_state("idle", Vector3.ZERO, cb.is_on_floor())
			crig.update_rig(dt, cb.global_position, cb.rotation_degrees.y, cb.velocity, cb.is_on_floor())


func _is_companion_spot_clear(cb: CharacterBody3D, ci: int, cand: Vector3, ppos: Vector3, min_sep: float) -> bool:
	if not _is_capsule_clear(cb, cand):
		return false
	if Vector2(cand.x - ppos.x, cand.z - ppos.z).length() < min_sep and absf(cand.y - ppos.y) < 1.0:
		return false
	for cj in range(ci):
		var ob := companions[cj].get("body", null) as CharacterBody3D
		if ob != null and ob.visible and Vector2(cand.x - ob.global_position.x, cand.z - ob.global_position.z).length() < min_sep and absf(cand.y - ob.global_position.y) < 1.0:
			return false
	return true


func _find_clear_companion_spot(cb: CharacterBody3D, ci: int, ppos: Vector3, base_dir: Vector3, min_sep: float, fallback: Vector3) -> Vector3:
	for dist_r_v in [0.56, 0.76, 0.98, 1.24]:
		var dist_r := float(dist_r_v)
		for ang_deg_v in [0.0, 45.0, -45.0, 90.0, -90.0, 135.0, -135.0, 180.0]:
			var rot_dir := base_dir.rotated(Vector3.UP, deg_to_rad(float(ang_deg_v)))
			var tp := Vector3(ppos.x + rot_dir.x * dist_r, ppos.y, ppos.z + rot_dir.z * dist_r)
			var f_chk := _ray_floor_only(tp + Vector3(0.0, 1.1, 0.0), 2.4)
			if not bool(f_chk["hit"]) or absf(float(f_chk["y"]) - ppos.y) > 1.25:
				continue
			var snap_pt := Vector3(tp.x, float(f_chk["y"]), tp.z)
			if _is_companion_spot_clear(cb, ci, snap_pt, ppos, min_sep):
				return snap_pt
	return fallback


func _probe_camera_spring_arm() -> void:
	if player_body == null:
		return
	if _in_interior_mode:
		_cam_target_dist = _cam_dist
		return
	var target_pt := player_body.global_position + Vector3(0.0, 1.32, 0.0)
	var yaw_r := deg_to_rad(_cam_yaw_deg)
	var pitch_r := deg_to_rad(_cam_pitch_deg)
	var back_dir := Vector3(sin(yaw_r) * cos(pitch_r), -sin(pitch_r), cos(yaw_r) * cos(pitch_r)).normalized()
	var ideal_cam_pos := target_pt + back_dir * _cam_dist
	var desired := _cam_dist
	if player_body.is_inside_tree():
		var world := player_body.get_world_3d()
		if world != null and world.direct_space_state != null:
			_q_ray.from = target_pt
			_q_ray.to = ideal_cam_pos
			_q_ray.collision_mask = C4CollisionBuilder.LAYER_CAMERA_WALL
			_q_ray.collide_with_areas = false
			_q_ray.collide_with_bodies = true
			_q_ray.hit_from_inside = false
			_q_ray.exclude = []
			var hit := world.direct_space_state.intersect_ray(_q_ray)
			if not hit.is_empty():
				var hp := hit["position"] as Vector3
				var d_hit := target_pt.distance_to(hp)
				desired = maxf(1.35, minf(_cam_dist, d_hit - 0.35))
	_cam_target_dist = desired


func _update_camera_transform(dt: float, force_raw: bool = false) -> void:
	if player_body == null or player_cam == null or _camera_pivot == null:
		return
	var body_origin := player_body.global_position if force_raw else player_body.get_global_transform_interpolated().origin
	var raw_y := body_origin.y + 1.32
	if force_raw or not _has_cam_smooth or absf(raw_y - _cam_smooth_y) > 3.5:
		_cam_smooth_y = raw_y
		_has_cam_smooth = true
	else:
		_cam_smooth_y = lerpf(_cam_smooth_y, raw_y, 1.0 - exp(-18.0 * clampf(dt, 0.0, 0.05)))

	var target_pt := Vector3(body_origin.x, _cam_smooth_y, body_origin.z)
	_camera_pivot.global_position = target_pt

	var goal_dist := _cam_dist if _in_interior_mode else _cam_target_dist
	if force_raw:
		_cam_smooth_dist = goal_dist
	else:
		var rate := 26.0 if goal_dist < _cam_smooth_dist else 8.0
		_cam_smooth_dist = lerpf(_cam_smooth_dist, goal_dist, 1.0 - exp(-rate * clampf(dt, 0.0, 0.05)))

	var yaw_r := deg_to_rad(_cam_yaw_deg)
	var pitch_r := deg_to_rad(_cam_pitch_deg)
	var back_dir := Vector3(sin(yaw_r) * cos(pitch_r), -sin(pitch_r), cos(yaw_r) * cos(pitch_r)).normalized()
	var safe_pos := target_pt + back_dir * _cam_smooth_dist

	player_cam.global_position = safe_pos
	player_cam.look_at(target_pt, Vector3.UP)
	if _lighting_rig != null:
		_lighting_rig.sync_sky_camera_dir(safe_pos, target_pt)
	_update_occluders(safe_pos, target_pt)
	_step_occluder_fades(1.0 if force_raw else clampf(dt, 0.0, 0.05))


func _segment_intersects_aabb(p0: Vector3, p1: Vector3, box: AABB) -> bool:
	var d := p1 - p0
	var t_min := 0.0
	var t_max := 1.0
	var bmin := box.position
	var bmax := box.end
	for axis in range(3):
		var o := p0[axis]
		var dir := d[axis]
		if absf(dir) < 1e-6:
			if o < bmin[axis] or o > bmax[axis]:
				return false
		else:
			var inv := 1.0 / dir
			var t1 := (bmin[axis] - o) * inv
			var t2 := (bmax[axis] - o) * inv
			if t1 > t2:
				var tmp := t1
				t1 = t2
				t2 = tmp
			t_min = maxf(t_min, t1)
			t_max = minf(t_max, t2)
			if t_min > t_max:
				return false
	return t_max >= 0.0 and t_min <= 1.0


func _update_occluders(cam_pos: Vector3, target_pt: Vector3) -> void:
	for occ_id in _occ_states.keys():
		(_occ_states[occ_id] as Dictionary)["occluding"] = false

	if _in_interior_mode:
		return
	var cam_dist := cam_pos.distance_to(target_pt)
	if cam_dist < 1.5:
		return
	for occ in _occluders:
		var bid := str(occ.get("id", ""))
		if bid.is_empty():
			continue
		var hit_occ := false
		if occ.has("aabb") and occ["aabb"] is AABB:
			var aabb := occ["aabb"] as AABB
			if not (cam_pos.y > aabb.end.y and target_pt.y > aabb.end.y):
				hit_occ = _segment_intersects_aabb(cam_pos, target_pt, aabb)
		if hit_occ:
			var st: Dictionary = _occ_states.get(bid, {}) as Dictionary
			if st.is_empty():
				st = {"meshes": occ["meshes"], "alpha": 0.0, "hold": 0.15, "occluding": true}
				_occ_states[bid] = st
			else:
				st["occluding"] = true
				st["hold"] = 0.15


func _step_occluder_fades(dt: float) -> void:
	if _occ_states.is_empty():
		return
	var to_remove: Array[String] = []
	var k := 1.0 if dt >= 0.99 else (1.0 - exp(-8.0 * dt))
	for bid_v in _occ_states.keys():
		var bid := str(bid_v)
		var st := _occ_states[bid] as Dictionary
		var occ_now := bool(st.get("occluding", false))
		var hold := float(st.get("hold", 0.0))
		if not occ_now:
			hold = maxf(0.0, hold - dt)
			st["hold"] = hold
		var want_fade := occ_now or hold > 0.0
		var target_a := 0.58 if want_fade else 0.0
		var prev_a := float(st.get("alpha", 0.0))
		var cur_a := lerpf(prev_a, target_a, k)
		if absf(cur_a - target_a) < 0.008:
			cur_a = target_a
		if absf(cur_a - prev_a) > 0.002 or (not want_fade and cur_a <= 0.005):
			st["alpha"] = cur_a
			for m in (st["meshes"] as Array):
				var mi := m as MeshInstance3D
				if is_instance_valid(mi):
					mi.transparency = cur_a
		if not want_fade and cur_a <= 0.005:
			for m in (st["meshes"] as Array):
				var mi := m as MeshInstance3D
				if is_instance_valid(mi):
					mi.transparency = 0.0
			to_remove.append(bid)
	for bid in to_remove:
		_occ_states.erase(bid)


func _clear_occluder_fades() -> void:
	for bid_v in _occ_states.keys():
		var st := _occ_states[bid_v] as Dictionary
		for m in (st["meshes"] as Array):
			var mi := m as MeshInstance3D
			if is_instance_valid(mi):
				mi.transparency = 0.0
	_occ_states.clear()


func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.name = "R21PlayerHUD"
	hud_layer.layer = 10
	_actors_root.add_child(hud_layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(20, 20)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.08, 0.06, 0.76)
	sb.border_color = Color("#D8B86A")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", sb)
	hud_layer.add_child(panel)
	_hud_panel = panel

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "晨风镇 · 第二十一轮全城漫游"
	title.add_theme_color_override("font_color", Color("#F6DF9F"))
	title.add_theme_font_size_override("font_size", 18)
	vbox.add_child(title)

	_lbl_tier = Label.new()
	_lbl_tier.add_theme_color_override("font_color", Color("#F2ECE0"))
	_lbl_tier.add_theme_font_size_override("font_size", 14)
	vbox.add_child(_lbl_tier)

	_lbl_pos = Label.new()
	_lbl_pos.add_theme_color_override("font_color", Color("#CFC4B2"))
	_lbl_pos.add_theme_font_size_override("font_size", 13)
	vbox.add_child(_lbl_pos)

	_lbl_hint = Label.new()
	_lbl_hint.text = "WASD 移动 | Shift 奔跑 | Space 跳跃 | 右键/Q/R 视角 | [1..5] 直达各层 | E 互动 | H 隐HUD"
	_lbl_hint.add_theme_color_override("font_color", Color("#C2AE88"))
	_lbl_hint.add_theme_font_size_override("font_size", 12)
	vbox.add_child(_lbl_hint)


func _build_key_hud() -> void:
	key_hud_layer = CanvasLayer.new()
	key_hud_layer.name = "R21KeyIndicatorHUD"
	key_hud_layer.layer = 16
	key_hud_layer.visible = _key_hud_visible
	_actors_root.add_child(key_hud_layer)

	_key_style_idle = StyleBoxFlat.new()
	_key_style_idle.bg_color = Color(0.14, 0.11, 0.08, 0.80)
	_key_style_idle.border_color = Color(0.55, 0.45, 0.30, 0.85)
	_key_style_idle.set_border_width_all(2)
	_key_style_idle.set_corner_radius_all(6)

	_key_style_active = StyleBoxFlat.new()
	_key_style_active.bg_color = Color("#F5C249")
	_key_style_active.border_color = Color("#FFF7D6")
	_key_style_active.set_border_width_all(2)
	_key_style_active.set_corner_radius_all(6)

	var anchor := Control.new()
	anchor.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	anchor.offset_left = -356
	anchor.offset_top = -196
	anchor.offset_right = -20
	anchor.offset_bottom = -20
	key_hud_layer.add_child(anchor)

	var wrap := PanelContainer.new()
	wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	var wb := StyleBoxFlat.new()
	wb.bg_color = Color(0.09, 0.07, 0.05, 0.82)
	wb.border_color = Color("#D6B15F")
	wb.set_border_width_all(2)
	wb.set_corner_radius_all(10)
	wb.set_content_margin_all(12)
	wrap.add_theme_stylebox_override("panel", wb)
	anchor.add_child(wrap)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	wrap.add_child(vb)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	vb.add_child(top_row)

	var wasd_grid := GridContainer.new()
	wasd_grid.columns = 3
	wasd_grid.add_theme_constant_override("h_separation", 4)
	wasd_grid.add_theme_constant_override("v_separation", 4)
	top_row.add_child(wasd_grid)

	var key_slots := ["", "W", "E", "A", "S", "D"]
	for ks in key_slots:
		if ks == "":
			var sp := Control.new()
			sp.custom_minimum_size = Vector2(36, 32)
			wasd_grid.add_child(sp)
		else:
			_add_key_cap(wasd_grid, ks, ks, Vector2(36, 32))

	var mod_col := VBoxContainer.new()
	mod_col.add_theme_constant_override("separation", 4)
	top_row.add_child(mod_col)
	_add_key_cap(mod_col, "Shift", "SHIFT 冲刺", Vector2(118, 32))
	_add_key_cap(mod_col, "Space", "SPACE 跳跃", Vector2(118, 32))

	_lbl_key_status = Label.new()
	_lbl_key_status.add_theme_color_override("font_color", Color("#F7E6B6"))
	_lbl_key_status.add_theme_font_size_override("font_size", 13)
	vb.add_child(_lbl_key_status)

	_lbl_key_action = Label.new()
	_lbl_key_action.add_theme_color_override("font_color", Color("#9FE0B4"))
	_lbl_key_action.add_theme_font_size_override("font_size", 12)
	vb.add_child(_lbl_key_action)

	_update_key_hud()


func _add_key_cap(parent: Control, key_id: String, text_str: String, sz: Vector2) -> void:
	var pc := PanelContainer.new()
	pc.custom_minimum_size = sz
	pc.add_theme_stylebox_override("panel", _key_style_idle)
	var lbl := Label.new()
	lbl.text = text_str
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_color_override("font_color", Color("#DFCFB0"))
	lbl.add_theme_font_size_override("font_size", 12)
	pc.add_child(lbl)
	parent.add_child(pc)
	_key_boxes[key_id] = pc
	_key_labels[key_id] = lbl


func _update_key_hud() -> void:
	if key_hud_layer == null or not key_hud_layer.visible:
		return
	var ks := get_active_key_states()
	for kid in _key_boxes.keys():
		var active := bool(ks.get(kid, false))
		var had_prev := _prev_key_states.has(kid)
		if not had_prev or bool(_prev_key_states[kid]) != active:
			_prev_key_states[kid] = active
			var pc := _key_boxes[kid] as PanelContainer
			var lbl := _key_labels[kid] as Label
			if pc != null:
				pc.add_theme_stylebox_override("panel", _key_style_active if active else _key_style_idle)
			if lbl != null:
				lbl.add_theme_color_override("font_color", Color("#1C1309") if active else Color("#DFCFB0"))
	if _lbl_key_status != null and player_body != null:
		var spd := get_current_speed_mps()
		var tlabel := get_tier_label(player_body.global_position.y)
		_lbl_key_status.text = "%s | 实时速度 %.2f m/s" % [tlabel, spd]
	if _lbl_key_action != null:
		_lbl_key_action.text = _key_hud_action_text if not _key_hud_action_text.is_empty() else "实时操作按键指示"


func _update_hud_labels(dt: float = 0.0, force: bool = false) -> void:
	if player_body == null or _lbl_tier == null or _lbl_pos == null or not _hud_visible:
		return
	_hud_update_accum += dt
	if not force and _hud_update_accum < 0.10:
		return
	_hud_update_accum = 0.0
	var p := player_body.global_position
	_lbl_tier.text = "当前层级: %s" % get_tier_label(p.y)
	_lbl_pos.text = "坐标: (%.1f, %.2f, %.1f)" % [p.x, p.y, p.z]


func _lerp_angle_deg(a_deg: float, b_deg: float, w: float) -> float:
	var diff := wrapf(b_deg - a_deg, -180.0, 180.0)
	return a_deg + diff * w
