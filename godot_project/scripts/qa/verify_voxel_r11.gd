extends Node
class_name VoxelR11Verifier

## Round 11 Fine-Voxel (0.04m) Full E2E QA Verifier & Windmill Stop / Ash-Snow Demo Driver.
## Modes:
##   --voxel-r11-e2e            Full 1080p town -> battle -> return E2E + FPS + 4 milestone PNGs + qa_metrics.json
##   --voxel-r11-windmill-demo  13s cinematic windmill rotation -> damped stop + recoil -> ash snow demo (for --write-movie)

const DELIVERABLES_DIR := "res://../deliverables/round11_voxel_validation"
const METRICS_JSON_PATH := "res://../deliverables/round11_voxel_validation/qa_metrics.json"
const REQUIRED_AREN_CLIPS := ["idle", "walk", "attack", "hit"]
const EXPECTED_SCENES := ["P0_S01", "P0_S02", "P0_S03"]
const EXPECTED_CGS := ["cg_p0_01_mia_charm", "cg_p0_02_wind_resonance"]

var _started: bool = false
var _is_e2e: bool = false
var _is_windmill_demo: bool = false
var _skip_screenshots: bool = false
var _out_dir: String = ""
var _start_ms: int = 0
var _last_capture_msec: int = 0

var _connected_runners: Dictionary = {}
var _visited_scenes: Dictionary = {}
var _visited_cgs: Dictionary = {}
var _choices_seen: Array[Dictionary] = []
var _captured_shots: Dictionary = {}
var _placeholder_hits: Array[Dictionary] = []
var _missing_exact_portraits: Array[Dictionary] = []
var _runner_last_placeholder_counts: Dictionary = {}
var _bubble_overlap_hits: Array[Dictionary] = []
var _bubble_oob_hits: Array[Dictionary] = []
var _errors: Array[String] = []

var _windmill_metrics: Dictionary = {}
var _aren_anim_metrics: Dictionary = {}
var _town_fps_stats: Dictionary = {}
var _spacing_metrics: Dictionary = {}
var _transition_metrics: Dictionary = {}
var _battle_idle_fps_stats: Dictionary = {}
var _battle_combat_fps_stats: Dictionary = {}
var _battle_overlap_audit: Dictionary = {}
var _battle_actions_verified: Dictionary = {
	"aren_normal_attack": false,
	"aren_skill_liefengzhan": false,
	"skill_banner_visible": false,
	"aren_hit_tested": false,
	"limit_break_chenfengheji": false,
	"victory_settlement": false,
	"cg02_verified": false,
}
var _cg01_verified: bool = false
var _return_to_town_metrics: Dictionary = {}


func _ready() -> void:
	_is_e2e = _has_cmdline_flag("--voxel-r11-e2e") or bool(GameState.get("is_voxel_r11_e2e"))
	_is_windmill_demo = _has_cmdline_flag("--voxel-r11-windmill-demo") or bool(GameState.get("is_voxel_r11_windmill_demo"))
	if _is_e2e or _is_windmill_demo:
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
	_is_e2e = _has_cmdline_flag("--voxel-r11-e2e") or bool(GameState.get("is_voxel_r11_e2e"))
	_is_windmill_demo = _has_cmdline_flag("--voxel-r11-windmill-demo") or bool(GameState.get("is_voxel_r11_windmill_demo"))
	_skip_screenshots = _has_cmdline_flag("--no-screenshots") or _is_headless()

	_out_dir = ProjectSettings.globalize_path(DELIVERABLES_DIR)
	DirAccess.make_dir_recursive_absolute(_out_dir)

	if not _is_headless():
		if not _is_windmill_demo:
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
			_fail_and_quit("Failed switching to voxel town scene: err=%d" % err)
			return

	var town := await _wait_for_voxel_town(12.0)
	if town == null:
		_fail_and_quit("Timed out waiting for morningwind_plaza_voxel.tscn")
		return

	if _is_windmill_demo:
		await _run_windmill_demo(town)
		return

	await _run_e2e_flow(town)


