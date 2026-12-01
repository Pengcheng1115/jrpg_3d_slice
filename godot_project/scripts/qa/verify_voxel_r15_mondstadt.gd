extends Node
class_name VoxelR15MondstadtVerifier

## Round 15 Mondstadt-Style 4-Tier Vertical Hill Town (112x108m) + 14 Dual-Story Interiors 1080p E2E QA Verifier.
## Run via: Godot_v4.7.2-stable_win64_console.exe --path godot_project -- --voxel-r15-mondstadt-e2e

const DELIVERABLES_DIR := "res://../deliverables/round15_mondstadt_town"
const METRICS_JSON_PATH := "res://../deliverables/round15_mondstadt_town/qa_metrics.json"
const INTERIOR_STAGE_Y := -80.0
const REQUIRED_AREN_CLIPS := ["idle", "walk", "attack", "hit"]

const EXPECTED_ZONES := [
	"南门迎宾大道",
	"南郊迎宾商道",
	"中城喷泉钟楼广场",
	"上城大圣堂圣台",
	"上城风车峰丘",
	"东翼炼金星象台",
	"东南商业与行会街",
	"西南老酒馆街区",
	"西城水渠铁匠磨坊",
	"西翼骑士团高台",
	"西丘风车高台",
	"北门卫戍内坪",
	"镇北麦田风车谷",
]

## Exact 16-door physical traversal loop starting from North Gate Plaza (-4.4, 0, -37.0) after P0_S02 & Valley tour.
## Orders the 14 unique interior showcase captures in architectural order (`int_01`..`int_14`) while walking every door physically!
const DOOR_TOUR_SPECS := [
	{
		"door_uid": "garrison_barracks",
		"interior_id": "garrison_barracks",
		"shot": "int_12_garrison_barracks.png",
		"ext_waypoints": [
			Vector3(0.0, 0.0, -40.5),
			Vector3(-4.4, 0.0, -37.0),
		],
		"int_walk": [
			Vector3(0.45, -80.0, 2.40),
			Vector3(0.45, -80.0, 1.15),
			Vector3(-1.60, -80.0, 1.15),
			Vector3(-1.60, -80.0, -2.80),
			Vector3(0.0, -80.0, -2.95),
		],
		"int_return": [
			Vector3(-1.60, -80.0, -2.80),
			Vector3(-1.60, -80.0, 1.15),
			Vector3(0.0, -80.0, 2.60),
		],
		"inspect_target": Vector3(0.0, -80.0, -2.95),
		"face_pos": Vector3(0.0, -80.0, -4.0),
	},
	{
		"door_uid": "knights_library_hq",
		"interior_id": "knights_library_hq",
		"shot": "int_02_knights_library_hq.png",
		"capture_ext_prompt_shot": "int_15_exterior_door_prompt.png",
		"ext_prompt_stand": Vector3(-38.0, 2.4, -23.75),
		"ext_waypoints": [
			Vector3(-7.8, 0.0, -34.0),
			Vector3(-15.5, 0.0, -28.0),
			Vector3(-22.90, 0.0, -28.0),
			Vector3(-22.90, 0.0, -30.5),
			Vector3(-25.5, 0.0, -30.5),
			Vector3(-25.5, 2.4, -37.8),
			Vector3(-29.0, 2.4, -39.0),
			Vector3(-29.0, 2.4, -20.5),
			Vector3(-38.0, 2.4, -20.5),
		],
		"use_room_stairs": true,
		"int_pre_stair": [Vector3(5.48, -80.0, 4.95)],
		"int_post_upper_pose": [Vector3(-0.20, -77.20, -4.10)],
		"inspect_target": Vector3(-0.20, -77.20, -4.10),
		"face_pos": Vector3(0.0, -79.20, 0.0),
	},
	{
		"door_uid": "blacksmith_forge",
		"interior_id": "blacksmith_forge",
		"shot": "int_08_blacksmith_forge.png",
		"ext_waypoints": [
			Vector3(-38.0, 2.4, -20.5),
			Vector3(-39.0, 2.4, -18.0),
			Vector3(-39.0, 2.4, -11.2),
			Vector3(-39.0, 0.0, -3.5),
			Vector3(-36.0, 0.0, -1.0),
			Vector3(-27.86, 0.0, -1.0),
		],
		"int_walk": [
			Vector3(0.0, -80.0, 2.20),
			Vector3(-1.35, -80.0, 0.80),
			Vector3(-1.35, -80.0, -2.05),
		],
		"int_pose": [
			Vector3(0.40, -80.0, 0.40),
		],
		"int_return": [
			Vector3(0.0, -80.0, 2.20),
		],
		"inspect_target": Vector3(-1.35, -80.0, -2.05),
		"face_pos": Vector3(-0.60, -80.0, -3.50),
	},
	{
		"door_uid": "granary_mill",
		"interior_id": "granary_mill",
		"shot": "int_09_granary_mill.png",
		"ext_waypoints": [
			Vector3(-31.5, 0.0, 2.0),
			Vector3(-31.5, 0.0, 14.2),
			Vector3(-25.72, 0.0, 14.2),
		],
		"use_room_stairs": true,
		"int_pre_stair": [Vector3(0.0, -80.0, 2.20), Vector3(3.60, -80.0, 2.20)],
		"int_post_upper_pose": [Vector3(-0.85, -78.60, -2.55)],
		"inspect_target": Vector3(-0.85, -78.60, -2.55),
		"face_pos": Vector3(0.0, -77.50, -4.20),
		"measure_gears": true,
		"expected_gear_count": 1,
	},
	{
		"door_uid": "townhouse_home_a_sw",
		"interior_id": "townhouse_home_a",
		"shot": "int_13_townhouse_home_a.png",
		"ext_waypoints": [
			Vector3(-31.5, 0.0, 14.5),
			Vector3(-31.5, 0.0, 22.0),
			Vector3(-37.5, 0.0, 26.0),
			Vector3(-37.5, 0.0, 29.2),
			Vector3(-43.58, 0.0, 29.2),
		],
		"use_room_stairs": true,
		"int_pre_stair": [Vector3(3.70, -80.0, 2.85)],
		"int_post_upper_pose": [Vector3(-0.60, -77.80, -2.45)],
		"inspect_target": Vector3(-0.60, -77.80, -2.45),
		"face_pos": Vector3(-2.0, -78.80, -3.50),
	},
	{
		"door_uid": "tavern_inn",
		"interior_id": "tavern_inn",
		"shot": "int_05_tavern_inn.png",
		"ext_waypoints": [
			Vector3(-43.58, 0.0, 35.5),
			Vector3(-34.32, 0.0, 35.5),
		],
		"use_room_stairs": true,
		"int_pre_stair": [Vector3(0.0, -80.0, 4.10), Vector3(4.88, -80.0, 4.10)],
		"int_post_upper_pose": [Vector3(1.50, -77.40, -2.55), Vector3(-0.90, -77.40, -2.55)],
		"int_post_upper_return": [Vector3(-0.90, -77.40, -2.55), Vector3(1.50, -77.40, -2.55)],
		"inspect_target": Vector3(-0.90, -77.40, -3.15),
		"face_pos": Vector3(-2.50, -79.20, -3.20),
	},
	{
		"door_uid": "townhouse_home_b_sw",
		"interior_id": "townhouse_home_b",
		"shot": "int_14_townhouse_home_b.png",
		"ext_waypoints": [
			Vector3(-36.5, 0.0, 35.8),
			Vector3(-41.42, 0.0, 35.8),
			Vector3(-41.42, 0.0, 41.2),
		],
		"test_dais": true,
		"int_walk": [
			Vector3(0.0, -80.0, 2.20),
			Vector3(-1.05, -80.0, 1.35),
			Vector3(-1.05, -79.64, 0.15),
			Vector3(-2.65, -79.64, 0.10),
			Vector3(-2.65, -79.64, -1.55),
		],
		"int_return": [
			Vector3(-2.65, -79.64, 0.10),
			Vector3(-1.05, -79.64, 0.15),
			Vector3(-1.05, -80.0, 1.35),
			Vector3(0.0, -80.0, 2.20),
		],
		"inspect_target": Vector3(-2.65, -79.64, -1.55),
		"face_pos": Vector3(-1.10, -79.64, -2.50),
	},
	{
		"door_uid": "townhouse_home_b_south",
		"interior_id": "townhouse_home_b",
		"shot": "",
		"ext_waypoints": [
			Vector3(-41.42, 0.0, 35.5),
			Vector3(-34.5, 0.0, 35.5),
			Vector3(-29.0, 0.0, 29.5),
			Vector3(-25.0, 0.0, 24.0),
			Vector3(-15.5, 0.0, 24.0),
			Vector3(-9.2, 0.0, 24.0),
			Vector3(-9.2, 0.0, 40.08),
		],
		"int_walk": [
			Vector3(0.0, -80.0, 2.20),
			Vector3(2.35, -80.0, -2.55),
		],
		"int_return": [
			Vector3(0.0, -80.0, 2.20),
		],
		"inspect_target": Vector3(2.35, -80.0, -2.55),
		"face_pos": Vector3(0.0, -80.0, -3.50),
	},
	{
		"door_uid": "townhouse_home_a_se",
		"interior_id": "townhouse_home_a",
		"shot": "",
		"ext_waypoints": [
			Vector3(-9.2, 0.0, 22.8),
			Vector3(16.0, 0.0, 22.8),
			Vector3(16.0, 0.0, 38.5),
			Vector3(28.0, 0.0, 43.5),
			Vector3(34.0, 0.0, 46.5),
			Vector3(40.5, 0.0, 46.5),
			Vector3(40.5, 0.0, 41.5),
			Vector3(45.58, 0.0, 41.5),
		],
		"int_walk": [
			Vector3(0.0, -80.0, 2.20),
			Vector3(-2.75, -80.0, -0.45),
		],
		"int_return": [
			Vector3(0.0, -80.0, 2.20),
		],
		"inspect_target": Vector3(-2.75, -80.0, -0.45),
		"face_pos": Vector3(-4.0, -80.0, -1.0),
	},
	{
		"door_uid": "guild_hall",
		"interior_id": "guild_hall",
		"shot": "int_06_guild_hall.png",
		"ext_waypoints": [
			Vector3(40.5, 0.0, 41.5),
			Vector3(38.0, 0.0, 36.5),
			Vector3(38.0, 0.0, 31.4),
		],
		"use_room_stairs": true,
		"int_pre_stair": [Vector3(0.0, -80.0, 3.20), Vector3(5.02, -80.0, 3.20)],
		"int_post_upper_pose": [Vector3(0.0, -77.40, -3.15)],
		"inspect_target": Vector3(0.0, -77.40, -3.15),
		"face_pos": Vector3(0.0, -79.20, 0.0),
	},
	{
		"door_uid": "bakery",
		"interior_id": "bakery",
		"shot": "int_10_bakery.png",
		"ext_waypoints": [
			Vector3(38.0, 0.0, 34.5),
			Vector3(28.5, 0.0, 34.5),
			Vector3(26.5, 0.0, 31.5),
			Vector3(25.6, 0.0, 28.8),
		],
		"int_walk": [
			Vector3(0.0, -80.0, 2.00),
			Vector3(-0.15, -80.0, 0.70),
		],
		"int_pose": [
			Vector3(0.65, -80.0, 0.90),
		],
		"int_return": [
			Vector3(0.0, -80.0, 2.20),
		],
		"inspect_target": Vector3(-0.15, -80.0, 0.70),
		"face_pos": Vector3(-0.15, -80.0, -2.50),
	},
	{
		"door_uid": "herbalist_shop",
		"interior_id": "herbalist_shop",
		"shot": "int_11_herbalist_shop.png",
		"ext_waypoints": [
			Vector3(25.8, 0.0, 29.8),
			Vector3(29.8, 0.0, 29.5),
			Vector3(31.5, 0.0, 23.0),
			Vector3(35.5, 0.0, 22.8),
			Vector3(35.5, 2.4, 14.8),
			Vector3(30.24, 2.4, 11.2),
		],
		"int_walk": [
			Vector3(0.40, -80.0, 2.20),
			Vector3(1.80, -80.0, 0.60),
			Vector3(1.80, -80.0, -2.40),
			Vector3(0.0, -80.0, -2.55),
		],
		"int_pose": [
			Vector3(1.80, -80.0, -2.40),
			Vector3(1.80, -80.0, 0.60),
			Vector3(0.30, -80.0, 1.35),
		],
		"int_return": [
			Vector3(0.40, -80.0, 2.40),
		],
		"inspect_target": Vector3(0.0, -80.0, -2.55),
		"face_pos": Vector3(-1.50, -80.0, -3.50),
	},
	{
		"door_uid": "alchemy_observatory",
		"interior_id": "alchemy_observatory",
		"shot": "int_03_alchemy_observatory.png",
		"ext_waypoints": [
			Vector3(34.5, 2.4, 1.5),
			Vector3(36.4, 2.4, -1.5),
		],
		"capture_inspect_popup_shot": "int_16_inspect_popup.png",
		"int_walk": [
			Vector3(0.0, -80.0, 3.60),
			Vector3(1.60, -80.0, 2.25),
			Vector3(0.0, -80.0, 1.05),
		],
		"int_pose": [
			Vector3(-1.75, -80.0, 1.55),
		],
		"int_return": [
			Vector3(-1.65, -80.0, 3.40),
			Vector3(0.0, -80.0, 3.80),
		],
		"inspect_target": Vector3(0.0, -80.0, 1.05),
		"face_pos": Vector3(0.0, -79.0, -0.55),
	},
	{
		"door_uid": "mayor_manor",
		"interior_id": "mayor_manor",
		"shot": "int_07_mayor_manor.png",
		"ext_waypoints": [
			Vector3(36.2, 2.4, -11.5),
			Vector3(36.2, 5.2, -20.2),
			Vector3(41.765, 5.2, -21.5),
		],
		"use_room_stairs": true,
		"int_pre_stair": [Vector3(4.98, -80.0, 2.90)],
		"int_post_upper_pose": [Vector3(-1.60, -77.40, -2.95)],
		"inspect_target": Vector3(-1.60, -77.40, -2.95),
		"face_pos": Vector3(0.0, -79.20, 0.0),
	},
	{
		"door_uid": "grand_cathedral",
		"interior_id": "grand_cathedral",
		"shot": "int_01_grand_cathedral.png",
		"ext_waypoints": [
			Vector3(39.5, 5.2, -20.5),
			Vector3(35.5, 5.2, -20.5),
			Vector3(35.5, 5.2, -25.8),
			Vector3(26.0, 5.2, -27.2),
			Vector3(26.0, 5.2, -30.2),
		],
		"use_room_stairs": true,
		"int_pre_stair": [Vector3(0.0, -80.0, 4.30), Vector3(5.70, -80.0, 4.30)],
		"int_post_upper_pose": [Vector3(-0.20, -77.20, -4.30)],
		"inspect_target": Vector3(-0.20, -77.20, -4.30),
		"face_pos": Vector3(-0.20, -76.50, -5.60),
	},
	{
		"door_uid": "clock_tower_gears",
		"interior_id": "clock_tower_gears",
		"shot": "int_04_clock_tower_gears.png",
		"ext_waypoints": [
			Vector3(26.0, 5.2, -29.0),
			Vector3(21.0, 5.2, -29.5),
			Vector3(16.5, 5.2, -28.0),
			Vector3(13.6, 5.2, -22.8),
			Vector3(5.2, 2.4, -22.8),
			Vector3(3.0, 2.4, -22.8),
			Vector3(3.0, 2.4, -12.5),
			Vector3(-6.5, 2.4, -12.5),
			Vector3(-7.2, 2.4, -5.5),
		],
		"use_room_stairs": true,
		"int_pre_stair": [Vector3(-0.65, -80.0, 2.75)],
		"int_post_upper_pose": [Vector3(-3.25, -77.20, -2.55)],
		"inspect_target": Vector3(-3.25, -77.20, -2.55),
		"face_pos": Vector3(1.10, -76.20, -4.25),
		"measure_gears": true,
		"expected_gear_count": 2,
	},
]

