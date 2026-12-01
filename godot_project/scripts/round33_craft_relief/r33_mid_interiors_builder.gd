extends Node
class_name R33MidInteriorsBuilder

## Round 33 Mid-Ring (+9.0m) In-Place Multi-Floor Buildings & Rooftop Gardens
##
## Builds all 4 Mid-Ring playable in-place buildings via R33BuildingKit & R33Materials:
##   - Full 3D facade relief craft (tavern / smithy / alchemy / bakery) + lower_wall_tex masonry ground floors
##   - Floor-bound exterior stairs (attach_floor_idx 0/1) & rooftop landings parented under rooftop_grp (zero floating during 1F cutaway)
##   - Sealed < 0.90m exterior wall-to-stair crevices via R33Kit.seal_wall_stair_crevice (zero pinch traps, 0 ZF2)
##   1. grand_tavern    (B1 Wine Cellar / 1F Hearth Bar & Marta 30G Inn / 2F Suites + East Stair + Front-East Cliff Bridge Vestibule)
##   2. hawk_smithy     (1F Heavy Forge & Weapon Shop / 2F Armory Gallery w/ Smooth Cylinder Pedestals + West Iron-Oak Stair + East Parkour Link)
##   3. alchemy_atelier (1F Potion & Curio Shops / 2F Distillation Lab & Greenhouse / Rooftop Herb Garden + 2-Flight East Stair + Sky-Bridge Mouth)
##   4. mia_bakery      (1F Brick Oven & Locked Mia 4-Line Counter / 2F Tea Salon / Rooftop Tea Garden + 2-Flight West Stair + East Parkour Link)

const R27Props3D := preload("res://scripts/round27_nextgen/r27_prop_3d_library.gd")
const R33Mats := preload("res://scripts/round33_craft_relief/r33_materials.gd")
const R33Kit := preload("res://scripts/round33_craft_relief/r33_building_kit.gd")

const LAYER_WALKABLE: int = R33Kit.LAYER_WALKABLE
const LAYER_SOLID: int = R33Kit.LAYER_SOLID
const LAYER_GUARDRAIL: int = R33Kit.LAYER_GUARDRAIL

## Verbatim locked 4 Chinese lines [1, 0, 2, 3] for Mia — DO NOT alter a single character.
const LOCKED_MIA_LINES: Array[String] = [
	"早安，艾伦！刚出炉的蜂蜜面包香气飘满整条街呢，你准备出北门巡逻吗？",
	"我往你的行囊里放好了 4 份治疗草药和 3 瓶魔力以太，战斗中按【道具】就能立刻使用哦。",
	"还有个小诀窍：战斗中全队共享一条【极限槽】，攻击和受伤都会攒满它，100% 时能发动金色合击必杀！",
	"巴隆会用重盾守住前排，莉娜的星辉愈疗能同时治疗全队，快去北门外和他们汇合吧！",
]

var _world_parent: Node3D = null
var _mats: R33Mats = null
var _contract: Dictionary = {}

var _buildings: Array[Dictionary] = []
var _npc_anchors: Array[Dictionary] = []
var _shop_anchors: Array[Dictionary] = []
var _interact_anchors: Array[Dictionary] = []
var _audit_items: Array[Dictionary] = []
var _rail_posts: Array[Dictionary] = []

var _flame_plumes: Array[Dictionary] = []
var _bellows_boards: Array[Dictionary] = []
var _floating_crystals: Array[Dictionary] = []
var _windbell_pendulums: Array[Dictionary] = []
var _anim_time: float = 0.0


func setup(
	p_world_parent: Node3D,
	p_mats_or_int: Variant,
	p_contract_or_mats: Variant = {},
	p_contract: Dictionary = {}
) -> void:
	_world_parent = p_world_parent
	if p_mats_or_int is R33Mats:
		_mats = p_mats_or_int as R33Mats
		_contract = p_contract_or_mats as Dictionary if p_contract_or_mats is Dictionary else p_contract
	else:
		if _world_parent == null and p_mats_or_int is Node3D:
			_world_parent = p_mats_or_int as Node3D
		_mats = p_contract_or_mats as R33Mats
		_contract = p_contract
	_clear_state()


func build_all() -> void:
	if _world_parent == null or _mats == null:
		return
	_clear_state()
	var cmap: Dictionary = _index_contract_buildings(_contract)
	_build_grand_tavern(cmap)
	_build_hawk_smithy(cmap)
	_build_alchemy_atelier(cmap)
	_build_mia_bakery(cmap)


func _clear_state() -> void:
	for bld: Dictionary in _buildings:
		var root: Node3D = bld.get("root", null) as Node3D
		if root != null and is_instance_valid(root):
			root.queue_free()
	_buildings.clear()
	_npc_anchors.clear()
	_shop_anchors.clear()
	_interact_anchors.clear()
	_audit_items.clear()
	_rail_posts.clear()
	_flame_plumes.clear()
	_bellows_boards.clear()
	_floating_crystals.clear()
	_windbell_pendulums.clear()
	_anim_time = 0.0


func step_animations(dt: float) -> void:
	if dt <= 0.0:
		return
	_anim_time += dt

	for fp: Dictionary in _flame_plumes:
		var fn: Node3D = fp.get("node", null) as Node3D
		if fn != null and is_instance_valid(fn):
			var ph: float = float(fp.get("phase", 0.0))
			var pulse: float = 1.0 + 0.09 * sin(_anim_time * 7.8 + ph) + 0.05 * cos(_anim_time * 13.4 + ph * 1.7)
			fn.scale = Vector3(1.0 + 0.04 * sin(_anim_time * 6.0 + ph), pulse, 1.0 + 0.04 * cos(_anim_time * 5.2 + ph))
			fn.rotation_degrees.y = sin(_anim_time * 2.6 + ph) * 8.0

	for bb: Dictionary in _bellows_boards:
		var bn: Node3D = bb.get("node", null) as Node3D
		if bn != null and is_instance_valid(bn):
			var base_y: float = float(bb.get("base_y", 0.90))
			var ph2: float = float(bb.get("phase", 0.0))
			var s: float = 0.5 + 0.5 * sin(_anim_time * 2.4 + ph2)
			bn.position.y = base_y + s * 0.14
			bn.rotation_degrees.x = s * 10.0

	for fc: Dictionary in _floating_crystals:
		var cn: Node3D = fc.get("node", null) as Node3D
		if cn != null and is_instance_valid(cn):
			var by: float = float(fc.get("base_y", 5.60))
			var ph3: float = float(fc.get("phase", 0.0))
			cn.position.y = by + sin(_anim_time * 2.2 + ph3) * 0.06
			cn.rotation_degrees.y = wrapf(cn.rotation_degrees.y + dt * 42.0, -180.0, 180.0)

	for wb: Dictionary in _windbell_pendulums:
		var wn: Node3D = wb.get("node", null) as Node3D
		if wn != null and is_instance_valid(wn):
			var ph4: float = float(wb.get("phase", 0.0))
			wn.rotation_degrees.z = sin(_anim_time * 1.85 + ph4) * 5.5
			wn.rotation_degrees.x = cos(_anim_time * 1.35 + ph4) * 2.8


func get_buildings() -> Array[Dictionary]:
	return _buildings.duplicate()


func get_exterior_shells() -> Array[Dictionary]:
	return _buildings.duplicate()


func get_interior_halls() -> Array[Dictionary]:
	return _buildings.duplicate()


func get_npc_anchors() -> Array[Dictionary]:
	return _npc_anchors.duplicate()


func get_shop_anchors() -> Array[Dictionary]:
	return _shop_anchors.duplicate()


func get_interact_anchors() -> Array[Dictionary]:
	return _interact_anchors.duplicate()


func get_audit_items() -> Array[Dictionary]:
	return _audit_items.duplicate()


# ---------------------------------------------------------------------------
# Contract Merge & Coordinate Conversion Helpers
# ---------------------------------------------------------------------------
func _index_contract_buildings(contract: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var raw_list: Variant = contract.get("buildings", [])
	if raw_list is Array:
		for bv: Variant in (raw_list as Array):
			if bv is Dictionary:
				var bd: Dictionary = bv as Dictionary
				var bid: String = str(bd.get("id", ""))
				if not bid.is_empty():
					out[bid] = bd
	return out


func _merge_contract_cfg(cmap: Dictionary, bid: String, defaults: Dictionary) -> Dictionary:
	var cfg: Dictionary = defaults.duplicate(true)
	if cmap.has(bid):
		var c: Dictionary = cmap[bid] as Dictionary
		for key_s: String in [
			"name_zh", "center", "face_target_xz", "size", "plinth_y", "floors",
			"door_style", "door_width", "door_height", "has_basement_cutout",
			"has_rooftop_garden", "rooftop_label_zh", "wall_tex", "lower_wall_tex",
			"facade_style", "ext_stair_side", "plinth_tex", "roof_tex", "floor_tex", "floor_2f_tex"
		]:
			if c.has(key_s):
				cfg[key_s] = c[key_s]
	return cfg


func _build_bld(cmap: Dictionary, bid: String, defaults: Dictionary) -> Dictionary:
	var cfg: Dictionary = _merge_contract_cfg(cmap, bid, defaults)
	var bld: Dictionary = R33Kit.build_in_place_building(_world_parent, _mats, cfg)
	if not bld.has("facade_style") or str(bld.get("facade_style", "")).is_empty():
		bld["facade_style"] = str(cfg.get("facade_style", ""))
	if not bld.has("ext_stair_side") or str(bld.get("ext_stair_side", "")).is_empty():
		bld["ext_stair_side"] = str(cfg.get("ext_stair_side", ""))
	_buildings.append(bld)
	var center_v: Vector3 = bld.get("floor_center", Vector3.ZERO) as Vector3
	var w_m: float = float(bld.get("width", 20.0))
	var d_m: float = float(bld.get("depth", 16.0))
	var h_m: float = float(bld.get("total_h", 8.8))
	_audit_items.append({
		"id": bid,
		"category": "building",
		"pos": Vector3(center_v.x, center_v.y, center_v.z),
		"size": Vector3(w_m, h_m, d_m),
		"floor_y": center_v.y - float(bld.get("plinth_y", R33Kit.FLOOR_PLINTH_Y)),
		"yaw": float(bld.get("yaw_deg", 0.0)),
		"node": bld.get("root", null),
	})
	return bld


func _floor_y(bld: Dictionary, floor_idx: int) -> float:
	var floors: Array = bld.get("floors", []) as Array
	for fv: Variant in floors:
		if fv is Dictionary:
			var fd: Dictionary = fv as Dictionary
			if int(fd.get("idx", 0)) == floor_idx:
				return float(fd.get("y_local", 0.0))
	if floor_idx == 2 and bool(bld.get("has_rooftop_garden", false)):
		return float(bld.get("total_h", 8.8))
	if floor_idx < 0:
		return -4.2
	return 0.0 if floor_idx == 0 else 4.4


func _bld_local(bld: Dictionary, floor_idx: int, local_pos: Vector3) -> Vector3:
	return Vector3(local_pos.x, _floor_y(bld, floor_idx) + local_pos.y, local_pos.z)


func _bld_wpos(bld: Dictionary, floor_idx: int, local_pos: Vector3) -> Vector3:
	var l2w: Callable = bld["local_to_world"] as Callable
	return l2w.call(_bld_local(bld, floor_idx, local_pos)) as Vector3


func _bld_wyaw(bld: Dictionary, local_yaw_deg: float) -> float:
	return wrapf(local_yaw_deg + float(bld.get("yaw_deg", 0.0)), -180.0, 180.0)


func _bld_record_audit(
	bld: Dictionary,
	floor_idx: int,
	item_id: String,
	category: String,
	local_pos: Vector3,
	size_v: Vector3
) -> void:
	var wpos: Vector3 = _bld_wpos(bld, floor_idx, local_pos)
	_audit_items.append({
		"id": item_id,
		"category": category,
		"pos": wpos,
		"size": size_v,
		"floor_y": wpos.y - local_pos.y,
		"yaw": _bld_wyaw(bld, 0.0),
		"node": R33Kit._get_floor_parent(bld, floor_idx) if floor_idx < 2 else (bld.get("rooftop_grp", bld.get("root")) as Node3D),
	})


func _add_col_box(
	bld: Dictionary,
	cname: String,
	local_center: Vector3,
	size_v: Vector3,
	yaw_deg: float = 0.0,
	col_layer: int = LAYER_SOLID
) -> CollisionShape3D:
	var body: StaticBody3D = R33Kit._get_interior_col_body(bld, col_layer)
	return R33Kit._add_col_shape(body, cname, local_center, size_v, Vector3(0.0, yaw_deg, 0.0))


func _add_bld_light(
	bld: Dictionary,
	floor_idx: int,
	lname: String,
	local_offset: Vector3,
	col: Color,
	energy: float,
	range_m: float,
	bulb_radius: float = 0.0,
	_min_dist_m: float = 3.5
) -> OmniLight3D:
	var fg: Node3D = R33Kit._get_floor_parent(bld, floor_idx)
	var fy: float = _floor_y(bld, floor_idx)
	var lpos: Vector3 = Vector3(local_offset.x, fy + local_offset.y, local_offset.z)
	var ol: OmniLight3D = OmniLight3D.new()
	ol.name = lname
	ol.position = lpos
	ol.light_color = col
	ol.light_energy = energy
	ol.omni_range = range_m
	ol.omni_attenuation = 1.18
	ol.shadow_enabled = false
	fg.add_child(ol)
	var all_lights: Array = bld.get("all_lights", []) as Array
	all_lights.append(ol)
	if bulb_radius > 0.01:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = lname + "_Bulb"
		mi.mesh = _mats._build_uv_box_mesh(
			Vector3.ONE * bulb_radius * 2.0, 0.5, 0.5,
			_mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, col, false, false, 1.35, col)
		)
		mi.position = lpos
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fg.add_child(mi)
		_mats.mark_no_batch(mi)
	return ol


func _add_bld_npc(
	bld: Dictionary,
	floor_idx: int,
	nid: String,
	char_key: String,
	name_zh: String,
	local_pos: Vector3,
	local_yaw_deg: float,
	role: String,
	service: String = "",
	shop_id: String = "",
	dialogue_id: String = "",
	lines: Array[String] = []
) -> void:
	var bid: String = str(bld["id"])
	var d: Dictionary = {
		"id": nid,
		"char_key": char_key,
		"name": name_zh,
		"name_zh": name_zh,
		"kind": "resident",
		"role": role,
		"service": service,
		"shop_id": shop_id,
		"dialogue_id": dialogue_id,
		"pos": _bld_wpos(bld, floor_idx, local_pos),
		"yaw_deg": _bld_wyaw(bld, local_yaw_deg),
		"tier": "+9m",
		"space": bid,
		"building_id": bid,
		"floor_idx": floor_idx,
	}
	if not lines.is_empty():
		d["lines"] = lines.duplicate()
	_npc_anchors.append(d)


func _add_bld_shop(
	bld: Dictionary,
	floor_idx: int,
	sid: String,
	name_zh: String,
	title_zh: String,
	service: String,
	shop_type: String,
	npc_id: String,
	local_pos: Vector3,
	local_yaw_deg: float,
	label_zh: String
) -> void:
	var bid: String = str(bld["id"])
	_shop_anchors.append({
		"id": sid,
		"name": name_zh,
		"title": title_zh,
		"service": service,
		"shop_type": shop_type,
		"pos": _bld_wpos(bld, floor_idx, local_pos),
		"yaw_deg": _bld_wyaw(bld, local_yaw_deg),
		"npc_id": npc_id,
		"radius": 3.0,
		"label": label_zh,
		"prompt": label_zh,
		"space": bid,
		"building_id": bid,
		"floor_idx": floor_idx,
	})


func _add_bld_interact(
	bld: Dictionary,
	floor_idx: int,
	iid: String,
	kind: String,
	name_zh: String,
	label_zh: String,
	local_pos: Vector3,
	line_txt: String = "",
	cost_gold: int = 0
) -> void:
	var bid: String = str(bld["id"])
	var d: Dictionary = {
		"id": iid,
		"kind": kind,
		"name": name_zh,
		"label": label_zh,
		"pos": _bld_wpos(bld, floor_idx, local_pos),
		"radius": 3.0,
		"space": bid,
		"building_id": bid,
		"floor_idx": floor_idx,
	}
	if not line_txt.is_empty():
		d["line"] = line_txt
	if cost_gold > 0:
		d["cost_gold"] = cost_gold
	_interact_anchors.append(d)


# ---------------------------------------------------------------------------
# Reusable Architectural, Exterior Deck & Smooth-Collider Furniture Helpers
# ---------------------------------------------------------------------------
func _has_rail_post(bid: String, floor_idx: int, pt: Vector3) -> bool:
	for rp: Dictionary in _rail_posts:
		if str(rp["bld"]) == bid and int(rp["floor"]) == floor_idx:
			var prev: Vector3 = rp["pt"] as Vector3
			if Vector2(prev.x - pt.x, prev.z - pt.z).length() < 0.16:
				return true
	return false


func _add_balustrade_run(
	bld: Dictionary,
	floor_idx: int,
	rname: String,
	p0_local: Vector3,
	p1_local: Vector3,
	height_m: float = 1.00
) -> void:
	var fy: float = _floor_y(bld, floor_idx)
	var bid: String = str(bld["id"])
	var p0: Vector3 = Vector3(p0_local.x, fy, p0_local.z)
	var p1: Vector3 = Vector3(p1_local.x, fy, p1_local.z)
	var delta: Vector3 = p1 - p0
	var run_len: float = Vector2(delta.x, delta.z).length()
	if run_len < 0.25:
		return
	var dir_v: Vector3 = delta / run_len
	var yaw_deg: float = rad_to_deg(atan2(delta.x, delta.z))
	var skip_p0: bool = _has_rail_post(bid, floor_idx, p0)
	var skip_p1: bool = _has_rail_post(bid, floor_idx, p1)

	var n_posts: int = maxi(2, int(round(run_len / 1.50)) + 1)
	var post_h: float = height_m - 0.12
	for i: int in range(n_posts):
		if (i == 0 and skip_p0) or (i == n_posts - 1 and skip_p1):
			continue
		var t: float = float(i) / float(n_posts - 1)
		var pt: Vector3 = p0.lerp(p1, t)
		R33Kit.add_floor_prop_box(
			bld, _mats, floor_idx, "%s_Post_%d" % [rname, i],
			pt + Vector3(0.0, post_h * 0.5, 0.0), Vector3(0.10, post_h, 0.10),
			"timber_beam_dark", 1.2, Color.WHITE, yaw_deg, false
		)
		_rail_posts.append({"bld": bid, "floor": floor_idx, "pt": pt})

	var top_p0: Vector3 = p0 + dir_v * (0.09 if skip_p0 else -0.05)
	var top_p1: Vector3 = p1 - dir_v * (0.09 if skip_p1 else -0.05)
	var top_len: float = maxf(0.16, Vector2(top_p1.x - top_p0.x, top_p1.z - top_p0.z).length())
	var top_mid: Vector3 = (top_p0 + top_p1) * 0.5
	R33Kit.add_floor_prop_box(
		bld, _mats, floor_idx, rname + "_TopRail",
		top_mid + Vector3(0.0, height_m - 0.05, 0.0), Vector3(0.12, 0.10, top_len),
		"wood_oak_furniture", 2.0, Color.WHITE, yaw_deg, false
	)

	var mid_p0: Vector3 = p0 + dir_v * (0.09 if skip_p0 else 0.07)
	var mid_p1: Vector3 = p1 - dir_v * (0.09 if skip_p1 else 0.07)
	var mid_len: float = maxf(0.16, Vector2(mid_p1.x - mid_p0.x, mid_p1.z - mid_p0.z).length())
	var mid_mid: Vector3 = (mid_p0 + mid_p1) * 0.5
	R33Kit.add_floor_prop_box(
		bld, _mats, floor_idx, rname + "_MidRail",
		mid_mid + Vector3(0.0, height_m * 0.48, 0.0), Vector3(0.06, 0.07, mid_len),
		"timber_beam_dark", 1.8, Color.WHITE, yaw_deg, false
	)
	var col_mid: Vector3 = (p0 + p1) * 0.5
	_add_col_box(bld, rname + "_Col", col_mid + Vector3(0.0, height_m * 0.54, 0.0), Vector3(0.22, height_m + 0.08, run_len + 0.12), yaw_deg, LAYER_GUARDRAIL)


func _resolve_ext_attach_parent(bld: Dictionary, attach_floor_idx: int) -> Node3D:
	var ext_groups: Variant = bld.get("ext_floor_groups", {})
	if attach_floor_idx >= 2:
		var rtg: Node3D = bld.get("rooftop_grp", null) as Node3D
		if rtg != null:
			return rtg
		if ext_groups is Dictionary:
			var eg2: Dictionary = ext_groups as Dictionary
			if eg2.has(2) and eg2[2] is Node3D:
				return eg2[2] as Node3D
			if eg2.has(1) and eg2[1] is Node3D:
				return eg2[1] as Node3D
	elif ext_groups is Dictionary:
		var eg: Dictionary = ext_groups as Dictionary
		if eg.has(attach_floor_idx) and eg[attach_floor_idx] is Node3D:
			return eg[attach_floor_idx] as Node3D
	return bld.get("ext_decor_grp", bld.get("root", null)) as Node3D


func _add_exterior_rect_deck(
	bld: Dictionary,
	dname: String,
	rect_xz: Rect2,
	top_y: float,
	thick: float = 0.16,
	tex_key: String = "wood_planks_oak",
	tile_m: float = 2.4,
	tint: Color = Color(0.98, 0.94, 0.88),
	rail_edges: Array[String] = [],
	attach_floor_idx: int = 1
) -> Node3D:
	var ext_grp: Node3D = _resolve_ext_attach_parent(bld, attach_floor_idx)
	var walk_body: StaticBody3D = bld.get("walk_body", null) as StaticBody3D
	var rail_body: StaticBody3D = bld.get("rail_body", null) as StaticBody3D
	if ext_grp == null:
		return null

	var g: Node3D = Node3D.new()
	g.name = dname
	ext_grp.add_child(g)
	_mats.mark_no_batch(g)

	var cx: float = rect_xz.position.x + rect_xz.size.x * 0.5
	var cz: float = rect_xz.position.y + rect_xz.size.y * 0.5
	var cy: float = top_y - thick * 0.5
	R33Kit._add_vis_box(g, _mats, dname + "_Slab", Vector3(cx, cy, cz), Vector3(rect_xz.size.x, thick, rect_xz.size.y), tex_key, tile_m, tint)
	R33Kit._add_col_shape(walk_body, dname + "_WalkCol", Vector3(cx, cy, cz), Vector3(rect_xz.size.x + 0.04, thick, rect_xz.size.y + 0.04))

	var x0: float = rect_xz.position.x + 0.08
	var x1: float = rect_xz.end.x - 0.08
	var z0: float = rect_xz.position.y + 0.08
	var z1: float = rect_xz.end.y - 0.08
	var rh: float = 0.96
	var has_n: bool = "north" in rail_edges
	var has_s: bool = "south" in rail_edges
	for edge: String in rail_edges:
		var p0: Vector3
		var p1: Vector3
		var skip_start: bool = false
		var skip_end: bool = false
		match edge:
			"north":
				p0 = Vector3(x0, top_y, z0)
				p1 = Vector3(x1, top_y, z0)
			"south":
				p0 = Vector3(x0, top_y, z1)
				p1 = Vector3(x1, top_y, z1)
			"west":
				var wz0: float = z0 + (0.16 if has_n else 0.0)
				var wz1: float = z1 - (0.16 if has_s else 0.0)
				p0 = Vector3(x0, top_y, wz0)
				p1 = Vector3(x0, top_y, wz1)
				skip_start = has_n
				skip_end = has_s
			"east":
				var ez0: float = z0 + (0.16 if has_n else 0.0)
				var ez1: float = z1 - (0.16 if has_s else 0.0)
				p0 = Vector3(x1, top_y, ez0)
				p1 = Vector3(x1, top_y, ez1)
				skip_start = has_n
				skip_end = has_s
			_:
				continue
		var delta: Vector3 = p1 - p0
		var rlen: float = Vector2(delta.x, delta.z).length()
		if rlen < 0.25:
			continue
		var mid: Vector3 = (p0 + p1) * 0.5
		var ryaw: float = rad_to_deg(atan2(delta.x, delta.z))
		var top_ext: float = 0.18 if (not skip_start and not skip_end) else (0.04 if (not skip_start or not skip_end) else -0.06)
		R33Kit._add_vis_box(g, _mats, "%s_RailTop_%s" % [dname, edge], mid + Vector3(0.0, rh - 0.05, 0.0), Vector3(0.16, 0.10, rlen + top_ext), "wood_oak_furniture", 1.8, Color.WHITE, ryaw)
		R33Kit._add_vis_box(g, _mats, "%s_RailLow_%s" % [dname, edge], mid + Vector3(0.0, 0.08, 0.0), Vector3(0.05, 0.10, maxf(0.12, rlen - 0.16)), "timber_beam_dark", 1.8, Color.WHITE, ryaw)
		var post_h: float = rh - 0.10
		var np: int = maxi(2, int(round(rlen / 1.05)) + 1)
		for pi: int in range(np):
			if (pi == 0 and skip_start) or (pi == np - 1 and skip_end):
				continue
			var pt: Vector3 = p0.lerp(p1, float(pi) / float(maxi(1, np - 1)))
			R33Kit._add_vis_box(g, _mats, "%s_RailPost_%s_%d" % [dname, edge, pi], pt + Vector3(0.0, post_h * 0.5, 0.0), Vector3(0.10, post_h, 0.10), "timber_beam_dark", 1.2, Color.WHITE, ryaw)
		R33Kit._add_col_shape(rail_body, "%s_RailCol_%s" % [dname, edge], mid + Vector3(0.0, rh * 0.55, 0.0), Vector3(0.24, rh + 0.12, rlen + 0.18), Vector3(0.0, ryaw, 0.0))
	return g


