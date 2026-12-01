extends SceneTree

const MANIFEST_PATH := "res://assets/ui_round5/kit/kit_manifest.json"
const THEME_OUT_PATH := "res://assets/ui_round5/windbell_parchment_theme.tres"

const FONT_WK_REG := "res://assets/fonts/round5_ui/LXGWWenKaiGB-Regular.ttf"
const FONT_WK_MED := "res://assets/fonts/round5_ui/LXGWWenKaiGB-Medium.ttf"
const FONT_BITTER_BOLD := "res://assets/fonts/round5_ui/Bitter-Bold.ttf"
const FONT_BITTER_EXBOLD := "res://assets/fonts/round5_ui/Bitter-ExtraBold.ttf"


func _initialize() -> void:
	var ok := _build_and_save_theme()
	quit(0 if ok else 1)


func _load_manifest() -> Dictionary:
	var abs_path := ProjectSettings.globalize_path(MANIFEST_PATH)
	var text := FileAccess.get_file_as_string(abs_path)
	if text.is_empty():
		push_error("[ThemeGen] Empty or missing manifest: " + abs_path)
		return {}
	var parsed = JSON.parse_string(text)
	if not (parsed is Dictionary):
		push_error("[ThemeGen] Invalid JSON manifest: " + abs_path)
		return {}
	return parsed as Dictionary


func _make_9slice_style(
	tex: Texture2D,
	ns: Dictionary,
	cm_left: float,
	cm_top: float,
	cm_right: float,
	cm_bottom: float,
	stretch_mode: int = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH,
	modulate_col: Color = Color.WHITE
) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = float(ns.get("left", 0))
	sb.texture_margin_top = float(ns.get("top", 0))
	sb.texture_margin_right = float(ns.get("right", 0))
	sb.texture_margin_bottom = float(ns.get("bottom", 0))
	sb.axis_stretch_horizontal = stretch_mode
	sb.axis_stretch_vertical = stretch_mode
	sb.draw_center = true
	sb.modulate_color = modulate_col
	sb.content_margin_left = cm_left
	sb.content_margin_top = cm_top
	sb.content_margin_right = cm_right
	sb.content_margin_bottom = cm_bottom
	return sb


