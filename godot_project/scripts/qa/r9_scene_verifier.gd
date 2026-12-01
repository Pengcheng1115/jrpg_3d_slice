extends Node
class_name R9SceneVerifier

const RAW_CAPTURES_DIR := "res://../deliverables/round9_3d_prologue/raw_captures"
const REPORT_PATH := "res://../docs/verify_3d_scenes_report.json"

var _running: bool = false
var _errors: Array[String] = []

var _sampling_mode: String = ""
var _sampled_town: FF9PlazaController = null
var _sampled_mill: D1OldMillController = null
var _prev_cam_pos: Vector3 = Vector3.ZERO
var _prev_cam_fwd: Vector3 = Vector3.FORWARD
var _cam_sample_init: bool = false

var _town_frames: int = 0
var _town_cam_hard_cuts: int = 0
var _town_max_pos_delta: float = 0.0
var _town_max_ang_delta: float = 0.0
var _town_latch_snaps: int = 0

var _d1_frames: int = 0
var _d1_cam_hard_cuts: int = 0
var _d1_max_pos_delta: float = 0.0
var _d1_max_ang_delta: float = 0.0
var _d1_z3_frames: int = 0
var _d1_z3_cam_hard_cuts: int = 0
var _d1_z3_max_pos_delta: float = 0.0
var _d1_z3_max_ang_delta: float = 0.0
var _d1_companion_clips: int = 0
var _d1_companion_clip_details: Array = []


func run_capture_lookdev() -> void:
	if _running:
		return
	_running = true
	_co_run_capture_lookdev.call_deferred()


func run_verify_3d_scenes() -> void:
	if _running:
		return
	_running = true
	_co_run_verify_3d_scenes.call_deferred()


func _process(_delta: float) -> void:
	if _sampling_mode == "town":
		_sample_town_frame()
	elif _sampling_mode == "d1_mill":
		_sample_d1_frame(false)
	elif _sampling_mode == "d1_mill_z3":
		_sample_d1_frame(true)


func _sample_town_frame() -> void:
	if _sampled_town == null or not is_instance_valid(_sampled_town):
		return
	var cam := _get_scene_camera(_sampled_town)
	if cam != null:
		var pos := cam.global_position
		var fwd := (-cam.global_basis.z).normalized()
		if _cam_sample_init:
			var dp := _prev_cam_pos.distance_to(pos)
			var da := rad_to_deg(_prev_cam_fwd.angle_to(fwd))
			_town_max_pos_delta = maxf(_town_max_pos_delta, dp)
			_town_max_ang_delta = maxf(_town_max_ang_delta, da)
			if dp > 0.45:
				_town_cam_hard_cuts += 1
		_prev_cam_pos = pos
		_prev_cam_fwd = fwd
		_cam_sample_init = true

	var p_node: TownPlayer = _sampled_town.player
	if p_node != null and bool(p_node.get("_latch_active")):
		_town_latch_snaps += 1
	_town_frames += 1


func _sample_d1_frame(is_z3_pass: bool = false) -> void:
	if _sampled_mill == null or not is_instance_valid(_sampled_mill):
		return
	var cam := _get_scene_camera(_sampled_mill)
	var p_node: TownPlayer = _sampled_mill.player

	if cam != null:
		var pos := cam.global_position
		var fwd := (-cam.global_basis.z).normalized()
		if _cam_sample_init:
			var dp := _prev_cam_pos.distance_to(pos)
			var da := rad_to_deg(_prev_cam_fwd.angle_to(fwd))
			if is_z3_pass:
				_d1_z3_max_pos_delta = maxf(_d1_z3_max_pos_delta, dp)
				_d1_z3_max_ang_delta = maxf(_d1_z3_max_ang_delta, da)
				if dp > 0.45:
					_d1_z3_cam_hard_cuts += 1
			else:
				_d1_max_pos_delta = maxf(_d1_max_pos_delta, dp)
				_d1_max_ang_delta = maxf(_d1_max_ang_delta, da)
				if dp > 0.45:
					_d1_cam_hard_cuts += 1
		_prev_cam_pos = pos
		_prev_cam_fwd = fwd
		_cam_sample_init = true

	var actors := _resolve_d1_actors(_sampled_mill)
	var world3d := (_sampled_mill as Node3D).get_world_3d()
	var space := world3d.direct_space_state if world3d != null else null
	var exclude_rids: Array[RID] = []
	if p_node != null:
		exclude_rids.append(p_node.get_rid())
	var floor_body := _sampled_mill.find_child("FloorCollider", true, false) as StaticBody3D
	if floor_body != null:
		exclude_rids.append(floor_body.get_rid())

	for actor in actors:
		if actor == null or not is_instance_valid(actor) or actor == p_node or not actor.visible:
			continue
		var ap := actor.global_position
		var clipped := false
		var reason := ""
		if absf(ap.x) > 1.95 and (absf(ap.z - 4.0) < 0.65 or absf(ap.z + 12.0) < 0.65):
			clipped = true
			reason = "divider_wall_band"
		if not clipped and space != null:
			var sq := PhysicsShapeQueryParameters3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = 0.20
			cyl.height = 1.10
			sq.shape = cyl
			sq.transform = Transform3D(Basis.IDENTITY, ap + Vector3(0.0, 0.85, 0.0))
			sq.exclude = exclude_rids
			sq.collide_with_bodies = true
			sq.collide_with_areas = false
			var hits := space.intersect_shape(sq, 4)
			for h in hits:
				var col_obj: Variant = h.get("collider")
				if col_obj is StaticBody3D:
					var col_name := (col_obj as Node).name
					if "Floor" in col_name:
						continue
					clipped = true
					reason = "collider_overlap:" + col_name
					break
		if clipped:
			_d1_companion_clips += 1
			if _d1_companion_clip_details.size() < 20:
				_d1_companion_clip_details.append({
					"frame": _d1_z3_frames if is_z3_pass else _d1_frames,
					"actor": actor.name,
					"pos": [snappedf(ap.x, 0.001), snappedf(ap.y, 0.001), snappedf(ap.z, 0.001)],
					"reason": reason,
				})
	if is_z3_pass:
		_d1_z3_frames += 1
	else:
		_d1_frames += 1