# ---------------------------------------------------------------------------
# Mode B: 13s Windmill Stop & Ash-Snow Cinematic Demo (--voxel-r11-windmill-demo)
# ---------------------------------------------------------------------------
func _run_windmill_demo(town: Node) -> void:
	print("[VOXEL-R11-DEMO] Starting 13.0s Windmill Stop & Ash-Snow cinematic sequence")
	await _dismiss_title_overlay_if_visible(town)

	# Hide redundant HUD prompts/panels & CC-BY toast so the voxel miniature diorama shines cleanly
	town.set("input_locked", true)
	town.set("demo_move_dir", Vector2.ZERO)
	town.set("demo_sprint", false)

	for prop_name in ["_top_panel", "_audio_btn", "_prompt_panel"]:
		var ctrl_v: Variant = town.get(prop_name)
		if ctrl_v is Control and is_instance_valid(ctrl_v):
			(ctrl_v as Control).visible = false
	var hud_layer_v: Variant = town.get("_hud_layer")
	if hud_layer_v is CanvasLayer and is_instance_valid(hud_layer_v):
		(hud_layer_v as CanvasLayer).visible = false

	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		var toast_v: Variant = am.get("_toast_panel")
		if toast_v is Control and is_instance_valid(toast_v):
			(toast_v as Control).visible = false

	# Position Aren near fountain plaza looking toward windmill so he reads cleanly in the foreground
	var player := town.get("player") as CharacterBody3D
	var p_vis := town.get("_player_visual") as Node3D
	if player != null:
		player.global_position = Vector3(1.85, 0.0, 2.35)
		town.set("_prev_phys_pos", player.global_position)
		town.set("_curr_phys_pos", player.global_position)
	if p_vis != null:
		p_vis.rotation.y = deg_to_rad(145.0)
	if town.has_method("play_player_anim"):
		town.call("play_player_anim", "idle", 0.0)

	# Dedicated showcase camera framing Fountain + Bakery eaves/chimney + Plaza pavers + NE Terrace + Full Windmill Tower & 4 Blades
	var demo_cam := Camera3D.new()
	demo_cam.name = "WindmillDemoCamera"
	demo_cam.fov = 33.5
	demo_cam.near = 0.2
	demo_cam.far = 220.0
	var cam_attrs := CameraAttributesPractical.new()
	cam_attrs.dof_blur_far_enabled = true
	cam_attrs.dof_blur_far_distance = 36.0
	cam_attrs.dof_blur_far_transition = 10.0
	cam_attrs.dof_blur_near_enabled = true
	cam_attrs.dof_blur_near_distance = 15.0
	cam_attrs.dof_blur_near_transition = 4.0
	cam_attrs.dof_blur_amount = 0.08
	demo_cam.attributes = cam_attrs
	town.add_child(demo_cam)
	demo_cam.global_position = Vector3(2.8, 7.6, 17.5)
	demo_cam.look_at(Vector3(4.1, 2.75, -3.5), Vector3.UP)
	demo_cam.current = true

	var blades := town.call("get_windmill_blades_node") as Node3D if town.has_method("get_windmill_blades_node") else null
	var env_rig := town.call("get_environment_rig") as Node if town.has_method("get_environment_rig") else null
	var rot_0 := blades.rotation.z if blades != null else 0.0

	var sim_t := 0.0
	var triggered_stop := false
	var rot_at_trigger := rot_0
	var rot_at_75 := rot_0
	var recorded_75 := false
	var max_recoil_speed := 0.0
	var saw_recoil := false

	while sim_t < 13.05 and is_inside_tree():
		if hud_layer_v is CanvasLayer and is_instance_valid(hud_layer_v) and (hud_layer_v as CanvasLayer).visible:
			(hud_layer_v as CanvasLayer).visible = false
		if am != null:
			var toast_v2: Variant = am.get("_toast_panel")
			if toast_v2 is Control and is_instance_valid(toast_v2) and (toast_v2 as Control).visible:
				(toast_v2 as Control).visible = false

		await get_tree().process_frame
		var dt := get_process_delta_time()
		sim_t += dt

		if demo_cam != null and is_instance_valid(demo_cam):
			demo_cam.current = true

		if not triggered_stop and sim_t >= 3.20:
			triggered_stop = true
			rot_at_trigger = blades.rotation.z if blades != null else 0.0
			if town.has_method("trigger_windmill_stop_ash_demo"):
				town.call("trigger_windmill_stop_ash_demo", 4.0)
			print("[VOXEL-R11-DEMO] t=%.2fs Triggered play_windmill_stop_and_ash_snow(4.0s)" % sim_t)

		if triggered_stop and env_rig != null:
			var spd := float(env_rig.call("get_windmill_angular_speed_deg")) if env_rig.has_method("get_windmill_angular_speed_deg") else 0.0
			if spd < -0.5:
				saw_recoil = true
				max_recoil_speed = minf(max_recoil_speed, spd)

		if not recorded_75 and sim_t >= 7.50:
			recorded_75 = true
			rot_at_75 = blades.rotation.z if blades != null else 0.0
			var spd_75 := float(env_rig.call("get_windmill_angular_speed_deg")) if (env_rig != null and env_rig.has_method("get_windmill_angular_speed_deg")) else -1.0
			var stopped_75 := bool(env_rig.call("is_windmill_stopped")) if (env_rig != null and env_rig.has_method("is_windmill_stopped")) else false
			print("[VOXEL-R11-DEMO] t=%.2fs Windmill state: speed=%.3f deg/s stopped=%s saw_recoil=%s (min_recoil=%.2f deg/s)" % [
				sim_t, spd_75, str(stopped_75), str(saw_recoil), max_recoil_speed
			])

	var rot_end := blades.rotation.z if blades != null else 0.0
	var final_spd := float(env_rig.call("get_windmill_angular_speed_deg")) if (env_rig != null and env_rig.has_method("get_windmill_angular_speed_deg")) else -1.0
	var final_stopped := bool(env_rig.call("is_windmill_stopped")) if (env_rig != null and env_rig.has_method("is_windmill_stopped")) else false
	var spin_delta_deg := absf(rad_to_deg(rot_at_trigger - rot_0))
	var settle_drift_deg := absf(rad_to_deg(rot_end - rot_at_75))

	print("[VOXEL-R11-DEMO] Complete t=%.2fs | sunny_spin_deg=%.2f | post_7.5s_drift_deg=%.4f | final_spd=%.3f | stopped=%s" % [
		sim_t, spin_delta_deg, settle_drift_deg, final_spd, str(final_stopped)
	])
	get_tree().quit(0)


