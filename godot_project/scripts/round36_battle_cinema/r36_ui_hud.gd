extends R35UIHud
class_name R36UIHud

## Round 36 Movie-Grade Cut-in Banner, Callout Hierarchy & Theatrical Cinema HUD:
## - Dynamic slanted golden-azure glass Cut-in banner (`show_cinema_cutin`) placed cleanly
##   in the upper-mid frame (y ~ 13%..36%), loading `cutin_<hero>.png` (diagonal feathered
##   RGBA, fallback `portraits/<hero>_3.png`), displaying skill title + `第 N 奏 · X.Xx` badge.
## - Callout typography & anti-overlap hierarchy:
##     * normal = 19px, skill = 20px (upper cast lane), cancel/combo = 22px (side lane),
##     * crit/chain/parry = 36px bold amber-gold with dark contour & elastic pop 1.42 -> 1.0!
## - During Chain Attack cinema mode, gracefully fades minimap, explore pills, and peripheral
##   battle controls so the central clash & Cut-in read cleanly without overlap.

const R36_CUTIN_DIR: String = "res://assets/round36_battle_cinema/cutins"
const R36_CUTIN_HOLD_SEC: float = 1.05
const R36_CUTIN_SLIDE_IN_SEC: float = 0.16
const R36_CUTIN_SLIDE_OUT_SEC: float = 0.20

class _R36CutinCanvas extends Control:
	var elem_color: Color = Color("#64F5C8")
	var slant_px: float = 54.0

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= 8.0 or h <= 8.0:
			return
		var sk: float = clampf(slant_px, 24.0, w * 0.14)

		# Soft drop shadow under slanted banner
		var shadow_pts: PackedVector2Array = PackedVector2Array([
			Vector2(sk + 10.0, 10.0),
			Vector2(w - 2.0, 10.0),
			Vector2(w - sk - 4.0, h + 8.0),
			Vector2(6.0, h + 8.0),
		])
		draw_colored_polygon(shadow_pts, Color(0.02, 0.07, 0.14, 0.56))

		# Main slanted azure-glass body
		var body_pts: PackedVector2Array = PackedVector2Array([
			Vector2(sk, 0.0),
			Vector2(w, 0.0),
			Vector2(w - sk, h),
			Vector2(0.0, h),
		])
		draw_colored_polygon(body_pts, Color(0.082, 0.212, 0.345, 0.88))

		# Luminous azure/elemental diagonal sheen inside right section
		var sheen_pts: PackedVector2Array = PackedVector2Array([
			Vector2(w * 0.38, 4.0),
			Vector2(w - 18.0, 4.0),
			Vector2(w - sk - 18.0, h - 4.0),
			Vector2(w * 0.38 - sk, h - 4.0),
		])
		var sheen_col: Color = elem_color.lerp(Color(0.28, 0.68, 0.88, 1.0), 0.55)
		sheen_col.a = 0.22
		draw_colored_polygon(sheen_pts, sheen_col)

		# Dynamic wind-speed diagonal accent streaks
		for i: int in range(4):
			var y_off: float = h * (0.18 + 0.20 * float(i))
			var x_start: float = w * (0.44 + 0.04 * float(i % 2))
			var x_end: float = w - sk * (y_off / h) - (26.0 + 18.0 * float((i + 1) % 2))
			var streak_col: Color = elem_color.lerp(Color(1.0, 0.90, 0.52, 1.0), 0.38)
			streak_col.a = 0.28 - 0.04 * float(i)
			draw_line(Vector2(x_start, y_off), Vector2(x_end, y_off), streak_col, 2.5 if i % 2 == 0 else 1.5, true)

		# Left diagonal sunlit-gold accent bar
		var left_bar: PackedVector2Array = PackedVector2Array([
			Vector2(sk, 0.0),
			Vector2(sk + 14.0, 0.0),
			Vector2(14.0, h),
			Vector2(0.0, h),
		])
		draw_colored_polygon(left_bar, Color(0.95, 0.78, 0.34, 0.96))

		# Top & bottom golden-azure rails
		var gold_rail: Color = Color(0.96, 0.80, 0.38, 0.96)
		var azure_rail: Color = Color(0.42, 0.84, 0.96, 0.92)
		draw_line(Vector2(sk, 1.5), Vector2(w, 1.5), gold_rail, 3.0, true)
		draw_line(Vector2(0.0, h - 1.5), Vector2(w - sk, h - 1.5), gold_rail, 3.0, true)
		draw_line(Vector2(sk + 8.0, 6.0), Vector2(w - 8.0, 6.0), azure_rail, 1.4, true)
		draw_line(Vector2(8.0, h - 6.0), Vector2(w - sk - 8.0, h - 6.0), azure_rail, 1.4, true)


var _font_callout_crit: Font = null
var _font_callout_norm: Font = null

var _cutin_layer: Control = null
var _cutin_panel: _R36CutinCanvas = null
var _cutin_art_rect: TextureRect = null
var _cutin_art_rects: Dictionary = {}
var _cutin_step_pill: PanelContainer = null
var _cutin_step_lbl: Label = null
var _cutin_hero_lbl: Label = null
var _cutin_art_lbl: Label = null
var _cutin_accent_bar: ColorRect = null

