extends RefCounted

## Dialogue box, interact prompt, portrait cache, and single-handler click/input
## delegation helper for UIHud (flattened from R24..R40).

const PORTRAIT_DIR: String = "res://assets/portraits/"
const R43_PORTRAIT_DIR: String = "res://assets/round43/portraits/"
const DLG_CLICK_DEBOUNCE_MS: int = 80
const R43_EXTENDED_PORTRAIT_IDS: Array[String] = ["kai", "vera", "lorne", "inspector"]

const RESIDENT_BADGES: Dictionary = {
	"mon_slime": "史莱姆",
	"mon_wolf": "野狼",
	"mon_skeleton": "骷髅",
	"captain_vance": "船长",
	"vance": "船长",
	"caravan_leader": "商队",
	"outskirts_farmer": "农夫",
	"outskirts_guard": "守备",
	"outskirts_ranger": "游侠",
	"fiona": "书记",
	"morris": "镇长",
	"mia": "烘焙",
	"aren": "剑士",
	"baron": "铁卫",
	"lina": "白魔",
	"kai": "游骑",
	"vera": "监察",
	"lorne": "灰风",
	"inspector": "督察",
	"church_inspector": "督察",
	"guard_rain": "卫队",
	"merchant_buck": "行商",
	"sailor_owen": "海港",
	"smith_glenn": "铁匠",
	"sister_clara": "圣堂",
	"watcher_harold": "守望",
	"tavern_innkeeper": "掌柜",
	"innkeeper_marta": "掌柜",
	"marta": "掌柜",
	"tavern_patron": "旅人",
	"tavern_bard": "诗人",
	"house04_resident": "居民",
	"monument": "铭碑",
	"stele": "铭碑",
	"plaque": "铭碑",
	"chronicle": "镇志",
	"narrator": "手账",
}

var hud: UIHud = null


func _init(owner_hud: UIHud = null) -> void:
	hud = owner_hud


func init_r40_styles() -> void:
	if hud == null or hud._r40_dlg_styles_ready:
		return
	hud._r40_dlg_styles_ready = true

	hud._sb_r40_dlg_card = UIHud._make_flat_box(
		UIHud.COL_PARCHMENT_ELEV,
		UIHud.COL_BORDER_CHAMPAGNE,
		2, 16, 38.0, 22.0
	)
	hud._sb_r40_dlg_card.shadow_color = Color(0.22, 0.16, 0.10, 0.18)
	hud._sb_r40_dlg_card.shadow_size = 10
	hud._sb_r40_dlg_card.shadow_offset = Vector2(0.0, 4.0)

	hud._sb_r40_dlg_portrait = UIHud._make_flat_box(
		UIHud.COL_PARCHMENT_ELEV,
		UIHud.COL_BORDER_GOLD,
		3, 120, 0.0, 0.0
	)
	hud._sb_r40_dlg_portrait.shadow_color = Color(0.22, 0.16, 0.10, 0.20)
	hud._sb_r40_dlg_portrait.shadow_size = 8

	hud._sb_r40_dlg_nameplate = UIHud._make_flat_box(
		Color(0.988, 0.933, 0.788, 0.98),
		UIHud.COL_BORDER_GOLD,
		2, 10, 18.0, 6.0
	)
	hud._sb_r40_dlg_nameplate.shadow_color = Color(0.22, 0.16, 0.10, 0.16)
	hud._sb_r40_dlg_nameplate.shadow_size = 5

	hud._sb_r40_dlg_continue_pill = UIHud._make_flat_box(
		UIHud.COL_CELADON_FILL,
		UIHud.COL_CELADON_BORDER,
		1, 9, 12.0, 4.0
	)
	hud._sb_r40_dlg_esc_pill = UIHud._make_flat_box(
		UIHud.COL_PARCHMENT_SUB,
		UIHud.COL_BORDER_CHAMPAGNE,
		1, 9, 10.0, 4.0
	)

	hud._sb_r40_prompt = UIHud._make_flat_box(
		UIHud.COL_PARCHMENT_BG,
		UIHud.COL_BORDER_GOLD,
		2, 16, 20.0, 7.0
	)
	hud._sb_r40_prompt.shadow_color = Color(0.22, 0.16, 0.10, 0.16)
	hud._sb_r40_prompt.shadow_size = 6
	hud._sb_r40_toast = UIHud._make_flat_box(
		UIHud.COL_PARCHMENT_ELEV,
		UIHud.COL_BORDER_GOLD,
		2, 12, 22.0, 9.0
	)
	hud._sb_r40_toast.shadow_color = Color(0.22, 0.16, 0.10, 0.16)
	hud._sb_r40_toast.shadow_size = 6
	hud._sb_r40_help = UIHud._make_flat_box(
		UIHud.COL_PARCHMENT_BG,
		UIHud.COL_BORDER_CHAMPAGNE,
		2, 14, 14.0, 12.0
	)
	hud._sb_r40_help.shadow_color = Color(0.22, 0.16, 0.10, 0.16)
	hud._sb_r40_help.shadow_size = 6
	hud._sb_r40_regen_badge = UIHud._make_flat_box(
		Color(0.886, 0.957, 0.918, 0.95),
		UIHud.COL_HP_EMERALD_LIGHT,
		1, 9, 10.0, 4.0
	)
	hud._sb_r40_regen_done_badge = UIHud._make_flat_box(
		Color(0.992, 0.941, 0.816, 0.96),
		UIHud.COL_BORDER_GOLD,
		1, 9, 10.0, 4.0
	)
	hud._sb_r40_seal_banner = UIHud._make_flat_box(
		Color(0.082, 0.068, 0.052, 0.94),
		UIHud.COL_BORDER_GOLD,
		2, 14, 22.0, 12.0
	)
	hud._sb_r40_seal_banner.shadow_color = Color(0.03, 0.02, 0.02, 0.45)
	hud._sb_r40_seal_banner.shadow_size = 12

	hud._sb_r43_choice_idle = UIHud._make_flat_box(
		UIHud.COL_PARCHMENT_ELEV,
		UIHud.COL_BORDER_CHAMPAGNE,
		1, 9, 14.0, 7.0
	)
	hud._sb_r43_choice_focus = UIHud._make_flat_box(
		Color(0.996, 0.957, 0.847, 0.98),
		UIHud.COL_BORDER_GOLD,
		2, 9, 14.0, 7.0
	)
	hud._sb_r43_choice_focus.shadow_color = Color(0.847, 0.678, 0.353, 0.20)
	hud._sb_r43_choice_focus.shadow_size = 4
	hud._sb_r43_choice_hover = UIHud._make_flat_box(
		UIHud.COL_CELADON_FILL,
		UIHud.COL_CELADON_BORDER,
		2, 9, 14.0, 7.0
	)


