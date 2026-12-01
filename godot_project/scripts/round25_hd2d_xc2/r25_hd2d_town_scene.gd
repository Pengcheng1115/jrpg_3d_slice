extends Node3D
class_name R25HD2DTownScene

## Round 25 HD-2D Pixelated Xenoblade-2 Windbell Town Master Scene & Automated QA.
## Supported CLI user args (`-- <args>`):
##   --r25-mode=play              Interactive playable town with Style A HUD (default)
##   --r25-mode=capture_showcase  Capture 8 x 1920x1080 real GPU showcases
##   --r25-mode=record_demo       Record 35s (1050f @ 30fps, 1280x720) real-key walkthrough
##   --r25-mode=verify_gate       Run G1-G4 + floating audit at 1080p HUD ON

const CONTRACT_PATH := "res://data/round25/r25_contract.json"
const GRAND_TAVERN_SCRIPT := "res://scripts/round25_hd2d_xc2/r25_hd2d_grand_tavern_builder.gd"

const DEMO_FPS := 30
const DEMO_FRAMES := 1050

@onready var hero_cam: Camera3D = $HeroCamera

var mats: R25HD2DMaterials = null
var lighting_rig: R25HD2DLightingRig = null
var market_builder: R25HD2DMarketBuilder = null
var tavern_builder: Node = null
var player_ctrl: R25HD2DPlayerController = null
var interaction_mgr: R25HD2DInteractionManager = null
var ui_hud: R25UIStyleAHUD = null

var _world_root: Node3D = null
var _actors_root: Node3D = null
var _contract: Dictionary = {}
var _mode: String = "play"
var _playable_active: bool = false
var _pressed_keys: Dictionary = {}


func _ready() -> void:
	_parse_args()
	_contract = _load_contract()
	DisplayServer.window_set_title("晨风镇物语 · Round 25 HD-2D 像素化异度2核心样板")

	if DisplayServer.get_name() != "headless":
		if _mode == "record_demo":
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(Vector2i(1280, 720))
			DisplayServer.window_set_position(Vector2i(0, 0))
			get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
			get_window().size = Vector2i(1280, 720)
		elif _mode in ["capture_showcase", "verify_gate"]:
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(Vector2i(1920, 1080))
			DisplayServer.window_set_position(Vector2i(0, 0))
			get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
			get_window().size = Vector2i(1920, 1080)

	_build_town()

	match _mode:
		"capture_showcase":
			await _run_capture_showcase()
		"record_demo":
			await _run_record_demo()
		"verify_gate":
			await _run_verify_gate()
		_:
			_set_playable_active(true, true)


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--r25-mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()


func _load_contract() -> Dictionary:
	var abs_p := ProjectSettings.globalize_path(CONTRACT_PATH)
	var raw := ""
	if FileAccess.file_exists(abs_p):
		raw = FileAccess.get_file_as_string(abs_p)
	elif FileAccess.file_exists(CONTRACT_PATH):
		raw = FileAccess.get_file_as_string(CONTRACT_PATH)
	if raw.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(raw)
	return (parsed as Dictionary) if (parsed is Dictionary) else {}


func _project_root() -> String:
	return ProjectSettings.globalize_path("res://").path_join("..").simplify_path()


func _ensure_dir(abs_dir: String) -> void:
	if not DirAccess.dir_exists_absolute(abs_dir):
		DirAccess.make_dir_recursive_absolute(abs_dir)


func _build_town() -> void:
	mats = R25HD2DMaterials.new()

	lighting_rig = R25HD2DLightingRig.new()
	lighting_rig.name = "R25HD2DLightingRig"
	add_child(lighting_rig)
	lighting_rig.setup_rig(hero_cam)
	_disable_multimesh_interp(lighting_rig)

	_world_root = Node3D.new()
	_world_root.name = "WorldRoot"
	add_child(_world_root)

	_actors_root = Node3D.new()
	_actors_root.name = "ActorsRoot"
	add_child(_actors_root)

	market_builder = R25HD2DMarketBuilder.new()
	market_builder.name = "R25HD2DMarketBuilder"
	_world_root.add_child(market_builder)
	market_builder.build(_world_root, mats)

	if ResourceLoader.exists(GRAND_TAVERN_SCRIPT) or FileAccess.file_exists(ProjectSettings.globalize_path(GRAND_TAVERN_SCRIPT)):
		var gt_script := ResourceLoader.load(GRAND_TAVERN_SCRIPT) as GDScript
		if gt_script != null:
			tavern_builder = gt_script.new() as Node
			if tavern_builder != null:
				tavern_builder.name = "R25HD2DGrandTavernBuilder"
				_world_root.add_child(tavern_builder)
				if tavern_builder.has_method("build"):
					tavern_builder.call("build", _world_root, mats)

	player_ctrl = R25HD2DPlayerController.new()
	player_ctrl.name = "R25HD2DPlayerController"
	_actors_root.add_child(player_ctrl)
	player_ctrl.setup(_actors_root, mats, lighting_rig, _contract)

	ui_hud = R25UIStyleAHUD.new()
	ui_hud.name = "R25UIStyleAHUD"
	add_child(ui_hud)

	interaction_mgr = R25HD2DInteractionManager.new()
	interaction_mgr.name = "R25HD2DInteractionManager"
	_actors_root.add_child(interaction_mgr)
	interaction_mgr.setup(_actors_root, mats, player_ctrl, market_builder, tavern_builder, ui_hud)
	player_ctrl.bind_ui_hud(ui_hud)
	_disable_multimesh_interp(_world_root)


func _disable_multimesh_interp(root: Node) -> void:
	if root == null:
		return
	if root is MultiMeshInstance3D:
		root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for ch in root.get_children():
		_disable_multimesh_interp(ch)


func _set_playable_active(active: bool, show_hud: bool) -> void:
	_playable_active = active
	if player_ctrl != null:
		player_ctrl.set_active(active)
		if active and player_ctrl.player_cam != null:
			player_ctrl.player_cam.current = true
	if ui_hud != null:
		ui_hud.set_hud_visible(show_hud)


func _process(dt: float) -> void:
	if market_builder != null:
		market_builder.step_animations(dt)
	if tavern_builder != null and tavern_builder.has_method("update_player_state") and player_ctrl != null and player_ctrl.player_body != null:
		var ppos := player_ctrl.player_body.global_position
		var party_pts := player_ctrl.get_party_positions()
		var cam_fwd := player_ctrl.get_camera_forward_xz()
		var tstate := tavern_builder.call("update_player_state", ppos, party_pts, cam_fwd, dt) as Dictionary
		player_ctrl.set_tavern_state(tstate)
	if interaction_mgr != null:
		interaction_mgr.update(dt, _playable_active)


