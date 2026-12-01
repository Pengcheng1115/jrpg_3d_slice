extends Control
class_name TownMinimapOverlay

## Parchment-styled top-right square minimap overlay for Round 18:
## Xenoblade 2 style 5-tier vertical main city (0 -> +5 -> +10 -> +16 -> +22m)
## surrounded by 4 square outer districts covering X, Z in [-128, +128]:
##   - East  (+54..+128): 3-tier terraced wheat farmland & 3 windmills
##   - West  (-128..-54): 3-tier ancient forest, waterfall, stream & moss ruins
##   - South (+54..+128): Caravan road, camp, stone harbor plaza, 3 piers & deep sea
##   - North (-128..-54): 3-tier highland pasture & watchpost lookout tower
## Renders static terrain/tiers/skybridges/icons into SubViewport (UPDATE_ONCE)
## and batches live chests + 30 NPC dots + player chevron in 1 triangle array.
## Toggled via [Tab].

const THEME_PATH := "res://assets/ui_round5/windbell_parchment_theme.tres"
const BASE_MAP_SIZE := Vector2(236.0, 236.0)

const WORLD_MIN_X := -128.0
const WORLD_MAX_X := 128.0
const WORLD_MIN_Z := -128.0
const WORLD_MAX_Z := 128.0

# Parchment, 5-tier elevation gradient & district palette
const COL_MAP_BG := Color("#EEDEB8")
const COL_MAP_BORDER := Color("#6B4C32")
const COL_DISTRICT_GRID := Color(0.45, 0.34, 0.22, 0.28)
const COL_MEADOW_BASE := Color("#C9D69E")
const COL_EAST_T1 := Color("#D8DF9C")
const COL_EAST_T2 := Color("#E0D285")
const COL_WHEAT_GOLD := Color("#E4B64B")
const COL_WEST_T1 := Color("#ABC38B")
const COL_WEST_T2 := Color("#91AF72")
const COL_WEST_CANOPY := Color("#5E864B")
const COL_WEST_RUINS := Color("#8B8F78")
const COL_NORTH_T1 := Color("#BDD192")
const COL_NORTH_T2 := Color("#A3BA79")
const COL_SEA_SHALLOW := Color("#5BB6B0")
const COL_SEA_DEEP := Color("#357D92")
const COL_HARBOR_STONE := Color("#D6C3A0")
const COL_ROAD_DIRT := Color("#C7A371")
const COL_PIER_WOOD := Color("#9A683F")
const COL_CANAL_WATER := Color("#50A9A2")
const COL_CANAL_BANK := Color("#7F6D5B")
const COL_WATERFALL_FOAM := Color("#DFFAF6")
const COL_BRIDGE_DECK := Color("#E4D2B4")

# 5-tier vertical city elevation palette (progressively richer warm gold-bronze upward)
const COL_TIER0_BASE := Color("#EADAC0")
const COL_TIER1_BASE := Color("#DBC195")
const COL_TIER1_EDGE := Color("#8B6F4E")
const COL_TIER2_BASE := Color("#CCA56E")
const COL_TIER2_EDGE := Color("#745637")
const COL_TIER3_BASE := Color("#BC8B4E")
const COL_TIER3_EDGE := Color("#5F4228")
const COL_TIER4_BASE := Color("#A67138")
const COL_TIER4_EDGE := Color("#4A301A")
const COL_SKYBRIDGE_LINE := Color("#F6E3B6")
const COL_STAIR_DECK := Color("#F4E6CA")
const COL_STAIR_TICK := Color("#72563A")
const COL_CITY_WALL := Color("#5C4432")
const COL_GATE_ARCH := Color("#C98E3A")
const COL_LIFT_CYAN := Color("#36DCC4")
const COL_LIFT_RIM := Color("#164E4A")
const COL_CHEST_GOLD := Color("#F5C23B")
const COL_CHEST_OPENED := Color("#918166")
const COL_CHEST_RIM := Color("#4C2D12")
const COL_OPEN_WORKSHOP := Color("#2B8F82")
const COL_TEXT_INK := Color("#3B2616")
const COL_PLAYER_FILL := Color("#DC3F2C")
const COL_PLAYER_RIM := Color("#FFF6DA")

const HALL_STYLE_BY_ID := {
	"weapon_smith_shop": {"short": "武器", "color": Color("#D64F38"), "offset": Vector2(-14.0, -7.0)},
	"item_alchemy_shop": {"short": "炼金", "color": Color("#289D8D"), "offset": Vector2(-12.0, 12.0)},
	"tavern_inn": {"short": "酒馆", "color": Color("#D98A2B"), "offset": Vector2(-10.0, -13.0)},
	"adventurer_guild_hq": {"short": "公会", "color": Color("#3C6EB8"), "offset": Vector2(6.0, -10.0)},
	"manor_clocktower": {"short": "官邸", "color": Color("#8457AC"), "offset": Vector2(-14.0, -14.0)},
	"grand_cathedral": {"short": "圣堂", "color": Color("#E2BC44"), "offset": Vector2(6.0, -6.0)},
}

var _panel: PanelContainer = null
var _vbox: VBoxContainer = null
var _title_lbl: Label = null
var _hint_lbl: Label = null
var _canvas: _MinimapCanvas = null
var _static_vp: SubViewport = null
var _static_canvas: _StaticMapCanvas = null
var _static_dirty: bool = true

var _player_pos: Vector3 = Vector3(0.0, 0.0, 47.0)
var _player_yaw: float = PI
var _ui_scale: float = 1.25
var _minimap_visible: bool = true
var _suppressed_by_interior: bool = false

var _city_half_extent: float = 54.0
var _sea_coast_z: float = 100.0

var _city_wall_poly: Array[Vector2] = [
	Vector2(54.0, 54.0), Vector2(54.0, -54.0), Vector2(-54.0, -54.0), Vector2(-54.0, 54.0),
]

var _west_canal_pts: Array[Vector2] = [
	Vector2(-66.0, -16.0), Vector2(-36.0, -16.0), Vector2(-36.0, 100.5),
]
var _east_canal_pts: Array[Vector2] = [
	Vector2(38.0, 18.0), Vector2(38.0, 100.5),
]

