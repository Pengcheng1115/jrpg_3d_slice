extends R32UIHud
class_name R33UIHud

## Round 33 Style A UI HUD (Warm Oak & Parchment Storybook).
## - Loads res://data/round33/r33_city_contract.json first in _load_layout_spec().
## - Adds subtle warm radial edge focus vignette behind all HUD panels:
##     * center dist < 0.56 is 100% transparent; outer border 0.56..1.05 uses
##       Color(0.14, 0.09, 0.05) at max alpha <= 0.22 * strength (keeps NBV >= 0.22).
## - Exposes set_indoor_focus_vignette(strength: float) and set_auto_3d_interior_badge(enabled: bool).
## - Updates [H] Help rows (R33_HELP_ROWS) with [I] 进门自动3D室内 and [U] 脱离卡点.
## - Updates camera mode badge cleanly between HD-2D 广域俯视角 / HD-2D 舞台剖切 / 自由 3D 实墙.

const R33_CONTRACT_PATH: String = "res://data/round33/r33_city_contract.json"

const R33_HELP_ROWS := [
	["WASD", "移动 (Shift 冲刺 · Space 跳跃)"],
	["[V]", "切换俯视 / 自由3D实墙"],
	["[I]", "进门自动3D室内"],
	["Q/R", "旋转 45°"],
	["右键拖拽", "旋转与大角度仰俯"],
	["滚轮", "广域缩放 (10~58m)"],
	["中键拖拽", "自由看全城 (C/Home 回中)"],
	["[E]", "对话 / 开宝箱"],
	["[B]", "行囊 / 装备"],
	["[U]", "脱离卡点 (Backspace)"],
	["1-9,0", "快速传送"],
	["[H]", "帮助"],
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

var _vignette_rect: ColorRect = null
var _vignette_mat: ShaderMaterial = null
var _vignette_strength: float = 0.0

var _auto_3d_panel: PanelContainer = null
var _auto_3d_lbl: Label = null
var _sb_auto_3d_pill: StyleBoxFlat = null
var _auto_3d_interior_enabled: bool = false


func _ready() -> void:
	_cam_mode_label_zh = "HD-2D 广域俯视角"
	super._ready()
	_refresh_r33_help_rows()
	set_indoor_focus_vignette(_vignette_strength)
	set_auto_3d_interior_badge(_auto_3d_interior_enabled)
	if _cam_mode_lbl != null:
		_cam_mode_lbl.text = "视角 [V]：%s" % _cam_mode_label_zh
	_apply_layout()
	_sync_component_visibility()


func _build_ui() -> void:
	super._build_ui()

	var vig_shader: Shader = Shader.new()
	vig_shader.code = R33_VIGNETTE_SHADER_CODE
	_vignette_mat = ShaderMaterial.new()
	_vignette_mat.shader = vig_shader
	_vignette_mat.set_shader_parameter("strength", 0.0)
	_vignette_mat.set_shader_parameter("edge_color", Color(0.14, 0.09, 0.05, 1.0))
	_vignette_mat.set_shader_parameter("max_alpha", 0.22)

	_vignette_rect = ColorRect.new()
	_vignette_rect.name = "R33IndoorFocusVignette"
	_vignette_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette_rect.color = Color(1.0, 1.0, 1.0, 1.0)
	_vignette_rect.material = _vignette_mat
	_vignette_rect.visible = false
	_root.add_child(_vignette_rect)
	_root.move_child(_vignette_rect, 0)

	_sb_auto_3d_pill = StyleBoxFlat.new()
	_sb_auto_3d_pill.bg_color = Color("#3B2313")
	_sb_auto_3d_pill.border_color = Color("#9B7948")
	_sb_auto_3d_pill.set_border_width_all(2)
	_sb_auto_3d_pill.set_corner_radius_all(8)
	_sb_auto_3d_pill.shadow_color = Color(0.08, 0.04, 0.02, 0.42)
	_sb_auto_3d_pill.shadow_size = 3
	_sb_auto_3d_pill.shadow_offset = Vector2(0.0, 2.0)

	_auto_3d_panel = PanelContainer.new()
	_auto_3d_panel.name = "Auto3DInteriorPill"
	_auto_3d_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_auto_3d_panel.add_theme_stylebox_override("panel", _sb_auto_3d_pill)
	_root.add_child(_auto_3d_panel)

	_auto_3d_lbl = Label.new()
	_auto_3d_lbl.text = "进门自动3D [I]：关"
	_auto_3d_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_auto_3d_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_auto_3d_panel.add_child(_auto_3d_lbl)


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
	for cand: String in [R33_CONTRACT_PATH, R32_CONTRACT_PATH, R31_CONTRACT_PATH, R30_CONTRACT_PATH]:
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


func _refresh_r33_help_rows() -> void:
	if _help_rows_vbox != null:
		while _help_row_pairs.size() < R33_HELP_ROWS.size():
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

	for i: int in range(R33_HELP_ROWS.size()):
		var pair: Dictionary = _help_row_pairs[i] as Dictionary
		var hbox: Control = pair.get("hbox", null) as Control
		if hbox != null:
			hbox.visible = true
		(pair["key_lbl"] as Label).text = str(R33_HELP_ROWS[i][0])
		(pair["desc_lbl"] as Label).text = str(R33_HELP_ROWS[i][1])

	for j: int in range(R33_HELP_ROWS.size(), _help_row_pairs.size()):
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

	if _vignette_rect != null:
		_vignette_rect.position = Vector2.ZERO
		_vignette_rect.size = vp

	if _help_expanded_panel != null:
		var help_w: float = roundf(488.0 * s)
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
	if _elev_panel != null and _chest_progress_panel != null:
		var min_elev_y: float = _chest_progress_panel.position.y + _chest_progress_panel.size.y + 8.0 * s
		if _elev_panel.position.y < min_elev_y:
			_elev_panel.position.y = min_elev_y
	_layout_r32_toast()


func _layout_r31_pills(s: float, margin: float) -> void:
	super._layout_r31_pills(s, margin)
	if _sb_auto_3d_pill != null:
		_sb_auto_3d_pill.content_margin_left = 14.0 * s
		_sb_auto_3d_pill.content_margin_right = 15.0 * s
		_sb_auto_3d_pill.content_margin_top = 5.0 * s
		_sb_auto_3d_pill.content_margin_bottom = 5.0 * s
		_sb_auto_3d_pill.bg_color = Color("#4A2E14") if _auto_3d_interior_enabled else Color("#3B2313")
		_sb_auto_3d_pill.border_color = Color("#F4C458") if _auto_3d_interior_enabled else Color("#9B7948")

	if _auto_3d_panel != null and _auto_3d_lbl != null:
		var txt_col: Color = Color("#FFE69A") if _auto_3d_interior_enabled else Color("#DFCEB0")
		_style_label(_auto_3d_lbl, _font_ui, roundi(17.0 * s), txt_col, true)
		_auto_3d_panel.custom_minimum_size = Vector2(roundf(164.0 * s), roundf(36.0 * s))
		_auto_3d_panel.reset_size()
		var a3_min: Vector2 = _auto_3d_panel.get_combined_minimum_size()
		var target_h: float = _chest_progress_panel.size.y if _chest_progress_panel != null else roundf(36.0 * s)
		_auto_3d_panel.size = Vector2(maxf(roundf(164.0 * s), a3_min.x), maxf(target_h, a3_min.y))
		var ax: float = (_chest_progress_panel.position.x + _chest_progress_panel.size.x + 8.0 * s) if _chest_progress_panel != null else (margin + 2.0 * s)
		var ay: float = _chest_progress_panel.position.y if _chest_progress_panel != null else roundf(218.0 * s)
		_auto_3d_panel.position = Vector2(ax, ay)


func set_indoor_focus_vignette(strength: float) -> void:
	_vignette_strength = clampf(strength, 0.0, 1.0)
	if _vignette_mat != null:
		_vignette_mat.set_shader_parameter("strength", _vignette_strength)
	if _vignette_rect != null:
		_vignette_rect.visible = _hud_visible and (_vignette_strength > 0.002)


func get_indoor_focus_vignette() -> float:
	return _vignette_strength


func set_auto_3d_interior_badge(enabled: bool) -> void:
	_auto_3d_interior_enabled = enabled
	if _auto_3d_lbl != null:
		_auto_3d_lbl.text = "进门自动3D [I]：%s" % ("开" if _auto_3d_interior_enabled else "关")
		var vp: Vector2 = _get_viewport_size_safe()
		var s: float = _scale_factor(vp)
		_layout_r31_pills(s, roundf(24.0 * s))
	_sync_component_visibility()


func set_camera_mode_badge(mode_name: String, label_zh: String) -> void:
	var clean_lbl: String = label_zh.strip_edges()
	var m_norm: String = mode_name.strip_edges().to_lower()
	if clean_lbl.is_empty():
		if m_norm == "free_3d":
			clean_lbl = "自由 3D 实墙室内" if _in_interior else "自由 3D 实墙"
		else:
			clean_lbl = "HD-2D 舞台剖切" if _in_interior else "HD-2D 广域俯视角"
	super.set_camera_mode_badge(mode_name, clean_lbl)


func _sync_component_visibility() -> void:
	super._sync_component_visibility()
	if _auto_3d_panel != null:
		_auto_3d_panel.visible = _hud_visible
	if _vignette_rect != null:
		_vignette_rect.visible = _hud_visible and (_vignette_strength > 0.002)


func _poll_bound_town_refs(dt: float = 0.0) -> void:
	super._poll_bound_town_refs(dt)
	if _player_ctrl_ref != null and is_instance_valid(_player_ctrl_ref):
		if _player_ctrl_ref.has_method("get_camera_mode") and _player_ctrl_ref.has_method("get_camera_mode_label"):
			var cm_now: String = str(_player_ctrl_ref.call("get_camera_mode"))
			var clbl_now: String = str(_player_ctrl_ref.call("get_camera_mode_label", cm_now))
			if cm_now != _cam_mode_name or clbl_now != _cam_mode_label_zh:
				set_camera_mode_badge(cm_now, clbl_now)
		if _player_ctrl_ref.has_method("is_auto_3d_interior"):
			var a3d: bool = bool(_player_ctrl_ref.call("is_auto_3d_interior"))
			if a3d != _auto_3d_interior_enabled:
				set_auto_3d_interior_badge(a3d)
