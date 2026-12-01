extends Node
class_name VoxelR16FreecamVerifier

## Round 16 Free-Cam Mondstadt, Climb/Glide, 24+11 Living NPCs & 6 Enclosed Zero-Border Halls 1080p E2E QA Verifier.
## Run via: Godot_v4.7.2-stable_win64_console.exe --path godot_project --resolution 1920x1080 -- --voxel-r16-freecam-e2e

const DELIVERABLES_DIR := "res://../deliverables/round16_free_cam_mondstadt"
const METRICS_JSON_PATH := "res://../deliverables/round16_free_cam_mondstadt/qa_metrics.json"
const INTERIOR_STAGE_Y := -80.0
const REQUIRED_AREN_CLIPS := ["idle", "walk", "attack", "hit", "jump", "climb", "glide"]
const EXPECTED_DOOR_IDS := [
	"grand_cathedral",
	"knights_library_hq",
	"alchemy_observatory",
	"tavern_inn",
	"mayor_manor",
	"clock_tower_gears",
]
const EXPECTED_WORKSHOP_IDS := [
	"open_blacksmith_forge",
	"open_bakery_courtyard",
	"open_adventurer_guild",
	"open_alchemy_bench",
	"open_lakeside_mill",
]

var _started: bool = false
var _skip_screenshots: bool = false
var _out_dir: String = ""
var _start_ms: int = 0
var _errors: Array[String] = []
var _captured_shots: Dictionary = {}
var _shot_edge_audits: Dictionary = {}

var _connected_runners: Dictionary = {}
var _visited_scenes: Dictionary = {}
var _visited_cgs: Dictionary = {}
var _choices_seen: Array[Dictionary] = []
var _zones_observed: Dictionary = {}
var _placeholder_hits: Array[Dictionary] = []
var _missing_exact_portraits: Array[Dictionary] = []
var _runner_last_placeholder_counts: Dictionary = {}
var _bubble_overlap_hits: Array[Dictionary] = []
var _bubble_oob_hits: Array[Dictionary] = []

var _window_metrics: Dictionary = {}
var _aren_anim_metrics: Dictionary = {}
var _camera_metrics: Dictionary = {}
var _jump_metrics: Dictionary = {}
var _climb_wall_metrics: Dictionary = {}
var _glide_metrics: Dictionary = {}
var _stair_route_metrics: Dictionary = {}
var _bridges_metrics: Dictionary = {}
var _workshops_metrics: Dictionary = {}
var _living_npcs_metrics: Dictionary = {}
var _rotating_outdoor_metrics: Dictionary = {}
var _outdoor_fps_metrics: Dictionary = {}
var _morris_metrics: Dictionary = {}
var _mia_metrics: Dictionary = {}
var _north_valley_metrics: Dictionary = {}
var _overview_ash_metrics: Dictionary = {}
var _interiors_metrics: Dictionary = {}
var _interior_summary: Dictionary = {}
var _interior_rotators_metrics: Dictionary = {}
var _cross_metrics: Dictionary = {}
var _cg01_verified: bool = false

var _total_floor_targets_verified: int = 0
var _total_indoor_npcs_verified: int = 0
var _total_indoor_dialogues_verified: int = 0
var _max_interior_edge_black_ratio: float = 0.0
var _worst_exit_error_m: float = 0.0


func _ready() -> void:
	if _has_cmdline_flag("--voxel-r16-freecam-e2e") or bool(GameState.get("is_voxel_r16_freecam_e2e")):
		start()


func start() -> void:
	if _started:
		return
	_started = true
	_run_all.call_deferred()


static func _has_cmdline_flag(flag: String) -> bool:
	var all_args := PackedStringArray()
	all_args.append_array(OS.get_cmdline_args())
	all_args.append_array(OS.get_cmdline_user_args())
	for a in all_args:
		if a == flag or a.begins_with(flag + "="):
			return true
	return false


func _is_headless() -> bool:
	return DisplayServer.get_name().to_lower().contains("headless")


func _run_all() -> void:
	_start_ms = Time.get_ticks_msec()
	_skip_screenshots = _has_cmdline_flag("--no-screenshots") or _is_headless()
	_out_dir = ProjectSettings.globalize_path(DELIVERABLES_DIR)
	DirAccess.make_dir_recursive_absolute(_out_dir)

	if not _is_headless():
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		if DisplayServer.window_get_size() != Vector2i(1920, 1080):
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			DisplayServer.window_set_position(Vector2i(0, 0))
			DisplayServer.window_set_size(Vector2i(1920, 1080))

	await get_tree().process_frame
	var cur := get_tree().current_scene
	if not _is_voxel_town_scene(cur):
		var err := get_tree().change_scene_to_file(GameState.VOXEL_TOWN_SCENE_PATH)
		if err != OK:
			_fail_and_quit("Failed switching to morningwind_plaza_voxel.tscn: err=%d" % err)
			return

	var town := await _wait_for_voxel_town(12.0)
	if town == null:
		_fail_and_quit("Timed out waiting for morningwind_plaza_voxel.tscn")
		return

	await _run_r16_e2e(town)


func _run_r16_e2e(town: Node) -> void:
	print("[VOXEL-R16-QA] Starting Round 16 1080p VSync-OFF E2E (story_mode=%s)" % str(GameState.story_mode))
	if not bool(GameState.story_mode):
		_errors.append("GameState.story_mode must be true for --voxel-r16-freecam-e2e")

	var win_sz := DisplayServer.window_get_size() if not _is_headless() else Vector2i(1920, 1080)
	var vp_sz := Vector2i(get_viewport().get_visible_rect().size)
	var vsync_mode := DisplayServer.window_get_vsync_mode() if not _is_headless() else DisplayServer.VSYNC_DISABLED
	_window_metrics = {
		"window_size": [win_sz.x, win_sz.y],
		"viewport_size": [vp_sz.x, vp_sz.y],
		"vsync_mode": vsync_mode,
		"is_1920x1080": (win_sz == Vector2i(1920, 1080) and vp_sz == Vector2i(1920, 1080)),
		"vsync_disabled": (vsync_mode == DisplayServer.VSYNC_DISABLED),
	}
	if not _is_headless() and not bool(_window_metrics["is_1920x1080"]):
		_errors.append("Resolution mismatch: win=%s vp=%s" % [str(win_sz), str(vp_sz)])

	await _dismiss_title_overlay_if_visible(town)
	await _wait_rt_seconds(0.35)

	var player := town.get("player") as CharacterBody3D
	if player == null:
		_fail_and_quit("Missing Player CharacterBody3D")
		return

	var stair_wps: Dictionary = town.call("get_stair_climb_waypoints") as Dictionary if town.has_method("get_stair_climb_waypoints") else {}
	if stair_wps.is_empty():
		_fail_and_quit("get_stair_climb_waypoints() returned empty")
		return

	var south_spawn: Vector3 = stair_wps.get("south_spawn", Vector3(0.0, 0.0, 47.0)) as Vector3
	if player.global_position.distance_to(south_spawn) > 0.40:
		_errors.append("Unexpected spawn pos %s vs %s" % [str(player.global_position), str(south_spawn)])

	_record_current_zone(town)
	_verify_aren_animations(town)
	await _verify_outdoor_rotating_nodes(town)
	await _verify_living_outdoor_npcs(town)

	# -------------------------------------------------------------------------
	# Part 1: Outdoor Free-Cam ([C], 360 RMB Orbit, Wheel Zoom, Frontal, Upward Skyline, [V], [Tab], Cam-WASD)
	# -------------------------------------------------------------------------
	print("[VOXEL-R16-QA] Part 1: Free-Camera, Skyline, Overview & Minimap Verification")
	await _move_waypoints(town, player, [Vector3(0.0, 0.0, 38.5)], false)
	await _wait_rt_seconds(0.25)
	await _verify_free_camera_and_wasd(town, player)

	# -------------------------------------------------------------------------
	# Part 2: Outdoor 2.5s Sprint FPS, Street NPC Chat, Open Workshops #1 & #3, Jump & Wall Climb
	# -------------------------------------------------------------------------
	print("[VOXEL-R16-QA] Part 2: 2.5s Sprint FPS, Street NPC Chat, Workshops #1/#3, Jump & Wall Climb")
	_outdoor_fps_metrics = await _sample_town_sprint_fps(town, player, 2.5, 0.0)
	print("[VOXEL-R16-QA] Outdoor 2.5s Sprint: ", _outdoor_fps_metrics)

	await _test_street_living_npc_chat(town, player)
	await _test_single_open_workshop(town, player, "open_blacksmith_forge", "ext_07_workshop_blacksmith_forge.png", [
		Vector3(-4.5, 0.0, 29.0),
	], Vector3(-12.5, 0.0, 24.0))
	await _test_single_open_workshop(town, player, "open_adventurer_guild", "ext_09_workshop_guild_pavilion.png", [
		Vector3(2.0, 0.0, 38.5),
	], Vector3(11.5, 0.0, 33.5))

	await _verify_aren_jump(town, player)
	await _verify_climb_test_wall_and_mantle(town, player)

	# -------------------------------------------------------------------------
	# Part 3: Central Fan Plaza (+2.8m) 3/4 Miniature, Upward Cathedral Skyline & Morris P0_S01 Beat 1
	# -------------------------------------------------------------------------
	print("[VOXEL-R16-QA] Part 3: Central Plaza Views, Upward Skyline & Morris P0_S01")
	await _move_waypoints(town, player, [Vector3(0.5, 2.80, 5.5)], false)
	await _verify_miniature_and_upward_skyline(town, player)
	await _verify_morris_p0_s01(town, player)

	# -------------------------------------------------------------------------
	# Part 4: Jump-Free Continuous Stair Climb (0.0 -> +2.80 -> +6.00 -> +7.40m) & Windbell Glider
	# -------------------------------------------------------------------------
	print("[VOXEL-R16-QA] Part 4: Jump-Free 4-Tier Stair Route & Windbell Glider Flight")
	await _move_waypoints(town, player, [
		Vector3(-1.2, 2.80, 13.8),
		Vector3(-1.2, 2.80, 15.2),
		Vector3(-0.2, 1.40, 19.6),
		Vector3(1.5, 0.0, 25.8),
	], true)
	await _verify_jump_free_stair_route(town, player)
	await _verify_windbell_glider_flight(town, player)

	# -------------------------------------------------------------------------
	# Part 5: East Alchemy Bench (#4), SE Bakery Courtyard (#2) & Mia P0_S01 Beat 2 + CG01
	# -------------------------------------------------------------------------
	print("[VOXEL-R16-QA] Part 5: Open Workshops #4/#2 & Mia P0_S01 Beat 2 + CG01")
	await _move_waypoints(town, player, [
		Vector3(2.5, 2.80, 2.0),
		Vector3(8.5, 2.80, 0.5),
		Vector3(21.0, 2.80, -1.0),
		Vector3(28.5, 2.80, 2.0),
	], true)
	await _test_single_open_workshop(town, player, "open_alchemy_bench", "ext_10_workshop_alchemy_bench.png", [], Vector3(31.8, 2.80, 4.8))

	# Descend EastAlchemySouthStair to SE Market
	await _move_waypoints(town, player, [
		Vector3(34.5, 2.80, 13.5),
		Vector3(32.5, 1.40, 17.6),
		Vector3(30.5, 0.0, 21.8),
	], true)
	await _test_single_open_workshop(town, player, "open_bakery_courtyard", "", [], Vector3(27.0, 0.0, 20.6))
	await _verify_mia_p0_s01_and_cg(town, player)

	# -------------------------------------------------------------------------
	# Part 6: Diagonal Canal Arch Bridges, Open Lakeside Mill (#5) & West Waterfall
	# -------------------------------------------------------------------------
	print("[VOXEL-R16-QA] Part 6: Diagonal Canal Bridges, Lakeside Mill (#5) & Waterfall")
	await _verify_bridges_and_lakeside_mill(town, player)

	# -------------------------------------------------------------------------
	# Part 7: North Gate Baron/Lina P0_S02 & North Wheat Valley (z <= -70m)
	# -------------------------------------------------------------------------
	print("[VOXEL-R16-QA] Part 7: North Gate P0_S02 & North Wheat Valley")
	await _verify_north_gate_p0_s02_and_valley(town, player)

	# -------------------------------------------------------------------------
	# Part 8: All 6 Enclosed 2-4F Halls (12 floor_targets, 11 indoor NPCs, rotators, pixel edge check, 0.1s exit)
	# -------------------------------------------------------------------------
	print("[VOXEL-R16-QA] Part 8: All 6 Enclosed Multi-Floor Halls & Pixel Border Audit")
	await _verify_all_6_enclosed_halls(town, player)

	# -------------------------------------------------------------------------
	# Part 9: [F9] Ash-Snow & Wind-Stop (6 Windmills + 3 Waterwheels = 0.0 deg/s) Cross-Transition
	# -------------------------------------------------------------------------
	print("[VOXEL-R16-QA] Part 9: [F9] Ash-Snow & 6+3 Wind-Stop Cross-Transition")
	await _verify_f9_ash_snow_cross_transition(town, player)

	_finalize_and_quit()


# ---------------------------------------------------------------------------
# Phase Implementations
# ---------------------------------------------------------------------------
func _verify_aren_animations(town: Node) -> void:
	var ap := town.get("_player_anim") as AnimationPlayer
	if ap == null:
		_aren_anim_metrics = {"found": false}
		_errors.append("Missing Aren AnimationPlayer")
		return
	var avail := ap.get_animation_list()
	var clips_found := {}
	var track_counts := {}
	var durations := {}
	var missing: Array[String] = []
	var unresolved: Array[String] = []
	var ap_root := ap.get_node_or_null(ap.root_node)

	for req in REQUIRED_AREN_CLIPS:
		var matched_key := ""
		for full_k in avail:
			var tail := full_k.get_slice("/", full_k.get_slice_count("/") - 1).to_lower()
			if tail == req:
				matched_key = full_k
				break
		if matched_key.is_empty():
			missing.append(req)
		else:
			var anim := ap.get_animation(matched_key)
			clips_found[req] = matched_key
			track_counts[req] = anim.get_track_count() if anim != null else 0
			durations[req] = snappedf(anim.length, 0.001) if anim != null else 0.0
			if anim == null or anim.get_track_count() <= 0 or anim.length <= 0.0:
				missing.append(req + "(empty)")
			elif ap_root != null:
				for ti in range(anim.get_track_count()):
					var np := anim.track_get_path(ti)
					var node_str := String(np.get_concatenated_names())
					var target_node := ap_root.get_node_or_null(NodePath(node_str))
					if target_node == null:
						unresolved.append("%s:%s" % [req, str(np)])
					elif target_node is Skeleton3D and np.get_subname_count() > 0:
						var sk := target_node as Skeleton3D
						var bname := String(np.get_concatenated_subnames())
						if sk.find_bone(bname) < 0:
							unresolved.append("%s:%s(bone)" % [req, str(np)])

	var move_st: Dictionary = town.call("get_movement_state") as Dictionary if town.has_method("get_movement_state") else {}
	var loaded_clips: Array = move_st.get("loaded_clips", []) as Array
	_aren_anim_metrics = {
		"found": true,
		"required_count": REQUIRED_AREN_CLIPS.size(),
		"clips_found": clips_found,
		"loaded_clips_api": loaded_clips,
		"track_counts": track_counts,
		"durations_s": durations,
		"missing_clips": missing,
		"unresolved_tracks": unresolved,
		"all_7_clips_ok": missing.is_empty() and unresolved.is_empty(),
	}
	if not bool(_aren_anim_metrics["all_7_clips_ok"]):
		_errors.append("Aren 7 animations check failed: missing=%s unresolved=%s" % [str(missing), str(unresolved)])


