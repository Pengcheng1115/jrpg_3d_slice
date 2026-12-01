extends Node
class_name PlanA2DSliceVerifier

## Round 10 Plan A 2D Vertical Slice E2E Verifier & Benchmark Runner.
## Supports `--slice-2d-e2e` and `--benchmark-2d` (with optional `--no-screenshots`).

const DELIVERABLES_DIR := "res://../deliverables/round10_plan_a_2d"
const SCREENSHOTS_DIR := "res://../deliverables/round10_plan_a_2d/screenshots"
const METRICS_JSON_PATH := "res://../deliverables/round10_plan_a_2d/qa_metrics.json"

const EXPECTED_SCENES := ["P0_S01", "P0_S02", "P0_S03"]
const EXPECTED_CGS := ["cg_p0_01_mia_charm", "cg_p0_02_wind_resonance"]

const REQUIRED_2D_ASSETS := [
	"res://assets/plan_a_2d/sprites/char_aren.png",
	"res://assets/plan_a_2d/sprites/char_baron.png",
	"res://assets/plan_a_2d/sprites/char_lina.png",
	"res://assets/plan_a_2d/sprites/npc_morris.png",
	"res://assets/plan_a_2d/sprites/npc_mia.png",
	"res://assets/plan_a_2d/sprites/mon_wolf.png",
	"res://assets/plan_a_2d/sprites/mon_slime.png",
	"res://assets/plan_a_2d/sprites/mon_skeleton_warrior.png",
	"res://assets/plan_a_2d/sprites/mon_skeleton_mage.png",
	"res://assets/plan_a_2d/town/town_sky_far.png",
	"res://assets/plan_a_2d/town/town_street_main.png",
	"res://assets/plan_a_2d/town/windmill_blades_2d.png",
	"res://assets/plan_a_2d/town/fg_barrel_flowers.png",
	"res://assets/plan_a_2d/battle/battle_grassland_2d.png",
	"res://assets/cg/prologue/cg_p0_01_mia_charm.png",
	"res://assets/cg/prologue/cg_p0_02_wind_resonance.png",
]

var _started: bool = false
var _is_e2e: bool = false
var _is_benchmark: bool = false
var _skip_screenshots: bool = false
var _out_dir: String = ""
var _shots_dir: String = ""
var _start_ms: int = 0
var _last_capture_msec: int = 0

var _connected_runners: Dictionary = {}
var _visited_scenes: Dictionary = {}
var _visited_cgs: Dictionary = {}
var _choices_seen: Array[Dictionary] = []
var _captured_cgs: Dictionary = {}
var _captured_tags: Dictionary = {}
var _screenshot_crops: Dictionary = {}

var _placeholder_hits: Array[Dictionary] = []
var _missing_exact_portraits: Array[Dictionary] = []
var _runner_last_placeholder_counts: Dictionary = {}
var _bubble_overlap_hits: Array[Dictionary] = []
var _bubble_oob_hits: Array[Dictionary] = []
var _errors: Array[String] = []

var _town_fps_stats: Dictionary = {}
var _battle_idle_fps_stats: Dictionary = {}
var _battle_combat_fps_stats: Dictionary = {}
var _transition_metrics: Dictionary = {}
var _spacing_metrics: Dictionary = {}
var _windmill_metrics: Dictionary = {}
var _cg_tab_toggle_verified: bool = false
var _completion_overlay_verified: bool = false
var _return_free_roam_verified: bool = false


func _ready() -> void:
	_is_e2e = _has_cmdline_flag("--slice-2d-e2e") or bool(GameState.get("is_slice_2d_e2e"))
	_is_benchmark = _has_cmdline_flag("--benchmark-2d") or bool(GameState.get("is_benchmark_2d"))
	if _is_e2e or _is_benchmark:
		start()


func start() -> void:
	if _started:
		return
	_started = true
	_run_all.call_deferred()


func run() -> void:
	start()


