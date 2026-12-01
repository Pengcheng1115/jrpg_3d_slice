extends Node
class_name R26PlayerController

## Round 26 Full 4-Tier HD-2D Playable Party, Elevator & Camera Controller.
## - Reuses R25HD2DSpriteActor (slim-proportion 4-frame walk cycles & distance cadence).
## - Preserves 100% of Octopath Arc-Length Trail Queue Companion AI:
##   zero camera-orbit circling, hard-latched `settled`, zero capsule bumping,
##   and smooth MOVE_ACCEL = 34.0 / MOVE_DECEL = 26.0.
## - Adds seamless AnimatableBody3D Mechanical Elevator Riding (0m <-> +12m <-> +24m):
##   locks/carries Aren + Lina + Mia smoothly with the platform (NO reset_physics_interpolation()
##   during the ride, smooth Y tracking, re-seeds trail inside car on arrival so companions
##   walk off cleanly with zero falling or teleport pops!).
## - Supports smooth camera blending for BOTH GrandTavern (8.4m, -18.5°, FOV 52°)
##   AND GuildHall (7.2m, -20.0°, FOV 50°).
## - Supports [1..6] teleports matching r26_city_contract.json -> teleport_spots,
##   [T] tilt-shift toggle, [H] help, [B] bag/equip, [E] interact, Q/R + RMB orbit,
##   and scroll zoom (5.5..14.0 m).
## - Strict Gate G2 compliance: PHYSICS_INTERPOLATION_MODE_OFF on pivot & camera updated in _process().

const LAYER_WALKABLE := 1
const LAYER_SOLID := 2
const LAYER_NPC := 4
const LAYER_PLAYER := 8
const LAYER_COMPANION := 16
const LAYER_GUARDRAIL := 32
const LAYER_CAMERA_WALL := 128

const CHAR_HEIGHT_M := 1.62
const WALK_SPEED := 5.8
const SPRINT_SPEED := 9.0
const MOVE_ACCEL := 34.0
const MOVE_DECEL := 26.0
const JUMP_SPEED := 6.8
const GRAVITY := 20.0
const TRAIL_STEP_M := 0.14
const TRAIL_MAX_PTS := 160
const COMP_ARC_DISTS := [1.35, 2.55]

const EXTERIOR_DEFAULT_DIST := 9.0
const EXTERIOR_DEFAULT_PITCH := -20.0
const EXTERIOR_DEFAULT_FOV := 48.0
const EXTERIOR_PIVOT_Y := 1.05

const TAVERN_DEFAULT_DIST := 8.4
const TAVERN_DEFAULT_PITCH := -18.5
const TAVERN_DEFAULT_FOV := 52.0
const INTERIOR_PIVOT_Y := 1.05
const INTERIOR_BLEND_SEC := 0.50

const MIN_ZOOM_DIST := 5.5
const MAX_ZOOM_DIST := 14.0

const ELEV_SHAFT_XZ := Vector2(22.0, 46.0)
const ELEV_DECK_HALF_M := 1.80

signal interact_pressed()
signal bag_pressed()
signal landmark_teleported(spot_id: String, label: String)

var player_body: CharacterBody3D = null
var player_cam: Camera3D = null
var aren_actor: R25HD2DSpriteActor = null
var companions: Array[Dictionary] = []

var _actors_root: Node3D = null
var _mats: Object = null
var _lighting_rig: Object = null
var _ui_hud: Node = null
var _elevator_builder: Node = null
var _camera_exclude_rids: Array[RID] = []
var _teleport_spots: Dictionary = {}
var _default_spawn: Dictionary = {}

var _camera_pivot: Node3D = null
var _cam_yaw_deg: float = 0.0
var _cam_yaw_vel: float = 0.0
var _cam_pitch_deg: float = EXTERIOR_DEFAULT_PITCH
var _cam_dist: float = EXTERIOR_DEFAULT_DIST
var _cam_target_dist: float = EXTERIOR_DEFAULT_DIST
var _cam_smooth_dist: float = EXTERIOR_DEFAULT_DIST
var _cam_smooth_y: float = 25.05
var _has_cam_smooth: bool = false

var _in_interior: bool = false
var _interior_building_id: String = ""
var _interior_floor_idx: int = -1
var _interior_room_title: String = ""
var _interior_rec_dist: float = TAVERN_DEFAULT_DIST
var _interior_rec_pitch: float = TAVERN_DEFAULT_PITCH
var _interior_rec_fov: float = TAVERN_DEFAULT_FOV
var _interior_blend_raw: float = 0.0
var _interior_blend: float = 0.0
var _effective_dist: float = EXTERIOR_DEFAULT_DIST
var _effective_pitch: float = EXTERIOR_DEFAULT_PITCH
var _effective_fov: float = EXTERIOR_DEFAULT_FOV

var _riding_elevator: bool = false
var _last_elev_y: float = 0.0
var _elev_shaft_center: Vector2 = ELEV_SHAFT_XZ

var _active: bool = false
var _input_locked: bool = false
var _rmb_dragging: bool = false
var _mouse_captured: bool = false

var _breadcrumbs: Array[Vector3] = []
var _last_facing_yaw_deg: float = 180.0
var _pending_formation_recheck: bool = false
var _player_idle_anchor: Vector3 = Vector3.ZERO
var _player_was_moving: bool = false

var _scripted_enabled: bool = false
var _scripted_keys: Dictionary = {
	"W": false, "A": false, "S": false, "D": false,
	"Q": false, "R": false, "Shift": false, "Space": false, "E": false,
}
var _scripted_world_dir: Vector3 = Vector3.ZERO
var _scripted_use_world_dir: bool = false
var _scripted_speed_override: float = -1.0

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


