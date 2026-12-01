extends Node
class_name AutoDemoRunner

const PrologueE2ERunnerScript := preload("res://scripts/qa/prologue_e2e_runner.gd")
const R9SceneVerifierScript := preload("res://scripts/qa/r9_scene_verifier.gd")
const LOCKED_CAMS_PATH := "res://../deliverables/round2_final/locked_before_after_cameras.json"
const ROUND2_FINAL_DIR := "res://../deliverables/round2_final"

var _running: bool = false
var _cap_04_done: bool = false
var _cap_05_done: bool = false


func start() -> void:
	if _running:
		return
	_running = true
	if _has_cmdline_flag("--prologue-auto-play") or bool(GameState.get("is_prologue_auto")):
		_run_prologue_auto_play.call_deferred()
	elif _has_cmdline_flag("--verify-3d-scenes") or bool(GameState.get("is_verify_3d_scenes")):
		_run_verify_3d_scenes.call_deferred()
	elif _has_cmdline_flag("--capture-r9-lookdev") or bool(GameState.get("is_capture_r9_lookdev")):
		_run_capture_r9_lookdev.call_deferred()
	elif _has_cmdline_flag("--capture-r6"):
		_run_capture_r6.call_deferred()
	elif _has_cmdline_flag("--capture-after"):
		_run_capture_after.call_deferred()
	elif GameState.is_benchmark:
		_run_benchmark.call_deferred()
	elif GameState.is_auto_demo:
		_run_auto_demo.call_deferred()
	elif GameState.is_verify_edge:
		_run_verify_edge.call_deferred()
	elif not GameState.preview_path.is_empty():
		_run_preview.call_deferred()


func _run_prologue_auto_play() -> void:
	var runner := PrologueE2ERunnerScript.new()
	runner.name = "PrologueE2ERunner"
	add_child(runner)
	runner.run_e2e()


func _run_verify_3d_scenes() -> void:
	var verifier := R9SceneVerifierScript.new()
	verifier.name = "R9SceneVerifier"
	add_child(verifier)
	verifier.run_verify_3d_scenes()


func _run_capture_r9_lookdev() -> void:
	var verifier := R9SceneVerifierScript.new()
	verifier.name = "R9SceneVerifier"
	add_child(verifier)
	verifier.run_capture_lookdev()


static func _has_cmdline_flag(flag: String) -> bool:
	var all_args := PackedStringArray()
	all_args.append_array(OS.get_cmdline_args())
	all_args.append_array(OS.get_cmdline_user_args())
	return flag in all_args


func _run_capture_after() -> void:
	print("[CAPTURE-AFTER] Loading locked camera configs from ", LOCKED_CAMS_PATH)
	var out_dir := ProjectSettings.globalize_path(ROUND2_FINAL_DIR)
	if not GameState.capture_dir.is_empty():
		out_dir = GameState.capture_dir
	DirAccess.make_dir_recursive_absolute(out_dir)

	var cfg_abs := ProjectSettings.globalize_path(LOCKED_CAMS_PATH)
	var raw_json := FileAccess.get_file_as_string(cfg_abs)
	var parsed = JSON.parse_string(raw_json)
	var cams: Dictionary = parsed.get("cameras", {}) if parsed is Dictionary else {}

	var town := await _wait_for_scene_class("TownController") as TownController
	await get_tree().create_timer(0.65).timeout

	town.demo_camera_override = true
	town.player.input_locked = true
	var cam: Camera3D = town.follow_cam

	# 1. after_01_town_overview.png
	var c1: Dictionary = cams.get("01_town_overview", {})
	var c1_pos: Array = c1.get("pos", [0.0, 26.0, 40.0])
	var c1_look: Array = c1.get("look_at", [0.0, 1.0, -4.0])
	cam.fov = float(c1.get("fov", 50.0))
	cam.global_position = Vector3(float(c1_pos[0]), float(c1_pos[1]), float(c1_pos[2]))
	cam.look_at(Vector3(float(c1_look[0]), float(c1_look[1]), float(c1_look[2])), Vector3.UP)
	await _snap_abs(out_dir.path_join("after_01_town_overview.png"))

	# 2. after_02_grass_closeup.png (player standing on grass at (-7.5, y, 17.5) crushing grass underneath)
	var c2: Dictionary = cams.get("02_grass_closeup", {})
	var c2_p: Array = c2.get("player_pos", [-7.5, 0.0, 17.5])
	var c2_off: Array = c2.get("cam_offset", [0.0, 2.2, 4.2])
	var c2_look: Array = c2.get("look_offset", [0.0, 0.55, 0.0])
	var p2_x := float(c2_p[0])
	var p2_z := float(c2_p[2])
	var p2_y: float = float(town.call("get_terrain_height", p2_x, p2_z)) if town.has_method("get_terrain_height") else 0.0
	var grass_pos := Vector3(p2_x, p2_y, p2_z)
	town.player.global_position = grass_pos
	town.player.set_facing_yaw(deg_to_rad(float(c2.get("player_yaw_deg", 150.0))))
	cam.fov = float(c2.get("fov", 38.0))
	cam.global_position = grass_pos + Vector3(float(c2_off[0]), float(c2_off[1]), float(c2_off[2]))
	cam.look_at(grass_pos + Vector3(float(c2_look[0]), float(c2_look[1]), float(c2_look[2])), Vector3.UP)
	for _f in range(10):
		await get_tree().process_frame
	await _snap_abs(out_dir.path_join("after_02_grass_closeup.png"))

	# 3. after_03_char_closeup.png
	var c3: Dictionary = cams.get("03_char_closeup", {})
	var c3_p: Array = c3.get("player_pos", [0.0, 0.0, 11.5])
	var c3_off: Array = c3.get("cam_offset", [0.0, 3.3, 6.2])
	var c3_look: Array = c3.get("look_offset", [0.0, 0.9, 0.0])
	var p3_x := float(c3_p[0])
	var p3_z := float(c3_p[2])
	var p3_y: float = float(town.call("get_terrain_height", p3_x, p3_z)) if town.has_method("get_terrain_height") else 0.0
	var char_pos := Vector3(p3_x, p3_y, p3_z)
	town.player.global_position = char_pos
	town.player.set_facing_yaw(deg_to_rad(float(c3.get("player_yaw_deg", 180.0))))
	cam.fov = float(c3.get("fov", 40.0))
	cam.global_position = char_pos + Vector3(float(c3_off[0]), float(c3_off[1]), float(c3_off[2]))
	cam.look_at(char_pos + Vector3(float(c3_look[0]), float(c3_look[1]), float(c3_look[2])), Vector3.UP)
	for _f in range(8):
		await get_tree().process_frame
	await _snap_abs(out_dir.path_join("after_03_char_closeup.png"))

	# 4. after_04_battle.png (independent grassland battle arena)
	GameState.transition_to_scene(GameState.BATTLE_SCENE_PATH, 0.08)
	var battle := await _wait_for_scene_class("BattleController") as BattleController
	await get_tree().create_timer(0.65).timeout
	var c4: Dictionary = cams.get("04_battle", {})
	var c4_pos: Array = c4.get("pos", [0.0, 2.95, 9.6])
	var c4_look: Array = c4.get("look_at", [0.0, 0.85, 0.0])
	if battle != null and battle.battle_cam != null:
		battle.battle_cam.fov = float(c4.get("fov", 42.0))
		battle.battle_cam.global_position = Vector3(float(c4_pos[0]), float(c4_pos[1]), float(c4_pos[2]))
		battle.battle_cam.look_at(Vector3(float(c4_look[0]), float(c4_look[1]), float(c4_look[2])), Vector3.UP)
	for _f in range(10):
		await get_tree().process_frame
	await _snap_abs(out_dir.path_join("after_04_battle.png"))

	print("[CAPTURE-AFTER] All 4 Round 2 after screenshots saved cleanly!")
	get_tree().quit(0)