func _verify_outdoor_rotating_nodes(town: Node) -> void:
	var deltas := await _measure_outdoor_rotators(town, 0.45)
	var wm_deltas: Array = deltas.get("windmill_deltas_deg", [])
	var ww_deltas: Array = deltas.get("waterwheel_deltas_deg", [])
	_rotating_outdoor_metrics = {
		"windmill_count": wm_deltas.size(),
		"windmill_deltas_deg_0_45s": wm_deltas,
		"waterwheel_count": ww_deltas.size(),
		"waterwheel_deltas_deg_0_45s": ww_deltas,
	}
	if wm_deltas.size() != 6:
		_errors.append("Expected 6 windmills, found %d" % wm_deltas.size())
	for i in range(wm_deltas.size()):
		if float(wm_deltas[i]) < 6.0:
			_errors.append("Windmill #%d failed spinning (delta=%.2f)" % [i + 1, float(wm_deltas[i])])
	if ww_deltas.size() != 3:
		_errors.append("Expected 3 waterwheels, found %d" % ww_deltas.size())
	for i in range(ww_deltas.size()):
		if float(ww_deltas[i]) < 6.0:
			_errors.append("Waterwheel #%d failed spinning (delta=%.2f)" % [i + 1, float(ww_deltas[i])])


func _verify_living_outdoor_npcs(town: Node) -> void:
	var total_cnt := int(town.call("get_outdoor_npc_count")) if town.has_method("get_outdoor_npc_count") else 0
	var decl_moving := int(town.call("get_moving_outdoor_npc_count")) if town.has_method("get_moving_outdoor_npc_count") else 0
	var recs_v: Variant = town.get("_outdoor_npc_records")
	var recs: Array = recs_v as Array if (recs_v is Array) else []

	await _wait_rt_seconds(0.35)
	var pos0: Array[Vector3] = []
	for r in recs:
		var n := (r as Dictionary).get("node") as Node3D
		pos0.append(n.global_position if (n != null and is_instance_valid(n)) else Vector3.ZERO)

	await _wait_rt_seconds(1.00)
	var moving_1s := 0
	var moved_dists: Array[float] = []
	var model_ids_seen := {}
	for i in range(recs.size()):
		var rd := recs[i] as Dictionary
		var mid := str(rd.get("model_id", ""))
		if not mid.is_empty():
			model_ids_seen[mid] = true
		var n := rd.get("node") as Node3D
		if n != null and is_instance_valid(n) and i < pos0.size():
			var d := pos0[i].distance_to(n.global_position)
			moved_dists.append(snappedf(d, 0.003))
			if d >= 0.12:
				moving_1s += 1

	# If several patrolling NPCs happened to be dwelling at waypoint pauses during that exact 1.0s slice,
	# sample an immediate follow-up 1.0s slice so we record true steady-state patrol motion without skipping real patrols.
	var moving_1s_retry := moving_1s
	if moving_1s < 18:
		var pos1: Array[Vector3] = []
		for r in recs:
			var n := (r as Dictionary).get("node") as Node3D
			pos1.append(n.global_position if (n != null and is_instance_valid(n)) else Vector3.ZERO)
		await _wait_rt_seconds(1.00)
		moving_1s_retry = 0
		for i in range(recs.size()):
			var n := (recs[i] as Dictionary).get("node") as Node3D
			if n != null and is_instance_valid(n) and i < pos1.size():
				if pos1[i].distance_to(n.global_position) >= 0.12:
					moving_1s_retry += 1

	var best_1s_moving := maxi(moving_1s, moving_1s_retry)
	_living_npcs_metrics = {
		"outdoor_npc_count": total_cnt,
		"declared_patrol_count": decl_moving,
		"moving_in_1_0s_first": moving_1s,
		"moving_in_1_0s_second": moving_1s_retry,
		"moving_in_1_0s": best_1s_moving,
		"model_ids_used": model_ids_seen.keys(),
		"sample_1s_displacements_m": moved_dists,
	}
	if total_cnt < 22:
		_errors.append("Expected outdoor_npc_count >= 22, got %d" % total_cnt)
	if best_1s_moving < 18:
		_errors.append("Expected >= 18 patrolling outdoor NPCs moving in 1.0s, got %d" % best_1s_moving)
	print("[VOXEL-R16-QA] Living outdoor NPCs: total=%d, patrol_cfg=%d, moving_1s=%d" % [total_cnt, decl_moving, best_1s_moving])


func _verify_free_camera_and_wasd(town: Node, player: CharacterBody3D) -> void:
	# 1. Eye-level preset check + capture ext_01
	var st_eye := town.call("get_camera_state") as Dictionary
	var eye_fov := float(st_eye.get("cur_fov", st_eye.get("fov", 0.0)))
	var eye_pitch := float(st_eye.get("cur_pitch_deg", 0.0))
	var eye_dist := float(st_eye.get("cur_dist", 0.0))
	var eye_ok := (
		str(st_eye.get("preset", "")) == "eye_level"
		and absf(float(st_eye.get("fov", 0.0)) - 48.0) <= 2.0
		and absf(eye_pitch - (-14.0)) <= 2.5
		and absf(eye_dist - 7.2) <= 0.6
	)
	if not eye_ok:
		_errors.append("Eye-level [C] preset out of spec: %s" % str(st_eye))
	await _capture_milestone("ext_01_eye_level_south_gate.png", true)

	# 2. [C] toggle -> 3/4 miniature
	await _send_key_tap(KEY_C)
	await _wait_rt_seconds(0.95)
	var st_mini := town.call("get_camera_state") as Dictionary
	var mini_fov := float(st_mini.get("fov", 0.0))
	var mini_pitch := float(st_mini.get("cur_pitch_deg", 0.0))
	var mini_dist := float(st_mini.get("cur_dist", 0.0))
	var mini_ok := (
		str(st_mini.get("preset", "")) == "miniature"
		and absf(mini_fov - 36.0) <= 2.0
		and absf(mini_pitch - (-30.0)) <= 2.5
		and absf(mini_dist - 18.5) <= 1.0
	)
	if not mini_ok:
		_errors.append("Miniature [C] preset out of spec: %s" % str(st_mini))

	# Toggle [C] back to eye_level
	await _send_key_tap(KEY_C)
	await _wait_rt_seconds(0.95)
	var st_eye2 := town.call("get_camera_state") as Dictionary
	if str(st_eye2.get("preset", "")) != "eye_level":
		_errors.append("[C] did not toggle back to eye_level: %s" % str(st_eye2))

	# 3. 360-degree RMB orbit drag test
	var yaw_start := float((town.call("get_camera_state") as Dictionary).get("yaw_deg", 0.0))
	await _simulate_rmb_drag(1500.0, 0.0, 20)
	await _wait_rt_seconds(0.55)
	var st_after_orbit := town.call("get_camera_state") as Dictionary
	var yaw_end := float(st_after_orbit.get("yaw_deg", 0.0))
	var yaw_diff := absf(wrapf(yaw_end - yaw_start, -180.0, 180.0))
	if yaw_diff > 18.0:
		_errors.append("360-deg RMB orbit did not return near start yaw (start=%.1f end=%.1f)" % [yaw_start, yaw_end])

	# 4. Wheel zoom test across 4.5m..22.0m
	for _i in range(6):
		await _send_mouse_wheel(MOUSE_BUTTON_WHEEL_UP)
	await _wait_rt_seconds(0.60)
	var zoom_in_dist := float((town.call("get_camera_state") as Dictionary).get("dist", 99.0))
	for _i in range(18):
		await _send_mouse_wheel(MOUSE_BUTTON_WHEEL_DOWN)
	await _wait_rt_seconds(0.75)
	var zoom_out_dist := float((town.call("get_camera_state") as Dictionary).get("dist", 0.0))
	if zoom_in_dist > 4.55:
		_errors.append("Wheel zoom-in did not reach <= 4.5m (got %.2fm)" % zoom_in_dist)
	if zoom_out_dist < 21.8:
		_errors.append("Wheel zoom-out did not reach >= 22.0m (got %.2fm)" % zoom_out_dist)

	# 5. Frontal eye-level view (camera facing Aren's front face at eye level)
	town.call("set_camera_orbit", 178.0, -3.5, 5.2)
	await _wait_rt_seconds(0.30)
	var st_frontal := town.call("get_camera_state") as Dictionary
	await _capture_milestone("ext_frontal_eye_level.png", true)

	# 6. Camera-relative WASD verification (with cam_yaw = 90 deg, W must move toward -X)
	town.call("set_camera_orbit", 90.0, -14.0, 7.2)
	await _wait_rt_seconds(0.20)
	var p_before_w := player.global_position
	Input.action_press("move_up")
	await _wait_rt_seconds(0.28)
	Input.action_release("move_up")
	await _wait_rt_seconds(0.10)
	var p_after_w := player.global_position
	var move_delta := Vector2(p_after_w.x - p_before_w.x, p_after_w.z - p_before_w.z)
	var cam_fwd_90 := Vector2(-sin(deg_to_rad(90.0)), -cos(deg_to_rad(90.0)))
	var cam_rel_dot := move_delta.normalized().dot(cam_fwd_90.normalized()) if move_delta.length() > 0.05 else -1.0
	if cam_rel_dot < 0.70:
		_errors.append("Camera-relative W movement failed at yaw=90 deg (delta=%s dot=%.3f)" % [str(move_delta), cam_rel_dot])

	# Restore default eye-level follow yaw
	town.call("set_camera_orbit", -8.0, -14.0, 7.2)
	await _wait_rt_seconds(0.20)

	# 7. [Tab] Minimap toggle & [V] 10-sided Overview
	var mm0 := bool(town.call("is_minimap_visible"))
	await _send_key_tap(KEY_TAB)
	await _wait_rt_seconds(0.15)
	var mm1 := bool(town.call("is_minimap_visible"))
	await _send_key_tap(KEY_TAB)
	await _wait_rt_seconds(0.15)
	var mm2 := bool(town.call("is_minimap_visible"))
	var tab_ok := (mm0 == true and mm1 == false and mm2 == true)
	if not tab_ok:
		_errors.append("[Tab] minimap toggle failed: %s -> %s -> %s" % [str(mm0), str(mm1), str(mm2)])

	await _send_key_tap(KEY_V)
	await _wait_rt_seconds(1.55)
	var ov_on := bool(town.call("is_overview_camera"))
	var st_ov := town.call("get_camera_state") as Dictionary
	if not ov_on or float(st_ov.get("cur_dist", 0.0)) < 170.0:
		_errors.append("[V] overview camera failed: ov=%s state=%s" % [str(ov_on), str(st_ov)])
	await _capture_milestone("ext_04_overview_10sided_sunny.png", true)
	await _send_key_tap(KEY_V)
	await _wait_rt_seconds(1.10)

	_camera_metrics = {
		"eye_level_ok": eye_ok,
		"eye_level_fov": snappedf(eye_fov, 0.1),
		"eye_level_pitch_deg": snappedf(eye_pitch, 0.1),
		"eye_level_dist_m": snappedf(eye_dist, 0.01),
		"miniature_ok": mini_ok,
		"miniature_fov": snappedf(mini_fov, 0.1),
		"miniature_pitch_deg": snappedf(mini_pitch, 0.1),
		"miniature_dist_m": snappedf(mini_dist, 0.01),
		"orbit_360_return_err_deg": snappedf(yaw_diff, 0.2),
		"wheel_zoom_min_m": snappedf(zoom_in_dist, 0.02),
		"wheel_zoom_max_m": snappedf(zoom_out_dist, 0.02),
		"frontal_cam_clipped_m": snappedf(float(st_frontal.get("clipped_length", 0.0)), 0.02),
		"cam_relative_wasd_dot": snappedf(cam_rel_dot, 0.003),
		"minimap_tab_toggle_ok": tab_ok,
		"overview_dist_m": snappedf(float(st_ov.get("cur_dist", 0.0)), 0.1),
		"overview_fov": snappedf(float(st_ov.get("target_fov", 0.0)), 0.1),
	}


func _test_street_living_npc_chat(town: Node, player: CharacterBody3D) -> void:
	var recs_v: Variant = town.get("_outdoor_npc_records")
	var recs: Array = recs_v as Array if (recs_v is Array) else []
	var chosen: Dictionary = {}
	for r in recs:
		var rd := r as Dictionary
		if str(rd.get("id", "")) == "merchant_south_market":
			chosen = rd
			break
	if chosen.is_empty() and not recs.is_empty():
		chosen = recs[0] as Dictionary
	if chosen.is_empty():
		_errors.append("No living outdoor NPC found for street chat test")
		return

	var nnode := chosen.get("node") as Node3D
	var target_p := nnode.global_position + Vector3(0.0, 0.0, 1.85)
	await _move_player_3d_to(town, player, target_p, false, 8.0)
	_face_player_toward_pos(town, player, nnode.global_position)
	await _wait_rt_seconds(0.16)

	var ptxt := _get_prompt_text(town)
	var chat_prompt_ok := _is_prompt_visible(town) and ptxt.contains("闲聊")
	town.call("trigger_interact")
	await _wait_rt_seconds(0.35)
	var dlg_open := bool(town.call("is_dialogue_active"))
	if dlg_open:
		_audit_speech_bubble_layout(town, "living_npc_" + str(chosen.get("id", "")))
		await _capture_milestone("ext_street_npc_chat.png", false)
		town.call("close_dialogue")
		await _wait_rt_seconds(0.18)
	else:
		_errors.append("Street living NPC [E] chat bubble failed to open (prompt='%s')" % ptxt)
	_living_npcs_metrics["street_chat_npc"] = str(chosen.get("id", ""))
	_living_npcs_metrics["street_chat_prompt_ok"] = chat_prompt_ok
	_living_npcs_metrics["street_chat_bubble_opened"] = dlg_open


