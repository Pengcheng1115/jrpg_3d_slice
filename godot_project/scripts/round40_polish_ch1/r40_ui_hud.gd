extends R39UIHud
class_name R40UIHud

## Round 40 Bright Sunlit B+ HUD Upgrade:
## - Fix #2: Single-handler, zero-allocation, IME-safe dialogue system (`24px` body, `22px` nameplate,
##   `15px` continue/Esc footer, full-box click catcher with 80ms anti-bounce, pre-cached StyleBoxes
##   & portrait textures, strict delegation to `interaction_mgr.request_advance_from_input` / `close_active_ui`).
## - Fix #4: Out-of-combat auto-recovery emerald badge & smooth party HP bar refresh.
## - Ch1 Hooks: West Old Windmill minimap extension (`x in [-345, -96]`), zone banner for
##   `D1 西境古磨坊风脉遗迹` (`x <= -242`), `[F] 传送` quick button emitting `fast_travel_menu_requested`,
##   and `show_wind_seal_awakening_banner()` overlay.

signal fast_travel_menu_requested()

const R40_WEST_ROAD_VIEW_CENTER: Vector2 = Vector2(-218.0, 0.0)
const R40_WEST_ROAD_VIEW_RADIUS_M: float = 132.0
const R40_OLD_MILL_SWITCH_X: float = -242.0
const R40_DLG_CLICK_DEBOUNCE_MS: int = 80

var _r40_dlg_styles_ready: bool = false
var _r40_dlg_alloc_count: int = 0
var _r40_last_dlg_advance_ms: int = -1

var _sb_r40_dlg_card: StyleBoxFlat = null
var _sb_r40_dlg_portrait: StyleBoxFlat = null
var _sb_r40_dlg_nameplate: StyleBoxFlat = null
var _sb_r40_dlg_continue_pill: StyleBoxFlat = null
var _sb_r40_dlg_esc_pill: StyleBoxFlat = null
var _sb_r40_prompt: StyleBoxFlat = null
var _sb_r40_toast: StyleBoxFlat = null
var _sb_r40_help: StyleBoxFlat = null
var _sb_r40_regen_badge: StyleBoxFlat = null
var _sb_r40_regen_done_badge: StyleBoxFlat = null
var _sb_r40_seal_banner: StyleBoxFlat = null

var _r40_portrait_tex_cache: Dictionary = {}

var _dlg_click_catcher: Control = null
var _dlg_footer_hbox: HBoxContainer = null
var _dlg_continue_pill: PanelContainer = null
var _dlg_esc_pill: PanelContainer = null
var _dlg_esc_lbl: Label = null

var _exp_fast_travel_btn: Button = null

var _r40_meta_row: HBoxContainer = null
var _exp_regen_badge: PanelContainer = null
var _exp_regen_dot: ColorRect = null
var _exp_regen_lbl: Label = null
var _r40_was_recovering: bool = false
var _r40_regen_flash_timer: float = 0.0
var _r40_regen_pulse_t: float = 0.0

var _r40_seal_banner: PanelContainer = null
var _r40_seal_icon: TextureRect = null
var _r40_seal_title_lbl: Label = null
var _r40_seal_sub_lbl: Label = null
var _r40_seal_banner_timer: float = 0.0


func _ready() -> void:
	super._ready()
	_invalidate_r39_all_static_caches()
	_apply_layout()


func _build_ui() -> void:
	super._build_ui()
	_init_r40_dialogue_styles()
	_upgrade_r40_dialogue_widgets()
	_build_r40_fast_travel_button()
	_build_r40_regen_badge()
	_build_r40_seal_banner()


# ============================================================================
# Pre-Cached R40 StyleBoxes (Zero Per-Line Allocations)
# ============================================================================

func _init_r40_dialogue_styles() -> void:
	if _r40_dlg_styles_ready:
		return
	_r40_dlg_styles_ready = true

	_sb_r40_dlg_card = _make_flat_box(
		Color(0.988, 0.994, 1.0, 0.975),
		Color(0.875, 0.639, 0.227, 0.96),
		2, 16, 40.0, 30.0
	)
	_sb_r40_dlg_card.shadow_color = Color(0.08, 0.19, 0.30, 0.18)
	_sb_r40_dlg_card.shadow_size = 10
	_sb_r40_dlg_card.shadow_offset = Vector2(0, 4)

	_sb_r40_dlg_portrait = _make_flat_box(
		Color(0.925, 0.965, 0.992, 0.98),
		Color(0.875, 0.639, 0.227, 1.0),
		3, 14, 8.0, 8.0
	)
	_sb_r40_dlg_portrait.shadow_color = Color(0.10, 0.22, 0.34, 0.18)
	_sb_r40_dlg_portrait.shadow_size = 6

	_sb_r40_dlg_nameplate = _make_flat_box(
		Color(0.106, 0.275, 0.412, 0.96),
		Color(0.937, 0.784, 0.435, 1.0),
		2, 12, 20.0, 7.0
	)
	_sb_r40_dlg_nameplate.shadow_color = Color(0.06, 0.16, 0.26, 0.22)
	_sb_r40_dlg_nameplate.shadow_size = 6

	_sb_r40_dlg_continue_pill = _make_flat_box(
		Color(0.906, 0.957, 0.992, 0.96),
		Color(0.427, 0.651, 0.812, 0.92),
		1, 10, 12.0, 4.0
	)
	_sb_r40_dlg_esc_pill = _make_flat_box(
		Color(0.957, 0.976, 0.992, 0.94),
		Color(0.663, 0.773, 0.855, 0.90),
		1, 10, 10.0, 4.0
	)

	_sb_r40_prompt = _make_flat_box(
		Color(0.106, 0.255, 0.380, 0.90),
		Color(0.922, 0.765, 0.420, 0.96),
		2, 18, 22.0, 8.0
	)
	_sb_r40_toast = _make_flat_box(
		Color(0.969, 0.988, 1.0, 0.97),
		Color(0.875, 0.639, 0.227, 1.0),
		2, 12, 22.0, 9.0
	)
	_sb_r40_help = _make_flat_box(
		Color(0.953, 0.976, 0.996, 0.96),
		Color(0.541, 0.714, 0.839, 1.0),
		2, 14, 16.0, 14.0
	)
	_sb_r40_regen_badge = _make_flat_box(
		Color(0.082, 0.353, 0.247, 0.92),
		Color(0.337, 0.851, 0.639, 0.96),
		1, 10, 12.0, 6.0
	)
	_sb_r40_regen_done_badge = _make_flat_box(
		Color(0.114, 0.420, 0.310, 0.92),
		Color(0.922, 0.765, 0.420, 0.96),
		1, 10, 12.0, 6.0
	)
	_sb_r40_seal_banner = _make_flat_box(
		Color(0.071, 0.212, 0.318, 0.94),
		Color(0.937, 0.784, 0.435, 1.0),
		2, 14, 22.0, 14.0
	)
	_sb_r40_seal_banner.shadow_color = Color(0.05, 0.14, 0.22, 0.35)
	_sb_r40_seal_banner.shadow_size = 12


