extends Node
class_name R30MidBuildingsBuilder

## Round 30 Tiered Circular Mountain Capital — 4 Massive Mid-Ring (+9.0m) Flagship Enterable Buildings Builder.
## Builds all 4 flagship mid-ring buildings via R30BuildingKit (TRUE 3D doors, wide >= 2.4m aisles,
## multi-zone architecture, 100% collided furniture, all wall decor on wall_groups[...] + mark_no_batch,
## zero blocked windows, zero coplanar overlaps):
##   1. grand_tavern    — 晨风双层大酒馆 (24.0 x 8.8 x 18.0, 2 floors floor_2f_y=4.2, 6 columns, 3 2F suites)
##   2. mia_bakery      — 米娅蜂蜜面包工坊与阳光茶室 (18.0 x 5.6 x 14.0, cafe + twin-oven kitchen)
##   3. hawk_smithy     — 霍克重型锻造厂与兵甲库 (18.0 x 5.8 x 14.0, heavy forge + armory showroom)
##   4. alchemy_atelier — 星露炼金与风铃奇珍馆 (18.0 x 5.6 x 14.0, alchemy lab + 10-bell curio hall)

const R27Props3D := preload("res://scripts/round27_nextgen/r27_prop_3d_library.gd")
const R30Kit := preload("res://scripts/round30_tiered_circular_city/r30_building_kit.gd")

const LAYER_WALKABLE := 1
const LAYER_SOLID := 2
const LAYER_GUARDRAIL := 32

var _mats: R30Materials = null
var _root: Node3D = null
var _buildings: Array[Dictionary] = []

var _npc_anchors: Array[Dictionary] = []
var _shop_anchors: Array[Dictionary] = []
var _interact_anchors: Array[Dictionary] = []
var _audit_items: Array[Dictionary] = []

var _anim_t: float = 0.0
var _pulse_lights: Array[Dictionary] = []
var _flame_plumes: Array[Node3D] = []
var _floating_crystals: Array[Dictionary] = []
var _swaying_bells: Array[Dictionary] = []


func build(world_root: Node3D, mats: R30Materials, contract: Dictionary) -> void:
	_mats = mats
	_clear_state()

	_root = Node3D.new()
	_root.name = "R30MidBuildings"
	world_root.add_child(_root)

	var contract_map: Dictionary = _index_contract_buildings(contract)

	_build_grand_tavern(contract_map)
	_build_mia_bakery(contract_map)
	_build_hawk_smithy(contract_map)
	_build_alchemy_atelier(contract_map)


func _clear_state() -> void:
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null
	_buildings.clear()
	_npc_anchors.clear()
	_shop_anchors.clear()
	_interact_anchors.clear()
	_audit_items.clear()
	_anim_t = 0.0
	_pulse_lights.clear()
	_flame_plumes.clear()
	_floating_crystals.clear()
	_swaying_bells.clear()


func step_animations(dt: float) -> void:
	var step_dt: float = clampf(dt, 0.0, 0.1)
	_anim_t += step_dt

	for fl: Dictionary in _pulse_lights:
		var ol: OmniLight3D = fl.get("light", null) as OmniLight3D
		if ol != null and is_instance_valid(ol):
			var base_e: float = float(fl.get("base", 2.0))
			var ph: float = float(fl.get("phase", 0.0))
			var spd: float = float(fl.get("speed", 7.4))
			var amp: float = float(fl.get("amp", 0.10))
			ol.light_energy = base_e * (1.0 + amp * sin(_anim_t * spd + ph) + amp * 0.45 * cos(_anim_t * (spd * 1.7) + ph))

	for fp: Node3D in _flame_plumes:
		if fp != null and is_instance_valid(fp):
			fp.scale = Vector3(
				1.0 + 0.05 * sin(_anim_t * 8.6),
				0.94 + 0.12 * sin(_anim_t * 12.2 + 0.5),
				1.0 + 0.05 * cos(_anim_t * 9.8)
			)

	for fc: Dictionary in _floating_crystals:
		var node: Node3D = fc.get("node", null) as Node3D
		if node != null and is_instance_valid(node):
			var base_y: float = float(fc.get("base_y", 0.0))
			var ph: float = float(fc.get("phase", 0.0))
			node.position.y = base_y + sin(_anim_t * 2.2 + ph) * 0.045
			node.rotation_degrees.y = wrapf(node.rotation_degrees.y + step_dt * 34.0, 0.0, 360.0)

	for sb: Dictionary in _swaying_bells:
		var piv: Node3D = sb.get("node", null) as Node3D
		if piv != null and is_instance_valid(piv):
			var ph: float = float(sb.get("phase", 0.0))
			var amp: float = float(sb.get("amp", 0.10))
			piv.rotation.z = sin(_anim_t * 2.05 + ph) * amp
			piv.rotation.x = cos(_anim_t * 1.55 + ph * 1.3) * (amp * 0.50)


func get_buildings() -> Array[Dictionary]:
	return _buildings.duplicate()


func update_buildings_state(
	player_pos: Vector3,
	party_pos: Array[Vector3],
	cam_pos: Vector3,
	dt: float
) -> Dictionary:
	var active_state: Dictionary = {}
	var max_blend: float = 0.0
	var any_near: bool = false

	for b: Dictionary in _buildings:
		var st: Dictionary = R30Kit.update_building_state(b, player_pos, party_pos, cam_pos, dt)
		max_blend = maxf(max_blend, float(st.get("indoor_blend", 0.0)))
		if bool(st.get("any_near_door", false)):
			any_near = true
		if bool(st.get("in_seamless_interior", false)) and active_state.is_empty():
			active_state = st

	if not active_state.is_empty():
		return active_state

	return {
		"in_seamless_interior": false,
		"building_id": "",
		"room_title": "",
		"floor_idx": 0,
		"recommended_cam_dist": 11.4,
		"recommended_cam_pitch": -22.0,
		"recommended_cam_fov": 44.0,
		"indoor_blend": max_blend,
		"any_near_door": any_near,
		"active_cam_blocker_rid": RID(),
	}


func get_camera_exclude_rids() -> Array[RID]:
	var out: Array[RID] = []
	for b: Dictionary in _buildings:
		var cbody: StaticBody3D = b.get("cam_blocker_body", null) as StaticBody3D
		if cbody != null and is_instance_valid(cbody):
			out.append(cbody.get_rid())
	return out


func get_npc_anchors() -> Array[Dictionary]:
	return _npc_anchors.duplicate(true)


func get_shop_anchors() -> Array[Dictionary]:
	return _shop_anchors.duplicate(true)


func get_interact_anchors() -> Array[Dictionary]:
	return _interact_anchors.duplicate(true)


func get_audit_items() -> Array[Dictionary]:
	return _audit_items.duplicate(true)


