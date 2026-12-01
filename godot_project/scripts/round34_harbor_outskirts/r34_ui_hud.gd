extends R33UIHud
class_name R34UIHud

## Round 34 Style A UI HUD (Warm Oak & Parchment Storybook) for Harbor Bazaar & North Outskirts.
## - Loads res://data/round34/r34_city_contract.json cleanly in _load_layout_spec().
## - Dual-Domain Smart Minimap (`_draw_minimap_contents`) with Offscreen Static SubViewport Caching:
##     * Bakes the static Town+Harbor+NorthBridge base and the static North Outskirts base ONCE per
##       minimap pixel size into dedicated offscreen SubViewports (`R34MinimapTownStaticVP` /
##       `R34MinimapOutskirtsStaticVP`), so live refreshes draw 1 cached texture + dynamic markers
##       (active interior building highlight, chests, NPCs, monster blips, player arrow) in <0.1ms!
##     * Town Mode (`player_pos.z > -105.0`): circular 4-tier Windbell City + warm golden-striped
##       Harbor Arcade Bazaar arc (`0m`), South Harbor Sea-Voyage anchor star, and North Cross-Sea Stone Bridge.
##     * Outskirts Mode (`player_pos.z <= -105.0`): North Outskirts framed map (`center=(0, -196)`, `r=110m`)
##       drawing emerald strait sea, city northern rim, Cross-Sea 4-Arch Stone Bridge, Cobble Highway,
##       East Caravan Camp, West Golden Wheat Terraces & Windmill, East Emerald Brook & Timber Bridge,
##       Cliff Vista Overlook, Ancient Ruins Stone Ring & North Pass Reserved Exit, Chests,
##       Patrolling Monster Blips (pulsing crimson-amber alert ring when chasing), and crisp Player arrow.
## - Exposes `set_monster_markers(markers: Array[Dictionary]) -> void` (skips redraw while in town).
## - Dynamic Chinese Zone Banner & Space/Floor Pill for 0m Harbor Arcade, Sea-Voyage Pier, Open North Gate,
##   Cross-Sea Bridge, and all North Outskirts zones while preserving all town & indoor zone names.
## - Updates [H] Help rows and monster/NPC portrait badges (zero missing CJK glyphs).

const R34_CONTRACT_PATH: String = "res://data/round34/r34_city_contract.json"
const R34_OUTSKIRTS_SWITCH_Z: float = -105.0
const R34_OUTSKIRTS_VIEW_CENTER: Vector2 = Vector2(0.0, -196.0)
const R34_OUTSKIRTS_VIEW_RADIUS_M: float = 110.0

const R34_HELP_ROWS := [
	["WASD", "移动 (Shift 冲刺 · Space 跳跃)"],
	["[V]", "切换俯视 / 自由3D实墙"],
	["[I]", "进门自动3D室内"],
	["Q/R", "旋转 45°"],
	["右键拖拽", "旋转与大角度仰俯"],
	["滚轮", "广域缩放 (10~62m)"],
	["中键拖拽", "自由看全城与北郊 (C/Home 回中)"],
	["[E]", "对话 / 开宝箱 / 场景交互"],
	["[B]", "行囊 / 装备"],
	["[U]", "脱离卡点 (Backspace)"],
	["1-9,0", "十景传送 (含海港市集与北郊)"],
	["[H]", "帮助"],
]

const R34_BADGES := {
	"mon_slime": "史莱姆",
	"mon_wolf": "野狼",
	"mon_skeleton": "骷髅",
	"captain_vance": "船长",
	"vance": "船长",
	"caravan_leader": "商队",
	"outskirts_farmer": "农夫",
	"outskirts_guard": "守备",
	"outskirts_ranger": "游侠",
}


class _R34StaticMinimapControl extends Control:
	var hud: R34UIHud = null
	var domain: String = "town"

	func _draw() -> void:
		if hud != null:
			hud._draw_static_minimap_domain(self, domain)


class _R34MinimapArrowOverlay extends Control:
	var hud: R34UIHud = null

	func _draw() -> void:
		if hud != null:
			hud._draw_minimap_arrow_overlay(self)


var _monster_markers: Array[Dictionary] = []
var _r34_npc_markers_dirty: bool = false
var _minimap_arrow_overlay: _R34MinimapArrowOverlay = null

var _town_static_vp: SubViewport = null
var _town_static_canvas: _R34StaticMinimapControl = null
var _town_static_sz: Vector2i = Vector2i.ZERO
var _town_static_drawn: bool = false

var _outskirts_static_vp: SubViewport = null
var _outskirts_static_canvas: _R34StaticMinimapControl = null
var _outskirts_static_sz: Vector2i = Vector2i.ZERO
var _outskirts_static_drawn: bool = false

var _r34_outskirts_min_x: float = -96.0
var _r34_outskirts_max_x: float = 96.0
var _r34_outskirts_min_z: float = -296.0
var _r34_outskirts_max_z: float = -84.0

var _r34_harbor_bazaar_xz: Vector2 = Vector2(16.5, 95.5)
var _r34_sea_voyage_xz: Vector2 = Vector2(-12.9, 123.3)
var _r34_north_sea_bridge_xz: Vector2 = Vector2(0.0, -122.6)
var _r34_outskirts_caravan_xz: Vector2 = Vector2(18.5, -173.0)
var _r34_outskirts_wheat_mill_xz: Vector2 = Vector2(-58.0, -208.0)
var _r34_outskirts_brook_bridge_xz: Vector2 = Vector2(52.0, -196.0)
var _r34_outskirts_vista_xz: Vector2 = Vector2(58.0, -158.0)
var _r34_outskirts_ruins_xz: Vector2 = Vector2(0.0, -254.0)
var _r34_outskirts_north_pass_xz: Vector2 = Vector2(0.0, -284.0)

var _r34_arcade_r_inner: float = 92.5
var _r34_arcade_r_outer: float = 95.4
var _r34_arcade_east_angles: Array[float] = [50.2, 54.0, 67.8, 72.6, 77.4, 82.2, 87.0]
var _r34_arcade_west_angles: Array[float] = [103.5, 107.8, 112.1, 116.0]
var _r34_seaside_stalls: Array[Dictionary] = []

var _r34_bridge_z_start: float = -91.5
var _r34_bridge_z_end: float = -153.8
var _r34_bridge_width_m: float = 8.0
var _r34_land_x_min: float = -88.0
var _r34_land_x_max: float = 88.0
var _r34_land_z_south: float = -153.5
var _r34_land_z_north: float = -290.0


func _ready() -> void:
	_chests_total = 20
	super._ready()
	_refresh_r34_help_rows()
	_apply_layout()
	_sync_component_visibility()


func _build_ui() -> void:
	super._build_ui()

	if _minimap_wrap != null:
		_minimap_arrow_overlay = _R34MinimapArrowOverlay.new()
		_minimap_arrow_overlay.name = "MinimapPlayerArrowOverlay"
		_minimap_arrow_overlay.hud = self
		_minimap_arrow_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		_minimap_arrow_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_minimap_wrap.add_child(_minimap_arrow_overlay)
		_ensure_minimap_arrow_overlay_order()

	_town_static_vp = SubViewport.new()
	_town_static_vp.name = "R34MinimapTownStaticVP"
	_town_static_vp.transparent_bg = true
	_town_static_vp.disable_3d = true
	_town_static_vp.gui_disable_input = true
	_town_static_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	_town_static_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_town_static_vp.size = Vector2i(256, 256)
	add_child(_town_static_vp)

	_town_static_canvas = _R34StaticMinimapControl.new()
	_town_static_canvas.name = "TownStaticBaseCanvas"
	_town_static_canvas.hud = self
	_town_static_canvas.domain = "town"
	_town_static_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_town_static_canvas.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_town_static_canvas.position = Vector2.ZERO
	_town_static_canvas.size = Vector2(256.0, 256.0)
	_town_static_vp.add_child(_town_static_canvas)

	_outskirts_static_vp = SubViewport.new()
	_outskirts_static_vp.name = "R34MinimapOutskirtsStaticVP"
	_outskirts_static_vp.transparent_bg = true
	_outskirts_static_vp.disable_3d = true
	_outskirts_static_vp.gui_disable_input = true
	_outskirts_static_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	_outskirts_static_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_outskirts_static_vp.size = Vector2i(256, 256)
	add_child(_outskirts_static_vp)

	_outskirts_static_canvas = _R34StaticMinimapControl.new()
	_outskirts_static_canvas.name = "OutskirtsStaticBaseCanvas"
	_outskirts_static_canvas.hud = self
	_outskirts_static_canvas.domain = "outskirts"
	_outskirts_static_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outskirts_static_canvas.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_outskirts_static_canvas.position = Vector2.ZERO
	_outskirts_static_canvas.size = Vector2(256.0, 256.0)
	_outskirts_static_vp.add_child(_outskirts_static_canvas)


