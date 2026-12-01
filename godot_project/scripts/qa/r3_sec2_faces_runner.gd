extends Node3D
class_name R3Sec2FacesRunner

const DELIVERABLES_DIR := "res://../deliverables/round3"
const CHAR_DEFS := [
	{"id": "v2_aren", "cn": "艾伦 Aren", "head_y": 1.60},
	{"id": "v2_lina", "cn": "莉娜 Lina", "head_y": 1.56},
	{"id": "v2_baron", "cn": "巴隆 Baron", "head_y": 1.60},
	{"id": "v2_npc_morris", "cn": "莫里斯 Morris", "head_y": 1.56},
	{"id": "v2_npc_mia", "cn": "米娅 Mia", "head_y": 1.56},
]
const EXPR_NAMES := ["0 普通 Neutral", "1 笑 Happy", "2 惊讶 Surprised", "3 生气 Angry"]

var _use_staged: bool = false
var _mode: String = "portraits" # portraits | matrix | dialogue | all | final_all
var _cam: Camera3D = null
var _units_root: Node3D = null
var _hud_layer: CanvasLayer = null
var _title_lbl: Label = null
var _sub_lbl: Label = null
var _cards_layer: Control = null
var _active_cards: Array[Dictionary] = []
var _fallback_toon_shader: Shader = null


func _ready() -> void:
	_parse_args()
	_ensure_window()
	_build_environment()
	_build_stage()
	_build_camera()
	_build_hud()

	_units_root = Node3D.new()
	_units_root.name = "FaceShowcaseUnits"
	add_child(_units_root)

	_run_captures.call_deferred()


func _parse_args() -> void:
	var all_args := PackedStringArray()
	all_args.append_array(OS.get_cmdline_args())
	all_args.append_array(OS.get_cmdline_user_args())
	for arg in all_args:
		if arg == "--staged":
			_use_staged = true
		elif arg.begins_with("--mode="):
			_mode = arg.substr("--mode=".length()).strip_edges().to_lower()


func _ensure_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if DisplayServer.window_get_size() != Vector2i(1920, 1080):
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		DisplayServer.window_set_position(Vector2i(0, 0))
		DisplayServer.window_set_size(Vector2i(1920, 1080))


func _build_environment() -> void:
	SceneEnvironmentHelper.configure_lighting_and_sky(self, false)
	var fill := DirectionalLight3D.new()
	fill.name = "PortraitSoftFill"
	fill.rotation_degrees = Vector3(-18.0, -155.0, 0.0)
	fill.light_color = Color("#FFF4E6")
	fill.light_energy = 0.28
	fill.shadow_enabled = false
	add_child(fill)


