extends Control
class_name FF9SpeechBubble

const PORTRAIT_DIR := "res://assets/portraits"
const BASE_PORTRAIT_SIZE := 112.0
const HEAD_OFFSET_Y := 1.95
const BASE_TAIL_HEIGHT := 22.0
const BASE_TAIL_HALF_BASE := 15.0
const BASE_SCREEN_MARGIN := 24.0
const BASE_CORNER_SAFE_PAD := 62.0

const BASE_PANEL_MIN := Vector2(608.0, 166.0)
const BASE_BODY_MIN := Vector2(404.0, 72.0)

const TAIL_FILL_COLOR := Color("#F1E3C5")       # Matches window_frame_9slice inner parchment
const TAIL_SEAM_COLOR := Color("#EAD1A4")       # Matches window_frame_9slice inner edge tint
const TAIL_BEVEL_COLOR := Color("#DFC497")      # Subtle warm inner edge highlight
const TAIL_BORDER_COLOR := Color("#4B3323")     # Walnut wood outer outline
const TAIL_SHADOW_COLOR := Color(0.18, 0.11, 0.06, 0.28)
const TEXT_COLOR := Color("#2A1E1B")            # Deep roast ink
const SPEAKER_COLOR := Color("#8A4B16")         # Warm mahogany-amber
const HINT_COLOR := Color("#6E553D")            # Muted umber

const EXPR_LABELS := ["普通", "微笑", "惊讶", "生气", "悲伤", "坚定", "思考", "窘迫"]

var _panel: PanelContainer = null
var _hbox: HBoxContainer = null
var _vbox: VBoxContainer = null
var _portrait_frame: PanelContainer = null
var _portrait_holder: Control = null
var _tail_canvas: _BubbleTailOverlay = null
var _portrait_rect: TextureRect = null
var _placeholder_lbl: Label = null
var _speaker_lbl: Label = null
var _page_lbl: Label = null
var _body_lbl: Label = null
var _hint_lbl: Label = null

var _speaker_node: Node = null
var _player_node: Node = null
var _camera: Node = null
var _portrait_cache: Dictionary = {}
var _placeholder_cache: Dictionary = {}
var _pop_tween: Tween = null
var _ui_scale: float = 1.25

var _last_speaker_rect: Rect2 = Rect2()
var _last_player_rect: Rect2 = Rect2()
var last_used_placeholder: bool = false
var placeholder_hits: int = 0


class _BubbleTailOverlay extends Control:
	var tail_visible: bool = false
	var base_left: Vector2 = Vector2.ZERO
	var base_right: Vector2 = Vector2.ZERO
	var wood_left: Vector2 = Vector2.ZERO
	var wood_right: Vector2 = Vector2.ZERO
	var shadow_left: Vector2 = Vector2.ZERO
	var shadow_right: Vector2 = Vector2.ZERO
	var tip: Vector2 = Vector2.ZERO
	var out_dir: Vector2 = Vector2(0.0, 1.0)
	var fill_col: Color = TAIL_FILL_COLOR
	var seam_col: Color = TAIL_SEAM_COLOR
	var bevel_col: Color = TAIL_BEVEL_COLOR
	var border_col: Color = TAIL_BORDER_COLOR
	var shadow_col: Color = TAIL_SHADOW_COLOR

	func _draw() -> void:
		if not tail_visible:
			return
		var tangent := Vector2(-out_dir.y, out_dir.x)
		var sh_off := Vector2(out_dir.x * 2.5, out_dir.y * 2.8)
		if absf(out_dir.y) > 0.5 and out_dir.y < 0.0:
			sh_off = Vector2(0.0, -2.5)
		var sh_pts := PackedVector2Array([shadow_left + sh_off, tip + sh_off, shadow_right + sh_off])
		draw_colored_polygon(sh_pts, shadow_col)

		# Seamless parchment tongue bridging from panel inner parchment out to tip
		var pts := PackedVector2Array([base_left, tip, base_right])
		var cols := PackedColorArray([seam_col, fill_col, seam_col])
		draw_polygon(pts, cols)

		# Inner light parchment bevel & outer walnut wood outline starting cleanly at wood rim
		var bevel_shift := tangent * 1.8 - out_dir * 1.4
		draw_line(wood_left + bevel_shift, tip - out_dir * 1.5, bevel_col, 1.4, true)
		draw_line(tip - out_dir * 1.5, wood_right - tangent * 1.8 - out_dir * 1.4, bevel_col, 1.4, true)
		draw_line(wood_left, tip, border_col, 3.0, true)
		draw_line(tip, wood_right, border_col, 3.0, true)


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _ready() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		var s_val: Variant = gs.get("ui_scale")
		if s_val != null:
			_ui_scale = clampf(float(s_val), 0.8, 1.8)
		if gs.has_signal("ui_scale_changed") and not gs.is_connected("ui_scale_changed", Callable(self, "_on_ui_scale_changed")):
			gs.connect("ui_scale_changed", Callable(self, "_on_ui_scale_changed"))
	_build_ui()
	_apply_ui_scale()


