extends Node
class_name R24Verifier

## Round 23 Seamless Interiors QA Recorder & Visual Capturer
## Drives ALL walkthroughs and shots strictly through Input.parse_input_event(InputEventKey)
## (ZERO _scripted_enabled overrides, ZERO teleports between rooms during the 90s continuous video).

const H := preload("res://scripts/round24_grand/r24_layout_helpers.gd")
const VoxelTownBuilderScript := preload("res://scripts/voxel_r11/voxel_town_builder.gd")

const VIDEO_FPS := 30
const DT_PHYS := 1.0 / 60.0
const TARGET_VIDEO_FRAMES := 2700
const DYNAMICS_VIDEO_FRAMES := 900

var _town_builder: R24WindbellTownBuilder = null
var _lighting_rig: R24GoldenLightingRig = null
var _hero_cam: Camera3D = null
var _root_dir: String = ""
var _pressed_keys: Dictionary = {}
var _spec: Dictionary = {}


func setup(
	town_builder: R24WindbellTownBuilder,
	lighting_rig: R24GoldenLightingRig,
	hero_cam: Camera3D,
	root_dir: String
) -> void:
	_town_builder = town_builder
	_lighting_rig = lighting_rig
	_hero_cam = hero_cam
	_root_dir = root_dir
	_spec = R24SeamlessBuildingsBuilder.load_hollow_geometry_spec()


