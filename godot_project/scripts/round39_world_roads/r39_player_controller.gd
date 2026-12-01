extends R38PlayerController
class_name R39PlayerController

## Round 39 2.5D Relief Sprite Tilt, Local Water-Edge Safe Rescue, Stair Companion Snap & World-Road Bounds.
## - Spawns all party heroes as `R39BattleSpriteActor` bound to `r39_hd2d_sprite.gdshader`.
## - Close-up anti-cardboard tilt attenuation: smoothly attenuates `tilt_back_rad` when
##   `_effective_dist < 16.0m` (<= 0.048 rad at `dist <= 9.5m`) and broadcasts
##   `set_camera_distance_m(_effective_dist)` to leader, companions, and external actors.
## - Eliminates center-plaza fall-teleport (`teleport_to_spot("1")`): tracks `_r39_safe_land_history`
##   on valid `LAYER_WALKABLE` ground (`y > -0.25`) and rescues locally to nearest safe shore/land
##   `1.8..3.5m` away whenever `y < -1.15` (preserving camera yaw/pitch/mode + toast).
## - Raycasts companions cleanly onto stone steps (`LAYER_WALKABLE | LAYER_SOLID`), widens
##   same-stair separation to >= 0.92m, and calls `update_ground_shadow_snap(...)` for leader
##   and companions every physics tick.
## - Expands world/pan bounds to `x in [-265, +265]`, `z in [-545, +330]`, adds
##   `teleport_to_named_pos(...)` and `get_r39_physics_diagnostics()`.

signal r39_local_rescue_triggered(from_pos: Vector3, to_pos: Vector3)

const R39_SPRITE_SHADER_PATH: String = "res://shaders/round39_world_roads/r39_hd2d_sprite.gdshader"

const R39_WORLD_MIN_X: float = -265.0
const R39_WORLD_MAX_X: float = 265.0
const R39_WORLD_MIN_Z: float = -545.0
const R39_WORLD_MAX_Z: float = 330.0

const R39_SAFE_LAND_MIN_Y: float = -0.25
const R39_WATER_RESCUE_Y: float = -1.15
const R39_SAFE_HIST_STEP_M: float = 0.55
const R39_SAFE_HIST_MAX: int = 48
const R39_RESCUE_MIN_DIST_M: float = 1.8
const R39_RESCUE_MAX_DIST_M: float = 3.5

const R39_COMP_STAIR_MIN_SEP_M: float = 0.92
const R39_OVERHEAD_EXT_ZOOM_MIN: float = 6.8
const R39_OVERHEAD_INT_ZOOM_MIN: float = 6.5
const R39_TILT_CLOSE_DIST_M: float = 9.5
const R39_TILT_FAR_DIST_M: float = 16.0
const R39_CLOSE_MAX_TILT_RAD: float = 0.048

var _r39_sprite_shader_loaded: bool = false
var _r39_sprite_shader: Shader = null

var _r39_safe_land_history: Array[Vector3] = []
var _r39_last_valid_safe_pos: Vector3 = Vector3(0.0, 18.0, 44.5)
var _r39_in_fall_guarded_step: bool = false
var _r39_rescue_toast_cooldown: float = 0.0

var _r39_local_rescue_count: int = 0
var _r39_center_fall_teleports: int = 0


func _init() -> void:
	super._init()
	_world_min_x = R39_WORLD_MIN_X
	_world_max_x = R39_WORLD_MAX_X
	_world_min_z = R39_WORLD_MIN_Z
	_world_max_z = R39_WORLD_MAX_Z
	_r33_comp_min_sep = maxf(_r33_comp_min_sep, R39_COMP_STAIR_MIN_SEP_M)


func _ensure_r39_sprite_shader() -> Shader:
	if not _r39_sprite_shader_loaded:
		_r39_sprite_shader_loaded = true
		if ResourceLoader.exists(R39_SPRITE_SHADER_PATH):
			_r39_sprite_shader = ResourceLoader.load(R39_SPRITE_SHADER_PATH) as Shader
	return _r39_sprite_shader