func setup(
	actors_root: Node3D,
	mats: Object,
	lighting_rig: Object = null,
	contract: Dictionary = {}
) -> void:
	_actors_root = actors_root
	_mats = mats
	_lighting_rig = lighting_rig
	_parse_contract(contract)
	_clear_existing()
	_spawn_party()


func _parse_contract(contract: Dictionary) -> void:
	_teleport_spots.clear()
	var spots := contract.get("teleport_spots", {}) as Dictionary
	for k in spots.keys():
		var sd := spots[k] as Dictionary
		var p := sd.get("pos", [0.0, 24.0, 16.5]) as Array
		_teleport_spots[str(k)] = {
			"label": str(sd.get("label", "Landmark %s" % str(k))),
			"pos": Vector3(float(p[0]), float(p[1]), float(p[2])),
			"yaw": float(sd.get("yaw", 180.0)),
			"cam_yaw": float(sd.get("cam_yaw", 0.0)),
		}
	if _teleport_spots.is_empty():
		_teleport_spots = {
			"1": {"label": "0m 河港水车下城", "pos": Vector3(0.0, 0.0, 64.0), "yaw": 180.0, "cam_yaw": 0.0},
			"2": {"label": "+12m 崖壁中城·七孔桥头", "pos": Vector3(-28.0, 12.0, 34.0), "yaw": 90.0, "cam_yaw": -75.0},
			"3": {"label": "+24m 拱廊集市主街", "pos": Vector3(0.0, 24.0, 16.5), "yaw": 180.0, "cam_yaw": 0.0},
			"4": {"label": "+26.4m 晨风大酒馆 1F 大厅", "pos": Vector3(0.0, 26.44, -26.5), "yaw": 180.0, "cam_yaw": 0.0},
			"5": {"label": "+34m 晨风圣堂高台", "pos": Vector3(6.0, 34.0, -52.0), "yaw": 45.0, "cam_yaw": -35.0},
			"6": {"label": "+46m 巨风车峰顶观景台", "pos": Vector3(0.0, 46.0, -72.0), "yaw": 0.0, "cam_yaw": 180.0},
		}

	var ds := contract.get("default_spawn", {}) as Dictionary
	if not ds.is_empty():
		var dp := ds.get("pos", [0.0, 24.0, 16.5]) as Array
		_default_spawn = {
			"pos": Vector3(float(dp[0]), float(dp[1]), float(dp[2])),
			"yaw": float(ds.get("yaw", 180.0)),
			"cam_yaw": float(ds.get("cam_yaw", 0.0)),
		}
	else:
		_default_spawn = {"pos": Vector3(0.0, 24.0, 16.5), "yaw": 180.0, "cam_yaw": 0.0}

	var eshaft := contract.get("elevator_shaft", {}) as Dictionary
	if not eshaft.is_empty():
		_elev_shaft_center = Vector2(float(eshaft.get("x", 22.0)), float(eshaft.get("z", 46.0)))


func bind_ui_hud(hud: Node) -> void:
	_ui_hud = hud


func bind_elevator_builder(builder: Node) -> void:
	_elevator_builder = builder


func set_camera_exclude_rids(rids: Array[RID]) -> void:
	_camera_exclude_rids = rids.duplicate()


func set_active(enabled: bool) -> void:
	_active = enabled
	if enabled and player_cam != null:
		player_cam.current = true


func set_input_locked(locked: bool) -> void:
	_input_locked = locked
	if locked and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		_mouse_captured = false


func set_scripted_input(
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


func set_tavern_state(state: Dictionary) -> void:
	set_seamless_interior_state(state, {})


func set_seamless_interior_state(tavern_state: Dictionary, guild_state: Dictionary = {}) -> void:
	var in_tav := bool(tavern_state.get("in_tavern", tavern_state.get("in_seamless_interior", false)))
	var in_guild := bool(guild_state.get("in_guild_hall", guild_state.get("in_guild", guild_state.get("in_seamless_interior", false))))
	var active_state: Dictionary = {}
	var bld_id := ""
	if in_tav:
		active_state = tavern_state
		bld_id = str(tavern_state.get("building_id", "grand_tavern"))
	elif in_guild:
		active_state = guild_state
		bld_id = str(guild_state.get("building_id", "guild_hall"))
	else:
		# Preserve outdoor deck titles (e.g. Grand Tavern Canyon Balcony / Plaza Balcony)
		var tav_title := str(tavern_state.get("room_title", ""))
		var gld_title := str(guild_state.get("room_title", ""))
		_in_interior = false
		_interior_building_id = ""
		_interior_floor_idx = -1
		_interior_room_title = tav_title if not tav_title.is_empty() else gld_title
		return

	_in_interior = true
	_interior_building_id = bld_id
	_interior_floor_idx = int(active_state.get("floor_idx", 0))
	var default_title := "晨风冒险者行会" if bld_id == "guild_hall" else "晨风大酒馆 · 1F 挑高大厅"
	_interior_room_title = str(active_state.get("room_title", default_title))
	var default_dist := 7.2 if bld_id == "guild_hall" else TAVERN_DEFAULT_DIST
	var default_pitch := -20.0 if bld_id == "guild_hall" else TAVERN_DEFAULT_PITCH
	var default_fov := 50.0 if bld_id == "guild_hall" else TAVERN_DEFAULT_FOV
	_interior_rec_dist = clampf(float(active_state.get("recommended_cam_dist", default_dist)), 5.5, 11.5)
	_interior_rec_pitch = clampf(float(active_state.get("recommended_cam_pitch", default_pitch)), -32.0, -10.0)
	_interior_rec_fov = clampf(float(active_state.get("recommended_cam_fov", default_fov)), 44.0, 58.0)


func get_tavern_state() -> Dictionary:
	return get_seamless_interior_state()


func get_seamless_interior_state() -> Dictionary:
	return {
		"in_tavern": _in_interior and _interior_building_id == "grand_tavern",
		"in_guild": _in_interior and _interior_building_id == "guild_hall",
		"in_seamless_interior": _in_interior,
		"building_id": _interior_building_id,
		"floor_idx": _interior_floor_idx,
		"room_title": _interior_room_title,
		"blend": _interior_blend,
		"effective_dist": _effective_dist,
		"effective_pitch_deg": _effective_pitch,
		"effective_fov_deg": _effective_fov,
	}


func is_riding_elevator() -> bool:
	return _riding_elevator


func get_party_positions() -> Array[Vector3]:
	var pts: Array[Vector3] = []
	if player_body != null:
		pts.append(player_body.global_position)
	for c in companions:
		var cb := c.get("body", null) as CharacterBody3D
		if cb != null and is_instance_valid(cb) and cb.visible:
			pts.append(cb.global_position)
	return pts


func get_camera_forward_xz() -> Vector3:
	if player_cam == null:
		return Vector3(0.0, 0.0, -1.0)
	var b := player_cam.global_transform.basis
	var f := Vector3(-b.z.x, 0.0, -b.z.z)
	return f.normalized() if f.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)


