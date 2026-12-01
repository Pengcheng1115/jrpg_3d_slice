extends Node
class_name R24PlayerTraversalController

## Round 21 Stage C5 Playable Third-Person Traversal Controller (Task B Upgraded)
## Drives Aren (CharacterBody3D + VoxelProceduralRig), Lina & Mia trail followers,
## safe read-only body_test_motion step-up, scripted key input & live Key HUD indicator.

const H := preload("res://scripts/round24_grand/r24_layout_helpers.gd")
const VoxelProceduralRigScript := preload("res://scripts/voxel_r11/voxel_procedural_rig.gd")
const VoxelTownBuilderScript := preload("res://scripts/voxel_r11/voxel_town_builder.gd")

const GLB_AREN := "res://assets/round24_grand/chars/voxel_aren_02m_rigged.glb"
const GLB_LINA := "res://assets/round20_stage2/chars_chibi/voxel_lina_chibi.glb"
const GLB_MIA := "res://assets/round20_stage2/chars_chibi/voxel_mia_chibi.glb"
const SHADER_HERO_RIM := "res://shaders/round24_grand/r24_hero_voxel_rim.gdshader"
const SHADER_HERO_OUTLINE := "res://shaders/round24_grand/r24_hero_outline.gdshader"
const PALETTE_AREN_FALLBACK := "res://assets/round24_grand/chars/voxel_aren_02m_rigged_palette_v5_8x8.png"
const HERO_EXPRESSION_LABELS := {
	"normal": "微笑",
	"happy": "开心",
	"surprised": "惊讶",
	"angry": "生气",
}

const HERO_HEIGHT_M := 1.50
const WALK_SPEED := 5.6
const SPRINT_SPEED := 9.2
const JUMP_SPEED := 6.8
const GRAVITY := 20.0

const SEAMLESS_TRANSITION_SEC := 0.50
const SEAMLESS_EXIT_BLOCKER_GRACE_SEC := 0.45
const SEAMLESS_DEFAULT_CAM_DIST := 4.6
const SEAMLESS_DEFAULT_CAM_PITCH := -44.0
const SEAMLESS_DEFAULT_CAM_FOV := 44.0
const EXTERIOR_DEFAULT_CAM_FOV := 56.0
const EXTERIOR_PIVOT_Y := 1.32
const SEAMLESS_PIVOT_Y := 1.05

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
var ui_hud: R24UIStyleAHUD = null
var companions: Array[Dictionary] = []

var _actors_root: Node3D = null
var _lighting_rig: R24GoldenLightingRig = null
var _collision_builder: R24CollisionBuilder = null
var _support_registry: H.SupportRegistry = null
var _camera_pivot: Node3D = null
var _aren_visual: Node3D = null
var _aren_rig: VoxelProceduralRig = null
var _aren_silhouette_meshes: Array[MeshInstance3D] = []
var _silhouette_mat: ShaderMaterial = null
var _hero_silhouette_active: bool = false
var _hero_expression: String = "normal"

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
var _in_seamless_interior: bool = false
var _seamless_building_id: String = ""
var _seamless_room_title: String = ""
var _seamless_floor_idx: int = -1
var _seamless_rec_dist: float = SEAMLESS_DEFAULT_CAM_DIST
var _seamless_rec_pitch: float = SEAMLESS_DEFAULT_CAM_PITCH
var _seamless_rec_fov: float = SEAMLESS_DEFAULT_CAM_FOV
var _seamless_active_cam_blocker_rid: RID = RID()
var _seamless_last_cam_blocker_rid: RID = RID()
var _seamless_exit_grace_timer: float = 0.0
var _seamless_blend_raw: float = 0.0
var _seamless_blend: float = 0.0
var _seamless_effective_dist: float = 6.0
var _seamless_effective_pitch: float = -14.0
var _seamless_effective_fov: float = EXTERIOR_DEFAULT_CAM_FOV
var _cam_target_dist: float = 6.0
var _cam_smooth_dist: float = 6.0
var _cam_hard_max_dist: float = 6.0
var _cam_pulled_in: bool = false
var _cam_smooth_y: float = 24.0
var _has_cam_smooth: bool = false
var _pending_formation_recheck: bool = false
var _hud_update_accum: float = 0.0
var _prev_key_states: Dictionary = {}
var _occ_states: Dictionary = {}
var _active_faded_occluder_ids: Array[String] = []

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
var _q_cam_shape: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _q_cam_sphere: SphereShape3D = SphereShape3D.new()
var _q_sil_ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _q_side_ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()

