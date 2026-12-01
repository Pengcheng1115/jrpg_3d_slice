extends Node
class_name R31UpperInteriorsBuilder

## Round 31 Upper / Crown District Builder:
## Builds permanent exterior shells and 2-floor isolated enclosed interiors
## (6 playable floors total) for guild_hall, windbell_chapel, and mayor_manor.

const UPPER_IDS: Array[String] = ["guild_hall", "windbell_chapel", "mayor_manor"]
const Kit = preload("res://scripts/round31_multifloor_hd2d/r31_building_kit.gd")

var _ext_parent: Node3D = null
var _int_parent: Node3D = null
var _mats: R30Materials = null
var _contract: Dictionary = {}

var _exterior_shells: Array[Dictionary] = []
var _interior_halls: Array[Dictionary] = []
var _npc_anchors: Array[Dictionary] = []
var _shop_anchors: Array[Dictionary] = []
var _interact_anchors: Array[Dictionary] = []
var _audit_items: Array[Dictionary] = []
var _sway_bells: Array[Dictionary] = []
var _anim_t: float = 0.0


func setup(
	p_ext_parent: Node3D,
	p_int_parent: Node3D,
	p_mats: R30Materials,
	p_contract: Dictionary
) -> void:
	_ext_parent = p_ext_parent
	_int_parent = p_int_parent
	_mats = p_mats
	_contract = p_contract


func build_all() -> void:
	_exterior_shells.clear()
	_interior_halls.clear()
	_npc_anchors.clear()
	_shop_anchors.clear()
	_interact_anchors.clear()
	_audit_items.clear()
	_sway_bells.clear()
	_anim_t = 0.0

	if _ext_parent == null or _int_parent == null or _mats == null:
		return

	_build_guild_hall()
	_build_windbell_chapel()
	_build_mayor_manor()


func get_exterior_shells() -> Array[Dictionary]:
	return _exterior_shells


func get_interior_halls() -> Array[Dictionary]:
	return _interior_halls


func get_npc_anchors() -> Array[Dictionary]:
	return _npc_anchors


func get_shop_anchors() -> Array[Dictionary]:
	return _shop_anchors


func get_interact_anchors() -> Array[Dictionary]:
	return _interact_anchors


func get_audit_items() -> Array[Dictionary]:
	return _audit_items


func step_animations(dt: float) -> void:
	_anim_t += maxf(0.0, dt)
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


# ===========================================================================
# Contract & Geometry Helpers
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


func _hall_floor_y(hall: Dictionary, floor_idx: int) -> float:
	var floors_v: Variant = hall.get("floors", [])
	if floors_v is Array:
		for fv in floors_v as Array:
			if fv is Dictionary:
				var fd: Dictionary = fv as Dictionary
				if int(fd.get("idx", 0)) == floor_idx:
					return float(fd.get("y_local", 0.0))
	return 0.0


func _hall_world_pos(hall: Dictionary, local_pos: Vector3) -> Vector3:
	var po: Vector3 = hall.get("pocket_origin", Vector3.ZERO) as Vector3
	return po + local_pos


func _record_audit(
	hall: Dictionary,
	floor_idx: int,
	id_str: String,
	name_zh: String,
	local_base: Vector3,
	size_v: Vector3,
	kind: String = "interior_prop"
) -> void:
	var po: Vector3 = hall.get("pocket_origin", Vector3.ZERO) as Vector3
	var fy: float = _hall_floor_y(hall, floor_idx)
	_audit_items.append({
		"id": id_str,
		"name_zh": name_zh,
		"space": str(hall.get("id", "")),
		"floor_idx": floor_idx,
		"floor_y": po.y + fy,
		"pos": po + local_base,
		"size": size_v,
		"kind": kind,
	})


func _register_shell_and_hall(ext_b: Dictionary, hall: Dictionary) -> void:
	_exterior_shells.append(ext_b)
	_interior_halls.append(hall)
	for ext_aud_v in ext_b.get("audit_items", []):
		if ext_aud_v is Dictionary:
			_audit_items.append(ext_aud_v as Dictionary)
	for hall_aud_v in hall.get("audit_items", []):
		if hall_aud_v is Dictionary:
			_audit_items.append(hall_aud_v as Dictionary)


func _add_npc(
	hall: Dictionary,
	floor_idx: int,
	npc_id: String,
	name_zh: String,
	char_key: String,
	local_pos: Vector3,
	yaw_deg: float,
	service: String,
	lines: Array[String]
) -> void:
	_npc_anchors.append({
		"id": npc_id,
		"name": name_zh,
		"char_key": char_key,
		"space": str(hall.get("id", "")),
		"floor_idx": floor_idx,
		"pos": _hall_world_pos(hall, local_pos),
		"yaw": yaw_deg,
		"service": service,
		"lines": lines,
	})


func _add_interact(
	hall: Dictionary,
	floor_idx: int,
	anchor_id: String,
	label_zh: String,
	kind: String,
	service: String,
	local_pos: Vector3,
	radius_m: float,
	lines: Array[String]
) -> void:
	_interact_anchors.append({
		"id": anchor_id,
		"label": label_zh,
		"kind": kind,
		"service": service,
		"space": str(hall.get("id", "")),
		"floor_idx": floor_idx,
		"pos": _hall_world_pos(hall, local_pos),
		"radius": radius_m,
		"lines": lines,
	})


func _floor_group(hall: Dictionary, floor_idx: int) -> Node3D:
	var fgs_v: Variant = hall.get("floor_groups", {})
	if fgs_v is Dictionary:
		var fgs: Dictionary = fgs_v as Dictionary
		if fgs.has(floor_idx) and fgs[floor_idx] is Node3D:
			return fgs[floor_idx] as Node3D
	return hall.get("pocket_root", null) as Node3D


func _solid_body(hall: Dictionary) -> StaticBody3D:
	return hall.get("solid_body", null) as StaticBody3D


func _rail_body(hall: Dictionary) -> StaticBody3D:
	return hall.get("rail_body", null) as StaticBody3D


# ===========================================================================
# Shared Prop & Architectural Helpers (Zero ZF2 / COL2 / SF)
# ===========================================================================
func _has_existing_rail_near(hall: Dictionary, local_pos: Vector3, max_dist: float = 0.65) -> bool:
	var rb: StaticBody3D = _rail_body(hall)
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
	hall: Dictionary,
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
	if _has_existing_rail_near(hall, mid + Vector3(0.0, 0.50, 0.0), 0.70):
		return
	var yaw_deg: float = rad_to_deg(atan2(span.z, span.x))
	# Bottom shoe rail rests on floor (y + 0.04)
	Kit.add_floor_prop_box(
		hall, _mats, floor_idx, rname + "_Shoe",
		mid + Vector3(0.0, 0.04, 0.0), Vector3(length, 0.08, 0.14),
		rail_tex, 1.4, tint, -yaw_deg, true, Kit.LAYER_GUARDRAIL
	)
	# Top handrail at y + 0.96
	Kit.add_floor_prop_box(
		hall, _mats, floor_idx, rname + "_Handrail",
		mid + Vector3(0.0, 0.96, 0.0), Vector3(length, 0.10, 0.16),
		rail_tex, 1.4, tint, -yaw_deg, false
	)
	# Posts spaced cleanly every ~0.85m between shoe top (0.08) and handrail bottom (0.91)
	var post_cnt: int = maxi(2, int(round(length / 0.85)) + 1)
	var dir: Vector3 = span / length
	for i in range(post_cnt):
		var t: float = float(i) / float(maxi(1, post_cnt - 1))
		var p_pos: Vector3 = p0 + dir * (0.08 + t * maxf(0.02, length - 0.16))
		var pw: float = 0.12 if (i == 0 or i == post_cnt - 1) else 0.08
		Kit.add_floor_prop_box(
			hall, _mats, floor_idx, "%s_Post_%d" % [rname, i],
			p_pos + Vector3(0.0, 0.495, 0.0), Vector3(pw, 0.81, pw),
			rail_tex, 1.2, tint.darkened(0.08), -yaw_deg, false
		)
	# Continuous invisible guardrail collider blocking falls
	var rb: StaticBody3D = _rail_body(hall)
	if rb != null:
		Kit._add_col_shape(
			rb, rname + "_GuardCol",
			mid + Vector3(0.0, 0.55, 0.0), Vector3(length, 1.08, 0.22), Vector3(0.0, -yaw_deg, 0.0)
		)


func _add_atrium_guardrails(
	hall: Dictionary,
	floor_idx: int,
	prefix: String,
	rect_xz: Rect2,
	rail_tex: String = "wood_oak_furniture"
) -> void:
	var fy: float = _hall_floor_y(hall, floor_idx)
	var m: float = 0.12
	var x0: float = rect_xz.position.x - m
	var x1: float = rect_xz.position.x + rect_xz.size.x + m
	var z0: float = rect_xz.position.y - m
	var z1: float = rect_xz.position.y + rect_xz.size.y + m
	_add_balcony_rail_segment(hall, floor_idx, prefix + "_N", Vector3(x0, fy, z0), Vector3(x1, fy, z0), rail_tex)
	_add_balcony_rail_segment(hall, floor_idx, prefix + "_S", Vector3(x0, fy, z1), Vector3(x1, fy, z1), rail_tex)
	_add_balcony_rail_segment(hall, floor_idx, prefix + "_W", Vector3(x0, fy, z0 + 0.10), Vector3(x0, fy, z1 - 0.10), rail_tex)
	_add_balcony_rail_segment(hall, floor_idx, prefix + "_E", Vector3(x1, fy, z0 + 0.10), Vector3(x1, fy, z1 - 0.10), rail_tex)


func _add_stair_well_guardrails(
	hall: Dictionary,
	floor_idx: int,
	prefix: String,
	open_rect: Rect2,
	entry_side: String,
	rail_tex: String = "wood_oak_furniture"
) -> void:
	var fy: float = _hall_floor_y(hall, floor_idx)
	var m: float = 0.12
	var x0: float = open_rect.position.x - m
	var x1: float = open_rect.position.x + open_rect.size.x + m
	var z0: float = open_rect.position.y - m
	var z1: float = open_rect.position.y + open_rect.size.y + m
	if entry_side != "north":
		_add_balcony_rail_segment(hall, floor_idx, prefix + "_N", Vector3(x0, fy, z0), Vector3(x1, fy, z0), rail_tex)
	if entry_side != "south":
		_add_balcony_rail_segment(hall, floor_idx, prefix + "_S", Vector3(x0, fy, z1), Vector3(x1, fy, z1), rail_tex)
	if entry_side != "west":
		_add_balcony_rail_segment(hall, floor_idx, prefix + "_W", Vector3(x0, fy, z0 + 0.10), Vector3(x0, fy, z1 - 0.10), rail_tex)
	if entry_side != "east":
		_add_balcony_rail_segment(hall, floor_idx, prefix + "_E", Vector3(x1, fy, z0 + 0.10), Vector3(x1, fy, z1 - 0.10), rail_tex)


func _add_split_column(
	hall: Dictionary,
	floor_idx: int,
	cname: String,
	base_pos: Vector3,
	height_m: float,
	radius_m: float,
	shaft_tex: String,
	cap_tex: String = "curb_stone",
	tint: Color = Color.WHITE
) -> void:
	var fg: Node3D = _floor_group(hall, floor_idx)
	if fg == null:
		return
	var base_h: float = 0.24
	var cap_h: float = 0.22
	var shaft_h: float = maxf(0.50, height_m - base_h - cap_h)
	var pw: float = radius_m * 2.35
	Kit.add_floor_prop_box(
		hall, _mats, floor_idx, cname + "_Plinth",
		base_pos + Vector3(0.0, base_h * 0.5, 0.0),
		Vector3(pw, base_h, pw), cap_tex, 1.2, tint, 0.0, false
	)
	var mi: MeshInstance3D = _mats.add_cylinder_pillar(
		fg, cname + "_Shaft",
		base_pos + Vector3(0.0, base_h + 0.01, 0.0),
		radius_m, shaft_h - 0.02, shaft_tex, 12, 2.2, tint, false, Kit.LAYER_SOLID, false
	)
	if mi != null:
		_mats.mark_no_batch(mi)
	Kit.add_floor_prop_box(
		hall, _mats, floor_idx, cname + "_Cap",
		base_pos + Vector3(0.0, base_h + shaft_h + cap_h * 0.5, 0.0),
		Vector3(pw, cap_h, pw), cap_tex, 1.2, tint, 0.0, false
	)
	var sb: StaticBody3D = _solid_body(hall)
	if sb != null:
		Kit._add_cyl_col_shape(
			sb, cname + "_Col",
			base_pos + Vector3(0.0, height_m * 0.5, 0.0),
			radius_m * 1.12, height_m
		)