func _notch_rooftop_bridge_mouth(bld: Dictionary, notch_rect: Rect2, apron_z_end: float = -999.0) -> void:
	var rooftop_grp: Node3D = bld.get("rooftop_grp", null) as Node3D
	var walk_body: StaticBody3D = bld.get("walk_body", null) as StaticBody3D
	if rooftop_grp == null or walk_body == null:
		return
	var deck_root: Node3D = rooftop_grp.get_node_or_null("RooftopGarden") as Node3D
	if deck_root == null:
		return
	var old_slab: Node = deck_root.get_node_or_null("RooftopGarden_Slab")
	if old_slab != null:
		deck_root.remove_child(old_slab)
		old_slab.queue_free()
	var old_col: Node = walk_body.get_node_or_null("RooftopGarden_Slab_WalkCol")
	if old_col != null:
		walk_body.remove_child(old_col)
		old_col.queue_free()

	var W: float = float(bld.get("width", 18.0))
	var D: float = float(bld.get("depth", 15.0))
	var total_h: float = float(bld.get("total_h", 8.4))
	var over_w: float = W + 0.44
	var over_d: float = D + 0.44
	var x_min: float = -over_w * 0.5
	var x_max: float = over_w * 0.5
	var z_min: float = -over_d * 0.5
	var z_max: float = over_d * 0.5
	var nx0: float = clampf(notch_rect.position.x, x_min + 0.2, x_max - 0.2)
	var nx1: float = clampf(notch_rect.end.x, nx0 + 0.2, x_max - 0.2)
	var nz0: float = clampf(notch_rect.position.y, z_min + 0.2, z_max - 0.1)

	var strips: Array = [
		["Main", Rect2(x_min, z_min, over_w, nz0 - z_min)],
		["SW",   Rect2(x_min, nz0, nx0 - x_min, z_max - nz0)],
		["SE",   Rect2(nx1, nz0, x_max - nx1, z_max - nz0)],
	]
	for st_v: Variant in strips:
		var sa: Array = st_v as Array
		var stag: String = str(sa[0])
		var sr: Rect2 = sa[1] as Rect2
		if sr.size.x < 0.05 or sr.size.y < 0.05:
			continue
		var cx: float = sr.position.x + sr.size.x * 0.5
		var cz: float = sr.position.y + sr.size.y * 0.5
		R33Kit._add_vis_box(deck_root, _mats, "RooftopGarden_Slab_" + stag, Vector3(cx, total_h - 0.09, cz), Vector3(sr.size.x, 0.18, sr.size.y), "plaza_flagstone", 3.4, Color(0.98, 0.96, 0.92))
		R33Kit._add_col_shape(walk_body, "RooftopGarden_Slab_%s_WalkCol" % stag, Vector3(cx, total_h - 0.09, cz), Vector3(sr.size.x, 0.18, sr.size.y))

	# Recessed 0.03m bridge-mouth stone apron inside notch (0 ZF2 against Main_Deck & side strips)
	var z_ap_end: float = apron_z_end if apron_z_end > nz0 + 0.10 else z_max
	var ap_w: float = maxf(0.4, (nx1 - nx0) - 0.06)
	var ap_d: float = maxf(0.2, z_ap_end - (nz0 + 0.03))
	var ap_cx: float = (nx0 + nx1) * 0.5
	var ap_cz: float = (nz0 + 0.03 + z_ap_end) * 0.5
	R33Kit._add_vis_box(deck_root, _mats, "RooftopGarden_BridgeMouthApron", Vector3(ap_cx, total_h - 0.09, ap_cz), Vector3(ap_w, 0.12, ap_d), "plaza_flagstone", 2.8, Color(0.96, 0.94, 0.90))
	R33Kit._add_col_shape(walk_body, "RooftopGarden_BridgeMouthApron_WalkCol", Vector3(ap_cx, total_h - 0.09, ap_cz), Vector3(ap_w + 0.08, 0.12, ap_d + 0.08))


func _add_exterior_knee_brace(
	parent_grp: Node3D,
	bld: Dictionary,
	bname: String,
	p_bot: Vector3,
	p_top: Vector3,
	size_w: float = 0.22
) -> void:
	var solid_body: StaticBody3D = bld.get("solid_body", null) as StaticBody3D
	var delta: Vector3 = p_top - p_bot
	var hrun: float = maxf(0.25, Vector2(delta.x, delta.z).length())
	var blen: float = maxf(0.35, delta.length())
	var yaw_rad: float = atan2(-delta.x, -delta.z)
	var pitch_rad: float = atan2(delta.y, hrun)
	var rot_deg: Vector3 = Vector3(rad_to_deg(pitch_rad), rad_to_deg(yaw_rad), 0.0)
	var mid: Vector3 = (p_bot + p_top) * 0.5

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = bname
	mi.mesh = _mats.make_box_mesh(Vector3(size_w, size_w, blen), "timber_beam_dark", 1.8, Color.WHITE)
	mi.position = mid
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent_grp.add_child(mi)
	_mats.mark_no_batch(mi)
	R33Kit._add_col_shape(solid_body, bname + "_Col", mid, Vector3(size_w + 0.04, size_w + 0.04, blen + 0.04), rot_deg)


func _add_chair(
	bld: Dictionary,
	floor_idx: int,
	cname: String,
	local_base: Vector3,
	yaw_deg: float,
	cushion_tint: Color = Color(0.84, 0.34, 0.28)
) -> void:
	var fy: float = _floor_y(bld, floor_idx)
	var base: Vector3 = Vector3(local_base.x, fy, local_base.z)
	var by: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	R33Kit.add_floor_prop_box(bld, _mats, floor_idx, cname + "_Seat", base + by * Vector3(0.0, 0.24, 0.0), Vector3(0.46, 0.48, 0.46), "wood_oak_furniture", 1.5, Color.WHITE, yaw_deg, false)
	R33Kit.add_floor_prop_box(bld, _mats, floor_idx, cname + "_Cushion", base + by * Vector3(0.0, 0.52, 0.03), Vector3(0.40, 0.07, 0.36), "rug_crimson_gold", 1.2, cushion_tint, yaw_deg, false)
	R33Kit.add_floor_prop_box(bld, _mats, floor_idx, cname + "_Back", base + by * Vector3(0.0, 0.78, -0.20), Vector3(0.46, 0.54, 0.10), "timber_beam_dark", 1.5, Color.WHITE, yaw_deg, false)
	# Smooth cylindrical collider replaces sharp box corners so party followers slide cleanly
	R33Kit.add_cyl_furniture_col(bld, cname + "_Col", base + by * Vector3(0.0, 0.54, -0.02), 0.36, 1.08, LAYER_SOLID)


func _add_potted_plant(
	bld: Dictionary,
	floor_idx: int,
	pname: String,
	local_pos: Vector3,
	scale_m: float = 0.86,
	yaw_deg: float = 0.0
) -> void:
	var fg: Node3D = R33Kit._get_floor_parent(bld, floor_idx)
	var fy: float = _floor_y(bld, floor_idx)
	var wpos: Vector3 = Vector3(local_pos.x, fy, local_pos.z)
	R27Props3D.add_3d_potted_plant(fg, _mats, pname, wpos, scale_m, yaw_deg)
	R33Kit.add_cyl_furniture_col(bld, pname + "_Col", wpos + Vector3(0.0, 0.46 * scale_m, 0.0), 0.38 * scale_m, 0.94 * scale_m, LAYER_SOLID)


func _add_bottle_cabinet(
	bld: Dictionary,
	floor_idx: int,
	cname: String,
	local_base: Vector3,
	length_z: float,
	height_m: float,
	yaw_deg: float,
	tints_mode: String = "tavern"
) -> void:
	var fg_parent: Node3D = R33Kit._get_floor_parent(bld, floor_idx)
	var fy: float = _floor_y(bld, floor_idx)
	var base: Vector3 = Vector3(local_base.x, fy, local_base.z)
	var by: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))

	var g: Node3D = Node3D.new()
	g.name = cname
	g.position = base
	g.rotation_degrees.y = yaw_deg
	fg_parent.add_child(g)
	_mats.mark_no_batch(g)

	R33Kit._add_vis_box(g, _mats, "CabBody", Vector3(0.24, height_m * 0.5, 0.0), Vector3(0.40, height_m, length_z), "wood_oak_furniture", 2.8)
	R33Kit._add_vis_box(g, _mats, "CabBack", Vector3(0.02, height_m * 0.5, 0.0), Vector3(0.04, height_m - 0.14, length_z - 0.14), "wood_planks_oak", 2.5, Color(0.58, 0.46, 0.36))
	R33Kit._add_vis_box(g, _mats, "CabCornice", Vector3(-0.02, height_m + 0.12, 0.0), Vector3(0.94, 0.20, length_z + 0.16), "timber_beam_dark", 2.5)

	var display: Node3D = R27Props3D.add_3d_bar_bottles_cabinet(g, _mats, Vector3(-0.10, 0.0, 0.0), maxf(1.2, length_z - 0.30), -1.0)
	if tints_mode == "alchemy" and display != null:
		var idx: int = 0
		for ch: Node in display.get_children():
			if ch is MeshInstance3D and String(ch.name).begins_with("Bot_"):
				if idx % 3 == 0:
					(ch as MeshInstance3D).material_override = _mats.get_world_mat(
						"plaster_sage_trim", Vector2.ONE, Color(0.40, 1.05, 0.72), false, false, 0.75, Color(0.35, 1.0, 0.72)
					)
				elif idx % 5 == 0:
					(ch as MeshInstance3D).material_override = _mats.get_world_mat(
						"plaster_warm_ochre", Vector2.ONE, Color(1.12, 0.92, 0.36), false, false, 0.65, Color(1.0, 0.82, 0.36)
					)
				idx += 1

	_add_col_box(bld, cname + "_Col", base + by * Vector3(-0.02, (height_m + 0.20) * 0.5, 0.0), Vector3(0.98, height_m + 0.24, length_z + 0.18), yaw_deg, LAYER_SOLID)
	_bld_record_audit(bld, floor_idx, cname.to_lower(), "furniture", local_base, Vector3(0.98, height_m + 0.22, length_z + 0.18))


func _add_wine_cask(
	bld: Dictionary,
	floor_idx: int,
	cname: String,
	local_base: Vector3,
	yaw_deg: float = 0.0
) -> void:
	var fy: float = _floor_y(bld, floor_idx)
	var base: Vector3 = Vector3(local_base.x, fy, local_base.z)
	var by: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var fg_parent: Node3D = R33Kit._get_floor_parent(bld, floor_idx)

	var g: Node3D = Node3D.new()
	g.name = cname
	g.position = base
	g.rotation_degrees.y = yaw_deg
	fg_parent.add_child(g)
	_mats.mark_no_batch(g)

	for sz: float in [-0.46, 0.46]:
		R33Kit._add_vis_box(g, _mats, "Cradle_%d" % int(sz * 100.0), Vector3(0.0, 0.18, sz), Vector3(0.96, 0.36, 0.16), "timber_beam_dark", 1.5)
	R33Kit._add_vis_box(g, _mats, "CaskBody", Vector3(0.0, 0.88, 0.0), Vector3(0.98, 0.98, 1.44), "wood_oak_furniture", 1.6, Color(0.90, 0.78, 0.64))
	for hz: float in [-0.44, 0.0, 0.44]:
		R33Kit._add_vis_box(g, _mats, "Hoop_%d" % int(hz * 100.0), Vector3(0.0, 0.88, hz), Vector3(1.06, 1.06, 0.08), "curb_stone", 1.0, Color(0.30, 0.32, 0.36))
	R33Kit._add_vis_box(g, _mats, "Spigot", Vector3(0.0, 0.66, 0.78), Vector3(0.10, 0.10, 0.14), "wood_oak_furniture", 0.5, Color(1.25, 1.00, 0.45))

	# Smooth twin cylinders envelope both horizontal cask & timber cradles without sharp corner snags
	for cz_off: float in [-0.34, 0.34]:
		R33Kit.add_cyl_furniture_col(bld, "%s_CylCol_%d" % [cname, int(cz_off * 100.0)], base + by * Vector3(0.0, 0.72, cz_off), 0.58, 1.46, LAYER_SOLID)
	_bld_record_audit(bld, floor_idx, cname.to_lower(), "furniture", local_base, Vector3(1.10, 1.44, 1.52))


func _add_canopy_bed(
	bld: Dictionary,
	floor_idx: int,
	bname: String,
	local_base: Vector3,
	yaw_deg: float,
	quilt_tint: Color
) -> void:
	var fy: float = _floor_y(bld, floor_idx)
	var base: Vector3 = Vector3(local_base.x, fy, local_base.z)
	R33Kit.add_bed(bld, _mats, floor_idx, bname, base, yaw_deg, quilt_tint)
	var by: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	for sx: float in [-0.76, 0.76]:
		for sz: float in [-1.06, 1.06]:
			var p_pos: Vector3 = base + by * Vector3(sx, 1.18, sz)
			R33Kit.add_floor_prop_box(bld, _mats, floor_idx, "%s_Post_%d_%d" % [bname, int(sx * 10.0), int(sz * 10.0)], p_pos, Vector3(0.09, 2.24, 0.09), "timber_beam_dark", 1.2, Color.WHITE, yaw_deg, true, LAYER_SOLID)
	R33Kit.add_floor_prop_box(bld, _mats, floor_idx, bname + "_CanopyTop", base + by * Vector3(0.0, 2.34, 0.0), Vector3(1.68, 0.08, 2.28), "awning_red_cream", 1.8, quilt_tint, yaw_deg, true, LAYER_SOLID)


func _add_armor_pedestal(
	bld: Dictionary,
	floor_idx: int,
	aname: String,
	local_base: Vector3,
	yaw_deg: float,
	steel_tint: Color
) -> void:
	var fy: float = _floor_y(bld, floor_idx)
	var base: Vector3 = Vector3(local_base.x, fy, local_base.z)
	var by: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var fg_parent: Node3D = R33Kit._get_floor_parent(bld, floor_idx)

	var g: Node3D = Node3D.new()
	g.name = aname
	g.position = base
	g.rotation_degrees.y = yaw_deg
	fg_parent.add_child(g)
	_mats.mark_no_batch(g)

	# Compact 0.62m plinth (half-diag 0.438m <= 0.46m cylinder col) + ZERO sharp box colliders!
	R33Kit._add_vis_box(g, _mats, "Pedestal", Vector3(0.0, 0.27, 0.0), Vector3(0.62, 0.54, 0.62), "wood_oak_furniture", 1.8)
	R33Kit._add_vis_box(g, _mats, "StandPole", Vector3(0.0, 1.06, 0.0), Vector3(0.14, 1.12, 0.14), "timber_beam_dark", 1.2)
	R33Kit._add_vis_box(g, _mats, "Cuirass", Vector3(0.0, 1.18, 0.0), Vector3(0.58, 0.68, 0.34), "curb_stone", 1.2, steel_tint)
	R33Kit._add_vis_box(g, _mats, "Pauldrons", Vector3(0.0, 1.47, 0.0), Vector3(0.72, 0.18, 0.38), "curb_stone", 1.0, steel_tint * 1.06)
	R33Kit._add_vis_box(g, _mats, "Helm", Vector3(0.0, 1.77, 0.0), Vector3(0.32, 0.34, 0.32), "curb_stone", 1.0, steel_tint * 1.08)
	R33Kit._add_vis_box(g, _mats, "Plume", Vector3(0.0, 2.01, -0.02), Vector3(0.10, 0.14, 0.24), "awning_red_cream", 0.6, Color(0.95, 0.26, 0.24))

	# Smooth CylinderShape3D (radius=0.46, height=2.08) prevents corner snagging at Armory2FPedestal_1..4
	R33Kit.add_cyl_furniture_col(bld, aname + "_Col", base + by * Vector3(0.0, 1.04, 0.0), 0.46, 2.08, LAYER_SOLID)
	_bld_record_audit(bld, floor_idx, aname.to_lower(), "furniture", local_base, Vector3(0.92, 2.08, 0.92))


func _add_weapon_display_rack(
	bld: Dictionary,
	floor_idx: int,
	rname: String,
	local_base: Vector3,
	length_m: float,
	yaw_deg: float
) -> void:
	var fy: float = _floor_y(bld, floor_idx)
	var base: Vector3 = Vector3(local_base.x, fy, local_base.z)
	var by: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var fg_parent: Node3D = R33Kit._get_floor_parent(bld, floor_idx)

	var g: Node3D = Node3D.new()
	g.name = rname
	g.position = base
	g.rotation_degrees.y = yaw_deg
	fg_parent.add_child(g)
	_mats.mark_no_batch(g)

	R33Kit._add_vis_box(g, _mats, "Base", Vector3(0.0, 0.14, 0.0), Vector3(0.60, 0.28, length_m), "timber_beam_dark", 2.0)
	R33Kit._add_vis_box(g, _mats, "Top", Vector3(0.0, 2.24, 0.0), Vector3(0.60, 0.16, length_m + 0.06), "timber_beam_dark", 2.0)
	for sgn: float in [-1.0, 1.0]:
		R33Kit._add_vis_box(g, _mats, "Post_%d" % int(sgn), Vector3(0.12, 1.22, sgn * (length_m * 0.5 - 0.15)), Vector3(0.16, 1.88, 0.16), "timber_beam_dark", 1.5)
	R33Kit._add_vis_box(g, _mats, "CrossRail", Vector3(0.12, 1.66, 0.0), Vector3(0.12, 0.14, length_m - 0.40), "wood_oak_furniture", 2.0)

	var n_wpns: int = maxi(3, int(round(length_m / 0.62)))
	for wi: int in range(n_wpns):
		var wz: float = lerpf(-length_m * 0.38, length_m * 0.38, float(wi) / float(maxi(1, n_wpns - 1)))
		R33Kit._add_vis_box(g, _mats, "Blade_%d" % wi, Vector3(-0.08, 1.08, wz), Vector3(0.06, 1.22, 0.11), "curb_stone", 0.8, Color(0.92, 0.96, 1.04))
		R33Kit._add_vis_box(g, _mats, "Guard_%d" % wi, Vector3(-0.08, 1.52, wz), Vector3(0.10, 0.06, 0.32), "wood_oak_furniture", 0.6, Color(1.22, 1.00, 0.48))

	_add_col_box(bld, rname + "_Col", base + by * Vector3(0.0, 1.16, 0.0), Vector3(0.68, 2.34, length_m + 0.12), yaw_deg, LAYER_SOLID)
	_bld_record_audit(bld, floor_idx, rname.to_lower(), "furniture", local_base, Vector3(0.66, 2.34, length_m + 0.10))


func _add_wall_hanging_herbs(
	bld: Dictionary,
	floor_idx: int,
	wall_side: String,
	hname: String,
	local_pos: Vector3,
	width_m: float,
	height_m: float,
	yaw_deg: float
) -> void:
	var fy: float = _floor_y(bld, floor_idx)
	var parent_grp: Node3D = R33Kit.get_wall_parent(bld, wall_side, floor_idx)
	if parent_grp == null:
		parent_grp = R33Kit._get_floor_parent(bld, floor_idx)

	var g: Node3D = Node3D.new()
	g.name = "Banner_" + hname
	g.position = Vector3(local_pos.x, fy + local_pos.y, local_pos.z)
	g.rotation_degrees.y = yaw_deg
	parent_grp.add_child(g)
	_mats.mark_no_batch(g)

	var bar_y: float = height_m * 0.88
	R33Kit._add_vis_box(g, _mats, "DryRack", Vector3(0.0, bar_y, 0.0), Vector3(width_m, 0.07, 0.07), "timber_beam_dark", 1.0)
	for sgn_b: float in [-1.0, 1.0]:
		R33Kit._add_vis_box(g, _mats, "WallBracket_%d" % int(sgn_b), Vector3(sgn_b * width_m * 0.36, bar_y - 0.04, -0.045), Vector3(0.06, 0.06, 0.09), "timber_beam_dark", 0.8)
	var tints: Array[Color] = [
		Color(0.46, 0.78, 0.36),
		Color(0.74, 0.58, 0.92),
		Color(0.56, 0.82, 0.40),
		Color(0.96, 0.76, 0.36),
	]
	for i: int in range(4):
		var bx: float = lerpf(-width_m * 0.36, width_m * 0.36, float(i) / 3.0)
		var h_len: float = (0.44 + float(i % 2) * 0.12) * (height_m / 0.85)
		var col: Color = tints[i % tints.size()]
		R33Kit._add_vis_box(g, _mats, "HerbStalk_%d" % i, Vector3(bx, bar_y - 0.06 - h_len * 0.35, 0.0), Vector3(0.06, h_len * 0.65, 0.06), "grass_terrace_wheat", 0.8, col, 12.0 * float(i))
		R33Kit._add_vis_box(g, _mats, "HerbHead_%d" % i, Vector3(bx, bar_y - 0.08 - h_len * 0.78, 0.0), Vector3(0.14, h_len * 0.36, 0.14), "grass_terrace_wheat", 0.7, col * 0.96, 20.0 * float(i))


