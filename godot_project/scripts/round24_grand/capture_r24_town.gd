extends Node3D

## Round 24 Grand Showcase Master Town Entrypoint, Zero-Floating Auditor & QA Capturer.
## Supported CLI args (`-- <args>`):
##   --r24-mode=play                         Interactive exploration (default)
##   --r24-mode=capture_r24_showcases        GPU 1920x1080 Grand Tavern + 0.02m Aren + Lookdev 3-pair showcases
##   --r24-mode=record_r24_dynamics_30s      GPU 1280x720 30fps 30s (900 frames) living-world dynamics tour
##   --r24-mode=verify_real_play_gate        GPU 1920x1080 G1-G4 real-play gate -> deliverables/round24/real_play_gate/
##   --r24-mode=audit_floating               Physics-raycast zero-floating audit -> deliverables/round24/floating_report.json
##   (Also supports --r23-mode=* and --r22-mode=* compatibility options.)

const H := preload("res://scripts/round24_grand/r24_layout_helpers.gd")
const R24QAVerifierScript := preload("res://scripts/round24_grand/r24_qa_verifier.gd")
const R24RealPlayGateScript := preload("res://scripts/round24_grand/r24_real_play_gate.gd")
const R24R22VerifierScript := preload("res://scripts/round24_grand/r24_r22_verifier.gd")
const R24VerifierScript := preload("res://scripts/round24_grand/r24_verifier.gd")

@onready var town_builder: R24WindbellTownBuilder = $R24WindbellTownBuilder
@onready var lighting_rig: R24GoldenLightingRig = $R24GoldenLightingRig
@onready var hero_cam: Camera3D = $HeroCamera

const TASK_A_SHOTS := [
	{"file": "player_0m_1.png", "tier": "0m", "pos": Vector3(-46.5, 0.25, 34.5), "pyaw": 90.0, "cyaw": -90.0, "pitch": -11.0, "dist": 6.0},
	{"file": "player_0m_2.png", "tier": "0m", "pos": Vector3(2.5, 0.25, 41.5), "pyaw": -162.0, "cyaw": 18.0, "pitch": -11.5, "dist": 5.8},
	{"file": "player_0m_3.png", "tier": "0m", "pos": Vector3(33.0, 0.25, 29.0), "pyaw": -138.0, "cyaw": 42.0, "pitch": -12.0, "dist": 5.6},

	{"file": "player_12m_1.png", "tier": "+12m", "pos": Vector3(-47.0, 12.3, 1.0), "pyaw": 128.0, "cyaw": -52.0, "pitch": -10.5, "dist": 5.8},
	{"file": "player_12m_2.png", "tier": "+12m", "pos": Vector3(-22.0, 12.5, 18.8), "pyaw": 92.0, "cyaw": -88.0, "pitch": -12.0, "dist": 5.6},
	{"file": "player_12m_3.png", "tier": "+12m", "pos": Vector3(16.0, 12.5, 18.8), "pyaw": 68.0, "cyaw": -112.0, "pitch": -11.5, "dist": 5.6},

	{"file": "player_24m_1.png", "tier": "+24m", "pos": Vector3(11.0, 24.0, 2.2), "pyaw": -160.0, "cyaw": 20.0, "pitch": 3.0, "dist": 5.2},
	{"file": "player_24m_2.png", "tier": "+24m", "pos": Vector3(-13.5, 24.0, -4.5), "pyaw": 138.0, "cyaw": -42.0, "pitch": -6.0, "dist": 5.8},
	{"file": "player_24m_3.png", "tier": "+24m", "pos": Vector3(24.5, 24.0, -5.0), "pyaw": -118.0, "cyaw": 62.0, "pitch": -12.5, "dist": 5.8},

	{"file": "player_34m_1.png", "tier": "+34m", "pos": Vector3(30.8, 34.0, -37.6), "pyaw": -98.0, "cyaw": 28.0, "pitch": 15.8, "dist": 4.4},
	{"file": "player_34m_2.png", "tier": "+34m", "pos": Vector3(22.2, 34.0, -49.5), "pyaw": 12.0, "cyaw": -168.0, "pitch": -12.5, "dist": 5.2},
	{"file": "player_34m_3.png", "tier": "+34m", "pos": Vector3(38.0, 34.0, -35.5), "pyaw": -55.0, "cyaw": 125.0, "pitch": -12.0, "dist": 5.8},

	{"file": "player_46m_1.png", "tier": "+46m", "pos": Vector3(6.8, 46.0, -50.2), "pyaw": 20.0, "cyaw": -160.0, "pitch": -15.5, "dist": 5.4},
	{"file": "player_46m_2.png", "tier": "+46m", "pos": Vector3(6.0, 46.0, -48.6), "pyaw": -48.0, "cyaw": 132.0, "pitch": -30.0, "dist": 5.4},
	{"file": "player_46m_3.png", "tier": "+46m", "pos": Vector3(8.5, 46.0, -49.5), "pyaw": 115.0, "cyaw": -65.0, "pitch": -13.0, "dist": 5.5},
]

