extends Node3D

## Round 20 Stage 2 Automated Capture & Ceiling Benchmark Controller
## Launch via:
##   --scene res://scenes/round20_stage2/c2_town_stage2.tscn -- --r20-s2-mode=<mode> [--r20-s2-out=<dir>]
## Supported modes: whitebox, ceiling, ab_assets, chibi_chars, walk_video

const C2WhiteboxBuilderScript := preload("res://scripts/round20_stage2/c2_whitebox_builder.gd")
const C2PlazaCeilingRigScript := preload("res://scripts/round20_stage2/c2_plaza_ceiling_rig.gd")
const VoxelTownBuilderScript := preload("res://scripts/voxel_r11/voxel_town_builder.gd")
const VoxelProceduralRigScript := preload("res://scripts/voxel_r11/voxel_procedural_rig.gd")

const TARGET_RES := Vector2i(1920, 1080)

var _mode: String = ""
var _out_override: String = ""
var _root_dir: String = ""
var _errors: Array[String] = []
var _warnings: Array[String] = []

@onready var town_builder: C2WhiteboxBuilderScript = $C2WhiteboxBuilder
@onready var ceiling_rig: C2PlazaCeilingRigScript = $C2PlazaCeilingRig
@onready var follow_cam: Camera3D = $FollowCamera


func _ready() -> void:
	_parse_args()
	_root_dir = ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	_hide_all_ui_layers()

	if town_builder == null:
		town_builder = C2WhiteboxBuilderScript.new()
		town_builder.name = "C2WhiteboxBuilder"
		add_child(town_builder)
	if ceiling_rig == null:
		ceiling_rig = C2PlazaCeilingRigScript.new()
		ceiling_rig.name = "C2PlazaCeilingRig"
		add_child(ceiling_rig)
	if follow_cam == null:
		follow_cam = Camera3D.new()
		follow_cam.name = "FollowCamera"
		add_child(follow_cam)

	town_builder.build_town()
	ceiling_rig.setup_rig(town_builder, follow_cam)

	if _mode.is_empty():
		# Interactive preview mode
		town_builder.set_detail_mode(true)
		town_builder.set_ab_route("HYBRID")
		town_builder.mount_chibi_or_r19_cast(true)
		town_builder.set_cast_visible(true)
		ceiling_rig.apply_lighting_config("cfg4_full_ceiling")
		ceiling_rig.apply_camera_preset("square")
		return

	call_deferred("_run_mode")


func _process(delta: float) -> void:
	if _mode.is_empty() and town_builder != null:
		town_builder.update_animations(delta)


func _parse_args() -> void:
	var all_args: PackedStringArray = PackedStringArray()
	all_args.append_array(OS.get_cmdline_args())
	all_args.append_array(OS.get_cmdline_user_args())
	for a in all_args:
		if a.begins_with("--r20-s2-mode="):
			_mode = a.substr("--r20-s2-mode=".length()).strip_edges().to_lower()
		elif a.begins_with("--r20-s2-out="):
			_out_override = a.substr("--r20-s2-out=".length()).strip_edges()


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
	print("[R20-S2] Starting mode='%s' window=%s" % [_mode, str(win_info)])

	match _mode:
		"whitebox":
			await _run_whitebox(win_info)
		"ceiling":
			await _run_ceiling(win_info)
		"ab_assets":
			await _run_ab_assets(win_info)
		"chibi_chars":
			await _run_chibi_chars(win_info)
		"walk_video":
			await _run_walk_video(win_info)
		_:
			_errors.append("Unknown --r20-s2-mode: '%s'" % _mode)

	if not _errors.is_empty():
		for e in _errors:
			printerr("[R20-S2][ERROR] ", e)
		get_tree().quit(1)
		return
	print("[R20-S2] Completed mode='%s' cleanly." % _mode)
	get_tree().quit(0)


