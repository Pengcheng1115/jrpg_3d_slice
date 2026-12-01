extends Node3D
class_name R3ArenCompare

const OLD_AREN_PATH := "res://assets/chars_v2/v2_aren.glb"
const NEW_AREN_PATH := "res://assets/chars_v3/v3_aren_ai.glb"
const OUT_DIR_RES := "res://../deliverables/round3"
const SCRATCH_DIR_RES := "res://../scratch/r3_aren_checks"

const GAMEPLAY_CAM_DIST := 8.0
const GAMEPLAY_CAM_PITCH_DEG := -28.0
const GAMEPLAY_CAM_FOV := 40.0

const CLOSEUP_CAM_POS := Vector3(0.0, 1.22, 2.30)
const CLOSEUP_CAM_TARGET := Vector3(0.0, 1.10, 0.0)
const CLOSEUP_CAM_FOV := 34.0

const CHAR_SCALE := 0.74
const CHAR_X_OFFSET := 0.58

var _cam: Camera3D = null
var _hud_layer: CanvasLayer = null
var _labels_layer: Control = null
var _status_lbl: Label = null
var _label_entries: Array[Dictionary] = []

var _old_node: Node3D = null
var _new_node: Node3D = null
var _old_ap: AnimationPlayer = null
var _new_ap: AnimationPlayer = null

var _mode: String = "stills"  # stills | video | anim_check | interactive
var _video_time: float = 0.0
var _video_phase: String = ""
var _video_done: bool = false


func _ready() -> void:
	_parse_args()
	_ensure_1080p_window()
	get_viewport().msaa_3d = Viewport.MSAA_4X

	SceneEnvironmentHelper.configure_lighting_and_sky(self, false)
	_build_camera()
	_build_hamlet_stage()
	_build_hud()
	_spawn_aren_pair()

	if _mode == "video":
		_set_pair_anim("idle", true)
		set_process(true)
	elif _mode == "anim_check":
		set_process(false)
		_run_anim_checks.call_deferred()
	elif _mode == "stills":
		set_process(false)
		_run_still_captures.call_deferred()
	else:
		_set_pair_anim("idle", true)
		_apply_gameplay_cam()
		set_process(true)


func _parse_args() -> void:
	var all_args := PackedStringArray()
	all_args.append_array(OS.get_cmdline_args())
	all_args.append_array(OS.get_cmdline_user_args())
	for arg in all_args:
		if arg == "--video":
			_mode = "video"
		elif arg == "--anim-check":
			_mode = "anim_check"
		elif arg == "--interactive":
			_mode = "interactive"


func _ensure_1080p_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if DisplayServer.window_get_size() != Vector2i(1920, 1080):
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_position(Vector2i(0, 0))
		DisplayServer.window_set_size(Vector2i(1920, 1080))


func _build_camera() -> void:
	_cam = Camera3D.new()
	_cam.name = "R3CompareCamera"
	_cam.current = true
	_cam.near = 0.1
	_cam.far = 220.0
	add_child(_cam)
	_apply_gameplay_cam()


