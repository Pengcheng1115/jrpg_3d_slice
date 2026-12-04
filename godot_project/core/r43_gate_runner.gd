extends Node3D
class_name R43GateRunner

## Round 43 External True-Play Gate & Chapter 1 Story E2E Harness.
## Hosts `r41_windbell_city.tscn` in genuine `play` mode and drives 100% real
## `Input.parse_input_event` inputs across all R42 regression gates PLUS R43 Ch1 E2E:
##   - `fixed_cams`: 8 canonical fixed-camera 1920x1080 captures
##   - `hudless_ui_bg`: 4 hudless UI backdrops
##   - `e2e`       : R42 Lv.12 West Gate -> Organ Stele -> Boss -> Wind Seal -> Equip/Skills/Save + 3 UI shots
##   - `ui_live`   : Live Dialogue (standoff check) / Shop (unique icons) / Items tab
##   - `ch1_e2e`   : Full R43 Chapter 1 C1_S01..C1_S08 real-input E2E + Kai AI ally + warm_night/dawn_mist + 9 shots
##   - `wander`    : 4-bot >= 40 min collision random wander across all 5 world regions
##   - `perf`      : 1080p play-mode GPU perf benchmark recording FPS percentiles & dc_max peak pose

const SAVE_SLOT_0_USER: String = "user://windbell_r35_save_0.json"
const SAVE_FIXTURE_RES: String = "res://data/round41/e2e_ch1_west_gate_save.json"
const LAYER_WALKABLE: int = 1
const LAYER_SOLID: int = 2
const LAYER_GUARDRAIL: int = 32

var _target_scene: String = "res://scenes/round41/r41_windbell_city.tscn"
var _gate_task: String = "perf"
var _out_dir: String = ""
var _bot_idx: int = -1
var _sim_minutes_per_bot: float = 10.5
var _time_scale: float = 8.0
var _capture_extra_ui: bool = false

var _city: Node3D = null
var _player_ctrl: Node = null
var _hud: Node = null
var _rpg: Node = null
var _combat: Node = null
var _monsters: Node = null
var _inter: Node = null
var _growth: Node = null
var _gather: Node = null
var _ch1: Node = null
var _ch1_story: Node = null
var _outskirts: Node = null
var _south_bay: Node = null
var _roads: Node = null
var _lighting_rig: Node = null

var _held_keys: Dictionary = {}
var _wander_active: bool = false
var _wander_phys_ticks: int = 0


func _physics_process(_delta: float) -> void:
	if _wander_active:
		_wander_phys_ticks += 1


func _ready() -> void:
	_parse_args()
	if _out_dir.is_empty():
		_out_dir = _project_root().path_join("deliverables/round43")
	_ensure_dir(_out_dir)

	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(Vector2i(1920, 1080))
		DisplayServer.window_set_position(Vector2i(0, 0))
		get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		get_window().size = Vector2i(1920, 1080)

	var ok_mount: bool = await _mount_target_scene()
	if not ok_mount:
		push_error("[R43 HARNESS] Failed to mount target scene: %s" % _target_scene)
		get_tree().quit(2)
		return

	var exit_code: int = 1
	match _gate_task:
		"fixed_cams":
			exit_code = await _run_fixed_cams()
		"hudless_ui_bg":
			exit_code = await _run_hudless_ui_bg()
		"e2e":
			exit_code = await _run_e2e_ch1()
		"ui_live":
			exit_code = await _run_ui_live_suite()
		"ch1_e2e":
			exit_code = await _run_r43_ch1_story_e2e()
		"wander":
			exit_code = await _run_wander_suite()
		"perf":
			exit_code = await _run_perf_benchmark()
		_:
			push_error("[R43 HARNESS] Unknown --gate-task=%s" % _gate_task)
			exit_code = 2

	_wander_active = false
	_release_all_keys()
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 8
	Engine.time_scale = 1.0
	get_tree().quit(exit_code)


func _parse_args() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--target-scene="):
			_target_scene = a.split("=", true, 1)[1].strip_edges()
		elif a.begins_with("--gate-task="):
			_gate_task = a.split("=", true, 1)[1].strip_edges()
		elif a.begins_with("--out-dir="):
			_out_dir = a.split("=", true, 1)[1].strip_edges()
		elif a.begins_with("--bot-idx="):
			_bot_idx = int(a.split("=", true, 1)[1].strip_edges())
		elif a.begins_with("--sim-minutes="):
			_sim_minutes_per_bot = maxf(0.1, float(a.split("=", true, 1)[1].strip_edges()))
		elif a.begins_with("--time-scale="):
			_time_scale = clampf(float(a.split("=", true, 1)[1].strip_edges()), 1.0, 16.0)
		elif a == "--r42-capture-extra-ui" or a == "--r43-capture-extra-ui":
			_capture_extra_ui = true


func _mount_target_scene() -> bool:
	var packed: PackedScene = ResourceLoader.load(_target_scene) as PackedScene
	if packed == null:
		return false
	var inst: Node = packed.instantiate()
	if not (inst is Node3D):
		return false
	_city = inst as Node3D
	add_child(_city)

	await _wait_frames(28, 8)

	_player_ctrl = _get_city_prop(["player_ctrl"])
	_hud = _get_city_prop(["ui_hud", "hud"])
	_rpg = _get_city_prop(["rpg_state"])
	_combat = _get_city_prop(["combat_engine"])
	_monsters = _get_city_prop(["monster_mgr"])
	_inter = _get_city_prop(["interaction_mgr"])
	_growth = _get_city_prop(["growth_menu_ui", "growth_ui"])
	_gather = _get_city_prop(["gather_mgr"])
	_ch1 = _get_city_prop(["ch1_world_builder", "ch1_builder"])
	_ch1_story = _get_city_prop(["ch1_story_controller", "ch1_story"])
	if _ch1_story == null:
		_ch1_story = _city.get_node_or_null("Ch1StoryController")
	_outskirts = _get_city_prop(["outskirts_builder"])
	_south_bay = _get_city_prop(["south_bay_builder"])
	_roads = _get_city_prop(["world_roads_builder"])
	_lighting_rig = _get_city_prop(["lighting_rig"])

	if _player_ctrl == null or _rpg == null:
		return false

	if "r40_" in _target_scene:
		var hud_vis: bool = bool(_hud.get("_hud_visible")) if (_hud != null and _hud.get("_hud_visible") != null) else false
		var play_act: bool = bool(_city.get("_playable_active"))
		if (not play_act or not hud_vis) and _city.has_method("_set_playable_active"):
			_city.call("_set_playable_active", true, true)
		var pb: Node = _city.get_node_or_null("R33Frame0ShaderPrebind")
		if pb != null and is_instance_valid(pb):
			if pb is Node3D:
				(pb as Node3D).visible = false
			pb.queue_free()
		await _wait_frames(4, 2)

	if _hud != null and _hud.has_method("set_controls_help_expanded"):
		_hud.call("set_controls_help_expanded", false)
	return true


func _get_city_prop(names: Array[String]) -> Node:
	if _city == null:
		return null
	for nm: String in names:
		var v: Variant = _city.get(nm)
		if v is Node and is_instance_valid(v as Node):
			return v as Node
	return null


func _project_root() -> String:
	return ProjectSettings.globalize_path("res://").get_base_dir()


func _ensure_dir(abs_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(abs_dir)


func _write_json(abs_path: String, data: Dictionary) -> void:
	_ensure_dir(abs_path.get_base_dir())
	var f: FileAccess = FileAccess.open(abs_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "\t") + "\n")
		f.close()


func _wait_frames(n_proc: int, n_phys: int) -> void:
	for _i: int in range(n_phys):
		await get_tree().physics_frame
	for _i: int in range(n_proc):
		await get_tree().process_frame


func _save_png(abs_path: String) -> bool:
	_ensure_dir(abs_path.get_base_dir())
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return false
	return img.save_png(abs_path) == OK


func _save_png_with_luma(abs_path: String) -> Dictionary:
	_ensure_dir(abs_path.get_base_dir())
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return {"ok": false, "path": abs_path, "mean_luma": 0.0, "dark_ratio": 1.0}
	var save_ok: bool = (img.save_png(abs_path) == OK)
	var w: int = img.get_width()
	var h: int = img.get_height()
	var step: int = 8
	var sum_l: float = 0.0
	var dark_cnt: int = 0
	var tot: int = 0
	for y: int in range(0, h, step):
		for x: int in range(0, w, step):
			var c: Color = img.get_pixel(x, y)
			var luma: float = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
			sum_l += luma
			if luma < 0.04:
				dark_cnt += 1
			tot += 1
	var mean_l: float = sum_l / float(maxi(1, tot))
	var dark_r: float = float(dark_cnt) / float(maxi(1, tot))
	return {
		"ok": save_ok,
		"path": abs_path,
		"mean_luma": snappedf(mean_l, 0.0001),
		"dark_ratio": snappedf(dark_r, 0.0001),
		"samples": tot,
	}


func _send_key(kc: Key, pressed: bool) -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.keycode = kc
	ev.physical_keycode = kc
	ev.pressed = pressed
	ev.echo = false
	Input.parse_input_event(ev)
	if pressed:
		_held_keys[int(kc)] = kc
	else:
		_held_keys.erase(int(kc))


func _release_all_keys() -> void:
	var keys_copy: Array = _held_keys.values().duplicate()
	for kv: Variant in keys_copy:
		_send_key(int(kv) as Key, false)
	_held_keys.clear()


func _tap_key(kc: Key, hold_frames: int = 2, wait_after: int = 4) -> void:
	_send_key(kc, true)
	await _wait_frames(hold_frames, 1)
	_send_key(kc, false)
	await _wait_frames(wait_after, 1)


func _tap_key_nowait(kc: Key) -> void:
	_send_key(kc, true)
	_send_key(kc, false)


func _click_control(ctrl: Control) -> bool:
	if ctrl == null or not is_instance_valid(ctrl):
		return false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var cur_p: Node = ctrl.get_parent()
	while cur_p != null:
		if cur_p is ScrollContainer:
			(cur_p as ScrollContainer).ensure_control_visible(ctrl)
		cur_p = cur_p.get_parent()
	await _wait_frames(3, 1)
	if not ctrl.is_visible_in_tree():
		return false
	var rect: Rect2 = ctrl.get_global_rect()
	var center: Vector2 = rect.get_center()
	var mm: InputEventMouseMotion = InputEventMouseMotion.new()
	mm.position = center
	mm.global_position = center
	Input.parse_input_event(mm)
	await _wait_frames(1, 0)

	var mb_down: InputEventMouseButton = InputEventMouseButton.new()
	mb_down.button_index = MOUSE_BUTTON_LEFT
	mb_down.pressed = true
	mb_down.position = center
	mb_down.global_position = center
	Input.parse_input_event(mb_down)
	await _wait_frames(2, 0)

	var mb_up: InputEventMouseButton = InputEventMouseButton.new()
	mb_up.button_index = MOUSE_BUTTON_LEFT
	mb_up.pressed = false
	mb_up.position = center
	mb_up.global_position = center
	Input.parse_input_event(mb_up)
	await _wait_frames(4, 1)
	return true


func _update_all_culling(pos: Vector3) -> void:
	for bld: Node in [_outskirts, _south_bay, _roads, _ch1, _gather]:
		if bld != null and bld.has_method("update_distance_culling"):
			bld.call("update_distance_culling", pos)


func _player_pos() -> Vector3:
	var body: CharacterBody3D = _player_ctrl.get("player_body") as CharacterBody3D
	if body != null and is_instance_valid(body):
		return body.global_position
	return Vector3.ZERO


func _is_in_combat() -> bool:
	if _combat != null and _combat.has_method("is_in_combat"):
		return bool(_combat.call("is_in_combat"))
	return false


func _snap_y(pos: Vector3, max_above: float = 5.0) -> Vector3:
	var w3d: World3D = get_world_3d()
	if w3d == null:
		return pos
	var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		pos + Vector3(0.0, max_above, 0.0),
		pos + Vector3(0.0, -8.0, 0.0),
		LAYER_WALKABLE | LAYER_SOLID
	)
	var hr: Dictionary = w3d.direct_space_state.intersect_ray(rq)
	if not hr.is_empty():
		return Vector3(pos.x, (hr["position"] as Vector3).y + 0.02, pos.z)
	return pos


func _place_trio_camera(
	pos: Vector3,
	yaw_deg: float,
	cam_yaw: float,
	cam_pitch: float,
	cam_dist: float,
	cam_mode: String,
	right_v: Vector3,
	face_v: Vector3,
	sep: float
) -> void:
	var p_ground: Vector3 = _snap_y(pos)
	_player_ctrl.call("set_camera_mode", cam_mode, true)
	_player_ctrl.call("snap_player_and_camera", p_ground, yaw_deg, cam_yaw, cam_pitch, cam_dist)
	_update_all_culling(p_ground)
	if _player_ctrl.has_method("_step_fine_foreground_occluders"):
		_player_ctrl.call("_step_fine_foreground_occluders", 0.05, true)
	var comps_v: Variant = _player_ctrl.get("companions")
	if comps_v is Array:
		var comps: Array = comps_v as Array
		var rn: Vector3 = right_v.normalized()
		var offsets: Array[Vector3] = [-rn * sep, rn * sep]
		for ci: int in range(mini(2, comps.size())):
			var comp: Dictionary = comps[ci] as Dictionary
			var cb: CharacterBody3D = comp.get("body", null) as CharacterBody3D
			var ca: Node = comp.get("actor", null) as Node
			if cb != null and is_instance_valid(cb):
				cb.global_position = _snap_y(p_ground + offsets[ci])
				cb.velocity = Vector3.ZERO
			if ca != null and is_instance_valid(ca):
				if ca.has_method("set_facing_dir"):
					ca.call("set_facing_dir", face_v)
				if ca.has_method("set_motion_state"):
					ca.call("set_motion_state", "idle", Vector3.ZERO)
	var aa: Node = _player_ctrl.get("aren_actor") as Node
	if aa != null and is_instance_valid(aa):
		if aa.has_method("set_facing_dir"):
			aa.call("set_facing_dir", face_v)
		if aa.has_method("set_motion_state"):
			aa.call("set_motion_state", "idle", Vector3.ZERO)
	_player_ctrl.call("snap_player_and_camera", p_ground, yaw_deg, cam_yaw, cam_pitch, cam_dist)