func _build_and_save_theme() -> bool:
	var manifest := _load_manifest()
	if manifest.is_empty():
		return false
	var assets: Dictionary = manifest.get("assets", {})

	var tex_cache: Dictionary = {}
	for aid in [
		"window_frame_9slice",
		"btn_normal_9slice",
		"btn_selected_9slice",
		"btn_disabled_9slice",
		"bar_track_9slice",
		"bar_hp_fill_9slice",
		"bar_hp_delay_fill_9slice",
		"bar_mp_fill_9slice",
		"bar_limit_track_9slice",
		"bar_limit_fill_9slice",
	]:
		if not assets.has(aid):
			push_error("[ThemeGen] Missing asset in kit_manifest.json: " + aid)
			return false
		var res_path := str(assets[aid]["godot_res_path"])
		var tex := ResourceLoader.load(res_path) as Texture2D
		if tex == null:
			push_error("[ThemeGen] Failed to load texture: " + res_path)
			return false
		tex_cache[aid] = tex

	var wk_reg := ResourceLoader.load(FONT_WK_REG) as FontFile
	var wk_med := ResourceLoader.load(FONT_WK_MED) as FontFile
	var bt_bold := ResourceLoader.load(FONT_BITTER_BOLD) as FontFile
	var bt_exbold := ResourceLoader.load(FONT_BITTER_EXBOLD) as FontFile
	if wk_reg == null or wk_med == null or bt_bold == null or bt_exbold == null:
		push_error("[ThemeGen] Failed to load one or more Round 5 fonts")
		return false

	# Tabular-numeral FontVariations for Bitter Bold & ExtraBold (with WenKai fallback for mixed strings)
	var fv_numeric := FontVariation.new()
	fv_numeric.base_font = bt_bold
	fv_numeric.opentype_features = {"tnum": 1}
	fv_numeric.fallbacks = [wk_reg]

	var fv_popup := FontVariation.new()
	fv_popup.base_font = bt_exbold
	fv_popup.opentype_features = {"tnum": 1}
	fv_popup.fallbacks = [wk_med]

	print("[ThemeGen] Numeric opentype_features=", fv_numeric.opentype_features)

	var theme := Theme.new()
	theme.default_font = wk_reg
	theme.default_font_size = 21

	var ink_dark := Color("#2A1E1B")
	var ink_title := Color("#5E3415")
	var ink_hover := Color("#7D3E0A")
	var ink_hint := Color("#6B533E")
	var ink_disabled := Color("#6E6257")

	# -----------------------------------------------------------------------
	# 1. Parchment 9-Slice Window Panels (window_frame_9slice.png, L56/T60/R56/B60)
	# -----------------------------------------------------------------------
	var wf_tex := tex_cache["window_frame_9slice"] as Texture2D
	var wf_ns: Dictionary = assets["window_frame_9slice"]["nine_slice"]

	var sb_panel_default := _make_9slice_style(wf_tex, wf_ns, 28, 24, 28, 24)
	theme.set_stylebox("panel", "PanelContainer", sb_panel_default)
	theme.set_stylebox("panel", "Panel", sb_panel_default)

	var panel_variants := {
		"ParchmentWindow": [30, 26, 30, 26],
		"ParchmentCompact": [22, 16, 22, 16],
		"DialogueBubblePanel": [28, 22, 36, 24],
		"LocationPanel": [28, 20, 28, 20],
		"SettlementPanel": [34, 30, 34, 30],
		"BannerPanel": [32, 16, 32, 16],
	}
	for vname in panel_variants:
		var m: Array = panel_variants[vname]
		theme.set_type_variation(StringName(vname), &"PanelContainer")
		theme.set_stylebox("panel", StringName(vname), _make_9slice_style(wf_tex, wf_ns, m[0], m[1], m[2], m[3]))

	# Fine walnut + brass frame for 2D portraits (works cleanly at 48x48 and 112x112)
	theme.set_type_variation(&"PortraitFramePanel", &"PanelContainer")
	var sb_portrait := StyleBoxFlat.new()
	sb_portrait.bg_color = Color("#4B3323")
	sb_portrait.border_color = Color("#C8963E")
	sb_portrait.set_border_width_all(2)
	sb_portrait.set_corner_radius_all(6)
	sb_portrait.set_content_margin_all(4)
	sb_portrait.shadow_color = Color(0.16, 0.09, 0.05, 0.42)
	sb_portrait.shadow_size = 3
	sb_portrait.shadow_offset = Vector2(0, 2)
	theme.set_stylebox("panel", &"PortraitFramePanel", sb_portrait)

	# -----------------------------------------------------------------------
	# 2. 9-Slice Buttons (btn_{normal,selected,disabled}_9slice.png, L18/T15/R18/B15)
	# -----------------------------------------------------------------------
	var bn_tex := tex_cache["btn_normal_9slice"] as Texture2D
	var bn_ns: Dictionary = assets["btn_normal_9slice"]["nine_slice"]
	var bs_tex := tex_cache["btn_selected_9slice"] as Texture2D
	var bs_ns: Dictionary = assets["btn_selected_9slice"]["nine_slice"]
	var bd_tex := tex_cache["btn_disabled_9slice"] as Texture2D
	var bd_ns: Dictionary = assets["btn_disabled_9slice"]["nine_slice"]

	var sb_btn_norm := _make_9slice_style(bn_tex, bn_ns, 22, 10, 22, 10)
	var sb_btn_sel := _make_9slice_style(bs_tex, bs_ns, 22, 10, 22, 10)
	var sb_btn_press := _make_9slice_style(bs_tex, bs_ns, 22, 10, 22, 10, StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH, Color(0.92, 0.85, 0.76, 1.0))
	var sb_btn_dis := _make_9slice_style(bd_tex, bd_ns, 22, 10, 22, 10)

	theme.set_stylebox("normal", "Button", sb_btn_norm)
	theme.set_stylebox("hover", "Button", sb_btn_sel)
	theme.set_stylebox("focus", "Button", sb_btn_sel)
	theme.set_stylebox("pressed", "Button", sb_btn_press)
	theme.set_stylebox("disabled", "Button", sb_btn_dis)
	theme.set_font("font", "Button", wk_reg)
	theme.set_font_size("font_size", "Button", 22)
	theme.set_color("font_color", "Button", ink_dark)
	theme.set_color("font_hover_color", "Button", ink_hover)
	theme.set_color("font_focus_color", "Button", ink_hover)
	theme.set_color("font_hover_pressed_color", "Button", ink_dark)
	theme.set_color("font_pressed_color", "Button", ink_dark)
	theme.set_color("font_disabled_color", "Button", ink_disabled)
	theme.set_constant("h_separation", "Button", 10)
	theme.set_constant("icon_max_width", "Button", 32)

	# CommandButton: Main battle command menu button (Medium weight)
	theme.set_type_variation(&"CommandButton", &"Button")
	theme.set_font("font", &"CommandButton", wk_med)
	theme.set_font_size("font_size", &"CommandButton", 23)
	theme.set_color("font_color", &"CommandButton", ink_dark)
	theme.set_color("font_hover_color", &"CommandButton", Color("#5E2804"))
	theme.set_color("font_focus_color", &"CommandButton", Color("#5E2804"))
	theme.set_color("font_pressed_color", &"CommandButton", ink_dark)
	theme.set_color("font_disabled_color", &"CommandButton", ink_disabled)
	theme.set_constant("h_separation", &"CommandButton", 10)
	theme.set_constant("icon_max_width", &"CommandButton", 32)

	# SubCommandButton: Compact skill/item submenu button
	theme.set_type_variation(&"SubCommandButton", &"Button")
	theme.set_stylebox("normal", &"SubCommandButton", _make_9slice_style(bn_tex, bn_ns, 18, 8, 18, 8))
	theme.set_stylebox("hover", &"SubCommandButton", _make_9slice_style(bs_tex, bs_ns, 18, 8, 18, 8))
	theme.set_stylebox("focus", &"SubCommandButton", _make_9slice_style(bs_tex, bs_ns, 18, 8, 18, 8))
	theme.set_stylebox("pressed", &"SubCommandButton", _make_9slice_style(bs_tex, bs_ns, 18, 8, 18, 8, StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH, Color(0.92, 0.85, 0.76, 1.0)))
	theme.set_stylebox("disabled", &"SubCommandButton", _make_9slice_style(bd_tex, bd_ns, 18, 8, 18, 8))
	theme.set_font("font", &"SubCommandButton", wk_reg)
	theme.set_font_size("font_size", &"SubCommandButton", 19)
	theme.set_color("font_color", &"SubCommandButton", ink_dark)
	theme.set_color("font_hover_color", &"SubCommandButton", Color("#5E2804"))
	theme.set_color("font_focus_color", &"SubCommandButton", Color("#5E2804"))
	theme.set_color("font_pressed_color", &"SubCommandButton", ink_dark)
	theme.set_color("font_disabled_color", &"SubCommandButton", ink_disabled)
	theme.set_constant("h_separation", &"SubCommandButton", 8)
	theme.set_constant("icon_max_width", &"SubCommandButton", 24)

	# LimitReadyButton: Highlighted golden button when Limit Gauge hits 100%
	theme.set_type_variation(&"LimitReadyButton", &"Button")
	theme.set_stylebox("normal", &"LimitReadyButton", _make_9slice_style(bs_tex, bs_ns, 22, 10, 22, 10))
	theme.set_stylebox("hover", &"LimitReadyButton", _make_9slice_style(bs_tex, bs_ns, 22, 10, 22, 10, StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH, Color(1.07, 1.03, 0.94, 1.0)))
	theme.set_stylebox("focus", &"LimitReadyButton", _make_9slice_style(bs_tex, bs_ns, 22, 10, 22, 10, StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH, Color(1.07, 1.03, 0.94, 1.0)))
	theme.set_stylebox("pressed", &"LimitReadyButton", sb_btn_press)
	theme.set_stylebox("disabled", &"LimitReadyButton", sb_btn_dis)
	theme.set_font("font", &"LimitReadyButton", wk_med)
	theme.set_font_size("font_size", &"LimitReadyButton", 22)
	theme.set_color("font_color", &"LimitReadyButton", Color("#4A1F04"))
	theme.set_color("font_hover_color", &"LimitReadyButton", ink_dark)
	theme.set_color("font_focus_color", &"LimitReadyButton", ink_dark)
	theme.set_color("font_pressed_color", &"LimitReadyButton", ink_dark)
	theme.set_color("font_disabled_color", &"LimitReadyButton", ink_disabled)
	theme.set_constant("h_separation", &"LimitReadyButton", 10)
	theme.set_constant("icon_max_width", &"LimitReadyButton", 32)

	# -----------------------------------------------------------------------
	# 3. Labels & Typography Variants
	# -----------------------------------------------------------------------
	theme.set_font("font", "Label", wk_reg)
	theme.set_font_size("font_size", "Label", 21)
	theme.set_color("font_color", "Label", ink_dark)

	theme.set_type_variation(&"TitleLabel", &"Label")
	theme.set_font("font", &"TitleLabel", wk_med)
	theme.set_font_size("font_size", &"TitleLabel", 24)
	theme.set_color("font_color", &"TitleLabel", ink_title)

	theme.set_type_variation(&"HintLabel", &"Label")
	theme.set_font("font", &"HintLabel", wk_reg)
	theme.set_font_size("font_size", &"HintLabel", 16)
	theme.set_color("font_color", &"HintLabel", ink_hint)

	theme.set_type_variation(&"NumericLabel", &"Label")
	theme.set_font("font", &"NumericLabel", fv_numeric)
	theme.set_font_size("font_size", &"NumericLabel", 20)
	theme.set_color("font_color", &"NumericLabel", ink_dark)

	theme.set_type_variation(&"PopupNumberLabel", &"Label")
	theme.set_font("font", &"PopupNumberLabel", fv_popup)
	theme.set_font_size("font_size", &"PopupNumberLabel", 44)
	theme.set_color("font_color", &"PopupNumberLabel", Color("#FFF7E6"))
	theme.set_color("font_outline_color", &"PopupNumberLabel", ink_dark)
	theme.set_constant("outline_size", &"PopupNumberLabel", 9)

	# -----------------------------------------------------------------------
	# 4. Separators & ProgressBars (9-slice tracks & fills from kit_manifest)
	# -----------------------------------------------------------------------
	var sep_sb := StyleBoxLine.new()
	sep_sb.color = Color("#B8986E")
	sep_sb.thickness = 2
	theme.set_stylebox("separator", "HSeparator", sep_sb)

	var tr_tex := tex_cache["bar_track_9slice"] as Texture2D
	var tr_ns: Dictionary = assets["bar_track_9slice"]["nine_slice"]
	var hp_tex := tex_cache["bar_hp_fill_9slice"] as Texture2D
	var hp_ns: Dictionary = assets["bar_hp_fill_9slice"]["nine_slice"]
	var hpd_tex := tex_cache["bar_hp_delay_fill_9slice"] as Texture2D
	var hpd_ns: Dictionary = assets["bar_hp_delay_fill_9slice"]["nine_slice"]
	var mp_tex := tex_cache["bar_mp_fill_9slice"] as Texture2D
	var mp_ns: Dictionary = assets["bar_mp_fill_9slice"]["nine_slice"]
	var lt_tex := tex_cache["bar_limit_track_9slice"] as Texture2D
	var lt_ns: Dictionary = assets["bar_limit_track_9slice"]["nine_slice"]
	var lf_tex := tex_cache["bar_limit_fill_9slice"] as Texture2D
	var lf_ns: Dictionary = assets["bar_limit_fill_9slice"]["nine_slice"]

	var sb_bar_bg := _make_9slice_style(tr_tex, tr_ns, 4, 3, 4, 3)
	var sb_hp_fill := _make_9slice_style(hp_tex, hp_ns, 0, 0, 0, 0)
	var sb_hpd_fill := _make_9slice_style(hpd_tex, hpd_ns, 0, 0, 0, 0)
	var sb_mp_fill := _make_9slice_style(mp_tex, mp_ns, 0, 0, 0, 0)
	var sb_lim_bg := _make_9slice_style(lt_tex, lt_ns, 8, 6, 10, 6)
	var sb_lim_fill := _make_9slice_style(lf_tex, lf_ns, 0, 0, 0, 0)

	theme.set_stylebox("background", "ProgressBar", sb_bar_bg)
	theme.set_stylebox("fill", "ProgressBar", sb_hp_fill)

	theme.set_type_variation(&"HPBar", &"ProgressBar")
	theme.set_stylebox("background", &"HPBar", sb_bar_bg)
	theme.set_stylebox("fill", &"HPBar", sb_hp_fill)

	theme.set_type_variation(&"HPDelayBar", &"ProgressBar")
	theme.set_stylebox("background", &"HPDelayBar", StyleBoxEmpty.new())
	theme.set_stylebox("fill", &"HPDelayBar", sb_hpd_fill)

	theme.set_type_variation(&"MPBar", &"ProgressBar")
	theme.set_stylebox("background", &"MPBar", sb_bar_bg)
	theme.set_stylebox("fill", &"MPBar", sb_mp_fill)

	theme.set_type_variation(&"LimitBar", &"ProgressBar")
	theme.set_stylebox("background", &"LimitBar", sb_lim_bg)
	theme.set_stylebox("fill", &"LimitBar", sb_lim_fill)

	var err := ResourceSaver.save(theme, THEME_OUT_PATH)
	if err != OK:
		push_error("[ThemeGen] ResourceSaver.save failed err=%d path=%s" % [err, THEME_OUT_PATH])
		return false

	print("[ThemeGen] Saved unified theme -> ", ProjectSettings.globalize_path(THEME_OUT_PATH))
	print("[ThemeGen] Type list: ", theme.get_type_list())
	return true