func _add_tea_cafe_table(
	bld: Dictionary,
	floor_idx: int,
	tname: String,
	local_base: Vector3,
	ci: int
) -> void:
	var fy: float = _floor_y(bld, floor_idx)
	var base: Vector3 = Vector3(local_base.x, fy, local_base.z)
	R33Kit.add_oak_table_set(bld, _mats, floor_idx, tname, base, Vector2(1.42, 0.96), 0.0, false, false)

	# White lace tablecloth runner (+0.02m proud above 0.80m tabletop -> zero ZF2)
	R33Kit.add_floor_prop_box(bld, _mats, floor_idx, tname + "_LaceCloth", base + Vector3(0.0, 0.82, 0.0), Vector3(1.18, 0.035, 0.76), "sail_cloth_cream", 1.2, Color(1.04, 1.02, 0.98), 0.0, true, LAYER_SOLID)
	R33Kit.add_floor_prop_box(bld, _mats, floor_idx, tname + "_StandPole", base + Vector3(-0.18, 1.02, 0.0), Vector3(0.05, 0.36, 0.05), "wood_oak_furniture", 0.5, Color(1.22, 0.98, 0.45), 0.0, false)
	R33Kit.add_floor_prop_box(bld, _mats, floor_idx, tname + "_TierLo", base + Vector3(-0.18, 0.94, 0.0), Vector3(0.34, 0.03, 0.34), "sail_cloth_cream", 0.6, Color(1.04, 1.02, 0.96), 0.0, false)
	R33Kit.add_floor_prop_box(bld, _mats, floor_idx, tname + "_TierHi", base + Vector3(-0.18, 1.12, 0.0), Vector3(0.24, 0.03, 0.24), "sail_cloth_cream", 0.6, Color(1.04, 1.02, 0.96), 0.0, false)
	R33Kit.add_floor_prop_box(bld, _mats, floor_idx, tname + "_CakeA", base + Vector3(-0.18, 1.00, 0.06), Vector3(0.11, 0.07, 0.11), "plaster_warm_ochre", 0.5, Color(1.16, 0.86, 0.34), 14.0, false)
	R33Kit.add_floor_prop_box(bld, _mats, floor_idx, tname + "_CakeB", base + Vector3(-0.18, 1.18, 0.0), Vector3(0.10, 0.07, 0.10), "awning_red_cream", 0.5, Color(1.08, 0.42, 0.36), -12.0, false)
	R33Kit.add_floor_prop_box(bld, _mats, floor_idx, tname + "_TeaPot", base + Vector3(0.26, 0.92, 0.04), Vector3(0.18, 0.16, 0.18), "roof_slate_blue", 0.6, Color(0.92, 0.98, 1.08), 18.0 * float(ci), false)

	_add_chair(bld, floor_idx, tname + "_ChairW", local_base + Vector3(-0.98, 0.0, 0.0), 90.0, Color(0.94, 0.72, 0.42))
	_add_chair(bld, floor_idx, tname + "_ChairE", local_base + Vector3(0.98, 0.0, 0.0), -90.0, Color(0.94, 0.72, 0.42))
	_bld_record_audit(bld, floor_idx, tname.to_lower(), "furniture", local_base, Vector3(1.42, 0.84, 0.96))


# ---------------------------------------------------------------------------
# Rooftop Garden Prop Helpers (Alchemy Herb Garden & Mia Tea Garden)
# ---------------------------------------------------------------------------
func _add_rooftop_windbell_arch(
	bld: Dictionary,
	aname: String,
	local_base: Vector3,
	span_w: float,
	height_m: float = 3.10,
	yaw_deg: float = 0.0,
	banner_style: String = "teal_festival"
) -> void:
	var rooftop_grp: Node3D = bld.get("rooftop_grp", null) as Node3D
	if rooftop_grp == null:
		return
	var g: Node3D = Node3D.new()
	g.name = aname
	g.position = local_base
	g.rotation_degrees.y = yaw_deg
	rooftop_grp.add_child(g)
	_mats.mark_no_batch(g)

	var by: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var half_span: float = span_w * 0.5
	var plinth_h: float = 0.30
	var beam_bot: float = height_m - 0.23
	var post_h: float = maxf(0.5, beam_bot - plinth_h)
	var post_cy: float = plinth_h + post_h * 0.5
	for sgn: float in [-1.0, 1.0]:
		var px: float = sgn * half_span
		R33Kit._add_vis_box(g, _mats, "ArchPlinth_%d" % int(sgn), Vector3(px, plinth_h * 0.5, 0.0), Vector3(0.34, plinth_h, 0.34), "curb_stone", 1.2)
		R33Kit._add_vis_box(g, _mats, "ArchPost_%d" % int(sgn), Vector3(px, post_cy, 0.0), Vector3(0.22, post_h, 0.22), "timber_beam_dark", 1.8)
		R33Kit.add_cyl_furniture_col(bld, "%s_PostCol_%d" % [aname, int(sgn)], local_base + by * Vector3(px, height_m * 0.5, 0.0), 0.18, height_m, LAYER_SOLID)
		R33Kit.add_pennant_banner(g, _mats, "%s_Banner_%d" % [aname, int(sgn)], Vector3(px, height_m - 1.50, 0.15), 0.44, 0.96, 0.0, banner_style)

	R33Kit._add_vis_box(g, _mats, "ArchBeam", Vector3(0.0, height_m - 0.12, 0.0), Vector3(span_w + 0.64, 0.22, 0.28), "wood_oak_furniture", 2.4)
	R33Kit._add_vis_box(g, _mats, "ArchCap", Vector3(0.0, height_m + 0.06, 0.0), Vector3(span_w + 0.84, 0.14, 0.36), "roof_slate_blue", 2.0)
	_add_col_box(bld, aname + "_BeamCol", local_base + by * Vector3(0.0, height_m - 0.03, 0.0), Vector3(span_w + 0.84, 0.36, 0.38), yaw_deg, LAYER_SOLID)

	# 3 Hanging Brass Windbells along beam underside
	for bi: int in range(-1, 2):
		var bx: float = float(bi) * (span_w * 0.26)
		var pend: Node3D = Node3D.new()
		pend.name = "%s_Windbell_%d" % [aname, bi + 1]
		pend.position = Vector3(bx, height_m - 0.24, 0.0)
		g.add_child(pend)
		_mats.mark_no_batch(pend)
		R33Kit._add_vis_box(pend, _mats, "Cord", Vector3(0.0, -0.11, 0.0), Vector3(0.03, 0.22, 0.03), "timber_beam_dark", 0.6)
		R33Kit._add_vis_box(pend, _mats, "BellCup", Vector3(0.0, -0.27, 0.0), Vector3(0.14, 0.14, 0.14), "wood_oak_furniture", 0.6, Color(1.24, 1.00, 0.46))
		R33Kit._add_vis_box(pend, _mats, "TagSlip", Vector3(0.0, -0.45, 0.0), Vector3(0.07, 0.22, 0.02), banner_style if banner_style == "teal_festival" else "awning_teal_gold", 0.5)
		_windbell_pendulums.append({"node": pend, "phase": float(bi) * 1.15})


func _add_rooftop_bench(
	bld: Dictionary,
	bname: String,
	local_base: Vector3,
	yaw_deg: float = 0.0
) -> void:
	var rooftop_grp: Node3D = bld.get("rooftop_grp", null) as Node3D
	if rooftop_grp == null:
		return
	var g: Node3D = Node3D.new()
	g.name = bname
	g.position = local_base
	g.rotation_degrees.y = yaw_deg
	rooftop_grp.add_child(g)
	_mats.mark_no_batch(g)

	var by: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	for sx: float in [-0.66, 0.66]:
		R33Kit._add_vis_box(g, _mats, "BenchLeg_%d" % int(sx * 10.0), Vector3(sx, 0.21, 0.0), Vector3(0.18, 0.42, 0.48), "curb_stone", 1.2)
	R33Kit._add_vis_box(g, _mats, "BenchSeat", Vector3(0.0, 0.45, 0.0), Vector3(1.66, 0.08, 0.54), "wood_oak_furniture", 1.8)
	R33Kit._add_vis_box(g, _mats, "BenchBack", Vector3(0.0, 0.78, -0.22), Vector3(1.60, 0.34, 0.09), "wood_oak_furniture", 1.8)
	_add_col_box(bld, bname + "_Col", local_base + by * Vector3(0.0, 0.48, -0.02), Vector3(1.70, 0.96, 0.58), yaw_deg, LAYER_SOLID)


func _add_rooftop_lantern_post(
	bld: Dictionary,
	lname: String,
	local_base: Vector3
) -> void:
	var rooftop_grp: Node3D = bld.get("rooftop_grp", null) as Node3D
	if rooftop_grp == null:
		return
	var g: Node3D = Node3D.new()
	g.name = lname
	g.position = local_base
	rooftop_grp.add_child(g)
	_mats.mark_no_batch(g)

	R33Kit._add_vis_box(g, _mats, "PostPlinth", Vector3(0.0, 0.16, 0.0), Vector3(0.32, 0.32, 0.32), "curb_stone", 1.2)
	R33Kit._add_vis_box(g, _mats, "PostShaft", Vector3(0.0, 1.38, 0.0), Vector3(0.14, 2.12, 0.14), "timber_beam_dark", 1.6)
	R33Kit._add_vis_box(g, _mats, "PostCap", Vector3(0.0, 2.48, 0.0), Vector3(0.28, 0.08, 0.28), "timber_beam_dark", 1.0)
	R27Props3D.add_3d_lantern(g, _mats, "Lantern", Vector3(0.0, 2.52, 0.0), 0.36, 0.46, 1.95, false)
	R33Kit.add_cyl_furniture_col(bld, lname + "_Col", local_base + Vector3(0.0, 1.26, 0.0), 0.22, 2.52, LAYER_SOLID)


func _add_rooftop_parasol(
	bld: Dictionary,
	pname: String,
	local_base: Vector3,
	canopy_tex: String = "awning_red_cream",
	canopy_tint: Color = Color(1.04, 0.98, 0.94)
) -> void:
	var rooftop_grp: Node3D = bld.get("rooftop_grp", null) as Node3D
	if rooftop_grp == null:
		return
	var g: Node3D = Node3D.new()
	g.name = pname
	g.position = local_base
	rooftop_grp.add_child(g)
	_mats.mark_no_batch(g)

	R33Kit._add_vis_box(g, _mats, "ParasolPole", Vector3(0.0, 1.24, 0.0), Vector3(0.11, 2.48, 0.11), "timber_beam_dark", 1.5)
	R33Kit._add_vis_box(g, _mats, "ParasolCanopyLo", Vector3(0.0, 2.38, 0.0), Vector3(2.30, 0.16, 2.30), canopy_tex, 2.0, canopy_tint, 15.0)
	R33Kit._add_vis_box(g, _mats, "ParasolCanopyHi", Vector3(0.0, 2.58, 0.0), Vector3(1.36, 0.22, 1.36), canopy_tex, 1.6, canopy_tint, 15.0)
	R33Kit._add_vis_box(g, _mats, "ParasolFinial", Vector3(0.0, 2.75, 0.0), Vector3(0.16, 0.14, 0.16), "wood_oak_furniture", 0.6, Color(1.22, 0.98, 0.44))
	# Slender pole cylinder near player height + canopy OBB above head height
	R33Kit.add_cyl_furniture_col(bld, pname + "_PoleCol", local_base + Vector3(0.0, 1.24, 0.0), 0.14, 2.48, LAYER_SOLID)
	_add_col_box(bld, pname + "_CanopyCol", local_base + Vector3(0.0, 2.46, 0.0), Vector3(2.32, 0.34, 2.32), 15.0, LAYER_SOLID)


func _add_rooftop_alembic_display(
	bld: Dictionary,
	dname: String,
	local_base: Vector3
) -> void:
	var rooftop_grp: Node3D = bld.get("rooftop_grp", null) as Node3D
	if rooftop_grp == null:
		return
	var g: Node3D = Node3D.new()
	g.name = dname
	g.position = local_base
	rooftop_grp.add_child(g)
	_mats.mark_no_batch(g)

	R33Kit._add_vis_box(g, _mats, "Pedestal", Vector3(0.0, 0.42, 0.0), Vector3(0.76, 0.84, 0.76), "curb_stone", 1.8)
	R33Kit._add_vis_box(g, _mats, "BrassPan", Vector3(0.0, 0.90, 0.0), Vector3(0.62, 0.12, 0.62), "wood_oak_furniture", 1.2, Color(1.20, 0.96, 0.44))
	R33Kit._add_vis_box(g, _mats, "GlassVessel", Vector3(0.0, 1.26, 0.0), Vector3(0.42, 0.58, 0.42), "plaster_sage_trim", 0.9, Color(0.46, 1.08, 0.82), 22.0, false, false, 0.72)
	R33Kit._add_vis_box(g, _mats, "CopperNeck", Vector3(0.0, 1.66, 0.0), Vector3(0.18, 0.24, 0.18), "wood_oak_furniture", 0.8, Color(1.06, 0.64, 0.40))
	R33Kit.add_cyl_furniture_col(bld, dname + "_Col", local_base + Vector3(0.0, 0.90, 0.0), 0.56, 1.80, LAYER_SOLID)


func _add_rooftop_flagstone_tile(
	bld: Dictionary,
	tname: String,
	center_base: Vector3,
	size_xz: Vector2,
	tex_key: String = "plaza_flagstone",
	tint: Color = Color(1.03, 0.99, 0.90),
	tile_h: float = 0.030
) -> void:
	var rooftop_grp: Node3D = bld.get("rooftop_grp", null) as Node3D
	var walk_body: StaticBody3D = bld.get("walk_body", null) as StaticBody3D
	if rooftop_grp == null:
		return
	var cy: float = center_base.y + tile_h * 0.5
	R33Kit._add_vis_box(rooftop_grp, _mats, tname + "_WalkTile", Vector3(center_base.x, cy, center_base.z), Vector3(size_xz.x, tile_h, size_xz.y), tex_key, 1.8, tint)
	if walk_body != null:
		R33Kit._add_col_shape(walk_body, tname + "_WalkCol", Vector3(center_base.x, cy, center_base.z), Vector3(size_xz.x, tile_h, size_xz.y))


func _add_rooftop_stepping_path(
	bld: Dictionary,
	pname: String,
	pts_xz: Array[Vector2],
	step_size: Vector2,
	y_base: float
) -> void:
	for i: int in range(pts_xz.size()):
		var pt: Vector2 = pts_xz[i]
		var alt: bool = (i % 2 == 1)
		var tex: String = "cobble_street" if alt else "plaza_flagstone"
		var col: Color = Color(1.04, 0.94, 0.82) if alt else Color(1.03, 0.99, 0.92)
		_add_rooftop_flagstone_tile(bld, "%s_%d" % [pname, i], Vector3(pt.x, y_base, pt.y), step_size, tex, col, 0.030)


func _add_rooftop_patio_checkerboard(
	bld: Dictionary,
	pname: String,
	center_xz: Vector2,
	cols: int,
	rows: int,
	tile_sz: float,
	gap: float,
	y_base: float
) -> void:
	var pitch: float = tile_sz + gap
	var x0: float = center_xz.x - float(cols - 1) * pitch * 0.5
	var z0: float = center_xz.y - float(rows - 1) * pitch * 0.5
	for r: int in range(rows):
		for c: int in range(cols):
			var chk: bool = ((r + c) % 2 == 0)
			var tex: String = "plaza_flagstone" if chk else "cobble_street"
			var col: Color = Color(1.05, 1.01, 0.94) if chk else Color(1.02, 0.89, 0.74)
			var pos: Vector3 = Vector3(x0 + float(c) * pitch, y_base, z0 + float(r) * pitch)
			_add_rooftop_flagstone_tile(bld, "%s_%d_%d" % [pname, r, c], pos, Vector2(tile_sz, tile_sz), tex, col, 0.030)


func _add_rooftop_tea_cart(
	bld: Dictionary,
	cname: String,
	local_base: Vector3,
	yaw_deg: float = 0.0
) -> void:
	var rooftop_grp: Node3D = bld.get("rooftop_grp", null) as Node3D
	if rooftop_grp == null:
		return
	var g: Node3D = Node3D.new()
	g.name = cname
	g.position = local_base
	g.rotation_degrees.y = yaw_deg
	rooftop_grp.add_child(g)
	_mats.mark_no_batch(g)

	var by: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	R33Kit._add_vis_box(g, _mats, "AxleBeam", Vector3(0.0, 0.22, 0.0), Vector3(0.76, 0.08, 0.12), "timber_beam_dark", 1.2)
	for sgn_z: float in [-1.0, 1.0]:
		var wz: float = sgn_z * 0.38
		R33Kit._add_vis_box(g, _mats, "Wheel_%d" % int(sgn_z), Vector3(0.0, 0.25, wz), Vector3(0.50, 0.50, 0.08), "wood_oak_furniture", 1.2, Color(0.88, 0.72, 0.54))
		R33Kit._add_vis_box(g, _mats, "WheelHub_%d" % int(sgn_z), Vector3(0.0, 0.25, wz), Vector3(0.14, 0.14, 0.14), "wood_oak_furniture", 0.8, Color(1.22, 0.98, 0.44))
	R33Kit._add_vis_box(g, _mats, "CartBed", Vector3(0.0, 0.51, 0.0), Vector3(0.94, 0.12, 0.62), "wood_oak_furniture", 1.5)
	R33Kit._add_vis_box(g, _mats, "CartTrayRim", Vector3(0.0, 0.60, 0.0), Vector3(1.02, 0.06, 0.70), "timber_beam_dark", 1.4)
	R33Kit._add_vis_box(g, _mats, "HandleBar", Vector3(0.58, 0.66, 0.0), Vector3(0.08, 0.08, 0.56), "timber_beam_dark", 1.0)
	for sz_h: float in [-0.24, 0.24]:
		R33Kit._add_vis_box(g, _mats, "HandleArm_%d" % int(sz_h * 100.0), Vector3(0.52, 0.62, sz_h), Vector3(0.14, 0.06, 0.06), "timber_beam_dark", 0.8)
	for sx_p: float in [-0.42, 0.42]:
		for sz_p: float in [-0.26, 0.26]:
			R33Kit._add_vis_box(g, _mats, "CanopyPost_%d_%d" % [int(sx_p * 100.0), int(sz_p * 100.0)], Vector3(sx_p, 1.055, sz_p), Vector3(0.06, 0.85, 0.06), "timber_beam_dark", 1.2)
	R33Kit._add_vis_box(g, _mats, "CartCanopyRoof", Vector3(0.0, 1.55, 0.0), Vector3(1.14, 0.14, 0.82), "awning_red_cream", 1.6, Color(1.04, 0.98, 0.94))
	R33Kit._add_vis_box(g, _mats, "CartCanopyPeak", Vector3(0.0, 1.67, 0.0), Vector3(0.68, 0.10, 0.52), "awning_red_cream", 1.2, Color(1.06, 0.96, 0.90))
	R33Kit._add_vis_box(g, _mats, "TeaKettle", Vector3(0.18, 0.74, 0.0), Vector3(0.22, 0.22, 0.22), "roof_slate_blue", 0.7, Color(0.96, 1.02, 1.12))
	R33Kit._add_vis_box(g, _mats, "PastryPlatter", Vector3(-0.22, 0.67, 0.0), Vector3(0.34, 0.08, 0.28), "plaster_warm_ochre", 0.8, Color(1.12, 0.88, 0.44))

	_add_col_box(bld, cname + "_BodyCol", local_base + by * Vector3(0.04, 0.44, 0.0), Vector3(1.22, 0.88, 0.88), yaw_deg, LAYER_SOLID)
	_add_col_box(bld, cname + "_CanopyCol", local_base + by * Vector3(0.0, 1.59, 0.0), Vector3(1.16, 0.30, 0.84), yaw_deg, LAYER_SOLID)


func _add_rooftop_flower_trellis(
	bld: Dictionary,
	tname: String,
	local_base: Vector3,
	span_w: float = 2.80,
	height_m: float = 2.55,
	yaw_deg: float = 0.0,
	bloom_tint: Color = Color(0.98, 0.62, 0.72)
) -> void:
	var rooftop_grp: Node3D = bld.get("rooftop_grp", null) as Node3D
	if rooftop_grp == null:
		return
	var g: Node3D = Node3D.new()
	g.name = tname
	g.position = local_base
	g.rotation_degrees.y = yaw_deg
	rooftop_grp.add_child(g)
	_mats.mark_no_batch(g)

	var by: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var half_span: float = span_w * 0.5
	var plinth_h: float = 0.24
	var beam_bot: float = height_m - 0.22
	var post_h: float = maxf(0.5, beam_bot - plinth_h)
	var post_cy: float = plinth_h + post_h * 0.5
	for sgn: float in [-1.0, 1.0]:
		var px: float = sgn * half_span
		R33Kit._add_vis_box(g, _mats, "TrellisPlinth_%d" % int(sgn), Vector3(px, plinth_h * 0.5, 0.0), Vector3(0.28, plinth_h, 0.66), "curb_stone", 1.4)
		for sz_l: float in [-0.22, 0.22]:
			R33Kit._add_vis_box(g, _mats, "TrellisPost_%d_%d" % [int(sgn), int(sz_l * 100.0)], Vector3(px, post_cy, sz_l), Vector3(0.12, post_h, 0.12), "timber_beam_dark", 1.6)
		for bi: int in range(3):
			var by_r: float = plinth_h + 0.48 + float(bi) * 0.58
			R33Kit._add_vis_box(g, _mats, "TrellisRung_%d_%d" % [int(sgn), bi], Vector3(px, by_r, 0.0), Vector3(0.06, 0.08, 0.34), "wood_oak_furniture", 1.2)
		R33Kit.add_cyl_furniture_col(bld, "%s_FrameCol_%d" % [tname, int(sgn)], local_base + by * Vector3(px, height_m * 0.5, 0.0), 0.36, height_m, LAYER_SOLID)
		R33Kit._add_vis_box(g, _mats, "VineDrapeSide_%d" % int(sgn), Vector3(px, height_m * 0.52, 0.0), Vector3(0.32, height_m * 0.64, 0.64), "grass_terrace_wheat", 0.9, Color(0.42, 0.78, 0.36))
		R33Kit._add_vis_box(g, _mats, "BloomClusterSide_%d" % int(sgn), Vector3(px, height_m * 0.62, 0.0), Vector3(0.38, 0.44, 0.48), "awning_red_cream", 0.8, bloom_tint)

	R33Kit._add_vis_box(g, _mats, "TrellisTopFrame", Vector3(0.0, height_m - 0.14, 0.0), Vector3(span_w + 0.52, 0.16, 0.64), "wood_oak_furniture", 2.0)
	for ri: int in range(5):
		var rx: float = lerpf(-half_span * 0.86, half_span * 0.86, float(ri) / 4.0)
		R33Kit._add_vis_box(g, _mats, "TrellisRafter_%d" % ri, Vector3(rx, height_m - 0.01, 0.0), Vector3(0.11, 0.10, 0.84), "timber_beam_dark", 1.4)
	R33Kit._add_vis_box(g, _mats, "VineDrapeTop", Vector3(0.0, height_m + 0.10, 0.0), Vector3(span_w + 0.24, 0.16, 0.68), "grass_terrace_wheat", 1.0, Color(0.44, 0.80, 0.38))
	R33Kit._add_vis_box(g, _mats, "BloomCrownTop", Vector3(0.0, height_m + 0.20, 0.0), Vector3(span_w * 0.78, 0.14, 0.46), "awning_red_cream", 0.9, bloom_tint)
	_add_col_box(bld, tname + "_TopCol", local_base + by * Vector3(0.0, height_m - 0.05, 0.0), Vector3(span_w + 0.54, 0.34, 0.86), yaw_deg, LAYER_SOLID)


func _add_rooftop_octagonal_herb_bed(
	bld: Dictionary,
	hname: String,
	local_base: Vector3
) -> void:
	var rooftop_grp: Node3D = bld.get("rooftop_grp", null) as Node3D
	if rooftop_grp == null:
		return
	var g: Node3D = Node3D.new()
	g.name = hname
	g.position = local_base
	rooftop_grp.add_child(g)
	_mats.mark_no_batch(g)

	R33Kit._add_vis_box(g, _mats, "StoneCurbOuter", Vector3(0.0, 0.17, 0.0), Vector3(2.10, 0.34, 2.10), "stone_foundation", 2.0)
	R33Kit._add_vis_box(g, _mats, "StoneCurbInner", Vector3(0.0, 0.43, 0.0), Vector3(1.56, 0.18, 1.56), "curb_stone", 1.8, Color(1.03, 1.00, 0.95), 45.0)
	R33Kit._add_vis_box(g, _mats, "HerbBedSoil", Vector3(0.0, 0.55, 0.0), Vector3(1.26, 0.06, 1.26), "dirt_path_moss", 1.4, Color(0.54, 0.44, 0.32), 45.0)
	for sx: float in [-0.40, 0.40]:
		for sz: float in [-0.40, 0.40]:
			R27Props3D.add_3d_potted_plant(g, _mats, "%s_Herb_%d_%d" % [hname, int(sx * 10.0), int(sz * 10.0)], Vector3(sx, 0.58, sz), 0.68, (sx + sz) * 45.0)
	R33Kit._add_vis_box(g, _mats, "ObeliskBase", Vector3(0.0, 0.70, 0.0), Vector3(0.42, 0.24, 0.42), "curb_stone", 1.0)
	R33Kit._add_vis_box(g, _mats, "EmeraldCrystal", Vector3(0.0, 1.01, 0.0), Vector3(0.24, 0.38, 0.24), "plaster_sage_trim", 0.6, Color(0.46, 1.12, 0.84), 45.0, false, false, 1.20)
	R33Kit._add_vis_box(g, _mats, "CapFinial", Vector3(0.0, 1.25, 0.0), Vector3(0.30, 0.10, 0.30), "wood_oak_furniture", 0.6, Color(1.22, 0.98, 0.44))

	var ol: OmniLight3D = OmniLight3D.new()
	ol.name = hname + "_HerbGlow"
	ol.position = Vector3(0.0, 1.10, 0.0)
	ol.light_color = Color("#58F2B8")
	ol.light_energy = 1.60
	ol.omni_range = 9.0
	ol.omni_attenuation = 1.15
	ol.shadow_enabled = false
	g.add_child(ol)
	(bld.get("all_lights", []) as Array).append(ol)

	_add_col_box(bld, hname + "_BaseCol", local_base + Vector3(0.0, 0.28, 0.0), Vector3(2.14, 0.56, 2.14), 0.0, LAYER_SOLID)
	R33Kit.add_cyl_furniture_col(bld, hname + "_CoreCol", local_base + Vector3(0.0, 0.66, 0.0), 1.02, 1.32, LAYER_SOLID)