# ---------------------------------------------------------------------------
# Mode 1: Deterministic Round 9 Look-Dev & Scene Overview Captures
# ---------------------------------------------------------------------------
func _co_run_capture_lookdev() -> void:
	_ensure_1080p_window()
	var out_dir := ProjectSettings.globalize_path(RAW_CAPTURES_DIR)
	DirAccess.make_dir_recursive_absolute(out_dir)
	print("[R9-LOOKDEV] Starting Round 9 3D capture suite -> ", out_dir)

	# 1. Town Look-Dev Captures (1A Sunlit Cel & 1B Tilt-Shift Diorama + North Gate Party)
	var town := await _wait_for_town_scene()
	if town == null:
		push_error("[R9-LOOKDEV] Timed out waiting for FF9PlazaController")
		get_tree().quit(1)
		return

	_dismiss_town_title_and_hud(town, true)
	if town.player != null:
		town.player.input_locked = true
		town.player.demo_move_dir = Vector2.ZERO
		town.player.demo_sprint = false
	await _wait_seconds(0.55)

	var spots := [
		{
			"name": "plaza_main",
			"pos": Vector3(1.2, 0.0, 3.0),
			"face": Vector3(2.4, 0.0, 1.4),
			"file_1a": "r9_town_1a_plaza.png",
			"file_1b": "r9_town_1b_plaza.png",
		},
		{
			"name": "bakery_east",
			"pos": Vector3(6.4, 0.0, 4.9),
			"face": Vector3(7.8, 0.0, 5.6),
			"file_1a": "r9_town_1a_bakery.png",
			"file_1b": "r9_town_1b_bakery.png",
		},
		{
			"name": "windmill_terrace",
			"pos": Vector3(9.0, 0.60, -10.8),
			"face": Vector3(14.2, 0.60, -12.8),
			"file_1a": "r9_town_1a_windmill.png",
			"file_1b": "r9_town_1b_windmill.png",
		},
	]

	for spot in spots:
		await _place_town_player_and_settle(town, spot["pos"], spot["face"])
		await _set_town_lookdev_and_settle(town, "1a_sunlit_cel")
		_hide_town_hud_strict(town)
		await _snap_png(out_dir.path_join(str(spot["file_1a"])))

		await _set_town_lookdev_and_settle(town, "1b_tiltshift_diorama")
		_hide_town_hud_strict(town)
		await _snap_png(out_dir.path_join(str(spot["file_1b"])))

	# North Gate & Party shot in 1A
	if town.has_method("_ensure_north_gate_companions_spawned"):
		town.call("_ensure_north_gate_companions_spawned")
	await _place_town_player_and_settle(town, Vector3(0.0, 0.60, -9.8), Vector3(0.0, 0.60, -13.0))
	await _set_town_lookdev_and_settle(town, "1a_sunlit_cel")
	_hide_town_hud_strict(town)
	await _snap_png(out_dir.path_join("r9_town_1a_north_gate.png"))

	# 2. Grassland 3D Battle (p0_s03_grassland)
	GameState.story_mode = true
	GameState.active_encounter_id = "p0_s03_grassland"
	await GameState.transition_to_scene(GameState.BATTLE_SCENE_PATH, 0.08)
	var battle_grass := await _wait_for_battle_scene()
	if battle_grass == null:
		push_error("[R9-LOOKDEV] Timed out waiting for Grassland BattleController")
		get_tree().quit(1)
		return
	await _prepare_clean_battle_shot(battle_grass)
	await _snap_png(out_dir.path_join("r9_battle_grassland_3d.png"))

	# 3. D1 Old Mill (Zones 1, 2, 3)
	GameState.story_mode = true
	GameState.prologue_stage = "p0_s04_mill_hall"
	GameState.story_flags = {}
	await GameState.transition_to_scene(GameState.D1_OLD_MILL_SCENE_PATH, 0.08)
	var mill := await _wait_for_d1_mill_scene()
	if mill == null:
		push_error("[R9-LOOKDEV] Timed out waiting for D1OldMillController")
		get_tree().quit(1)
		return

	await _wait_seconds(0.45)
	GameState.set_story_flag("p0_s06_done", false)
	_silence_d1_mill_for_lookdev(mill, false)
	await _place_d1_party_and_settle(mill, Vector3(0.0, 0.0, 10.5), Vector3(0.0, 0.0, 4.7), false)
	await _snap_png(out_dir.path_join("r9_d1_mill_z1.png"))

	await _place_d1_party_and_settle(mill, Vector3(0.0, 0.0, -5.0), Vector3(0.0, 0.0, -9.2), false)
	await _snap_png(out_dir.path_join("r9_d1_mill_z2_boss.png"))

	if mill.has_method("_open_zone2_gate"):
		mill.call("_open_zone2_gate", true)
	mill.set("_zone2_gate_open", false)
	await _place_d1_party_and_settle(mill, Vector3(0.0, 0.0, -18.0), Vector3(0.0, 1.78, -23.4), true)
	await _snap_png(out_dir.path_join("r9_d1_mill_z3_kai.png"))

	# 4. Boss Battle (p0_s05_ranger_captain)
	GameState.story_mode = true
	GameState.active_encounter_id = "p0_s05_ranger_captain"
	await GameState.transition_to_scene(GameState.BATTLE_SCENE_PATH, 0.08)
	var battle_boss := await _wait_for_battle_scene()
	if battle_boss == null:
		push_error("[R9-LOOKDEV] Timed out waiting for Boss BattleController")
		get_tree().quit(1)
		return
	await _prepare_clean_battle_shot(battle_boss)
	await _snap_png(out_dir.path_join("r9_battle_boss_mill_3d.png"))

	print("[R9-LOOKDEV] All 12 Round 9 captures completed cleanly!")
	get_tree().quit(0)