func _add_velvet_chair(
	hall: Dictionary,
	floor_idx: int,
	cname: String,
	local_base: Vector3,
	yaw_deg: float,
	cushion_tint: Color = Color(0.62, 0.16, 0.18),
	scale_f: float = 1.0
) -> void:
	var fg: Node3D = _floor_group(hall, floor_idx)
	if fg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = cname
	root.position = local_base
	root.rotation_degrees.y = yaw_deg
	fg.add_child(root)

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
	_add_local_box(root, "BackPad", Vector3(0.0, seat_y + 0.37 * scale_f, -d * 0.39), Vector3(w * 0.78, 0.44 * scale_f, 0.05 * scale_f), seat_m)

	var sb: StaticBody3D = _solid_body(hall)
	if sb != null:
		Kit._add_col_shape(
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
	_add_local_box(root, "Cover", Vector3(0.0, 0.02, 0.0), Vector3(0.42, 0.035, 0.30), cover_m)
	_add_local_box(root, "PageL", Vector3(-0.095, 0.048, 0.0), Vector3(0.18, 0.028, 0.26), page_m, Vector3(0.0, 0.0, -7.0))
	_add_local_box(root, "PageR", Vector3(0.095, 0.048, 0.0), Vector3(0.18, 0.028, 0.26), page_m, Vector3(0.0, 0.0, 7.0))


func _add_scroll_rack(
	hall: Dictionary,
	floor_idx: int,
	rname: String,
	local_base: Vector3,
	yaw_deg: float
) -> void:
	var fg: Node3D = _floor_group(hall, floor_idx)
	if fg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = rname
	root.position = local_base
	root.rotation_degrees.y = yaw_deg
	fg.add_child(root)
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
	var sb: StaticBody3D = _solid_body(hall)
	if sb != null:
		Kit._add_col_shape(sb, rname + "_Col", local_base + Vector3(0.0, 0.75, 0.0), Vector3(1.24, 1.50, 0.50), Vector3(0.0, yaw_deg, 0.0))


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
	return mi


# ===========================================================================
# 1. guild_hall — 冒险者总行会与王都图书馆 (24x18m, 1F 0.0m / 2F +4.6m)
# ===========================================================================
func _build_guild_hall() -> void:
	var bid: String = "guild_hall"
	var bc: Dictionary = _get_contract_building(bid)
	var center: Vector3 = _vec3_from_var(bc.get("center", [45.0, 18.0, 16.0]), Vector3(45.0, 18.0, 16.0))
	var face_xz: Vector2 = _vec2_from_var(bc.get("face_target_xz", [26.0, 36.0]), Vector2(26.0, 36.0))
	var ext_size: Vector3 = _vec3_from_var(bc.get("ext_size", [24.0, 8.4, 16.0]), Vector3(24.0, 8.4, 16.0))
	var pocket: Vector3 = _vec3_from_var(bc.get("pocket_origin", [480.0, -120.0, 0.0]), Vector3(480.0, -120.0, 0.0))
	var int_size: Vector3 = _vec3_from_var(bc.get("int_size", [24.0, 9.4, 18.0]), Vector3(24.0, 9.4, 18.0))

	var wall_tex: String = str(bc.get("wall_tex", "plaster_warm_ochre"))
	var plinth_tex: String = str(bc.get("plinth_tex", "stone_foundation"))
	var roof_tex: String = str(bc.get("roof_tex", "roof_slate_blue"))
	var floor_tex: String = str(bc.get("floor_tex", "wood_planks_oak"))
	var floor_2f_tex: String = str(bc.get("floor_2f_tex", "wood_planks_oak"))
	var win_tex: String = str(bc.get("window_tex", "window_warm_leaded"))

	var ext_b: Dictionary = Kit.build_exterior_shell(_ext_parent, _mats, {
		"id": bid,
		"name_zh": str(bc.get("name_zh", "冒险者总行会与王都图书馆")),
		"center": center,
		"face_target_xz": face_xz,
		"ext_size": ext_size,
		"floors": 2,
		"floor_2f_y": 4.6,
		"wall_tex": wall_tex,
		"plinth_tex": plinth_tex,
		"roof_tex": roof_tex,
		"window_tex": win_tex,
		"door_style": str(bc.get("door_style", "tavern")),
		"door_width": float(bc.get("door_width", 2.8)),
		"door_height": float(bc.get("door_height", 3.1)),
		"door_x": 0.0,
		"sign_kind": "guild",
		"has_chimney": true,
		"chimney_local_xz": Vector2(6.8, -4.6),
		"has_dormers": true,
	})

	var windows: Array[Dictionary] = [
		{"wall": "north", "offset": -4.8, "y": 2.45, "w": 1.8, "h": 1.8, "tex": win_tex, "floor_idx": 0},
		{"wall": "north", "offset": 5.6, "y": 2.45, "w": 1.8, "h": 1.8, "tex": win_tex, "floor_idx": 0},
		{"wall": "north", "offset": -5.4, "y": 6.95, "w": 1.8, "h": 1.9, "tex": win_tex, "floor_idx": 1},
		{"wall": "north", "offset": 0.0, "y": 6.95, "w": 2.0, "h": 1.9, "tex": win_tex, "floor_idx": 1},
		{"wall": "north", "offset": 5.4, "y": 6.95, "w": 1.8, "h": 1.9, "tex": win_tex, "floor_idx": 1},
		{"wall": "south", "offset": -6.2, "y": 2.45, "w": 1.8, "h": 1.8, "tex": win_tex, "floor_idx": 0},
		{"wall": "south", "offset": 6.2, "y": 2.45, "w": 1.8, "h": 1.8, "tex": win_tex, "floor_idx": 0},
		{"wall": "south", "offset": -6.2, "y": 6.95, "w": 1.8, "h": 1.8, "tex": win_tex, "floor_idx": 1},
		{"wall": "south", "offset": 0.0, "y": 6.95, "w": 1.8, "h": 1.8, "tex": win_tex, "floor_idx": 1},
		{"wall": "south", "offset": 6.2, "y": 6.95, "w": 1.8, "h": 1.8, "tex": win_tex, "floor_idx": 1},
		{"wall": "west", "offset": -6.4, "y": 2.45, "w": 1.6, "h": 1.8, "tex": win_tex, "floor_idx": 0},
		{"wall": "west", "offset": 6.0, "y": 2.45, "w": 1.6, "h": 1.8, "tex": win_tex, "floor_idx": 0},
		{"wall": "west", "offset": -6.4, "y": 6.95, "w": 1.6, "h": 1.8, "tex": win_tex, "floor_idx": 1},
		{"wall": "west", "offset": 6.0, "y": 6.95, "w": 1.6, "h": 1.8, "tex": win_tex, "floor_idx": 1},
		{"wall": "east", "offset": -5.6, "y": 2.45, "w": 1.8, "h": 1.8, "tex": win_tex, "floor_idx": 0},
		{"wall": "east", "offset": 5.6, "y": 2.45, "w": 1.8, "h": 1.8, "tex": win_tex, "floor_idx": 0},
		{"wall": "east", "offset": -5.6, "y": 6.95, "w": 1.8, "h": 1.8, "tex": win_tex, "floor_idx": 1},
		{"wall": "east", "offset": 5.6, "y": 6.95, "w": 1.8, "h": 1.8, "tex": win_tex, "floor_idx": 1},
	]

	var stair_open_rect: Rect2 = Rect2(-10.2, -4.69, 2.8, 8.18)
	var atrium_rect: Rect2 = Rect2(-4.4, -4.2, 8.8, 5.8)

	var hall: Dictionary = Kit.build_isolated_interior_shell(_int_parent, _mats, {
		"id": bid,
		"name_zh": "冒险者总行会与王都图书馆",
		"pocket_origin": pocket,
		"int_size": int_size,
		"floors": [
			{"idx": 0, "code": "1F", "label_zh": "悬赏大厅", "y_local": 0.0, "ceil_h": 4.6},
			{"idx": 1, "code": "2F", "label_zh": "环形藏书阁", "y_local": 4.6, "ceil_h": 4.6},
		],
		"wall_tex": wall_tex,
		"plinth_tex": plinth_tex,
		"floor_tex": floor_tex,
		"floor_2f_tex": floor_2f_tex,
		"roof_rafter_tex": "timber_beam_dark",
		"window_tex": win_tex,
		"door_style": str(bc.get("door_style", "tavern")),
		"door_width": float(bc.get("door_width", 2.8)),
		"door_height": float(bc.get("door_height", 3.1)),
		"windows": windows,
		"stair_openings": [{"floor_idx": 1, "rect_xz": stair_open_rect}],
		"atrium_rect_xz": atrium_rect,
	})

	# Grand NW Staircase: 1F (0.0m) -> 2F (+4.6m), run=8.0m, slope=29.90 deg
	Kit.add_interior_staircase(
		hall, _mats, "GuildStair_1F_2F", 0, 1,
		Vector3(-8.8, 0.0, -4.6), Vector3(-8.8, 4.6, 3.4),
		2.4, 20, "wood_oak_furniture", "timber_beam_dark"
	)
	_record_audit(hall, 0, "guild_stair_1f_2f", "行会大厅主楼梯", Vector3(-8.8, 0.0, -0.6), Vector3(2.4, 4.6, 8.0), "stair")

	# Guardrails on 2F atrium & stair cutout (skip south entry side of stair)
	_add_atrium_guardrails(hall, 1, "GuildAtriumRail", atrium_rect, "wood_oak_furniture")
	_add_stair_well_guardrails(hall, 1, "GuildStairRail", stair_open_rect, "south", "wood_oak_furniture")

	# 4 Gallery Columns (split cleanly below & above FloorSlab_2F y in [4.36, 4.60], clear of AtriumRail)
	var col_pts: Array[Vector2] = [
		Vector2(-4.96, -4.76),
		Vector2(4.96, -4.76),
		Vector2(-4.96, 2.16),
		Vector2(4.96, 2.16),
	]
	for ci in range(col_pts.size()):
		var cp: Vector2 = col_pts[ci]
		_add_split_column(hall, 0, "GuildCol1F_%d" % ci, Vector3(cp.x, 0.0, cp.y), 4.32, 0.24, "timber_beam_dark", "curb_stone", Color(0.95, 0.91, 0.85))
		_add_split_column(hall, 1, "GuildCol2F_%d" % ci, Vector3(cp.x, 4.6, cp.y), 4.52, 0.22, "timber_beam_dark", "curb_stone", Color(0.95, 0.91, 0.85))

	# -----------------------------------------------------------------------
	# 1F (y = 0.0m): War-table Sandbox, Glowing Bounty Board, Reception Counter, Tables
	# -----------------------------------------------------------------------
	Kit.add_floor_rug(hall, _mats, 0, "GuildEntryRunner", Vector3(0.0, 0.0, 4.12), Vector2(3.0, 6.46), 0.0, Color(0.76, 0.22, 0.18))
	Kit.add_floor_rug(hall, _mats, 0, "GuildSandboxCarpet", Vector3(0.0, 0.0, -1.2), Vector2(5.4, 4.0), 0.0, Color(0.56, 0.72, 0.94))

	_build_guild_war_sandbox(hall, 0, Vector3(0.0, 0.0, -1.2))
	_record_audit(hall, 0, "guild_war_sandbox", "晨风镇全景沙盘桌", Vector3(0.0, 0.0, -1.2), Vector3(3.2, 1.24, 2.3), "hero_prop")

	# Glowing Wooden Bounty Quest Board (right-front from entry camera, clear of g1 walk lines & gallery column)
	_build_guild_bounty_board(hall, 0, Vector3(6.6, 0.0, -5.0), -28.0)
	_record_audit(hall, 0, "guild_bounty_board_prop", "发光悬赏委托木牌坊", Vector3(6.6, 0.0, -5.0), Vector3(2.8, 2.55, 0.72), "hero_prop")

	# Reception Counter + Guildmaster NPC
	Kit.add_counter(hall, _mats, 0, "GuildReceptionCounter", Vector3(0.0, 0.0, -6.7), 4.4, 0.85, 1.04, 0.0, "wood_oak_furniture")
	_record_audit(hall, 0, "guild_reception_counter", "行会前台接待柜台", Vector3(0.0, 0.0, -6.7), Vector3(4.4, 1.04, 0.85))
	var fg0: Node3D = _floor_group(hall, 0)
	if fg0 != null:
		_add_reading_lamp(fg0, "GuildDeskLamp", Vector3(-1.55, 1.04, -6.65))
		_add_open_tome_stack(fg0, "GuildLedgerBook", Vector3(0.85, 1.04, -6.68), 8.0, Color(0.45, 0.16, 0.14))

	# Adventurer Briefing Tables (strictly clear of g1 straight walk paths)
	Kit.add_oak_table_set(hall, _mats, 0, "GuildBriefing_East", Vector3(7.5, 0.0, -0.6), Vector2(2.6, 1.2), 90.0, true, true)
	_record_audit(hall, 0, "guild_briefing_east", "东翼战术简报长桌", Vector3(7.5, 0.0, -0.6), Vector3(1.2, 0.82, 2.6))
	Kit.add_oak_table_set(hall, _mats, 0, "GuildBriefing_SE", Vector3(6.8, 0.0, 4.4), Vector2(2.4, 1.15), -20.0, true, true)
	_record_audit(hall, 0, "guild_briefing_se", "南东冒险者议事桌", Vector3(6.8, 0.0, 4.4), Vector3(2.4, 0.82, 1.15))
	Kit.add_oak_table_set(hall, _mats, 0, "GuildBriefing_SW", Vector3(-6.4, 0.0, 6.2), Vector2(2.2, 1.1), 15.0, true, true)
	_record_audit(hall, 0, "guild_briefing_sw", "南西候命长桌", Vector3(-6.4, 0.0, 6.2), Vector3(2.2, 0.82, 1.1))

	# Crates & supply corner under NW stairs (solidly tucked away from walk path)
	Kit.add_crate_stack(hall, _mats, 0, "GuildSupplyCrates", Vector3(9.4, 0.0, -6.6), -18.0, "market_fruit_crates")
	_record_audit(hall, 0, "guild_supply_crates", "行会补给木箱堆", Vector3(9.4, 0.0, -6.6), Vector3(1.4, 1.1, 1.2))

	# 1F Heraldic Wall Banners & Trophy Shields (strictly on solid wall piers, 0 window overlap, lowered to avoid top-edge crop)
	Kit.add_pennant_banner(hall, _mats, "north", "GuildBanner_N_CenterL", Vector3(-1.45, 1.98, -8.56), 0.86, 1.42, 0.0, "crimson_gold")
	Kit.add_pennant_banner(hall, _mats, "north", "GuildBanner_N_CenterR", Vector3(1.45, 1.98, -8.56), 0.86, 1.42, 0.0, "crimson_gold")
	Kit.add_weapon_shield_trophy(hall, _mats, "north", "GuildCrest_N_Center", Vector3(0.0, 2.08, -8.56), 1.14, 1.20, 0.0)
	Kit.add_pennant_banner(hall, _mats, "east", "GuildBanner_E_Center", Vector3(11.56, 2.02, 0.0), 0.88, 1.45, -90.0, "teal_gold")
	Kit.add_weapon_shield_trophy(hall, _mats, "east", "GuildShield_E_South", Vector3(11.56, 2.15, 2.6), 1.05, 1.18, -90.0)
	Kit.add_pennant_banner(hall, _mats, "west", "GuildBanner_W_Center", Vector3(-11.56, 2.02, 0.0), 0.88, 1.45, 90.0, "crimson_gold")

	# 1F Wall Sconces & Ceiling Chandeliers
	Kit.add_floor_wall_sconce(hall, _mats, 0, "north", "GuildSconce1F_NL", Vector3(-2.6, 2.75, -8.58), 0.0, 1.9, 13.0)
	Kit.add_floor_wall_sconce(hall, _mats, 0, "north", "GuildSconce1F_NR", Vector3(2.6, 2.75, -8.58), 0.0, 1.9, 13.0)
	Kit.add_floor_wall_sconce(hall, _mats, 0, "east", "GuildSconce1F_EC", Vector3(11.58, 2.75, -2.5), -90.0, 1.8, 13.0)
	Kit.add_floor_wall_sconce(hall, _mats, 0, "south", "GuildSconce1F_SW", Vector3(-3.3, 2.75, 8.58), 180.0, 1.8, 13.0)
	Kit.add_floor_wall_sconce(hall, _mats, 0, "south", "GuildSconce1F_SE", Vector3(3.3, 2.75, 8.58), 180.0, 1.8, 13.0)
	Kit.add_ceiling_chandelier(hall, _mats, "GuildChandelier_Atrium", Vector3(0.0, 9.16, -1.2), 2.1, 1.15, 2.7, 19.0)
	Kit.add_ceiling_chandelier(hall, _mats, "GuildChandelier_East", Vector3(7.6, 9.16, 1.6), 1.5, 0.85, 2.1, 15.0)
	Kit.add_ceiling_chandelier(hall, _mats, "GuildChandelier_West", Vector3(-7.6, 9.16, 4.8), 1.5, 0.85, 2.0, 15.0)

	# -----------------------------------------------------------------------
	# 2F (y = +4.6m): Wraparound Royal Library, 13 Oak Bookshelves, Study Desks & Scroll Racks
	# -----------------------------------------------------------------------
	Kit.add_floor_rug(hall, _mats, 1, "LibCarpet_North", Vector3(0.0, 4.6, -6.3), Vector2(8.6, 3.0), 0.0, Color(0.56, 0.72, 0.94))
	Kit.add_floor_rug(hall, _mats, 1, "LibCarpet_East", Vector3(8.2, 4.6, -0.20), Vector2(4.8, 6.8), 0.0, Color(0.58, 0.20, 0.18))
	Kit.add_floor_rug(hall, _mats, 1, "LibCarpet_South", Vector3(0.0, 4.6, 5.2), Vector2(12.0, 3.6), 0.0, Color(0.56, 0.72, 0.94))

	# 13 Towering Oak Bookshelves strictly in solid wall bays & East reading islands (0 window overlap!)
	var shelf_specs: Array[Dictionary] = [
		{"n": "LibShelf_N_FarW", "p": Vector3(-9.2, 4.6, -8.24), "w": 2.4, "yaw": 0.0},
		{"n": "LibShelf_N_MidW", "p": Vector3(-2.75, 4.6, -8.24), "w": 2.1, "yaw": 0.0},
		{"n": "LibShelf_N_MidE", "p": Vector3(2.75, 4.6, -8.24), "w": 2.1, "yaw": 0.0},
		{"n": "LibShelf_N_FarE", "p": Vector3(9.2, 4.6, -8.24), "w": 2.4, "yaw": 0.0},
		{"n": "LibShelf_E_N", "p": Vector3(11.24, 4.6, -2.75), "w": 2.3, "yaw": -90.0},
		{"n": "LibShelf_E_C", "p": Vector3(11.24, 4.6, 0.0), "w": 2.3, "yaw": -90.0},
		{"n": "LibShelf_E_S", "p": Vector3(11.24, 4.6, 2.75), "w": 2.3, "yaw": -90.0},
		{"n": "LibShelf_S_FarW", "p": Vector3(-9.5, 4.6, 8.24), "w": 2.4, "yaw": 180.0},
		{"n": "LibShelf_S_MidW", "p": Vector3(-3.1, 4.6, 8.24), "w": 2.4, "yaw": 180.0},
		{"n": "LibShelf_S_MidE", "p": Vector3(3.1, 4.6, 8.24), "w": 2.4, "yaw": 180.0},
		{"n": "LibShelf_S_FarE", "p": Vector3(9.5, 4.6, 8.24), "w": 2.4, "yaw": 180.0},
		{"n": "LibShelf_Island_NE_A", "p": Vector3(7.4, 4.6, -5.05), "w": 2.5, "yaw": 0.0},
		{"n": "LibShelf_Island_NE_B", "p": Vector3(7.4, 4.6, -5.75), "w": 2.5, "yaw": 180.0},
	]
	for sp_v in shelf_specs:
		var sp: Dictionary = sp_v as Dictionary
		var s_pos: Vector3 = sp["p"] as Vector3
		var s_w: float = float(sp["w"])
		Kit.add_bookshelf(hall, _mats, 1, str(sp["n"]), s_pos, s_w, 3.45, float(sp["yaw"]))
		_record_audit(hall, 1, str(sp["n"]).to_lower(), "王都高耸橡木藏书架", s_pos, Vector3(s_w, 3.45, 0.6))

	# 2F Scholar Study Tables with brass lamps & open tomes + Scroll Racks
	var fg1: Node3D = _floor_group(hall, 1)
	Kit.add_oak_table_set(hall, _mats, 1, "LibStudyTable_North", Vector3(0.0, 4.6, -6.1), Vector2(2.8, 1.15), 0.0, true, false)
	_record_audit(hall, 1, "lib_study_north", "北翼学者研读长桌", Vector3(0.0, 4.6, -6.1), Vector3(2.8, 0.80, 1.15))
	Kit.add_oak_table_set(hall, _mats, 1, "LibStudyTable_East", Vector3(8.1, 4.6, 0.2), Vector2(2.5, 1.10), 90.0, true, false)
	_record_audit(hall, 1, "lib_study_east", "东翼古籍阅览桌", Vector3(8.1, 4.6, 0.2), Vector3(1.10, 0.80, 2.5))
	Kit.add_oak_table_set(hall, _mats, 1, "LibStudyTable_SE", Vector3(5.6, 4.6, 5.7), Vector2(2.4, 1.10), -12.0, true, false)
	_record_audit(hall, 1, "lib_study_se", "南东藏书抄录桌", Vector3(5.6, 4.6, 5.7), Vector3(2.4, 0.80, 1.10))

	if fg1 != null:
		_add_reading_lamp(fg1, "LibLamp_N", Vector3(-0.92, 5.38, -6.12))
		_add_open_tome_stack(fg1, "LibTome_N", Vector3(0.24, 5.38, -6.05), 14.0, Color(0.20, 0.34, 0.56))
		_add_reading_lamp(fg1, "LibLamp_E", Vector3(8.12, 5.38, -0.58))
		_add_open_tome_stack(fg1, "LibTome_E", Vector3(8.08, 5.38, 0.38), -78.0, Color(0.54, 0.20, 0.16))
		_add_reading_lamp(fg1, "LibLamp_SE", Vector3(4.92, 5.38, 5.65))
		_add_open_tome_stack(fg1, "LibTome_SE", Vector3(5.85, 5.38, 5.72), 6.0, Color(0.24, 0.42, 0.28))

	_add_scroll_rack(hall, 1, "LibScrollRack_NW", Vector3(-5.8, 4.6, -6.8), 22.0)
	_record_audit(hall, 1, "lib_scroll_rack_nw", "王都卷轴藏架", Vector3(-5.8, 4.6, -6.8), Vector3(1.24, 1.50, 0.50))
	_add_scroll_rack(hall, 1, "LibScrollRack_SW", Vector3(-5.6, 4.6, 7.1), 165.0)
	_record_audit(hall, 1, "lib_scroll_rack_sw", "南翼古籍卷轴架", Vector3(-5.6, 4.6, 7.1), Vector3(1.24, 1.50, 0.50))

	# 2F Wall Sconces & Banners (strictly clear of windows, lowered to avoid top-edge crop)
	Kit.add_floor_wall_sconce(hall, _mats, 1, "north", "GuildSconce2F_NL", Vector3(-1.45, 7.15, -8.58), 0.0, 1.85, 13.0)
	Kit.add_floor_wall_sconce(hall, _mats, 1, "north", "GuildSconce2F_NR", Vector3(1.45, 7.15, -8.58), 0.0, 1.85, 13.0)
	Kit.add_floor_wall_sconce(hall, _mats, 1, "east", "GuildSconce2F_EN", Vector3(11.58, 7.15, -4.25), -90.0, 1.85, 13.0)
	Kit.add_floor_wall_sconce(hall, _mats, 1, "east", "GuildSconce2F_ES", Vector3(11.58, 7.15, 4.25), -90.0, 1.85, 13.0)
	Kit.add_pennant_banner(hall, _mats, "north", "GuildBanner2F_NW", Vector3(-7.35, 6.55, -8.56), 0.80, 1.38, 0.0, "teal_gold")
	Kit.add_pennant_banner(hall, _mats, "north", "GuildBanner2F_NE", Vector3(7.35, 6.55, -8.56), 0.80, 1.38, 0.0, "teal_gold")

	# -----------------------------------------------------------------------
	# NPCs & Interactive Anchors (space="guild_hall", explicit floor_idx)
	# -----------------------------------------------------------------------
	_add_npc(hall, 0, "guild_clerk", "行会总管 巴尔德", "guild_clerk", Vector3(0.0, 0.0, -7.45), 0.0, "guild_bounties", [
		"欢迎来到晨风冒险者总行会！大厅中央的沙盘能让你看清全城三层地势与海港航道。",
		"若有空去右侧发光木牌前接取悬赏委托，老夫随时为你核算赏金与补给。"
	])
	_add_npc(hall, 0, "guild_veteran", "老练猎手 格雷", "patron_a", Vector3(5.3, 0.0, 0.2), -90.0, "", [
		"沙盘上标注的西坡旧矿脉最近总有风铃草魔物成群出没，小队出门前记得去圣堂领一道祝福。",
		"西北那条宽橡木梯上去便是王都环形藏书阁，馆长艾琳娜正忙着整理新一批拓本呢。"
	])
	_add_npc(hall, 1, "guild_librarian", "首席馆长 艾琳娜", "villager_f", Vector3(2.2, 4.6, -5.6), 12.0, "", [
		"王都环形藏书阁收录了近两百年晨风港口的海图、风车水渠图谱与古代遗迹手札。",
		"凭栏往下看就是一楼沙盘大厅，不少学者喜欢在这里对照沙盘与古籍勘定地形。"
	])
	_add_npc(hall, 1, "guild_scholar", "王都学者 塞德里克", "patron_b", Vector3(6.6, 4.6, 1.8), -90.0, "", [
		"卷轴架第三层收着上代镇长亲笔绘就的晨风地形等高线，竟和行会沙盘分毫不差！",
		"若想翻阅市政史志原件，听说对面官邸二楼的档案馆里还存着更古老的羊皮册。"
	])

	_add_interact(hall, 0, "guild_bounty_board", "行会悬赏委托板", "bounty", "guild_bounties", Vector3(6.1, 0.0, -3.9), 2.8, [
		"【晨风总行会 · 本周急募】高阶冒险者可凭印信承接港湾清剿与北岭巡防委托。"
	])
	_add_interact(hall, 0, "guild_tactical_map", "晨风镇全景地形沙盘", "guild_lore", "", Vector3(0.0, 0.0, 0.25), 2.7, [
		"精工木框内微缩复刻了晨风湾、商贸中阶与上城冠顶三层台地，水车渠流向海港清晰可辨。"
	])
	_add_interact(hall, 1, "guild_archive_codex", "王都星象海图典籍", "guild_lore", "", Vector3(0.0, 4.6, -5.2), 2.3, [
		"《晨风潮汐与风车水力全志》：载有港湾十二叶大水车与北山圣堂钟声共鸣之历法。"
	])

	_register_shell_and_hall(ext_b, hall)


func _build_guild_war_sandbox(hall: Dictionary, floor_idx: int, local_base: Vector3) -> void:
	var fg: Node3D = _floor_group(hall, floor_idx)
	if fg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = "GuildWarSandbox"
	root.position = local_base
	fg.add_child(root)

	# Heavy Oak Pedestal Legs + Brass Rim Table Frame (full solid collider)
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
	_add_local_box(root, "RimS", Vector3(0.0, 0.88, 1.07), Vector3(3.22, 0.12, 0.14), brass_m)
	_add_local_box(root, "RimW", Vector3(-1.54, 0.88, 0.0), Vector3(0.14, 0.12, 2.00), brass_m)
	_add_local_box(root, "RimE", Vector3(1.54, 0.88, 0.0), Vector3(0.14, 0.12, 2.00), brass_m)

	# Concentric 3-tier miniature Windbell terrain seated firmly on apron top (y = 0.86)
	_add_local_box(root, "SeaBasin", Vector3(0.0, 0.89, 0.22), Vector3(2.86, 0.06, 1.56), harbor_m)
	_add_local_cyl(root, "Tier1_Harbor", Vector3(0.0, 0.94, -0.05), 1.08, 0.07, stone_m, 1.00)
	_add_local_cyl(root, "Tier2_Mid", Vector3(0.0, 1.01, -0.14), 0.78, 0.07, grass_m, 0.72)
	_add_local_cyl(root, "Tier3_Crown", Vector3(0.0, 1.09, -0.24), 0.46, 0.09, stone_m, 0.40)
	# Miniature landmark buildings (< 0.26m tall, seated squarely on Tier3/Tier2)
	_add_local_box(root, "MiniChapelBase", Vector3(0.0, 1.19, -0.32), Vector3(0.24, 0.12, 0.18), stone_m)
	_add_local_box(root, "MiniChapelSpire", Vector3(0.0, 1.29, -0.32), Vector3(0.12, 0.09, 0.12), roof_b)
	_add_local_box(root, "MiniGuild", Vector3(0.28, 1.18, -0.18), Vector3(0.16, 0.10, 0.14), roof_b)
	_add_local_box(root, "MiniMayor", Vector3(-0.28, 1.18, -0.18), Vector3(0.16, 0.10, 0.14), roof_r)
	_add_local_box(root, "MiniInn", Vector3(0.46, 1.09, 0.14), Vector3(0.15, 0.09, 0.13), roof_r)
	_add_local_box(root, "MiniLighthouse", Vector3(-0.78, 1.04, 0.56), Vector3(0.10, 0.18, 0.10), stone_m)

	var sb: StaticBody3D = _solid_body(hall)
	if sb != null:
		Kit._add_col_shape(sb, "GuildWarSandbox_Col", local_base + Vector3(0.0, 0.64, 0.0), Vector3(3.24, 1.28, 2.30), Vector3.ZERO)


func _build_guild_bounty_board(hall: Dictionary, floor_idx: int, local_base: Vector3, yaw_deg: float) -> void:
	var fg: Node3D = _floor_group(hall, floor_idx)
	if fg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = "GuildBountyBoard"
	root.position = local_base
	root.rotation_degrees.y = yaw_deg
	fg.add_child(root)

	var oak_m: Material = _mats.get_world_mat("timber_beam_dark", Vector2.ONE, Color.WHITE)
	var board_m: Material = _mats.get_world_mat("bounty_board_parchment", Vector2.ONE, Color(0.98, 0.94, 0.86), false, false, 0.42, Color(1.0, 0.85, 0.52))
	var gold_m: StandardMaterial3D = _make_std_mat(Color(0.88, 0.70, 0.28), 0.30, 0.82, Color(1.0, 0.82, 0.42), 0.65)
	var note_m: StandardMaterial3D = _make_std_mat(Color(0.96, 0.90, 0.74), 0.75, 0.0, Color(1.0, 0.86, 0.56), 0.28)
	var seal_m: StandardMaterial3D = _make_std_mat(Color(0.74, 0.18, 0.16), 0.45, 0.10)

	_add_local_box(root, "PostL", Vector3(-1.26, 1.18, 0.0), Vector3(0.22, 2.36, 0.22), oak_m)
	_add_local_box(root, "PostR", Vector3(1.26, 1.18, 0.0), Vector3(0.22, 2.36, 0.22), oak_m)
	_add_local_box(root, "BeamTop", Vector3(0.0, 2.40, 0.0), Vector3(2.84, 0.22, 0.30), oak_m)
	_add_local_box(root, "BoardPanel", Vector3(0.0, 1.48, 0.0), Vector3(2.26, 1.46, 0.10), board_m)
	_add_local_box(root, "CrestPlaque", Vector3(0.0, 2.55, 0.0), Vector3(0.76, 0.22, 0.16), gold_m)

	# Pinned parchment bounty sheets (proud >= 0.035m from BoardPanel front at +0.05)
	var note_coords: Array[Vector2] = [
		Vector2(-0.68, 1.72), Vector2(0.0, 1.76), Vector2(0.68, 1.70),
		Vector2(-0.56, 1.18), Vector2(0.56, 1.16),
	]
	for ni in range(note_coords.size()):
		var nc: Vector2 = note_coords[ni]
		_add_local_box(root, "Notice_%d" % ni, Vector3(nc.x, nc.y, 0.095), Vector3(0.42, 0.44, 0.03), note_m, Vector3(0.0, 0.0, float((ni % 3) - 1) * 3.5))
		_add_local_box(root, "Seal_%d" % ni, Vector3(nc.x, nc.y + 0.16, 0.118), Vector3(0.08, 0.08, 0.016), seal_m)

	# Warm overhang lights illuminating the bounty board
	for lx in [-0.82, 0.82]:
		_add_local_box(root, "LampArm", Vector3(lx, 2.28, 0.28), Vector3(0.08, 0.08, 0.38), gold_m)
		_add_local_box(root, "LampGlow", Vector3(lx, 2.12, 0.42), Vector3(0.18, 0.20, 0.18), gold_m)

	var bounty_light: OmniLight3D = OmniLight3D.new()
	bounty_light.name = "GuildBountyLight"
	bounty_light.position = Vector3(0.0, 2.05, 0.72)
	bounty_light.light_color = Color(1.0, 0.84, 0.52)
	bounty_light.light_energy = 1.85
	bounty_light.omni_range = 7.5
	bounty_light.shadow_enabled = false
	root.add_child(bounty_light)

	var sb: StaticBody3D = _solid_body(hall)
	if sb != null:
		Kit._add_col_shape(sb, "GuildBountyBoard_Col", local_base + Vector3(0.0, 1.28, 0.0), Vector3(2.86, 2.56, 0.56), Vector3(0.0, yaw_deg, 0.0))


# ===========================================================================
# 2. windbell_chapel — 晨风大圣堂 (24x18m, 1F 0.0m / 2F +4.8m)
# ===========================================================================
func _build_windbell_chapel() -> void:
	var bid: String = "windbell_chapel"
	var bc: Dictionary = _get_contract_building(bid)
	var center: Vector3 = _vec3_from_var(bc.get("center", [0.0, 24.0, -7.5]), Vector3(0.0, 24.0, -7.5))
	var face_xz: Vector2 = _vec2_from_var(bc.get("face_target_xz", [0.0, 20.0]), Vector2(0.0, 20.0))
	var ext_size: Vector3 = _vec3_from_var(bc.get("ext_size", [24.0, 9.0, 16.0]), Vector3(24.0, 9.0, 16.0))
	var pocket: Vector3 = _vec3_from_var(bc.get("pocket_origin", [600.0, -120.0, 0.0]), Vector3(600.0, -120.0, 0.0))
	var int_size: Vector3 = _vec3_from_var(bc.get("int_size", [24.0, 10.2, 18.0]), Vector3(24.0, 10.2, 18.0))

	var wall_tex: String = str(bc.get("wall_tex", "curb_stone"))
	var plinth_tex: String = str(bc.get("plinth_tex", "stone_foundation"))
	var roof_tex: String = str(bc.get("roof_tex", "roof_slate_blue"))
	var floor_tex: String = str(bc.get("floor_tex", "plaza_flagstone"))
	var floor_2f_tex: String = str(bc.get("floor_2f_tex", "wood_planks_oak"))
	var win_tex: String = str(bc.get("window_tex", "stained_glass_chapel"))

	var ext_b: Dictionary = Kit.build_exterior_shell(_ext_parent, _mats, {
		"id": bid,
		"name_zh": str(bc.get("name_zh", "晨风大圣堂")),
		"center": center,
		"face_target_xz": face_xz,
		"ext_size": ext_size,
		"floors": 2,
		"floor_2f_y": 4.8,
		"wall_tex": wall_tex,
		"plinth_tex": plinth_tex,
		"roof_tex": roof_tex,
		"window_tex": win_tex,
		"door_style": str(bc.get("door_style", "cathedral")),
		"door_width": float(bc.get("door_width", 3.2)),
		"door_height": float(bc.get("door_height", 3.6)),
		"door_x": 0.0,
		"sign_kind": "chapel",
		"has_chimney": false,
		"has_dormers": false,
	})

	var windows: Array[Dictionary] = [
		{"wall": "west", "offset": -4.2, "y": 2.65, "w": 1.6, "h": 2.7, "tex": win_tex, "floor_idx": 0},
		{"wall": "west", "offset": -0.6, "y": 2.65, "w": 1.6, "h": 2.7, "tex": win_tex, "floor_idx": 0},
		{"wall": "west", "offset": 3.0, "y": 2.65, "w": 1.6, "h": 2.7, "tex": win_tex, "floor_idx": 0},
		{"wall": "west", "offset": -4.2, "y": 7.45, "w": 1.6, "h": 2.5, "tex": win_tex, "floor_idx": 1},
		{"wall": "west", "offset": -0.6, "y": 7.45, "w": 1.6, "h": 2.5, "tex": win_tex, "floor_idx": 1},
		{"wall": "west", "offset": 3.0, "y": 7.45, "w": 1.6, "h": 2.5, "tex": win_tex, "floor_idx": 1},
		{"wall": "east", "offset": -4.2, "y": 2.65, "w": 1.6, "h": 2.7, "tex": win_tex, "floor_idx": 0},
		{"wall": "east", "offset": -0.6, "y": 2.65, "w": 1.6, "h": 2.7, "tex": win_tex, "floor_idx": 0},
		{"wall": "east", "offset": -4.2, "y": 7.45, "w": 1.6, "h": 2.5, "tex": win_tex, "floor_idx": 1},
		{"wall": "east", "offset": -0.6, "y": 7.45, "w": 1.6, "h": 2.5, "tex": win_tex, "floor_idx": 1},
		{"wall": "north", "offset": -6.0, "y": 2.70, "w": 1.8, "h": 2.7, "tex": win_tex, "floor_idx": 0},
		{"wall": "north", "offset": 6.0, "y": 2.70, "w": 1.8, "h": 2.7, "tex": win_tex, "floor_idx": 0},
		{"wall": "north", "offset": -6.2, "y": 7.55, "w": 1.8, "h": 2.4, "tex": win_tex, "floor_idx": 1},
		{"wall": "north", "offset": 0.0, "y": 7.65, "w": 3.2, "h": 3.2, "tex": win_tex, "floor_idx": 1},
		{"wall": "north", "offset": 6.2, "y": 7.55, "w": 1.8, "h": 2.4, "tex": win_tex, "floor_idx": 1},
		{"wall": "south", "offset": -5.8, "y": 2.65, "w": 1.8, "h": 2.5, "tex": win_tex, "floor_idx": 0},
		{"wall": "south", "offset": 5.8, "y": 2.65, "w": 1.8, "h": 2.5, "tex": win_tex, "floor_idx": 0},
		{"wall": "south", "offset": -5.8, "y": 7.45, "w": 2.0, "h": 2.4, "tex": win_tex, "floor_idx": 1},
		{"wall": "south", "offset": 0.0, "y": 7.45, "w": 2.2, "h": 2.4, "tex": win_tex, "floor_idx": 1},
		{"wall": "south", "offset": 5.8, "y": 7.45, "w": 2.0, "h": 2.4, "tex": win_tex, "floor_idx": 1},
	]

	var stair_open_rect: Rect2 = Rect2(1.91, 3.48, 7.78, 2.64)
	var atrium_rect: Rect2 = Rect2(-5.2, -4.4, 10.4, 6.4)

	var hall: Dictionary = Kit.build_isolated_interior_shell(_int_parent, _mats, {
		"id": bid,
		"name_zh": "晨风大圣堂",
		"pocket_origin": pocket,
		"int_size": int_size,
		"floors": [
			{"idx": 0, "code": "1F", "label_zh": "礼拜大殿", "y_local": 0.0, "ceil_h": 4.8},
			{"idx": 1, "code": "2F", "label_zh": "圣歌回廊", "y_local": 4.8, "ceil_h": 5.2},
		],
		"wall_tex": wall_tex,
		"plinth_tex": plinth_tex,
		"floor_tex": floor_tex,
		"floor_2f_tex": floor_2f_tex,
		"roof_rafter_tex": "timber_beam_dark",
		"window_tex": win_tex,
		"door_style": str(bc.get("door_style", "cathedral")),
		"door_width": float(bc.get("door_width", 3.2)),
		"door_height": float(bc.get("door_height", 3.6)),
		"windows": windows,
		"stair_openings": [{"floor_idx": 1, "rect_xz": stair_open_rect}],
		"atrium_rect_xz": atrium_rect,
	})

	# Carved Stone Choir Staircase (East-South wing): 1F -> 2F, run=7.6m, slope=32.28 deg
	Kit.add_interior_staircase(
		hall, _mats, "ChapelChoirStair_1F_2F", 0, 1,
		Vector3(9.6, 0.0, 4.8), Vector3(2.0, 4.8, 4.8),
		2.2, 20, "curb_stone", "stone_foundation"
	)
	_record_audit(hall, 0, "chapel_stair_1f_2f", "圣歌回廊石阶", Vector3(5.8, 0.0, 4.8), Vector3(7.6, 4.8, 2.2), "stair")

	_add_atrium_guardrails(hall, 1, "ChapelAtriumRail", atrium_rect, "curb_stone")
	_add_stair_well_guardrails(hall, 1, "ChapelStairRail", stair_open_rect, "west", "curb_stone")

	# -----------------------------------------------------------------------
	# 1F (y = 0.0m): Crimson Nave Carpet, 8 Stone Columns + Brass Windbells, Pews, Altar, Godrays
	# -----------------------------------------------------------------------
	Kit.add_floor_rug(hall, _mats, 0, "ChapelNaveCarpet", Vector3(0.0, 0.0, 2.02), Vector2(2.6, 10.65), 0.0, Color(0.72, 0.14, 0.16))
	Kit.add_floor_rug(hall, _mats, 0, "ChapelSanctuaryCarpet", Vector3(0.0, 0.0, -5.0), Vector2(8.4, 3.0), 0.0, Color(0.72, 0.14, 0.16))

	# 8 Tall Stone Nave Columns (x=±4.75 inside open nave atrium -> 0 slab overlap, reach 9.4m!)
	# Each bolted with a forged-brass pillar bracket & gently swaying windbell (0 floating!)
	var col_zs: Array[float] = [-4.0, -2.0, -0.2, 1.6]
	var bell_idx: int = 0
	for side_s in [-1.0, 1.0]:
		for cz in col_zs:
			var cx: float = side_s * 4.75
			var col_name: String = "ChapelCol_%s_%d" % ["W" if side_s < 0.0 else "E", bell_idx]
			_add_split_column(hall, 0, col_name, Vector3(cx, 0.0, cz), 9.40, 0.34, "curb_stone", "stone_foundation", Color(0.95, 0.92, 0.88))
			_build_chapel_pillar_windbell(hall, 0, col_name + "_Bell", Vector3(cx, 0.0, cz), -side_s, bell_idx)
			bell_idx += 1

	# 8 Solid Oak Prayer Pews (4 left + 4 right, strictly z <= 2.31 so walk lines stay clear)
	var pew_zs: Array[float] = [-2.20, -0.80, 0.60, 2.00]
	for pi in range(pew_zs.size()):
		var pz: float = pew_zs[pi]
		_build_oak_pew(hall, 0, "ChapelPew_L_%d" % pi, Vector3(-2.85, 0.0, pz), 2.36)
		_build_oak_pew(hall, 0, "ChapelPew_R_%d" % pi, Vector3(2.85, 0.0, pz), 2.36)
	_record_audit(hall, 0, "chapel_pews", "圣堂橡木祷告长椅阵", Vector3(0.0, 0.0, -0.1), Vector3(8.2, 1.04, 4.8))

	# Raised 2-step Sanctuary Altar + Golden Chalice & Candelabras
	_build_chapel_sanctuary(hall, 0)
	_record_audit(hall, 0, "chapel_sanctuary_altar", "圣坛高台与金圣爵祭坛", Vector3(0.0, 0.0, -6.9), Vector3(7.6, 2.4, 3.3), "hero_prop")

	# Golden Slanted Godrays from East & West Tall Stained-Glass Windows
	var fg0: Node3D = _floor_group(hall, 0)
	if fg0 != null:
		for g_z in [-4.2, -0.6]:
			_add_chapel_godray(fg0, "ChapelGodrayBeam_W_%d" % int(absf(g_z) * 10.0), Vector3(-9.4, 3.6, g_z), -34.0)
			_add_chapel_godray(fg0, "ChapelGodrayBeam_E_%d" % int(absf(g_z) * 10.0), Vector3(9.4, 3.6, g_z), 34.0)

	# 1F Wall Sconces & Ceiling Chandeliers
	Kit.add_floor_wall_sconce(hall, _mats, 0, "north", "ChapelSconce1F_NL", Vector3(-4.2, 2.85, -8.58), 0.0, 2.0, 14.0)
	Kit.add_floor_wall_sconce(hall, _mats, 0, "north", "ChapelSconce1F_NR", Vector3(4.2, 2.85, -8.58), 0.0, 2.0, 14.0)
	Kit.add_floor_wall_sconce(hall, _mats, 0, "west", "ChapelSconce1F_WS", Vector3(-11.58, 2.85, 5.2), 90.0, 1.8, 13.0)
	Kit.add_floor_wall_sconce(hall, _mats, 0, "south", "ChapelSconce1F_SW", Vector3(-3.3, 2.85, 8.58), 180.0, 1.8, 13.0)
	Kit.add_floor_wall_sconce(hall, _mats, 0, "south", "ChapelSconce1F_SE", Vector3(3.3, 2.85, 8.58), 180.0, 1.8, 13.0)
	Kit.add_pennant_banner(hall, _mats, "north", "ChapelBanner_NL", Vector3(-8.4, 2.55, -8.56), 0.90, 1.85, 0.0, "teal_gold")
	Kit.add_pennant_banner(hall, _mats, "north", "ChapelBanner_NR", Vector3(8.4, 2.55, -8.56), 0.90, 1.85, 0.0, "teal_gold")
	Kit.add_ceiling_chandelier(hall, _mats, "ChapelChandelier_NaveC", Vector3(0.0, 9.96, -0.8), 2.5, 1.25, 2.7, 20.0)
	Kit.add_ceiling_chandelier(hall, _mats, "ChapelChandelier_Sanctuary", Vector3(0.0, 9.96, -5.8), 2.3, 1.05, 2.4, 17.0)
	Kit.add_ceiling_chandelier(hall, _mats, "ChapelChandelier_South", Vector3(0.0, 9.96, 4.4), 1.9, 1.00, 2.2, 16.0)

	# -----------------------------------------------------------------------
	# 2F (y = +4.8m): Split-Tower Colossal Brass Pipe Organ flanking Rose Window, Choir Gallery
	# -----------------------------------------------------------------------
	Kit.add_floor_rug(hall, _mats, 1, "ChapelChoirCarpet", Vector3(0.0, 4.8, -6.5), Vector2(10.8, 3.8), 0.0, Color(0.68, 0.16, 0.18))
	_build_chapel_pipe_organ(hall, 1, Vector3(0.0, 4.8, -7.75))
	_record_audit(hall, 1, "chapel_brass_pipe_organ", "大圣堂双塔金铜管风琴", Vector3(0.0, 4.8, -7.75), Vector3(7.6, 4.15, 1.2), "hero_prop")

	# Choir Music Stands & Brass Sanctuary Chimes on 2F Galleries
	for side_x in [-7.6, 7.6]:
		for z_m in [-1.8, 0.2]:
			_build_choir_music_stand(hall, 1, "ChoirStand_%s_%d" % ["W" if side_x < 0.0 else "E", int(absf(z_m) * 10.0)], Vector3(side_x, 4.8, z_m), -90.0 if side_x > 0.0 else 90.0)
	_build_chapel_chime_rack(hall, 1, Vector3(-8.2, 4.8, -6.2), 20.0)
	_record_audit(hall, 1, "chapel_chime_rack", "圣歌铜钟鸣架", Vector3(-8.2, 4.8, -6.2), Vector3(1.8, 2.1, 0.5))

	Kit.add_floor_wall_sconce(hall, _mats, 1, "north", "ChapelSconce2F_NL", Vector3(-4.6, 7.45, -8.58), 0.0, 1.9, 14.0)
	Kit.add_floor_wall_sconce(hall, _mats, 1, "north", "ChapelSconce2F_NR", Vector3(4.6, 7.45, -8.58), 0.0, 1.9, 14.0)
	Kit.add_pennant_banner(hall, _mats, "north", "ChapelBanner2F_NW", Vector3(-8.8, 7.40, -8.56), 0.85, 1.65, 0.0, "crimson_gold")
	Kit.add_pennant_banner(hall, _mats, "north", "ChapelBanner2F_NE", Vector3(8.8, 7.40, -8.56), 0.85, 1.65, 0.0, "crimson_gold")

	# -----------------------------------------------------------------------
	# NPCs & Interactive Anchors (space="windbell_chapel", explicit floor_idx)
	# -----------------------------------------------------------------------
	_add_npc(hall, 0, "clara", "修女 克拉拉", "clara", Vector3(-2.1, 0.0, -4.45), 16.0, "cathedral_blessing", [
		"愿晨风与金铃的祈愿伴随你的旅途。每一根圣殿石柱上的铜铃，都会替出海人与远行客鸣响平安。",
		"圣坛前已备好圣水与烛光，若你需要晨风赐福恢复气力，请随时上前祈祷。"
	])
	_add_npc(hall, 0, "chapel_pilgrim_a", "祈祷旅人 玛莎", "villager_f", Vector3(-1.42, 0.0, -0.8), 165.0, "", [
		"每当清晨太阳升起，彩绘玻璃窗透进来的金色光束正好落在大殿的石柱风铃上。",
		"等会儿二楼管风琴奏响时，整个海港都能隐约听见大圣堂的和弦呢。"
	])
	_add_npc(hall, 0, "chapel_pilgrim_b", "朝圣骑士 洛伦", "patron_a", Vector3(1.42, 0.0, 0.6), -165.0, "", [
		"沿着东南侧的石阶上去，就是大圣堂的圣歌回廊，能一次俯瞰整座礼拜中殿与圣坛。",
		"铜管风琴巧妙地分列在玫瑰彩窗两侧，丝毫不会遮挡天光。"
	])
	_add_npc(hall, 1, "chapel_cantor", "圣歌领唱 塞巴斯蒂安", "bard", Vector3(1.85, 4.8, -5.5), -18.0, "", [
		"欢迎来到二楼圣歌回廊！这座双塔铜管风琴共有四十八组共鸣音管，与玫瑰彩窗并立北墙。",
		"每逢庆典，唱诗班就站在这两侧谱架前齐声咏唱《晨风颂》。"
	])

	_add_interact(hall, 0, "chapel_blessing_altar", "晨风圣坛祈福", "cathedral_blessing", "cathedral_blessing", Vector3(0.0, 0.0, -4.55), 2.7, [
		"金色圣爵在烛影下泛着微光，虔诚祈祷可获得大圣堂的晨风祝福。"
	])
	_add_interact(hall, 1, "chapel_organ_console", "大圣堂铜管风琴键台", "guild_lore", "", Vector3(0.0, 4.8, -6.3), 2.4, [
		"象牙键与黄铜音栓擦拭得一尘不染，仰头可见巨型玫瑰彩窗把金辉洒满琴台。"
	])

	_register_shell_and_hall(ext_b, hall)


func _build_chapel_pillar_windbell(
	hall: Dictionary,
	floor_idx: int,
	bname: String,
	col_base: Vector3,
	inward_x_sign: float,
	bell_idx: int
) -> void:
	var fg: Node3D = _floor_group(hall, floor_idx)
	if fg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = bname
	root.position = col_base + Vector3(0.0, 3.45, 0.0)
	fg.add_child(root)

	var iron_m: StandardMaterial3D = _make_std_mat(Color(0.24, 0.25, 0.28), 0.48, 0.78)
	var brass_m: StandardMaterial3D = _make_std_mat(Color(0.88, 0.70, 0.28), 0.24, 0.88)
	var tag_m: StandardMaterial3D = _make_std_mat(Color(0.82, 0.24, 0.20), 0.58, 0.05)

	# Forged stone-pillar collar band wrapping the column + bolted inward arm (0 floating)
	_add_local_cyl(root, "PillarBand", Vector3(0.0, 0.0, 0.0), 0.37, 0.14, iron_m)
	_add_local_box(root, "BoltPlate", Vector3(inward_x_sign * 0.34, 0.0, 0.0), Vector3(0.08, 0.24, 0.16), iron_m)
	_add_local_box(root, "ArmTop", Vector3(inward_x_sign * 0.56, 0.04, 0.0), Vector3(0.48, 0.06, 0.07), iron_m)
	_add_local_box(root, "BraceDiag", Vector3(inward_x_sign * 0.48, -0.10, 0.0), Vector3(0.38, 0.05, 0.05), iron_m, Vector3(0.0, 0.0, -inward_x_sign * 34.0))

	# Swaying Windbell Pivot mounted cleanly under ArmTop end
	var pivot: Node3D = Node3D.new()
	pivot.name = "SwingPivot"
	pivot.position = Vector3(inward_x_sign * 0.76, 0.02, 0.0)
	root.add_child(pivot)
	_mats.mark_no_batch(pivot)

	_add_local_cyl(pivot, "HookChain", Vector3(0.0, -0.10, 0.0), 0.018, 0.20, brass_m)
	_add_local_cyl(pivot, "BellDome", Vector3(0.0, -0.32, 0.0), 0.17, 0.28, brass_m, 0.08)
	_add_local_cyl(pivot, "BellLip", Vector3(0.0, -0.46, 0.0), 0.19, 0.05, brass_m, 0.17)
	_add_local_cyl(pivot, "ClapperCord", Vector3(0.0, -0.56, 0.0), 0.015, 0.20, iron_m)
	_add_local_box(pivot, "WishTag", Vector3(0.0, -0.74, 0.0), Vector3(0.11, 0.22, 0.02), tag_m)

	_sway_bells.append({
		"pivot": pivot,
		"speed": 1.65 + float(bell_idx % 4) * 0.18,
		"phase": float(bell_idx) * 0.85,
		"amp": 0.082,
	})


func _build_oak_pew(hall: Dictionary, floor_idx: int, pname: String, local_base: Vector3, width: float) -> void:
	Kit.add_floor_prop_box(hall, _mats, floor_idx, pname + "_Seat", local_base + Vector3(0.0, 0.44, 0.0), Vector3(width - 0.10, 0.08, 0.44), "wood_oak_furniture", 1.4, Color(0.90, 0.80, 0.70), 0.0, false)
	Kit.add_floor_prop_box(hall, _mats, floor_idx, pname + "_Back", local_base + Vector3(0.0, 0.77, 0.235), Vector3(width - 0.10, 0.64, 0.07), "wood_oak_furniture", 1.4, Color(0.86, 0.76, 0.66), 0.0, false)
	for sx in [-width * 0.47, width * 0.47]:
		Kit.add_floor_prop_box(hall, _mats, floor_idx, pname + "_Side", local_base + Vector3(sx, 0.50, 0.02), Vector3(0.10, 1.00, 0.54), "timber_beam_dark", 1.2, Color.WHITE, 0.0, false)
	var sb: StaticBody3D = _solid_body(hall)
	if sb != null:
		Kit._add_col_shape(sb, pname + "_Col", local_base + Vector3(0.0, 0.52, 0.02), Vector3(width, 1.04, 0.56), Vector3.ZERO)


func _build_chapel_sanctuary(hall: Dictionary, floor_idx: int) -> void:
	var fg: Node3D = _floor_group(hall, floor_idx)
	if fg == null:
		return
	# 2-Step Raised Stone Sanctuary Platform
	Kit.add_floor_prop_box(hall, _mats, floor_idx, "SanctuaryAltarStep1", Vector3(0.0, 0.12, -6.55), Vector3(7.6, 0.24, 3.3), "curb_stone", 1.8, Color(0.95, 0.92, 0.88), 0.0, true, Kit.LAYER_WALKABLE)
	Kit.add_floor_prop_box(hall, _mats, floor_idx, "SanctuaryAltarStep2", Vector3(0.0, 0.34, -6.95), Vector3(5.8, 0.20, 2.3), "plaza_flagstone", 1.6, Color(0.98, 0.94, 0.88), 0.0, true, Kit.LAYER_WALKABLE)

	# Stone Altar Table + Crimson-Gold Altar Cloth + Golden Chalice & Candelabras
	Kit.add_floor_prop_box(hall, _mats, floor_idx, "ChapelAltarBase", Vector3(0.0, 0.94, -7.15), Vector3(2.8, 1.00, 1.05), "curb_stone", 1.4, Color(0.98, 0.95, 0.90), 0.0, true, Kit.LAYER_SOLID)
	Kit.add_floor_prop_box(hall, _mats, floor_idx, "ChapelAltarCloth", Vector3(0.0, 1.45, -7.15), Vector3(2.90, 0.06, 1.15), "rug_crimson_gold", 1.2, Color(0.78, 0.16, 0.18), 0.0, false)
	Kit.add_floor_prop_box(hall, _mats, floor_idx, "SanctuaryReredos", Vector3(0.0, 2.25, -8.32), Vector3(4.6, 3.65, 0.42), "stone_foundation", 1.8, Color(0.92, 0.88, 0.82), 0.0, true, Kit.LAYER_SOLID)

	var gold_m: StandardMaterial3D = _make_std_mat(Color(0.92, 0.74, 0.28), 0.22, 0.90)
	var flame_m: StandardMaterial3D = _make_std_mat(Color(1.0, 0.86, 0.46), 0.25, 0.0, Color(1.0, 0.80, 0.36), 2.2)

	# Golden Chalice (< 0.36m, seated cleanly on AltarCloth top y=1.48)
	var chalice_root: Node3D = Node3D.new()
	chalice_root.name = "ChapelGoldenChalice"
	chalice_root.position = Vector3(0.0, 1.47, -7.08)
	fg.add_child(chalice_root)
	_add_local_cyl(chalice_root, "Foot", Vector3(0.0, 0.03, 0.0), 0.10, 0.06, gold_m, 0.05)
	_add_local_cyl(chalice_root, "Stem", Vector3(0.0, 0.11, 0.0), 0.035, 0.12, gold_m)
	_add_local_cyl(chalice_root, "Cup", Vector3(0.0, 0.24, 0.0), 0.055, 0.14, gold_m, 0.13)

	# Pair of Golden Candelabras (strictly on AltarCloth top y=1.48, <= 0.35m + flame glow)
	for cx in [-1.05, 1.05]:
		var cand: Node3D = Node3D.new()
		cand.name = "AltarCandelabra_%s" % ("L" if cx < 0.0 else "R")
		cand.position = Vector3(cx, 1.47, -7.12)
		fg.add_child(cand)
		_add_local_cyl(cand, "Base", Vector3(0.0, 0.025, 0.0), 0.12, 0.05, gold_m, 0.07)
		_add_local_cyl(cand, "Stem", Vector3(0.0, 0.13, 0.0), 0.03, 0.16, gold_m)
		_add_local_box(cand, "CrossArm", Vector3(0.0, 0.22, 0.0), Vector3(0.32, 0.035, 0.035), gold_m)
		for ax in [-0.13, 0.0, 0.13]:
			_add_local_cyl(cand, "Wax", Vector3(ax, 0.27, 0.0), 0.024, 0.08, _make_std_mat(Color(0.98, 0.94, 0.84), 0.65))
			_add_local_cyl(cand, "Flame", Vector3(ax, 0.33, 0.0), 0.020, 0.045, flame_m, 0.005)

	# Gilded Windbell Emblem on Reredos (offset >= 0.04m front/back -> 0 ZF2)
	Kit.add_floor_prop_box(hall, _mats, floor_idx, "ReredosCrestV", Vector3(0.0, 3.05, -8.06), Vector3(0.24, 1.35, 0.14), "bounty_board_parchment", 1.0, Color(0.96, 0.78, 0.30), 0.0, false, Kit.LAYER_SOLID, 0.35)
	Kit.add_floor_prop_box(hall, _mats, floor_idx, "ReredosCrestH", Vector3(0.0, 3.28, -8.02), Vector3(0.88, 0.22, 0.14), "bounty_board_parchment", 1.0, Color(0.96, 0.78, 0.30), 0.0, false, Kit.LAYER_SOLID, 0.35)

	var altar_light: OmniLight3D = OmniLight3D.new()
	altar_light.name = "SanctuaryGlow"
	altar_light.position = Vector3(0.0, 2.35, -6.5)
	altar_light.light_color = Color(1.0, 0.86, 0.56)
	altar_light.light_energy = 2.1
	altar_light.omni_range = 10.0
	altar_light.shadow_enabled = false
	fg.add_child(altar_light)


func _add_chapel_godray(fg: Node3D, gname: String, center_pos: Vector3, roll_deg: float) -> void:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.86, 0.48, 0.11)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.42
	cm.bottom_radius = 1.25
	cm.height = 7.6
	cm.radial_segments = 14

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = gname
	mi.mesh = cm
	mi.position = center_pos
	mi.rotation_degrees.z = roll_deg
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fg.add_child(mi)