func _build_hamlet_stage() -> void:
	# Reuse real Morningwind Hamlet Terrain3D 4-layer ground + cobblestone plaza
	var pads: Array[Dictionary] = [{"pos": Vector3.ZERO, "pad_radius": 14.0}]
	TerrainBuilder.build_terrain(self, 0, _cam, pads)

	# Subtle Morningwind Hamlet framing props behind characters (well outside 2.30m/8.0m overlap)
	var bg_props := [
		{"path": "res://assets/kaykit_library/hexagon_buildings/building_home_B_red.glb", "pos": Vector3(-7.8, 0.0, -9.2), "yaw": 32.0, "scl": 4.2, "preset": "building", "tone": "default"},
		{"path": "res://assets/kaykit_library/hexagon_buildings/building_tavern_red.glb", "pos": Vector3(8.4, 0.0, -10.5), "yaw": -28.0, "scl": 4.2, "preset": "building", "tone": "default"},
		{"path": "res://assets/kaykit_library/forest_nature/Tree_1_A_Color1.glb", "pos": Vector3(-4.2, 0.0, -7.8), "yaw": 20.0, "scl": 1.05, "preset": "prop", "tone": "default"},
		{"path": "res://assets/kaykit_library/forest_nature/Tree_3_A_Color1.glb", "pos": Vector3(4.5, 0.0, -8.2), "yaw": -35.0, "scl": 1.10, "preset": "prop", "tone": "default"},
		{"path": "res://assets/kaykit_library/tinytreats_props/park_bench.glb", "pos": Vector3(0.0, 0.0, -6.2), "yaw": 0.0, "scl": 0.88, "preset": "prop", "tone": "tinytreats"},
		{"path": "res://assets/kaykit_library/tinytreats_props/park_street_lantern.glb", "pos": Vector3(-2.6, 0.0, -5.2), "yaw": 25.0, "scl": 0.78, "preset": "prop", "tone": "tinytreats"},
		{"path": "res://assets/kaykit_library/tinytreats_props/park_street_lantern.glb", "pos": Vector3(2.6, 0.0, -5.2), "yaw": -25.0, "scl": 0.78, "preset": "prop", "tone": "tinytreats"},
	]
	for bp in bg_props:
		var path: String = bp["path"]
		if not ResourceLoader.exists(path):
			continue
		var packed := ResourceLoader.load(path) as PackedScene
		if packed == null:
			continue
		var inst := packed.instantiate() as Node3D
		if inst == null:
			continue
		var p: Vector3 = bp["pos"]
		p.y = TerrainBuilder.get_height_at(p.x, p.z, 0, pads)
		inst.position = p
		inst.rotation_degrees.y = float(bp["yaw"])
		inst.scale = Vector3.ONE * float(bp["scl"])
		add_child(inst)
		MaterialStylizer.stylize_node(inst, bp["preset"], true, bp["tone"])


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "R3CompareHUD"
	_hud_layer.layer = 10
	add_child(_hud_layer)

	var root_ctrl := Control.new()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.get("ui_theme") != null:
		root_ctrl.theme = gs.get("ui_theme")
	_hud_layer.add_child(root_ctrl)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_TOP_LEFT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_top", 22)
	root_ctrl.add_child(margin)

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1412, 0.1137, 0.1020, 0.90)
	sb.border_color = Color("#E5AE3C")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", sb)
	margin.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	panel.add_child(vb)

	var title := Label.new()
	title.text = "Round 3 Section 3：高精度 AI 艾伦 (15k-20k面 / 2048px) vs 旧版 KayKit 艾伦"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color("#FFD166"))
	vb.add_child(title)

	_status_lbl = Label.new()
	_status_lbl.text = "晨风镇实景光照 + 3段卡通着色器 + 0.0032m细描边 + 4x MSAA | KayKit 41骨 Rig_Medium"
	_status_lbl.add_theme_font_size_override("font_size", 17)
	_status_lbl.add_theme_color_override("font_color", Color("#F3E9D2"))
	vb.add_child(_status_lbl)

	_labels_layer = Control.new()
	_labels_layer.name = "Nameplates"
	_labels_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_labels_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(_labels_layer)