const ORTHO_TOPDOWN_POS := Vector3(-6.0, 145.0, -4.0)
const ORTHO_TOPDOWN_LOOK := Vector3(-6.0, 0.0, -4.0)
const ORTHO_TOPDOWN_SIZE := 132.0

var _mode: String = "play"
var _spawn_tier: String = "+24m"
var _gate_tag: String = ""


func _ready() -> void:
	_parse_args()
	DisplayServer.window_set_title("晨风镇 Windbell Town · Round 24")
	if _mode in ["record_r24_dynamics_30s", "record_r23_90s_video", "record_r22_stairs_video"] and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(1280, 720))
		DisplayServer.window_set_position(Vector2i(0, 0))
		get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		get_window().size = Vector2i(1280, 720)
	elif _mode in ["capture_r24_showcases", "capture_r23_shots", "capture_task_a", "capture_r20_topdown", "capture_collision_wireframes", "profile_smoothness_60s", "record_human_2min", "verify_real_play_gate", "verify_r22_cam_companions", "capture_r22_showcases"] and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(1920, 1080))
		DisplayServer.window_set_position(Vector2i(0, 0))
		get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		get_window().size = Vector2i(1920, 1080)

	if _mode == "capture_r20_topdown":
		await _run_capture_r20_topdown_readonly()
		return

	lighting_rig.setup_rig(hero_cam)
	lighting_rig.apply_lighting_mode("s3_golden_hour_3c")
	H.record_visual_boxes = (_mode in ["verify_real_play_gate", "scan_zfighting"])
	town_builder.build_town(lighting_rig, _spawn_tier)

	match _mode:
		"audit_floating":
			await _run_audit_floating()
		"play_smoke":
			await _run_play_smoke()
		"capture_task_a":
			await _run_capture_task_a()
		"verify_wall_slide", "verify_corner_ram", "verify_human_walk", "verify_wall_ram", "capture_collision_wireframes", "profile_smoothness_60s", "record_human_2min", "verify_act6_climb":
			await _run_task_b_qa(_mode)
		"verify_real_play_gate":
			await _run_verify_real_play_gate()
		"scan_zfighting":
			await _run_scan_zfighting()
		"capture_r24_showcases", "record_r24_dynamics_30s", "record_r23_90s_video", "capture_r23_shots":
			await _run_r23_verifier(_mode)
		"verify_r22_stairs", "record_r22_stairs_video", "verify_r22_cam_companions", "capture_r22_showcases":
			await _run_r22_verifier(_mode)
		_:
			town_builder.set_playable_active(true)
			if town_builder.player_controller != null and town_builder.player_controller.player_cam != null:
				town_builder.player_controller.player_cam.current = true


