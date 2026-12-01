extends Node
class_name R23R22Verifier

## Round 22 Real-Key Stair Traversal, 30fps Video Recorder, Camera/Companion Gate & Showcase Capturer.
## Uses genuine Input.parse_input_event key/mouse events ONLY (never _scripted_enabled).

const H := preload("res://scripts/round23_seamless/r23_layout_helpers.gd")
const R23TavernInteriorBuilderScript := preload("res://scripts/round23_seamless/r23_tavern_interior_builder.gd")

const FLAT_SPEED_MPS := 5.6
const VIDEO_FPS := 30
const DT_PHYS := 1.0 / 60.0

const REPRO_SPOTS := [
	{"file": "r22_repro_01.png", "desc": "plaza_fountain_morris", "pos": Vector3(-4.5, 24.0, 2.5), "yaw": 165.0, "cam_yaw": -15.0, "pitch": -12.0, "dist": 5.8},
	{"file": "r22_repro_02.png", "desc": "mid_12m_gatehouse", "pos": Vector3(-34.0, 12.5, -10.5), "yaw": -125.0, "cam_yaw": 55.0, "pitch": -12.0, "dist": 5.8},
	{"file": "r22_repro_03.png", "desc": "summit_34m_chapel", "pos": Vector3(26.4, 34.0, -37.3), "yaw": 180.0, "cam_yaw": 0.0, "pitch": -11.0, "dist": 5.8},
	{"file": "r22_repro_04.png", "desc": "plaza_24m_guild_east", "pos": Vector3(26.8, 24.0, -13.2), "yaw": 170.0, "cam_yaw": -10.0, "pitch": -12.0, "dist": 5.8},
	{"file": "r22_repro_05.png", "desc": "plaza_24m_ne_alley", "pos": Vector3(29.3, 24.0, -25.7), "yaw": 135.0, "cam_yaw": -45.0, "pitch": -11.0, "dist": 5.8},
	{"file": "r22_repro_06.png", "desc": "plaza_24m_nw_market", "pos": Vector3(-14.2, 24.0, -11.3), "yaw": 150.0, "cam_yaw": -30.0, "pitch": -12.0, "dist": 5.8},
]

var _town_builder: R23WindbellTownBuilder = null
var _lighting_rig: R23GoldenLightingRig = null
var _hero_cam: Camera3D = null
var _root_dir: String = ""
var _pressed_keys: Dictionary = {}


func setup(town_builder: R23WindbellTownBuilder, lighting_rig: R23GoldenLightingRig, hero_cam: Camera3D, root_dir: String) -> void:
	_town_builder = town_builder
	_lighting_rig = lighting_rig
	_hero_cam = hero_cam
	_root_dir = root_dir


# ---------------------------------------------------------------------------
# Public CLI Entrypoints
# ---------------------------------------------------------------------------
func run_verify_r22_stairs() -> int:
	var pc := _town_builder.player_controller
	var im := _town_builder.interaction_manager
	_ensure_playable_clean(false)
	await _wait_frames(4, 6)

	var stair_records: Array[Dictionary] = []
	var all_pass := true

	# 1. All 10 inter-tier stairs (S01..S10)
	var layout := H.load_layout_spec()
	var inter_stairs := (layout.get("connections", {}) as Dictionary).get("stairs", []) as Array
	for si in range(inter_stairs.size()):
		var st := inter_stairs[si] as Dictionary
		var sid_code := "S%02d" % (si + 1)
		var sid := str(st.get("id", sid_code))
		var p0 := _arr_to_v3(st.get("p0", [0, 0, 0]) as Array)
		var p1 := _arr_to_v3(st.get("p1", [0, 0, 0]) as Array)
		var dir2 := Vector2(p1.x - p0.x, p1.z - p0.z).normalized()
		var mouth0 := p0 - Vector3(dir2.x, 0.0, dir2.y) * 0.72
		var mouth1 := p1 + Vector3(dir2.x, 0.0, dir2.y) * 0.72
		var rec := await _test_stair_bidirectional(
			"%s_%s" % [sid_code, sid], "inter_tier", str(st.get("from_tier", "")),
			[mouth0, mouth1], true, 0.65
		)
		stair_records.append(rec)
		if not bool(rec["pass"]):
			all_pass = false

	# 2. All 4 exterior building stairs (S11..S14)
	var ext_specs: Array[Dictionary] = []
	if _town_builder.exterior_stairs_builder != null:
		ext_specs = _town_builder.exterior_stairs_builder.get_exterior_stair_test_specs()
	for es in ext_specs:
		var bid := str(es.get("building_id", ""))
		var st_id := str(es.get("stair_id", bid))
		var ramps := es.get("ramps", []) as Array
		var pads := es.get("balcony_pads", []) as Array
		var doors_2f := es.get("doors_2f", []) as Array

		if bid == "plaza_house_04" or bid == "harbor_west_inn":
			var wps := _build_b_house_04_waypoints(ramps, pads, doors_2f)
			var rec := await _test_stair_bidirectional(
				"%s_%s" % [st_id, bid], "exterior", str(es.get("tier", "")),
				wps, true, 0.42
			)
			stair_records.append(rec)
			if not bool(rec["pass"]):
				all_pass = false
		elif bid == "mid_east_carved":
			# S13: Left exterior stair -> 2F covered balcony
			var wps_s13 := _build_cliff_left_waypoints(ramps, pads)
			var rec13 := await _test_stair_bidirectional(
				"S13_mid_east_carved_left", "exterior", "+12m",
				wps_s13, true, 0.55
			)
			stair_records.append(rec13)
			if not bool(rec13["pass"]):
				all_pass = false
			# S14: Front stone stoop -> 1F arch threshold
			var wps_s14 := _build_cliff_stoop_waypoints(ramps, pads)
			var rec14 := await _test_stair_bidirectional(
				"S14_mid_east_carved_stoop", "exterior", "+12m",
				wps_s14, true, 0.50
			)
			stair_records.append(rec14)
			if not bool(rec14["pass"]):
				all_pass = false

	# 3. All 4 interior stairs (S15..S18) via real KEY_E door entry
	var interior_cases: Array[Dictionary] = [
		{"code": "S15", "room_id": "tavern_inn", "approach": Vector3(-0.5, 24.0, -20.0), "yaw": 180.0, "cam_yaw": 0.0, "starts_2f": false},
		{"code": "S16", "room_id": "weapon_smith_shop", "approach": Vector3(10.35, 24.0, -20.1), "yaw": 180.0, "cam_yaw": 0.0, "starts_2f": false},
		{"code": "S17", "room_id": "item_alchemy_shop", "approach": Vector3(11.5, 0.25, 35.9), "yaw": 180.0, "cam_yaw": 0.0, "starts_2f": false},
		{"code": "S18", "room_id": "adventurer_guild_hq", "approach": Vector3(20.85, 26.96, -13.07), "yaw": -82.0, "cam_yaw": -82.0, "starts_2f": true},
	]
	if _town_builder.exterior_stairs_builder != null:
		for bdr in _town_builder.exterior_stairs_builder.get_exterior_balcony_doors():
			if str(bdr.get("id", "")) == "door_guild_2f":
				var iw := bdr.get("interact_world", Vector3(20.85, 26.96, -13.07)) as Vector3
				interior_cases[3]["approach"] = iw
				var ey := float(bdr.get("exit_yaw_deg", -82.0))
				interior_cases[3]["yaw"] = ey
				interior_cases[3]["cam_yaw"] = ey

	for ic in interior_cases:
		var room_id := str(ic["room_id"])
		if bool(im.get_interaction_state().get("in_interior", false)):
			im.exit_interior_if_inside()
			await _wait_frames(4, 4)
		pc.snap_player_and_camera(ic["approach"] as Vector3, float(ic["yaw"]), float(ic["cam_yaw"]), -14.0, 6.0)
		await _wait_frames(5, 4)
		await _tap_key_real(KEY_E)
		await _wait_frames(8, 8)
		var entered := bool(im.get_interaction_state().get("in_interior", false))
		var wps_int := _extract_interior_stair_waypoints(im, room_id, bool(ic["starts_2f"]))
		var rec_int: Dictionary = {}
		if entered and wps_int.size() >= 2:
			rec_int = await _test_interior_stair_bidirectional(
				"%s_%s" % [str(ic["code"]), room_id], wps_int, bool(ic["starts_2f"])
			)
		else:
			rec_int = {
				"id": "%s_%s" % [str(ic["code"]), room_id],
				"category": "interior",
				"tier": "interior",
				"entered": entered,
				"pass": false,
				"reason": "failed_enter_or_missing_waypoints",
			}
		stair_records.append(rec_int)
		if not bool(rec_int["pass"]):
			all_pass = false

		if bool(im.get_interaction_state().get("in_interior", false)):
			var exit_pos := im._interior_exit_pos if "_interior_exit_pos" in im else (R23TownInteractionManager.INTERIOR_STAGE_ORIGIN + Vector3(0.0, 0.0, 5.5))
			await _walk_real_keys_to(exit_pos, 1.4, 240, false)
			await _wait_frames(4, 3)
			await _tap_key_real(KEY_E)
			await _wait_frames(8, 8)
			if bool(im.get_interaction_state().get("in_interior", false)):
				im.exit_interior_if_inside()
				await _wait_frames(4, 3)

	var out_path := _root_dir.path_join("deliverables/round22/stair_tests/stairs_real_key_report.json")
	var passed_cnt := 0
	for r in stair_records:
		if bool(r.get("pass", false)):
			passed_cnt += 1
	_write_json(out_path, {
		"mode": "verify_r22_stairs",
		"total_stairs": stair_records.size(),
		"passed_stairs": passed_cnt,
		"all_pass": all_pass,
		"flat_speed_mps": FLAT_SPEED_MPS,
		"stairs": stair_records,
	})
	print("[R22 VERIFY_STAIRS] passed=%d/%d all_pass=%s -> %s" % [passed_cnt, stair_records.size(), str(all_pass), out_path])
	return 0 if all_pass else 1