# ---------------------------------------------------------------------------
# Mode A: Full E2E Verification (--voxel-r11-e2e)
# ---------------------------------------------------------------------------
func _run_e2e_flow(town: Node) -> void:
	print("[VOXEL-R11-QA] Starting Round 11 Full E2E QA (story_mode=%s skip_shots=%s)" % [
		str(GameState.story_mode), str(_skip_screenshots)
	])

	if not bool(GameState.story_mode):
		_errors.append("GameState.story_mode must be true for --voxel-r11-e2e")

	await _dismiss_title_overlay_if_visible(town)
	await _wait_rt_seconds(0.35)

	# 1. Verify Windmill rotation & Aren 4 animation tracks
	await _verify_windmill_rotation(town)
	_verify_aren_animations(town)

	var player := town.get("player") as CharacterBody3D
	if player == null:
		_fail_and_quit("Missing Player CharacterBody3D in morningwind_plaza_voxel")
		return

	if str(GameState.prologue_stage) != "p0_s01_morris":
		_errors.append("Expected initial prologue_stage='p0_s01_morris', got '%s'" % str(GameState.prologue_stage))

	# 2. Walk to Morris near Fountain -> stop at P0_S01_002 -> capture voxel_01_plaza_fountain.png
	var morris_pos := town.call("get_npc_position", "morris") as Vector3
	var morris_approach := morris_pos + Vector3(-1.12, 0.0, 0.22)
	print("[VOXEL-R11-QA] Stage 1a: Walking to Morris near fountain -> ", morris_approach)
	await _move_player_3d_to(town, player, morris_approach, false, 8.0)
	await _wait_rt_seconds(0.10)

	var morris_pre_m := Vector2(player.global_position.x - morris_pos.x, player.global_position.z - morris_pos.z).length()
	if town.has_method("trigger_interact"):
		town.call("trigger_interact")

	var town_runner := await _wait_for_active_dialogue_runner(town, 4.0)
	if town_runner == null:
		_errors.append("P0_S01 Beat 1 (Morris) DialogueRunner did not activate")
	else:
		await _wait_rt_seconds(0.30)
		var morris_post_m := Vector2(player.global_position.x - morris_pos.x, player.global_position.z - morris_pos.z).length()
		var sp_dict: Variant = town.call("get_last_dialogue_spacing") if town.has_method("get_last_dialogue_spacing") else {}
		_spacing_metrics["morris_pre_m"] = snappedf(morris_pre_m, 0.001)
		_spacing_metrics["morris_post_m"] = snappedf(morris_post_m, 0.001)
		_spacing_metrics["morris_stepped_back"] = bool((sp_dict as Dictionary).get("stepped_back", false)) if sp_dict is Dictionary else false
		if morris_post_m < 1.35:
			_errors.append("Morris polite dialogue spacing < 1.35m (pre=%.3f post=%.3f)" % [morris_pre_m, morris_post_m])

		await _drive_dialogue_runner(town_runner, {}, func(nid: String, _cg_id: String):
			if nid == "P0_S01_002":
				await _wait_rt_seconds(0.24)
				_audit_speech_bubble_layout(town, "P0_S01_002")
				await _capture_milestone("voxel_01_plaza_fountain.png")
		)

	if str(GameState.prologue_stage) != "p0_s01_mia":
		_errors.append("Expected prologue_stage='p0_s01_mia' after Morris, got '%s'" % str(GameState.prologue_stage))

	# 3. Sprint 2.5s across plaza to sample Town FPS, draw calls, camera stability, and grounding
	_town_fps_stats = await _sample_town_sprint_fps(town, player, 2.5)
	print("[VOXEL-R11-QA] Town Voxel FPS: min=%.1f avg=%.1f max=%.1f dc=%d dist=%.2fm" % [
		float(_town_fps_stats.get("min_fps", 0.0)),
		float(_town_fps_stats.get("avg_fps", 0.0)),
		float(_town_fps_stats.get("max_fps", 0.0)),
		int(_town_fps_stats.get("draw_calls", 0)),
		float(_town_fps_stats.get("total_distance_m", 0.0)),
	])

	# 4. Walk closely to Mia at Bakery -> polite step-back >= 1.35m -> P0_S01_010 -> voxel_02_bakery_dialogue.png -> cg_p0_01_mia_charm
	var mia_pos := town.call("get_npc_position", "mia") as Vector3
	var mia_approach := mia_pos + Vector3(-1.05, 0.0, 0.16)
	print("[VOXEL-R11-QA] Stage 1b: Running to Mia Bakery -> ", mia_approach)
	await _move_player_3d_to(town, player, mia_approach, true, 8.0)
	await _wait_rt_seconds(0.10)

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
				await _wait_rt_seconds(0.24)
				_audit_speech_bubble_layout(town, "P0_S01_010")
				await _capture_milestone("voxel_02_bakery_dialogue.png")
			elif cg_id == "cg_p0_01_mia_charm" and not _cg01_verified:
				if nid == "P0_S01_020a" or nid == "P0_S01_020b":
					await _wait_rt_seconds(0.32)
					_audit_cg_overlay_not_fallback(town, cg_id)
					_cg01_verified = true
		)

	if str(GameState.prologue_stage) != "p0_s02_north_gate":
		_errors.append("Expected prologue_stage='p0_s02_north_gate' after Mia, got '%s'" % str(GameState.prologue_stage))

	# 5. Walk to North Gate Arch -> meet Baron & Lina -> stop at P0_S02_003 -> voxel_03_north_gate.png
	# Route cleanly south of Mia (6.15, 2.15) via (6.25, 0.0, 3.25) so Aren never clips her collider
	await _move_player_3d_to(town, player, Vector3(6.25, 0.0, 3.25), true, 4.0)
	var baron_pos := town.call("get_npc_position", "baron") as Vector3
	var gate_approach := Vector3(baron_pos.x - 1.38, 0.0, baron_pos.z + 0.52)
	print("[VOXEL-R11-QA] Stage 1c: Walking to North Gate party -> ", gate_approach, " (from ", player.global_position, ")")
	await _move_player_3d_to(town, player, gate_approach, true, 8.0)

	town_runner = await _wait_for_active_dialogue_runner(town, 2.0)
	if town_runner == null:
		if town.has_method("trigger_interact"):
			town.call("trigger_interact")
		town_runner = await _wait_for_active_dialogue_runner(town, 2.5)

	var trans_start_us := 0
	if town_runner == null:
		_errors.append("P0_S02 (North Gate) DialogueRunner did not activate")
	else:
		await _drive_dialogue_runner(town_runner, {"P0_S02_012": 0}, func(nid: String, _cg_id: String):
			if nid == "P0_S02_003":
				await _wait_rt_seconds(0.24)
				_audit_speech_bubble_layout(town, "P0_S02_003")
				await _capture_milestone("voxel_03_north_gate.png")
			elif nid == "P0_S02_025":
				trans_start_us = Time.get_ticks_usec()
		)

	# 6. Transition to battle_scene_voxel.tscn (walk through NorthGate Area3D if scene hasn't transitioned on P0_S02 end)
	if not bool(GameState.get("_transitioning")) and _is_voxel_town_scene(get_tree().current_scene):
		print("[VOXEL-R11-QA] Walking through NorthGate Area3D toward exit...")
		trans_start_us = Time.get_ticks_usec()
		await _walk_through_north_gate(town, player, 4.5)

	if trans_start_us == 0:
		trans_start_us = Time.get_ticks_usec()

	var battle := await _wait_for_voxel_battle_and_measure_transition(trans_start_us, 14.0)
	if battle == null:
		_fail_and_quit("Timed out waiting for battle_scene_voxel.tscn")
		return

	print("[VOXEL-R11-QA] Stage 2: Entered Battle Voxel (encounter=%s trans_ms=%.1f)" % [
		str(GameState.get("active_encounter_id")),
		float(_transition_metrics.get("total_transition_ms", 0.0)),
	])

	if battle.has_method("is_opening_playing") and bool(battle.call("is_opening_playing")):
		if battle.has_method("skip_opening_sweep"):
			battle.call("skip_opening_sweep")
		var sw_deadline := Time.get_ticks_msec() + 3000
		while bool(battle.call("is_opening_playing")) and Time.get_ticks_msec() < sw_deadline:
			await get_tree().process_frame

	# Drive P0_S03 pre-battle dialogue (P0_S03_001..010)
	var b_runner := await _wait_for_active_dialogue_runner(battle, 4.0)
	if b_runner != null:
		await _drive_dialogue_runner(b_runner, {"P0_S03_006": 1}, Callable())
	else:
		_errors.append("P0_S03 pre-battle dialogue did not activate")

	# Wait for player turn ready (MAIN_CMD)
	var turn_deadline := Time.get_ticks_msec() + 5000
	while is_instance_valid(battle) and (not bool(battle.get("awaiting_player_input")) or bool(battle.get("action_busy"))) and Time.get_ticks_msec() < turn_deadline:
		await get_tree().process_frame

	# Sample static Battle FPS before target screenshot
	_battle_idle_fps_stats = await _sample_battle_idle_fps(battle, 1.8)
	print("[VOXEL-R11-QA] Battle Static FPS: min=%.1f avg=%.1f max=%.1f dc=%d" % [
		float(_battle_idle_fps_stats.get("min_fps", 0.0)),
		float(_battle_idle_fps_stats.get("avg_fps", 0.0)),
		float(_battle_idle_fps_stats.get("max_fps", 0.0)),
		int(_battle_idle_fps_stats.get("draw_calls", 0)),
	])

	# Enter SELECT_TARGET on Slime (TargetScope.ENEMY_SINGLE == 1) -> audit UI overlap -> capture voxel_04_grassland_battle.png
	var slime_idx := _pick_living_enemy_idx(battle, "slime")
	if battle.has_method("select_target_for_test"):
		battle.call("select_target_for_test", slime_idx, 1)
	elif battle.has_method("enter_target_select_for_test"):
		battle.call("enter_target_select_for_test", 1)
	await _wait_rt_seconds(0.28)

	if battle.has_method("get_layout_overlap_audit"):
		var audit_v: Variant = battle.call("get_layout_overlap_audit")
		if audit_v is Dictionary:
			_battle_overlap_audit = audit_v as Dictionary
			if int(_battle_overlap_audit.get("overlap_count", 0)) > 0:
				_errors.append("Battle HUD overlapped combatants: %s" % str(_battle_overlap_audit.get("overlaps", [])))

	await _capture_milestone("voxel_04_grassland_battle.png")

	if battle.has_method("_cancel_target_select"):
		battle.call("_cancel_target_select")
	await _wait_rt_seconds(0.12)

	# 7. Combat Loop (normal attack + 烈风斩 + SkillBannerOverlay + hit reaction + CG02 + Limit Break + Combat FPS)
	var combat_frames := 0
	var combat_sum_dt_s := 0.0
	var combat_min_fps := 99999.0
	var combat_max_fps := 0.0
	var combat_sum_dc := 0.0
	var combat_sum_pr := 0.0

	var guard_deadline := Time.get_ticks_msec() + 95000
	while is_instance_valid(battle) and not bool(battle.get("battle_over")) and Time.get_ticks_msec() < guard_deadline:
		var active_r := _find_dialogue_runner(battle)
		if active_r != null and bool(active_r.call("is_active")):
			await _drive_dialogue_runner(active_r, {}, func(nid: String, cg_id: String):
				if cg_id == "cg_p0_02_wind_resonance" and not bool(_battle_actions_verified["cg02_verified"]):
					if nid == "P0_S03_014" or nid == "P0_S03_015":
						await _wait_rt_seconds(0.32)
						_audit_cg_overlay_not_fallback(battle, cg_id)
						_battle_actions_verified["cg02_verified"] = true
			)
			continue

		var banner := _find_skill_banner_overlay(battle)
		if banner != null and banner.visible:
			_battle_actions_verified["skill_banner_visible"] = true

		if bool(battle.get("awaiting_player_input")) and not bool(battle.get("action_busy")):
			await _wait_rt_seconds(0.18)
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

			# Ensure we test BOTH Aren normal attack AND Aren skill 烈风斩 before firing Limit Break!
			if uid == "aren" and not bool(_battle_actions_verified["aren_normal_attack"]):
				_battle_actions_verified["aren_normal_attack"] = true
				var tgt := _pick_living_enemy_idx(battle, "skeleton_warrior")
				print("[VOXEL-R11-QA] Aren normal attack on enemy_idx=%d" % tgt)
				battle.call("execute_ally_attack", tgt)
			elif uid == "aren" and not bool(_battle_actions_verified["aren_skill_liefengzhan"]) and int(active_u.get("mp", 0)) >= int(active_u.get("skill_mp", 12)):
				_battle_actions_verified["aren_skill_liefengzhan"] = true
				var tgt_sk := _pick_living_enemy_idx(battle, "skeleton_warrior")
				print("[VOXEL-R11-QA] Aren skill 【烈风斩】 on enemy_idx=%d" % tgt_sk)
				_watch_skill_banner_during_action(battle)
				battle.call("execute_ally_skill", tgt_sk)
			elif float(GameState.get("limit_gauge")) >= 100.0 and bool(_battle_actions_verified["aren_normal_attack"]) and bool(_battle_actions_verified["aren_skill_liefengzhan"]) and not bool(_battle_actions_verified["limit_break_chenfengheji"]):
				if not bool(_battle_actions_verified["aren_hit_tested"]) and battle.has_method("trigger_unit_hit_for_test"):
					battle.call("trigger_unit_hit_for_test", "ally", "aren", 18)
					_battle_actions_verified["aren_hit_tested"] = true
					await _wait_rt_seconds(0.35)
				_battle_actions_verified["limit_break_chenfengheji"] = true
				print("[VOXEL-R11-QA] Executing Limit Break 【晨风合击】!")
				_watch_skill_banner_during_action(battle)
				battle.call("execute_limit_break")
			elif uid == "baron":
				battle.call("execute_ally_defend")
			elif uid == "lina":
				if _needs_healing(battle) and int(active_u.get("mp", 0)) >= int(active_u.get("skill_mp", 14)):
					_watch_skill_banner_during_action(battle)
					battle.call("execute_ally_skill")
				else:
					battle.call("execute_ally_defend")
			elif uid == "aren":
				if int(active_u.get("mp", 0)) >= int(active_u.get("skill_mp", 12)):
					battle.call("execute_ally_skill", _pick_living_enemy_idx(battle))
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
	print("[VOXEL-R11-QA] Battle Combat FPS: min=%.1f avg=%.1f max=%.1f dc=%d" % [
		float(_battle_combat_fps_stats.get("min_fps", 0.0)),
		float(_battle_combat_fps_stats.get("avg_fps", 0.0)),
		float(_battle_combat_fps_stats.get("max_fps", 0.0)),
		int(_battle_combat_fps_stats.get("draw_calls", 0)),
	])

	# Wait for Victory Settlement & confirm return to town
	var settled := await _wait_for_battle_settlement(battle, 10.0)
	_battle_actions_verified["victory_settlement"] = settled
	if not settled:
		_errors.append("Battle victory settlement panel did not appear")

	await _wait_rt_seconds(0.35)
	if battle.has_method("confirm_return_to_town"):
		battle.call("confirm_return_to_town")

	# Drive P0_S03 post-battle dialogue (P0_S03_019..025 -> END_SCENE -> transitions to morningwind_plaza_voxel)
	var post_deadline := Time.get_ticks_msec() + 18000
	while Time.get_ticks_msec() < post_deadline and is_instance_valid(battle) and _is_voxel_battle_scene(get_tree().current_scene):
		var r_post := _find_dialogue_runner(battle)
		if r_post != null and bool(r_post.call("is_active")):
			await _drive_dialogue_runner(r_post, {}, Callable())
			continue
		await _wait_rt_seconds(0.10)

	# Verify clean return to morningwind_plaza_voxel.tscn at north_return safe point
	var ret_town := await _wait_for_voxel_town(10.0)
	if ret_town == null:
		_errors.append("Timed out returning from battle to morningwind_plaza_voxel.tscn")
	else:
		await _wait_rt_seconds(0.65)
		var still_town := _is_voxel_town_scene(get_tree().current_scene)
		var ret_player := ret_town.get("player") as CharacterBody3D
		var ret_pos := ret_player.global_position if ret_player != null else Vector3.ZERO
		var input_unlocked := not bool(ret_town.get("input_locked"))
		var exit_trig := bool(ret_town.get("_exit_triggered"))
		if not still_town or exit_trig:
			_errors.append("Returned to north_return but scene falsely triggered exit (still_town=%s exit=%s)" % [str(still_town), str(exit_trig)])
		if not input_unlocked:
			_errors.append("Returned to town with input_locked=true")

		# Also verify walking through the physical NorthGate Area3D works cleanly
		var area_exit_ok := false
		if still_town and ret_player != null and not exit_trig:
			area_exit_ok = await _walk_through_north_gate(ret_town, ret_player, 4.5)
			if not area_exit_ok:
				_errors.append("Walking northward through NorthGate Area3D did not trigger battle transition")

		_return_to_town_metrics = {
			"returned_cleanly": still_town and not exit_trig,
			"spawn_mode": str(GameState.get("town_spawn_mode")),
			"prologue_stage": str(GameState.get("prologue_stage")),
			"return_pos": [snappedf(ret_pos.x, 0.001), snappedf(ret_pos.y, 0.001), snappedf(ret_pos.z, 0.001)],
			"input_unlocked": input_unlocked,
			"north_exit_area3d_verified": area_exit_ok,
		}

	_finalize_and_quit()


