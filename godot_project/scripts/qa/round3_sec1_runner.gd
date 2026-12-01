extends Node3D
class_name Round3Sec1Runner

const DELIVERABLES_DIR := "res://../deliverables/round3"
const CAMS_JSON_PATH := "res://../deliverables/round3/sec1_cameras.json"

var _mode: String = "before"


func _ready() -> void:
	_parse_args()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DELIVERABLES_DIR))
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_position(Vector2i(0, 0))
		DisplayServer.window_set_size(Vector2i(1920, 1080))
	_run.call_deferred()


func _parse_args() -> void:
	var all_args := PackedStringArray()
	all_args.append_array(OS.get_cmdline_args())
	all_args.append_array(OS.get_cmdline_user_args())
	for arg in all_args:
		if arg.begins_with("--r3-mode="):
			_mode = arg.substr("--r3-mode=".length()).strip_edges().to_lower()


func _run() -> void:
	match _mode:
		"before":
			await _run_before()
		"aa_capture":
			await _run_aa_capture()
		"aa_bench_fxaa":
			await _run_aa_benchmark("fxaa")
		"aa_bench_taa":
			await _run_aa_benchmark("taa")
		"after":
			await _run_after()
		_:
			push_error("[R3Sec1Runner] Unknown mode: " + _mode)
			get_tree().quit(1)
			return
	get_tree().quit(0)