# ---------------------------------------------------------------------------
# Mode 1: Whitebox (5 C2 views incl. orthogonal section + meta.json)
# ---------------------------------------------------------------------------
func _run_whitebox(win_info: Dictionary) -> void:
	var out_dir := _resolve_out_dir("deliverables/round20_stage2/2a_whitebox")
	town_builder.set_detail_mode(false)
	town_builder.set_cast_visible(false)
	town_builder.set_backdrop_visible(true)
	ceiling_rig.apply_lighting_config("cfg1_base")

	var shot_specs := [
		{"preset": "aerial",       "file": "wb_01_aerial.png",       "backdrop": true,  "cfg": "cfg1_base"},
		{"preset": "cliff_walk",   "file": "wb_02_cliff_walk.png",   "backdrop": true,  "cfg": "cfg1_base"},
		{"preset": "square",       "file": "wb_03_square.png",       "backdrop": true,  "cfg": "cfg1_base"},
		{"preset": "bridge_entry", "file": "wb_04_bridge_entry.png", "backdrop": true,  "cfg": "cfg1_base"},
		{"preset": "section",      "file": "wb_05_section.png",      "backdrop": false, "cfg": "section_ortho"},
	]
	var shots_meta: Array[Dictionary] = []
	for sp_v in shot_specs:
		var sp := sp_v as Dictionary
		town_builder.set_backdrop_visible(bool(sp["backdrop"]))
		ceiling_rig.apply_lighting_config(str(sp["cfg"]))
		var cam_meta := ceiling_rig.apply_camera_preset(str(sp["preset"]))
		await _wait_frames(5)
		var fpath := out_dir.path_join(str(sp["file"]))
		await _save_viewport_png(fpath)
		cam_meta["filename"] = str(sp["file"])
		shots_meta.append(cam_meta)

	town_builder.set_backdrop_visible(true)
	_write_json(out_dir.path_join("whitebox_meta.json"), {
		"round": 20,
		"stage": "2a_whitebox",
		"window": win_info,
		"landmarks": town_builder.landmark_meta,
		"shots": shots_meta,
		"warnings": _warnings,
		"errors": _errors,
	})


# ---------------------------------------------------------------------------
# Mode 2: Ceiling Lighting Ladder (cfg1..cfg4: 60 warmup + 120 sampled frames)
# ---------------------------------------------------------------------------
func _run_ceiling(win_info: Dictionary) -> void:
	var out_dir := _resolve_out_dir("deliverables/round20_stage2/2b_ceiling")
	town_builder.set_detail_mode(true)
	town_builder.set_ab_route("A")
	town_builder.set_cast_visible(false)
	town_builder.set_backdrop_visible(true)
	ceiling_rig.apply_camera_preset("square")

	var cfgs: Array[String] = ["cfg1_base", "cfg2_volfog", "cfg3_sdfgi", "cfg4_full_ceiling"]
	var perf_results: Dictionary = {}

	for cfg in cfgs:
		ceiling_rig.apply_lighting_config(cfg)
		# Warmup 60 frames for VolFog & SDFGI cascade convergence
		for _wi in range(60):
			town_builder.update_animations(1.0 / 60.0)
			await get_tree().process_frame

		# Sample 120 frames with exact wall-clock microsecond timing
		var fps_samples: Array[float] = []
		var sum_dc := 0.0
		var sum_pr := 0.0
		var total_us := 0
		var prev_us := Time.get_ticks_usec()
		for _si in range(120):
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
		var min_fps := fps_samples[0]
		var p1_idx := clampi(int(floor(float(fps_samples.size()) * 0.01)), 0, fps_samples.size() - 1)
		var p1_fps := fps_samples[p1_idx]
		var avg_fps := float(fps_samples.size()) / (float(total_us) / 1000000.0)
		var avg_dc := int(round(sum_dc / float(fps_samples.size())))
		var avg_pr := int(round(sum_pr / float(fps_samples.size())))

		await _wait_frames(2)
		var shot_file := "%s.png" % cfg
		await _save_viewport_png(out_dir.path_join(shot_file))

		perf_results[cfg] = {
			"screenshot": shot_file,
			"warmup_frames": 60,
			"sampled_frames": 120,
			"avg_fps": snappedf(avg_fps, 0.2),
			"min_fps": snappedf(min_fps, 0.2),
			"p1_fps": snappedf(p1_fps, 0.2),
			"draw_calls": avg_dc,
			"primitives": avg_pr,
			"volumetric_fog": ceiling_rig.env.volumetric_fog_enabled,
			"sdfgi": ceiling_rig.env.sdfgi_enabled,
			"lamps_enabled": (cfg == "cfg4_full_ceiling"),
		}
		print("[R20-S2][CEILING] %s -> avg=%.1f min=%.1f p1=%.1f dc=%d prim=%d" % [
			cfg, avg_fps, min_fps, p1_fps, avg_dc, avg_pr
		])

	_write_json(out_dir.path_join("ceiling_perf_metrics.json"), {
		"round": 20,
		"stage": "2b_ceiling",
		"window": win_info,
		"camera_preset": "square",
		"configs": perf_results,
		"warnings": _warnings,
		"errors": _errors,
	})