var _started: bool = false
var _skip_screenshots: bool = false
var _out_dir: String = ""
var _start_ms: int = 0
var _errors: Array[String] = []
var _captured_shots: Dictionary = {}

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

var _aren_anim_metrics: Dictionary = {}
var _rotating_outdoor_metrics: Dictionary = {}
var _climb_metrics: Dictionary = {}
var _bridges_metrics: Dictionary = {}
var _morris_metrics: Dictionary = {}
var _mia_metrics: Dictionary = {}
var _north_valley_metrics: Dictionary = {}
var _minimap_metrics: Dictionary = {}
var _overview_ash_metrics: Dictionary = {}
var _outdoor_fps_metrics: Dictionary = {}
var _cg01_verified: bool = false

var _exterior_doors_metrics: Dictionary = {}
var _interiors_metrics: Dictionary = {}
var _interior_summary: Dictionary = {}
var _interior_gears_metrics: Dictionary = {}
var _cross_metrics: Dictionary = {}


func _ready() -> void:
	if _has_cmdline_flag("--voxel-r15-mondstadt-e2e") or bool(GameState.get("is_voxel_r15_mondstadt_e2e")):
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

	await _run_r15_mondstadt_e2e(town)


func _run_r15_mondstadt_e2e(town: Node) -> void:
	print("[VOXEL-R15-QA] Starting Round 15 Mondstadt 4-Tier Town + 14 Dual-Story Interiors E2E (story_mode=%s)" % str(GameState.story_mode))
	if not bool(GameState.story_mode):
		_errors.append("GameState.story_mode must be true for --voxel-r15-mondstadt-e2e")

	await _dismiss_title_overlay_if_visible(town)
	await _wait_rt_seconds(0.35)

	var player := town.get("player") as CharacterBody3D
	if player == null:
		_fail_and_quit("Missing Player CharacterBody3D in morningwind_plaza_voxel")
		return

	var wps_raw: Variant = town.call("get_stair_climb_waypoints") if town.has_method("get_stair_climb_waypoints") else {}
	var stair_wps: Dictionary = wps_raw as Dictionary if (wps_raw is Dictionary) else {}
	if stair_wps.is_empty():
		_fail_and_quit("get_stair_climb_waypoints() returned empty dictionary")
		return

	# Check initial spawn at south_spawn = (0, 0, +47.0)
	var south_spawn: Vector3 = stair_wps.get("south_spawn", Vector3(0.0, 0.0, 47.0)) as Vector3
	var spawn_dist := player.global_position.distance_to(south_spawn)
	if spawn_dist > 0.35:
		_errors.append("Expected initial spawn near %s, got %s" % [str(south_spawn), str(player.global_position)])

	_record_current_zone(town)
	_verify_aren_animations(town)
	await _verify_outdoor_rotating_nodes(town)

	# -------------------------------------------------------------------------
	# Part 1A: South Suburbs trigger + South Gate uphill view (ext_01)
	# -------------------------------------------------------------------------
	print("[VOXEL-R15-QA] Part 1A: South Suburbs & South Gate uphill view")
	await _move_waypoints(town, player, [Vector3(0.0, 0.0, 55.6)], false)
	await _wait_rt_seconds(0.25)
	_record_current_zone(town)
	await _move_waypoints(town, player, [Vector3(0.0, 0.0, 48.2)], false)
	await _wait_rt_seconds(0.25)
	_record_current_zone(town)
	await _move_waypoints(town, player, [Vector3(0.0, 0.0, 31.0)], false)
	await _wait_rt_seconds(0.45)
	_record_current_zone(town)
	await _capture_milestone("ext_01_south_gate_hill_view.png")

	# -------------------------------------------------------------------------
	# Part 1B: 2.5s Outdoor Sprint FPS & DrawCalls on South Welcome Avenue
	# -------------------------------------------------------------------------
	print("[VOXEL-R15-QA] Part 1B: Outdoor 2.5s Sprint FPS & DrawCalls")
	_outdoor_fps_metrics = await _sample_town_sprint_fps(town, player, 2.5, 0.0)
	print("[VOXEL-R15-QA] Outdoor 2.5s Sprint: ", _outdoor_fps_metrics)

	# -------------------------------------------------------------------------
	# Part 1C: Climb Tier 1 Central Plaza (+2.40m) -> Morris P0_S01 (ext_02)
	# -------------------------------------------------------------------------
	print("[VOXEL-R15-QA] Part 1C: Climb Central Grand Stair -> Tier 1 (+2.40m) & Morris P0_S01")
	var t1_start: Vector3 = stair_wps["tier1_start"] as Vector3
	var t1_top: Vector3 = stair_wps["tier1_top"] as Vector3
	await _move_waypoints(town, player, [t1_start, t1_top], true)
	await _wait_rt_seconds(0.20)
	_record_current_zone(town)
	var t1_y := player.global_position.y
	var t1_on_floor := player.is_on_floor()
	var t1_ok := t1_y >= 2.30 and t1_on_floor
	if not t1_ok:
		_errors.append("Tier 1 climb failed: y=%.3f on_floor=%s" % [t1_y, str(t1_on_floor)])

	var morris_pos := town.call("get_npc_position", "morris") as Vector3
	if absf(morris_pos.y - 2.40) > 0.15:
		_errors.append("Morris expected at y=+2.40m, got %s" % str(morris_pos))
	var morris_approach := morris_pos + Vector3(-1.05, 0.0, 0.15)
	await _move_player_3d_to(town, player, morris_approach, false, 8.0)
	await _wait_rt_seconds(0.14)
	_record_current_zone(town)

	var morris_pre_m := Vector2(player.global_position.x - morris_pos.x, player.global_position.z - morris_pos.z).length()
	town.call("trigger_interact")
	var runner := await _wait_for_active_dialogue_runner(town, 4.0)
	if runner == null:
		_errors.append("P0_S01 Beat 1 (Morris) DialogueRunner did not activate")
	else:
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
				await _capture_milestone("ext_02_tier1_fountain_clock_morris.png")
		)

	_morris_metrics["stage_after"] = str(GameState.prologue_stage)
	if str(GameState.prologue_stage) != "p0_s01_mia":
		_errors.append("Expected prologue_stage='p0_s01_mia' after Morris, got '%s'" % str(GameState.prologue_stage))

	# -------------------------------------------------------------------------
	# Part 1D: Climb Tier 2 Sacred Terrace (+5.20m) & Tier 3 Windmill Peak (+6.40m)
	# -------------------------------------------------------------------------
	print("[VOXEL-R15-QA] Part 1D: Climb Tier 2 (+5.20m) Cathedral & Tier 3 (+6.40m) Windmill Peak")
	var t2_app: Vector3 = stair_wps["tier2_approach"] as Vector3
	var t2_start: Vector3 = stair_wps["tier2_start"] as Vector3
	var t2_top: Vector3 = stair_wps["tier2_top"] as Vector3
	await _move_waypoints(town, player, [
		Vector3(3.0, 2.4, -10.5),
		t2_app,
		t2_start,
		t2_top,
	], true)
	await _wait_rt_seconds(0.20)
	_record_current_zone(town)
	var t2_y := player.global_position.y
	var t2_on_floor := player.is_on_floor()
	var t2_ok := t2_y >= 5.10 and t2_on_floor
	if not t2_ok:
		_errors.append("Tier 2 climb failed: y=%.3f on_floor=%s" % [t2_y, str(t2_on_floor)])

	await _move_waypoints(town, player, [Vector3(21.5, 5.2, -19.5)], true)
	await _wait_rt_seconds(0.45)
	_record_current_zone(town)
	await _capture_milestone("ext_03_tier2_cathedral_monument.png")

	var t3_start: Vector3 = stair_wps["tier3_start"] as Vector3
	var t3_top: Vector3 = stair_wps["tier3_top"] as Vector3
	await _move_waypoints(town, player, [
		Vector3(21.5, 5.2, -17.5),
		Vector3(31.5, 5.2, -17.5),
		Vector3(31.5, 5.2, -25.8),
		Vector3(35.8, 5.2, -25.8),
		Vector3(35.8, 5.2, -29.5),
		Vector3(38.5, 5.2, -33.5),
		t3_start,
		t3_top,
	], true)
	await _wait_rt_seconds(0.35)
	_record_current_zone(town)
	var t3_y := player.global_position.y
	var t3_on_floor := player.is_on_floor()
	var t3_ok := t3_y >= 6.30 and t3_on_floor
	if not t3_ok:
		_errors.append("Tier 3 peak climb failed: y=%.3f on_floor=%s" % [t3_y, str(t3_on_floor)])

	await _capture_milestone("ext_04_tier3_windmill_manor.png")

	# -------------------------------------------------------------------------
	# Part 1E: East Wing Alchemy Observatory & Herbalist (+2.40m) -> SE Mia (0.0m)
	# -------------------------------------------------------------------------
	print("[VOXEL-R15-QA] Part 1E: East Wing Observatory/Herbalist (+2.40m) & SE Mia Priority")
	var e2_top: Vector3 = stair_wps["east_to_tier2_top"] as Vector3
	var e2_start: Vector3 = stair_wps["east_to_tier2_start"] as Vector3
	await _move_waypoints(town, player, [
		t3_start,
		Vector3(38.5, 5.2, -33.5),
		Vector3(36.2, 5.2, -24.0),
		e2_top,
		e2_start,
		Vector3(33.5, 2.4, -1.5),
		Vector3(33.0, 2.4, 3.0),
	], true)
	await _wait_rt_seconds(0.45)
	_record_current_zone(town)
	var east_t1_y := player.global_position.y
	var east_t1_on_floor := player.is_on_floor()
	var east_t1_ok := absf(east_t1_y - 2.40) <= 0.15 and east_t1_on_floor
	if not east_t1_ok:
		_errors.append("East Wing Tier 1 descent failed: y=%.3f on_floor=%s" % [east_t1_y, str(east_t1_on_floor)])

	await _capture_milestone("ext_05_east_alchemy_herbalist.png")

	var es_top: Vector3 = stair_wps["east_tier1_south_top"] as Vector3
	var es_start: Vector3 = stair_wps["east_tier1_south_start"] as Vector3
	await _move_waypoints(town, player, [
		Vector3(32.5, 2.4, 13.5),
		es_top,
		es_start,
	], true)
	_record_current_zone(town)

	# Mia P0_S01 Beat 2 + CG01 + Bakery Door non-hijack test
	var mia_pos := town.call("get_npc_position", "mia") as Vector3
	if mia_pos.distance_to(Vector3(21.8, 0.0, 26.0)) > 0.20:
		_errors.append("Mia expected at (21.8, 0, 26), got %s" % str(mia_pos))

	# First verify overlap zone (where BOTH Mia <2.85m and Bakery door <1.85m are in range) prioritizes Mia!
	var overlap_pos := Vector3(23.35, 0.0, 26.75)
	await _move_waypoints(town, player, [
		Vector3(28.5, 0.0, 29.0),
		overlap_pos,
	], true)
	await _wait_rt_seconds(0.15)
	var overlap_prompt := _get_prompt_text(town)
	var overlap_ok := _is_prompt_visible(town) and overlap_prompt.contains("交谈") and overlap_prompt.contains("米娅") and (not overlap_prompt.contains("进入"))
	if not overlap_ok:
		_errors.append("Bakery door hijacked Mia prompt in overlap zone %s: '%s'" % [str(overlap_pos), overlap_prompt])

	# Step into < 1.35m of Mia for polite step-back + full P0_S01 Beat 2 + CG01 verification
	var mia_approach := mia_pos + Vector3(-1.05, 0.0, 0.14)
	await _move_player_3d_to(town, player, mia_approach, false, 6.0)
	await _wait_rt_seconds(0.14)
	_record_current_zone(town)
	var mia_pre_m := Vector2(player.global_position.x - mia_pos.x, player.global_position.z - mia_pos.z).length()

	town.call("trigger_interact")
	runner = await _wait_for_active_dialogue_runner(town, 4.0)
	var not_hijacked_by_bakery := not bool(town.call("is_in_interior"))
	if runner == null or not not_hijacked_by_bakery:
		_errors.append("P0_S01 Beat 2 (Mia) failed or hijacked (runner=%s in_int=%s)" % [str(runner != null), str(not not_hijacked_by_bakery)])
	else:
		await _wait_rt_seconds(0.32)
		var mia_post_m := Vector2(player.global_position.x - mia_pos.x, player.global_position.z - mia_pos.z).length()
		var sp_mia: Variant = town.call("get_last_dialogue_spacing") if town.has_method("get_last_dialogue_spacing") else {}
		var stepped_mia := bool((sp_mia as Dictionary).get("stepped_back", false)) if (sp_mia is Dictionary) else false
		if mia_pre_m < 1.35 and not stepped_mia:
			_errors.append("Mia polite step-back flag false (pre=%.3f)" % mia_pre_m)
		if mia_post_m < 1.35:
			_errors.append("Mia polite spacing < 1.35m (post=%.3f)" % mia_post_m)

		await _drive_dialogue_runner(runner, {"P0_S01_018": 1}, func(nid: String, cg_id: String):
			if nid == "P0_S01_010":
				await _wait_rt_seconds(0.28)
				_audit_speech_bubble_layout(town, "P0_S01_010")
				await _capture_milestone("ext_06_se_mia_guild_doors.png")
			elif cg_id == "cg_p0_01_mia_charm" and not _cg01_verified:
				if nid == "P0_S01_020a" or nid == "P0_S01_020b":
					await _wait_rt_seconds(0.32)
					_audit_cg_overlay_not_fallback(town, cg_id)
					_cg01_verified = true
		)
		_mia_metrics = {
			"pos": _vec3_arr(mia_pos),
			"pre_m": snappedf(mia_pre_m, 0.001),
			"post_m": snappedf(mia_post_m, 0.001),
			"stepped_back": stepped_mia,
			"overlap_test_pos": _vec3_arr(overlap_pos),
			"overlap_prompt_text": overlap_prompt,
			"overlap_priority_ok": overlap_ok,
			"cg01_verified": _cg01_verified,
			"stage_after": str(GameState.prologue_stage),
		}

	if str(GameState.prologue_stage) != "p0_s02_north_gate":
		_errors.append("Expected prologue_stage='p0_s02_north_gate' after Mia, got '%s'" % str(GameState.prologue_stage))

	# Also confirm trigger_interact() directly inside overlap_pos still invokes Mia (never enters Bakery)
	await _move_player_3d_to(town, player, overlap_pos, false, 6.0)
	await _wait_rt_seconds(0.14)
	town.call("trigger_interact")
	await _wait_rt_seconds(0.24)
	var overlap_trigger_ok := (not bool(town.call("is_in_interior"))) and bool(town.call("is_dialogue_active"))
	_mia_metrics["overlap_trigger_not_hijacked"] = overlap_trigger_ok
	if not overlap_trigger_ok:
		_errors.append("trigger_interact() at overlap_pos %s failed Mia priority (in_int=%s dlg=%s)" % [
			str(overlap_pos), str(town.call("is_in_interior")), str(town.call("is_dialogue_active"))
		])
	if bool(town.call("is_dialogue_active")):
		town.call("close_dialogue")
		await _wait_rt_seconds(0.18)

	# -------------------------------------------------------------------------
	# Part 1F: Cross 3 Canal Bridges, SW Tavern, West Wing Knights & Waterfall (ext_07, ext_08)
	# -------------------------------------------------------------------------
	print("[VOXEL-R15-QA] Part 1F: Cross 3 Canal Bridges, SW Tavern, West Wing Knights & Waterfall")
	# Bridge #1: South Tavern Bridge (z = +24.0)
	await _move_waypoints(town, player, [
		Vector3(22.6, 0.0, 29.8),
		Vector3(16.0, 0.0, 29.8),
		Vector3(16.0, 0.0, 24.0),
		Vector3(-15.5, 0.0, 24.0),
	], true)
	var br1 := await _walk_across_bridge_and_sample(town, player, Vector3(-24.5, 0.0, 24.0), "south_tavern_bridge", -20.0)
	_bridges_metrics["south_tavern_bridge"] = br1

	await _move_waypoints(town, player, [
		Vector3(-25.0, 0.0, 35.5),
		Vector3(-31.2, 0.0, 35.5),
	], true)
	await _wait_rt_seconds(0.45)
	_record_current_zone(town)
	await _capture_milestone("ext_07_sw_tavern_canal_bridges.png")

	# Bridge #2: Central Market Bridge (z = +2.0) + Waterwheels
	await _move_waypoints(town, player, [
		Vector3(-25.0, 0.0, 24.0),
		Vector3(-29.5, 0.0, 14.0),
		Vector3(-29.5, 0.0, 2.0),
		Vector3(-24.5, 0.0, 2.0),
	], true)
	var br2 := await _walk_across_bridge_and_sample(town, player, Vector3(-15.5, 0.0, 2.0), "central_market_bridge", -20.0)
	_bridges_metrics["central_market_bridge"] = br2

	# Cross back west over Bridge #2 to visit West Wing Knights (+2.4m), Waterfall & West Windmill Hill (+3.6m)
	var br2_back := await _walk_across_bridge_and_sample(town, player, Vector3(-24.5, 0.0, 2.0), "central_market_bridge_return", -20.0)
	if not bool(br2_back.get("crossed_cleanly", false)):
		_errors.append("Return crossing of central_market_bridge failed")

	await _move_waypoints(town, player, [Vector3(-31.0, 0.0, -1.5)], true)
	_record_current_zone(town)

	var ws_start: Vector3 = stair_wps["west_tier1_south_start"] as Vector3
	var ws_top: Vector3 = stair_wps["west_tier1_south_top"] as Vector3
	await _move_waypoints(town, player, [ws_start, ws_top], true)
	await _wait_rt_seconds(0.20)
	_record_current_zone(town)
	var west_t1_y := player.global_position.y
	var west_t1_on_floor := player.is_on_floor()
	var west_t1_ok := west_t1_y >= 2.30 and west_t1_on_floor
	if not west_t1_ok:
		_errors.append("West Wing Tier 1 climb failed: y=%.3f on_floor=%s" % [west_t1_y, str(west_t1_on_floor)])

	# Capture West Wing Knights Library & Cascade Waterfall (frame both clearly!)
	await _move_waypoints(town, player, [Vector3(-30.5, 2.4, -15.5)], true)
	await _wait_rt_seconds(0.45)
	_record_current_zone(town)
	await _capture_milestone("ext_08_west_knights_waterfall.png")

	# Climb West Windmill Hill (+3.60m) avoiding Knights Library HQ (-38, -28)
	var wh_start: Vector3 = stair_wps["west_hill_start"] as Vector3
	var wh_top: Vector3 = stair_wps["west_hill_top"] as Vector3
	await _move_waypoints(town, player, [
		Vector3(-30.5, 2.4, -22.5),
		Vector3(-30.5, 2.4, -33.0),
		wh_start,
		wh_top,
	], true)
	await _wait_rt_seconds(0.20)
	_record_current_zone(town)
	var wh_y := player.global_position.y
	var wh_on_floor := player.is_on_floor()
	var wh_ok := wh_y >= 3.50 and wh_on_floor
	if not wh_ok:
		_errors.append("West Windmill Hill climb failed: y=%.3f on_floor=%s" % [wh_y, str(wh_on_floor)])

	# Descend West Bridge #3 alcove stair & cross Bridge #3 (North Knights Bridge z = -28.0)
	var wb3_top: Vector3 = stair_wps["west_tier1_bridge3_top"] as Vector3
	var wb3_start: Vector3 = stair_wps["west_tier1_bridge3_start"] as Vector3
	await _move_waypoints(town, player, [
		wh_start,
		Vector3(-30.0, 2.4, -39.0),
		wb3_top,
		wb3_start,
		Vector3(-25.5, 0.0, -30.5),
		Vector3(-22.90, 0.0, -30.5),
		Vector3(-22.90, 0.0, -28.0),
	], true)
	var br3 := await _walk_across_bridge_and_sample(town, player, Vector3(-15.5, 0.0, -28.0), "north_knights_bridge", -20.0)
	_bridges_metrics["north_knights_bridge"] = br3

	_climb_metrics = {
		"tier0_south_spawn_y_m": snappedf(south_spawn.y, 0.003),
		"tier1_central_y_m": snappedf(t1_y, 0.003),
		"tier1_central_on_floor": t1_on_floor,
		"tier1_central_ok": t1_ok,
		"tier2_sacred_y_m": snappedf(t2_y, 0.003),
		"tier2_sacred_on_floor": t2_on_floor,
		"tier2_sacred_ok": t2_ok,
		"tier3_peak_y_m": snappedf(t3_y, 0.003),
		"tier3_peak_on_floor": t3_on_floor,
		"tier3_peak_ok": t3_ok,
		"east_wing_t1_y_m": snappedf(east_t1_y, 0.003),
		"east_wing_t1_ok": east_t1_ok,
		"west_wing_t1_y_m": snappedf(west_t1_y, 0.003),
		"west_wing_t1_ok": west_t1_ok,
		"west_hill_t2_y_m": snappedf(wh_y, 0.003),
		"west_hill_t2_on_floor": wh_on_floor,
		"west_hill_t2_ok": wh_ok,
	}

	# -------------------------------------------------------------------------
	# Part 1G: North Gate Garrison Barracks, Baron/Lina P0_S02 & Wheat Valley (ext_09, ext_10)
	# -------------------------------------------------------------------------
	print("[VOXEL-R15-QA] Part 1G: North Gate Garrison P0_S02 & North Wheat Valley")
	await _move_waypoints(town, player, [
		Vector3(-5.2, 0.0, -35.0),
		Vector3(0.0, 0.0, -37.0),
		Vector3(0.0, 0.0, -44.2),
	], true)
	_record_current_zone(town)

	runner = await _wait_for_active_dialogue_runner(town, 3.0)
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
				await _capture_milestone("ext_09_north_gate_barracks_baron_lina.png")
		)

	var stage_after_p0_s02 := str(GameState.prologue_stage)
	if stage_after_p0_s02 != "slice_free_roam":
		_errors.append("Expected prologue_stage='slice_free_roam' after P0_S02, got '%s'" % stage_after_p0_s02)

	# Pass through North Gate into North Wheat Valley <= -70.0m
	await _move_waypoints(town, player, [
		Vector3(0.0, 0.0, -48.0),
		Vector3(0.0, 0.0, -58.5),
	], true)
	await _wait_rt_seconds(0.45)
	_record_current_zone(town)
	await _capture_milestone("ext_10_north_wheat_valley.png")

	await _move_waypoints(town, player, [Vector3(0.0, 0.0, -74.5)], true)
	await _wait_rt_seconds(0.25)
	_record_current_zone(town)

	var valley_z := player.global_position.z
	var stayed_in_town := _is_voxel_town_scene(get_tree().current_scene) and (not bool(town.get("_exit_triggered")))
	var signpost_ok := _is_prompt_visible(town) and _get_prompt_text(town).contains("镇北荒野路牌")
	if valley_z > -70.0:
		_errors.append("Failed walking to North Wheat Valley z <= -70.0m: z=%.3f" % valley_z)
	if not stayed_in_town:
		_errors.append("Unexpected scene transition leaving free roam in North Wheat Valley")
	if not signpost_ok:
		_errors.append("Northern Wilds Signpost prompt missing at z=%.3f (text='%s')" % [valley_z, _get_prompt_text(town)])

	_north_valley_metrics = {
		"stage_after_p0_s02": stage_after_p0_s02,
		"valley_z_reached": snappedf(valley_z, 0.003),
		"z_le_neg70": valley_z <= -70.0,
		"stayed_in_town_free_roam": stayed_in_town,
		"signpost_prompt_verified": signpost_ok,
	}

	await _move_waypoints(town, player, [Vector3(0.0, 0.0, -64.0)], false)
	await _wait_rt_seconds(0.25)

	# -------------------------------------------------------------------------
	# Part 1H: [Tab] Minimap, [V] Sunny Overview & [F9] Ash-Snow Overview (ext_11, ext_12)
	# -------------------------------------------------------------------------
	print("[VOXEL-R15-QA] Part 1H: [Tab] Minimap, [V] Sunny Overview & [F9] Ash-Snow Overview")
	var mm_init := bool(town.call("is_minimap_visible")) if town.has_method("is_minimap_visible") else false
	await _send_key_tap(KEY_TAB)
	await _wait_rt_seconds(0.15)
	var mm_1 := bool(town.call("is_minimap_visible")) if town.has_method("is_minimap_visible") else mm_init
	await _send_key_tap(KEY_TAB)
	await _wait_rt_seconds(0.15)
	var mm_2 := bool(town.call("is_minimap_visible")) if town.has_method("is_minimap_visible") else false
	_minimap_metrics = {
		"initial_visible": mm_init,
		"after_first_tab": mm_1,
		"after_second_tab": mm_2,
		"tab_toggle_ok": (mm_init == true and mm_1 == false and mm_2 == true),
	}
	if not bool(_minimap_metrics["tab_toggle_ok"]):
		_errors.append("Minimap [Tab] toggle failed: %s" % str(_minimap_metrics))

	await _send_key_tap(KEY_V)
	await _wait_rt_seconds(1.50)
	var overview_on := bool(town.call("is_overview_camera")) if town.has_method("is_overview_camera") else false
	if not overview_on:
		_errors.append("[V] overview mode did not engage")
	await _capture_milestone("ext_11_overview_sunny.png")

	await _send_key_tap(KEY_F9)
	await _wait_rt_seconds(4.25)
	var env_rig := town.call("get_environment_rig") as Node
	var ash_on := bool(env_rig.call("is_ash_snow_mode")) if env_rig != null else false
	var wm_stopped := bool(env_rig.call("is_windmill_stopped")) if env_rig != null else false
	var wm_spd := float(env_rig.call("get_windmill_angular_speed_deg")) if env_rig != null else -1.0
	var ww_spd := float(env_rig.call("get_waterwheel_angular_speed_deg")) if env_rig != null else -1.0

	var post_stop := await _measure_outdoor_rotators(town, 0.45)
	var wm_drifts: Array = post_stop.get("windmill_deltas_deg", [])
	var ww_drifts: Array = post_stop.get("waterwheel_deltas_deg", [])
	var max_wm_drift := _max_arr(wm_drifts)
	var max_ww_drift := _max_arr(ww_drifts)

	if not ash_on or not wm_stopped or not is_zero_approx(wm_spd) or not is_zero_approx(ww_spd):
		_errors.append("[F9] failed stopping town rotators (ash=%s stopped=%s wm=%.3f ww=%.3f)" % [
			str(ash_on), str(wm_stopped), wm_spd, ww_spd
		])
	if wm_drifts.size() != 5 or max_wm_drift > 0.05:
		_errors.append("5 windmills drifted after [F9] 4.2s stop: %s" % str(wm_drifts))
	if ww_drifts.size() != 2 or max_ww_drift > 0.05:
		_errors.append("2 waterwheels drifted after [F9] 4.2s stop: %s" % str(ww_drifts))

	_overview_ash_metrics = {
		"overview_toggled_by_v": overview_on,
		"ash_snow_toggled_by_f9": ash_on,
		"windmill_stopped": wm_stopped,
		"windmill_speed_deg": snappedf(wm_spd, 0.001),
		"waterwheel_speed_deg": snappedf(ww_spd, 0.001),
		"post_stop_5_windmills_drift_deg": wm_drifts,
		"post_stop_2_waterwheels_drift_deg": ww_drifts,
	}
	await _capture_milestone("ext_12_overview_ash_snow.png")

	# Restore sunny weather + follow camera before traversing all 16 doors & 14 interiors
	await _send_key_tap(KEY_F9)
	await _send_key_tap(KEY_V)
	await _wait_rt_seconds(1.25)

	# Walk back inside North Gate to Garrison Plaza start of 16-door loop
	await _move_waypoints(town, player, [
		Vector3(0.0, 0.0, -54.0),
		Vector3(0.0, 0.0, -44.0),
	], true)

	# -------------------------------------------------------------------------
	# Part 2: All 16 Exterior Doors + 14 Unique Dual-Story Interiors + 8 Stair Climbs + Gears
	# -------------------------------------------------------------------------
	print("[VOXEL-R15-QA] Part 2: Traversing all 16 exterior doors & 14 interiors")
	var doors_arr: Variant = town.call("get_interior_doors") if town.has_method("get_interior_doors") else []
	var doors_by_uid: Dictionary = {}
	if doors_arr is Array:
		for d in (doors_arr as Array):
			if d is Dictionary:
				var duid := str((d as Dictionary).get("door_uid", (d as Dictionary).get("interior_id", "")))
				if not duid.is_empty():
					doors_by_uid[duid] = d
	if doors_by_uid.size() != 16:
		_errors.append("Expected 16 interior doors from get_interior_doors(), got %d" % doors_by_uid.size())

	var worst_int_min_fps := 99999.0
	var sum_int_avg_fps := 0.0
	var max_int_dc := 0
	var all_int_fps_ok := true
	var all_int_dc_ok := true
	var all_grounded_ok := true
	var all_return_ok := true
	var all_stairs_ok := true
	var stair_climbs_verified := 0

	for idx in range(DOOR_TOUR_SPECS.size()):
		var spec: Dictionary = DOOR_TOUR_SPECS[idx]
		var duid := str(spec["door_uid"])
		var rid := str(spec["interior_id"])
		if not doors_by_uid.has(duid):
			_errors.append("Missing exterior door registration '%s'" % duid)
			continue

		var door_rec: Dictionary = doors_by_uid[duid] as Dictionary
		var dname := str(door_rec.get("display_name", rid))
		var door_pos: Vector3 = door_rec.get("door_pos", Vector3.ZERO) as Vector3
		var ret_pos: Vector3 = door_rec.get("return_pos", door_pos) as Vector3

		print("[VOXEL-R15-QA] Door (%d/16) '%s' -> '%s' at %s" % [idx + 1, duid, rid, str(door_pos)])
		await _move_waypoints(town, player, spec.get("ext_waypoints", []) as Array, true)

		if spec.has("capture_ext_prompt_shot") and spec.has("ext_prompt_stand"):
			var stand_p: Vector3 = spec["ext_prompt_stand"] as Vector3
			await _move_player_3d_to(town, player, stand_p, false, 8.0)
			_face_player_toward_pos(town, player, door_pos)
			await _wait_rt_seconds(0.32)
			var ext_p_txt := _get_prompt_text(town)
			if not _is_prompt_visible(town) or not ext_p_txt.contains(dname):
				_errors.append("Exterior door prompt shot invalid at '%s': '%s'" % [duid, ext_p_txt])
			await _capture_milestone(str(spec["capture_ext_prompt_shot"]))

		await _move_player_3d_to(town, player, door_pos, false, 8.0)
		await _wait_rt_seconds(0.12)

		var reach_dist := Vector2(player.global_position.x - door_pos.x, player.global_position.z - door_pos.z).length()
		var prompt_vis := _is_prompt_visible(town)
		var prompt_txt := _get_prompt_text(town)
		var prompt_ok := prompt_vis and prompt_txt.contains("进入") and prompt_txt.contains(dname)
		var reachable_ok := reach_dist <= 0.75 and absf(player.global_position.y - door_pos.y) <= 0.45

		if not reachable_ok:
			_errors.append("Door '%s' unreachable: dist=%.3fm y_err=%.3fm pos=%s door=%s" % [
				duid, reach_dist, absf(player.global_position.y - door_pos.y), str(player.global_position), str(door_pos)
			])
		if not prompt_ok:
			_errors.append("Door '%s' prompt invalid: vis=%s text='%s' expected '%s'" % [duid, str(prompt_vis), prompt_txt, dname])

		_exterior_doors_metrics[duid] = {
			"interior_id": rid,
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

		# Enter interior via trigger_interact
		town.call("trigger_interact")
		var entered_ok := await _wait_until_interior_state(town, true, 3.5)
		if not entered_ok or str(town.call("get_current_interior_id")) != rid:
			_errors.append("Failed entering interior '%s' from door '%s'" % [rid, duid])
			continue

		await _wait_rt_seconds(0.24)
		var room_info: Dictionary = town.call("get_current_room_info") as Dictionary if town.has_method("get_current_room_info") else {}
		var mm_ov := town.call("get_minimap_overlay") as Control
		var minimap_hidden_ok := (mm_ov == null) or (not mm_ov.visible)
		var particles_hidden_ok := _check_outdoor_particles_hidden(env_rig)
		var zone_plaque := _get_zone_title_text(town)
		var plaque_ok := zone_plaque.contains(str(room_info.get("display_name", dname))) and zone_plaque.contains("室内")
		if not minimap_hidden_ok:
			_errors.append("Minimap remained visible inside '%s'" % rid)
		if not particles_hidden_ok:
			_errors.append("Outdoor particles remained active inside '%s'" % rid)
		if not plaque_ok:
			_errors.append("Interior plaque mismatch in '%s': '%s'" % [rid, zone_plaque])

		# Build interior exploration path
		var use_stairs := bool(spec.get("use_room_stairs", false)) and bool(room_info.get("has_stairs", false))
		var explore_wps: Array = []
		if use_stairs:
			for p in (spec.get("int_pre_stair", []) as Array):
				explore_wps.append(p)
			for p in (room_info.get("stair_waypoints_world", []) as Array):
				explore_wps.append(p)
			for p in (spec.get("int_post_upper_pose", []) as Array):
				explore_wps.append(p)
		else:
			for p in (spec.get("int_walk", []) as Array):
				explore_wps.append(p)

		var wall_h := float(room_info.get("wall_h", 5.0))
		var sample_stats := await _walk_and_sample_interior(town, player, explore_wps, false, wall_h)

		# Verify 2nd-floor / raised deck stair climb OR dais climb
		var upper_y := float(room_info.get("upper_floor_y", 0.0))
		var climbed_local_y := player.global_position.y - INTERIOR_STAGE_Y
		var stair_on_floor := player.is_on_floor()
		var stair_climb_ok := true
		if use_stairs:
			stair_climb_ok = (climbed_local_y >= upper_y - 0.10) and stair_on_floor
			stair_climbs_verified += 1
			if not stair_climb_ok:
				all_stairs_ok = false
				_errors.append("Interior '%s' stair climb failed: local_y=%.3f expected >= %.3f on_floor=%s" % [
					rid, climbed_local_y, upper_y - 0.10, str(stair_on_floor)
				])
		elif bool(spec.get("test_dais", false)):
			var dais_y := float(room_info.get("dais_y", 0.36))
			stair_climb_ok = (climbed_local_y >= dais_y - 0.08) and stair_on_floor
			if not stair_climb_ok:
				_errors.append("Interior '%s' dais climb failed: local_y=%.3f expected >= %.3f" % [rid, climbed_local_y, dais_y - 0.08])

		# Measure real-time rotating clockwork gears (clock_tower_gears x2, granary_mill x1)
		if bool(spec.get("measure_gears", false)):
			var exp_gears := int(spec.get("expected_gear_count", 1))
			var g_meas := await _measure_interior_gears(town, 0.50)
			var g_cnt := int(g_meas.get("count", 0))
			var g_deltas: Array = g_meas.get("deltas_deg", [])
			var g_speeds: Array = g_meas.get("speeds_deg", [])
			var min_g_delta := _min_arr(g_deltas)
			var opp_ok := true
			if exp_gears == 2 and g_speeds.size() == 2:
				opp_ok = (float(g_speeds[0]) * float(g_speeds[1])) < 0.0
			var g_ok := (g_cnt == exp_gears) and (min_g_delta > 5.0) and opp_ok
			if not g_ok:
				_errors.append("Interior '%s' rotating gears check failed: %s" % [rid, str(g_meas)])
			_interior_gears_metrics[rid] = {
				"expected_count": exp_gears,
				"count": g_cnt,
				"deltas_deg_0_5s": g_deltas,
				"quat_deltas_deg_0_5s": g_meas.get("quat_deltas_deg", []),
				"speeds_deg": g_speeds,
				"opposite_directions": opp_ok,
				"ok": g_ok,
			}

		# Move strictly to inspect target if needed, verify prompt & popup open/close
		var inspect_tgt: Vector3 = spec.get("inspect_target", player.global_position) as Vector3
		if Vector2(player.global_position.x - inspect_tgt.x, player.global_position.z - inspect_tgt.z).length() > 0.65:
			await _move_player_3d_to(town, player, inspect_tgt, false, 6.0)
			await _wait_rt_seconds(0.12)

		var inspect_prompt_vis := _is_prompt_visible(town)
		var inspect_prompt_txt := _get_prompt_text(town)
		var inspect_prompt_ok := inspect_prompt_vis and inspect_prompt_txt.contains("调查")
		if not inspect_prompt_ok:
			_errors.append("Inspect prompt missing in '%s' at %s (vis=%s txt='%s')" % [
				rid, str(player.global_position), str(inspect_prompt_vis), inspect_prompt_txt
			])

		town.call("trigger_interact")
		await get_tree().process_frame
		await get_tree().process_frame
		var popup_opened := bool(town.call("is_inspect_popup_open"))
		var title_lbl := town.get("_inspect_title_lbl") as Label
		var body_lbl := town.get("_inspect_body_lbl") as Label
		var popup_title := title_lbl.text.strip_edges() if title_lbl != null else ""
		var popup_body := body_lbl.text.strip_edges() if body_lbl != null else ""
		if not popup_opened or popup_title.is_empty() or popup_body.is_empty():
			_errors.append("Inspect popup failed opening in '%s' (open=%s title='%s')" % [rid, str(popup_opened), popup_title])

		if spec.has("capture_inspect_popup_shot"):
			await _wait_rt_seconds(0.28)
			await _capture_milestone(str(spec["capture_inspect_popup_shot"]))

		await _send_key_tap(KEY_E)
		await get_tree().process_frame
		await get_tree().process_frame
		var popup_closed := not bool(town.call("is_inspect_popup_open"))
		if not popup_closed:
			town.call("dismiss_inspect_popup")
			await get_tree().process_frame
			popup_closed = not bool(town.call("is_inspect_popup_open"))
			_errors.append("[E] tap failed closing inspect popup in '%s'" % rid)

		# Capture unobstructed 1080p shot for each of the 14 unique interiors
		var shot_fn := str(spec.get("shot", ""))
		if not shot_fn.is_empty():
			if spec.has("int_pose"):
				await _move_waypoints(town, player, spec["int_pose"] as Array, false)
			var face_tgt: Vector3 = spec.get("face_pos", Vector3(0.0, INTERIOR_STAGE_Y, -3.0)) as Vector3
			_face_player_toward_pos(town, player, face_tgt)
			await _wait_rt_seconds(0.32)
			await _capture_milestone(shot_fn)

		# Walk back down stairs (if upper floor) & onto South exit mat
		var exit_pos: Vector3 = _get_interior_exit_world_pos(town, room_info)
		var ret_wps: Array = []
		if use_stairs:
			for rp in (spec.get("int_post_upper_return", []) as Array):
				ret_wps.append(rp)
			var swp: Array = room_info.get("stair_waypoints_world", []) as Array
			for ri in range(swp.size() - 1, -1, -1):
				ret_wps.append(swp[ri])
			var pre_s: Array = spec.get("int_pre_stair", []) as Array
			for pi in range(pre_s.size() - 1, -1, -1):
				ret_wps.append(pre_s[pi])
		else:
			for p in (spec.get("int_return", []) as Array):
				ret_wps.append(p)
		ret_wps.append(exit_pos)
		await _move_waypoints(town, player, ret_wps, false)
		await _wait_rt_seconds(0.14)

		var exit_prompt_vis := _is_prompt_visible(town)
		var exit_prompt_txt := _get_prompt_text(town)
		var exit_prompt_ok := exit_prompt_vis and exit_prompt_txt.contains("返回晨风镇")
		if not exit_prompt_ok:
			_errors.append("Exit prompt missing at south mat in '%s' (pos=%s exit=%s vis=%s txt='%s')" % [
				rid, str(player.global_position), str(exit_pos), str(exit_prompt_vis), exit_prompt_txt
			])

		town.call("trigger_interact")
		var exited_ok := await _wait_until_interior_state(town, false, 3.5)
		await _wait_rt_seconds(0.20)

		var ret_err_m := player.global_position.distance_to(ret_pos)
		var return_ok := exited_ok and (not bool(town.call("is_in_interior"))) and ret_err_m < 0.35
		if not return_ok:
			all_return_ok = false
			_errors.append("Door '%s' -> '%s' exit mismatch: err=%.3fm pos=%s expected=%s" % [
				duid, rid, ret_err_m, str(player.global_position), str(ret_pos)
			])

		var r_min_fps := float(sample_stats.get("min_fps", 0.0))
		var r_avg_fps := float(sample_stats.get("avg_fps", 0.0))
		var r_dc := int(sample_stats.get("draw_calls", 999))
		var r_grounded := bool(sample_stats.get("grounded_ok", false))

		if not _is_headless():
			if r_min_fps < 60.0:
				all_int_fps_ok = false
				_errors.append("Interior '%s' min_fps %.1f < 60.0 gate" % [rid, r_min_fps])
			if r_dc >= 200:
				all_int_dc_ok = false
				_errors.append("Interior '%s' draw_calls %d >= 200 gate" % [rid, r_dc])
		if not r_grounded:
			all_grounded_ok = false
			_errors.append("Interior '%s' grounded_ok=false (%s)" % [rid, str(sample_stats)])

		if not shot_fn.is_empty():
			worst_int_min_fps = minf(worst_int_min_fps, r_min_fps)
			sum_int_avg_fps += r_avg_fps
			max_int_dc = maxi(max_int_dc, r_dc)
			_interiors_metrics[rid] = {
				"display_name": str(room_info.get("display_name", dname)),
				"story_count": int(room_info.get("story_count", 1)),
				"has_stairs": use_stairs,
				"upper_floor_y": upper_y,
				"climbed_local_y": snappedf(climbed_local_y, 0.003),
				"stair_on_floor": stair_on_floor,
				"stair_climb_ok": stair_climb_ok,
				"furniture_count": int(room_info.get("furniture_count", 0)),
				"entered_ok": entered_ok,
				"minimap_hidden_ok": minimap_hidden_ok,
				"outdoor_particles_hidden_ok": particles_hidden_ok,
				"zone_plaque_ok": plaque_ok,
				"grounded_ok": r_grounded,
				"on_floor_ratio": sample_stats.get("on_floor_ratio", 0.0),
				"walk_distance_m": sample_stats.get("walk_distance_m", 0.0),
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
				"screenshot": shot_fn,
			}
			print("[VOXEL-R15-QA] Interior '%s' done: FPS min=%.1f avg=%.1f DC=%d climb=%.2fm/%.2fm grounded=%s" % [
				rid, r_min_fps, r_avg_fps, r_dc, climbed_local_y, upper_y, str(r_grounded)
			])

	var unique_cnt := _interiors_metrics.size()
	_interior_summary = {
		"unique_rooms_verified": unique_cnt,
		"doors_entered_total": _exterior_doors_metrics.size(),
		"stair_climbs_verified": stair_climbs_verified,
		"min_fps_worst": snappedf(worst_int_min_fps if unique_cnt > 0 else 0.0, 0.1),
		"avg_fps_mean": snappedf(sum_int_avg_fps / float(maxi(1, unique_cnt)), 0.1),
		"max_draw_calls": max_int_dc,
		"all_min_fps_ge_60": all_int_fps_ok,
		"all_draw_calls_lt_200": all_int_dc_ok,
		"all_grounded_ok": all_grounded_ok,
		"all_stair_climbs_ok": all_stairs_ok,
		"all_return_pos_lt_0_35m": all_return_ok,
	}

	# -------------------------------------------------------------------------
	# Part 3: Cross-Transition [F9] Ash-Snow & Wind-Stop Preservation
	# (Right outside clock_tower_gears on +2.40m Central Plaza)
	# -------------------------------------------------------------------------
	print("[VOXEL-R15-QA] Part 3: Cross-Transition [F9] Ash-Snow Preservation")
	var clock_door: Dictionary = doors_by_uid.get("clock_tower_gears", {}) as Dictionary
	var clock_door_pos: Vector3 = clock_door.get("door_pos", Vector3(-9.713, 2.4, -6.339)) as Vector3
	await _move_player_3d_to(town, player, clock_door_pos, false, 6.0)
	await _wait_rt_seconds(0.14)

	var mm_pref_before := bool(town.call("is_minimap_visible")) if town.has_method("is_minimap_visible") else true
	await _send_key_tap(KEY_F9)
	await _wait_rt_seconds(4.10)

	var ash_before := bool(env_rig.call("is_ash_snow_mode")) if env_rig != null else false
	var wm_stopped_before := bool(env_rig.call("is_windmill_stopped")) if env_rig != null else false
	if not ash_before or not wm_stopped_before:
		_errors.append("[F9] failed settling before cross-transition test (ash=%s stopped=%s)" % [str(ash_before), str(wm_stopped_before)])

	town.call("trigger_interact")
	var entered_f9 := await _wait_until_interior_state(town, true, 3.5)
	await _wait_rt_seconds(0.25)

	var ash_node := env_rig.get("_ash_snow_particles") as CPUParticles3D if env_rig != null else null
	var int_clean := entered_f9 and _check_outdoor_particles_hidden(env_rig) and (ash_node == null or (not ash_node.visible and not ash_node.emitting))
	if not int_clean:
		_errors.append("Interior contaminated by ash-snow particles while [F9] active")

	# Walk back to exit mat & exit back to town
	var ct_exit_pos := _get_interior_exit_world_pos(town, town.call("get_current_room_info") as Dictionary)
	await _move_waypoints(town, player, [ct_exit_pos], false)
	await _wait_rt_seconds(0.12)
	town.call("trigger_interact")
	var exited_f9 := await _wait_until_interior_state(town, false, 3.5)
	await _wait_rt_seconds(0.35)

	var post_ash := bool(env_rig.call("is_ash_snow_mode")) if env_rig != null else false
	var post_wm_stopped := bool(env_rig.call("is_windmill_stopped")) if env_rig != null else false
	var post_wm_spd := float(env_rig.call("get_windmill_angular_speed_deg")) if env_rig != null else -1.0
	var post_ww_spd := float(env_rig.call("get_waterwheel_angular_speed_deg")) if env_rig != null else -1.0
	var post_drift := await _measure_outdoor_rotators(town, 0.45)
	var post_wm_drifts: Array = post_drift.get("windmill_deltas_deg", [])
	var max_post_wm_drift := _max_arr(post_wm_drifts)

	var mm_obj := town.call("get_minimap_overlay") as Control
	var post_mm_vis := (mm_obj != null) and (mm_obj.visible == mm_pref_before) and (bool(town.call("is_minimap_visible")) == mm_pref_before)
	var ash_resumed := ash_node != null and ash_node.visible and ash_node.emitting

	if not exited_f9 or not post_ash or not post_wm_stopped or not is_zero_approx(post_wm_spd):
		_errors.append("[F9] outdoor state lost after interior exit (ash=%s stopped=%s spd=%.3f)" % [
			str(post_ash), str(post_wm_stopped), post_wm_spd
		])
	if post_wm_drifts.size() != 5 or max_post_wm_drift > 0.05:
		_errors.append("Windmills drifted after [F9] interior exit: %s" % str(post_wm_drifts))
	if not ash_resumed:
		_errors.append("Ash-snow particles did not resume after interior exit")
	if not post_mm_vis:
		_errors.append("Minimap visibility lost after interior exit")

	# Cancel [F9] and verify windmills resume spinning
	await _send_key_tap(KEY_F9)
	await _wait_rt_seconds(0.85)
	var ash_after_cancel := bool(env_rig.call("is_ash_snow_mode")) if env_rig != null else true
	var resume_rot := await _measure_outdoor_rotators(town, 0.45)
	var resume_wm: Array = resume_rot.get("windmill_deltas_deg", [])
	var resumed_ok := (not ash_after_cancel) and resume_wm.size() == 5 and _min_arr(resume_wm) > 5.0
	if not resumed_ok:
		_errors.append("Canceling [F9] did not resume all 5 windmills: ash=%s deltas=%s" % [str(ash_after_cancel), str(resume_wm)])

	_cross_metrics = {
		"f9_ash_activated": ash_before and wm_stopped_before,
		"interior_uncontaminated": int_clean,
		"post_exit_ash_preserved": post_ash and ash_resumed,
		"post_exit_windmill_stopped": post_wm_stopped,
		"post_exit_windmill_speed_deg": snappedf(post_wm_spd, 0.001),
		"post_exit_waterwheel_speed_deg": snappedf(post_ww_spd, 0.001),
		"post_exit_5_windmills_drift_deg": post_wm_drifts,
		"post_exit_minimap_preserved": post_mm_vis,
		"f9_cancel_restored_windmills": resumed_ok,
	}

	_finalize_and_quit()


# ---------------------------------------------------------------------------
# Helpers: Outdoor / Interior Sampling, Gear Rotation & Navigation
# ---------------------------------------------------------------------------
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
	if wm_deltas.size() != 5:
		_errors.append("Expected 5 windmills, found %d" % wm_deltas.size())
	for i in range(wm_deltas.size()):
		if float(wm_deltas[i]) < 6.0:
			_errors.append("Windmill #%d failed spinning (delta=%.2f)" % [i + 1, float(wm_deltas[i])])
	if ww_deltas.size() != 2:
		_errors.append("Expected 2 waterwheels, found %d" % ww_deltas.size())
	for i in range(ww_deltas.size()):
		if float(ww_deltas[i]) < 6.0:
			_errors.append("Waterwheel #%d failed spinning (delta=%.2f)" % [i + 1, float(ww_deltas[i])])
	print("[VOXEL-R15-QA] Outdoor rotators: ", _rotating_outdoor_metrics)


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


func _measure_interior_gears(town: Node, wait_s: float) -> Dictionary:
	var rots0: Variant = town.call("get_interior_animated_rotators") if town.has_method("get_interior_animated_rotators") else []
	var q0: Array[Quaternion] = []
	var acc0: Array[float] = []
	var spds: Array[float] = []
	if rots0 is Array:
		for e in (rots0 as Array):
			if e is Dictionary:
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
			var e: Variant = (rots1 as Array)[i]
			if e is Dictionary and i < q0.size():
				var ed := e as Dictionary
				var n := ed.get("node", null) as Node3D
				var a1 := float(ed.get("accum_deg", 0.0))
				deltas.append(snappedf(absf(a1 - acc0[i]), 0.02))
				if n != null and is_instance_valid(n):
					var q1 := n.quaternion
					var ang := 0.0 if q0[i].is_equal_approx(q1) else rad_to_deg(q0[i].angle_to(q1))
					q_deltas.append(snappedf(absf(ang), 0.02))
				else:
					q_deltas.append(0.0)
	return {
		"count": deltas.size(),
		"deltas_deg": deltas,
		"quat_deltas_deg": q_deltas,
		"speeds_deg": spds,
	}


func _get_interior_exit_world_pos(town: Node, room_info: Dictionary) -> Vector3:
	var meta_v: Variant = town.get("_current_interior_meta")
	if meta_v is Dictionary and (meta_v as Dictionary).has("exit_world_pos"):
		return (meta_v as Dictionary)["exit_world_pos"] as Vector3
	var rsz: Vector2 = room_info.get("size", Vector2(10.0, 9.0)) as Vector2
	return Vector3(0.0, INTERIOR_STAGE_Y, rsz.y * 0.5 - 0.25)


func _walk_and_sample_interior(town: Node, player: CharacterBody3D, waypoints: Array, sprint: bool, wall_h: float) -> Dictionary:
	await _wait_rt_seconds(0.16)
	var min_fps := 99999.0
	var max_fps := 0.0
	var sum_dc := 0.0
	var sum_pr := 0.0
	var frame_count := 0
	var measured_frames := 0
	var on_floor_frames := 0
	var min_local_y := 999.0
	var max_local_y := -999.0
	var walk_dist := 0.0
	var prev_pos := player.global_position
	var start_us := Time.get_ticks_usec()
	var prev_us := start_us

	for wp_idx in range(waypoints.size()):
		var target := waypoints[wp_idx] as Vector3
		var wp_start_ms := Time.get_ticks_msec()
		var stall_check_ms := wp_start_ms
		var stall_ref_pos := player.global_position

		while Time.get_ticks_msec() - wp_start_ms < 10000 and is_instance_valid(town) and is_instance_valid(player):
			var dx := target.x - player.global_position.x
			var dz := target.z - player.global_position.z
			var dist := Vector2(dx, dz).length()
			if dist <= 0.16:
				break

			var now_ms := Time.get_ticks_msec()
			if now_ms - stall_check_ms >= 420:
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
			var ly := cur_pos.y - INTERIOR_STAGE_Y
			min_local_y = minf(min_local_y, ly)
			max_local_y = maxf(max_local_y, ly)

	town.call("set_demo_input", Vector2.ZERO, false)
	await _wait_rt_seconds(0.08)

	var elapsed := float(Time.get_ticks_usec() - start_us) / 1000000.0
	var avg_fps := float(frame_count) / maxf(elapsed, 0.01)
	if min_fps > 90000.0:
		min_fps = avg_fps
	var avg_dc := int(round(sum_dc / float(maxi(1, frame_count))))
	var avg_pr := int(round(sum_pr / float(maxi(1, frame_count))))
	var floor_ratio := float(on_floor_frames) / float(maxi(1, frame_count))
	var grounded_ok := (min_local_y >= -0.15) and (max_local_y <= wall_h + 0.5) and (floor_ratio >= 0.85) and (walk_dist >= 0.60)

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
		"min_local_y_m": snappedf(min_local_y, 0.003),
		"max_local_y_m": snappedf(max_local_y, 0.003),
		"grounded_ok": grounded_ok,
	}