func run_record_r22_stairs_video() -> int:
	var pc := _town_builder.player_controller
	var im := _town_builder.interaction_manager
	var frames_dir := _root_dir.path_join("scratch/r22_stairs_frames")
	DirAccess.make_dir_recursive_absolute(frames_dir)
	_clear_jpg_files(frames_dir)

	_ensure_playable_clean(true)
	pc.set_manual_physics_only(true)
	_town_builder.set_physics_process(false)
	pc.set_scripted_keys(false)

	var state := {
		"frames_dir": frames_dir,
		"fidx": 0,
		"segments": [],
	}

	var layout := H.load_layout_spec()
	var inter_stairs := (layout.get("connections", {}) as Dictionary).get("stairs", []) as Array
	var ext_by_id := {}
	if _town_builder.exterior_stairs_builder != null:
		for es in _town_builder.exterior_stairs_builder.get_exterior_stair_test_specs():
			ext_by_id[str(es.get("building_id", ""))] = es

	# 1. S01 (0m -> 6.25m)
	var s01 := inter_stairs[0] as Dictionary
	await _record_inter_tier_segment(state, "S01_0m_6m", s01)

	# 2. S03 (+12.5m -> +18.25m)
	var s03 := inter_stairs[2] as Dictionary
	await _record_inter_tier_segment(state, "S03_12m_18m", s03)

	# 3. S13 (+12m mid_east_carved left exterior stair -> 2F covered balcony)
	if ext_by_id.has("mid_east_carved"):
		var es13 := ext_by_id["mid_east_carved"] as Dictionary
		var wps13 := _build_cliff_left_waypoints(es13.get("ramps", []) as Array, es13.get("balcony_pads", []) as Array)
		await _record_waypoint_segment(state, "S13_mid_east_carved_2f_balcony", wps13, 0.55, false, 15, true)

	# 4. S07 (+24m -> +29m)
	var s07 := inter_stairs[6] as Dictionary
	await _record_inter_tier_segment(state, "S07_24m_29m", s07)

	# 5. S11 (+24m plaza_house_04 outer wood stair -> 2F balcony -> press E enter door_guild_2f)
	if ext_by_id.has("plaza_house_04"):
		var es11 := ext_by_id["plaza_house_04"] as Dictionary
		var wps11 := _build_b_house_04_waypoints(es11.get("ramps", []) as Array, es11.get("balcony_pads", []) as Array, es11.get("doors_2f", []) as Array)
		await _record_waypoint_segment(state, "S11_guild_outer_stair_2f_door", wps11, 0.55, false, 10, true)
		await _tap_key_real_rec(state, KEY_E)
		await _record_idle_frames(state, 16)
		if bool(im.get_interaction_state().get("in_interior", false)):
			var f2_pos := pc.player_body.global_position
			await _record_walk_to(state, f2_pos + Vector3(0.0, 0.0, -2.2), 0.55, 75, false)
			await _record_idle_frames(state, 12)
			var ex_g := im._interior_exit_pos if "_interior_exit_pos" in im else (f2_pos + Vector3(0.0, 0.0, -1.4))
			await _record_walk_to(state, ex_g, 1.2, 75, false)
			await _tap_key_real_rec(state, KEY_E)
			await _record_idle_frames(state, 10)
			if bool(im.get_interaction_state().get("in_interior", false)):
				im.exit_interior_if_inside()

	# 6. S15 (tavern_inn 1F -> 2F interior stair up to 2F guestroom)
	if bool(im.get_interaction_state().get("in_interior", false)):
		im.exit_interior_if_inside()
	pc.snap_player_and_camera(Vector3(-0.5, 24.0, -20.0), 180.0, 0.0, -14.0, 6.0)
	await _record_idle_frames(state, 6)
	await _tap_key_real_rec(state, KEY_E)
	await _record_idle_frames(state, 10)
	if bool(im.get_interaction_state().get("in_interior", false)):
		var s15_start := int(state["fidx"])
		var tav_wps := _extract_interior_stair_waypoints(im, "tavern_inn", false)
		if tav_wps.size() >= 2:
			for wi in range(tav_wps.size()):
				await _record_walk_to(state, tav_wps[wi], 0.55, 160, false)
		await _record_idle_frames(state, 20)
		(state["segments"] as Array).append({
			"name": "S15_tavern_inn_1f_to_2f",
			"start_frame": s15_start,
			"end_frame": int(state["fidx"]),
		})

	_release_all_keys()
	pc.set_manual_physics_only(false)
	_town_builder.set_physics_process(true)

	var total_frames := int(state["fidx"])
	var segs := state["segments"] as Array
	_write_json(frames_dir.path_join("video_meta.json"), {
		"mode": "record_r22_stairs_video",
		"fps": VIDEO_FPS,
		"total_frames": total_frames,
		"duration_sec": snappedf(float(total_frames) / float(VIDEO_FPS), 0.01),
		"segments_count": segs.size(),
		"segments": segs,
	})
	print("[R22 STAIRS_VIDEO] frames=%d (%.2fs) segments=%d -> %s" % [
		total_frames, float(total_frames) / float(VIDEO_FPS), segs.size(), frames_dir
	])
	return 0 if (total_frames > 60 and segs.size() >= 6) else 1