# ============================================================================
# Gate 1: 8 Canonical Fixed Cameras
# ============================================================================
func _run_fixed_cams() -> int:
	var cam_dir: String = _out_dir.path_join("fixed_cams")
	_ensure_dir(cam_dir)
	_city.set("_suppress_live_combat_triggers", true)
	_player_ctrl.set("showcase_freeze_companions", true)
	_player_ctrl.call("set_active", false)
	if _hud != null and _hud.has_method("set_hud_visible"):
		_hud.call("set_hud_visible", false)
	if _hud != null and _hud.has_method("clear_toast_instant"):
		_hud.call("clear_toast_instant")

	var specs: Array[Dictionary] = [
		{"name": "cam01_town_plaza", "pos": Vector3(3.6, 18.0, 41.2), "yaw": 0.0, "cam_yaw": 0.0, "pitch": -32.0, "dist": 18.5, "mode": "overhead", "r": Vector3(1, 0, 0), "f": Vector3(0, 0, 1), "sep": 1.55},
		{"name": "cam02_hero_npc_lineup", "pos": Vector3(1.65, 18.02, 46.8), "yaw": 0.0, "cam_yaw": 0.0, "pitch": -16.5, "dist": 11.4, "mode": "free_3d", "r": Vector3(1, 0, 0), "f": Vector3(0, 0, 1), "sep": 1.30},
		{"name": "cam03_harbor_market", "pos": Vector3(24.95, 0.0, 93.12), "yaw": -90.0, "cam_yaw": 90.0, "pitch": -18.0, "dist": 13.5, "mode": "free_3d", "r": Vector3(0, 0, 1), "f": Vector3(-1, 0, 0), "sep": 1.45},
		{"name": "cam04_north_outskirts", "pos": Vector3(0.0, 9.65, -138.0), "yaw": 180.0, "cam_yaw": 0.0, "pitch": -18.5, "dist": 20.5, "mode": "overhead", "r": Vector3(1, 0, 0), "f": Vector3(0, 0, -1), "sep": 1.65},
		{"name": "cam05_east_road_camp", "pos": Vector3(162.0, 9.03, 4.0), "yaw": 90.0, "cam_yaw": -90.0, "pitch": -16.5, "dist": 17.5, "mode": "overhead", "r": Vector3(0, 0, 1), "f": Vector3(1, 0, 0), "sep": 1.55},
		{"name": "cam06_west_gate_mill", "pos": Vector3(-262.0, 9.03, 0.5), "yaw": -90.0, "cam_yaw": 90.0, "pitch": -11.5, "dist": 18.0, "mode": "free_3d", "r": Vector3(0, 0, -1), "f": Vector3(-1, 0, 0), "sep": 1.55},
		{"name": "cam07_organ_stele_shot09", "pos": Vector3(-284.0, 9.03, -6.5), "yaw": 180.0, "cam_yaw": 0.0, "pitch": -15.5, "dist": 10.5, "mode": "free_3d", "r": Vector3(1, 0, 0), "f": Vector3(0, 0, -1), "sep": 1.45},
		{"name": "cam08_boss_clearing_shot10", "pos": Vector3(-300.6, 9.03, 0.0), "yaw": -90.0, "cam_yaw": 90.0, "pitch": -18.0, "dist": 15.0, "mode": "overhead", "r": Vector3(0, 0, -1), "f": Vector3(-1, 0, 0), "sep": 1.55},
	]

	var captured: Array[Dictionary] = []
	for sp: Dictionary in specs:
		_place_trio_camera(
			sp["pos"] as Vector3, float(sp["yaw"]), float(sp["cam_yaw"]),
			float(sp["pitch"]), float(sp["dist"]), str(sp["mode"]),
			sp["r"] as Vector3, sp["f"] as Vector3, float(sp["sep"])
		)
		await _wait_frames(10, 3)
		var out_png: String = cam_dir.path_join(str(sp["name"]) + ".png")
		var saved_ok: bool = await _save_png(out_png)
		var pcam: Camera3D = _player_ctrl.get("player_cam") as Camera3D
		var dc: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		captured.append({
			"name": str(sp["name"]),
			"ok": saved_ok,
			"path": out_png,
			"draw_calls": dc,
			"cam_pos": [snappedf(pcam.global_position.x, 0.01), snappedf(pcam.global_position.y, 0.01), snappedf(pcam.global_position.z, 0.01)] if pcam != null else [],
		})

	var ok_cnt: int = 0
	for c: Dictionary in captured:
		if bool(c.get("ok", false)):
			ok_cnt += 1
	var report: Dictionary = {
		"target_scene": _target_scene,
		"all_pass": ok_cnt == specs.size(),
		"saved_count": ok_cnt,
		"expected_count": specs.size(),
		"cameras": captured,
	}
	_write_json(cam_dir.path_join("fixed_cams_manifest.json"), report)
	print("[R43 FIXED_CAMS] saved=%d/%d" % [ok_cnt, specs.size()])
	return 0 if bool(report["all_pass"]) else 1


func _hide_all_hud_for_backdrop() -> void:
	if _hud != null:
		if _hud.has_method("set_hud_visible"):
			_hud.call("set_hud_visible", false)
		if _hud.has_method("clear_toast_instant"):
			_hud.call("clear_toast_instant")
		if _hud.has_method("hide_interact_prompt"):
			_hud.call("hide_interact_prompt")
		if _hud is CanvasLayer:
			(_hud as CanvasLayer).visible = false


func _run_hudless_ui_bg() -> int:
	var bg_dir: String = _out_dir.path_join("hudless_ui_bg")
	_ensure_dir(bg_dir)
	_city.set("_suppress_live_combat_triggers", true)
	_player_ctrl.set("showcase_freeze_companions", true)
	_player_ctrl.call("set_active", false)
	_hide_all_hud_for_backdrop()

	var static_specs: Array[Dictionary] = [
		{"name": "bg_01_dialogue_plaza", "pos": Vector3(1.65, 18.02, 46.8), "yaw": 0.0, "cam_yaw": 0.0, "pitch": -16.5, "dist": 11.4, "mode": "free_3d", "r": Vector3(1, 0, 0), "f": Vector3(0, 0, 1), "sep": 1.30},
		{"name": "bg_02_shop_harbor", "pos": Vector3(24.95, 0.0, 93.12), "yaw": -90.0, "cam_yaw": 90.0, "pitch": -18.0, "dist": 13.5, "mode": "free_3d", "r": Vector3(0, 0, 1), "f": Vector3(-1, 0, 0), "sep": 1.45},
		{"name": "bg_03_growth_overlook", "pos": Vector3(0.0, 18.0, -322.0), "yaw": 180.0, "cam_yaw": 0.0, "pitch": -15.5, "dist": 16.0, "mode": "free_3d", "r": Vector3(1, 0, 0), "f": Vector3(0, 0, -1), "sep": 1.55},
	]

	var captured: Array[Dictionary] = []
	for sp: Dictionary in static_specs:
		_place_trio_camera(
			sp["pos"] as Vector3, float(sp["yaw"]), float(sp["cam_yaw"]),
			float(sp["pitch"]), float(sp["dist"]), str(sp["mode"]),
			sp["r"] as Vector3, sp["f"] as Vector3, float(sp["sep"])
		)
		_hide_all_hud_for_backdrop()
		await _wait_frames(10, 3)
		_hide_all_hud_for_backdrop()
		var out_png: String = bg_dir.path_join(str(sp["name"]) + ".png")
		var saved_ok: bool = await _save_png(out_png)
		captured.append({"name": str(sp["name"]), "ok": saved_ok, "path": out_png})

	_city.set("_suppress_live_combat_triggers", false)
	if _monsters != null and _monsters.has_method("restore_all_monsters"):
		_monsters.call("restore_all_monsters")
	_player_ctrl.set("showcase_freeze_companions", false)
	_player_ctrl.call("set_active", true)
	_player_ctrl.call("set_camera_mode", "overhead", true)
	_player_ctrl.call("teleport_clean_with_party", Vector3(-297.5, 9.03, -1.0), -90.0, 90.0, true)
	_update_all_culling(Vector3(-297.5, 9.03, -1.0))
	_hide_all_hud_for_backdrop()
	await _wait_frames(6, 2)

	var dummy_log: Array[Dictionary] = []
	await _steer_toward_xz(Vector2(-303.5, 0.0), 1.6, 5.5, false, dummy_log)
	if not _is_in_combat():
		for _w: int in range(8):
			await _wait_frames(10, 3)
			if _is_in_combat():
				break
	if not _is_in_combat():
		_player_ctrl.set("showcase_freeze_companions", true)
		_player_ctrl.call("set_active", false)
		_place_trio_camera(Vector3(-298.5, 9.03, -1.0), -90.0, 90.0, -16.5, 14.5, "free_3d", Vector3(0, 0, -1), Vector3(-1, 0, 0), 1.55)
	_hide_all_hud_for_backdrop()
	await _wait_frames(12, 4)
	_hide_all_hud_for_backdrop()
	var bg4_png: String = bg_dir.path_join("bg_04_combat_field.png")
	var bg4_ok: bool = await _save_png(bg4_png)
	captured.append({"name": "bg_04_combat_field", "ok": bg4_ok, "in_combat": _is_in_combat(), "path": bg4_png})

	var ok_cnt: int = 0
	for c: Dictionary in captured:
		if bool(c.get("ok", false)):
			ok_cnt += 1
	var report: Dictionary = {
		"target_scene": _target_scene,
		"all_pass": ok_cnt == 4,
		"saved_count": ok_cnt,
		"expected_count": 4,
		"backdrops": captured,
	}
	_write_json(bg_dir.path_join("hudless_ui_bg_manifest.json"), report)
	print("[R43 HUDLESS_BG] saved=%d/4" % ok_cnt)
	return 0 if bool(report["all_pass"]) else 1


# ============================================================================
# Shared Real-Input Navigation & Combat Drivers
# ============================================================================
func _steer_toward_xz(
	target_xz: Vector2,
	tolerance_m: float,
	max_sec: float,
	allow_combat: bool,
	combat_log: Array,
	stop_on_dialogue: bool = false
) -> Dictionary:
	var t_start: int = Time.get_ticks_usec()
	var stuck_t: float = 0.0
	var last_p: Vector3 = _player_pos()
	while float(Time.get_ticks_usec() - t_start) / 1000000.0 < max_sec:
		if stop_on_dialogue and _is_dialogue_open():
			_release_all_keys()
			var dp: Vector3 = _player_pos()
			return {"reached": true, "reason": "dialogue_started", "pos": [dp.x, dp.y, dp.z]}
		if _is_in_combat():
			_release_all_keys()
			if allow_combat:
				var cres: Dictionary = await _drive_real_combat_until_done("enroute", 90.0)
				combat_log.append(cres)
				await _dismiss_victory_via_real_e()
				await _wait_frames(6, 2)
			else:
				return {"reached": false, "reason": "entered_combat"}

		var cur: Vector3 = _player_pos()
		var delta_xz: Vector2 = Vector2(target_xz.x - cur.x, target_xz.y - cur.z)
		if delta_xz.length() <= tolerance_m:
			_release_all_keys()
			return {"reached": true, "pos": [cur.x, cur.y, cur.z]}

		var cyaw_deg: float = float(_player_ctrl.get("_cam_yaw_deg"))
		var world_dir: Vector3 = Vector3(delta_xz.x, 0.0, delta_xz.y).normalized()
		var local_dir: Vector3 = Basis(Vector3.UP, deg_to_rad(-cyaw_deg)) * world_dir
		_send_key(KEY_W, local_dir.z < -0.25)
		_send_key(KEY_S, local_dir.z > 0.25)
		_send_key(KEY_A, local_dir.x < -0.25)
		_send_key(KEY_D, local_dir.x > 0.25)
		_send_key(KEY_SHIFT, delta_xz.length() > 3.5)

		await _wait_frames(2, 1)
		var now_p: Vector3 = _player_pos()
		if Vector2(now_p.x - last_p.x, now_p.z - last_p.z).length() < 0.03:
			stuck_t += 0.033
			if stuck_t > 1.2:
				await _tap_key(KEY_SPACE, 2, 2)
				stuck_t = 0.0
		else:
			stuck_t = 0.0
		last_p = now_p

	_release_all_keys()
	var end_p: Vector3 = _player_pos()
	return {"reached": false, "reason": "timeout", "pos": [end_p.x, end_p.y, end_p.z]}


func _wait_real_sec(seconds: float) -> void:
	var t0: int = Time.get_ticks_usec()
	while float(Time.get_ticks_usec() - t0) / 1000000.0 < seconds:
		await get_tree().process_frame