func _ensure_default_mode_cfg() -> void:
	super._ensure_default_mode_cfg()
	_apply_r39_overhead_zoom_cfg()


## Lowers overhead close-up zoom bounds to 6.8m (exterior) / 6.5m (interior).
func _apply_r39_overhead_zoom_cfg() -> void:
	var ov_v: Variant = _mode_cfg.get("overhead", null)
	if not (ov_v is Dictionary):
		return
	var ov: Dictionary = ov_v as Dictionary
	for sp_key: String in ["exterior", "interior"]:
		var slot_v: Variant = ov.get(sp_key, null)
		if not (slot_v is Dictionary):
			continue
		var slot: Dictionary = slot_v as Dictionary
		var z_min: float = R39_OVERHEAD_INT_ZOOM_MIN if sp_key == "interior" else R39_OVERHEAD_EXT_ZOOM_MIN
		var z_max: float = maxf(z_min, float(slot.get("zoom_max", 45.0)))
		slot["zoom_min"] = z_min
		slot["zoom_max"] = z_max
		if slot.has("dist"):
			slot["dist"] = clampf(float(slot.get("dist", 24.0)), z_min, z_max)
		var uk: String = "overhead:%s" % sp_key
		var u_v: Variant = _mode_user_state.get(uk, null)
		if u_v is Dictionary:
			var u: Dictionary = u_v as Dictionary
			if u.has("dist"):
				u["dist"] = clampf(float(u.get("dist", slot.get("dist", 24.0))), z_min, z_max)


func _parse_contract(contract: Dictionary) -> void:
	super._parse_contract(contract)
	var min_x: float = R39_WORLD_MIN_X
	var max_x: float = R39_WORLD_MAX_X
	var min_z: float = R39_WORLD_MIN_Z
	var max_z: float = R39_WORLD_MAX_Z
	if str(contract.get("schema_version", "")).begins_with("r39"):
		var wb_v: Variant = contract.get("world_bounds", {})
		if wb_v is Dictionary and not (wb_v as Dictionary).is_empty():
			var wb: Dictionary = wb_v as Dictionary
			min_x = minf(min_x, float(wb.get("min_x", R39_WORLD_MIN_X)))
			max_x = maxf(max_x, float(wb.get("max_x", R39_WORLD_MAX_X)))
			min_z = minf(min_z, float(wb.get("min_z", R39_WORLD_MIN_Z)))
			max_z = maxf(max_z, float(wb.get("max_z", R39_WORLD_MAX_Z)))
	_world_min_x = min_x
	_world_max_x = max_x
	_world_min_z = min_z
	_world_max_z = max_z
	_r33_comp_min_sep = maxf(_r33_comp_min_sep, R39_COMP_STAIR_MIN_SEP_M)
	_apply_r39_overhead_zoom_cfg()


func _spawn_party() -> void:
	super._spawn_party()
	_r33_comp_min_sep = maxf(_r33_comp_min_sep, R39_COMP_STAIR_MIN_SEP_M)
	_record_r39_safe_land_if_valid(true)
	_sync_all_party_ground_shadows()


func _make_sprite_actor(char_key: String, enable_badge: bool) -> R25HD2DSpriteActor:
	var actor: R39BattleSpriteActor = R39BattleSpriteActor.new()
	actor.name = "Actor_%s" % char_key
	_configure_party_sprite_actor(actor, char_key, enable_badge)
	return actor


func _configure_party_sprite_actor(actor: R25HD2DSpriteActor, char_key: String, enable_badge: bool) -> void:
	super._configure_party_sprite_actor(actor, char_key, enable_badge)
	if actor == null or not is_instance_valid(actor):
		return
	var sh_r39: Shader = _ensure_r39_sprite_shader()
	if sh_r39 != null:
		var mat_v: Variant = actor.get("_mat")
		if mat_v is ShaderMaterial:
			var sm: ShaderMaterial = mat_v as ShaderMaterial
			if sm.shader != sh_r39:
				sm.shader = sh_r39
	_sync_actor_tilt_and_dist(actor, _cur_sprite_tilt_rad, _get_r39_effective_cam_dist_m())