func _build_chapel_pipe_organ(hall: Dictionary, floor_idx: int, local_base: Vector3) -> void:
	var fg: Node3D = _floor_group(hall, floor_idx)
	if fg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = "ChapelBrassPipeOrgan"
	root.position = local_base
	fg.add_child(root)

	var oak_m: Material = _mats.get_world_mat("timber_beam_dark", Vector2.ONE, Color(0.92, 0.84, 0.76))
	var brass_m: StandardMaterial3D = _make_std_mat(Color(0.90, 0.72, 0.28), 0.22, 0.88)
	var key_m: StandardMaterial3D = _make_std_mat(Color(0.97, 0.95, 0.88), 0.42)
	var seat_m: Material = _mats.get_world_mat("rug_crimson_gold", Vector2.ONE, Color(0.68, 0.16, 0.18))

	# Center Organ Console (y top 1.15m -> strictly below North Rose Window bottom at 6.05m!)
	_add_local_box(root, "ConsoleBody", Vector3(0.0, 0.52, 0.55), Vector3(2.40, 1.04, 0.90), oak_m)
	_add_local_box(root, "KeyboardDeck", Vector3(0.0, 0.88, 1.02), Vector3(1.45, 0.12, 0.34), key_m)
	_add_local_box(root, "MusicDesk", Vector3(0.0, 1.10, 0.86), Vector3(0.95, 0.22, 0.08), brass_m, Vector3(-16.0, 0.0, 0.0))
	_add_local_box(root, "OrganBench", Vector3(0.0, 0.26, 1.55), Vector3(1.55, 0.52, 0.42), oak_m)
	_add_local_box(root, "BenchCushion", Vector3(0.0, 0.54, 1.55), Vector3(1.48, 0.06, 0.38), seat_m)

	# Twin Towering Brass Pipe Cases flanking center Rose Window at x = ±2.85 (x in [±1.95, ±3.75])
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

	var sb: StaticBody3D = _solid_body(hall)
	if sb != null:
		Kit._add_col_shape(sb, "ChapelOrganConsole_Col", local_base + Vector3(0.0, 0.60, 0.85), Vector3(2.50, 1.20, 1.85), Vector3.ZERO)
		Kit._add_col_shape(sb, "ChapelOrganTowerL_Col", local_base + Vector3(-2.85, 2.08, 0.0), Vector3(1.96, 4.16, 1.04), Vector3.ZERO)
		Kit._add_col_shape(sb, "ChapelOrganTowerR_Col", local_base + Vector3(2.85, 2.08, 0.0), Vector3(1.96, 4.16, 1.04), Vector3.ZERO)