func _spawn_aren_pair() -> void:
	var defs := [
		{
			"key": "old",
			"title": "旧版艾伦 (v2_aren)",
			"sub": "KayKit 5,832 tris | Q版方身",
			"path": OLD_AREN_PATH,
			"x": -CHAR_X_OFFSET,
			"is_ai": false,
		},
		{
			"key": "new",
			"title": "新版 AI 艾伦 (v3_aren_ai)",
			"sub": "15k-20k tris | 原生 2048px 贴图",
			"path": NEW_AREN_PATH,
			"x": CHAR_X_OFFSET,
			"is_ai": true,
		},
	]

	for d in defs:
		var slot := Node3D.new()
		slot.name = "Slot_" + d["key"]
		slot.position = Vector3(float(d["x"]), 0.0, 0.0)
		add_child(slot)

		var path: String = d["path"]
		if not ResourceLoader.exists(path):
			push_warning("[R3_AREN_COMPARE] Missing GLB: " + path)
			continue
		var packed := ResourceLoader.load(path) as PackedScene
		if packed == null:
			push_error("[R3_AREN_COMPARE] Failed loading: " + path)
			continue
		var inst := packed.instantiate() as Node3D
		if inst == null:
			continue

		var box := _compute_hierarchy_aabb(inst)
		var cx := box.position.x + box.size.x * 0.5
		var cz := box.position.z + box.size.z * 0.5
		inst.scale = Vector3.ONE * CHAR_SCALE
		inst.position = Vector3(-cx * CHAR_SCALE, -box.position.y * CHAR_SCALE, -cz * CHAR_SCALE)
		slot.add_child(inst)

		var tone := "ai" if bool(d["is_ai"]) else "default"
		MaterialStylizer.stylize_node(inst, "character", true, tone)
		if d["key"] == "new":
			MaterialStylizer.enable_face_atlas(inst, false)
		var ap := MaterialStylizer.setup_character_animations(inst, true)

		if d["key"] == "old":
			_old_node = slot
			_old_ap = ap
		else:
			_new_node = slot
			_new_ap = ap

		var badge := _make_nameplate(d["title"], d["sub"], bool(d["is_ai"]))
		_labels_layer.add_child(badge)
		_label_entries.append({
			"ctrl": badge,
			"world_pos": Vector3(float(d["x"]), 0.0, 0.42),
		})
		print("[R3_AREN_COMPARE] Spawned %s | raw_h=%.3fm | scaled_h=%.3fm | anims=%d" % [
			d["key"], box.size.y, box.size.y * CHAR_SCALE, ap.get_animation_list().size() if ap != null else 0
		])


func _make_nameplate(title_str: String, sub_str: String, is_ai: bool) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.17, 0.24, 0.90) if is_ai else Color(0.1412, 0.1137, 0.1020, 0.90)
	sb.border_color = Color("#5BC0BE") if is_ai else Color("#E5AE3C")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	pc.add_theme_stylebox_override("panel", sb)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 1)
	pc.add_child(vb)

	var l1 := Label.new()
	l1.text = title_str
	l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l1.add_theme_font_size_override("font_size", 18)
	l1.add_theme_color_override("font_color", Color("#7EE8E5") if is_ai else Color("#FFD166"))
	vb.add_child(l1)

	var l2 := Label.new()
	l2.text = sub_str
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l2.add_theme_font_size_override("font_size", 13)
	l2.add_theme_color_override("font_color", Color("#F3E9D2"))
	vb.add_child(l2)
	return pc


func _set_pair_anim(anim_name: String, loop_on: bool) -> void:
	for ap_var in [_old_ap, _new_ap]:
		var ap := ap_var as AnimationPlayer
		if ap == null:
			continue
		var resolved := MaterialStylizer.resolve_anim_name(ap, anim_name)
		if resolved.is_empty():
			continue
		var res: Animation = ap.get_animation(resolved)
		if res != null:
			res.loop_mode = Animation.LOOP_LINEAR if loop_on else Animation.LOOP_NONE
		ap.play(resolved, 0.08)


func _seek_pair_anim(anim_name: String, time_sec: float) -> void:
	for ap_var in [_old_ap, _new_ap]:
		var ap := ap_var as AnimationPlayer
		if ap == null:
			continue
		var resolved := MaterialStylizer.resolve_anim_name(ap, anim_name)
		if resolved.is_empty():
			continue
		var res: Animation = ap.get_animation(resolved)
		if res != null:
			res.loop_mode = Animation.LOOP_LINEAR
		ap.play(resolved)
		ap.seek(time_sec, true)


func _apply_gameplay_cam() -> void:
	var pitch_rad := deg_to_rad(-GAMEPLAY_CAM_PITCH_DEG)
	var offset := Vector3(0.0, sin(pitch_rad) * GAMEPLAY_CAM_DIST, cos(pitch_rad) * GAMEPLAY_CAM_DIST)
	_cam.fov = GAMEPLAY_CAM_FOV
	_cam.global_position = Vector3(0.0, 1.05, 0.0) + offset
	_cam.rotation_degrees = Vector3(GAMEPLAY_CAM_PITCH_DEG, 0.0, 0.0)


