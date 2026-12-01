extends Node
class_name C4RealPlayGate

## Round 21 Permanent Real-Play Gate (--r21-mode=verify_real_play_gate)
## Enforces all 4 automated runtime/visual/performance gates from docs/实机防雷检测规范.md:
##   G1: Real-key E + WASD entry/walk/hotkey-guard/exit across all 3 interior doors + luma/std black-screen checks
##   G2: Real _process camera smoothness & anti-jitter kinematics over 330 render frames
##   G3: Static coplanar Z-fighting scan + dynamic GPU burst A->B->A pixel flicker & binary pop checks
##   G4: Honest cold-start + steady-state real-play performance profiling (HUD visible, zero cheat warmup)

var _town_builder: C4WindbellTownBuilder = null
var _lighting_rig: C4GoldenLightingRig = null
var _hero_cam: Camera3D = null
var _project_root: String = ""
var _out_dir: String = ""
var _burst_dir: String = ""
var _is_baseline: bool = false

var _pressed_keys: Dictionary = {}


func setup(
	town_builder: C4WindbellTownBuilder,
	lighting_rig: C4GoldenLightingRig,
	hero_cam: Camera3D,
	project_root: String,
	gate_tag: String = ""
) -> void:
	_town_builder = town_builder
	_lighting_rig = lighting_rig
	_hero_cam = hero_cam
	_project_root = project_root
	_is_baseline = (gate_tag == "baseline")
	if _is_baseline:
		_out_dir = _project_root.path_join("deliverables/round21/real_play_gate/baseline")
		_burst_dir = _project_root.path_join("scratch/r21_gate_bursts_baseline")
	else:
		_out_dir = _project_root.path_join("deliverables/round21/real_play_gate")
		_burst_dir = _project_root.path_join("scratch/r21_gate_bursts")
	_ensure_dir(_out_dir)
	_ensure_dir(_burst_dir)


func run_all_gates() -> int:
	var pc := _town_builder.player_controller
	var im := _town_builder.interaction_manager
	if pc == null or pc.player_body == null or im == null:
		push_error("[REAL_PLAY_GATE] Missing player_controller or interaction_manager")
		return 10

	# Enforce real play mode: NO _scripted_enabled, HUD visible, NO _warmup_gpu!
	pc.set_scripted_keys(false)
	pc.set_manual_physics_only(false)
	_town_builder.set_world_visible(true)
	_lighting_rig.apply_lighting_mode("s3_golden_hour_3c")
	_town_builder.set_playable_active(true)
	pc.set_hud_visible(true)
	pc.set_key_hud_visible(false)
	if pc.player_cam != null:
		pc.player_cam.current = true

	# Gate 4 FIRST: Honest cold-start + real-play perf (zero warmup, HUD visible!)
	var g4 := await _run_g4_honest_perf(pc, im)
	_release_all_keys()

	# Capture exterior reference view (r21_plaza) for before/after visual comparison
	await _capture_exterior_ref(pc)

	# Gate 1: Full 3-door real-key interior entry/walk/hotkey/exit + black-screen image checks
	var g1 := await _run_g1_interiors(pc, im)
	_release_all_keys()

	# Gate 2: Real _process camera smoothness & anti-jitter over 330 render frames
	var g2 := await _run_g2_camera_smoothness(pc)
	_release_all_keys()

	# Gate 3: Static Z-fighting scan + dynamic GPU burst flicker detection
	var g3 := await _run_g3_flicker_and_zfight(pc)
	_release_all_keys()

	var all_pass := bool(g1["pass"]) and bool(g2["pass"]) and bool(g3["pass"]) and bool(g4["pass"])
	var report := {
		"gate_version": "r21_real_play_gate_v1",
		"is_baseline": _is_baseline,
		"timestamp_unix": Time.get_unix_time_from_system(),
		"all_pass": all_pass,
		"g1_interiors": g1,
		"g2_camera_smoothness": g2,
		"g3_flicker_and_zfight": g3,
		"g4_real_play_perf": g4,
		"burst_dir": _burst_dir,
	}
	_write_json(_out_dir.path_join("real_play_gate_report.json"), report)

	print("[REAL_PLAY_GATE] G1=%s G2=%s G3=%s G4=%s ALL=%s -> %s" % [
		str(g1["pass"]), str(g2["pass"]), str(g3["pass"]), str(g4["pass"]), str(all_pass),
		_out_dir.path_join("real_play_gate_report.json")
	])
	return 0 if all_pass else 1