var _north_road_pts: Array[Vector2] = [
	Vector2(0.0, -54.0), Vector2(0.0, -104.0),
]
var _east_road_pts: Array[Vector2] = [
	Vector2(54.0, 0.0), Vector2(118.0, 0.0),
]
var _west_road_pts: Array[Vector2] = [
	Vector2(-54.0, 0.0), Vector2(-82.0, 0.0), Vector2(-101.0, 6.0), Vector2(-118.0, 6.0),
]
var _south_road_pts: Array[Vector2] = [
	Vector2(0.0, 54.0), Vector2(0.0, 99.5),
]

var _bridge_specs: Array[Dictionary] = [
	{"name": "WestCanalNorthBridge", "pos": Vector3(-36.0, 0.0, -1.0), "yaw_deg": 90.0},
	{"name": "WestCanalSouthBridge", "pos": Vector3(-36.0, 0.0, 26.0), "yaw_deg": 90.0},
	{"name": "EastCanalBridge", "pos": Vector3(38.0, 0.0, 25.0), "yaw_deg": 90.0},
	{"name": "WestForestStreamBridge", "pos": Vector3(-86.0, 0.0, 0.0), "yaw_deg": 90.0},
]

var _terrace_rects: Array[Dictionary] = [
	{"name": "T1_WestCommercialWing", "rect": Rect2(-34.0, -14.0, 20.6, 27.0), "tier": 1, "y": 5.0},
	{"name": "T1_EastCommercialWing", "rect": Rect2(13.4, -14.0, 20.6, 27.0), "tier": 1, "y": 5.0},
	{"name": "T1_SouthRingPromenadeBridge", "rect": Rect2(-13.4, 8.0, 26.8, 5.0), "tier": 1, "y": 5.0},
	{"name": "T2_WestManorClocktowerPlaza", "rect": Rect2(-48.0, -10.0, 14.0, 20.0), "tier": 2, "y": 10.0},
	{"name": "T2_EastGuildPlaza", "rect": Rect2(34.0, -10.0, 14.0, 20.0), "tier": 2, "y": 10.0},
	{"name": "T2_CentralWindbellPlaza", "rect": Rect2(-10.2, -12.0, 20.4, 18.0), "tier": 2, "y": 10.0},
	{"name": "T3_SacredSanctuaryTerrace", "rect": Rect2(-20.0, -38.0, 42.0, 15.0), "tier": 3, "y": 16.0},
	{"name": "T4_CrownWindmillSkyDeck", "rect": Rect2(-42.0, -42.0, 13.5, 20.0), "tier": 4, "y": 22.0},
]

var _skybridge_rects: Array[Dictionary] = [
	{"name": "T1_SouthRingPromenadeBridge", "rect": Rect2(-13.4, 8.0, 26.8, 5.0), "tier": 1, "y": 5.0},
	{"name": "T2_WestOverpassSkybridge", "rect": Rect2(-34.0, -2.5, 23.8, 4.5), "tier": 2, "y": 10.0},
	{"name": "T2_EastOverpassSkybridge", "rect": Rect2(10.2, -2.5, 23.8, 4.5), "tier": 2, "y": 10.0},
	{"name": "T2_NWLiftSkybridgeSpur", "rect": Rect2(-23.8, -19.4, 3.6, 16.9), "tier": 2, "y": 10.0},
	{"name": "T3_UpperLiftBoardingSpur", "rect": Rect2(-20.4, -23.2, 3.0, 4.0), "tier": 3, "y": 16.0},
	{"name": "T4_GlideLaunchSkyPier", "rect": Rect2(-28.5, -25.5, 4.9, 8.7), "tier": 4, "y": 22.0},
]

var _stair_segments: Array[Dictionary] = [
	{"pts": [Vector2(8.0, 20.5), Vector2(13.0, 20.5)], "width": 3.8},
	{"pts": [Vector2(15.5, 18.4), Vector2(15.5, 13.0)], "width": 3.8},
	{"pts": [Vector2(-8.0, 20.5), Vector2(-13.0, 20.5)], "width": 3.8},
	{"pts": [Vector2(-15.5, 18.4), Vector2(-15.5, 13.0)], "width": 3.8},
	{"pts": [Vector2(25.6, 9.1), Vector2(20.6, 9.1)], "width": 3.6},
	{"pts": [Vector2(18.6, 7.0), Vector2(18.6, 2.0)], "width": 3.6},
	{"pts": [Vector2(-25.6, 9.1), Vector2(-20.6, 9.1)], "width": 3.6},
	{"pts": [Vector2(-18.6, 7.0), Vector2(-18.6, 2.0)], "width": 3.6},
	{"pts": [Vector2(0.0, -10.5), Vector2(0.0, -15.5)], "width": 4.6},
	{"pts": [Vector2(0.0, -18.0), Vector2(0.0, -23.0)], "width": 4.6},
	{"pts": [Vector2(-12.5, -33.0), Vector2(-18.0, -33.0)], "width": 3.8},
	{"pts": [Vector2(-23.0, -33.0), Vector2(-28.5, -33.0)], "width": 3.8},
	{"pts": [Vector2(75.0, 0.0), Vector2(81.0, 0.0)], "width": 4.2},
	{"pts": [Vector2(101.0, 0.0), Vector2(107.0, 0.0)], "width": 4.2},
	{"pts": [Vector2(-75.0, 0.0), Vector2(-82.0, 0.0)], "width": 4.2},
	{"pts": [Vector2(-101.0, 6.0), Vector2(-108.0, 6.0)], "width": 4.2},
	{"pts": [Vector2(0.0, -75.0), Vector2(0.0, -83.0)], "width": 4.8},
	{"pts": [Vector2(0.0, -96.0), Vector2(0.0, -104.0)], "width": 4.8},
]

var _interior_door_markers: Array[Dictionary] = [
	{"interior_id": "weapon_smith_shop", "pos": Vector3(-20.0, 0.0, 26.0)},
	{"interior_id": "item_alchemy_shop", "pos": Vector3(28.0, 5.0, -4.0)},
	{"interior_id": "tavern_inn", "pos": Vector3(-26.5, 5.0, -3.0)},
	{"interior_id": "adventurer_guild_hq", "pos": Vector3(43.0, 10.0, -0.5)},
	{"interior_id": "manor_clocktower", "pos": Vector3(-43.0, 10.0, -2.5)},
	{"interior_id": "grand_cathedral", "pos": Vector3(9.5, 16.0, -32.5)},
]

var _outdoor_lifts: Array[Dictionary] = [
	{"id": "city_lift_lower", "pos": Vector3(11.8, 0.0, -5.5), "label": "东升降"},
	{"id": "city_lift_upper", "pos": Vector3(-22.0, 10.0, -21.0), "label": "西升降"},
]