func run_e2e() -> void:
	start()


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
	_is_e2e = _has_cmdline_flag("--slice-2d-e2e") or bool(GameState.get("is_slice_2d_e2e"))
	_is_benchmark = _has_cmdline_flag("--benchmark-2d") or bool(GameState.get("is_benchmark_2d"))
	_skip_screenshots = _has_cmdline_flag("--no-screenshots") or _is_headless()

	_out_dir = ProjectSettings.globalize_path(DELIVERABLES_DIR)
	_shots_dir = ProjectSettings.globalize_path(SCREENSHOTS_DIR)
	DirAccess.make_dir_recursive_absolute(_out_dir)
	DirAccess.make_dir_recursive_absolute(_shots_dir)

	if not _is_headless():
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		if DisplayServer.window_get_size() != Vector2i(1920, 1080):
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			DisplayServer.window_set_position(Vector2i(0, 0))
			DisplayServer.window_set_size(Vector2i(1920, 1080))

	print("[PLAN-A-2D-QA] Starting verification (e2e=%s benchmark=%s skip_shots=%s)" % [
		str(_is_e2e), str(_is_benchmark), str(_skip_screenshots)
	])

	_audit_required_assets()

	# -----------------------------------------------------------------------
	# Stage 1: Morningwind Plaza 2D (Morris -> FPS Sample -> Mia + CG01 -> North Gate)
	# -----------------------------------------------------------------------
	var town := await _wait_for_town_2d(10.0)
	if town == null:
		_fail_and_quit("Timed out waiting for morningwind_plaza_2d scene")
		return

	await _dismiss_title_overlay_if_visible(town)
	await _wait_rt_seconds(0.35)

	await _verify_windmill_rotation(town)

	var aren := _find_puppet(town, "aren")
	var morris := _find_puppet(town, "morris")
	if aren == null or morris == null:
		_fail_and_quit("Missing Aren or Morris PaperPuppet2D in morningwind_plaza_2d")
		return

	if not bool(GameState.get("story_mode")):
		if _is_e2e:
			_errors.append("GameState.story_mode is false during --slice-2d-e2e")
		await _run_benchmark_only_flow(town, aren)
		return

	if str(GameState.get("prologue_stage")) != "p0_s01_morris":
		_errors.append("Expected initial prologue_stage='p0_s01_morris', got '%s'" % str(GameState.get("prologue_stage")))

	print("[PLAN-A-2D-QA] Stage 1a: Walking to Mayor Morris for polite spacing & P0_S01 Beat 1")
	var morris_approach_x := morris.global_position.x - 108.0
	await _move_player_2d_to(town, aren, Vector2(morris_approach_x, morris.global_position.y), false, 9.0)
	await _wait_rt_seconds(0.10)

	var morris_pre_dx := absf(aren.global_position.x - morris.global_position.x)
	_trigger_town_interact(town)

	var town_runner := await _wait_for_active_dialogue_runner(town, 3.0)
	if town_runner == null:
		_errors.append("P0_S01 Beat 1 (Morris) DialogueRunner did not activate")
	else:
		await _wait_rt_seconds(0.26)
		var morris_post_dx := absf(aren.global_position.x - morris.global_position.x)
		_spacing_metrics["morris_pre_dx_px"] = snappedf(morris_pre_dx, 0.1)
		_spacing_metrics["morris_post_dx_px"] = snappedf(morris_post_dx, 0.1)
		_spacing_metrics["morris_stepback_delta_px"] = snappedf(morris_post_dx - morris_pre_dx, 0.1)
		if morris_pre_dx < 165.0 and morris_post_dx < 168.0:
			_errors.append("Morris polite step-back did not reach >=168px (pre=%.1f post=%.1f)" % [morris_pre_dx, morris_post_dx])

		await _drive_dialogue_runner(town_runner, {}, func(nid: String, _cg_id: String):
			if nid == "P0_S01_002":
				await _wait_rt_seconds(0.18)
				_audit_speech_bubble_layout(town, "P0_S01_002", morris, aren)
				_record_crop("01_town_fountain_morris", "morris", morris)
				_record_crop("01_town_fountain_morris", "aren", aren)
				await _capture_milestone("01_town_fountain_morris.png")
		)

	if str(GameState.get("prologue_stage")) != "p0_s01_mia":
		_errors.append("Expected prologue_stage='p0_s01_mia' after Morris, got '%s'" % str(GameState.get("prologue_stage")))

	# Sample Town 2D FPS while running across plaza street (zero screenshot I/O)
	_town_fps_stats = await _sample_town_2d_fps(town, aren, 2.8)
	print("[PLAN-A-2D-QA] Town 2D FPS: min=%.1f avg=%.1f max=%.1f dc=%d" % [
		float(_town_fps_stats.get("min_fps", 0.0)),
		float(_town_fps_stats.get("avg_fps", 0.0)),
		float(_town_fps_stats.get("max_fps", 0.0)),
		int(_town_fps_stats.get("draw_calls", 0)),
	])

	# Beat 2: Walk closely to Mia (< 150 px) at Bakery -> polite step-back -> Capture 02 & 03
	var mia := _find_puppet(town, "mia")
	if mia == null:
		_fail_and_quit("Missing Mia PaperPuppet2D in morningwind_plaza_2d")
		return

	print("[PLAN-A-2D-QA] Stage 1b: Running to Mia Bakery for polite spacing, P0_S01 Beat 2 & CG01")
	var mia_approach_x := mia.global_position.x - 108.0
	await _move_player_2d_to(town, aren, Vector2(mia_approach_x, mia.global_position.y), true, 9.0)
	await _wait_rt_seconds(0.10)

	var mia_pre_dx := absf(aren.global_position.x - mia.global_position.x)
	_trigger_town_interact(town)

	town_runner = await _wait_for_active_dialogue_runner(town, 3.0)
	if town_runner == null:
		_errors.append("P0_S01 Beat 2 (Mia) DialogueRunner did not activate")
	else:
		await _wait_rt_seconds(0.26)
		var mia_post_dx := absf(aren.global_position.x - mia.global_position.x)
		_spacing_metrics["mia_pre_dx_px"] = snappedf(mia_pre_dx, 0.1)
		_spacing_metrics["mia_post_dx_px"] = snappedf(mia_post_dx, 0.1)
		_spacing_metrics["mia_stepback_delta_px"] = snappedf(mia_post_dx - mia_pre_dx, 0.1)
		if mia_pre_dx < 165.0 and mia_post_dx < 168.0:
			_errors.append("Mia polite step-back did not reach >=168px (pre=%.1f post=%.1f)" % [mia_pre_dx, mia_post_dx])

		await _drive_dialogue_runner(town_runner, {"P0_S01_018": 1}, func(nid: String, cg_id: String):
			if nid == "P0_S01_010":
				await _wait_rt_seconds(0.18)
				_audit_speech_bubble_layout(town, "P0_S01_010", mia, aren)
				_record_crop("02_town_bakery_mia_bubble", "mia", mia)
				_record_crop("02_town_bakery_mia_bubble", "aren", aren)
				await _capture_milestone("02_town_bakery_mia_bubble.png")
			elif cg_id == "cg_p0_01_mia_charm" and not _captured_cgs.has(cg_id):
				if nid == "P0_S01_020b" or nid == "P0_S01_020a":
					_captured_cgs[cg_id] = true
					await _wait_rt_seconds(0.36)
					_audit_cg_overlay_not_fallback(town, cg_id)
					await _capture_milestone("03_cg01_mia_charm.png")
					await _verify_cg_tab_toggle(town)
		)

	if str(GameState.get("prologue_stage")) != "p0_s02_north_gate":
		_errors.append("Expected prologue_stage='p0_s02_north_gate' after Mia, got '%s'" % str(GameState.get("prologue_stage")))

	# Beat 3: Walk east to North Gate Arch -> P0_S02 (Aren + Baron + Lina) -> Capture 04 -> Transition Timing
	print("[PLAN-A-2D-QA] Stage 1c: Heading to North Gate Stone Arch for P0_S02")
	var baron_town := _find_puppet(town, "baron")
	var gate_target_x := (baron_town.global_position.x - 120.0) if baron_town != null else 2180.0
	await _move_player_2d_to(town, aren, Vector2(gate_target_x, aren.global_position.y), true, 9.0)

	town_runner = await _wait_for_active_dialogue_runner(town, 1.8)
	if town_runner == null:
		if baron_town != null:
			await _move_player_2d_to(town, aren, Vector2(baron_town.global_position.x - 95.0, baron_town.global_position.y), false, 1.5)
		_trigger_town_interact(town)
		town_runner = await _wait_for_active_dialogue_runner(town, 2.5)

	var trans_start_us := 0
	if town_runner == null:
		_errors.append("P0_S02 (North Gate) DialogueRunner did not activate")
	else:
		await _drive_dialogue_runner(town_runner, {"P0_S02_012": 0}, func(nid: String, _cg_id: String):
			if nid == "P0_S02_003":
				await _wait_rt_seconds(0.18)
				var b_p := _find_puppet(town, "baron")
				var l_p := _find_puppet(town, "lina")
				_record_crop("04_town_north_gate_party", "aren", aren)
				if b_p != null:
					_record_crop("04_town_north_gate_party", "baron", b_p)
				if l_p != null:
					_record_crop("04_town_north_gate_party", "lina", l_p)
				await _capture_milestone("04_town_north_gate_party.png")
			elif nid == "P0_S02_025":
				trans_start_us = Time.get_ticks_usec()
		)

	if trans_start_us == 0:
		trans_start_us = Time.get_ticks_usec()

	# -----------------------------------------------------------------------
	# Stage 2: Measure Town->Battle Transition Timing & Enter 2D Grassland Battle
	# -----------------------------------------------------------------------
	var battle := await _wait_for_battle_2d_and_measure_transition(trans_start_us, 14.0)
	if battle == null:
		_fail_and_quit("Timed out waiting for battle_scene_2d")
		return

	print("[PLAN-A-2D-QA] Stage 2: Entered Battle 2D (encounter=%s, trans_ms=%.1f, peak_frame_ms=%.2f)" % [
		str(GameState.get("active_encounter_id")),
		float(_transition_metrics.get("total_transition_ms", 0.0)),
		float(_transition_metrics.get("peak_frame_ms_during_transition", 0.0)),
	])

	if battle.has_method("is_opening_playing"):
		while bool(battle.call("is_opening_playing")) and is_inside_tree():
			await get_tree().process_frame

	# Pre-battle dialogue P0_S03_001..009 (pick choice 1: Aren opens with 烈风斩)
	var b_runner := await _wait_for_active_dialogue_runner(battle, 3.0)
	if b_runner != null:
		await _drive_dialogue_runner(b_runner, {"P0_S03_006": 1}, Callable())
	else:
		_errors.append("P0_S03 pre-battle dialogue did not activate")

	# Sample idle-with-particles Battle 2D FPS cleanly before taking Battle screenshots
	_battle_idle_fps_stats = await _sample_battle_idle_fps(battle, 2.0)

	# Combat Loop
	var captured_05_cmd := false
	var captured_06_skill := false
	var used_limit := false
	var combat_frames := 0
	var combat_sum_dt_s := 0.0
	var combat_min_fps := 99999.0
	var combat_max_fps := 0.0
	var combat_sum_dc := 0.0
	var combat_sum_pr := 0.0

	var guard_deadline := Time.get_ticks_msec() + 90000
	while is_instance_valid(battle) and not bool(battle.get("battle_over")) and Time.get_ticks_msec() < guard_deadline:
		var active_r := _find_dialogue_runner(battle)
		if active_r != null and bool(active_r.call("is_active")):
			await _drive_dialogue_runner(active_r, {}, func(nid: String, cg_id: String):
				if cg_id == "cg_p0_02_wind_resonance" and not _captured_cgs.has(cg_id):
					if nid == "P0_S03_015" or nid == "P0_S03_014":
						_captured_cgs[cg_id] = true
						await _wait_rt_seconds(0.40)
						_audit_cg_overlay_not_fallback(battle, cg_id)
						await _capture_milestone("07_cg02_wind_resonance.png")
			)
			continue

		if bool(battle.get("awaiting_player_input")) and not bool(battle.get("action_busy")):
			await _wait_rt_seconds(0.22)
			if not is_instance_valid(battle) or bool(battle.get("battle_over")):
				break
			active_r = _find_dialogue_runner(battle)
			if active_r != null and bool(active_r.call("is_active")):
				continue
			if not bool(battle.get("awaiting_player_input")) or bool(battle.get("action_busy")):
				continue

			var active_u_v: Variant = battle.get("active_unit")
			var active_u: Dictionary = active_u_v as Dictionary if active_u_v is Dictionary else {}
			var uid := str(active_u.get("uid", ""))

			# Capture 05: Main Command Panel + Overhead Target Arrow & Gold Outline Highlight
			if not captured_05_cmd:
				captured_05_cmd = true
				await _enter_battle_target_select(battle)
				await _wait_rt_seconds(0.24)
				_record_battle_unit_crops(battle, "05_battle_cmd_target")
				await _capture_milestone("05_battle_cmd_target.png")
				await _cancel_battle_target_select(battle)
				await _wait_rt_seconds(0.10)

			if float(GameState.get("limit_gauge")) >= 100.0 and not used_limit:
				used_limit = true
				print("[PLAN-A-2D-QA] Executing Limit Break 【晨风合击】!")
				_schedule_limit_cutin_capture(battle, "08_battle_limit_cutin.png")
				if battle.has_method("execute_limit_break"):
					battle.call("execute_limit_break")
				else:
					_trigger_limit_break_via_ui(battle)
			elif not captured_06_skill and uid == "aren":
				captured_06_skill = true
				var tgt_idx := _pick_living_enemy_idx(battle, "skeleton_warrior")
				print("[PLAN-A-2D-QA] Aren executing 【烈风斩】 on enemy_idx=%d" % tgt_idx)
				_schedule_skill_banner_capture(battle, "06_battle_skill_banner.png")
				if battle.has_method("execute_ally_skill"):
					battle.call("execute_ally_skill", tgt_idx)
			elif uid == "aren":
				if int(active_u.get("mp", 0)) >= int(active_u.get("skill_mp", 12)):
					if not captured_06_skill:
						captured_06_skill = true
						_schedule_skill_banner_capture(battle, "06_battle_skill_banner.png")
					battle.call("execute_ally_skill", _pick_living_enemy_idx(battle))
				else:
					battle.call("execute_ally_attack", _pick_living_enemy_idx(battle))
			elif uid == "baron":
				if int(active_u.get("mp", 0)) >= int(active_u.get("skill_mp", 10)):
					battle.call("execute_ally_skill", _pick_living_enemy_idx(battle, "skeleton_warrior"))
				else:
					battle.call("execute_ally_attack", _pick_living_enemy_idx(battle, "skeleton_warrior"))
			elif uid == "lina":
				if _needs_healing(battle) and int(active_u.get("mp", 0)) >= int(active_u.get("skill_mp", 14)):
					battle.call("execute_ally_skill")
				else:
					battle.call("execute_ally_attack", _pick_living_enemy_idx(battle))
			else:
				battle.call("execute_ally_attack", _pick_living_enemy_idx(battle))
		else:
			var t0_us := Time.get_ticks_usec()
			await get_tree().process_frame
			var dt_s := float(Time.get_ticks_usec() - t0_us) / 1000000.0
			var since_cap_ms := Time.get_ticks_msec() - _last_capture_msec
			if dt_s > 0.0001 and Engine.time_scale >= 0.85 and since_cap_ms > 280:
				var inst := 1.0 / dt_s
				if combat_frames > 3:
					combat_min_fps = minf(combat_min_fps, inst)
					combat_max_fps = maxf(combat_max_fps, inst)
				combat_sum_dt_s += dt_s
				combat_sum_dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
				combat_sum_pr += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
				combat_frames += 1

	if combat_frames > 0 and combat_sum_dt_s > 0.01:
		var c_avg := float(combat_frames) / combat_sum_dt_s
		if combat_min_fps > 90000.0:
			combat_min_fps = c_avg
		_battle_combat_fps_stats = {
			"min_fps": snappedf(combat_min_fps, 0.1),
			"avg_fps": snappedf(c_avg, 0.1),
			"max_fps": snappedf(combat_max_fps, 0.1),
			"frames": combat_frames,
			"draw_calls": int(round(combat_sum_dc / float(combat_frames))),
			"primitives": int(round(combat_sum_pr / float(combat_frames))),
		}

	# Wait for Victory Poses & Parchment Settlement -> Capture 09
	await _wait_for_battle_settlement(battle, 8.0)
	await _wait_rt_seconds(0.45)
	await _capture_milestone("09_battle_victory.png")

	# Confirm settlement -> P0_S03_019..END_SCENE -> Plan A Completion Overlay -> Free Roam
	if battle.has_method("confirm_return_to_town"):
		battle.call("confirm_return_to_town")

	var post_deadline := Time.get_ticks_msec() + 18000
	while Time.get_ticks_msec() < post_deadline and is_instance_valid(battle) and get_tree().current_scene == battle:
		var r_post := _find_dialogue_runner(battle)
		if r_post != null and bool(r_post.call("is_active")):
			await _drive_dialogue_runner(r_post, {}, Callable())
			continue
		var comp_btn := _find_button_matching(battle, ["返回晨风镇", "自由漫步", "回到晨风镇"])
		if comp_btn != null and comp_btn.is_visible_in_tree():
			_completion_overlay_verified = true
			print("[PLAN-A-2D-QA] Verified Plan A completion overlay; clicking return to free roam")
			comp_btn.emit_signal("pressed")
			break
		await _wait_rt_seconds(0.10)

	if not _completion_overlay_verified:
		_errors.append("Plan A slice completion overlay ('返回晨风镇') was not observed after P0_S03_019..END_SCENE")
	else:
		var free_town := await _wait_for_town_2d(8.0)
		if free_town != null:
			_return_free_roam_verified = true
			print("[PLAN-A-2D-QA] Returned to morningwind_plaza_2d cleanly (stage=%s spawn=%s)" % [
				str(GameState.get("prologue_stage")),
				str(GameState.get("town_spawn_mode")),
			])
		else:
			_errors.append("Timed out returning from Plan A completion overlay to morningwind_plaza_2d")

	_finalize_and_quit()