func build_dialogue_and_prompt() -> void:
	if hud == null or hud._root == null:
		return
	init_r40_styles()

	# Bottom-center Dialogue Wrap
	hud._dlg_wrap = Control.new()
	hud._dlg_wrap.name = "BottomDialogueWrap"
	hud._dlg_wrap.visible = false
	hud._dlg_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._root.add_child(hud._dlg_wrap)

	hud._dlg_card = PanelContainer.new()
	hud._dlg_card.name = "DialogueParchmentCard"
	hud._dlg_card.clip_contents = true
	hud._dlg_card.mouse_filter = Control.MOUSE_FILTER_STOP
	hud._dlg_card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hud._dlg_card.add_theme_stylebox_override("panel", hud._sb_r40_dlg_card)
	hud._dlg_card.gui_input.connect(on_hitbox_gui_input)
	hud._dlg_wrap.add_child(hud._dlg_card)

	hud._dlg_body_vbox = VBoxContainer.new()
	hud._dlg_body_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._dlg_card.add_child(hud._dlg_body_vbox)

	hud._dlg_body_lbl = Label.new()
	hud._dlg_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hud._dlg_body_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud._dlg_body_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._dlg_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hud._dlg_body_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._dlg_body_vbox.add_child(hud._dlg_body_lbl)

	hud._dlg_choices_vbox = VBoxContainer.new()
	hud._dlg_choices_vbox.name = "R43DialogueChoicesVBox"
	hud._dlg_choices_vbox.visible = false
	hud._dlg_choices_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	hud._dlg_choices_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud._dlg_choices_vbox.add_theme_constant_override("separation", 6)
	hud._dlg_body_vbox.add_child(hud._dlg_choices_vbox)

	hud._dlg_footer_hbox = HBoxContainer.new()
	hud._dlg_footer_hbox.name = "R40DialogueFooterBar"
	hud._dlg_footer_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._dlg_footer_hbox.add_theme_constant_override("separation", 10)
	hud._dlg_body_vbox.add_child(hud._dlg_footer_hbox)

	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._dlg_footer_hbox.add_child(spacer)

	hud._dlg_continue_pill = PanelContainer.new()
	hud._dlg_continue_pill.name = "R40DialogueContinuePill"
	hud._dlg_continue_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._dlg_continue_pill.add_theme_stylebox_override("panel", hud._sb_r40_dlg_continue_pill)
	hud._dlg_footer_hbox.add_child(hud._dlg_continue_pill)

	hud._dlg_hint_lbl = Label.new()
	hud._dlg_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud._dlg_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._dlg_hint_lbl.visible = false
	hud._dlg_continue_pill.add_child(hud._dlg_hint_lbl)

	hud._dlg_esc_pill = PanelContainer.new()
	hud._dlg_esc_pill.name = "R40DialogueEscPill"
	hud._dlg_esc_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._dlg_esc_pill.add_theme_stylebox_override("panel", hud._sb_r40_dlg_esc_pill)
	hud._dlg_footer_hbox.add_child(hud._dlg_esc_pill)

	hud._dlg_esc_lbl = Label.new()
	hud._dlg_esc_lbl.text = "[Esc] 关闭"
	hud._dlg_esc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud._dlg_esc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._dlg_esc_pill.add_child(hud._dlg_esc_lbl)

	# Portrait frame on the left (circular gold-rimmed medallion)
	hud._dlg_portrait_frame = PanelContainer.new()
	hud._dlg_portrait_frame.name = "DialoguePortraitFrame"
	hud._dlg_portrait_frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	hud._dlg_portrait_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	hud._dlg_portrait_frame.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hud._dlg_portrait_frame.add_theme_stylebox_override("panel", hud._sb_r40_dlg_portrait)
	hud._dlg_portrait_frame.gui_input.connect(on_hitbox_gui_input)
	hud._dlg_wrap.add_child(hud._dlg_portrait_frame)

	hud._dlg_portrait_clip = Control.new()
	hud._dlg_portrait_clip.clip_contents = true
	hud._dlg_portrait_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._dlg_portrait_frame.add_child(hud._dlg_portrait_clip)

	hud._dlg_portrait_rect = TextureRect.new()
	hud._dlg_portrait_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud._dlg_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hud._dlg_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hud._dlg_portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._dlg_portrait_clip.add_child(hud._dlg_portrait_rect)

	hud._dlg_emblem_wrap = CenterContainer.new()
	hud._dlg_emblem_wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud._dlg_emblem_wrap.visible = false
	hud._dlg_emblem_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._dlg_portrait_clip.add_child(hud._dlg_emblem_wrap)

	hud._dlg_emblem_vbox = VBoxContainer.new()
	hud._dlg_emblem_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hud._dlg_emblem_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._dlg_emblem_wrap.add_child(hud._dlg_emblem_vbox)

	hud._dlg_emblem_icon = TextureRect.new()
	if hud._theme != null:
		hud._dlg_emblem_icon.texture = hud._theme.get_icon("ui_windbell")
	hud._dlg_emblem_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hud._dlg_emblem_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hud._dlg_emblem_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hud._dlg_emblem_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._dlg_emblem_vbox.add_child(hud._dlg_emblem_icon)

	hud._dlg_emblem_lbl = Label.new()
	hud._dlg_emblem_lbl.text = "居民"
	hud._dlg_emblem_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud._dlg_emblem_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._dlg_emblem_vbox.add_child(hud._dlg_emblem_lbl)

	var ring_ov: Panel = hud._dlg_wrap.get_node_or_null("DialoguePortraitGoldRing") as Panel
	if ring_ov == null:
		ring_ov = Panel.new()
		ring_ov.name = "DialoguePortraitGoldRing"
		ring_ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sb_ring: StyleBoxFlat = UIHud._make_flat_box(Color(0.0, 0.0, 0.0, 0.0), UIHud.COL_BORDER_GOLD, 3, 120, 0.0, 0.0)
		ring_ov.add_theme_stylebox_override("panel", sb_ring)
		hud._dlg_wrap.add_child(ring_ov)
		hud._dlg_wrap.move_child(ring_ov, hud._dlg_portrait_frame.get_index() + 1)

	# Straddling speaker nameplate
	hud._dlg_nameplate = PanelContainer.new()
	hud._dlg_nameplate.name = "DialogueNameplate"
	hud._dlg_nameplate.mouse_filter = Control.MOUSE_FILTER_STOP
	hud._dlg_nameplate.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hud._dlg_nameplate.add_theme_stylebox_override("panel", hud._sb_r40_dlg_nameplate)
	hud._dlg_nameplate.gui_input.connect(on_hitbox_gui_input)
	hud._dlg_wrap.add_child(hud._dlg_nameplate)

	hud._dlg_name_lbl = Label.new()
	hud._dlg_name_lbl.text = "镇长 莫里斯"
	hud._dlg_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud._dlg_name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud._dlg_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._dlg_nameplate.add_child(hud._dlg_name_lbl)

	# Full-box single-handler click catcher overlay
	hud._dlg_click_catcher = Control.new()
	hud._dlg_click_catcher.name = "R40DialogueFullClickCatcher"
	hud._dlg_click_catcher.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hud._dlg_click_catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	hud._dlg_click_catcher.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hud._dlg_click_catcher.visible = false
	hud._dlg_click_catcher.gui_input.connect(on_hitbox_gui_input)
	hud._dlg_wrap.add_child(hud._dlg_click_catcher)

	# Lower-center Interaction Prompt Pill
	hud._prompt_panel = PanelContainer.new()
	hud._prompt_panel.name = "InteractionPromptPill"
	hud._prompt_panel.visible = false
	hud._prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._prompt_panel.add_theme_stylebox_override("panel", hud._sb_r40_prompt)
	hud._root.add_child(hud._prompt_panel)

	hud._prompt_lbl = Label.new()
	hud._prompt_lbl.text = "[E] 对话 / 调查"
	hud._prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud._prompt_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud._prompt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._prompt_panel.add_child(hud._prompt_lbl)