func get_camera_pose() -> Dictionary:
	return {
		"cam_pos": player_cam.global_position if player_cam != null else Vector3.ZERO,
		"player_pos": player_body.global_position if player_body != null else Vector3.ZERO,
		"cam_yaw_deg": _cam_yaw_deg,
		"cam_pitch_deg": _effective_pitch,
		"cam_dist": _effective_dist,
		"fov_deg": player_cam.fov if player_cam != null else EXTERIOR_DEFAULT_FOV,
	}


func get_party_diagnostics() -> Dictionary:
	var min_pair := 999.0
	var any_corridor := false
	var actors: Array[CharacterBody3D] = []
	if player_body != null:
		actors.append(player_body)
	for c in companions:
		var cb := c.get("body", null) as CharacterBody3D
		if cb != null and is_instance_valid(cb) and cb.visible:
			actors.append(cb)
	for i in range(actors.size()):
		for j in range(i + 1, actors.size()):
			var a := actors[i].global_position
			var b := actors[j].global_position
			var hd := Vector2(a.x - b.x, a.z - b.z).length()
			min_pair = minf(min_pair, hd)
	if player_body != null and player_cam != null:
		var ppos := player_body.global_position
		var cam_xz := Vector2(player_cam.global_position.x, player_cam.global_position.z)
		var player_xz := Vector2(ppos.x, ppos.z)
		var seg := player_xz - cam_xz
		var seg_len := seg.length()
		var view_dir := (seg / seg_len) if seg_len > 0.05 else Vector2(0.0, -1.0)
		var cam_right := Vector2(-view_dir.y, view_dir.x)
		for c in companions:
			var cb := c.get("body", null) as CharacterBody3D
			if cb == null or not cb.visible:
				continue
			var cor := _eval_cam_corridor(Vector2(cb.global_position.x, cb.global_position.z), cam_xz, player_xz, view_dir, cam_right, seg_len)
			if bool(cor.get("true_blocking", false)):
				any_corridor = true
				break
	return {
		"min_pair_horiz_dist_m": snappedf(min_pair, 0.001),
		"any_in_cam_corridor": any_corridor,
	}


func teleport_to_spot(spot_id: String) -> void:
	if not _teleport_spots.has(spot_id):
		return
	var sp := _teleport_spots[spot_id] as Dictionary
	var pos := sp["pos"] as Vector3
	var yaw := float(sp["yaw"])
	var cyaw := float(sp["cam_yaw"])
	_riding_elevator = false
	snap_player_and_camera(pos, yaw, cyaw, EXTERIOR_DEFAULT_PITCH, _cam_dist)
	landmark_teleported.emit(spot_id, str(sp["label"]))
	if _ui_hud != null and _ui_hud.has_method("show_toast"):
		_ui_hud.call("show_toast", "已前往：%s" % str(sp["label"]), 2.0)


func snap_player_and_camera(
	world_pos: Vector3,
	player_yaw_deg: float,
	cam_yaw_deg: float,
	cam_pitch_deg: float = EXTERIOR_DEFAULT_PITCH,
	cam_dist: float = EXTERIOR_DEFAULT_DIST
) -> void:
	if player_body == null:
		return
	var g := _probe_ground(world_pos.x, world_pos.z, world_pos.y)
	var grounded := Vector3(world_pos.x, float(g["y"]), world_pos.z) if bool(g["hit"]) else world_pos
	player_body.velocity = Vector3.ZERO
	player_body.global_position = grounded
	_last_facing_yaw_deg = player_yaw_deg
	if aren_actor != null:
		aren_actor.set_facing_yaw_deg(player_yaw_deg)
		aren_actor.set_motion_state("idle", Vector3.ZERO)
	player_body.reset_physics_interpolation()

	_cam_yaw_deg = cam_yaw_deg
	_cam_yaw_vel = 0.0
	_cam_pitch_deg = clampf(cam_pitch_deg, -42.0, 12.0)
	_cam_dist = clampf(cam_dist, MIN_ZOOM_DIST, MAX_ZOOM_DIST)
	_cam_target_dist = _cam_dist
	_cam_smooth_dist = _cam_dist
	_cam_smooth_y = grounded.y + lerpf(EXTERIOR_PIVOT_Y, INTERIOR_PIVOT_Y, _interior_blend)
	_has_cam_smooth = true

	_probe_camera_spring_arm()
	_cam_smooth_dist = _cam_target_dist
	_seed_trail_behind(grounded, player_yaw_deg)
	place_party_triangle_formation(grounded, player_yaw_deg)
	_pending_formation_recheck = true
	_player_idle_anchor = grounded
	_player_was_moving = false

	_update_camera_transform(1.0, true)
	reset_actor_interpolation()


