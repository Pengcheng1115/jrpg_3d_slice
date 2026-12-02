extends RefCounted

## Exploration HUD, zone/objective ribbons, 3-hero squad strip, OOC auto-recovery,
## quick-item bar, settings popover, toast, seal banner, help overlay & elevator menu
## for UIHud (flattened from R24..R40).

const R35_HELP_ROWS: Array[Array] = [
	["WASD / Shift", "移动 / 冲刺（战斗自由绕侧背）"],
	["[J / K / L / U]", "施放战技 I-IV（普攻后触发风鸣接技）"],
	["[F]", "格挡/精准弹反（看招弹反破衡）"],
	["[I] / [Space]", "释放天赋绝技 / 闪避反击"],
	["战术破局", "破衡打断蓄力/绕背破铁壁"],
	["[Q] / [Z / X]", "3格晨风合奏 / 1格援护拉人"],
	["[1 / 2 / 3]", "战斗中实时切换主控角色"],
	["[5 / 6 / 7 / 8]", "战斗快捷药水与投掷道具"],
	["[R] / [Tab / M]", "锁敌开战 / 养成界面"],
	["[B] / [F1-F4]", "五类行囊 / 探索快捷道具"],
	["[V] / [I] / [U]", "视角切换 / 自动3D / 脱困"],
	["[E] / [H]", "交互对话 / 收起帮助"],
]

const ELEV_FLOORS: Array[Dictionary] = [
	{"stop_idx": 2, "label": "+24m 台地拱廊主城"},
	{"stop_idx": 1, "label": "+12m 崖壁中城栈道"},
	{"stop_idx": 0, "label": "0m 河港商业码头"},
]

const R33_VIGNETTE_SHADER_CODE: String = """shader_type canvas_item;
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 edge_color : source_color = vec4(0.14, 0.09, 0.05, 1.0);
uniform float max_alpha = 0.22;

void fragment() {
	vec2 p = UV * 2.0 - vec2(1.0);
	float dist = length(p);
	float t = smoothstep(0.56, 1.05, dist);
	float a = clamp(t * max_alpha * strength, 0.0, max_alpha);
	COLOR = vec4(edge_color.rgb, a);
}
"""

var hud: UIHud = null


func _init(owner_hud: UIHud = null) -> void:
	hud = owner_hud


func build_vignette_and_fade() -> void:
	var vig_shader: Shader = Shader.new()
	vig_shader.code = R33_VIGNETTE_SHADER_CODE
	hud._vignette_mat = ShaderMaterial.new()
	hud._vignette_mat.shader = vig_shader
	hud._vignette_mat.set_shader_parameter("strength", 0.0)
	hud._vignette_mat.set_shader_parameter("edge_color", Color(0.14, 0.09, 0.05, 1.0))
	hud._vignette_mat.set_shader_parameter("max_alpha", 0.22)

	hud._vignette_rect = ColorRect.new()
	hud._vignette_rect.name = "R33IndoorFocusVignette"
	hud._vignette_rect.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hud._vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._vignette_rect.color = Color(1.0, 1.0, 1.0, 1.0)
	hud._vignette_rect.material = hud._vignette_mat
	hud._vignette_rect.visible = false
	hud._root.add_child(hud._vignette_rect)
	hud._root.move_child(hud._vignette_rect, 0)

	hud._fade_layer = CanvasLayer.new()
	hud._fade_layer.name = "R31DoorFadeLayer"
	hud._fade_layer.layer = 50
	hud._fade_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	hud._fade_layer.visible = false
	hud.add_child(hud._fade_layer)

	hud._fade_rect = ColorRect.new()
	hud._fade_rect.name = "WarmSepiaDoorFadeRect"
	hud._fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud._fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._fade_rect.color = Color(UIHud.SEPIA_FADE_COLOR.r, UIHud.SEPIA_FADE_COLOR.g, UIHud.SEPIA_FADE_COLOR.b, 0.0)
	hud._fade_layer.add_child(hud._fade_rect)


func build_explore_hud() -> void:
	hud._r35_explore_root = Control.new()
	hud._r35_explore_root.name = "R35ExploreHUD"
	hud._r35_explore_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud._r35_explore_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._root.add_child(hud._r35_explore_root)

	# 1. Top-Left Zone Ribbon + Objective/Chest Row + R39 Quest Click Area
	hud._exp_top_left_vbox = VBoxContainer.new()
	hud._exp_top_left_vbox.name = "TopLeftZoneObjective"
	hud._exp_top_left_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._r35_explore_root.add_child(hud._exp_top_left_vbox)

	hud._zone_ribbon_panel = PanelContainer.new()
	hud._zone_ribbon_panel.name = "ZoneRibbon"
	hud._zone_ribbon_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._zone_ribbon_panel.add_theme_stylebox_override("panel", hud._sb_glass_std)
	hud._exp_top_left_vbox.add_child(hud._zone_ribbon_panel)

	var zr_hb: HBoxContainer = HBoxContainer.new()
	zr_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._zone_ribbon_panel.add_child(zr_hb)

	hud._zone_bell_icon = TextureRect.new()
	hud._zone_bell_icon.texture = hud._theme.get_icon("ui_windbell")
	hud._zone_bell_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hud._zone_bell_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hud._zone_bell_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hud._zone_bell_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zr_hb.add_child(hud._zone_bell_icon)

	hud._zone_name_lbl = Label.new()
	hud._zone_name_lbl.text = hud._current_zone_name
	hud._zone_name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud._zone_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zr_hb.add_child(hud._zone_name_lbl)

	hud._zone_tag_pill = PanelContainer.new()
	hud._zone_tag_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._zone_tag_pill.add_theme_stylebox_override("panel", hud._sb_tag_pos)
	zr_hb.add_child(hud._zone_tag_pill)

	hud._zone_tag_lbl = Label.new()
	hud._zone_tag_lbl.text = hud._current_zone_tag
	hud._zone_tag_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud._zone_tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._zone_tag_pill.add_child(hud._zone_tag_lbl)

	hud._obj_chest_panel = PanelContainer.new()
	hud._obj_chest_panel.name = "ObjectiveChestRow"
	hud._obj_chest_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	hud._obj_chest_panel.add_theme_stylebox_override("panel", hud._sb_glass_std)
	hud._exp_top_left_vbox.add_child(hud._obj_chest_panel)

	var oc_hb: HBoxContainer = HBoxContainer.new()
	oc_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._obj_chest_panel.add_child(oc_hb)

	hud._obj_lbl = Label.new()
	hud._obj_lbl.text = "目标 · 巡查晨风北郊与古遗迹"
	hud._obj_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud._obj_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	oc_hb.add_child(hud._obj_lbl)

	hud._obj_sep = ColorRect.new()
	hud._obj_sep.color = Color(0.761, 0.651, 0.451, 0.55)
	hud._obj_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	oc_hb.add_child(hud._obj_sep)

	hud._exp_chest_icon = TextureRect.new()
	hud._exp_chest_icon.texture = hud._theme.get_icon("ui_chest")
	hud._exp_chest_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hud._exp_chest_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hud._exp_chest_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hud._exp_chest_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	oc_hb.add_child(hud._exp_chest_icon)

	hud._exp_chest_lbl = Label.new()
	hud._exp_chest_lbl.text = "宝箱 %d/%d" % [hud._chests_opened, hud._chests_total]
	hud._exp_chest_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud._exp_chest_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	oc_hb.add_child(hud._exp_chest_lbl)

	hud._obj_click_btn = Button.new()
	hud._obj_click_btn.name = "ObjectiveQuestClickBtn"
	hud._obj_click_btn.text = ""
	hud._obj_click_btn.focus_mode = Control.FOCUS_NONE
	hud._obj_click_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	hud._obj_click_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hud._obj_click_btn.tooltip_text = "点击打开任务日志 [J]"
	var sb_obj_empty: StyleBoxFlat = StyleBoxFlat.new()
	sb_obj_empty.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	sb_obj_empty.set_corner_radius_all(8)
	var sb_obj_hov: StyleBoxFlat = StyleBoxFlat.new()
	sb_obj_hov.bg_color = Color(0.847, 0.678, 0.353, 0.14)
	sb_obj_hov.border_color = UIHud.COL_BORDER_GOLD
	sb_obj_hov.set_border_width_all(1)
	sb_obj_hov.set_corner_radius_all(8)
	hud._obj_click_btn.add_theme_stylebox_override("normal", sb_obj_empty)
	hud._obj_click_btn.add_theme_stylebox_override("hover", sb_obj_hov)
	hud._obj_click_btn.add_theme_stylebox_override("pressed", sb_obj_hov)
	hud._obj_click_btn.add_theme_stylebox_override("focus", sb_obj_empty)
	hud._obj_click_btn.pressed.connect(func() -> void: hud.open_quest_log_requested.emit())
	hud._obj_chest_panel.add_child(hud._obj_click_btn)

	# 2. Top-Right Collapsible [设置] Gear Button & Popover
	hud._settings_btn = Button.new()
	hud._settings_btn.name = "R35SettingsButton"
	hud._style_btn_glass(hud._settings_btn, false)
	hud._settings_btn.pressed.connect(func() -> void: hud.set_settings_popover_open(not hud._settings_open))
	hud._r35_explore_root.add_child(hud._settings_btn)

	var sb_hb: HBoxContainer = HBoxContainer.new()
	sb_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	sb_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sb_hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud._settings_btn.add_child(sb_hb)

	hud._settings_btn_icon = TextureRect.new()
	hud._settings_btn_icon.texture = hud._theme.get_icon("ui_gear_cog")
	hud._settings_btn_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hud._settings_btn_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hud._settings_btn_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hud._settings_btn_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sb_hb.add_child(hud._settings_btn_icon)

	hud._settings_btn_lbl = Label.new()
	hud._settings_btn_lbl.text = "设置"
	hud._settings_btn_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud._settings_btn_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sb_hb.add_child(hud._settings_btn_lbl)

	hud._settings_popover = PanelContainer.new()
	hud._settings_popover.name = "R35SettingsPopover"
	hud._settings_popover.visible = false
	hud._settings_popover.mouse_filter = Control.MOUSE_FILTER_STOP
	hud._settings_popover.add_theme_stylebox_override("panel", hud._sb_glass_elev)
	hud._r35_explore_root.add_child(hud._settings_popover)

	var sp_vb: VBoxContainer = VBoxContainer.new()
	hud._settings_popover.add_child(sp_vb)

	hud._set_cam_btn = Button.new()
	hud._set_cam_btn.text = "[V] 切换 HD-2D / 自由3D"
	hud._style_btn_glass(hud._set_cam_btn, false)
	hud._set_cam_btn.pressed.connect(on_settings_cam_pressed)
	sp_vb.add_child(hud._set_cam_btn)

	hud._set_auto3d_btn = Button.new()
	hud._set_auto3d_btn.text = "[I] 进门自动3D：关"
	hud._style_btn_glass(hud._set_auto3d_btn, false)
	hud._set_auto3d_btn.pressed.connect(on_settings_auto3d_pressed)
	sp_vb.add_child(hud._set_auto3d_btn)

	hud._set_unstuck_btn = Button.new()
	hud._set_unstuck_btn.text = "[U] 一键脱困"
	hud._style_btn_glass(hud._set_unstuck_btn, false)
	hud._set_unstuck_btn.pressed.connect(on_settings_unstuck_pressed)
	sp_vb.add_child(hud._set_unstuck_btn)

	hud._set_help_btn = Button.new()
	hud._set_help_btn.text = "[H] 按键一览"
	hud._style_btn_glass(hud._set_help_btn, true)
	hud._set_help_btn.pressed.connect(on_settings_help_pressed)
	sp_vb.add_child(hud._set_help_btn)

	# 3. Top-Left Compact Gold/Pouch + Regen Strip, and Low-Profile Bottom-Left 3-Hero Squad Strip
	hud._r40_meta_row = HBoxContainer.new()
	hud._r40_meta_row.name = "R40SquadMetaAndRegenRow"
	hud._r40_meta_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._r40_meta_row.add_theme_constant_override("separation", 8)
	hud._exp_top_left_vbox.add_child(hud._r40_meta_row)

	hud._squad_meta_panel = PanelContainer.new()
	hud._squad_meta_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._squad_meta_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	hud._squad_meta_panel.add_theme_stylebox_override("panel", hud._sb_glass_std)
	hud._r40_meta_row.add_child(hud._squad_meta_panel)

	var sm_hb: HBoxContainer = HBoxContainer.new()
	sm_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._squad_meta_panel.add_child(sm_hb)

	hud._squad_gold_icon = TextureRect.new()
	hud._squad_gold_icon.texture = hud._gold_coin_tex
	hud._squad_gold_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hud._squad_gold_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hud._squad_gold_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hud._squad_gold_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sm_hb.add_child(hud._squad_gold_icon)

	hud._squad_gold_lbl = Label.new()
	hud._squad_gold_lbl.text = "680G"
	hud._squad_gold_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud._squad_gold_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sm_hb.add_child(hud._squad_gold_lbl)

	hud._squad_meta_sep = ColorRect.new()
	hud._squad_meta_sep.color = Color(0.761, 0.651, 0.451, 0.55)
	hud._squad_meta_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sm_hb.add_child(hud._squad_meta_sep)

	hud._squad_pouch_icon = TextureRect.new()
	hud._squad_pouch_icon.texture = hud._theme.get_icon("item_bread")
	hud._squad_pouch_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hud._squad_pouch_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hud._squad_pouch_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hud._squad_pouch_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sm_hb.add_child(hud._squad_pouch_icon)

	hud._squad_pouch_lbl = Label.new()
	hud._squad_pouch_lbl.text = "干粮盒空闲"
	hud._squad_pouch_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud._squad_pouch_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sm_hb.add_child(hud._squad_pouch_lbl)

	hud._exp_regen_badge = PanelContainer.new()
	hud._exp_regen_badge.name = "OutOfCombatRegenBadge"
	hud._exp_regen_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._exp_regen_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hud._exp_regen_badge.add_theme_stylebox_override("panel", hud._sb_r40_regen_badge)
	hud._exp_regen_badge.visible = false
	hud._r40_meta_row.add_child(hud._exp_regen_badge)

	var rhb: HBoxContainer = HBoxContainer.new()
	rhb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rhb.add_theme_constant_override("separation", 6)
	hud._exp_regen_badge.add_child(rhb)

	hud._exp_regen_dot = ColorRect.new()
	hud._exp_regen_dot.custom_minimum_size = Vector2(9.0, 9.0)
	hud._exp_regen_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hud._exp_regen_dot.color = UIHud.COL_HP_EMERALD_LIGHT
	hud._exp_regen_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rhb.add_child(hud._exp_regen_dot)

	hud._exp_regen_lbl = Label.new()
	hud._exp_regen_lbl.text = "脱战休整 · 生命自动回复中"
	hud._exp_regen_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rhb.add_child(hud._exp_regen_lbl)

	hud._squad_wrap = VBoxContainer.new()
	hud._squad_wrap.name = "BottomLeftSquadStrip"
	hud._squad_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._r35_explore_root.add_child(hud._squad_wrap)

	hud._squad_cards_hbox = HBoxContainer.new()
	hud._squad_cards_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._squad_wrap.add_child(hud._squad_cards_hbox)

	hud._squad_cards.clear()
	var default_ids: Array[String] = ["aren", "baron", "lina"]
	var default_names: Array[String] = ["艾伦", "巴隆", "莉娜"]
	var default_roles: Array[String] = ["attacker", "defender", "healer"]
	for i: int in range(3):
		var cbtn: Button = Button.new()
		cbtn.name = "SquadHeroCard_%d" % i
		hud._style_btn_glass(cbtn, i == 0)
		cbtn.pressed.connect(func() -> void: hud.open_growth_menu_requested.emit("overview"))
		hud._squad_cards_hbox.add_child(cbtn)

		var chb: HBoxContainer = HBoxContainer.new()
		chb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chb.set_anchors_preset(Control.PRESET_FULL_RECT)
		cbtn.add_child(chb)

		var pwrap: Control = Control.new()
		pwrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chb.add_child(pwrap)

		var prect: TextureRect = TextureRect.new()
		prect.texture = hud._theme.resolve_portrait(default_ids[i])
		prect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		prect.set_anchors_preset(Control.PRESET_FULL_RECT)
		prect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		prect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		prect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pwrap.add_child(prect)

		var lead_pill: PanelContainer = PanelContainer.new()
		lead_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lead_pill.add_theme_stylebox_override("panel", hud._sb_badge_leader)
		lead_pill.visible = (i == 0)
		pwrap.add_child(lead_pill)

		var lead_lbl: Label = Label.new()
		lead_lbl.text = "队长"
		lead_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lead_pill.add_child(lead_lbl)

		var rvb: VBoxContainer = VBoxContainer.new()
		rvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rvb.alignment = BoxContainer.ALIGNMENT_CENTER
		rvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chb.add_child(rvb)

		var top_r: HBoxContainer = HBoxContainer.new()
		top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rvb.add_child(top_r)

		var r_icon: TextureRect = TextureRect.new()
		r_icon.texture = hud._theme.resolve_role_icon(default_roles[i])
		r_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_r.add_child(r_icon)

		var nm_lbl: Label = Label.new()
		nm_lbl.text = default_names[i]
		nm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_r.add_child(nm_lbl)

		var lv_lbl: Label = Label.new()
		lv_lbl.text = "Lv.1"
		lv_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lv_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_r.add_child(lv_lbl)

		var hp_bar: ProgressBar = ProgressBar.new()
		hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud._style_bar(hp_bar, UIHud.COL_HP_TRACK_LIGHT, UIHud.COL_HP_EMERALD_LIGHT, 4)
		hp_bar.max_value = 180.0
		hp_bar.value = 180.0
		rvb.add_child(hp_bar)

		var hp_lbl: Label = Label.new()
		hp_lbl.text = "180 / 180"
		hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		hp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rvb.add_child(hp_lbl)

		hud._squad_cards.append({
			"btn": cbtn, "hbox": chb, "pwrap": pwrap, "portrait": prect,
			"leader_pill": lead_pill, "leader_lbl": lead_lbl,
			"role_icon": r_icon, "name_lbl": nm_lbl, "lv_lbl": lv_lbl,
			"hp_bar": hp_bar, "hp_lbl": hp_lbl,
		})

	# 4. Bottom-Right 4-Slot Graphical Quick-Item Tray + Action Pills
	hud._exp_quick_wrap = VBoxContainer.new()
	hud._exp_quick_wrap.name = "BottomRightQuickTray"
	hud._exp_quick_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._r35_explore_root.add_child(hud._exp_quick_wrap)

	hud._exp_quick_hbox = HBoxContainer.new()
	hud._exp_quick_hbox.alignment = BoxContainer.ALIGNMENT_END
	hud._exp_quick_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._exp_quick_wrap.add_child(hud._exp_quick_hbox)

	hud._exp_quick_slots.clear()
	for qi: int in range(4):
		var qslot: Dictionary = create_quick_item_slot_button(qi, "F%d" % [qi + 1])
		hud._exp_quick_hbox.add_child(qslot["btn"] as Button)
		hud._exp_quick_slots.append(qslot)

	hud._exp_actions_hbox = HBoxContainer.new()
	hud._exp_actions_hbox.alignment = BoxContainer.ALIGNMENT_END
	hud._exp_actions_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._exp_quick_wrap.add_child(hud._exp_actions_hbox)

	hud._exp_growth_btn = Button.new()
	hud._exp_growth_btn.text = "[Tab] 养成"
	hud._style_btn_glass(hud._exp_growth_btn, false)
	hud._exp_growth_btn.pressed.connect(func() -> void: hud.open_growth_menu_requested.emit("overview"))
	hud._exp_actions_hbox.add_child(hud._exp_growth_btn)

	hud._exp_bag_btn = Button.new()
	hud._exp_bag_btn.text = "[B] 行囊"
	hud._style_btn_glass(hud._exp_bag_btn, false)
	hud._exp_bag_btn.pressed.connect(func() -> void: hud.open_growth_menu_requested.emit("items"))
	hud._exp_actions_hbox.add_child(hud._exp_bag_btn)

	hud._exp_quest_btn = Button.new()
	hud._exp_quest_btn.name = "ExploreQuestLogButton"
	hud._exp_quest_btn.text = "[J] 任务"
	hud._style_btn_glass(hud._exp_quest_btn, false)
	hud._exp_quest_btn.pressed.connect(func() -> void: hud.open_quest_log_requested.emit())
	hud._exp_actions_hbox.add_child(hud._exp_quest_btn)

	hud._exp_fast_travel_btn = Button.new()
	hud._exp_fast_travel_btn.name = "ExploreFastTravelButton"
	hud._exp_fast_travel_btn.text = "[F] 传送"
	hud._style_btn_glass(hud._exp_fast_travel_btn, false)
	hud._exp_fast_travel_btn.pressed.connect(func() -> void: hud.fast_travel_menu_requested.emit())
	hud._exp_actions_hbox.add_child(hud._exp_fast_travel_btn)

	hud._exp_engage_btn = Button.new()
	hud._exp_engage_btn.text = "[R] 锁敌开战"
	hud._style_btn_bright(hud._exp_engage_btn, true)
	hud._exp_engage_btn.pressed.connect(on_engage_button_pressed)
	hud._exp_actions_hbox.add_child(hud._exp_engage_btn)

	# 5. Global Audio Mute Button ([M] 音效:开/关, visible in both Explore & Combat)
	hud._audio_mute_btn = Button.new()
	hud._audio_mute_btn.name = "R38AudioMuteButton"
	hud._audio_mute_btn.text = "[M] 音效:开"
	hud._audio_mute_btn.z_index = 4
	hud._style_btn_glass(hud._audio_mute_btn, false)
	hud._audio_mute_btn.pressed.connect(func() -> void: hud.audio_mute_toggled.emit())
	hud._root.add_child(hud._audio_mute_btn)