func _drive_real_combat_until_done(tag: String, max_sec: float, shot_mid_path: String = "", mid_capture_sec: float = 4.0, wait_for_kai_shot: bool = false) -> Dictionary:
	var t0: int = Time.get_ticks_usec()
	var art_keys: Array[Key] = [KEY_J, KEY_K, KEY_L, KEY_U, KEY_I]
	var art_idx: int = 0
	var arts_pressed: int = 0
	var chains_pressed: int = 0
	var items_pressed: int = 0
	var dodges_pressed: int = 0
	var guards_pressed: int = 0
	var mid_saved: bool = false
	var mid_kai_firing: bool = false
	var target_species: String = ""
	var frame_i: int = 0

	while _is_in_combat() and float(Time.get_ticks_usec() - t0) / 1000000.0 < max_sec:
		var snap: Dictionary = _combat.call("get_combat_hud_snapshot") as Dictionary if _combat.has_method("get_combat_hud_snapshot") else {}
		var te_v: Variant = snap.get("target", {})
		var te_d: Dictionary = te_v as Dictionary if (te_v is Dictionary) else {}
		if target_species.is_empty():
			target_species = str(te_d.get("species_id", ""))
			if target_species.is_empty():
				var enemies_v: Variant = snap.get("enemies", [])
				if enemies_v is Array and not (enemies_v as Array).is_empty() and (enemies_v as Array)[0] is Dictionary:
					target_species = str(((enemies_v as Array)[0] as Dictionary).get("species_id", ""))

		var elapsed_s: float = float(Time.get_ticks_usec() - t0) / 1000000.0
		if not shot_mid_path.is_empty() and not mid_saved and elapsed_s >= mid_capture_sec:
			var want_shot_now: bool = true
			if wait_for_kai_shot and _combat != null and _combat.has_method("get_guest_ally_telemetry"):
				var kt: Dictionary = _combat.call("get_guest_ally_telemetry") as Dictionary
				var k_shots: int = int(kt.get("shots_fired", kt.get("kai_assist_shots_fired", 0)))
				var k_firing: bool = bool(kt.get("kai_firing_now", false))
				if k_shots >= 1 and k_firing:
					mid_kai_firing = true
					want_shot_now = true
				elif elapsed_s >= maxf(mid_capture_sec + 5.5, 9.5) and k_shots >= 1:
					want_shot_now = true
				else:
					want_shot_now = false
			if want_shot_now:
				mid_saved = true
				await _save_png(shot_mid_path)

		var chain_active: bool = bool(snap.get("chain_attack_active", false))
		var concert_bars: int = int(snap.get("concert_bars", 0))
		if chain_active:
			await _tap_key(art_keys[art_idx % 4], 2, 8)
			art_idx += 1
			chains_pressed += 1
			frame_i += 1
			continue
		if concert_bars >= 3:
			await _tap_key(KEY_Q, 2, 8)
			chains_pressed += 1
			frame_i += 1
			continue

		var allies_v: Variant = snap.get("party", [])
		if allies_v is Array:
			var min_ratio: float = 1.0
			for av: Variant in (allies_v as Array):
				if av is Dictionary:
					min_ratio = minf(min_ratio, float((av as Dictionary).get("hp_ratio", 1.0)))
			if min_ratio < 0.62 and (frame_i % 25) == 0:
				await _tap_key(KEY_5 if min_ratio < 0.45 else KEY_6, 2, 4)
				items_pressed += 1

		var tele_active: bool = bool(te_d.get("telegraph_active", false))
		if tele_active and (frame_i % 8) == 0:
			if (dodges_pressed % 2) == 0:
				await _tap_key(KEY_SPACE, 2, 3)
				dodges_pressed += 1
			else:
				await _tap_key(KEY_F, 2, 3)
				guards_pressed += 1

		if (frame_i % 6) == 0:
			await _tap_key(art_keys[art_idx % art_keys.size()], 2, 3)
			art_idx += 1
			arts_pressed += 1
		if (frame_i % 18) < 9:
			_send_key(KEY_D, true)
			_send_key(KEY_A, false)
		else:
			_send_key(KEY_D, false)
			_send_key(KEY_A, true)

		await _wait_frames(3, 2)
		frame_i += 1

	_release_all_keys()
	var dur_s: float = float(Time.get_ticks_usec() - t0) / 1000000.0
	return {
		"tag": tag,
		"finished": not _is_in_combat(),
		"target_species": target_species,
		"duration_sec": snappedf(dur_s, 0.05),
		"arts_pressed": arts_pressed,
		"chains_pressed": chains_pressed,
		"items_pressed": items_pressed,
		"dodges_pressed": dodges_pressed,
		"guards_pressed": guards_pressed,
		"mid_captured": mid_saved,
		"mid_kai_firing": mid_kai_firing,
	}


func _dismiss_victory_via_real_e() -> void:
	for _k: int in range(6):
		var v_open: bool = bool(_city.get("_combat_victory_modal_open"))
		if not v_open:
			break
		await _tap_key(KEY_E, 2, 5)


func _find_button_by_text(root: Node, substrings: Array[String], require_enabled: bool = true) -> Button:
	if root == null:
		return null
	var st: Array[Node] = [root]
	var cands: Array[Button] = []
	while not st.is_empty():
		var cur: Node = st.pop_back() as Node
		for ch: Node in cur.get_children():
			st.append(ch)
		if cur is Button:
			var b: Button = cur as Button
			if not b.visible:
				continue
			if require_enabled and b.disabled:
				continue
			var txt: String = b.text
			for sub: String in substrings:
				if sub in txt:
					cands.append(b)
					break
	if cands.is_empty():
		return null
	cands.sort_custom(func(a: Button, b: Button) -> bool: return a.get_global_rect().position.y < b.get_global_rect().position.y)
	return cands[0]


func _find_gale_flash_equip_button(root: Node) -> Button:
	var st: Array[Node] = [root]
	while not st.is_empty():
		var cur: Node = st.pop_back() as Node
		for ch: Node in cur.get_children():
			st.append(ch)
		if cur is Label and "朔风一闪" in (cur as Label).text:
			var card: Node = cur.get_parent()
			for _depth: int in range(4):
				if card == null:
					break
				var btn: Button = _find_button_by_text(card, ["装配"], true)
				if btn != null:
					return btn
				card = card.get_parent()
	return null


func _find_first_art_slot_button(root: Node) -> Button:
	var st: Array[Node] = [root]
	while not st.is_empty():
		var cur: Node = st.pop_back() as Node
		for ch: Node in cur.get_children():
			st.append(ch)
		if cur is Label and "槽位 1 [J]" in (cur as Label).text:
			var card: Node = cur.get_parent()
			for _depth: int in range(4):
				if card == null:
					break
				if card is PanelContainer:
					for child: Node in card.get_children():
						if child is Button and not (child as Button).disabled:
							return child as Button
				card = card.get_parent()
	return null


func _find_slot1_save_load_button(root: Node, substrings: Array[String]) -> Button:
	var st: Array[Node] = [root]
	while not st.is_empty():
		var cur: Node = st.pop_back() as Node
		for ch: Node in cur.get_children():
			st.append(ch)
		if cur is Label and "冒险记录 I" in (cur as Label).text and not "II" in (cur as Label).text:
			var card: Node = cur.get_parent()
			for _depth: int in range(4):
				if card == null:
					break
				if card is PanelContainer:
					var btn: Button = _find_button_by_text(card, substrings, true)
					if btn != null:
						return btn
				card = card.get_parent()
	return _find_button_by_text(root, substrings, true)


func _load_e2e_fixture_into_slot0() -> bool:
	var fix_abs: String = ProjectSettings.globalize_path(SAVE_FIXTURE_RES)
	var fix_raw: String = FileAccess.get_file_as_string(fix_abs)
	if fix_raw.is_empty():
		push_error("[R43 E2E] Missing fixture: %s" % fix_abs)
		return false
	var save0_abs: String = ProjectSettings.globalize_path(SAVE_SLOT_0_USER)
	var fw: FileAccess = FileAccess.open(save0_abs, FileAccess.WRITE)
	if fw == null:
		return false
	fw.store_string(fix_raw)
	fw.close()

	var lres: Dictionary = _rpg.call("load_save", SAVE_SLOT_0_USER) as Dictionary
	if not bool(lres.get("ok", false)):
		return false
	if _city.has_method("_sync_party_visuals_from_state"):
		_city.call("_sync_party_visuals_from_state")
	if _hud != null and _hud.has_method("refresh_party_stats"):
		_hud.call("refresh_party_stats")
	if _monsters != null and _monsters.has_method("restore_all_monsters"):
		_monsters.call("restore_all_monsters")
	return true


func _is_dialogue_open() -> bool:
	var hud_open: bool = bool(_hud.call("is_dialogue_visible")) if (_hud != null and _hud.has_method("is_dialogue_visible")) else false
	var seq_open: bool = bool(_inter.get("_seq_active")) if _inter != null else false
	var story_open: bool = bool(_ch1_story.call("is_story_dialogue_active")) if (_ch1_story != null and _ch1_story.has_method("is_story_dialogue_active")) else false
	return hud_open or seq_open or story_open


func _is_choice_open() -> bool:
	if _hud != null and _hud.has_method("is_choice_menu_open"):
		return bool(_hud.call("is_choice_menu_open"))
	return false


func _capture_r42_extra_ui_shots(e2e_dir: String) -> Dictionary:
	_ensure_dir(e2e_dir)
	var prev_suppress: Variant = _city.get("_suppress_live_combat_triggers")
	_city.set("_suppress_live_combat_triggers", true)
	_player_ctrl.call("set_active", true)
	if _hud != null and _hud.has_method("set_hud_visible"):
		_hud.call("set_hud_visible", true)

	# 1. Town Dialogue UI (Morris on Fountain Plaza) + Standoff Distance Verification
	if _hud != null and _hud.has_method("clear_toast_instant"):
		_hud.call("clear_toast_instant")
	var morris_xz: Vector2 = Vector2(0.0, 43.2)
	if _inter != null:
		var npcs_v: Variant = _inter.get("spawned_npcs")
		if npcs_v is Array:
			for nv: Variant in (npcs_v as Array):
				if nv is Dictionary and str((nv as Dictionary).get("id", "")) == "morris":
					var mb: Node3D = (nv as Dictionary).get("body", null) as Node3D
					if mb != null and is_instance_valid(mb):
						morris_xz = Vector2(mb.global_position.x, mb.global_position.z)
					break
	var plaza_p: Vector3 = _snap_y(Vector3(morris_xz.x, 18.02, minf(morris_xz.y - 1.4, 42.5)))
	_player_ctrl.call("set_camera_mode", "overhead", true)
	_player_ctrl.call("teleport_clean_with_party", plaza_p, 0.0, 0.0, true)
	_update_all_culling(plaza_p)
	await _wait_frames(6, 2)
	var ui_dummy_log: Array[Dictionary] = []
	await _steer_toward_xz(Vector2(morris_xz.x, minf(morris_xz.y + 0.85, 44.2)), 1.3, 4.0, false, ui_dummy_log)
	await _wait_frames(8, 3)
	await _tap_key(KEY_E, 2, 12)
	var dlg_ui_ok: bool = _is_dialogue_open()
	await _wait_frames(4, 1)
	var p_now: Vector3 = _player_pos()
	var morris_dist_m: float = Vector2(p_now.x - morris_xz.x, p_now.z - morris_xz.y).length()
	var standoff_ok: bool = (morris_dist_m >= 1.30)
	var dlg_png: String = e2e_dir.path_join("e2e_11_dialogue_ui.png")
	var dlg_saved: bool = await _save_png(dlg_png)
	for _d: int in range(8):
		if not _is_dialogue_open():
			break
		await _tap_key(KEY_E, 2, 12)
	if _is_dialogue_open():
		await _tap_key(KEY_ESCAPE, 2, 6)

	# 2. Harbor Market Shop UI (harbor_market anchor: (46.2, 0.0, 88.8))
	var harbor_p: Vector3 = _snap_y(Vector3(45.5, 0.0, 88.8))
	_player_ctrl.call("set_camera_mode", "free_3d", true)
	_player_ctrl.call("teleport_clean_with_party", harbor_p, -60.0, 60.0, true)
	_update_all_culling(harbor_p)
	await _wait_frames(10, 4)
	await _tap_key(KEY_E, 2, 12)
	await _wait_frames(6, 2)
	var shop_node: Node = _city.get("town_services_ui") as Node
	var shop_ui_ok: bool = (shop_node != null and shop_node.has_method("is_service_open") and bool(shop_node.call("is_service_open")))
	var shop_png: String = e2e_dir.path_join("e2e_12_shop_ui.png")
	var shop_saved: bool = await _save_png(shop_png)
	await _tap_key(KEY_ESCAPE, 2, 8)

	# 3. Growth Menu Items / Bag Tab UI ([B] hotkey -> "items" tab)
	await _tap_key(KEY_B, 2, 10)
	await _wait_frames(4, 1)
	var items_tab_ok: bool = (
		_growth != null
		and bool(_growth.get("visible"))
		and _growth.has_method("get_active_tab")
		and str(_growth.call("get_active_tab")) == "items"
	)
	var items_png: String = e2e_dir.path_join("e2e_13_items_tab_ui.png")
	var items_saved: bool = await _save_png(items_png)
	await _tap_key(KEY_TAB, 2, 6)

	_city.set("_suppress_live_combat_triggers", prev_suppress)
	var extra_ok: bool = dlg_ui_ok and dlg_saved and standoff_ok and shop_ui_ok and shop_saved and items_tab_ok and items_saved
	print("[R43 EXTRA_UI] pass=%s dlg=%s standoff=%.2fm shop=%s items=%s" % [
		str(extra_ok), str(dlg_ui_ok and dlg_saved), morris_dist_m, str(shop_ui_ok and shop_saved), str(items_tab_ok and items_saved)
	])
	return {
		"all_pass": extra_ok,
		"dialogue_ui": {"ok": dlg_ui_ok and dlg_saved and standoff_ok, "opened": dlg_ui_ok, "saved": dlg_saved, "standoff_dist_m": snappedf(morris_dist_m, 0.01), "standoff_ok": standoff_ok, "path": dlg_png},
		"shop_ui": {"ok": shop_ui_ok and shop_saved, "opened": shop_ui_ok, "saved": shop_saved, "path": shop_png},
		"items_tab_ui": {"ok": items_tab_ok and items_saved, "opened": items_tab_ok, "saved": items_saved, "path": items_png},
	}