# ---------------------------------------------------------------------------
# Mode 2: Comprehensive 3D Scenes Physics, Camera, Latch & Companion Audit
# ---------------------------------------------------------------------------
func _co_run_verify_3d_scenes() -> void:
	var t0_ms := Time.get_ticks_msec()
	_ensure_1080p_window()
	if not DisplayServer.get_name().to_lower().contains("headless"):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_errors.clear()

	# -----------------------------------------------------------------------
	# Part 1: Morningwind Town 3D (FF9PlazaController)
	# -----------------------------------------------------------------------
	var town := await _wait_for_town_scene()
	if town == null:
		_errors.append("Timed out waiting for FF9PlazaController")
		_write_report_and_quit({}, {}, t0_ms)
		return

	_dismiss_town_title_and_hud(town, false)
	await _wait_seconds(0.50)

	var town_collider_audit := _audit_town_colliders_and_props(town)
	if int(town_collider_audit.get("uncollided_solid_props", 0)) > 0:
		_errors.append("Town uncollided_solid_props=%d" % int(town_collider_audit.get("uncollided_solid_props", 0)))
	if int(town_collider_audit.get("floating_props", 0)) > 0:
		_errors.append("Town floating_props=%d" % int(town_collider_audit.get("floating_props", 0)))

	# Place Aren at South Ave (0, 0, 13.0) and snap camera before starting per-frame walk sampling
	if town.player != null:
		town.player.input_locked = false
		town.player.demo_move_dir = Vector2.ZERO
		town.player.demo_sprint = false
		town.player.global_position = Vector3(0.0, 0.0, 13.0)
		town.player.set_facing_yaw(0.0)
	if town.has_method("set_lookdev_preset"):
		town.call("set_lookdev_preset", "1a_sunlit_cel", false)
	await _wait_physics_frames(4)
	await _wait_frames(4)

	_reset_town_sampling(town)
	_sampling_mode = "town"

	var waypoints_total := 0
	var waypoints_reached := 0

	# South Ave -> Plaza -> Morris
	for wp in [
		{"pos": Vector3(0.0, 0.0, 5.8), "sprint": true, "tol": 0.55, "max_s": 3.5},
		{"pos": Vector3(1.8, 0.0, 4.4), "sprint": false, "tol": 0.45, "max_s": 2.5},
		{"pos": Vector3(1.85, 0.0, 2.05), "sprint": false, "tol": 0.25, "max_s": 3.0},
	]:
		waypoints_total += 1
		if await _drive_player_to(town.player, wp["pos"], bool(wp["sprint"]), float(wp["tol"]), float(wp["max_s"])):
			waypoints_reached += 1

	# Test Morris interaction & step-back >= 1.20m
	var morris_pos := Vector3(2.4, 0.0, 1.4)
	var morris_before := _dist_xz(town.player.global_position, morris_pos)
	town.player.face_toward_point(morris_pos)
	await _wait_frames(3)
	town.trigger_interact()
	var morris_ready := await _wait_town_dialogue_ready(town, 1.6)
	await _wait_frames(4)
	var morris_after := _dist_xz(town.player.global_position, morris_pos)
	if town.is_dialogue_active():
		town.close_dialogue()
	if town.player != null:
		town.player.input_locked = false
	await _wait_frames(4)
	var morris_ok := morris_ready and morris_after >= 1.20
	if not morris_ok:
		_errors.append("Morris interaction/step-back failed: ready=%s before=%.3fm after=%.3fm" % [str(morris_ready), morris_before, morris_after])

	# Weave 3x diagonally across old 4-cam junction (x=3.5..6.0, z=-5.5..-3.5) -> Mia
	var junction_and_mia_wps := [
		{"pos": Vector3(3.5, 0.0, 1.0), "sprint": true, "tol": 0.55, "max_s": 2.5},
		{"pos": Vector3(3.5, 0.0, -3.5), "sprint": true, "tol": 0.50, "max_s": 2.8},
		{"pos": Vector3(6.0, 0.0, -5.5), "sprint": true, "tol": 0.50, "max_s": 2.6},
		{"pos": Vector3(3.5, 0.0, -5.5), "sprint": true, "tol": 0.50, "max_s": 2.4},
		{"pos": Vector3(6.0, 0.0, -3.5), "sprint": true, "tol": 0.50, "max_s": 2.6},
		{"pos": Vector3(3.5, 0.0, -3.5), "sprint": true, "tol": 0.50, "max_s": 2.4},
		{"pos": Vector3(6.0, 0.0, -5.5), "sprint": true, "tol": 0.50, "max_s": 2.6},
		{"pos": Vector3(6.0, 0.0, -3.5), "sprint": true, "tol": 0.50, "max_s": 2.2},
		{"pos": Vector3(6.0, 0.0, 1.5), "sprint": true, "tol": 0.55, "max_s": 2.6},
		{"pos": Vector3(6.65, 0.0, 4.75), "sprint": false, "tol": 0.28, "max_s": 2.8},
	]
	for wp in junction_and_mia_wps:
		waypoints_total += 1
		if await _drive_player_to(town.player, wp["pos"], bool(wp["sprint"]), float(wp["tol"]), float(wp["max_s"])):
			waypoints_reached += 1

	# Test Mia interaction
	var mia_pos := Vector3(7.8, 0.0, 5.6)
	var mia_before := _dist_xz(town.player.global_position, mia_pos)
	town.player.face_toward_point(mia_pos)
	await _wait_frames(3)
	town.trigger_interact()
	var mia_ready := await _wait_town_dialogue_ready(town, 1.6)
	await _wait_frames(4)
	var mia_after := _dist_xz(town.player.global_position, mia_pos)
	if town.is_dialogue_active():
		town.close_dialogue()
	if town.player != null:
		town.player.input_locked = false
	await _wait_frames(4)
	var mia_ok := mia_ready and mia_after >= 1.20
	if not mia_ok:
		_errors.append("Mia interaction failed: ready=%s before=%.3fm after=%.3fm" % [str(mia_ready), mia_before, mia_after])

	# East Stairs -> NE Terrace -> North Terrace Center -> West Stairs -> SW Courtyard -> Central Stairs -> North Gate
	var remaining_town_wps := [
		{"pos": Vector3(7.2, 0.0, 1.6), "sprint": true, "tol": 0.60, "max_s": 2.4},
		{"pos": Vector3(8.8, 0.0, -2.8), "sprint": true, "tol": 0.60, "max_s": 2.8},
		{"pos": Vector3(14.2, 0.0, -4.6), "sprint": true, "tol": 0.55, "max_s": 2.8},
		{"pos": Vector3(16.1, 0.0, -5.5), "sprint": true, "tol": 0.50, "max_s": 2.4},
		{"pos": Vector3(16.1, 0.6, -10.0), "sprint": false, "tol": 0.48, "max_s": 3.0},
		{"pos": Vector3(10.0, 0.6, -10.0), "sprint": true, "tol": 0.55, "max_s": 3.0},
		{"pos": Vector3(0.0, 0.6, -10.0), "sprint": true, "tol": 0.55, "max_s": 3.2},
		{"pos": Vector3(-9.7, 0.6, -10.0), "sprint": true, "tol": 0.50, "max_s": 3.2},
		{"pos": Vector3(-9.7, 0.0, -5.5), "sprint": false, "tol": 0.50, "max_s": 3.0},
		{"pos": Vector3(-7.0, 0.0, -2.0), "sprint": true, "tol": 0.60, "max_s": 2.6},
		{"pos": Vector3(-6.8, 0.0, 3.0), "sprint": true, "tol": 0.60, "max_s": 2.6},
		{"pos": Vector3(-8.5, 0.0, 6.5), "sprint": false, "tol": 0.55, "max_s": 2.8},
		{"pos": Vector3(-4.5, 0.0, 4.5), "sprint": true, "tol": 0.60, "max_s": 2.6},
		{"pos": Vector3(-2.5, 0.0, -2.0), "sprint": true, "tol": 0.60, "max_s": 3.0},
		{"pos": Vector3(0.0, 0.0, -5.5), "sprint": true, "tol": 0.50, "max_s": 2.6},
		{"pos": Vector3(0.0, 0.6, -9.5), "sprint": false, "tol": 0.48, "max_s": 2.8},
		{"pos": Vector3(0.0, 0.6, -13.0), "sprint": false, "tol": 0.45, "max_s": 2.6},
	]
	for wp in remaining_town_wps:
		waypoints_total += 1
		if await _drive_player_to(town.player, wp["pos"], bool(wp["sprint"]), float(wp["tol"]), float(wp["max_s"])):
			waypoints_reached += 1

	_sampling_mode = ""
	if town.player != null:
		town.player.demo_move_dir = Vector2.ZERO
		town.player.demo_sprint = false

	var north_gate_y := town.player.global_position.y if town.player != null else 0.0
	if north_gate_y < 0.42:
		_errors.append("Town player did not climb to North Gate terrace height (y=%.3f)" % north_gate_y)
	if waypoints_reached < waypoints_total:
		_errors.append("Town route reached %d/%d waypoints" % [waypoints_reached, waypoints_total])
	if _town_cam_hard_cuts > 0:
		_errors.append("Town camera_hard_cuts=%d (max_pos_delta=%.3fm)" % [_town_cam_hard_cuts, _town_max_pos_delta])
	if _town_latch_snaps > 0:
		_errors.append("Town direction_latch_snaps=%d" % _town_latch_snaps)

	# Test Look-Dev Preset toggling via [V] hotkey (1a -> 1b -> 1a)
	var toggle_audit := await _test_town_lookdev_toggle(town)
	if not bool(toggle_audit.get("passed", false)):
		_errors.append("Town Look-Dev [V] toggle failed: %s" % JSON.stringify(toggle_audit))

	var town_report := {
		"uncollided_solid_props": int(town_collider_audit.get("uncollided_solid_props", 0)),
		"uncollided_details": town_collider_audit.get("uncollided_details", []),
		"obstacle_colliders_audited": int(town_collider_audit.get("obstacle_colliders_audited", 0)),
		"solid_mesh_units_audited": int(town_collider_audit.get("solid_mesh_units_audited", 0)),
		"floating_props": int(town_collider_audit.get("floating_props", 0)),
		"floating_details": town_collider_audit.get("floating_details", []),
		"ground_units_audited": int(town_collider_audit.get("ground_units_audited", 0)),
		"waypoints_reached": waypoints_reached,
		"waypoints_total": waypoints_total,
		"morris_stepback": {
			"before_dist_m": snappedf(morris_before, 0.001),
			"after_dist_m": snappedf(morris_after, 0.001),
			"dialogue_ready": morris_ready,
			"passed": morris_ok,
		},
		"mia_interaction": {
			"before_dist_m": snappedf(mia_before, 0.001),
			"after_dist_m": snappedf(mia_after, 0.001),
			"dialogue_ready": mia_ready,
			"passed": mia_ok,
		},
		"north_gate_final_y": snappedf(north_gate_y, 0.001),
		"camera_hard_cuts": _town_cam_hard_cuts,
		"max_frame_pos_delta_m": snappedf(_town_max_pos_delta, 0.001),
		"max_frame_ang_delta_deg": snappedf(_town_max_ang_delta, 0.001),
		"direction_latch_snaps": _town_latch_snaps,
		"lookdev_toggle": toggle_audit,
		"frames_sampled": _town_frames,
	}

	# -----------------------------------------------------------------------
	# Part 2: D1 Old Mill (D1OldMillController)
	# -----------------------------------------------------------------------
	GameState.story_mode = true
	GameState.prologue_stage = "p0_s04_mill_hall"
	GameState.story_flags = {}
	await GameState.transition_to_scene(GameState.D1_OLD_MILL_SCENE_PATH, 0.08)
	var mill := await _wait_for_d1_mill_scene()
	if mill == null:
		_errors.append("Timed out waiting for D1OldMillController")
		_write_report_and_quit(town_report, {}, t0_ms)
		return

	await _wait_seconds(0.45)
	_prepare_d1_for_walk_audit(mill)
	await _wait_physics_frames(4)
	await _wait_frames(4)

	var d1_prop_audit := _audit_d1_floor_props(mill)
	if int(d1_prop_audit.get("uncollided_solid_props", 0)) > 0:
		_errors.append("D1 Old Mill uncollided_solid_props=%d" % int(d1_prop_audit.get("uncollided_solid_props", 0)))

	# Reset camera baseline on D1 Mill before starting walk sampling
	_reset_d1_sampling(mill)
	_sampling_mode = "d1_mill"

	var d1_wps := [
		{"pos": Vector3(0.0, 0.0, 10.5), "sprint": true, "tol": 0.45, "max_s": 2.6},
		{"pos": Vector3(1.6, 0.0, 5.2), "sprint": true, "tol": 0.45, "max_s": 3.0},
		{"pos": Vector3(0.0, 0.0, 2.0), "sprint": true, "tol": 0.45, "max_s": 2.6},
		{"pos": Vector3(-2.0, 0.0, -4.0), "sprint": true, "tol": 0.50, "max_s": 3.0},
		{"pos": Vector3(-1.6, 0.0, -10.2), "sprint": true, "tol": 0.45, "max_s": 3.0},
		{"pos": Vector3(0.0, 0.0, -13.5), "sprint": true, "tol": 0.45, "max_s": 2.6},
		{"pos": Vector3(0.0, 0.0, -20.5), "sprint": false, "tol": 0.40, "max_s": 3.6},
	]
	var d1_wp_total := d1_wps.size()
	var d1_wp_reached := 0
	for wp in d1_wps:
		if await _drive_player_to(mill.player, wp["pos"], bool(wp["sprint"]), float(wp["tol"]), float(wp["max_s"])):
			d1_wp_reached += 1

	# Let Baron & Lina finish catching up through Divider 2
	await _wait_seconds(0.85)
	_sampling_mode = ""
	if mill.player != null:
		mill.player.demo_move_dir = Vector2.ZERO
		mill.player.demo_sprint = false

	# Pass 2: Zone 3 camera smoothstep blend test (-12.0 -> -17.5 with p0_s06_done = false)
	GameState.set_story_flag("p0_s06_done", false)
	mill.set("_zone3_kai_started", false)
	mill.set("_zone2_gate_open", false)
	if mill.player != null:
		mill.player.input_locked = false
		mill.player.demo_move_dir = Vector2.ZERO
		mill.player.demo_sprint = false
		mill.player.velocity = Vector3.ZERO
		mill.player.global_position = Vector3(0.0, 0.0, -12.0)
		mill.player.set_facing_yaw(0.0)
	var baron_z3 := mill.get("_baron_actor") as Node3D
	if baron_z3 != null:
		baron_z3.position = Vector3(-1.25, 0.0, -10.65)
	var lina_z3 := mill.get("_lina_actor") as Node3D
	if lina_z3 != null:
		lina_z3.position = Vector3(1.25, 0.0, -10.65)
	await _wait_physics_frames(4)
	if mill.has_method("_update_camera_transform"):
		mill.call("_update_camera_transform", 1.0)
	await _wait_frames(3)
	_reset_d1_z3_sampling(mill)
	_sampling_mode = "d1_mill_z3"

	var z3_walk_ok := await _drive_player_to(mill.player, Vector3(0.0, 0.0, -17.5), false, 0.35, 4.5)
	await _wait_seconds(0.65)
	_sampling_mode = ""
	if mill.player != null:
		mill.player.demo_move_dir = Vector2.ZERO
		mill.player.demo_sprint = false

	if d1_wp_reached < d1_wp_total:
		_errors.append("D1 Old Mill route reached %d/%d waypoints" % [d1_wp_reached, d1_wp_total])
	if not z3_walk_ok:
		_errors.append("D1 Zone 3 transition walk (-12.0 -> -17.5) did not reach target")
	if _d1_max_pos_delta <= 0.001:
		_errors.append("D1 Old Mill camera remained static during Z1->Z3 walk (max_frame_pos_delta_m=%.4f)" % _d1_max_pos_delta)
	if _d1_companion_clips > 0:
		_errors.append("D1 Old Mill companion_wall_clips=%d" % _d1_companion_clips)
	if _d1_z3_cam_hard_cuts > 0 or _d1_cam_hard_cuts > 0:
		_errors.append("D1 Old Mill camera_hard_cuts=%d (z3=%d)" % [_d1_cam_hard_cuts, _d1_z3_cam_hard_cuts])
	if _d1_z3_frames <= 0 or _d1_z3_max_pos_delta <= 0.001 or _d1_z3_max_ang_delta <= 0.001:
		_errors.append("D1 Zone 3 camera transition produced insufficient samples (frames=%d pos=%.4f ang=%.4f)" % [_d1_z3_frames, _d1_z3_max_pos_delta, _d1_z3_max_ang_delta])
	if _d1_z3_max_ang_delta >= 1.2:
		_errors.append("D1 Zone 3 camera max_frame_ang_delta_deg=%.3f >= 1.2" % _d1_z3_max_ang_delta)

	var d1_report := {
		"uncollided_solid_props": int(d1_prop_audit.get("uncollided_solid_props", 0)),
		"uncollided_details": d1_prop_audit.get("uncollided_details", []),
		"floor_props_audited": int(d1_prop_audit.get("floor_props_audited", 0)),
		"waypoints_reached": d1_wp_reached,
		"waypoints_total": d1_wp_total,
		"zone3_walk_reached": z3_walk_ok,
		"used_get_verifier_actors": mill.has_method("get_verifier_actors"),
		"companion_wall_clips": _d1_companion_clips,
		"companion_clip_details": _d1_companion_clip_details,
		"camera_hard_cuts": _d1_cam_hard_cuts,
		"max_frame_pos_delta_m": snappedf(_d1_max_pos_delta, 0.001),
		"max_frame_ang_delta_deg": snappedf(_d1_max_ang_delta, 0.001),
		"zone3_frames": _d1_z3_frames,
		"zone3_camera_hard_cuts": _d1_z3_cam_hard_cuts,
		"zone3_max_frame_pos_delta_m": snappedf(_d1_z3_max_pos_delta, 0.001),
		"zone3_max_frame_ang_delta_deg": snappedf(_d1_z3_max_ang_delta, 0.001),
		"frames_sampled": _d1_frames,
	}

	_write_report_and_quit(town_report, d1_report, t0_ms)