func build_overlays_help_and_elevator() -> void:
	# 1. Expandable Controls Help Card ([H])
	hud._help_expanded_panel = PanelContainer.new()
	hud._help_expanded_panel.name = "ControlsHelpExpandedCard"
	hud._help_expanded_panel.visible = false
	hud._help_expanded_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	hud._help_expanded_panel.add_theme_stylebox_override("panel", hud._sb_r40_help)
	hud._root.add_child(hud._help_expanded_panel)

	var outer_vb: VBoxContainer = VBoxContainer.new()
	hud._help_expanded_panel.add_child(outer_vb)

	hud._help_header_btn = Button.new()
	hud._help_header_btn.text = "[H] 收起帮助 ▼"
	hud._style_btn_bright(hud._help_header_btn, true)
	hud._help_header_btn.pressed.connect(func() -> void: hud.set_controls_help_expanded(false))
	outer_vb.add_child(hud._help_header_btn)

	hud._help_rows_margin = MarginContainer.new()
	hud._help_rows_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer_vb.add_child(hud._help_rows_margin)

	hud._help_rows_vbox = VBoxContainer.new()
	hud._help_rows_margin.add_child(hud._help_rows_vbox)

	hud._help_row_pairs.clear()
	for pair: Array in R35_HELP_ROWS:
		var hb: HBoxContainer = HBoxContainer.new()
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud._help_rows_vbox.add_child(hb)

		var k_lbl: Label = Label.new()
		k_lbl.text = str(pair[0])
		k_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(k_lbl)

		var d_lbl: Label = Label.new()
		d_lbl.text = str(pair[1])
		d_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		d_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(d_lbl)

		hud._help_row_pairs.append({"hbox": hb, "key_lbl": k_lbl, "desc_lbl": d_lbl})

	# 2. Top-Center Toast Pill
	hud._r32_toast_panel = PanelContainer.new()
	hud._r32_toast_panel.name = "R32ParchmentToastPill"
	hud._r32_toast_panel.visible = false
	hud._r32_toast_panel.modulate.a = 0.0
	hud._r32_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._r32_toast_panel.add_theme_stylebox_override("panel", hud._sb_r40_toast)
	hud._root.add_child(hud._r32_toast_panel)

	hud._r32_toast_lbl = Label.new()
	hud._r32_toast_lbl.name = "R32ParchmentToastLabel"
	hud._r32_toast_lbl.text = ""
	hud._r32_toast_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	hud._r32_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud._r32_toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._r32_toast_panel.add_child(hud._r32_toast_lbl)

	# 3. R40 Wind-Seal Awakening Banner
	hud._r40_seal_banner = PanelContainer.new()
	hud._r40_seal_banner.name = "R40WindSealAwakeningBanner"
	hud._r40_seal_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._r40_seal_banner.visible = false
	hud._r40_seal_banner.add_theme_stylebox_override("panel", hud._sb_r40_seal_banner)
	hud._root.add_child(hud._r40_seal_banner)

	var shb: HBoxContainer = HBoxContainer.new()
	shb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shb.add_theme_constant_override("separation", 14)
	hud._r40_seal_banner.add_child(shb)

	hud._r40_seal_icon = TextureRect.new()
	if hud._theme != null:
		hud._r40_seal_icon.texture = hud._theme.get_icon("ui_windbell")
	hud._r40_seal_icon.custom_minimum_size = Vector2(44.0, 44.0)
	hud._r40_seal_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hud._r40_seal_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hud._r40_seal_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hud._r40_seal_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shb.add_child(hud._r40_seal_icon)

	var svb: VBoxContainer = VBoxContainer.new()
	svb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	svb.add_theme_constant_override("separation", 3)
	shb.add_child(svb)

	hud._r40_seal_title_lbl = Label.new()
	hud._r40_seal_title_lbl.text = "源初风印 · 一阶觉醒：听风之纹"
	hud._r40_seal_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	svb.add_child(hud._r40_seal_title_lbl)

	hud._r40_seal_sub_lbl = Label.new()
	hud._r40_seal_sub_lbl.text = "艾伦暴击率 +8%、敏捷 +6，解锁奥义战技「朔风一闪」"
	hud._r40_seal_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	svb.add_child(hud._r40_seal_sub_lbl)

	# 3b. D.4 Fullscreen Widescreen HD-2D Wind-Seal Awakening Cut-In (3.5s skippable)
	hud._r41_seal_cutscene_layer = Control.new()
	hud._r41_seal_cutscene_layer.name = "R41WindSealCutsceneOverlay"
	hud._r41_seal_cutscene_layer.z_index = 40
	hud._r41_seal_cutscene_layer.visible = false
	hud._r41_seal_cutscene_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	hud._r41_seal_cutscene_layer.gui_input.connect(_on_r41_cutscene_gui_input)
	hud._root.add_child(hud._r41_seal_cutscene_layer)

	hud._r41_seal_cutscene_bg = ColorRect.new()
	hud._r41_seal_cutscene_bg.name = "SealCutsceneBackdrop"
	hud._r41_seal_cutscene_bg.color = Color(0.06, 0.05, 0.04, 0.86)
	hud._r41_seal_cutscene_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._r41_seal_cutscene_layer.add_child(hud._r41_seal_cutscene_bg)

	hud._r41_seal_cutscene_fx = Control.new()
	hud._r41_seal_cutscene_fx.name = "SealCutsceneWidescreenFx"
	hud._r41_seal_cutscene_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._r41_seal_cutscene_fx.draw.connect(_draw_r41_seal_cutscene_fx)
	hud._r41_seal_cutscene_layer.add_child(hud._r41_seal_cutscene_fx)

	var sb_cut_port: StyleBoxFlat = UIHud._make_flat_box(Color(0.08, 0.065, 0.055, 0.94), UIHud.COL_BORDER_GOLD, 3, 18, 4.0, 4.0)
	sb_cut_port.shadow_color = Color(0.24, 0.52, 0.56, 0.45)
	sb_cut_port.shadow_size = 20
	hud._r41_seal_cutscene_portrait_panel = PanelContainer.new()
	hud._r41_seal_cutscene_portrait_panel.name = "SealCutscenePortraitFrame"
	hud._r41_seal_cutscene_portrait_panel.clip_contents = true
	hud._r41_seal_cutscene_portrait_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._r41_seal_cutscene_portrait_panel.add_theme_stylebox_override("panel", sb_cut_port)
	hud._r41_seal_cutscene_layer.add_child(hud._r41_seal_cutscene_portrait_panel)

	hud._r41_seal_cutscene_portrait = TextureRect.new()
	hud._r41_seal_cutscene_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hud._r41_seal_cutscene_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hud._r41_seal_cutscene_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hud._r41_seal_cutscene_portrait.clip_contents = true
	hud._r41_seal_cutscene_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._r41_seal_cutscene_portrait_panel.add_child(hud._r41_seal_cutscene_portrait)

	hud._r41_seal_cutscene_info_vbox = VBoxContainer.new()
	hud._r41_seal_cutscene_info_vbox.name = "SealCutsceneInfoVBox"
	hud._r41_seal_cutscene_info_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hud._r41_seal_cutscene_info_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._r41_seal_cutscene_info_vbox.add_theme_constant_override("separation", 14)
	hud._r41_seal_cutscene_layer.add_child(hud._r41_seal_cutscene_info_vbox)

	hud._r41_seal_cutscene_kicker_lbl = Label.new()
	hud._r41_seal_cutscene_kicker_lbl.name = "SealCutsceneKicker"
	hud._r41_seal_cutscene_kicker_lbl.text = "晨风血脉觉醒 · 初阶共鸣"
	hud._r41_seal_cutscene_kicker_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hud._r41_seal_cutscene_kicker_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._r41_seal_cutscene_kicker_lbl.add_theme_stylebox_override("normal", UIHud._make_flat_box(Color(0.08, 0.22, 0.25, 0.94), Color("#7CEAEF"), 1, 10, 14.0, 5.0))
	hud._r41_seal_cutscene_kicker_lbl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	hud._r41_seal_cutscene_info_vbox.add_child(hud._r41_seal_cutscene_kicker_lbl)

	hud._r41_seal_cutscene_title_lbl = Label.new()
	hud._r41_seal_cutscene_title_lbl.name = "SealCutsceneTitle"
	hud._r41_seal_cutscene_title_lbl.text = "源初风印 · 一阶觉醒"
	hud._r41_seal_cutscene_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hud._r41_seal_cutscene_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._r41_seal_cutscene_info_vbox.add_child(hud._r41_seal_cutscene_title_lbl)

	hud._r41_seal_cutscene_emblem_lbl = Label.new()
	hud._r41_seal_cutscene_emblem_lbl.name = "SealCutsceneEmblem"
	hud._r41_seal_cutscene_emblem_lbl.text = "— 听风之纹 —"
	hud._r41_seal_cutscene_emblem_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hud._r41_seal_cutscene_emblem_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._r41_seal_cutscene_info_vbox.add_child(hud._r41_seal_cutscene_emblem_lbl)

	hud._r41_seal_cutscene_divider = ColorRect.new()
	hud._r41_seal_cutscene_divider.name = "SealCutsceneDivider"
	hud._r41_seal_cutscene_divider.color = Color("#E8C168")
	hud._r41_seal_cutscene_divider.custom_minimum_size = Vector2(560.0, 2.5)
	hud._r41_seal_cutscene_divider.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	hud._r41_seal_cutscene_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._r41_seal_cutscene_info_vbox.add_child(hud._r41_seal_cutscene_divider)

	hud._r41_seal_cutscene_sub_lbl = Label.new()
	hud._r41_seal_cutscene_sub_lbl.name = "SealCutsceneSub"
	hud._r41_seal_cutscene_sub_lbl.text = "「风脉回应了剑刃的誓言，沉睡百年的古风之律于此苏醒。」"
	hud._r41_seal_cutscene_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hud._r41_seal_cutscene_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud._r41_seal_cutscene_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._r41_seal_cutscene_info_vbox.add_child(hud._r41_seal_cutscene_sub_lbl)

	hud._r41_seal_cutscene_badge_lbl = Label.new()
	hud._r41_seal_cutscene_badge_lbl.name = "SealCutsceneBadge"
	hud._r41_seal_cutscene_badge_lbl.text = "暴击 +8%   ·   敏捷 +6   ·   领悟风印战技「朔风一闪」"
	hud._r41_seal_cutscene_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hud._r41_seal_cutscene_badge_lbl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	hud._r41_seal_cutscene_badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._r41_seal_cutscene_badge_lbl.add_theme_stylebox_override("normal", UIHud._make_flat_box(Color(0.11, 0.085, 0.06, 0.94), UIHud.COL_BORDER_GOLD, 2, 14, 20.0, 9.0))
	hud._r41_seal_cutscene_info_vbox.add_child(hud._r41_seal_cutscene_badge_lbl)

	hud._r41_seal_cutscene_skip_btn = Button.new()
	hud._r41_seal_cutscene_skip_btn.name = "SealCutsceneSkipBtn"
	hud._r41_seal_cutscene_skip_btn.text = "跳过 ▶"
	hud._r41_seal_cutscene_skip_btn.focus_mode = Control.FOCUS_NONE
	var sb_skip: StyleBoxFlat = UIHud._make_flat_box(Color(0.10, 0.08, 0.065, 0.92), UIHud.COL_BORDER_CHAMPAGNE, 1, 14, 16.0, 7.0)
	hud._r41_seal_cutscene_skip_btn.add_theme_stylebox_override("normal", sb_skip)
	hud._r41_seal_cutscene_skip_btn.add_theme_stylebox_override("hover", UIHud._make_flat_box(Color(0.18, 0.14, 0.10, 0.96), UIHud.COL_BORDER_GOLD, 2, 14, 16.0, 7.0))
	hud._r41_seal_cutscene_skip_btn.add_theme_stylebox_override("pressed", sb_skip)
	hud._r41_seal_cutscene_skip_btn.pressed.connect(dismiss_wind_seal_cutscene)
	hud._r41_seal_cutscene_layer.add_child(hud._r41_seal_cutscene_skip_btn)

	# 4. Elevator Floor Selector Menu (Middle-left)
	hud._sb_elev_active = UIHud._make_flat_box(Color(0.98, 0.89, 0.68, 0.96), Color("#B87E28"), 2, 8, 14.0, 6.0)
	hud._sb_elev_hover = StyleBoxFlat.new()
	hud._sb_elev_hover.bg_color = Color(0.89, 0.78, 0.56, 0.35)
	hud._sb_elev_hover.set_corner_radius_all(8)
	hud._sb_elev_hover.set_content_margin_all(6)
	hud._sb_elev_idle = StyleBoxEmpty.new()
	hud._sb_elev_idle.content_margin_left = 14.0
	hud._sb_elev_idle.content_margin_right = 14.0
	hud._sb_elev_idle.content_margin_top = 6.0
	hud._sb_elev_idle.content_margin_bottom = 8.0

	hud._elev_panel = PanelContainer.new()
	hud._elev_panel.name = "ElevatorFloorMenu"
	hud._elev_panel.visible = false
	hud._elev_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	hud._elev_panel.add_theme_stylebox_override("panel", hud._sb_menu_card_bright)
	hud._root.add_child(hud._elev_panel)

	hud._elev_vbox = VBoxContainer.new()
	hud._elev_vbox.alignment = BoxContainer.ALIGNMENT_BEGIN
	hud._elev_panel.add_child(hud._elev_vbox)

	hud._elev_title_lbl = Label.new()
	hud._elev_title_lbl.text = "升降梯楼层"
	hud._elev_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud._elev_vbox.add_child(hud._elev_title_lbl)

	hud._elev_sep = ColorRect.new()
	hud._elev_sep.color = Color(UIHud.COL_DIVIDER.r, UIHud.COL_DIVIDER.g, UIHud.COL_DIVIDER.b, 0.55)
	hud._elev_sep.custom_minimum_size = Vector2(0.0, 2.0)
	hud._elev_vbox.add_child(hud._elev_sep)

	hud._elev_rows.clear()
	for r_idx: int in range(ELEV_FLOORS.size()):
		var fdata: Dictionary = ELEV_FLOORS[r_idx]
		var stop_idx: int = int(fdata["stop_idx"])

		var row_btn: Button = Button.new()
		row_btn.flat = false
		row_btn.focus_mode = Control.FOCUS_NONE
		row_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row_btn.add_theme_stylebox_override("normal", hud._sb_elev_idle)
		row_btn.add_theme_stylebox_override("hover", hud._sb_elev_hover)
		row_btn.add_theme_stylebox_override("pressed", hud._sb_elev_active)

		var row_hb: HBoxContainer = HBoxContainer.new()
		row_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_hb.alignment = BoxContainer.ALIGNMENT_BEGIN
		row_btn.add_child(row_hb)
		row_hb.set_anchors_preset(Control.PRESET_FULL_RECT)

		var bell: TextureRect = TextureRect.new()
		bell.texture = hud._theme.get_icon("ui_windbell")
		bell.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bell.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		bell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_hb.add_child(bell)

		var lbl: Label = Label.new()
		lbl.text = str(fdata["label"])
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_hb.add_child(lbl)

		var captured_idx: int = r_idx
		var captured_stop: int = stop_idx
		row_btn.pressed.connect(func() -> void: confirm_elevator_stop(captured_stop))
		row_btn.mouse_entered.connect(func() -> void:
			hud._elev_focus_row = captured_idx
			refresh_elevator_rows()
		)

		hud._elev_vbox.add_child(row_btn)
		hud._elev_rows.append({
			"btn": row_btn, "hbox": row_hb, "bell": bell, "lbl": lbl,
			"stop_idx": stop_idx, "base_label": str(fdata["label"]),
		})


