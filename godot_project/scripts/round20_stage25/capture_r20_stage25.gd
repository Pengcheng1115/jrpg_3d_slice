extends Node3D

## Round 20 Stage 2.5 Automated Single-Shot Capture & Studio Verification Controller
## Launch via:
##   --scene res://scenes/round20_stage25/c25_plaza_hero.tscn -- --r20-s25-mode=plaza --r20-s25-round=<1|2|3>
##   --scene res://scenes/round20_stage25/c25_plaza_hero.tscn -- --r20-s25-mode=houses_studio

const C25PlazaSceneBuilderScript := preload("res://scripts/round20_stage25/c25_plaza_scene_builder.gd")
const C25GoldenLightingRigScript := preload("res://scripts/round20_stage25/c25_golden_lighting_rig.gd")
const VoxelTownBuilderScript := preload("res://scripts/voxel_r11/voxel_town_builder.gd")

const TARGET_RES := Vector2i(1920, 1080)

var _mode: String = ""
var _round_num: int = 1
var _out_override: String = ""
var _root_dir: String = ""
var _errors: Array[String] = []
var _warnings: Array[String] = []

@onready var scene_builder: C25PlazaSceneBuilderScript = $C25PlazaSceneBuilder
@onready var lighting_rig: C25GoldenLightingRigScript = $C25GoldenLightingRig
@onready var hero_cam: Camera3D = $HeroCamera


func _ready() -> void:
	_parse_args()
	_root_dir = ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	_hide_all_ui_layers()

	if scene_builder == null:
		scene_builder = C25PlazaSceneBuilderScript.new()
		scene_builder.name = "C25PlazaSceneBuilder"
		add_child(scene_builder)
	if lighting_rig == null:
		lighting_rig = C25GoldenLightingRigScript.new()
		lighting_rig.name = "C25GoldenLightingRig"
		add_child(lighting_rig)
	if hero_cam == null:
		hero_cam = Camera3D.new()
		hero_cam.name = "HeroCamera"
		add_child(hero_cam)

	scene_builder.build_scene()
	lighting_rig.setup_rig(hero_cam)

	if _mode.is_empty():
		scene_builder.set_world_visible(true)
		lighting_rig.apply_lighting_mode("c25_golden_hour")
		lighting_rig.apply_hero_camera()
		return

	call_deferred("_run_mode")


func _process(delta: float) -> void:
	if _mode.is_empty() and scene_builder != null:
		scene_builder.update_animations(delta)