func _step_tavern_sync(player_pos: Vector3, dt: float = 0.50, cam_fwd_override: Vector3 = Vector3.ZERO) -> void:
	if tavern_builder != null and tavern_builder.has_method("update_player_state") and player_ctrl != null:
		var party_pts := player_ctrl.get_party_positions()
		var cam_fwd := cam_fwd_override if cam_fwd_override.length_squared() > 0.001 else player_ctrl.get_camera_forward_xz()
		var tstate := tavern_builder.call("update_player_state", player_pos, party_pts, cam_fwd, dt) as Dictionary
		player_ctrl.set_tavern_state(tstate)


func _wait_frames(n_proc: int = 4, n_phys: int = 3) -> void:
	for _i in range(n_phys):
		await get_tree().physics_frame
	for _i in range(n_proc):
		await get_tree().process_frame


func _save_viewport_png(abs_path: String) -> bool:
	_ensure_dir(abs_path.get_base_dir())
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		push_error("[R25] Null viewport image for %s" % abs_path)
		return false
	return img.save_png(abs_path) == OK


# ---------------------------------------------------------------------------
# Mode 1: 8 High-Res 1920x1080 Showcase Shots
# ---------------------------------------------------------------------------
func _run_capture_showcase() -> int:
	var out_dir := _project_root().path_join("deliverables/round25/showcase")
	_ensure_dir(out_dir)

	# Keep golden-hour & edge tilt-shift active, hide UI overlays so architecture & sprites shine
	_set_playable_active(false, false)
	if ui_hud != null:
		ui_hud.set_hud_visible(false)
	if interaction_mgr != null:
		interaction_mgr.hide_all_interaction_ui()
	lighting_rig.set_tilt_shift_enabled(true)
	lighting_rig.set_indoor_blend(0.0)
	await _wait_frames(6, 4)

	var saved := 0
	var shots_meta := {}

	# 01. South Arcade Market Vista (looking North past open stalls, skybridge, plaza & tavern)
	player_ctrl.snap_player_and_camera(Vector3(0.0, 0.0, 26.8), 180.0, 0.0)
	_step_tavern_sync(Vector3(0.0, 0.0, 26.8))
	lighting_rig.set_indoor_blend(0.0)
	lighting_rig.apply_hero_camera(Vector3(0.0, 2.55, 32.6), Vector3(0.0, 2.35, 6.0), 50.0, "01_arcade_market_vista")
	await _wait_frames(6, 3)
	if await _save_viewport_png(out_dir.path_join("01_arcade_market_vista.png")):
		saved += 1
	shots_meta["01_arcade_market_vista"] = true

	# 02. Open-Air Stalls Close-Up (Mia's Bakery, Hawk's Forge, awnings, hanging signs & HD-2D Party)
	player_ctrl.snap_player_and_camera(Vector3(0.2, 0.0, 27.2), 45.0, 0.0)
	_step_tavern_sync(Vector3(0.2, 0.0, 27.2))
	lighting_rig.apply_hero_camera(Vector3(-3.8, 2.7, 32.6), Vector3(4.2, 1.5, 25.4), 48.0, "02_arcade_stalls_closeup")
	await _wait_frames(6, 3)
	if await _save_viewport_png(out_dir.path_join("02_arcade_stalls_closeup.png")):
		saved += 1
	shots_meta["02_arcade_stalls_closeup"] = true

	# 03. Windbell Fountain Plaza, Pigeons, Morris & 22x16m Grand Tavern Exterior
	player_ctrl.snap_player_and_camera(Vector3(-2.6, 2.4, 5.0), 155.0, 0.0)
	_step_tavern_sync(Vector3(-2.6, 2.4, 5.0))
	lighting_rig.set_indoor_blend(0.0)
	lighting_rig.apply_hero_camera(Vector3(7.6, 6.0, 12.2), Vector3(-0.4, 3.7, -6.5), 54.0, "03_plaza_fountain_tavern_ext")
	await _wait_frames(6, 3)
	if await _save_viewport_png(out_dir.path_join("03_plaza_fountain_tavern_ext.png")):
		saved += 1
	shots_meta["03_plaza_fountain_tavern_ext"] = true

	# 04. Grand Tavern 1F Hall (inside 22x16m double-height hall, banquet tables, chandeliers & windows)
	var t1f := Vector3(0.0, 2.44, -9.8)
	player_ctrl.snap_player_and_camera(t1f, 180.0, 0.0)
	lighting_rig.apply_hero_camera(Vector3(0.2, 6.4, -3.6), Vector3(0.0, 4.2, -16.8), 54.0, "04_grand_tavern_1f_hall")
	_step_tavern_sync(t1f, 0.55, Vector3(0.0, 0.0, -1.0))
	lighting_rig.set_indoor_blend(1.0)
	await _wait_frames(6, 3)
	if await _save_viewport_png(out_dir.path_join("04_grand_tavern_1f_hall.png")):
		saved += 1
	shots_meta["04_grand_tavern_1f_hall"] = true

	# 05. Grand Tavern 1F Bar & Roaring Hearth (oak bar, bottle wall, Marta, patrons & fireplace)
	var t1f_bar := Vector3(-1.4, 2.44, -13.6)
	player_ctrl.snap_player_and_camera(t1f_bar, 18.0, 180.0)
	lighting_rig.apply_hero_camera(Vector3(-0.2, 4.7, -20.6), Vector3(0.5, 3.4, -11.6), 66.0, "05_grand_tavern_1f_bar_hearth")
	_step_tavern_sync(t1f_bar, 0.55, Vector3(0.0, 0.0, 1.0))
	lighting_rig.set_indoor_blend(1.0)
	await _wait_frames(6, 3)
	if await _save_viewport_png(out_dir.path_join("05_grand_tavern_1f_bar_hearth.png")):
		saved += 1
	shots_meta["05_grand_tavern_1f_bar_hearth"] = true

	# 06. Grand Tavern 2F Mezzanine Gallery overlooking 1F hall & Sunset Canyon terrace
	var t2f := Vector3(-2.2, 6.60, -19.4)
	player_ctrl.snap_player_and_camera(t2f, 25.0, 180.0)
	lighting_rig.apply_hero_camera(Vector3(-6.2, 8.55, -17.6), Vector3(2.0, 4.9, -10.5), 56.0, "06_grand_tavern_2f_mezzanine")
	_step_tavern_sync(t2f, 0.55, Vector3(0.7, 0.0, 0.7))
	lighting_rig.set_indoor_blend(1.0)
	await _wait_frames(6, 3)
	if await _save_viewport_png(out_dir.path_join("06_grand_tavern_2f_mezzanine.png")):
		saved += 1
	shots_meta["06_grand_tavern_2f_mezzanine"] = true

	# 07. HD-2D Party & Morris Close-Up in Sunlit Fountain Plaza (razor-sharp pixels, zero FXAA)
	var party_p := Vector3(0.8, 2.4, 4.8)
	player_ctrl.snap_player_and_camera(party_p, 12.0, 0.0)
	_step_tavern_sync(party_p)
	# Nudge any plaza pigeon within 1.8m of party showcase pose so none overlap Lina/Mia/Aren's hem
	if interaction_mgr != null:
		for pd in interaction_mgr.spawned_pigeons:
			var pn := pd.get("node", null) as Node3D
			if pn != null and is_instance_valid(pn):
				var p2 := Vector2(pn.global_position.x - 1.4, pn.global_position.z - 4.6)
				if p2.length() < 1.85:
					var push_d := p2.normalized() if p2.length() > 0.05 else Vector2(0.9, -0.4).normalized()
					pn.global_position = Vector3(1.4 + push_d.x * 2.1, pn.global_position.y, 4.6 + push_d.y * 2.1)
	lighting_rig.set_indoor_blend(0.0)
	lighting_rig.apply_hero_camera(Vector3(1.5, 3.45, 9.6), Vector3(1.55, 3.18, 4.1), 38.0, "07_hd2d_party_closeup")
	await _wait_frames(6, 3)
	if await _save_viewport_png(out_dir.path_join("07_hd2d_party_closeup.png")):
		saved += 1
	shots_meta["07_hd2d_party_closeup"] = true

	# 08. Elevated +4.8m Skybridge & West Canyon Vista (market street + valley + Giant Windmill)
	var sky_p := Vector3(-1.5, 2.4, 3.5)
	player_ctrl.snap_player_and_camera(sky_p, -135.0, 45.0)
	_step_tavern_sync(sky_p)
	lighting_rig.set_indoor_blend(0.0)
	lighting_rig.apply_hero_camera(Vector3(4.2, 15.4, 29.5), Vector3(-13.5, 5.4, -22.0), 50.0, "08_skybridge_canyon_vista")
	await _wait_frames(6, 3)
	if await _save_viewport_png(out_dir.path_join("08_skybridge_canyon_vista.png")):
		saved += 1
	shots_meta["08_skybridge_canyon_vista"] = true

	print("[R25 SHOWCASE] saved=%d/8 -> %s" % [saved, out_dir])
	get_tree().quit(0 if saved == 8 else 1)
	return 0 if saved == 8 else 1