func _apply_r35_bright_restyle() -> void:
	# Override R35's per-call StyleBox allocator with cached R40 styles (zero per-line allocation!)
	_init_r40_dialogue_styles()
	if _vignette_rect != null:
		_vignette_rect.set_anchors_preset(Control.PRESET_TOP_LEFT)
	if _minimap_bezel != null and _sky_gold_bezel_tex != null:
		_minimap_bezel.texture = _sky_gold_bezel_tex
	if _dlg_card != null:
		_dlg_card.add_theme_stylebox_override("panel", _sb_r40_dlg_card)
	if _dlg_portrait_frame != null:
		_dlg_portrait_frame.add_theme_stylebox_override("panel", _sb_r40_dlg_portrait)
	if _dlg_nameplate != null:
		_dlg_nameplate.add_theme_stylebox_override("panel", _sb_r40_dlg_nameplate)
	if _dlg_emblem_icon != null and _theme != null:
		_dlg_emblem_icon.texture = _theme.get_icon("ui_windbell")
	if _prompt_panel != null:
		_prompt_panel.add_theme_stylebox_override("panel", _sb_r40_prompt)
	if _r32_toast_panel != null:
		_r32_toast_panel.add_theme_stylebox_override("panel", _sb_r40_toast)
	if _help_expanded_panel != null:
		_help_expanded_panel.add_theme_stylebox_override("panel", _sb_r40_help)
	if _help_header_btn != null:
		_style_btn_bright(_help_header_btn, true)
	if _elev_panel != null and _sb_menu_card_bright != null:
		_elev_panel.add_theme_stylebox_override("panel", _sb_menu_card_bright)


func _upgrade_r40_dialogue_widgets() -> void:
	if _dlg_wrap == null:
		return
	_apply_r35_bright_restyle()

	if _dlg_body_lbl != null:
		_dlg_body_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	# Build refined footer bar inside _dlg_body_vbox and move _dlg_hint_lbl into continue pill
	if _dlg_body_vbox != null and _dlg_footer_hbox == null:
		_dlg_footer_hbox = HBoxContainer.new()
		_dlg_footer_hbox.name = "R40DialogueFooterBar"
		_dlg_footer_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dlg_footer_hbox.add_theme_constant_override("separation", 10)
		_dlg_body_vbox.add_child(_dlg_footer_hbox)

		var spacer: Control = Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dlg_footer_hbox.add_child(spacer)

		_dlg_continue_pill = PanelContainer.new()
		_dlg_continue_pill.name = "R40DialogueContinuePill"
		_dlg_continue_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dlg_continue_pill.add_theme_stylebox_override("panel", _sb_r40_dlg_continue_pill)
		_dlg_footer_hbox.add_child(_dlg_continue_pill)

		if _dlg_hint_lbl != null:
			if _dlg_hint_lbl.get_parent() != null:
				_dlg_hint_lbl.get_parent().remove_child(_dlg_hint_lbl)
			_dlg_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_dlg_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_dlg_continue_pill.add_child(_dlg_hint_lbl)

		_dlg_esc_pill = PanelContainer.new()
		_dlg_esc_pill.name = "R40DialogueEscPill"
		_dlg_esc_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dlg_esc_pill.add_theme_stylebox_override("panel", _sb_r40_dlg_esc_pill)
		_dlg_footer_hbox.add_child(_dlg_esc_pill)

		_dlg_esc_lbl = Label.new()
		_dlg_esc_lbl.text = "[Esc] 关闭"
		_dlg_esc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_dlg_esc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dlg_esc_pill.add_child(_dlg_esc_lbl)

	# Disconnect legacy R24 _dlg_card.gui_input so we never double-fire on click
	if _dlg_card != null:
		for conn: Dictionary in _dlg_card.gui_input.get_connections():
			var cb: Callable = conn.get("callable", Callable()) as Callable
			if cb.is_valid() and _dlg_card.gui_input.is_connected(cb):
				_dlg_card.gui_input.disconnect(cb)
		_dlg_card.mouse_filter = Control.MOUSE_FILTER_STOP
		_dlg_card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_dlg_card.gui_input.connect(_on_r40_dialogue_hitbox_gui_input)

	for hitbox_ctrl: Control in [_dlg_portrait_frame, _dlg_nameplate]:
		if hitbox_ctrl != null:
			hitbox_ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
			hitbox_ctrl.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			if not hitbox_ctrl.gui_input.is_connected(_on_r40_dialogue_hitbox_gui_input):
				hitbox_ctrl.gui_input.connect(_on_r40_dialogue_hitbox_gui_input)

	if _dlg_click_catcher == null:
		_dlg_click_catcher = Control.new()
		_dlg_click_catcher.name = "R40DialogueFullClickCatcher"
		_dlg_click_catcher.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_dlg_click_catcher.mouse_filter = Control.MOUSE_FILTER_STOP
		_dlg_click_catcher.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_dlg_click_catcher.visible = false
		_dlg_click_catcher.gui_input.connect(_on_r40_dialogue_hitbox_gui_input)
		_dlg_wrap.add_child(_dlg_click_catcher)


