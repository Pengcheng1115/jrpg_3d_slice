extends RefCounted

## Flattened multi-domain minimap, single-pass R34+ contract loader, SubViewport
## static map cache, and zone-area resolver for UIHud (R24..R40).

const R34_CONTRACT_PATH: String = "res://data/round34/r34_city_contract.json"

const R34_OUTSKIRTS_SWITCH_Z: float = -105.0
const R34_OUTSKIRTS_VIEW_CENTER: Vector2 = Vector2(0.0, -196.0)
const R34_OUTSKIRTS_VIEW_RADIUS_M: float = 110.0

const R37_HIGHLANDS_SWITCH_Z: float = -290.5
const R37_HIGHLANDS_VIEW_CENTER: Vector2 = Vector2(0.0, -374.0)
const R37_HIGHLANDS_VIEW_RADIUS_M: float = 96.0

const R38_SOUTH_BAY_SWITCH_Z: float = 125.0
const R38_SOUTH_BAY_VIEW_CENTER: Vector2 = Vector2(0.0, 228.0)
const R38_SOUTH_BAY_VIEW_RADIUS_M: float = 104.0

const R39_EAST_ROAD_SWITCH_X: float = 96.0
const R39_EAST_ROAD_VIEW_CENTER: Vector2 = Vector2(166.0, 0.0)
const R39_EAST_ROAD_VIEW_RADIUS_M: float = 92.0

const R39_WEST_ROAD_SWITCH_X: float = -96.0
const R39_WEST_ROAD_VIEW_CENTER: Vector2 = Vector2(-166.0, 0.0)
const R39_WEST_ROAD_VIEW_RADIUS_M: float = 92.0

const R39_NORTH_WORLD_SWITCH_Z: float = -445.0
const R39_NORTH_WORLD_VIEW_CENTER: Vector2 = Vector2(0.0, -482.0)
const R39_NORTH_WORLD_VIEW_RADIUS_M: float = 84.0

const R40_WEST_ROAD_VIEW_CENTER: Vector2 = Vector2(-218.0, 0.0)
const R40_WEST_ROAD_VIEW_RADIUS_M: float = 132.0
const R40_OLD_MILL_SWITCH_X: float = -242.0


class _MinimapDrawControl extends Control:
	var mod: RefCounted = null

	func _draw() -> void:
		if mod != null:
			mod.draw_minimap_contents(self)


class _MinimapArrowOverlay extends Control:
	var mod: RefCounted = null

	func _draw() -> void:
		if mod != null:
			mod.draw_minimap_arrow_overlay(self)


class _StaticViewportCanvas extends Control:
	var mod: RefCounted = null
	var domain_id: int = 0

	func _draw() -> void:
		if mod != null:
			mod.draw_static_domain(self, domain_id)


var hud: UIHud = null
var _domain_vps: Dictionary = {}
var _compass_north_pill: PanelContainer = null
var _compass_north_lbl: Label = null


func _init(owner_hud: UIHud = null) -> void:
	hud = owner_hud


# ---------------------------------------------------------------------------
# Single-Pass R34+ Contract Loader (Replaces R30..R34 super chain + R24Helpers)
# ---------------------------------------------------------------------------
func load_layout_spec() -> void:
	hud._spec = {}
	hud._map_decks.clear()
	hud._map_bridges.clear()
	hud._map_stairs.clear()
	hud._map_buildings.clear()
	hud._map_doors.clear()
	hud._map_shops.clear()
	hud._map_npcs_static.clear()
	invalidate_all_static_caches(false)

	var abs_p: String = ProjectSettings.globalize_path(R34_CONTRACT_PATH)
	var raw: String = ""
	if FileAccess.file_exists(abs_p):
		raw = FileAccess.get_file_as_string(abs_p)
	elif FileAccess.file_exists(R34_CONTRACT_PATH):
		raw = FileAccess.get_file_as_string(R34_CONTRACT_PATH)
	if not raw.is_empty():
		var parsed: Variant = JSON.parse_string(raw)
		if parsed is Dictionary:
			hud._spec = parsed as Dictionary
	if hud._spec.is_empty():
		return

	var mb: Dictionary = hud._spec.get("minimap_bounds", {}) as Dictionary
	var max_x: float = absf(float(mb.get("max_x", 118.0)))
	var max_z: float = absf(float(mb.get("max_z", 118.0)))
	hud._r30_bound_r = maxf(114.0, maxf(max_x, max_z))

	var rings: Dictionary = hud._spec.get("rings", {}) as Dictionary
	hud._r30_crown_r = float(rings.get("crown_r", 29.0))
	hud._r30_upper_r1 = float(rings.get("upper_ring_r1", 60.0))
	hud._r30_mid_r1 = float(rings.get("mid_ring_r1", 92.0))
	hud._r30_harbor_r1 = float(rings.get("harbor_r1", 112.0))

	var lms: Dictionary = hud._spec.get("landmarks", {}) as Dictionary
	hud._fountain_xz = _arr_to_vec2(lms.get("fountain", [0.0, 18.0, 50.5]), Vector2(0.0, 50.5))
	hud._windmill_xz = _arr_to_vec2(lms.get("colossal_windmill", [18.5, 24.0, -14.0]), Vector2(18.5, -14.0))
	hud._r30_north_gate_xz = _arr_to_vec2(lms.get("north_gate", [0.0, 9.0, -89.5]), Vector2(0.0, -89.5))
	hud._r30_east_arena_xz = _arr_to_vec2(lms.get("east_arena", [73.0, 9.0, -26.0]), Vector2(73.0, -26.0))
	hud._r30_waterwheel_xz = _arr_to_vec2(lms.get("harbor_waterwheel_market", [50.0, 0.0, 88.0]), Vector2(50.0, 88.0))
	hud._r30_lighthouse_xz = _arr_to_vec2(lms.get("harbor_lighthouse", [-54.0, 0.0, 86.0]), Vector2(-54.0, 86.0))
	hud._r30_wf_spring_xz = _arr_to_vec2(lms.get("waterfall_spring", [-18.5, 24.0, 16.5]), Vector2(-18.5, 16.5))
	hud._r30_wf_plunge_xz = _arr_to_vec2(lms.get("waterfall_plunge", [-74.0, -0.7, 66.5]), Vector2(-74.0, 66.5))

	hud._r34_harbor_bazaar_xz = _arr_to_vec2(lms.get("harbor_arcade_bazaar", [16.5, 0.0, 95.5]), Vector2(16.5, 95.5))
	hud._r34_north_sea_bridge_xz = _arr_to_vec2(lms.get("north_sea_bridge", [0.0, 9.85, -122.6]), Vector2(0.0, -122.6))
	hud._r34_outskirts_caravan_xz = _arr_to_vec2(lms.get("outskirts_caravan", [18.5, 9.0, -173.0]), Vector2(18.5, -173.0))
	hud._r34_outskirts_wheat_mill_xz = _arr_to_vec2(lms.get("outskirts_wheat_mill", [-58.0, 10.8, -208.0]), Vector2(-58.0, -208.0))
	hud._r34_outskirts_vista_xz = _arr_to_vec2(lms.get("outskirts_vista", [58.0, 10.6, -158.0]), Vector2(58.0, -158.0))
	hud._r34_outskirts_ruins_xz = _arr_to_vec2(lms.get("outskirts_ruins", [0.0, 12.0, -254.0]), Vector2(0.0, -254.0))
	hud._r34_outskirts_north_pass_xz = _arr_to_vec2(lms.get("outskirts_north_pass", [0.0, 12.5, -284.0]), Vector2(0.0, -284.0))

	var hm: Dictionary = hud._spec.get("harbor_market", {}) as Dictionary
	hud._r34_arcade_r_inner = float(hm.get("cliff_arcade_r_inner", 92.5))
	hud._r34_arcade_r_outer = float(hm.get("cliff_arcade_r_outer", 95.4))
	hud._r34_sea_voyage_xz = _arr_to_vec2(hm.get("sea_voyage_exit_pos", [-12.9, 0.0, 123.3]), Vector2(-12.9, 123.3))
	hud._r34_arcade_east_angles = _parse_float_array(hm.get("arcade_east_angles_deg", [50.2, 54.0, 67.8, 72.6, 77.4, 82.2, 87.0]))
	hud._r34_arcade_west_angles = _parse_float_array(hm.get("arcade_west_angles_deg", [103.5, 107.8, 112.1, 116.0]))

	var osk: Dictionary = hud._spec.get("outskirts", {}) as Dictionary
	hud._r34_land_x_min = float(osk.get("land_x_min", -88.0))
	hud._r34_land_x_max = float(osk.get("land_x_max", 88.0))
	hud._r34_land_z_south = float(osk.get("land_z_south", -153.5))
	hud._r34_land_z_north = float(osk.get("land_z_north", -290.0))
	hud._r34_outskirts_brook_bridge_xz = _arr_to_vec2(osk.get("brook_bridge_center", [52.0, 9.0, -196.0]), Vector2(52.0, -196.0))

	_append_ring_stairs(41.5, 18.0, 29.0, 24.0, [[90.0, 6.8], [-162.0, 5.0], [-18.0, 5.0]])
	_append_ring_stairs(76.0, 9.0, 60.0, 18.0, [[56.0, 6.0], [114.0, 6.0], [-48.0, 5.4], [-132.0, 5.4]])
	_append_ring_stairs(104.0, 0.0, 88.0, 9.0, [[96.0, 6.0], [44.0, 5.6]])

	var bridges_v: Variant = hud._spec.get("xc2_bridges", [])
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
				hud._map_bridges.append({"p0": p0_v, "p1": br["mid"], "width_m": bw})
				hud._map_bridges.append({"p0": br["mid"], "p1": p1_v, "width_m": bw})
			else:
				hud._map_bridges.append({"p0": p0_v, "p1": p1_v, "width_m": bw})

	var bldgs: Array = hud._spec.get("buildings", []) as Array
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

		hud._map_buildings.append({
			"id": bid,
			"name_zh": str(bd.get("name_zh", "")),
			"x": cx, "z": cz, "w": bw, "d": bd_z, "yaw_deg": yaw,
			"door_x": cx + door_world.x, "door_z": cz + door_world.z,
			"tier": tier_tag, "slate": is_slate,
		})
		hud._map_doors.append({"pos": [cx + door_world.x, cy, cz + door_world.z], "id": bid})


func _append_ring_stairs(r0: float, y0: float, r1: float, y1: float, specs: Array) -> void:
	for st_v: Variant in specs:
		var sa: Array = st_v as Array
		var ar: float = deg_to_rad(float(sa[0]))
		var d: Vector2 = Vector2(cos(ar), sin(ar))
		hud._map_stairs.append({
			"p0": [d.x * r0, y0, d.y * r0],
			"p1": [d.x * r1, y1, d.y * r1],
			"width_m": float(sa[1]),
		})


static func _arr_to_vec2(arr_v: Variant, def_v: Vector2) -> Vector2:
	if arr_v is Array and (arr_v as Array).size() >= 3:
		var a: Array = arr_v as Array
		return Vector2(float(a[0]), float(a[2]))
	return def_v


static func _parse_float_array(arr_v: Variant) -> Array[float]:
	var out: Array[float] = []
	if arr_v is Array:
		for item: Variant in (arr_v as Array):
			out.append(float(item))
	return out