func apply_bright_restyle() -> void:
	init_r40_styles()
	_sync_dialogue_card_atmosphere_tone()
	if hud._vignette_rect != null:
		hud._vignette_rect.set_anchors_preset(Control.PRESET_TOP_LEFT)
	if hud._minimap_bezel != null and hud._sky_gold_bezel_tex != null:
		hud._minimap_bezel.texture = hud._sky_gold_bezel_tex
	if hud._dlg_card != null:
		hud._dlg_card.add_theme_stylebox_override("panel", hud._sb_r40_dlg_card)
	if hud._dlg_portrait_frame != null:
		hud._dlg_portrait_frame.add_theme_stylebox_override("panel", hud._sb_r40_dlg_portrait)
	if hud._dlg_nameplate != null:
		hud._dlg_nameplate.add_theme_stylebox_override("panel", hud._sb_r40_dlg_nameplate)
	if hud._dlg_emblem_icon != null and hud._theme != null:
		hud._dlg_emblem_icon.texture = hud._theme.get_icon("ui_windbell")
	if hud._prompt_panel != null:
		hud._prompt_panel.add_theme_stylebox_override("panel", hud._sb_r40_prompt)
	if hud._r32_toast_panel != null:
		hud._r32_toast_panel.add_theme_stylebox_override("panel", hud._sb_r40_toast)
	if hud._help_expanded_panel != null:
		hud._help_expanded_panel.add_theme_stylebox_override("panel", hud._sb_r40_help)
	if hud._help_header_btn != null:
		hud._style_btn_bright(hud._help_header_btn, true)
	if hud._elev_panel != null and hud._sb_menu_card_bright != null:
		hud._elev_panel.add_theme_stylebox_override("panel", hud._sb_menu_card_bright)


func _resolve_hud_atmosphere() -> String:
	if hud == null:
		return "day"
	if hud._story_ctrl_ref != null and is_instance_valid(hud._story_ctrl_ref) and hud._story_ctrl_ref.has_method("get_story_diagnostics"):
		var diag_v: Variant = hud._story_ctrl_ref.call("get_story_diagnostics")
		if diag_v is Dictionary:
			var a_str: String = String((diag_v as Dictionary).get("atmosphere", "")).strip_edges().to_lower()
			if not a_str.is_empty():
				return a_str
	for rpg_cand: Variant in [hud._rpg_state, hud._r35_rpg_state]:
		if rpg_cand != null and rpg_cand is Object and (rpg_cand as Object).has_method("get_ch1_atmosphere_override"):
			var s_str: String = String((rpg_cand as Object).call("get_ch1_atmosphere_override")).strip_edges().to_lower()
			if not s_str.is_empty():
				return s_str
	return "day"


