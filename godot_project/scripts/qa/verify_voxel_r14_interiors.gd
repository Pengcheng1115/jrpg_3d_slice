extends Node
class_name VoxelR14InteriorsVerifier

## Round 14 3/4 Cutaway Voxel Interiors (10 Buildings) 1080p E2E QA Verifier.
## Run via: Godot_v4.7.2-stable_win64_console.exe --path godot_project -- --voxel-r14-interiors-e2e

const DELIVERABLES_DIR := "res://../deliverables/round14_voxel_interiors"
const METRICS_JSON_PATH := "res://../deliverables/round14_voxel_interiors/qa_metrics.json"
const INTERIOR_STAGE_Y := -80.0

const ROOM_TOUR_SPECS := [
	{
		"id": "tavern_inn",
		"shot": "01_int_tavern_inn.png",
		"capture_ext_prompt_shot": "11_exterior_door_prompt.png",
		"ext_waypoints": [
			Vector3(0.0, 0.0, 24.0),
			Vector3(-15.5, 0.0, 24.0),
			Vector3(-24.2, 0.0, 24.0),
			Vector3(-24.2, 0.0, 34.2),
			Vector3(-30.2, 0.0, 34.2),
		],
		"ext_prompt_stand": Vector3(-32.90, 0.0, 34.18),
		"int_walk_to_inspect": [
			Vector3(0.0, -80.0, 0.8),
			Vector3(-2.1, -80.0, -0.2),
			Vector3(-2.4, -80.0, -2.05),
		],
		"inspect_id": "tavern_bar",
		"int_pose": [
			Vector3(-1.2, -80.0, -0.4),
			Vector3(0.2, -80.0, 0.2),
		],
		"int_walk_to_exit": [
			Vector3(0.0, -80.0, 2.2),
			Vector3(0.0, -80.0, 3.85),
		],
		"capture_with_popup": false,
	},
	{
		"id": "blacksmith_forge",
		"shot": "02_int_blacksmith_forge.png",
		"ext_waypoints": [
			Vector3(-30.2, 0.0, 34.2),
			Vector3(-24.2, 0.0, 34.2),
			Vector3(-24.2, 0.0, 24.0),
			Vector3(-14.8, 0.0, 24.0),
			Vector3(-14.8, 0.0, 0.0),
			Vector3(-24.0, 0.0, 0.0),
			Vector3(-27.8, 0.0, -2.6),
		],
		"int_walk_to_inspect": [
			Vector3(0.0, -80.0, 1.0),
			Vector3(-1.2, -80.0, -0.4),
			Vector3(-1.4, -80.0, -1.55),
		],
		"inspect_id": "forge_hearth",
		"int_pose": [
			Vector3(0.2, -80.0, 0.8),
		],
		"int_walk_to_exit": [
			Vector3(0.0, -80.0, 3.45),
		],
		"capture_with_popup": false,
	},
	{
		"id": "granary_mill",
		"shot": "03_int_granary_mill.png",
		"ext_waypoints": [
			Vector3(-27.8, 0.0, -2.6),
			Vector3(-32.0, 0.0, -2.6),
			Vector3(-32.0, 0.0, 12.5),
			Vector3(-28.0, 0.0, 12.5),
		],
		"int_walk_to_inspect": [
			Vector3(0.0, -80.0, 0.8),
			Vector3(-1.5, -80.0, -0.55),
		],
		"inspect_id": "mill_gears",
		"int_pose": [
			Vector3(-0.2, -80.0, 1.35),
		],
		"int_walk_to_exit": [
			Vector3(0.0, -80.0, 3.45),
		],
		"capture_with_popup": false,
	},
	{
		"id": "bakery",
		"shot": "04_int_bakery.png",
		"ext_waypoints": [
			Vector3(-28.5, 0.0, 12.2),
			Vector3(-32.0, 0.0, 12.2),
			Vector3(-32.0, 0.0, 0.0),
			Vector3(-24.0, 0.0, 0.0),
			Vector3(-14.8, 0.0, 0.0),
			Vector3(3.2, 0.0, 6.0),
			Vector3(18.0, 0.0, 18.5),
			Vector3(22.5, 0.0, 18.3),
		],
		"int_walk_to_inspect": [
			Vector3(-0.2, -80.0, 1.4),
			Vector3(-1.5, -80.0, 1.05),
		],
		"inspect_id": "bakery_counter",
		"int_pose": [
			Vector3(0.45, -80.0, 0.55),
		],
		"int_walk_to_exit": [
			Vector3(0.0, -80.0, 3.25),
		],
		"capture_with_popup": false,
	},
	{
		"id": "herbalist_shop",
		"shot": "05_int_herbalist_shop.png",
		"ext_waypoints": [
			Vector3(22.5, 0.0, 18.3),
			Vector3(20.4, 0.0, 22.0),
			Vector3(20.4, 0.0, 31.74),
		],
		"int_walk_to_inspect": [
			Vector3(0.0, -80.0, 1.2),
			Vector3(0.0, -80.0, -1.6),
			Vector3(-1.55, -80.0, -2.05),
		],
		"inspect_id": "herbalist_shelf",
		"int_pose": [
			Vector3(-0.1, -80.0, -0.2),
			Vector3(-0.1, -80.0, 1.80),
		],
		"int_walk_to_exit": [
			Vector3(0.0, -80.0, 3.25),
		],
		"capture_with_popup": false,
	},
	{
		"id": "guild_hall",
		"shot": "06_int_guild_hall.png",
		"ext_waypoints": [
			Vector3(20.4, 0.0, 31.74),
			Vector3(28.5, 0.0, 27.5),
			Vector3(34.5, 0.0, 27.5),
			Vector3(37.8, 0.0, 28.2),
		],
		"int_walk_to_inspect": [
			Vector3(-1.8, -80.0, 2.2),
			Vector3(-1.8, -80.0, -2.0),
			Vector3(-0.5, -80.0, -2.5),
			Vector3(-1.8, -80.0, -1.8),
			Vector3(-1.8, -80.0, 1.8),
			Vector3(0.20, -80.0, 1.65),
		],
		"inspect_id": "guild_sandtable",
		"int_pose": [],
		"int_walk_to_exit": [
			Vector3(0.0, -80.0, 4.05),
		],
		"capture_with_popup": true,
	},
	{
		"id": "windbell_chapel",
		"shot": "07_int_windbell_chapel.png",
		"ext_waypoints": [
			Vector3(37.8, 0.0, 28.2),
			Vector3(28.5, 0.0, 27.5),
			Vector3(28.5, 0.0, 20.5),
			Vector3(20.4, 0.0, 20.5),
			Vector3(20.4, 0.0, -2.0),
			Vector3(34.0, 0.0, -2.0),
		],
		"int_walk_to_inspect": [
			Vector3(0.0, -80.0, 1.2),
			Vector3(0.0, -80.0, -2.50),
		],
		"inspect_id": "chapel_altar",
		"int_pose": [
			Vector3(0.45, -80.0, 0.65),
		],
		"int_walk_to_exit": [
			Vector3(0.0, -80.0, 2.8),
			Vector3(0.0, -80.0, 4.65),
		],
		"capture_with_popup": false,
	},
	{
		"id": "mayor_manor",
		"shot": "08_int_mayor_manor.png",
		"ext_waypoints": [
			Vector3(34.0, 0.0, -2.0),
			Vector3(31.0, 0.0, -4.5),
			Vector3(27.0, 0.0, -10.0),
			Vector3(27.0, 0.0, -13.0),
			Vector3(27.0, 2.0, -20.5),
			Vector3(26.0, 2.0, -25.0),
			Vector3(26.0, 2.0, -30.5),
		],
		"int_walk_to_inspect": [
			Vector3(1.8, -80.0, 2.4),
			Vector3(1.8, -80.0, -1.8),
			Vector3(-0.2, -80.0, -2.35),
			Vector3(1.8, -80.0, -1.6),
			Vector3(1.8, -80.0, 1.8),
			Vector3(-0.20, -80.0, 1.95),
		],
		"inspect_id": "manor_map",
		"int_pose": [
			Vector3(2.05, -80.0, 1.45),
			Vector3(2.05, -80.0, 0.45),
		],
		"int_walk_to_exit": [
			Vector3(1.5, -80.0, 2.6),
			Vector3(0.0, -80.0, 4.05),
		],
		"capture_with_popup": false,
	},
	{
		"id": "garrison_barracks",
		"shot": "09_int_garrison_barracks.png",
		"ext_waypoints": [
			Vector3(26.0, 2.0, -30.5),
			Vector3(22.0, 2.0, -28.0),
			Vector3(20.0, 2.0, -28.0),
			Vector3(12.0, 0.0, -28.0),
			Vector3(12.0, 0.0, -32.0),
			Vector3(-4.0, 0.0, -32.0),
		],
		"int_walk_to_inspect": [
			Vector3(-1.2, -80.0, 1.8),
			Vector3(-1.2, -80.0, -2.55),
		],
		"inspect_id": "barracks_racks",
		"int_pose": [
			Vector3(-0.85, -80.0, 2.25),
		],
		"int_walk_to_exit": [
			Vector3(0.0, -80.0, 3.85),
		],
		"capture_with_popup": false,
	},
	{
		"id": "townhouse_home",
		"shot": "10_int_townhouse_home.png",
		"ext_waypoints": [
			Vector3(-4.0, 0.0, -32.0),
			Vector3(-14.2, 0.0, -24.0),
			Vector3(-24.0, 0.0, -24.0),
			Vector3(-25.2, 0.0, -24.0),
			Vector3(-25.2, 0.0, -39.6),
			Vector3(-39.08, 0.0, -39.6),
		],
		"int_walk_to_inspect": [
			Vector3(0.0, -80.0, 1.2),
			Vector3(-0.85, -80.0, -1.75),
		],
		"inspect_id": "home_desk",
		"int_pose": [
			Vector3(0.35, -80.0, 1.15),
		],
		"int_walk_to_exit": [
			Vector3(0.0, -80.0, 3.15),
		],
		"capture_with_popup": false,
	},
]