func _apply_closeup_cam() -> void:
	_cam.fov = CLOSEUP_CAM_FOV
	_cam.look_at_from_position(CLOSEUP_CAM_POS, CLOSEUP_CAM_TARGET, Vector3.UP)


func _update_nameplate_positions() -> void:
	if _cam == null:
		return
	for item in _label_entries:
		var ctrl: Control = item["ctrl"]
		var wp: Vector3 = item["world_pos"]
		if _cam.is_position_behind(wp):
			ctrl.visible = false
		else:
			ctrl.visible = true
			var sp := _cam.unproject_position(wp)
			var sz := ctrl.get_combined_minimum_size()
			ctrl.position = Vector2(sp.x - sz.x * 0.5, clampf(sp.y + 6.0, 80.0, 1068.0 - sz.y))


func _process(delta: float) -> void:
	if _mode == "video" and not _video_done:
		_video_time += delta
		_step_video_timeline(_video_time)
	_update_nameplate_positions()


func _step_video_timeline(t: float) -> void:
	if t < 1.0:
		if _video_phase != "idle":
			_video_phase = "idle"
			_set_pair_anim("idle", true)
			_status_lbl.text = "当前动作：待机 Idle | 晨风镇实景光照 + 3段卡通 + 4x MSAA"
		_cam.fov = 36.0
		_cam.look_at_from_position(Vector3(0.0, 1.32, 3.25), Vector3(0.0, 0.94, 0.0), Vector3.UP)
	elif t < 4.6:
		if _video_phase != "walk":
			_video_phase = "walk"
			_set_pair_anim("walk", true)
			_status_lbl.text = "当前动作：行走循环 Walk (Walking_A) | 验证头部头发锁定与四肢权重"
		var u := (t - 1.0) / 3.6
		var yaw := deg_to_rad(-22.0 + 44.0 * u)
		var dist := 3.25
		_cam.fov = 36.0
		_cam.look_at_from_position(Vector3(sin(yaw) * dist, 1.34, cos(yaw) * dist), Vector3(0.0, 0.94, 0.0), Vector3.UP)
	elif t < 8.4:
		if _video_phase != "attack":
			_video_phase = "attack"
			_set_pair_anim("attack", true)
			_status_lbl.text = "当前动作：挥剑攻击 Attack (1H_Melee_Attack_Chop) | 验证剑槽跟随与无撕裂"
		var u := (t - 4.6) / 3.8
		var yaw := deg_to_rad(22.0 - 38.0 * u)
		var dist := 3.35
		_cam.fov = 36.0
		_cam.look_at_from_position(Vector3(sin(yaw) * dist, 1.34, cos(yaw) * dist), Vector3(0.0, 0.94, 0.0), Vector3.UP)
	elif t < 10.0:
		if _video_phase != "closeup":
			_video_phase = "closeup"
			_set_pair_anim("idle", true)
			_status_lbl.text = "近景对比：2.35m 特写 | AI 原生 2048px 贴图 vs KayKit 艾伦"
		var u := smoothstep(0.0, 1.0, (t - 8.4) / 1.6)
		var pos := Vector3(0.0, lerpf(1.30, CLOSEUP_CAM_POS.y, u), lerpf(3.15, CLOSEUP_CAM_POS.z, u))
		_cam.fov = lerpf(36.0, CLOSEUP_CAM_FOV, u)
		_cam.look_at_from_position(pos, Vector3(0.0, lerpf(0.95, CLOSEUP_CAM_TARGET.y, u), 0.0), Vector3.UP)
	else:
		_video_done = true
		print("[R3_AREN_COMPARE] Video timeline complete at t=%.2fs" % t)
		get_tree().quit(0)