func _write_report_and_quit(town_report: Dictionary, d1_report: Dictionary, t0_ms: int) -> void:
	var wall_s := float(Time.get_ticks_msec() - t0_ms) / 1000.0
	var status := "PASS" if _errors.is_empty() else "FAIL"
	var report := {
		"overall_status": status,
		"wall_time_s": snappedf(wall_s, 0.01),
		"town": town_report,
		"d1_old_mill": d1_report,
		"errors": _errors,
	}
	var abs_path := ProjectSettings.globalize_path(REPORT_PATH)
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	var fa := FileAccess.open(abs_path, FileAccess.WRITE)
	if fa != null:
		fa.store_string(JSON.stringify(report, "  "))
		fa.close()
	print("[VERIFY-3D-SCENES] %s in %.2fs | errors=%d | report=%s" % [status, wall_s, _errors.size(), abs_path])
	if not _errors.is_empty():
		for err in _errors:
			push_error("[VERIFY-3D-SCENES-ERR] " + err)
	get_tree().quit(0 if _errors.is_empty() else 1)


# ---------------------------------------------------------------------------
# Town Audit Helpers
# ---------------------------------------------------------------------------
func _audit_town_colliders_and_props(town: FF9PlazaController) -> Dictionary:
	var wb := town.whitebox
	var world3d := (town as Node3D).get_world_3d()
	var space := world3d.direct_space_state if world3d != null else null
	var player_rid: RID = town.player.get_rid() if town.player != null else RID()

	var uncollided_details: Array = []
	var obstacle_colliders_audited := 0

	# 1. Verify every registered non-boundary obstacle collider exists in physics space
	if wb != null and wb.get("registered_obstacles") is Array:
		var obs_arr: Array = wb.get("registered_obstacles")
		for obs in obs_arr:
			if not (obs is Dictionary):
				continue
			if bool(obs.get("is_boundary", false)):
				continue
			obstacle_colliders_audited += 1
			var sb := obs.get("node") as StaticBody3D
			if sb == null or not is_instance_valid(sb) or not sb.is_inside_tree():
				uncollided_details.append({"kind": "registered_obstacle", "semantic": str(obs.get("semantic_id", "")), "reason": "missing_or_detached_body"})
				continue
			var col_shape := _find_enabled_collision_shape(sb)
			if col_shape == null or col_shape.shape == null:
				uncollided_details.append({"kind": "registered_obstacle", "name": sb.name, "reason": "missing_enabled_shape"})
				continue
			if space != null:
				var sq := PhysicsShapeQueryParameters3D.new()
				var probe := SphereShape3D.new()
				probe.radius = 0.08
				sq.shape = probe
				sq.transform = Transform3D(Basis.IDENTITY, col_shape.global_position)
				if player_rid.is_valid():
					sq.exclude = [player_rid]
				sq.collide_with_bodies = true
				sq.collide_with_areas = false
				var hits := space.intersect_shape(sq, 16)
				var matched := false
				for h in hits:
					if h.get("collider") == sb:
						matched = true
						break
				if not matched:
					uncollided_details.append({
						"kind": "registered_obstacle",
						"name": sb.name,
						"pos": _vec3_arr(col_shape.global_position),
						"reason": "no_physics_hit_at_center",
					})

	# 2. Scan visual props/buildings under BuildingsRoot / PropsRoot / whitebox
	var units := _collect_town_visual_units(town)
	var floating_details: Array = []
	var solid_mesh_units_audited := 0
	var ground_units_audited := 0

	for u in units:
		var root_node: Node3D = u["node"]
		var aabb: AABB = u["aabb"]
		var unit_name := str(u["name"])
		var lname := unit_name.to_lower()
		var center := aabb.get_center()

		# Skip elevated attachments (chimneys, signs, lamps mounted high, blades, clotheslines, architectural lintels/roofs)
		var is_attached_high := _name_has_any(lname, [
			"blade", "clothesline", "rope", "torch", "banner", "sign", "chimney", "smoke",
			"mug", "teapot", "lantern_head", "bell", "roof", "gable", "lintel", "beam",
			"awning", "canopy", "spire", "finial", "baluster", "rail", "window", "shutter", "crossbar",
		])
		if not is_attached_high and aabb.position.y < 2.2:
			ground_units_audited += 1
			var support_y := _expected_town_support_y(town, space, root_node, aabb, player_rid)
			var hover_gap := aabb.position.y - support_y
			if hover_gap > 0.22:
				floating_details.append({
					"name": unit_name,
					"pos": _vec3_arr(center),
					"min_y": snappedf(aabb.position.y, 0.001),
					"support_y": snappedf(support_y, 0.001),
					"hover_gap_m": snappedf(hover_gap, 0.001),
				})

		# Check solid prop collider coverage inside playable town envelope
		var in_playable := (center.x >= -16.5 and center.x <= 18.2 and center.z >= -15.2 and center.z <= 18.0)
		var is_solid_candidate := (
			in_playable
			and not is_attached_high
			and aabb.position.y < 1.8
			and aabb.size.y >= 0.45
			and maxf(aabb.size.x, aabb.size.z) >= 0.35
			and not _name_has_any(lname, ["flower", "grass", "bush", "shrub", "hedge_trim", "step", "stair", "floor", "deck", "curb", "cobble", "plaza", "water", "fountainwater", "arch_top", "pergola_beam"])
		)
		if is_solid_candidate and space != null:
			solid_mesh_units_audited += 1
			var probe_centers: Array[Vector3] = []
			var probe_y := maxf(aabb.position.y + 0.45, center.y)
			if "archway" in lname:
				probe_centers.append(Vector3(center.x - 1.9, probe_y, center.z))
				probe_centers.append(Vector3(center.x + 1.9, probe_y, center.z))
			else:
				probe_centers.append(Vector3(center.x, probe_y, center.z))
			var has_solid_col := false
			for pc in probe_centers:
				var sq_prop := PhysicsShapeQueryParameters3D.new()
				var box := BoxShape3D.new()
				box.size = Vector3(
					clampf(aabb.size.x * (0.28 if "archway" in lname else 0.65), 0.25, 4.5),
					clampf(aabb.size.y * 0.65, 0.40, 3.0),
					clampf(aabb.size.z * 0.65, 0.25, 4.5)
				)
				sq_prop.shape = box
				sq_prop.transform = Transform3D(Basis.IDENTITY, pc)
				if player_rid.is_valid():
					sq_prop.exclude = [player_rid]
				sq_prop.collide_with_bodies = true
				sq_prop.collide_with_areas = false
				var p_hits := space.intersect_shape(sq_prop, 8)
				for h in p_hits:
					var col_obj: Variant = h.get("collider")
					if col_obj is StaticBody3D:
						var cn := (col_obj as Node).name.to_lower()
						if "floor" in cn or "deck" in cn or "terrain" in cn or "ramp" in cn:
							continue
						has_solid_col = true
						break
				if has_solid_col:
					break
			if not has_solid_col:
				uncollided_details.append({
					"kind": "visual_solid_prop",
					"name": unit_name,
					"pos": _vec3_arr(center),
					"aabb_size": _vec3_arr(aabb.size),
				})

	return {
		"obstacle_colliders_audited": obstacle_colliders_audited,
		"solid_mesh_units_audited": solid_mesh_units_audited,
		"uncollided_solid_props": uncollided_details.size(),
		"uncollided_details": uncollided_details,
		"ground_units_audited": ground_units_audited,
		"floating_props": floating_details.size(),
		"floating_details": floating_details,
	}


