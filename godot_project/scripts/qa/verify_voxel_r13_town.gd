extends Node
class_name VoxelR13TownVerifier

## Round 13 Grand Voxel Morningwind Town (T1, 112m x 104m) Complete 10-District + North Wheat Valley E2E QA Verifier.
## Run via: Godot_v4.7.2-stable_win64_console.exe --path godot_project -- --voxel-r13-town-e2e

const DELIVERABLES_DIR := "res://../deliverables/round13_grand_voxel_town"
const METRICS_JSON_PATH := "res://../deliverables/round13_grand_voxel_town/qa_metrics.json"
const REQUIRED_AREN_CLIPS := ["idle", "walk", "attack", "hit"]
const EXPECTED_ZONES := [
	"南门迎宾大道",
	"西南老酒馆",
	"西城铁匠水渠",
	"西北民居林荫巷",
	"中央风铃钟楼广场",
	"东南商业街与行会",
	"东城风铃礼拜堂",
	"东北上城高台",
	"北门卫戍广场",
	"镇北麦田牧道",
]

var _started: bool = false
var _skip_screenshots: bool = false
var _out_dir: String = ""
var _start_ms: int = 0
var _last_capture_msec: int = 0

var _connected_runners: Dictionary = {}
var _visited_scenes: Dictionary = {}
var _visited_cgs: Dictionary = {}
var _choices_seen: Array[Dictionary] = []
var _zones_observed: Dictionary = {}
var _captured_shots: Dictionary = {}
var _placeholder_hits: Array[Dictionary] = []
var _missing_exact_portraits: Array[Dictionary] = []
var _runner_last_placeholder_counts: Dictionary = {}
var _bubble_overlap_hits: Array[Dictionary] = []
var _bubble_oob_hits: Array[Dictionary] = []
var _errors: Array[String] = []

var _rotating_metrics: Dictionary = {}
var _aren_anim_metrics: Dictionary = {}
var _canal_bridges_metrics: Dictionary = {}
var _terrace_climb_metrics: Dictionary = {}
var _north_gate_metrics: Dictionary = {}
var _town_fps_stats: Dictionary = {}
var _spacing_metrics: Dictionary = {}
var _minimap_metrics: Dictionary = {}
var _overview_ash_metrics: Dictionary = {}
var _cg01_verified: bool = false


func _ready() -> void:
	if _has_cmdline_flag("--voxel-r13-town-e2e") or bool(GameState.get("is_voxel_r13_town_e2e")):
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

	await _run_r13_town_tour(town)