var _cutin_tex_cache: Dictionary = {}
var _cutin_active: bool = false
var _cutin_elapsed: float = 0.0
var _cutin_showcase_pinned: bool = false
var _cutin_last_hero: String = ""
var _cutin_last_art: String = ""
var _cutin_layout_scale: float = -1.0
var _callout_bucket_scale: float = -1.0

var _cinema_mode_active: bool = false
var _cinema_fade_alpha: float = 1.0


func _build_ui() -> void:
	super._build_ui()
	_init_r36_callout_fonts()
	_build_r36_cutin_banner()
	_configure_r36_callout_buckets(_scale_factor(_get_viewport_size_safe()))


func _init_r36_callout_fonts() -> void:
	if _font_num_extra_r35 != null and _font_ui != null:
		var fv_crit: FontVariation = FontVariation.new()
		fv_crit.base_font = _font_num_extra_r35
		fv_crit.fallbacks = [_font_ui]
		_font_callout_crit = fv_crit
	else:
		_font_callout_crit = _font_ui

	if _font_num != null and _font_ui != null:
		var fv_norm: FontVariation = FontVariation.new()
		fv_norm.base_font = _font_num
		fv_norm.fallbacks = [_font_ui]
		_font_callout_norm = fv_norm
	else:
		_font_callout_norm = _font_ui


func _build_r36_cutin_banner() -> void:
	if _root == null:
		return
	_cutin_layer = Control.new()
	_cutin_layer.name = "R36CinemaCutinLayer"
	_cutin_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cutin_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_layer.z_index = 10
	_cutin_layer.visible = true
	_cutin_layer.modulate.a = 0.0
	_root.add_child(_cutin_layer)
	if _r35_callout_layer != null:
		_r35_callout_layer.z_index = 25

	_cutin_panel = _R36CutinCanvas.new()
	_cutin_panel.name = "R36CutinSlantedStrip"
	_cutin_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_layer.add_child(_cutin_panel)

	_cutin_art_rect = TextureRect.new()
	_cutin_art_rect.name = "CutinHeroArt"
	_cutin_art_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cutin_art_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_cutin_art_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_art_rect.visible = false
	_cutin_panel.add_child(_cutin_art_rect)

	_cutin_art_rects.clear()
	for pre_hid_rect: String in ["aren", "baron", "lina", "mia"]:
		var tr_hero: TextureRect = TextureRect.new()
		tr_hero.name = "CutinHeroArt_%s" % pre_hid_rect
		tr_hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr_hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr_hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pre_info: Dictionary = _resolve_cutin_texture(pre_hid_rect)
		tr_hero.texture = pre_info.get("tex", null) as Texture2D
		tr_hero.set_meta("is_wide", bool(pre_info.get("is_wide", false)))
		tr_hero.visible = true
		tr_hero.modulate.a = 0.0
		_cutin_panel.add_child(tr_hero)
		_cutin_art_rects[pre_hid_rect] = tr_hero

	_cutin_step_pill = PanelContainer.new()
	_cutin_step_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb_badge: StyleBoxFlat = StyleBoxFlat.new()
	sb_badge.bg_color = Color(0.11, 0.27, 0.42, 0.94)
	sb_badge.border_color = Color(0.96, 0.80, 0.36, 0.98)
	sb_badge.set_border_width_all(2)
	sb_badge.set_corner_radius_all(8)
	sb_badge.content_margin_left = 14.0
	sb_badge.content_margin_right = 14.0
	sb_badge.content_margin_top = 4.0
	sb_badge.content_margin_bottom = 4.0
	_cutin_step_pill.add_theme_stylebox_override("panel", sb_badge)
	_cutin_panel.add_child(_cutin_step_pill)

	_cutin_step_lbl = Label.new()
	_cutin_step_lbl.text = "第 1 奏 · 1.5x"
	_cutin_step_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_step_pill.add_child(_cutin_step_lbl)

	_cutin_hero_lbl = Label.new()
	_cutin_hero_lbl.text = "艾伦 · 疾风连携"
	_cutin_hero_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_panel.add_child(_cutin_hero_lbl)

	_cutin_art_lbl = Label.new()
	_cutin_art_lbl.text = "苍风疾斩"
	_cutin_art_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_panel.add_child(_cutin_art_lbl)

	_cutin_accent_bar = ColorRect.new()
	_cutin_accent_bar.color = Color("#FFE270")
	_cutin_accent_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cutin_panel.add_child(_cutin_accent_bar)

	# Preload all 4 Cut-in textures, hero/monster portraits & art icons on startup
	# so Chain Attack & combat art swaps incur zero runtime PNG decode spikes
	for pre_hid: String in ["aren", "baron", "lina", "mia"]:
		_resolve_cutin_texture(pre_hid)
	if _theme != null:
		for pk: String in ["aren", "baron", "lina", "mia", "mon_slime", "mon_wolf", "mon_skeleton", "mon_ruin_knight"]:
			_theme.resolve_portrait(pk)
		var icon_seen: Dictionary = {}
		for map_d: Dictionary in [R35UITheme.ART_ICON_MAP, R35UITheme.ROLE_ICON_MAP]:
			for iv: Variant in map_d.values():
				var ik: String = str(iv)
				if not icon_seen.has(ik):
					icon_seen[ik] = true
					_theme.get_icon(ik)
		for extra_ik: String in ["art_heal", "art_taunt", "art_buff", "art_shield", "art_burst", "art_pierce", "art_slash", "art_whirl", "ui_windbell"]:
			if not icon_seen.has(extra_ik):
				icon_seen[extra_ik] = true
				_theme.get_icon(extra_ik)