func register_external_tilt_actor(actor: Node) -> void:
	super.register_external_tilt_actor(actor)
	if actor != null and is_instance_valid(actor):
		_sync_actor_tilt_and_dist(actor, _cur_sprite_tilt_rad, _get_r39_effective_cam_dist_m())


func _get_r39_effective_cam_dist_m() -> float:
	if _effective_dist > 0.5:
		return clampf(_effective_dist, 1.0, 80.0)
	return clampf(_cam_dist, 1.0, 80.0)


func _sync_actor_tilt_and_dist(actor: Node, tilt_rad: float, dist_m: float) -> void:
	if actor == null or not is_instance_valid(actor):
		return
	if actor is Node3D:
		(actor as Node3D).scale = Vector3.ONE
	if actor.has_method("set_tilt_back_rad"):
		actor.call("set_tilt_back_rad", tilt_rad)
	if actor.has_method("set_camera_distance_m"):
		actor.call("set_camera_distance_m", dist_m)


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

	if aren_actor != null and is_instance_valid(aren_actor):
		_sync_actor_tilt_and_dist(aren_actor, tilt_rad, dist_m)

	for comp: Dictionary in companions:
		var ca: R25HD2DSpriteActor = comp.get("actor", null) as R25HD2DSpriteActor
		if ca != null and is_instance_valid(ca):
			_sync_actor_tilt_and_dist(ca, tilt_rad, dist_m)

	if not _external_tilt_actors.is_empty():
		var pruned: Array[Node] = []
		for ext_n: Node in _external_tilt_actors:
			if ext_n != null and is_instance_valid(ext_n):
				pruned.append(ext_n)
				_sync_actor_tilt_and_dist(ext_n, tilt_rad, dist_m)
		if pruned.size() != _external_tilt_actors.size():
			_external_tilt_actors = pruned


func sync_active_party_visuals(leader_id: String, companion_ids: Array[String]) -> void:
	super.sync_active_party_visuals(leader_id, companion_ids)
	_sync_all_party_ground_shadows()


func snap_player_and_camera(
	world_pos: Vector3,
	player_yaw_deg: float,
	cam_yaw_deg: float,
	cam_pitch_deg: float = NAN,
	cam_dist: float = NAN
) -> void:
	_apply_r39_overhead_zoom_cfg()
	super.snap_player_and_camera(world_pos, player_yaw_deg, cam_yaw_deg, cam_pitch_deg, cam_dist)


## Synchronizes distance/pitch overrides across smoother and visual camera state immediately.
func _enforce_r39_snap_overrides(
	pitch_override: float,
	dist_override: float,
	instant_cam: bool
) -> void:
	_apply_r39_overhead_zoom_cfg()
	var slot: Dictionary = _get_active_cam_slot()
	var z_min: float = float(slot.get("zoom_min", R39_OVERHEAD_EXT_ZOOM_MIN))
	if _camera_mode == "overhead":
		var floor_z_min: float = R39_OVERHEAD_INT_ZOOM_MIN if _in_interior else R39_OVERHEAD_EXT_ZOOM_MIN
		z_min = minf(z_min, floor_z_min)
	var z_max: float = maxf(z_min, float(slot.get("zoom_max", 45.0)))
	var p_min: float = float(slot.get("pitch_min", -56.0))
	var p_max: float = float(slot.get("pitch_max", -10.0))

	var changed: bool = false
	if not is_nan(dist_override):
		var d_clamped: float = clampf(dist_override, z_min, z_max)
		_cam_dist = d_clamped
		_cam_target_dist = d_clamped
		_cam_smooth_dist = d_clamped
		_visual_dist = d_clamped
		_effective_dist = d_clamped
		_mode_blend_active = false
		changed = true

	if not is_nan(pitch_override):
		var p_clamped: float = clampf(pitch_override, p_min, p_max)
		_cam_pitch_deg = p_clamped
		_visual_pitch = p_clamped
		_effective_pitch = p_clamped
		changed = true

	if changed:
		_save_current_slot_user_state()
		if _camera_mode == "overhead" and not _in_isolated_hall and not is_nan(dist_override):
			var ext_k: String = "overhead:exterior"
			var ext_u: Dictionary = _mode_user_state.get(ext_k, {}) as Dictionary
			ext_u["dist"] = _cam_dist
			if not is_nan(pitch_override):
				ext_u["pitch"] = _cam_pitch_deg
			_mode_user_state[ext_k] = ext_u
		if instant_cam and player_body != null and is_instance_valid(player_body) and player_body.is_inside_tree():
			_update_camera_transform(1.0, true)
		_apply_overhead_sprite_scale(_effective_pitch, _sprite_comp_blend)