func _on_ui_scale_changed(new_scale: float) -> void:
	_ui_scale = clampf(new_scale, 0.8, 1.8)
	_apply_ui_scale()
	if visible:
		_panel.reset_size()
		_update_bubble_position()


func _get_ui_scale() -> float:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.get("ui_scale") != null:
		_ui_scale = clampf(float(gs.get("ui_scale")), 0.8, 1.8)
	return _ui_scale


func set_player_node(p_node: Node) -> void:
	_player_node = p_node if (p_node != null and is_instance_valid(p_node)) else null


func _build_ui() -> void:
	if _panel != null:
		return
	if theme == null:
		var gs := get_node_or_null("/root/GameState")
		if gs != null and gs.get("ui_theme") != null:
			theme = gs.get("ui_theme") as Theme

	_panel = PanelContainer.new()
	_panel.name = "SpeechBubblePanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.theme_type_variation = &"DialogueBubblePanel"
	add_child(_panel)

	_hbox = HBoxContainer.new()
	_panel.add_child(_hbox)

	# Left 2D Portrait Box (themed walnut + brass frame, scaled by GameState.ui_scale)
	_portrait_frame = PanelContainer.new()
	_portrait_frame.theme_type_variation = &"PortraitFramePanel"
	_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hbox.add_child(_portrait_frame)

	_portrait_holder = Control.new()
	_portrait_holder.clip_contents = true
	_portrait_frame.add_child(_portrait_holder)

	_portrait_rect = TextureRect.new()
	_portrait_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portrait_holder.add_child(_portrait_rect)

	_placeholder_lbl = Label.new()
	_placeholder_lbl.theme_type_variation = &"TitleLabel"
	_placeholder_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_placeholder_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_placeholder_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_placeholder_lbl.add_theme_color_override("font_color", SPEAKER_COLOR)
	_placeholder_lbl.visible = false
	_portrait_holder.add_child(_placeholder_lbl)

	# Right Column: Speaker Header + Chinese Text + Prompt Hint
	_vbox = VBoxContainer.new()
	_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hbox.add_child(_vbox)

	var header := HBoxContainer.new()
	_vbox.add_child(header)

	_speaker_lbl = Label.new()
	_speaker_lbl.theme_type_variation = &"TitleLabel"
	_speaker_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speaker_lbl.add_theme_color_override("font_color", SPEAKER_COLOR)
	header.add_child(_speaker_lbl)

	_page_lbl = Label.new()
	_page_lbl.theme_type_variation = &"HintLabel"
	_page_lbl.add_theme_color_override("font_color", HINT_COLOR)
	header.add_child(_page_lbl)

	_body_lbl = Label.new()
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_lbl.add_theme_color_override("font_color", TEXT_COLOR)
	_vbox.add_child(_body_lbl)

	_hint_lbl = Label.new()
	_hint_lbl.theme_type_variation = &"HintLabel"
	_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint_lbl.add_theme_color_override("font_color", HINT_COLOR)
	_vbox.add_child(_hint_lbl)

	_tail_canvas = _BubbleTailOverlay.new()
	_tail_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tail_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tail_canvas)

	_apply_ui_scale()