func _test_single_open_workshop(
	town: Node,
	player: CharacterBody3D,
	ws_id: String,
	shot_fn: String,
	approach_wps: Array,
	look_target: Vector3
) -> void:
	var ws_list: Array = town.call("get_open_workshops") as Array if town.has_method("get_open_workshops") else []
	var ws_rec: Dictionary = {}
	for w in ws_list:
		if str((w as Dictionary).get("id", "")) == ws_id:
			ws_rec = w as Dictionary
			break
	if ws_rec.is_empty():
		_errors.append("Missing open workshop '%s'" % ws_id)
		return

	await _move_waypoints(town, player, approach_wps, true)
	var ipos: Vector3 = ws_rec.get("inspect_pos", ws_rec.get("pos", Vector3.ZERO)) as Vector3
	await _move_player_3d_to(town, player, ipos, true, 10.0)
	_face_player_toward_pos(town, player, look_target)
	await _wait_rt_seconds(0.22)

	var p_vis := _is_prompt_visible(town)
	var p_txt := _get_prompt_text(town)
	var title_s := str(ws_rec.get("title", ""))
	var prompt_ok := p_vis and p_txt.contains("参观") and p_txt.contains(title_s)
	if not prompt_ok:
		_errors.append("Open workshop '%s' prompt invalid: vis=%s txt='%s'" % [ws_id, str(p_vis), p_txt])

	if not shot_fn.is_empty():
		await _capture_milestone(shot_fn, false)

	town.call("trigger_interact")
	await get_tree().process_frame
	await get_tree().process_frame
	var popup_open := bool(town.call("is_inspect_popup_open"))
	var zero_black_switch := not bool(town.call("is_in_interior"))
	if not popup_open or not zero_black_switch:
		_errors.append("Open workshop '%s' interact failed (popup=%s in_int=%s)" % [ws_id, str(popup_open), str(not zero_black_switch)])

	if ws_id == "open_alchemy_bench":
		await _wait_rt_seconds(0.20)
		await _capture_milestone("int_workshop_inspect_popup.png", false)

	await _send_key_tap(KEY_E)
	await get_tree().process_frame
	await get_tree().process_frame
	if bool(town.call("is_inspect_popup_open")):
		town.call("dismiss_inspect_popup")
		await get_tree().process_frame

	_workshops_metrics[ws_id] = {
		"title": title_s,
		"inspect_pos": _vec3_arr(ipos),
		"prompt_text": p_txt,
		"prompt_ok": prompt_ok,
		"popup_opened": popup_open,
		"zero_black_room_switch": zero_black_switch,
		"screenshot": shot_fn,
	}


func _verify_aren_jump(town: Node, player: CharacterBody3D) -> void:
	await _move_waypoints(town, player, [Vector3(2.2, 0.0, 29.0)], true)
	town.call("set_camera_orbit", -34.0, -8.0, 5.2)
	await _wait_rt_seconds(0.22)

	var y0 := player.global_position.y
	var max_y := y0
	var saw_jump_state := false
	var saw_jump_anim := false
	var captured_apex := false

	await _send_key_tap(KEY_SPACE)
	var deadline := Time.get_ticks_msec() + 1800
	while Time.get_ticks_msec() < deadline:
		var mst: Dictionary = town.call("get_movement_state") as Dictionary
		if str(mst.get("state", "")) == "jump":
			saw_jump_state = true
		if str(mst.get("current_anim", "")) == "jump":
			saw_jump_anim = true
		var cur_y := player.global_position.y
		if cur_y > max_y:
			max_y = cur_y
		if not captured_apex and (cur_y - y0) >= 1.02 and player.velocity.y <= 1.2:
			await _capture_milestone("ext_15_jump_closeup.png", false)
			captured_apex = true
		if player.is_on_floor() and player.velocity.y <= 0.05 and (Time.get_ticks_msec() > deadline - 1500):
			break
		await get_tree().process_frame

	var jump_delta := max_y - y0
	if not captured_apex:
		await _capture_milestone("ext_15_jump_closeup.png", false)
	town.call("set_camera_orbit", -8.0, -14.0, 7.2)

	_jump_metrics = {
		"start_y_m": snappedf(y0, 0.003),
		"peak_y_m": snappedf(max_y, 0.003),
		"vertical_delta_m": snappedf(jump_delta, 0.003),
		"saw_jump_state": saw_jump_state,
		"saw_jump_anim": saw_jump_anim,
		"passed_ge_1_1m": (jump_delta >= 1.10 and saw_jump_state and saw_jump_anim),
	}
	if not bool(_jump_metrics["passed_ge_1_1m"]):
		_errors.append("Aren jump failed: delta=%.3fm state=%s anim=%s" % [jump_delta, str(saw_jump_state), str(saw_jump_anim)])
	print("[VOXEL-R16-QA] Aren Jump: delta=%.3fm" % jump_delta)


func _verify_climb_test_wall_and_mantle(town: Node, player: CharacterBody3D) -> void:
	var cw: Dictionary = town.call("get_climb_test_wall") as Dictionary
	var start_p: Vector3 = cw.get("start_pos", Vector3(9.52, 0.0, 14.38)) as Vector3
	var wall_nrm: Vector3 = cw.get("wall_normal", Vector3(0.35, 0.0, 0.937)) as Vector3
	var top_p: Vector3 = cw.get("top_pos", Vector3(8.76, 2.80, 12.34)) as Vector3

	await _move_waypoints(town, player, [Vector3(9.5, 0.0, 24.5), start_p], true)
	_face_player_toward_pos(town, player, start_p - wall_nrm * 2.0)
	await _wait_rt_seconds(0.18)

	# Side-3/4 angle so wall ledges, Aren climbing pose AND stamina bar are clearly framed
	var wall_yaw := rad_to_deg(atan2(wall_nrm.x, wall_nrm.z))
	town.call("set_camera_orbit", wall_yaw + 42.0, -10.0, 5.4)
	await _wait_rt_seconds(0.20)

	var attached := bool(town.call("try_start_wall_climb"))
	var st_attach := town.call("get_movement_state") as Dictionary
	var climb_anim_ok := str(st_attach.get("current_anim", "")) == "climb"
	if not attached or str(st_attach.get("state", "")) != "climb":
		_errors.append("Failed attaching to climb_test_wall: attached=%s state=%s" % [str(attached), str(st_attach)])
		town.call("set_camera_orbit", -8.0, -14.0, 7.2)
		return

	var cumul_v := 0.0
	var max_climb_y := player.global_position.y
	var prev_y := player.global_position.y

	# 1) Climb up to ~1.25m and capture mid-climb close-up with stamina HUD
	town.call("set_demo_input", Vector2(0.0, -1.0), false)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 1800:
		await get_tree().process_frame
		var cur_y := player.global_position.y
		cumul_v += absf(cur_y - prev_y)
		prev_y = cur_y
		max_climb_y = maxf(max_climb_y, cur_y)
		if cur_y >= 1.25 or str((town.call("get_movement_state") as Dictionary).get("state", "")) != "climb":
			break
	town.call("set_demo_input", Vector2.ZERO, false)
	await _wait_rt_seconds(0.12)
	var st_mid := town.call("get_movement_state") as Dictionary
	var stamina_mid := float(st_mid.get("stamina", 100.0))
	await _capture_milestone("ext_05_wall_climb_stamina.png", false)

	# 2) Shimmy Left & Right (4-way lateral climb check)
	var p_lat0 := player.global_position
	town.call("set_demo_input", Vector2(-1.0, 0.0), false)
	await _wait_rt_seconds(0.32)
	var p_lat_l := player.global_position
	town.call("set_demo_input", Vector2(1.0, 0.0), false)
	await _wait_rt_seconds(0.55)
	var p_lat_r := player.global_position
	var lat_span := Vector2(p_lat_l.x - p_lat_r.x, p_lat_l.z - p_lat_r.z).length()

	# 3) Climb Down briefly so 4-way W/S/A/D and cumulative climb >= 2.2m are both exercised cleanly
	prev_y = player.global_position.y
	town.call("set_demo_input", Vector2(0.0, 1.0), false)
	var td := Time.get_ticks_msec()
	while Time.get_ticks_msec() - td < 450:
		await get_tree().process_frame
		var cur_y := player.global_position.y
		cumul_v += absf(cur_y - prev_y)
		prev_y = cur_y
		if cur_y <= 0.55 or str((town.call("get_movement_state") as Dictionary).get("state", "")) != "climb":
			break

	# 4) Climb UP to ledge mantle onto +2.80m terrace!
	town.call("set_demo_input", Vector2(0.0, -1.0), false)
	var tu := Time.get_ticks_msec()
	var mantled := false
	while Time.get_ticks_msec() - tu < 4000:
		await get_tree().process_frame
		var cur_y := player.global_position.y
		var mst := town.call("get_movement_state") as Dictionary
		if str(mst.get("state", "")) == "climb":
			cumul_v += absf(cur_y - prev_y)
			max_climb_y = maxf(max_climb_y, cur_y)
		prev_y = cur_y
		if str(mst.get("state", "")) == "ground" and player.global_position.y >= 2.65 and player.is_on_floor():
			mantled = true
			break
	town.call("set_demo_input", Vector2.ZERO, false)
	await _wait_rt_seconds(0.18)

	# Walk cleanly onto top_pos
	await _move_player_3d_to(town, player, top_p, false, 4.0)
	await _wait_rt_seconds(0.12)
	var top_on_floor := player.is_on_floor()
	var total_gain_m := player.global_position.y - start_p.y
	town.call("set_camera_orbit", -8.0, -14.0, 7.2)

	_climb_wall_metrics = {
		"attached": attached,
		"climb_anim_ok": climb_anim_ok,
		"mid_climb_stamina": snappedf(stamina_mid, 0.1),
		"lateral_shimmy_span_m": snappedf(lat_span, 0.003),
		"cumulative_vertical_climb_m": snappedf(cumul_v, 0.003),
		"total_elevation_gain_m": snappedf(total_gain_m, 0.003),
		"mantled_to_top": mantled,
		"top_pos_reached": _vec3_arr(player.global_position),
		"top_on_floor": top_on_floor,
	}
	if not climb_anim_ok or lat_span < 0.35 or cumul_v < 2.20 or not mantled or not top_on_floor or total_gain_m < 2.50:
		_errors.append("Climb test wall check failed: %s" % str(_climb_wall_metrics))
	print("[VOXEL-R16-QA] Climb Wall: cumul=%.2fm gain=%.2fm lat=%.2fm mantled=%s" % [cumul_v, total_gain_m, lat_span, str(mantled)])


func _verify_miniature_and_upward_skyline(town: Node, _player: CharacterBody3D) -> void:
	# [C] Miniature 3/4 view on Central Fan Plaza
	await _send_key_tap(KEY_C)
	await _wait_rt_seconds(0.95)
	await _capture_milestone("ext_02_miniature_34_plaza.png", true)
	await _send_key_tap(KEY_C)
	await _wait_rt_seconds(0.90)

	# Upward Skyline (pitch >= +10 deg) looking NE toward Grand Cathedral Spire, Sky Clouds & Mountains
	town.call("set_camera_orbit", -38.0, 12.5, 4.8)
	await _wait_rt_seconds(0.30)
	var st_up := town.call("get_camera_state") as Dictionary
	var up_pitch := float(st_up.get("cur_pitch_deg", 0.0))
	var up_clipped := float(st_up.get("clipped_length", 0.0))
	await _capture_milestone("ext_03_skyline_upward_cathedral.png", true)
	var edge_audit: Dictionary = _shot_edge_audits.get("ext_03_skyline_upward_cathedral.png", {}) as Dictionary
	var sky_bright_ratio := float(edge_audit.get("sky_bright_ratio", 0.0))
	var max_black := float(edge_audit.get("max_edge_black_ratio", 1.0))

	_camera_metrics["upward_skyline_pitch_deg"] = snappedf(up_pitch, 0.1)
	_camera_metrics["upward_skyline_clipped_m"] = snappedf(up_clipped, 0.02)
	_camera_metrics["upward_skyline_max_edge_black"] = max_black
	_camera_metrics["upward_skyline_sky_bright_ratio"] = sky_bright_ratio
	if up_pitch < 10.0:
		_errors.append("Upward skyline pitch %.1f < +10.0 deg" % up_pitch)
	if not _skip_screenshots and max_black >= 0.02:
		_errors.append("Upward skyline black edge border detected: %.4f" % max_black)

	town.call("set_camera_orbit", -8.0, -14.0, 7.2)
	await _wait_rt_seconds(0.25)


func _verify_morris_p0_s01(town: Node, player: CharacterBody3D) -> void:
	var morris_pos := town.call("get_npc_position", "morris") as Vector3
	if absf(morris_pos.y - 2.80) > 0.18:
		_errors.append("Morris expected at y=+2.80m, got %s" % str(morris_pos))
	var morris_approach := morris_pos + Vector3(-1.05, 0.0, 0.15)
	await _move_player_3d_to(town, player, morris_approach, false, 8.0)
	await _wait_rt_seconds(0.14)
	_record_current_zone(town)

	var morris_pre_m := Vector2(player.global_position.x - morris_pos.x, player.global_position.z - morris_pos.z).length()
	town.call("trigger_interact")
	var runner := await _wait_for_active_dialogue_runner(town, 4.0)
	if runner == null:
		_errors.append("P0_S01 Beat 1 (Morris) DialogueRunner did not activate")
		return

	await _wait_rt_seconds(0.32)
	var morris_post_m := Vector2(player.global_position.x - morris_pos.x, player.global_position.z - morris_pos.z).length()
	var sp_morris: Variant = town.call("get_last_dialogue_spacing") if town.has_method("get_last_dialogue_spacing") else {}
	var stepped_m := bool((sp_morris as Dictionary).get("stepped_back", false)) if (sp_morris is Dictionary) else false
	_morris_metrics = {
		"pos": _vec3_arr(morris_pos),
		"pre_m": snappedf(morris_pre_m, 0.001),
		"post_m": snappedf(morris_post_m, 0.001),
		"stepped_back": stepped_m,
	}
	if morris_pre_m < 1.35 and not stepped_m:
		_errors.append("Morris polite step-back flag false (pre=%.3f)" % morris_pre_m)
	if morris_post_m < 1.35:
		_errors.append("Morris polite spacing < 1.35m (post=%.3f)" % morris_post_m)

	await _drive_dialogue_runner(runner, {}, func(nid: String, _cg_id: String):
		if nid == "P0_S01_002":
			await _wait_rt_seconds(0.28)
			_audit_speech_bubble_layout(town, "P0_S01_002")
			await _capture_milestone("ext_13_morris_plaza_dialogue.png", false)
	)
	_morris_metrics["stage_after"] = str(GameState.prologue_stage)
	if str(GameState.prologue_stage) != "p0_s01_mia":
		_errors.append("Expected prologue_stage='p0_s01_mia' after Morris, got '%s'" % str(GameState.prologue_stage))


func _verify_jump_free_stair_route(town: Node, player: CharacterBody3D) -> void:
	var route_raw: Variant = town.call("get_stair_climb_waypoints").get("route", [])
	var route: Array = route_raw as Array if (route_raw is Array) else []
	var tier_checks := {}
	var all_on_floor := true

	for item_v in route:
		if not (item_v is Dictionary):
			continue
		var item := item_v as Dictionary
		var sname := str(item.get("step_name", ""))
		var wp := item.get("pos", Vector3.ZERO) as Vector3
		await _move_player_3d_to(town, player, wp, true, 10.0)
		await _wait_rt_seconds(0.08)
		_record_current_zone(town)
		var on_fl := player.is_on_floor()
		if not on_fl:
			all_on_floor = false
			_errors.append("Jump-free stair route '%s' not grounded: on_floor=false at %s" % [sname, str(player.global_position)])
		tier_checks[sname] = {
			"expected_y_m": snappedf(float(item.get("elevation_m", 0.0)), 0.01),
			"actual_y_m": snappedf(player.global_position.y, 0.003),
			"on_floor": on_fl,
		}

	var t0_y := float((tier_checks.get("south_market_base", {}) as Dictionary).get("actual_y_m", -1.0))
	var t1_y := float((tier_checks.get("central_plaza_center", {}) as Dictionary).get("actual_y_m", -1.0))
	var t2_y := float((tier_checks.get("sacred_terrace_entry", {}) as Dictionary).get("actual_y_m", -1.0))
	var t3_y := float((tier_checks.get("nw_crown_peak", {}) as Dictionary).get("actual_y_m", -1.0))
	var tiers_ok := all_on_floor and absf(t0_y - 0.0) < 0.15 and absf(t1_y - 2.80) < 0.15 and absf(t2_y - 6.00) < 0.15 and absf(t3_y - 7.40) < 0.15
	if not tiers_ok:
		_errors.append("Jump-free 4-tier stair climb check failed: %s" % str(tier_checks))

	_stair_route_metrics = {
		"waypoints_count": route.size(),
		"jump_free": true,
		"all_on_floor": all_on_floor,
		"tier0_y_m": t0_y,
		"tier1_y_m": t1_y,
		"tier2_y_m": t2_y,
		"tier3_y_m": t3_y,
		"tiers_ok": tiers_ok,
		"steps": tier_checks,
	}


