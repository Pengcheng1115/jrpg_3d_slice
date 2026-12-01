extends Node3D
class_name ExpCharsRunner

const OUTPUT_RES_DIR := "res://../deliverables/round2_final"
const TOON_SHADER_PATH := "res://shaders/jrpg_toon.gdshader"
const OUTLINE_SHADER_PATH := "res://shaders/jrpg_outline.gdshader"

const SHOT1_POS := Vector3(0.0, 2.00, 15.6)
const SHOT1_TARGET := Vector3(0.0, 1.15, 2.0)
const SHOT1_FOV := 34.0

const SHOT3_POS := Vector3(0.0, 1.75, 14.4)
const SHOT3_TARGET := Vector3(0.0, 1.05, 2.0)
const SHOT3_FOV := 34.0

var _stage_root: Node3D = null
var _units_root: Node3D = null
var _cam: Camera3D = null
var _hud_layer: CanvasLayer = null
var _badge_title: Label = null
var _badge_sub: Label = null
var _labels_layer: Control = null

var _only_shot: String = ""
var _interactive_mode: bool = false
var _active_label_records: Array[Dictionary] = []


func _ready() -> void:
	_parse_args()
	_ensure_1080p_window()
	_build_environment()
	_build_stage()
	_build_camera()
	_build_hud()

	_units_root = Node3D.new()
	_units_root.name = "ExperimentUnits"
	add_child(_units_root)

	if _interactive_mode:
		var s := _only_shot if not _only_shot.is_empty() else "exp01"
		_run_single_shot.call_deferred(s)
	else:
		_run_all_captures.call_deferred()


func _parse_args() -> void:
	var all_args := PackedStringArray()
	all_args.append_array(OS.get_cmdline_args())
	all_args.append_array(OS.get_cmdline_user_args())
	for arg in all_args:
		if arg == "--interactive":
			_interactive_mode = true
		elif arg.begins_with("--shot="):
			_only_shot = arg.substr("--shot=".length()).strip_edges().to_lower()


func _ensure_1080p_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if DisplayServer.window_get_size() != Vector2i(1920, 1080):
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_position(Vector2i(0, 0))
		DisplayServer.window_set_size(Vector2i(1920, 1080))


func _build_environment() -> void:
	SceneEnvironmentHelper.configure_lighting_and_sky(self)

	# Add subtle warm front fill so character faces & eyes read clearly in close-up
	var fill := DirectionalLight3D.new()
	fill.name = "ShowcaseFillLight"
	fill.rotation_degrees = Vector3(-24.0, -145.0, 0.0)
	fill.light_color = Color("#DDEEFF")
	fill.light_energy = 0.25
	fill.shadow_enabled = false
	add_child(fill)