func _apply_ui_scale() -> void:
	if _panel == null:
		return
	var sc := _get_ui_scale()
	var port_px := roundi(BASE_PORTRAIT_SIZE * sc)
	var frame_pad := roundi(8.0 * clampf(sc, 0.9, 1.35))

	_panel.custom_minimum_size = BASE_PANEL_MIN * sc
	if _hbox != null:
		_hbox.add_theme_constant_override("separation", roundi(14.0 * sc))
	if _vbox != null:
		_vbox.add_theme_constant_override("separation", roundi(6.0 * sc))
	if _portrait_frame != null:
		_portrait_frame.custom_minimum_size = Vector2(port_px + frame_pad, port_px + frame_pad)
	if _portrait_holder != null:
		_portrait_holder.custom_minimum_size = Vector2(port_px, port_px)
	if _portrait_rect != null:
		_portrait_rect.custom_minimum_size = Vector2(port_px, port_px)
	if _placeholder_lbl != null:
		_placeholder_lbl.add_theme_font_size_override("font_size", roundi(14.0 * sc))
	if _speaker_lbl != null:
		_speaker_lbl.add_theme_font_size_override("font_size", roundi(21.0 * sc))
	if _page_lbl != null:
		_page_lbl.add_theme_font_size_override("font_size", roundi(16.0 * sc))
	if _body_lbl != null:
		_body_lbl.custom_minimum_size = BASE_BODY_MIN * sc
		_body_lbl.add_theme_font_size_override("font_size", roundi(20.0 * sc))
	if _hint_lbl != null:
		_hint_lbl.add_theme_font_size_override("font_size", roundi(15.0 * sc))


func show_bubble(speaker_node: Node, speaker_name: String, speaker_title: String, speaker_id: String, expr_idx: int, text: String, page_idx: int = 0, total_pages: int = 1, fallback_expr_idx: int = -1) -> void:
	show_line(speaker_node, _camera, speaker_id, speaker_name, speaker_title, text, expr_idx, page_idx, total_pages, _player_node, fallback_expr_idx)


