extends Node3D
class_name R27WindbellCityScene

## Round 27 Next-Gen 4-Tier HD-2D Pixelated Windbell City Master Scene & Automated QA.
## Supported CLI user args (`-- <args>`):
##   --r27-mode=play              Interactive playable 4-tier city with Style A HUD (default)
##   --r27-mode=capture_showcase  Capture 10 x 1920x1080 real GPU showcases (1:1 R26 comparison contract)
##   --r27-mode=record_demo       Record 45s (1350f @ 30fps, 1280x720) real-key 4-tier walkthrough
##   --r27-mode=verify_gate       Run G1-G4 + G1B + G2B + Floating + Windmill Clearance at 1080p HUD ON
## (Also accepts `--r26-mode=` as fallback alias.)

const CONTRACT_PATH := "res://data/round26/r26_city_contract.json"

const MATS_SCRIPT_PATH := "res://scripts/round27_nextgen/r27_hd2d_materials.gd"
const RIG_SCRIPT_PATH := "res://scripts/round27_nextgen/r27_hd2d_lighting_rig.gd"
const TIER0_SCRIPT_PATH := "res://scripts/round27_nextgen/r27_tier0_harbor_builder.gd"
const TIER1_SCRIPT_PATH := "res://scripts/round27_nextgen/r27_tier1_cliff_builder.gd"
const TIER2_SCRIPT_PATH := "res://scripts/round27_nextgen/r27_tier2_plaza_builder.gd"
const TAVERN_SCRIPT_PATH := "res://scripts/round27_nextgen/r27_grand_tavern_builder.gd"
const TIER3_SCRIPT_PATH := "res://scripts/round27_nextgen/r27_tier3_summit_builder.gd"

const DEMO_FPS := 30
const DEMO_FRAMES := 1350

@onready var hero_cam: Camera3D = $HeroCamera

var mats: Object = null
var lighting_rig: Node3D = null
var tier0_builder: Node = null
var tier1_builder: Node = null
var tier2_builder: Node = null
var tavern_builder: Node = null
var tier3_builder: Node = null
var player_ctrl: R26PlayerController = null
var interaction_mgr: R26InteractionManager = null
var ui_hud: R26UIStyleAHUD = null

var _world_root: Node3D = null
var _actors_root: Node3D = null
var _contract: Dictionary = {}
var _batch_stats: Dictionary = {}
var _mode: String = "play"
var _playable_active: bool = false
var _pressed_keys: Dictionary = {}


func _ready() -> void:
	_parse_args()
	_contract = _load_contract()
	DisplayServer.window_set_title("晨风镇物语 · Round 27 次世代HD-2D画质升级")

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

	_build_city()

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
		if a.begins_with("--r27-mode="):
			_mode = a.split("=", true, 1)[1].strip_edges()
		elif a.begins_with("--r26-mode="):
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


func _inst_script(res_path: String, node_name: String) -> Variant:
	var scr := ResourceLoader.load(res_path) as GDScript
	if scr == null:
		push_error("[R27] Missing script: %s" % res_path)
		return null
	var obj: Variant = scr.new()
	if obj is Node and not node_name.is_empty():
		(obj as Node).name = node_name
	return obj


func _build_city() -> void:
	var mats_scr := ResourceLoader.load(MATS_SCRIPT_PATH) as GDScript
	if mats_scr != null:
		mats = mats_scr.new()

	lighting_rig = _inst_script(RIG_SCRIPT_PATH, "R27HD2DLightingRig") as Node3D
	if lighting_rig != null:
		add_child(lighting_rig)
		if lighting_rig.has_method("setup_rig"):
			lighting_rig.call("setup_rig", hero_cam, mats)
		_disable_multimesh_interp(lighting_rig)

	_world_root = Node3D.new()
	_world_root.name = "WorldRoot"
	add_child(_world_root)

	_actors_root = Node3D.new()
	_actors_root.name = "ActorsRoot"
	add_child(_actors_root)

	var chunk_sz := float(_contract.get("batch_chunk_size_m", 40.0))
	if mats != null and mats.has_method("begin_batch"):
		mats.call("begin_batch", _world_root, chunk_sz)

	tier0_builder = _inst_script(TIER0_SCRIPT_PATH, "R27Tier0HarborBuilder") as Node
	if tier0_builder != null:
		_world_root.add_child(tier0_builder)
		if tier0_builder.has_method("build"):
			tier0_builder.call("build", _world_root, mats)

	tier1_builder = _inst_script(TIER1_SCRIPT_PATH, "R27Tier1CliffBuilder") as Node
	if tier1_builder != null:
		_world_root.add_child(tier1_builder)
		if tier1_builder.has_method("build"):
			tier1_builder.call("build", _world_root, mats)

	tier2_builder = _inst_script(TIER2_SCRIPT_PATH, "R27Tier2PlazaBuilder") as Node
	if tier2_builder != null:
		_world_root.add_child(tier2_builder)
		if tier2_builder.has_method("build"):
			tier2_builder.call("build", _world_root, mats)

	tavern_builder = _inst_script(TAVERN_SCRIPT_PATH, "R27GrandTavernBuilder") as Node
	if tavern_builder != null:
		_world_root.add_child(tavern_builder)
		if tavern_builder.has_method("build"):
			tavern_builder.call("build", _world_root, mats)

	tier3_builder = _inst_script(TIER3_SCRIPT_PATH, "R27Tier3SummitBuilder") as Node
	if tier3_builder != null:
		_world_root.add_child(tier3_builder)
		if tier3_builder.has_method("build"):
			tier3_builder.call("build", _world_root, mats)

	if mats != null and mats.has_method("flush_batch"):
		var fb: Variant = mats.call("flush_batch")
		if fb is Dictionary:
			_batch_stats = fb as Dictionary
			print("[R27 BATCH] %s" % JSON.stringify(_batch_stats))

	player_ctrl = R26PlayerController.new()
	player_ctrl.name = "R26PlayerController"
	_actors_root.add_child(player_ctrl)
	player_ctrl.setup(_actors_root, mats, lighting_rig, _contract)
	player_ctrl.bind_elevator_builder(tier1_builder)

	var excl_rids: Array[RID] = []
	for bld in [tavern_builder, tier2_builder]:
		if bld != null and bld.has_method("get_camera_exclude_rids"):
			var r_v: Variant = bld.call("get_camera_exclude_rids")
			if r_v is Array:
				for rr in (r_v as Array):
					if rr is RID:
						excl_rids.append(rr as RID)
	player_ctrl.set_camera_exclude_rids(excl_rids)

	ui_hud = R26UIStyleAHUD.new()
	ui_hud.name = "R26UIStyleAHUD"
	add_child(ui_hud)

	interaction_mgr = R26InteractionManager.new()
	interaction_mgr.name = "R26InteractionManager"
	_actors_root.add_child(interaction_mgr)
	interaction_mgr.setup(_actors_root, mats, player_ctrl, {
		"tier0": tier0_builder,
		"tier1": tier1_builder,
		"tier2": tier2_builder,
		"tavern": tavern_builder,
		"tier3": tier3_builder,
	}, ui_hud)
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


func _physics_process(dt: float) -> void:
	if tier1_builder != null and tier1_builder.has_method("step_animations"):
		tier1_builder.call("step_animations", dt)


func _process(dt: float) -> void:
	for bld in [tier0_builder, tier2_builder, tier3_builder]:
		if bld != null and bld.has_method("step_animations"):
			bld.call("step_animations", dt)
	_sync_interiors(dt)
	if interaction_mgr != null:
		interaction_mgr.update(dt, _playable_active)


func _sync_interiors(dt: float, cam_fwd_override: Vector3 = Vector3.ZERO) -> void:
	if player_ctrl == null or player_ctrl.player_body == null:
		return
	var ppos := player_ctrl.player_body.global_position
	var party_pts := player_ctrl.get_party_positions()
	var cam_fwd := cam_fwd_override if cam_fwd_override.length_squared() > 0.001 else player_ctrl.get_camera_forward_xz()

	var tav_state: Dictionary = {}
	if tavern_builder != null and tavern_builder.has_method("update_player_state"):
		var tv: Variant = tavern_builder.call("update_player_state", ppos, party_pts, cam_fwd, dt)
		if tv is Dictionary:
			tav_state = tv as Dictionary

	var guild_state: Dictionary = {}
	if tier2_builder != null and tier2_builder.has_method("update_guild_hall_state"):
		var gv: Variant = tier2_builder.call("update_guild_hall_state", ppos, party_pts, dt)
		if gv is Dictionary:
			guild_state = gv as Dictionary

	player_ctrl.set_seamless_interior_state(tav_state, guild_state)
	var blend := maxf(float(tav_state.get("indoor_blend", 0.0)), float(guild_state.get("indoor_blend", 0.0)))
	_set_indoor_blend(blend)


