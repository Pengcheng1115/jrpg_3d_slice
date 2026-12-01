extends R31UIHud
class_name R32UIHud

## Round 32 Style A UI HUD (Warm Oak & Parchment Storybook) for Seamless In-Place & XC2 Town.
## - Loads res://data/round32/r32_city_contract.json (rings, 7 buildings, 5 XC2 bridges).
## - Fixes top banner text to consistently use `晨风镇` (NEVER `晨风王都`).
## - Keeps circular minimap ALWAYS visible (both outdoors & inside seamless buildings/rooftops).
## - Disables/no-ops black-screen door fade in play mode (fade_alpha == 0.0 at all times).
## - Adds Warm-Oak & Gold Treasure Chest Progress Pill (`宝箱 0/15`) via set_chest_progress().
## - Updates [H] Help overlay rows and uses IME-immune physical_keycode handling.

const R32_CONTRACT_PATH: String = "res://data/round32/r32_city_contract.json"

const R32_HELP_ROWS := [
	["WASD", "移动 (Shift 冲刺 · Space 跳跃)"],
	["[V]", "俯视/自由3D"],
	["Q/R", "旋转 45°"],
	["右键拖拽", "旋转与大角度仰俯"],
	["滚轮", "广域缩放 (10~58m)"],
	["中键拖拽", "自由看全城 (C/Home 回中)"],
	["[E]", "对话/开宝箱"],
	["[B]", "行囊/装备"],
	["1-9,0", "快速传送"],
	["[H]", "帮助"],
]

const R32_COL_ESPRESSO: Color = Color("#3B2414")

var _chest_progress_panel: PanelContainer = null
var _chest_progress_hbox: HBoxContainer = null
var _chest_progress_icon: TextureRect = null
var _chest_progress_lbl: Label = null
var _sb_chest_pill: StyleBoxFlat = null
var _chests_opened: int = 0
var _chests_total: int = 15
var _chest_markers: Array[Dictionary] = []

var _r32_toast_panel: PanelContainer = null
var _r32_toast_lbl: Label = null
var _sb_r32_toast: StyleBoxFlat = null
var _r32_toast_tween: Tween = null
var _r32_toast_token: int = 0


func _ready() -> void:
	_cam_mode_label_zh = "HD-2D 广域俯视角"
	super._ready()
	_refresh_r32_help_rows()
	set_fade_alpha_instant(0.0)
	set_chest_progress(_chests_opened, _chests_total)
	if _cam_mode_lbl != null:
		_cam_mode_lbl.text = "视角 [V]：%s" % _cam_mode_label_zh
	_apply_layout()
	_sync_component_visibility()


func _build_ui() -> void:
	super._build_ui()

	if _fade_layer != null:
		_fade_layer.visible = false
	if _fade_rect != null:
		_fade_rect.color = Color(SEPIA_FADE_COLOR.r, SEPIA_FADE_COLOR.g, SEPIA_FADE_COLOR.b, 0.0)

	_sb_chest_pill = StyleBoxFlat.new()
	_sb_chest_pill.bg_color = Color("#422614")
	_sb_chest_pill.border_color = Color("#D9A84E")
	_sb_chest_pill.set_border_width_all(2)
	_sb_chest_pill.set_corner_radius_all(8)
	_sb_chest_pill.shadow_color = Color(0.08, 0.04, 0.02, 0.45)
	_sb_chest_pill.shadow_size = 3
	_sb_chest_pill.shadow_offset = Vector2(0.0, 2.0)

	_chest_progress_panel = PanelContainer.new()
	_chest_progress_panel.name = "TreasureChestProgressPill"
	_chest_progress_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chest_progress_panel.add_theme_stylebox_override("panel", _sb_chest_pill)
	_root.add_child(_chest_progress_panel)

	_chest_progress_hbox = HBoxContainer.new()
	_chest_progress_hbox.alignment = BoxContainer.ALIGNMENT_BEGIN
	_chest_progress_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chest_progress_panel.add_child(_chest_progress_hbox)

	_chest_progress_icon = TextureRect.new()
	_chest_progress_icon.texture = _build_chest_badge_texture()
	_chest_progress_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_chest_progress_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_chest_progress_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_chest_progress_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chest_progress_hbox.add_child(_chest_progress_icon)

	_chest_progress_lbl = Label.new()
	_chest_progress_lbl.text = "宝箱 %d/%d" % [_chests_opened, _chests_total]
	_chest_progress_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_chest_progress_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chest_progress_hbox.add_child(_chest_progress_lbl)

	_sb_r32_toast = StyleBoxFlat.new()
	_sb_r32_toast.bg_color = Color("#FAF0D6", 0.98)
	_sb_r32_toast.border_color = Color("#B87E28")
	_sb_r32_toast.set_border_width_all(2)
	_sb_r32_toast.set_corner_radius_all(9)
	_sb_r32_toast.shadow_color = Color(0.10, 0.05, 0.02, 0.38)
	_sb_r32_toast.shadow_size = 4
	_sb_r32_toast.shadow_offset = Vector2(0.0, 2.0)

	_r32_toast_panel = PanelContainer.new()
	_r32_toast_panel.name = "R32ParchmentToastPill"
	_r32_toast_panel.visible = false
	_r32_toast_panel.modulate.a = 0.0
	_r32_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_r32_toast_panel.add_theme_stylebox_override("panel", _sb_r32_toast)
	_root.add_child(_r32_toast_panel)

	_r32_toast_lbl = Label.new()
	_r32_toast_lbl.name = "R32ParchmentToastLabel"
	_r32_toast_lbl.text = ""
	_r32_toast_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_r32_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_r32_toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_r32_toast_panel.add_child(_r32_toast_lbl)