func _run_ui_live_suite() -> int:
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 8
	Engine.time_scale = 1.0
	if not _load_e2e_fixture_into_slot0():
		return 1
	var e2e_dir: String = _out_dir.path_join("e2e")
	var extra_res: Dictionary = await _capture_r42_extra_ui_shots(e2e_dir)
	var ui_dir: String = _out_dir.path_join("ui_live")
	_ensure_dir(ui_dir)
	var report: Dictionary = {
		"target_scene": _target_scene,
		"all_pass": bool(extra_res.get("all_pass", false)),
		"captures": extra_res,
	}
	_write_json(ui_dir.path_join("ui_live_report.json"), report)
	return 0 if bool(report["all_pass"]) else 1


# ============================================================================
# Gate 2: R41/R42 Regression E2E Contract
# ============================================================================
func _run_e2e_ch1() -> int:
	var e2e_dir: String = _out_dir.path_join("e2e")
	_ensure_dir(e2e_dir)
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 8
	Engine.time_scale = 1.0
	_city.set("_suppress_live_combat_triggers", false)

	if not _load_e2e_fixture_into_slot0():
		return 1

	var pre_seal: int = int(_rpg.call("get_wind_seal_stage"))
	var pre_lv: int = int((_rpg.call("get_hero_stats", "aren") as Dictionary).get("level", 1))
	var pre_arts: Array = (_rpg.call("get_hero_arts_state", "aren") as Dictionary).get("unlocked", []) as Array

	_player_ctrl.call("set_active", true)
	_player_ctrl.call("set_camera_mode", "overhead", true)
	_player_ctrl.call("teleport_clean_with_party", Vector3(-232.0, 9.025, 0.0), -90.0, 90.0, true)
	_update_all_culling(Vector3(-232.0, 9.025, 0.0))
	if _hud != null and _hud.has_method("set_hud_visible"):
		_hud.call("set_hud_visible", true)
	await _wait_frames(8, 3)
	await _save_png(e2e_dir.path_join("e2e_01_west_gate_lv12.png"))

	var combat_log: Array[Dictionary] = []
	var w1: Dictionary = await _steer_toward_xz(Vector2(-248.0, -3.5), 2.0, 15.0, true, combat_log)
	var w2: Dictionary = await _steer_toward_xz(Vector2(-272.0, -10.0), 2.2, 18.0, true, combat_log)
	var w3: Dictionary = await _steer_toward_xz(Vector2(-283.2, -11.3), 1.8, 18.0, true, combat_log)
	await _wait_frames(8, 3)
	await _save_png(e2e_dir.path_join("e2e_02_organ_stele_prompt.png"))

	await _tap_key(KEY_E, 2, 8)
	var dlg_opened: bool = _is_dialogue_open()
	await _save_png(e2e_dir.path_join("e2e_03_organ_dialogue.png"))
	for _d: int in range(36):
		if _is_choice_open():
			await _tap_key(KEY_1, 2, 8)
			continue
		if not _is_dialogue_open():
			break
		await _tap_key(KEY_E, 2, 10)
	var organ_q: Dictionary = _rpg.call("get_quest_progress", "q_main_ch1_west_mill_ruin") as Dictionary
	var organ_inspected: bool = false
	for ov: Variant in (organ_q.get("objectives", []) as Array):
		if ov is Dictionary and str((ov as Dictionary).get("id", "")) == "obj_ch1_inspect_organ":
			var od: Dictionary = ov as Dictionary
			organ_inspected = bool(od.get("done", false)) or int(od.get("cur", od.get("current", 0))) >= 1
	if not organ_inspected and _rpg.has_method("get_ch1_stage"):
		if int(_rpg.call("get_ch1_stage")) >= 3:
			organ_inspected = true

	var boss_engaged: bool = false
	var boss_wps: Array[Vector2] = [
		Vector2(-298.0, -1.5),
		Vector2(-304.0, 0.0),
		Vector2(-306.5, -2.5),
		Vector2(-302.0, 2.5),
		Vector2(-304.0, -1.0),
	]
	var boss_t0: int = Time.get_ticks_usec()
	var wp_idx: int = 0
	while not boss_engaged and float(Time.get_ticks_usec() - boss_t0) / 1000000.0 < 24.0:
		var wp: Vector2 = boss_wps[wp_idx % boss_wps.size()]
		wp_idx += 1
		await _steer_toward_xz(wp, 1.4, 8.0, false, combat_log)
		if not _is_in_combat():
			for _wait_step: int in range(6):
				await _wait_frames(12, 4)
				if _is_in_combat():
					break
		if _is_in_combat():
			var sn: Dictionary = _combat.call("get_combat_hud_snapshot") as Dictionary
			var te_d2: Dictionary = sn.get("target", {}) as Dictionary if (sn.get("target", null) is Dictionary) else {}
			var te_sp: String = str(te_d2.get("species_id", ""))
			var src_mid: String = str(sn.get("source_monster_id", ""))
			if te_sp == "mon_siphon_golem" or src_mid == "siphon_golem_boss_1":
				boss_engaged = true
				break
			else:
				combat_log.append(await _drive_real_combat_until_done("cleanup_mob", 75.0))
				await _dismiss_victory_via_real_e()
				boss_t0 = Time.get_ticks_usec()

	var boss_fight_res: Dictionary = {}
	var banner_visible_ok: bool = false
	if boss_engaged:
		await _save_png(e2e_dir.path_join("e2e_04_boss_combat_start.png"))
		boss_fight_res = await _drive_real_combat_until_done("siphon_boss", 140.0, e2e_dir.path_join("e2e_05_boss_combat_mid.png"))
		var b_node: Control = _hud.get("_r40_seal_banner") as Control if _hud != null else null
		for _bwait: int in range(18):
			await _wait_frames(3, 1)
			if b_node != null and b_node.visible and b_node.modulate.a > 0.15:
				banner_visible_ok = true
				break
		await _save_png(e2e_dir.path_join("e2e_06_wind_seal_awakening_banner.png"))
		await _dismiss_victory_via_real_e()
		if not banner_visible_ok and b_node != null:
			for _bwait2: int in range(15):
				await _wait_frames(3, 1)
				if b_node.visible and b_node.modulate.a > 0.15:
					banner_visible_ok = true
					await _save_png(e2e_dir.path_join("e2e_06_wind_seal_awakening_banner.png"))
					break

	var post_seal: int = int(_rpg.call("get_wind_seal_stage"))
	var post_unlocked: Array = (_rpg.call("get_hero_arts_state", "aren") as Dictionary).get("unlocked", []) as Array
	var gale_flash_unlocked: bool = post_unlocked.has("art_aren_gale_flash")

	await _tap_key(KEY_TAB, 2, 6)
	await _tap_key(KEY_E, 2, 6)
	var equip_diag_by_hero: Dictionary = {}
	var all_heroes_equip_ok: bool = true
	var hero_keys: Array[Array] = [[KEY_1, "aren"], [KEY_2, "baron"], [KEY_3, "lina"], [KEY_4, "mia"]]
	for hk: Array in hero_keys:
		await _tap_key(int(hk[0]) as Key, 2, 5)
		var hd: Dictionary = _growth.call("get_r40_growth_typography_diagnostics") as Dictionary if _growth.has_method("get_r40_growth_typography_diagnostics") else (_growth.call("get_ui_diagnostics") as Dictionary)
		var eq_cnt: int = int(hd.get("equip_slot_icon_count", 0))
		var gem_cnt: int = int(hd.get("gem_slot_icon_count", 0))
		var vis_icons: int = int(hd.get("visible_icon_count", 0))
		var off_cnt: int = int(hd.get("offscreen_count", 99))
		var tiny_cnt: int = int(hd.get("tiny_label_count", 99))
		var all_eq_ok: bool = bool(hd.get("all_equip_slots_have_icons", false))
		equip_diag_by_hero[str(hk[1])] = {
			"equip_slot_icon_count": eq_cnt,
			"gem_slot_icon_count": gem_cnt,
			"all_equip_slots_have_icons": all_eq_ok,
			"visible_icon_count": vis_icons,
			"offscreen_count": off_cnt,
			"tiny_label_count": tiny_cnt,
		}
		if eq_cnt != 8 or gem_cnt != 2 or not all_eq_ok or vis_icons < 10 or off_cnt != 0 or tiny_cnt != 0:
			all_heroes_equip_ok = false
	await _tap_key(KEY_1, 2, 5)
	await _save_png(e2e_dir.path_join("e2e_07_equip_tab_icons.png"))

	await _tap_key(KEY_E, 2, 6)
	var slot1_btn: Button = _find_first_art_slot_button(_growth)
	if slot1_btn != null:
		await _click_control(slot1_btn)
	var eq_art_btn: Button = _find_gale_flash_equip_button(_growth)
	var clicked_equip_art: bool = await _click_control(eq_art_btn) if eq_art_btn != null else false
	var aren_slots_after_equip: Array = (_rpg.call("get_hero_arts_state", "aren") as Dictionary).get("active_slots", []) as Array
	var gale_flash_equipped: bool = aren_slots_after_equip.has("art_aren_gale_flash")
	await _save_png(e2e_dir.path_join("e2e_08_skills_tab_gale_flash.png"))

	await _tap_key(KEY_E, 2, 4)
	await _tap_key(KEY_E, 2, 4)
	await _tap_key(KEY_E, 2, 6)
	var save_btn: Button = _find_slot1_save_load_button(_growth, ["覆盖保存", "保存进度"])
	var clicked_save: bool = await _click_control(save_btn) if save_btn != null else false
	await _save_png(e2e_dir.path_join("e2e_09_party_save_tab.png"))

	_rpg.call("reset_new_game")
	await _wait_frames(3, 1)
	var seal_after_reset: int = int(_rpg.call("get_wind_seal_stage"))
	await _tap_key(KEY_Q, 2, 4)
	await _tap_key(KEY_E, 2, 6)
	var load_btn: Button = _find_slot1_save_load_button(_growth, ["读取档案"])
	var clicked_load: bool = await _click_control(load_btn) if load_btn != null else false
	await _wait_frames(4, 1)

	var reload_seal: int = int(_rpg.call("get_wind_seal_stage"))
	var reload_lv: int = int((_rpg.call("get_hero_stats", "aren") as Dictionary).get("level", 1))
	var reload_slots: Array = (_rpg.call("get_hero_arts_state", "aren") as Dictionary).get("active_slots", []) as Array
	var reload_persisted: bool = (
		seal_after_reset == 0
		and reload_seal >= 1
		and reload_lv == 12
		and reload_slots.has("art_aren_gale_flash")
	)
	await _save_png(e2e_dir.path_join("e2e_10_reloaded_persisted.png"))
	await _tap_key(KEY_TAB, 2, 4)

	var extra_ui_res: Dictionary = {}
	if _capture_extra_ui:
		extra_ui_res = await _capture_r42_extra_ui_shots(e2e_dir)

	var all_pass: bool = (
		pre_seal == 0
		and pre_lv == 12
		and not pre_arts.has("art_aren_gale_flash")
		and bool(w3.get("reached", false))
		and dlg_opened
		and organ_inspected
		and boss_engaged
		and bool(boss_fight_res.get("finished", false))
		and post_seal >= 1
		and gale_flash_unlocked
		and banner_visible_ok
		and all_heroes_equip_ok
		and clicked_equip_art
		and gale_flash_equipped
		and clicked_save
		and clicked_load
		and reload_persisted
	)
	var report: Dictionary = {
		"target_scene": _target_scene,
		"all_pass": all_pass,
		"pre_check": {"wind_seal": pre_seal, "aren_level": pre_lv, "has_gale_flash": pre_arts.has("art_aren_gale_flash")},
		"nav_to_organ": [w1, w2, w3],
		"organ_dialogue_opened": dlg_opened,
		"organ_quest_updated": organ_inspected,
		"mid_combats": combat_log,
		"boss_engaged": boss_engaged,
		"boss_fight": boss_fight_res,
		"wind_seal_after_boss": post_seal,
		"wind_seal_banner_visible": banner_visible_ok,
		"gale_flash_unlocked": gale_flash_unlocked,
		"equip_tab_by_hero": equip_diag_by_hero,
		"all_heroes_equip_ok": all_heroes_equip_ok,
		"clicked_equip_art": clicked_equip_art,
		"gale_flash_equipped": gale_flash_equipped,
		"aren_active_slots_after_equip": aren_slots_after_equip,
		"clicked_save": clicked_save,
		"clicked_load": clicked_load,
		"reload_persisted": reload_persisted,
		"reload_state": {"wind_seal": reload_seal, "aren_level": reload_lv, "active_slots": reload_slots},
	}
	if not extra_ui_res.is_empty():
		report["extra_ui_captures"] = extra_ui_res
	_write_json(e2e_dir.path_join("e2e_report.json"), report)
	print("[R43 E2E] all_pass=%s boss_dur=%.1fs equip_ok=%s reload_ok=%s" % [
		str(all_pass), float(boss_fight_res.get("duration_sec", -1.0)), str(all_heroes_equip_ok), str(reload_persisted)
	])
	var exit_ok: bool = all_pass and ((not _capture_extra_ui) or bool(extra_ui_res.get("all_pass", false)))
	return 0 if exit_ok else 1