func _resolve_cutin_texture(hero_id: String) -> Dictionary:
	var clean_h: String = hero_id.strip_edges().to_lower()
	if clean_h.is_empty():
		clean_h = "aren"
	if _cutin_tex_cache.has(clean_h):
		return _cutin_tex_cache[clean_h] as Dictionary

	var res_cutin: String = R36_CUTIN_DIR.path_join("cutin_%s.png" % clean_h)
	var abs_cutin: String = ProjectSettings.globalize_path(res_cutin)
	var tex: Texture2D = null
	var is_wide_cutin: bool = false

	if ResourceLoader.exists(res_cutin):
		var r_v: Resource = ResourceLoader.load(res_cutin)
		if r_v is Texture2D:
			tex = r_v as Texture2D
			is_wide_cutin = tex.get_width() >= 700
	elif FileAccess.file_exists(abs_cutin):
		var img: Image = Image.load_from_file(abs_cutin)
		if img != null and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
			is_wide_cutin = tex.get_width() >= 700

	if tex == null:
		var fb_p: String = "res://assets/portraits/%s_3.png" % clean_h
		var abs_fb: String = ProjectSettings.globalize_path(fb_p)
		var fb_img: Image = null
		if FileAccess.file_exists(abs_fb):
			fb_img = Image.load_from_file(abs_fb)
		elif ResourceLoader.exists(fb_p):
			var r_fb: Resource = ResourceLoader.load(fb_p)
			if r_fb is Texture2D:
				fb_img = (r_fb as Texture2D).get_image()
		if fb_img != null and not fb_img.is_empty():
			var masked: Image = _apply_diagonal_feather_mask(fb_img)
			tex = ImageTexture.create_from_image(masked)
			is_wide_cutin = false

	if tex == null and _theme != null:
		tex = _theme.resolve_portrait(clean_h)
		is_wide_cutin = false

	var out: Dictionary = {"tex": tex, "is_wide": is_wide_cutin}
	_cutin_tex_cache[clean_h] = out
	return out


func _apply_diagonal_feather_mask(src: Image) -> Image:
	var img: Image = src.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var w: int = img.get_width()
	var h: int = img.get_height()
	for y: int in range(h):
		var ny: float = float(y) / float(maxi(1, h - 1))
		var left_edge: float = (1.0 - ny) * 0.16
		var right_edge: float = 1.0 - ny * 0.16
		for x: int in range(w):
			var nx: float = float(x) / float(maxi(1, w - 1))
			var a_left: float = smoothstep(left_edge, left_edge + 0.08, nx)
			var a_right: float = smoothstep(right_edge, right_edge - 0.08, nx)
			var c: Color = img.get_pixel(x, y)
			c.a *= a_left * a_right
			img.set_pixel(x, y, c)
	return img


func show_cinema_cutin(hero_id: String, art_name: String, step_idx: int, mult: float, elem_hex: String) -> void:
	if _cutin_layer == null or _cutin_panel == null:
		return
	var clean_h: String = hero_id.strip_edges().to_lower()
	if clean_h.is_empty():
		clean_h = "aren"
	var elem_col: Color = Color(elem_hex) if (elem_hex.begins_with("#") and (elem_hex.length() == 7 or elem_hex.length() == 9)) else Color("#64F5C8")

	_cutin_last_hero = clean_h
	_cutin_last_art = art_name
	if not _cutin_panel.elem_color.is_equal_approx(elem_col):
		_cutin_panel.elem_color = elem_col
		_cutin_panel.queue_redraw()

	if _cutin_art_rects.has(clean_h):
		if _cutin_art_rect != null:
			_cutin_art_rect.visible = false
		for hk: String in _cutin_art_rects.keys():
			var tr_h: TextureRect = _cutin_art_rects[hk] as TextureRect
			if tr_h != null:
				tr_h.visible = true
				tr_h.modulate.a = 1.0 if (hk == clean_h) else 0.0
	elif _cutin_art_rect != null:
		for hk2: String in _cutin_art_rects.keys():
			var tr_h2: TextureRect = _cutin_art_rects[hk2] as TextureRect
			if tr_h2 != null:
				tr_h2.modulate.a = 0.0
		var art_info: Dictionary = _resolve_cutin_texture(clean_h)
		var tex: Texture2D = art_info.get("tex", null) as Texture2D
		var is_wide: bool = bool(art_info.get("is_wide", false))
		_cutin_art_rect.texture = tex
		_cutin_art_rect.set_meta("is_wide", is_wide)
		_cutin_art_rect.visible = true

	if _cutin_step_lbl != null:
		_cutin_step_lbl.text = "第 %d 奏 · %.1fx" % [maxi(1, step_idx), mult]
	if _cutin_hero_lbl != null:
		var hero_zh: String = _resolve_hero_zh(clean_h)
		_cutin_hero_lbl.text = "%s · 疾风共鸣" % hero_zh
	if _cutin_art_lbl != null:
		_cutin_art_lbl.text = "晨风合奏 · %s" % (art_name if not art_name.is_empty() else "疾风连携")
	if _cutin_accent_bar != null:
		_cutin_accent_bar.color = elem_col.lerp(Color("#FFE47A"), 0.50)

	_cutin_active = true
	_cutin_elapsed = 0.0
	_cutin_layer.visible = true
	_cutin_layer.modulate.a = 1.0 if _hud_visible else 0.0
	if _cutin_layout_scale < 0.0:
		var vp: Vector2 = _get_viewport_size_safe()
		_layout_r36_cutin(vp, _scale_factor(vp))
	_update_cutin_anim(0.0)