func _build_chest_badge_texture() -> ImageTexture:
	var img: Image = Image.create(20, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var col_rim: Color = Color("#F4C458")
	var col_wood: Color = Color("#8B4D20")
	var col_wood_dark: Color = Color("#592E11")
	var col_clasp: Color = Color("#FFF0A6")
	for y: int in range(2, 15):
		for x: int in range(1, 19):
			var is_border: bool = (x == 1 or x == 18 or y == 2 or y == 14)
			var is_band: bool = (x == 4 or x == 5 or x == 14 or x == 15 or y == 7)
			if is_border or is_band:
				img.set_pixel(x, y, col_rim)
			elif y < 7:
				img.set_pixel(x, y, col_wood)
			else:
				img.set_pixel(x, y, col_wood_dark)
	for y: int in range(6, 10):
		for x: int in range(9, 11):
			img.set_pixel(x, y, col_clasp)
	return ImageTexture.create_from_image(img)


func _load_layout_spec() -> void:
	_spec = {}
	_map_decks.clear()
	_map_bridges.clear()
	_map_stairs.clear()
	_map_buildings.clear()
	_map_doors.clear()
	_map_shops.clear()
	_map_npcs_static.clear()

	var raw: String = ""
	for cand: String in [R32_CONTRACT_PATH, R31_CONTRACT_PATH, R30_CONTRACT_PATH]:
		var abs_p: String = ProjectSettings.globalize_path(cand)
		if FileAccess.file_exists(abs_p):
			raw = FileAccess.get_file_as_string(abs_p)
		elif FileAccess.file_exists(cand):
			raw = FileAccess.get_file_as_string(cand)
		if not raw.is_empty():
			break

	if not raw.is_empty():
		var parsed: Variant = JSON.parse_string(raw)
		if parsed is Dictionary:
			_spec = parsed as Dictionary

	if _spec.is_empty():
		super._load_layout_spec()
		return

	var mb: Dictionary = _spec.get("minimap_bounds", {}) as Dictionary
	var max_x: float = absf(float(mb.get("max_x", 118.0)))
	var max_z: float = absf(float(mb.get("max_z", 118.0)))
	_r30_bound_r = maxf(114.0, maxf(max_x, max_z))

	var rings: Dictionary = _spec.get("rings", {}) as Dictionary
	_r30_crown_r = float(rings.get("crown_r", 29.0))
	_r30_upper_r1 = float(rings.get("upper_ring_r1", 60.0))
	_r30_mid_r1 = float(rings.get("mid_ring_r1", 92.0))
	_r30_harbor_r1 = float(rings.get("harbor_r1", 112.0))

	var lms: Dictionary = _spec.get("landmarks", {}) as Dictionary
	_fountain_xz = _arr_to_vec2(lms.get("fountain", [0.0, 18.0, 50.5]), Vector2(0.0, 50.5))
	_windmill_xz = _arr_to_vec2(lms.get("colossal_windmill", [18.5, 24.0, -14.0]), Vector2(18.5, -14.0))
	_r30_north_gate_xz = _arr_to_vec2(lms.get("north_gate", [0.0, 9.0, -89.5]), Vector2(0.0, -89.5))
	_r30_east_arena_xz = _arr_to_vec2(lms.get("east_arena", [73.0, 9.0, -26.0]), Vector2(73.0, -26.0))
	_r30_waterwheel_xz = _arr_to_vec2(lms.get("harbor_waterwheel_market", [50.0, 0.0, 88.0]), Vector2(50.0, 88.0))
	_r30_lighthouse_xz = _arr_to_vec2(lms.get("harbor_lighthouse", [-54.0, 0.0, 86.0]), Vector2(-54.0, 86.0))
	_r30_wf_spring_xz = _arr_to_vec2(lms.get("waterfall_spring", [-18.5, 24.0, 16.5]), Vector2(-18.5, 16.5))
	_r30_wf_plunge_xz = _arr_to_vec2(lms.get("waterfall_plunge", [-74.0, -0.7, 66.5]), Vector2(-74.0, 66.5))

	for st_v: Variant in [[90.0, 6.8], [-162.0, 5.0], [-18.0, 5.0]]:
		var sa: Array = st_v as Array
		var ar: float = deg_to_rad(float(sa[0]))
		var d: Vector2 = Vector2(cos(ar), sin(ar))
		_map_stairs.append({"p0": [d.x * 41.5, 18.0, d.y * 41.5], "p1": [d.x * 29.0, 24.0, d.y * 29.0], "width_m": float(sa[1])})

	for st_v: Variant in [[56.0, 6.0], [114.0, 6.0], [-48.0, 5.4], [-132.0, 5.4]]:
		var sa: Array = st_v as Array
		var ar: float = deg_to_rad(float(sa[0]))
		var d: Vector2 = Vector2(cos(ar), sin(ar))
		_map_stairs.append({"p0": [d.x * 76.0, 9.0, d.y * 76.0], "p1": [d.x * 60.0, 18.0, d.y * 60.0], "width_m": float(sa[1])})

	for st_v: Variant in [[96.0, 6.0], [44.0, 5.6]]:
		var sa: Array = st_v as Array
		var ar: float = deg_to_rad(float(sa[0]))
		var d: Vector2 = Vector2(cos(ar), sin(ar))
		_map_stairs.append({"p0": [d.x * 104.0, 0.0, d.y * 104.0], "p1": [d.x * 88.0, 9.0, d.y * 88.0], "width_m": float(sa[1])})

	var bridges_v: Variant = _spec.get("xc2_bridges", [])
	if bridges_v is Array:
		for br_v: Variant in (bridges_v as Array):
			if not (br_v is Dictionary):
				continue
			var br: Dictionary = br_v as Dictionary
			var p0_v: Variant = br.get("p0", null)
			var p1_v: Variant = br.get("p1", null)
			if not (p0_v is Array) or not (p1_v is Array):
				continue
			var bw: float = float(br.get("width_m", 3.2))
			if br.has("mid") and br["mid"] is Array:
				_map_bridges.append({"p0": p0_v, "p1": br["mid"], "width_m": bw})
				_map_bridges.append({"p0": br["mid"], "p1": p1_v, "width_m": bw})
			else:
				_map_bridges.append({"p0": p0_v, "p1": p1_v, "width_m": bw})

	var bldgs: Array = _spec.get("buildings", []) as Array
	for b_v: Variant in bldgs:
		if not (b_v is Dictionary):
			continue
		var bd: Dictionary = b_v as Dictionary
		var bid: String = str(bd.get("id", ""))
		var ca: Array = bd.get("center", [0.0, 0.0, 0.0]) as Array
		var sa: Array = bd.get("ext_size", bd.get("size", [18.0, 8.8, 15.0])) as Array
		var cx: float = float(ca[0])
		var cy: float = float(ca[1])
		var cz: float = float(ca[2])
		var bw: float = float(sa[0])
		var bd_z: float = float(sa[2])

		var yaw: float = 0.0
		if bd.has("face_target_xz"):
			var fa: Array = bd["face_target_xz"] as Array
			if fa.size() >= 2:
				yaw = rad_to_deg(atan2(float(fa[0]) - cx, float(fa[1]) - cz))
		elif bd.has("yaw_deg"):
			yaw = float(bd["yaw_deg"])
		else:
			yaw = rad_to_deg(atan2(-cx, -cz))

		var door_lz: float = float(bd.get("door_local_z", bd_z * 0.5))
		var door_world: Vector3 = Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(float(bd.get("door_x", 0.0)), 0.0, door_lz)
		var tier_tag: String = str(bd.get("tier", "+24m" if cy >= 22.0 else ("+18m" if cy >= 15.0 else ("+9m" if cy >= 6.0 else "0m"))))
		var is_slate: bool = bid in ["mia_bakery", "hawk_smithy", "alchemy_atelier", "windbell_chapel"]

		_map_buildings.append({
			"id": bid,
			"name_zh": str(bd.get("name_zh", "")),
			"x": cx,
			"z": cz,
			"w": bw,
			"d": bd_z,
			"yaw_deg": yaw,
			"door_x": cx + door_world.x,
			"door_z": cz + door_world.z,
			"tier": tier_tag,
			"slate": is_slate,
		})
		_map_doors.append({"pos": [cx + door_world.x, cy, cz + door_world.z], "id": bid})


func _draw_minimap_contents(canvas: Control) -> void:
	super._draw_minimap_contents(canvas)
	var sz: Vector2 = canvas.size
	if sz.x <= 4.0 or sz.y <= 4.0:
		return
	var center: Vector2 = sz * 0.5
	var r_inner: float = sz.x * 0.362
	var px_per_m: float = r_inner / _r30_bound_r

	for br: Dictionary in _map_bridges:
		var p0a: Array = br.get("p0", [0, 0, 0]) as Array
		var p1a: Array = br.get("p1", [0, 0, 0]) as Array
		var w0: Vector2 = Vector2(float(p0a[0]), float(p0a[2]))
		var w1: Vector2 = Vector2(float(p1a[0]), float(p1a[2]))
		var bw: float = float(br.get("width_m", 3.2))
		var bpoly: PackedVector2Array = _segment_box_to_screen_poly(w0, w1, bw, Vector2.ZERO, center, px_per_m)
		var bc: PackedVector2Array = _clip_poly_to_circle(bpoly, center, r_inner - 1.5)
		if bc.size() >= 3:
			canvas.draw_colored_polygon(bc, Color("#D8B172"))
			_draw_poly_outline(canvas, bc, Color("#5E3A1E"), 1.1)

	for ch: Dictionary in _chest_markers:
		if bool(ch.get("opened", false)):
			continue
		var cpos_v: Variant = ch.get("pos", null)
		if not (cpos_v is Vector3):
			continue
		var cp: Vector3 = cpos_v as Vector3
		var cpt: Vector2 = center + Vector2(cp.x, cp.z) * px_per_m
		if cpt.distance_to(center) <= r_inner - 3.0:
			canvas.draw_circle(cpt, 2.3, Color("#4A2B12"))
			canvas.draw_circle(cpt, 1.5, Color("#FFD84D"))


func set_chest_markers(chests: Array) -> void:
	_chest_markers.clear()
	for ch_v: Variant in chests:
		if ch_v is Dictionary:
			_chest_markers.append(ch_v as Dictionary)
	if _minimap_canvas != null:
		_minimap_canvas.queue_redraw()


func _refresh_r32_help_rows() -> void:
	if _help_rows_vbox != null:
		while _help_row_pairs.size() < R32_HELP_ROWS.size():
			var hb: HBoxContainer = HBoxContainer.new()
			hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_help_rows_vbox.add_child(hb)

			var k_lbl: Label = Label.new()
			k_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(k_lbl)

			var d_lbl: Label = Label.new()
			d_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			d_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			d_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(d_lbl)

			_help_row_pairs.append({"hbox": hb, "key_lbl": k_lbl, "desc_lbl": d_lbl})

	for i: int in range(R32_HELP_ROWS.size()):
		var pair: Dictionary = _help_row_pairs[i] as Dictionary
		var hbox: Control = pair.get("hbox", null) as Control
		if hbox != null:
			hbox.visible = true
		(pair["key_lbl"] as Label).text = str(R32_HELP_ROWS[i][0])
		(pair["desc_lbl"] as Label).text = str(R32_HELP_ROWS[i][1])

	for j: int in range(R32_HELP_ROWS.size(), _help_row_pairs.size()):
		var extra_pair: Dictionary = _help_row_pairs[j] as Dictionary
		var hbox: Control = extra_pair.get("hbox", null) as Control
		if hbox != null:
			hbox.visible = false


func _apply_layout() -> void:
	super._apply_layout()
	if _root == null:
		return
	var vp: Vector2 = _get_viewport_size_safe()
	var s: float = _scale_factor(vp)
	var margin: float = roundf(24.0 * s)

	if _help_expanded_panel != null:
		var help_w: float = roundf(468.0 * s)
		for pair_v: Variant in _help_row_pairs:
			var pair: Dictionary = pair_v as Dictionary
			var kl: Label = pair.get("key_lbl", null) as Label
			var dl: Label = pair.get("desc_lbl", null) as Label
			if kl != null:
				_style_label(kl, _font_num, roundi(16.0 * s), Color("#754418"))
			if dl != null:
				_style_label(dl, _font_ui, roundi(16.0 * s), COL_INK_DARK)
		_help_expanded_panel.custom_minimum_size = Vector2(help_w, 0.0)
		_help_expanded_panel.reset_size()
		var he_min: Vector2 = _help_expanded_panel.get_combined_minimum_size()
		_help_expanded_panel.size = Vector2(maxf(help_w, he_min.x), he_min.y)
		_help_expanded_panel.position = Vector2(
			vp.x - _help_expanded_panel.size.x - margin,
			vp.y - _help_expanded_panel.size.y - margin
		)

	_layout_r31_pills(s, margin)
	_layout_r32_toast()


func _layout_dialogue_and_prompt() -> void:
	super._layout_dialogue_and_prompt()
	var vp: Vector2 = _get_viewport_size_safe()
	var s: float = _scale_factor(vp)
	if _dlg_hint_lbl != null:
		_style_label(_dlg_hint_lbl, _font_ui, roundi(16.0 * s), R32_COL_ESPRESSO, false)
		_dlg_hint_lbl.add_theme_constant_override("outline_size", 0)


func _layout_r32_toast() -> void:
	if _r32_toast_panel == null or _r32_toast_lbl == null:
		return
	var vp: Vector2 = _get_viewport_size_safe()
	var s: float = _scale_factor(vp)
	var margin: float = roundf(24.0 * s)

	if _sb_r32_toast != null:
		_sb_r32_toast.content_margin_left = 20.0 * s
		_sb_r32_toast.content_margin_right = 20.0 * s
		_sb_r32_toast.content_margin_top = 10.0 * s
		_sb_r32_toast.content_margin_bottom = 11.0 * s

	_style_label(_r32_toast_lbl, _font_ui, roundi(18.0 * s), R32_COL_ESPRESSO, false)
	_r32_toast_lbl.add_theme_constant_override("outline_size", 0)
	_r32_toast_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_r32_toast_lbl.custom_minimum_size = Vector2.ZERO
	_r32_toast_panel.custom_minimum_size = Vector2(roundf(220.0 * s), roundf(44.0 * s))
	_r32_toast_panel.reset_size()

	var max_w: float = roundf(vp.x * 0.62)
	var t_min: Vector2 = _r32_toast_panel.get_combined_minimum_size()
	if t_min.x > max_w:
		_r32_toast_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_r32_toast_lbl.custom_minimum_size = Vector2(max_w - 44.0 * s, 0.0)
		_r32_toast_panel.reset_size()
		t_min = _r32_toast_panel.get_combined_minimum_size()

	var tw: float = clampf(t_min.x, roundf(220.0 * s), max_w)
	var th: float = maxf(t_min.y, roundf(44.0 * s))
	_r32_toast_panel.size = Vector2(tw, th)

	var reserved_br: float = get_bottom_right_reserved_height()
	var bottom_pad: float = maxf(margin, reserved_br + roundf(12.0 * s))
	_r32_toast_panel.position = Vector2(
		vp.x - tw - margin,
		maxf(margin, vp.y - th - bottom_pad)
	)


func _layout_r31_pills(s: float, margin: float) -> void:
	super._layout_r31_pills(s, margin)
	if _space_floor_lbl != null:
		_style_label(_space_floor_lbl, _font_ui, roundi(18.5 * s), R32_COL_ESPRESSO, false)
		_space_floor_lbl.add_theme_constant_override("outline_size", 0)
	if _sb_chest_pill != null:
		_sb_chest_pill.content_margin_left = 14.0 * s
		_sb_chest_pill.content_margin_right = 16.0 * s
		_sb_chest_pill.content_margin_top = 5.0 * s
		_sb_chest_pill.content_margin_bottom = 5.0 * s

	var cam_bot: float = 210.0 * s
	if _cam_mode_panel != null:
		var ch: float = _cam_mode_panel.size.y if _cam_mode_panel.size.y > 10.0 else 40.0 * s
		cam_bot = _cam_mode_panel.position.y + ch

	if _chest_progress_panel != null and _chest_progress_lbl != null:
		if _chest_progress_hbox != null:
			_chest_progress_hbox.add_theme_constant_override("separation", roundi(8.0 * s))
		if _chest_progress_icon != null:
			_chest_progress_icon.custom_minimum_size = Vector2(roundf(22.0 * s), roundf(18.0 * s))
		var complete: bool = (_chests_total > 0 and _chests_opened >= _chests_total)
		var txt_col: Color = Color("#FFF2A8") if complete else Color("#FFE69A")
		_style_label(_chest_progress_lbl, _font_ui, roundi(17.5 * s), txt_col, true)
		_chest_progress_panel.custom_minimum_size = Vector2(roundf(164.0 * s), roundf(36.0 * s))
		_chest_progress_panel.reset_size()
		var cp_min: Vector2 = _chest_progress_panel.get_combined_minimum_size()
		_chest_progress_panel.size = Vector2(maxf(roundf(164.0 * s), cp_min.x), maxf(roundf(36.0 * s), cp_min.y))
		_chest_progress_panel.position = Vector2(margin + 2.0 * s, cam_bot + 8.0 * s)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not _hud_visible or _showcase_preview:
		return
	if not (event is InputEventKey):
		return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	var kc: Key = kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode
	var vp: Viewport = get_viewport()

	if _elev_open:
		if kc == KEY_UP or kc == KEY_W:
			_move_elevator_focus(-1)
			if vp != null:
				vp.set_input_as_handled()
		elif kc == KEY_DOWN or kc == KEY_S:
			_move_elevator_focus(1)
			if vp != null:
				vp.set_input_as_handled()
		elif kc == KEY_ENTER or kc == KEY_KP_ENTER or kc == KEY_SPACE or kc == KEY_E:
			var chosen_stop: int = int(ELEV_FLOORS[_elev_focus_row]["stop_idx"])
			_confirm_elevator_stop(chosen_stop)
			if vp != null:
				vp.set_input_as_handled()
		elif kc == KEY_1:
			_confirm_elevator_stop(0)
			if vp != null:
				vp.set_input_as_handled()
		elif kc == KEY_2:
			_confirm_elevator_stop(1)
			if vp != null:
				vp.set_input_as_handled()
		elif kc == KEY_3:
			_confirm_elevator_stop(2)
			if vp != null:
				vp.set_input_as_handled()
		elif kc == KEY_ESCAPE:
			close_elevator_menu()
			elevator_menu_closed.emit()
			if vp != null:
				vp.set_input_as_handled()
		return

	if _dlg_open:
		var runner_active: bool = (
			_dialogue_runner_ref != null
			and is_instance_valid(_dialogue_runner_ref)
			and _dialogue_runner_ref.has_method("is_active")
			and bool(_dialogue_runner_ref.call("is_active"))
		)
		if not runner_active and Engine.get_process_frames() != _dlg_opened_frame:
			if kc in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
				advance_resident_dialogue()
				if vp != null:
					vp.set_input_as_handled()
			elif kc == KEY_ESCAPE:
				_resident_pages.clear()
				hide_dialogue()
				if vp != null:
					vp.set_input_as_handled()
		return

	if not handle_hotkeys_internally:
		return

	if kc == KEY_H:
		var shop_open: bool = _shop_ui_ref != null and is_instance_valid(_shop_ui_ref) and _shop_ui_ref.has_method("is_menu_open") and bool(_shop_ui_ref.call("is_menu_open"))
		if not shop_open:
			toggle_controls_help()
			if vp != null:
				vp.set_input_as_handled()
	elif kc == KEY_B:
		_trigger_bag_request()
		if vp != null:
			vp.set_input_as_handled()


# ---------------------------------------------------------------------------
# Zero Black-Screen Fade Overrides (Play Mode fade_alpha == 0.0 always)
# ---------------------------------------------------------------------------
func set_fade_alpha_instant(_a: float) -> void:
	super.set_fade_alpha_instant(0.0)


func fade_to_dark(_sec: float = 0.18) -> void:
	super.set_fade_alpha_instant(0.0)


func fade_to_clear(_sec: float = 0.22) -> void:
	super.set_fade_alpha_instant(0.0)


func play_fade_transition(
	mid_callback: Callable,
	_fade_out_sec: float = 0.18,
	_hold_sec: float = 0.05,
	_fade_in_sec: float = 0.22
) -> void:
	super.set_fade_alpha_instant(0.0)
	if mid_callback.is_valid():
		mid_callback.call()
	super.set_fade_alpha_instant(0.0)


func get_fade_alpha() -> float:
	if _fade_rect == null or _fade_layer == null or not _fade_layer.visible:
		return 0.0
	return _fade_rect.color.a


# ---------------------------------------------------------------------------
# Chest Progress Pill, Camera Mode Badge, Banner Sanitation & Always-On Minimap
# ---------------------------------------------------------------------------
func set_hud_visible(vis: bool) -> void:
	if not vis:
		clear_toast_instant()
	super.set_hud_visible(vis)


func set_active_town_refs(
	player_ctrl: Node,
	interaction_mgr: Node = null,
	links_builder: Node = null,
	shop_ui: Node = null
) -> void:
	super.set_active_town_refs(player_ctrl, interaction_mgr, links_builder, shop_ui)
	_patch_shop_ui_toast_style()


func _patch_shop_ui_toast_style() -> void:
	if _shop_ui_ref == null or not is_instance_valid(_shop_ui_ref):
		return
	var s_lbl_v: Variant = _shop_ui_ref.get("_toast_lbl")
	if s_lbl_v is Label:
		var s_lbl: Label = s_lbl_v as Label
		s_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		s_lbl.custom_minimum_size = Vector2.ZERO
		s_lbl.theme_type_variation = &""
		if _font_ui != null:
			s_lbl.add_theme_font_override("font", _font_ui)
		s_lbl.add_theme_font_size_override("font_size", 18)
		s_lbl.add_theme_color_override("font_color", R32_COL_ESPRESSO)
		s_lbl.add_theme_constant_override("outline_size", 0)


func _hide_shop_ui_toast() -> void:
	if _shop_ui_ref == null or not is_instance_valid(_shop_ui_ref):
		return
	var cur_tok: Variant = _shop_ui_ref.get("_toast_hide_token")
	if cur_tok is int:
		_shop_ui_ref.set("_toast_hide_token", int(cur_tok) + 1)
	var tw_v: Variant = _shop_ui_ref.get("_toast_tween")
	if tw_v is Tween and is_instance_valid(tw_v):
		(tw_v as Tween).kill()
	var tp_v: Variant = _shop_ui_ref.get("_toast_panel")
	if tp_v is Control and is_instance_valid(tp_v):
		var tp: Control = tp_v as Control
		tp.visible = false
		tp.modulate.a = 0.0


func clear_toast_instant() -> void:
	_r32_toast_token += 1
	if _r32_toast_tween != null and is_instance_valid(_r32_toast_tween):
		_r32_toast_tween.kill()
		_r32_toast_tween = null
	if _r32_toast_panel != null and is_instance_valid(_r32_toast_panel):
		_r32_toast_panel.visible = false
		_r32_toast_panel.modulate.a = 0.0
	if _r32_toast_lbl != null and is_instance_valid(_r32_toast_lbl):
		_r32_toast_lbl.text = ""
	_hide_shop_ui_toast()


func show_toast(msg: String, duration_sec: float = 2.6) -> void:
	_hide_shop_ui_toast()
	if _r32_toast_panel == null or _r32_toast_lbl == null:
		return
	var clean: String = msg.strip_edges()
	if clean.is_empty():
		clear_toast_instant()
		return
	_r32_toast_lbl.text = clean
	_layout_r32_toast()
	_r32_toast_panel.visible = _hud_visible
	if _r32_toast_tween != null and is_instance_valid(_r32_toast_tween):
		_r32_toast_tween.kill()
	_r32_toast_panel.modulate.a = 0.0
	_r32_toast_tween = create_tween()
	_r32_toast_tween.set_ignore_time_scale(true)
	_r32_toast_tween.tween_property(_r32_toast_panel, "modulate:a", 1.0, 0.14)

	_r32_toast_token += 1
	var my_token: int = _r32_toast_token
	var dur: float = maxf(0.4, duration_sec)
	if is_inside_tree():
		get_tree().create_timer(dur, true).timeout.connect(func():
			if my_token != _r32_toast_token or not is_instance_valid(self) or not is_instance_valid(_r32_toast_panel):
				return
			if _r32_toast_tween != null and is_instance_valid(_r32_toast_tween):
				_r32_toast_tween.kill()
			_r32_toast_tween = create_tween()
			_r32_toast_tween.set_ignore_time_scale(true)
			_r32_toast_tween.tween_property(_r32_toast_panel, "modulate:a", 0.0, 0.22)
			_r32_toast_tween.finished.connect(func():
				if my_token == _r32_toast_token and is_instance_valid(_r32_toast_panel):
					_r32_toast_panel.visible = false
			)
		)


func set_chest_progress(opened: int, total: int) -> void:
	_chests_opened = maxi(0, opened)
	_chests_total = maxi(0, total)
	if _chest_progress_lbl != null:
		_chest_progress_lbl.text = "宝箱 %d/%d" % [_chests_opened, _chests_total]
		var vp: Vector2 = _get_viewport_size_safe()
		var s: float = _scale_factor(vp)
		_layout_r31_pills(s, roundf(24.0 * s))
	_sync_component_visibility()


func get_chest_progress() -> Dictionary:
	return {"opened": _chests_opened, "total": _chests_total}


func set_camera_mode_badge(mode_name: String, label_zh: String) -> void:
	var clean_lbl: String = label_zh.strip_edges()
	var m_norm: String = mode_name.strip_edges().to_lower()
	if clean_lbl.is_empty():
		clean_lbl = "自由 3D（大仰俯角）" if m_norm == "free_3d" else "HD-2D 广域俯视角"
	super.set_camera_mode_badge(mode_name, clean_lbl)


func set_isolated_pocket_mode(is_inside: bool) -> void:
	_in_isolated_pocket = false
	_in_interior = is_inside
	_sync_component_visibility()


func set_controls_help_expanded(expanded: bool) -> void:
	super.set_controls_help_expanded(expanded)
	_layout_r32_toast()


func _sync_component_visibility() -> void:
	_in_isolated_pocket = false
	super._sync_component_visibility()
	if _minimap_wrap != null:
		_minimap_wrap.visible = _hud_visible
	if _chest_progress_panel != null:
		_chest_progress_panel.visible = _hud_visible
	if _r32_toast_panel != null and not _hud_visible:
		_r32_toast_panel.visible = false


func update_player_pose(
	world_pos: Vector3,
	player_yaw_deg: float,
	cam_yaw_deg: float = 0.0,
	in_interior: bool = false
) -> void:
	_in_isolated_pocket = false
	super.update_player_pose(world_pos, player_yaw_deg, cam_yaw_deg, in_interior)
	if _minimap_wrap != null and _minimap_wrap.visible != _hud_visible:
		_minimap_wrap.visible = _hud_visible


func _sanitize_town_banner(text: String) -> String:
	return text.replace("晨风王都", "晨风镇")


func show_area_banner(area_text: String, animate: bool = true) -> void:
	super.show_area_banner(_sanitize_town_banner(area_text), animate)


func set_area_by_position(
	world_pos: Vector3,
	in_interior: bool = false,
	interior_title: String = "",
	floor_tag: String = ""
) -> void:
	_in_isolated_pocket = false
	if in_interior:
		_in_interior = true
		var title_use: String = _sanitize_town_banner(interior_title.strip_edges())
		if title_use.is_empty():
			title_use = _sanitize_town_banner(_space_title_text) if (_space_title_text != "室外" and not _space_title_text.is_empty()) else _sanitize_town_banner(_interior_title)
		var floor_use: String = floor_tag.strip_edges()
		if floor_use.is_empty() and _space_title_text != "室外":
			floor_use = _floor_label_text
		_interior_title = title_use
		var ft: String = ""
		if not floor_use.is_empty() and not (floor_use in title_use):
			ft = " · " + floor_use
		var key: String = "r32_int_%s_%s" % [title_use, floor_use]
		var display: String = ""
		if title_use.begins_with("晨风镇"):
			display = "%s%s" % [title_use, ft]
		elif title_use.is_empty():
			display = "晨风镇 · 室内空间"
		else:
			display = "晨风镇 · %s%s" % [title_use, ft]
		if key != _current_area_key:
			var should_anim: bool = not _current_area_key.is_empty()
			_current_area_key = key
			show_area_banner(display, should_anim)
		if _minimap_wrap != null:
			_minimap_wrap.visible = _hud_visible
		return

	if not interior_title.is_empty() and ("顶楼" in interior_title or "露台" in interior_title or "花园" in interior_title or "茶园" in interior_title):
		_in_interior = false
		_interior_title = _sanitize_town_banner(interior_title)
		var roof_key: String = "r32_roof_%s" % _interior_title
		var roof_disp: String = _interior_title if _interior_title.begins_with("晨风镇") else ("晨风镇 · %s" % _interior_title)
		if roof_key != _current_area_key:
			var should_anim_r: bool = not _current_area_key.is_empty()
			_current_area_key = roof_key
			show_area_banner(roof_disp, should_anim_r)
		if _minimap_wrap != null:
			_minimap_wrap.visible = _hud_visible
		return

	super.set_area_by_position(world_pos, false, "", "")
	if _minimap_wrap != null:
		_minimap_wrap.visible = _hud_visible


func _poll_bound_town_refs(dt: float = 0.0) -> void:
	_in_isolated_pocket = false
	if _player_ctrl_ref != null and is_instance_valid(_player_ctrl_ref):
		if _player_ctrl_ref.has_method("get_camera_mode"):
			var cm: String = str(_player_ctrl_ref.call("get_camera_mode"))
			if cm != _cam_mode_name:
				var clbl: String = str(_player_ctrl_ref.call("get_camera_mode_label", cm)) if _player_ctrl_ref.has_method("get_camera_mode_label") else ""
				set_camera_mode_badge(cm, clbl)

		var pbody: Node3D = _player_ctrl_ref.get("player_body") as Node3D
		if pbody != null and is_instance_valid(pbody):
			var in_int: bool = false
			var room_title: String = ""
			if _player_ctrl_ref.has_method("get_seamless_interior_state"):
				var ss: Dictionary = _player_ctrl_ref.call("get_seamless_interior_state") as Dictionary
				in_int = bool(ss.get("in_seamless_interior", false))
				room_title = str(ss.get("room_title", ""))
			set_area_by_position(pbody.global_position, in_int, room_title, "")
			update_player_pose(
				pbody.global_position,
				float(_player_ctrl_ref.get("_last_facing_yaw_deg")),
				float(_player_ctrl_ref.get("_cam_yaw_deg")),
				in_int
			)

	var shop_busy: bool = _shop_ui_ref != null and is_instance_valid(_shop_ui_ref) and _shop_ui_ref.has_method("is_menu_open") and bool(_shop_ui_ref.call("is_menu_open"))
	if _interaction_mgr_ref != null and is_instance_valid(_interaction_mgr_ref):
		_npc_poll_accum += dt
		if dt <= 0.0 or _npc_poll_accum >= 0.15:
			_npc_poll_accum = 0.0
			var npcs_v: Variant = _interaction_mgr_ref.get("spawned_npcs")
			if npcs_v is Array:
				set_npc_markers(npcs_v as Array)
		var ap_v: Variant = _interaction_mgr_ref.get("_active_prompt")
		if not shop_busy and ap_v is Dictionary and not (ap_v as Dictionary).is_empty() and not _elev_open and not _dlg_open:
			show_interact_prompt(str((ap_v as Dictionary).get("label", "")))
		elif _door_prompt_active and not _door_prompt_text.is_empty() and not shop_busy and not _elev_open and not _dlg_open:
			show_interact_prompt(_door_prompt_text)
		elif not _showcase_preview:
			hide_interact_prompt()
	elif _door_prompt_active and not _door_prompt_text.is_empty() and not shop_busy and not _elev_open and not _dlg_open:
		show_interact_prompt(_door_prompt_text)
	elif not _showcase_preview:
		hide_interact_prompt()