func _watch_skill_banner_during_action(battle: Node) -> void:
	var deadline := Time.get_ticks_msec() + 1800
	var banner := _find_skill_banner_overlay(battle)
	while Time.get_ticks_msec() < deadline and is_instance_valid(battle):
		if banner == null:
			banner = _find_skill_banner_overlay(battle)
		if banner != null and banner.visible:
			_battle_actions_verified["skill_banner_visible"] = true
			return
		await get_tree().process_frame


func _walk_through_north_gate(town: Node, player: CharacterBody3D, timeout_s: float) -> bool:
	# NorthGate is at (12.4, 0, -0.6) rotated -38 deg; outward_dir = (+0.6157, 0, -0.7880)
	var gate_exit_target := Vector3(13.0, 0.0, -1.35)
	var start_ms := Time.get_ticks_msec()
	var max_ms := int(timeout_s * 1000.0)
	while Time.get_ticks_msec() - start_ms < max_ms and is_instance_valid(town) and is_instance_valid(player):
		if bool(town.get("_exit_triggered")) or bool(GameState.get("_transitioning")) or _is_voxel_battle_scene(get_tree().current_scene):
			town.call("set_demo_input", Vector2.ZERO, false)
			return true
		var dx := gate_exit_target.x - player.global_position.x
		var dz := gate_exit_target.z - player.global_position.z
		var dir2 := Vector2(dx, dz)
		if dir2.length_squared() < 0.04:
			dir2 = Vector2(0.6157, -0.7880)
		town.call("set_demo_input", dir2.normalized(), true)
		await get_tree().process_frame
	if is_instance_valid(town) and town.has_method("set_demo_input"):
		town.call("set_demo_input", Vector2.ZERO, false)
	return bool(town.get("_exit_triggered")) or bool(GameState.get("_transitioning")) or _is_voxel_battle_scene(get_tree().current_scene)