func hide_cinema_cutin() -> void:
	_cutin_active = false
	_cutin_elapsed = 0.0
	if _cutin_layer != null:
		_cutin_layer.modulate.a = 0.0


func set_cutin_showcase_pinned(pinned: bool) -> void:
	_cutin_showcase_pinned = pinned
	if pinned and _cutin_active:
		_cutin_elapsed = R36_CUTIN_SLIDE_IN_SEC + 0.08
		_update_cutin_anim(0.0)


func is_cinema_cutin_visible() -> bool:
	return _cutin_active and _cutin_layer != null and _cutin_layer.visible and _cutin_layer.modulate.a > 0.05


func set_cinema_mode(active: bool) -> void:
	_cinema_mode_active = active
	if not active and not _cutin_showcase_pinned:
		hide_cinema_cutin()
	_sync_component_visibility()


func _update_cutin_anim(real_dt: float) -> void:
	if not _cutin_active or _cutin_layer == null or _cutin_panel == null:
		return
	var vp: Vector2 = _get_viewport_size_safe()
	var s: float = _scale_factor(vp)
	var pw: float = _cutin_panel.size.x
	var target_x: float = (vp.x - pw) * 0.5
	var target_y: float = roundf(vp.y * 0.120)

	if _cutin_showcase_pinned:
		_cutin_panel.position = Vector2(target_x, target_y)
		_cutin_panel.modulate.a = 1.0
		_cutin_layer.visible = _hud_visible
		return

	_cutin_elapsed += real_dt
	var total_dur: float = R36_CUTIN_SLIDE_IN_SEC + R36_CUTIN_HOLD_SEC + R36_CUTIN_SLIDE_OUT_SEC
	if _cutin_elapsed >= total_dur:
		hide_cinema_cutin()
		return

	var slide_x: float = 0.0
	var alpha: float = 1.0
	if _cutin_elapsed < R36_CUTIN_SLIDE_IN_SEC:
		var t_in: float = clampf(_cutin_elapsed / R36_CUTIN_SLIDE_IN_SEC, 0.0, 1.0)
		var ease_in: float = 1.0 - pow(1.0 - t_in, 3.0)
		slide_x = lerpf(-280.0 * s, 0.0, ease_in)
		alpha = clampf(t_in * 1.4, 0.0, 1.0)
	elif _cutin_elapsed > R36_CUTIN_SLIDE_IN_SEC + R36_CUTIN_HOLD_SEC:
		var t_out: float = clampf((_cutin_elapsed - (R36_CUTIN_SLIDE_IN_SEC + R36_CUTIN_HOLD_SEC)) / R36_CUTIN_SLIDE_OUT_SEC, 0.0, 1.0)
		slide_x = lerpf(0.0, 220.0 * s, t_out * t_out)
		alpha = 1.0 - t_out

	_cutin_panel.position = Vector2(target_x + slide_x, target_y)
	_cutin_panel.modulate.a = alpha
	_cutin_layer.visible = _hud_visible


func _layout_r36_cutin(vp: Vector2, s: float) -> void:
	if _cutin_panel == null:
		return
	var pw: float = roundf(minf(1160.0 * s, vp.x - 180.0 * s))
	var ph: float = roundf(clampf(vp.y * 0.122, 126.0 * s, 136.0 * s))
	var layout_sig: float = s + vp.x * 0.0001 + vp.y * 0.00001
	var need_style: bool = absf(layout_sig - _cutin_layout_scale) > 0.00005
	if need_style:
		_cutin_layout_scale = layout_sig
		_cutin_panel.slant_px = roundf(42.0 * s)
		_cutin_panel.size = Vector2(pw, ph)
		_cutin_panel.position = Vector2((vp.x - pw) * 0.5, roundf(vp.y * 0.120))
		_cutin_panel.queue_redraw()
		for tr_entry: Variant in _cutin_art_rects.values():
			var tr_e: TextureRect = tr_entry as TextureRect
			if tr_e != null:
				if bool(tr_e.get_meta("is_wide", false)):
					tr_e.position = Vector2(roundf(18.0 * s), roundf(3.0 * s))
					tr_e.size = Vector2(roundf((ph - 6.0 * s) * 3.85), ph - roundf(6.0 * s))
				else:
					tr_e.position = Vector2(roundf(48.0 * s), roundf(4.0 * s))
					tr_e.size = Vector2(roundf(ph * 1.45), ph - roundf(8.0 * s))
		if _cutin_art_rect != null:
			_cutin_art_rect.position = Vector2(roundf(18.0 * s), roundf(3.0 * s))
			_cutin_art_rect.size = Vector2(roundf((ph - 6.0 * s) * 3.85), ph - roundf(6.0 * s))

	var text_x: float = roundf(pw * 0.34)
	if need_style:
		if _cutin_step_pill != null:
			_apply_lbl(_cutin_step_lbl, _font_callout_crit if _font_callout_crit != null else _font_ui, roundi(21.0 * s), Color("#FFE47A"), true)
			_cutin_step_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_cutin_step_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			var pill_sz: Vector2 = Vector2(roundf(166.0 * s), roundf(36.0 * s))
			_cutin_step_pill.custom_minimum_size = pill_sz
			_cutin_step_pill.size = pill_sz
			_cutin_step_pill.position = Vector2(pw - pill_sz.x - roundf(62.0 * s), roundf((ph - pill_sz.y) * 0.5))
		if _cutin_hero_lbl != null:
			_apply_lbl(_cutin_hero_lbl, _font_ui, roundi(16.0 * s), Color("#9AE9F5"), true)
			_cutin_hero_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
			_cutin_hero_lbl.position = Vector2(text_x, roundf(18.0 * s))
			_cutin_hero_lbl.size = Vector2(roundf(pw * 0.36), roundf(24.0 * s))
		if _cutin_art_lbl != null:
			_apply_lbl(_cutin_art_lbl, _font_ui, roundi(34.0 * s), Color("#FFFFFF"), true)
			_cutin_art_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
			_cutin_art_lbl.add_theme_color_override("font_outline_color", Color("#0D2136"))
			_cutin_art_lbl.add_theme_constant_override("outline_size", 7)
			_cutin_art_lbl.position = Vector2(text_x, roundf(44.0 * s))
			_cutin_art_lbl.size = Vector2(roundf(pw * 0.44), roundf(48.0 * s))
		if _cutin_accent_bar != null:
			_cutin_accent_bar.position = Vector2(text_x, roundf(98.0 * s))
			_cutin_accent_bar.size = Vector2(roundf(pw * 0.38), roundf(4.0 * s))
		_configure_r36_callout_buckets(s)