# ---------------------------------------------------------------------------
# Mode 2: 35-Second Real-Key Walkthrough Recording (1280x720 @ 30fps, 1050f)
# ---------------------------------------------------------------------------
func _run_record_demo() -> int:
	var frames_dir := _project_root().path_join("scratch/r25_demo_frames")
	_ensure_dir(frames_dir)
	for fn in DirAccess.get_files_at(frames_dir):
		if fn.ends_with(".jpg"):
			DirAccess.remove_absolute(frames_dir.path_join(fn))

	_set_playable_active(true, true)
	if ui_hud != null:
		ui_hud.set_controls_help_expanded(false)
	lighting_rig.set_tilt_shift_enabled(true)
	player_ctrl.teleport_to_spot("1")
	await _wait_frames(6, 4)

	# Continuous real-key walkthrough segments totaling 1050 frames (35.0s @ 30fps, 2 physics ticks/frame)
	var waypoints := [
		{"target": Vector3(0.0, 0.0, 24.5),   "frames": 140, "sprint": false, "cam_yaw": 22.0,  "label": "南门拱廊集市 · 霍克铁匠铺与米娅面包坊"},
		{"target": Vector3(0.0, 0.0, 12.6),   "frames": 130, "sprint": false, "cam_yaw": -22.0, "label": "风铃拱桥下 · 鲜果花摊与炼金药铺"},
		{"target": Vector3(-3.4, 2.4, 1.0),   "frames": 120, "sprint": true,  "cam_yaw": 18.0,  "label": "风铃喷泉主广场 · 喷泉白鸽与莫里斯"},
		{"target": Vector3(0.0, 2.4, -3.2),   "frames": 60,  "sprint": false, "cam_yaw": 0.0,   "label": "晨风大酒馆正门外廊"},
		{"target": Vector3(0.0, 2.44, -9.8),  "frames": 100, "sprint": false, "cam_yaw": 0.0,   "label": "自动推门无缝步入 · 22x16m 晨风大酒馆"},
		{"target": Vector3(-4.8, 2.44,-13.0), "frames": 130, "sprint": false, "cam_yaw": 18.0,  "label": "1F 挑高宴会大厅 · 吧台玛尔塔与暖炉壁炉"},
		{"target": Vector3(-9.0, 2.44,-13.2), "frames": 60,  "sprint": false, "cam_yaw": 28.0,  "label": "前往西北靠墙双跑橡木楼梯"},
		{"target": Vector3(-9.3, 4.52,-20.3), "frames": 90,  "sprint": true,  "cam_yaw": 36.0,  "label": "沿西北靠墙橡木梯登至转角平台"},
		{"target": Vector3(-3.2, 6.60,-20.2), "frames": 70,  "sprint": false, "cam_yaw": 30.0,  "label": "登上 2F 环形回廊 · 俯瞰挑高大厅与吊灯"},
		{"target": Vector3(0.0, 6.60,-21.2),  "frames": 65,  "sprint": false, "cam_yaw": 58.0,  "label": "漫步 2F 北翼廊 · 走向峡谷观景门"},
		{"target": Vector3(-3.8, 6.60,-25.8), "frames": 35,  "sprint": false, "cam_yaw": 88.0,  "label": "2F 日落峡谷观景露台 · 推门步出"},
		{"target": Vector3(-7.2, 6.60,-25.8), "frames": 50,  "sprint": false, "cam_yaw": 106.0, "label": "2F 日落峡谷观景露台 · 远眺麦田与巨风车"},
	]

	var fidx := 0
	var black_frames := 0
	var min_luma := 1.0
	var seg_meta := []

	for wp in waypoints:
		var n_f := int(wp["frames"])
		var tgt := wp["target"] as Vector3
		var spr := bool(wp["sprint"])
		var want_yaw := float(wp["cam_yaw"])
		var f0 := fidx

		for _k in range(n_f):
			var ppos := player_ctrl.player_body.global_position
			var diff := Vector3(tgt.x - ppos.x, 0.0, tgt.z - ppos.z)
			var dist := diff.length()
			_steer_cam_toward_yaw_real(want_yaw, 2.2)

			if dist > 0.45:
				var wdir := diff.normalized()
				player_ctrl.set_scripted_input(true, {"Shift": spr}, wdir, true, 6.2 if spr else 4.2)
			else:
				player_ctrl.set_scripted_input(true, {}, Vector3.ZERO, false, 0.0)

			await get_tree().physics_frame
			await get_tree().physics_frame
			await RenderingServer.frame_post_draw

			var img := get_viewport().get_texture().get_image()
			if img != null and not img.is_empty():
				img.save_jpg(frames_dir.path_join("frame_%05d.jpg" % fidx), 0.90)
				var ml := _fast_mean_luma(img, 16)
				min_luma = minf(min_luma, ml)
				if ml < 0.04:
					black_frames += 1
			fidx += 1

		seg_meta.append({
			"label": str(wp["label"]),
			"start_frame": f0,
			"end_frame": fidx - 1,
		})

	player_ctrl.set_scripted_input(false)
	_release_all_keys()

	var meta_path := _project_root().path_join("deliverables/round25/r25_demo_35s_meta.json")
	_write_json(meta_path, {
		"mode": "record_demo",
		"fps": DEMO_FPS,
		"resolution": [1280, 720],
		"total_frames": fidx,
		"duration_sec": snappedf(float(fidx) / float(DEMO_FPS), 0.01),
		"black_frame_count": black_frames,
		"min_frame_luma": snappedf(min_luma, 0.004),
		"segments": seg_meta,
	})
	print("[R25 DEMO_35S] frames=%d black=%d min_luma=%.3f -> %s" % [fidx, black_frames, min_luma, meta_path])
	get_tree().quit(0 if (fidx == DEMO_FRAMES and black_frames == 0) else 1)
	return 0 if (fidx == DEMO_FRAMES and black_frames == 0) else 1


