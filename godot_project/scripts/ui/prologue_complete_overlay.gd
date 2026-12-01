extends CanvasLayer
class_name PrologueCompleteOverlay

signal return_to_town_requested
signal return_to_title_requested

const THEME_PATH := "res://assets/ui_round5/windbell_parchment_theme.tres"
const CALLIGRAPHY_FONT_PATH := "res://assets/fonts/round5_ui/MaShanZheng-Regular.ttf"
const BODY_FONT_PATH := "res://assets/fonts/round5_ui/LXGWWenKaiGB-Regular.ttf"
const BODY_MED_FONT_PATH := "res://assets/fonts/round5_ui/LXGWWenKaiGB-Medium.ttf"
const EN_FONT_PATH := "res://assets/fonts/round5_ui/Bitter-Bold.ttf"
const CG_DIR := "res://assets/cg/prologue"
const CURSOR_RIGHT_PATH := "res://assets/ui_round5/kit/cursor_menu_right.png"

const CG_GALLERY_ITEMS := [
	{"id": "cg_p0_01_mia_charm", "title": "防风护符与蜜饼", "scene": "P0_S01 · 米娅面包铺"},
	{"id": "cg_p0_02_wind_resonance", "title": "源初共鸣·晨风合击", "scene": "P0_S03 · 北门草原"},
	{"id": "cg_p0_03_rock_bread_slime", "title": "坚果岩盐包一击必杀", "scene": "P0_S04 · 古磨坊浅层"},
	{"id": "cg_p0_04_orpheus_mural", "title": "五管风琴古雕 Orph-...", "scene": "P0_S04 · 古磨坊石壁"},
	{"id": "cg_p0_05_federal_gauge", "title": "联邦爆表压力表 4-09", "scene": "P0_S05 · 浅层齿轮厅"},
	{"id": "cg_p0_06_kai_lightning_ambush", "title": "竖井雷矢·北境游骑", "scene": "P0_S06 · 竖井口通道"},
]

const FLAG_ORDERED_LABELS := [
	{"flag": "p0_s01_refuse_bread", "label": "【米娅面包铺】委婉推辞硬面包（仍被塞入行囊）"},
	{"flag": "p0_s01_accept_bread", "label": "【米娅面包铺】爽快收下硬面包（敲魔物一定趁手）"},
	{"flag": "p0_s02_inspect_bone", "label": "【北门石阶】优先检查缝隙中的风化骨屑"},
	{"flag": "p0_s02_inspect_scratch", "label": "【北门石阶】优先查看石阶侧边的拖拽刮痕"},
	{"flag": "p0_s03_baron_open", "label": "【北门草原】由巴隆以「铁卫震击」稳住正面"},
	{"flag": "p0_s03_aren_open", "label": "【北门草原】由艾伦以「烈风斩」抢断骷髅先手"},
	{"flag": "p0_s04_scrape_moss", "label": "【古磨坊】用剑背刮开墙上的厚青苔"},
	{"flag": "p0_s04_listen_wind", "label": "【古磨坊】贴近石缝辨听风声来源"},
	{"flag": "P0_S05_TAUNT_FIRST", "label": "【齿轮厅头目】请巴隆沉盾顶住正面"},
	{"flag": "P0_S05_BREAK_FIRST", "label": "【齿轮厅头目】先用风刃试探盾牌破绽"},
	{"flag": "p0_s06_confront", "label": "【竖井口】正面质问北境游骑为何拦路"},
	{"flag": "p0_s06_observe", "label": "【竖井口】点破他三支雷矢故意射偏半寸"},
	{"flag": "p0_s06_probe", "label": "【竖井口】试探他是否冲着地底风脉而来"},
]

const TEXT_DARK := Color("#2A1E1B")
const TITLE_INK := Color("#4B2810")
const ACCENT_INK := Color("#8A4B16")
const HINT_INK := Color("#6E553D")