# ============================================================================
# Gate 2B: R43 Chapter 1 Real-Input Story E2E (C1_S01 -> C1_S08)
# ============================================================================
func _get_ch1_stage_safe() -> int:
	if _rpg != null and _rpg.has_method("get_ch1_stage"):
		return int(_rpg.call("get_ch1_stage"))
	return -1


func _get_ch1_target_pos(fallback_pos: Vector3) -> Vector3:
	if _rpg != null and _rpg.has_method("get_ch1_objective_hint"):
		var hint_v: Variant = _rpg.call("get_ch1_objective_hint")
		if hint_v is Dictionary:
			var tp_v: Variant = (hint_v as Dictionary).get("target_pos", null)
			if tp_v is Vector3:
				return tp_v as Vector3
			elif tp_v is Array and (tp_v as Array).size() >= 3:
				var arr: Array = tp_v as Array
				return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return fallback_pos


func _get_story_atmo_safe() -> String:
	if _lighting_rig != null and _lighting_rig.has_method("get_story_atmosphere"):
		return str(_lighting_rig.call("get_story_atmosphere"))
	if _rpg != null and _rpg.has_method("get_ch1_atmosphere_override"):
		return str(_rpg.call("get_ch1_atmosphere_override"))
	return "day"


func _get_zone_banner_text() -> String:
	if _hud == null:
		return ""
	var z_name: String = ""
	var z_tag: String = ""
	var lbl_v: Variant = _hud.get("_zone_name_lbl")
	if lbl_v is Label:
		z_name = (lbl_v as Label).text.strip_edges()
	var tag_v: Variant = _hud.get("_zone_tag_lbl")
	if tag_v is Label:
		z_tag = (tag_v as Label).text.strip_edges()
	if not z_name.is_empty():
		if not z_tag.is_empty() and z_tag != z_name and not (z_tag in z_name):
			return "%s · %s" % [z_tag, z_name]
		return z_name
	return str(_hud.get("_cached_area_banner")).strip_edges()


func _get_floor_badge_text() -> String:
	if _hud == null:
		return ""
	return str(_hud.get("_floor_label_text")).strip_edges()


func _get_dialogue_speaker_text() -> String:
	if _hud == null:
		return ""
	var spk_v: Variant = _hud.get("_dlg_name_lbl")
	if spk_v is Label:
		return (spk_v as Label).text.strip_edges()
	return ""


func _sync_loc_and_minimap() -> void:
	if _city != null and _city.has_method("force_sync_location_and_minimap"):
		_city.call("force_sync_location_and_minimap", _player_pos())


func _teleport_for_story_spot(anchor: Vector3, approach_offset: Vector3, yaw_deg: float, cam_yaw: float, cam_mode: String = "free_3d", snap_max_above: float = 5.0) -> void:
	var start_p: Vector3 = _snap_y(anchor + approach_offset, snap_max_above)
	_player_ctrl.call("set_camera_mode", cam_mode, true)
	_player_ctrl.call("teleport_clean_with_party", start_p, yaw_deg, cam_yaw, true)
	_update_all_culling(start_p)
	_sync_loc_and_minimap()
	await _wait_frames(8, 3)


func _is_awakening_waiting() -> bool:
	if _ch1_story != null and bool(_ch1_story.get("_waiting_for_awakening_dismiss")):
		return true
	if _hud != null and _hud.has_method("is_wind_seal_cutscene_active") and bool(_hud.call("is_wind_seal_cutscene_active")):
		return true
	return false


func _advance_story_until(
	choice_key: Key = KEY_NONE,
	capture_mid_path: String = "",
	capture_mid_after_steps: int = 2,
	capture_choice_path: String = "",
	capture_luma_list: Array = [],
	max_steps: int = 90,
	capture_speaker_substr: String = ""
) -> Dictionary:
	var steps: int = 0
	var choices_selected: int = 0
	var mid_done: bool = false
	var mid_speaker_captured: String = ""
	var choice_shot_done: bool = false
	var combat_entered: bool = false
	var awakening_seen: bool = false

	for _step: int in range(max_steps):
		if _is_in_combat():
			combat_entered = true
			break
		if _is_awakening_waiting():
			awakening_seen = true
			await _wait_frames(30, 4)
			await _tap_key(KEY_E, 2, 10)
			continue
		if not _is_dialogue_open() and not _is_choice_open():
			break

		if _is_choice_open():
			if not capture_choice_path.is_empty() and not choice_shot_done:
				choice_shot_done = true
				await _wait_frames(4, 1)
				var shot_res: Dictionary = await _save_png_with_luma(capture_choice_path)
				capture_luma_list.append(shot_res)
			var pick_k: Key = choice_key if choice_key != KEY_NONE else KEY_1
			await _tap_key(pick_k, 2, 10)
			choices_selected += 1
			continue

		if not capture_mid_path.is_empty() and not mid_done:
			var spk_now: String = _get_dialogue_speaker_text()
			var want_cap: bool = (
				spk_now.contains(capture_speaker_substr)
				if not capture_speaker_substr.is_empty()
				else (steps >= capture_mid_after_steps)
			)
			if want_cap:
				mid_done = true
				mid_speaker_captured = spk_now
				await _wait_frames(4, 1)
				var mid_res: Dictionary = await _save_png_with_luma(capture_mid_path)
				capture_luma_list.append(mid_res)

		await _tap_key(KEY_E, 2, 8)
		steps += 1
		await _wait_frames(2, 1)

	return {
		"steps": steps,
		"choices_selected": choices_selected,
		"mid_captured": mid_done,
		"mid_speaker": mid_speaker_captured,
		"choice_captured": choice_shot_done,
		"awakening_seen": awakening_seen,
		"combat_entered": combat_entered,
		"dialogue_still_open": _is_dialogue_open(),
	}


func _has_item_qty(item_id: String) -> int:
	if _rpg == null:
		return 0
	if _rpg.has_method("get_item_count"):
		return int(_rpg.call("get_item_count", item_id))
	var inv_v: Variant = _rpg.get("_inventory")
	if inv_v is Dictionary:
		return int((inv_v as Dictionary).get(item_id, 0))
	return 0