# ---------------------------------------------------------------------------
# Shared Helpers
# ---------------------------------------------------------------------------
func _index_contract_buildings(contract: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var arr: Array = contract.get("buildings", []) as Array
	for item: Variant in arr:
		if item is Dictionary:
			var d: Dictionary = item as Dictionary
			var bid: String = str(d.get("id", ""))
			if not bid.is_empty():
				out[bid] = d
	return out


func _build_cfg(contract_map: Dictionary, bid: String, defaults: Dictionary) -> Dictionary:
	var cfg: Dictionary = defaults.duplicate(true)
	if contract_map.has(bid):
		var c: Dictionary = contract_map[bid] as Dictionary
		if c.has("name_zh"):
			cfg["name_zh"] = str(c["name_zh"])
		if c.has("center"):
			var ca: Array = c["center"] as Array
			if ca.size() >= 3:
				cfg["center"] = Vector3(float(ca[0]), float(ca[1]), float(ca[2]))
		if c.has("face_target_xz"):
			var fa: Array = c["face_target_xz"] as Array
			if fa.size() >= 2:
				cfg["face_target_xz"] = Vector2(float(fa[0]), float(fa[1]))
		if c.has("size"):
			var sa: Array = c["size"] as Array
			if sa.size() >= 3:
				cfg["width"] = float(sa[0])
				cfg["wall_h"] = float(sa[1])
				cfg["depth"] = float(sa[2])
		if c.has("floors"):
			cfg["has_second_floor"] = int(c["floors"]) >= 2
		if c.has("floor_2f_y"):
			cfg["floor_2f_y"] = float(c["floor_2f_y"])
		if c.has("door_style"):
			cfg["door_style"] = str(c["door_style"])
		if c.has("door_width"):
			cfg["door_width"] = float(c["door_width"])
		if c.has("door_height"):
			cfg["door_height"] = float(c["door_height"])
		if c.has("cam_dist"):
			cfg["cam_dist"] = float(c["cam_dist"])
		if c.has("cam_pitch_deg"):
			cfg["cam_pitch_deg"] = float(c["cam_pitch_deg"])
		if c.has("cam_fov"):
			cfg["cam_fov"] = float(c["cam_fov"])
	return cfg


func _create_and_register(cfg: Dictionary) -> Dictionary:
	var b: Dictionary = R30Kit.create_building(_root, _mats, cfg)
	b["size"] = Vector3(float(b["width"]), float(b["wall_h"]), float(b["depth"]))
	var center_w: Vector3 = b.get("center_world", Vector3.ZERO) as Vector3
	b["floor_y"] = center_w.y
	b["ground_center"] = b.get("ground_center_world", center_w)
	_buildings.append(b)
	_record_audit(b, "bld_" + str(b["id"]), "building", Vector3.ZERO, b["size"] as Vector3, 0.0, b["root"] as Node3D)
	return b


func _wpos(b: Dictionary, local_pos: Vector3) -> Vector3:
	return (b["local_to_world"] as Callable).call(local_pos) as Vector3


func _wyaw(b: Dictionary, local_yaw_deg: float) -> float:
	return wrapf(float(b["yaw_deg"]) + local_yaw_deg, -180.0, 180.0)


func _record_audit(
	b: Dictionary,
	id_str: String,
	cat: String,
	local_base_pos: Vector3,
	size: Vector3,
	local_floor_y: float,
	node: Node3D = null
) -> void:
	var w_floor: Vector3 = _wpos(b, Vector3(local_base_pos.x, local_floor_y, local_base_pos.z))
	_audit_items.append({
		"id": id_str,
		"category": cat,
		"pos": _wpos(b, local_base_pos),
		"size": size,
		"floor_y": w_floor.y,
		"yaw": node.rotation_degrees.y if node != null else float(b["yaw_deg"]),
		"node": node,
	})


func _get_col_body(b: Dictionary, col_layer: int) -> StaticBody3D:
	if col_layer == LAYER_WALKABLE:
		return b["persistent_walk_body"] as StaticBody3D
	if col_layer == LAYER_GUARDRAIL:
		return b["persistent_rail_body"] as StaticBody3D
	return b["persistent_solid_body"] as StaticBody3D


func _add_box_col(
	b: Dictionary,
	cname: String,
	local_center: Vector3,
	size: Vector3,
	rot_y_deg: float = 0.0,
	col_layer: int = LAYER_SOLID
) -> void:
	var body: StaticBody3D = _get_col_body(b, col_layer)
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.name = cname
	var bx: BoxShape3D = BoxShape3D.new()
	bx.size = Vector3(maxf(0.04, size.x), maxf(0.04, size.y), maxf(0.04, size.z))
	cs.shape = bx
	cs.position = local_center
	cs.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	body.add_child(cs)


func _add_cyl_col(
	b: Dictionary,
	cname: String,
	local_center: Vector3,
	radius: float,
	height: float,
	col_layer: int = LAYER_SOLID
) -> void:
	var body: StaticBody3D = _get_col_body(b, col_layer)
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.name = cname
	var cy: CylinderShape3D = CylinderShape3D.new()
	cy.radius = maxf(0.04, radius)
	cy.height = maxf(0.04, height)
	cs.shape = cy
	cs.position = local_center
	body.add_child(cs)


func _add_vis_box(
	parent: Node3D,
	bname: String,
	local_center: Vector3,
	size: Vector3,
	tex_key: String,
	tile_m: float = 2.5,
	tint: Color = Color.WHITE,
	rot_y_deg: float = 0.0,
	static_batch: bool = true,
	cutaway_mat: bool = false,
	emissive: float = 0.0
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = bname
	if cutaway_mat or emissive > 0.001:
		var m: ShaderMaterial = (
			_mats.get_cutaway_world_mat(tex_key, Vector2.ONE, tint, false, emissive)
			if cutaway_mat
			else _mats.get_world_mat(tex_key, Vector2.ONE, tint, false, false, emissive)
		)
		mi.mesh = _mats._build_uv_box_mesh(size, maxf(0.25, tile_m), maxf(0.25, tile_m), m)
	else:
		mi.mesh = _mats.make_box_mesh(size, tex_key, tile_m, tint)
	mi.position = local_center
	mi.rotation_degrees.y = rot_y_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	_mats._register_mesh_for_batch(mi, static_batch)
	return mi


func _add_cutaway_box(
	parent: Node3D,
	bname: String,
	local_center: Vector3,
	size: Vector3,
	tex_key: String,
	tile_m: float = 2.0,
	tint: Color = Color.WHITE,
	rot_y_deg: float = 0.0,
	rot_z_deg: float = 0.0,
	emissive: float = 0.0
) -> MeshInstance3D:
	var mi: MeshInstance3D = _add_vis_box(
		parent, bname, local_center, size, tex_key, tile_m, tint, rot_y_deg, false, true, emissive
	)
	mi.rotation_degrees.z = rot_z_deg
	_mats.mark_no_batch(mi)
	return mi


func _emit_tri(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, nrm: Vector3, u0: Vector2, u1: Vector2, u2: Vector2) -> void:
	st.set_normal(nrm)
	st.set_uv(u0)
	st.add_vertex(p0)
	st.set_normal(nrm)
	st.set_uv(u1)
	st.add_vertex(p1)
	st.set_normal(nrm)
	st.set_uv(u2)
	st.add_vertex(p2)


func _emit_quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, nrm: Vector3, u0: Vector2, u1: Vector2, u2: Vector2, u3: Vector2) -> void:
	_emit_tri(st, p0, p1, p2, nrm, u0, u1, u2)
	_emit_tri(st, p0, p2, p3, nrm, u0, u2, u3)


func _add_potted_plant(
	b: Dictionary,
	pname: String,
	local_pos: Vector3,
	scale_m: float = 0.84,
	yaw_deg: float = 0.0
) -> void:
	var int_root: Node3D = b["interior_root"] as Node3D
	R27Props3D.add_3d_potted_plant(int_root, _mats, pname, local_pos, scale_m, yaw_deg)
	_add_cyl_col(b, pname + "_Col", local_pos + Vector3(0.0, 0.44 * scale_m, 0.0), 0.32 * scale_m, 0.88 * scale_m)


func _add_wheat_sheaf(
	b: Dictionary,
	wname: String,
	local_pos: Vector3,
	scale_m: float = 0.96,
	yaw_deg: float = 0.0
) -> void:
	var int_root: Node3D = b["interior_root"] as Node3D
	R27Props3D.add_3d_wheat_sheaf(int_root, _mats, wname, local_pos, scale_m, yaw_deg)
	_add_cyl_col(b, wname + "_Col", local_pos + Vector3(0.0, 0.58 * scale_m, 0.0), 0.40 * scale_m, 1.16 * scale_m)


func _add_wall_hanging_herbs(
	b: Dictionary,
	wall_side: String,
	hname: String,
	local_pos: Vector3,
	width_m: float,
	height_m: float,
	yaw_deg: float
) -> void:
	# Cutaway-safe 3D drying rack + suspended dried herb bundles strictly mounted on wall_groups[wall_side]
	var wgroups: Dictionary = b["wall_groups"] as Dictionary
	var parent_grp: Node3D = wgroups.get(wall_side, b["interior_root"]) as Node3D
	var g: Node3D = Node3D.new()
	g.name = "Banner_" + hname
	g.position = local_pos
	g.rotation_degrees.y = yaw_deg
	parent_grp.add_child(g)
	_mats.mark_no_batch(g)

	var bar_y: float = height_m * 0.88
	_add_cutaway_box(g, "DryRack", Vector3(0.0, bar_y, 0.0), Vector3(width_m, 0.07, 0.07), "timber_beam_dark", 1.0, Color.WHITE)
	for sgn_b: float in [-1.0, 1.0]:
		_add_cutaway_box(g, "WallBracket_%d" % int(sgn_b), Vector3(sgn_b * width_m * 0.36, bar_y - 0.04, -0.10), Vector3(0.06, 0.06, 0.16), "timber_beam_dark", 0.8, Color.WHITE)
	var tints: Array[Color] = [
		Color(0.46, 0.78, 0.36),
		Color(0.74, 0.58, 0.92),
		Color(0.56, 0.82, 0.40),
		Color(0.96, 0.76, 0.36),
	]
	var n: int = 4
	for i: int in range(n):
		var bx: float = lerpf(-width_m * 0.36, width_m * 0.36, float(i) / float(n - 1))
		var h_len: float = (0.44 + float(i % 2) * 0.12) * (height_m / 0.85)
		var col: Color = tints[i % tints.size()]
		_add_cutaway_box(g, "HerbStalk_%d" % i, Vector3(bx, bar_y - 0.06 - h_len * 0.35, 0.0), Vector3(0.06, h_len * 0.65, 0.06), "grass_terrace_wheat", 0.8, col, 12.0 * float(i))
		_add_cutaway_box(g, "HerbHead_%d" % i, Vector3(bx, bar_y - 0.08 - h_len * 0.78, 0.0), Vector3(0.14, h_len * 0.36, 0.14), "grass_terrace_wheat", 0.7, col * 0.96, 20.0 * float(i))


func _add_wall_tapestry(
	b: Dictionary,
	wall_side: String,
	tname: String,
	local_center: Vector3,
	width_m: float,
	height_m: float,
	yaw_deg: float,
	tex_key: String = "tapestry_windbell",
	tint: Color = Color.WHITE
) -> void:
	var wgroups: Dictionary = b["wall_groups"] as Dictionary
	var wg: Node3D = wgroups.get(wall_side, b["interior_root"]) as Node3D
	var rot_rad: float = deg_to_rad(yaw_deg)
	var by: Basis = Basis(Vector3.UP, rot_rad)
	var cloth_h: float = maxf(0.60, height_m - 0.16)
	var pfx: String = "Banner_" + tname
	# Crossbar strictly above cloth top (+0.045), bottom trim strictly below cloth bottom (-0.035) -> zero coplanar Z-fight
	_add_cutaway_box(wg, pfx + "_Cloth", local_center, Vector3(width_m, cloth_h, 0.08), tex_key, maxf(width_m, cloth_h), tint, yaw_deg)
	_add_cutaway_box(wg, pfx + "_TopBar", local_center + by * Vector3(0.0, cloth_h * 0.5 + 0.045, 0.0), Vector3(width_m + 0.18, 0.09, 0.12), "timber_beam_dark", 1.2, Color.WHITE, yaw_deg)
	_add_cutaway_box(wg, pfx + "_GoldTrim", local_center + by * Vector3(0.0, -cloth_h * 0.5 - 0.035, 0.0), Vector3(width_m + 0.04, 0.07, 0.10), "wood_oak_furniture", 1.0, Color(1.25, 1.02, 0.48), yaw_deg)


func _add_cutaway_wall_shield(
	b: Dictionary,
	wall_side: String,
	wname: String,
	local_base_pos: Vector3,
	width_m: float = 1.05,
	height_m: float = 1.22,
	yaw_deg: float = 0.0
) -> void:
	var wgroups: Dictionary = b["wall_groups"] as Dictionary
	var parent_grp: Node3D = wgroups.get(wall_side, b["interior_root"]) as Node3D
	var g: Node3D = Node3D.new()
	g.name = "Banner_" + wname
	g.position = local_base_pos
	g.rotation_degrees.y = yaw_deg
	parent_grp.add_child(g)
	_mats.mark_no_batch(g)

	var cy: float = height_m * 0.5
	var steel: Color = Color(0.86, 0.90, 0.96)
	var brass: Color = Color(1.22, 0.98, 0.46)

	for sgn: float in [-1.0, 1.0]:
		var bz: float = -0.055 if sgn < 0.0 else -0.015
		_add_cutaway_box(g, "SwordBlade_%d" % int(sgn), Vector3(0.0, cy, bz), Vector3(0.09, height_m * 1.15, 0.036), "curb_stone", 0.8, steel, 0.0, sgn * 36.0)
		_add_cutaway_box(g, "SwordGuard_%d" % int(sgn), Vector3(-sgn * 0.24, cy + 0.32, bz), Vector3(0.28, 0.06, 0.115), "wood_oak_furniture", 0.5, brass, 0.0, sgn * 36.0)

	# Single unified 5-sided kite shield prism spanning z in [+0.04, +0.13] -> zero internal overlap
	var hw: float = width_m * 0.34
	var y_top: float = cy + height_m * 0.35
	var y_mid: float = cy - height_m * 0.05
	var y_tip: float = cy - height_m * 0.44
	var zf: float = 0.13
	var zb: float = 0.04
	var pts: Array[Vector2] = [
		Vector2(-hw, y_top),
		Vector2(hw, y_top),
		Vector2(hw * 0.86, y_mid),
		Vector2(0.0, y_tip),
		Vector2(-hw * 0.86, y_mid),
	]
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cf: Vector3 = Vector3(0.0, cy, zf)
	var cb: Vector3 = Vector3(0.0, cy, zb)
	for i: int in range(pts.size()):
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[(i + 1) % pts.size()]
		_emit_tri(st, cf, Vector3(p0.x, p0.y, zf), Vector3(p1.x, p1.y, zf), Vector3(0, 0, 1), Vector2(0.5, 0.5), Vector2(p0.x + 0.5, p0.y), Vector2(p1.x + 0.5, p1.y))
		_emit_tri(st, cb, Vector3(p1.x, p1.y, zb), Vector3(p0.x, p0.y, zb), Vector3(0, 0, -1), Vector2(0.5, 0.5), Vector2(p1.x + 0.5, p1.y), Vector2(p0.x + 0.5, p0.y))
		var edge_n: Vector3 = Vector3(p0.y - p1.y, p1.x - p0.x, 0.0).normalized()
		_emit_quad(st, Vector3(p0.x, p0.y, zb), Vector3(p1.x, p1.y, zb), Vector3(p1.x, p1.y, zf), Vector3(p0.x, p0.y, zf), edge_n, Vector2(0, 0), Vector2(0.4, 0), Vector2(0.4, 0.1), Vector2(0, 0.1))
	st.generate_tangents()
	var smesh: ArrayMesh = st.commit()
	if smesh != null and smesh.get_surface_count() > 0:
		smesh.surface_set_material(0, _mats.get_cutaway_world_mat("roof_slate_blue", Vector2.ONE, Color(0.84, 0.92, 1.05), false, 0.0))
	var smi: MeshInstance3D = MeshInstance3D.new()
	smi.name = "ShieldBody"
	smi.mesh = smesh
	smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	smi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	g.add_child(smi)
	_mats.mark_no_batch(smi)

	_add_cutaway_box(g, "ShieldBoss", Vector3(0.0, cy + 0.04, 0.16), Vector3(0.16, 0.16, 0.08), "wood_oak_furniture", 0.6, brass)


func _add_wall_pennant_banner(
	b: Dictionary,
	wall_side: String,
	bname: String,
	local_base_pos: Vector3,
	width_m: float,
	height_m: float,
	yaw_deg: float,
	color_style: String
) -> void:
	var wgroups: Dictionary = b["wall_groups"] as Dictionary
	var parent_grp: Node3D = wgroups.get(wall_side, b["interior_root"]) as Node3D
	var bn: Node3D = R30Kit.add_pennant_banner(parent_grp, _mats, "Banner_" + bname, local_base_pos, width_m, height_m, yaw_deg, color_style, false)
	if bn != null:
		_mats.mark_no_batch(bn)


func _add_quench_trough(
	b: Dictionary,
	tname: String,
	local_pos: Vector3,
	yaw_deg: float = 0.0
) -> void:
	# Elongated heavy oak smithy quench trough with iron bands and quenching water fill
	R30Kit.add_furniture_box(b, _mats, tname + "_Body", local_pos + Vector3(0.0, 0.42, 0.0), Vector3(1.36, 0.84, 0.78), "wood_oak_furniture", 1.6, Color(0.82, 0.72, 0.60), yaw_deg, false)
	R30Kit.add_furniture_box(b, _mats, tname + "_HoopLo", local_pos + Vector3(0.0, 0.22, 0.0), Vector3(1.42, 0.08, 0.84), "curb_stone", 1.0, Color(0.30, 0.32, 0.36), yaw_deg, false)
	R30Kit.add_furniture_box(b, _mats, tname + "_HoopHi", local_pos + Vector3(0.0, 0.68, 0.0), Vector3(1.42, 0.08, 0.84), "curb_stone", 1.0, Color(0.30, 0.32, 0.36), yaw_deg, false)
	R30Kit.add_furniture_box(b, _mats, tname + "_Water", local_pos + Vector3(0.0, 0.86, 0.0), Vector3(1.22, 0.04, 0.64), "water_stone_moss", 1.0, Color(0.28, 0.68, 0.74), yaw_deg, false)
	_add_box_col(b, tname + "_Col", local_pos + Vector3(0.0, 0.44, 0.0), Vector3(1.42, 0.88, 0.84), yaw_deg, LAYER_SOLID)


func _add_bottle_cabinet(
	b: Dictionary,
	cname: String,
	local_base: Vector3,
	length_z: float,
	height: float,
	yaw_deg: float,
	tints_mode: String = "tavern"
) -> void:
	var int_root: Node3D = b["interior_root"] as Node3D
	var basis_y: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))

	var g: Node3D = Node3D.new()
	g.name = cname
	g.position = local_base
	g.rotation_degrees.y = yaw_deg
	int_root.add_child(g)

	# Cabinet body + dark back panel + cornice inside local frame (facing -X)
	_add_vis_box(g, "CabBody", Vector3(0.22, height * 0.5, 0.0), Vector3(0.44, height, length_z), "wood_oak_furniture", 2.8)
	_add_vis_box(g, "CabBack", Vector3(-0.02, height * 0.5, 0.0), Vector3(0.04, height - 0.14, length_z - 0.14), "wood_planks_oak", 2.5, Color(0.55, 0.44, 0.34))
	_add_vis_box(g, "CabCornice", Vector3(0.02, height + 0.08, 0.0), Vector3(0.96, 0.20, length_z + 0.18), "timber_beam_dark", 2.5)

	var display: Node3D = R27Props3D.add_3d_bar_bottles_cabinet(g, _mats, Vector3(-0.09, 0.0, 0.0), maxf(1.2, length_z - 0.30), -1.0)
	if tints_mode == "alchemy" and display != null:
		var idx: int = 0
		for ch: Node in display.get_children():
			if ch is MeshInstance3D and String(ch.name).begins_with("Bot_"):
				if idx % 3 == 0:
					(ch as MeshInstance3D).material_override = _mats.get_world_mat(
						"plaster_sage_trim", Vector2.ONE, Color(0.40, 1.05, 0.72), false, false, 0.85, Color(0.35, 1.0, 0.72)
					)
				elif idx % 5 == 0:
					(ch as MeshInstance3D).material_override = _mats.get_world_mat(
						"plaster_warm_ochre", Vector2.ONE, Color(1.12, 0.92, 0.36), false, false, 0.75, Color(1.0, 0.82, 0.36)
					)
				idx += 1

	# Unified collider covering BOTH cabinet body AND protruding shelf planks/bottles
	_add_box_col(
		b, cname + "_Col",
		local_base + basis_y * Vector3(0.0, height * 0.5, 0.0),
		Vector3(0.98, height + 0.18, length_z + 0.18),
		yaw_deg, LAYER_SOLID
	)


func _add_pulse_light(
	b: Dictionary,
	lname: String,
	local_pos: Vector3,
	col: Color,
	energy: float,
	range_m: float,
	amp: float = 0.08,
	speed: float = 7.5
) -> OmniLight3D:
	var int_root: Node3D = b["interior_root"] as Node3D
	var ol: OmniLight3D = OmniLight3D.new()
	ol.name = lname
	ol.position = local_pos
	ol.light_color = col
	ol.light_energy = energy
	ol.omni_range = range_m
	ol.omni_attenuation = 1.25
	ol.shadow_enabled = false
	int_root.add_child(ol)
	_pulse_lights.append({
		"light": ol,
		"base": energy,
		"phase": local_pos.x * 0.7 + local_pos.z * 0.9,
		"amp": amp,
		"speed": speed,
	})
	return ol


