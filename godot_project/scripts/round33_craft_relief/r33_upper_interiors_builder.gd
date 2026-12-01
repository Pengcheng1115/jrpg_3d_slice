extends Node
class_name R33UpperInteriorsBuilder

## Round 33 Upper / Crown District In-Place Seamless Multi-Floor & Rooftop Builder:
## Builds unified in-place 2-floor buildings (plus walkable rooftop terraces &
## exterior staircases) via R33BuildingKit.build_in_place_building(...):
##   - Full 3D facade relief craft (guild / chapel / mayor) + lower_wall_tex masonry ground floors
##   - Floor-bound exterior stairs (attach_floor_idx 0/1) & rooftop landings parented under rooftop_grp (zero floating during 1F cutaway)
##   - Tall 1F central pillars registered in bld["occluder_nodes"] for 3A stage cutaway LOS fading
##   - Sealed < 0.90m exterior wall-to-stair crevices via R33Kit.seal_wall_stair_crevice
##   1. guild_hall      (45, 18, 16), 24x9.2x18m — 1F Sand-Table & Bounty Board,
##      2F Royal Circular Library, East Exterior Staircases & 2F Balcony,
##      Walkable Rooftop Strategic Lookout Terrace (y_local = +9.2m).
##   2. windbell_chapel (0, 24, -7.5), 24x10.0x18m — 1F Stained-Glass Nave,
##      Clara Altar, Stone-Column Swaying Brass Windbells, Cylinder-collided
##      Braziers & Candelabras, 2F Twin-Tower Pipe Organ & Rose Window.
##   3. mayor_manor     (-45, 18, 12), 22x8.8x16m — 1F Civic Council Hall & Defense
##      Map (Morris remains outdoors at Fountain Plaza with locked [1,0,2,1] lines),
##      2F Mayor Study, Hearth & Archives, West Exterior Staircases & 2F Balcony,
##      Walkable Rooftop Rose Garden (y_local = +8.8m).

const UPPER_IDS: Array[String] = ["guild_hall", "windbell_chapel", "mayor_manor"]
const R33Kit = preload("res://scripts/round33_craft_relief/r33_building_kit.gd")
const R33Mats = preload("res://scripts/round33_craft_relief/r33_materials.gd")
const R33Mid = preload("res://scripts/round33_craft_relief/r33_mid_interiors_builder.gd")

const LAYER_WALKABLE: int = 1
const LAYER_SOLID: int = 2
const LAYER_GUARDRAIL: int = 32

var _world_parent: Node3D = null
var _mats: R33Mats = null
var _contract: Dictionary = {}

var _buildings: Array[Dictionary] = []
var _npc_anchors: Array[Dictionary] = []
var _shop_anchors: Array[Dictionary] = []
var _interact_anchors: Array[Dictionary] = []
var _audit_items: Array[Dictionary] = []
var _sway_bells: Array[Dictionary] = []
var _gimbal_rings: Array[Dictionary] = []
var _anim_t: float = 0.0


func setup(
	p_world_parent: Node3D,
	p_int_or_mats: Variant,
	p_mats_or_contract: Variant = {},
	p_contract: Dictionary = {}
) -> void:
	_world_parent = p_world_parent
	if p_int_or_mats is Node3D:
		_mats = p_mats_or_contract as R33Mats
		_contract = p_contract
	else:
		_mats = p_int_or_mats as R33Mats
		_contract = p_mats_or_contract as Dictionary if p_mats_or_contract is Dictionary else {}


func build_all() -> void:
	for bld: Dictionary in _buildings:
		var r: Node3D = bld.get("root", null) as Node3D
		if r != null and is_instance_valid(r):
			r.queue_free()
	_buildings.clear()
	_npc_anchors.clear()
	_shop_anchors.clear()
	_interact_anchors.clear()
	_audit_items.clear()
	_sway_bells.clear()
	_gimbal_rings.clear()
	_anim_t = 0.0

	if _world_parent == null or _mats == null:
		return

	_build_guild_hall()
	_build_windbell_chapel()
	_build_mayor_manor()


func get_buildings() -> Array[Dictionary]:
	return _buildings.duplicate()


func get_npc_anchors() -> Array[Dictionary]:
	return _npc_anchors.duplicate(true)


func get_shop_anchors() -> Array[Dictionary]:
	return _shop_anchors.duplicate(true)


func get_interact_anchors() -> Array[Dictionary]:
	return _interact_anchors.duplicate(true)


func get_audit_items() -> Array[Dictionary]:
	return _audit_items.duplicate(true)


func step_animations(dt: float) -> void:
	_anim_t += clampf(dt, 0.0, 0.1)
	for bell_item in _sway_bells:
		var item: Dictionary = bell_item as Dictionary
		var pivot: Node3D = item.get("pivot", null) as Node3D
		if pivot == null or not is_instance_valid(pivot):
			continue
		var speed: float = float(item.get("speed", 1.75))
		var phase: float = float(item.get("phase", 0.0))
		var amp: float = float(item.get("amp", 0.075))
		pivot.rotation.z = sin(_anim_t * speed + phase) * amp
		pivot.rotation.x = cos(_anim_t * (speed * 0.72) + phase * 1.3) * (amp * 0.45)

	for gr in _gimbal_rings:
		var gd: Dictionary = gr as Dictionary
		var ring_n: Node3D = gd.get("node", null) as Node3D
		if ring_n != null and is_instance_valid(ring_n):
			ring_n.rotation.y = wrapf(_anim_t * float(gd.get("speed", 0.32)), 0.0, TAU)


# ===========================================================================
# Contract, Transform & Registration Helpers
# ===========================================================================
func _get_contract_building(bid: String) -> Dictionary:
	var buildings_v: Variant = _contract.get("buildings", {})
	if buildings_v is Dictionary:
		var bmap: Dictionary = buildings_v as Dictionary
		if bmap.has(bid) and bmap[bid] is Dictionary:
			return bmap[bid] as Dictionary
		for key_v in bmap.keys():
			var entry_v: Variant = bmap[key_v]
			if entry_v is Dictionary:
				var entry: Dictionary = entry_v as Dictionary
				if str(entry.get("id", "")) == bid:
					return entry
	elif buildings_v is Array:
		for item_v in buildings_v as Array:
			if item_v is Dictionary:
				var entry: Dictionary = item_v as Dictionary
				if str(entry.get("id", "")) == bid:
					return entry
	return {}


func _vec3_from_var(v: Variant, fallback: Vector3) -> Vector3:
	if v is Vector3:
		return v as Vector3
	if v is Array:
		var arr: Array = v as Array
		if arr.size() >= 3:
			return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return fallback


func _vec2_from_var(v: Variant, fallback: Vector2) -> Vector2:
	if v is Vector2:
		return v as Vector2
	if v is Array:
		var arr: Array = v as Array
		if arr.size() >= 2:
			return Vector2(float(arr[0]), float(arr[1]))
	return fallback


func _bld_floor_y(bld: Dictionary, floor_idx: int) -> float:
	if floor_idx >= 2 and bool(bld.get("has_rooftop_garden", false)):
		return float(bld.get("rooftop_y_local", bld.get("total_h", 8.8)))
	var floors_v: Variant = bld.get("floors", [])
	if floors_v is Array:
		for fv in floors_v as Array:
			if fv is Dictionary:
				var fd: Dictionary = fv as Dictionary
				if int(fd.get("idx", 0)) == floor_idx:
					return float(fd.get("y_local", 0.0))
	return 0.0


func _bld_world_pos(bld: Dictionary, local_pos: Vector3) -> Vector3:
	var l2w: Callable = bld["local_to_world"] as Callable
	return l2w.call(local_pos) as Vector3


func _record_audit(
	bld: Dictionary,
	floor_idx: int,
	id_str: String,
	name_zh: String,
	local_base: Vector3,
	size_v: Vector3,
	kind: String = "interior_prop",
	explicit_floor_y_local: float = -9999.0
) -> void:
	var fc: Vector3 = bld.get("floor_center", Vector3.ZERO) as Vector3
	var fy_l: float = explicit_floor_y_local if explicit_floor_y_local > -900.0 else _bld_floor_y(bld, floor_idx)
	_audit_items.append({
		"id": id_str,
		"name_zh": name_zh,
		"category": kind,
		"kind": kind,
		"space": str(bld.get("id", "")),
		"building_id": str(bld.get("id", "")),
		"floor_idx": floor_idx,
		"floor_y": fc.y + fy_l,
		"pos": _bld_world_pos(bld, local_base),
		"size": size_v,
		"yaw": float(bld.get("yaw_deg", 0.0)),
	})


func _register_building(bld: Dictionary) -> void:
	_buildings.append(bld)
	for aud_v in bld.get("audit_items", []):
		if aud_v is Dictionary:
			_audit_items.append(aud_v as Dictionary)


func _add_npc(
	bld: Dictionary,
	floor_idx: int,
	npc_id: String,
	name_zh: String,
	char_key: String,
	local_pos: Vector3,
	local_yaw_deg: float,
	service: String,
	lines: Array[String]
) -> void:
	var bid: String = str(bld.get("id", ""))
	var bld_yaw: float = float(bld.get("yaw_deg", 0.0))
	_npc_anchors.append({
		"id": npc_id,
		"name": name_zh,
		"char_key": char_key,
		"space": bid,
		"building_id": bid,
		"floor_idx": floor_idx,
		"pos": _bld_world_pos(bld, local_pos),
		"yaw": wrapf(local_yaw_deg + bld_yaw, -180.0, 180.0),
		"service": service,
		"lines": lines,
	})


func _add_interact(
	bld: Dictionary,
	floor_idx: int,
	anchor_id: String,
	label_zh: String,
	kind: String,
	service: String,
	local_pos: Vector3,
	radius_m: float,
	lines: Array[String]
) -> void:
	var bid: String = str(bld.get("id", ""))
	_interact_anchors.append({
		"id": anchor_id,
		"label": label_zh,
		"kind": kind,
		"service": service,
		"space": bid,
		"building_id": bid,
		"floor_idx": floor_idx,
		"pos": _bld_world_pos(bld, local_pos),
		"radius": radius_m,
		"lines": lines,
	})


func _floor_group(bld: Dictionary, floor_idx: int) -> Node3D:
	if floor_idx >= 2 and bool(bld.get("has_rooftop_garden", false)):
		var rtg: Node3D = bld.get("rooftop_grp", null) as Node3D
		if rtg != null:
			return rtg
	var fgs_v: Variant = bld.get("floor_groups", {})
	if fgs_v is Dictionary:
		var fgs: Dictionary = fgs_v as Dictionary
		if fgs.has(floor_idx) and fgs[floor_idx] is Node3D:
			return fgs[floor_idx] as Node3D
	return bld.get("root", null) as Node3D


func _solid_body(bld: Dictionary) -> StaticBody3D:
	return bld.get("solid_body", null) as StaticBody3D


func _rail_body(bld: Dictionary) -> StaticBody3D:
	return bld.get("rail_body", null) as StaticBody3D


func _walk_body(bld: Dictionary) -> StaticBody3D:
	return bld.get("walk_body", null) as StaticBody3D


# ===========================================================================
# Shared Architectural, Cylinder-Collider & Rooftop Helpers (Zero ZF2 / COL2 / SF)
# ===========================================================================
func _has_existing_rail_near(bld: Dictionary, local_pos: Vector3, max_dist: float = 0.65) -> bool:
	var rb: StaticBody3D = _rail_body(bld)
	if rb == null:
		return false
	for ch in rb.get_children():
		if ch is CollisionShape3D:
			var cs: CollisionShape3D = ch as CollisionShape3D
			var d: Vector2 = Vector2(cs.position.x - local_pos.x, cs.position.z - local_pos.z)
			if absf(cs.position.y - local_pos.y) < 1.3 and d.length() <= max_dist:
				return true
	return false


func _add_balcony_rail_segment(
	bld: Dictionary,
	floor_idx: int,
	rname: String,
	p0: Vector3,
	p1: Vector3,
	rail_tex: String = "wood_oak_furniture",
	tint: Color = Color(0.95, 0.90, 0.84)
) -> void:
	var span: Vector3 = p1 - p0
	var length: float = Vector2(span.x, span.z).length()
	if length < 0.35:
		return
	var mid: Vector3 = (p0 + p1) * 0.5
	if _has_existing_rail_near(bld, mid + Vector3(0.0, 0.50, 0.0), 0.70):
		return
	var yaw_deg: float = rad_to_deg(atan2(span.z, span.x))
	R33Kit.add_floor_prop_box(
		bld, _mats, floor_idx, rname + "_Shoe",
		mid + Vector3(0.0, 0.04, 0.0), Vector3(length, 0.08, 0.14),
		rail_tex, 1.4, tint, -yaw_deg, true, R33Kit.LAYER_GUARDRAIL
	)
	R33Kit.add_floor_prop_box(
		bld, _mats, floor_idx, rname + "_Handrail",
		mid + Vector3(0.0, 0.96, 0.0), Vector3(length, 0.10, 0.16),
		rail_tex, 1.4, tint, -yaw_deg, false
	)
	var post_cnt: int = maxi(2, int(round(length / 0.85)) + 1)
	var dir: Vector3 = span / length
	for i in range(post_cnt):
		var t: float = float(i) / float(maxi(1, post_cnt - 1))
		var p_pos: Vector3 = p0 + dir * (0.08 + t * maxf(0.02, length - 0.16))
		var pw: float = 0.12 if (i == 0 or i == post_cnt - 1) else 0.08
		R33Kit.add_floor_prop_box(
			bld, _mats, floor_idx, "%s_Post_%d" % [rname, i],
			p_pos + Vector3(0.0, 0.495, 0.0), Vector3(pw, 0.81, pw),
			rail_tex, 1.2, tint.darkened(0.08), -yaw_deg, false
		)
	var rb: StaticBody3D = _rail_body(bld)
	if rb != null:
		R33Kit._add_col_shape(
			rb, rname + "_GuardCol",
			mid + Vector3(0.0, 0.55, 0.0), Vector3(length, 1.08, 0.22), Vector3(0.0, -yaw_deg, 0.0)
		)


func _add_atrium_guardrails(
	bld: Dictionary,
	floor_idx: int,
	prefix: String,
	rect_xz: Rect2,
	rail_tex: String = "wood_oak_furniture"
) -> void:
	var fy: float = _bld_floor_y(bld, floor_idx)
	var m: float = 0.12
	var x0: float = rect_xz.position.x - m
	var x1: float = rect_xz.position.x + rect_xz.size.x + m
	var z0: float = rect_xz.position.y - m
	var z1: float = rect_xz.position.y + rect_xz.size.y + m
	_add_balcony_rail_segment(bld, floor_idx, prefix + "_N", Vector3(x0, fy, z0), Vector3(x1, fy, z0), rail_tex)
	_add_balcony_rail_segment(bld, floor_idx, prefix + "_S", Vector3(x0, fy, z1), Vector3(x1, fy, z1), rail_tex)
	_add_balcony_rail_segment(bld, floor_idx, prefix + "_W", Vector3(x0, fy, z0 + 0.10), Vector3(x0, fy, z1 - 0.10), rail_tex)
	_add_balcony_rail_segment(bld, floor_idx, prefix + "_E", Vector3(x1, fy, z0 + 0.10), Vector3(x1, fy, z1 - 0.10), rail_tex)


func _add_stair_well_guardrails(
	bld: Dictionary,
	floor_idx: int,
	prefix: String,
	open_rect: Rect2,
	entry_side: String,
	rail_tex: String = "wood_oak_furniture"
) -> void:
	var fy: float = _bld_floor_y(bld, floor_idx)
	var m: float = 0.12
	var x0: float = open_rect.position.x - m
	var x1: float = open_rect.position.x + open_rect.size.x + m
	var z0: float = open_rect.position.y - m
	var z1: float = open_rect.position.y + open_rect.size.y + m
	if entry_side != "north":
		_add_balcony_rail_segment(bld, floor_idx, prefix + "_N", Vector3(x0, fy, z0), Vector3(x1, fy, z0), rail_tex)
	if entry_side != "south":
		_add_balcony_rail_segment(bld, floor_idx, prefix + "_S", Vector3(x0, fy, z1), Vector3(x1, fy, z1), rail_tex)
	if entry_side != "west":
		_add_balcony_rail_segment(bld, floor_idx, prefix + "_W", Vector3(x0, fy, z0 + 0.10), Vector3(x0, fy, z1 - 0.10), rail_tex)
	if entry_side != "east":
		_add_balcony_rail_segment(bld, floor_idx, prefix + "_E", Vector3(x1, fy, z0 + 0.10), Vector3(x1, fy, z1 - 0.10), rail_tex)


func _add_split_column(
	bld: Dictionary,
	floor_idx: int,
	cname: String,
	base_pos: Vector3,
	height_m: float,
	radius_m: float,
	shaft_tex: String,
	cap_tex: String = "curb_stone",
	tint: Color = Color.WHITE
) -> void:
	var fg: Node3D = _floor_group(bld, floor_idx)
	if fg == null:
		return
	var base_h: float = 0.24
	var cap_h: float = 0.22
	var shaft_h: float = maxf(0.50, height_m - base_h - cap_h)
	var pw: float = radius_m * 2.35

	var col_root: Node3D = Node3D.new()
	col_root.name = cname
	col_root.position = base_pos
	fg.add_child(col_root)
	_mats.mark_no_batch(col_root)

	R33Kit._add_vis_box(
		col_root, _mats, cname + "_Plinth",
		Vector3(0.0, base_h * 0.5, 0.0),
		Vector3(pw, base_h, pw), cap_tex, 1.2, tint, 0.0
	)
	var mi: MeshInstance3D = _mats.add_cylinder_pillar(
		col_root, cname + "_Shaft",
		Vector3(0.0, base_h + 0.01, 0.0),
		radius_m, shaft_h - 0.02, shaft_tex, 12, 2.2, tint, false, R33Kit.LAYER_SOLID, false
	)
	if mi != null:
		_mats.mark_no_batch(mi)
	R33Kit._add_vis_box(
		col_root, _mats, cname + "_Cap",
		Vector3(0.0, base_h + shaft_h + cap_h * 0.5, 0.0),
		Vector3(pw, cap_h, pw), cap_tex, 1.2, tint, 0.0
	)
	R33Kit.add_cyl_furniture_col(
		bld, cname + "_CylCol",
		base_pos + Vector3(0.0, height_m * 0.5, 0.0),
		radius_m * 1.18, height_m, R33Kit.LAYER_SOLID
	)
	if floor_idx == 0 and height_m >= 3.5:
		var half_w_lim: float = float(bld.get("width", 24.0)) * 0.42
		if absf(base_pos.x) < half_w_lim:
			if not bld.has("occluder_nodes"):
				var new_occ: Array[Node3D] = []
				bld["occluder_nodes"] = new_occ
			var occ_v: Variant = bld.get("occluder_nodes", null)
			if occ_v is Array:
				(occ_v as Array).append(col_root)