# ============================================================================
# Zero-Alloc Portrait Resolution & show_dialogue()
# ============================================================================

func _resolve_r40_portrait_cached(portrait_id: String, expr_idx: int) -> Texture2D:
	var pid_norm: String = portrait_id.strip_edges().to_lower()
	var expr_clamped: int = maxi(0, expr_idx)
	var key: String = "%s:%d" % [pid_norm, expr_clamped]
	if _r40_portrait_tex_cache.has(key):
		return _r40_portrait_tex_cache[key] as Texture2D

	if _theme == null:
		_ensure_theme()

	var tex: Texture2D = null
	if R38UITheme.is_r38_hero_portrait(pid_norm) and _theme != null:
		if _theme is R38UITheme:
			tex = (_theme as R38UITheme).resolve_portrait_variant(pid_norm, expr_clamped)
		else:
			tex = _theme.resolve_portrait(pid_norm)
	if tex == null:
		tex = _resolve_portrait_texture(portrait_id, expr_clamped)

	_r40_portrait_tex_cache[key] = tex
	return tex


func show_dialogue(
	speaker_name: String,
	portrait_id: String,
	expr_idx: int,
	text: String,
	page_hint: String = ""
) -> void:
	if _dlg_wrap == null:
		return
	_init_r40_dialogue_styles()
	var was_open: bool = _dlg_open
	_resident_hide_timer = 0.0
	_dlg_open = true
	_dlg_opened_frame = Engine.get_process_frames()
	if not was_open:
		_r40_last_dlg_advance_ms = -1

	var clean_name: String = speaker_name.strip_edges()
	if clean_name.is_empty():
		clean_name = "晨风镇居民"
	_dlg_name_lbl.text = clean_name
	_dlg_body_lbl.text = text

	var formatted_hint: String = page_hint.strip_edges()
	if formatted_hint.is_empty():
		formatted_hint = "[点击 / E / 空格] 继续"
	elif formatted_hint.begins_with("点击或按 [E / 空格] "):
		formatted_hint = "[点击 / E / 空格] " + formatted_hint.substr("点击或按 [E / 空格] ".length())
	elif formatted_hint.begins_with("按 [E / 空格] "):
		formatted_hint = "[点击 / E / 空格] " + formatted_hint.substr("按 [E / 空格] ".length())
	elif not formatted_hint.contains("点击"):
		formatted_hint = "[点击 / E / 空格] " + formatted_hint

	_dlg_hint_lbl.text = formatted_hint
	_dlg_hint_lbl.visible = true
	if _dlg_footer_hbox != null:
		_dlg_footer_hbox.visible = true
	if _dlg_continue_pill != null:
		_dlg_continue_pill.visible = true
	if _dlg_esc_pill != null:
		_dlg_esc_pill.visible = true

	var ptex: Texture2D = _resolve_r40_portrait_cached(portrait_id, expr_idx)
	if ptex != null:
		_dlg_portrait_rect.texture = ptex
		_dlg_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_dlg_portrait_rect.visible = true
		_dlg_emblem_wrap.visible = false
	else:
		_dlg_portrait_rect.visible = false
		_dlg_emblem_wrap.visible = true
		var badge: String = str(R34_BADGES.get(portrait_id, RESIDENT_BADGES.get(portrait_id, "居民")))
		_dlg_emblem_lbl.text = badge

	_sync_component_visibility()
	_layout_dialogue_and_prompt()


func hide_dialogue() -> void:
	_r40_last_dlg_advance_ms = -1
	super.hide_dialogue()
	_sync_component_visibility()


func _layout_dialogue_and_prompt() -> void:
	if _dlg_wrap == null:
		return
	_init_r40_dialogue_styles()
	var vp: Vector2 = _get_viewport_size_safe()
	var s: float = _scale_factor(vp)
	var margin: float = roundf(24.0 * s)

	var max_side_clear_w: float = vp.x - (roundf(348.0 * s) + margin + 28.0 * s) * 2.0
	var dlg_w: float = clampf(vp.x * 0.54, minf(780.0 * s, max_side_clear_w), max_side_clear_w)
	var port_sz: float = roundf(192.0 * s)
	var card_h: float = roundf(196.0 * s)
	var nameplate_h: float = roundf(48.0 * s)
	var nameplate_rise: float = roundf(22.0 * s)
	var wrap_h: float = maxf(port_sz, card_h + nameplate_rise)

	var card_x: float = port_sz - 14.0 * s
	var card_w: float = dlg_w - card_x
	var pad_l: float = 40.0 * s
	var pad_r: float = 36.0 * s
	var pad_t: float = 38.0 * s
	var pad_b: float = 24.0 * s
	var text_w: float = maxf(240.0, card_w - pad_l - pad_r)

	if _dlg_body_lbl != null:
		_style_label(_dlg_body_lbl, _font_body, roundi(24.0 * s), Color("#132B40"))
		_dlg_body_lbl.add_theme_constant_override("line_spacing", roundi(9.0 * s))
		_dlg_body_lbl.custom_minimum_size = Vector2(text_w, 0.0)
	if _dlg_hint_lbl != null:
		_style_label(_dlg_hint_lbl, _font_ui, roundi(15.0 * s), Color("#18466B"))
	if _dlg_esc_lbl != null:
		_style_label(_dlg_esc_lbl, _font_ui, roundi(15.0 * s), Color("#47637A"))

	if _dlg_card != null and _sb_r40_dlg_card != null:
		_sb_r40_dlg_card.content_margin_left = pad_l
		_sb_r40_dlg_card.content_margin_right = pad_r
		_sb_r40_dlg_card.content_margin_top = pad_t
		_sb_r40_dlg_card.content_margin_bottom = pad_b
		_dlg_card.custom_minimum_size = Vector2(card_w, card_h)
		_dlg_card.reset_size()
		var card_min: Vector2 = _dlg_card.get_combined_minimum_size()
		var actual_card_h: float = maxf(card_h, card_min.y)
		wrap_h = maxf(port_sz, actual_card_h + nameplate_rise)
		_dlg_card.size = Vector2(card_w, actual_card_h)
		_dlg_card.position = Vector2(card_x, wrap_h - actual_card_h)

	_dlg_wrap.size = Vector2(dlg_w, wrap_h)
	_dlg_wrap.position = Vector2((vp.x - dlg_w) * 0.5, vp.y - wrap_h - margin)

	if _dlg_portrait_frame != null:
		_dlg_portrait_frame.size = Vector2(port_sz, port_sz)
		_dlg_portrait_frame.position = Vector2(0.0, wrap_h - port_sz)
		if _dlg_portrait_clip != null:
			_dlg_portrait_clip.custom_minimum_size = Vector2(port_sz - 36.0 * s, port_sz - 36.0 * s)
		if _dlg_emblem_icon != null:
			_dlg_emblem_icon.custom_minimum_size = Vector2(54.0 * s, 54.0 * s)
		if _dlg_emblem_lbl != null:
			_style_label(_dlg_emblem_lbl, _font_ui, roundi(19.0 * s), Color("#132B40"))

	if _dlg_nameplate != null and _dlg_name_lbl != null:
		_style_label(_dlg_name_lbl, _font_ui, roundi(22.0 * s), Color("#FFFDF6"), true)
		_dlg_nameplate.custom_minimum_size = Vector2(roundf(276.0 * s), nameplate_h)
		_dlg_nameplate.reset_size()
		var np_min: Vector2 = _dlg_nameplate.get_combined_minimum_size()
		_dlg_nameplate.size = Vector2(maxf(roundf(276.0 * s), np_min.x), maxf(nameplate_h, np_min.y))
		var np_x: float = port_sz + 16.0 * s
		var card_top: float = _dlg_card.position.y if _dlg_card != null else (wrap_h - card_h)
		var np_y: float = card_top - _dlg_nameplate.size.y * 0.46
		_dlg_nameplate.position = Vector2(np_x, np_y)

	if _dlg_click_catcher != null:
		_dlg_click_catcher.position = Vector2.ZERO
		_dlg_click_catcher.size = _dlg_wrap.size
		_dlg_wrap.move_child(_dlg_click_catcher, _dlg_wrap.get_child_count() - 1)

	_layout_prompt_position()