func _sync_dialogue_card_atmosphere_tone() -> void:
	if hud == null or hud._sb_r40_dlg_card == null:
		return
	var atmo: String = _resolve_hud_atmosphere()
	var is_night_or_dawn: bool = (atmo == "warm_night" or atmo == "dawn_mist")
	if is_night_or_dawn:
		hud._sb_r40_dlg_card.bg_color = Color(0.958, 0.928, 0.864, 0.96)
		hud._sb_r40_dlg_card.border_color = Color(0.847, 0.640, 0.290, 0.96)
		hud._sb_r40_dlg_card.shadow_color = Color(0.06, 0.04, 0.02, 0.42)
		hud._sb_r40_dlg_card.shadow_size = 14
		if hud._sb_r40_dlg_nameplate != null:
			hud._sb_r40_dlg_nameplate.bg_color = Color(0.968, 0.892, 0.715, 0.98)
			hud._sb_r40_dlg_nameplate.border_color = Color(0.860, 0.650, 0.300, 1.0)
	else:
		hud._sb_r40_dlg_card.bg_color = UIHud.COL_PARCHMENT_ELEV
		hud._sb_r40_dlg_card.border_color = UIHud.COL_BORDER_CHAMPAGNE
		hud._sb_r40_dlg_card.shadow_color = Color(0.22, 0.16, 0.10, 0.18)
		hud._sb_r40_dlg_card.shadow_size = 10
		if hud._sb_r40_dlg_nameplate != null:
			hud._sb_r40_dlg_nameplate.bg_color = Color(0.988, 0.933, 0.788, 0.98)
			hud._sb_r40_dlg_nameplate.border_color = UIHud.COL_BORDER_GOLD


func _normalize_portrait_alias(portrait_id: String) -> String:
	var pid: String = portrait_id.strip_edges().to_lower()
	if pid == "church_inspector":
		return "inspector"
	return pid


func resolve_portrait_texture(portrait_id: String, expr_idx: int) -> Texture2D:
	var pid: String = _normalize_portrait_alias(portrait_id)
	if pid.is_empty() or pid == "narrator":
		return null
	var candidate_dirs: Array[String] = [PORTRAIT_DIR]
	if R43_EXTENDED_PORTRAIT_IDS.has(pid):
		candidate_dirs = [R43_PORTRAIT_DIR, PORTRAIT_DIR]
	var candidates: Array[String] = [
		"%s_%d.png" % [pid, expr_idx],
		"%s_0.png" % pid,
	]
	for dir_p: String in candidate_dirs:
		for cname: String in candidates:
			var cache_key: String = dir_p + cname
			if hud._portrait_cache.has(cache_key):
				return hud._portrait_cache[cache_key] as Texture2D
			var res_p: String = dir_p + cname
			var tex: Texture2D = null
			if FileAccess.file_exists(res_p + ".import") and ResourceLoader.exists(res_p):
				tex = ResourceLoader.load(res_p) as Texture2D
			if tex == null:
				var abs_p: String = ProjectSettings.globalize_path(res_p)
				if FileAccess.file_exists(abs_p):
					var img: Image = Image.load_from_file(abs_p)
					if img != null and not img.is_empty():
						tex = ImageTexture.create_from_image(img)
			if tex == null and ResourceLoader.exists(res_p):
				tex = ResourceLoader.load(res_p) as Texture2D
			if tex != null:
				hud._portrait_cache[cache_key] = tex
				return tex
	return null


func resolve_r40_portrait_cached(portrait_id: String, expr_idx: int) -> Texture2D:
	var pid_norm: String = _normalize_portrait_alias(portrait_id)
	var expr_clamped: int = maxi(0, expr_idx)
	var key: String = "%s:%d" % [pid_norm, expr_clamped]
	if hud._r40_portrait_tex_cache.has(key):
		return hud._r40_portrait_tex_cache[key] as Texture2D

	if hud._theme == null:
		hud._ensure_theme()

	var tex: Texture2D = null
	var use_theme_variant: bool = hud._theme != null and (
		UITheme.is_r38_hero_portrait(pid_norm) or R43_EXTENDED_PORTRAIT_IDS.has(pid_norm)
	)
	if use_theme_variant:
		tex = hud._theme.resolve_portrait_variant(pid_norm, expr_clamped)
	if tex == null:
		tex = resolve_portrait_texture(pid_norm, expr_clamped)

	hud._r40_portrait_tex_cache[key] = tex
	return tex


func show_interact_prompt(label_text: String) -> void:
	if hud._in_combat_hud or hud._cinema_mode_active:
		hide_interact_prompt()
		return
	if hud._prompt_lbl == null or hud._prompt_panel == null:
		return
	var clean: String = label_text.strip_edges()
	if clean.is_empty():
		hide_interact_prompt()
		return
	if hud._prompt_open and hud._prompt_lbl.text == clean:
		return
	hud._prompt_lbl.text = clean
	hud._prompt_open = true
	hud._sync_component_visibility()
	layout_prompt_position()


func hide_interact_prompt() -> void:
	if not hud._prompt_open:
		return
	hud._prompt_open = false
	hud._sync_component_visibility()