# ---------------------------------------------------------------------------
# Minimap Construction & Offscreen Static SubViewport Caches (7 Domains)
# ---------------------------------------------------------------------------
func build_minimap() -> void:
	hud._minimap_wrap = Control.new()
	hud._minimap_wrap.name = "CircularOakMinimap"
	hud._minimap_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._root.add_child(hud._minimap_wrap)

	var canvas: _MinimapDrawControl = _MinimapDrawControl.new()
	canvas.name = "MinimapLiveCanvas"
	canvas.mod = self
	canvas.set_anchors_preset(Control.PRESET_TOP_LEFT)
	canvas.position = Vector2.ZERO
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._minimap_wrap.add_child(canvas)
	hud._minimap_canvas = canvas

	var arrow: _MinimapArrowOverlay = _MinimapArrowOverlay.new()
	arrow.name = "MinimapPlayerArrowOverlay"
	arrow.mod = self
	arrow.set_anchors_preset(Control.PRESET_TOP_LEFT)
	arrow.position = Vector2.ZERO
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._minimap_wrap.add_child(arrow)
	hud._minimap_arrow_overlay = arrow

	hud._minimap_bezel = TextureRect.new()
	hud._minimap_bezel.name = "MinimapOakBezel"
	hud._minimap_bezel.texture = hud._sky_gold_bezel_tex
	hud._minimap_bezel.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud._minimap_bezel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hud._minimap_bezel.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hud._minimap_bezel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._minimap_wrap.add_child(hud._minimap_bezel)

	_compass_north_pill = PanelContainer.new()
	_compass_north_pill.name = "MinimapCompassNorthBadge"
	_compass_north_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_compass_north_pill.add_theme_stylebox_override("panel", UIHud._make_flat_box(Color(0.992, 0.953, 0.855, 0.96), UIHud.COL_BORDER_GOLD, 1, 7, 6.0, 1.0))
	hud._minimap_wrap.add_child(_compass_north_pill)

	_compass_north_lbl = Label.new()
	_compass_north_lbl.text = "北"
	_compass_north_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_compass_north_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_compass_north_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_compass_north_pill.add_child(_compass_north_lbl)

	ensure_arrow_overlay_order()

	var vp_defs: Array[Array] = [
		[0, "R34MinimapTownStaticVP", "TownStaticBaseCanvas"],
		[1, "R34MinimapOutskirtsStaticVP", "OutskirtsStaticBaseCanvas"],
		[2, "R37MinimapHighlandsStaticVP", "HighlandsStaticBaseCanvas"],
		[3, "R38MinimapSouthBayStaticVP", "SouthBayStaticBaseCanvas"],
		[4, "R39MinimapEastRoadStaticVP", "EastRoadStaticBaseCanvas"],
		[5, "R39MinimapWestRoadStaticVP", "WestRoadStaticBaseCanvas"],
		[6, "R39MinimapNorthWorldStaticVP", "NorthWorldStaticBaseCanvas"],
	]
	for vd: Array in vp_defs:
		_create_domain_static_vp(int(vd[0]), str(vd[1]), str(vd[2]))


func layout_compass_badge(map_d: float, s: float) -> void:
	if _compass_north_pill == null or _compass_north_lbl == null:
		return
	hud._apply_lbl(_compass_north_lbl, hud._font_ui, roundi(11.5 * s), UIHud.COL_INK_WALNUT, false)
	_compass_north_pill.reset_size()
	var nsz: Vector2 = _compass_north_pill.get_combined_minimum_size()
	_compass_north_pill.size = nsz
	_compass_north_pill.position = Vector2(roundf((map_d - nsz.x) * 0.5), roundf(-4.0 * s))


func _create_domain_static_vp(dom_id: int, vp_name: String, canvas_name: String) -> void:
	var vp: SubViewport = SubViewport.new()
	vp.name = vp_name
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.gui_disable_input = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.size = Vector2i(256, 256)
	hud.add_child(vp)

	var c: _StaticViewportCanvas = _StaticViewportCanvas.new()
	c.name = canvas_name
	c.mod = self
	c.domain_id = dom_id
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_preset(Control.PRESET_TOP_LEFT)
	c.position = Vector2.ZERO
	c.size = Vector2(256.0, 256.0)
	vp.add_child(c)

	_domain_vps[dom_id] = {
		"vp": vp,
		"canvas": c,
		"sz": Vector2i.ZERO,
		"drawn": false,
	}


func invalidate_all_static_caches(resync: bool = true) -> void:
	for dom_id: int in _domain_vps.keys():
		var entry: Dictionary = _domain_vps[dom_id] as Dictionary
		entry["sz"] = Vector2i.ZERO
		entry["drawn"] = false
	hud._town_static_drawn = false
	hud._outskirts_static_drawn = false
	hud._highlands_static_drawn = false
	hud._south_bay_static_drawn = false
	hud._east_static_drawn = false
	hud._west_static_drawn = false
	hud._north_world_static_drawn = false
	if resync:
		sync_static_minimap_caches()


func sync_static_minimap_caches(force_sz: Vector2i = Vector2i.ZERO) -> void:
	var target_sz: Vector2i = force_sz
	if target_sz.x < 32 or target_sz.y < 32:
		if hud._minimap_wrap != null and hud._minimap_wrap.size.x >= 32.0 and hud._minimap_wrap.size.y >= 32.0:
			target_sz = Vector2i(int(round(hud._minimap_wrap.size.x)), int(round(hud._minimap_wrap.size.y)))
		else:
			return
	for dom_id: int in _domain_vps.keys():
		var entry: Dictionary = _domain_vps[dom_id] as Dictionary
		if (entry["sz"] as Vector2i) != target_sz:
			entry["sz"] = target_sz
			entry["drawn"] = false
			var vp: SubViewport = entry["vp"] as SubViewport
			var c: Control = entry["canvas"] as Control
			vp.size = target_sz
			c.set_anchors_preset(Control.PRESET_TOP_LEFT)
			c.position = Vector2.ZERO
			c.size = Vector2(target_sz)
			c.queue_redraw()
			vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func draw_static_domain(canvas: Control, dom_id: int) -> void:
	var sz: Vector2 = canvas.size
	if sz.x <= 4.0 or sz.y <= 4.0:
		return
	if _domain_vps.has(dom_id):
		(_domain_vps[dom_id] as Dictionary)["drawn"] = true
	match dom_id:
		0:
			hud._town_static_drawn = true
			_draw_town_static_base(canvas)
		1:
			hud._outskirts_static_drawn = true
			_draw_outskirts_static_base(canvas)
		2:
			hud._highlands_static_drawn = true
			_draw_highlands_static_base(canvas)
		3:
			hud._south_bay_static_drawn = true
			_draw_south_bay_static_base(canvas)
		4:
			hud._east_static_drawn = true
			_draw_east_road_static_base(canvas)
		5:
			hud._west_static_drawn = true
			_draw_west_road_static_base(canvas)
		6:
			hud._north_world_static_drawn = true
			_draw_north_world_static_base(canvas)


func ensure_arrow_overlay_order() -> void:
	if hud._minimap_wrap == null or hud._minimap_arrow_overlay == null:
		return
	if hud._minimap_arrow_overlay.get_parent() != hud._minimap_wrap:
		return
	if hud._minimap_bezel != null and hud._minimap_bezel.get_parent() == hud._minimap_wrap:
		var bezel_idx: int = hud._minimap_bezel.get_index()
		if hud._minimap_arrow_overlay.get_index() > bezel_idx:
			hud._minimap_wrap.move_child(hud._minimap_arrow_overlay, bezel_idx)


func _uses_arrow_overlay() -> bool:
	return (
		hud._minimap_arrow_overlay != null
		and hud._minimap_wrap != null
		and hud._minimap_arrow_overlay.get_parent() == hud._minimap_wrap
		and hud._minimap_arrow_overlay.visible
	)


func is_minimap_actively_visible() -> bool:
	return hud._hud_visible and hud._minimap_wrap != null and hud._minimap_wrap.visible


func queue_minimap_canvas_redraw() -> void:
	if hud._minimap_canvas != null:
		hud._minimap_canvas.queue_redraw()
		var parent_vp: SubViewport = hud._minimap_canvas.get_parent() as SubViewport
		if parent_vp != null:
			parent_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func request_minimap_refresh() -> void:
	sync_static_minimap_caches()
	if hud._minimap_arrow_overlay != null:
		hud._minimap_arrow_overlay.queue_redraw()
	queue_minimap_canvas_redraw()


# ---------------------------------------------------------------------------
# Domain Routing & Public Minimap Pose / Marker API
# ---------------------------------------------------------------------------
func get_minimap_domain_id(pos: Vector3) -> int:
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


func get_minimap_domain() -> String:
	match get_minimap_domain_id(hud._player_pos):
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


func get_domain_view_params(dom: int) -> Array:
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
			return [R40_WEST_ROAD_VIEW_CENTER, R40_WEST_ROAD_VIEW_RADIUS_M]
		6:
			return [R39_NORTH_WORLD_VIEW_CENTER, R39_NORTH_WORLD_VIEW_RADIUS_M]
		_:
			return [Vector2.ZERO, hud._r30_bound_r]


func update_player_pose(
	world_pos: Vector3,
	player_yaw_deg: float,
	cam_yaw_deg: float = 0.0,
	in_interior: bool = false
) -> void:
	hud._in_isolated_pocket = false
	var prev_dom: int = get_minimap_domain_id(hud._player_pos)
	var next_dom: int = get_minimap_domain_id(world_pos)
	var pose_changed: bool = (
		world_pos.distance_squared_to(hud._player_pos) > 0.0004
		or absf(player_yaw_deg - hud._player_yaw_deg) > 0.1
	)
	var domain_changed: bool = (prev_dom != next_dom) or (hud._last_drawn_r39_domain != next_dom)
	var interior_changed: bool = (in_interior != hud._in_interior)

	hud._player_pos = world_pos
	hud._player_yaw_deg = player_yaw_deg
	hud._cam_yaw_deg = cam_yaw_deg
	hud._in_interior = in_interior

	var want_vis: bool = hud._hud_visible and (not hud._in_combat_hud) and (not hud._cinema_mode_active)
	if hud._minimap_wrap != null and hud._minimap_wrap.visible != want_vis:
		hud._minimap_wrap.visible = want_vis

	if not want_vis:
		return

	if domain_changed:
		request_minimap_refresh()
		return

	var in_subvp: bool = hud._minimap_canvas != null and (hud._minimap_canvas.get_parent() is SubViewport)
	if hud._minimap_arrow_overlay != null:
		if pose_changed or interior_changed:
			hud._minimap_arrow_overlay.queue_redraw()
		if not in_subvp and hud._minimap_canvas != null and interior_changed:
			hud._minimap_canvas.queue_redraw()
	elif not in_subvp and hud._minimap_canvas != null and (pose_changed or interior_changed):
		hud._minimap_canvas.queue_redraw()


func set_npc_markers(npcs: Array) -> void:
	if not is_minimap_actively_visible() and not hud._showcase_preview:
		hud._r34_npc_markers_dirty = true
		return
	hud._r34_npc_markers_dirty = false
	hud._map_npcs_live.clear()
	for nr: Variant in npcs:
		if not (nr is Dictionary):
			continue
		var nd: Dictionary = nr as Dictionary
		var body_v: Variant = nd.get("body", null)
		var pos: Vector3 = Vector3.ZERO
		if body_v is Node3D and is_instance_valid(body_v):
			pos = (body_v as Node3D).global_position
		else:
			pos = Vector3(float(nd.get("x", 0.0)), float(nd.get("y", 24.0)), float(nd.get("z", 0.0)))
		hud._map_npcs_live.append({
			"id": str(nd.get("id", "npc")),
			"name": str(nd.get("name", "")),
			"tier": str(nd.get("tier", "+24m")),
			"x": pos.x,
			"y": pos.y,
			"z": pos.z,
		})
	if hud._minimap_canvas != null and not (hud._minimap_canvas.get_parent() is SubViewport):
		hud._minimap_canvas.queue_redraw()


func set_chest_markers(chests: Array) -> void:
	hud._chest_markers.clear()
	for ch_v: Variant in chests:
		if ch_v is Dictionary:
			hud._chest_markers.append(ch_v as Dictionary)
	if (is_minimap_actively_visible() or hud._showcase_preview) and hud._minimap_canvas != null and not (hud._minimap_canvas.get_parent() is SubViewport):
		hud._minimap_canvas.queue_redraw()