var _windmills: Array[Vector2] = [
	Vector2(-37.5, -36.5),
	Vector2(111.5, -18.0),
	Vector2(111.5, 18.0),
	Vector2(90.0, 24.0),
	Vector2(-24.0, -86.0),
	Vector2(24.0, -86.0),
]

var _farm_buildings: Array[Dictionary] = [
	{"name": "东区农舍甲", "pos": Vector3(70.0, 0.0, -16.0), "kind": "bg_cottage_vox"},
	{"name": "东区粮仓甲", "pos": Vector3(88.0, 2.5, -26.0), "kind": "granary_mill_vox"},
	{"name": "东区农舍乙", "pos": Vector3(70.0, 0.0, 18.0), "kind": "bg_cottage_vox"},
	{"name": "东区粮仓乙", "pos": Vector3(92.0, 2.5, 14.0), "kind": "granary_mill_vox"},
]

var _wheat_patch_centers: Array[Vector2] = [
	Vector2(69.0, -34.0), Vector2(69.0, 34.0),
	Vector2(90.5, -14.0), Vector2(90.5, 36.0),
	Vector2(114.0, -34.0), Vector2(114.0, 34.0),
]

var _open_workshops: Array[Dictionary] = [
	{"id": "open_bakery_courtyard", "short_label": "面包", "pos": Vector3(25.6, 0.0, 22.8)},
]

var _landmarks: Array[Dictionary] = []
var _chest_dots: Array[Dictionary] = [
	{"id": "chest_east_wheat", "pos": Vector3(117.5, 5.0, 2.0), "opened": false},
	{"id": "chest_west_ruins", "pos": Vector3(-118.5, 6.0, 6.0), "opened": false},
	{"id": "chest_south_pier", "pos": Vector3(22.0, 0.04, 119.5), "opened": false},
	{"id": "chest_north_watchpost", "pos": Vector3(0.0, 11.5, -119.0), "opened": false},
	{"id": "chest_city_t1_alcove", "pos": Vector3(31.5, 5.0, -12.0), "opened": false},
	{"id": "chest_city_t2_plaza", "pos": Vector3(-46.5, 10.0, 8.2), "opened": false},
	{"id": "chest_city_t3_sanctum", "pos": Vector3(19.5, 16.0, -36.0), "opened": false},
	{"id": "chest_city_t4_crown", "pos": Vector3(-40.2, 22.0, -24.2), "opened": false},
]
var _npc_dots: Array[Dictionary] = []


class _StaticMapCanvas extends Control:
	var owner_overlay: TownMinimapOverlay = null

	func _draw() -> void:
		if owner_overlay != null:
			owner_overlay._draw_static_map_contents(self)


class _MinimapCanvas extends Control:
	var owner_overlay: TownMinimapOverlay = null

	func _draw() -> void:
		if owner_overlay != null:
			owner_overlay._draw_map_contents(self)


func _init() -> void:
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		if gs.get("ui_scale") != null:
			_ui_scale = clampf(float(gs.get("ui_scale")), 0.8, 1.8)
		if gs.has_signal("ui_scale_changed") and not gs.is_connected("ui_scale_changed", Callable(self, "_on_ui_scale_changed")):
			gs.connect("ui_scale_changed", Callable(self, "_on_ui_scale_changed"))
	_build_ui()
	_apply_layout()


func _on_ui_scale_changed(new_scale: float) -> void:
	_ui_scale = clampf(new_scale, 0.8, 1.8)
	_apply_layout()


func _get_ui_scale() -> float:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.get("ui_scale") != null:
		_ui_scale = clampf(float(gs.get("ui_scale")), 0.8, 1.8)
	return _ui_scale


func _build_ui() -> void:
	if _panel != null:
		return

	if theme == null:
		var gs := get_node_or_null("/root/GameState")
		if gs != null and gs.get("ui_theme") is Theme:
			theme = gs.get("ui_theme") as Theme
		elif ResourceLoader.exists(THEME_PATH):
			theme = ResourceLoader.load(THEME_PATH) as Theme

	_panel = PanelContainer.new()
	_panel.name = "MinimapParchmentPanel"
	_panel.theme_type_variation = &"ParchmentCompact"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)

	_vbox = VBoxContainer.new()
	_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_vbox)

	var hdr := HBoxContainer.new()
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vbox.add_child(hdr)

	_title_lbl = Label.new()
	_title_lbl.theme_type_variation = &"TitleLabel"
	_title_lbl.text = "晨风立体城邦舆图"
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_color_override("font_color", Color("#5E3415"))
	hdr.add_child(_title_lbl)

	_hint_lbl = Label.new()
	_hint_lbl.theme_type_variation = &"HintLabel"
	_hint_lbl.text = "[Tab]"
	_hint_lbl.add_theme_color_override("font_color", Color("#7A4B1E"))
	hdr.add_child(_hint_lbl)

	_canvas = _MinimapCanvas.new()
	_canvas.name = "MinimapCanvas"
	_canvas.owner_overlay = self
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vbox.add_child(_canvas)

	_static_vp = SubViewport.new()
	_static_vp.name = "MinimapStaticBakeViewport"
	_static_vp.transparent_bg = false
	_static_vp.disable_3d = true
	_static_vp.gui_disable_input = true
	_static_vp.snap_2d_transforms_to_pixel = true
	_static_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_static_vp)

	_static_canvas = _StaticMapCanvas.new()
	_static_canvas.name = "MinimapStaticCanvas"
	_static_canvas.owner_overlay = self
	_static_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_static_vp.add_child(_static_canvas)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and visible and _static_dirty:
		_refresh_static_cache_now()


func _invalidate_static_cache() -> void:
	_static_dirty = true
	_refresh_static_cache_now()
	if _canvas != null:
		_canvas.queue_redraw()


func _refresh_static_cache_now() -> void:
	if _static_vp == null or _static_canvas == null or _canvas == null:
		return
	var map_sz := _canvas.size
	if map_sz.x < 16.0 or map_sz.y < 16.0:
		map_sz = _canvas.custom_minimum_size
	if map_sz.x < 16.0 or map_sz.y < 16.0:
		return
	var vp_sz := Vector2i(maxi(16, roundi(map_sz.x)), maxi(16, roundi(map_sz.y)))
	if _static_vp.size != vp_sz:
		_static_vp.size = vp_sz
	_static_canvas.custom_minimum_size = Vector2(vp_sz)
	_static_canvas.size = Vector2(vp_sz)
	_static_canvas.queue_redraw()
	_static_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_static_dirty = false