# ---------------------------------------------------------------------------
# Mode 3: A/B Assets Studio Side-by-Side + Plaza Route A vs Route B
# ---------------------------------------------------------------------------
func _run_ab_assets(win_info: Dictionary) -> void:
	var out_dir := _resolve_out_dir("deliverables/round20_stage2/2c_ab_assets")

	# 1. Neutral bright studio side-by-side comparison shots
	town_builder.visible = false
	ceiling_rig.apply_lighting_config("studio_neutral")
	var studio := _create_studio_stage(Vector3(0.0, 300.0, 0.0), 18.0, 12.0, 0.50)
	var studio_cam := Camera3D.new()
	studio_cam.name = "ABStudioCam"
	studio_cam.fov = 28.0
	studio_cam.near = 0.1
	studio_cam.far = 120.0
	studio.add_child(studio_cam)
	studio_cam.current = true

	var pair_specs := [
		{"slot": "house", "file": "ab_pair_house.png", "title": "House", "x_off": 3.4, "target_h": 4.4, "cam_off": Vector3(0.0, 3.2, 14.5), "look_y": 2.1},
		{"slot": "stall", "file": "ab_pair_stall.png", "title": "Market Stall", "x_off": 2.4, "target_h": 2.5, "cam_off": Vector3(0.0, 2.0, 9.5), "look_y": 1.2},
		{"slot": "tree",  "file": "ab_pair_tree.png",  "title": "Plaza Tree", "x_off": 2.6, "target_h": 4.4, "cam_off": Vector3(0.0, 3.0, 12.2), "look_y": 2.1},
	]
	var pair_meta: Array[Dictionary] = []

	for sp_v in pair_specs:
		var sp := sp_v as Dictionary
		var slot := str(sp["slot"])
		var holder := Node3D.new()
		holder.name = "PairHolder_" + slot
		studio.add_child(holder)

		var x_off := float(sp["x_off"])
		var target_h := float(sp["target_h"])

		var a_path := str(C2WhiteboxBuilderScript.FOCUS_ROUTE_A[slot])
		var a_inst := C2WhiteboxBuilderScript.load_glb_node(a_path)
		if a_inst != null:
			a_inst.position = Vector3(-x_off, 0.0, 0.0)
			a_inst.rotation_degrees.y = -20.0
			holder.add_child(a_inst)
			VoxelTownBuilderScript.apply_voxel_material_standards(a_inst, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
			C2WhiteboxBuilderScript.normalize_instance_to_height_and_ground(a_inst, target_h)

		var b_path := str(C2WhiteboxBuilderScript.FOCUS_ROUTE_B[slot])
		var b_inst := C2WhiteboxBuilderScript.load_glb_node(b_path)
		var b_loaded := (b_inst != null)
		if b_loaded:
			b_inst.position = Vector3(x_off, 0.0, 0.0)
			b_inst.rotation_degrees.y = -20.0
			holder.add_child(b_inst)
			C2WhiteboxBuilderScript.prepare_route_b_instance(b_inst)
			C2WhiteboxBuilderScript.normalize_instance_to_height_and_ground(b_inst, target_h)
		else:
			_warnings.append("ab_assets studio: Route B GLB not found yet: %s" % b_path)
			_add_pending_placeholder(holder, Vector3(x_off, 0.0, 0.0), target_h, "Route B Pending")

		var cam_off := sp["cam_off"] as Vector3
		studio_cam.global_position = studio.global_position + cam_off
		studio_cam.look_at(studio.global_position + Vector3(0.0, float(sp["look_y"]), 0.0), Vector3.UP)
		await _wait_frames(5)
		await _save_viewport_png(out_dir.path_join(str(sp["file"])))

		pair_meta.append({
			"slot": slot,
			"file": str(sp["file"]),
			"route_a_path": a_path,
			"route_b_path": b_path,
			"route_b_loaded": b_loaded,
		})
		holder.queue_free()
		await get_tree().process_frame

	studio.queue_free()
	await get_tree().process_frame

	# 2. Main Plaza Route A vs Route B under cfg4_full_ceiling
	town_builder.visible = true
	town_builder.set_detail_mode(true)
	town_builder.set_cast_visible(false)
	town_builder.set_backdrop_visible(true)
	ceiling_rig.apply_lighting_config("cfg4_full_ceiling")
	var cam_meta := ceiling_rig.apply_camera_preset("square")

	town_builder.set_ab_route("A")
	await _wait_frames(35)
	await _save_viewport_png(out_dir.path_join("plaza_route_a.png"))

	town_builder.set_ab_route("B")
	await _wait_frames(35)
	await _save_viewport_png(out_dir.path_join("plaza_route_b.png"))

	_write_json(out_dir.path_join("ab_assets_meta.json"), {
		"round": 20,
		"stage": "2c_ab_assets",
		"window": win_info,
		"studio_pairs": pair_meta,
		"plaza_camera": cam_meta,
		"ab_load_status": town_builder.ab_load_status,
		"warnings": _warnings,
		"errors": _errors,
	})


# ---------------------------------------------------------------------------
# Mode 4: Chibi Characters Studio Front & 3/4 + Live Plaza Chibi Showcase
# ---------------------------------------------------------------------------
func _run_chibi_chars(win_info: Dictionary) -> void:
	var out_dir := _resolve_out_dir("deliverables/round20_stage2/2d_chibi_chars")

	# 1. Studio Front & 3/4 Comparison: R19 (Left) vs R20 2.7-Head Chibi (Right)
	town_builder.visible = false
	ceiling_rig.apply_lighting_config("studio_neutral")
	var studio := _create_studio_stage(Vector3(0.0, 300.0, 0.0), 12.0, 8.0, 0.50)
	var studio_cam := Camera3D.new()
	studio_cam.name = "ChibiStudioCam"
	studio_cam.fov = 26.0
	studio_cam.near = 0.1
	studio_cam.far = 100.0
	studio.add_child(studio_cam)
	studio_cam.current = true

	var lineup_specs := [
		{"id": "aren", "group": "R19",   "path": str(C2WhiteboxBuilderScript.CHAR_CAST_R19["aren"]),   "x": -2.45},
		{"id": "lina", "group": "R19",   "path": str(C2WhiteboxBuilderScript.CHAR_CAST_R19["lina"]),   "x": -1.62},
		{"id": "mia",  "group": "R19",   "path": str(C2WhiteboxBuilderScript.CHAR_CAST_R19["mia"]),    "x": -0.78},
		{"id": "aren", "group": "Chibi", "path": str(C2WhiteboxBuilderScript.CHAR_CAST_CHIBI["aren"]), "x": 0.78},
		{"id": "lina", "group": "Chibi", "path": str(C2WhiteboxBuilderScript.CHAR_CAST_CHIBI["lina"]), "x": 1.62},
		{"id": "mia",  "group": "Chibi", "path": str(C2WhiteboxBuilderScript.CHAR_CAST_CHIBI["mia"]),  "x": 2.45},
	]
	var studio_cast_meta: Array[Dictionary] = []

	for sp_v in lineup_specs:
		var sp := sp_v as Dictionary
		var aid := str(sp["id"])
		var grp := str(sp["group"])
		var target_p := str(sp["path"])
		var inst := C2WhiteboxBuilderScript.load_glb_node(target_p)
		var fallback_used := false
		if inst == null:
			var fb_p := str(C2WhiteboxBuilderScript.CHAR_CAST_R19[aid])
			_warnings.append("chibi_chars studio: missing %s, falling back to %s" % [target_p, fb_p])
			inst = C2WhiteboxBuilderScript.load_glb_node(fb_p)
			fallback_used = true
		if inst == null:
			continue

		var holder := Node3D.new()
		holder.name = "StudioChar_%s_%s" % [grp, aid]
		holder.position = Vector3(float(sp["x"]), 0.0, 0.0)
		studio.add_child(holder)
		holder.add_child(inst)
		VoxelTownBuilderScript.apply_voxel_material_standards(inst, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		_stop_anim_players(inst)

		var rig := VoxelProceduralRigScript.new()
		inst.add_child(rig)
		var rmeta := C2WhiteboxBuilderScript.load_rig_meta(target_p if not fallback_used else str(C2WhiteboxBuilderScript.CHAR_CAST_R19[aid]))
		rig.setup(inst, rmeta)
		rig.reset_foot_locks(holder.global_position)
		rig.set_motion_state("idle")
		rig.update_rig(0.016, holder.global_position, 0.0)

		var aabb := C2WhiteboxBuilderScript.compute_node_aabb(holder)
		if aabb.size.y > 0.01 and absf(aabb.position.y) > 0.002:
			inst.position.y -= aabb.position.y

		studio_cast_meta.append({
			"id": aid,
			"group": grp,
			"requested_path": target_p,
			"fallback_used": fallback_used,
			"height_m": snappedf(aabb.size.y, 0.002),
		})

	# Clean zero-text full-body studio framing with generous margins on left/right/top/bottom
	studio_cam.global_position = studio.global_position + Vector3(0.0, 0.96, 9.6)
	studio_cam.look_at(studio.global_position + Vector3(0.0, 0.80, 0.0), Vector3.UP)
	await _wait_frames(5)
	await _save_viewport_png(out_dir.path_join("chibi_studio_front.png"))

	# 3/4 oblique closeup
	studio_cam.global_position = studio.global_position + Vector3(3.4, 1.48, 9.2)
	studio_cam.look_at(studio.global_position + Vector3(0.0, 0.78, 0.0), Vector3.UP)
	await _wait_frames(5)
	await _save_viewport_png(out_dir.path_join("chibi_studio_3q.png"))

	studio.queue_free()
	await get_tree().process_frame

	# 2. Live Plaza Chibi Showcase under cfg4_full_ceiling
	town_builder.visible = true
	town_builder.set_detail_mode(true)
	town_builder.set_ab_route("B")
	town_builder.mount_chibi_or_r19_cast(true)
	town_builder.set_cast_visible(true)
	town_builder.set_backdrop_visible(true)
	ceiling_rig.apply_lighting_config("cfg4_full_ceiling")

	var aren_rec := town_builder.cast_actors.get("aren", {}) as Dictionary
	var lina_rec := town_builder.cast_actors.get("lina", {}) as Dictionary
	var mia_rec := town_builder.cast_actors.get("mia", {}) as Dictionary
	var start_positions := {
		"aren": Vector3(-2.8, 24.0, 1.8),
		"lina": Vector3(-4.0, 24.0, 1.3),
		"mia":  Vector3(-1.6, 24.0, 1.4),
	}
	for aid_k in start_positions.keys():
		var rec := town_builder.cast_actors.get(aid_k, {}) as Dictionary
		if not rec.is_empty():
			var h := rec["holder"] as Node3D
			var r := rec["rig"] as VoxelProceduralRigScript
			h.position = start_positions[aid_k] as Vector3
			h.rotation.y = deg_to_rad(28.0)
			r.reset_foot_locks(h.global_position)

	# Low-angle plaza hero shot framing Chibi Trio mid-stride in sunlit plaza + Fountain + Uncropped Windmill!
	ceiling_rig.init_follow_camera(Vector3(-0.4, 25.7, 9.2), Vector3(-0.4, 29.4, -7.0), 56.0)
	await _wait_frames(30)

	# Drive 18 walk steps at 1/30s so all 3 are clearly mid-stride with 2-bone IK knee/arm swing
	var walk_vel := Vector3(0.75, 0.0, 1.30)
	var step_dt := 1.0 / 30.0
	for _si in range(18):
		town_builder.update_animations(step_dt)
		for rec in [aren_rec, lina_rec, mia_rec]:
			var rd := rec as Dictionary
			if rd.is_empty():
				continue
			var h := rd["holder"] as Node3D
			var r := rd["rig"] as VoxelProceduralRigScript
			h.position += walk_vel * step_dt
			r.set_motion_state("walk", walk_vel, true)
			r.update_rig(step_dt, h.global_position, h.rotation.y, walk_vel, true)
		await get_tree().process_frame

	await _wait_frames(2)
	await _save_viewport_png(out_dir.path_join("plaza_chibi_live.png"))

	_write_json(out_dir.path_join("chibi_chars_meta.json"), {
		"round": 20,
		"stage": "2d_chibi_chars",
		"window": win_info,
		"studio_cast": studio_cast_meta,
		"plaza_cast_status": town_builder.chibi_load_status,
		"warnings": _warnings,
		"errors": _errors,
	})


# ---------------------------------------------------------------------------
# Mode 5: 10-Second (300-frame @ 30fps) Smooth Walk Video Recording
# ---------------------------------------------------------------------------
func _run_walk_video(win_info: Dictionary) -> void:
	var out_meta_dir := _resolve_out_dir("deliverables/round20_stage2/2e_walk_video")
	var frames_dir := _root_dir.path_join("scratch/r20_s2_walk_frames")
	DirAccess.make_dir_recursive_absolute(frames_dir)

	town_builder.visible = true
	town_builder.set_detail_mode(true)
	town_builder.set_ab_route("HYBRID")
	town_builder.mount_chibi_or_r19_cast(true)
	town_builder.set_cast_visible(true)
	town_builder.set_backdrop_visible(true)
	ceiling_rig.apply_lighting_config("cfg4_full_ceiling")

	var aren_rec := town_builder.cast_actors.get("aren", {}) as Dictionary
	var lina_rec := town_builder.cast_actors.get("lina", {}) as Dictionary
	var mia_rec := town_builder.cast_actors.get("mia", {}) as Dictionary
	if aren_rec.is_empty():
		_errors.append("walk_video: missing Aren actor")
		return

	var aren_h := aren_rec["holder"] as Node3D
	var aren_rig := aren_rec["rig"] as VoxelProceduralRigScript
	var lina_h := lina_rec.get("holder", null) as Node3D
	var lina_rig := lina_rec.get("rig", null) as VoxelProceduralRigScript
	var mia_h := mia_rec.get("holder", null) as Node3D
	var mia_rig := mia_rec.get("rig", null) as VoxelProceduralRigScript

	# Smooth curved promenade path across +24m Main Plaza -> past fountain -> gaze up at +46m Giant Windmill
	var path_pts := [
		Vector3(-4.2, 24.0, 5.2),
		Vector3(-3.8, 24.0, 2.6),
		Vector3(-3.8, 24.0, -0.4),
		Vector3(-2.8, 24.0, -3.6),
		Vector3(-0.6, 24.0, -5.2),
	]
	aren_h.position = path_pts[0]
	aren_h.rotation.y = atan2(path_pts[1].x - path_pts[0].x, path_pts[1].z - path_pts[0].z)
	aren_rig.reset_foot_locks(aren_h.global_position)
	if lina_h != null:
		lina_h.position = path_pts[0] + Vector3(-0.95, 0.0, 0.95)
		lina_h.rotation.y = aren_h.rotation.y
		if lina_rig != null:
			lina_rig.reset_foot_locks(lina_h.global_position)
	if mia_h != null:
		mia_h.position = path_pts[0] + Vector3(0.90, 0.0, 1.05)
		mia_h.rotation.y = aren_h.rotation.y
		if mia_rig != null:
			mia_rig.reset_foot_locks(mia_h.global_position)

	# Initialize FollowCamera smoothly behind Aren overlooking plaza & Giant Windmill (FOV 56 deg)
	var init_cam_pos := aren_h.position + Vector3(-2.6, 2.6, 5.8)
	var init_cam_tgt := aren_h.position + Vector3(2.4, 2.8, -8.5)
	ceiling_rig.init_follow_camera(init_cam_pos, init_cam_tgt, 56.0)

	# Warmup 45 frames for VolFog + SDFGI convergence before frame 0000
	for _wi in range(45):
		town_builder.update_animations(1.0 / 60.0)
		await get_tree().process_frame

	const TOTAL_FRAMES := 300
	const FIXED_DT := 1.0 / 30.0
	var fps_samples: Array[float] = []
	var sum_dc := 0.0
	var sum_pr := 0.0
	var total_us := 0
	var max_foot_drift := 0.0
	var prev_planted: Dictionary = {}
	var prev_us := Time.get_ticks_usec()

	for fi in range(TOTAL_FRAMES):
		var u := float(fi) / float(TOTAL_FRAMES - 1)
		# Walk during u in [0.0, 0.78], decelerate smoothly to stop in [0.78, 1.0] gazing at Giant Windmill
		var move_u := clampf(u / 0.78, 0.0, 1.0)
		# Smooth ease-in-out on move_u
		var eased_u := move_u * move_u * (3.0 - 2.0 * move_u)
		var next_pos := _eval_catmull_spline(path_pts, eased_u)
		var vel := (next_pos - aren_h.position) / FIXED_DT
		var speed := Vector2(vel.x, vel.z).length()
		var moving := speed > 0.08 and u < 0.78

		aren_h.position = next_pos
		var target_yaw := atan2(vel.x, vel.z) if moving else atan2(2.5 - next_pos.x, -18.5 - next_pos.z)
		aren_h.rotation.y = lerp_angle(aren_h.rotation.y, target_yaw, 1.0 - exp(-5.0 * FIXED_DT))

		town_builder.update_animations(FIXED_DT)
		aren_rig.set_motion_state("walk" if moving else "idle", vel, true)
		aren_rig.update_rig(FIXED_DT, aren_h.global_position, aren_h.rotation.y, vel, true)

		# Track Aren planted foot drift for rigorous zero-sliding verification
		var fdbg := aren_rig.get_foot_debug_state()
		for ft_v in (fdbg.get("feet", []) as Array):
			var ft := ft_v as Dictionary
			var fk := str(ft["key"])
			if str(ft["state"]) == "PLANTED":
				var wp := ft["world_pos"] as Vector3
				if prev_planted.has(fk):
					var old_p := prev_planted[fk] as Vector3
					max_foot_drift = maxf(max_foot_drift, Vector2(wp.x - old_p.x, wp.z - old_p.z).length())
				prev_planted[fk] = wp
			else:
				prev_planted.erase(fk)

		# Companions Lina & Mia follow gracefully beside/behind Aren inside the clear 3.6m avenue
		if lina_h != null:
			var l_u := clampf((move_u - 0.05) / 0.95, 0.0, 1.0)
			var l_tgt := _eval_catmull_spline(path_pts, l_u * l_u * (3.0 - 2.0 * l_u)) + Vector3(-0.95, 0.0, 0.95)
			var l_vel := (l_tgt - lina_h.position) / FIXED_DT
			var l_mov := Vector2(l_vel.x, l_vel.z).length() > 0.08 and u < 0.80
			lina_h.position = l_tgt
			lina_h.rotation.y = lerp_angle(lina_h.rotation.y, aren_h.rotation.y, 1.0 - exp(-4.5 * FIXED_DT))
			if lina_rig != null:
				lina_rig.set_motion_state("walk" if l_mov else "idle", l_vel, true)
				lina_rig.update_rig(FIXED_DT, lina_h.global_position, lina_h.rotation.y, l_vel, true)

		if mia_h != null:
			var m_u := clampf((move_u - 0.07) / 0.93, 0.0, 1.0)
			var m_tgt := _eval_catmull_spline(path_pts, m_u * m_u * (3.0 - 2.0 * m_u)) + Vector3(0.90, 0.0, 1.05)
			var m_vel := (m_tgt - mia_h.position) / FIXED_DT
			var m_mov := Vector2(m_vel.x, m_vel.z).length() > 0.08 and u < 0.82
			mia_h.position = m_tgt
			mia_h.rotation.y = lerp_angle(mia_h.rotation.y, aren_h.rotation.y, 1.0 - exp(-4.5 * FIXED_DT))
			if mia_rig != null:
				mia_rig.set_motion_state("walk" if m_mov else "idle", m_vel, true)
				mia_rig.update_rig(FIXED_DT, mia_h.global_position, mia_h.rotation.y, m_vel, true)

		# Smooth damped FollowCamera shifting gently from stroll follow -> gazing up at +46m Giant Windmill
		var gaze_t := smoothstep(0.55, 0.96, u)
		var cam_offset_walk := Vector3(-2.6, 2.55, 5.6)
		var cam_offset_gaze := Vector3(-3.8, 1.95, 5.2)
		var desired_cam_pos := aren_h.position + cam_offset_walk.lerp(cam_offset_gaze, gaze_t)
		var tgt_walk := aren_h.position + Vector3(2.2, 2.6, -8.5)
		var tgt_gaze := Vector3(2.5, 34.8, -16.5)
		var desired_cam_tgt := tgt_walk.lerp(tgt_gaze, gaze_t)
		ceiling_rig.update_follow_camera(desired_cam_pos, desired_cam_tgt, 56.0, FIXED_DT)

		await get_tree().process_frame
		await RenderingServer.frame_post_draw

		var now_us := Time.get_ticks_usec()
		var du := maxi(100, now_us - prev_us)
		prev_us = now_us
		total_us += du
		fps_samples.append(1000000.0 / float(du))
		sum_dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		sum_pr += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)

		var img := get_viewport().get_texture().get_image()
		if img != null and not img.is_empty():
			img.save_png(frames_dir.path_join("frame_%04d.png" % fi))

	fps_samples.sort()
	var avg_fps := float(TOTAL_FRAMES) / (float(total_us) / 1000000.0)
	var p1_idx := clampi(int(floor(float(TOTAL_FRAMES) * 0.01)), 0, TOTAL_FRAMES - 1)
	_write_json(out_meta_dir.path_join("walk_video_meta.json"), {
		"round": 20,
		"stage": "2e_walk_video",
		"window": win_info,
		"frames_dir": frames_dir,
		"frame_pattern": "frame_%04d.png",
		"start_index": 0,
		"end_index": TOTAL_FRAMES - 1,
		"frame_count": TOTAL_FRAMES,
		"fixed_dt_s": FIXED_DT,
		"target_fps": 30,
		"duration_s": 10.0,
		"ab_route": town_builder.ab_route,
		"ab_load_status": town_builder.ab_load_status,
		"chibi_load_status": town_builder.chibi_load_status,
		"aren_total_distance_m": aren_rig.get_foot_debug_state().get("total_distance_m", 0.0),
		"max_planted_foot_xz_drift_m": snappedf(max_foot_drift, 0.0001),
		"render_perf": {
			"avg_fps_with_png_io": snappedf(avg_fps, 0.2),
			"min_fps_with_png_io": snappedf(fps_samples[0], 0.2),
			"p1_fps_with_png_io": snappedf(fps_samples[p1_idx], 0.2),
			"avg_draw_calls": int(round(sum_dc / float(TOTAL_FRAMES))),
			"avg_primitives": int(round(sum_pr / float(TOTAL_FRAMES))),
		},
		"warnings": _warnings,
		"errors": _errors,
	})


# ---------------------------------------------------------------------------
# Studio & Utility Helpers
# ---------------------------------------------------------------------------
func _create_studio_stage(origin: Vector3, width_m: float, depth_m: float, cell_m: float) -> Node3D:
	var studio := Node3D.new()
	studio.name = "NeutralStudioStage"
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


func _add_pending_placeholder(parent: Node3D, pos: Vector3, height_m: float, _label_txt: String) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.6, maxf(1.2, height_m * 0.7), 1.6)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#C9BEB0")
	m.roughness = 0.85
	bm.material = m
	mi.mesh = bm
	mi.position = pos + Vector3(0.0, bm.size.y * 0.5, 0.0)
	parent.add_child(mi)