func _collect_town_visual_units(town: FF9PlazaController) -> Array[Dictionary]:
	var roots_to_scan: Array[Node] = []
	for cname in ["BuildingsRoot", "PropsRoot"]:
		var n := town.get_node_or_null(cname)
		if n != null:
			roots_to_scan.append(n)
	if town.whitebox != null:
		roots_to_scan.append(town.whitebox)

	var seen_ids: Dictionary = {}
	var units: Array[Dictionary] = []
	for root in roots_to_scan:
		_collect_units_recursive(root, seen_ids, units)
	return units


func _collect_units_recursive(node: Node, seen_ids: Dictionary, out_units: Array[Dictionary]) -> void:
	if node == null or not is_instance_valid(node):
		return
	var iid := node.get_instance_id()
	if seen_ids.has(iid):
		return
	var lname := node.name.to_lower()
	if lname in ["player", "npcsroot", "localbganims", "terrain3dworld", "towngrasssea", "groundandterrace", "outercountryside", "prerenderedskybackdrop"]:
		return
	if _name_has_any(lname, ["terrain3d", "grasssea", "distant", "contactshadow", "fountainwater"]):
		return
	if node is MultiMeshInstance3D or node is Camera3D or node is Light3D or node is Area3D or node is CollisionShape3D:
		return

	# Check if this node is an instantiated GLB scene or a named building/prop assembly
	var is_glb_root := (node is Node3D) and not node.scene_file_path.is_empty() and node.scene_file_path.to_lower().ends_with(".glb")
	var is_unit_group := (node is Node3D) and (
		lname.begins_with("building_")
		or lname.begins_with("prop_")
		or lname.begins_with("centralfountain")
		or lname.begins_with("northgate")
		or lname.begins_with("pergola")
		or lname.begins_with("stall")
		or lname.begins_with("planter")
		or lname.begins_with("forge")
		or lname.begins_with("hearth")
		or lname.begins_with("trough")
		or _name_has_any(lname, ["clothesline", "outdoorstoneforge", "watertrough", "flowerbed", "overlookbalustrade", "terracebalustrade"])
	)
	if is_glb_root or is_unit_group:
		seen_ids[iid] = true
		var aabb := _compute_world_mesh_aabb(node as Node3D)
		if aabb.size.length_squared() > 0.001:
			out_units.append({"node": node, "name": node.name, "aabb": aabb})
		return

	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.visible and mi.mesh != null and not _name_has_any(lname, ["floor", "ground", "terrace", "step", "stair", "hill", "meadow", "road", "path", "cobble", "ring"]):
			seen_ids[iid] = true
			var maabb := _compute_world_mesh_aabb(mi)
			if maabb.size.length_squared() > 0.001:
				out_units.append({"node": mi, "name": mi.name, "aabb": maabb})
		return

	for ch in node.get_children():
		_collect_units_recursive(ch, seen_ids, out_units)