func _build_stage() -> void:
	_stage_root = Node3D.new()
	_stage_root.name = "ShowcaseStage"
	add_child(_stage_root)

	# Meadow grass skirt so horizon is seamless
	var grass_mi := MeshInstance3D.new()
	grass_mi.name = "MeadowLawn"
	var grass_plane := PlaneMesh.new()
	grass_plane.size = Vector2(240.0, 240.0)
	grass_mi.mesh = grass_plane
	grass_mi.position = Vector3(0.0, -0.025, -20.0)
	var grass_mat := StandardMaterial3D.new()
	grass_mat.albedo_texture = _make_grass_texture()
	grass_mat.uv1_scale = Vector3(60.0, 60.0, 1.0)
	grass_mat.roughness = 0.94
	grass_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	grass_mi.material_override = grass_mat
	grass_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage_root.add_child(grass_mi)

	# Flagstone showcase deck with top strictly at y = 0.0
	var plaza_mi := MeshInstance3D.new()
	plaza_mi.name = "FlagstoneDeck"
	var plaza_box := BoxMesh.new()
	plaza_box.size = Vector3(24.0, 0.05, 14.0)
	plaza_mi.mesh = plaza_box
	plaza_mi.position = Vector3(0.0, -0.025, 0.0)
	var plaza_mat := StandardMaterial3D.new()
	plaza_mat.albedo_texture = _make_flagstone_texture()
	plaza_mat.uv1_scale = Vector3(8.0, 5.0, 1.0)
	plaza_mat.roughness = 0.90
	plaza_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	plaza_mi.material_override = plaza_mat
	plaza_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage_root.add_child(plaza_mi)

	# Subtle background KayKit forest trees framing the stage softly
	var tree_paths := [
		{"path": "res://assets/pack_compare/kaykit/nature/Tree_1_A_Color1.glb", "pos": Vector3(-8.5, 0.0, -5.2), "scale": 1.15},
		{"path": "res://assets/pack_compare/kaykit/nature/Tree_3_A_Color1.glb", "pos": Vector3(8.5, 0.0, -5.0), "scale": 1.10},
		{"path": "res://assets/pack_compare/kaykit/nature/Bush_3_A_Color1.glb", "pos": Vector3(-6.2, 0.0, -3.5), "scale": 1.0},
		{"path": "res://assets/pack_compare/kaykit/nature/Bush_1_A_Color1.glb", "pos": Vector3(6.4, 0.0, -3.6), "scale": 1.0},
	]
	for tp in tree_paths:
		if ResourceLoader.exists(tp["path"]):
			var packed := ResourceLoader.load(tp["path"]) as PackedScene
			if packed != null:
				var inst := packed.instantiate() as Node3D
				if inst != null:
					inst.position = tp["pos"]
					inst.scale = Vector3.ONE * float(tp["scale"])
					_stage_root.add_child(inst)
					MaterialStylizer.stylize_node(inst, "prop", true)


func _make_grass_texture() -> ImageTexture:
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var c0 := Color("#74B254")
	var c1 := Color("#6CA84D")
	var c2 := Color("#7EBC5D")
	for y in range(128):
		for x in range(128):
			var h := ((x * 73856093) ^ (y * 19349663)) & 255
			img.set_pixel(x, y, c1 if h < 65 else (c2 if h > 205 else c0))
	return ImageTexture.create_from_image(img)


func _make_flagstone_texture() -> ImageTexture:
	var w := 256
	var h := 256
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var tones := [Color("#CFC7B8"), Color("#C5BDB0"), Color("#D6CFC2"), Color("#C9C1B3")]
	var mortar := Color("#A39A8C")
	var rh := h / 4
	var cw := w / 4
	for y in range(h):
		var r := y / rh
		var offset := (cw / 2) if (r % 2 == 1) else 0
		var in_y := y % rh
		for x in range(w):
			var lx := (x + offset) % w
			var c := lx / cw
			var in_x := lx % cw
			if in_y < 2 or in_x < 2:
				img.set_pixel(x, y, mortar)
			else:
				img.set_pixel(x, y, tones[(r * 7 + c * 11) % tones.size()])
	return ImageTexture.create_from_image(img)


func _build_camera() -> void:
	_cam = Camera3D.new()
	_cam.name = "ExperimentCamera"
	_cam.current = true
	_cam.near = 0.1
	_cam.far = 200.0
	add_child(_cam)


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "ExperimentHUD"
	_hud_layer.layer = 10
	add_child(_hud_layer)

	var root_ctrl := Control.new()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if GameState != null and GameState.ui_theme != null:
		root_ctrl.theme = GameState.ui_theme
	_hud_layer.add_child(root_ctrl)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_TOP_LEFT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_top", 22)
	root_ctrl.add_child(margin)

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1412, 0.1137, 0.1020, 0.90) # #241D1A
	sb.border_color = Color("#E5AE3C")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", sb)
	margin.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	panel.add_child(vbox)

	_badge_title = Label.new()
	_badge_title.add_theme_font_size_override("font_size", 28)
	_badge_title.add_theme_color_override("font_color", Color("#FFD166"))
	vbox.add_child(_badge_title)

	_badge_sub = Label.new()
	_badge_sub.add_theme_font_size_override("font_size", 18)
	_badge_sub.add_theme_color_override("font_color", Color("#F3E9D2"))
	vbox.add_child(_badge_sub)

	_labels_layer = Control.new()
	_labels_layer.name = "BottomNameplates"
	_labels_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_labels_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(_labels_layer)