# ---------------------------------------------------------------------------
# G4: Honest Cold-Start + Steady-State Play Performance (No Warmup, HUD On)
# ---------------------------------------------------------------------------
func _run_g4_honest_perf(pc: C4PlayerTraversalController, im: C4TownInteractionManager) -> Dictionary:
	var frame_ms_list: Array[float] = []
	var draw_calls_list: Array[int] = []
	var objects_list: Array[int] = []
	var primitives_list: Array[int] = []
	var phase_tags: Array[String] = []
	var vp_rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp_rid, true)

	var prev_us := Time.get_ticks_usec()
	# Phase A (0..3.5s): Cold start sprint + 360 deg quick spin via real Q key + RMB motion
	_send_key(KEY_W, true)
	_send_key(KEY_SHIFT, true)
	_send_key(KEY_Q, true)
	var t0_us := prev_us
	while float(Time.get_ticks_usec() - t0_us) / 1000000.0 < 3.5:
		if float(Time.get_ticks_usec() - t0_us) / 1000000.0 > 1.5:
			_send_mouse_rmb_motion(Vector2(28.0, 0.0))
		await get_tree().process_frame
		prev_us = _record_perf_sample(prev_us, "cold_spin_plaza", frame_ms_list, draw_calls_list, objects_list, primitives_list, phase_tags)
	_send_key(KEY_Q, false)
	_send_key(KEY_W, false)
	_send_key(KEY_SHIFT, false)

	# Phase B: Walk toward tavern door & test enter/walk/exit in steady-state play
	pc.snap_player_and_camera(Vector3(-0.5, 24.0, -20.0), 180.0, 0.0, -14.0, 6.0)
	for _i in range(4):
		await get_tree().process_frame
		prev_us = _record_perf_sample(prev_us, "plaza_approach", frame_ms_list, draw_calls_list, objects_list, primitives_list, phase_tags)
	_tap_key(KEY_E)
	await get_tree().process_frame
	_release_key(KEY_E)
	_send_key(KEY_W, true)
	var t_int := Time.get_ticks_usec()
	while float(Time.get_ticks_usec() - t_int) / 1000000.0 < 1.2:
		await get_tree().process_frame
		prev_us = _record_perf_sample(prev_us, "interior_walk", frame_ms_list, draw_calls_list, objects_list, primitives_list, phase_tags)
	_send_key(KEY_W, false)
	if bool(im.get_interaction_state().get("in_interior", false)):
		im.exit_interior_if_inside()
	for _j in range(6):
		await get_tree().process_frame
		prev_us = _record_perf_sample(prev_us, "exterior_return", frame_ms_list, draw_calls_list, objects_list, primitives_list, phase_tags)

	# Phase C: +12m Bridge sprint + 360 spin via real KEY_2 + KEY_R
	await _tap_key_async(KEY_2)
	_send_key(KEY_W, true)
	_send_key(KEY_SHIFT, true)
	_send_key(KEY_R, true)
	var t_12 := Time.get_ticks_usec()
	while float(Time.get_ticks_usec() - t_12) / 1000000.0 < 3.2:
		await get_tree().process_frame
		prev_us = _record_perf_sample(prev_us, "spin_12m", frame_ms_list, draw_calls_list, objects_list, primitives_list, phase_tags)
	_send_key(KEY_R, false)
	_send_key(KEY_W, false)
	_send_key(KEY_SHIFT, false)

	# Phase D: 0m Harbor sprint + 360 spin via real KEY_1 + KEY_Q
	await _tap_key_async(KEY_1)
	_send_key(KEY_W, true)
	_send_key(KEY_Q, true)
	var t_0 := Time.get_ticks_usec()
	while float(Time.get_ticks_usec() - t_0) / 1000000.0 < 3.0:
		await get_tree().process_frame
		prev_us = _record_perf_sample(prev_us, "spin_0m", frame_ms_list, draw_calls_list, objects_list, primitives_list, phase_tags)
	_send_key(KEY_Q, false)
	_send_key(KEY_W, false)

	# Save CSV for real_play_perf_curve.png
	var csv_lines: Array[String] = ["frame,frame_ms,draw_calls,objects,primitives,phase"]
	for i in range(frame_ms_list.size()):
		csv_lines.append("%d,%.3f,%d,%d,%d,%s" % [i, frame_ms_list[i], draw_calls_list[i], objects_list[i], primitives_list[i], phase_tags[i]])
	var f_csv := FileAccess.open(_out_dir.path_join("real_play_frame_times.csv"), FileAccess.WRITE)
	if f_csv != null:
		f_csv.store_string("\n".join(csv_lines) + "\n")
		f_csv.close()

	var all_stats := _compute_frame_stats(frame_ms_list)
	var cold_slice: Array[float] = []
	var steady_slice: Array[float] = []
	for i in range(frame_ms_list.size()):
		if i < 60:
			cold_slice.append(frame_ms_list[i])
		else:
			steady_slice.append(frame_ms_list[i])
	var cold_stats := _compute_frame_stats(cold_slice)
	var steady_stats := _compute_frame_stats(steady_slice)

	var cold_after_f1: Array[float] = []
	for i in range(2, cold_slice.size()):
		cold_after_f1.append(cold_slice[i])
	var cold_after_f1_stats := _compute_frame_stats(cold_after_f1)

	var dc_sum := 0
	var dc_max := 0
	var obj_sum := 0
	var prim_sum := 0
	for i in range(draw_calls_list.size()):
		dc_sum += draw_calls_list[i]
		dc_max = maxi(dc_max, draw_calls_list[i])
		obj_sum += objects_list[i]
		prim_sum += primitives_list[i]
	var n_cnt := maxi(1, draw_calls_list.size())

	var pass_ok := (
		float(steady_stats["avg_fps"]) >= 90.0
		and float(steady_stats["low_1pct_fps"]) >= 60.0
		and float(steady_stats["low_01pct_fps"]) >= 45.0
		and int(steady_stats["spikes_over_33ms"]) == 0
		and float(cold_after_f1_stats["avg_fps"]) >= 60.0
		and float(cold_stats["max_ms"]) <= 350.0
	)
	print("[G4_PERF] frames=%d avg=%.1f 1pct=%.1f 0.1pct=%.1f max=%.2fms >33ms=%d(post_f1=%d) | steady_avg=%.1f steady_1pct=%.1f steady_01pct=%.1f dc_avg=%d prim_avg=%d" % [
		frame_ms_list.size(), float(all_stats["avg_fps"]), float(all_stats["low_1pct_fps"]), float(all_stats["low_01pct_fps"]),
		float(all_stats["max_ms"]), int(all_stats["spikes_over_33ms"]),
		int(steady_stats["spikes_over_33ms"]) + int(cold_after_f1_stats["spikes_over_33ms"]),
		float(steady_stats["avg_fps"]), float(steady_stats["low_1pct_fps"]), float(steady_stats["low_01pct_fps"]),
		dc_sum / n_cnt, prim_sum / n_cnt
	])
	return {
		"pass": pass_ok,
		"frames": frame_ms_list.size(),
		"avg_fps": all_stats["avg_fps"],
		"low_1pct_fps": all_stats["low_1pct_fps"],
		"low_01pct_fps": all_stats["low_01pct_fps"],
		"p95_ms": all_stats["p95_ms"],
		"p99_ms": all_stats["p99_ms"],
		"max_ms": all_stats["max_ms"],
		"spikes_over_33ms": all_stats["spikes_over_33ms"],
		"post_f1_spikes_over_33ms": int(steady_stats["spikes_over_33ms"]) + int(cold_after_f1_stats["spikes_over_33ms"]),
		"cold_start": cold_stats,
		"cold_after_f1": cold_after_f1_stats,
		"steady_state": steady_stats,
		"draw_calls_avg": dc_sum / n_cnt,
		"draw_calls_max": dc_max,
		"objects_avg": obj_sum / n_cnt,
		"primitives_avg": prim_sum / n_cnt,
	}