func _add_rooftop_stair_landing(
	bld: Dictionary,
	lname: String,
	side: String,
	s_min: float,
	s_max: float,
	depth_m: float
) -> void:
	## Attaches a cantilevered timber-corbel rooftop landing platform connecting an
	## exterior 2F->Rooftop staircase cleanly into the rooftop terrace opening (0 ZF2, 0 COL2).
	## Parented under rooftop_grp (falling back to ext_floor_groups[2]) so it fades cleanly during 1F/2F cutaway.
	var ext_grp: Node3D = bld.get("rooftop_grp", null) as Node3D
	if ext_grp == null:
		var eg_v: Variant = bld.get("ext_floor_groups", {})
		if eg_v is Dictionary:
			var eg: Dictionary = eg_v as Dictionary
			if eg.has(2) and eg[2] is Node3D:
				ext_grp = eg[2] as Node3D
			elif eg.has(1) and eg[1] is Node3D:
				ext_grp = eg[1] as Node3D
	if ext_grp == null:
		ext_grp = bld.get("ext_decor_grp", null) as Node3D
	if ext_grp == null:
		return
	var W: float = float(bld.get("width", 22.0))
	var D: float = float(bld.get("depth", 16.0))
	var total_h: float = float(bld.get("total_h", 8.8))
	var rb: StaticBody3D = _rail_body(bld)
	var rh: float = 0.95
	var post_cy: float = total_h + rh * 0.5 - 0.015
	var post_h: float = rh + 0.09  # spans [total_h - 0.06, total_h + rh + 0.03]

	var root: Node3D = Node3D.new()
	root.name = lname
	ext_grp.add_child(root)
	_mats.mark_no_batch(root)

	if side == "north" or side == "south":
		var sgn_z: float = 1.0 if side == "south" else -1.0
		var slab_edge_z: float = sgn_z * (D * 0.5 + 0.22)
		var inner_z: float = slab_edge_z + sgn_z * 0.028
		var outer_z: float = sgn_z * (D * 0.5 + depth_m + 0.03)
		var span_z: float = absf(outer_z - inner_z)
		var cz: float = (inner_z + outer_z) * 0.5
		var cx: float = (s_min + s_max) * 0.5
		var span_x: float = s_max - s_min

		R33Kit._add_vis_box(root, _mats, "LandingDeck", Vector3(cx, total_h - 0.09, cz), Vector3(span_x, 0.18, span_z), "wood_planks_oak", 2.0)
		R33Kit._add_col_shape(_walk_body(bld), lname + "_WalkCol", Vector3(cx, total_h - 0.09, (slab_edge_z + outer_z - sgn_z * 0.18) * 0.5), Vector3(span_x + 0.20, 0.18, absf(outer_z - slab_edge_z) + 0.24))
		R33Kit._add_vis_box(root, _mats, "LandingDeckSaddle", Vector3(cx, total_h + 0.015, slab_edge_z), Vector3(span_x - 0.16, 0.03, 0.28), "wood_oak_furniture", 1.4)

		var wall_z: float = sgn_z * (D * 0.5)
		var led_cz: float = (inner_z + sgn_z * 0.04 + outer_z - sgn_z * 0.04) * 0.5
		var led_d: float = maxf(0.4, absf(outer_z - inner_z) - 0.08)
		for gx in [s_min + 0.28, s_max - 0.28]:
			R33Kit._add_vis_box(root, _mats, "Ledger_%.1f" % gx, Vector3(gx, total_h - 0.24, led_cz), Vector3(0.18, 0.18, led_d), "timber_beam_dark", 1.8)
			var brace: MeshInstance3D = R33Kit._add_vis_box(root, _mats, "Corbel_%.1f" % gx, Vector3(gx, total_h - 0.72, wall_z + sgn_z * (span_z * 0.45)), Vector3(0.12, 0.16, span_z * 1.15), "timber_beam_dark", 1.8)
			brace.rotation_degrees.x = -sgn_z * 36.0
			R33Kit._add_col_shape(_solid_body(bld), "%s_CorbelCol_%.1f" % [lname, gx], Vector3(gx, total_h - 0.52, cz), Vector3(0.24, 0.68, span_z))

		# Outer edge + East end guardrails (West end s_min stays open for 2F->RF stair top)
		var oz_rail: float = outer_z - sgn_z * 0.14
		var wx_rail: float = s_min + 0.14
		var ex_rail: float = s_max - 0.14
		R33Kit._add_vis_box(root, _mats, "OuterPostW", Vector3(wx_rail, post_cy, oz_rail), Vector3(0.20, post_h, 0.20), "timber_beam_dark", 1.2)
		R33Kit._add_vis_box(root, _mats, "OuterPostE", Vector3(ex_rail, post_cy, oz_rail), Vector3(0.20, post_h, 0.20), "timber_beam_dark", 1.2)
		var o_len_x: float = maxf(0.4, (ex_rail - wx_rail) - 0.12)
		R33Kit._add_vis_box(root, _mats, "LandingHandrailOuter", Vector3(cx, total_h + rh - 0.05, oz_rail), Vector3(o_len_x, 0.08, 0.08), "wood_oak_furniture", 1.6)
		R33Kit._add_vis_box(root, _mats, "LandingGuardrailBaseOuter", Vector3(cx, total_h + 0.10, oz_rail), Vector3(o_len_x, 0.26, 0.08), "curb_stone", 1.6)
		R33Kit._add_col_shape(rb, lname + "_OuterRailCol", Vector3(cx, total_h + rh * 0.55, oz_rail), Vector3(span_x, rh + 0.12, 0.22))

		var e_z0: float = inner_z + sgn_z * 0.035
		var e_z1: float = oz_rail - sgn_z * 0.065
		var e_cz: float = (e_z0 + e_z1) * 0.5
		var e_len_z: float = maxf(0.3, absf(e_z1 - e_z0))
		R33Kit._add_vis_box(root, _mats, "LandingHandrailEast", Vector3(ex_rail, total_h + rh - 0.05, e_cz), Vector3(0.09, 0.08, e_len_z), "wood_oak_furniture", 1.6)
		R33Kit._add_vis_box(root, _mats, "LandingGuardrailBaseEast", Vector3(ex_rail, total_h + 0.10, e_cz), Vector3(0.09, 0.26, e_len_z), "curb_stone", 1.6)
		R33Kit._add_col_shape(rb, lname + "_EastRailCol", Vector3(ex_rail, total_h + rh * 0.55, cz), Vector3(0.22, rh + 0.12, span_z))
		return

	var sgn: float = 1.0 if side == "east" else -1.0
	var slab_edge_x: float = sgn * (W * 0.5 + 0.22)
	var inner_x: float = slab_edge_x + sgn * 0.028  # >= 0.025m clear of RooftopGarden_Slab
	var outer_x: float = sgn * (W * 0.5 + depth_m + 0.03)
	var span_x: float = absf(outer_x - inner_x)
	var cx: float = (inner_x + outer_x) * 0.5
	var cz: float = (s_min + s_max) * 0.5
	var span_z: float = s_max - s_min

	# Walkable wood deck + continuous WalkCol overlapping RooftopGarden_Slab cleanly
	R33Kit._add_vis_box(root, _mats, "LandingDeck", Vector3(cx, total_h - 0.09, cz), Vector3(span_x, 0.18, span_z), "wood_planks_oak", 2.0)
	R33Kit._add_col_shape(_walk_body(bld), lname + "_WalkCol", Vector3((slab_edge_x + outer_x - sgn * 0.18) * 0.5, total_h - 0.09, cz), Vector3(absf(outer_x - slab_edge_x) + 0.24, 0.18, span_z + 0.20))
	# Proud +0.03m threshold saddle bridging the 0.028m expansion gap visually
	R33Kit._add_vis_box(root, _mats, "LandingDeckSaddle", Vector3(slab_edge_x, total_h + 0.015, cz), Vector3(0.28, 0.03, span_z - 0.16), "wood_oak_furniture", 1.4)

	# Diagonal timber corbel brackets anchored directly into the solid building wall (0 floating, 0 ZF2!)
	var wall_x: float = sgn * (W * 0.5)
	var led_cx: float = (inner_x + sgn * 0.04 + outer_x - sgn * 0.04) * 0.5
	var led_w: float = maxf(0.4, absf(outer_x - inner_x) - 0.08)
	for gz in [s_min + 0.28, s_max - 0.28]:
		R33Kit._add_vis_box(root, _mats, "Ledger_%.1f" % gz, Vector3(led_cx, total_h - 0.24, gz), Vector3(led_w, 0.18, 0.18), "timber_beam_dark", 1.8)
		var brace: MeshInstance3D = R33Kit._add_vis_box(root, _mats, "Corbel_%.1f" % gz, Vector3(wall_x + sgn * (span_x * 0.45), total_h - 0.72, gz), Vector3(span_x * 1.15, 0.16, 0.12), "timber_beam_dark", 1.8)
		brace.rotation_degrees.z = sgn * 36.0
		R33Kit._add_col_shape(_solid_body(bld), "%s_CorbelCol_%.1f" % [lname, gz], Vector3(cx, total_h - 0.52, gz), Vector3(span_x, 0.68, 0.24))

	# Guardrails on outer edge + North end (leaving South end open for the 2F->RF stair top!)
	# Each rail/base clears deck edges & post faces by >= 0.03m to guarantee 0 ZF2.
	var ox_rail: float = outer_x - sgn * 0.14
	var nz_rail: float = s_min + 0.14
	var sz_rail: float = s_max - 0.14
	R33Kit._add_vis_box(root, _mats, "OuterPostN", Vector3(ox_rail, post_cy, nz_rail), Vector3(0.20, post_h, 0.20), "timber_beam_dark", 1.2)
	R33Kit._add_vis_box(root, _mats, "OuterPostS", Vector3(ox_rail, post_cy, sz_rail), Vector3(0.20, post_h, 0.20), "timber_beam_dark", 1.2)
	var o_len_z: float = maxf(0.4, (sz_rail - nz_rail) - 0.12)  # ends 0.04m inside posts
	R33Kit._add_vis_box(root, _mats, "LandingHandrailOuter", Vector3(ox_rail, total_h + rh - 0.05, cz), Vector3(0.08, 0.08, o_len_z), "wood_oak_furniture", 1.6)
	R33Kit._add_vis_box(root, _mats, "LandingGuardrailBaseOuter", Vector3(ox_rail, total_h + 0.10, cz), Vector3(0.08, 0.26, o_len_z), "curb_stone", 1.6)
	R33Kit._add_col_shape(rb, lname + "_OuterRailCol", Vector3(ox_rail, total_h + rh * 0.55, cz), Vector3(0.22, rh + 0.12, span_z))

	var n_x0: float = inner_x + sgn * 0.035
	var n_x1: float = ox_rail - sgn * 0.065  # 0.035m inside OuterPostN, 0.025m clear of Outer rail
	var n_cx: float = (n_x0 + n_x1) * 0.5
	var n_len_x: float = maxf(0.3, absf(n_x1 - n_x0))
	R33Kit._add_vis_box(root, _mats, "LandingHandrailNorth", Vector3(n_cx, total_h + rh - 0.05, nz_rail), Vector3(n_len_x, 0.08, 0.09), "wood_oak_furniture", 1.6)
	R33Kit._add_vis_box(root, _mats, "LandingGuardrailBaseNorth", Vector3(n_cx, total_h + 0.10, nz_rail), Vector3(n_len_x, 0.26, 0.09), "curb_stone", 1.6)
	R33Kit._add_col_shape(rb, lname + "_NorthRailCol", Vector3(cx, total_h + rh * 0.55, nz_rail), Vector3(span_x, rh + 0.12, 0.22))


func _add_low_oak_credenza(
	bld: Dictionary,
	floor_idx: int,
	cname: String,
	local_base: Vector3,
	width_m: float,
	yaw_deg: float,
	cover_tint: Color = Color(0.56, 0.18, 0.16)
) -> void:
	## Waist-high carved oak credenza (0.85m tall) so South foreground walls never block overhead cameras.
	var fg: Node3D = _floor_group(bld, floor_idx)
	if fg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = cname
	root.position = local_base
	root.rotation_degrees.y = yaw_deg
	fg.add_child(root)
	_mats.mark_no_batch(root)

	var dark_m: Material = _mats.get_world_mat("timber_beam_dark", Vector2.ONE, Color.WHITE)
	var oak_m: Material = _mats.get_world_mat("wood_oak_furniture", Vector2.ONE, Color(0.92, 0.84, 0.74))
	_add_local_box(root, "Body", Vector3(0.0, 0.38, 0.0), Vector3(width_m, 0.76, 0.48), dark_m)
	_add_local_box(root, "TopSlab", Vector3(0.0, 0.80, 0.0), Vector3(width_m + 0.14, 0.10, 0.56), oak_m)
	_add_open_tome_stack(root, "Folio", Vector3(-width_m * 0.24, 0.85, 0.0), 12.0, cover_tint)
	_add_reading_lamp(root, "Lamp", Vector3(width_m * 0.28, 0.85, -0.05))
	var sb: StaticBody3D = _solid_body(bld)
	if sb != null:
		R33Kit._add_col_shape(sb, cname + "_Col", local_base + Vector3(0.0, 0.44, 0.0), Vector3(width_m + 0.14, 0.88, 0.56), Vector3(0.0, yaw_deg, 0.0))


func _add_velvet_chair(
	bld: Dictionary,
	floor_idx: int,
	cname: String,
	local_base: Vector3,
	yaw_deg: float,
	cushion_tint: Color = Color(0.62, 0.16, 0.18),
	scale_f: float = 1.0
) -> void:
	var fg: Node3D = _floor_group(bld, floor_idx)
	if fg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = cname
	root.position = local_base
	root.rotation_degrees.y = yaw_deg
	fg.add_child(root)
	_mats.mark_no_batch(root)

	var leg_m: StandardMaterial3D = _make_std_mat(Color(0.28, 0.17, 0.09), 0.62, 0.06)
	var seat_m: Material = _mats.get_world_mat("rug_crimson_gold", Vector2(1.0, 1.0), cushion_tint)
	var w: float = 0.54 * scale_f
	var d: float = 0.52 * scale_f
	var seat_y: float = 0.46 * scale_f

	for lx in [-w * 0.40, w * 0.40]:
		for lz in [-d * 0.40, d * 0.40]:
			_add_local_box(root, "Leg", Vector3(lx, seat_y * 0.48, lz), Vector3(0.065 * scale_f, seat_y * 0.96, 0.065 * scale_f), leg_m)

	_add_local_box(root, "SeatFrame", Vector3(0.0, seat_y, 0.0), Vector3(w, 0.09 * scale_f, d), leg_m)
	_add_local_box(root, "Cushion", Vector3(0.0, seat_y + 0.065 * scale_f, 0.02 * scale_f), Vector3(w * 0.88, 0.07 * scale_f, d * 0.84), seat_m)
	_add_local_box(root, "BackPost", Vector3(0.0, seat_y + 0.36 * scale_f, -d * 0.44), Vector3(w * 0.94, 0.58 * scale_f, 0.07 * scale_f), leg_m)
	_add_local_box(root, "BackPad", Vector3(0.0, seat_y + 0.37 * scale_f, -d * 0.36), Vector3(w * 0.78, 0.44 * scale_f, 0.05 * scale_f), seat_m)

	var sb: StaticBody3D = _solid_body(bld)
	if sb != null:
		R33Kit._add_col_shape(
			sb, cname + "_Col",
			local_base + Vector3(0.0, 0.50 * scale_f, 0.0),
			Vector3(w, 1.00 * scale_f, d), Vector3(0.0, yaw_deg, 0.0)
		)


func _add_reading_lamp(parent: Node3D, lname: String, local_base: Vector3) -> void:
	var brass_m: StandardMaterial3D = _make_std_mat(Color(0.82, 0.65, 0.26), 0.28, 0.85)
	var shade_m: StandardMaterial3D = _make_std_mat(Color(0.95, 0.82, 0.46), 0.35, 0.0, Color(1.0, 0.82, 0.42), 1.45)
	var root: Node3D = Node3D.new()
	root.name = lname
	root.position = local_base
	parent.add_child(root)
	_mats.mark_no_batch(root)
	_add_local_cyl(root, "Base", Vector3(0.0, 0.02, 0.0), 0.11, 0.04, brass_m)
	_add_local_cyl(root, "Stem", Vector3(0.0, 0.14, 0.0), 0.025, 0.20, brass_m)
	_add_local_cyl(root, "Shade", Vector3(0.0, 0.28, 0.0), 0.13, 0.12, shade_m, 0.065)


func _add_open_tome_stack(parent: Node3D, tname: String, local_base: Vector3, yaw_deg: float, cover_tint: Color) -> void:
	var cover_m: StandardMaterial3D = _make_std_mat(cover_tint, 0.65, 0.12)
	var page_m: Material = _mats.get_world_mat("bounty_board_parchment", Vector2.ONE, Color(0.96, 0.93, 0.86))
	var root: Node3D = Node3D.new()
	root.name = tname
	root.position = local_base
	root.rotation_degrees.y = yaw_deg
	parent.add_child(root)
	_mats.mark_no_batch(root)
	_add_local_box(root, "Cover", Vector3(0.0, 0.02, 0.0), Vector3(0.42, 0.035, 0.30), cover_m)
	_add_local_box(root, "PageL", Vector3(-0.095, 0.048, 0.0), Vector3(0.18, 0.028, 0.26), page_m, Vector3(0.0, 0.0, -7.0))
	_add_local_box(root, "PageR", Vector3(0.095, 0.048, 0.0), Vector3(0.18, 0.028, 0.26), page_m, Vector3(0.0, 0.0, 7.0))


func _add_scroll_rack(
	bld: Dictionary,
	floor_idx: int,
	rname: String,
	local_base: Vector3,
	yaw_deg: float
) -> void:
	var fg: Node3D = _floor_group(bld, floor_idx)
	if fg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = rname
	root.position = local_base
	root.rotation_degrees.y = yaw_deg
	fg.add_child(root)
	_mats.mark_no_batch(root)
	var wood_m: Material = _mats.get_world_mat("wood_oak_furniture", Vector2.ONE, Color(0.86, 0.78, 0.68))
	var scroll_m: Material = _mats.get_world_mat("bounty_board_parchment", Vector2.ONE, Color(0.95, 0.90, 0.78))
	var ribbon_m: StandardMaterial3D = _make_std_mat(Color(0.68, 0.18, 0.16), 0.60, 0.05)

	_add_local_box(root, "SideL", Vector3(-0.56, 0.72, 0.0), Vector3(0.09, 1.44, 0.44), wood_m)
	_add_local_box(root, "SideR", Vector3(0.56, 0.72, 0.0), Vector3(0.09, 1.44, 0.44), wood_m)
	_add_local_box(root, "TopCap", Vector3(0.0, 1.44, 0.0), Vector3(1.30, 0.08, 0.52), wood_m)
	for row_i in range(3):
		var sy: float = 0.34 + float(row_i) * 0.38
		_add_local_box(root, "Shelf_%d" % row_i, Vector3(0.0, sy, 0.0), Vector3(1.08, 0.06, 0.40), wood_m)
		for col_i in range(4):
			var sx: float = -0.36 + float(col_i) * 0.24
			_add_local_cyl(root, "Scroll_%d_%d" % [row_i, col_i], Vector3(sx, sy + 0.09, 0.0), 0.055, 0.36, scroll_m, 0.055, Vector3(90.0, 0.0, 0.0))
			_add_local_cyl(root, "Ribbon_%d_%d" % [row_i, col_i], Vector3(sx, sy + 0.09, 0.08), 0.060, 0.03, ribbon_m, 0.060, Vector3(90.0, 0.0, 0.0))
	var sb: StaticBody3D = _solid_body(bld)
	if sb != null:
		R33Kit._add_col_shape(sb, rname + "_Col", local_base + Vector3(0.0, 0.75, 0.0), Vector3(1.24, 1.50, 0.50), Vector3(0.0, yaw_deg, 0.0))


func _make_std_mat(
	albedo: Color,
	roughness: float = 0.55,
	metallic: float = 0.0,
	emissive_col: Color = Color.BLACK,
	emissive_energy: float = 0.0
) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = roughness
	m.metallic = metallic
	if emissive_energy > 0.001:
		m.emission_enabled = true
		m.emission = emissive_col
		m.emission_energy_multiplier = emissive_energy
	return m


