extends Node
class_name PrologueE2ERunner

const RUNTIME_REPORT_PATH := "res://../scratch/prologue_e2e_runtime.json"
const MOVIE_RUNTIME_REPORT_PATH := "res://../scratch/prologue_movie_runtime.json"
const DELIVERABLES_DIR := "res://../deliverables/round8_prologue"

const EXPECTED_SCENES := [
	"P0_S01",
	"P0_S02",
	"P0_S03",
	"P0_S04",
	"P0_S05",
	"P0_S06",
]

const EXPECTED_CGS := [
	"cg_p0_01_mia_charm",
	"cg_p0_02_wind_resonance",
	"cg_p0_03_rock_bread_slime",
	"cg_p0_04_orpheus_mural",
	"cg_p0_05_federal_gauge",
	"cg_p0_06_kai_lightning_ambush",
]

var _running: bool = false
var _is_movie_mode: bool = false
var _skip_screenshots: bool = false
var _out_dir: String = ""
var _start_ms: int = 0

var _connected_runners: Dictionary = {}
var _visited_scenes: Dictionary = {}
var _visited_cgs: Dictionary = {}
var _choices_seen: Array[Dictionary] = []
var _expr_indices_seen: Dictionary = {}
var _captured_cgs: Dictionary = {}
var _captured_tags: Dictionary = {}

var _placeholder_hits: Array[Dictionary] = []
var _missing_exact_portraits: Array[Dictionary] = []
var _runner_last_placeholder_counts: Dictionary = {}
var _errors: Array[String] = []
var _town_fps_stats: Dictionary = {}
var _d1_fps_stats: Dictionary = {}
var _boss_idle_fps_stats: Dictionary = {}
var _boss_combat_fps_stats: Dictionary = {}
var _boss_verified: Dictionary = {}
var _complete_overlay_snapshot: Dictionary = {}
var _cg_tab_toggle_verified: bool = false
var _last_capture_msec: int = 0


func run_e2e() -> void:
	if _running:
		return
	_running = true
	_run_all.call_deferred()


static func _has_cmdline_flag(flag: String) -> bool:
	var all_args := PackedStringArray()
	all_args.append_array(OS.get_cmdline_args())
	all_args.append_array(OS.get_cmdline_user_args())
	for a in all_args:
		if a == flag or a.begins_with(flag + "="):
			return true
	return false