func _record_perf_sample(
	prev_us: int,
	phase: String,
	frame_ms_list: Array[float],
	draw_calls_list: Array[int],
	objects_list: Array[int],
	primitives_list: Array[int],
	phase_tags: Array[String]
) -> int:
	var now_us := Time.get_ticks_usec()
	var dt_ms := float(now_us - prev_us) / 1000.0
	if frame_ms_list.size() >= 2 and dt_ms > 33.33:
		var vp_rid := get_viewport().get_viewport_rid()
		var cpu_ms := RenderingServer.viewport_get_measured_render_time_cpu(vp_rid)
		var gpu_ms := RenderingServer.viewport_get_measured_render_time_gpu(vp_rid)
		print("  [G4_SPIKE] f=%d phase=%s total=%.2fms cpu_render=%.2fms gpu_render=%.2fms dc=%d prim=%d" % [
			frame_ms_list.size(), phase, dt_ms, cpu_ms, gpu_ms,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		])
	frame_ms_list.append(dt_ms)
	draw_calls_list.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	objects_list.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME))
	primitives_list.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	phase_tags.append(phase)
	return now_us


func _compute_frame_stats(ms_list: Array[float]) -> Dictionary:
	if ms_list.is_empty():
		return {"frames": 0, "avg_fps": 0.0, "low_1pct_fps": 0.0, "low_01pct_fps": 0.0, "p95_ms": 0.0, "p99_ms": 0.0, "max_ms": 0.0, "spikes_over_33ms": 0}
	var sorted := ms_list.duplicate()
	sorted.sort()
	var n := sorted.size()
	var sum_ms := 0.0
	var sp33 := 0
	for v in ms_list:
		sum_ms += v
		if v > 33.33:
			sp33 += 1
	var avg_ms := sum_ms / float(n)
	var avg_fps := 1000.0 / maxf(0.01, avg_ms)

	var c1 := maxi(1, int(ceil(float(n) * 0.01)))
	var s1 := 0.0
	for i in range(n - c1, n):
		s1 += float(sorted[i])
	var low_1pct_fps := 1000.0 / maxf(0.01, s1 / float(c1))

	var c01 := maxi(1, int(ceil(float(n) * 0.001)))
	var s01 := 0.0
	for i in range(n - c01, n):
		s01 += float(sorted[i])
	var low_01pct_fps := 1000.0 / maxf(0.01, s01 / float(c01))

	var p95 := float(sorted[mini(n - 1, int(float(n) * 0.95))])
	var p99 := float(sorted[mini(n - 1, int(float(n) * 0.99))])
	var max_ms := float(sorted[n - 1])
	return {
		"frames": n,
		"avg_fps": snappedf(avg_fps, 0.1),
		"low_1pct_fps": snappedf(low_1pct_fps, 0.1),
		"low_01pct_fps": snappedf(low_01pct_fps, 0.1),
		"avg_ms": snappedf(avg_ms, 0.02),
		"p95_ms": snappedf(p95, 0.02),
		"p99_ms": snappedf(p99, 0.02),
		"max_ms": snappedf(max_ms, 0.02),
		"spikes_over_33ms": sp33,
	}


func _capture_exterior_ref(pc: C4PlayerTraversalController) -> void:
	pc.snap_player_and_camera(Vector3(-4.5, 24.0, 2.5), 180.0, 12.0, -11.0, 6.4)
	for _i in range(6):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(_out_dir.path_join("exterior_plaza_ref.png"))