func _add_chair(
	b: Dictionary,
	cname: String,
	local_base: Vector3,
	yaw_deg: float,
	cushion_tint: Color = Color(0.84, 0.34, 0.28)
) -> void:
	var rot_rad: float = deg_to_rad(yaw_deg)
	var by: Basis = Basis(Vector3.UP, rot_rad)
	R30Kit.add_furniture_box(
		b, _mats, cname + "_Seat", local_base + by * Vector3(0.0, 0.24, 0.0),
		Vector3(0.54, 0.48, 0.54), "wood_oak_furniture", 1.5, Color.WHITE, yaw_deg, true, LAYER_SOLID
	)
	R30Kit.add_furniture_box(
		b, _mats, cname + "_Cushion", local_base + by * Vector3(0.0, 0.515, 0.03),
		Vector3(0.46, 0.07, 0.40), "rug_crimson_gold", 1.2, cushion_tint, yaw_deg, true, LAYER_SOLID
	)
	R30Kit.add_furniture_box(
		b, _mats, cname + "_Back", local_base + by * Vector3(0.0, 0.78, -0.25),
		Vector3(0.54, 0.56, 0.12), "timber_beam_dark", 1.5, Color.WHITE, yaw_deg, true, LAYER_SOLID
	)


func _add_balustrade_run(
	b: Dictionary,
	rname: String,
	p0: Vector3,
	p1: Vector3,
	height_m: float = 1.00
) -> void:
	var int_root: Node3D = b["interior_root"] as Node3D
	var delta: Vector3 = p1 - p0
	var run_len: float = Vector2(delta.x, delta.z).length()
	if run_len < 0.25:
		return
	var yaw_deg: float = rad_to_deg(atan2(delta.x, delta.z))
	var mid: Vector3 = (p0 + p1) * 0.5

	var n_posts: int = maxi(2, int(round(run_len / 1.50)) + 1)
	var post_h: float = height_m - 0.12
	for i: int in range(n_posts):
		var t: float = float(i) / float(n_posts - 1)
		var pt: Vector3 = p0.lerp(p1, t)
		_add_vis_box(int_root, "%s_Post_%d" % [rname, i], pt + Vector3(0.0, post_h * 0.5, 0.0), Vector3(0.10, post_h, 0.10), "timber_beam_dark", 1.2, Color.WHITE, yaw_deg, true, false)

	_add_vis_box(int_root, rname + "_TopRail", mid + Vector3(0.0, height_m - 0.05, 0.0), Vector3(0.12, 0.10, run_len), "wood_oak_furniture", 2.0, Color.WHITE, yaw_deg, true, false)
	_add_vis_box(int_root, rname + "_MidRail", mid + Vector3(0.0, height_m * 0.48, 0.0), Vector3(0.07, 0.07, maxf(0.20, run_len - 0.14)), "timber_beam_dark", 1.8, Color.WHITE, yaw_deg, true, false)
	_add_box_col(b, rname + "_Col", mid + Vector3(0.0, height_m * 0.54, 0.0), Vector3(0.18, height_m + 0.08, run_len), yaw_deg, LAYER_GUARDRAIL)


func _add_swaying_windbell(
	b: Dictionary,
	bname: String,
	pivot_local: Vector3,
	scale_f: float,
	phase: float,
	chime_tint: Color
) -> void:
	var int_root: Node3D = b["interior_root"] as Node3D
	var piv: Node3D = Node3D.new()
	piv.name = bname
	piv.position = pivot_local
	int_root.add_child(piv)
	_mats.mark_no_batch(piv)

	var s: float = scale_f
	var brass: Color = Color(1.28, 1.04, 0.50)
	R27Props3D._add_rot_box(piv, _mats, "BellCord", Vector3(0.0, -0.14 * s, 0.0), Vector3(0.035, 0.28 * s, 0.035), Vector3.ZERO, "timber_beam_dark", 0.6, Color.WHITE, 0.0, false, false)
	R27Props3D._add_rot_box(piv, _mats, "BellDome", Vector3(0.0, -0.34 * s, 0.0), Vector3(0.24 * s, 0.14 * s, 0.24 * s), Vector3.ZERO, "wood_oak_furniture", 0.6, brass, 0.20, false, false)
	R27Props3D._add_rot_box(piv, _mats, "BellSkirt", Vector3(0.0, -0.47 * s, 0.0), Vector3(0.30 * s, 0.12 * s, 0.30 * s), Vector3.ZERO, "wood_oak_furniture", 0.6, brass, 0.22, false, false)
	R27Props3D._add_rot_box(piv, _mats, "BellOrb", Vector3(0.0, -0.60 * s, 0.0), Vector3(0.11 * s, 0.14 * s, 0.11 * s), Vector3.ZERO, "plaster_timber_cream", 0.5, chime_tint, 0.95, false, false)
	R27Props3D._add_rot_box(piv, _mats, "BellTag", Vector3(0.0, -0.82 * s, 0.0), Vector3(0.10 * s, 0.28 * s, 0.025), Vector3.ZERO, "awning_red_cream", 0.6, Color.WHITE, 0.0, false, false)

	_swaying_bells.append({"node": piv, "phase": phase, "amp": 0.10})


func _add_npc(
	b: Dictionary,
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
		"pos": _wpos(b, local_pos),
		"yaw_deg": _wyaw(b, local_yaw_deg),
		"tier": "+9m",
	}
	if not lines.is_empty():
		d["lines"] = lines
	_npc_anchors.append(d)