func _apply_layout() -> void:
	if _panel == null or _canvas == null:
		return
	var sc := _get_ui_scale()
	var map_sc := clampf(sc, 0.85, 1.24)
	var map_sz := BASE_MAP_SIZE * map_sc

	_canvas.custom_minimum_size = map_sz
	_canvas.size = map_sz
	if _vbox != null:
		_vbox.add_theme_constant_override("separation", roundi(5.0 * map_sc))
	if _title_lbl != null:
		_title_lbl.add_theme_font_size_override("font_size", roundi(15.0 * map_sc))
	if _hint_lbl != null:
		_hint_lbl.add_theme_font_size_override("font_size", roundi(12.0 * map_sc))

	_panel.reset_size()
	var p_sz := _panel.get_combined_minimum_size()
	var audio_btn_h := roundi(40.0 * sc)
	var top_y := 22.0 + float(audio_btn_h) + 12.0
	var right_margin := 28.0

	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -(p_sz.x + right_margin)
	offset_right = -right_margin
	offset_top = top_y
	offset_bottom = top_y + p_sz.y
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_invalidate_static_cache()


func set_player_state(world_pos: Vector3, yaw_rad: float) -> void:
	_player_pos = world_pos
	_player_yaw = yaw_rad
	if visible and _canvas != null:
		_canvas.queue_redraw()


func set_landmarks(items: Array[Dictionary]) -> void:
	_landmarks = _extract_dict_array(items)
	_invalidate_static_cache()


func set_npcs(npc_dots: Array[Dictionary]) -> void:
	_npc_dots = _extract_dict_array(npc_dots)
	if visible and _canvas != null:
		_canvas.queue_redraw()


func set_chests(chests: Array[Dictionary]) -> void:
	_chest_dots = _extract_dict_array(chests)
	if visible and _canvas != null:
		_canvas.queue_redraw()


func set_geometry_meta(_canal_rect: Rect2, _bridge_pos: Vector3, _terrace_rect: Rect2) -> void:
	_invalidate_static_cache()


func set_town_layout_meta(meta: Dictionary) -> void:
	if meta.has("city_half_extent"):
		_city_half_extent = float(meta["city_half_extent"])
	if meta.has("sea_coast_z"):
		_sea_coast_z = float(meta["sea_coast_z"])
	if meta.has("city_wall_vertices") and meta["city_wall_vertices"] is Array:
		var pts := _extract_vec2_array(meta["city_wall_vertices"] as Array)
		if pts.size() >= 3:
			_city_wall_poly = pts
	if meta.has("west_canal_points") and meta["west_canal_points"] is Array:
		var wc := _extract_vec2_array(meta["west_canal_points"] as Array)
		if wc.size() >= 2:
			_west_canal_pts = wc
	if meta.has("east_canal_points") and meta["east_canal_points"] is Array:
		var ec := _extract_vec2_array(meta["east_canal_points"] as Array)
		if ec.size() >= 2:
			_east_canal_pts = ec
	if meta.has("north_road_points") and meta["north_road_points"] is Array:
		var nr := _extract_vec2_array(meta["north_road_points"] as Array)
		if nr.size() >= 2:
			_north_road_pts = nr
	if meta.has("east_road_points") and meta["east_road_points"] is Array:
		var er := _extract_vec2_array(meta["east_road_points"] as Array)
		if er.size() >= 2:
			_east_road_pts = er
	if meta.has("west_road_points") and meta["west_road_points"] is Array:
		var wr := _extract_vec2_array(meta["west_road_points"] as Array)
		if wr.size() >= 2:
			_west_road_pts = wr
	if meta.has("south_road_points") and meta["south_road_points"] is Array:
		var sr := _extract_vec2_array(meta["south_road_points"] as Array)
		if sr.size() >= 2:
			_south_road_pts = sr
	if meta.has("bridge_specs") and meta["bridge_specs"] is Array:
		_bridge_specs = _extract_dict_array(meta["bridge_specs"] as Array)
	if meta.has("terrace_rects") and meta["terrace_rects"] is Array:
		_terrace_rects = _extract_dict_array(meta["terrace_rects"] as Array)
	if meta.has("skybridge_rects") and meta["skybridge_rects"] is Array:
		_skybridge_rects = _extract_dict_array(meta["skybridge_rects"] as Array)
	if meta.has("stair_specs") and meta["stair_specs"] is Array:
		var parsed_stairs: Array[Dictionary] = []
		for ss_v in (meta["stair_specs"] as Array):
			if ss_v is Dictionary:
				var ss := ss_v as Dictionary
				if ss.has("pts"):
					parsed_stairs.append(ss.duplicate(true))
		if not parsed_stairs.is_empty():
			_stair_segments = parsed_stairs
	if meta.has("interior_doors") and meta["interior_doors"] is Array:
		var parsed_doors: Array[Dictionary] = []
		for id_v in (meta["interior_doors"] as Array):
			if id_v is Dictionary:
				var dd := id_v as Dictionary
				parsed_doors.append({
					"interior_id": str(dd.get("interior_id", "")),
					"pos": dd.get("door_pos", Vector3.ZERO),
				})
		if not parsed_doors.is_empty():
			_interior_door_markers = parsed_doors
	if meta.has("open_workshops") and meta["open_workshops"] is Array:
		_open_workshops = _extract_dict_array(meta["open_workshops"] as Array)
	if meta.has("outdoor_lifts") and meta["outdoor_lifts"] is Array:
		_outdoor_lifts = _extract_dict_array(meta["outdoor_lifts"] as Array)
	if meta.has("outdoor_chests") and meta["outdoor_chests"] is Array:
		_chest_dots = _extract_dict_array(meta["outdoor_chests"] as Array)
	if meta.has("windmills") and meta["windmills"] is Array:
		var wms := _extract_vec2_array(meta["windmills"] as Array)
		if not wms.is_empty():
			_windmills = wms
	if meta.has("farm_buildings") and meta["farm_buildings"] is Array:
		_farm_buildings = _extract_dict_array(meta["farm_buildings"] as Array)
	if meta.has("wheat_patches") and meta["wheat_patches"] is Array:
		var wp := _extract_vec2_array(meta["wheat_patches"] as Array)
		if not wp.is_empty():
			_wheat_patch_centers = wp
	_invalidate_static_cache()