func _snap_party_and_camera_internal(
	world_pos: Vector3,
	player_yaw_deg: float,
	cam_yaw_deg: float,
	pitch_override: float,
	dist_override: float,
	instant_cam: bool
) -> void:
	_r39_safe_land_history.clear()
	_apply_r39_overhead_zoom_cfg()
	super._snap_party_and_camera_internal(world_pos, player_yaw_deg, cam_yaw_deg, pitch_override, dist_override, instant_cam)
	_enforce_r39_snap_overrides(pitch_override, dist_override, instant_cam)
	if player_body != null and is_instance_valid(player_body):
		var cur_p: Vector3 = _get_n3d_pos(player_body)
		if cur_p.y > R39_SAFE_LAND_MIN_Y:
			_r39_last_valid_safe_pos = cur_p
	_record_r39_safe_land_if_valid(true)
	_sync_all_party_ground_shadows()


func teleport_to_spot(spot_id: String) -> void:
	if _r39_in_fall_guarded_step and spot_id == "1":
		_trigger_r39_local_safe_rescue()
		return
	super.teleport_to_spot(spot_id)


func teleport_to_named_pos(
	pos: Vector3,
	yaw_deg: float = 180.0,
	cam_yaw_deg: float = 0.0
) -> void:
	if _in_interior:
		set_seamless_building_state("", -1, "", false)
	_riding_elevator = false
	teleport_clean_with_party(pos, yaw_deg, cam_yaw_deg, true)


func _step_player_movement(dt: float) -> void:
	if player_body == null:
		return
	if _r39_rescue_toast_cooldown > 0.0:
		_r39_rescue_toast_cooldown = maxf(0.0, _r39_rescue_toast_cooldown - dt)

	if not _in_isolated_hall and player_body.global_position.y < R39_WATER_RESCUE_Y:
		_trigger_r39_local_safe_rescue()
		return

	_r39_in_fall_guarded_step = true
	super._step_player_movement(dt)
	_r39_in_fall_guarded_step = false

	if player_body == null:
		return
	if not _in_isolated_hall and player_body.global_position.y < R39_WATER_RESCUE_Y:
		_trigger_r39_local_safe_rescue()
		return

	_record_r39_safe_land_if_valid(false)
	_update_r39_actor_ground_shadow(player_body, aren_actor)


func _probe_r39_floor_ray(
	wx: float,
	wz: float,
	from_y: float,
	to_y: float,
	mask: int,
	exclude_rids: Array[RID] = []
) -> Dictionary:
	if player_body == null or not player_body.is_inside_tree():
		return {"hit": false, "y": from_y, "normal": Vector3.UP}
	var world: World3D = player_body.get_world_3d()
	if world == null or world.direct_space_state == null:
		return {"hit": false, "y": from_y, "normal": Vector3.UP}
	var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		Vector3(wx, from_y, wz),
		Vector3(wx, to_y, wz),
		mask,
		exclude_rids
	)
	rq.collide_with_areas = false
	rq.collide_with_bodies = true
	rq.hit_from_inside = false
	var hit: Dictionary = world.direct_space_state.intersect_ray(rq)
	if hit.is_empty():
		return {"hit": false, "y": from_y, "normal": Vector3.UP}
	var hp: Vector3 = hit.get("position", Vector3(wx, from_y, wz)) as Vector3
	var hn: Vector3 = hit.get("normal", Vector3.UP) as Vector3
	return {"hit": true, "y": hp.y, "normal": hn}