var _started: bool = false
var _skip_screenshots: bool = false
var _out_dir: String = ""
var _start_ms: int = 0
var _errors: Array[String] = []
var _captured_shots: Dictionary = {}

var _exterior_doors_metrics: Dictionary = {}
var _interiors_metrics: Dictionary = {}
var _interior_summary: Dictionary = {}
var _cross_metrics: Dictionary = {}
var _town_fps_metrics: Dictionary = {}
var _mia_priority_metrics: Dictionary = {}


func _ready() -> void:
	if _has_cmdline_flag("--voxel-r14-interiors-e2e") or bool(GameState.get("is_voxel_r14_interiors_e2e")):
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

	await _run_r14_interiors_e2e(town)


func _run_r14_interiors_e2e(town: Node) -> void:
	print("[VOXEL-R14-QA] Starting Round 14 10-Building Interiors E2E (story_mode=%s)" % str(GameState.story_mode))
	if not bool(GameState.story_mode):
		_errors.append("GameState.story_mode must be true for --voxel-r14-interiors-e2e")

	await _dismiss_title_overlay_if_visible(town)
	await _wait_rt_seconds(0.35)

	var player := town.get("player") as CharacterBody3D
	if player == null:
		_fail_and_quit("Missing Player CharacterBody3D in morningwind_plaza_voxel")
		return

	# Verify all 10 doors are registered by get_interior_doors()
	var doors_arr: Variant = town.call("get_interior_doors") if town.has_method("get_interior_doors") else []
	var doors_by_id: Dictionary = {}
	if doors_arr is Array:
		for d in (doors_arr as Array):
			if d is Dictionary:
				var did := str((d as Dictionary).get("interior_id", ""))
				if not did.is_empty():
					doors_by_id[did] = d
	if doors_by_id.size() != 10:
		_errors.append("Expected 10 interior doors from get_interior_doors(), got %d" % doors_by_id.size())

	var worst_int_min_fps := 99999.0
	var sum_int_avg_fps := 0.0
	var max_int_dc := 0
	var all_int_fps_ok := true
	var all_int_dc_ok := true
	var all_grounded_ok := true
	var all_return_ok := true

	# -------------------------------------------------------------------------
	# Part 1 & 2: Walk physically to all 10 exterior doorways, enter, explore,
	# inspect, sample FPS/DrawCalls/ground, capture 1080p, exit & verify return_pos
	# -------------------------------------------------------------------------
	for idx in range(ROOM_TOUR_SPECS.size()):
		var spec: Dictionary = ROOM_TOUR_SPECS[idx]
		var rid := str(spec["id"])
		if not doors_by_id.has(rid):
			_errors.append("Missing interior door registration for '%s'" % rid)
			continue

		var door_rec: Dictionary = doors_by_id[rid] as Dictionary
		var dname := str(door_rec.get("display_name", rid))
		var door_pos: Vector3 = door_rec.get("door_pos", Vector3.ZERO) as Vector3
		var ret_pos: Vector3 = door_rec.get("return_pos", door_pos) as Vector3

		print("[VOXEL-R14-QA] (%d/10) Walking to exterior door '%s' at %s" % [idx + 1, rid, str(door_pos)])
		var ext_wps: Array = spec.get("ext_waypoints", []) as Array
		await _move_waypoints(town, player, ext_wps, true)

		# Optional landmark exterior doormat prompt shot (at tavern_inn before stepping onto mat center)
		if spec.has("capture_ext_prompt_shot") and spec.has("ext_prompt_stand"):
			var stand_p: Vector3 = spec["ext_prompt_stand"] as Vector3
			await _move_player_3d_to(town, player, stand_p, false, 8.0)
			_face_player_toward_pos(town, player, door_pos)
			await _wait_rt_seconds(0.30)
			var ext_p_text := _get_prompt_text(town)
			var ext_p_vis := _is_prompt_visible(town)
			if not ext_p_vis or not ext_p_text.contains(dname):
				_errors.append("Exterior door prompt missing at %s stand %s (vis=%s, text='%s')" % [rid, str(stand_p), str(ext_p_vis), ext_p_text])
			await _capture_milestone(str(spec["capture_ext_prompt_shot"]))

		await _move_player_3d_to(town, player, door_pos, false, 8.0)
		await _wait_rt_seconds(0.12)

		var reach_dist := Vector2(player.global_position.x - door_pos.x, player.global_position.z - door_pos.z).length()
		var prompt_vis := _is_prompt_visible(town)
		var prompt_txt := _get_prompt_text(town)
		var prompt_ok := prompt_vis and prompt_txt.contains("进入") and prompt_txt.contains(dname)
		var reachable_ok := reach_dist <= 0.75 and absf(player.global_position.y - door_pos.y) <= 0.40

		if not reachable_ok:
			_errors.append("Door '%s' unreachable: dist=%.3fm pos=%s vs door=%s" % [rid, reach_dist, str(player.global_position), str(door_pos)])
		if not prompt_ok:
			_errors.append("Door '%s' prompt invalid: vis=%s text='%s'" % [rid, str(prompt_vis), prompt_txt])

		_exterior_doors_metrics[rid] = {
			"display_name": dname,
			"door_pos": _vec3_arr(door_pos),
			"return_pos": _vec3_arr(ret_pos),
			"reached_pos": _vec3_arr(player.global_position),
			"dist_to_door_m": snappedf(reach_dist, 0.003),
			"reachable_ok": reachable_ok,
			"prompt_visible": prompt_vis,
			"prompt_text": prompt_txt,
			"prompt_ok": prompt_ok,
		}

		# Enter building via real interact trigger (with warm fade transition)
		town.call("trigger_interact")
		var entered_ok := await _wait_until_interior_state(town, true, 3.5)
		if not entered_ok or str(town.call("get_current_interior_id")) != rid:
			_errors.append("Failed entering interior '%s' via trigger_interact (in_int=%s cur='%s')" % [
				rid, str(town.call("is_in_interior")), str(town.call("get_current_interior_id"))
			])
			continue

		await _wait_rt_seconds(0.24)

		var env_rig := town.call("get_environment_rig") as Node
		var mm_ov := town.call("get_minimap_overlay") as Control
		var minimap_hidden_ok := (mm_ov == null) or (not mm_ov.visible)
		var particles_hidden_ok := _check_outdoor_particles_hidden(env_rig)
		var zone_plaque := _get_zone_title_text(town)
		var plaque_ok := zone_plaque.contains(dname) and zone_plaque.contains("室内")

		if not minimap_hidden_ok:
			_errors.append("Minimap stayed visible inside interior '%s'" % rid)
		if not particles_hidden_ok:
			_errors.append("Outdoor particles remained active inside interior '%s'" % rid)
		if not plaque_ok:
			_errors.append("Zone plaque unexpected in interior '%s': '%s'" % [rid, zone_plaque])

		# Walk inside room toward inspect point while sampling FPS, DrawCalls & grounded collision
		var int_wps: Array = spec.get("int_walk_to_inspect", []) as Array
		var sample_stats := await _walk_and_sample_interior(town, player, int_wps, false)

		# Verify inspect point prompt & popup open/close
		var inspect_id := str(spec.get("inspect_id", ""))
		var inspect_prompt_vis := _is_prompt_visible(town)
		var inspect_prompt_txt := _get_prompt_text(town)
		var inspect_prompt_ok := inspect_prompt_vis and inspect_prompt_txt.contains("调查")
		if not inspect_prompt_ok:
			_errors.append("Inspect prompt did not appear in '%s' at %s (vis=%s txt='%s')" % [
				rid, str(player.global_position), str(inspect_prompt_vis), inspect_prompt_txt
			])

		town.call("trigger_interact")
		await get_tree().process_frame
		await get_tree().process_frame
		var popup_opened := bool(town.call("is_inspect_popup_open"))
		var popup_title := ""
		var popup_body := ""
		var title_lbl := town.get("_inspect_title_lbl") as Label
		var body_lbl := town.get("_inspect_body_lbl") as Label
		if title_lbl != null:
			popup_title = title_lbl.text.strip_edges()
		if body_lbl != null:
			popup_body = body_lbl.text.strip_edges()

		if not popup_opened or popup_title.is_empty() or popup_body.is_empty():
			_errors.append("Inspect popup failed opening properly in '%s' (open=%s title='%s')" % [rid, str(popup_opened), popup_title])

		if bool(spec.get("capture_with_popup", false)):
			await _wait_rt_seconds(0.28)
			await _capture_milestone(str(spec["shot"]))

		# Close inspect popup via real [E] key tap
		await _send_key_tap(KEY_E)
		await get_tree().process_frame
		await get_tree().process_frame
		var popup_closed := not bool(town.call("is_inspect_popup_open"))
		if not popup_closed:
			town.call("dismiss_inspect_popup")
			await get_tree().process_frame
			popup_closed = not bool(town.call("is_inspect_popup_open"))
			_errors.append("[E] key tap did not close inspect popup in '%s'" % rid)

		# For rooms without popup overlay, move to scenic unobstructed pose and capture 1080p shot
		if not bool(spec.get("capture_with_popup", false)):
			var pose_wps: Array = spec.get("int_pose", []) as Array
			if not pose_wps.is_empty():
				await _move_waypoints(town, player, pose_wps, false)
			_face_player_toward_pos(town, player, Vector3(0.0, INTERIOR_STAGE_Y, -3.0))
			await _wait_rt_seconds(0.28)
			await _capture_milestone(str(spec["shot"]))

		# Walk back to South exit mat & verify exit prompt + return to exact outdoor return_pos
		var exit_wps: Array = spec.get("int_walk_to_exit", []) as Array
		await _move_waypoints(town, player, exit_wps, false)
		await _wait_rt_seconds(0.12)

		var exit_prompt_vis := _is_prompt_visible(town)
		var exit_prompt_txt := _get_prompt_text(town)
		var exit_prompt_ok := exit_prompt_vis and exit_prompt_txt.contains("返回晨风镇")
		if not exit_prompt_ok:
			_errors.append("Exit prompt missing at south mat in '%s' (vis=%s txt='%s')" % [rid, str(exit_prompt_vis), exit_prompt_txt])

		town.call("trigger_interact")
		var exited_ok := await _wait_until_interior_state(town, false, 3.5)
		await _wait_rt_seconds(0.20)

		var ret_err_m := player.global_position.distance_to(ret_pos)
		var return_ok := exited_ok and (not bool(town.call("is_in_interior"))) and ret_err_m < 0.35
		if not return_ok:
			all_return_ok = false
			_errors.append("Interior '%s' exit/return mismatch: exited=%s pos=%s expected=%s err=%.3fm" % [
				rid, str(exited_ok), str(player.global_position), str(ret_pos), ret_err_m
			])

		var r_min_fps := float(sample_stats.get("min_fps", 0.0))
		var r_avg_fps := float(sample_stats.get("avg_fps", 0.0))
		var r_dc := int(sample_stats.get("draw_calls", 999))
		var r_grounded := bool(sample_stats.get("grounded_ok", false))
		worst_int_min_fps = minf(worst_int_min_fps, r_min_fps)
		sum_int_avg_fps += r_avg_fps
		max_int_dc = maxi(max_int_dc, r_dc)
		if not r_grounded:
			all_grounded_ok = false
			_errors.append("Interior '%s' grounded_ok=false (%s)" % [rid, str(sample_stats)])
		if not _is_headless():
			if r_min_fps < 60.0:
				all_int_fps_ok = false
				_errors.append("Interior '%s' min_fps %.1f < 60.0 gate" % [rid, r_min_fps])
			if r_dc >= 200:
				all_int_dc_ok = false
				_errors.append("Interior '%s' draw_calls %d >= 200 gate" % [rid, r_dc])

		_interiors_metrics[rid] = {
			"display_name": dname,
			"entered_ok": entered_ok,
			"minimap_hidden_ok": minimap_hidden_ok,
			"outdoor_particles_hidden_ok": particles_hidden_ok,
			"zone_plaque_ok": plaque_ok,
			"grounded_ok": r_grounded,
			"on_floor_ratio": sample_stats.get("on_floor_ratio", 0.0),
			"max_y_drift_m": sample_stats.get("max_y_drift_m", 99.0),
			"walk_distance_m": sample_stats.get("walk_distance_m", 0.0),
			"inspect_id": inspect_id,
			"inspect_prompt_ok": inspect_prompt_ok,
			"inspect_popup_open_ok": popup_opened,
			"inspect_popup_title": popup_title,
			"inspect_popup_close_ok": popup_closed,
			"min_fps": r_min_fps,
			"avg_fps": r_avg_fps,
			"draw_calls": r_dc,
			"primitives": sample_stats.get("primitives", 0),
			"exit_prompt_ok": exit_prompt_ok,
			"exited_ok": exited_ok,
			"return_pos_err_m": snappedf(ret_err_m, 0.003),
			"return_ok": return_ok,
			"screenshot": str(spec["shot"]),
		}
		print("[VOXEL-R14-QA] (%d/10) '%s' done: FPS min=%.1f avg=%.1f DC=%d grounded=%s ret_err=%.3fm" % [
			idx + 1, rid, r_min_fps, r_avg_fps, r_dc, str(r_grounded), ret_err_m
		])

	var int_cnt := _interiors_metrics.size()
	_interior_summary = {
		"rooms_verified": int_cnt,
		"min_fps_worst": snappedf(worst_int_min_fps if int_cnt > 0 else 0.0, 0.1),
		"avg_fps_mean": snappedf(sum_int_avg_fps / float(maxi(1, int_cnt)), 0.1),
		"max_draw_calls": max_int_dc,
		"all_min_fps_ge_60": all_int_fps_ok,
		"all_draw_calls_lt_200": all_int_dc_ok,
		"all_grounded_ok": all_grounded_ok,
		"all_return_pos_lt_0_35m": all_return_ok,
	}

	# -------------------------------------------------------------------------
	# Part 3A: [F9] Ash-Snow & Wind-Stop Cross-Transition Preservation
	# Walk from townhouse_home -> garrison_barracks, enable [F9], enter interior,
	# verify interior clean of snow particles, exit, verify [F9] + 5 windmills 0 deg/s
	# -------------------------------------------------------------------------
	print("[VOXEL-R14-QA] Part 3A: Cross-Transition [F9] Ash-Snow & Windmill Stop Preservation")
	await _move_waypoints(town, player, [
		Vector3(-39.08, 0.0, -39.6),
		Vector3(-25.2, 0.0, -39.6),
		Vector3(-25.2, 0.0, -24.0),
		Vector3(-14.2, 0.0, -24.0),
		Vector3(-4.0, 0.0, -32.0),
		Vector3(-7.6, 0.0, -36.0),
	], true)
	await _wait_rt_seconds(0.15)

	var mm_pref_before := bool(town.call("is_minimap_visible")) if town.has_method("is_minimap_visible") else false
	await _send_key_tap(KEY_F9)
	await _wait_rt_seconds(4.00)

	var env_rig2 := town.call("get_environment_rig") as Node
	var ash_before := bool(env_rig2.call("is_ash_snow_mode")) if env_rig2 != null else false
	var wm_stopped_before := bool(env_rig2.call("is_windmill_stopped")) if env_rig2 != null else false
	if not ash_before or not wm_stopped_before:
		_errors.append("[F9] did not settle before entering interior (ash=%s stopped=%s)" % [str(ash_before), str(wm_stopped_before)])

	# Enter garrison_barracks with [F9] active
	town.call("trigger_interact")
	var entered_f9 := await _wait_until_interior_state(town, true, 3.5)
	await _wait_rt_seconds(0.25)

	var int_uncontaminated := entered_f9 and _check_outdoor_particles_hidden(env_rig2)
	var ash_node := env_rig2.get("_ash_snow_particles") as CPUParticles3D if env_rig2 != null else null
	if ash_node != null and (ash_node.visible or ash_node.emitting):
		int_uncontaminated = false
	if not int_uncontaminated:
		_errors.append("Interior contaminated by outdoor ash-snow particles while [F9] active")

	# Walk back to exit & return outside
	await _move_waypoints(town, player, [Vector3(0.0, -80.0, 3.85)], false)
	await _wait_rt_seconds(0.12)
	town.call("trigger_interact")
	var exited_f9 := await _wait_until_interior_state(town, false, 3.5)
	await _wait_rt_seconds(0.35)

	var post_ash := bool(env_rig2.call("is_ash_snow_mode")) if env_rig2 != null else false
	var post_wm_stopped := bool(env_rig2.call("is_windmill_stopped")) if env_rig2 != null else false
	var post_wm_spd := float(env_rig2.call("get_windmill_angular_speed_deg")) if env_rig2 != null else -1.0
	var post_ww_spd := float(env_rig2.call("get_waterwheel_angular_speed_deg")) if env_rig2 != null else -1.0
	var post_drift := await _measure_rotating_nodes_delta(town, 0.45)
	var wm_drifts: Array = post_drift.get("windmill_deltas_deg", [])
	var max_wm_drift := 0.0
	for d in wm_drifts:
		max_wm_drift = maxf(max_wm_drift, float(d))

	var mm_obj := town.call("get_minimap_overlay") as Control
	var post_mm_vis := mm_obj != null and mm_obj.visible and bool(town.call("is_minimap_visible")) == mm_pref_before
	var ash_particles_restored := ash_node != null and ash_node.visible and ash_node.emitting

	if not exited_f9 or not post_ash or not post_wm_stopped or not is_zero_approx(post_wm_spd):
		_errors.append("Outdoor [F9] state lost after interior exit (ash=%s stopped=%s wm_spd=%.3f)" % [
			str(post_ash), str(post_wm_stopped), post_wm_spd
		])
	if wm_drifts.size() != 5 or max_wm_drift > 0.05:
		_errors.append("5 windmills drifted after [F9] interior exit (drifts=%s)" % str(wm_drifts))
	if not ash_particles_restored:
		_errors.append("Ash-snow particles did not resume outdoors after interior exit")
	if not post_mm_vis:
		_errors.append("Minimap visibility did not preserve cleanly after interior exit")

	await _capture_milestone("12_exit_return_town_preserved.png")

	# Cancel ash-snow and verify windmills resume spinning
	await _send_key_tap(KEY_F9)
	await _wait_rt_seconds(0.85)
	var ash_after_cancel := bool(env_rig2.call("is_ash_snow_mode")) if env_rig2 != null else true
	var post_resume := await _measure_rotating_nodes_delta(town, 0.45)
	var resume_wm: Array = post_resume.get("windmill_deltas_deg", [])
	var resumed_ok := (not ash_after_cancel) and resume_wm.size() == 5 and float(resume_wm[0]) > 5.0
	if not resumed_ok:
		_errors.append("Canceling [F9] failed restoring windmills (ash=%s drifts=%s)" % [str(ash_after_cancel), str(resume_wm)])

	_cross_metrics = {
		"f9_ash_activated": ash_before and wm_stopped_before,
		"interior_uncontaminated": int_uncontaminated,
		"post_exit_ash_preserved": post_ash and ash_particles_restored,
		"post_exit_windmill_stopped": post_wm_stopped,
		"post_exit_windmill_speed_deg": snappedf(post_wm_spd, 0.001),
		"post_exit_waterwheel_speed_deg": snappedf(post_ww_spd, 0.001),
		"post_exit_5_windmills_drift_deg": wm_drifts,
		"post_exit_minimap_preserved": post_mm_vis,
		"f9_cancel_restored_windmills": resumed_ok,
	}

	# -------------------------------------------------------------------------
	# Part 3B: Outdoor 2.5s Sprint Regression + Mia Dialogue Priority vs Bakery Door
	# -------------------------------------------------------------------------
	print("[VOXEL-R14-QA] Part 3B: 2.5s Outdoor Sprint Sampling & Mia vs Bakery Door Priority")
	await _move_waypoints(town, player, [
		Vector3(-4.0, 0.0, -32.0),
		Vector3(-3.2, 0.0, 2.0),
		Vector3(-3.2, 0.0, 7.0),
	], true)

	_town_fps_metrics = await _sample_town_sprint_fps(town, player, 2.5)
	print("[VOXEL-R14-QA] Outdoor 2.5s Sprint FPS: ", _town_fps_metrics)

	# First speak to Morris at (3.0, 0, 3.6) to advance prologue_stage -> "p0_s01_mia"
	var morris_pos := town.call("get_npc_position", "morris") as Vector3
	await _move_player_3d_to(town, player, morris_pos + Vector3(-1.1, 0.0, 0.2), true, 8.0)
	await _wait_rt_seconds(0.12)
	town.call("trigger_interact")
	var runner_m := await _wait_for_active_dialogue_runner(town, 3.5)
	var morris_ok := false
	if runner_m == null:
		_errors.append("Morris P0_S01 Beat 1 did not trigger in Part 3B")
	else:
		await _drive_dialogue_runner(runner_m, {})
		morris_ok = (str(GameState.prologue_stage) == "p0_s01_mia")
		if not morris_ok:
			_errors.append("Expected prologue_stage='p0_s01_mia' after Morris, got '%s'" % str(GameState.prologue_stage))

	# Walk to Mia (21.8, 0, 16.0) and test overlap zone between Mia and Bakery door (24.73, 0, 17.4)
	var mia_pos := town.call("get_npc_position", "mia") as Vector3
	await _move_waypoints(town, player, [
		Vector3(3.2, 0.0, 15.0),
		Vector3(16.0, 0.0, 15.0),
		mia_pos + Vector3(-1.05, 0.0, 0.14),
	], true)
	await _wait_rt_seconds(0.15)
	var mia_prompt := _get_prompt_text(town)
	var mia_prompt_ok := _is_prompt_visible(town) and mia_prompt.contains("交谈") and mia_prompt.contains("米娅")

	# Step into overlap zone where BOTH Mia (<2.85m) and Bakery Door (<1.85m) are in range!
	var overlap_pos := Vector3(23.12, 0.0, 16.65)
	await _move_player_3d_to(town, player, overlap_pos, false, 6.0)
	await _wait_rt_seconds(0.15)
	var overlap_prompt := _get_prompt_text(town)
	var overlap_ok := _is_prompt_visible(town) and overlap_prompt.contains("交谈") and overlap_prompt.contains("米娅") and (not overlap_prompt.contains("进入"))

	if not mia_prompt_ok:
		_errors.append("Mia prompt invalid at Mia pos: '%s'" % mia_prompt)
	if not overlap_ok:
		_errors.append("Bakery door hijacked Mia priority in overlap zone %s: '%s'" % [str(overlap_pos), overlap_prompt])

	# Trigger interact in overlap zone -> MUST start Mia DialogueRunner, NEVER enter Bakery!
	town.call("trigger_interact")
	var runner_mia := await _wait_for_active_dialogue_runner(town, 3.5)
	var not_entered_bakery := not bool(town.call("is_in_interior"))
	var mia_dialogue_ok := runner_mia != null and not_entered_bakery
	if not mia_dialogue_ok:
		_errors.append("Mia dialogue failed to take priority over bakery door (runner=%s in_int=%s)" % [str(runner_mia != null), str(not not_entered_bakery)])
	else:
		await _drive_dialogue_runner(runner_mia, {"P0_S01_018": 1})

	var stage_after_mia := str(GameState.prologue_stage)
	if stage_after_mia != "p0_s02_north_gate":
		_errors.append("Expected prologue_stage='p0_s02_north_gate' after Mia, got '%s'" % stage_after_mia)

	_mia_priority_metrics = {
		"morris_triggered_p0_s01": morris_ok,
		"mia_pos": _vec3_arr(mia_pos),
		"mia_prompt_text": mia_prompt,
		"overlap_test_pos": _vec3_arr(overlap_pos),
		"overlap_prompt_text": overlap_prompt,
		"overlap_priority_ok": overlap_ok,
		"mia_dialogue_triggered": mia_dialogue_ok,
		"bakery_not_hijacked": not_entered_bakery,
		"prologue_stage_after_mia": stage_after_mia,
	}

	_finalize_and_quit()