func create_quick_item_slot_button(slot_idx: int, key_text: String) -> Dictionary:
	var btn: Button = Button.new()
	btn.name = "QuickSlot_%s" % key_text
	hud._style_btn_glass(btn, false)
	var cap_idx: int = slot_idx
	btn.pressed.connect(func() -> void: hud.quick_item_triggered.emit(cap_idx))

	var root_c: Control = Control.new()
	root_c.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(root_c)

	var icon_tr: TextureRect = TextureRect.new()
	icon_tr.texture = hud._theme.get_icon("ui_bag")
	icon_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_c.add_child(icon_tr)

	var key_pill: PanelContainer = PanelContainer.new()
	key_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key_pill.add_theme_stylebox_override("panel", hud._sb_keycap)
	root_c.add_child(key_pill)

	var key_lbl: Label = Label.new()
	key_lbl.text = key_text
	key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key_pill.add_child(key_lbl)

	var cnt_pill: PanelContainer = PanelContainer.new()
	cnt_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cnt_pill.add_theme_stylebox_override("panel", hud._sb_keycap)
	root_c.add_child(cnt_pill)

	var cnt_lbl: Label = Label.new()
	cnt_lbl.text = "x0"
	cnt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cnt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cnt_pill.add_child(cnt_lbl)

	return {
		"btn": btn, "root": root_c, "icon": icon_tr,
		"key_pill": key_pill, "key_lbl": key_lbl,
		"cnt_pill": cnt_pill, "cnt_lbl": cnt_lbl,
	}


func populate_quick_slots(slots_ui: Array[Dictionary], q_ids: Array[String]) -> void:
	for qi: int in range(slots_ui.size()):
		var sl: Dictionary = slots_ui[qi]
		var qid: String = q_ids[qi] if qi < q_ids.size() else ""
		var is_empty_slot: bool = qid.is_empty() or hud._rpg_state == null
		var cnt: int = -1 if is_empty_slot else hud._rpg_state.get_item_count(qid)
		if str(sl.get("_qid", "__init__")) == qid and int(sl.get("_cnt", -2)) == cnt:
			continue
		sl["_qid"] = qid
		sl["_cnt"] = cnt

		var btn: Button = sl["btn"] as Button
		var ic: TextureRect = sl["icon"] as TextureRect
		var cnt_lbl: Label = sl["cnt_lbl"] as Label
		if is_empty_slot:
			ic.texture = hud._theme.get_icon("ui_bag")
			ic.modulate = Color(0.44, 0.35, 0.26, 0.42)
			cnt_lbl.text = "--"
			btn.tooltip_text = "空快捷栏"
		else:
			var idef: Dictionary = hud._rpg_state.get_item_def(qid)
			ic.texture = hud._theme.resolve_item_icon(idef)
			ic.modulate = Color.WHITE if cnt > 0 else Color(0.45, 0.38, 0.30, 0.48)
			cnt_lbl.text = "x%d" % cnt
			btn.tooltip_text = "%s (剩余 %d)" % [str(idef.get("name_zh", qid)), cnt]


