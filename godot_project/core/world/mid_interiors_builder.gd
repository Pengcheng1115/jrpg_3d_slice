extends Node
class_name MidInteriorsBuilder

## Round 33 Mid-Ring (+9.0m) In-Place Multi-Floor Buildings & Rooftop Gardens
##
## Builds all 4 Mid-Ring playable in-place buildings via BuildingKitR33 & Materials:
##   - Full 3D facade relief craft (tavern / smithy / alchemy / bakery) + lower_wall_tex masonry ground floors
##   - Floor-bound exterior stairs (attach_floor_idx 0/1) & rooftop landings parented under rooftop_grp (zero floating during 1F cutaway)
##   - Sealed < 0.90m exterior wall-to-stair crevices via BuildingKit.seal_wall_stair_crevice (zero pinch traps, 0 ZF2)
##   1. grand_tavern    (B1 Wine Cellar / 1F Hearth Bar & Marta 30G Inn / 2F Suites + East Stair + Front-East Cliff Bridge Vestibule)
##   2. hawk_smithy     (1F Heavy Forge & Weapon Shop / 2F Armory Gallery w/ Smooth Cylinder Pedestals + West Iron-Oak Stair + East Parkour Link)
##   3. alchemy_atelier (1F Potion & Curio Shops / 2F Distillation Lab & Greenhouse / Rooftop Herb Garden + 2-Flight East Stair + Sky-Bridge Mouth)
##   4. mia_bakery      (1F Brick Oven & Locked Mia 4-Line Counter / 2F Tea Salon / Rooftop Tea Garden + 2-Flight West Stair + East Parkour Link)

const Prop3DLib := preload("res://core/world/prop_3d_library.gd")
const Materials := preload("res://core/materials.gd")
const BuildingKit := preload("res://core/world/building_kit_r33.gd")
const Shops := preload("res://core/world/mid_interiors_shops.gd")

const LAYER_WALKABLE: int = BuildingKit.LAYER_WALKABLE
const LAYER_SOLID: int = BuildingKit.LAYER_SOLID
const LAYER_GUARDRAIL: int = BuildingKit.LAYER_GUARDRAIL

## Verbatim locked 4 Chinese lines [1, 0, 2, 3] for Mia — DO NOT alter a single character.
const LOCKED_MIA_LINES: Array[String] = [
	"早安，艾伦！刚出炉的蜂蜜面包香气飘满整条街呢，你准备出北门巡逻吗？",
	"我往你的行囊里放好了 4 份治疗草药和 3 瓶魔力以太，战斗中按【道具】就能立刻使用哦。",
	"还有个小诀窍：战斗中全队共享一条【极限槽】，攻击和受伤都会攒满它，100% 时能发动金色合击必杀！",
	"巴隆会用重盾守住前排，莉娜的星辉愈疗能同时治疗全队，快去北门外和他们汇合吧！",
]

var _world_parent: Node3D = null
var _mats: Materials = null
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
	if p_mats_or_int is Materials:
		_mats = p_mats_or_int as Materials
		_contract = p_contract_or_mats as Dictionary if p_contract_or_mats is Dictionary else p_contract
	else:
		if _world_parent == null and p_mats_or_int is Node3D:
			_world_parent = p_mats_or_int as Node3D
		_mats = p_contract_or_mats as Materials
		_contract = p_contract
	_clear_state()


func build_all() -> void:
	if _world_parent == null or _mats == null:
		return
	_clear_state()
	var cmap: Dictionary = _index_contract_buildings(_contract)
	Shops.build_grand_tavern(self, cmap)
	Shops.build_hawk_smithy(self, cmap)
	Shops.build_alchemy_atelier(self, cmap)
	Shops.build_mia_bakery(self, cmap)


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
	var bld: Dictionary = BuildingKit.build_in_place_building(_world_parent, _mats, cfg)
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
		"floor_y": center_v.y - float(bld.get("plinth_y", BuildingKit.FLOOR_PLINTH_Y)),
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
		"node": BuildingKit._get_floor_parent(bld, floor_idx) if floor_idx < 2 else (bld.get("rooftop_grp", bld.get("root")) as Node3D),
	})