func _sample_town_sprint_fps(town: Node, player: CharacterBody3D, duration_sec: float, expected_y: float) -> Dictionary:
	await _move_waypoints(town, player, [Vector3(-3.2, expected_y, 30.0)], true)
	await _wait_rt_seconds(0.20)
	var follow_cam := town.get("follow_cam") as Camera3D
	var waypoints := [
		Vector3(-3.2, expected_y, 30.0),
		Vector3(-3.2, expected_y, 38.0),
		Vector3(3.2, expected_y, 38.0),
		Vector3(3.2, expected_y, 30.0),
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
		_errors.append("FollowCamera jump detected during outdoor sprint (max_cam_step=%.3fm)" % max_cam_step)
	if not grounded_ok:
		_errors.append("Aren Y drifted outdoors during sprint (max_y_drift=%.3fm)" % max_y_drift)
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
		"max_y_drift_m": snappedf(max_y_drift, 0.001),
		"cam_jitter_ok": cam_ok,
		"grounded_ok": grounded_ok,
	}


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
		if Vector2(dx, dz).length() <= 0.16:
			break
		town.call("set_demo_input", Vector2(dx, dz).normalized(), false)
		await get_tree().process_frame
		var py := player.global_position.y
		min_y = minf(min_y, py)
		max_y = maxf(max_y, py)
		if absf(player.global_position.x - crest_x) <= 0.90 and player.is_on_floor():
			crest_on_floor = true

	town.call("set_demo_input", Vector2.ZERO, false)
	await get_tree().process_frame
	var end_y := player.global_position.y

	if max_y < 0.35:
		_errors.append("%s peak height too low: max_y=%.3f < 0.35m" % [bridge_label, max_y])
	if min_y < -0.05:
		_errors.append("Player dipped into canal on %s: min_y=%.3f" % [bridge_label, min_y])
	if not crest_on_floor:
		_errors.append("Player not grounded on %s crest (x≈%.1f)" % [bridge_label, crest_x])
	if absf(end_y) > 0.08:
		_errors.append("Player did not return smoothly off %s: end_y=%.3f" % [bridge_label, end_y])

	return {
		"z_m": target.z,
		"min_y_m": snappedf(min_y, 0.003),
		"peak_y_m": snappedf(max_y, 0.003),
		"end_y_m": snappedf(end_y, 0.003),
		"crest_on_floor": crest_on_floor,
		"crossed_cleanly": max_y >= 0.35 and min_y >= -0.05 and crest_on_floor and absf(end_y) <= 0.08,
	}