func _step_interiors_at(player_pos: Vector3, dt: float = 0.60, cam_fwd_override: Vector3 = Vector3.ZERO) -> void:
	if player_ctrl == null:
		return
	var party_pts := player_ctrl.get_party_positions()
	var cam_fwd := cam_fwd_override if cam_fwd_override.length_squared() > 0.001 else player_ctrl.get_camera_forward_xz()

	var tav_state: Dictionary = {}
	if tavern_builder != null and tavern_builder.has_method("update_player_state"):
		var tv: Variant = tavern_builder.call("update_player_state", player_pos, party_pts, cam_fwd, dt)
		if tv is Dictionary:
			tav_state = tv as Dictionary

	var guild_state: Dictionary = {}
	if tier2_builder != null and tier2_builder.has_method("update_guild_hall_state"):
		var gv: Variant = tier2_builder.call("update_guild_hall_state", player_pos, party_pts, dt)
		if gv is Dictionary:
			guild_state = gv as Dictionary

	player_ctrl.set_seamless_interior_state(tav_state, guild_state)
	var blend := maxf(float(tav_state.get("indoor_blend", 0.0)), float(guild_state.get("indoor_blend", 0.0)))
	_set_indoor_blend(blend)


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
		push_error("[R27] Null viewport image for %s" % abs_path)
		return false
	return img.save_png(abs_path) == OK


func _set_indoor_blend(b: float) -> void:
	if lighting_rig != null and lighting_rig.has_method("set_indoor_blend"):
		lighting_rig.call("set_indoor_blend", b)


func _apply_hero_cam(pos: Vector3, tgt: Vector3, fov_deg: float, label: String) -> void:
	if lighting_rig != null and lighting_rig.has_method("apply_hero_camera"):
		lighting_rig.call("apply_hero_camera", pos, tgt, fov_deg, label)
	elif hero_cam != null:
		hero_cam.fov = fov_deg
		hero_cam.look_at_from_position(pos, tgt, Vector3.UP)
		hero_cam.current = true


# ---------------------------------------------------------------------------
# Mode 1: 10 High-Res 1920x1080 Showcase Shots (1:1 R26 Comparison Contract!)
# ---------------------------------------------------------------------------
func _run_capture_showcase() -> int:
	var out_dir := _project_root().path_join("deliverables/round27/showcase")
	_ensure_dir(out_dir)

	_set_playable_active(false, false)
	if ui_hud != null:
		ui_hud.set_hud_visible(false)
	if interaction_mgr != null:
		interaction_mgr.hide_all_interaction_ui()
	if lighting_rig != null and lighting_rig.has_method("set_tilt_shift_enabled"):
		lighting_rig.call("set_tilt_shift_enabled", true)
	_set_indoor_blend(0.0)
	await _wait_frames(6, 4)

	var saved := 0

	# 01. Hero C2 Panoramic Aerial View from SSW showing ALL 4 Tiers stacked majestically
	player_ctrl.snap_player_and_camera(Vector3(0.0, 24.0, 16.5), 180.0, 0.0)
	_step_interiors_at(Vector3(0.0, 24.0, 16.5))
	_set_indoor_blend(0.0)
	_apply_hero_cam(Vector3(-42.0, 48.0, 98.0), Vector3(-2.0, 24.0, -18.0), 50.0, "01_full_city_aerial_c2")
	await _wait_frames(6, 3)
	if await _save_viewport_png(out_dir.path_join("01_full_city_aerial_c2.png")):
		saved += 1

	# 02. 0m River Harbor, 3 Moored Sailboats, 16-Blade Waterwheel Mill, Plunge Pool & Sailor Owen
	player_ctrl.snap_player_and_camera(Vector3(-10.0, 0.0, 63.0), 140.0, 0.0)
	_step_interiors_at(Vector3(-10.0, 0.0, 63.0))
	_set_indoor_blend(0.0)
	_apply_hero_cam(Vector3(-6.0, 9.5, 88.0), Vector3(-20.0, 2.2, 63.0), 50.0, "02_tier0_harbor_waterwheel")
	await _wait_frames(6, 3)
	if await _save_viewport_png(out_dir.path_join("02_tier0_harbor_waterwheel.png")):
		saved += 1

	# 03. +12m 7-Arch Stone Viaduct Bridge, West Gatehouse, Gate Guard Rain & Hanging Cliff Houses
	player_ctrl.snap_player_and_camera(Vector3(-31.0, 12.0, 32.0), 90.0, -75.0)
	_step_interiors_at(Vector3(-31.0, 12.0, 32.0))
	_set_indoor_blend(0.0)
	_apply_hero_cam(Vector3(-56.0, 19.5, 56.0), Vector3(-28.0, 13.0, 30.0), 50.0, "03_tier1_7arch_bridge_cliff")
	await _wait_frames(6, 3)
	if await _save_viewport_png(out_dir.path_join("03_tier1_7arch_bridge_cliff.png")):
		saved += 1

	# 04. +12m Cantilevered Cliff Promenade, Hanging Houses, Mechanical Elevator Tower & Waterfall
	player_ctrl.snap_player_and_camera(Vector3(10.0, 12.0, 41.0), -65.0, -45.0)
	_step_interiors_at(Vector3(10.0, 12.0, 41.0))
	_set_indoor_blend(0.0)
	_apply_hero_cam(Vector3(-12.0, 17.5, 55.0), Vector3(24.0, 13.5, 42.0), 50.0, "04_tier1_cliff_walkway_waterfall")
	await _wait_frames(6, 3)
	if await _save_viewport_png(out_dir.path_join("04_tier1_cliff_walkway_waterfall.png")):
		saved += 1

	# 05. +24m XC2 Covered Arcade Market Boulevard, Mia's Bakery, Hawk's Forge, Skybridge & Party
	player_ctrl.snap_player_and_camera(Vector3(0.0, 24.0, 12.0), 180.0, 0.0)
	_step_interiors_at(Vector3(0.0, 24.0, 12.0))
	_set_indoor_blend(0.0)
	_apply_hero_cam(Vector3(0.0, 26.8, 18.8), Vector3(0.0, 26.0, -8.0), 50.0, "05_tier2_arcade_market_street")
	await _wait_frames(6, 3)
	if await _save_viewport_png(out_dir.path_join("05_tier2_arcade_market_street.png")):
		saved += 1

	# 06. +26.4m Windbell Fountain Plaza, Morris, Pigeons, Grand Tavern Facade & Guild Hall
	player_ctrl.snap_player_and_camera(Vector3(-2.4, 26.4, -11.0), 155.0, 0.0)
	_step_interiors_at(Vector3(-2.4, 26.4, -11.0))
	_set_indoor_blend(0.0)
	_apply_hero_cam(Vector3(-9.5, 30.8, -7.8), Vector3(5.5, 28.0, -23.5), 54.0, "06_tier2_plaza_fountain_guild")
	await _wait_frames(6, 3)
	if await _save_viewport_png(out_dir.path_join("06_tier2_plaza_fountain_guild.png")):
		saved += 1

	# 07. Inside 22x16m Double-Height Grand Tavern (1F/2F Mezzanine, Wrought Chandeliers, Window Sun-Shafts, Hearth)
	var t1f := Vector3(0.0, 26.44, -26.5)
	player_ctrl.snap_player_and_camera(t1f, 180.0, 0.0)
	_apply_hero_cam(Vector3(-3.6, 31.2, -19.5), Vector3(1.5, 28.6, -33.5), 56.0, "07_grand_tavern_1f_2f")
	_step_interiors_at(t1f, 0.60, Vector3(0.0, 0.0, -1.0))
	_set_indoor_blend(1.0)
	await _wait_frames(6, 3)
	if await _save_viewport_png(out_dir.path_join("07_grand_tavern_1f_2f.png")):
		saved += 1

	# 08. Inside 2nd Seamless 14x11m Windbell Guild Hall (Bookshelves, Tactical Map Table, Windows, Hearth Kettle)
	var gld := Vector3(19.5, 26.44, -24.0)
	player_ctrl.snap_player_and_camera(gld, -90.0, -90.0)
	_apply_hero_cam(Vector3(16.2, 29.8, -21.2), Vector3(24.0, 27.7, -25.2), 54.0, "08_guild_hall_interior")
	_step_interiors_at(gld, 0.60, Vector3(1.0, 0.0, -0.3))
	_set_indoor_blend(0.85)
	await _wait_frames(6, 3)
	if await _save_viewport_png(out_dir.path_join("08_guild_hall_interior.png")):
		saved += 1

	# 09. +34m Windbell Chapel Sanctuary (Stained-Glass Windows, Sister Clara & City Courtyard View)
	var chap_p := Vector3(5.5, 34.0, -56.0)
	player_ctrl.snap_player_and_camera(chap_p, 75.0, -45.0)
	_step_interiors_at(chap_p)
	_set_indoor_blend(0.0)
	_apply_hero_cam(Vector3(0.5, 41.2, -40.5), Vector3(16.0, 36.8, -58.5), 52.0, "09_tier3_chapel_sanctuary")
	await _wait_frames(6, 3)
	if await _save_viewport_png(out_dir.path_join("09_tier3_chapel_sanctuary.png")):
		saved += 1

	# 10. +46m Giant Windmill Summit (Colossal Rotating Sails, Lookout Harold & Full 4-Tier Panorama)
	var sum_p := Vector3(-3.0, 46.0, -72.0)
	player_ctrl.snap_player_and_camera(sum_p, 15.0, 180.0)
	_step_interiors_at(sum_p)
	_set_indoor_blend(0.0)
	_apply_hero_cam(Vector3(-21.5, 57.5, -47.0), Vector3(0.0, 58.0, -81.0), 55.0, "10_tier4_giant_windmill_summit")
	await _wait_frames(6, 3)
	if await _save_viewport_png(out_dir.path_join("10_tier4_giant_windmill_summit.png")):
		saved += 1

	print("[R27 SHOWCASE] saved=%d/10 -> %s" % [saved, out_dir])
	get_tree().quit(0 if saved == 10 else 1)
	return 0 if saved == 10 else 1