# ---------------------------------------------------------------------------
# G1: Real-Key All 3 Interior Doors + Black-Screen/Void Image Gate
# ---------------------------------------------------------------------------
func _run_g1_interiors(pc: C4PlayerTraversalController, im: C4TownInteractionManager) -> Dictionary:
	var door_specs: Array[Dictionary] = [
		{"room_id": "weapon_smith_shop", "approach": Vector3(10.35, 24.0, -20.1), "yaw": 180.0, "cam_yaw": 0.0},
		{"room_id": "item_alchemy_shop", "approach": Vector3(11.5, 0.25, 35.9),   "yaw": 180.0, "cam_yaw": 0.0},
		{"room_id": "tavern_inn",        "approach": Vector3(-0.5, 24.0, -20.0),  "yaw": 180.0, "cam_yaw": 0.0},
	]
	var room_results: Array[Dictionary] = []
	var all_rooms_ok := true

	for ds in door_specs:
		var room_id := str(ds["room_id"])
		if bool(im.get_interaction_state().get("in_interior", false)):
			im.exit_interior_if_inside()
		pc.snap_player_and_camera(ds["approach"] as Vector3, float(ds["yaw"]), float(ds["cam_yaw"]), -14.0, 6.0)
		await _wait_frames(5, 4)

		# Press real E key to enter interior
		await _tap_key_async(KEY_E)
		await _wait_frames(12, 16)

		var y_after_enter := pc.player_body.global_position.y
		var in_int_flag := bool(im.get_interaction_state().get("in_interior", false))

		# Walk 1.5s inside with real WASD keys
		var min_y := y_after_enter
		var max_y := y_after_enter
		var keys_seq := [[KEY_W, 0.55], [KEY_A, 0.45], [KEY_D, 0.50]]
		for ks in keys_seq:
			var kc := int(ks[0]) as Key
			var dur := float(ks[1])
			_send_key(kc, true)
			var ts := Time.get_ticks_usec()
			while float(Time.get_ticks_usec() - ts) / 1000000.0 < dur:
				await get_tree().process_frame
				var cur_y := pc.player_body.global_position.y
				min_y = minf(min_y, cur_y)
				max_y = maxf(max_y, cur_y)
			_send_key(kc, false)

		# Test pressing KEY_1 (exterior tier teleport hotkey) inside interior
		await _tap_key_async(KEY_1)
		await _wait_frames(6, 6)
		var y_after_key1 := pc.player_body.global_position.y
		var no_hotkey_escape := (y_after_key1 >= -85.0 and y_after_key1 <= -70.0)

		# Capture real GPU frame inside interior
		await RenderingServer.frame_post_draw
		var img_path := _out_dir.path_join("interior_%s.png" % room_id)
		var img := get_viewport().get_texture().get_image()
		var img_metrics := {"mean_luma": 0.0, "dark_pixel_ratio": 1.0, "rgb_std": 0.0}
		if img != null:
			img.save_png(img_path)
			img_metrics = _analyze_image_metrics(img)

		# Walk back toward interior exit door with real S/A/D keys, then press real E to exit
		var exit_tgt := im._interior_exit_pos if "_interior_exit_pos" in im else Vector3(0.0, -80.0, 5.5)
		var exit_step_t0 := Time.get_ticks_usec()
		while float(Time.get_ticks_usec() - exit_step_t0) / 1000000.0 < 3.0:
			var p := pc.player_body.global_position
			if p.distance_to(exit_tgt) <= 2.1:
				break
			var dx := exit_tgt.x - p.x
			var dz := exit_tgt.z - p.z
			_send_key(KEY_S, dz > 0.35)
			_send_key(KEY_W, dz < -0.35)
			_send_key(KEY_D, dx > 0.35)
			_send_key(KEY_A, dx < -0.35)
			await get_tree().process_frame
		_release_all_keys()
		await _wait_frames(4, 3)

		await _tap_key_async(KEY_E)
		await _wait_frames(12, 12)
		var in_int_after_exit := bool(im.get_interaction_state().get("in_interior", false))
		var y_after_exit := pc.player_body.global_position.y
		var exit_ok := (not in_int_after_exit and y_after_exit > -5.0)

		# If stuck in interior (e.g. baseline failure), clean up so next door runs cleanly
		if in_int_after_exit:
			im.exit_interior_if_inside()
			await _wait_frames(4, 2)

		var pos_ok := (y_after_enter >= -85.0 and y_after_enter <= -70.0 and min_y >= -85.0 and max_y <= -70.0 and no_hotkey_escape)
		var vis_ok := (
			float(img_metrics["mean_luma"]) >= 0.16
			and float(img_metrics["dark_pixel_ratio"]) < 0.25
			and float(img_metrics["rgb_std"]) >= 0.06
		)
		var room_ok := in_int_flag and pos_ok and vis_ok and exit_ok
		if not room_ok:
			all_rooms_ok = false

		print("[G1_INT] %s ok=%s enter_y=%.2f y_range=[%.2f,%.2f] key1_y=%.2f luma=%.3f dark=%.3f std=%.3f exit_y=%.2f" % [
			room_id, str(room_ok), y_after_enter, min_y, max_y, y_after_key1,
			float(img_metrics["mean_luma"]), float(img_metrics["dark_pixel_ratio"]), float(img_metrics["rgb_std"]), y_after_exit
		])
		room_results.append({
			"room_id": room_id,
			"pass": room_ok,
			"entered_interior": in_int_flag,
			"y_after_enter": snappedf(y_after_enter, 0.01),
			"walk_min_y": snappedf(min_y, 0.01),
			"walk_max_y": snappedf(max_y, 0.01),
			"y_after_key1_hotkey": snappedf(y_after_key1, 0.01),
			"no_hotkey_escape": no_hotkey_escape,
			"exit_ok": exit_ok,
			"y_after_exit": snappedf(y_after_exit, 0.01),
			"image_path": img_path,
			"mean_luma": img_metrics["mean_luma"],
			"dark_pixel_ratio": img_metrics["dark_pixel_ratio"],
			"rgb_std": img_metrics["rgb_std"],
		})

	# Capture exterior frame after exiting last door (tavern_inn -> +24m plaza)
	await _wait_frames(6, 4)
	await RenderingServer.frame_post_draw
	var ext_path := _out_dir.path_join("exterior_after_exit.png")
	var ext_img := get_viewport().get_texture().get_image()
	var ext_metrics := {"mean_luma": 0.0, "dark_pixel_ratio": 1.0, "rgb_std": 0.0}
	if ext_img != null:
		ext_img.save_png(ext_path)
		ext_metrics = _analyze_image_metrics(ext_img)
	var ext_ok := (
		pc.player_body.global_position.y > 20.0
		and float(ext_metrics["mean_luma"]) >= 0.16
		and float(ext_metrics["dark_pixel_ratio"]) < 0.25
		and float(ext_metrics["rgb_std"]) >= 0.06
	)
	if not ext_ok:
		all_rooms_ok = false
	return {
		"pass": all_rooms_ok,
		"rooms": room_results,
		"exterior_after_exit": {
			"pass": ext_ok,
			"player_y": snappedf(pc.player_body.global_position.y, 0.01),
			"image_path": ext_path,
			"mean_luma": ext_metrics["mean_luma"],
			"dark_pixel_ratio": ext_metrics["dark_pixel_ratio"],
			"rgb_std": ext_metrics["rgb_std"],
		},
	}


