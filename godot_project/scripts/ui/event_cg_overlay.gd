extends CanvasLayer
class_name EventCgOverlay

signal cg_hud_toggled(hidden: bool)

const CG_DIR := "res://assets/cg/prologue"
const THEME_PATH := "res://assets/ui_round5/windbell_parchment_theme.tres"

var _root: Control = null
var _vignette_bg: ColorRect = null
var _frame_panel: PanelContainer = null
var _clip_box: Control = null
var _cg_rect: TextureRect = null
var _edge_vignette: TextureRect = null
var _fallback_box: Control = null
var _fallback_title_lbl: Label = null
var _fallback_sub_lbl: Label = null
var _title_plaque: PanelContainer = null
var _title_lbl: Label = null
var _hint_pill: PanelContainer = null
var _hint_lbl: Label = null

var _cg_visible: bool = false
var _active_cg_id: String = ""
var _active_title_cn: String = ""
var _hud_hidden_for_cg: bool = false
var _last_used_fallback: bool = false
var _tex_cache: Dictionary = {}
var _vignette_tex: Texture2D = null
var _fade_tween: Tween = null
var _zoom_tween: Tween = null


func _init() -> void:
	layer = 18
	visible = false


func _ready() -> void:
	_build_ui()
	_layout_ui()
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_signal("ui_scale_changed"):
		if not gs.is_connected("ui_scale_changed", Callable(self, "_on_ui_scale_changed")):
			gs.connect("ui_scale_changed", Callable(self, "_on_ui_scale_changed"))
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_layout_ui):
		vp.size_changed.connect(_layout_ui)


func _on_ui_scale_changed(_new_scale: float) -> void:
	_layout_ui()


func _get_ui_scale() -> float:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.get("ui_scale") != null:
		return clampf(float(gs.get("ui_scale")), 0.8, 1.8)
	return 1.25


func _resolve_theme() -> Theme:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.get("ui_theme") is Theme:
		return gs.get("ui_theme") as Theme
	if ResourceLoader.exists(THEME_PATH):
		return ResourceLoader.load(THEME_PATH) as Theme
	return null


func _get_viewport_size_safe() -> Vector2:
	var vp := get_viewport()
	if vp != null:
		var r := vp.get_visible_rect().size
		if r.x > 100.0 and r.y > 100.0:
			return r
	return Vector2(1920.0, 1080.0)


func _ensure_vignette_texture() -> Texture2D:
	if _vignette_tex != null:
		return _vignette_tex
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := Vector2(sz * 0.5, sz * 0.5)
	for y in range(sz):
		for x in range(sz):
			var dx := absf((float(x) + 0.5 - half.x) / half.x)
			var dy := absf((float(y) + 0.5 - half.y) / half.y)
			var edge := maxf(dx, dy)
			var a := smoothstep(0.76, 1.0, edge) * 0.36
			img.set_pixel(x, y, Color(0.05, 0.03, 0.02, a))
	_vignette_tex = ImageTexture.create_from_image(img)
	return _vignette_tex


