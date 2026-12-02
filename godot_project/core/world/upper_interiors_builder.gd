extends Node
class_name UpperInteriorsBuilder

## Round 33 Upper / Crown District In-Place Seamless Multi-Floor & Rooftop Builder:
## Builds unified in-place 2-floor buildings (plus walkable rooftop terraces &
## exterior staircases) via BuildingKitR33.build_in_place_building(...):
##   - Full 3D facade relief craft (guild / chapel / mayor) + lower_wall_tex masonry ground floors
##   - Floor-bound exterior stairs (attach_floor_idx 0/1) & rooftop landings parented under rooftop_grp (zero floating during 1F cutaway)
##   - Tall 1F central pillars registered in bld["occluder_nodes"] for 3A stage cutaway LOS fading
##   - Sealed < 0.90m exterior wall-to-stair crevices via BuildingKit.seal_wall_stair_crevice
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
const BuildingKit = preload("res://core/world/building_kit_r33.gd")
const Materials = preload("res://core/materials.gd")
const MidBuilder = preload("res://core/world/mid_interiors_builder.gd")
const Chapel = preload("res://core/world/upper_interiors_chapel.gd")

const LAYER_WALKABLE: int = 1
const LAYER_SOLID: int = 2
const LAYER_GUARDRAIL: int = 32