func _snap_abs(abs_path: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var err := img.save_png(abs_path)
		print("[CAPTURE-AFTER] Saved %s (%dx%d) err=%d" % [abs_path, img.get_width(), img.get_height(), err])


func _run_verify_edge() -> void:
	print("[VERIFY-EDGE] Testing Battle Defend, Ether MP restore, Defeat settlement, Retry & Return...")
	GameState.transition_to_scene(GameState.BATTLE_SCENE_PATH, 0.05)
	var battle := await _wait_for_scene_class("BattleController") as BattleController
	await get_tree().create_timer(0.25).timeout

	battle.active_unit = battle.allies[1]
	battle.active_unit["mp"] = 10
	battle.execute_ally_item("ether")
	await get_tree().create_timer(1.0).timeout
	print("[VERIFY-EDGE] Ether MP restored -> ", battle.allies[1]["mp"], "/45")

	while battle.action_busy or not battle.awaiting_player_input:
		await get_tree().process_frame
	var def_unit: Dictionary = battle.active_unit
	var mp_before: int = int(def_unit["mp"])
	battle.execute_ally_defend()
	await get_tree().create_timer(0.25).timeout
	print("[VERIFY-EDGE] Defend executed on ", def_unit["name"], " -> defending=", def_unit["defending"], " mp_delta=", int(def_unit["mp"]) - mp_before)

	while battle.action_busy:
		await get_tree().process_frame
	battle.trigger_defeat_for_test()
	print("[VERIFY-EDGE] Defeat modal active -> battle_over=", battle.battle_over)
	await get_tree().create_timer(0.2).timeout
	battle.confirm_return_to_town()
	var town := await _wait_for_scene_class("TownController")
	var town_player: TownPlayer = town.get("player") as TownPlayer if town != null else null
	print("[VERIFY-EDGE] Returned to town pos=", town_player.global_position if town_player != null else Vector3.ZERO, " yaw=", town_player._visual_root.rotation.y if (town_player != null and town_player._visual_root != null) else 0.0)
	get_tree().quit(0)


func _run_preview() -> void:
	var town := await _wait_for_scene_class("TownController") as TownController
	if town != null and town.player != null:
		var py: float = float(town.call("get_terrain_height", 0.0, 18.0)) if town.has_method("get_terrain_height") else 0.0
		town.player.global_position = Vector3(0.0, py, 18.0)
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(GameState.preview_path)
		print("[PREVIEW] Saved ", GameState.preview_path)
	get_tree().quit(0)


func _run_benchmark() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	print("[BENCHMARK] Starting Round 6 real-time benchmark (Town 5s + Battle 5s + Battle VFX All-On Stress 5s @ 1080p + 2560x1440 SubViewport)...")

	var town_stats := await _sample_scene_perf("town", 5.0)
	print("[BENCHMARK] Town: min=%.1f avg=%.1f max=%.1f FPS | draw_calls=%d | tris=%d" % [
		town_stats["min_fps"], town_stats["avg_fps"], town_stats["max_fps"],
		town_stats["draw_calls"], town_stats["primitives"]
	])

	GameState.transition_to_scene(GameState.BATTLE_SCENE_PATH, 0.15)
	var battle := await _wait_for_scene_class("BattleController") as BattleController
	var battle_stats := await _sample_scene_perf("battle", 5.0)
	print("[BENCHMARK] Battle: min=%.1f avg=%.1f max=%.1f FPS | draw_calls=%d | tris=%d" % [
		battle_stats["min_fps"], battle_stats["avg_fps"], battle_stats["max_fps"],
		battle_stats["draw_calls"], battle_stats["primitives"]
	])

	var stress_stats := await _sample_scene_perf("battle_vfx_stress", 5.0, battle)
	print("[BENCHMARK] Battle VFX Stress: min=%.1f avg=%.1f max=%.1f FPS | draw_calls=%d | tris=%d" % [
		stress_stats["min_fps"], stress_stats["avg_fps"], stress_stats["max_fps"],
		stress_stats["draw_calls"], stress_stats["primitives"]
	])

	var vp1440_stats := await _benchmark_1440p_subviewport(battle)
	print("[BENCHMARK] Battle 2560x1440 SubViewport: min=%.1f avg=%.1f max=%.1f FPS | draw_calls=%d | tris=%d" % [
		vp1440_stats["min_fps"], vp1440_stats["avg_fps"], vp1440_stats["max_fps"],
		vp1440_stats["draw_calls"], vp1440_stats["primitives"]
	])

	var min_1080p := minf(float(town_stats["min_fps"]), minf(float(battle_stats["min_fps"]), float(stress_stats["min_fps"])))
	var summary := {
		"resolution": "%dx%d" % [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y],
		"town": town_stats,
		"battle": battle_stats,
		"battle_vfx_stress": stress_stats,
		"battle_1440p_subviewport": vp1440_stats,
		"min_1080p_fps": snapped(min_1080p, 0.1),
		"target_1080p_min_60fps_pass": min_1080p >= 60.0,
	}
	print("[BENCHMARK_JSON] ", JSON.stringify(summary))
	get_tree().quit(0)


func _sample_scene_perf(label: String, duration_sec: float, stress_battle: BattleController = null) -> Dictionary:
	# Warmup 0.95s so Terrain3D, SSAO, Glow, ACES, MultiMesh grass & VFX shaders settle cleanly
	if label == "battle_vfx_stress" and stress_battle != null:
		stress_battle.trigger_all_vfx_stress_burst()
	await get_tree().create_timer(0.95).timeout

	var town := get_tree().current_scene
	var town_player: TownPlayer = town.get("player") as TownPlayer if (label == "town" and town != null) else null
	if town_player != null:
		town_player.demo_move_dir = Vector2(-0.85, -0.45).normalized()
		town_player.demo_sprint = true

	var elapsed := 0.0
	var next_stress_t := 0.0
	var min_fps := 99999.0
	var max_fps := 0.0
	var frame_count := 0
	var sum_draw_calls := 0.0
	var sum_primitives := 0.0

	var start_us := Time.get_ticks_usec()
	var prev_us := start_us

	while elapsed < duration_sec:
		await get_tree().process_frame
		var now_us := Time.get_ticks_usec()
		var dt := float(now_us - prev_us) / 1000000.0
		prev_us = now_us
		elapsed = float(now_us - start_us) / 1000000.0

		if label == "battle_vfx_stress" and stress_battle != null and elapsed >= next_stress_t:
			stress_battle.trigger_all_vfx_stress_burst()
			next_stress_t = elapsed + 0.48

		if dt > 0.0001 and frame_count > 2:
			var inst_fps := 1.0 / dt
			min_fps = min(min_fps, inst_fps)
			max_fps = max(max_fps, inst_fps)
		frame_count += 1
		sum_draw_calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		sum_primitives += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)

		if town_player != null:
			if elapsed > 3.6:
				town_player.demo_move_dir = Vector2(-0.2, -0.95).normalized()
			elif elapsed > 1.8:
				town_player.demo_move_dir = Vector2(0.95, -0.25).normalized()

	if town_player != null:
		town_player.demo_move_dir = Vector2.ZERO
		town_player.demo_sprint = false

	var avg_fps: float = float(frame_count) / maxf(elapsed, 0.01)
	if min_fps > 90000.0:
		min_fps = avg_fps

	return {
		"duration_s": snapped(elapsed, 0.01),
		"frames": frame_count,
		"min_fps": snapped(min_fps, 0.1),
		"avg_fps": snapped(avg_fps, 0.1),
		"max_fps": snapped(max_fps, 0.1),
		"draw_calls": int(round(sum_draw_calls / max(1, frame_count))),
		"primitives": int(round(sum_primitives / max(1, frame_count)))
	}