func _layout_r35_combat(vp: Vector2, s: float, margin: float) -> void:
	super._layout_r35_combat(vp, s, margin)
	# Reposition Chain progress bar cleanly right above bottom Chain Picker
	# so the upper-mid y ~ 13%..36% Cut-in lane & central clash stay 100% unobstructed!
	if _cmb_chain_top_panel != null and _cmb_chain_picker_panel != null:
		var ctw: float = roundf(680.0 * s)
		_cmb_chain_top_panel.custom_minimum_size = Vector2(ctw, 0.0)
		_cmb_chain_top_panel.reset_size()
		var ct_min: Vector2 = _cmb_chain_top_panel.get_combined_minimum_size()
		_cmb_chain_top_panel.size = Vector2(ctw, ct_min.y)
		_cmb_chain_top_panel.position = Vector2((vp.x - ctw) * 0.5, _cmb_chain_picker_panel.position.y - ct_min.y - roundf(10.0 * s))
	_layout_r36_cutin(vp, s)


func show_interact_prompt(label_text: String) -> void:
	if _in_combat_hud or _cinema_mode_active:
		hide_interact_prompt()
		return
	super.show_interact_prompt(label_text)


func _sync_component_visibility() -> void:
	super._sync_component_visibility()
	if _in_combat_hud:
		_prompt_open = false
		if _prompt_panel != null:
			_prompt_panel.visible = false
	var chain_vis: bool = (_cmb_chain_overlay != null and _cmb_chain_overlay.visible)
	_cinema_mode_active = _in_combat_hud and chain_vis

	if _cinema_mode_active:
		if _minimap_wrap != null:
			_minimap_wrap.modulate.a = 0.0
			_minimap_wrap.visible = false
		if _r35_explore_root != null:
			_r35_explore_root.modulate.a = 0.0
			_r35_explore_root.visible = false
		for clutter_ctrl: Control in [
			_cmb_left_vbox, _cmb_pos_banner, _cmb_art_cluster,
			_cmb_quick_panel, _cmb_dodge_btn, _cmb_guard_btn, _cmb_telegraph_panel
		]:
			if clutter_ctrl != null:
				clutter_ctrl.modulate.a = 0.0
				clutter_ctrl.visible = false
	else:
		if _minimap_wrap != null:
			_minimap_wrap.modulate.a = 1.0
		if _r35_explore_root != null:
			_r35_explore_root.modulate.a = 1.0
		for restore_ctrl: Control in [
			_cmb_left_vbox, _cmb_pos_banner, _cmb_art_cluster,
			_cmb_quick_panel, _cmb_dodge_btn, _cmb_guard_btn
		]:
			if restore_ctrl != null:
				restore_ctrl.modulate.a = 1.0
				restore_ctrl.visible = _hud_visible and _in_combat_hud
		if _cmb_telegraph_panel != null:
			_cmb_telegraph_panel.modulate.a = 1.0

	if _cutin_layer != null:
		_cutin_layer.visible = true
		_cutin_layer.modulate.a = 1.0 if (_hud_visible and _cutin_active) else 0.0