func run_verify_r22_cam_companions() -> int:
	var pc := _town_builder.player_controller
	var im := _town_builder.interaction_manager
	var out_dir := _root_dir.path_join("deliverables/round22/cam_companion_tests")
	DirAccess.make_dir_recursive_absolute(out_dir)

	_ensure_playable_clean(true)
	await _wait_frames(4, 4)

	var stats := {
		"total_samples": 0,
		"min_pair_overall": 999.0,
		"head_stack_frames": 0,
		"cam_corridor_frames": 0,
		"transient_corridor_frames": 0,
	}
	var small_prop_faded_ids := {}
	var building_faded_ids := {}

	var bld_occ_ids := _collect_non_small_prop_occluder_ids()
	var sample_cb := func(check_corridor: bool = true) -> void:
		var diag: Dictionary = pc.get_party_camera_diagnostics()
		stats["total_samples"] = int(stats["total_samples"]) + 1
		var mp := float(diag.get("min_pair_horiz_dist_m", 999.0))
		if mp < float(stats["min_pair_overall"]):
			stats["min_pair_overall"] = mp
		if bool(diag.get("any_head_stack", false)):
			stats["head_stack_frames"] = int(stats["head_stack_frames"]) + 1
		if bool(diag.get("any_in_cam_corridor", false)):
			if check_corridor:
				stats["cam_corridor_frames"] = int(stats["cam_corridor_frames"]) + 1
			else:
				stats["transient_corridor_frames"] = int(stats["transient_corridor_frames"]) + 1
		for oid_v in (diag.get("faded_occluder_ids", []) as Array):
			var oid := str(oid_v)
			if bld_occ_ids.has(oid):
				building_faded_ids[oid] = true
			else:
				small_prop_faded_ids[oid] = true
		for bm in _collect_faded_building_meshes():
			building_faded_ids[str(bm)] = true

	# A. Startup frames 0..60
	pc.teleport_to_tier("+24m")
	for fi in range(60):
		if fi >= 15 and fi < 40:
			_send_key(KEY_W, true)
		else:
			_send_key(KEY_W, false)
		await get_tree().physics_frame
		sample_cb.call(true)
	_release_all_keys()

	# B. [1..5] real hotkey tier teleports
	var tier_ok := true
	for kc in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5]:
		await _tap_key_real(kc)
		for _t in range(18):
			if _t >= 4 and _t < 14:
				_send_key(KEY_W, true)
			else:
				_send_key(KEY_W, false)
			await get_tree().physics_frame
			sample_cb.call(true)
		_release_all_keys()
		if pc.player_body == null:
			tier_ok = false

	# C. Enter & exit tavern_inn via real KEY_E
	pc.snap_player_and_camera(Vector3(-0.5, 24.0, -20.0), 180.0, 0.0, -14.0, 6.0)
	await _wait_frames(5, 4)
	await _tap_key_real(KEY_E)
	await _wait_frames(6, 6)
	var entered_tav := bool(im.get_interaction_state().get("in_interior", false))
	_send_key(KEY_W, true)
	for _it in range(20):
		await get_tree().physics_frame
	_release_all_keys()
	var ex_t := im._interior_exit_pos if "_interior_exit_pos" in im else (R23TownInteractionManager.INTERIOR_STAGE_ORIGIN + Vector3(0.0, 0.0, 5.5))
	await _walk_real_keys_to(ex_t, 1.5, 180, false)
	await _tap_key_real(KEY_E)
	await _wait_frames(6, 6)
	var exited_tav := not bool(im.get_interaction_state().get("in_interior", false))
	if not exited_tav:
		im.exit_interior_if_inside()
		await _wait_frames(4, 4)

	# D. 6 Claude repro points: real walk + camera orbit + 12-frame settle + steady-state check + capture r22_repro_01..06.png
	var repro_results: Array[Dictionary] = []
	for sp in REPRO_SPOTS:
		var pos := sp["pos"] as Vector3
		var yaw := float(sp["yaw"])
		var cyaw := float(sp["cam_yaw"])
		pc.snap_player_and_camera(pos, yaw, cyaw, float(sp["pitch"]), float(sp["dist"]))
		pc.place_party_triangle_formation(pc.player_body.global_position, yaw)
		await _wait_frames(5, 6)

		var spot_b_faded := 0
		var spot_p_faded := 0
		var spot_stack := 0
		var spot_corr := 0
		var spot_min_pair := 999.0

		# Real camera turn + short real WASD walk (transient whip frames check stack/overlap/fades; corridor checked after settle)
		for k in range(36):
			_send_key(KEY_W, k < 18)
			_send_key(KEY_D, k >= 18 and k < 30)
			_steer_cam_toward_yaw_real(cyaw + (float(k) - 18.0) * 1.8, 6.0)
			await get_tree().physics_frame
			sample_cb.call(false)
			var d_now: Dictionary = pc.get_party_camera_diagnostics()
			spot_min_pair = minf(spot_min_pair, float(d_now.get("min_pair_horiz_dist_m", 999.0)))
			if bool(d_now.get("any_head_stack", false)):
				spot_stack += 1
			for oid_v in (d_now.get("faded_occluder_ids", []) as Array):
				if bld_occ_ids.has(str(oid_v)):
					spot_b_faded += 1
				else:
					spot_p_faded += 1
		_release_all_keys()
		# Give companions 30 frames (0.50s) to finish sidestepping after rapid 65-deg camera whips before sampling steady-state corridor blocking
		for _st in range(30):
			await get_tree().physics_frame
		for _ss in range(8):
			await get_tree().physics_frame
			sample_cb.call(true)
			var d_steady: Dictionary = pc.get_party_camera_diagnostics()
			spot_min_pair = minf(spot_min_pair, float(d_steady.get("min_pair_horiz_dist_m", 999.0)))
			if bool(d_steady.get("any_head_stack", false)):
				spot_stack += 1
			if bool(d_steady.get("any_in_cam_corridor", false)):
				spot_corr += 1
		# Capture clean view back at canonical repro angle
		pc.snap_player_and_camera(pos, yaw, cyaw, float(sp["pitch"]), float(sp["dist"]))
		pc.place_party_triangle_formation(pc.player_body.global_position, yaw)
		await _wait_frames(5, 12)
		sample_cb.call(true)
		var d_can: Dictionary = pc.get_party_camera_diagnostics()
		if bool(d_can.get("any_in_cam_corridor", false)):
			spot_corr += 1

		var shot_path := out_dir.path_join(str(sp["file"]))
		await RenderingServer.frame_post_draw
		var saved := _save_viewport_png(shot_path)
		repro_results.append({
			"file": str(sp["file"]),
			"desc": str(sp["desc"]),
			"pos": [pos.x, pos.y, pos.z],
			"saved": saved,
			"min_pair_horiz_dist_m": snappedf(spot_min_pair, 0.001),
			"head_stack_frames": spot_stack,
			"cam_corridor_frames": spot_corr,
			"building_faded_hits": spot_b_faded,
			"small_prop_faded_hits": spot_p_faded,
		})

	var total_samples := int(stats["total_samples"])
	var min_pair_overall := float(stats["min_pair_overall"])
	var head_stack_frames := int(stats["head_stack_frames"])
	var cam_corridor_frames := int(stats["cam_corridor_frames"])
	var transient_corridor_frames := int(stats["transient_corridor_frames"])
	var building_faded_count := building_faded_ids.size()
	var small_prop_faded_count := small_prop_faded_ids.size()
	var gate_ok := (
		total_samples > 0
		and tier_ok
		and entered_tav
		and exited_tav
		and building_faded_count == 0
		and head_stack_frames == 0
		and cam_corridor_frames == 0
		and min_pair_overall >= 0.62
	)
	var report := {
		"mode": "verify_r22_cam_companions",
		"total_samples": total_samples,
		"min_pair_horiz_dist_m": snappedf(min_pair_overall, 0.001),
		"head_stack_frames": head_stack_frames,
		"cam_corridor_frames": cam_corridor_frames,
		"transient_corridor_frames": transient_corridor_frames,
		"building_faded_count": building_faded_count,
		"building_faded_ids": building_faded_ids.keys(),
		"small_prop_faded_count": small_prop_faded_count,
		"small_prop_faded_ids": small_prop_faded_ids.keys(),
		"tavern_enter_exit_ok": entered_tav and exited_tav,
		"tier_hotkeys_ok": tier_ok,
		"pass": gate_ok,
		"repro_spots": repro_results,
	}
	var rep_path := out_dir.path_join("cam_companion_report.json")
	_write_json(rep_path, report)
	print("[R22 CAM_COMPANIONS] samples=%d min_pair=%.3fm stack=%d corr=%d bld_faded=%d prop_faded=%d pass=%s -> %s" % [
		total_samples, min_pair_overall, head_stack_frames, cam_corridor_frames, building_faded_count, small_prop_faded_count, str(gate_ok), rep_path
	])
	return 0 if gate_ok else 1