func _run_benchmark_only_flow(town: Node, aren: Node2D) -> void:
	print("[PLAN-A-2D-QA] Running standalone --benchmark-2d flow (story_mode=false)")
	_town_fps_stats = await _sample_town_2d_fps(town, aren, 2.8)
	var gate_x_v: Variant = town.get("north_gate_x")
	var exit_x := float(gate_x_v) + 120.0 if gate_x_v != null else 2445.0
	await _move_player_2d_to(town, aren, Vector2(exit_x, aren.global_position.y), true, 9.0)
	var battle := await _wait_for_battle_2d_and_measure_transition(Time.get_ticks_usec(), 12.0)
	if battle == null:
		_fail_and_quit("Timed out waiting for battle_scene_2d in --benchmark-2d")
		return
	if battle.has_method("is_opening_playing"):
		while bool(battle.call("is_opening_playing")) and is_inside_tree():
			await get_tree().process_frame
	_battle_idle_fps_stats = await _sample_battle_idle_fps(battle, 2.5)
	_finalize_benchmark_and_quit()


func _finalize_benchmark_and_quit() -> void:
	if not _is_headless():
		if float(_town_fps_stats.get("min_fps", 0.0)) < 60.0:
			_errors.append("Town 2D min_fps < 60.0: %s" % str(_town_fps_stats))
		if float(_battle_idle_fps_stats.get("min_fps", 0.0)) < 60.0:
			_errors.append("Battle 2D min_fps < 60.0: %s" % str(_battle_idle_fps_stats))
	var wall_s := float(Time.get_ticks_msec() - _start_ms) / 1000.0
	var report := {
		"overall_status": "PASS" if _errors.is_empty() else "FAIL",
		"mode": "benchmark_2d",
		"wall_time_s": snappedf(wall_s, 0.01),
		"town_2d_fps": _town_fps_stats,
		"battle_2d_fps": _battle_idle_fps_stats,
		"transition_ms": _transition_metrics,
		"windmill_rotation": _windmill_metrics,
		"errors": _errors,
	}
	var abs_rep := ProjectSettings.globalize_path(METRICS_JSON_PATH)
	DirAccess.make_dir_recursive_absolute(abs_rep.get_base_dir())
	var fa := FileAccess.open(abs_rep, FileAccess.WRITE)
	if fa != null:
		fa.store_string(JSON.stringify(report, "\t"))
		fa.close()
	print("[BENCHMARK-2D] Complete in %.2fs | status=%s | town_avg=%.1f | battle_avg=%.1f | trans_ms=%.1f" % [
		wall_s,
		report["overall_status"],
		float(_town_fps_stats.get("avg_fps", 0.0)),
		float(_battle_idle_fps_stats.get("avg_fps", 0.0)),
		float(_transition_metrics.get("total_transition_ms", 0.0)),
	])
	get_tree().quit(0 if _errors.is_empty() else 1)


