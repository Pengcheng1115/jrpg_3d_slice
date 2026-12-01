extends R38UIHud
class_name R39UIHud

## Round 39 World Roads & Persistent Quest HUD:
## - Emits `open_quest_log_requested` when top-left objective pill or `[J] 任务` toolbar button is clicked.
## - Binds to `R39RPGState` (`tracked_quest_changed`, `quest_updated`) to show live `[主线/支线] 任务名 · 进度`.
## - Updates Town minimap static canvas to depict three-side green mainland (E/N/W) with 3 wide cobble
##   highways & South-only blue sea bay (`+32..+148 deg`), updates North Outskirts static canvas to remove
##   the old strait water, and adds new cached minimap domains for East Royal Road (`x >= 96`), West
##   Forest Avenue (`x <= -96`), and North World Gate (`z <= -445`).
## - Draws Golden Quest Waypoint Star (with directional edge pointer when outside current minimap radius)
##   and Light-Green Gather Node Diamonds via `set_gather_markers` & `set_quest_waypoint`.
## - Recognizes all new East / West / North World Road & World Gate zone names.

signal open_quest_log_requested()

const R39_EAST_ROAD_SWITCH_X: float = 96.0
const R39_EAST_ROAD_VIEW_CENTER: Vector2 = Vector2(166.0, 0.0)
const R39_EAST_ROAD_VIEW_RADIUS_M: float = 92.0

const R39_WEST_ROAD_SWITCH_X: float = -96.0
const R39_WEST_ROAD_VIEW_CENTER: Vector2 = Vector2(-166.0, 0.0)
const R39_WEST_ROAD_VIEW_RADIUS_M: float = 92.0

const R39_NORTH_WORLD_SWITCH_Z: float = -445.0
const R39_NORTH_WORLD_VIEW_CENTER: Vector2 = Vector2(0.0, -482.0)
const R39_NORTH_WORLD_VIEW_RADIUS_M: float = 84.0


class _R39RoadStaticControl extends Control:
	var hud: R39UIHud = null
	var domain_id: int = 4

	func _draw() -> void:
		if hud != null:
			hud._draw_r39_road_static_drawn(self, domain_id)


var _exp_quest_btn: Button = null
var _obj_click_btn: Button = null

var _gather_markers: Array[Dictionary] = []
var _quest_waypoint_active: bool = false
var _quest_waypoint_pos: Vector3 = Vector3.ZERO
var _quest_waypoint_label: String = ""
var _tracked_quest_obj_text: String = ""
var _last_drawn_r39_domain: int = -1

var _east_static_vp: SubViewport = null
var _east_static_canvas: _R39RoadStaticControl = null
var _east_static_sz: Vector2i = Vector2i.ZERO
var _east_static_drawn: bool = false

var _west_static_vp: SubViewport = null
var _west_static_canvas: _R39RoadStaticControl = null
var _west_static_sz: Vector2i = Vector2i.ZERO
var _west_static_drawn: bool = false

var _north_world_static_vp: SubViewport = null
var _north_world_static_canvas: _R39RoadStaticControl = null
var _north_world_static_sz: Vector2i = Vector2i.ZERO
var _north_world_static_drawn: bool = false


func _ready() -> void:
	super._ready()
	_sky_gold_bezel_tex = _build_r39_mainland_bezel_texture()
	if _minimap_bezel != null and _sky_gold_bezel_tex != null:
		_minimap_bezel.texture = _sky_gold_bezel_tex
	_chests_total = 36
	set_chest_progress(_chests_opened, 36)
	_invalidate_r39_all_static_caches()
	refresh_r35_explore_hud()


func _build_ui() -> void:
	super._build_ui()
	_init_r39_road_static_vps()
	_build_r39_objective_click_and_quest_btn()


func _build_r39_mainland_bezel_texture() -> ImageTexture:
	var sz: int = 512
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var c: float = float(sz) * 0.5
	var r_inner: float = float(sz) * 0.360
	var r_gold_in: float = float(sz) * 0.369
	var r_ring_mid: float = float(sz) * 0.402
	var r_outer: float = float(sz) * 0.418
	var col_slate: Color = Color(0.075, 0.133, 0.196, 0.94)
	var col_slate_rim: Color = Color(0.133, 0.216, 0.298, 0.96)
	var col_gold: Color = Color(0.922, 0.765, 0.420, 1.0)
	var col_gold_hi: Color = Color(1.0, 0.933, 0.710, 1.0)

	for y: int in range(sz):
		for x: int in range(sz):
			var dx: float = float(x) + 0.5 - c
			var dy: float = float(y) + 0.5 - c
			var d: float = sqrt(dx * dx + dy * dy)
			if d < r_inner - 1.5 or d > r_outer + 2.0:
				continue
			var is_cardinal: bool = (
				absf(dx) <= 3.0 and d >= r_gold_in and d <= r_outer - 1.0
			) or (
				absf(dy) <= 3.0 and d >= r_gold_in and d <= r_outer - 1.0
			)
			var alpha: float = 1.0
			if d < r_inner:
				alpha = clampf(1.0 - (r_inner - d) / 1.5, 0.0, 1.0)
			elif d > r_outer:
				alpha = clampf(1.0 - (d - r_outer) / 2.0, 0.0, 1.0)

			var col: Color = col_slate
			if d <= r_gold_in:
				col = col_gold
			elif d >= r_outer - 3.6:
				col = col_gold_hi
			elif is_cardinal:
				col = col_gold_hi
			else:
				var grad: float = clampf((d - r_gold_in) / maxf(1.0, r_ring_mid - r_gold_in), 0.0, 1.0)
				col = col_slate.lerp(col_slate_rim, grad)
			col.a *= alpha
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func _invalidate_r39_all_static_caches() -> void:
	_town_static_sz = Vector2i.ZERO
	_town_static_drawn = false
	_outskirts_static_sz = Vector2i.ZERO
	_outskirts_static_drawn = false
	_highlands_static_sz = Vector2i.ZERO
	_highlands_static_drawn = false
	_east_static_sz = Vector2i.ZERO
	_east_static_drawn = false
	_west_static_sz = Vector2i.ZERO
	_west_static_drawn = false
	_north_world_static_sz = Vector2i.ZERO
	_north_world_static_drawn = false
	_sync_static_minimap_caches()


func _queue_minimap_canvas_redraw() -> void:
	if _minimap_canvas != null:
		_minimap_canvas.queue_redraw()
		var parent_vp: SubViewport = _minimap_canvas.get_parent() as SubViewport
		if parent_vp != null:
			parent_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _request_r39_minimap_refresh() -> void:
	_sync_static_minimap_caches()
	if _minimap_arrow_overlay != null:
		_minimap_arrow_overlay.queue_redraw()
	_queue_minimap_canvas_redraw()


func bind_r35_systems(rpg_state: R35RPGState, combat_engine: R35CombatEngine, ui_theme: RefCounted = null) -> void:
	if _rpg_state != null and is_instance_valid(_rpg_state):
		if _rpg_state.has_signal("tracked_quest_changed") and _rpg_state.is_connected("tracked_quest_changed", Callable(self, "_on_r39_tracked_quest_changed")):
			_rpg_state.disconnect("tracked_quest_changed", Callable(self, "_on_r39_tracked_quest_changed"))
		if _rpg_state.has_signal("quest_updated") and _rpg_state.is_connected("quest_updated", Callable(self, "_on_r39_quest_updated")):
			_rpg_state.disconnect("quest_updated", Callable(self, "_on_r39_quest_updated"))
		if _rpg_state.has_signal("state_changed") and _rpg_state.is_connected("state_changed", Callable(self, "_on_r39_rpg_state_changed")):
			_rpg_state.disconnect("state_changed", Callable(self, "_on_r39_rpg_state_changed"))

	super.bind_r35_systems(rpg_state, combat_engine, ui_theme)

	if _rpg_state != null:
		if _rpg_state.has_signal("tracked_quest_changed") and not _rpg_state.is_connected("tracked_quest_changed", Callable(self, "_on_r39_tracked_quest_changed")):
			_rpg_state.connect("tracked_quest_changed", Callable(self, "_on_r39_tracked_quest_changed"))
		if _rpg_state.has_signal("quest_updated") and not _rpg_state.is_connected("quest_updated", Callable(self, "_on_r39_quest_updated")):
			_rpg_state.connect("quest_updated", Callable(self, "_on_r39_quest_updated"))
		if _rpg_state.has_signal("state_changed") and not _rpg_state.is_connected("state_changed", Callable(self, "_on_r39_rpg_state_changed")):
			_rpg_state.connect("state_changed", Callable(self, "_on_r39_rpg_state_changed"))
		_refresh_tracked_quest_from_rpg()