func show_dialogue(
	speaker_name: String,
	portrait_id: String,
	expr_idx: int,
	text: String,
	page_hint: String = ""
) -> void:
	if hud._dlg_wrap == null:
		return
	init_r40_styles()
	_sync_dialogue_card_atmosphere_tone()
	_clear_choice_state_only()
	var was_open: bool = hud._dlg_open
	hud._resident_hide_timer = 0.0
	hud._dlg_open = true
	hud._dlg_opened_frame = Engine.get_process_frames()
	if not was_open:
		hud._r40_last_dlg_advance_ms = -1

	var clean_name: String = speaker_name.strip_edges()
	if clean_name.is_empty():
		clean_name = "晨风镇居民"
	hud._dlg_name_lbl.text = clean_name
	hud._dlg_body_lbl.text = text

	var formatted_hint: String = page_hint.strip_edges()
	if formatted_hint.is_empty():
		formatted_hint = "[点击 / E / 空格] 继续"
	elif formatted_hint.begins_with("点击或按 [E / 空格] "):
		formatted_hint = "[点击 / E / 空格] " + formatted_hint.substr("点击或按 [E / 空格] ".length())
	elif formatted_hint.begins_with("按 [E / 空格] "):
		formatted_hint = "[点击 / E / 空格] " + formatted_hint.substr("按 [E / 空格] ".length())
	elif not formatted_hint.contains("点击"):
		formatted_hint = "[点击 / E / 空格] " + formatted_hint

	hud._dlg_hint_lbl.text = formatted_hint
	hud._dlg_hint_lbl.visible = true
	if hud._dlg_footer_hbox != null:
		hud._dlg_footer_hbox.visible = true
	if hud._dlg_continue_pill != null:
		hud._dlg_continue_pill.visible = true
	if hud._dlg_esc_pill != null:
		hud._dlg_esc_pill.visible = true

	var effective_pid: String = portrait_id
	var is_plaque_speaker: bool = clean_name.contains("碑") or clean_name.contains("铭牌") or clean_name.contains("告示") or clean_name.contains("镇志")
	if is_plaque_speaker:
		effective_pid = "chronicle" if (clean_name.contains("镇志") or clean_name.contains("手记")) else "monument"

	var ptex: Texture2D = null if is_plaque_speaker else resolve_r40_portrait_cached(effective_pid, expr_idx)
	if ptex != null:
		hud._dlg_portrait_rect.texture = ptex
		hud._dlg_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		hud._dlg_portrait_rect.visible = true
		hud._dlg_emblem_wrap.visible = false
	else:
		hud._dlg_portrait_rect.visible = false
		hud._dlg_emblem_wrap.visible = true
		var badge: String = str(RESIDENT_BADGES.get(effective_pid, "铭碑" if is_plaque_speaker else "居民"))
		hud._dlg_emblem_lbl.text = badge

	hud._sync_component_visibility()
	layout_dialogue_and_prompt()


func hide_dialogue() -> void:
	hud._r40_last_dlg_advance_ms = -1
	_clear_choice_state_only()
	hud._dlg_open = false
	hud._resident_hide_timer = 0.0
	hud._resident_pages.clear()
	hud._resident_page_idx = 0
	hud._sync_component_visibility()
	layout_prompt_position()


func _clear_choice_state_only() -> void:
	hud._dlg_choice_open = false
	hud._dlg_choice_focus_idx = 0
	hud._dlg_choice_items.clear()
	hud._dlg_choice_callback = Callable()
	hud._dlg_choice_btns.clear()
	if hud._dlg_choices_vbox != null:
		hud._dlg_choices_vbox.visible = false
		for ch: Node in hud._dlg_choices_vbox.get_children():
			hud._dlg_choices_vbox.remove_child(ch)
			ch.queue_free()


func _extract_choice_label(choice_entry: Variant, idx: int) -> String:
	if choice_entry is Dictionary:
		var d: Dictionary = choice_entry as Dictionary
		var lbl: String = str(d.get("label", d.get("text", d.get("title", "")))).strip_edges()
		if not lbl.is_empty():
			return lbl
	elif choice_entry is String:
		var s: String = str(choice_entry).strip_edges()
		if not s.is_empty():
			return s
	return "选项 %d" % (idx + 1)


func _refresh_choice_button_styles() -> void:
	var n: int = hud._dlg_choice_btns.size()
	if n <= 0:
		return
	hud._dlg_choice_focus_idx = clampi(hud._dlg_choice_focus_idx, 0, n - 1)
	for i: int in range(n):
		var btn: Button = hud._dlg_choice_btns[i]
		if btn == null or not is_instance_valid(btn):
			continue
		var is_sel: bool = (i == hud._dlg_choice_focus_idx)
		var base_lbl: String = _extract_choice_label(hud._dlg_choice_items[i] if i < hud._dlg_choice_items.size() else "", i)
		btn.text = ("▶ [%d] %s" % [i + 1, base_lbl]) if is_sel else ("  [%d] %s" % [i + 1, base_lbl])
		btn.add_theme_stylebox_override("normal", hud._sb_r43_choice_focus if is_sel else hud._sb_r43_choice_idle)
		btn.add_theme_stylebox_override("hover", hud._sb_r43_choice_hover)
		btn.add_theme_stylebox_override("pressed", hud._sb_r43_choice_focus)
		btn.add_theme_stylebox_override("focus", hud._sb_r43_choice_focus)
		var col: Color = UIHud.COL_INK_WALNUT if is_sel else UIHud.COL_INK_WALNUT_MUTED
		btn.add_theme_color_override("font_color", col)
		btn.add_theme_color_override("font_hover_color", UIHud.COL_CELADON_INK)
		btn.add_theme_color_override("font_pressed_color", UIHud.COL_INK_WALNUT)


func _select_choice_index(idx: int) -> void:
	if not is_choice_menu_open():
		return
	if idx < 0 or idx >= hud._dlg_choice_items.size():
		return
	var cb: Callable = hud._dlg_choice_callback
	_clear_choice_state_only()
	hud._sync_component_visibility()
	layout_dialogue_and_prompt()
	if cb.is_valid():
		cb.call(idx)