# ============================================================================
# Single-Handler Dialogue Click & IME-Safe Key Handling
# ============================================================================

func _on_r40_dialogue_hitbox_gui_input(ev: InputEvent) -> void:
	if not _dlg_open:
		return
	if ev is InputEventMouseButton:
		var mb: InputEventMouseButton = ev as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_trigger_r40_dialogue_advance_from_click()
			get_viewport().set_input_as_handled()


func _trigger_r40_dialogue_advance_from_click() -> void:
	if not _dlg_open:
		return
	if Engine.get_process_frames() == _dlg_opened_frame:
		return
	var now_ms: int = Time.get_ticks_msec()
	if _r40_last_dlg_advance_ms >= 0 and now_ms - _r40_last_dlg_advance_ms < R40_DLG_CLICK_DEBOUNCE_MS:
		return
	_r40_last_dlg_advance_ms = now_ms

	var mgr_seq_active: bool = (
		_interaction_mgr_ref != null
		and is_instance_valid(_interaction_mgr_ref)
		and bool(_interaction_mgr_ref.get("_seq_active"))
	)
	if mgr_seq_active:
		if _interaction_mgr_ref.has_method("request_advance_from_input"):
			_interaction_mgr_ref.call("request_advance_from_input", "click")
		else:
			dialogue_advance_requested.emit()
		return

	var runner_active: bool = (
		_dialogue_runner_ref != null
		and is_instance_valid(_dialogue_runner_ref)
		and _dialogue_runner_ref.has_method("is_active")
		and bool(_dialogue_runner_ref.call("is_active"))
	)
	if runner_active:
		dialogue_advance_requested.emit()
	else:
		advance_resident_dialogue()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not _hud_visible or _showcase_preview:
		return
	if not (event is InputEventKey):
		return
	var kev: InputEventKey = event as InputEventKey
	if not kev.pressed or kev.echo:
		return
	var kc: Key = kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode

	if _elev_open:
		if kc == KEY_UP or kc == KEY_W:
			_move_elevator_focus(-1)
			get_viewport().set_input_as_handled()
		elif kc == KEY_DOWN or kc == KEY_S:
			_move_elevator_focus(1)
			get_viewport().set_input_as_handled()
		elif kc in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E]:
			var chosen_stop: int = int(ELEV_FLOORS[_elev_focus_row]["stop_idx"])
			_confirm_elevator_stop(chosen_stop)
			get_viewport().set_input_as_handled()
		elif kc == KEY_1:
			_confirm_elevator_stop(0)
			get_viewport().set_input_as_handled()
		elif kc == KEY_2:
			_confirm_elevator_stop(1)
			get_viewport().set_input_as_handled()
		elif kc == KEY_3:
			_confirm_elevator_stop(2)
			get_viewport().set_input_as_handled()
		elif kc == KEY_ESCAPE:
			close_elevator_menu()
			elevator_menu_closed.emit()
			get_viewport().set_input_as_handled()
		return

	if _dlg_open:
		var mgr_seq_active: bool = (
			_interaction_mgr_ref != null
			and is_instance_valid(_interaction_mgr_ref)
			and bool(_interaction_mgr_ref.get("_seq_active"))
		)
		if mgr_seq_active:
			if kc in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
				if _interaction_mgr_ref.has_method("request_advance_from_input"):
					_interaction_mgr_ref.call("request_advance_from_input", "hud_key")
				else:
					dialogue_advance_requested.emit()
				get_viewport().set_input_as_handled()
			elif kc == KEY_ESCAPE:
				if _interaction_mgr_ref.has_method("close_active_ui"):
					_interaction_mgr_ref.call("close_active_ui")
				else:
					hide_dialogue()
				get_viewport().set_input_as_handled()
			return

		var runner_active: bool = (
			_dialogue_runner_ref != null
			and is_instance_valid(_dialogue_runner_ref)
			and _dialogue_runner_ref.has_method("is_active")
			and bool(_dialogue_runner_ref.call("is_active"))
		)
		if not runner_active and Engine.get_process_frames() != _dlg_opened_frame:
			if kc in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
				advance_resident_dialogue()
				get_viewport().set_input_as_handled()
			elif kc == KEY_ESCAPE:
				_resident_pages.clear()
				hide_dialogue()
				get_viewport().set_input_as_handled()
		return

	if not _in_combat_hud and kc == KEY_F:
		fast_travel_menu_requested.emit()
		get_viewport().set_input_as_handled()
		return
	if kc == KEY_H:
		set_settings_popover_open(false)
		toggle_controls_help()
		get_viewport().set_input_as_handled()
		return
	if kc == KEY_B and not _in_combat_hud:
		hide_battle_result_banner()
		open_growth_menu_requested.emit("items")
		get_viewport().set_input_as_handled()
		return

	if not handle_hotkeys_internally:
		return