func _expected_town_support_y(town: FF9PlazaController, space: PhysicsDirectSpaceState3D, unit_node: Node3D, aabb: AABB, player_rid: RID) -> float:
	var c := aabb.get_center()
	var floor_y := 0.0
	if c.x >= -17.0 and c.x <= 19.0 and c.z <= -8.5 and c.z >= -15.5:
		floor_y = 0.60
	elif c.x >= -17.0 and c.x <= 19.0 and c.z > -8.5 and c.z < -6.3:
		floor_y = clampf((-6.3 - c.z) / 2.2 * 0.60, 0.0, 0.60)
	elif c.x >= -16.6 and c.x <= 18.6 and c.z >= -15.2 and c.z <= 17.8:
		floor_y = 0.0
	elif town.has_method("get_terrain_height"):
		floor_y = float(town.call("get_terrain_height", c.x, c.z))
	elif town.whitebox != null and town.whitebox.has_method("get_terrain_height"):
		floor_y = float(town.whitebox.call("get_terrain_height", c.x, c.z))
	else:
		floor_y = TerrainBuilder.get_height_at(c.x, c.z, 0, [])

	if space != null:
		var excl: Array[RID] = []
		if player_rid.is_valid():
			excl.append(player_rid)
		_gather_static_body_rids(unit_node, excl)
		var ray_from := Vector3(c.x, aabb.position.y + 0.35, c.z)
		var ray_to := Vector3(c.x, aabb.position.y - 1.25, c.z)
		var rq := PhysicsRayQueryParameters3D.create(ray_from, ray_to)
		rq.exclude = excl
		rq.collide_with_bodies = true
		rq.collide_with_areas = false
		var hit := space.intersect_ray(rq)
		if not hit.is_empty():
			var hit_y: float = (hit["position"] as Vector3).y
			if hit_y <= aabb.position.y + 0.28:
				floor_y = maxf(floor_y, hit_y)
	return floor_y


func _test_town_lookdev_toggle(town: FF9PlazaController) -> Dictionary:
	if not town.has_method("get_lookdev_preset") or not town.has_method("toggle_lookdev_preset"):
		return {"passed": false, "reason": "missing_lookdev_methods"}

	var init_preset := str(town.call("get_lookdev_preset"))
	_send_key_tap(KEY_V, 118)
	await _wait_frames(4)
	var after_v1 := str(town.call("get_lookdev_preset"))
	await _wait_seconds(0.35)

	_send_key_tap(KEY_V, 118)
	await _wait_frames(4)
	var after_v2 := str(town.call("get_lookdev_preset"))
	await _wait_seconds(0.35)

	var passed := (init_preset == "1a_sunlit_cel" and after_v1 == "1b_tiltshift_diorama" and after_v2 == "1a_sunlit_cel")
	return {
		"initial": init_preset,
		"after_v1": after_v1,
		"after_v2": after_v2,
		"passed": passed,
	}


# ---------------------------------------------------------------------------
# D1 Old Mill Audit Helpers
# ---------------------------------------------------------------------------
func _audit_d1_floor_props(mill: D1OldMillController) -> Dictionary:
	var world3d := (mill as Node3D).get_world_3d()
	var space := world3d.direct_space_state if world3d != null else null
	var exclude_rids: Array[RID] = []
	if mill.player != null:
		exclude_rids.append(mill.player.get_rid())
	var floor_body := mill.find_child("FloorCollider", true, false) as StaticBody3D
	if floor_body != null:
		exclude_rids.append(floor_body.get_rid())

	var props_to_check: Array[Node3D] = []
	var stack: Array[Node] = [mill]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Node3D:
			var spath := cur.scene_file_path.to_lower()
			var cname := cur.name.to_lower()
			var is_target := false
			if cname == "orpheusmuralwall":
				is_target = true
			elif spath.ends_with(".glb"):
				if _name_has_any(spath, ["crate", "barrel", "box_", "barrier", "pillar", "scaffold_stairs"]):
					is_target = true
			if is_target:
				props_to_check.append(cur as Node3D)
				continue
		for ch in cur.get_children():
			stack.append(ch)

	var uncollided_details: Array = []
	var audited := 0
	for pnode in props_to_check:
		var aabb := _compute_world_mesh_aabb(pnode)
		if aabb.size.length_squared() < 0.001 or aabb.position.y > 1.6:
			continue
		audited += 1
		if space == null:
			continue
		var sq := PhysicsShapeQueryParameters3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(
			clampf(aabb.size.x * 0.55, 0.25, 3.0),
			clampf(aabb.size.y * 0.55, 0.35, 2.5),
			clampf(aabb.size.z * 0.55, 0.25, 3.0)
		)
		sq.shape = box
		var c := aabb.get_center()
		sq.transform = Transform3D(Basis.IDENTITY, Vector3(c.x, maxf(aabb.position.y + 0.40, c.y), c.z))
		sq.exclude = exclude_rids
		sq.collide_with_bodies = true
		sq.collide_with_areas = false
		var hits := space.intersect_shape(sq, 6)
		var has_col := false
		for h in hits:
			var col_obj: Variant = h.get("collider")
			if col_obj is StaticBody3D:
				var cn := (col_obj as Node).name.to_lower()
				if "floor" in cn:
					continue
				has_col = true
				break
		if not has_col:
			uncollided_details.append({
				"name": pnode.name,
				"scene": pnode.scene_file_path,
				"pos": _vec3_arr(c),
				"aabb_size": _vec3_arr(aabb.size),
			})

	return {
		"floor_props_audited": audited,
		"uncollided_solid_props": uncollided_details.size(),
		"uncollided_details": uncollided_details,
	}


func _prepare_d1_for_walk_audit(mill: D1OldMillController) -> void:
	var dr: Variant = mill.get("_dialogue_runner")
	if dr != null and is_instance_valid(dr) and dr.has_method("stop_dialogue"):
		dr.call("stop_dialogue", true)
	GameState.set_story_flag("p0_s04_slime_done", true)
	GameState.set_story_flag("p0_s04_mural_done", true)
	GameState.set_story_flag("p0_s05_boss_defeated", true)
	GameState.set_story_flag("p0_s05_gauge_done", true)
	GameState.set_story_flag("p0_s06_done", true)
	mill.set("_slime_intro_started", true)
	mill.set("_mural_dialogue_started", true)
	mill.set("_zone2_boss_intro_started", true)
	mill.set("_zone3_kai_started", false)
	if mill.has_method("_open_zone1_gate"):
		mill.call("_open_zone1_gate", true)
	if mill.has_method("_open_zone2_gate"):
		mill.call("_open_zone2_gate", true)
	var boss_n := mill.get("_boss_guard_node") as Node3D
	if boss_n != null:
		boss_n.visible = false
		_disable_colliders_recursive(boss_n)
	if mill.player != null:
		mill.player.input_locked = false
		mill.player.demo_move_dir = Vector2.ZERO
		mill.player.demo_sprint = false
		mill.player.velocity = Vector3.ZERO
		mill.player.global_position = Vector3(0.0, 0.0, 15.2)
		mill.player.set_facing_yaw(0.0)
	var baron := mill.get("_baron_actor") as Node3D
	if baron != null:
		baron.position = Vector3(-1.25, 0.0, 16.55)
	var lina := mill.get("_lina_actor") as Node3D
	if lina != null:
		lina.position = Vector3(1.25, 0.0, 16.55)
	if mill.has_method("_update_camera_transform"):
		mill.call("_update_camera_transform", 1.0)