func _eval_catmull_spline(pts: Array, t_norm: float) -> Vector3:
	if pts.is_empty():
		return Vector3.ZERO
	if pts.size() == 1 or t_norm <= 0.0:
		return pts[0] as Vector3
	if t_norm >= 1.0:
		return pts[pts.size() - 1] as Vector3
	var seg_f := t_norm * float(pts.size() - 1)
	var idx := clampi(int(floor(seg_f)), 0, pts.size() - 2)
	var lt := seg_f - float(idx)
	var p0 := pts[maxi(0, idx - 1)] as Vector3
	var p1 := pts[idx] as Vector3
	var p2 := pts[idx + 1] as Vector3
	var p3 := pts[mini(pts.size() - 1, idx + 2)] as Vector3
	var lt2 := lt * lt
	var lt3 := lt2 * lt
	return 0.5 * (
		(2.0 * p1)
		+ (-p0 + p2) * lt
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * lt2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * lt3
	)


func _stop_anim_players(root: Node) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		if cur is AnimationPlayer:
			(cur as AnimationPlayer).stop()
		for ch in cur.get_children():
			stack.append(ch)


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
	print("[R20-S2] Saved %s (%dx%d)" % [out_path, img.get_width(), img.get_height()])
	return img


func _write_json(path: String, payload: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		_errors.append("Failed writing JSON: " + path)
		return
	f.store_string(JSON.stringify(payload, "  "))
	f.close()
	print("[R20-S2] Wrote ", path)