# ---------------------------------------------------------------------------
# Sampling, Navigation & Assertion Helpers
# ---------------------------------------------------------------------------
func _walk_and_sample_interior(town: Node, player: CharacterBody3D, waypoints: Array, sprint: bool) -> Dictionary:
	await _wait_rt_seconds(0.18)
	var min_fps := 99999.0
	var max_fps := 0.0
	var sum_dc := 0.0
	var sum_pr := 0.0
	var frame_count := 0
	var measured_frames := 0
	var on_floor_frames := 0
	var max_y_drift := 0.0
	var walk_dist := 0.0
	var prev_pos := player.global_position
	var start_us := Time.get_ticks_usec()
	var prev_us := start_us

	for wp_idx in range(waypoints.size()):
		var target := waypoints[wp_idx] as Vector3
		var wp_start_ms := Time.get_ticks_msec()
		var stall_check_ms := wp_start_ms
		var stall_ref_pos := player.global_position

		while Time.get_ticks_msec() - wp_start_ms < 8000 and is_instance_valid(town) and is_instance_valid(player):
			var dx := target.x - player.global_position.x
			var dz := target.z - player.global_position.z
			var dist := Vector2(dx, dz).length()
			if dist <= 0.16:
				break

			var now_ms := Time.get_ticks_msec()
			if now_ms - stall_check_ms >= 350:
				if player.global_position.distance_to(stall_ref_pos) < 0.04:
					if dist <= 0.45:
						break
					_errors.append("Player stalled inside interior toward %s (at %s, dist=%.2fm)" % [str(target), str(player.global_position), dist])
					break
				stall_check_ms = now_ms
				stall_ref_pos = player.global_position

			town.call("set_demo_input", Vector2(dx, dz).normalized(), sprint and dist > 0.70)
			await get_tree().process_frame

			var now_us := Time.get_ticks_usec()
			var dt := float(now_us - prev_us) / 1000000.0
			prev_us = now_us
			frame_count += 1
			if dt > 0.0001 and frame_count > 3:
				var inst := 1.0 / dt
				min_fps = minf(min_fps, inst)
				max_fps = maxf(max_fps, inst)
				measured_frames += 1

			sum_dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			sum_pr += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)

			var cur_pos := player.global_position
			walk_dist += Vector2(cur_pos.x - prev_pos.x, cur_pos.z - prev_pos.z).length()
			prev_pos = cur_pos
			if player.is_on_floor():
				on_floor_frames += 1
			max_y_drift = maxf(max_y_drift, absf(cur_pos.y - INTERIOR_STAGE_Y))

	town.call("set_demo_input", Vector2.ZERO, false)
	await _wait_rt_seconds(0.08)

	var elapsed := float(Time.get_ticks_usec() - start_us) / 1000000.0
	var avg_fps := float(frame_count) / maxf(elapsed, 0.01)
	if min_fps > 90000.0:
		min_fps = avg_fps
	var avg_dc := int(round(sum_dc / float(maxi(1, frame_count))))
	var avg_pr := int(round(sum_pr / float(maxi(1, frame_count))))
	var floor_ratio := float(on_floor_frames) / float(maxi(1, frame_count))
	var grounded_ok := (max_y_drift < 0.14) and (floor_ratio >= 0.85) and (walk_dist >= 0.60)

	return {
		"frames": frame_count,
		"measured_frames": measured_frames,
		"duration_s": snappedf(elapsed, 0.02),
		"min_fps": snappedf(min_fps, 0.1),
		"avg_fps": snappedf(avg_fps, 0.1),
		"max_fps": snappedf(max_fps, 0.1),
		"draw_calls": avg_dc,
		"primitives": avg_pr,
		"walk_distance_m": snappedf(walk_dist, 0.02),
		"on_floor_ratio": snappedf(floor_ratio, 0.003),
		"max_y_drift_m": snappedf(max_y_drift, 0.003),
		"grounded_ok": grounded_ok,
	}