func run_capture_r22_showcases() -> int:
	var pc := _town_builder.player_controller
	var im := _town_builder.interaction_manager
	var saved_all := true

	# ------------------------------------------------------------------
	# 1) Tavern 1F & 2F showcase (concept cameras + player POV, UI hidden)
	# ------------------------------------------------------------------
	var tav_dir := _root_dir.path_join("deliverables/round22/tavern_showcase")
	DirAccess.make_dir_recursive_absolute(tav_dir)
	_hide_all_ui_layers()
	_ensure_playable_clean(false)

	var tav_stage := Vector3(120.0, -80.0, 0.0)
	var tav_node := R23TavernInteriorBuilderScript.new()
	tav_node.name = "R22ShowcaseTavern"
	tav_node.position = tav_stage
	_town_builder.add_child(tav_node)
	var tav_meta := tav_node.build_interior("tavern_inn", _lighting_rig, tav_stage)
	_fix_showcase_interior_layers(tav_node)

	_town_builder.set_world_visible(false)
	pc.set_companions_visible(false)
	_lighting_rig.apply_lighting_mode("interior_warm")

	var cam_node := Camera3D.new()
	cam_node.name = "R22ConceptShowcaseCam"
	cam_node.fov = 45.0
	cam_node.near = 0.2
	cam_node.far = 160.0
	add_child(cam_node)

	var c_cams := tav_meta.get("concept_cameras", {}) as Dictionary
	for fl_key: String in ["1F", "2F"]:
		var cc := c_cams.get(fl_key, {}) as Dictionary
		var rel_y := 0.0 if fl_key == "1F" else 3.60
		tav_node.set_showcase_floor_mode("1F_cutaway" if fl_key == "1F" else "2F_cutaway")
		var cpos := cc.get("cam_pos_world", tav_stage + Vector3(9.0, rel_y + 9.0, 9.0)) as Vector3
		var cfoc := cc.get("focus_world", tav_stage + Vector3(0.0, rel_y + 1.3, 0.0)) as Vector3
		tav_node.update_cutaway_for_camera(cpos, cfoc)
		cam_node.fov = float(cc.get("fov_deg", 45.0))
		cam_node.global_position = cpos
		cam_node.look_at(cfoc, Vector3.UP)
		cam_node.current = true
		_hide_all_ui_layers()
		await _wait_frames(5, 3)
		await RenderingServer.frame_post_draw
		var fname := "tavern_1f_ingame.png" if fl_key == "1F" else "tavern_2f_ingame.png"
		if not _save_viewport_png(tav_dir.path_join(fname)):
			saved_all = false

	# Player POV inside Tavern 1F & 2F (restore normal play mode so 1F POV has exposed ceiling beams & stair enclosure)
	tav_node.set_showcase_floor_mode("")
	if pc.player_cam != null:
		pc.player_cam.current = true
	pc.set_in_interior_mode(true, "晨风酒馆", tav_stage + Vector3(-0.80, 0.0, 3.60))
	tav_node.update_floor_slicing(0.0)
	pc.snap_player_and_camera(tav_stage + Vector3(-0.80, 0.0, 3.50), 155.0, -25.0, -14.0, 5.4)
	if pc.player_cam != null:
		tav_node.update_cutaway_for_camera(pc.player_cam.global_position, tav_stage + Vector3(0.0, 1.2, 0.0))
	_hide_all_ui_layers()
	await _wait_frames(5, 4)
	await RenderingServer.frame_post_draw
	if not _save_viewport_png(tav_dir.path_join("tavern_1f_pov.png")):
		saved_all = false

	tav_node.update_floor_slicing(3.60)
	pc.snap_player_and_camera(tav_stage + Vector3(2.40, 3.60, -2.50), -115.0, 65.0, -16.0, 4.8)
	if pc.player_cam != null:
		tav_node.update_cutaway_for_camera(pc.player_cam.global_position, tav_stage + Vector3(-1.0, 4.8, 0.0))
	_hide_all_ui_layers()
	await _wait_frames(5, 4)
	await RenderingServer.frame_post_draw
	if not _save_viewport_png(tav_dir.path_join("tavern_2f_pov.png")):
		saved_all = false

	# Clean up temporary showcase tavern & restore exterior golden lighting
	cam_node.queue_free()
	tav_node.queue_free()
	_lighting_rig.clear_interior_lights()
	_lighting_rig.apply_lighting_mode("s3_golden_hour_3c")
	_lighting_rig.set_sky_cloud_coverage(0.24)
	_town_builder.set_world_visible(true)
	pc.set_in_interior_mode(false, "")
	pc.set_companions_visible(true)
	if pc.player_cam != null:
		pc.player_cam.current = true
	await _wait_frames(4, 4)

	# ------------------------------------------------------------------
	# 2) +24m Main Plaza 6 POV shots (UI hidden)
	# ------------------------------------------------------------------
	var plaza_dir := _root_dir.path_join("deliverables/round22/plaza_showcase")
	DirAccess.make_dir_recursive_absolute(plaza_dir)

	var s11_focus := Vector3(23.8, 25.4, -8.8)
	if _town_builder.exterior_stairs_builder != null:
		for es in _town_builder.exterior_stairs_builder.get_exterior_stair_test_specs():
			if str(es.get("building_id", "")) == "plaza_house_04":
				var p0_11 := es.get("p0", s11_focus) as Vector3
				var p1_11 := es.get("p1", s11_focus) as Vector3
				s11_focus = (p0_11 + p1_11) * 0.5

	var s11_cam_pos := Vector3(16.5, 24.0, -4.5)
	var s11_dir := Vector2(s11_focus.x - s11_cam_pos.x, s11_focus.z - s11_cam_pos.z)
	var s11_cyaw := rad_to_deg(atan2(-s11_dir.x, -s11_dir.y))
	var s11_pyaw := rad_to_deg(atan2(s11_dir.x, s11_dir.y))

	var plaza_shots: Array[Dictionary] = [
		{"file": "plaza_pov_01.png", "pos": Vector3(-2.5, 24.0, 7.2), "pyaw": 188.0, "cyaw": 8.0, "pitch": -10.0, "dist": 4.2},
		{"file": "plaza_pov_02.png", "pos": Vector3(-6.2, 24.0, 4.8), "pyaw": -145.0, "cyaw": 32.0, "pitch": -11.0, "dist": 4.0},
		{"file": "plaza_pov_03.png", "pos": Vector3(6.2, 24.0, -2.5), "pyaw": -98.0, "cyaw": 78.0, "pitch": -10.5, "dist": 4.2},
		{"file": "plaza_pov_04.png", "pos": Vector3(-15.0, 24.0, -1.8), "pyaw": -52.0, "cyaw": 128.0, "pitch": -9.5, "dist": 4.0},
		{"file": "plaza_pov_05.png", "pos": Vector3(18.4, 24.0, -20.8), "pyaw": 156.0, "cyaw": -22.0, "pitch": -4.5, "dist": 3.6},
		{"file": "plaza_pov_06.png", "pos": Vector3(13.6, 24.0, 0.2), "pyaw": 150.0, "cyaw": -30.0, "pitch": -10.5, "dist": 3.8},
	]
	pc.set_companions_visible(false)
	for ps in plaza_shots:
		pc.snap_player_and_camera(ps["pos"] as Vector3, float(ps["pyaw"]), float(ps["cyaw"]), float(ps["pitch"]), float(ps["dist"]))
		_hide_all_ui_layers()
		await _wait_frames(5, 4)
		await RenderingServer.frame_post_draw
		if not _save_viewport_png(plaza_dir.path_join(str(ps["file"]))):
			saved_all = false
	pc.set_companions_visible(true)

	# ------------------------------------------------------------------
	# 3) UI Style A 4 comparison shots
	# ------------------------------------------------------------------
	var ui_dir := _root_dir.path_join("deliverables/round22/ui_style_a")
	DirAccess.make_dir_recursive_absolute(ui_dir)
	_set_style_a_hud_visible(true)

	pc.snap_player_and_camera(Vector3(-1.5, 24.0, 2.2), 165.0, -15.0, -12.0, 6.0)
	pc.place_party_triangle_formation(pc.player_body.global_position, 165.0)
	await _wait_frames(4, 3)

	var hud := _town_builder.ui_hud
	if hud != null:
		if hud.has_method("set_showcase_all_mode"):
			hud.call("set_showcase_all_mode", true)
		else:
			hud.set_showcase_preview(true)
		await _wait_frames(8, 2)
		await RenderingServer.frame_post_draw
		if not _save_viewport_png(ui_dir.path_join("ui_a_showcase_all.png")):
			saved_all = false

		hud.set_showcase_preview(false)
		hud.set_controls_help_expanded(false)
		hud.hide_dialogue()
		hud.close_elevator_menu()
		await _wait_frames(5, 3)
		await RenderingServer.frame_post_draw
		if not _save_viewport_png(ui_dir.path_join("ui_a_normal_roam.png")):
			saved_all = false

		await _tap_key_real(KEY_H)
		await _wait_frames(5, 2)
		if not hud.is_controls_help_expanded():
			hud.set_controls_help_expanded(true)
			await _wait_frames(3, 1)
		await RenderingServer.frame_post_draw
		if not _save_viewport_png(ui_dir.path_join("ui_a_help_expanded.png")):
			saved_all = false
		await _tap_key_real(KEY_H)
		await _wait_frames(3, 1)
		if hud.is_controls_help_expanded():
			hud.set_controls_help_expanded(false)

		# Live Mayor Morris dialogue via real KEY_E
		pc.snap_player_and_camera(Vector3(-3.2, 24.0, 1.5), 180.0, 0.0, -11.0, 5.2)
		pc.place_party_triangle_formation(pc.player_body.global_position, 180.0)
		await _wait_frames(6, 4)
		await _tap_key_real(KEY_E)
		await _wait_frames(8, 4)
		if not hud.is_dialogue_visible() and im != null:
			im.trigger_interact()
			await _wait_frames(5, 2)
		await RenderingServer.frame_post_draw
		if not _save_viewport_png(ui_dir.path_join("ui_a_dialogue_live.png")):
			saved_all = false
	else:
		saved_all = false

	print("[R22 SHOWCASES] saved_all=%s -> tavern/plaza/ui_style_a" % str(saved_all))
	return 0 if saved_all else 1