func set_monster_markers(markers: Array[Dictionary]) -> void:
	hud._monster_markers.clear()
	for m: Dictionary in markers:
		hud._monster_markers.append(m)
	if (
		get_minimap_domain_id(hud._player_pos) != 0
		and is_minimap_actively_visible()
		and hud._minimap_canvas != null
		and not (hud._minimap_canvas.get_parent() is SubViewport)
	):
		hud._minimap_canvas.queue_redraw()


func set_gather_markers(markers: Array) -> void:
	hud._gather_markers.clear()
	for m_v: Variant in markers:
		if m_v is Dictionary:
			hud._gather_markers.append((m_v as Dictionary).duplicate(true))
	if is_minimap_actively_visible() or hud._showcase_preview:
		queue_minimap_canvas_redraw()


func set_quest_waypoint(pos: Variant, label: String = "") -> void:
	var parsed: Variant = _parse_waypoint_vec3(pos)
	if parsed is Vector3:
		hud._quest_waypoint_active = true
		hud._quest_waypoint_pos = parsed as Vector3
		hud._quest_waypoint_label = label.strip_edges()
	else:
		hud._quest_waypoint_active = false
		hud._quest_waypoint_label = ""
	if is_minimap_actively_visible() or hud._showcase_preview:
		queue_minimap_canvas_redraw()


func clear_quest_waypoint() -> void:
	hud._quest_waypoint_active = false
	hud._quest_waypoint_label = ""
	if is_minimap_actively_visible() or hud._showcase_preview:
		queue_minimap_canvas_redraw()


static func _parse_waypoint_vec3(wp_v: Variant) -> Variant:
	if wp_v is Vector3:
		return wp_v
	if wp_v is Vector2:
		var v2: Vector2 = wp_v as Vector2
		return Vector3(v2.x, 9.0, v2.y)
	if wp_v is Array:
		var a: Array = wp_v as Array
		if a.size() == 2:
			return Vector3(float(a[0]), 9.0, float(a[1]))
		if a.size() >= 3:
			return Vector3(float(a[0]), float(a[1]), float(a[2]))
	if wp_v is Dictionary:
		var d: Dictionary = wp_v as Dictionary
		if d.has("x") and d.has("z"):
			return Vector3(float(d.get("x", 0.0)), float(d.get("y", 0.0)), float(d.get("z", 0.0)))
	return null


# ---------------------------------------------------------------------------
# Unified Zone-Area Resolution (R40 -> R39 -> R38 -> R37 -> R34 -> R30 + R32)
# ---------------------------------------------------------------------------
func set_area_by_position(
	world_pos: Vector3,
	in_interior: bool = false,
	interior_title: String = "",
	floor_tag: String = ""
) -> void:
	hud._in_isolated_pocket = false
	var is_explicit_ext_floor: bool = (
		not interior_title.is_empty()
		and ("顶楼" in interior_title or "露台" in interior_title or "花园" in interior_title or "茶园" in interior_title)
	)

	if in_interior:
		hud._in_interior = true
		var title_use: String = hud._sanitize_town_banner(interior_title.strip_edges())
		if title_use.is_empty():
			title_use = hud._sanitize_town_banner(hud._space_title_text) if (hud._space_title_text != "室外" and not hud._space_title_text.is_empty()) else hud._sanitize_town_banner(hud._interior_title)
		var floor_use: String = floor_tag.strip_edges()
		if floor_use.is_empty() and hud._space_title_text != "室外":
			floor_use = hud._floor_label_text
		hud._interior_title = title_use
		var ft: String = "" if (floor_use.is_empty() or (floor_use in title_use)) else (" · " + floor_use)
		var ikey: String = "r32_int_%s_%s" % [title_use, floor_use]
		var idisp: String = "晨风镇 · 室内空间" if title_use.is_empty() else (("%s%s" % [title_use, ft]) if title_use.begins_with("晨风镇") else ("晨风镇 · %s%s" % [title_use, ft]))
		_commit_zone_banner_and_ribbons(ikey, idisp, "", "", false)
		return

	if is_explicit_ext_floor:
		hud._in_interior = false
		hud._interior_title = hud._sanitize_town_banner(interior_title)
		var rkey: String = "r32_roof_%s" % hud._interior_title
		var rdisp: String = hud._interior_title if hud._interior_title.begins_with("晨风镇") else ("晨风镇 · %s" % hud._interior_title)
		_commit_zone_banner_and_ribbons(rkey, rdisp, "", "", false)
		return

	var area_dom: int = get_minimap_domain_id(world_pos)
	if area_dom != get_minimap_domain_id(hud._player_pos) or world_pos.distance_squared_to(hud._player_pos) > 16.0:
		hud._player_pos = world_pos
		request_minimap_refresh()

	var info: Array = _resolve_exterior_zone_info(world_pos)
	var key: String = str(info[0])
	var display: String = str(info[1])
	var pill_space: String = str(info[2])
	var pill_floor: String = str(info[3])

	hud._in_interior = false
	hud._interior_title = ""
	if pill_space.is_empty() and pill_floor.is_empty():
		pill_space = "室外"
		pill_floor = "顶冠圣堂与风车" if world_pos.y >= 21.5 else ("中央风铃喷泉大广场" if world_pos.y >= 13.0 else ("环山商业拱廊大道" if world_pos.y >= 4.2 else "半月翡翠海湾商港"))
	_commit_zone_banner_and_ribbons(key, display, pill_space, pill_floor, true)


func _commit_zone_banner_and_ribbons(
	key: String,
	display: String,
	pill_space: String,
	pill_floor: String,
	update_pills: bool
) -> void:
	if key != hud._current_area_key:
		var should_anim: bool = not hud._current_area_key.is_empty()
		hud._current_area_key = key
		hud.show_area_banner(display, should_anim)
	if update_pills and not hud._has_explicit_space_floor:
		hud._space_title_text = pill_space
		hud._floor_label_text = pill_floor
		if hud._space_floor_lbl != null:
			hud._space_floor_lbl.text = "%s · %s" % [pill_space, pill_floor]
	if hud._space_floor_panel != null and hud._space_floor_panel.visible:
		hud._space_floor_panel.visible = false
	if hud._banner_panel != null and hud._banner_panel.visible:
		hud._banner_panel.visible = false
	if hud._banner_lbl != null:
		hud._sync_zone_ribbon_from_banner(hud._banner_lbl.text if update_pills == false else display)
	hud._update_objective_label()
	if hud._minimap_wrap != null:
		var want_vis: bool = hud._hud_visible and (not hud._in_combat_hud) and (not hud._cinema_mode_active)
		if hud._minimap_wrap.visible != want_vis:
			hud._minimap_wrap.visible = want_vis


func _resolve_exterior_zone_info(pos: Vector3) -> Array:
	# R40 Ch1 Old Windmill Ruins
	if pos.x <= R40_OLD_MILL_SWITCH_X and absf(pos.z) <= 52.0:
		return ["r40_west_old_mill", "西境古磨坊遗迹 · 风脉深井遗构", "西境遗迹", "古磨坊风脉"]

	# R39 World Roads & World Gates
	if pos.z <= -490.0:
		return ["r39_north_world_road", "北境通世官道 · 北境王都官道", "北境官道", "北境官道"]
	if pos.z <= -454.0:
		return ["r39_north_world_gate", "北境通世官道 · 北境通世凯旋界门", "北境官道", "凯旋界门"]
	if pos.x >= R39_EAST_ROAD_SWITCH_X and absf(pos.z) <= 52.0:
		if pos.x >= 218.0:
			return ["r39_east_world_gate", "东境商旅王道 · 东境通世关楼", "东境王道", "东境界门"]
		return ["r39_east_royal_road", "东境商旅王道 · 东境皇家商道", "东境王道", "东境商道"]
	if pos.x <= R39_WEST_ROAD_SWITCH_X and absf(pos.z) <= 52.0:
		if pos.x <= -218.0:
			return ["r39_west_world_gate", "西境翡翠林道 · 西境巡林界门", "西境林道", "西境界门"]
		return ["r39_west_forest_avenue", "西境翡翠林道 · 西境翡翠林荫大道", "西境林道", "翡翠林道"]
	if pos.z >= -154.0 and pos.z <= -91.0 and absf(pos.x) <= 88.0:
		return ["r39_north_mainland_promenade", "晨风北境官道 · 北门通世石拱大道", "晨风北境官道", "北门通世石拱大道"]
	if pos.y >= 4.2 and pos.y < 13.5 and absf(pos.z) <= 10.0:
		if pos.x >= 78.0 and pos.x < R39_EAST_ROAD_SWITCH_X:
			return ["r39_mid_open_east_gate", "晨风镇 · 敞开东城门", "室外", "敞开东城门"]
		if pos.x <= -78.0 and pos.x > R39_WEST_ROAD_SWITCH_X:
			return ["r39_mid_open_west_gate", "晨风镇 · 敞开西城门", "室外", "敞开西城门"]

	# R38 South Bay
	if pos.z >= R38_SOUTH_BAY_SWITCH_Z:
		if pos.z >= 254.0 and absf(pos.x) <= 40.0:
			return ["r38_south_sanctum", "南湾群岛 · 深礁潮汐圣殿环", "南湾群岛", "深礁潮汐圣殿"]
		if pos.x <= -38.0 and pos.z >= 192.0:
			return ["r38_south_village", "南湾群岛 · 翠屿渔村与观海栈台", "南湾群岛", "翠屿渔村观海台"]
		if pos.x >= 38.0 and pos.z >= 192.0:
			return ["r38_south_lighthouse", "南湾群岛 · 珊瑚礁崖与海神灯塔堡", "南湾群岛", "海神灯塔堡"]
		return ["r38_south_cove", "南湾群岛 · 潮汐白沙湾与沉船浅滩", "南湾群岛", "潮汐白沙沉船湾"]

	# R37 Emerald Highlands
	if pos.z <= R37_HIGHLANDS_SWITCH_Z:
		if pos.z <= -396.0 or (pos.z <= -382.0 and absf(pos.x) <= 22.0):
			return ["r37_cloudcliff_altar", "翡翠高地 · 云崖风神巨铃祭坛", "翡翠高地", "云崖风神祭坛"]
		if pos.x <= -18.0 and pos.z <= -328.0:
			return ["r37_amber_terraces", "翡翠高地 · 落日琥珀花田与风车", "翡翠高地", "落日琥珀花田"]
		if pos.x >= 20.0 and pos.z <= -328.0:
			return ["r37_emerald_cascade", "翡翠高地 · 翡翠溪瀑与沉水石亭", "翡翠高地", "翡翠溪瀑水亭"]
		return ["r37_windchime_canyon", "翡翠高地 · 风鸣双峡与哨站篝火", "翡翠高地", "风鸣双峡哨站"]

	# R34 North Outskirts & Harbor Market
	if pos.z <= -274.0:
		return ["r34_outskirts_north_pass", "晨风北郊 · 北方远行山口", "晨风北郊", "北方远行山口"]
	if pos.z <= -234.0 or (pos.z <= -224.0 and absf(pos.x) <= 34.0):
		return ["r34_outskirts_ruins", "晨风北郊 · 古代石遗迹", "晨风北郊", "古代石遗迹"]
	if pos.z <= -153.5 and pos.x <= -22.0:
		return ["r34_outskirts_wheat_mill", "晨风北郊 · 金麦梯田与磨坊", "晨风北郊", "金麦梯田与磨坊"]
	if pos.z <= -152.0 and pos.z >= -172.0 and pos.x >= 38.0:
		return ["r34_outskirts_vista", "晨风北郊 · 悬崖全景观景台", "晨风北郊", "悬崖全景观景台"]
	if pos.z <= -153.5 and (pos.x >= 34.0 or (pos.z < -192.0 and pos.x >= 24.0)):
		return ["r34_outskirts_brook", "晨风北郊 · 翠溪林谷与木桥", "晨风北郊", "翠溪林谷与木桥"]
	if pos.z <= -153.5:
		return ["r34_outskirts_caravan", "晨风北郊 · 商队驿站", "晨风北郊", "商队驿站"]
	if pos.z < -91.2:
		return ["r34_north_sea_bridge", "晨风镇 · 北门跨海四拱石桥", "室外", "北门跨海四拱石桥"]
	if pos.y >= 4.2 and pos.y < 13.0 and absf(pos.x) <= 14.0 and pos.z <= -72.0:
		return ["r34_mid_open_north_gate", "晨风镇 · 敞开北城门", "室外", "敞开北城门"]
	if pos.y < 4.2:
		var p_xz: Vector2 = Vector2(pos.x, pos.z)
		var r_xz: float = p_xz.length()
		var ang_deg: float = rad_to_deg(atan2(pos.z, pos.x))
		if (r_xz >= 110.2 and ang_deg >= 70.0 and ang_deg <= 120.0) or p_xz.distance_to(hud._r34_sea_voyage_xz) <= 15.0:
			return ["r34_harbor_sea_voyage_pier", "晨风镇 · 远航栈桥码头", "室外", "远航栈桥码头"]
		if ang_deg >= 47.0 and ang_deg <= 129.0 and r_xz >= 90.5 and r_xz < 110.2 and p_xz.distance_to(hud._r30_waterwheel_xz) >= 6.0 and p_xz.distance_to(hud._r30_lighthouse_xz) >= 12.0:
			return ["r34_harbor_arcade_bazaar", "晨风镇 · 海港拱廊大市集", "室外", "海港拱廊大市集"]

	# R30 4-Tier Concentric Circular Town Fallback
	if pos.y >= 21.5:
		if pos.x > 10.0 and pos.z < 2.0:
			return ["r30_crown_windmill", "晨风镇 · 顶冠圣堂与风车 · 巨风车露台", "", ""]
		return ["r30_crown", "晨风镇 · 顶冠圣堂与风车", "", ""]
	if pos.y >= 13.0:
		if pos.x > 22.0:
			return ["r30_upper_guild", "晨风镇 · 喷泉大广场与上城环 · 冒险者总行会", "", ""]
		if pos.x < -22.0 and pos.z < 26.0:
			return ["r30_upper_manor", "晨风镇 · 喷泉大广场与上城环 · 镇长议事官邸", "", ""]
		return ["r30_upper_plaza", "晨风镇 · 喷泉大广场与上城环", "", ""]
	if pos.y >= 4.2:
		if absf(pos.x) <= 14.0 and pos.z <= -72.0:
			return ["r30_mid_gate", "晨风镇 · 环山商业拱廊大道 · 北双塔城门", "", ""]
		if pos.x > 52.0 and pos.z < -4.0:
			return ["r30_mid_arena", "晨风镇 · 环山商业拱廊大道 · 东演武场与花市", "", ""]
		if pos.x < -46.0 and pos.z > 12.0:
			return ["r30_mid_tavern", "晨风镇 · 环山商业拱廊大道 · 晨风双层大酒馆", "", ""]
		if pos.x < -48.0 and pos.z <= 0.0:
			return ["r30_mid_smithy", "晨风镇 · 环山商业拱廊大道 · 霍克重型锻造厂", "", ""]
		if pos.x > 52.0 and pos.z >= -4.0:
			return ["r30_mid_alchemy", "晨风镇 · 环山商业拱廊大道 · 星露炼金奇珍馆", "", ""]
		if absf(pos.x - 12.0) <= 22.0 and pos.z >= 58.0:
			return ["r30_mid_bakery", "晨风镇 · 环山商业拱廊大道 · 米娅蜂蜜面包工坊", "", ""]
		return ["r30_mid_ring", "晨风镇 · 环山商业拱廊大道", "", ""]
	if pos.x < -30.0 and pos.z >= 62.0:
		return ["r30_harbor_lighthouse", "晨风镇 · 半月翡翠海湾商港 · 瀑布与灯塔", "", ""]
	if pos.x > 26.0 and pos.z >= 68.0:
		return ["r30_harbor_waterwheel", "晨风镇 · 半月翡翠海湾商港 · 水车鱼市", "", ""]
	return ["r30_harbor_bay", "晨风镇 · 半月翡翠海湾商港", "", ""]