func layout_quick_slot_list(slots_ui: Array[Dictionary], w: float, h: float, s: float) -> void:
	for sl: Dictionary in slots_ui:
		var btn: Button = sl["btn"] as Button
		btn.custom_minimum_size = Vector2(w, h)
		btn.size = Vector2(w, h)
		var ic: TextureRect = sl["icon"] as TextureRect
		var ic_sz: float = minf(w, h) * 0.62
		ic.position = Vector2((w - ic_sz) * 0.5, (h - ic_sz) * 0.5)
		ic.size = Vector2(ic_sz, ic_sz)
		var kp: PanelContainer = sl["key_pill"] as PanelContainer
		kp.position = Vector2(3.0 * s, 3.0 * s)
		hud._apply_lbl(sl["key_lbl"] as Label, hud._font_num, roundi(12.5 * s), UIHud.COL_INK_WALNUT, false)
		var cp: PanelContainer = sl["cnt_pill"] as PanelContainer
		hud._apply_lbl(sl["cnt_lbl"] as Label, hud._font_num, roundi(11.5 * s), UIHud.COL_GOLD_INK_LIGHT, false)
		cp.reset_size()
		var cmin: Vector2 = cp.get_combined_minimum_size()
		cp.position = Vector2(w - cmin.x - 3.0 * s, h - cmin.y - 3.0 * s)


# ---------------------------------------------------------------------------
# Explore Data Refresh, Quest Tracking & OOC Regen
# ---------------------------------------------------------------------------
func refresh_explore_hud() -> void:
	if hud._r35_explore_root == null:
		return
	hud._ensure_theme()
	update_objective_label()
	if hud._exp_chest_lbl != null:
		var chest_txt: String = "宝箱 %d/%d" % [hud._chests_opened, hud._chests_total]
		if chest_txt != hud._prev_chest_txt:
			hud._prev_chest_txt = chest_txt
			hud._exp_chest_lbl.text = chest_txt

	if hud._rpg_state == null:
		return

	if hud._squad_gold_lbl != null:
		var gold_val: int = hud._rpg_state.get_gold()
		if gold_val != hud._prev_gold_val:
			hud._prev_gold_val = gold_val
			hud._squad_gold_lbl.text = "%dG" % gold_val

	var pouch_slots: Array[Dictionary] = hud._rpg_state.get_pouch_slots()
	var active_pouch: Dictionary = {}
	for ps: Dictionary in pouch_slots:
		if not str(ps.get("item_id", "")).is_empty() and float(ps.get("remaining_sec", 0.0)) > 0.0:
			active_pouch = ps
			break
	if hud._squad_pouch_icon != null and hud._squad_pouch_lbl != null:
		if not active_pouch.is_empty():
			var pid: String = str(active_pouch.get("item_id", ""))
			if pid != hud._prev_pouch_pid:
				hud._prev_pouch_pid = pid
				var pdef: Dictionary = hud._rpg_state.get_item_def(pid)
				hud._squad_pouch_icon.texture = hud._theme.resolve_item_icon(pdef)
				hud._squad_pouch_icon.modulate.a = 1.0
			var rem: int = int(ceil(float(active_pouch.get("remaining_sec", 0.0))))
			var mins: int = int(rem / 60.0)
			var secs: int = rem % 60
			var pouch_txt: String = "%s %02d:%02d" % [str(active_pouch.get("name_zh", pid)), mins, secs]
			if pouch_txt != hud._prev_pouch_txt:
				hud._prev_pouch_txt = pouch_txt
				hud._squad_pouch_lbl.text = pouch_txt
		else:
			if not hud._prev_pouch_pid.is_empty():
				hud._prev_pouch_pid = ""
				hud._squad_pouch_icon.texture = hud._theme.get_icon("item_bread")
				hud._squad_pouch_icon.modulate.a = 0.55
			if hud._prev_pouch_txt != "干粮盒空闲":
				hud._prev_pouch_txt = "干粮盒空闲"
				hud._squad_pouch_lbl.text = "干粮盒空闲"

	var squad: Array[String] = hud._rpg_state.get_active_squad()
	var leader_id: String = hud._rpg_state.get_leader_id()
	for i: int in range(hud._squad_cards.size()):
		var card: Dictionary = hud._squad_cards[i]
		var btn: Button = card["btn"] as Button
		var vis_i: int = 1 if i < squad.size() else 0
		if int(card.get("_vis", -1)) != vis_i:
			card["_vis"] = vis_i
			btn.visible = (vis_i == 1)
		if vis_i == 0:
			continue
		var hid: String = squad[i]
		var st: Dictionary = hud._rpg_state.get_hero_stats(hid)
		var is_lead: bool = (hid == leader_id)
		var lead_i: int = 1 if is_lead else 0
		if int(card.get("_lead", -1)) != lead_i:
			card["_lead"] = lead_i
			btn.add_theme_stylebox_override("normal", hud._sb_glass_gold if is_lead else hud._sb_btn_glass_norm)
			(card["leader_pill"] as PanelContainer).visible = is_lead
		var role_str: String = str(st.get("role", "attacker"))
		var name_zh: String = hud._resolve_hero_zh(hid, str(st.get("name_zh", hid)))
		if str(card.get("_hid", "")) != hid or str(card.get("_role", "")) != role_str or str(card.get("_name", "")) != name_zh:
			card["_hid"] = hid
			card["_role"] = role_str
			card["_name"] = name_zh
			(card["portrait"] as TextureRect).texture = hud._theme.resolve_portrait(hid)
			(card["role_icon"] as TextureRect).texture = hud._theme.resolve_role_icon(role_str)
			(card["name_lbl"] as Label).text = name_zh
		var lv_val: int = int(st.get("level", 1))
		if int(card.get("_lv", -1)) != lv_val:
			card["_lv"] = lv_val
			(card["lv_lbl"] as Label).text = "Lv.%d" % lv_val
		var hp_val: int = int(st.get("hp", 100))
		var max_hp: int = maxi(1, int(st.get("max_hp", 100)))
		if int(card.get("_hp", -1)) != hp_val or int(card.get("_mhp", -1)) != max_hp:
			card["_hp"] = hp_val
			card["_mhp"] = max_hp
			var hp_bar: ProgressBar = card["hp_bar"] as ProgressBar
			hp_bar.max_value = float(max_hp)
			hp_bar.value = clampf(float(hp_val), 0.0, float(max_hp))
			(card["hp_lbl"] as Label).text = "%d / %d" % [hp_val, max_hp]

	populate_quick_slots(hud._exp_quick_slots, hud._rpg_state.get_quick_items())


static func _strip_elev_prefix(txt: String) -> String:
	var out: String = txt.strip_edges()
	for pref: String in ["+26m ", "+24m ", "+21m ", "+18m ", "+14m ", "+12m ", "+9m ", "+2.4m ", "0m ", "+26m", "+24m", "+21m", "+18m", "+14m", "+12m", "+9m", "+2.4m", "0m"]:
		if out.begins_with(pref):
			out = out.substr(pref.length()).strip_edges()
			break
	return out


func sync_zone_ribbon_from_banner(banner_txt: String) -> void:
	var clean: String = banner_txt.strip_edges()
	if clean.is_empty() or clean == hud._prev_banner_clean:
		return
	hud._prev_banner_clean = clean
	var parts: PackedStringArray = clean.split(" · ", false)
	var zone_name: String = _strip_elev_prefix(clean)
	var tag_parts: Array[String] = []
	if parts.size() >= 2:
		var region: String = _strip_elev_prefix(parts[0])
		var rest: String = _strip_elev_prefix(parts[1])
		var district: String = ""
		if parts.size() >= 3:
			district = _strip_elev_prefix(parts[2])
			if rest.contains("广场") and district.contains("广场"):
				district = district.replace("广场", "区")
		elif rest.contains("广场"):
			district = "上城" if not rest.contains("上城") else ""
		elif rest.contains("圣堂") or rest.contains("风车"):
			district = "顶冠高台"
		elif rest.contains("拱廊") or rest.contains("商业"):
			district = "中城商廊"
		elif rest.contains("商港") or rest.contains("码头") or rest.contains("市集"):
			district = "海港码头"
		elif rest.contains("城门"):
			district = "城门要道"
		if not region.is_empty():
			tag_parts.append(region)
		if not district.is_empty() and district != rest and district != region and not rest.contains(district):
			tag_parts.append(district)
		zone_name = rest if not rest.is_empty() else region
	hud._current_zone_name = zone_name
	hud._current_zone_tag = " · ".join(tag_parts) if not tag_parts.is_empty() else "晨风镇"

	if hud._zone_name_lbl != null:
		hud._zone_name_lbl.text = hud._current_zone_name
	if hud._zone_tag_lbl != null:
		hud._zone_tag_lbl.text = hud._current_zone_tag
	if hud._zone_tag_pill != null:
		hud._zone_tag_pill.visible = not hud._current_zone_tag.is_empty()


func update_objective_label() -> void:
	if hud._obj_lbl == null:
		return
	var next_txt: String
	if not hud._objective_override.is_empty():
		next_txt = hud._objective_override
	elif not hud._tracked_quest_obj_text.is_empty():
		next_txt = hud._tracked_quest_obj_text
	elif hud._player_pos.z >= 254.0:
		next_txt = "目标 · 挑战深渊潮汐巨兽 Lv.15 · 开启圣殿秘宝"
	elif hud._player_pos.z >= UIHud.R38_SOUTH_BAY_SWITCH_Z:
		next_txt = "目标 · 探索南湾群岛 · 登海神灯塔与深礁圣殿"
	elif hud._player_pos.z <= -396.0:
		next_txt = "目标 · 挑战云崖巨像 · 瞻仰风神巨铃 [R]"
	elif hud._player_pos.z <= UIHud.R37_HIGHLANDS_SWITCH_Z:
		next_txt = "目标 · 探索风鸣翠谷 · 攀登云崖祭坛"
	elif hud._player_pos.z <= -224.0:
		next_txt = "目标 · 挑战古碑疾风骑士 [R]"
	elif hud._player_pos.z <= -105.0:
		next_txt = "目标 · 巡查晨风北郊与古遗迹"
	else:
		next_txt = "目标 · 整备行装 · 北行出城讨伐"
	if next_txt != hud._prev_obj_txt:
		hud._prev_obj_txt = next_txt
		hud._obj_lbl.text = next_txt


func refresh_tracked_quest_from_rpg() -> void:
	if hud._rpg_state == null:
		return
	if hud._rpg_state.has_method("get_tracked_quest_snapshot"):
		var snap_v: Variant = hud._rpg_state.call("get_tracked_quest_snapshot")
		if snap_v is Dictionary:
			apply_tracked_quest_snapshot(snap_v as Dictionary)
			return
	hud._tracked_quest_obj_text = ""
	update_objective_label()


func apply_tracked_quest_snapshot(snap: Dictionary) -> void:
	if snap.has("has_quest") and not bool(snap.get("has_quest", false)):
		hud._tracked_quest_obj_text = ""
		hud.clear_quest_waypoint()
		update_objective_label()
		return
	var qid: String = str(snap.get("quest_id", snap.get("id", "")))
	var title_zh: String = str(snap.get("title_zh", snap.get("title", "")))
	if qid.is_empty() and title_zh.is_empty():
		hud._tracked_quest_obj_text = ""
		hud.clear_quest_waypoint()
		update_objective_label()
		return

	var is_main: bool = bool(snap.get("is_main", str(snap.get("quest_type", snap.get("type", ""))) == "main" or qid.begins_with("q_main")))
	var tag_zh: String = "主线" if is_main else "支线"
	var status: String = str(snap.get("status", "active"))

	var prog_zh: String = str(snap.get("progress_zh", snap.get("progress_label", snap.get("objective_zh", ""))))
	var wp_v: Variant = snap.get("waypoint_xz", snap.get("waypoint_pos", snap.get("waypoint", null)))
	var wp_lbl: String = str(snap.get("waypoint_label_zh", title_zh))
	var objs: Array = snap.get("objectives", []) as Array if (snap.get("objectives", []) is Array) else []
	if prog_zh.is_empty() and not objs.is_empty():
		if status == "ready":
			prog_zh = "已达标 · 可交付"
		else:
			for ov: Variant in objs:
				if ov is Dictionary:
					var od: Dictionary = ov as Dictionary
					var cur: int = int(od.get("cur", od.get("current", 0)))
					var tgt: int = maxi(1, int(od.get("target", od.get("target_count", 1))))
					var done: bool = bool(od.get("done", cur >= tgt))
					if not done:
						prog_zh = "%s %d/%d" % [str(od.get("label_zh", od.get("desc_zh", "进行中"))), cur, tgt]
						if wp_v == null or (wp_v is Array and (wp_v as Array).is_empty()):
							wp_v = od.get("waypoint_xz", od.get("waypoint", null))
						break
			if prog_zh.is_empty() and objs[0] is Dictionary:
				var o0: Dictionary = objs[0] as Dictionary
				prog_zh = "%s %d/%d" % [str(o0.get("label_zh", "已完成")), int(o0.get("cur", 0)), maxi(1, int(o0.get("target", 1)))]

	if prog_zh.is_empty():
		hud._tracked_quest_obj_text = "[%s] %s" % [tag_zh, title_zh]
	else:
		hud._tracked_quest_obj_text = "[%s] %s · %s" % [tag_zh, title_zh, prog_zh]

	if wp_v != null:
		hud.set_quest_waypoint(wp_v, wp_lbl)
	else:
		hud.clear_quest_waypoint()
	update_objective_label()