func show_line(speaker_node: Node, cam: Node, speaker_id: String, speaker_name: String, speaker_title: String, line_text: String, expr_idx: int, line_idx: int, total_lines: int, player_node: Node = null, fallback_expr_idx: int = -1) -> void:
	_build_ui()
	_apply_ui_scale()
	_speaker_node = speaker_node if (speaker_node != null and is_instance_valid(speaker_node)) else null
	if player_node != null and is_instance_valid(player_node):
		_player_node = player_node
	_camera = cam if (cam != null and is_instance_valid(cam)) else null

	var clamped_expr := clampi(expr_idx, 0, 7)
	_speaker_lbl.text = "%s · %s" % [speaker_name, speaker_title] if not speaker_title.is_empty() else speaker_name
	if total_lines > 0:
		_page_lbl.text = "%d / %d" % [maxi(line_idx, 0) + 1, total_lines]
		_page_lbl.visible = true
		_hint_lbl.text = "按 [F / 空格] 结束对话" if (line_idx + 1 >= total_lines) else "按 [F / 空格] 继续"
	else:
		_page_lbl.text = ""
		_page_lbl.visible = false
		_hint_lbl.text = "按 [F / 空格] 继续"
	_body_lbl.text = line_text

	var portrait_tex := _load_portrait_texture(speaker_id, clamped_expr)
	if portrait_tex == null and fallback_expr_idx >= 0:
		var clamped_fb := clampi(fallback_expr_idx, 0, 3)
		if clamped_fb != clamped_expr:
			portrait_tex = _load_portrait_texture(speaker_id, clamped_fb)
	if portrait_tex != null:
		last_used_placeholder = false
		_portrait_rect.texture = portrait_tex
		_placeholder_lbl.visible = false
	else:
		last_used_placeholder = true
		placeholder_hits += 1
		_portrait_rect.texture = _get_placeholder_texture(speaker_id, clamped_expr)
		var expr_tag: String = EXPR_LABELS[clamped_expr]
		_placeholder_lbl.text = "%s · %s" % [speaker_name.left(2), expr_tag]
		_placeholder_lbl.visible = true

	var first_open := not visible
	visible = true
	_panel.reset_size()
	_update_bubble_position()

	if first_open:
		if _pop_tween != null and _pop_tween.is_valid():
			_pop_tween.kill()
		modulate.a = 1.0
		_panel.scale = Vector2(0.94, 0.94)
		_pop_tween = create_tween()
		_pop_tween.tween_property(_panel, "scale", Vector2.ONE, 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func hide_bubble() -> void:
	visible = false
	_speaker_node = null
	last_used_placeholder = false
	if _tail_canvas != null:
		_tail_canvas.tail_visible = false
		_tail_canvas.queue_redraw()


func update_camera(cam: Node) -> void:
	_camera = cam if (cam != null and is_instance_valid(cam)) else null
	if visible:
		_update_bubble_position()


func _process(_delta: float) -> void:
	if visible:
		_update_bubble_position()


func get_bubble_debug_rects() -> Dictionary:
	var p_rect := Rect2(_panel.position, _panel.size) if _panel != null else Rect2()
	return {
		"panel_rect": p_rect,
		"speaker_rect": _last_speaker_rect,
		"player_rect": _last_player_rect,
		"ui_scale": _ui_scale,
		"overlaps_speaker": p_rect.intersects(_last_speaker_rect) if _last_speaker_rect.has_area() else false,
		"overlaps_player": p_rect.intersects(_last_player_rect) if _last_player_rect.has_area() else false,
	}


func _resolve_player_node() -> Node:
	if _player_node != null and is_instance_valid(_player_node):
		return _player_node
	var tree := get_tree()
	if tree != null and tree.current_scene != null:
		var found: Variant = tree.current_scene.get("player")
		if found == null:
			found = tree.current_scene.get("player_puppet")
		if found is Node and is_instance_valid(found):
			_player_node = found as Node
	return _player_node


static func _read_2d_visual_dims(node2d: Node2D) -> Vector2:
	var h_val: Variant = node2d.get("visual_height_px")
	var w_val: Variant = node2d.get("visual_width_px")
	var vh := float(h_val) if h_val != null else 256.0
	var vw := float(w_val) if w_val != null else 132.0
	if vh <= 1.0:
		vh = 256.0
	if vw <= 1.0:
		vw = 132.0
	return Vector2(vw, vh)


func _project_actor_screen_rect(actor: Node, cam: Node, pad_px: float) -> Rect2:
	if actor == null or not is_instance_valid(actor):
		return Rect2()
	if actor is Node2D:
		var n2d := actor as Node2D
		if not n2d.is_inside_tree():
			return Rect2()
		var xf := n2d.get_global_transform_with_canvas()
		var foot := xf.origin
		var dims := _read_2d_visual_dims(n2d)
		var sx := maxf(0.1, xf.x.length())
		var sy := maxf(0.1, xf.y.length())
		var w_px := dims.x * sx
		var h_px := dims.y * sy
		return Rect2(foot.x - w_px * 0.5, foot.y - h_px, w_px, h_px).grow(pad_px)

	if not (actor is Node3D):
		return Rect2()
	var cam3d := cam as Camera3D
	if cam3d == null:
		var vp := get_viewport()
		cam3d = vp.get_camera_3d() if vp != null else null
	if cam3d == null:
		return Rect2()
	var a3d := actor as Node3D
	var right := Vector3(cam3d.global_basis.x.x, 0.0, cam3d.global_basis.x.z)
	if right.length_squared() < 0.0001:
		right = Vector3.RIGHT
	else:
		right = right.normalized()
	var fwd := Vector3(-cam3d.global_basis.z.x, 0.0, -cam3d.global_basis.z.z)
	if fwd.length_squared() < 0.0001:
		fwd = Vector3.FORWARD
	else:
		fwd = fwd.normalized()

	var base := a3d.global_position
	var sample_pts: Array[Vector3] = [
		base + Vector3(0.0, 1.92, 0.0),
		base + Vector3(0.0, 1.62, 0.0) + right * 0.28,
		base + Vector3(0.0, 1.62, 0.0) - right * 0.28,
		base + Vector3(0.0, 1.24, 0.0) + right * 0.42,
		base + Vector3(0.0, 1.24, 0.0) - right * 0.42,
		base + Vector3(0.0, 1.24, 0.0) + fwd * 0.34,
		base + Vector3(0.0, 1.24, 0.0) - fwd * 0.34,
		base + Vector3(0.0, 0.48, 0.0) + right * 0.36,
		base + Vector3(0.0, 0.48, 0.0) - right * 0.36,
	]
	var has_pt := false
	var min_p := Vector2(INF, INF)
	var max_p := Vector2(-INF, -INF)
	for pt in sample_pts:
		if cam3d.is_position_behind(pt):
			continue
		var sp := cam3d.unproject_position(pt)
		has_pt = true
		min_p.x = minf(min_p.x, sp.x)
		min_p.y = minf(min_p.y, sp.y)
		max_p.x = maxf(max_p.x, sp.x)
		max_p.y = maxf(max_p.y, sp.y)

	if not has_pt:
		return Rect2()
	return Rect2(min_p, max_p - min_p).grow(pad_px)


static func _rect_intersection_area(a: Rect2, b: Rect2) -> float:
	if not a.has_area() or not b.has_area():
		return 0.0
	var inter := a.intersection(b)
	return inter.size.x * inter.size.y if inter.has_area() else 0.0


func _update_bubble_position() -> void:
	if _panel == null:
		return
	var sc := _get_ui_scale()
	var screen_margin := BASE_SCREEN_MARGIN * clampf(sc, 0.9, 1.35)
	var tail_height := BASE_TAIL_HEIGHT * sc
	var tail_half_base := BASE_TAIL_HALF_BASE * sc
	var corner_safe_pad := BASE_CORNER_SAFE_PAD * clampf(sc, 0.85, 1.25)

	var vp_size := get_viewport_rect().size
	if vp_size.x < 100.0 or vp_size.y < 100.0:
		vp_size = Vector2(1920.0, 1080.0)

	var comb_min := _panel.get_combined_minimum_size()
	var panel_sz := Vector2(maxf(_panel.size.x, comb_min.x), maxf(_panel.size.y, comb_min.y))
	if panel_sz.x < 100.0:
		panel_sz = BASE_PANEL_MIN * sc

	if _speaker_node != null and not is_instance_valid(_speaker_node):
		_speaker_node = null
	if _camera != null and not is_instance_valid(_camera):
		_camera = null
	var head_screen := Vector2(vp_size.x * 0.5, vp_size.y * 0.85)
	var has_projected := false
	var vp := get_viewport()
	var cam3d: Camera3D = (_camera as Camera3D) if (_camera is Camera3D) else (vp.get_camera_3d() if vp != null else null)
	if _speaker_node != null and is_instance_valid(_speaker_node):
		if _speaker_node is Node2D:
			var sp2d := _speaker_node as Node2D
			if sp2d.is_inside_tree():
				var xf := sp2d.get_global_transform_with_canvas()
				var dims := _read_2d_visual_dims(sp2d)
				var sy := maxf(0.1, xf.y.length())
				head_screen = xf.origin + Vector2(0.0, -(dims.y + 14.0) * sy)
				has_projected = true
		elif _speaker_node is Node3D and cam3d != null:
			var sp3d := _speaker_node as Node3D
			var head_world := sp3d.global_position + Vector3(0.0, HEAD_OFFSET_Y, 0.0)
			if not cam3d.is_position_behind(head_world):
				head_screen = cam3d.unproject_position(head_world)
				has_projected = true

	var char_pad := 12.0 * clampf(sc, 0.9, 1.35)
	var speaker_rect := _project_actor_screen_rect(_speaker_node, cam3d, char_pad)
	var p_node := _resolve_player_node()
	var player_rect := _project_actor_screen_rect(p_node, cam3d, char_pad)
	_last_speaker_rect = speaker_rect
	_last_player_rect = player_rect

	var avoid_union := speaker_rect
	if player_rect.has_area():
		avoid_union = avoid_union.merge(player_rect) if avoid_union.has_area() else player_rect

	var hud_top_left := Rect2(0.0, 0.0, 680.0 * sc, 150.0 * sc)
	var tail_gap := tail_height + 10.0 * sc
	var side_gap := tail_height + 14.0 * sc

	var min_x := screen_margin
	var max_x := maxf(screen_margin, vp_size.x - panel_sz.x - screen_margin)
	var min_y := screen_margin
	var max_y := maxf(screen_margin, vp_size.y - panel_sz.y - screen_margin)

	var ideal_above_pos := Vector2(
		clampf(head_screen.x - panel_sz.x * 0.5, min_x, max_x),
		clampf(head_screen.y - panel_sz.y - tail_gap, min_y, max_y)
	)

	var candidates: Array[Dictionary] = []
	var above_y_head := head_screen.y - panel_sz.y - tail_gap
	var above_y_clear := (avoid_union.position.y - panel_sz.y - tail_gap) if avoid_union.has_area() else above_y_head
	var above_ys := [above_y_head, minf(above_y_head, above_y_clear)]

	for ay in above_ys:
		candidates.append({"pos": Vector2(head_screen.x - panel_sz.x * 0.5, ay), "bias": 0.0})
		if avoid_union.has_area():
			candidates.append({"pos": Vector2(avoid_union.position.x - panel_sz.x - 12.0, ay), "bias": 6.0})
			candidates.append({"pos": Vector2(avoid_union.end.x + 12.0, ay), "bias": 6.0})
			candidates.append({"pos": Vector2(avoid_union.position.x - panel_sz.x * 0.72, ay), "bias": 4.0})
			candidates.append({"pos": Vector2(avoid_union.end.x - panel_sz.x * 0.28, ay), "bias": 4.0})
		if speaker_rect.has_area():
			candidates.append({"pos": Vector2(speaker_rect.position.x - panel_sz.x - 12.0, ay), "bias": 8.0})
			candidates.append({"pos": Vector2(speaker_rect.end.x + 12.0, ay), "bias": 8.0})

	# Side placements (left or right of both characters / speaker)
	var side_ys := [
		head_screen.y - panel_sz.y * 0.56,
		head_screen.y - panel_sz.y * 0.88,
		head_screen.y - panel_sz.y * 0.22,
	]
	for sy in side_ys:
		if avoid_union.has_area():
			candidates.append({"pos": Vector2(avoid_union.position.x - panel_sz.x - side_gap, sy), "bias": 16.0})
			candidates.append({"pos": Vector2(avoid_union.end.x + side_gap, sy), "bias": 16.0})
		if speaker_rect.has_area():
			candidates.append({"pos": Vector2(speaker_rect.position.x - panel_sz.x - side_gap, sy), "bias": 22.0})
			candidates.append({"pos": Vector2(speaker_rect.end.x + side_gap, sy), "bias": 22.0})

	# Below placements (centered or shifted away from characters)
	var below_y_head := head_screen.y + 38.0 * sc + tail_gap
	var below_y_clear := (avoid_union.end.y + tail_gap) if avoid_union.has_area() else below_y_head
	for by in [maxf(below_y_head, below_y_clear), below_y_head]:
		candidates.append({"pos": Vector2(head_screen.x - panel_sz.x * 0.5, by), "bias": 32.0})
		if avoid_union.has_area():
			candidates.append({"pos": Vector2(avoid_union.position.x - panel_sz.x - 12.0, by), "bias": 36.0})
			candidates.append({"pos": Vector2(avoid_union.end.x + 12.0, by), "bias": 36.0})

	var best_pos := ideal_above_pos
	var best_score := INF
	for cand in candidates:
		var raw_p: Vector2 = cand["pos"]
		var cx := clampf(raw_p.x, min_x, max_x)
		var cy := clampf(raw_p.y, min_y, max_y)
		var crect := Rect2(cx, cy, panel_sz.x, panel_sz.y)

		var ov_sp := _rect_intersection_area(crect, speaker_rect)
		var ov_pl := _rect_intersection_area(crect, player_rect)
		var ov_hud := _rect_intersection_area(crect, hud_top_left)
		var dist_pen := crect.position.distance_to(ideal_above_pos) * 0.08
		var edge_pen := (absf(raw_p.x - cx) + absf(raw_p.y - cy)) * 0.5
		var score := (ov_sp + ov_pl) * 2500.0 + ov_hud * 14.0 + dist_pen + edge_pen + float(cand["bias"])
		if score < best_score:
			best_score = score
			best_pos = Vector2(cx, cy)

	var clamped_x := best_pos.x
	var clamped_y := best_pos.y
	_panel.position = best_pos

	var panel_rect := Rect2(best_pos, panel_sz)
	var place_below := clamped_y >= head_screen.y + 16.0 * sc
	var place_above := clamped_y + panel_sz.y <= head_screen.y - 6.0 * sc
	_panel.pivot_offset = panel_sz * (Vector2(0.5, 0.0) if place_below else Vector2(0.5, 1.0))

	if _tail_canvas != null:
		if not has_projected:
			_tail_canvas.tail_visible = false
			_tail_canvas.queue_redraw()
			return

		var base_hw := tail_half_base + 7.0 * sc
		var pad_x := minf(corner_safe_pad, panel_sz.x * 0.35)
		var pad_y := minf(corner_safe_pad, panel_sz.y * 0.35)

		if place_above:
			var anchor_x := clampf(head_screen.x, clamped_x + pad_x, clamped_x + panel_sz.x - pad_x)
			var tip_x := clampf(head_screen.x, clamped_x + pad_x - 12.0 * sc, clamped_x + panel_sz.x - (pad_x - 12.0 * sc))
			var inner_seam_y := clamped_y + panel_sz.y - 25.0
			var wood_inner_y := clamped_y + panel_sz.y - 19.5
			var frame_outer_y := clamped_y + panel_sz.y - 5.0
			var tip_pt := Vector2(tip_x, clampf(head_screen.y - 8.0, frame_outer_y + 12.0, frame_outer_y + tail_height + 14.0))
			var bl := Vector2(anchor_x - base_hw, inner_seam_y)
			var br := Vector2(anchor_x + base_hw, inner_seam_y)
			var dy := maxf(tip_pt.y - inner_seam_y, 1.0)
			var t_wood := clampf((wood_inner_y - inner_seam_y) / dy, 0.0, 0.6)
			var t_outer := clampf((frame_outer_y - inner_seam_y) / dy, 0.0, 0.85)
			_tail_canvas.out_dir = Vector2(0.0, 1.0)
			_tail_canvas.base_left = bl
			_tail_canvas.base_right = br
			_tail_canvas.wood_left = bl.lerp(tip_pt, t_wood)
			_tail_canvas.wood_right = br.lerp(tip_pt, t_wood)
			_tail_canvas.shadow_left = bl.lerp(tip_pt, t_outer)
			_tail_canvas.shadow_right = br.lerp(tip_pt, t_outer)
			_tail_canvas.tip = tip_pt
			_tail_canvas.tail_visible = true
		elif place_below:
			var anchor_x := clampf(head_screen.x, clamped_x + pad_x, clamped_x + panel_sz.x - pad_x)
			var tip_x := clampf(head_screen.x, clamped_x + pad_x - 12.0 * sc, clamped_x + panel_sz.x - (pad_x - 12.0 * sc))
			var inner_seam_y := clamped_y + 25.0
			var wood_inner_y := clamped_y + 19.5
			var frame_outer_y := clamped_y + 5.0
			var tip_pt := Vector2(tip_x, clampf(head_screen.y + 8.0, frame_outer_y - tail_height - 14.0, frame_outer_y - 12.0))
			var bl := Vector2(anchor_x + base_hw, inner_seam_y)
			var br := Vector2(anchor_x - base_hw, inner_seam_y)
			var dy := maxf(inner_seam_y - tip_pt.y, 1.0)
			var t_wood := clampf((inner_seam_y - wood_inner_y) / dy, 0.0, 0.6)
			var t_outer := clampf((inner_seam_y - frame_outer_y) / dy, 0.0, 0.85)
			_tail_canvas.out_dir = Vector2(0.0, -1.0)
			_tail_canvas.base_left = bl
			_tail_canvas.base_right = br
			_tail_canvas.wood_left = bl.lerp(tip_pt, t_wood)
			_tail_canvas.wood_right = br.lerp(tip_pt, t_wood)
			_tail_canvas.shadow_left = bl.lerp(tip_pt, t_outer)
			_tail_canvas.shadow_right = br.lerp(tip_pt, t_outer)
			_tail_canvas.tip = tip_pt
			_tail_canvas.tail_visible = true
		elif head_screen.x >= panel_rect.end.x - 4.0:
			# Bubble placed to the LEFT of speaker -> tail exits RIGHT edge
			var anchor_y := clampf(head_screen.y, clamped_y + pad_y, clamped_y + panel_sz.y - pad_y)
			var tip_y := clampf(head_screen.y, clamped_y + pad_y - 10.0 * sc, clamped_y + panel_sz.y - (pad_y - 10.0 * sc))
			var inner_seam_x := clamped_x + panel_sz.x - 25.0
			var wood_inner_x := clamped_x + panel_sz.x - 19.5
			var frame_outer_x := clamped_x + panel_sz.x - 5.0
			var tip_pt := Vector2(clampf(head_screen.x - 12.0, frame_outer_x + 12.0, frame_outer_x + tail_height + 16.0), tip_y)
			var bl := Vector2(inner_seam_x, anchor_y + base_hw)
			var br := Vector2(inner_seam_x, anchor_y - base_hw)
			var dx := maxf(tip_pt.x - inner_seam_x, 1.0)
			var t_wood := clampf((wood_inner_x - inner_seam_x) / dx, 0.0, 0.6)
			var t_outer := clampf((frame_outer_x - inner_seam_x) / dx, 0.0, 0.85)
			_tail_canvas.out_dir = Vector2(1.0, 0.0)
			_tail_canvas.base_left = bl
			_tail_canvas.base_right = br
			_tail_canvas.wood_left = bl.lerp(tip_pt, t_wood)
			_tail_canvas.wood_right = br.lerp(tip_pt, t_wood)
			_tail_canvas.shadow_left = bl.lerp(tip_pt, t_outer)
			_tail_canvas.shadow_right = br.lerp(tip_pt, t_outer)
			_tail_canvas.tip = tip_pt
			_tail_canvas.tail_visible = true
		elif head_screen.x <= panel_rect.position.x + 4.0:
			# Bubble placed to the RIGHT of speaker -> tail exits LEFT edge
			var anchor_y := clampf(head_screen.y, clamped_y + pad_y, clamped_y + panel_sz.y - pad_y)
			var tip_y := clampf(head_screen.y, clamped_y + pad_y - 10.0 * sc, clamped_y + panel_sz.y - (pad_y - 10.0 * sc))
			var inner_seam_x := clamped_x + 25.0
			var wood_inner_x := clamped_x + 19.5
			var frame_outer_x := clamped_x + 5.0
			var tip_pt := Vector2(clampf(head_screen.x + 12.0, frame_outer_x - tail_height - 16.0, frame_outer_x - 12.0), tip_y)
			var bl := Vector2(inner_seam_x, anchor_y - base_hw)
			var br := Vector2(inner_seam_x, anchor_y + base_hw)
			var dx := maxf(inner_seam_x - tip_pt.x, 1.0)
			var t_wood := clampf((inner_seam_x - wood_inner_x) / dx, 0.0, 0.6)
			var t_outer := clampf((inner_seam_x - frame_outer_x) / dx, 0.0, 0.85)
			_tail_canvas.out_dir = Vector2(-1.0, 0.0)
			_tail_canvas.base_left = bl
			_tail_canvas.base_right = br
			_tail_canvas.wood_left = bl.lerp(tip_pt, t_wood)
			_tail_canvas.wood_right = br.lerp(tip_pt, t_wood)
			_tail_canvas.shadow_left = bl.lerp(tip_pt, t_outer)
			_tail_canvas.shadow_right = br.lerp(tip_pt, t_outer)
			_tail_canvas.tip = tip_pt
			_tail_canvas.tail_visible = true
		else:
			_tail_canvas.tail_visible = false

		_tail_canvas.queue_redraw()


func _load_portrait_texture(speaker_id: String, expr_idx: int) -> Texture2D:
	var key := "%s_%d" % [speaker_id, expr_idx]
	if _portrait_cache.has(key):
		return _portrait_cache[key] as Texture2D

	var res_path := "%s/%s.png" % [PORTRAIT_DIR, key]
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			var tex := ImageTexture.create_from_image(img)
			_portrait_cache[key] = tex
			return tex
	if ResourceLoader.exists(res_path):
		var loaded := ResourceLoader.load(res_path) as Texture2D
		if loaded != null:
			_portrait_cache[key] = loaded
			return loaded
	return null


func _get_placeholder_texture(speaker_id: String, expr_idx: int) -> Texture2D:
	var key := "%s_%d" % [speaker_id, expr_idx]
	if _placeholder_cache.has(key):
		return _placeholder_cache[key] as Texture2D

	var palette := {
		"morris": [Color("#3A4F68"), Color("#C9B08A")],
		"mia": [Color("#6B3E47"), Color("#E69C6B")],
		"aren": [Color("#2E5077"), Color("#B46230")],
		"lina": [Color("#4D3E69"), Color("#E9C46A")],
		"baron": [Color("#4B4742"), Color("#8F9BA6")],
		"kai": [Color("#36495E"), Color("#84BCE0")],
		"narrator": [Color("#4B3C32"), Color("#C8A878")],
	}
	var cols: Array = palette.get(speaker_id, [Color("#3A322B"), Color("#C8A878")])
	var bg_col: Color = cols[0]
	var accent: Color = cols[1]
	var skin := Color("#F6D5BC")

	var sz := int(BASE_PORTRAIT_SIZE)
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var center := Vector2(sz * 0.5, sz * 0.44)
	for y in range(sz):
		for x in range(sz):
			var p := Vector2(x + 0.5, y + 0.5)
			var grad_t := float(y) / float(sz)
			var c := bg_col.lerp(bg_col.darkened(0.35), grad_t)
			var sb_dist := Vector2((p.x - sz * 0.5) / 34.0, (p.y - sz * 0.86) / 24.0).length()
			if sb_dist < 1.0:
				c = accent
			var h_dist := p.distance_to(center) / 22.0
			if h_dist < 1.0:
				c = skin
			var crown := Vector2((p.x - sz * 0.5) / 24.0, (p.y - sz * 0.30) / 14.0).length()
			if crown < 1.0:
				c = accent.darkened(0.18)
			img.set_pixel(x, y, c)

	var tex := ImageTexture.create_from_image(img)
	_placeholder_cache[key] = tex
	return tex