func _build_choir_music_stand(hall: Dictionary, floor_idx: int, sname: String, local_base: Vector3, yaw_deg: float) -> void:
	var fg: Node3D = _floor_group(hall, floor_idx)
	if fg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = sname
	root.position = local_base
	root.rotation_degrees.y = yaw_deg
	fg.add_child(root)
	var oak_m: Material = _mats.get_world_mat("wood_oak_furniture", Vector2.ONE, Color.WHITE)
	var page_m: Material = _mats.get_world_mat("bounty_board_parchment", Vector2.ONE, Color(0.98, 0.95, 0.88))
	_add_local_box(root, "Base", Vector3(0.0, 0.04, 0.0), Vector3(0.42, 0.08, 0.42), oak_m)
	_add_local_cyl(root, "Post", Vector3(0.0, 0.54, 0.0), 0.04, 0.92, oak_m)
	_add_local_box(root, "Desk", Vector3(0.0, 1.05, 0.0), Vector3(0.58, 0.05, 0.40), oak_m, Vector3(28.0, 0.0, 0.0))
	_add_local_box(root, "Hymnal", Vector3(0.0, 1.09, 0.02), Vector3(0.42, 0.04, 0.30), page_m, Vector3(28.0, 0.0, 0.0))
	var sb: StaticBody3D = _solid_body(hall)
	if sb != null:
		Kit._add_col_shape(sb, sname + "_Col", local_base + Vector3(0.0, 0.58, 0.0), Vector3(0.58, 1.16, 0.46), Vector3(0.0, yaw_deg, 0.0))