func show_dialogue_choices(
	prompt_text: String,
	speaker_name: String,
	portrait_id: String,
	expr_idx: int,
	choices: Array,
	on_selected: Callable
) -> void:
	if hud._dlg_wrap == null:
		return
	if choices.is_empty():
		show_dialogue(speaker_name, portrait_id, expr_idx, prompt_text)
		return
	init_r40_styles()
	show_dialogue(speaker_name, portrait_id, expr_idx, prompt_text, "按 [1-%d] 或点击选项" % mini(3, choices.size()))

	hud._dlg_choice_open = true
	hud._dlg_choice_focus_idx = 0
	hud._dlg_choice_items = choices.duplicate(true)
	hud._dlg_choice_callback = on_selected
	hud._dlg_opened_frame = Engine.get_process_frames()
	hud._dlg_choice_btns.clear()

	if hud._dlg_choices_vbox != null:
		for old_c: Node in hud._dlg_choices_vbox.get_children():
			hud._dlg_choices_vbox.remove_child(old_c)
			old_c.queue_free()
		for i: int in range(choices.size()):
			var btn: Button = Button.new()
			btn.name = "DialogueChoiceBtn_%d" % i
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.focus_mode = Control.FOCUS_NONE
			btn.mouse_filter = Control.MOUSE_FILTER_STOP
			btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var cap_i: int = i
			btn.pressed.connect(func() -> void: _select_choice_index(cap_i))
			btn.mouse_entered.connect(func() -> void:
				if is_choice_menu_open():
					hud._dlg_choice_focus_idx = cap_i
					_refresh_choice_button_styles()
			)
			hud._dlg_choices_vbox.add_child(btn)
			hud._dlg_choice_btns.append(btn)
		hud._dlg_choices_vbox.visible = true
		_refresh_choice_button_styles()

	if hud._dlg_continue_pill != null:
		hud._dlg_continue_pill.visible = true
	if hud._dlg_hint_lbl != null:
		hud._dlg_hint_lbl.text = "[1-%d / ↑↓+E / 点击] 选择回应" % choices.size()
		hud._dlg_hint_lbl.visible = true
	if hud._dlg_esc_pill != null:
		hud._dlg_esc_pill.visible = false

	hud._sync_component_visibility()
	layout_dialogue_and_prompt()


func hide_dialogue_choices() -> void:
	if not hud._dlg_choice_open and (hud._dlg_choices_vbox == null or not hud._dlg_choices_vbox.visible):
		return
	_clear_choice_state_only()
	if hud._dlg_esc_pill != null:
		hud._dlg_esc_pill.visible = true
	hud._sync_component_visibility()
	layout_dialogue_and_prompt()


func is_choice_menu_open() -> bool:
	return hud != null and hud._dlg_choice_open and hud._dlg_open


func handle_choice_key_input(physical_keycode: int) -> bool:
	if not is_choice_menu_open():
		return false
	var n: int = hud._dlg_choice_items.size()
	if n <= 0:
		return false
	if physical_keycode == KEY_1 or physical_keycode == KEY_KP_1:
		if n >= 1:
			_select_choice_index(0)
			return true
	elif physical_keycode == KEY_2 or physical_keycode == KEY_KP_2:
		if n >= 2:
			_select_choice_index(1)
			return true
	elif physical_keycode == KEY_3 or physical_keycode == KEY_KP_3:
		if n >= 3:
			_select_choice_index(2)
			return true
	elif physical_keycode == KEY_UP or physical_keycode == KEY_W:
		hud._dlg_choice_focus_idx = (hud._dlg_choice_focus_idx - 1 + n) % n
		_refresh_choice_button_styles()
		return true
	elif physical_keycode == KEY_DOWN or physical_keycode == KEY_S:
		hud._dlg_choice_focus_idx = (hud._dlg_choice_focus_idx + 1) % n
		_refresh_choice_button_styles()
		return true
	elif physical_keycode == KEY_E or physical_keycode == KEY_ENTER or physical_keycode == KEY_KP_ENTER or physical_keycode == KEY_SPACE:
		_select_choice_index(hud._dlg_choice_focus_idx)
		return true
	return false


func show_resident_dialogue(
	npc_id: String,
	speaker_name: String,
	text: String,
	auto_hide_sec: float = 3.2
) -> void:
	hud._resident_pages.clear()
	hud._resident_page_idx = 0
	show_dialogue(speaker_name, npc_id, 0, text, "按 [E / 空格] 关闭" if auto_hide_sec <= 0.0 else "")
	hud._resident_hide_timer = maxf(0.0, auto_hide_sec)


func show_resident_dialogue_pages(
	npc_id: String,
	speaker_name: String,
	pages: Array,
	auto_hide_sec: float = 0.0
) -> void:
	hud._resident_pages.clear()
	for p: Variant in pages:
		var s: String = str(p).strip_edges()
		if not s.is_empty():
			hud._resident_pages.append(s)
	if hud._resident_pages.is_empty():
		return
	hud._resident_page_idx = 0
	hud._resident_page_npc_id = npc_id
	hud._resident_page_name = speaker_name
	var hint: String = "按 [E / 空格] 继续" if hud._resident_pages.size() > 1 else ("按 [E / 空格] 关闭" if auto_hide_sec <= 0.0 else "")
	show_dialogue(speaker_name, npc_id, 0, hud._resident_pages[0], hint)
	hud._resident_hide_timer = maxf(0.0, auto_hide_sec) if hud._resident_pages.size() <= 1 else 0.0


func advance_resident_dialogue() -> void:
	if hud._resident_page_idx + 1 < hud._resident_pages.size():
		hud._resident_page_idx += 1
		var is_last: bool = (hud._resident_page_idx + 1 >= hud._resident_pages.size())
		var hint: String = "按 [E / 空格] 关闭" if is_last else "按 [E / 空格] 继续"
		show_dialogue(hud._resident_page_name, hud._resident_page_npc_id, 0, hud._resident_pages[hud._resident_page_idx], hint)
	else:
		hide_dialogue()