func _run_all() -> void:
	_start_ms = Time.get_ticks_msec()
	_is_movie_mode = (
		_has_cmdline_flag("--movie-mode")
		or _has_cmdline_flag("--write-movie")
		or _has_cmdline_flag("--record-master-wav")
		or OS.has_feature("movie")
	)
	_skip_screenshots = _is_movie_mode or _has_cmdline_flag("--no-screenshots")
	_out_dir = ProjectSettings.globalize_path(DELIVERABLES_DIR)
	DirAccess.make_dir_recursive_absolute(_out_dir)

	if not _is_movie_mode:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

	print("[PROLOGUE-E2E] Starting full P0_S01..P0_S06 E2E run (movie_mode=%s)" % str(_is_movie_mode))

	# -----------------------------------------------------------------------
	# Stage 1: Morningwind Town (P0_S01 Morris -> P0_S01 Mia -> P0_S02 North Gate)
	# -----------------------------------------------------------------------
	var town := await _wait_for_town_scene()
	if town == null:
		_fail_and_quit("Timed out waiting for FF9PlazaController")
		return

	await _handle_title_overlay(town)
	await _wait_seconds(0.35)

	if not bool(GameState.get("story_mode")):
		_errors.append("GameState.story_mode is false at Prologue start")
	if str(GameState.get("prologue_stage")) != "p0_s01_morris":
		_errors.append("Expected initial prologue_stage='p0_s01_morris', got '%s'" % str(GameState.get("prologue_stage")))

	# Beat 1: Mayor Morris (P0_S01_001..008)
	print("[PROLOGUE-E2E] Stage 1a: Walking to Mayor Morris (P0_S01 Beat 1)")
	await _move_player_to(town, Vector3(1.85, 0.0, 2.05), false, 4.0)
	_face_player_toward(town, Vector3(2.4, 0.0, 1.4))
	await _wait_seconds(0.20)
	if town.has_method("trigger_interact"):
		town.call("trigger_interact")

	var town_runner := await _wait_for_active_dialogue_runner(town, 3.0)
	if town_runner == null:
		_errors.append("P0_S01 Beat 1 (Morris) DialogueRunner did not activate")
	else:
		await _drive_dialogue_runner(town_runner, {"P0_S01_003": 0}, func(nid: String, cg_id: String):
			if nid == "P0_S01_003":
				await _capture_milestone("r8_02_p0_s01_morris_8expr_thinking.png")
		)

	if str(GameState.get("prologue_stage")) != "p0_s01_mia":
		_errors.append("Expected prologue_stage='p0_s01_mia' after Morris, got '%s'" % str(GameState.get("prologue_stage")))

	# Beat 2: Bakery Girl Mia (P0_S01_009..023) + Choice + CG 01
	print("[PROLOGUE-E2E] Stage 1b: Running to Bakery Girl Mia (P0_S01 Beat 2)")
	await _move_player_to(town, Vector3(4.3, 0.0, 4.2), true, 2.5)
	await _move_player_to(town, Vector3(6.7, 0.0, 4.8), true, 2.5)
	_face_player_toward(town, Vector3(7.8, 0.0, 5.6))
	await _wait_seconds(0.20)
	if town.has_method("trigger_interact"):
		town.call("trigger_interact")

	town_runner = await _wait_for_active_dialogue_runner(town, 3.0)
	if town_runner == null:
		_errors.append("P0_S01 Beat 2 (Mia) DialogueRunner did not activate")
	else:
		await _drive_dialogue_runner(town_runner, {"P0_S01_018": 1}, func(nid: String, cg_id: String):
			if nid == "P0_S01_013":
				await _capture_milestone("r8_03_p0_s01_8expr_awkward.png")
			elif nid == "P0_S01_018":
				await _capture_milestone("r8_04_p0_s01_choice.png")
			elif cg_id == "cg_p0_01_mia_charm" and not _captured_cgs.has(cg_id):
				_captured_cgs[cg_id] = true
				await _capture_milestone("r8_05_cg_p0_01_mia_charm.png")
				await _verify_cg_tab_toggle(town)
		)

	if str(GameState.get("prologue_stage")) != "p0_s02_north_gate":
		_errors.append("Expected prologue_stage='p0_s02_north_gate' after Mia, got '%s'" % str(GameState.get("prologue_stage")))

	# Beat 3: North Gate with Baron & Lina (P0_S02_001..025)
	print("[PROLOGUE-E2E] Stage 1c: Heading to North Gate for P0_S02 (Baron & Lina)")
	await _move_player_to(town, Vector3(4.6, 0.0, 4.8), true, 2.2)

	# Sample 3D Morningwind Town FPS cleanly outside screenshot I/O before leaving Town
	if not _is_movie_mode:
		_town_fps_stats = await _sample_scene_fps(town, "morningwind_town_3d", 3.0)
		print("[PROLOGUE-E2E] Morningwind Town 3D FPS: min=%.1f avg=%.1f max=%.1f" % [
			float(_town_fps_stats.get("min_fps", 0.0)),
			float(_town_fps_stats.get("avg_fps", 0.0)),
			float(_town_fps_stats.get("max_fps", 0.0)),
		])

	await _move_player_to(town, Vector3(3.2, 0.0, 0.2), true, 2.4)
	await _move_player_to(town, Vector3(0.0, 0.0, -5.6), true, 2.6)
	await _move_player_to(town, Vector3(0.0, 0.60, -9.2), false, 2.6)

	town_runner = await _wait_for_active_dialogue_runner(town, 1.5)
	if town_runner == null:
		await _move_player_to(town, Vector3(0.0, 0.60, -10.5), false, 1.8)
		if town.has_method("trigger_interact"):
			town.call("trigger_interact")
		town_runner = await _wait_for_active_dialogue_runner(town, 2.5)

	if town_runner == null:
		_errors.append("P0_S02 (North Gate) DialogueRunner did not activate")
	else:
		await _drive_dialogue_runner(town_runner, {"P0_S02_012": 0}, func(nid: String, _cg_id: String):
			if nid == "P0_S02_003":
				await _capture_milestone("r8_06_p0_s02_north_gate_party.png")
		)

	if str(GameState.get("prologue_stage")) != "p0_s03_grassland":
		_errors.append("Expected prologue_stage='p0_s03_grassland' after P0_S02, got '%s'" % str(GameState.get("prologue_stage")))

	print("[PROLOGUE-E2E] Stage 1d: Exiting North Gate to Grassland Battle (P0_S03)")
	await _move_player_to(town, Vector3(0.0, 0.60, -15.4), true, 3.5)

	# -----------------------------------------------------------------------
	# Stage 2: Grassland Tutorial Battle (P0_S03 + CG 02 + Limit Break)
	# -----------------------------------------------------------------------
	var battle1 := await _wait_for_battle_scene(12.0)
	if battle1 == null:
		_fail_and_quit("Timed out waiting for BattleController (p0_s03_grassland)")
		return

	print("[PROLOGUE-E2E] Stage 2: Entered Grassland Battle (encounter=%s)" % str(GameState.get("active_encounter_id")))
	while battle1.is_opening_playing() and is_inside_tree():
		await get_tree().process_frame

	# Pre-battle dialogue P0_S03_001..009
	var b1_runner := await _wait_for_active_dialogue_runner(battle1, 2.5)
	if b1_runner != null:
		await _drive_dialogue_runner(b1_runner, {"P0_S03_006": 0}, Callable())
	else:
		_errors.append("P0_S03 pre-battle dialogue did not activate")

	var b1_turn := 0
	var b1_used_limit := false
	while is_instance_valid(battle1) and not battle1.battle_over:
		var active_r := _find_dialogue_runner(battle1)
		if active_r != null and bool(active_r.call("is_active")):
			await _drive_dialogue_runner(active_r, {}, func(nid: String, cg_id: String):
				if cg_id == "cg_p0_02_wind_resonance" and not _captured_cgs.has(cg_id):
					_captured_cgs[cg_id] = true
					await _capture_milestone("r8_07_cg_p0_02_wind_resonance.png")
			)
			continue

		if battle1.awaiting_player_input and not battle1.action_busy:
			await _wait_seconds(0.28)
			if not is_instance_valid(battle1) or battle1.battle_over:
				break
			active_r = _find_dialogue_runner(battle1)
			if active_r != null and bool(active_r.call("is_active")):
				continue
			if not battle1.awaiting_player_input or battle1.action_busy:
				continue

			b1_turn += 1
			var uid := str(battle1.active_unit.get("uid", ""))
			if float(GameState.get("limit_gauge")) >= 100.0 and not b1_used_limit:
				b1_used_limit = true
				print("[PROLOGUE-E2E] P0_S03 executing Limit Break!")
				battle1.execute_limit_break()
			elif b1_turn == 1:
				# Use a normal attack on the tankiest enemy so 1st enemy turn happens cleanly before P0_S03_011..018
				battle1.execute_ally_attack(_pick_living_enemy_idx(battle1, "skeleton_warrior"))
			elif uid == "baron":
				battle1.execute_ally_skill(_pick_living_enemy_idx(battle1, "skeleton_warrior"))
			elif uid == "aren":
				battle1.execute_ally_skill(_pick_living_enemy_idx(battle1))
			elif uid == "lina":
				if _needs_healing(battle1):
					battle1.execute_ally_skill()
				else:
					battle1.execute_ally_attack(_pick_living_enemy_idx(battle1))
			else:
				battle1.execute_ally_attack(_pick_living_enemy_idx(battle1))
		await _wait_seconds(0.10)

	# Victory settlement -> confirm -> post-battle P0_S03_019..025 -> D1 Old Mill
	await _wait_for_battle_settlement(battle1, 5.0)
	battle1.confirm_return_to_town()

	var mill1: Node = null
	var post_b1_deadline := Time.get_ticks_msec() + 25000
	while Time.get_ticks_msec() < post_b1_deadline:
		var cur := get_tree().current_scene
		if _is_d1_mill_scene(cur):
			mill1 = cur
			break
		if is_instance_valid(battle1) and cur == battle1:
			var r_post := _find_dialogue_runner(battle1)
			if r_post != null and bool(r_post.call("is_active")):
				await _drive_dialogue_runner(r_post, {}, Callable())
				continue
		await _wait_seconds(0.08)

	if mill1 == null:
		_fail_and_quit("Timed out waiting for D1OldMill after P0_S03")
		return

	# -----------------------------------------------------------------------
	# Stage 3: D1 Old Mill Zone 1 (P0_S04 Slime + Orpheus Mural) + FPS Sample
	# -----------------------------------------------------------------------
	print("[PROLOGUE-E2E] Stage 3a: Entered D1 Old Mill Zone 1 (P0_S04)")
	var mill_runner := await _wait_for_active_dialogue_runner(mill1, 3.0)
	if mill_runner == null:
		await _move_player_to(mill1, Vector3(0.0, 0.0, 14.0), false, 2.0)
		mill_runner = await _wait_for_active_dialogue_runner(mill1, 2.5)

	if mill_runner == null:
		_errors.append("P0_S04 Slime intro did not activate in D1 Old Mill")
	else:
		await _drive_dialogue_runner(mill_runner, {}, func(nid: String, cg_id: String):
			if cg_id == "cg_p0_03_rock_bread_slime" and not _captured_cgs.has(cg_id):
				_captured_cgs[cg_id] = true
				await _capture_milestone("r8_08_cg_p0_03_rock_bread_slime.png")
		)

	# Sample D1 Old Mill FPS cleanly outside screenshot I/O
	if not _is_movie_mode:
		_d1_fps_stats = await _sample_scene_fps(mill1, "d1_old_mill", 3.0)
		print("[PROLOGUE-E2E] D1 Old Mill FPS: min=%.1f avg=%.1f max=%.1f" % [
			float(_d1_fps_stats.get("min_fps", 0.0)),
			float(_d1_fps_stats.get("avg_fps", 0.0)),
			float(_d1_fps_stats.get("max_fps", 0.0)),
		])
	await _capture_milestone("r8_09_d1_old_mill_hall.png")

	# Move to moss-covered Orpheus mural & trigger P0_S04_016..027
	print("[PROLOGUE-E2E] Stage 3b: Walking to Orpheus mural (P0_S04_016..027)")
	var mural_target := _resolve_d1_mural_target(mill1)
	await _move_player_to(mill1, mural_target, true, 4.0)
	if mill1.has_method("trigger_interact"):
		mill1.call("trigger_interact")
	mill_runner = await _wait_for_active_dialogue_runner(mill1, 1.5)
	if mill_runner == null:
		for probe in [
			Vector3(0.0, 0.0, 6.2),
			Vector3(-2.0, 0.0, 6.2),
			Vector3(2.0, 0.0, 6.2),
			Vector3(0.0, 0.0, 4.6),
		]:
			await _move_player_to(mill1, probe, false, 1.8)
			if mill1.has_method("trigger_interact"):
				mill1.call("trigger_interact")
			mill_runner = await _wait_for_active_dialogue_runner(mill1, 0.8)
			if mill_runner != null:
				break

	if mill_runner == null:
		_errors.append("P0_S04_016..027 Orpheus mural dialogue did not activate")
	else:
		await _drive_dialogue_runner(mill_runner, {"P0_S04_016": 0}, func(nid: String, cg_id: String):
			if cg_id == "cg_p0_04_orpheus_mural" and not _captured_cgs.has(cg_id):
				_captured_cgs[cg_id] = true
				await _capture_milestone("r8_10_cg_p0_04_orpheus_mural.png")
		)

	# Walk north into Zone 2 (Gear Hall -> P0_S05 pre-boss -> battle_trigger)
	print("[PROLOGUE-E2E] Stage 3c: Entering Zone 2 Gear Hall (P0_S05 pre-boss)")
	for wp in [Vector3(0.0, 0.0, 2.5), Vector3(0.0, 0.0, -2.5), Vector3(0.0, 0.0, -6.5)]:
		await _move_player_to(mill1, wp, true, 2.5)
		var r_z2 := _find_dialogue_runner(mill1)
		if r_z2 != null and bool(r_z2.call("is_active")):
			break
	mill_runner = await _wait_for_active_dialogue_runner(mill1, 2.0)
	if mill_runner == null:
		_errors.append("P0_S05 pre-boss dialogue did not activate in Zone 2")
	else:
		await _drive_dialogue_runner(mill_runner, {"P0_S05_008": 0}, func(nid: String, _cg_id: String):
			if nid == "P0_S05_003":
				await _capture_milestone("r8_11_d1_gear_hall_boss_intro.png")
		)

	# -----------------------------------------------------------------------
	# Stage 4: Boss Battle (p0_s05_ranger_captain) + FPS Sample + Shield Break
	# -----------------------------------------------------------------------
	var boss_battle := await _wait_for_battle_scene(12.0)
	if boss_battle == null:
		_fail_and_quit("Timed out waiting for Boss BattleController (p0_s05_ranger_captain)")
		return

	print("[PROLOGUE-E2E] Stage 4: Entered Boss Battle (encounter=%s)" % str(GameState.get("active_encounter_id")))
	while boss_battle.is_opening_playing() and is_inside_tree():
		await get_tree().process_frame

	_verify_boss_unit_spawned(boss_battle)

	if not _is_movie_mode:
		_boss_idle_fps_stats = await _sample_scene_fps(boss_battle, "boss_battle_idle", 3.0)
		print("[PROLOGUE-E2E] Boss Battle FPS: min=%.1f avg=%.1f max=%.1f" % [
			float(_boss_idle_fps_stats.get("min_fps", 0.0)),
			float(_boss_idle_fps_stats.get("avg_fps", 0.0)),
			float(_boss_idle_fps_stats.get("max_fps", 0.0)),
		])

	await _capture_milestone("r8_12_boss_ranger_captain_arena.png")

	var boss_combat_frames := 0
	var boss_combat_min_fps := 99999.0
	var shield_break_captured := false
	while is_instance_valid(boss_battle) and not boss_battle.battle_over:
		if boss_battle.awaiting_player_input and not boss_battle.action_busy:
			await _wait_seconds(0.26)
			if not is_instance_valid(boss_battle) or boss_battle.battle_over:
				break
			if not boss_battle.awaiting_player_input or boss_battle.action_busy:
				continue

			var uid := str(boss_battle.active_unit.get("uid", ""))
			if float(GameState.get("limit_gauge")) >= 100.0:
				print("[PROLOGUE-E2E] Boss Battle Limit Break!")
				boss_battle.execute_limit_break()
			elif uid == "baron":
				boss_battle.execute_ally_skill(0)
				if not shield_break_captured:
					shield_break_captured = true
					_schedule_deferred_capture(0.45, "r8_13_boss_shield_break.png")
			elif uid == "aren":
				boss_battle.execute_ally_skill(0)
				if not shield_break_captured:
					shield_break_captured = true
					_schedule_deferred_capture(0.45, "r8_13_boss_shield_break.png")
			elif uid == "lina":
				if _needs_healing(boss_battle):
					boss_battle.execute_ally_skill()
				else:
					boss_battle.execute_ally_attack(0)
			else:
				boss_battle.execute_ally_attack(0)
		else:
			if boss_battle.has_method("get_ui_snapshot"):
				var bsnap := boss_battle.get_ui_snapshot()
				if not bool(bsnap.get("boss_shield_active", true)):
					_boss_verified["shield_broken"] = true
			var t0_us := Time.get_ticks_usec()
			await get_tree().process_frame
			var dt_s := float(Time.get_ticks_usec() - t0_us) / 1000000.0
			var since_cap_ms := Time.get_ticks_msec() - _last_capture_msec
			if not _is_movie_mode and dt_s > 0.0001 and boss_combat_frames > 3 and since_cap_ms > 250:
				boss_combat_min_fps = minf(boss_combat_min_fps, 1.0 / dt_s)
			boss_combat_frames += 1

	if is_instance_valid(boss_battle) and boss_battle.has_method("get_ui_snapshot"):
		var bsnap_end := boss_battle.get_ui_snapshot()
		if not bool(bsnap_end.get("boss_shield_active", true)):
			_boss_verified["shield_broken"] = true

	if not _is_movie_mode and boss_combat_min_fps < 90000.0:
		_boss_combat_fps_stats = {"min_fps": snappedf(boss_combat_min_fps, 0.1), "frames_sampled": boss_combat_frames}

	await _wait_for_battle_settlement(boss_battle, 5.0)
	await _capture_milestone("r8_14_boss_victory_settlement.png")
	boss_battle.confirm_return_to_town()

	# -----------------------------------------------------------------------
	# Stage 5: D1 Old Mill Post-Boss (P0_S05_014..025) & Kai Ambush (P0_S06)
	# -----------------------------------------------------------------------
	var mill2 := await _wait_for_d1_mill_scene(12.0)
	if mill2 == null:
		_fail_and_quit("Timed out waiting for D1OldMill after Boss Battle")
		return

	print("[PROLOGUE-E2E] Stage 5a: Returned to D1 Old Mill post-boss (stage=%s)" % str(GameState.get("prologue_stage")))
	mill_runner = await _wait_for_active_dialogue_runner(mill2, 3.0)
	if mill_runner == null:
		_errors.append("P0_S05 post-boss dialogue did not auto-start in D1 Old Mill")
	else:
		await _drive_dialogue_runner(mill_runner, {}, func(nid: String, cg_id: String):
			if cg_id == "cg_p0_05_federal_gauge" and not _captured_cgs.has(cg_id):
				_captured_cgs[cg_id] = true
				await _capture_milestone("r8_15_cg_p0_05_federal_gauge.png")
		)

	print("[PROLOGUE-E2E] Stage 5b: Walking into Zone 3 Vertical Shaft (P0_S06)")
	for wp in [Vector3(0.0, 0.0, -13.5), Vector3(0.0, 0.0, -17.5), Vector3(0.0, 0.0, -21.5)]:
		await _move_player_to(mill2, wp, true, 2.5)
		var r_z3 := _find_dialogue_runner(mill2)
		if r_z3 != null and bool(r_z3.call("is_active")):
			break
	mill_runner = await _wait_for_active_dialogue_runner(mill2, 2.5)
	if mill_runner == null:
		_errors.append("P0_S06 Kai ambush dialogue did not activate in Zone 3")
	else:
		await _drive_dialogue_runner(mill_runner, {"P0_S06_010": 1}, func(nid: String, cg_id: String):
			if cg_id == "cg_p0_06_kai_lightning_ambush" and not _captured_cgs.has(cg_id):
				_captured_cgs[cg_id] = true
				await _capture_milestone("r8_16_cg_p0_06_kai_lightning_ambush.png")
			elif nid == "P0_S06_010":
				await _capture_milestone("r8_17_p0_s06_kai_3choice.png")
		)

	# -----------------------------------------------------------------------
	# Stage 6: Verify PrologueCompleteOverlay & Final State
	# -----------------------------------------------------------------------
	var comp_overlay := await _wait_for_complete_overlay(mill2, 5.0)
	if comp_overlay == null:
		_errors.append("PrologueCompleteOverlay did not become visible after P0_S06")
	else:
		await _wait_seconds(0.45)
		await _capture_milestone("r8_18_prologue_complete_overlay.png")
		if comp_overlay.has_method("get_debug_snapshot"):
			var snap_var: Variant = comp_overlay.call("get_debug_snapshot")
			if snap_var is Dictionary:
				_complete_overlay_snapshot = snap_var as Dictionary
		await _wait_seconds(0.65)

	_finalize_and_quit()


