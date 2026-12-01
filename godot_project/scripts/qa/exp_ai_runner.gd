extends Node3D
class_name ExpAIRunner

const OUTPUT_PNG_PATH := "res://../deliverables/round2_final/exp_02_ai_vs_kaykit_side_by_side.png"

const CAM_POS := Vector3(0.0, 4.55, 14.6)
const CAM_TARGET := Vector3(0.0, 1.55, -0.3)
const CAM_FOV := 42.0

var _cam: Camera3D = null
var _hud_layer: CanvasLayer = null
var _labels_layer: Control = null
var _interactive_mode: bool = false
var _label_entries: Array[Dictionary] = []


func _ready() -> void:
	_parse_args()
	_ensure_1080p_window()
	SceneEnvironmentHelper.configure_lighting_and_sky(self)
	_add_fill_light()
	_build_stage()
	_build_camera()
	_build_hud()
	_spawn_comparison_pairs()

	if not _interactive_mode:
		_capture_and_quit.call_deferred()


func _parse_args() -> void:
	var all_args := PackedStringArray()
	all_args.append_array(OS.get_cmdline_args())
	all_args.append_array(OS.get_cmdline_user_args())
	for arg in all_args:
		if arg == "--interactive":
			_interactive_mode = true


func _ensure_1080p_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if DisplayServer.window_get_size() != Vector2i(1920, 1080):
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_position(Vector2i(0, 0))
		DisplayServer.window_set_size(Vector2i(1920, 1080))


func _add_fill_light() -> void:
	var fill := DirectionalLight3D.new()
	fill.name = "ShowcaseFillLight"
	fill.rotation_degrees = Vector3(-24.0, -145.0, 0.0)
	fill.light_color = Color("#DDEEFF")
	fill.light_energy = 0.25
	fill.shadow_enabled = false
	add_child(fill)


func _build_stage() -> void:
	var stage := Node3D.new()
	stage.name = "AIStage"
	add_child(stage)

	# Surrounding meadow grass
	var grass_mi := MeshInstance3D.new()
	var grass_pm := PlaneMesh.new()
	grass_pm.size = Vector2(240.0, 240.0)
	grass_mi.mesh = grass_pm
	grass_mi.position = Vector3(0.0, -0.025, -20.0)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_texture = _make_grass_texture()
	gmat.uv1_scale = Vector3(60.0, 60.0, 1.0)
	gmat.roughness = 0.94
	gmat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	grass_mi.material_override = gmat
	grass_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(grass_mi)

	# Central flagstone comparison terrace (top strictly at y = 0.0)
	var plaza_mi := MeshInstance3D.new()
	var plaza_bm := BoxMesh.new()
	plaza_bm.size = Vector3(20.0, 0.05, 13.5)
	plaza_mi.mesh = plaza_bm
	plaza_mi.position = Vector3(0.0, -0.025, -0.3)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_texture = _make_flagstone_texture()
	pmat.uv1_scale = Vector3(7.0, 4.8, 1.0)
	pmat.roughness = 0.90
	pmat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	plaza_mi.material_override = pmat
	plaza_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(plaza_mi)

	# Subtle divider strips separating the 4 pairs
	var strip_mat := StandardMaterial3D.new()
	strip_mat.albedo_color = Color("#8E8577")
	strip_mat.roughness = 0.92
	var col_div := MeshInstance3D.new()
	var col_bm := BoxMesh.new()
	col_bm.size = Vector3(0.08, 0.02, 13.2)
	col_div.mesh = col_bm
	col_div.position = Vector3(0.0, 0.005, -0.3)
	col_div.material_override = strip_mat
	stage.add_child(col_div)

	var row_div := MeshInstance3D.new()
	var row_bm := BoxMesh.new()
	row_bm.size = Vector3(19.6, 0.02, 0.08)
	row_div.mesh = row_bm
	row_div.position = Vector3(0.0, 0.005, -0.25)
	row_div.material_override = strip_mat
	stage.add_child(row_div)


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
	_cam.name = "AICompareCamera"
	_cam.fov = CAM_FOV
	_cam.near = 0.1
	_cam.far = 200.0
	_cam.current = true
	add_child(_cam)
	_cam.look_at_from_position(CAM_POS, CAM_TARGET, Vector3.UP)


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "AICompareHUD"
	_hud_layer.layer = 10
	add_child(_hud_layer)

	var root_ctrl := Control.new()
	root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if GameState != null and GameState.ui_theme != null:
		root_ctrl.theme = GameState.ui_theme
	_hud_layer.add_child(root_ctrl)

	# Top-left title banner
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

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	panel.add_child(vb)

	var t_lbl := Label.new()
	t_lbl.text = "实验二：AI 3D 生成清理绑骨 vs KayKit 原生资产并排对比"
	t_lbl.add_theme_font_size_override("font_size", 28)
	t_lbl.add_theme_color_override("font_color", Color("#FFD166"))
	vb.add_child(t_lbl)

	var s_lbl := Label.new()
	s_lbl.text = "De-lighting 去暗斑 + 32色KayKit色板软量化 + 统一卡通描边 | 史莱姆(4骨) & 人形(41骨Rig_Medium) 实机动画中"
	s_lbl.add_theme_font_size_override("font_size", 18)
	s_lbl.add_theme_color_override("font_color", Color("#F3E9D2"))
	vb.add_child(s_lbl)

	_labels_layer = Control.new()
	_labels_layer.name = "ModelNameplates"
	_labels_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_labels_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(_labels_layer)