func _seed_trail_behind(anchor: Vector3, facing_yaw_deg: float, clamp_box_xz: Rect2 = Rect2()) -> void:
	_breadcrumbs.clear()
	var fwd := Vector3(sin(deg_to_rad(facing_yaw_deg)), 0.0, cos(deg_to_rad(facing_yaw_deg))).normalized()
	_breadcrumbs.append(anchor)
	var use_clamp := (clamp_box_xz.size.x > 0.1 and clamp_box_xz.size.y > 0.1)
	for i in range(1, 26):
		var d := float(i) * TRAIL_STEP_M
		var raw_p := anchor - fwd * d
		if use_clamp:
			raw_p.x = clampf(raw_p.x, clamp_box_xz.position.x, clamp_box_xz.end.x)
			raw_p.z = clampf(raw_p.z, clamp_box_xz.position.y, clamp_box_xz.end.y)
			raw_p.y = anchor.y
		else:
			var g := _probe_ground(raw_p.x, raw_p.z, anchor.y)
			if bool(g["hit"]) and absf(float(g["y"]) - anchor.y) < 1.2:
				raw_p.y = float(g["y"])
			else:
				raw_p.y = anchor.y
		_breadcrumbs.append(raw_p)


func reset_actor_interpolation() -> void:
	if player_body != null:
		player_body.reset_physics_interpolation()
	for c in companions:
		var cb := c.get("body", null) as CharacterBody3D
		if cb != null:
			cb.reset_physics_interpolation()
	if _camera_pivot != null:
		_camera_pivot.reset_physics_interpolation()
	if player_cam != null:
		player_cam.reset_physics_interpolation()


func _clear_existing() -> void:
	for c in companions:
		var cb := c.get("body", null) as Node
		if is_instance_valid(cb):
			cb.queue_free()
	companions.clear()
	if is_instance_valid(player_body):
		player_body.queue_free()
	player_body = null
	aren_actor = null
	if is_instance_valid(_camera_pivot):
		_camera_pivot.queue_free()
	_camera_pivot = null
	player_cam = null


func _configure_body(body: CharacterBody3D) -> void:
	body.wall_min_slide_angle = 0.0
	body.floor_max_angle = deg_to_rad(52.0)
	body.floor_snap_length = 0.35
	body.safe_margin = 0.015
	body.floor_stop_on_slope = true
	body.floor_block_on_wall = false


func _make_sprite_actor(char_key: String, enable_badge: bool) -> R25HD2DSpriteActor:
	var actor := R25HD2DSpriteActor.new()
	actor.name = "Actor_%s" % char_key
	var tex: Texture2D = null
	var mat: ShaderMaterial = null
	if _mats != null and _mats.has_method("get_char_sheet_texture"):
		tex = _mats.call("get_char_sheet_texture", char_key) as Texture2D
	if _mats != null and _mats.has_method("make_sprite_shader_mat"):
		mat = _mats.call("make_sprite_shader_mat", tex, 6, 4, 0.0) as ShaderMaterial
	if mat == null:
		var sh := ResourceLoader.load("res://shaders/round25_hd2d_xc2/r25_hd2d_sprite.gdshader") as Shader
		mat = ShaderMaterial.new()
		if sh != null:
			mat.shader = sh
	actor.setup_character(char_key, tex, mat, {"enable_prompt_badge": enable_badge})
	return actor