func _verify_aren_animations(town: Node) -> void:
	var ap := town.get("_player_anim") as AnimationPlayer
	if ap == null:
		_aren_anim_metrics = {"found": false}
		_errors.append("Missing Aren AnimationPlayer")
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
		_errors.append("Aren missing animation tracks: %s" % str(missing))
	if not unresolved.is_empty():
		_errors.append("Aren unresolved animation tracks: %s" % str(unresolved))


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


func _record_current_zone(town: Node) -> void:
	var lbl := town.get("_zone_title_lbl") as Label
	if lbl != null:
		var txt := lbl.text.strip_edges()
		for ez in EXPECTED_ZONES:
			if txt.contains(ez):
				_zones_observed[ez] = true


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
	if _skip_screenshots or filename.is_empty() or _captured_shots.has(filename):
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
		print("[VOXEL-R15-QA] Saved %s (%dx%d) err=%d" % [out_path, img.get_width(), img.get_height(), err])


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
	if _zones_observed.size() < 12:
		_errors.append("Expected >= 12 zone plaques triggered, got %d (%s)" % [_zones_observed.size(), str(_zones_observed.keys())])
	for ez in EXPECTED_ZONES:
		if not _zones_observed.has(ez):
			_errors.append("Zone plaque never updated to '%s'" % ez)

	if not _visited_scenes.has("P0_S01") or not _visited_scenes.has("P0_S02"):
		_errors.append("Expected both P0_S01 and P0_S02 visited, got %s" % str(_visited_scenes.keys()))
	if not _cg01_verified:
		_errors.append("cg_p0_01_mia_charm not verified visible without fallback")
	if _placeholder_hits.size() > 0:
		_errors.append("Placeholder portrait/CG hits: %d" % _placeholder_hits.size())
	if _missing_exact_portraits.size() > 0:
		_errors.append("Missing exact portrait PNGs: %d" % _missing_exact_portraits.size())
	if _bubble_overlap_hits.size() > 0:
		_errors.append("Speech bubble overlaps detected: %s" % str(_bubble_overlap_hits))
	if _bubble_oob_hits.size() > 0:
		_errors.append("Speech bubble out-of-bounds: %s" % str(_bubble_oob_hits))
	if _exterior_doors_metrics.size() != 16:
		_errors.append("Expected 16 exterior doors verified, got %d" % _exterior_doors_metrics.size())
	if _interiors_metrics.size() != 14:
		_errors.append("Expected 14 unique interiors verified, got %d" % _interiors_metrics.size())
	if int(_interior_summary.get("stair_climbs_verified", 0)) != 8:
		_errors.append("Expected 8 interior stair climbs verified, got %s" % str(_interior_summary.get("stair_climbs_verified", 0)))

	if not _skip_screenshots:
		for fn in [
			"ext_01_south_gate_hill_view.png",
			"ext_02_tier1_fountain_clock_morris.png",
			"ext_03_tier2_cathedral_monument.png",
			"ext_04_tier3_windmill_manor.png",
			"ext_05_east_alchemy_herbalist.png",
			"ext_06_se_mia_guild_doors.png",
			"ext_07_sw_tavern_canal_bridges.png",
			"ext_08_west_knights_waterfall.png",
			"ext_09_north_gate_barracks_baron_lina.png",
			"ext_10_north_wheat_valley.png",
			"ext_11_overview_sunny.png",
			"ext_12_overview_ash_snow.png",
			"int_01_grand_cathedral.png",
			"int_02_knights_library_hq.png",
			"int_03_alchemy_observatory.png",
			"int_04_clock_tower_gears.png",
			"int_05_tavern_inn.png",
			"int_06_guild_hall.png",
			"int_07_mayor_manor.png",
			"int_08_blacksmith_forge.png",
			"int_09_granary_mill.png",
			"int_10_bakery.png",
			"int_11_herbalist_shop.png",
			"int_12_garrison_barracks.png",
			"int_13_townhouse_home_a.png",
			"int_14_townhouse_home_b.png",
			"int_15_exterior_door_prompt.png",
			"int_16_inspect_popup.png",
		]:
			if not FileAccess.file_exists(_out_dir.path_join(fn)):
				_errors.append("Missing required R15 screenshot: %s" % fn)

	var wall_s := float(Time.get_ticks_msec() - _start_ms) / 1000.0
	var report := {
		"overall_status": "PASS" if _errors.is_empty() else "FAIL",
		"mode": "voxel_r15_mondstadt_e2e",
		"wall_time_s": snappedf(wall_s, 0.01),
		"resolution": "1920x1080",
		"vsync_mode": "VSYNC_DISABLED",
		"aren_animation_tracks": _aren_anim_metrics,
		"rotating_nodes_outdoor": _rotating_outdoor_metrics,
		"outdoor_4_tier_climb": _climb_metrics,
		"canal_bridges_walk": _bridges_metrics,
		"morris_p0_s01": _morris_metrics,
		"mia_p0_s01_priority": _mia_metrics,
		"north_gate_p0_s02_and_valley": _north_valley_metrics,
		"zone_plaques_count": _zones_observed.size(),
		"zone_plaques_visited": _zones_observed.keys(),
		"minimap_tab_toggle": _minimap_metrics,
		"overview_and_ash_snow": _overview_ash_metrics,
		"outdoor_sprint_2_5s": _outdoor_fps_metrics,
		"dialogue_ui_audit": {
			"visited_scenes": _visited_scenes.keys(),
			"visited_cgs": _visited_cgs.keys(),
			"choices_seen": _choices_seen,
			"bubble_overlap_count": _bubble_overlap_hits.size(),
			"bubble_oob_count": _bubble_oob_hits.size(),
			"missing_exact_portraits_count": _missing_exact_portraits.size(),
			"placeholder_hits_count": _placeholder_hits.size(),
		},
		"exterior_doors_count": _exterior_doors_metrics.size(),
		"exterior_doors_verified": _exterior_doors_metrics,
		"interior_summary": _interior_summary,
		"interiors": _interiors_metrics,
		"interior_gears_rotation": _interior_gears_metrics,
		"cross_transition_preservation": _cross_metrics,
		"screenshots_captured": _captured_shots.keys(),
		"errors": _errors,
	}

	var abs_rep := ProjectSettings.globalize_path(METRICS_JSON_PATH)
	DirAccess.make_dir_recursive_absolute(abs_rep.get_base_dir())
	var fa := FileAccess.open(abs_rep, FileAccess.WRITE)
	if fa != null:
		fa.store_string(JSON.stringify(report, "\t"))
		fa.close()

	print("[VOXEL-R15-QA] Complete in %.2fs | status=%s | errors=%d | report=%s" % [
		wall_s, report["overall_status"], _errors.size(), abs_rep
	])
	for err in _errors:
		push_error("[VOXEL-R15-QA-ERR] " + err)
	get_tree().quit(0 if _errors.is_empty() else 1)


func _fail_and_quit(reason: String) -> void:
	_errors.append(reason)
	_finalize_and_quit()