# ---------------------------------------------------------------------------
# G2: Real _process Camera Smoothness & Anti-Jitter Kinematics (330 frames)
# ---------------------------------------------------------------------------
func _run_g2_camera_smoothness(pc: C4PlayerTraversalController) -> Dictionary:
	var cam := pc.player_cam
	var cam_pi_off := (cam != null and cam.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF)
	var pivot_node := pc._camera_pivot if "_camera_pivot" in pc else null
	var pivot_pi_off := (pivot_node != null and (pivot_node as Node).physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF)

	# Start on +24m PlazaNWGatewayBalcony facing north (-Z) into Stair_18m_24m_NW (-24.5, 24 -> 18.25)
	pc.snap_player_and_camera(Vector3(-24.5, 24.0, -17.5), 180.0, 0.0, -14.0, 6.2)
	await _wait_frames(8, 6)

	var total_frames := 330
	var cam_positions: Array[Vector3] = []
	var player_positions: Array[Vector3] = []
	var cam_dists: Array[float] = []
	var dt_ms_arr: Array[float] = []
	var prev_us := Time.get_ticks_usec()

	for fi in range(total_frames):
		# Pure real key input (WASD + Q/R smooth camera yaw)
		if fi < 175:
			_send_key(KEY_W, true)
			_send_key(KEY_S, false)
			_send_key(KEY_Q, fi >= 25 and fi < 60)
			_send_key(KEY_R, fi >= 60 and fi < 95)
		else:
			_send_key(KEY_W, false)
			_send_key(KEY_S, true)
			_send_key(KEY_R, false)
			_send_key(KEY_Q, fi >= 210 and fi < 260)

		await RenderingServer.frame_pre_draw
		var now_us := Time.get_ticks_usec()
		dt_ms_arr.append(float(now_us - prev_us) / 1000.0)
		prev_us = now_us

		var p_interp := pc.player_body.get_global_transform_interpolated().origin
		var c_pos := cam.global_position if cam != null else Vector3.ZERO
		cam_positions.append(c_pos)
		player_positions.append(p_interp)
		cam_dists.append(c_pos.distance_to(p_interp))

	_release_all_keys()

	var frozen_cam_frames := 0
	var max_cam_dist_jump := 0.0
	var jerk_spikes := 0
	var max_jerk_m := 0.0
	var prev_rel := Vector3.ZERO
	var prev_d_rel := Vector3.ZERO

	for i in range(total_frames):
		var rel := cam_positions[i] - player_positions[i]
		if i > 0:
			var d_dist := absf(cam_dists[i] - cam_dists[i - 1])
			max_cam_dist_jump = maxf(max_cam_dist_jump, d_dist)

			var p_delta := player_positions[i].distance_to(player_positions[i - 1])
			var c_delta := cam_positions[i].distance_to(cam_positions[i - 1])
			if p_delta > 0.003 and c_delta < 0.0004 and dt_ms_arr[i] < 14.0:
				frozen_cam_frames += 1

			var d_rel := rel - prev_rel
			if i > 2:
				var jerk := (d_rel - prev_d_rel).length()
				max_jerk_m = maxf(max_jerk_m, jerk)
				if jerk > 0.12:
					jerk_spikes += 1
			prev_d_rel = d_rel
		prev_rel = rel

	var pass_ok := (
		cam_pi_off
		and pivot_pi_off
		and frozen_cam_frames == 0
		and max_cam_dist_jump < 0.25
		and jerk_spikes == 0
	)
	print("[G2_CAM] pi_off=%s/%s frozen=%d max_dist_jump=%.4fm jerk_spikes=%d max_jerk=%.4fm" % [
		str(cam_pi_off), str(pivot_pi_off), frozen_cam_frames, max_cam_dist_jump, jerk_spikes, max_jerk_m
	])
	return {
		"pass": pass_ok,
		"samples": total_frames,
		"camera_physics_interp_off": cam_pi_off,
		"pivot_physics_interp_off": pivot_pi_off,
		"frozen_cam_frames": frozen_cam_frames,
		"max_cam_dist_jump_m": snappedf(max_cam_dist_jump, 0.0001),
		"camera_jerk_spikes": jerk_spikes,
		"max_jerk_m": snappedf(max_jerk_m, 0.0001),
	}