# ---------------------------------------------------------------------------
# Live Minimap Rendering (Unified 7-Domain Dispatch)
# ---------------------------------------------------------------------------
func draw_minimap_arrow_overlay(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	if sz.x <= 4.0 or sz.y <= 4.0:
		return
	var dom: int = get_minimap_domain_id(hud._player_pos)
	var center: Vector2 = sz * 0.5
	var r_inner: float = sz.x * 0.362
	var vp_pair: Array = get_domain_view_params(dom)
	var map_wc: Vector2 = vp_pair[0] as Vector2
	var view_r: float = float(vp_pair[1])
	_draw_player_arrow(canvas, map_wc, center, r_inner, r_inner / view_r, sz)


func draw_minimap_contents(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	if sz.x <= 4.0 or sz.y <= 4.0:
		return
	var dom: int = get_minimap_domain_id(hud._player_pos)
	hud._last_drawn_r39_domain = dom

	var center: Vector2 = sz * 0.5
	var r_inner: float = sz.x * 0.362
	var vp_pair: Array = get_domain_view_params(dom)
	var map_wc: Vector2 = vp_pair[0] as Vector2
	var px_per_m: float = r_inner / float(vp_pair[1])
	var target_sz: Vector2i = Vector2i(maxi(64, int(round(sz.x))), maxi(64, int(round(sz.y))))

	var entry: Dictionary = _domain_vps.get(dom, {}) as Dictionary
	if not entry.is_empty():
		if (entry["sz"] as Vector2i) != target_sz:
			sync_static_minimap_caches(target_sz)
		var dvp: SubViewport = entry["vp"] as SubViewport
		if dvp != null and bool(entry.get("drawn", false)) and (entry["sz"] as Vector2i) == target_sz and dvp.render_target_update_mode != SubViewport.UPDATE_ALWAYS:
			canvas.draw_texture_rect(dvp.get_texture(), Rect2(Vector2.ZERO, sz), false)
		else:
			draw_static_domain(canvas, dom)
	else:
		draw_static_domain(canvas, dom)

	if dom == 0 and hud._in_interior:
		_draw_active_building_highlight(canvas, map_wc, center, r_inner, px_per_m)

	_draw_gather_diamonds(canvas, map_wc, center, r_inner, px_per_m)
	_draw_chest_dots(canvas, map_wc, center, r_inner, px_per_m)
	_draw_npc_dots(canvas, map_wc, center, r_inner, px_per_m)
	if dom != 0:
		_draw_monster_blips(canvas, map_wc, center, r_inner, px_per_m)
	_draw_quest_waypoint_star(canvas, map_wc, center, r_inner, px_per_m)
	if not _uses_arrow_overlay():
		_draw_player_arrow(canvas, map_wc, center, r_inner, px_per_m, sz)


# ---------------------------------------------------------------------------
# Dynamic Overlays & Geometry Helpers
# ---------------------------------------------------------------------------
func _draw_single_building(
	canvas: Control,
	b: Dictionary,
	world_c: Vector2,
	center: Vector2,
	r_inner: float,
	px_per_m: float,
	is_active_b: bool
) -> void:
	var bx: float = float(b.get("x", 0.0))
	var bz: float = float(b.get("z", 0.0))
	var bw: float = float(b.get("w", 18.0))
	var bd: float = float(b.get("d", 14.0))
	var byaw: float = float(b.get("yaw_deg", 0.0))
	var bpoly: PackedVector2Array = _oriented_rect_to_screen_poly(Vector2(bx, bz), bw, bd, byaw, world_c, center, px_per_m)
	var clipped_b: PackedVector2Array = _clip_poly_to_circle(bpoly, center, r_inner - 1.5)
	if clipped_b.size() < 3:
		return

	var is_slate: bool = bool(b.get("slate", false))
	var body_col: Color = Color("#D89E38") if is_active_b else (Color("#4D6E8A") if is_slate else Color("#B85232"))
	var edge_col: Color = Color("#FFF4C2") if is_active_b else Color("#3B2212")
	canvas.draw_colored_polygon(clipped_b, body_col)
	_draw_poly_outline(canvas, clipped_b, edge_col, 1.8 if is_active_b else 1.2)

	var rbasis: Basis = Basis(Vector3.UP, deg_to_rad(byaw))
	var p_l: Vector3 = rbasis * Vector3(-bw * 0.34, 0.0, 0.0)
	var p_r: Vector3 = rbasis * Vector3(bw * 0.34, 0.0, 0.0)
	var s_l: Vector2 = center + (Vector2(bx + p_l.x, bz + p_l.z) - world_c) * px_per_m
	var s_r: Vector2 = center + (Vector2(bx + p_r.x, bz + p_r.z) - world_c) * px_per_m
	canvas.draw_line(s_l, s_r, Color("#F6CF62"), 1.7, true)

	var dp: Vector2 = center + (Vector2(float(b.get("door_x", bx)), float(b.get("door_z", bz))) - world_c) * px_per_m
	if dp.distance_to(center) <= r_inner - 2.5:
		canvas.draw_circle(dp, 2.8, Color("#3B2212"))
		canvas.draw_circle(dp, 1.8, Color("#FFE278"))


func _draw_active_building_highlight(canvas: Control, world_c: Vector2, center: Vector2, r_inner: float, px_per_m: float) -> void:
	for b: Dictionary in hud._map_buildings:
		var bid: String = str(b.get("id", ""))
		var bname: String = str(b.get("name_zh", ""))
		if (not bname.is_empty() and bname in hud._interior_title) or (not bid.is_empty() and bid in hud._interior_title):
			_draw_single_building(canvas, b, world_c, center, r_inner, px_per_m, true)
			break


func _draw_chest_dots(canvas: Control, world_c: Vector2, center: Vector2, r_inner: float, ppm: float) -> void:
	for ch: Dictionary in hud._chest_markers:
		if bool(ch.get("opened", false)):
			continue
		var cpos_v: Variant = ch.get("pos", null)
		var cxz: Vector2 = Vector2.ZERO
		if cpos_v is Vector3:
			var cp: Vector3 = cpos_v as Vector3
			cxz = Vector2(cp.x, cp.z)
		elif cpos_v is Vector2:
			cxz = cpos_v as Vector2
		else:
			continue
		var cpt: Vector2 = center + (cxz - world_c) * ppm
		if cpt.distance_to(center) <= r_inner - 2.5:
			canvas.draw_circle(cpt, 2.4, Color("#4A2B12"))
			canvas.draw_circle(cpt, 1.6, Color("#FFD84D"))


func _draw_npc_dots(canvas: Control, world_c: Vector2, center: Vector2, r_inner: float, ppm: float) -> void:
	var npcs_src: Array = hud._map_npcs_live if not hud._map_npcs_live.is_empty() else hud._map_npcs_static
	for np_v: Variant in npcs_src:
		if not (np_v is Dictionary):
			continue
		var np: Dictionary = np_v as Dictionary
		var npt: Vector2 = center + (Vector2(float(np.get("x", 0.0)), float(np.get("z", 0.0))) - world_c) * ppm
		if npt.distance_to(center) <= r_inner - 2.8:
			canvas.draw_circle(npt, 2.2, Color("#FFF6E3"))
			canvas.draw_circle(npt, 1.4, Color("#3B9C57"))


func _draw_monster_blips(canvas: Control, world_c: Vector2, center: Vector2, r_inner: float, ppm: float) -> void:
	var pulse_t: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.012)
	for m: Dictionary in hud._monster_markers:
		var mxz: Vector2 = Vector2.ZERO
		var pos_v: Variant = m.get("pos", null)
		if pos_v is Vector3:
			var pv3: Vector3 = pos_v as Vector3
			mxz = Vector2(pv3.x, pv3.z)
		elif pos_v is Vector2:
			mxz = pos_v as Vector2
		elif pos_v is Array and (pos_v as Array).size() >= 3:
			var pa: Array = pos_v as Array
			mxz = Vector2(float(pa[0]), float(pa[2]))
		else:
			mxz = Vector2(float(m.get("x", 0.0)), float(m.get("z", 0.0)))

		var mpt: Vector2 = center + (mxz - world_c) * ppm
		if mpt.distance_to(center) > r_inner - 2.4:
			continue

		var st_lower: String = str(m.get("state", "patrol")).strip_edges().to_lower()
		var is_alert: bool = (st_lower in ["alert", "chase", "chasing", "aggro", "pursue"] or bool(m.get("alert", false)))
		if is_alert:
			var ring_r: float = lerpf(4.8, 8.0, pulse_t)
			canvas.draw_circle(mpt, ring_r * 0.85, Color(1.0, 0.30, 0.14, 0.24))
			canvas.draw_arc(mpt, ring_r, 0.0, TAU, 16, Color("#FF9D2E", 0.92), 1.6, true)
			canvas.draw_circle(mpt, 3.2, Color("#FFF6E3"))
			canvas.draw_circle(mpt, 2.3, Color("#E52E24"))
		else:
			canvas.draw_circle(mpt, 2.9, Color("#4A1810"))
			canvas.draw_circle(mpt, 2.1, Color("#EC642B"))
			canvas.draw_circle(mpt, 0.9, Color("#FFD466"))


func _draw_gather_diamonds(canvas: Control, world_c: Vector2, center: Vector2, r_inner: float, ppm: float) -> void:
	for gm: Dictionary in hud._gather_markers:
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


func _draw_quest_waypoint_star(canvas: Control, world_c: Vector2, center: Vector2, r_inner: float, ppm: float) -> void:
	if not hud._quest_waypoint_active:
		return
	var wpt_xz: Vector2 = Vector2(hud._quest_waypoint_pos.x, hud._quest_waypoint_pos.z)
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


func _draw_player_arrow(canvas: Control, world_c: Vector2, center: Vector2, r_inner: float, ppm: float, sz: Vector2) -> void:
	var p_screen: Vector2 = center + (Vector2(hud._player_pos.x, hud._player_pos.z) - world_c) * ppm
	var off: Vector2 = p_screen - center
	var max_r: float = r_inner - 3.2
	if off.length() > max_r and max_r > 4.0:
		p_screen = center + off.normalized() * max_r
	var yaw_r: float = deg_to_rad(hud._player_yaw_deg)
	var fwd: Vector2 = Vector2(sin(yaw_r), cos(yaw_r)).normalized()
	var right: Vector2 = Vector2(fwd.y, -fwd.x)
	var arrow_r: float = clampf(sz.x * 0.032, 6.0, 9.5)
	var tip: Vector2 = p_screen + fwd * arrow_r
	var left_w: Vector2 = p_screen - fwd * (arrow_r * 0.65) - right * (arrow_r * 0.62)
	var notch: Vector2 = p_screen - fwd * (arrow_r * 0.25)
	var right_w: Vector2 = p_screen - fwd * (arrow_r * 0.65) + right * (arrow_r * 0.62)
	var arrow_pts: PackedVector2Array = PackedVector2Array([tip, left_w, notch, right_w])
	canvas.draw_colored_polygon(arrow_pts, Color("#D63C27"))
	_draw_poly_outline(canvas, arrow_pts, Color("#FFF6E3"), 1.5)


static func _draw_star_marker(canvas: Control, pt: Vector2, outer_r: float, fill_col: Color, rim_col: Color, core_col: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	var inner_r: float = outer_r * 0.45
	for i: int in range(10):
		var ang: float = -PI * 0.5 + float(i) * (TAU / 10.0)
		var r: float = outer_r if (i % 2 == 0) else inner_r
		pts.append(pt + Vector2(cos(ang), sin(ang)) * r)
	canvas.draw_colored_polygon(pts, fill_col)
	_draw_poly_outline(canvas, pts, rim_col, 1.2)
	canvas.draw_circle(pt, maxf(1.3, outer_r * 0.28), core_col)


static func _draw_diamond_marker(canvas: Control, pt: Vector2, rad: float, fill_col: Color, rim_col: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array([
		pt + Vector2(0.0, -rad),
		pt + Vector2(rad * 0.82, 0.0),
		pt + Vector2(0.0, rad),
		pt + Vector2(-rad * 0.82, 0.0),
	])
	canvas.draw_colored_polygon(pts, fill_col)
	_draw_poly_outline(canvas, pts, rim_col, 1.1)


static func _rect_xz_to_screen_poly(x0: float, x1: float, z0: float, z1: float, world_c: Vector2, screen_c: Vector2, ppm: float) -> PackedVector2Array:
	return PackedVector2Array([
		screen_c + (Vector2(x0, z0) - world_c) * ppm,
		screen_c + (Vector2(x1, z0) - world_c) * ppm,
		screen_c + (Vector2(x1, z1) - world_c) * ppm,
		screen_c + (Vector2(x0, z1) - world_c) * ppm,
	])


static func _annulus_sector_poly(center: Vector2, r0: float, r1: float, ang0_deg: float, ang1_deg: float, segs: int, px_per_m: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	var a0: float = deg_to_rad(ang0_deg)
	var a1: float = deg_to_rad(ang1_deg)
	for i: int in range(segs + 1):
		var t: float = float(i) / float(segs)
		var a: float = lerpf(a0, a1, t)
		pts.append(center + Vector2(cos(a), sin(a)) * (r1 * px_per_m))
	if r0 > 0.1:
		for i: int in range(segs, -1, -1):
			var t: float = float(i) / float(segs)
			var a: float = lerpf(a0, a1, t)
			pts.append(center + Vector2(cos(a), sin(a)) * (r0 * px_per_m))
	return pts


static func _oriented_rect_to_screen_poly(center_xz: Vector2, w: float, d: float, yaw_deg: float, world_c: Vector2, screen_c: Vector2, ppm: float) -> PackedVector2Array:
	var b: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var hw: float = w * 0.5
	var hd: float = d * 0.5
	var pts: PackedVector2Array = PackedVector2Array()
	var locs: Array[Vector3] = [Vector3(-hw, 0.0, -hd), Vector3(hw, 0.0, -hd), Vector3(hw, 0.0, hd), Vector3(-hw, 0.0, hd)]
	for loc: Vector3 in locs:
		var r: Vector3 = b * loc
		var wp: Vector2 = Vector2(center_xz.x + r.x, center_xz.y + r.z)
		pts.append(screen_c + (wp - world_c) * ppm)
	return pts


static func _segment_box_to_screen_poly(w0: Vector2, w1: Vector2, width_m: float, world_c: Vector2, screen_c: Vector2, ppm: float) -> PackedVector2Array:
	var dir: Vector2 = w1 - w0
	if dir.length_squared() < 0.0001:
		return PackedVector2Array()
	dir = dir.normalized()
	var perp: Vector2 = Vector2(-dir.y, dir.x) * (width_m * 0.5)
	var pts: PackedVector2Array = PackedVector2Array()
	for v: Vector2 in [w0 - perp, w1 - perp, w1 + perp, w0 + perp]:
		pts.append(screen_c + (v - world_c) * ppm)
	return pts


static func _clip_poly_to_circle(poly: PackedVector2Array, c: Vector2, r: float) -> PackedVector2Array:
	const N_CLIP := 24
	var cur: PackedVector2Array = poly
	for i: int in range(N_CLIP):
		if cur.size() < 3:
			return PackedVector2Array()
		var a0: float = (float(i) / float(N_CLIP)) * TAU
		var a1: float = (float(i + 1) / float(N_CLIP)) * TAU
		var p0: Vector2 = c + Vector2(cos(a0), sin(a0)) * r
		var p1: Vector2 = c + Vector2(cos(a1), sin(a1)) * r
		var edge: Vector2 = p1 - p0
		var next: PackedVector2Array = PackedVector2Array()
		for j: int in range(cur.size()):
			var s_pt: Vector2 = cur[j]
			var e_pt: Vector2 = cur[(j + 1) % cur.size()]
			var s_in: bool = edge.cross(s_pt - p0) >= 0.0
			var e_in: bool = edge.cross(e_pt - p0) >= 0.0
			if e_in:
				if not s_in:
					next.append(_line_intersect(s_pt, e_pt, p0, p1))
				next.append(e_pt)
			elif s_in:
				next.append(_line_intersect(s_pt, e_pt, p0, p1))
		cur = next

	if cur.size() < 3:
		return PackedVector2Array()

	const MIN_VERT_DIST_SQ := 0.35 * 0.35
	var dedup: PackedVector2Array = PackedVector2Array()
	for pt: Vector2 in cur:
		if dedup.is_empty() or dedup[dedup.size() - 1].distance_squared_to(pt) >= MIN_VERT_DIST_SQ:
			dedup.append(pt)
	while dedup.size() >= 2 and dedup[dedup.size() - 1].distance_squared_to(dedup[0]) < MIN_VERT_DIST_SQ:
		dedup.remove_at(dedup.size() - 1)
	if dedup.size() < 3:
		return PackedVector2Array()

	var clean: PackedVector2Array = PackedVector2Array()
	var dn: int = dedup.size()
	for k: int in range(dn):
		var prev_pt: Vector2 = dedup[(k - 1 + dn) % dn]
		var cur_pt: Vector2 = dedup[k]
		var next_pt: Vector2 = dedup[(k + 1) % dn]
		var e1: Vector2 = cur_pt - prev_pt
		var e2: Vector2 = next_pt - cur_pt
		if e1.length_squared() < MIN_VERT_DIST_SQ or e2.length_squared() < MIN_VERT_DIST_SQ:
			continue
		if absf(e1.normalized().cross(e2.normalized())) < 0.015:
			continue
		clean.append(cur_pt)

	if clean.size() < 3:
		return PackedVector2Array()

	var area2: float = 0.0
	var cn: int = clean.size()
	for k: int in range(cn):
		var a: Vector2 = clean[k]
		var b: Vector2 = clean[(k + 1) % cn]
		area2 += a.x * b.y - b.x * a.y
	if absf(area2) * 0.5 < 1.5:
		return PackedVector2Array()
	return clean


static func _line_intersect(p1: Vector2, p2: Vector2, p3: Vector2, p4: Vector2) -> Vector2:
	var d1: Vector2 = p2 - p1
	var d2: Vector2 = p4 - p3
	var denom: float = d1.cross(d2)
	if absf(denom) < 1e-6:
		return p2
	var t: float = (p3 - p1).cross(d2) / denom
	return p1 + d1 * t


static func _draw_poly_outline(canvas: Control, poly: PackedVector2Array, col: Color, width: float) -> void:
	if poly.size() < 2:
		return
	var closed: PackedVector2Array = PackedVector2Array(poly)
	closed.append(poly[0])
	canvas.draw_polyline(closed, col, width, true)


# ---------------------------------------------------------------------------
# 7 Domain Static Base Renderers
# ---------------------------------------------------------------------------
func _draw_clipped_poly(canvas: Control, poly: PackedVector2Array, center: Vector2, clip_r: float, fill_col: Color, rim_col: Color = Color(0, 0, 0, 0), rim_w: float = 1.0) -> void:
	var c: PackedVector2Array = _clip_poly_to_circle(poly, center, clip_r)
	if c.size() >= 3:
		canvas.draw_colored_polygon(c, fill_col)
		if rim_col.a > 0.001:
			_draw_poly_outline(canvas, c, rim_col, rim_w)


func _draw_town_static_base(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	var center: Vector2 = sz * 0.5
	var r_inner: float = sz.x * 0.362
	var view_radius_m: float = hud._r30_bound_r
	var px_per_m: float = r_inner / view_radius_m
	var map_wc: Vector2 = Vector2.ZERO

	canvas.draw_circle(center, r_inner + 1.0, Color("#96B778"))
	for m_ang: float in [-165.0, -128.0, -90.0, -52.0, -15.0, 195.0]:
		var ma: float = deg_to_rad(m_ang)
		var mpt: Vector2 = center + Vector2(cos(ma), sin(ma)) * (106.0 * px_per_m)
		if mpt.distance_to(center) <= r_inner:
			canvas.draw_circle(mpt, 11.5 * px_per_m, Color(0.55, 0.72, 0.45, 0.48))

	_draw_clipped_poly(canvas, _annulus_sector_poly(center, hud._r30_mid_r1, view_radius_m + 3.0, 32.0, 148.0, 36, px_per_m), center, r_inner + 0.5, Color("#4D95B5"))
	_draw_clipped_poly(canvas, _annulus_sector_poly(center, 108.0, 118.0, 38.0, 142.0, 28, px_per_m), center, r_inner + 0.2, Color("#5AA4CE", 0.42))

	_draw_clipped_poly(canvas, _annulus_sector_poly(center, hud._r30_mid_r1, hud._r30_harbor_r1, 32.0, 148.0, 28, px_per_m), center, r_inner - 0.6, Color("#D6BE95"), Color("#6F5538"), 1.2)
	for pier_ang: float in [75.0, 96.0, 114.0]:
		var pa_r: float = deg_to_rad(pier_ang)
		var d_p: Vector2 = Vector2(cos(pa_r), sin(pa_r))
		_draw_clipped_poly(canvas, _segment_box_to_screen_poly(d_p * 110.0, d_p * 117.5, 4.2, map_wc, center, px_per_m), center, r_inner - 1.2, Color("#A47043"), Color("#4D2F18"), 1.0)

	canvas.draw_circle(center, hud._r30_mid_r1 * px_per_m, Color("#E3CFA9"))
	canvas.draw_arc(center, hud._r30_mid_r1 * px_per_m, 0.0, TAU, 56, Color("#7A5E3E"), 1.2, true)
	canvas.draw_arc(center, 72.0 * px_per_m, 0.0, TAU, 52, Color(0.75, 0.64, 0.46, 0.72), maxf(2.0, 4.5 * px_per_m), true)

	for arc_seg: Array in [[148.0, 173.0], [187.0, 263.0], [277.0, 353.0], [367.0, 392.0]]:
		var a0: float = float(arc_seg[0])
		var a1: float = float(arc_seg[1])
		var wall_pts: PackedVector2Array = PackedVector2Array()
		for wi: int in range(17):
			var ang: float = deg_to_rad(lerpf(a0, a1, float(wi) / 16.0))
			wall_pts.append(center + Vector2(cos(ang), sin(ang)) * (hud._r30_mid_r1 * 0.991 * px_per_m))
		canvas.draw_polyline(wall_pts, Color("#57412E"), maxf(2.8, 2.5 * px_per_m), true)
		canvas.draw_polyline(wall_pts, Color("#AA967B"), maxf(1.4, 1.3 * px_per_m), true)

	for hwy_d: Array in [
		[Vector2(0.0, -70.0), Vector2(0.0, -view_radius_m - 4.0), 14.0],
		[Vector2(70.0, 0.0), Vector2(view_radius_m + 4.0, 0.0), 14.0],
		[Vector2(-70.0, 0.0), Vector2(-view_radius_m - 4.0, 0.0), 14.0],
	]:
		_draw_clipped_poly(canvas, _segment_box_to_screen_poly(hwy_d[0] as Vector2, hwy_d[1] as Vector2, float(hwy_d[2]), map_wc, center, px_per_m), center, r_inner + 0.2, Color("#F0DFBD"), Color("#57412E"), 1.2)

	canvas.draw_circle(center, hud._r30_upper_r1 * px_per_m, Color("#EFE0C0"))
	canvas.draw_arc(center, hud._r30_upper_r1 * px_per_m, 0.0, TAU, 48, Color("#6C5135"), 1.5, true)
	canvas.draw_arc(center, 39.5 * px_per_m, 0.0, TAU, 44, Color(0.78, 0.68, 0.50, 0.70), maxf(1.8, 3.6 * px_per_m), true)
	canvas.draw_circle(center, hud._r30_crown_r * px_per_m, Color("#F8EDD4"))
	canvas.draw_arc(center, hud._r30_crown_r * px_per_m, 0.0, TAU, 40, Color("#5E432A"), 1.8, true)

	var wf_dir: Vector2 = (hud._r30_wf_plunge_xz - hud._r30_wf_spring_xz).normalized()
	_draw_clipped_poly(canvas, _segment_box_to_screen_poly(hud._r30_wf_spring_xz, hud._r30_wf_plunge_xz + wf_dir * 8.0, 5.2, map_wc, center, px_per_m), center, r_inner - 1.5, Color("#34AFC0"), Color("#1D6C78"), 1.0)
	canvas.draw_circle(center + hud._r30_wf_spring_xz * px_per_m, maxf(3.0, 3.8 * px_per_m), Color("#5CE1EA"))
	var pl_pt: Vector2 = center + hud._r30_wf_plunge_xz * px_per_m
	if pl_pt.distance_to(center) <= r_inner - 2.0:
		canvas.draw_circle(pl_pt, maxf(3.6, 5.5 * px_per_m), Color("#65EAF2"))

	for br_r: float in [45.0, 76.0]:
		var br_ar: float = deg_to_rad(138.0)
		var br_c: Vector2 = Vector2(cos(br_ar), sin(br_ar)) * br_r
		var br_tang: Vector2 = Vector2(-sin(br_ar), cos(br_ar))
		var br_poly: PackedVector2Array = _segment_box_to_screen_poly(br_c - br_tang * 4.2, br_c + br_tang * 4.2, 4.4, map_wc, center, px_per_m)
		if br_poly.size() >= 3:
			canvas.draw_colored_polygon(br_poly, Color("#F3E5C8"))
			_draw_poly_outline(canvas, br_poly, Color("#6C4B2F"), 1.0)

	for st: Dictionary in hud._map_stairs:
		var p0a: Array = st.get("p0", [0, 0, 0]) as Array
		var p1a: Array = st.get("p1", [0, 0, 0]) as Array
		_draw_clipped_poly(canvas, _segment_box_to_screen_poly(Vector2(float(p0a[0]), float(p0a[2])), Vector2(float(p1a[0]), float(p1a[2])), float(st.get("width_m", 5.0)), map_wc, center, px_per_m), center, r_inner - 1.5, Color("#FAF0D7"), Color("#6C4B2F"), 1.0)

	for tw_xz: Vector2 in [
		hud._r30_north_gate_xz + Vector2(-7.2, 0.0), hud._r30_north_gate_xz + Vector2(7.2, 0.0),
		Vector2(89.5, -7.2), Vector2(89.5, 7.2),
		Vector2(-89.5, -7.2), Vector2(-89.5, 7.2),
	]:
		var t_pt: Vector2 = center + tw_xz * px_per_m
		if t_pt.distance_to(center) <= r_inner - 2.0:
			canvas.draw_circle(t_pt, maxf(2.4, 2.6 * px_per_m), Color("#57412E"))
			canvas.draw_circle(t_pt, maxf(1.6, 1.7 * px_per_m), Color("#CDB897"))

	var ar_pt: Vector2 = center + hud._r30_east_arena_xz * px_per_m
	canvas.draw_circle(ar_pt, clampf(8.5 * px_per_m, 5.5, 11.0), Color(0.84, 0.72, 0.54, 0.88))
	canvas.draw_arc(ar_pt, clampf(8.5 * px_per_m, 5.5, 11.0), 0.0, TAU, 20, Color("#6C4B2F"), 1.1, true)

	var ww_pt: Vector2 = center + hud._r30_waterwheel_xz * px_per_m
	if ww_pt.distance_to(center) <= r_inner - 2.5:
		canvas.draw_circle(ww_pt, clampf(4.6 * px_per_m, 3.8, 7.5), Color("#C68E48"))
		canvas.draw_arc(ww_pt, clampf(4.6 * px_per_m, 3.8, 7.5), 0.0, TAU, 16, Color("#4D2F18"), 1.1, true)

	var lh_pt: Vector2 = center + hud._r30_lighthouse_xz * px_per_m
	if lh_pt.distance_to(center) <= r_inner - 2.5:
		canvas.draw_circle(lh_pt, clampf(3.6 * px_per_m, 3.4, 6.5), Color("#3B2212"))
		canvas.draw_circle(lh_pt, clampf(2.6 * px_per_m, 2.4, 5.0), Color("#FFE57F"))

	var f_pt: Vector2 = center + hud._fountain_xz * px_per_m
	var fr: float = clampf(4.4 * px_per_m, 3.6, 7.2)
	canvas.draw_circle(f_pt, fr + 1.2, Color("#4B321F"))
	canvas.draw_circle(f_pt, fr, Color("#3DBCC6"))
	canvas.draw_circle(f_pt, fr * 0.42, Color("#E6FCFC"))

	var wm_pt: Vector2 = center + hud._windmill_xz * px_per_m
	var wm_r: float = clampf(5.0 * px_per_m, 4.0, 8.0)
	canvas.draw_circle(wm_pt, wm_r, Color("#E8D6B4"))
	canvas.draw_arc(wm_pt, wm_r, 0.0, TAU, 18, Color("#4B321F"), 1.2, true)
	canvas.draw_circle(wm_pt, wm_r * 0.44, Color("#C45A36"))
	for b_ang: float in [0.6, 2.17]:
		var v_off: Vector2 = Vector2(cos(b_ang), sin(b_ang)) * (wm_r * 1.15)
		canvas.draw_line(wm_pt - v_off, wm_pt + v_off, Color("#4B321F"), 1.3, true)

	for br: Dictionary in hud._map_bridges:
		var p0a: Array = br.get("p0", [0, 0, 0]) as Array
		var p1a: Array = br.get("p1", [0, 0, 0]) as Array
		_draw_clipped_poly(canvas, _segment_box_to_screen_poly(Vector2(float(p0a[0]), float(p0a[2])), Vector2(float(p1a[0]), float(p1a[2])), float(br.get("width_m", 3.2)), map_wc, center, px_per_m), center, r_inner - 1.5, Color("#D8B172"), Color("#5E3A1E"), 1.1)

	for b: Dictionary in hud._map_buildings:
		_draw_single_building(canvas, b, map_wc, center, r_inner, px_per_m, false)

	var arc_r0: float = hud._r34_arcade_r_inner
	var arc_r1: float = hud._r34_arcade_r_outer + 0.6
	for wing_v: Variant in [[48.0, 88.8], [101.6, 118.4]]:
		var wa: Array = wing_v as Array
		_draw_clipped_poly(canvas, _annulus_sector_poly(center, arc_r0, arc_r1, float(wa[0]), float(wa[1]), 14, px_per_m), center, r_inner - 1.2, Color("#E8AD45", 0.94), Color("#5E3A1E"), 1.1)

	var sv_dir: Vector2 = hud._r34_sea_voyage_xz.normalized()
	if sv_dir.length_squared() < 0.001:
		sv_dir = Vector2(-0.104, 0.995)
	var sv_r_m: float = minf(hud._r34_sea_voyage_xz.length(), view_radius_m - 5.5)
	var sv_pt: Vector2 = center + sv_dir * (sv_r_m * px_per_m)
	if sv_pt.distance_to(center) <= r_inner - 2.5:
		_draw_star_marker(canvas, sv_pt, clampf(5.5 * px_per_m, 4.8, 7.6), Color("#FFE26B"), Color("#4A2B12"), Color("#299EA9"))


func _draw_outskirts_static_base(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	var center: Vector2 = sz * 0.5
	var r_inner: float = sz.x * 0.362
	var map_wc: Vector2 = R34_OUTSKIRTS_VIEW_CENTER
	var px_per_m: float = r_inner / R34_OUTSKIRTS_VIEW_RADIUS_M

	canvas.draw_circle(center, r_inner + 1.0, Color("#96B778"))
	_draw_clipped_poly(canvas, _rect_xz_to_screen_poly(-105.0, 105.0, -156.0, -86.0, map_wc, center, px_per_m), center, r_inner + 0.2, Color("#7AB567"))

	var city_rim_pts: PackedVector2Array = PackedVector2Array()
	for ci: int in range(25):
		var a_city: float = deg_to_rad(lerpf(-155.0, -25.0, float(ci) / 24.0))
		var wpt: Vector2 = Vector2(cos(a_city), sin(a_city)) * hud._r30_mid_r1
		city_rim_pts.append(center + (wpt - map_wc) * px_per_m)
	_draw_clipped_poly(canvas, city_rim_pts, center, r_inner - 1.0, Color("#E3CFA9"), Color("#57412E"), 2.0)

	for tx_off: float in [-7.2, 7.2]:
		var tw_pt: Vector2 = center + (hud._r30_north_gate_xz + Vector2(tx_off, 0.0) - map_wc) * px_per_m
		if tw_pt.distance_to(center) <= r_inner - 2.0:
			canvas.draw_circle(tw_pt, maxf(2.4, 2.6 * px_per_m), Color("#57412E"))
			canvas.draw_circle(tw_pt, maxf(1.5, 1.7 * px_per_m), Color("#CDB897"))

	_draw_clipped_poly(canvas, _rect_xz_to_screen_poly(hud._r34_land_x_min, hud._r34_land_x_max, hud._r34_land_z_north, hud._r34_land_z_south, map_wc, center, px_per_m), center, r_inner - 0.8, Color("#84BE6F"), Color("#537E44"), 1.0)

	for wt_v: Variant in [
		[-84.0, -24.0, -244.0, -162.0, Color("#DFB858")],
		[-81.0, -33.0, -234.0, -176.0, Color("#E7C568")],
		[-76.0, -42.0, -224.0, -190.0, Color("#F0D47E")],
	]:
		var wt: Array = wt_v as Array
		_draw_clipped_poly(canvas, _rect_xz_to_screen_poly(float(wt[0]), float(wt[1]), float(wt[2]), float(wt[3]), map_wc, center, px_per_m), center, r_inner - 1.2, wt[4] as Color, Color("#8D6D34"), 1.0)

	for grove_v: Variant in [[Vector2(40.0, -178.0), 12.0], [Vector2(70.0, -190.0), 14.0], [Vector2(42.0, -222.0), 13.0], [Vector2(70.0, -232.0), 14.0]]:
		var gv: Array = grove_v as Array
		var gc: Vector2 = center + ((gv[0] as Vector2) - map_wc) * px_per_m
		var gr: float = float(gv[1]) * px_per_m
		if gc.distance_to(center) + gr <= r_inner - 1.5:
			canvas.draw_circle(gc, gr, Color(0.35, 0.62, 0.30, 0.65))

	var brook_pts: Array[Vector2] = [Vector2(64.0, -242.0), Vector2(58.0, -220.0), hud._r34_outskirts_brook_bridge_xz, Vector2(54.0, -174.0), Vector2(56.0, -153.5)]
	for bi: int in range(brook_pts.size() - 1):
		_draw_clipped_poly(canvas, _segment_box_to_screen_poly(brook_pts[bi], brook_pts[bi + 1], 4.2, map_wc, center, px_per_m), center, r_inner - 1.5, Color("#3F88B8"), Color("#245B80"), 0.9)

	_draw_clipped_poly(canvas, _rect_xz_to_screen_poly(-34.0, 34.0, -276.0, -236.0, map_wc, center, px_per_m), center, r_inner - 1.2, Color("#DDD0B4"), Color("#765A3D"), 1.1)
	_draw_clipped_poly(canvas, _rect_xz_to_screen_poly(-16.0, 16.0, -296.0, -276.0, map_wc, center, px_per_m), center, r_inner - 1.2, Color("#E7D6B4"), Color("#6C5135"), 1.0)
	_draw_clipped_poly(canvas, _segment_box_to_screen_poly(Vector2(0.0, -89.0), Vector2(0.0, -153.8), 14.0, map_wc, center, px_per_m), center, r_inner + 0.2, Color("#F0DFBD"), Color("#57412E"), 1.3)
	_draw_clipped_poly(canvas, _segment_box_to_screen_poly(Vector2(0.0, -153.5), Vector2(0.0, -236.5), 8.0, map_wc, center, px_per_m), center, r_inner - 1.0, Color("#EAE0C5"), Color("#7A5E3E"), 1.0)
	_draw_clipped_poly(canvas, _segment_box_to_screen_poly(Vector2(0.0, -173.0), hud._r34_outskirts_caravan_xz, 4.0, map_wc, center, px_per_m), center, r_inner - 1.2, Color("#E5D5B2"))
	_draw_clipped_poly(canvas, _segment_box_to_screen_poly(Vector2(0.0, -196.0), Vector2(-36.0, -196.0), 3.8, map_wc, center, px_per_m), center, r_inner - 1.2, Color("#E5D5B2"))

	var ru_pt: Vector2 = center + (hud._r34_outskirts_ruins_xz - map_wc) * px_per_m
	if ru_pt.distance_to(center) <= r_inner - 6.0:
		canvas.draw_arc(ru_pt, clampf(11.5 * px_per_m, 7.0, 14.0), 0.0, TAU, 24, Color("#6F5538"), 1.4, true)
	var np_pt: Vector2 = center + (hud._r34_outskirts_north_pass_xz - map_wc) * px_per_m
	if np_pt.distance_to(center) <= r_inner - 2.5:
		_draw_star_marker(canvas, np_pt, clampf(5.2 * px_per_m, 4.6, 7.0), Color("#FFE169"), Color("#4A2B12"), Color("#D6532D"))


func _draw_highlands_static_base(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	var center: Vector2 = sz * 0.5
	var r_inner: float = sz.x * 0.362
	var map_wc: Vector2 = R37_HIGHLANDS_VIEW_CENTER
	var px_per_m: float = r_inner / R37_HIGHLANDS_VIEW_RADIUS_M

	canvas.draw_circle(center, r_inner + 1.0, Color("#96B778"))
	_draw_clipped_poly(canvas, _rect_xz_to_screen_poly(-86.0, 86.0, -456.0, -294.0, map_wc, center, px_per_m), center, r_inner - 0.8, Color("#82BC6D"), Color("#527B43"), 1.1)
	_draw_clipped_poly(canvas, _rect_xz_to_screen_poly(-14.0, 14.0, -296.0, -276.0, map_wc, center, px_per_m), center, r_inner + 0.2, Color("#E3D3B2"), Color("#6C5135"), 1.0)
	_draw_clipped_poly(canvas, _rect_xz_to_screen_poly(28.0, 78.0, -394.0, -340.0, map_wc, center, px_per_m), center, r_inner - 1.2, Color("#3F88B8"), Color("#22567A"), 1.1)

	var wf_pt: Vector2 = center + (Vector2(72.0, -376.0) - map_wc) * px_per_m
	if wf_pt.distance_to(center) <= r_inner - 2.5:
		canvas.draw_circle(wf_pt, maxf(3.2, 4.5 * px_per_m), Color("#9CF6FF"))

	_draw_clipped_poly(canvas, _rect_xz_to_screen_poly(42.0, 54.0, -370.0, -358.0, map_wc, center, px_per_m), center, r_inner - 1.2, Color("#EAE0C8"), Color("#6D5337"), 1.0)
	_draw_clipped_poly(canvas, _segment_box_to_screen_poly(Vector2(28.0, -364.0), Vector2(42.4, -364.0), 4.0, map_wc, center, px_per_m), center, r_inner - 1.2, Color("#B97A42"), Color("#4D2F18"), 1.0)

	for t_v: Variant in [[-78.0, -24.0, -396.0, -330.0, Color("#DFA347")], [-76.0, -34.0, -394.0, -344.0, Color("#EBBE5B")], [-72.0, -44.0, -392.0, -362.0, Color("#F5D576")]]:
		var ta: Array = t_v as Array
		_draw_clipped_poly(canvas, _rect_xz_to_screen_poly(float(ta[0]), float(ta[1]), float(ta[2]), float(ta[3]), map_wc, center, px_per_m), center, r_inner - 1.2, ta[4] as Color, Color("#8D6D34"), 0.9)

	var wm_pt: Vector2 = center + (Vector2(-56.0, -382.0) - map_wc) * px_per_m
	var wm_r: float = clampf(4.6 * px_per_m, 4.0, 7.2)
	if wm_pt.distance_to(center) + wm_r <= r_inner - 1.5:
		canvas.draw_circle(wm_pt, wm_r, Color("#EFE0C0"))
		canvas.draw_arc(wm_pt, wm_r, 0.0, TAU, 16, Color("#4B321F"), 1.2, true)
		canvas.draw_circle(wm_pt, wm_r * 0.42, Color("#C45A36"))

	_draw_clipped_poly(canvas, _segment_box_to_screen_poly(Vector2(0.0, -290.0), Vector2(0.0, -382.0), 8.2, map_wc, center, px_per_m), center, r_inner + 0.2, Color("#F0DFBD"), Color("#7A5E3E"), 1.0)
	_draw_clipped_poly(canvas, _segment_box_to_screen_poly(Vector2(0.0, -445.0), Vector2(0.0, -476.0), 14.0, map_wc, center, px_per_m), center, r_inner + 0.2, Color("#F0DFBD"), Color("#5E442A"), 1.1)
	_draw_clipped_poly(canvas, _rect_xz_to_screen_poly(-8.0, 8.0, -408.0, -382.0, map_wc, center, px_per_m), center, r_inner - 1.2, Color("#DFD1B4"), Color("#73593D"), 1.0)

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


func _draw_south_bay_static_base(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	var center: Vector2 = sz * 0.5
	var r_inner: float = sz.x * 0.362
	var map_wc: Vector2 = R38_SOUTH_BAY_VIEW_CENTER
	var px_per_m: float = r_inner / R38_SOUTH_BAY_VIEW_RADIUS_M

	canvas.draw_circle(center, r_inner, Color("#1D6E8A"))
	var reef_c: Vector2 = center + (Vector2(0.0, 224.0) - map_wc) * px_per_m
	canvas.draw_circle(reef_c, minf(r_inner - 2.0, 88.0 * px_per_m), Color("#2D8CA6"))

	_draw_clipped_poly(canvas, _rect_xz_to_screen_poly(-64.0, 64.0, 108.0, 127.0, map_wc, center, px_per_m), center, r_inner - 1.2, Color("#C6B28D"), Color("#5E4831"), 1.0)
	_draw_clipped_poly(canvas, _segment_box_to_screen_poly(Vector2(-13.3, 126.3), Vector2(-4.0, 167.0), 6.2, map_wc, center, px_per_m), center, r_inner - 1.2, Color("#EAE0C8"), Color("#6D5337"), 1.1)
	_draw_clipped_poly(canvas, _segment_box_to_screen_poly(Vector2(32.5, 121.2), Vector2(35.0, 171.0), 6.6, map_wc, center, px_per_m), center, r_inner - 1.2, Color("#E7CFA0"), Color("#88673D"), 1.0)
	_draw_clipped_poly(canvas, _rect_xz_to_screen_poly(-46.0, 46.0, 166.0, 214.0, map_wc, center, px_per_m), center, r_inner - 1.2, Color("#EFE0B6"), Color("#967A4F"), 1.1)
	_draw_clipped_poly(canvas, _rect_xz_to_screen_poly(-88.0, -44.0, 194.0, 254.0, map_wc, center, px_per_m), center, r_inner - 1.2, Color("#8EB876"), Color("#4D6C3E"), 1.1)
	_draw_clipped_poly(canvas, _rect_xz_to_screen_poly(44.0, 88.0, 194.0, 258.0, map_wc, center, px_per_m), center, r_inner - 1.2, Color("#DE9D76"), Color("#7F4932"), 1.1)

	for seg_d: Array in [[Vector2(0.0, 212.0), Vector2(0.0, 260.0), 10.5], [Vector2(-46.0, 242.0), Vector2(-22.0, 268.0), 6.0], [Vector2(46.0, 232.0), Vector2(22.0, 268.0), 6.0]]:
		_draw_clipped_poly(canvas, _segment_box_to_screen_poly(seg_d[0] as Vector2, seg_d[1] as Vector2, float(seg_d[2]), map_wc, center, px_per_m), center, r_inner - 1.2, Color("#E4D4B4"), Color("#755B3D"), 0.9)

	var san_c: Vector2 = center + (Vector2(0.0, 284.0) - map_wc) * px_per_m
	var san_r: float = 26.5 * px_per_m
	if san_c.distance_to(center) - san_r <= r_inner:
		canvas.draw_circle(san_c, san_r, Color("#E8DAC0"))
		canvas.draw_arc(san_c, san_r, 0.0, TAU, 28, Color("#6C5236"), 1.3, true)
		canvas.draw_arc(san_c, san_r * 0.56, 0.0, TAU, 20, Color("#3AD7E8"), 1.1, true)

	var camp_pt: Vector2 = center + (Vector2(-15.0, 177.5) - map_wc) * px_per_m
	if camp_pt.distance_to(center) <= r_inner - 3.0:
		canvas.draw_circle(camp_pt, 3.2, Color("#4A2210"))
		canvas.draw_circle(camp_pt, 2.2, Color("#FF8826"))
		canvas.draw_circle(camp_pt, 1.0, Color("#FFE875"))

	var lh_pt: Vector2 = center + (Vector2(74.0, 247.0) - map_wc) * px_per_m
	if lh_pt.distance_to(center) <= r_inner - 3.0:
		_draw_star_marker(canvas, lh_pt, clampf(5.0 * px_per_m, 4.4, 6.8), Color("#FFF0A6"), Color("#7A3214"), Color("#FF9E3D"))

	var boss_pt: Vector2 = center + (Vector2(0.0, 284.0) - map_wc) * px_per_m
	if boss_pt.distance_to(center) <= r_inner - 3.0:
		_draw_star_marker(canvas, boss_pt, clampf(5.4 * px_per_m, 4.8, 7.2), Color("#6AF4FF"), Color("#18324B"), Color("#FFE169"))


func _draw_east_road_static_base(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	var center: Vector2 = sz * 0.5
	var r_inner: float = sz.x * 0.362
	var map_wc: Vector2 = R39_EAST_ROAD_VIEW_CENTER
	var px_per_m: float = r_inner / R39_EAST_ROAD_VIEW_RADIUS_M

	canvas.draw_circle(center, r_inner + 1.0, Color("#96B778"))
	_draw_clipped_poly(canvas, _rect_xz_to_screen_poly(70.0, 265.0, -42.0, 42.0, map_wc, center, px_per_m), center, r_inner + 0.2, Color("#80BA6C"), Color("#527B43"), 1.0)
	for oa: Array in [[112.0, 168.0, -32.0, -10.0], [116.0, 174.0, 10.0, 32.0]]:
		_draw_clipped_poly(canvas, _rect_xz_to_screen_poly(float(oa[0]), float(oa[1]), float(oa[2]), float(oa[3]), map_wc, center, px_per_m), center, r_inner - 1.2, Color("#579846"), Color("#3B692D"), 1.0)
	_draw_clipped_poly(canvas, _segment_box_to_screen_poly(Vector2(70.0, 0.0), Vector2(265.0, 0.0), 14.0, map_wc, center, px_per_m), center, r_inner + 0.2, Color("#F0DFBD"), Color("#5E442A"), 1.3)

	for tz: float in [-7.2, 7.2]:
		var tp: Vector2 = center + (Vector2(89.5, tz) - map_wc) * px_per_m
		if tp.distance_to(center) <= r_inner - 2.0:
			canvas.draw_circle(tp, maxf(2.6, 2.8 * px_per_m), Color("#57412E"))
			canvas.draw_circle(tp, maxf(1.6, 1.8 * px_per_m), Color("#CDB897"))

	_draw_clipped_poly(canvas, _rect_xz_to_screen_poly(143.0, 153.0, -18.0, -9.0, map_wc, center, px_per_m), center, r_inner - 1.2, Color("#D89E38"), Color("#4D2F18"), 1.1)

	for c_xz: Vector2 in [Vector2(188.0, 14.0), Vector2(172.0, 10.5)]:
		var cp: Vector2 = center + (c_xz - map_wc) * px_per_m
		if cp.distance_to(center) <= r_inner - 2.5:
			canvas.draw_circle(cp, 3.2, Color("#4A2210"))
			canvas.draw_circle(cp, 2.0, Color("#FF8826"))

	var ws_pt: Vector2 = center + (Vector2(172.0, -9.5) - map_wc) * px_per_m
	if ws_pt.distance_to(center) <= r_inner - 2.5:
		_draw_diamond_marker(canvas, ws_pt, clampf(4.2 * px_per_m, 3.8, 5.6), Color("#4AE0FF"), Color("#164E6B"))

	var gate_pt: Vector2 = center + (Vector2(232.0, 0.0) - map_wc) * px_per_m
	if gate_pt.distance_to(center) <= r_inner - 2.5:
		_draw_star_marker(canvas, gate_pt, clampf(5.4 * px_per_m, 4.8, 7.2), Color("#FFE169"), Color("#4A2B12"), Color("#3BD9E8"))


func _draw_west_road_static_base(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	var center: Vector2 = sz * 0.5
	var r_inner: float = sz.x * 0.362
	var map_wc: Vector2 = R40_WEST_ROAD_VIEW_CENTER
	var px_per_m: float = r_inner / R40_WEST_ROAD_VIEW_RADIUS_M

	canvas.draw_circle(center, r_inner + 1.0, Color("#96B778"))
	_draw_clipped_poly(canvas, _rect_xz_to_screen_poly(-342.0, -70.0, -45.0, 45.0, map_wc, center, px_per_m), center, r_inner + 0.2, Color("#7EB86A"), Color("#4E7740"), 1.0)

	for gv: Array in [
		[Vector2(-132.0, -24.0), 11.0], [Vector2(-178.0, -26.0), 12.0],
		[Vector2(-150.0, 24.0), 11.0], [Vector2(-202.0, 24.0), 12.0],
		[Vector2(-266.0, -28.0), 10.0], [Vector2(-276.0, 28.0), 10.0],
	]:
		var gc: Vector2 = center + ((gv[0] as Vector2) - map_wc) * px_per_m
		var gr: float = float(gv[1]) * px_per_m
		if gc.distance_to(center) + gr <= r_inner - 1.5:
			canvas.draw_circle(gc, gr, Color(0.30, 0.58, 0.27, 0.68))

	var ruins_c: Vector2 = center + (Vector2(-304.0, 0.0) - map_wc) * px_per_m
	var ruins_r: float = 18.0 * px_per_m
	if ruins_c.distance_to(center) - ruins_r <= r_inner:
		canvas.draw_circle(ruins_c, ruins_r, Color("#E5D6B5"))
		canvas.draw_arc(ruins_c, ruins_r, 0.0, TAU, 32, Color("#6B5338"), 1.3, true)

	_draw_clipped_poly(canvas, _segment_box_to_screen_poly(Vector2(-70.0, 0.0), Vector2(-292.0, 0.0), 14.0, map_wc, center, px_per_m), center, r_inner + 0.2, Color("#F0DFBD"), Color("#5E442A"), 1.3)

	for gx: float in [-89.5, -242.0]:
		for tz: float in [-7.2, 7.2]:
			var tp: Vector2 = center + (Vector2(gx, tz) - map_wc) * px_per_m
			if tp.distance_to(center) <= r_inner - 2.0:
				canvas.draw_circle(tp, maxf(2.4, 2.6 * px_per_m), Color("#57412E"))
				canvas.draw_circle(tp, maxf(1.4, 1.6 * px_per_m), Color("#CDB897"))

	_draw_clipped_poly(canvas, _rect_xz_to_screen_poly(-152.0, -142.0, 10.0, 19.0, map_wc, center, px_per_m), center, r_inner - 1.2, Color("#B87B43"), Color("#4D2F18"), 1.1)

	var mill_pt: Vector2 = center + (Vector2(-322.0, -14.0) - map_wc) * px_per_m
	if mill_pt.distance_to(center) <= r_inner - 3.5:
		canvas.draw_circle(mill_pt, maxf(4.2, 5.2 * px_per_m), Color("#7D5634"))
		canvas.draw_circle(mill_pt, maxf(2.8, 3.4 * px_per_m), Color("#D8C6A8"))

	var conduit_a: Vector2 = center + (Vector2(-312.0, 13.0) - map_wc) * px_per_m
	var conduit_b: Vector2 = center + (Vector2(-284.0, -13.5) - map_wc) * px_per_m
	if conduit_a.distance_to(center) <= r_inner - 2.0 and conduit_b.distance_to(center) <= r_inner - 2.0:
		canvas.draw_line(conduit_a, ruins_c, Color("#3CD5EC"), 1.6, true)
		canvas.draw_line(ruins_c, conduit_b, Color("#3CD5EC"), 1.6, true)

	var camp_pt: Vector2 = center + (Vector2(-252.0, 11.0) - map_wc) * px_per_m
	if camp_pt.distance_to(center) <= r_inner - 2.5:
		canvas.draw_circle(camp_pt, 3.0, Color("#4A2210"))
		canvas.draw_circle(camp_pt, 1.9, Color("#FF8826"))

	var ws_pt: Vector2 = center + (Vector2(-248.0, -9.5) - map_wc) * px_per_m
	if ws_pt.distance_to(center) <= r_inner - 2.5:
		_draw_diamond_marker(canvas, ws_pt, clampf(4.2 * px_per_m, 3.8, 5.6), Color("#4AE0FF"), Color("#164E6B"))

	if ruins_c.distance_to(center) <= r_inner - 2.5:
		_draw_star_marker(canvas, ruins_c, clampf(5.2 * px_per_m, 4.6, 6.8), Color("#FFE169"), Color("#4A2B12"), Color("#3CD5EC"))


func _draw_north_world_static_base(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	var center: Vector2 = sz * 0.5
	var r_inner: float = sz.x * 0.362
	var map_wc: Vector2 = R39_NORTH_WORLD_VIEW_CENTER
	var px_per_m: float = r_inner / R39_NORTH_WORLD_VIEW_RADIUS_M

	canvas.draw_circle(center, r_inner + 1.0, Color("#96B778"))
	_draw_clipped_poly(canvas, _rect_xz_to_screen_poly(-38.0, 38.0, -572.0, -400.0, map_wc, center, px_per_m), center, r_inner + 0.2, Color("#80BA6C"), Color("#527B43"), 1.0)

	var arena_c: Vector2 = center + (Vector2(0.0, -430.0) - map_wc) * px_per_m
	var arena_r: float = 22.0 * px_per_m
	if arena_c.distance_to(center) - arena_r <= r_inner:
		canvas.draw_circle(arena_c, arena_r, Color("#EDE0C4"))
		canvas.draw_arc(arena_c, arena_r, 0.0, TAU, 28, Color("#75583B"), 1.3, true)

	_draw_clipped_poly(canvas, _segment_box_to_screen_poly(Vector2(0.0, -445.0), Vector2(0.0, -572.0), 14.0, map_wc, center, px_per_m), center, r_inner + 0.2, Color("#F0DFBD"), Color("#5E442A"), 1.3)

	for tx: float in [-9.2, 9.2]:
		var tp: Vector2 = center + (Vector2(tx, -462.0) - map_wc) * px_per_m
		if tp.distance_to(center) <= r_inner - 2.0:
			canvas.draw_circle(tp, maxf(2.8, 3.0 * px_per_m), Color("#57412E"))
			canvas.draw_circle(tp, maxf(1.8, 2.0 * px_per_m), Color("#CDB897"))

	var gate_pt: Vector2 = center + (Vector2(0.0, -516.0) - map_wc) * px_per_m
	if gate_pt.distance_to(center) <= r_inner - 2.5:
		_draw_star_marker(canvas, gate_pt, clampf(5.4 * px_per_m, 4.8, 7.2), Color("#FFE169"), Color("#4A2B12"), Color("#3BD9E8"))