func _build_r39_objective_click_and_quest_btn() -> void:
	if _obj_chest_panel != null and _obj_click_btn == null:
		_obj_chest_panel.mouse_filter = Control.MOUSE_FILTER_PASS
		_obj_click_btn = Button.new()
		_obj_click_btn.name = "ObjectiveQuestClickBtn"
		_obj_click_btn.text = ""
		_obj_click_btn.focus_mode = Control.FOCUS_NONE
		_obj_click_btn.mouse_filter = Control.MOUSE_FILTER_STOP
		_obj_click_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_obj_click_btn.tooltip_text = "点击打开任务日志 [J]"
		var sb_empty: StyleBoxFlat = StyleBoxFlat.new()
		sb_empty.bg_color = Color(0.0, 0.0, 0.0, 0.0)
		sb_empty.set_corner_radius_all(8)
		var sb_hov: StyleBoxFlat = StyleBoxFlat.new()
		sb_hov.bg_color = Color(0.40, 0.77, 0.86, 0.14)
		sb_hov.border_color = R35UITheme.COL_HUD_RIM_GOLD
		sb_hov.set_border_width_all(1)
		sb_hov.set_corner_radius_all(8)
		_obj_click_btn.add_theme_stylebox_override("normal", sb_empty)
		_obj_click_btn.add_theme_stylebox_override("hover", sb_hov)
		_obj_click_btn.add_theme_stylebox_override("pressed", sb_hov)
		_obj_click_btn.add_theme_stylebox_override("focus", sb_empty)
		_obj_click_btn.pressed.connect(func() -> void: open_quest_log_requested.emit())
		_obj_chest_panel.add_child(_obj_click_btn)

	if _exp_actions_hbox != null and _exp_quest_btn == null:
		_exp_quest_btn = Button.new()
		_exp_quest_btn.name = "ExploreQuestLogButton"
		_exp_quest_btn.text = "[J] 任务"
		_style_btn_glass(_exp_quest_btn, false)
		_exp_quest_btn.pressed.connect(func() -> void: open_quest_log_requested.emit())
		_exp_actions_hbox.add_child(_exp_quest_btn)
		if _exp_engage_btn != null and _exp_engage_btn.get_parent() == _exp_actions_hbox:
			_exp_actions_hbox.move_child(_exp_quest_btn, _exp_engage_btn.get_index())


func _layout_r35_explore(vp: Vector2, s: float, margin: float, map_d: float) -> void:
	super._layout_r35_explore(vp, s, margin, map_d)
	if _exp_quest_btn != null and _exp_quick_wrap != null:
		_exp_quest_btn.add_theme_font_size_override("font_size", roundi(13.5 * s))
		_exp_quest_btn.custom_minimum_size = Vector2(roundf(94.0 * s), roundf(34.0 * s))
		_exp_quick_wrap.reset_size()
		var qw_min: Vector2 = _exp_quick_wrap.get_combined_minimum_size()
		_exp_quick_wrap.size = qw_min
		_exp_quick_wrap.position = Vector2(vp.x - qw_min.x - margin, vp.y - qw_min.y - margin)


# ============================================================================
# Dynamic Quest Objective Pill & Waypoint Sync
# ============================================================================

func _on_r39_tracked_quest_changed(snapshot: Dictionary) -> void:
	_apply_tracked_quest_snapshot(snapshot)


func _on_r39_quest_updated(_quest_id: String, _new_status: String) -> void:
	_refresh_tracked_quest_from_rpg()


func _on_r39_rpg_state_changed(section: String) -> void:
	if section in ["save", "reset", "quests"]:
		_refresh_tracked_quest_from_rpg()


func _refresh_tracked_quest_from_rpg() -> void:
	if _rpg_state == null:
		return
	if _rpg_state.has_method("get_tracked_quest_snapshot"):
		var snap_v: Variant = _rpg_state.call("get_tracked_quest_snapshot")
		if snap_v is Dictionary:
			_apply_tracked_quest_snapshot(snap_v as Dictionary)
			return
	_tracked_quest_obj_text = ""
	_update_objective_label()


func _apply_tracked_quest_snapshot(snap: Dictionary) -> void:
	if snap.has("has_quest") and not bool(snap.get("has_quest", false)):
		_tracked_quest_obj_text = ""
		clear_quest_waypoint()
		_update_objective_label()
		return
	var qid: String = str(snap.get("quest_id", snap.get("id", "")))
	var title_zh: String = str(snap.get("title_zh", snap.get("title", "")))
	if qid.is_empty() and title_zh.is_empty():
		_tracked_quest_obj_text = ""
		clear_quest_waypoint()
		_update_objective_label()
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
		_tracked_quest_obj_text = "[%s] %s" % [tag_zh, title_zh]
	else:
		_tracked_quest_obj_text = "[%s] %s · %s" % [tag_zh, title_zh, prog_zh]

	var parsed_wp: Variant = _parse_waypoint_vec3(wp_v)
	if parsed_wp is Vector3:
		set_quest_waypoint(parsed_wp as Vector3, wp_lbl)
	else:
		clear_quest_waypoint()
	_update_objective_label()


func _parse_waypoint_vec3(wp_v: Variant) -> Variant:
	if wp_v is Vector3:
		return wp_v
	if wp_v is Vector2:
		var v2: Vector2 = wp_v as Vector2
		return Vector3(v2.x, 9.0, v2.y)
	if wp_v is Array:
		var arr: Array = wp_v as Array
		if arr.size() == 2:
			return Vector3(float(arr[0]), 9.0, float(arr[1]))
		if arr.size() >= 3:
			return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return null


func _update_objective_label() -> void:
	if _obj_lbl == null:
		return
	if _objective_override.is_empty() and not _tracked_quest_obj_text.is_empty():
		if _tracked_quest_obj_text != _prev_obj_txt:
			_prev_obj_txt = _tracked_quest_obj_text
			_obj_lbl.text = _tracked_quest_obj_text
		return
	super._update_objective_label()


# ============================================================================
# Gather Markers & Quest Waypoint API
# ============================================================================

func set_gather_markers(markers: Array) -> void:
	_gather_markers.clear()
	for m_v: Variant in markers:
		if m_v is Dictionary:
			_gather_markers.append((m_v as Dictionary).duplicate(true))
	if _is_minimap_actively_visible() or _showcase_preview:
		_queue_minimap_canvas_redraw()


func set_quest_waypoint(pos: Variant, label: String = "") -> void:
	var parsed: Variant = _parse_waypoint_vec3(pos)
	if parsed is Vector3:
		_quest_waypoint_active = true
		_quest_waypoint_pos = parsed as Vector3
		_quest_waypoint_label = label.strip_edges()
	else:
		_quest_waypoint_active = false
		_quest_waypoint_label = ""
	if _is_minimap_actively_visible() or _showcase_preview:
		_queue_minimap_canvas_redraw()


func clear_quest_waypoint() -> void:
	_quest_waypoint_active = false
	_quest_waypoint_label = ""
	if _is_minimap_actively_visible() or _showcase_preview:
		_queue_minimap_canvas_redraw()


# ============================================================================
# Zone Names for East / West / North World Roads & World Gates
# ============================================================================

func set_area_by_position(
	world_pos: Vector3,
	in_interior: bool = false,
	interior_title: String = "",
	floor_tag: String = ""
) -> void:
	var is_explicit_ext_floor: bool = (not interior_title.is_empty() and ("顶楼" in interior_title or "露台" in interior_title or "花园" in interior_title or "茶园" in interior_title))
	if in_interior or is_explicit_ext_floor:
		super.set_area_by_position(world_pos, in_interior, interior_title, floor_tag)
		return

	var area_dom: int = _get_r39_minimap_domain(world_pos)
	if area_dom != _get_r39_minimap_domain(_player_pos) or world_pos.distance_squared_to(_player_pos) > 16.0:
		_player_pos = world_pos
		_request_r39_minimap_refresh()

	var key: String = ""
	var display: String = ""
	var pill_space: String = ""
	var pill_floor: String = ""

	if world_pos.z <= -490.0:
		key = "r39_north_world_road"
		display = "北境通世官道 · +26m 北境王都官道"
		pill_space = "北境官道"
		pill_floor = "+26m 北境官道"
	elif world_pos.z <= -454.0:
		key = "r39_north_world_gate"
		display = "北境通世官道 · +26m 北境通世凯旋界门"
		pill_space = "北境官道"
		pill_floor = "+26m 凯旋界门"
	elif world_pos.x >= R39_EAST_ROAD_SWITCH_X and absf(world_pos.z) <= 52.0:
		if world_pos.x >= 218.0:
			key = "r39_east_world_gate"
			display = "东境商旅王道 · +9m 东境通世关楼"
			pill_space = "东境王道"
			pill_floor = "+9m 东境界门"
		else:
			key = "r39_east_royal_road"
			display = "东境商旅王道 · +9m 东境皇家商道"
			pill_space = "东境王道"
			pill_floor = "+9m 东境商道"
	elif world_pos.x <= R39_WEST_ROAD_SWITCH_X and absf(world_pos.z) <= 52.0:
		if world_pos.x <= -218.0:
			key = "r39_west_world_gate"
			display = "西境翡翠林道 · +9m 西境巡林界门"
			pill_space = "西境林道"
			pill_floor = "+9m 西境界门"
		else:
			key = "r39_west_forest_avenue"
			display = "西境翡翠林道 · +9m 西境翡翠林荫大道"
			pill_space = "西境林道"
			pill_floor = "+9m 翡翠林道"
	elif world_pos.z >= -154.0 and world_pos.z <= -91.0 and absf(world_pos.x) <= 88.0:
		key = "r39_north_mainland_promenade"
		display = "晨风北境官道 · +9m 北门通世石拱大道"
		pill_space = "晨风北境官道"
		pill_floor = "+9m 北门通世石拱大道"
	elif world_pos.y >= 4.2 and world_pos.y < 13.5 and absf(world_pos.z) <= 10.0:
		if world_pos.x >= 78.0 and world_pos.x < R39_EAST_ROAD_SWITCH_X:
			key = "r39_mid_open_east_gate"
			display = "晨风镇 · +9m 敞开东城门"
			pill_space = "室外"
			pill_floor = "+9m 敞开东城门"
		elif world_pos.x <= -78.0 and world_pos.x > R39_WEST_ROAD_SWITCH_X:
			key = "r39_mid_open_west_gate"
			display = "晨风镇 · +9m 敞开西城门"
			pill_space = "室外"
			pill_floor = "+9m 敞开西城门"

	if not key.is_empty():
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