func _configure_r36_callout_buckets(s: float) -> void:
	if _callout_pool.is_empty() or is_equal_approx(_callout_bucket_scale, s):
		return
	_callout_bucket_scale = s
	var fixed_sz: Vector2 = Vector2(roundf(380.0 * s), roundf(58.0 * s))
	var crit_font: Font = _font_callout_crit if _font_callout_crit != null else _font_ui
	var norm_font: Font = _font_callout_norm if _font_callout_norm != null else _font_ui
	for i: int in range(_callout_pool.size()):
		var slot: Dictionary = _callout_pool[i] as Dictionary
		var lbl: Label = slot.get("lbl", null) as Label
		if lbl == null:
			continue
		var b_name: String = "skill"
		var b_font: Font = _font_ui
		var b_size: int = roundi(21.0 * s)
		var b_osz: int = 5
		var b_col: Color = Color("#9AE9F5")
		var b_ocol: Color = Color(0.05, 0.14, 0.24, 0.94)
		if i < 4:
			b_name = "crit"
			b_font = crit_font
			b_size = roundi(38.0 * s)
			b_osz = 8
			b_col = Color("#FFF2A6")
			b_ocol = Color("#3A1904")
		elif i < 9:
			b_name = "norm"
			b_font = norm_font
			b_size = roundi(19.0 * s)
			b_osz = 4
			b_col = Color("#FFF8EB")
		lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.size = fixed_sz
		lbl.pivot_offset = fixed_sz * 0.5
		_apply_lbl(lbl, b_font, b_size, b_col, true)
		lbl.add_theme_color_override("font_outline_color", b_ocol)
		lbl.add_theme_constant_override("outline_size", b_osz)
		lbl.visible = true
		if not bool(slot.get("active", false)):
			lbl.modulate.a = 0.0
		slot["_bucket"] = b_name
		slot["_style_col"] = b_col
		slot["_style_ocol"] = b_ocol
		slot["_est_sz"] = Vector2(120.0 * s, float(b_size) * 1.40)


var _deferred_explore_refresh: bool = false


func refresh_party_stats() -> void:
	if _in_combat_hud:
		_deferred_explore_refresh = true
		return
	_deferred_explore_refresh = false
	super.refresh_party_stats()


func refresh_r35_explore_hud() -> void:
	if _in_combat_hud:
		_deferred_explore_refresh = true
		return
	_deferred_explore_refresh = false
	super.refresh_r35_explore_hud()


func update_combat_hud(snapshot: Dictionary, cam_3d: Camera3D = null) -> void:
	super.update_combat_hud(snapshot, cam_3d)
	if not _in_combat_hud and _deferred_explore_refresh:
		_deferred_explore_refresh = false
		super.refresh_party_stats()
		super.refresh_r35_explore_hud()
	var chain_now: bool = bool(snapshot.get("in_combat", false)) and bool(snapshot.get("chain_attack_active", false))
	if chain_now != _cinema_mode_active:
		_cinema_mode_active = chain_now
		_sync_component_visibility()
	if _cinema_mode_active and _cmb_telegraph_panel != null:
		_cmb_telegraph_panel.visible = false