var _root: Control = null
var _backdrop: ColorRect = null
var _center_wrap: CenterContainer = null
var _panel: PanelContainer = null
var _outer_vbox: VBoxContainer = null
var _en_badge_lbl: Label = null
var _title_lbl: Label = null
var _caption_lbl: Label = null
var _choices_hdr_lbl: Label = null
var _choices_card: PanelContainer = null
var _choices_vbox: VBoxContainer = null
var _items_hdr_lbl: Label = null
var _items_card: PanelContainer = null
var _items_vbox: VBoxContainer = null
var _gallery_hdr_lbl: Label = null
var _gallery_grid: GridContainer = null
var _town_btn: Button = null
var _title_btn: Button = null
var _menu_cursor: TextureRect = null

# Built-in Full CG Lightbox Preview
var _preview_root: Control = null
var _preview_frame: PanelContainer = null
var _preview_tex: TextureRect = null
var _preview_fallback: Label = null
var _preview_title_lbl: Label = null
var _preview_close_btn: Button = null

var _is_open: bool = false
var _preview_cg_id: String = ""
var _btn_idx: int = 0
var _action_buttons: Array[Button] = []
var _cg_tex_cache: Dictionary = {}
var _gallery_cards: Array[Dictionary] = []
var _last_flags: Dictionary = {}
var _last_items: Array = []
var _last_unlocked_cgs: Array = []
var _cursor_time: float = 0.0


func _init() -> void:
	layer = 30
	visible = false


func _ready() -> void:
	_build_ui()
	_apply_layout()
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.has_signal("ui_scale_changed"):
		if not gs.is_connected("ui_scale_changed", Callable(self, "_on_ui_scale_changed")):
			gs.connect("ui_scale_changed", Callable(self, "_on_ui_scale_changed"))
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_apply_layout):
		vp.size_changed.connect(_apply_layout)


func _on_ui_scale_changed(_new_scale: float) -> void:
	_apply_layout()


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


func _build_title_font() -> Font:
	var base := ResourceLoader.load(CALLIGRAPHY_FONT_PATH) as Font if ResourceLoader.exists(CALLIGRAPHY_FONT_PATH) else null
	var fb_med := ResourceLoader.load(BODY_MED_FONT_PATH) as Font if ResourceLoader.exists(BODY_MED_FONT_PATH) else null
	var fb_reg := ResourceLoader.load(BODY_FONT_PATH) as Font if ResourceLoader.exists(BODY_FONT_PATH) else null
	var fallbacks: Array[Font] = []
	if fb_med != null:
		fallbacks.append(fb_med)
	if fb_reg != null:
		fallbacks.append(fb_reg)
	if base != null and not fallbacks.is_empty():
		var fv := FontVariation.new()
		fv.base_font = base
		fv.fallbacks = fallbacks
		return fv
	return base if base != null else (fb_med if fb_med != null else fb_reg)


func _build_en_font() -> Font:
	var base := ResourceLoader.load(EN_FONT_PATH) as Font if ResourceLoader.exists(EN_FONT_PATH) else null
	var fb := ResourceLoader.load(BODY_FONT_PATH) as Font if ResourceLoader.exists(BODY_FONT_PATH) else null
	if base != null and fb != null:
		var fv := FontVariation.new()
		fv.base_font = base
		fv.fallbacks = [fb]
		return fv
	return base if base != null else fb


func _load_cursor_texture() -> Texture2D:
	var abs_path := ProjectSettings.globalize_path(CURSOR_RIGHT_PATH)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	if ResourceLoader.exists(CURSOR_RIGHT_PATH):
		return ResourceLoader.load(CURSOR_RIGHT_PATH) as Texture2D
	return null


func _load_cg_texture(cg_id: String) -> Texture2D:
	if _cg_tex_cache.has(cg_id):
		return _cg_tex_cache[cg_id] as Texture2D
	var res_path := "%s/%s.png" % [CG_DIR, cg_id]
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			var tex := ImageTexture.create_from_image(img)
			_cg_tex_cache[cg_id] = tex
			return tex
	if ResourceLoader.exists(res_path):
		var loaded := ResourceLoader.load(res_path) as Texture2D
		if loaded != null:
			_cg_tex_cache[cg_id] = loaded
			return loaded
	return null


