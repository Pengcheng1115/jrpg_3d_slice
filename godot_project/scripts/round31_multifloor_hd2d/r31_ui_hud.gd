extends R30UIHud
class_name R31UIHud

## Round 31 Style A UI HUD (Warm Oak & Parchment Storybook) for Multi-Floor Buildings & Dual-Camera HD-2D.
## - Warm-sepia JRPG Door Transition Overlay on top CanvasLayer (layer = 50, mouse_filter = IGNORE):
##     fade_to_dark(sec), fade_to_clear(sec), set_fade_alpha_instant(a), play_fade_transition(...)
## - Sleek Camera Mode Pill (`set_camera_mode_badge`) + Space & Floor Indicator (`set_space_floor_badge`)
## - Clean Door Prompt helper (`set_door_prompt`)
## - Automatically hides circular exterior minimap inside isolated pockets (Y = -120.0) and restores on exit
## - Updated [H] Help overlay rows for [V], Q/R 45 deg orbit, RMB upward tilt, and [E] Door/Interact

const R31_CONTRACT_PATH: String = "res://data/round31/r31_city_contract.json"
const SEPIA_FADE_COLOR: Color = Color(0.082, 0.055, 0.036, 0.0)

const R31_HELP_ROWS := [
	["WASD", "移动角色（Shift 冲刺 · Space 跳）"],
	["[V]", "切换视角（俯视/自由可仰视）"],
	["Q/R", "视角旋转 45°（C 回正）"],
	["右键拖拽", "自由旋转与抬头仰视"],
	["滚轮", "缩放视野距离"],
	["[E]", "推门进出 / 对话交互"],
	["[B]", "行囊与装备"],
	["[T]", "开关边缘景深"],
	["1 - 9, 0", "十大景点与建筑传送"],
	["[H]", "展开 / 收起帮助"],
]

const R31_BADGES := {
	"fiona": "书记",
	"marta": "掌柜",
	"mia": "烘焙",
	"morris": "镇长",
	"hawk": "铁匠",
	"merchant": "药师",
	"bard": "诗人",
	"villager_f": "居民",
	"patron_a": "旅人",
	"patron_b": "食客",
	"owen": "水手",
	"clara": "圣堂",
	"guard_rain": "卫兵",
	"harold": "守望",
	"guild_clerk": "行会",
	"bell_artisan": "工坊",
	"manor_clerk": "书记",
	"alchemy_master": "药师",
	"arena_knight": "教头",
}

var _fade_layer: CanvasLayer = null
var _fade_rect: ColorRect = null
var _fade_tween: Tween = null

var _space_floor_panel: PanelContainer = null
var _space_floor_lbl: Label = null
var _cam_mode_panel: PanelContainer = null
var _cam_mode_lbl: Label = null
var _sb_cam_pill: StyleBoxFlat = null
var _sb_space_pill: StyleBoxFlat = null

var _cam_mode_name: String = "overhead"
var _cam_mode_label_zh: String = "HD-2D 长焦俯视角"
var _space_title_text: String = "室外"
var _floor_label_text: String = "+18m 中央风铃喷泉大广场"
var _has_explicit_space_floor: bool = false

var _in_isolated_pocket: bool = false
var _door_prompt_active: bool = false
var _door_prompt_text: String = ""


func _ready() -> void:
	super._ready()
	_refresh_r31_help_rows()
	if _space_floor_lbl != null and _space_floor_lbl.text.strip_edges().is_empty():
		_space_floor_lbl.text = "%s · %s" % [_space_title_text, _floor_label_text]
	if _cam_mode_lbl != null and _cam_mode_lbl.text.strip_edges().is_empty():
		_cam_mode_lbl.text = "视角 [V]：%s" % _cam_mode_label_zh
	_apply_layout()
	_sync_component_visibility()


func set_hud_visible(vis: bool) -> void:
	super.set_hud_visible(vis)
	if vis:
		_apply_layout()
	_sync_component_visibility()