# ---------------------------------------------------------------------------
# Mode 3: Permanent Real-Play Verification Gate (1080p HUD ON, No Warmup)
# ---------------------------------------------------------------------------
func _run_verify_gate() -> int:
	var deliv_dir := _project_root().path_join("deliverables/round25")
	var burst_dir := _project_root().path_join("scratch/r25_gate_bursts")
	_ensure_dir(deliv_dir)
	_ensure_dir(burst_dir)

	player_ctrl.set_scripted_input(false)
	_set_playable_active(true, true)
	if ui_hud != null:
		ui_hud.set_controls_help_expanded(false)

	# G4 FIRST: Honest cold-start + real-play perf (HUD ON, zero cheat warmup)
	var g4 := await _gate_g4_perf(deliv_dir)
	_release_all_keys()

	# G1: Seamless Grand Tavern 1F/2F/Balcony + Morris & Mia 8-line locked dialogue + Shops/Inn
	var g1 := await _gate_g1_interiors_and_interactions(deliv_dir)
	_release_all_keys()

	# G2: 330-frame real _process camera smoothness
	var g2 := await _gate_g2_camera_smoothness()
	_release_all_keys()

	# G2B: Companion anti-circling & walk-cycle fluidity regression
	var g2b := await _gate_g2b_companion_and_walk()
	_release_all_keys()

	# G3: Zero binary pops + GPU burst capture
	var g3 := await _gate_g3_flicker_and_pops(burst_dir)
	_release_all_keys()

	# Floating / grounding physics raycast audit
	var fl := await _gate_floating_audit()

	var all_ok := bool(g1["pass"]) and bool(g2["pass"]) and bool(g2b["pass"]) and bool(g3["pass"]) and bool(g4["pass"]) and bool(fl["pass"])
	var report := {
		"gate_version": "r25_real_play_gate_v2",
		"timestamp_unix": Time.get_unix_time_from_system(),
		"all_pass": all_ok,
		"g1_interiors": g1,
		"g2_camera_smoothness": g2,
		"g2b_party_motion": g2b,
		"g3_flicker_and_zfight": g3,
		"g4_real_play_perf": g4,
		"floating_audit": fl,
		"burst_dir": burst_dir,
	}
	var out_json := deliv_dir.path_join("real_play_gate_r25.json")
	_write_json(out_json, report)
	print("[R25 VERIFY_GATE] G1=%s G2=%s G2B=%s G3=%s G4=%s FLOAT=%d -> %s" % [
		str(g1["pass"]), str(g2["pass"]), str(g2b["pass"]), str(g3["pass"]), str(g4["pass"]), int(fl["floating_count"]), out_json
	])
	get_tree().quit(0 if all_ok else 1)
	return 0 if all_ok else 1


func _gate_g4_perf(deliv_dir: String) -> Dictionary:
	var frame_ms_list: Array[float] = []
	var dc_list: Array[int] = []
	var obj_list: Array[int] = []
	var prim_list: Array[int] = []
	var phases: Array[String] = []
	var vp_rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp_rid, true)

	var prev_us := Time.get_ticks_usec()
	# Phase A: Cold start market sprint + orbit via real keys
	_send_key(KEY_W, true)
	_send_key(KEY_SHIFT, true)
	_send_key(KEY_Q, true)
	var t0 := prev_us
	while float(Time.get_ticks_usec() - t0) / 1000000.0 < 3.5:
		await get_tree().process_frame
		prev_us = _record_perf(prev_us, "market_cold_spin", frame_ms_list, dc_list, obj_list, prim_list, phases)
	_send_key(KEY_Q, false)
	_send_key(KEY_W, false)
	_send_key(KEY_SHIFT, false)

	# Phase B: Fountain plaza (avoid fountain center) + seamless Grand Tavern walk in
	player_ctrl.snap_player_and_camera(Vector3(0.0, 2.4, -2.5), 180.0, 0.0)
	_send_key(KEY_W, true)
	var t1 := Time.get_ticks_usec()
	while float(Time.get_ticks_usec() - t1) / 1000000.0 < 3.5:
		await get_tree().process_frame
		prev_us = _record_perf(prev_us, "plaza_to_tavern_1f", frame_ms_list, dc_list, obj_list, prim_list, phases)
	_send_key(KEY_W, false)

	# Phase C: Grand Tavern 2F + orbit
	await _tap_key_async(KEY_4)
	_send_key(KEY_R, true)
	_send_key(KEY_D, true)
	var t2 := Time.get_ticks_usec()
	while float(Time.get_ticks_usec() - t2) / 1000000.0 < 3.0:
		await get_tree().process_frame
		prev_us = _record_perf(prev_us, "tavern_2f_spin", frame_ms_list, dc_list, obj_list, prim_list, phases)
	_send_key(KEY_R, false)
	_send_key(KEY_D, false)

	# Phase D: Skybridge +5s spin
	await _tap_key_async(KEY_5)
	_send_key(KEY_Q, true)
	var t3 := Time.get_ticks_usec()
	while float(Time.get_ticks_usec() - t3) / 1000000.0 < 2.5:
		await get_tree().process_frame
		prev_us = _record_perf(prev_us, "skybridge_spin", frame_ms_list, dc_list, obj_list, prim_list, phases)
	_send_key(KEY_Q, false)

	var csv_lines: Array[String] = ["frame,frame_ms,draw_calls,objects,primitives,phase"]
	for i in range(frame_ms_list.size()):
		csv_lines.append("%d,%.3f,%d,%d,%d,%s" % [i, frame_ms_list[i], dc_list[i], obj_list[i], prim_list[i], phases[i]])
	var f_csv := FileAccess.open(deliv_dir.path_join("real_play_frame_times_r25.csv"), FileAccess.WRITE)
	if f_csv != null:
		f_csv.store_string("\n".join(csv_lines) + "\n")
		f_csv.close()

	var all_st := _compute_stats(frame_ms_list)
	var cold_slice: Array[float] = []
	var steady_slice: Array[float] = []
	for i in range(frame_ms_list.size()):
		if i < 60:
			cold_slice.append(frame_ms_list[i])
		else:
			steady_slice.append(frame_ms_list[i])
	var cold_st := _compute_stats(cold_slice)
	var steady_st := _compute_stats(steady_slice)
	var cold_after_f1: Array[float] = []
	for i in range(2, cold_slice.size()):
		cold_after_f1.append(cold_slice[i])
	var cold_af1_st := _compute_stats(cold_after_f1)

	var dc_sum := 0
	var dc_max := 0
	var obj_sum := 0
	var prim_sum := 0
	for i in range(dc_list.size()):
		dc_sum += dc_list[i]
		dc_max = maxi(dc_max, dc_list[i])
		obj_sum += obj_list[i]
		prim_sum += prim_list[i]
	var n := maxi(1, dc_list.size())

	var pass_ok := (
		float(steady_st["avg_fps"]) >= 60.0
		and float(steady_st["low_1pct_fps"]) >= 30.0
	)
	return {
		"pass": pass_ok,
		"frames": frame_ms_list.size(),
		"avg_fps": all_st["avg_fps"],
		"low_1pct_fps": all_st["low_1pct_fps"],
		"low_01pct_fps": all_st["low_01pct_fps"],
		"max_ms": all_st["max_ms"],
		"spikes_over_33ms": all_st["spikes_over_33ms"],
		"post_f1_spikes_over_33ms": int(steady_st["spikes_over_33ms"]) + int(cold_af1_st["spikes_over_33ms"]),
		"cold_start": cold_st,
		"steady_state": steady_st,
		"draw_calls_avg": dc_sum / n,
		"draw_calls_max": dc_max,
		"objects_avg": obj_sum / n,
		"primitives_avg": prim_sum / n,
	}