func _clear_children(node: Node) -> void:
	if node == null:
		return
	var list := node.get_children()
	for ch in list:
		node.remove_child(ch)
		ch.queue_free()


func _build_ui() -> void:
	if _root != null:
		return

	_root = Control.new()
	_root.name = "PrologueCompleteRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	var th := _resolve_theme()
	if th != null:
		_root.theme = th
	add_child(_root)

	_backdrop = ColorRect.new()
	_backdrop.name = "CompleteBackdrop"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.08, 0.06, 0.05, 0.74)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_backdrop)

	_center_wrap = CenterContainer.new()
	_center_wrap.name = "CompleteCenterWrap"
	_center_wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	_center_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_center_wrap)

	_panel = PanelContainer.new()
	_panel.name = "PrologueCompletePanel"
	_panel.theme_type_variation = &"SettlementPanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_center_wrap.add_child(_panel)

	_outer_vbox = VBoxContainer.new()
	_outer_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_outer_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel.add_child(_outer_vbox)

	# Header
	_en_badge_lbl = Label.new()
	_en_badge_lbl.text = "ACT 0 COMPLETE  ·  MORNINGWIND CHRONICLES"
	_en_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var en_f := _build_en_font()
	if en_f != null:
		_en_badge_lbl.add_theme_font_override("font", en_f)
	_en_badge_lbl.add_theme_color_override("font_color", ACCENT_INK)
	_outer_vbox.add_child(_en_badge_lbl)

	_title_lbl = Label.new()
	_title_lbl.text = "序章完 · 风车照常运转之日"
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tf := _build_title_font()
	if tf != null:
		_title_lbl.add_theme_font_override("font", tf)
	_title_lbl.add_theme_color_override("font_color", TITLE_INK)
	_title_lbl.add_theme_color_override("font_outline_color", Color("#FFF6DF"))
	_outer_vbox.add_child(_title_lbl)

	_caption_lbl = Label.new()
	_caption_lbl.text = "艾伦一行查明了古磨坊浅层的异变，循着神秘北境游骑留下的线索逼近地底深井……"
	_caption_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_caption_lbl.add_theme_color_override("font_color", HINT_INK)
	_outer_vbox.add_child(_caption_lbl)

	_outer_vbox.add_child(HSeparator.new())

	# Main 2-column content area
	var cols := HBoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 18)
	_outer_vbox.add_child(cols)

	# Left column: Choices + Collected Key Items
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 0.90
	left_col.add_theme_constant_override("separation", 8)
	cols.add_child(left_col)

	_choices_hdr_lbl = Label.new()
	_choices_hdr_lbl.theme_type_variation = &"TitleLabel"
	_choices_hdr_lbl.text = "◆ 序章抉择记录"
	left_col.add_child(_choices_hdr_lbl)

	_choices_card = PanelContainer.new()
	_choices_card.theme_type_variation = &"ParchmentCompact"
	_choices_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choices_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_choices_card.size_flags_stretch_ratio = 1.15
	left_col.add_child(_choices_card)

	var choices_scroll := ScrollContainer.new()
	choices_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choices_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	choices_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_choices_card.add_child(choices_scroll)

	_choices_vbox = VBoxContainer.new()
	_choices_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choices_vbox.add_theme_constant_override("separation", 5)
	choices_scroll.add_child(_choices_vbox)

	_items_hdr_lbl = Label.new()
	_items_hdr_lbl.theme_type_variation = &"TitleLabel"
	_items_hdr_lbl.text = "◆ 已获线索与重要物品"
	left_col.add_child(_items_hdr_lbl)

	_items_card = PanelContainer.new()
	_items_card.theme_type_variation = &"ParchmentCompact"
	_items_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_items_card.size_flags_stretch_ratio = 0.85
	left_col.add_child(_items_card)

	var items_scroll := ScrollContainer.new()
	items_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	items_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	items_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_items_card.add_child(items_scroll)

	_items_vbox = VBoxContainer.new()
	_items_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items_vbox.add_theme_constant_override("separation", 5)
	items_scroll.add_child(_items_vbox)

	# Right column: 6-CG Thumbnail Gallery
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 1.10
	right_col.add_theme_constant_override("separation", 8)
	cols.add_child(right_col)

	_gallery_hdr_lbl = Label.new()
	_gallery_hdr_lbl.theme_type_variation = &"TitleLabel"
	_gallery_hdr_lbl.text = "◆ 序章事件 CG 画廊（点击缩略图查看大图）"
	right_col.add_child(_gallery_hdr_lbl)

	var gallery_card := PanelContainer.new()
	gallery_card.theme_type_variation = &"ParchmentCompact"
	gallery_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gallery_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_child(gallery_card)

	var gallery_center := CenterContainer.new()
	gallery_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gallery_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gallery_card.add_child(gallery_center)

	_gallery_grid = GridContainer.new()
	_gallery_grid.columns = 2
	_gallery_grid.add_theme_constant_override("h_separation", 12)
	_gallery_grid.add_theme_constant_override("v_separation", 8)
	gallery_center.add_child(_gallery_grid)

	# Bottom Buttons Row
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 28)
	_outer_vbox.add_child(btn_row)

	_town_btn = Button.new()
	_town_btn.name = "ReturnToTownBtn"
	_town_btn.theme_type_variation = &"CommandButton"
	_town_btn.focus_mode = Control.FOCUS_NONE
	_town_btn.text = "返回晨风镇自由探索"
	_town_btn.mouse_entered.connect(_on_action_btn_hovered.bind(0))
	_town_btn.pressed.connect(trigger_return_to_town)
	btn_row.add_child(_town_btn)

	_title_btn = Button.new()
	_title_btn.name = "ReturnToTitleBtn"
	_title_btn.theme_type_variation = &"CommandButton"
	_title_btn.focus_mode = Control.FOCUS_NONE
	_title_btn.text = "返回标题界面"
	_title_btn.mouse_entered.connect(_on_action_btn_hovered.bind(1))
	_title_btn.pressed.connect(trigger_return_to_title)
	btn_row.add_child(_title_btn)

	_action_buttons = [_town_btn, _title_btn]

	_menu_cursor = TextureRect.new()
	_menu_cursor.name = "CompleteMenuCursor"
	_menu_cursor.texture = _load_cursor_texture()
	_menu_cursor.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_menu_cursor.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_menu_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_menu_cursor)

	# Full-screen CG Lightbox Modal inside Layer 30
	_preview_root = Control.new()
	_preview_root.name = "CgGalleryLightbox"
	_preview_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_preview_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_preview_root.visible = false
	_root.add_child(_preview_root)

	var pv_bg := ColorRect.new()
	pv_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	pv_bg.color = Color(0.04, 0.03, 0.03, 0.90)
	pv_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	pv_bg.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			close_cg_preview()
	)
	_preview_root.add_child(pv_bg)

	_preview_frame = PanelContainer.new()
	_preview_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb_pv := StyleBoxFlat.new()
	sb_pv.bg_color = Color("#1F1611")
	sb_pv.border_color = Color("#C8963E")
	sb_pv.set_border_width_all(3)
	sb_pv.set_corner_radius_all(8)
	sb_pv.set_content_margin_all(10)
	_preview_frame.add_theme_stylebox_override("panel", sb_pv)
	_preview_root.add_child(_preview_frame)

	_preview_tex = TextureRect.new()
	_preview_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview_tex.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview_tex.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_frame.add_child(_preview_tex)

	_preview_fallback = Label.new()
	_preview_fallback.theme_type_variation = &"TitleLabel"
	_preview_fallback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview_fallback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_preview_fallback.add_theme_color_override("font_color", Color("#F1E3C5"))
	_preview_fallback.visible = false
	_preview_frame.add_child(_preview_fallback)

	var pv_bar := HBoxContainer.new()
	pv_bar.name = "LightboxTopBar"
	pv_bar.add_theme_constant_override("separation", 16)
	_preview_root.add_child(pv_bar)

	var pv_title_card := PanelContainer.new()
	pv_title_card.theme_type_variation = &"ParchmentCompact"
	pv_bar.add_child(pv_title_card)

	_preview_title_lbl = Label.new()
	_preview_title_lbl.theme_type_variation = &"TitleLabel"
	_preview_title_lbl.add_theme_color_override("font_color", TITLE_INK)
	pv_title_card.add_child(_preview_title_lbl)

	_preview_close_btn = Button.new()
	_preview_close_btn.theme_type_variation = &"SubCommandButton"
	_preview_close_btn.focus_mode = Control.FOCUS_NONE
	_preview_close_btn.text = "关闭预览 [Esc]"
	_preview_close_btn.pressed.connect(close_cg_preview)
	pv_bar.add_child(_preview_close_btn)