static func _build_rooftop_grass_tuft_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blade_angles: Array[float] = [0.0, 120.0, 240.0]
	var blade_leans: Array[float] = [0.090, 0.105, 0.080]
	var blade_heights: Array[float] = [0.30, 0.27, 0.32]
	var base_half_w: float = 0.072
	var t_steps: Array[float] = [0.0, 0.46, 1.0]
	var segs: int = t_steps.size() - 1
	for bi: int in range(3):
		var a_rad: float = deg_to_rad(blade_angles[bi])
		var dir_x: float = cos(a_rad)
		var dir_z: float = sin(a_rad)
		var tan_x: float = -dir_z
		var tan_z: float = dir_x
		var rad_off: float = 0.032
		var bh: float = blade_heights[bi]
		var lean: float = blade_leans[bi]
		for si: int in range(segs):
			var t0: float = t_steps[si]
			var t1: float = t_steps[si + 1]
			var w0: float = base_half_w * (1.0 - t0 * 0.78)
			var w1: float = 0.0 if si == segs - 1 else base_half_w * (1.0 - t1 * 0.78)
			var y0: float = lerpf(-0.015, bh, t0)
			var y1: float = lerpf(-0.015, bh, t1)
			var off0: float = rad_off + lean * (t0 * t0)
			var off1: float = rad_off + lean * (t1 * t1)
			var c0: Vector3 = Vector3(dir_x * off0, y0, dir_z * off0)
			var c1: Vector3 = Vector3(dir_x * off1, y1, dir_z * off1)
			var nrm: Vector3 = Vector3(dir_x * 0.22, 0.96, dir_z * 0.22).normalized()
			var l0: Vector3 = c0 - Vector3(tan_x * w0, 0.0, tan_z * w0)
			var r0: Vector3 = c0 + Vector3(tan_x * w0, 0.0, tan_z * w0)
			var col0: Color = Color(t0, t0, t0, 1.0)
			var col1: Color = Color(t1, t1, t1, 1.0)
			if si == segs - 1:
				st.set_normal(nrm); st.set_color(col0); st.set_uv(Vector2(0.0, t0)); st.add_vertex(l0)
				st.set_normal(nrm); st.set_color(col1); st.set_uv(Vector2(0.5, t1)); st.add_vertex(c1)
				st.set_normal(nrm); st.set_color(col0); st.set_uv(Vector2(1.0, t0)); st.add_vertex(r0)
			else:
				var l1: Vector3 = c1 - Vector3(tan_x * w1, 0.0, tan_z * w1)
				var r1: Vector3 = c1 + Vector3(tan_x * w1, 0.0, tan_z * w1)
				st.set_normal(nrm); st.set_color(col0); st.set_uv(Vector2(0.0, t0)); st.add_vertex(l0)
				st.set_normal(nrm); st.set_color(col1); st.set_uv(Vector2(0.0, t1)); st.add_vertex(l1)
				st.set_normal(nrm); st.set_color(col1); st.set_uv(Vector2(1.0, t1)); st.add_vertex(r1)
				st.set_normal(nrm); st.set_color(col0); st.set_uv(Vector2(0.0, t0)); st.add_vertex(l0)
				st.set_normal(nrm); st.set_color(col1); st.set_uv(Vector2(1.0, t1)); st.add_vertex(r1)
				st.set_normal(nrm); st.set_color(col0); st.set_uv(Vector2(1.0, t0)); st.add_vertex(r0)
	return st.commit()


static func _node_relative_xz_rect(root: Node3D, node: MeshInstance3D, pad_m: float) -> Rect2:
	if node.mesh == null:
		return Rect2()
	var la: AABB = node.mesh.get_aabb()
	var rel_xf: Transform3D = Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != root:
		if cur is Node3D:
			rel_xf = (cur as Node3D).transform * rel_xf
		cur = cur.get_parent()
	var min_x: float = 1e9
	var max_x: float = -1e9
	var min_z: float = 1e9
	var max_z: float = -1e9
	for dx: float in [0.0, la.size.x]:
		for dy: float in [0.0, la.size.y]:
			for dz: float in [0.0, la.size.z]:
				var wp: Vector3 = rel_xf * (la.position + Vector3(dx, dy, dz))
				min_x = minf(min_x, wp.x)
				max_x = maxf(max_x, wp.x)
				min_z = minf(min_z, wp.z)
				max_z = maxf(max_z, wp.z)
	return Rect2(min_x - pad_m, min_z - pad_m, (max_x - min_x) + pad_m * 2.0, (max_z - min_z) + pad_m * 2.0)


static func add_rooftop_grass_tufts(
	bld: Dictionary,
	mats: R30Materials,
	turf_y: float,
	seed_val: int,
	target_count: int = 52,
	extra_rects: Array[Rect2] = [],
	npc_list: Array[Dictionary] = [],
	interact_list: Array[Dictionary] = []
) -> void:
	var rg: Node3D = bld.get("rooftop_grp", null) as Node3D
	if rg == null or mats == null:
		return
	var prev: Node = rg.get_node_or_null("RooftopGrass3D_MMI")
	if prev != null:
		prev.queue_free()

	var bid: String = str(bld.get("id", ""))
	var W: float = float(bld.get("width", 20.0))
	var D: float = float(bld.get("depth", 16.0))
	var turf_w: float = maxf(4.0, W - 3.4)
	var turf_d: float = maxf(3.6, D - 3.4)
	var min_x: float = -turf_w * 0.5 + 0.38
	var max_x: float =  turf_w * 0.5 - 0.38
	var min_z: float = -turf_d * 0.5 + 0.38
	var max_z: float =  turf_d * 0.5 - 0.38

	var excl: Array[Rect2] = []
	for er: Rect2 in extra_rects:
		excl.append(er)

	# 1. Colliders near rooftop floor height (+0.34m pad)
	for body_key: String in ["solid_body", "rail_body"]:
		var body: StaticBody3D = bld.get(body_key, null) as StaticBody3D
		if body == null:
			continue
		for ch: Node in body.get_children():
			if ch is CollisionShape3D:
				var cs: CollisionShape3D = ch as CollisionShape3D
				if cs.shape == null:
					continue
				var cy: float = cs.position.y
				if cy < turf_y - 0.80 or cy > turf_y + 2.40:
					continue
				var hx: float = 0.45
				var hz: float = 0.45
				if cs.shape is BoxShape3D:
					var bs: Vector3 = (cs.shape as BoxShape3D).size * 0.5
					var yaw_r: float = absf(cs.rotation.y)
					if yaw_r > 0.05:
						var ext: float = maxf(bs.x, bs.z)
						hx = ext
						hz = ext
					else:
						hx = bs.x
						hz = bs.z
				elif cs.shape is CylinderShape3D:
					var cr: float = (cs.shape as CylinderShape3D).radius
					hx = cr
					hz = cr
				excl.append(Rect2(cs.position.x - hx - 0.34, cs.position.z - hz - 0.34, (hx + 0.34) * 2.0, (hz + 0.34) * 2.0))

	# 2. Non-turf rooftop walkways, stone tiles, planters, gazebos & furniture meshes
	var skip_tokens: Array[String] = ["Patio", "Path", "Tile", "Paver", "Compass", "Walkway", "Cart", "Trellis", "Lamp", "Bench", "Alembic", "Arch", "Pergola", "Gazebo", "Table", "Fountain", "Planter", "Pole", "Astrolabe"]
	var stack: Array[Node] = [rg]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			var nm: String = String(mi.name)
			var pnm: String = String(mi.get_parent().name) if mi.get_parent() != null else ""
			var hit_tok: bool = false
			for tok: String in skip_tokens:
				if tok in nm or tok in pnm:
					hit_tok = true
					break
			if hit_tok:
				var rr: Rect2 = _node_relative_xz_rect(rg, mi, 0.28)
				if rr.size.x > 0.1 and rr.size.y > 0.1:
					excl.append(rr)

	# 3. Rooftop NPCs & Interactables
	var l2w: Callable = bld.get("local_to_world", Callable()) as Callable
	if l2w.is_valid():
		var b_pos: Vector3 = bld.get("floor_center", Vector3.ZERO) as Vector3
		var yaw_rad: float = deg_to_rad(float(bld.get("yaw_deg", 0.0)))
		var inv_basis: Basis = Basis(Vector3.UP, -yaw_rad)
		for arr_ref: Array in [npc_list, interact_list]:
			for item_v: Variant in arr_ref:
				if item_v is Dictionary:
					var item: Dictionary = item_v as Dictionary
					if str(item.get("building_id", "")) == bid and int(item.get("floor_idx", -99)) == 2:
						var wp: Vector3 = item.get("world_pos", item.get("pos", Vector3.ZERO)) as Vector3
						var lp: Vector3 = inv_basis * (wp - b_pos)
						excl.append(Rect2(lp.x - 0.85, lp.z - 0.85, 1.70, 1.70))

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	var pts: Array[Vector3] = []
	var yaws: Array[float] = []
	var scales: Array[float] = []
	var seeds: Array[float] = []

	var attempts: int = 0
	var max_attempts: int = target_count * 48
	while pts.size() < target_count and attempts < max_attempts:
		attempts += 1
		var lx: float = rng.randf_range(min_x, max_x)
		var lz: float = rng.randf_range(min_z, max_z)
		var p2: Vector2 = Vector2(lx, lz)
		var blocked: bool = false
		for er: Rect2 in excl:
			if er.has_point(p2):
				blocked = true
				break
		if blocked:
			continue
		var too_close: bool = false
		for prev_p: Vector3 in pts:
			var dx: float = prev_p.x - lx
			var dz: float = prev_p.z - lz
			if dx * dx + dz * dz < 0.24:
				too_close = true
				break
		if too_close:
			continue
		pts.append(Vector3(lx, turf_y - 0.005, lz))
		yaws.append(rng.randf_range(0.0, TAU))
		scales.append(rng.randf_range(0.84, 1.16))
		seeds.append(rng.randf())

	if pts.is_empty():
		return

	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _build_rooftop_grass_tuft_mesh()
	mm.instance_count = pts.size()
	for i: int in range(pts.size()):
		var sc: float = scales[i]
		var xf: Transform3D = Transform3D(Basis(Vector3.UP, yaws[i]).scaled(Vector3(sc * 1.08, sc, sc * 1.08)), pts[i])
		mm.set_instance_transform(i, xf)
		mm.set_instance_custom_data(i, Color(seeds[i], 0.0, 0.0, 1.0))

	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "RooftopGrass3D_MMI"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if mats.has_method("get_grass_blades_3d_mat"):
		mmi.material_override = mats.call("get_grass_blades_3d_mat", false) as Material
	else:
		mmi.material_override = mats.get_world_mat("grass_terrace_wheat", Vector2(2.2, 2.2), Color(0.56, 0.84, 0.42))
	mmi.custom_aabb = AABB(Vector3(-turf_w * 0.55, turf_y - 0.25, -turf_d * 0.55), Vector3(turf_w * 1.10, 1.00, turf_d * 1.10))
	rg.add_child(mmi)
	mats.mark_no_batch(mmi)