func _parse_args() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--r24-mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()
		elif a.begins_with("--r23-mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()
		elif a.begins_with("--r22-mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()
		elif a.begins_with("--spawn-tier="):
			_spawn_tier = a.split("=", true, 1)[1].strip_edges()
		elif a.begins_with("--r24-gate-tag=") or a.begins_with("--r23-gate-tag=") or a.begins_with("--r21-gate-tag="):
			_gate_tag = a.split("=", true, 1)[1].strip_edges()


func _project_root() -> String:
	return ProjectSettings.globalize_path("res://").path_join("..").simplify_path()


func _ensure_dir(abs_dir: String) -> void:
	if not DirAccess.dir_exists_absolute(abs_dir):
		DirAccess.make_dir_recursive_absolute(abs_dir)


func _wait_frames(n_proc: int = 3, n_phys: int = 2) -> void:
	for _i in range(n_phys):
		await get_tree().physics_frame
	for _i in range(n_proc):
		await get_tree().process_frame


func _hide_all_ui_layers(root: Node) -> void:
	if town_builder != null and town_builder.player_controller != null:
		town_builder.player_controller.set_hud_visible(false)
	if town_builder != null and town_builder.interaction_manager != null:
		town_builder.interaction_manager.hide_all_interaction_ui()
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		if cur.has_method("set_hud_visible"):
			cur.call("set_hud_visible", false)
		if cur is CanvasLayer and str(cur.name) != "R24LookdevPostLayer":
			(cur as CanvasLayer).visible = false
		for ch in cur.get_children():
			stack.append(ch)


func _save_viewport_png(abs_path: String) -> bool:
	_ensure_dir(abs_path.get_base_dir())
	var img := get_viewport().get_texture().get_image()
	if img == null:
		push_error("[capture_r22_town] Viewport image null for %s" % abs_path)
		return false
	var err := img.save_png(abs_path)
	if err != OK:
		push_error("[capture_r22_town] Failed save_png %s (err=%d)" % [abs_path, err])
		return false
	return true


func _run_audit_floating() -> void:
	if town_builder == null or town_builder.collision_builder == null:
		push_error("[capture_r22_town] town_builder or collision_builder is null; aborting audit_floating")
		get_tree().quit(9)
		return
	town_builder.set_playable_active(false)
	await _wait_frames(4, 6)

	var space := get_world_3d().direct_space_state
	var items := town_builder.get_all_audit_items()
	var buildings := town_builder.get_all_building_records()

	var scale_violations: Array[Dictionary] = []
	var unloaded_assets: Array[String] = []
	for br in buildings:
		var sc: Array = br.get("scale", [1.0, 1.0, 1.0]) as Array
		if absf(float(sc[0]) - 1.0) > 0.001 or absf(float(sc[1]) - 1.0) > 0.001 or absf(float(sc[2]) - 1.0) > 0.001:
			scale_violations.append({"id": str(br["id"]), "scale": sc})
		if not bool(br.get("loaded", false)):
			unloaded_assets.append(str(br.get("glb_path", br["id"])))

	var results: Array[Dictionary] = []
	var floating_items: Array[Dictionary] = []
	var max_gap_seen := 0.0
	const THRESHOLD_M := 0.10

	for it in items:
		var eval_res := _audit_single_item(space, it, THRESHOLD_M)
		results.append(eval_res)
		var mg := float(eval_res["max_gap_m"])
		if mg > max_gap_seen:
			max_gap_seen = mg
		if bool(eval_res["is_floating"]):
			floating_items.append(eval_res)

	var col_stats := town_builder.collision_builder.get_collision_export_spec().get("stats", {}) as Dictionary
	var blade_clr := town_builder.get_windmill_blade_clearance()

	var living_summary := {}
	if town_builder.living_world_manager != null and town_builder.living_world_manager.has_method("get_living_world_summary"):
		living_summary = town_builder.living_world_manager.get_living_world_summary()

	var report := {
		"round": 24,
		"threshold_m": THRESHOLD_M,
		"items_checked": results.size(),
		"buildings_checked": buildings.size(),
		"floating_count": floating_items.size(),
		"max_gap_m": snappedf(max_gap_seen, 0.001),
		"scale_violation_count": scale_violations.size(),
		"scale_violations": scale_violations,
		"unloaded_building_assets": unloaded_assets,
		"collision_stats": col_stats,
		"windmill_blade_clearance": blade_clr,
		"living_world_summary": living_summary,
		"asset_load_status": town_builder.get_asset_load_status(),
		"floating_items": floating_items,
		"items": results,
	}

	var json_str := JSON.stringify(report, "  ")
	var deliv_r24 := _project_root().path_join("deliverables/round24")
	_ensure_dir(deliv_r24)
	var p_r24 := deliv_r24.path_join("floating_report.json")
	var f_r24 := FileAccess.open(p_r24, FileAccess.WRITE)
	if f_r24 != null:
		f_r24.store_string(json_str)
		f_r24.close()

	print("[R24 AUDIT_FLOATING] checked=%d buildings=%d floating=%d max_gap=%.3fm scale_violations=%d unloaded=%d" % [
		results.size(), buildings.size(), floating_items.size(), max_gap_seen, scale_violations.size(), unloaded_assets.size()
	])
	for fi in floating_items:
		print("  [FLOATING] %s (%s) tier=%s gap=%.3fm reason=%s" % [
			str(fi["id"]), str(fi["category"]), str(fi["tier"]), float(fi["max_gap_m"]), str(fi["note"])
		])

	var ok := (floating_items.size() == 0 and scale_violations.is_empty() and unloaded_assets.is_empty())
	get_tree().quit(0 if ok else 2)


func _audit_single_item(space: PhysicsDirectSpaceState3D, it: Dictionary, threshold_m: float) -> Dictionary:
	var iid := str(it.get("id", "item"))
	var cat := str(it.get("category", "prop"))
	var tier := str(it.get("tier", "+24m"))
	var pos := it.get("pos", Vector3.ZERO) as Vector3
	var sz := it.get("size", Vector3.ONE) as Vector3
	var yaw := float(it.get("yaw", 0.0))
	var smode := str(it.get("sample_mode", "center"))
	var allow_water := bool(it.get("allow_water", false))
	var mask := R24CollisionBuilder.LAYER_WALKABLE | R24CollisionBuilder.LAYER_SOLID | (R24CollisionBuilder.LAYER_WATER if allow_water else 0)

	var sample_gaps: Array[float] = []
	var sample_notes: Array[String] = []

	if smode == "foundation_bottom":
		var cast_y := float(it.get("cast_from_y", pos.y + 0.45))
		var q_from := Vector3(pos.x, cast_y, pos.z)
		var q_to := Vector3(pos.x, pos.y - 6.0, pos.z)
		var hit := _cast_down_ray(space, q_from, q_to, mask)
		var gap := (pos.y - float(hit["y"])) if bool(hit["hit"]) else 999.0
		gap = maxf(0.0, gap)
		sample_gaps.append(gap)
		if not bool(hit["hit"]):
			sample_notes.append("no_ground_below_foundation")
	elif smode == "stair_ends_and_pier":
		var p0 := it["p0"] as Vector3
		var p1 := it["p1"] as Vector3
		var eff_bot_y := float(it.get("eff_bot_y", p0.y - 1.5))
		var ramp_excludes: Array[RID] = []
		if town_builder != null and town_builder.collision_builder != null:
			var sr_rid := town_builder.collision_builder.get_stair_ramps_body_rid()
			if sr_rid.is_valid():
				ramp_excludes.append(sr_rid)
		var endpoints: Array[Vector3] = [p0, p1]
		for end_pt in endpoints:
			var h_end := _cast_down_ray(space, end_pt + Vector3(0.0, 0.55, 0.0), end_pt + Vector3(0.0, -2.0, 0.0), mask)
			var g_end := absf(end_pt.y - float(h_end["y"])) if bool(h_end["hit"]) else 999.0
			sample_gaps.append(g_end)
			if g_end > threshold_m:
				sample_notes.append("stair_end_seam=%.3f" % g_end)
		var t_samples: Array[float] = [0.2, 0.5, 0.8]
		for t_m in t_samples:
			var mp := p0.lerp(p1, t_m)
			var h_pier := _cast_down_ray(space, Vector3(mp.x, mp.y + 0.40, mp.z), Vector3(mp.x, minf(eff_bot_y - 10.0, -5.0), mp.z), mask, ramp_excludes)
			var g_pier := maxf(0.0, eff_bot_y - float(h_pier["y"])) if bool(h_pier["hit"]) else 999.0
			sample_gaps.append(g_pier)
			if g_pier > threshold_m:
				sample_notes.append("stair_pier_t%.1f_gap=%.3f(hit=%.2f,bot=%.2f)" % [t_m, g_pier, float(h_pier["y"]) if bool(h_pier["hit"]) else -999.0, eff_bot_y])
	elif cat == "building":
		var fgen := str(it.get("generated_foundation", "flush_sill"))
		var fbot_y := float(it.get("foundation_bot_y", pos.y))
		var is_gate := bool(it.get("is_gatehouse", false))
		var rot_b := Basis(Vector3.UP, deg_to_rad(yaw))
		var exclude_rids: Array[RID] = []
		if town_builder != null and town_builder.collision_builder != null:
			var b_rid := town_builder.collision_builder.get_buildings_body_rid()
			if b_rid.is_valid():
				exclude_rids.append(b_rid)
		var locals: Array[Vector2] = [
			Vector2(-sz.x * 0.46, -sz.z * 0.46),
			Vector2(sz.x * 0.46, -sz.z * 0.46),
			Vector2(sz.x * 0.46, sz.z * 0.46),
			Vector2(-sz.x * 0.46, sz.z * 0.46),
		]
		if not is_gate:
			locals.append(Vector2.ZERO)
		for loc in locals:
			var wpt := pos + rot_b * Vector3(loc.x, 0.0, loc.y)
			var check_y := pos.y if fgen == "flush_sill" else fbot_y
			var h_b := _cast_down_ray(space, Vector3(wpt.x, pos.y + 0.35, wpt.z), Vector3(wpt.x, pos.y - 24.0, wpt.z), mask, exclude_rids)
			if not bool(h_b["hit"]):
				sample_gaps.append(999.0)
				sample_notes.append("no_physics_support_at_(%.1f,%.1f)" % [wpt.x, wpt.z])
			else:
				var hit_y := float(h_b["y"])
				var g := maxf(0.0, check_y - hit_y)
				sample_gaps.append(g)
				if g > threshold_m:
					sample_notes.append("corner_(%.1f,%.1f)_gap=%.3f(hit=%.2f,chk=%.2f)" % [wpt.x, wpt.z, g, hit_y, check_y])
	elif smode == "corners_and_center":
		var rot_b := Basis(Vector3.UP, deg_to_rad(yaw))
		var dx := sz.x * 0.44
		var dz := sz.z * 0.44
		var pts: Array[Vector2] = [Vector2(-dx, -dz), Vector2(dx, -dz), Vector2(dx, dz), Vector2(-dx, dz), Vector2.ZERO]
		for loc in pts:
			var wpt := pos + rot_b * Vector3(loc.x, 0.0, loc.y)
			var h_c := _cast_down_ray(space, Vector3(wpt.x, pos.y + 0.35, wpt.z), Vector3(wpt.x, pos.y - 6.0, wpt.z), mask)
			var g_c := maxf(0.0, pos.y - float(h_c["y"])) if bool(h_c["hit"]) else 999.0
			sample_gaps.append(g_c)
			if g_c > threshold_m:
				sample_notes.append("pt_(%.1f,%.1f)_gap=%.3f" % [wpt.x, wpt.z, g_c])
	else:
		var h_p := _cast_down_ray(space, Vector3(pos.x, pos.y + 0.35, pos.z), Vector3(pos.x, pos.y - 6.0, pos.z), mask)
		var g_p := maxf(0.0, pos.y - float(h_p["y"])) if bool(h_p["hit"]) else 999.0
		sample_gaps.append(g_p)
		if g_p > threshold_m:
			sample_notes.append("center_gap=%.3f(hit=%.2f,pos_y=%.2f)" % [g_p, float(h_p["y"]) if bool(h_p["hit"]) else -999.0, pos.y])

	var max_g := 0.0
	var min_g := 999.0
	for sg in sample_gaps:
		max_g = maxf(max_g, sg)
		min_g = minf(min_g, sg)
	if sample_gaps.is_empty():
		min_g = 0.0

	return {
		"id": iid,
		"category": cat,
		"tier": tier,
		"pos": [snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(pos.z, 0.01)],
		"min_gap_m": snappedf(min_g, 0.004),
		"max_gap_m": snappedf(max_g, 0.004),
		"is_floating": max_g > threshold_m,
		"note": "; ".join(sample_notes),
	}


func _cast_down_ray(space: PhysicsDirectSpaceState3D, from_pt: Vector3, to_pt: Vector3, mask: int, exclude_rids: Array[RID] = []) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from_pt, to_pt)
	q.collision_mask = mask
	q.collide_with_areas = false
	q.hit_from_inside = false
	if not exclude_rids.is_empty():
		q.exclude = exclude_rids
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return {"hit": false, "y": -9999.0}
	return {"hit": true, "y": (hit["position"] as Vector3).y}


func _run_play_smoke() -> void:
	town_builder.set_playable_active(true)
	await _wait_frames(3, 4)

	var pc := town_builder.player_controller
	var tiers_ok := true
	for tk in ["0m", "+12m", "+24m", "+34m", "+46m"]:
		pc.teleport_to_tier(tk)
		await _wait_frames(2, 2)
		if pc.player_body == null:
			tiers_ok = false

	# Test real AnimatableBody3D elevator stops 2 -> 0 -> 1 -> 2
	var lb := town_builder.links_builder
	lb.set_stop_immediate(0)
	await _wait_frames(2, 3)
	var stop0_y := lb.get_elevator_car_deck_center().y
	lb.set_stop_immediate(1)
	await _wait_frames(2, 3)
	var stop1_y := lb.get_elevator_car_deck_center().y
	lb.set_stop_immediate(2)
	await _wait_frames(2, 3)
	var stop2_y := lb.get_elevator_car_deck_center().y
	var elev_ok := (absf(stop0_y - 0.25) < 0.05 and absf(stop1_y - 12.5) < 0.05 and absf(stop2_y - 24.0) < 0.05)

	# Test shop UI open/close
	var im := town_builder.interaction_manager
	var shop_ok := false
	if im != null and im.shop_ui != null:
		im.shop_ui.open_service("item_shop")
		await _wait_frames(2, 1)
		shop_ok = im.shop_ui.is_menu_open()
		im.shop_ui.close_menu()

	var ok := tiers_ok and elev_ok and shop_ok
	print("[R21 PLAY_SMOKE] tiers_ok=%s elev_ok=%s (%.2f/%.2f/%.2f) shop_ok=%s" % [
		str(tiers_ok), str(elev_ok), stop0_y, stop1_y, stop2_y, str(shop_ok)
	])
	get_tree().quit(0 if ok else 3)


func _run_capture_task_a() -> void:
	var out_dir := _project_root().path_join("deliverables/round21/task_a_visuals")
	_ensure_dir(out_dir)

	lighting_rig.apply_lighting_mode("s3_golden_hour_3c")
	lighting_rig.set_sky_cloud_coverage(0.24)
	town_builder.set_playable_active(true)
	town_builder.set_exterior_only_visible(false)
	_hide_all_ui_layers(get_tree().root)
	await _wait_frames(4, 4)

	var pc := town_builder.player_controller
	var saved_players := 0
	for shot in TASK_A_SHOTS:
		pc.snap_player_and_camera(
			shot["pos"] as Vector3,
			float(shot["pyaw"]),
			float(shot["cyaw"]),
			float(shot["pitch"]),
			float(shot["dist"])
		)
		if pc.player_cam != null:
			pc.player_cam.current = true
		_hide_all_ui_layers(get_tree().root)
		await _wait_frames(4, 3)
		var out_p := out_dir.path_join(str(shot["file"]))
		if _save_viewport_png(out_p):
			saved_players += 1

	# Capture fixed-projection orthographic top-downs for each tier & full overview
	var ortho_cam := Camera3D.new()
	ortho_cam.name = "R21TopDownOrthoCam"
	ortho_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	ortho_cam.size = ORTHO_TOPDOWN_SIZE
	ortho_cam.near = 0.5
	ortho_cam.far = 360.0
	add_child(ortho_cam)
	ortho_cam.global_position = ORTHO_TOPDOWN_POS
	ortho_cam.look_at(ORTHO_TOPDOWN_LOOK, Vector3.FORWARD)
	ortho_cam.current = true
	lighting_rig.sync_sky_camera_dir(ORTHO_TOPDOWN_POS, ORTHO_TOPDOWN_LOOK)

	var top_slices := [
		["r21_topdown_all.png", "all"],
		["r21_topdown_0m.png", "0m"],
		["r21_topdown_12m.png", "+12m"],
		["r21_topdown_24m.png", "+24m"],
		["r21_topdown_34m.png", "+34m"],
		["r21_topdown_46m.png", "+46m"],
	]
	var saved_top := 0
	for ts in top_slices:
		town_builder.set_topdown_slice_visibility(str(ts[1]))
		_hide_all_ui_layers(get_tree().root)
		await _wait_frames(4, 2)
		if _save_viewport_png(out_dir.path_join(str(ts[0]))):
			saved_top += 1

	town_builder.set_topdown_slice_visibility("all")
	print("[R21 CAPTURE_TASK_A] saved_players=%d/15 saved_topdowns=%d/6 -> %s" % [saved_players, saved_top, out_dir])
	get_tree().quit(0 if (saved_players == 15 and saved_top == 6) else 4)


func _run_capture_r20_topdown_readonly() -> void:
	## Instantiates Round 20 Stage 3 town completely read-only (zero edits to round20_stage3/)
	## and photographs it with the EXACT same orthographic top-down camera as R21.
	var out_dir := _project_root().path_join("deliverables/round21/task_a_visuals")
	_ensure_dir(out_dir)

	var r20_scene_path := "res://scenes/round20_stage3/c3_windbell_town.tscn"
	var ps := ResourceLoader.load(r20_scene_path) as PackedScene
	if ps == null:
		push_error("[capture_r22_town] Cannot load read-only R20 scene: %s" % r20_scene_path)
		get_tree().quit(5)
		return

	var r20_root := ps.instantiate() as Node3D
	add_child(r20_root)
	await _wait_frames(8, 5)

	# Re-enforce exact 1920x1080 capture viewport & build identical orthographic top-down camera
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(1920, 1080))
		get_window().size = Vector2i(1920, 1080)

	var r20_builder: Node = null
	var r20_stack: Array[Node] = [r20_root]
	while not r20_stack.is_empty():
		var cur := r20_stack.pop_back() as Node
		if cur is Camera3D:
			(cur as Camera3D).current = false
		if r20_builder == null and cur.has_method("get_asset_load_status"):
			r20_builder = cur
		for ch in cur.get_children():
			r20_stack.append(ch)

	var ortho_cam := Camera3D.new()
	ortho_cam.name = "R20TopDownOrthoCam"
	ortho_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	ortho_cam.size = ORTHO_TOPDOWN_SIZE
	ortho_cam.near = 0.5
	ortho_cam.far = 360.0
	add_child(ortho_cam)
	ortho_cam.global_position = ORTHO_TOPDOWN_POS
	ortho_cam.look_at(ORTHO_TOPDOWN_LOOK, Vector3.FORWARD)
	ortho_cam.current = true

	_hide_all_ui_layers(get_tree().root)
	await _wait_frames(4, 2)

	# Identify R20 sub-builders dynamically to isolate 0m / +12m views cleanly too
	var sub_plaza: Node3D = null
	var sub_mid: Node3D = null
	if r20_builder != null:
		for ch in r20_builder.get_children():
			var nm := ch.name.to_lower()
			if ch is Node3D:
				if "plaza" in nm or "horizon" in nm:
					sub_plaza = ch as Node3D
				elif "mid" in nm or "cliff" in nm:
					sub_mid = ch as Node3D

	var r20_slices := [
		["r20_topdown_all.png", true, true],
		["r20_topdown_0m.png", false, false],
		["r20_topdown_12m.png", false, true],
		["r20_topdown_24m.png", true, true],
	]
	var saved := 0
	for sl in r20_slices:
		if sub_plaza != null:
			sub_plaza.visible = bool(sl[1])
		if sub_mid != null:
			sub_mid.visible = bool(sl[2])
		ortho_cam.current = true
		_hide_all_ui_layers(get_tree().root)
		await _wait_frames(4, 2)
		if _save_viewport_png(out_dir.path_join(str(sl[0]))):
			saved += 1

	print("[R21 CAPTURE_R20_TOPDOWN_READONLY] saved=%d/4 -> %s" % [saved, out_dir])
	get_tree().quit(0 if saved == 4 else 6)