func update_out_of_combat_regen_hud(regen_snap: Dictionary) -> void:
	var recovering: bool = bool(regen_snap.get("recovering", false))
	var completed: bool = bool(regen_snap.get("just_completed", regen_snap.get("completed", false)))
	if hud._exp_regen_badge == null or hud._exp_regen_lbl == null:
		return

	if recovering:
		hud._r40_was_recovering = true
		hud._r40_regen_flash_timer = 0.0
		hud._exp_regen_badge.add_theme_stylebox_override("panel", hud._sb_r40_regen_badge)
		hud._exp_regen_lbl.text = "脱战休整 · 生命自动回复中"
		hud._exp_regen_lbl.add_theme_color_override("font_color", Color("#175237"))
		if hud._exp_regen_dot != null:
			hud._exp_regen_dot.color = UIHud.COL_HP_EMERALD_LIGHT
		refresh_explore_hud()
	elif completed or hud._r40_was_recovering:
		hud._r40_was_recovering = false
		hud._r40_regen_flash_timer = 1.8
		hud._exp_regen_badge.add_theme_stylebox_override("panel", hud._sb_r40_regen_done_badge)
		hud._exp_regen_lbl.text = "全队生命已恢复至 100%"
		hud._exp_regen_lbl.add_theme_color_override("font_color", UIHud.COL_GOLD_INK_LIGHT)
		if hud._exp_regen_dot != null:
			hud._exp_regen_dot.color = UIHud.COL_BORDER_GOLD
		refresh_explore_hud()

	hud._sync_component_visibility()


func show_wind_seal_awakening_banner(title_zh: String, subtitle_zh: String) -> void:
	if hud._r40_seal_banner == null:
		return
	if hud._theme != null and hud._r40_seal_icon != null and hud._r40_seal_icon.texture == null:
		hud._r40_seal_icon.texture = hud._theme.get_icon("ui_windbell")
	var final_title: String = title_zh.strip_edges()
	if final_title.is_empty():
		final_title = "源初风印 · 一阶觉醒 — 听风之纹"
	var final_sub: String = subtitle_zh.strip_edges()
	if final_sub.is_empty():
		final_sub = "晨风钟声呼应血脉，初阶风印已于艾伦掌心凝纹成形"
	hud._r40_seal_cached_title = final_title
	hud._r40_seal_cached_sub = final_sub
	if hud._r40_seal_title_lbl != null:
		hud._r40_seal_title_lbl.text = "已领悟破衡战技「朔风一闪」 · 按 [Esc / 空格] 或点击继续"
	if hud._r40_seal_sub_lbl != null:
		hud._r40_seal_sub_lbl.visible = false
	hud._r40_seal_banner_timer = 4.5
	hud._r40_seal_banner.z_index = 41
	hud._r40_seal_banner.modulate.a = 1.0
	hud._r40_seal_banner.visible = hud._hud_visible

	if hud._r41_seal_cutscene_layer != null:
		if hud._r41_seal_cutscene_kicker_lbl != null:
			hud._r41_seal_cutscene_kicker_lbl.text = "晨风血脉觉醒 · 初阶共鸣"
		if hud._r41_seal_cutscene_title_lbl != null:
			hud._r41_seal_cutscene_title_lbl.text = "源初风印 · 一阶觉醒" if final_title.find("听风之纹") >= 0 else final_title
		if hud._r41_seal_cutscene_emblem_lbl != null:
			hud._r41_seal_cutscene_emblem_lbl.text = "— 听风之纹 —" if final_title.find("听风之纹") >= 0 else "— 源初风印觉醒 —"
		if hud._r41_seal_cutscene_sub_lbl != null:
			hud._r41_seal_cutscene_sub_lbl.text = "「风脉回应了剑刃的誓言，沉睡百年的古风之律于此苏醒。」"
		if hud._r41_seal_cutscene_badge_lbl != null:
			hud._r41_seal_cutscene_badge_lbl.text = "暴击 +8%   ·   敏捷 +6   ·   解锁专属风印奥义"
		if hud._r41_seal_cutscene_portrait != null:
			var ptex: Texture2D = null
			var awake_path: String = "res://assets/round42/portraits/aren_awakening.png"
			if FileAccess.file_exists(awake_path + ".import") and ResourceLoader.exists(awake_path):
				ptex = ResourceLoader.load(awake_path, "Texture2D") as Texture2D
			if ptex == null:
				var abs_awake: String = ProjectSettings.globalize_path(awake_path)
				if FileAccess.file_exists(abs_awake):
					var img_aw: Image = Image.load_from_file(abs_awake)
					if img_aw != null and not img_aw.is_empty():
						ptex = ImageTexture.create_from_image(img_aw)
			if ptex == null:
				for fb_path: String in ["res://assets/portraits/aren_3.png", "res://assets/portraits/aren_5.png"]:
					if ResourceLoader.exists(fb_path):
						ptex = ResourceLoader.load(fb_path, "Texture2D") as Texture2D
						if ptex != null:
							break
					var abs_fb: String = ProjectSettings.globalize_path(fb_path)
					if FileAccess.file_exists(abs_fb):
						var img_fb: Image = Image.load_from_file(abs_fb)
						if img_fb != null and not img_fb.is_empty():
							ptex = ImageTexture.create_from_image(img_fb)
							break
			if ptex == null and hud._theme != null:
				ptex = hud._theme.resolve_portrait_variant("aren", 3)
			if ptex == null and hud._mod_overlays != null:
				var cut_res: Dictionary = hud._mod_overlays.resolve_cutin_texture("aren")
				ptex = cut_res.get("tex", null) as Texture2D
			hud._r41_seal_cutscene_portrait.texture = ptex
		hud._r41_seal_cutscene_duration = 3.5
		hud._r41_seal_cutscene_timer = 3.5
		hud._r41_seal_cutscene_active = true
		hud._r41_seal_cutscene_layer.modulate.a = 1.0
		hud._r41_seal_cutscene_layer.visible = hud._hud_visible
		if hud._r41_seal_cutscene_fx != null:
			hud._r41_seal_cutscene_fx.queue_redraw()
	clear_toast_instant()
	if hud._mod_overlays != null:
		hud._mod_overlays.hide_cinema_cutin()
		hud._mod_overlays.clear_combat_callouts()
	hud._sync_component_visibility()
	layout_r40_overlays()


func dismiss_wind_seal_cutscene() -> void:
	hud._r41_seal_cutscene_active = false
	hud._r41_seal_cutscene_timer = 0.0
	if hud._r41_seal_cutscene_layer != null:
		hud._r41_seal_cutscene_layer.visible = false
		hud._r41_seal_cutscene_layer.modulate.a = 1.0
	if hud._r40_seal_banner != null:
		hud._r40_seal_banner.z_index = 0
		if hud._r40_seal_title_lbl != null and not hud._r40_seal_cached_title.is_empty():
			hud._r40_seal_title_lbl.text = hud._r40_seal_cached_title
		if hud._r40_seal_sub_lbl != null:
			hud._r40_seal_sub_lbl.visible = true
			if not hud._r40_seal_cached_sub.is_empty():
				hud._r40_seal_sub_lbl.text = hud._r40_seal_cached_sub
	hud._sync_component_visibility()
	layout_r40_overlays()


func _on_r41_cutscene_gui_input(event: InputEvent) -> void:
	if not hud._r41_seal_cutscene_active:
		return
	if event is InputEventMouseButton:
		var mbev: InputEventMouseButton = event as InputEventMouseButton
		if mbev.pressed:
			dismiss_wind_seal_cutscene()