# ============================================================================
# Fast-Travel Button, Out-of-Combat Auto-Recovery Badge & Wind-Seal Banner
# ============================================================================

func _build_r40_fast_travel_button() -> void:
	if _exp_actions_hbox == null or _exp_fast_travel_btn != null:
		return
	_exp_fast_travel_btn = Button.new()
	_exp_fast_travel_btn.name = "ExploreFastTravelButton"
	_exp_fast_travel_btn.text = "[F] 传送"
	_style_btn_glass(_exp_fast_travel_btn, false)
	_exp_fast_travel_btn.pressed.connect(func() -> void: fast_travel_menu_requested.emit())
	_exp_actions_hbox.add_child(_exp_fast_travel_btn)
	if _exp_engage_btn != null and _exp_engage_btn.get_parent() == _exp_actions_hbox:
		_exp_actions_hbox.move_child(_exp_fast_travel_btn, _exp_engage_btn.get_index())


func _build_r40_regen_badge() -> void:
	if _squad_wrap == null or _exp_regen_badge != null:
		return
	_r40_meta_row = HBoxContainer.new()
	_r40_meta_row.name = "R40SquadMetaAndRegenRow"
	_r40_meta_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_r40_meta_row.add_theme_constant_override("separation", 10)
	_squad_wrap.add_child(_r40_meta_row)
	_squad_wrap.move_child(_r40_meta_row, 0)

	if _squad_meta_panel != null and _squad_meta_panel.get_parent() == _squad_wrap:
		_squad_wrap.remove_child(_squad_meta_panel)
		_r40_meta_row.add_child(_squad_meta_panel)

	_exp_regen_badge = PanelContainer.new()
	_exp_regen_badge.name = "OutOfCombatRegenBadge"
	_exp_regen_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_exp_regen_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_exp_regen_badge.add_theme_stylebox_override("panel", _sb_r40_regen_badge)
	_exp_regen_badge.visible = false
	_r40_meta_row.add_child(_exp_regen_badge)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 7)
	_exp_regen_badge.add_child(hb)

	_exp_regen_dot = ColorRect.new()
	_exp_regen_dot.custom_minimum_size = Vector2(9.0, 9.0)
	_exp_regen_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_exp_regen_dot.color = Color("#56D9A3")
	_exp_regen_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(_exp_regen_dot)

	_exp_regen_lbl = Label.new()
	_exp_regen_lbl.text = "脱战休整 · 生命自动回复中"
	_exp_regen_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(_exp_regen_lbl)


func _build_r40_seal_banner() -> void:
	if _root == null or _r40_seal_banner != null:
		return
	_r40_seal_banner = PanelContainer.new()
	_r40_seal_banner.name = "R40WindSealAwakeningBanner"
	_r40_seal_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_r40_seal_banner.visible = false
	_r40_seal_banner.add_theme_stylebox_override("panel", _sb_r40_seal_banner)
	_root.add_child(_r40_seal_banner)

	var hb: HBoxContainer = HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 14)
	_r40_seal_banner.add_child(hb)

	_r40_seal_icon = TextureRect.new()
	if _theme != null:
		_r40_seal_icon.texture = _theme.get_icon("ui_windbell")
	_r40_seal_icon.custom_minimum_size = Vector2(44.0, 44.0)
	_r40_seal_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_r40_seal_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_r40_seal_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_r40_seal_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(_r40_seal_icon)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 3)
	hb.add_child(vb)

	_r40_seal_title_lbl = Label.new()
	_r40_seal_title_lbl.text = "源初风印 · 一阶觉醒：听风之纹"
	_r40_seal_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_r40_seal_title_lbl)

	_r40_seal_sub_lbl = Label.new()
	_r40_seal_sub_lbl.text = "艾伦暴击率 +8%、敏捷 +6，解锁奥义战技「朔风一闪」"
	_r40_seal_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_r40_seal_sub_lbl)


func update_out_of_combat_regen_hud(regen_snap: Dictionary) -> void:
	var recovering: bool = bool(regen_snap.get("recovering", false))
	var completed: bool = bool(regen_snap.get("just_completed", regen_snap.get("completed", false)))
	if _exp_regen_badge == null or _exp_regen_lbl == null:
		return

	if recovering:
		_r40_was_recovering = true
		_r40_regen_flash_timer = 0.0
		_exp_regen_badge.add_theme_stylebox_override("panel", _sb_r40_regen_badge)
		_exp_regen_lbl.text = "脱战休整 · 生命自动回复中"
		if _exp_regen_dot != null:
			_exp_regen_dot.color = Color("#56D9A3")
		refresh_r35_explore_hud()
	elif completed or _r40_was_recovering:
		_r40_was_recovering = false
		_r40_regen_flash_timer = 1.8
		_exp_regen_badge.add_theme_stylebox_override("panel", _sb_r40_regen_done_badge)
		_exp_regen_lbl.text = "全队生命已恢复至 100%"
		if _exp_regen_dot != null:
			_exp_regen_dot.color = Color("#FFE28A")
		refresh_r35_explore_hud()

	_sync_component_visibility()