func _has_r39_walkable_floor_underfoot(foot_pos: Vector3) -> bool:
	if player_body == null:
		return false
	var res: Dictionary = _probe_r39_floor_ray(
		foot_pos.x,
		foot_pos.z,
		foot_pos.y + 0.35,
		foot_pos.y - 0.45,
		LAYER_WALKABLE,
		[player_body.get_rid()]
	)
	if not bool(res.get("hit", false)):
		return false
	var gy: float = float(res["y"])
	var gn: Vector3 = res["normal"] as Vector3
	return gy > R39_SAFE_LAND_MIN_Y and gn.y >= 0.65


func _is_r39_safe_land_spot(cand: Vector3) -> bool:
	if cand.y <= R39_SAFE_LAND_MIN_Y:
		return false
	if not _has_r39_walkable_floor_underfoot(cand):
		return false
	return _is_capsule_clear_solid(player_body, cand)


func _record_r39_safe_land_if_valid(force: bool = false) -> void:
	if player_body == null or not player_body.is_inside_tree() or _in_isolated_hall:
		return
	var ppos: Vector3 = player_body.global_position
	if ppos.y <= R39_SAFE_LAND_MIN_Y:
		return
	if not force:
		if not player_body.is_on_floor():
			return
		if not _r39_safe_land_history.is_empty() and ppos.distance_to(_r39_safe_land_history[0]) < R39_SAFE_HIST_STEP_M:
			return
	if not _is_r39_safe_land_spot(ppos):
		return
	_r39_safe_land_history.push_front(ppos)
	if _r39_safe_land_history.size() > R39_SAFE_HIST_MAX:
		_r39_safe_land_history.pop_back()
	_r39_last_valid_safe_pos = ppos


func _probe_rings_for_safe_shore(
	from_pos: Vector3,
	rings: Array[float],
	scan_top_y: float
) -> Dictionary:
	var best_pt: Vector3 = Vector3.ZERO
	var best_score: float = 1e9
	var found: bool = false
	for r: float in rings:
		for ai: int in range(16):
			var ang: float = float(ai) * (TAU / 16.0)
			var wx: float = from_pos.x + cos(ang) * r
			var wz: float = from_pos.z + sin(ang) * r
			var res: Dictionary = _probe_r39_floor_ray(
				wx,
				wz,
				scan_top_y,
				R39_SAFE_LAND_MIN_Y,
				LAYER_WALKABLE,
				[player_body.get_rid()]
			)
			if not bool(res.get("hit", false)):
				continue
			var gy: float = float(res["y"])
			var gn: Vector3 = res["normal"] as Vector3
			if gy <= R39_SAFE_LAND_MIN_Y or gn.y < 0.65:
				continue
			var cand: Vector3 = Vector3(wx, gy, wz)
			if not _is_capsule_clear_solid(player_body, cand):
				continue
			var score: float = absf(r - 2.4) + absf(gy - maxf(0.0, _r39_last_valid_safe_pos.y)) * 0.15
			if score < best_score:
				best_score = score
				best_pt = cand
				found = true
		if found:
			return {"found": true, "pos": best_pt}
	return {"found": false, "pos": best_pt}