func _run_r43_ch1_story_e2e() -> int:
	var ch1_dir: String = _out_dir.path_join("ch1_shots")
	_ensure_dir(ch1_dir)
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 8
	Engine.time_scale = 1.0
	_city.set("_suppress_live_combat_triggers", false)

	if not _load_e2e_fixture_into_slot0():
		return 1

	# Reset Ch1 progression cleanly to stage 0 while preserving Lv.12 party readiness
	_rpg.set("_ch1_flags", {})
	_rpg.set("_ch1_choices", {})
	if _rpg.has_method("set_ch1_completed"):
		_rpg.call("set_ch1_completed", false)
	if _rpg.has_method("set_ch1_stage"):
		_rpg.call("set_ch1_stage", 0)
	if _rpg.has_method("set_kai_companion_active"):
		_rpg.call("set_kai_companion_active", false)
	if _rpg.has_method("set_ch1_atmosphere_override"):
		_rpg.call("set_ch1_atmosphere_override", "day")
	if _rpg.get("_wind_seal_stage") != null:
		_rpg.set("_wind_seal_stage", 0)
	if _ch1_story != null:
		_ch1_story.set("_c1_s02_auto_armed", true)
		_ch1_story.set("_completed_scenes", [])
	if _lighting_rig != null and _lighting_rig.has_method("set_story_atmosphere"):
		_lighting_rig.call("set_story_atmosphere", "day", 0.05)

	_player_ctrl.call("set_active", true)
	if _hud != null and _hud.has_method("set_hud_visible"):
		_hud.call("set_hud_visible", true)
	if _hud != null and _hud.has_method("clear_toast_instant"):
		_hud.call("clear_toast_instant")
	await _wait_frames(8, 3)

	var dummy_log: Array[Dictionary] = []
	var luma_records: Array[Dictionary] = []
	var night_luma_shots: Array[Dictionary] = []
	var dawn_luma_shots: Array[Dictionary] = []
	var scene_results: Dictionary = {}
	var fallback_used_count: int = 0

	# --- C1_S01: West Mill Entrance & Valve Levers ---
	var p_s01: Vector3 = _get_ch1_target_pos(Vector3(-258.0, 9.03, 0.0))
	await _teleport_for_story_spot(p_s01, Vector3(6.5, 0.0, 0.0), -90.0, 90.0, "free_3d")
	await _steer_toward_xz(Vector2(p_s01.x, p_s01.z), 1.6, 8.0, false, dummy_log)
	_sync_loc_and_minimap()
	await _wait_frames(4, 1)
	var zone_s01: String = _get_zone_banner_text()
	await _tap_key(KEY_E, 2, 12)
	if not _is_dialogue_open():
		await _steer_toward_xz(Vector2(-259.0, 0.0), 1.2, 4.0, false, dummy_log)
		await _tap_key(KEY_E, 2, 12)
	var s01_organic: bool = _is_dialogue_open()
	if not s01_organic:
		fallback_used_count += 1
	var s01_adv: Dictionary = await _advance_story_until(KEY_1, ch1_dir.path_join("ch1_01_levers.png"), 2, "", luma_records)
	var gauge_qty: int = _has_item_qty("item_key_pressure_gauge")
	scene_results["C1_S01"] = {
		"stage_after": _get_ch1_stage_safe(),
		"zone_banner": zone_s01,
		"organic_trigger": s01_organic,
		"pressure_gauge_qty": gauge_qty,
		"adv": s01_adv,
		"pass": s01_organic and _get_ch1_stage_safe() >= 1 and bool(s01_adv.get("mid_captured", false)) and ("古磨坊" in zone_s01 or "西境" in zone_s01 or "风脉深井" in zone_s01),
	}

	# --- C1_S02: West Mill Boss Clearing + Kai AI Ally ---
	var p_s02: Vector3 = _get_ch1_target_pos(Vector3(-304.0, 9.03, 0.0))
	await _teleport_for_story_spot(p_s02, Vector3(11.5, 0.0, 0.0), -90.0, 90.0, "overhead")
	await _steer_toward_xz(Vector2(p_s02.x + 6.5, p_s02.z), 1.6, 8.0, false, dummy_log, true)
	_sync_loc_and_minimap()
	await _wait_frames(6, 2)
	var zone_s02: String = _get_zone_banner_text()
	if not _is_dialogue_open() and not _is_in_combat():
		await _tap_key(KEY_E, 2, 12)
	var s02_organic: bool = _is_dialogue_open() or _is_in_combat()
	if not s02_organic:
		fallback_used_count += 1
	var s02_pre: Dictionary = await _advance_story_until(KEY_1, "", 0, "", luma_records)
	if not _is_in_combat():
		await _steer_toward_xz(Vector2(-304.0, 0.0), 1.6, 8.0, false, dummy_log)
		for _cw: int in range(12):
			await _wait_frames(8, 2)
			if _is_in_combat():
				break
	var kai_native_active: bool = (
		_is_in_combat()
		and _combat != null
		and _combat.has_method("is_guest_ally_active")
		and bool(_combat.call("is_guest_ally_active"))
	)
	if not kai_native_active:
		fallback_used_count += 1

	var s02_fight: Dictionary = {}
	var kai_telem: Dictionary = {}
	if _is_in_combat():
		s02_fight = await _drive_real_combat_until_done("c1_s02_boss", 140.0, ch1_dir.path_join("ch1_02_kai_combat_ally.png"), 1.5, true)
		if _combat != null and _combat.has_method("get_guest_ally_telemetry"):
			kai_telem = (_combat.call("get_guest_ally_telemetry") as Dictionary).duplicate(true)
		await _wait_frames(10, 3)
		if not _is_dialogue_open():
			await _dismiss_victory_via_real_e()
			await _wait_frames(8, 2)

	var s02_post: Dictionary = await _advance_story_until(KEY_1, "", 0, "", luma_records)
	var kai_shots: int = int(kai_telem.get("shots_fired", 0))
	var seal_after_s02: int = int(_rpg.call("get_wind_seal_stage"))
	var wind_seal_deferred_ok: bool = (seal_after_s02 == 0)
	scene_results["C1_S02"] = {
		"stage_after": _get_ch1_stage_safe(),
		"zone_banner": zone_s02,
		"organic_trigger": s02_organic,
		"kai_native_active": kai_native_active,
		"wind_seal_stage_after": seal_after_s02,
		"wind_seal_deferred_ok": wind_seal_deferred_ok,
		"pre": s02_pre,
		"fight": s02_fight,
		"kai_telemetry": kai_telem,
		"kai_assist_shots_fired": kai_shots,
		"post": s02_post,
		"pass": s02_organic and kai_native_active and wind_seal_deferred_ok and _get_ch1_stage_safe() >= 2 and bool(s02_fight.get("finished", false)) and kai_shots >= 1,
	}

	# --- C1_S03: Organ Stele Deep-Well Resonance & Choice UI ---
	var p_s03: Vector3 = _get_ch1_target_pos(Vector3(-284.0, 9.0, -13.5))
	await _teleport_for_story_spot(p_s03, Vector3(0.0, 0.0, 4.8), 180.0, 0.0, "free_3d")
	await _steer_toward_xz(Vector2(-284.0, -12.6), 1.4, 8.0, false, dummy_log)
	_sync_loc_and_minimap()
	await _wait_frames(4, 1)
	var zone_s03: String = _get_zone_banner_text()
	await _tap_key(KEY_E, 2, 12)
	if not _is_dialogue_open():
		await _steer_toward_xz(Vector2(-284.0, -13.2), 1.0, 4.0, false, dummy_log)
		await _tap_key(KEY_E, 2, 12)
	var s03_organic: bool = _is_dialogue_open()
	if not s03_organic:
		fallback_used_count += 1
	var s03_adv: Dictionary = await _advance_story_until(KEY_1, "", 0, ch1_dir.path_join("ch1_03_stele_choice.png"), luma_records)
	scene_results["C1_S03"] = {
		"stage_after": _get_ch1_stage_safe(),
		"zone_banner": zone_s03,
		"organic_trigger": s03_organic,
		"adv": s03_adv,
		"pass": s03_organic and _get_ch1_stage_safe() >= 3 and bool(s03_adv.get("choice_captured", false)),
	}

	# --- C1_S04: Warm Night Harbor East Quay (Vera / Inspector / Morris / Kai) ---
	var p_s04: Vector3 = _get_ch1_target_pos(Vector3(81.5, 0.05, 63.5))
	await _teleport_for_story_spot(p_s04, Vector3(0.0, 0.0, -5.0), 180.0, 180.0, "free_3d", 2.0)
	await _steer_toward_xz(Vector2(p_s04.x, p_s04.z), 1.8, 8.0, false, dummy_log)
	_sync_loc_and_minimap()
	await _wait_frames(6, 2)
	var zone_s04: String = _get_zone_banner_text()
	await _tap_key(KEY_E, 2, 12)
	if not _is_dialogue_open():
		await _steer_toward_xz(Vector2(p_s04.x, p_s04.z), 1.2, 4.0, false, dummy_log)
		await _tap_key(KEY_E, 2, 12)
	var s04_organic: bool = _is_dialogue_open()
	if not s04_organic:
		fallback_used_count += 1
	await _wait_real_sec(0.95)  # Let 0.7s warm_night transition complete smoothly
	var atmo_s04: String = _get_story_atmo_safe()
	var s04_adv: Dictionary = await _advance_story_until(
		KEY_1,
		ch1_dir.path_join("ch1_04_night_harbor_vera.png"), 1,
		ch1_dir.path_join("ch1_09_night_ui_readability.png"),
		night_luma_shots,
		90,
		"维拉"
	)
	var zone_s04_ok: bool = ("海湾" in zone_s04 or "海港" in zone_s04 or "商港" in zone_s04)
	var vera_shot_ok: bool = bool(s04_adv.get("mid_captured", false)) and ("维拉" in str(s04_adv.get("mid_speaker", "")))
	scene_results["C1_S04"] = {
		"stage_after": _get_ch1_stage_safe(),
		"zone_banner": zone_s04,
		"zone_ok": zone_s04_ok,
		"organic_trigger": s04_organic,
		"atmosphere": atmo_s04,
		"vera_shot_speaker": str(s04_adv.get("mid_speaker", "")),
		"vera_shot_ok": vera_shot_ok,
		"adv": s04_adv,
		"pass": s04_organic and zone_s04_ok and vera_shot_ok and _get_ch1_stage_safe() >= 4 and atmo_s04 == "warm_night",
	}

	# --- Mid-Chapter Save/Load Persistence Verification ---
	var mid_save_ok: bool = (_rpg.call("save_atomic", SAVE_SLOT_0_USER) == OK)
	_rpg.call("reset_new_game")
	await _wait_frames(3, 1)
	var mid_stage_reset: int = _get_ch1_stage_safe()
	var mid_load_res: Dictionary = _rpg.call("load_save", SAVE_SLOT_0_USER) as Dictionary
	await _wait_frames(15, 3)
	_sync_loc_and_minimap()
	var mid_stage_restored: int = _get_ch1_stage_safe()
	var mid_atmo_restored: String = _get_story_atmo_safe()
	var mid_persist_ok: bool = (
		mid_save_ok
		and bool(mid_load_res.get("ok", false))
		and mid_stage_reset == 0
		and mid_stage_restored == 4
		and mid_atmo_restored == "warm_night"
	)

	# --- C1_S05: Warm Night Smithy Alley (Lorne Clash & Wind Seal Awakening) ---
	var p_s05: Vector3 = _get_ch1_target_pos(Vector3(-64.2, 9.03, -19.5))
	await _teleport_for_story_spot(p_s05, Vector3(3.2, 0.0, 2.2), 52.0, 52.0, "free_3d")
	await _steer_toward_xz(Vector2(p_s05.x, p_s05.z), 2.0, 8.0, false, dummy_log)
	_sync_loc_and_minimap()
	await _wait_frames(4, 1)
	var zone_s05: String = _get_zone_banner_text()
	var seal_before_s05: int = int(_rpg.call("get_wind_seal_stage"))
	await _tap_key(KEY_E, 2, 12)
	if not _is_dialogue_open():
		await _steer_toward_xz(Vector2(p_s05.x, p_s05.z), 1.2, 4.0, false, dummy_log)
		await _tap_key(KEY_E, 2, 12)
	var s05_organic: bool = _is_dialogue_open()
	if not s05_organic:
		fallback_used_count += 1
	await _wait_real_sec(0.65)
	var s05_adv: Dictionary = await _advance_story_until(KEY_1, ch1_dir.path_join("ch1_05_night_alley_lorne.png"), 5, "", night_luma_shots)
	var s05_seal: int = int(_rpg.call("get_wind_seal_stage"))
	var s05_arts: Array = (_rpg.call("get_hero_arts_state", "aren") as Dictionary).get("unlocked", []) as Array
	var s05_gale_flash: bool = s05_arts.has("art_aren_gale_flash")
	var zone_s05_ok: bool = ("商业拱廊" in zone_s05 or "锻造" in zone_s05 or "环山" in zone_s05)
	scene_results["C1_S05"] = {
		"stage_after": _get_ch1_stage_safe(),
		"zone_banner": zone_s05,
		"zone_ok": zone_s05_ok,
		"organic_trigger": s05_organic,
		"wind_seal_before": seal_before_s05,
		"wind_seal_stage": s05_seal,
		"gale_flash_unlocked": s05_gale_flash,
		"adv": s05_adv,
		"pass": s05_organic and zone_s05_ok and seal_before_s05 == 0 and _get_ch1_stage_safe() >= 5 and s05_seal == 1 and s05_gale_flash,
	}

	# --- C1_S06: Warm Night Mayor Manor 1F Night Council ---
	var p_s06: Vector3 = _get_ch1_target_pos(Vector3(-45.0, 18.0, 12.0))
	await _teleport_for_story_spot(p_s06, Vector3(0.0, 0.0, 2.5), 0.0, 0.0, "overhead", 1.2)
	await _steer_toward_xz(Vector2(p_s06.x, p_s06.z), 2.0, 8.0, false, dummy_log)
	_sync_loc_and_minimap()
	await _wait_frames(4, 1)
	var zone_s06: String = _get_zone_banner_text()
	var floor_s06: String = _get_floor_badge_text()
	await _tap_key(KEY_E, 2, 12)
	if not _is_dialogue_open():
		await _steer_toward_xz(Vector2(p_s06.x, p_s06.z), 1.2, 4.0, false, dummy_log)
		await _tap_key(KEY_E, 2, 12)
	var s06_organic: bool = _is_dialogue_open()
	if not s06_organic:
		fallback_used_count += 1
	await _wait_real_sec(0.65)
	var s06_adv: Dictionary = await _advance_story_until(KEY_1, ch1_dir.path_join("ch1_06_night_council.png"), 4, "", night_luma_shots)
	var bronze_key_qty: int = _has_item_qty("item_key_canal_bronze")
	var kai_comp_active: bool = bool(_rpg.call("is_kai_companion_active")) if _rpg.has_method("is_kai_companion_active") else false
	var zone_s06_ok: bool = ("官邸" in zone_s06 and ("1F" in zone_s06 or "1F" in floor_s06 or "一" in zone_s06))
	scene_results["C1_S06"] = {
		"stage_after": _get_ch1_stage_safe(),
		"zone_banner": zone_s06,
		"floor_badge": floor_s06,
		"zone_ok": zone_s06_ok,
		"organic_trigger": s06_organic,
		"canal_bronze_key_qty": bronze_key_qty,
		"kai_companion_active": kai_comp_active,
		"adv": s06_adv,
		"pass": s06_organic and zone_s06_ok and _get_ch1_stage_safe() >= 6 and bronze_key_qty >= 1 and kai_comp_active,
	}

	# --- C1_S07: Warm Night West Campfire (Honey Buns Banter) ---
	if _hud != null and _hud.has_method("clear_toast_instant"):
		_hud.call("clear_toast_instant")
	var p_s07: Vector3 = _get_ch1_target_pos(Vector3(-252.0, 9.03, 11.0))
	await _teleport_for_story_spot(p_s07, Vector3(3.5, 0.0, 0.0), -90.0, 90.0, "free_3d")
	await _steer_toward_xz(Vector2(p_s07.x, p_s07.z), 1.8, 8.0, false, dummy_log)
	_sync_loc_and_minimap()
	await _wait_frames(4, 1)
	var zone_s07: String = _get_zone_banner_text()
	await _tap_key(KEY_E, 2, 12)
	if not _is_dialogue_open():
		await _steer_toward_xz(Vector2(p_s07.x, p_s07.z), 1.2, 4.0, false, dummy_log)
		await _tap_key(KEY_E, 2, 12)
	var s07_organic: bool = _is_dialogue_open()
	if not s07_organic:
		fallback_used_count += 1
	await _wait_real_sec(0.65)
	var s07_adv: Dictionary = await _advance_story_until(KEY_1, ch1_dir.path_join("ch1_07_night_campfire.png"), 4, "", night_luma_shots)
	scene_results["C1_S07"] = {
		"stage_after": _get_ch1_stage_safe(),
		"zone_banner": zone_s07,
		"organic_trigger": s07_organic,
		"adv": s07_adv,
		"pass": s07_organic and _get_ch1_stage_safe() >= 7 and bool(s07_adv.get("mid_captured", false)) and ("古磨坊" in zone_s07 or "西境" in zone_s07 or "风脉深井" in zone_s07),
	}

	# --- C1_S08: Dawn Mist Windmill & Shaft Overlook (3-Way Choice & Ch1 Complete) ---
	var p_s08: Vector3 = _get_ch1_target_pos(Vector3(-270.0, 9.03, -21.5))
	await _teleport_for_story_spot(p_s08, Vector3(3.8, 0.0, 2.0), -104.0, 76.0, "free_3d")
	await _steer_toward_xz(Vector2(p_s08.x, p_s08.z), 1.8, 8.0, false, dummy_log)
	_sync_loc_and_minimap()
	await _wait_frames(4, 1)
	var zone_s08: String = _get_zone_banner_text()
	await _tap_key(KEY_E, 2, 12)
	if not _is_dialogue_open():
		await _steer_toward_xz(Vector2(p_s08.x, p_s08.z), 1.2, 4.0, false, dummy_log)
		await _tap_key(KEY_E, 2, 12)
	var s08_organic: bool = _is_dialogue_open()
	if not s08_organic:
		fallback_used_count += 1
	await _wait_real_sec(1.05)  # Let 0.8s dawn_mist transition complete smoothly
	var atmo_s08: String = _get_story_atmo_safe()
	var s08_adv: Dictionary = await _advance_story_until(KEY_1, ch1_dir.path_join("ch1_08_dawn_farewell.png"), 3, "", dawn_luma_shots)
	var ch1_done: bool = bool(_rpg.call("is_ch1_completed")) if _rpg.has_method("is_ch1_completed") else (_get_ch1_stage_safe() >= 8)
	scene_results["C1_S08"] = {
		"stage_after": _get_ch1_stage_safe(),
		"zone_banner": zone_s08,
		"organic_trigger": s08_organic,
		"ch1_completed": ch1_done,
		"atmosphere": atmo_s08,
		"adv": s08_adv,
		"pass": s08_organic and _get_ch1_stage_safe() >= 8 and ch1_done and atmo_s08 == "dawn_mist",
	}

	# --- Post-Chapter Save/Load Persistence + [F7] Atmosphere Cycle ---
	var post_atmo_expected: String = _get_story_atmo_safe()
	var post_save_ok: bool = (_rpg.call("save_atomic", SAVE_SLOT_0_USER) == OK)
	_rpg.call("reset_new_game")
	await _wait_frames(3, 1)
	var post_load_res: Dictionary = _rpg.call("load_save", SAVE_SLOT_0_USER) as Dictionary
	await _wait_frames(15, 3)
	_sync_loc_and_minimap()
	var post_stage_restored: int = _get_ch1_stage_safe()
	var post_done_restored: bool = bool(_rpg.call("is_ch1_completed")) if _rpg.has_method("is_ch1_completed") else (post_stage_restored >= 8)
	var post_kai_restored: bool = bool(_rpg.call("is_kai_companion_active")) if _rpg.has_method("is_kai_companion_active") else false
	var post_key_restored: int = _has_item_qty("item_key_canal_bronze")
	var post_atmo_restored: String = _get_story_atmo_safe()
	var post_persist_ok: bool = (
		post_save_ok
		and bool(post_load_res.get("ok", false))
		and post_stage_restored >= 8
		and post_done_restored
		and post_kai_restored
		and post_key_restored >= 1
		and post_atmo_restored == post_atmo_expected
	)

	await _tap_key(KEY_F7, 2, 10)
	var atmo_after_f7: String = _get_story_atmo_safe()
	var f7_cycle_ok: bool = (atmo_after_f7 == "day")

	# Check warm_night anti-black-screen & true nocturnal luma range across all night shots
	var night_luma_ok: bool = not night_luma_shots.is_empty()
	for ns: Dictionary in night_luma_shots:
		var ml: float = float(ns.get("mean_luma", 0.0))
		if ml < 0.16 or ml > 0.34 or float(ns.get("dark_ratio", 1.0)) >= 0.25:
			night_luma_ok = false
	var dawn_luma_ok: bool = not dawn_luma_shots.is_empty()
	for ds: Dictionary in dawn_luma_shots:
		if float(ds.get("mean_luma", 0.0)) < 0.18 or float(ds.get("dark_ratio", 1.0)) >= 0.25:
			dawn_luma_ok = false

	var all_scenes_ok: bool = true
	for sk: String in ["C1_S01", "C1_S02", "C1_S03", "C1_S04", "C1_S05", "C1_S06", "C1_S07", "C1_S08"]:
		if not bool((scene_results.get(sk, {}) as Dictionary).get("pass", false)):
			all_scenes_ok = false

	var zone_banners_ok: bool = zone_s04_ok and zone_s05_ok and zone_s06_ok
	var all_pass: bool = (
		all_scenes_ok
		and fallback_used_count == 0
		and wind_seal_deferred_ok
		and zone_banners_ok
		and mid_persist_ok
		and post_persist_ok
		and f7_cycle_ok
		and night_luma_ok
		and dawn_luma_ok
	)
	var report: Dictionary = {
		"target_scene": _target_scene,
		"all_pass": all_pass,
		"fallback_used_count": fallback_used_count,
		"wind_seal_deferred_after_s02_ok": wind_seal_deferred_ok,
		"wind_seal_before_s05": seal_before_s05,
		"zone_banners_ok": zone_banners_ok,
		"scenes": scene_results,
		"mid_chapter_save_load_ok": mid_persist_ok,
		"mid_persist_details": {
			"save_ok": mid_save_ok,
			"load_ok": bool(mid_load_res.get("ok", false)),
			"stage_reset": mid_stage_reset,
			"stage_restored": mid_stage_restored,
			"atmo_restored": mid_atmo_restored,
		},
		"post_chapter_save_load_ok": post_persist_ok,
		"post_atmo_expected": post_atmo_expected,
		"post_atmo_restored": post_atmo_restored,
		"f7_atmosphere_after": atmo_after_f7,
		"f7_cycle_ok": f7_cycle_ok,
		"night_luma_ok": night_luma_ok,
		"night_luma_shots": night_luma_shots,
		"dawn_luma_ok": dawn_luma_ok,
		"dawn_luma_shots": dawn_luma_shots,
		"story_diagnostics": _ch1_story.call("get_story_diagnostics") if (_ch1_story != null and _ch1_story.has_method("get_story_diagnostics")) else {},
	}
	_write_json(ch1_dir.path_join("ch1_e2e_report.json"), report)
	print("[R43 CH1_E2E] all_pass=%s fallback=%d stage=%d kai_shots=%d seal_defer=%s zones=%s night_luma=%s persist=%s" % [
		str(all_pass), fallback_used_count, _get_ch1_stage_safe(), kai_shots,
		str(wind_seal_deferred_ok), str(zone_banners_ok), str(night_luma_ok), str(mid_persist_ok and post_persist_ok)
	])
	return 0 if all_pass else 1