func _finalize_and_quit() -> void:
	for sc in EXPECTED_SCENES:
		if not _visited_scenes.has(sc):
			_errors.append("Scene not visited during Plan A 2D E2E run: %s" % sc)

	for cg in EXPECTED_CGS:
		if not _visited_cgs.has(cg):
			_errors.append("CG not shown during Plan A 2D E2E run: %s" % cg)

	if not _skip_screenshots:
		var expected_shots := [
			"01_town_fountain_morris.png",
			"02_town_bakery_mia_bubble.png",
			"03_cg01_mia_charm.png",
			"04_town_north_gate_party.png",
			"05_battle_cmd_target.png",
			"06_battle_skill_banner.png",
			"07_cg02_wind_resonance.png",
			"08_battle_limit_cutin.png",
			"09_battle_victory.png",
		]
		for fn in expected_shots:
			var p := _shots_dir.path_join(fn)
			if not FileAccess.file_exists(p):
				_errors.append("Missing required screenshot: %s" % fn)

	if _placeholder_hits.size() > 0:
		_errors.append("Non-zero placeholder hits detected: %d" % _placeholder_hits.size())
	if _missing_exact_portraits.size() > 0:
		_errors.append("Missing exact portrait PNGs encountered: %d" % _missing_exact_portraits.size())
	if _bubble_overlap_hits.size() > 0:
		_errors.append("Speech bubble overlapped speaker/player rect: %d" % _bubble_overlap_hits.size())
	if _bubble_oob_hits.size() > 0:
		_errors.append("Speech bubble went outside 1920x1080 viewport: %d" % _bubble_oob_hits.size())

	if not _is_headless():
		if float(_town_fps_stats.get("min_fps", 0.0)) < 60.0:
			_errors.append("Town 2D min_fps < 60.0: %s" % str(_town_fps_stats))
		var b_min := float(_battle_combat_fps_stats.get("min_fps", _battle_idle_fps_stats.get("min_fps", 0.0)))
		if b_min < 60.0:
			_errors.append("Battle 2D min_fps < 60.0: %s" % str(_battle_combat_fps_stats))

	var b_combined := {
		"min_fps": float(_battle_combat_fps_stats.get("min_fps", _battle_idle_fps_stats.get("min_fps", 0.0))),
		"avg_fps": float(_battle_combat_fps_stats.get("avg_fps", _battle_idle_fps_stats.get("avg_fps", 0.0))),
		"max_fps": float(_battle_combat_fps_stats.get("max_fps", _battle_idle_fps_stats.get("max_fps", 0.0))),
		"draw_calls": int(_battle_combat_fps_stats.get("draw_calls", _battle_idle_fps_stats.get("draw_calls", 0))),
		"primitives": int(_battle_combat_fps_stats.get("primitives", _battle_idle_fps_stats.get("primitives", 0))),
		"idle_with_particles": _battle_idle_fps_stats,
		"combat_with_vfx": _battle_combat_fps_stats,
	}

	var wall_s := float(Time.get_ticks_msec() - _start_ms) / 1000.0
	var report := {
		"overall_status": "PASS" if _errors.is_empty() else "FAIL",
		"mode": "benchmark_2d" if _is_benchmark and not _is_e2e else "slice_2d_e2e",
		"wall_time_s": snappedf(wall_s, 0.01),
		"final_prologue_stage": str(GameState.get("prologue_stage")),
		"town_2d_fps": _town_fps_stats,
		"battle_2d_fps": b_combined,
		"transition_ms": _transition_metrics,
		"dialogue_polite_spacing": {
			"morris_pre_dx_px": _spacing_metrics.get("morris_pre_dx_px", 0.0),
			"morris_post_dx_px": _spacing_metrics.get("morris_post_dx_px", 0.0),
			"morris_stepback_delta_px": _spacing_metrics.get("morris_stepback_delta_px", 0.0),
			"mia_pre_dx_px": _spacing_metrics.get("mia_pre_dx_px", 0.0),
			"mia_post_dx_px": _spacing_metrics.get("mia_post_dx_px", 0.0),
			"mia_stepback_delta_px": _spacing_metrics.get("mia_stepback_delta_px", 0.0),
			"bubble_overlap_count": _bubble_overlap_hits.size(),
			"bubble_overlap_hits": _bubble_overlap_hits,
			"bubble_oob_count": _bubble_oob_hits.size(),
			"bubble_oob_hits": _bubble_oob_hits,
		},
		"windmill_rotation": _windmill_metrics,
		"cg_tab_toggle_verified": _cg_tab_toggle_verified,
		"completion_overlay_verified": _completion_overlay_verified,
		"return_free_roam_verified": _return_free_roam_verified,
		"visited_scenes": _visited_scenes.keys(),
		"visited_cgs": _visited_cgs.keys(),
		"choices_seen": _choices_seen,
		"placeholder_count": _placeholder_hits.size(),
		"placeholder_hits": _placeholder_hits,
		"missing_exact_portraits_count": _missing_exact_portraits.size(),
		"missing_exact_portraits": _missing_exact_portraits,
		"screenshots_captured": _captured_tags.keys(),
		"screenshot_crops": _screenshot_crops,
		"errors": _errors,
	}

	var abs_rep := ProjectSettings.globalize_path(METRICS_JSON_PATH)
	DirAccess.make_dir_recursive_absolute(abs_rep.get_base_dir())
	var fa := FileAccess.open(abs_rep, FileAccess.WRITE)
	if fa != null:
		fa.store_string(JSON.stringify(report, "\t"))
		fa.close()

	print("[PLAN-A-2D-QA] Complete in %.2fs | status=%s | errors=%d | report=%s" % [
		wall_s, report["overall_status"], _errors.size(), abs_rep
	])
	if not _errors.is_empty():
		for err in _errors:
			push_error("[PLAN-A-2D-QA-ERR] " + err)
	get_tree().quit(0 if _errors.is_empty() else 1)