func show_wind_seal_awakening_banner(title_zh: String, subtitle_zh: String) -> void:
	if _r40_seal_banner == null:
		return
	if _theme != null and _r40_seal_icon != null and _r40_seal_icon.texture == null:
		_r40_seal_icon.texture = _theme.get_icon("ui_windbell")
	if _r40_seal_title_lbl != null:
		_r40_seal_title_lbl.text = title_zh if not title_zh.is_empty() else "源初风印觉醒"
	if _r40_seal_sub_lbl != null:
		_r40_seal_sub_lbl.text = subtitle_zh
	_r40_seal_banner_timer = 4.5
	_r40_seal_banner.modulate.a = 1.0
	_r40_seal_banner.visible = _hud_visible
	_layout_r40_overlays()


func _process(delta: float) -> void:
	super._process(delta)
	if _r40_was_recovering and _exp_regen_badge != null and _exp_regen_badge.visible:
		_r40_regen_pulse_t += delta
		var pulse_a: float = 0.72 + 0.28 * sin(_r40_regen_pulse_t * 5.2)
		if _exp_regen_dot != null:
			_exp_regen_dot.modulate.a = pulse_a
	elif _r40_regen_flash_timer > 0.0:
		_r40_regen_flash_timer = maxf(0.0, _r40_regen_flash_timer - delta)
		if _r40_regen_flash_timer <= 0.0 and _exp_regen_badge != null:
			_exp_regen_badge.visible = false

	if _r40_seal_banner_timer > 0.0 and _r40_seal_banner != null:
		_r40_seal_banner_timer = maxf(0.0, _r40_seal_banner_timer - delta)
		if _r40_seal_banner_timer <= 0.55:
			_r40_seal_banner.modulate.a = clampf(_r40_seal_banner_timer / 0.55, 0.0, 1.0)
		if _r40_seal_banner_timer <= 0.0:
			_r40_seal_banner.visible = false


func _sync_component_visibility() -> void:
	super._sync_component_visibility()
	if _exp_quick_wrap != null:
		_exp_quick_wrap.visible = _hud_visible and (not _in_combat_hud) and (not _dlg_open)
	if _dlg_click_catcher != null:
		_dlg_click_catcher.visible = _hud_visible and _dlg_open
	if _exp_regen_badge != null:
		var regen_vis: bool = _hud_visible and (not _in_combat_hud) and (not _cinema_mode_active) and (_r40_was_recovering or _r40_regen_flash_timer > 0.0)
		_exp_regen_badge.visible = regen_vis
	if _r40_seal_banner != null:
		_r40_seal_banner.visible = _hud_visible and (_r40_seal_banner_timer > 0.0)


func _layout_r35_explore(vp: Vector2, s: float, margin: float, map_d: float) -> void:
	super._layout_r35_explore(vp, s, margin, map_d)
	if _exp_fast_travel_btn != null and _exp_quick_wrap != null:
		for abtn: Button in [_exp_growth_btn, _exp_bag_btn, _exp_quest_btn, _exp_fast_travel_btn, _exp_engage_btn]:
			if abtn != null:
				abtn.add_theme_font_size_override("font_size", roundi(14.0 * s))
		_exp_fast_travel_btn.custom_minimum_size = Vector2(roundf(94.0 * s), roundf(34.0 * s))
		_exp_quick_wrap.reset_size()
		var qw_min: Vector2 = _exp_quick_wrap.get_combined_minimum_size()
		_exp_quick_wrap.size = qw_min
		_exp_quick_wrap.position = Vector2(vp.x - qw_min.x - margin, vp.y - qw_min.y - margin)

	if _r40_meta_row != null and _squad_wrap != null:
		_r40_meta_row.add_theme_constant_override("separation", roundi(10.0 * s))
		if _exp_regen_dot != null:
			_exp_regen_dot.custom_minimum_size = Vector2(roundf(9.0 * s), roundf(9.0 * s))
		if _exp_regen_lbl != null:
			_apply_lbl(_exp_regen_lbl, _font_ui, roundi(14.0 * s), Color("#F4FFF9"), true)
		_squad_wrap.reset_size()
		var sw_min: Vector2 = _squad_wrap.get_combined_minimum_size()
		_squad_wrap.size = sw_min
		_squad_wrap.position = Vector2(margin, vp.y - sw_min.y - margin)

	_layout_r40_overlays()


func _layout_r40_overlays() -> void:
	var vp: Vector2 = _get_viewport_size_safe()
	var s: float = _scale_factor(vp)
	if _r40_seal_banner != null:
		if _r40_seal_icon != null:
			_r40_seal_icon.custom_minimum_size = Vector2(roundf(44.0 * s), roundf(44.0 * s))
		if _r40_seal_title_lbl != null:
			_apply_lbl(_r40_seal_title_lbl, _font_ui, roundi(22.0 * s), Color("#FFE699"), true)
		if _r40_seal_sub_lbl != null:
			_apply_lbl(_r40_seal_sub_lbl, _font_ui, roundi(16.0 * s), Color("#F4FBFF"), false)
		_r40_seal_banner.reset_size()
		var b_min: Vector2 = _r40_seal_banner.get_combined_minimum_size()
		_r40_seal_banner.size = b_min
		_r40_seal_banner.position = Vector2(roundf((vp.x - b_min.x) * 0.5), roundf(76.0 * s))


# ============================================================================
# Chapter 1 West Old Windmill Minimap Domain (`x in [-345, -96]`) & Landmarks
# ============================================================================

func _get_r39_minimap_domain(pos: Vector3) -> int:
	if pos.z >= R38_SOUTH_BAY_SWITCH_Z:
		return 3
	if pos.z <= R39_NORTH_WORLD_SWITCH_Z:
		return 6
	if pos.z <= R37_HIGHLANDS_SWITCH_Z:
		return 2
	if pos.z <= R34_OUTSKIRTS_SWITCH_Z:
		return 1
	if pos.x >= R39_EAST_ROAD_SWITCH_X and absf(pos.z) <= 85.0:
		return 4
	if pos.x <= R39_WEST_ROAD_SWITCH_X and absf(pos.z) <= 88.0:
		return 5
	return 0