func _add_col_box(
	bld: Dictionary,
	cname: String,
	local_center: Vector3,
	size_v: Vector3,
	yaw_deg: float = 0.0,
	col_layer: int = LAYER_SOLID
) -> CollisionShape3D:
	var body: StaticBody3D = BuildingKit._get_interior_col_body(bld, col_layer)
	return BuildingKit._add_col_shape(body, cname, local_center, size_v, Vector3(0.0, yaw_deg, 0.0))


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
	var fg: Node3D = BuildingKit._get_floor_parent(bld, floor_idx)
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
	lines: Array = []
) -> void:
	var typed_lines: Array[String] = []
	for ln_v: Variant in lines:
		typed_lines.append(str(ln_v))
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
	if not typed_lines.is_empty():
		d["lines"] = typed_lines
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
		BuildingKit.add_floor_prop_box(
			bld, _mats, floor_idx, "%s_Post_%d" % [rname, i],
			pt + Vector3(0.0, post_h * 0.5, 0.0), Vector3(0.10, post_h, 0.10),
			"timber_beam_dark", 1.2, Color.WHITE, yaw_deg, false
		)
		_rail_posts.append({"bld": bid, "floor": floor_idx, "pt": pt})

	var top_p0: Vector3 = p0 + dir_v * (0.09 if skip_p0 else -0.05)
	var top_p1: Vector3 = p1 - dir_v * (0.09 if skip_p1 else -0.05)
	var top_len: float = maxf(0.16, Vector2(top_p1.x - top_p0.x, top_p1.z - top_p0.z).length())
	var top_mid: Vector3 = (top_p0 + top_p1) * 0.5
	BuildingKit.add_floor_prop_box(
		bld, _mats, floor_idx, rname + "_TopRail",
		top_mid + Vector3(0.0, height_m - 0.05, 0.0), Vector3(0.12, 0.10, top_len),
		"wood_oak_furniture", 2.0, Color.WHITE, yaw_deg, false
	)

	var mid_p0: Vector3 = p0 + dir_v * (0.09 if skip_p0 else 0.07)
	var mid_p1: Vector3 = p1 - dir_v * (0.09 if skip_p1 else 0.07)
	var mid_len: float = maxf(0.16, Vector2(mid_p1.x - mid_p0.x, mid_p1.z - mid_p0.z).length())
	var mid_mid: Vector3 = (mid_p0 + mid_p1) * 0.5
	BuildingKit.add_floor_prop_box(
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
	rail_edges: Array = [],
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
	BuildingKit._add_vis_box(g, _mats, dname + "_Slab", Vector3(cx, cy, cz), Vector3(rect_xz.size.x, thick, rect_xz.size.y), tex_key, tile_m, tint)
	BuildingKit._add_col_shape(walk_body, dname + "_WalkCol", Vector3(cx, cy, cz), Vector3(rect_xz.size.x + 0.04, thick, rect_xz.size.y + 0.04))

	var x0: float = rect_xz.position.x + 0.08
	var x1: float = rect_xz.end.x - 0.08
	var z0: float = rect_xz.position.y + 0.08
	var z1: float = rect_xz.end.y - 0.08
	var rh: float = 0.96
	var has_n: bool = "north" in rail_edges
	var has_s: bool = "south" in rail_edges
	for edge_v: Variant in rail_edges:
		var edge: String = str(edge_v)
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
		BuildingKit._add_vis_box(g, _mats, "%s_RailTop_%s" % [dname, edge], mid + Vector3(0.0, rh - 0.05, 0.0), Vector3(0.16, 0.10, rlen + top_ext), "wood_oak_furniture", 1.8, Color.WHITE, ryaw)
		BuildingKit._add_vis_box(g, _mats, "%s_RailLow_%s" % [dname, edge], mid + Vector3(0.0, 0.08, 0.0), Vector3(0.05, 0.10, maxf(0.12, rlen - 0.16)), "timber_beam_dark", 1.8, Color.WHITE, ryaw)
		var post_h: float = rh - 0.10
		var np: int = maxi(2, int(round(rlen / 1.05)) + 1)
		for pi: int in range(np):
			if (pi == 0 and skip_start) or (pi == np - 1 and skip_end):
				continue
			var pt: Vector3 = p0.lerp(p1, float(pi) / float(maxi(1, np - 1)))
			BuildingKit._add_vis_box(g, _mats, "%s_RailPost_%s_%d" % [dname, edge, pi], pt + Vector3(0.0, post_h * 0.5, 0.0), Vector3(0.10, post_h, 0.10), "timber_beam_dark", 1.2, Color.WHITE, ryaw)
		BuildingKit._add_col_shape(rail_body, "%s_RailCol_%s" % [dname, edge], mid + Vector3(0.0, rh * 0.55, 0.0), Vector3(0.24, rh + 0.12, rlen + 0.18), Vector3(0.0, ryaw, 0.0))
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
		BuildingKit._add_vis_box(deck_root, _mats, "RooftopGarden_Slab_" + stag, Vector3(cx, total_h - 0.09, cz), Vector3(sr.size.x, 0.18, sr.size.y), "plaza_flagstone", 3.4, Color(0.98, 0.96, 0.92))
		BuildingKit._add_col_shape(walk_body, "RooftopGarden_Slab_%s_WalkCol" % stag, Vector3(cx, total_h - 0.09, cz), Vector3(sr.size.x, 0.18, sr.size.y))

	# Recessed 0.03m bridge-mouth stone apron inside notch (0 ZF2 against Main_Deck & side strips)
	var z_ap_end: float = apron_z_end if apron_z_end > nz0 + 0.10 else z_max
	var ap_w: float = maxf(0.4, (nx1 - nx0) - 0.06)
	var ap_d: float = maxf(0.2, z_ap_end - (nz0 + 0.03))
	var ap_cx: float = (nx0 + nx1) * 0.5
	var ap_cz: float = (nz0 + 0.03 + z_ap_end) * 0.5
	BuildingKit._add_vis_box(deck_root, _mats, "RooftopGarden_BridgeMouthApron", Vector3(ap_cx, total_h - 0.09, ap_cz), Vector3(ap_w, 0.12, ap_d), "plaza_flagstone", 2.8, Color(0.96, 0.94, 0.90))
	BuildingKit._add_col_shape(walk_body, "RooftopGarden_BridgeMouthApron_WalkCol", Vector3(ap_cx, total_h - 0.09, ap_cz), Vector3(ap_w + 0.08, 0.12, ap_d + 0.08))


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
	BuildingKit._add_col_shape(solid_body, bname + "_Col", mid, Vector3(size_w + 0.04, size_w + 0.04, blen + 0.04), rot_deg)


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
	BuildingKit.add_floor_prop_box(bld, _mats, floor_idx, cname + "_Seat", base + by * Vector3(0.0, 0.24, 0.0), Vector3(0.46, 0.48, 0.46), "wood_oak_furniture", 1.5, Color.WHITE, yaw_deg, false)
	BuildingKit.add_floor_prop_box(bld, _mats, floor_idx, cname + "_Cushion", base + by * Vector3(0.0, 0.52, 0.03), Vector3(0.40, 0.07, 0.36), "rug_crimson_gold", 1.2, cushion_tint, yaw_deg, false)
	BuildingKit.add_floor_prop_box(bld, _mats, floor_idx, cname + "_Back", base + by * Vector3(0.0, 0.78, -0.20), Vector3(0.46, 0.54, 0.10), "timber_beam_dark", 1.5, Color.WHITE, yaw_deg, false)
	# Smooth cylindrical collider replaces sharp box corners so party followers slide cleanly
	BuildingKit.add_cyl_furniture_col(bld, cname + "_Col", base + by * Vector3(0.0, 0.54, -0.02), 0.36, 1.08, LAYER_SOLID)


func _add_potted_plant(
	bld: Dictionary,
	floor_idx: int,
	pname: String,
	local_pos: Vector3,
	scale_m: float = 0.86,
	yaw_deg: float = 0.0
) -> void:
	var fg: Node3D = BuildingKit._get_floor_parent(bld, floor_idx)
	var fy: float = _floor_y(bld, floor_idx)
	var wpos: Vector3 = Vector3(local_pos.x, fy, local_pos.z)
	Prop3DLib.add_3d_potted_plant(fg, _mats, pname, wpos, scale_m, yaw_deg)
	BuildingKit.add_cyl_furniture_col(bld, pname + "_Col", wpos + Vector3(0.0, 0.46 * scale_m, 0.0), 0.38 * scale_m, 0.94 * scale_m, LAYER_SOLID)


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
	var fg_parent: Node3D = BuildingKit._get_floor_parent(bld, floor_idx)
	var fy: float = _floor_y(bld, floor_idx)
	var base: Vector3 = Vector3(local_base.x, fy, local_base.z)
	var by: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))

	var g: Node3D = Node3D.new()
	g.name = cname
	g.position = base
	g.rotation_degrees.y = yaw_deg
	fg_parent.add_child(g)
	_mats.mark_no_batch(g)

	BuildingKit._add_vis_box(g, _mats, "CabBody", Vector3(0.24, height_m * 0.5, 0.0), Vector3(0.40, height_m, length_z), "wood_oak_furniture", 2.8)
	BuildingKit._add_vis_box(g, _mats, "CabBack", Vector3(0.02, height_m * 0.5, 0.0), Vector3(0.04, height_m - 0.14, length_z - 0.14), "wood_planks_oak", 2.5, Color(0.58, 0.46, 0.36))
	BuildingKit._add_vis_box(g, _mats, "CabCornice", Vector3(-0.02, height_m + 0.12, 0.0), Vector3(0.94, 0.20, length_z + 0.16), "timber_beam_dark", 2.5)

	var display: Node3D = Prop3DLib.add_3d_bar_bottles_cabinet(g, _mats, Vector3(-0.10, 0.0, 0.0), maxf(1.2, length_z - 0.30), -1.0)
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
	var fg_parent: Node3D = BuildingKit._get_floor_parent(bld, floor_idx)

	var g: Node3D = Node3D.new()
	g.name = cname
	g.position = base
	g.rotation_degrees.y = yaw_deg
	fg_parent.add_child(g)
	_mats.mark_no_batch(g)

	for sz: float in [-0.46, 0.46]:
		BuildingKit._add_vis_box(g, _mats, "Cradle_%d" % int(sz * 100.0), Vector3(0.0, 0.18, sz), Vector3(0.96, 0.36, 0.16), "timber_beam_dark", 1.5)
	BuildingKit._add_vis_box(g, _mats, "CaskBody", Vector3(0.0, 0.88, 0.0), Vector3(0.98, 0.98, 1.44), "wood_oak_furniture", 1.6, Color(0.90, 0.78, 0.64))
	for hz: float in [-0.44, 0.0, 0.44]:
		BuildingKit._add_vis_box(g, _mats, "Hoop_%d" % int(hz * 100.0), Vector3(0.0, 0.88, hz), Vector3(1.06, 1.06, 0.08), "curb_stone", 1.0, Color(0.30, 0.32, 0.36))
	BuildingKit._add_vis_box(g, _mats, "Spigot", Vector3(0.0, 0.66, 0.78), Vector3(0.10, 0.10, 0.14), "wood_oak_furniture", 0.5, Color(1.25, 1.00, 0.45))

	# Smooth twin cylinders envelope both horizontal cask & timber cradles without sharp corner snags
	for cz_off: float in [-0.34, 0.34]:
		BuildingKit.add_cyl_furniture_col(bld, "%s_CylCol_%d" % [cname, int(cz_off * 100.0)], base + by * Vector3(0.0, 0.72, cz_off), 0.58, 1.46, LAYER_SOLID)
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
	BuildingKit.add_bed(bld, _mats, floor_idx, bname, base, yaw_deg, quilt_tint)
	var by: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	for sx: float in [-0.76, 0.76]:
		for sz: float in [-1.06, 1.06]:
			var p_pos: Vector3 = base + by * Vector3(sx, 1.18, sz)
			BuildingKit.add_floor_prop_box(bld, _mats, floor_idx, "%s_Post_%d_%d" % [bname, int(sx * 10.0), int(sz * 10.0)], p_pos, Vector3(0.09, 2.24, 0.09), "timber_beam_dark", 1.2, Color.WHITE, yaw_deg, true, LAYER_SOLID)
	BuildingKit.add_floor_prop_box(bld, _mats, floor_idx, bname + "_CanopyTop", base + by * Vector3(0.0, 2.34, 0.0), Vector3(1.68, 0.08, 2.28), "awning_red_cream", 1.8, quilt_tint, yaw_deg, true, LAYER_SOLID)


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
	var fg_parent: Node3D = BuildingKit._get_floor_parent(bld, floor_idx)

	var g: Node3D = Node3D.new()
	g.name = aname
	g.position = base
	g.rotation_degrees.y = yaw_deg
	fg_parent.add_child(g)
	_mats.mark_no_batch(g)

	# Compact 0.62m plinth (half-diag 0.438m <= 0.46m cylinder col) + ZERO sharp box colliders!
	BuildingKit._add_vis_box(g, _mats, "Pedestal", Vector3(0.0, 0.27, 0.0), Vector3(0.62, 0.54, 0.62), "wood_oak_furniture", 1.8)
	BuildingKit._add_vis_box(g, _mats, "StandPole", Vector3(0.0, 1.06, 0.0), Vector3(0.14, 1.12, 0.14), "timber_beam_dark", 1.2)
	BuildingKit._add_vis_box(g, _mats, "Cuirass", Vector3(0.0, 1.18, 0.0), Vector3(0.58, 0.68, 0.34), "curb_stone", 1.2, steel_tint)
	BuildingKit._add_vis_box(g, _mats, "Pauldrons", Vector3(0.0, 1.47, 0.0), Vector3(0.72, 0.18, 0.38), "curb_stone", 1.0, steel_tint * 1.06)
	BuildingKit._add_vis_box(g, _mats, "Helm", Vector3(0.0, 1.77, 0.0), Vector3(0.32, 0.34, 0.32), "curb_stone", 1.0, steel_tint * 1.08)
	BuildingKit._add_vis_box(g, _mats, "Plume", Vector3(0.0, 2.01, -0.02), Vector3(0.10, 0.14, 0.24), "awning_red_cream", 0.6, Color(0.95, 0.26, 0.24))

	# Smooth CylinderShape3D (radius=0.46, height=2.08) prevents corner snagging at Armory2FPedestal_1..4
	BuildingKit.add_cyl_furniture_col(bld, aname + "_Col", base + by * Vector3(0.0, 1.04, 0.0), 0.46, 2.08, LAYER_SOLID)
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
	var fg_parent: Node3D = BuildingKit._get_floor_parent(bld, floor_idx)

	var g: Node3D = Node3D.new()
	g.name = rname
	g.position = base
	g.rotation_degrees.y = yaw_deg
	fg_parent.add_child(g)
	_mats.mark_no_batch(g)

	BuildingKit._add_vis_box(g, _mats, "Base", Vector3(0.0, 0.14, 0.0), Vector3(0.60, 0.28, length_m), "timber_beam_dark", 2.0)
	BuildingKit._add_vis_box(g, _mats, "Top", Vector3(0.0, 2.24, 0.0), Vector3(0.60, 0.16, length_m + 0.06), "timber_beam_dark", 2.0)
	for sgn: float in [-1.0, 1.0]:
		BuildingKit._add_vis_box(g, _mats, "Post_%d" % int(sgn), Vector3(0.12, 1.22, sgn * (length_m * 0.5 - 0.15)), Vector3(0.16, 1.88, 0.16), "timber_beam_dark", 1.5)
	BuildingKit._add_vis_box(g, _mats, "CrossRail", Vector3(0.12, 1.66, 0.0), Vector3(0.12, 0.14, length_m - 0.40), "wood_oak_furniture", 2.0)

	var n_wpns: int = maxi(3, int(round(length_m / 0.62)))
	for wi: int in range(n_wpns):
		var wz: float = lerpf(-length_m * 0.38, length_m * 0.38, float(wi) / float(maxi(1, n_wpns - 1)))
		BuildingKit._add_vis_box(g, _mats, "Blade_%d" % wi, Vector3(-0.08, 1.08, wz), Vector3(0.06, 1.22, 0.11), "curb_stone", 0.8, Color(0.92, 0.96, 1.04))
		BuildingKit._add_vis_box(g, _mats, "Guard_%d" % wi, Vector3(-0.08, 1.52, wz), Vector3(0.10, 0.06, 0.32), "wood_oak_furniture", 0.6, Color(1.22, 1.00, 0.48))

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
	var parent_grp: Node3D = BuildingKit.get_wall_parent(bld, wall_side, floor_idx)
	if parent_grp == null:
		parent_grp = BuildingKit._get_floor_parent(bld, floor_idx)

	var g: Node3D = Node3D.new()
	g.name = "Banner_" + hname
	g.position = Vector3(local_pos.x, fy + local_pos.y, local_pos.z)
	g.rotation_degrees.y = yaw_deg
	parent_grp.add_child(g)
	_mats.mark_no_batch(g)

	var bar_y: float = height_m * 0.88
	BuildingKit._add_vis_box(g, _mats, "DryRack", Vector3(0.0, bar_y, 0.0), Vector3(width_m, 0.07, 0.07), "timber_beam_dark", 1.0)
	for sgn_b: float in [-1.0, 1.0]:
		BuildingKit._add_vis_box(g, _mats, "WallBracket_%d" % int(sgn_b), Vector3(sgn_b * width_m * 0.36, bar_y - 0.04, -0.045), Vector3(0.06, 0.06, 0.09), "timber_beam_dark", 0.8)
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
		BuildingKit._add_vis_box(g, _mats, "HerbStalk_%d" % i, Vector3(bx, bar_y - 0.06 - h_len * 0.35, 0.0), Vector3(0.06, h_len * 0.65, 0.06), "grass_terrace_wheat", 0.8, col, 12.0 * float(i))
		BuildingKit._add_vis_box(g, _mats, "HerbHead_%d" % i, Vector3(bx, bar_y - 0.08 - h_len * 0.78, 0.0), Vector3(0.14, h_len * 0.36, 0.14), "grass_terrace_wheat", 0.7, col * 0.96, 20.0 * float(i))