func _draw_r41_seal_cutscene_fx() -> void:
	var fx: Control = hud._r41_seal_cutscene_fx
	if fx == null or not hud._r41_seal_cutscene_active:
		return
	var vp: Vector2 = fx.size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return
	var s: float = hud._scale_factor(vp)
	var dur: float = maxf(0.1, hud._r41_seal_cutscene_duration)
	var elapsed: float = clampf(dur - hud._r41_seal_cutscene_timer, 0.0, dur)
	var open_t: float = clampf(elapsed / 0.35, 0.0, 1.0)
	var ease_open: float = 1.0 - (1.0 - open_t) * (1.0 - open_t)

	# 1. Edge-to-edge full-width widescreen ribbon (slight dynamic slant across 1920px)
	var yt_l: float = vp.y * 0.278
	var yt_r: float = vp.y * 0.250
	var yb_l: float = vp.y * 0.728
	var yb_r: float = vp.y * 0.700
	var mid_h_expand: float = lerpf(0.08, 1.0, ease_open)
	var y_center_l: float = (yt_l + yb_l) * 0.5
	var y_center_r: float = (yt_r + yb_r) * 0.5
	yt_l = lerpf(y_center_l, yt_l, mid_h_expand)
	yb_l = lerpf(y_center_l, yb_l, mid_h_expand)
	yt_r = lerpf(y_center_r, yt_r, mid_h_expand)
	yb_r = lerpf(y_center_r, yb_r, mid_h_expand)

	# Outer atmospheric drop shadow behind full-width band
	fx.draw_colored_polygon(PackedVector2Array([
		Vector2(0.0, yt_l - 18.0 * s),
		Vector2(vp.x, yt_r - 18.0 * s),
		Vector2(vp.x, yb_r + 20.0 * s),
		Vector2(0.0, yb_l + 20.0 * s),
	]), Color(0.035, 0.022, 0.012, 0.86))

	# Smooth warm espresso-gold cinema ribbon (harmonizes with sunlit gold-foil journal UI)
	var x1: float = vp.x * 0.285
	var x2: float = vp.x * 0.66
	var yt_1: float = lerpf(yt_l, yt_r, 0.285)
	var yt_2: float = lerpf(yt_l, yt_r, 0.66)
	var yb_1: float = lerpf(yb_l, yb_r, 0.285)
	var yb_2: float = lerpf(yb_l, yb_r, 0.66)
	var c_edge_l: Color = Color(0.105, 0.072, 0.042, 0.95)
	var c_glow: Color = Color(0.175, 0.125, 0.068, 0.96)
	var c_mid_r: Color = Color(0.125, 0.088, 0.050, 0.95)
	var c_edge_r: Color = Color(0.085, 0.058, 0.034, 0.95)
	fx.draw_polygon(
		PackedVector2Array([Vector2(0.0, yt_l), Vector2(x1, yt_1), Vector2(x1, yb_1), Vector2(0.0, yb_l)]),
		PackedColorArray([c_edge_l, c_glow, c_glow, c_edge_l])
	)
	fx.draw_polygon(
		PackedVector2Array([Vector2(x1, yt_1), Vector2(x2, yt_2), Vector2(x2, yb_2), Vector2(x1, yb_1)]),
		PackedColorArray([c_glow, c_mid_r, c_mid_r, c_glow])
	)
	fx.draw_polygon(
		PackedVector2Array([Vector2(x2, yt_2), Vector2(vp.x, yt_r), Vector2(vp.x, yb_r), Vector2(x2, yb_2)]),
		PackedColorArray([c_mid_r, c_edge_r, c_edge_r, c_mid_r])
	)

	# Warm golden-teal spotlight behind Aren portrait
	var spot_c: Vector2 = Vector2(vp.x * 0.285, vp.y * 0.455)
	fx.draw_circle(spot_c, 320.0 * s, Color(0.32, 0.68, 0.64, 0.11))
	fx.draw_circle(spot_c, 215.0 * s, Color(0.92, 0.72, 0.34, 0.17))

	# Warm champagne-gold & subtle celadon sunlit sweeps inside band
	fx.draw_colored_polygon(PackedVector2Array([
		Vector2(vp.x * 0.22, yt_1),
		Vector2(vp.x * 0.56, lerpf(yt_l, yt_r, 0.56)),
		Vector2(vp.x * 0.44, lerpf(yb_l, yb_r, 0.44)),
		Vector2(vp.x * 0.10, lerpf(yb_l, yb_r, 0.10)),
	]), Color(0.36, 0.76, 0.70, 0.07))
	fx.draw_colored_polygon(PackedVector2Array([
		Vector2(vp.x * 0.62, lerpf(yt_l, yt_r, 0.62)),
		Vector2(vp.x * 0.88, lerpf(yt_l, yt_r, 0.88)),
		Vector2(vp.x * 0.78, lerpf(yb_l, yb_r, 0.78)),
		Vector2(vp.x * 0.52, lerpf(yb_l, yb_r, 0.52)),
	]), Color(0.95, 0.78, 0.38, 0.10))

	# 5 graceful sweeping golden-teal calligraphic wind-ribbon arcs (NO radar scanlines)
	for rib_i: int in range(5):
		var arc_pts: PackedVector2Array = PackedVector2Array()
		var base_frac_y: float = 0.20 + float(rib_i) * 0.155
		var amp_y: float = (18.0 + 5.0 * float(rib_i % 2)) * s
		var phase: float = elapsed * (0.9 + 0.25 * float(rib_i)) + float(rib_i) * 1.15
		for seg_k: int in range(29):
			var u: float = float(seg_k) / 28.0
			var y_top_u: float = lerpf(yt_l, yt_r, u)
			var y_bot_u: float = lerpf(yb_l, yb_r, u)
			var y_mid_u: float = lerpf(y_top_u, y_bot_u, base_frac_y)
			var wave_y: float = sin(u * PI * 2.4 - phase) * amp_y * sin(u * PI)
			arc_pts.append(Vector2(vp.x * u, y_mid_u + wave_y))
		var r_col: Color = Color(0.96, 0.80, 0.38, 0.30) if (rib_i % 2 == 0) else Color(0.38, 0.82, 0.78, 0.25)
		fx.draw_polyline(arc_pts, r_col, maxf(1.5, (2.6 if rib_i % 2 == 0 else 1.8) * s), true)

	# 2. Warm Golden-Teal Calligraphic Wind-Seal Halo framing Aren (left third, clear of title text!)
	var center: Vector2 = Vector2(vp.x * 0.285, vp.y * 0.460)
	var r_outer: float = 192.0 * s * lerpf(0.80, 1.0, ease_open)
	var r_mid: float = 154.0 * s * lerpf(0.82, 1.0, ease_open)
	var r_inner: float = 118.0 * s * lerpf(0.84, 1.0, ease_open)

	fx.draw_circle(center, r_outer * 1.24, Color(0.24, 0.56, 0.54, 0.12))
	fx.draw_circle(center, r_outer * 1.00, Color(0.88, 0.68, 0.32, 0.15))
	fx.draw_circle(center, r_inner * 0.96, Color(0.95, 0.78, 0.36, 0.16))

	var rot_a: float = elapsed * 0.82
	var rot_b: float = -elapsed * 1.15
	for i: int in range(6):
		var a0: float = rot_a + float(i) * (TAU / 6.0)
		fx.draw_arc(center, r_outer, a0, a0 + 0.76, 24, Color(0.38, 0.84, 0.80, 0.76), maxf(2.0, 2.8 * s), true)
	for j: int in range(8):
		var b0: float = rot_b + float(j) * (TAU / 8.0)
		fx.draw_arc(center, r_mid, b0, b0 + 0.54, 18, Color(0.96, 0.80, 0.38, 0.90), maxf(1.8, 2.4 * s), true)
	fx.draw_arc(center, r_inner, 0.0, TAU, 48, Color(0.96, 0.84, 0.48, 0.45), maxf(1.4, 1.8 * s), true)

	# Warm gold Wind-Seal star wreath
	var star_pts: PackedVector2Array = PackedVector2Array()
	for sp_i: int in range(17):
		var ang: float = rot_a * 0.45 + float(sp_i % 16) * (TAU / 16.0)
		var rad: float = (r_mid * 1.04) if (sp_i % 2 == 0) else (r_inner * 0.88)
		star_pts.append(center + Vector2(cos(ang), sin(ang)) * rad)
	fx.draw_polyline(star_pts, Color(0.98, 0.85, 0.44, 0.60), maxf(1.5, 2.0 * s), true)

	# 2b. Warm Espresso-Bronze Parchment Ribbon Backing behind Title Calligraphy
	var rib_x0: float = roundf(vp.x * 0.415)
	var rib_x1: float = roundf(vp.x - 48.0 * s)
	var rib_y0: float = roundf(vp.y * 0.305)
	var rib_y1: float = roundf(vp.y * 0.645)
	var rib_rect: Rect2 = Rect2(Vector2(rib_x0, rib_y0), Vector2(rib_x1 - rib_x0, rib_y1 - rib_y0))
	fx.draw_rect(rib_rect, Color(0.105, 0.074, 0.044, 0.90), true)
	fx.draw_line(Vector2(rib_x0, rib_y0), Vector2(rib_x1, rib_y0), Color(0.847, 0.678, 0.353, 0.82), maxf(1.5, 2.0 * s), true)
	fx.draw_line(Vector2(rib_x0, rib_y1), Vector2(rib_x1, rib_y1), Color(0.847, 0.678, 0.353, 0.82), maxf(1.5, 2.0 * s), true)

	# 3. Double burnished-gold & sunlit sea-celadon rails top and bottom
	var gold_rail: Color = Color(0.94, 0.76, 0.36, 0.98)
	var cyan_rail: Color = Color(0.42, 0.82, 0.78, 0.85)
	fx.draw_line(Vector2(0.0, yt_l), Vector2(vp.x, yt_r), gold_rail, maxf(2.5, 3.6 * s), true)
	fx.draw_line(Vector2(0.0, yt_l + 6.0 * s), Vector2(vp.x, yt_r + 6.0 * s), cyan_rail, maxf(1.4, 2.0 * s), true)
	fx.draw_line(Vector2(0.0, yb_l), Vector2(vp.x, yb_r), gold_rail, maxf(2.5, 3.6 * s), true)
	fx.draw_line(Vector2(0.0, yb_l - 6.0 * s), Vector2(vp.x, yb_r - 6.0 * s), cyan_rail, maxf(1.4, 2.0 * s), true)

	# 4. 38 sunlit gold & sea-celadon wind motes streaming across ribbon
	for m: int in range(38):
		var mf: float = float(m)
		var px_t: float = fmod(mf * 0.273 + elapsed * (0.14 + 0.03 * float(m % 4)), 1.0)
		var py_t: float = 0.08 + 0.84 * fmod(mf * 0.618, 1.0)
		var py_top: float = lerpf(yt_l, yt_r, px_t)
		var py_bot: float = lerpf(yb_l, yb_r, px_t)
		var mp: Vector2 = Vector2(vp.x * px_t, lerpf(py_top, py_bot, py_t) + sin(elapsed * 3.0 + mf) * 6.0 * s)
		var m_col: Color = Color(0.45, 0.88, 0.84, 0.78) if (m % 3 == 0) else Color(1.0, 0.88, 0.44, 0.88)
		fx.draw_circle(mp, maxf(1.8, (2.2 + float(m % 3)) * s), m_col)


func step_explore_process(delta: float) -> void:
	if hud._r40_was_recovering and hud._exp_regen_badge != null and hud._exp_regen_badge.visible:
		hud._r40_regen_pulse_t += delta
		var pulse_a: float = 0.72 + 0.28 * sin(hud._r40_regen_pulse_t * 5.2)
		if hud._exp_regen_dot != null:
			hud._exp_regen_dot.modulate.a = pulse_a
	elif hud._r40_regen_flash_timer > 0.0:
		hud._r40_regen_flash_timer = maxf(0.0, hud._r40_regen_flash_timer - delta)
		if hud._r40_regen_flash_timer <= 0.0 and hud._exp_regen_badge != null:
			hud._exp_regen_badge.visible = false

	if hud._r40_seal_banner_timer > 0.0 and hud._r40_seal_banner != null:
		hud._r40_seal_banner_timer = maxf(0.0, hud._r40_seal_banner_timer - delta)
		if hud._r40_seal_banner_timer <= 0.55:
			hud._r40_seal_banner.modulate.a = clampf(hud._r40_seal_banner_timer / 0.55, 0.0, 1.0)
		if hud._r40_seal_banner_timer <= 0.0:
			hud._r40_seal_banner.visible = false

	if hud._r41_seal_cutscene_active and hud._r41_seal_cutscene_layer != null:
		hud._r41_seal_cutscene_timer = maxf(0.0, hud._r41_seal_cutscene_timer - delta)
		var dur: float = maxf(0.1, hud._r41_seal_cutscene_duration)
		var elapsed: float = dur - hud._r41_seal_cutscene_timer
		var fade_in: float = clampf(elapsed / 0.28, 0.0, 1.0)
		var fade_out: float = clampf(hud._r41_seal_cutscene_timer / 0.45, 0.0, 1.0) if hud._r41_seal_cutscene_timer < 0.45 else 1.0
		hud._r41_seal_cutscene_layer.modulate.a = minf(fade_in, fade_out)
		hud._r41_seal_cutscene_layer.visible = hud._hud_visible
		if hud._r32_toast_panel != null and hud._r32_toast_panel.visible:
			clear_toast_instant()
		if hud._cutin_layer != null and hud._cutin_layer.visible:
			hud._cutin_layer.visible = false
			hud._cutin_layer.modulate.a = 0.0
		if hud._r41_seal_cutscene_fx != null:
			hud._r41_seal_cutscene_fx.queue_redraw()
		if hud._r41_seal_cutscene_timer <= 0.0:
			dismiss_wind_seal_cutscene()


# ---------------------------------------------------------------------------
# Settings Popover, Toast, & Elevator Helpers
# ---------------------------------------------------------------------------
func refresh_settings_button_labels() -> void:
	if hud._set_cam_btn != null:
		var mode_tag: String = "自由3D" if hud._cam_mode_name == "free_3d" else "HD-2D"
		hud._set_cam_btn.text = "[V] 切换视角（当前：%s）" % mode_tag
	if hud._set_auto3d_btn != null:
		var st_tag: String = "开" if hud._auto_3d_interior_enabled else "关"
		hud._set_auto3d_btn.text = "[I] 进门自动3D：%s" % st_tag


func on_settings_cam_pressed() -> void:
	if hud._player_ctrl_ref == null or not is_instance_valid(hud._player_ctrl_ref):
		return
	if hud._player_ctrl_ref.has_method("toggle_camera_mode"):
		hud._player_ctrl_ref.call("toggle_camera_mode")
	elif hud._player_ctrl_ref.has_method("set_camera_mode"):
		var next_mode: String = "overhead" if hud._cam_mode_name == "free_3d" else "free_3d"
		hud._player_ctrl_ref.call("set_camera_mode", next_mode, false)
	refresh_settings_button_labels()


func on_settings_auto3d_pressed() -> void:
	if hud._player_ctrl_ref != null and is_instance_valid(hud._player_ctrl_ref) and hud._player_ctrl_ref.has_method("toggle_auto_3d_interior"):
		hud._player_ctrl_ref.call("toggle_auto_3d_interior")
	refresh_settings_button_labels()


func on_settings_unstuck_pressed() -> void:
	hud.set_settings_popover_open(false)
	if hud._player_ctrl_ref != null and is_instance_valid(hud._player_ctrl_ref) and hud._player_ctrl_ref.has_method("trigger_manual_unstuck"):
		hud._player_ctrl_ref.call("trigger_manual_unstuck")


func on_settings_help_pressed() -> void:
	hud.set_settings_popover_open(false)
	hud.toggle_controls_help()


func on_engage_button_pressed() -> void:
	var kev: InputEventKey = InputEventKey.new()
	kev.keycode = KEY_R
	kev.physical_keycode = KEY_R
	kev.pressed = true
	Input.parse_input_event(kev)


func show_toast(msg: String, duration_sec: float = 2.6) -> void:
	hide_shop_ui_toast()
	if hud._r41_seal_cutscene_active:
		clear_toast_instant()
		return
	if hud._r32_toast_panel == null or hud._r32_toast_lbl == null:
		return
	var clean: String = msg.strip_edges()
	if clean.is_empty():
		clear_toast_instant()
		return
	hud._r32_toast_lbl.text = clean
	layout_toast_only()
	hud._r32_toast_panel.visible = hud._hud_visible
	if hud._r32_toast_tween != null and is_instance_valid(hud._r32_toast_tween):
		hud._r32_toast_tween.kill()
	hud._r32_toast_panel.modulate.a = 0.0
	hud._r32_toast_tween = hud.create_tween()
	hud._r32_toast_tween.set_ignore_time_scale(true)
	hud._r32_toast_tween.tween_property(hud._r32_toast_panel, "modulate:a", 1.0, 0.14)

	hud._r32_toast_token += 1
	var my_token: int = hud._r32_toast_token
	var dur: float = maxf(0.4, duration_sec)
	if hud.is_inside_tree():
		hud.get_tree().create_timer(dur, true).timeout.connect(func() -> void:
			if my_token != hud._r32_toast_token or not is_instance_valid(hud) or not is_instance_valid(hud._r32_toast_panel):
				return
			if hud._r32_toast_tween != null and is_instance_valid(hud._r32_toast_tween):
				hud._r32_toast_tween.kill()
			hud._r32_toast_tween = hud.create_tween()
			hud._r32_toast_tween.set_ignore_time_scale(true)
			hud._r32_toast_tween.tween_property(hud._r32_toast_panel, "modulate:a", 0.0, 0.22)
			hud._r32_toast_tween.finished.connect(func() -> void:
				if my_token == hud._r32_toast_token and is_instance_valid(hud._r32_toast_panel):
					hud._r32_toast_panel.visible = false
			)
		)


func clear_toast_instant() -> void:
	hud._r32_toast_token += 1
	if hud._r32_toast_tween != null and is_instance_valid(hud._r32_toast_tween):
		hud._r32_toast_tween.kill()
		hud._r32_toast_tween = null
	if hud._r32_toast_panel != null and is_instance_valid(hud._r32_toast_panel):
		hud._r32_toast_panel.visible = false
		hud._r32_toast_panel.modulate.a = 0.0
	if hud._r32_toast_lbl != null and is_instance_valid(hud._r32_toast_lbl):
		hud._r32_toast_lbl.text = ""
	hide_shop_ui_toast()