# ---------------------------------------------------------------------------
# 1. grand_tavern — 晨风旅馆与大酒馆 (B1 / 1F / 2F, 24 x 18m)
# ---------------------------------------------------------------------------
func _build_grand_tavern(cmap: Dictionary) -> void:
	var windows: Array[Dictionary] = [
		# 1F windows
		{"wall": "south", "offset": -7.2, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "south", "offset": -3.8, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "south", "offset":  3.8, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "south", "offset":  7.2, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "north", "offset": -7.2, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "north", "offset":  0.0, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "north", "offset":  7.2, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "west",  "offset": -4.6, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "west",  "offset":  5.6, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "east",  "offset": -5.4, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "east",  "offset":  5.6, "y": 2.05, "w": 1.80, "h": 1.55},
		# 2F windows (omitting south +2.4 & east +4.6 slots occupied by real 2F double doors!)
		{"wall": "north", "offset": -7.8, "y": 6.25, "w": 1.80, "h": 1.50},
		{"wall": "north", "offset":  0.0, "y": 6.25, "w": 1.80, "h": 1.50},
		{"wall": "north", "offset":  7.8, "y": 6.25, "w": 1.80, "h": 1.50},
		{"wall": "south", "offset": -7.2, "y": 6.25, "w": 1.75, "h": 1.50},
		{"wall": "south", "offset": -2.4, "y": 6.25, "w": 1.75, "h": 1.50},
		{"wall": "south", "offset":  7.2, "y": 6.25, "w": 1.75, "h": 1.50},
		{"wall": "west",  "offset": -5.2, "y": 6.25, "w": 1.70, "h": 1.50},
		{"wall": "west",  "offset":  0.0, "y": 6.25, "w": 1.70, "h": 1.50},
		{"wall": "west",  "offset":  5.2, "y": 6.25, "w": 1.70, "h": 1.50},
		{"wall": "east",  "offset": -5.2, "y": 6.25, "w": 1.70, "h": 1.50},
		{"wall": "east",  "offset":  0.0, "y": 6.25, "w": 1.70, "h": 1.50},
	]
	var bld: Dictionary = _build_bld(cmap, "grand_tavern", {
		"id": "grand_tavern",
		"name_zh": "晨风旅馆与大酒馆",
		"center": Vector3(-71.0, 9.0, 34.0),
		"face_target_xz": Vector2(0.0, 0.0),
		"size": Vector3(24.0, 9.0, 18.0),
		"plinth_y": 0.20,
		"floors": [
			{"idx": -1, "code": "B1", "label_zh": "B1 橡木储酒窖", "y_local": -4.2, "ceil_h": 4.0},
			{"idx": 0,  "code": "1F", "label_zh": "1F 酒馆吧台大厅", "y_local": 0.0,  "ceil_h": 4.4},
			{"idx": 1,  "code": "2F", "label_zh": "2F 旅馆客房环廊", "y_local": 4.4,  "ceil_h": 4.6},
		],
		"has_basement_cutout": true,
		"has_rooftop_garden": false,
		"wall_tex": "plaster_timber_cream",
		"lower_wall_tex": "stone_foundation",
		"facade_style": "tavern",
		"ext_stair_side": "east",
		"plinth_tex": "stone_foundation",
		"roof_tex": "roof_terracotta",
		"floor_tex": "wood_planks_oak",
		"floor_2f_tex": "wood_planks_oak",
		"basement_wall_tex": "stone_foundation",
		"basement_floor_tex": "plaza_flagstone",
		"roof_rafter_tex": "timber_beam_dark",
		"door_style": "tavern",
		"door_width": 2.8,
		"door_height": 3.0,
		"door_x": 0.0,
		"door_2f": [
			{"side": "south", "offset": 2.25, "width": 2.40, "height": 2.70, "y": 4.4, "style": "tavern", "swing_sign": 1.0},
			{"side": "east",  "offset": 4.60, "width": 2.20, "height": 2.65, "y": 4.4, "style": "tavern", "swing_sign": 1.0},
		],
		"sign_kind": "tavern",
		"has_chimney": true,
		"chimney_local_xz": Vector2(-10.5, 2.4),
		"has_dormers": true,
		"windows": windows,
		"stair_openings": [
			{"floor_idx": 0, "rect_xz": Rect2(-7.45, -5.20, 2.90, 8.05)},
			{"floor_idx": 1, "rect_xz": Rect2(1.20, -5.65, 8.05, 2.90)},
		],
		"atrium_rects": [
			Rect2(-9.60, -2.50, 7.60, 5.00),
		],
	})

	# Interior Staircases (identical geometry to QA waypoints) + Chandeliers
	R33Kit.add_interior_staircase(bld, _mats, "TavernB1Stair", -1, 0, Vector3(-6.00, -4.20, 2.60), Vector3(-6.00, 0.0, -5.00), 2.40, 14, "plaza_flagstone", "stone_foundation")
	R33Kit.add_interior_staircase(bld, _mats, "TavernMain2FStair", 0, 1, Vector3(9.00, 0.0, -4.20), Vector3(1.40, 4.40, -4.20), 2.40, 15, "wood_oak_furniture", "timber_beam_dark")
	R33Kit.add_ceiling_chandelier(bld, _mats, "TavernChandelierW", Vector3(-5.80, 9.00, 0.0), 1.75, 1.35, 2.5, 16.0)
	R33Kit.add_ceiling_chandelier(bld, _mats, "TavernChandelierE", Vector3(4.20, 9.00, 1.50), 1.65, 1.25, 2.3, 15.0)

	# Exterior East 2F Balcony + East Timber Staircase + Cantilevered Front-East Sky-Bridge Vestibule
	R33Kit.add_2f_balcony_and_door(bld, _mats, "east", 4.4, -4.20, 8.40, 2.40, "tavern", [{"edge": "right", "s0": -1.2, "s1": 1.2}])
	R33Kit.add_exterior_staircase(bld, _mats, "TavernEastExtStair", Vector3(13.45, -0.20, -6.20), Vector3(13.45, 4.37, -0.06), 1.90, 14, "wood_oak_furniture", "timber_beam_dark", 0)
	R33Kit.seal_wall_stair_crevice(bld, _mats, "TavernEastCreviceSeal_Lo", Vector3(12.1825, 0.4025, -4.80), Vector3(0.235, 1.095, 2.60), "stone_foundation", 0)
	R33Kit.seal_wall_stair_crevice(bld, _mats, "TavernEastCreviceSeal_Hi", Vector3(12.1825, 1.1275, -1.80), Vector3(0.235, 2.545, 3.32), "stone_foundation", 0)
	var vest: Node3D = _add_exterior_rect_deck(
		bld, "TavernCliffVestibule",
		Rect2(0.90, 9.03, 2.75, 2.47), 4.35, 0.16,
		"harbor_wood_pier", 2.2, Color(0.98, 0.94, 0.88), ["west"], 1
	)
	if vest != null:
		var vest_rail_body: StaticBody3D = bld.get("rail_body", null) as StaticBody3D
		R33Kit._add_vis_box(vest, _mats, "TavernCliffVestibule_RailTop_east", Vector3(3.57, 4.35 + 0.91, 9.75), Vector3(0.16, 0.10, 1.48), "wood_oak_furniture", 1.8)
		R33Kit._add_vis_box(vest, _mats, "TavernCliffVestibule_RailLow_east", Vector3(3.57, 4.35 + 0.08, 9.75), Vector3(0.05, 0.10, 1.14), "timber_beam_dark", 1.8)
		R33Kit._add_vis_box(vest, _mats, "TavernCliffVestibule_RailPost_east_0", Vector3(3.57, 4.35 + 0.43, 9.10), Vector3(0.10, 0.86, 0.10), "timber_beam_dark", 1.2)
		R33Kit._add_vis_box(vest, _mats, "TavernCliffVestibule_RailPost_east_1", Vector3(3.57, 4.35 + 0.43, 10.40), Vector3(0.10, 0.86, 0.10), "timber_beam_dark", 1.2)
		R33Kit._add_col_shape(vest_rail_body, "TavernCliffVestibule_RailCol_east", Vector3(3.57, 4.35 + 0.55, 9.75), Vector3(0.24, 1.08, 1.48))
		_add_exterior_knee_brace(vest, bld, "TavernVestibuleBrace_W", Vector3(1.22, 2.75, 9.05), Vector3(1.22, 4.19, 10.95), 0.22)
		_add_exterior_knee_brace(vest, bld, "TavernVestibuleBrace_E", Vector3(3.32, 2.75, 9.05), Vector3(3.32, 4.19, 10.95), 0.22)
	R33Kit.apply_building_facade_craft(bld, _mats, str(bld.get("facade_style", "tavern")))

	# -----------------------------------------------------------------------
	# Floor B1: 橡木储酒窖 (y = -4.2m inside terrain basement cavity)
	# -----------------------------------------------------------------------
	R33Kit.add_floor_rug(bld, _mats, -1, "B1AisleRug", Vector3(-0.60, -4.20, 2.60), Vector2(5.40, 2.80), 0.0, Color(0.24, 0.50, 0.56))
	R33Kit.add_floor_rug(bld, _mats, -1, "B1TasteRug", Vector3(4.40, -4.20, 0.80), Vector2(4.40, 3.80), 0.0, Color(0.74, 0.28, 0.22))

	var cask_idx: int = 0
	for cx: float in [-8.60, -5.80, -3.00, -0.20]:
		_add_wine_cask(bld, -1, "WineCask_N_%d" % cask_idx, Vector3(cx, 0.0, -7.20), 0.0)
		cask_idx += 1
	for cz: float in [-5.40, -2.60, 0.20, 3.00]:
		_add_wine_cask(bld, -1, "WineCask_E_%d" % cask_idx, Vector3(10.20, 0.0, cz), -90.0)
		cask_idx += 1
	for cz2: float in [-5.40, -2.60, 0.20, 3.00]:
		_add_wine_cask(bld, -1, "WineCask_W_%d" % cask_idx, Vector3(-10.20, 0.0, cz2), 90.0)
		cask_idx += 1

	_add_bottle_cabinet(bld, -1, "CellarBottleRackA", Vector3(4.40, 0.0, -7.80), 3.20, 2.90, 90.0, "tavern")
	_add_bottle_cabinet(bld, -1, "CellarBottleRackB", Vector3(8.00, 0.0, -7.80), 2.80, 2.90, 90.0, "tavern")

	R33Kit.add_oak_table_set(bld, _mats, -1, "CellarTastingTable", Vector3(4.40, -4.20, 0.80), Vector2(1.80, 0.96), 0.0, true, true)
	_bld_record_audit(bld, -1, "cellar_tasting_table", "furniture", Vector3(4.40, 0.0, 0.80), Vector3(1.80, 0.80, 0.96))
	R33Kit.add_crate_stack(bld, _mats, -1, "CellarLoreCratesW", Vector3(-9.60, -4.20, 6.40), 16.0, "wood_oak_furniture", Color(0.86, 0.78, 0.66))
	R33Kit.add_crate_stack(bld, _mats, -1, "CellarLoreCratesE", Vector3(9.60, -4.20, 6.40), -18.0, "wood_oak_furniture", Color(0.86, 0.78, 0.66))
	R33Kit.add_barrel_cluster(bld, _mats, -1, "CellarKegsSE", Vector3(6.20, -4.20, 6.40), 4, 12.0)
	R33Kit.add_barrel_cluster(bld, _mats, -1, "CellarKegsSW", Vector3(-2.60, -4.20, 6.80), 3, -15.0)
	_bld_record_audit(bld, -1, "cellar_kegs_se", "furniture", Vector3(6.20, 0.0, 6.40), Vector3(1.90, 1.00, 1.80))

	var b1_fg: Node3D = R33Kit._get_floor_parent(bld, -1)
	R27Props3D.add_3d_lantern(b1_fg, _mats, "CellarCaskLamp", Vector3(-3.00, -4.20 + 1.37, -6.98), 0.28, 0.38, 1.65, false)
	R27Props3D.add_3d_lantern(b1_fg, _mats, "CellarTastingLamp", Vector3(5.08, -4.20 + 0.80, 0.56), 0.28, 0.38, 1.65, false)
	_add_bld_light(bld, -1, "B1WarmFill_NW", Vector3(-3.00, 2.45, -4.60), Color("#FFD284"), 1.75, 12.5, 0.05, 4.2)
	_add_bld_light(bld, -1, "B1WarmFill_NE", Vector3( 3.20, 2.45, -3.60), Color("#FFD284"), 1.75, 12.5, 0.05, 4.4)
	_add_bld_light(bld, -1, "B1WarmFill_SE", Vector3( 5.08, 2.35,  1.20), Color("#FFD284"), 1.75, 12.5, 0.05, 4.0)
	_add_bld_light(bld, -1, "B1WarmFill_SW", Vector3(-2.40, 2.45,  3.80), Color("#FFD284"), 1.75, 12.5, 0.05, 4.6)

	R33Kit.add_floor_wall_sconce(bld, _mats, -1, "north", "B1Sconce_N", Vector3(1.80, -4.20 + 2.35, -8.60), 0.0, 1.85, 12.5)
	R33Kit.add_floor_wall_sconce(bld, _mats, -1, "south", "B1Sconce_S", Vector3(1.80, -4.20 + 2.35, 8.60), 180.0, 1.85, 12.5)
	R33Kit.add_floor_wall_sconce(bld, _mats, -1, "west", "B1Sconce_W", Vector3(-11.60, -4.20 + 2.35, 5.20), 90.0, 1.85, 12.5)
	R33Kit.add_floor_wall_sconce(bld, _mats, -1, "east", "B1Sconce_E", Vector3(11.60, -4.20 + 2.35, 5.20), -90.0, 1.85, 12.5)
	R33Kit.add_floor_wall_sconce(bld, _mats, -1, "west", "B1Sconce_NW", Vector3(-11.60, -4.20 + 2.40, -4.00), 90.0, 1.85, 12.5)
	R33Kit.add_floor_wall_sconce(bld, _mats, -1, "east", "B1Sconce_NE", Vector3(11.60, -4.20 + 2.40, -4.00), -90.0, 1.85, 12.5)

	_add_bld_npc(bld, -1, "tavern_cellar_keeper", "patron_a", "老酒窖管事 巴特", Vector3(4.40, 0.0, -3.60), 0.0, "酒窖管事", "", "", "", [
		"这十二桶十年陈酿黑橡木麦酒是晨风旅馆的镇店之宝，恒温石窖里酒香正浓呢！",
		"旁边木架上按年份归档了王都各地的葡萄佳酿，连老水手格雷都念念不忘。",
	])
	_add_bld_interact(bld, -1, "tavern_cellar_casks", "tavern", "陈年橡木储酒桶阵", "[E] 察看十年陈酿橡木酒桶", Vector3(2.80, 0.0, -5.20), "橡木桶身刻着晨风酒馆建店年份的烙印，轻敲桶壁还能听见沉稳醇厚的回响。")

	# -----------------------------------------------------------------------
	# Floor 1F: 酒馆吧台大厅 (y = 0.0m)
	# -----------------------------------------------------------------------
	R33Kit.add_floor_rug(bld, _mats, 0, "TavernCenterCarpet", Vector3(0.0, 0.0, 3.60), Vector2(2.80, 6.20), 0.0, Color(0.76, 0.24, 0.20))

	_add_balustrade_run(bld, 0, "B1StairRail_S", Vector3(-7.50, 0.0, 2.90), Vector3(-4.50, 0.0, 2.90), 0.96)
	_add_balustrade_run(bld, 0, "B1StairRail_W", Vector3(-7.50, 0.0, -5.20), Vector3(-7.50, 0.0, 2.90), 0.96)
	_add_balustrade_run(bld, 0, "B1StairRail_E", Vector3(-4.50, 0.0, -5.20), Vector3(-4.50, 0.0, 2.90), 0.96)

	_add_bottle_cabinet(bld, 0, "TavernBottleCabinet", Vector3(10.95, 0.0, 1.40), 5.20, 3.00, 0.0, "tavern")
	_add_bld_light(bld, 0, "TavernBarWarmLight", Vector3(9.40, 2.65, 1.40), Color("#FFCD74"), 1.85, 11.5, 0.05, 4.2)

	R33Kit.add_counter(bld, _mats, 0, "TavernBarCounterMain", Vector3(8.20, 0.0, 1.20), 5.20, 0.88, 1.06, 90.0, "wood_oak_furniture")
	R33Kit.add_floor_prop_box(bld, _mats, 0, "TavernBarCornerPost", Vector3(8.20, 0.57, 4.28), Vector3(0.96, 1.14, 0.96), "timber_beam_dark", 2.0, Color.WHITE, 0.0, true, LAYER_SOLID)
	R33Kit.add_counter(bld, _mats, 0, "TavernBarCounterReturn", Vector3(9.85, 0.0, 4.28), 1.85, 0.88, 1.06, 0.0, "wood_oak_furniture")
	_bld_record_audit(bld, 0, "tavern_bar_counter", "furniture", Vector3(8.20, 0.0, 1.20), Vector3(1.02, 1.06, 5.34))

	var fg_1f: Node3D = R33Kit._get_floor_parent(bld, 0)
	for mz: float in [-0.70, 1.10, 2.90]:
		R27Props3D.add_3d_beer_mugs(fg_1f, _mats, "BarCounterMugs_%.1f" % mz, Vector3(8.20, 1.06, mz), 0.94, 15.0)
	R27Props3D.add_3d_food_feast(fg_1f, _mats, "BarCounterFeastA", Vector3(8.20, 1.06, 0.20), 0.88, 90.0)
	R27Props3D.add_3d_food_feast(fg_1f, _mats, "BarCounterFeastB", Vector3(8.20, 1.06, 2.15), 0.88, 90.0)

	for sz: float in [-0.80, 0.40, 1.60, 2.80]:
		R33Kit.add_floor_prop_box(bld, _mats, 0, "BarStoolSeat_%.1f" % sz, Vector3(7.05, 0.64, sz), Vector3(0.44, 0.08, 0.44), "wood_oak_furniture", 1.5, Color.WHITE, 0.0, false)
		R33Kit.add_floor_prop_box(bld, _mats, 0, "BarStoolLeg_%.1f" % sz, Vector3(7.05, 0.30, sz), Vector3(0.22, 0.60, 0.22), "timber_beam_dark", 1.5, Color.WHITE, 0.0, false)
		R33Kit.add_cyl_furniture_col(bld, "BarStoolCol_%.1f" % sz, Vector3(7.05, 0.34, sz), 0.28, 0.68, LAYER_SOLID)
	R33Kit.add_barrel_cluster(bld, _mats, 0, "TavernBarrelsSE", Vector3(9.80, 0.0, 6.80), 4, 18.0)

	var h_omni: OmniLight3D = R33Kit.add_hearth_fireplace(bld, _mats, 0, "TavernWestHearth", Vector3(-10.55, 0.0, 2.40), 90.0, 1.22, 4.06)
	if h_omni != null:
		h_omni.omni_range = 15.0
	var h_flame: Node3D = fg_1f.get_node_or_null("TavernWestHearth/HearthFire3D/FlamePlumes3D") as Node3D
	if h_flame != null:
		_flame_plumes.append({"node": h_flame, "phase": 0.4})
	R27Props3D.add_3d_hearth_kettle(fg_1f, _mats, "TavernHearthKettle", Vector3(-10.22, 0.16, 2.40), false)
	R33Kit.add_weapon_shield_trophy(bld, _mats, "west", "TavernHearthShield", Vector3(-11.50, 2.65, -0.60), 1.05, 1.20, 90.0)
	_bld_record_audit(bld, 0, "tavern_hearth", "furniture", Vector3(-10.55, 0.0, 2.40), Vector3(1.90, 3.60, 2.70))

	R33Kit.add_floor_rug(bld, _mats, 0, "TavernHearthLoungeRug", Vector3(-9.35, 0.0, 2.40), Vector2(2.00, 4.60), 0.0, Color(0.76, 0.34, 0.22))
	_add_chair(bld, 0, "HearthLoungeChair_N", Vector3(-9.35, 0.0, 0.35), -145.0, Color(0.78, 0.28, 0.24))
	_add_chair(bld, 0, "HearthLoungeChair_S", Vector3(-9.35, 0.0, 4.45), -35.0, Color(0.78, 0.28, 0.24))

	R33Kit.add_floor_prop_box(bld, _mats, 0, "BardStageDeck", Vector3(-9.80, 0.14, -6.70), Vector3(3.30, 0.28, 3.00), "wood_oak_furniture", 2.5, Color.WHITE, 0.0, true, LAYER_WALKABLE)
	R33Kit.add_floor_rug(bld, _mats, 0, "BardStageRug", Vector3(-9.80, 0.28, -6.70), Vector2(2.70, 2.40), 0.0, Color(0.76, 0.24, 0.20))
	R33Kit.add_pennant_banner(bld, _mats, "north", "BardStageBanner", Vector3(-9.80, 1.55, -8.55), 0.92, 1.75, 0.0, "crimson_gold")
	_bld_record_audit(bld, 0, "tavern_bard_stage", "furniture", Vector3(-9.80, 0.0, -6.70), Vector3(3.30, 0.28, 3.00))

	var tav_tables: Array = [
		["TavernTable_SW", Vector3(-3.20, 0.0, 5.80)],
		["TavernTable_WS", Vector3(-8.80, 0.0, 6.40)],
		["TavernTable_NW", Vector3(-2.20, 0.0, -6.50)],
		["TavernTable_NE", Vector3( 1.80, 0.0, -7.20)],
		["TavernTable_SE", Vector3( 3.20, 0.0, 5.80)],
		["TavernTable_EC", Vector3( 4.40, 0.0, 2.60)],
	]
	for tb_v: Variant in tav_tables:
		var tb: Array = tb_v as Array
		var tname: String = str(tb[0])
		var tpos: Vector3 = tb[1] as Vector3
		R33Kit.add_oak_table_set(bld, _mats, 0, tname, tpos, Vector2(1.80, 0.94), 0.0, true, true)
		_bld_record_audit(bld, 0, tname.to_lower(), "furniture", tpos, Vector3(1.80, 0.80, 0.94))

	R33Kit.add_floor_wall_sconce(bld, _mats, 0, "north", "Tavern1FSconce_N1", Vector3(-4.20, 2.55, -8.60), 0.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 0, "north", "Tavern1FSconce_N2", Vector3( 0.70, 2.55, -8.60), 0.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 0, "south", "Tavern1FSconce_S1", Vector3(-5.50, 2.55,  8.60), 180.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 0, "south", "Tavern1FSconce_S2", Vector3( 5.50, 2.55,  8.60), 180.0)
	_add_potted_plant(bld, 0, "Tavern1FPlant_SE", Vector3(10.80, 0.0, 7.60), 0.86, -20.0)
	_add_potted_plant(bld, 0, "Tavern1FPlant_SW", Vector3(-10.80, 0.0, 7.60), 0.86, 20.0)

	_add_bld_npc(bld, 0, "marta", "marta", "掌柜 玛尔塔", Vector3(9.60, 0.0, 0.40), -90.0, "innkeeper", "inn_rest", "", "", [
		"欢迎来到三层晨风旅馆与大酒馆！地下橡木酒窖藏着十年黑橡麦酒，二楼三间观景客房也已铺好软床。",
		"想在二楼客房美美歇一晚吗？只要 30G 就能让全队恢复全部生命与魔力！",
	])
	_add_bld_npc(bld, 0, "tavern_bartender", "patron_b", "酒保 雷恩", Vector3(9.60, 0.0, 2.60), -90.0, "酒保", "", "", "", [
		"刚从楼下 B1 橡木储酒窖现打的冰镇黑麦酒，配上烤肉拼盘最是解乏！",
	])
	_add_bld_npc(bld, 0, "tavern_bard", "bard", "吟游诗人 布林", Vector3(-9.80, 0.28, -6.70), 135.0, "bard", "", "", "", [
		"♪ 环山王都四层灯火照着翡翠港湾，晨风酒馆的麦酒暖遍天涯旅人～",
		"走上东北橡木长梯来到二楼环廊，还能直接推开阳台门踏上崖壁栈桥直通山腰观景平台！",
	])
	_add_bld_npc(bld, 0, "tavern_patron_a", "patron_a", "老水手 格雷", Vector3(-1.80, 0.0, 5.80), -90.0, "patron", "", "", "", [
		"在 0m 海湾水车码头停好船，上来喝一杯暖身麦酒，真是人生一大乐事！",
	])
	_add_bld_interact(bld, 0, "tavern_inn_rest", "tavern_inn_rest", "晨风旅馆休息", "[E] 晨风大酒馆与旅馆休息（30G · 回复全队 HP/MP）", Vector3(6.00, 0.0, 0.40), "", 30)

	# -----------------------------------------------------------------------
	# Floor 2F: 旅馆客房环廊 (y = +4.4m)
	# -----------------------------------------------------------------------
	_add_balustrade_run(bld, 1, "AtriumRail_N", Vector3(-9.60, 0.0, -2.50), Vector3(-2.00, 0.0, -2.50), 1.00)
	_add_balustrade_run(bld, 1, "AtriumRail_S", Vector3(-9.60, 0.0,  2.50), Vector3(-2.00, 0.0,  2.50), 1.00)
	_add_balustrade_run(bld, 1, "AtriumRail_W", Vector3(-9.60, 0.0, -2.50), Vector3(-9.60, 0.0,  2.50), 1.00)
	_add_balustrade_run(bld, 1, "AtriumRail_E", Vector3(-2.00, 0.0, -2.50), Vector3(-2.00, 0.0,  2.50), 1.00)

	_add_balustrade_run(bld, 1, "Stair2FRail_N", Vector3(1.20, 0.0, -5.70), Vector3(9.30, 0.0, -5.70), 1.00)
	_add_balustrade_run(bld, 1, "Stair2FRail_S", Vector3(1.20, 0.0, -2.70), Vector3(9.30, 0.0, -2.70), 1.00)
	_add_balustrade_run(bld, 1, "Stair2FRail_E", Vector3(9.30, 0.0, -5.70), Vector3(9.30, 0.0, -2.70), 1.00)

	R33Kit.add_floor_prop_box(bld, _mats, 1, "SuitePartition_W", Vector3(-4.00, 4.40 + 1.35, -7.25), Vector3(0.20, 2.70, 2.75), "plaster_timber_cream", 2.2, Color.WHITE, 0.0, true, LAYER_SOLID)
	R33Kit.add_floor_prop_box(bld, _mats, 1, "SuitePartition_E", Vector3( 4.00, 4.40 + 1.35, -7.25), Vector3(0.20, 2.70, 2.75), "plaster_timber_cream", 2.2, Color.WHITE, 0.0, true, LAYER_SOLID)

	var suite_specs: Array = [
		["Suite1", -8.00, Color(0.98, 0.90, 0.78), "crimson_gold"],
		["Suite2",  0.00, Color(0.78, 0.88, 0.98), "chapel_blue"],
		["Suite3",  8.00, Color(0.88, 0.96, 0.80), "teal_festival"],
	]
	for ss_v: Variant in suite_specs:
		var ss: Array = ss_v as Array
		var s_tag: String = str(ss[0])
		var sx: float = float(ss[1])
		var q_col: Color = ss[2] as Color
		var b_sty: String = str(ss[3])

		R33Kit.add_floor_prop_box(bld, _mats, 1, s_tag + "_PierL", Vector3(sx - 2.45, 4.40 + 1.35, -5.86), Vector3(2.30, 2.70, 0.20), "plaster_timber_cream", 2.2, Color.WHITE, 0.0, true, LAYER_SOLID)
		R33Kit.add_floor_prop_box(bld, _mats, 1, s_tag + "_PierR", Vector3(sx + 2.45, 4.40 + 1.35, -5.86), Vector3(2.30, 2.70, 0.20), "plaster_timber_cream", 2.2, Color.WHITE, 0.0, true, LAYER_SOLID)
		R33Kit.add_floor_prop_box(bld, _mats, 1, s_tag + "_ArchLintel", Vector3(sx, 4.40 + 2.52, -5.86), Vector3(2.60, 0.36, 0.24), "timber_beam_dark", 2.0, Color.WHITE, 0.0, true, LAYER_SOLID)

		R33Kit.add_floor_rug(bld, _mats, 1, s_tag + "_Rug", Vector3(sx, 4.40, -7.15), Vector2(4.40, 2.20), 0.0, q_col * 0.86)
		_add_canopy_bed(bld, 1, s_tag + "_CanopyBed", Vector3(sx - 1.75, 0.0, -7.25), 0.0, q_col)
		_bld_record_audit(bld, 1, s_tag.to_lower() + "_bed", "furniture", Vector3(sx - 1.75, 0.0, -7.25), Vector3(1.48, 2.30, 2.04))

		R33Kit.add_floor_prop_box(bld, _mats, 1, s_tag + "_Nightstand", Vector3(sx - 0.45, 4.40 + 0.28, -7.95), Vector3(0.56, 0.56, 0.56), "wood_oak_furniture", 1.5, Color.WHITE, 0.0, true, LAYER_SOLID)
		R27Props3D.add_3d_lantern(R33Kit._get_floor_parent(bld, 1), _mats, s_tag + "_Lamp", Vector3(sx - 0.45, 4.40 + 0.56, -7.95), 0.30, 0.38, 1.55, false)
		R33Kit.add_oak_table_set(bld, _mats, 1, s_tag + "_Desk", Vector3(sx + 1.85, 4.40, -7.40), Vector2(1.45, 0.80), 0.0, false, false)
		_add_chair(bld, 1, s_tag + "_DeskChair", Vector3(sx + 1.85, 0.0, -6.65), 180.0, Color(0.76, 0.28, 0.24))
		R33Kit.add_floor_prop_box(bld, _mats, 1, s_tag + "_Chest", Vector3(sx + 2.95, 4.40 + 0.28, -7.65), Vector3(0.84, 0.56, 0.52), "wood_oak_furniture", 1.4, Color(0.86, 0.72, 0.56), 0.0, true, LAYER_SOLID)
		R33Kit.add_floor_prop_box(bld, _mats, 1, s_tag + "_ChestStrap", Vector3(sx + 2.95, 4.40 + 0.32, -7.65), Vector3(0.14, 0.58, 0.58), "curb_stone", 0.8, Color(0.30, 0.32, 0.36), 0.0, true, LAYER_SOLID)
		R33Kit.add_pennant_banner(bld, _mats, "north", s_tag + "_Banner", Vector3(sx - 2.35, 4.40 + 1.45, -8.55), 0.72, 1.40, 0.0, b_sty)
		_add_bld_light(bld, 1, s_tag + "_WarmLight", Vector3(sx, 2.30, -7.10), Color("#FFE0A4"), 1.65, 11.0, 0.04, 3.5)

	R33Kit.add_floor_rug(bld, _mats, 1, "Lounge2F_RugSW", Vector3(-6.20, 4.40, 5.60), Vector2(5.40, 3.20), 0.0, Color(0.76, 0.24, 0.20))
	R33Kit.add_oak_table_set(bld, _mats, 1, "Lounge2F_TeaTable", Vector3(-6.20, 4.40, 5.60), Vector2(1.60, 0.92), 0.0, false, true)
	_add_chair(bld, 1, "Lounge2F_ChairL", Vector3(-7.45, 0.0, 5.60), 90.0, Color(0.78, 0.28, 0.24))
	_add_chair(bld, 1, "Lounge2F_ChairR", Vector3(-4.95, 0.0, 5.60), -90.0, Color(0.78, 0.28, 0.24))
	_add_potted_plant(bld, 1, "Lounge2F_PlantSW", Vector3(-10.80, 0.0, 7.60), 0.88, 25.0)
	_add_potted_plant(bld, 1, "Lounge2F_PlantSE", Vector3(10.80, 0.0, 7.60), 0.88, -25.0)

	R33Kit.add_floor_wall_sconce(bld, _mats, 1, "south", "Tavern2FSconce_SL", Vector3(-4.80, 4.40 + 2.35, 8.60), 180.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 1, "south", "Tavern2FSconce_SR", Vector3( 4.80, 4.40 + 2.35, 8.60), 180.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 1, "west",  "Tavern2FSconce_W",  Vector3(-11.60, 4.40 + 2.35, 2.60), 90.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 1, "east",  "Tavern2FSconce_E",  Vector3(11.60, 4.40 + 2.35, 2.20), -90.0)

	_add_bld_npc(bld, 1, "tavern_inn_guest", "villager_f", "旅馆贵客 艾琳", Vector3(-4.95, 0.0, 4.20), 160.0, "房客", "", "", "", [
		"二楼走廊的雕花木栏正好俯瞰一楼壁炉与大厅，三间大床客房宽敞又隔音呢。",
		"推开南侧二楼门就是连向山崖阶梯栈桥的前廊，直接能散步去领主庄园赏景！",
	])
	_add_bld_interact(bld, 1, "tavern_2f_bed_inspect", "tavern", "二楼观景客房大床", "[E] 察看天鹅绒篷顶客房", Vector3(-1.40, 0.0, -5.60), "松软鹅绒被叠得整整齐齐，床头铜灯透出暖光，楼下大酒馆的琴声轻轻传上回廊。")