# ---------------------------------------------------------------------------
# G3: Static Coplanar Z-Fighting Scan + Dynamic GPU Burst Flicker Checks
# ---------------------------------------------------------------------------
func _run_g3_flicker_and_zfight(pc: C4PlayerTraversalController) -> Dictionary:
	# 1. Static coplanar Z-fighting scan across all 4 builders' procedural meshes
	var zf_res := _scan_static_coplanar_zfighting()
	var zf_pairs := int(zf_res["pair_count"])

	# 2. Dynamic GPU burst capture:
	#   Part A (move_*): Smooth unidirectional walk + unidirectional camera pan (zero instant Q->R snapback false-positives)
	#   Part B (static_*): Close-up fixed-camera facade/quay/arch bursts (purely tests Z-fighting, shadow shimmer, lighting flicker)
	var bursts: Array[Dictionary] = [
		{"name": "burst_24m_buildings_move",  "pos": Vector3(-11.5, 24.0, -23.0), "yaw": 120.0,  "cam_yaw": 15.0,  "mode": "move", "frames": 30},
		{"name": "burst_12m_gatehouse_move",  "pos": Vector3(-31.0, 12.5, -10.5), "yaw": -125.0, "cam_yaw": 55.0,  "mode": "move", "frames": 30},
		{"name": "burst_0m_harbor_move",      "pos": Vector3(11.5, 0.25, 36.8),   "yaw": 180.0,  "cam_yaw": 10.0,  "mode": "move", "frames": 30},
		{"name": "burst_24m_buildings_static","pos": Vector3(-8.5, 24.0, -20.0),  "yaw": 165.0,  "cam_yaw": -15.0, "mode": "static", "frames": 20},
		{"name": "burst_12m_gatehouse_static","pos": Vector3(-28.0, 12.5, -9.0),  "yaw": -110.0, "cam_yaw": 60.0,  "mode": "static", "frames": 20},
		{"name": "burst_0m_harbor_static",    "pos": Vector3(8.5, 0.25, 38.0),    "yaw": 170.0,  "cam_yaw": 20.0,  "mode": "static", "frames": 20},
	]
	var binary_pops := 0
	var burst_meta: Array[Dictionary] = []

	for bi in range(bursts.size()):
		var b := bursts[bi]
		pc.snap_player_and_camera(b["pos"] as Vector3, float(b["yaw"]), float(b["cam_yaw"]), -14.0, 6.2)
		var is_move := (str(b["mode"]) == "move")
		await _wait_frames(5 if is_move else 10, 4 if is_move else 10)

		var prev_transparencies: Dictionary = {}
		var n_frames := int(b["frames"])
		var captured_imgs: Array[Image] = []
		for fi in range(n_frames):
			if is_move:
				_send_key(KEY_W, fi < 20)
				_send_key(KEY_A, fi >= 20)
				_send_mouse_rmb_motion(Vector2(0.8, 0.0))
			else:
				_release_all_keys()
			await get_tree().process_frame
			await RenderingServer.frame_post_draw

			# Check building meshes for binary SHADOWS_ONLY / visible=false pops or sudden transparency jumps
			for occ in pc._occluders:
				for mv in (occ.get("meshes", []) as Array):
					var mi := mv as MeshInstance3D
					if not is_instance_valid(mi):
						continue
					if (not mi.visible) or mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
						binary_pops += 1
					var iid := mi.get_instance_id()
					var cur_t := mi.transparency
					if prev_transparencies.has(iid) and absf(cur_t - float(prev_transparencies[iid])) > 0.35:
						binary_pops += 1
					prev_transparencies[iid] = cur_t

			var img := get_viewport().get_texture().get_image()
			if img != null:
				captured_imgs.append(img)
		_release_all_keys()
		for fi in range(captured_imgs.size()):
			var cimg := captured_imgs[fi]
			cimg.convert(Image.FORMAT_RGB8)
			var raw_path := _burst_dir.path_join("%s_%02d.rgb" % [str(b["name"]), fi])
			var f := FileAccess.open(raw_path, FileAccess.WRITE)
			if f != null:
				f.store_buffer(cimg.get_data())
				f.close()
		captured_imgs.clear()
		burst_meta.append({"name": str(b["name"]), "frames": n_frames, "width": 1920, "height": 1080})

	print("[G3_ZFIGHT] static_coplanar_pairs=%d binary_visibility_pops=%d" % [zf_pairs, binary_pops])
	return {
		"pass": (zf_pairs == 0 and binary_pops == 0), # full pixel flicker pct merged by run_real_play_gate.py
		"coplanar_zfight_pairs": zf_pairs,
		"binary_visibility_pops": binary_pops,
		"bursts": burst_meta,
		"zfight_sample_pairs": zf_res["samples"],
		"max_flicker_pixel_pct": -1.0, # filled in by tools/round21/run_real_play_gate.py on full 1920x1080 RGB buffers
	}