func _build_stage() -> void:
	var deck := MeshInstance3D.new()
	deck.name = "ShowcaseDeck"
	var box := BoxMesh.new()
	box.size = Vector3(36.0, 0.06, 20.0)
	deck.mesh = box
	deck.position = Vector3(0.0, -0.03, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#C9BFA8")
	mat.roughness = 0.92
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	deck.material_override = mat
	deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(deck)

	var grass := MeshInstance3D.new()
	grass.name = "MeadowBackdrop"
	var plane := PlaneMesh.new()
	plane.size = Vector2(200.0, 200.0)
	grass.mesh = plane
	grass.position = Vector3(0.0, -0.04, -30.0)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color("#72AE52")
	gmat.roughness = 0.95
	gmat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	grass.material_override = gmat
	grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(grass)


func _build_camera() -> void:
	_cam = Camera3D.new()
	_cam.name = "PortraitCamera"
	_cam.current = true
	_cam.near = 0.1
	_cam.far = 160.0
	add_child(_cam)


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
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
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_top", 18)
	root_ctrl.add_child(margin)

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1412, 0.1137, 0.1020, 0.90)
	sb.border_color = Color("#E5AE3C")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", sb)
	margin.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	panel.add_child(vbox)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 24)
	_title_lbl.add_theme_color_override("font_color", Color("#FFD166"))
	vbox.add_child(_title_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.add_theme_font_size_override("font_size", 16)
	_sub_lbl.add_theme_color_override("font_color", Color("#F3E9D2"))
	vbox.add_child(_sub_lbl)

	_cards_layer = Control.new()
	_cards_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cards_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ctrl.add_child(_cards_layer)


func _model_base_dir() -> String:
	return "res://assets/chars_v2_staged" if _use_staged else "res://assets/chars_v2"


func _apply_character_style_and_expr(inst: Node, expr_idx: int) -> void:
	MaterialStylizer.stylize_node(inst, "character", true)
	# Ensure face atlas expression offset works both once @render-cam updates jrpg_toon.gdshader
	# AND during isolated staging previews (without modifying jrpg_toon.gdshader on disk).
	var has_atlas_param := _shader_has_face_atlas_param()
	_set_face_expr_recursive(inst, expr_idx, has_atlas_param)


func _shader_has_face_atlas_param() -> bool:
	var s := load("res://shaders/jrpg_toon.gdshader") as Shader
	if s == null:
		return false
	for u in s.get_shader_uniform_list():
		if str(u.get("name", "")) == "enable_face_atlas":
			return true
	return false


func _ensure_staging_fallback_shader() -> Shader:
	if _fallback_toon_shader != null:
		return _fallback_toon_shader
	var base_code := FileAccess.get_file_as_string("res://shaders/jrpg_toon.gdshader")
	# Inject staging-only uniform + Row 3 UV shift into an in-memory duplicate shader if not yet merged
	base_code = base_code.replace(
		"uniform vec2 uv_scale = vec2(1.0, 1.0);",
		"uniform vec2 uv_scale = vec2(1.0, 1.0);\nuniform bool enable_face_atlas = false;\nuniform int face_expr_index : hint_range(0, 3) = 0;"
	)
	base_code = base_code.replace(
		"vec4 tex = texture(albedo_tex, UV * uv_scale);",
		"vec2 sample_uv = UV * uv_scale;\n\tif (enable_face_atlas && sample_uv.y > 0.752 && sample_uv.x < 0.25) {\n\t\tsample_uv.x += float(clamp(face_expr_index, 0, 3)) * 0.25;\n\t}\n\tvec4 tex = texture(albedo_tex, sample_uv);"
	)
	_fallback_toon_shader = Shader.new()
	_fallback_toon_shader.code = base_code
	return _fallback_toon_shader


func _set_face_expr_recursive(node: Node, expr_idx: int, shader_ready: bool) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for s_idx in range(mi.get_surface_override_material_count()):
			var mat := mi.get_surface_override_material(s_idx)
			if mat is ShaderMaterial:
				var sm := mat as ShaderMaterial
				if not shader_ready and expr_idx != 0:
					sm.shader = _ensure_staging_fallback_shader()
				sm.set_shader_parameter("enable_face_atlas", true)
				sm.set_shader_parameter("face_expr_index", clampi(expr_idx, 0, 3))
	for ch in node.get_children():
		_set_face_expr_recursive(ch, expr_idx, shader_ready)


func _clear_units() -> void:
	for ch in _units_root.get_children():
		_units_root.remove_child(ch)
		ch.queue_free()
	for ch in _cards_layer.get_children():
		_cards_layer.remove_child(ch)
		ch.queue_free()
	_active_cards.clear()
	await _wait_frames(3)


func _spawn_char(char_id: String, pos: Vector3, expr_idx: int, yaw_deg: float = 0.0) -> Node3D:
	var path := _model_base_dir().path_join(char_id + ".glb")
	if not ResourceLoader.exists(path):
		push_error("[R3-FACES] Missing glb: " + path)
		return null
	var packed := ResourceLoader.load(path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	var slot := Node3D.new()
	slot.position = pos
	slot.rotation_degrees.y = yaw_deg
	_units_root.add_child(slot)

	var box := PackCompareRunner.compute_hierarchy_aabb(inst)
	var cx := box.position.x + box.size.x * 0.5
	var cz := box.position.z + box.size.z * 0.5
	inst.position = Vector3(-cx, -box.position.y, -cz)
	slot.add_child(inst)

	_apply_character_style_and_expr(inst, expr_idx)
	var ap := MaterialStylizer.setup_character_animations(inst, true)
	if ap != null:
		var anim_name := "idle" if ap.has_animation("idle") else MaterialStylizer.resolve_anim_name(ap, "idle")
		if not anim_name.is_empty():
			ap.play(anim_name)
			ap.seek(0.25, true)
	return slot


func _run_captures() -> void:
	var out_dir := ProjectSettings.globalize_path(DELIVERABLES_DIR)
	DirAccess.make_dir_recursive_absolute(out_dir)

	if _mode in ["portraits", "all", "final_all"]:
		await _capture_five_closeups(out_dir)
	if _mode in ["matrix", "all", "final_all"]:
		await _capture_expression_matrix(out_dir)
	if _mode in ["dialogue", "final_all"]:
		await _capture_dialogue_switch(out_dir)

	print("[R3-FACES] Finished captures -> ", out_dir)
	get_tree().quit(0)


func _capture_five_closeups(out_dir: String) -> void:
	await _clear_units()
	_cam.fov = 25.0
	_cam.look_at_from_position(Vector3(0.0, 1.66, 10.6), Vector3(0.0, 1.38, 0.0), Vector3.UP)
	var tag := " (STAGING PREVIEW)" if _use_staged else ""
	_title_lbl.text = "第三轮 Section 2：五名角色 Nano Banana 2048x2048 脸部精修特写" + tag
	_sub_lbl.text = "Tile 0 普通表情 | 无方框色差接缝 + 软化鼻尖 + 3档卡通着色与细描边"

	var xs := [-3.1, -1.55, 0.0, 1.55, 3.1]
	for i in range(CHAR_DEFS.size()):
		var cd: Dictionary = CHAR_DEFS[i]
		_spawn_char(cd["id"], Vector3(xs[i], 0.0, 0.0), 0, 0.0)
		_active_cards.append({
			"text": cd["cn"],
			"world_pos": Vector3(xs[i], 0.02, 0.65),
		})

	await _wait_frames(8)
	_rebuild_cards()
	await _wait_frames(4)
	var fname := "r3_sec2_staging_closeups.png" if _use_staged else "r3_sec2_five_characters_face_closeups.png"
	var img := await _grab_viewport_image()
	if img != null:
		img.save_png(out_dir.path_join(fname))
		print("[R3-FACES] Saved closeups: ", out_dir.path_join(fname))


func _capture_expression_matrix(out_dir: String) -> void:
	# Render 5 crisp horizontal portrait strips (1 per character, 4 expressions side-by-side)
	# and stitch them vertically into a high-clarity 1920x2200 5x4 expression matrix!
	var row_imgs: Array[Image] = []
	for cd in CHAR_DEFS:
		await _clear_units()
		_cam.fov = 22.0
		var head_y := float(cd["head_y"])
		_cam.look_at_from_position(Vector3(0.10, head_y + 0.04, 8.8), Vector3(0.10, head_y - 0.06, 0.0), Vector3.UP)
		_title_lbl.text = cd["cn"]
		_sub_lbl.text = "4-Expression Atlas"

		var xs := [-1.45, -0.25, 0.95, 2.15]
		for e_idx in range(4):
			_spawn_char(cd["id"], Vector3(xs[e_idx], 0.0, 0.0), e_idx, 0.0)
			_active_cards.append({
				"text": EXPR_NAMES[e_idx],
				"world_pos": Vector3(xs[e_idx], head_y - 0.56, 0.35),
			})
		await _wait_frames(8)
		_rebuild_cards()
		await _wait_frames(4)
		var full_img := await _grab_viewport_image()
		if full_img != null:
			var fmt := full_img.get_format()
			var band := Image.create(1920, 440, false, fmt)
			band.fill(Color("#1F1916"))
			band.blit_rect(full_img, Rect2i(0, 305, 1920, 440), Vector2i(0, 0))
			band.blit_rect(full_img, Rect2i(20, 14, 300, 82), Vector2i(14, 14))
			row_imgs.append(band)

	if row_imgs.size() == 5:
		var total_h := 440 * 5
		var mat_img := Image.create(1920, total_h, false, row_imgs[0].get_format())
		for r_i in range(5):
			mat_img.blit_rect(row_imgs[r_i], Rect2i(0, 0, 1920, 440), Vector2i(0, r_i * 440))
		var fname := "r3_sec2_staging_matrix_5x4.png" if _use_staged else "r3_sec2_expression_matrix_5x4.png"
		mat_img.save_png(out_dir.path_join(fname))
		print("[R3-FACES] Saved 5x4 matrix (%dx%d): %s" % [mat_img.get_width(), mat_img.get_height(), out_dir.path_join(fname)])


func _capture_dialogue_switch(out_dir: String) -> void:
	# Render 6 real in-game Town dialogue push-in frames (Morris lines 1/2/3 & Mia lines 1/3/4)
	# proving per-line facial expression switching in TownController + MaterialStylizer!
	await _clear_units()
	_title_lbl.text = "第三轮 Section 2：晨风镇实机对话逐句切换表情特写 (Town Dialogue Expression Switch)"
	_sub_lbl.text = "上排：镇长莫里斯 第1句[1 笑] -> 第2句[0 普通] -> 第3句[2 惊讶]   |   下排：少女米娅 第1句[1 笑] -> 第3句[2 惊讶] -> 第4句[3 生气]"
	await _wait_frames(3)
	var header_snap := await _grab_viewport_image()
	var header_strip := Image.create(1920, 88, false, header_snap.get_format())
	header_strip.fill(Color("#1A1412"))
	header_strip.blit_rect(header_snap, Rect2i(16, 12, 980, 74), Vector2i(16, 7))

	# Hide staging environment & HUD while real TownController runs
	_hud_layer.visible = false
	_cam.current = false
	for ch in get_children():
		if ch != _units_root and ch != _hud_layer and ch != _cam:
			if ch is Node3D:
				(ch as Node3D).visible = false

	var packed := ResourceLoader.load("res://scenes/town/town_scene.tscn") as PackedScene
	var town := packed.instantiate() as TownController
	add_child(town)
	await get_tree().create_timer(0.85).timeout

	var frames: Array[Image] = []

	# 1. Morris: lines 1 (expr=1 笑), 2 (expr=0 普通), 3 (expr=2 惊讶)
	var mp := Vector3(1.55, town.get_terrain_height(1.55, 7.65), 7.65)
	town.player.global_position = mp
	town.player.face_toward_point(Vector3(2.8, 0.0, 6.6))
	town.start_dialogue_by_id("morris")
	await get_tree().create_timer(1.0).timeout
	frames.append(await _grab_viewport_image()) # Morris line 1: expr 1 (笑)

	town.advance_dialogue()
	await get_tree().create_timer(0.35).timeout
	frames.append(await _grab_viewport_image()) # Morris line 2: expr 0 (普通)

	town.advance_dialogue()
	await get_tree().create_timer(0.35).timeout
	frames.append(await _grab_viewport_image()) # Morris line 3: expr 2 (惊讶)

	town.close_dialogue()
	await get_tree().create_timer(0.35).timeout

	# 2. Mia: lines 1 (expr=1 笑), 3 (expr=2 惊讶), 4 (expr=3 生气)
	var miap := Vector3(10.35, town.get_terrain_height(10.35, 12.65), 12.65)
	town.player.global_position = miap
	town.player.face_toward_point(Vector3(12.0, 0.0, 12.8))
	town.start_dialogue_by_id("mia")
	await get_tree().create_timer(1.0).timeout
	frames.append(await _grab_viewport_image()) # Mia line 1: expr 1 (笑)

	town.advance_dialogue()
	await get_tree().create_timer(0.25).timeout
	town.advance_dialogue()
	await get_tree().create_timer(0.35).timeout
	frames.append(await _grab_viewport_image()) # Mia line 3: expr 2 (惊讶)

	town.advance_dialogue()
	await get_tree().create_timer(0.35).timeout
	frames.append(await _grab_viewport_image()) # Mia line 4: expr 3 (生气)

	town.close_dialogue()
	town.queue_free()

	if frames.size() == 6:
		var cw := 800
		var ch_h := 450
		var gap := 12
		var out_w := cw * 3 + gap * 4
		var out_h := 96 + ch_h * 2 + gap * 3
		var comp := Image.create(out_w, out_h, false, frames[0].get_format())
		comp.fill(Color("#1A1412"))
		comp.blit_rect(header_strip, Rect2i(0, 0, 1920, 88), Vector2i(12, 6))
		for idx in range(6):
			var row := idx / 3
			var col := idx % 3
			var scaled := frames[idx].duplicate()
			scaled.resize(cw, ch_h, Image.INTERPOLATE_LANCZOS)
			var dx := gap + col * (cw + gap)
			var dy := 96 + gap + row * (ch_h + gap)
			comp.blit_rect(scaled, Rect2i(0, 0, cw, ch_h), Vector2i(dx, dy))
		var out_path := out_dir.path_join("r3_sec2_dialogue_expression_switch.png")
		comp.save_png(out_path)
		print("[R3-FACES] Saved dialogue expression switch (%dx%d): %s" % [out_w, out_h, out_path])


func _rebuild_cards() -> void:
	for ch in _cards_layer.get_children():
		ch.queue_free()
	for c in _active_cards:
		var wp: Vector3 = c["world_pos"]
		if _cam.is_position_behind(wp):
			continue
		var sp := _cam.unproject_position(wp)
		var panel := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.1412, 0.1137, 0.1020, 0.88)
		sb.border_color = Color("#E5AE3C")
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(6)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 4
		sb.content_margin_bottom = 4
		panel.add_theme_stylebox_override("panel", sb)
		var lbl := Label.new()
		lbl.text = c["text"]
		lbl.add_theme_font_size_override("font_size", 18)
		lbl.add_theme_color_override("font_color", Color("#FFD166"))
		panel.add_child(lbl)
		_cards_layer.add_child(panel)
		var sz := panel.get_combined_minimum_size()
		panel.position = Vector2(sp.x - sz.x * 0.5, sp.y)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _grab_viewport_image() -> Image:
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()