func _sample_town_sprint_fps(town: Node, player: CharacterBody3D, duration_sec: float) -> Dictionary:
	await _wait_rt_seconds(0.20)
	var follow_cam := town.get("follow_cam") as Camera3D
	var waypoints := [
		Vector3(-3.2, 0.0, 7.0),
		Vector3(-3.2, 0.0, 16.0),
		Vector3(3.2, 0.0, 16.0),
		Vector3(3.2, 0.0, 7.0),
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
	var max_abs_y := 0.0

	while elapsed < duration_sec and is_instance_valid(town) and is_instance_valid(player):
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
		max_abs_y = maxf(max_abs_y, absf(cur_pos.y))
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
	var grounded_ok := max_abs_y < 0.15

	if total_dist < 8.0:
		_errors.append("Aren moved only %.2fm during 2.5s outdoor sprint" % total_dist)
	if not cam_ok:
		_errors.append("FollowCamera jump detected during outdoor sprint (max_cam_step=%.3fm)" % max_cam_step)
	if not grounded_ok:
		_errors.append("Aren Y drifted outdoors during sprint (max_abs_y=%.3fm)" % max_abs_y)
	if not _is_headless():
		if min_fps < 60.0:
			_errors.append("Outdoor 2.5s sprint min_fps %.1f < 60.0 gate" % min_fps)
		if avg_dc >= 350:
			_errors.append("Outdoor 2.5s sprint draw_calls %d >= 350 gate" % avg_dc)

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
		"max_abs_y_m": snappedf(max_abs_y, 0.001),
		"cam_jitter_ok": cam_ok,
		"grounded_ok": grounded_ok,
	}