func _scan_static_coplanar_zfighting() -> Dictionary:
	## Scans ONLY lightweight procedural box specs recorded by C4LayoutHelpers (<50ms, <5MB RAM)
	## NEVER parses high-poly GLB building meshes into GDScript arrays!
	var boxes := C4LayoutHelpers.recorded_visual_boxes
	var quads: Array[Dictionary] = []
	const FACE_DIRS: Array[Array] = [
		[Vector3(1, 0, 0),  Vector3(0, 1, 0),  Vector3(0, 0, 1),  0, 1, 2],
		[Vector3(-1, 0, 0), Vector3(0, 1, 0),  Vector3(0, 0, -1), 0, 1, 2],
		[Vector3(0, 1, 0),  Vector3(1, 0, 0),  Vector3(0, 0, 1),  1, 0, 2],
		[Vector3(0, -1, 0), Vector3(1, 0, 0),  Vector3(0, 0, -1), 1, 0, 2],
		[Vector3(0, 0, 1),  Vector3(1, 0, 0),  Vector3(0, 1, 0),  2, 0, 1],
		[Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0),  2, 0, 1],
	]

	for b_idx in range(boxes.size()):
		var b := boxes[b_idx]
		var src := str(b.get("src", "proc"))
		var ctr := b["center"] as Vector3
		var sz := b["size"] as Vector3
		var bas := b["basis"] as Basis
		var is_top_only := src.begins_with("PlazaCobble")
		for f_idx in range(FACE_DIRS.size()):
			if is_top_only and f_idx != 2:
				continue
			var fd := FACE_DIRS[f_idx]
			var ln := fd[0] as Vector3
			var lu := fd[1] as Vector3
			var lv := fd[2] as Vector3
			var ax_n := int(fd[3])
			var ax_u := int(fd[4])
			var ax_v := int(fd[5])
			var hu := sz[ax_u] * 0.5
			var hv := sz[ax_v] * 0.5
			var hn := sz[ax_n] * 0.5
			if hu < 0.02 or hv < 0.02:
				continue
			var nrm := (bas * ln).normalized()
			var f_ctr := ctr + bas * (ln * hn)
			var u_vec := bas * (lu * hu)
			var v_vec := bas * (lv * hv)
			var p0 := f_ctr - u_vec - v_vec
			var p1 := f_ctr + u_vec - v_vec
			var p2 := f_ctr + u_vec + v_vec
			var p3 := f_ctr - u_vec + v_vec
			quads.append({
				"box_idx": b_idx,
				"src": src,
				"ctr": f_ctr,
				"nrm": nrm,
				"d": nrm.dot(f_ctr),
				"pts": [p0, p1, p2, p3],
				"box_ctr": ctr,
				"box_sz": sz,
			})

	var basis_cache: Dictionary = {}
	var buckets: Dictionary = {}
	var large_buckets: Dictionary = {}
	const CELL_M := 4.0

	for qi in range(quads.size()):
		var q := quads[qi]
		var nrm: Vector3 = q["nrm"]
		var d: float = q["d"]
		var nq := Vector3(roundf(nrm.x * 20.0), roundf(nrm.y * 20.0), roundf(nrm.z * 20.0)).normalized()
		var nk := "%d_%d_%d" % [roundi(nrm.x * 20.0), roundi(nrm.y * 20.0), roundi(nrm.z * 20.0)]
		if not basis_cache.has(nk):
			var up_ref := Vector3.UP if absf(nq.y) < 0.9 else Vector3.RIGHT
			var u_ax := nq.cross(up_ref).normalized()
			var v_ax := nq.cross(u_ax).normalized()
			basis_cache[nk] = [u_ax, v_ax]
		var uv_ax: Array = basis_cache[nk] as Array
		var u_ax: Vector3 = uv_ax[0]
		var v_ax: Vector3 = uv_ax[1]
		var pts3: Array = q["pts"] as Array
		var poly2d: Array[Vector2] = []
		var u0 := 1e9; var u1 := -1e9; var v0 := 1e9; var v1 := -1e9
		for pv in pts3:
			var p := pv as Vector3
			var pu := p.dot(u_ax)
			var pvv := p.dot(v_ax)
			poly2d.append(Vector2(pu, pvv))
			u0 = minf(u0, pu); u1 = maxf(u1, pu)
			v0 = minf(v0, pvv); v1 = maxf(v1, pvv)
		if poly2d.size() >= 3 and (poly2d[1] - poly2d[0]).cross(poly2d[2] - poly2d[0]) < 0.0:
			poly2d = [poly2d[0], poly2d[3], poly2d[2], poly2d[1]]
		var db := int(floor(d / 0.015))
		q["nk"] = nk
		q["db"] = db
		q["poly2d"] = poly2d
		q["u0"] = u0; q["u1"] = u1; q["v0"] = v0; q["v1"] = v1

		var cu0 := int(floor(u0 / CELL_M))
		var cu1 := int(floor(u1 / CELL_M))
		var cv0 := int(floor(v0 / CELL_M))
		var cv1 := int(floor(v1 / CELL_M))
		if (cu1 - cu0 + 1) * (cv1 - cv0 + 1) > 16:
			var lbk := "%s|%d" % [nk, db]
			if not large_buckets.has(lbk):
				large_buckets[lbk] = []
			(large_buckets[lbk] as Array).append(qi)
		else:
			for cu in range(cu0, cu1 + 1):
				for cv in range(cv0, cv1 + 1):
					var cbk := "%s|%d|%d|%d" % [nk, db, cu, cv]
					if not buckets.has(cbk):
						buckets[cbk] = []
					(buckets[cbk] as Array).append(qi)

	var tested_pairs: Dictionary = {}
	var pairs_detail: Array[Dictionary] = []
	var pair_count := 0

	for idx_a in range(quads.size()):
		var qa := quads[idx_a]
		var nk := str(qa["nk"])
		var db := int(qa["db"])
		var u0a := float(qa["u0"]); var u1a := float(qa["u1"])
		var v0a := float(qa["v0"]); var v1a := float(qa["v1"])
		var cu0 := int(floor(u0a / CELL_M))
		var cu1 := int(floor(u1a / CELL_M))
		var cv0 := int(floor(v0a / CELL_M))
		var cv1 := int(floor(v1a / CELL_M))
		var is_large := (cu1 - cu0 + 1) * (cv1 - cv0 + 1) > 16

		var cand_list: Array = []
		for off_b in [-1, 0, 1]:
			var lbk := "%s|%d" % [nk, db + off_b]
			if large_buckets.has(lbk):
				cand_list.append_array(large_buckets[lbk] as Array)
			if not is_large:
				for cu in range(cu0, cu1 + 1):
					for cv in range(cv0, cv1 + 1):
						var cbk := "%s|%d|%d|%d" % [nk, db + off_b, cu, cv]
						if buckets.has(cbk):
							cand_list.append_array(buckets[cbk] as Array)

		var na: Vector3 = qa["nrm"]
		var box_a := int(qa["box_idx"])
		for idx_b_v in cand_list:
			var idx_b := int(idx_b_v)
			if idx_b <= idx_a:
				continue
			var qb := quads[idx_b]
			if int(qb["box_idx"]) == box_a:
				continue
			var pk := (idx_a << 20) | idx_b
			if tested_pairs.has(pk):
				continue
			tested_pairs[pk] = true
			if u1a <= float(qb["u0"]) + 0.002 or float(qb["u1"]) <= u0a + 0.002: continue
			if v1a <= float(qb["v0"]) + 0.002 or float(qb["v1"]) <= v0a + 0.002: continue
			var nb: Vector3 = qb["nrm"]
			if na.dot(nb) < 0.995:
				continue
			var gap := absf(((qb["ctr"] as Vector3) - (qa["ctr"] as Vector3)).dot(na))
			if gap >= 0.012:
				continue
			var ov_area := _poly_overlap_area_2d(qa["poly2d"] as Array[Vector2], qb["poly2d"] as Array[Vector2])
			if ov_area > 0.005:
				pair_count += 1
				var mid_c := ((qa["ctr"] as Vector3) + (qb["ctr"] as Vector3)) * 0.5
				if pairs_detail.size() < 6000:
					var ba_c: Vector3 = qa["box_ctr"]
					var ba_s: Vector3 = qa["box_sz"]
					var bb_c: Vector3 = qb["box_ctr"]
					var bb_s: Vector3 = qb["box_sz"]
					pairs_detail.append({
						"src_a": str(qa["src"]),
						"src_b": str(qb["src"]),
						"box_a": [snappedf(ba_c.x, 0.01), snappedf(ba_c.y, 0.01), snappedf(ba_c.z, 0.01), snappedf(ba_s.x, 0.01), snappedf(ba_s.y, 0.01), snappedf(ba_s.z, 0.01)],
						"box_b": [snappedf(bb_c.x, 0.01), snappedf(bb_c.y, 0.01), snappedf(bb_c.z, 0.01), snappedf(bb_s.x, 0.01), snappedf(bb_s.y, 0.01), snappedf(bb_s.z, 0.01)],
						"pos": [snappedf(mid_c.x, 0.01), snappedf(mid_c.y, 0.002), snappedf(mid_c.z, 0.01)],
						"normal": [snappedf(na.x, 0.01), snappedf(na.y, 0.01), snappedf(na.z, 0.01)],
						"gap_m": snappedf(gap, 0.001),
						"overlap_area_m2": snappedf(ov_area, 0.002),
					})

	_write_json(_out_dir.path_join("zfight_pairs_detail.json"), {"boxes_scanned": boxes.size(), "quads_scanned": quads.size(), "pair_count": pair_count, "pairs": pairs_detail})
	var top_samples := []
	for si in range(mini(15, pairs_detail.size())):
		top_samples.append(pairs_detail[si])
	return {"pair_count": pair_count, "boxes_scanned": boxes.size(), "samples": top_samples}