# ---------------------------------------------------------------------------
# 1. grand_tavern — 晨风双层大酒馆 (24.0 x 8.8 x 18.0, 2 Floors floor_2f_y=4.2)
# ---------------------------------------------------------------------------
func _build_grand_tavern(contract_map: Dictionary) -> void:
	var cfg: Dictionary = _build_cfg(contract_map, "grand_tavern", {
		"id": "grand_tavern",
		"name_zh": "晨风双层大酒馆",
		"center": Vector3(-71.0, 9.0, 34.0),
		"face_target_xz": Vector2(0.0, 0.0),
		"width": 24.0,
		"wall_h": 8.8,
		"depth": 18.0,
		"roof_h": 3.4,
		"has_second_floor": true,
		"floor_2f_y": 4.2,
		"roof_tex": "roof_terracotta",
		"wall_tex": "plaster_timber_cream",
		"floor_tex": "wood_planks_oak",
		"plinth_tex": "stone_foundation",
		"door_style": "tavern",
		"door_width": 2.8,
		"door_height": 3.0,
		"door_x": 0.0,
		"sign_kind": "tavern",
		"has_chimney": true,
		"chimney_local_xz": Vector2(-10.82, 2.40),
		"has_dormers": true,
		"cam_dist": 13.4,
		"cam_pitch_deg": -22.0,
		"cam_fov": 44.0,
		"windows": [
			{"wall": "front", "offset": -7.2, "y": 2.05, "w": 1.90, "h": 1.60},
			{"wall": "front", "offset": -3.8, "y": 2.05, "w": 1.90, "h": 1.60},
			{"wall": "front", "offset": 3.8, "y": 2.05, "w": 1.90, "h": 1.60},
			{"wall": "front", "offset": 7.2, "y": 2.05, "w": 1.90, "h": 1.60},
			{"wall": "front", "offset": -7.2, "y": 5.95, "w": 1.75, "h": 1.45},
			{"wall": "front", "offset": -3.4, "y": 5.95, "w": 1.75, "h": 1.45},
			{"wall": "front", "offset": 0.0, "y": 5.95, "w": 1.85, "h": 1.45},
			{"wall": "front", "offset": 3.4, "y": 5.95, "w": 1.75, "h": 1.45},
			{"wall": "front", "offset": 7.2, "y": 5.95, "w": 1.75, "h": 1.45},
			{"wall": "back", "offset": -7.2, "y": 2.05, "w": 1.90, "h": 1.60},
			{"wall": "back", "offset": -2.4, "y": 2.05, "w": 1.90, "h": 1.60},
			{"wall": "back", "offset": 2.4, "y": 2.05, "w": 1.90, "h": 1.60},
			{"wall": "back", "offset": 7.2, "y": 2.05, "w": 1.90, "h": 1.60},
			{"wall": "back", "offset": -7.2, "y": 5.95, "w": 1.75, "h": 1.45},
			{"wall": "back", "offset": -2.4, "y": 5.95, "w": 1.75, "h": 1.45},
			{"wall": "back", "offset": 2.4, "y": 5.95, "w": 1.75, "h": 1.45},
			{"wall": "back", "offset": 7.2, "y": 5.95, "w": 1.75, "h": 1.45},
			{"wall": "left", "offset": -2.20, "y": 2.05, "w": 1.85, "h": 1.60},
			{"wall": "left", "offset": 5.80, "y": 2.05, "w": 1.85, "h": 1.60},
			{"wall": "left", "offset": -5.20, "y": 5.95, "w": 1.70, "h": 1.45},
			{"wall": "left", "offset": -0.20, "y": 5.95, "w": 1.70, "h": 1.45},
			{"wall": "left", "offset": 5.20, "y": 5.95, "w": 1.70, "h": 1.45},
			{"wall": "right", "offset": -6.20, "y": 2.05, "w": 1.85, "h": 1.60},
			{"wall": "right", "offset": 6.20, "y": 2.05, "w": 1.85, "h": 1.60},
			{"wall": "right", "offset": -5.20, "y": 5.95, "w": 1.70, "h": 1.45},
			{"wall": "right", "offset": 0.0, "y": 5.95, "w": 1.70, "h": 1.45},
			{"wall": "right", "offset": 5.20, "y": 5.95, "w": 1.70, "h": 1.45},
		],
	})
	var b: Dictionary = _create_and_register(cfg)
	var int_root: Node3D = b["interior_root"] as Node3D

	# 1F Grand Red-Carpeted Central Promenade (3.2m wide straight from 2.8m double front doors)
	R30Kit.add_rug(b, _mats, "TavernCenterCarpet", Vector3(0.0, 0.0, 1.80), Vector2(3.20, 12.60), 0.0, Color(0.76, 0.24, 0.20))

	# East Wing Grand L-Shaped Oak Bar Counter (x = +7.80) + Bottle Cabinet (x = +11.05)
	_add_bottle_cabinet(b, "TavernBottleCabinet", Vector3(11.05, 0.0, 0.0), 8.20, 3.10, 0.0, "tavern")
	_add_pulse_light(b, "TavernBarWarmLight", Vector3(9.50, 2.75, 0.0), Color("#FFCD74"), 1.85, 11.5, 0.05, 4.2)

	R30Kit.add_counter(b, _mats, "TavernBarCounterMain", Vector3(7.80, 0.0, -0.45), 7.50, 0.90, 1.08, 90.0, "wood_oak_furniture")
	R30Kit.add_furniture_box(b, _mats, "TavernBarCornerPost", Vector3(7.80, 0.58, 3.88), Vector3(0.96, 1.16, 0.96), "timber_beam_dark", 2.0, Color.WHITE, 0.0, true, LAYER_SOLID)
	R30Kit.add_counter(b, _mats, "TavernBarCounterReturn", Vector3(9.65, 0.0, 3.88), 2.40, 0.88, 1.08, 0.0, "wood_oak_furniture")
	_record_audit(b, "tavern_bar_counter", "furniture", Vector3(7.80, 0.0, -0.45), Vector3(1.04, 1.08, 7.64), 0.0, int_root)

	for mz: float in [-3.20, -1.20, 1.00, 2.55]:
		R27Props3D.add_3d_beer_mugs(int_root, _mats, "BarCounterMugs_%.1f" % mz, Vector3(7.80, 1.08, mz), 0.96, 15.0)
	R27Props3D.add_3d_food_feast(int_root, _mats, "BarCounterFeastA", Vector3(7.80, 1.08, -2.20), 0.88, 90.0)
	R27Props3D.add_3d_food_feast(int_root, _mats, "BarCounterFeastB", Vector3(7.80, 1.08, 0.05), 0.88, 90.0)

	# 6 Oak Bar Stools along customer side of bar (x = +6.55)
	for sz: float in [-3.40, -2.10, -0.80, 0.50, 1.80, 3.10]:
		R30Kit.add_furniture_box(b, _mats, "BarStoolSeat_%.1f" % sz, Vector3(6.55, 0.64, sz), Vector3(0.44, 0.08, 0.44), "wood_oak_furniture", 1.5, Color.WHITE, 0.0, false)
		R30Kit.add_furniture_box(b, _mats, "BarStoolLeg_%.1f" % sz, Vector3(6.55, 0.30, sz), Vector3(0.22, 0.60, 0.22), "timber_beam_dark", 1.5, Color.WHITE, 0.0, false)
		_add_cyl_col(b, "BarStoolCol_%.1f" % sz, Vector3(6.55, 0.34, sz), 0.25, 0.68, LAYER_SOLID)
		_record_audit(b, "tavern_stool_%.1f" % sz, "furniture", Vector3(6.55, 0.0, sz), Vector3(0.44, 0.68, 0.44), 0.0, int_root)

	# SE Beer Keg & Ale Barrel Clusters
	R30Kit.add_barrel_cluster(b, _mats, "TavernBarrelsSE", Vector3(9.60, 0.0, 6.45), 5, 18.0)
	R30Kit.add_barrel_cluster(b, _mats, "TavernBarrelsSW_Bar", Vector3(6.85, 0.0, 7.20), 2, -12.0)

	# Monumental West Stone Hearth Fireplace (x = -10.55, z = +2.40, scale = 1.25 -> clear of RoofChimneyStack!)
	var h_omni: OmniLight3D = R30Kit.add_hearth_fireplace(b, _mats, "TavernWestHearth", Vector3(-10.55, 0.0, 2.40), 90.0, 1.25)
	if h_omni != null:
		h_omni.omni_range = 15.0
	var h_flame: Node3D = int_root.get_node_or_null("TavernWestHearth/HearthFire3D/FlamePlumes3D") as Node3D
	if h_flame != null:
		_flame_plumes.append(h_flame)
	R27Props3D.add_3d_hearth_kettle(int_root, _mats, "TavernHearthKettle", Vector3(-10.22, 0.16, 2.40), true)
	R30Kit.add_wall_shield(int_root, _mats, "TavernHearthShield", Vector3(-9.94, 3.20, 2.40), 1.10, 1.25, 90.0)
	_record_audit(b, "tavern_hearth", "furniture", Vector3(-10.55, 0.0, 2.40), Vector3(2.05, 3.60, 2.75), 0.0, int_root)

	# Cozy Lounge Chairs & Hearth Rug beside West Hearth (clear of x=-7.20 staircase!)
	R30Kit.add_rug(b, _mats, "TavernHearthLoungeRug", Vector3(-9.40, 0.0, 2.40), Vector2(2.20, 5.20), 0.0, Color(0.76, 0.34, 0.22))
	_add_chair(b, "HearthLoungeChair_N", Vector3(-9.40, 0.0, 0.35), -145.0, Color(0.78, 0.28, 0.24))
	_add_chair(b, "HearthLoungeChair_S", Vector3(-9.40, 0.0, 4.45), -35.0, Color(0.78, 0.28, 0.24))

	# Raised Bard Performance Stage in NW Corner (clear of staircase foot at x=-7.20, z=-3.50!)
	R30Kit.add_walkable_deck(b, _mats, "BardStageDeck", Vector3(-9.65, 0.14, -6.55), Vector3(3.40, 0.28, 3.20), "wood_oak_furniture", 2.5)
	R30Kit.add_rug(b, _mats, "BardStageRug", Vector3(-9.65, 0.28, -6.55), Vector2(2.80, 2.60), 0.0, Color(0.76, 0.24, 0.20))
	_add_wall_tapestry(b, "back", "BardStageTapestry", Vector3(-9.65, 2.25, -8.52), 1.80, 1.95, 0.0, "tapestry_windbell", Color(1.06, 0.96, 0.88))
	_record_audit(b, "tavern_bard_stage", "furniture", Vector3(-9.65, 0.0, -6.55), Vector3(3.40, 0.28, 3.20), 0.28, int_root)

	# 6 Generous Oak Banquet Tables with wide >= 3.2m central promenade & >= 1.5m side aisles
	var tables: Array = [
		["TavernTable_SW", Vector3(-2.75, 0.0, 5.60)],
		["TavernTable_WC", Vector3(-2.75, 0.0, 0.80)],
		["TavernTable_NW", Vector3(-2.75, 0.0, -4.45)],
		["TavernTable_SE", Vector3(2.85, 0.0, 5.60)],
		["TavernTable_EC", Vector3(2.85, 0.0, 0.80)],
		["TavernTable_NE", Vector3(3.45, 0.0, -4.55)],
	]
	for tb_v: Variant in tables:
		var tb: Array = tb_v as Array
		var tname: String = str(tb[0])
		var tpos: Vector3 = tb[1] as Vector3
		R30Kit.add_table_set(b, _mats, tname, tpos, Vector2(1.85, 0.96), 0.0, true, true)
		_record_audit(b, tname, "furniture", tpos, Vector3(1.85, 0.80, 0.96), 0.0, int_root)

	# Wide 2.2m Interior Oak Staircase along NW/West Bay: (-7.20, 0, -3.50) -> (-7.20, 4.20, +3.30)
	R30Kit.add_interior_stair(b, _mats, "TavernMainStair", Vector3(-7.20, 0.0, -3.50), Vector3(-7.20, 4.20, 3.30), 2.20, 14)

	# Grand 2F Mezzanine Slabs (y = 4.20m, thickness 0.24m -> center y = 4.08m, strictly 0.04m clear of Belt2F_Beam & Belt2F_SideBeam!)
	R30Kit.add_walkable_deck(b, _mats, "Mezz2F_SWLanding", Vector3(-7.52, 4.08, 5.88), Vector3(7.84, 0.24, 5.12), "wood_planks_oak", 3.5)
	R30Kit.add_walkable_deck(b, _mats, "Mezz2F_WestBridge", Vector3(-4.70, 4.08, 0.16), Vector3(2.20, 0.24, 6.28), "wood_planks_oak", 3.5)
	R30Kit.add_walkable_deck(b, _mats, "Mezz2F_NorthWing", Vector3(0.0, 4.08, -5.72), Vector3(22.88, 0.24, 5.44), "wood_planks_oak", 3.5)

	# 6 Solid Timber Load-Bearing Columns (y in [0.0, 3.74]) + Cross-Beams (y in [3.74, 3.96])
	var col_pts: Array[Vector3] = [
		Vector3(-9.20, 1.87, -3.12),
		Vector3(-3.72, 1.87, -3.12),
		Vector3(2.80, 1.87, -3.12),
		Vector3(9.20, 1.87, -3.12),
		Vector3(-3.72, 1.87, 3.44),
		Vector3(-3.72, 1.87, 8.10),
	]
	for ci: int in range(col_pts.size()):
		var cp: Vector3 = col_pts[ci]
		R30Kit.add_furniture_box(b, _mats, "TavernLoadCol_%d" % ci, cp, Vector3(0.32, 3.74, 0.32), "timber_beam_dark", 2.0, Color.WHITE, 0.0, true, LAYER_SOLID)
		_record_audit(b, "tavern_col_%d" % ci, "furniture", Vector3(cp.x, 0.0, cp.z), Vector3(0.32, 3.74, 0.32), 0.0, int_root)

	R30Kit.add_furniture_box(b, _mats, "TavernCrossBeam_N", Vector3(0.0, 3.85, -3.12), Vector3(22.88, 0.22, 0.22), "timber_beam_dark", 3.0, Color.WHITE, 0.0, true, LAYER_SOLID)
	R30Kit.add_furniture_box(b, _mats, "TavernCrossBeam_W", Vector3(-3.72, 3.85, 2.74), Vector3(0.22, 0.22, 11.40), "timber_beam_dark", 3.0, Color.WHITE, 0.0, true, LAYER_SOLID)
	R30Kit.add_furniture_box(b, _mats, "TavernCrossBeam_SW", Vector3(-7.75, 3.85, 3.44), Vector3(7.60, 0.22, 0.22), "timber_beam_dark", 3.0, Color.WHITE, 0.0, true, LAYER_SOLID)

	# 2F Timber Balustrades (LAYER_GUARDRAIL = 32, leaving stair arrival x in [-8.35, -6.05] at z=+3.32 open!)
	_add_balustrade_run(b, "MezzRail_NorthMain", Vector3(-3.55, 4.20, -3.08), Vector3(11.40, 4.20, -3.08), 1.00)
	_add_balustrade_run(b, "MezzRail_NorthWest", Vector3(-11.40, 4.20, -3.08), Vector3(-5.90, 4.20, -3.08), 1.00)
	_add_balustrade_run(b, "MezzRail_BridgeEast", Vector3(-3.68, 4.20, -2.92), Vector3(-3.68, 4.20, 8.36), 1.00)
	_add_balustrade_run(b, "MezzRail_BridgeWest", Vector3(-5.72, 4.20, -2.92), Vector3(-5.72, 4.20, 3.24), 1.00)
	_add_balustrade_run(b, "MezzRail_LandingNE", Vector3(-5.95, 4.20, 3.40), Vector3(-3.82, 4.20, 3.40), 1.00)
	_add_balustrade_run(b, "MezzRail_LandingNW", Vector3(-9.45, 4.20, 3.40), Vector3(-8.45, 4.20, 3.40), 1.00)

	# 2F Guest Bedroom Alcove 1 (NW Suite, x in [-11.4, -6.0])
	R30Kit.add_rug(b, _mats, "Alcove2F_1_Rug", Vector3(-9.40, 4.20, -6.00), Vector2(2.80, 2.60), 0.0, Color(0.76, 0.24, 0.20))
	R30Kit.add_bed(b, _mats, "Alcove2F_1_Bed", Vector3(-10.10, 4.20, -6.90), 0.0, Color(0.98, 0.90, 0.80))
	R30Kit.add_furniture_box(b, _mats, "Alcove2F_1_Nightstand", Vector3(-8.70, 4.20 + 0.28, -7.80), Vector3(0.56, 0.56, 0.56), "wood_oak_furniture", 1.5, Color.WHITE, 0.0, true, LAYER_SOLID)
	R27Props3D.add_3d_lantern(int_root, _mats, "Alcove2F_1_Lamp", Vector3(-8.70, 4.20 + 0.56, -7.80), 0.34, 0.42, 1.55, true)
	R30Kit.add_bookshelf(b, _mats, "Alcove2F_1_Shelf", Vector3(-11.15, 4.20, -7.45), 1.20, 1.95, 90.0)
	R30Kit.add_furniture_box(b, _mats, "Alcove2F_1_Partition", Vector3(-5.95, 4.20 + 1.10, -6.90), Vector3(0.18, 2.20, 2.70), "timber_beam_dark", 2.0, Color.WHITE, 0.0, true, LAYER_SOLID)
	_record_audit(b, "tavern_2f_bed_1", "furniture", Vector3(-10.10, 4.20, -6.90), Vector3(1.32, 0.65, 1.94), 4.20, int_root)

	# 2F Central Reading Lounge Gallery (x in [-5.6, +1.5])
	R30Kit.add_rug(b, _mats, "Lounge2F_Rug", Vector3(-2.10, 4.20, -5.60), Vector2(3.60, 2.80), 0.0, Color(0.24, 0.56, 0.62))
	R30Kit.add_bookshelf(b, _mats, "Lounge2F_ShelfL", Vector3(-4.80, 4.20, -8.08), 1.60, 2.05, 0.0)
	R30Kit.add_bookshelf(b, _mats, "Lounge2F_ShelfC", Vector3(0.0, 4.20, -8.08), 1.35, 2.05, 0.0)
	R30Kit.add_table_set(b, _mats, "Lounge2F_TeaTable", Vector3(-2.10, 4.20, -5.50), Vector2(1.50, 0.90), 0.0, true, false)
	R27Props3D.add_3d_lantern(int_root, _mats, "Lounge2F_TableLamp", Vector3(-2.10, 4.20 + 0.80, -5.50), 0.30, 0.38, 1.50, true)
	_add_wall_pennant_banner(b, "back", "TavernBanner_2F_W", Vector3(-0.78, 6.45, -8.54), 0.72, 1.40, 0.0, "crimson_gold")
	_add_wall_pennant_banner(b, "back", "TavernBanner_2F_E", Vector3(0.78, 6.45, -8.54), 0.72, 1.40, 0.0, "crimson_gold")

	# 2F Guest Bedroom Alcove 2 (Center-East Suite, x in [+1.7, +6.4])
	R30Kit.add_furniture_box(b, _mats, "Alcove2F_2_Partition", Vector3(1.65, 4.20 + 1.10, -6.90), Vector3(0.18, 2.20, 2.70), "timber_beam_dark", 2.0, Color.WHITE, 0.0, true, LAYER_SOLID)
	R30Kit.add_rug(b, _mats, "Alcove2F_2_Rug", Vector3(4.50, 4.20, -6.00), Vector2(2.60, 2.60), 0.0, Color(0.24, 0.56, 0.62))
	R30Kit.add_bed(b, _mats, "Alcove2F_2_Bed", Vector3(4.85, 4.20, -6.65), 0.0, Color(0.78, 0.88, 0.98))
	R30Kit.add_furniture_box(b, _mats, "Alcove2F_2_Nightstand", Vector3(3.55, 4.20 + 0.28, -7.80), Vector3(0.56, 0.56, 0.56), "wood_oak_furniture", 1.5, Color.WHITE, 0.0, true, LAYER_SOLID)
	R27Props3D.add_3d_lantern(int_root, _mats, "Alcove2F_2_Lamp", Vector3(3.55, 4.20 + 0.56, -7.80), 0.34, 0.42, 1.55, true)
	R30Kit.add_bookshelf(b, _mats, "Alcove2F_2_Shelf", Vector3(4.80, 4.20, -8.08), 1.40, 1.95, 0.0)
	_record_audit(b, "tavern_2f_bed_2", "furniture", Vector3(4.85, 4.20, -6.65), Vector3(1.32, 0.65, 1.94), 4.20, int_root)

	# 2F Guest Bedroom Alcove 3 (NE Suite, x in [+6.6, +11.4])
	R30Kit.add_furniture_box(b, _mats, "Alcove2F_3_Partition", Vector3(6.45, 4.20 + 1.10, -6.90), Vector3(0.18, 2.20, 2.70), "timber_beam_dark", 2.0, Color.WHITE, 0.0, true, LAYER_SOLID)
	R30Kit.add_rug(b, _mats, "Alcove2F_3_Rug", Vector3(9.45, 4.20, -6.00), Vector2(2.60, 2.60), 0.0, Color(0.84, 0.56, 0.28))
	R30Kit.add_bed(b, _mats, "Alcove2F_3_Bed", Vector3(9.80, 4.20, -6.90), 0.0, Color(1.04, 0.90, 0.72))
	R30Kit.add_furniture_box(b, _mats, "Alcove2F_3_Nightstand", Vector3(8.50, 4.20 + 0.28, -7.80), Vector3(0.56, 0.56, 0.56), "wood_oak_furniture", 1.5, Color.WHITE, 0.0, true, LAYER_SOLID)
	R27Props3D.add_3d_lantern(int_root, _mats, "Alcove2F_3_Lamp", Vector3(8.50, 4.20 + 0.56, -7.80), 0.34, 0.42, 1.55, true)
	R30Kit.add_bookshelf(b, _mats, "Alcove2F_3_Shelf", Vector3(11.15, 4.20, -7.45), 1.20, 1.95, -90.0)
	_record_audit(b, "tavern_2f_bed_3", "furniture", Vector3(9.80, 4.20, -6.90), Vector3(1.32, 0.65, 1.94), 4.20, int_root)

	# 2F SW Gallery Overlook Lounge (clear of stair arrival x in [-8.3, -6.0], z in [3.4, 5.4])
	R30Kit.add_rug(b, _mats, "Landing2F_Rug", Vector3(-9.75, 4.20, 6.20), Vector2(2.80, 2.60), 0.0, Color(0.76, 0.24, 0.20))
	R30Kit.add_furniture_box(b, _mats, "Landing2F_Bench", Vector3(-9.50, 4.20 + 0.24, 7.65), Vector3(1.75, 0.48, 0.56), "wood_oak_furniture", 1.8, Color.WHITE, 0.0, true, LAYER_SOLID)
	R30Kit.add_furniture_box(b, _mats, "Landing2F_SideTable", Vector3(-5.00, 4.20 + 0.34, 7.65), Vector3(0.68, 0.68, 0.68), "wood_oak_furniture", 1.4, Color.WHITE, 0.0, true, LAYER_SOLID)
	R27Props3D.add_3d_lantern(int_root, _mats, "Landing2F_Lamp", Vector3(-5.00, 4.20 + 0.68, 7.65), 0.32, 0.40, 1.55, true)
	_add_potted_plant(b, "Landing2F_Plant", Vector3(-10.85, 4.20, 7.75), 0.85, 25.0)

	# 2F NW/NE Corner Structural Timber Pilasters on wall_groups["back"] (closes 4cm corner joint hairline crack)
	var wgroups_tav: Dictionary = b["wall_groups"] as Dictionary
	var back_wg_tav: Node3D = wgroups_tav.get("back", int_root) as Node3D
	for csgn: float in [-1.0, 1.0]:
		var cname: String = "Tavern2F_CornerPilaster_%s" % ("NW" if csgn < 0.0 else "NE")
		var cpos: Vector3 = Vector3(csgn * 11.48, 4.20 + 2.26, -8.48)
		_add_cutaway_box(back_wg_tav, cname, cpos, Vector3(0.48, 4.52, 0.48), "timber_beam_dark", 2.2, Color.WHITE)
		_add_box_col(b, cname + "_Col", cpos, Vector3(0.48, 4.52, 0.48), 0.0, LAYER_SOLID)

	# Keep East chandelier centered over East 1F dining wing so 2F showcase view stays unobstructed
	var tav_chand_e: Node3D = int_root.get_node_or_null("AutoChandelier_5.8") as Node3D
	if tav_chand_e != null:
		tav_chand_e.position = Vector3(2.85, 8.56, 2.20)

	# 2F Warm Bounce Lights
	_add_pulse_light(b, "Tavern2F_WarmNW", Vector3(-8.2, 6.6, -5.2), Color("#FFE0A4"), 1.85, 12.5, 0.04, 3.5)
	_add_pulse_light(b, "Tavern2F_WarmC", Vector3(0.0, 6.6, -5.2), Color("#FFE0A4"), 1.85, 12.5, 0.04, 3.6)
	_add_pulse_light(b, "Tavern2F_WarmNE", Vector3(8.2, 6.6, -5.2), Color("#FFE0A4"), 1.85, 12.5, 0.04, 3.8)
	_add_pulse_light(b, "Tavern2F_WarmSW", Vector3(-7.6, 6.6, 5.8), Color("#FFE0A4"), 1.65, 11.5, 0.04, 3.2)

	# NPCs & Inn Rest Interaction Anchor
	_add_npc(b, "marta", "marta", "掌柜 玛尔塔", Vector3(9.45, 0.0, -0.45), -90.0, "innkeeper", "inn_rest", "", "", [
		"欢迎来到晨风双层大酒馆！24米挑高大厅和二楼三间观景客房都已收拾妥当。",
		"想在二楼客房美美歇一晚吗？只要 30G 就能让全队恢复全部生命与魔力。",
	])
	_add_npc(b, "tavern_bard", "bard", "吟游诗人 布林", Vector3(-9.65, 0.28, -6.55), 135.0, "bard", "", "", "", [
		"♪ 环山王都四层灯火照着翡翠港湾，晨风酒馆的麦酒暖遍天涯旅人～",
		"走上西北宽阔橡木楼梯穿过二楼回廊，就能俯瞰整座大厅的壁炉暖火和欢笑声！",
	])
	_add_npc(b, "tavern_patron_a", "patron_a", "老水手 格雷", Vector3(-1.45, 0.0, 5.60), -90.0, "patron", "", "", "", [
		"刚才在 0m 翡翠海湾码头系好帆船，顺着阶梯上来直奔这间大酒馆喝麦酒啦！",
	])
	_add_npc(b, "tavern_patron_b", "patron_b", "石匠 托马斯", Vector3(2.05, 0.0, -4.55), 90.0, "patron", "", "", "", [
		"六根实木承重柱托起整片二楼环廊与三间客房，这手艺在全王都也是数一数二的。",
	])
	_add_npc(b, "tavern_patron_c", "villager_f", "商旅 艾琳", Vector3(-4.70, 4.20, -4.10), 160.0, "patron", "", "", "", [
		"站在二楼木栏边听着楼下鲁特琴声，连旅途的疲惫都散去了一大半呢。",
	])

	_interact_anchors.append({
		"id": "tavern_inn_rest",
		"kind": "tavern_inn_rest",
		"name": "晨风旅馆休息",
		"label": "[E] 晨风双层大酒馆休息（30G · 回复全队 HP/MP）",
		"pos": _wpos(b, Vector3(5.60, 0.0, -0.45)),
		"radius": 3.0,
		"cost_gold": 30,
		"floor_idx": 0,
	})