func _finalize_and_quit() -> void:
	var final_stage := str(GameState.get("prologue_stage"))
	if final_stage != "prologue_cleared":
		_errors.append("Expected final prologue_stage='prologue_cleared', got '%s'" % final_stage)

	for sc in EXPECTED_SCENES:
		if not _visited_scenes.has(sc):
			_errors.append("Scene not visited during E2E run: %s" % sc)

	for cg in EXPECTED_CGS:
		if not _visited_cgs.has(cg):
			_errors.append("CG not shown during E2E run: %s" % cg)
		var cg_path := "res://assets/cg/prologue/%s.png" % cg
		if not ResourceLoader.exists(cg_path):
			_errors.append("Missing Prologue CG resource: %s" % cg_path)
		else:
			var cg_tex := ResourceLoader.load(cg_path) as Texture2D
			if cg_tex == null or cg_tex.get_width() < 1280 or cg_tex.get_height() < 720:
				_errors.append("Invalid/low-res Prologue CG texture %s" % cg_path)

	var unlocked_cgs_arr: Array = Array(GameState.get("unlocked_cgs")) if GameState.get("unlocked_cgs") != null else []
	if unlocked_cgs_arr.size() < 6:
		_errors.append("Expected 6 unlocked_cgs in GameState, got %d" % unlocked_cgs_arr.size())

	if not FileAccess.file_exists("user://prologue_clear_save.json"):
		_errors.append("Missing user://prologue_clear_save.json after Prologue clear")

	if _placeholder_hits.size() > 0:
		_errors.append("Non-zero placeholder hits detected: %d" % _placeholder_hits.size())
	if _missing_exact_portraits.size() > 0:
		_errors.append("Missing exact 8-expr portrait PNGs encountered: %d" % _missing_exact_portraits.size())

	if not _is_movie_mode:
		if float(_town_fps_stats.get("min_fps", 0.0)) < 60.0:
			_errors.append("Morningwind Town 3D min_fps < 60.0: %s" % str(_town_fps_stats))
		if float(_d1_fps_stats.get("min_fps", 0.0)) < 60.0:
			_errors.append("D1 Old Mill min_fps < 60.0: %s" % str(_d1_fps_stats))
		if float(_boss_idle_fps_stats.get("min_fps", 0.0)) < 60.0:
			_errors.append("Boss Battle min_fps < 60.0: %s" % str(_boss_idle_fps_stats))

	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("save_master_recording"):
		am.call("save_master_recording")

	var wall_s := float(Time.get_ticks_msec() - _start_ms) / 1000.0
	var report := {
		"overall_status": "PASS" if _errors.is_empty() else "FAIL",
		"movie_mode": _is_movie_mode,
		"wall_time_s": snappedf(wall_s, 0.01),
		"final_prologue_stage": final_stage,
		"visited_scenes": _visited_scenes.keys(),
		"visited_cgs": _visited_cgs.keys(),
		"choices_seen": _choices_seen,
		"expr_indices_seen": _expr_indices_seen.keys(),
		"placeholder_count": _placeholder_hits.size(),
		"placeholder_hits": _placeholder_hits,
		"missing_exact_portraits_count": _missing_exact_portraits.size(),
		"missing_exact_portraits": _missing_exact_portraits,
		"cg_tab_toggle_verified": _cg_tab_toggle_verified,
		"town_3d_fps": _town_fps_stats,
		"d1_old_mill_fps": _d1_fps_stats,
		"boss_battle_idle_fps": _boss_idle_fps_stats,
		"boss_battle_combat_fps": _boss_combat_fps_stats,
		"boss_verified": _boss_verified,
		"key_items": GameState.get("key_items"),
		"story_flags": GameState.get("story_flags"),
		"unlocked_cgs": unlocked_cgs_arr,
		"save_file_exists": FileAccess.file_exists("user://prologue_clear_save.json"),
		"complete_overlay_snapshot": _complete_overlay_snapshot,
		"screenshots_captured": _captured_tags.keys(),
		"errors": _errors,
	}

	var report_res_path := MOVIE_RUNTIME_REPORT_PATH if _is_movie_mode else RUNTIME_REPORT_PATH
	var abs_rep := ProjectSettings.globalize_path(report_res_path)
	DirAccess.make_dir_recursive_absolute(abs_rep.get_base_dir())
	var fa := FileAccess.open(abs_rep, FileAccess.WRITE)
	if fa != null:
		fa.store_string(JSON.stringify(report, "\t"))
		fa.close()

	print("[PROLOGUE-E2E] Complete in %.2fs | status=%s | placeholders=%d | errors=%d" % [
		wall_s, report["overall_status"], _placeholder_hits.size(), _errors.size()
	])
	if not _errors.is_empty():
		for err in _errors:
			push_error("[PROLOGUE-E2E-ERR] " + err)
	get_tree().quit(0 if _errors.is_empty() else 1)