func _run_all_captures() -> void:
	var out_dir := ProjectSettings.globalize_path(OUTPUT_RES_DIR)
	DirAccess.make_dir_recursive_absolute(out_dir)

	if _only_shot.is_empty() or _only_shot == "exp01":
		await _run_single_shot("exp01")
		await _capture_png(out_dir.path_join("exp_01_five_character_variants.png"))

	if _only_shot.is_empty() or _only_shot == "exp03":
		await _run_single_shot("exp03")
		await _capture_png(out_dir.path_join("exp_03_quaternius_legacy_monsters_mix.png"))

	print("[EXP-CHARS] Capture sequence finished -> ", out_dir)
	get_tree().quit(0)


func _run_single_shot(shot_id: String) -> void:
	await _clear_units()
	if shot_id == "exp03":
		_cam.fov = SHOT3_FOV
		_cam.look_at_from_position(SHOT3_POS, SHOT3_TARGET, Vector3.UP)
		_badge_title.text = "实验三：Quaternius 旧版 CC0 怪物混用 KayKit 统一着色对比"
		_badge_sub.text = "统一着色器 jrpg_toon + 描边 jrpg_outline | 艾伦 vs KayKit 骷髅 vs Quaternius 史莱姆/蝙蝠 (0.90m / 1.05m)"
		var defs := [
			{"title": "艾伦 (v2)", "sub": "KayKit 主角 (~2.3m)", "path": "res://assets/chars_v2/v2_aren.glb", "x": -5.6},
			{"title": "骷髅战士", "sub": "KayKit 怪物", "path": "res://assets/monsters_v2/v2_skeleton_warrior.glb", "x": -2.8},
			{"title": "骷髅法师", "sub": "KayKit 怪物", "path": "res://assets/monsters_v2/v2_skeleton_mage.glb", "x": 0.0},
			{"title": "史莱姆 (0.90m)", "sub": "Quaternius 旧版 CC0", "path": "res://assets/monsters_v2/quat_legacy_slime.glb", "x": 2.8},
			{"title": "蝙蝠 (1.05m)", "sub": "Quaternius 旧版 CC0", "path": "res://assets/monsters_v2/quat_legacy_bat.glb", "x": 5.6},
		]
		_spawn_row(defs, 2.0)
	else:
		_cam.fov = SHOT1_FOV
		_cam.look_at_from_position(SHOT1_POS, SHOT1_TARGET, Vector3.UP)
		_badge_title.text = "实验一：KayKit 角色 3 种方法扩展与全员替换对比"
		_badge_sub.text = "原版 Knight 对照 + 5 名定制角色（去盔+脚本发型+重绘大眼五官+改色+跨角色组合）| 统一卡通着色器"
		var defs := [
			{"title": "原版 Knight", "sub": "KayKit 对照基准", "path": "res://assets/pack_compare/kaykit/characters/Knight.glb", "x": -6.0},
			{"title": "艾伦 (v2_aren)", "sub": "全部3法组合", "path": "res://assets/chars_v2/v2_aren.glb", "x": -3.6},
			{"title": "莉娜 (v2_lina)", "sub": "改色+双马尾+笑脸+杖", "path": "res://assets/chars_v2/v2_lina.glb", "x": -1.2},
			{"title": "巴隆 (v2_baron)", "sub": "跨角色重装+战锤", "path": "res://assets/chars_v2/v2_baron.glb", "x": 1.2},
			{"title": "莫里斯 (morris)", "sub": "白发胡须+橄榄袍+杖", "path": "res://assets/chars_v2/v2_npc_morris.glb", "x": 3.6},
			{"title": "米娅 (mia)", "sub": "双丸子头+围裙+面包篮", "path": "res://assets/chars_v2/v2_npc_mia.glb", "x": 6.0},
		]
		_spawn_row(defs, 2.0)

	await _wait_frames(8)
	await get_tree().create_timer(0.25).timeout
	_rebuild_projected_nameplates()
	await _wait_frames(4)