# ---------------------------------------------------------------------------
# 2. mia_bakery — 米娅蜂蜜面包工坊与阳光茶室 (18.0 x 5.6 x 14.0)
# ---------------------------------------------------------------------------
func _build_mia_bakery(contract_map: Dictionary) -> void:
	var cfg: Dictionary = _build_cfg(contract_map, "mia_bakery", {
		"id": "mia_bakery",
		"name_zh": "米娅蜂蜜面包工坊与茶室",
		"center": Vector3(12.0, 9.0, 77.0),
		"face_target_xz": Vector2(10.0, 52.0),
		"width": 18.0,
		"wall_h": 5.6,
		"depth": 14.0,
		"roof_h": 3.0,
		"has_second_floor": false,
		"roof_tex": "roof_slate_blue",
		"wall_tex": "plaster_warm_ochre",
		"floor_tex": "wood_planks_oak",
		"plinth_tex": "stone_foundation",
		"door_style": "cottage",
		"door_width": 2.6,
		"door_height": 2.8,
		"door_x": 0.0,
		"sign_kind": "bakery",
		"has_chimney": true,
		"chimney_local_xz": Vector2(-3.15, -5.75),
		"has_dormers": false,
		"cam_dist": 11.4,
		"cam_pitch_deg": -23.0,
		"cam_fov": 44.0,
		"windows": [
			{"wall": "front", "offset": -5.20, "y": 2.00, "w": 2.40, "h": 1.75},
			{"wall": "front", "offset": 5.20, "y": 2.00, "w": 2.40, "h": 1.75},
			{"wall": "back", "offset": -6.40, "y": 2.10, "w": 1.60, "h": 1.55},
			{"wall": "back", "offset": 6.40, "y": 2.10, "w": 1.60, "h": 1.55},
			{"wall": "left", "offset": -2.20, "y": 2.00, "w": 1.90, "h": 1.65},
			{"wall": "left", "offset": 2.60, "y": 2.00, "w": 1.90, "h": 1.65},
			{"wall": "right", "offset": -2.20, "y": 2.00, "w": 1.90, "h": 1.65},
			{"wall": "right", "offset": 2.60, "y": 2.00, "w": 1.90, "h": 1.65},
		],
	})
	var b: Dictionary = _create_and_register(cfg)
	var int_root: Node3D = b["interior_root"] as Node3D

	# Central Kitchen Timber Archway framing central passage (x in [-1.64, +1.64], 100% clear of all back/side windows!)
	for ax: float in [-1.40, 1.40]:
		R30Kit.add_furniture_box(b, _mats, "BakeryArchCol_%.1f" % ax, Vector3(ax, 1.62, -1.10), Vector3(0.36, 3.24, 0.36), "timber_beam_dark", 2.0, Color.WHITE, 0.0, true, LAYER_SOLID)
	R30Kit.add_furniture_box(b, _mats, "BakeryArchLintel", Vector3(0.0, 3.45, -1.10), Vector3(3.28, 0.42, 0.42), "timber_beam_dark", 3.0, Color.WHITE, 0.0, true, LAYER_SOLID)

	# Zone 1: Front Sunlit Cafe & Patisserie (z in [-0.9, +6.6])
	R30Kit.add_rug(b, _mats, "BakeryCafeRug", Vector3(-4.98, 0.0, 2.75), Vector2(5.40, 5.20), 0.0, Color(0.86, 0.62, 0.28))

	# 4 Cozy Sunlit Tea-Cafe Tables shifted West by 0.75m for generous entry aisle around party spawn
	var cafe_spots: Array[Vector3] = [
		Vector3(-6.30, 0.0, 1.35),
		Vector3(-6.30, 0.0, 4.15),
		Vector3(-3.65, 0.0, 1.35),
		Vector3(-3.65, 0.0, 4.15),
	]
	for ci: int in range(cafe_spots.size()):
		var cp: Vector3 = cafe_spots[ci]
		R30Kit.add_table_set(b, _mats, "BakeryCafeTable_%d" % ci, cp, Vector2(1.26, 0.90), 0.0, true, false)
		R30Kit.add_furniture_box(b, _mats, "BakeryCafePlate_%d" % ci, cp + Vector3(-0.18, 0.82, 0.0), Vector3(0.28, 0.04, 0.26), "sail_cloth_cream", 0.8, Color(1.0, 0.98, 0.92), 10.0 * float(ci), false)
		R30Kit.add_furniture_box(b, _mats, "BakeryCafeBun_%d" % ci, cp + Vector3(-0.18, 0.875, 0.0), Vector3(0.16, 0.07, 0.15), "plaster_warm_ochre", 0.6, Color(1.15, 0.86, 0.34), -8.0 * float(ci), false)
		R30Kit.add_furniture_box(b, _mats, "BakeryTeaPot_%d" % ci, cp + Vector3(0.24, 0.87, 0.04), Vector3(0.16, 0.14, 0.16), "roof_slate_blue", 0.6, Color(0.92, 0.98, 1.06), 15.0, false)
		_record_audit(b, "bakery_cafe_%d" % ci, "furniture", cp, Vector3(1.26, 0.80, 0.90), 0.0, int_root)

	# Long L-Shaped Golden-Oak Pastry Display Counter (x = +3.35)
	R30Kit.add_counter(b, _mats, "BakeryDisplayCounter", Vector3(3.35, 0.0, 2.00), 4.80, 0.90, 1.02, 90.0, "wood_oak_furniture")
	R30Kit.add_furniture_box(b, _mats, "BakeryCounterPost", Vector3(3.35, 0.55, 4.98), Vector3(0.92, 1.10, 0.92), "timber_beam_dark", 1.8, Color.WHITE, 0.0, true, LAYER_SOLID)
	R30Kit.add_counter(b, _mats, "BakeryDisplayReturn", Vector3(5.35, 0.0, 4.98), 2.80, 0.88, 1.02, 0.0, "wood_oak_furniture")
	_record_audit(b, "bakery_counter", "furniture", Vector3(3.35, 0.0, 2.00), Vector3(1.04, 1.02, 4.94), 0.0, int_root)

	R27Props3D.add_3d_food_feast(int_root, _mats, "BakeryLoavesFeastA", Vector3(3.35, 1.02, 0.35), 0.88, 90.0)
	R27Props3D.add_3d_food_feast(int_root, _mats, "BakeryLoavesFeastB", Vector3(3.35, 1.02, 2.15), 0.88, 90.0)
	R27Props3D.add_3d_food_feast(int_root, _mats, "BakeryLoavesFeastC", Vector3(3.35, 1.02, 3.80), 0.86, 90.0)
	R30Kit.add_furniture_box(b, _mats, "BakeryHoneyCakeTray", Vector3(5.15, 1.08, 4.98), Vector3(0.38, 0.12, 0.36), "plaster_warm_ochre", 1.0, Color(1.12, 0.84, 0.36), 8.0, false)
	R30Kit.add_furniture_box(b, _mats, "BakeryFruitBasketTop", Vector3(5.95, 1.15, 4.98), Vector3(0.38, 0.26, 0.38), "market_fruit_crates", 1.2, Color.WHITE, -6.0, false)
	R27Props3D.add_3d_lantern(int_root, _mats, "BakeryCounterLamp", Vector3(3.35, 1.02, 1.25), 0.32, 0.42, 1.50, true)

	# East Patisserie Bread Rack & Fruit Crates (clear of East windows)
	R30Kit.add_furniture_box(b, _mats, "BakeryWallRack", Vector3(7.95, 0.95, 0.25), Vector3(0.68, 1.90, 2.30), "wood_oak_furniture", 2.4, Color.WHITE, 0.0, true, LAYER_SOLID)
	R30Kit.add_crate_stack(b, _mats, "BakeryFruitCratesSE", Vector3(7.75, 0.0, 5.40), -18.0, "market_fruit_crates", Color.WHITE)
	_add_potted_plant(b, "BakeryPlant_SW", Vector3(-7.60, 0.0, 5.75), 0.84, 22.0)
	_add_potted_plant(b, "BakeryPlant_Center", Vector3(1.95, 0.0, 5.75), 0.82, -18.0)

	# Zone 2: Back Artisan Baking Kitchen (z in [-6.6, -1.3])
	# Twin Vaulted Red-Brick Baking Ovens
	for oi: int in range(2):
		var ox: float = -3.10 if oi == 0 else 2.80
		var tag: String = "L" if oi == 0 else "R"
		var ov_omni: OmniLight3D = R30Kit.add_hearth_fireplace(b, _mats, "BakeryBrickOven_" + tag, Vector3(ox, 0.0, -5.50), 0.0, 1.00)
		if ov_omni != null:
			ov_omni.omni_range = 11.0
		var ov_flame: Node3D = int_root.get_node_or_null("BakeryBrickOven_%s/HearthFire3D/FlamePlumes3D" % tag) as Node3D
		if ov_flame != null:
			_flame_plumes.append(ov_flame)
		R30Kit.add_furniture_box(b, _mats, "BakeryOvenVaultCrown_" + tag, Vector3(ox, 2.68, -5.12), Vector3(2.04, 0.54, 0.96), "hearth_brick_stone", 2.4, Color.WHITE, 0.0, true, LAYER_SOLID)
		_record_audit(b, "bakery_brick_oven_" + tag.to_lower(), "furniture", Vector3(ox, 0.0, -5.50), Vector3(2.20, 2.50, 1.50), 0.0, int_root)

	# Large Oak Kneading Workbench + Flour Sacks + Wheat Sheaves + Wood Storage Shelves
	R30Kit.add_table_set(b, _mats, "BakeryKneadingTable", Vector3(-0.15, 0.0, -3.15), Vector2(3.00, 1.05), 0.0, false, false)
	R30Kit.add_furniture_box(b, _mats, "BakeryDoughLoafA", Vector3(-0.75, 0.86, -3.15), Vector3(0.36, 0.12, 0.28), "plaster_warm_ochre", 0.8, Color(1.06, 0.94, 0.68), 10.0, false)
	R30Kit.add_furniture_box(b, _mats, "BakeryDoughLoafB", Vector3(0.45, 0.86, -3.15), Vector3(0.34, 0.12, 0.26), "plaster_warm_ochre", 0.8, Color(1.08, 0.90, 0.60), -14.0, false)
	_record_audit(b, "bakery_kneading_table", "furniture", Vector3(-0.15, 0.0, -3.15), Vector3(3.00, 0.80, 1.05), 0.0, int_root)

	R30Kit.add_furniture_box(b, _mats, "BakeryFlourSackA", Vector3(-6.60, 0.34, -5.10), Vector3(0.62, 0.68, 0.58), "sail_cloth_cream", 1.5, Color(0.98, 0.94, 0.84), 12.0, true, LAYER_SOLID)
	R30Kit.add_furniture_box(b, _mats, "BakeryFlourSackB", Vector3(-5.85, 0.30, -5.20), Vector3(0.56, 0.60, 0.54), "sail_cloth_cream", 1.5, Color(0.95, 0.90, 0.78), -18.0, true, LAYER_SOLID)
	_add_wheat_sheaf(b, "BakeryWheatSheaf_L", Vector3(-6.90, 0.0, -3.85), 0.96, 15.0)
	_add_wheat_sheaf(b, "BakeryWheatSheaf_R", Vector3(6.80, 0.0, -5.20), 0.96, -20.0)

	R30Kit.add_bookshelf(b, _mats, "BakeryKitchenShelf_L", Vector3(-8.20, 0.0, -5.00), 1.80, 2.25, 90.0)
	R30Kit.add_bookshelf(b, _mats, "BakeryKitchenShelf_R", Vector3(8.20, 0.0, -5.00), 1.80, 2.25, -90.0)

	# Wall Hanging Herbs mounted flush on wall_groups["back"|"right"] with brackets (zero window overlap!)
	_add_wall_hanging_herbs(b, "back", "BakeryHerbs_C", Vector3(-0.15, 2.65, -6.54), 1.30, 0.78, 0.0)
	_add_wall_hanging_herbs(b, "right", "BakeryHerbs_R", Vector3(8.54, 2.65, 0.25), 1.15, 0.78, -90.0)

	# Mia NPC + Bakery Shop Anchor + Cafe Patron
	_add_npc(b, "mia", "mia", "面包师米娅", Vector3(4.80, 0.0, 2.10), -90.0, "晨风面包坊店主", "", "mia_bakery", "mia_locked")
	_add_npc(b, "bakery_patron", "villager_f", "茶室常客 索菲", Vector3(-5.00, 0.0, 4.15), 90.0, "茶客", "", "", "", [
		"阳光穿过米娅面包坊的落地花窗洒在茶桌上，刚出炉的蜂蜜面包配红茶真是绝配！",
	])
	_shop_anchors.append({
		"id": "mia_bakery",
		"name": "米娅蜂蜜面包坊",
		"title": "米娅蜂蜜面包工坊与茶室",
		"service": "item_shop",
		"shop_type": "bakery",
		"pos": _wpos(b, Vector3(1.85, 0.0, 2.10)),
		"yaw_deg": _wyaw(b, 90.0),
		"npc_id": "mia",
		"radius": 3.0,
		"label": "[E] 米娅蜂蜜面包工坊 · 蜂蜜面包与补给",
		"prompt": "[E] 米娅蜂蜜面包工坊 · 蜂蜜面包与补给",
	})