# ============================================================================
# Expanded Multi-Domain Minimap & Caching
# ============================================================================

func _init_r39_road_static_vps() -> void:
	if _east_static_vp == null:
		_east_static_vp = _make_static_vp("R39MinimapEastRoadStaticVP", 4)
		_east_static_canvas = _east_static_vp.get_child(0) as _R39RoadStaticControl
	if _west_static_vp == null:
		_west_static_vp = _make_static_vp("R39MinimapWestRoadStaticVP", 5)
		_west_static_canvas = _west_static_vp.get_child(0) as _R39RoadStaticControl
	if _north_world_static_vp == null:
		_north_world_static_vp = _make_static_vp("R39MinimapNorthWorldStaticVP", 6)
		_north_world_static_canvas = _north_world_static_vp.get_child(0) as _R39RoadStaticControl


func _make_static_vp(vp_name: String, dom_id: int) -> SubViewport:
	var vp: SubViewport = SubViewport.new()
	vp.name = vp_name
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.gui_disable_input = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.size = Vector2i(256, 256)
	add_child(vp)

	var c: _R39RoadStaticControl = _R39RoadStaticControl.new()
	c.name = vp_name + "_Canvas"
	c.hud = self
	c.domain_id = dom_id
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_preset(Control.PRESET_TOP_LEFT)
	c.position = Vector2.ZERO
	c.size = Vector2(256.0, 256.0)
	vp.add_child(c)
	return vp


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
	if pos.x <= R39_WEST_ROAD_SWITCH_X and absf(pos.z) <= 85.0:
		return 5
	return 0


func get_minimap_domain() -> String:
	match _get_r39_minimap_domain(_player_pos):
		3:
			return "south_bay"
		6:
			return "north_world"
		2:
			return "highlands"
		1:
			return "outskirts"
		4:
			return "east_road"
		5:
			return "west_road"
		_:
			return "town"


func _get_domain_view_params(dom: int) -> Array:
	match dom:
		1:
			return [R34_OUTSKIRTS_VIEW_CENTER, R34_OUTSKIRTS_VIEW_RADIUS_M]
		2:
			return [R37_HIGHLANDS_VIEW_CENTER, R37_HIGHLANDS_VIEW_RADIUS_M]
		3:
			return [R38_SOUTH_BAY_VIEW_CENTER, R38_SOUTH_BAY_VIEW_RADIUS_M]
		4:
			return [R39_EAST_ROAD_VIEW_CENTER, R39_EAST_ROAD_VIEW_RADIUS_M]
		5:
			return [R39_WEST_ROAD_VIEW_CENTER, R39_WEST_ROAD_VIEW_RADIUS_M]
		6:
			return [R39_NORTH_WORLD_VIEW_CENTER, R39_NORTH_WORLD_VIEW_RADIUS_M]
		_:
			return [Vector2.ZERO, _r30_bound_r]


func _sync_static_minimap_caches(force_sz: Vector2i = Vector2i.ZERO) -> void:
	super._sync_static_minimap_caches(force_sz)
	var target_sz: Vector2i = force_sz
	if target_sz.x < 32 or target_sz.y < 32:
		if _minimap_wrap != null and _minimap_wrap.size.x >= 32.0 and _minimap_wrap.size.y >= 32.0:
			target_sz = Vector2i(int(round(_minimap_wrap.size.x)), int(round(_minimap_wrap.size.y)))
		else:
			return

	if _east_static_vp != null and _east_static_canvas != null and _east_static_sz != target_sz:
		_east_static_sz = target_sz
		_east_static_drawn = false
		_sync_one_vp(_east_static_vp, _east_static_canvas, target_sz)
	if _west_static_vp != null and _west_static_canvas != null and _west_static_sz != target_sz:
		_west_static_sz = target_sz
		_west_static_drawn = false
		_sync_one_vp(_west_static_vp, _west_static_canvas, target_sz)
	if _north_world_static_vp != null and _north_world_static_canvas != null and _north_world_static_sz != target_sz:
		_north_world_static_sz = target_sz
		_north_world_static_drawn = false
		_sync_one_vp(_north_world_static_vp, _north_world_static_canvas, target_sz)


func _sync_one_vp(vp: SubViewport, c: Control, target_sz: Vector2i) -> void:
	vp.size = target_sz
	c.set_anchors_preset(Control.PRESET_TOP_LEFT)
	c.position = Vector2.ZERO
	c.size = Vector2(target_sz)
	c.queue_redraw()
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _draw_r39_road_static_drawn(canvas: Control, dom_id: int) -> void:
	var sz: Vector2 = canvas.size
	if sz.x <= 4.0 or sz.y <= 4.0:
		return
	match dom_id:
		4:
			_east_static_drawn = true
			_draw_east_road_static_base(canvas)
		5:
			_west_static_drawn = true
			_draw_west_road_static_base(canvas)
		6:
			_north_world_static_drawn = true
			_draw_north_world_static_base(canvas)


func update_player_pose(
	world_pos: Vector3,
	player_yaw_deg: float,
	cam_yaw_deg: float = 0.0,
	in_interior: bool = false
) -> void:
	var prev_dom: int = _get_r39_minimap_domain(_player_pos)
	var next_dom: int = _get_r39_minimap_domain(world_pos)
	super.update_player_pose(world_pos, player_yaw_deg, cam_yaw_deg, in_interior)
	if prev_dom != next_dom or _last_drawn_r39_domain != next_dom:
		_request_r39_minimap_refresh()


func set_monster_markers(markers: Array[Dictionary]) -> void:
	_monster_markers.clear()
	for m: Dictionary in markers:
		_monster_markers.append(m)
	if (
		_get_r39_minimap_domain(_player_pos) != 0
		and _is_minimap_actively_visible()
		and _minimap_canvas != null
		and not (_minimap_canvas.get_parent() is SubViewport)
	):
		_minimap_canvas.queue_redraw()