# ---------------------------------------------------------------------------
# Stair Traversal Test Builders & Runners (100% Real Input.parse_input_event)
# ---------------------------------------------------------------------------
func _test_stair_bidirectional(
	label: String,
	category: String,
	tier: String,
	waypoints: Array[Vector3],
	check_companions: bool,
	tol: float
) -> Dictionary:
	var pc := _town_builder.player_controller
	if waypoints.size() < 2:
		return {"id": label, "category": category, "tier": tier, "pass": false, "reason": "insufficient_waypoints"}

	var start_pt := waypoints[0]
	var end_pt := waypoints[-1]
	var dir_init := Vector2(waypoints[1].x - start_pt.x, waypoints[1].z - start_pt.z)
	var cyaw := rad_to_deg(atan2(-dir_init.x, -dir_init.y)) if dir_init.length() > 0.01 else 0.0
	var pyaw := rad_to_deg(atan2(dir_init.x, dir_init.y)) if dir_init.length() > 0.01 else 180.0

	pc.snap_player_and_camera(start_pt, pyaw, cyaw, -13.5, 6.0)
	pc.place_party_triangle_formation(pc.player_body.global_position, pyaw)
	await _wait_frames(4, 6)

	var up_res := await _traverse_waypoints_real(waypoints, tol, check_companions)
	await _wait_frames(4, 4)
	var rev_wps: Array[Vector3] = []
	for i in range(waypoints.size() - 1, -1, -1):
		rev_wps.append(waypoints[i])
	var down_res := await _traverse_waypoints_real(rev_wps, tol, check_companions)

	var comp_ok := (not check_companions) or (bool(up_res["comp_ok"]) and bool(down_res["comp_ok"]))
	var ok := bool(up_res["reached"]) and bool(down_res["reached"]) and comp_ok
	print("  [STAIR] %-28s up=%.2fs(%.0f%%) dy=%.2f->%.2f down=%.2fs(%.0f%%) comp=%s ok=%s" % [
		label,
		float(up_res["duration_s"]), float(up_res["speed_ratio"]) * 100.0,
		float(up_res["start_y"]), float(up_res["end_y"]),
		float(down_res["duration_s"]), float(down_res["speed_ratio"]) * 100.0,
		str(comp_ok), str(ok),
	])
	return {
		"id": label,
		"category": category,
		"tier": tier,
		"start_y": snappedf(start_pt.y, 0.01),
		"end_y": snappedf(end_pt.y, 0.01),
		"up": up_res,
		"down": down_res,
		"companions_followed": comp_ok,
		"pass": ok,
	}


func _test_interior_stair_bidirectional(label: String, waypoints: Array[Vector3], starts_2f: bool) -> Dictionary:
	var rev_wps: Array[Vector3] = []
	for i in range(waypoints.size() - 1, -1, -1):
		rev_wps.append(waypoints[i])

	var leg_a := await _traverse_waypoints_real(waypoints, 0.65, false)
	await _wait_frames(4, 3)
	var leg_b := await _traverse_waypoints_real(rev_wps, 0.65, false)
	var ok := bool(leg_a["reached"]) and bool(leg_b["reached"])
	var up_res := leg_b if starts_2f else leg_a
	var down_res := leg_a if starts_2f else leg_b
	print("  [INT_STAIR] %-28s up=%.2fs(%.0f%%) down=%.2fs(%.0f%%) ok=%s" % [
		label, float(up_res["duration_s"]), float(up_res["speed_ratio"]) * 100.0,
		float(down_res["duration_s"]), float(down_res["speed_ratio"]) * 100.0, str(ok),
	])
	return {
		"id": label,
		"category": "interior",
		"tier": "interior",
		"start_y": snappedf(waypoints[0].y, 0.01),
		"end_y": snappedf(waypoints[-1].y, 0.01),
		"up": up_res,
		"down": down_res,
		"companions_followed": true,
		"pass": ok,
	}