func _get_domain_view_params(dom: int) -> Array:
	if dom == 5:
		return [R40_WEST_ROAD_VIEW_CENTER, R40_WEST_ROAD_VIEW_RADIUS_M]
	return super._get_domain_view_params(dom)


func set_area_by_position(
	world_pos: Vector3,
	in_interior: bool = false,
	interior_title: String = "",
	floor_tag: String = ""
) -> void:
	var is_explicit_ext_floor: bool = (not interior_title.is_empty() and ("顶楼" in interior_title or "露台" in interior_title or "花园" in interior_title or "茶园" in interior_title))
	if not in_interior and not is_explicit_ext_floor and world_pos.x <= R40_OLD_MILL_SWITCH_X and absf(world_pos.z) <= 52.0:
		var area_dom: int = _get_r39_minimap_domain(world_pos)
		if area_dom != _get_r39_minimap_domain(_player_pos) or world_pos.distance_squared_to(_player_pos) > 16.0:
			_player_pos = world_pos
			_request_r39_minimap_refresh()

		var key: String = "r40_west_old_mill"
		var display: String = "西境古磨坊遗迹 · +9m 风脉深井遗构"
		var pill_space: String = "西境遗迹"
		var pill_floor: String = "+9m 古磨坊风脉"

		_in_isolated_pocket = false
		_in_interior = false
		_interior_title = ""
		if key != _current_area_key:
			var should_anim: bool = not _current_area_key.is_empty()
			_current_area_key = key
			show_area_banner(display, should_anim)
		if not _has_explicit_space_floor and _space_floor_lbl != null:
			_space_title_text = pill_space
			_floor_label_text = pill_floor
			var next_txt: String = "%s · %s" % [pill_space, pill_floor]
			if _space_floor_lbl.text != next_txt:
				_space_floor_lbl.text = next_txt
				var vp: Vector2 = _get_viewport_size_safe()
				var s: float = _scale_factor(vp)
				_layout_r31_pills(s, roundf(24.0 * s))
				_sync_component_visibility()
		if _space_floor_panel != null and _space_floor_panel.visible:
			_space_floor_panel.visible = false
		if _banner_panel != null and _banner_panel.visible:
			_banner_panel.visible = false
		if _banner_lbl != null:
			_sync_zone_ribbon_from_banner(display)
		_update_objective_label()
		if _minimap_wrap != null and _minimap_wrap.visible != (_hud_visible and (not _in_combat_hud) and (not _cinema_mode_active)):
			_minimap_wrap.visible = _hud_visible and (not _in_combat_hud) and (not _cinema_mode_active)
		return

	super.set_area_by_position(world_pos, in_interior, interior_title, floor_tag)


func _draw_east_road_static_base(canvas: Control) -> void:
	super._draw_east_road_static_base(canvas)
	var sz: Vector2 = canvas.size
	var center: Vector2 = sz * 0.5
	var r_inner: float = sz.x * 0.362
	var map_wc: Vector2 = R39_EAST_ROAD_VIEW_CENTER
	var px_per_m: float = r_inner / R39_EAST_ROAD_VIEW_RADIUS_M

	var camp_pt: Vector2 = center + (Vector2(172.0, 10.5) - map_wc) * px_per_m
	if camp_pt.distance_to(center) <= r_inner - 2.5:
		canvas.draw_circle(camp_pt, 3.2, Color("#4A2210"))
		canvas.draw_circle(camp_pt, 2.0, Color("#FF8826"))

	var ws_pt: Vector2 = center + (Vector2(172.0, -9.5) - map_wc) * px_per_m
	if ws_pt.distance_to(center) <= r_inner - 2.5:
		_draw_diamond_marker(canvas, ws_pt, clampf(4.2 * px_per_m, 3.8, 5.6), Color("#4AE0FF"), Color("#164E6B"))