func _run_still_captures() -> void:
	var out_dir := ProjectSettings.globalize_path(OUT_DIR_RES)
	DirAccess.make_dir_recursive_absolute(out_dir)

	# 1. Gameplay 8.0m camera comparison
	_seek_pair_anim("idle", 0.25)
	_apply_gameplay_cam()
	_status_lbl.text = "实机跟拍视角对比 (距离 8.0m / 俯角 -28° / FOV 40°) | 3段卡通 + 0.0032m细描边 + 4x MSAA"
	await _wait_frames(12)
	_update_nameplate_positions()
	await _wait_frames(4)
	await _save_viewport_png(out_dir.path_join("r3_sec3_aren_gameplay_cam_compare.png"))

	# 2. Dialogue close-up 2.30m comparison
	_seek_pair_anim("idle", 0.25)
	_apply_closeup_cam()
	_status_lbl.text = "对话特写视角对比 (距离 2.30m / FOV 34°) | AI 原生 2048x2048 贴图 vs KayKit 艾伦"
	await _wait_frames(10)
	_update_nameplate_positions()
	await _wait_frames(4)
	await _save_viewport_png(out_dir.path_join("r3_sec3_aren_dialogue_closeup_compare.png"))

	print("[R3_AREN_COMPARE] Still captures finished -> ", out_dir)
	get_tree().quit(0)


func _run_anim_checks() -> void:
	var scratch_dir := ProjectSettings.globalize_path(SCRATCH_DIR_RES)
	DirAccess.make_dir_recursive_absolute(scratch_dir)

	# Walk mid-stride check
	_seek_pair_anim("walk", 0.35)
	_cam.fov = 36.0
	_cam.look_at_from_position(Vector3(0.85, 1.30, 3.10), Vector3(0.0, 0.94, 0.0), Vector3.UP)
	_status_lbl.text = "动作质检：Walking_A / walk (t=0.35s)"
	await _wait_frames(8)
	_update_nameplate_positions()
	await _wait_frames(2)
	await _save_viewport_png(scratch_dir.path_join("check_walk.png"))

	# Attack chop mid-swing check
	_seek_pair_anim("attack", 0.32)
	_cam.fov = 36.0
	_cam.look_at_from_position(Vector3(-0.85, 1.32, 3.15), Vector3(0.0, 0.94, 0.0), Vector3.UP)
	_status_lbl.text = "动作质检：1H_Melee_Attack_Chop / attack (t=0.32s)"
	await _wait_frames(8)
	_update_nameplate_positions()
	await _wait_frames(2)
	await _save_viewport_png(scratch_dir.path_join("check_attack.png"))

	# Back view check (inspect back hair, cape, sword, grounding)
	_seek_pair_anim("idle", 0.15)
	_cam.fov = 36.0
	_cam.look_at_from_position(Vector3(0.0, 1.30, -2.85), Vector3(0.0, 0.98, 0.0), Vector3.UP)
	_status_lbl.text = "背面质检：Idle 后脑/斗篷/持剑角度"
	await _wait_frames(8)
	_update_nameplate_positions()
	await _wait_frames(2)
	await _save_viewport_png(scratch_dir.path_join("check_back.png"))

	print("[R3_AREN_COMPARE] Anim & back checks saved -> ", scratch_dir)
	get_tree().quit(0)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _compute_hierarchy_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var has_any := false
	var stack: Array[Dictionary] = [{"node": root, "xf": Transform3D.IDENTITY}]
	while not stack.is_empty():
		var entry: Dictionary = stack.pop_back()
		var cur: Node = entry["node"]
		var xf: Transform3D = entry["xf"]
		if cur is Node3D and cur != root:
			xf = xf * (cur as Node3D).transform
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				var transformed := xf * mi.mesh.get_aabb()
				if not has_any:
					result = transformed
					has_any = true
				else:
					result = result.merge(transformed)
		for ch in cur.get_children():
			stack.append({"node": ch, "xf": xf})
	return result


func _save_viewport_png(abs_path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var err := img.save_png(abs_path)
		print("[R3_AREN_COMPARE] Saved %dx%d -> %s (err=%d)" % [img.get_width(), img.get_height(), abs_path, err])