func _poly_overlap_area_2d(poly_a: Array[Vector2], clip_b: Array[Vector2]) -> float:
	var output: Array[Vector2] = poly_a.duplicate()
	var n_clip := clip_b.size()
	for ci in range(n_clip):
		if output.size() < 3:
			return 0.0
		var cp1 := clip_b[ci]
		var cp2 := clip_b[(ci + 1) % n_clip]
		var input := output
		output = []
		var edge := cp2 - cp1
		for vi in range(input.size()):
			var cur := input[vi]
			var prev := input[(vi + input.size() - 1) % input.size()]
			var cur_in := edge.cross(cur - cp1) >= -1e-6
			var prev_in := edge.cross(prev - cp1) >= -1e-6
			if cur_in:
				if not prev_in:
					output.append(_seg_intersect_2d(prev, cur, cp1, cp2))
				output.append(cur)
			elif prev_in:
				output.append(_seg_intersect_2d(prev, cur, cp1, cp2))
	if output.size() < 3:
		return 0.0
	var area2 := 0.0
	for i in range(output.size()):
		var a := output[i]
		var b := output[(i + 1) % output.size()]
		area2 += a.x * b.y - b.x * a.y
	return absf(area2) * 0.5


func _seg_intersect_2d(p1: Vector2, p2: Vector2, p3: Vector2, p4: Vector2) -> Vector2:
	var d1 := p2 - p1
	var d2 := p4 - p3
	var denom := d1.cross(d2)
	if absf(denom) < 1e-8:
		return (p1 + p2) * 0.5
	var t := (p3 - p1).cross(d2) / denom
	return p1 + d1 * t


# ---------------------------------------------------------------------------
# Helpers: Real Input Events, Image Luma/Std, Wait & JSON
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


func _tap_key(kc: Key) -> void:
	_send_key(kc, true)
	Input.flush_buffered_events()


func _release_key(kc: Key) -> void:
	_send_key(kc, false)
	Input.flush_buffered_events()


func _tap_key_async(kc: Key) -> void:
	_send_key(kc, true)
	Input.flush_buffered_events()
	await get_tree().process_frame
	_send_key(kc, false)
	Input.flush_buffered_events()


func _send_mouse_rmb_motion(rel: Vector2) -> void:
	var mb_down := InputEventMouseButton.new()
	mb_down.button_index = MOUSE_BUTTON_RIGHT
	mb_down.pressed = true
	Input.parse_input_event(mb_down)

	var mm := InputEventMouseMotion.new()
	mm.relative = rel
	mm.button_mask = MOUSE_BUTTON_MASK_RIGHT
	Input.parse_input_event(mm)

	var mb_up := InputEventMouseButton.new()
	mb_up.button_index = MOUSE_BUTTON_RIGHT
	mb_up.pressed = false
	Input.parse_input_event(mb_up)


func _release_all_keys() -> void:
	for k in _pressed_keys.keys():
		if bool(_pressed_keys[k]):
			_send_key(int(k) as Key, false)
	Input.flush_buffered_events()


func _analyze_image_metrics(img: Image) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	if w <= 0 or h <= 0:
		return {"mean_luma": 0.0, "dark_pixel_ratio": 1.0, "rgb_std": 0.0}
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
		"mean_luma": snappedf(mean_l, 0.001),
		"dark_pixel_ratio": snappedf(dark_r, 0.001),
		"rgb_std": snappedf(sqrt(var_c), 0.001),
	}


func _wait_frames(n_proc: int, n_phys: int) -> void:
	for _i in range(n_phys):
		await get_tree().physics_frame
	for _i in range(n_proc):
		await get_tree().process_frame


func _ensure_dir(abs_dir: String) -> void:
	if not DirAccess.dir_exists_absolute(abs_dir):
		DirAccess.make_dir_recursive_absolute(abs_dir)


func _write_json(abs_path: String, data: Dictionary) -> void:
	_ensure_dir(abs_path.get_base_dir())
	var f := FileAccess.open(abs_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "  "))
		f.close()