func _finalize_and_quit() -> void:
	for sc in EXPECTED_SCENES:
		if not _visited_scenes.has(sc):
			_errors.append("Dialogue scene not visited: %s" % sc)
	for cg in EXPECTED_CGS:
		if not _visited_cgs.has(cg):
			_errors.append("Event CG not visited: %s" % cg)
	if not _cg01_verified:
		_errors.append("cg_p0_01_mia_charm not verified visible without fallback")
	if not bool(_battle_actions_verified["cg02_verified"]):
		_errors.append("cg_p0_02_wind_resonance not verified visible without fallback")
	if not bool(_battle_actions_verified["aren_normal_attack"]):
		_errors.append("Aren normal attack not verified")
	if not bool(_battle_actions_verified["aren_skill_liefengzhan"]):
		_errors.append("Aren skill 【烈风斩】 not verified")
	if not bool(_battle_actions_verified["skill_banner_visible"]):
		_errors.append("SkillBannerOverlay was never observed visible during combat")

	if not _skip_screenshots:
		for fn in [
			"voxel_01_plaza_fountain.png",
			"voxel_02_bakery_dialogue.png",
			"voxel_03_north_gate.png",
			"voxel_04_grassland_battle.png",
		]:
			if not FileAccess.file_exists(_out_dir.path_join(fn)):
				_errors.append("Missing required voxel screenshot: %s" % fn)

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
		"mode": "voxel_r11_e2e",
		"wall_time_s": snappedf(wall_s, 0.01),
		"resolution": "1920x1080",
		"windmill_rotation": _windmill_metrics,
		"aren_animation_tracks": _aren_anim_metrics,
		"town_fps_2_5s": _town_fps_stats,
		"dialogue_polite_spacing": {
			"morris_pre_m": _spacing_metrics.get("morris_pre_m", 0.0),
			"morris_post_m": _spacing_metrics.get("morris_post_m", 0.0),
			"morris_stepped_back": _spacing_metrics.get("morris_stepped_back", false),
			"mia_pre_m": _spacing_metrics.get("mia_pre_m", 0.0),
			"mia_post_m": _spacing_metrics.get("mia_post_m", 0.0),
			"mia_stepped_back": _spacing_metrics.get("mia_stepped_back", false),
			"bubble_overlap_count": _bubble_overlap_hits.size(),
			"bubble_overlap_hits": _bubble_overlap_hits,
			"bubble_oob_count": _bubble_oob_hits.size(),
			"bubble_oob_hits": _bubble_oob_hits,
		},
		"transition_ms": _transition_metrics,
		"battle_static_fps": _battle_idle_fps_stats,
		"battle_combat_fps": _battle_combat_fps_stats,
		"battle_ui_overlap_audit": _battle_overlap_audit,
		"battle_actions_verified": _battle_actions_verified,
		"cg01_verified": _cg01_verified,
		"return_to_town": _return_to_town_metrics,
		"visited_scenes": _visited_scenes.keys(),
		"visited_cgs": _visited_cgs.keys(),
		"choices_seen": _choices_seen,
		"placeholder_hits_count": _placeholder_hits.size(),
		"placeholder_hits": _placeholder_hits,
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

	print("[VOXEL-R11-QA] Complete in %.2fs | status=%s | errors=%d | report=%s" % [
		wall_s, report["overall_status"], _errors.size(), abs_rep
	])
	for err in _errors:
		push_error("[VOXEL-R11-QA-ERR] " + err)
	get_tree().quit(0 if _errors.is_empty() else 1)