var _world_parent: Node3D = null
var _mats: Materials = null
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
		_mats = p_mats_or_contract as Materials
		_contract = p_contract
	else:
		_mats = p_int_or_mats as Materials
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
	Chapel.build_windbell_chapel(self)
	Chapel.build_mayor_manor(self)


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
	lines: Array
) -> void:
	var typed_lines: Array[String] = []
	for lv: Variant in lines:
		typed_lines.append(str(lv))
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
		"lines": typed_lines,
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
	lines: Array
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
	BuildingKit.add_floor_prop_box(
		bld, _mats, floor_idx, rname + "_Shoe",
		mid + Vector3(0.0, 0.04, 0.0), Vector3(length, 0.08, 0.14),
		rail_tex, 1.4, tint, -yaw_deg, true, BuildingKit.LAYER_GUARDRAIL
	)
	BuildingKit.add_floor_prop_box(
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
		BuildingKit.add_floor_prop_box(
			bld, _mats, floor_idx, "%s_Post_%d" % [rname, i],
			p_pos + Vector3(0.0, 0.495, 0.0), Vector3(pw, 0.81, pw),
			rail_tex, 1.2, tint.darkened(0.08), -yaw_deg, false
		)
	var rb: StaticBody3D = _rail_body(bld)
	if rb != null:
		BuildingKit._add_col_shape(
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

	BuildingKit._add_vis_box(
		col_root, _mats, cname + "_Plinth",
		Vector3(0.0, base_h * 0.5, 0.0),
		Vector3(pw, base_h, pw), cap_tex, 1.2, tint, 0.0
	)
	var mi: MeshInstance3D = _mats.add_cylinder_pillar(
		col_root, cname + "_Shaft",
		Vector3(0.0, base_h + 0.01, 0.0),
		radius_m, shaft_h - 0.02, shaft_tex, 12, 2.2, tint, false, BuildingKit.LAYER_SOLID, false
	)
	if mi != null:
		_mats.mark_no_batch(mi)
	BuildingKit._add_vis_box(
		col_root, _mats, cname + "_Cap",
		Vector3(0.0, base_h + shaft_h + cap_h * 0.5, 0.0),
		Vector3(pw, cap_h, pw), cap_tex, 1.2, tint, 0.0
	)
	BuildingKit.add_cyl_furniture_col(
		bld, cname + "_CylCol",
		base_pos + Vector3(0.0, height_m * 0.5, 0.0),
		radius_m * 1.18, height_m, BuildingKit.LAYER_SOLID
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

		BuildingKit._add_vis_box(root, _mats, "LandingDeck", Vector3(cx, total_h - 0.09, cz), Vector3(span_x, 0.18, span_z), "wood_planks_oak", 2.0)
		BuildingKit._add_col_shape(_walk_body(bld), lname + "_WalkCol", Vector3(cx, total_h - 0.09, (slab_edge_z + outer_z - sgn_z * 0.18) * 0.5), Vector3(span_x + 0.20, 0.18, absf(outer_z - slab_edge_z) + 0.24))
		BuildingKit._add_vis_box(root, _mats, "LandingDeckSaddle", Vector3(cx, total_h + 0.015, slab_edge_z), Vector3(span_x - 0.16, 0.03, 0.28), "wood_oak_furniture", 1.4)

		var wall_z: float = sgn_z * (D * 0.5)
		var led_cz: float = (inner_z + sgn_z * 0.04 + outer_z - sgn_z * 0.04) * 0.5
		var led_d: float = maxf(0.4, absf(outer_z - inner_z) - 0.08)
		for gx in [s_min + 0.28, s_max - 0.28]:
			BuildingKit._add_vis_box(root, _mats, "Ledger_%.1f" % gx, Vector3(gx, total_h - 0.24, led_cz), Vector3(0.18, 0.18, led_d), "timber_beam_dark", 1.8)
			var brace: MeshInstance3D = BuildingKit._add_vis_box(root, _mats, "Corbel_%.1f" % gx, Vector3(gx, total_h - 0.72, wall_z + sgn_z * (span_z * 0.45)), Vector3(0.12, 0.16, span_z * 1.15), "timber_beam_dark", 1.8)
			brace.rotation_degrees.x = -sgn_z * 36.0
			BuildingKit._add_col_shape(_solid_body(bld), "%s_CorbelCol_%.1f" % [lname, gx], Vector3(gx, total_h - 0.52, cz), Vector3(0.24, 0.68, span_z))

		# Outer edge + East end guardrails (West end s_min stays open for 2F->RF stair top)
		var oz_rail: float = outer_z - sgn_z * 0.14
		var wx_rail: float = s_min + 0.14
		var ex_rail: float = s_max - 0.14
		BuildingKit._add_vis_box(root, _mats, "OuterPostW", Vector3(wx_rail, post_cy, oz_rail), Vector3(0.20, post_h, 0.20), "timber_beam_dark", 1.2)
		BuildingKit._add_vis_box(root, _mats, "OuterPostE", Vector3(ex_rail, post_cy, oz_rail), Vector3(0.20, post_h, 0.20), "timber_beam_dark", 1.2)
		var o_len_x: float = maxf(0.4, (ex_rail - wx_rail) - 0.12)
		BuildingKit._add_vis_box(root, _mats, "LandingHandrailOuter", Vector3(cx, total_h + rh - 0.05, oz_rail), Vector3(o_len_x, 0.08, 0.08), "wood_oak_furniture", 1.6)
		BuildingKit._add_vis_box(root, _mats, "LandingGuardrailBaseOuter", Vector3(cx, total_h + 0.10, oz_rail), Vector3(o_len_x, 0.26, 0.08), "curb_stone", 1.6)
		BuildingKit._add_col_shape(rb, lname + "_OuterRailCol", Vector3(cx, total_h + rh * 0.55, oz_rail), Vector3(span_x, rh + 0.12, 0.22))

		var e_z0: float = inner_z + sgn_z * 0.035
		var e_z1: float = oz_rail - sgn_z * 0.065
		var e_cz: float = (e_z0 + e_z1) * 0.5
		var e_len_z: float = maxf(0.3, absf(e_z1 - e_z0))
		BuildingKit._add_vis_box(root, _mats, "LandingHandrailEast", Vector3(ex_rail, total_h + rh - 0.05, e_cz), Vector3(0.09, 0.08, e_len_z), "wood_oak_furniture", 1.6)
		BuildingKit._add_vis_box(root, _mats, "LandingGuardrailBaseEast", Vector3(ex_rail, total_h + 0.10, e_cz), Vector3(0.09, 0.26, e_len_z), "curb_stone", 1.6)
		BuildingKit._add_col_shape(rb, lname + "_EastRailCol", Vector3(ex_rail, total_h + rh * 0.55, cz), Vector3(0.22, rh + 0.12, span_z))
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
	BuildingKit._add_vis_box(root, _mats, "LandingDeck", Vector3(cx, total_h - 0.09, cz), Vector3(span_x, 0.18, span_z), "wood_planks_oak", 2.0)
	BuildingKit._add_col_shape(_walk_body(bld), lname + "_WalkCol", Vector3((slab_edge_x + outer_x - sgn * 0.18) * 0.5, total_h - 0.09, cz), Vector3(absf(outer_x - slab_edge_x) + 0.24, 0.18, span_z + 0.20))
	# Proud +0.03m threshold saddle bridging the 0.028m expansion gap visually
	BuildingKit._add_vis_box(root, _mats, "LandingDeckSaddle", Vector3(slab_edge_x, total_h + 0.015, cz), Vector3(0.28, 0.03, span_z - 0.16), "wood_oak_furniture", 1.4)

	# Diagonal timber corbel brackets anchored directly into the solid building wall (0 floating, 0 ZF2!)
	var wall_x: float = sgn * (W * 0.5)
	var led_cx: float = (inner_x + sgn * 0.04 + outer_x - sgn * 0.04) * 0.5
	var led_w: float = maxf(0.4, absf(outer_x - inner_x) - 0.08)
	for gz in [s_min + 0.28, s_max - 0.28]:
		BuildingKit._add_vis_box(root, _mats, "Ledger_%.1f" % gz, Vector3(led_cx, total_h - 0.24, gz), Vector3(led_w, 0.18, 0.18), "timber_beam_dark", 1.8)
		var brace: MeshInstance3D = BuildingKit._add_vis_box(root, _mats, "Corbel_%.1f" % gz, Vector3(wall_x + sgn * (span_x * 0.45), total_h - 0.72, gz), Vector3(span_x * 1.15, 0.16, 0.12), "timber_beam_dark", 1.8)
		brace.rotation_degrees.z = sgn * 36.0
		BuildingKit._add_col_shape(_solid_body(bld), "%s_CorbelCol_%.1f" % [lname, gz], Vector3(cx, total_h - 0.52, gz), Vector3(span_x, 0.68, 0.24))

	# Guardrails on outer edge + North end (leaving South end open for the 2F->RF stair top!)
	# Each rail/base clears deck edges & post faces by >= 0.03m to guarantee 0 ZF2.
	var ox_rail: float = outer_x - sgn * 0.14
	var nz_rail: float = s_min + 0.14
	var sz_rail: float = s_max - 0.14
	BuildingKit._add_vis_box(root, _mats, "OuterPostN", Vector3(ox_rail, post_cy, nz_rail), Vector3(0.20, post_h, 0.20), "timber_beam_dark", 1.2)
	BuildingKit._add_vis_box(root, _mats, "OuterPostS", Vector3(ox_rail, post_cy, sz_rail), Vector3(0.20, post_h, 0.20), "timber_beam_dark", 1.2)
	var o_len_z: float = maxf(0.4, (sz_rail - nz_rail) - 0.12)  # ends 0.04m inside posts
	BuildingKit._add_vis_box(root, _mats, "LandingHandrailOuter", Vector3(ox_rail, total_h + rh - 0.05, cz), Vector3(0.08, 0.08, o_len_z), "wood_oak_furniture", 1.6)
	BuildingKit._add_vis_box(root, _mats, "LandingGuardrailBaseOuter", Vector3(ox_rail, total_h + 0.10, cz), Vector3(0.08, 0.26, o_len_z), "curb_stone", 1.6)
	BuildingKit._add_col_shape(rb, lname + "_OuterRailCol", Vector3(ox_rail, total_h + rh * 0.55, cz), Vector3(0.22, rh + 0.12, span_z))

	var n_x0: float = inner_x + sgn * 0.035
	var n_x1: float = ox_rail - sgn * 0.065  # 0.035m inside OuterPostN, 0.025m clear of Outer rail
	var n_cx: float = (n_x0 + n_x1) * 0.5
	var n_len_x: float = maxf(0.3, absf(n_x1 - n_x0))
	BuildingKit._add_vis_box(root, _mats, "LandingHandrailNorth", Vector3(n_cx, total_h + rh - 0.05, nz_rail), Vector3(n_len_x, 0.08, 0.09), "wood_oak_furniture", 1.6)
	BuildingKit._add_vis_box(root, _mats, "LandingGuardrailBaseNorth", Vector3(n_cx, total_h + 0.10, nz_rail), Vector3(n_len_x, 0.26, 0.09), "curb_stone", 1.6)
	BuildingKit._add_col_shape(rb, lname + "_NorthRailCol", Vector3(cx, total_h + rh * 0.55, nz_rail), Vector3(span_x, rh + 0.12, 0.22))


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
		BuildingKit._add_col_shape(sb, cname + "_Col", local_base + Vector3(0.0, 0.44, 0.0), Vector3(width_m + 0.14, 0.88, 0.56), Vector3(0.0, yaw_deg, 0.0))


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
		BuildingKit._add_col_shape(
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
		BuildingKit._add_col_shape(sb, rname + "_Col", local_base + Vector3(0.0, 0.75, 0.0), Vector3(1.24, 1.50, 0.50), Vector3(0.0, yaw_deg, 0.0))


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

	var bld: Dictionary = BuildingKit.build_in_place_building(_world_parent, _mats, {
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
	BuildingKit.add_2f_balcony_and_door(bld, _mats, "east", 4.6, -0.40, 3.2, 2.20, "tavern", [
		{"edge": "left",  "s0": -1.10, "s1": 1.10},
		{"edge": "right", "s0": -1.10, "s1": 1.10},
	])
	BuildingKit.add_exterior_staircase(
		bld, _mats, "GuildExtStair_1F_2F",
		Vector3(13.16, -0.20, 8.60), Vector3(13.16, 4.57, 2.03),
		1.80, 14, "stone_foundation", "timber_beam_dark", 0
	)
	BuildingKit.seal_wall_stair_crevice(bld, _mats, "GuildEastCreviceSeal_Lo", Vector3(12.0475, 0.275, 6.45), Vector3(0.045, 1.35, 3.90), "stone_foundation", 0)
	BuildingKit.seal_wall_stair_crevice(bld, _mats, "GuildEastCreviceSeal_Hi", Vector3(12.0475, 0.95, 3.29), Vector3(0.045, 2.70, 2.34), "stone_foundation", 0)
	_record_audit(bld, 0, "guild_ext_stair_1f_2f", "行会东翼外石梯", Vector3(13.16, -0.20, 5.30), Vector3(1.80, 4.8, 6.6), "stair", -0.20)
	BuildingKit.add_exterior_staircase(
		bld, _mats, "GuildExtStair_2F_RF",
		Vector3(13.16, 4.60, -1.23), Vector3(13.16, 9.17, -7.19),
		1.80, 14, "wood_oak_furniture", "timber_beam_dark", 1
	)
	_record_audit(bld, 1, "guild_ext_stair_2f_rf", "行会屋顶观星阶梯", Vector3(13.16, 4.60, -1.05), Vector3(1.80, 4.6, 6.0), "stair")
	_add_rooftop_stair_landing(bld, "GuildRooftopLanding", "east", -9.12, -7.23, 2.20)
	BuildingKit.apply_building_facade_craft(bld, _mats, facade_style)

	# Grand NW Interior Staircase: 1F (0.0m) -> 2F (+4.6m)
	BuildingKit.add_interior_staircase(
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
	BuildingKit.add_floor_rug(bld, _mats, 0, "GuildEntryRunner", Vector3(0.0, 0.0, 4.12), Vector2(3.0, 6.46), 0.0, Color(0.76, 0.22, 0.18))
	BuildingKit.add_floor_rug(bld, _mats, 0, "GuildSandboxCarpet", Vector3(0.0, 0.0, -1.2), Vector2(5.4, 4.0), 0.0, Color(0.56, 0.72, 0.94))

	_build_guild_war_sandbox(bld, 0, Vector3(0.0, 0.0, -1.2))
	_record_audit(bld, 0, "guild_war_sandbox", "晨风镇全景沙盘桌", Vector3(0.0, 0.0, -1.2), Vector3(3.2, 1.24, 2.3), "hero_prop")

	_build_guild_bounty_board(bld, 0, Vector3(6.6, 0.0, -5.0), -28.0)
	_record_audit(bld, 0, "guild_bounty_board_prop", "发光悬赏委托木牌坊", Vector3(6.6, 0.0, -5.0), Vector3(2.8, 2.55, 0.72), "hero_prop")

	BuildingKit.add_counter(bld, _mats, 0, "GuildReceptionCounter", Vector3(0.0, 0.0, -6.7), 4.4, 0.85, 1.04, 0.0, "wood_oak_furniture")
	_record_audit(bld, 0, "guild_reception_counter", "行会前台接待柜台", Vector3(0.0, 0.0, -6.7), Vector3(4.4, 1.04, 0.85))
	var fg0: Node3D = _floor_group(bld, 0)
	if fg0 != null:
		_add_reading_lamp(fg0, "GuildDeskLamp", Vector3(-1.55, 1.04, -6.65))
		_add_open_tome_stack(fg0, "GuildLedgerBook", Vector3(0.85, 1.04, -6.68), 8.0, Color(0.45, 0.16, 0.14))

	BuildingKit.add_oak_table_set(bld, _mats, 0, "GuildBriefing_East", Vector3(7.5, 0.0, -0.6), Vector2(2.6, 1.2), 90.0, true, true)
	_record_audit(bld, 0, "guild_briefing_east", "东翼战术简报长桌", Vector3(7.5, 0.0, -0.6), Vector3(1.2, 0.82, 2.6))
	BuildingKit.add_oak_table_set(bld, _mats, 0, "GuildBriefing_SE", Vector3(6.8, 0.0, 4.4), Vector2(2.4, 1.15), -20.0, true, true)
	_record_audit(bld, 0, "guild_briefing_se", "南东冒险者议事桌", Vector3(6.8, 0.0, 4.4), Vector3(2.4, 0.82, 1.15))
	BuildingKit.add_oak_table_set(bld, _mats, 0, "GuildBriefing_SW", Vector3(-6.4, 0.0, 6.2), Vector2(2.2, 1.1), 15.0, true, true)
	_record_audit(bld, 0, "guild_briefing_sw", "南西候命长桌", Vector3(-6.4, 0.0, 6.2), Vector3(2.2, 0.82, 1.1))

	BuildingKit.add_crate_stack(bld, _mats, 0, "GuildSupplyCrates", Vector3(9.4, 0.0, -6.6), -18.0, "market_fruit_crates")
	_record_audit(bld, 0, "guild_supply_crates", "行会补给木箱堆", Vector3(9.4, 0.0, -6.6), Vector3(1.4, 1.1, 1.2))

	BuildingKit.add_pennant_banner(bld, _mats, "north", "GuildBanner_N_CenterL", Vector3(-1.45, 1.98, -8.56), 0.86, 1.42, 0.0, "crimson_gold")
	BuildingKit.add_pennant_banner(bld, _mats, "north", "GuildBanner_N_CenterR", Vector3( 1.45, 1.98, -8.56), 0.86, 1.42, 0.0, "crimson_gold")
	BuildingKit.add_weapon_shield_trophy(bld, _mats, "north", "GuildCrest_N_Center", Vector3(0.0, 2.08, -8.56), 1.14, 1.20, 0.0)
	BuildingKit.add_pennant_banner(bld, _mats, "east", "GuildBanner_E_Center", Vector3(11.56, 2.02, 0.0), 0.88, 1.45, -90.0, "teal_gold")
	BuildingKit.add_weapon_shield_trophy(bld, _mats, "east", "GuildShield_E_South", Vector3(11.56, 2.15, 2.6), 1.05, 1.18, -90.0)
	BuildingKit.add_pennant_banner(bld, _mats, "west", "GuildBanner_W_Center", Vector3(-11.56, 2.02, 0.0), 0.88, 1.45, 90.0, "crimson_gold")

	BuildingKit.add_floor_wall_sconce(bld, _mats, 0, "north", "GuildSconce1F_NL", Vector3(-2.6, 2.75, -8.58), 0.0, 1.9, 13.0)
	BuildingKit.add_floor_wall_sconce(bld, _mats, 0, "north", "GuildSconce1F_NR", Vector3( 2.6, 2.75, -8.58), 0.0, 1.9, 13.0)
	BuildingKit.add_floor_wall_sconce(bld, _mats, 0, "east",  "GuildSconce1F_EC", Vector3(11.58, 2.75, -2.5), -90.0, 1.8, 13.0)
	BuildingKit.add_floor_wall_sconce(bld, _mats, 0, "south", "GuildSconce1F_SW", Vector3(-3.3, 2.75, 8.58), 180.0, 1.8, 13.0)
	BuildingKit.add_floor_wall_sconce(bld, _mats, 0, "south", "GuildSconce1F_SE", Vector3( 3.3, 2.75, 8.58), 180.0, 1.8, 13.0)
	BuildingKit.add_ceiling_chandelier(bld, _mats, "GuildChandelier_Atrium", Vector3(0.0, 8.98, -1.2), 2.1, 1.15, 2.7, 19.0)
	BuildingKit.add_ceiling_chandelier(bld, _mats, "GuildChandelier_East", Vector3(7.6, 8.98, 1.6), 1.5, 0.85, 2.1, 15.0)
	BuildingKit.add_ceiling_chandelier(bld, _mats, "GuildChandelier_West", Vector3(-7.6, 8.98, 4.8), 1.5, 0.85, 2.0, 15.0)

	# -----------------------------------------------------------------------
	# 2F (y = +4.6m): Wraparound Royal Library, Oak Bookshelves (clear at East balcony door!)
	# -----------------------------------------------------------------------
	BuildingKit.add_floor_rug(bld, _mats, 1, "LibCarpet_North", Vector3(0.0, 4.6, -6.3), Vector2(8.6, 3.0), 0.0, Color(0.56, 0.72, 0.94))
	BuildingKit.add_floor_rug(bld, _mats, 1, "LibCarpet_East",  Vector3(8.2, 4.6, -0.20), Vector2(4.8, 6.8), 0.0, Color(0.58, 0.20, 0.18))
	BuildingKit.add_floor_rug(bld, _mats, 1, "LibCarpet_South", Vector3(0.0, 4.6, 5.2), Vector2(12.0, 3.6), 0.0, Color(0.56, 0.72, 0.94))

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
		BuildingKit.add_bookshelf(bld, _mats, 1, str(sp["n"]), s_pos, s_w, 3.45, float(sp["yaw"]))
		_record_audit(bld, 1, str(sp["n"]).to_lower(), "王都高耸橡木藏书架", s_pos, Vector3(s_w, 3.45, 0.6))

	# Waist-high oak folio credenzas along South 2F edge (unobstructed overhead camera sightlines)
	_add_low_oak_credenza(bld, 1, "LibCredenza_SW", Vector3(-8.8, 4.6, 8.20), 2.2, 180.0, Color(0.22, 0.38, 0.58))
	_add_low_oak_credenza(bld, 1, "LibCredenza_SE", Vector3( 8.8, 4.6, 8.20), 2.2, 180.0, Color(0.56, 0.20, 0.16))

	var fg1: Node3D = _floor_group(bld, 1)
	BuildingKit.add_oak_table_set(bld, _mats, 1, "LibStudyTable_North", Vector3(0.0, 4.6, -6.1), Vector2(2.8, 1.15), 0.0, true, false)
	_record_audit(bld, 1, "lib_study_north", "北翼学者研读长桌", Vector3(0.0, 4.6, -6.1), Vector3(2.8, 0.80, 1.15))
	BuildingKit.add_oak_table_set(bld, _mats, 1, "LibStudyTable_East", Vector3(7.6, 4.6, 0.2), Vector2(2.5, 1.10), 90.0, true, false)
	_record_audit(bld, 1, "lib_study_east", "东翼古籍阅览桌", Vector3(7.6, 4.6, 0.2), Vector3(1.10, 0.80, 2.5))
	BuildingKit.add_oak_table_set(bld, _mats, 1, "LibStudyTable_SE", Vector3(5.6, 4.6, 5.7), Vector2(2.4, 1.10), -12.0, true, false)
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

	BuildingKit.add_floor_wall_sconce(bld, _mats, 1, "north", "GuildSconce2F_NL", Vector3(-1.45, 7.15, -8.58), 0.0, 1.85, 13.0)
	BuildingKit.add_floor_wall_sconce(bld, _mats, 1, "north", "GuildSconce2F_NR", Vector3( 1.45, 7.15, -8.58), 0.0, 1.85, 13.0)
	BuildingKit.add_floor_wall_sconce(bld, _mats, 1, "east",  "GuildSconce2F_EN", Vector3(11.58, 7.15, -2.05), -90.0, 1.85, 13.0)
	BuildingKit.add_floor_wall_sconce(bld, _mats, 1, "east",  "GuildSconce2F_ES", Vector3(11.58, 7.15,  1.78), -90.0, 1.85, 13.0)
	BuildingKit.add_pennant_banner(bld, _mats, "north", "GuildBanner2F_NW", Vector3(-7.35, 6.55, -8.56), 0.80, 1.38, 0.0, "teal_gold")
	BuildingKit.add_pennant_banner(bld, _mats, "north", "GuildBanner2F_NE", Vector3( 7.35, 6.55, -8.56), 0.80, 1.38, 0.0, "teal_gold")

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

	MidBuilder.add_rooftop_grass_tufts(bld, _mats, 9.23, 330403, 56, [Rect2(4.60, -4.40, 1.80, 1.80)], _npc_anchors, _interact_anchors)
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

	BuildingKit.add_cyl_furniture_col(bld, "GuildRooftopAstrolabe_Col", astro_pos + Vector3(0.0, 0.95, 0.0), 0.72, 1.90, BuildingKit.LAYER_SOLID)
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
		BuildingKit.add_floor_prop_box(bld, _mats, 2, "GuildParapetMerlon_%d" % mi_idx, mp + Vector3(0.0, 0.66, 0.0), msz, "curb_stone", 1.8, Color(0.95, 0.93, 0.89), 0.0, true, BuildingKit.LAYER_GUARDRAIL)
		var cap_sz: Vector3 = Vector3(1.26, 0.14, 0.44) if is_z else Vector3(0.44, 0.14, 1.26)
		BuildingKit.add_floor_prop_box(bld, _mats, 2, "GuildParapetCap_%d" % mi_idx, mp + Vector3(0.0, 1.39, 0.0), cap_sz, "stone_foundation", 1.6, Color(1.02, 1.00, 0.95), 0.0, true, BuildingKit.LAYER_GUARDRAIL)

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
		BuildingKit.add_pennant_banner(pnode, _mats, "Flag_%d" % pi, Vector3(0.0, 1.95, 0.22), 0.72, 1.32, 0.0, p_style)
		BuildingKit.add_cyl_furniture_col(bld, "GuildRooftopBannerCol_%d" % pi, pp + Vector3(0.0, 1.5, 0.0), 0.30, 3.0, BuildingKit.LAYER_SOLID)
		_record_audit(bld, 2, "guild_rooftop_banner_%d" % pi, "行会露台纹章旗杆", pp, Vector3(0.60, 3.4, 0.60), "rooftop_prop", turf_y)

	# 4. Cartographer Chart Table, Oak Lookout Benches & Planters
	BuildingKit.add_rooftop_tea_table(bld, _mats, "GuildRooftopChartTable", Vector3(5.8, turf_y, 3.4), -25.0, Color(0.56, 0.72, 0.94))
	_record_audit(bld, 2, "guild_rooftop_chart_table", "行会星台海图桌", Vector3(5.8, turf_y, 3.4), Vector3(2.2, 0.9, 1.3), "rooftop_prop", turf_y)

	_add_rooftop_oak_bench(bld, "GuildRooftopBench_S", Vector3(0.0, turf_y, 6.6), 180.0)
	_add_rooftop_oak_bench(bld, "GuildRooftopBench_W", Vector3(-8.4, turf_y, -0.4), 90.0)
	_record_audit(bld, 2, "guild_rooftop_bench_s", "观星露台橡木长椅", Vector3(0.0, turf_y, 6.6), Vector3(2.2, 0.92, 0.7), "rooftop_prop", turf_y)

	BuildingKit.add_rooftop_planter(bld, _mats, "GuildPlanter_NW", Vector3(-4.0, turf_y, -6.2), Vector2(2.2, 0.8), 0.0, Color(0.54, 0.82, 0.98))
	BuildingKit.add_rooftop_planter(bld, _mats, "GuildPlanter_NE", Vector3( 2.4, turf_y, -6.2), Vector2(2.2, 0.8), 0.0, Color(0.95, 0.84, 0.44))
	BuildingKit.add_rooftop_planter(bld, _mats, "GuildPlanter_SW", Vector3(-5.2, turf_y,  6.4), Vector2(2.0, 0.8), 0.0, Color(0.54, 0.82, 0.98))
	BuildingKit.add_rooftop_planter(bld, _mats, "GuildPlanter_SE", Vector3( 5.2, turf_y,  6.4), Vector2(2.0, 0.8), 0.0, Color(0.95, 0.84, 0.44))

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
			BuildingKit._emit_quad(st, p_in0, p_ou0, p_ou1, p_in1, Vector3.UP, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
			var b_ou0 := Vector3(p_ou0.x, y0, p_ou0.z)
			var b_ou1 := Vector3(p_ou1.x, y0, p_ou1.z)
			var out_n := Vector3(cos((a0 + a1) * 0.5), 0.0, sin((a0 + a1) * 0.5))
			BuildingKit._emit_quad(st, p_ou0, b_ou0, b_ou1, p_ou1, out_n, Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))
			var b_in0 := Vector3(p_in0.x, y0, p_in0.z)
			var b_in1 := Vector3(p_in1.x, y0, p_in1.z)
			BuildingKit._emit_quad(st, p_in1, b_in1, b_in0, p_in0, -out_n, Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))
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
			BuildingKit._emit_quad(st_t, c00 + Vector3(0, y1, 0), c10 + Vector3(0, y1, 0), c11 + Vector3(0, y1, 0), c01 + Vector3(0, y1, 0), Vector3.UP, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
			BuildingKit._emit_quad(st_t, c10 + Vector3(0, y1, 0), c10 + Vector3(0, y0, 0), c11 + Vector3(0, y0, 0), c11 + Vector3(0, y1, 0), fwd, Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0))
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
		BuildingKit.add_cyl_furniture_col(bld, ln.name + "_CylCol", lpos + Vector3(0.0, 0.58, 0.0), 0.38, 1.16, BuildingKit.LAYER_SOLID)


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
	BuildingKit._add_col_shape(_solid_body(bld), bname + "_Col", local_base + Vector3(0.0, 0.50, 0.0), Vector3(2.20, 1.00, 0.68), Vector3(0.0, yaw_deg, 0.0))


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
		BuildingKit._add_col_shape(sb, "GuildWarSandbox_Col", local_base + Vector3(0.0, 0.64, 0.0), Vector3(3.24, 1.28, 2.30), Vector3.ZERO)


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
		BuildingKit._add_col_shape(sb, "GuildBountyBoard_Col", local_base + Vector3(0.0, 1.28, 0.0), Vector3(2.86, 2.56, 0.56), Vector3(0.0, yaw_deg, 0.0))


# ===========================================================================
# 2. windbell_chapel — 晨风大圣堂 (24x10.0x18m, 1F 0.0 / 2F +4.8m)
# ===========================================================================