# ---------------------------------------------------------------------------
# 2. hawk_smithy — 霍克武器与防具工坊 (1F / 2F, 20 x 16m)
# ---------------------------------------------------------------------------
func _build_hawk_smithy(cmap: Dictionary) -> void:
	var windows: Array[Dictionary] = [
		{"wall": "south", "offset": -5.8, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "south", "offset":  5.8, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "north", "offset":  2.4, "y": 2.05, "w": 1.75, "h": 1.50},
		{"wall": "west",  "offset":  2.2, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "east",  "offset":  2.6, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "north", "offset": -5.8, "y": 6.25, "w": 1.75, "h": 1.50},
		{"wall": "north", "offset":  0.0, "y": 6.25, "w": 1.75, "h": 1.50},
		{"wall": "north", "offset":  5.8, "y": 6.25, "w": 1.75, "h": 1.50},
		{"wall": "south", "offset": -5.8, "y": 6.25, "w": 1.75, "h": 1.50},
		{"wall": "south", "offset":  0.0, "y": 6.25, "w": 1.75, "h": 1.50},
		{"wall": "south", "offset":  5.8, "y": 6.25, "w": 1.75, "h": 1.50},
		# 2F West & East kept on South half (+3.8) so West/East 2F doors (-5.6 / -4.4) stay wide open
		{"wall": "west",  "offset":  3.8, "y": 6.25, "w": 1.75, "h": 1.50},
		{"wall": "east",  "offset":  3.8, "y": 6.25, "w": 1.75, "h": 1.50},
	]
	var bld: Dictionary = _build_bld(cmap, "hawk_smithy", {
		"id": "hawk_smithy",
		"name_zh": "霍克武器与防具工坊",
		"center": Vector3(-74.0, 9.0, -25.0),
		"face_target_xz": Vector2(0.0, 0.0),
		"size": Vector3(20.0, 8.8, 16.0),
		"plinth_y": 0.20,
		"floors": [
			{"idx": 0, "code": "1F", "label_zh": "1F 重型锻造车间", "y_local": 0.0, "ceil_h": 4.4},
			{"idx": 1, "code": "2F", "label_zh": "2F 骑士兵甲陈列厅", "y_local": 4.4, "ceil_h": 4.4},
		],
		"has_basement_cutout": false,
		"has_rooftop_garden": false,
		"wall_tex": "stone_foundation",
		"lower_wall_tex": "stone_foundation",
		"facade_style": "smithy",
		"ext_stair_side": "west",
		"plinth_tex": "stone_foundation",
		"roof_tex": "roof_slate_blue",
		"floor_tex": "plaza_flagstone",
		"floor_2f_tex": "wood_planks_oak",
		"roof_rafter_tex": "timber_beam_dark",
		"door_style": "smithy",
		"door_width": 2.8,
		"door_height": 3.0,
		"door_x": 0.0,
		"door_2f": [
			{"side": "west", "offset": -5.60, "width": 2.00, "height": 2.55, "y": 4.4, "style": "smithy", "swing_sign": 1.0},
			{"side": "east", "offset": -4.40, "width": 2.00, "height": 2.55, "y": 4.4, "style": "smithy", "swing_sign": 1.0},
		],
		"sign_kind": "smithy",
		"has_chimney": true,
		"chimney_local_xz": Vector2(-5.5, -5.2),
		"has_dormers": true,
		"windows": windows,
		"stair_openings": [
			{"floor_idx": 1, "rect_xz": Rect2(-0.85, -6.25, 8.30, 2.90)},
		],
	})

	R33Kit.add_interior_staircase(bld, _mats, "SmithyIronOakStair", 0, 1, Vector3(7.20, 0.0, -4.80), Vector3(-0.60, 4.40, -4.80), 2.40, 15, "wood_oak_furniture", "timber_beam_dark")
	R33Kit.add_ceiling_chandelier(bld, _mats, "SmithyChandelierW", Vector3(-4.80, 8.60, 0.80), 1.65, 1.25, 2.3, 15.0)
	R33Kit.add_ceiling_chandelier(bld, _mats, "SmithyChandelierE", Vector3( 4.60, 8.60, 0.80), 1.65, 1.25, 2.3, 15.0)

	# West 2F Balcony + West Iron-Oak Exterior Staircase + East 2F Parkour Threshold Deck
	R33Kit.add_2f_balcony_and_door(bld, _mats, "west", 4.4, -5.60, 3.20, 2.40, "smithy", [{"edge": "right", "s0": -1.2, "s1": 1.2}])
	R33Kit.add_exterior_staircase(bld, _mats, "SmithyWestExtStair", Vector3(-11.45, -0.20, 2.20), Vector3(-11.45, 4.37, -3.94), 1.90, 14, "wood_oak_furniture", "timber_beam_dark", 0)
	R33Kit.seal_wall_stair_crevice(bld, _mats, "SmithyWestCreviceSeal_Lo", Vector3(-10.165, 0.4025, 0.96), Vector3(0.27, 1.095, 2.32), "stone_foundation", 0)
	R33Kit.seal_wall_stair_crevice(bld, _mats, "SmithyWestCreviceSeal_Hi", Vector3(-10.165, 1.1275, -2.05), Vector3(0.27, 2.545, 3.62), "stone_foundation", 0)
	var smithy_east_thresh: Node3D = _add_exterior_rect_deck(
		bld, "SmithyEastParkourThreshold",
		Rect2(10.03, -5.60, 0.34, 2.40), 4.28, 0.18,
		"harbor_wood_pier", 1.8, Color(0.98, 0.94, 0.88), [], 1
	)
	if smithy_east_thresh != null:
		_add_exterior_knee_brace(smithy_east_thresh, bld, "SmithyEastThreshBrace_N", Vector3(10.04, 3.60, -5.30), Vector3(10.32, 4.10, -5.30), 0.16)
		_add_exterior_knee_brace(smithy_east_thresh, bld, "SmithyEastThreshBrace_S", Vector3(10.04, 3.60, -3.50), Vector3(10.32, 4.10, -3.50), 0.16)
	R33Kit.apply_building_facade_craft(bld, _mats, str(bld.get("facade_style", "smithy")))

	# -----------------------------------------------------------------------
	# Floor 1F: 重型锻造车间 (y = 0.0m)
	# -----------------------------------------------------------------------
	var fg_1f: Node3D = R33Kit._get_floor_parent(bld, 0)
	var forge_omni: OmniLight3D = R33Kit.add_hearth_fireplace(bld, _mats, 0, "HawkForgeHearth", Vector3(-6.40, 0.0, -6.20), 0.0, 1.24, 4.08)
	if forge_omni != null:
		forge_omni.light_color = Color("#FF7D2A")
		forge_omni.omni_range = 14.0
	var f_flame: Node3D = fg_1f.get_node_or_null("HawkForgeHearth/HearthFire3D/FlamePlumes3D") as Node3D
	if f_flame != null:
		_flame_plumes.append({"node": f_flame, "phase": 0.9})
	_bld_record_audit(bld, 0, "smithy_forge_hearth", "furniture", Vector3(-6.40, 0.0, -6.20), Vector3(2.70, 3.60, 1.95))

	R33Kit.add_floor_prop_box(bld, _mats, 0, "ForgeBellowsFrame", Vector3(-8.55, 0.38, -4.90), Vector3(0.84, 0.76, 1.08), "timber_beam_dark", 1.8, Color.WHITE, 22.0, true, LAYER_SOLID)
	var bellows_top: MeshInstance3D = R33Kit.add_floor_prop_box(bld, _mats, 0, "ForgeBellowsBag", Vector3(-8.52, 0.90, -4.90), Vector3(0.68, 0.22, 0.92), "tavern_wood_wainscot", 1.5, Color(0.84, 0.56, 0.36), 22.0, true, LAYER_SOLID)
	_bellows_boards.append({"node": bellows_top, "base_y": 0.90, "phase": 0.0})

	# Heavy Steel Anvil on Oak Stump with smooth CylinderShape3D collider
	R33Kit.add_floor_prop_box(bld, _mats, 0, "AnvilA_Stump", Vector3(-5.20, 0.28, -2.50), Vector3(0.68, 0.56, 0.68), "timber_beam_dark", 1.6, Color.WHITE, 14.0, false)
	R33Kit.add_floor_prop_box(bld, _mats, 0, "AnvilA_Body", Vector3(-5.20, 0.76, -2.50), Vector3(0.90, 0.40, 0.48), "curb_stone", 1.4, Color(0.32, 0.35, 0.40), 14.0, false)
	R33Kit.add_floor_prop_box(bld, _mats, 0, "AnvilA_Horn", Vector3(-4.62, 0.81, -2.64), Vector3(0.28, 0.18, 0.24), "curb_stone", 1.2, Color(0.38, 0.42, 0.48), 14.0, false)
	R33Kit.add_cyl_furniture_col(bld, "AnvilA_CylCol", Vector3(-5.20, 0.50, -2.50), 0.50, 1.02, LAYER_SOLID)
	_bld_record_audit(bld, 0, "smithy_anvil_a", "furniture", Vector3(-5.20, 0.0, -2.50), Vector3(0.90, 0.96, 0.68))

	R33Kit.add_floor_prop_box(bld, _mats, 0, "QuenchTrough_Body", Vector3(-7.80, 0.42, -2.30), Vector3(1.36, 0.84, 0.78), "wood_oak_furniture", 1.6, Color(0.82, 0.72, 0.60), 8.0, true, LAYER_SOLID)
	R33Kit.add_floor_prop_box(bld, _mats, 0, "QuenchTrough_Water", Vector3(-7.80, 0.86, -2.30), Vector3(1.22, 0.04, 0.64), "water_stone_moss", 1.0, Color(0.28, 0.68, 0.74), 8.0, true, LAYER_SOLID)
	R33Kit.add_barrel_cluster(bld, _mats, 0, "SmithyQuenchBarrel", Vector3(-8.20, 0.0, -0.50), 2, 14.0)

	R33Kit.add_crate_stack(bld, _mats, 0, "SmithyCoalCrates", Vector3(-8.20, 0.0, 5.20), 16.0, "timber_beam_dark", Color(0.42, 0.40, 0.42))
	R33Kit.add_floor_prop_box(bld, _mats, 0, "SmithyIngotPallet", Vector3(-8.20, 0.14, 2.20), Vector3(1.04, 0.28, 1.04), "wood_oak_furniture", 1.5, Color.WHITE, 0.0, true, LAYER_SOLID)
	for ii: int in range(3):
		R33Kit.add_floor_prop_box(bld, _mats, 0, "IronIngotLo_%d" % ii, Vector3(-8.20, 0.37, 1.92 + float(ii) * 0.28), Vector3(0.76, 0.18, 0.18), "curb_stone", 0.8, Color(0.45, 0.50, 0.58), 0.0, true, LAYER_SOLID)
	for ij: int in range(2):
		R33Kit.add_floor_prop_box(bld, _mats, 0, "IronIngotHi_%d" % ij, Vector3(-8.20, 0.55, 2.06 + float(ij) * 0.28), Vector3(0.72, 0.18, 0.18), "curb_stone", 0.8, Color(0.52, 0.58, 0.66), 6.0, true, LAYER_SOLID)

	R33Kit.add_counter(bld, _mats, 0, "SmithySalesCounter", Vector3(4.80, 0.0, 2.80), 3.60, 0.86, 1.02, 90.0, "wood_oak_furniture")
	R33Kit.add_floor_prop_box(bld, _mats, 0, "SmithyCounterSword", Vector3(4.80, 1.06, 2.35), Vector3(0.14, 0.08, 0.76), "curb_stone", 0.6, Color(0.95, 0.98, 1.04), 18.0, true, LAYER_SOLID)
	R27Props3D.add_3d_lantern(fg_1f, _mats, "SmithyCounterLamp", Vector3(4.80, 1.02, 3.65), 0.32, 0.42, 1.50, false)
	_bld_record_audit(bld, 0, "smithy_sales_counter", "furniture", Vector3(4.80, 0.0, 2.80), Vector3(1.00, 1.02, 3.74))

	_add_weapon_display_rack(bld, 0, "Smithy1FRackE", Vector3(8.80, 0.0, 0.0), 2.80, 0.0)
	_add_armor_pedestal(bld, 0, "Smithy1FArmorSE", Vector3(8.50, 0.0, 5.80), -35.0, Color(0.84, 0.88, 0.96))

	R33Kit.add_floor_wall_sconce(bld, _mats, 0, "south", "Smithy1FSconce_SL", Vector3(-3.40, 2.55, 7.60), 180.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 0, "south", "Smithy1FSconce_SR", Vector3( 3.40, 2.55, 7.60), 180.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 0, "west",  "Smithy1FSconce_W",  Vector3(-9.60, 2.55, -1.20), 90.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 0, "east",  "Smithy1FSconce_E",  Vector3( 9.60, 2.55, -1.20), -90.0)

	_add_bld_npc(bld, 0, "hawk", "hawk", "铁匠 霍克", Vector3(6.40, 0.0, 2.80), -90.0, "武器店老板", "weapon_shop", "hawk_forge", "hawk_forge_talk")
	_add_bld_npc(bld, 0, "smithy_apprentice", "guard_rain", "锻造见习骑士 卡尔", Vector3(-4.20, 0.0, 1.00), 155.0, "见习骑士", "", "", "", [
		"风箱鼓起高炉烈焰，主铁砧上刚淬火的骑士长剑与风钢甲正泛着寒光呢！",
		"顺着北侧铁木楼梯上二楼，还有四具传世骑士甲胄和晨风神兵设计蓝图供您检阅！",
	])
	_add_bld_shop(bld, 0, "hawk_forge", "霍克风钢锻造工坊", "霍克武器与防具工坊", "weapon_shop", "weapon", "hawk", Vector3(3.20, 0.0, 2.80), 90.0, "[E] 霍克武器与防具工坊 · 锻造装备")

	# -----------------------------------------------------------------------
	# Floor 2F: 骑士兵甲陈列厅与蓝图室 (y = +4.4m)
	# -----------------------------------------------------------------------
	_add_balustrade_run(bld, 1, "Smithy2FRail_N", Vector3(-0.85, 0.0, -6.30), Vector3(7.50, 0.0, -6.30), 1.00)
	_add_balustrade_run(bld, 1, "Smithy2FRail_S", Vector3(-0.85, 0.0, -3.30), Vector3(7.50, 0.0, -3.30), 1.00)
	_add_balustrade_run(bld, 1, "Smithy2FRail_E", Vector3( 7.50, 0.0, -6.30), Vector3(7.50, 0.0, -3.30), 1.00)

	R33Kit.add_floor_rug(bld, _mats, 1, "ArmoryCarpetMain", Vector3(0.40, 4.40, 2.80), Vector2(9.40, 3.80), 0.0, Color(0.80, 0.22, 0.20))
	R33Kit.add_floor_rug(bld, _mats, 1, "ArmoryCarpetWest", Vector3(-6.40, 4.40, 0.60), Vector2(4.00, 9.20), 0.0, Color(0.80, 0.22, 0.20))

	# 4 Knight Armor Pedestals: smooth CylinderShape3D (radius=0.46) shifted to x=-7.25 for >= 1.97m West passage clearance
	_add_armor_pedestal(bld, 1, "Armory2FPedestal_1", Vector3(-7.25, 0.0, -1.60),  90.0, Color(0.84, 0.90, 0.98))
	_add_armor_pedestal(bld, 1, "Armory2FPedestal_2", Vector3(-7.25, 0.0,  1.40),  90.0, Color(0.94, 0.88, 0.72))
	_add_armor_pedestal(bld, 1, "Armory2FPedestal_3", Vector3(-7.25, 0.0,  5.60),  55.0, Color(0.84, 0.90, 0.98))
	_add_armor_pedestal(bld, 1, "Armory2FPedestal_4", Vector3( 7.60, 0.0,  5.60), -55.0, Color(0.96, 0.90, 0.68))

	R33Kit.add_weapon_shield_trophy(bld, _mats, "north", "Armory2FShield_NL", Vector3(-2.90, 4.40 + 2.05, -7.53), 1.05, 1.22, 0.0)
	R33Kit.add_weapon_shield_trophy(bld, _mats, "north", "Armory2FShield_NR", Vector3( 2.90, 4.40 + 2.05, -7.53), 1.05, 1.22, 0.0)
	R33Kit.add_weapon_shield_trophy(bld, _mats, "west",  "Armory2FShield_WC", Vector3(-9.53, 4.40 + 2.05,  0.00), 1.05, 1.22, 90.0)
	R33Kit.add_pennant_banner(bld, _mats, "south", "Armory2FBanner_SL", Vector3(-2.90, 4.40 + 1.85, 7.55), 0.82, 1.65, 180.0, "crimson_gold")
	R33Kit.add_pennant_banner(bld, _mats, "south", "Armory2FBanner_SR", Vector3( 2.90, 4.40 + 1.85, 7.55), 0.82, 1.65, 180.0, "crimson_gold")

	R33Kit.add_oak_table_set(bld, _mats, 1, "DraftingTable2F", Vector3(4.40, 4.40, 1.20), Vector2(2.30, 1.15), 0.0, false, false)
	R33Kit.add_floor_prop_box(bld, _mats, 1, "BlueprintParchment", Vector3(4.20, 4.40 + 0.82, 1.20), Vector3(1.16, 0.04, 0.78), "bounty_board_parchment", 1.2, Color(0.96, 0.98, 1.04), -6.0, true, LAYER_SOLID)
	R33Kit.add_floor_prop_box(bld, _mats, 1, "BlueprintSwordSketch", Vector3(4.20, 4.40 + 0.855, 1.20), Vector3(0.68, 0.03, 0.12), "roof_slate_blue", 0.6, Color(0.32, 0.62, 0.92), 18.0, true, LAYER_SOLID)
	R33Kit.add_floor_prop_box(bld, _mats, 1, "BlueprintCalipers", Vector3(4.95, 4.40 + 0.84, 1.05), Vector3(0.24, 0.06, 0.16), "wood_oak_furniture", 0.5, Color(1.22, 0.98, 0.46), 32.0, false)
	R27Props3D.add_3d_lantern(R33Kit._get_floor_parent(bld, 1), _mats, "DraftingLamp2F", Vector3(5.25, 4.40 + 0.80, 1.50), 0.30, 0.38, 1.55, false)
	_add_chair(bld, 1, "DraftingStool2F", Vector3(4.40, 0.0, 2.15), 180.0, Color(0.76, 0.28, 0.24))
	_bld_record_audit(bld, 1, "smithy_2f_drafting_table", "furniture", Vector3(4.40, 0.0, 1.20), Vector3(2.30, 0.88, 1.15))

	_add_weapon_display_rack(bld, 1, "Armory2FRackE", Vector3(8.80, 0.0, 0.0), 3.20, 0.0)
	_add_weapon_display_rack(bld, 1, "Armory2FRackNW", Vector3(-3.20, 0.0, -6.90), 2.40, -90.0)

	R33Kit.add_floor_wall_sconce(bld, _mats, 1, "south", "Smithy2FSconce_SL", Vector3(-2.90, 4.40 + 2.35, 7.60), 180.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 1, "south", "Smithy2FSconce_SR", Vector3( 2.90, 4.40 + 2.35, 7.60), 180.0)

	_add_bld_npc(bld, 1, "smithy_armorer", "patron_b", "王都甲胄匠师 格伦", Vector3(2.50, 0.0, 2.35), 45.0, "兵甲匠师", "", "", "", [
		"长红毯两侧陈列着四具风铃骑士团制式板甲，桌上铺着全新的风铃圣剑锻造蓝图呢！",
		"东侧跳台外廊正对后巷木箱攀爬线，西侧铁木外梯则可直下工坊庭院。",
	])
	_add_bld_interact(bld, 1, "smithy_2f_blueprints", "tavern", "风铃长剑锻造蓝图桌", "[E] 察看风铃长剑锻造蓝图", Vector3(2.80, 0.0, 1.20), "蓝图上细致绘着风钢剑脊的淬火纹路与黄铜护手配重比例，旁侧还放着精密游标卡尺。")