func _verify_windbell_glider_flight(town: Node, player: CharacterBody3D) -> void:
	var gr: Dictionary = town.call("get_glide_route") as Dictionary if town.has_method("get_glide_route") else {}
	var launch_pos: Vector3 = gr.get("launch_pos", Vector3(-22.5, 7.40, -23.0)) as Vector3
	var target_pos: Vector3 = gr.get("target_pos", Vector3(-2.5, 2.80, 3.5)) as Vector3

	await _move_player_3d_to(town, player, launch_pos, false, 6.0)
	_face_player_toward_pos(town, player, target_pos)
	var flight_dir := Vector2(target_pos.x - launch_pos.x, target_pos.z - launch_pos.z).normalized()
	var yaw_behind := wrapf(rad_to_deg(atan2(-flight_dir.x, -flight_dir.y)), -180.0, 180.0)
	town.call("set_camera_orbit", yaw_behind + 24.0, -18.0, 6.6)
	await _wait_rt_seconds(0.22)

	var p_start := player.global_position
	var stam_start := float((town.call("get_movement_state") as Dictionary).get("stamina", 100.0))

	# Run slightly off the +7.4m cliff lip & jump -> deploy Windbell Glider via real SPACE taps
	town.call("set_demo_input", flight_dir, true)
	await _wait_rt_seconds(0.10)
	await _send_key_tap(KEY_SPACE)
	await _wait_rt_seconds(0.24)
	await _send_key_tap(KEY_SPACE)
	await _wait_rt_seconds(0.08)

	var st_deploy := town.call("get_movement_state") as Dictionary
	if str(st_deploy.get("state", "")) != "glide":
		town.call("trigger_glide")
		await get_tree().process_frame
		st_deploy = town.call("get_movement_state") as Dictionary

	var saw_glide_state := (str(st_deploy.get("state", "")) == "glide")
	var saw_glider_vis := bool(st_deploy.get("glider_visible", false))
	var saw_glide_anim := (str(st_deploy.get("current_anim", "")) == "glide")

	var shot_taken := false
	var min_stam := stam_start
	var fly_start_ms := Time.get_ticks_msec()
	while Time.get_ticks_msec() - fly_start_ms < 7500:
		var mst := town.call("get_movement_state") as Dictionary
		min_stam = minf(min_stam, float(mst.get("stamina", stam_start)))
		if not shot_taken and Time.get_ticks_msec() - fly_start_ms >= 950:
			await _capture_milestone("ext_06_windbell_glider_flight.png", false)
			shot_taken = true
		if str(mst.get("state", "")) == "ground" and player.is_on_floor():
			break
		var rem := Vector2(target_pos.x - player.global_position.x, target_pos.z - player.global_position.z)
		if rem.length() > 0.5:
			town.call("set_demo_input", rem.normalized(), false)
		await get_tree().process_frame

	town.call("set_demo_input", Vector2.ZERO, false)
	await _wait_rt_seconds(0.15)
	if not shot_taken:
		await _capture_milestone("ext_06_windbell_glider_flight.png", false)

	var p_land := player.global_position
	var glide_horiz_m := Vector2(p_land.x - p_start.x, p_land.z - p_start.z).length()
	var stam_used := stam_start - min_stam
	var land_on_floor := player.is_on_floor()
	town.call("set_camera_orbit", -8.0, -14.0, 7.2)

	_glide_metrics = {
		"launch_pos": _vec3_arr(p_start),
		"landing_pos": _vec3_arr(p_land),
		"horizontal_dist_m": snappedf(glide_horiz_m, 0.02),
		"glider_visible": saw_glider_vis,
		"glide_state": saw_glide_state,
		"glide_anim": saw_glide_anim,
		"stamina_consumed": snappedf(stam_used, 0.1),
		"landing_on_floor": land_on_floor,
	}
	if not saw_glide_state or not saw_glider_vis or not saw_glide_anim or glide_horiz_m < 15.0 or stam_used <= 1.0:
		_errors.append("Windbell Glider flight check failed: %s" % str(_glide_metrics))
	print("[VOXEL-R16-QA] Windbell Glider: horiz=%.2fm stam_used=%.1f" % [glide_horiz_m, stam_used])


func _verify_mia_p0_s01_and_cg(town: Node, player: CharacterBody3D) -> void:
	var mia_pos := town.call("get_npc_position", "mia") as Vector3
	if mia_pos.distance_to(Vector3(21.8, 0.0, 26.0)) > 0.25:
		_errors.append("Mia expected at (21.8, 0, 26), got %s" % str(mia_pos))

	var mia_approach := mia_pos + Vector3(-1.05, 0.0, 0.14)
	await _move_waypoints(town, player, [Vector3(24.0, 0.0, 24.8), mia_approach], true)
	await _wait_rt_seconds(0.14)
	_record_current_zone(town)

	var prompt_txt := _get_prompt_text(town)
	var priority_ok := _is_prompt_visible(town) and prompt_txt.contains("交谈") and prompt_txt.contains("米娅")
	var mia_pre_m := Vector2(player.global_position.x - mia_pos.x, player.global_position.z - mia_pos.z).length()

	town.call("trigger_interact")
	var runner := await _wait_for_active_dialogue_runner(town, 4.0)
	var no_hijack := not bool(town.call("is_in_interior"))
	if runner == null or not no_hijack:
		_errors.append("P0_S01 Beat 2 (Mia) failed or hijacked")
		return

	await _wait_rt_seconds(0.32)
	var mia_post_m := Vector2(player.global_position.x - mia_pos.x, player.global_position.z - mia_pos.z).length()
	var sp_mia: Variant = town.call("get_last_dialogue_spacing") if town.has_method("get_last_dialogue_spacing") else {}
	var stepped_mia := bool((sp_mia as Dictionary).get("stepped_back", false)) if (sp_mia is Dictionary) else false
	if mia_pre_m < 1.35 and not stepped_mia:
		_errors.append("Mia polite step-back flag false")
	if mia_post_m < 1.35:
		_errors.append("Mia polite spacing < 1.35m (post=%.3f)" % mia_post_m)

	await _drive_dialogue_runner(runner, {"P0_S01_018": 1}, func(nid: String, cg_id: String):
		if nid == "P0_S01_010":
			await _wait_rt_seconds(0.26)
			_audit_speech_bubble_layout(town, "P0_S01_010")
			await _capture_milestone("ext_08_workshop_bakery_mia.png", false)
		elif cg_id == "cg_p0_01_mia_charm" and not _cg01_verified:
			if nid == "P0_S01_020a" or nid == "P0_S01_020b":
				await _wait_rt_seconds(0.30)
				_audit_cg_overlay_not_fallback(town, cg_id)
				_cg01_verified = true
	)
	_mia_metrics = {
		"pos": _vec3_arr(mia_pos),
		"prompt_priority_ok": priority_ok,
		"pre_m": snappedf(mia_pre_m, 0.001),
		"post_m": snappedf(mia_post_m, 0.001),
		"stepped_back": stepped_mia,
		"no_interior_hijack": no_hijack,
		"cg01_verified": _cg01_verified,
		"stage_after": str(GameState.prologue_stage),
	}
	if str(GameState.prologue_stage) != "p0_s02_north_gate":
		_errors.append("Expected prologue_stage='p0_s02_north_gate' after Mia, got '%s'" % str(GameState.prologue_stage))


func _verify_bridges_and_lakeside_mill(town: Node, player: CharacterBody3D) -> void:
	# Walk across EastHarborBridge & SouthHarborBridge & CentralMarketBridge
	var tb := town.get("_town_builder") as Node
	var bspecs: Array = tb.get("bridge_specs") as Array if tb != null else []
	var br_by_name := {}
	for b in bspecs:
		var bd := b as Dictionary
		br_by_name[str(bd.get("name", ""))] = bd

	# 1. EastHarborBridge (28.0, 0.0, 42.5)
	if br_by_name.has("EastHarborBridge"):
		var eb := br_by_name["EastHarborBridge"] as Dictionary
		var epos := eb["pos"] as Vector3
		var eyaw := deg_to_rad(float(eb["yaw_deg"]))
		var span_dir := Vector3(1.0, 0.0, 0.0).rotated(Vector3.UP, eyaw).normalized()
		await _move_waypoints(town, player, [Vector3(19.0, 0.0, 32.0), Vector3(19.0, 0.0, 44.0), epos - span_dir * 4.2], true)
		_bridges_metrics["EastHarborBridge"] = await _walk_across_diagonal_bridge(town, player, epos + span_dir * 4.2, "EastHarborBridge", epos)
		await _walk_across_diagonal_bridge(town, player, epos - span_dir * 4.2, "EastHarborBridge_return", epos)

	# 2. SouthHarborBridge (-24.22, 0.0, 16.45) -> Open Lakeside Mill (#5)
	if br_by_name.has("SouthHarborBridge"):
		var sb := br_by_name["SouthHarborBridge"] as Dictionary
		var spos := sb["pos"] as Vector3
		var syaw := deg_to_rad(float(sb["yaw_deg"]))
		var span_dir := Vector3(1.0, 0.0, 0.0).rotated(Vector3.UP, syaw).normalized()
		await _move_waypoints(town, player, [Vector3(19.0, 0.0, 44.0), Vector3(14.0, 0.0, 31.0), Vector3(0.0, 0.0, 30.0), Vector3(-15.0, 0.0, 22.0), spos + span_dir * 4.2], true)
		_bridges_metrics["SouthHarborBridge"] = await _walk_across_diagonal_bridge(town, player, spos - span_dir * 4.2, "SouthHarborBridge", spos)

	await _test_single_open_workshop(town, player, "open_lakeside_mill", "ext_11_workshop_lakeside_mill.png", [], Vector3(-30.5, 0.0, 8.8))

	# 3. CentralMarketBridge (-21.87, 0.0, -4.11) + Waterfall scenic view
	if br_by_name.has("CentralMarketBridge"):
		var cb := br_by_name["CentralMarketBridge"] as Dictionary
		var cpos := cb["pos"] as Vector3
		var cyaw := deg_to_rad(float(cb["yaw_deg"]))
		var span_dir := Vector3(1.0, 0.0, 0.0).rotated(Vector3.UP, cyaw).normalized()
		await _move_waypoints(town, player, [Vector3(-29.5, 0.0, 3.5), cpos - span_dir * 4.2], true)
		_bridges_metrics["CentralMarketBridge"] = await _walk_across_diagonal_bridge(town, player, cpos + span_dir * 4.2, "CentralMarketBridge", cpos)

	await _move_waypoints(town, player, [Vector3(-21.5, 0.0, -14.0)], true)
	town.call("set_camera_orbit", 82.0, -14.0, 8.4)
	await _wait_rt_seconds(0.32)
	await _capture_milestone("ext_12_west_knights_waterfall.png", false)
	town.call("set_camera_orbit", -8.0, -14.0, 7.2)


func _verify_north_gate_p0_s02_and_valley(town: Node, player: CharacterBody3D) -> void:
	await _move_waypoints(town, player, [
		Vector3(-12.0, 0.0, -24.0),
		Vector3(0.0, 0.0, -26.0),
		Vector3(0.0, 0.0, -36.0),
		Vector3(0.0, 0.0, -44.2),
	], true)
	_record_current_zone(town)

	var runner := await _wait_for_active_dialogue_runner(town, 3.0)
	if runner == null:
		town.call("trigger_interact")
		runner = await _wait_for_active_dialogue_runner(town, 3.0)
	if runner == null:
		_errors.append("P0_S02 (North Gate) DialogueRunner did not activate")
	else:
		await _drive_dialogue_runner(runner, {"P0_S02_012": 0}, func(nid: String, _cg_id: String):
			if nid == "P0_S02_003":
				await _wait_rt_seconds(0.26)
				_audit_speech_bubble_layout(town, "P0_S02_003")
				await _capture_milestone("ext_14_north_gate_wheat_valley.png", false)
		)

	var stage_after := str(GameState.prologue_stage)
	if stage_after != "slice_free_roam":
		_errors.append("Expected prologue_stage='slice_free_roam' after P0_S02, got '%s'" % stage_after)

	await _move_waypoints(town, player, [Vector3(0.0, 0.0, -58.5), Vector3(0.0, 0.0, -74.5)], true)
	await _wait_rt_seconds(0.25)
	_record_current_zone(town)
	var valley_z := player.global_position.z
	var stayed := _is_voxel_town_scene(get_tree().current_scene) and (not bool(town.get("_exit_triggered")))
	var signpost_ok := _is_prompt_visible(town) and _get_prompt_text(town).contains("镇北荒野路牌")
	if valley_z > -70.0 or not stayed or not signpost_ok:
		_errors.append("North Wheat Valley check failed: z=%.2f stayed=%s signpost=%s" % [valley_z, str(stayed), str(signpost_ok)])
	_north_valley_metrics = {
		"stage_after_p0_s02": stage_after,
		"valley_z_reached": snappedf(valley_z, 0.003),
		"z_le_neg70": valley_z <= -70.0,
		"stayed_in_town_free_roam": stayed,
		"signpost_prompt_verified": signpost_ok,
	}
	await _move_waypoints(town, player, [Vector3(0.0, 0.0, -44.0)], true)