func push_combat_callout(event: Dictionary, cam_3d: Camera3D = null) -> void:
	if _r35_callout_layer == null or _callout_pool.is_empty():
		return
	if cam_3d != null:
		_cam_3d_ref = cam_3d
	var txt: String = str(event.get("text", "")).strip_edges()
	var kind: String = str(event.get("kind", "damage")).to_lower()
	if txt.is_empty() or txt.begins_with("切换主控") or (_cinema_mode_active and kind == "skill"):
		return

	var hex_str: String = str(event.get("color_hex", "#FFF8EB"))
	var vp: Vector2 = _get_viewport_size_safe()
	var s: float = _scale_factor(vp)
	if not is_equal_approx(_callout_bucket_scale, s):
		_configure_r36_callout_buckets(s)

	var want_bucket: String = "skill"
	if kind == "crit" or kind == "chain" or kind == "parry":
		want_bucket = "crit"
	elif kind == "damage" or kind == "heal":
		want_bucket = "norm"

	var bucket_slots: Array[Dictionary] = []
	var slot: Dictionary = {}
	for cand: Dictionary in _callout_pool:
		if str(cand.get("_bucket", "")) == want_bucket:
			bucket_slots.append(cand)
			if slot.is_empty() and not bool(cand["active"]):
				slot = cand
	if slot.is_empty():
		if not bucket_slots.is_empty():
			slot = bucket_slots[_callout_next_idx % bucket_slots.size()]
		else:
			slot = _callout_pool[_callout_next_idx % _callout_pool.size()]

	var col: Color = Color(hex_str) if (hex_str.begins_with("#") and (hex_str.length() == 7 or hex_str.length() == 9)) else Color("#FFF8EB")
	var fsize: int = roundi(19.0 * s)
	var dur: float = 0.92
	var rise: float = 42.0 * s
	var outline_col: Color = Color(0.05, 0.14, 0.24, 0.94)
	var pop_peak: float = 1.18

	match kind:
		"crit", "chain", "parry":
			fsize = roundi(38.0 * s)
			col = Color("#FFF2A6") if kind != "parry" else Color("#FFE675")
			outline_col = Color("#3A1904")
			dur = 1.32
			rise = 52.0 * s
			pop_peak = 1.44
		"heal":
			fsize = roundi(19.0 * s)
			col = Color("#56D9A3")
			dur = 0.95
		"skill":
			fsize = roundi(21.0 * s)
			if not event.has("color_hex") or hex_str.is_empty() or hex_str == "#F8FCFF":
				col = Color("#9AE9F5")
			else:
				col = col.lerp(Color.WHITE, 0.22)
			dur = 1.12
			rise = 48.0 * s
		"cancel", "combo":
			fsize = roundi(21.0 * s)
			col = Color("#FFE270") if kind == "cancel" else Color("#FF9F4A")
			dur = 1.22
			rise = 50.0 * s
			pop_peak = 1.28
		"dodge":
			fsize = roundi(21.0 * s)
			col = Color("#7CEEFF")
			dur = 1.18
			rise = 50.0 * s
			pop_peak = 1.26
		"resonance":
			fsize = roundi(21.0 * s)
			col = Color("#66F0FF")
			dur = 1.28
			rise = 54.0 * s
			pop_peak = 1.32
		_:
			fsize = roundi(19.0 * s)

	var is_enemy_warn: bool = txt.begins_with("⚠")
	if is_enemy_warn:
		col = Color("#FFE47A")
		fsize = roundi(21.0 * s)
		dur = 2.10
		outline_col = Color("#240804")

	var lbl: Label = slot["lbl"] as Label
	lbl.text = txt
	if slot.get("_style_col", Color.TRANSPARENT) != col:
		slot["_style_col"] = col
		lbl.add_theme_color_override("font_color", col)
	if slot.get("_style_ocol", Color.TRANSPARENT) != outline_col:
		slot["_style_ocol"] = outline_col
		lbl.add_theme_color_override("font_outline_color", outline_col)

	var char_w: float = float(fsize) * (0.94 if txt.length() > 3 else 0.72)
	var min_sz: Vector2 = Vector2(clampf(float(txt.length()) * char_w, 62.0 * s, 360.0 * s), float(fsize) * 1.40)
	slot["_est_sz"] = min_sz

	var wp_v: Variant = event.get("world_pos", null)
	var has_wp: bool = wp_v is Vector3
	var wp: Vector3 = (wp_v as Vector3) if has_wp else Vector3.ZERO
	var base_pt: Vector2 = Vector2(vp.x * 0.50, vp.y * 0.45)
	if has_wp and _cam_3d_ref != null and is_instance_valid(_cam_3d_ref):
		if not _cam_3d_ref.is_position_behind(wp):
			base_pt = _cam_3d_ref.unproject_position(wp)

	var min_cx: float = ((180.0 * s) if _cinema_mode_active else (310.0 * s)) + min_sz.x * 0.5
	var max_cx: float = maxf(min_cx, vp.x - ((180.0 * s) if _cinema_mode_active else (350.0 * s)) - min_sz.x * 0.5)
	var min_cy: float = (roundf(vp.y * 0.258) if (_cinema_mode_active and _cutin_active) else (92.0 * s)) + min_sz.y * 0.5
	var max_cy: float = maxf(min_cy, vp.y - 236.0 * s - min_sz.y * 0.5)

	var lane_sign: float = -1.0 if ((_callout_next_idx % 2) == 0) else 1.0
	var lane_xs: Array[float] = []
	var row_ys: Array[float] = []
	if kind == "skill":
		lane_xs = [0.0, -96.0 * s, 96.0 * s, -184.0 * s, 184.0 * s]
		row_ys = [-82.0 * s, -122.0 * s, -162.0 * s, -44.0 * s]
	elif kind == "cancel" or kind == "combo" or kind == "dodge" or kind == "resonance":
		lane_xs = [122.0 * s * lane_sign, -122.0 * s * lane_sign, 204.0 * s * lane_sign, -204.0 * s * lane_sign, 0.0]
		row_ys = [-18.0 * s, -58.0 * s, 26.0 * s, -98.0 * s, 66.0 * s]
	elif kind == "crit" or kind == "chain" or kind == "parry":
		if _cinema_mode_active:
			lane_xs = [110.0 * s, -110.0 * s, 175.0 * s, 0.0, -175.0 * s]
			row_ys = [-24.0 * s, 28.0 * s, -72.0 * s, 78.0 * s]
		else:
			lane_xs = [48.0 * s, -68.0 * s, 118.0 * s, -138.0 * s, 0.0]
			row_ys = [-34.0 * s, -76.0 * s, 26.0 * s, 74.0 * s]
	else:
		lane_xs = [54.0 * s, -64.0 * s, 118.0 * s, -124.0 * s, 0.0]
		row_ys = [-28.0 * s, 44.0 * s, -68.0 * s, 86.0 * s, 122.0 * s]

	var best_offset: Vector2 = Vector2(lane_xs[0], row_ys[0])
	var best_score: float = -1e9
	var found_clear: bool = false
	for dy: float in row_ys:
		if found_clear:
			break
		for dx: float in lane_xs:
			var cx_mid: float = clampf(base_pt.x + dx, min_cx, max_cx)
			var cy_mid: float = clampf(base_pt.y + dy, min_cy, max_cy)
			var has_hit: bool = false
			var min_clear_dist: float = 1e6
			for other: Dictionary in _callout_pool:
				if other == slot or not bool(other["active"]):
					continue
				var olbl: Label = other["lbl"] as Label
				var osz: Vector2 = other.get("_est_sz", olbl.size) as Vector2
				var ox_mid: float = olbl.position.x + olbl.size.x * 0.5
				var oy_mid: float = olbl.position.y + olbl.size.y * 0.5
				var req_x: float = (min_sz.x + osz.x) * 0.5 + 16.0 * s
				var req_y: float = maxf(50.0 * s if (kind == "crit" or kind == "chain" or kind == "parry") else 38.0 * s, (min_sz.y + osz.y) * 0.5 + 12.0 * s)
				var ddx: float = absf(cx_mid - ox_mid)
				var ddy: float = absf(cy_mid - oy_mid)
				if ddx < req_x and ddy < req_y:
					has_hit = true
					min_clear_dist = minf(min_clear_dist, ddy - req_y)
				else:
					min_clear_dist = minf(min_clear_dist, maxf(ddx - req_x, ddy - req_y))
			if not has_hit:
				best_offset = Vector2(dx, dy)
				found_clear = true
				break
			if min_clear_dist > best_score:
				best_score = min_clear_dist
				best_offset = Vector2(dx, dy)

	_callout_next_idx = (_callout_next_idx + 1) % _callout_pool.size()

	slot["active"] = true
	slot["world_pos"] = wp
	slot["has_world_pos"] = has_wp
	slot["base_screen"] = base_pt
	slot["offset_xy"] = best_offset
	slot["age"] = 0.0
	slot["duration"] = dur
	slot["rise_px"] = rise
	slot["hold_ratio"] = 0.86 if is_enemy_warn else 0.74
	slot["pop_peak"] = pop_peak
	lbl.visible = true
	_position_callout_slot(slot, 0.0)
	if not (_hud_visible and _in_combat_hud and (not _victory_open)):
		lbl.modulate.a = 0.0