func _find_r39_rescue_shore_pos(from_pos: Vector3) -> Vector3:
	# 1. Most recent verified history spot within 1.8..3.5m (3D first, then XZ for cliff drops)
	for use_xz: bool in [false, true]:
		for cand: Vector3 in _r39_safe_land_history:
			var d: float = Vector2(cand.x - from_pos.x, cand.z - from_pos.z).length() if use_xz else cand.distance_to(from_pos)
			if d < R39_RESCUE_MIN_DIST_M or d > R39_RESCUE_MAX_DIST_M:
				continue
			if _is_r39_safe_land_spot(cand):
				return cand

	# 2. Radial shore probe within 1.8..3.5m near water/ground elevation first
	var near_top_y: float = clampf(maxf(from_pos.y + 3.2, 2.8), 2.5, 14.0)
	var shore_near: Dictionary = _probe_rings_for_safe_shore(from_pos, [1.8, 2.3, 2.9, 3.5], near_top_y)
	if bool(shore_near.get("found", false)):
		return shore_near["pos"] as Vector3

	# 3. Any verified entry in _r39_safe_land_history (e.g. far swim out or high cliff drop)
	for cand2: Vector3 in _r39_safe_land_history:
		if _is_r39_safe_land_spot(cand2):
			return cand2

	# 4. Wider shore/cliff probe (both sea-level and higher bluff heights)
	var wide_rings: Array[float] = [4.2, 5.5, 7.5, 10.0, 14.0]
	var wide_low: Dictionary = _probe_rings_for_safe_shore(from_pos, wide_rings, near_top_y)
	if bool(wide_low.get("found", false)):
		return wide_low["pos"] as Vector3
	var wide_high: Dictionary = _probe_rings_for_safe_shore(
		from_pos,
		[1.8, 2.5, 3.5, 5.5, 8.5, 12.0],
		maxf(_r39_last_valid_safe_pos.y + 4.0, 28.0)
	)
	if bool(wide_high.get("found", false)):
		return wide_high["pos"] as Vector3

	# 5. Final local anchor fallback (NEVER spot "1")
	return _r39_last_valid_safe_pos


func _trigger_r39_local_safe_rescue() -> void:
	if player_body == null or not player_body.is_inside_tree():
		return
	var from_pos: Vector3 = player_body.global_position
	var to_pos: Vector3 = _find_r39_rescue_shore_pos(from_pos)

	player_body.velocity = Vector3.ZERO
	_combat_dodge_vel = Vector3.ZERO
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	_stuck_move_timer = 0.0
	_disp_ring.clear()

	player_body.global_position = to_pos
	player_body.reset_physics_interpolation()
	if aren_actor != null and is_instance_valid(aren_actor):
		aren_actor.set_motion_state("idle", Vector3.ZERO)

	# Keep camera yaw, pitch, distance, and mode unchanged; avoid sudden large vertical catch-up lag.
	var target_pivot_y: float = to_pos.y + _get_active_pivot_y(_cam_pitch_deg)
	if absf(target_pivot_y - _cam_smooth_y) > 4.0:
		_cam_smooth_y = target_pivot_y

	_seed_trail_behind(to_pos, _last_facing_yaw_deg)
	_reposition_companions_clear(to_pos, R39_COMP_STAIR_MIN_SEP_M)
	_sync_all_party_ground_shadows()

	_r39_local_rescue_count += 1
	r39_local_rescue_triggered.emit(from_pos, to_pos)

	if _r39_rescue_toast_cooldown <= 0.0 and _ui_hud != null and is_instance_valid(_ui_hud) and _ui_hud.has_method("show_toast"):
		_ui_hud.call("show_toast", "水深危险，已安全返回附近岸边", 2.6)
		_r39_rescue_toast_cooldown = 1.2


func _collect_party_rids() -> Array[RID]:
	var rids: Array[RID] = []
	if player_body != null and is_instance_valid(player_body):
		rids.append(player_body.get_rid())
	for comp: Dictionary in companions:
		var cb: CharacterBody3D = comp.get("body", null) as CharacterBody3D
		if cb != null and is_instance_valid(cb):
			rids.append(cb.get_rid())
	return rids