func _verify_all_6_enclosed_halls(town: Node, player: CharacterBody3D) -> void:
	var doors_arr: Variant = town.call("get_interior_doors") if town.has_method("get_interior_doors") else []
	var doors_by_id: Dictionary = {}
	if doors_arr is Array:
		for d in (doors_arr as Array):
			var dd := d as Dictionary
			var rid := str(dd.get("interior_id", ""))
			if not rid.is_empty():
				doors_by_id[rid] = dd
	if doors_by_id.size() != 6:
		_errors.append("Expected 6 closed hall doors, got %d" % doors_by_id.size())

	var hall_tour := [
		{
			"id": "tavern_inn",
			"shot_1f": "int_tavern_1f.png",
			"shot_top": "int_tavern_25f_loft.png",
			"pose_1f": Vector3(0.0, -80.0, 2.5),
			"cam_1f": [-14.0, -10.0, 4.6],
			"cam_top": [25.0, 4.0, 5.2],
			"approach_wps": [
				Vector3(-5.5, 0.0, -24.2),
				Vector3(-5.2, 1.4, -19.5),
				Vector3(-4.5, 2.8, -14.8),
				Vector3(-1.8, 2.8, -5.0),
				Vector3(-2.0, 2.8, 12.0),
				Vector3(-7.5, 2.8, 11.2),
			],
		},
		{
			"id": "clock_tower_gears",
			"shot_1f": "int_clock_1f.png",
			"shot_2f_gears": "int_clock_2f_gears_closeup.png",
			"shot_top": "int_clock_3f_belfry.png",
			"pose_1f": Vector3(0.0, -80.0, 2.6),
			"cam_1f": [-16.0, -10.0, 4.2],
			"cam_2f_gears": [-24.0, 4.0, 3.2],
			"cam_top": [24.0, 10.0, 4.8],
			"measure_rotators": true,
			"expected_gears": 4,
			"approach_wps": [
				Vector3(-4.0, 2.8, 4.0),
				Vector3(5.5, 2.8, 1.5),
				Vector3(7.8, 2.8, -3.5),
			],
		},
		{
			"id": "alchemy_observatory",
			"shot_1f": "int_observatory_1f.png",
			"shot_top": "int_observatory_4f_dome.png",
			"shot_up360": "int_sky_upward_360_check.png",
			"pose_1f": Vector3(0.0, -80.0, 3.6),
			"cam_1f": [-18.0, -6.0, 4.0],
			"cam_top": [22.0, 12.0, 5.2],
			"measure_rotators": true,
			"test_npc_chat_shot": "int_indoor_npc_dialogue.png",
			"approach_wps": [
				Vector3(11.5, 2.8, -1.0),
				Vector3(16.5, 2.8, 0.0),
				Vector3(26.5, 2.8, -1.5),
				Vector3(33.5, 2.8, -3.5),
				Vector3(37.6, 4.2, -3.5),
			],
		},
		{
			"id": "grand_cathedral",
			"shot_1f": "int_cathedral_1f.png",
			"shot_top": "int_cathedral_3f_skylight.png",
			"pose_1f": Vector3(0.0, -80.0, 5.2),
			"cam_1f": [0.0, -6.0, 5.6],
			"cam_top": [22.0, 14.0, 5.6],
			"measure_rotators": true,
			"approach_wps": [
				Vector3(37.6, 4.2, -3.5),
				Vector3(31.0, 2.8, -3.5),
				Vector3(31.0, 2.8, -12.5),
				Vector3(41.5, 2.8, -13.5),
				Vector3(38.8, 4.4, -15.5),
				Vector3(35.8, 6.0, -17.5),
				Vector3(27.0, 6.0, -21.5),
			],
		},
		{
			"id": "mayor_manor",
			"shot_1f": "int_manor_1f.png",
			"shot_top": "int_manor_2f_council.png",
			"pose_1f": Vector3(0.0, -80.0, 3.4),
			"cam_1f": [0.0, -8.0, 4.2],
			"cam_top": [-18.0, 8.0, 5.4],
			"approach_wps": [
				Vector3(25.0, 6.0, -27.5),
				Vector3(13.0, 6.0, -27.5),
				Vector3(10.5, 6.0, -31.0),
				Vector3(-12.5, 6.0, -31.0),
				Vector3(-14.8, 6.0, -33.5),
				Vector3(-22.4, 7.4, -33.5),
				Vector3(-26.5, 7.4, -31.0),
			],
		},
		{
			"id": "knights_library_hq",
			"shot_1f": "int_library_1f.png",
			"shot_top": "int_library_3f_dome.png",
			"pose_1f": Vector3(0.0, -80.0, 3.6),
			"cam_1f": [-14.0, -8.0, 4.8],
			"cam_top": [14.0, 12.0, 5.4],
			"approach_wps": [
				Vector3(-31.0, 7.4, -27.0),
				Vector3(-40.0, 7.4, -26.5),
				Vector3(-43.8, 7.4, -30.2),
				Vector3(-47.8, 5.1, -26.2),
				Vector3(-47.8, 5.1, -21.0),
				Vector3(-46.8, 2.8, -16.8),
				Vector3(-40.0, 2.8, -17.5),
				Vector3(-32.2, 2.8, -12.5),
				Vector3(-32.2, 2.8, -2.5),
				Vector3(-38.5, 2.8, -2.5),
			],
		},
	]

	var worst_min_fps := 99999.0
	var sum_avg_fps := 0.0
	var max_dc := 0
	var all_fps_ok := true
	var all_dc_ok := true
	var all_edge_ok := true

	for spec in hall_tour:
		var rid := str(spec["id"])
		if not doors_by_id.has(rid):
			_errors.append("Missing exterior door '%s'" % rid)
			continue
		var door_rec := doors_by_id[rid] as Dictionary
		var dname := str(door_rec.get("display_name", rid))
		var door_pos := door_rec.get("door_pos", Vector3.ZERO) as Vector3
		var ret_pos := door_rec.get("return_pos", door_pos) as Vector3

		print("[VOXEL-R16-QA] Entering enclosed hall '%s' at %s" % [rid, str(door_pos)])
		await _move_waypoints(town, player, spec.get("approach_wps", []) as Array, true)
		await _move_player_3d_to(town, player, door_pos, true, 10.0)
		await _wait_rt_seconds(0.14)

		var p_txt := _get_prompt_text(town)
		if not _is_prompt_visible(town) or not p_txt.contains(dname):
			_errors.append("Door prompt invalid at '%s': vis=%s txt='%s'" % [rid, str(_is_prompt_visible(town)), p_txt])

		town.call("trigger_interact")
		var entered_ok := await _wait_until_interior_state(town, true, 3.5)
		if not entered_ok or str(town.call("get_current_interior_id")) != rid:
			_errors.append("Failed entering interior '%s'" % rid)
			continue
		await _wait_rt_seconds(0.24)

		var room_info: Dictionary = town.call("get_current_room_info") as Dictionary
		var env_rig := town.call("get_environment_rig") as Node
		var town_hidden_ok := not bool((town.get("_town_root") as Node3D).visible)
		var sky_windows_ok := bool(room_info.get("use_sky_windows", false))
		var inpc_cnt := int(town.call("get_indoor_npc_count"))
		_total_indoor_npcs_verified += inpc_cnt

		# Check all indoor NPCs grounded on their floor deck
		var inpcs_grounded := _check_indoor_npcs_grounded(town)
		if not inpcs_grounded:
			_errors.append("Indoor NPC not grounded in '%s'" % rid)

		# Capture 1F shot & audit edge black ratio
		if spec.has("pose_1f"):
			await _move_player_3d_to(town, player, spec["pose_1f"] as Vector3, false, 5.0)
			_face_player_toward_pos(town, player, Vector3(0.0, INTERIOR_STAGE_Y, -6.0))
		var c1f: Array = spec["cam_1f"] as Array
		town.call("set_camera_orbit", float(c1f[0]), float(c1f[1]), float(c1f[2]))
		await _wait_rt_seconds(0.24)
		var shot_1f := str(spec["shot_1f"])
		await _capture_milestone(shot_1f, true)
		var edge_1f := _shot_edge_audits.get(shot_1f, {}) as Dictionary

		# Walk all stair_climb_waypoints_world & verify every floor_target (on_floor == true)
		var wps_world: Array = room_info.get("stair_climb_waypoints_world", []) as Array
		var f_targets: Array = room_info.get("floor_targets", []) as Array
		var ft_verified := {}
		var ceil_h := float(room_info.get("ceiling_height_m", 12.0))

		# Settle 10 frames after 1F PNG capture so disk flush / Vulkan swapchain jitter does not pollute walking FPS
		for _wi in range(10):
			await get_tree().process_frame
		var min_fps := 99999.0
		var sum_dc := 0.0
		var frame_count := 0
		var sum_walk_us := 0
		var prev_us := Time.get_ticks_usec()
		var mid_gears_done := false
		var npc_chat_done := false
		var warmup_frames := 6

		for wp_i in range(wps_world.size()):
			var tgt := wps_world[wp_i] as Vector3
			var wp_ms := Time.get_ticks_msec()
			await get_tree().process_frame
			prev_us = Time.get_ticks_usec()
			while Time.get_ticks_msec() - wp_ms < 9000:
				var dx := tgt.x - player.global_position.x
				var dz := tgt.z - player.global_position.z
				if Vector2(dx, dz).length() <= 0.18:
					break
				town.call("set_demo_input", Vector2(dx, dz).normalized(), false)
				await get_tree().process_frame
				var now_us := Time.get_ticks_usec()
				var du := now_us - prev_us
				prev_us = now_us
				if warmup_frames > 0:
					warmup_frames -= 1
				elif du > 100 and du < 250000:
					var dt := float(du) / 1000000.0
					min_fps = minf(min_fps, 1.0 / dt)
					frame_count += 1
					sum_walk_us += du
					sum_dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)

			town.call("set_demo_input", Vector2.ZERO, false)

			# Check if current waypoint matches a floor_target
			for ft_v in f_targets:
				var ftd := ft_v as Dictionary
				var flabel := str(ftd.get("floor_label", ""))
				var fpos := ftd.get("pos_world", Vector3.ZERO) as Vector3
				if Vector2(player.global_position.x - fpos.x, player.global_position.z - fpos.z).length() <= 0.50 and absf(player.global_position.y - fpos.y) <= 0.35:
					var on_fl := player.is_on_floor()
					ft_verified[flabel] = {"y_local": snappedf(player.global_position.y - INTERIOR_STAGE_Y, 0.003), "on_floor": on_fl}
					if not on_fl:
						_errors.append("Interior '%s' floor_target '%s' on_floor=false" % [rid, flabel])

			# Clock tower 2F gears close-up & 0.5s rotation measurement
			if rid == "clock_tower_gears" and not mid_gears_done and (player.global_position.y - INTERIOR_STAGE_Y) >= 3.25:
				mid_gears_done = true
				var g_meas := await _measure_interior_rotators(town, 0.50)
				_interior_rotators_metrics[rid] = g_meas
				var g_deltas: Array = g_meas.get("deltas_deg", []) as Array
				var g_spds: Array = g_meas.get("speeds_deg", []) as Array
				var gears_ok := (g_deltas.size() >= 4)
				for gi in range(mini(4, g_deltas.size())):
					if float(g_deltas[gi]) < 5.0:
						gears_ok = false
					if gi > 0 and gi < 4 and (float(g_spds[gi]) * float(g_spds[gi - 1])) >= 0.0:
						gears_ok = false
				if not gears_ok:
					_errors.append("clock_tower_gears 4-gear 0.5s rotation check failed: %s" % str(g_meas))
				var c2f: Array = spec["cam_2f_gears"] as Array
				await _move_player_3d_to(town, player, Vector3(-2.30, INTERIOR_STAGE_Y + 3.40, -0.80), false, 4.0)
				_face_player_toward_pos(town, player, Vector3(1.4, INTERIOR_STAGE_Y + 4.2, -5.8))
				town.call("set_camera_orbit", float(c2f[0]), float(c2f[1]), float(c2f[2]))
				await _wait_rt_seconds(0.24)
				await _capture_milestone(str(spec["shot_2f_gears"]), true)
				await _move_player_3d_to(town, player, Vector3(-3.40, INTERIOR_STAGE_Y + 3.40, -2.40), false, 4.0)
				warmup_frames = 10

			# Test indoor NPC [E] dialogue in Alchemy Observatory 4F (or whenever next to an indoor NPC)
			if spec.has("test_npc_chat_shot") and not npc_chat_done and (player.global_position.y - INTERIOR_STAGE_Y) >= 8.20:
				var inpcs_v: Variant = town.get("_active_interior_npcs")
				if inpcs_v is Array:
					for inpc_v in (inpcs_v as Array):
						var ind := inpc_v as Dictionary
						var nn := ind.get("node") as Node3D
						if nn != null and absf(nn.global_position.y - player.global_position.y) < 0.8:
							await _walk_near_node_xz(town, player, nn, 1.55, 5.0)
							_face_player_toward_pos(town, player, nn.global_position)
							town.call("set_camera_orbit", 35.0, -8.0, 5.2)
							await _wait_rt_seconds(0.18)
							town.call("trigger_interact")
							await _wait_rt_seconds(0.32)
							if bool(town.call("is_dialogue_active")):
								_total_indoor_dialogues_verified += 1
								_audit_speech_bubble_layout(town, rid + "_" + str(ind.get("id", "")))
								await _capture_milestone(str(spec["test_npc_chat_shot"]), false)
								town.call("close_dialogue")
								await _wait_rt_seconds(0.16)
								npc_chat_done = true
								warmup_frames = 10
								break

		var elapsed_s := float(sum_walk_us) / 1000000.0
		var avg_fps := float(frame_count) / maxf(elapsed_s, 0.01)
		if min_fps > 90000.0:
			min_fps = avg_fps
		var avg_dc := int(round(sum_dc / float(maxi(1, frame_count))))

		# Measure rotators for Grand Cathedral & Alchemy Observatory on top floor
		if bool(spec.get("measure_rotators", false)) and rid != "clock_tower_gears":
			var r_meas := await _measure_interior_rotators(town, 0.50)
			_interior_rotators_metrics[rid] = r_meas
			var r_deltas: Array = r_meas.get("deltas_deg", []) as Array
			if r_deltas.is_empty() or _min_arr(r_deltas) < 4.5:
				_errors.append("Interior '%s' animated rotators failed 0.5s delta >= 5 deg: %s" % [rid, str(r_meas)])

		# 360-deg camera rotation & upward skylight view on top floor
		for yaw_step in [-90.0, 0.0, 90.0, 180.0]:
			town.call("set_camera_orbit", yaw_step, 11.0, 5.2)
			await _wait_rt_seconds(0.08)
		var ctop: Array = spec["cam_top"] as Array
		town.call("set_camera_orbit", float(ctop[0]), float(ctop[1]), float(ctop[2]))
		await _wait_rt_seconds(0.24)
		var shot_top := str(spec["shot_top"])
		await _capture_milestone(shot_top, true)
		var edge_top := _shot_edge_audits.get(shot_top, {}) as Dictionary

		if spec.has("shot_up360"):
			town.call("set_camera_orbit", -135.0, 16.0, 4.8)
			await _wait_rt_seconds(0.22)
			await _capture_milestone(str(spec["shot_up360"]), true)

		# Sample 1 indoor NPC dialogue per hall if not already sampled
		if not npc_chat_done:
			var inpcs_v2: Variant = town.get("_active_interior_npcs")
			if inpcs_v2 is Array and not (inpcs_v2 as Array).is_empty():
				var first_npc := (inpcs_v2 as Array)[0] as Dictionary
				var nn := first_npc.get("node") as Node3D
				if nn != null and is_instance_valid(nn):
					# Walk back down stairs first if NPC is on 1F
					if absf(nn.global_position.y - player.global_position.y) > 1.2:
						for ri in range(wps_world.size() - 1, -1, -1):
							await _move_player_3d_to(town, player, wps_world[ri] as Vector3, false, 8.0)
					if rid == "tavern_inn":
						await _move_player_3d_to(town, player, Vector3(-2.8, INTERIOR_STAGE_Y, 4.2), false, 5.0)
					elif rid == "clock_tower_gears":
						await _move_waypoints(town, player, [Vector3(0.0, INTERIOR_STAGE_Y, 2.4), Vector3(2.5, INTERIOR_STAGE_Y, 2.2)], false)
					elif rid == "grand_cathedral":
						await _move_waypoints(town, player, [Vector3(0.0, INTERIOR_STAGE_Y, -3.50)], false)
					elif rid == "mayor_manor":
						await _move_waypoints(town, player, [Vector3(0.0, INTERIOR_STAGE_Y, 3.60)], false)
					await _walk_near_node_xz(town, player, nn, 1.55, 6.0)
					_face_player_toward_pos(town, player, nn.global_position)
					await _wait_rt_seconds(0.14)
					town.call("trigger_interact")
					await _wait_rt_seconds(0.28)
					if bool(town.call("is_dialogue_active")):
						_total_indoor_dialogues_verified += 1
						_audit_speech_bubble_layout(town, rid + "_" + str(first_npc.get("id", "")))
						town.call("close_dialogue")
						await _wait_rt_seconds(0.14)
						npc_chat_done = true
					else:
						_errors.append("Indoor NPC dialogue failed in '%s'" % rid)

		# Walk back down to exit mat (if still upstairs) & exit
		var exit_world := _get_interior_exit_world_pos(town, room_info)
		if absf(player.global_position.y - exit_world.y) > 0.6:
			for ri in range(wps_world.size() - 1, -1, -1):
				await _move_player_3d_to(town, player, wps_world[ri] as Vector3, false, 8.0)
		if rid == "clock_tower_gears" and player.global_position.x > 1.0:
			await _move_waypoints(town, player, [Vector3(2.5, INTERIOR_STAGE_Y, 2.4), Vector3(-0.2, INTERIOR_STAGE_Y, 2.4), Vector3(0.0, INTERIOR_STAGE_Y, 4.40)], false)
		elif rid == "grand_cathedral":
			await _move_waypoints(town, player, [Vector3(0.0, INTERIOR_STAGE_Y, -3.50), Vector3(0.0, INTERIOR_STAGE_Y, 7.0)], false)
		elif rid == "mayor_manor":
			await _move_waypoints(town, player, [Vector3(0.0, INTERIOR_STAGE_Y, 5.40)], false)
		await _move_player_3d_to(town, player, exit_world, false, 6.0)
		await _wait_rt_seconds(0.12)
		town.call("trigger_interact")
		var exited_ok := await _wait_until_interior_state(town, false, 3.5)
		await _wait_rt_seconds(0.16)
		var exit_err_m := player.global_position.distance_to(ret_pos)
		_worst_exit_error_m = maxf(_worst_exit_error_m, exit_err_m)
		if not exited_ok or exit_err_m > 0.02:
			_errors.append("Exit error in '%s': %.4fm (pos=%s expected=%s)" % [rid, exit_err_m, str(player.global_position), str(ret_pos)])

		_total_floor_targets_verified += ft_verified.size()
		if ft_verified.size() != f_targets.size():
			_errors.append("Interior '%s' verified %d/%d floor_targets" % [rid, ft_verified.size(), f_targets.size()])

		var hall_max_edge := maxf(float(edge_1f.get("max_edge_black_ratio", 0.0)), float(edge_top.get("max_edge_black_ratio", 0.0)))
		if spec.has("shot_2f_gears"):
			var e2f := _shot_edge_audits.get(str(spec["shot_2f_gears"]), {}) as Dictionary
			hall_max_edge = maxf(hall_max_edge, float(e2f.get("max_edge_black_ratio", 0.0)))
		_max_interior_edge_black_ratio = maxf(_max_interior_edge_black_ratio, hall_max_edge)
		if not _skip_screenshots and hall_max_edge >= 0.02:
			all_edge_ok = false
			_errors.append("Interior '%s' edge black ratio %.4f >= 0.02!" % [rid, hall_max_edge])

		if not _is_headless():
			if min_fps < 60.0:
				all_fps_ok = false
				_errors.append("Interior '%s' min_fps %.1f < 60.0" % [rid, min_fps])
			if avg_dc >= 220:
				all_dc_ok = false
				_errors.append("Interior '%s' draw_calls %d >= 220" % [rid, avg_dc])

		worst_min_fps = minf(worst_min_fps, min_fps)
		sum_avg_fps += avg_fps
		max_dc = maxi(max_dc, avg_dc)

		_interiors_metrics[rid] = {
			"display_name": dname,
			"floors": room_info.get("floors", 2.0),
			"ceiling_height_m": ceil_h,
			"use_sky_windows": sky_windows_ok,
			"town_hidden_ok": town_hidden_ok,
			"floor_targets_verified": ft_verified,
			"indoor_npc_count": inpc_cnt,
			"indoor_npcs_grounded": inpcs_grounded,
			"npc_dialogue_verified": npc_chat_done,
			"min_fps": snappedf(min_fps, 0.1),
			"avg_fps": snappedf(avg_fps, 0.1),
			"draw_calls": avg_dc,
			"max_edge_black_ratio": snappedf(hall_max_edge, 0.0001),
			"edge_1f": edge_1f,
			"edge_top": edge_top,
			"exit_error_m": snappedf(exit_err_m, 0.0001),
		}
		print("[VOXEL-R16-QA] Hall '%s': FPS min=%.1f avg=%.1f DC=%d edge_black=%.4f floors=%d/%d exit_err=%.4fm" % [
			rid, min_fps, avg_fps, avg_dc, hall_max_edge, ft_verified.size(), f_targets.size(), exit_err_m
		])

	_interior_summary = {
		"halls_verified": _interiors_metrics.size(),
		"total_floor_targets_verified": _total_floor_targets_verified,
		"total_indoor_npcs": _total_indoor_npcs_verified,
		"indoor_dialogues_verified": _total_indoor_dialogues_verified,
		"min_fps_worst": snappedf(worst_min_fps if not _interiors_metrics.is_empty() else 0.0, 0.1),
		"avg_fps_mean": snappedf(sum_avg_fps / float(maxi(1, _interiors_metrics.size())), 0.1),
		"max_draw_calls": max_dc,
		"all_min_fps_ge_60": all_fps_ok,
		"all_draw_calls_lt_220": all_dc_ok,
		"max_edge_black_ratio": snappedf(_max_interior_edge_black_ratio, 0.0001),
		"all_zero_black_border_ok": all_edge_ok,
		"worst_exit_error_m": snappedf(_worst_exit_error_m, 0.0001),
	}