func _spawn_party() -> void:
	var spawn_pos := _default_spawn.get("pos", Vector3(0.0, 24.0, 16.5)) as Vector3
	var spawn_yaw := float(_default_spawn.get("yaw", 180.0))
	var spawn_cam_yaw := float(_default_spawn.get("cam_yaw", 0.0))

	player_body = CharacterBody3D.new()
	player_body.name = "PlayerAren"
	player_body.collision_layer = LAYER_PLAYER
	player_body.collision_mask = LAYER_WALKABLE | LAYER_SOLID | LAYER_NPC | LAYER_GUARDRAIL
	_configure_body(player_body)
	player_body.position = spawn_pos
	_actors_root.add_child(player_body)

	var pcol := CollisionShape3D.new()
	var pcap := CapsuleShape3D.new()
	pcap.radius = 0.30
	pcap.height = CHAR_HEIGHT_M
	pcol.shape = pcap
	pcol.position = Vector3(0.0, CHAR_HEIGHT_M * 0.5, 0.0)
	player_body.add_child(pcol)

	aren_actor = _make_sprite_actor("aren", false)
	aren_actor.set_facing_yaw_deg(spawn_yaw)
	player_body.add_child(aren_actor)

	# Permanent Gate G2 Strict Compliance: PHYSICS_INTERPOLATION_MODE_OFF on pivot & camera
	_camera_pivot = Node3D.new()
	_camera_pivot.name = "PlayerCameraPivot"
	_camera_pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_actors_root.add_child(_camera_pivot)

	player_cam = Camera3D.new()
	player_cam.name = "PlayerHD2DCamera"
	player_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	player_cam.fov = EXTERIOR_DEFAULT_FOV
	player_cam.near = 0.15
	player_cam.far = 680.0
	_camera_pivot.add_child(player_cam)

	for comp_key in ["lina", "mia"]:
		var cbody := CharacterBody3D.new()
		cbody.name = "Companion_%s" % comp_key
		cbody.collision_layer = LAYER_COMPANION
		cbody.collision_mask = LAYER_WALKABLE | LAYER_SOLID | LAYER_GUARDRAIL
		_configure_body(cbody)
		cbody.position = spawn_pos + Vector3(1.45, 0.0, 1.45)
		_actors_root.add_child(cbody)

		var ccol := CollisionShape3D.new()
		var ccap := CapsuleShape3D.new()
		ccap.radius = 0.25
		ccap.height = CHAR_HEIGHT_M
		ccol.shape = ccap
		ccol.position = Vector3(0.0, CHAR_HEIGHT_M * 0.5, 0.0)
		cbody.add_child(ccol)

		var cactor := _make_sprite_actor(comp_key, false)
		cactor.set_facing_yaw_deg(spawn_yaw)
		cbody.add_child(cactor)

		companions.append({
			"key": comp_key,
			"body": cbody,
			"actor": cactor,
			"facing_yaw": spawn_yaw,
			"stuck_ticks": 0,
			"settled": true,
			"settle_anchor": spawn_pos,
			"last_pos": spawn_pos,
			"still_ticks": 0,
		})

	snap_player_and_camera(spawn_pos, spawn_yaw, spawn_cam_yaw, EXTERIOR_DEFAULT_PITCH, EXTERIOR_DEFAULT_DIST)


func place_party_triangle_formation(anchor_pos: Vector3, facing_yaw_deg: float) -> void:
	if companions.is_empty():
		return
	var ag := _probe_ground(anchor_pos.x, anchor_pos.z, anchor_pos.y)
	var anchor := Vector3(anchor_pos.x, float(ag["y"]), anchor_pos.z) if bool(ag["hit"]) else anchor_pos
	var cam_pos := _compute_ideal_cam_pos(anchor, _cam_dist)
	var cam_xz := Vector2(cam_pos.x, cam_pos.z)
	var anchor_xz := Vector2(anchor.x, anchor.z)
	var seg := anchor_xz - cam_xz
	var seg_len := seg.length()
	var view_dir := (seg / seg_len) if seg_len > 0.05 else Vector2(0.0, -1.0)
	var cam_right := Vector2(-view_dir.y, view_dir.x)

	var p_fwd := Vector3(sin(deg_to_rad(facing_yaw_deg)), 0.0, cos(deg_to_rad(facing_yaw_deg))).normalized()
	var placed: Array[Vector3] = []

	for ci in range(companions.size()):
		var comp := companions[ci]
		var cb := comp["body"] as CharacterBody3D
		var cactor := comp["actor"] as R25HD2DSpriteActor
		var side_sign := -1.0 if (ci % 2 == 0) else 1.0
		var pref_deg := 132.0 if (ci % 2 == 0) else -132.0
		var chosen := Vector3.ZERO
		var found := false

		for r in [1.45, 1.75, 1.20, 2.10]:
			for d_ang in [0.0, 20.0, -20.0, 45.0, -45.0, 80.0, -80.0, 125.0, -125.0]:
				var dir3 := p_fwd.rotated(Vector3.UP, deg_to_rad(pref_deg + side_sign * float(d_ang)))
				var wx := anchor.x + dir3.x * float(r)
				var wz := anchor.z + dir3.z * float(r)
				var cg := _probe_ground(wx, wz, anchor.y)
				if not bool(cg["hit"]) or absf(float(cg["y"]) - anchor.y) > 0.85:
					continue
				var cand := Vector3(wx, float(cg["y"]), wz)
				if Vector2(cand.x - anchor.x, cand.z - anchor.z).length() < 1.05:
					continue
				var too_close := false
				for p_prev in placed:
					if Vector2(cand.x - p_prev.x, cand.z - p_prev.z).length() < 0.95:
						too_close = true
						break
				if too_close or not _is_capsule_clear(cb, cand):
					continue
				var cor := _eval_cam_corridor(Vector2(cand.x, cand.z), cam_xz, anchor_xz, view_dir, cam_right, seg_len)
				if bool(cor["blocking"]):
					continue
				chosen = cand
				found = true
				break
			if found:
				break

		if not found:
			var fdir := p_fwd.rotated(Vector3.UP, deg_to_rad(pref_deg))
			chosen = anchor + Vector3(fdir.x * 1.45, 0.0, fdir.z * 1.45)
			var fg := _probe_ground(chosen.x, chosen.z, anchor.y)
			if bool(fg["hit"]) and absf(float(fg["y"]) - anchor.y) < 1.2:
				chosen.y = float(fg["y"])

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