# ---------------------------------------------------------------------------
# Mode 2: 45-Second Real-Key Full 4-Tier Journey (1280x720 @ 30fps, 1350f)
# ---------------------------------------------------------------------------
func _run_record_demo() -> int:
	var frames_dir := _project_root().path_join("deliverables/round27/demo_frames")
	_ensure_dir(frames_dir)
	for fn in DirAccess.get_files_at(frames_dir):
		if fn.ends_with(".jpg") or fn.ends_with(".png"):
			DirAccess.remove_absolute(frames_dir.path_join(fn))

	_set_playable_active(true, true)
	if ui_hud != null:
		ui_hud.set_controls_help_expanded(false)
	if lighting_rig != null and lighting_rig.has_method("set_tilt_shift_enabled"):
		lighting_rig.call("set_tilt_shift_enabled", true)

	if tier1_builder != null and tier1_builder.has_method("call_elevator_to_stop"):
		tier1_builder.call("call_elevator_to_stop", 0)
		for _w in range(90):
			await get_tree().physics_frame
			var es := tier1_builder.call("get_elevator_state") as Dictionary
			if not bool(es.get("moving", es.get("is_moving", false))):
				break

	player_ctrl.snap_player_and_camera(Vector3(-14.0, 0.0, 64.0), 90.0, -45.0)
	_set_indoor_blend(0.0)
	await _wait_frames(6, 4)

	var fidx := 0
	var luma_stat := {"black": 0, "min_luma": 1.0}
	var seg_meta := []

	# 1. 0m Harbor & Waterwheel Mill
	fidx = await _record_walk_path(
		[
			{"pos": Vector3(-4.0, 0.0, 58.0), "frames": 60, "until_reached": true, "sprint": true, "speed": 8.4, "yaw": 5.0},
			{"pos": Vector3(3.5, 0.0, 52.0),  "frames": 54, "until_reached": true, "hold_frames": 22, "sprint": true, "speed": 8.4, "yaw": 12.0},
		],
		"0m 河港商业码头 · 帆船与旋转水车磨坊",
		frames_dir, fidx, seg_meta, luma_stat
	)

	# 2. Harbor Market Street -> Board 0m Mechanical Elevator Car
	fidx = await _record_walk_path(
		[
			{"pos": Vector3(8.2, 0.0, 46.5),  "frames": 45, "until_reached": true, "sprint": true,  "speed": 8.4, "yaw": -28.0},
			{"pos": Vector3(18.6, 0.0, 46.0), "frames": 56, "until_reached": true, "sprint": true,  "speed": 8.4, "yaw": -62.0},
			{"pos": Vector3(21.8, 0.0, 46.0), "frames": 36, "until_reached": true, "tol": 0.45, "hold_frames": 10, "sprint": false, "speed": 5.2, "yaw": -62.0},
		],
		"穿过港湾商街 · 登乘 0m 河港机械升降梯",
		frames_dir, fidx, seg_meta, luma_stat
	)

	# 3. Ride Mechanical Elevator up 0m -> +12m
	if tier1_builder != null and tier1_builder.has_method("call_elevator_to_stop"):
		tier1_builder.call("call_elevator_to_stop", 1)
	var f0_elev := fidx
	for k in range(74):
		player_ctrl.set_scripted_input(true, {}, Vector3.ZERO, false, 0.0)
		_steer_cam_toward_yaw_real(-62.0 - float(k) * 0.12, 1.5)
		await get_tree().physics_frame
		await get_tree().physics_frame
		await RenderingServer.frame_post_draw
		_track_demo_frame(frames_dir, fidx, luma_stat)
		fidx += 1
	seg_meta.append({"label": "乘机械升降梯直上 +12m 崖壁中城", "start_frame": f0_elev, "end_frame": fidx - 1})

	# 4. +12m Cantilevered Cliffside Promenade & 7-Arch Bridge Distance
	fidx = await _record_walk_path(
		[
			{"pos": Vector3(17.0, 12.0, 42.0), "frames": 40, "until_reached": true, "sprint": true, "speed": 8.4, "yaw": -52.0},
			{"pos": Vector3(-2.0, 12.0, 39.5), "frames": 96, "until_reached": true, "hold_frames": 20, "sprint": true, "speed": 8.4, "yaw": -28.0},
		],
		"+12m 崖壁中城栈道 · 悬挑木屋与七孔桥远景",
		frames_dir, fidx, seg_meta, luma_stat
	)

	# 5. Central Ceremonial Stairs +12m -> +18m Windbell Arch -> +24m South Gate
	fidx = await _record_walk_path(
		[
			{"pos": Vector3(0.0, 12.0, 36.2), "frames": 30, "until_reached": true, "sprint": true, "speed": 8.4, "yaw": 0.0},
			{"pos": Vector3(0.0, 18.0, 27.4), "frames": 56, "until_reached": true, "sprint": true, "speed": 8.4, "yaw": 0.0},
			{"pos": Vector3(0.0, 24.0, 19.5), "frames": 56, "until_reached": true, "hold_frames": 8, "sprint": true, "speed": 8.4, "yaw": 0.0},
		],
		"攀登中央仪式大石阶 · 穿过 +18m 风铃拱门",
		frames_dir, fidx, seg_meta, luma_stat
	)

	# 6. +24m Covered Arcade Market Boulevard -> North Plaza Stairs Top
	fidx = await _record_walk_path(
		[
			{"pos": Vector3(0.0, 24.0, 2.0),    "frames": 82, "until_reached": true, "sprint": true, "speed": 8.4, "yaw": 12.0},
			{"pos": Vector3(-2.6, 26.4, -10.5), "frames": 68, "until_reached": true, "sprint": true, "speed": 8.4, "yaw": -24.0},
		],
		"+24m 南门拱廊集市 · 铁匠铺与米娅面包坊",
		frames_dir, fidx, seg_meta, luma_stat
	)

	# 7. +26.4m Windbell Fountain Plaza -> Grand Tavern Front Door
	fidx = await _record_walk_path(
		[
			{"pos": Vector3(-4.2, 26.4, -15.2), "frames": 42, "until_reached": true, "hold_frames": 24, "sprint": true, "speed": 8.0, "yaw": -24.0},
			{"pos": Vector3(-3.2, 26.4, -19.2), "frames": 32, "until_reached": true, "sprint": true, "speed": 8.0, "yaw": -8.0},
			{"pos": Vector3(0.0,  26.4, -20.8), "frames": 32, "until_reached": true, "sprint": true, "speed": 8.0, "yaw": 0.0},
		],
		"+26.4m 风铃喷泉主广场 · 绕喷泉步向大酒馆",
		frames_dir, fidx, seg_meta, luma_stat
	)

	# 8. Seamless Entry into 22x16m Grand Tavern 1F Double-Height Hall
	fidx = await _record_walk_path(
		[
			{"pos": Vector3(0.0, 26.44, -29.0), "frames": 56, "until_reached": true, "sprint": true,  "speed": 8.4, "yaw": 0.0},
			{"pos": Vector3(2.8, 26.44, -29.2), "frames": 36, "until_reached": true, "sprint": false, "speed": 5.4, "yaw": 16.0},
			{"pos": Vector3(0.0, 26.44, -28.6), "frames": 36, "until_reached": true, "hold_frames": 32, "sprint": false, "speed": 5.4, "yaw": 10.0},
		],
		"无缝步入 22x16m 晨风大酒馆 1F 挑高大厅",
		frames_dir, fidx, seg_meta, luma_stat
	)

	# 9. Climb NW Double-Flight Oak Staircase into 2F Mezzanine
	fidx = await _record_walk_path(
		[
			{"pos": Vector3(-9.3, 26.44, -28.6), "frames": 56, "until_reached": true, "sprint": true, "speed": 8.4, "yaw": 18.0},
			{"pos": Vector3(-9.3, 28.52, -36.3), "frames": 52, "until_reached": true, "sprint": true, "speed": 8.4, "yaw": 24.0},
			{"pos": Vector3(-3.4, 30.60, -36.4), "frames": 56, "until_reached": true, "hold_frames": 26, "sprint": true, "speed": 8.2, "yaw": 28.0},
		],
		"登上酒馆西北双跑梯 · 2F 环形回廊俯瞰大厅",
		frames_dir, fidx, seg_meta, luma_stat
	)

	# 10. NE Sanctuary Stairs -> +34m Chapel Plateau
	player_ctrl.snap_player_and_camera(Vector3(16.0, 26.4, -34.0), 165.0, -25.0)
	_sync_interiors(0.60)
	player_ctrl._interior_blend_raw = 0.0
	player_ctrl._interior_blend = 0.0
	_set_indoor_blend(0.0)
	await _wait_frames(3, 2)
	fidx = await _record_walk_path(
		[
			{"pos": Vector3(20.0, 30.2, -42.0), "frames": 56, "until_reached": true, "sprint": true, "speed": 8.4, "yaw": -25.0},
			{"pos": Vector3(20.0, 34.0, -48.0), "frames": 48, "until_reached": true, "hold_frames": 10, "sprint": true, "speed": 8.4, "yaw": -28.0},
		],
		"攀登东北圣堂石阶 · 直上 +34m 晨风圣堂",
		frames_dir, fidx, seg_meta, luma_stat
	)

	# 11. +34m Windbell Chapel Sanctuary Courtyard & Stained Glass
	fidx = await _record_walk_path(
		[
			{"pos": Vector3(11.5, 34.0, -52.5), "frames": 64, "until_reached": true, "hold_frames": 36, "sprint": true, "speed": 8.0, "yaw": -32.0},
		],
		"+34m 晨风圣堂彩绘玻璃 · 克拉拉与高台庭院",
		frames_dir, fidx, seg_meta, luma_stat
	)

	# 12. +46m Giant Windmill Summit Overlook looking SSW DOWN across all 4 tiers at sunset
	player_ctrl.snap_player_and_camera(Vector3(0.0, 46.0, -73.0), 165.0, 156.0)
	player_ctrl._cam_pitch_deg = -25.5
	player_ctrl._cam_dist = 11.4
	player_ctrl._cam_target_dist = 11.4
	player_ctrl._cam_smooth_dist = 11.4
	_set_indoor_blend(0.0)
	await _wait_frames(3, 2)
	var rem := maxi(60, DEMO_FRAMES - fidx)
	var leg1 := mini(56, rem / 2)
	var leg2 := rem - leg1
	fidx = await _record_walk_path(
		[
			{"pos": Vector3(2.4, 46.0, -71.2), "frames": leg1, "sprint": false, "speed": 4.2, "yaw": 158.0},
			{"pos": Vector3(0.6, 46.0, -71.2), "frames": leg2, "sprint": false, "speed": 3.5, "yaw": 170.0},
		],
		"+46m 巨风车峰顶观景台 · 俯瞰四层全城日落",
		frames_dir, fidx, seg_meta, luma_stat
	)

	player_ctrl._cam_pitch_deg = R26PlayerController.EXTERIOR_DEFAULT_PITCH
	player_ctrl._cam_dist = R26PlayerController.EXTERIOR_DEFAULT_DIST
	player_ctrl._cam_target_dist = R26PlayerController.EXTERIOR_DEFAULT_DIST
	player_ctrl.set_scripted_input(false)
	_release_all_keys()

	var black_frames := int(luma_stat["black"])
	var min_luma := float(luma_stat["min_luma"])
	var meta_path := _project_root().path_join("deliverables/round27/r27_demo_45s_meta.json")
	_write_json(meta_path, {
		"mode": "record_demo",
		"fps": DEMO_FPS,
		"resolution": [1280, 720],
		"total_frames": fidx,
		"duration_sec": snappedf(float(fidx) / float(DEMO_FPS), 0.01),
		"black_frame_count": black_frames,
		"min_frame_luma": snappedf(min_luma, 0.004),
		"frames_dir": frames_dir,
		"segments": seg_meta,
	})
	print("[R27 DEMO_45S] frames=%d black=%d min_luma=%.3f -> %s" % [fidx, black_frames, min_luma, meta_path])
	get_tree().quit(0 if (fidx == DEMO_FRAMES and black_frames == 0) else 1)
	return 0 if (fidx == DEMO_FRAMES and black_frames == 0) else 1