func _extract_vec2_array(src: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for v in src:
		if v is Vector2:
			out.append(v as Vector2)
	return out


func _extract_dict_array(src: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for v in src:
		if v is Dictionary:
			out.append((v as Dictionary).duplicate(true))
	return out


func toggle_minimap() -> bool:
	set_minimap_visible(not _minimap_visible)
	return _minimap_visible


func set_minimap_visible(vis: bool) -> void:
	_minimap_visible = vis
	visible = vis and not _suppressed_by_interior
	if visible and _canvas != null:
		if _static_dirty:
			_refresh_static_cache_now()
		_canvas.queue_redraw()


func set_interior_suppressed(suppressed: bool) -> void:
	_suppressed_by_interior = suppressed
	visible = _minimap_visible and not _suppressed_by_interior
	if visible and _canvas != null:
		if _static_dirty:
			_refresh_static_cache_now()
		_canvas.queue_redraw()


func is_minimap_visible() -> bool:
	return _minimap_visible


func _w2m(wx: float, wz: float, sz: Vector2) -> Vector2:
	var u := (wx - WORLD_MIN_X) / (WORLD_MAX_X - WORLD_MIN_X)
	var v := (wz - WORLD_MIN_Z) / (WORLD_MAX_Z - WORLD_MIN_Z)
	return Vector2(clampf(u, 0.0, 1.0) * sz.x, clampf(v, 0.0, 1.0) * sz.y)


func _rect_w2m(r: Rect2, sz: Vector2) -> Rect2:
	var tl := _w2m(r.position.x, r.position.y, sz)
	var br := _w2m(r.end.x, r.end.y, sz)
	return Rect2(tl, br - tl)


func _poly_w2m(pts: Array, sz: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		if p is Vector2:
			var pv := p as Vector2
			out.append(_w2m(pv.x, pv.y, sz))
	return out


func _draw_world_polyline(c: CanvasItem, pts: Array[Vector2], col: Color, width_m: float, sz: Vector2) -> void:
	if pts.size() < 2:
		return
	var px_per_m := sz.x / (WORLD_MAX_X - WORLD_MIN_X)
	var pw := maxf(1.5, width_m * px_per_m)
	var m_pts := _poly_w2m(pts, sz)
	c.draw_polyline(m_pts, col, pw, true)


func _draw_stair_glyph(c: CanvasItem, pts: Array, width_m: float, sz: Vector2) -> void:
	if pts.size() < 2:
		return
	var hw := width_m * 0.5
	for si in range(pts.size() - 1):
		if not (pts[si] is Vector2 and pts[si + 1] is Vector2):
			continue
		var a := pts[si] as Vector2
		var b := pts[si + 1] as Vector2
		var dir := (b - a).normalized()
		var nrm := Vector2(-dir.y, dir.x) * hw
		var quad := PackedVector2Array([
			_w2m(a.x - nrm.x, a.y - nrm.y, sz),
			_w2m(a.x + nrm.x, a.y + nrm.y, sz),
			_w2m(b.x + nrm.x, b.y + nrm.y, sz),
			_w2m(b.x - nrm.x, b.y - nrm.y, sz),
		])
		c.draw_colored_polygon(quad, COL_STAIR_DECK)
		c.draw_polyline(PackedVector2Array([quad[0], quad[1], quad[2], quad[3], quad[0]]), COL_STAIR_TICK, 1.1, true)
		var ticks := 4
		for ti in range(1, ticks):
			var p_mid := a.lerp(b, float(ti) / float(ticks))
			var ta := _w2m(p_mid.x - nrm.x * 0.85, p_mid.y - nrm.y * 0.85, sz)
			var tb := _w2m(p_mid.x + nrm.x * 0.85, p_mid.y + nrm.y * 0.85, sz)
			c.draw_line(ta, tb, COL_STAIR_TICK, 1.0, true)


func _draw_windmill_symbol(c: CanvasItem, center: Vector2, r_px: float, fill_col: Color) -> void:
	c.draw_circle(center, r_px * 0.72, fill_col)
	c.draw_arc(center, r_px * 0.72, 0.0, TAU, 10, Color("#4D2315"), 1.0, true)
	var b := r_px * 1.45
	for ang_deg in [45.0, 135.0]:
		var d := Vector2(cos(deg_to_rad(ang_deg)), sin(deg_to_rad(ang_deg))) * b
		c.draw_line(center - d, center + d, Color("#5E2918"), 1.35, true)


func _draw_text_halo(c: CanvasItem, font: Font, pos: Vector2, text: String, font_size: int, fill_col: Color) -> void:
	if font == null or text.is_empty():
		return
	var halo_col := Color(0.96, 0.91, 0.79, 0.90)
	for off in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
		c.draw_string(font, pos + off, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, halo_col)
	c.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, fill_col)


func _draw_static_map_contents(c: CanvasItem) -> void:
	var sz := _static_canvas.size
	if sz.x < 16.0 or sz.y < 16.0:
		return

	var sc := _get_ui_scale()
	var px_per_m := sz.x / (WORLD_MAX_X - WORLD_MIN_X)

	# 1. Outer meadow parchment base across full [-128, +128] square
	c.draw_rect(Rect2(Vector2.ZERO, sz), COL_MEADOW_BASE)

	# 2. Four Square Outer Districts
	# East District (X in [+54, +126], 3 terraced wheat farmland levels)
	c.draw_rect(_rect_w2m(Rect2(78.0, -54.0, 48.0, 108.0), sz), COL_EAST_T1)
	c.draw_rect(_rect_w2m(Rect2(104.0, -54.0, 22.0, 108.0), sz), COL_EAST_T2)
	for wc in _wheat_patch_centers:
		c.draw_rect(_rect_w2m(Rect2(wc.x - 8.5, wc.y - 10.0, 17.0, 20.0), sz), COL_WHEAT_GOLD)

	# West District (X in [-126, -54], 3 forest mountain levels + ancient ruins + waterfall stream)
	c.draw_rect(_rect_w2m(Rect2(-126.0, -54.0, 48.0, 108.0), sz), COL_WEST_T1)
	c.draw_rect(_rect_w2m(Rect2(-126.0, -54.0, 22.0, 108.0), sz), COL_WEST_T2)
	# Ancient mossy ruins clearing
	c.draw_rect(_rect_w2m(Rect2(-123.0, -6.0, 14.0, 24.0), sz), COL_WEST_RUINS)
	# Forest trees foliage dots (subtle canopy patches)
	for tp in [
		Vector2(-70, -34), Vector2(-72, 26), Vector2(-94, -30), Vector2(-95, 32),
		Vector2(-115, -36), Vector2(-114, 34), Vector2(-64, -12), Vector2(-90, 14),
	]:
		c.draw_circle(_w2m(tp.x, tp.y, sz), maxf(3.0, 4.8 * px_per_m), COL_WEST_CANOPY)
	# Waterfall + forest stream flowing East into West Canal
	_draw_world_polyline(c, [Vector2(-106.0, -16.0), Vector2(-66.0, -16.0)], COL_CANAL_WATER, 4.2, sz)
	c.draw_circle(_w2m(-105.0, -16.0, sz), maxf(2.6, 3.2 * px_per_m), COL_WATERFALL_FOAM)

	# North District (Z in [-126, -54], 3 highland grass steps + stone watchpost fortress)
	c.draw_rect(_rect_w2m(Rect2(-54.0, -126.0, 108.0, 48.0), sz), COL_NORTH_T1)
	c.draw_rect(_rect_w2m(Rect2(-54.0, -126.0, 108.0, 26.0), sz), COL_NORTH_T2)
	# North Watchpost Fortress
	var wp_rect := _rect_w2m(Rect2(-14.0, -122.0, 28.0, 18.0), sz)
	c.draw_rect(wp_rect, Color("#9F917A"))
	c.draw_rect(wp_rect, COL_CITY_WALL, false, 1.3)

	# South District (Z in [+54, +128], harbor plaza + 3 piers + shallow & deep ocean)
	c.draw_rect(_rect_w2m(Rect2(-128.0, _sea_coast_z, 256.0, 128.0 - _sea_coast_z), sz), COL_SEA_SHALLOW)
	c.draw_rect(_rect_w2m(Rect2(-128.0, 118.0, 256.0, 10.0), sz), COL_SEA_DEEP)
	# South caravan camp + stone quay plaza
	c.draw_rect(_rect_w2m(Rect2(-28.0, 66.0, 18.0, 14.0), sz), Color("#D4AF7A"))
	c.draw_rect(_rect_w2m(Rect2(-34.0, 94.0, 68.0, 9.0), sz), COL_HARBOR_STONE)
	c.draw_line(_w2m(-128.0, _sea_coast_z, sz), _w2m(128.0, _sea_coast_z, sz), Color("#7A6852"), 1.3, true)
	# 3 parallel harbor piers + moored boats
	for pier_x in [-22.0, 0.0, 22.0]:
		var pr := _rect_w2m(Rect2(pier_x - 2.0, 100.0, 4.0, 22.0), sz)
		c.draw_rect(pr, COL_PIER_WOOD)
		c.draw_rect(pr, Color("#4D2E18"), false, 0.9)
	for bx in [-13.0, 13.0]:
		var bp := _w2m(bx, 113.0, sz)
		c.draw_colored_polygon(PackedVector2Array([
			bp + Vector2(-4.0, 1.0), bp + Vector2(4.0, 1.0), bp + Vector2(2.6, 3.5), bp + Vector2(-2.6, 3.5),
		]), Color("#8C5530"))

	# Subtle square quadrant dividing guide lines at +/-54
	for vx in [-_city_half_extent, _city_half_extent]:
		c.draw_line(_w2m(vx, -128.0, sz), _w2m(vx, _sea_coast_z, sz), COL_DISTRICT_GRID, 1.0)
	for vz in [-_city_half_extent, _city_half_extent]:
		c.draw_line(_w2m(-128.0, vz, sz), _w2m(128.0, vz, sz), COL_DISTRICT_GRID, 1.0)

	# 3. Four Cardinal Outer Roads
	_draw_world_polyline(c, _north_road_pts, COL_ROAD_DIRT, 6.0, sz)
	_draw_world_polyline(c, _east_road_pts, COL_ROAD_DIRT, 5.4, sz)
	_draw_world_polyline(c, _west_road_pts, COL_ROAD_DIRT, 5.4, sz)
	_draw_world_polyline(c, _south_road_pts, COL_ROAD_DIRT, 7.6, sz)

	# East farmhouses & granaries
	for fb in _farm_buildings:
		var fp: Vector3 = fb.get("pos", Vector3.ZERO) as Vector3
		var fmp := _w2m(fp.x, fp.z, sz)
		var is_gran := str(fb.get("kind", "")).find("granary") >= 0
		var bcol := Color("#9A7550") if is_gran else Color("#C4583B")
		c.draw_rect(Rect2(fmp - Vector2(2.6, 2.2), Vector2(5.2, 4.4)), bcol)
		c.draw_rect(Rect2(fmp - Vector2(2.6, 2.2), Vector2(5.2, 4.4)), Color("#4C2B16"), false, 0.9)

	# 4. Centered Main City Base (T0 = 0.0m) + City Walls + 4 Corner Bastions + Gates
	var city_poly := _poly_w2m(_city_wall_poly, sz)
	if city_poly.size() >= 3:
		c.draw_colored_polygon(city_poly, COL_TIER0_BASE)

	# City-internal cross avenues (dashed centerline under skybridges)
	_draw_world_polyline(c, [Vector2(0.0, -54.0), Vector2(0.0, 54.0)], COL_ROAD_DIRT, 7.2, sz)
	_draw_world_polyline(c, [Vector2(-54.0, 0.0), Vector2(54.0, 0.0)], COL_ROAD_DIRT, 6.2, sz)

	# West & East Canals (recessed water inside city & draining south into sea)
	_draw_world_polyline(c, _west_canal_pts, COL_CANAL_BANK, 5.0, sz)
	_draw_world_polyline(c, _west_canal_pts, COL_CANAL_WATER, 3.4, sz)
	_draw_world_polyline(c, _east_canal_pts, COL_CANAL_BANK, 4.8, sz)
	_draw_world_polyline(c, _east_canal_pts, COL_CANAL_WATER, 3.2, sz)

	# Canal & Forest Bridges
	for bs in _bridge_specs:
		var bp: Vector3 = bs.get("pos", Vector3.ZERO) as Vector3
		var yaw_r := deg_to_rad(float(bs.get("yaw_deg", 0.0)))
		var fwd := Vector2(sin(yaw_r), cos(yaw_r)) * 2.2
		var rgt := Vector2(cos(yaw_r), -sin(yaw_r)) * 3.1
		var bquad := PackedVector2Array([
			_w2m(bp.x - fwd.x - rgt.x, bp.z - fwd.y - rgt.y, sz),
			_w2m(bp.x - fwd.x + rgt.x, bp.z - fwd.y + rgt.y, sz),
			_w2m(bp.x + fwd.x + rgt.x, bp.z + fwd.y + rgt.y, sz),
			_w2m(bp.x + fwd.x - rgt.x, bp.z + fwd.y - rgt.y, sz),
		])
		c.draw_colored_polygon(bquad, COL_BRIDGE_DECK)
		c.draw_polyline(PackedVector2Array([bquad[0], bquad[1], bquad[2], bquad[3], bquad[0]]), COL_CITY_WALL, 1.0, true)

	# City perimeter walls & 4 corner bastions & 4 gates
	if city_poly.size() >= 3:
		var ring := PackedVector2Array(city_poly)
		ring.append(city_poly[0])
		c.draw_polyline(ring, COL_CITY_WALL, 2.6, true)
		for cp in city_poly:
			c.draw_rect(Rect2(cp - Vector2(2.3, 2.3), Vector2(4.6, 4.6)), Color("#8F7356"))
			c.draw_rect(Rect2(cp - Vector2(2.3, 2.3), Vector2(4.6, 4.6)), COL_CITY_WALL, false, 1.0)
	for gp in [Vector2(0.0, 54.0), Vector2(0.0, -54.0), Vector2(54.0, 0.0), Vector2(-54.0, 0.0)]:
		var gm := _w2m(gp.x, gp.y, sz)
		c.draw_circle(gm, 2.6, COL_GATE_ARCH)
		c.draw_arc(gm, 2.6, 0.0, TAU, 10, COL_CITY_WALL, 1.0, true)

	# 5. Progressive 5-Tier City Terraces (T1 -> T2 -> T3 -> T4)
	var tier_fill := {1: COL_TIER1_BASE, 2: COL_TIER2_BASE, 3: COL_TIER3_BASE, 4: COL_TIER4_BASE}
	var tier_edge := {1: COL_TIER1_EDGE, 2: COL_TIER2_EDGE, 3: COL_TIER3_EDGE, 4: COL_TIER4_EDGE}
	for tier_idx in [1, 2, 3, 4]:
		for tr in _terrace_rects:
			if int(tr.get("tier", 1)) != tier_idx:
				continue
			if not (tr.get("rect") is Rect2):
				continue
			var mr := _rect_w2m(tr["rect"] as Rect2, sz)
			c.draw_rect(mr, tier_fill[tier_idx])
			c.draw_rect(mr, tier_edge[tier_idx], false, 1.25)

	# Overpass Skybridge Rim Highlights + Glide Launch Direction Arrow
	for sb in _skybridge_rects:
		if not (sb.get("rect") is Rect2):
			continue
		var sbr := sb["rect"] as Rect2
		var msbr := _rect_w2m(sbr, sz)
		var tier_n := int(sb.get("tier", 2))
		c.draw_rect(msbr, tier_fill.get(tier_n, COL_TIER2_BASE))
		c.draw_rect(msbr, COL_SKYBRIDGE_LINE, false, 1.45)
	# Glide route trajectory arrow from T4 Pier (-26.2, -16.8) -> South Plaza (+1.0, 21.5)
	var gl_start := _w2m(-26.2, -16.8, sz)
	var gl_end := _w2m(1.0, 21.5, sz)
	c.draw_dashed_line(gl_start, gl_end, Color("#FFEFA8"), 1.35, 3.5)

	# 6. Exact Modular Stairs (City & Outer Districts)
	for st in _stair_segments:
		if st.has("pts") and st["pts"] is Array:
			_draw_stair_glyph(c, st["pts"] as Array, float(st.get("width", 3.6)), sz)

	# 7. Windmills (>= 6 city + East/North countryside)
	for wm in _windmills:
		_draw_windmill_symbol(c, _w2m(wm.x, wm.y, sz), 3.3, Color("#BA432C"))

	# 8. Open Workshop (Mia Bakery Courtyard)
	for ow in _open_workshops:
		if str(ow.get("id", "")) != "open_bakery_courtyard":
			continue
		var op: Vector3 = ow.get("pos", Vector3.ZERO) as Vector3
		var omp := _w2m(op.x, op.z, sz)
		c.draw_circle(omp, 3.0, COL_OPEN_WORKSHOP)
		c.draw_arc(omp, 3.0, 0.0, TAU, 10, Color("#18453E"), 1.0, true)

	# 9. 2 Outdoor Lifts (cyan diamond badges)
	for lft in _outdoor_lifts:
		var lp: Vector3 = lft.get("pos", Vector3.ZERO) as Vector3
		var lmp := _w2m(lp.x, lp.z, sz)
		var r := 3.8
		var dia := PackedVector2Array([
			lmp + Vector2(0.0, -r), lmp + Vector2(r, 0.0), lmp + Vector2(0.0, r), lmp + Vector2(-r, 0.0),
		])
		c.draw_colored_polygon(dia, COL_LIFT_CYAN)
		c.draw_polyline(PackedVector2Array([dia[0], dia[1], dia[2], dia[3], dia[0]]), COL_LIFT_RIM, 1.2, true)

	# 10. 6 Color-Coded Functional Building Icons + Labels
	var label_font := ThemeDB.fallback_font
	if _title_lbl != null:
		var tf := _title_lbl.get_theme_font("font")
		if tf != null:
			label_font = tf
	var map_sc := clampf(sc, 0.85, 1.24)
	var lbl_fs := maxi(9, roundi(9.4 * map_sc))

	for hd in _interior_door_markers:
		var hid := str(hd.get("interior_id", ""))
		if not HALL_STYLE_BY_ID.has(hid):
			continue
		var style: Dictionary = HALL_STYLE_BY_ID[hid]
		var hp: Vector3 = hd.get("pos", Vector3.ZERO) as Vector3
		var hmp := _w2m(hp.x, hp.z, sz)
		var hcol: Color = style["color"] as Color
		c.draw_circle(hmp, 4.1, Color("#3A2412"))
		c.draw_circle(hmp, 3.2, hcol)
		c.draw_circle(hmp, 1.2, Color("#FFF3D6"))
		var loff: Vector2 = style["offset"] as Vector2
		_draw_text_halo(c, label_font, hmp + loff, str(style["short"]), lbl_fs, COL_TEXT_INK)

	# District & Bakery short labels (spread clear of doors & icons)
	_draw_text_halo(c, label_font, _w2m(21.8, 29.5, sz) + Vector2(-10.0, 12.0), "面包", lbl_fs, Color("#1F574E"))
	_draw_text_halo(c, label_font, _w2m(92.0, -5.0, sz) + Vector2(-18.0, -8.0), "东麦田", lbl_fs, COL_TEXT_INK)
	_draw_text_halo(c, label_font, _w2m(-105.0, -28.0, sz) + Vector2(-14.0, 12.0), "西遗迹", lbl_fs, COL_TEXT_INK)
	_draw_text_halo(c, label_font, _w2m(-18.0, 108.0, sz) + Vector2(-18.0, 10.0), "南港湾", lbl_fs, Color("#173B46"))
	_draw_text_halo(c, label_font, _w2m(0.0, -114.0, sz) + Vector2(-18.0, -10.0), "北哨所", lbl_fs, COL_TEXT_INK)

	# Compass "北" tag top-left corner inside map
	_draw_text_halo(c, label_font, Vector2(6.0, 14.0), "北", lbl_fs + 1, Color("#6C3B1A"))

	# Subtle parchment inner border
	c.draw_rect(Rect2(Vector2.ZERO, sz), COL_MAP_BORDER, false, 2.0)


func _append_disc_tris(pts: PackedVector2Array, cols: PackedColorArray, idxs: PackedInt32Array, center: Vector2, radius: float, color: Color, segs: int = 8) -> void:
	var base := pts.size()
	pts.append(center)
	cols.append(color)
	for si in range(segs):
		var ang := float(si) / float(segs) * TAU
		pts.append(center + Vector2(cos(ang), sin(ang)) * radius)
		cols.append(color)
	for si in range(segs):
		idxs.append(base)
		idxs.append(base + 1 + si)
		idxs.append(base + 1 + ((si + 1) % segs))


func _append_square_tris(pts: PackedVector2Array, cols: PackedColorArray, idxs: PackedInt32Array, center: Vector2, half_sz: float, color: Color) -> void:
	var base := pts.size()
	pts.append(center + Vector2(-half_sz, -half_sz))
	pts.append(center + Vector2(half_sz, -half_sz))
	pts.append(center + Vector2(half_sz, half_sz))
	pts.append(center + Vector2(-half_sz, half_sz))
	for _i in range(4):
		cols.append(color)
	idxs.append(base)
	idxs.append(base + 1)
	idxs.append(base + 2)
	idxs.append(base)
	idxs.append(base + 2)
	idxs.append(base + 3)


func _append_chevron_tris(pts: PackedVector2Array, cols: PackedColorArray, idxs: PackedInt32Array, tip: Vector2, right_pt: Vector2, back_pt: Vector2, left_pt: Vector2, color: Color) -> void:
	var base := pts.size()
	pts.append(tip)
	pts.append(right_pt)
	pts.append(back_pt)
	pts.append(left_pt)
	for _i in range(4):
		cols.append(color)
	idxs.append(base)
	idxs.append(base + 1)
	idxs.append(base + 2)
	idxs.append(base)
	idxs.append(base + 2)
	idxs.append(base + 3)


func _draw_map_contents(c: CanvasItem) -> void:
	var sz := _canvas.size
	if sz.x < 10.0 or sz.y < 10.0:
		return

	# 1. Blit pre-baked static map & crisp CJK labels in 1 draw call
	if _static_vp != null:
		if _static_dirty:
			_refresh_static_cache_now()
		var static_tex := _static_vp.get_texture()
		if static_tex != null:
			c.draw_texture_rect(static_tex, Rect2(Vector2.ZERO, sz), false)

	# 2. Batch 8 treasure chests + 30 live NPC dots + player chevron into 1 triangle batch
	var tri_pts := PackedVector2Array()
	var tri_cols := PackedColorArray()
	var tri_idxs := PackedInt32Array()

	# Outdoor treasure chests (live opened state)
	for ch in _chest_dots:
		var cp: Vector3 = ch.get("pos", Vector3.ZERO) as Vector3
		var cmp := _w2m(cp.x, cp.z, sz)
		var is_opened := bool(ch.get("opened", false))
		_append_square_tris(tri_pts, tri_cols, tri_idxs, cmp, 2.7, COL_CHEST_RIM)
		_append_square_tris(tri_pts, tri_cols, tri_idxs, cmp, 1.8, COL_CHEST_OPENED if is_opened else COL_CHEST_GOLD)

	# Live NPC dots
	var outer_col := Color("#2B4874")
	var inner_col := Color("#F7E8C6")
	for nd in _npc_dots:
		if not bool(nd.get("visible", true)):
			continue
		var np: Vector3 = nd.get("pos", Vector3.ZERO) as Vector3
		var mp := _w2m(np.x, np.z, sz)
		_append_disc_tris(tri_pts, tri_cols, tri_idxs, mp, 2.2, outer_col, 8)
		_append_disc_tris(tri_pts, tri_cols, tri_idxs, mp, 1.15, inner_col, 8)

	# Player red directional chevron
	var p_mp := _w2m(_player_pos.x, _player_pos.z, sz)
	var fwd := Vector2(sin(_player_yaw), cos(_player_yaw))
	if fwd.length_squared() < 0.001:
		fwd = Vector2(0.0, -1.0)
	else:
		fwd = fwd.normalized()
	var right := Vector2(-fwd.y, fwd.x)
	var rim_tip := p_mp + fwd * 8.4
	var rim_right := p_mp - fwd * 4.8 + right * 6.0
	var rim_back := p_mp - fwd * 2.8
	var rim_left := p_mp - fwd * 4.8 - right * 6.0
	_append_chevron_tris(tri_pts, tri_cols, tri_idxs, rim_tip, rim_right, rim_back, rim_left, COL_PLAYER_RIM)

	var tip := p_mp + fwd * 6.8
	var right_pt := p_mp - fwd * 3.9 + right * 4.7
	var back_pt := p_mp - fwd * 1.8
	var left_pt := p_mp - fwd * 3.9 - right * 4.7
	_append_chevron_tris(tri_pts, tri_cols, tri_idxs, tip, right_pt, back_pt, left_pt, COL_PLAYER_FILL)

	if not tri_idxs.is_empty():
		RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), tri_idxs, tri_pts, tri_cols)