func _spawn_comparison_pairs() -> void:
	var entries := [
		# Back Row: Buildings (Left) & Trees (Right) - badges placed ABOVE roofs/canopies
		{
			"title": "AI 建筑",
			"sub": "减面/De-lit/32色",
			"is_ai": true,
			"path": "res://assets/ai_v2/ai_building_clean.glb",
			"pos": Vector3(-6.4, 0.0, -3.7),
			"yaw": 12.0,
			"target_h": 4.2,
			"preset": "building",
			"anim": "",
			"label_y": 4.65,
			"label_offset_z": 0.0,
		},
		{
			"title": "KayKit 建筑",
			"sub": "Hexagon Home_B",
			"is_ai": false,
			"path": "res://assets/pack_compare/kaykit/buildings/building_home_B_blue.glb",
			"pos": Vector3(-2.1, 0.0, -3.7),
			"yaw": -8.0,
			"target_h": 4.2,
			"preset": "building",
			"anim": "",
			"label_y": 4.65,
			"label_offset_z": 0.0,
		},
		{
			"title": "AI 树",
			"sub": "减面/De-lit/32色",
			"is_ai": true,
			"path": "res://assets/ai_v2/ai_tree_clean.glb",
			"pos": Vector3(2.1, 0.0, -3.7),
			"yaw": 8.0,
			"target_h": 4.16,
			"preset": "prop",
			"anim": "",
			"label_y": 4.65,
			"label_offset_z": 0.0,
		},
		{
			"title": "KayKit 树",
			"sub": "Tree_1_A_Color1",
			"is_ai": false,
			"path": "res://assets/pack_compare/kaykit/nature/Tree_1_A_Color1.glb",
			"pos": Vector3(6.2, 0.0, -3.7),
			"yaw": -15.0,
			"target_h": 4.16,
			"preset": "prop",
			"anim": "",
			"label_y": 4.65,
			"label_offset_z": 0.0,
		},
		# Front Row: Slime vs Skeleton (Left), AI Humanoid vs Knight (Right) - badges BELOW feet
		{
			"title": "AI 史莱姆",
			"sub": "4骨动画 (walk)",
			"is_ai": true,
			"path": "res://assets/ai_v2/ai_slime_clean.glb",
			"pos": Vector3(-5.6, 0.0, 2.8),
			"yaw": 14.0,
			"target_h": 0.90,
			"preset": "character",
			"anim": "walk",
			"label_y": 0.0,
			"label_offset_z": 0.85,
		},
		{
			"title": "KayKit 骷髅",
			"sub": "Skeleton_Warrior",
			"is_ai": false,
			"path": "res://assets/pack_compare/kaykit/monsters/Skeleton_Warrior.glb",
			"pos": Vector3(-2.1, 0.0, 2.8),
			"yaw": -10.0,
			"target_h": 0.0,
			"preset": "character",
			"anim": "Idle",
			"label_y": 0.0,
			"label_offset_z": 0.85,
		},
		{
			"title": "AI 人形",
			"sub": "41骨 (Walking_A)",
			"is_ai": true,
			"path": "res://assets/ai_v2/ai_humanoid_clean.glb",
			"pos": Vector3(2.1, 0.0, 2.8),
			"yaw": 10.0,
			"target_h": 2.28,
			"preset": "character",
			"anim": "Walking_A",
			"label_y": 0.0,
			"label_offset_z": 0.85,
		},
		{
			"title": "KayKit 骑士",
			"sub": "Knight (Walking_A)",
			"is_ai": false,
			"path": "res://assets/pack_compare/kaykit/characters/Knight.glb",
			"pos": Vector3(5.6, 0.0, 2.8),
			"yaw": -10.0,
			"target_h": 0.0,
			"preset": "character",
			"anim": "Walking_A",
			"label_y": 0.0,
			"label_offset_z": 0.85,
		},
	]

	for e in entries:
		var slot := Node3D.new()
		slot.position = e["pos"]
		slot.rotation_degrees.y = float(e["yaw"])
		add_child(slot)

		var path: String = e["path"]
		var is_ai: bool = bool(e["is_ai"])
		if ResourceLoader.exists(path):
			var packed := ResourceLoader.load(path) as PackedScene
			if packed != null:
				var inst := packed.instantiate() as Node3D
				if inst != null:
					var raw_box := PackCompareRunner.compute_hierarchy_aabb(inst)
					var th: float = float(e["target_h"])
					var s := 1.0
					if th > 0.05 and raw_box.size.y > 0.05:
						s = th / raw_box.size.y
					var cx := raw_box.position.x + raw_box.size.x * 0.5
					var cz := raw_box.position.z + raw_box.size.z * 0.5
					var holder := Node3D.new()
					holder.scale = Vector3.ONE * s
					holder.position = Vector3(-cx * s, -raw_box.position.y * s, -cz * s)
					slot.add_child(holder)
					holder.add_child(inst)

					var tone := "ai" if is_ai else "default"
					MaterialStylizer.stylize_node(inst, e["preset"], true, tone)
					var anim_req: String = e["anim"]
					if not anim_req.is_empty():
						var ap := MaterialStylizer.setup_character_animations(inst, e["preset"] == "character" and "slime" not in path)
						if ap != null:
							var chosen := MaterialStylizer.resolve_anim_name(ap, anim_req)
							if chosen.is_empty():
								var clips := ap.get_animation_list()
								if not clips.is_empty():
									chosen = clips[0]
							if not chosen.is_empty():
								var anim_res := ap.get_animation(chosen)
								if anim_res != null:
									anim_res.loop_mode = Animation.LOOP_LINEAR
								ap.play(chosen)
								ap.seek(0.42, true)
								print("[EXP_AI] Spawned %s | anim=%s | min_y=%.4f | h=%.3fm" % [
									e["title"], chosen, raw_box.position.y * s, raw_box.size.y * s
								])
		else:
			push_warning("[EXP_AI] Missing asset: " + path)

		var badge := _make_tag_badge(e["title"], e["sub"], is_ai)
		_labels_layer.add_child(badge)
		_label_entries.append({
			"ctrl": badge,
			"world_pos": Vector3(e["pos"].x, float(e["label_y"]), e["pos"].z + float(e["label_offset_z"])),
			"above": float(e["label_y"]) > 1.0,
		})


func _make_tag_badge(title_str: String, sub_str: String, is_ai: bool) -> PanelContainer:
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
	l1.add_theme_font_size_override("font_size", 19)
	l1.add_theme_color_override("font_color", Color("#7EE8E5") if is_ai else Color("#FFD166"))
	vb.add_child(l1)

	var l2 := Label.new()
	l2.text = sub_str
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l2.add_theme_font_size_override("font_size", 13)
	l2.add_theme_color_override("font_color", Color("#F3E9D2"))
	vb.add_child(l2)

	return pc


func _process(_delta: float) -> void:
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
			var y_off := (-sz.y - 6.0) if bool(item.get("above", false)) else 4.0
			ctrl.position = Vector2(sp.x - sz.x * 0.5, sp.y + y_off)


func _capture_and_quit() -> void:
	for _i in range(12):
		await get_tree().process_frame
	await get_tree().create_timer(0.25).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var abs_out := ProjectSettings.globalize_path(OUTPUT_PNG_PATH)
		DirAccess.make_dir_recursive_absolute(abs_out.get_base_dir())
		img.save_png(abs_out)
		print("[EXP_AI] Saved side-by-side comparison %dx%d -> %s" % [img.get_width(), img.get_height(), abs_out])
	get_tree().quit(0)