func _update_r39_actor_ground_shadow(body: CharacterBody3D, actor: Node) -> void:
	if body == null or not is_instance_valid(body) or actor == null or not is_instance_valid(actor):
		return
	if not actor.has_method("update_ground_shadow_snap"):
		return
	if not body.is_inside_tree():
		actor.call("update_ground_shadow_snap", 0.018, Vector3.UP)
		return
	var bpos: Vector3 = body.global_position
	var res: Dictionary = _probe_r39_floor_ray(
		bpos.x,
		bpos.z,
		bpos.y + 0.48,
		bpos.y - 1.25,
		LAYER_WALKABLE | LAYER_SOLID,
		_collect_party_rids()
	)
	if bool(res.get("hit", false)):
		var floor_y: float = float(res["y"])
		var floor_n: Vector3 = res["normal"] as Vector3
		var y_off: float = clampf((floor_y - bpos.y) + 0.018, -0.32, 0.25)
		actor.call("update_ground_shadow_snap", y_off, floor_n)
	else:
		actor.call("update_ground_shadow_snap", 0.018, Vector3.UP)


func _sync_all_party_ground_shadows() -> void:
	_update_r39_actor_ground_shadow(player_body, aren_actor)
	for comp: Dictionary in companions:
		var cb: CharacterBody3D = comp.get("body", null) as CharacterBody3D
		var ca: R25HD2DSpriteActor = comp.get("actor", null) as R25HD2DSpriteActor
		if cb != null and is_instance_valid(cb) and cb.visible and ca != null:
			_update_r39_actor_ground_shadow(cb, ca)


func _step_companions(dt: float) -> void:
	_update_r39_actor_ground_shadow(player_body, aren_actor)
	if showcase_freeze_companions:
		_sync_all_party_ground_shadows()
		return

	_r33_comp_min_sep = maxf(_r33_comp_min_sep, R39_COMP_STAIR_MIN_SEP_M)
	super._step_companions(dt)

	if not _combat_companion_override:
		_r39_enforce_companion_stair_snap_and_sep(dt)
	_sync_all_party_ground_shadows()