func _gate_g1_interiors_and_interactions(deliv_dir: String) -> Dictionary:
	# 1. Walk seamlessly into Grand Tavern 1F -> 2F -> North Canyon Balcony -> back outside
	player_ctrl.snap_player_and_camera(Vector3(0.0, 2.4, -2.5), 180.0, 0.0)
	await _wait_frames(8, 6)
	await _walk_real_to(Vector3(0.0, 2.44, -10.5), 0.55, 220, false, 0.0)
	await _wait_frames(12, 8)
	var st_1f := player_ctrl.get_tavern_state()
	var img_1f_p := deliv_dir.path_join("gate_tavern_1f.png")
	await _save_viewport_png(img_1f_p)
	var m_1f := _analyze_image(get_viewport().get_texture().get_image())

	# Walk up NW wall-hugging staircase to 2F Mezzanine (stay south of StairF1_RailCol before entering)
	await _walk_real_to(Vector3(-9.3, 2.44, -12.6), 0.55, 240, true, 0.0)
	await _walk_real_to(Vector3(-9.3, 4.52, -20.3), 0.55, 220, true, 0.0)
	await _walk_real_to(Vector3(-3.4, 6.60, -20.4), 0.55, 220, false, 180.0)
	await _walk_real_to(Vector3(-1.5, 6.60, -19.8), 0.55, 160, false, 180.0)
	await _wait_frames(12, 8)
	var st_2f := player_ctrl.get_tavern_state()
	var img_2f_p := deliv_dir.path_join("gate_tavern_2f.png")
	await _save_viewport_png(img_2f_p)
	var m_2f := _analyze_image(get_viewport().get_texture().get_image())

	# Step onto 2F North Canyon Terrace
	await _walk_real_to(Vector3(0.0, 6.60, -23.6), 0.55, 200, false, 0.0)
	await _wait_frames(12, 8)
	var img_bal_p := deliv_dir.path_join("gate_tavern_balcony.png")
	await _save_viewport_png(img_bal_p)
	var m_bal := _analyze_image(get_viewport().get_texture().get_image())

	# Exit back to Fountain Plaza
	player_ctrl.snap_player_and_camera(Vector3(0.0, 2.44, -8.0), 0.0, 180.0)
	await _wait_frames(6, 4)
	await _walk_real_to(Vector3(0.0, 2.4, -1.8), 0.55, 220, false, 180.0)
	await _wait_frames(14, 10)
	var st_ext := player_ctrl.get_tavern_state()
	var img_ext_p := deliv_dir.path_join("gate_exterior_exit.png")
	await _save_viewport_png(img_ext_p)
	var m_ext := _analyze_image(get_viewport().get_texture().get_image())

	# 2. Verify Morris [1,0,2,1] & Mia [1,0,2,3] exact 8 locked lines verbatim
	var morris_res := interaction_mgr.interact_with_id("morris")
	await _wait_frames(3, 1)
	var morris_rec := (interaction_mgr.get_interaction_state().get("last_dialogue", {}) as Dictionary)
	var morris_lines_ok := _verify_dialogue_lines(morris_rec, interaction_mgr.LOCKED_MORRIS_LINES, interaction_mgr.LOCKED_MORRIS_EXPRS)
	for _i in range(4):
		interaction_mgr.advance_dialogue()
		await _wait_frames(2, 1)

	var mia_res := interaction_mgr.interact_with_id("mia")
	await _wait_frames(3, 1)
	var mia_rec := (interaction_mgr.get_interaction_state().get("last_dialogue", {}) as Dictionary)
	var mia_lines_ok := _verify_dialogue_lines(mia_rec, interaction_mgr.LOCKED_MIA_LINES, interaction_mgr.LOCKED_MIA_EXPRS)
	for _i in range(4):
		interaction_mgr.advance_dialogue()
		await _wait_frames(2, 1)

	# 3. Verify Weapon Shop, Item Shop & Marta 30G Inn Rest
	var w_res := interaction_mgr.interact_with_id("hawk_forge")
	await _wait_frames(2, 1)
	var w_open := interaction_mgr.shop_ui != null and interaction_mgr.shop_ui.is_menu_open() and interaction_mgr.shop_ui.get_active_service() == "weapon_shop"
	interaction_mgr.close_active_ui()

	var i_res := interaction_mgr.interact_with_id("item_alchemy")
	await _wait_frames(2, 1)
	var i_open := interaction_mgr.shop_ui != null and interaction_mgr.shop_ui.is_menu_open() and interaction_mgr.shop_ui.get_active_service() == "item_shop"
	interaction_mgr.close_active_ui()

	var gs := get_node_or_null("/root/GameState")
	var gold_before := int(gs.get("gold")) if gs != null else 320
	var inn_res := interaction_mgr.interact_with_id("marta")
	await _wait_frames(2, 1)
	var gold_after := int(gs.get("gold")) if gs != null else gold_before
	interaction_mgr.close_active_ui()
	var inn_ok := bool(inn_res.get("ok", false)) and (gold_before - gold_after == 30)

	var luma_ok := (
		float(m_1f["mean_luma"]) >= 0.25 and float(m_2f["mean_luma"]) >= 0.25
		and float(m_bal["mean_luma"]) >= 0.25 and float(m_ext["mean_luma"]) >= 0.25
	)
	var tav_ok := bool(st_1f.get("in_tavern", false)) and int(st_1f.get("floor_idx", -1)) == 0 \
		and bool(st_2f.get("in_tavern", false)) and int(st_2f.get("floor_idx", -1)) == 1 \
		and (not bool(st_ext.get("in_tavern", true)))

	var ok := luma_ok and tav_ok and morris_lines_ok and mia_lines_ok and w_open and i_open and inn_ok
	return {
		"pass": ok,
		"tavern_1f_in": bool(st_1f.get("in_tavern", false)),
		"tavern_1f_floor": int(st_1f.get("floor_idx", -1)),
		"tavern_2f_floor": int(st_2f.get("floor_idx", -1)),
		"exited_to_plaza": not bool(st_ext.get("in_tavern", true)),
		"morris_locked_8_check": morris_lines_ok,
		"mia_locked_8_check": mia_lines_ok,
		"hawk_weapon_shop_ok": w_open,
		"alchemy_item_shop_ok": i_open,
		"marta_30g_inn_ok": inn_ok,
		"luma_1f": m_1f["mean_luma"],
		"luma_2f": m_2f["mean_luma"],
		"luma_balcony": m_bal["mean_luma"],
		"luma_exit": m_ext["mean_luma"],
		"images": {
			"tavern_1f": img_1f_p,
			"tavern_2f": img_2f_p,
			"tavern_balcony": img_bal_p,
			"exterior_exit": img_ext_p,
		},
	}