func hide_shop_ui_toast() -> void:
	if hud._shop_ui_ref == null or not is_instance_valid(hud._shop_ui_ref):
		return
	var cur_tok: Variant = hud._shop_ui_ref.get("_toast_hide_token")
	if cur_tok is int:
		hud._shop_ui_ref.set("_toast_hide_token", int(cur_tok) + 1)
	var tw_v: Variant = hud._shop_ui_ref.get("_toast_tween")
	if tw_v is Tween and is_instance_valid(tw_v):
		(tw_v as Tween).kill()
	var tp_v: Variant = hud._shop_ui_ref.get("_toast_panel")
	if tp_v is Control and is_instance_valid(tp_v):
		var tp: Control = tp_v as Control
		tp.visible = false
		tp.modulate.a = 0.0


func patch_shop_ui_toast_style() -> void:
	if hud._shop_ui_ref == null or not is_instance_valid(hud._shop_ui_ref):
		return
	var s_lbl_v: Variant = hud._shop_ui_ref.get("_toast_lbl")
	if s_lbl_v is Label:
		var s_lbl: Label = s_lbl_v as Label
		s_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		s_lbl.custom_minimum_size = Vector2.ZERO
		s_lbl.theme_type_variation = &""
		if hud._font_ui != null:
			s_lbl.add_theme_font_override("font", hud._font_ui)
		s_lbl.add_theme_font_size_override("font_size", 18)
		s_lbl.add_theme_color_override("font_color", UIHud.R32_COL_ESPRESSO)
		s_lbl.add_theme_constant_override("outline_size", 0)


func open_elevator_menu(current_stop_idx: int = 2) -> void:
	hud._elev_current_stop = clampi(current_stop_idx, 0, 2)
	hud._elev_focus_row = row_index_for_stop(hud._elev_current_stop)
	hud._elev_open = true
	refresh_elevator_rows()
	hud._sync_component_visibility()


func row_index_for_stop(stop_idx: int) -> int:
	for i: int in range(ELEV_FLOORS.size()):
		if int(ELEV_FLOORS[i]["stop_idx"]) == stop_idx:
			return i
	return 0


func move_elevator_focus(delta_row: int) -> void:
	hud._elev_focus_row = clampi(hud._elev_focus_row + delta_row, 0, ELEV_FLOORS.size() - 1)
	refresh_elevator_rows()


func confirm_elevator_stop(stop_idx: int) -> void:
	hud.close_elevator_menu()
	if hud.elevator_floor_selected.get_connections().is_empty():
		if hud._links_builder_ref != null and hud._links_builder_ref.has_method("move_to_stop"):
			hud._links_builder_ref.call("move_to_stop", stop_idx)
	hud.elevator_floor_selected.emit(stop_idx)


func refresh_elevator_rows() -> void:
	for i: int in range(hud._elev_rows.size()):
		var row: Dictionary = hud._elev_rows[i]
		var rbtn: Button = row["btn"] as Button
		var rbell: TextureRect = row["bell"] as TextureRect
		var rlbl: Label = row["lbl"] as Label
		var stop_idx: int = int(row["stop_idx"])
		var base_txt: String = str(row["base_label"])
		var is_cur: bool = (stop_idx == hud._elev_current_stop)
		var is_sel: bool = (i == hud._elev_focus_row)
		rlbl.text = ("%s（当前）" % base_txt) if is_cur else base_txt
		rbell.modulate.a = 1.0 if is_sel else 0.0
		rbtn.add_theme_stylebox_override("normal", hud._sb_elev_active if is_sel else hud._sb_elev_idle)
		rlbl.add_theme_color_override("font_color", UIHud.COL_INK_WALNUT if is_sel else UIHud.COL_INK_WALNUT_MUTED)


# ---------------------------------------------------------------------------
# Explore & Utility Layouts
# ---------------------------------------------------------------------------
func layout_explore(vp: Vector2, s: float, margin: float, map_d: float) -> void:
	if hud._r35_explore_root == null:
		return

	if hud._exp_top_left_vbox != null:
		hud._exp_top_left_vbox.add_theme_constant_override("separation", roundi(5.0 * s))
		if hud._zone_bell_icon != null:
			hud._zone_bell_icon.custom_minimum_size = Vector2(22.0 * s, 22.0 * s)
		if hud._zone_name_lbl != null:
			hud._apply_lbl(hud._zone_name_lbl, hud._font_ui, roundi(19.0 * s), UIHud.COL_INK_WALNUT, false)
		if hud._zone_tag_lbl != null:
			hud._apply_lbl(hud._zone_tag_lbl, hud._font_ui, roundi(12.5 * s), UIHud.COL_CELADON_INK, false)
		if hud._obj_lbl != null:
			hud._apply_lbl(hud._obj_lbl, hud._font_ui, roundi(13.5 * s), UIHud.COL_INK_WALNUT_MUTED, false)
		if hud._obj_sep != null:
			hud._obj_sep.custom_minimum_size = Vector2(maxf(1.0, 1.5 * s), roundf(15.0 * s))
		if hud._exp_chest_icon != null:
			hud._exp_chest_icon.custom_minimum_size = Vector2(18.0 * s, 18.0 * s)
		if hud._exp_chest_lbl != null:
			hud._apply_lbl(hud._exp_chest_lbl, hud._font_num, roundi(13.5 * s), UIHud.COL_GOLD_INK_LIGHT, false)
		if hud._r40_meta_row != null:
			hud._r40_meta_row.add_theme_constant_override("separation", roundi(8.0 * s))
		if hud._squad_gold_icon != null:
			hud._squad_gold_icon.custom_minimum_size = Vector2(18.0 * s, 18.0 * s)
		if hud._squad_gold_lbl != null:
			hud._apply_lbl(hud._squad_gold_lbl, hud._font_num, roundi(14.0 * s), UIHud.COL_GOLD_INK_LIGHT, false)
		if hud._squad_meta_sep != null:
			hud._squad_meta_sep.custom_minimum_size = Vector2(maxf(1.0, 1.5 * s), roundf(14.0 * s))
		if hud._squad_pouch_icon != null:
			hud._squad_pouch_icon.custom_minimum_size = Vector2(18.0 * s, 18.0 * s)
		if hud._squad_pouch_lbl != null:
			hud._apply_lbl(hud._squad_pouch_lbl, hud._font_ui, roundi(13.0 * s), UIHud.COL_INK_WALNUT, false)
		if hud._exp_regen_dot != null:
			hud._exp_regen_dot.custom_minimum_size = Vector2(roundf(8.0 * s), roundf(8.0 * s))
		if hud._exp_regen_lbl != null:
			hud._apply_lbl(hud._exp_regen_lbl, hud._font_ui, roundi(13.0 * s), Color("#175237"), false)
		hud._exp_top_left_vbox.position = Vector2(margin, roundf(14.0 * s))
		hud._exp_top_left_vbox.reset_size()

	if hud._settings_btn != null:
		var sbtn_w: float = roundf(108.0 * s)
		var sbtn_h: float = roundf(34.0 * s)
		if hud._settings_btn_icon != null:
			hud._settings_btn_icon.custom_minimum_size = Vector2(17.0 * s, 17.0 * s)
		if hud._settings_btn_lbl != null:
			hud._apply_lbl(hud._settings_btn_lbl, hud._font_ui, roundi(14.5 * s), UIHud.COL_INK_WALNUT, false)
		hud._settings_btn.size = Vector2(sbtn_w, sbtn_h)
		var sbtn_x: float = vp.x - sbtn_w - margin
		var sbtn_y: float = roundf(14.0 * s) + map_d + roundf(8.0 * s)
		hud._settings_btn.position = Vector2(sbtn_x, sbtn_y)

		if hud._settings_popover != null:
			var pop_w: float = roundf(290.0 * s)
			for b: Button in [hud._set_cam_btn, hud._set_auto3d_btn, hud._set_unstuck_btn, hud._set_help_btn]:
				if b != null:
					b.add_theme_font_size_override("font_size", roundi(14.0 * s))
					b.custom_minimum_size = Vector2(pop_w - 24.0 * s, roundf(36.0 * s))
			hud._settings_popover.custom_minimum_size = Vector2(pop_w, 0.0)
			hud._settings_popover.reset_size()
			var pmin: Vector2 = hud._settings_popover.get_combined_minimum_size()
			hud._settings_popover.size = Vector2(maxf(pop_w, pmin.x), pmin.y)
			hud._settings_popover.position = Vector2(vp.x - hud._settings_popover.size.x - margin, sbtn_y + sbtn_h + roundf(6.0 * s))

	layout_audio_mute(vp, s, margin, map_d)

	if hud._squad_wrap != null:
		hud._squad_wrap.add_theme_constant_override("separation", roundi(4.0 * s))
		if hud._squad_cards_hbox != null:
			hud._squad_cards_hbox.add_theme_constant_override("separation", roundi(8.0 * s))
		var card_w: float = roundf(174.0 * s)
		var card_h: float = roundf(74.0 * s)
		for card: Dictionary in hud._squad_cards:
			var btn: Button = card["btn"] as Button
			btn.custom_minimum_size = Vector2(card_w, card_h)
			btn.size = Vector2(card_w, card_h)
			var chb: HBoxContainer = card["hbox"] as HBoxContainer
			chb.add_theme_constant_override("separation", roundi(7.0 * s))
			chb.offset_left = 7.0 * s
			chb.offset_right = -7.0 * s
			chb.offset_top = 5.0 * s
			chb.offset_bottom = -5.0 * s
			var pw: Control = card["pwrap"] as Control
			pw.custom_minimum_size = Vector2(48.0 * s, 48.0 * s)
			var lpill: PanelContainer = card["leader_pill"] as PanelContainer
			lpill.position = Vector2(-2.0 * s, -2.0 * s)
			hud._apply_lbl(card["leader_lbl"] as Label, hud._font_ui, roundi(10.0 * s), UIHud.COL_INK_WALNUT, false)
			(card["role_icon"] as TextureRect).custom_minimum_size = Vector2(16.0 * s, 16.0 * s)
			hud._apply_lbl(card["name_lbl"] as Label, hud._font_ui, roundi(14.5 * s), UIHud.COL_INK_WALNUT, false)
			hud._apply_lbl(card["lv_lbl"] as Label, hud._font_num, roundi(12.5 * s), UIHud.COL_GOLD_INK_LIGHT, false)
			(card["hp_bar"] as ProgressBar).custom_minimum_size = Vector2(0.0, roundf(8.0 * s))
			hud._apply_lbl(card["hp_lbl"] as Label, hud._font_num, roundi(12.5 * s), UIHud.COL_INK_WALNUT, false)

		hud._squad_wrap.reset_size()
		var sw_min: Vector2 = hud._squad_wrap.get_combined_minimum_size()
		hud._squad_wrap.size = sw_min
		hud._squad_wrap.position = Vector2(margin, vp.y - sw_min.y - margin)

	if hud._exp_quick_wrap != null:
		hud._exp_quick_wrap.add_theme_constant_override("separation", roundi(6.0 * s))
		hud._exp_quick_hbox.add_theme_constant_override("separation", roundi(8.0 * s))
		layout_quick_slot_list(hud._exp_quick_slots, 74.0 * s, 66.0 * s, s)
		hud._exp_actions_hbox.add_theme_constant_override("separation", roundi(8.0 * s))
		for abtn: Button in [hud._exp_growth_btn, hud._exp_bag_btn, hud._exp_quest_btn, hud._exp_fast_travel_btn, hud._exp_engage_btn]:
			if abtn != null:
				abtn.add_theme_font_size_override("font_size", roundi(13.5 * s))
				abtn.custom_minimum_size = Vector2(roundf(92.0 * s if abtn in [hud._exp_quest_btn, hud._exp_fast_travel_btn] else 98.0 * s), roundf(34.0 * s))
		hud._exp_quick_wrap.reset_size()
		var qw_min: Vector2 = hud._exp_quick_wrap.get_combined_minimum_size()
		hud._exp_quick_wrap.size = qw_min
		hud._exp_quick_wrap.position = Vector2(vp.x - qw_min.x - margin, vp.y - qw_min.y - margin)

	layout_r40_overlays()


func layout_audio_mute(vp: Vector2, s: float, margin: float, map_d: float) -> void:
	if hud._audio_mute_btn == null:
		return
	var mw: float = roundf(118.0 * s)
	var mh: float = roundf(34.0 * s)
	hud._audio_mute_btn.add_theme_font_size_override("font_size", roundi(13.5 * s))
	hud._audio_mute_btn.custom_minimum_size = Vector2(mw, mh)
	hud._audio_mute_btn.size = Vector2(mw, mh)
	if hud._in_combat_hud:
		hud._audio_mute_btn.position = Vector2(vp.x - mw - margin, roundf(8.0 * s))
	else:
		var sbtn_w: float = roundf(108.0 * s)
		var sbtn_x: float = vp.x - sbtn_w - margin
		var sbtn_y: float = roundf(14.0 * s) + map_d + roundf(8.0 * s)
		hud._audio_mute_btn.position = Vector2(sbtn_x - mw - roundf(8.0 * s), sbtn_y)