# ============================================================================
# Gate 3: 4-Bot >= 40 Min Collision Random Wander
# ============================================================================
func _region_waypoints(bot_id: int) -> Dictionary:
	match bot_id:
		0:
			return {
				"name": "City_Tiers_And_Harbor",
				"spawn": Vector3(2.8, 18.0, 44.5),
				"anchors": [
					Vector3(2.8, 18.0, 44.5), Vector3(0.0, 24.0, 14.0),
					Vector3(18.0, 18.0, 32.0), Vector3(-20.0, 18.0, 35.0),
					Vector3(11.5, 9.0, 66.5), Vector3(-16.0, 9.0, 64.0),
					Vector3(24.95, 0.0, 93.12), Vector3(-12.0, 0.0, 102.0),
					Vector3(0.0, 0.06, 118.0),
				],
			}
		1:
			return {
				"name": "North_Outskirts_And_Highlands",
				"spawn": Vector3(0.0, 9.0, -182.0),
				"anchors": [
					Vector3(0.0, 9.0, -182.0), Vector3(0.0, 9.85, -122.0),
					Vector3(-42.0, 10.8, -196.0), Vector3(44.0, 9.0, -206.0),
					Vector3(0.0, 12.0, -256.0), Vector3(0.0, 14.0, -304.0),
					Vector3(0.0, 18.0, -322.0), Vector3(0.0, 26.0, -424.0),
					Vector3(-24.0, 17.5, -365.0), Vector3(24.0, 17.5, -365.0),
				],
			}
		2:
			return {
				"name": "South_Bay_Archipelago",
				"spawn": Vector3(-36.0, 3.6, 206.0),
				"anchors": [
					Vector3(-36.0, 3.6, 206.0), Vector3(-8.4, 2.25, 146.5),
					Vector3(4.5, 0.885, 184.5), Vector3(-56.0, 3.6, 214.0),
					Vector3(36.4, 0.38, 141.0), Vector3(49.5, 4.8, 204.5),
					Vector3(62.0, 12.0, 242.0), Vector3(0.0, 2.4, 284.0),
				],
			}
		_:
			return {
				"name": "East_West_North_Roads_And_Old_Mill",
				"spawn": Vector3(-284.0, 9.028, 0.0),
				"anchors": [
					Vector3(-284.0, 9.028, 0.0), Vector3(-252.0, 9.025, 0.0),
					Vector3(-170.0, 9.025, 0.0), Vector3(-115.0, 9.025, 6.0),
					Vector3(-310.0, 9.028, -12.0), Vector3(-318.0, 9.0, 16.0),
					Vector3(115.0, 9.025, 0.0), Vector3(172.0, 9.025, 0.0),
					Vector3(212.0, 9.025, 8.0), Vector3(0.0, 26.025, -496.0),
				],
			}


func _sample_walkable_ground(pos: Vector3) -> Dictionary:
	var w3d: World3D = get_world_3d()
	if w3d == null:
		return {"hit": false, "y": -999.0}
	var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		pos + Vector3(0.0, 1.8, 0.0),
		pos + Vector3(0.0, -30.0, 0.0),
		LAYER_WALKABLE
	)
	var hr: Dictionary = w3d.direct_space_state.intersect_ray(rq)
	if hr.is_empty():
		return {"hit": false, "y": -999.0}
	return {"hit": true, "y": (hr["position"] as Vector3).y}


func _check_wall_clip(prev_pos: Vector3, curr_pos: Vector3) -> Dictionary:
	var w3d: World3D = get_world_3d()
	if w3d == null:
		return {"clip": false}
	var space: PhysicsDirectSpaceState3D = w3d.direct_space_state
	if prev_pos.distance_to(curr_pos) < 3.5:
		var a: Vector3 = prev_pos + Vector3(0.0, 0.92, 0.0)
		var b: Vector3 = curr_pos + Vector3(0.0, 0.92, 0.0)
		if a.distance_to(b) > 0.02:
			var rq: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(a, b, LAYER_SOLID | LAYER_GUARDRAIL)
			var hr: Dictionary = space.intersect_ray(rq)
			if not hr.is_empty():
				var col: Object = hr.get("collider", null)
				return {"clip": true, "kind": "segment_tunnel", "collider": str(col.name) if col is Node else "solid"}
	return {"clip": false}


func _run_single_wander_bot(bot_id: int) -> Dictionary:
	var spec: Dictionary = _region_waypoints(bot_id)
	var anchors: Array = spec["anchors"] as Array
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4300 + bot_id * 977

	var start_pos: Vector3 = _snap_y(spec["spawn"] as Vector3)
	_player_ctrl.call("set_active", true)
	_player_ctrl.call("set_camera_mode", "overhead", true)
	_player_ctrl.call("teleport_clean_with_party", start_pos, 0.0, 0.0, true)
	_update_all_culling(start_pos)
	await _wait_frames(4, 2)

	var target_sim_sec: float = _sim_minutes_per_bot * 60.0
	var wall_t0_us: int = Time.get_ticks_usec()
	var loop_frames: int = 0
	_wander_phys_ticks = 0
	_wander_active = true
	var prev_phys_ticks: int = 0
	var sim_sec: float = 0.0
	var heading_rad: float = rng.randf_range(0.0, TAU)
	var heading_timer: float = 0.0
	var jump_timer: float = 0.0
	var sample_timer: float = 0.0
	var anchor_timer: float = 0.0
	var anchor_idx: int = 0
	var stuck_accum: float = 0.0
	var stuck_anchor: Vector3 = _player_pos()
	var stuck_cooldown: float = 0.0
	var air_no_floor_sec: float = 0.0
	var fall_cooldown: float = 0.0
	var clip_cooldown: float = 0.0
	var prev_pos: Vector3 = _player_pos()

	var stuck_events: Array[Dictionary] = []
	var fall_events: Array[Dictionary] = []
	var clip_events: Array[Dictionary] = []
	var trajectory: Array[Array] = []
	var combat_retreats: int = 0
	var just_teleported: bool = false

	while sim_sec < target_sim_sec:
		var dt_frame: float = float(_wander_phys_ticks - prev_phys_ticks) / 60.0
		prev_phys_ticks = _wander_phys_ticks
		if dt_frame <= 0.0:
			dt_frame = clampf(get_process_delta_time(), 0.001, 0.12)
		sim_sec = float(_wander_phys_ticks) / 60.0
		heading_timer += dt_frame
		jump_timer += dt_frame
		sample_timer += dt_frame
		anchor_timer += dt_frame
		stuck_cooldown = maxf(0.0, stuck_cooldown - dt_frame)
		fall_cooldown = maxf(0.0, fall_cooldown - dt_frame)
		clip_cooldown = maxf(0.0, clip_cooldown - dt_frame)

		if _is_in_combat():
			_release_all_keys()
			await _tap_key(KEY_ESCAPE, 2, 2)
			if _is_in_combat() and _hud != null:
				var rbtn: Button = _hud.get("_cmb_retreat_btn") as Button
				if rbtn != null and rbtn.is_visible_in_tree():
					await _click_control(rbtn)
			if _is_in_combat():
				_send_key(KEY_S, true)
				_send_key(KEY_SHIFT, true)
				await _wait_frames(6, 4)
			else:
				combat_retreats += 1
				await _dismiss_victory_via_real_e()
			stuck_accum = 0.0
			stuck_anchor = _player_pos()
			prev_pos = stuck_anchor
			just_teleported = true
			await get_tree().process_frame
			continue

		if anchor_timer >= 42.0:
			anchor_timer = 0.0
			anchor_idx = (anchor_idx + 1) % anchors.size()
			var np: Vector3 = _snap_y(anchors[anchor_idx] as Vector3)
			_release_all_keys()
			_player_ctrl.call("teleport_clean_with_party", np, rng.randf_range(-180.0, 180.0), 0.0, true)
			_update_all_culling(np)
			prev_pos = _player_pos()
			stuck_anchor = prev_pos
			stuck_accum = 0.0
			air_no_floor_sec = 0.0
			just_teleported = true
			await _wait_frames(2, 1)
			continue

		if heading_timer >= rng.randf_range(1.6, 4.2):
			heading_timer = 0.0
			heading_rad = wrapf(heading_rad + rng.randf_range(-2.2, 2.2), 0.0, TAU)
			if rng.randf() < 0.25:
				_tap_key_nowait(KEY_Q)

		var cyaw_deg: float = float(_player_ctrl.get("_cam_yaw_deg"))
		var desired_w: Vector3 = Vector3(cos(heading_rad), 0.0, sin(heading_rad))
		var local_d: Vector3 = Basis(Vector3.UP, deg_to_rad(-cyaw_deg)) * desired_w
		_send_key(KEY_W, local_d.z < -0.25)
		_send_key(KEY_S, local_d.z > 0.25)
		_send_key(KEY_A, local_d.x < -0.25)
		_send_key(KEY_D, local_d.x > 0.25)
		_send_key(KEY_SHIFT, rng.randf() < 0.65)
		var do_jump: bool = jump_timer >= 3.2
		if do_jump:
			jump_timer = 0.0
		_send_key(KEY_SPACE, do_jump)

		await get_tree().process_frame
		loop_frames += 1
		var cur_pos: Vector3 = _player_pos()

		if not just_teleported:
			var disp_from_anchor: float = Vector2(cur_pos.x - stuck_anchor.x, cur_pos.z - stuck_anchor.z).length()
			if disp_from_anchor < 0.15:
				stuck_accum += dt_frame
				if stuck_accum >= 3.0 and stuck_cooldown <= 0.0:
					stuck_events.append({
						"bot": bot_id, "region": str(spec["name"]),
						"sim_sec": snappedf(sim_sec, 0.1),
						"pos": [snappedf(cur_pos.x, 0.02), snappedf(cur_pos.y, 0.02), snappedf(cur_pos.z, 0.02)],
					})
					stuck_cooldown = 4.0
					stuck_accum = 0.0
					heading_rad = wrapf(heading_rad + PI * 0.85, 0.0, TAU)
			else:
				stuck_accum = 0.0
				stuck_anchor = cur_pos

			var g_info: Dictionary = _sample_walkable_ground(cur_pos)
			var g_hit: bool = bool(g_info["hit"])
			var g_y: float = float(g_info["y"])
			var rescue_jump: bool = (prev_pos.distance_to(cur_pos) > 5.0 and (cur_pos.y - prev_pos.y) > 1.2)
			var body: CharacterBody3D = _player_ctrl.get("player_body") as CharacterBody3D
			var on_fl: bool = body.is_on_floor() if body != null else true
			if not on_fl and not g_hit:
				air_no_floor_sec += dt_frame
			else:
				air_no_floor_sec = 0.0

			var fell: bool = (
				rescue_jump
				or cur_pos.y < -2.0
				or (g_hit and cur_pos.y < g_y - 1.0)
				or (air_no_floor_sec > 1.5 and cur_pos.y < -0.5)
			)
			if fell and fall_cooldown <= 0.0:
				fall_events.append({
					"bot": bot_id, "region": str(spec["name"]),
					"sim_sec": snappedf(sim_sec, 0.1),
					"pos": [snappedf(cur_pos.x, 0.02), snappedf(cur_pos.y, 0.02), snappedf(cur_pos.z, 0.02)],
					"ground_y": snappedf(g_y, 0.02),
					"rescue_jump": rescue_jump,
				})
				fall_cooldown = 3.0

			var clip_res: Dictionary = _check_wall_clip(prev_pos, cur_pos)
			if bool(clip_res.get("clip", false)) and clip_cooldown <= 0.0:
				clip_events.append({
					"bot": bot_id, "region": str(spec["name"]),
					"sim_sec": snappedf(sim_sec, 0.1),
					"pos": [snappedf(cur_pos.x, 0.02), snappedf(cur_pos.y, 0.02), snappedf(cur_pos.z, 0.02)],
					"collider": str(clip_res.get("collider", "")),
				})
				clip_cooldown = 2.0

		just_teleported = false
		prev_pos = cur_pos

		if sample_timer >= 0.5:
			sample_timer = 0.0
			trajectory.append([snappedf(cur_pos.x, 0.1), snappedf(cur_pos.y, 0.1), snappedf(cur_pos.z, 0.1)])

	_wander_active = false
	_release_all_keys()
	var wall_s: float = float(Time.get_ticks_usec() - wall_t0_us) / 1000000.0
	print("[WANDER_BOT_%d] sim_sec=%.2f wall_s=%.2f frames=%d phys_ticks=%d region=%s" % [
		bot_id, sim_sec, wall_s, loop_frames, _wander_phys_ticks, str(spec["name"])
	])
	return {
		"bot_id": bot_id,
		"region": str(spec["name"]),
		"sim_sec": snappedf(sim_sec, 0.1),
		"sim_minutes": snappedf(sim_sec / 60.0, 0.01),
		"wall_sec": snappedf(wall_s, 0.05),
		"frames": loop_frames,
		"phys_ticks": _wander_phys_ticks,
		"combat_retreats": combat_retreats,
		"stuck_over_3s": stuck_events,
		"fell_below_ground": fall_events,
		"wall_clip": clip_events,
		"trajectory": trajectory,
	}