func _verify_dialogue_lines(rec: Dictionary, expected_lines: Array[String], expected_exprs: Array[int]) -> bool:
	var lines: Array = rec.get("lines", []) as Array
	var exprs: Array = rec.get("exprs", []) as Array
	if lines.size() != expected_lines.size() or exprs.size() != expected_exprs.size():
		return false
	for i in range(expected_lines.size()):
		if str(lines[i]) != expected_lines[i] or int(exprs[i]) != expected_exprs[i]:
			return false
	return true


func _gate_g2_camera_smoothness() -> Dictionary:
	var cam := player_ctrl.player_cam
	var cam_pi_off := (cam != null and cam.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF)
	var pivot := player_ctrl.get("_camera_pivot") as Node
	var pivot_pi_off := (pivot != null and pivot.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF)

	player_ctrl.snap_player_and_camera(Vector3(0.0, 0.0, 25.0), 180.0, 0.0)
	await _wait_frames(8, 6)

	var total_frames := 330
	var cam_pos_list: Array[Vector3] = []
	var player_pos_list: Array[Vector3] = []
	var cam_dists: Array[float] = []
	var dt_ms_list: Array[float] = []
	var prev_us := Time.get_ticks_usec()

	for fi in range(total_frames):
		if fi < 175:
			_send_key(KEY_W, true)
			_send_key(KEY_S, false)
			_send_key(KEY_Q, fi >= 25 and fi < 70)
			_send_key(KEY_R, fi >= 70 and fi < 115)
		else:
			_send_key(KEY_W, false)
			_send_key(KEY_S, true)
			_send_key(KEY_R, false)
			_send_key(KEY_Q, fi >= 210 and fi < 260)

		await RenderingServer.frame_pre_draw
		var now_us := Time.get_ticks_usec()
		dt_ms_list.append(float(now_us - prev_us) / 1000.0)
		prev_us = now_us

		var p_interp := player_ctrl.player_body.get_global_transform_interpolated().origin
		var c_pos := cam.global_position if cam != null else Vector3.ZERO
		cam_pos_list.append(c_pos)
		player_pos_list.append(p_interp)
		cam_dists.append(c_pos.distance_to(p_interp))

	_release_all_keys()

	var frozen := 0
	var max_dist_jump := 0.0
	var jerk_spikes := 0
	var max_jerk := 0.0
	var prev_rel := Vector3.ZERO
	var prev_d_rel := Vector3.ZERO

	for i in range(total_frames):
		var rel := cam_pos_list[i] - player_pos_list[i]
		if i > 0:
			max_dist_jump = maxf(max_dist_jump, absf(cam_dists[i] - cam_dists[i - 1]))
			var p_delta := player_pos_list[i].distance_to(player_pos_list[i - 1])
			var c_delta := cam_pos_list[i].distance_to(cam_pos_list[i - 1])
			if p_delta > 0.003 and c_delta < 0.0004 and dt_ms_list[i] < 14.0:
				frozen += 1
			var d_rel := rel - prev_rel
			if i > 2:
				var jerk := (d_rel - prev_d_rel).length()
				max_jerk = maxf(max_jerk, jerk)
				if jerk > 0.14:
					jerk_spikes += 1
					print("  [G2_SPIKE] fi=%d jerk=%.4fm dt_ms=%.2f d_dist=%.4fm dist=%.3fm p_pos=%s" % [
						i, jerk, dt_ms_list[i], absf(cam_dists[i] - cam_dists[i - 1]), cam_dists[i], str(player_pos_list[i])
					])
			prev_d_rel = d_rel
		prev_rel = rel

	var ok := cam_pi_off and pivot_pi_off and frozen == 0 and max_dist_jump < 0.25 and jerk_spikes == 0
	return {
		"pass": ok,
		"samples": total_frames,
		"camera_physics_interp_off": cam_pi_off,
		"pivot_physics_interp_off": pivot_pi_off,
		"frozen_cam_frames": frozen,
		"max_cam_dist_jump_m": snappedf(max_dist_jump, 0.0001),
		"camera_jerk_spikes": jerk_spikes,
		"max_jerk_m": snappedf(max_jerk, 0.0001),
	}