func _unhandled_input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_H:
			if _ui_hud != null and _ui_hud.has_method("toggle_controls_help"):
				_ui_hud.call("toggle_controls_help")
			return
		if kc == KEY_ESCAPE:
			_mouse_captured = not _mouse_captured
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED if _mouse_captured else Input.MOUSE_MODE_VISIBLE)
			return
		if _input_locked:
			return
		match kc:
			KEY_1:
				teleport_to_spot("1")
			KEY_2:
				teleport_to_spot("2")
			KEY_3:
				teleport_to_spot("3")
			KEY_4:
				teleport_to_spot("4")
			KEY_5:
				teleport_to_spot("5")
			KEY_6:
				teleport_to_spot("6")
			KEY_T:
				if _lighting_rig != null and _lighting_rig.has_method("toggle_tilt_shift"):
					var ts_on := bool(_lighting_rig.call("toggle_tilt_shift"))
					if _ui_hud != null and _ui_hud.has_method("show_toast"):
						_ui_hud.call("show_toast", "移轴边缘景深：%s" % ("已开启" if ts_on else "已关闭"), 2.2)
			KEY_B:
				bag_pressed.emit()
			KEY_E:
				interact_pressed.emit()
			KEY_C:
				_cam_yaw_deg = _last_facing_yaw_deg
	if _input_locked:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_rmb_dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_cam_dist = clampf(_cam_dist - 0.55, MIN_ZOOM_DIST, MAX_ZOOM_DIST)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_cam_dist = clampf(_cam_dist + 0.55, MIN_ZOOM_DIST, MAX_ZOOM_DIST)
	elif event is InputEventMouseMotion and (_mouse_captured or _rmb_dragging):
		var mm := event as InputEventMouseMotion
		_cam_yaw_deg -= mm.relative.x * 0.24
		_cam_pitch_deg = clampf(_cam_pitch_deg - mm.relative.y * 0.16, -38.0, -6.0)


func _physics_process(dt: float) -> void:
	if not _active or player_body == null:
		return
	if _pending_formation_recheck:
		_recheck_formation_after_physics_sync()
		_pending_formation_recheck = false

	var elev_handled := _step_elevator_riding(dt)
	if elev_handled:
		_probe_camera_spring_arm()
		return

	if not _input_locked:
		_step_player_movement(dt)
	else:
		player_body.velocity.x = 0.0
		player_body.velocity.z = 0.0
		if aren_actor != null:
			aren_actor.set_motion_state("idle", Vector3.ZERO)
	_step_companions(dt)
	_probe_camera_spring_arm()


func _step_elevator_riding(dt: float) -> bool:
	if _elevator_builder == null or not is_instance_valid(_elevator_builder) or not _elevator_builder.has_method("get_elevator_state"):
		_riding_elevator = false
		return false

	var es := _elevator_builder.call("get_elevator_state") as Dictionary
	if es.is_empty():
		_riding_elevator = false
		return false

	var car_center := es.get("platform_pos", es.get("car_center", Vector3(_elev_shaft_center.x, float(es.get("platform_y", es.get("car_y", 0.0))), _elev_shaft_center.y))) as Vector3
	var car_y := float(es.get("platform_y", es.get("car_y", car_center.y)))
	var elev_moving := bool(es.get("moving", es.get("is_moving", false)))
	var ppos := player_body.global_position
	var on_car_xz := absf(ppos.x - car_center.x) <= (ELEV_DECK_HALF_M + 0.35) and absf(ppos.z - car_center.z) <= (ELEV_DECK_HALF_M + 0.35)
	var near_car_y := absf(ppos.y - car_y) <= 1.35 or absf(ppos.y - _last_elev_y) <= 1.35

	if elev_moving and (_riding_elevator or (on_car_xz and near_car_y)):
		# Actively riding the moving AnimatableBody3D platform:
		# Avoid reset_physics_interpolation() so physics interpolation stays silk-smooth!
		var just_started := not _riding_elevator
		_riding_elevator = true
		_last_elev_y = car_y

		player_body.velocity = Vector3.ZERO
		player_body.global_position = Vector3(
			clampf(ppos.x, car_center.x - 1.15, car_center.x + 0.85),
			car_y,
			clampf(ppos.z, car_center.z - 0.85, car_center.z + 1.15)
		)
		if aren_actor != null:
			aren_actor.set_motion_state("idle", Vector3.ZERO)

		var ride_slots: Array[Vector2] = [
			Vector2(car_center.x - 0.80, car_center.z - 0.55),
			Vector2(car_center.x - 0.75, car_center.z + 0.75),
		]
		for ci in range(companions.size()):
			var comp := companions[ci]
			var cb := comp["body"] as CharacterBody3D
			var cactor := comp["actor"] as R25HD2DSpriteActor
			if cb == null:
				continue
			var slot_xz: Vector2 = ride_slots[ci % ride_slots.size()]
			if just_started:
				# Gently pull companions aboard if they stood right outside the gate
				var cur_xz := Vector2(cb.global_position.x, cb.global_position.z)
				var blended_xz := cur_xz.move_toward(slot_xz, 3.0)
				cb.global_position = Vector3(blended_xz.x, car_y, blended_xz.y)
			else:
				var cur_xz := Vector2(cb.global_position.x, cb.global_position.z)
				var next_xz := cur_xz.move_toward(slot_xz, 4.2 * dt)
				cb.global_position = Vector3(next_xz.x, car_y, next_xz.y)
			cb.velocity = Vector3.ZERO
			comp["settled"] = true
			comp["settle_anchor"] = player_body.global_position
			comp["last_pos"] = cb.global_position
			comp["still_ticks"] = 0
			if cactor != null:
				cactor.set_motion_state("idle", Vector3.ZERO)

		_breadcrumbs.clear()
		_breadcrumbs.append(player_body.global_position)
		return true

	if _riding_elevator and not elev_moving:
		# Arrived cleanly at target stop! Re-seed trail inside the car deck so companions walk off seamlessly.
		_riding_elevator = false
		_last_elev_y = car_y
		player_body.velocity = Vector3.ZERO
		player_body.global_position.y = car_y
		var deck_rect := Rect2(
			car_center.x - 1.25, car_center.z - 1.25,
			2.50, 2.50
		)
		_seed_trail_behind(player_body.global_position, _last_facing_yaw_deg, deck_rect)
		for comp in companions:
			var cb := comp["body"] as CharacterBody3D
			if cb != null:
				cb.velocity = Vector3.ZERO
				cb.global_position.y = car_y
				comp["settled"] = true
				comp["settle_anchor"] = player_body.global_position
				comp["last_pos"] = cb.global_position
		return false

	_last_elev_y = car_y
	return false