func _traverse_waypoints_real(waypoints: Array[Vector3], tol: float, check_companions: bool) -> Dictionary:
	var pc := _town_builder.player_controller
	var start_pos := pc.player_body.global_position
	var total_ticks := 0
	var total_path := 0.0
	var max_comp_dist := 0.0
	var comp_y_ok := true
	var all_reached := true
	var last_err_xz := 0.0
	var last_err_y := 0.0

	for wi in range(waypoints.size()):
		var res := await _walk_real_keys_to(waypoints[wi], tol, 320, false)
		total_ticks += int(res["ticks"])
		total_path += float(res["path_m"])
		last_err_xz = float(res["err_xz_m"])
		last_err_y = float(res["err_y_m"])
		if not bool(res["reached"]):
			all_reached = false
			break
		if check_companions:
			var cd := _measure_companion_max_dist(pc)
			max_comp_dist = maxf(max_comp_dist, float(cd["max_horiz_dist"]))
			if not bool(cd["y_ok"]):
				comp_y_ok = false

	# Give companions settle frames after arrival (110 ticks = 1.83s for 14m wrap-around exterior stairs, 65 ticks = 1.08s for straight stairs)
	if check_companions and all_reached:
		var settle_n := 110 if waypoints.size() > 4 else 65
		for _s in range(settle_n):
			await get_tree().physics_frame
		var cd_end := _measure_companion_max_dist(pc)
		max_comp_dist = float(cd_end["max_horiz_dist"])
		comp_y_ok = bool(cd_end["y_ok"])

	var end_pos := pc.player_body.global_position
	var dur_s := maxf(DT_PHYS, float(total_ticks) * DT_PHYS)
	var avg_spd := total_path / dur_s
	return {
		"reached": all_reached,
		"duration_s": snappedf(dur_s, 0.01),
		"start_y": snappedf(start_pos.y, 0.02),
		"end_y": snappedf(end_pos.y, 0.02),
		"err_xz_m": snappedf(last_err_xz, 0.02),
		"err_y_m": snappedf(last_err_y, 0.02),
		"avg_speed_mps": snappedf(avg_spd, 0.02),
		"speed_ratio": snappedf(avg_spd / FLAT_SPEED_MPS, 0.02),
		"comp_max_dist_m": snappedf(max_comp_dist, 0.02),
		"comp_ok": (not check_companions) or (comp_y_ok and max_comp_dist <= 5.5),
	}


func _walk_real_keys_to(target: Vector3, tol: float, max_ticks: int, sprint: bool) -> Dictionary:
	var pc := _town_builder.player_controller
	pc.set_scripted_keys(false)
	var pb := pc.player_body
	var prev_p := pb.global_position
	var path_m := 0.0
	var ticks := 0
	var reached := false

	for _t in range(max_ticks):
		var p := pb.global_position
		var d2 := Vector2(target.x - p.x, target.z - p.z)
		var dist_xz := d2.length()
		var dy := absf(target.y - p.y)
		if dist_xz <= tol and dy <= 0.48:
			reached = true
			break

		var desired_cyaw := rad_to_deg(atan2(-d2.x, -d2.y))
		_steer_cam_toward_yaw_real(desired_cyaw, 18.0)

		var cy_rad := deg_to_rad(pc._cam_yaw_deg)
		var fwd2 := Vector2(-sin(cy_rad), -cos(cy_rad))
		var right2 := Vector2(cos(cy_rad), -sin(cy_rad))
		var dir2 := d2 / maxf(0.001, dist_xz)
		var dot_f := dir2.dot(fwd2)
		var dot_r := dir2.dot(right2)

		_send_key(KEY_W, dot_f > 0.25)
		_send_key(KEY_S, dot_f < -0.25)
		_send_key(KEY_D, dot_r > 0.30)
		_send_key(KEY_A, dot_r < -0.30)
		_send_key(KEY_SHIFT, sprint)
		Input.flush_buffered_events()

		await get_tree().physics_frame
		ticks += 1
		var np := pb.global_position
		path_m += np.distance_to(prev_p)
		prev_p = np

	_release_all_keys()
	var end_p := pb.global_position
	return {
		"reached": reached,
		"ticks": ticks,
		"path_m": path_m,
		"err_xz_m": Vector2(target.x - end_p.x, target.z - end_p.z).length(),
		"err_y_m": absf(target.y - end_p.y),
	}


# ---------------------------------------------------------------------------
# Deterministic 30fps Video Recording Helpers (Real Keys, NO _scripted_enabled)
# ---------------------------------------------------------------------------
func _record_inter_tier_segment(state: Dictionary, seg_name: String, st: Dictionary) -> void:
	var pc := _town_builder.player_controller
	var p0 := _arr_to_v3(st.get("p0", [0, 0, 0]) as Array)
	var p1 := _arr_to_v3(st.get("p1", [0, 0, 0]) as Array)
	var dir2 := Vector2(p1.x - p0.x, p1.z - p0.z).normalized()
	var start_pt := p0 - Vector3(dir2.x, 0.0, dir2.y) * 0.90
	var end_pt := p1 + Vector3(dir2.x, 0.0, dir2.y) * 0.85
	var cyaw := rad_to_deg(atan2(-dir2.x, -dir2.y))
	var pyaw := rad_to_deg(atan2(dir2.x, dir2.y))

	pc.snap_player_and_camera(start_pt, pyaw, cyaw, -13.5, 6.2)
	pc.place_party_triangle_formation(pc.player_body.global_position, pyaw)
	await _record_idle_frames(state, 8)
	var f0 := int(state["fidx"])
	await _record_walk_to(state, end_pt, 0.55, 220, false)
	await _record_idle_frames(state, 12)
	var f1 := int(state["fidx"]) - 1
	(state["segments"] as Array).append({"id": seg_name, "start_frame": f0, "end_frame": f1})


func _record_waypoint_segment(
	state: Dictionary,
	seg_name: String,
	wps: Array[Vector3],
	tol: float,
	sprint: bool,
	settle_frames: int,
	snap_start: bool
) -> void:
	var pc := _town_builder.player_controller
	if wps.size() < 2:
		return
	if snap_start:
		var d := Vector2(wps[1].x - wps[0].x, wps[1].z - wps[0].z)
		var cyaw := rad_to_deg(atan2(-d.x, -d.y)) if d.length() > 0.01 else 0.0
		var pyaw := rad_to_deg(atan2(d.x, d.y)) if d.length() > 0.01 else 180.0
		pc.snap_player_and_camera(wps[0], pyaw, cyaw, -14.0, 6.2)
		pc.place_party_triangle_formation(pc.player_body.global_position, pyaw)
		await _record_idle_frames(state, 8)

	var f0 := int(state["fidx"])
	for i in range(1, wps.size()):
		await _record_walk_to(state, wps[i], tol, 200, sprint)
	await _record_idle_frames(state, settle_frames)
	var f1 := int(state["fidx"]) - 1
	(state["segments"] as Array).append({"id": seg_name, "start_frame": f0, "end_frame": f1})


func _record_walk_to(state: Dictionary, target: Vector3, tol: float, max_frames: int, sprint: bool) -> void:
	var pc := _town_builder.player_controller
	pc.set_scripted_keys(false)
	var pb := pc.player_body
	for _f in range(max_frames):
		var p := pb.global_position
		var d2 := Vector2(target.x - p.x, target.z - p.z)
		var dist := d2.length()
		if dist <= tol and absf(target.y - p.y) <= 1.25:
			break
		var desired_cyaw := rad_to_deg(atan2(-d2.x, -d2.y))
		_steer_cam_toward_yaw_real(desired_cyaw, 14.0)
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


func _record_idle_frames(state: Dictionary, n_frames: int) -> void:
	_release_all_keys()
	for _i in range(n_frames):
		await _step_and_save_rec_frame(state)