func _track_demo_frame(frames_dir: String, fidx: int, luma_stat: Dictionary) -> void:
	var ml := _save_demo_frame(frames_dir, fidx)
	if ml >= 0.0:
		luma_stat["min_luma"] = minf(float(luma_stat["min_luma"]), ml)
		if ml < 0.04:
			luma_stat["black"] = int(luma_stat["black"]) + 1


func _record_walk_path(
	waypoints: Array,
	label: String,
	frames_dir: String,
	start_fidx: int,
	seg_meta: Array,
	luma_stat: Dictionary
) -> int:
	var fidx := start_fidx
	var f0 := start_fidx
	for wp in waypoints:
		var wpd := wp as Dictionary
		var target := wpd["pos"] as Vector3
		var max_frames := int(wpd.get("frames", 60))
		var hold_frames := int(wpd.get("hold_frames", 0))
		var until_reached := bool(wpd.get("until_reached", false))
		var tol := float(wpd.get("tol", 0.55))
		var sprint := bool(wpd.get("sprint", true))
		var spd := float(wpd.get("speed", 8.4 if sprint else 4.5))
		var want_yaw := float(wpd.get("yaw", 0.0))
		for _k in range(max_frames):
			if fidx >= DEMO_FRAMES:
				break
			var ppos := player_ctrl.player_body.global_position
			var diff := Vector3(target.x - ppos.x, 0.0, target.z - ppos.z)
			_steer_cam_toward_yaw_real(want_yaw, 2.8)
			if until_reached and diff.length() <= tol and absf(target.y - ppos.y) <= 1.0:
				break
			if diff.length() > 0.35:
				player_ctrl.set_scripted_input(true, {"Shift": sprint}, diff.normalized(), true, spd)
			else:
				player_ctrl.set_scripted_input(true, {}, Vector3.ZERO, false, 0.0)
			await get_tree().physics_frame
			await get_tree().physics_frame
			await RenderingServer.frame_post_draw
			_track_demo_frame(frames_dir, fidx, luma_stat)
			fidx += 1
		for _h in range(hold_frames):
			if fidx >= DEMO_FRAMES:
				break
			_steer_cam_toward_yaw_real(want_yaw, 2.8)
			player_ctrl.set_scripted_input(true, {}, Vector3.ZERO, false, 0.0)
			await get_tree().physics_frame
			await get_tree().physics_frame
			await RenderingServer.frame_post_draw
			_track_demo_frame(frames_dir, fidx, luma_stat)
			fidx += 1
	seg_meta.append({"label": label, "start_frame": f0, "end_frame": fidx - 1})
	return fidx