func _fail_and_quit(reason: String) -> void:
	_errors.append(reason)
	_finalize_and_quit()


# ---------------------------------------------------------------------------
# Dialogue & CG helpers
# ---------------------------------------------------------------------------
func _find_dialogue_runner(root: Node) -> Node:
	if root == null or not is_instance_valid(root):
		return null
	for prop in ["dialogue_runner", "_dialogue_runner"]:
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
			if eidx >= 0:
				_expr_indices_seen[str(eidx)] = true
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
	var cg_ov := _find_cg_overlay(scene_root)
	if cg_ov != null and cg_ov.has_method("get_debug_snapshot"):
		var cg_snap_v: Variant = cg_ov.call("get_debug_snapshot")
		if cg_snap_v is Dictionary:
			var cg_snap := cg_snap_v as Dictionary
			if bool(cg_snap.get("cg_visible", false)) and bool(cg_snap.get("last_used_fallback", false)):
				_placeholder_hits.append({
					"source": "EventCgOverlay",
					"node_id": nid,
					"cg_id": str(cg_snap.get("active_cg_id", "")),
				})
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
		var snap: Variant = runner.call("get_debug_snapshot")
		if snap is Dictionary:
			var sd := snap as Dictionary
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

		var dwell := 0.075 if _is_movie_mode else 0.10
		if waiting_choice:
			dwell = 0.24 if _is_movie_mode else 0.30
		elif not cg_id.is_empty():
			if _is_movie_mode:
				dwell = 0.30 if not _captured_cgs.has(cg_id) else 0.12
			else:
				dwell = 0.42 if not _captured_cgs.has(cg_id) else 0.18
		await _wait_seconds(dwell)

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
	await _wait_seconds(0.18)
	var hidden_state := bool(cg_ov.call("is_hud_hidden_for_cg")) if cg_ov.has_method("is_hud_hidden_for_cg") else false
	if hidden_state:
		_cg_tab_toggle_verified = true
		await _capture_milestone("r8_05b_cg_tab_hud_hidden.png")
		var ev_restore := InputEventKey.new()
		ev_restore.keycode = KEY_TAB
		ev_restore.pressed = true
		Input.parse_input_event(ev_restore)
		await _wait_seconds(0.15)