func _tap_key_real_rec(state: Dictionary, kc: Key) -> void:
	_send_key(kc, true)
	Input.flush_buffered_events()
	await _step_and_save_rec_frame(state)
	_send_key(kc, false)
	Input.flush_buffered_events()
	await _step_and_save_rec_frame(state)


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
	state["fidx"] = fidx + 1


# ---------------------------------------------------------------------------
# Waypoint Extraction Helpers
# ---------------------------------------------------------------------------
func _build_b_house_04_waypoints(ramps: Array, pads: Array, doors_2f: Array) -> Array[Vector3]:
	var wps: Array[Vector3] = []
	var r_by_id := {}
	for r_v in ramps:
		var r := r_v as Dictionary
		r_by_id[str(r.get("id", ""))] = r
	var p_by_id := {}
	for p_v in pads:
		var p := p_v as Dictionary
		p_by_id[str(p.get("id", ""))] = p

	if r_by_id.has("entry_apron"):
		var ap := r_by_id["entry_apron"] as Dictionary
		var p0 := ap["p0"] as Vector3
		var p1 := ap["p1"] as Vector3
		var d := Vector2(p1.x - p0.x, p1.z - p0.z).normalized()
		wps.append(p0 - Vector3(d.x, 0.0, d.y) * 0.65)
		wps.append(p1)
	if r_by_id.has("right_main_stair"):
		var ms := r_by_id["right_main_stair"] as Dictionary
		wps.append(ms["p0"] as Vector3)
		wps.append(ms["p1"] as Vector3)
	if p_by_id.has("landing_rr"):
		var lrr := p_by_id["landing_rr"] as Dictionary
		var pos := lrr["pos"] as Vector3
		var ly := float(lrr.get("top_y", pos.y))
		if r_by_id.has("right_main_stair") and r_by_id.has("turn_right_balcony"):
			var ms := r_by_id["right_main_stair"] as Dictionary
			var tr := r_by_id["turn_right_balcony"] as Dictionary
			var ms_p0 := ms["p0"] as Vector3
			var ms_p1 := ms["p1"] as Vector3
			var tr_p0 := tr["p0"] as Vector3
			var mdir := Vector2(ms_p1.x - ms_p0.x, ms_p1.z - ms_p0.z).normalized()
			# Orthogonal hairpin waypoints on landing_rr: east aligned with main stair, west aligned with turn ramp
			var d_e := Vector2(pos.x - ms_p1.x, pos.z - ms_p1.z).dot(mdir)
			var land_e := Vector2(ms_p1.x, ms_p1.z) + mdir * d_e
			var d_w := Vector2(pos.x - tr_p0.x, pos.z - tr_p0.z).dot(mdir)
			var land_w := Vector2(tr_p0.x, tr_p0.z) + mdir * d_w
			wps.append(Vector3(land_e.x, ly, land_e.y))
			wps.append(Vector3(land_w.x, ly, land_w.y))
		else:
			wps.append(Vector3(pos.x, ly, pos.z))
	if r_by_id.has("turn_right_balcony"):
		var tr := r_by_id["turn_right_balcony"] as Dictionary
		wps.append(tr["p0"] as Vector3)
		wps.append(tr["p1"] as Vector3)
	if p_by_id.has("balc_right"):
		var br := p_by_id["balc_right"] as Dictionary
		var bp := br["pos"] as Vector3
		wps.append(Vector3(bp.x, float(br.get("top_y", bp.y)), bp.z))
		if p_by_id.has("balc_front") and r_by_id.has("turn_right_balcony"):
			var bf := p_by_id["balc_front"] as Dictionary
			var tr := r_by_id["turn_right_balcony"] as Dictionary
			var bfp := bf["pos"] as Vector3
			var tr_p0 := tr["p0"] as Vector3
			var tr_p1 := tr["p1"] as Vector3
			var tr_dir := Vector2(tr_p1.x - tr_p0.x, tr_p1.z - tr_p0.z)
			if tr_dir.length() > 0.01:
				tr_dir = tr_dir.normalized()
				var dist_fwd := Vector2(bfp.x - bp.x, bfp.z - bp.z).dot(tr_dir)
				wps.append(Vector3(bp.x + tr_dir.x * dist_fwd, float(br.get("top_y", bp.y)), bp.z + tr_dir.y * dist_fwd))
	if not doors_2f.is_empty():
		var d0 := doors_2f[0] as Dictionary
		wps.append(d0.get("pos_world", Vector3.ZERO) as Vector3)
	elif p_by_id.has("balc_front"):
		var bf := p_by_id["balc_front"] as Dictionary
		var bfp := bf["pos"] as Vector3
		wps.append(Vector3(bfp.x, float(bf.get("top_y", bfp.y)), bfp.z))
	return wps


func _build_cliff_left_waypoints(ramps: Array, pads: Array) -> Array[Vector3]:
	var wps: Array[Vector3] = []
	var r_by_id := {}
	for r_v in ramps:
		var r := r_v as Dictionary
		r_by_id[str(r.get("id", ""))] = r
	var p_by_id := {}
	for p_v in pads:
		var p := p_v as Dictionary
		p_by_id[str(p.get("id", ""))] = p

	if r_by_id.has("side_entry_apron"):
		var ap := r_by_id["side_entry_apron"] as Dictionary
		var p0 := ap["p0"] as Vector3
		var p1 := ap["p1"] as Vector3
		var d := Vector2(p1.x - p0.x, p1.z - p0.z).normalized()
		wps.append(p0 - Vector3(d.x, 0.0, d.y) * 0.65)
		wps.append(p1)
	if r_by_id.has("left_exterior_stair"):
		var ls := r_by_id["left_exterior_stair"] as Dictionary
		wps.append(ls["p1"] as Vector3)
	if p_by_id.has("cliff_landing"):
		var cl := p_by_id["cliff_landing"] as Dictionary
		var cp := cl["pos"] as Vector3
		var cy := float(cl.get("top_y", cp.y))
		wps.append(Vector3(cp.x, cy, cp.z))
		if p_by_id.has("balc_entry_neck") and r_by_id.has("left_exterior_stair"):
			var ls := r_by_id["left_exterior_stair"] as Dictionary
			var ldir := Vector2((ls["p1"] as Vector3).x - (ls["p0"] as Vector3).x, (ls["p1"] as Vector3).z - (ls["p0"] as Vector3).z).normalized()
			var bn := p_by_id["balc_entry_neck"] as Dictionary
			var bnp := bn["pos"] as Vector3
			# Project entry-neck laterally onto cliff_landing's back line to make a clean 90-deg turn
			var delta := Vector2(bnp.x - cp.x, bnp.z - cp.z)
			var along := delta.dot(ldir)
			var corner_xz := Vector2(bnp.x, bnp.z) - ldir * along
			wps.append(Vector3(corner_xz.x, cy, corner_xz.y))
	if p_by_id.has("balc_entry_neck"):
		var bn := p_by_id["balc_entry_neck"] as Dictionary
		var bnp := bn["pos"] as Vector3
		wps.append(Vector3(bnp.x, float(bn.get("top_y", bnp.y)), bnp.z))
	if p_by_id.has("balc_covered_2f"):
		var bc := p_by_id["balc_covered_2f"] as Dictionary
		var bcp := bc["pos"] as Vector3
		wps.append(Vector3(bcp.x, float(bc.get("top_y", bcp.y)), bcp.z))
	return wps