# ---------------------------------------------------------------------------
# 3. hawk_smithy — 霍克重型锻造厂与兵甲库 (18.0 x 5.8 x 14.0)
# ---------------------------------------------------------------------------
func _build_hawk_smithy(contract_map: Dictionary) -> void:
	var cfg: Dictionary = _build_cfg(contract_map, "hawk_smithy", {
		"id": "hawk_smithy",
		"name_zh": "霍克重型锻造厂与兵甲库",
		"center": Vector3(-74.0, 9.0, -25.0),
		"face_target_xz": Vector2(0.0, 0.0),
		"width": 18.0,
		"wall_h": 5.8,
		"depth": 14.0,
		"roof_h": 3.0,
		"has_second_floor": false,
		"roof_tex": "roof_slate_blue",
		"wall_tex": "stone_foundation",
		"floor_tex": "plaza_flagstone",
		"plinth_tex": "stone_foundation",
		"door_style": "smithy",
		"door_width": 2.8,
		"door_height": 3.0,
		"door_x": 0.0,
		"sign_kind": "smithy",
		"has_chimney": true,
		"chimney_local_xz": Vector2(-5.40, -5.40),
		"has_dormers": false,
		"cam_dist": 11.4,
		"cam_pitch_deg": -23.0,
		"cam_fov": 44.0,
		"windows": [
			{"wall": "front", "offset": -5.40, "y": 2.05, "w": 1.90, "h": 1.60},
			{"wall": "front", "offset": 5.40, "y": 2.05, "w": 1.90, "h": 1.60},
			{"wall": "back", "offset": 1.75, "y": 2.15, "w": 1.70, "h": 1.55},
			{"wall": "back", "offset": 4.50, "y": 2.15, "w": 1.70, "h": 1.55},
			{"wall": "left", "offset": 1.80, "y": 2.05, "w": 1.90, "h": 1.60},
			{"wall": "right", "offset": 3.60, "y": 2.05, "w": 1.90, "h": 1.60},
		],
	})
	var b: Dictionary = _create_and_register(cfg)
	var int_root: Node3D = b["interior_root"] as Node3D
	var sm_chand_r: Node3D = int_root.get_node_or_null("AutoChandelier_4.3") as Node3D
	if sm_chand_r != null:
		sm_chand_r.position = Vector3(7.10, 5.56, 1.80)

	# Wide Stone Archway Columns separating Left Forge Wing & Right Armory Wing (z = +2.4..+6.6 open for front entry!)
	for az: float in [-5.80, -2.20, 1.40]:
		R30Kit.add_furniture_box(b, _mats, "SmithyArchCol_%.1f" % az, Vector3(0.15, 1.70, az), Vector3(0.42, 3.40, 0.42), "stone_foundation", 2.2, Color.WHITE, 0.0, true, LAYER_SOLID)
	R30Kit.add_furniture_box(b, _mats, "SmithyArchLintel", Vector3(0.15, 3.62, -2.20), Vector3(0.52, 0.44, 7.72), "timber_beam_dark", 3.0, Color.WHITE, 0.0, true, LAYER_SOLID)

	# Zone 1: Left Heavy Forge Wing (x in [-8.5, -0.5])
	var forge_omni: OmniLight3D = R30Kit.add_hearth_fireplace(b, _mats, "HawkForgeHearth", Vector3(-5.25, 0.0, -5.35), 0.0, 1.25)
	if forge_omni != null:
		forge_omni.light_color = Color("#FF7D2A")
		forge_omni.omni_range = 14.0
	var forge_flame: Node3D = int_root.get_node_or_null("HawkForgeHearth/HearthFire3D/FlamePlumes3D") as Node3D
	if forge_flame != null:
		_flame_plumes.append(forge_flame)
	_record_audit(b, "smithy_forge_hearth", "furniture", Vector3(-5.25, 0.0, -5.35), Vector3(2.75, 3.60, 2.00), 0.0, int_root)

	# Big Wooden Bellows beside Forge
	R30Kit.add_furniture_box(b, _mats, "ForgeBellowsFrame", Vector3(-7.45, 0.38, -3.50), Vector3(0.84, 0.76, 1.08), "timber_beam_dark", 1.8, Color.WHITE, 24.0, true, LAYER_SOLID)
	R30Kit.add_furniture_box(b, _mats, "ForgeBellowsBag", Vector3(-7.42, 0.88, -3.50), Vector3(0.68, 0.26, 0.92), "tavern_wood_wainscot", 1.5, Color(0.84, 0.56, 0.36), 24.0, true, LAYER_SOLID)

	# Twin Heavy Iron Anvils on Oak Stumps
	var anvil_specs: Array = [
		["AnvilA", Vector3(-4.15, 0.0, -1.75), 14.0],
		["AnvilB", Vector3(-2.45, 0.0, -0.25), -18.0],
	]
	for av_v: Variant in anvil_specs:
		var av: Array = av_v as Array
		var apfx: String = str(av[0])
		var apos: Vector3 = av[1] as Vector3
		var ayaw: float = float(av[2])
		R30Kit.add_furniture_box(b, _mats, apfx + "_Stump", apos + Vector3(0.0, 0.28, 0.0), Vector3(0.68, 0.56, 0.68), "timber_beam_dark", 1.6, Color.WHITE, ayaw, true, LAYER_SOLID)
		R30Kit.add_furniture_box(b, _mats, apfx + "_Body", apos + Vector3(0.0, 0.76, 0.0), Vector3(0.88, 0.40, 0.46), "curb_stone", 1.4, Color(0.32, 0.35, 0.40), ayaw, true, LAYER_SOLID)
		var horn_off: Vector3 = Basis(Vector3.UP, deg_to_rad(ayaw)) * Vector3(0.58, 0.0, 0.0)
		R30Kit.add_furniture_box(b, _mats, apfx + "_Horn", apos + Vector3(0.0, 0.81, 0.0) + horn_off, Vector3(0.28, 0.18, 0.24), "curb_stone", 1.2, Color(0.38, 0.42, 0.48), ayaw, false)
		_record_audit(b, "smithy_" + apfx.to_lower(), "furniture", apos, Vector3(0.88, 0.96, 0.68), 0.0, int_root)

	# Oak Quench Trough & Oak Barrel
	_add_quench_trough(b, "QuenchWaterTrough", Vector3(-5.90, 0.0, -1.55), 8.0)
	R30Kit.add_barrel_cluster(b, _mats, "QuenchBarrelOak", Vector3(-6.10, 0.0, 0.05), 1, 15.0)

	# Dark Charcoal / Ore Crates (ZERO fruit crates!) & Stacked Iron Ingots
	R30Kit.add_crate_stack(b, _mats, "SmithyCoalCrates", Vector3(-7.40, 0.0, 4.40), 16.0, "timber_beam_dark", Color(0.42, 0.40, 0.42))
	R30Kit.add_furniture_box(b, _mats, "SmithyIngotPallet", Vector3(-7.40, 0.14, 1.85), Vector3(1.04, 0.28, 1.04), "wood_oak_furniture", 1.5, Color.WHITE, 0.0, true, LAYER_SOLID)
	for ii: int in range(3):
		R30Kit.add_furniture_box(b, _mats, "IronIngotLo_%d" % ii, Vector3(-7.40, 0.37, 1.56 + float(ii) * 0.28), Vector3(0.76, 0.18, 0.18), "curb_stone", 0.8, Color(0.45, 0.50, 0.58), 0.0, true, LAYER_SOLID)
	for ij: int in range(2):
		R30Kit.add_furniture_box(b, _mats, "IronIngotHi_%d" % ij, Vector3(-7.40, 0.55, 1.70 + float(ij) * 0.28), Vector3(0.72, 0.18, 0.18), "curb_stone", 0.8, Color(0.52, 0.58, 0.66), 6.0, true, LAYER_SOLID)

	# Zone 2: Right Armory & Showroom Wing (x in [+0.6, +8.5])
	# Grand East Wall Weapon Rack (x = +8.10, z in [-3.50, +0.70], clear of Right window [2.65, 4.55] & Armor Stands!)
	R30Kit.add_furniture_box(b, _mats, "SmithyWeaponRackE_Base", Vector3(8.10, 0.14, -1.40), Vector3(0.62, 0.28, 4.20), "timber_beam_dark", 2.2, Color.WHITE, 0.0, false)
	R30Kit.add_furniture_box(b, _mats, "SmithyWeaponRackE_PostN", Vector3(8.24, 1.22, -3.35), Vector3(0.18, 1.88, 0.18), "timber_beam_dark", 1.5, Color.WHITE, 0.0, false)
	R30Kit.add_furniture_box(b, _mats, "SmithyWeaponRackE_PostM", Vector3(8.24, 1.22, -1.40), Vector3(0.18, 1.88, 0.18), "timber_beam_dark", 1.5, Color.WHITE, 0.0, false)
	R30Kit.add_furniture_box(b, _mats, "SmithyWeaponRackE_PostS", Vector3(8.24, 1.22, 0.55), Vector3(0.18, 1.88, 0.18), "timber_beam_dark", 1.5, Color.WHITE, 0.0, false)
	R30Kit.add_furniture_box(b, _mats, "SmithyWeaponRackE_Cross", Vector3(8.24, 1.66, -1.40), Vector3(0.14, 0.16, 3.74), "wood_oak_furniture", 2.0, Color.WHITE, 0.0, false)
	R30Kit.add_furniture_box(b, _mats, "SmithyWeaponRackE_Top", Vector3(8.10, 2.24, -1.40), Vector3(0.62, 0.16, 4.24), "timber_beam_dark", 2.2, Color.WHITE, 0.0, false)
	_add_box_col(b, "SmithyWeaponRackE_Col", Vector3(8.10, 1.16, -1.40), Vector3(0.72, 2.34, 4.30), 0.0, LAYER_SOLID)
	for wz: float in [-2.95, -2.25, -1.65, -0.85, -0.20, 0.30]:
		R30Kit.add_furniture_box(b, _mats, "RackSwordBlade_%.2f" % wz, Vector3(7.98, 1.05, wz), Vector3(0.06, 1.18, 0.12), "curb_stone", 0.8, Color(0.92, 0.96, 1.04), 0.0, false)
		R30Kit.add_furniture_box(b, _mats, "RackSwordGuard_%.2f" % wz, Vector3(7.98, 1.48, wz), Vector3(0.11, 0.07, 0.34), "wood_oak_furniture", 0.6, Color(1.22, 1.00, 0.48), 0.0, false)

	# Back-Right Weapon Rack (x = +7.20, z = -6.15, clear of Back-Right window [3.65, 5.35]!)
	R30Kit.add_furniture_box(b, _mats, "SmithyWeaponRackB_Base", Vector3(7.20, 0.14, -6.15), Vector3(1.80, 0.28, 0.60), "timber_beam_dark", 2.2, Color.WHITE, 0.0, false)
	R30Kit.add_furniture_box(b, _mats, "SmithyWeaponRackB_PostL", Vector3(6.40, 1.22, -6.28), Vector3(0.18, 1.88, 0.18), "timber_beam_dark", 1.5, Color.WHITE, 0.0, false)
	R30Kit.add_furniture_box(b, _mats, "SmithyWeaponRackB_PostR", Vector3(8.00, 1.22, -6.28), Vector3(0.18, 1.88, 0.18), "timber_beam_dark", 1.5, Color.WHITE, 0.0, false)
	R30Kit.add_furniture_box(b, _mats, "SmithyWeaponRackB_Top", Vector3(7.20, 2.24, -6.15), Vector3(1.84, 0.16, 0.62), "timber_beam_dark", 2.2, Color.WHITE, 0.0, false)
	_add_box_col(b, "SmithyWeaponRackB_Col", Vector3(7.20, 1.16, -6.15), Vector3(1.90, 2.34, 0.70), 0.0, LAYER_SOLID)
	for wx: float in [6.68, 7.20, 7.72]:
		R30Kit.add_furniture_box(b, _mats, "BackRackHalberd_%.2f" % wx, Vector3(wx, 1.12, -6.02), Vector3(0.10, 1.40, 0.06), "curb_stone", 0.8, Color(0.92, 0.96, 1.04), 0.0, false)

	# 3 Gleaming Armor Display Stands aligned along East solid wall bays (0 back-window occlusion!)
	var armor_pts: Array = [
		["A", Vector3(7.90, 0.0, -4.95), -35.0, Color(0.82, 0.88, 0.95)],
		["B", Vector3(7.90, 0.0, 1.65), -20.0, Color(0.92, 0.88, 0.76)],
		["C", Vector3(7.90, 0.0, 5.75), -45.0, Color(0.82, 0.88, 0.95)],
	]
	for ap_v: Variant in armor_pts:
		var ap: Array = ap_v as Array
		var atag: String = str(ap[0])
		var apos: Vector3 = ap[1] as Vector3
		var ayaw: float = float(ap[2])
		var acol: Color = ap[3] as Color
		R30Kit.add_furniture_box(b, _mats, "ArmorStandPedestal_" + atag, apos + Vector3(0.0, 0.30, 0.0), Vector3(0.84, 0.60, 0.84), "wood_oak_furniture", 1.8, Color.WHITE, ayaw, false)
		R30Kit.add_furniture_box(b, _mats, "ArmorStandPole_" + atag, apos + Vector3(0.0, 1.08, 0.0), Vector3(0.14, 0.96, 0.14), "timber_beam_dark", 1.2, Color.WHITE, ayaw, false)
		R30Kit.add_furniture_box(b, _mats, "ArmorStandTorso_" + atag, apos + Vector3(0.0, 1.16, 0.0), Vector3(0.64, 0.70, 0.36), "curb_stone", 1.2, acol, ayaw, false)
		R30Kit.add_furniture_box(b, _mats, "ArmorStandHelm_" + atag, apos + Vector3(0.0, 1.72, 0.0), Vector3(0.32, 0.34, 0.32), "curb_stone", 1.0, acol * 1.05, ayaw, false)
		_add_box_col(b, "ArmorStand_" + atag + "_Col", apos + Vector3(0.0, 0.95, 0.0), Vector3(0.88, 1.92, 0.88), ayaw, LAYER_SOLID)
		_record_audit(b, "smithy_armor_" + atag.to_lower(), "furniture", apos, Vector3(0.88, 1.92, 0.88), 0.0, int_root)

	# Knight Shields mounted strictly on solid piers of wall_groups["back"|"right"] (100% clear of windows)
	_add_cutaway_wall_shield(b, "back", "SmithyShield_Back1", Vector3(3.12, 2.70, -6.55), 0.86, 1.10, 0.0)
	_add_cutaway_wall_shield(b, "back", "SmithyShield_Back2", Vector3(7.20, 2.85, -6.55), 1.00, 1.18, 0.0)
	_add_cutaway_wall_shield(b, "right", "SmithyShield_Right1", Vector3(8.55, 2.85, -2.50), 1.00, 1.18, -90.0)
	_add_cutaway_wall_shield(b, "right", "SmithyShield_Right2", Vector3(8.55, 2.85, -0.15), 1.00, 1.18, -90.0)

	# Craftsman Workbench + Heavy Oak Sales Counter
	R30Kit.add_table_set(b, _mats, "SmithyCraftBench", Vector3(3.15, 0.0, 0.15), Vector2(2.00, 0.92), 0.0, false, false)
	R30Kit.add_furniture_box(b, _mats, "SmithyGrindStone", Vector3(2.60, 0.96, 0.15), Vector3(0.36, 0.32, 0.20), "curb_stone", 0.8, Color(0.58, 0.60, 0.64), 0.0, false)
	R27Props3D.add_3d_lantern(int_root, _mats, "SmithyBenchLamp", Vector3(3.75, 0.80, 0.15), 0.32, 0.42, 1.55, true)

	R30Kit.add_counter(b, _mats, "SmithySalesCounter", Vector3(4.20, 0.0, 3.20), 3.40, 0.86, 1.02, 90.0, "wood_oak_furniture")
	R30Kit.add_furniture_box(b, _mats, "SmithyCounterSword", Vector3(4.20, 1.06, 2.70), Vector3(0.14, 0.08, 0.76), "curb_stone", 0.6, Color(0.95, 0.98, 1.04), 18.0, false)
	_record_audit(b, "smithy_sales_counter", "furniture", Vector3(4.20, 0.0, 3.20), Vector3(1.00, 1.02, 3.54), 0.0, int_root)

	# Hawk NPC + Weapon Shop Anchor + Armory Guard
	_add_npc(b, "hawk", "hawk", "铁匠霍克", Vector3(5.60, 0.0, 3.20), -90.0, "武器店老板", "weapon_shop", "hawk_forge", "hawk_forge_talk")
	_add_npc(b, "smithy_apprentice", "guard_rain", "军械护卫 卡尔", Vector3(-2.60, 0.0, -2.10), 155.0, "军械护卫", "", "", "", [
		"双座主铁砧配高炉风箱同时开工，刚锻出的制式长戟与胸甲成色都是一等一的！",
	])
	_shop_anchors.append({
		"id": "hawk_forge",
		"name": "霍克风钢锻造工坊",
		"title": "霍克重型锻造厂与兵甲库",
		"service": "weapon_shop",
		"shop_type": "weapon",
		"pos": _wpos(b, Vector3(2.80, 0.0, 3.20)),
		"yaw_deg": _wyaw(b, 90.0),
		"npc_id": "hawk",
		"radius": 3.0,
		"label": "[E] 霍克重型锻造厂 · 武器与防具锻造",
		"prompt": "[E] 霍克重型锻造厂 · 武器与防具锻造",
	})


