extends R39PlayerController
class_name R40PlayerController

## Round 40 Chapter 1 Extended West World Bounds Player Controller.
## - Expands `_world_min_x = -342.0` so players walk and free-pan seamlessly
##   into the West Old Windmill Clearing (`D1 西境古磨坊风脉遗迹`, `x = -242..-336m`).

const R40_WORLD_MIN_X: float = -342.0
const R40_EXT_RELIEF_DIST_SQ: float = 12.5 * 12.5
const R40_EXT_SYNC_DIST_SQ: float = 55.0 * 55.0
const R40_EXT_NEAR_EVERY_FRAME_SQ: float = 18.0 * 18.0
const R40_EXT_TELEPORT_FLUSH_SQ: float = 25.0

var _r40_ext_lod_tick: int = 0
var _r40_ext_force_sync: bool = true
var _r40_last_ext_sync_pos: Vector3 = Vector3(1e6, 0.0, 1e6)
var _r40_ext_relief_cache: Dictionary = {}


func _init() -> void:
	super._init()
	_world_min_x = minf(_world_min_x, R40_WORLD_MIN_X)


func _parse_contract(contract: Dictionary) -> void:
	super._parse_contract(contract)
	var min_x: float = minf(_world_min_x, R40_WORLD_MIN_X)
	if str(contract.get("schema_version", "")).begins_with("r40"):
		var wb_v: Variant = contract.get("world_bounds", {})
		if wb_v is Dictionary and not (wb_v as Dictionary).is_empty():
			var wb: Dictionary = wb_v as Dictionary
			min_x = minf(min_x, float(wb.get("min_x", R40_WORLD_MIN_X)))
			_world_max_x = maxf(_world_max_x, float(wb.get("max_x", _world_max_x)))
			_world_min_z = minf(_world_min_z, float(wb.get("min_z", _world_min_z)))
			_world_max_z = maxf(_world_max_z, float(wb.get("max_z", _world_max_z)))
	_world_min_x = min_x


func register_external_tilt_actor(actor: Node) -> void:
	_r40_ext_force_sync = true
	super.register_external_tilt_actor(actor)


func snap_player_and_camera(
	world_pos: Vector3,
	player_yaw_deg: float,
	cam_yaw_deg: float,
	cam_pitch_deg: float = NAN,
	cam_dist: float = NAN
) -> void:
	_r40_ext_force_sync = true
	super.snap_player_and_camera(world_pos, player_yaw_deg, cam_yaw_deg, cam_pitch_deg, cam_dist)


func _apply_overhead_sprite_scale(pitch_deg: float, sprite_blend: float) -> void:
	var b: float = clampf(sprite_blend, 0.0, 1.0)
	var base_tilt_rad: float = deg_to_rad(clampf((absf(pitch_deg) - 18.0) * 0.52, 0.0, 22.0)) * (1.0 - b)
	var dist_m: float = _get_r39_effective_cam_dist_m()
	var dist_t: float = clampf(
		(dist_m - R39_TILT_CLOSE_DIST_M) / maxf(0.1, R39_TILT_FAR_DIST_M - R39_TILT_CLOSE_DIST_M),
		0.0,
		1.0
	)
	var smooth_t: float = dist_t * dist_t * (3.0 - 2.0 * dist_t)
	var tilt_atten: float = lerpf(0.12, 1.0, smooth_t)
	var close_cap: float = lerpf(R39_CLOSE_MAX_TILT_RAD, 0.45, smooth_t)
	var tilt_rad: float = minf(base_tilt_rad * tilt_atten, close_cap)
	_cur_sprite_tilt_rad = tilt_rad

	# Party heroes always update every frame with 2.5D relief depth & silhouettes enabled
	if aren_actor != null and is_instance_valid(aren_actor):
		_sync_actor_tilt_and_dist(aren_actor, tilt_rad, dist_m)
		if aren_actor.has_method("set_relief_depth_enabled") and aren_actor.has_method("is_relief_depth_enabled"):
			if not bool(aren_actor.call("is_relief_depth_enabled")):
				aren_actor.call("set_relief_depth_enabled", true)

	for comp: Dictionary in companions:
		var ca: R25HD2DSpriteActor = comp.get("actor", null) as R25HD2DSpriteActor
		if ca != null and is_instance_valid(ca):
			_sync_actor_tilt_and_dist(ca, tilt_rad, dist_m)
			if ca.has_method("set_relief_depth_enabled") and ca.has_method("is_relief_depth_enabled"):
				if not bool(ca.call("is_relief_depth_enabled")):
					ca.call("set_relief_depth_enabled", true)

	if _external_tilt_actors.is_empty():
		return

	var ref_pos: Vector3 = Vector3.ZERO
	if player_body != null and is_instance_valid(player_body) and player_body.is_inside_tree():
		ref_pos = player_body.global_position
	elif player_cam != null and is_instance_valid(player_cam) and player_cam.is_inside_tree():
		ref_pos = player_cam.global_position

	_r40_ext_lod_tick += 1
	var flush_all: bool = _r40_ext_force_sync or (ref_pos.distance_squared_to(_r40_last_ext_sync_pos) >= R40_EXT_TELEPORT_FLUSH_SQ)
	var do_periodic: bool = ((_r40_ext_lod_tick % 6) == 0)
	_r40_ext_force_sync = false
	if flush_all or do_periodic:
		_r40_last_ext_sync_pos = ref_pos

	var pruned: Array[Node] = []
	for ext_n: Node in _external_tilt_actors:
		if ext_n == null or not is_instance_valid(ext_n):
			continue
		pruned.append(ext_n)
		var ext_n3: Node3D = ext_n as Node3D
		var in_tree: bool = ext_n3 != null and ext_n3.is_inside_tree()
		var is_vis: bool = ext_n3.is_visible_in_tree() if in_tree else (ext_n3 != null and ext_n3.visible)
		var d2: float = ref_pos.distance_squared_to(ext_n3.global_position) if in_tree else 0.0

		var want_relief: bool = is_vis and (d2 <= R40_EXT_RELIEF_DIST_SQ)
		var iid: int = ext_n.get_instance_id()
		if not _r40_ext_relief_cache.has(iid) or bool(_r40_ext_relief_cache[iid]) != want_relief:
			_r40_ext_relief_cache[iid] = want_relief
			if ext_n.has_method("set_relief_depth_enabled"):
				ext_n.call("set_relief_depth_enabled", want_relief)

		if not is_vis or d2 > R40_EXT_SYNC_DIST_SQ:
			continue
		if flush_all or do_periodic or d2 <= R40_EXT_NEAR_EVERY_FRAME_SQ:
			_sync_actor_tilt_and_dist(ext_n, tilt_rad, dist_m)

	if pruned.size() != _external_tilt_actors.size():
		_external_tilt_actors = pruned


func get_r40_physics_diagnostics() -> Dictionary:
	var d: Dictionary = get_r39_physics_diagnostics()
	d["r40_world_min_x"] = _world_min_x
	return d