func _benchmark_1440p_subviewport(main_battle: BattleController) -> Dictionary:
	# Disable main 1080p root 3D rendering during 1440p SubViewport test so only 2560x1440 is measured
	var root_vp := get_tree().root
	var prev_disable_3d: bool = root_vp.disable_3d
	root_vp.disable_3d = true
	if main_battle != null and is_instance_valid(main_battle):
		main_battle.visible = false
	var sv := SubViewport.new()
	sv.name = "Benchmark1440pViewport"
	sv.size = Vector2i(2560, 1440)
	sv.size_2d_override = Vector2i(1920, 1080)
	sv.size_2d_override_stretch = true
	sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_4X
	sv.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)

	var packed := ResourceLoader.load(GameState.BATTLE_SCENE_PATH) as PackedScene
	var b1440: BattleController = packed.instantiate() as BattleController if packed != null else null
	if b1440 != null:
		sv.add_child(b1440)
	await get_tree().create_timer(1.0).timeout
	if b1440 != null:
		b1440.trigger_all_vfx_stress_burst()
	await get_tree().create_timer(0.25).timeout

	var elapsed := 0.0
	var next_burst := 0.5
	var min_fps := 99999.0
	var max_fps := 0.0
	var frame_count := 0
	var sum_dc := 0.0
	var sum_pr := 0.0
	var start_us := Time.get_ticks_usec()
	var prev_us := start_us

	while elapsed < 3.5:
		await get_tree().process_frame
		var now_us := Time.get_ticks_usec()
		var dt := float(now_us - prev_us) / 1000000.0
		prev_us = now_us
		elapsed = float(now_us - start_us) / 1000000.0
		if b1440 != null and elapsed >= next_burst:
			b1440.trigger_all_vfx_stress_burst()
			next_burst = elapsed + 0.55
		if dt > 0.0001 and frame_count > 2:
			var inst := 1.0 / dt
			min_fps = minf(min_fps, inst)
			max_fps = maxf(max_fps, inst)
		frame_count += 1
		sum_dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		sum_pr += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)

	sv.queue_free()
	root_vp.disable_3d = prev_disable_3d
	if main_battle != null and is_instance_valid(main_battle):
		main_battle.visible = true

	var avg_fps: float = float(frame_count) / maxf(elapsed, 0.01)
	if min_fps > 90000.0:
		min_fps = avg_fps
	return {
		"resolution": "2560x1440",
		"duration_s": snapped(elapsed, 0.01),
		"frames": frame_count,
		"min_fps": snapped(min_fps, 0.1),
		"avg_fps": snapped(avg_fps, 0.1),
		"max_fps": snapped(max_fps, 0.1),
		"draw_calls": int(round(sum_dc / max(1, frame_count))),
		"primitives": int(round(sum_pr / max(1, frame_count))),
	}