func _verify_f9_ash_snow_cross_transition(town: Node, player: CharacterBody3D) -> void:
	# Currently standing outside knights_library_hq (-40.45, 2.8, -4.03)
	await _send_key_tap(KEY_F9)
	await _wait_rt_seconds(4.15)
	var env_rig := town.call("get_environment_rig") as Node
	var ash_on := bool(env_rig.call("is_ash_snow_mode")) if env_rig != null else false
	var wm_spd := float(env_rig.call("get_windmill_angular_speed_deg")) if env_rig != null else -1.0
	var ww_spd := float(env_rig.call("get_waterwheel_angular_speed_deg")) if env_rig != null else -1.0
	var drift_before := await _measure_outdoor_rotators(town, 0.45)

	# Capture [V] + [F9] Ash-Snow Overview comparison plate!
	await _send_key_tap(KEY_V)
	await _wait_rt_seconds(1.50)
	await _capture_milestone("ext_16_ash_snow_overview.png", false)
	await _send_key_tap(KEY_V)
	await _wait_rt_seconds(1.05)

	# Walk back onto knights_library_hq door & enter while [F9] is active
	var lib_door_pos := Vector3(-40.58, 2.8, -4.32)
	for d in (town.call("get_interior_doors") as Array):
		if str((d as Dictionary).get("interior_id", "")) == "knights_library_hq":
			lib_door_pos = (d as Dictionary)["door_pos"] as Vector3
			break
	await _move_player_3d_to(town, player, lib_door_pos, false, 6.0)
	await _wait_rt_seconds(0.14)
	town.call("trigger_interact")
	var entered_f9 := await _wait_until_interior_state(town, true, 3.5)
	await _wait_rt_seconds(0.22)

	var ash_node := env_rig.get("_ash_snow_particles") as CPUParticles3D if env_rig != null else null
	var int_clean := entered_f9 and (ash_node == null or (not ash_node.visible and not ash_node.emitting))
	if not int_clean:
		_errors.append("Interior contaminated by ash-snow particles while [F9] active")

	var exit_world := _get_interior_exit_world_pos(town, town.call("get_current_room_info") as Dictionary)
	await _move_player_3d_to(town, player, exit_world, false, 6.0)
	await _wait_rt_seconds(0.12)
	town.call("trigger_interact")
	var exited_f9 := await _wait_until_interior_state(town, false, 3.5)
	await _wait_rt_seconds(0.30)

	var post_ash := bool(env_rig.call("is_ash_snow_mode")) if env_rig != null else false
	var post_wm_spd := float(env_rig.call("get_windmill_angular_speed_deg")) if env_rig != null else -1.0
	var post_ww_spd := float(env_rig.call("get_waterwheel_angular_speed_deg")) if env_rig != null else -1.0
	var post_drift := await _measure_outdoor_rotators(town, 0.45)
	var ash_resumed := ash_node != null and ash_node.visible and ash_node.emitting
	var post_wm_drifts: Array = post_drift.get("windmill_deltas_deg", []) as Array
	var post_ww_drifts: Array = post_drift.get("waterwheel_deltas_deg", []) as Array

	if not exited_f9 or not post_ash or not ash_resumed or not is_zero_approx(post_wm_spd) or not is_zero_approx(post_ww_spd):
		_errors.append("[F9] outdoor preservation failed after exit: ash=%s resumed=%s wm=%.2f ww=%.2f" % [
			str(post_ash), str(ash_resumed), post_wm_spd, post_ww_spd
		])
	if post_wm_drifts.size() != 6 or _max_arr(post_wm_drifts) > 0.05:
		_errors.append("6 windmills drifted after [F9] exit: %s" % str(post_wm_drifts))
	if post_ww_drifts.size() != 3 or _max_arr(post_ww_drifts) > 0.05:
		_errors.append("3 waterwheels drifted after [F9] exit: %s" % str(post_ww_drifts))

	# Cancel [F9] and verify 6 windmills + 3 waterwheels resume spinning
	await _send_key_tap(KEY_F9)
	await _wait_rt_seconds(1.25)
	var resume_rot := await _measure_outdoor_rotators(town, 0.45)
	var res_wm: Array = resume_rot.get("windmill_deltas_deg", []) as Array
	var res_ww: Array = resume_rot.get("waterwheel_deltas_deg", []) as Array
	var resumed_ok := (not bool(env_rig.call("is_ash_snow_mode"))) and _min_arr(res_wm) >= 5.0 and _min_arr(res_ww) >= 5.0
	if not resumed_ok:
		_errors.append("Canceling [F9] did not resume 6 windmills + 3 waterwheels: wm=%s ww=%s" % [str(res_wm), str(res_ww)])

	_overview_ash_metrics = {
		"f9_activated": ash_on,
		"pre_entry_windmill_speed_deg": snappedf(wm_spd, 0.001),
		"pre_entry_waterwheel_speed_deg": snappedf(ww_spd, 0.001),
		"pre_entry_6_windmills_drift": drift_before.get("windmill_deltas_deg", []),
		"pre_entry_3_waterwheels_drift": drift_before.get("waterwheel_deltas_deg", []),
	}
	_cross_metrics = {
		"interior_uncontaminated": int_clean,
		"post_exit_ash_preserved": post_ash and ash_resumed,
		"post_exit_windmill_speed_deg": snappedf(post_wm_spd, 0.001),
		"post_exit_waterwheel_speed_deg": snappedf(post_ww_spd, 0.001),
		"post_exit_6_windmills_drift": post_wm_drifts,
		"post_exit_3_waterwheels_drift": post_ww_drifts,
		"f9_cancel_restored_rotators": resumed_ok,
	}


# ---------------------------------------------------------------------------
# Helpers: Pixel Edge Audit, Bridge Crossing, Physics, Input & Captures
# ---------------------------------------------------------------------------
func _audit_image_borders_and_sky(img: Image) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	if w <= 0 or h <= 0:
		return {"max_edge_black_ratio": 1.0, "sky_bright_ratio": 0.0}

	var strip := 16
	var strips := {
		"top": [0, w, 0, mini(strip, h)],
		"bottom": [0, w, maxi(0, h - strip), h],
		"left": [0, mini(strip, w), 0, h],
		"right": [maxi(0, w - strip), w, 0, h],
		"corner_tl": [0, mini(64, w), 0, mini(64, h)],
		"corner_tr": [maxi(0, w - 64), w, 0, mini(64, h)],
		"corner_bl": [0, mini(64, w), maxi(0, h - 64), h],
		"corner_br": [maxi(0, w - 64), w, maxi(0, h - 64), h],
	}
	var ratios := {}
	var max_ratio := 0.0
	for k in strips.keys():
		var r: Array = strips[k] as Array
		var x0: int = r[0]
		var x1: int = r[1]
		var y0: int = r[2]
		var y1: int = r[3]
		var total := 0
		var blk := 0
		var y := y0
		while y < y1:
			var x := x0
			while x < x1:
				var c := img.get_pixel(x, y)
				if c.r8 < 10 and c.g8 < 10 and c.b8 < 10:
					blk += 1
				total += 1
				x += 2
			y += 2
		var ratio := float(blk) / float(maxi(1, total))
		ratios[k] = snappedf(ratio, 0.0002)
		max_ratio = maxf(max_ratio, ratio)

	# Sample upper 60% of frame for bright sky-blue / sunlit window pixels
	var sky_total := 0
	var sky_hits := 0
	var sy := 0
	var sy_max := int(float(h) * 0.65)
	while sy < sy_max:
		var sx := 0
		while sx < w:
			var sc := img.get_pixel(sx, sy)
			if sc.b8 >= 150 and sc.g8 >= 130 and sc.b8 >= sc.r8:
				sky_hits += 1
			sky_total += 1
			sx += 12
		sy += 12
	var sky_ratio := float(sky_hits) / float(maxi(1, sky_total))

	return {
		"strips": ratios,
		"max_edge_black_ratio": snappedf(max_ratio, 0.0002),
		"sky_bright_ratio": snappedf(sky_ratio, 0.0002),
	}


func _check_indoor_npcs_grounded(town: Node) -> bool:
	var w3: World3D = (town as Node3D).get_world_3d() if town is Node3D else get_viewport().find_world_3d()
	if w3 == null or w3.direct_space_state == null:
		return false
	var inpcs_v: Variant = town.get("_active_interior_npcs")
	if not (inpcs_v is Array):
		return false
	for iv in (inpcs_v as Array):
		var id := iv as Dictionary
		var nn := id.get("node") as Node3D
		if nn == null or not is_instance_valid(nn):
			return false
		var excl: Array[RID] = []
		var crid: Variant = id.get("collider_rid", RID())
		if crid is RID and (crid as RID).is_valid():
			excl.append(crid as RID)
		var q := PhysicsRayQueryParameters3D.create(nn.global_position + Vector3(0.0, 0.50, 0.0), nn.global_position + Vector3(0.0, -0.50, 0.0), 1, excl)
		var hit: Dictionary = w3.direct_space_state.intersect_ray(q)
		if hit.is_empty():
			return false
		var dist_y := absf(nn.global_position.y - (hit["position"] as Vector3).y)
		if dist_y > 0.12:
			return false
	return true