func _fail_and_quit(reason: String) -> void:
	_errors.append(reason)
	_finalize_and_quit()


# ---------------------------------------------------------------------------
# Asset & Environment Audits
# ---------------------------------------------------------------------------
func _audit_required_assets() -> void:
	for res_p in REQUIRED_2D_ASSETS:
		var abs_p := ProjectSettings.globalize_path(res_p)
		if not ResourceLoader.exists(res_p) and not FileAccess.file_exists(abs_p):
			_errors.append("Missing required Plan A 2D asset: %s" % res_p)


func _verify_windmill_rotation(town: Node) -> void:
	var blades := _find_windmill_blades_node(town)
	if blades == null:
		_windmill_metrics = {"found": false, "delta_rad": 0.0}
		_errors.append("Could not locate WindmillBlades node in morningwind_plaza_2d")
		return
	var rot0: float = float(blades.get("rotation"))
	_windmill_metrics = {"found": true, "node_name": blades.name, "rot_initial_rad": snappedf(rot0, 0.001)}
	# Will sample again later after movement or short wait
	await _wait_rt_seconds(0.30)
	if is_instance_valid(blades):
		var rot1: float = float(blades.get("rotation"))
		var delta := absf(rot1 - rot0)
		_windmill_metrics["rot_after_0_3s_rad"] = snappedf(rot1, 0.001)
		_windmill_metrics["delta_rad"] = snappedf(delta, 0.001)
		if delta < 0.02:
			_errors.append("Windmill blades did not rotate clockwise over 0.30s (delta=%.4f)" % delta)


func _find_windmill_blades_node(root: Node) -> Node2D:
	if root == null:
		return null
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Sprite2D:
			var sp := cur as Sprite2D
			if sp.texture != null and sp.texture.resource_path.contains("windmill_blades"):
				return sp
			if sp.name.to_lower().contains("windmill") and sp.name.to_lower().contains("blade"):
				return sp
		for ch in cur.get_children():
			stack.append(ch)
	return null


# ---------------------------------------------------------------------------
# Scene & Puppet Discovery
# ---------------------------------------------------------------------------
func _is_town_2d_scene(cur: Node) -> bool:
	if cur == null or not is_instance_valid(cur):
		return false
	if cur.scene_file_path.ends_with("morningwind_plaza_2d.tscn"):
		return true
	var scr: Script = cur.get_script() as Script
	if scr != null and scr.resource_path.contains("morningwind_plaza_2d"):
		return true
	return false


func _is_battle_2d_scene(cur: Node) -> bool:
	if cur == null or not is_instance_valid(cur):
		return false
	if cur.scene_file_path.ends_with("battle_scene_2d.tscn"):
		return true
	var scr: Script = cur.get_script() as Script
	if scr != null and scr.resource_path.contains("battle_2d_controller"):
		return true
	return false


func _wait_for_town_2d(timeout_s: float) -> Node:
	var deadline := Time.get_ticks_msec() + int(timeout_s * 1000.0)
	while Time.get_ticks_msec() < deadline:
		var cur := get_tree().current_scene
		if _is_town_2d_scene(cur):
			return cur
		await get_tree().process_frame
	return null