var _scripted_enabled: bool = false
var _scripted_keys: Dictionary = {
	"W": false, "A": false, "S": false, "D": false,
	"Q": false, "R": false,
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

var _key_hud_anchor: Control = null
var _key_boxes: Dictionary = {}
var _key_labels: Dictionary = {}
var _key_style_idle: StyleBoxFlat = null
var _key_style_active: StyleBoxFlat = null
var _lbl_key_status: Label = null
var _lbl_key_action: Label = null


func setup(
	actors_parent: Node3D,
	lighting_rig: R24GoldenLightingRig,
	collision_builder: R24CollisionBuilder,
	spawn_tier: String = "+24m",
	support_registry: H.SupportRegistry = null
) -> void:
	_actors_root = actors_parent
	_lighting_rig = lighting_rig
	_collision_builder = collision_builder
	_support_registry = support_registry
	if _collision_builder != null:
		_occluders = _collision_builder.registered_occluders

	_clear_existing()
	_spawn_aren_party(spawn_tier)
	_build_hud()
	_build_key_hud()


func bind_ui_hud(hud: R24UIStyleAHUD) -> void:
	ui_hud = hud
	if hud_layer != null:
		hud_layer.visible = false
	if ui_hud != null:
		ui_hud.set_hud_visible(_active and _hud_visible)
	if key_hud_layer != null and key_hud_layer.visible:
		_update_key_hud()


func is_hud_visible() -> bool:
	return _hud_visible


func set_active(enabled: bool) -> void:
	_active = enabled
	if player_cam != null and enabled:
		player_cam.current = true
	if hud_layer != null:
		hud_layer.visible = false
	if ui_hud != null:
		ui_hud.set_hud_visible(enabled and _hud_visible)
	if key_hud_layer != null and key_hud_layer.visible:
		_update_key_hud()


func set_manual_physics_only(enabled: bool) -> void:
	_manual_physics_only = enabled
	if not enabled:
		_manual_armed_ticks = 0
		_manual_town_builder = null
	if key_hud_layer != null:
		key_hud_layer.visible = _key_hud_visible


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
		hud_layer.visible = false
	if ui_hud != null:
		ui_hud.set_hud_visible(vis and _active)
	if vis:
		_update_hud_labels(0.0, true)
	if key_hud_layer != null and key_hud_layer.visible:
		_update_key_hud()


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
		"Q": Input.is_key_pressed(KEY_Q),
		"R": Input.is_key_pressed(KEY_R),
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
	_cam_hard_max_dist = _cam_dist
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
	var was_interior := _in_interior_mode
	_in_interior_mode = in_int
	_interior_room_title = room_title
	if in_int:
		_interior_fallback_pos = fallback_pos
		_clear_occluder_fades()
		_set_hero_silhouette_active(false)
	set_companions_visible(not in_int)
	if was_interior and not in_int and player_body != null:
		place_party_triangle_formation(player_body.global_position, player_body.rotation_degrees.y)
		_pending_formation_recheck = true
	_update_hud_labels(0.0, true)
	if key_hud_layer != null and key_hud_layer.visible:
		_update_key_hud()


func set_seamless_interior_state(state: Dictionary) -> void:
	var entering := bool(state.get("in_seamless_interior", false))
	var prev_entering := _in_seamless_interior
	var prev_title := _seamless_room_title
	var prev_floor := _seamless_floor_idx
	_in_seamless_interior = entering
	if entering:
		_seamless_building_id = str(state.get("building_id", ""))
		_seamless_room_title = str(state.get("room_title", ""))
		_seamless_floor_idx = int(state.get("floor_idx", 0))
		_seamless_rec_dist = clampf(float(state.get("recommended_cam_dist", SEAMLESS_DEFAULT_CAM_DIST)), 3.6, 7.2)
		_seamless_rec_pitch = clampf(float(state.get("recommended_cam_pitch", SEAMLESS_DEFAULT_CAM_PITCH)), -52.0, -28.0)
		_seamless_rec_fov = clampf(float(state.get("recommended_cam_fov", SEAMLESS_DEFAULT_CAM_FOV)), 40.0, 56.0)
		var rid_v: Variant = state.get("active_cam_blocker_rid", RID())
		if rid_v is RID and (rid_v as RID).is_valid():
			_seamless_active_cam_blocker_rid = rid_v as RID
			_seamless_last_cam_blocker_rid = rid_v as RID
		_seamless_exit_grace_timer = 0.0
		_set_hero_silhouette_active(false)
	else:
		_seamless_building_id = ""
		_seamless_room_title = ""
		_seamless_floor_idx = -1
		var exit_rid_v: Variant = state.get("active_cam_blocker_rid", RID())
		if exit_rid_v is RID and (exit_rid_v as RID).is_valid():
			_seamless_active_cam_blocker_rid = exit_rid_v as RID
			_seamless_last_cam_blocker_rid = exit_rid_v as RID
		elif _seamless_active_cam_blocker_rid.is_valid():
			_seamless_last_cam_blocker_rid = _seamless_active_cam_blocker_rid
		if prev_entering:
			_seamless_exit_grace_timer = SEAMLESS_EXIT_BLOCKER_GRACE_SEC
		elif _seamless_blend <= 0.01 and _seamless_exit_grace_timer <= 0.0:
			_seamless_active_cam_blocker_rid = RID()
			_seamless_last_cam_blocker_rid = RID()

	var state_changed := (entering != prev_entering) or (_seamless_room_title != prev_title) or (_seamless_floor_idx != prev_floor)
	if not _in_interior_mode and _active:
		for c in companions:
			var cb := c.get("body", null) as CharacterBody3D
			if cb != null and not cb.visible:
				set_companions_visible(true)
				break
	if state_changed:
		_update_hud_labels(0.0, true)
		if key_hud_layer != null and key_hud_layer.visible:
			_update_key_hud()


func get_seamless_interior_state() -> Dictionary:
	return {
		"in_seamless_interior": _in_seamless_interior,
		"building_id": _seamless_building_id,
		"room_title": _seamless_room_title,
		"floor_idx": _seamless_floor_idx,
		"recommended_cam_dist": _seamless_rec_dist,
		"recommended_cam_pitch": _seamless_rec_pitch,
		"recommended_cam_fov": _seamless_rec_fov,
		"active_cam_blocker_rid": _seamless_active_cam_blocker_rid,
		"last_cam_blocker_rid": _seamless_last_cam_blocker_rid,
		"exit_grace_timer": _seamless_exit_grace_timer,
		"seamless_blend_raw": _seamless_blend_raw,
		"seamless_blend": _seamless_blend,
		"effective_dist": _seamless_effective_dist,
		"effective_pitch_deg": _seamless_effective_pitch,
		"effective_fov_deg": _seamless_effective_fov,
	}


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
	if _pending_formation_recheck and not _in_interior_mode:
		_recheck_formation_after_physics_sync()
		_pending_formation_recheck = false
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
		c["near_alpha"] = 0.0
		c["near_faded"] = false
		for mv in (c.get("meshes", []) as Array):
			var mi := mv as MeshInstance3D
			if mi != null and is_instance_valid(mi):
				mi.transparency = 0.0
		var cb := c.get("body", null) as CharacterBody3D
		if cb != null:
			cb.visible = vis
			cb.velocity = Vector3.ZERO
			cb.collision_layer = R24CollisionBuilder.LAYER_COMPANION if vis else 0
			cb.collision_mask = (
				R24CollisionBuilder.LAYER_WALKABLE
				| R24CollisionBuilder.LAYER_SOLID
				| R24CollisionBuilder.LAYER_GUARDRAIL
				| R24CollisionBuilder.LAYER_PLAYER
				| R24CollisionBuilder.LAYER_COMPANION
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
	var g_res := _probe_ground_dual(world_pos.x, world_pos.z, world_pos.y)
	var grounded_pos := Vector3(world_pos.x, float(g_res["y"]), world_pos.z) if bool(g_res["hit"]) else world_pos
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
	_cam_hard_max_dist = _cam_dist
	_cam_smooth_y = grounded_pos.y + lerpf(EXTERIOR_PIVOT_Y, SEAMLESS_PIVOT_Y, _seamless_blend)
	_has_cam_smooth = true
	_clear_occluder_fades()

	if _aren_rig != null:
		_aren_rig.set_motion_state("idle", Vector3.ZERO, true)
		_aren_rig.reset_foot_locks(grounded_pos)

	_probe_camera_spring_arm()
	_cam_smooth_dist = _cam_target_dist

	if not _in_interior_mode:
		place_party_triangle_formation(grounded_pos, player_yaw_deg)
		_pending_formation_recheck = true

	_breadcrumbs.clear()
	for i in range(12):
		_breadcrumbs.append(grounded_pos)

	_update_camera_transform(1.0, true)
	reset_actor_interpolation()
	_update_hud_labels(0.0, true)


func place_party_triangle_formation(anchor_pos: Vector3, facing_yaw_deg: float) -> void:
	if companions.is_empty():
		return
	var ag_res := _probe_ground_dual(anchor_pos.x, anchor_pos.z, anchor_pos.y)
	var anchor := Vector3(anchor_pos.x, float(ag_res["y"]), anchor_pos.z) if bool(ag_res["hit"]) else anchor_pos

	var cam_pos := _compute_ideal_cam_pos(anchor, _cam_target_dist if _cam_target_dist > 0.5 else _cam_dist)
	var cam_xz := Vector2(cam_pos.x, cam_pos.z)
	var anchor_xz := Vector2(anchor.x, anchor.z)
	var seg := anchor_xz - cam_xz
	var seg_len := seg.length()
	var view_dir := (seg / seg_len) if seg_len > 0.05 else Vector2(0.0, -1.0)
	var cam_right := Vector2(-view_dir.y, view_dir.x)

	var p_fwd := Vector3(sin(deg_to_rad(facing_yaw_deg)), 0.0, cos(deg_to_rad(facing_yaw_deg))).normalized()
	var placed: Array[Vector3] = []

	var radii: Array[float] = [1.35, 1.62, 1.92, 2.25, 1.12, 0.98]
	var angle_deltas: Array[float] = [
		0.0, 15.0, -15.0, 30.0, -30.0, 45.0, -45.0, 60.0, -60.0,
		80.0, -80.0, 100.0, -100.0, 130.0, -130.0, 160.0, -160.0, 180.0
	]

	for ci in range(companions.size()):
		var comp := companions[ci]
		var cb := comp.get("body", null) as CharacterBody3D
		if cb == null:
			continue
		var side_sign := -1.0 if (ci % 2 == 0) else 1.0
		var pref_deg := -130.0 if (ci % 2 == 0) else 130.0
		var chosen := Vector3.ZERO
		var found := false

		# Pass 1: Strict rules: ground |dy| < 0.85, capsule clear, dist_player >= 0.95m, dist_other >= 0.90m, outside cam corridor
		for r_v in radii:
			var r := float(r_v)
			for d_v in angle_deltas:
				var ang_deg := pref_deg - side_sign * float(d_v)
				var dir3 := p_fwd.rotated(Vector3.UP, deg_to_rad(ang_deg))
				var wx := anchor.x + dir3.x * r
				var wz := anchor.z + dir3.z * r
				var cand_g := _probe_ground_dual(wx, wz, anchor.y)
				if not bool(cand_g["hit"]):
					continue
				var cy := float(cand_g["y"])
				if absf(cy - anchor.y) >= 0.85:
					continue
				var cand := Vector3(wx, cy, wz)
				if not _is_formation_spot_clear(cb, cand, anchor, placed, 0.95, 0.90):
					continue
				var cor := _eval_cam_corridor(Vector2(cand.x, cand.z), cam_xz, anchor_xz, view_dir, cam_right, seg_len)
				if bool(cor["blocking"]):
					continue
				chosen = cand
				found = true
				break
			if found:
				break

		# Pass 2: Narrow-corridor fallback (keep 0.95/0.90 separation & ground/capsule clear, maximize clearance from corridor)
		if not found:
			var best_score := -1e9
			for r_v in [1.35, 1.65, 1.95, 1.08, 2.35]:
				var r := float(r_v)
				for a_i in range(16):
					var ang_deg := pref_deg + float(a_i) * 22.5 * (-side_sign)
					var dir3 := p_fwd.rotated(Vector3.UP, deg_to_rad(ang_deg))
					var wx := anchor.x + dir3.x * r
					var wz := anchor.z + dir3.z * r
					var cand_g := _probe_ground_dual(wx, wz, anchor.y)
					if not bool(cand_g["hit"]):
						continue
					var cy := float(cand_g["y"])
					if absf(cy - anchor.y) >= 1.05:
						continue
					var cand := Vector3(wx, cy, wz)
					if not _is_formation_spot_clear(cb, cand, anchor, placed, 0.95, 0.90):
						continue
					var cor := _eval_cam_corridor(Vector2(cand.x, cand.z), cam_xz, anchor_xz, view_dir, cam_right, seg_len)
					var sc := float(cor["perp_dist"]) + minf(float(cor["dist_to_cam"]), 3.0) * 0.4 + (1.2 if (seg_len < 3.2 and float(cor["t"]) >= 0.88) else 0.0)
					if sc > best_score:
						best_score = sc
						chosen = cand
						found = true

		# Pass 3: Tight-ledge fallback (relax min distances to 0.70/0.68, NEVER overlap anchor_pos)
		if not found:
			var best_score3 := -1e9
			for r_v in [0.95, 1.18, 0.74, 1.48, 1.85]:
				var r := float(r_v)
				for a_i in range(16):
					var ang_deg := pref_deg + float(a_i) * 22.5 * (-side_sign)
					var dir3 := p_fwd.rotated(Vector3.UP, deg_to_rad(ang_deg))
					var wx := anchor.x + dir3.x * r
					var wz := anchor.z + dir3.z * r
					var cand_g := _probe_ground_dual(wx, wz, anchor.y)
					if not bool(cand_g["hit"]):
						continue
					var cy := float(cand_g["y"])
					if absf(cy - anchor.y) >= 1.35:
						continue
					var cand := Vector3(wx, cy, wz)
					if not _is_formation_spot_clear(cb, cand, anchor, placed, 0.70, 0.68):
						continue
					var cor := _eval_cam_corridor(Vector2(cand.x, cand.z), cam_xz, anchor_xz, view_dir, cam_right, seg_len)
					var sc := float(cor["perp_dist"]) - (2.0 if bool(cor["blocking"]) else 0.0)
					if sc > best_score3:
						best_score3 = sc
						chosen = cand
						found = true

		# Absolute final geometric guard (never fallback onto anchor)
		if not found:
			var fallback_dir := p_fwd.rotated(Vector3.UP, deg_to_rad(pref_deg))
			chosen = anchor + Vector3(fallback_dir.x * 1.15, 0.0, fallback_dir.z * 1.15)
			var fg := _probe_ground_dual(chosen.x, chosen.z, anchor.y)
			if bool(fg["hit"]) and absf(float(fg["y"]) - anchor.y) < 1.5:
				chosen.y = float(fg["y"])

		cb.velocity = Vector3.ZERO
		cb.global_position = chosen
		cb.rotation_degrees.y = facing_yaw_deg
		cb.reset_physics_interpolation()
		comp["stuck_ticks"] = 0
		var crig := comp.get("rig", null) as VoxelProceduralRig
		if crig != null:
			crig.set_motion_state("idle", Vector3.ZERO, true)
			crig.reset_foot_locks(chosen)
		placed.append(chosen)


func get_player_camera_pose() -> Dictionary:
	if player_cam == null:
		return {}
	return {
		"cam_pos": player_cam.global_position,
		"player_pos": player_body.global_position if player_body != null else Vector3.ZERO,
		"cam_yaw_deg": _cam_yaw_deg,
		"cam_pitch_deg": _seamless_effective_pitch if _seamless_blend > 0.001 else _cam_pitch_deg,
		"cam_dist": _seamless_effective_dist if _seamless_blend > 0.001 else _cam_dist,
		"fov_deg": player_cam.fov,
	}


func get_current_tier_label() -> String:
	var y := player_body.global_position.y if player_body != null else _last_step_y
	return get_tier_label(y)


func get_tier_label(y: float) -> String:
	if _in_seamless_interior and not _seamless_room_title.is_empty():
		return _seamless_room_title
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
	_aren_silhouette_meshes.clear()
	_hero_silhouette_active = false
	_in_seamless_interior = false
	_seamless_building_id = ""
	_seamless_room_title = ""
	_seamless_floor_idx = -1
	_seamless_active_cam_blocker_rid = RID()
	_seamless_last_cam_blocker_rid = RID()
	_seamless_exit_grace_timer = 0.0
	_seamless_blend_raw = 0.0
	_seamless_blend = 0.0
	_seamless_effective_dist = _cam_dist
	_seamless_effective_pitch = _cam_pitch_deg
	_seamless_effective_fov = _cam_fov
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
	_key_hud_anchor = null
	_key_boxes.clear()
	_key_labels.clear()
	ui_hud = null
	_occ_states.clear()
	_active_faded_occluder_ids.clear()
	_prev_key_states.clear()
	_faded_meshes.clear()


func _configure_character_body(body: CharacterBody3D) -> void:
	body.wall_min_slide_angle = 0.0
	body.floor_max_angle = deg_to_rad(52.0)
	body.floor_snap_length = 0.35
	body.safe_margin = 0.015
	body.floor_stop_on_slope = true
	body.floor_block_on_wall = false


func _spawn_aren_party(spawn_tier: String) -> void:
	var sp := TIER_SPAWNS.get(spawn_tier, TIER_SPAWNS["+24m"]) as Dictionary
	var spawn_pos := sp["pos"] as Vector3
	var spawn_yaw := float(sp["yaw"])

	player_body = CharacterBody3D.new()
	player_body.name = "PlayerAren"
	player_body.collision_layer = R24CollisionBuilder.LAYER_PLAYER
	player_body.collision_mask = (
		R24CollisionBuilder.LAYER_WALKABLE
		| R24CollisionBuilder.LAYER_SOLID
		| R24CollisionBuilder.LAYER_NPC
		| R24CollisionBuilder.LAYER_GUARDRAIL
		| R24CollisionBuilder.LAYER_COMPANION
	)
	_configure_character_body(player_body)
	player_body.position = spawn_pos
	player_body.rotation_degrees.y = spawn_yaw
	_actors_root.add_child(player_body)

	var pcol := CollisionShape3D.new()
	var pcap := CapsuleShape3D.new()
	pcap.radius = 0.32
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
		_build_aren_occlusion_silhouette()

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
		cbody.collision_layer = R24CollisionBuilder.LAYER_COMPANION
		cbody.collision_mask = R24CollisionBuilder.LAYER_WALKABLE | R24CollisionBuilder.LAYER_SOLID | R24CollisionBuilder.LAYER_GUARDRAIL | R24CollisionBuilder.LAYER_PLAYER | R24CollisionBuilder.LAYER_COMPANION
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
		var cmeshes: Array[MeshInstance3D] = []
		if cvis != null:
			cbody.add_child(cvis)
			cmeshes = _collect_char_meshes(cvis)
			crig = VoxelProceduralRigScript.new()
			crig.name = "%sRig" % str(cd[0])
			cvis.add_child(crig)
			crig.setup(cvis, cres["meta"] as Dictionary, Callable(self, "_sample_ground_y_for_rig"))
		companions.append({
			"name": str(cd[0]),
			"body": cbody,
			"visual": cvis,
			"rig": crig,
			"meshes": cmeshes,
			"near_alpha": 0.0,
			"near_faded": false,
			"stuck_ticks": 0,
		})

	snap_player_and_camera(spawn_pos, spawn_yaw, float(sp["cam_yaw"]), -14.0, 6.0)


func _load_and_scale_char_glb(res_path: String, node_name: String) -> Dictionary:
	var inst := H.load_glb_node(res_path)
	if inst == null:
		return {"node": null, "meta": {}}
	inst.name = node_name
	if res_path == GLB_AREN:
		_apply_hero_aren_shaders(inst)
		_apply_hero_expression_on_node(inst, _hero_expression)
	else:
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


func set_hero_expression(expr: String) -> void:
	var clean := expr.strip_edges().to_lower()
	if not HERO_EXPRESSION_LABELS.has(clean):
		clean = "normal"
	_hero_expression = clean
	_apply_hero_expression_on_node(_aren_visual, _hero_expression)


func get_hero_expression() -> String:
	return _hero_expression


func _apply_hero_expression_on_node(root: Node, expr: String) -> void:
	if root == null or not is_instance_valid(root):
		return
	var target_name := "Part_face_%s" % expr
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		if cur is Node3D and str(cur.name).begins_with("Part_face_"):
			(cur as Node3D).visible = (str(cur.name) == target_name)
		for ch in cur.get_children():
			stack.append(ch)


func _apply_hero_aren_shaders(root: Node3D) -> void:
	if root == null:
		return
	var rim_sh := load(SHADER_HERO_RIM) as Shader
	var out_sh := load(SHADER_HERO_OUTLINE) as Shader
	var fallback_tex: Texture2D = null
	if ResourceLoader.exists(PALETTE_AREN_FALLBACK):
		fallback_tex = ResourceLoader.load(PALETTE_AREN_FALLBACK) as Texture2D
	elif FileAccess.file_exists(ProjectSettings.globalize_path(PALETTE_AREN_FALLBACK)):
		var fimg := Image.load_from_file(ProjectSettings.globalize_path(PALETTE_AREN_FALLBACK))
		if fimg != null and not fimg.is_empty():
			fallback_tex = ImageTexture.create_from_image(fimg)

	var outline_mat: ShaderMaterial = null
	if out_sh != null:
		outline_mat = ShaderMaterial.new()
		outline_mat.shader = out_sh

	var mat_cache: Dictionary = {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		if cur is MeshInstance3D and cur.name != "ContactShadowDisc":
			var mi := cur as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			var is_face_plate := str(mi.name).begins_with("Part_face_") or (mi.get_parent() != null and str(mi.get_parent().name).begins_with("Part_face_"))
			var mesh := mi.mesh
			if mesh != null and rim_sh != null:
				for s_idx in range(mesh.get_surface_count()):
					var src_mat := mi.get_active_material(s_idx)
					if src_mat == null:
						src_mat = mesh.surface_get_material(s_idx)
					var tex: Texture2D = null
					var alb_col := Color.WHITE
					if src_mat is BaseMaterial3D:
						tex = (src_mat as BaseMaterial3D).albedo_texture
						alb_col = (src_mat as BaseMaterial3D).albedo_color
					elif src_mat is ShaderMaterial:
						var t_v: Variant = (src_mat as ShaderMaterial).get_shader_parameter("albedo_texture")
						if t_v is Texture2D:
							tex = t_v as Texture2D
					if tex == null:
						tex = fallback_tex
					var ckey := "%d|%s|%s" % [tex.get_rid().get_id() if tex != null else 0, alb_col.to_html(true), str(is_face_plate)]
					var sm: ShaderMaterial = mat_cache.get(ckey, null) as ShaderMaterial
					if sm == null:
						sm = ShaderMaterial.new()
						sm.shader = rim_sh
						if tex != null:
							sm.set_shader_parameter("albedo_texture", tex)
						sm.set_shader_parameter("albedo_color", alb_col)
						if outline_mat != null and not is_face_plate:
							sm.next_pass = outline_mat
						mat_cache[ckey] = sm
					mi.set_surface_override_material(s_idx, sm)
		for ch in cur.get_children():
			stack.append(ch)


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
	_q_ray.collision_mask = R24CollisionBuilder.LAYER_WALKABLE | R24CollisionBuilder.LAYER_SOLID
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
	_q_shape.collision_mask = R24CollisionBuilder.LAYER_SOLID | R24CollisionBuilder.LAYER_GUARDRAIL
	_q_shape.exclude = [body.get_rid()]
	return world.direct_space_state.intersect_shape(_q_shape, 1).is_empty()


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_H:
			if ui_hud != null:
				if _hud_visible:
					ui_hud.toggle_controls_help()
			else:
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
				if not _in_interior_mode and not _in_seamless_interior:
					teleport_to_tier("0m")
			KEY_2:
				if not _in_interior_mode and not _in_seamless_interior:
					teleport_to_tier("+12m")
			KEY_3:
				if not _in_interior_mode and not _in_seamless_interior:
					teleport_to_tier("+24m")
			KEY_4:
				if not _in_interior_mode and not _in_seamless_interior:
					teleport_to_tier("+34m")
			KEY_5:
				if not _in_interior_mode and not _in_seamless_interior:
					teleport_to_tier("+46m")
			KEY_C:
				if player_body != null:
					_cam_yaw_deg = player_body.rotation_degrees.y
			KEY_T:
				if _lighting_rig != null and _lighting_rig.has_method("toggle_tilt_shift"):
					var ts_on := bool(_lighting_rig.call("toggle_tilt_shift"))
					var ts_msg := "移轴微缩景深：已开启" if ts_on else "移轴微缩景深：已关闭"
					if ui_hud != null and ui_hud.has_method("show_toast"):
						ui_hud.show_toast(ts_msg, 2.4)
			KEY_F1:
				set_hero_expression("normal")
				if ui_hud != null and ui_hud.has_method("show_toast"):
					ui_hud.show_toast("艾伦表情：微笑", 1.8)
			KEY_F2:
				set_hero_expression("happy")
				if ui_hud != null and ui_hud.has_method("show_toast"):
					ui_hud.show_toast("艾伦表情：开心", 1.8)
			KEY_F3:
				set_hero_expression("surprised")
				if ui_hud != null and ui_hud.has_method("show_toast"):
					ui_hud.show_toast("艾伦表情：惊讶", 1.8)
			KEY_F4:
				set_hero_expression("angry")
				if ui_hud != null and ui_hud.has_method("show_toast"):
					ui_hud.show_toast("艾伦表情：生气", 1.8)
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
	if _pending_formation_recheck and not _in_interior_mode:
		_recheck_formation_after_physics_sync()
		_pending_formation_recheck = false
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
		_resolve_player_anti_head_stack()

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
	if (col0_layer & R24CollisionBuilder.LAYER_WALKABLE) == 0:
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
	if (((col_down as CollisionObject3D).collision_layer) & R24CollisionBuilder.LAYER_WALKABLE) == 0:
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
		_q_shape.collision_mask = R24CollisionBuilder.LAYER_SOLID | R24CollisionBuilder.LAYER_GUARDRAIL
		_q_shape.exclude = [body.get_rid()]
		if not world.direct_space_state.intersect_shape(_q_shape, 1).is_empty():
			return false

	body.global_position.y = landing_y + 0.004
	return true


func _step_companions(dt: float) -> void:
	if _breadcrumbs.is_empty() or player_body == null:
		return
	var crumb_indices := [2, 5] if _in_seamless_interior else [3, 6]
	var ppos := player_body.global_position
	var cam_pos := player_cam.global_position if (player_cam != null and player_cam.is_inside_tree()) else _compute_ideal_cam_pos(ppos, _cam_smooth_dist)
	var cam_xz := Vector2(cam_pos.x, cam_pos.z)
	var player_xz := Vector2(ppos.x, ppos.z)
	var seg := player_xz - cam_xz
	var seg_len := seg.length()
	var view_dir := (seg / seg_len) if seg_len > 0.05 else Vector2(0.0, -1.0)
	var cam_right := Vector2(-view_dir.y, view_dir.x)
	var p_fwd := Vector3(sin(deg_to_rad(player_body.rotation_degrees.y)), 0.0, cos(deg_to_rad(player_body.rotation_degrees.y))).normalized()
	var p_fwd2 := Vector2(p_fwd.x, p_fwd.z)

	for ci in range(companions.size()):
		var comp := companions[ci]
		var cb := comp.get("body", null) as CharacterBody3D
		if cb == null or not cb.visible:
			continue
		var flank_sgn := -1.0 if (ci % 2 == 0) else 1.0
		var cpos := cb.global_position
		var c_xz := Vector2(cpos.x, cpos.z)

		if absf(cpos.y - ppos.y) > 4.2 or c_xz.distance_to(player_xz) > 11.5 or not _is_capsule_clear(cb, cpos):
			var safe_dir := Vector3(cam_right.x * flank_sgn, 0.0, cam_right.y * flank_sgn)
			var safe_pt := _find_clear_companion_spot(cb, ci, ppos, safe_dir, 0.85, cpos, true)
			cb.global_position = safe_pt
			cb.velocity = Vector3.ZERO
			cb.reset_physics_interpolation()
			var safe_rig := comp.get("rig", null) as VoxelProceduralRig
			if safe_rig != null:
				safe_rig.set_motion_state("idle", Vector3.ZERO, true)
				safe_rig.reset_foot_locks(safe_pt)
			comp["stuck_ticks"] = 0
			continue

		var cor := _eval_cam_corridor(c_xz, cam_xz, player_xz, view_dir, cam_right, seg_len)
		var idx := mini(crumb_indices[ci % crumb_indices.size()], _breadcrumbs.size() - 1)
		var crumb := _breadcrumbs[idx]
		var wall_blocked := _is_horiz_wall_between(cb, cpos, ppos)
		# When companion is separated by a wall, on a different elevation, or lagging around a corner (>2.4m),
		# follow the newest visible/matching breadcrumb so companions pass cleanly through doorways and stairs.
		if (wall_blocked or absf(ppos.y - cpos.y) > 0.40 or c_xz.distance_to(player_xz) > 2.4) and _breadcrumbs.size() > 2:
			var clear_bi := -1
			var best_bi := -1
			var fallback_bi := -1
			var fallback_d2 := 1e9
			var start_bi := 0 if wall_blocked else idx
			for bi in range(start_bi, _breadcrumbs.size()):
				var bp := _breadcrumbs[bi]
				var d3_sq := cpos.distance_squared_to(bp)
				if d3_sq < fallback_d2:
					fallback_d2 = d3_sq
					fallback_bi = bi
				if cpos.distance_to(bp) <= 3.8 and absf(bp.y - cpos.y) <= 1.65:
					if wall_blocked:
						if not _is_horiz_wall_between(cb, cpos, bp):
							clear_bi = bi
							break
						if best_bi < 0:
							best_bi = bi
					else:
						best_bi = bi
						break
			if wall_blocked and clear_bi >= 0:
				crumb = _breadcrumbs[clear_bi]
			else:
				var chosen_bi := best_bi if best_bi >= 0 else fallback_bi
				if chosen_bi >= 0:
					var next_bi := maxi(1, chosen_bi - 2)
					crumb = _breadcrumbs[next_bi]
		var prev_crumb := _breadcrumbs[mini(4, _breadcrumbs.size() - 1)]
		var clr_l := _probe_horiz_wall_dist(cb, cpos, Vector3(-cam_right.x, 0.0, -cam_right.y), 1.6)
		var clr_r := _probe_horiz_wall_dist(cb, cpos, Vector3(cam_right.x, 0.0, cam_right.y), 1.6)
		var in_narrow_corridor := (clr_l + clr_r) < 2.2
		var on_stair_or_slope := (
			absf(ppos.y - cpos.y) > 0.28
			or absf(crumb.y - ppos.y) > 0.26
			or absf(_breadcrumbs[0].y - prev_crumb.y) > 0.26
		)
		var in_tight_cam := (_seamless_effective_dist < 2.8) and (not _in_interior_mode)
		var near_cam_lens := float(cor["dist_to_cam"]) < 1.95 and absf(cpos.y - ppos.y) < 1.5
		var follow_trail_mode := wall_blocked or on_stair_or_slope or (in_narrow_corridor and not (in_tight_cam and near_cam_lens))
		var blocking_cam := (bool(cor["blocking"]) or (in_tight_cam and near_cam_lens)) and absf(cpos.y - ppos.y) < 3.2 and not on_stair_or_slope and not wall_blocked

		# Default flank-biased follow target (on stairs/doorways hug breadcrumbs single-file;
		# inside seamless rooms use tightened 1.05m / 1.70m targets so companions walk right in behind Aren)
		var anchor_pt := crumb.lerp(ppos, 0.35 if follow_trail_mode else 0.55)
		var facing_away := p_fwd2.dot(view_dir) > -0.25
		var raw_target := Vector3.ZERO
		if follow_trail_mode:
			var stair_lat := 0.0 if (wall_blocked or (clr_l + clr_r) < 1.8) else (flank_sgn * 0.34)
			raw_target = crumb + Vector3(cam_right.x * stair_lat, 0.0, cam_right.y * stair_lat)
		elif in_tight_cam:
			var lat_tuck := flank_sgn * minf(0.95, maxf(0.45, (clr_l if flank_sgn < 0.0 else clr_r) - 0.30))
			raw_target = ppos + Vector3(view_dir.x * 0.72 + cam_right.x * lat_tuck, 0.0, view_dir.y * 0.72 + cam_right.y * lat_tuck)
		elif _in_seamless_interior:
			var seam_r := 1.05 if (ci % 2 == 0) else 1.70
			var lat_r := flank_sgn * (0.62 if (ci % 2 == 0) else 0.92)
			var back_v := (-view_dir * (0.85 if (ci % 2 == 0) else 1.42)) if facing_away else (-p_fwd2 * (0.86 if (ci % 2 == 0) else 1.44))
			var off2 := back_v + cam_right * lat_r
			if off2.length_squared() < 0.0025:
				off2 = -p_fwd2 * seam_r
			var dir3 := Vector3(off2.x, 0.0, off2.y).normalized()
			var wall_d := _probe_horiz_wall_dist(cb, ppos, dir3, seam_r + 0.35)
			if wall_d < 0.95:
				var alt_off := back_v - cam_right * lat_r
				if alt_off.length_squared() > 0.0025:
					var alt_dir3 := Vector3(alt_off.x, 0.0, alt_off.y).normalized()
					var alt_wall_d := _probe_horiz_wall_dist(cb, ppos, alt_dir3, seam_r + 0.35)
					if alt_wall_d > wall_d + 0.25:
						dir3 = alt_dir3
						wall_d = alt_wall_d
			var safe_r := minf(seam_r, maxf(0.64, wall_d - 0.34))
			raw_target = ppos + dir3 * safe_r
		elif facing_away:
			var lat_m := flank_sgn * (1.48 + float(ci) * 0.14)
			var depth_m := -0.20 if p_fwd2.dot(view_dir) > 0.35 else -0.78
			raw_target = anchor_pt + Vector3(cam_right.x * lat_m + view_dir.x * depth_m, 0.0, cam_right.y * lat_m + view_dir.y * depth_m)
		else:
			raw_target = anchor_pt - p_fwd * (0.95 + float(ci) * 0.24) + Vector3(cam_right.x * (flank_sgn * 1.22), 0.0, cam_right.y * (flank_sgn * 1.22))

		var target := raw_target if follow_trail_mode else _clamp_target_out_of_corridor(cb, raw_target, ppos, cam_xz, player_xz, view_dir, cam_right, seg_len, flank_sgn)
		var diff := target - cpos
		var horiz := Vector2(diff.x, diff.z)
		var dist := horiz.length()

		var to_aren_v := c_xz - player_xz
		var d_aren := to_aren_v.length()
		var desired_vel := Vector3.ZERO
		var min_stop_aren := (0.85 if follow_trail_mode else (0.78 if _in_seamless_interior else 0.92))
		if dist > (0.24 if follow_trail_mode else 0.32) and (d_aren > min_stop_aren or blocking_cam):
			var dir := Vector3(horiz.x, 0.0, horiz.y).normalized()
			var max_spd := (SPRINT_SPEED * 1.32) if (follow_trail_mode and absf(ppos.y - cpos.y) > 1.2) else ((SPRINT_SPEED * 1.15) if follow_trail_mode else (SPRINT_SPEED * 1.05))
			var drive_dist := maxf(dist, cpos.distance_to(ppos) - 0.95) if follow_trail_mode else dist
			var spd := clampf(drive_dist * (5.2 if follow_trail_mode else 4.4), 3.6 if follow_trail_mode else 2.4, max_spd)
			desired_vel = dir * spd

		# Active camera-corridor evasion (~5.0 m/s perpendicular to sightline, narrow-alley forward/far escape)
		var evade_vel := Vector3.ZERO
		if blocking_cam:
			var lat_choice := _choose_best_lateral_escape_side(cb, ci, cpos, cam_right, float(cor["perp_signed"]), flank_sgn)
			var best_side := float(lat_choice["side"])
			var best_clear := float(lat_choice["clear"])
			var best_has_floor := bool(lat_choice["has_floor"])
			if best_clear >= 0.92 and best_has_floor:
				var esc2 := cam_right * best_side
				var esc_spd := 6.4 if bool(cor["in_cam_zone"]) else 5.8
				evade_vel = Vector3(esc2.x, 0.0, esc2.y) * esc_spd
				# Strip desired_vel component moving back toward corridor axis
				var dv2 := Vector2(desired_vel.x, desired_vel.z)
				var inward := dv2.dot(-esc2)
				if inward > 0.0:
					dv2 += esc2 * inward
					desired_vel = Vector3(dv2.x, 0.0, dv2.y)
			else:
				# Narrow alley / stair: escape cleanly forward-flank past Aren or back past camera (requiring wall clearance + valid floor)
				var t_cur := float(cor["t"])
				var fwd_esc := (view_dir + cam_right * (best_side * 0.42)).normalized()
				var back_esc := (-view_dir + cam_right * (best_side * 0.35)).normalized()
				var first_esc := fwd_esc if t_cur >= 0.35 else back_esc
				var second_esc := back_esc if t_cur >= 0.35 else fwd_esc
				var esc_dir2 := Vector2.ZERO
				if _is_narrow_escape_dir_usable(cb, cpos, first_esc):
					esc_dir2 = first_esc
				elif _is_narrow_escape_dir_usable(cb, cpos, second_esc):
					esc_dir2 = second_esc
				evade_vel = Vector3(esc_dir2.x, 0.0, esc_dir2.y) * 5.2
				desired_vel = Vector3.ZERO

		# Gentle lateral yield when Aren approaches (< 1.15m) + narrow stair/balcony pass-through yield + sibling separation
		var sep := Vector3.ZERO
		var p_vel2 := Vector2(player_body.velocity.x, player_body.velocity.z)
		var player_pushing_me := (
			d_aren < 1.25
			and absf(cpos.y - ppos.y) < 1.35
			and p_vel2.length() > 0.6
			and to_aren_v.length() > 0.001
			and p_vel2.normalized().dot(to_aren_v.normalized()) > 0.25
		)
		if d_aren < 1.15 and absf(cpos.y - ppos.y) < 1.35:
			var away2 := to_aren_v.normalized() if d_aren > 0.001 else Vector2(cam_right.x * flank_sgn, cam_right.y * flank_sgn)
			var tan_r := Vector2(-away2.y, away2.x)
			var pref_tan_sgn := 1.0 if tan_r.dot(cam_right * flank_sgn) >= 0.0 else -1.0
			var clear_p := _probe_horiz_wall_dist(cb, cpos, Vector3(tan_r.x * pref_tan_sgn, 0.0, tan_r.y * pref_tan_sgn), 1.2)
			var clear_n := _probe_horiz_wall_dist(cb, cpos, Vector3(-tan_r.x * pref_tan_sgn, 0.0, -tan_r.y * pref_tan_sgn), 1.2)
			var best_lat_clr := maxf(clear_p, clear_n)
			if player_pushing_me and best_lat_clr < 0.72:
				# Narrow stair/balcony: back briskly ahead of Aren along Aren's walk direction instead of pinching into the wall
				var push_dir := p_vel2.normalized()
				var fwd_clr := _probe_horiz_wall_dist(cb, cpos, Vector3(push_dir.x, 0.0, push_dir.y), 1.2)
				if fwd_clr >= 0.55:
					desired_vel = Vector3.ZERO
					sep += Vector3(push_dir.x, 0.0, push_dir.y) * (SPRINT_SPEED * 1.05)
				else:
					var use_tan := tan_r * (pref_tan_sgn if clear_p >= clear_n - 0.15 else -pref_tan_sgn)
					sep += Vector3(use_tan.x, 0.0, use_tan.y) * 4.5
				var blk_k := int(comp.get("blocking_player_ticks", 0)) + 1
				comp["blocking_player_ticks"] = blk_k
				if blk_k >= 12:
					# Smoothly yield behind Aren's back so narrow exterior stairs/balconies can NEVER trap the player
					var behind_dir := Vector3(-push_dir.x, 0.0, -push_dir.y)
					var yield_pt := _find_clear_companion_spot(cb, ci, ppos, behind_dir, 0.90, cpos, false)
					if yield_pt.distance_to(cpos) > 0.35:
						cb.global_position = yield_pt
						cb.velocity = Vector3.ZERO
						cb.reset_physics_interpolation()
						var y_rig := comp.get("rig", null) as VoxelProceduralRig
						if y_rig != null:
							y_rig.set_motion_state("idle", Vector3.ZERO, true)
							y_rig.reset_foot_locks(yield_pt)
					comp["blocking_player_ticks"] = 0
					continue
			else:
				comp["blocking_player_ticks"] = 0
				var use_tan := tan_r * (pref_tan_sgn if clear_p >= clear_n - 0.15 else -pref_tan_sgn)
				var yield_dir := (away2 * 0.65 + use_tan * 0.80).normalized()
				var yield_spd := clampf((1.15 - d_aren) * 5.8 + 1.8, 1.8, 5.2)
				sep += Vector3(yield_dir.x, 0.0, yield_dir.y) * yield_spd
		else:
			comp["blocking_player_ticks"] = 0
		for cj in range(companions.size()):
			if cj == ci:
				continue
			var ob := companions[cj].get("body", null) as CharacterBody3D
			if ob == null or not ob.visible:
				continue
			var to_other := Vector2(cpos.x - ob.global_position.x, cpos.z - ob.global_position.z)
			var d_oth := to_other.length()
			if d_oth < 0.90 and absf(cpos.y - ob.global_position.y) < 1.2:
				var push_o := to_other.normalized() if d_oth > 0.001 else Vector2(-cam_right.x * flank_sgn, -cam_right.y * flank_sgn)
				sep += Vector3(push_o.x, 0.0, push_o.y) * clampf((0.90 - d_oth) * 6.5 + 1.5, 1.5, 4.4)

		var combined_h := Vector3(desired_vel.x + evade_vel.x + sep.x, 0.0, desired_vel.z + evade_vel.z + sep.z)
		var max_h_spd := SPRINT_SPEED * 1.12
		if combined_h.length() > max_h_spd:
			combined_h = combined_h.normalized() * max_h_spd
		var vel_k := minf(1.0, dt * 16.0)
		cb.velocity.x = lerpf(cb.velocity.x, combined_h.x, vel_k)
		cb.velocity.z = lerpf(cb.velocity.z, combined_h.z, vel_k)

		if desired_vel.length_squared() > 0.25:
			cb.rotation_degrees.y = _lerp_angle_deg(cb.rotation_degrees.y, rad_to_deg(atan2(desired_vel.x, desired_vel.z)), minf(1.0, dt * 9.0))
		elif evade_vel.length_squared() > 0.40:
			cb.rotation_degrees.y = _lerp_angle_deg(cb.rotation_degrees.y, rad_to_deg(atan2(evade_vel.x, evade_vel.z)), minf(1.0, dt * 9.0))
		elif combined_h.length_squared() > 1.0:
			cb.rotation_degrees.y = _lerp_angle_deg(cb.rotation_degrees.y, rad_to_deg(atan2(combined_h.x, combined_h.z)), minf(1.0, dt * 7.0))

		if cb.is_on_floor():
			cb.velocity.y = 0.0
		else:
			cb.velocity.y -= GRAVITY * dt

		var before_p := cb.global_position
		_move_body_with_step_up(cb, dt)
		_resolve_companion_anti_stack_and_overlap(cb, ci, ppos, cam_xz, player_xz, view_dir, cam_right, seg_len)

		var balcony_stranded := (absf(ppos.y - cpos.y) > 2.2 and c_xz.distance_to(player_xz) < 3.4)
		if ((dist > 1.35 or absf(ppos.y - cpos.y) > 1.2 or blocking_cam) and cb.global_position.distance_to(before_p) < 0.02) or balcony_stranded:
			var st_k := int(comp.get("stuck_ticks", 0)) + 1
			comp["stuck_ticks"] = st_k
			if st_k > (18 if balcony_stranded else 24):
				var esc_v := Vector3(cam_right.x * flank_sgn, 0.0, cam_right.y * flank_sgn)
				cb.global_position = _find_clear_companion_spot(cb, ci, ppos, esc_v, 0.85, cb.global_position, true)
				cb.reset_physics_interpolation()
				var s_rig := comp.get("rig", null) as VoxelProceduralRig
				if s_rig != null:
					s_rig.reset_foot_locks(cb.global_position)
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
	if _in_seamless_interior and _is_horiz_wall_between(cb, cand, ppos):
		return false
	if Vector2(cand.x - ppos.x, cand.z - ppos.z).length() < min_sep and absf(cand.y - ppos.y) < 1.8:
		return false
	for cj in range(companions.size()):
		if cj == ci:
			continue
		var ob := companions[cj].get("body", null) as CharacterBody3D
		if ob != null and ob.visible and Vector2(cand.x - ob.global_position.x, cand.z - ob.global_position.z).length() < min_sep and absf(cand.y - ob.global_position.y) < 1.8:
			return false
	return true


func _find_clear_companion_spot(
	cb: CharacterBody3D,
	ci: int,
	ppos: Vector3,
	base_dir: Vector3,
	min_sep: float,
	fallback: Vector3,
	prefer_outside_corridor: bool = false
) -> Vector3:
	var cam_pos := player_cam.global_position if (player_cam != null and player_cam.is_inside_tree()) else _compute_ideal_cam_pos(ppos, _cam_smooth_dist)
	var cam_xz := Vector2(cam_pos.x, cam_pos.z)
	var player_xz := Vector2(ppos.x, ppos.z)
	var seg := player_xz - cam_xz
	var seg_len := seg.length()
	var view_dir := (seg / seg_len) if seg_len > 0.05 else Vector2(0.0, -1.0)
	var cam_right := Vector2(-view_dir.y, view_dir.x)

	var best_corridor_fallback := Vector3.ZERO
	var has_corridor_fallback := false
	var best_perp := -1.0

	var radii: Array[float] = [0.78, 1.02, 1.32, 1.65, 2.05]
	if min_sep >= 0.80:
		radii = [1.05, 1.35, 1.68, 2.05, 0.85]
	for dist_r_v in radii:
		var dist_r := float(dist_r_v)
		for ang_deg_v in [0.0, 35.0, -35.0, 75.0, -75.0, 115.0, -115.0, 150.0, -150.0, 180.0]:
			var rot_dir := base_dir.rotated(Vector3.UP, deg_to_rad(float(ang_deg_v)))
			var tp := Vector3(ppos.x + rot_dir.x * dist_r, ppos.y, ppos.z + rot_dir.z * dist_r)
			var f_chk := _ray_floor_only(tp + Vector3(0.0, 1.1, 0.0), 2.4)
			if not bool(f_chk["hit"]) or absf(float(f_chk["y"]) - ppos.y) > 1.25:
				continue
			var snap_pt := Vector3(tp.x, float(f_chk["y"]), tp.z)
			if not _is_companion_spot_clear(cb, ci, snap_pt, ppos, min_sep):
				continue
			if prefer_outside_corridor:
				var cor := _eval_cam_corridor(Vector2(snap_pt.x, snap_pt.z), cam_xz, player_xz, view_dir, cam_right, seg_len)
				if not bool(cor["blocking"]):
					return snap_pt
				if float(cor["perp_dist"]) > best_perp:
					best_perp = float(cor["perp_dist"])
					best_corridor_fallback = snap_pt
					has_corridor_fallback = true
			else:
				return snap_pt
	if has_corridor_fallback:
		return best_corridor_fallback
	return fallback


func _probe_camera_spring_arm() -> void:
	if player_body == null:
		return
	if _in_interior_mode:
		_cam_target_dist = _cam_dist
		_cam_hard_max_dist = _cam_dist
		_cam_pulled_in = false
		return
	var b := _seamless_blend
	var ppos := player_body.global_position
	var pivot_y := _cam_smooth_y if _has_cam_smooth else (ppos.y + lerpf(EXTERIOR_PIVOT_Y, SEAMLESS_PIVOT_Y, b))
	var target_pt := Vector3(ppos.x, pivot_y, ppos.z)
	var yaw_r := deg_to_rad(_cam_yaw_deg)
	var probe_pitch := lerpf(_cam_pitch_deg, _seamless_rec_pitch, b)
	var pitch_r := deg_to_rad(probe_pitch)
	var back_dir := Vector3(sin(yaw_r) * cos(pitch_r), -sin(pitch_r), cos(yaw_r) * cos(pitch_r)).normalized()
	var ideal_cam_pos := target_pt + back_dir * _cam_dist
	var desired := _cam_dist
	var hard_max := _cam_dist
	if player_body.is_inside_tree():
		var world := player_body.get_world_3d()
		if world != null and world.direct_space_state != null:
			var space := world.direct_space_state
			var cam_excl: Array[RID] = [player_body.get_rid()]
			if _in_seamless_interior or _seamless_blend > 0.01 or _seamless_exit_grace_timer > 0.0:
				for b_rid in [_seamless_active_cam_blocker_rid, _seamless_last_cam_blocker_rid]:
					if b_rid.is_valid() and not cam_excl.has(b_rid):
						cam_excl.append(b_rid)
			_q_cam_sphere.radius = 0.22
			_q_cam_shape.shape = _q_cam_sphere
			_q_cam_shape.transform = Transform3D(Basis.IDENTITY, target_pt)
			_q_cam_shape.motion = back_dir * _cam_dist
			_q_cam_shape.collision_mask = R24CollisionBuilder.LAYER_CAMERA_WALL
			_q_cam_shape.collide_with_areas = false
			_q_cam_shape.collide_with_bodies = true
			_q_cam_shape.exclude = cam_excl
			var m_res := space.cast_motion(_q_cam_shape)
			if m_res.size() >= 2:
				var safe_f := float(m_res[0])
				if safe_f < 0.999:
					if safe_f > 0.015:
						var hit_d := safe_f * _cam_dist
						desired = clampf(hit_d - 0.25, 1.25, _cam_dist)
						hard_max = clampf(hit_d + 0.04, 1.25, _cam_dist)
					else:
						# Player capsule hugging a wall: test center ray + slightly offset sphere along back_dir
						_q_ray.from = target_pt
						_q_ray.to = ideal_cam_pos
						_q_ray.collision_mask = R24CollisionBuilder.LAYER_CAMERA_WALL
						_q_ray.collide_with_areas = false
						_q_ray.collide_with_bodies = true
						_q_ray.hit_from_inside = false
						_q_ray.exclude = cam_excl
						var rhit := space.intersect_ray(_q_ray)
						if not rhit.is_empty():
							var d_hit := target_pt.distance_to(rhit["position"] as Vector3)
							desired = clampf(d_hit - 0.25, 1.25, _cam_dist)
							hard_max = clampf(d_hit - 0.12, 1.25, _cam_dist)
						elif _cam_dist > 0.30:
							_q_cam_shape.transform = Transform3D(Basis.IDENTITY, target_pt + back_dir * 0.26)
							_q_cam_shape.motion = back_dir * (_cam_dist - 0.26)
							var m_res2 := space.cast_motion(_q_cam_shape)
							if m_res2.size() >= 2 and float(m_res2[0]) < 0.999 and float(m_res2[0]) > 0.01:
								var hit_d2 := 0.26 + float(m_res2[0]) * (_cam_dist - 0.26)
								desired = clampf(hit_d2 - 0.25, 1.25, _cam_dist)
								hard_max = clampf(hit_d2 + 0.04, 1.25, _cam_dist)
	_cam_target_dist = desired
	_cam_hard_max_dist = hard_max
	_cam_pulled_in = (not _in_seamless_interior) and (b < 0.05) and ((_cam_target_dist < _cam_dist - 0.10) or (_cam_smooth_dist < _cam_dist - 0.15))


func _advance_seamless_blend(dt: float, allow_snap: bool) -> void:
	var target := 1.0 if _in_seamless_interior else 0.0
	if allow_snap and dt >= 0.99:
		_seamless_blend_raw = target
		if not _in_seamless_interior:
			_seamless_exit_grace_timer = 0.0
	else:
		var step := clampf(dt, 0.0, 0.1) / SEAMLESS_TRANSITION_SEC
		_seamless_blend_raw = move_toward(_seamless_blend_raw, target, step)
	var t := clampf(_seamless_blend_raw, 0.0, 1.0)
	_seamless_blend = t * t * (3.0 - 2.0 * t)
	if not _in_seamless_interior and _seamless_blend <= 0.01:
		if not (allow_snap and dt >= 0.99) and _seamless_exit_grace_timer > 0.0:
			_seamless_exit_grace_timer = maxf(0.0, _seamless_exit_grace_timer - clampf(dt, 0.0, 0.1))
		if _seamless_exit_grace_timer <= 0.0:
			_seamless_active_cam_blocker_rid = RID()
			_seamless_last_cam_blocker_rid = RID()


func _update_camera_transform(dt: float, force_raw: bool = false) -> void:
	if player_body == null or player_cam == null or _camera_pivot == null:
		return
	_advance_seamless_blend(dt, force_raw)
	var b := _seamless_blend
	var pivot_y_offset := lerpf(EXTERIOR_PIVOT_Y, SEAMLESS_PIVOT_Y, b)
	var body_origin := player_body.global_position if force_raw else player_body.get_global_transform_interpolated().origin
	var raw_y := body_origin.y + pivot_y_offset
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
		var c_dt := clampf(dt, 0.0, 0.05)
		var rate := 28.0 if goal_dist < _cam_smooth_dist else 7.5
		_cam_smooth_dist = lerpf(_cam_smooth_dist, goal_dist, 1.0 - exp(-rate * c_dt))
		if not _in_interior_mode and _cam_smooth_dist > _cam_hard_max_dist:
			_cam_smooth_dist = _cam_hard_max_dist

	var ext_dist_after_spring := _cam_smooth_dist
	var effective_dist := lerpf(ext_dist_after_spring, _seamless_rec_dist, b)
	var effective_pitch := lerpf(_cam_pitch_deg, _seamless_rec_pitch, b)
	var effective_fov := lerpf(_cam_fov, _seamless_rec_fov, b)
	_seamless_effective_dist = effective_dist
	_seamless_effective_pitch = effective_pitch
	_seamless_effective_fov = effective_fov

	_cam_pulled_in = (not _in_interior_mode) and (not _in_seamless_interior) and (b < 0.05) and ((_cam_target_dist < _cam_dist - 0.10) or (_cam_smooth_dist < _cam_dist - 0.15))

	var yaw_r := deg_to_rad(_cam_yaw_deg)
	var pitch_r := deg_to_rad(effective_pitch)
	var back_dir := Vector3(sin(yaw_r) * cos(pitch_r), -sin(pitch_r), cos(yaw_r) * cos(pitch_r)).normalized()
	var safe_pos := target_pt + back_dir * effective_dist

	player_cam.fov = effective_fov
	player_cam.global_position = safe_pos
	player_cam.look_at(target_pt, Vector3.UP)
	if _lighting_rig != null:
		_lighting_rig.sync_sky_camera_dir(safe_pos, target_pt)
		if _lighting_rig.has_method("set_indoor_blend"):
			_lighting_rig.set_indoor_blend(b)
	_update_hero_occlusion_silhouette(safe_pos)
	var snap_fade := force_raw and dt >= 0.99
	_update_companion_near_cam_fade(1.0 if snap_fade else clampf(dt, 0.0, 0.033), safe_pos, snap_fade)
	_update_occluders(safe_pos, target_pt)
	_step_occluder_fades(1.0 if force_raw else clampf(dt, 0.0, 0.033))


func _collect_char_meshes(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if root == null:
		return out
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null and mi.name != "ContactShadowDisc" and not str(mi.name).begins_with("ArenSilhouette_"):
				out.append(mi)
		for ch in cur.get_children():
			stack.append(ch)
	return out


func _update_companion_near_cam_fade(dt: float, cam_pos: Vector3, force_raw: bool = false) -> void:
	var k := 1.0 if (force_raw or dt >= 0.99) else (1.0 - exp(-12.0 * dt))
	for comp in companions:
		var cb := comp.get("body", null) as CharacterBody3D
		var target_a := 0.0
		if not _in_interior_mode and cb != null and is_instance_valid(cb) and cb.visible:
			var head_pos := cb.global_position + Vector3(0.0, 1.15, 0.0)
			var chest_pos := cb.global_position + Vector3(0.0, 0.75, 0.0)
			var head_dist := minf(head_pos.distance_to(cam_pos), chest_pos.distance_to(cam_pos))
			if head_dist < 1.85 or (_seamless_effective_dist < 2.25 and head_dist < 2.45):
				target_a = 1.0
		var prev_a := float(comp.get("near_alpha", 0.0))
		var cur_a := target_a if force_raw else lerpf(prev_a, target_a, k)
		if absf(cur_a - target_a) < 0.01:
			cur_a = target_a
		comp["near_alpha"] = cur_a
		comp["near_faded"] = (cur_a >= 0.45)
		if absf(cur_a - prev_a) > 0.002 or force_raw or (cur_a == 0.0 and prev_a > 0.0):
			for mv in (comp.get("meshes", []) as Array):
				var mi := mv as MeshInstance3D
				if mi != null and is_instance_valid(mi):
					mi.transparency = cur_a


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
	if cam_dist < 1.20:
		return
	for occ in _occluders:
		if str(occ.get("kind", "")) != "small_prop":
			continue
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
	_active_faded_occluder_ids.clear()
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
		var target_a := 0.52 if want_fade else 0.0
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
		if cur_a > 0.02 or occ_now:
			_active_faded_occluder_ids.append(bid)
		if not want_fade and cur_a <= 0.005:
			for m in (st["meshes"] as Array):
				var mi := m as MeshInstance3D
				if is_instance_valid(mi):
					mi.transparency = 0.0
			to_remove.append(bid)
	for bid in to_remove:
		_occ_states.erase(bid)
	_active_faded_occluder_ids.sort()


func _clear_occluder_fades() -> void:
	for bid_v in _occ_states.keys():
		var st := _occ_states[bid_v] as Dictionary
		for m in (st["meshes"] as Array):
			var mi := m as MeshInstance3D
			if is_instance_valid(mi):
				mi.transparency = 0.0
	_occ_states.clear()
	_active_faded_occluder_ids.clear()


func get_party_camera_diagnostics() -> Dictionary:
	var min_pair := 999.0
	var any_stack := false
	var any_corridor := false
	var actors: Array[CharacterBody3D] = []
	if player_body != null and is_instance_valid(player_body):
		actors.append(player_body)
	if not _in_interior_mode:
		for comp in companions:
			var cb := comp.get("body", null) as CharacterBody3D
			if cb != null and is_instance_valid(cb) and cb.visible:
				actors.append(cb)

	for i in range(actors.size()):
		var a := actors[i]
		if _is_body_standing_on_party(a):
			any_stack = true
		for j in range(i + 1, actors.size()):
			var b := actors[j]
			var hdist := Vector2(a.global_position.x - b.global_position.x, a.global_position.z - b.global_position.z).length()
			min_pair = minf(min_pair, hdist)
			var dy := absf(a.global_position.y - b.global_position.y)
			if hdist < 0.58 and dy > 0.35 and dy < 2.2:
				any_stack = true

	if not _in_interior_mode and player_body != null:
		var ppos := player_body.global_position
		var cam_pos := player_cam.global_position if (player_cam != null and player_cam.is_inside_tree()) else _compute_ideal_cam_pos(ppos, _cam_smooth_dist)
		var cam_xz := Vector2(cam_pos.x, cam_pos.z)
		var player_xz := Vector2(ppos.x, ppos.z)
		var seg := player_xz - cam_xz
		var seg_len := seg.length()
		var view_dir := (seg / seg_len) if seg_len > 0.05 else Vector2(0.0, -1.0)
		var cam_right := Vector2(-view_dir.y, view_dir.x)
		for comp in companions:
			var cb := comp.get("body", null) as CharacterBody3D
			if cb == null or not is_instance_valid(cb) or not cb.visible:
				continue
			if bool(comp.get("near_faded", false)) or float(comp.get("near_alpha", 0.0)) >= 0.45:
				continue
			if absf(cb.global_position.y - ppos.y) >= 3.2:
				continue
			var cor := _eval_cam_corridor(Vector2(cb.global_position.x, cb.global_position.z), cam_xz, player_xz, view_dir, cam_right, seg_len)
			if bool(cor.get("true_blocking", false)):
				any_corridor = true
				break

	return {
		"min_pair_horiz_dist_m": snappedf(min_pair, 0.001),
		"any_head_stack": any_stack,
		"any_in_cam_corridor": any_corridor,
		"faded_occluder_ids": _active_faded_occluder_ids.duplicate(),
		"cam_pulled_in": _cam_pulled_in,
	}


func _build_aren_occlusion_silhouette() -> void:
	_aren_silhouette_meshes.clear()
	_hero_silhouette_active = false
	if _aren_visual == null:
		return
	if _silhouette_mat == null:
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_back, blend_mix, shadows_disabled;
uniform vec4 silhouette_color : source_color = vec4(1.0, 0.80, 0.34, 0.56);
void fragment() {
	float ndotv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float rim = mix(0.28, 1.0, pow(1.0 - ndotv, 1.55));
	ALBEDO = silhouette_color.rgb;
	ALPHA = silhouette_color.a * rim;
}
"""
		_silhouette_mat = ShaderMaterial.new()
		_silhouette_mat.shader = sh

	var stack: Array[Node] = [_aren_visual]
	var orig_meshes: Array[MeshInstance3D] = []
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		if cur is Node3D and str(cur.name).begins_with("Part_face_"):
			continue
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null and mi.name != "ContactShadowDisc" and not str(mi.name).begins_with("ArenSilhouette_"):
				orig_meshes.append(mi)
		for ch in cur.get_children():
			stack.append(ch)

	for orig_mi in orig_meshes:
		var sil := MeshInstance3D.new()
		sil.name = "ArenSilhouette_%d" % _aren_silhouette_meshes.size()
		sil.mesh = orig_mi.mesh
		sil.material_override = _silhouette_mat
		sil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sil.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		sil.visible = false
		orig_mi.add_child(sil)
		_aren_silhouette_meshes.append(sil)


func _set_hero_silhouette_active(active: bool) -> void:
	if _hero_silhouette_active == active:
		return
	_hero_silhouette_active = active
	for sil in _aren_silhouette_meshes:
		if is_instance_valid(sil):
			sil.visible = active


func _update_hero_occlusion_silhouette(cam_pos: Vector3) -> void:
	if _in_interior_mode or _in_seamless_interior or _seamless_blend > 0.5 or player_body == null or not player_body.is_inside_tree() or _aren_silhouette_meshes.is_empty():
		_set_hero_silhouette_active(false)
		return
	var chest_pt := player_body.global_position + Vector3(0.0, 0.95, 0.0)
	var span := chest_pt - cam_pos
	var dist := span.length()
	if dist < 0.45:
		_set_hero_silhouette_active(false)
		return
	var world := player_body.get_world_3d()
	if world == null or world.direct_space_state == null:
		_set_hero_silhouette_active(false)
		return
	var sil_excl: Array[RID] = [player_body.get_rid()]
	if _seamless_blend > 0.01 or _seamless_exit_grace_timer > 0.0:
		for b_rid in [_seamless_active_cam_blocker_rid, _seamless_last_cam_blocker_rid]:
			if b_rid.is_valid() and not sil_excl.has(b_rid):
				sil_excl.append(b_rid)
	_q_sil_ray.from = cam_pos
	_q_sil_ray.to = chest_pt - (span / dist) * 0.28
	_q_sil_ray.collision_mask = R24CollisionBuilder.LAYER_CAMERA_WALL
	_q_sil_ray.collide_with_areas = false
	_q_sil_ray.collide_with_bodies = true
	_q_sil_ray.hit_from_inside = false
	_q_sil_ray.exclude = sil_excl
	var hit := world.direct_space_state.intersect_ray(_q_sil_ray)
	_set_hero_silhouette_active(not hit.is_empty())


func _compute_ideal_cam_pos(anchor_pos: Vector3, dist_m: float) -> Vector3:
	var yaw_r := deg_to_rad(_cam_yaw_deg)
	var pitch_r := deg_to_rad(_cam_pitch_deg)
	var back_dir := Vector3(sin(yaw_r) * cos(pitch_r), -sin(pitch_r), cos(yaw_r) * cos(pitch_r)).normalized()
	return anchor_pos + Vector3(0.0, 1.32, 0.0) + back_dir * dist_m


func _eval_cam_corridor(
	pt_xz: Vector2,
	cam_xz: Vector2,
	player_xz: Vector2,
	view_dir: Vector2,
	cam_right: Vector2,
	seg_len: float
) -> Dictionary:
	var rel := pt_xz - cam_xz
	var t := rel.dot(view_dir) / maxf(0.1, seg_len)
	var perp_signed := rel.dot(cam_right)
	var perp_dist := absf(perp_signed)
	var dist_to_cam := pt_xz.distance_to(cam_xz)
	var in_corridor := (perp_dist < 1.25 and t >= -0.15 and t <= 0.95)
	var in_cam_zone := (dist_to_cam < 1.85)
	var true_blocking := (perp_dist < 0.72 and t >= 0.05 and t <= 0.88) or (dist_to_cam < 1.50)
	return {
		"t": t,
		"perp_signed": perp_signed,
		"perp_dist": perp_dist,
		"dist_to_cam": dist_to_cam,
		"in_corridor": in_corridor,
		"in_cam_zone": in_cam_zone,
		"blocking": in_corridor or in_cam_zone,
		"true_blocking": true_blocking,
	}


func _probe_ground_dual(wx: float, wz: float, ref_y: float) -> Dictionary:
	if player_body != null and player_body.is_inside_tree():
		var hit := _ray_floor_only(Vector3(wx, ref_y + 1.15, wz), 2.5)
		if bool(hit["hit"]):
			return {"hit": true, "y": float(hit["y"]), "from_registry": false}
	if _support_registry != null:
		var q := _support_registry.query_top_y(wx, wz, ref_y + 0.85, false)
		if bool(q.get("hit", false)) and not bool(q.get("is_water", false)):
			return {"hit": true, "y": float(q["y"]), "from_registry": true}
	return {"hit": false, "y": ref_y, "from_registry": false}


func _is_point_clear_of_solids_frame0(cand: Vector3, r_pad: float) -> bool:
	if _collision_builder == null:
		return true
	var ents := _collision_builder.registered_solid_entities
	if _shape_list_overlaps_point(ents, cand, r_pad):
		return false
	var rails := _collision_builder.get_collision_export_spec().get("guardrails", []) as Array
	if _shape_list_overlaps_point(rails, cand, r_pad):
		return false
	return true


func _shape_list_overlaps_point(specs: Array, cand: Vector3, r_pad: float) -> bool:
	for sp_v in specs:
		var sp := sp_v as Dictionary
		var pos := sp.get("pos", Vector3.ZERO) as Vector3
		var kind := str(sp.get("shape", "box"))
		if kind == "cylinder":
			var h := float(sp.get("height", 1.0))
			if cand.y + HERO_HEIGHT_M <= pos.y - h * 0.5 or cand.y >= pos.y + h * 0.5:
				continue
			var rad := float(sp.get("radius", 0.5))
			if Vector2(cand.x - pos.x, cand.z - pos.z).length() < rad + r_pad:
				return true
		else:
			var sz := sp.get("size", Vector3.ONE) as Vector3
			if cand.y + HERO_HEIGHT_M <= pos.y - sz.y * 0.5 or cand.y >= pos.y + sz.y * 0.5:
				continue
			var inv_b := Basis.IDENTITY
			if sp.has("basis") and sp["basis"] is Basis:
				inv_b = (sp["basis"] as Basis).inverse()
			else:
				inv_b = Basis(Vector3.UP, -deg_to_rad(float(sp.get("yaw", 0.0))))
			var loc := inv_b * Vector3(cand.x - pos.x, 0.0, cand.z - pos.z)
			if absf(loc.x) < sz.x * 0.5 + r_pad and absf(loc.z) < sz.z * 0.5 + r_pad:
				return true
	return false


func _is_formation_spot_clear(
	cb: CharacterBody3D,
	cand: Vector3,
	anchor: Vector3,
	placed: Array[Vector3],
	min_player_d: float,
	min_other_d: float
) -> bool:
	if Vector2(cand.x - anchor.x, cand.z - anchor.z).length() < min_player_d:
		return false
	for p in placed:
		if Vector2(cand.x - p.x, cand.z - p.z).length() < min_other_d:
			return false
	if not _is_capsule_clear(cb, cand):
		return false
	if not _is_point_clear_of_solids_frame0(cand, 0.34):
		return false
	return true


func _recheck_formation_after_physics_sync() -> void:
	if player_body == null or not player_body.is_inside_tree():
		return
	var ppos := player_body.global_position
	var cam_pos := player_cam.global_position if (player_cam != null and player_cam.is_inside_tree()) else _compute_ideal_cam_pos(ppos, _cam_target_dist)
	var cam_xz := Vector2(cam_pos.x, cam_pos.z)
	var player_xz := Vector2(ppos.x, ppos.z)
	var seg := player_xz - cam_xz
	var seg_len := seg.length()
	var view_dir := (seg / seg_len) if seg_len > 0.05 else Vector2(0.0, -1.0)
	var cam_right := Vector2(-view_dir.y, view_dir.x)

	var need_reposition := false
	var snap_ys: Array[float] = []
	for ci in range(companions.size()):
		var cb := companions[ci].get("body", null) as CharacterBody3D
		if cb == null or not cb.visible:
			snap_ys.append(0.0)
			continue
		var cp := cb.global_position
		var fhit := _ray_floor_only(Vector3(cp.x, ppos.y + 1.15, cp.z), 2.5)
		if not bool(fhit["hit"]) or absf(float(fhit["y"]) - ppos.y) >= 0.85:
			need_reposition = true
			break
		var fy := float(fhit["y"])
		snap_ys.append(fy)
		var cand := Vector3(cp.x, fy, cp.z)
		if not _is_capsule_clear(cb, cand):
			need_reposition = true
			break
		if Vector2(cp.x - ppos.x, cp.z - ppos.z).length() < 0.90:
			need_reposition = true
			break
		var cor := _eval_cam_corridor(Vector2(cp.x, cp.z), cam_xz, player_xz, view_dir, cam_right, seg_len)
		if bool(cor["blocking"]):
			need_reposition = true
			break
		for cj in range(ci):
			var ob := companions[cj].get("body", null) as CharacterBody3D
			if ob != null and ob.visible:
				if Vector2(cp.x - ob.global_position.x, cp.z - ob.global_position.z).length() < 0.85:
					need_reposition = true
					break
		if need_reposition:
			break

	if need_reposition:
		place_party_triangle_formation(ppos, player_body.rotation_degrees.y)
	else:
		for ci in range(companions.size()):
			var cb := companions[ci].get("body", null) as CharacterBody3D
			if cb != null and cb.visible and absf(cb.global_position.y - snap_ys[ci]) > 0.02:
				cb.global_position.y = snap_ys[ci]
				cb.reset_physics_interpolation()


func _clamp_target_out_of_corridor(
	cb: CharacterBody3D,
	raw_target: Vector3,
	ppos: Vector3,
	cam_xz: Vector2,
	player_xz: Vector2,
	view_dir: Vector2,
	cam_right: Vector2,
	seg_len: float,
	flank_sgn: float
) -> Vector3:
	var t_xz := Vector2(raw_target.x, raw_target.z)
	var cor := _eval_cam_corridor(t_xz, cam_xz, player_xz, view_dir, cam_right, seg_len)
	if not bool(cor["blocking"]):
		return raw_target
	var side_sgn := 1.0 if float(cor["perp_signed"]) >= 0.0 else -1.0
	if absf(float(cor["perp_signed"])) < 0.15:
		side_sgn = flank_sgn
	for s_try in [side_sgn, -side_sgn]:
		var lat_pt := cam_xz + view_dir * clampf(float(cor["t"]) * seg_len, 0.4, maxf(0.8, seg_len)) + cam_right * (float(s_try) * 1.50)
		var cand3 := Vector3(lat_pt.x, ppos.y, lat_pt.y)
		var fchk := _ray_floor_only(cand3 + Vector3(0.0, 1.1, 0.0), 2.4)
		if bool(fchk["hit"]) and absf(float(fchk["y"]) - ppos.y) < 1.2:
			cand3.y = float(fchk["y"])
			if _is_capsule_clear(cb, cand3):
				return cand3
	# Narrow alley fallback: forward-flank past player
	var fwd_pt := player_xz + view_dir * 1.25 + cam_right * (flank_sgn * 0.72)
	return Vector3(fwd_pt.x, ppos.y, fwd_pt.y)


func _choose_best_lateral_escape_side(
	cb: CharacterBody3D,
	ci: int,
	cpos: Vector3,
	cam_right: Vector2,
	perp_signed: float,
	flank_sgn: float
) -> Dictionary:
	var best_side := flank_sgn
	var best_score := -1e9
	var best_clear := 0.0
	var best_floor := false
	for s_v in [-1.0, 1.0]:
		var sgn := float(s_v)
		var dir2 := cam_right * sgn
		var dir3 := Vector3(dir2.x, 0.0, dir2.y)
		var w_clear := _probe_horiz_wall_dist(cb, cpos, dir3, 2.0)
		var probe_pt := cpos + dir3 * minf(1.35, maxf(0.65, w_clear - 0.25))
		var fhit := _ray_floor_only(probe_pt + Vector3(0.0, 1.1, 0.0), 2.4)
		var has_floor := bool(fhit["hit"]) and absf(float(fhit["y"]) - cpos.y) < 1.1
		var score := w_clear + (10.0 if has_floor else -10.0)
		if absf(perp_signed) > 0.20 and signf(perp_signed) == sgn:
			score += 0.65
		elif absf(perp_signed) <= 0.20 and sgn == flank_sgn:
			score += 0.35
		for cj in range(companions.size()):
			if cj == ci:
				continue
			var ob := companions[cj].get("body", null) as CharacterBody3D
			if ob != null and ob.visible:
				if Vector2(probe_pt.x - ob.global_position.x, probe_pt.z - ob.global_position.z).length() < 0.85:
					score -= 1.5
		if score > best_score:
			best_score = score
			best_side = sgn
			best_clear = w_clear
			best_floor = has_floor
	return {"side": best_side, "clear": best_clear, "has_floor": best_floor}


func _is_narrow_escape_dir_usable(cb: CharacterBody3D, cpos: Vector3, dir2: Vector2) -> bool:
	var dir3 := Vector3(dir2.x, 0.0, dir2.y)
	if _probe_horiz_wall_dist(cb, cpos, dir3, 1.0) < 0.55:
		return false
	var fhit := _ray_floor_only(cpos + dir3 * 0.75 + Vector3(0.0, 1.1, 0.0), 2.4)
	return bool(fhit["hit"]) and absf(float(fhit["y"]) - cpos.y) < 1.1


func _is_horiz_wall_between(body: CharacterBody3D, from_foot: Vector3, to_foot: Vector3) -> bool:
	if body == null or not body.is_inside_tree():
		return false
	var world := body.get_world_3d()
	if world == null or world.direct_space_state == null:
		return false
	var p0 := from_foot + Vector3(0.0, 0.85, 0.0)
	var p1 := to_foot + Vector3(0.0, 0.85, 0.0)
	if p0.distance_squared_to(p1) < 0.04:
		return false
	_q_side_ray.from = p0
	_q_side_ray.to = p1
	_q_side_ray.collision_mask = R24CollisionBuilder.LAYER_SOLID | R24CollisionBuilder.LAYER_GUARDRAIL
	_q_side_ray.collide_with_areas = false
	_q_side_ray.collide_with_bodies = true
	_q_side_ray.hit_from_inside = false
	_q_side_ray.exclude = [body.get_rid()]
	return not world.direct_space_state.intersect_ray(_q_side_ray).is_empty()


func _probe_horiz_wall_dist(body: CharacterBody3D, origin_foot: Vector3, dir: Vector3, max_dist: float) -> float:
	if body == null or not body.is_inside_tree():
		return max_dist
	var world := body.get_world_3d()
	if world == null or world.direct_space_state == null:
		return max_dist
	var d_flat := Vector3(dir.x, 0.0, dir.z)
	if d_flat.length_squared() < 1e-6:
		return max_dist
	d_flat = d_flat.normalized()
	_q_side_ray.from = origin_foot + Vector3(0.0, 0.78, 0.0)
	_q_side_ray.to = _q_side_ray.from + d_flat * max_dist
	_q_side_ray.collision_mask = R24CollisionBuilder.LAYER_SOLID | R24CollisionBuilder.LAYER_GUARDRAIL
	_q_side_ray.collide_with_areas = false
	_q_side_ray.collide_with_bodies = true
	_q_side_ray.hit_from_inside = false
	_q_side_ray.exclude = [body.get_rid()]
	var hit := world.direct_space_state.intersect_ray(_q_side_ray)
	if hit.is_empty():
		return max_dist
	return _q_side_ray.from.distance_to(hit["position"] as Vector3)


func _is_party_body(obj: Object) -> bool:
	if obj == null:
		return false
	if obj == player_body:
		return true
	for c in companions:
		if c.get("body", null) == obj:
			return true
	return false


func _is_body_standing_on_party(body: CharacterBody3D) -> bool:
	if body == null or not is_instance_valid(body):
		return false
	for si in range(body.get_slide_collision_count()):
		var kcol := body.get_slide_collision(si)
		if kcol != null and _is_party_body(kcol.get_collider()) and kcol.get_normal().y > 0.35:
			return true
	return false


func _resolve_player_anti_head_stack() -> void:
	if player_body == null:
		return
	var ppos := player_body.global_position
	var stepped_comp: CharacterBody3D = null
	for si in range(player_body.get_slide_collision_count()):
		var kcol := player_body.get_slide_collision(si)
		if kcol != null and kcol.get_normal().y > 0.35:
			var col := kcol.get_collider()
			if col != player_body and _is_party_body(col) and col is CharacterBody3D:
				stepped_comp = col as CharacterBody3D
				break

	var cam_pos := player_cam.global_position if (player_cam != null and player_cam.is_inside_tree()) else _compute_ideal_cam_pos(ppos, _cam_smooth_dist)
	var cam_xz := Vector2(cam_pos.x, cam_pos.z)
	var player_xz := Vector2(ppos.x, ppos.z)
	var seg := player_xz - cam_xz
	var seg_len := seg.length()
	var view_dir := (seg / seg_len) if seg_len > 0.05 else Vector2(0.0, -1.0)
	var cam_right := Vector2(-view_dir.y, view_dir.x)

	var player_was_elevated := false
	for ci in range(companions.size()):
		var cb := companions[ci].get("body", null) as CharacterBody3D
		if cb == null or not cb.visible:
			continue
		var cp := cb.global_position
		var hdist := Vector2(ppos.x - cp.x, ppos.z - cp.z).length()
		var dy := ppos.y - cp.y
		var stack_hit := (cb == stepped_comp) or (hdist < 0.58 and absf(dy) > 0.35 and absf(dy) < 2.2)
		var overlap_hit := (hdist < 0.56 and absf(dy) < 1.85)
		if stack_hit or overlap_hit:
			if dy > 0.35 or cb == stepped_comp:
				player_was_elevated = true
			var flank_sgn := -1.0 if (ci % 2 == 0) else 1.0
			var esc_dir := Vector3(cp.x - ppos.x, 0.0, cp.z - ppos.z)
			if esc_dir.length_squared() < 0.001:
				esc_dir = Vector3(cam_right.x * flank_sgn, 0.0, cam_right.y * flank_sgn)
			else:
				esc_dir = esc_dir.normalized()
			var safe_pt := _find_clear_companion_spot(cb, ci, ppos, esc_dir, 0.72, cp, true)
			cb.global_position = safe_pt
			cb.velocity.y = 0.0
			cb.reset_physics_interpolation()

	if player_was_elevated:
		var f_chk := _ray_floor_only(Vector3(ppos.x, ppos.y + 0.45, ppos.z), 2.4)
		if bool(f_chk["hit"]):
			var fy := float(f_chk["y"])
			if ppos.y > fy + 0.04 and ppos.y - fy < 2.1:
				player_body.global_position.y = fy
				player_body.velocity.y = minf(player_body.velocity.y, 0.0)
				player_body.reset_physics_interpolation()


func _resolve_companion_anti_stack_and_overlap(
	cb: CharacterBody3D,
	ci: int,
	ppos: Vector3,
	cam_xz: Vector2,
	player_xz: Vector2,
	view_dir: Vector2,
	cam_right: Vector2,
	seg_len: float
) -> void:
	var cpos := cb.global_position
	var needs_slide := _is_body_standing_on_party(cb)
	if not needs_slide:
		var h_aren := Vector2(cpos.x - ppos.x, cpos.z - ppos.z).length()
		var dy_aren := absf(cpos.y - ppos.y)
		if (h_aren < 0.58 and dy_aren > 0.35 and dy_aren < 2.2) or (h_aren < 0.64 and dy_aren < 1.85):
			needs_slide = true
	if not needs_slide:
		for cj in range(companions.size()):
			if cj == ci:
				continue
			var ob := companions[cj].get("body", null) as CharacterBody3D
			if ob == null or not ob.visible:
				continue
			var h_oth := Vector2(cpos.x - ob.global_position.x, cpos.z - ob.global_position.z).length()
			var dy_oth := absf(cpos.y - ob.global_position.y)
			if (h_oth < 0.58 and dy_oth > 0.35 and dy_oth < 2.2) or (h_oth < 0.64 and dy_oth < 1.85):
				needs_slide = true
				break
	if not needs_slide and cb.is_on_floor():
		var fchk := _ray_floor_only(cpos + Vector3(0.0, 0.45, 0.0), 2.4)
		if bool(fchk["hit"]) and cpos.y - float(fchk["y"]) > 0.35 and cpos.y - float(fchk["y"]) < 2.2:
			needs_slide = true

	if needs_slide:
		var flank_sgn := -1.0 if (ci % 2 == 0) else 1.0
		var to_a2 := Vector2(cpos.x - ppos.x, cpos.z - ppos.z)
		var base_dir := Vector3(to_a2.x, 0.0, to_a2.y).normalized() if to_a2.length_squared() > 0.001 else Vector3(cam_right.x * flank_sgn, 0.0, cam_right.y * flank_sgn)
		var safe_pt := _find_clear_companion_spot(cb, ci, ppos, base_dir, 0.78, cpos, true)
		cb.global_position = safe_pt
		cb.velocity.y = 0.0
		cb.reset_physics_interpolation()
	else:
		# Soft floor snap if slightly hovering
		var fchk2 := _ray_floor_only(cpos + Vector3(0.0, 0.40, 0.0), 0.75)
		if bool(fchk2["hit"]) and not cb.is_on_floor():
			var fy2 := float(fchk2["y"])
			if cpos.y > fy2 and cpos.y - fy2 <= 0.35:
				cb.global_position.y = fy2
				cb.velocity.y = 0.0


func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.name = "R21PlayerHUD"
	hud_layer.layer = 10
	hud_layer.visible = false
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
	_lbl_pos.add_theme_color_override("font_color", Color("#CFC5B2"))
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
	_key_style_idle.bg_color = Color(0.14, 0.11, 0.08, 0.82)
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
	anchor.offset_left = -332
	anchor.offset_top = -184
	anchor.offset_right = -24
	anchor.offset_bottom = -20
	key_hud_layer.add_child(anchor)
	_key_hud_anchor = anchor

	var wrap := PanelContainer.new()
	wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	var wb := StyleBoxFlat.new()
	wb.bg_color = Color(0.09, 0.07, 0.05, 0.84)
	wb.border_color = Color("#D6B15F")
	wb.set_border_width_all(2)
	wb.set_corner_radius_all(10)
	wb.set_content_margin_all(10)
	wrap.add_theme_stylebox_override("panel", wb)
	anchor.add_child(wrap)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	wrap.add_child(vb)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	vb.add_child(top_row)

	var wasd_grid := GridContainer.new()
	wasd_grid.columns = 4
	wasd_grid.add_theme_constant_override("h_separation", 4)
	wasd_grid.add_theme_constant_override("v_separation", 4)
	top_row.add_child(wasd_grid)

	var key_slots := ["Q", "W", "E", "R", "A", "S", "D", ""]
	for ks in key_slots:
		if ks == "":
			var sp := Control.new()
			sp.custom_minimum_size = Vector2(32, 30)
			wasd_grid.add_child(sp)
		else:
			_add_key_cap(wasd_grid, ks, ks, Vector2(32, 30))

	var mod_col := VBoxContainer.new()
	mod_col.add_theme_constant_override("separation", 4)
	top_row.add_child(mod_col)
	_add_key_cap(mod_col, "Shift", "SHIFT 冲刺", Vector2(114, 30))
	_add_key_cap(mod_col, "Space", "SPACE 跳跃", Vector2(114, 30))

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
	if _key_hud_anchor != null and is_instance_valid(_key_hud_anchor):
		var reserved_h := 0.0
		if ui_hud != null and is_instance_valid(ui_hud) and ui_hud.has_method("get_bottom_right_reserved_height"):
			reserved_h = float(ui_hud.call("get_bottom_right_reserved_height"))
		var bot_off := -(20.0 + reserved_h + (12.0 if reserved_h > 0.0 else 0.0))
		_key_hud_anchor.offset_bottom = bot_off
		_key_hud_anchor.offset_top = bot_off - 164.0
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
		var tlabel := get_current_tier_label()
		_lbl_key_status.text = "%s | %.2f m/s" % [tlabel, spd]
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
	_lbl_tier.text = "当前层级: %s" % get_current_tier_label()
	_lbl_pos.text = "坐标: (%.1f, %.2f, %.1f)" % [p.x, p.y, p.z]


func _lerp_angle_deg(a_deg: float, b_deg: float, w: float) -> float:
	var diff := wrapf(b_deg - a_deg, -180.0, 180.0)
	return a_deg + diff * w