func _apply_layout() -> void:
	if _panel == null:
		return
	var vp := _get_viewport_size_safe()
	var sc := _get_ui_scale()
	var res_sc := clampf(vp.y / 1080.0, 0.75, 1.45)
	var fit_sc := clampf(sc, 0.85, 1.25) * res_sc

	var modal_w := minf(1240.0 * fit_sc, vp.x - 64.0)
	var modal_h := minf(790.0 * fit_sc, vp.y - 48.0)

	_panel.custom_minimum_size = Vector2(modal_w, modal_h)

	if _outer_vbox != null:
		_outer_vbox.add_theme_constant_override("separation", roundi(8.0 * fit_sc))
	if _en_badge_lbl != null:
		_en_badge_lbl.add_theme_font_size_override("font_size", roundi(14.0 * fit_sc))
	if _title_lbl != null:
		_title_lbl.add_theme_font_size_override("font_size", roundi(42.0 * fit_sc))
		_title_lbl.add_theme_constant_override("outline_size", roundi(4.0 * fit_sc))
	if _caption_lbl != null:
		_caption_lbl.add_theme_font_size_override("font_size", roundi(16.0 * fit_sc))
	if _choices_hdr_lbl != null:
		_choices_hdr_lbl.add_theme_font_size_override("font_size", roundi(18.0 * fit_sc))
	if _items_hdr_lbl != null:
		_items_hdr_lbl.add_theme_font_size_override("font_size", roundi(18.0 * fit_sc))
	if _gallery_hdr_lbl != null:
		_gallery_hdr_lbl.add_theme_font_size_override("font_size", roundi(18.0 * fit_sc))

	# Size CG gallery thumbnails to fit 3 rows cleanly inside modal_h without overflow
	var thumb_w := clampf((modal_w * 0.48 - 110.0) * 0.5, 160.0, 236.0 * fit_sc)
	var max_thumb_h_by_modal := (modal_h - 330.0) / 3.0 - 40.0
	var thumb_h := minf(roundf(thumb_w * (9.0 / 16.0)), maxf(84.0, floorf(max_thumb_h_by_modal)))
	thumb_w = roundf(thumb_h * (16.0 / 9.0))

	for card in _gallery_cards:
		var thumb := card.get("thumb_rect") as Control
		var title_l := card.get("title_lbl") as Label
		if thumb != null and is_instance_valid(thumb):
			thumb.custom_minimum_size = Vector2(thumb_w, thumb_h)
		if title_l != null and is_instance_valid(title_l):
			title_l.add_theme_font_size_override("font_size", roundi(14.0 * fit_sc))

	for btn in _action_buttons:
		if is_instance_valid(btn):
			btn.add_theme_font_size_override("font_size", roundi(19.0 * fit_sc))
			btn.custom_minimum_size = Vector2(248.0 * fit_sc, 44.0 * fit_sc)

	if _menu_cursor != null:
		_menu_cursor.size = Vector2(84.0, 29.0) * fit_sc

	if _preview_frame != null:
		var pv_w := minf(vp.x * 0.88, vp.y * 0.82 * (16.0 / 9.0))
		var pv_h := pv_w * (9.0 / 16.0)
		_preview_frame.position = Vector2((vp.x - pv_w) * 0.5, (vp.y - pv_h) * 0.5 + 16.0)
		_preview_frame.size = Vector2(pv_w, pv_h)
		var pv_bar := _preview_root.get_node_or_null("LightboxTopBar") as Control
		if pv_bar != null:
			pv_bar.position = Vector2(_preview_frame.position.x, maxf(16.0, _preview_frame.position.y - 54.0))

	_panel.reset_size()
	if _panel.size.y > modal_h:
		_panel.size = Vector2(modal_w, modal_h)
	_position_cursor()