func _resolve_d1_actors(mill: D1OldMillController) -> Array[Node3D]:
	var out: Array[Node3D] = []
	if mill.has_method("get_verifier_actors"):
		var raw: Variant = mill.call("get_verifier_actors")
		if raw is Array:
			for item in (raw as Array):
				if item is Node3D and is_instance_valid(item):
					out.append(item as Node3D)
	if out.is_empty():
		for prop in ["player", "_baron_actor", "_lina_actor"]:
			var v: Variant = mill.get(prop)
			if v is Node3D and is_instance_valid(v):
				out.append(v as Node3D)
	return out


func _reset_town_sampling(town: FF9PlazaController) -> void:
	_town_frames = 0
	_town_cam_hard_cuts = 0
	_town_max_pos_delta = 0.0
	_town_max_ang_delta = 0.0
	_town_latch_snaps = 0
	_sampled_town = town
	_sampled_mill = null
	_cam_sample_init = false
	var cam := _get_scene_camera(town)
	if cam != null:
		_prev_cam_pos = cam.global_position
		_prev_cam_fwd = (-cam.global_basis.z).normalized()
		_cam_sample_init = true


func _reset_d1_sampling(mill: D1OldMillController) -> void:
	if mill.has_method("_update_camera_transform"):
		mill.call("_update_camera_transform", 1.0)
	_d1_frames = 0
	_d1_cam_hard_cuts = 0
	_d1_max_pos_delta = 0.0
	_d1_max_ang_delta = 0.0
	_d1_z3_frames = 0
	_d1_z3_cam_hard_cuts = 0
	_d1_z3_max_pos_delta = 0.0
	_d1_z3_max_ang_delta = 0.0
	_d1_companion_clips = 0
	_d1_companion_clip_details.clear()
	_sampled_mill = mill
	_sampled_town = null
	_cam_sample_init = false
	var cam := _get_scene_camera(mill)
	if cam != null:
		_prev_cam_pos = cam.global_position
		_prev_cam_fwd = (-cam.global_basis.z).normalized()
		_cam_sample_init = true


func _reset_d1_z3_sampling(mill: D1OldMillController) -> void:
	_d1_z3_frames = 0
	_d1_z3_cam_hard_cuts = 0
	_d1_z3_max_pos_delta = 0.0
	_d1_z3_max_ang_delta = 0.0
	_sampled_mill = mill
	_sampled_town = null
	_cam_sample_init = false
	var cam := _get_scene_camera(mill)
	if cam != null:
		_prev_cam_pos = cam.global_position
		_prev_cam_fwd = (-cam.global_basis.z).normalized()
		_cam_sample_init = true


# ---------------------------------------------------------------------------
# Shared Look-Dev Capture & Navigation Helpers
# ---------------------------------------------------------------------------
func _dismiss_town_title_and_hud(town: FF9PlazaController, hide_all_hud: bool) -> void:
	var title_ov := town.get("_title_overlay") as Node
	if title_ov != null:
		if title_ov.has_method("close_title_immediate"):
			title_ov.call("close_title_immediate")
		title_ov.set("visible", false)
	town.set("_title_active", false)
	if hide_all_hud:
		_hide_town_hud_strict(town)
	else:
		var top_p := town.get("_top_panel") as Control
		if top_p != null:
			top_p.visible = true
		if town.player != null:
			town.player.input_locked = false


func _hide_audio_toast() -> void:
	var am := get_node_or_null("/root/AudioManager")
	if am == null:
		return
	var tl: Variant = am.get("_toast_layer")
	if tl is CanvasLayer and is_instance_valid(tl):
		(tl as CanvasLayer).visible = false
	var tp: Variant = am.get("_toast_panel")
	if tp is CanvasItem and is_instance_valid(tp):
		(tp as CanvasItem).visible = false


func _hide_town_hud_strict(town: FF9PlazaController) -> void:
	_hide_audio_toast()
	var hud := town.get("_hud_layer") as CanvasLayer
	if hud != null:
		hud.visible = false
	for p_name in ["_top_panel", "_prompt_panel", "_speech_bubble", "_title_overlay"]:
		var ctrl := town.get(p_name) as CanvasItem
		if ctrl != null:
			ctrl.visible = false


func _place_town_player_and_settle(town: FF9PlazaController, pos: Vector3, face_pt: Vector3) -> void:
	if town.player != null:
		town.player.input_locked = true
		town.player.demo_move_dir = Vector2.ZERO
		town.player.demo_sprint = false
		town.player.velocity = Vector3.ZERO
		town.player.global_position = pos
		town.player.face_toward_point(face_pt)
	await _wait_physics_frames(3)
	await _wait_seconds(0.85)


func _set_town_lookdev_and_settle(town: FF9PlazaController, preset_id: String) -> void:
	if town.has_method("set_lookdev_preset"):
		town.call("set_lookdev_preset", preset_id, false)
	await _wait_frames(8)
	await _wait_seconds(0.25)


func _prepare_clean_battle_shot(battle: BattleController) -> void:
	_hide_audio_toast()
	if battle.is_opening_playing():
		battle.skip_opening_sweep()
	await _wait_frames(4)
	var dr: Variant = battle.get("_story_dialogue_runner")
	if dr != null and is_instance_valid(dr) and dr.has_method("stop_dialogue"):
		dr.call("stop_dialogue", true)
	var cg_ov: Variant = battle.get("_story_cg_overlay")
	if cg_ov != null and is_instance_valid(cg_ov) and cg_ov.has_method("hide_cg"):
		cg_ov.call("hide_cg")
	var sb := battle.get("_story_speech_bubble") as CanvasItem
	if sb != null:
		sb.visible = false
	if battle.has_method("_set_combat_hud_panels_visible"):
		battle.call("_set_combat_hud_panels_visible", false)
	var hud := battle.get("_hud_layer") as CanvasLayer
	if hud != null:
		hud.visible = false
	var cd: Variant = battle.get("_cam_director")
	if cd != null and is_instance_valid(cd) and cd.has_method("return_home"):
		cd.call("return_home", 0.0)
	await _wait_seconds(0.75)
	if dr != null and is_instance_valid(dr) and dr.has_method("stop_dialogue"):
		dr.call("stop_dialogue", true)
	if hud != null:
		hud.visible = false
	_hide_audio_toast()
	await _wait_frames(6)


func _silence_d1_mill_for_lookdev(mill: D1OldMillController, zone3_kai_cam: bool = false) -> void:
	_hide_audio_toast()
	var dr: Variant = mill.get("_dialogue_runner")
	if dr != null and is_instance_valid(dr) and dr.has_method("stop_dialogue"):
		dr.call("stop_dialogue", true)
	var cg_ov: Variant = mill.get("_event_cg_overlay")
	if cg_ov != null and is_instance_valid(cg_ov) and cg_ov.has_method("hide_cg"):
		cg_ov.call("hide_cg")
	var hud := mill.get("_hud_layer") as CanvasLayer
	if hud != null:
		hud.visible = false
	var mill_hud := mill.find_child("MillHudLayer", true, false) as CanvasLayer
	if mill_hud != null:
		mill_hud.visible = false
	mill.set("_slime_intro_started", true)
	mill.set("_mural_dialogue_started", true)
	mill.set("_zone2_boss_intro_started", true)
	mill.set("_zone3_kai_started", zone3_kai_cam)
	mill.set("_zone2_gate_open", false)
	if mill.player != null:
		mill.player.input_locked = true
		mill.player.demo_move_dir = Vector2.ZERO
		mill.player.demo_sprint = false