func _add_tea_cafe_table(
	bld: Dictionary,
	floor_idx: int,
	tname: String,
	local_base: Vector3,
	ci: int
) -> void:
	var fy: float = _floor_y(bld, floor_idx)
	var base: Vector3 = Vector3(local_base.x, fy, local_base.z)
	BuildingKit.add_oak_table_set(bld, _mats, floor_idx, tname, base, Vector2(1.42, 0.96), 0.0, false, false)

	# White lace tablecloth runner (+0.02m proud above 0.80m tabletop -> zero ZF2)
	BuildingKit.add_floor_prop_box(bld, _mats, floor_idx, tname + "_LaceCloth", base + Vector3(0.0, 0.82, 0.0), Vector3(1.18, 0.035, 0.76), "sail_cloth_cream", 1.2, Color(1.04, 1.02, 0.98), 0.0, true, LAYER_SOLID)
	BuildingKit.add_floor_prop_box(bld, _mats, floor_idx, tname + "_StandPole", base + Vector3(-0.18, 1.02, 0.0), Vector3(0.05, 0.36, 0.05), "wood_oak_furniture", 0.5, Color(1.22, 0.98, 0.45), 0.0, false)
	BuildingKit.add_floor_prop_box(bld, _mats, floor_idx, tname + "_TierLo", base + Vector3(-0.18, 0.94, 0.0), Vector3(0.34, 0.03, 0.34), "sail_cloth_cream", 0.6, Color(1.04, 1.02, 0.96), 0.0, false)
	BuildingKit.add_floor_prop_box(bld, _mats, floor_idx, tname + "_TierHi", base + Vector3(-0.18, 1.12, 0.0), Vector3(0.24, 0.03, 0.24), "sail_cloth_cream", 0.6, Color(1.04, 1.02, 0.96), 0.0, false)
	BuildingKit.add_floor_prop_box(bld, _mats, floor_idx, tname + "_CakeA", base + Vector3(-0.18, 1.00, 0.06), Vector3(0.11, 0.07, 0.11), "plaster_warm_ochre", 0.5, Color(1.16, 0.86, 0.34), 14.0, false)
	BuildingKit.add_floor_prop_box(bld, _mats, floor_idx, tname + "_CakeB", base + Vector3(-0.18, 1.18, 0.0), Vector3(0.10, 0.07, 0.10), "awning_red_cream", 0.5, Color(1.08, 0.42, 0.36), -12.0, false)
	BuildingKit.add_floor_prop_box(bld, _mats, floor_idx, tname + "_TeaPot", base + Vector3(0.26, 0.92, 0.04), Vector3(0.18, 0.16, 0.18), "roof_slate_blue", 0.6, Color(0.92, 0.98, 1.08), 18.0 * float(ci), false)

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
		BuildingKit._add_vis_box(g, _mats, "ArchPlinth_%d" % int(sgn), Vector3(px, plinth_h * 0.5, 0.0), Vector3(0.34, plinth_h, 0.34), "curb_stone", 1.2)
		BuildingKit._add_vis_box(g, _mats, "ArchPost_%d" % int(sgn), Vector3(px, post_cy, 0.0), Vector3(0.22, post_h, 0.22), "timber_beam_dark", 1.8)
		BuildingKit.add_cyl_furniture_col(bld, "%s_PostCol_%d" % [aname, int(sgn)], local_base + by * Vector3(px, height_m * 0.5, 0.0), 0.18, height_m, LAYER_SOLID)
		BuildingKit.add_pennant_banner(g, _mats, "%s_Banner_%d" % [aname, int(sgn)], Vector3(px, height_m - 1.50, 0.15), 0.44, 0.96, 0.0, banner_style)

	BuildingKit._add_vis_box(g, _mats, "ArchBeam", Vector3(0.0, height_m - 0.12, 0.0), Vector3(span_w + 0.64, 0.22, 0.28), "wood_oak_furniture", 2.4)
	BuildingKit._add_vis_box(g, _mats, "ArchCap", Vector3(0.0, height_m + 0.06, 0.0), Vector3(span_w + 0.84, 0.14, 0.36), "roof_slate_blue", 2.0)
	_add_col_box(bld, aname + "_BeamCol", local_base + by * Vector3(0.0, height_m - 0.03, 0.0), Vector3(span_w + 0.84, 0.36, 0.38), yaw_deg, LAYER_SOLID)

	# 3 Hanging Brass Windbells along beam underside
	for bi: int in range(-1, 2):
		var bx: float = float(bi) * (span_w * 0.26)
		var pend: Node3D = Node3D.new()
		pend.name = "%s_Windbell_%d" % [aname, bi + 1]
		pend.position = Vector3(bx, height_m - 0.24, 0.0)
		g.add_child(pend)
		_mats.mark_no_batch(pend)
		BuildingKit._add_vis_box(pend, _mats, "Cord", Vector3(0.0, -0.11, 0.0), Vector3(0.03, 0.22, 0.03), "timber_beam_dark", 0.6)
		BuildingKit._add_vis_box(pend, _mats, "BellCup", Vector3(0.0, -0.27, 0.0), Vector3(0.14, 0.14, 0.14), "wood_oak_furniture", 0.6, Color(1.24, 1.00, 0.46))
		BuildingKit._add_vis_box(pend, _mats, "TagSlip", Vector3(0.0, -0.45, 0.0), Vector3(0.07, 0.22, 0.02), banner_style if banner_style == "teal_festival" else "awning_teal_gold", 0.5)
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
		BuildingKit._add_vis_box(g, _mats, "BenchLeg_%d" % int(sx * 10.0), Vector3(sx, 0.21, 0.0), Vector3(0.18, 0.42, 0.48), "curb_stone", 1.2)
	BuildingKit._add_vis_box(g, _mats, "BenchSeat", Vector3(0.0, 0.45, 0.0), Vector3(1.66, 0.08, 0.54), "wood_oak_furniture", 1.8)
	BuildingKit._add_vis_box(g, _mats, "BenchBack", Vector3(0.0, 0.78, -0.22), Vector3(1.60, 0.34, 0.09), "wood_oak_furniture", 1.8)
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

	BuildingKit._add_vis_box(g, _mats, "PostPlinth", Vector3(0.0, 0.16, 0.0), Vector3(0.32, 0.32, 0.32), "curb_stone", 1.2)
	BuildingKit._add_vis_box(g, _mats, "PostShaft", Vector3(0.0, 1.38, 0.0), Vector3(0.14, 2.12, 0.14), "timber_beam_dark", 1.6)
	BuildingKit._add_vis_box(g, _mats, "PostCap", Vector3(0.0, 2.48, 0.0), Vector3(0.28, 0.08, 0.28), "timber_beam_dark", 1.0)
	Prop3DLib.add_3d_lantern(g, _mats, "Lantern", Vector3(0.0, 2.52, 0.0), 0.36, 0.46, 1.95, false)
	BuildingKit.add_cyl_furniture_col(bld, lname + "_Col", local_base + Vector3(0.0, 1.26, 0.0), 0.22, 2.52, LAYER_SOLID)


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

	BuildingKit._add_vis_box(g, _mats, "ParasolPole", Vector3(0.0, 1.24, 0.0), Vector3(0.11, 2.48, 0.11), "timber_beam_dark", 1.5)
	BuildingKit._add_vis_box(g, _mats, "ParasolCanopyLo", Vector3(0.0, 2.38, 0.0), Vector3(2.30, 0.16, 2.30), canopy_tex, 2.0, canopy_tint, 15.0)
	BuildingKit._add_vis_box(g, _mats, "ParasolCanopyHi", Vector3(0.0, 2.58, 0.0), Vector3(1.36, 0.22, 1.36), canopy_tex, 1.6, canopy_tint, 15.0)
	BuildingKit._add_vis_box(g, _mats, "ParasolFinial", Vector3(0.0, 2.75, 0.0), Vector3(0.16, 0.14, 0.16), "wood_oak_furniture", 0.6, Color(1.22, 0.98, 0.44))
	# Slender pole cylinder near player height + canopy OBB above head height
	BuildingKit.add_cyl_furniture_col(bld, pname + "_PoleCol", local_base + Vector3(0.0, 1.24, 0.0), 0.14, 2.48, LAYER_SOLID)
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

	BuildingKit._add_vis_box(g, _mats, "Pedestal", Vector3(0.0, 0.42, 0.0), Vector3(0.76, 0.84, 0.76), "curb_stone", 1.8)
	BuildingKit._add_vis_box(g, _mats, "BrassPan", Vector3(0.0, 0.90, 0.0), Vector3(0.62, 0.12, 0.62), "wood_oak_furniture", 1.2, Color(1.20, 0.96, 0.44))
	BuildingKit._add_vis_box(g, _mats, "GlassVessel", Vector3(0.0, 1.26, 0.0), Vector3(0.42, 0.58, 0.42), "plaster_sage_trim", 0.9, Color(0.46, 1.08, 0.82), 22.0, false, false, 0.72)
	BuildingKit._add_vis_box(g, _mats, "CopperNeck", Vector3(0.0, 1.66, 0.0), Vector3(0.18, 0.24, 0.18), "wood_oak_furniture", 0.8, Color(1.06, 0.64, 0.40))
	BuildingKit.add_cyl_furniture_col(bld, dname + "_Col", local_base + Vector3(0.0, 0.90, 0.0), 0.56, 1.80, LAYER_SOLID)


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
	BuildingKit._add_vis_box(rooftop_grp, _mats, tname + "_WalkTile", Vector3(center_base.x, cy, center_base.z), Vector3(size_xz.x, tile_h, size_xz.y), tex_key, 1.8, tint)
	if walk_body != null:
		BuildingKit._add_col_shape(walk_body, tname + "_WalkCol", Vector3(center_base.x, cy, center_base.z), Vector3(size_xz.x, tile_h, size_xz.y))