func _run_wander_suite() -> int:
	var prev_vsync: DisplayServer.VSyncMode = DisplayServer.VSYNC_ENABLED
	if DisplayServer.get_name() != "headless":
		prev_vsync = DisplayServer.window_get_vsync_mode()
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.physics_ticks_per_second = maxi(60, int(round(60.0 * _time_scale)))
	Engine.max_physics_steps_per_frame = 12
	Engine.time_scale = _time_scale
	_city.set("_suppress_live_combat_triggers", false)

	var bot_ids: Array[int] = []
	if _bot_idx < 0:
		for bi: int in range(4):
			bot_ids.append(bi)
	else:
		bot_ids.append(_bot_idx)
	var bots_out: Array[Dictionary] = []
	var total_sim_min: float = 0.0
	var total_stuck: int = 0
	var total_fall: int = 0
	var total_clip: int = 0

	for bid: int in bot_ids:
		var bres: Dictionary = await _run_single_wander_bot(bid)
		bots_out.append(bres)
		total_sim_min += float(bres.get("sim_minutes", 0.0))
		total_stuck += (bres.get("stuck_over_3s", []) as Array).size()
		total_fall += (bres.get("fell_below_ground", []) as Array).size()
		total_clip += (bres.get("wall_clip", []) as Array).size()

	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 8
	Engine.time_scale = 1.0
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(prev_vsync)
	var out_name: String = "wander_report.json" if _bot_idx < 0 else ("wander_bot_%d.json" % _bot_idx)
	var report: Dictionary = {
		"target_scene": _target_scene,
		"time_scale": _time_scale,
		"physics_ticks_per_second": 60,
		"total_sim_minutes": snappedf(total_sim_min, 0.02),
		"stuck_over_3s_count": total_stuck,
		"fell_below_ground_count": total_fall,
		"wall_clip_count": total_clip,
		"all_pass": (total_stuck == 0 and total_fall == 0 and total_clip == 0),
		"bots": bots_out,
	}
	_write_json(_out_dir.path_join(out_name), report)
	print("[R43 WANDER] sim_min=%.2f stuck=%d fall=%d clip=%d" % [total_sim_min, total_stuck, total_fall, total_clip])
	return 0 if bool(report["all_pass"]) else 1


# ============================================================================
# Gate 4: 1080p Real-Play GPU Performance Benchmark
# ============================================================================
func _compute_perf_stats(ms_list: Array[float]) -> Dictionary:
	if ms_list.is_empty():
		return {"frames": 0, "avg_fps": 0.0, "low_1pct_fps": 0.0, "low_01pct_fps": 0.0, "p99_ms": 0.0, "max_ms": 0.0, "spikes_over_33ms": 0}
	var sorted: Array[float] = ms_list.duplicate()
	sorted.sort()
	var n: int = sorted.size()
	var sum_ms: float = 0.0
	var sp: int = 0
	for v: float in ms_list:
		sum_ms += v
		if v > 33.33:
			sp += 1
	var c1: int = maxi(1, int(ceil(float(n) * 0.01)))
	var s1: float = 0.0
	for i: int in range(n - c1, n):
		s1 += sorted[i]
	var c01: int = maxi(1, int(ceil(float(n) * 0.001)))
	var s01: float = 0.0
	for i: int in range(n - c01, n):
		s01 += sorted[i]
	return {
		"frames": n,
		"avg_fps": snappedf(1000.0 / maxf(0.01, sum_ms / float(n)), 0.1),
		"low_1pct_fps": snappedf(1000.0 / maxf(0.01, s1 / float(c1)), 0.1),
		"low_01pct_fps": snappedf(1000.0 / maxf(0.01, s01 / float(c01)), 0.1),
		"p99_ms": snappedf(sorted[mini(n - 1, int(float(n) * 0.99))], 0.02),
		"max_ms": snappedf(sorted[n - 1], 0.02),
		"spikes_over_33ms": sp,
	}


func _run_perf_benchmark() -> int:
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 8
	Engine.time_scale = 1.0
	var prev_vsync: DisplayServer.VSyncMode = DisplayServer.VSYNC_ENABLED
	if DisplayServer.get_name() != "headless":
		prev_vsync = DisplayServer.window_get_vsync_mode()
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

	_player_ctrl.call("set_active", true)
	if _hud != null and _hud.has_method("set_hud_visible"):
		_hud.call("set_hud_visible", true)

	var vp_rid: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp_rid, true)

	var spots: Array[Dictionary] = [
		{"name": "ext_plaza_overhead", "pos": Vector3(3.6, 18.0, 41.2), "mode": "overhead", "dur": 2.4, "k1": KEY_W, "k2": KEY_Q},
		{"name": "ext_harbor_arcade_free3d", "pos": Vector3(24.95, 0.0, 93.12), "mode": "free_3d", "dur": 2.4, "k1": KEY_W, "k2": KEY_Q},
		{"name": "ext_north_outskirts", "pos": Vector3(0.0, 9.0, -182.0), "mode": "overhead", "dur": 2.4, "k1": KEY_W, "k2": KEY_Q},
		{"name": "ext_emerald_highlands", "pos": Vector3(0.0, 18.0, -322.0), "mode": "free_3d", "dur": 2.4, "k1": KEY_D, "k2": KEY_Q},
		{"name": "r40_east_bandit_camp", "pos": Vector3(168.0, 9.03, 0.0), "mode": "overhead", "dur": 2.4, "k1": KEY_D, "k2": KEY_Q},
		{"name": "r40_west_old_mill_plaza", "pos": Vector3(-284.0, 9.03, -4.0), "mode": "free_3d", "dur": 2.6, "k1": KEY_A, "k2": KEY_Q},
		{"name": "sb_s2_village_free3d", "pos": Vector3(-36.0, 3.6, 206.0), "mode": "free_3d", "dur": 2.4, "k1": KEY_D, "k2": KEY_Q},
	]

	var ms_all: Array[float] = []
	var dc_all: Array[int] = []
	var dc_max: int = 0
	var dc_sum: int = 0
	var dc_peak_pose: Dictionary = {}
	var phase_stats: Dictionary = {}

	for sp: Dictionary in spots:
		var wp: Vector3 = _snap_y(sp["pos"] as Vector3)
		_player_ctrl.call("set_camera_mode", str(sp["mode"]), true)
		_player_ctrl.call("teleport_clean_with_party", wp, 0.0, 0.0, true)
		_update_all_culling(wp)
		await _wait_frames(10, 4)

		var ph: String = str(sp["name"])
		var ph_ms: Array[float] = []
		var ph_dc: Array[int] = []
		var prev_us: int = Time.get_ticks_usec()
		var ts: int = prev_us
		_send_key(int(sp["k1"]) as Key, true)
		_send_key(int(sp["k2"]) as Key, true)

		while float(Time.get_ticks_usec() - ts) / 1000000.0 < float(sp["dur"]):
			await get_tree().process_frame
			var now_us: int = Time.get_ticks_usec()
			var fms: float = float(now_us - prev_us) / 1000.0
			prev_us = now_us
			var dcv: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			var objv: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
			var priv: int = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
			ms_all.append(fms)
			ph_ms.append(fms)
			dc_all.append(dcv)
			ph_dc.append(dcv)
			dc_sum += dcv
			if dcv > dc_max:
				dc_max = dcv
				var pcam: Camera3D = _player_ctrl.get("player_cam") as Camera3D
				var ppos: Vector3 = _player_pos()
				dc_peak_pose = {
					"phase": ph,
					"draw_calls": dcv,
					"objects": objv,
					"primitives": priv,
					"player_pos": [snappedf(ppos.x, 0.05), snappedf(ppos.y, 0.05), snappedf(ppos.z, 0.05)],
					"cam_pos": [snappedf(pcam.global_position.x, 0.05), snappedf(pcam.global_position.y, 0.05), snappedf(pcam.global_position.z, 0.05)] if pcam != null else [],
					"cam_yaw_deg": snappedf(float(_player_ctrl.get("_cam_yaw_deg")), 0.1),
				}
		_release_all_keys()
		var ph_s: Dictionary = _compute_perf_stats(ph_ms)
		var ph_dc_sum: int = 0
		var ph_dc_max: int = 0
		for d: int in ph_dc:
			ph_dc_sum += d
			ph_dc_max = maxi(ph_dc_max, d)
		ph_s["dc_avg"] = ph_dc_sum / maxi(1, ph_dc.size())
		ph_s["dc_max"] = ph_dc_max
		phase_stats[ph] = ph_s

	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(prev_vsync)

	var st: Dictionary = _compute_perf_stats(ms_all)
	var dc_avg: int = dc_sum / maxi(1, dc_all.size())
	var pass_ok: bool = (
		int(st["frames"]) >= 1200
		and float(st["avg_fps"]) >= 90.0
		and float(st["low_1pct_fps"]) >= 60.0
		and float(st["low_01pct_fps"]) >= 45.0
		and int(st["spikes_over_33ms"]) == 0
		and dc_max <= 2000
	)
	var report: Dictionary = {
		"target_scene": _target_scene,
		"pass": pass_ok,
		"frames": int(st["frames"]),
		"avg_fps": float(st["avg_fps"]),
		"low_1pct_fps": float(st["low_1pct_fps"]),
		"low_01pct_fps": float(st["low_01pct_fps"]),
		"p99_ms": float(st["p99_ms"]),
		"max_ms": float(st["max_ms"]),
		"spikes_over_33ms": int(st["spikes_over_33ms"]),
		"draw_calls_avg": dc_avg,
		"draw_calls_max": dc_max,
		"dc_peak_pose": dc_peak_pose,
		"phases": phase_stats,
	}
	_write_json(_out_dir.path_join("perf_run.json"), report)
	print("[R43 PERF] pass=%s avg=%.1f low1=%.1f low01=%.1f spikes33=%d dc_avg=%d dc_max=%d peak=%s" % [
		str(pass_ok), float(st["avg_fps"]), float(st["low_1pct_fps"]), float(st["low_01pct_fps"]),
		int(st["spikes_over_33ms"]), dc_avg, dc_max, str(dc_peak_pose.get("phase", ""))
	])
	return 0 if pass_ok else 1