func _build_chapel_chime_rack(hall: Dictionary, floor_idx: int, local_base: Vector3, yaw_deg: float) -> void:
	var fg: Node3D = _floor_group(hall, floor_idx)
	if fg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = "ChapelSanctuaryChimeRack"
	root.position = local_base
	root.rotation_degrees.y = yaw_deg
	fg.add_child(root)
	var oak_m: Material = _mats.get_world_mat("timber_beam_dark", Vector2.ONE, Color.WHITE)
	var brass_m: StandardMaterial3D = _make_std_mat(Color(0.90, 0.72, 0.28), 0.24, 0.88)
	_add_local_box(root, "FootL", Vector3(-0.78, 0.06, 0.0), Vector3(0.22, 0.12, 0.48), oak_m)
	_add_local_box(root, "FootR", Vector3(0.78, 0.06, 0.0), Vector3(0.22, 0.12, 0.48), oak_m)
	_add_local_box(root, "PostL", Vector3(-0.78, 1.02, 0.0), Vector3(0.14, 1.84, 0.14), oak_m)
	_add_local_box(root, "PostR", Vector3(0.78, 1.02, 0.0), Vector3(0.14, 1.84, 0.14), oak_m)
	_add_local_box(root, "CrossBeam", Vector3(0.0, 1.98, 0.0), Vector3(1.80, 0.16, 0.18), oak_m)
	for ci in range(5):
		var cx: float = -0.52 + float(ci) * 0.26
		var ch: float = 0.65 + float(ci) * 0.12
		_add_local_cyl(root, "ChimeTube_%d" % ci, Vector3(cx, 1.90 - ch * 0.5, 0.0), 0.045, ch, brass_m)
	var sb: StaticBody3D = _solid_body(hall)
	if sb != null:
		Kit._add_col_shape(sb, "ChapelChimeRack_Col", local_base + Vector3(0.0, 1.02, 0.0), Vector3(1.82, 2.05, 0.50), Vector3(0.0, yaw_deg, 0.0))