func _step_callout_pool(dt: float) -> void:
	for slot: Dictionary in _callout_pool:
		if not bool(slot["active"]):
			continue
		var age: float = float(slot["age"]) + dt
		var dur: float = float(slot["duration"])
		var lbl: Label = slot["lbl"] as Label
		if age >= dur:
			slot["active"] = false
			if lbl != null:
				lbl.modulate.a = 0.0
		else:
			slot["age"] = age
			_position_callout_slot(slot, age)


func clear_combat_callouts() -> void:
	for slot: Dictionary in _callout_pool:
		slot["active"] = false
		var lbl: Label = slot.get("lbl", null) as Label
		if lbl != null:
			lbl.visible = true
			lbl.modulate.a = 0.0
			lbl.scale = Vector2.ONE


func _position_callout_slot(slot: Dictionary, age: float) -> void:
	var lbl: Label = slot["lbl"] as Label
	var vp: Vector2 = _get_viewport_size_safe()
	var s: float = _scale_factor(vp)
	var dur: float = maxf(0.2, float(slot["duration"]))
	var t: float = clampf(age / dur, 0.0, 1.0)

	var base_pt: Vector2 = slot["base_screen"] as Vector2
	if bool(slot["has_world_pos"]) and _cam_3d_ref != null and is_instance_valid(_cam_3d_ref):
		var wp: Vector3 = slot["world_pos"] as Vector3
		if not _cam_3d_ref.is_position_behind(wp):
			base_pt = _cam_3d_ref.unproject_position(wp)
	base_pt += slot["offset_xy"] as Vector2
	base_pt.y -= float(slot["rise_px"]) * (1.0 - pow(1.0 - t, 2.0))

	var sz: Vector2 = lbl.size
	var est_sz: Vector2 = slot.get("_est_sz", sz) as Vector2
	var min_cx: float = ((180.0 * s) if _cinema_mode_active else (310.0 * s)) + est_sz.x * 0.5
	var max_cx: float = maxf(min_cx, vp.x - ((180.0 * s) if _cinema_mode_active else (350.0 * s)) - est_sz.x * 0.5)
	var min_cy: float = (roundf(vp.y * 0.258) if (_cinema_mode_active and _cutin_active) else (92.0 * s)) + est_sz.y * 0.5
	var max_cy: float = maxf(min_cy, vp.y - 236.0 * s - est_sz.y * 0.5)
	var pos_x: float = clampf(base_pt.x, min_cx, max_cx) - sz.x * 0.5
	var pos_y: float = clampf(base_pt.y, min_cy, max_cy) - sz.y * 0.5
	lbl.position = Vector2(pos_x, pos_y)

	var hold_ratio: float = float(slot.get("hold_ratio", 0.74))
	var alpha: float = 1.0
	if t > hold_ratio:
		alpha = clampf((1.0 - t) / maxf(0.05, 1.0 - hold_ratio), 0.0, 1.0)
	lbl.modulate.a = alpha

	var peak: float = float(slot.get("pop_peak", 1.22))
	var pop_s: float = 1.0
	if t < 0.14:
		var pt: float = t / 0.14
		pop_s = lerpf(peak, 1.0, 1.0 - pow(1.0 - pt, 2.2))
	lbl.scale = Vector2(pop_s, pop_s)


func _process(delta: float) -> void:
	super._process(delta)
	if _cutin_active:
		var real_dt: float = clampf(delta / maxf(Engine.time_scale, 0.05), 0.0, 0.08)
		_update_cutin_anim(real_dt)


func get_r36_hud_diagnostics() -> Dictionary:
	var d: Dictionary = get_r35_hud_diagnostics()
	d["cutin_active"] = _cutin_active
	d["cutin_visible"] = is_cinema_cutin_visible()
	d["cutin_last_hero"] = _cutin_last_hero
	d["cutin_last_art"] = _cutin_last_art
	d["cinema_mode_active"] = _cinema_mode_active
	return d