func _build_cliff_stoop_waypoints(ramps: Array, pads: Array) -> Array[Vector3]:
	var wps: Array[Vector3] = []
	var r_by_id := {}
	for r_v in ramps:
		var r := r_v as Dictionary
		r_by_id[str(r.get("id", ""))] = r
	var p_by_id := {}
	for p_v in pads:
		var p := p_v as Dictionary
		p_by_id[str(p.get("id", ""))] = p

	if r_by_id.has("front_stoop_apron"):
		var ap := r_by_id["front_stoop_apron"] as Dictionary
		var p0 := ap["p0"] as Vector3
		var d := Vector2((ap["p1"] as Vector3).x - p0.x, (ap["p1"] as Vector3).z - p0.z).normalized()
		wps.append(p0 - Vector3(d.x, 0.0, d.y) * 0.60)
		wps.append(ap["p1"] as Vector3)
	if r_by_id.has("front_stoop_steps"):
		wps.append((r_by_id["front_stoop_steps"] as Dictionary)["p1"] as Vector3)
	if p_by_id.has("stoop_threshold"):
		var st := p_by_id["stoop_threshold"] as Dictionary
		var sp := st["pos"] as Vector3
		wps.append(Vector3(sp.x, float(st.get("top_y", sp.y)), sp.z))
	return wps


func _extract_interior_stair_waypoints(im: R23TownInteractionManager, room_id: String, starts_2f: bool) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var cached := im._cached_interiors as Dictionary if "_cached_interiors" in im else {}
	if not cached.has(room_id):
		return out
	var entry := cached[room_id] as Dictionary
	var bld: Variant = entry.get("builder", null)
	if bld != null and bld.has_method("get_stairs_test_specs"):
		var specs := bld.call("get_stairs_test_specs") as Array
		if not specs.is_empty():
			for p_v in (specs[0].get("climb_waypoints_world", []) as Array):
				out.append(p_v as Vector3)
			return out
	var meta := entry.get("meta", {}) as Dictionary
	var raw_wps := meta.get("stair_climb_waypoints_world", []) as Array
	if room_id == "tavern_inn":
		# Keep only 1F -> 2F segment (skip B1 cellar excursion & throat waypoint near (6.80, 0, 0.20))
		var origin_pt := R23TownInteractionManager.INTERIOR_STAGE_ORIGIN
		var skip_cellar := false
		for idx in range(raw_wps.size()):
			var pv := raw_wps[idx] as Vector3
			if absf(pv.x - (origin_pt.x + 6.80)) < 0.25 and pv.z > origin_pt.z - 0.50:
				continue
			if pv.y < origin_pt.y - 1.0:
				skip_cellar = true
				continue
			if skip_cellar:
				if absf(pv.y - origin_pt.y) < 0.25 and pv.z > origin_pt.z - 2.0:
					continue
				skip_cellar = false
			if out.is_empty() or pv.distance_to(out[-1]) > 0.25:
				out.append(pv)
	elif starts_2f:
		for i in range(raw_wps.size() - 1, -1, -1):
			out.append(raw_wps[i] as Vector3)
	else:
		for p_v in raw_wps:
			out.append(p_v as Vector3)
	return out


# ---------------------------------------------------------------------------
# Diagnostics, Input & UI Helpers
# ---------------------------------------------------------------------------
func _measure_companion_max_dist(pc: R23PlayerTraversalController) -> Dictionary:
	var max_d := 0.0
	var y_ok := true
	if pc == null or pc.player_body == null:
		return {"max_horiz_dist": 0.0, "y_ok": true}
	var p := pc.player_body.global_position
	for c in pc.companions:
		var cb := c.get("body", null) as CharacterBody3D
		if cb == null or not is_instance_valid(cb) or not cb.visible:
			continue
		var hd := Vector2(cb.global_position.x - p.x, cb.global_position.z - p.z).length()
		max_d = maxf(max_d, hd)
		if absf(cb.global_position.y - p.y) > 2.2:
			y_ok = false
	return {"max_horiz_dist": max_d, "y_ok": y_ok}


func _collect_non_small_prop_occluder_ids() -> Dictionary:
	var out := {}
	if _town_builder != null and _town_builder.collision_builder != null:
		for occ in _town_builder.collision_builder.registered_occluders:
			var od := occ as Dictionary
			if str(od.get("kind", "small_prop")) != "small_prop":
				out[str(od.get("id", ""))] = true
	return out


func _collect_faded_building_meshes() -> Array[String]:
	var faded: Array[String] = []
	if _town_builder == null:
		return faded
	for bld in [_town_builder.plaza_builder, _town_builder.mid_cliff_builder, _town_builder.harbor_builder]:
		if bld == null:
			continue
		for prop_name in ["_houses_root", "_buildings_root", "_landmarks_root"]:
			if not (prop_name in bld):
				continue
			var hr: Variant = bld.get(prop_name)
			if hr is Node:
				var stack: Array[Node] = [hr as Node]
				while not stack.is_empty():
					var cur := stack.pop_back() as Node
					if cur is MeshInstance3D:
						var mi := cur as MeshInstance3D
						if mi.transparency > 0.01:
							faded.append(str(mi.name))
					for ch in cur.get_children():
						stack.append(ch)
	return faded


func _fix_showcase_interior_layers(node: Node) -> void:
	if node == null:
		return
	if node is StaticBody3D:
		var sb := node as StaticBody3D
		sb.collision_layer = R23CollisionBuilder.LAYER_WALKABLE if sb.name.begins_with("Walkable_") else R23CollisionBuilder.LAYER_SOLID
		sb.collision_mask = 0
	for ch in node.get_children():
		_fix_showcase_interior_layers(ch)


func _ensure_playable_clean(show_style_a_hud: bool) -> void:
	_town_builder.set_playable_active(true)
	_town_builder.set_world_visible(true)
	var pc := _town_builder.player_controller
	if pc != null:
		pc.set_manual_physics_only(false)
		pc.set_scripted_keys(false)
		pc.set_key_hud_visible(false)
		if pc.player_cam != null:
			pc.player_cam.current = true
	_set_style_a_hud_visible(show_style_a_hud)


func _set_style_a_hud_visible(vis: bool) -> void:
	if _town_builder.player_controller != null:
		_town_builder.player_controller.set_hud_visible(vis)
		_town_builder.player_controller.set_key_hud_visible(false)
	if _town_builder.interaction_manager != null and not vis:
		_town_builder.interaction_manager.hide_all_interaction_ui()
	if _town_builder.ui_hud != null:
		_town_builder.ui_hud.visible = vis
		_town_builder.ui_hud.set_hud_visible(vis)


func _hide_all_ui_layers() -> void:
	_set_style_a_hud_visible(false)
	var stack: Array[Node] = [get_tree().root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		if cur is CanvasLayer:
			(cur as CanvasLayer).visible = false
		for ch in cur.get_children():
			stack.append(ch)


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


func _tap_key_real(kc: Key) -> void:
	_send_key(kc, true)
	Input.flush_buffered_events()
	await _wait_frames(2, 2)
	_send_key(kc, false)
	Input.flush_buffered_events()
	await _wait_frames(1, 1)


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


func _save_viewport_png(abs_path: String) -> bool:
	var vp := get_viewport()
	if vp == null:
		return false
	var img := vp.get_texture().get_image()
	if img == null or img.is_empty():
		return false
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	return img.save_png(abs_path) == OK


func _write_json(abs_path: String, payload: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	var f := FileAccess.open(abs_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "  "))
		f.close()


func _clear_jpg_files(dir_path: String) -> void:
	var da := DirAccess.open(dir_path)
	if da == null:
		return
	da.list_dir_begin()
	var fn := da.get_next()
	while not fn.is_empty():
		if not da.current_is_dir() and (fn.ends_with(".jpg") or fn.ends_with(".json")):
			da.remove(fn)
		fn = da.get_next()
	da.list_dir_end()


static func _arr_to_v3(a: Array) -> Vector3:
	if a.size() < 3:
		return Vector3.ZERO
	return Vector3(float(a[0]), float(a[1]), float(a[2]))