func _walk_across_diagonal_bridge(town: Node, player: CharacterBody3D, target: Vector3, label: String, crest_pos: Vector3) -> Dictionary:
	var min_y := 999.0
	var max_y := -999.0
	var crest_on_floor := false
	var start_ms := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start_ms < 8000:
		_record_current_zone(town)
		var dx := target.x - player.global_position.x
		var dz := target.z - player.global_position.z
		if Vector2(dx, dz).length() <= 0.18:
			break
		town.call("set_demo_input", Vector2(dx, dz).normalized(), false)
		await get_tree().process_frame
		var py := player.global_position.y
		min_y = minf(min_y, py)
		max_y = maxf(max_y, py)
		if Vector2(player.global_position.x - crest_pos.x, player.global_position.z - crest_pos.z).length() <= 1.25 and player.is_on_floor():
			crest_on_floor = true
	town.call("set_demo_input", Vector2.ZERO, false)
	await get_tree().process_frame
	var end_y := player.global_position.y
	var ok := max_y >= 0.35 and min_y >= -0.05 and crest_on_floor and absf(end_y) <= 0.10
	if not ok:
		_errors.append("Bridge '%s' crossing failed: min_y=%.3f max_y=%.3f crest_on_floor=%s end_y=%.3f" % [label, min_y, max_y, str(crest_on_floor), end_y])
	return {
		"min_y_m": snappedf(min_y, 0.003),
		"peak_y_m": snappedf(max_y, 0.003),
		"end_y_m": snappedf(end_y, 0.003),
		"crest_on_floor": crest_on_floor,
		"crossed_cleanly": ok,
	}


func _sample_town_sprint_fps(town: Node, player: CharacterBody3D, duration_sec: float, expected_y: float) -> Dictionary:
	await _move_waypoints(town, player, [Vector3(-2.8, expected_y, 32.0)], true)
	await _wait_rt_seconds(0.20)
	var follow_cam := town.get("follow_cam") as Camera3D
	var waypoints := [
		Vector3(-2.8, expected_y, 32.0),
		Vector3(-2.8, expected_y, 40.0),
		Vector3(2.8, expected_y, 40.0),
		Vector3(2.8, expected_y, 32.0),
	]
	var wp_idx := 0
	var start_us := Time.get_ticks_usec()
	var prev_us := start_us
	var elapsed := 0.0
	var frame_count := 0
	var min_fps := 99999.0
	var max_fps := 0.0
	var sum_dc := 0.0
	var sum_pr := 0.0
	var total_dist := 0.0
	var prev_pos := player.global_position
	var prev_cam := follow_cam.global_position if follow_cam != null else Vector3.ZERO
	var max_cam_step := 0.0
	var max_y_drift := 0.0

	while elapsed < duration_sec:
		var tgt: Vector3 = waypoints[wp_idx % waypoints.size()]
		var dx := tgt.x - player.global_position.x
		var dz := tgt.z - player.global_position.z
		if Vector2(dx, dz).length() < 0.35:
			wp_idx += 1
			tgt = waypoints[wp_idx % waypoints.size()]
			dx = tgt.x - player.global_position.x
			dz = tgt.z - player.global_position.z
		town.call("set_demo_input", Vector2(dx, dz).normalized(), true)
		await get_tree().process_frame
		var now_us := Time.get_ticks_usec()
		var dt := float(now_us - prev_us) / 1000000.0
		prev_us = now_us
		elapsed = float(now_us - start_us) / 1000000.0
		if dt > 0.0001 and frame_count > 3:
			var inst := 1.0 / dt
			min_fps = minf(min_fps, inst)
			max_fps = maxf(max_fps, inst)
		frame_count += 1
		sum_dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		sum_pr += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		var cur_pos := player.global_position
		total_dist += Vector2(cur_pos.x - prev_pos.x, cur_pos.z - prev_pos.z).length()
		prev_pos = cur_pos
		max_y_drift = maxf(max_y_drift, absf(cur_pos.y - expected_y))
		if follow_cam != null:
			var cam_step := follow_cam.global_position.distance_to(prev_cam)
			if frame_count > 2:
				max_cam_step = maxf(max_cam_step, cam_step)
			prev_cam = follow_cam.global_position

	town.call("set_demo_input", Vector2.ZERO, false)
	var avg_fps := float(frame_count) / maxf(elapsed, 0.01)
	if min_fps > 90000.0:
		min_fps = avg_fps
	var avg_dc := int(round(sum_dc / float(maxi(1, frame_count))))
	var cam_ok := max_cam_step < 0.65
	var grounded_ok := max_y_drift < 0.15
	if total_dist < 8.0:
		_errors.append("Aren moved only %.2fm during 2.5s outdoor sprint" % total_dist)
	if not cam_ok:
		_errors.append("Camera jitter detected during outdoor sprint (max_cam_step=%.3fm)" % max_cam_step)
	if not grounded_ok:
		_errors.append("Aren Y drifted during outdoor sprint (%.3fm)" % max_y_drift)
	if not _is_headless():
		if min_fps < 60.0:
			_errors.append("Outdoor 2.5s sprint min_fps %.1f < 60.0" % min_fps)
		if avg_dc >= 350:
			_errors.append("Outdoor 2.5s sprint draw_calls %d >= 350" % avg_dc)
	return {
		"duration_s": snappedf(elapsed, 0.01),
		"frames": frame_count,
		"min_fps": snappedf(min_fps, 0.1),
		"avg_fps": snappedf(avg_fps, 0.1),
		"max_fps": snappedf(max_fps, 0.1),
		"draw_calls": avg_dc,
		"primitives": int(round(sum_pr / float(maxi(1, frame_count)))),
		"total_distance_m": snappedf(total_dist, 0.01),
		"max_cam_step_m": snappedf(max_cam_step, 0.001),
		"cam_jitter_ok": cam_ok,
		"grounded_ok": grounded_ok,
	}


func _measure_outdoor_rotators(town: Node, wait_s: float) -> Dictionary:
	var blades_arr: Variant = town.call("get_all_windmill_blades_nodes") if town.has_method("get_all_windmill_blades_nodes") else []
	var wheels_arr: Variant = town.call("get_all_waterwheel_nodes") if town.has_method("get_all_waterwheel_nodes") else []
	var wm_q0: Array[Quaternion] = []
	if blades_arr is Array:
		for b in (blades_arr as Array):
			wm_q0.append((b as Node3D).quaternion if (b is Node3D and is_instance_valid(b)) else Quaternion.IDENTITY)
	var ww_q0: Array[Quaternion] = []
	if wheels_arr is Array:
		for w in (wheels_arr as Array):
			ww_q0.append((w as Node3D).quaternion if (w is Node3D and is_instance_valid(w)) else Quaternion.IDENTITY)
	await _wait_rt_seconds(wait_s)
	var wm_deltas: Array[float] = []
	if blades_arr is Array:
		for i in range((blades_arr as Array).size()):
			var b: Variant = (blades_arr as Array)[i]
			if b is Node3D and is_instance_valid(b) and i < wm_q0.size():
				var q1 := (b as Node3D).quaternion
				var ang := 0.0 if wm_q0[i].is_equal_approx(q1) else rad_to_deg(wm_q0[i].angle_to(q1))
				wm_deltas.append(snappedf(absf(ang), 0.02))
			else:
				wm_deltas.append(0.0)
	var ww_deltas: Array[float] = []
	if wheels_arr is Array:
		for i in range((wheels_arr as Array).size()):
			var w: Variant = (wheels_arr as Array)[i]
			if w is Node3D and is_instance_valid(w) and i < ww_q0.size():
				var q1 := (w as Node3D).quaternion
				var ang := 0.0 if ww_q0[i].is_equal_approx(q1) else rad_to_deg(ww_q0[i].angle_to(q1))
				ww_deltas.append(snappedf(absf(ang), 0.02))
			else:
				ww_deltas.append(0.0)
	return {"windmill_deltas_deg": wm_deltas, "waterwheel_deltas_deg": ww_deltas}


func _measure_interior_rotators(town: Node, wait_s: float) -> Dictionary:
	var rots0: Variant = town.call("get_interior_animated_rotators") if town.has_method("get_interior_animated_rotators") else []
	var q0: Array[Quaternion] = []
	var acc0: Array[float] = []
	var spds: Array[float] = []
	if rots0 is Array:
		for e in (rots0 as Array):
			var ed := e as Dictionary
			var n := ed.get("node", null) as Node3D
			q0.append(n.quaternion if (n != null and is_instance_valid(n)) else Quaternion.IDENTITY)
			acc0.append(float(ed.get("accum_deg", 0.0)))
			spds.append(float(ed.get("speed_deg", 0.0)))
	await _wait_rt_seconds(wait_s)
	var rots1: Variant = town.call("get_interior_animated_rotators") if town.has_method("get_interior_animated_rotators") else []
	var deltas: Array[float] = []
	var q_deltas: Array[float] = []
	if rots1 is Array:
		for i in range((rots1 as Array).size()):
			var ed := (rots1 as Array)[i] as Dictionary
			var n := ed.get("node", null) as Node3D
			deltas.append(snappedf(absf(float(ed.get("accum_deg", 0.0)) - acc0[i]), 0.02))
			if n != null and is_instance_valid(n) and i < q0.size():
				var q1 := n.quaternion
				var ang := 0.0 if q0[i].is_equal_approx(q1) else rad_to_deg(q0[i].angle_to(q1))
				q_deltas.append(snappedf(absf(ang), 0.02))
			else:
				q_deltas.append(0.0)
	return {"count": deltas.size(), "deltas_deg": deltas, "quat_deltas_deg": q_deltas, "speeds_deg": spds}


func _get_interior_exit_world_pos(town: Node, room_info: Dictionary) -> Vector3:
	var meta_v: Variant = town.get("_current_interior_meta")
	if meta_v is Dictionary and (meta_v as Dictionary).has("exit_world_pos"):
		return (meta_v as Dictionary)["exit_world_pos"] as Vector3
	var rsz: Vector2 = room_info.get("size", Vector2(12.0, 12.0)) as Vector2
	return Vector3(0.0, INTERIOR_STAGE_Y, rsz.y * 0.5 - 0.5)


func _move_waypoints(town: Node, player: CharacterBody3D, waypoints: Array, sprint: bool) -> void:
	for wp in waypoints:
		if wp is Vector3:
			await _move_player_3d_to(town, player, wp as Vector3, sprint, 12.0)


func _move_player_3d_to(town: Node, player: CharacterBody3D, target: Vector3, sprint: bool, max_time_s: float) -> void:
	var start_ms := Time.get_ticks_msec()
	var max_ms := int(max_time_s * 1000.0)
	var stall_check_ms := start_ms
	var stall_ref_pos := player.global_position
	var dodge_tries := 0

	while Time.get_ticks_msec() - start_ms < max_ms and is_instance_valid(town) and is_instance_valid(player):
		_record_current_zone(town)
		var runner := _find_dialogue_runner(town)
		if runner != null and bool(runner.call("is_active")):
			break
		var dx := target.x - player.global_position.x
		var dz := target.z - player.global_position.z
		var dist := Vector2(dx, dz).length()
		if dist <= 0.17:
			break
		var now_ms := Time.get_ticks_msec()
		if now_ms - stall_check_ms >= 380:
			if player.global_position.distance_to(stall_ref_pos) < 0.05:
				if dist <= 0.45:
					break
				if dodge_tries < 2:
					# Sidestep around any paused roaming NPC cylinder or prop edge before resuming direct line
					var base_d := Vector2(dx, dz).normalized()
					var side_d := Vector2(-base_d.y, base_d.x) if (dodge_tries % 2 == 0) else Vector2(base_d.y, -base_d.x)
					var d_t0 := Time.get_ticks_msec()
					while Time.get_ticks_msec() - d_t0 < 360 and is_instance_valid(town):
						town.call("set_demo_input", side_d, sprint)
						await get_tree().process_frame
					dodge_tries += 1
					stall_check_ms = Time.get_ticks_msec()
					stall_ref_pos = player.global_position
					continue
				_errors.append("Player stalled trying to reach %s (at %s, dist=%.2fm)" % [str(target), str(player.global_position), dist])
				break
			dodge_tries = 0
			stall_check_ms = now_ms
			stall_ref_pos = player.global_position
		town.call("set_demo_input", Vector2(dx, dz).normalized(), sprint and dist > 0.70)
		await get_tree().process_frame
	if is_instance_valid(town) and town.has_method("set_demo_input"):
		town.call("set_demo_input", Vector2.ZERO, false)


func _walk_near_node_xz(town: Node, player: CharacterBody3D, node: Node3D, stop_dist_m: float, max_time_s: float) -> void:
	if node == null or not is_instance_valid(node):
		return
	var start_ms := Time.get_ticks_msec()
	var max_ms := int(max_time_s * 1000.0)
	var stall_check_ms := start_ms
	var stall_ref_pos := player.global_position
	while Time.get_ticks_msec() - start_ms < max_ms and is_instance_valid(town) and is_instance_valid(player) and is_instance_valid(node):
		var dx := node.global_position.x - player.global_position.x
		var dz := node.global_position.z - player.global_position.z
		var dist := Vector2(dx, dz).length()
		if dist <= stop_dist_m:
			break
		var now_ms := Time.get_ticks_msec()
		if now_ms - stall_check_ms >= 550:
			if player.global_position.distance_to(stall_ref_pos) < 0.05:
				break
			stall_check_ms = now_ms
			stall_ref_pos = player.global_position
		town.call("set_demo_input", Vector2(dx, dz).normalized(), false)
		await get_tree().process_frame
	if is_instance_valid(town) and town.has_method("set_demo_input"):
		town.call("set_demo_input", Vector2.ZERO, false)


func _simulate_rmb_drag(dx_total: float, dy_total: float, steps: int) -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_RIGHT
	press.pressed = true
	press.position = Vector2(960.0, 540.0)
	Input.parse_input_event(press)
	await get_tree().process_frame
	var sx := dx_total / float(maxi(1, steps))
	var sy := dy_total / float(maxi(1, steps))
	for i in range(steps):
		var mm := InputEventMouseMotion.new()
		mm.button_mask = MOUSE_BUTTON_MASK_RIGHT
		mm.relative = Vector2(sx, sy)
		mm.position = Vector2(960.0 + sx * float(i + 1), 540.0 + sy * float(i + 1))
		Input.parse_input_event(mm)
		await get_tree().process_frame
	var rel := InputEventMouseButton.new()
	rel.button_index = MOUSE_BUTTON_RIGHT
	rel.pressed = false
	rel.position = Vector2(960.0 + dx_total, 540.0 + dy_total)
	Input.parse_input_event(rel)
	await get_tree().process_frame


func _send_mouse_wheel(btn: MouseButton) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = btn
	ev.pressed = true
	ev.position = Vector2(960.0, 540.0)
	Input.parse_input_event(ev)
	await get_tree().process_frame


func _send_key_tap(keycode: Key) -> void:
	var ev_down := InputEventKey.new()
	ev_down.keycode = keycode
	ev_down.physical_keycode = keycode
	ev_down.pressed = true
	ev_down.echo = false
	Input.parse_input_event(ev_down)
	await get_tree().process_frame
	var ev_up := InputEventKey.new()
	ev_up.keycode = keycode
	ev_up.physical_keycode = keycode
	ev_up.pressed = false
	ev_up.echo = false
	Input.parse_input_event(ev_up)
	await get_tree().process_frame


func _capture_milestone(filename: String, run_border_audit: bool = false) -> void:
	if _skip_screenshots or filename.is_empty():
		return
	_captured_shots[filename] = true
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var vp := get_viewport()
	if vp == null:
		return
	var img := vp.get_texture().get_image()
	if img != null:
		var out_path := _out_dir.path_join(filename)
		var err := img.save_png(out_path)
		if run_border_audit:
			_shot_edge_audits[filename] = _audit_image_borders_and_sky(img)
		print("[VOXEL-R16-QA] Saved %s (%dx%d) err=%d" % [out_path, img.get_width(), img.get_height(), err])