func _parse_args() -> void:
	var all_args: PackedStringArray = PackedStringArray()
	all_args.append_array(OS.get_cmdline_args())
	all_args.append_array(OS.get_cmdline_user_args())
	for a in all_args:
		if a.begins_with("--r20-s25-mode="):
			_mode = a.substr("--r20-s25-mode=".length()).strip_edges().to_lower()
		elif a.begins_with("--r20-s25-round="):
			_round_num = clampi(int(a.substr("--r20-s25-round=".length()).strip_edges()), 1, 9)
		elif a.begins_with("--r20-s25-out="):
			_out_override = a.substr("--r20-s25-out=".length()).strip_edges()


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
	var stack: Array[Node] = [get_tree().root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		if cur is CanvasLayer:
			(cur as CanvasLayer).visible = false
		elif cur is Control:
			(cur as Control).visible = false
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
	print("[R20-S25] Starting mode='%s' round=%d window=%s" % [_mode, _round_num, str(win_info)])

	match _mode:
		"plaza":
			await _run_plaza(win_info)
		"houses_studio":
			await _run_houses_studio(win_info)
		_:
			_errors.append("Unknown --r20-s25-mode: '%s'" % _mode)

	if not _errors.is_empty():
		for e in _errors:
			printerr("[R20-S25][ERROR] ", e)
		get_tree().quit(1)
		return
	print("[R20-S25] Completed mode='%s' cleanly." % _mode)
	get_tree().quit(0)


# ---------------------------------------------------------------------------
# Mode 1: C2_03 Single-Shot Plaza Render + 60-Warmup / 120-Frame Perf Sample
# ---------------------------------------------------------------------------
func _run_plaza(win_info: Dictionary) -> void:
	var out_dir := _resolve_out_dir("deliverables/round20_stage25/round%d" % _round_num)
	scene_builder.set_world_visible(true)
	lighting_rig.apply_lighting_mode("c25_golden_hour")
	var cam_meta := lighting_rig.apply_hero_camera()

	# Warmup 60 frames + sample 120 frames = 180 frames; pre-wind rotor so capture lands on 44 deg X-pose
	const WARMUP_FRAMES := 60
	const SAMPLE_FRAMES := 120
	scene_builder.reset_windmill_for_capture(WARMUP_FRAMES + SAMPLE_FRAMES, 1.0 / 60.0, 44.0)
	for _wi in range(WARMUP_FRAMES):
		scene_builder.update_animations(1.0 / 60.0)
		await get_tree().process_frame

	# Sample 120 frames with exact wall-clock microsecond timing
	var fps_samples: Array[float] = []
	var sum_dc := 0.0
	var sum_pr := 0.0
	var total_us := 0
	var prev_us := Time.get_ticks_usec()
	for _si in range(SAMPLE_FRAMES):
		scene_builder.update_animations(1.0 / 60.0)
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
	var avg_dc := int(round(sum_dc / float(fps_samples.size())))
	var avg_pr := int(round(sum_pr / float(fps_samples.size())))

	await _wait_frames(2)
	var shot_name := "plaza_r%d.png" % _round_num
	await _save_viewport_png(out_dir.path_join(shot_name))

	var perf_name := "perf_r%d.json" % _round_num
	_write_json(out_dir.path_join(perf_name), {
		"round": _round_num,
		"stage": "2.5_plaza_polish",
		"mode": "plaza",
		"screenshot": shot_name,
		"warmup_frames": WARMUP_FRAMES,
		"sampled_frames": SAMPLE_FRAMES,
		"avg_fps": snappedf(avg_fps, 0.2),
		"min_fps": snappedf(min_fps, 0.2),
		"p1_fps": snappedf(p1_fps, 0.2),
		"draw_calls": avg_dc,
		"primitives": avg_pr,
		"fov_deg": float(cam_meta.get("fov_deg", C25GoldenLightingRigScript.HERO_CAM_FOV)),
		"window": win_info,
		"camera": cam_meta,
		"lighting": lighting_rig.get_lighting_summary(),
		"asset_load_status": scene_builder.asset_load_status,
		"warnings": _warnings,
		"errors": _errors,
	})
	print("[R20-S25][PLAZA R%d] avg=%.1f min=%.1f p1=%.1f dc=%d prim=%d" % [
		_round_num, avg_fps, min_fps, p1_fps, avg_dc, avg_pr
	])


# ---------------------------------------------------------------------------
# Mode 2: Bright Neutral Studio Lineup of All 6 Route B De-lit Houses
# ---------------------------------------------------------------------------
func _run_houses_studio(win_info: Dictionary) -> void:
	var out_dir := _resolve_out_dir("deliverables/round20_stage25/concepts")
	scene_builder.set_world_visible(false)
	lighting_rig.apply_lighting_mode("studio_neutral")

	var studio := _create_studio_stage(Vector3(0.0, 300.0, 0.0), 38.0, 14.0, 0.50)
	var studio_cam := Camera3D.new()
	studio_cam.name = "HousesStudioCam"
	studio_cam.fov = 26.0
	studio_cam.near = 0.1
	studio_cam.far = 160.0
	studio.add_child(studio_cam)
	studio_cam.current = true

	var specs := scene_builder.get_house_specs()
	var x_positions: Array[float] = [-13.0, -7.8, -2.6, 2.6, 7.8, 13.0]
	var studio_meta: Array[Dictionary] = []

	for idx in range(specs.size()):
		var sp: Dictionary = specs[idx]
		var hid := str(sp["id"])
		var rb_path := str(sp["route_b"])
		var fb_path := str(sp["fallback"])
		var xpos := x_positions[idx] if idx < x_positions.size() else (float(idx) - 2.5) * 5.2

		var inst := C25PlazaSceneBuilderScript.load_glb_node(rb_path)
		var fallback_used := false
		var actual_path := rb_path
		if inst == null:
			fallback_used = true
			actual_path = fb_path
			_warnings.append("houses_studio: missing %s, showing fallback %s" % [rb_path, fb_path])
			inst = C25PlazaSceneBuilderScript.load_glb_node(fb_path)

		if inst != null:
			inst.name = "StudioHouse_%s" % hid
			inst.position = Vector3(xpos, 0.0, 0.0)
			inst.rotation_degrees.y = 0.0
			studio.add_child(inst)
			if fallback_used:
				VoxelTownBuilderScript.apply_voxel_material_standards(inst, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
			else:
				C25PlazaSceneBuilderScript.prepare_route_b_instance(inst)
			C25PlazaSceneBuilderScript.normalize_instance_to_height_and_ground(inst, 4.6)

		studio_meta.append({
			"slot": idx + 1,
			"id": hid,
			"role": str(sp["role"]),
			"route_b_path": rb_path,
			"loaded_path": actual_path,
			"fallback_used": fallback_used,
			"x_pos": xpos,
			"yaw_deg": 0.0,
		})

	studio_cam.global_position = studio.global_position + Vector3(0.0, 3.0, 40.5)
	studio_cam.look_at(studio.global_position + Vector3(0.0, 2.2, 0.0), Vector3.UP)
	await _wait_frames(6)
	await _save_viewport_png(out_dir.path_join("houses_studio.png"))

	_write_json(out_dir.path_join("houses_studio_meta.json"), {
		"round": 20,
		"stage": "2.5_houses_studio",
		"window": win_info,
		"houses": studio_meta,
		"warnings": _warnings,
		"errors": _errors,
	})

	studio.queue_free()
	await get_tree().process_frame


# ---------------------------------------------------------------------------
# Studio & Capture Helpers
# ---------------------------------------------------------------------------
func _create_studio_stage(origin: Vector3, width_m: float, depth_m: float, cell_m: float) -> Node3D:
	var studio := Node3D.new()
	studio.name = "NeutralHousesStudioStage"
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
	print("[R20-S25] Saved %s (%dx%d)" % [out_path, img.get_width(), img.get_height()])
	return img


func _write_json(path: String, payload: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		_errors.append("Failed writing JSON: " + path)
		return
	f.store_string(JSON.stringify(payload, "  "))
	f.close()
	print("[R20-S25] Wrote ", path)