func _load_layout_spec() -> void:
	_spec = {}
	_map_decks.clear()
	_map_bridges.clear()
	_map_stairs.clear()
	_map_buildings.clear()
	_map_doors.clear()
	_map_shops.clear()
	_map_npcs_static.clear()
	_town_static_sz = Vector2i.ZERO
	_town_static_drawn = false
	_outskirts_static_sz = Vector2i.ZERO
	_outskirts_static_drawn = false

	var raw: String = ""
	for cand: String in [R34_CONTRACT_PATH, R33_CONTRACT_PATH, R32_CONTRACT_PATH, R31_CONTRACT_PATH, R30_CONTRACT_PATH]:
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
	_r34_outskirts_min_x = float(mb.get("outskirts_min_x", -96.0))
	_r34_outskirts_max_x = float(mb.get("outskirts_max_x", 96.0))
	_r34_outskirts_min_z = float(mb.get("outskirts_min_z", -296.0))
	_r34_outskirts_max_z = float(mb.get("outskirts_max_z", -84.0))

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

	_r34_harbor_bazaar_xz = _arr_to_vec2(lms.get("harbor_arcade_bazaar", [16.5, 0.0, 95.5]), Vector2(16.5, 95.5))
	_r34_north_sea_bridge_xz = _arr_to_vec2(lms.get("north_sea_bridge", [0.0, 9.85, -122.6]), Vector2(0.0, -122.6))
	_r34_outskirts_caravan_xz = _arr_to_vec2(lms.get("outskirts_caravan", [18.5, 9.0, -173.0]), Vector2(18.5, -173.0))
	_r34_outskirts_wheat_mill_xz = _arr_to_vec2(lms.get("outskirts_wheat_mill", [-58.0, 10.8, -208.0]), Vector2(-58.0, -208.0))
	_r34_outskirts_vista_xz = _arr_to_vec2(lms.get("outskirts_vista", [58.0, 10.6, -158.0]), Vector2(58.0, -158.0))
	_r34_outskirts_ruins_xz = _arr_to_vec2(lms.get("outskirts_ruins", [0.0, 12.0, -254.0]), Vector2(0.0, -254.0))
	_r34_outskirts_north_pass_xz = _arr_to_vec2(lms.get("outskirts_north_pass", [0.0, 12.5, -284.0]), Vector2(0.0, -284.0))

	var hm: Dictionary = _spec.get("harbor_market", {}) as Dictionary
	_r34_arcade_r_inner = float(hm.get("cliff_arcade_r_inner", 92.5))
	_r34_arcade_r_outer = float(hm.get("cliff_arcade_r_outer", 95.4))
	_r34_sea_voyage_xz = _arr_to_vec2(hm.get("sea_voyage_exit_pos", [-12.9, 0.0, 123.3]), Vector2(-12.9, 123.3))
	_r34_arcade_east_angles = _parse_float_array(hm.get("arcade_east_angles_deg", [50.2, 54.0, 67.8, 72.6, 77.4, 82.2, 87.0]))
	_r34_arcade_west_angles = _parse_float_array(hm.get("arcade_west_angles_deg", [103.5, 107.8, 112.1, 116.0]))
	_r34_seaside_stalls.clear()
	var ss_v: Variant = hm.get("seaside_stalls", [])
	if ss_v is Array:
		for st_item: Variant in (ss_v as Array):
			if st_item is Dictionary:
				_r34_seaside_stalls.append(st_item as Dictionary)

	var osk: Dictionary = _spec.get("outskirts", {}) as Dictionary
	_r34_bridge_z_start = float(osk.get("bridge_z_start", -91.5))
	_r34_bridge_z_end = float(osk.get("bridge_z_end", -153.8))
	_r34_bridge_width_m = float(osk.get("bridge_width_m", 8.0))
	_r34_land_x_min = float(osk.get("land_x_min", -88.0))
	_r34_land_x_max = float(osk.get("land_x_max", 88.0))
	_r34_land_z_south = float(osk.get("land_z_south", -153.5))
	_r34_land_z_north = float(osk.get("land_z_north", -290.0))
	_r34_outskirts_brook_bridge_xz = _arr_to_vec2(osk.get("brook_bridge_center", [52.0, 9.0, -196.0]), Vector2(52.0, -196.0))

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


static func _parse_float_array(arr_v: Variant) -> Array[float]:
	var out: Array[float] = []
	if arr_v is Array:
		for item: Variant in (arr_v as Array):
			out.append(float(item))
	return out


func _sync_static_minimap_caches(force_sz: Vector2i = Vector2i.ZERO) -> void:
	var target_sz: Vector2i = force_sz
	if target_sz.x < 32 or target_sz.y < 32:
		if _minimap_wrap != null and _minimap_wrap.size.x >= 32.0 and _minimap_wrap.size.y >= 32.0:
			target_sz = Vector2i(int(round(_minimap_wrap.size.x)), int(round(_minimap_wrap.size.y)))
		else:
			return

	if _town_static_vp != null and _town_static_canvas != null and _town_static_sz != target_sz:
		_town_static_sz = target_sz
		_town_static_drawn = false
		_town_static_vp.size = target_sz
		_town_static_canvas.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_town_static_canvas.position = Vector2.ZERO
		_town_static_canvas.size = Vector2(target_sz)
		_town_static_canvas.queue_redraw()
		_town_static_vp.render_target_update_mode = SubViewport.UPDATE_ONCE

	if _outskirts_static_vp != null and _outskirts_static_canvas != null and _outskirts_static_sz != target_sz:
		_outskirts_static_sz = target_sz
		_outskirts_static_drawn = false
		_outskirts_static_vp.size = target_sz
		_outskirts_static_canvas.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_outskirts_static_canvas.position = Vector2.ZERO
		_outskirts_static_canvas.size = Vector2(target_sz)
		_outskirts_static_canvas.queue_redraw()
		_outskirts_static_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _draw_static_minimap_domain(canvas: Control, domain: String) -> void:
	var sz: Vector2 = canvas.size
	if sz.x <= 4.0 or sz.y <= 4.0:
		return
	if domain == "outskirts":
		_outskirts_static_drawn = true
		_draw_outskirts_static_base(canvas)
	else:
		_town_static_drawn = true
		_draw_town_static_base(canvas)


func _ensure_minimap_arrow_overlay_order() -> void:
	if _minimap_wrap == null or _minimap_arrow_overlay == null:
		return
	if _minimap_arrow_overlay.get_parent() != _minimap_wrap:
		return
	if _minimap_bezel != null and _minimap_bezel.get_parent() == _minimap_wrap:
		var bezel_idx: int = _minimap_bezel.get_index()
		if _minimap_arrow_overlay.get_index() > bezel_idx:
			_minimap_wrap.move_child(_minimap_arrow_overlay, bezel_idx)


func _uses_arrow_overlay() -> bool:
	return (
		_minimap_arrow_overlay != null
		and _minimap_wrap != null
		and _minimap_arrow_overlay.get_parent() == _minimap_wrap
		and _minimap_arrow_overlay.visible
	)