func layout_dialogue_and_prompt() -> void:
	if hud._dlg_wrap == null:
		return
	init_r40_styles()
	var vp: Vector2 = hud._get_viewport_size_safe()
	var s: float = hud._scale_factor(vp)
	var margin: float = roundf(22.0 * s)

	var dlg_w: float = clampf(roundf(930.0 * s), minf(760.0 * s, vp.x - 48.0 * s), minf(1140.0, vp.x - 48.0 * s))
	var port_sz: float = roundf(158.0 * s)
	var card_h: float = roundf(158.0 * s)
	var nameplate_h: float = roundf(40.0 * s)
	var nameplate_rise: float = roundf(18.0 * s)
	var wrap_h: float = maxf(port_sz, card_h + nameplate_rise)

	var card_x: float = port_sz - 22.0 * s
	var card_w: float = dlg_w - card_x
	var pad_l: float = 42.0 * s
	var pad_r: float = 28.0 * s
	var pad_t: float = 30.0 * s
	var pad_b: float = 18.0 * s
	var text_w: float = maxf(240.0, card_w - pad_l - pad_r)

	if hud._dlg_body_lbl != null:
		hud._style_label(hud._dlg_body_lbl, hud._font_body, roundi(22.0 * s), UIHud.COL_INK_WALNUT, false)
		hud._dlg_body_lbl.add_theme_constant_override("line_spacing", roundi(9.0 * s))
		hud._dlg_body_lbl.custom_minimum_size = Vector2(text_w, 0.0)
	if hud._dlg_choices_vbox != null:
		hud._dlg_choices_vbox.custom_minimum_size = Vector2(text_w, 0.0)
		hud._dlg_choices_vbox.add_theme_constant_override("separation", roundi(6.0 * s))
		for btn: Button in hud._dlg_choice_btns:
			if btn != null and is_instance_valid(btn):
				if hud._font_ui != null:
					btn.add_theme_font_override("font", hud._font_ui)
				btn.add_theme_font_size_override("font_size", roundi(17.5 * s))
				btn.custom_minimum_size = Vector2(text_w, roundf(36.0 * s))
	if hud._dlg_hint_lbl != null:
		hud._style_label(hud._dlg_hint_lbl, hud._font_ui, roundi(14.5 * s), UIHud.COL_CELADON_INK, false)
	if hud._dlg_esc_lbl != null:
		hud._style_label(hud._dlg_esc_lbl, hud._font_ui, roundi(14.5 * s), UIHud.COL_INK_WALNUT_MUTED, false)

	if hud._dlg_card != null and hud._sb_r40_dlg_card != null:
		hud._sb_r40_dlg_card.content_margin_left = pad_l
		hud._sb_r40_dlg_card.content_margin_right = pad_r
		hud._sb_r40_dlg_card.content_margin_top = pad_t
		hud._sb_r40_dlg_card.content_margin_bottom = pad_b
		hud._dlg_card.custom_minimum_size = Vector2(card_w, card_h)
		hud._dlg_card.reset_size()
		var card_min: Vector2 = hud._dlg_card.get_combined_minimum_size()
		var actual_card_h: float = maxf(card_h, card_min.y)
		wrap_h = maxf(port_sz, actual_card_h + nameplate_rise)
		hud._dlg_card.size = Vector2(card_w, actual_card_h)
		hud._dlg_card.position = Vector2(card_x, wrap_h - actual_card_h)

	hud._dlg_wrap.size = Vector2(dlg_w, wrap_h)
	hud._dlg_wrap.position = Vector2(roundf((vp.x - dlg_w) * 0.5), vp.y - wrap_h - margin)

	if hud._dlg_portrait_frame != null:
		if hud._sb_r40_dlg_portrait != null:
			hud._sb_r40_dlg_portrait.set_corner_radius_all(int(ceil(port_sz * 0.5)))
		hud._dlg_portrait_frame.size = Vector2(port_sz, port_sz)
		hud._dlg_portrait_frame.position = Vector2(0.0, wrap_h - port_sz)
		if hud._dlg_portrait_clip != null:
			hud._dlg_portrait_clip.custom_minimum_size = Vector2(port_sz, port_sz)
		if hud._dlg_emblem_icon != null:
			hud._dlg_emblem_icon.custom_minimum_size = Vector2(48.0 * s, 48.0 * s)
		if hud._dlg_emblem_lbl != null:
			hud._style_label(hud._dlg_emblem_lbl, hud._font_ui, roundi(17.5 * s), UIHud.COL_INK_WALNUT, false)
		var ring_ov: Panel = hud._dlg_wrap.get_node_or_null("DialoguePortraitGoldRing") as Panel
		if ring_ov != null:
			ring_ov.size = Vector2(port_sz, port_sz)
			ring_ov.position = hud._dlg_portrait_frame.position

	if hud._dlg_nameplate != null and hud._dlg_name_lbl != null:
		hud._style_label(hud._dlg_name_lbl, hud._font_ui, roundi(19.5 * s), UIHud.COL_INK_WALNUT, false)
		hud._dlg_nameplate.custom_minimum_size = Vector2(roundf(220.0 * s), nameplate_h)
		hud._dlg_nameplate.reset_size()
		var np_min: Vector2 = hud._dlg_nameplate.get_combined_minimum_size()
		hud._dlg_nameplate.size = Vector2(maxf(roundf(220.0 * s), np_min.x), maxf(nameplate_h, np_min.y))
		var np_x: float = port_sz + 14.0 * s
		var card_top: float = hud._dlg_card.position.y if hud._dlg_card != null else (wrap_h - card_h)
		var np_y: float = card_top - hud._dlg_nameplate.size.y * 0.48
		hud._dlg_nameplate.position = Vector2(np_x, np_y)

	if hud._dlg_click_catcher != null:
		hud._dlg_click_catcher.position = Vector2.ZERO
		hud._dlg_click_catcher.size = hud._dlg_wrap.size
		hud._dlg_wrap.move_child(hud._dlg_click_catcher, hud._dlg_wrap.get_child_count() - 1)

	layout_prompt_position()


func layout_prompt_position() -> void:
	if hud._prompt_panel == null or hud._prompt_lbl == null:
		return
	var vp: Vector2 = hud._get_viewport_size_safe()
	var s: float = hud._scale_factor(vp)
	hud._style_label(hud._prompt_lbl, hud._font_ui, roundi(18.5 * s), UIHud.COL_INK_WALNUT, false)
	hud._prompt_panel.custom_minimum_size = Vector2(roundf(236.0 * s), roundf(46.0 * s))
	hud._prompt_panel.reset_size()
	var pr_min: Vector2 = hud._prompt_panel.get_combined_minimum_size()
	hud._prompt_panel.size = Vector2(maxf(roundf(236.0 * s), pr_min.x), maxf(roundf(46.0 * s), pr_min.y))

	var bottom_y: float = vp.y - roundf(112.0 * s)
	if (hud._dlg_open or hud._showcase_preview) and hud._dlg_wrap != null:
		bottom_y = hud._dlg_wrap.position.y - hud._prompt_panel.size.y - roundf(28.0 * s)
	hud._prompt_panel.position = Vector2((vp.x - hud._prompt_panel.size.x) * 0.5, bottom_y)