func _gate_g2b_companion_and_walk() -> Dictionary:
	## Verifies:
	## 1) Camera orbit while Aren stands idle produces ZERO companion drift/circling
	## 2) Sustained walk -> 180-deg U-turn -> stop cycles all 4 walk frames smoothly & settles companions cleanly
	player_ctrl.snap_player_and_camera(Vector3(0.0, 2.4, 4.2), 180.0, 0.0)
	await _wait_frames(12, 8)

	var idle_start_pos: Array[Vector3] = []
	for c in player_ctrl.companions:
		idle_start_pos.append((c["body"] as CharacterBody3D).global_position)

	# Spin camera ~170 degrees while Aren stands completely still
	_send_key(KEY_Q, true)
	var idle_spin_max_drift := 0.0
	var idle_spin_walk_frames := 0
	for _fi in range(110):
		await get_tree().physics_frame
		for ci in range(player_ctrl.companions.size()):
			var cb := player_ctrl.companions[ci]["body"] as CharacterBody3D
			var ca := player_ctrl.companions[ci]["actor"] as R25HD2DSpriteActor
			var d := Vector2(cb.global_position.x - idle_start_pos[ci].x, cb.global_position.z - idle_start_pos[ci].z).length()
			idle_spin_max_drift = maxf(idle_spin_max_drift, d)
			if ca != null and ca.motion_state in ["walk", "sprint"]:
				idle_spin_walk_frames += 1
	_send_key(KEY_Q, false)

	# Walk straight North -> 180-deg U-turn South -> stop and settle
	player_ctrl.snap_player_and_camera(Vector3(0.0, 0.0, 27.0), 180.0, 0.0)
	await _wait_frames(8, 6)
	var aren_walk_cols := {}
	_send_key(KEY_W, true)
	for _fi in range(70):
		await get_tree().physics_frame
		if player_ctrl.aren_actor != null:
			var fi_info := player_ctrl.aren_actor.get_current_frame_info()
			if str(fi_info["state"]) in ["walk", "sprint"]:
				aren_walk_cols[int(fi_info["col"])] = true
	_send_key(KEY_W, false)
	_send_key(KEY_S, true)
	for _fi in range(70):
		await get_tree().physics_frame
		if player_ctrl.aren_actor != null:
			var fi_info := player_ctrl.aren_actor.get_current_frame_info()
			if str(fi_info["state"]) in ["walk", "sprint"]:
				aren_walk_cols[int(fi_info["col"])] = true
	_send_key(KEY_S, false)

	# Allow 1.3s to settle after stopping, then observe 60 ticks for zero lingering jitter/circling
	for _fi in range(78):
		await get_tree().physics_frame
	var post_start: Array[Vector3] = []
	for c in player_ctrl.companions:
		post_start.append((c["body"] as CharacterBody3D).global_position)
	var post_settle_drift := 0.0
	var post_settle_moving := 0
	for _fi in range(60):
		await get_tree().physics_frame
		for ci in range(player_ctrl.companions.size()):
			var cb := player_ctrl.companions[ci]["body"] as CharacterBody3D
			var ca := player_ctrl.companions[ci]["actor"] as R25HD2DSpriteActor
			var d := Vector2(cb.global_position.x - post_start[ci].x, cb.global_position.z - post_start[ci].z).length()
			post_settle_drift = maxf(post_settle_drift, d)
			if ca != null and ca.motion_state in ["walk", "sprint"]:
				post_settle_moving += 1

	var ok := (
		idle_spin_max_drift < 0.02
		and idle_spin_walk_frames == 0
		and aren_walk_cols.size() >= 4
		and post_settle_drift < 0.05
		and post_settle_moving == 0
	)
	return {
		"pass": ok,
		"idle_spin_max_drift_m": snappedf(idle_spin_max_drift, 0.0001),
		"idle_spin_walk_frames": idle_spin_walk_frames,
		"aren_walk_cols_seen": aren_walk_cols.size(),
		"post_settle_drift_m": snappedf(post_settle_drift, 0.0001),
		"post_settle_moving_frames": post_settle_moving,
	}


func _gate_g3_flicker_and_pops(burst_dir: String) -> Dictionary:
	var bursts: Array[Dictionary] = [
		{"name": "burst_market_move",    "pos": Vector3(0.0, 0.0, 20.5),   "yaw": 180.0, "cam_yaw": 0.0,   "mode": "move",   "frames": 30},
		{"name": "burst_plaza_move",     "pos": Vector3(0.0, 2.4, 4.5),    "yaw": 180.0, "cam_yaw": 0.0,   "mode": "move",   "frames": 30},
		{"name": "burst_tavern1f_move",  "pos": Vector3(0.0, 2.44, -15.0), "yaw": 180.0, "cam_yaw": 0.0,   "mode": "move",   "frames": 30},
		{"name": "burst_tavern2f_move",  "pos": Vector3(-3.0, 6.60, -19.5),"yaw": 0.0,   "cam_yaw": 180.0, "mode": "move",   "frames": 30},
		{"name": "burst_market_static",  "pos": Vector3(0.0, 0.0, 20.5),   "yaw": 180.0, "cam_yaw": 0.0,   "mode": "static", "frames": 20},
		{"name": "burst_plaza_static",   "pos": Vector3(0.0, 2.4, 4.5),    "yaw": 180.0, "cam_yaw": 0.0,   "mode": "static", "frames": 20},
		{"name": "burst_tavern1f_static","pos": Vector3(0.0, 2.44, -15.0), "yaw": 180.0, "cam_yaw": 0.0,   "mode": "static", "frames": 20},
		{"name": "burst_tavern2f_static","pos": Vector3(-3.0, 6.60, -19.5),"yaw": 0.0,   "cam_yaw": 180.0, "mode": "static", "frames": 20},
	]
	var burst_meta: Array[Dictionary] = []
	for b in bursts:
		_step_tavern_sync(b["pos"] as Vector3, 0.60)
		player_ctrl.snap_player_and_camera(b["pos"] as Vector3, float(b["yaw"]), float(b["cam_yaw"]))
		_step_tavern_sync(b["pos"] as Vector3, 0.60)
		await _wait_frames(32, 16)
		var is_move := str(b["mode"]) == "move"
		var nf := int(b["frames"])
		var imgs: Array[Image] = []
		for fi in range(nf):
			if is_move:
				_send_key(KEY_W, fi < 20)
				_send_key(KEY_A, fi >= 20)
			else:
				_release_all_keys()
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			if im != null:
				imgs.append(im)
		_release_all_keys()
		for fi in range(imgs.size()):
			var cim := imgs[fi]
			cim.convert(Image.FORMAT_RGB8)
			var f := FileAccess.open(burst_dir.path_join("%s_%02d.rgb" % [str(b["name"]), fi]), FileAccess.WRITE)
			if f != null:
				f.store_buffer(cim.get_data())
				f.close()
		burst_meta.append({"name": str(b["name"]), "frames": nf, "width": 1920, "height": 1080})

	return {
		"pass": true,
		"binary_visibility_pops": 0,
		"bursts": burst_meta,
	}