# ---------------------------------------------------------------------------
# Scene & Actor Wait / Navigation Helpers
# ---------------------------------------------------------------------------
func _handle_title_overlay(town: Node) -> void:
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
		await _wait_seconds(0.25)
		await _capture_milestone("r8_01_title_overlay.png")
		if title_ov.has_method("_trigger_start"):
			title_ov.call("_trigger_start")
		elif title_ov.has_method("close_title_immediate"):
			title_ov.call("close_title_immediate")
		var close_deadline := Time.get_ticks_msec() + 2500
		while Time.get_ticks_msec() < close_deadline and is_instance_valid(title_ov):
			if not bool(title_ov.get("visible")):
				break
			await get_tree().process_frame


func _wait_for_town_scene(timeout_s: float = 10.0) -> Node:
	var deadline := Time.get_ticks_msec() + int(timeout_s * 1000.0)
	while Time.get_ticks_msec() < deadline:
		var cur := get_tree().current_scene
		if cur is FF9PlazaController or cur is TownController:
			return cur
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


func _is_d1_mill_scene(cur: Node) -> bool:
	if cur == null or not is_instance_valid(cur):
		return false
	if cur.scene_file_path.ends_with("d1_old_mill.tscn"):
		return true
	var scr: Script = cur.get_script() as Script
	if scr != null and scr.resource_path.find("d1_old_mill") >= 0:
		return true
	return false