# ---------------------------------------------------------------------------
# 3. alchemy_atelier — 星露道具与炼金杂货馆 (1F / 2F / Walkable Rooftop Herb Garden)
# ---------------------------------------------------------------------------
func _build_alchemy_atelier(cmap: Dictionary) -> void:
	var windows: Array[Dictionary] = [
		{"wall": "south", "offset": -5.6, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "south", "offset":  5.6, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "north", "offset": -5.8, "y": 2.05, "w": 1.75, "h": 1.50},
		{"wall": "west",  "offset":  2.4, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "east",  "offset":  0.0, "y": 2.05, "w": 1.80, "h": 1.55},
		{"wall": "north", "offset": -5.8, "y": 6.30, "w": 1.80, "h": 1.65},
		{"wall": "north", "offset":  0.0, "y": 6.30, "w": 1.80, "h": 1.65},
		{"wall": "north", "offset":  5.8, "y": 6.30, "w": 1.80, "h": 1.65},
		{"wall": "south", "offset": -5.8, "y": 6.30, "w": 1.80, "h": 1.65},
		{"wall": "south", "offset":  0.0, "y": 6.30, "w": 1.80, "h": 1.65},
		{"wall": "south", "offset":  5.8, "y": 6.30, "w": 1.80, "h": 1.65},
		{"wall": "west",  "offset": -3.8, "y": 6.30, "w": 1.80, "h": 1.65},
		{"wall": "west",  "offset":  3.8, "y": 6.30, "w": 1.80, "h": 1.65},
		# 2F East windows placed cleanly away from East 2F balcony door at offset=+1.60
		{"wall": "east",  "offset": -3.8, "y": 6.30, "w": 1.85, "h": 1.70},
		{"wall": "east",  "offset":  5.0, "y": 6.30, "w": 1.85, "h": 1.70},
	]
	var bld: Dictionary = _build_bld(cmap, "alchemy_atelier", {
		"id": "alchemy_atelier",
		"name_zh": "星露道具与炼金杂货馆",
		"center": Vector3(76.0, 9.0, 20.0),
		"face_target_xz": Vector2(0.0, 0.0),
		"size": Vector3(20.0, 8.8, 16.0),
		"plinth_y": 0.20,
		"floors": [
			{"idx": 0, "code": "1F", "label_zh": "1F 旅人杂货药水铺", "y_local": 0.0, "ceil_h": 4.4},
			{"idx": 1, "code": "2F", "label_zh": "2F 蒸馏实验室与温房", "y_local": 4.4, "ceil_h": 4.4},
		],
		"has_basement_cutout": false,
		"has_rooftop_garden": true,
		"rooftop_label_zh": "星露草药空中药园",
		"auto_rooftop_deck": true,
		"rooftop_openings": [
			{"side": "south", "center": 0.0, "width": 3.80},
			{"side": "east",  "center": -6.80, "width": 2.40},
		],
		"wall_tex": "plaster_sage_trim",
		"lower_wall_tex": "curb_stone",
		"facade_style": "alchemy",
		"ext_stair_side": "east",
		"plinth_tex": "stone_foundation",
		"roof_tex": "roof_slate_blue",
		"floor_tex": "wood_planks_oak",
		"floor_2f_tex": "wood_planks_oak",
		"roof_rafter_tex": "timber_beam_dark",
		"door_style": "cottage",
		"door_width": 2.6,
		"door_height": 2.8,
		"door_x": 0.0,
		"door_2f": [
			{"side": "east", "offset": 1.60, "width": 2.00, "height": 2.55, "y": 4.4, "style": "cottage", "swing_sign": 1.0},
		],
		"sign_kind": "alchemy",
		"has_chimney": true,
		"chimney_local_xz": Vector2(5.2, -5.2),
		"has_dormers": false,
		"windows": windows,
		"stair_openings": [
			{"floor_idx": 1, "rect_xz": Rect2(-0.85, -6.25, 8.30, 2.90)},
		],
	})

	R33Kit.add_interior_staircase(bld, _mats, "AtelierOakStair", 0, 1, Vector3(7.20, 0.0, -4.80), Vector3(-0.60, 4.40, -4.80), 2.40, 15, "wood_oak_furniture", "timber_beam_dark")
	R33Kit.add_ceiling_chandelier(bld, _mats, "AtelierChandelierW", Vector3(-4.80, 8.60, 0.80), 1.55, 1.25, 2.3, 15.0)
	R33Kit.add_ceiling_chandelier(bld, _mats, "AtelierChandelierE", Vector3( 4.80, 8.60, 0.80), 1.55, 1.25, 2.3, 15.0)

	# Exterior 2-Flight East Staircase (Ground -> 2F Balcony -> Rooftop Herb Garden)
	R33Kit.add_2f_balcony_and_door(bld, _mats, "east", 4.4, -1.60, 3.60, 2.40, "cottage", [
		{"edge": "left",  "s0": -1.2, "s1": 1.2},
		{"edge": "right", "s0": -1.2, "s1": 1.2},
	])
	_notch_rooftop_bridge_mouth(bld, Rect2(-2.05, 7.20, 4.10, 1.08), 8.26)
	R33Kit.add_exterior_staircase(bld, _mats, "AtelierExtStair_1F2F", Vector3(11.48, -0.20, 9.40), Vector3(11.48, 4.37, 3.46), 1.90, 14, "stone_foundation", "timber_beam_dark", 0)
	R33Kit.seal_wall_stair_crevice(bld, _mats, "AtelierEastCreviceSeal_Lo", Vector3(10.18, 0.50, 6.65), Vector3(0.30, 1.80, 1.70), "curb_stone", 0)
	R33Kit.seal_wall_stair_crevice(bld, _mats, "AtelierEastCreviceSeal_Hi", Vector3(10.18, 1.225, 4.65), Vector3(0.30, 3.25, 2.22), "curb_stone", 0)
	R33Kit.add_exterior_staircase(bld, _mats, "AtelierExtStair_2FRoof", Vector3(11.55, 4.40, -0.20), Vector3(11.55, 8.77, -5.54), 1.90, 14, "wood_oak_furniture", "timber_beam_dark", 1)
	var al_roof_deck: Node3D = _add_exterior_rect_deck(
		bld, "AtelierRooftopLanding",
		Rect2(10.26, -8.00, 2.50, 2.40), 8.80, 0.18,
		"harbor_wood_pier", 2.2, Color(0.98, 0.94, 0.88), ["north", "east"], 2
	)
	if al_roof_deck != null:
		_add_exterior_knee_brace(al_roof_deck, bld, "AtelierRoofLandingBrace_N", Vector3(10.04, 7.10, -7.65), Vector3(11.85, 8.62, -7.65), 0.20)
		_add_exterior_knee_brace(al_roof_deck, bld, "AtelierRoofLandingBrace_S", Vector3(10.04, 7.10, -5.95), Vector3(11.85, 8.62, -5.95), 0.20)
	R33Kit.apply_building_facade_craft(bld, _mats, str(bld.get("facade_style", "alchemy")))

	# -----------------------------------------------------------------------
	# Floor 1F: 旅人杂货药水铺 (y = 0.0m)
	# -----------------------------------------------------------------------
	var fg_1f: Node3D = R33Kit._get_floor_parent(bld, 0)
	R33Kit.add_floor_rug(bld, _mats, 0, "Atelier1FRugL", Vector3(-4.80, 0.0, 1.20), Vector2(4.60, 5.40), 0.0, Color(0.22, 0.44, 0.62))
	R33Kit.add_floor_rug(bld, _mats, 0, "Atelier1FRugR", Vector3( 4.80, 0.0, 1.80), Vector2(4.40, 5.00), 0.0, Color(0.86, 0.44, 0.24))

	R33Kit.add_counter(bld, _mats, 0, "AlchemyItemCounter", Vector3(-3.80, 0.0, 1.40), 3.60, 0.86, 1.00, 90.0, "wood_oak_furniture")
	R33Kit.add_floor_prop_box(bld, _mats, 0, "AlchemyMortarBowl", Vector3(-3.80, 1.08, 0.60), Vector3(0.28, 0.16, 0.28), "curb_stone", 0.6, Color(0.88, 0.88, 0.86), 0.0, false)
	R33Kit.add_floor_prop_box(bld, _mats, 0, "AlchemyPestle", Vector3(-3.76, 1.20, 0.64), Vector3(0.07, 0.20, 0.07), "wood_oak_furniture", 0.5, Color.WHITE, 24.0, false)
	R33Kit.add_floor_prop_box(bld, _mats, 0, "AlchemyCounterFlaskA", Vector3(-3.80, 1.15, 1.55), Vector3(0.20, 0.30, 0.20), "plaster_sage_trim", 0.6, Color(0.42, 1.08, 0.76), 15.0, false, LAYER_SOLID, 0.85)
	R33Kit.add_floor_prop_box(bld, _mats, 0, "AlchemyCounterFlaskB", Vector3(-3.80, 1.13, 2.15), Vector3(0.18, 0.26, 0.18), "plaster_warm_ochre", 0.6, Color(1.18, 0.92, 0.36), -12.0, false, LAYER_SOLID, 0.75)
	R27Props3D.add_3d_lantern(fg_1f, _mats, "AlchemyCounterLamp", Vector3(-3.80, 1.00, 2.85), 0.30, 0.38, 1.50, false)
	_bld_record_audit(bld, 0, "alchemy_1f_item_counter", "furniture", Vector3(-3.80, 0.0, 1.40), Vector3(1.00, 1.00, 3.74))

	R33Kit.add_counter(bld, _mats, 0, "AtelierCurioCounter", Vector3(4.40, 0.0, 2.20), 3.20, 0.86, 0.98, -90.0, "wood_oak_furniture")
	R33Kit.add_floor_prop_box(bld, _mats, 0, "CurioDisplayBellA", Vector3(4.40, 1.13, 1.50), Vector3(0.24, 0.30, 0.24), "wood_oak_furniture", 0.7, Color(1.22, 0.96, 0.44), 12.0, false)
	R33Kit.add_floor_prop_box(bld, _mats, 0, "CurioDisplayCharmB", Vector3(4.40, 1.12, 2.25), Vector3(0.28, 0.26, 0.28), "tapestry_windbell", 0.8, Color(0.56, 1.08, 0.92), -14.0, false)
	R27Props3D.add_3d_lantern(fg_1f, _mats, "CurioCounterLamp", Vector3(4.40, 0.98, 3.25), 0.30, 0.38, 1.45, false)
	_bld_record_audit(bld, 0, "alchemy_1f_curio_counter", "furniture", Vector3(4.40, 0.0, 2.20), Vector3(1.00, 0.98, 3.34))

	_add_bottle_cabinet(bld, 0, "Alchemy1FBottleCabW", Vector3(-8.95, 0.0, -2.80), 4.00, 2.95, 180.0, "alchemy")
	R33Kit.add_bookshelf(bld, _mats, 0, "Alchemy1FShelfN", Vector3(-2.40, 0.0, -7.25), 2.80, 2.60, 0.0)
	R33Kit.add_bookshelf(bld, _mats, 0, "Alchemy1FShelfW", Vector3(-8.95, 0.0, 5.20), 2.20, 2.50, 90.0)
	R33Kit.add_crate_stack(bld, _mats, 0, "Alchemy1FHerbCratesW", Vector3(-7.40, 0.0, 6.00), 14.0, "wood_oak_furniture", Color(0.84, 0.92, 0.80))
	R33Kit.add_crate_stack(bld, _mats, 0, "Alchemy1FPackCratesE", Vector3(8.00, 0.0, 5.80), -18.0, "wood_oak_furniture", Color(0.92, 0.84, 0.72))
	_add_potted_plant(bld, 0, "Alchemy1FPlant_SE", Vector3(8.60, 0.0, -0.60), 0.84, -35.0)
	_add_potted_plant(bld, 0, "Alchemy1FPlant_SW", Vector3(-8.40, 0.0, -6.40), 0.84, 25.0)

	R33Kit.add_floor_wall_sconce(bld, _mats, 0, "south", "Alchemy1FSconce_SL", Vector3(-3.30, 2.55, 7.60), 180.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 0, "south", "Alchemy1FSconce_SR", Vector3( 3.30, 2.55, 7.60), 180.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 0, "east",  "Alchemy1FSconce_E",  Vector3( 9.60, 2.55, -1.20), -90.0)

	_add_bld_npc(bld, 0, "atelier_shopkeeper", "villager_f", "药水店主 芙琳", Vector3(-5.30, 0.0, 1.40), 90.0, "道具店老板", "item_shop", "item_alchemy", "alchemy_talk", [
		"欢迎来到星露道具与炼金杂货馆！一楼陈列着旅人常用的治疗草药、魔力以太与风铃护符。",
		"踏上东北橡木楼梯经过二楼温室阳台，再沿外梯直上楼顶，还能逛逛星露空中药园并过花桥直达总行会！",
	])
	_add_bld_npc(bld, 0, "bell_artisan", "merchant", "风铃匠 露娜", Vector3(5.80, 0.0, 2.20), -90.0, "风铃奇珍馆匠师", "item_shop", "windbell_craft_shop", "craft_talk", [
		"柜台上的风铃护符和旅途补给都是晨风镇工坊现制的，带上它们冒险准没错！",
	])
	_add_bld_shop(bld, 0, "item_alchemy", "星露旅人杂货药水铺", "星露道具与炼金杂货馆", "item_shop", "item", "atelier_shopkeeper", Vector3(-2.20, 0.0, 1.40), -90.0, "[E] 星露药水杂货铺 · 回复药水与旅人补给")
	_add_bld_shop(bld, 0, "windbell_craft_shop", "风铃奇珍工坊", "风铃奇珍馆 · 护符与手工艺品", "item_shop", "item", "bell_artisan", Vector3(2.80, 0.0, 2.20), 90.0, "[E] 风铃奇珍馆 · 护符与旅途杂货")

	# -----------------------------------------------------------------------
	# Floor 2F: 炼金蒸馏室与阳光草药温房 (y = +4.4m)
	# -----------------------------------------------------------------------
	_add_balustrade_run(bld, 1, "Atelier2FRail_N", Vector3(-0.85, 0.0, -6.30), Vector3(7.50, 0.0, -6.30), 1.00)
	_add_balustrade_run(bld, 1, "Atelier2FRail_S", Vector3(-0.85, 0.0, -3.30), Vector3(7.50, 0.0, -3.30), 1.00)
	_add_balustrade_run(bld, 1, "Atelier2FRail_E", Vector3( 7.50, 0.0, -6.30), Vector3(7.50, 0.0, -3.30), 1.00)

	R33Kit.add_floor_rug(bld, _mats, 1, "Atelier2FLabRug", Vector3(-5.60, 4.40, -1.60), Vector2(5.20, 6.00), 0.0, Color(0.22, 0.48, 0.56))
	R33Kit.add_floor_rug(bld, _mats, 1, "Atelier2FGreenRug", Vector3(5.40, 4.40, 2.20), Vector2(4.20, 6.80), 0.0, Color(0.36, 0.62, 0.34))

	R33Kit.add_counter(bld, _mats, 1, "Atelier2FDistillBench", Vector3(-5.80, 4.40, -3.60), 3.80, 0.96, 0.96, 0.0, "wood_oak_furniture")
	_bld_record_audit(bld, 1, "alchemy_2f_distill_bench", "furniture", Vector3(-5.80, 0.0, -3.60), Vector3(3.94, 0.96, 1.10))

	var brass_col: Color = Color(1.22, 0.98, 0.44)
	var copper_col: Color = Color(1.06, 0.64, 0.40)
	var tow_x: float = -7.00
	var tow_z: float = -3.60
	R33Kit.add_floor_prop_box(bld, _mats, 1, "Alembic2F_Base", Vector3(tow_x, 4.40 + 1.20, tow_z), Vector3(0.60, 0.48, 0.60), "wood_oak_furniture", 1.0, copper_col, 0.0, false)
	R33Kit.add_floor_prop_box(bld, _mats, 1, "Alembic2F_Col", Vector3(tow_x, 4.40 + 1.92, tow_z), Vector3(0.28, 0.96, 0.28), "wood_oak_furniture", 0.8, brass_col, 0.0, false)
	R33Kit.add_floor_prop_box(bld, _mats, 1, "Alembic2F_Bulb", Vector3(tow_x, 4.40 + 2.54, tow_z), Vector3(0.46, 0.36, 0.46), "plaster_sage_trim", 0.8, Color(0.42, 1.05, 0.78), 45.0, false, LAYER_SOLID, 0.65)
	R33Kit.add_floor_prop_box(bld, _mats, 1, "Alembic2F_Condenser", Vector3(tow_x + 0.50, 4.40 + 2.20, tow_z), Vector3(0.72, 0.14, 0.14), "wood_oak_furniture", 0.7, brass_col, 0.0, false)
	R33Kit.add_floor_prop_box(bld, _mats, 1, "Alembic2F_PipeDrop", Vector3(tow_x + 0.80, 4.40 + 1.60, tow_z), Vector3(0.12, 1.06, 0.12), "wood_oak_furniture", 0.6, copper_col, 0.0, false)
	R33Kit.add_cyl_furniture_col(bld, "Alembic2F_TowerCol", Vector3(tow_x, 4.40 + 1.85, tow_z), 0.48, 1.82, LAYER_SOLID)
	_add_col_box(bld, "Alembic2F_CondCol", Vector3(tow_x + 0.46, 4.40 + 1.68, tow_z), Vector3(1.06, 1.40, 0.44), 0.0, LAYER_SOLID)

	var fg_2f: Node3D = R33Kit._get_floor_parent(bld, 1)
	var crystal_specs: Array = [
		["CrystalFlask2F_Emerald", Vector3(-5.60, 4.40 + 1.24, -3.55), Color(0.36, 1.08, 0.74), "plaster_sage_trim", 0.0],
		["CrystalFlask2F_Gold",    Vector3(-4.90, 4.40 + 1.28, -3.65), Color(1.18, 0.92, 0.34), "plaster_warm_ochre", 1.6],
		["CrystalFlask2F_Teal",    Vector3(-4.20, 4.40 + 1.24, -3.52), Color(0.42, 0.95, 1.12), "rug_teal_cream", 3.1],
	]
	for cs_v: Variant in crystal_specs:
		var csa: Array = cs_v as Array
		var cname: String = str(csa[0])
		var cpos: Vector3 = csa[1] as Vector3
		var ccol: Color = csa[2] as Color
		var ctex: String = str(csa[3])
		var cph: float = float(csa[4])
		var cmi: MeshInstance3D = MeshInstance3D.new()
		cmi.name = cname
		cmi.mesh = _mats._build_uv_box_mesh(Vector3(0.20, 0.30, 0.20), 0.6, 0.6, _mats.get_world_mat(ctex, Vector2.ONE, ccol, false, false, 1.40, ccol))
		cmi.position = cpos
		cmi.rotation_degrees.y = cph * 30.0
		cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fg_2f.add_child(cmi)
		_mats.mark_no_batch(cmi)
		_floating_crystals.append({"node": cmi, "base_y": cpos.y, "phase": cph})

	_add_bld_light(bld, 1, "Atelier2FEmeraldGlow", Vector3(-5.80, 1.85, -3.20), Color("#4BF0B4"), 1.80, 10.5, 0.10, 3.2)

	_add_wall_hanging_herbs(bld, 1, "north", "Atelier2FHerbs_NL", Vector3(-2.90, 1.95, -7.52), 1.30, 0.80, 0.0)
	_add_wall_hanging_herbs(bld, 1, "north", "Atelier2FHerbs_NR", Vector3( 2.90, 1.95, -7.52), 1.30, 0.80, 0.0)
	_add_wall_hanging_herbs(bld, 1, "west",  "Atelier2FHerbs_W",  Vector3(-9.52, 1.95,  0.00), 1.40, 0.80, 90.0)

	R33Kit.add_floor_prop_box(bld, _mats, 1, "AlchemyLectern_Base", Vector3(-3.80, 4.40 + 0.56, 1.40), Vector3(0.74, 1.12, 0.64), "timber_beam_dark", 1.5, Color.WHITE, 0.0, true, LAYER_SOLID)
	R33Kit.add_floor_prop_box(bld, _mats, 1, "AlchemyLectern_Tome", Vector3(-3.80, 4.40 + 1.15, 1.40), Vector3(0.62, 0.06, 0.44), "bounty_board_parchment", 0.8, Color(1.06, 0.98, 0.86), 0.0, true, LAYER_SOLID)
	_bld_record_audit(bld, 1, "alchemy_2f_lectern", "furniture", Vector3(-3.80, 0.0, 1.40), Vector3(0.74, 1.18, 0.64))

	# Pull GreenhousePlanter X to 5.90 so East 2F balcony door (x=9.68, z=1.60) keeps >2.3m aisle!
	for gp_idx: int in range(2):
		var gz: float = 0.20 if gp_idx == 0 else 4.40
		var gx: float = 5.90
		var gname: String = "GreenhousePlanter_%d" % gp_idx
		R33Kit.add_floor_prop_box(bld, _mats, 1, gname + "_Box", Vector3(gx, 4.40 + 0.44, gz), Vector3(2.80, 0.88, 1.36), "wood_oak_furniture", 2.0, Color.WHITE, 0.0, true, LAYER_SOLID)
		R33Kit.add_floor_prop_box(bld, _mats, 1, gname + "_Soil", Vector3(gx, 4.40 + 0.91, gz), Vector3(2.56, 0.06, 1.12), "dirt_path_moss", 1.4, Color(0.56, 0.44, 0.34), 0.0, true, LAYER_SOLID)
		for sx: float in [-1.32, 1.32]:
			for sz: float in [-0.62, 0.62]:
				R33Kit.add_floor_prop_box(bld, _mats, 1, "%s_FramePost_%d_%d" % [gname, int(sx * 10.0), int(sz * 10.0)], Vector3(gx + sx, 4.40 + 1.56, gz + sz), Vector3(0.08, 1.36, 0.08), "timber_beam_dark", 1.2, Color.WHITE, 0.0, true, LAYER_SOLID)
		R33Kit.add_floor_prop_box(bld, _mats, 1, gname + "_GlassRoof", Vector3(gx, 4.40 + 2.26, gz), Vector3(2.74, 0.06, 1.32), "window_warm_leaded", 1.6, Color(0.92, 1.02, 1.06), 0.0, true, LAYER_SOLID)
		for hx: float in [-0.85, 0.0, 0.85]:
			R27Props3D.add_3d_potted_plant(fg_2f, _mats, "%s_Herb_%d" % [gname, int(hx * 10.0)], Vector3(gx + hx, 4.40 + 0.94, gz), 0.72, float(gp_idx) * 24.0 + hx * 35.0)
			R33Kit.add_cyl_furniture_col(bld, "%s_HerbCol_%d" % [gname, int(hx * 10.0)], Vector3(gx + hx, 4.40 + 1.30, gz), 0.28, 0.72, LAYER_SOLID)
		_bld_record_audit(bld, 1, gname.to_lower(), "furniture", Vector3(gx, 0.0, gz), Vector3(2.80, 2.28, 1.36))

	_add_potted_plant(bld, 1, "Atelier2FPlant_SW", Vector3(-8.40, 0.0, 6.20), 0.88, 22.0)
	_add_potted_plant(bld, 1, "Atelier2FPlant_SE", Vector3( 8.40, 0.0, 6.60), 0.88, -22.0)

	R33Kit.add_floor_wall_sconce(bld, _mats, 1, "south", "Atelier2FSconce_SL", Vector3(-3.00, 4.40 + 2.35, 7.60), 180.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 1, "south", "Atelier2FSconce_SR", Vector3( 3.00, 4.40 + 2.35, 7.60), 180.0)

	_add_bld_npc(bld, 1, "alchemy_master", "merchant", "首席炼金师 赛琳", Vector3(-5.60, 0.0, -1.50), 0.0, "炼金术大师", "alchemy_synth", "atelier_shop", "alchemy_talk", [
		"这座黄铜与紫铜打造的蒸馏高塔能同时提纯星辉以太与翡翠愈疗圣露！",
		"推开东侧门沿着阶梯登上屋顶药园，满园月光草正沐浴在晴空微风里呢。",
	])
	_add_bld_shop(bld, 1, "atelier_shop", "星辉炼金蒸馏台", "星辉炼金蒸馏实验室", "alchemy_synth", "alchemy_synth", "alchemy_master", Vector3(-4.80, 0.0, -0.40), 180.0, "[E] 星辉炼金蒸馏台 · 调和高阶回复圣露")
	_add_bld_interact(bld, 1, "alchemy_2f_alembic", "tavern", "炼金典籍讲台与温室", "[E] 查阅星露炼金药典", Vector3(-3.00, 0.0, 1.40), "泛黄手抄本详细记录着翡翠以太与月光草的蒸馏火候，玻璃温室里的草药散发着清雅香气。")

	# -----------------------------------------------------------------------
	# Walkable Rooftop Herb Garden (y_local = +8.8m / world +18.0m)
	# Keep walk path (0,1)->(2.2,-1.5) & Chest_02 at (-4.5,-3.5) unobstructed!
	# -----------------------------------------------------------------------
	var ry: float = 8.80
	var turf_y: float = ry + 0.035
	_add_rooftop_flagstone_tile(bld, "AtelierBridgeApproachTile", Vector3(0.0, ry, 6.80), Vector2(2.60, 0.72), "plaza_flagstone", Color(1.03, 0.99, 0.92), 0.030)
	_add_rooftop_flagstone_tile(bld, "AtelierEastLandingTile", Vector3(8.95, ry, -6.60), Vector2(1.10, 1.80), "plaza_flagstone", Color(1.03, 0.99, 0.92), 0.030)
	_add_rooftop_patio_checkerboard(bld, "AtelierHerbPatio", Vector2(-2.50, 0.60), 3, 3, 0.90, 0.06, turf_y)
	_add_rooftop_stepping_path(bld, "AtelierSouthPath", [
		Vector2(0.0, 5.45), Vector2(0.0, 4.05), Vector2(0.0, 2.65),
		Vector2(0.0, 1.25), Vector2(1.10, -0.15), Vector2(2.20, -1.55),
		Vector2(4.00, -1.55), Vector2(5.80, -1.55), Vector2(7.30, -3.20), Vector2(7.30, -5.10),
	], Vector2(1.26, 1.12), turf_y)

	_add_rooftop_octagonal_herb_bed(bld, "AtelierCentralHerbBed", Vector3(-2.50, turf_y + 0.030, 0.60))
	_add_rooftop_bench(bld, "AtelierConservatoryBench", Vector3(-2.50, turf_y, 2.95), 180.0)
	_add_rooftop_lantern_post(bld, "AtelierBotanicalLamp_W", Vector3(-4.45, turf_y, 0.60))
	_add_rooftop_lantern_post(bld, "AtelierBotanicalLamp_E", Vector3(-0.75, turf_y, -1.65))

	R33Kit.add_rooftop_pergola(bld, _mats, "AtelierRoofPergola", Vector3(4.20, turf_y, -3.60), Vector2(4.20, 3.00), 2.75, 0.0)
	_add_rooftop_bench(bld, "AtelierRoofBench_Pergola", Vector3(4.20, turf_y, -3.80), 0.0)
	R33Kit.add_rooftop_planter(bld, _mats, "AtelierHerbBed_SW", Vector3(-5.40, turf_y, 5.10), Vector2(2.40, 0.90), 0.0, Color(0.46, 0.88, 0.66))
	R33Kit.add_rooftop_planter(bld, _mats, "AtelierHerbBed_SE", Vector3( 5.40, turf_y, 5.10), Vector2(2.40, 0.90), 0.0, Color(0.92, 0.68, 0.42))
	R33Kit.add_rooftop_planter(bld, _mats, "AtelierHerbBed_WN", Vector3(-8.95, ry,    -1.00), Vector2(0.90, 2.40), 0.0, Color(0.76, 0.56, 0.94))
	R33Kit.add_rooftop_planter(bld, _mats, "AtelierHerbBed_NC", Vector3(-0.20, turf_y, -5.00), Vector2(2.20, 0.86), 0.0, Color(0.56, 0.92, 0.72))
	_add_rooftop_alembic_display(bld, "AtelierRoofAlembicDisplay", Vector3(-6.20, turf_y, 2.40))
	_add_rooftop_lantern_post(bld, "AtelierRoofLamp_SW", Vector3(-2.60, ry, 7.10))
	_add_rooftop_lantern_post(bld, "AtelierRoofLamp_SE", Vector3( 2.60, ry, 7.10))
	_add_rooftop_lantern_post(bld, "AtelierRoofLamp_NW", Vector3(-8.40, ry, -6.40))
	_add_rooftop_windbell_arch(bld, "AtelierSkyBridgeArch", Vector3(0.0, ry, 7.35), 3.60, 3.15, 0.0, "teal_festival")
	_add_bld_interact(bld, 2, "alchemy_rooftop_herbs", "tavern", "星露空中药园炼金台", "[E] 察看星露空中药园蒸馏器", Vector3(-5.20, 0.035, 2.40), "澄净阳光穿透玻璃蒸馏瓶，与四周培育的月光草及圣露花一起散发出沁人心脾的草药清香。")
	add_rooftop_grass_tufts(bld, _mats, turf_y, 330401, 52, [Rect2(-5.40, -4.40, 1.80, 1.80)], _npc_anchors, _interact_anchors)