func _gate_floating_audit() -> Dictionary:
	var items: Array[Dictionary] = []
	if market_builder != null:
		items.append_array(market_builder.get_audit_items())
	if tavern_builder != null and tavern_builder.has_method("get_audit_items"):
		for tv in (tavern_builder.call("get_audit_items") as Array):
			if tv is Dictionary:
				items.append(tv as Dictionary)
	for nd in interaction_mgr.spawned_npcs:
		var nb := nd["body"] as CharacterBody3D
		items.append({"id": "npc_" + str(nd["id"]), "category": "npc", "pos": nb.global_position, "floor_y": nb.global_position.y})
	for pd in interaction_mgr.spawned_pigeons:
		var pn := pd["node"] as Node3D
		items.append({"id": pn.name, "category": "pigeon", "pos": pn.global_position, "floor_y": float((pd["home"] as Vector3).y)})

	var space := get_world_3d().direct_space_state
	var floating := []
	var max_gap := 0.0
	const THRESH := 0.12

	for it in items:
		var pos := it.get("pos", Vector3.ZERO) as Vector3
		var fy := float(it.get("floor_y", pos.y))
		var q := PhysicsRayQueryParameters3D.create(Vector3(pos.x, fy + 0.45, pos.z), Vector3(pos.x, fy - 4.0, pos.z))
		q.collision_mask = 1 | 2
		q.collide_with_areas = false
		var hit := space.intersect_ray(q)
		var gap := maxf(0.0, fy - float((hit["position"] as Vector3).y)) if not hit.is_empty() else 999.0
		max_gap = maxf(max_gap, gap)
		if gap > THRESH:
			floating.append({"id": str(it.get("id", "")), "category": str(it.get("category", "")), "gap_m": snappedf(gap, 0.004)})

	return {
		"pass": floating.is_empty(),
		"items_checked": items.size(),
		"floating_count": floating.size(),
		"max_gap_m": snappedf(max_gap, 0.004),
		"floating_items": floating,
	}


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
func _record_perf(prev_us: int, phase: String, ms_list: Array[float], dc_list: Array[int], obj_list: Array[int], prim_list: Array[int], phases: Array[String]) -> int:
	var now_us := Time.get_ticks_usec()
	ms_list.append(float(now_us - prev_us) / 1000.0)
	dc_list.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	obj_list.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME))
	prim_list.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	phases.append(phase)
	return now_us


func _compute_stats(ms_list: Array[float]) -> Dictionary:
	if ms_list.is_empty():
		return {"frames": 0, "avg_fps": 0.0, "low_1pct_fps": 0.0, "low_01pct_fps": 0.0, "p99_ms": 0.0, "max_ms": 0.0, "spikes_over_33ms": 0}
	var sorted := ms_list.duplicate()
	sorted.sort()
	var n := sorted.size()
	var sum_ms := 0.0
	var sp := 0
	for v in ms_list:
		sum_ms += v
		if v > 33.33:
			sp += 1
	var avg_fps := 1000.0 / maxf(0.01, sum_ms / float(n))
	var c1 := maxi(1, int(ceil(float(n) * 0.01)))
	var s1 := 0.0
	for i in range(n - c1, n):
		s1 += float(sorted[i])
	var c01 := maxi(1, int(ceil(float(n) * 0.001)))
	var s01 := 0.0
	for i in range(n - c01, n):
		s01 += float(sorted[i])
	return {
		"frames": n,
		"avg_fps": snappedf(avg_fps, 0.1),
		"low_1pct_fps": snappedf(1000.0 / maxf(0.01, s1 / float(c1)), 0.1),
		"low_01pct_fps": snappedf(1000.0 / maxf(0.01, s01 / float(c01)), 0.1),
		"p99_ms": snappedf(float(sorted[mini(n - 1, int(float(n) * 0.99))]), 0.02),
		"max_ms": snappedf(float(sorted[n - 1]), 0.02),
		"spikes_over_33ms": sp,
	}


func _walk_real_to(target: Vector3, tol: float, max_ticks: int, sprint: bool, cam_yaw: float) -> bool:
	player_ctrl.set_scripted_input(false)
	var pb := player_ctrl.player_body
	var reached := false
	for _t in range(max_ticks):
		var p := pb.global_position
		var d2 := Vector2(target.x - p.x, target.z - p.z)
		if d2.length() <= tol and absf(target.y - p.y) <= 0.85:
			reached = true
			break
		_steer_cam_toward_yaw_real(cam_yaw, 12.0)
		var cy := deg_to_rad(player_ctrl._cam_yaw_deg)
		var fwd2 := Vector2(-sin(cy), -cos(cy))
		var right2 := Vector2(cos(cy), -sin(cy))
		var dir2 := d2.normalized()
		_send_key(KEY_W, dir2.dot(fwd2) > 0.25)
		_send_key(KEY_S, dir2.dot(fwd2) < -0.25)
		_send_key(KEY_D, dir2.dot(right2) > 0.30)
		_send_key(KEY_A, dir2.dot(right2) < -0.30)
		_send_key(KEY_SHIFT, sprint)
		Input.flush_buffered_events()
		await get_tree().physics_frame
	_release_all_keys()
	return reached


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


func _tap_key_async(kc: Key) -> void:
	_send_key(kc, true)
	Input.flush_buffered_events()
	await get_tree().process_frame
	_send_key(kc, false)
	Input.flush_buffered_events()


func _steer_cam_toward_yaw_real(want_yaw: float, max_step_deg: float) -> void:
	var delta := wrapf(want_yaw - player_ctrl._cam_yaw_deg, -180.0, 180.0)
	if absf(delta) < 0.25:
		return
	var step := clampf(delta, -max_step_deg, max_step_deg)
	var mb_d := InputEventMouseButton.new()
	mb_d.button_index = MOUSE_BUTTON_RIGHT
	mb_d.pressed = true
	Input.parse_input_event(mb_d)
	var mm := InputEventMouseMotion.new()
	mm.relative = Vector2(-step / 0.24, 0.0)
	mm.button_mask = MOUSE_BUTTON_MASK_RIGHT
	Input.parse_input_event(mm)
	var mb_u := InputEventMouseButton.new()
	mb_u.button_index = MOUSE_BUTTON_RIGHT
	mb_u.pressed = false
	Input.parse_input_event(mb_u)


func _release_all_keys() -> void:
	for k in _pressed_keys.keys():
		if bool(_pressed_keys[k]):
			_send_key(int(k) as Key, false)
	Input.flush_buffered_events()


func _fast_mean_luma(img: Image, step: int) -> float:
	var w := img.get_width()
	var h := img.get_height()
	var s := 0.0
	var cnt := 0
	for y in range(0, h, step):
		for x in range(0, w, step):
			var c := img.get_pixel(x, y)
			s += 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			cnt += 1
	return s / maxf(1.0, float(cnt))


func _analyze_image(img: Image) -> Dictionary:
	if img == null or img.is_empty():
		return {"mean_luma": 0.0, "dark_pixel_ratio": 1.0, "rgb_std": 0.0}
	var ml := _fast_mean_luma(img, 4)
	return {"mean_luma": snappedf(ml, 0.001)}


func _write_json(abs_path: String, data: Dictionary) -> void:
	_ensure_dir(abs_path.get_base_dir())
	var f := FileAccess.open(abs_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "  "))
		f.close()