func _run_r13_town_tour(town: Node) -> void:
	print("[VOXEL-R13-QA] Starting Round 13 Grand Town (112x104) 10-District + North Valley E2E (story_mode=%s)" % str(GameState.story_mode))
	if not bool(GameState.story_mode):
		_errors.append("GameState.story_mode must be true for --voxel-r13-town-e2e")

	await _dismiss_title_overlay_if_visible(town)
	await _wait_rt_seconds(0.35)

	var player := town.get("player") as CharacterBody3D
	if player == null:
		_fail_and_quit("Missing Player CharacterBody3D in morningwind_plaza_voxel")
		return

	# Check initial spawn at SPAWN_SOUTH_POS = (0, 0, +45.5)
	var spawn_dist := player.global_position.distance_to(Vector3(0.0, 0.0, 45.5))
	if spawn_dist > 0.35:
		_errors.append("Expected initial spawn near (0, 0, 45.5), got %s" % str(player.global_position))

	_record_current_zone(town)
	_verify_aren_animations(town)
	await _verify_all_rotating_nodes(town)

	# -----------------------------------------------------------------------
	# District 1: South Welcome Avenue (South Gate + Caravans + Banner Arch)
	# -----------------------------------------------------------------------
	print("[VOXEL-R13-QA] District 1: South Welcome Avenue")
	await _move_waypoints(town, player, [Vector3(0.0, 0.0, 48.5)], false)
	await _wait_rt_seconds(0.45)
	_record_current_zone(town)
	await _capture_milestone("01_south_welcome_avenue.png")

	# -----------------------------------------------------------------------
	# Bridge #1 (South Tavern Bridge z=+24) -> District 2: Southwest Old Tavern
	# -----------------------------------------------------------------------
	print("[VOXEL-R13-QA] District 2: Cross South Tavern Bridge (z=+24) -> Southwest Old Tavern")
	await _move_waypoints(town, player, [
		Vector3(0.0, 0.0, 24.0),
		Vector3(-15.5, 0.0, 24.0),
	], true)

	var south_bridge_m := await _walk_across_bridge_and_sample(town, player, Vector3(-24.0, 0.0, 24.0), "south_tavern_bridge", -20.0)
	_canal_bridges_metrics["south_tavern_bridge"] = south_bridge_m
	print("[VOXEL-R13-QA] South Tavern Bridge: ", south_bridge_m)

	await _move_waypoints(town, player, [
		Vector3(-24.2, 0.0, 24.0),
		Vector3(-24.2, 0.0, 34.2),
		Vector3(-30.2, 0.0, 34.2),
	], true)
	await _wait_rt_seconds(0.45)
	_record_current_zone(town)
	await _capture_milestone("02_sw_tavern_courtyard.png")

	# -----------------------------------------------------------------------
	# Bridge #2 (Central Market Bridge z=0) -> District 3: West Canal Blacksmith & Dual Waterwheels
	# -----------------------------------------------------------------------
	print("[VOXEL-R13-QA] District 3: Return to East Bank -> Cross Central Market Bridge (z=0) -> West Canal & 2 Waterwheels")
	await _move_waypoints(town, player, [
		Vector3(-24.2, 0.0, 34.2),
		Vector3(-24.0, 0.0, 24.0),
		Vector3(-14.8, 0.0, 24.0),
		Vector3(-14.8, 0.0, 0.0),
	], true)

	var central_bridge_m := await _walk_across_bridge_and_sample(town, player, Vector3(-24.0, 0.0, 0.0), "central_market_bridge", -20.0)
	_canal_bridges_metrics["central_market_bridge"] = central_bridge_m
	print("[VOXEL-R13-QA] Central Market Bridge: ", central_bridge_m)

	await _move_waypoints(town, player, [
		Vector3(-24.0, 0.0, -2.6),
	], false)
	await _wait_rt_seconds(0.45)
	_record_current_zone(town)
	await _capture_milestone("03_west_canal_blacksmith_waterwheels.png")

	# -----------------------------------------------------------------------
	# District 4: Northwest Residential Pocket-Park & Tree-Lined Lane
	# -----------------------------------------------------------------------
	print("[VOXEL-R13-QA] District 4: Northwest Pocket Park & Lane")
	await _move_waypoints(town, player, [
		Vector3(-32.2, 0.0, -2.6),
		Vector3(-32.2, 0.0, -24.0),
		Vector3(-38.0, 0.0, -24.0),
		Vector3(-38.0, 0.0, -28.5),
	], true)
	await _wait_rt_seconds(0.45)
	_record_current_zone(town)
	await _capture_milestone("04_nw_pocket_park_lane.png")

	# -----------------------------------------------------------------------
	# Bridge #3 (North Mill Bridge z=-24) -> District 5: Central Clock-Tower Plaza + Morris (P0_S01)
	# -----------------------------------------------------------------------
	print("[VOXEL-R13-QA] District 5: Cross North Mill Bridge (z=-24) -> Central Clock-Tower Plaza & Morris")
	await _move_waypoints(town, player, [
		Vector3(-38.0, 0.0, -24.0),
		Vector3(-24.0, 0.0, -24.0),
	], true)

	var north_bridge_m := await _walk_across_bridge_and_sample(town, player, Vector3(-14.2, 0.0, -24.0), "north_mill_bridge", -20.0)
	_canal_bridges_metrics["north_mill_bridge"] = north_bridge_m
	print("[VOXEL-R13-QA] North Mill Bridge: ", north_bridge_m)

	await _move_waypoints(town, player, [
		Vector3(-14.2, 0.0, -14.0),
		Vector3(-3.2, 0.0, -14.0),
		Vector3(-3.2, 0.0, 2.5),
	], true)

	var morris_pos := town.call("get_npc_position", "morris") as Vector3
	var morris_approach := morris_pos + Vector3(-1.05, 0.0, 0.15)
	await _move_player_3d_to(town, player, morris_approach, false, 8.0)
	await _wait_rt_seconds(0.12)
	_record_current_zone(town)

	var morris_pre_m := Vector2(player.global_position.x - morris_pos.x, player.global_position.z - morris_pos.z).length()
	if town.has_method("trigger_interact"):
		town.call("trigger_interact")

	var town_runner := await _wait_for_active_dialogue_runner(town, 4.0)
	if town_runner == null:
		_errors.append("P0_S01 Beat 1 (Morris) DialogueRunner did not activate")
	else:
		await _wait_rt_seconds(0.32)
		var morris_post_m := Vector2(player.global_position.x - morris_pos.x, player.global_position.z - morris_pos.z).length()
		var sp_morris: Variant = town.call("get_last_dialogue_spacing") if town.has_method("get_last_dialogue_spacing") else {}
		_spacing_metrics["morris_pre_m"] = snappedf(morris_pre_m, 0.001)
		_spacing_metrics["morris_post_m"] = snappedf(morris_post_m, 0.001)
		_spacing_metrics["morris_stepped_back"] = bool((sp_morris as Dictionary).get("stepped_back", false)) if sp_morris is Dictionary else false
		if morris_pre_m < 1.35 and not bool(_spacing_metrics["morris_stepped_back"]):
			_errors.append("Morris polite step-back flag was false despite pre_m=%.3f" % morris_pre_m)
		if morris_post_m < 1.35:
			_errors.append("Morris polite dialogue spacing < 1.35m (pre=%.3f post=%.3f)" % [morris_pre_m, morris_post_m])

		await _drive_dialogue_runner(town_runner, {}, func(nid: String, _cg_id: String):
			if nid == "P0_S01_002":
				await _wait_rt_seconds(0.28)
				_audit_speech_bubble_layout(town, "P0_S01_002")
				await _capture_milestone("05_central_clock_tower_morris.png")
		)

	if str(GameState.prologue_stage) != "p0_s01_mia":
		_errors.append("Expected prologue_stage='p0_s01_mia' after Morris, got '%s'" % str(GameState.prologue_stage))

	# Sample 2.5s Sprint Roam FPS & DrawCalls in open central plaza corridor
	_town_fps_stats = await _sample_town_sprint_fps(town, player, 2.5)
	print("[VOXEL-R13-QA] Town 2.5s Sprint FPS: ", _town_fps_stats)

	# -----------------------------------------------------------------------
	# District 6: Southeast Commercial Street & Guild Hall + Mia Dialogue (P0_S01_010 + CG01)
	# -----------------------------------------------------------------------
	print("[VOXEL-R13-QA] District 6: Southeast Commercial Street & Guild Hall + Mia")
	var mia_pos := town.call("get_npc_position", "mia") as Vector3
	var mia_approach := mia_pos + Vector3(-1.05, 0.0, 0.14)
	await _move_waypoints(town, player, [
		Vector3(3.2, 0.0, 15.0),
		Vector3(15.0, 0.0, 15.0),
		mia_approach,
	], true)
	await _wait_rt_seconds(0.12)
	_record_current_zone(town)

	var mia_pre_m := Vector2(player.global_position.x - mia_pos.x, player.global_position.z - mia_pos.z).length()
	if town.has_method("trigger_interact"):
		town.call("trigger_interact")

	town_runner = await _wait_for_active_dialogue_runner(town, 4.0)
	if town_runner == null:
		_errors.append("P0_S01 Beat 2 (Mia) DialogueRunner did not activate")
	else:
		await _wait_rt_seconds(0.32)
		var mia_post_m := Vector2(player.global_position.x - mia_pos.x, player.global_position.z - mia_pos.z).length()
		var sp_mia: Variant = town.call("get_last_dialogue_spacing") if town.has_method("get_last_dialogue_spacing") else {}
		_spacing_metrics["mia_pre_m"] = snappedf(mia_pre_m, 0.001)
		_spacing_metrics["mia_post_m"] = snappedf(mia_post_m, 0.001)
		_spacing_metrics["mia_stepped_back"] = bool((sp_mia as Dictionary).get("stepped_back", false)) if sp_mia is Dictionary else false
		if mia_pre_m < 1.35 and not bool(_spacing_metrics["mia_stepped_back"]):
			_errors.append("Mia polite step-back flag was false despite pre_m=%.3f" % mia_pre_m)
		if mia_post_m < 1.35:
			_errors.append("Mia polite dialogue spacing < 1.35m (pre=%.3f post=%.3f)" % [mia_pre_m, mia_post_m])

		await _drive_dialogue_runner(town_runner, {"P0_S01_018": 1}, func(nid: String, cg_id: String):
			if nid == "P0_S01_010":
				await _wait_rt_seconds(0.28)
				_audit_speech_bubble_layout(town, "P0_S01_010")
				await _capture_milestone("06_se_commercial_guild_mia.png")
			elif cg_id == "cg_p0_01_mia_charm" and not _cg01_verified:
				if nid == "P0_S01_020a" or nid == "P0_S01_020b":
					await _wait_rt_seconds(0.32)
					_audit_cg_overlay_not_fallback(town, cg_id)
					_cg01_verified = true
		)

	if str(GameState.prologue_stage) != "p0_s02_north_gate":
		_errors.append("Expected prologue_stage='p0_s02_north_gate' after Mia, got '%s'" % str(GameState.prologue_stage))

	# Also verify Guild Square promenade & clear route north toward East Chapel
	await _move_waypoints(town, player, [
		Vector3(20.4, 0.0, 22.0),
		Vector3(28.5, 0.0, 27.5),
		Vector3(35.0, 0.0, 27.5),
		Vector3(28.5, 0.0, 27.5),
		Vector3(28.5, 0.0, 20.5),
		Vector3(20.4, 0.0, 20.5),
	], true)

	# -----------------------------------------------------------------------
	# District 7: East Windbell Chapel Forecourt
	# -----------------------------------------------------------------------
	print("[VOXEL-R13-QA] District 7: East Windbell Chapel")
	await _move_waypoints(town, player, [
		Vector3(20.4, 0.0, -2.0),
		Vector3(34.2, 0.0, -2.2),
	], true)
	await _wait_rt_seconds(0.45)
	_record_current_zone(town)
	await _capture_milestone("07_east_windbell_chapel.png")

	# -----------------------------------------------------------------------
	# District 8: Climb 0.04m Voxel Stone Stairs to Northeast +2.00m Terrace (Manor + Main Windmill)
	# -----------------------------------------------------------------------
	print("[VOXEL-R13-QA] District 8: Climbing 50-Step Voxel Stairs to NE +2.00m Terrace")
	await _move_waypoints(town, player, [
		Vector3(31.0, 0.0, -4.5),
		Vector3(27.0, 0.0, -10.0),
		Vector3(27.0, 0.0, -13.0),
	], true)

	var climb_start_y := player.global_position.y
	await _move_waypoints(town, player, [
		Vector3(27.0, 2.0, -20.5),
		Vector3(33.5, 2.0, -24.5),
	], true)
	await _wait_rt_seconds(0.45)
	_record_current_zone(town)

	var top_y := player.global_position.y
	var top_on_floor := player.is_on_floor()
	if top_y < 1.90:
		_errors.append("NE Terrace climb failed: player.y=%.3f < 1.90m" % top_y)
	if not top_on_floor:
		_errors.append("NE Terrace climb: player.is_on_floor() is false at y=%.3f" % top_y)

	await _capture_milestone("08_ne_terrace_manor_windmill.png")

	# Descend West 50-step stairs toward North Gate Garrison Plaza
	await _move_waypoints(town, player, [
		Vector3(22.0, 2.0, -24.5),
		Vector3(20.0, 2.0, -28.0),
		Vector3(12.0, 0.0, -28.0),
	], true)
	await _wait_rt_seconds(0.18)
	var bottom_y := player.global_position.y
	var bottom_on_floor := player.is_on_floor()
	if absf(bottom_y) > 0.12:
		_errors.append("NE Terrace west descent failed: player.y=%.3f (expected ~0.0m)" % bottom_y)
	if not bottom_on_floor:
		_errors.append("NE Terrace west descent: player.is_on_floor() is false at y=%.3f" % bottom_y)

	_terrace_climb_metrics = {
		"climb_start_y_m": snappedf(climb_start_y, 0.003),
		"terrace_top_y_m": snappedf(top_y, 0.003),
		"terrace_top_on_floor": top_on_floor,
		"descend_bottom_y_m": snappedf(bottom_y, 0.003),
		"descend_bottom_on_floor": bottom_on_floor,
	}
	print("[VOXEL-R13-QA] NE Terrace metrics: ", _terrace_climb_metrics)

	# -----------------------------------------------------------------------
	# District 9: North Gate Garrison Plaza (Barracks + Baron & Lina P0_S02)
	# -----------------------------------------------------------------------
	print("[VOXEL-R13-QA] District 9: North Gate Garrison Plaza (Baron & Lina P0_S02)")
	await _move_waypoints(town, player, [
		Vector3(12.0, 0.0, -32.0),
		Vector3(-5.2, 0.0, -32.0),
		Vector3(-5.2, 0.0, -39.5),
	], true)
	await _wait_rt_seconds(0.45)
	_record_current_zone(town)
	await _capture_milestone("09_north_gate_garrison_baron_lina.png")

	await _move_player_3d_to(town, player, Vector3(-2.6, 0.0, -42.6), true, 8.0)
	_record_current_zone(town)

	town_runner = await _wait_for_active_dialogue_runner(town, 2.5)
	if town_runner == null:
		if town.has_method("trigger_interact"):
			town.call("trigger_interact")
		town_runner = await _wait_for_active_dialogue_runner(town, 2.5)

	if town_runner == null:
		_errors.append("P0_S02 (North Gate) DialogueRunner did not activate")
	else:
		await _drive_dialogue_runner(town_runner, {"P0_S02_012": 0}, func(nid: String, _cg_id: String):
			if nid == "P0_S02_003":
				await _wait_rt_seconds(0.24)
				_audit_speech_bubble_layout(town, "P0_S02_003")
		)

	if str(GameState.prologue_stage) != "slice_free_roam":
		_errors.append("Expected prologue_stage='slice_free_roam' after P0_S02 (free exploration), got '%s'" % str(GameState.prologue_stage))

	# -----------------------------------------------------------------------
	# District 10: Pass Through North Gate -> Northern Wheat & Windmill Valley
	# -----------------------------------------------------------------------
	print("[VOXEL-R13-QA] District 10: Pass Through North Gate -> North Wheat Valley & Signpost")
	await _move_waypoints(town, player, [
		Vector3(0.0, 0.0, -48.0),
		Vector3(0.0, 0.0, -56.5),
	], true)
	await _wait_rt_seconds(0.45)
	_record_current_zone(town)
	await _capture_milestone("10_north_wheat_valley_windmills.png")

	# Walk further north past z <= -68.0 to the Signpost at z <= -73.0
	await _move_waypoints(town, player, [
		Vector3(0.0, 0.0, -68.5),
		Vector3(0.0, 0.0, -74.2),
	], true)
	await _wait_rt_seconds(0.25)
	_record_current_zone(town)

	var z_at_valley := player.global_position.z
	var stayed_in_town := _is_voxel_town_scene(get_tree().current_scene) and not bool(town.get("_exit_triggered"))
	if z_at_valley > -68.0:
		_errors.append("Failed walking through North Gate past z <= -68.0m: z=%.3f" % z_at_valley)
	if not stayed_in_town:
		_errors.append("Unexpectedly triggered scene transition when walking into North Wheat Valley")

	var prompt_panel := town.get("_prompt_panel") as Control
	var prompt_lbl := town.get("_prompt_lbl") as Label
	var signpost_ok := prompt_panel != null and prompt_panel.visible and prompt_lbl != null and prompt_lbl.text.contains("镇北荒野路牌")
	if not signpost_ok:
		_errors.append("Northern Wilds Signpost prompt did not appear at z <= -73.0 (z=%.3f, text='%s')" % [
			z_at_valley, prompt_lbl.text if prompt_lbl != null else ""
		])

	_north_gate_metrics = {
		"passed_through_gate": z_at_valley <= -68.0,
		"valley_z_reached": snappedf(z_at_valley, 0.003),
		"stayed_in_town_free_roam": stayed_in_town,
		"signpost_prompt_verified": signpost_ok,
	}

	# Step back slightly so signpost prompt panel hides cleanly before overview shots
	await _move_waypoints(town, player, [Vector3(0.0, 0.0, -64.0)], false)
	await _wait_rt_seconds(0.25)

	# -----------------------------------------------------------------------
	# Stage 11: [Tab] Minimap Toggle + [V] Grand Town Sunny Overview + [F9] Ash-Snow Overview
	# -----------------------------------------------------------------------
	print("[VOXEL-R13-QA] Stage 11: [Tab] Minimap, [V] Sunny Overview & [F9] Wind-Stop Ash-Snow Verification")
	var mm_init := bool(town.call("is_minimap_visible")) if town.has_method("is_minimap_visible") else false
	await _send_key_tap(KEY_TAB)
	await _wait_rt_seconds(0.15)
	var mm_after_1 := bool(town.call("is_minimap_visible")) if town.has_method("is_minimap_visible") else mm_init
	await _send_key_tap(KEY_TAB)
	await _wait_rt_seconds(0.15)
	var mm_after_2 := bool(town.call("is_minimap_visible")) if town.has_method("is_minimap_visible") else false

	_minimap_metrics = {
		"initial_visible": mm_init,
		"after_first_tab": mm_after_1,
		"after_second_tab": mm_after_2,
		"tab_toggle_ok": (mm_init == true and mm_after_1 == false and mm_after_2 == true),
	}
	if not bool(_minimap_metrics["tab_toggle_ok"]):
		_errors.append("Minimap [Tab] toggle failed: %s" % str(_minimap_metrics))

	# Press [V] to toggle aerial full-town overview
	await _send_key_tap(KEY_V)
	await _wait_rt_seconds(1.45)
	var overview_on := bool(town.call("is_overview_camera")) if town.has_method("is_overview_camera") else false
	if not overview_on:
		_errors.append("[V] failed to switch camera into overview mode")

	await _capture_milestone("11_overview_grand_town_sunny.png")

	# Press [F9] to trigger Chapter 4 Wind-Stop & Ash-Snow mode, wait 4.2s, verify all 5 windmills & 2 waterwheels stopped
	await _send_key_tap(KEY_F9)
	await _wait_rt_seconds(4.20)

	var env_rig := town.call("get_environment_rig") as Node if town.has_method("get_environment_rig") else null
	var ash_on := bool(env_rig.call("is_ash_snow_mode")) if (env_rig != null and env_rig.has_method("is_ash_snow_mode")) else false
	var wm_stopped := bool(env_rig.call("is_windmill_stopped")) if (env_rig != null and env_rig.has_method("is_windmill_stopped")) else false
	var wm_spd := float(env_rig.call("get_windmill_angular_speed_deg")) if (env_rig != null and env_rig.has_method("get_windmill_angular_speed_deg")) else -1.0
	var ww_spd := float(env_rig.call("get_waterwheel_angular_speed_deg")) if (env_rig != null and env_rig.has_method("get_waterwheel_angular_speed_deg")) else -1.0

	if not ash_on:
		_errors.append("[F9] failed to activate ash_snow_mode")
	if not wm_stopped or not is_zero_approx(wm_spd):
		_errors.append("Windmills did not stop after 4.2s of [F9] (stopped=%s speed=%.3f)" % [str(wm_stopped), wm_spd])
	if not is_zero_approx(ww_spd):
		_errors.append("Waterwheels did not stop after 4.2s of [F9] (speed=%.3f)" % ww_spd)

	# Physically measure ALL 5 windmills & BOTH 2 waterwheels over 0.45s to verify 0.0 deg drift
	var post_drift := await _measure_rotating_nodes_delta(town, 0.45)
	var wm_drifts: Array = post_drift.get("windmill_deltas_deg", [])
	var ww_drifts: Array = post_drift.get("waterwheel_deltas_deg", [])
	var max_wm_drift := 0.0
	for d in wm_drifts:
		max_wm_drift = maxf(max_wm_drift, float(d))
	var max_ww_drift := 0.0
	for d in ww_drifts:
		max_ww_drift = maxf(max_ww_drift, float(d))
	if max_wm_drift > 0.05:
		_errors.append("Windmills still drifted after stop (drifts=%s)" % str(wm_drifts))
	if max_ww_drift > 0.05:
		_errors.append("Waterwheels still drifted after stop (drifts=%s)" % str(ww_drifts))

	_overview_ash_metrics = {
		"overview_toggled_by_v": overview_on,
		"ash_snow_toggled_by_f9": ash_on,
		"windmill_stopped": wm_stopped,
		"windmill_speed_deg": snappedf(wm_spd, 0.001),
		"waterwheel_speed_deg": snappedf(ww_spd, 0.001),
		"post_stop_5_windmills_drift_deg": wm_drifts,
		"post_stop_2_waterwheels_drift_deg": ww_drifts,
	}

	await _capture_milestone("12_overview_grand_town_ash_snow.png")

	_finalize_and_quit()