# ---------------------------------------------------------------------------
# 4. alchemy_atelier — 星露炼金与风铃奇珍馆 (18.0 x 5.6 x 14.0)
# ---------------------------------------------------------------------------
func _build_alchemy_atelier(contract_map: Dictionary) -> void:
	var cfg: Dictionary = _build_cfg(contract_map, "alchemy_atelier", {
		"id": "alchemy_atelier",
		"name_zh": "星露炼金与风铃奇珍馆",
		"center": Vector3(76.0, 9.0, 20.0),
		"face_target_xz": Vector2(0.0, 0.0),
		"width": 18.0,
		"wall_h": 5.6,
		"depth": 14.0,
		"roof_h": 3.0,
		"has_second_floor": false,
		"roof_tex": "roof_slate_blue",
		"wall_tex": "plaster_sage_trim",
		"floor_tex": "wood_planks_oak",
		"plinth_tex": "stone_foundation",
		"door_style": "cottage",
		"door_width": 2.6,
		"door_height": 2.8,
		"door_x": 0.0,
		"sign_kind": "alchemy",
		"has_chimney": true,
		"chimney_local_xz": Vector2(4.40, -5.45),
		"has_dormers": false,
		"cam_dist": 9.4,
		"cam_pitch_deg": -24.0,
		"cam_fov": 46.0,
		"windows": [
			{"wall": "front", "offset": -5.20, "y": 2.00, "w": 1.80, "h": 1.60},
			{"wall": "front", "offset": 5.20, "y": 2.00, "w": 1.80, "h": 1.60},
			{"wall": "back", "offset": -6.35, "y": 2.10, "w": 1.70, "h": 1.55},
			{"wall": "back", "offset": 2.00, "y": 2.10, "w": 1.70, "h": 1.55},
			{"wall": "left", "offset": 1.80, "y": 2.00, "w": 1.80, "h": 1.60},
			{"wall": "right", "offset": 0.00, "y": 2.00, "w": 1.80, "h": 1.60},
		],
	})
	var b: Dictionary = _create_and_register(cfg)
	var int_root: Node3D = b["interior_root"] as Node3D
	var at_chand_r: Node3D = int_root.get_node_or_null("AutoChandelier_4.3") as Node3D
	if at_chand_r != null:
		at_chand_r.position = Vector3(6.00, 5.36, 0.80)

	# Open Timber Arch Columns dividing Left Alchemy Wing & Right Windbell Wing (terminate flush under lintel!)
	for az: float in [-5.80, -2.00, 1.80]:
		R30Kit.add_furniture_box(b, _mats, "AtelierArchCol_%.1f" % az, Vector3(0.0, 1.62, az), Vector3(0.36, 3.24, 0.36), "timber_beam_dark", 2.0, Color.WHITE, 0.0, true, LAYER_SOLID)
	R30Kit.add_furniture_box(b, _mats, "AtelierArchLintel", Vector3(0.0, 3.45, -2.00), Vector3(0.42, 0.42, 7.96), "timber_beam_dark", 3.0, Color.WHITE, 0.0, true, LAYER_SOLID)

	# -----------------------------------------------------------------------
	# Zone 1: Left Starlight Alchemy Wing (x in [-8.5, -0.6])
	# -----------------------------------------------------------------------
	R30Kit.add_rug(b, _mats, "AlchemyIndigoRug", Vector3(-4.50, 0.0, 0.20), Vector2(4.60, 5.40), 0.0, Color(0.22, 0.44, 0.62))

	# Apothecary Potion Bottle Cabinet on solid back-wall pier between BackWin1 [-7.20,-5.50] & ArchCol (0.0)
	_add_bottle_cabinet(b, "AlchemyBottleCabinet", Vector3(-3.15, 0.0, -6.08), 3.00, 3.00, 90.0, "alchemy")

	# Grounded Dried Herb Racks mounted flush on solid wall piers with wall brackets (0 floating parts!)
	_add_wall_hanging_herbs(b, "left", "AlchemyHerbs_L", Vector3(-8.54, 2.15, 0.38), 0.86, 0.72, 90.0)
	_add_wall_hanging_herbs(b, "back", "AlchemyHerbs_BR", Vector3(-0.98, 2.05, -6.54), 0.90, 0.72, 0.0)

	# Distillation Bench + Tall Copper & Glass Distillation Tower + Floating Crystals
	R30Kit.add_counter(b, _mats, "AlchemyDistillBench", Vector3(-4.35, 0.0, -3.55), 3.60, 0.94, 0.94, 0.0, "wood_oak_furniture")
	_record_audit(b, "alchemy_distill_bench", "furniture", Vector3(-4.35, 0.0, -3.55), Vector3(3.74, 0.94, 1.08), 0.0, int_root)

	var brass_col: Color = Color(1.22, 0.98, 0.44)
	var copper_col: Color = Color(1.06, 0.64, 0.40)
	var tow_x: float = -5.60
	var tow_z: float = -3.55
	R30Kit.add_furniture_box(b, _mats, "DistillTower_Base", Vector3(tow_x, 1.18, tow_z), Vector3(0.56, 0.48, 0.56), "wood_oak_furniture", 1.0, copper_col, 0.0, false)
	R30Kit.add_furniture_box(b, _mats, "DistillTower_Col", Vector3(tow_x, 1.88, tow_z), Vector3(0.26, 0.92, 0.26), "wood_oak_furniture", 0.8, brass_col, 0.0, false)
	R30Kit.add_furniture_box(b, _mats, "DistillTower_Bulb", Vector3(tow_x, 2.48, tow_z), Vector3(0.42, 0.34, 0.42), "plaster_sage_trim", 0.8, Color(0.42, 1.05, 0.78), 45.0, false)
	R30Kit.add_furniture_box(b, _mats, "DistillTower_Condenser", Vector3(tow_x + 0.46, 2.15, tow_z), Vector3(0.66, 0.14, 0.14), "wood_oak_furniture", 0.7, brass_col, 0.0, false)
	R30Kit.add_furniture_box(b, _mats, "DistillTower_PipeDrop", Vector3(tow_x + 0.72, 1.56, tow_z), Vector3(0.12, 1.04, 0.12), "wood_oak_furniture", 0.6, copper_col, 0.0, false)
	_add_box_col(b, "DistillTower_ColBox", Vector3(tow_x + 0.20, 1.65, tow_z), Vector3(1.28, 1.48, 0.62), 0.0, LAYER_SOLID)

	var crystal_specs: Array = [
		["CrystalJar_Emerald", Vector3(-4.40, 1.24, -3.50), Color(0.36, 1.08, 0.74), "plaster_sage_trim", 0.0],
		["CrystalJar_Gold", Vector3(-3.75, 1.28, -3.60), Color(1.18, 0.92, 0.34), "plaster_warm_ochre", 1.6],
		["CrystalJar_Teal", Vector3(-3.10, 1.24, -3.48), Color(0.42, 0.95, 1.12), "rug_teal_cream", 3.1],
	]
	for cs_v: Variant in crystal_specs:
		var cs_arr: Array = cs_v as Array
		var cname: String = str(cs_arr[0])
		var cpos: Vector3 = cs_arr[1] as Vector3
		var ccol: Color = cs_arr[2] as Color
		var ctex: String = str(cs_arr[3])
		var cph: float = float(cs_arr[4])
		var c_mi: MeshInstance3D = MeshInstance3D.new()
		c_mi.name = cname
		c_mi.mesh = _mats._build_uv_box_mesh(
			Vector3(0.20, 0.30, 0.20), 0.6, 0.6,
			_mats.get_world_mat(ctex, Vector2.ONE, ccol, false, false, 1.45, ccol)
		)
		c_mi.position = cpos
		c_mi.rotation_degrees = Vector3(0.0, cph * 30.0, 0.0)
		c_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		int_root.add_child(c_mi)
		_mats.mark_no_batch(c_mi)
		_floating_crystals.append({"node": c_mi, "base_y": cpos.y, "phase": cph})

	_add_pulse_light(b, "AlchemyEmeraldGlow", Vector3(-4.50, 1.85, -3.20), Color("#4BF0B4"), 1.95, 10.5, 0.12, 3.2)
	_add_pulse_light(b, "AlchemyGoldGlow", Vector3(-3.20, 1.80, -3.20), Color("#FFD274"), 1.65, 9.5, 0.10, 4.1)

	# Apothecary Shelves & Herbal Wood Crates (ZERO fruit crates!)
	R30Kit.add_bookshelf(b, _mats, "AlchemyShelf_L1", Vector3(-8.20, 0.0, -4.10), 2.20, 2.60, 90.0)
	R30Kit.add_bookshelf(b, _mats, "AlchemyShelf_L2", Vector3(-8.20, 0.0, -1.20), 2.10, 2.60, 90.0)
	R30Kit.add_crate_stack(b, _mats, "AlchemyHerbCrates", Vector3(-7.20, 0.0, 4.40), 14.0, "wood_oak_furniture", Color(0.84, 0.92, 0.80))

	# Mortar & Herbalist Counter
	R30Kit.add_counter(b, _mats, "AlchemyHerbalistCounter", Vector3(-2.30, 0.0, 2.40), 2.80, 0.82, 0.98, 90.0, "wood_oak_furniture")
	R30Kit.add_furniture_box(b, _mats, "AlchemyMortarBowl", Vector3(-2.30, 1.06, 1.90), Vector3(0.28, 0.16, 0.28), "curb_stone", 0.6, Color(0.88, 0.88, 0.86), 0.0, false)
	R30Kit.add_furniture_box(b, _mats, "AlchemyPestle", Vector3(-2.26, 1.18, 1.94), Vector3(0.07, 0.20, 0.07), "wood_oak_furniture", 0.5, Color.WHITE, 24.0, false)
	_record_audit(b, "alchemy_counter", "furniture", Vector3(-2.30, 0.0, 2.40), Vector3(0.96, 0.98, 2.94), 0.0, int_root)

	# -----------------------------------------------------------------------
	# Zone 2: Right Windbell Curio Wing (x in [+0.6, +8.5])
	# -----------------------------------------------------------------------
	R30Kit.add_rug(b, _mats, "AtelierCurioRug", Vector3(4.50, 0.0, 0.40), Vector2(4.60, 5.20), 0.0, Color(0.86, 0.44, 0.24))

	# Two Grounded Timber Windbell Pergola Frames along Z in East Wing (100% clear of GlassKiln flue & back windows!)
	var chime_colors: Array[Color] = [
		Color(1.18, 0.92, 0.40),
		Color(0.54, 1.08, 0.92),
		Color(1.06, 0.62, 0.72),
		Color(0.72, 0.94, 1.18),
		Color(1.22, 0.84, 0.36),
	]
	var pergola_specs: Array = [
		["N", -5.00, -2.00, 0.72],
		["S", 1.00, 3.80, 0.72],
	]
	var bell_idx: int = 0
	for ps_v: Variant in pergola_specs:
		var ps: Array = ps_v as Array
		var ptag: String = str(ps[0])
		var z0: float = float(ps[1])
		var z1: float = float(ps[2])
		var chord: float = float(ps[3])
		var zc: float = (z0 + z1) * 0.5
		var span: float = z1 - z0
		R30Kit.add_furniture_box(b, _mats, "AtelierPergolaPost_%s_N" % ptag, Vector3(6.80, 1.355, z0), Vector3(0.14, 2.71, 0.14), "timber_beam_dark", 1.6, Color.WHITE, 0.0, true, LAYER_SOLID)
		R30Kit.add_furniture_box(b, _mats, "AtelierPergolaPost_%s_S" % ptag, Vector3(6.80, 1.355, z1), Vector3(0.14, 2.71, 0.14), "timber_beam_dark", 1.6, Color.WHITE, 0.0, true, LAYER_SOLID)
		R30Kit.add_furniture_box(b, _mats, "AtelierPergolaRafter_%s" % ptag, Vector3(6.80, 2.78, zc), Vector3(0.20, 0.14, span + 0.28), "timber_beam_dark", 2.6, Color.WHITE, 0.0, false)
		R30Kit.add_furniture_box(b, _mats, "AtelierBrassRod_%s" % ptag, Vector3(6.80, 2.53, zc), Vector3(0.05, 0.05, span - 0.16), "wood_oak_furniture", 1.2, brass_col, 0.0, false)
		for sz: float in [z0 + 0.26, z1 - 0.26]:
			R30Kit.add_furniture_box(b, _mats, "AtelierRodStrut_%s_%.2f" % [ptag, sz], Vector3(6.80, 2.6325, sz), Vector3(0.06, 0.155, 0.06), "wood_oak_furniture", 0.6, brass_col, 0.0, false)
		for bi: int in range(5):
			var bz: float = lerpf(z0 + 0.48, z1 - 0.48, float(bi) / 4.0)
			_add_swaying_windbell(b, "AtelierSwayBell_%d" % bell_idx, Vector3(6.80, 2.505, bz), chord, float(bell_idx) * 0.85, chime_colors[bell_idx % chime_colors.size()])
			bell_idx += 1

	# Glowing Glass-Blowing Annealing Kiln & Bell-Tuning Bench
	var kiln_pos: Vector3 = Vector3(4.40, 0.0, -5.45)
	R30Kit.add_furniture_box(b, _mats, "GlassKiln_Base", kiln_pos + Vector3(0.0, 0.46, 0.0), Vector3(1.30, 0.92, 1.08), "hearth_brick_stone", 2.4, Color.WHITE, 0.0, true, LAYER_SOLID)
	R30Kit.add_furniture_box(b, _mats, "GlassKiln_Dome", kiln_pos + Vector3(0.0, 1.32, 0.0), Vector3(1.08, 0.80, 0.90), "hearth_brick_stone", 2.2, Color.WHITE, 0.0, true, LAYER_SOLID)
	R30Kit.add_furniture_box(b, _mats, "GlassKiln_Flue", kiln_pos + Vector3(0.0, 3.64, 0.0), Vector3(0.56, 3.84, 0.56), "hearth_brick_stone", 2.4, Color.WHITE, 0.0, true, LAYER_SOLID)
	R30Kit.add_furniture_box(b, _mats, "GlassKiln_EmberCore", kiln_pos + Vector3(0.0, 1.18, 0.48), Vector3(0.54, 0.42, 0.10), "plaster_warm_ochre", 1.0, Color(1.25, 0.58, 0.18), 0.0, true, LAYER_SOLID)
	_add_pulse_light(b, "GlassKilnOmni", kiln_pos + Vector3(0.0, 1.30, 0.90), Color("#FF9442"), 2.45, 9.5, 0.08, 5.2)
	_record_audit(b, "atelier_glass_kiln", "furniture", kiln_pos, Vector3(1.30, 2.80, 1.08), 0.0, int_root)

	R30Kit.add_counter(b, _mats, "AtelierTuningBench", Vector3(6.80, 0.0, -3.50), 2.50, 0.84, 0.90, 90.0, "wood_oak_furniture")
	for ti: int in range(2):
		var tz: float = -4.10 + float(ti) * 1.20
		R30Kit.add_furniture_box(b, _mats, "TuningPostL_%d" % ti, Vector3(6.80, 1.18, tz - 0.34), Vector3(0.07, 0.56, 0.07), "timber_beam_dark", 1.0, Color.WHITE, 0.0, false)
		R30Kit.add_furniture_box(b, _mats, "TuningPostR_%d" % ti, Vector3(6.80, 1.18, tz + 0.34), Vector3(0.07, 0.56, 0.07), "timber_beam_dark", 1.0, Color.WHITE, 0.0, false)
		R30Kit.add_furniture_box(b, _mats, "TuningBar_%d" % ti, Vector3(6.80, 1.50, tz), Vector3(0.08, 0.08, 0.80), "wood_oak_furniture", 1.0, brass_col, 0.0, true, LAYER_SOLID)
		for bi: int in range(3):
			R30Kit.add_furniture_box(b, _mats, "BenchChime_%d_%d" % [ti, bi], Vector3(6.80, 1.30, tz - 0.20 + float(bi) * 0.20), Vector3(0.11, 0.22, 0.11), "wood_oak_furniture", 0.6, brass_col, 0.0, false)

	R30Kit.add_bookshelf(b, _mats, "AtelierShelf_BR", Vector3(7.00, 0.0, -6.00), 1.80, 2.40, 0.0)

	# Woven Tapestries strictly mounted on wall_groups["right"] clear of Right window [-0.90, +0.90]!
	_add_wall_tapestry(b, "right", "AtelierTapestry_R_N", Vector3(8.54, 2.05, -2.60), 1.35, 1.95, -90.0, "tapestry_windbell", Color(1.04, 0.98, 0.94))
	_add_wall_tapestry(b, "right", "AtelierTapestry_R_S", Vector3(8.54, 2.05, 2.60), 1.35, 1.95, -90.0, "tapestry_windbell", Color(0.96, 1.02, 1.06))

	# Curio & Windbell Sales Counters
	R30Kit.add_counter(b, _mats, "AtelierCurioSalesCounter", Vector3(2.40, 0.0, 2.40), 2.80, 0.82, 0.96, -90.0, "wood_oak_furniture")
	R30Kit.add_counter(b, _mats, "AtelierShowCounter_E", Vector3(6.80, 0.0, 2.40), 2.30, 0.78, 0.88, 90.0, "wood_oak_furniture")
	for ci: int in range(3):
		var cz: float = 1.65 + float(ci) * 0.75
		R30Kit.add_furniture_box(b, _mats, "SalesBellCurio_%d" % ci, Vector3(2.40, 1.11, cz), Vector3(0.22, 0.30, 0.22), "wood_oak_furniture", 0.7, chime_colors[ci], 15.0 * float(ci), false)
		R30Kit.add_furniture_box(b, _mats, "EastCharmBox_%d" % ci, Vector3(6.80, 1.00, cz), Vector3(0.28, 0.24, 0.28), "tapestry_windbell", 0.8, chime_colors[ci + 2], -12.0 * float(ci), false)
	R27Props3D.add_3d_lantern(int_root, _mats, "AtelierCounterLamp", Vector3(2.40, 0.96, 3.45), 0.32, 0.42, 1.45, true)
	_record_audit(b, "atelier_sales_counter", "furniture", Vector3(2.40, 0.0, 2.40), Vector3(0.96, 0.96, 2.94), 0.0, int_root)

	# Potted Botanical Plants
	_add_potted_plant(b, "AlchemyPlant_SW", Vector3(-7.60, 0.0, 5.60), 0.82, 15.0)
	_add_potted_plant(b, "AtelierPlant_SE", Vector3(7.60, 0.0, 5.60), 0.82, -25.0)
	_add_potted_plant(b, "AtelierPlant_NE", Vector3(7.60, 0.0, -0.40), 0.80, -55.0)

	# NPCs & Dual Item Shop Anchors (Celine Alchemy + Luna Windbell Curios)
	_add_npc(b, "alchemy_master", "merchant", "星露药师 赛琳", Vector3(-3.40, 0.0, 2.40), 90.0, "道具店老板", "item_shop", "item_alchemy", "alchemy_talk", [
		"翡翠以太露与星辉愈疗草刚通过左翼蒸馏高塔提纯好啦，空气里飘着清凉的草药香吧？",
		"在去上环广场与北门迎战魔物之前，别忘了备足回复药水与魔力以太哦！",
	])
	_add_npc(b, "bell_artisan", "villager_f", "风铃匠 露娜", Vector3(3.55, 0.0, 2.40), -90.0, "风铃奇珍馆匠师", "item_shop", "windbell_craft_shop", "craft_talk", [
		"欢迎来到星露炼金与风铃奇珍馆！右翼梁上挂着的十串黄铜风铃都是玻璃窑现吹现校音的。",
		"带上风铃护符与旅途补给吧，清脆的风铃声会护佑你们的冒险一路顺风！",
	])

	_shop_anchors.append({
		"id": "item_alchemy",
		"name": "星露炼金药草铺",
		"title": "星露炼金药草铺 · 药草以太与调和",
		"service": "item_shop",
		"shop_type": "item",
		"pos": _wpos(b, Vector3(-1.15, 0.0, 2.40)),
		"yaw_deg": _wyaw(b, -90.0),
		"npc_id": "alchemy_master",
		"radius": 2.8,
		"label": "[E] 星露炼金铺 · 药草以太与调和",
		"prompt": "[E] 星露炼金铺 · 药草以太与调和",
	})
	_shop_anchors.append({
		"id": "windbell_craft_shop",
		"name": "风铃奇珍工坊",
		"title": "风铃奇珍馆 · 护符与手工艺品",
		"service": "item_shop",
		"shop_type": "item",
		"pos": _wpos(b, Vector3(1.25, 0.0, 2.40)),
		"yaw_deg": _wyaw(b, 90.0),
		"npc_id": "bell_artisan",
		"radius": 2.8,
		"label": "[E] 风铃奇珍馆 · 护符与手工艺品",
		"prompt": "[E] 风铃奇珍馆 · 护符与手工艺品",
	})