func _move_waypoints(town: Node, player: CharacterBody3D, waypoints: Array, sprint: bool) -> void:
	for wp in waypoints:
		if wp is Vector3:
			await _move_player_3d_to(town, player, wp as Vector3, sprint, 12.0)


func _move_player_3d_to(town: Node, player: CharacterBody3D, target: Vector3, sprint: bool, max_time_s: float) -> void:
	var start_ms := Time.get_ticks_msec()
	var max_ms := int(max_time_s * 1000.0)
	var stall_check_ms := start_ms
	var stall_ref_pos := player.global_position

	while Time.get_ticks_msec() - start_ms < max_ms and is_instance_valid(town) and is_instance_valid(player):
		var runner := _find_dialogue_runner(town)
		if runner != null and bool(runner.call("is_active")):
			break
		var dx := target.x - player.global_position.x
		var dz := target.z - player.global_position.z
		var dist := Vector2(dx, dz).length()
		if dist <= 0.18:
			break

		var now_ms := Time.get_ticks_msec()
		if now_ms - stall_check_ms >= 550:
			if player.global_position.distance_to(stall_ref_pos) < 0.05:
				if dist <= 0.45:
					break
				_errors.append("Player stalled trying to reach %s (at %s, dist=%.2fm)" % [str(target), str(player.global_position), dist])
				break
			stall_check_ms = now_ms
			stall_ref_pos = player.global_position

		town.call("set_demo_input", Vector2(dx, dz).normalized(), sprint and dist > 0.70)
		await get_tree().process_frame

	if is_instance_valid(town) and town.has_method("set_demo_input"):
		town.call("set_demo_input", Vector2.ZERO, false)