func _wait_for_battle_2d_and_measure_transition(trans_start_us: int, timeout_s: float) -> Node:
	var deadline := Time.get_ticks_msec() + int(timeout_s * 1000.0)
	var prev_us := Time.get_ticks_usec()
	var phase1_peak_ms := 0.0
	var peak_frame_ms := 0.0
	var scene_switch_ms := 0.0
	var scene_load_frame_ms := 0.0
	var switched := false
	var battle_node: Node = null
	var actual_start_us := trans_start_us
	var saw_transitioning := bool(GameState.get("_transitioning"))
	if saw_transitioning:
		actual_start_us = Time.get_ticks_usec()

	while Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		var now_us := Time.get_ticks_usec()
		var dt_ms := float(now_us - prev_us) / 1000.0
		prev_us = now_us

		if not saw_transitioning and bool(GameState.get("_transitioning")):
			saw_transitioning = true
			actual_start_us = now_us
			phase1_peak_ms = 0.0
			peak_frame_ms = 0.0

		var cur := get_tree().current_scene
		if not switched and _is_battle_2d_scene(cur):
			switched = true
			battle_node = cur
			scene_switch_ms = float(now_us - actual_start_us) / 1000.0
			scene_load_frame_ms = dt_ms
		elif saw_transitioning and not switched:
			phase1_peak_ms = maxf(phase1_peak_ms, dt_ms)

		if saw_transitioning:
			peak_frame_ms = maxf(peak_frame_ms, dt_ms)

		if switched and not bool(GameState.get("_transitioning")):
			var total_ms := float(now_us - actual_start_us) / 1000.0
			_transition_metrics = {
				"total_transition_ms": snappedf(total_ms, 0.1),
				"scene_switch_ms": snappedf(scene_switch_ms, 0.1),
				"scene_load_frame_ms": snappedf(scene_load_frame_ms, 0.2),
				"phase1_peak_frame_ms": snappedf(phase1_peak_ms, 0.2),
				"peak_frame_ms_during_transition": snappedf(peak_frame_ms, 0.2),
				"zero_gpu_readback_stall": phase1_peak_ms < 80.0,
			}
			return battle_node

	if switched:
		_transition_metrics = {
			"total_transition_ms": snappedf(float(Time.get_ticks_usec() - actual_start_us) / 1000.0, 0.1),
			"scene_switch_ms": snappedf(scene_switch_ms, 0.1),
			"scene_load_frame_ms": snappedf(scene_load_frame_ms, 0.2),
			"phase1_peak_frame_ms": snappedf(phase1_peak_ms, 0.2),
			"peak_frame_ms_during_transition": snappedf(peak_frame_ms, 0.2),
			"zero_gpu_readback_stall": phase1_peak_ms < 80.0,
		}
		return battle_node
	return null


func _find_puppet(root: Node, actor_id: String) -> Node2D:
	if root == null or not is_instance_valid(root):
		return null
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Node2D:
			var aid: Variant = cur.get("actor_id")
			if aid != null and str(aid) == actor_id:
				return cur as Node2D
		for ch in cur.get_children():
			stack.append(ch)
	return null


func _dismiss_title_overlay_if_visible(town: Node) -> void:
	var title_ov: Node = town.get("_title_overlay") as Node
	if title_ov == null:
		for ch in town.get_children():
			if ch is TitleOverlay:
				title_ov = ch
				break
	if title_ov != null and bool(title_ov.get("visible")):
		var accept_deadline := Time.get_ticks_msec() + 2000
		while Time.get_ticks_msec() < accept_deadline and is_instance_valid(title_ov):
			if bool(title_ov.get("_accept_input")):
				break
			await get_tree().process_frame
		await _wait_rt_seconds(0.20)
		if title_ov.has_method("_trigger_start"):
			title_ov.call("_trigger_start")
		elif title_ov.has_method("close_title_immediate"):
			title_ov.call("close_title_immediate")
		var close_deadline := Time.get_ticks_msec() + 2500
		while Time.get_ticks_msec() < close_deadline and is_instance_valid(title_ov):
			if not bool(title_ov.get("visible")):
				break
			await get_tree().process_frame


func _release_move_actions() -> void:
	for act in ["move_left", "move_right", "move_up", "move_down", "sprint"]:
		if Input.is_action_pressed(act):
			Input.action_release(act)


func _move_player_2d_to(town: Node, player_puppet: Node2D, target: Vector2, sprint: bool, max_time_s: float) -> void:
	if town == null or not is_instance_valid(town) or player_puppet == null or not is_instance_valid(player_puppet):
		return
	var clamped_target := target
	var walk_y_v: Variant = town.get("walk_y")
	if walk_y_v != null:
		var wy := float(walk_y_v)
		clamped_target.y = clampf(target.y, wy - 20.0, wy + 20.0)

	var start_ms := Time.get_ticks_msec()
	var max_ms := int(max_time_s * 1000.0)
	var last_pos := player_puppet.global_position
	var stall_ms := 0
	var prev_ms := start_ms

	while Time.get_ticks_msec() - start_ms < max_ms and is_instance_valid(town) and is_instance_valid(player_puppet):
		var runner := _find_dialogue_runner(town)
		if runner != null and bool(runner.call("is_active")):
			break
		var now_ms := Time.get_ticks_msec()
		var dt_ms := now_ms - prev_ms
		prev_ms = now_ms

		var pos := player_puppet.global_position
		var dx := clamped_target.x - pos.x
		var dy := clamped_target.y - pos.y
		if absf(dx) <= 14.0 and absf(dy) <= 14.0:
			break

		if pos.distance_to(last_pos) < 0.8:
			stall_ms += dt_ms
			if stall_ms > 320 and absf(dx) <= 18.0:
				break
		else:
			stall_ms = 0
		last_pos = pos

		if dx > 12.0:
			Input.action_press("move_right")
			Input.action_release("move_left")
		elif dx < -12.0:
			Input.action_press("move_left")
			Input.action_release("move_right")
		else:
			Input.action_release("move_left")
			Input.action_release("move_right")

		if dy > 10.0:
			Input.action_press("move_down")
			Input.action_release("move_up")
		elif dy < -10.0:
			Input.action_press("move_up")
			Input.action_release("move_down")
		else:
			Input.action_release("move_up")
			Input.action_release("move_down")

		if sprint:
			Input.action_press("sprint")
		else:
			Input.action_release("sprint")

		if town.get("demo_move_dir") != null:
			town.set("demo_move_dir", Vector2(dx, dy).normalized())

		await get_tree().process_frame

	_release_move_actions()
	if is_instance_valid(town) and town.get("demo_move_dir") != null:
		town.set("demo_move_dir", Vector2.ZERO)


func _trigger_town_interact(town: Node) -> void:
	if town != null and town.has_method("trigger_interact"):
		town.call("trigger_interact")
		return
	var ev := InputEventAction.new()
	ev.action = "interact"
	ev.pressed = true
	Input.parse_input_event(ev)
	var ev_up := InputEventAction.new()
	ev_up.action = "interact"
	ev_up.pressed = false
	Input.parse_input_event(ev_up)