# ---------------------------------------------------------------------------
# Verification & Navigation Helpers
# ---------------------------------------------------------------------------
func _verify_all_rotating_nodes(town: Node) -> void:
	var blades_arr: Variant = town.call("get_all_windmill_blades_nodes") if town.has_method("get_all_windmill_blades_nodes") else []
	var wheels_arr: Variant = town.call("get_all_waterwheel_nodes") if town.has_method("get_all_waterwheel_nodes") else []
	var deltas := await _measure_rotating_nodes_delta(town, 0.45)

	var wm_cnt := (blades_arr as Array).size() if blades_arr is Array else 0
	var ww_cnt := (wheels_arr as Array).size() if wheels_arr is Array else 0
	var wm_deltas: Array = deltas.get("windmill_deltas_deg", [])
	var ww_deltas: Array = deltas.get("waterwheel_deltas_deg", [])

	_rotating_metrics = {
		"windmill_count": wm_cnt,
		"windmill_deltas_deg_0_45s": wm_deltas,
		"waterwheel_count": ww_cnt,
		"waterwheel_deltas_deg_0_45s": ww_deltas,
	}

	if wm_cnt != 5:
		_errors.append("Expected 5 windmills in windmill_blades_all, found %d" % wm_cnt)
	for i in range(wm_deltas.size()):
		if float(wm_deltas[i]) < 6.0:
			_errors.append("Windmill #%d did not rotate cleanly (delta_deg=%.2f)" % [i + 1, float(wm_deltas[i])])
	if ww_cnt != 2:
		_errors.append("Expected 2 waterwheels in waterwheels_all, found %d" % ww_cnt)
	for i in range(ww_deltas.size()):
		if float(ww_deltas[i]) < 6.0:
			_errors.append("Waterwheel #%d did not rotate cleanly (delta_deg=%.2f)" % [i + 1, float(ww_deltas[i])])
	print("[VOXEL-R13-QA] Rotating nodes check: ", _rotating_metrics)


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