func _build_ui() -> void:
	super._build_ui()

	# Warm-sepia JRPG Door Transition Overlay on top CanvasLayer (layer 50, mouse_filter IGNORE)
	_fade_layer = CanvasLayer.new()
	_fade_layer.name = "R31DoorFadeLayer"
	_fade_layer.layer = 50
	_fade_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	_fade_layer.visible = false
	add_child(_fade_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.name = "WarmSepiaDoorFadeRect"
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.color = SEPIA_FADE_COLOR
	_fade_layer.add_child(_fade_rect)

	_sb_space_pill = StyleBoxFlat.new()
	_sb_space_pill.bg_color = Color("#F5E7C8")
	_sb_space_pill.border_color = Color("#5E3E24")
	_sb_space_pill.set_border_width_all(2)
	_sb_space_pill.set_corner_radius_all(8)
	_sb_space_pill.shadow_color = Color(0.10, 0.06, 0.02, 0.38)
	_sb_space_pill.shadow_size = 3
	_sb_space_pill.shadow_offset = Vector2(0.0, 2.0)

	_sb_cam_pill = StyleBoxFlat.new()
	_sb_cam_pill.bg_color = Color("#3B2313")
	_sb_cam_pill.border_color = Color("#D9A84E")
	_sb_cam_pill.set_border_width_all(2)
	_sb_cam_pill.set_corner_radius_all(8)
	_sb_cam_pill.shadow_color = Color(0.08, 0.04, 0.02, 0.45)
	_sb_cam_pill.shadow_size = 3
	_sb_cam_pill.shadow_offset = Vector2(0.0, 2.0)

	# Space & Floor Indicator Pill
	_space_floor_panel = PanelContainer.new()
	_space_floor_panel.name = "SpaceFloorIndicatorPill"
	_space_floor_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_space_floor_panel.add_theme_stylebox_override("panel", _sb_space_pill)
	_root.add_child(_space_floor_panel)

	_space_floor_lbl = Label.new()
	_space_floor_lbl.text = "%s · %s" % [_space_title_text, _floor_label_text]
	_space_floor_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_space_floor_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_space_floor_panel.add_child(_space_floor_lbl)

	# Camera Mode Pill
	_cam_mode_panel = PanelContainer.new()
	_cam_mode_panel.name = "CameraModePill"
	_cam_mode_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cam_mode_panel.add_theme_stylebox_override("panel", _sb_cam_pill)
	_root.add_child(_cam_mode_panel)

	_cam_mode_lbl = Label.new()
	_cam_mode_lbl.text = "视角 [V]：%s" % _cam_mode_label_zh
	_cam_mode_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cam_mode_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cam_mode_panel.add_child(_cam_mode_lbl)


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
	for cand: String in [R31_CONTRACT_PATH, R30_CONTRACT_PATH]:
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

	var bldgs: Array = _spec.get("buildings", []) as Array
	for b_v: Variant in bldgs:
		if not (b_v is Dictionary):
			continue
		var bd: Dictionary = b_v as Dictionary
		var bid: String = str(bd.get("id", ""))
		var ca: Array = bd.get("center", [0.0, 0.0, 0.0]) as Array
		var sa: Array = bd.get("ext_size", bd.get("size", [18.0, 6.8, 14.0])) as Array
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


func _refresh_r31_help_rows() -> void:
	if _help_rows_vbox != null:
		while _help_row_pairs.size() < R31_HELP_ROWS.size():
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

	for i: int in range(R31_HELP_ROWS.size()):
		var pair: Dictionary = _help_row_pairs[i] as Dictionary
		var hbox: Control = pair.get("hbox", null) as Control
		if hbox != null:
			hbox.visible = true
		(pair["key_lbl"] as Label).text = str(R31_HELP_ROWS[i][0])
		(pair["desc_lbl"] as Label).text = str(R31_HELP_ROWS[i][1])

	for j: int in range(R31_HELP_ROWS.size(), _help_row_pairs.size()):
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

	# Keep help panel wide enough so R31's expanded descriptions stay crisp on one line
	if _help_expanded_panel != null:
		var help_w: float = roundf(436.0 * s)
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


func _layout_r31_pills(s: float, margin: float) -> void:
	if _sb_space_pill != null:
		_sb_space_pill.content_margin_left = 16.0 * s
		_sb_space_pill.content_margin_right = 16.0 * s
		_sb_space_pill.content_margin_top = 6.0 * s
		_sb_space_pill.content_margin_bottom = 6.0 * s
	if _sb_cam_pill != null:
		_sb_cam_pill.content_margin_left = 16.0 * s
		_sb_cam_pill.content_margin_right = 16.0 * s
		_sb_cam_pill.content_margin_top = 6.0 * s
		_sb_cam_pill.content_margin_bottom = 6.0 * s

	var banner_h: float = _banner_panel.size.y if (_banner_panel != null and _banner_panel.size.y > 10.0) else 84.0 * s
	var cur_y: float = _banner_target_pos.y + banner_h + 10.0 * s

	if _space_floor_panel != null and _space_floor_lbl != null:
		_style_label(_space_floor_lbl, _font_ui, roundi(18.5 * s), COL_INK_DARK, false)
		_space_floor_panel.custom_minimum_size = Vector2(roundf(280.0 * s), roundf(40.0 * s))
		_space_floor_panel.reset_size()
		var sf_min: Vector2 = _space_floor_panel.get_combined_minimum_size()
		_space_floor_panel.size = Vector2(maxf(roundf(280.0 * s), sf_min.x), maxf(roundf(40.0 * s), sf_min.y))
		_space_floor_panel.position = Vector2(margin + 2.0 * s, cur_y)
		cur_y += _space_floor_panel.size.y + 8.0 * s

	if _cam_mode_panel != null and _cam_mode_lbl != null:
		var is_free: bool = (_cam_mode_name == "free_3d")
		var mode_col: Color = Color("#FFE69A") if is_free else COL_CREAM_TEXT
		_style_label(_cam_mode_lbl, _font_ui, roundi(18.5 * s), mode_col, true)
		_cam_mode_panel.custom_minimum_size = Vector2(roundf(280.0 * s), roundf(40.0 * s))
		_cam_mode_panel.reset_size()
		var cm_min: Vector2 = _cam_mode_panel.get_combined_minimum_size()
		_cam_mode_panel.size = Vector2(maxf(roundf(280.0 * s), cm_min.x), maxf(roundf(40.0 * s), cm_min.y))
		_cam_mode_panel.position = Vector2(margin + 2.0 * s, cur_y)


# ---------------------------------------------------------------------------
# Door Fade Overlay API
# ---------------------------------------------------------------------------
func set_fade_alpha_instant(a: float) -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
		_fade_tween = null
	if _fade_rect == null or _fade_layer == null:
		return
	var clamped: float = clampf(a, 0.0, 1.0)
	_fade_rect.color = Color(SEPIA_FADE_COLOR.r, SEPIA_FADE_COLOR.g, SEPIA_FADE_COLOR.b, clamped)
	_fade_layer.visible = (clamped > 0.001)


func fade_to_dark(sec: float = 0.18) -> void:
	if _fade_rect == null or _fade_layer == null:
		return
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_layer.visible = true
	if sec <= 0.005 or not is_inside_tree():
		_fade_rect.color.a = 1.0
		return
	_fade_tween = create_tween()
	_fade_tween.tween_property(_fade_rect, "color:a", 1.0, sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await _fade_tween.finished


func fade_to_clear(sec: float = 0.22) -> void:
	if _fade_rect == null or _fade_layer == null:
		return
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	if sec <= 0.005 or not is_inside_tree():
		set_fade_alpha_instant(0.0)
		return
	_fade_layer.visible = true
	_fade_tween = create_tween()
	_fade_tween.tween_property(_fade_rect, "color:a", 0.0, sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await _fade_tween.finished
	_fade_layer.visible = false


func play_fade_transition(
	mid_callback: Callable,
	fade_out_sec: float = 0.18,
	hold_sec: float = 0.05,
	fade_in_sec: float = 0.22
) -> void:
	await fade_to_dark(fade_out_sec)
	if mid_callback.is_valid():
		mid_callback.call()
	if hold_sec > 0.0 and is_inside_tree():
		await get_tree().create_timer(hold_sec, true).timeout
	await fade_to_clear(fade_in_sec)


# ---------------------------------------------------------------------------
# Camera Mode Pill, Space & Floor Badge, Door Prompt & Minimap Hygiene
# ---------------------------------------------------------------------------
func set_camera_mode_badge(mode_name: String, label_zh: String) -> void:
	_cam_mode_name = mode_name.strip_edges().to_lower()
	if _cam_mode_name.is_empty():
		_cam_mode_name = "overhead"
	var clean_lbl: String = label_zh.strip_edges()
	if clean_lbl.is_empty():
		clean_lbl = "自由 3D（可仰视）" if _cam_mode_name == "free_3d" else "HD-2D 长焦俯视角"
	_cam_mode_label_zh = clean_lbl
	if _cam_mode_lbl != null:
		_cam_mode_lbl.text = "视角 [V]：%s" % _cam_mode_label_zh
		var vp: Vector2 = _get_viewport_size_safe()
		var s: float = _scale_factor(vp)
		_layout_r31_pills(s, roundf(24.0 * s))
	_sync_component_visibility()


func set_space_floor_badge(space_title: String, floor_label: String) -> void:
	_has_explicit_space_floor = true
	_space_title_text = space_title.strip_edges()
	_floor_label_text = floor_label.strip_edges()

	var text: String = ""
	if not _space_title_text.is_empty() and not _floor_label_text.is_empty():
		if _floor_label_text in _space_title_text:
			text = _space_title_text
		else:
			text = "%s · %s" % [_space_title_text, _floor_label_text]
	elif not _space_title_text.is_empty():
		text = _space_title_text
	else:
		text = _floor_label_text

	if _space_floor_lbl != null:
		_space_floor_lbl.text = text
	var vp: Vector2 = _get_viewport_size_safe()
	var s: float = _scale_factor(vp)
	_layout_r31_pills(s, roundf(24.0 * s))
	_sync_component_visibility()


func set_isolated_pocket_mode(is_inside: bool) -> void:
	_in_isolated_pocket = is_inside
	_in_interior = is_inside
	_sync_component_visibility()


func set_door_prompt(visible_flag: bool, text: String = "") -> void:
	_door_prompt_active = visible_flag
	_door_prompt_text = text.strip_edges()
	if _door_prompt_active and not _door_prompt_text.is_empty():
		if not _elev_open and not _dlg_open:
			show_interact_prompt(_door_prompt_text)
	else:
		var has_mgr_prompt: bool = false
		if _interaction_mgr_ref != null and is_instance_valid(_interaction_mgr_ref):
			var ap_v: Variant = _interaction_mgr_ref.get("_active_prompt")
			if ap_v is Dictionary and not (ap_v as Dictionary).is_empty():
				has_mgr_prompt = true
		if not has_mgr_prompt and not _showcase_preview:
			hide_interact_prompt()


func _sync_component_visibility() -> void:
	super._sync_component_visibility()
	var inside_pocket: bool = _in_isolated_pocket or _player_pos.y < -30.0
	if _minimap_wrap != null:
		_minimap_wrap.visible = _hud_visible and (not inside_pocket)
	if _space_floor_panel != null and _space_floor_lbl != null:
		_space_floor_panel.visible = _hud_visible and (not _space_floor_lbl.text.strip_edges().is_empty())
	if _cam_mode_panel != null:
		_cam_mode_panel.visible = _hud_visible


func update_player_pose(
	world_pos: Vector3,
	player_yaw_deg: float,
	cam_yaw_deg: float = 0.0,
	in_interior: bool = false
) -> void:
	super.update_player_pose(world_pos, player_yaw_deg, cam_yaw_deg, in_interior)
	var inside_pocket: bool = _in_isolated_pocket or in_interior or world_pos.y < -30.0
	if _minimap_wrap != null:
		var want_vis: bool = _hud_visible and (not inside_pocket)
		if _minimap_wrap.visible != want_vis:
			_minimap_wrap.visible = want_vis


func set_area_by_position(
	world_pos: Vector3,
	in_interior: bool = false,
	interior_title: String = "",
	floor_tag: String = ""
) -> void:
	var inside_pocket: bool = _in_isolated_pocket or in_interior or world_pos.y < -30.0
	if inside_pocket:
		_in_interior = true
		var title_use: String = interior_title.strip_edges()
		if title_use.is_empty():
			title_use = _space_title_text if (_space_title_text != "室外" and not _space_title_text.is_empty()) else _interior_title
		var floor_use: String = floor_tag.strip_edges()
		if floor_use.is_empty() and _space_title_text != "室外":
			floor_use = _floor_label_text
		_interior_title = title_use
		var ft: String = ""
		if not floor_use.is_empty() and not (floor_use in title_use):
			ft = " · " + floor_use
		var key: String = "r31_int_%s_%s" % [title_use, floor_use]
		var display: String = ("%s%s" % [title_use, ft]) if (title_use.begins_with("晨风") or title_use.is_empty()) else ("晨风王都 · %s%s" % [title_use, ft])
		if display.strip_edges().is_empty():
			display = "晨风王都 · 室内空间"
		if key != _current_area_key:
			var should_anim: bool = not _current_area_key.is_empty()
			_current_area_key = key
			show_area_banner(display, should_anim)
		if _minimap_wrap != null and _minimap_wrap.visible:
			_minimap_wrap.visible = false
		return

	super.set_area_by_position(world_pos, false, "", "")
	if not _has_explicit_space_floor:
		var tier_lbl: String = "+24m 顶冠圣堂与风车" if world_pos.y >= 21.5 else ("+18m 中央风铃喷泉大广场" if world_pos.y >= 13.0 else ("+9m 环山商业拱廊大道" if world_pos.y >= 4.2 else "0m 半月翡翠海湾商港"))
		if _space_floor_lbl != null:
			_space_title_text = "室外"
			_floor_label_text = tier_lbl
			var next_txt: String = "室外 · %s" % tier_lbl
			if _space_floor_lbl.text != next_txt:
				_space_floor_lbl.text = next_txt
				var vp: Vector2 = _get_viewport_size_safe()
				var s: float = _scale_factor(vp)
				_layout_r31_pills(s, roundf(24.0 * s))
				_sync_component_visibility()


func _poll_bound_town_refs(dt: float = 0.0) -> void:
	if _player_ctrl_ref != null and is_instance_valid(_player_ctrl_ref):
		if _player_ctrl_ref.has_method("get_camera_mode"):
			var cm: String = str(_player_ctrl_ref.call("get_camera_mode"))
			if cm != _cam_mode_name:
				var clbl: String = str(_player_ctrl_ref.call("get_camera_mode_label", cm)) if _player_ctrl_ref.has_method("get_camera_mode_label") else ""
				set_camera_mode_badge(cm, clbl)

		var pbody: Node3D = _player_ctrl_ref.get("player_body") as Node3D
		if pbody != null and is_instance_valid(pbody):
			var in_iso: bool = bool(_player_ctrl_ref.get("_in_isolated_hall")) or pbody.global_position.y < -30.0
			if in_iso != _in_isolated_pocket:
				set_isolated_pocket_mode(in_iso)
			var in_int: bool = in_iso
			var room_title: String = ""
			if in_iso:
				room_title = str(_player_ctrl_ref.get("_isolated_floor_label"))
				if room_title.is_empty():
					room_title = _space_title_text
			elif _player_ctrl_ref.has_method("get_seamless_interior_state"):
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

	if _links_builder_ref != null and is_instance_valid(_links_builder_ref) and _links_builder_ref.has_method("get_elevator_state"):
		var es: Dictionary = _links_builder_ref.call("get_elevator_state") as Dictionary
		if not es.is_empty():
			var cur_stop: int = int(es.get("current_stop", es.get("current_stop_idx", _elev_current_stop)))
			if cur_stop != _elev_current_stop:
				set_elevator_current_stop(cur_stop)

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


func show_dialogue(
	speaker_name: String,
	portrait_id: String,
	expr_idx: int,
	text: String,
	page_hint: String = ""
) -> void:
	super.show_dialogue(speaker_name, portrait_id, expr_idx, text, page_hint)
	if _dlg_emblem_wrap != null and _dlg_emblem_wrap.visible and R31_BADGES.has(portrait_id):
		_dlg_emblem_lbl.text = str(R31_BADGES[portrait_id])