func _run_task_b_qa(mode_name: String) -> void:
	await _wait_frames(3, 4)
	var qa: Node = R24QAVerifierScript.new()
	qa.name = "R24QAVerifier"
	add_child(qa)
	qa.call("setup", town_builder, lighting_rig, hero_cam, _project_root())
	var rc := 1
	match mode_name:
		"verify_wall_slide":
			rc = await qa.call("run_verify_wall_slide")
		"verify_corner_ram":
			rc = await qa.call("run_verify_corner_ram")
		"verify_human_walk":
			rc = await qa.call("run_verify_human_walk")
		"verify_wall_ram":
			rc = await qa.call("run_verify_wall_ram")
		"capture_collision_wireframes":
			rc = await qa.call("run_capture_collision_wireframes")
		"profile_smoothness_60s":
			rc = await qa.call("run_profile_smoothness_60s")
		"record_human_2min":
			rc = await qa.call("run_record_human_2min")
		"verify_act6_climb":
			rc = await qa.call("run_verify_act6_climb")
	get_tree().quit(rc)


func _run_verify_real_play_gate() -> void:
	var gate: Node = R24RealPlayGateScript.new()
	gate.name = "R24RealPlayGate"
	add_child(gate)
	gate.call("setup", town_builder, lighting_rig, hero_cam, _project_root(), _gate_tag)
	var rc := int(await gate.call("run_all_gates"))
	get_tree().quit(rc)