func _verify_aren_animations(town: Node) -> void:
	var ap := town.get("_player_anim") as AnimationPlayer
	if ap == null:
		_aren_anim_metrics = {"found": false}
		_errors.append("Missing Aren AnimationPlayer in morningwind_plaza_voxel")
		return
	var avail := ap.get_animation_list()
	var clips_found := {}
	var track_counts := {}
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

	_aren_anim_metrics = {
		"found": true,
		"clips_found": clips_found,
		"track_counts": track_counts,
		"missing_clips": missing,
		"unresolved_tracks": unresolved,
	}
	if not missing.is_empty():
		_errors.append("Aren missing required animation tracks: %s" % str(missing))
	if not unresolved.is_empty():
		_errors.append("Aren unresolved animation tracks: %s" % str(unresolved))


func _walk_across_bridge_and_sample(town: Node, player: CharacterBody3D, target: Vector3, bridge_label: String, crest_x: float) -> Dictionary:
	var min_y := 999.0
	var max_y := -999.0
	var crest_on_floor := false
	var start_ms := Time.get_ticks_msec()
	var max_ms := 8000

	while Time.get_ticks_msec() - start_ms < max_ms and is_instance_valid(town) and is_instance_valid(player):
		_record_current_zone(town)
		var dx := target.x - player.global_position.x
		var dz := target.z - player.global_position.z
		var dist := Vector2(dx, dz).length()
		if dist <= 0.16:
			break
		town.call("set_demo_input", Vector2(dx, dz).normalized(), false)
		await get_tree().process_frame
		var py := player.global_position.y
		min_y = minf(min_y, py)
		max_y = maxf(max_y, py)
		if absf(player.global_position.x - crest_x) <= 0.85 and player.is_on_floor():
			crest_on_floor = true

	town.call("set_demo_input", Vector2.ZERO, false)
	await get_tree().process_frame
	var end_y := player.global_position.y

	if max_y < 0.35:
		_errors.append("%s peak height too low: max_y=%.3f < 0.35m" % [bridge_label, max_y])
	if min_y < -0.05:
		_errors.append("Player dipped into canal during %s crossing: min_y=%.3f" % [bridge_label, min_y])
	if not crest_on_floor:
		_errors.append("Player was not grounded on %s crest (x≈%.1f)" % [bridge_label, crest_x])
	if absf(end_y) > 0.08:
		_errors.append("Player did not descend smoothly off %s: end_y=%.3f" % [bridge_label, end_y])

	return {
		"z_m": target.z,
		"min_y_m": snappedf(min_y, 0.003),
		"peak_y_m": snappedf(max_y, 0.003),
		"end_y_m": snappedf(end_y, 0.003),
		"crest_on_floor": crest_on_floor,
		"crossed_cleanly": max_y >= 0.35 and min_y >= -0.05 and crest_on_floor and absf(end_y) <= 0.08,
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
		_errors.append("Aren moved only %.2fm during 2.5s sprint (possible stuck/collision)" % total_dist)
	if not cam_ok:
		_errors.append("FollowCamera jump detected during sprint (max_cam_step=%.3fm)" % max_cam_step)
	if not grounded_ok:
		_errors.append("Aren Y drifted out of ground tolerance during sprint (max_abs_y=%.3fm)" % max_abs_y)
	if not _is_headless():
		if min_fps < 60.0:
			_errors.append("2.5s sprint min_fps %.1f < 60.0 gate" % min_fps)
		if avg_dc >= 350:
			_errors.append("2.5s sprint draw_calls %d >= 350 gate" % avg_dc)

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
	var last_pos := player.global_position
	var stall_ms := 0
	var prev_ms := start_ms

	while Time.get_ticks_msec() - start_ms < max_ms and is_instance_valid(town) and is_instance_valid(player):
		_record_current_zone(town)
		var runner := _find_dialogue_runner(town)
		if runner != null and bool(runner.call("is_active")):
			break
		var now_ms := Time.get_ticks_msec()
		var dt_ms := now_ms - prev_ms
		prev_ms = now_ms

		var dx := target.x - player.global_position.x
		var dz := target.z - player.global_position.z
		var dist := Vector2(dx, dz).length()
		if dist <= 0.18:
			break

		if player.global_position.distance_to(last_pos) < 0.008:
			stall_ms += dt_ms
			if stall_ms > 650:
				if dist <= 0.55:
					break
				_errors.append("Player stalled trying to reach %s (at %s, dist=%.2fm)" % [str(target), str(player.global_position), dist])
				break
		else:
			stall_ms = 0
		last_pos = player.global_position

		town.call("set_demo_input", Vector2(dx, dz).normalized(), sprint and dist > 0.70)
		await get_tree().process_frame

	if is_instance_valid(town) and town.has_method("set_demo_input"):
		town.call("set_demo_input", Vector2.ZERO, false)


func _record_current_zone(town: Node) -> void:
	var lbl := town.get("_zone_title_lbl") as Label
	if lbl != null:
		var txt := lbl.text.strip_edges()
		for ez in EXPECTED_ZONES:
			if txt.contains(ez):
				_zones_observed[ez] = true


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


# ---------------------------------------------------------------------------
# Dialogue, CG, Bubble & Title Helpers
# ---------------------------------------------------------------------------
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
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur.has_method("auto_advance_step") and cur.has_method("is_active"):
			return cur
		for ch in cur.get_children():
			stack.append(ch)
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
		_errors.append("Speech bubble not visible at milestone %s" % nid)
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
				_bubble_overlap_hits.append({
					"node_id": nid,
					"panel_rect": str(p_rect),
					"speaker_rect": str(rd.get("speaker_rect", Rect2())),
					"player_rect": str(rd.get("player_rect", Rect2())),
				})
			if p_rect.has_area() and not vp_rect.encloses(p_rect):
				_bubble_oob_hits.append({"node_id": nid, "panel_rect": str(p_rect), "viewport": str(vp_rect)})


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


func _drive_dialogue_runner(runner: Node, choice_map: Dictionary, on_node_cb: Callable) -> void:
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

		var dwell := 0.08
		if waiting_choice:
			dwell = 0.20
		elif not cg_id.is_empty():
			dwell = 0.20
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
		_last_capture_msec = Time.get_ticks_msec()
		print("[VOXEL-R13-QA] Saved %s (%dx%d) err=%d" % [out_path, img.get_width(), img.get_height(), err])


func _finalize_and_quit() -> void:
	for ez in EXPECTED_ZONES:
		if not _zones_observed.has(ez):
			_errors.append("Zone plaque never updated to '%s'" % ez)

	if not _visited_scenes.has("P0_S01") or not _visited_scenes.has("P0_S02"):
		_errors.append("Expected both P0_S01 and P0_S02 visited, got %s" % str(_visited_scenes.keys()))
	if not _cg01_verified:
		_errors.append("cg_p0_01_mia_charm not verified visible without fallback")

	if not _skip_screenshots:
		for fn in [
			"01_south_welcome_avenue.png",
			"02_sw_tavern_courtyard.png",
			"03_west_canal_blacksmith_waterwheels.png",
			"04_nw_pocket_park_lane.png",
			"05_central_clock_tower_morris.png",
			"06_se_commercial_guild_mia.png",
			"07_east_windbell_chapel.png",
			"08_ne_terrace_manor_windmill.png",
			"09_north_gate_garrison_baron_lina.png",
			"10_north_wheat_valley_windmills.png",
			"11_overview_grand_town_sunny.png",
			"12_overview_grand_town_ash_snow.png",
		]:
			if not FileAccess.file_exists(_out_dir.path_join(fn)):
				_errors.append("Missing required R13 screenshot: %s" % fn)

	if _placeholder_hits.size() > 0:
		_errors.append("Placeholder portrait/CG hits detected: %d" % _placeholder_hits.size())
	if _missing_exact_portraits.size() > 0:
		_errors.append("Missing exact portrait PNGs: %d" % _missing_exact_portraits.size())
	if _bubble_overlap_hits.size() > 0:
		_errors.append("Speech bubble overlapped speaker or player: %s" % str(_bubble_overlap_hits))
	if _bubble_oob_hits.size() > 0:
		_errors.append("Speech bubble out of 1920x1080 bounds: %s" % str(_bubble_oob_hits))

	var wall_s := float(Time.get_ticks_msec() - _start_ms) / 1000.0
	var report := {
		"overall_status": "PASS" if _errors.is_empty() else "FAIL",
		"mode": "voxel_r13_town_e2e",
		"wall_time_s": snappedf(wall_s, 0.01),
		"resolution": "1920x1080",
		"rotating_nodes": _rotating_metrics,
		"aren_animation_tracks": _aren_anim_metrics,
		"zone_plaques_visited": _zones_observed.keys(),
		"zone_plaques_count": _zones_observed.size(),
		"canal_bridges_walk": _canal_bridges_metrics,
		"ne_terrace_climb": _terrace_climb_metrics,
		"north_gate_passthrough": _north_gate_metrics,
		"town_fps_2_5s": _town_fps_stats,
		"dialogue_polite_spacing": {
			"morris_pre_m": _spacing_metrics.get("morris_pre_m", 0.0),
			"morris_post_m": _spacing_metrics.get("morris_post_m", 0.0),
			"morris_stepped_back": _spacing_metrics.get("morris_stepped_back", false),
			"mia_pre_m": _spacing_metrics.get("mia_pre_m", 0.0),
			"mia_post_m": _spacing_metrics.get("mia_post_m", 0.0),
			"mia_stepped_back": _spacing_metrics.get("mia_stepped_back", false),
			"bubble_overlap_count": _bubble_overlap_hits.size(),
			"bubble_oob_count": _bubble_oob_hits.size(),
		},
		"cg01_verified": _cg01_verified,
		"minimap_tab_toggle": _minimap_metrics,
		"overview_and_ash_snow": _overview_ash_metrics,
		"visited_scenes": _visited_scenes.keys(),
		"visited_cgs": _visited_cgs.keys(),
		"choices_seen": _choices_seen,
		"placeholder_hits_count": _placeholder_hits.size(),
		"missing_exact_portraits_count": _missing_exact_portraits.size(),
		"screenshots_captured": _captured_shots.keys(),
		"errors": _errors,
	}

	var abs_rep := ProjectSettings.globalize_path(METRICS_JSON_PATH)
	DirAccess.make_dir_recursive_absolute(abs_rep.get_base_dir())
	var fa := FileAccess.open(abs_rep, FileAccess.WRITE)
	if fa != null:
		fa.store_string(JSON.stringify(report, "\t"))
		fa.close()

	print("[VOXEL-R13-QA] Complete in %.2fs | status=%s | errors=%d | report=%s" % [
		wall_s, report["overall_status"], _errors.size(), abs_rep
	])
	for err in _errors:
		push_error("[VOXEL-R13-QA-ERR] " + err)
	get_tree().quit(0 if _errors.is_empty() else 1)


func _fail_and_quit(reason: String) -> void:
	_errors.append(reason)
	_finalize_and_quit()