func _draw_minimap_arrow_overlay(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	if sz.x <= 4.0 or sz.y <= 4.0:
		return
	var dom: int = _get_r39_minimap_domain(_player_pos)
	var center: Vector2 = sz * 0.5
	var r_inner: float = sz.x * 0.362
	var vp_pair: Array = _get_domain_view_params(dom)
	var map_wc: Vector2 = vp_pair[0] as Vector2
	var view_r: float = float(vp_pair[1])
	_draw_player_arrow(canvas, map_wc, center, r_inner, r_inner / view_r, sz)


func _draw_minimap_contents(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	if sz.x <= 4.0 or sz.y <= 4.0:
		return
	var dom: int = _get_r39_minimap_domain(_player_pos)
	_last_drawn_r39_domain = dom
	if dom >= 4:
		_draw_r39_road_minimap(canvas, dom)
		return

	super._draw_minimap_contents(canvas)

	# Overlay Light-Green Gather Node Diamonds & Golden Quest Waypoint Star cleanly on domains 0..3
	var center: Vector2 = sz * 0.5
	var r_inner: float = sz.x * 0.362
	var vp_pair: Array = _get_domain_view_params(dom)
	var map_wc: Vector2 = vp_pair[0] as Vector2
	var px_per_m: float = r_inner / float(vp_pair[1])
	_draw_gather_diamonds(canvas, map_wc, center, r_inner, px_per_m)
	_draw_quest_waypoint_star(canvas, map_wc, center, r_inner, px_per_m)


func _draw_r39_road_minimap(canvas: Control, dom: int) -> void:
	var sz: Vector2 = canvas.size
	var center: Vector2 = sz * 0.5
	var r_inner: float = sz.x * 0.362
	var vp_pair: Array = _get_domain_view_params(dom)
	var map_wc: Vector2 = vp_pair[0] as Vector2
	var px_per_m: float = r_inner / float(vp_pair[1])
	var target_sz: Vector2i = Vector2i(maxi(64, int(round(sz.x))), maxi(64, int(round(sz.y))))

	if dom == 4:
		if _east_static_sz != target_sz:
			_sync_static_minimap_caches(target_sz)
		if _east_static_vp != null and _east_static_drawn and _east_static_sz == target_sz and _east_static_vp.render_target_update_mode == SubViewport.UPDATE_DISABLED:
			canvas.draw_texture_rect(_east_static_vp.get_texture(), Rect2(Vector2.ZERO, sz), false)
		else:
			_draw_east_road_static_base(canvas)
	elif dom == 5:
		if _west_static_sz != target_sz:
			_sync_static_minimap_caches(target_sz)
		if _west_static_vp != null and _west_static_drawn and _west_static_sz == target_sz and _west_static_vp.render_target_update_mode == SubViewport.UPDATE_DISABLED:
			canvas.draw_texture_rect(_west_static_vp.get_texture(), Rect2(Vector2.ZERO, sz), false)
		else:
			_draw_west_road_static_base(canvas)
	else:
		if _north_world_static_sz != target_sz:
			_sync_static_minimap_caches(target_sz)
		if _north_world_static_vp != null and _north_world_static_drawn and _north_world_static_sz == target_sz and _north_world_static_vp.render_target_update_mode == SubViewport.UPDATE_DISABLED:
			canvas.draw_texture_rect(_north_world_static_vp.get_texture(), Rect2(Vector2.ZERO, sz), false)
		else:
			_draw_north_world_static_base(canvas)

	_draw_gather_diamonds(canvas, map_wc, center, r_inner, px_per_m)
	_draw_chest_dots(canvas, map_wc, center, r_inner, px_per_m)
	_draw_npc_dots(canvas, map_wc, center, r_inner, px_per_m)
	_draw_monster_blips(canvas, map_wc, center, r_inner, px_per_m)
	_draw_quest_waypoint_star(canvas, map_wc, center, r_inner, px_per_m)
	if not _uses_arrow_overlay():
		_draw_player_arrow(canvas, map_wc, center, r_inner, px_per_m, sz)


func _draw_gather_diamonds(
	canvas: Control,
	world_c: Vector2,
	center: Vector2,
	r_inner: float,
	ppm: float
) -> void:
	for gm: Dictionary in _gather_markers:
		if not bool(gm.get("available", true)):
			continue
		var gp_v: Variant = gm.get("pos", null)
		var gxz: Vector2 = Vector2.ZERO
		if gp_v is Vector3:
			var gv3: Vector3 = gp_v as Vector3
			gxz = Vector2(gv3.x, gv3.z)
		elif gp_v is Vector2:
			gxz = gp_v as Vector2
		else:
			continue
		var gpt: Vector2 = center + (gxz - world_c) * ppm
		if gpt.distance_to(center) <= r_inner - 2.6:
			_draw_diamond_marker(canvas, gpt, clampf(3.2 * ppm, 3.0, 4.4), Color("#7CF58B"), Color("#195925"))


func _draw_quest_waypoint_star(
	canvas: Control,
	world_c: Vector2,
	center: Vector2,
	r_inner: float,
	ppm: float
) -> void:
	if not _quest_waypoint_active:
		return
	var wpt_xz: Vector2 = Vector2(_quest_waypoint_pos.x, _quest_waypoint_pos.z)
	var scr: Vector2 = center + (wpt_xz - world_c) * ppm
	var off: Vector2 = scr - center
	var max_r: float = r_inner - 4.0
	if off.length() <= max_r:
		canvas.draw_circle(scr, 8.0, Color(1.0, 0.88, 0.30, 0.28))
		_draw_star_marker(canvas, scr, 6.4, Color("#FFE252"), Color("#5C3308"), Color("#FFFFFF"))
	else:
		var dir: Vector2 = off.normalized()
		var edge_pt: Vector2 = center + dir * (r_inner - 3.6)
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		var tri: PackedVector2Array = PackedVector2Array([
			edge_pt + dir * 3.0,
			edge_pt - dir * 5.2 + perp * 4.4,
			edge_pt - dir * 5.2 - perp * 4.4,
		])
		canvas.draw_colored_polygon(tri, Color("#FFE252"))
		_draw_poly_outline(canvas, tri, Color("#5C3308"), 1.3)
		var star_pt: Vector2 = center + dir * (r_inner - 11.5)
		_draw_star_marker(canvas, star_pt, 4.6, Color("#FFE252"), Color("#5C3308"), Color("#FFFDF0"))


# ============================================================================
# Updated Town Static Base (3-Side Mainland E/N/W + 3 Cobble Highways + South-Only Sea)
# ============================================================================

func _draw_town_static_base(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	var center: Vector2 = sz * 0.5
	var r_inner: float = sz.x * 0.362
	var view_radius_m: float = _r30_bound_r
	var px_per_m: float = r_inner / view_radius_m
	var map_world_center: Vector2 = Vector2.ZERO

	# 1. Three-side sunlit green mainland (#6DA85C on E/N/W) + South-only sea wedge (#3F88B8, +32..+148 deg)
	canvas.draw_circle(center, r_inner + 1.0, Color("#6DA85C"))
	for m_ang: float in [-165.0, -128.0, -90.0, -52.0, -15.0, 195.0]:
		var ma: float = deg_to_rad(m_ang)
		var mpt: Vector2 = center + Vector2(cos(ma), sin(ma)) * (106.0 * px_per_m)
		if mpt.distance_to(center) <= r_inner:
			canvas.draw_circle(mpt, 11.5 * px_per_m, Color(0.49, 0.72, 0.41, 0.50))

	var sea_poly: PackedVector2Array = _annulus_sector_poly(center, _r30_mid_r1, view_radius_m + 3.0, 32.0, 148.0, 36, px_per_m)
	var sea_clip: PackedVector2Array = _clip_poly_to_circle(sea_poly, center, r_inner + 0.5)
	if sea_clip.size() >= 3:
		canvas.draw_colored_polygon(sea_clip, Color("#3F88B8"))
		var shallow_poly: PackedVector2Array = _annulus_sector_poly(center, 108.0, 118.0, 38.0, 142.0, 28, px_per_m)
		var shallow_c: PackedVector2Array = _clip_poly_to_circle(shallow_poly, center, r_inner + 0.2)
		if shallow_c.size() >= 3:
			canvas.draw_colored_polygon(shallow_c, Color("#5AA4CE", 0.42))

	# 2. Tier 0 — Outer Half-Moon Harbor Quay (0m, +32..+148 deg) + 3 Piers
	var harbor_poly: PackedVector2Array = _annulus_sector_poly(center, _r30_mid_r1, _r30_harbor_r1, 32.0, 148.0, 28, px_per_m)
	var harbor_clip: PackedVector2Array = _clip_poly_to_circle(harbor_poly, center, r_inner - 0.6)
	if harbor_clip.size() >= 3:
		canvas.draw_colored_polygon(harbor_clip, Color("#D6BE95"))
		_draw_poly_outline(canvas, harbor_clip, Color("#6F5538"), 1.2)

	for pier_ang: float in [75.0, 96.0, 114.0]:
		var pa_r: float = deg_to_rad(pier_ang)
		var d_p: Vector2 = Vector2(cos(pa_r), sin(pa_r))
		var p_poly: PackedVector2Array = _segment_box_to_screen_poly(d_p * 110.0, d_p * 117.5, 4.2, map_world_center, center, px_per_m)
		var pc: PackedVector2Array = _clip_poly_to_circle(p_poly, center, r_inner - 1.2)
		if pc.size() >= 3:
			canvas.draw_colored_polygon(pc, Color("#A47043"))
			_draw_poly_outline(canvas, pc, Color("#4D2F18"), 1.0)

	# 3. Tier 1 — Mid Commercial Arcade Ring (+9m) + Open Curtain Wall Arcs (E/N/W Gate Gaps!)
	canvas.draw_circle(center, _r30_mid_r1 * px_per_m, Color("#E3CFA9"))
	canvas.draw_arc(center, _r30_mid_r1 * px_per_m, 0.0, TAU, 56, Color("#7A5E3E"), 1.2, true)
	canvas.draw_arc(center, 72.0 * px_per_m, 0.0, TAU, 52, Color(0.75, 0.64, 0.46, 0.72), maxf(2.0, 4.5 * px_per_m), true)

	for arc_seg: Array in [
		[148.0, 173.0],
		[187.0, 263.0],
		[277.0, 353.0],
		[367.0, 392.0],
	]:
		var a0: float = float(arc_seg[0])
		var a1: float = float(arc_seg[1])
		var wall_pts: PackedVector2Array = PackedVector2Array()
		for wi: int in range(17):
			var ang: float = deg_to_rad(lerpf(a0, a1, float(wi) / 16.0))
			wall_pts.append(center + Vector2(cos(ang), sin(ang)) * (_r30_mid_r1 * 0.991 * px_per_m))
		canvas.draw_polyline(wall_pts, Color("#57412E"), maxf(2.8, 2.5 * px_per_m), true)
		canvas.draw_polyline(wall_pts, Color("#AA967B"), maxf(1.4, 1.3 * px_per_m), true)

	# 4. Three Wide Cobble World Highways radiating N / E / W to the minimap rim
	for hwy_d: Array in [
		[Vector2(0.0, -70.0), Vector2(0.0, -view_radius_m - 4.0), 14.0],
		[Vector2(70.0, 0.0), Vector2(view_radius_m + 4.0, 0.0), 14.0],
		[Vector2(-70.0, 0.0), Vector2(-view_radius_m - 4.0, 0.0), 14.0],
	]:
		var hp: PackedVector2Array = _segment_box_to_screen_poly(hwy_d[0] as Vector2, hwy_d[1] as Vector2, float(hwy_d[2]), map_world_center, center, px_per_m)
		var hc: PackedVector2Array = _clip_poly_to_circle(hp, center, r_inner + 0.2)
		if hc.size() >= 3:
			canvas.draw_colored_polygon(hc, Color("#F0DFBD"))
			_draw_poly_outline(canvas, hc, Color("#57412E"), 1.2)

	# 5. Tier 2 & Tier 3
	canvas.draw_circle(center, _r30_upper_r1 * px_per_m, Color("#EFE0C0"))
	canvas.draw_arc(center, _r30_upper_r1 * px_per_m, 0.0, TAU, 48, Color("#6C5135"), 1.5, true)
	canvas.draw_arc(center, 39.5 * px_per_m, 0.0, TAU, 44, Color(0.78, 0.68, 0.50, 0.70), maxf(1.8, 3.6 * px_per_m), true)
	canvas.draw_circle(center, _r30_crown_r * px_per_m, Color("#F8EDD4"))
	canvas.draw_arc(center, _r30_crown_r * px_per_m, 0.0, TAU, 40, Color("#5E432A"), 1.8, true)

	# 6. Waterfall, Aqueducts & Stairs
	var wf_p0: Vector2 = _r30_wf_spring_xz
	var wf_p1: Vector2 = _r30_wf_plunge_xz
	var wf_dir: Vector2 = (wf_p1 - wf_p0).normalized()
	var wf_poly: PackedVector2Array = _segment_box_to_screen_poly(wf_p0, wf_p1 + wf_dir * 8.0, 5.2, map_world_center, center, px_per_m)
	var wf_clip: PackedVector2Array = _clip_poly_to_circle(wf_poly, center, r_inner - 1.5)
	if wf_clip.size() >= 3:
		canvas.draw_colored_polygon(wf_clip, Color("#34AFC0"))
		_draw_poly_outline(canvas, wf_clip, Color("#1D6C78"), 1.0)
	canvas.draw_circle(center + _r30_wf_spring_xz * px_per_m, maxf(3.0, 3.8 * px_per_m), Color("#5CE1EA"))
	var pl_pt: Vector2 = center + _r30_wf_plunge_xz * px_per_m
	if pl_pt.distance_to(center) <= r_inner - 2.0:
		canvas.draw_circle(pl_pt, maxf(3.6, 5.5 * px_per_m), Color("#65EAF2"))

	for br_r: float in [45.0, 76.0]:
		var br_ar: float = deg_to_rad(138.0)
		var br_c: Vector2 = Vector2(cos(br_ar), sin(br_ar)) * br_r
		var br_tang: Vector2 = Vector2(-sin(br_ar), cos(br_ar))
		var br_poly: PackedVector2Array = _segment_box_to_screen_poly(br_c - br_tang * 4.2, br_c + br_tang * 4.2, 4.4, map_world_center, center, px_per_m)
		if br_poly.size() >= 3:
			canvas.draw_colored_polygon(br_poly, Color("#F3E5C8"))
			_draw_poly_outline(canvas, br_poly, Color("#6C4B2F"), 1.0)

	for st: Dictionary in _map_stairs:
		var p0a: Array = st.get("p0", [0, 0, 0]) as Array
		var p1a: Array = st.get("p1", [0, 0, 0]) as Array
		var spoly: PackedVector2Array = _segment_box_to_screen_poly(Vector2(float(p0a[0]), float(p0a[2])), Vector2(float(p1a[0]), float(p1a[2])), float(st.get("width_m", 5.0)), map_world_center, center, px_per_m)
		var sc_poly: PackedVector2Array = _clip_poly_to_circle(spoly, center, r_inner - 1.5)
		if sc_poly.size() >= 3:
			canvas.draw_colored_polygon(sc_poly, Color("#FAF0D7"))
			_draw_poly_outline(canvas, sc_poly, Color("#6C4B2F"), 1.0)

	# 7. Gatehouse Twin Towers (North, East, West) + Landmarks
	for tw_xz: Vector2 in [
		_r30_north_gate_xz + Vector2(-7.2, 0.0), _r30_north_gate_xz + Vector2(7.2, 0.0),
		Vector2(89.5, -7.2), Vector2(89.5, 7.2),
		Vector2(-89.5, -7.2), Vector2(-89.5, 7.2),
	]:
		var t_pt: Vector2 = center + tw_xz * px_per_m
		if t_pt.distance_to(center) <= r_inner - 2.0:
			canvas.draw_circle(t_pt, maxf(2.4, 2.6 * px_per_m), Color("#57412E"))
			canvas.draw_circle(t_pt, maxf(1.6, 1.7 * px_per_m), Color("#CDB897"))

	var ar_pt: Vector2 = center + _r30_east_arena_xz * px_per_m
	canvas.draw_circle(ar_pt, clampf(8.5 * px_per_m, 5.5, 11.0), Color(0.84, 0.72, 0.54, 0.88))
	canvas.draw_arc(ar_pt, clampf(8.5 * px_per_m, 5.5, 11.0), 0.0, TAU, 20, Color("#6C4B2F"), 1.1, true)

	var ww_pt: Vector2 = center + _r30_waterwheel_xz * px_per_m
	if ww_pt.distance_to(center) <= r_inner - 2.5:
		canvas.draw_circle(ww_pt, clampf(4.6 * px_per_m, 3.8, 7.5), Color("#C68E48"))
		canvas.draw_arc(ww_pt, clampf(4.6 * px_per_m, 3.8, 7.5), 0.0, TAU, 16, Color("#4D2F18"), 1.1, true)

	var lh_pt: Vector2 = center + _r30_lighthouse_xz * px_per_m
	if lh_pt.distance_to(center) <= r_inner - 2.5:
		canvas.draw_circle(lh_pt, clampf(3.6 * px_per_m, 3.4, 6.5), Color("#3B2212"))
		canvas.draw_circle(lh_pt, clampf(2.6 * px_per_m, 2.4, 5.0), Color("#FFE57F"))

	var f_pt: Vector2 = center + _fountain_xz * px_per_m
	var fr: float = clampf(4.4 * px_per_m, 3.6, 7.2)
	canvas.draw_circle(f_pt, fr + 1.2, Color("#4B321F"))
	canvas.draw_circle(f_pt, fr, Color("#3DBCC6"))
	canvas.draw_circle(f_pt, fr * 0.42, Color("#E6FCFC"))

	var wm_pt: Vector2 = center + _windmill_xz * px_per_m
	var wm_r: float = clampf(5.0 * px_per_m, 4.0, 8.0)
	canvas.draw_circle(wm_pt, wm_r, Color("#E8D6B4"))
	canvas.draw_arc(wm_pt, wm_r, 0.0, TAU, 18, Color("#4B321F"), 1.2, true)
	canvas.draw_circle(wm_pt, wm_r * 0.44, Color("#C45A36"))
	for b_ang: float in [0.6, 2.17]:
		var v_off: Vector2 = Vector2(cos(b_ang), sin(b_ang)) * (wm_r * 1.15)
		canvas.draw_line(wm_pt - v_off, wm_pt + v_off, Color("#4B321F"), 1.3, true)

	# 8. Bridges, Buildings & Harbor Arcade Bazaar
	for br: Dictionary in _map_bridges:
		var p0a: Array = br.get("p0", [0, 0, 0]) as Array
		var p1a: Array = br.get("p1", [0, 0, 0]) as Array
		var bpoly: PackedVector2Array = _segment_box_to_screen_poly(Vector2(float(p0a[0]), float(p0a[2])), Vector2(float(p1a[0]), float(p1a[2])), float(br.get("width_m", 3.2)), map_world_center, center, px_per_m)
		var bc: PackedVector2Array = _clip_poly_to_circle(bpoly, center, r_inner - 1.5)
		if bc.size() >= 3:
			canvas.draw_colored_polygon(bc, Color("#D8B172"))
			_draw_poly_outline(canvas, bc, Color("#5E3A1E"), 1.1)

	for b: Dictionary in _map_buildings:
		_draw_single_building(canvas, b, map_world_center, center, r_inner, px_per_m, false)

	var arc_r0: float = _r34_arcade_r_inner
	var arc_r1: float = _r34_arcade_r_outer + 0.6
	for wing_v: Variant in [[48.0, 88.8], [101.6, 118.4]]:
		var wa: Array = wing_v as Array
		var wing_poly: PackedVector2Array = _annulus_sector_poly(center, arc_r0, arc_r1, float(wa[0]), float(wa[1]), 14, px_per_m)
		var wing_clip: PackedVector2Array = _clip_poly_to_circle(wing_poly, center, r_inner - 1.2)
		if wing_clip.size() >= 3:
			canvas.draw_colored_polygon(wing_clip, Color("#E8AD45", 0.94))
			_draw_poly_outline(canvas, wing_clip, Color("#5E3A1E"), 1.1)

	var sv_dir: Vector2 = _r34_sea_voyage_xz.normalized()
	if sv_dir.length_squared() < 0.001:
		sv_dir = Vector2(-0.104, 0.995)
	var sv_r_m: float = minf(_r34_sea_voyage_xz.length(), view_radius_m - 5.5)
	var sv_pt: Vector2 = center + sv_dir * (sv_r_m * px_per_m)
	if sv_pt.distance_to(center) <= r_inner - 2.5:
		_draw_star_marker(canvas, sv_pt, clampf(5.5 * px_per_m, 4.8, 7.6), Color("#FFE26B"), Color("#4A2B12"), Color("#299EA9"))


# ============================================================================
# Updated Outskirts Static Base (Continuous Sunlit Green Mainland)
# ============================================================================

func _draw_outskirts_static_base(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	var center: Vector2 = sz * 0.5
	var r_inner: float = sz.x * 0.362
	var map_wc: Vector2 = R34_OUTSKIRTS_VIEW_CENTER
	var view_r: float = R34_OUTSKIRTS_VIEW_RADIUS_M
	var px_per_m: float = r_inner / view_r

	# 1. Continuous sunlit green mainland across full minimap circle
	canvas.draw_circle(center, r_inner + 1.0, Color("#6DA85C"))
	var approach_poly: PackedVector2Array = _rect_xz_to_screen_poly(-105.0, 105.0, -156.0, -86.0, map_wc, center, px_per_m)
	var app_c: PackedVector2Array = _clip_poly_to_circle(approach_poly, center, r_inner + 0.2)
	if app_c.size() >= 3:
		canvas.draw_colored_polygon(app_c, Color("#7AB567"))

	# 2. Northern rim of Windbell City
	var city_rim_pts: PackedVector2Array = PackedVector2Array()
	for ci: int in range(25):
		var a_city: float = deg_to_rad(lerpf(-155.0, -25.0, float(ci) / 24.0))
		var wpt: Vector2 = Vector2(cos(a_city), sin(a_city)) * _r30_mid_r1
		city_rim_pts.append(center + (wpt - map_wc) * px_per_m)
	var city_clip: PackedVector2Array = _clip_poly_to_circle(city_rim_pts, center, r_inner - 1.0)
	if city_clip.size() >= 3:
		canvas.draw_colored_polygon(city_clip, Color("#E3CFA9"))
		_draw_poly_outline(canvas, city_clip, Color("#57412E"), 2.0)

	for tx_off: float in [-7.2, 7.2]:
		var tw_pt: Vector2 = center + (_r30_north_gate_xz + Vector2(tx_off, 0.0) - map_wc) * px_per_m
		if tw_pt.distance_to(center) <= r_inner - 2.0:
			canvas.draw_circle(tw_pt, maxf(2.4, 2.6 * px_per_m), Color("#57412E"))
			canvas.draw_circle(tw_pt, maxf(1.5, 1.7 * px_per_m), Color("#CDB897"))

	# 3. North Outskirts Meadow Plateau
	var land_poly: PackedVector2Array = _rect_xz_to_screen_poly(
		_r34_land_x_min, _r34_land_x_max,
		_r34_land_z_north, _r34_land_z_south,
		map_wc, center, px_per_m
	)
	var land_c: PackedVector2Array = _clip_poly_to_circle(land_poly, center, r_inner - 0.8)
	if land_c.size() >= 3:
		canvas.draw_colored_polygon(land_c, Color("#84BE6F"))
		_draw_poly_outline(canvas, land_c, Color("#537E44"), 1.0)

	# 4. West Golden Wheat Terraces
	for wt_v: Variant in [
		[-84.0, -24.0, -244.0, -162.0, Color("#DFB858")],
		[-81.0, -33.0, -234.0, -176.0, Color("#E7C568")],
		[-76.0, -42.0, -224.0, -190.0, Color("#F0D47E")],
	]:
		var wt: Array = wt_v as Array
		var wpoly: PackedVector2Array = _rect_xz_to_screen_poly(float(wt[0]), float(wt[1]), float(wt[2]), float(wt[3]), map_wc, center, px_per_m)
		var wc: PackedVector2Array = _clip_poly_to_circle(wpoly, center, r_inner - 1.2)
		if wc.size() >= 3:
			canvas.draw_colored_polygon(wc, wt[4] as Color)
			_draw_poly_outline(canvas, wc, Color("#8D6D34"), 1.0)

	# 5. East Birch-Pine Woods & Brook
	for grove_v: Variant in [
		[Vector2(40.0, -178.0), 12.0], [Vector2(70.0, -190.0), 14.0],
		[Vector2(42.0, -222.0), 13.0], [Vector2(70.0, -232.0), 14.0],
	]:
		var gv: Array = grove_v as Array
		var gc: Vector2 = center + ((gv[0] as Vector2) - map_wc) * px_per_m
		var gr: float = float(gv[1]) * px_per_m
		if gc.distance_to(center) + gr <= r_inner - 1.5:
			canvas.draw_circle(gc, gr, Color(0.35, 0.62, 0.30, 0.65))

	var brook_pts: Array[Vector2] = [Vector2(64.0, -242.0), Vector2(58.0, -220.0), _r34_outskirts_brook_bridge_xz, Vector2(54.0, -174.0), Vector2(56.0, -153.5)]
	for bi: int in range(brook_pts.size() - 1):
		var bp: PackedVector2Array = _segment_box_to_screen_poly(brook_pts[bi], brook_pts[bi + 1], 4.2, map_wc, center, px_per_m)
		var bc: PackedVector2Array = _clip_poly_to_circle(bp, center, r_inner - 1.5)
		if bc.size() >= 3:
			canvas.draw_colored_polygon(bc, Color("#3F88B8"))
			_draw_poly_outline(canvas, bc, Color("#245B80"), 0.9)

	# 6. Ruins & North Pass
	var ruins_poly: PackedVector2Array = _rect_xz_to_screen_poly(-34.0, 34.0, -276.0, -236.0, map_wc, center, px_per_m)
	var ruins_c: PackedVector2Array = _clip_poly_to_circle(ruins_poly, center, r_inner - 1.2)
	if ruins_c.size() >= 3:
		canvas.draw_colored_polygon(ruins_c, Color("#DDD0B4"))
		_draw_poly_outline(canvas, ruins_c, Color("#765A3D"), 1.1)

	var pass_poly: PackedVector2Array = _rect_xz_to_screen_poly(-16.0, 16.0, -296.0, -276.0, map_wc, center, px_per_m)
	var pass_c: PackedVector2Array = _clip_poly_to_circle(pass_poly, center, r_inner - 1.2)
	if pass_c.size() >= 3:
		canvas.draw_colored_polygon(pass_c, Color("#E7D6B4"))
		_draw_poly_outline(canvas, pass_c, Color("#6C5135"), 1.0)

	# 7. Widened 14m Cobble Royal Promenade (z=-90..-153.8) + Outskirts Highway + Spurs
	var prom_poly: PackedVector2Array = _segment_box_to_screen_poly(Vector2(0.0, -89.0), Vector2(0.0, -153.8), 14.0, map_wc, center, px_per_m)
	var prom_c: PackedVector2Array = _clip_poly_to_circle(prom_poly, center, r_inner + 0.2)
	if prom_c.size() >= 3:
		canvas.draw_colored_polygon(prom_c, Color("#F0DFBD"))
		_draw_poly_outline(canvas, prom_c, Color("#57412E"), 1.3)

	var hwy_poly: PackedVector2Array = _segment_box_to_screen_poly(Vector2(0.0, -153.5), Vector2(0.0, -236.5), 8.0, map_wc, center, px_per_m)
	var hwy_c: PackedVector2Array = _clip_poly_to_circle(hwy_poly, center, r_inner - 1.0)
	if hwy_c.size() >= 3:
		canvas.draw_colored_polygon(hwy_c, Color("#EAE0C5"))
		_draw_poly_outline(canvas, hwy_c, Color("#7A5E3E"), 1.0)

	var spur_e: PackedVector2Array = _segment_box_to_screen_poly(Vector2(0.0, -173.0), _r34_outskirts_caravan_xz, 4.0, map_wc, center, px_per_m)
	var spur_ec: PackedVector2Array = _clip_poly_to_circle(spur_e, center, r_inner - 1.2)
	if spur_ec.size() >= 3:
		canvas.draw_colored_polygon(spur_ec, Color("#E5D5B2"))

	var spur_w: PackedVector2Array = _segment_box_to_screen_poly(Vector2(0.0, -196.0), Vector2(-36.0, -196.0), 3.8, map_wc, center, px_per_m)
	var spur_wc: PackedVector2Array = _clip_poly_to_circle(spur_w, center, r_inner - 1.2)
	if spur_wc.size() >= 3:
		canvas.draw_colored_polygon(spur_wc, Color("#E5D5B2"))

	# 8. Landmarks (Ruins, North Pass)
	var ru_pt: Vector2 = center + (_r34_outskirts_ruins_xz - map_wc) * px_per_m
	if ru_pt.distance_to(center) <= r_inner - 6.0:
		canvas.draw_arc(ru_pt, clampf(11.5 * px_per_m, 7.0, 14.0), 0.0, TAU, 24, Color("#6F5538"), 1.4, true)
	var np_pt: Vector2 = center + (_r34_outskirts_north_pass_xz - map_wc) * px_per_m
	if np_pt.distance_to(center) <= r_inner - 2.5:
		_draw_star_marker(canvas, np_pt, clampf(5.2 * px_per_m, 4.6, 7.0), Color("#FFE169"), Color("#4A2B12"), Color("#D6532D"))


# ============================================================================
# Updated Highlands Static Base (Continuous Green Mainland + North World Highway Link)
# ============================================================================

func _draw_highlands_static_base(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	var center: Vector2 = sz * 0.5
	var r_inner: float = sz.x * 0.362
	var map_wc: Vector2 = R37_HIGHLANDS_VIEW_CENTER
	var px_per_m: float = r_inner / R37_HIGHLANDS_VIEW_RADIUS_M

	# 1. Continuous sunlit green mainland across entire highland domain
	canvas.draw_circle(center, r_inner + 1.0, Color("#6DA85C"))
	var hl_poly: PackedVector2Array = _rect_xz_to_screen_poly(-86.0, 86.0, -456.0, -294.0, map_wc, center, px_per_m)
	var hl_c: PackedVector2Array = _clip_poly_to_circle(hl_poly, center, r_inner - 0.8)
	if hl_c.size() >= 3:
		canvas.draw_colored_polygon(hl_c, Color("#82BC6D"))
		_draw_poly_outline(canvas, hl_c, Color("#527B43"), 1.1)

	var pass_poly: PackedVector2Array = _rect_xz_to_screen_poly(-14.0, 14.0, -296.0, -276.0, map_wc, center, px_per_m)
	var pass_c: PackedVector2Array = _clip_poly_to_circle(pass_poly, center, r_inner + 0.2)
	if pass_c.size() >= 3:
		canvas.draw_colored_polygon(pass_c, Color("#E3D3B2"))
		_draw_poly_outline(canvas, pass_c, Color("#6C5135"), 1.0)

	# 2. Zone 7 Emerald Pool, Waterfall, Timber Bridge & Pavilion
	var pool_poly: PackedVector2Array = _rect_xz_to_screen_poly(28.0, 78.0, -394.0, -340.0, map_wc, center, px_per_m)
	var pool_c: PackedVector2Array = _clip_poly_to_circle(pool_poly, center, r_inner - 1.2)
	if pool_c.size() >= 3:
		canvas.draw_colored_polygon(pool_c, Color("#3F88B8"))
		_draw_poly_outline(canvas, pool_c, Color("#22567A"), 1.1)

	var wf_pt: Vector2 = center + (Vector2(72.0, -376.0) - map_wc) * px_per_m
	if wf_pt.distance_to(center) <= r_inner - 2.5:
		canvas.draw_circle(wf_pt, maxf(3.2, 4.5 * px_per_m), Color("#9CF6FF"))

	var pav_poly: PackedVector2Array = _rect_xz_to_screen_poly(42.0, 54.0, -370.0, -358.0, map_wc, center, px_per_m)
	var pav_c: PackedVector2Array = _clip_poly_to_circle(pav_poly, center, r_inner - 1.2)
	if pav_c.size() >= 3:
		canvas.draw_colored_polygon(pav_c, Color("#EAE0C8"))
		_draw_poly_outline(canvas, pav_c, Color("#6D5337"), 1.0)

	var tb_poly: PackedVector2Array = _segment_box_to_screen_poly(Vector2(28.0, -364.0), Vector2(42.4, -364.0), 4.0, map_wc, center, px_per_m)
	var tb_c: PackedVector2Array = _clip_poly_to_circle(tb_poly, center, r_inner - 1.2)
	if tb_c.size() >= 3:
		canvas.draw_colored_polygon(tb_c, Color("#B97A42"))
		_draw_poly_outline(canvas, tb_c, Color("#4D2F18"), 1.0)

	# 3. Zone 8 Amber Flower Terraces & Windmill
	for t_v: Variant in [
		[-78.0, -24.0, -396.0, -330.0, Color("#DFA347")],
		[-76.0, -34.0, -394.0, -344.0, Color("#EBBE5B")],
		[-72.0, -44.0, -392.0, -362.0, Color("#F5D576")],
	]:
		var ta: Array = t_v as Array
		var tp: PackedVector2Array = _rect_xz_to_screen_poly(float(ta[0]), float(ta[1]), float(ta[2]), float(ta[3]), map_wc, center, px_per_m)
		var tc: PackedVector2Array = _clip_poly_to_circle(tp, center, r_inner - 1.2)
		if tc.size() >= 3:
			canvas.draw_colored_polygon(tc, ta[4] as Color)
			_draw_poly_outline(canvas, tc, Color("#8D6D34"), 0.9)

	var wm_pt: Vector2 = center + (Vector2(-56.0, -382.0) - map_wc) * px_per_m
	var wm_r: float = clampf(4.6 * px_per_m, 4.0, 7.2)
	if wm_pt.distance_to(center) + wm_r <= r_inner - 1.5:
		canvas.draw_circle(wm_pt, wm_r, Color("#EFE0C0"))
		canvas.draw_arc(wm_pt, wm_r, 0.0, TAU, 16, Color("#4B321F"), 1.2, true)
		canvas.draw_circle(wm_pt, wm_r * 0.42, Color("#C45A36"))

	# 4. Central Road, Stairway, Cloudcliff Altar & North World Royal Road link
	var road_poly: PackedVector2Array = _segment_box_to_screen_poly(Vector2(0.0, -290.0), Vector2(0.0, -382.0), 8.2, map_wc, center, px_per_m)
	var road_c: PackedVector2Array = _clip_poly_to_circle(road_poly, center, r_inner + 0.2)
	if road_c.size() >= 3:
		canvas.draw_colored_polygon(road_c, Color("#F0DFBD"))
		_draw_poly_outline(canvas, road_c, Color("#7A5E3E"), 1.0)

	var north_link: PackedVector2Array = _segment_box_to_screen_poly(Vector2(0.0, -445.0), Vector2(0.0, -476.0), 14.0, map_wc, center, px_per_m)
	var north_c: PackedVector2Array = _clip_poly_to_circle(north_link, center, r_inner + 0.2)
	if north_c.size() >= 3:
		canvas.draw_colored_polygon(north_c, Color("#F0DFBD"))
		_draw_poly_outline(canvas, north_c, Color("#5E442A"), 1.1)

	var stair_poly: PackedVector2Array = _rect_xz_to_screen_poly(-8.0, 8.0, -408.0, -382.0, map_wc, center, px_per_m)
	var stair_c: PackedVector2Array = _clip_poly_to_circle(stair_poly, center, r_inner - 1.2)
	if stair_c.size() >= 3:
		canvas.draw_colored_polygon(stair_c, Color("#DFD1B4"))
		_draw_poly_outline(canvas, stair_c, Color("#73593D"), 1.0)

	var arena_c: Vector2 = center + (Vector2(0.0, -430.0) - map_wc) * px_per_m
	var arena_r: float = 22.0 * px_per_m
	if arena_c.distance_to(center) - arena_r <= r_inner:
		canvas.draw_circle(arena_c, arena_r, Color("#EDE0C4"))
		canvas.draw_arc(arena_c, arena_r, 0.0, TAU, 28, Color("#75583B"), 1.3, true)
		canvas.draw_arc(arena_c, arena_r * 0.52, 0.0, TAU, 20, Color("#B48C48"), 1.0, true)

	var camp_pt: Vector2 = center + (Vector2(-10.5, -314.0) - map_wc) * px_per_m
	if camp_pt.distance_to(center) <= r_inner - 3.0:
		canvas.draw_circle(camp_pt, 3.2, Color("#4A2210"))
		canvas.draw_circle(camp_pt, 2.2, Color("#FF8826"))
		canvas.draw_circle(camp_pt, 1.0, Color("#FFE875"))

	var arch_pt: Vector2 = center + (Vector2(0.0, -448.0) - map_wc) * px_per_m
	if arch_pt.distance_to(center) <= r_inner - 3.0:
		_draw_star_marker(canvas, arch_pt, clampf(5.4 * px_per_m, 4.8, 7.2), Color("#FFE169"), Color("#4A2B12"), Color("#3BD9E8"))


# ============================================================================
# New R39 Road Domains Static Bases (East Royal Road, West Forest Ave, North World Gate)
# ============================================================================

func _draw_east_road_static_base(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	var center: Vector2 = sz * 0.5
	var r_inner: float = sz.x * 0.362
	var map_wc: Vector2 = R39_EAST_ROAD_VIEW_CENTER
	var px_per_m: float = r_inner / R39_EAST_ROAD_VIEW_RADIUS_M

	canvas.draw_circle(center, r_inner + 1.0, Color("#6DA85C"))
	var band_p: PackedVector2Array = _rect_xz_to_screen_poly(70.0, 265.0, -42.0, 42.0, map_wc, center, px_per_m)
	var band_c: PackedVector2Array = _clip_poly_to_circle(band_p, center, r_inner + 0.2)
	if band_c.size() >= 3:
		canvas.draw_colored_polygon(band_c, Color("#80BA6C"))
		_draw_poly_outline(canvas, band_c, Color("#527B43"), 1.0)

	# Orchards
	for orch_v: Variant in [[112.0, 168.0, -32.0, -10.0], [116.0, 174.0, 10.0, 32.0]]:
		var oa: Array = orch_v as Array
		var op: PackedVector2Array = _rect_xz_to_screen_poly(float(oa[0]), float(oa[1]), float(oa[2]), float(oa[3]), map_wc, center, px_per_m)
		var oc: PackedVector2Array = _clip_poly_to_circle(op, center, r_inner - 1.2)
		if oc.size() >= 3:
			canvas.draw_colored_polygon(oc, Color("#579846"))
			_draw_poly_outline(canvas, oc, Color("#3B692D"), 1.0)

	# 14m Cobble Royal Road extending cleanly across full East domain
	var road_p: PackedVector2Array = _segment_box_to_screen_poly(Vector2(70.0, 0.0), Vector2(265.0, 0.0), 14.0, map_wc, center, px_per_m)
	var road_c: PackedVector2Array = _clip_poly_to_circle(road_p, center, r_inner + 0.2)
	if road_c.size() >= 3:
		canvas.draw_colored_polygon(road_c, Color("#F0DFBD"))
		_draw_poly_outline(canvas, road_c, Color("#5E442A"), 1.3)

	# Town East Gate Twin Towers
	for tz: float in [-7.2, 7.2]:
		var tp: Vector2 = center + (Vector2(89.5, tz) - map_wc) * px_per_m
		if tp.distance_to(center) <= r_inner - 2.0:
			canvas.draw_circle(tp, maxf(2.6, 2.8 * px_per_m), Color("#57412E"))
			canvas.draw_circle(tp, maxf(1.6, 1.8 * px_per_m), Color("#CDB897"))

	# Wayside Pavilion & Merchant Rest Camp
	var pav_p: PackedVector2Array = _rect_xz_to_screen_poly(143.0, 153.0, -18.0, -9.0, map_wc, center, px_per_m)
	var pav_c: PackedVector2Array = _clip_poly_to_circle(pav_p, center, r_inner - 1.2)
	if pav_c.size() >= 3:
		canvas.draw_colored_polygon(pav_c, Color("#D89E38"))
		_draw_poly_outline(canvas, pav_c, Color("#4D2F18"), 1.1)

	var camp_pt: Vector2 = center + (Vector2(188.0, 14.0) - map_wc) * px_per_m
	if camp_pt.distance_to(center) <= r_inner - 3.0:
		canvas.draw_circle(camp_pt, 3.2, Color("#4A2210"))
		canvas.draw_circle(camp_pt, 2.1, Color("#FF8826"))

	# East World Gatehouse Star
	var gate_pt: Vector2 = center + (Vector2(232.0, 0.0) - map_wc) * px_per_m
	if gate_pt.distance_to(center) <= r_inner - 2.5:
		_draw_star_marker(canvas, gate_pt, clampf(5.4 * px_per_m, 4.8, 7.2), Color("#FFE169"), Color("#4A2B12"), Color("#3BD9E8"))


func _draw_west_road_static_base(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	var center: Vector2 = sz * 0.5
	var r_inner: float = sz.x * 0.362
	var map_wc: Vector2 = R39_WEST_ROAD_VIEW_CENTER
	var px_per_m: float = r_inner / R39_WEST_ROAD_VIEW_RADIUS_M

	canvas.draw_circle(center, r_inner + 1.0, Color("#6DA85C"))
	var band_p: PackedVector2Array = _rect_xz_to_screen_poly(-265.0, -70.0, -42.0, 42.0, map_wc, center, px_per_m)
	var band_c: PackedVector2Array = _clip_poly_to_circle(band_p, center, r_inner + 0.2)
	if band_c.size() >= 3:
		canvas.draw_colored_polygon(band_c, Color("#7EB86A"))
		_draw_poly_outline(canvas, band_c, Color("#4E7740"), 1.0)

	# Birch & Pine Groves
	for gv: Array in [
		[Vector2(-132.0, -22.0), 12.0], [Vector2(-176.0, -24.0), 13.0],
		[Vector2(-148.0, 22.0), 12.0], [Vector2(-196.0, 22.0), 13.0],
	]:
		var gc: Vector2 = center + ((gv[0] as Vector2) - map_wc) * px_per_m
		var gr: float = float(gv[1]) * px_per_m
		if gc.distance_to(center) + gr <= r_inner - 1.5:
			canvas.draw_circle(gc, gr, Color(0.30, 0.58, 0.27, 0.68))

	# 14m Cobble Forest Avenue extending cleanly across full West domain
	var road_p: PackedVector2Array = _segment_box_to_screen_poly(Vector2(-70.0, 0.0), Vector2(-265.0, 0.0), 14.0, map_wc, center, px_per_m)
	var road_c: PackedVector2Array = _clip_poly_to_circle(road_p, center, r_inner + 0.2)
	if road_c.size() >= 3:
		canvas.draw_colored_polygon(road_c, Color("#F0DFBD"))
		_draw_poly_outline(canvas, road_c, Color("#5E442A"), 1.3)

	# Town West Gate Towers
	for tz: float in [-7.2, 7.2]:
		var tp: Vector2 = center + (Vector2(-89.5, tz) - map_wc) * px_per_m
		if tp.distance_to(center) <= r_inner - 2.0:
			canvas.draw_circle(tp, maxf(2.6, 2.8 * px_per_m), Color("#57412E"))
			canvas.draw_circle(tp, maxf(1.6, 1.8 * px_per_m), Color("#CDB897"))

	# Lumberjack Camp & Timber Shelter
	var sh_p: PackedVector2Array = _rect_xz_to_screen_poly(-152.0, -142.0, 10.0, 19.0, map_wc, center, px_per_m)
	var sh_c: PackedVector2Array = _clip_poly_to_circle(sh_p, center, r_inner - 1.2)
	if sh_c.size() >= 3:
		canvas.draw_colored_polygon(sh_c, Color("#B87B43"))
		_draw_poly_outline(canvas, sh_c, Color("#4D2F18"), 1.1)

	# West World Archway Star
	var gate_pt: Vector2 = center + (Vector2(-232.0, 0.0) - map_wc) * px_per_m
	if gate_pt.distance_to(center) <= r_inner - 2.5:
		_draw_star_marker(canvas, gate_pt, clampf(5.4 * px_per_m, 4.8, 7.2), Color("#FFE169"), Color("#4A2B12"), Color("#7CF58B"))


func _draw_north_world_static_base(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	var center: Vector2 = sz * 0.5
	var r_inner: float = sz.x * 0.362
	var map_wc: Vector2 = R39_NORTH_WORLD_VIEW_CENTER
	var px_per_m: float = r_inner / R39_NORTH_WORLD_VIEW_RADIUS_M

	canvas.draw_circle(center, r_inner + 1.0, Color("#6DA85C"))
	var band_p: PackedVector2Array = _rect_xz_to_screen_poly(-38.0, 38.0, -572.0, -400.0, map_wc, center, px_per_m)
	var band_c: PackedVector2Array = _clip_poly_to_circle(band_p, center, r_inner + 0.2)
	if band_c.size() >= 3:
		canvas.draw_colored_polygon(band_c, Color("#80BA6C"))
		_draw_poly_outline(canvas, band_c, Color("#527B43"), 1.0)

	var arena_c: Vector2 = center + (Vector2(0.0, -430.0) - map_wc) * px_per_m
	var arena_r: float = 22.0 * px_per_m
	if arena_c.distance_to(center) - arena_r <= r_inner:
		canvas.draw_circle(arena_c, arena_r, Color("#EDE0C4"))
		canvas.draw_arc(arena_c, arena_r, 0.0, TAU, 28, Color("#75583B"), 1.3, true)

	# 14m Far-World Royal Road
	var road_p: PackedVector2Array = _segment_box_to_screen_poly(Vector2(0.0, -445.0), Vector2(0.0, -572.0), 14.0, map_wc, center, px_per_m)
	var road_c: PackedVector2Array = _clip_poly_to_circle(road_p, center, r_inner + 0.2)
	if road_c.size() >= 3:
		canvas.draw_colored_polygon(road_c, Color("#F0DFBD"))
		_draw_poly_outline(canvas, road_c, Color("#5E442A"), 1.3)

	# Twin Triumphal Gate Towers
	for tx: float in [-9.2, 9.2]:
		var tp: Vector2 = center + (Vector2(tx, -462.0) - map_wc) * px_per_m
		if tp.distance_to(center) <= r_inner - 2.0:
			canvas.draw_circle(tp, maxf(2.8, 3.0 * px_per_m), Color("#57412E"))
			canvas.draw_circle(tp, maxf(1.8, 2.0 * px_per_m), Color("#CDB897"))

	# North World Gate Star
	var gate_pt: Vector2 = center + (Vector2(0.0, -516.0) - map_wc) * px_per_m
	if gate_pt.distance_to(center) <= r_inner - 2.5:
		_draw_star_marker(canvas, gate_pt, clampf(5.4 * px_per_m, 4.8, 7.2), Color("#FFE169"), Color("#4A2B12"), Color("#3BD9E8"))


# ============================================================================
# Diagnostics Gate Helper
# ============================================================================

func get_r39_hud_diagnostics() -> Dictionary:
	var d: Dictionary = get_r38_hud_diagnostics()
	d["minimap_domain"] = get_minimap_domain()
	d["east_road_static_drawn"] = _east_static_drawn
	d["west_road_static_drawn"] = _west_static_drawn
	d["north_world_static_drawn"] = _north_world_static_drawn
	d["gather_marker_count"] = _gather_markers.size()
	d["quest_waypoint_active"] = _quest_waypoint_active
	d["objective_text"] = _obj_lbl.text if _obj_lbl != null else ""
	d["quest_btn_visible"] = (_exp_quest_btn != null and _exp_quest_btn.visible)
	return d