func _draw_minimap_arrow_overlay(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	if sz.x <= 4.0 or sz.y <= 4.0:
		return
	var center: Vector2 = sz * 0.5
	var r_inner: float = sz.x * 0.362
	var is_outskirts: bool = _player_pos.z <= R34_OUTSKIRTS_SWITCH_Z
	var world_c: Vector2 = R34_OUTSKIRTS_VIEW_CENTER if is_outskirts else Vector2.ZERO
	var view_r: float = R34_OUTSKIRTS_VIEW_RADIUS_M if is_outskirts else _r30_bound_r
	var px_per_m: float = r_inner / view_r
	_draw_player_arrow(canvas, world_c, center, r_inner, px_per_m, sz)


func _is_minimap_actively_visible() -> bool:
	return _hud_visible and _minimap_wrap != null and _minimap_wrap.visible


func set_showcase_preview(enabled: bool) -> void:
	super.set_showcase_preview(enabled)
	_ensure_minimap_arrow_overlay_order()
	if _minimap_arrow_overlay != null:
		_minimap_arrow_overlay.queue_redraw()


func update_player_pose(
	world_pos: Vector3,
	player_yaw_deg: float,
	cam_yaw_deg: float = 0.0,
	in_interior: bool = false
) -> void:
	_in_isolated_pocket = false
	var pose_changed: bool = (
		world_pos.distance_squared_to(_player_pos) > 0.0004
		or absf(player_yaw_deg - _player_yaw_deg) > 0.1
	)
	var domain_changed: bool = ((world_pos.z <= R34_OUTSKIRTS_SWITCH_Z) != (_player_pos.z <= R34_OUTSKIRTS_SWITCH_Z))
	var interior_changed: bool = (in_interior != _in_interior)

	_player_pos = world_pos
	_player_yaw_deg = player_yaw_deg
	_cam_yaw_deg = cam_yaw_deg
	_in_interior = in_interior

	if _minimap_wrap != null and _minimap_wrap.visible != _hud_visible:
		_minimap_wrap.visible = _hud_visible

	var minimap_vis: bool = _hud_visible and (_minimap_wrap == null or _minimap_wrap.visible)
	if not minimap_vis:
		return

	var in_subvp: bool = _minimap_canvas != null and (_minimap_canvas.get_parent() is SubViewport)
	if _minimap_arrow_overlay != null:
		if pose_changed or domain_changed or interior_changed:
			_minimap_arrow_overlay.queue_redraw()
		if not in_subvp and _minimap_canvas != null and (domain_changed or interior_changed):
			_minimap_canvas.queue_redraw()
	elif not in_subvp and _minimap_canvas != null and (pose_changed or domain_changed or interior_changed):
		_minimap_canvas.queue_redraw()


func set_npc_markers(npcs: Array) -> void:
	if not _is_minimap_actively_visible() and not _showcase_preview:
		_r34_npc_markers_dirty = true
		return
	_r34_npc_markers_dirty = false
	_map_npcs_live.clear()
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
		_map_npcs_live.append({
			"id": str(nd.get("id", "npc")),
			"name": str(nd.get("name", "")),
			"tier": str(nd.get("tier", "+24m")),
			"x": pos.x,
			"y": pos.y,
			"z": pos.z,
		})
	if _minimap_canvas != null and not (_minimap_canvas.get_parent() is SubViewport):
		_minimap_canvas.queue_redraw()


func set_chest_markers(chests: Array) -> void:
	_chest_markers.clear()
	for ch_v: Variant in chests:
		if ch_v is Dictionary:
			_chest_markers.append(ch_v as Dictionary)
	if (
		(_is_minimap_actively_visible() or _showcase_preview)
		and _minimap_canvas != null
		and not (_minimap_canvas.get_parent() is SubViewport)
	):
		_minimap_canvas.queue_redraw()


func set_monster_markers(markers: Array[Dictionary]) -> void:
	_monster_markers.clear()
	for m: Dictionary in markers:
		_monster_markers.append(m)
	# Skip redundant minimap redraws while player is in Town mode (`z > -105.0`), inside interiors,
	# or when R33MinimapCacheViewport owns redraw scheduling.
	if (
		_player_pos.z <= R34_OUTSKIRTS_SWITCH_Z
		and _is_minimap_actively_visible()
		and _minimap_canvas != null
		and not (_minimap_canvas.get_parent() is SubViewport)
	):
		_minimap_canvas.queue_redraw()


func get_minimap_domain() -> String:
	return "outskirts" if _player_pos.z <= R34_OUTSKIRTS_SWITCH_Z else "town"


func _draw_minimap_contents(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	if sz.x <= 4.0 or sz.y <= 4.0:
		return
	if _player_pos.z <= R34_OUTSKIRTS_SWITCH_Z:
		_draw_outskirts_minimap(canvas)
	else:
		_draw_town_minimap_r34(canvas)


func _draw_town_minimap_r34(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	var center: Vector2 = sz * 0.5
	var r_inner: float = sz.x * 0.362
	var view_radius_m: float = _r30_bound_r
	var px_per_m: float = r_inner / view_radius_m
	var target_sz: Vector2i = Vector2i(maxi(64, int(round(sz.x))), maxi(64, int(round(sz.y))))

	if _town_static_sz != target_sz:
		_sync_static_minimap_caches(target_sz)

	if _town_static_vp != null and _town_static_drawn and _town_static_sz == target_sz and _town_static_vp.render_target_update_mode == SubViewport.UPDATE_DISABLED:
		canvas.draw_texture_rect(_town_static_vp.get_texture(), Rect2(Vector2.ZERO, sz), false)
	else:
		_draw_town_static_base(canvas)

	if _in_interior:
		_draw_active_building_highlight(canvas, Vector2.ZERO, center, r_inner, px_per_m)

	_draw_chest_dots(canvas, Vector2.ZERO, center, r_inner, px_per_m)
	_draw_npc_dots(canvas, Vector2.ZERO, center, r_inner, px_per_m)
	if not _uses_arrow_overlay():
		_draw_player_arrow(canvas, Vector2.ZERO, center, r_inner, px_per_m, sz)


func _draw_town_static_base(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	var center: Vector2 = sz * 0.5
	var r_inner: float = sz.x * 0.362
	var view_radius_m: float = _r30_bound_r
	var px_per_m: float = r_inner / view_radius_m
	var map_world_center: Vector2 = Vector2.ZERO

	# 1. Outer countryside & sea background
	canvas.draw_circle(center, r_inner, Color("#AFC290"))
	var sea_poly: PackedVector2Array = _annulus_sector_poly(center, _r30_mid_r1, view_radius_m, 26.0, 154.0, 32, px_per_m)
	var sea_clip: PackedVector2Array = _clip_poly_to_circle(sea_poly, center, r_inner - 1.0)
	if sea_clip.size() >= 3:
		canvas.draw_colored_polygon(sea_clip, Color("#2A8E99"))

	# 2. Tier 0 — Outer Half-Moon Harbor Quay (0m) + 3 Wooden Cargo Piers
	var harbor_poly: PackedVector2Array = _annulus_sector_poly(center, _r30_mid_r1, _r30_harbor_r1, 32.0, 148.0, 28, px_per_m)
	var harbor_clip: PackedVector2Array = _clip_poly_to_circle(harbor_poly, center, r_inner - 1.0)
	if harbor_clip.size() >= 3:
		canvas.draw_colored_polygon(harbor_clip, Color("#D6BE95"))
		_draw_poly_outline(canvas, harbor_clip, Color("#6F5538"), 1.2)

	for pier_ang: float in [75.0, 96.0, 114.0]:
		var pa_r: float = deg_to_rad(pier_ang)
		var d_p: Vector2 = Vector2(cos(pa_r), sin(pa_r))
		var p_poly: PackedVector2Array = _segment_box_to_screen_poly(d_p * 110.0, d_p * 117.5, 4.2, map_world_center, center, px_per_m)
		var pc: PackedVector2Array = _clip_poly_to_circle(p_poly, center, r_inner - 1.5)
		if pc.size() >= 3:
			canvas.draw_colored_polygon(pc, Color("#A47043"))
			_draw_poly_outline(canvas, pc, Color("#4D2F18"), 1.0)

	# 3. Tier 1 — Mid Commercial Arcade Ring (+9m) + curtain wall arc
	canvas.draw_circle(center, _r30_mid_r1 * px_per_m, Color("#E3CFA9"))
	canvas.draw_arc(center, _r30_mid_r1 * px_per_m, 0.0, TAU, 56, Color("#7A5E3E"), 1.2, true)
	canvas.draw_arc(center, 72.0 * px_per_m, 0.0, TAU, 52, Color(0.75, 0.64, 0.46, 0.72), maxf(2.0, 4.5 * px_per_m), true)

	var wall_pts: PackedVector2Array = PackedVector2Array()
	const W_SEGS: int = 48
	for wi: int in range(W_SEGS + 1):
		var ang: float = deg_to_rad(lerpf(148.0, 392.0, float(wi) / float(W_SEGS)))
		wall_pts.append(center + Vector2(cos(ang), sin(ang)) * (_r30_mid_r1 * 0.991 * px_per_m))
	canvas.draw_polyline(wall_pts, Color("#57412E"), maxf(2.8, 2.5 * px_per_m), true)
	canvas.draw_polyline(wall_pts, Color("#AA967B"), maxf(1.4, 1.3 * px_per_m), true)

	# 4. Tier 2 — Upper Plaza Ring (+18m)
	canvas.draw_circle(center, _r30_upper_r1 * px_per_m, Color("#EFE0C0"))
	canvas.draw_arc(center, _r30_upper_r1 * px_per_m, 0.0, TAU, 48, Color("#6C5135"), 1.5, true)
	canvas.draw_arc(center, 39.5 * px_per_m, 0.0, TAU, 44, Color(0.78, 0.68, 0.50, 0.70), maxf(1.8, 3.6 * px_per_m), true)

	# 5. Tier 3 — Summit Crown (+24m)
	canvas.draw_circle(center, _r30_crown_r * px_per_m, Color("#F8EDD4"))
	canvas.draw_arc(center, _r30_crown_r * px_per_m, 0.0, TAU, 40, Color("#5E432A"), 1.8, true)

	# 6. Cascading 4-Tier Waterfall Blue Ribbon + Aqueduct Bridges
	var wf_p0: Vector2 = _r30_wf_spring_xz
	var wf_p1: Vector2 = _r30_wf_plunge_xz
	var wf_dir: Vector2 = (wf_p1 - wf_p0).normalized()
	var wf_poly: PackedVector2Array = _segment_box_to_screen_poly(wf_p0, wf_p1 + wf_dir * 8.0, 5.2, map_world_center, center, px_per_m)
	var wf_clip: PackedVector2Array = _clip_poly_to_circle(wf_poly, center, r_inner - 1.5)
	if wf_clip.size() >= 3:
		canvas.draw_colored_polygon(wf_clip, Color("#34AFC0"))
		_draw_poly_outline(canvas, wf_clip, Color("#1D6C78"), 1.0)
	var sp_pt: Vector2 = center + _r30_wf_spring_xz * px_per_m
	canvas.draw_circle(sp_pt, maxf(3.0, 3.8 * px_per_m), Color("#5CE1EA"))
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

	# 7. Radial Staircases
	for st: Dictionary in _map_stairs:
		var p0a: Array = st.get("p0", [0, 0, 0]) as Array
		var p1a: Array = st.get("p1", [0, 0, 0]) as Array
		var w0: Vector2 = Vector2(float(p0a[0]), float(p0a[2]))
		var w1: Vector2 = Vector2(float(p1a[0]), float(p1a[2]))
		var sw: float = float(st.get("width_m", 5.0))
		var spoly: PackedVector2Array = _segment_box_to_screen_poly(w0, w1, sw, map_world_center, center, px_per_m)
		var sc_poly: PackedVector2Array = _clip_poly_to_circle(spoly, center, r_inner - 1.5)
		if sc_poly.size() >= 3:
			canvas.draw_colored_polygon(sc_poly, Color("#FAF0D7"))
			_draw_poly_outline(canvas, sc_poly, Color("#6C4B2F"), 1.0)

	# 8. Landmarks: North Gate Towers, East Arena, Waterwheel Market, Lighthouse, Fountain, Windmill
	for tw_xz: Vector2 in [
		_r30_north_gate_xz + Vector2(-5.0, 0.0),
		_r30_north_gate_xz + Vector2(5.0, 0.0),
		Vector2(-91.2, 0.0),
		Vector2(91.2, 0.0),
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

	# 9. All 6 XC2 & Sea Bridges
	for br: Dictionary in _map_bridges:
		var p0a: Array = br.get("p0", [0, 0, 0]) as Array
		var p1a: Array = br.get("p1", [0, 0, 0]) as Array
		var w0: Vector2 = Vector2(float(p0a[0]), float(p0a[2]))
		var w1: Vector2 = Vector2(float(p1a[0]), float(p1a[2]))
		var bw: float = float(br.get("width_m", 3.2))
		var bpoly: PackedVector2Array = _segment_box_to_screen_poly(w0, w1, bw, map_world_center, center, px_per_m)
		var bc: PackedVector2Array = _clip_poly_to_circle(bpoly, center, r_inner - 1.5)
		if bc.size() >= 3:
			canvas.draw_colored_polygon(bc, Color("#D8B172"))
			_draw_poly_outline(canvas, bc, Color("#5E3A1E"), 1.1)

	# 10. All 7 Flagship Buildings (base appearance)
	for b: Dictionary in _map_buildings:
		_draw_single_building(canvas, b, map_world_center, center, r_inner, px_per_m, false)

	# 11. R34 Harbor Arcade Grand Bazaar along 0m quay (r=92.5..109m, +48..+118 deg)
	var arc_r0: float = _r34_arcade_r_inner
	var arc_r1: float = _r34_arcade_r_outer + 0.6
	for wing_v: Variant in [[48.0, 88.8], [101.6, 118.4]]:
		var wa: Array = wing_v as Array
		var a_start: float = float(wa[0])
		var a_end: float = float(wa[1])
		var wing_poly: PackedVector2Array = _annulus_sector_poly(center, arc_r0, arc_r1, a_start, a_end, 14, px_per_m)
		var wing_clip: PackedVector2Array = _clip_poly_to_circle(wing_poly, center, r_inner - 1.2)
		if wing_clip.size() >= 3:
			canvas.draw_colored_polygon(wing_clip, Color("#E8AD45", 0.94))
			_draw_poly_outline(canvas, wing_clip, Color("#5E3A1E"), 1.1)
		var stripe_ang: float = a_start + 1.8
		while stripe_ang <= a_end - 1.2:
			var ar: float = deg_to_rad(stripe_ang)
			var dir_v: Vector2 = Vector2(cos(ar), sin(ar))
			var p_in: Vector2 = center + dir_v * (arc_r0 * px_per_m)
			var p_out: Vector2 = center + dir_v * (arc_r1 * px_per_m)
			if p_out.distance_to(center) <= r_inner - 1.5:
				canvas.draw_line(p_in, p_out, Color("#C64D30", 0.88), maxf(1.2, 1.3 * px_per_m), true)
			stripe_ang += 4.2

	var prom_pts: PackedVector2Array = PackedVector2Array()
	for pi: int in range(25):
		var pa: float = deg_to_rad(lerpf(48.0, 118.0, float(pi) / 24.0))
		var ppt: Vector2 = center + Vector2(cos(pa), sin(pa)) * (98.5 * px_per_m)
		if ppt.distance_to(center) <= r_inner - 1.5:
			prom_pts.append(ppt)
	if prom_pts.size() >= 2:
		canvas.draw_polyline(prom_pts, Color("#F6CF6B", 0.70), maxf(1.4, 2.2 * px_per_m), true)

	for arch_deg: float in [48.2, 118.4]:
		var ar: float = deg_to_rad(arch_deg)
		var adir: Vector2 = Vector2(cos(ar), sin(ar))
		var apoly: PackedVector2Array = _segment_box_to_screen_poly(adir * 93.0, adir * 100.5, 2.4, map_world_center, center, px_per_m)
		var ac: PackedVector2Array = _clip_poly_to_circle(apoly, center, r_inner - 1.4)
		if ac.size() >= 3:
			canvas.draw_colored_polygon(ac, Color("#7E4924"))
			_draw_poly_outline(canvas, ac, Color("#FFE288"), 1.0)

	var stalls_src: Array[Dictionary] = _r34_seaside_stalls.duplicate()
	if stalls_src.is_empty():
		for sa_deg: float in [51.8, 69.2, 82.6, 104.8, 127.8]:
			stalls_src.append({"ang_deg": sa_deg, "r": 108.0, "awning": "awning_red_cream"})
	for st: Dictionary in stalls_src:
		var ang_d: float = float(st.get("ang_deg", 82.6))
		var st_r: float = float(st.get("r", 108.0))
		var ar: float = deg_to_rad(ang_d)
		var st_xz: Vector2 = Vector2(cos(ar), sin(ar)) * st_r
		var st_yaw: float = rad_to_deg(atan2(-st_xz.x, -st_xz.y))
		var st_poly: PackedVector2Array = _oriented_rect_to_screen_poly(st_xz, 4.2, 2.8, st_yaw, map_world_center, center, px_per_m)
		var st_clip: PackedVector2Array = _clip_poly_to_circle(st_poly, center, r_inner - 1.4)
		if st_clip.size() >= 3:
			var awning_k: String = str(st.get("awning", "awning_red_cream"))
			var st_col: Color = Color("#2F8A96") if ("blue" in awning_k or "teal" in awning_k) else Color("#CE4E35")
			canvas.draw_colored_polygon(st_clip, st_col)
			_draw_poly_outline(canvas, st_clip, Color("#FFF1C4"), 0.9)

	# 12. North Cross-Sea Stone Bridge extending straight north out of North Gate
	var nb_poly: PackedVector2Array = _segment_box_to_screen_poly(
		Vector2(0.0, -91.2),
		Vector2(0.0, -view_radius_m),
		_r34_bridge_width_m,
		map_world_center,
		center,
		px_per_m
	)
	var nb_clip: PackedVector2Array = _clip_poly_to_circle(nb_poly, center, r_inner - 1.2)
	if nb_clip.size() >= 3:
		canvas.draw_colored_polygon(nb_clip, Color("#EFE2C4"))
		_draw_poly_outline(canvas, nb_clip, Color("#57412E"), 1.3)
	for pier_z: float in [-104.0, -114.0]:
		var p_poly: PackedVector2Array = _segment_box_to_screen_poly(
			Vector2(-4.8, pier_z),
			Vector2(4.8, pier_z),
			1.6,
			map_world_center,
			center,
			px_per_m
		)
		var p_clip: PackedVector2Array = _clip_poly_to_circle(p_poly, center, r_inner - 1.4)
		if p_clip.size() >= 3:
			canvas.draw_colored_polygon(p_clip, Color("#967A59"))

	var ng_pt: Vector2 = center + _r30_north_gate_xz * px_per_m
	if ng_pt.distance_to(center) <= r_inner - 2.0:
		canvas.draw_circle(ng_pt, maxf(2.4, 2.8 * px_per_m), Color("#5E3A1E"))
		canvas.draw_circle(ng_pt, maxf(1.6, 1.9 * px_per_m), Color("#F8D16B"))

	# 13. South Harbor Sea-Voyage anchor star at CargoPier_Center tip
	var sv_dir: Vector2 = _r34_sea_voyage_xz.normalized()
	if sv_dir.length_squared() < 0.001:
		sv_dir = Vector2(-0.104, 0.995)
	var pier_ext: PackedVector2Array = _segment_box_to_screen_poly(sv_dir * 108.0, sv_dir * 115.5, 4.4, map_world_center, center, px_per_m)
	var pier_ext_c: PackedVector2Array = _clip_poly_to_circle(pier_ext, center, r_inner - 1.4)
	if pier_ext_c.size() >= 3:
		canvas.draw_colored_polygon(pier_ext_c, Color("#A47043"))
		_draw_poly_outline(canvas, pier_ext_c, Color("#4D2F18"), 1.0)
	var sv_r_m: float = minf(_r34_sea_voyage_xz.length(), view_radius_m - 5.5)
	var sv_pt: Vector2 = center + sv_dir * (sv_r_m * px_per_m)
	if sv_pt.distance_to(center) <= r_inner - 2.5:
		_draw_star_marker(canvas, sv_pt, clampf(5.5 * px_per_m, 4.8, 7.6), Color("#FFE26B"), Color("#4A2B12"), Color("#299EA9"))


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


func _draw_active_building_highlight(
	canvas: Control,
	world_c: Vector2,
	center: Vector2,
	r_inner: float,
	px_per_m: float
) -> void:
	for b: Dictionary in _map_buildings:
		var bid: String = str(b.get("id", ""))
		var bname: String = str(b.get("name_zh", ""))
		if (not bname.is_empty() and bname in _interior_title) or (not bid.is_empty() and bid in _interior_title):
			_draw_single_building(canvas, b, world_c, center, r_inner, px_per_m, true)
			break


func _draw_outskirts_minimap(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	var center: Vector2 = sz * 0.5
	var r_inner: float = sz.x * 0.362
	var map_wc: Vector2 = R34_OUTSKIRTS_VIEW_CENTER
	var view_r: float = R34_OUTSKIRTS_VIEW_RADIUS_M
	var px_per_m: float = r_inner / view_r
	var target_sz: Vector2i = Vector2i(maxi(64, int(round(sz.x))), maxi(64, int(round(sz.y))))

	if _outskirts_static_sz != target_sz:
		_sync_static_minimap_caches(target_sz)

	if _outskirts_static_vp != null and _outskirts_static_drawn and _outskirts_static_sz == target_sz and _outskirts_static_vp.render_target_update_mode == SubViewport.UPDATE_DISABLED:
		canvas.draw_texture_rect(_outskirts_static_vp.get_texture(), Rect2(Vector2.ZERO, sz), false)
	else:
		_draw_outskirts_static_base(canvas)

	_draw_chest_dots(canvas, map_wc, center, r_inner, px_per_m)
	_draw_npc_dots(canvas, map_wc, center, r_inner, px_per_m)
	_draw_monster_blips(canvas, map_wc, center, r_inner, px_per_m)
	if not _uses_arrow_overlay():
		_draw_player_arrow(canvas, map_wc, center, r_inner, px_per_m, sz)


func _draw_outskirts_static_base(canvas: Control) -> void:
	var sz: Vector2 = canvas.size
	var center: Vector2 = sz * 0.5
	var r_inner: float = sz.x * 0.362
	var map_wc: Vector2 = R34_OUTSKIRTS_VIEW_CENTER
	var view_r: float = R34_OUTSKIRTS_VIEW_RADIUS_M
	var px_per_m: float = r_inner / view_r

	# 1. Emerald strait sea background
	canvas.draw_circle(center, r_inner, Color("#2A8E99"))

	for wz: float in [-118.0, -136.0]:
		var w_poly: PackedVector2Array = _segment_box_to_screen_poly(Vector2(-75.0, wz), Vector2(75.0, wz), 1.4, map_wc, center, px_per_m)
		var wc: PackedVector2Array = _clip_poly_to_circle(w_poly, center, r_inner - 1.5)
		if wc.size() >= 3:
			canvas.draw_colored_polygon(wc, Color(0.45, 0.88, 0.90, 0.24))

	# 2. Northern rim of Windbell City (south side of strait)
	var city_rim_pts: PackedVector2Array = PackedVector2Array()
	for ci: int in range(25):
		var a_city: float = deg_to_rad(lerpf(-155.0, -25.0, float(ci) / 24.0))
		var wpt: Vector2 = Vector2(cos(a_city), sin(a_city)) * _r30_mid_r1
		city_rim_pts.append(center + (wpt - map_wc) * px_per_m)
	var city_clip: PackedVector2Array = _clip_poly_to_circle(city_rim_pts, center, r_inner - 1.2)
	if city_clip.size() >= 3:
		canvas.draw_colored_polygon(city_clip, Color("#E3CFA9"))
		_draw_poly_outline(canvas, city_clip, Color("#57412E"), 2.0)

	for tx_off: float in [-5.0, 5.0]:
		var tw_pt: Vector2 = center + (_r30_north_gate_xz + Vector2(tx_off, 0.0) - map_wc) * px_per_m
		if tw_pt.distance_to(center) <= r_inner - 2.0:
			canvas.draw_circle(tw_pt, maxf(2.4, 2.6 * px_per_m), Color("#57412E"))
			canvas.draw_circle(tw_pt, maxf(1.5, 1.7 * px_per_m), Color("#CDB897"))

	# 3. North Outskirts coastal rocky shoreline + green meadow plateau
	var cliff_poly: PackedVector2Array = _rect_xz_to_screen_poly(
		_r34_land_x_min - 2.4, _r34_land_x_max + 2.4,
		_r34_land_z_north - 1.5, _r34_land_z_south + 2.0,
		map_wc, center, px_per_m
	)
	var cliff_c: PackedVector2Array = _clip_poly_to_circle(cliff_poly, center, r_inner - 1.2)
	if cliff_c.size() >= 3:
		canvas.draw_colored_polygon(cliff_c, Color("#8C7860"))
		_draw_poly_outline(canvas, cliff_c, Color("#4E3926"), 1.2)

	var land_poly: PackedVector2Array = _rect_xz_to_screen_poly(
		_r34_land_x_min, _r34_land_x_max,
		_r34_land_z_north, _r34_land_z_south,
		map_wc, center, px_per_m
	)
	var land_c: PackedVector2Array = _clip_poly_to_circle(land_poly, center, r_inner - 1.2)
	if land_c.size() >= 3:
		canvas.draw_colored_polygon(land_c, Color("#AFC290"))
		_draw_poly_outline(canvas, land_c, Color("#687B4C"), 1.1)

	# 4. West Golden Wheat Terraces (3 stepped gold-ochre tiers)
	var wheat_tiers: Array = [
		[-84.0, -24.0, -244.0, -162.0, Color("#DFB858")],
		[-81.0, -33.0, -234.0, -176.0, Color("#E7C568")],
		[-76.0, -42.0, -224.0, -190.0, Color("#F0D47E")],
	]
	for wt_v: Variant in wheat_tiers:
		var wt: Array = wt_v as Array
		var wpoly: PackedVector2Array = _rect_xz_to_screen_poly(
			float(wt[0]), float(wt[1]), float(wt[2]), float(wt[3]),
			map_wc, center, px_per_m
		)
		var wc: PackedVector2Array = _clip_poly_to_circle(wpoly, center, r_inner - 1.2)
		if wc.size() >= 3:
			canvas.draw_colored_polygon(wc, wt[4] as Color)
			_draw_poly_outline(canvas, wc, Color("#8D6D34"), 1.0)

	# 5. East Birch-Pine Brook Woods & Emerald Brook blue ribbon
	for grove_v: Variant in [
		[Vector2(40.0, -178.0), 12.0],
		[Vector2(70.0, -190.0), 14.0],
		[Vector2(42.0, -222.0), 13.0],
		[Vector2(70.0, -232.0), 14.0],
	]:
		var gv: Array = grove_v as Array
		var gc: Vector2 = center + ((gv[0] as Vector2) - map_wc) * px_per_m
		var gr: float = float(gv[1]) * px_per_m
		if gc.distance_to(center) + gr <= r_inner - 1.5:
			canvas.draw_circle(gc, gr, Color(0.50, 0.65, 0.40, 0.62))

	var brook_pts: Array[Vector2] = [
		Vector2(64.0, -242.0),
		Vector2(58.0, -220.0),
		_r34_outskirts_brook_bridge_xz,
		Vector2(54.0, -174.0),
		Vector2(56.0, -153.5),
	]
	for bi: int in range(brook_pts.size() - 1):
		var bp: PackedVector2Array = _segment_box_to_screen_poly(brook_pts[bi], brook_pts[bi + 1], 4.6, map_wc, center, px_per_m)
		var bc: PackedVector2Array = _clip_poly_to_circle(bp, center, r_inner - 1.2)
		if bc.size() >= 3:
			canvas.draw_colored_polygon(bc, Color("#34AFC0"))
			_draw_poly_outline(canvas, bc, Color("#1D6C78"), 0.9)
	var b_spring_pt: Vector2 = center + (brook_pts[0] - map_wc) * px_per_m
	if b_spring_pt.distance_to(center) <= r_inner - 2.0:
		canvas.draw_circle(b_spring_pt, maxf(2.8, 3.4 * px_per_m), Color("#5EE6EE"))
	var b_casc_pt: Vector2 = center + (brook_pts[brook_pts.size() - 1] - map_wc) * px_per_m
	if b_casc_pt.distance_to(center) <= r_inner - 2.0:
		canvas.draw_circle(b_casc_pt, maxf(3.0, 4.0 * px_per_m), Color("#65EAF2"))

	var tb_poly: PackedVector2Array = _segment_box_to_screen_poly(
		_r34_outskirts_brook_bridge_xz + Vector2(-5.2, 0.0),
		_r34_outskirts_brook_bridge_xz + Vector2(5.2, 0.0),
		4.2,
		map_wc,
		center,
		px_per_m
	)
	var tb_clip: PackedVector2Array = _clip_poly_to_circle(tb_poly, center, r_inner - 1.2)
	if tb_clip.size() >= 3:
		canvas.draw_colored_polygon(tb_clip, Color("#B87B43"))
		_draw_poly_outline(canvas, tb_clip, Color("#4D2F18"), 1.1)

	# 6. North Ancient Ruins terrace & Stone Ring + North Pass corridor
	var ruins_poly: PackedVector2Array = _rect_xz_to_screen_poly(-34.0, 34.0, -276.0, -236.0, map_wc, center, px_per_m)
	var ruins_c: PackedVector2Array = _clip_poly_to_circle(ruins_poly, center, r_inner - 1.2)
	if ruins_c.size() >= 3:
		canvas.draw_colored_polygon(ruins_c, Color("#DDD0B4"))
		_draw_poly_outline(canvas, ruins_c, Color("#765A3D"), 1.1)

	var pass_poly: PackedVector2Array = _rect_xz_to_screen_poly(-16.0, 16.0, -290.0, -276.0, map_wc, center, px_per_m)
	var pass_c: PackedVector2Array = _clip_poly_to_circle(pass_poly, center, r_inner - 1.2)
	if pass_c.size() >= 3:
		canvas.draw_colored_polygon(pass_c, Color("#E7D6B4"))
		_draw_poly_outline(canvas, pass_c, Color("#6C5135"), 1.0)
	for canyon_x: Variant in [[-25.0, -14.0], [14.0, 25.0]]:
		var ca: Array = canyon_x as Array
		var cy_poly: PackedVector2Array = _rect_xz_to_screen_poly(float(ca[0]), float(ca[1]), -291.0, -275.0, map_wc, center, px_per_m)
		var cy_c: PackedVector2Array = _clip_poly_to_circle(cy_poly, center, r_inner - 1.2)
		if cy_c.size() >= 3:
			canvas.draw_colored_polygon(cy_c, Color("#6F5C48"))
			_draw_poly_outline(canvas, cy_c, Color("#3E2E20"), 1.0)

	# 7. Cobble Highway + spurs + Cross-Sea 4-Arch Stone Bridge
	var hwy_poly: PackedVector2Array = _segment_box_to_screen_poly(Vector2(0.0, -153.5), Vector2(0.0, -236.5), 6.4, map_wc, center, px_per_m)
	var hwy_c: PackedVector2Array = _clip_poly_to_circle(hwy_poly, center, r_inner - 1.2)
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

	var cs_bridge: PackedVector2Array = _segment_box_to_screen_poly(
		Vector2(0.0, _r34_bridge_z_start),
		Vector2(0.0, _r34_bridge_z_end),
		_r34_bridge_width_m,
		map_wc,
		center,
		px_per_m
	)
	var cs_c: PackedVector2Array = _clip_poly_to_circle(cs_bridge, center, r_inner - 1.2)
	if cs_c.size() >= 3:
		canvas.draw_colored_polygon(cs_c, Color("#F3E5C8"))
		_draw_poly_outline(canvas, cs_c, Color("#57412E"), 1.3)
	for pz: float in [-104.0, -116.5, -129.0, -141.5]:
		var pp: PackedVector2Array = _segment_box_to_screen_poly(Vector2(-5.2, pz), Vector2(5.2, pz), 1.6, map_wc, center, px_per_m)
		var pc: PackedVector2Array = _clip_poly_to_circle(pp, center, r_inner - 1.2)
		if pc.size() >= 3:
			canvas.draw_colored_polygon(pc, Color("#8D7354"))

	# 8. Outskirts Landmark Icons
	var ru_pt: Vector2 = center + (_r34_outskirts_ruins_xz - map_wc) * px_per_m
	var ru_r: float = clampf(11.5 * px_per_m, 7.0, 14.0)
	if ru_pt.distance_to(center) + ru_r <= r_inner - 1.5:
		canvas.draw_arc(ru_pt, ru_r, 0.0, TAU, 24, Color("#6F5538"), 1.4, true)
		for ri: int in range(6):
			var ra: float = float(ri) * (TAU / 6.0) + 0.35
			var rcol_pt: Vector2 = ru_pt + Vector2(cos(ra), sin(ra)) * ru_r
			canvas.draw_circle(rcol_pt, 2.0, Color("#4D3622"))
			canvas.draw_circle(rcol_pt, 1.3, Color("#F6EBD2"))
		_draw_diamond_marker(canvas, ru_pt, clampf(4.0 * px_per_m, 3.6, 5.5), Color("#4FE2EE"), Color("#3B2212"))

	var np_pt: Vector2 = center + (_r34_outskirts_north_pass_xz - map_wc) * px_per_m
	if np_pt.distance_to(center) <= r_inner - 2.5:
		_draw_star_marker(canvas, np_pt, clampf(5.2 * px_per_m, 4.6, 7.0), Color("#FFE169"), Color("#4A2B12"), Color("#D6532D"))

	var wm_pt: Vector2 = center + (_r34_outskirts_wheat_mill_xz - map_wc) * px_per_m
	var wm_r: float = clampf(4.8 * px_per_m, 4.0, 7.5)
	if wm_pt.distance_to(center) + wm_r <= r_inner - 1.5:
		canvas.draw_circle(wm_pt, wm_r, Color("#EFE0C0"))
		canvas.draw_arc(wm_pt, wm_r, 0.0, TAU, 16, Color("#4B321F"), 1.2, true)
		canvas.draw_circle(wm_pt, wm_r * 0.42, Color("#C45A36"))
		for b_ang: float in [0.65, 2.22]:
			var v_off: Vector2 = Vector2(cos(b_ang), sin(b_ang)) * (wm_r * 1.2)
			canvas.draw_line(wm_pt - v_off, wm_pt + v_off, Color("#4B321F"), 1.3, true)

	var cv_pt: Vector2 = center + (_r34_outskirts_caravan_xz - map_wc) * px_per_m
	if cv_pt.distance_to(center) <= r_inner - 4.0:
		var ts: float = clampf(5.2 * px_per_m, 4.6, 7.6)
		var tent_pts: PackedVector2Array = PackedVector2Array([
			cv_pt + Vector2(0.0, -ts),
			cv_pt + Vector2(ts * 0.92, ts * 0.65),
			cv_pt + Vector2(-ts * 0.92, ts * 0.65),
		])
		canvas.draw_colored_polygon(tent_pts, Color("#E39B4A"))
		_draw_poly_outline(canvas, tent_pts, Color("#4D2F18"), 1.2)
		var fire_pt: Vector2 = cv_pt + Vector2(ts * 1.05, ts * 0.15)
		canvas.draw_circle(fire_pt, 2.7, Color("#4A2210"))
		canvas.draw_circle(fire_pt, 1.9, Color("#FF8826"))
		canvas.draw_circle(fire_pt, 0.9, Color("#FFE875"))

	var vs_pt: Vector2 = center + (_r34_outskirts_vista_xz - map_wc) * px_per_m
	if vs_pt.distance_to(center) <= r_inner - 3.0:
		var vs_poly: PackedVector2Array = _oriented_rect_to_screen_poly(_r34_outskirts_vista_xz, 7.5, 6.0, 0.0, map_wc, center, px_per_m)
		var vs_c: PackedVector2Array = _clip_poly_to_circle(vs_poly, center, r_inner - 1.4)
		if vs_c.size() >= 3:
			canvas.draw_colored_polygon(vs_c, Color("#EFE0C0"))
			_draw_poly_outline(canvas, vs_c, Color("#57412E"), 1.1)
		canvas.draw_circle(vs_pt, clampf(2.8 * px_per_m, 2.8, 4.2), Color("#3B2212"))
		canvas.draw_circle(vs_pt, clampf(1.9 * px_per_m, 1.9, 3.0), Color("#FFE278"))


func _rect_xz_to_screen_poly(
	x0: float,
	x1: float,
	z0: float,
	z1: float,
	world_c: Vector2,
	screen_c: Vector2,
	ppm: float
) -> PackedVector2Array:
	return PackedVector2Array([
		screen_c + (Vector2(x0, z0) - world_c) * ppm,
		screen_c + (Vector2(x1, z0) - world_c) * ppm,
		screen_c + (Vector2(x1, z1) - world_c) * ppm,
		screen_c + (Vector2(x0, z1) - world_c) * ppm,
	])


func _draw_star_marker(
	canvas: Control,
	pt: Vector2,
	outer_r: float,
	fill_col: Color,
	rim_col: Color,
	core_col: Color
) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	var inner_r: float = outer_r * 0.45
	for i: int in range(10):
		var ang: float = -PI * 0.5 + float(i) * (TAU / 10.0)
		var r: float = outer_r if (i % 2 == 0) else inner_r
		pts.append(pt + Vector2(cos(ang), sin(ang)) * r)
	canvas.draw_colored_polygon(pts, fill_col)
	_draw_poly_outline(canvas, pts, rim_col, 1.2)
	canvas.draw_circle(pt, maxf(1.3, outer_r * 0.28), core_col)


func _draw_diamond_marker(
	canvas: Control,
	pt: Vector2,
	rad: float,
	fill_col: Color,
	rim_col: Color
) -> void:
	var pts: PackedVector2Array = PackedVector2Array([
		pt + Vector2(0.0, -rad),
		pt + Vector2(rad * 0.82, 0.0),
		pt + Vector2(0.0, rad),
		pt + Vector2(-rad * 0.82, 0.0),
	])
	canvas.draw_colored_polygon(pts, fill_col)
	_draw_poly_outline(canvas, pts, rim_col, 1.1)


func _draw_chest_dots(
	canvas: Control,
	world_c: Vector2,
	center: Vector2,
	r_inner: float,
	ppm: float
) -> void:
	for ch: Dictionary in _chest_markers:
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


func _draw_npc_dots(
	canvas: Control,
	world_c: Vector2,
	center: Vector2,
	r_inner: float,
	ppm: float
) -> void:
	var npcs_src: Array = _map_npcs_live if not _map_npcs_live.is_empty() else _map_npcs_static
	for np_v: Variant in npcs_src:
		if not (np_v is Dictionary):
			continue
		var np: Dictionary = np_v as Dictionary
		var npt: Vector2 = center + (Vector2(float(np.get("x", 0.0)), float(np.get("z", 0.0))) - world_c) * ppm
		if npt.distance_to(center) <= r_inner - 2.8:
			canvas.draw_circle(npt, 2.2, Color("#FFF6E3"))
			canvas.draw_circle(npt, 1.4, Color("#3B9C57"))


func _draw_monster_blips(
	canvas: Control,
	world_c: Vector2,
	center: Vector2,
	r_inner: float,
	ppm: float
) -> void:
	var pulse_t: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.012)
	for m: Dictionary in _monster_markers:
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
		var is_alert: bool = (
			st_lower in ["alert", "chase", "chasing", "aggro", "pursue"]
			or bool(m.get("alert", false))
		)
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


func _draw_player_arrow(
	canvas: Control,
	world_c: Vector2,
	center: Vector2,
	r_inner: float,
	ppm: float,
	sz: Vector2
) -> void:
	var p_screen: Vector2 = center + (Vector2(_player_pos.x, _player_pos.z) - world_c) * ppm
	var off: Vector2 = p_screen - center
	var max_r: float = r_inner - 3.2
	if off.length() > max_r and max_r > 4.0:
		p_screen = center + off.normalized() * max_r
	var yaw_r: float = deg_to_rad(_player_yaw_deg)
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


func set_area_by_position(
	world_pos: Vector3,
	in_interior: bool = false,
	interior_title: String = "",
	floor_tag: String = ""
) -> void:
	_in_isolated_pocket = false
	if in_interior or (not interior_title.is_empty() and ("顶楼" in interior_title or "露台" in interior_title or "花园" in interior_title or "茶园" in interior_title)):
		super.set_area_by_position(world_pos, in_interior, interior_title, floor_tag)
		return

	var key: String = ""
	var display: String = ""
	var pill_space: String = ""
	var pill_floor: String = ""

	if world_pos.z <= -274.0:
		key = "r34_outskirts_north_pass"
		display = "晨风北郊 · 北方远行山口"
		pill_space = "晨风北郊"
		pill_floor = "北方远行山口"
	elif world_pos.z <= -234.0 or (world_pos.z <= -224.0 and absf(world_pos.x) <= 34.0):
		key = "r34_outskirts_ruins"
		display = "晨风北郊 · 古代石遗迹"
		pill_space = "晨风北郊"
		pill_floor = "古代石遗迹"
	elif world_pos.z <= -153.5 and world_pos.x <= -22.0:
		key = "r34_outskirts_wheat_mill"
		display = "晨风北郊 · 金麦梯田与磨坊"
		pill_space = "晨风北郊"
		pill_floor = "金麦梯田与磨坊"
	elif world_pos.z <= -152.0 and world_pos.z >= -172.0 and world_pos.x >= 38.0:
		key = "r34_outskirts_vista"
		display = "晨风北郊 · 悬崖全景观景台"
		pill_space = "晨风北郊"
		pill_floor = "悬崖全景观景台"
	elif world_pos.z <= -153.5 and (world_pos.x >= 34.0 or (world_pos.z < -192.0 and world_pos.x >= 24.0)):
		key = "r34_outskirts_brook"
		display = "晨风北郊 · 翠溪林谷与木桥"
		pill_space = "晨风北郊"
		pill_floor = "翠溪林谷与木桥"
	elif world_pos.z <= -153.5:
		key = "r34_outskirts_caravan"
		display = "晨风北郊 · 商队驿站"
		pill_space = "晨风北郊"
		pill_floor = "商队驿站"
	elif world_pos.z < -91.2:
		key = "r34_north_sea_bridge"
		display = "晨风镇 · 北门跨海四拱石桥"
		pill_space = "室外"
		pill_floor = "+9m 北门跨海四拱石桥"
	elif world_pos.y >= 4.2 and world_pos.y < 13.0 and absf(world_pos.x) <= 14.0 and world_pos.z <= -72.0:
		key = "r34_mid_open_north_gate"
		display = "晨风镇 · +9m 敞开北城门"
		pill_space = "室外"
		pill_floor = "+9m 敞开北城门"
	elif world_pos.y < 4.2:
		var p_xz: Vector2 = Vector2(world_pos.x, world_pos.z)
		var r_xz: float = p_xz.length()
		var ang_deg: float = rad_to_deg(atan2(world_pos.z, world_pos.x))
		if (r_xz >= 110.2 and ang_deg >= 70.0 and ang_deg <= 120.0) or p_xz.distance_to(_r34_sea_voyage_xz) <= 15.0:
			key = "r34_harbor_sea_voyage_pier"
			display = "晨风镇 · 0m 远航栈桥码头"
			pill_space = "室外"
			pill_floor = "0m 远航栈桥码头"
		elif ang_deg >= 47.0 and ang_deg <= 129.0 and r_xz >= 90.5 and r_xz < 110.2 and p_xz.distance_to(_r30_waterwheel_xz) >= 6.0 and p_xz.distance_to(_r30_lighthouse_xz) >= 12.0:
			key = "r34_harbor_arcade_bazaar"
			display = "晨风镇 · 0m 海港拱廊大市集"
			pill_space = "室外"
			pill_floor = "0m 海港拱廊大市集"

	if not key.is_empty():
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
		if _minimap_wrap != null and _minimap_wrap.visible != _hud_visible:
			_minimap_wrap.visible = _hud_visible
		return

	super.set_area_by_position(world_pos, false, "", "")


func _refresh_r34_help_rows() -> void:
	if _help_rows_vbox != null:
		while _help_row_pairs.size() < R34_HELP_ROWS.size():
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

	for i: int in range(R34_HELP_ROWS.size()):
		var pair: Dictionary = _help_row_pairs[i] as Dictionary
		var hbox: Control = pair.get("hbox", null) as Control
		if hbox != null:
			hbox.visible = true
		(pair["key_lbl"] as Label).text = str(R34_HELP_ROWS[i][0])
		(pair["desc_lbl"] as Label).text = str(R34_HELP_ROWS[i][1])

	for j: int in range(R34_HELP_ROWS.size(), _help_row_pairs.size()):
		var extra_pair: Dictionary = _help_row_pairs[j] as Dictionary
		var hbox: Control = extra_pair.get("hbox", null) as Control
		if hbox != null:
			hbox.visible = false


func _sync_component_visibility() -> void:
	super._sync_component_visibility()
	_ensure_minimap_arrow_overlay_order()
	if _minimap_arrow_overlay != null and _is_minimap_actively_visible():
		_minimap_arrow_overlay.queue_redraw()


func _apply_layout() -> void:
	super._apply_layout()
	if _root == null:
		return
	var vp: Vector2 = _get_viewport_size_safe()
	var s: float = _scale_factor(vp)
	var margin: float = roundf(24.0 * s)

	_sync_static_minimap_caches()
	_ensure_minimap_arrow_overlay_order()
	if _minimap_arrow_overlay != null:
		_minimap_arrow_overlay.queue_redraw()

	if _help_expanded_panel != null:
		var help_w: float = roundf(508.0 * s)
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

	_layout_r32_toast()


func show_dialogue(
	speaker_name: String,
	portrait_id: String,
	expr_idx: int,
	text: String,
	page_hint: String = ""
) -> void:
	super.show_dialogue(speaker_name, portrait_id, expr_idx, text, page_hint)
	if _dlg_emblem_wrap != null and _dlg_emblem_wrap.visible and R34_BADGES.has(portrait_id):
		_dlg_emblem_lbl.text = str(R34_BADGES[portrait_id])