func _fail_and_quit(reason: String) -> void:
	_errors.append(reason)
	_finalize_and_quit()


# ---------------------------------------------------------------------------
# Verification Helpers
# ---------------------------------------------------------------------------
func _verify_windmill_rotation(town: Node) -> void:
	var blades := town.call("get_windmill_blades_node") as Node3D if town.has_method("get_windmill_blades_node") else null
	if blades == null:
		_windmill_metrics = {"found": false, "delta_deg": 0.0}
		_errors.append("Missing windmill blades node in morningwind_plaza_voxel")
		return
	var rot0 := blades.rotation.z
	await _wait_rt_seconds(0.40)
	var rot1 := blades.rotation.z if is_instance_valid(blades) else rot0
	var delta_rad := absf(wrapf(rot1 - rot0, -PI, PI))
	var delta_deg := rad_to_deg(delta_rad)
	_windmill_metrics = {
		"found": true,
		"node_name": blades.name,
		"rot_initial_deg": snappedf(rad_to_deg(rot0), 0.01),
		"rot_after_0_4s_deg": snappedf(rad_to_deg(rot1), 0.01),
		"delta_deg": snappedf(delta_deg, 0.01),
		"approx_deg_per_sec": snappedf(delta_deg / 0.40, 0.1),
	}
	if delta_deg < 6.0:
		_errors.append("Windmill blades did not rotate over 0.40s (delta_deg=%.2f)" % delta_deg)