# ---------------------------------------------------------------------------
# Dialogue, CG & Speech Bubble Helpers
# ---------------------------------------------------------------------------
func _find_dialogue_runner(root: Node) -> Node:
	if root == null or not is_instance_valid(root):
		return null
	for prop in ["dialogue_runner", "_dialogue_runner", "_story_dialogue_runner"]:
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
		_placeholder_hits.append({
			"source": "FF9SpeechBubble",
			"node_id": nid,
			"speaker_id": speaker_id,
			"expr_idx": expr_idx,
		})
	_audit_cg_overlay_not_fallback(scene_root, nid)
	if not speaker_id.is_empty() and speaker_id != "narrator" and expr_idx >= 0:
		var exact_p := "res://assets/portraits/%s_%d.png" % [speaker_id, clampi(expr_idx, 0, 7)]
		var abs_p := ProjectSettings.globalize_path(exact_p)
		if not FileAccess.file_exists(abs_p) and not ResourceLoader.exists(exact_p):
			_missing_exact_portraits.append({
				"node_id": nid,
				"speaker_id": speaker_id,
				"expr_idx": expr_idx,
				"expected_path": exact_p,
			})
	if runner != null and runner.has_method("get_debug_snapshot"):
		var snap_v: Variant = runner.call("get_debug_snapshot")
		if snap_v is Dictionary:
			var sd := snap_v as Dictionary
			var rid := runner.get_instance_id()
			var prev_cnt := int(_runner_last_placeholder_counts.get(rid, 0))
			var cur_cnt := int(sd.get("placeholder_hits", sd.get("placeholder_count", 0)))
			_runner_last_placeholder_counts[rid] = cur_cnt
			if cur_cnt > prev_cnt:
				_placeholder_hits.append({
					"source": "DialogueRunner",
					"node_id": nid,
					"speaker_id": speaker_id,
					"expr_idx": expr_idx,
					"delta": cur_cnt - prev_cnt,
				})


func _audit_cg_overlay_not_fallback(scene_root: Node, context_id: String) -> void:
	var cg_ov := _find_cg_overlay(scene_root)
	if cg_ov != null and cg_ov.has_method("get_debug_snapshot"):
		var cg_snap_v: Variant = cg_ov.call("get_debug_snapshot")
		if cg_snap_v is Dictionary:
			var cg_snap := cg_snap_v as Dictionary
			if bool(cg_snap.get("cg_visible", false)) and bool(cg_snap.get("last_used_fallback", false)):
				_placeholder_hits.append({
					"source": "EventCgOverlay",
					"context": context_id,
					"cg_id": str(cg_snap.get("active_cg_id", "")),
				})


func _audit_speech_bubble_layout(scene_root: Node, nid: String, speaker: Node2D, player: Node2D) -> void:
	var bubble := _find_speech_bubble(scene_root)
	if bubble == null or not bool(bubble.get("visible")):
		return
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

		var dwell := 0.10
		if waiting_choice:
			dwell = 0.25
		elif not cg_id.is_empty():
			dwell = 0.22 if _captured_cgs.has(cg_id) else 0.36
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


func _verify_cg_tab_toggle(scene_root: Node) -> void:
	if _cg_tab_toggle_verified:
		return
	var cg_ov := _find_cg_overlay(scene_root)
	if cg_ov == null or not bool(cg_ov.call("is_cg_visible")):
		return
	var ev_down := InputEventKey.new()
	ev_down.keycode = KEY_TAB
	ev_down.pressed = true
	Input.parse_input_event(ev_down)
	await _wait_rt_seconds(0.16)
	var hidden_state := bool(cg_ov.call("is_hud_hidden_for_cg")) if cg_ov.has_method("is_hud_hidden_for_cg") else false
	if hidden_state:
		_cg_tab_toggle_verified = true
		var ev_restore := InputEventKey.new()
		ev_restore.keycode = KEY_TAB
		ev_restore.pressed = true
		Input.parse_input_event(ev_restore)
		await _wait_rt_seconds(0.14)


# ---------------------------------------------------------------------------
# Battle 2D Helpers
# ---------------------------------------------------------------------------
func _enter_battle_target_select(battle: Node) -> void:
	if battle.has_method("enter_target_select_for_test"):
		battle.call("enter_target_select_for_test")
		return
	if battle.has_method("_on_cmd_attack"):
		battle.call("_on_cmd_attack")
		return
	var atk_btn := _find_button_matching(battle, ["攻击"])
	if atk_btn != null:
		atk_btn.emit_signal("pressed")


func _cancel_battle_target_select(battle: Node) -> void:
	if battle.has_method("_cancel_target_select"):
		battle.call("_cancel_target_select")
		return
	var ev := InputEventKey.new()
	ev.keycode = KEY_ESCAPE
	ev.pressed = true
	Input.parse_input_event(ev)


func _trigger_limit_break_via_ui(battle: Node) -> void:
	var btn := _find_button_matching(battle, ["晨风合击", "极限"])
	if btn != null:
		btn.emit_signal("pressed")


func _find_skill_banner_overlay(root: Node) -> Control:
	if root == null or not is_instance_valid(root):
		return null
	var ov_v: Variant = root.get("_skill_banner_overlay")
	if ov_v is Control and is_instance_valid(ov_v):
		return ov_v as Control
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is SkillBannerOverlay:
			return cur as Control
		for ch in cur.get_children():
			stack.append(ch)
	return null


func _schedule_skill_banner_capture(battle: Node, filename: String) -> void:
	if _skip_screenshots or _captured_tags.has(filename):
		return
	_co_capture_after_banner_visible(battle, 0.56, 0.60, filename)


func _schedule_limit_cutin_capture(battle: Node, filename: String) -> void:
	if _skip_screenshots or _captured_tags.has(filename):
		return
	_co_capture_after_banner_visible(battle, 0.68, 0.84, filename)


func _co_capture_after_banner_visible(battle: Node, delay_after_visible_s: float, fallback_delay_s: float, filename: String) -> void:
	var deadline := Time.get_ticks_msec() + 1800
	var banner := _find_skill_banner_overlay(battle)
	var saw_banner := false
	while Time.get_ticks_msec() < deadline and is_instance_valid(battle):
		if banner == null:
			banner = _find_skill_banner_overlay(battle)
		if banner != null and banner.visible:
			saw_banner = true
			break
		await get_tree().process_frame
	await _wait_rt_seconds(delay_after_visible_s if saw_banner else fallback_delay_s)
	await _capture_milestone(filename)


func _pick_living_enemy_idx(battle: Node, preferred_uid: String = "") -> int:
	var enemies_v: Variant = battle.get("enemies")
	if not (enemies_v is Array):
		return 0
	var enemies := enemies_v as Array
	if not preferred_uid.is_empty():
		for i in range(enemies.size()):
			var en: Dictionary = enemies[i]
			if str(en.get("uid", "")) == preferred_uid and int(en.get("hp", 0)) > 0:
				return i
	for i in range(enemies.size()):
		if int(enemies[i].get("hp", 0)) > 0:
			return i
	return 0