func _snap(abs_path: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var err := img.save_png(abs_path)
		print("[R3SEC1] Saved %s (%dx%d) err=%d" % [abs_path, img.get_width(), img.get_height(), err])


func _spawn_town() -> TownController:
	var packed := ResourceLoader.load("res://scenes/town/town_scene.tscn") as PackedScene
	var town := packed.instantiate() as TownController
	add_child(town)
	await get_tree().create_timer(0.75).timeout
	return town


func _get_cam_config() -> Dictionary:
	return {
		"closeup": {
			"player_pos": [1.55, 0.0, 7.4],
			"player_yaw_deg": 165.0,
			"morris_pos": [2.8, 0.0, 6.6],
			"morris_yaw_deg": 160.0,
			"cam_pos": [1.95, 1.38, 10.55],
			"cam_look_at": [2.15, 0.96, 7.0],
			"fov": 34.0
		},
		"town_cam_before": {
			"player_pos": [0.0, 0.0, 11.5],
			"player_yaw_deg": 180.0,
			"cam_distance": 6.2,
			"cam_pitch_deg": -28.0,
			"fov": 40.0
		},
		"town_cam_after": {
			"player_pos": [0.0, 0.0, 11.5],
			"player_yaw_deg": 180.0,
			"cam_distance": 8.0,
			"cam_pitch_deg": -28.0,
			"fov": 40.0
		}
	}


func _apply_closeup_pose(town: TownController, cfg: Dictionary) -> void:
	var pp: Array = cfg["player_pos"]
	var py: float = town.get_terrain_height(float(pp[0]), float(pp[2]))
	var ppos := Vector3(float(pp[0]), py, float(pp[2]))
	town.player.global_position = ppos
	town.player.set_facing_yaw(deg_to_rad(float(cfg["player_yaw_deg"])))

	var cam := town.follow_cam
	var cp: Array = cfg["cam_pos"]
	var cl: Array = cfg["cam_look_at"]
	cam.fov = float(cfg["fov"])
	cam.global_position = Vector3(float(cp[0]), float(cp[1]), float(cp[2]))
	cam.look_at(Vector3(float(cl[0]), float(cl[1]), float(cl[2])), Vector3.UP)


func _apply_town_cam_pose(town: TownController, cfg: Dictionary) -> Vector3:
	var pp: Array = cfg["player_pos"]
	var py: float = town.get_terrain_height(float(pp[0]), float(pp[2]))
	var ppos := Vector3(float(pp[0]), py, float(pp[2]))
	town.player.global_position = ppos
	town.player.set_facing_yaw(deg_to_rad(float(cfg["player_yaw_deg"])))

	var dist := float(cfg["cam_distance"])
	var pitch_deg := float(cfg["cam_pitch_deg"])
	var pitch_rad := deg_to_rad(-pitch_deg)
	var cam_pos := ppos + Vector3(0.0, 1.05, 0.0) + Vector3(0.0, sin(pitch_rad) * dist, cos(pitch_rad) * dist)
	var cam := town.follow_cam
	cam.fov = float(cfg["fov"])
	cam.global_position = cam_pos
	cam.rotation_degrees = Vector3(pitch_deg, 0.0, 0.0)
	return cam_pos


func _run_before() -> void:
	var out_dir := ProjectSettings.globalize_path(DELIVERABLES_DIR)
	var cfg_all := _get_cam_config()
	var town := await _spawn_town()
	town.demo_camera_override = true
	town.player.input_locked = true

	# 1. r3_sec1_before_closeup.png
	var c_close: Dictionary = cfg_all["closeup"]
	_apply_closeup_pose(town, c_close)
	for _i in range(8):
		await get_tree().process_frame
	await _snap(out_dir.path_join("r3_sec1_before_closeup.png"))

	# 2. r3_sec1_before_town_cam.png
	var c_town: Dictionary = cfg_all["town_cam_before"]
	var t_cam_pos := _apply_town_cam_pose(town, c_town)
	c_town["resolved_cam_pos"] = [snapped(t_cam_pos.x, 0.0001), snapped(t_cam_pos.y, 0.0001), snapped(t_cam_pos.z, 0.0001)]
	for _i in range(8):
		await get_tree().process_frame
	await _snap(out_dir.path_join("r3_sec1_before_town_cam.png"))

	# Write sec1_cameras.json
	var cams_json := ProjectSettings.globalize_path(CAMS_JSON_PATH)
	var f := FileAccess.open(cams_json, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(cfg_all, "  "))
		f.close()
		print("[R3SEC1] Wrote ", cams_json)


func _run_aa_capture() -> void:
	for p in ProjectSettings.get_property_list():
		var pname: String = str(p.get("name", ""))
		if "anti_aliasing" in pname:
			print("[AA_SETTING] ", pname, " = ", ProjectSettings.get_setting(pname))

	# Captures Candidate A (4x MSAA + FXAA) and Candidate B (4x MSAA + TAA) in motion over grass & character edges
	var out_dir := ProjectSettings.globalize_path(DELIVERABLES_DIR)
	var vp := get_viewport()
	vp.msaa_3d = Viewport.MSAA_4X

	var town := await _spawn_town()
	town.demo_camera_override = true
	town.player.input_locked = true
	var cfg_all := _get_cam_config()
	var grass_start := Vector3(-7.4, town.get_terrain_height(-7.4, 16.8), 16.8)

	# --- Candidate A: 4x MSAA + FXAA (use_taa = false) ---
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	vp.use_taa = false
	_apply_closeup_pose(town, cfg_all["closeup"])
	for _i in range(15):
		await get_tree().process_frame
	await _snap(out_dir.path_join("_tmp_aa_fxaa_closeup.png"))

	# Synchronized grass + character + camera motion for identical comparison frames
	town.player.global_position = grass_start
	town.player.set_facing_yaw(deg_to_rad(135.0))
	town.player.input_locked = false
	town.player.demo_move_dir = Vector2(0.85, -0.25).normalized()
	for _i in range(28):
		await get_tree().process_frame
		var cur_p := town.player.global_position
		town.follow_cam.fov = 38.0
		town.follow_cam.global_position = cur_p + Vector3(0.0, 2.05, 4.6)
		town.follow_cam.look_at(cur_p + Vector3(0.0, 0.72, 0.0), Vector3.UP)
	await _snap(out_dir.path_join("_tmp_aa_fxaa_grass_motion.png"))
	town.player.demo_move_dir = Vector2.ZERO
	town.player.input_locked = true

	# --- Candidate B: 4x MSAA + TAA (screen_space_aa = DISABLED, use_taa = true) ---
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	vp.use_taa = true
	_apply_closeup_pose(town, cfg_all["closeup"])
	for _i in range(15):
		await get_tree().process_frame
	await _snap(out_dir.path_join("_tmp_aa_taa_closeup.png"))

	town.player.global_position = grass_start
	town.player.set_facing_yaw(deg_to_rad(135.0))
	town.player.input_locked = false
	town.player.demo_move_dir = Vector2(0.85, -0.25).normalized()
	for _i in range(28):
		await get_tree().process_frame
		var cur_p := town.player.global_position
		town.follow_cam.fov = 38.0
		town.follow_cam.global_position = cur_p + Vector3(0.0, 2.05, 4.6)
		town.follow_cam.look_at(cur_p + Vector3(0.0, 0.72, 0.0), Vector3.UP)
	await _snap(out_dir.path_join("_tmp_aa_taa_grass_motion.png"))
	town.player.demo_move_dir = Vector2.ZERO
	town.player.input_locked = true


func _run_aa_benchmark(aa_mode: String) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var vp := get_viewport()
	vp.msaa_3d = Viewport.MSAA_4X
	if aa_mode == "taa":
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		vp.use_taa = true
	else:
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		vp.use_taa = false

	var town := await _spawn_town()
	var town_stats := await _bench_scene("town", town, 4.5)
	town.queue_free()
	await get_tree().process_frame

	var bpacked := ResourceLoader.load("res://scenes/battle/battle_scene.tscn") as PackedScene
	var battle := bpacked.instantiate() as BattleController
	add_child(battle)
	var battle_stats := await _bench_scene("battle", null, 4.5)

	var result := {
		"aa_mode": aa_mode,
		"msaa_3d": vp.msaa_3d,
		"screen_space_aa": vp.screen_space_aa,
		"use_taa": vp.use_taa,
		"resolution": "%dx%d" % [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y],
		"town": town_stats,
		"battle": battle_stats
	}
	print("[R3SEC1_AA_BENCH] ", JSON.stringify(result))


func _bench_scene(label: String, town: TownController, duration_sec: float) -> Dictionary:
	await get_tree().create_timer(0.9).timeout
	if label == "town" and town != null and town.player != null:
		town.player.demo_move_dir = Vector2(-0.6, -0.8).normalized()
		town.player.demo_sprint = true

	var elapsed := 0.0
	var min_fps := 99999.0
	var max_fps := 0.0
	var frame_count := 0
	var sum_dc := 0.0
	var sum_prim := 0.0
	var start_us := Time.get_ticks_usec()
	var prev_us := start_us

	while elapsed < duration_sec:
		await get_tree().process_frame
		var now_us := Time.get_ticks_usec()
		var dt := float(now_us - prev_us) / 1000000.0
		prev_us = now_us
		elapsed = float(now_us - start_us) / 1000000.0
		if dt > 0.0001 and frame_count > 2:
			var fps := 1.0 / dt
			min_fps = minf(min_fps, fps)
			max_fps = maxf(max_fps, fps)
		frame_count += 1
		sum_dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		sum_prim += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		if label == "town" and town != null and town.player != null and elapsed > 2.0:
			town.player.demo_move_dir = Vector2(0.5, -0.3).normalized()

	if label == "town" and town != null and town.player != null:
		town.player.demo_move_dir = Vector2.ZERO
		town.player.demo_sprint = false

	var avg_fps := float(frame_count) / maxf(elapsed, 0.01)
	if min_fps > 90000.0:
		min_fps = avg_fps
	return {
		"duration_s": snapped(elapsed, 0.01),
		"frames": frame_count,
		"min_fps": snapped(min_fps, 0.1),
		"avg_fps": snapped(avg_fps, 0.1),
		"max_fps": snapped(max_fps, 0.1),
		"draw_calls": int(round(sum_dc / max(1, frame_count))),
		"primitives": int(round(sum_prim / max(1, frame_count)))
	}


func _run_after() -> void:
	var out_dir := ProjectSettings.globalize_path(DELIVERABLES_DIR)
	var cfg_all := _get_cam_config()
	var town := await _spawn_town()

	var vp := get_viewport()
	print("[R3SEC1_VERIFY] msaa_3d=", vp.msaa_3d, " screen_space_aa=", vp.screen_space_aa, " use_taa=", vp.use_taa, " CAM_DISTANCE=", TownController.CAM_DISTANCE)

	# 1. r3_sec1_after_closeup.png (exact same locked closeup cam as Before)
	town.demo_camera_override = true
	town.player.input_locked = true
	_apply_closeup_pose(town, cfg_all["closeup"])
	for _i in range(8):
		await get_tree().process_frame
	await _snap(out_dir.path_join("r3_sec1_after_closeup.png"))

	# 2. r3_sec1_after_town_cam.png (exact same player pos, new CAM_DISTANCE=8.0m follow cam)
	var b_pitch_rad := deg_to_rad(-float(cfg_all["town_cam_before"]["cam_pitch_deg"]))
	var b_dist := float(cfg_all["town_cam_before"]["cam_distance"])
	var b_pp: Array = cfg_all["town_cam_before"]["player_pos"]
	var b_py := town.get_terrain_height(float(b_pp[0]), float(b_pp[2]))
	var b_cam_pos := Vector3(float(b_pp[0]), b_py + 1.05 + sin(b_pitch_rad) * b_dist, float(b_pp[2]) + cos(b_pitch_rad) * b_dist)
	cfg_all["town_cam_before"]["resolved_cam_pos"] = [snapped(b_cam_pos.x, 0.0001), snapped(b_cam_pos.y, 0.0001), snapped(b_cam_pos.z, 0.0001)]
	var t_cam_pos := _apply_town_cam_pose(town, cfg_all["town_cam_after"])
	cfg_all["town_cam_after"]["resolved_cam_pos"] = [snapped(t_cam_pos.x, 0.0001), snapped(t_cam_pos.y, 0.0001), snapped(t_cam_pos.z, 0.0001)]
	for _i in range(8):
		await get_tree().process_frame
	await _snap(out_dir.path_join("r3_sec1_after_town_cam.png"))

	# 3. Real 8.0m follow-cam vs Dialogue push-in verification shots (Morris & Mia)
	town.demo_camera_override = false
	town.player.input_locked = false
	var morris_front := Vector3(1.6, town.get_terrain_height(1.6, 7.6), 7.6)
	town.player.global_position = morris_front
	town.player.face_toward_point(Vector3(2.8, 0.0, 6.6))
	# Snap camera to desired 8.0m position, then wait frames to prove yaw=0 and smooth framing
	town.follow_cam.global_position = town.player.global_position + Vector3(0.0, 1.05, 0.0) + Vector3(0.0, sin(deg_to_rad(28.0)) * 8.0, cos(deg_to_rad(28.0)) * 8.0)
	town.follow_cam.rotation_degrees = Vector3(-28.0, 0.0, 0.0)
	town.follow_cam.fov = 40.0
	await get_tree().create_timer(0.35).timeout
	await _snap(out_dir.path_join("_tmp_cam_8m_pre_dialogue.png"))

	# Trigger Morris dialogue (line 1) -> dialogue close-up push-in camera lerps in!
	town.trigger_interact()
	await get_tree().create_timer(0.95).timeout
	print("[R3SEC1_VERIFY] Morris dialogue cam_pos=", town.follow_cam.global_position, " fov=", town.follow_cam.fov)
	await _snap(out_dir.path_join("_tmp_cam_dialogue_pushin_morris.png"))

	# Close dialogue and verify camera returns smoothly
	for _l in range(4):
		town.trigger_interact()
		await get_tree().create_timer(0.12).timeout
	await get_tree().create_timer(0.95).timeout
	print("[R3SEC1_VERIFY] Returned 8.0m cam rot=", town.follow_cam.rotation_degrees, " fov=", town.follow_cam.fov)
	await _snap(out_dir.path_join("_tmp_cam_8m_returned.png"))

	# Move near Mia and verify Mia dialogue push-in
	var mia_front := Vector3(10.2, town.get_terrain_height(10.2, 12.6), 12.6)
	town.player.global_position = mia_front
	town.player.face_toward_point(Vector3(12.0, 0.0, 12.8))
	await get_tree().create_timer(0.35).timeout
	town.trigger_interact()
	await get_tree().create_timer(0.95).timeout
	print("[R3SEC1_VERIFY] Mia dialogue cam_pos=", town.follow_cam.global_position, " fov=", town.follow_cam.fov)
	await _snap(out_dir.path_join("_tmp_cam_dialogue_pushin_mia.png"))
	for _l in range(4):
		town.trigger_interact()
		await get_tree().create_timer(0.08).timeout

	# Verify face UV atlas hook on synthetic 4-tile quad + non-face quad
	await _verify_face_atlas_shader_hook(town)

	var cams_json := ProjectSettings.globalize_path(CAMS_JSON_PATH)
	var f := FileAccess.open(cams_json, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(cfg_all, "  "))
		f.close()


func _verify_face_atlas_shader_hook(town: TownController) -> void:
	# Build a 256x256 test image where Row 3 (bottom quarter y in [192..256]) has 4 distinct tile colors
	# and Row 0 (top quarter y in [0..64]) is solid Magenta for non-face UVs.
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.8, 0.2, 0.8, 1.0))
	var tile_colors := [Color(0.95, 0.15, 0.15), Color(0.15, 0.90, 0.25), Color(0.15, 0.45, 0.95), Color(0.95, 0.85, 0.15)]
	for t in range(4):
		img.fill_rect(Rect2i(t * 64, 192, 64, 64), tile_colors[t])
	var tex := ImageTexture.create_from_image(img)

	var test_root := Node3D.new()
	test_root.name = "FaceAtlasHookTest"
	add_child(test_root)

	# Quad 1: Face UV mapped to Row 3 tile 0 [0.05..0.20] x [0.80..0.95] (Blender v in [0.05..0.20])
	var face_mi := MeshInstance3D.new()
	face_mi.name = "FaceQuad"
	var st1 := SurfaceTool.new()
	st1.begin(Mesh.PRIMITIVE_TRIANGLES)
	var f_pts := [Vector3(-0.35, -0.35, 0.0), Vector3(0.05, -0.35, 0.0), Vector3(0.05, 0.35, 0.0), Vector3(-0.35, 0.35, 0.0)]
	var f_uvs := [Vector2(0.05, 0.95), Vector2(0.20, 0.95), Vector2(0.20, 0.80), Vector2(0.05, 0.80)]
	for idx in [0, 3, 2, 0, 2, 1]:
		st1.set_normal(Vector3(0.3, 0.6, 0.74).normalized())
		st1.set_uv(f_uvs[idx])
		st1.add_vertex(f_pts[idx])
	face_mi.mesh = st1.commit()
	var mat1 := StandardMaterial3D.new()
	mat1.albedo_texture = tex
	face_mi.set_surface_override_material(0, mat1)
	test_root.add_child(face_mi)

	# Quad 2: Non-face UV mapped to [0.10..0.22] x [0.10..0.22] (same x<0.25, but y<0.752 -> MUST NOT SHIFT)
	var body_mi := MeshInstance3D.new()
	body_mi.name = "BodyQuad"
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b_pts := [Vector3(0.10, -0.35, 0.0), Vector3(0.50, -0.35, 0.0), Vector3(0.50, 0.35, 0.0), Vector3(0.10, 0.35, 0.0)]
	var b_uvs := [Vector2(0.10, 0.22), Vector2(0.22, 0.22), Vector2(0.22, 0.10), Vector2(0.10, 0.10)]
	for idx in [0, 3, 2, 0, 2, 1]:
		st2.set_normal(Vector3(0.3, 0.6, 0.74).normalized())
		st2.set_uv(b_uvs[idx])
		st2.add_vertex(b_pts[idx])
	body_mi.mesh = st2.commit()
	var mat2 := StandardMaterial3D.new()
	mat2.albedo_texture = tex
	body_mi.set_surface_override_material(0, mat2)
	test_root.add_child(body_mi)

	MaterialStylizer.stylize_node(test_root, "character", false)
	var face_sm := face_mi.get_surface_override_material(0) as ShaderMaterial
	var body_sm := body_mi.get_surface_override_material(0) as ShaderMaterial
	print("[FACE_ATLAS_TEST] auto_detected face enable_face_atlas=", face_sm.get_shader_parameter("enable_face_atlas"), " body enable_face_atlas=", body_sm.get_shader_parameter("enable_face_atlas"))

	town.demo_camera_override = true
	test_root.global_position = Vector3(0.0, 5.0, 5.0)
	town.follow_cam.fov = 34.0
	town.follow_cam.global_position = Vector3(0.0, 5.0, 7.2)
	town.follow_cam.look_at(Vector3(0.0, 5.0, 5.0), Vector3.UP)

	var vp_tex := get_viewport().get_texture()
	var sampled_ok := true
	for e_idx in range(4):
		MaterialStylizer.set_face_expression(test_root, e_idx)
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var snap_img := vp_tex.get_image()
		var face_px := snap_img.get_pixel(860, 540)
		var body_px := snap_img.get_pixel(1100, 540)
		print("[FACE_ATLAS_TEST] expr=", e_idx, " face_px=", face_px, " body_px=", body_px)
		if body_px.r < 0.5 or body_px.b < 0.5 or body_px.g > 0.5:
			sampled_ok = false
		if e_idx == 0 and not (face_px.r > 0.6 and face_px.g < 0.35):
			sampled_ok = false
		elif e_idx == 1 and not (face_px.g > 0.55 and face_px.r < 0.55):
			sampled_ok = false
		elif e_idx == 2 and not (face_px.b > 0.6 and face_px.r < 0.45):
			sampled_ok = false
		elif e_idx == 3 and not (face_px.r > 0.6 and face_px.g > 0.55 and face_px.b < 0.35):
			sampled_ok = false
	print("[FACE_ATLAS_TEST] PASS=", sampled_ok)
	test_root.queue_free()