func _build_ui() -> void:
	if _root != null:
		return

	_root = Control.new()
	_root.name = "EventCgRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th := _resolve_theme()
	if th != null:
		_root.theme = th
	add_child(_root)

	_vignette_bg = ColorRect.new()
	_vignette_bg.name = "CgDarkVignette"
	_vignette_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette_bg.color = Color(0.05, 0.04, 0.04, 0.88)
	_vignette_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_vignette_bg)

	_frame_panel = PanelContainer.new()
	_frame_panel.name = "CgWalnutGoldFrame"
	_frame_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb_frame := StyleBoxFlat.new()
	sb_frame.bg_color = Color("#1F1611")
	sb_frame.border_color = Color("#C8963E")
	sb_frame.set_border_width_all(3)
	sb_frame.set_corner_radius_all(8)
	sb_frame.set_content_margin_all(8)
	sb_frame.shadow_color = Color(0.02, 0.01, 0.01, 0.65)
	sb_frame.shadow_size = 18
	sb_frame.shadow_offset = Vector2(0, 6)
	_frame_panel.add_theme_stylebox_override("panel", sb_frame)
	_root.add_child(_frame_panel)

	var inner_border := PanelContainer.new()
	inner_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb_inner := StyleBoxFlat.new()
	sb_inner.bg_color = Color("#15100D")
	sb_inner.border_color = Color("#4B3323")
	sb_inner.set_border_width_all(2)
	sb_inner.set_corner_radius_all(4)
	sb_inner.set_content_margin_all(0)
	inner_border.add_theme_stylebox_override("panel", sb_inner)
	_frame_panel.add_child(inner_border)

	_clip_box = Control.new()
	_clip_box.name = "CgClipBox"
	_clip_box.clip_contents = true
	_clip_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_clip_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_clip_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner_border.add_child(_clip_box)

	_cg_rect = TextureRect.new()
	_cg_rect.name = "CgImageRect"
	_cg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_cg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip_box.add_child(_cg_rect)

	_fallback_box = Control.new()
	_fallback_box.name = "CgFallbackSlate"
	_fallback_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fallback_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fallback_box.visible = false
	_clip_box.add_child(_fallback_box)

	var fb_bg := ColorRect.new()
	fb_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	fb_bg.color = Color("#1D1A18")
	fb_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fallback_box.add_child(fb_bg)

	var fb_center := CenterContainer.new()
	fb_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	fb_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fallback_box.add_child(fb_center)

	var fb_v := VBoxContainer.new()
	fb_v.add_theme_constant_override("separation", 10)
	fb_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fb_center.add_child(fb_v)

	_fallback_title_lbl = Label.new()
	_fallback_title_lbl.theme_type_variation = &"TitleLabel"
	_fallback_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fallback_title_lbl.add_theme_color_override("font_color", Color("#F1E3C5"))
	fb_v.add_child(_fallback_title_lbl)

	_fallback_sub_lbl = Label.new()
	_fallback_sub_lbl.theme_type_variation = &"HintLabel"
	_fallback_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fallback_sub_lbl.add_theme_color_override("font_color", Color("#C8A878"))
	fb_v.add_child(_fallback_sub_lbl)

	_edge_vignette = TextureRect.new()
	_edge_vignette.name = "CgInnerEdgeVignette"
	_edge_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_edge_vignette.texture = _ensure_vignette_texture()
	_edge_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_edge_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_edge_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip_box.add_child(_edge_vignette)

	_title_plaque = PanelContainer.new()
	_title_plaque.name = "CgTitlePlaque"
	_title_plaque.theme_type_variation = &"ParchmentCompact"
	_title_plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_title_plaque)

	_title_lbl = Label.new()
	_title_lbl.theme_type_variation = &"TitleLabel"
	_title_lbl.add_theme_color_override("font_color", Color("#5E3415"))
	_title_plaque.add_child(_title_lbl)

	_hint_pill = PanelContainer.new()
	_hint_pill.name = "CgTabHintPill"
	_hint_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb_pill := StyleBoxFlat.new()
	sb_pill.bg_color = Color(0.16, 0.11, 0.08, 0.78)
	sb_pill.border_color = Color(0.78, 0.59, 0.24, 0.72)
	sb_pill.set_border_width_all(1)
	sb_pill.set_corner_radius_all(6)
	sb_pill.content_margin_left = 14
	sb_pill.content_margin_right = 14
	sb_pill.content_margin_top = 6
	sb_pill.content_margin_bottom = 6
	_hint_pill.add_theme_stylebox_override("panel", sb_pill)
	_root.add_child(_hint_pill)

	_hint_lbl = Label.new()
	_hint_lbl.theme_type_variation = &"HintLabel"
	_hint_lbl.text = "[Tab] 隐藏界面欣赏 CG"
	_hint_lbl.add_theme_color_override("font_color", Color("#F1E3C5"))
	_hint_pill.add_child(_hint_lbl)

	_layout_ui()


func _layout_ui() -> void:
	if _frame_panel == null:
		return
	var vp := _get_viewport_size_safe()
	var sc := _get_ui_scale()
	var res_sc := vp.y / 1080.0

	var max_w := vp.x * 0.90
	var max_h := vp.y * 0.85
	var frame_w := minf(max_w, max_h * (16.0 / 9.0))
	var frame_h := frame_w * (9.0 / 16.0)
	var frame_x := (vp.x - frame_w) * 0.5
	var frame_y := (vp.y - frame_h) * 0.5 - 12.0 * res_sc
	frame_y = maxf(24.0 * res_sc, frame_y)

	_frame_panel.position = Vector2(frame_x, frame_y)
	_frame_panel.size = Vector2(frame_w, frame_h)

	if _cg_rect != null:
		_cg_rect.pivot_offset = Vector2(frame_w - 20.0, frame_h - 20.0) * 0.5

	if _title_lbl != null:
		_title_lbl.add_theme_font_size_override("font_size", roundi(20.0 * clampf(sc, 0.9, 1.45)))
	if _title_plaque != null:
		_title_plaque.reset_size()
		_title_plaque.position = Vector2(frame_x + 18.0 * res_sc, frame_y + 14.0 * res_sc)

	if _hint_lbl != null:
		_hint_lbl.add_theme_font_size_override("font_size", roundi(15.0 * clampf(sc, 0.9, 1.35)))
	if _hint_pill != null:
		_hint_pill.reset_size()
		var pill_w := maxf(_hint_pill.size.x, _hint_pill.get_combined_minimum_size().x)
		_hint_pill.position = Vector2(frame_x + frame_w - pill_w - 18.0 * res_sc, frame_y + 14.0 * res_sc)

	if _fallback_title_lbl != null:
		_fallback_title_lbl.add_theme_font_size_override("font_size", roundi(28.0 * clampf(sc, 0.9, 1.4)))
	if _fallback_sub_lbl != null:
		_fallback_sub_lbl.add_theme_font_size_override("font_size", roundi(16.0 * clampf(sc, 0.9, 1.3)))