func _wait_until_interior_state(town: Node, expect_in: bool, timeout_s: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(timeout_s * 1000.0)
	while Time.get_ticks_msec() < deadline and is_instance_valid(town):
		var in_int := bool(town.call("is_in_interior"))
		var trans := bool(town.get("_interior_transitioning"))
		if in_int == expect_in and not trans:
			return true
		await get_tree().process_frame
	return bool(town.call("is_in_interior")) == expect_in


func _check_outdoor_particles_hidden(env_rig: Node) -> bool:
	if env_rig == null:
		return false
	var pr := env_rig.get("_particles_root") as Node3D
	var pp := env_rig.get("_pollen_particles") as CPUParticles3D
	var ap := env_rig.get("_ash_snow_particles") as CPUParticles3D
	var pr_ok := (pr == null) or (not pr.visible)
	var pp_ok := (pp == null) or (not pp.visible and not pp.emitting)
	var ap_ok := (ap == null) or (not ap.visible and not ap.emitting)
	return pr_ok and pp_ok and ap_ok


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


func _get_zone_title_text(town: Node) -> String:
	var l := town.get("_zone_title_lbl") as Label
	return l.text.strip_edges() if l != null else ""


func _measure_rotating_nodes_delta(town: Node, wait_s: float) -> Dictionary:
	var blades_arr: Variant = town.call("get_all_windmill_blades_nodes") if town.has_method("get_all_windmill_blades_nodes") else []
	var wheels_arr: Variant = town.call("get_all_waterwheel_nodes") if town.has_method("get_all_waterwheel_nodes") else []

	var wm_q0: Array[Quaternion] = []
	if blades_arr is Array:
		for b in (blades_arr as Array):
			if b is Node3D and is_instance_valid(b):
				wm_q0.append((b as Node3D).quaternion)
			else:
				wm_q0.append(Quaternion.IDENTITY)

	var ww_q0: Array[Quaternion] = []
	if wheels_arr is Array:
		for w in (wheels_arr as Array):
			if w is Node3D and is_instance_valid(w):
				ww_q0.append((w as Node3D).quaternion)
			else:
				ww_q0.append(Quaternion.IDENTITY)

	await _wait_rt_seconds(wait_s)

	var wm_deltas: Array[float] = []
	if blades_arr is Array:
		for i in range((blades_arr as Array).size()):
			var b: Variant = (blades_arr as Array)[i]
			if b is Node3D and is_instance_valid(b) and i < wm_q0.size():
				var cur_q := (b as Node3D).quaternion
				var ang := 0.0 if wm_q0[i].is_equal_approx(cur_q) else rad_to_deg(wm_q0[i].angle_to(cur_q))
				wm_deltas.append(snappedf(absf(ang), 0.02))
			else:
				wm_deltas.append(0.0)

	var ww_deltas: Array[float] = []
	if wheels_arr is Array:
		for i in range((wheels_arr as Array).size()):
			var w: Variant = (wheels_arr as Array)[i]
			if w is Node3D and is_instance_valid(w) and i < ww_q0.size():
				var cur_q := (w as Node3D).quaternion
				var ang := 0.0 if ww_q0[i].is_equal_approx(cur_q) else rad_to_deg(ww_q0[i].angle_to(cur_q))
				ww_deltas.append(snappedf(absf(ang), 0.02))
			else:
				ww_deltas.append(0.0)

	return {
		"windmill_deltas_deg": wm_deltas,
		"waterwheel_deltas_deg": ww_deltas,
	}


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


func _wait_for_active_dialogue_runner(root: Node, timeout_s: float) -> Node:
	var deadline := Time.get_ticks_msec() + int(timeout_s * 1000.0)
	while Time.get_ticks_msec() < deadline:
		var r := _find_dialogue_runner(root)
		if r != null and bool(r.call("is_active")):
			return r
		await get_tree().process_frame
	return null


func _drive_dialogue_runner(runner: Node, choice_map: Dictionary) -> void:
	var guard := 0
	var last_nid := ""
	var stall_count := 0
	while is_instance_valid(runner) and bool(runner.call("is_active")) and guard < 160:
		guard += 1
		var nid := str(runner.call("get_current_node_id")) if runner.has_method("get_current_node_id") else ""
		if nid == last_nid and not nid.is_empty():
			stall_count += 1
			if stall_count > 12:
				_errors.append("DialogueRunner stalled on node '%s'" % nid)
				break
		else:
			stall_count = 0
			last_nid = nid
		await _wait_rt_seconds(0.06)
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


func _capture_milestone(filename: String) -> void:
	if _skip_screenshots or _captured_shots.has(filename):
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
		print("[VOXEL-R14-QA] Saved %s (%dx%d) err=%d" % [out_path, img.get_width(), img.get_height(), err])


func _vec3_arr(v: Vector3) -> Array[float]:
	return [snappedf(v.x, 0.003), snappedf(v.y, 0.003), snappedf(v.z, 0.003)]


func _finalize_and_quit() -> void:
	if not _skip_screenshots:
		for fn in [
			"01_int_tavern_inn.png",
			"02_int_blacksmith_forge.png",
			"03_int_granary_mill.png",
			"04_int_bakery.png",
			"05_int_herbalist_shop.png",
			"06_int_guild_hall.png",
			"07_int_windbell_chapel.png",
			"08_int_mayor_manor.png",
			"09_int_garrison_barracks.png",
			"10_int_townhouse_home.png",
			"11_exterior_door_prompt.png",
			"12_exit_return_town_preserved.png",
		]:
			if not FileAccess.file_exists(_out_dir.path_join(fn)):
				_errors.append("Missing required R14 screenshot: %s" % fn)

	var wall_s := float(Time.get_ticks_msec() - _start_ms) / 1000.0
	var report := {
		"overall_status": "PASS" if _errors.is_empty() else "FAIL",
		"mode": "voxel_r14_interiors_e2e",
		"wall_time_s": snappedf(wall_s, 0.01),
		"resolution": "1920x1080",
		"vsync_mode": "VSYNC_DISABLED",
		"exterior_doors_count": _exterior_doors_metrics.size(),
		"exterior_doors_verified": _exterior_doors_metrics,
		"interiors_verified_count": _interiors_metrics.size(),
		"interior_summary": _interior_summary,
		"interiors": _interiors_metrics,
		"cross_transition_preservation": _cross_metrics,
		"exterior_regression": {
			"town_fps_2_5s": _town_fps_metrics,
			"mia_priority_test": _mia_priority_metrics,
		},
		"screenshots_captured": _captured_shots.keys(),
		"errors": _errors,
	}

	var abs_rep := ProjectSettings.globalize_path(METRICS_JSON_PATH)
	DirAccess.make_dir_recursive_absolute(abs_rep.get_base_dir())
	var fa := FileAccess.open(abs_rep, FileAccess.WRITE)
	if fa != null:
		fa.store_string(JSON.stringify(report, "\t"))
		fa.close()

	print("[VOXEL-R14-QA] Complete in %.2fs | status=%s | errors=%d | report=%s" % [
		wall_s, report["overall_status"], _errors.size(), abs_rep
	])
	for err in _errors:
		push_error("[VOXEL-R14-QA-ERR] " + err)
	get_tree().quit(0 if _errors.is_empty() else 1)


func _fail_and_quit(reason: String) -> void:
	_errors.append(reason)
	_finalize_and_quit()