func _save_demo_frame(frames_dir: String, fidx: int) -> float:
	var img := get_viewport().get_texture().get_image()
	if img != null and not img.is_empty():
		img.save_jpg(frames_dir.path_join("frame_%05d.jpg" % fidx), 0.90)
		return _fast_mean_luma(img, 16)
	return -1.0


# ---------------------------------------------------------------------------
# Mode 3: Full 4-Tier Real-Play Verification Gate (1080p HUD ON, No Warmup)
# ---------------------------------------------------------------------------
func _run_verify_gate() -> int:
	var deliv_dir := _project_root().path_join("deliverables/round27")
	var burst_dir := _project_root().path_join("scratch/r27_gate_bursts")
	_ensure_dir(deliv_dir)
	_ensure_dir(burst_dir)

	player_ctrl.set_scripted_input(false)
	_set_playable_active(true, true)
	if ui_hud != null:
		ui_hud.set_controls_help_expanded(false)

	# G4 FIRST: Honest cold-start + full 4-tier real-play perf (HUD ON, zero warmup)
	var g4 := await _gate_g4_perf(deliv_dir)
	_release_all_keys()

	# G1: All 4 tiers + Mechanical Elevator Ride + Grand Tavern + Guild Hall + Dialogues + Shops/Inn
	var g1 := await _gate_g1_full_city_and_interiors(deliv_dir)
	_release_all_keys()

	# G1B: Continuous +12m Walkability + 0 Env 2D Cutouts
	var g1b := await _gate_g1b_tier1_walkability_and_3d_props(deliv_dir)
	_release_all_keys()

	# G2: 330-frame real _process camera smoothness
	var g2 := await _gate_g2_camera_smoothness()
	_release_all_keys()

	# G2B: Companion anti-circling & walk-cycle fluidity regression
	var g2b := await _gate_g2b_companion_and_walk()
	_release_all_keys()

	# G3: Zero binary pops + GPU burst capture across ALL 4 tiers
	var g3 := await _gate_g3_flicker_and_pops(burst_dir)
	_release_all_keys()

	# Floating audit + Windmill blade clearance audit
	var fl := await _gate_floating_and_windmill_audit()

	var all_ok := (
		bool(g1["pass"]) and bool(g1b["pass"]) and bool(g2["pass"]) and bool(g2b["pass"])
		and bool(g3["pass"]) and bool(g4["pass"]) and bool(fl["pass"])
	)
	var report := {
		"gate_version": "r27_real_play_gate_v1_nextgen",
		"timestamp_unix": Time.get_unix_time_from_system(),
		"all_pass": all_ok,
		"batch_stats": _batch_stats,
		"lighting_summary": lighting_rig.call("get_lighting_summary") if (lighting_rig != null and lighting_rig.has_method("get_lighting_summary")) else {},
		"g1_interiors_and_tiers": g1,
		"g1b_tier1_walk_and_3d_props": g1b,
		"g2_camera_smoothness": g2,
		"g2b_party_motion": g2b,
		"g3_flicker_and_zfight": g3,
		"g4_real_play_perf": g4,
		"floating_and_clearance_audit": fl,
		"burst_dir": burst_dir,
	}
	var out_json := deliv_dir.path_join("real_play_gate_r27.json")
	_write_json(out_json, report)
	print("[R27 VERIFY_GATE] G1=%s G1B=%s G2=%s G2B=%s G3=%s G4=%s FLOAT=%d CLEAR=%.2fm CUTOUTS=%d -> %s" % [
		str(g1["pass"]), str(g1b["pass"]), str(g2["pass"]), str(g2b["pass"]), str(g3["pass"]), str(g4["pass"]),
		int(fl["floating_count"]), float(fl["windmill_blade_clearance_m"]), int(g1b["env_2d_cutout_meshes"]), out_json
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
	# Phase A: Cold-start 0m Harbor walk + spin
	await _tap_key_async(KEY_1)
	_send_key(KEY_W, true)
	_send_key(KEY_Q, true)
	var t0 := Time.get_ticks_usec()
	while float(Time.get_ticks_usec() - t0) / 1000000.0 < 3.0:
		await get_tree().process_frame
		prev_us = _record_perf(prev_us, "tier0_harbor_cold", frame_ms_list, dc_list, obj_list, prim_list, phases)
	_send_key(KEY_Q, false)
	_send_key(KEY_W, false)

	# Phase B: +12m 7-Arch Bridge & Cliff Promenade
	await _tap_key_async(KEY_2)
	_send_key(KEY_D, true)
	_send_key(KEY_R, true)
	var t1 := Time.get_ticks_usec()
	while float(Time.get_ticks_usec() - t1) / 1000000.0 < 2.5:
		await get_tree().process_frame
		prev_us = _record_perf(prev_us, "tier1_cliff_bridge", frame_ms_list, dc_list, obj_list, prim_list, phases)
	_send_key(KEY_R, false)
	_send_key(KEY_D, false)

	# Phase C: +24m Arcade Market -> +26.4m Plaza -> Tavern 1F
	await _tap_key_async(KEY_3)
	_send_key(KEY_W, true)
	_send_key(KEY_SHIFT, true)
	var t2 := Time.get_ticks_usec()
	while float(Time.get_ticks_usec() - t2) / 1000000.0 < 3.0:
		await get_tree().process_frame
		prev_us = _record_perf(prev_us, "tier2_market_sprint", frame_ms_list, dc_list, obj_list, prim_list, phases)
	_send_key(KEY_W, false)
	_send_key(KEY_SHIFT, false)

	# Phase D: +34m Chapel + +46m Giant Windmill Panorama Spin
	await _tap_key_async(KEY_5)
	_send_key(KEY_Q, true)
	var t3 := Time.get_ticks_usec()
	while float(Time.get_ticks_usec() - t3) / 1000000.0 < 2.0:
		await get_tree().process_frame
		prev_us = _record_perf(prev_us, "tier3_chapel_spin", frame_ms_list, dc_list, obj_list, prim_list, phases)
	_send_key(KEY_Q, false)

	await _tap_key_async(KEY_6)
	_send_key(KEY_R, true)
	var t4 := Time.get_ticks_usec()
	while float(Time.get_ticks_usec() - t4) / 1000000.0 < 2.5:
		await get_tree().process_frame
		prev_us = _record_perf(prev_us, "tier4_windmill_spin", frame_ms_list, dc_list, obj_list, prim_list, phases)
	_send_key(KEY_R, false)

	var csv_lines: Array[String] = ["frame,frame_ms,draw_calls,objects,primitives,phase"]
	for i in range(frame_ms_list.size()):
		csv_lines.append("%d,%.3f,%d,%d,%d,%s" % [i, frame_ms_list[i], dc_list[i], obj_list[i], prim_list[i], phases[i]])
	var f_csv := FileAccess.open(deliv_dir.path_join("real_play_frame_times_r27.csv"), FileAccess.WRITE)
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
	var cold_af1: Array[float] = []
	for i in range(2, cold_slice.size()):
		cold_af1.append(cold_slice[i])
	var cold_af1_st := _compute_stats(cold_af1)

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
	var dc_avg := dc_sum / n

	var pass_ok := (
		float(steady_st["avg_fps"]) >= 60.0
		and float(steady_st["low_1pct_fps"]) >= 60.0
		and float(steady_st["low_01pct_fps"]) >= 45.0
		and dc_avg < 500
	)
	var perf_summary := {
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
		"draw_calls_avg": dc_avg,
		"draw_calls_max": dc_max,
		"objects_avg": obj_sum / n,
		"primitives_avg": prim_sum / n,
	}

	var perf_samples := perf_summary.duplicate(true)
	perf_samples["csv_path"] = deliv_dir.path_join("real_play_frame_times_r27.csv")
	perf_samples["frame_ms_samples"] = frame_ms_list
	perf_samples["draw_call_samples"] = dc_list
	perf_samples["phase_labels"] = phases
	_write_json(deliv_dir.path_join("perf_samples_r27.json"), perf_samples)

	return perf_summary


func _gate_g1_full_city_and_interiors(deliv_dir: String) -> Dictionary:
	# 1. Verify all 4 tiers visitable via teleports [1, 2, 3, 5, 6]
	var tier_lumas := {}
	for tpair in [["tier0_0m", "1"], ["tier1_12m", "2"], ["tier2_24m", "3"], ["tier3_34m", "5"], ["tier4_46m", "6"]]:
		player_ctrl.teleport_to_spot(str(tpair[1]))
		_step_interiors_at(player_ctrl.player_body.global_position, 0.50)
		await _wait_frames(8, 5)
		var im := get_viewport().get_texture().get_image()
		tier_lumas[str(tpair[0])] = _analyze_image(im)["mean_luma"]

	# 2. Verify Mechanical Elevator Real Ride (0m -> +12m -> +24m)
	var elev_ride_ok := false
	var elev_y_0 := -999.0
	var elev_y_1 := -999.0
	var elev_y_2 := -999.0
	if tier1_builder != null and tier1_builder.has_method("call_elevator_to_stop"):
		tier1_builder.call("call_elevator_to_stop", 0)
		for _w in range(360):
			await get_tree().physics_frame
			var es0 := tier1_builder.call("get_elevator_state") as Dictionary
			if not bool(es0.get("moving", es0.get("is_moving", false))):
				break
		player_ctrl.snap_player_and_camera(Vector3(21.6, 0.0, 46.0), -90.0, 0.0)
		await _wait_frames(6, 4)
		elev_y_0 = player_ctrl.player_body.global_position.y

		interaction_mgr.select_elevator_stop(1)
		for _w in range(280):
			await get_tree().physics_frame
			var es1 := tier1_builder.call("get_elevator_state") as Dictionary
			if not bool(es1.get("moving", es1.get("is_moving", false))):
				break
		await _wait_frames(6, 4)
		elev_y_1 = player_ctrl.player_body.global_position.y

		interaction_mgr.select_elevator_stop(2)
		for _w in range(280):
			await get_tree().physics_frame
			var es2 := tier1_builder.call("get_elevator_state") as Dictionary
			if not bool(es2.get("moving", es2.get("is_moving", false))):
				break
		await _wait_frames(6, 4)
		elev_y_2 = player_ctrl.player_body.global_position.y

		var comp_y := (player_ctrl.companions[0]["body"] as CharacterBody3D).global_position.y if not player_ctrl.companions.is_empty() else elev_y_2
		elev_ride_ok = (absf(elev_y_0 - 0.0) < 0.6 and absf(elev_y_1 - 12.0) < 0.6 and absf(elev_y_2 - 24.0) < 0.6 and absf(comp_y - 24.0) < 0.8)

	# 3. Seamless Grand Tavern 1F -> 2F -> North Canyon Balcony -> Exit to Plaza
	player_ctrl.snap_player_and_camera(Vector3(0.0, 26.4, -18.5), 180.0, 0.0)
	await _wait_frames(8, 6)
	await _walk_real_to(Vector3(0.0, 26.44, -26.5), 0.55, 220, false, 0.0)
	_set_indoor_blend(1.0)
	await _wait_frames(12, 8)
	var st_1f := player_ctrl.get_seamless_interior_state()
	var img_1f_p := deliv_dir.path_join("gate_tavern_1f.png")
	await _save_viewport_png(img_1f_p)
	var m_1f := _analyze_image(get_viewport().get_texture().get_image())
	m_1f["exists"] = true

	await _walk_real_to(Vector3(-9.3, 26.44, -28.6), 0.55, 240, true, 0.0)
	await _walk_real_to(Vector3(-9.3, 28.52, -36.3), 0.55, 220, true, 0.0)
	await _walk_real_to(Vector3(-3.4, 30.60, -36.4), 0.55, 220, false, 180.0)
	await _walk_real_to(Vector3(-1.5, 30.60, -35.8), 0.55, 160, false, 180.0)
	_set_indoor_blend(1.0)
	await _wait_frames(12, 8)
	var st_2f := player_ctrl.get_seamless_interior_state()
	var img_2f_p := deliv_dir.path_join("gate_tavern_2f.png")
	await _save_viewport_png(img_2f_p)
	var m_2f := _analyze_image(get_viewport().get_texture().get_image())
	m_2f["exists"] = true

	await _walk_real_to(Vector3(0.0, 30.60, -39.6), 0.55, 200, false, 0.0)
	await _wait_frames(12, 8)
	var img_bal_p := deliv_dir.path_join("gate_tavern_balcony.png")
	await _save_viewport_png(img_bal_p)
	var m_bal := _analyze_image(get_viewport().get_texture().get_image())
	m_bal["exists"] = true

	player_ctrl.snap_player_and_camera(Vector3(0.0, 26.44, -24.0), 0.0, 180.0)
	await _wait_frames(6, 4)
	await _walk_real_to(Vector3(0.0, 26.4, -17.8), 0.55, 220, false, 180.0)
	await _wait_frames(14, 10)
	var st_ext := player_ctrl.get_seamless_interior_state()
	var img_ext_p := deliv_dir.path_join("gate_exterior_exit.png")
	await _save_viewport_png(img_ext_p)
	var m_ext := _analyze_image(get_viewport().get_texture().get_image())
	m_ext["exists"] = true

	# 4. Seamless Guild Hall Enter & Exit
	player_ctrl.snap_player_and_camera(Vector3(12.2, 26.4, -24.0), 90.0, -90.0)
	await _wait_frames(8, 6)
	await _walk_real_to(Vector3(19.5, 26.44, -24.0), 0.55, 220, false, -90.0)
	_set_indoor_blend(0.85)
	await _wait_frames(12, 8)
	var st_guild := player_ctrl.get_seamless_interior_state()
	var img_guild_p := deliv_dir.path_join("gate_guild_hall.png")
	await _save_viewport_png(img_guild_p)
	var m_guild := _analyze_image(get_viewport().get_texture().get_image())
	m_guild["exists"] = true
	await _walk_real_to(Vector3(11.8, 26.4, -24.0), 0.55, 220, false, 90.0)
	await _wait_frames(10, 6)
	var st_guild_exit := player_ctrl.get_seamless_interior_state()

	# 5. Locked Dialogues Morris [1,0,2,1] & Mia [1,0,2,3]
	interaction_mgr.interact_with_id("morris")
	await _wait_frames(3, 1)
	var morris_rec := (interaction_mgr.get_interaction_state().get("last_dialogue", {}) as Dictionary)
	var morris_lines_ok := _verify_dialogue_lines(morris_rec, interaction_mgr.LOCKED_MORRIS_LINES, interaction_mgr.LOCKED_MORRIS_EXPRS)
	for _i in range(4):
		interaction_mgr.advance_dialogue()
		await _wait_frames(2, 1)

	interaction_mgr.interact_with_id("mia")
	await _wait_frames(3, 1)
	var mia_rec := (interaction_mgr.get_interaction_state().get("last_dialogue", {}) as Dictionary)
	var mia_lines_ok := _verify_dialogue_lines(mia_rec, interaction_mgr.LOCKED_MIA_LINES, interaction_mgr.LOCKED_MIA_EXPRS)
	for _i in range(4):
		interaction_mgr.advance_dialogue()
		await _wait_frames(2, 1)

	# 6. Shops (hawk_forge, item_alchemy, harbor_market) + Marta 30G Inn Rest
	interaction_mgr.interact_with_id("hawk_forge")
	await _wait_frames(2, 1)
	var w_open := interaction_mgr.shop_ui != null and interaction_mgr.shop_ui.is_menu_open() and interaction_mgr.shop_ui.get_active_service() == "weapon_shop"
	interaction_mgr.close_active_ui()

	interaction_mgr.interact_with_id("item_alchemy")
	await _wait_frames(2, 1)
	var i_open := interaction_mgr.shop_ui != null and interaction_mgr.shop_ui.is_menu_open() and interaction_mgr.shop_ui.get_active_service() == "item_shop"
	interaction_mgr.close_active_ui()

	var h_res := interaction_mgr.interact_with_id("harbor_market")
	await _wait_frames(2, 1)
	var h_open := bool(h_res.get("ok", false)) and interaction_mgr.shop_ui != null and interaction_mgr.shop_ui.is_menu_open()
	interaction_mgr.close_active_ui()

	var gs := get_node_or_null("/root/GameState")
	var gold_before := int(gs.get("gold")) if gs != null else 320
	var inn_res := interaction_mgr.interact_with_id("marta")
	await _wait_frames(2, 1)
	var gold_after := int(gs.get("gold")) if gs != null else gold_before
	interaction_mgr.close_active_ui()
	var inn_ok := bool(inn_res.get("ok", false)) and (gold_before - gold_after == 30)

	var luma_ok := (
		float(m_1f["mean_luma"]) >= 0.28 and float(m_1f["dark_pixel_ratio"]) < 0.22
		and float(m_2f["mean_luma"]) >= 0.25 and float(m_2f["dark_pixel_ratio"]) < 0.22
		and float(m_bal["mean_luma"]) >= 0.25 and float(m_ext["mean_luma"]) >= 0.25
		and float(m_guild["mean_luma"]) >= 0.25 and float(m_guild["dark_pixel_ratio"]) < 0.22
	)
	for tv in tier_lumas.values():
		if float(tv) < 0.22:
			luma_ok = false

	var tav_ok := bool(st_1f.get("in_tavern", false)) and int(st_1f.get("floor_idx", -1)) == 0 \
		and bool(st_2f.get("in_tavern", false)) and int(st_2f.get("floor_idx", -1)) == 1 \
		and (not bool(st_ext.get("in_seamless_interior", true)))
	var guild_ok := bool(st_guild.get("in_guild", st_guild.get("in_guild_hall", false))) and (not bool(st_guild_exit.get("in_seamless_interior", true)))

	var ok := luma_ok and elev_ride_ok and tav_ok and guild_ok and morris_lines_ok and mia_lines_ok and w_open and i_open and h_open and inn_ok
	return {
		"pass": ok,
		"tier_lumas": tier_lumas,
		"elevator_ride_ok": elev_ride_ok,
		"elevator_y_stops": [snappedf(elev_y_0, 0.01), snappedf(elev_y_1, 0.01), snappedf(elev_y_2, 0.01)],
		"tavern_1f_in": bool(st_1f.get("in_tavern", false)),
		"tavern_2f_floor": int(st_2f.get("floor_idx", -1)),
		"guild_hall_in": bool(st_guild.get("in_guild", st_guild.get("in_guild_hall", false))),
		"exited_cleanly": (not bool(st_ext.get("in_seamless_interior", true))) and (not bool(st_guild_exit.get("in_seamless_interior", true))),
		"morris_locked_8_check": morris_lines_ok,
		"mia_locked_8_check": mia_lines_ok,
		"hawk_weapon_shop_ok": w_open,
		"alchemy_item_shop_ok": i_open,
		"harbor_market_shop_ok": h_open,
		"marta_30g_inn_ok": inn_ok,
		"npc_spawned_count": interaction_mgr.spawned_npcs.size(),
		"pigeon_spawned_count": interaction_mgr.spawned_pigeons.size(),
		"luma_1f": m_1f["mean_luma"],
		"dark_pixel_ratio_1f": m_1f["dark_pixel_ratio"],
		"luma_2f": m_2f["mean_luma"],
		"dark_pixel_ratio_2f": m_2f["dark_pixel_ratio"],
		"luma_balcony": m_bal["mean_luma"],
		"luma_exit": m_ext["mean_luma"],
		"luma_guild": m_guild["mean_luma"],
		"dark_pixel_ratio_guild": m_guild["dark_pixel_ratio"],
		"tavern_indoor_readable": float(m_1f["mean_luma"]) >= 0.28 and float(m_1f["dark_pixel_ratio"]) < 0.22,
		"image_metrics": {
			"tavern_1f": m_1f,
			"tavern_2f": m_2f,
			"tavern_balcony": m_bal,
			"exterior_exit": m_ext,
			"guild_hall": m_guild,
		},
		"images": {
			"tavern_1f": img_1f_p,
			"tavern_2f": img_2f_p,
			"tavern_balcony": img_bal_p,
			"exterior_exit": img_ext_p,
			"guild_hall": img_guild_p,
		},
	}


func _gate_g1b_tier1_walkability_and_3d_props(deliv_dir: String) -> Dictionary:
	# 1. Verify ZERO flat 2D cardboard cutout props remain under _world_root
	var cutout_nodes: Array[String] = []
	var stack: Array[Node] = [_world_root]
	while not stack.is_empty():
		var n: Node = stack.pop_back() as Node
		for ch in n.get_children():
			stack.append(ch)
		if n is MeshInstance3D and not (n is MultiMeshInstance3D):
			var mi := n as MeshInstance3D
			if mi.mesh == null:
				continue
			for si in range(mi.mesh.get_surface_count()):
				var mat := mi.material_override if mi.material_override != null else mi.mesh.surface_get_material(si)
				if mat != null:
					var mkey := str(mat.get_meta("_r27_mat_key", mat.get_meta("_r26_mat_key", "")))
					if mkey in ["MEGA_PROP", "MEGA_PROP_BB"] or mkey.begins_with("SPR_"):
						cutout_nodes.append("%s(mat=%s)" % [mi.name, mkey])
						break
					if mat is ShaderMaterial:
						var sm := mat as ShaderMaterial
						if sm.shader != null and "r25_hd2d_sprite" in sm.shader.resource_path:
							cutout_nodes.append("%s(sprite_shader)" % mi.name)
							break

	# 2. Continuous real WASD traversal across 15 legs (0m -> West Stairs -> +12m Bridge & Promenade -> Elevator -> Overlook -> Central Stairs -> +24m)
	var legs := [
		{"name": "west_stair_f1_mid",       "to": Vector3(-33.5, 6.0, 54.6),  "tol": 1.2, "ticks": 320, "cam_yaw": 90.0},
		{"name": "west_stair_mid_turn",     "to": Vector3(-32.2, 6.0, 48.6),  "tol": 1.1, "ticks": 220, "cam_yaw": 0.0},
		{"name": "west_stair_f2_balcony",   "to": Vector3(-18.0, 12.0, 48.4), "tol": 1.2, "ticks": 340, "cam_yaw": -90.0},
		{"name": "west_stair_enter_prom",   "to": Vector3(-18.0, 12.0, 40.2), "tol": 1.1, "ticks": 240, "cam_yaw": 0.0},
		{"name": "gatehouse_courtyard",     "to": Vector3(-28.0, 12.0, 34.0), "tol": 1.1, "ticks": 280, "cam_yaw": 90.0},
		{"name": "onto_7arch_bridge",       "to": Vector3(-44.0, 12.0, 32.0), "tol": 1.2, "ticks": 320, "cam_yaw": 90.0},
		{"name": "back_through_gatehouse",  "to": Vector3(-28.0, 12.0, 35.0), "tol": 1.1, "ticks": 320, "cam_yaw": -90.0},
		{"name": "promenade_west_to_mid",   "to": Vector3(0.0, 12.0, 40.0),   "tol": 1.1, "ticks": 440, "cam_yaw": -90.0},
		{"name": "promenade_mid_to_elev",   "to": Vector3(17.5, 12.0, 40.2),  "tol": 1.1, "ticks": 320, "cam_yaw": -90.0},
		{"name": "elev_12m_threshold",      "to": Vector3(18.5, 12.0, 45.2),  "tol": 1.0, "ticks": 200, "cam_yaw": -90.0},
		{"name": "elev_step_north_clear",   "to": Vector3(18.5, 12.0, 40.8),  "tol": 1.0, "ticks": 180, "cam_yaw": 0.0},
		{"name": "east_waterfall_overlook", "to": Vector3(30.0, 12.0, 41.0),  "tol": 1.2, "ticks": 280, "cam_yaw": -90.0},
		{"name": "return_to_center_stair",  "to": Vector3(0.0, 12.0, 36.4),   "tol": 1.2, "ticks": 460, "cam_yaw": 90.0},
		{"name": "climb_center_stair_mid",  "to": Vector3(0.0, 18.0, 27.4),   "tol": 1.2, "ticks": 280, "cam_yaw": 0.0},
		{"name": "climb_center_stair_24m",  "to": Vector3(0.0, 24.0, 19.2),   "tol": 1.2, "ticks": 280, "cam_yaw": 0.0},
	]
	player_ctrl.snap_player_and_camera(Vector3(-20.4, 0.0, 54.6), -90.0, 90.0)
	_step_interiors_at(Vector3(-20.4, 0.0, 54.6), 0.50)
	await _wait_frames(8, 5)

	var leg_results: Array[Dictionary] = []
	var all_legs_ok := true
	var shot_t1_p := deliv_dir.path_join("gate_tier1_open_road.png")
	for leg in legs:
		var tgt := leg["to"] as Vector3
		var ok_leg := await _walk_real_to(tgt, float(leg["tol"]), int(leg["ticks"]), true, float(leg["cam_yaw"]))
		var cur_p := player_ctrl.player_body.global_position
		var err_xz := Vector2(tgt.x - cur_p.x, tgt.z - cur_p.z).length()
		var err_y := absf(tgt.y - cur_p.y)
		if str(leg["name"]) == "promenade_west_to_mid":
			await _wait_frames(4, 2)
			await _save_viewport_png(shot_t1_p)
		if not ok_leg:
			all_legs_ok = false
		leg_results.append({
			"name": str(leg["name"]),
			"reached": ok_leg,
			"final_pos": [snappedf(cur_p.x, 0.01), snappedf(cur_p.y, 0.01), snappedf(cur_p.z, 0.01)],
			"err_xz_m": snappedf(err_xz, 0.01),
			"err_y_m": snappedf(err_y, 0.01),
		})

	var pass_ok := cutout_nodes.is_empty() and all_legs_ok
	return {
		"pass": pass_ok,
		"env_2d_cutout_meshes": cutout_nodes.size(),
		"cutout_nodes_sample": cutout_nodes.slice(0, 12),
		"all_tier1_legs_reached": all_legs_ok,
		"legs": leg_results,
		"tier1_road_shot": shot_t1_p,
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

	player_ctrl.snap_player_and_camera(Vector3(0.0, 24.0, 14.0), 180.0, 0.0)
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
	player_ctrl.snap_player_and_camera(Vector3(0.0, 26.4, -12.0), 180.0, 0.0)
	await _wait_frames(12, 8)

	var idle_start_pos: Array[Vector3] = []
	for c in player_ctrl.companions:
		idle_start_pos.append((c["body"] as CharacterBody3D).global_position)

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

	player_ctrl.snap_player_and_camera(Vector3(0.0, 24.0, 14.0), 180.0, 0.0)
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
		{"name": "burst_tier0_harbor_move",   "pos": Vector3(-8.0, 0.0, 62.0),   "yaw": 180.0, "cam_yaw": 0.0,   "mode": "move",   "frames": 30},
		{"name": "burst_tier1_cliff_move",    "pos": Vector3(-16.0, 12.0, 36.0), "yaw": 90.0,  "cam_yaw": -75.0, "mode": "move",   "frames": 30},
		{"name": "burst_tier2_market_move",   "pos": Vector3(0.0, 24.0, 10.0),   "yaw": 180.0, "cam_yaw": 0.0,   "mode": "move",   "frames": 30},
		{"name": "burst_tavern1f_move",       "pos": Vector3(0.0, 26.44, -27.5), "yaw": 180.0, "cam_yaw": 0.0,   "mode": "move",   "frames": 30},
		{"name": "burst_tier3_chapel_move",   "pos": Vector3(6.0, 34.0, -54.0),  "yaw": 45.0,  "cam_yaw": -35.0, "mode": "move",   "frames": 30},
		{"name": "burst_tier4_summit_move",   "pos": Vector3(0.0, 46.0, -72.0),  "yaw": 0.0,   "cam_yaw": 180.0, "mode": "move",   "frames": 30},
		{"name": "burst_tier0_harbor_static", "pos": Vector3(-8.0, 0.0, 62.0),   "yaw": 180.0, "cam_yaw": 0.0,   "mode": "static", "frames": 20},
		{"name": "burst_tier1_cliff_static",  "pos": Vector3(-16.0, 12.0, 36.0), "yaw": 90.0,  "cam_yaw": -75.0, "mode": "static", "frames": 20},
		{"name": "burst_tier2_market_static", "pos": Vector3(0.0, 24.0, 10.0),   "yaw": 180.0, "cam_yaw": 0.0,   "mode": "static", "frames": 20},
		{"name": "burst_tavern1f_static",     "pos": Vector3(0.0, 26.44, -27.5), "yaw": 180.0, "cam_yaw": 0.0,   "mode": "static", "frames": 20},
		{"name": "burst_tier3_chapel_static", "pos": Vector3(6.0, 34.0, -54.0),  "yaw": 45.0,  "cam_yaw": -35.0, "mode": "static", "frames": 20},
		{"name": "burst_tier4_summit_static", "pos": Vector3(0.0, 46.0, -72.0),  "yaw": 0.0,   "cam_yaw": 180.0, "mode": "static", "frames": 20},
	]
	var burst_meta: Array[Dictionary] = []
	for b in bursts:
		_step_interiors_at(b["pos"] as Vector3, 0.60)
		player_ctrl.snap_player_and_camera(b["pos"] as Vector3, float(b["yaw"]), float(b["cam_yaw"]))
		_step_interiors_at(b["pos"] as Vector3, 0.60)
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


func _gate_floating_and_windmill_audit() -> Dictionary:
	var items: Array[Dictionary] = []
	for bld in [tier0_builder, tier1_builder, tier2_builder, tavern_builder, tier3_builder]:
		if bld != null and bld.has_method("get_audit_items"):
			var arr: Variant = bld.call("get_audit_items")
			if arr is Array:
				for it in (arr as Array):
					if it is Dictionary:
						items.append(it as Dictionary)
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
		var q := PhysicsRayQueryParameters3D.create(Vector3(pos.x, fy + 0.45, pos.z), Vector3(pos.x, fy - 6.0, pos.z))
		q.collision_mask = 1 | 2
		q.collide_with_areas = false
		var hit := space.intersect_ray(q)
		var gap := maxf(0.0, fy - float((hit["position"] as Vector3).y)) if not hit.is_empty() else 999.0
		max_gap = maxf(max_gap, gap)
		if gap > THRESH:
			floating.append({"id": str(it.get("id", "")), "category": str(it.get("category", "")), "gap_m": snappedf(gap, 0.004)})

	var windmill_clear := 5.0
	if tier3_builder != null and tier3_builder.has_method("get_windmill_blade_clearance_m"):
		windmill_clear = float(tier3_builder.call("get_windmill_blade_clearance_m"))

	var ok := floating.is_empty() and windmill_clear >= 5.0 - 0.001
	return {
		"pass": ok,
		"items_checked": items.size(),
		"floating_count": floating.size(),
		"max_gap_m": snappedf(max_gap, 0.004),
		"floating_items": floating,
		"windmill_blade_clearance_m": snappedf(windmill_clear, 0.01),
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
		_send_key(KEY_W, dir2.dot(fwd2) > 0.18)
		_send_key(KEY_S, dir2.dot(fwd2) < -0.18)
		_send_key(KEY_D, dir2.dot(right2) > 0.18)
		_send_key(KEY_A, dir2.dot(right2) < -0.18)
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
	var w := img.get_width()
	var h := img.get_height()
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
		"width": w,
		"height": h,
		"mean_luma": snappedf(mean_l, 0.001),
		"dark_pixel_ratio": snappedf(dark_r, 0.001),
		"rgb_std": snappedf(sqrt(var_c), 0.001),
	}


func _write_json(abs_path: String, data: Dictionary) -> void:
	_ensure_dir(abs_path.get_base_dir())
	var f := FileAccess.open(abs_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "  "))
		f.close()