func _run_scan_zfighting() -> void:
	var gate: Node = R24RealPlayGateScript.new()
	gate.name = "R24RealPlayGateScan"
	add_child(gate)
	gate.call("setup", town_builder, lighting_rig, hero_cam, _project_root(), _gate_tag)
	var res: Dictionary = gate.call("_scan_static_coplanar_zfighting") as Dictionary
	var cnt := int(res.get("pair_count", -1))
	print("[SCAN_ZFIGHTING] boxes=%d coplanar_zfight_pairs=%d" % [H.recorded_visual_boxes.size(), cnt])
	get_tree().quit(0 if cnt == 0 else 1)


func _run_r22_verifier(mode_name: String) -> void:
	await _wait_frames(3, 4)
	var v: Node = R24R22VerifierScript.new()
	v.name = "R24R22Verifier"
	add_child(v)
	v.call("setup", town_builder, lighting_rig, hero_cam, _project_root())
	var rc := 1
	match mode_name:
		"verify_r22_stairs":
			rc = int(await v.call("run_verify_r22_stairs"))
		"record_r22_stairs_video":
			rc = int(await v.call("run_record_r22_stairs_video"))
		"verify_r22_cam_companions":
			rc = int(await v.call("run_verify_r22_cam_companions"))
		"capture_r22_showcases":
			rc = int(await v.call("run_capture_r22_showcases"))
	get_tree().quit(rc)


func _run_r23_verifier(mode_name: String) -> void:
	await _wait_frames(3, 4)
	var v: Node = R24VerifierScript.new()
	v.name = "R24Verifier"
	add_child(v)
	v.call("setup", town_builder, lighting_rig, hero_cam, _project_root())
	var rc := 1
	match mode_name:
		"capture_r24_showcases":
			rc = int(await v.call("run_capture_r24_showcases"))
		"record_r24_dynamics_30s":
			rc = int(await v.call("run_record_r24_dynamics_30s"))
		"record_r23_90s_video":
			rc = int(await v.call("run_record_r23_90s_video"))
		"capture_r23_shots":
			rc = int(await v.call("run_capture_r23_shots"))
	get_tree().quit(rc)