func _needs_healing(battle: Node) -> bool:
	var allies_v: Variant = battle.get("allies")
	if not (allies_v is Array):
		return false
	for a in (allies_v as Array):
		var hp := int(a.get("hp", 0))
		var mhp := maxi(1, int(a.get("max_hp", 1)))
		if hp > 0 and float(hp) / float(mhp) < 0.72:
			return true
	return false


func _wait_for_battle_settlement(battle: Node, timeout_s: float) -> void:
	var deadline := Time.get_ticks_msec() + int(timeout_s * 1000.0)
	while Time.get_ticks_msec() < deadline and is_instance_valid(battle):
		if battle.has_method("get_ui_snapshot"):
			var snap_v: Variant = battle.call("get_ui_snapshot")
			if snap_v is Dictionary and bool((snap_v as Dictionary).get("result_visible", false)):
				return
		var rp: Variant = battle.get("_result_panel")
		if rp is Control and bool((rp as Control).visible):
			return
		await _wait_rt_seconds(0.10)


func _find_button_matching(root: Node, substrings: Array[String]) -> Button:
	if root == null or not is_instance_valid(root):
		return null
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Button:
			var btn := cur as Button
			for sub in substrings:
				if btn.text.contains(sub):
					return btn
		for ch in cur.get_children():
			stack.append(ch)
	return null


# ---------------------------------------------------------------------------
# FPS Sampling & Crop Recording
# ---------------------------------------------------------------------------
func _sample_town_2d_fps(town: Node, player_puppet: Node2D, duration_sec: float) -> Dictionary:
	await _wait_rt_seconds(0.30)
	var elapsed := 0.0
	var min_fps := 99999.0
	var max_fps := 0.0
	var frame_count := 0
	var sum_dc := 0.0
	var sum_pr := 0.0
	var start_us := Time.get_ticks_usec()
	var prev_us := start_us

	Input.action_press("sprint")
	while elapsed < duration_sec and is_instance_valid(town):
		if elapsed < duration_sec * 0.65:
			Input.action_press("move_right")
			Input.action_release("move_left")
		else:
			Input.action_press("move_left")
			Input.action_release("move_right")
		if town.get("demo_move_dir") != null:
			town.set("demo_move_dir", Vector2(1.0 if elapsed < duration_sec * 0.65 else -1.0, 0.0))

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

	_release_move_actions()
	if is_instance_valid(town) and town.get("demo_move_dir") != null:
		town.set("demo_move_dir", Vector2.ZERO)

	var avg_fps := float(frame_count) / maxf(elapsed, 0.01)
	if min_fps > 90000.0:
		min_fps = avg_fps
	return {
		"label": "morningwind_plaza_2d",
		"duration_s": snappedf(elapsed, 0.01),
		"frames": frame_count,
		"min_fps": snappedf(min_fps, 0.1),
		"avg_fps": snappedf(avg_fps, 0.1),
		"max_fps": snappedf(max_fps, 0.1),
		"draw_calls": int(round(sum_dc / float(maxi(1, frame_count)))),
		"primitives": int(round(sum_pr / float(maxi(1, frame_count)))),
		"end_x": snappedf(player_puppet.global_position.x, 0.1) if is_instance_valid(player_puppet) else 0.0,
	}


func _sample_battle_idle_fps(battle: Node, duration_sec: float) -> Dictionary:
	await _wait_rt_seconds(0.20)
	var elapsed := 0.0
	var min_fps := 99999.0
	var max_fps := 0.0
	var frame_count := 0
	var sum_dc := 0.0
	var sum_pr := 0.0
	var start_us := Time.get_ticks_usec()
	var prev_us := start_us

	while elapsed < duration_sec and is_instance_valid(battle):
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

	var avg_fps := float(frame_count) / maxf(elapsed, 0.01)
	if min_fps > 90000.0:
		min_fps = avg_fps
	return {
		"duration_s": snappedf(elapsed, 0.01),
		"frames": frame_count,
		"min_fps": snappedf(min_fps, 0.1),
		"avg_fps": snappedf(avg_fps, 0.1),
		"max_fps": snappedf(max_fps, 0.1),
		"draw_calls": int(round(sum_dc / float(maxi(1, frame_count)))),
		"primitives": int(round(sum_pr / float(maxi(1, frame_count)))),
	}


func _record_crop(shot_key: String, unit_id: String, puppet: Node2D) -> void:
	if puppet == null or not is_instance_valid(puppet):
		return
	var vp := get_viewport()
	if vp == null:
		return
	var origin := puppet.get_global_transform_with_canvas().origin
	var vh_v: Variant = puppet.get("visual_height_px")
	var vw_v: Variant = puppet.get("visual_width_px")
	var vh := float(vh_v) if vh_v != null else 256.0
	var vw := float(vw_v) if vw_v != null else 144.0
	var box_w := maxf(vw * 1.45, 220.0)
	var box_h := maxf(vh * 1.18, 220.0)
	var x0 := clampf(origin.x - box_w * 0.5, 0.0, 1920.0 - box_w)
	var y0 := clampf(origin.y - vh - box_h * 0.08, 0.0, 1080.0 - box_h)
	if not _screenshot_crops.has(shot_key):
		_screenshot_crops[shot_key] = {}
	(_screenshot_crops[shot_key] as Dictionary)[unit_id] = [
		roundi(x0), roundi(y0), roundi(x0 + box_w), roundi(y0 + box_h)
	]


func _record_battle_unit_crops(battle: Node, shot_key: String) -> void:
	for arr_name in ["allies", "enemies"]:
		var arr_v: Variant = battle.get(arr_name)
		if arr_v is Array:
			for u in (arr_v as Array):
				if u is Dictionary:
					var uid := str((u as Dictionary).get("uid", ""))
					var nd: Variant = (u as Dictionary).get("node", null)
					if nd is Node2D and not uid.is_empty():
						_record_crop(shot_key, uid, nd as Node2D)


# ---------------------------------------------------------------------------
# Time & Screenshot Helpers
# ---------------------------------------------------------------------------
func _wait_rt_seconds(sec: float) -> void:
	if sec <= 0.0 or not is_inside_tree():
		return
	await get_tree().create_timer(sec, true, false, true).timeout


func _capture_milestone(filename: String) -> void:
	if _skip_screenshots or _captured_tags.has(filename):
		return
	_captured_tags[filename] = true
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var vp := get_viewport()
	if vp == null:
		return
	var img := vp.get_texture().get_image()
	if img != null:
		var out_path := _shots_dir.path_join(filename)
		var err := img.save_png(out_path)
		_last_capture_msec = Time.get_ticks_msec()
		print("[PLAN-A-2D-QA] Saved %s (%dx%d) err=%d" % [out_path, img.get_width(), img.get_height(), err])