func _add_rooftop_stepping_path(
	bld: Dictionary,
	pname: String,
	pts_xz: Array,
	step_size: Vector2,
	y_base: float
) -> void:
	for i: int in range(pts_xz.size()):
		var pt: Vector2 = pts_xz[i] as Vector2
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
	BuildingKit._add_vis_box(g, _mats, "AxleBeam", Vector3(0.0, 0.22, 0.0), Vector3(0.76, 0.08, 0.12), "timber_beam_dark", 1.2)
	for sgn_z: float in [-1.0, 1.0]:
		var wz: float = sgn_z * 0.38
		BuildingKit._add_vis_box(g, _mats, "Wheel_%d" % int(sgn_z), Vector3(0.0, 0.25, wz), Vector3(0.50, 0.50, 0.08), "wood_oak_furniture", 1.2, Color(0.88, 0.72, 0.54))
		BuildingKit._add_vis_box(g, _mats, "WheelHub_%d" % int(sgn_z), Vector3(0.0, 0.25, wz), Vector3(0.14, 0.14, 0.14), "wood_oak_furniture", 0.8, Color(1.22, 0.98, 0.44))
	BuildingKit._add_vis_box(g, _mats, "CartBed", Vector3(0.0, 0.51, 0.0), Vector3(0.94, 0.12, 0.62), "wood_oak_furniture", 1.5)
	BuildingKit._add_vis_box(g, _mats, "CartTrayRim", Vector3(0.0, 0.60, 0.0), Vector3(1.02, 0.06, 0.70), "timber_beam_dark", 1.4)
	BuildingKit._add_vis_box(g, _mats, "HandleBar", Vector3(0.58, 0.66, 0.0), Vector3(0.08, 0.08, 0.56), "timber_beam_dark", 1.0)
	for sz_h: float in [-0.24, 0.24]:
		BuildingKit._add_vis_box(g, _mats, "HandleArm_%d" % int(sz_h * 100.0), Vector3(0.52, 0.62, sz_h), Vector3(0.14, 0.06, 0.06), "timber_beam_dark", 0.8)
	for sx_p: float in [-0.42, 0.42]:
		for sz_p: float in [-0.26, 0.26]:
			BuildingKit._add_vis_box(g, _mats, "CanopyPost_%d_%d" % [int(sx_p * 100.0), int(sz_p * 100.0)], Vector3(sx_p, 1.055, sz_p), Vector3(0.06, 0.85, 0.06), "timber_beam_dark", 1.2)
	BuildingKit._add_vis_box(g, _mats, "CartCanopyRoof", Vector3(0.0, 1.55, 0.0), Vector3(1.14, 0.14, 0.82), "awning_red_cream", 1.6, Color(1.04, 0.98, 0.94))
	BuildingKit._add_vis_box(g, _mats, "CartCanopyPeak", Vector3(0.0, 1.67, 0.0), Vector3(0.68, 0.10, 0.52), "awning_red_cream", 1.2, Color(1.06, 0.96, 0.90))
	BuildingKit._add_vis_box(g, _mats, "TeaKettle", Vector3(0.18, 0.74, 0.0), Vector3(0.22, 0.22, 0.22), "roof_slate_blue", 0.7, Color(0.96, 1.02, 1.12))
	BuildingKit._add_vis_box(g, _mats, "PastryPlatter", Vector3(-0.22, 0.67, 0.0), Vector3(0.34, 0.08, 0.28), "plaster_warm_ochre", 0.8, Color(1.12, 0.88, 0.44))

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
		BuildingKit._add_vis_box(g, _mats, "TrellisPlinth_%d" % int(sgn), Vector3(px, plinth_h * 0.5, 0.0), Vector3(0.28, plinth_h, 0.66), "curb_stone", 1.4)
		for sz_l: float in [-0.22, 0.22]:
			BuildingKit._add_vis_box(g, _mats, "TrellisPost_%d_%d" % [int(sgn), int(sz_l * 100.0)], Vector3(px, post_cy, sz_l), Vector3(0.12, post_h, 0.12), "timber_beam_dark", 1.6)
		for bi: int in range(3):
			var by_r: float = plinth_h + 0.48 + float(bi) * 0.58
			BuildingKit._add_vis_box(g, _mats, "TrellisRung_%d_%d" % [int(sgn), bi], Vector3(px, by_r, 0.0), Vector3(0.06, 0.08, 0.34), "wood_oak_furniture", 1.2)
		BuildingKit.add_cyl_furniture_col(bld, "%s_FrameCol_%d" % [tname, int(sgn)], local_base + by * Vector3(px, height_m * 0.5, 0.0), 0.36, height_m, LAYER_SOLID)
		BuildingKit._add_vis_box(g, _mats, "VineDrapeSide_%d" % int(sgn), Vector3(px, height_m * 0.52, 0.0), Vector3(0.32, height_m * 0.64, 0.64), "grass_terrace_wheat", 0.9, Color(0.42, 0.78, 0.36))
		BuildingKit._add_vis_box(g, _mats, "BloomClusterSide_%d" % int(sgn), Vector3(px, height_m * 0.62, 0.0), Vector3(0.38, 0.44, 0.48), "awning_red_cream", 0.8, bloom_tint)

	BuildingKit._add_vis_box(g, _mats, "TrellisTopFrame", Vector3(0.0, height_m - 0.14, 0.0), Vector3(span_w + 0.52, 0.16, 0.64), "wood_oak_furniture", 2.0)
	for ri: int in range(5):
		var rx: float = lerpf(-half_span * 0.86, half_span * 0.86, float(ri) / 4.0)
		BuildingKit._add_vis_box(g, _mats, "TrellisRafter_%d" % ri, Vector3(rx, height_m - 0.01, 0.0), Vector3(0.11, 0.10, 0.84), "timber_beam_dark", 1.4)
	BuildingKit._add_vis_box(g, _mats, "VineDrapeTop", Vector3(0.0, height_m + 0.10, 0.0), Vector3(span_w + 0.24, 0.16, 0.68), "grass_terrace_wheat", 1.0, Color(0.44, 0.80, 0.38))
	BuildingKit._add_vis_box(g, _mats, "BloomCrownTop", Vector3(0.0, height_m + 0.20, 0.0), Vector3(span_w * 0.78, 0.14, 0.46), "awning_red_cream", 0.9, bloom_tint)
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

	BuildingKit._add_vis_box(g, _mats, "StoneCurbOuter", Vector3(0.0, 0.17, 0.0), Vector3(2.10, 0.34, 2.10), "stone_foundation", 2.0)
	BuildingKit._add_vis_box(g, _mats, "StoneCurbInner", Vector3(0.0, 0.43, 0.0), Vector3(1.56, 0.18, 1.56), "curb_stone", 1.8, Color(1.03, 1.00, 0.95), 45.0)
	BuildingKit._add_vis_box(g, _mats, "HerbBedSoil", Vector3(0.0, 0.55, 0.0), Vector3(1.26, 0.06, 1.26), "dirt_path_moss", 1.4, Color(0.54, 0.44, 0.32), 45.0)
	for sx: float in [-0.40, 0.40]:
		for sz: float in [-0.40, 0.40]:
			Prop3DLib.add_3d_potted_plant(g, _mats, "%s_Herb_%d_%d" % [hname, int(sx * 10.0), int(sz * 10.0)], Vector3(sx, 0.58, sz), 0.68, (sx + sz) * 45.0)
	BuildingKit._add_vis_box(g, _mats, "ObeliskBase", Vector3(0.0, 0.70, 0.0), Vector3(0.42, 0.24, 0.42), "curb_stone", 1.0)
	BuildingKit._add_vis_box(g, _mats, "EmeraldCrystal", Vector3(0.0, 1.01, 0.0), Vector3(0.24, 0.38, 0.24), "plaster_sage_trim", 0.6, Color(0.46, 1.12, 0.84), 45.0, false, false, 1.20)
	BuildingKit._add_vis_box(g, _mats, "CapFinial", Vector3(0.0, 1.25, 0.0), Vector3(0.30, 0.10, 0.30), "wood_oak_furniture", 0.6, Color(1.22, 0.98, 0.44))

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
	BuildingKit.add_cyl_furniture_col(bld, hname + "_CoreCol", local_base + Vector3(0.0, 0.66, 0.0), 1.02, 1.32, LAYER_SOLID)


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
	mats: Materials,
	turf_y: float,
	seed_val: int,
	target_count: int = 52,
	extra_rects: Array = [],
	npc_list: Array = [],
	interact_list: Array = []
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
	for er_v: Variant in extra_rects:
		if er_v is Rect2:
			excl.append(er_v as Rect2)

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