# ---------------------------------------------------------------------------
# 4. mia_bakery — 米娅蜂蜜面包坊与茶室 (1F / 2F / Walkable Rooftop Tea Garden)
# ---------------------------------------------------------------------------
func _build_mia_bakery(cmap: Dictionary) -> void:
	var windows: Array[Dictionary] = [
		{"wall": "south", "offset": -5.2, "y": 2.00, "w": 2.05, "h": 1.60},
		{"wall": "south", "offset":  5.2, "y": 2.00, "w": 2.05, "h": 1.60},
		{"wall": "north", "offset":  0.6, "y": 2.00, "w": 1.75, "h": 1.55},
		{"wall": "west",  "offset":  2.6, "y": 2.00, "w": 1.85, "h": 1.55},
		{"wall": "east",  "offset":  2.6, "y": 2.00, "w": 1.85, "h": 1.55},
		{"wall": "north", "offset": -5.0, "y": 6.00, "w": 1.95, "h": 1.65},
		{"wall": "north", "offset":  0.0, "y": 6.00, "w": 1.95, "h": 1.65},
		{"wall": "north", "offset":  5.0, "y": 6.00, "w": 1.95, "h": 1.65},
		{"wall": "south", "offset": -5.0, "y": 6.00, "w": 1.95, "h": 1.65},
		{"wall": "south", "offset":  0.0, "y": 6.00, "w": 1.95, "h": 1.65},
		{"wall": "south", "offset":  5.0, "y": 6.00, "w": 1.95, "h": 1.65},
		# 2F West & East kept clear of West door (+1.40) and East parkour door (-4.60)
		{"wall": "west",  "offset": -4.4, "y": 6.00, "w": 1.85, "h": 1.65},
		{"wall": "west",  "offset":  4.6, "y": 6.00, "w": 1.85, "h": 1.65},
		{"wall": "east",  "offset":  3.2, "y": 6.00, "w": 1.95, "h": 1.65},
	]
	var bld: Dictionary = _build_bld(cmap, "mia_bakery", {
		"id": "mia_bakery",
		"name_zh": "米娅蜂蜜面包坊与茶室",
		"center": Vector3(12.0, 9.0, 77.0),
		"face_target_xz": Vector2(10.0, 52.0),
		"size": Vector3(18.0, 8.4, 15.0),
		"plinth_y": 0.20,
		"floors": [
			{"idx": 0, "code": "1F", "label_zh": "1F 蜂蜜烘焙烤炉坊", "y_local": 0.0, "ceil_h": 4.2},
			{"idx": 1, "code": "2F", "label_zh": "2F 阳光观景下午茶室", "y_local": 4.2, "ceil_h": 4.2},
		],
		"has_basement_cutout": false,
		"has_rooftop_garden": true,
		"rooftop_label_zh": "蜂蜜花茶屋顶茶园",
		"auto_rooftop_deck": true,
		"rooftop_openings": [
			{"side": "south", "center": 0.25, "width": 3.80},
			{"side": "west",  "center": -6.35, "width": 2.30},
		],
		"wall_tex": "plaster_timber_cream",
		"lower_wall_tex": "hearth_brick_stone",
		"facade_style": "bakery",
		"ext_stair_side": "west",
		"plinth_tex": "stone_foundation",
		"roof_tex": "roof_slate_blue",
		"floor_tex": "wood_planks_oak",
		"floor_2f_tex": "wood_planks_oak",
		"roof_rafter_tex": "timber_beam_dark",
		"door_style": "cottage",
		"door_width": 2.6,
		"door_height": 2.8,
		"door_x": 0.0,
		"door_2f": [
			{"side": "west", "offset":  1.40, "width": 2.00, "height": 2.50, "y": 4.2, "style": "cottage", "swing_sign": 1.0},
			{"side": "east", "offset": -4.60, "width": 2.00, "height": 2.50, "y": 4.2, "style": "cottage", "swing_sign": 1.0},
		],
		"sign_kind": "bakery",
		"has_chimney": true,
		"chimney_local_xz": Vector2(-4.8, -5.2),
		"has_dormers": false,
		"windows": windows,
		"stair_openings": [
			{"floor_idx": 1, "rect_xz": Rect2(-1.65, -5.95, 7.90, 2.70)},
		],
	})

	R33Kit.add_interior_staircase(bld, _mats, "BakeryOakStair", 0, 1, Vector3(6.00, 0.0, -4.60), Vector3(-1.40, 4.20, -4.60), 2.20, 14, "wood_oak_furniture", "timber_beam_dark")
	R33Kit.add_ceiling_chandelier(bld, _mats, "BakeryChandelierW", Vector3(-4.20, 8.20, 0.80), 1.50, 1.15, 2.2, 14.0)
	R33Kit.add_ceiling_chandelier(bld, _mats, "BakeryChandelierE", Vector3( 4.20, 8.20, 0.80), 1.50, 1.15, 2.2, 14.0)

	# Exterior 2-Flight West Staircase (Ground -> West 2F Balcony -> Rooftop Tea Garden) + East Parkour Link
	R33Kit.add_2f_balcony_and_door(bld, _mats, "west", 4.2, 1.40, 3.20, 2.40, "cottage", [
		{"edge": "left",  "s0": -1.2, "s1": 1.2},
		{"edge": "right", "s0": -1.2, "s1": 1.2},
	])
	_notch_rooftop_bridge_mouth(bld, Rect2(-2.05, 7.05, 4.45, 0.75))
	R33Kit.add_exterior_staircase(bld, _mats, "BakeryExtStair_1F2F", Vector3(-10.50, -0.20, 8.40), Vector3(-10.50, 4.17, 3.06), 1.85, 14, "stone_foundation", "timber_beam_dark", 0)
	R33Kit.seal_wall_stair_crevice(bld, _mats, "BakeryWestCreviceSeal_Lo", Vector3(-9.20, 0.25, 3.77), Vector3(0.34, 1.30, 1.26), "hearth_brick_stone", 0)
	R33Kit.seal_wall_stair_crevice(bld, _mats, "BakeryWestCreviceSeal_Hi", Vector3(-9.20, 0.50, 5.72), Vector3(0.34, 1.80, 2.56), "hearth_brick_stone", 0)
	R33Kit.add_exterior_staircase(bld, _mats, "BakeryExtStair_2FRoof", Vector3(-10.55, 4.20, -0.20), Vector3(-10.55, 8.37, -5.14), 1.85, 14, "wood_oak_furniture", "timber_beam_dark", 1)
	var bk_roof_deck: Node3D = _add_exterior_rect_deck(
		bld, "BakeryRooftopLanding",
		Rect2(-11.78, -7.50, 2.52, 2.30), 8.40, 0.18,
		"harbor_wood_pier", 2.2, Color(0.98, 0.94, 0.88), ["north", "west"], 2
	)
	if bk_roof_deck != null:
		_add_exterior_knee_brace(bk_roof_deck, bld, "BakeryRoofLandingBrace_N", Vector3(-9.04, 6.75, -7.15), Vector3(-10.85, 8.22, -7.15), 0.20)
		_add_exterior_knee_brace(bk_roof_deck, bld, "BakeryRoofLandingBrace_S", Vector3(-9.04, 6.75, -5.55), Vector3(-10.85, 8.22, -5.55), 0.20)

	var bk_east_thresh: Node3D = _add_exterior_rect_deck(
		bld, "BakeryEastParkourThreshold",
		Rect2(9.03, -5.80, 0.44, 2.40), 4.17, 0.16,
		"harbor_wood_pier", 1.8, Color(0.98, 0.94, 0.88), [], 1
	)
	if bk_east_thresh != null:
		_add_exterior_knee_brace(bk_east_thresh, bld, "BakeryEastThreshBrace_N", Vector3(9.04, 3.45, -5.50), Vector3(9.42, 4.01, -5.50), 0.16)
		_add_exterior_knee_brace(bk_east_thresh, bld, "BakeryEastThreshBrace_S", Vector3(9.04, 3.45, -3.70), Vector3(9.42, 4.01, -3.70), 0.16)
	R33Kit.apply_building_facade_craft(bld, _mats, str(bld.get("facade_style", "bakery")))

	# -----------------------------------------------------------------------
	# Floor 1F: 蜂蜜烘焙烤炉坊 (y = 0.0m)
	# -----------------------------------------------------------------------
	var fg_1f: Node3D = R33Kit._get_floor_parent(bld, 0)
	R33Kit.add_floor_rug(bld, _mats, 0, "Bakery1FRug", Vector3(-5.15, 0.0, 1.90), Vector2(2.60, 3.20), 0.0, Color(0.86, 0.62, 0.28))

	var ov_omni: OmniLight3D = R33Kit.add_hearth_fireplace(bld, _mats, 0, "BakeryBrickOven", Vector3(-4.80, 0.0, -5.40), 0.0, 0.96, 3.88)
	if ov_omni != null:
		ov_omni.omni_range = 11.5
	var ov_flame: Node3D = fg_1f.get_node_or_null("BakeryBrickOven/HearthFire3D/FlamePlumes3D") as Node3D
	if ov_flame != null:
		_flame_plumes.append({"node": ov_flame, "phase": 1.3})
	R33Kit.add_floor_prop_box(bld, _mats, 0, "BakeryOvenDomeCrown", Vector3(-4.80, 2.54, -5.02), Vector3(1.96, 0.50, 0.92), "hearth_brick_stone", 2.2, Color.WHITE, 0.0, true, LAYER_SOLID)
	_bld_record_audit(bld, 0, "bakery_1f_brick_oven", "furniture", Vector3(-4.80, 0.0, -5.40), Vector3(2.12, 2.50, 1.50))

	R33Kit.add_oak_table_set(bld, _mats, 0, "BakeryKneadingBench", Vector3(-6.00, 0.0, -1.80), Vector2(2.40, 1.00), 0.0, false, false)
	R33Kit.add_floor_prop_box(bld, _mats, 0, "BakeryDoughLoafA", Vector3(-6.45, 0.86, -1.80), Vector3(0.36, 0.12, 0.28), "plaster_warm_ochre", 0.8, Color(1.08, 0.92, 0.62), 10.0, false)
	R33Kit.add_floor_prop_box(bld, _mats, 0, "BakeryDoughLoafB", Vector3(-5.55, 0.86, -1.80), Vector3(0.34, 0.12, 0.26), "plaster_warm_ochre", 0.8, Color(1.10, 0.88, 0.56), -14.0, false)
	_bld_record_audit(bld, 0, "bakery_1f_kneading_bench", "furniture", Vector3(-6.00, 0.0, -1.80), Vector3(2.40, 0.80, 1.00))

	R33Kit.add_floor_prop_box(bld, _mats, 0, "BakeryFlourSackA", Vector3(-7.40, 0.34, -5.10), Vector3(0.62, 0.68, 0.58), "sail_cloth_cream", 1.5, Color(0.98, 0.94, 0.84), 12.0, true, LAYER_SOLID)
	R33Kit.add_floor_prop_box(bld, _mats, 0, "BakeryFlourSackB", Vector3(-6.68, 0.30, -5.20), Vector3(0.56, 0.60, 0.54), "sail_cloth_cream", 1.5, Color(0.95, 0.90, 0.78), -18.0, true, LAYER_SOLID)
	R27Props3D.add_3d_wheat_sheaf(fg_1f, _mats, "BakeryWheatSheaf_W", Vector3(-7.50, 0.0, -3.70), 0.94, 15.0)
	R33Kit.add_cyl_furniture_col(bld, "BakeryWheatSheaf_W_Col", Vector3(-7.50, 0.56, -3.70), 0.38, 1.12, LAYER_SOLID)

	R33Kit.add_counter(bld, _mats, 0, "BakeryPastryCounter", Vector3(-3.20, 0.0, 2.00), 3.40, 0.88, 1.02, 90.0, "wood_oak_furniture")
	R33Kit.add_floor_prop_box(bld, _mats, 0, "BakeryCounterPost", Vector3(-3.20, 0.55, 4.18), Vector3(0.92, 1.10, 0.92), "timber_beam_dark", 1.8, Color.WHITE, 0.0, true, LAYER_SOLID)
	R33Kit.add_counter(bld, _mats, 0, "BakeryPastryReturn", Vector3(-4.78, 0.0, 4.18), 1.76, 0.86, 1.02, 0.0, "wood_oak_furniture")
	R27Props3D.add_3d_food_feast(fg_1f, _mats, "BakeryLoavesFeastA", Vector3(-3.20, 1.02, 1.15), 0.86, 90.0)
	R27Props3D.add_3d_food_feast(fg_1f, _mats, "BakeryLoavesFeastB", Vector3(-3.20, 1.02, 2.85), 0.86, 90.0)
	R33Kit.add_floor_prop_box(bld, _mats, 0, "BakeryHoneyCakeTray", Vector3(-4.70, 1.08, 4.18), Vector3(0.42, 0.12, 0.38), "plaster_warm_ochre", 1.0, Color(1.14, 0.84, 0.36), 8.0, true, LAYER_SOLID)
	R27Props3D.add_3d_lantern(fg_1f, _mats, "BakeryCounterLamp", Vector3(-3.20, 1.02, 2.00), 0.30, 0.38, 1.50, false)
	_bld_record_audit(bld, 0, "bakery_1f_pastry_counter", "furniture", Vector3(-3.20, 0.0, 2.00), Vector3(1.02, 1.02, 3.54))

	R33Kit.add_bookshelf(bld, _mats, 0, "Bakery1FSideRackE", Vector3(7.90, 0.0, 0.20), 2.10, 2.30, -90.0)
	R33Kit.add_crate_stack(bld, _mats, 0, "Bakery1FFruitCratesSE", Vector3(7.20, 0.0, 5.40), -18.0, "market_fruit_crates", Color.WHITE)
	_add_potted_plant(bld, 0, "Bakery1FPlant_SE", Vector3(7.80, 0.0, 6.40), 0.82, -22.0)

	_add_wall_hanging_herbs(bld, 0, "north", "Bakery1FHerbs_N", Vector3(-1.40, 2.55, -7.02), 1.25, 0.78, 0.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 0, "south", "Bakery1FSconce_SL", Vector3(-2.60, 2.50, 7.10), 180.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 0, "south", "Bakery1FSconce_SR", Vector3( 2.60, 2.50, 7.10), 180.0)

	# Mia NPC with ALL 4 LOCKED ORIGINAL CHINESE LINES [1,0,2,3] verbatim + mia_bakery shop
	_add_bld_npc(bld, 0, "mia", "mia", "面包坊主 米娅", Vector3(-4.60, 0.0, 2.00), 90.0, "晨风面包坊店主", "bakery_shop", "mia_bakery", "mia_locked", LOCKED_MIA_LINES)
	_add_bld_shop(bld, 0, "mia_bakery", "米娅蜂蜜面包坊", "米娅蜂蜜面包坊与茶室", "item_shop", "bakery", "mia", Vector3(-1.80, 0.0, 2.00), -90.0, "[E] 米娅蜂蜜面包坊 · 蜂蜜面包与补给")

	# -----------------------------------------------------------------------
	# Floor 2F: 阳光观景下午茶室 (y = +4.2m)
	# -----------------------------------------------------------------------
	_add_balustrade_run(bld, 1, "Bakery2FRail_N", Vector3(-1.65, 0.0, -6.00), Vector3(6.30, 0.0, -6.00), 1.00)
	_add_balustrade_run(bld, 1, "Bakery2FRail_S", Vector3(-1.65, 0.0, -3.20), Vector3(6.30, 0.0, -3.20), 1.00)
	_add_balustrade_run(bld, 1, "Bakery2FRail_E", Vector3( 6.30, 0.0, -6.00), Vector3(6.30, 0.0, -3.20), 1.00)

	R33Kit.add_floor_rug(bld, _mats, 1, "TeaSalon2FRugW", Vector3(-5.00, 4.20, 2.00), Vector2(4.60, 6.80), 0.0, Color(0.88, 0.66, 0.34))
	R33Kit.add_floor_rug(bld, _mats, 1, "TeaSalon2FRugE", Vector3( 4.40, 4.20, 2.00), Vector2(4.60, 6.80), 0.0, Color(0.88, 0.66, 0.34))

	_add_tea_cafe_table(bld, 1, "TeaTable2F_NW", Vector3(-5.40, 0.0, 0.10), 0)
	_add_tea_cafe_table(bld, 1, "TeaTable2F_SW", Vector3(-5.40, 0.0, 4.10), 1)
	_add_tea_cafe_table(bld, 1, "TeaTable2F_NE", Vector3( 4.40, 0.0, 0.10), 2)
	_add_tea_cafe_table(bld, 1, "TeaTable2F_SE", Vector3( 4.40, 0.0, 4.10), 3)

	# Sideboard positioned on West pier at z = -2.00 so West 2F door (+1.40) stays wide clear!
	R33Kit.add_counter(bld, _mats, 1, "TeaSalonSideboardW", Vector3(-8.05, 4.20, -2.00), 2.10, 0.72, 0.94, 90.0, "wood_oak_furniture")
	R27Props3D.add_3d_food_feast(R33Kit._get_floor_parent(bld, 1), _mats, "TeaSalonSideboardFeast", Vector3(-8.05, 4.20 + 0.94, -2.00), 0.80, 90.0)
	_add_col_box(bld, "TeaSalonSideboardFeast_Col", Vector3(-8.05, 4.20 + 0.98, -2.00), Vector3(0.86, 0.16, 2.24), 0.0, LAYER_SOLID)
	_bld_record_audit(bld, 1, "bakery_2f_sideboard", "furniture", Vector3(-8.05, 0.0, -2.00), Vector3(0.86, 0.94, 2.24))

	_add_potted_plant(bld, 1, "TeaSalonPlant_NW", Vector3(-7.90, 0.0, -5.80), 0.86, 18.0)
	_add_potted_plant(bld, 1, "TeaSalonPlant_SW", Vector3(-7.90, 0.0,  6.20), 0.86, 35.0)
	_add_potted_plant(bld, 1, "TeaSalonPlant_SE", Vector3( 7.90, 0.0,  6.20), 0.86, -35.0)
	_add_potted_plant(bld, 1, "TeaSalonPlant_NE", Vector3( 7.90, 0.0, -1.20), 0.84, -18.0)

	for fb_spec: Array in [
		["TeaWindowFlower_SL", Vector3(-5.00, 4.20 + 0.24, 6.85), 0.0],
		["TeaWindowFlower_SR", Vector3( 5.00, 4.20 + 0.24, 6.85), 0.0],
		["TeaWindowFlower_E",  Vector3( 8.32, 4.20 + 0.24, 3.20), -90.0],
	]:
		var fbn: String = str(fb_spec[0])
		var fbp: Vector3 = fb_spec[1] as Vector3
		var fby: float = float(fb_spec[2])
		R33Kit.add_floor_prop_box(bld, _mats, 1, fbn + "_Box", fbp, Vector3(1.50, 0.48, 0.46), "wood_oak_furniture", 1.2, Color.WHITE, fby, false)
		R33Kit.add_floor_prop_box(bld, _mats, 1, fbn + "_BloomA", fbp + Vector3(0.0, 0.30, 0.0), Vector3(1.30, 0.14, 0.30), "grass_terrace_wheat", 0.8, Color(0.56, 0.86, 0.42), fby, false)
		R33Kit.add_floor_prop_box(bld, _mats, 1, fbn + "_BloomB", fbp + Vector3(0.0, 0.40, 0.0), Vector3(0.95, 0.10, 0.22), "awning_red_cream", 0.6, Color(1.12, 0.78, 0.44), fby, false)
		_add_col_box(bld, fbn + "_FullCol", fbp + Vector3(0.0, 0.12, 0.0), Vector3(1.54, 0.76, 0.50), fby, LAYER_SOLID)

	R33Kit.add_floor_wall_sconce(bld, _mats, 1, "south", "Bakery2FSconce_SL", Vector3(-2.50, 4.20 + 2.30, 7.10), 180.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 1, "south", "Bakery2FSconce_SR", Vector3( 2.50, 4.20 + 2.30, 7.10), 180.0)

	_add_bld_npc(bld, 1, "bakery_tea_patron_1", "villager_f", "茶室常客 索菲", Vector3(-3.80, 0.0, 4.10), 90.0, "下午茶客", "", "", "", [
		"二楼观景茶室的蕾丝茶桌沐浴在午后阳光里，配上三层点心架上的蜂蜜酥塔真是绝妙！",
		"走出西侧阳台再往屋顶茶园去，还能穿过花棚天桥直抵星光喷泉广场呢！",
	])
	_add_bld_npc(bld, 1, "bakery_tea_patron_2", "patron_b", "老学士 温斯顿", Vector3(2.80, 0.0, 4.10), -90.0, "茶客", "", "", "", [
		"我每天下午都会来二楼点一壶晨风红茶配蜂蜜松饼，安静得连翻书声都听得清清楚楚。",
	])

	# -----------------------------------------------------------------------
	# Walkable Rooftop Tea Garden (y_local = +8.4m / world +17.6m)
	# Keep walk path (0,1)->(2.2,-1.5) & Chest_01 at (4.5,-3.5) unobstructed!
	# -----------------------------------------------------------------------
	var ry: float = 8.40
	var turf_y: float = ry + 0.035
	_add_rooftop_flagstone_tile(bld, "BakeryBridgeApproachTile", Vector3(0.25, ry, 6.45), Vector2(2.40, 0.90), "plaza_flagstone", Color(1.04, 0.99, 0.92), 0.030)
	_add_rooftop_flagstone_tile(bld, "BakeryWestLandingTile", Vector3(-8.00, ry, -4.90), Vector2(1.05, 1.20), "plaza_flagstone", Color(1.04, 0.99, 0.92), 0.030)
	_add_rooftop_patio_checkerboard(bld, "BakeryRoofTeaPatio", Vector2(-1.45, 0.50), 3, 3, 1.05, 0.05, turf_y)
	_add_rooftop_stepping_path(bld, "BakeryTeaPath", [
		Vector2(0.25, 5.05), Vector2(0.25, 3.85), Vector2(0.25, 2.75),
		Vector2(1.25, 1.35), Vector2(1.55, 0.05), Vector2(1.95, -1.25),
		Vector2(2.35, 1.45), Vector2(3.10, 2.55),
		Vector2(-4.00, 0.50), Vector2(-5.60, 0.50),
	], Vector2(1.00, 1.02), turf_y)

	_add_rooftop_tea_cart(bld, "BakeryRoofTeaCart", Vector3(-1.55, turf_y + 0.030, 0.45), 12.0)
	_add_rooftop_flower_trellis(bld, "BakeryRoofFlowerTrellis", Vector3(0.40, turf_y, -2.45), 2.90, 2.60, 0.0, Color(0.98, 0.62, 0.72))

	R33Kit.add_rooftop_pergola(bld, _mats, "BakeryRoofPergola", Vector3(-4.20, turf_y, -3.40), Vector2(4.00, 2.80), 2.75, 0.0)
	_add_rooftop_bench(bld, "BakeryRoofBench_Pergola", Vector3(-4.20, turf_y, -3.60), 0.0)
	R33Kit.add_rooftop_tea_table(bld, _mats, "BakeryRoofTea_W", Vector3(-4.80, turf_y, 2.60), 12.0, Color(0.95, 0.66, 0.36))
	_add_rooftop_parasol(bld, "BakeryRoofParasol_W", Vector3(-4.80, turf_y, 4.20), "awning_red_cream", Color(1.04, 0.98, 0.94))
	R33Kit.add_rooftop_tea_table(bld, _mats, "BakeryRoofTea_E", Vector3( 5.00, turf_y, 2.60), -12.0, Color(0.86, 0.52, 0.42))
	_add_rooftop_parasol(bld, "BakeryRoofParasol_E", Vector3( 5.00, turf_y, 4.20), "awning_teal_gold", Color(1.00, 1.02, 0.98))

	R33Kit.add_rooftop_planter(bld, _mats, "BakeryFlowerBed_N", Vector3(0.40, turf_y, -4.80), Vector2(2.40, 0.86), 0.0, Color(0.98, 0.62, 0.68))
	R33Kit.add_rooftop_planter(bld, _mats, "BakeryFlowerBed_E", Vector3(8.00, ry,     0.40), Vector2(0.90, 2.40), 0.0, Color(1.00, 0.78, 0.40))
	R33Kit.add_rooftop_planter(bld, _mats, "BakeryFlowerBed_W", Vector3(-8.00, ry,    2.20), Vector2(0.90, 2.20), 0.0, Color(0.96, 0.56, 0.64))
	_add_rooftop_lantern_post(bld, "BakeryRoofLamp_SW", Vector3(-2.30, ry, 6.60))
	_add_rooftop_lantern_post(bld, "BakeryRoofLamp_SE", Vector3( 2.80, ry, 6.60))
	_add_rooftop_lantern_post(bld, "BakeryRoofLamp_NE", Vector3( 7.60, ry, -6.00))
	_add_rooftop_windbell_arch(bld, "BakerySkyBridgeArch", Vector3(0.25, ry, 6.85), 3.60, 3.10, 0.0, "crimson_gold")
	_add_bld_interact(bld, 2, "bakery_rooftop_tea", "tavern", "蜂蜜屋顶露台茶席", "[E] 品尝露台阳光花茶", Vector3(-3.40, 0.035, 2.60), "花架与双色遮阳伞下飘着刚沏好的洋甘菊蜜茶香，南侧跨街花桥直通圣光喷泉广场。")
	add_rooftop_grass_tufts(bld, _mats, turf_y, 330402, 52, [Rect2(3.60, -4.40, 1.80, 1.80)], _npc_anchors, _interact_anchors)