func _r39_enforce_companion_stair_snap_and_sep(dt: float) -> void:
	if player_body == null or not player_body.is_inside_tree():
		return
	var ppos: Vector3 = player_body.global_position
	var party_rids: Array[RID] = _collect_party_rids()
	var p_fwd: Vector3 = Vector3(sin(deg_to_rad(_last_facing_yaw_deg)), 0.0, cos(deg_to_rad(_last_facing_yaw_deg))).normalized()

	var placed_peers: Array[Vector3] = []
	for ci: int in range(companions.size()):
		var comp: Dictionary = companions[ci]
		var cb: CharacterBody3D = comp.get("body", null) as CharacterBody3D
		if cb == null or not is_instance_valid(cb) or not cb.visible:
			continue

		var cpos: Vector3 = cb.global_position
		var push_xz: Vector2 = Vector2.ZERO

		# Enforce >= 0.92m separation from leader & earlier companions on same stair/floor
		if absf(cpos.y - ppos.y) < 1.35:
			var d_p: float = Vector2(cpos.x - ppos.x, cpos.z - ppos.z).length()
			if d_p < R39_COMP_STAIR_MIN_SEP_M:
				var away_p: Vector2 = Vector2(cpos.x - ppos.x, cpos.z - ppos.z)
				if away_p.length_squared() < 0.0009:
					var side_s: float = -1.0 if (ci % 2 == 0) else 1.0
					away_p = Vector2(-p_fwd.x + p_fwd.z * side_s * 0.45, -p_fwd.z - p_fwd.x * side_s * 0.45)
				push_xz += away_p.normalized() * (R39_COMP_STAIR_MIN_SEP_M - d_p + 0.04)

		for opos: Vector3 in placed_peers:
			if absf(cpos.y - opos.y) < 1.35:
				var d_o: float = Vector2(cpos.x - opos.x, cpos.z - opos.z).length()
				if d_o < R39_COMP_STAIR_MIN_SEP_M:
					var away_o: Vector2 = Vector2(cpos.x - opos.x, cpos.z - opos.z)
					if away_o.length_squared() < 0.0009:
						var side_o: float = 1.0 if (ci % 2 == 0) else -1.0
						away_o = Vector2(-p_fwd.z * side_o, p_fwd.x * side_o)
					push_xz += away_o.normalized() * (R39_COMP_STAIR_MIN_SEP_M - d_o + 0.04)

		if push_xz.length_squared() > 0.0001:
			var step_cap: float = minf(push_xz.length(), maxf(0.18, 3.4 * dt))
			var dir_xz: Vector2 = push_xz.normalized()
			var cand_dirs: Array[Vector2] = [
				dir_xz,
				Vector2(-p_fwd.x, -p_fwd.z).normalized(),
				dir_xz.rotated(0.65),
				dir_xz.rotated(-0.65),
			]
			for cdir: Vector2 in cand_dirs:
				var test_xz: Vector3 = Vector3(cpos.x + cdir.x * step_cap, cpos.y, cpos.z + cdir.y * step_cap)
				var f_hit: Dictionary = _probe_r39_floor_ray(
					test_xz.x,
					test_xz.z,
					cpos.y + 0.55,
					cpos.y - 0.65,
					LAYER_WALKABLE | LAYER_SOLID,
					party_rids
				)
				if not bool(f_hit.get("hit", false)):
					continue
				var fy: float = float(f_hit["y"])
				var fn: Vector3 = f_hit["normal"] as Vector3
				if fn.y < 0.55 or absf(fy - cpos.y) > 0.45:
					continue
				var dest: Vector3 = Vector3(test_xz.x, fy, test_xz.z)
				if _is_capsule_clear_solid(cb, dest):
					cb.global_position = dest
					cb.reset_physics_interpolation()
					comp["last_pos"] = dest
					cpos = dest
					break

		# Flush stair-snap raycast so companions never float above or sink into stone steps
		if cb.velocity.y <= 0.35:
			var s_hit: Dictionary = _probe_r39_floor_ray(
				cpos.x,
				cpos.z,
				cpos.y + 0.55,
				cpos.y - 0.75,
				LAYER_WALKABLE | LAYER_SOLID,
				party_rids
			)
			if bool(s_hit.get("hit", false)):
				var step_y: float = float(s_hit["y"])
				var step_n: Vector3 = s_hit["normal"] as Vector3
				var dy: float = step_y - cpos.y
				if step_n.y >= 0.55 and absf(dy) <= 0.42 and absf(dy) > 0.002:
					var snapped_p: Vector3 = Vector3(cpos.x, step_y, cpos.z)
					if dy <= 0.002 or _is_capsule_clear_solid(cb, snapped_p):
						cb.global_position.y = step_y
						cb.velocity.y = 0.0
						cb.reset_physics_interpolation()
						cpos.y = step_y

		placed_peers.append(cpos)


func get_r39_physics_diagnostics() -> Dictionary:
	var relief_cnt: int = 0
	var seen_ids: Dictionary = {}
	var candidates: Array[Node] = []
	if aren_actor != null and is_instance_valid(aren_actor):
		candidates.append(aren_actor)
	for comp: Dictionary in companions:
		var ca: R25HD2DSpriteActor = comp.get("actor", null) as R25HD2DSpriteActor
		if ca != null and is_instance_valid(ca):
			candidates.append(ca)
	for ext_n: Node in _external_tilt_actors:
		if ext_n != null and is_instance_valid(ext_n):
			candidates.append(ext_n)
	for node_a: Node in candidates:
		var iid: int = node_a.get_instance_id()
		if seen_ids.has(iid):
			continue
		seen_ids[iid] = true
		if node_a.has_method("is_relief_depth_enabled") and bool(node_a.call("is_relief_depth_enabled")):
			relief_cnt += 1

	return {
		"local_rescue_count": _r39_local_rescue_count,
		"center_fall_teleports": _r39_center_fall_teleports,
		"relief_actors_count": relief_cnt,
		"cam_dist_m": snappedf(_get_r39_effective_cam_dist_m(), 0.01),
		"cur_tilt_deg": snappedf(rad_to_deg(_cur_sprite_tilt_rad), 0.01),
		"world_bounds": get_world_bounds(),
		"safe_land_history_size": _r39_safe_land_history.size(),
		"companion_min_sep_m": _compute_live_companion_min_sep_m(),
	}
