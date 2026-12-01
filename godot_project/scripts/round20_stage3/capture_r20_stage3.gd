extends Node3D

## Round 20 Stage 3 Automated Capture & Performance Sampling Controller
## Example:
##   --scene res://scenes/round20_stage3/c3_windbell_town.tscn -- --r20-s3-mode=3a_plaza --r20-s3-round=1

const C3WindbellTownBuilderScript := preload("res://scripts/round20_stage3/c3_windbell_town_builder.gd")
const C3GoldenLightingRigScript := preload("res://scripts/round20_stage3/c3_golden_lighting_rig.gd")
const C3PlazaBuilderScript := preload("res://scripts/round20_stage3/c3_plaza_and_horizon_builder.gd")
const VoxelTownBuilderScript := preload("res://scripts/voxel_r11/voxel_town_builder.gd")
const C3QAVerifierScript := preload("res://scripts/round20_stage3/c3_qa_verifier.gd")

const TARGET_RES := Vector2i(1920, 1080)

var _mode: String = ""
var _round_num: int = 1
var _out_override: String = ""
var _root_dir: String = ""
var _errors: Array[String] = []
var _warnings: Array[String] = []

@onready var town_builder: C3WindbellTownBuilderScript = $C3WindbellTownBuilder
@onready var lighting_rig: C3GoldenLightingRigScript = $C3GoldenLightingRig
@onready var hero_cam: Camera3D = $HeroCamera


func _ready() -> void:
	_parse_args()
	_root_dir = ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	_hide_all_ui_layers()

	if town_builder == null:
		town_builder = C3WindbellTownBuilderScript.new()
		town_builder.name = "C3WindbellTownBuilder"
		add_child(town_builder)
	if lighting_rig == null:
		lighting_rig = C3GoldenLightingRigScript.new()
		lighting_rig.name = "C3GoldenLightingRig"
		add_child(lighting_rig)
	if hero_cam == null:
		hero_cam = Camera3D.new()
		hero_cam.name = "HeroCamera"
		add_child(hero_cam)

	var build_mode := _mode if not _mode.is_empty() else "play"
	if build_mode != "buildings_studio":
		town_builder.build_scene(build_mode)
	lighting_rig.setup_rig(hero_cam)
	if town_builder != null and town_builder.has_method("bind_interaction_runtime"):
		town_builder.bind_interaction_runtime(lighting_rig, hero_cam)

	if _mode.is_empty() or _mode == "play":
		_apply_play_world_setup(true)
		return

	call_deferred("_run_mode")


func _process(delta: float) -> void:
	if (_mode.is_empty() or _mode == "play" or _mode == "profile_smoothness_60s") and town_builder != null:
		town_builder.update_animations(delta)


func _physics_process(delta: float) -> void:
	if (_mode.is_empty() or _mode == "play" or _mode == "profile_smoothness_60s") and town_builder != null:
		town_builder.step_physics_animations(delta)


func _apply_play_world_setup(configure_window: bool) -> void:
	if configure_window and not _is_headless():
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
		DisplayServer.window_set_size(TARGET_RES)
		DisplayServer.window_set_title("晨风镇物语 · 阶段 3 新全城漫游")
	town_builder.set_world_visible(true)
	lighting_rig.apply_lighting_mode("s3_golden_hour_3c")
	town_builder.set_horizon_for_preset("3e_aerial")
	if town_builder.traversal_controller != null:
		town_builder.traversal_controller.enable_play_mode(hero_cam)
	if town_builder.interaction_manager != null:
		town_builder.interaction_manager.set_ui_visible(true)
	var am := get_node_or_null("/root/AudioManager")
	if am != null:
		if am.has_method("play_bgm"):
			am.call("play_bgm", "town")
		if am.has_method("set_ambient_mode"):
			am.call("set_ambient_mode", "town")


func _parse_args() -> void:
	var all_args: PackedStringArray = PackedStringArray()
	all_args.append_array(OS.get_cmdline_args())
	all_args.append_array(OS.get_cmdline_user_args())
	for a in all_args:
		if a.begins_with("--r20-s3-mode="):
			_mode = a.substr("--r20-s3-mode=".length()).strip_edges().to_lower()
		elif a.begins_with("--r20-s3-round="):
			_round_num = clampi(int(a.substr("--r20-s3-round=".length()).strip_edges()), 1, 9)
		elif a.begins_with("--r20-s3-out="):
			_out_override = a.substr("--r20-s3-out=".length()).strip_edges()


func _is_headless() -> bool:
	return DisplayServer.get_name().to_lower().contains("headless")


func _configure_capture_window() -> Dictionary:
	if not _is_headless():
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_position(Vector2i(0, 0))
		DisplayServer.window_set_size(TARGET_RES)
	await _wait_frames(4)
	_hide_all_ui_layers()
	var win_sz := DisplayServer.window_get_size()
	var vsync_mode := DisplayServer.window_get_vsync_mode()
	if not _is_headless():
		if win_sz != TARGET_RES:
			_errors.append("Window size mismatch: got %dx%d expected 1920x1080" % [win_sz.x, win_sz.y])
		if vsync_mode != DisplayServer.VSYNC_DISABLED:
			_errors.append("VSync not disabled (mode=%d)" % int(vsync_mode))
	return {
		"width": win_sz.x,
		"height": win_sz.y,
		"vsync_disabled": vsync_mode == DisplayServer.VSYNC_DISABLED,
		"headless": _is_headless(),
	}