func _process(delta: float) -> void:
	if _is_open and _preview_cg_id.is_empty():
		_cursor_time += delta
		_position_cursor()


func _populate_choices(story_flags: Dictionary) -> void:
	_clear_children(_choices_vbox)

	var count := 0
	for entry in FLAG_ORDERED_LABELS:
		var fk := str(entry["flag"])
		if bool(story_flags.get(fk, false)):
			count += 1
			_add_list_label(_choices_vbox, "• " + str(entry["label"]), TEXT_DARK)

	if count == 0:
		_add_list_label(_choices_vbox, "• 沿主线顺畅推进，未记录额外分支。", HINT_INK)


func _populate_items(key_items: Array) -> void:
	_clear_children(_items_vbox)

	if key_items.is_empty():
		_add_list_label(_items_vbox, "• 暂未记录关键物品", HINT_INK)
		return

	for it in key_items:
		_add_list_label(_items_vbox, "• " + str(it), TEXT_DARK)


func _add_list_label(parent: Control, txt: String, col: Color) -> void:
	var lbl := Label.new()
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", roundi(16.0 * clampf(_get_ui_scale(), 0.85, 1.28)))
	lbl.add_theme_color_override("font_color", col)
	lbl.text = txt
	parent.add_child(lbl)


func _make_card_style(bg_col: Color, border_col: Color, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(6)
	return sb


func _populate_gallery(unlocked_cgs: Array) -> void:
	_clear_children(_gallery_grid)
	_gallery_cards.clear()

	var unlocked_set := {}
	for cid in unlocked_cgs:
		unlocked_set[str(cid)] = true

	var unlocked_count := 0
	for item in CG_GALLERY_ITEMS:
		var cg_id := str(item["id"])
		var title := str(item["title"])
		var is_unlocked := unlocked_set.has(cg_id)
		if is_unlocked:
			unlocked_count += 1

		var card_panel := PanelContainer.new()
		card_panel.name = "CgThumbCard_" + cg_id
		card_panel.add_theme_stylebox_override(
			"panel",
			_make_card_style(Color("#EFE0C0") if is_unlocked else Color("#DDD0B8"), Color("#6B4A30"), 2)
		)
		_gallery_grid.add_child(card_panel)

		var inner_v := VBoxContainer.new()
		inner_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner_v.add_theme_constant_override("separation", 4)
		inner_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		inner_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card_panel.add_child(inner_v)

		var thumb_wrap := PanelContainer.new()
		thumb_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb_wrap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var sb_thumb := StyleBoxFlat.new()
		sb_thumb.bg_color = Color("#1F1611")
		sb_thumb.border_color = Color("#C8963E") if is_unlocked else Color("#8B7B66")
		sb_thumb.set_border_width_all(2)
		sb_thumb.set_corner_radius_all(3)
		sb_thumb.set_content_margin_all(2)
		thumb_wrap.add_theme_stylebox_override("panel", sb_thumb)
		inner_v.add_child(thumb_wrap)

		var thumb_clip := Control.new()
		thumb_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb_clip.clip_contents = true
		thumb_clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		thumb_clip.size_flags_vertical = Control.SIZE_EXPAND_FILL
		thumb_wrap.add_child(thumb_clip)

		var thumb_rect := TextureRect.new()
		thumb_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		thumb_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		thumb_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tex := _load_cg_texture(cg_id) if is_unlocked else null
		if tex != null:
			thumb_rect.texture = tex
		else:
			var lock_bg := ColorRect.new()
			lock_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
			lock_bg.color = Color("#2C241E") if is_unlocked else Color("#3E362E")
			lock_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			thumb_clip.add_child(lock_bg)
		thumb_clip.add_child(thumb_rect)

		var title_lbl := Label.new()
		title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_lbl.text = title if is_unlocked else ("%s（未解锁）" % title)
		title_lbl.add_theme_color_override("font_color", TEXT_DARK if is_unlocked else HINT_INK)
		title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner_v.add_child(title_lbl)

		var card_btn := Button.new()
		card_btn.name = "CgThumbBtn_" + cg_id
		card_btn.focus_mode = Control.FOCUS_NONE
		card_btn.disabled = not is_unlocked
		var sb_empty := StyleBoxEmpty.new()
		var sb_hover := _make_card_style(Color(1.0, 0.92, 0.62, 0.16), Color("#D69E36"), 2)
		var sb_press := _make_card_style(Color(0.85, 0.72, 0.42, 0.22), Color("#8A4B16"), 2)
		card_btn.add_theme_stylebox_override("normal", sb_empty)
		card_btn.add_theme_stylebox_override("disabled", sb_empty)
		card_btn.add_theme_stylebox_override("hover", sb_hover)
		card_btn.add_theme_stylebox_override("focus", sb_hover)
		card_btn.add_theme_stylebox_override("pressed", sb_press)
		if is_unlocked:
			card_btn.pressed.connect(open_cg_preview.bind(cg_id))
		card_panel.add_child(card_btn)

		_gallery_cards.append({
			"id": cg_id,
			"card": card_panel,
			"btn": card_btn,
			"thumb_rect": thumb_wrap,
			"title_lbl": title_lbl,
			"unlocked": is_unlocked,
		})

	_gallery_hdr_lbl.text = "◆ 序章事件 CG 画廊（已解锁 %d / %d · 点击大图）" % [unlocked_count, CG_GALLERY_ITEMS.size()]


func open_summary(story_flags: Dictionary, key_items: Array, unlocked_cgs: Array) -> void:
	_build_ui()
	_last_flags = story_flags.duplicate(true)
	_last_items = key_items.duplicate()
	_last_unlocked_cgs = unlocked_cgs.duplicate()

	_populate_choices(story_flags)
	_populate_items(key_items)
	_populate_gallery(unlocked_cgs)

	_preview_cg_id = ""
	if _preview_root != null:
		_preview_root.visible = false
	_btn_idx = 0
	_is_open = true
	visible = true
	_apply_layout()
	_update_btn_highlights()
	_position_cursor.call_deferred()

	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.call("play_sfx", "menu_open", 0.02, -1.0)


func close_summary() -> void:
	_is_open = false
	_preview_cg_id = ""
	if _preview_root != null:
		_preview_root.visible = false
	visible = false


func is_open() -> bool:
	return _is_open and visible


func open_cg_preview(cg_id: String) -> void:
	_build_ui()
	var title := cg_id
	for item in CG_GALLERY_ITEMS:
		if str(item["id"]) == cg_id:
			title = "%s  ·  %s" % [str(item["title"]), str(item["scene"])]
			break
	_preview_cg_id = cg_id
	var tex := _load_cg_texture(cg_id)
	if tex != null:
		_preview_tex.texture = tex
		_preview_tex.visible = true
		_preview_fallback.visible = false
	else:
		_preview_tex.texture = null
		_preview_tex.visible = false
		_preview_fallback.text = "%s\n（插画文件待加载：%s）" % [title, cg_id]
		_preview_fallback.visible = true
	_preview_title_lbl.text = "◆ " + title
	_preview_root.visible = true
	_apply_layout()
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.call("play_sfx", "confirm", 0.02, -1.0)


func close_cg_preview() -> void:
	if _preview_cg_id.is_empty():
		return
	_preview_cg_id = ""
	if _preview_root != null:
		_preview_root.visible = false
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.call("play_sfx", "cancel", 0.02, -1.0)


func trigger_return_to_town() -> void:
	if not _is_open:
		return
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.call("play_sfx", "confirm", 0.02, -1.0)
	close_summary()
	return_to_town_requested.emit()


func trigger_return_to_title() -> void:
	if not _is_open:
		return
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.call("play_sfx", "confirm", 0.02, -1.0)
	close_summary()
	return_to_title_requested.emit()


func get_debug_snapshot() -> Dictionary:
	var unlocked_cnt := 0
	for c in _gallery_cards:
		if bool(c.get("unlocked", false)):
			unlocked_cnt += 1
	return {
		"open": is_open(),
		"preview_cg_id": _preview_cg_id,
		"selected_button_idx": _btn_idx,
		"flags_count": _last_flags.size(),
		"key_items_count": _last_items.size(),
		"unlocked_cgs_count": unlocked_cnt,
		"total_gallery_cgs": _gallery_cards.size(),
		"panel_rect": Rect2(_panel.position, _panel.size) if _panel != null else Rect2(),
	}


func _on_action_btn_hovered(idx: int) -> void:
	if not _is_open or idx == _btn_idx:
		return
	_btn_idx = idx
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.call("play_sfx", "cursor_move", 0.02, -2.0)
	_update_btn_highlights()
	_position_cursor()


func _update_btn_highlights() -> void:
	var th := _resolve_theme()
	var sb_sel: StyleBox = th.get_stylebox("hover", &"CommandButton") if (th != null and th.has_stylebox("hover", &"CommandButton")) else null
	for i in range(_action_buttons.size()):
		var btn := _action_buttons[i]
		if not is_instance_valid(btn):
			continue
		if i == _btn_idx and sb_sel != null:
			btn.add_theme_stylebox_override("normal", sb_sel)
		else:
			btn.remove_theme_stylebox_override("normal")


func _position_cursor() -> void:
	if not _is_open or _menu_cursor == null or _action_buttons.is_empty():
		return
	_menu_cursor.visible = _preview_cg_id.is_empty()
	if not _menu_cursor.visible:
		return
	var btn := _action_buttons[clampi(_btn_idx, 0, _action_buttons.size() - 1)]
	if not is_instance_valid(btn) or not btn.is_visible_in_tree():
		return
	var sc := clampf(_get_ui_scale(), 0.85, 1.25)
	var rect := btn.get_global_rect()
	if rect.size.x < 4.0:
		return
	var bob_x := sin(_cursor_time * 5.2) * 3.5 * sc
	var bob_y := sin(_cursor_time * 3.1) * 1.6 * sc
	_menu_cursor.global_position = Vector2(
		rect.position.x - _menu_cursor.size.x + 14.0 * sc + bob_x,
		rect.position.y + (rect.size.y - _menu_cursor.size.y) * 0.5 + bob_y
	)


func _is_audio_overlay_open() -> bool:
	var tree := get_tree()
	if tree == null:
		return false
	for node in tree.get_nodes_in_group("windbell_audio_overlay"):
		if is_instance_valid(node) and node.has_method("is_open") and bool(node.call("is_open")):
			return true
	return false


func _input(event: InputEvent) -> void:
	if not is_open() or _is_audio_overlay_open():
		return
	if event is InputEventKey:
		var kev := event as InputEventKey
		if not kev.pressed or kev.echo:
			return
		if kev.keycode in [KEY_M, KEY_F10]:
			return
		if not _preview_cg_id.is_empty():
			if kev.keycode in [KEY_ESCAPE, KEY_E, KEY_SPACE, KEY_ENTER]:
				close_cg_preview()
				get_viewport().set_input_as_handled()
			return
		if kev.keycode in [KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT]:
			_btn_idx = 1 - _btn_idx
			var am := get_node_or_null("/root/AudioManager")
			if am != null and am.has_method("play_sfx"):
				am.call("play_sfx", "cursor_move", 0.02, -2.0)
			_update_btn_highlights()
			_position_cursor()
			get_viewport().set_input_as_handled()
		elif kev.keycode in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			if _btn_idx == 0:
				trigger_return_to_town()
			else:
				trigger_return_to_title()
			get_viewport().set_input_as_handled()