func _process(dt: float) -> void:
	if not _active or player_body == null:
		return
	var target_yaw_vel := 0.0
	if not _input_locked:
		var q_down := bool(_scripted_keys.get("Q", false)) if _scripted_enabled else Input.is_key_pressed(KEY_Q)
		var r_down := bool(_scripted_keys.get("R", false)) if _scripted_enabled else Input.is_key_pressed(KEY_R)
		if q_down:
			target_yaw_vel += 85.0
		if r_down:
			target_yaw_vel -= 85.0
	_cam_yaw_vel = lerpf(_cam_yaw_vel, target_yaw_vel, 1.0 - exp(-13.5 * clampf(dt, 0.0, 0.05)))
	_cam_yaw_deg += _cam_yaw_vel * dt
	_update_camera_transform(dt, false)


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

	var spd := (_scripted_speed_override if (_scripted_enabled and _scripted_speed_override > 0.0) else (SPRINT_SPEED if sprinting else WALK_SPEED))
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


func _sample_trail_at_arc_dist(target_arc_m: float) -> Dictionary:
	if _breadcrumbs.is_empty():
		var p := player_body.global_position if player_body != null else Vector3.ZERO
		return {"pos": p, "tangent": Vector3(0.0, 0.0, -1.0)}
	var accum := 0.0
	for i in range(_breadcrumbs.size() - 1):
		var a := _breadcrumbs[i]
		var b := _breadcrumbs[i + 1]
		var seg := b - a
		var slen := seg.length()
		if slen < 0.0001:
			continue
		if accum + slen >= target_arc_m:
			var t := clampf((target_arc_m - accum) / slen, 0.0, 1.0)
			var pos := a.lerp(b, t)
			var tang := a - b
			tang.y = 0.0
			tang = tang.normalized() if tang.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)
			return {"pos": pos, "tangent": tang}
		accum += slen
	var last_p := _breadcrumbs[_breadcrumbs.size() - 1]
	var prev_p := _breadcrumbs[maxi(0, _breadcrumbs.size() - 2)]
	var t_end := prev_p - last_p
	t_end.y = 0.0
	t_end = t_end.normalized() if t_end.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)
	return {"pos": last_p, "tangent": t_end}


func _step_companions(dt: float) -> void:
	## Octopath Arc-Length Trail Queue Follower (100% camera-independent, hard-latched settled).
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

		# Hard safety recovery ONLY if genuinely stranded across floors or very far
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
			var max_spd := (SPRINT_SPEED * 1.12) if (dist > 3.2 or on_stairs) else (SPRINT_SPEED * 1.02)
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
			_q_cam_sphere.radius = 0.22
			_q_cam_shape.shape = _q_cam_sphere
			_q_cam_shape.transform = Transform3D(Basis.IDENTITY, target_pt)
			_q_cam_shape.motion = back_dir * _cam_dist
			_q_cam_shape.collision_mask = LAYER_CAMERA_WALL
			_q_cam_shape.collide_with_areas = false
			_q_cam_shape.collide_with_bodies = true
			var excl: Array[RID] = [player_body.get_rid()]
			for er in _camera_exclude_rids:
				excl.append(er)
			_q_cam_shape.exclude = excl
			var m_res := world.direct_space_state.cast_motion(_q_cam_shape)
			if m_res.size() >= 2 and float(m_res[0]) < 0.999 and float(m_res[0]) > 0.12:
				var hit_d := float(m_res[0]) * _cam_dist
				desired = clampf(hit_d - 0.28, 2.2, _cam_dist)
	_cam_target_dist = desired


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

	# Gate G2 strict compliance: use interpolated player transform in _process()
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
	_effective_fov = lerpf(EXTERIOR_DEFAULT_FOV, _interior_rec_fov, _interior_blend)

	var yaw_r := deg_to_rad(_cam_yaw_deg)
	var pitch_r := deg_to_rad(_effective_pitch)
	var back_dir := Vector3(sin(yaw_r) * cos(pitch_r), -sin(pitch_r), cos(yaw_r) * cos(pitch_r)).normalized()
	var cam_pos := target_pt + back_dir * _effective_dist

	player_cam.fov = _effective_fov
	player_cam.global_position = cam_pos
	player_cam.look_at(target_pt, Vector3.UP)

	if _lighting_rig != null:
		if _lighting_rig.has_method("sync_sky_camera_dir"):
			_lighting_rig.call("sync_sky_camera_dir", cam_pos, target_pt)
		if _lighting_rig.has_method("set_indoor_blend"):
			_lighting_rig.call("set_indoor_blend", _interior_blend)


func _compute_ideal_cam_pos(anchor_pos: Vector3, dist_m: float) -> Vector3:
	var yaw_r := deg_to_rad(_cam_yaw_deg)
	var pitch_r := deg_to_rad(_cam_pitch_deg)
	var back_dir := Vector3(sin(yaw_r) * cos(pitch_r), -sin(pitch_r), cos(yaw_r) * cos(pitch_r)).normalized()
	return anchor_pos + Vector3(0.0, EXTERIOR_PIVOT_Y, 0.0) + back_dir * dist_m