# ===========================================================================
# 3. mayor_manor — 镇长莫里斯官邸与市政厅 (22x16m, 1F 0.0m / 2F +4.4m)
# ===========================================================================
func _build_mayor_manor() -> void:
	var bid: String = "mayor_manor"
	var bc: Dictionary = _get_contract_building(bid)
	var center: Vector3 = _vec3_from_var(bc.get("center", [-45.0, 18.0, 12.0]), Vector3(-45.0, 18.0, 12.0))
	var face_xz: Vector2 = _vec2_from_var(bc.get("face_target_xz", [-26.0, 32.0]), Vector2(-26.0, 32.0))
	var ext_size: Vector3 = _vec3_from_var(bc.get("ext_size", [20.0, 7.6, 15.0]), Vector3(20.0, 7.6, 15.0))
	var pocket: Vector3 = _vec3_from_var(bc.get("pocket_origin", [720.0, -120.0, 0.0]), Vector3(720.0, -120.0, 0.0))
	var int_size: Vector3 = _vec3_from_var(bc.get("int_size", [22.0, 8.8, 16.0]), Vector3(22.0, 8.8, 16.0))

	var wall_tex: String = str(bc.get("wall_tex", "plaster_timber_cream"))
	var plinth_tex: String = str(bc.get("plinth_tex", "stone_foundation"))
	var roof_tex: String = str(bc.get("roof_tex", "roof_terracotta"))
	var floor_tex: String = str(bc.get("floor_tex", "wood_planks_oak"))
	var floor_2f_tex: String = str(bc.get("floor_2f_tex", "wood_planks_oak"))
	var win_tex: String = str(bc.get("window_tex", "window_warm_leaded"))

	var ext_b: Dictionary = Kit.build_exterior_shell(_ext_parent, _mats, {
		"id": bid,
		"name_zh": str(bc.get("name_zh", "镇长莫里斯官邸与市政厅")),
		"center": center,
		"face_target_xz": face_xz,
		"ext_size": ext_size,
		"floors": 2,
		"floor_2f_y": 4.4,
		"wall_tex": wall_tex,
		"plinth_tex": plinth_tex,
		"roof_tex": roof_tex,
		"window_tex": win_tex,
		"door_style": str(bc.get("door_style", "tavern")),
		"door_width": float(bc.get("door_width", 2.8)),
		"door_height": float(bc.get("door_height", 3.0)),
		"door_x": 0.0,
		"sign_kind": "mayor",
		"has_chimney": true,
		"chimney_local_xz": Vector2(0.0, -5.2),
		"has_dormers": true,
	})

	var windows: Array[Dictionary] = [
		{"wall": "north", "offset": -5.6, "y": 2.35, "w": 1.8, "h": 1.8, "tex": win_tex, "floor_idx": 0},
		{"wall": "north", "offset": 0.0, "y": 2.35, "w": 1.8, "h": 1.8, "tex": win_tex, "floor_idx": 0},
		{"wall": "north", "offset": 5.6, "y": 2.35, "w": 1.8, "h": 1.8, "tex": win_tex, "floor_idx": 0},
		{"wall": "north", "offset": -6.0, "y": 6.55, "w": 1.8, "h": 1.8, "tex": win_tex, "floor_idx": 1},
		{"wall": "north", "offset": 6.0, "y": 6.55, "w": 1.8, "h": 1.8, "tex": win_tex, "floor_idx": 1},
		{"wall": "south", "offset": -5.8, "y": 2.35, "w": 1.8, "h": 1.8, "tex": win_tex, "floor_idx": 0},
		{"wall": "south", "offset": 5.8, "y": 2.35, "w": 1.8, "h": 1.8, "tex": win_tex, "floor_idx": 0},
		{"wall": "south", "offset": -5.8, "y": 6.55, "w": 1.8, "h": 1.8, "tex": win_tex, "floor_idx": 1},
		{"wall": "south", "offset": 0.0, "y": 6.55, "w": 1.8, "h": 1.8, "tex": win_tex, "floor_idx": 1},
		{"wall": "south", "offset": 5.8, "y": 6.55, "w": 1.8, "h": 1.8, "tex": win_tex, "floor_idx": 1},
		{"wall": "west", "offset": -3.8, "y": 2.35, "w": 1.6, "h": 1.8, "tex": win_tex, "floor_idx": 0},
		{"wall": "west", "offset": 3.8, "y": 2.35, "w": 1.6, "h": 1.8, "tex": win_tex, "floor_idx": 0},
		{"wall": "west", "offset": -3.8, "y": 6.55, "w": 1.6, "h": 1.8, "tex": win_tex, "floor_idx": 1},
		{"wall": "west", "offset": 3.8, "y": 6.55, "w": 1.6, "h": 1.8, "tex": win_tex, "floor_idx": 1},
		{"wall": "east", "offset": -5.6, "y": 2.35, "w": 1.5, "h": 1.7, "tex": win_tex, "floor_idx": 0},
		{"wall": "east", "offset": 5.6, "y": 2.35, "w": 1.5, "h": 1.7, "tex": win_tex, "floor_idx": 0},
		{"wall": "east", "offset": -5.6, "y": 6.55, "w": 1.5, "h": 1.7, "tex": win_tex, "floor_idx": 1},
		{"wall": "east", "offset": 5.6, "y": 6.55, "w": 1.5, "h": 1.7, "tex": win_tex, "floor_idx": 1},
	]

	var stair_open_rect: Rect2 = Rect2(6.83, -3.69, 2.74, 7.78)
	var atrium_rect: Rect2 = Rect2(-3.2, -3.2, 6.8, 4.7)

	var hall: Dictionary = Kit.build_isolated_interior_shell(_int_parent, _mats, {
		"id": bid,
		"name_zh": "镇长莫里斯官邸与市政厅",
		"pocket_origin": pocket,
		"int_size": int_size,
		"floors": [
			{"idx": 0, "code": "1F", "label_zh": "市政议事厅", "y_local": 0.0, "ceil_h": 4.4},
			{"idx": 1, "code": "2F", "label_zh": "镇长书房与档案馆", "y_local": 4.4, "ceil_h": 4.2},
		],
		"wall_tex": wall_tex,
		"plinth_tex": plinth_tex,
		"floor_tex": floor_tex,
		"floor_2f_tex": floor_2f_tex,
		"roof_rafter_tex": "timber_beam_dark",
		"window_tex": win_tex,
		"door_style": str(bc.get("door_style", "tavern")),
		"door_width": float(bc.get("door_width", 2.8)),
		"door_height": float(bc.get("door_height", 3.0)),
		"windows": windows,
		"stair_openings": [{"floor_idx": 1, "rect_xz": stair_open_rect}],
		"atrium_rect_xz": atrium_rect,
	})

	# Carpeted Grand Staircase (East wing): 1F -> 2F (+4.4m), run=7.6m, slope=30.07 deg
	Kit.add_interior_staircase(
		hall, _mats, "ManorGrandStair_1F_2F", 0, 1,
		Vector3(8.2, 0.0, -3.6), Vector3(8.2, 4.4, 4.0),
		2.3, 18, "rug_crimson_gold", "wood_oak_furniture"
	)
	_record_audit(hall, 0, "manor_stair_1f_2f", "官邸红毯大理阶梯", Vector3(8.2, 0.0, 0.2), Vector3(2.3, 4.4, 7.6), "stair")

	_add_atrium_guardrails(hall, 1, "ManorAtriumRail", atrium_rect, "wood_oak_furniture")
	_add_stair_well_guardrails(hall, 1, "ManorStairRail", stair_open_rect, "south", "wood_oak_furniture")

	# -----------------------------------------------------------------------
	# 1F (y = 0.0m): Centered Crimson Civic Hall, Grand Council Table + Maps visible from 2F Atrium
	# -----------------------------------------------------------------------
	Kit.add_floor_rug(hall, _mats, 0, "ManorEntryRunner", Vector3(0.0, 0.0, 2.25), Vector2(3.0, 8.10), 0.0, Color(0.74, 0.16, 0.16))
	Kit.add_floor_rug(hall, _mats, 0, "ManorCouncilCarpet", Vector3(0.0, 0.0, -4.2), Vector2(6.6, 4.4), 0.0, Color(0.70, 0.18, 0.18))

	# Grand Oak Council Table centered at (0.0, 0.0, -4.2), framed directly under 2F atrium cutout & clear of stairs!
	Kit.add_floor_prop_box(hall, _mats, 0, "ManorCouncilTop", Vector3(0.0, 0.80, -4.2), Vector3(4.4, 0.12, 1.40), "wood_oak_furniture", 1.4, Color(0.92, 0.82, 0.72), 0.0, true, Kit.LAYER_SOLID)
	Kit.add_floor_prop_box(hall, _mats, 0, "ManorCouncilPedL", Vector3(-1.4, 0.37, -4.2), Vector3(0.46, 0.74, 0.82), "timber_beam_dark", 1.2, Color.WHITE, 0.0, true, Kit.LAYER_SOLID)
	Kit.add_floor_prop_box(hall, _mats, 0, "ManorCouncilPedR", Vector3(1.4, 0.37, -4.2), Vector3(0.46, 0.74, 0.82), "timber_beam_dark", 1.2, Color.WHITE, 0.0, true, Kit.LAYER_SOLID)
	_record_audit(hall, 0, "manor_council_table", "市政大型橡木议事桌", Vector3(0.0, 0.0, -4.2), Vector3(4.4, 0.92, 1.4))

	# Defense Maps, Parchments & Brass Lamp on Council Table
	var fg0: Node3D = _floor_group(hall, 0)
	if fg0 != null:
		var map_m: Material = _mats.get_world_mat("bounty_board_parchment", Vector2.ONE, Color(0.97, 0.92, 0.82))
		_add_local_box(fg0, "WindbellDefenseMap", Vector3(0.0, 0.875, -4.2), Vector3(1.65, 0.03, 0.96), map_m, Vector3(0.0, 5.0, 0.0))
		_add_reading_lamp(fg0, "CouncilLamp_L", Vector3(-1.55, 0.86, -4.35))
		_add_open_tome_stack(fg0, "CouncilCharter", Vector3(1.25, 0.86, -4.18), -12.0, Color(0.58, 0.16, 0.16))

	# Velvet Council Chairs around Council Table
	for cx in [-1.2, 0.0, 1.2]:
		_add_velvet_chair(hall, 0, "CouncilChair_N_%d" % int((cx + 2.0) * 10.0), Vector3(cx, 0.0, -5.15), 0.0)
		_add_velvet_chair(hall, 0, "CouncilChair_S_%d" % int((cx + 2.0) * 10.0), Vector3(cx, 0.0, -3.25), 180.0)
	_add_velvet_chair(hall, 0, "CouncilChair_W", Vector3(-2.55, 0.0, -4.2), 90.0, Color(0.68, 0.16, 0.18), 1.08)
	_add_velvet_chair(hall, 0, "CouncilChair_E", Vector3(2.55, 0.0, -4.2), -90.0, Color(0.68, 0.16, 0.18), 1.08)

	# Secretary Fiona Chronicle Counter & Desk (NW wing, clear of walls/windows)
	Kit.add_counter(hall, _mats, 0, "ManorSecretaryDesk", Vector3(-6.8, 0.0, -5.6), 2.4, 0.85, 0.98, 20.0, "wood_oak_furniture")
	_record_audit(hall, 0, "manor_secretary_desk", "书记官市政城志案桌", Vector3(-6.8, 0.0, -5.6), Vector3(2.4, 0.98, 0.85))
	if fg0 != null:
		_add_open_tome_stack(fg0, "MayorChronicleFolio", Vector3(-6.75, 0.98, -5.56), 20.0, Color(0.58, 0.16, 0.16))
		_add_reading_lamp(fg0, "SecretaryLamp", Vector3(-7.45, 0.98, -5.78))

	# 1F Civic Bookcases strictly on West solid wall bays (never blocking 2F atrium sightline or windows!)
	Kit.add_bookshelf(hall, _mats, 0, "ManorCivicShelf_W", Vector3(-10.24, 0.0, 0.0), 2.8, 2.85, 90.0)
	Kit.add_bookshelf(hall, _mats, 0, "ManorCivicShelf_WS", Vector3(-10.24, 0.0, 6.05), 1.7, 2.85, 90.0)
	_record_audit(hall, 0, "manor_civic_shelf", "市政厅西壁档案柜", Vector3(-10.24, 0.0, 0.0), Vector3(0.6, 2.85, 2.8))

	# Civic Banners & Heraldic Shields (lowered 0.35m to avoid top-edge crop, flanking center window)
	Kit.add_pennant_banner(hall, _mats, "north", "ManorBanner1F_N_L", Vector3(-2.8, 1.98, -7.56), 0.84, 1.40, 0.0, "crimson_gold")
	Kit.add_pennant_banner(hall, _mats, "north", "ManorBanner1F_N_R", Vector3(2.8, 1.98, -7.56), 0.84, 1.40, 0.0, "crimson_gold")
	Kit.add_pennant_banner(hall, _mats, "north", "ManorBanner1F_N_FarW", Vector3(-8.4, 1.98, -7.56), 0.84, 1.40, 0.0, "crimson_gold")
	Kit.add_weapon_shield_trophy(hall, _mats, "west", "ManorCivicCrest_W", Vector3(-10.56, 2.15, -6.2), 1.05, 1.18, 90.0)
	Kit.add_floor_wall_sconce(hall, _mats, 0, "north", "ManorSconce1F_N", Vector3(4.0, 2.65, -7.58), 0.0, 1.85, 13.0)
	Kit.add_floor_wall_sconce(hall, _mats, 0, "south", "ManorSconce1F_SL", Vector3(-2.9, 2.65, 7.58), 180.0, 1.80, 13.0)
	Kit.add_floor_wall_sconce(hall, _mats, 0, "south", "ManorSconce1F_SR", Vector3(2.9, 2.65, 7.58), 180.0, 1.80, 13.0)
	Kit.add_ceiling_chandelier(hall, _mats, "ManorChandelier_Main", Vector3(0.0, 8.58, -1.0), 2.1, 1.10, 2.5, 18.0)
	Kit.add_ceiling_chandelier(hall, _mats, "ManorChandelier_West", Vector3(-6.2, 8.58, 2.6), 1.4, 0.82, 2.0, 14.0)

	# -----------------------------------------------------------------------
	# 2F (y = +4.4m): Mayor Morris's Private Study, Stone Hearth Fireplace, Archive Bookcases
	# -----------------------------------------------------------------------
	Kit.add_floor_rug(hall, _mats, 1, "MayorStudyCarpet", Vector3(0.0, 4.4, -5.2), Vector2(8.6, 3.6), 0.0, Color(0.68, 0.16, 0.18))
	Kit.add_floor_rug(hall, _mats, 1, "MayorWestCarpet", Vector3(-6.6, 4.4, 0.4), Vector2(4.4, 6.8), 0.0, Color(0.52, 0.68, 0.90))

	# Stone Hearth Fireplace at North Center (hood_top_y = 8.48 < ceiling) + East Stairwall Civic Crest
	Kit.add_hearth_fireplace(hall, _mats, 1, "MayorStudyHearth", Vector3(0.0, 4.4, -7.12), 0.0, 1.0, 8.48)
	_record_audit(hall, 1, "mayor_study_hearth", "镇长书房石砌壁炉", Vector3(0.0, 4.4, -7.12), Vector3(2.2, 4.08, 1.15), "hero_prop")
	Kit.add_weapon_shield_trophy(hall, _mats, "east", "MayorCivicCrest_E", Vector3(10.56, 6.55, 0.0), 1.15, 1.20, -90.0)

	# Mayor Morris's Mahogany Writing Desk & Study Velvet Armchairs
	Kit.add_floor_prop_box(hall, _mats, 1, "MayorDeskTop", Vector3(-0.2, 5.18, -4.75), Vector3(2.50, 0.12, 1.10), "timber_beam_dark", 1.3, Color(0.95, 0.85, 0.78), 0.0, true, Kit.LAYER_SOLID)
	Kit.add_floor_prop_box(hall, _mats, 1, "MayorDeskPedL", Vector3(-1.15, 4.78, -4.75), Vector3(0.46, 0.76, 0.92), "wood_oak_furniture", 1.2, Color(0.75, 0.62, 0.52), 0.0, true, Kit.LAYER_SOLID)
	Kit.add_floor_prop_box(hall, _mats, 1, "MayorDeskPedR", Vector3(0.75, 4.78, -4.75), Vector3(0.46, 0.76, 0.92), "wood_oak_furniture", 1.2, Color(0.75, 0.62, 0.52), 0.0, true, Kit.LAYER_SOLID)
	_record_audit(hall, 1, "mayor_writing_desk", "镇长红木书桌", Vector3(-0.2, 4.4, -4.75), Vector3(2.5, 0.92, 1.1))
	var fg1: Node3D = _floor_group(hall, 1)
	if fg1 != null:
		_add_reading_lamp(fg1, "MayorDeskLamp", Vector3(0.78, 5.24, -4.85))
		_add_open_tome_stack(fg1, "MayorLedger", Vector3(-0.28, 5.24, -4.70), 6.0, Color(0.60, 0.16, 0.16))

	_add_velvet_chair(hall, 1, "MayorDeskChair", Vector3(-0.2, 4.4, -5.65), 0.0, Color(0.68, 0.16, 0.18), 1.12)
	_add_velvet_chair(hall, 1, "MayorLoungeChair_W", Vector3(-2.6, 4.4, -4.85), 35.0, Color(0.24, 0.42, 0.58), 1.05)
	_add_velvet_chair(hall, 1, "MayorLoungeChair_E", Vector3(2.3, 4.4, -4.85), -35.0, Color(0.24, 0.42, 0.58), 1.05)

	# Brass Astrolabe Globe Stand on 2F West Study Corner
	_build_brass_globe_stand(hall, 1, Vector3(-5.8, 4.4, 0.2))
	_record_audit(hall, 1, "mayor_brass_globe", "黄金星象地球仪", Vector3(-5.8, 4.4, 0.2), Vector3(0.95, 1.52, 0.95))

	# Floor-to-Ceiling Windbell Historical Archive Bookcases (strictly clear of windows!)
	var manor_shelves: Array[Dictionary] = [
		{"n": "ArchiveShelf_NW", "p": Vector3(-9.0, 4.4, -7.24), "w": 2.1, "yaw": 0.0},
		{"n": "ArchiveShelf_NCW", "p": Vector3(-3.3, 4.4, -7.24), "w": 2.0, "yaw": 0.0},
		{"n": "ArchiveShelf_NCE", "p": Vector3(3.3, 4.4, -7.24), "w": 2.0, "yaw": 0.0},
		{"n": "ArchiveShelf_NE", "p": Vector3(9.0, 4.4, -7.24), "w": 2.1, "yaw": 0.0},
		{"n": "ArchiveShelf_WC", "p": Vector3(-10.24, 4.4, 0.0), "w": 2.6, "yaw": 90.0},
		{"n": "ArchiveShelf_WN", "p": Vector3(-10.24, 4.4, -6.05), "w": 1.7, "yaw": 90.0},
		{"n": "ArchiveShelf_WS", "p": Vector3(-10.24, 4.4, 6.05), "w": 1.7, "yaw": 90.0},
		{"n": "ArchiveShelf_SMW", "p": Vector3(-2.9, 4.4, 7.24), "w": 2.2, "yaw": 180.0},
		{"n": "ArchiveShelf_SME", "p": Vector3(2.9, 4.4, 7.24), "w": 2.2, "yaw": 180.0},
		{"n": "ArchiveShelf_SW", "p": Vector3(-8.8, 4.4, 7.24), "w": 2.0, "yaw": 180.0},
		{"n": "ArchiveShelf_SE", "p": Vector3(8.8, 4.4, 7.24), "w": 2.0, "yaw": 180.0},
	]
	for ms_v in manor_shelves:
		var ms: Dictionary = ms_v as Dictionary
		var m_pos: Vector3 = ms["p"] as Vector3
		var m_w: float = float(ms["w"])
		Kit.add_bookshelf(hall, _mats, 1, str(ms["n"]), m_pos, m_w, 3.35, float(ms["yaw"]))
		_record_audit(hall, 1, str(ms["n"]).to_lower(), "城志档案通顶书柜", m_pos, Vector3(m_w, 3.35, 0.6))

	Kit.add_floor_wall_sconce(hall, _mats, 1, "north", "ManorSconce2F_NL", Vector3(-1.8, 6.75, -7.58), 0.0, 1.9, 13.0)
	Kit.add_floor_wall_sconce(hall, _mats, 1, "north", "ManorSconce2F_NR", Vector3(1.8, 6.75, -7.58), 0.0, 1.9, 13.0)
	Kit.add_pennant_banner(hall, _mats, "west", "ManorBanner2F_W1", Vector3(-10.56, 6.45, -2.15), 0.72, 1.35, 90.0, "teal_gold")
	Kit.add_pennant_banner(hall, _mats, "west", "ManorBanner2F_W2", Vector3(-10.56, 6.45, 2.15), 0.72, 1.35, 90.0, "teal_gold")

	# -----------------------------------------------------------------------
	# NPCs & Interactive Anchors (space="mayor_manor", explicit floor_idx)
	# -----------------------------------------------------------------------
	_add_npc(hall, 0, "manor_clerk", "官邸书记官 菲奥娜", "villager_f", Vector3(-5.4, 0.0, -4.6), 28.0, "mayor_chronicle", [
		"欢迎来到镇长莫里斯的官邸兼市政大厅，这一桌摆的正是港湾防务与水渠巡检总图。",
		"莫里斯镇长一早去港务台巡视了，二楼还留着他的私人书房与百年城志档案馆，随时可以登阶一观。"
	])
	_add_npc(hall, 0, "manor_guard", "官邸近卫队长 雷恩", "guard_rain", Vector3(-3.3, 0.0, 4.4), 15.0, "", [
		"冠顶区三座主建筑都已重新加筑了石基门廊，无论从广场哪一侧走来都能一眼认清。",
		"东侧那道铺着红毯的宽橡木楼梯通往二楼书房，还请脚步轻些，莫惊扰了档案官核对城志。"
	])
	_add_npc(hall, 1, "manor_archivist", "城志档案官 霍华德", "patron_b", Vector3(-4.8, 4.4, -4.4), 22.0, "", [
		"这些顶到檐梁的书柜按年份收着晨风镇建镇以来的每一册地契、海难赈济录与水车修缮账本。",
		"东壁楼梯上方悬着的蓝金盾徽是初代议会颁授的镇长纹章，旁边那架黄铜地球仪也是先祖航海家留下的。"
	])

	_add_interact(hall, 0, "mayor_chronicle_desk", "晨风市政历史典籍", "guild_lore", "mayor_chronicle", Vector3(-5.8, 0.0, -4.9), 2.7, [
		"案头上摊开的《晨风市政大事纪》详细记载了三层台地城墙与港湾防波堤的扩建始末。"
	])
	_add_interact(hall, 1, "mayor_study_hearth", "镇长书房壁炉与手稿桌", "guild_lore", "", Vector3(-0.2, 4.4, -3.7), 2.4, [
		"壁炉薪火正暖，镇长红木书桌上压着未写完的港湾关税改制草案与封印蜡。"
	])

	_register_shell_and_hall(ext_b, hall)


func _build_brass_globe_stand(hall: Dictionary, floor_idx: int, local_base: Vector3) -> void:
	var fg: Node3D = _floor_group(hall, floor_idx)
	if fg == null:
		return
	var root: Node3D = Node3D.new()
	root.name = "MayorBrassGlobe"
	root.position = local_base
	fg.add_child(root)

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

	var sb: StaticBody3D = _solid_body(hall)
	if sb != null:
		Kit._add_cyl_col_shape(sb, "MayorBrassGlobe_Col", local_base + Vector3(0.0, 0.76, 0.0), 0.48, 1.52)