func layout_r40_overlays() -> void:
	var vp: Vector2 = hud._get_viewport_size_safe()
	var s: float = hud._scale_factor(vp)
	if hud._r40_seal_banner != null:
		if hud._sb_r40_seal_banner != null:
			hud._sb_r40_seal_banner.content_margin_left = roundf(26.0 * s)
			hud._sb_r40_seal_banner.content_margin_right = roundf(28.0 * s)
			hud._sb_r40_seal_banner.content_margin_top = roundf(14.0 * s)
			hud._sb_r40_seal_banner.content_margin_bottom = roundf(14.0 * s)
		if hud._r40_seal_icon != null:
			hud._r40_seal_icon.custom_minimum_size = Vector2(roundf(38.0 * s), roundf(38.0 * s))
		if hud._r40_seal_title_lbl != null:
			hud._apply_lbl(hud._r40_seal_title_lbl, hud._font_ui, roundi(20.0 * s), Color("#FFE699"), true)
		if hud._r40_seal_sub_lbl != null:
			hud._apply_lbl(hud._r40_seal_sub_lbl, hud._font_ui, roundi(14.5 * s), UIHud.COL_INK_ON_DEEP, false)
		hud._r40_seal_banner.reset_size()
		var b_min: Vector2 = hud._r40_seal_banner.get_combined_minimum_size()
		hud._r40_seal_banner.size = b_min
		var banner_y: float = roundf(vp.y - b_min.y - 24.0 * s) if hud._r41_seal_cutscene_active else roundf(76.0 * s)
		hud._r40_seal_banner.position = Vector2(roundf((vp.x - b_min.x) * 0.5), banner_y)

	if hud._r41_seal_cutscene_layer != null:
		hud._r41_seal_cutscene_layer.position = Vector2.ZERO
		hud._r41_seal_cutscene_layer.size = vp
		if hud._r41_seal_cutscene_bg != null:
			hud._r41_seal_cutscene_bg.position = Vector2.ZERO
			hud._r41_seal_cutscene_bg.size = vp
		if hud._r41_seal_cutscene_fx != null:
			hud._r41_seal_cutscene_fx.position = Vector2.ZERO
			hud._r41_seal_cutscene_fx.size = vp

		var title_font: Font = hud._font_ui
		if hud._theme != null:
			var raw_tf: Font = hud._theme.get_font_title()
			if raw_tf != null:
				var fv: FontVariation = FontVariation.new()
				fv.base_font = raw_tf
				fv.variation_embolden = 0.06
				if hud._font_ui != null:
					fv.fallbacks = [hud._font_ui]
				title_font = fv

		var port_w: float = roundf(328.0 * s)
		var port_h: float = roundf(412.0 * s)
		if hud._r41_seal_cutscene_portrait != null:
			hud._r41_seal_cutscene_portrait.custom_minimum_size = Vector2(port_w - roundf(8.0 * s), port_h - roundf(8.0 * s))
		if hud._r41_seal_cutscene_portrait_panel != null:
			hud._r41_seal_cutscene_portrait_panel.custom_minimum_size = Vector2(port_w, port_h)
			hud._r41_seal_cutscene_portrait_panel.size = Vector2(port_w, port_h)
			hud._r41_seal_cutscene_portrait_panel.position = Vector2(roundf(vp.x * 0.285 - port_w * 0.5), roundf(vp.y * 0.445 - port_h * 0.5))

		var info_x: float = roundf(vp.x * 0.435)
		var info_w: float = roundf(vp.x * 0.495)
		if hud._r41_seal_cutscene_kicker_lbl != null:
			hud._apply_lbl(hud._r41_seal_cutscene_kicker_lbl, hud._font_ui, roundi(16.0 * s), Color("#9EEFF7"), true)
			hud._r41_seal_cutscene_kicker_lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.04, 0.94))
		if hud._r41_seal_cutscene_title_lbl != null:
			hud._apply_lbl(hud._r41_seal_cutscene_title_lbl, title_font, roundi(56.0 * s), Color("#FFE894"), true)
			hud._r41_seal_cutscene_title_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03, 0.96))
			hud._r41_seal_cutscene_title_lbl.add_theme_constant_override("outline_size", roundi(4.0 * s))
			hud._r41_seal_cutscene_title_lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.02, 0.02, 0.80))
			hud._r41_seal_cutscene_title_lbl.add_theme_constant_override("shadow_offset_x", roundi(2.0 * s))
			hud._r41_seal_cutscene_title_lbl.add_theme_constant_override("shadow_offset_y", roundi(3.0 * s))
			hud._r41_seal_cutscene_title_lbl.add_theme_constant_override("shadow_outline_size", roundi(4.0 * s))
		if hud._r41_seal_cutscene_emblem_lbl != null:
			hud._apply_lbl(hud._r41_seal_cutscene_emblem_lbl, hud._font_ui, roundi(30.0 * s), Color("#A8FAFF"), true)
			hud._r41_seal_cutscene_emblem_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.08, 0.96))
			hud._r41_seal_cutscene_emblem_lbl.add_theme_constant_override("outline_size", roundi(5.0 * s))
		if hud._r41_seal_cutscene_divider != null:
			hud._r41_seal_cutscene_divider.custom_minimum_size = Vector2(minf(info_w, roundf(580.0 * s)), maxf(2.0, roundf(2.5 * s)))
		if hud._r41_seal_cutscene_sub_lbl != null:
			hud._apply_lbl(hud._r41_seal_cutscene_sub_lbl, hud._font_ui, roundi(20.0 * s), UIHud.COL_INK_ON_DEEP, true)
			hud._r41_seal_cutscene_sub_lbl.add_theme_color_override("font_outline_color", Color(0.07, 0.05, 0.04, 0.94))
			hud._r41_seal_cutscene_sub_lbl.add_theme_constant_override("outline_size", roundi(3.0 * s))
			hud._r41_seal_cutscene_sub_lbl.custom_minimum_size = Vector2(info_w, 0.0)
		if hud._r41_seal_cutscene_badge_lbl != null:
			hud._apply_lbl(hud._r41_seal_cutscene_badge_lbl, hud._font_ui, roundi(19.5 * s), Color("#FFE894"), true)
			hud._r41_seal_cutscene_badge_lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03, 0.94))
			hud._r41_seal_cutscene_badge_lbl.add_theme_constant_override("outline_size", roundi(3.0 * s))

		if hud._r41_seal_cutscene_info_vbox != null:
			hud._r41_seal_cutscene_info_vbox.add_theme_constant_override("separation", roundi(14.0 * s))
			hud._r41_seal_cutscene_info_vbox.custom_minimum_size = Vector2(info_w, 0.0)
			hud._r41_seal_cutscene_info_vbox.reset_size()
			var info_min: Vector2 = hud._r41_seal_cutscene_info_vbox.get_combined_minimum_size()
			hud._r41_seal_cutscene_info_vbox.size = Vector2(info_w, info_min.y)
			hud._r41_seal_cutscene_info_vbox.position = Vector2(info_x, roundf(vp.y * 0.48 - info_min.y * 0.5))

		if hud._r41_seal_cutscene_skip_btn != null:
			if hud._font_ui != null:
				hud._r41_seal_cutscene_skip_btn.add_theme_font_override("font", hud._font_ui)
			hud._r41_seal_cutscene_skip_btn.add_theme_font_size_override("font_size", roundi(15.0 * s))
			hud._r41_seal_cutscene_skip_btn.add_theme_color_override("font_color", UIHud.COL_INK_ON_DEEP)
			hud._r41_seal_cutscene_skip_btn.add_theme_color_override("font_hover_color", Color("#FFE894"))
			hud._r41_seal_cutscene_skip_btn.reset_size()
			var sk_min: Vector2 = hud._r41_seal_cutscene_skip_btn.get_combined_minimum_size()
			hud._r41_seal_cutscene_skip_btn.size = sk_min
			hud._r41_seal_cutscene_skip_btn.position = Vector2(roundf(vp.x - sk_min.x - 28.0 * s), roundf(vp.y - sk_min.y - 26.0 * s))


func layout_help_and_elevator(vp: Vector2, s: float, margin: float) -> void:
	if hud._elev_panel != null:
		var elev_w: float = roundf(344.0 * s)
		if hud._elev_vbox != null:
			hud._elev_vbox.add_theme_constant_override("separation", roundi(10.0 * s))
		if hud._elev_title_lbl != null:
			hud._style_label(hud._elev_title_lbl, hud._font_ui, roundi(22.0 * s), UIHud.COL_INK_WALNUT)
		if hud._elev_sep != null:
			hud._elev_sep.custom_minimum_size = Vector2(0.0, maxf(1.5, 2.0 * s))
		for row: Dictionary in hud._elev_rows:
			var rbtn: Button = row["btn"] as Button
			var rhb: HBoxContainer = row["hbox"] as HBoxContainer
			var rbell: TextureRect = row["bell"] as TextureRect
			var rlbl: Label = row["lbl"] as Label
			rbtn.custom_minimum_size = Vector2(elev_w - 56.0 * s, roundf(46.0 * s))
			rhb.add_theme_constant_override("separation", roundi(8.0 * s))
			rhb.offset_left = 10.0 * s
			rhb.offset_right = -10.0 * s
			rhb.offset_top = 0.0
			rhb.offset_bottom = 0.0
			rbell.custom_minimum_size = Vector2(24.0 * s, 24.0 * s)
			hud._style_label(rlbl, hud._font_ui, roundi(19.0 * s), UIHud.COL_INK_WALNUT)
		hud._elev_panel.custom_minimum_size = Vector2(elev_w, 0.0)
		hud._elev_panel.reset_size()
		var elev_min: Vector2 = hud._elev_panel.get_combined_minimum_size()
		hud._elev_panel.size = Vector2(maxf(elev_w, elev_min.x), elev_min.y)
		hud._elev_panel.position = Vector2(margin, roundf(vp.y * 0.24))

	if hud._help_expanded_panel != null:
		var hw: float = roundf(480.0 * s)
		if hud._help_header_btn != null:
			hud._help_header_btn.add_theme_font_override("font", hud._font_ui)
			hud._help_header_btn.add_theme_font_size_override("font_size", roundi(18.0 * s))
			hud._help_header_btn.custom_minimum_size = Vector2(0.0, roundf(42.0 * s))
		if hud._help_rows_margin != null:
			hud._help_rows_margin.add_theme_constant_override("margin_left", roundi(8.0 * s))
			hud._help_rows_margin.add_theme_constant_override("margin_right", roundi(8.0 * s))
			hud._help_rows_margin.add_theme_constant_override("margin_top", roundi(4.0 * s))
			hud._help_rows_margin.add_theme_constant_override("margin_bottom", roundi(8.0 * s))
		if hud._help_rows_vbox != null:
			hud._help_rows_vbox.add_theme_constant_override("separation", roundi(7.0 * s))
		for pair: Dictionary in hud._help_row_pairs:
			var kl: Label = pair.get("key_lbl", null) as Label
			var dl: Label = pair.get("desc_lbl", null) as Label
			if kl != null:
				hud._apply_lbl(kl, hud._font_num, roundi(14.5 * s), UIHud.COL_CELADON_INK, false)
			if dl != null:
				hud._apply_lbl(dl, hud._font_ui, roundi(14.5 * s), UIHud.COL_INK_WALNUT, false)
		hud._help_expanded_panel.custom_minimum_size = Vector2(hw, 0.0)
		hud._help_expanded_panel.reset_size()
		var hmin: Vector2 = hud._help_expanded_panel.get_combined_minimum_size()
		hud._help_expanded_panel.size = Vector2(maxf(hw, hmin.x), hmin.y)
		var bot_clear: float = roundf(142.0 * s)
		hud._help_expanded_panel.position = Vector2(vp.x - hud._help_expanded_panel.size.x - margin, vp.y - hud._help_expanded_panel.size.y - bot_clear)

	layout_toast_only()


func layout_toast_only() -> void:
	if hud._r32_toast_panel == null or hud._r32_toast_lbl == null:
		return
	var vp: Vector2 = hud._get_viewport_size_safe()
	var s: float = hud._scale_factor(vp)
	hud._r32_toast_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hud._apply_lbl(hud._r32_toast_lbl, hud._font_ui, roundi(15.5 * s), UIHud.COL_INK_WALNUT, false)
	hud._r32_toast_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	hud._r32_toast_lbl.custom_minimum_size = Vector2.ZERO
	hud._r32_toast_panel.custom_minimum_size = Vector2(roundf(180.0 * s), roundf(38.0 * s))
	hud._r32_toast_panel.reset_size()

	var max_w: float = roundf(vp.x * 0.46)
	var tmin: Vector2 = hud._r32_toast_panel.get_combined_minimum_size()
	if tmin.x > max_w:
		hud._r32_toast_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hud._r32_toast_lbl.custom_minimum_size = Vector2(max_w - 48.0 * s, 0.0)
		hud._r32_toast_panel.reset_size()
		tmin = hud._r32_toast_panel.get_combined_minimum_size()

	var tw: float = clampf(tmin.x, roundf(180.0 * s), max_w)
	var th: float = maxf(tmin.y, roundf(38.0 * s))
	hud._r32_toast_panel.size = Vector2(tw, th)
	var ty: float = roundf(24.0 * s)
	if hud._in_combat_hud:
		ty = roundf(192.0 * s)
		if hud._cmb_enemy_wrap != null and hud._cmb_enemy_wrap.visible and hud._cmb_enemy_wrap.size.y > 10.0:
			ty = maxf(ty, hud._cmb_enemy_wrap.position.y + hud._cmb_enemy_wrap.size.y + roundf(10.0 * s))
	elif hud._result_banner_visible and hud._r35_victory_panel != null and hud._r35_victory_panel.visible and hud._r35_victory_panel.size.y > 10.0:
		ty = maxf(ty, hud._r35_victory_panel.position.y + hud._r35_victory_panel.size.y + roundf(10.0 * s))
	hud._r32_toast_panel.position = Vector2((vp.x - tw) * 0.5, ty)