func _eval_cam_corridor(
	pt_xz: Vector2,
	cam_xz: Vector2,
	_player_xz: Vector2,
	view_dir: Vector2,
	cam_right: Vector2,
	seg_len: float
) -> Dictionary:
	var rel := pt_xz - cam_xz
	var t := rel.dot(view_dir) / maxf(0.1, seg_len)
	var perp_dist := absf(rel.dot(cam_right))
	var dist_to_cam := pt_xz.distance_to(cam_xz)
	return {
		"blocking": (perp_dist < 1.20 and t >= -0.10 and t <= 0.94) or (dist_to_cam < 1.85),
		"true_blocking": (perp_dist < 0.72 and t >= 0.05 and t <= 0.88) or (dist_to_cam < 1.50),
	}


func _move_body_with_step_up(body: CharacterBody3D, dt: float) -> void:
	var hvel := Vector3(body.velocity.x, 0.0, body.velocity.z)
	if not body.is_on_floor() or hvel.length_squared() < 0.01:
		body.move_and_slide()
		return
	var orig_tf := body.global_transform
	var orig_vel := body.velocity
	_q_motion0.from = orig_tf
	_q_motion0.motion = hvel * dt
	_q_motion0.margin = body.safe_margin
	if not PhysicsServer3D.body_test_motion(body.get_rid(), _q_motion0, _r_motion0):
		body.move_and_slide()
		return
	var n0 := _r_motion0.get_collision_normal(0)
	if n0.y >= 0.72:
		body.move_and_slide()
		return

	if _try_safe_step_up(body, orig_tf, hvel.normalized(), hvel.length() * dt, _r_motion0.get_travel()):
		body.velocity = Vector3(orig_vel.x, 0.0, orig_vel.z)
		body.move_and_slide()
		return

	body.global_transform = orig_tf
	body.velocity = orig_vel
	body.move_and_slide()


func _try_safe_step_up(
	body: CharacterBody3D,
	orig_tf: Transform3D,
	cand_dir: Vector3,
	horiz_dist: float,
	base_travel: Vector3
) -> bool:
	_q_motion_up.from = orig_tf
	_q_motion_up.motion = Vector3(0.0, 0.30, 0.0)
	_q_motion_up.margin = body.safe_margin
	var hit_up := PhysicsServer3D.body_test_motion(body.get_rid(), _q_motion_up, _r_motion_up)
	var up_avail := _r_motion_up.get_travel().y if hit_up else 0.30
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
		if _r_motion_fwd.get_collision_normal(0).y < 0.60 and fwd_moved <= base_travel.dot(cand_dir) + 0.03:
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
	if _r_motion_down.get_collision_normal(0).y < 0.72:
		return false
	var col_down := _r_motion_down.get_collider(0)
	if not (col_down is CollisionObject3D) or (((col_down as CollisionObject3D).collision_layer) & LAYER_WALKABLE) == 0:
		return false
	var landing_y := top_tf.origin.y + _r_motion_down.get_travel().y
	var dy := landing_y - orig_tf.origin.y
	if dy <= 0.015 or dy > 0.28:
		return false
	body.global_position.y = landing_y + 0.004
	return true


func _probe_ground(wx: float, wz: float, ref_y: float) -> Dictionary:
	if player_body == null or not player_body.is_inside_tree():
		return {"hit": false, "y": ref_y}
	var world := player_body.get_world_3d()
	if world == null or world.direct_space_state == null:
		return {"hit": false, "y": ref_y}
	_q_ray.from = Vector3(wx, ref_y + 1.2, wz)
	_q_ray.to = Vector3(wx, ref_y - 2.6, wz)
	_q_ray.collision_mask = LAYER_WALKABLE | LAYER_SOLID
	_q_ray.collide_with_areas = false
	_q_ray.collide_with_bodies = true
	_q_ray.hit_from_inside = false
	_q_ray.exclude = []
	var hit := world.direct_space_state.intersect_ray(_q_ray)
	if hit.is_empty():
		return {"hit": false, "y": ref_y}
	return {"hit": true, "y": (hit["position"] as Vector3).y}


func _is_capsule_clear(body: CharacterBody3D, foot_pos: Vector3) -> bool:
	var world := body.get_world_3d()
	if world == null or world.direct_space_state == null:
		return true
	_q_cap.radius = 0.26
	_q_cap.height = CHAR_HEIGHT_M - 0.06
	_q_shape.shape = _q_cap
	_q_shape.transform = Transform3D(Basis.IDENTITY, foot_pos + Vector3(0.0, CHAR_HEIGHT_M * 0.5 + 0.02, 0.0))
	_q_shape.collision_mask = LAYER_SOLID | LAYER_GUARDRAIL
	_q_shape.exclude = [body.get_rid()]
	return world.direct_space_state.intersect_shape(_q_shape, 1).is_empty()


func _recheck_formation_after_physics_sync() -> void:
	if player_body == null or not player_body.is_inside_tree():
		return
	var ppos := player_body.global_position
	for c in companions:
		var cb := c["body"] as CharacterBody3D
		var g := _probe_ground(cb.global_position.x, cb.global_position.z, ppos.y)
		if bool(g["hit"]) and absf(float(g["y"]) - ppos.y) < 1.2:
			cb.global_position.y = float(g["y"])
			cb.reset_physics_interpolation()


static func _lerp_angle_deg(from_deg: float, to_deg: float, weight: float) -> float:
	return rad_to_deg(lerp_angle(deg_to_rad(from_deg), deg_to_rad(to_deg), clampf(weight, 0.0, 1.0)))