func _hide_all_ui_layers() -> void:
	if town_builder != null and town_builder.interaction_manager != null:
		town_builder.interaction_manager.set_ui_visible(false)
	var stack: Array[Node] = [get_tree().root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		if cur is CanvasLayer:
			(cur as CanvasLayer).visible = false
		for ch in cur.get_children():
			stack.append(ch)


func _resolve_out_dir(default_rel: String) -> String:
	var out_dir := ""
	if _out_override.is_empty():
		out_dir = _root_dir.path_join(default_rel)
	elif _out_override.is_absolute_path():
		out_dir = _out_override
	else:
		out_dir = _root_dir.path_join(_out_override).simplify_path()
	DirAccess.make_dir_recursive_absolute(out_dir)
	return out_dir


func _run_mode() -> void:
	var win_info := await _configure_capture_window()
	print("[R20-S3] Starting mode='%s' round=%d window=%s" % [_mode, _round_num, str(win_info)])

	match _mode:
		"3a_plaza":
			await _run_3a_plaza(win_info)
		"3b_mid_cliff":
			await _run_3b_mid_cliff(win_info)
		"3c_harbor":
			await _run_3c_harbor(win_info)
		"3d_summit":
			await _run_3d_summit(win_info)
		"verify_traversal":
			await _run_verify_traversal(win_info)
		"3e_aerial":
			await _run_3e_aerial(win_info)
		"roam_video_30s":
			await _run_roam_video_30s(win_info)
		"benchmark_cfg4":
			await _run_benchmark_cfg4(win_info)
		"buildings_studio":
			await _run_buildings_studio(win_info)
		"play_smoke":
			await _run_play_smoke()
		"verify_random_walk", "verify_wall_ram", "capture_collision_wireframes", "profile_smoothness_60s", "record_smoothness_60s", "record_interaction_demo":
			var qa := C3QAVerifierScript.new()
			qa.name = "C3QAVerifier"
			add_child(qa)
			qa.setup(town_builder, lighting_rig, hero_cam, _root_dir)
			match _mode:
				"verify_random_walk":
					await qa.run_verify_random_walk(win_info)
				"verify_wall_ram":
					await qa.run_verify_wall_ram(win_info)
				"capture_collision_wireframes":
					await qa.run_capture_collision_wireframes(win_info)
				"profile_smoothness_60s":
					await qa.run_profile_smoothness_60s(win_info)
				"record_smoothness_60s":
					await qa.run_record_smoothness_60s(win_info)
				"record_interaction_demo":
					await qa.run_record_interaction_demo(win_info)
			_errors.append_array(qa.take_errors())
		_:
			_errors.append("Unknown --r20-s3-mode: '%s'" % _mode)

	if not _errors.is_empty():
		for e in _errors:
			printerr("[R20-S3][ERROR] ", e)
		get_tree().quit(1)
		return
	print("[R20-S3] Completed mode='%s' cleanly." % _mode)
	get_tree().quit(0)


func _run_3a_plaza(win_info: Dictionary) -> void:
	var out_dir := _resolve_out_dir("deliverables/round20_stage3/3a_plaza")
	town_builder.set_world_visible(true)
	lighting_rig.apply_lighting_mode("s3_golden_hour")
	var cam_meta := lighting_rig.apply_camera_preset("3a_plaza")

	const WARMUP_FRAMES := 60
	const SAMPLE_FRAMES := 120
	town_builder.reset_windmill_for_capture(WARMUP_FRAMES + SAMPLE_FRAMES, 1.0 / 60.0, 44.0)
	for _wi in range(WARMUP_FRAMES):
		town_builder.update_animations(1.0 / 60.0)
		await get_tree().process_frame

	var perf_a: Dictionary = await _sample_perf_frames(SAMPLE_FRAMES)
	await _wait_frames(2)
	var shot_name := "plaza_r%d.png" % _round_num
	await _save_viewport_png(out_dir.path_join(shot_name))

	var perf_name := "perf_r%d.json" % _round_num
	_write_json(out_dir.path_join(perf_name), {
		"round": _round_num,
		"stage": "3a_plaza_polish",
		"mode": "3a_plaza",
		"screenshot": shot_name,
		"warmup_frames": WARMUP_FRAMES,
		"sampled_frames": SAMPLE_FRAMES,
		"avg_fps": perf_a["avg_fps"],
		"min_fps": perf_a["min_fps"],
		"p1_fps": perf_a["p1_fps"],
		"draw_calls": perf_a["draw_calls"],
		"primitives": perf_a["primitives"],
		"fov_deg": float(cam_meta.get("fov_deg", 50.0)),
		"window": win_info,
		"camera": cam_meta,
		"lighting": lighting_rig.get_lighting_summary(),
		"asset_load_status": town_builder.get_asset_load_status(),
		"warnings": _warnings,
		"errors": _errors,
	})
	print("[R20-S3][3A_PLAZA R%d] avg=%.1f min=%.1f p1=%.1f dc=%d prim=%d" % [
		_round_num, float(perf_a["avg_fps"]), float(perf_a["min_fps"]), float(perf_a["p1_fps"]), int(perf_a["draw_calls"]), int(perf_a["primitives"])
	])


func _run_3b_mid_cliff(win_info: Dictionary) -> void:
	var out_dir := _resolve_out_dir("deliverables/round20_stage3/3b_mid_cliff")
	town_builder.set_world_visible(true)
	lighting_rig.apply_lighting_mode("s3_golden_hour_3b")

	const WARMUP_FRAMES := 60
	const SAMPLE_FRAMES := 90
	town_builder.reset_windmill_for_capture(WARMUP_FRAMES + SAMPLE_FRAMES * 2 + 12, 1.0 / 60.0, 44.0)

	# 1. Capture cliff_walk_rN.png (aligned to C2_02_cliff_walk.png)
	var cam_cliff := lighting_rig.apply_camera_preset("3b_cliff")
	town_builder.set_horizon_for_preset("3b_cliff")
	for _wi in range(WARMUP_FRAMES):
		town_builder.update_animations(1.0 / 60.0)
		await get_tree().process_frame
	var perf_cliff: Dictionary = await _sample_perf_frames(SAMPLE_FRAMES)
	await _wait_frames(2)
	var cliff_shot := "cliff_walk_r%d.png" % _round_num
	await _save_viewport_png(out_dir.path_join(cliff_shot))

	# 2. Switch to bridge_entry_rN.png (aligned to C2_04_bridge_entry.png), allow GI/shadow settle
	var cam_bridge := lighting_rig.apply_camera_preset("3b_bridge")
	town_builder.set_horizon_for_preset("3b_bridge")
	for _si in range(12):
		town_builder.update_animations(1.0 / 60.0)
		await get_tree().process_frame
	var perf_bridge: Dictionary = await _sample_perf_frames(SAMPLE_FRAMES)
	await _wait_frames(2)
	var bridge_shot := "bridge_entry_r%d.png" % _round_num
	await _save_viewport_png(out_dir.path_join(bridge_shot))

	var avg_fps := snappedf((float(perf_cliff["avg_fps"]) + float(perf_bridge["avg_fps"])) * 0.5, 0.2)
	var min_fps := snappedf(minf(float(perf_cliff["min_fps"]), float(perf_bridge["min_fps"])), 0.2)
	var p1_fps := snappedf(minf(float(perf_cliff["p1_fps"]), float(perf_bridge["p1_fps"])), 0.2)
	var max_dc := maxi(int(perf_cliff["draw_calls"]), int(perf_bridge["draw_calls"]))
	var max_pr := maxi(int(perf_cliff["primitives"]), int(perf_bridge["primitives"]))

	var perf_name := "perf_3b_r%d.json" % _round_num
	_write_json(out_dir.path_join(perf_name), {
		"round": _round_num,
		"stage": "3b_mid_cliff",
		"mode": "3b_mid_cliff",
		"screenshots": [cliff_shot, bridge_shot],
		"warmup_frames": WARMUP_FRAMES,
		"sampled_frames_per_cam": SAMPLE_FRAMES,
		"avg_fps": avg_fps,
		"min_fps": min_fps,
		"p1_fps": p1_fps,
		"draw_calls": max_dc,
		"primitives": max_pr,
		"per_camera": {
			"3b_cliff": {"camera": cam_cliff, "perf": perf_cliff, "screenshot": cliff_shot},
			"3b_bridge": {"camera": cam_bridge, "perf": perf_bridge, "screenshot": bridge_shot},
		},
		"window": win_info,
		"lighting": lighting_rig.get_lighting_summary(),
		"asset_load_status": town_builder.get_asset_load_status(),
		"warnings": _warnings,
		"errors": _errors,
	})
	print("[R20-S3][3B_MID_CLIFF R%d] avg=%.1f min=%.1f p1=%.1f max_dc=%d (cliff_dc=%d bridge_dc=%d)" % [
		_round_num, avg_fps, min_fps, p1_fps, max_dc, int(perf_cliff["draw_calls"]), int(perf_bridge["draw_calls"])
	])


func _run_3c_harbor(win_info: Dictionary) -> void:
	var out_dir := _resolve_out_dir("deliverables/round20_stage3/3c_harbor")
	town_builder.set_world_visible(true)
	lighting_rig.apply_lighting_mode("s3_golden_hour_3c")

	const WARMUP_FRAMES := 60
	const SAMPLE_FRAMES := 90
	town_builder.reset_windmill_for_capture(WARMUP_FRAMES + SAMPLE_FRAMES * 2 + 12, 1.0 / 60.0, 44.0)

	# 1. Capture harbor_rN.png (aligned to C2_01_aerial lower 0m Harbor & full basin overview)
	var cam_harbor := lighting_rig.apply_camera_preset("3c_harbor")
	town_builder.set_horizon_for_preset("3c_harbor")
	for _wi in range(WARMUP_FRAMES):
		town_builder.update_animations(1.0 / 60.0)
		await get_tree().process_frame
	var perf_harbor: Dictionary = await _sample_perf_frames(SAMPLE_FRAMES)
	await _wait_frames(2)
	var harbor_shot := "harbor_r%d.png" % _round_num
	await _save_viewport_png(out_dir.path_join(harbor_shot))

	# 2. Switch to harbor_closeup_rN.png (aligned to C2_05_section 0m Waterfront / Waterwheel / Quays / Waterfall)
	var cam_close := lighting_rig.apply_camera_preset("3c_harbor_closeup")
	town_builder.set_horizon_for_preset("3c_harbor_closeup")
	for _si in range(12):
		town_builder.update_animations(1.0 / 60.0)
		await get_tree().process_frame
	var perf_close: Dictionary = await _sample_perf_frames(SAMPLE_FRAMES)
	await _wait_frames(2)
	var close_shot := "harbor_closeup_r%d.png" % _round_num
	await _save_viewport_png(out_dir.path_join(close_shot))

	var avg_fps := snappedf((float(perf_harbor["avg_fps"]) + float(perf_close["avg_fps"])) * 0.5, 0.2)
	var min_fps := snappedf(minf(float(perf_harbor["min_fps"]), float(perf_close["min_fps"])), 0.2)
	var p1_fps := snappedf(minf(float(perf_harbor["p1_fps"]), float(perf_close["p1_fps"])), 0.2)
	var max_dc := maxi(int(perf_harbor["draw_calls"]), int(perf_close["draw_calls"]))
	var max_pr := maxi(int(perf_harbor["primitives"]), int(perf_close["primitives"]))

	var perf_name := "perf_3c_r%d.json" % _round_num
	_write_json(out_dir.path_join(perf_name), {
		"round": _round_num,
		"stage": "3c_harbor",
		"mode": "3c_harbor",
		"screenshots": [harbor_shot, close_shot],
		"warmup_frames": WARMUP_FRAMES,
		"sampled_frames_per_cam": SAMPLE_FRAMES,
		"avg_fps": avg_fps,
		"min_fps": min_fps,
		"p1_fps": p1_fps,
		"draw_calls": max_dc,
		"primitives": max_pr,
		"per_camera": {
			"3c_harbor": {"camera": cam_harbor, "perf": perf_harbor, "screenshot": harbor_shot},
			"3c_harbor_closeup": {"camera": cam_close, "perf": perf_close, "screenshot": close_shot},
		},
		"window": win_info,
		"lighting": lighting_rig.get_lighting_summary(),
		"asset_load_status": town_builder.get_asset_load_status(),
		"warnings": _warnings,
		"errors": _errors,
	})
	print("[R20-S3][3C_HARBOR R%d] avg=%.1f min=%.1f p1=%.1f max_dc=%d (aerial_dc=%d closeup_dc=%d)" % [
		_round_num, avg_fps, min_fps, p1_fps, max_dc, int(perf_harbor["draw_calls"]), int(perf_close["draw_calls"])
	])


func _sample_perf_frames(sample_frames: int) -> Dictionary:
	var fps_samples: Array[float] = []
	var sum_dc := 0.0
	var sum_pr := 0.0
	var total_us := 0
	var prev_us := Time.get_ticks_usec()
	for _si in range(sample_frames):
		town_builder.update_animations(1.0 / 60.0)
		await get_tree().process_frame
		var now_us := Time.get_ticks_usec()
		var du := maxi(100, now_us - prev_us)
		prev_us = now_us
		total_us += du
		fps_samples.append(1000000.0 / float(du))
		sum_dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		sum_pr += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	fps_samples.sort()
	var min_fps: float = fps_samples[0]
	var p1_idx := clampi(int(floor(float(fps_samples.size()) * 0.01)), 0, fps_samples.size() - 1)
	var p1_fps: float = fps_samples[p1_idx]
	var avg_fps := float(fps_samples.size()) / (float(total_us) / 1000000.0)
	return {
		"avg_fps": snappedf(avg_fps, 0.2),
		"min_fps": snappedf(min_fps, 0.2),
		"p1_fps": snappedf(p1_fps, 0.2),
		"draw_calls": int(round(sum_dc / float(fps_samples.size()))),
		"primitives": int(round(sum_pr / float(fps_samples.size()))),
	}


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame
	if not _is_headless():
		await RenderingServer.frame_post_draw


func _save_viewport_png(out_path: String) -> Image:
	var vp := get_viewport()
	if vp == null:
		_errors.append("Null viewport for " + out_path)
		return null
	var img := vp.get_texture().get_image()
	if img == null or img.is_empty():
		_errors.append("Empty viewport image for " + out_path)
		return null
	var err := img.save_png(out_path)
	if err != OK:
		_errors.append("Failed saving %s (err=%d)" % [out_path, err])
		return null
	print("[R20-S3] Saved %s (%dx%d)" % [out_path, img.get_width(), img.get_height()])
	return img


func _write_json(path: String, payload: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		_errors.append("Failed writing JSON: " + path)
		return
	f.store_string(JSON.stringify(payload, "  "))
	f.close()
	print("[R20-S3] Wrote ", path)


func _run_buildings_studio(win_info: Dictionary) -> void:
	var out_dir := _resolve_out_dir("deliverables/round20_stage3/concepts")
	town_builder.set_world_visible(false)
	lighting_rig.apply_lighting_mode("studio_neutral")

	var studio := _create_studio_stage(Vector3(0.0, 320.0, 0.0), 38.0, 14.0, 0.50)
	var studio_cam := Camera3D.new()
	studio_cam.name = "Stage3BuildingsStudioCam"
	studio_cam.fov = 26.0
	studio_cam.near = 0.1
	studio_cam.far = 160.0
	studio.add_child(studio_cam)
	studio_cam.current = true

	var specs: Array[Dictionary] = [
		{"id": "cliff_stilt_a",     "path": "res://assets/round20_stage3/route_b_buildings/b_cliff_stilt_a_delit_vox.glb"},
		{"id": "cliff_carved_b",    "path": "res://assets/round20_stage3/route_b_buildings/b_cliff_carved_b_delit_vox.glb"},
		{"id": "cliff_gatehouse_c", "path": "res://assets/round20_stage3/route_b_buildings/b_cliff_gatehouse_c_delit_vox.glb"},
		{"id": "mill_house",        "path": "res://assets/round20_stage3/route_b_buildings/b_mill_house_delit_vox.glb"},
		{"id": "harbor_warehouse",  "path": "res://assets/round20_stage3/route_b_buildings/b_harbor_warehouse_delit_vox.glb"},
		{"id": "chapel_summit",     "path": "res://assets/round20_stage3/route_b_buildings/b_chapel_summit_delit_vox.glb"},
	]
	var x_positions: Array[float] = [-12.5, -7.5, -2.5, 2.5, 7.5, 12.5]
	var meta_rows: Array[Dictionary] = []

	for idx in range(specs.size()):
		var sp := specs[idx]
		var bid := str(sp["id"])
		var bpath := str(sp["path"])
		var xpos: float = x_positions[idx]

		var front_inst := C3PlazaBuilderScript.load_glb_node(bpath)
		var loaded := front_inst != null
		if front_inst != null:
			front_inst.name = "StudioFront_%s" % bid
			front_inst.position = Vector3(xpos, 5.4, 0.0)
			front_inst.rotation_degrees.y = 0.0
			studio.add_child(front_inst)
			C3PlazaBuilderScript.prepare_route_b_instance(front_inst)
			C3PlazaBuilderScript.normalize_instance_to_height_and_ground(front_inst, 4.2)

		var side_inst := C3PlazaBuilderScript.load_glb_node(bpath)
		if side_inst != null:
			side_inst.name = "StudioSide_%s" % bid
			side_inst.position = Vector3(xpos, 0.0, 0.0)
			side_inst.rotation_degrees.y = -90.0
			studio.add_child(side_inst)
			C3PlazaBuilderScript.prepare_route_b_instance(side_inst)
			C3PlazaBuilderScript.normalize_instance_to_height_and_ground(side_inst, 4.2)

		if not loaded:
			_errors.append("Missing Stage 3 Route B building for studio: %s" % bpath)

		meta_rows.append({
			"slot": idx + 1,
			"id": bid,
			"path": bpath,
			"loaded": loaded,
			"x_pos": xpos,
			"front_row_y": 5.4,
			"front_yaw_deg": 0.0,
			"side_row_y": 0.0,
			"side_yaw_deg": -90.0,
		})

	studio_cam.global_position = studio.global_position + Vector3(0.0, 5.1, 46.5)
	studio_cam.look_at(studio.global_position + Vector3(0.0, 4.9, 0.0), Vector3.UP)
	await _wait_frames(8)
	await _save_viewport_png(out_dir.path_join("s3_buildings_studio.png"))

	_write_json(out_dir.path_join("s3_buildings_studio_meta.json"), {
		"round": 20,
		"stage": "3_buildings_studio",
		"window": win_info,
		"buildings": meta_rows,
		"warnings": _warnings,
		"errors": _errors,
	})

	studio.queue_free()
	await get_tree().process_frame


func _create_studio_stage(origin: Vector3, width_m: float, depth_m: float, cell_m: float) -> Node3D:
	var studio := Node3D.new()
	studio.name = "Stage3NeutralBuildingsStudio"
	studio.position = origin
	add_child(studio)

	var nx := maxi(4, int(round(width_m / cell_m)))
	var nz := maxi(4, int(round(depth_m / cell_m)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col_a := Color("#E5DEC9")
	var col_b := Color("#D5CCB4")
	var half_x := float(nx) * 0.5
	var half_z := float(nz) * 0.5
	for ix in range(nx):
		for iz in range(nz):
			var c := (col_a if ((ix + iz) % 2 == 0) else col_b).srgb_to_linear()
			var cx := (float(ix) + 0.5 - half_x) * cell_m
			var cz := (float(iz) + 0.5 - half_z) * cell_m
			var hs := cell_m * 0.49
			st.set_color(c)
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(cx - hs, 0.0, cz - hs))
			st.add_vertex(Vector3(cx + hs, 0.0, cz - hs))
			st.add_vertex(Vector3(cx + hs, 0.0, cz + hs))
			st.add_vertex(Vector3(cx - hs, 0.0, cz - hs))
			st.add_vertex(Vector3(cx + hs, 0.0, cz + hs))
			st.add_vertex(Vector3(cx - hs, 0.0, cz + hs))

	# Upper front-row shelf bar at Y=5.3m (separates top Front +Z row cleanly from bottom Side -90 row)
	var sc := Color("#CFC6B0").srgb_to_linear()
	var sy_top := 5.40
	var sy_bot := 5.18
	var sx0 := -16.5
	var sx1 := 16.5
	var sz0 := -2.8
	var sz1 := 2.8
	st.set_color(sc)
	st.set_normal(Vector3.UP)
	st.add_vertex(Vector3(sx0, sy_top, sz0))
	st.add_vertex(Vector3(sx1, sy_top, sz0))
	st.add_vertex(Vector3(sx1, sy_top, sz1))
	st.add_vertex(Vector3(sx0, sy_top, sz0))
	st.add_vertex(Vector3(sx1, sy_top, sz1))
	st.add_vertex(Vector3(sx0, sy_top, sz1))
	st.set_normal(Vector3.BACK)
	st.add_vertex(Vector3(sx0, sy_bot, sz1))
	st.add_vertex(Vector3(sx1, sy_bot, sz1))
	st.add_vertex(Vector3(sx1, sy_top, sz1))
	st.add_vertex(Vector3(sx0, sy_bot, sz1))
	st.add_vertex(Vector3(sx1, sy_top, sz1))
	st.add_vertex(Vector3(sx0, sy_top, sz1))

	var floor_mi := MeshInstance3D.new()
	floor_mi.name = "StudioCheckerFloor"
	floor_mi.mesh = st.commit()
	var fmat := StandardMaterial3D.new()
	fmat.vertex_color_use_as_albedo = true
	fmat.roughness = 0.92
	fmat.metallic = 0.0
	fmat.metallic_specular = 0.12
	floor_mi.material_override = fmat
	floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	studio.add_child(floor_mi)
	return studio


func _run_3d_summit(win_info: Dictionary) -> void:
	var out_dir := _resolve_out_dir("deliverables/round20_stage3/3d_summit_links")
	town_builder.set_world_visible(true)
	lighting_rig.apply_lighting_mode("s3_golden_hour_3c")

	const WARMUP_FRAMES := 60
	const SAMPLE_FRAMES := 90
	town_builder.reset_windmill_for_capture(WARMUP_FRAMES + SAMPLE_FRAMES * 2 + 24, 1.0 / 60.0, 44.0)

	# Freeze Timber Elevator prominently mid-shaft (+14.5m) for architectural 0m -> +46m vertical link legibility
	if town_builder.summit_builder != null:
		town_builder.summit_builder.set_elevator_target_y(14.5, false)
		for _ei in range(180):
			town_builder.summit_builder.step_elevator(1.0 / 60.0, 12.0)

	if town_builder.traversal_controller != null:
		town_builder.traversal_controller.set_actors_visible(true)
		town_builder.traversal_controller.teleport_trio(Vector3(15.4, 12.60, 11.6), 20.0)

	# 1. Capture summit_links_rN.png (full 0m -> +46m vertical cross-section link audit)
	var cam_links := lighting_rig.apply_camera_preset("3d_summit_links")
	town_builder.set_horizon_for_preset("3d_summit_links")
	for _wi in range(WARMUP_FRAMES):
		town_builder.update_animations(1.0 / 60.0)
		await get_tree().process_frame
	var perf_links: Dictionary = await _sample_perf_frames(SAMPLE_FRAMES)
	await _wait_frames(2)
	var links_shot := "summit_links_r%d.png" % _round_num
	await _save_viewport_png(out_dir.path_join(links_shot))

	# 2. Capture summit_closeup_rN.png (East Cliff Elevator Shaft +0m/+12m/+24m + Chapel/Windmill Zigzag Stairs)
	var cam_close := lighting_rig.apply_camera_preset("3d_summit_closeup")
	town_builder.set_horizon_for_preset("3d_summit_closeup")
	for _si in range(12):
		town_builder.update_animations(1.0 / 60.0)
		await get_tree().process_frame
	var perf_close: Dictionary = await _sample_perf_frames(SAMPLE_FRAMES)
	await _wait_frames(2)
	var close_shot := "summit_closeup_r%d.png" % _round_num
	await _save_viewport_png(out_dir.path_join(close_shot))

	# 3. Capture 3d_lina_mia_anims_audit.png (2x7 live 3D sunlit +24m Plaza grid of Lina & Mia 7 embedded glTF clips)
	var anim_meta: Dictionary = {}
	if town_builder.traversal_controller != null:
		town_builder.traversal_controller.set_actors_visible(false)
	if town_builder.summit_builder != null:
		anim_meta = town_builder.summit_builder.build_lina_mia_audit_stage()
	var cam_anims := lighting_rig.apply_camera_preset("3d_lina_mia_anims")
	town_builder.set_horizon_for_preset("3d_lina_mia_anims")
	await _wait_frames(15)
	var anim_shot := "3d_lina_mia_anims_audit.png"
	await _save_viewport_png(out_dir.path_join(anim_shot))
	anim_meta["round"] = _round_num
	anim_meta["stage"] = "3d_lina_mia_anims"
	anim_meta["camera"] = cam_anims
	anim_meta["screenshot"] = anim_shot
	_write_json(out_dir.path_join("3d_lina_mia_anims_meta.json"), anim_meta)
	if town_builder.summit_builder != null:
		town_builder.summit_builder.clear_lina_mia_audit_stage()

	var avg_fps := snappedf((float(perf_links["avg_fps"]) + float(perf_close["avg_fps"])) * 0.5, 0.2)
	var min_fps := snappedf(minf(float(perf_links["min_fps"]), float(perf_close["min_fps"])), 0.2)
	var p1_fps := snappedf(minf(float(perf_links["p1_fps"]), float(perf_close["p1_fps"])), 0.2)
	var max_dc := maxi(int(perf_links["draw_calls"]), int(perf_close["draw_calls"]))
	var max_pr := maxi(int(perf_links["primitives"]), int(perf_close["primitives"]))

	var perf_name := "perf_3d_r%d.json" % _round_num
	_write_json(out_dir.path_join(perf_name), {
		"round": _round_num,
		"stage": "3d_summit",
		"mode": "3d_summit",
		"screenshots": [links_shot, close_shot, anim_shot],
		"warmup_frames": WARMUP_FRAMES,
		"sampled_frames_per_cam": SAMPLE_FRAMES,
		"avg_fps": avg_fps,
		"min_fps": min_fps,
		"p1_fps": p1_fps,
		"draw_calls": max_dc,
		"primitives": max_pr,
		"per_camera": {
			"3d_summit_links": {"camera": cam_links, "perf": perf_links, "screenshot": links_shot},
			"3d_summit_closeup": {"camera": cam_close, "perf": perf_close, "screenshot": close_shot},
		},
		"window": win_info,
		"lighting": lighting_rig.get_lighting_summary(),
		"asset_load_status": town_builder.get_asset_load_status(),
		"warnings": _warnings,
		"errors": _errors,
	})
	print("[R20-S3][3D_SUMMIT R%d] avg=%.1f min=%.1f p1=%.1f max_dc=%d (links_dc=%d close_dc=%d)" % [
		_round_num, avg_fps, min_fps, p1_fps, max_dc, int(perf_links["draw_calls"]), int(perf_close["draw_calls"])
	])


func _run_verify_traversal(win_info: Dictionary) -> void:
	var out_dir := _resolve_out_dir("deliverables/round20_stage3/3d_summit_links")
	town_builder.set_world_visible(true)
	lighting_rig.apply_lighting_mode("s3_golden_hour_3c")
	lighting_rig.apply_camera_preset("3d_summit_links")
	town_builder.set_horizon_for_preset("3d_summit_links")
	await _wait_frames(4)

	var res: Dictionary = {"passed": false, "errors": ["Missing traversal_controller"]}
	if town_builder.traversal_controller != null:
		res = await town_builder.traversal_controller.run_traversal_verification(town_builder, get_tree())

	var blade_clr: Dictionary = {}
	if town_builder.summit_builder != null and town_builder.summit_builder.has_method("compute_windmill_blade_min_clearance"):
		blade_clr = town_builder.summit_builder.compute_windmill_blade_min_clearance(town_builder.plaza_builder)
		res["windmill_blade_clearance"] = blade_clr
		if float(blade_clr.get("min_clearance_m", 0.0)) <= 0.35:
			var cerr := "Windmill blade clearance too small: %.3fm" % float(blade_clr.get("min_clearance_m", 0.0))
			res["passed"] = false
			var errs_arr: Array = res.get("errors", []) as Array
			errs_arr.append(cerr)
			res["errors"] = errs_arr

	res["round"] = _round_num
	res["mode"] = "verify_traversal"
	res["window"] = win_info
	res["asset_load_status"] = town_builder.get_asset_load_status()
	_write_json(out_dir.path_join("traversal_verify.json"), res)

	if not bool(res.get("passed", false)):
		for e in res.get("errors", []):
			_errors.append("[verify_traversal] " + str(e))
	print("[R20-S3][VERIFY_TRAVERSAL] passed=%s tiers=%s falls=%s stuck=%s" % [
		str(res.get("passed", false)),
		str(res.get("reached_tiers", [])),
		str(res.get("falls", -1)),
		str(res.get("stuck_count", -1)),
	])


func _run_3e_aerial(win_info: Dictionary) -> void:
	var out_dir := _resolve_out_dir("deliverables/round20_stage3/3e_final")
	town_builder.set_world_visible(true)
	lighting_rig.apply_lighting_mode("s3_golden_hour_3c")

	const WARMUP_FRAMES := 60
	const SAMPLE_FRAMES := 90
	town_builder.reset_windmill_for_capture(WARMUP_FRAMES + SAMPLE_FRAMES + 12, 1.0 / 60.0, 44.0)

	if town_builder.summit_builder != null:
		town_builder.summit_builder.set_elevator_target_y(14.5, false)
		for _ei in range(180):
			town_builder.summit_builder.step_elevator(1.0 / 60.0, 12.0)

	if town_builder.traversal_controller != null:
		town_builder.traversal_controller.set_actors_visible(true)
		town_builder.traversal_controller.teleport_trio(Vector3(-1.5, 24.05, 3.6), 16.0)

	var cam_aerial := lighting_rig.apply_camera_preset("3e_aerial")
	town_builder.set_horizon_for_preset("3e_aerial")
	for _wi in range(WARMUP_FRAMES):
		town_builder.update_animations(1.0 / 60.0)
		await get_tree().process_frame
	var perf_aerial: Dictionary = await _sample_perf_frames(SAMPLE_FRAMES)
	await _wait_frames(2)

	var aerial_shot := "aerial_r%d.png" % _round_num
	await _save_viewport_png(out_dir.path_join(aerial_shot))

	var payload := {
		"round": _round_num,
		"stage": "3e_aerial",
		"mode": "3e_aerial",
		"screenshots": [aerial_shot],
		"warmup_frames": WARMUP_FRAMES,
		"sampled_frames_per_cam": SAMPLE_FRAMES,
		"avg_fps": float(perf_aerial["avg_fps"]),
		"min_fps": float(perf_aerial["min_fps"]),
		"p1_fps": float(perf_aerial["p1_fps"]),
		"draw_calls": int(perf_aerial["draw_calls"]),
		"primitives": int(perf_aerial["primitives"]),
		"per_camera": {
			"3e_aerial": {"camera": cam_aerial, "perf": perf_aerial, "screenshot": aerial_shot},
		},
		"optimization_stats": town_builder.optimization_stats,
		"window": win_info,
		"lighting": lighting_rig.get_lighting_summary(),
		"asset_load_status": town_builder.get_asset_load_status(),
		"warnings": _warnings,
		"errors": _errors,
	}
	_write_json(out_dir.path_join("perf_3e_r%d.json" % _round_num), payload)
	_write_json(out_dir.path_join("perf_r%d.json" % _round_num), payload)
	print("[R20-S3][3E_AERIAL R%d] avg=%.1f min=%.1f p1=%.1f dc=%d opt=%s" % [
		_round_num,
		float(perf_aerial["avg_fps"]),
		float(perf_aerial["min_fps"]),
		float(perf_aerial["p1_fps"]),
		int(perf_aerial["draw_calls"]),
		str(town_builder.optimization_stats),
	])


func _catmull_rom_vec3(pts: Array[Vector3], t_norm: float) -> Vector3:
	if pts.is_empty():
		return Vector3.ZERO
	if pts.size() == 1:
		return pts[0]
	var n := pts.size()
	var scaled := clampf(t_norm, 0.0, 1.0) * float(n - 1)
	var idx := mini(int(floor(scaled)), n - 2)
	var u := scaled - float(idx)
	var p0 := pts[maxi(0, idx - 1)]
	var p1 := pts[idx]
	var p2 := pts[mini(n - 1, idx + 1)]
	var p3 := pts[mini(n - 1, idx + 2)]
	var u2 := u * u
	var u3 := u2 * u
	return 0.5 * (
		(2.0 * p1) +
		(-p0 + p2) * u +
		(2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * u2 +
		(-p0 + 3.0 * p1 - 3.0 * p2 + p3) * u3
	)


func _run_roam_video_30s(win_info: Dictionary) -> void:
	var out_dir := _resolve_out_dir("deliverables/round20_stage3/3e_final")
	var frames_dir := _root_dir.path_join("scratch/r20_s3_roam_frames")
	DirAccess.make_dir_recursive_absolute(frames_dir)
	_hide_all_ui_layers()
	town_builder.set_world_visible(true)
	lighting_rig.apply_lighting_mode("s3_golden_hour_3c")
	lighting_rig.apply_camera_preset("3e_aerial")
	town_builder.set_horizon_for_preset("3e_aerial")
	hero_cam.fov = 56.0
	hero_cam.current = true

	if town_builder.summit_builder != null:
		town_builder.summit_builder.set_elevator_target_y(14.5, true)
	if town_builder.traversal_controller != null:
		town_builder.traversal_controller.set_actors_visible(true)
		town_builder.traversal_controller.teleport_trio(Vector3(-1.5, 24.05, 3.6), 16.0)

	# 11 Catmull-Rom keyframe nodes: 0m Harbor/Waterwheel -> Elevator/Waterfall -> +12m Boardwalk/7-Arch Bridge -> +24m Plaza -> +34m Chapel/+46m Windmill -> Full Aerial
	var cam_pos_pts: Array[Vector3] = [
		Vector3(-20.0, 6.2,  34.0),
		Vector3(-3.0,  6.8,  39.0),
		Vector3(14.0,  8.2,  35.0),
		Vector3(19.0,  17.5, 34.0),
		Vector3(-2.0,  16.5, 27.0),
		Vector3(-36.0, 18.0, 22.0),
		Vector3(-22.0, 25.5, 14.0),
		Vector3(-10.2, 29.8, 15.5),
		Vector3(14.5,  36.2, -1.5),
		Vector3(20.0,  41.0, 26.0),
		Vector3(-16.5, 35.5, 60.0),
	]
	var cam_tgt_pts: Array[Vector3] = [
		Vector3(-20.0, 4.5,  13.0),
		Vector3(-5.0,  5.2,  14.0),
		Vector3(15.0,  7.5,  10.0),
		Vector3(12.0,  15.5, 6.0),
		Vector3(-6.0,  15.0, 2.0),
		Vector3(-20.0, 14.0, -2.0),
		Vector3(-8.0,  22.0, -6.0),
		Vector3(0.5,   28.5, -18.5),
		Vector3(5.5,   34.0, -24.5),
		Vector3(2.0,   27.0, -14.0),
		Vector3(-2.0,  18.0, -3.5),
	]

	const TOTAL_FRAMES := 900
	const DT := 1.0 / 30.0
	var kf_indices: Array[int] = [0, 180, 360, 540, 720, 899]

	await _wait_frames(8)
	var start_ms := Time.get_ticks_msec()
	for fi in range(TOTAL_FRAMES):
		var t_norm := float(fi) / float(TOTAL_FRAMES - 1)
		var cp := _catmull_rom_vec3(cam_pos_pts, t_norm)
		var ct := _catmull_rom_vec3(cam_tgt_pts, t_norm)
		hero_cam.global_position = cp
		hero_cam.look_at(ct, Vector3.UP)
		town_builder.update_animations(DT)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw

		var vp := get_viewport()
		var img := vp.get_texture().get_image()
		if img == null or img.is_empty():
			_errors.append("Empty roam frame %d" % fi)
			break
		var frame_path := frames_dir.path_join("frame_%04d.png" % fi)
		img.save_png(frame_path)
		var kf_pos := kf_indices.find(fi)
		if kf_pos >= 0:
			img.save_png(out_dir.path_join("roam_kf_%02d.png" % (kf_pos + 1)))

	var elapsed_sec := snappedf(float(Time.get_ticks_msec() - start_ms) / 1000.0, 0.1)
	_write_json(out_dir.path_join("roam_meta.json"), {
		"round": _round_num,
		"mode": "roam_video_30s",
		"fps": 30,
		"duration_sec": 30.0,
		"total_frames": TOTAL_FRAMES,
		"frames_dir": frames_dir,
		"keyframes_saved": 6,
		"capture_wall_sec": elapsed_sec,
		"window": win_info,
		"errors": _errors,
	})
	print("[R20-S3][ROAM_30S] Saved %d frames in %.1fs to %s" % [TOTAL_FRAMES, elapsed_sec, frames_dir])


func _run_benchmark_cfg4(win_info: Dictionary) -> void:
	var out_dir := _resolve_out_dir("deliverables/round20_stage3/3e_final")
	town_builder.set_world_visible(true)
	if town_builder.summit_builder != null:
		town_builder.summit_builder.set_elevator_target_y(14.5, false)
		for _ei in range(180):
			town_builder.summit_builder.step_elevator(1.0 / 60.0, 12.0)
	if town_builder.traversal_controller != null:
		town_builder.traversal_controller.set_actors_visible(true)
		town_builder.traversal_controller.teleport_trio(Vector3(-1.5, 24.05, 3.6), 16.0)

	const WARMUP_FRAMES := 65
	const SAMPLE_FRAMES := 90
	var views: Array[Dictionary] = [
		{"key": "C2_01_aerial",     "preset": "3e_aerial",       "light": "s3_golden_hour_3c"},
		{"key": "C2_02_cliff_walk", "preset": "3b_cliff",        "light": "s3_golden_hour_3c"},
		{"key": "C2_03_square",     "preset": "3a_plaza",        "light": "s3_golden_hour"},
		{"key": "C2_04_bridge",     "preset": "3b_bridge",       "light": "s3_golden_hour_3c"},
		{"key": "C2_05_section",    "preset": "3d_summit_links", "light": "s3_golden_hour_3c"},
	]

	var per_view: Dictionary = {}
	var sum_avg := 0.0
	var min_all := 99999.0
	var p1_all := 99999.0
	var max_dc := 0
	var max_pr := 0

	for vs in views:
		var vkey := str(vs["key"])
		var preset := str(vs["preset"])
		var lmode := str(vs["light"])
		lighting_rig.apply_lighting_mode(lmode)
		var cam_info := lighting_rig.apply_camera_preset(preset)
		town_builder.set_horizon_for_preset(preset)
		for _wi in range(WARMUP_FRAMES):
			town_builder.update_animations(1.0 / 60.0)
			await get_tree().process_frame
		var perf := await _sample_perf_frames(SAMPLE_FRAMES)
		per_view[vkey] = {"preset": preset, "lighting_mode": lmode, "camera": cam_info, "perf": perf}
		sum_avg += float(perf["avg_fps"])
		min_all = minf(min_all, float(perf["min_fps"]))
		p1_all = minf(p1_all, float(perf["p1_fps"]))
		max_dc = maxi(max_dc, int(perf["draw_calls"]))
		max_pr = maxi(max_pr, int(perf["primitives"]))

	var overall_avg := snappedf(sum_avg / float(views.size()), 0.2)
	var overall_min := snappedf(min_all, 0.2)
	var overall_p1 := snappedf(p1_all, 0.2)
	var any_below_60 := (overall_avg < 60.0)
	for vkey in per_view.keys():
		if float((per_view[vkey] as Dictionary)["perf"]["avg_fps"]) < 60.0:
			any_below_60 = true

	var fallback_data: Dictionary = {"fallback_needed": any_below_60}
	if any_below_60:
		var vp := get_viewport()
		if vp != null:
			vp.msaa_3d = Viewport.MSAA_DISABLED
		if lighting_rig.env != null:
			lighting_rig.env.glow_enabled = false
			lighting_rig.env.volumetric_fog_enabled = false
		var fb_views: Dictionary = {}
		var fb_sum := 0.0
		var fb_p1 := 99999.0
		for vs in views:
			var vkey := str(vs["key"])
			var preset := str(vs["preset"])
			lighting_rig.apply_lighting_mode(str(vs["light"]))
			lighting_rig.apply_camera_preset(preset)
			town_builder.set_horizon_for_preset(preset)
			for _wi in range(30):
				town_builder.update_animations(1.0 / 60.0)
				await get_tree().process_frame
			var fperf := await _sample_perf_frames(60)
			fb_views[vkey] = fperf
			fb_sum += float(fperf["avg_fps"])
			fb_p1 = minf(fb_p1, float(fperf["p1_fps"]))
		fallback_data["cfg4_perf_fallback"] = {
			"avg_fps": snappedf(fb_sum / float(views.size()), 0.2),
			"p1_fps": snappedf(fb_p1, 0.2),
			"settings": "MSAA_DISABLED + glow=false + volumetric_fog=false",
			"per_view": fb_views,
		}

	var payload := {
		"round": _round_num,
		"stage": "3e_benchmark_cfg4",
		"mode": "benchmark_cfg4",
		"full_town_active": true,
		"warmup_frames": WARMUP_FRAMES,
		"sampled_frames_per_view": SAMPLE_FRAMES,
		"avg_fps": overall_avg,
		"min_fps": overall_min,
		"p1_fps": overall_p1,
		"draw_calls": max_dc,
		"primitives": max_pr,
		"meets_60fps_target": (not any_below_60),
		"per_view": per_view,
		"fallback": fallback_data,
		"optimization_stats": town_builder.optimization_stats,
		"window": win_info,
		"asset_load_status": town_builder.get_asset_load_status(),
		"warnings": _warnings,
		"errors": _errors,
	}
	_write_json(out_dir.path_join("perf_cfg4_full_town.json"), payload)
	_write_json(out_dir.path_join("city_cfg4_perf.json"), payload)
	print("[R20-S3][BENCHMARK_CFG4] overall_avg=%.1f min=%.1f p1=%.1f max_dc=%d meets_60=%s" % [
		overall_avg, overall_min, overall_p1, max_dc, str(not any_below_60)
	])


func _run_play_smoke() -> void:
	_apply_play_world_setup(false)
	for _i in range(8):
		await get_tree().physics_frame
		town_builder.step_physics_animations(1.0 / 60.0)
		town_builder.update_animations(1.0 / 60.0)
	if town_builder.traversal_controller == null or town_builder.traversal_controller.player_body == null:
		_errors.append("Play smoke failed: missing traversal_controller or player_body")
		return
	var im := town_builder.interaction_manager
	if im == null:
		_errors.append("Play smoke failed: missing interaction_manager")
		return
	if im.interactive_npcs.size() != 8 or im.door_triggers.size() != 3 or im.shop_triggers.size() != 3:
		_errors.append("Play smoke failed: unexpected interactive counts npcs=%d doors=%d shops=%d" % [im.interactive_npcs.size(), im.door_triggers.size(), im.shop_triggers.size()])
		return
	var tc := town_builder.traversal_controller
	tc.teleport_trio(Vector3(-0.2, 24.0, -2.4), 180.0)
	await get_tree().physics_frame
	im.update_visual(1.0 / 60.0)
	var d_res := im.trigger_interact()
	if str(d_res.get("action", "")) != "npc":
		_errors.append("Play smoke failed: Morris dialogue did not trigger (%s)" % str(d_res))
		return
	im.close_active_ui()

	tc.teleport_trio(Vector3(1.6, 24.0, 5.2), 0.0)
	await get_tree().physics_frame
	im.update_visual(1.0 / 60.0)
	var s_res := im.trigger_interact()
	if str(s_res.get("action", "")) != "shop":
		_errors.append("Play smoke failed: Plaza Cart7 shop did not open (%s)" % str(s_res))
		return
	var buy_res := im.buy_first_shop_item()
	if not bool(buy_res.get("ok", false)):
		_errors.append("Play smoke failed: shop buy_first_shop_item failed (%s)" % str(buy_res))
		return
	im.close_active_ui()

	tc.teleport_trio(Vector3(3.2, 24.0, -11.5), 180.0)
	await get_tree().physics_frame
	im.update_visual(1.0 / 60.0)
	var in_res := im.trigger_interact()
	if str(in_res.get("action", "")) != "enter_interior":
		_errors.append("Play smoke failed: door enter failed (%s)" % str(in_res))
		return
	for _k in range(4):
		await get_tree().physics_frame
		town_builder.step_physics_animations(1.0 / 60.0)
		town_builder.update_animations(1.0 / 60.0)
	if not bool(im.get_interaction_state().get("in_interior", false)):
		_errors.append("Play smoke failed: not in interior after door interact")
		return
	im.exit_interior()
	await get_tree().physics_frame
	if bool(im.get_interaction_state().get("in_interior", true)):
		_errors.append("Play smoke failed: failed to exit interior")
		return

	tc.teleport_trio(Vector3(21.6, 24.0, 9.6), -90.0)
	await get_tree().physics_frame
	im.update_visual(1.0 / 60.0)
	var el_res := im.trigger_interact()
	if str(el_res.get("action", "")) != "open_elevator_picker":
		_errors.append("Play smoke failed: elevator picker did not open (%s)" % str(el_res))
		return
	im.select_elevator_floor(1)
	print("[R20-S3] PLAY_SMOKE_OK npcs=%d doors=%d shops=%d state=%s" % [im.interactive_npcs.size(), im.door_triggers.size(), im.shop_triggers.size(), str(im.get_interaction_state())])