func on_hitbox_gui_input(ev: InputEvent) -> void:
	if hud == null or not hud._dlg_open:
		return
	if ev is InputEventMouseButton:
		var mb: InputEventMouseButton = ev as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			trigger_advance_from_click()
			var vp: Viewport = hud.get_viewport()
			if vp != null:
				vp.set_input_as_handled()


func trigger_advance_from_click() -> void:
	if not hud._dlg_open:
		return
	if is_choice_menu_open():
		return
	if Engine.get_process_frames() == hud._dlg_opened_frame:
		return
	var now_ms: int = Time.get_ticks_msec()
	if hud._r40_last_dlg_advance_ms >= 0 and now_ms - hud._r40_last_dlg_advance_ms < DLG_CLICK_DEBOUNCE_MS:
		return
	hud._r40_last_dlg_advance_ms = now_ms

	var story_active: bool = (
		hud._story_ctrl_ref != null
		and is_instance_valid(hud._story_ctrl_ref)
		and hud._story_ctrl_ref.has_method("is_story_dialogue_active")
		and bool(hud._story_ctrl_ref.call("is_story_dialogue_active"))
	) or bool(hud.get_meta("ch1_story_active", false))
	if story_active:
		if hud._story_ctrl_ref != null and is_instance_valid(hud._story_ctrl_ref) and hud._story_ctrl_ref.has_method("advance"):
			hud._story_ctrl_ref.call("advance")
		else:
			hud.dialogue_advance_requested.emit()
		return

	var mgr_seq_v: Variant = hud._interaction_mgr_ref.get("_seq_active") if (hud._interaction_mgr_ref != null and is_instance_valid(hud._interaction_mgr_ref)) else false
	var mgr_seq_active: bool = (mgr_seq_v is bool and (mgr_seq_v as bool))
	if mgr_seq_active:
		if hud._interaction_mgr_ref.has_method("request_advance_from_input"):
			hud._interaction_mgr_ref.call("request_advance_from_input", "click")
		else:
			hud.dialogue_advance_requested.emit()
		return

	var runner_active: bool = (
		hud._dialogue_runner_ref != null
		and is_instance_valid(hud._dialogue_runner_ref)
		and hud._dialogue_runner_ref.has_method("is_active")
		and bool(hud._dialogue_runner_ref.call("is_active"))
	)
	if runner_active:
		hud.dialogue_advance_requested.emit()
	else:
		advance_resident_dialogue()


func bind_dialogue_runner(runner: Node) -> void:
	if hud._dialogue_runner_ref == runner:
		return
	if hud._dialogue_runner_ref != null and is_instance_valid(hud._dialogue_runner_ref):
		if hud._dialogue_runner_ref.has_signal("node_displayed") and hud._dialogue_runner_ref.is_connected("node_displayed", Callable(hud, "_on_runner_node_displayed")):
			hud._dialogue_runner_ref.disconnect("node_displayed", Callable(hud, "_on_runner_node_displayed"))
		for sig_name: String in ["scene_completed", "paused_at_stop_node", "battle_triggered"]:
			if hud._dialogue_runner_ref.has_signal(sig_name) and hud._dialogue_runner_ref.is_connected(sig_name, Callable(hud, "_on_runner_ended")):
				hud._dialogue_runner_ref.disconnect(sig_name, Callable(hud, "_on_runner_ended"))
	hud._dialogue_runner_ref = runner
	if runner != null and is_instance_valid(runner):
		if runner.has_signal("node_displayed") and not runner.is_connected("node_displayed", Callable(hud, "_on_runner_node_displayed")):
			runner.connect("node_displayed", Callable(hud, "_on_runner_node_displayed"))
		for sig_name: String in ["scene_completed", "paused_at_stop_node", "battle_triggered"]:
			if runner.has_signal(sig_name) and not runner.is_connected(sig_name, Callable(hud, "_on_runner_ended")):
				runner.connect(sig_name, Callable(hud, "_on_runner_ended"))


func on_runner_node_displayed(_scene_id: String, nd: Dictionary) -> void:
	if hud._dialogue_runner_ref != null and is_instance_valid(hud._dialogue_runner_ref):
		var bb: Control = hud._dialogue_runner_ref.get("_bottom_bar") as Control
		if bb != null:
			bb.visible = false
		var sp: Control = hud._dialogue_runner_ref.get("_stage_panel") as Control
		if sp != null:
			sp.visible = false
		var sb_v: Variant = hud._dialogue_runner_ref.get("_speech_bubble")
		if sb_v is Control and is_instance_valid(sb_v):
			if (sb_v as Control).has_method("hide_bubble"):
				(sb_v as Control).call("hide_bubble")
			(sb_v as Control).visible = false
	var spk_id: String = str(nd.get("speaker_id", "narrator"))
	var spk_name: String = str(nd.get("speaker_name", ""))
	if spk_id == "morris" and not ("镇长" in spk_name):
		spk_name = "镇长 " + spk_name
	elif spk_id == "mia" and not ("坊主" in spk_name):
		spk_name = "面包坊主 " + spk_name
	var txt: String = str(nd.get("text", ""))
	var expr: int = int(nd.get("expr_idx", 0))
	var fb_expr: int = int(nd.get("fallback_expr_idx", -1))
	if resolve_r40_portrait_cached(spk_id, expr) == null and fb_expr >= 0:
		expr = fb_expr
	show_dialogue(spk_name, spk_id, expr, txt, "按 [E / 空格] 继续")