func _load_cg_texture(cg_id: String) -> Texture2D:
	if _tex_cache.has(cg_id):
		return _tex_cache[cg_id] as Texture2D

	var res_path := "%s/%s.png" % [CG_DIR, cg_id]
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			var tex := ImageTexture.create_from_image(img)
			_tex_cache[cg_id] = tex
			return tex
	if ResourceLoader.exists(res_path):
		var loaded := ResourceLoader.load(res_path) as Texture2D
		if loaded != null:
			_tex_cache[cg_id] = loaded
			return loaded
	return null


func _kill_tweens() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = null
	if _zoom_tween != null and _zoom_tween.is_valid():
		_zoom_tween.kill()
	_zoom_tween = null


func _sync_hud_elements() -> void:
	if _title_plaque != null:
		_title_plaque.visible = (not _hud_hidden_for_cg) and (not _active_title_cn.is_empty())
	if _hint_pill != null:
		_hint_pill.visible = true
		_hint_pill.modulate.a = 0.42 if _hud_hidden_for_cg else 0.95
	if _hint_lbl != null:
		_hint_lbl.text = "[Tab] 恢复界面" if _hud_hidden_for_cg else "[Tab] 隐藏界面欣赏 CG"
	_layout_ui()


func show_cg(cg_id: String, title_cn: String = "", instant: bool = false) -> void:
	_build_ui()
	_kill_tweens()

	_active_cg_id = cg_id
	_active_title_cn = title_cn
	_cg_visible = true
	_hud_hidden_for_cg = false

	var tex := _load_cg_texture(cg_id)
	if tex != null:
		_last_used_fallback = false
		_cg_rect.texture = tex
		_cg_rect.visible = true
		_fallback_box.visible = false
	else:
		_last_used_fallback = true
		_cg_rect.texture = null
		_cg_rect.visible = false
		_fallback_box.visible = true
		_fallback_title_lbl.text = title_cn if not title_cn.is_empty() else cg_id
		_fallback_sub_lbl.text = "事件插画加载中 · %s" % cg_id

	if _title_lbl != null:
		_title_lbl.text = ("◆ %s" % title_cn) if not title_cn.is_empty() else ""

	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_method("unlock_cg"):
		gs.call("unlock_cg", cg_id)

	_sync_hud_elements()
	visible = true
	_cg_rect.scale = Vector2.ONE

	if instant:
		_root.modulate.a = 1.0
	else:
		_root.modulate.a = 0.0
		_fade_tween = create_tween()
		_fade_tween.tween_property(_root, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	_zoom_tween = create_tween()
	_zoom_tween.tween_property(_cg_rect, "scale", Vector2(1.03, 1.03), 7.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func hide_cg(instant: bool = false) -> void:
	_kill_tweens()
	_cg_visible = false
	_active_cg_id = ""
	_active_title_cn = ""
	_hud_hidden_for_cg = false

	if not visible or _root == null:
		visible = false
		return

	if instant:
		_root.modulate.a = 0.0
		visible = false
		if _cg_rect != null:
			_cg_rect.texture = null
	else:
		_fade_tween = create_tween()
		_fade_tween.tween_property(_root, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_fade_tween.finished.connect(func():
			if not _cg_visible and is_inside_tree():
				visible = false
				if _cg_rect != null:
					_cg_rect.texture = null
		)


func is_cg_visible() -> bool:
	return _cg_visible and visible


func get_active_cg_id() -> String:
	return _active_cg_id


func is_hud_hidden_for_cg() -> bool:
	return _hud_hidden_for_cg


func set_hud_hidden_for_cg(hidden: bool) -> void:
	if not is_cg_visible() or _hud_hidden_for_cg == hidden:
		return
	_hud_hidden_for_cg = hidden
	_sync_hud_elements()
	cg_hud_toggled.emit(_hud_hidden_for_cg)


func get_debug_snapshot() -> Dictionary:
	return {
		"cg_visible": is_cg_visible(),
		"active_cg_id": _active_cg_id,
		"active_title_cn": _active_title_cn,
		"hud_hidden_for_cg": _hud_hidden_for_cg,
		"last_used_fallback": _last_used_fallback,
		"cached_cg_count": _tex_cache.size(),
	}


func _is_audio_overlay_open() -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	for node in tree.get_nodes_in_group("windbell_audio_overlay"):
		if is_instance_valid(node) and node.has_method("is_open") and bool(node.call("is_open")):
			return true
	return false


func _input(event: InputEvent) -> void:
	if not is_cg_visible() or _is_audio_overlay_open():
		return
	if event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode == KEY_TAB:
			_hud_hidden_for_cg = not _hud_hidden_for_cg
			_sync_hud_elements()
			var am := get_node_or_null("/root/AudioManager")
			if am != null and am.has_method("play_sfx"):
				am.call("play_sfx", "cursor_move", 0.02, -2.0)
			cg_hud_toggled.emit(_hud_hidden_for_cg)
			get_viewport().set_input_as_handled()