func _draw_west_road_static_base(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	var center: Vector2 = sz * 0.5
	var r_inner: float = sz.x * 0.362
	var map_wc: Vector2 = R40_WEST_ROAD_VIEW_CENTER
	var px_per_m: float = r_inner / R40_WEST_ROAD_VIEW_RADIUS_M

	canvas.draw_circle(center, r_inner + 1.0, Color("#6DA85C"))
	var band_p: PackedVector2Array = _rect_xz_to_screen_poly(-342.0, -70.0, -45.0, 45.0, map_wc, center, px_per_m)
	var band_c: PackedVector2Array = _clip_poly_to_circle(band_p, center, r_inner + 0.2)
	if band_c.size() >= 3:
		canvas.draw_colored_polygon(band_c, Color("#7EB86A"))
		_draw_poly_outline(canvas, band_c, Color("#4E7740"), 1.0)

	# Birch & Pine Groves
	for gv: Array in [
		[Vector2(-132.0, -24.0), 11.0], [Vector2(-178.0, -26.0), 12.0],
		[Vector2(-150.0, 24.0), 11.0], [Vector2(-202.0, 24.0), 12.0],
		[Vector2(-266.0, -28.0), 10.0], [Vector2(-276.0, 28.0), 10.0],
	]:
		var gc: Vector2 = center + ((gv[0] as Vector2) - map_wc) * px_per_m
		var gr: float = float(gv[1]) * px_per_m
		if gc.distance_to(center) + gr <= r_inner - 1.5:
			canvas.draw_circle(gc, gr, Color(0.30, 0.58, 0.27, 0.68))

	# Circular Ancient Stone Ruins Plaza in D1 Old Windmill Clearing
	var ruins_c: Vector2 = center + (Vector2(-304.0, 0.0) - map_wc) * px_per_m
	var ruins_r: float = 18.0 * px_per_m
	if ruins_c.distance_to(center) - ruins_r <= r_inner:
		canvas.draw_circle(ruins_c, ruins_r, Color("#E5D6B5"))
		canvas.draw_arc(ruins_c, ruins_r, 0.0, TAU, 32, Color("#6B5338"), 1.3, true)

	# 14m Cobble Forest Avenue extending into D1 Old Windmill Plaza
	var road_p: PackedVector2Array = _segment_box_to_screen_poly(Vector2(-70.0, 0.0), Vector2(-292.0, 0.0), 14.0, map_wc, center, px_per_m)
	var road_c: PackedVector2Array = _clip_poly_to_circle(road_p, center, r_inner + 0.2)
	if road_c.size() >= 3:
		canvas.draw_colored_polygon(road_c, Color("#F0DFBD"))
		_draw_poly_outline(canvas, road_c, Color("#5E442A"), 1.3)

	# Town West Gate Towers & West Archway
	for gx: float in [-89.5, -242.0]:
		for tz: float in [-7.2, 7.2]:
			var tp: Vector2 = center + (Vector2(gx, tz) - map_wc) * px_per_m
			if tp.distance_to(center) <= r_inner - 2.0:
				canvas.draw_circle(tp, maxf(2.4, 2.6 * px_per_m), Color("#57412E"))
				canvas.draw_circle(tp, maxf(1.4, 1.6 * px_per_m), Color("#CDB897"))

	# Lumberjack Camp & Timber Shelter
	var sh_p: PackedVector2Array = _rect_xz_to_screen_poly(-152.0, -142.0, 10.0, 19.0, map_wc, center, px_per_m)
	var sh_c: PackedVector2Array = _clip_poly_to_circle(sh_p, center, r_inner - 1.2)
	if sh_c.size() >= 3:
		canvas.draw_colored_polygon(sh_c, Color("#B87B43"))
		_draw_poly_outline(canvas, sh_c, Color("#4D2F18"), 1.1)

	# Ancient Old Windmill Tower (-322, -14)
	var mill_pt: Vector2 = center + (Vector2(-322.0, -14.0) - map_wc) * px_per_m
	if mill_pt.distance_to(center) <= r_inner - 3.5:
		canvas.draw_circle(mill_pt, maxf(4.2, 5.2 * px_per_m), Color("#7D5634"))
		canvas.draw_circle(mill_pt, maxf(2.8, 3.4 * px_per_m), Color("#D8C6A8"))

	# Cyan Wind-Vein Conduit Line & Organ Relief Stele (-284, -13.5)
	var conduit_a: Vector2 = center + (Vector2(-312.0, 13.0) - map_wc) * px_per_m
	var conduit_b: Vector2 = center + (Vector2(-284.0, -13.5) - map_wc) * px_per_m
	if conduit_a.distance_to(center) <= r_inner - 2.0 and conduit_b.distance_to(center) <= r_inner - 2.0:
		canvas.draw_line(conduit_a, ruins_c, Color("#3CD5EC"), 1.6, true)
		canvas.draw_line(ruins_c, conduit_b, Color("#3CD5EC"), 1.6, true)

	# West Campfire (-252, +11.0) & West Old Mill Waystone (-248, -9.5)
	var camp_pt: Vector2 = center + (Vector2(-252.0, 11.0) - map_wc) * px_per_m
	if camp_pt.distance_to(center) <= r_inner - 2.5:
		canvas.draw_circle(camp_pt, 3.0, Color("#4A2210"))
		canvas.draw_circle(camp_pt, 1.9, Color("#FF8826"))

	var ws_pt: Vector2 = center + (Vector2(-248.0, -9.5) - map_wc) * px_per_m
	if ws_pt.distance_to(center) <= r_inner - 2.5:
		_draw_diamond_marker(canvas, ws_pt, clampf(4.2 * px_per_m, 3.8, 5.6), Color("#4AE0FF"), Color("#164E6B"))

	# Boss Ruins Plaza Star (-304, 0)
	if ruins_c.distance_to(center) <= r_inner - 2.5:
		_draw_star_marker(canvas, ruins_c, clampf(5.2 * px_per_m, 4.6, 6.8), Color("#FFE169"), Color("#4A2B12"), Color("#3CD5EC"))


# ============================================================================
# Diagnostics Helper
# ============================================================================

func get_r40_dialogue_ui_diagnostics() -> Dictionary:
	var d: Dictionary = get_r39_hud_diagnostics()
	var body_fsz: int = _dlg_body_lbl.get_theme_font_size("font_size") if _dlg_body_lbl != null else 0
	var name_fsz: int = _dlg_name_lbl.get_theme_font_size("font_size") if _dlg_name_lbl != null else 0
	var hint_fsz: int = _dlg_hint_lbl.get_theme_font_size("font_size") if _dlg_hint_lbl != null else 0
	var esc_fsz: int = _dlg_esc_lbl.get_theme_font_size("font_size") if _dlg_esc_lbl != null else 0

	d["r40_dlg_styles_ready"] = _r40_dlg_styles_ready
	d["r40_dlg_alloc_count"] = _r40_dlg_alloc_count
	d["single_handler_dialogue_mode"] = true
	d["dlg_body_font_px"] = body_fsz
	d["dlg_name_font_px"] = name_fsz
	d["dlg_hint_font_px"] = hint_fsz
	d["dlg_esc_font_px"] = esc_fsz
	d["dlg_hitbox_bound"] = (_dlg_click_catcher != null and _dlg_click_catcher.mouse_filter == Control.MOUSE_FILTER_STOP)
	d["exp_quick_wrap_visible"] = (_exp_quick_wrap != null and _exp_quick_wrap.visible)
	d["dlg_portrait_cached_count"] = _r40_portrait_tex_cache.size()
	d["fast_travel_btn_visible"] = (_exp_fast_travel_btn != null and _exp_fast_travel_btn.visible)
	d["regen_badge_visible"] = (_exp_regen_badge != null and _exp_regen_badge.visible)
	d["seal_banner_visible"] = (_r40_seal_banner != null and _r40_seal_banner.visible)
	d["west_domain_x_range"] = [-345, -96]
	return d