func _verify_aren_animations(town: Node) -> void:
	var ap := town.get("_player_anim") as AnimationPlayer
	if ap == null:
		_aren_anim_metrics = {"found": false}
		_errors.append("Missing Aren AnimationPlayer in morningwind_plaza_voxel")
		return
	var avail := ap.get_animation_list()
	var clips_found := {}
	var track_counts := {}
	var durations := {}
	var missing: Array[String] = []
	var ap_root := ap.get_node_or_null(ap.root_node)
	var unresolved: Array[String] = []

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

	_aren_anim_metrics = {
		"found": true,
		"animation_list": Array(avail),
		"clips_found": clips_found,
		"track_counts": track_counts,
		"durations_s": durations,
		"missing_clips": missing,
		"unresolved_tracks": unresolved,
	}
	if not missing.is_empty():
		_errors.append("Aren missing required animation tracks: %s" % str(missing))
	if not unresolved.is_empty():
		_errors.append("Aren unresolved animation tracks: %s" % str(unresolved))


func _sample_town_sprint_fps(town: Node, player: CharacterBody3D, duration_sec: float) -> Dictionary:
	await _wait_rt_seconds(0.25)
	var follow_cam := town.get("follow_cam") as Camera3D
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
		var dir := Vector2(-0.88, 0.48).normalized()
		if elapsed >= 0.60 and elapsed < 1.25:
			dir = Vector2(-1.0, 0.0)
		elif elapsed >= 1.25:
			dir = Vector2(1.0, 0.0)
		town.call("set_demo_input", dir, true)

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
	var cam_ok := max_cam_step < 0.60
	var grounded_ok := max_abs_y < 0.15
	if total_dist < 5.0:
		_errors.append("Aren moved only %.2fm during 2.5s sprint (possible stuck/collision)" % total_dist)
	if not cam_ok:
		_errors.append("FollowCamera jump detected during sprint (max_cam_step=%.3fm)" % max_cam_step)
	if not grounded_ok:
		_errors.append("Aren Y drifted out of ground tolerance during sprint (max_abs_y=%.3fm)" % max_abs_y)

	return {
		"duration_s": snappedf(elapsed, 0.01),
		"frames": frame_count,
		"min_fps": snappedf(min_fps, 0.1),
		"avg_fps": snappedf(avg_fps, 0.1),
		"max_fps": snappedf(max_fps, 0.1),
		"draw_calls": int(round(sum_dc / float(maxi(1, frame_count)))),
		"primitives": int(round(sum_pr / float(maxi(1, frame_count)))),
		"total_distance_m": snappedf(total_dist, 0.01),
		"max_cam_step_m": snappedf(max_cam_step, 0.001),
		"max_abs_y_m": snappedf(max_abs_y, 0.001),
		"cam_jitter_ok": cam_ok,
		"grounded_ok": grounded_ok,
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


func _move_player_3d_to(town: Node, player: CharacterBody3D, target: Vector3, sprint: bool, max_time_s: float) -> void:
	var start_ms := Time.get_ticks_msec()
	var max_ms := int(max_time_s * 1000.0)
	var last_pos := player.global_position
	var stall_ms := 0
	var prev_ms := start_ms

	while Time.get_ticks_msec() - start_ms < max_ms and is_instance_valid(town) and is_instance_valid(player):
		var runner := _find_dialogue_runner(town)
		if runner != null and bool(runner.call("is_active")):
			break
		var now_ms := Time.get_ticks_msec()
		var dt_ms := now_ms - prev_ms
		prev_ms = now_ms

		var dx := target.x - player.global_position.x
		var dz := target.z - player.global_position.z
		var dist := Vector2(dx, dz).length()
		if dist <= 0.14:
			break

		if player.global_position.distance_to(last_pos) < 0.01:
			stall_ms += dt_ms
			if stall_ms > 450 and dist <= 0.55:
				break
		else:
			stall_ms = 0
		last_pos = player.global_position

		town.call("set_demo_input", Vector2(dx, dz).normalized(), sprint and dist > 0.75)
		await get_tree().process_frame

	if is_instance_valid(town) and town.has_method("set_demo_input"):
		town.call("set_demo_input", Vector2.ZERO, false)


# ---------------------------------------------------------------------------
# Scene & Dialogue Discovery Helpers
# ---------------------------------------------------------------------------
func _is_voxel_town_scene(cur: Node) -> bool:
	if cur == null or not is_instance_valid(cur):
		return false
	if cur.scene_file_path.ends_with("morningwind_plaza_voxel.tscn"):
		return true
	var scr := cur.get_script() as Script
	return scr != null and scr.resource_path.contains("morningwind_plaza_voxel_controller")


func _is_voxel_battle_scene(cur: Node) -> bool:
	if cur == null or not is_instance_valid(cur):
		return false
	if cur.scene_file_path.ends_with("battle_scene_voxel.tscn"):
		return true
	var scr := cur.get_script() as Script
	return scr != null and scr.resource_path.contains("battle_voxel_controller")


func _wait_for_voxel_town(timeout_s: float) -> Node:
	var deadline := Time.get_ticks_msec() + int(timeout_s * 1000.0)
	while Time.get_ticks_msec() < deadline:
		var cur := get_tree().current_scene
		if _is_voxel_town_scene(cur):
			return cur
		await get_tree().process_frame
	return null


func _wait_for_voxel_battle_and_measure_transition(trans_start_us: int, timeout_s: float) -> Node:
	var deadline := Time.get_ticks_msec() + int(timeout_s * 1000.0)
	var prev_us := Time.get_ticks_usec()
	var peak_frame_ms := 0.0
	var scene_switch_ms := 0.0
	var switched := false
	var battle_node: Node = null
	var actual_start_us := trans_start_us
	var saw_transitioning := bool(GameState.get("_transitioning"))

	while Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		var now_us := Time.get_ticks_usec()
		var dt_ms := float(now_us - prev_us) / 1000.0
		prev_us = now_us

		if not saw_transitioning and bool(GameState.get("_transitioning")):
			saw_transitioning = true
			actual_start_us = now_us
			peak_frame_ms = 0.0

		var cur := get_tree().current_scene
		if not switched and _is_voxel_battle_scene(cur):
			switched = true
			battle_node = cur
			scene_switch_ms = float(now_us - actual_start_us) / 1000.0

		if saw_transitioning:
			peak_frame_ms = maxf(peak_frame_ms, dt_ms)

		if switched and not bool(GameState.get("_transitioning")):
			_transition_metrics = {
				"total_transition_ms": snappedf(float(now_us - actual_start_us) / 1000.0, 0.1),
				"scene_switch_ms": snappedf(scene_switch_ms, 0.1),
				"peak_frame_ms_during_transition": snappedf(peak_frame_ms, 0.2),
			}
			return battle_node

	if switched:
		_transition_metrics = {
			"total_transition_ms": snappedf(float(Time.get_ticks_usec() - actual_start_us) / 1000.0, 0.1),
			"scene_switch_ms": snappedf(scene_switch_ms, 0.1),
			"peak_frame_ms_during_transition": snappedf(peak_frame_ms, 0.2),
		}
		return battle_node
	return null


func _dismiss_title_overlay_if_visible(town: Node) -> void:
	var title_ov: Node = town.get("_title_overlay") as Node
	if title_ov != null and bool(title_ov.get("visible")):
		if _is_windmill_demo and title_ov.has_method("close_title_immediate"):
			title_ov.call("close_title_immediate")
			town.set("_title_active", false)
			if town.has_method("_set_main_hud_visible"):
				town.call("_set_main_hud_visible", false)
			return
		var accept_deadline := Time.get_ticks_msec() + 2000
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


func _wait_for_battle_settlement(battle: Node, timeout_s: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(timeout_s * 1000.0)
	while Time.get_ticks_msec() < deadline and is_instance_valid(battle):
		if battle.has_method("get_ui_snapshot"):
			var snap_v: Variant = battle.call("get_ui_snapshot")
			if snap_v is Dictionary and bool((snap_v as Dictionary).get("result_visible", false)):
				return true
		var rp: Variant = battle.get("_result_panel")
		if rp is Control and bool((rp as Control).visible):
			return true
		await _wait_rt_seconds(0.10)
	return false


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
		print("[VOXEL-R11-QA] Saved %s (%dx%d) err=%d" % [out_path, img.get_width(), img.get_height(), err])