func _run_auto_demo() -> void:
	var t0 := Time.get_ticks_msec()
	print("[AUTO-DEMO] Starting end-to-end 3D JRPG slice demonstration...")

	var town_scene := await _wait_for_scene_class("TownController")
	if town_scene is FF9PlazaController:
		if _has_cmdline_flag("--r4-full-tour"):
			await _run_r4_full_video_demo(town_scene as FF9PlazaController, t0)
		else:
			await _run_ff9_plaza_auto_demo(town_scene as FF9PlazaController, t0)
		return

	var town := town_scene as TownController
	town.demo_camera_override = true
	town.follow_cam.global_position = Vector3(0.0, 26.0, 40.0)
	town.follow_cam.look_at(Vector3(0.0, 1.0, -4.0), Vector3.UP)
	town.follow_cam.fov = 50.0
	await get_tree().create_timer(0.35).timeout

	# 1. Sprint from South Avenue onto grassy lawn to showcase real-time grass trampling, then to plaza
	print("[AUTO-DEMO] Step 1: Running north and stepping onto grass meadow to showcase grass flattening")
	await _move_player_to(town, Vector3(-6.2, 0.0, 18.0), true, 2.4)
	await GameState.capture_screenshot("01_town_overview.png")

	# Smoothly transition to Round 2 zoomed-in follow camera (6.2m, -28 deg, FOV 40)
	var pitch_rad := deg_to_rad(-TownController.CAM_PITCH_DEG)
	var target_cam_pos := Vector3(0.0, 1.15, 11.2) + Vector3(0.0, sin(pitch_rad) * TownController.CAM_DISTANCE, cos(pitch_rad) * TownController.CAM_DISTANCE)
	var cam_tw := town.create_tween()
	cam_tw.tween_property(town.follow_cam, "global_position", target_cam_pos, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	cam_tw.parallel().tween_property(town.follow_cam, "rotation_degrees", Vector3(TownController.CAM_PITCH_DEG, 0.0, 0.0), 0.85)
	cam_tw.parallel().tween_property(town.follow_cam, "fov", TownController.CAM_FOV, 0.85)
	await _move_player_to(town, Vector3(-7.0, 0.0, 16.0), false, 1.4)
	await _move_player_to(town, Vector3(0.0, 0.0, 11.2), true, 2.2)
	town.demo_camera_override = false

	# 2. Walk to Mayor Morris near SE edge of fountain
	print("[AUTO-DEMO] Step 2: Walking to Mayor Morris for Chinese dialogue")
	await _move_player_to(town, Vector3(1.6, 0.0, 7.6), false, 4.0)
	town.player.face_toward_point(Vector3(2.8, 0.0, 6.6))
	await get_tree().create_timer(0.25).timeout
	town.trigger_interact()
	await get_tree().create_timer(1.0).timeout
	await GameState.capture_screenshot("02_npc_dialogue_cn.png")

	for _line in range(3):
		await get_tree().create_timer(1.05).timeout
		town.trigger_interact()
	await get_tree().create_timer(0.8).timeout
	town.trigger_interact()

	# 3. Sprint Southeast to Bakery Girl Mia
	print("[AUTO-DEMO] Step 3: Running to Bakery Girl Mia for supplies dialogue")
	await _move_player_to(town, Vector3(10.0, 0.0, 12.6), true, 4.0)
	town.player.face_toward_point(Vector3(12.0, 0.0, 12.8))
	await get_tree().create_timer(0.2).timeout
	town.trigger_interact()
	for _line in range(4):
		await get_tree().create_timer(0.88).timeout
		town.trigger_interact()

	# 4. Run around east side of plaza ring (clear of lamps/benches/hedges) toward North Avenue & Stone Archway
	print("[AUTO-DEMO] Step 4: Heading north toward Stone Gate Exit")
	await _move_player_to(town, Vector3(6.4, 0.0, 8.5), true, 2.5)
	await _move_player_to(town, Vector3(6.4, 0.0, -4.5), true, 3.2)
	await _move_player_to(town, Vector3(0.4, 0.0, -21.0), true, 4.0)
	await _move_player_to(town, Vector3(0.0, 0.0, -27.5), false, 2.8)
	town.player.face_toward_point(Vector3(0.0, 0.0, -34.0))
	await GameState.capture_screenshot("03_town_north_exit.png")
	await _move_player_to(town, Vector3(0.0, 0.0, -34.2), true, 4.0)

	await _run_battle_and_return(t0)


func _run_ff9_plaza_auto_demo(town: FF9PlazaController, t0: int) -> void:
	print("[AUTO-DEMO] Running Round 6 FF9 Morningwind Plaza + Audio + Battle Showcase...")
	await get_tree().create_timer(0.90).timeout

	# 1. Stroll across Cam 01 sunlit plaza showcasing fountain & windmill ambience
	await _move_player_to(town, Vector3(0.0, 0.0, 6.2), false, 1.8)
	await _move_player_to(town, Vector3(0.8, 0.0, 4.6), false, 1.8)
	await GameState.capture_screenshot("01_town_overview.png")

	# 2. Walk CLOSE (<0.9m) to Mayor Morris (2.4, 0, 1.4) -> trigger auto step-back (>=1.22m) + 1.25x bubble
	print("[AUTO-DEMO] Step 2: Walking <0.9m to Mayor Morris -> auto step-back & dialogue")
	await _move_player_to(town, Vector3(1.98, 0.0, 2.02), false, 3.0)
	town.player.face_toward_point(Vector3(2.4, 0.0, 1.4))
	await get_tree().create_timer(0.40).timeout
	town.trigger_interact()
	await get_tree().create_timer(1.45).timeout
	await GameState.capture_screenshot("02_npc_dialogue_cn.png")
	for _line in range(4):
		await get_tree().create_timer(1.25).timeout
		town.trigger_interact()

	# 3. Sprint East across x > 5.4 (Cam 02) to Bakery Girl Mia (7.8, 0, 5.6)
	print("[AUTO-DEMO] Step 3: Sprinting East to Cam 02 Bakery Girl Mia (7.8, 0, 5.6)")
	await _move_player_to(town, Vector3(4.3, 0.0, 4.2), true, 2.0)
	await _move_player_to(town, Vector3(6.65, 0.0, 4.75), true, 2.0)
	town.player.face_toward_point(Vector3(7.8, 0.0, 5.6))
	await get_tree().create_timer(0.35).timeout
	town.trigger_interact()
	await get_tree().create_timer(0.55).timeout
	for _line in range(4):
		await get_tree().create_timer(0.85).timeout
		town.trigger_interact()

	# 4. Head north past East shade tree across z < -4.8 (Cam 03), climb 4 stone steps & exit North Gate
	print("[AUTO-DEMO] Step 4: Climbing central 4 steps into Cam 03 North Stone Gate")
	await _move_player_to(town, Vector3(4.6, 0.0, 4.8), true, 2.0)
	await _move_player_to(town, Vector3(3.2, 0.0, 0.2), true, 2.0)
	await _move_player_to(town, Vector3(0.0, 0.0, -5.6), true, 2.0)
	await _move_player_to(town, Vector3(0.0, 0.60, -9.2), false, 2.0)
	await _move_player_to(town, Vector3(0.0, 0.60, -12.6), false, 1.8)
	town.player.face_toward_point(Vector3(0.0, 0.60, -15.0))
	await get_tree().create_timer(0.55).timeout
	await GameState.capture_screenshot("03_town_north_exit.png")
	await _move_player_to(town, Vector3(0.0, 0.60, -15.2), true, 2.5)

	await _run_battle_and_return(t0)


func _run_r4_full_video_demo(town: FF9PlazaController, t0: int) -> void:
	print("[R4-FULL-TOUR] Starting 45-55s multi-camera Morningwind Town + Grassland Battle tour...")
	await get_tree().create_timer(0.8).timeout

	# 1. Cam 01 Plaza (fountain water & windmill) -> Cam 04 South Avenue (boardwalk & clotheslines) -> back to Morris
	await _move_player_to(town, Vector3(0.0, 0.16, 12.8), true, 2.5)
	await get_tree().create_timer(0.9).timeout
	await _move_player_to(town, Vector3(0.8, 0.0, 5.0), true, 2.4)
	await _move_player_to(town, Vector3(1.5, 0.0, 2.4), false, 1.8)
	town.player.face_toward_point(Vector3(2.4, 0.0, 1.4))
	await get_tree().create_timer(0.25).timeout
	town.trigger_interact()
	await get_tree().create_timer(1.1).timeout
	for _line in range(4):
		await get_tree().create_timer(0.60).timeout
		town.trigger_interact()

	# 2. Walk to Cam 06 Blacksmith (trough water, hearth glow & chimney smoke) -> Cam 07 Windmill Terrace -> Cam 02 Mia
	await _move_player_to(town, Vector3(-4.2, 0.0, 2.6), true, 2.4)
	await _move_player_to(town, Vector3(-6.2, 0.0, -2.2), true, 2.2)
	await _move_player_to(town, Vector3(-9.5, 0.0, -4.8), false, 1.8)
	await get_tree().create_timer(0.9).timeout
	await _move_player_to(town, Vector3(-9.7, 0.60, -9.8), true, 2.4)
	await _move_player_to(town, Vector3(0.0, 0.60, -10.2), true, 2.6)
	await _move_player_to(town, Vector3(9.6, 0.60, -10.2), true, 2.6)
	await get_tree().create_timer(0.9).timeout
	await _move_player_to(town, Vector3(16.1, 0.60, -10.0), true, 2.0)
	await _move_player_to(town, Vector3(16.1, 0.0, -5.2), true, 2.4)
	await _move_player_to(town, Vector3(9.6, 0.0, -1.5), true, 2.2)
	await _move_player_to(town, Vector3(6.7, 0.0, 5.2), true, 2.4)
	town.player.face_toward_point(Vector3(7.8, 0.0, 5.6))
	await get_tree().create_timer(0.25).timeout
	town.trigger_interact()
	await get_tree().create_timer(1.0).timeout
	for _line in range(4):
		await get_tree().create_timer(0.55).timeout
		town.trigger_interact()

	# 3. Head up central steps through Cam 03 North Gate into 3D Grassland Battle
	await _move_player_to(town, Vector3(4.6, 0.0, 4.8), true, 1.8)
	await _move_player_to(town, Vector3(3.6, 0.0, 0.2), true, 2.0)
	await _move_player_to(town, Vector3(0.0, 0.0, -5.6), true, 2.2)
	await _move_player_to(town, Vector3(0.0, 0.60, -9.2), false, 2.0)
	await _move_player_to(town, Vector3(0.0, 0.60, -15.2), true, 2.5)

	await _run_battle_and_return(t0)


func _pick_living_enemy_idx(battle: BattleController, preferred_uid: String = "") -> int:
	if not preferred_uid.is_empty():
		for i in range(battle.enemies.size()):
			var en := battle.enemies[i]
			if str(en.get("uid", "")) == preferred_uid and int(en.get("hp", 0)) > 0:
				return i
	var best_idx := -1
	var best_hp := -1
	for i in range(battle.enemies.size()):
		var hp := int(battle.enemies[i].get("hp", 0))
		if hp > best_hp:
			best_hp = hp
			best_idx = i
	return maxi(0, best_idx)


func _run_battle_and_return(t0: int) -> void:
	# 5. Independent Grassland Battle Scene (Morningwind Vortex -> 2.4s Opening Sweep -> Full Combat)
	var battle := await _wait_for_scene_class("BattleController") as BattleController
	print("[AUTO-DEMO] Step 5: Entered Grassland 3v3 Turn-Based Battle")
	while battle.is_opening_playing() and is_inside_tree():
		await get_tree().process_frame
	await get_tree().create_timer(0.55).timeout
	await GameState.capture_screenshot("04_battle_right_party_hud.png")

	var step_idx := 0
	var used_baron_skill := false
	var used_aren_skill := false
	var used_lina_skill := false
	while not battle.battle_over:
		if battle.awaiting_player_input and not battle.action_busy:
			await get_tree().create_timer(0.62).timeout
			if not battle.awaiting_player_input or battle.action_busy or battle.battle_over:
				continue
			step_idx += 1
			var uid := str(battle.active_unit.get("uid", ""))
			if step_idx == 1:
				print("[AUTO-DEMO] Turn 1: Aren Normal Attack (dual slash)")
				battle.execute_ally_attack(_pick_living_enemy_idx(battle, "skeleton_warrior"))
			elif step_idx >= 5 and GameState.limit_gauge >= 100.0 and used_baron_skill and used_aren_skill and used_lina_skill:
				print("[AUTO-DEMO] Triggering Limit Break: 晨风合击")
				_schedule_capture(1.20, "05_limit_break_victory.png", 1)
				battle.execute_limit_break()
			elif uid == "baron" and not used_baron_skill:
				used_baron_skill = true
				print("[AUTO-DEMO] Baron Skill: 铁卫震击 (Fire + Guard)")
				battle.execute_ally_skill(_pick_living_enemy_idx(battle, "skeleton_warrior"))
			elif uid == "aren" and not used_aren_skill:
				used_aren_skill = true
				print("[AUTO-DEMO] Aren Skill: 烈风斩 (Wind)")
				battle.execute_ally_skill(_pick_living_enemy_idx(battle, "skeleton_mage"))
			elif uid == "lina" and not used_lina_skill and step_idx >= 3:
				used_lina_skill = true
				print("[AUTO-DEMO] Lina Skill: 星辉愈疗 (Light + Heal Motes)")
				battle.execute_ally_skill()
			elif uid == "lina":
				print("[AUTO-DEMO] Lina Stationary Ranged Attack (Arcane Orb)")
				battle.execute_ally_attack(_pick_living_enemy_idx(battle, "ai_slime"))
			elif GameState.limit_gauge >= 100.0:
				print("[AUTO-DEMO] Triggering Limit Break: 晨风合击")
				_schedule_capture(1.20, "05_limit_break_victory.png", 1)
				battle.execute_limit_break()
			else:
				battle.execute_ally_attack(_pick_living_enemy_idx(battle))
		await get_tree().create_timer(0.15).timeout

	# 6. Victory confirmed -> Show Victory Settlement -> Return to Morningwind Hamlet North Gate
	print("[AUTO-DEMO] Step 6: Victory Settlement -> Returning to Town North Gate (BGM resume)")
	await get_tree().create_timer(3.2).timeout
	battle.confirm_return_to_town()

	var town_back := await _wait_for_scene_class("TownController")
	await get_tree().create_timer(0.65).timeout
	if town_back is FF9PlazaController:
		await _move_player_to(town_back, Vector3(0.0, 0.60, -9.2), false, 2.0)
		await _move_player_to(town_back, Vector3(0.0, 0.0, -5.8), false, 2.0)
		await _move_player_to(town_back, Vector3(0.0, 0.0, -2.6), false, 2.2)
	else:
		await _move_player_to(town_back, Vector3(0.0, 0.0, -23.5), false, 2.2)
	await get_tree().create_timer(2.0).timeout

	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("save_master_recording"):
		am.call("save_master_recording")
	var total_s := float(Time.get_ticks_msec() - t0) / 1000.0
	print("[AUTO-DEMO] COMPLETE in %.2fs" % total_s)
	get_tree().quit(0)


func _schedule_capture(delay_s: float, filename: String, slot: int) -> void:
	if slot == 0 and _cap_04_done:
		return
	if slot == 1 and _cap_05_done:
		return
	if slot == 0:
		_cap_04_done = true
	else:
		_cap_05_done = true
	await get_tree().create_timer(delay_s).timeout
	await GameState.capture_screenshot(filename)


func _move_player_to(town: Node, target: Vector3, sprint: bool, max_time: float) -> void:
	if town == null:
		return
	var p_node := town.get("player") as TownPlayer
	if p_node == null:
		return
	var elapsed := 0.0
	while elapsed < max_time and is_instance_valid(town) and is_instance_valid(p_node) and not p_node.input_locked:
		var delta := get_process_delta_time()
		var pos := p_node.global_position
		var diff := Vector2(target.x - pos.x, target.z - pos.z)
		if diff.length() < 0.60:
			break
		p_node.demo_move_dir = diff.normalized()
		p_node.demo_sprint = sprint
		await get_tree().process_frame
		elapsed += delta
	if is_instance_valid(town) and is_instance_valid(p_node):
		p_node.demo_move_dir = Vector2.ZERO
		p_node.demo_sprint = false


func _wait_for_scene_class(expected_name: String) -> Node:
	for _i in range(600):
		var cur := get_tree().current_scene
		if cur != null:
			if expected_name == "TownController" and (cur is TownController or cur is FF9PlazaController):
				return cur
			if expected_name == "BattleController" and cur is BattleController:
				return cur
		await get_tree().process_frame
	push_error("[AutoDemoRunner] Timed out waiting for scene: " + expected_name)
	return get_tree().current_scene


func _wait_frames_r6(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run_capture_r6() -> void:
	var raw_dir := ProjectSettings.globalize_path("res://../scratch/r6_captures")
	var deliv_dir := ProjectSettings.globalize_path("res://../deliverables/round6")
	DirAccess.make_dir_recursive_absolute(raw_dir)
	DirAccess.make_dir_recursive_absolute(deliv_dir)

	var report := {}
	print("[CAPTURE-R6] Starting Round 6 deterministic capture suite -> ", raw_dir)

	# 1. Town captures (Dialogue Spacing <0.7m before vs >=1.2m after + 1.25x bubble, Audio Mixer, Vortex)
	var town := await _wait_for_scene_class("TownController") as FF9PlazaController
	if town == null:
		push_error("[CAPTURE-R6] Expected FF9PlazaController at startup.")
		get_tree().quit(1)
		return

	GameState.set_ui_scale(1.25)
	town.demo_camera_override = true
	await _wait_frames_r6(12)

	# Locate Mayor Morris at (2.4, 0.0, 1.4) in Cam 01
	var morris_pos := Vector3(2.4, 0.0, 1.4)
	for nd in FF9PlazaController.NPC_DEFS:
		if str(nd.get("id", "")) == "morris":
			morris_pos = nd.get("pos", morris_pos)
			break

	town.switch_camera("cam_01_plaza_main", false)
	var close_dir := Vector3(-0.72, 0.0, 0.69).normalized()
	town.player.input_locked = true
	town.player.velocity = Vector3.ZERO
	town.player.set_physics_process(false)
	town.player.global_position = morris_pos + close_dir * 0.58
	town.player.face_toward_point(morris_pos)
	town.call("_update_contact_shadow_uniforms")
	await _wait_frames_r6(6)
	var before_dist := Vector2(town.player.global_position.x, town.player.global_position.z).distance_to(Vector2(morris_pos.x, morris_pos.z))
	await _snap_abs(raw_dir.path_join("dialogue_before.png"))
	town.player.set_physics_process(true)

	town.start_dialogue_by_id("morris")
	for _w in range(60):
		if town.is_dialogue_ready():
			break
		await get_tree().process_frame
	town.call("_update_contact_shadow_uniforms")
	await _wait_frames_r6(10)
	var after_dist := Vector2(town.player.global_position.x, town.player.global_position.z).distance_to(Vector2(morris_pos.x, morris_pos.z))
	await _snap_abs(raw_dir.path_join("dialogue_after.png"))
	town.close_dialogue()
	await _wait_frames_r6(4)
	report["dialogue_spacing"] = {
		"before_dist_m": snappedf(before_dist, 0.001),
		"after_dist_m": snappedf(after_dist, 0.001),
		"passed": (before_dist < 0.70 and after_dist >= 1.20),
	}
	print("[CAPTURE-R6] Dialogue spacing check: before=%.3fm after=%.3fm" % [before_dist, after_dist])

	# Audio Settings Overlay + CC-BY / CC0 Credits shot
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("_get_or_create_audio_overlay"):
		var ov: Variant = am.call("_get_or_create_audio_overlay")
		if ov != null and ov is Node and (ov as Node).has_method("open_panel"):
			(ov as Node).call("open_panel")
			await _wait_frames_r6(8)
			await _snap_abs(deliv_dir.path_join("r6_11_audio_mixer_and_credits.png"))
			(ov as Node).call("close_panel")
			await _wait_frames_r6(3)

	# Battle Transition Morningwind Vortex mid-swirl frame over North Gate Cam 03
	town.switch_camera("cam_03_north_gate", false)
	town.player.global_position = Vector3(0.0, 0.60, -10.8)
	town.player.set_facing_yaw(deg_to_rad(180.0))
	town.call("_update_contact_shadow_uniforms")
	await _wait_frames_r6(8)
	GameState.preview_battle_transition(0.42)
	await _wait_frames_r6(4)
	await _snap_abs(deliv_dir.path_join("r6_03_battle_transition_vortex.png"))
	GameState.preview_battle_transition(-1.0)
	await _wait_frames_r6(3)

	# 2. Battle Scene Captures
	GameState.transition_to_scene(GameState.BATTLE_SCENE_PATH, 0.06)
	var battle := await _wait_for_scene_class("BattleController") as BattleController
	for _t in range(180):
		if battle.awaiting_player_input and not battle.action_busy:
			break
		await get_tree().process_frame
	await _wait_frames_r6(8)

	# r6_01: 1.0x vs 1.25x battle UI + overlap audits (also check with submenu open!)
	GameState.set_ui_scale(1.0)
	await _wait_frames_r6(6)
	report["audit_1080p_100"] = battle.get_layout_overlap_audit()
	await _snap_abs(raw_dir.path_join("battle_scale_100.png"))

	GameState.set_ui_scale(1.25)
	await _wait_frames_r6(6)
	report["audit_1080p_125"] = battle.get_layout_overlap_audit()
	await _snap_abs(raw_dir.path_join("battle_scale_125.png"))

	battle.open_skill_submenu_for_test()
	await _wait_frames_r6(5)
	report["audit_1080p_125_submenu"] = battle.get_layout_overlap_audit()
	battle.clear_showcase_state()
	await _wait_frames_r6(4)

	# r6_01b: 2560x1440 SubViewport render + 1440p overlap audit
	var sv := SubViewport.new()
	sv.name = "Capture1440pViewport"
	sv.size = Vector2i(2560, 1440)
	sv.size_2d_override = Vector2i(1920, 1080)
	sv.size_2d_override_stretch = true
	sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_4X
	sv.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var bpacked := ResourceLoader.load(GameState.BATTLE_SCENE_PATH) as PackedScene
	var b1440: BattleController = bpacked.instantiate() as BattleController if bpacked != null else null
	if b1440 != null:
		sv.add_child(b1440)
		for _w1440 in range(120):
			if b1440.awaiting_player_input and not b1440.action_busy:
				break
			await get_tree().process_frame
		await _wait_frames_r6(10)
		b1440.call("_apply_hud_ui_scale")
		await _wait_frames_r6(4)
		report["audit_1440p_125"] = b1440.get_layout_overlap_audit()
		await RenderingServer.frame_post_draw
		var img1440 := sv.get_texture().get_image()
		if img1440 != null:
			var err1440 := img1440.save_png(raw_dir.path_join("battle_1440p_125.png"))
			print("[CAPTURE-R6] Saved 1440p SubViewport (%dx%d) err=%d" % [img1440.get_width(), img1440.get_height(), err1440])
	sv.queue_free()
	await _wait_frames_r6(4)

	# r6_04: Opening Camera Sweep mid-motion frame
	battle.clear_showcase_state()
	battle.call("_set_combat_hud_panels_visible", false)
	if battle.get("_cam_director") != null:
		battle.get("_cam_director").call("play_opening_sweep", 2.4)
	await get_tree().create_timer(2.02).timeout
	await _snap_abs(deliv_dir.path_join("r6_04_opening_camera_sweep.png"))
	battle.skip_opening_sweep()
	battle.clear_showcase_state()
	await _wait_frames_r6(4)

	# r6_05, r6_06, r6_07: Hero-exclusive normal attacks & skills
	for uid in ["aren", "baron", "lina"]:
		battle.showcase_hero_action_frame(uid, "attack")
		await get_tree().create_timer(0.26).timeout
		await _snap_abs(raw_dir.path_join("hero_%s_attack.png" % uid))

		battle.showcase_hero_action_frame(uid, "skill")
		await get_tree().create_timer(0.58 if uid == "lina" else 0.28).timeout
		await _snap_abs(raw_dir.path_join("hero_%s_skill.png" % uid))

	# r6_08a..e: All 5 Elements + Healing Motes
	var elem_files := [
		["wind", "r6_08a_wind.png", 0.24],
		["fire", "r6_08b_fire.png", 0.24],
		["ice", "r6_08c_ice.png", 0.24],
		["lightning", "r6_08d_lightning.png", 0.24],
		["light", "r6_08e_light.png", 0.58],
	]
	for pair in elem_files:
		battle.showcase_element_preview(pair[0])
		await get_tree().create_timer(float(pair[2])).timeout
		await _snap_abs(deliv_dir.path_join(pair[1]))

	# r6_09: Limit Break 4-stage sequence (cut-in, orbit, impact wide, golden dissolve)
	battle.showcase_limit_stage("cutin")
	await get_tree().create_timer(0.36).timeout
	await _snap_abs(raw_dir.path_join("limit_01_cutin.png"))

	battle.showcase_limit_stage("orbit")
	await get_tree().create_timer(0.14).timeout
	await _snap_abs(raw_dir.path_join("limit_02_orbit.png"))

	battle.showcase_limit_stage("impact")
	await get_tree().create_timer(0.22).timeout
	battle.showcase_limit_stage("impact_numbers")
	await get_tree().create_timer(0.14).timeout
	await _snap_abs(raw_dir.path_join("limit_03_impact.png"))

	battle.showcase_limit_stage("dissolve")
	await get_tree().create_timer(0.26).timeout
	await _snap_abs(raw_dir.path_join("limit_04_dissolve.png"))

	# r6_10: Victory poses & Settlement modal
	battle.showcase_victory_poses()
	await get_tree().create_timer(0.68).timeout
	await _snap_abs(raw_dir.path_join("victory_01_poses.png"))

	battle.showcase_victory_settlement()
	await get_tree().create_timer(0.28).timeout
	await _snap_abs(raw_dir.path_join("victory_02_settlement.png"))

	var rep_path := raw_dir.path_join("r6_capture_report.json")
	var fa := FileAccess.open(rep_path, FileAccess.WRITE)
	if fa != null:
		fa.store_string(JSON.stringify(report, "\t"))
		fa.close()
	print("[CAPTURE-R6] COMPLETE! Report written -> ", rep_path)
	get_tree().quit(0)