func _clear_units() -> void:
	for ch in _units_root.get_children():
		_units_root.remove_child(ch)
		ch.queue_free()
	for ch in _labels_layer.get_children():
		_labels_layer.remove_child(ch)
		ch.queue_free()
	_active_label_records.clear()
	await _wait_frames(2)


func _spawn_row(defs: Array, z_pos: float) -> void:
	for d in defs:
		var path: String = d["path"]
		if not ResourceLoader.exists(path):
			push_error("[EXP-CHARS] Missing model: " + path)
			continue
		var packed := ResourceLoader.load(path) as PackedScene
		if packed == null:
			push_error("[EXP-CHARS] Failed loading PackedScene: " + path)
			continue
		var inst := packed.instantiate() as Node3D
		if inst == null:
			continue

		var slot := Node3D.new()
		slot.position = Vector3(float(d["x"]), 0.0, z_pos)
		_units_root.add_child(slot)

		var box := PackCompareRunner.compute_hierarchy_aabb(inst)
		var cx := box.position.x + box.size.x * 0.5
		var cz := box.position.z + box.size.z * 0.5
		var min_y := box.position.y
		inst.position = Vector3(-cx, -min_y, -cz)
		slot.add_child(inst)

		MaterialStylizer.stylize_node(inst, "character", true)
		var ap := MaterialStylizer.setup_character_animations(inst, true)
		var played := ""
		if ap != null:
			var resolved := "Idle" if ap.has_animation("Idle") else MaterialStylizer.resolve_anim_name(ap, "idle")
			if ap.has_animation("idle"):
				resolved = "idle"
			if not resolved.is_empty():
				var anim := ap.get_animation(resolved)
				if anim != null:
					anim.loop_mode = Animation.LOOP_LINEAR
				ap.play(resolved)
				ap.seek(0.35, true)
				played = resolved
		print("[EXP-CHARS] Spawned %s | h=%.3fm | min_y=%.4f | anim=%s" % [
			d["title"], box.size.y, min_y, ("NONE" if played.is_empty() else played)
		])

		_active_label_records.append({
			"title": d["title"],
			"sub": d["sub"],
			"world_pos": Vector3(float(d["x"]), 0.0, z_pos + 0.58),
		})


func _rebuild_projected_nameplates() -> void:
	for ch in _labels_layer.get_children():
		ch.queue_free()

	for rec in _active_label_records:
		var wp: Vector3 = rec["world_pos"]
		if _cam.is_position_behind(wp):
			continue
		var sp := _cam.unproject_position(wp)

		var card := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.1412, 0.1137, 0.1020, 0.88)
		sb.border_color = Color("#E5AE3C")
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(6)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 5
		sb.content_margin_bottom = 5
		card.add_theme_stylebox_override("panel", sb)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 1)
		card.add_child(vb)

		var l1 := Label.new()
		l1.text = rec["title"]
		l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l1.add_theme_font_size_override("font_size", 20)
		l1.add_theme_color_override("font_color", Color("#FFD166"))
		vb.add_child(l1)

		var l2 := Label.new()
		l2.text = rec["sub"]
		l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l2.add_theme_font_size_override("font_size", 14)
		l2.add_theme_color_override("font_color", Color("#F3E9D2"))
		vb.add_child(l2)

		_labels_layer.add_child(card)
		var sz := card.get_combined_minimum_size()
		card.position = Vector2(sp.x - sz.x * 0.5, sp.y + 8.0)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _capture_png(abs_path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		push_error("[EXP-CHARS] Null viewport image for " + abs_path)
		return
	var err := img.save_png(abs_path)
	if err != OK:
		push_error("[EXP-CHARS] Failed saving PNG: %s (err=%d)" % [abs_path, err])
		return
	print("[EXP-CHARS] Saved %dx%d -> %s" % [img.get_width(), img.get_height(), abs_path])