func _place_d1_party_and_settle(mill: D1OldMillController, pos: Vector3, face_pt: Vector3, zone3_kai_cam: bool = false) -> void:
	mill.set("_zone3_kai_started", zone3_kai_cam)
	mill.set("_zone2_gate_open", false)
	if mill.player != null:
		mill.player.velocity = Vector3.ZERO
		mill.player.global_position = pos
		mill.player.face_toward_point(face_pt)
	var baron := mill.get("_baron_actor") as Node3D
	if baron != null:
		baron.position = Vector3(clampf(pos.x - 1.25, -4.6, 4.6), 0.0, pos.z + 1.35)
		baron.rotation_degrees.y = 0.0
	var lina := mill.get("_lina_actor") as Node3D
	if lina != null:
		lina.position = Vector3(clampf(pos.x + 1.25, -4.6, 4.6), 0.0, pos.z + 1.35)
		lina.rotation_degrees.y = 0.0
	await _wait_physics_frames(3)
	if mill.has_method("_update_camera_transform"):
		mill.call("_update_camera_transform", 1.0)
	await _wait_seconds(0.90)
	_silence_d1_mill_for_lookdev(mill, zone3_kai_cam)
	await _wait_frames(4)


func _drive_player_to(p_node: TownPlayer, target: Vector3, sprint: bool, tol: float, max_sec: float) -> bool:
	if p_node == null or not is_instance_valid(p_node):
		return false
	var start_ms := Time.get_ticks_msec()
	var deadline_ms := start_ms + int(max_sec * 1000.0)
	var stall_anchor := p_node.global_position
	var stall_anchor_ms := start_ms
	var detour_until_ms := 0
	var detour_sign := 1.0

	while Time.get_ticks_msec() < deadline_ms and is_instance_valid(p_node) and not p_node.input_locked:
		var pos := p_node.global_position
		var diff := Vector2(target.x - pos.x, target.z - pos.z)
		if diff.length() <= tol:
			p_node.demo_move_dir = Vector2.ZERO
			p_node.demo_sprint = false
			return true
		var dir2 := diff.normalized()
		var now_ms := Time.get_ticks_msec()
		if now_ms < detour_until_ms:
			dir2 = dir2.rotated(0.85 * detour_sign)
		elif now_ms - stall_anchor_ms >= 420:
			if Vector2(pos.x - stall_anchor.x, pos.z - stall_anchor.z).length() < 0.14:
				detour_sign = -detour_sign
				detour_until_ms = now_ms + 380
			stall_anchor = pos
			stall_anchor_ms = now_ms
		p_node.demo_move_dir = dir2
		p_node.demo_sprint = sprint
		await get_tree().physics_frame

	if is_instance_valid(p_node):
		p_node.demo_move_dir = Vector2.ZERO
		p_node.demo_sprint = false
		return _dist_xz(p_node.global_position, target) <= tol + 0.15
	return false


func _wait_town_dialogue_ready(town: FF9PlazaController, timeout_s: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(timeout_s * 1000.0)
	while Time.get_ticks_msec() < deadline and is_instance_valid(town):
		if town.is_dialogue_ready():
			return true
		await get_tree().process_frame
	return false


func _wait_for_town_scene(timeout_s: float = 10.0) -> FF9PlazaController:
	var deadline := Time.get_ticks_msec() + int(timeout_s * 1000.0)
	while Time.get_ticks_msec() < deadline:
		var cur := get_tree().current_scene
		if cur is FF9PlazaController:
			return cur as FF9PlazaController
		await get_tree().process_frame
	return null


func _wait_for_battle_scene(timeout_s: float = 12.0) -> BattleController:
	var deadline := Time.get_ticks_msec() + int(timeout_s * 1000.0)
	while Time.get_ticks_msec() < deadline:
		var cur := get_tree().current_scene
		if cur is BattleController:
			return cur as BattleController
		await get_tree().process_frame
	return null


func _wait_for_d1_mill_scene(timeout_s: float = 12.0) -> D1OldMillController:
	var deadline := Time.get_ticks_msec() + int(timeout_s * 1000.0)
	while Time.get_ticks_msec() < deadline:
		var cur := get_tree().current_scene
		if cur is D1OldMillController:
			return cur as D1OldMillController
		await get_tree().process_frame
	return null


func _ensure_1080p_window() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	if DisplayServer.window_get_size() != Vector2i(1920, 1080):
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_position(Vector2i(0, 0))
		DisplayServer.window_set_size(Vector2i(1920, 1080))
	var vp := get_viewport()
	if vp != null:
		vp.size = Vector2i(1920, 1080)


func _snap_png(abs_path: String) -> void:
	_hide_audio_toast()
	await _wait_frames(3)
	_hide_audio_toast()
	await RenderingServer.frame_post_draw
	var vp := get_viewport()
	if vp == null:
		return
	var img := vp.get_texture().get_image()
	if img != null and not img.is_empty():
		var err := img.save_png(abs_path)
		print("[R9-LOOKDEV] Saved %s (%dx%d) err=%d" % [abs_path, img.get_width(), img.get_height(), err])


func _get_scene_camera(scene_node: Node) -> Camera3D:
	if scene_node is FF9PlazaController:
		var p := scene_node as FF9PlazaController
		if p.follow_cam != null:
			return p.follow_cam
		if p.active_cam != null:
			return p.active_cam
	var cam_v: Variant = scene_node.get("_cam")
	if cam_v is Camera3D:
		return cam_v as Camera3D
	var vp := get_viewport()
	return vp.get_camera_3d() if vp != null else null


func _find_enabled_collision_shape(body: StaticBody3D) -> CollisionShape3D:
	for ch in body.get_children():
		if ch is CollisionShape3D:
			var cs := ch as CollisionShape3D
			if not cs.disabled and cs.shape != null:
				return cs
	return null


func _gather_static_body_rids(node: Node, out_rids: Array[RID]) -> void:
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is StaticBody3D:
			var rid := (cur as StaticBody3D).get_rid()
			if rid.is_valid():
				out_rids.append(rid)
		for ch in cur.get_children():
			stack.append(ch)


func _disable_colliders_recursive(node: Node) -> void:
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is CollisionShape3D:
			(cur as CollisionShape3D).set_deferred("disabled", true)
		for ch in cur.get_children():
			stack.append(ch)


func _compute_world_mesh_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var has_any := false
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.visible and mi.mesh != null:
				var la := mi.mesh.get_aabb()
				var xf := mi.global_transform
				for i in range(8):
					var pt := xf * la.get_endpoint(i)
					if not has_any:
						result = AABB(pt, Vector3.ZERO)
						has_any = true
					else:
						result = result.expand(pt)
		for ch in cur.get_children():
			stack.append(ch)
	return result


func _send_key_tap(kc: Key, unicode_val: int) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = kc
		ev.physical_keycode = kc
		ev.unicode = unicode_val if down else 0
		ev.pressed = down
		ev.echo = false
		Input.parse_input_event(ev)


func _dist_xz(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _vec3_arr(v: Vector3) -> Array:
	return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]


func _name_has_any(text: String, tokens: Array) -> bool:
	for tok in tokens:
		if str(tok) in text:
			return true
	return false


func _wait_seconds(sec: float) -> void:
	if sec > 0.0 and is_inside_tree():
		await get_tree().create_timer(sec).timeout


func _wait_frames(n: int) -> void:
	for _i in range(n):
		if is_inside_tree():
			await get_tree().process_frame


func _wait_physics_frames(n: int) -> void:
	for _i in range(n):
		if is_inside_tree():
			await get_tree().physics_frame