func _add_local_box(
	parent: Node3D,
	bname: String,
	pos: Vector3,
	size: Vector3,
	mat: Material,
	rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = bname
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	_mats.mark_no_batch(mi)
	return mi


func _add_local_cyl(
	parent: Node3D,
	cname: String,
	pos: Vector3,
	bot_r: float,
	h: float,
	mat: Material,
	top_r: float = -1.0,
	rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var cm: CylinderMesh = CylinderMesh.new()
	cm.bottom_radius = bot_r
	cm.top_radius = bot_r if top_r < 0.0 else top_r
	cm.height = h
	cm.radial_segments = 14
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = cname
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	_mats.mark_no_batch(mi)
	return mi


# ===========================================================================
# 1. guild_hall — 冒险者总行会与王都图书馆 (24x9.2x18m, 1F 0.0 / 2F +4.6 / RF +9.2m)
# ===========================================================================
func _build_guild_hall() -> void:
	var bid: String = "guild_hall"
	var bc: Dictionary = _get_contract_building(bid)
	var center: Vector3 = _vec3_from_var(bc.get("center", [45.0, 18.0, 16.0]), Vector3(45.0, 18.0, 16.0))
	var face_xz: Vector2 = _vec2_from_var(bc.get("face_target_xz", [26.0, 36.0]), Vector2(26.0, 36.0))
	var sz: Vector3 = _vec3_from_var(bc.get("size", [24.0, 9.2, 18.0]), Vector3(24.0, 9.2, 18.0))

	var wall_tex: String = str(bc.get("wall_tex", "curb_stone"))
	var lower_wall_tex: String = str(bc.get("lower_wall_tex", "stone_foundation"))
	var facade_style: String = str(bc.get("facade_style", "guild"))
	var ext_stair_side: String = str(bc.get("ext_stair_side", "east"))
	var plinth_tex: String = str(bc.get("plinth_tex", "stone_foundation"))
	var roof_tex: String = str(bc.get("roof_tex", "roof_slate_blue"))
	var floor_tex: String = str(bc.get("floor_tex", "wood_planks_oak"))
	var floor_2f_tex: String = str(bc.get("floor_2f_tex", "wood_planks_oak"))

	var windows: Array[Dictionary] = [
		{"wall": "north", "offset": -4.8, "y": 2.45, "w": 1.8, "h": 1.8},
		{"wall": "north", "offset":  5.6, "y": 2.45, "w": 1.8, "h": 1.8},
		{"wall": "north", "offset": -5.4, "y": 6.95, "w": 1.8, "h": 1.9},
		{"wall": "north", "offset":  0.0, "y": 6.95, "w": 2.0, "h": 1.9},
		{"wall": "north", "offset":  5.4, "y": 6.95, "w": 1.8, "h": 1.9},
		{"wall": "south", "offset": -6.2, "y": 2.45, "w": 1.8, "h": 1.8},
		{"wall": "south", "offset":  6.2, "y": 2.45, "w": 1.8, "h": 1.8},
		{"wall": "south", "offset": -6.2, "y": 6.95, "w": 1.8, "h": 1.8},
		{"wall": "south", "offset":  0.0, "y": 6.95, "w": 1.8, "h": 1.8},
		{"wall": "south", "offset":  6.2, "y": 6.95, "w": 1.8, "h": 1.8},
		{"wall": "west",  "offset": -6.4, "y": 2.45, "w": 1.6, "h": 1.8},
		{"wall": "west",  "offset":  6.0, "y": 2.45, "w": 1.6, "h": 1.8},
		{"wall": "west",  "offset": -6.4, "y": 6.95, "w": 1.6, "h": 1.8},
		{"wall": "west",  "offset":  6.0, "y": 6.95, "w": 1.6, "h": 1.8},
		{"wall": "east",  "offset": -5.6, "y": 2.45, "w": 1.8, "h": 1.8},
		{"wall": "east",  "offset":  5.6, "y": 2.45, "w": 1.8, "h": 1.8},
		{"wall": "east",  "offset": -5.6, "y": 6.95, "w": 1.8, "h": 1.8},
		{"wall": "east",  "offset":  5.6, "y": 6.95, "w": 1.8, "h": 1.8},
	]

	var stair_open_rect: Rect2 = Rect2(-10.2, -4.69, 2.8, 8.18)
	var atrium_rect: Rect2 = Rect2(-4.4, -4.2, 8.8, 5.8)

	var bld: Dictionary = R33Kit.build_in_place_building(_world_parent, _mats, {
		"id": bid,
		"name_zh": str(bc.get("name_zh", "冒险者总行会与王都图书馆")),
		"center": center,
		"face_target_xz": face_xz,
		"size": sz,
		"plinth_y": float(bc.get("plinth_y", 0.20)),
		"has_basement_cutout": false,
		"has_rooftop_garden": true,
		"rooftop_label_zh": str(bc.get("rooftop_label_zh", "顶楼行会观星露台")),
		"rooftop_openings": [{"side": "east", "s0": -9.20, "s1": -7.10}],
		"parapet_h": 0.96,
		"floors": [
			{"idx": 0, "code": "1F", "label_zh": "1F 悬赏委托与沙盘厅", "y_local": 0.0, "ceil_h": 4.6},
			{"idx": 1, "code": "2F", "label_zh": "2F 王都环形藏书阁",   "y_local": 4.6, "ceil_h": 4.6},
		],
		"wall_tex": wall_tex,
		"lower_wall_tex": lower_wall_tex,
		"facade_style": facade_style,
		"ext_stair_side": ext_stair_side,
		"plinth_tex": plinth_tex,
		"roof_tex": roof_tex,
		"floor_tex": floor_tex,
		"floor_2f_tex": floor_2f_tex,
		"roof_rafter_tex": "timber_beam_dark",
		"door_style": str(bc.get("door_style", "tavern")),
		"door_width": float(bc.get("door_width", 2.8)),
		"door_height": float(bc.get("door_height", 3.1)),
		"door_x": 0.0,
		"door_2f": {"side": "east", "offset": 0.40, "y": 4.6, "width": 2.2, "height": 2.7, "style": "tavern"},
		"sign_kind": "guild",
		"has_chimney": true,
		"has_dormers": false,
		"windows": windows,
		"stair_openings": [{"floor_idx": 1, "rect_xz": stair_open_rect}],
		"atrium_rect_xz": atrium_rect,
	})

	# East Exterior Timber-Stone Staircases + 2F Balcony (z in [-1.20, +2.00], center_s = -0.40 on East!) -> Rooftop
	R33Kit.add_2f_balcony_and_door(bld, _mats, "east", 4.6, -0.40, 3.2, 2.20, "tavern", [
		{"edge": "left",  "s0": -1.10, "s1": 1.10},
		{"edge": "right", "s0": -1.10, "s1": 1.10},
	])
	R33Kit.add_exterior_staircase(
		bld, _mats, "GuildExtStair_1F_2F",
		Vector3(13.16, -0.20, 8.60), Vector3(13.16, 4.57, 2.03),
		1.80, 14, "stone_foundation", "timber_beam_dark", 0
	)
	R33Kit.seal_wall_stair_crevice(bld, _mats, "GuildEastCreviceSeal_Lo", Vector3(12.0475, 0.275, 6.45), Vector3(0.045, 1.35, 3.90), "stone_foundation", 0)
	R33Kit.seal_wall_stair_crevice(bld, _mats, "GuildEastCreviceSeal_Hi", Vector3(12.0475, 0.95, 3.29), Vector3(0.045, 2.70, 2.34), "stone_foundation", 0)
	_record_audit(bld, 0, "guild_ext_stair_1f_2f", "行会东翼外石梯", Vector3(13.16, -0.20, 5.30), Vector3(1.80, 4.8, 6.6), "stair", -0.20)
	R33Kit.add_exterior_staircase(
		bld, _mats, "GuildExtStair_2F_RF",
		Vector3(13.16, 4.60, -1.23), Vector3(13.16, 9.17, -7.19),
		1.80, 14, "wood_oak_furniture", "timber_beam_dark", 1
	)
	_record_audit(bld, 1, "guild_ext_stair_2f_rf", "行会屋顶观星阶梯", Vector3(13.16, 4.60, -1.05), Vector3(1.80, 4.6, 6.0), "stair")
	_add_rooftop_stair_landing(bld, "GuildRooftopLanding", "east", -9.12, -7.23, 2.20)
	R33Kit.apply_building_facade_craft(bld, _mats, facade_style)

	# Grand NW Interior Staircase: 1F (0.0m) -> 2F (+4.6m)
	R33Kit.add_interior_staircase(
		bld, _mats, "GuildStair_1F_2F", 0, 1,
		Vector3(-8.8, 0.0, -4.6), Vector3(-8.8, 4.6, 3.4),
		2.4, 20, "wood_oak_furniture", "timber_beam_dark"
	)
	_record_audit(bld, 0, "guild_stair_1f_2f", "行会大厅主楼梯", Vector3(-8.8, 0.0, -0.6), Vector3(2.4, 4.6, 8.0), "stair")

	_add_atrium_guardrails(bld, 1, "GuildAtriumRail", atrium_rect, "wood_oak_furniture")
	_add_stair_well_guardrails(bld, 1, "GuildStairRail", stair_open_rect, "south", "wood_oak_furniture")

	# 4 Gallery Columns (CylinderShape3D colliders)
	var col_pts: Array[Vector2] = [
		Vector2(-4.96, -4.76),
		Vector2( 4.96, -4.76),
		Vector2(-4.96,  2.16),
		Vector2( 4.96,  2.16),
	]
	for ci in range(col_pts.size()):
		var cp: Vector2 = col_pts[ci]
		_add_split_column(bld, 0, "GuildCol1F_%d" % ci, Vector3(cp.x, 0.0, cp.y), 4.32, 0.24, "timber_beam_dark", "curb_stone", Color(0.95, 0.91, 0.85))
		_add_split_column(bld, 1, "GuildCol2F_%d" % ci, Vector3(cp.x, 4.6, cp.y), 4.30, 0.22, "timber_beam_dark", "curb_stone", Color(0.95, 0.91, 0.85))

	# -----------------------------------------------------------------------
	# 1F (y = 0.0m): War-table Sandbox, Glowing Bounty Board, Reception Counter, Tables
	# -----------------------------------------------------------------------
	R33Kit.add_floor_rug(bld, _mats, 0, "GuildEntryRunner", Vector3(0.0, 0.0, 4.12), Vector2(3.0, 6.46), 0.0, Color(0.76, 0.22, 0.18))
	R33Kit.add_floor_rug(bld, _mats, 0, "GuildSandboxCarpet", Vector3(0.0, 0.0, -1.2), Vector2(5.4, 4.0), 0.0, Color(0.56, 0.72, 0.94))

	_build_guild_war_sandbox(bld, 0, Vector3(0.0, 0.0, -1.2))
	_record_audit(bld, 0, "guild_war_sandbox", "晨风镇全景沙盘桌", Vector3(0.0, 0.0, -1.2), Vector3(3.2, 1.24, 2.3), "hero_prop")

	_build_guild_bounty_board(bld, 0, Vector3(6.6, 0.0, -5.0), -28.0)
	_record_audit(bld, 0, "guild_bounty_board_prop", "发光悬赏委托木牌坊", Vector3(6.6, 0.0, -5.0), Vector3(2.8, 2.55, 0.72), "hero_prop")

	R33Kit.add_counter(bld, _mats, 0, "GuildReceptionCounter", Vector3(0.0, 0.0, -6.7), 4.4, 0.85, 1.04, 0.0, "wood_oak_furniture")
	_record_audit(bld, 0, "guild_reception_counter", "行会前台接待柜台", Vector3(0.0, 0.0, -6.7), Vector3(4.4, 1.04, 0.85))
	var fg0: Node3D = _floor_group(bld, 0)
	if fg0 != null:
		_add_reading_lamp(fg0, "GuildDeskLamp", Vector3(-1.55, 1.04, -6.65))
		_add_open_tome_stack(fg0, "GuildLedgerBook", Vector3(0.85, 1.04, -6.68), 8.0, Color(0.45, 0.16, 0.14))

	R33Kit.add_oak_table_set(bld, _mats, 0, "GuildBriefing_East", Vector3(7.5, 0.0, -0.6), Vector2(2.6, 1.2), 90.0, true, true)
	_record_audit(bld, 0, "guild_briefing_east", "东翼战术简报长桌", Vector3(7.5, 0.0, -0.6), Vector3(1.2, 0.82, 2.6))
	R33Kit.add_oak_table_set(bld, _mats, 0, "GuildBriefing_SE", Vector3(6.8, 0.0, 4.4), Vector2(2.4, 1.15), -20.0, true, true)
	_record_audit(bld, 0, "guild_briefing_se", "南东冒险者议事桌", Vector3(6.8, 0.0, 4.4), Vector3(2.4, 0.82, 1.15))
	R33Kit.add_oak_table_set(bld, _mats, 0, "GuildBriefing_SW", Vector3(-6.4, 0.0, 6.2), Vector2(2.2, 1.1), 15.0, true, true)
	_record_audit(bld, 0, "guild_briefing_sw", "南西候命长桌", Vector3(-6.4, 0.0, 6.2), Vector3(2.2, 0.82, 1.1))

	R33Kit.add_crate_stack(bld, _mats, 0, "GuildSupplyCrates", Vector3(9.4, 0.0, -6.6), -18.0, "market_fruit_crates")
	_record_audit(bld, 0, "guild_supply_crates", "行会补给木箱堆", Vector3(9.4, 0.0, -6.6), Vector3(1.4, 1.1, 1.2))

	R33Kit.add_pennant_banner(bld, _mats, "north", "GuildBanner_N_CenterL", Vector3(-1.45, 1.98, -8.56), 0.86, 1.42, 0.0, "crimson_gold")
	R33Kit.add_pennant_banner(bld, _mats, "north", "GuildBanner_N_CenterR", Vector3( 1.45, 1.98, -8.56), 0.86, 1.42, 0.0, "crimson_gold")
	R33Kit.add_weapon_shield_trophy(bld, _mats, "north", "GuildCrest_N_Center", Vector3(0.0, 2.08, -8.56), 1.14, 1.20, 0.0)
	R33Kit.add_pennant_banner(bld, _mats, "east", "GuildBanner_E_Center", Vector3(11.56, 2.02, 0.0), 0.88, 1.45, -90.0, "teal_gold")
	R33Kit.add_weapon_shield_trophy(bld, _mats, "east", "GuildShield_E_South", Vector3(11.56, 2.15, 2.6), 1.05, 1.18, -90.0)
	R33Kit.add_pennant_banner(bld, _mats, "west", "GuildBanner_W_Center", Vector3(-11.56, 2.02, 0.0), 0.88, 1.45, 90.0, "crimson_gold")

	R33Kit.add_floor_wall_sconce(bld, _mats, 0, "north", "GuildSconce1F_NL", Vector3(-2.6, 2.75, -8.58), 0.0, 1.9, 13.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 0, "north", "GuildSconce1F_NR", Vector3( 2.6, 2.75, -8.58), 0.0, 1.9, 13.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 0, "east",  "GuildSconce1F_EC", Vector3(11.58, 2.75, -2.5), -90.0, 1.8, 13.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 0, "south", "GuildSconce1F_SW", Vector3(-3.3, 2.75, 8.58), 180.0, 1.8, 13.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 0, "south", "GuildSconce1F_SE", Vector3( 3.3, 2.75, 8.58), 180.0, 1.8, 13.0)
	R33Kit.add_ceiling_chandelier(bld, _mats, "GuildChandelier_Atrium", Vector3(0.0, 8.98, -1.2), 2.1, 1.15, 2.7, 19.0)
	R33Kit.add_ceiling_chandelier(bld, _mats, "GuildChandelier_East", Vector3(7.6, 8.98, 1.6), 1.5, 0.85, 2.1, 15.0)
	R33Kit.add_ceiling_chandelier(bld, _mats, "GuildChandelier_West", Vector3(-7.6, 8.98, 4.8), 1.5, 0.85, 2.0, 15.0)

	# -----------------------------------------------------------------------
	# 2F (y = +4.6m): Wraparound Royal Library, Oak Bookshelves (clear at East balcony door!)
	# -----------------------------------------------------------------------
	R33Kit.add_floor_rug(bld, _mats, 1, "LibCarpet_North", Vector3(0.0, 4.6, -6.3), Vector2(8.6, 3.0), 0.0, Color(0.56, 0.72, 0.94))
	R33Kit.add_floor_rug(bld, _mats, 1, "LibCarpet_East",  Vector3(8.2, 4.6, -0.20), Vector2(4.8, 6.8), 0.0, Color(0.58, 0.20, 0.18))
	R33Kit.add_floor_rug(bld, _mats, 1, "LibCarpet_South", Vector3(0.0, 4.6, 5.2), Vector2(12.0, 3.6), 0.0, Color(0.56, 0.72, 0.94))

	var shelf_specs: Array[Dictionary] = [
		{"n": "LibShelf_N_FarW", "p": Vector3(-9.2, 4.6, -8.24), "w": 2.4, "yaw": 0.0},
		{"n": "LibShelf_N_MidW", "p": Vector3(-2.75, 4.6, -8.24), "w": 2.1, "yaw": 0.0},
		{"n": "LibShelf_N_MidE", "p": Vector3(2.75, 4.6, -8.24), "w": 2.1, "yaw": 0.0},
		{"n": "LibShelf_N_FarE", "p": Vector3(9.2, 4.6, -8.24), "w": 2.4, "yaw": 0.0},
		{"n": "LibShelf_E_N",    "p": Vector3(11.24, 4.6, -3.45), "w": 1.9, "yaw": -90.0},
		{"n": "LibShelf_E_S",    "p": Vector3(11.24, 4.6,  2.95), "w": 1.9, "yaw": -90.0},
		{"n": "LibShelf_Island_NE_A", "p": Vector3(7.4, 4.6, -5.05), "w": 2.5, "yaw": 0.0},
		{"n": "LibShelf_Island_NE_B", "p": Vector3(7.4, 4.6, -5.75), "w": 2.5, "yaw": 180.0},
	]
	for sp_v in shelf_specs:
		var sp: Dictionary = sp_v as Dictionary
		var s_pos: Vector3 = sp["p"] as Vector3
		var s_w: float = float(sp["w"])
		R33Kit.add_bookshelf(bld, _mats, 1, str(sp["n"]), s_pos, s_w, 3.45, float(sp["yaw"]))
		_record_audit(bld, 1, str(sp["n"]).to_lower(), "王都高耸橡木藏书架", s_pos, Vector3(s_w, 3.45, 0.6))

	# Waist-high oak folio credenzas along South 2F edge (unobstructed overhead camera sightlines)
	_add_low_oak_credenza(bld, 1, "LibCredenza_SW", Vector3(-8.8, 4.6, 8.20), 2.2, 180.0, Color(0.22, 0.38, 0.58))
	_add_low_oak_credenza(bld, 1, "LibCredenza_SE", Vector3( 8.8, 4.6, 8.20), 2.2, 180.0, Color(0.56, 0.20, 0.16))

	var fg1: Node3D = _floor_group(bld, 1)
	R33Kit.add_oak_table_set(bld, _mats, 1, "LibStudyTable_North", Vector3(0.0, 4.6, -6.1), Vector2(2.8, 1.15), 0.0, true, false)
	_record_audit(bld, 1, "lib_study_north", "北翼学者研读长桌", Vector3(0.0, 4.6, -6.1), Vector3(2.8, 0.80, 1.15))
	R33Kit.add_oak_table_set(bld, _mats, 1, "LibStudyTable_East", Vector3(7.6, 4.6, 0.2), Vector2(2.5, 1.10), 90.0, true, false)
	_record_audit(bld, 1, "lib_study_east", "东翼古籍阅览桌", Vector3(7.6, 4.6, 0.2), Vector3(1.10, 0.80, 2.5))
	R33Kit.add_oak_table_set(bld, _mats, 1, "LibStudyTable_SE", Vector3(5.6, 4.6, 5.7), Vector2(2.4, 1.10), -12.0, true, false)
	_record_audit(bld, 1, "lib_study_se", "南东藏书抄录桌", Vector3(5.6, 4.6, 5.7), Vector3(2.4, 0.80, 1.10))

	if fg1 != null:
		_add_reading_lamp(fg1, "LibLamp_N", Vector3(-0.92, 5.38, -6.12))
		_add_open_tome_stack(fg1, "LibTome_N", Vector3(0.24, 5.38, -6.05), 14.0, Color(0.20, 0.34, 0.56))
		_add_reading_lamp(fg1, "LibLamp_E", Vector3(7.62, 5.38, -0.58))
		_add_open_tome_stack(fg1, "LibTome_E", Vector3(7.58, 5.38, 0.38), -78.0, Color(0.54, 0.20, 0.16))
		_add_reading_lamp(fg1, "LibLamp_SE", Vector3(4.92, 5.38, 5.65))
		_add_open_tome_stack(fg1, "LibTome_SE", Vector3(5.85, 5.38, 5.72), 6.0, Color(0.24, 0.42, 0.28))

	_add_scroll_rack(bld, 1, "LibScrollRack_NW", Vector3(-5.8, 4.6, -6.8), 22.0)
	_record_audit(bld, 1, "lib_scroll_rack_nw", "王都卷轴藏架", Vector3(-5.8, 4.6, -6.8), Vector3(1.24, 1.50, 0.50))
	_add_scroll_rack(bld, 1, "LibScrollRack_SW", Vector3(-5.6, 4.6, 7.1), 165.0)
	_record_audit(bld, 1, "lib_scroll_rack_sw", "南翼古籍卷轴架", Vector3(-5.6, 4.6, 7.1), Vector3(1.24, 1.50, 0.50))

	R33Kit.add_floor_wall_sconce(bld, _mats, 1, "north", "GuildSconce2F_NL", Vector3(-1.45, 7.15, -8.58), 0.0, 1.85, 13.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 1, "north", "GuildSconce2F_NR", Vector3( 1.45, 7.15, -8.58), 0.0, 1.85, 13.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 1, "east",  "GuildSconce2F_EN", Vector3(11.58, 7.15, -2.05), -90.0, 1.85, 13.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 1, "east",  "GuildSconce2F_ES", Vector3(11.58, 7.15,  1.78), -90.0, 1.85, 13.0)
	R33Kit.add_pennant_banner(bld, _mats, "north", "GuildBanner2F_NW", Vector3(-7.35, 6.55, -8.56), 0.80, 1.38, 0.0, "teal_gold")
	R33Kit.add_pennant_banner(bld, _mats, "north", "GuildBanner2F_NE", Vector3( 7.35, 6.55, -8.56), 0.80, 1.38, 0.0, "teal_gold")

	# -----------------------------------------------------------------------
	# Rooftop (y_local = +9.2m): Walkable Strategic Lookout Terrace
	# -----------------------------------------------------------------------
	_build_guild_rooftop_terrace(bld)

	# -----------------------------------------------------------------------
	# NPCs & Interactive Anchors (World Positions via bld["local_to_world"])
	# -----------------------------------------------------------------------
	_add_npc(bld, 0, "guild_clerk", "行会总管 巴尔德", "guild_clerk", Vector3(0.0, 0.0, -7.45), 0.0, "guild_bounties", [
		"欢迎来到晨风冒险者总行会！大厅中央的沙盘能让你看清全城四层地势与海港航道。",
		"若有空去右侧发光木牌前接取悬赏委托，老夫随时为你核算赏金与补给。"
	])
	_add_npc(bld, 0, "guild_veteran", "老练猎手 格雷", "patron_a", Vector3(5.3, 0.0, 0.2), -90.0, "", [
		"沙盘上标注的西坡旧矿脉最近总有风铃草魔物成群出没，小队出门前记得去圣堂领一道祝福。",
		"西北那条宽橡木梯上去便是王都环形藏书阁，东侧外梯更可直登顶楼行会观星露台！"
	])
	_add_npc(bld, 1, "guild_librarian", "首席馆长 艾琳娜", "villager_f", Vector3(2.2, 4.6, -5.6), 12.0, "", [
		"王都环形藏书阁收录了近两百年晨风港口的海图、风车水渠图谱与古代遗迹手札。",
		"东翼阳台推门而出就能顺外梯登上观星露台，与对面的星露药园空中花桥遥遥相望。"
	])
	_add_npc(bld, 1, "guild_scholar", "王都学者 塞德里克", "patron_b", Vector3(6.2, 4.6, 1.8), -90.0, "", [
		"卷轴架第三层收着上代镇长亲笔绘就的晨风地形等高线，竟和行会沙盘分毫不差！",
		"若想翻阅市政史志原件，听说对面官邸二楼的档案馆里还存着更古老的羊皮册。"
	])
	_add_npc(bld, 2, "guild_astronomer", "星台观测员 奥利弗", "patron_a", Vector3(-3.6, 9.23, 2.0), 28.0, "", [
		"站在这座 +27.4m 行会观星露台，大圣堂、巨风车、四级瀑布与半月海湾的白帆尽收眼底！",
		"黄铜星象望远镜正对西南海港航道，每逢货船进港都能第一时间记入行会航海志。"
	])

	_add_interact(bld, 0, "guild_bounty_board", "行会悬赏委托板", "bounty", "guild_bounties", Vector3(6.1, 0.0, -3.9), 2.8, [
		"【晨风总行会 · 本周急募】高阶冒险者可凭印信承接港湾清剿与北岭巡防委托。"
	])
	_add_interact(bld, 0, "guild_tactical_map", "晨风镇全景地形沙盘", "guild_lore", "", Vector3(0.0, 0.0, 0.25), 2.7, [
		"精工木框内微缩复刻了晨风湾、商贸中阶与上城冠顶四层台地，水车渠流向海港清晰可辨。"
	])
	_add_interact(bld, 1, "guild_archive_codex", "王都星象海图典籍", "guild_lore", "", Vector3(0.0, 4.6, -5.2), 2.3, [
		"《晨风潮汐与风车水力全志》：载有港湾十二叶大水车与北山圣堂钟声共鸣之历法。"
	])
	_add_interact(bld, 2, "guild_rooftop_telescope", "行会观星黄铜望远镜", "guild_lore", "", Vector3(-4.5, 9.23, 2.1), 2.5, [
		"透过双筒黄铜折射镜远眺，翠绿瀑布、蜜茶园跨街天桥与海湾灯塔清晰得仿佛触手可及。"
	])

	R33Mid.add_rooftop_grass_tufts(bld, _mats, 9.23, 330403, 56, [Rect2(4.60, -4.40, 1.80, 1.80)], _npc_anchors, _interact_anchors)
	_register_building(bld)


func _build_guild_rooftop_terrace(bld: Dictionary) -> void:
	var rg: Node3D = bld.get("rooftop_grp", null) as Node3D
	if rg == null:
		return
	var ry: float = float(bld.get("rooftop_y_local", 9.2))
	var turf_y: float = ry + 0.03  # Strictly flush atop GardenTurf (+0.03m), keeping center [0,1] & [2.2,-1.5] & Chest_03 [5.5,-3.5] clear!

	# 0. Inlaid Stone Compass-Rose & Star-Chart Medallion Patio centered at (0, ry, 0.2)
	_build_guild_compass_patio(bld, ry, turf_y)

	# 1. Brass Astrolabe & Astronomical Telescope Stand (CylinderShape3D collider)
	var astro_pos: Vector3 = Vector3(-5.0, turf_y, 1.8)
	var astro: Node3D = Node3D.new()
	astro.name = "GuildRooftopAstrolabe"
	astro.position = astro_pos
	astro.rotation_degrees.y = -32.0
	rg.add_child(astro)
	_mats.mark_no_batch(astro)

	var stone_m: Material = _mats.get_world_mat("curb_stone", Vector2.ONE, Color(0.95, 0.92, 0.88))
	var oak_m: Material = _mats.get_world_mat("wood_oak_furniture", Vector2.ONE, Color(0.86, 0.74, 0.62))
	var brass_m: StandardMaterial3D = _make_std_mat(Color(0.90, 0.72, 0.28), 0.24, 0.90)
	var lens_m: StandardMaterial3D = _make_std_mat(Color(0.56, 0.86, 0.98), 0.14, 0.20, Color(0.45, 0.78, 0.98), 0.45)

	_add_local_cyl(astro, "PedestalBase", Vector3(0.0, 0.12, 0.0), 0.64, 0.24, stone_m, 0.56)
	_add_local_cyl(astro, "PedestalCol", Vector3(0.0, 0.62, 0.0), 0.26, 0.76, stone_m, 0.24)
	_add_local_cyl(astro, "MountTable", Vector3(0.0, 1.06, 0.0), 0.42, 0.12, oak_m, 0.42)
	_add_local_cyl(astro, "YokeStem", Vector3(0.0, 1.28, 0.0), 0.08, 0.34, brass_m)
	_add_local_cyl(astro, "ScopeTube", Vector3(0.0, 1.56, 0.0), 0.095, 1.38, brass_m, 0.065, Vector3(68.0, 0.0, 0.0))
	_add_local_cyl(astro, "ScopeLens", Vector3(0.0, 1.82, 0.64), 0.105, 0.06, lens_m, 0.105, Vector3(68.0, 0.0, 0.0))

	var gimbal_piv: Node3D = Node3D.new()
	gimbal_piv.name = "AstrolabeGimbalPivot"
	gimbal_piv.position = Vector3(0.0, 1.48, 0.0)
	astro.add_child(gimbal_piv)
	_mats.mark_no_batch(gimbal_piv)
	_add_local_box(gimbal_piv, "ArmillaryRingA", Vector3.ZERO, Vector3(0.76, 0.05, 0.76), brass_m, Vector3(24.0, 0.0, 18.0))
	_gimbal_rings.append({"node": gimbal_piv, "speed": 0.42})

	R33Kit.add_cyl_furniture_col(bld, "GuildRooftopAstrolabe_Col", astro_pos + Vector3(0.0, 0.95, 0.0), 0.72, 1.90, R33Kit.LAYER_SOLID)
	_record_audit(bld, 2, "guild_rooftop_astrolabe", "行会观星黄铜望远镜台", astro_pos, Vector3(1.44, 1.90, 1.44), "hero_prop", turf_y)

	# 2. Stone Crenellated Parapet Merlons along South & West overlooking rims (0.38m clear of Handrail -> 0 ZF2)
	var merlon_pts: Array[Vector3] = [
		Vector3(-7.4, ry, 8.55), Vector3(-3.2, ry, 8.55), Vector3(3.2, ry, 8.55), Vector3(7.4, ry, 8.55),
		Vector3(-11.55, ry, -3.6), Vector3(-11.55, ry, 3.6),
	]
	for mi_idx in range(merlon_pts.size()):
		var mp: Vector3 = merlon_pts[mi_idx]
		var is_z: bool = absf(mp.z) > 8.0
		var msz: Vector3 = Vector3(1.15, 1.32, 0.34) if is_z else Vector3(0.34, 1.32, 1.15)
		R33Kit.add_floor_prop_box(bld, _mats, 2, "GuildParapetMerlon_%d" % mi_idx, mp + Vector3(0.0, 0.66, 0.0), msz, "curb_stone", 1.8, Color(0.95, 0.93, 0.89), 0.0, true, R33Kit.LAYER_GUARDRAIL)
		var cap_sz: Vector3 = Vector3(1.26, 0.14, 0.44) if is_z else Vector3(0.44, 0.14, 1.26)
		R33Kit.add_floor_prop_box(bld, _mats, 2, "GuildParapetCap_%d" % mi_idx, mp + Vector3(0.0, 1.39, 0.0), cap_sz, "stone_foundation", 1.6, Color(1.02, 1.00, 0.95), 0.0, true, R33Kit.LAYER_GUARDRAIL)

	# 3. 4 Tall Guild Banner Poles (CylinderShape3D colliders)
	var pole_specs: Array = [
		[Vector3(-9.4, turf_y,  6.4), 35.0, "crimson_gold"],
		[Vector3( 9.4, turf_y,  6.4), -35.0, "crimson_gold"],
		[Vector3(-9.4, turf_y, -3.2), 90.0, "teal_gold"],
		[Vector3( 9.4, turf_y, -1.8), -90.0, "teal_gold"],
	]
	for pi in range(pole_specs.size()):
		var pa: Array = pole_specs[pi] as Array
		var pp: Vector3 = pa[0] as Vector3
		var pyaw: float = float(pa[1])
		var p_style: String = str(pa[2])
		var pnode: Node3D = Node3D.new()
		pnode.name = "GuildRooftopBanner_%d" % pi
		pnode.position = pp
		pnode.rotation_degrees.y = pyaw
		rg.add_child(pnode)
		_mats.mark_no_batch(pnode)
		_add_local_cyl(pnode, "Plinth", Vector3(0.0, 0.16, 0.0), 0.26, 0.32, stone_m, 0.22)
		_add_local_cyl(pnode, "Pole", Vector3(0.0, 1.85, 0.0), 0.055, 3.06, oak_m, 0.045)
		_add_local_cyl(pnode, "Finial", Vector3(0.0, 3.45, 0.0), 0.09, 0.16, brass_m, 0.02)
		R33Kit.add_pennant_banner(pnode, _mats, "Flag_%d" % pi, Vector3(0.0, 1.95, 0.22), 0.72, 1.32, 0.0, p_style)
		R33Kit.add_cyl_furniture_col(bld, "GuildRooftopBannerCol_%d" % pi, pp + Vector3(0.0, 1.5, 0.0), 0.30, 3.0, R33Kit.LAYER_SOLID)
		_record_audit(bld, 2, "guild_rooftop_banner_%d" % pi, "行会露台纹章旗杆", pp, Vector3(0.60, 3.4, 0.60), "rooftop_prop", turf_y)

	# 4. Cartographer Chart Table, Oak Lookout Benches & Planters
	R33Kit.add_rooftop_tea_table(bld, _mats, "GuildRooftopChartTable", Vector3(5.8, turf_y, 3.4), -25.0, Color(0.56, 0.72, 0.94))
	_record_audit(bld, 2, "guild_rooftop_chart_table", "行会星台海图桌", Vector3(5.8, turf_y, 3.4), Vector3(2.2, 0.9, 1.3), "rooftop_prop", turf_y)

	_add_rooftop_oak_bench(bld, "GuildRooftopBench_S", Vector3(0.0, turf_y, 6.6), 180.0)
	_add_rooftop_oak_bench(bld, "GuildRooftopBench_W", Vector3(-8.4, turf_y, -0.4), 90.0)
	_record_audit(bld, 2, "guild_rooftop_bench_s", "观星露台橡木长椅", Vector3(0.0, turf_y, 6.6), Vector3(2.2, 0.92, 0.7), "rooftop_prop", turf_y)

	R33Kit.add_rooftop_planter(bld, _mats, "GuildPlanter_NW", Vector3(-4.0, turf_y, -6.2), Vector2(2.2, 0.8), 0.0, Color(0.54, 0.82, 0.98))
	R33Kit.add_rooftop_planter(bld, _mats, "GuildPlanter_NE", Vector3( 2.4, turf_y, -6.2), Vector2(2.2, 0.8), 0.0, Color(0.95, 0.84, 0.44))
	R33Kit.add_rooftop_planter(bld, _mats, "GuildPlanter_SW", Vector3(-5.2, turf_y,  6.4), Vector2(2.0, 0.8), 0.0, Color(0.54, 0.82, 0.98))
	R33Kit.add_rooftop_planter(bld, _mats, "GuildPlanter_SE", Vector3( 5.2, turf_y,  6.4), Vector2(2.0, 0.8), 0.0, Color(0.95, 0.84, 0.44))

	var r_omni: OmniLight3D = OmniLight3D.new()
	r_omni.name = "GuildRooftopLookoutOmni"
	r_omni.position = Vector3(0.0, ry + 2.8, 0.0)
	r_omni.light_color = Color("#FFDA9C")
	r_omni.light_energy = 1.65
	r_omni.omni_range = 16.0
	r_omni.shadow_enabled = false
	r_omni.visible = false
	rg.add_child(r_omni)
	(bld["all_lights"] as Array).append(r_omni)


func _build_guild_compass_patio(bld: Dictionary, ry: float, turf_y: float) -> void:
	## Inlaid stone compass-rose & star-chart medallion patio atop Guild Hall Rooftop (0 ZF2).
	var rg: Node3D = bld.get("rooftop_grp", null) as Node3D
	if rg == null:
		return
	var patio_c := Vector3(0.0, 0.0, 0.2)
	var proot: Node3D = Node3D.new()
	proot.name = "GuildRooftopCompassPatio"
	proot.position = patio_c
	rg.add_child(proot)
	_mats.mark_no_batch(proot)

	var patio_m: Material = _mats.get_world_mat("plaza_flagstone", Vector2(2.6, 2.6), Color(0.98, 0.95, 0.90))
	var slate_m: Material = _mats.get_world_mat("roof_slate_blue", Vector2(2.0, 2.0), Color(0.72, 0.80, 0.92))
	var curb_m: Material = _mats.get_world_mat("stone_foundation", Vector2(2.0, 2.0), Color(0.92, 0.89, 0.84))
	var brass_m: StandardMaterial3D = _make_std_mat(Color(0.90, 0.72, 0.26), 0.24, 0.88)

	# Stone medallion base ([ry-0.028, ry+0.068] -> 0.028m/0.033m clear of GardenTurf [ry, ry+0.035])
	_add_local_cyl(proot, "PatioStoneDisc", Vector3(0.0, ry + 0.020, 0.0), 3.42, 0.096, patio_m, 3.42)
	var wb: StaticBody3D = _walk_body(bld)
	if wb != null:
		var cs := CollisionShape3D.new()
		cs.name = "GuildCompassPatio_WalkCol"
		var cyl := CylinderShape3D.new()
		cyl.radius = 3.42
		cyl.height = 0.096
		cs.shape = cyl
		cs.position = patio_c + Vector3(0.0, ry + 0.020, 0.0)
		wb.add_child(cs)

	# Non-overlapping outer stone ring + 5-face inlaid star-chart & compass rays (no bottom face -> 0 ZF2)
	var emit_ring_band := func(rname: String, r_in: float, r_out: float, y0: float, y1: float, segs: int, mat: Material) -> void:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(segs):
			var a0: float = float(i) * TAU / float(segs)
			var a1: float = float(i + 1) * TAU / float(segs)
			var p_in0 := Vector3(cos(a0) * r_in, y1, sin(a0) * r_in)
			var p_in1 := Vector3(cos(a1) * r_in, y1, sin(a1) * r_in)
			var p_ou0 := Vector3(cos(a0) * r_out, y1, sin(a0) * r_out)
			var p_ou1 := Vector3(cos(a1) * r_out, y1, sin(a1) * r_out)
			R33Kit._emit_quad(st, p_in0, p_ou0, p_ou1, p_in1, Vector3.UP, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
			var b_ou0 := Vector3(p_ou0.x, y0, p_ou0.z)
			var b_ou1 := Vector3(p_ou1.x, y0, p_ou1.z)
			var out_n := Vector3(cos((a0 + a1) * 0.5), 0.0, sin((a0 + a1) * 0.5))
			R33Kit._emit_quad(st, p_ou0, b_ou0, b_ou1, p_ou1, out_n, Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))
			var b_in0 := Vector3(p_in0.x, y0, p_in0.z)
			var b_in1 := Vector3(p_in1.x, y0, p_in1.z)
			R33Kit._emit_quad(st, p_in1, b_in1, b_in0, p_in0, -out_n, Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))
		var mesh := st.commit()
		if mesh != null:
			var mi := MeshInstance3D.new()
			mi.name = rname
			mi.mesh = mesh
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			proot.add_child(mi)
			_mats.mark_no_batch(mi)

	emit_ring_band.call("PatioCurbRing", 3.44, 3.66, ry - 0.058, ry + 0.072, 24, curb_m)
	emit_ring_band.call("CompassOuterCircle", 2.74, 3.00, ry + 0.068, ry + 0.098, 24, brass_m)
	emit_ring_band.call("CompassMidCircle", 1.56, 1.72, ry + 0.068, ry + 0.098, 24, slate_m)

	# 8 non-overlapping radial compass star points (0.58..1.50 & 1.78..2.68, top at ry+0.098, no bottom quad)
	var st_gold := SurfaceTool.new()
	st_gold.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_slate := SurfaceTool.new()
	st_slate.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ri in range(8):
		var ang: float = float(ri) * PI * 0.25
		var fwd := Vector3(sin(ang), 0.0, cos(ang))
		var rgt := Vector3(cos(ang), 0.0, -sin(ang))
		var is_card: bool = (ri % 2 == 0)
		var hw: float = 0.16 if is_card else 0.11
		var st_t: SurfaceTool = st_gold if is_card else st_slate
		var segs_r: Array = [[0.58, 1.50], [1.78, 2.68]]
		for sr_v in segs_r:
			var sr: Array = sr_v as Array
			var r0: float = float(sr[0])
			var r1: float = float(sr[1])
			var y0: float = ry + 0.068
			var y1: float = ry + 0.098
			var c00 := fwd * r0 - rgt * hw
			var c01 := fwd * r0 + rgt * hw
			var c10 := fwd * r1 - rgt * (hw * 0.45)
			var c11 := fwd * r1 + rgt * (hw * 0.45)
			R33Kit._emit_quad(st_t, c00 + Vector3(0, y1, 0), c10 + Vector3(0, y1, 0), c11 + Vector3(0, y1, 0), c01 + Vector3(0, y1, 0), Vector3.UP, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
			R33Kit._emit_quad(st_t, c10 + Vector3(0, y1, 0), c10 + Vector3(0, y0, 0), c11 + Vector3(0, y0, 0), c11 + Vector3(0, y1, 0), fwd, Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))
	var m_gold := st_gold.commit()
	if m_gold != null:
		var mi_g := MeshInstance3D.new()
		mi_g.name = "CompassCardinalRays"
		mi_g.mesh = m_gold
		mi_g.material_override = brass_m
		mi_g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		proot.add_child(mi_g)
		_mats.mark_no_batch(mi_g)
	var m_slate := st_slate.commit()
	if m_slate != null:
		var mi_s := MeshInstance3D.new()
		mi_s.name = "CompassDiagonalRays"
		mi_s.mesh = m_slate
		mi_s.material_override = slate_m
		mi_s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		proot.add_child(mi_s)
		_mats.mark_no_batch(mi_s)

	# Central inlaid sun-chart brass disc
	_add_local_cyl(proot, "CompassSunBoss", Vector3(0.0, ry + 0.055, 0.0), 0.52, 0.110, brass_m, 0.48)

	# 2 Carved Oak & Brass Star-Chart Pedestal Lecterns framing the north patio edge
	var oak_m: Material = _mats.get_world_mat("wood_oak_furniture", Vector2.ONE, Color(0.86, 0.74, 0.62))
	var chart_m: Material = _mats.get_world_mat("bounty_board_parchment", Vector2.ONE, Color(0.96, 0.92, 0.82))
	for lx in [-2.8, 2.8]:
		var lpos := Vector3(lx, turf_y, -2.6)
		var ln := Node3D.new()
		ln.name = "GuildStarLectern_%s" % ("W" if lx < 0.0 else "E")
		ln.position = lpos
		ln.rotation_degrees.y = -18.0 if lx < 0.0 else 18.0
		rg.add_child(ln)
		_mats.mark_no_batch(ln)
		_add_local_cyl(ln, "Base", Vector3(0.0, 0.08, 0.0), 0.28, 0.16, curb_m, 0.24)
		_add_local_cyl(ln, "Post", Vector3(0.0, 0.56, 0.0), 0.09, 0.80, oak_m)
		_add_local_box(ln, "Desk", Vector3(0.0, 1.00, 0.0), Vector3(0.76, 0.08, 0.54), oak_m, Vector3(22.0, 0.0, 0.0))
		_add_local_box(ln, "StarChart", Vector3(0.0, 1.05, 0.01), Vector3(0.62, 0.04, 0.42), chart_m, Vector3(22.0, 0.0, 0.0))
		R33Kit.add_cyl_furniture_col(bld, ln.name + "_CylCol", lpos + Vector3(0.0, 0.58, 0.0), 0.38, 1.16, R33Kit.LAYER_SOLID)


func _add_rooftop_oak_bench(bld: Dictionary, bname: String, local_base: Vector3, yaw_deg: float) -> void:
	var rg: Node3D = bld.get("rooftop_grp", null) as Node3D
	if rg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = bname
	root.position = local_base
	root.rotation_degrees.y = yaw_deg
	rg.add_child(root)
	_mats.mark_no_batch(root)
	var oak_m: Material = _mats.get_world_mat("wood_oak_furniture", Vector2.ONE, Color(0.94, 0.86, 0.76))
	var dark_m: Material = _mats.get_world_mat("timber_beam_dark", Vector2.ONE, Color.WHITE)
	_add_local_box(root, "LegL", Vector3(-0.85, 0.21, 0.0), Vector3(0.16, 0.42, 0.56), dark_m)
	_add_local_box(root, "LegR", Vector3( 0.85, 0.21, 0.0), Vector3(0.16, 0.42, 0.56), dark_m)
	_add_local_box(root, "Seat", Vector3(0.0, 0.46, 0.0), Vector3(2.15, 0.09, 0.62), oak_m)
	_add_local_box(root, "Back", Vector3(0.0, 0.78, -0.24), Vector3(2.15, 0.50, 0.09), oak_m)
	R33Kit._add_col_shape(_solid_body(bld), bname + "_Col", local_base + Vector3(0.0, 0.50, 0.0), Vector3(2.20, 1.00, 0.68), Vector3(0.0, yaw_deg, 0.0))


func _build_guild_war_sandbox(bld: Dictionary, floor_idx: int, local_base: Vector3) -> void:
	var fg: Node3D = _floor_group(bld, floor_idx)
	if fg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = "GuildWarSandbox"
	root.position = local_base
	fg.add_child(root)
	_mats.mark_no_batch(root)

	var oak_m: Material = _mats.get_world_mat("wood_oak_furniture", Vector2.ONE, Color(0.82, 0.72, 0.62))
	var dark_m: Material = _mats.get_world_mat("timber_beam_dark", Vector2.ONE, Color.WHITE)
	var brass_m: StandardMaterial3D = _make_std_mat(Color(0.84, 0.66, 0.26), 0.28, 0.85)
	var stone_m: Material = _mats.get_world_mat("curb_stone", Vector2.ONE, Color(0.95, 0.92, 0.86))
	var grass_m: Material = _mats.get_world_mat("grass_terrace_wheat", Vector2(2.0, 2.0), Color(0.96, 0.98, 0.90))
	var harbor_m: Material = _mats.get_world_mat("water_stone_moss", Vector2.ONE, Color(0.42, 0.76, 0.80))
	var roof_b: Material = _mats.get_world_mat("roof_slate_blue", Vector2.ONE, Color.WHITE)
	var roof_r: Material = _mats.get_world_mat("roof_terracotta", Vector2.ONE, Color.WHITE)

	for lx in [-1.25, 1.25]:
		for lz in [-0.82, 0.82]:
			_add_local_box(root, "TableLeg", Vector3(lx, 0.36, lz), Vector3(0.22, 0.72, 0.22), dark_m)
	_add_local_box(root, "ApronBox", Vector3(0.0, 0.78, 0.0), Vector3(3.04, 0.16, 2.14), oak_m)
	_add_local_box(root, "RimN", Vector3(0.0, 0.88, -1.07), Vector3(3.22, 0.12, 0.14), brass_m)
	_add_local_box(root, "RimS", Vector3(0.0, 0.88,  1.07), Vector3(3.22, 0.12, 0.14), brass_m)
	_add_local_box(root, "RimW", Vector3(-1.54, 0.88, 0.0), Vector3(0.14, 0.12, 2.00), brass_m)
	_add_local_box(root, "RimE", Vector3( 1.54, 0.88, 0.0), Vector3(0.14, 0.12, 2.00), brass_m)

	_add_local_box(root, "SeaBasin", Vector3(0.0, 0.89, 0.22), Vector3(2.86, 0.06, 1.56), harbor_m)
	_add_local_cyl(root, "Tier1_Harbor", Vector3(0.0, 0.94, -0.05), 1.08, 0.07, stone_m, 1.00)
	_add_local_cyl(root, "Tier2_Mid", Vector3(0.0, 1.01, -0.14), 0.78, 0.07, grass_m, 0.72)
	_add_local_cyl(root, "Tier3_Crown", Vector3(0.0, 1.09, -0.24), 0.46, 0.09, stone_m, 0.40)
	_add_local_box(root, "MiniChapelBase", Vector3(0.0, 1.19, -0.32), Vector3(0.24, 0.12, 0.18), stone_m)
	_add_local_box(root, "MiniChapelSpire", Vector3(0.0, 1.29, -0.32), Vector3(0.12, 0.09, 0.12), roof_b)
	_add_local_box(root, "MiniGuild", Vector3(0.28, 1.18, -0.18), Vector3(0.16, 0.10, 0.14), roof_b)
	_add_local_box(root, "MiniMayor", Vector3(-0.28, 1.18, -0.18), Vector3(0.16, 0.10, 0.14), roof_r)
	_add_local_box(root, "MiniInn", Vector3(0.46, 1.09, 0.14), Vector3(0.15, 0.16, 0.13), roof_r)
	_add_local_box(root, "MiniLighthouse", Vector3(-0.78, 1.04, 0.56), Vector3(0.10, 0.18, 0.10), stone_m)

	var sb: StaticBody3D = _solid_body(bld)
	if sb != null:
		R33Kit._add_col_shape(sb, "GuildWarSandbox_Col", local_base + Vector3(0.0, 0.64, 0.0), Vector3(3.24, 1.28, 2.30), Vector3.ZERO)


func _build_guild_bounty_board(bld: Dictionary, floor_idx: int, local_base: Vector3, yaw_deg: float) -> void:
	var fg: Node3D = _floor_group(bld, floor_idx)
	if fg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = "GuildBountyBoard"
	root.position = local_base
	root.rotation_degrees.y = yaw_deg
	fg.add_child(root)
	_mats.mark_no_batch(root)

	var oak_m: Material = _mats.get_world_mat("timber_beam_dark", Vector2.ONE, Color.WHITE)
	var board_m: Material = _mats.get_world_mat("bounty_board_parchment", Vector2.ONE, Color(0.98, 0.94, 0.86), false, false, 0.42, Color(1.0, 0.85, 0.52))
	var gold_m: StandardMaterial3D = _make_std_mat(Color(0.88, 0.70, 0.28), 0.30, 0.82, Color(1.0, 0.82, 0.42), 0.65)
	var note_m: StandardMaterial3D = _make_std_mat(Color(0.96, 0.90, 0.74), 0.75, 0.0, Color(1.0, 0.86, 0.56), 0.28)
	var seal_m: StandardMaterial3D = _make_std_mat(Color(0.74, 0.18, 0.16), 0.45, 0.10)

	_add_local_box(root, "PostL", Vector3(-1.26, 1.18, 0.0), Vector3(0.22, 2.36, 0.22), oak_m)
	_add_local_box(root, "PostR", Vector3( 1.26, 1.18, 0.0), Vector3(0.22, 2.36, 0.22), oak_m)
	_add_local_box(root, "BeamTop", Vector3(0.0, 2.40, 0.0), Vector3(2.84, 0.22, 0.30), oak_m)
	_add_local_box(root, "BoardPanel", Vector3(0.0, 1.48, 0.0), Vector3(2.26, 1.46, 0.10), board_m)
	_add_local_box(root, "CrestPlaque", Vector3(0.0, 2.55, 0.0), Vector3(0.76, 0.22, 0.16), gold_m)

	var note_coords: Array[Vector2] = [
		Vector2(-0.68, 1.72), Vector2(0.0, 1.76), Vector2(0.68, 1.70),
		Vector2(-0.56, 1.18), Vector2(0.56, 1.16),
	]
	for ni in range(note_coords.size()):
		var nc: Vector2 = note_coords[ni]
		_add_local_box(root, "Notice_%d" % ni, Vector3(nc.x, nc.y, 0.095), Vector3(0.42, 0.44, 0.03), note_m, Vector3(0.0, 0.0, float((ni % 3) - 1) * 3.5))
		_add_local_box(root, "Seal_%d" % ni, Vector3(nc.x, nc.y + 0.16, 0.118), Vector3(0.08, 0.08, 0.016), seal_m)

	for lx in [-0.82, 0.82]:
		_add_local_box(root, "LampArm", Vector3(lx, 2.28, 0.28), Vector3(0.08, 0.08, 0.38), gold_m)
		_add_local_box(root, "LampGlow", Vector3(lx, 2.12, 0.42), Vector3(0.18, 0.20, 0.18), gold_m)

	var bounty_light: OmniLight3D = OmniLight3D.new()
	bounty_light.name = "GuildBountyLight"
	bounty_light.position = local_base + Vector3(0.0, 2.05, 0.72)
	bounty_light.light_color = Color(1.0, 0.84, 0.52)
	bounty_light.light_energy = 1.85
	bounty_light.omni_range = 7.5
	bounty_light.shadow_enabled = false
	bounty_light.visible = false
	fg.add_child(bounty_light)
	(bld["all_lights"] as Array).append(bounty_light)

	var sb: StaticBody3D = _solid_body(bld)
	if sb != null:
		R33Kit._add_col_shape(sb, "GuildBountyBoard_Col", local_base + Vector3(0.0, 1.28, 0.0), Vector3(2.86, 2.56, 0.56), Vector3(0.0, yaw_deg, 0.0))


# ===========================================================================
# 2. windbell_chapel — 晨风大圣堂 (24x10.0x18m, 1F 0.0 / 2F +4.8m)
# ===========================================================================
func _build_windbell_chapel() -> void:
	var bid: String = "windbell_chapel"
	var bc: Dictionary = _get_contract_building(bid)
	var center: Vector3 = _vec3_from_var(bc.get("center", [0.0, 24.0, -7.5]), Vector3(0.0, 24.0, -7.5))
	var face_xz: Vector2 = _vec2_from_var(bc.get("face_target_xz", [0.0, 20.0]), Vector2(0.0, 20.0))
	var sz: Vector3 = _vec3_from_var(bc.get("size", [24.0, 10.0, 18.0]), Vector3(24.0, 10.0, 18.0))

	var wall_tex: String = str(bc.get("wall_tex", "curb_stone"))
	var lower_wall_tex: String = str(bc.get("lower_wall_tex", "curb_stone"))
	var facade_style: String = str(bc.get("facade_style", "chapel"))
	var ext_stair_side: String = str(bc.get("ext_stair_side", ""))
	var plinth_tex: String = str(bc.get("plinth_tex", "stone_foundation"))
	var roof_tex: String = str(bc.get("roof_tex", "roof_slate_blue"))
	var floor_tex: String = str(bc.get("floor_tex", "plaza_flagstone"))
	var floor_2f_tex: String = str(bc.get("floor_2f_tex", "wood_planks_oak"))
	var win_tex: String = "stained_glass_chapel"

	var windows: Array[Dictionary] = [
		{"wall": "west",  "offset": -4.2, "y": 2.65, "w": 1.6, "h": 2.7, "tex": win_tex},
		{"wall": "west",  "offset": -0.6, "y": 2.65, "w": 1.6, "h": 2.7, "tex": win_tex},
		{"wall": "west",  "offset":  3.0, "y": 2.65, "w": 1.6, "h": 2.7, "tex": win_tex},
		{"wall": "west",  "offset": -4.2, "y": 7.45, "w": 1.6, "h": 2.5, "tex": win_tex},
		{"wall": "west",  "offset": -0.6, "y": 7.45, "w": 1.6, "h": 2.5, "tex": win_tex},
		{"wall": "west",  "offset":  3.0, "y": 7.45, "w": 1.6, "h": 2.5, "tex": win_tex},
		{"wall": "east",  "offset": -4.2, "y": 2.65, "w": 1.6, "h": 2.7, "tex": win_tex},
		{"wall": "east",  "offset": -0.6, "y": 2.65, "w": 1.6, "h": 2.7, "tex": win_tex},
		{"wall": "east",  "offset": -4.2, "y": 7.45, "w": 1.6, "h": 2.5, "tex": win_tex},
		{"wall": "east",  "offset": -0.6, "y": 7.45, "w": 1.6, "h": 2.5, "tex": win_tex},
		{"wall": "north", "offset": -6.0, "y": 2.70, "w": 1.8, "h": 2.7, "tex": win_tex},
		{"wall": "north", "offset":  6.0, "y": 2.70, "w": 1.8, "h": 2.7, "tex": win_tex},
		{"wall": "north", "offset": -6.2, "y": 7.55, "w": 1.8, "h": 2.4, "tex": win_tex},
		{"wall": "north", "offset":  0.0, "y": 7.65, "w": 3.2, "h": 3.2, "tex": win_tex},
		{"wall": "north", "offset":  6.2, "y": 7.55, "w": 1.8, "h": 2.4, "tex": win_tex},
		{"wall": "south", "offset": -5.8, "y": 2.65, "w": 1.8, "h": 2.5, "tex": win_tex},
		{"wall": "south", "offset":  5.8, "y": 2.65, "w": 1.8, "h": 2.5, "tex": win_tex},
		{"wall": "south", "offset": -5.8, "y": 7.45, "w": 2.0, "h": 2.4, "tex": win_tex},
		{"wall": "south", "offset":  0.0, "y": 7.45, "w": 2.2, "h": 2.4, "tex": win_tex},
		{"wall": "south", "offset":  5.8, "y": 7.45, "w": 2.0, "h": 2.4, "tex": win_tex},
	]

	var stair_open_rect: Rect2 = Rect2(1.91, 3.48, 7.78, 2.64)
	var atrium_rect: Rect2 = Rect2(-5.2, -4.4, 10.4, 6.4)

	var bld: Dictionary = R33Kit.build_in_place_building(_world_parent, _mats, {
		"id": bid,
		"name_zh": str(bc.get("name_zh", "晨风大圣堂")),
		"center": center,
		"face_target_xz": face_xz,
		"size": sz,
		"plinth_y": float(bc.get("plinth_y", 0.20)),
		"has_basement_cutout": false,
		"has_rooftop_garden": false,
		"floors": [
			{"idx": 0, "code": "1F", "label_zh": "1F 彩窗礼拜中殿圣坛", "y_local": 0.0, "ceil_h": 4.8},
			{"idx": 1, "code": "2F", "label_zh": "2F 管风琴合唱回廊",   "y_local": 4.8, "ceil_h": 5.2},
		],
		"wall_tex": wall_tex,
		"lower_wall_tex": lower_wall_tex,
		"facade_style": facade_style,
		"ext_stair_side": ext_stair_side,
		"plinth_tex": plinth_tex,
		"roof_tex": roof_tex,
		"floor_tex": floor_tex,
		"floor_2f_tex": floor_2f_tex,
		"roof_rafter_tex": "timber_beam_dark",
		"window_tex": win_tex,
		"door_style": str(bc.get("door_style", "cathedral")),
		"door_width": float(bc.get("door_width", 3.2)),
		"door_height": float(bc.get("door_height", 3.6)),
		"door_x": 0.0,
		"sign_kind": "chapel",
		"has_chimney": false,
		"has_dormers": false,
		"windows": windows,
		"stair_openings": [{"floor_idx": 1, "rect_xz": stair_open_rect}],
		"atrium_rect_xz": atrium_rect,
	})

	R33Kit.apply_building_facade_craft(bld, _mats, facade_style)

	# Carved Stone Choir Staircase (East-South wing): 1F -> 2F (+4.8m)
	R33Kit.add_interior_staircase(
		bld, _mats, "ChapelChoirStair_1F_2F", 0, 1,
		Vector3(9.6, 0.0, 4.8), Vector3(2.0, 4.8, 4.8),
		2.2, 20, "curb_stone", "stone_foundation"
	)
	_record_audit(bld, 0, "chapel_stair_1f_2f", "圣歌回廊石阶", Vector3(5.8, 0.0, 4.8), Vector3(7.6, 4.8, 2.2), "stair")

	_add_atrium_guardrails(bld, 1, "ChapelAtriumRail", atrium_rect, "curb_stone")
	_add_stair_well_guardrails(bld, 1, "ChapelStairRail", stair_open_rect, "west", "curb_stone")

	# -----------------------------------------------------------------------
	# 1F (y = 0.0m): Crimson Nave Carpet, 8 Stone Columns + Windbells, Braziers, Candelabras, Pews, Altar
	# -----------------------------------------------------------------------
	R33Kit.add_floor_rug(bld, _mats, 0, "ChapelNaveCarpet", Vector3(0.0, 0.0, 2.02), Vector2(2.6, 10.65), 0.0, Color(0.72, 0.14, 0.16))
	R33Kit.add_floor_rug(bld, _mats, 0, "ChapelSanctuaryCarpet", Vector3(0.0, 0.0, -5.0), Vector2(8.4, 3.0), 0.0, Color(0.72, 0.14, 0.16))

	var col_zs: Array[float] = [-4.0, -2.0, -0.2, 1.6]
	var bell_idx: int = 0
	for side_s in [-1.0, 1.0]:
		for cz in col_zs:
			var cx: float = side_s * 4.75
			var col_name: String = "ChapelCol_%s_%d" % ["W" if side_s < 0.0 else "E", bell_idx]
			_add_split_column(bld, 0, col_name, Vector3(cx, 0.0, cz), 9.40, 0.34, "curb_stone", "stone_foundation", Color(0.95, 0.92, 0.88))
			_build_chapel_pillar_windbell(bld, 0, col_name + "_Bell", Vector3(cx, 0.0, cz), -side_s, bell_idx)
			bell_idx += 1

	# Freestanding Nave Brass Braziers & Tall Floor Candelabras (all CylinderShape3D collided, clear of stair walk lines!)
	for side_s in [-1.0, 1.0]:
		var bx: float = side_s * 4.75
		_add_chapel_floor_brazier(bld, 0, "ChapelBrazier_%s" % ("W" if side_s < 0.0 else "E"), Vector3(bx, 0.0, -5.8))
		_add_chapel_floor_candelabra(bld, 0, "ChapelFloorCand_%s" % ("W" if side_s < 0.0 else "E"), Vector3(side_s * 2.55, 0.0, 7.35))

	var pew_zs: Array[float] = [-2.20, -0.80, 0.60, 2.00]
	for pi in range(pew_zs.size()):
		var pz: float = pew_zs[pi]
		_build_oak_pew(bld, 0, "ChapelPew_L_%d" % pi, Vector3(-2.85, 0.0, pz), 2.36)
		_build_oak_pew(bld, 0, "ChapelPew_R_%d" % pi, Vector3( 2.85, 0.0, pz), 2.36)
	_record_audit(bld, 0, "chapel_pews", "圣堂橡木祷告长椅阵", Vector3(0.0, 0.0, -0.1), Vector3(8.2, 1.04, 4.8))

	_build_chapel_sanctuary(bld, 0)
	_record_audit(bld, 0, "chapel_sanctuary_altar", "圣坛高台与金圣爵祭坛", Vector3(0.0, 0.0, -6.9), Vector3(7.6, 2.4, 3.3), "hero_prop")

	R33Kit.add_floor_wall_sconce(bld, _mats, 0, "north", "ChapelSconce1F_NL", Vector3(-4.2, 2.85, -8.58), 0.0, 2.0, 14.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 0, "north", "ChapelSconce1F_NR", Vector3( 4.2, 2.85, -8.58), 0.0, 2.0, 14.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 0, "west",  "ChapelSconce1F_WS", Vector3(-11.58, 2.85, 5.2), 90.0, 1.8, 13.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 0, "south", "ChapelSconce1F_SW", Vector3(-3.3, 2.85, 8.58), 180.0, 1.8, 13.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 0, "south", "ChapelSconce1F_SE", Vector3( 3.3, 2.85, 8.58), 180.0, 1.8, 13.0)
	R33Kit.add_pennant_banner(bld, _mats, "north", "ChapelBanner_NL", Vector3(-8.4, 2.55, -8.56), 0.90, 1.85, 0.0, "teal_gold")
	R33Kit.add_pennant_banner(bld, _mats, "north", "ChapelBanner_NR", Vector3( 8.4, 2.55, -8.56), 0.90, 1.85, 0.0, "teal_gold")
	R33Kit.add_ceiling_chandelier(bld, _mats, "ChapelChandelier_NaveC", Vector3(0.0, 9.96, -0.8), 2.5, 1.25, 2.7, 20.0)
	R33Kit.add_ceiling_chandelier(bld, _mats, "ChapelChandelier_Sanctuary", Vector3(0.0, 9.96, -5.8), 2.3, 1.05, 2.4, 17.0)
	R33Kit.add_ceiling_chandelier(bld, _mats, "ChapelChandelier_South", Vector3(0.0, 9.96, 4.4), 1.9, 1.00, 2.2, 16.0)

	# -----------------------------------------------------------------------
	# 2F (y = +4.8m): Split-Tower Pipe Organ flanking Translucent Rose Window, Choir Gallery
	# -----------------------------------------------------------------------
	R33Kit.add_floor_rug(bld, _mats, 1, "ChapelChoirCarpet", Vector3(0.0, 4.8, -6.5), Vector2(10.8, 3.8), 0.0, Color(0.68, 0.16, 0.18))
	_build_chapel_pipe_organ(bld, 1, Vector3(0.0, 4.8, -7.75))
	_record_audit(bld, 1, "chapel_brass_pipe_organ", "大圣堂双塔金铜管风琴", Vector3(0.0, 4.8, -7.75), Vector3(7.6, 4.15, 1.2), "hero_prop")

	for side_x in [-7.6, 7.6]:
		for z_m in [-1.8, 0.2]:
			_build_choir_music_stand(bld, 1, "ChoirStand_%s_%d" % ["W" if side_x < 0.0 else "E", int(absf(z_m) * 10.0)], Vector3(side_x, 4.8, z_m), -90.0 if side_x > 0.0 else 90.0)
	_build_chapel_chime_rack(bld, 1, Vector3(-8.2, 4.8, -6.2), 20.0)
	_record_audit(bld, 1, "chapel_chime_rack", "圣歌铜钟鸣架", Vector3(-8.2, 4.8, -6.2), Vector3(1.8, 2.1, 0.5))

	R33Kit.add_floor_wall_sconce(bld, _mats, 1, "north", "ChapelSconce2F_NL", Vector3(-4.6, 7.45, -8.58), 0.0, 1.9, 14.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 1, "north", "ChapelSconce2F_NR", Vector3( 4.6, 7.45, -8.58), 0.0, 1.9, 14.0)
	R33Kit.add_pennant_banner(bld, _mats, "north", "ChapelBanner2F_NW", Vector3(-8.8, 7.40, -8.56), 0.85, 1.65, 0.0, "crimson_gold")
	R33Kit.add_pennant_banner(bld, _mats, "north", "ChapelBanner2F_NE", Vector3( 8.8, 7.40, -8.56), 0.85, 1.65, 0.0, "crimson_gold")

	# Ornate Circular Translucent Stained-Glass Rose Windows on 2F North & South Gables (>= 0.06m clear of jambs -> 0 ZF2)
	var fg1: Node3D = _floor_group(bld, 1)
	if fg1 != null:
		_build_chapel_rose_window(fg1, "ChapelRoseWindow_N", Vector3(0.0, 7.65, -8.60), 1.40, 0.0)
	var south_2f_parent: Node3D = R33Kit.get_wall_parent(bld, "south", 1)
	if south_2f_parent != null:
		_build_chapel_rose_window(south_2f_parent, "ChapelRoseWindow_S", Vector3(0.0, 7.45, 8.60), 0.94, 180.0)

	# -----------------------------------------------------------------------
	# NPCs & Interactive Anchors (World Positions via bld["local_to_world"])
	# -----------------------------------------------------------------------
	_add_npc(bld, 0, "clara", "修女 克拉拉", "clara", Vector3(-2.1, 0.0, -4.45), 16.0, "cathedral_blessing", [
		"愿晨风与金铃的祈愿伴随你的旅途。每一根圣殿石柱上的铜铃，都会替出海人与远行客鸣响平安。",
		"圣坛前已备好圣水与烛光，若你需要晨风赐福恢复气力，请随时上前祈祷。"
	])
	_add_npc(bld, 0, "chapel_pilgrim_a", "祈祷旅人 玛莎", "villager_f", Vector3(-1.42, 0.0, -0.8), 165.0, "", [
		"每当清晨太阳升起，通透彩绘玻璃窗外的阳光正好落在大殿的石柱风铃上，还能隐约望见窗外转动的巨风车。",
		"等会儿二楼管风琴奏响时，整个海港都能隐约听见大圣堂的和弦呢。"
	])
	_add_npc(bld, 0, "chapel_pilgrim_b", "朝圣骑士 洛伦", "patron_a", Vector3(1.42, 0.0, 0.6), -165.0, "", [
		"沿着东南侧的石阶上去，就是大圣堂的圣歌回廊，能一次俯瞰整座礼拜中殿与圣坛。",
		"铜管风琴巧妙地分列在玫瑰彩窗两侧，丝毫不会遮挡天光。"
	])
	_add_npc(bld, 1, "chapel_cantor", "圣歌领唱 塞巴斯蒂安", "bard", Vector3(1.85, 4.8, -5.5), -18.0, "", [
		"欢迎来到二楼圣歌回廊！这座双塔铜管风琴共有四十八组共鸣音管，与透明玫瑰彩窗并立北墙。",
		"每逢庆典，唱诗班就站在这两侧谱架前齐声咏唱《晨风颂》。"
	])

	_add_interact(bld, 0, "chapel_blessing_altar", "晨风圣坛祈福", "cathedral_blessing", "cathedral_blessing", Vector3(0.0, 0.0, -4.55), 2.7, [
		"金色圣爵在烛影下泛着微光，虔诚祈祷可获得大圣堂的晨风祝福。"
	])
	_add_interact(bld, 1, "chapel_organ_console", "大圣堂铜管风琴键台", "guild_lore", "", Vector3(0.0, 4.8, -6.3), 2.4, [
		"象牙键与黄铜音栓擦拭得一尘不染，仰头可见巨型玫瑰彩窗把天光与山岚洒满琴台。"
	])

	_register_building(bld)


func _add_chapel_floor_brazier(bld: Dictionary, floor_idx: int, bname: String, local_base: Vector3) -> void:
	var fg: Node3D = _floor_group(bld, floor_idx)
	if fg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = bname
	root.position = local_base
	fg.add_child(root)
	_mats.mark_no_batch(root)

	var stone_m: Material = _mats.get_world_mat("curb_stone", Vector2.ONE, Color(0.94, 0.91, 0.86))
	var brass_m: StandardMaterial3D = _make_std_mat(Color(0.86, 0.68, 0.26), 0.26, 0.88)
	var ember_m: StandardMaterial3D = _make_std_mat(Color(1.0, 0.62, 0.24), 0.35, 0.0, Color(1.0, 0.56, 0.18), 2.2)

	_add_local_cyl(root, "PedestalBase", Vector3(0.0, 0.12, 0.0), 0.40, 0.24, stone_m, 0.32)
	_add_local_cyl(root, "PedestalStem", Vector3(0.0, 0.50, 0.0), 0.20, 0.52, stone_m, 0.18)
	_add_local_cyl(root, "BrassBowl", Vector3(0.0, 0.88, 0.0), 0.22, 0.24, brass_m, 0.38)
	_add_local_cyl(root, "EmberGlow", Vector3(0.0, 1.00, 0.0), 0.26, 0.10, ember_m, 0.12)

	var ol: OmniLight3D = OmniLight3D.new()
	ol.name = bname + "_Omni"
	ol.position = local_base + Vector3(0.0, 1.35, 0.0)
	ol.light_color = Color("#FFAA58")
	ol.light_energy = 1.65
	ol.omni_range = 8.5
	ol.shadow_enabled = false
	ol.visible = false
	fg.add_child(ol)
	(bld["all_lights"] as Array).append(ol)
	(bld["flicker_lights"] as Array).append({"light": ol, "base": 1.65, "phase": local_base.x * 0.9})

	R33Kit.add_cyl_furniture_col(bld, bname + "_CylCol", local_base + Vector3(0.0, 0.58, 0.0), 0.42, 1.16, R33Kit.LAYER_SOLID)
	_record_audit(bld, floor_idx, bname.to_lower(), "圣坛黄铜祈愿火盆", local_base, Vector3(0.84, 1.12, 0.84))


func _add_chapel_floor_candelabra(bld: Dictionary, floor_idx: int, cname: String, local_base: Vector3) -> void:
	var fg: Node3D = _floor_group(bld, floor_idx)
	if fg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = cname
	root.position = local_base
	fg.add_child(root)
	_mats.mark_no_batch(root)

	var brass_m: StandardMaterial3D = _make_std_mat(Color(0.90, 0.72, 0.28), 0.24, 0.90)
	var wax_m: StandardMaterial3D = _make_std_mat(Color(0.98, 0.94, 0.84), 0.62)
	var flame_m: StandardMaterial3D = _make_std_mat(Color(1.0, 0.86, 0.46), 0.25, 0.0, Color(1.0, 0.78, 0.34), 2.1)

	_add_local_cyl(root, "Foot", Vector3(0.0, 0.09, 0.0), 0.32, 0.18, brass_m, 0.16)
	_add_local_cyl(root, "Shaft", Vector3(0.0, 0.72, 0.0), 0.06, 1.08, brass_m, 0.045)
	_add_local_box(root, "CrossArm", Vector3(0.0, 1.28, 0.0), Vector3(0.62, 0.06, 0.06), brass_m)
	for ax in [-0.26, 0.0, 0.26]:
		_add_local_cyl(root, "Cup_%.2f" % ax, Vector3(ax, 1.33, 0.0), 0.055, 0.05, brass_m)
		_add_local_cyl(root, "Wax_%.2f" % ax, Vector3(ax, 1.44, 0.0), 0.032, 0.18, wax_m)
		_add_local_cyl(root, "Flame_%.2f" % ax, Vector3(ax, 1.56, 0.0), 0.024, 0.06, flame_m, 0.006)

	R33Kit.add_cyl_furniture_col(bld, cname + "_CylCol", local_base + Vector3(0.0, 0.78, 0.0), 0.36, 1.56, R33Kit.LAYER_SOLID)
	_record_audit(bld, floor_idx, cname.to_lower(), "圣堂立式金铜烛台", local_base, Vector3(0.72, 1.56, 0.72))


func _build_chapel_pillar_windbell(
	bld: Dictionary,
	floor_idx: int,
	bname: String,
	col_base: Vector3,
	inward_x_sign: float,
	bell_idx: int
) -> void:
	var fg: Node3D = _floor_group(bld, floor_idx)
	if fg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = bname
	root.position = col_base + Vector3(0.0, 3.45, 0.0)
	fg.add_child(root)
	_mats.mark_no_batch(root)

	var iron_m: StandardMaterial3D = _make_std_mat(Color(0.24, 0.25, 0.28), 0.48, 0.78)
	var brass_m: StandardMaterial3D = _make_std_mat(Color(0.88, 0.70, 0.28), 0.24, 0.88)
	var tag_m: StandardMaterial3D = _make_std_mat(Color(0.82, 0.24, 0.20), 0.58, 0.05)

	_add_local_cyl(root, "PillarBand", Vector3(0.0, 0.0, 0.0), 0.37, 0.14, iron_m)
	_add_local_box(root, "BoltPlate", Vector3(inward_x_sign * 0.34, 0.0, 0.0), Vector3(0.08, 0.24, 0.16), iron_m)
	_add_local_box(root, "ArmTop", Vector3(inward_x_sign * 0.56, 0.04, 0.0), Vector3(0.48, 0.06, 0.07), iron_m)
	_add_local_box(root, "BraceDiag", Vector3(inward_x_sign * 0.48, -0.10, 0.0), Vector3(0.38, 0.05, 0.05), iron_m, Vector3(0.0, 0.0, -inward_x_sign * 34.0))

	var pivot: Node3D = Node3D.new()
	pivot.name = "SwingPivot"
	pivot.position = Vector3(inward_x_sign * 0.76, 0.02, 0.0)
	root.add_child(pivot)
	_mats.mark_no_batch(pivot)

	_add_local_cyl(pivot, "HookChain", Vector3(0.0, -0.10, 0.0), 0.018, 0.20, brass_m)
	_add_local_cyl(pivot, "BellDome", Vector3(0.0, -0.32, 0.0), 0.17, 0.28, brass_m, 0.08)
	_add_local_cyl(pivot, "BellLip", Vector3(0.0, -0.455, 0.0), 0.19, 0.07, brass_m, 0.17)
	_add_local_cyl(pivot, "ClapperCord", Vector3(0.0, -0.56, 0.0), 0.015, 0.20, iron_m)
	_add_local_box(pivot, "WishTag", Vector3(0.0, -0.74, 0.0), Vector3(0.11, 0.22, 0.02), tag_m)

	_sway_bells.append({
		"pivot": pivot,
		"speed": 1.65 + float(bell_idx % 4) * 0.18,
		"phase": float(bell_idx) * 0.85,
		"amp": 0.082,
	})


func _build_oak_pew(bld: Dictionary, floor_idx: int, pname: String, local_base: Vector3, width: float) -> void:
	R33Kit.add_floor_prop_box(bld, _mats, floor_idx, pname + "_Seat", local_base + Vector3(0.0, 0.44, 0.0), Vector3(width - 0.10, 0.08, 0.44), "wood_oak_furniture", 1.4, Color(0.90, 0.80, 0.70), 0.0, false)
	R33Kit.add_floor_prop_box(bld, _mats, floor_idx, pname + "_Back", local_base + Vector3(0.0, 0.77, 0.235), Vector3(width - 0.10, 0.64, 0.07), "wood_oak_furniture", 1.4, Color(0.86, 0.76, 0.66), 0.0, false)
	for sx in [-width * 0.47, width * 0.47]:
		R33Kit.add_floor_prop_box(bld, _mats, floor_idx, pname + "_Side", local_base + Vector3(sx, 0.50, 0.02), Vector3(0.10, 1.00, 0.54), "timber_beam_dark", 1.2, Color.WHITE, 0.0, false)
	var sb: StaticBody3D = _solid_body(bld)
	if sb != null:
		R33Kit._add_col_shape(sb, pname + "_Col", local_base + Vector3(0.0, 0.52, 0.02), Vector3(width, 1.04, 0.56), Vector3.ZERO)


func _build_chapel_sanctuary(bld: Dictionary, floor_idx: int) -> void:
	var fg: Node3D = _floor_group(bld, floor_idx)
	if fg == null:
		return
	R33Kit.add_floor_prop_box(bld, _mats, floor_idx, "SanctuaryAltarStep1", Vector3(0.0, 0.12, -6.55), Vector3(7.6, 0.24, 3.3), "curb_stone", 1.8, Color(0.95, 0.92, 0.88), 0.0, true, R33Kit.LAYER_WALKABLE)
	R33Kit.add_floor_prop_box(bld, _mats, floor_idx, "SanctuaryAltarStep2", Vector3(0.0, 0.34, -6.95), Vector3(5.8, 0.20, 2.3), "plaza_flagstone", 1.6, Color(0.98, 0.94, 0.88), 0.0, true, R33Kit.LAYER_WALKABLE)

	R33Kit.add_floor_prop_box(bld, _mats, floor_idx, "ChapelAltarBase", Vector3(0.0, 0.94, -7.15), Vector3(2.8, 1.00, 1.05), "curb_stone", 1.4, Color(0.98, 0.95, 0.90), 0.0, true, R33Kit.LAYER_SOLID)
	R33Kit.add_floor_prop_box(bld, _mats, floor_idx, "ChapelAltarCloth", Vector3(0.0, 1.45, -7.15), Vector3(2.90, 0.06, 1.15), "rug_crimson_gold", 1.2, Color(0.78, 0.16, 0.18), 0.0, false)
	R33Kit.add_floor_prop_box(bld, _mats, floor_idx, "SanctuaryReredos", Vector3(0.0, 2.25, -8.32), Vector3(4.6, 3.65, 0.42), "stone_foundation", 1.8, Color(0.92, 0.88, 0.82), 0.0, true, R33Kit.LAYER_SOLID)

	var gold_m: StandardMaterial3D = _make_std_mat(Color(0.92, 0.74, 0.28), 0.22, 0.90)
	var flame_m: StandardMaterial3D = _make_std_mat(Color(1.0, 0.86, 0.46), 0.25, 0.0, Color(1.0, 0.80, 0.36), 2.2)

	var chalice_root: Node3D = Node3D.new()
	chalice_root.name = "ChapelGoldenChalice"
	chalice_root.position = Vector3(0.0, 1.47, -7.08)
	fg.add_child(chalice_root)
	_mats.mark_no_batch(chalice_root)
	_add_local_cyl(chalice_root, "Foot", Vector3(0.0, 0.03, 0.0), 0.10, 0.06, gold_m, 0.05)
	_add_local_cyl(chalice_root, "Stem", Vector3(0.0, 0.11, 0.0), 0.035, 0.12, gold_m)
	_add_local_cyl(chalice_root, "Cup", Vector3(0.0, 0.24, 0.0), 0.055, 0.14, gold_m, 0.13)

	var wax_m: StandardMaterial3D = _make_std_mat(Color(0.98, 0.94, 0.84), 0.65)
	for cx in [-1.05, 1.05]:
		var cand: Node3D = Node3D.new()
		cand.name = "AltarCandelabra_%s" % ("L" if cx < 0.0 else "R")
		cand.position = Vector3(cx, 1.47, -7.12)
		fg.add_child(cand)
		_mats.mark_no_batch(cand)
		_add_local_cyl(cand, "Base", Vector3(0.0, 0.025, 0.0), 0.12, 0.05, gold_m, 0.07)
		_add_local_cyl(cand, "Stem", Vector3(0.0, 0.13, 0.0), 0.03, 0.16, gold_m)
		_add_local_box(cand, "CrossArm", Vector3(0.0, 0.22, 0.0), Vector3(0.32, 0.035, 0.035), gold_m)
		for ax in [-0.13, 0.0, 0.13]:
			_add_local_cyl(cand, "Wax", Vector3(ax, 0.27, 0.0), 0.024, 0.08, wax_m)
			_add_local_cyl(cand, "Flame", Vector3(ax, 0.33, 0.0), 0.020, 0.045, flame_m, 0.005)

	R33Kit.add_floor_prop_box(bld, _mats, floor_idx, "ReredosCrestV", Vector3(0.0, 3.05, -8.06), Vector3(0.24, 1.35, 0.14), "bounty_board_parchment", 1.0, Color(0.96, 0.78, 0.30), 0.0, false, R33Kit.LAYER_SOLID, 0.35)
	R33Kit.add_floor_prop_box(bld, _mats, floor_idx, "ReredosCrestH", Vector3(0.0, 3.28, -8.02), Vector3(0.88, 0.22, 0.14), "bounty_board_parchment", 1.0, Color(0.96, 0.78, 0.30), 0.0, false, R33Kit.LAYER_SOLID, 0.35)

	var altar_light: OmniLight3D = OmniLight3D.new()
	altar_light.name = "SanctuaryGlow"
	altar_light.position = Vector3(0.0, 2.35, -6.5)
	altar_light.light_color = Color(1.0, 0.86, 0.56)
	altar_light.light_energy = 2.1
	altar_light.omni_range = 10.0
	altar_light.shadow_enabled = false
	altar_light.visible = false
	fg.add_child(altar_light)
	(bld["all_lights"] as Array).append(altar_light)


func _build_chapel_rose_window(
	parent_node: Node3D,
	rname: String,
	center_pos: Vector3,
	radius_m: float,
	yaw_deg: float
) -> void:
	## Builds a circular Gothic stained-glass Rose Window using R33 translucent stained-glass materials
	## (z offset >= 0.035m inside mullion crossbars -> 0 ZF2, 0 opaque sky backdrop).
	if parent_node == null:
		return
	var root := Node3D.new()
	root.name = rname
	root.position = center_pos
	root.rotation_degrees.y = yaw_deg
	parent_node.add_child(root)
	_mats.mark_no_batch(root)

	var frame_m: Material = _mats.get_world_mat("timber_beam_dark", Vector2.ONE, Color(0.92, 0.86, 0.78))
	var gold_m: StandardMaterial3D = _make_std_mat(Color(0.90, 0.72, 0.28), 0.24, 0.88)

	var emit_ring_3d := func(st: SurfaceTool, r0: float, r1: float, hz: float, segs: int) -> void:
		for i in range(segs):
			var a0: float = float(i) * TAU / float(segs)
			var a1: float = float(i + 1) * TAU / float(segs)
			var c0 := cos(a0)
			var s0 := sin(a0)
			var c1 := cos(a1)
			var s1 := sin(a1)
			var i0f := Vector3(c0 * r0, s0 * r0, hz)
			var i1f := Vector3(c1 * r0, s1 * r0, hz)
			var o0f := Vector3(c0 * r1, s0 * r1, hz)
			var o1f := Vector3(c1 * r1, s1 * r1, hz)
			var i0b := Vector3(c0 * r0, s0 * r0, -hz)
			var i1b := Vector3(c1 * r0, s1 * r0, -hz)
			var o0b := Vector3(c0 * r1, s0 * r1, -hz)
			var o1b := Vector3(c1 * r1, s1 * r1, -hz)
			R33Kit._emit_quad(st, i0f, o0f, o1f, i1f, Vector3(0, 0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
			R33Kit._emit_quad(st, i1b, o1b, o0b, i0b, Vector3(0, 0, -1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
			var rn := Vector3(cos((a0 + a1) * 0.5), sin((a0 + a1) * 0.5), 0.0)
			R33Kit._emit_quad(st, o0f, o0b, o1b, o1f, rn, Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))
			R33Kit._emit_quad(st, i1f, i1b, i0b, i0f, -rn, Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))

	var st_frame := SurfaceTool.new()
	st_frame.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r_outer: float = radius_m
	var r_rim_in: float = radius_m - 0.14
	var r_mid_in: float = radius_m * 0.46 - 0.04
	var r_mid_out: float = radius_m * 0.46 + 0.04
	var r_hub: float = 0.24
	emit_ring_3d.call(st_frame, r_rim_in, r_outer, 0.065, 24)
	emit_ring_3d.call(st_frame, r_mid_in, r_mid_out, 0.036, 24)

	# 12 radial non-overlapping tracery spokes (between hub -> mid ring -> outer rim)
	for k in range(12):
		var ang: float = deg_to_rad(15.0 + float(k) * 30.0)
		var dir := Vector3(cos(ang), sin(ang), 0.0)
		var perp := Vector3(-sin(ang), cos(ang), 0.0) * 0.028
		var hz: float = 0.036
		for seg_v in [[r_hub, r_mid_in], [r_mid_out, r_rim_in]]:
			var seg: Array = seg_v as Array
			var ra: float = float(seg[0])
			var rb: float = float(seg[1])
			var p0f := dir * ra - perp + Vector3(0, 0, hz)
			var p1f := dir * rb - perp + Vector3(0, 0, hz)
			var p2f := dir * rb + perp + Vector3(0, 0, hz)
			var p3f := dir * ra + perp + Vector3(0, 0, hz)
			var p0b := p0f - Vector3(0, 0, hz * 2.0)
			var p1b := p1f - Vector3(0, 0, hz * 2.0)
			var p2b := p2f - Vector3(0, 0, hz * 2.0)
			var p3b := p3f - Vector3(0, 0, hz * 2.0)
			R33Kit._emit_quad(st_frame, p0f, p1f, p2f, p3f, Vector3(0, 0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
			R33Kit._emit_quad(st_frame, p3b, p2b, p1b, p0b, Vector3(0, 0, -1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
			R33Kit._emit_quad(st_frame, p0f, p0b, p1b, p1f, -perp.normalized(), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))
			R33Kit._emit_quad(st_frame, p2f, p2b, p3b, p3f, perp.normalized(), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))

	var frame_mesh := st_frame.commit()
	if frame_mesh != null:
		var fmi := MeshInstance3D.new()
		fmi.name = "RoseTraceryWheel"
		fmi.mesh = frame_mesh
		fmi.material_override = frame_m
		root.add_child(fmi)
		_mats.mark_no_batch(fmi)

	# Central brass mandala boss (0.095m Z clear of spokes 0.036m)
	_add_local_cyl(root, "RoseCenterHub", Vector3.ZERO, r_hub, 0.14, gold_m, r_hub * 0.85, Vector3(90.0, 0.0, 0.0))

	# 12 jewel-toned translucent stained-glass radial wedge panes (4 cathedral jewel colors)
	var tints: Array[Color] = [
		Color(0.90, 0.24, 0.32, 0.34),  # Ruby Rose
		Color(0.24, 0.56, 0.98, 0.34),  # Sapphire Blue
		Color(0.98, 0.76, 0.24, 0.34),  # Amber Gold
		Color(0.24, 0.80, 0.64, 0.34),  # Windbell Emerald
	]
	for ti in range(4):
		var st_g := SurfaceTool.new()
		st_g.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in range(ti, 12, 4):
			var a0: float = deg_to_rad(15.0 + float(k) * 30.0 + 1.5)
			var a1: float = deg_to_rad(15.0 + float(k + 1) * 30.0 - 1.5)
			var am: float = (a0 + a1) * 0.5
			for band_v in [[r_hub, r_mid_in], [r_mid_out, r_rim_in]]:
				var bd: Array = band_v as Array
				var ra: float = float(bd[0])
				var rb: float = float(bd[1])
				var q0 := Vector3(cos(a0) * ra, sin(a0) * ra, 0.0)
				var q1 := Vector3(cos(a0) * rb, sin(a0) * rb, 0.0)
				var qm := Vector3(cos(am) * rb, sin(am) * rb, 0.0)
				var q2 := Vector3(cos(a1) * rb, sin(a1) * rb, 0.0)
				var q3 := Vector3(cos(a1) * ra, sin(a1) * ra, 0.0)
				var qm_a := Vector3(cos(am) * ra, sin(am) * ra, 0.0)
				R33Kit._emit_quad(st_g, q0, q1, qm, qm_a, Vector3(0, 0, 1), Vector2(0, 0), Vector2(0, 1), Vector2(0.5, 1), Vector2(0.5, 0))
				R33Kit._emit_quad(st_g, qm_a, qm, q2, q3, Vector3(0, 0, 1), Vector2(0.5, 0), Vector2(0.5, 1), Vector2(1, 1), Vector2(1, 0))
		var gm := st_g.commit()
		if gm != null:
			var gmi := MeshInstance3D.new()
			gmi.name = "RoseGlass_%d" % ti
			gmi.mesh = gm
			gmi.material_override = _mats.get_stained_glass_mat(tints[ti])
			gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(gmi)
			_mats.mark_no_batch(gmi)


func _build_chapel_pipe_organ(bld: Dictionary, floor_idx: int, local_base: Vector3) -> void:
	var fg: Node3D = _floor_group(bld, floor_idx)
	if fg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = "ChapelBrassPipeOrgan"
	root.position = local_base
	fg.add_child(root)
	_mats.mark_no_batch(root)

	var oak_m: Material = _mats.get_world_mat("timber_beam_dark", Vector2.ONE, Color(0.92, 0.84, 0.76))
	var brass_m: StandardMaterial3D = _make_std_mat(Color(0.90, 0.72, 0.28), 0.22, 0.88)
	var key_m: StandardMaterial3D = _make_std_mat(Color(0.97, 0.95, 0.88), 0.42)
	var seat_m: Material = _mats.get_world_mat("rug_crimson_gold", Vector2.ONE, Color(0.68, 0.16, 0.18))

	_add_local_box(root, "ConsoleBody", Vector3(0.0, 0.52, 0.55), Vector3(2.40, 1.04, 0.90), oak_m)
	_add_local_box(root, "KeyboardDeck", Vector3(0.0, 0.88, 1.02), Vector3(1.45, 0.12, 0.34), key_m)
	_add_local_box(root, "MusicDesk", Vector3(0.0, 1.10, 0.86), Vector3(0.95, 0.22, 0.08), brass_m, Vector3(-16.0, 0.0, 0.0))
	_add_local_box(root, "OrganBench", Vector3(0.0, 0.26, 1.55), Vector3(1.55, 0.52, 0.42), oak_m)
	_add_local_box(root, "BenchCushion", Vector3(0.0, 0.54, 1.55), Vector3(1.48, 0.06, 0.38), seat_m)

	for side_x in [-2.85, 2.85]:
		var sname: String = "L" if side_x < 0.0 else "R"
		_add_local_box(root, "WindChest_" + sname, Vector3(side_x, 0.65, 0.0), Vector3(1.80, 1.30, 0.95), oak_m)
		_add_local_box(root, "TowerBack_" + sname, Vector3(side_x, 2.68, -0.32), Vector3(1.76, 2.75, 0.26), oak_m)
		_add_local_box(root, "CrownCornice_" + sname, Vector3(side_x, 4.02, -0.05), Vector3(1.94, 0.22, 1.02), oak_m)
		for pi in range(7):
			var px: float = side_x + (-0.66 + float(pi) * 0.22)
			var arch_t: float = 1.0 - absf(float(pi) - 3.0) / 3.2
			var ph: float = 1.65 + arch_t * 0.92
			_add_local_cyl(root, "Pipe_%s_%d" % [sname, pi], Vector3(px, 1.30 + ph * 0.5, 0.14), 0.068, ph, brass_m)

	var sb: StaticBody3D = _solid_body(bld)
	if sb != null:
		R33Kit._add_col_shape(sb, "ChapelOrganConsole_Col", local_base + Vector3(0.0, 0.60, 0.85), Vector3(2.50, 1.20, 1.85), Vector3.ZERO)
		R33Kit._add_col_shape(sb, "ChapelOrganTowerL_Col", local_base + Vector3(-2.85, 2.08, 0.0), Vector3(1.96, 4.16, 1.04), Vector3.ZERO)
		R33Kit._add_col_shape(sb, "ChapelOrganTowerR_Col", local_base + Vector3( 2.85, 2.08, 0.0), Vector3(1.96, 4.16, 1.04), Vector3.ZERO)


func _build_choir_music_stand(bld: Dictionary, floor_idx: int, sname: String, local_base: Vector3, yaw_deg: float) -> void:
	var fg: Node3D = _floor_group(bld, floor_idx)
	if fg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = sname
	root.position = local_base
	root.rotation_degrees.y = yaw_deg
	fg.add_child(root)
	_mats.mark_no_batch(root)
	var oak_m: Material = _mats.get_world_mat("wood_oak_furniture", Vector2.ONE, Color.WHITE)
	var page_m: Material = _mats.get_world_mat("bounty_board_parchment", Vector2.ONE, Color(0.98, 0.95, 0.88))
	_add_local_box(root, "Base", Vector3(0.0, 0.04, 0.0), Vector3(0.42, 0.08, 0.42), oak_m)
	_add_local_cyl(root, "Post", Vector3(0.0, 0.54, 0.0), 0.04, 0.92, oak_m)
	_add_local_box(root, "Desk", Vector3(0.0, 1.05, 0.0), Vector3(0.58, 0.05, 0.40), oak_m, Vector3(28.0, 0.0, 0.0))
	_add_local_box(root, "Hymnal", Vector3(0.0, 1.09, 0.02), Vector3(0.42, 0.04, 0.30), page_m, Vector3(28.0, 0.0, 0.0))
	R33Kit.add_cyl_furniture_col(bld, sname + "_CylCol", local_base + Vector3(0.0, 0.58, 0.0), 0.36, 1.16, R33Kit.LAYER_SOLID)


func _build_chapel_chime_rack(bld: Dictionary, floor_idx: int, local_base: Vector3, yaw_deg: float) -> void:
	var fg: Node3D = _floor_group(bld, floor_idx)
	if fg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = "ChapelSanctuaryChimeRack"
	root.position = local_base
	root.rotation_degrees.y = yaw_deg
	fg.add_child(root)
	_mats.mark_no_batch(root)
	var oak_m: Material = _mats.get_world_mat("timber_beam_dark", Vector2.ONE, Color.WHITE)
	var brass_m: StandardMaterial3D = _make_std_mat(Color(0.90, 0.72, 0.28), 0.24, 0.88)
	_add_local_box(root, "FootL", Vector3(-0.78, 0.06, 0.0), Vector3(0.22, 0.12, 0.48), oak_m)
	_add_local_box(root, "FootR", Vector3( 0.78, 0.06, 0.0), Vector3(0.22, 0.12, 0.48), oak_m)
	_add_local_box(root, "PostL", Vector3(-0.78, 1.02, 0.0), Vector3(0.14, 1.84, 0.14), oak_m)
	_add_local_box(root, "PostR", Vector3( 0.78, 1.02, 0.0), Vector3(0.14, 1.84, 0.14), oak_m)
	_add_local_box(root, "CrossBeam", Vector3(0.0, 1.98, 0.0), Vector3(1.80, 0.16, 0.18), oak_m)
	for ci in range(5):
		var cx: float = -0.52 + float(ci) * 0.26
		var ch: float = 0.65 + float(ci) * 0.12
		_add_local_cyl(root, "ChimeTube_%d" % ci, Vector3(cx, 1.90 - ch * 0.5, 0.0), 0.045, ch, brass_m)
	var sb: StaticBody3D = _solid_body(bld)
	if sb != null:
		R33Kit._add_col_shape(sb, "ChapelChimeRack_Col", local_base + Vector3(0.0, 1.02, 0.0), Vector3(1.82, 2.05, 0.50), Vector3(0.0, yaw_deg, 0.0))


# ===========================================================================
# 3. mayor_manor — 镇长莫里斯官邸与市政厅 (22x8.8x16m, 1F 0.0 / 2F +4.4 / RF +8.8m)
# ===========================================================================
func _build_mayor_manor() -> void:
	var bid: String = "mayor_manor"
	var bc: Dictionary = _get_contract_building(bid)
	var center: Vector3 = _vec3_from_var(bc.get("center", [-45.0, 18.0, 12.0]), Vector3(-45.0, 18.0, 12.0))
	var face_xz: Vector2 = _vec2_from_var(bc.get("face_target_xz", [-26.0, 32.0]), Vector2(-26.0, 32.0))
	var sz: Vector3 = _vec3_from_var(bc.get("size", [22.0, 8.8, 16.0]), Vector3(22.0, 8.8, 16.0))

	var wall_tex: String = str(bc.get("wall_tex", "curb_stone"))
	var lower_wall_tex: String = str(bc.get("lower_wall_tex", "curb_stone"))
	var facade_style: String = str(bc.get("facade_style", "mayor"))
	var ext_stair_side: String = str(bc.get("ext_stair_side", "west"))
	var plinth_tex: String = str(bc.get("plinth_tex", "stone_foundation"))
	var roof_tex: String = str(bc.get("roof_tex", "roof_terracotta"))
	var floor_tex: String = str(bc.get("floor_tex", "wood_planks_oak"))
	var floor_2f_tex: String = str(bc.get("floor_2f_tex", "wood_planks_oak"))

	var windows: Array[Dictionary] = [
		{"wall": "north", "offset": -5.6, "y": 2.35, "w": 1.8, "h": 1.8},
		{"wall": "north", "offset":  0.0, "y": 2.35, "w": 1.8, "h": 1.8},
		{"wall": "north", "offset":  5.6, "y": 2.35, "w": 1.8, "h": 1.8},
		{"wall": "north", "offset": -6.0, "y": 6.55, "w": 1.8, "h": 1.8},
		{"wall": "north", "offset":  6.0, "y": 6.55, "w": 1.8, "h": 1.8},
		{"wall": "south", "offset": -5.8, "y": 2.35, "w": 1.8, "h": 1.8},
		{"wall": "south", "offset":  5.8, "y": 2.35, "w": 1.8, "h": 1.8},
		{"wall": "south", "offset": -5.8, "y": 6.55, "w": 1.8, "h": 1.8},
		{"wall": "south", "offset":  0.0, "y": 6.55, "w": 1.8, "h": 1.8},
		{"wall": "south", "offset":  5.8, "y": 6.55, "w": 1.8, "h": 1.8},
		{"wall": "west",  "offset": -3.8, "y": 2.35, "w": 1.6, "h": 1.8},
		{"wall": "west",  "offset":  3.8, "y": 2.35, "w": 1.6, "h": 1.8},
		{"wall": "west",  "offset": -3.8, "y": 6.55, "w": 1.6, "h": 1.8},
		{"wall": "west",  "offset":  3.8, "y": 6.55, "w": 1.6, "h": 1.8},
		{"wall": "east",  "offset": -5.6, "y": 2.35, "w": 1.5, "h": 1.7},
		{"wall": "east",  "offset":  5.6, "y": 2.35, "w": 1.5, "h": 1.7},
		{"wall": "east",  "offset": -5.6, "y": 6.55, "w": 1.5, "h": 1.7},
		{"wall": "east",  "offset":  5.6, "y": 6.55, "w": 1.5, "h": 1.7},
	]

	var stair_open_rect: Rect2 = Rect2(6.83, -3.69, 2.68, 7.78)
	var atrium_rect: Rect2 = Rect2(-3.2, -3.2, 6.8, 4.7)

	var bld: Dictionary = R33Kit.build_in_place_building(_world_parent, _mats, {
		"id": bid,
		"name_zh": str(bc.get("name_zh", "镇长莫里斯官邸与市政厅")),
		"center": center,
		"face_target_xz": face_xz,
		"size": sz,
		"plinth_y": float(bc.get("plinth_y", 0.20)),
		"has_basement_cutout": false,
		"has_rooftop_garden": true,
		"rooftop_label_zh": str(bc.get("rooftop_label_zh", "顶楼玫瑰空中花园")),
		"rooftop_openings": [{"side": "west", "s0": -8.20, "s1": -6.35}],
		"parapet_h": 0.96,
		"floors": [
			{"idx": 0, "code": "1F", "label_zh": "1F 市政议事大厅", "y_local": 0.0, "ceil_h": 4.4},
			{"idx": 1, "code": "2F", "label_zh": "2F 镇长书房与城志馆", "y_local": 4.4, "ceil_h": 4.4},
		],
		"wall_tex": wall_tex,
		"lower_wall_tex": lower_wall_tex,
		"facade_style": facade_style,
		"ext_stair_side": ext_stair_side,
		"plinth_tex": plinth_tex,
		"roof_tex": roof_tex,
		"floor_tex": floor_tex,
		"floor_2f_tex": floor_2f_tex,
		"roof_rafter_tex": "timber_beam_dark",
		"door_style": str(bc.get("door_style", "tavern")),
		"door_width": float(bc.get("door_width", 2.8)),
		"door_height": float(bc.get("door_height", 3.0)),
		"door_x": 0.0,
		"door_2f": {"side": "west", "offset": 0.80, "y": 4.4, "width": 2.2, "height": 2.65, "style": "tavern"},
		"sign_kind": "mayor",
		"has_chimney": false,  # Keeps West-North rooftop stair landing completely unobstructed
		"has_dormers": false,
		"windows": windows,
		"stair_openings": [{"floor_idx": 1, "rect_xz": stair_open_rect}],
		"atrium_rect_xz": atrium_rect,
	})

	# West Exterior Stone-Timber Staircases + 2F Balcony (z in [-0.90, +2.50], straddling bridge landing cleanly!) -> Rooftop Rose Garden
	R33Kit.add_2f_balcony_and_door(bld, _mats, "west", 4.4, 0.80, 3.4, 2.15, "tavern", [
		{"edge": "right", "s0": -1.05, "s1": 1.05},
		{"edge": "left",  "s0": -1.05, "s1": 1.05},
	])
	R33Kit.add_exterior_staircase(
		bld, _mats, "ManorExtStair_1F_2F",
		Vector3(-12.16, -0.20, 8.60), Vector3(-12.16, 4.37, 2.53),
		1.80, 14, "stone_foundation", "timber_beam_dark", 0
	)
	R33Kit.seal_wall_stair_crevice(bld, _mats, "ManorWestCreviceSeal_Lo", Vector3(-11.0475, 0.275, 3.81), Vector3(0.045, 1.35, 2.38), "curb_stone", 0)
	R33Kit.seal_wall_stair_crevice(bld, _mats, "ManorWestCreviceSeal_Hi", Vector3(-11.0475, 0.425, 6.245), Vector3(0.045, 1.65, 2.41), "curb_stone", 0)
	_record_audit(bld, 0, "manor_ext_stair_1f_2f", "官邸西翼外石梯", Vector3(-12.16, -0.20, 5.55), Vector3(1.80, 4.6, 6.1), "stair", -0.20)
	R33Kit.add_exterior_staircase(
		bld, _mats, "ManorExtStair_2F_RF",
		Vector3(-12.16, 4.40, -0.93), Vector3(-12.16, 8.77, -6.49),
		1.80, 14, "wood_oak_furniture", "timber_beam_dark", 1
	)
	_record_audit(bld, 1, "manor_ext_stair_2f_rf", "官邸玫瑰天台外梯", Vector3(-12.16, 4.40, -0.75), Vector3(1.80, 4.4, 5.6), "stair")
	_add_rooftop_stair_landing(bld, "ManorRooftopLanding", "west", -8.12, -6.53, 2.15)
	R33Kit.apply_building_facade_craft(bld, _mats, facade_style)

	# Carpeted Grand Interior Staircase (East wing): 1F -> 2F (+4.4m)
	R33Kit.add_interior_staircase(
		bld, _mats, "ManorGrandStair_1F_2F", 0, 1,
		Vector3(8.2, 0.0, -3.6), Vector3(8.2, 4.4, 4.0),
		2.3, 18, "rug_crimson_gold", "wood_oak_furniture"
	)
	_record_audit(bld, 0, "manor_stair_1f_2f", "官邸红毯大理阶梯", Vector3(8.2, 0.0, 0.2), Vector3(2.3, 4.4, 7.6), "stair")

	_add_atrium_guardrails(bld, 1, "ManorAtriumRail", atrium_rect, "wood_oak_furniture")
	_add_stair_well_guardrails(bld, 1, "ManorStairRail", stair_open_rect, "south", "wood_oak_furniture")

	# -----------------------------------------------------------------------
	# 1F (y = 0.0m): Centered Crimson Civic Hall, Council Table + Defense Map
	# -----------------------------------------------------------------------
	R33Kit.add_floor_rug(bld, _mats, 0, "ManorEntryRunner", Vector3(0.0, 0.0, 2.25), Vector2(3.0, 8.10), 0.0, Color(0.74, 0.16, 0.16))
	R33Kit.add_floor_rug(bld, _mats, 0, "ManorCouncilCarpet", Vector3(0.0, 0.0, -4.2), Vector2(6.6, 4.4), 0.0, Color(0.70, 0.18, 0.18))

	R33Kit.add_floor_prop_box(bld, _mats, 0, "ManorCouncilTop", Vector3(0.0, 0.80, -4.2), Vector3(4.4, 0.12, 1.40), "wood_oak_furniture", 1.4, Color(0.92, 0.82, 0.72), 0.0, true, R33Kit.LAYER_SOLID)
	R33Kit.add_floor_prop_box(bld, _mats, 0, "ManorCouncilPedL", Vector3(-1.4, 0.37, -4.2), Vector3(0.46, 0.74, 0.82), "timber_beam_dark", 1.2, Color.WHITE, 0.0, true, R33Kit.LAYER_SOLID)
	R33Kit.add_floor_prop_box(bld, _mats, 0, "ManorCouncilPedR", Vector3( 1.4, 0.37, -4.2), Vector3(0.46, 0.74, 0.82), "timber_beam_dark", 1.2, Color.WHITE, 0.0, true, R33Kit.LAYER_SOLID)
	_record_audit(bld, 0, "manor_council_table", "市政大型橡木议事桌", Vector3(0.0, 0.0, -4.2), Vector3(4.4, 0.92, 1.4))

	var fg0: Node3D = _floor_group(bld, 0)
	if fg0 != null:
		var map_m: Material = _mats.get_world_mat("bounty_board_parchment", Vector2.ONE, Color(0.97, 0.92, 0.82))
		_add_local_box(fg0, "WindbellDefenseMap", Vector3(0.0, 0.875, -4.2), Vector3(1.65, 0.03, 0.96), map_m, Vector3(0.0, 5.0, 0.0))
		_add_reading_lamp(fg0, "CouncilLamp_L", Vector3(-1.55, 0.86, -4.35))
		_add_open_tome_stack(fg0, "CouncilCharter", Vector3(1.25, 0.86, -4.18), -12.0, Color(0.58, 0.16, 0.16))

	for cx in [-1.2, 0.0, 1.2]:
		_add_velvet_chair(bld, 0, "CouncilChair_N_%d" % int((cx + 2.0) * 10.0), Vector3(cx, 0.0, -5.15), 0.0)
		_add_velvet_chair(bld, 0, "CouncilChair_S_%d" % int((cx + 2.0) * 10.0), Vector3(cx, 0.0, -3.25), 180.0)
	_add_velvet_chair(bld, 0, "CouncilChair_W", Vector3(-2.55, 0.0, -4.2),  90.0, Color(0.68, 0.16, 0.18), 1.08)
	_add_velvet_chair(bld, 0, "CouncilChair_E", Vector3( 2.55, 0.0, -4.2), -90.0, Color(0.68, 0.16, 0.18), 1.08)

	R33Kit.add_counter(bld, _mats, 0, "ManorSecretaryDesk", Vector3(-6.8, 0.0, -5.6), 2.4, 0.85, 0.98, 20.0, "wood_oak_furniture")
	_record_audit(bld, 0, "manor_secretary_desk", "书记官市政城志案桌", Vector3(-6.8, 0.0, -5.6), Vector3(2.4, 0.98, 0.85))
	if fg0 != null:
		_add_open_tome_stack(fg0, "MayorChronicleFolio", Vector3(-6.75, 0.98, -5.56), 20.0, Color(0.58, 0.16, 0.16))
		_add_reading_lamp(fg0, "SecretaryLamp", Vector3(-7.45, 0.98, -5.78))

	R33Kit.add_bookshelf(bld, _mats, 0, "ManorCivicShelf_W", Vector3(-10.24, 0.0, 0.0), 2.8, 2.85, 90.0)
	R33Kit.add_bookshelf(bld, _mats, 0, "ManorCivicShelf_WS", Vector3(-10.24, 0.0, 6.05), 1.7, 2.85, 90.0)
	_record_audit(bld, 0, "manor_civic_shelf", "市政厅西壁档案柜", Vector3(-10.24, 0.0, 0.0), Vector3(0.6, 2.85, 2.8))

	R33Kit.add_pennant_banner(bld, _mats, "north", "ManorBanner1F_N_L", Vector3(-2.8, 1.98, -7.56), 0.84, 1.40, 0.0, "crimson_gold")
	R33Kit.add_pennant_banner(bld, _mats, "north", "ManorBanner1F_N_R", Vector3( 2.8, 1.98, -7.56), 0.84, 1.40, 0.0, "crimson_gold")
	R33Kit.add_pennant_banner(bld, _mats, "north", "ManorBanner1F_N_FarW", Vector3(-8.4, 1.98, -7.56), 0.84, 1.40, 0.0, "crimson_gold")
	R33Kit.add_weapon_shield_trophy(bld, _mats, "west", "ManorCivicCrest_W", Vector3(-10.56, 2.15, -6.2), 1.05, 1.18, 90.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 0, "north", "ManorSconce1F_N", Vector3(4.0, 2.65, -7.58), 0.0, 1.85, 13.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 0, "south", "ManorSconce1F_SL", Vector3(-2.9, 2.65, 7.58), 180.0, 1.80, 13.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 0, "south", "ManorSconce1F_SR", Vector3( 2.9, 2.65, 7.58), 180.0, 1.80, 13.0)
	R33Kit.add_ceiling_chandelier(bld, _mats, "ManorChandelier_Main", Vector3(0.0, 8.58, -1.0), 2.1, 1.10, 2.5, 18.0)
	R33Kit.add_ceiling_chandelier(bld, _mats, "ManorChandelier_West", Vector3(-6.2, 8.58, 2.6), 1.4, 0.82, 2.0, 14.0)

	# -----------------------------------------------------------------------
	# 2F (y = +4.4m): Mayor Study, Stone Hearth Fireplace, Brass Globe, Archives (clear at West 2F door!)
	# -----------------------------------------------------------------------
	R33Kit.add_floor_rug(bld, _mats, 1, "MayorStudyCarpet", Vector3(0.0, 4.4, -5.2), Vector2(8.6, 3.6), 0.0, Color(0.68, 0.16, 0.18))
	R33Kit.add_floor_rug(bld, _mats, 1, "MayorWestCarpet", Vector3(-6.6, 4.4, 0.4), Vector2(4.4, 6.8), 0.0, Color(0.52, 0.68, 0.90))

	R33Kit.add_hearth_fireplace(bld, _mats, 1, "MayorStudyHearth", Vector3(0.0, 4.4, -7.12), 0.0, 1.0, 8.48)
	_record_audit(bld, 1, "mayor_study_hearth", "镇长书房石砌壁炉", Vector3(0.0, 4.4, -7.12), Vector3(2.2, 4.08, 1.15), "hero_prop")
	R33Kit.add_weapon_shield_trophy(bld, _mats, "east", "MayorCivicCrest_E", Vector3(10.56, 6.55, 0.0), 1.15, 1.20, -90.0)

	R33Kit.add_floor_prop_box(bld, _mats, 1, "MayorDeskTop", Vector3(-0.2, 5.18, -4.75), Vector3(2.50, 0.12, 1.10), "timber_beam_dark", 1.3, Color(0.95, 0.85, 0.78), 0.0, true, R33Kit.LAYER_SOLID)
	R33Kit.add_floor_prop_box(bld, _mats, 1, "MayorDeskPedL", Vector3(-1.15, 4.78, -4.75), Vector3(0.46, 0.76, 0.92), "wood_oak_furniture", 1.2, Color(0.75, 0.62, 0.52), 0.0, true, R33Kit.LAYER_SOLID)
	R33Kit.add_floor_prop_box(bld, _mats, 1, "MayorDeskPedR", Vector3( 0.75, 4.78, -4.75), Vector3(0.46, 0.76, 0.92), "wood_oak_furniture", 1.2, Color(0.75, 0.62, 0.52), 0.0, true, R33Kit.LAYER_SOLID)
	_record_audit(bld, 1, "mayor_writing_desk", "镇长红木书桌", Vector3(-0.2, 4.4, -4.75), Vector3(2.5, 0.92, 1.1))
	var fg1: Node3D = _floor_group(bld, 1)
	if fg1 != null:
		_add_reading_lamp(fg1, "MayorDeskLamp", Vector3(0.78, 5.24, -4.85))
		_add_open_tome_stack(fg1, "MayorLedger", Vector3(-0.28, 5.24, -4.70), 6.0, Color(0.60, 0.16, 0.16))

	_add_velvet_chair(bld, 1, "MayorDeskChair", Vector3(-0.2, 4.4, -5.65), 0.0, Color(0.68, 0.16, 0.18), 1.12)
	_add_velvet_chair(bld, 1, "MayorLoungeChair_W", Vector3(-2.6, 4.4, -4.85),  35.0, Color(0.24, 0.42, 0.58), 1.05)
	_add_velvet_chair(bld, 1, "MayorLoungeChair_E", Vector3( 2.3, 4.4, -4.85), -35.0, Color(0.24, 0.42, 0.58), 1.05)

	_build_brass_globe_stand(bld, 1, Vector3(-5.8, 4.4, 0.2))
	_record_audit(bld, 1, "mayor_brass_globe", "黄金星象地球仪", Vector3(-5.8, 4.4, 0.2), Vector3(0.95, 1.52, 0.95))

	var manor_shelves: Array[Dictionary] = [
		{"n": "ArchiveShelf_NW",  "p": Vector3(-9.0, 4.4, -7.24), "w": 2.1, "yaw": 0.0},
		{"n": "ArchiveShelf_NCW", "p": Vector3(-3.3, 4.4, -7.24), "w": 2.0, "yaw": 0.0},
		{"n": "ArchiveShelf_NCE", "p": Vector3( 3.3, 4.4, -7.24), "w": 2.0, "yaw": 0.0},
		{"n": "ArchiveShelf_NE",  "p": Vector3( 9.0, 4.4, -7.24), "w": 2.1, "yaw": 0.0},
		{"n": "ArchiveShelf_WN",  "p": Vector3(-10.24, 4.4, -6.05), "w": 1.7, "yaw": 90.0},
		{"n": "ArchiveShelf_WS",  "p": Vector3(-10.24, 4.4,  6.05), "w": 1.7, "yaw": 90.0},
	]
	for ms_v in manor_shelves:
		var ms: Dictionary = ms_v as Dictionary
		var m_pos: Vector3 = ms["p"] as Vector3
		var m_w: float = float(ms["w"])
		R33Kit.add_bookshelf(bld, _mats, 1, str(ms["n"]), m_pos, m_w, 3.35, float(ms["yaw"]))
		_record_audit(bld, 1, str(ms["n"]).to_lower(), "城志档案通顶书柜", m_pos, Vector3(m_w, 3.35, 0.6))

	# Waist-high oak charter credenzas along South 2F edge (clear of overhead camera sightlines)
	_add_low_oak_credenza(bld, 1, "ManorCredenza_SW", Vector3(-7.8, 4.4, 7.20), 2.1, 180.0, Color(0.58, 0.16, 0.16))
	_add_low_oak_credenza(bld, 1, "ManorCredenza_SE", Vector3( 7.8, 4.4, 7.20), 2.1, 180.0, Color(0.24, 0.42, 0.56))

	R33Kit.add_floor_wall_sconce(bld, _mats, 1, "north", "ManorSconce2F_NL", Vector3(-1.8, 6.75, -7.58), 0.0, 1.9, 13.0)
	R33Kit.add_floor_wall_sconce(bld, _mats, 1, "north", "ManorSconce2F_NR", Vector3( 1.8, 6.75, -7.58), 0.0, 1.9, 13.0)
	R33Kit.add_pennant_banner(bld, _mats, "west", "ManorBanner2F_W1", Vector3(-10.56, 6.45, -1.65), 0.72, 1.35, 90.0, "teal_gold")
	R33Kit.add_pennant_banner(bld, _mats, "west", "ManorBanner2F_W2", Vector3(-10.56, 6.45,  2.48), 0.72, 1.35, 90.0, "teal_gold")

	# -----------------------------------------------------------------------
	# Rooftop (y_local = +8.8m): Walkable Rooftop Rose Garden
	# -----------------------------------------------------------------------
	_build_manor_rooftop_rose_garden(bld)

	# -----------------------------------------------------------------------
	# NPCs & Interactive Anchors (Morris stays outdoors at Fountain Plaza with [1,0,2,1]!)
	# -----------------------------------------------------------------------
	_add_npc(bld, 0, "manor_clerk", "官邸书记官 菲奥娜", "villager_f", Vector3(-5.4, 0.0, -4.6), 28.0, "mayor_chronicle", [
		"欢迎来到镇长莫里斯的官邸兼市政大厅，这一桌摆的正是港湾防务与水渠巡检总图。",
		"莫里斯镇长一早在中央风铃喷泉广场迎接归来的冒险者，二楼还留着他的私人书房与百年城志档案馆，随时可以登阶一观。"
	])
	_add_npc(bld, 0, "manor_guard", "官邸近卫队长 雷恩", "guard_rain", Vector3(-3.3, 0.0, 4.4), 15.0, "", [
		"冠顶与上城三座主建筑都已连通空中天桥与天台露台，沿西侧外梯还能直达玫瑰空中花园。",
		"东侧那道铺着红毯的宽橡木楼梯通往二楼书房，还请脚步轻些，莫惊扰了档案官核对城志。"
	])
	_add_npc(bld, 1, "manor_archivist", "城志档案官 霍华德", "patron_b", Vector3(-4.8, 4.4, -4.4), 22.0, "", [
		"这些顶到檐梁的书柜按年份收着晨风镇建镇以来的每一册地契、海难赈济录与水车修缮账本。",
		"推开西侧阳台木门不仅能吹到瀑布山岚，沿着橡木外梯再上一层便是莫里斯镇长亲手照料的玫瑰空中花园。"
	])
	_add_npc(bld, 2, "manor_florist", "官邸花匠 艾薇", "villager_f", Vector3(-3.0, 8.83, 5.2), 30.0, "", [
		"欢迎来到镇长官邸顶楼的玫瑰空中花园！从花亭向西俯瞰，能一眼望见翡翠瀑布跃过峡谷拱桥注入半月海湾。",
		"顺着西侧崖壁阶梯栈桥往下走，还能直通晨风大酒馆二楼露台呢。"
	])

	_add_interact(bld, 0, "mayor_chronicle_desk", "晨风市政历史典籍", "guild_lore", "mayor_chronicle", Vector3(-5.8, 0.0, -4.9), 2.7, [
		"案头上摊开的《晨风市政大事纪》详细记载了四层台地城墙与港湾防波堤的扩建始末。"
	])
	_add_interact(bld, 1, "mayor_study_hearth", "镇长书房壁炉与手稿桌", "guild_lore", "", Vector3(-0.2, 4.4, -3.7), 2.4, [
		"壁炉薪火正暖，镇长红木书桌上压着未写完的港湾关税改制草案与封印蜡。"
	])
	_add_interact(bld, 2, "manor_rooftop_rose_gazebo", "官邸玫瑰观瀑花亭", "guild_lore", "", Vector3(5.4, 8.83, 1.4), 2.5, [
		"攀满红粉玫瑰的木构花亭正对着西麓飞瀑与碧蓝海湾，阵阵清凉水雾随晨风拂面而来。"
	])

	R33Mid.add_rooftop_grass_tufts(bld, _mats, 8.83, 330404, 56, [Rect2(-5.90, -4.40, 1.80, 1.80)], _npc_anchors, _interact_anchors)
	_register_building(bld)


func _build_manor_rooftop_rose_garden(bld: Dictionary) -> void:
	var rg: Node3D = bld.get("rooftop_grp", null) as Node3D
	if rg == null:
		return
	var ry: float = float(bld.get("rooftop_y_local", 8.8))
	var turf_y: float = ry + 0.03  # Flush atop GardenTurf (+0.03m); keeps [0,1]->[2.2,-1.5] & Chest_04 [-5.0,-3.5] clear!

	# 1. Tiered Stone Rose-Fountain Planter at (-4.8, turf_y, 3.4) with CylinderShape3D collider
	var f_pos: Vector3 = Vector3(-4.8, turf_y, 3.4)
	var froot: Node3D = Node3D.new()
	froot.name = "ManorRooftopFountainPlanter"
	froot.position = f_pos
	rg.add_child(froot)
	_mats.mark_no_batch(froot)

	var stone_m: Material = _mats.get_world_mat("curb_stone", Vector2.ONE, Color(0.96, 0.94, 0.90))
	var water_m: Material = _mats.get_world_mat("water_stone_moss", Vector2.ONE, Color(0.46, 0.82, 0.88), false, false, 0.20)
	var foliage_m: Material = _mats.get_world_mat("grass_terrace_wheat", Vector2.ONE, Color(0.44, 0.78, 0.38))
	var rose_m: StandardMaterial3D = _make_std_mat(Color(0.92, 0.24, 0.34), 0.55)
	var rose_pink_m: StandardMaterial3D = _make_std_mat(Color(0.98, 0.62, 0.70), 0.55)
	var brass_m: StandardMaterial3D = _make_std_mat(Color(0.90, 0.72, 0.28), 0.24, 0.88)

	_add_local_cyl(froot, "OuterRim", Vector3(0.0, 0.24, 0.0), 1.20, 0.48, stone_m, 1.16)
	_add_local_cyl(froot, "PoolWater", Vector3(0.0, 0.47, 0.0), 0.96, 0.10, water_m, 0.96)
	_add_local_cyl(froot, "CenterShaft", Vector3(0.0, 0.68, 0.0), 0.28, 0.80, stone_m, 0.22)
	_add_local_cyl(froot, "UpperBowl", Vector3(0.0, 1.12, 0.0), 0.44, 0.14, stone_m, 0.58)
	_add_local_cyl(froot, "BrassSpout", Vector3(0.0, 1.32, 0.0), 0.09, 0.28, brass_m, 0.03)
	for ri in range(6):
		var ang: float = float(ri) * TAU / 6.0
		var rx: float = cos(ang) * 0.86
		var rz: float = sin(ang) * 0.86
		_add_local_cyl(froot, "Bush_%d" % ri, Vector3(rx, 0.57, rz), 0.24, 0.24, foliage_m, 0.20)
		_add_local_cyl(froot, "Bloom_%d" % ri, Vector3(rx, 0.72, rz), 0.16, 0.12, rose_m if (ri % 2 == 0) else rose_pink_m, 0.12)

	R33Kit.add_cyl_furniture_col(bld, "ManorRooftopFountain_CylCol", f_pos + Vector3(0.0, 0.72, 0.0), 1.24, 1.44, R33Kit.LAYER_SOLID)
	_record_audit(bld, 2, "manor_rooftop_fountain", "官邸顶楼玫瑰喷泉花池", f_pos, Vector3(2.48, 1.44, 2.48), "hero_prop", turf_y)

	# 2. Garden Gazebo Pavilion at (6.0, turf_y, 2.2) (3.6 x 3.6m, 4 posts w/ CylinderShape3D, canopy, bench & lantern)
	var gaz_pos: Vector3 = Vector3(6.0, turf_y, 2.2)
	var gaz: Node3D = Node3D.new()
	gaz.name = "ManorRooftopGazebo"
	gaz.position = gaz_pos
	rg.add_child(gaz)
	_mats.mark_no_batch(gaz)

	var oak_m: Material = _mats.get_world_mat("wood_oak_furniture", Vector2.ONE, Color(0.92, 0.82, 0.70))
	var dark_m: Material = _mats.get_world_mat("timber_beam_dark", Vector2.ONE, Color.WHITE)
	var cushion_m: Material = _mats.get_world_mat("rug_crimson_gold", Vector2.ONE, Color(0.76, 0.22, 0.24))

	# Warm Flagstone Garden Walkway connecting Fountain -> Rose Trellises -> Open Rose Pergola -> Tea Table
	_build_manor_garden_walkway(bld, ry)

	for sx in [-1.55, 1.55]:
		for sz in [-1.55, 1.55]:
			_add_local_cyl(gaz, "PostPlinth_%d_%d" % [int(sx), int(sz)], Vector3(sx, 0.14, sz), 0.22, 0.28, stone_m, 0.18)
			_add_local_cyl(gaz, "PostShaft_%d_%d" % [int(sx), int(sz)], Vector3(sx, 1.46, sz), 0.11, 2.36, dark_m, 0.10)
			R33Kit.add_cyl_furniture_col(bld, "ManorGazeboPostCol_%d_%d" % [int(sx), int(sz)], gaz_pos + Vector3(sx, 1.32, sz), 0.24, 2.64, R33Kit.LAYER_SOLID)

	# Crisp HD-2D Pixel-Timber Open Rose Pergola Roof (replaces low-poly umbrella cone; >= 0.04m Y clear -> 0 ZF2)
	_add_local_box(gaz, "GazeboRoofRingN", Vector3(0.0, 2.74, -1.55), Vector3(3.48, 0.18, 0.20), oak_m)
	_add_local_box(gaz, "GazeboRoofRingS", Vector3(0.0, 2.74,  1.55), Vector3(3.48, 0.18, 0.20), oak_m)
	_add_local_box(gaz, "GazeboRoofRingW", Vector3(-1.55, 2.74, 0.0), Vector3(0.20, 0.18, 2.86), oak_m)
	_add_local_box(gaz, "GazeboRoofRingE", Vector3( 1.55, 2.74, 0.0), Vector3(0.20, 0.18, 2.86), oak_m)
	for ri_idx in range(5):
		var rz: float = -1.20 + float(ri_idx) * 0.60
		_add_local_box(gaz, "PergolaRafter_%d" % ri_idx, Vector3(0.0, 2.94, rz), Vector3(3.84, 0.14, 0.14), dark_m)
	for pi_idx in range(5):
		var px: float = -1.20 + float(pi_idx) * 0.60
		_add_local_box(gaz, "PergolaPurlin_%d" % pi_idx, Vector3(px, 3.10, 0.0), Vector3(0.10, 0.10, 3.74), oak_m)
	for vx in [-1.15, 0.0, 1.15]:
		_add_local_box(gaz, "PergolaVine_%.1f" % vx, Vector3(vx, 3.16, 0.0), Vector3(0.38, 0.16, 3.40), foliage_m)
		for bz in [-1.25, -0.42, 0.42, 1.25]:
			_add_local_cyl(gaz, "PergolaRose_%.1f_%.1f" % [vx, bz], Vector3(vx, 3.33, bz), 0.13, 0.10, rose_m if int(absf(vx + bz) * 3.0) % 2 == 0 else rose_pink_m, 0.11)
	for cx in [-1.55, 1.55]:
		for cz in [-1.55, 1.55]:
			_add_local_box(gaz, "PergolaKneeX_%d_%d" % [int(cx), int(cz)], Vector3(cx - signf(cx) * 0.24, 2.48, cz), Vector3(0.46, 0.10, 0.10), dark_m, Vector3(0.0, 0.0, signf(cx) * 40.0))

	# Cozy cushioned gazebo bench on East side inside gazebo
	_add_local_box(gaz, "BenchBase", Vector3(0.95, 0.22, 0.0), Vector3(0.56, 0.44, 1.85), oak_m)
	_add_local_box(gaz, "BenchCushion", Vector3(0.95, 0.48, 0.0), Vector3(0.50, 0.08, 1.76), cushion_m)
	R33Kit._add_col_shape(_solid_body(bld), "ManorGazeboBench_Col", gaz_pos + Vector3(0.95, 0.30, 0.0), Vector3(0.58, 0.60, 1.88))

	var g_lantern: Node3D = R33Kit.R27Props3D.add_3d_lantern(gaz, _mats, "GazeboHangingLantern", Vector3(0.0, 2.48, 0.0), 0.34, 0.42, 1.85, false)
	if g_lantern != null:
		_mats.mark_no_batch(g_lantern)
	var g_omni: OmniLight3D = OmniLight3D.new()
	g_omni.name = "ManorGazeboOmni"
	g_omni.position = gaz_pos + Vector3(0.0, 2.45, 0.0)
	g_omni.light_color = Color("#FFD698")
	g_omni.light_energy = 1.85
	g_omni.omni_range = 14.0
	g_omni.shadow_enabled = false
	g_omni.visible = false
	rg.add_child(g_omni)
	(bld["all_lights"] as Array).append(g_omni)
	_record_audit(bld, 2, "manor_rooftop_gazebo", "官邸玫瑰空中花亭", gaz_pos, Vector3(3.6, 3.8, 3.6), "hero_prop", turf_y)

	# 3. 3 Blooming Rose Trellis Arches (posts collided via CylinderShape3D!)
	var trellises: Array = [
		["ManorRoseTrellis_N", Vector3( 0.0, turf_y, -5.0), 0.0],
		["ManorRoseTrellis_S", Vector3(-0.4, turf_y,  5.2), 0.0],
		["ManorRoseTrellis_E", Vector3( 6.0, turf_y, -4.4), 90.0],
	]
	for tr_v in trellises:
		var ta: Array = tr_v as Array
		_add_rose_trellis_arch(bld, str(ta[0]), ta[1] as Vector3, float(ta[2]), oak_m, foliage_m, rose_m, rose_pink_m)

	# 4. Rose Planter Beds & Afternoon Tea Table overlooking Waterfall & Harbor
	R33Kit.add_rooftop_planter(bld, _mats, "ManorRosePlanter_W",  Vector3(-7.6, turf_y,  0.4), Vector2(0.8, 2.2), 0.0, Color(0.95, 0.34, 0.46))
	R33Kit.add_rooftop_planter(bld, _mats, "ManorRosePlanter_SW", Vector3(-7.6, turf_y,  5.6), Vector2(2.2, 0.8), 0.0, Color(0.98, 0.62, 0.72))
	R33Kit.add_rooftop_planter(bld, _mats, "ManorRosePlanter_SE", Vector3( 2.4, turf_y,  5.6), Vector2(2.2, 0.8), 0.0, Color(0.95, 0.34, 0.46))
	R33Kit.add_rooftop_planter(bld, _mats, "ManorRosePlanter_NE", Vector3( 8.2, turf_y, -5.8), Vector2(2.0, 0.8), 0.0, Color(0.98, 0.62, 0.72))

	R33Kit.add_rooftop_tea_table(bld, _mats, "ManorRooftopTeaTable", Vector3(2.8, turf_y, -4.8), 18.0, Color(0.88, 0.34, 0.44))
	_record_audit(bld, 2, "manor_rooftop_tea_table", "玫瑰花园下午茶圆桌", Vector3(2.8, turf_y, -4.8), Vector3(2.2, 0.9, 1.3), "rooftop_prop", turf_y)


func _build_manor_garden_walkway(bld: Dictionary, ry: float) -> void:
	## Warm flagstone garden stepping walkway connecting Fountain -> Rose Trellises -> Open Rose Pergola (0 ZF2).
	var rg: Node3D = bld.get("rooftop_grp", null) as Node3D
	if rg == null:
		return
	var wroot := Node3D.new()
	wroot.name = "ManorGardenWalkway"
	rg.add_child(wroot)
	_mats.mark_no_batch(wroot)

	var stone_m: Material = _mats.get_world_mat("plaza_flagstone", Vector2(1.4, 1.4), Color(0.98, 0.94, 0.88))
	var curb_m: Material = _mats.get_world_mat("curb_stone", Vector2(1.4, 1.4), Color(0.94, 0.88, 0.82))
	var cy: float = ry + 0.020  # [ry-0.028, ry+0.068], >= 0.028m clear of GardenTurf [ry, ry+0.035]
	var pavers: Array = [
		# West-East walk from Fountain (-4.8, 3.4) to Open Rose Pergola (6.0, 2.2)
		[Vector2(-2.9, 2.2), Vector2(1.12, 1.18)],
		[Vector2(-1.6, 2.2), Vector2(1.08, 1.18)],
		[Vector2(-0.2, 2.2), Vector2(1.24, 1.24)],
		[Vector2( 1.2, 2.2), Vector2(1.12, 1.18)],
		[Vector2( 2.5, 2.2), Vector2(1.08, 1.18)],
		[Vector2( 3.8, 2.2), Vector2(1.12, 1.18)],
		[Vector2( 5.1, 2.2), Vector2(1.18, 1.34)],
		# South-North rose-trellis path through (-0.4, 5.2) and (0.0, -5.0)
		[Vector2(-0.4, 6.2), Vector2(1.14, 0.96)],
		[Vector2(-0.4, 5.0), Vector2(1.14, 1.04)],
		[Vector2(-0.3, 3.7), Vector2(1.14, 1.10)],
		[Vector2(-0.1, 0.7), Vector2(1.14, 1.18)],
		[Vector2( 0.0,-0.8), Vector2(1.14, 1.18)],
		[Vector2( 0.0,-2.3), Vector2(1.14, 1.18)],
		[Vector2( 0.0,-3.7), Vector2(1.14, 1.08)],
		[Vector2( 0.0,-5.0), Vector2(1.14, 1.04)],
		# Fountain SE step-out for florist Ivy + Tea-table spur
		[Vector2(-3.0, 5.1), Vector2(1.20, 1.10)],
		[Vector2( 1.3,-3.4), Vector2(1.04, 1.04)],
		[Vector2( 2.6,-3.2), Vector2(1.04, 1.04)],
	]
	for pi in range(pavers.size()):
		var pa: Array = pavers[pi] as Array
		var pt: Vector2 = pa[0] as Vector2
		var sz: Vector2 = pa[1] as Vector2
		_add_local_box(wroot, "GardenPaver_%d" % pi, Vector3(pt.x, cy, pt.y), Vector3(sz.x, 0.096, sz.y), stone_m if (pi % 2 == 0) else curb_m)


func _add_rose_trellis_arch(
	bld: Dictionary,
	tname: String,
	local_base: Vector3,
	yaw_deg: float,
	oak_m: Material,
	foliage_m: Material,
	rose_a: StandardMaterial3D,
	rose_b: StandardMaterial3D
) -> void:
	var rg: Node3D = bld.get("rooftop_grp", null) as Node3D
	if rg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = tname
	root.position = local_base
	root.rotation_degrees.y = yaw_deg
	rg.add_child(root)
	_mats.mark_no_batch(root)

	var by: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	for sx in [-1.15, 1.15]:
		_add_local_box(root, "TrellisPost_%d" % int(sx), Vector3(sx, 1.24, 0.0), Vector3(0.14, 2.48, 0.14), oak_m)
		_add_local_box(root, "TrellisVine_%d" % int(sx), Vector3(sx, 1.22, 0.0), Vector3(0.24, 1.92, 0.24), foliage_m)
		_add_local_cyl(root, "TrellisRoseA_%d" % int(sx), Vector3(sx, 1.05, 0.12), 0.11, 0.12, rose_a)
		_add_local_cyl(root, "TrellisRoseB_%d" % int(sx), Vector3(sx, 1.72, -0.12), 0.11, 0.12, rose_b)
		R33Kit.add_cyl_furniture_col(bld, "%s_PostCol_%d" % [tname, int(sx)], local_base + by * Vector3(sx, 1.24, 0.0), 0.20, 2.48, R33Kit.LAYER_SOLID)

	_add_local_box(root, "TrellisTopBeam", Vector3(0.0, 2.54, 0.0), Vector3(2.74, 0.14, 0.46), oak_m)
	_add_local_box(root, "TrellisTopVine", Vector3(0.0, 2.66, 0.0), Vector3(2.42, 0.14, 0.42), foliage_m)
	for rx in [-0.72, 0.0, 0.72]:
		_add_local_cyl(root, "TrellisTopRose_%.1f" % rx, Vector3(rx, 2.75, 0.0), 0.14, 0.12, rose_a if absf(rx) > 0.1 else rose_b)


func _build_brass_globe_stand(bld: Dictionary, floor_idx: int, local_base: Vector3) -> void:
	var fg: Node3D = _floor_group(bld, floor_idx)
	if fg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = "MayorBrassGlobe"
	root.position = local_base
	fg.add_child(root)
	_mats.mark_no_batch(root)

	var oak_m: Material = _mats.get_world_mat("wood_oak_furniture", Vector2.ONE, Color(0.84, 0.72, 0.60))
	var brass_m: StandardMaterial3D = _make_std_mat(Color(0.88, 0.70, 0.28), 0.26, 0.88)
	var globe_m: Material = _mats.get_world_mat("plaster_sage_trim", Vector2(2.0, 2.0), Color(0.62, 0.78, 0.74))

	_add_local_cyl(root, "PedestalBase", Vector3(0.0, 0.08, 0.0), 0.42, 0.16, oak_m, 0.34)
	_add_local_cyl(root, "PedestalCol", Vector3(0.0, 0.46, 0.0), 0.10, 0.62, oak_m)
	_add_local_cyl(root, "EquatorRing", Vector3(0.0, 1.06, 0.0), 0.48, 0.06, brass_m)
	_add_local_box(root, "MeridianArc", Vector3(0.0, 1.06, 0.0), Vector3(0.86, 0.86, 0.06), brass_m, Vector3(0.0, 22.0, 23.0))

	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.36
	sm.height = 0.72
	var gmi: MeshInstance3D = MeshInstance3D.new()
	gmi.name = "GlobeSphere"
	gmi.mesh = sm
	gmi.position = Vector3(0.0, 1.06, 0.0)
	gmi.material_override = globe_m
	root.add_child(gmi)
	_mats.mark_no_batch(gmi)

	R33Kit.add_cyl_furniture_col(bld, "MayorBrassGlobe_CylCol", local_base + Vector3(0.0, 0.76, 0.0), 0.48, 1.52, R33Kit.LAYER_SOLID)