# ---------------------------------------------------------------------------
# 0. Round 24 High-Res Showcases (Grand Tavern 6 + Aren 3 + Lookdev 3-Pairs)
# ---------------------------------------------------------------------------
func run_capture_r24_showcases() -> int:
	var pc := _town_builder.player_controller
	var sb := _town_builder.seamless_buildings_builder
	var im := _town_builder.interaction_manager
	if pc == null or sb == null or im == null:
		push_error("[R24Verifier] Missing town_builder subsystems")
		return 10

	var gt_dir := _root_dir.path_join("deliverables/round24/grand_tavern_showcase")
	var aren_dir := _root_dir.path_join("deliverables/round24/aren_showcase")
	var look_dir := _root_dir.path_join("deliverables/round24/lookdev_compare")
	DirAccess.make_dir_recursive_absolute(gt_dir)
	DirAccess.make_dir_recursive_absolute(aren_dir)
	DirAccess.make_dir_recursive_absolute(look_dir)

	var gt_metrics := {}
	var aren_metrics := {}
	var look_metrics := {}
	var saved_ok := true

	_lighting_rig.set_lookdev_r24_enabled(true)
	_lighting_rig.set_tilt_shift_enabled(true)
	_lighting_rig.set_indoor_blend(0.0)
	_ensure_playable_clean(true, false)
	await _wait_frames(8, 6)

	# --- Group 1: Grand Tavern Showcases (HUD ON, real player-POV traversal) ---
	var tav_spec := sb.get_building_spec("plaza_house_02")
	var tav_pose := tav_spec.get("world_pose", {"x": -8.7, "y": 24.0, "z": -18.2, "yaw_deg": 44.0}) as Dictionary
	var tav_yaw := float(tav_pose.get("yaw_deg", 44.0))

	# 01: Sunlit plaza view of 13.6x13.0m Grand Tavern porch, floor-to-ceiling windows & roof dormers
	pc.snap_player_and_camera(_l2w(tav_pose, Vector3(0.0, 0.0, 9.8)), tav_yaw + 180.0, tav_yaw, -9.5, 7.2)
	_step_world_sync(0.05)
	await _settle_real_time(0.35)
	if not await _capture_and_record(gt_dir.path_join("01_grand_tavern_exterior_plaza.png"), gt_metrics, "01_grand_tavern_exterior_plaza"):
		saved_ok = false

	# 02: Walk inside 1F Hall via auto-door -> player-POV showing 4 tables, bar, NPCs & canyon windows
	await _walk_waypoints_real([
		_l2w(tav_pose, Vector3(0.0, 0.12, 5.20)),
		_l2w(tav_pose, Vector3(1.04, 0.12, 2.35)),
	], 0.35, false, 200)
	await _steer_cam_smooth_real(tav_yaw + 8.0, 50)
	await _settle_real_time(0.65)
	if not await _capture_and_record(gt_dir.path_join("02_grand_tavern_1f_hall_vista.png"), gt_metrics, "02_grand_tavern_1f_hall_vista"):
		saved_ok = false

	# 03: Player-POV inside 1F looking NE toward bar counter, Marta, patrons, fireplace, oak stair & windows
	await _walk_real_to(_l2w(tav_pose, Vector3(0.95, 0.12, 0.45)), 0.35, 160, false, -12.0, true)
	await _steer_cam_smooth_real(-12.0, 60)
	await _settle_real_time(0.45)
	if not await _capture_and_record(gt_dir.path_join("03_grand_tavern_1f_bar_hearth.png"), gt_metrics, "03_grand_tavern_1f_bar_hearth"):
		saved_ok = false

	# 04: Climb oak staircase 1F -> 2F -> player-POV showing guest bays, stairwell & giant canyon windows
	await _walk_waypoints_real([
		_l2w(tav_pose, Vector3(1.04, 0.12, 4.10)),
		_l2w(tav_pose, Vector3(2.76, 0.12, 4.10)),
		_l2w(tav_pose, Vector3(2.76, 0.12, 3.48)),
		_l2w(tav_pose, Vector3(2.76, 3.64, -1.42)),
		_l2w(tav_pose, Vector3(2.76, 3.64, -2.40)),
		_l2w(tav_pose, Vector3(1.10, 3.64, -2.20)),
		_l2w(tav_pose, Vector3(0.85, 3.64, 0.65)),
	], 0.36, false, 220)
	await _steer_cam_smooth_real(tav_yaw + 10.0, 60)
	await _settle_real_time(0.50)
	if not await _capture_and_record(gt_dir.path_join("04_grand_tavern_2f_gallery_canyon.png"), gt_metrics, "04_grand_tavern_2f_gallery_canyon"):
		saved_ok = false

	# 05: Step out onto 2F NW Canyon-Overlook Terrace via auto-door -> side-angle over 7-Arch Bridge, Gorge, Wheat & Sunset Mountains
	await _walk_waypoints_real([
		_l2w(tav_pose, Vector3(1.10, 3.64, -2.20)),
		_l2w(tav_pose, Vector3(1.60, 3.64, -3.20)),
		_l2w(tav_pose, Vector3(4.86, 3.64, -3.55)),
		_l2w(tav_pose, Vector3(4.86, 3.64, -5.96)),
		_l2w(tav_pose, Vector3(-4.80, 3.64, -6.05)),
	], 0.35, false, 240)
	await _steer_cam_smooth_real(tav_yaw + 84.0, 50)
	await _settle_real_time(0.45)
	pc.set_active(false)
	if _town_builder.ui_hud != null:
		_town_builder.ui_hud.set_hud_visible(true)
	_lighting_rig.apply_hero_camera(_l2w(tav_pose, Vector3(-0.90, 5.42, -5.75)), Vector3(-56.0, 18.0, -8.5), 56.0, "tavern_balcony")
	await _wait_frames(4, 2)
	if not await _capture_and_record(gt_dir.path_join("05_grand_tavern_2f_canyon_balcony.png"), gt_metrics, "05_grand_tavern_2f_canyon_balcony"):
		saved_ok = false
	pc.set_active(true)
	if pc.player_cam != null:
		pc.player_cam.current = true

	# 06: House 04 preserved 2F (confirming R23 residential house prototype intact)
	var h04_spec := sb.get_building_spec("plaza_house_04")
	var h04_pose := h04_spec.get("world_pose", {"x": 23.8, "y": 24.0, "z": -11.6, "yaw_deg": -82.0}) as Dictionary
	pc.snap_player_and_camera(_l2w(h04_pose, Vector3(-2.60, 3.08, 2.86)), 10.0, -82.0, -14.0, 6.0)
	_step_world_sync(0.05)
	await _wait_frames(4, 4)
	await _walk_waypoints_real([
		_l2w(h04_pose, Vector3(-1.76, 3.08, 2.86)),
		_l2w(h04_pose, Vector3(-1.55, 3.08, 0.70)),
		_l2w(h04_pose, Vector3(-0.70, 3.08, 0.65)),
	], 0.34, false, 160)
	await _steer_cam_smooth_real(-108.0, 50)
	await _settle_real_time(0.60)
	if not await _capture_and_record(gt_dir.path_join("06_house04_preserved_2f.png"), gt_metrics, "06_house04_preserved_2f"):
		saved_ok = false

	_write_json(gt_dir.path_join("grand_tavern_metrics.json"), {
		"resolution": [1920, 1080],
		"shots": gt_metrics,
	})

	# --- Group 2: Task 3 0.02m Aren In-Game Close-Ups ---
	_hide_hud_preserve_lookdev()
	_lighting_rig.set_lookdev_r24_enabled(true)
	_lighting_rig.set_tilt_shift_enabled(true)
	_lighting_rig.set_indoor_blend(0.0)
	var aren_p := Vector3(-2.2, 24.0, 2.4)
	pc.snap_player_and_camera(aren_p, 22.0, 22.0, -10.0, 3.2)
	_step_world_sync(0.05)
	await _wait_frames(6, 6)
	pc.set_active(false)
	pc.set_companions_visible(false)
	pc.set_hero_expression("normal")
	if _hero_cam != null:
		_hero_cam.current = true
	var actual_aren_p := pc.player_body.global_position
	if pc._aren_rig != null:
		pc._aren_rig.set_motion_state("idle", Vector3.ZERO, true)
		pc._aren_rig.reset_foot_locks(actual_aren_p)
		pc._aren_rig.update_rig(0.02, actual_aren_p, 22.0, Vector3.ZERO, true)

	# 2A. Sunlit +24m Plaza Close-Up of New 0.02m Aren (full head-to-boots framing, zero clutter)
	_lighting_rig.apply_hero_camera(actual_aren_p + Vector3(0.66, 0.98, 2.22), actual_aren_p + Vector3(0.0, 0.72, 0.0), 38.0, "aren_closeup")
	await _wait_frames(6, 2)
	if not await _capture_and_record(aren_dir.path_join("aren_02m_plaza_closeup.png"), aren_metrics, "aren_02m_plaza_closeup"):
		saved_ok = false

	# 2B. Old 0.04m vs New 0.02m Side-by-Side In-Game
	var old_aren_root := H.load_glb_node("res://assets/round20_stage2/chars_chibi/voxel_aren_chibi_rigged.glb")
	if old_aren_root != null:
		old_aren_root.name = "OldArenCompareTemp"
		VoxelTownBuilderScript.apply_voxel_material_standards(old_aren_root, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		var old_ab := H.compute_node_aabb(old_aren_root)
		if old_ab.size.y > 0.1:
			var sc_old := 1.50 / old_ab.size.y
			old_aren_root.scale = Vector3.ONE * sc_old
			old_aren_root.position = actual_aren_p + Vector3(-0.98, -old_ab.position.y * sc_old, 0.0)
		else:
			old_aren_root.position = actual_aren_p + Vector3(-0.98, 0.0, 0.0)
		old_aren_root.rotation_degrees.y = 22.0
		_town_builder._actors_root.add_child(old_aren_root)
		_lighting_rig.apply_hero_camera(actual_aren_p + Vector3(-0.36, 1.02, 2.72), actual_aren_p + Vector3(-0.48, 0.72, 0.0), 38.0, "aren_old_vs_new")
		await _wait_frames(6, 2)
		if not await _capture_and_record(aren_dir.path_join("aren_old_vs_new_ingame.png"), aren_metrics, "aren_old_vs_new_ingame"):
			saved_ok = false
		old_aren_root.queue_free()
	else:
		saved_ok = false

	# 2C. 4 Expressions in Real Godot Lighting (2x2 clean grid + raw crops for composer)
	_lighting_rig.apply_hero_camera(actual_aren_p + Vector3(0.28, 1.12, 1.48), actual_aren_p + Vector3(0.0, 0.96, 0.0), 34.0, "aren_4expr")
	var expr_names: Array[String] = ["normal", "happy", "surprised", "angry"]
	var grid_img := Image.create(1920, 1080, false, Image.FORMAT_RGBA8)
	grid_img.fill(Color(0.11, 0.09, 0.08, 1.0))
	for ei in range(expr_names.size()):
		var ex := expr_names[ei]
		pc.set_hero_expression(ex)
		await _wait_frames(4, 2)
		await RenderingServer.frame_post_draw
		var vp := get_viewport()
		if vp != null:
			var full_im := vp.get_texture().get_image()
			if full_im != null and not full_im.is_empty():
				if full_im.get_format() != Image.FORMAT_RGBA8:
					full_im.convert(Image.FORMAT_RGBA8)
				var crop := full_im.get_region(Rect2i(480, 270, 960, 540))
				crop.save_png(aren_dir.path_join("_ingame_expr_%s.png" % ex))
				var dst_x := (ei % 2) * 960
				var dst_y := (ei / 2) * 540
				grid_img.blit_rect(crop, Rect2i(0, 0, 960, 540), Vector2i(dst_x, dst_y))
	var expr_grid_path := aren_dir.path_join("aren_02m_4expr_ingame.png")
	if grid_img.save_png(expr_grid_path) != OK:
		saved_ok = false
	aren_metrics["aren_02m_4expr_ingame"] = _analyze_image_metrics(grid_img)
	pc.set_hero_expression("normal")
	pc.set_companions_visible(true)

	# --- Group 3: Task 4 Lookdev 3-Pair Exact Same-Camera Before/After ---
	var pairs: Array[Dictionary] = [
		{
			"before": "pair1_plaza_before.png",
			"after": "pair1_plaza_after.png",
			"pos": Vector3(13.5, 31.8, 12.5),
			"tgt": Vector3(-2.5, 25.5, -12.0),
			"fov": 52.0,
		},
		{
			"before": "pair2_facade_before.png",
			"after": "pair2_facade_after.png",
			"pos": Vector3(8.5, 32.0, -14.0),
			"tgt": Vector3(9.5, 27.2, -25.5),
			"fov": 44.0,
		},
		{
			"before": "pair3_harbor_canyon_before.png",
			"after": "pair3_harbor_canyon_after.png",
			"pos": Vector3(22.0, 14.5, 58.0),
			"tgt": Vector3(-16.0, 2.5, 30.0),
			"fov": 54.0,
		},
	]
	for pspec in pairs:
		_lighting_rig.apply_hero_camera(pspec["pos"] as Vector3, pspec["tgt"] as Vector3, float(pspec["fov"]), "lookdev")
		_hide_hud_preserve_lookdev()
		_lighting_rig.set_lookdev_r24_enabled(false)
		await _wait_frames(5, 2)
		var b_name := str(pspec["before"])
		if not await _capture_and_record(look_dir.path_join(b_name), look_metrics, b_name.get_basename()):
			saved_ok = false

		_lighting_rig.set_lookdev_r24_enabled(true)
		_lighting_rig.set_tilt_shift_enabled(true)
		await _wait_frames(5, 2)
		var a_name := str(pspec["after"])
		if not await _capture_and_record(look_dir.path_join(a_name), look_metrics, a_name.get_basename()):
			saved_ok = false

	_write_json(look_dir.path_join("lookdev_metrics.json"), {
		"resolution": [1920, 1080],
		"shots": look_metrics,
	})
	_release_all_keys()
	print("[R24 SHOWCASES] saved_all=%s grand_tavern=%d aren=%d lookdev=%d" % [
		str(saved_ok), gt_metrics.size(), aren_metrics.size(), look_metrics.size()
	])
	return 0 if saved_ok else 1


# ---------------------------------------------------------------------------
# 0B. Round 24 30-Second Living World Dynamics Video (1280x720, 30fps, 900f)
# ---------------------------------------------------------------------------
func run_record_r24_dynamics_30s() -> int:
	var pc := _town_builder.player_controller
	if pc == null:
		push_error("[R24Verifier] Missing player_controller for 30s dynamics recording")
		return 10

	var frames_dir := _root_dir.path_join("scratch/r24_dynamics_frames")
	DirAccess.make_dir_recursive_absolute(frames_dir)
	_clear_frame_files(frames_dir)

	_town_builder.set_process(false)
	_town_builder.set_physics_process(false)
	pc.set_manual_physics_only(true)
	pc.set_active(false)
	_hide_hud_preserve_lookdev()

	_lighting_rig.set_lookdev_r24_enabled(true)
	_lighting_rig.set_tilt_shift_enabled(true)
	_lighting_rig.set_indoor_blend(0.0)
	if _hero_cam != null:
		_hero_cam.current = true

	# Park Aren & companions neatly near fountain so they breathe naturally in Scene 1
	pc.snap_player_and_camera(Vector3(-3.2, 24.0, -1.8), 22.0, 22.0, -12.0, 6.0)
	if _hero_cam != null:
		_hero_cam.current = true
	if pc._aren_rig != null:
		pc._aren_rig.set_motion_state("idle", Vector3.ZERO, true)
		pc._aren_rig.reset_foot_locks(pc.player_body.global_position)

	const DT_REC := 1.0 / 30.0
	var scenes: Array[Dictionary] = [
		{
			"id": "01_plaza_living_world",
			"label": "+24m 主广场：喷泉水柱与白鸽、飘扬彩旗晾衣绳、风车与酒馆炊烟",
			"frames": 225,
			"pos_a": Vector3(13.8, 31.6, 14.8),
			"pos_b": Vector3(3.2, 30.5, 13.8),
			"tgt_a": Vector3(-1.5, 25.8, -9.5),
			"tgt_b": Vector3(-2.6, 26.5, -13.2),
			"fov": 52.0,
		},
		{
			"id": "02_cliff_waterfall",
			"label": "半山悬崖瀑布：高速奔涌水流、底部滚滚水雾与弹跳溅射水珠",
			"frames": 225,
			"pos_a": Vector3(24.5, 22.8, 24.5),
			"pos_b": Vector3(20.5, 5.2, 27.5),
			"tgt_a": Vector3(22.0, 17.0, 11.2),
			"tgt_b": Vector3(22.0, 2.2, 14.8),
			"fov": 50.0,
		},
		{
			"id": "03_harbor_waterwheel",
			"label": "0m 河港水道：粼粼金光浪花、岸边白沫、16叶片水车与盘旋海鸥",
			"frames": 225,
			"pos_a": Vector3(-36.5, 7.2, 32.5),
			"pos_b": Vector3(-38.0, 13.0, 54.0),
			"tgt_a": Vector3(-28.0, 2.8, 19.5),
			"tgt_b": Vector3(-10.0, 3.0, 42.0),
			"fov": 54.0,
		},
		{
			"id": "04_wheat_canyon_overlook",
			"label": "西麦田与七孔峡谷：阵风麦浪滚滚、松林摇曳与七孔长桥飞鸟",
			"frames": 225,
			"pos_a": Vector3(-36.0, 22.0, 32.0),
			"pos_b": Vector3(-46.0, 26.0, 20.0),
			"tgt_a": Vector3(-62.0, 13.0, -4.0),
			"tgt_b": Vector3(-75.0, 15.5, -16.0),
			"fov": 54.0,
		},
	]

	var fidx := 0
	var black_frames := 0
	var min_luma := 1.0
	var seg_meta: Array[Dictionary] = []

	for sc in scenes:
		var n_f := int(sc["frames"])
		var f0 := fidx
		var pos_a := sc["pos_a"] as Vector3
		var pos_b := sc["pos_b"] as Vector3
		var tgt_a := sc["tgt_a"] as Vector3
		var tgt_b := sc["tgt_b"] as Vector3
		var fov := float(sc["fov"])

		for li in range(n_f):
			var t := float(li) / float(maxi(1, n_f - 1))
			var sm := t * t * (3.0 - 2.0 * t)
			var cpos := pos_a.lerp(pos_b, sm)
			var ctgt := tgt_a.lerp(tgt_b, sm)
			_lighting_rig.apply_hero_camera(cpos, ctgt, fov, str(sc["id"]))

			_town_builder.update_animations(DT_REC)
			if _town_builder.links_builder != null:
				_town_builder.links_builder.step_physics_animations(DT_REC)
			if pc._aren_rig != null and pc.player_body != null:
				pc._aren_rig.update_rig(DT_REC, pc.player_body.global_position, pc.player_body.rotation_degrees.y, Vector3.ZERO, true)
			for c in pc.companions:
				var crig := c.get("rig", null) as VoxelProceduralRig
				var cb := c.get("body", null) as Node3D
				if crig != null and cb != null and cb.visible:
					crig.update_rig(DT_REC, cb.global_position, cb.rotation_degrees.y, Vector3.ZERO, true)

			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var vp := get_viewport()
			if vp != null:
				var img := vp.get_texture().get_image()
				if img != null and not img.is_empty():
					img.save_jpg(frames_dir.path_join("frame_%05d.jpg" % fidx), 0.90)
					var ml := _fast_mean_luma(img, 16)
					min_luma = minf(min_luma, ml)
					if ml < 0.04:
						black_frames += 1
			fidx += 1

		seg_meta.append({
			"id": str(sc["id"]),
			"label": str(sc["label"]),
			"start_frame": f0,
			"end_frame": fidx - 1,
			"duration_s": snappedf(float(n_f) / float(VIDEO_FPS), 0.02),
		})

	pc.set_manual_physics_only(false)
	_town_builder.set_physics_process(true)
	_town_builder.set_process(true)

	var lw_summary := {}
	if _town_builder.living_world_manager != null and _town_builder.living_world_manager.has_method("get_living_world_summary"):
		lw_summary = _town_builder.living_world_manager.get_living_world_summary()

	var meta_path := _root_dir.path_join("deliverables/round24/r24_dynamics_demo_30s_meta.json")
	_write_json(meta_path, {
		"mode": "record_r24_dynamics_30s",
		"fps": VIDEO_FPS,
		"resolution": [1280, 720],
		"total_frames": fidx,
		"duration_sec": snappedf(float(fidx) / float(VIDEO_FPS), 0.02),
		"frames_dir": frames_dir,
		"segments_count": seg_meta.size(),
		"segments": seg_meta,
		"black_frame_count": black_frames,
		"min_frame_luma": snappedf(min_luma, 0.004),
		"living_world_summary": lw_summary,
	})
	print("[R24 DYNAMICS_30S] frames=%d (%.2fs) black=%d min_luma=%.3f -> %s" % [
		fidx, float(fidx) / float(VIDEO_FPS), black_frames, min_luma, meta_path
	])
	return 0 if (fidx == DYNAMICS_VIDEO_FRAMES and black_frames == 0) else 1


func _hide_hud_preserve_lookdev() -> void:
	_town_builder.set_playable_active(false)
	if _town_builder.player_controller != null:
		_town_builder.player_controller.set_hud_visible(false)
		_town_builder.player_controller.set_key_hud_visible(false)
	if _town_builder.interaction_manager != null:
		_town_builder.interaction_manager.hide_all_interaction_ui()
	var stack: Array[Node] = [get_tree().root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		if cur.has_method("set_hud_visible"):
			cur.call("set_hud_visible", false)
		if cur is CanvasLayer and str(cur.name) != "R24LookdevPostLayer":
			(cur as CanvasLayer).visible = false
		for ch in cur.get_children():
			stack.append(ch)


# ---------------------------------------------------------------------------
# 1. Capture 11 Entry/Exit Before-After Shots + 6 Player-POV Interior Shots (1920x1080)
# ---------------------------------------------------------------------------
func run_capture_r23_shots() -> int:
	var pc := _town_builder.player_controller
	var sb := _town_builder.seamless_buildings_builder
	var im := _town_builder.interaction_manager
	if pc == null or sb == null or im == null:
		push_error("[R24Verifier] Missing town_builder subsystems")
		return 10

	var ee_dir := _root_dir.path_join("deliverables/round23/entry_exit_compare")
	var pov_dir := _root_dir.path_join("deliverables/round23/interior_shots")
	DirAccess.make_dir_recursive_absolute(ee_dir)
	DirAccess.make_dir_recursive_absolute(pov_dir)

	_ensure_playable_clean(true, false)
	await _wait_frames(6, 6)

	var metrics_out := {}
	var saved_ok := true

	# --- A. Morningwind Tavern (plaza_house_02) ---
	var tav_spec := sb.get_building_spec("plaza_house_02")
	var tav_pose := tav_spec.get("world_pose", {"x": -1.0, "y": 24.0, "z": -25.4, "yaw_deg": 6.0}) as Dictionary

	# 01: Outside Tavern 1F door (walk up with real keys from plaza, door closed/opening)
	var tav_start_w := _l2w(tav_pose, Vector3(0.0, 0.0, 6.2))
	pc.snap_player_and_camera(tav_start_w, 186.0, 6.0, -13.0, 6.0)
	_step_world_sync(0.05)
	await _wait_frames(4, 4)
	await _walk_real_to(_l2w(tav_pose, Vector3(0.0, 0.0, 4.45)), 0.35, 110, false, 6.0)
	await _wait_frames(6, 6)
	if not await _capture_and_record(ee_dir.path_join("01_tavern_1f_before_enter.png"), metrics_out, "01_tavern_1f_before_enter"):
		saved_ok = false

	# 02: Walk straight through auto-opening 1F front door -> wait 0.65s for 0.50s XC2 camera blend
	await _walk_real_to(_l2w(tav_pose, Vector3(0.35, 0.12, 1.50)), 0.35, 160, false, 6.0)
	await _settle_real_time(0.65)
	if not await _capture_and_record(ee_dir.path_join("02_tavern_1f_after_enter.png"), metrics_out, "02_tavern_1f_after_enter"):
		saved_ok = false

	# Tavern Player-POV 01: 1F Hall (table, fireplace, bar counter, companions)
	await _walk_real_to(_l2w(tav_pose, Vector3(0.55, 0.12, 0.70)), 0.35, 110, false, 24.0)
	await _steer_cam_smooth_real(24.0, 45)
	await _settle_real_time(0.35)
	if not await _capture_and_record(pov_dir.path_join("tavern_pov_01_1f_hall.png"), metrics_out, "tavern_pov_01_1f_hall"):
		saved_ok = false

	# Tavern Player-POV 02: 1F Bar & East Staircase
	await _walk_real_to(_l2w(tav_pose, Vector3(-0.35, 0.12, -0.15)), 0.32, 120, false, -32.0)
	await _steer_cam_smooth_real(-32.0, 45)
	await _settle_real_time(0.35)
	if not await _capture_and_record(pov_dir.path_join("tavern_pov_02_1f_bar_stair.png"), metrics_out, "tavern_pov_02_1f_bar_stair"):
		saved_ok = false

	# Walk up Tavern interior stair 1F -> 2F
	await _walk_waypoints_real([
		_l2w(tav_pose, Vector3(1.10, 0.12, 1.95)),
		_l2w(tav_pose, Vector3(2.68, 0.12, 2.05)),
		_l2w(tav_pose, Vector3(2.68, 3.08, -1.92)),
		_l2w(tav_pose, Vector3(2.58, 3.08, -2.28)),
		_l2w(tav_pose, Vector3(0.55, 3.08, -2.25)),
		_l2w(tav_pose, Vector3(-0.35, 3.08, 0.25)),
	], 0.40, false, 180)

	# Tavern Player-POV 03: 2F Guestroom & See-Through Windows
	await _steer_cam_smooth_real(32.0, 50)
	await _settle_real_time(0.45)
	if not await _capture_and_record(pov_dir.path_join("tavern_pov_03_2f_guestroom_window.png"), metrics_out, "tavern_pov_03_2f_guestroom_window"):
		saved_ok = false

	# 03: Tavern 2F Inside approaching 2F balcony door
	await _walk_real_to(_l2w(tav_pose, Vector3(0.0, 3.08, 1.55)), 0.35, 110, false, 6.0)
	await _steer_cam_smooth_real(6.0, 40)
	await _settle_real_time(0.35)
	if not await _capture_and_record(ee_dir.path_join("03_tavern_2f_inside.png"), metrics_out, "03_tavern_2f_inside"):
		saved_ok = false

	# 04: Walk out onto 2F front balcony -> look over +24m plaza, market stalls & sunset sky (zero corner post occlusion)
	await _walk_real_to(_l2w(tav_pose, Vector3(0.0, 3.08, 3.46)), 0.30, 120, false, 6.0)
	await _walk_real_to(_l2w(tav_pose, Vector3(1.55, 3.08, 3.46)), 0.32, 120, false, 78.0)
	await _steer_cam_smooth_real(78.0, 65)
	await _settle_real_time(0.65)
	if not await _capture_and_record(ee_dir.path_join("04_tavern_2f_balcony_outside.png"), metrics_out, "04_tavern_2f_balcony_outside"):
		saved_ok = false

	# Walk back inside 2F -> down interior stair -> 1F near front door for before/after exit
	await _steer_cam_smooth_real(6.0, 60)
	await _walk_waypoints_real([
		_l2w(tav_pose, Vector3(0.0, 3.08, 3.46)),
		_l2w(tav_pose, Vector3(0.0, 3.08, 1.80)),
		_l2w(tav_pose, Vector3(0.55, 3.08, -2.25)),
		_l2w(tav_pose, Vector3(2.58, 3.08, -2.28)),
		_l2w(tav_pose, Vector3(2.68, 3.08, -1.88)),
		_l2w(tav_pose, Vector3(2.68, 0.12, 2.05)),
		_l2w(tav_pose, Vector3(0.25, 0.12, 1.75)),
	], 0.40, false, 180)
	await _steer_cam_smooth_real(168.0, 75)
	await _settle_real_time(0.55)
	if not await _capture_and_record(ee_dir.path_join("05_tavern_1f_before_exit.png"), metrics_out, "05_tavern_1f_before_exit"):
		saved_ok = false

	# 06: Walk straight out Tavern 1F front door onto +24m plaza
	await _walk_real_to(_l2w(tav_pose, Vector3(0.0, 0.0, 4.90)), 0.35, 130, false, 168.0)
	await _steer_cam_smooth_real(24.0, 65)
	await _settle_real_time(0.65)
	if not await _capture_and_record(ee_dir.path_join("06_tavern_1f_after_exit.png"), metrics_out, "06_tavern_1f_after_exit"):
		saved_ok = false

	# --- B. East Plaza 2F-Balcony House (plaza_house_04) ---
	var h04_spec := sb.get_building_spec("plaza_house_04")
	var h04_pose := h04_spec.get("world_pose", {"x": 23.8, "y": 24.0, "z": -11.6, "yaw_deg": -82.0}) as Dictionary

	# Start on House 04 exterior stair foot -> climb up onto wrap-around 2F balcony -> front 2F balcony
	pc.snap_player_and_camera(_l2w(h04_pose, Vector3(3.56, 0.0, 3.20)), 98.0, -82.0, -13.0, 6.0)
	_step_world_sync(0.05)
	await _wait_frames(4, 4)
	await _walk_waypoints_real([
		_l2w(h04_pose, Vector3(3.56, 0.24, 2.28)),
		_l2w(h04_pose, Vector3(3.56, 2.48, -1.64)),
		_l2w(h04_pose, Vector3(3.56, 2.48, -2.55)),
		_l2w(h04_pose, Vector3(2.64, 2.48, -2.55)),
		_l2w(h04_pose, Vector3(2.64, 2.48, -1.68)),
		_l2w(h04_pose, Vector3(2.64, 3.08, -0.88)),
		_l2w(h04_pose, Vector3(2.64, 3.08, 2.86)),
		_l2w(h04_pose, Vector3(-0.70, 3.08, 2.86)),
		_l2w(h04_pose, Vector3(-1.76, 3.08, 2.86)),
	], 0.34, false, 180)
	await _steer_cam_smooth_real(-82.0, 65)
	await _settle_real_time(0.45)
	if not await _capture_and_record(ee_dir.path_join("07_house04_2f_balcony_before_enter.png"), metrics_out, "07_house04_2f_balcony_before_enter"):
		saved_ok = false

	# 08: Walk through auto-opening 2F balcony door into 2F bedroom
	await _walk_real_to(_l2w(h04_pose, Vector3(-1.60, 3.08, 0.80)), 0.34, 130, false, -82.0)
	await _settle_real_time(0.65)
	if not await _capture_and_record(ee_dir.path_join("08_house04_2f_after_enter.png"), metrics_out, "08_house04_2f_after_enter"):
		saved_ok = false

	# House 04 Player-POV 01: 2F Entry Bedroom
	await _walk_real_to(_l2w(h04_pose, Vector3(-0.70, 3.08, 0.65)), 0.32, 100, false, -108.0)
	await _steer_cam_smooth_real(-108.0, 45)
	await _settle_real_time(0.35)
	if not await _capture_and_record(pov_dir.path_join("house04_pov_01_2f_entry_bedroom.png"), metrics_out, "house04_pov_01_2f_entry_bedroom"):
		saved_ok = false

	# House 04 Player-POV 02: 2F Window & Stairway
	await _walk_real_to(_l2w(h04_pose, Vector3(0.0, 3.08, 0.10)), 0.32, 100, false, 48.0)
	await _steer_cam_smooth_real(48.0, 65)
	await _settle_real_time(0.45)
	if not await _capture_and_record(pov_dir.path_join("house04_pov_02_2f_window_stair.png"), metrics_out, "house04_pov_02_2f_window_stair"):
		saved_ok = false

	# Walk to NW stair top -> down interior stair -> 1F living room
	await _steer_cam_smooth_real(-82.0, 55)
	await _walk_waypoints_real([
		_l2w(h04_pose, Vector3(-2.68, 3.08, -0.35)),
		_l2w(h04_pose, Vector3(-2.68, 3.08, -1.78)),
		_l2w(h04_pose, Vector3(-2.24, 3.08, -1.78)),
		_l2w(h04_pose, Vector3(1.20, 0.12, -1.78)),
		_l2w(h04_pose, Vector3(1.20, 0.12, -0.45)),
		_l2w(h04_pose, Vector3(-0.55, 0.12, -0.25)),
	], 0.35, false, 180)

	# House 04 Player-POV 03: 1F Living Room & Door
	await _steer_cam_smooth_real(80.0, 65)
	await _settle_real_time(0.45)
	if not await _capture_and_record(pov_dir.path_join("house04_pov_03_1f_living_door.png"), metrics_out, "house04_pov_03_1f_living_door"):
		saved_ok = false

	# 09: House 04 1F Before Exit
	await _walk_real_to(_l2w(h04_pose, Vector3(-0.56, 0.12, 1.35)), 0.32, 110, false, 98.0)
	await _steer_cam_smooth_real(98.0, 40)
	await _settle_real_time(0.35)
	if not await _capture_and_record(ee_dir.path_join("09_house04_1f_before_exit.png"), metrics_out, "09_house04_1f_before_exit"):
		saved_ok = false

	# 10: Walk straight out House 04 1F front door onto +24m plaza
	await _walk_real_to(_l2w(h04_pose, Vector3(-0.56, 0.0, 4.25)), 0.35, 120, false, 98.0)
	await _steer_cam_smooth_real(-60.0, 70)
	await _settle_real_time(0.65)
	if not await _capture_and_record(ee_dir.path_join("10_house04_1f_after_exit.png"), metrics_out, "10_house04_1f_after_exit"):
		saved_ok = false

	# --- C. Locked Door Close-Up with 「门锁着」 UI Prompt ---
	var ld_target := Vector3(20.88, 24.0, 1.20)
	if _town_builder.locked_doors_builder != null:
		for ld in _town_builder.locked_doors_builder.get_locked_doors():
			if str(ld.get("building_id", "")) == "plaza_house_05":
				var tw := ld.get("trigger_world", ld_target) as Vector3
				ld_target = Vector3(tw.x, 24.0, tw.z)
				break
	await _walk_waypoints_real([
		Vector3(19.6, 24.0, -4.5),
		Vector3(19.9, 24.0, 0.8),
		ld_target + Vector3(-0.35, 0.0, 0.38),
	], 0.35, false, 180)
	await _steer_cam_smooth_real(-54.0, 60)
	await _settle_real_time(0.45)
	if not await _capture_and_record(ee_dir.path_join("11_locked_door_prompt.png"), metrics_out, "11_locked_door_prompt"):
		saved_ok = false

	_write_json(ee_dir.path_join("entry_exit_metrics.json"), {
		"mode": "capture_r23_shots",
		"resolution": [1920, 1080],
		"shots_saved_all": saved_ok,
		"shots": metrics_out,
	})
	_release_all_keys()
	print("[R23 CAPTURE_SHOTS] saved_all=%s count=%d -> %s" % [str(saved_ok), metrics_out.size(), ee_dir])
	return 0 if saved_ok else 1


# ---------------------------------------------------------------------------
# 2. Continuous 90-Second Real-Key Walkthrough Video (1280x720, 30 FPS, ~2700f)
# ---------------------------------------------------------------------------
func run_record_r23_90s_video() -> int:
	var pc := _town_builder.player_controller
	var sb := _town_builder.seamless_buildings_builder
	var im := _town_builder.interaction_manager
	if pc == null or sb == null or im == null:
		push_error("[R24Verifier] Missing subsystems for 90s recording")
		return 10

	var frames_dir := _root_dir.path_join("scratch/r23_walkthrough_frames")
	DirAccess.make_dir_recursive_absolute(frames_dir)
	_clear_frame_files(frames_dir)

	var tav_spec := sb.get_building_spec("plaza_house_02")
	var tav_pose := tav_spec.get("world_pose", {"x": -1.0, "y": 24.0, "z": -25.4, "yaw_deg": 6.0}) as Dictionary
	var h04_spec := sb.get_building_spec("plaza_house_04")
	var h04_pose := h04_spec.get("world_pose", {"x": 23.8, "y": 24.0, "z": -11.6, "yaw_deg": -82.0}) as Dictionary

	var locked_h05_trig := Vector3(20.88, 24.0, 1.20)
	if _town_builder.locked_doors_builder != null:
		for ld in _town_builder.locked_doors_builder.get_locked_doors():
			if str(ld.get("building_id", "")) == "plaza_house_05":
				var tw := ld.get("trigger_world", locked_h05_trig) as Vector3
				locked_h05_trig = Vector3(tw.x, 24.0, tw.z)
				break

	_ensure_playable_clean(true, true)
	pc.set_manual_physics_only(true)
	_town_builder.set_physics_process(false)
	pc.set_scripted_keys(false)

	# Single continuous starting point on +24m Plaza facing Morningwind Tavern (NO teleports after Frame 0!)
	var start_pos := _l2w(tav_pose, Vector3(0.2, 0.0, 10.6))
	pc.snap_player_and_camera(start_pos, 186.0, 6.0, -14.0, 6.0)
	pc.place_party_triangle_formation(pc.player_body.global_position, 186.0)
	_step_world_sync(0.05)

	var state := _init_video_state(frames_dir)

	# Seg 1 (~8.5s): Plaza start facing Morningwind Tavern + scenic Q/R camera sweeps
	pc.set_key_hud_action("1/10 +24m广场 · 面向晨风酒馆外立面")
	var s1_f0 := int(state["fidx"])
	await _rec_idle(state, 75)
	await _rec_pan_q_r(state, 34.0, 48)
	await _rec_idle(state, 22)
	await _rec_pan_q_r(state, -20.0, 56)
	await _rec_idle(state, 24)
	await _rec_pan_q_r(state, 6.0, 38)
	await _rec_idle(state, 40)
	_push_seg(state, "01_plaza_exterior_approach", "面向晨风酒馆外立面", s1_f0)

	# Seg 2 (~7.0s): Walk straight through auto-opening 1F door (ZERO E press) + 0.50s XC2 camera blend
	pc.set_key_hud_action("2/10 无按键自动开门进入酒馆1F · 0.50s丝滑转镜")
	var s2_f0 := int(state["fidx"])
	await _rec_walk_to(state, _l2w(tav_pose, Vector3(0.15, 0.0, 5.20)), 0.35, 90, false, true, 6.0)
	await _rec_pan_q_r(state, 24.0, 26)
	await _rec_pan_q_r(state, 6.0, 26)
	await _rec_idle(state, 18)
	await _rec_walk_to(state, _l2w(tav_pose, Vector3(0.10, 0.12, 3.60)), 0.35, 80, false, true, 6.0)
	await _rec_walk_to(state, _l2w(tav_pose, Vector3(0.45, 0.12, 1.35)), 0.35, 80, false, true, 6.0)
	await _rec_idle(state, 105) # Show full 0.50s camera transition, 2F/roof hide, cutaway front wall
	_push_seg(state, "02_tavern_1f_auto_enter", "自动开门进入酒馆1F与XC2转镜", s2_f0)

	# Seg 3 (~18.5s): Tour Tavern 1F hall (banquet/fireplace/bar) -> press E once to talk to Marta & advance/close -> companions inside
	pc.set_key_hud_action("3/10 游览1F大堂 · [E]对话老板娘玛塔 · 展示同伴")
	var s3_f0 := int(state["fidx"])
	await _rec_walk_to(state, _l2w(tav_pose, Vector3(-1.15, 0.12, 0.85)), 0.35, 70, false, true, 28.0)
	await _rec_pan_q_r(state, 46.0, 42) # Admire hearth & banquet table
	await _rec_idle(state, 52)
	await _rec_walk_to(state, _l2w(tav_pose, Vector3(-1.15, 0.12, -0.45)), 0.35, 70, false, true, 28.0)
	await _rec_pan_q_r(state, 8.0, 35)
	await _rec_idle(state, 32)
	await _rec_walk_to(state, _l2w(tav_pose, Vector3(-0.35, 0.12, -0.20)), 0.30, 80, false, true, -10.0)
	await _rec_pan_q_r(state, -18.0, 30)
	await _rec_idle(state, 38) # Show [E] 与 旅馆老板娘·玛塔 对话 prompt + companions Lina & Mia catching up
	await _rec_tap_key(state, KEY_E)
	await _rec_idle(state, 96) # Page 1 readable
	await _rec_tap_key(state, KEY_E)
	await _rec_idle(state, 86) # Page 2 readable
	await _rec_tap_key(state, KEY_E)
	await _rec_idle(state, 86) # Page 3 readable
	await _rec_tap_key(state, KEY_E)
	await _rec_idle(state, 32)
	await _rec_walk_to(state, _l2w(tav_pose, Vector3(1.05, 0.12, -0.25)), 0.35, 70, false, true, -24.0)
	await _rec_pan_q_r(state, -36.0, 32)
	await _rec_idle(state, 45)
	_push_seg(state, "03_tavern_1f_tour_and_marta", "游览酒馆1F与玛塔对话", s3_f0)

	# Seg 4 (~6.0s): Climb Tavern interior oak staircase 1F -> 2F (smooth floor slice transition)
	pc.set_key_hud_action("4/10 沿酒馆室内木梯上2F · 一楼保持可见")
	var s4_f0 := int(state["fidx"])
	await _rec_walk_to(state, _l2w(tav_pose, Vector3(1.50, 0.12, 1.95)), 0.38, 70, false, true, -10.0)
	await _rec_pan_q_r(state, 6.0, 26)
	await _rec_idle(state, 22)
	await _rec_walk_waypoints(state, [
		_l2w(tav_pose, Vector3(2.68, 0.12, 2.00)),
		_l2w(tav_pose, Vector3(2.68, 3.08, -1.88)),
		_l2w(tav_pose, Vector3(2.58, 3.08, -2.28)),
	], 0.38, false)
	await _rec_pan_q_r(state, 32.0, 38)
	await _rec_idle(state, 55)
	_push_seg(state, "04_tavern_1f_to_2f_stair", "沿酒馆木梯上2F", s4_f0)

	# Seg 5 (~15.5s): Tour Tavern 2F guestrooms -> auto-open 2F balcony door -> pause ~4.5s looking over +24m plaza
	pc.set_key_hud_action("5/10 游览2F客房 · 自动推开阳台门俯瞰+24m广场")
	var s5_f0 := int(state["fidx"])
	await _rec_walk_waypoints(state, [
		_l2w(tav_pose, Vector3(1.10, 3.08, -2.25)),
		_l2w(tav_pose, Vector3(-1.20, 3.08, -1.90)),
	], 0.38, false)
	await _rec_pan_q_r(state, 52.0, 34)
	await _rec_idle(state, 48) # Pause showing 2F guest beds & sunset window
	await _rec_walk_waypoints(state, [
		_l2w(tav_pose, Vector3(-1.05, 3.08, 0.45)),
		_l2w(tav_pose, Vector3(0.0, 3.08, 1.85)),
	], 0.38, false)
	await _rec_pan_q_r(state, 6.0, 34)
	await _rec_idle(state, 28)
	await _rec_walk_to(state, _l2w(tav_pose, Vector3(0.0, 3.08, 3.46)), 0.30, 80, false, true, 6.0)
	await _rec_walk_to(state, _l2w(tav_pose, Vector3(1.55, 3.08, 3.46)), 0.30, 90, false, true, 78.0)
	await _rec_pan_q_r(state, 78.0, 52)
	await _rec_idle(state, 135) # ~4.5s pause admiring plaza & sunset sky!
	await _rec_pan_q_r(state, 112.0, 32)
	await _rec_idle(state, 32)
	await _rec_pan_q_r(state, 78.0, 32)
	_push_seg(state, "05_tavern_2f_and_balcony", "游览2F客房并登前阳台俯瞰广场", s5_f0)

	# Seg 6 (~9.5s): Walk back through 2F balcony door -> down stair -> out 1F front door onto +24m plaza
	pc.set_key_hud_action("6/10 经2F阳台门与室内梯下楼 · 无缝走出酒馆")
	var s6_f0 := int(state["fidx"])
	await _rec_pan_q_r(state, 6.0, 48)
	await _rec_walk_waypoints(state, [
		_l2w(tav_pose, Vector3(0.0, 3.08, 3.46)),
		_l2w(tav_pose, Vector3(0.0, 3.08, 1.75)),
		_l2w(tav_pose, Vector3(0.55, 3.08, -2.25)),
		_l2w(tav_pose, Vector3(2.58, 3.08, -2.28)),
		_l2w(tav_pose, Vector3(2.68, 3.08, -1.88)),
		_l2w(tav_pose, Vector3(2.68, 0.12, 2.02)),
		_l2w(tav_pose, Vector3(0.25, 0.12, 1.85)),
		_l2w(tav_pose, Vector3(0.0, 0.0, 4.75)),
	], 0.40, false)
	await _rec_pan_q_r(state, -22.0, 28)
	await _rec_pan_q_r(state, 6.0, 28)
	await _rec_idle(state, 55)
	_push_seg(state, "06_tavern_exit_to_plaza", "下楼走出酒馆1F正门回到广场", s6_f0)

	# Seg 7 (~8.0s): Walk continuously across +24m plaza from Tavern to House 04 exterior stair ramp
	pc.set_key_hud_action("7/10 横穿+24m主广场前往东侧民居外置木梯")
	var s7_f0 := int(state["fidx"])
	await _rec_walk_waypoints(state, [
		Vector3(1.5, 24.0, -17.0),
		Vector3(9.8, 24.0, -16.8),
		Vector3(10.2, 24.0, -10.5),
	], 0.48, false)
	await _rec_pan_q_r(state, -42.0, 32)
	await _rec_idle(state, 32)
	await _rec_walk_waypoints(state, [
		Vector3(16.5, 24.0, -9.2),
		Vector3(19.5, 24.0, -9.0),
		_l2w(h04_pose, Vector3(3.56, 0.0, 3.15)),
	], 0.48, false)
	await _rec_pan_q_r(state, -82.0, 42)
	await _rec_idle(state, 32)
	_push_seg(state, "07_plaza_walk_to_house04", "横穿+24m主广场至东侧民居外梯", s7_f0)

	# Seg 8 (~9.5s): Climb House 04 exterior stair -> rear landing -> wrap-around 2F balcony -> auto-enter 2F door
	pc.set_key_hud_action("8/10 爬民居外置木梯经绕屋阳台自动进2F卧室")
	var s8_f0 := int(state["fidx"])
	await _rec_walk_waypoints(state, [
		_l2w(h04_pose, Vector3(3.56, 0.24, 2.28)),
		_l2w(h04_pose, Vector3(3.56, 2.48, -1.64)),
		_l2w(h04_pose, Vector3(3.56, 2.48, -2.55)),
		_l2w(h04_pose, Vector3(2.64, 2.48, -2.55)),
		_l2w(h04_pose, Vector3(2.64, 2.48, -1.68)),
		_l2w(h04_pose, Vector3(2.64, 3.08, -0.88)),
		_l2w(h04_pose, Vector3(2.64, 3.08, 2.86)),
	], 0.34, false)
	await _rec_pan_q_r(state, -118.0, 30)
	await _rec_idle(state, 42) # Pause on 2F corner balcony overlooking plaza
	await _rec_pan_q_r(state, -82.0, 30)
	await _rec_walk_waypoints(state, [
		_l2w(h04_pose, Vector3(-0.70, 3.08, 2.86)),
		_l2w(h04_pose, Vector3(-1.76, 3.08, 2.86)),
		_l2w(h04_pose, Vector3(-1.60, 3.08, 0.85)),
	], 0.34, false)
	await _rec_idle(state, 68)
	_push_seg(state, "08_house04_ext_stair_enter_2f", "爬外置木梯走阳台进民居2F卧室", s8_f0)

	# Seg 9 (~12.5s): Tour House 04 2F bedroom + pause by window -> NW stair down -> 1F living -> out front door
	pc.set_key_hud_action("9/10 游览民居2F窗景 · 下楼至1F客厅 · 走出正门")
	var s9_f0 := int(state["fidx"])
	await _rec_walk_to(state, _l2w(h04_pose, Vector3(0.10, 3.08, 0.45)), 0.34, 80, false, true, 48.0)
	await _rec_pan_q_r(state, 48.0, 40)
	await _rec_idle(state, 80) # Pause near window looking outside
	await _rec_walk_waypoints(state, [
		_l2w(h04_pose, Vector3(-2.68, 3.08, -0.35)),
		_l2w(h04_pose, Vector3(-2.68, 3.08, -1.78)),
		_l2w(h04_pose, Vector3(-2.24, 3.08, -1.78)),
		_l2w(h04_pose, Vector3(1.20, 0.12, -1.78)),
		_l2w(h04_pose, Vector3(1.20, 0.12, -0.45)),
		_l2w(h04_pose, Vector3(-0.50, 0.12, -0.25)),
	], 0.36, false)
	await _rec_pan_q_r(state, -90.0, 38)
	await _rec_idle(state, 68) # Pause in 1F living room with companions & Irene
	await _rec_walk_waypoints(state, [
		_l2w(h04_pose, Vector3(-0.56, 0.12, 1.85)),
		_l2w(h04_pose, Vector3(-0.56, 0.0, 4.35)),
	], 0.38, false)
	await _rec_idle(state, 55)
	_push_seg(state, "09_house04_2f_to_1f_and_exit", "民居2F下至1F客厅并走出正门", s9_f0)

	# Seg 10 (~6.0s): Walk to adjacent locked house (plaza_house_05) -> show lock bar/padlock/plaque & 「门锁着」 prompt
	pc.set_key_hud_action("10/10 步行至相邻锁门建筑 · 门锁横闩挂锁与「门锁着」提示")
	var s10_f0 := int(state["fidx"])
	await _rec_walk_waypoints(state, [
		Vector3(19.6, 24.0, -5.0),
		Vector3(19.9, 24.0, 0.8),
		locked_h05_trig + Vector3(-0.35, 0.0, 0.38),
	], 0.35, false)
	await _rec_pan_q_r(state, -54.0, 42)
	await _rec_idle(state, 65)
	await _rec_tap_key(state, KEY_E) # Show brief locked-door toast without teleport
	# Pad cleanly to hit ~2700 frames (85-95s acceptable, target 90.0s)
	var cur_f := int(state["fidx"])
	var rem_f := clampi(TARGET_VIDEO_FRAMES - cur_f, 40, 140)
	await _rec_idle(state, rem_f)
	_push_seg(state, "10_locked_house05_demo", "查看锁门横闩挂锁与「门锁着」提示", s10_f0)

	_release_all_keys()
	pc.set_key_hud_visible(false)
	pc.set_manual_physics_only(false)
	_town_builder.set_physics_process(true)

	var total_frames := int(state["fidx"])
	var duration_sec := float(total_frames) / float(VIDEO_FPS)
	var meta := _build_video_meta_payload(state, total_frames, duration_sec, frames_dir)
	var meta_out_path := _root_dir.path_join("deliverables/round23/r23_walkthrough_90s_meta.json")
	_write_json(meta_out_path, meta)
	_write_json(frames_dir.path_join("video_meta.json"), meta)

	print("[R23 90S_VIDEO] frames=%d (%.2fs) segments=%d black_frames=%d doors_opened=%d transitions=%d -> %s" % [
		total_frames, duration_sec, (state["segments"] as Array).size(),
		int(state["black_frame_count"]), (state["door_events"] as Dictionary).size(),
		(state["transitions"] as Array).size(), meta_out_path
	])
	var ok := (total_frames >= 2550 and total_frames <= 2850 and (state["segments"] as Array).size() == 10 and int(state["black_frame_count"]) == 0)
	return 0 if ok else 1


# ---------------------------------------------------------------------------
# Frame Recording & Telemetry Sampling
# ---------------------------------------------------------------------------
func _init_video_state(frames_dir: String) -> Dictionary:
	return {
		"frames_dir": frames_dir,
		"fidx": 0,
		"segments": [],
		"ext_min_dist": 999.0,
		"ext_max_dist": 0.0,
		"int_min_dist": 999.0,
		"int_max_dist": 0.0,
		"min_pitch": 999.0,
		"max_pitch": -999.0,
		"min_fov": 999.0,
		"max_fov": -999.0,
		"door_events": {},
		"transitions": [],
		"prev_state_key": "",
		"comp_min_pair_dist": 999.0,
		"comp_indoor_min_pair_dist": 999.0,
		"comp_head_stack_frames": 0,
		"comp_indoor_samples": 0,
		"black_frame_count": 0,
		"min_frame_luma": 1.0,
		"marta_dialogue_seen": false,
		"locked_door_prompt_seen": false,
	}


func _step_and_save_rec_frame(state: Dictionary) -> void:
	var pc := _town_builder.player_controller
	pc.queue_manual_physics_step(_town_builder, 2)
	var guard := 0
	while pc.has_pending_manual_physics_ticks() and guard < 24:
		guard += 1
		await get_tree().physics_frame
	_town_builder.update_animations(1.0 / float(VIDEO_FPS))
	await get_tree().process_frame
	await RenderingServer.frame_post_draw

	var fidx := int(state["fidx"])
	var out_p := (state["frames_dir"] as String).path_join("frame_%05d.jpg" % fidx)
	var vp := get_viewport()
	if vp != null:
		var img := vp.get_texture().get_image()
		if img != null and not img.is_empty():
			img.save_jpg(out_p, 0.90)
			var ml := _fast_mean_luma(img, 16)
			if ml < float(state["min_frame_luma"]):
				state["min_frame_luma"] = ml
			if ml < 0.04:
				state["black_frame_count"] = int(state["black_frame_count"]) + 1

	_sample_video_telemetry(state, fidx)
	state["fidx"] = fidx + 1


func _sample_video_telemetry(state: Dictionary, fidx: int) -> void:
	var pc := _town_builder.player_controller
	var sb := _town_builder.seamless_buildings_builder
	var im := _town_builder.interaction_manager

	var ss := pc.get_seamless_interior_state()
	var in_s := bool(ss.get("in_seamless_interior", false))
	var blend := float(ss.get("seamless_blend", 0.0))
	var bid := str(ss.get("building_id", ""))
	var fl := int(ss.get("floor_idx", -1))
	var title := str(ss.get("room_title", ""))

	var state_key := "%s|%d" % [bid, fl]
	if state_key != str(state["prev_state_key"]):
		state["prev_state_key"] = state_key
		(state["transitions"] as Array).append({
			"frame": fidx,
			"t_sec": snappedf(float(fidx) / float(VIDEO_FPS), 0.02),
			"in_seamless_interior": in_s,
			"building_id": bid,
			"floor_idx": fl,
			"room_title": title,
		})

	var pose := pc.get_player_camera_pose()
	var cdist := float(pose.get("cam_dist", 6.0))
	var cpitch := float(pose.get("cam_pitch_deg", -14.0))
	var cfov := float(pose.get("fov_deg", 56.0))
	if blend >= 0.95:
		state["int_min_dist"] = minf(float(state["int_min_dist"]), cdist)
		state["int_max_dist"] = maxf(float(state["int_max_dist"]), cdist)
	elif blend <= 0.05:
		state["ext_min_dist"] = minf(float(state["ext_min_dist"]), cdist)
		state["ext_max_dist"] = maxf(float(state["ext_max_dist"]), cdist)
	state["min_pitch"] = minf(float(state["min_pitch"]), cpitch)
	state["max_pitch"] = maxf(float(state["max_pitch"]), cpitch)
	state["min_fov"] = minf(float(state["min_fov"]), cfov)
	state["max_fov"] = maxf(float(state["max_fov"]), cfov)

	var diag := pc.get_party_camera_diagnostics()
	var mp := float(diag.get("min_pair_horiz_dist_m", 999.0))
	state["comp_min_pair_dist"] = minf(float(state["comp_min_pair_dist"]), mp)
	if in_s:
		state["comp_indoor_samples"] = int(state["comp_indoor_samples"]) + 1
		state["comp_indoor_min_pair_dist"] = minf(float(state["comp_indoor_min_pair_dist"]), mp)
	if bool(diag.get("any_head_stack", false)):
		state["comp_head_stack_frames"] = int(state["comp_head_stack_frames"]) + 1

	var devents := state["door_events"] as Dictionary
	for ds_v in sb.get_door_states():
		var ds := ds_v as Dictionary
		var key := "%s/%s" % [str(ds["building_id"]), str(ds["door_id"])]
		var oratio := float(ds.get("open_ratio", 0.0))
		if not devents.has(key):
			devents[key] = {"max_open_ratio": 0.0, "first_open_frame": -1, "first_full_frame": -1}
		var rec := devents[key] as Dictionary
		if oratio > float(rec["max_open_ratio"]):
			rec["max_open_ratio"] = snappedf(oratio, 0.001)
		if oratio > 0.10 and int(rec["first_open_frame"]) < 0:
			rec["first_open_frame"] = fidx
		if oratio > 0.85 and int(rec["first_full_frame"]) < 0:
			rec["first_full_frame"] = fidx

	var ist := im.get_interaction_state()
	if bool(ist.get("dialogue_active", false)) and bid == "plaza_house_02":
		state["marta_dialogue_seen"] = true
	if str(ist.get("active_prompt", "")) == "门锁着":
		state["locked_door_prompt_seen"] = true


func _build_video_meta_payload(state: Dictionary, total_frames: int, duration_sec: float, frames_dir: String) -> Dictionary:
	return {
		"mode": "record_r23_90s_video",
		"fps": VIDEO_FPS,
		"resolution": [1280, 720],
		"total_frames": total_frames,
		"duration_sec": snappedf(duration_sec, 0.02),
		"frames_dir": frames_dir,
		"segments_count": (state["segments"] as Array).size(),
		"segments": state["segments"],
		"camera_telemetry": {
			"ext_min_dist_m": snappedf(float(state["ext_min_dist"]), 0.02),
			"ext_max_dist_m": snappedf(float(state["ext_max_dist"]), 0.02),
			"int_min_dist_m": snappedf(float(state["int_min_dist"]), 0.02),
			"int_max_dist_m": snappedf(float(state["int_max_dist"]), 0.02),
			"min_pitch_deg": snappedf(float(state["min_pitch"]), 0.1),
			"max_pitch_deg": snappedf(float(state["max_pitch"]), 0.1),
			"min_fov_deg": snappedf(float(state["min_fov"]), 0.1),
			"max_fov_deg": snappedf(float(state["max_fov"]), 0.1),
		},
		"door_open_detections": state["door_events"],
		"indoor_transitions": state["transitions"],
		"companion_telemetry": {
			"min_pair_horiz_dist_m": snappedf(float(state["comp_min_pair_dist"]), 0.003),
			"indoor_min_pair_dist_m": snappedf(float(state["comp_indoor_min_pair_dist"]), 0.003),
			"indoor_samples": int(state["comp_indoor_samples"]),
			"head_stack_frames": int(state["comp_head_stack_frames"]),
		},
		"marta_dialogue_triggered": bool(state["marta_dialogue_seen"]),
		"locked_door_prompt_seen": bool(state["locked_door_prompt_seen"]),
		"black_frame_count": int(state["black_frame_count"]),
		"min_frame_luma": snappedf(float(state["min_frame_luma"]), 0.004),
	}


func _push_seg(state: Dictionary, seg_id: String, label: String, start_f: int) -> void:
	var end_f := maxi(start_f, int(state["fidx"]) - 1)
	(state["segments"] as Array).append({
		"id": seg_id,
		"label": label,
		"start_frame": start_f,
		"end_frame": end_f,
		"duration_s": snappedf(float(end_f - start_f + 1) / float(VIDEO_FPS), 0.02),
	})


# ---------------------------------------------------------------------------
# Recording Movement & Real-Key Helpers
# ---------------------------------------------------------------------------
func _rec_walk_waypoints(
	state: Dictionary,
	wps: Array[Vector3],
	tol: float,
	sprint: bool
) -> void:
	for wp in wps:
		await _rec_walk_to(state, wp, tol, 200, sprint, false, 0.0)


func _rec_walk_to(
	state: Dictionary,
	target: Vector3,
	tol: float,
	max_frames: int,
	sprint: bool,
	use_fixed_cam_yaw: bool = false,
	fixed_cam_yaw: float = 0.0
) -> void:
	var pc := _town_builder.player_controller
	pc.set_scripted_keys(false)
	var pb := pc.player_body
	for _f in range(max_frames):
		var p := pb.global_position
		var d2 := Vector2(target.x - p.x, target.z - p.z)
		var dist := d2.length()
		if dist <= tol and absf(target.y - p.y) <= 1.25:
			break
		var want_yaw := fixed_cam_yaw if use_fixed_cam_yaw else rad_to_deg(atan2(-d2.x, -d2.y))
		_steer_cam_real_qr_step(want_yaw, 2.8)
		var cy_rad := deg_to_rad(pc._cam_yaw_deg)
		var fwd2 := Vector2(-sin(cy_rad), -cos(cy_rad))
		var right2 := Vector2(cos(cy_rad), -sin(cy_rad))
		var dir2 := d2 / maxf(0.001, dist)
		_send_key(KEY_W, dir2.dot(fwd2) > 0.25)
		_send_key(KEY_S, dir2.dot(fwd2) < -0.25)
		_send_key(KEY_D, dir2.dot(right2) > 0.30)
		_send_key(KEY_A, dir2.dot(right2) < -0.30)
		_send_key(KEY_SHIFT, sprint)
		Input.flush_buffered_events()
		await _step_and_save_rec_frame(state)
	_release_all_keys()


func _rec_pan_q_r(state: Dictionary, target_cam_yaw_deg: float, max_frames: int) -> void:
	var pc := _town_builder.player_controller
	_release_all_keys()
	for _i in range(max_frames):
		var delta := wrapf(target_cam_yaw_deg - pc._cam_yaw_deg, -180.0, 180.0)
		if absf(delta) <= 2.2:
			break
		_send_key(KEY_Q, delta > 0.0)
		_send_key(KEY_R, delta < 0.0)
		Input.flush_buffered_events()
		await _step_and_save_rec_frame(state)
	_release_all_keys()


func _rec_idle(state: Dictionary, n_frames: int) -> void:
	_release_all_keys()
	for _i in range(n_frames):
		await _step_and_save_rec_frame(state)


func _rec_tap_key(state: Dictionary, kc: Key) -> void:
	_send_key(kc, true)
	Input.flush_buffered_events()
	await _step_and_save_rec_frame(state)
	_send_key(kc, false)
	Input.flush_buffered_events()
	await _step_and_save_rec_frame(state)


func _steer_cam_real_qr_step(desired_cam_yaw_deg: float, qr_thresh_deg: float = 3.0) -> void:
	var pc := _town_builder.player_controller
	if pc == null:
		return
	var delta := wrapf(desired_cam_yaw_deg - pc._cam_yaw_deg, -180.0, 180.0)
	if absf(delta) > qr_thresh_deg:
		_send_key(KEY_Q, delta > 0.0)
		_send_key(KEY_R, delta < 0.0)
	else:
		_send_key(KEY_Q, false)
		_send_key(KEY_R, false)
		if absf(delta) > 0.35:
			_steer_cam_toward_yaw_real(desired_cam_yaw_deg, 2.2)


# ---------------------------------------------------------------------------
# Real-Play Helpers for 1080p Shot Capture
# ---------------------------------------------------------------------------
func _walk_waypoints_real(wps: Array[Vector3], tol: float, sprint: bool, max_ticks_each: int = 240) -> bool:
	for wp in wps:
		var ok := await _walk_real_to(wp, tol, max_ticks_each, sprint, 0.0, false)
		if not ok:
			return false
	return true


func _walk_real_to(
	target: Vector3,
	tol: float,
	max_ticks: int,
	sprint: bool,
	fixed_cam_yaw: float = 0.0,
	use_fixed_cam: bool = true
) -> bool:
	var pc := _town_builder.player_controller
	pc.set_scripted_keys(false)
	var pb := pc.player_body
	var reached := false
	for _t in range(max_ticks):
		var p := pb.global_position
		var d2 := Vector2(target.x - p.x, target.z - p.z)
		var dist_xz := d2.length()
		if dist_xz <= tol and absf(target.y - p.y) <= 0.75:
			reached = true
			break
		var want_cyaw := fixed_cam_yaw if use_fixed_cam else rad_to_deg(atan2(-d2.x, -d2.y))
		_steer_cam_toward_yaw_real(want_cyaw, 14.0)
		var cy_rad := deg_to_rad(pc._cam_yaw_deg)
		var fwd2 := Vector2(-sin(cy_rad), -cos(cy_rad))
		var right2 := Vector2(cos(cy_rad), -sin(cy_rad))
		var dir2 := d2 / maxf(0.001, dist_xz)
		_send_key(KEY_W, dir2.dot(fwd2) > 0.25)
		_send_key(KEY_S, dir2.dot(fwd2) < -0.25)
		_send_key(KEY_D, dir2.dot(right2) > 0.30)
		_send_key(KEY_A, dir2.dot(right2) < -0.30)
		_send_key(KEY_SHIFT, sprint)
		Input.flush_buffered_events()
		await get_tree().physics_frame
	_release_all_keys()
	return reached


func _steer_cam_smooth_real(target_yaw_deg: float, max_frames: int) -> void:
	var pc := _town_builder.player_controller
	for _i in range(max_frames):
		var delta := wrapf(target_yaw_deg - pc._cam_yaw_deg, -180.0, 180.0)
		if absf(delta) < 0.4:
			break
		_steer_cam_toward_yaw_real(target_yaw_deg, 10.0)
		await get_tree().process_frame


func _settle_real_time(sec: float) -> void:
	var t0 := Time.get_ticks_usec()
	while float(Time.get_ticks_usec() - t0) / 1000000.0 < sec:
		await get_tree().process_frame


func _capture_and_record(abs_path: String, metrics_dict: Dictionary, key: String) -> bool:
	await _wait_frames(4, 3)
	await RenderingServer.frame_post_draw
	var vp := get_viewport()
	if vp == null:
		return false
	var img := vp.get_texture().get_image()
	if img == null or img.is_empty():
		return false
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	var ok := (img.save_png(abs_path) == OK)
	var m := _analyze_image_metrics(img)
	m["path"] = abs_path
	m["saved"] = ok
	metrics_dict[key] = m
	return ok


func _step_world_sync(dt: float) -> void:
	if _town_builder != null:
		_town_builder.step_physics_animations(dt)
		_town_builder.update_animations(dt)


func _ensure_playable_clean(show_hud: bool, show_key_hud: bool) -> void:
	_town_builder.set_playable_active(true)
	_town_builder.set_world_visible(true)
	var pc := _town_builder.player_controller
	if pc != null:
		pc.set_manual_physics_only(false)
		pc.set_scripted_keys(false)
		pc.set_hud_visible(show_hud)
		pc.set_key_hud_visible(show_key_hud)
		if pc.player_cam != null:
			pc.player_cam.current = true
	if _town_builder.ui_hud != null:
		_town_builder.ui_hud.visible = show_hud
		_town_builder.ui_hud.set_hud_visible(show_hud)
		_town_builder.ui_hud.set_controls_help_expanded(false)


# ---------------------------------------------------------------------------
# Input, Geometry, Image Analysis & Cleanup Helpers
# ---------------------------------------------------------------------------
func _send_key(kc: Key, pressed: bool) -> void:
	if bool(_pressed_keys.get(kc, false)) == pressed:
		return
	_pressed_keys[kc] = pressed
	var ev := InputEventKey.new()
	ev.keycode = kc
	ev.physical_keycode = kc
	ev.pressed = pressed
	ev.echo = false
	Input.parse_input_event(ev)


func _release_all_keys() -> void:
	for k in _pressed_keys.keys():
		if bool(_pressed_keys[k]):
			_send_key(int(k) as Key, false)
	Input.flush_buffered_events()


func _steer_cam_toward_yaw_real(desired_cam_yaw_deg: float, max_step_deg: float = 16.0) -> void:
	var pc := _town_builder.player_controller
	if pc == null:
		return
	var delta := wrapf(desired_cam_yaw_deg - pc._cam_yaw_deg, -180.0, 180.0)
	if absf(delta) < 0.25:
		return
	var step := clampf(delta, -max_step_deg, max_step_deg)
	var mb_down := InputEventMouseButton.new()
	mb_down.button_index = MOUSE_BUTTON_RIGHT
	mb_down.pressed = true
	Input.parse_input_event(mb_down)

	var mm := InputEventMouseMotion.new()
	mm.relative = Vector2(-step / 0.24, 0.0)
	mm.button_mask = MOUSE_BUTTON_MASK_RIGHT
	Input.parse_input_event(mm)

	var mb_up := InputEventMouseButton.new()
	mb_up.button_index = MOUSE_BUTTON_RIGHT
	mb_up.pressed = false
	Input.parse_input_event(mb_up)


func _wait_frames(n_proc: int = 3, n_phys: int = 2) -> void:
	for _i in range(n_phys):
		await get_tree().physics_frame
	for _i in range(n_proc):
		await get_tree().process_frame


static func _l2w(pose: Dictionary, local_pt: Vector3) -> Vector3:
	var wpos := Vector3(float(pose.get("x", 0.0)), float(pose.get("y", 0.0)), float(pose.get("z", 0.0)))
	var yaw_deg := float(pose.get("yaw_deg", 0.0))
	return wpos + Basis(Vector3.UP, deg_to_rad(yaw_deg)) * local_pt


func _fast_mean_luma(img: Image, stride: int = 16) -> float:
	var w := img.get_width()
	var h := img.get_height()
	if w <= 0 or h <= 0:
		return 0.0
	var s := 0.0
	var cnt := 0
	for y in range(0, h, stride):
		for x in range(0, w, stride):
			var c := img.get_pixel(x, y)
			s += 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			cnt += 1
	return s / maxf(1.0, float(cnt))


func _analyze_image_metrics(img: Image) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	if w <= 0 or h <= 0:
		return {"mean_luma": 0.0, "dark_ratio": 1.0, "rgb_std": 0.0}
	var stride := 4
	var cnt := 0
	var sum_luma := 0.0
	var dark_cnt := 0
	var sum_c := 0.0
	var sum_c2 := 0.0
	for y in range(0, h, stride):
		for x in range(0, w, stride):
			var c := img.get_pixel(x, y)
			var l := 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			sum_luma += l
			if l < 0.04:
				dark_cnt += 1
			sum_c += c.r + c.g + c.b
			sum_c2 += c.r * c.r + c.g * c.g + c.b * c.b
			cnt += 1
	var mean_l := sum_luma / maxf(1.0, float(cnt))
	var dark_r := float(dark_cnt) / maxf(1.0, float(cnt))
	var n3 := maxf(1.0, float(cnt) * 3.0)
	var mean_c := sum_c / n3
	var var_c := maxf(0.0, (sum_c2 / n3) - mean_c * mean_c)
	return {
		"mean_luma": snappedf(mean_l, 0.0001),
		"dark_ratio": snappedf(dark_r, 0.0001),
		"rgb_std": snappedf(sqrt(var_c), 0.0001),
	}


func _write_json(abs_path: String, payload: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	var f := FileAccess.open(abs_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "  "))
		f.close()


func _clear_frame_files(dir_path: String) -> void:
	var da := DirAccess.open(dir_path)
	if da == null:
		return
	da.list_dir_begin()
	var fn := da.get_next()
	while not fn.is_empty():
		if not da.current_is_dir() and (fn.ends_with(".jpg") or fn.ends_with(".png") or fn.ends_with(".json")):
			da.remove(fn)
		fn = da.get_next()
	da.list_dir_end()