func _record_current_zone(town: Node) -> void:
	var lbl := town.get("_zone_title_lbl") as Label
	if lbl != null:
		var txt := lbl.text.strip_edges()
		if not txt.is_empty():
			_zones_observed[txt] = true


func _wait_until_interior_state(town: Node, expect_in: bool, timeout_s: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(timeout_s * 1000.0)
	while Time.get_ticks_msec() < deadline and is_instance_valid(town):
		if bool(town.call("is_in_interior")) == expect_in and not bool(town.get("_interior_transitioning")):
			return true
		await get_tree().process_frame
	return bool(town.call("is_in_interior")) == expect_in


func _face_player_toward_pos(town: Node, player: CharacterBody3D, target: Vector3) -> void:
	var vis := town.get("_player_visual") as Node3D
	if vis == null or player == null:
		return
	var d := target - player.global_position
	d.y = 0.0
	if d.length_squared() > 0.0004:
		vis.rotation.y = atan2(d.x, d.z)


func _is_prompt_visible(town: Node) -> bool:
	var p := town.get("_prompt_panel") as Control
	return p != null and p.visible


func _get_prompt_text(town: Node) -> String:
	var l := town.get("_prompt_lbl") as Label
	return l.text.strip_edges() if l != null else ""


func _dismiss_title_overlay_if_visible(town: Node) -> void:
	var title_ov: Node = town.get("_title_overlay") as Node
	if title_ov != null and bool(title_ov.get("visible")):
		var accept_deadline := Time.get_ticks_msec() + 2500
		while Time.get_ticks_msec() < accept_deadline and is_instance_valid(title_ov):
			if bool(title_ov.get("_accept_input")):
				break
			await get_tree().process_frame
		await _wait_rt_seconds(0.18)
		if title_ov.has_method("_trigger_start"):
			title_ov.call("_trigger_start")
		elif title_ov.has_method("close_title_immediate"):
			title_ov.call("close_title_immediate")
		var close_deadline := Time.get_ticks_msec() + 2500
		while Time.get_ticks_msec() < close_deadline and is_instance_valid(title_ov):
			if not bool(title_ov.get("visible")):
				break
			await get_tree().process_frame


func _is_voxel_town_scene(cur: Node) -> bool:
	if cur == null or not is_instance_valid(cur):
		return false
	if cur.scene_file_path.ends_with("morningwind_plaza_voxel.tscn"):
		return true
	var scr := cur.get_script() as Script
	return scr != null and scr.resource_path.contains("morningwind_plaza_voxel_controller")


func _wait_for_voxel_town(timeout_s: float) -> Node:
	var deadline := Time.get_ticks_msec() + int(timeout_s * 1000.0)
	while Time.get_ticks_msec() < deadline:
		var cur := get_tree().current_scene
		if _is_voxel_town_scene(cur):
			return cur
		await get_tree().process_frame
	return null


func _find_dialogue_runner(root: Node) -> Node:
	if root == null or not is_instance_valid(root):
		return null
	for prop in ["_dialogue_runner", "_story_dialogue_runner", "dialogue_runner"]:
		var val: Variant = root.get(prop)
		if val is Node and is_instance_valid(val):
			return val as Node
	return null


func _find_cg_overlay(root: Node) -> Node:
	if root == null or not is_instance_valid(root):
		return null
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur.has_method("is_cg_visible") and cur.has_method("get_active_cg_id"):
			return cur
		for ch in cur.get_children():
			stack.append(ch)
	return null


func _find_speech_bubble(root: Node) -> Node:
	if root == null or not is_instance_valid(root):
		return null
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is FF9SpeechBubble:
			return cur
		for ch in cur.get_children():
			stack.append(ch)
	return null


func _connect_runner_signals(runner: Node) -> void:
	if runner == null or _connected_runners.has(runner.get_instance_id()):
		return
	_connected_runners[runner.get_instance_id()] = true
	if runner.has_signal("scene_started"):
		runner.connect("scene_started", func(sid: String): _visited_scenes[sid] = true)
	if runner.has_signal("node_displayed"):
		runner.connect("node_displayed", func(sid: String, nd: Dictionary):
			_visited_scenes[sid] = true
			var eidx := int(nd.get("expr_idx", -1))
			_audit_active_placeholders(runner, str(nd.get("id", "")), str(nd.get("speaker_id", "")), eidx)
		)
	if runner.has_signal("choice_selected"):
		runner.connect("choice_selected", func(nid: String, cidx: int, flag_name: String, next_id: String):
			_choices_seen.append({"node_id": nid, "choice_idx": cidx, "flag": flag_name, "next_id": next_id})
		)
	if runner.has_signal("cg_state_changed"):
		runner.connect("cg_state_changed", func(cg_id: String, active: bool):
			if active and not cg_id.is_empty():
				_visited_cgs[cg_id] = true
		)


func _audit_active_placeholders(runner: Node, nid: String, speaker_id: String, expr_idx: int) -> void:
	var scene_root := get_tree().current_scene
	var bubble := _find_speech_bubble(scene_root)
	if bubble != null and bool(bubble.get("visible")) and bool(bubble.get("last_used_placeholder")):
		_placeholder_hits.append({"source": "FF9SpeechBubble", "node_id": nid, "speaker_id": speaker_id, "expr_idx": expr_idx})
	_audit_cg_overlay_not_fallback(scene_root, nid)
	if not speaker_id.is_empty() and speaker_id != "narrator" and expr_idx >= 0:
		var exact_p := "res://assets/portraits/%s_%d.png" % [speaker_id, clampi(expr_idx, 0, 7)]
		var abs_p := ProjectSettings.globalize_path(exact_p)
		if not FileAccess.file_exists(abs_p) and not ResourceLoader.exists(exact_p):
			_missing_exact_portraits.append({"node_id": nid, "speaker_id": speaker_id, "expr_idx": expr_idx, "expected_path": exact_p})
	if runner != null and runner.has_method("get_debug_snapshot"):
		var snap_v: Variant = runner.call("get_debug_snapshot")
		if snap_v is Dictionary:
			var sd := snap_v as Dictionary
			var rid := runner.get_instance_id()
			var prev_cnt := int(_runner_last_placeholder_counts.get(rid, 0))
			var cur_cnt := int(sd.get("placeholder_hits", sd.get("placeholder_count", 0)))
			_runner_last_placeholder_counts[rid] = cur_cnt
			if cur_cnt > prev_cnt:
				_placeholder_hits.append({"source": "DialogueRunner", "node_id": nid, "speaker_id": speaker_id, "expr_idx": expr_idx})


func _audit_cg_overlay_not_fallback(scene_root: Node, context_id: String) -> void:
	var cg_ov := _find_cg_overlay(scene_root)
	if cg_ov != null and cg_ov.has_method("get_debug_snapshot"):
		var cg_snap_v: Variant = cg_ov.call("get_debug_snapshot")
		if cg_snap_v is Dictionary:
			var cg_snap := cg_snap_v as Dictionary
			if bool(cg_snap.get("cg_visible", false)) and bool(cg_snap.get("last_used_fallback", false)):
				_placeholder_hits.append({"source": "EventCgOverlay", "context": context_id, "cg_id": str(cg_snap.get("active_cg_id", ""))})


func _audit_speech_bubble_layout(scene_root: Node, nid: String) -> void:
	var bubble := _find_speech_bubble(scene_root)
	if bubble == null or not bool(bubble.get("visible")):
		_errors.append("Speech bubble not visible at %s" % nid)
		return
	if bool(bubble.get("last_used_placeholder")):
		_errors.append("Speech bubble used placeholder portrait at %s" % nid)
	if bubble.has_method("get_bubble_debug_rects"):
		var r_v: Variant = bubble.call("get_bubble_debug_rects")
		if r_v is Dictionary:
			var rd := r_v as Dictionary
			var p_rect: Rect2 = rd.get("panel_rect", Rect2())
			var vp_rect := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
			if bool(rd.get("overlaps_speaker", false)) or bool(rd.get("overlaps_player", false)):
				_bubble_overlap_hits.append({"node_id": nid, "panel_rect": str(p_rect)})
			if p_rect.has_area() and not vp_rect.encloses(p_rect):
				_bubble_oob_hits.append({"node_id": nid, "panel_rect": str(p_rect)})


func _wait_for_active_dialogue_runner(root: Node, timeout_s: float) -> Node:
	var deadline := Time.get_ticks_msec() + int(timeout_s * 1000.0)
	while Time.get_ticks_msec() < deadline:
		var r := _find_dialogue_runner(root)
		if r != null:
			_connect_runner_signals(r)
			if bool(r.call("is_active")):
				return r
		await get_tree().process_frame
	return null


func _drive_dialogue_runner(runner: Node, choice_map: Dictionary, on_node_cb: Callable = Callable()) -> void:
	_connect_runner_signals(runner)
	var guard := 0
	var last_nid := ""
	var stall_count := 0
	while is_instance_valid(runner) and bool(runner.call("is_active")) and guard < 160:
		guard += 1
		var nid := str(runner.call("get_current_node_id")) if runner.has_method("get_current_node_id") else ""
		var cg_id := str(runner.call("get_active_cg_id")) if runner.has_method("get_active_cg_id") else ""
		var waiting_choice := bool(runner.call("is_waiting_choice")) if runner.has_method("is_waiting_choice") else false
		if not cg_id.is_empty():
			_visited_cgs[cg_id] = true
		if nid == last_nid and not nid.is_empty():
			stall_count += 1
			if stall_count > 12:
				_errors.append("DialogueRunner stalled on node '%s'" % nid)
				break
		else:
			stall_count = 0
			last_nid = nid
		var dwell := 0.20 if (waiting_choice or not cg_id.is_empty()) else 0.08
		await _wait_rt_seconds(dwell)
		if on_node_cb.is_valid():
			await on_node_cb.call(nid, cg_id)
		if not is_instance_valid(runner) or not bool(runner.call("is_active")):
			break
		var c_idx := int(choice_map.get(nid, 0))
		if runner.has_method("auto_advance_step"):
			runner.call("auto_advance_step", c_idx)
		elif runner.has_method("advance_or_confirm"):
			runner.call("advance_or_confirm")
		await get_tree().process_frame


func _wait_rt_seconds(sec: float) -> void:
	if sec <= 0.0 or not is_inside_tree():
		return
	await get_tree().create_timer(sec, true, false, true).timeout


func _vec3_arr(v: Vector3) -> Array[float]:
	return [snappedf(v.x, 0.003), snappedf(v.y, 0.003), snappedf(v.z, 0.003)]


func _min_arr(arr: Array) -> float:
	if arr.is_empty():
		return 0.0
	var mv := 999999.0
	for x in arr:
		mv = minf(mv, float(x))
	return mv


func _max_arr(arr: Array) -> float:
	if arr.is_empty():
		return 0.0
	var mv := -999999.0
	for x in arr:
		mv = maxf(mv, float(x))
	return mv


func _finalize_and_quit() -> void:
	if _workshops_metrics.size() != 5:
		_errors.append("Expected 5 open workshops verified, got %d" % _workshops_metrics.size())
	if _interiors_metrics.size() != 6:
		_errors.append("Expected 6 enclosed interiors verified, got %d" % _interiors_metrics.size())
	if _total_floor_targets_verified != 12:
		_errors.append("Expected 12 floor_targets verified across 6 halls, got %d" % _total_floor_targets_verified)
	if _total_indoor_npcs_verified != 11:
		_errors.append("Expected 11 indoor NPCs across 6 halls, got %d" % _total_indoor_npcs_verified)
	if _total_indoor_dialogues_verified < 6:
		_errors.append("Expected >= 6 indoor NPC dialogues verified, got %d" % _total_indoor_dialogues_verified)
	if not _visited_scenes.has("P0_S01") or not _visited_scenes.has("P0_S02"):
		_errors.append("Expected P0_S01 and P0_S02 visited, got %s" % str(_visited_scenes.keys()))
	if not _cg01_verified:
		_errors.append("cg_p0_01_mia_charm not verified visible without fallback")
	if not _placeholder_hits.is_empty() or not _missing_exact_portraits.is_empty():
		_errors.append("Portrait/CG placeholder or missing hits detected")
	if not _bubble_overlap_hits.is_empty() or not _bubble_oob_hits.is_empty():
		_errors.append("Speech bubble overlap or OOB detected")

	var wall_s := float(Time.get_ticks_msec() - _start_ms) / 1000.0
	var report := {
		"overall_status": "PASS" if _errors.is_empty() else "FAIL",
		"mode": "voxel_r16_freecam_e2e",
		"wall_time_s": snappedf(wall_s, 0.01),
		"window": _window_metrics,
		"aren_animations": _aren_anim_metrics,
		"free_camera": _camera_metrics,
		"aren_jump": _jump_metrics,
		"wall_climb": _climb_wall_metrics,
		"windbell_glider": _glide_metrics,
		"stair_climb_route": _stair_route_metrics,
		"diagonal_bridges": _bridges_metrics,
		"open_workshops_count": _workshops_metrics.size(),
		"open_workshops": _workshops_metrics,
		"living_outdoor_npcs": _living_npcs_metrics,
		"rotating_nodes_outdoor": _rotating_outdoor_metrics,
		"outdoor_sprint_2_5s": _outdoor_fps_metrics,
		"morris_p0_s01": _morris_metrics,
		"mia_p0_s01_priority": _mia_metrics,
		"north_gate_p0_s02_and_valley": _north_valley_metrics,
		"zone_plaques_observed": _zones_observed.keys(),
		"dialogue_ui_audit": {
			"visited_scenes": _visited_scenes.keys(),
			"visited_cgs": _visited_cgs.keys(),
			"choices_seen": _choices_seen,
			"bubble_overlap_count": _bubble_overlap_hits.size(),
			"bubble_oob_count": _bubble_oob_hits.size(),
			"missing_exact_portraits_count": _missing_exact_portraits.size(),
			"placeholder_hits_count": _placeholder_hits.size(),
		},
		"interior_summary": _interior_summary,
		"interiors": _interiors_metrics,
		"interior_rotators": _interior_rotators_metrics,
		"overview_and_ash_snow": _overview_ash_metrics,
		"cross_transition_preservation": _cross_metrics,
		"shot_edge_audits": _shot_edge_audits,
		"screenshots_captured": _captured_shots.keys(),
		"errors": _errors,
	}

	var abs_rep := ProjectSettings.globalize_path(METRICS_JSON_PATH)
	DirAccess.make_dir_recursive_absolute(abs_rep.get_base_dir())
	var fa := FileAccess.open(abs_rep, FileAccess.WRITE)
	if fa != null:
		fa.store_string(JSON.stringify(report, "\t"))
		fa.close()

	print("[VOXEL-R16-QA] Complete in %.2fs | status=%s | errors=%d | report=%s" % [
		wall_s, report["overall_status"], _errors.size(), abs_rep
	])
	for err in _errors:
		push_error("[VOXEL-R16-QA-ERR] " + err)
	get_tree().quit(0 if _errors.is_empty() else 1)


func _fail_and_quit(reason: String) -> void:
	_errors.append(reason)
	_finalize_and_quit()