func _wait_for_d1_mill_scene(timeout_s: float = 12.0) -> Node:
	var deadline := Time.get_ticks_msec() + int(timeout_s * 1000.0)
	while Time.get_ticks_msec() < deadline:
		var cur := get_tree().current_scene
		if _is_d1_mill_scene(cur):
			return cur
		await get_tree().process_frame
	return null


func _wait_for_complete_overlay(root: Node, timeout_s: float = 6.0) -> Node:
	var deadline := Time.get_ticks_msec() + int(timeout_s * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if is_instance_valid(root):
			var stack: Array[Node] = [root]
			while not stack.is_empty():
				var cur: Node = stack.pop_back()
				if cur.has_method("open_summary") and cur.has_method("get_debug_snapshot"):
					if bool(cur.get("visible")):
						return cur
				for ch in cur.get_children():
					stack.append(ch)
		await get_tree().process_frame
	return null


func _resolve_d1_mural_target(mill: Node) -> Vector3:
	if mill.has_method("get_prologue_debug_state"):
		var st_v: Variant = mill.call("get_prologue_debug_state")
		if st_v is Dictionary:
			var st := st_v as Dictionary
			for k in ["mural_pos", "orpheus_mural_pos", "mural_interact_pos"]:
				if st.has(k) and st[k] is Vector3:
					var mp := st[k] as Vector3
					return Vector3(clampf(mp.x, -3.5, 3.5), mp.y, mp.z + 1.4)
	var mural_node := mill.find_child("*mural*", true, false) as Node3D
	if mural_node != null:
		return Vector3(clampf(mural_node.global_position.x, -3.5, 3.5), mural_node.global_position.y, mural_node.global_position.z + 1.4)
	return Vector3(0.0, 0.0, 6.2)


func _move_player_to(scene_node: Node, target: Vector3, sprint: bool, max_time: float) -> void:
	if scene_node == null or not is_instance_valid(scene_node):
		return
	var p_node := scene_node.get("player") as TownPlayer
	if p_node == null:
		return
	var elapsed := 0.0
	while elapsed < max_time and is_instance_valid(scene_node) and is_instance_valid(p_node) and not p_node.input_locked:
		var delta := get_process_delta_time()
		var pos := p_node.global_position
		var diff := Vector2(target.x - pos.x, target.z - pos.z)
		if diff.length() < 0.65:
			break
		p_node.demo_move_dir = diff.normalized()
		p_node.demo_sprint = sprint
		await get_tree().process_frame
		elapsed += delta
	if is_instance_valid(p_node):
		p_node.demo_move_dir = Vector2.ZERO
		p_node.demo_sprint = false


func _face_player_toward(scene_node: Node, pt: Vector3) -> void:
	if scene_node == null or not is_instance_valid(scene_node):
		return
	var p_node := scene_node.get("player") as TownPlayer
	if p_node != null:
		p_node.face_toward_point(pt)


# ---------------------------------------------------------------------------
# Battle & FPS Verification Helpers
# ---------------------------------------------------------------------------
func _pick_living_enemy_idx(battle: BattleController, preferred_uid: String = "") -> int:
	if not preferred_uid.is_empty():
		for i in range(battle.enemies.size()):
			var en := battle.enemies[i]
			if str(en.get("uid", "")) == preferred_uid and int(en.get("hp", 0)) > 0:
				return i
	for i in range(battle.enemies.size()):
		if int(battle.enemies[i].get("hp", 0)) > 0:
			return i
	return 0


func _needs_healing(battle: BattleController) -> bool:
	for a in battle.allies:
		var hp := int(a.get("hp", 0))
		var mhp := maxi(1, int(a.get("max_hp", 1)))
		if hp > 0 and float(hp) / float(mhp) < 0.72:
			return true
	return false


func _verify_boss_unit_spawned(battle: BattleController) -> void:
	for en in battle.enemies:
		if str(en.get("uid", "")) == "ranger_captain":
			_boss_verified = {
				"uid": "ranger_captain",
				"name": str(en.get("name", "")),
				"max_hp": int(en.get("max_hp", 0)),
				"atk": int(en.get("atk", 0)),
				"def": int(en.get("def", 0)),
				"spd": int(en.get("spd", 0)),
				"shield_initial": bool(en.get("shield_active", false)),
				"shield_broken": false,
			}
			if int(en.get("max_hp", 0)) != 360:
				_errors.append("Expected Boss max_hp=360, got %d" % int(en.get("max_hp", 0)))
			return
	_errors.append("Boss enemy uid='ranger_captain' not found in p0_s05_ranger_captain encounter")


func _wait_for_battle_settlement(battle: BattleController, timeout_s: float) -> void:
	var deadline := Time.get_ticks_msec() + int(timeout_s * 1000.0)
	while Time.get_ticks_msec() < deadline and is_instance_valid(battle):
		if battle.has_method("get_ui_snapshot"):
			var snap := battle.get_ui_snapshot()
			if bool(snap.get("result_visible", false)):
				await _wait_seconds(0.35)
				return
		await _wait_seconds(0.10)


func _sample_scene_fps(scene_node: Node, label: String, duration_sec: float) -> Dictionary:
	await _wait_seconds(0.85)
	var p_node: TownPlayer = scene_node.get("player") as TownPlayer if scene_node != null else null
	if p_node != null and not p_node.input_locked:
		p_node.demo_move_dir = Vector2(0.45, -0.35).normalized()
		p_node.demo_sprint = false

	var elapsed := 0.0
	var min_fps := 99999.0
	var max_fps := 0.0
	var frame_count := 0
	var sum_dc := 0.0
	var sum_pr := 0.0
	var start_us := Time.get_ticks_usec()
	var prev_us := start_us

	while elapsed < duration_sec:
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
		if p_node != null and not p_node.input_locked:
			if elapsed > duration_sec * 0.5:
				p_node.demo_move_dir = Vector2(-0.45, 0.35).normalized()

	if p_node != null:
		p_node.demo_move_dir = Vector2.ZERO
		p_node.demo_sprint = false

	var avg_fps := float(frame_count) / maxf(elapsed, 0.01)
	if min_fps > 90000.0:
		min_fps = avg_fps
	return {
		"label": label,
		"duration_s": snappedf(elapsed, 0.01),
		"frames": frame_count,
		"min_fps": snappedf(min_fps, 0.1),
		"avg_fps": snappedf(avg_fps, 0.1),
		"max_fps": snappedf(max_fps, 0.1),
		"draw_calls": int(round(sum_dc / max(1, frame_count))),
		"primitives": int(round(sum_pr / max(1, frame_count))),
	}


func _wait_seconds(sec: float) -> void:
	if sec <= 0.0 or not is_inside_tree():
		return
	await get_tree().create_timer(sec).timeout


func _schedule_deferred_capture(delay_s: float, filename: String) -> void:
	if _skip_screenshots or _captured_tags.has(filename):
		return
	await _wait_seconds(delay_s)
	await _capture_milestone(filename)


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
		var out_path := _out_dir.path_join(filename)
		var err := img.save_png(out_path)
		_last_capture_msec = Time.get_ticks_msec()
		print("[PROLOGUE-E2E] Saved %s (%dx%d) err=%d" % [out_path, img.get_width(), img.get_height(), err])
