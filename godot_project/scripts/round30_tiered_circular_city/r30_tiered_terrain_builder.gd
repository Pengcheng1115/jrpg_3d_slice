extends Node
class_name R30TieredTerrainBuilder

## Round 30 Concentric 4-Tier Mountain Capital Terrain, Waterways, Landmarks & Groves.
## Total vertical relief: 24.0m (Tier 0 Harbor 0.0m -> Tier 1 Mid Ring +9.0m
##   -> Tier 2 Upper Plaza Ring +18.0m -> Tier 3 Summit Crown +24.0m).
## - 9 multi-directional staircases (3 Crown + 4 2-flight MidToUpper + 2 2-flight Harbor)
## - 4-tier cascading emerald waterfall along angle +138 deg with 2 arched stone bridges
## - Tier 3 (+24m): Crown slabs, curved 6m cliff & buttresses, Colossal Windmill (>= 5.6m blade clearance)
## - Tier 2 (+18m): Central Windbell Fountain Plaza (Morris, 6 pigeons), Guild & Manor bastion lobes,
##   9m carved stone cliff, arched buttresses, cornices & cliff_vine_drape
## - Tier 1 (+9m): 360-deg Commercial Arcade Ring, East Open Training Arena & Flower Bazaar,
##   North Twin-Tower Gatehouse (TRUE 3D doors), Crenellated Curtain Wall + 6 Bastion Watchtowers,
##   9m Harbor Cliff Wall + 2 Sea-Fort Towers
## - Tier 0 (0m): Half-moon Harbor Quay (+32..+148 deg), 14-paddle Waterwheel Mill & Maritime Fish Market (Owen),
##   SW Lighthouse (TRUE 3D door), 3 Cargo Piers, 2 Sailboats + 1 Grand 3-Masted Galleon, Emerald Bay
## - Zero flat tiled door textures anywhere; strictly disjoint sectors (>= 0.04m / >= 0.08 deg); COL2 = 0 & ZF2 = 0.

const R27Props3D := preload("res://scripts/round27_nextgen/r27_prop_3d_library.gd")
const R28Trees := preload("res://scripts/round28_expanded_city/r28_tree_3d_library.gd")
const R30Kit := preload("res://scripts/round30_tiered_circular_city/r30_building_kit.gd")

const HARBOR_Y: float = 0.0
const WATER_Y: float = -0.7
const SEABED_Y: float = -3.8
const MID_Y: float = 9.0
const UPPER_Y: float = 18.0
const CROWN_Y: float = 24.0

const CROWN_R: float = 29.0
const UPPER_R0: float = 29.0
const UPPER_R1: float = 60.0
const MID_R0: float = 60.0
const MID_R1: float = 92.0
const HARBOR_R0: float = 92.0
const HARBOR_R1: float = 112.0

const WATERFALL_ANG: float = 138.0
const GUILD_LOBE_A0: float = 6.0
const GUILD_LOBE_A1: float = 27.0
const GUILD_LOBE_R: float = 64.10
const MANOR_LOBE_A0: float = 156.0
const MANOR_LOBE_A1: float = 178.0
const MANOR_LOBE_R: float = 62.90

const LAYER_WALKABLE: int = 1
const LAYER_SOLID: int = 2
const LAYER_GUARDRAIL: int = 32
const LAYER_CAMERA_WALL: int = 128

const WINDMILL_POS: Vector3 = Vector3(18.5, 24.0, -14.0)
const WINDMILL_YAW_DEG: float = -37.6
const WINDMILL_HUB_LOCAL: Vector3 = Vector3(0.0, 21.0, 3.65)
const WINDMILL_SAIL_RADIUS: float = 11.8
const WINDMILL_MAX_TIP_R: float = 12.0

const LIGHTHOUSE_POS: Vector3 = Vector3(-54.0, 0.0, 86.0)
const LIGHTHOUSE_YAW_DEG: float = 82.0
const WATERWHEEL_MARKET_POS: Vector3 = Vector3(50.0, 0.0, 88.0)
const ARENA_POS: Vector3 = Vector3(73.0, 9.0, -26.0)
const NORTH_GATE_POS: Vector3 = Vector3(0.0, 9.0, -89.5)
const FOUNTAIN_POS: Vector3 = Vector3(0.0, 18.0, 50.5)
const WATERFALL_SPRING_POS: Vector3 = Vector3(-18.5, 24.0, 16.5)
const WATERFALL_PLUNGE_POS: Vector3 = Vector3(-74.0, -0.7, 66.5)

var _mats: R30Materials = null
var _contract: Dictionary = {}
var _root: Node3D = null
var _r29_foliage_sh: Shader = null
var _foliage_mat_cache: Dictionary = {}
var _mist_tex_cache: Texture2D = null

var _anim_t: float = 0.0
var _water_mats: Array[ShaderMaterial] = []
var _windmill_rotor: Node3D = null
var _waterwheel_rotor: Node3D = null
var _lighthouse_beacon_piv: Node3D = null
var _windbell_pivots: Array[Dictionary] = []
var _sailboats: Array[Dictionary] = []
var _lantern_lights: Array[Dictionary] = []

var _npc_anchors: Array[Dictionary] = []
var _shop_anchors: Array[Dictionary] = []
var _interact_anchors: Array[Dictionary] = []
var _pigeon_anchors: Array[Vector3] = []
var _audit_items: Array[Dictionary] = []

var _building_boxes: Array[Dictionary] = []
var _lamp_positions: Array[Vector3] = []
var _stair_zones: Array[Dictionary] = []
var _reserved_points: Array[Vector3] = []
var _placed_tree_positions: Array[Vector3] = []


func build(world_root: Node3D, mats: R30Materials, contract: Dictionary) -> void:
	_mats = mats
	_contract = contract
	_clear_state()

	_root = Node3D.new()
	_root.name = "R30TieredTerrain"
	world_root.add_child(_root)
	_r29_foliage_sh = ResourceLoader.load("res://shaders/round29_circular_city/r29_foliage_3d.gdshader") as Shader

	_extract_contract_constraints()
	_build_tier3_summit_crown()
	_build_tier2_upper_ring()
	_build_tier1_mid_ring()
	_build_tier0_harbor_and_skirts()
	_build_cascading_waterfall()
	_build_ring_streetlamps()
	_build_tree_groves_and_shrubs()
	_register_npcs_and_interactions()


func _clear_state() -> void:
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null
	_anim_t = 0.0
	_water_mats.clear()
	_foliage_mat_cache.clear()
	_windmill_rotor = null
	_waterwheel_rotor = null
	_lighthouse_beacon_piv = null
	_windbell_pivots.clear()
	_sailboats.clear()
	_lantern_lights.clear()
	_npc_anchors.clear()
	_shop_anchors.clear()
	_interact_anchors.clear()
	_pigeon_anchors.clear()
	_audit_items.clear()
	_building_boxes.clear()
	_lamp_positions.clear()
	_stair_zones.clear()
	_reserved_points.clear()
	_placed_tree_positions.clear()


func get_npc_anchors() -> Array[Dictionary]:
	return _npc_anchors.duplicate(true)


func get_shop_anchors() -> Array[Dictionary]:
	return _shop_anchors.duplicate(true)


func get_interact_anchors() -> Array[Dictionary]:
	return _interact_anchors.duplicate(true)


func get_audit_items() -> Array[Dictionary]:
	return _audit_items.duplicate(true)


func get_pigeon_anchors() -> Array[Vector3]:
	return _pigeon_anchors.duplicate()


func get_windmill_blade_clearance_m() -> float:
	return (WINDMILL_POS.y + WINDMILL_HUB_LOCAL.y - WINDMILL_MAX_TIP_R) - CROWN_Y


func step_animations(dt: float) -> void:
	var step_dt: float = clampf(dt, 0.0, 0.1)
	_anim_t += step_dt

	for wm in _water_mats:
		if wm != null:
			wm.set_shader_parameter("u_anim_time", _anim_t)

	if _windmill_rotor != null and is_instance_valid(_windmill_rotor):
		_windmill_rotor.rotate_z(deg_to_rad(-16.0) * step_dt)

	if _waterwheel_rotor != null and is_instance_valid(_waterwheel_rotor):
		_waterwheel_rotor.rotate_x(deg_to_rad(-28.0) * step_dt)

	if _lighthouse_beacon_piv != null and is_instance_valid(_lighthouse_beacon_piv):
		_lighthouse_beacon_piv.rotate_y(deg_to_rad(42.0) * step_dt)

	for wb in _windbell_pivots:
		var node: Node3D = wb["node"] as Node3D
		if node != null and is_instance_valid(node):
			var ph: float = float(wb["phase"])
			node.rotation.z = sin(_anim_t * 2.4 + ph) * 0.10
			node.rotation.x = cos(_anim_t * 1.8 + ph * 1.2) * 0.05

	for bd in _sailboats:
		var bnode: Node3D = bd["node"] as Node3D
		if bnode != null and is_instance_valid(bnode):
			var bp: Vector3 = bd["base_pos"] as Vector3
			var byaw: float = float(bd["base_yaw"])
			var ph: float = float(bd["phase"])
			bnode.position = bp + Vector3(0.0, sin(_anim_t * 1.35 + ph) * 0.06, 0.0)
			bnode.rotation_degrees = Vector3(
				sin(_anim_t * 1.10 + ph) * 1.1,
				byaw,
				cos(_anim_t * 1.30 + ph * 1.2) * 1.4
			)

	for ll in _lantern_lights:
		var ol: OmniLight3D = ll["light"] as OmniLight3D
		if ol != null and is_instance_valid(ol):
			var base_e: float = float(ll["base_energy"])
			var ph: float = float(ll["phase"])
			ol.light_energy = base_e * (0.94 + 0.06 * sin(_anim_t * 4.3 + ph))


# ---------------------------------------------------------------------------
# Helpers & Constraints
# ---------------------------------------------------------------------------
func _make_group(gname: String) -> Node3D:
	var n: Node3D = Node3D.new()
	n.name = gname
	_root.add_child(n)
	return n


func _node_world_xf(node: Node3D) -> Transform3D:
	if node == null:
		return Transform3D.IDENTITY
	if node.is_inside_tree():
		return node.global_transform
	var xf: Transform3D = Transform3D.IDENTITY
	var cur: Node = node
	while cur != null:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		if cur == _root:
			break
		cur = cur.get_parent()
	return xf


func _record_audit(id_str: String, cat: String, pos: Vector3, size: Vector3, floor_y: float, node: Node3D = null) -> void:
	_audit_items.append({
		"id": id_str,
		"category": cat,
		"pos": pos,
		"size": size,
		"floor_y": floor_y,
		"yaw": node.rotation_degrees.y if node != null else 0.0,
		"node": node,
	})


func _polar_xz(r: float, ang_deg: float) -> Vector2:
	var ar: float = deg_to_rad(ang_deg)
	return Vector2(cos(ar) * r, sin(ar) * r)


func _polar_v3(r: float, ang_deg: float, y: float) -> Vector3:
	var p: Vector2 = _polar_xz(r, ang_deg)
	return Vector3(p.x, y, p.y)


func _rename_child_meshes_prefix(node: Node, prefix: String) -> void:
	if node == null:
		return
	for ch in node.get_children():
		if ch is MeshInstance3D:
			var mi: MeshInstance3D = ch as MeshInstance3D
			if not mi.name.begins_with(prefix):
				mi.name = prefix + mi.name
		_rename_child_meshes_prefix(ch, prefix)


func _extract_contract_constraints() -> void:
	var bldgs_v: Variant = _contract.get("buildings", [])
	if bldgs_v is Array:
		for bv in (bldgs_v as Array):
			if not (bv is Dictionary):
				continue
			var bd: Dictionary = bv as Dictionary
			var ca: Array = bd.get("center", [0.0, 0.0, 0.0]) as Array
			var sa: Array = bd.get("size", [10.0, 4.5, 8.0]) as Array
			var yaw_deg: float = float(bd.get("yaw_deg", 0.0))
			if bd.has("face_target_xz"):
				var fta: Array = bd["face_target_xz"] as Array
				if fta.size() >= 2:
					yaw_deg = rad_to_deg(atan2(float(fta[0]) - float(ca[0]), float(fta[1]) - float(ca[2])))
			_building_boxes.append({
				"id": str(bd.get("id", "")),
				"cx": float(ca[0]),
				"cz": float(ca[2]),
				"hw": float(sa[0]) * 0.5,
				"hd": float(sa[2]) * 0.5,
				"yaw_rad": deg_to_rad(yaw_deg),
			})

	var tps_v: Variant = _contract.get("teleport_spots", {})
	if tps_v is Dictionary:
		for tk in (tps_v as Dictionary).keys():
			var td: Variant = (tps_v as Dictionary)[tk]
			if td is Dictionary and (td as Dictionary).has("pos"):
				var pa: Array = (td as Dictionary)["pos"] as Array
				if pa.size() >= 3:
					_reserved_points.append(Vector3(float(pa[0]), float(pa[1]), float(pa[2])))

	_reserved_points.append(Vector3(0.0, UPPER_Y, 43.5))
	_reserved_points.append(FOUNTAIN_POS)
	_reserved_points.append(WINDMILL_POS)
	_reserved_points.append(Vector3(13.0, CROWN_Y, -18.0))
	_reserved_points.append(Vector3(-4.0, MID_Y, -84.0))
	_reserved_points.append(NORTH_GATE_POS)
	_reserved_points.append(ARENA_POS)
	_reserved_points.append(Vector3(70.0, MID_Y + 0.18, -26.0))
	_reserved_points.append(WATERWHEEL_MARKET_POS)
	_reserved_points.append(Vector3(48.0, HARBOR_Y, 88.0))
	_reserved_points.append(LIGHTHOUSE_POS)
	_reserved_points.append(Vector3(-6.5, HARBOR_Y, 105.0))
	_reserved_points.append(WATERFALL_SPRING_POS)

	# Register all 9 stair corridors so trees never intrude within >= 5.8m
	for cs in [[90.0, 3.4], [-162.0, 2.5], [-18.0, 2.5]]:
		var csa: Array = cs as Array
		var ang_d: float = float(csa[0])
		_stair_zones.append({
			"p0": _polar_v3(40.80, ang_d, UPPER_Y),
			"p1": _polar_v3(28.42, ang_d, CROWN_Y),
			"half_w": float(csa[1]),
		})
	for ms in [[56.0, 3.0], [114.0, 3.0], [-48.0, 2.7], [-132.0, 2.7]]:
		var msa: Array = ms as Array
		var ang_d: float = float(msa[0])
		_stair_zones.append({
			"p0": _polar_v3(76.0, ang_d, MID_Y),
			"p1": _polar_v3(59.16, ang_d, UPPER_Y),
			"half_w": float(msa[1]),
		})
	_stair_zones.append({
		"p0": _polar_v3(101.5, 96.0, HARBOR_Y),
		"p1": _polar_v3(85.5, 96.0, MID_Y),
		"half_w": 3.0,
	})
	_stair_zones.append({
		"p0": _polar_v3(104.0, 44.0, HARBOR_Y),
		"p1": _polar_v3(88.0, 44.0, MID_Y),
		"half_w": 2.8,
	})


func _dist_to_segment_xz(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var len_sq: float = ab.length_squared()
	if len_sq < 0.0001:
		return p.distance_to(a)
	var t: float = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _is_point_in_waterfall_corridor(p2: Vector2, min_perp_m: float) -> bool:
	var wf_dir: Vector2 = _polar_xz(1.0, WATERFALL_ANG)
	var along: float = p2.dot(wf_dir)
	if along < 20.0 or along > 118.0:
		return false
	var perp: float = absf(p2.x * wf_dir.y - p2.y * wf_dir.x)
	return perp < min_perp_m


func _can_place_tree(pos: Vector3, min_bldg_margin: float = 4.2, min_lamp_dist: float = 3.8, min_stair_dist: float = 5.6) -> bool:
	var p2: Vector2 = Vector2(pos.x, pos.z)
	for bb in _building_boxes:
		var dx: float = pos.x - float(bb["cx"])
		var dz: float = pos.z - float(bb["cz"])
		var yr: float = float(bb["yaw_rad"])
		var lx: float = dx * cos(yr) - dz * sin(yr)
		var lz: float = dx * sin(yr) + dz * cos(yr)
		var ex: float = maxf(0.0, absf(lx) - float(bb["hw"]))
		var ez: float = maxf(0.0, absf(lz) - float(bb["hd"]))
		if sqrt(ex * ex + ez * ez) < min_bldg_margin:
			return false

	for lp in _lamp_positions:
		if Vector2(lp.x, lp.z).distance_to(p2) < min_lamp_dist:
			return false

	for sz in _stair_zones:
		var s0: Vector3 = sz["p0"] as Vector3
		var s1: Vector3 = sz["p1"] as Vector3
		var d_seg: float = _dist_to_segment_xz(p2, Vector2(s0.x, s0.z), Vector2(s1.x, s1.z))
		if d_seg < (min_stair_dist + float(sz["half_w"])):
			return false

	if _is_point_in_waterfall_corridor(p2, 6.2):
		return false

	var r: float = p2.length()
	var ang: float = rad_to_deg(atan2(pos.z, pos.x))
	var ang_pos: float = fposmod(ang, 360.0)

	# Keep main ring boulevards clear
	if absf(pos.y - UPPER_Y) < 0.5:
		if r < 30.8 or r > 57.6 or (r > 39.8 and r < 50.2):
			return false
		if ang_pos > 0.0 and ang_pos < 35.0:
			return false
		if ang_pos > 149.0 and ang_pos < 184.0:
			return false
	elif absf(pos.y - MID_Y) < 0.5:
		if r < 61.5 or r > 89.2 or (r > 64.5 and r < 70.4):
			return false
		if ang_pos >= 40.0 and ang_pos <= 48.0:
			return false
		if ang_pos >= 91.5 and ang_pos <= 100.5:
			return false
	elif absf(pos.y - CROWN_Y) < 0.5:
		if r > 27.2 or (r < 22.0 and pos.z > -16.5):
			return false
	elif pos.y < -0.05:
		return false
	else:
		# Harbor Quay (0.0m)
		if r < 93.8 or r > 109.5:
			return false
		if ang_pos < 34.0 or ang_pos > 146.0:
			return false

	for rp in _reserved_points:
		if Vector2(rp.x, rp.z).distance_to(p2) < 4.2:
			return false

	if p2.distance_to(Vector2(ARENA_POS.x, ARENA_POS.z)) < 11.2:
		return false
	if p2.distance_to(Vector2(ARENA_POS.x + 2.5, ARENA_POS.z - 12.5)) < 7.0:
		return false
	if p2.distance_to(Vector2(WINDMILL_POS.x, WINDMILL_POS.z)) < 7.2:
		return false
	if p2.distance_to(Vector2(LIGHTHOUSE_POS.x, LIGHTHOUSE_POS.z)) < 6.5:
		return false
	if p2.distance_to(Vector2(WATERWHEEL_MARKET_POS.x, WATERWHEEL_MARKET_POS.z)) < 8.5:
		return false
	if p2.distance_to(Vector2(NORTH_GATE_POS.x, NORTH_GATE_POS.z)) < 10.5:
		return false
	if p2.distance_to(Vector2(FOUNTAIN_POS.x, FOUNTAIN_POS.z)) < 9.5:
		return false

	for tp in _placed_tree_positions:
		if Vector2(tp.x, tp.z).distance_to(p2) < 3.8:
			return false

	return true


# ---------------------------------------------------------------------------
# Shared Architectural & Prop Primitives
# ---------------------------------------------------------------------------
func _add_streetlamp(parent: Node3D, l_name: String, base_pos: Vector3, yaw_deg: float = 0.0, add_light: bool = true, energy: float = 1.25, range_m: float = 10.5, phase: float = 0.0) -> void:
	_lamp_positions.append(base_pos)
	var g: Node3D = Node3D.new()
	g.name = l_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)

	_mats.add_solid_prop_box(g, "Plinth", Vector3(0.0, 0.28, 0.0), Vector3(0.46, 0.54, 0.46), Vector3.ZERO, "stone_foundation", 2.0, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "Post", Vector3(0.0, 0.48, 0.0), 0.11, 2.58, "timber_beam_dark", 8, 2.0, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "Arm", Vector3(0.0, 3.00, 0.16), Vector3(0.14, 0.14, 0.52), Vector3.ZERO, "timber_beam_dark", 1.5, Color.WHITE, LAYER_SOLID, true)
	var c0: int = g.get_child_count()
	R27Props3D.add_3d_lantern(g, _mats, "Lantern3D", Vector3(0.0, 2.40, 0.34), 0.46, 0.56, 1.45, true)
	for ci in range(c0, g.get_child_count()):
		_rename_child_meshes_prefix(g.get_child(ci), "Lantern_")

	if add_light:
		var ol: OmniLight3D = OmniLight3D.new()
		ol.name = "LampLight"
		ol.position = Vector3(0.0, 2.68, 0.34)
		ol.light_color = Color("#FFD288")
		ol.light_energy = energy
		ol.omni_range = range_m
		ol.omni_attenuation = 1.25
		ol.shadow_enabled = false
		g.add_child(ol)
		_lantern_lights.append({"light": ol, "base_energy": energy, "phase": phase})
	var lamp_wpos: Vector3 = _node_world_xf(g).origin
	_record_audit(l_name, "prop", lamp_wpos, Vector3(0.46, 3.1, 0.46), lamp_wpos.y, g)


func _add_hanging_windbell(parent: Node3D, b_name: String, pivot_pos: Vector3, phase: float, scale_f: float = 1.0) -> void:
	var pivot: Node3D = Node3D.new()
	pivot.name = b_name
	pivot.position = pivot_pos
	pivot.scale = Vector3.ONE * scale_f
	parent.add_child(pivot)
	_mats.mark_no_batch(pivot)

	var cord: MeshInstance3D = MeshInstance3D.new()
	cord.name = "BellCord"
	cord.mesh = _mats.make_box_mesh(Vector3(0.04, 0.26, 0.04), "timber_beam_dark", 1.0, Color.WHITE)
	cord.position = Vector3(0.0, -0.13, 0.0)
	pivot.add_child(cord)

	var body: MeshInstance3D = MeshInstance3D.new()
	body.name = "BellBronze"
	body.mesh = _mats.make_box_mesh(Vector3(0.18, 0.22, 0.18), "wood_oak_furniture", 0.6, Color(1.30, 1.04, 0.50))
	body.position = Vector3(0.0, -0.37, 0.0)
	pivot.add_child(body)

	var tag: MeshInstance3D = MeshInstance3D.new()
	tag.name = "BellTag"
	tag.mesh = _mats.make_box_mesh(Vector3(0.09, 0.24, 0.03), "awning_red_cream", 0.8, Color.WHITE)
	tag.position = Vector3(0.0, -0.60, 0.0)
	pivot.add_child(tag)

	_windbell_pivots.append({"node": pivot, "phase": phase})


func _add_flower_planter(parent: Node3D, pname: String, base_pos: Vector3, size_xz: Vector2, yaw_deg: float = 0.0) -> void:
	var g: Node3D = Node3D.new()
	g.name = pname
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)

	var w: float = size_xz.x
	var d: float = size_xz.y
	_mats.add_solid_prop_box(g, "PlanterBox", Vector3(0.0, 0.21, 0.0), Vector3(w, 0.54, d), Vector3.ZERO, "stone_foundation", 2.0, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "PlanterRim", Vector3(0.0, 0.52, 0.0), Vector3(w + 0.14, 0.08, d + 0.14), Vector3.ZERO, "plaza_flagstone", 2.0, Color(1.04, 1.0, 0.94), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "PlanterSoil", Vector3(0.0, 0.585, 0.0), Vector3(w - 0.16, 0.05, d - 0.16), Vector3.ZERO, "dirt_path_moss", 1.2, Color(0.54, 0.44, 0.34), LAYER_SOLID, true)

	var n_shrub: int = maxi(1, int(round(w / 1.1)))
	for si in range(n_shrub):
		var t: float = 0.5 if n_shrub == 1 else (float(si) / float(n_shrub - 1))
		var lx: float = lerpf(-w * 0.32, w * 0.32, t) if n_shrub > 1 else 0.0
		var tint: Color = Color(1.08, 0.72, 0.80) if (si % 2 == 0) else Color(1.12, 0.94, 0.52)
		var sn: Node3D = R28Trees.add_3d_shrub_flowers(g, _mats, "PlanterShrub_%d" % si, Vector3(lx, 0.60, 0.0), 0.76, tint, float(si) * 53.0)
		_upgrade_foliage_to_r29_low_sway(sn)
	var planter_wpos: Vector3 = _node_world_xf(g).origin
	_record_audit(pname, "prop", planter_wpos, Vector3(w, 0.76, d), planter_wpos.y, g)


func _add_stone_bench(parent: Node3D, bname: String, base_pos: Vector3, yaw_deg: float, with_back: bool = true) -> void:
	var g: Node3D = Node3D.new()
	g.name = bname
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)

	_mats.add_solid_prop_box(g, "BenchLegL", Vector3(-0.74, 0.15, 0.0), Vector3(0.24, 0.42, 0.50), Vector3.ZERO, "stone_foundation", 1.5, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "BenchLegR", Vector3( 0.74, 0.15, 0.0), Vector3(0.24, 0.42, 0.50), Vector3.ZERO, "stone_foundation", 1.5, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "BenchSeat", Vector3(0.0, 0.43, 0.0), Vector3(2.05, 0.14, 0.60), Vector3.ZERO, "wood_oak_furniture", 2.0, Color(0.96, 0.90, 0.82), LAYER_SOLID, true)
	if with_back:
		_mats.add_solid_prop_box(g, "BenchBack", Vector3(0.0, 0.71, -0.24), Vector3(1.96, 0.42, 0.12), Vector3.ZERO, "wood_oak_furniture", 2.0, Color(0.88, 0.80, 0.72), LAYER_SOLID, true)
	var bench_wpos: Vector3 = _node_world_xf(g).origin
	_record_audit(bname, "prop", bench_wpos, Vector3(2.05, 0.92 if with_back else 0.50, 0.60), bench_wpos.y, g)


func _add_curbed_balustrade_arc(
	parent: Node3D, prefix: String, deck_y: float, radius: float,
	ang0_deg: float, ang1_deg: float, segs: int, height: float = 1.05
) -> void:
	var n_segs: int = maxi(1, segs)
	var span: float = ang1_deg - ang0_deg
	var d_ang: float = span / float(n_segs)
	var chord_len: float = 2.0 * radius * sin(deg_to_rad(absf(d_ang) * 0.5))
	var safe_len: float = maxf(0.4, chord_len - 0.06)

	for si in range(n_segs):
		var a_mid: float = ang0_deg + (float(si) + 0.5) * d_ang
		var yaw_tangent: float = -a_mid + 90.0
		var pos_xz: Vector2 = _polar_xz(radius, a_mid)
		_mats.add_solid_prop_box(parent, "%s_Base_%d" % [prefix, si], Vector3(pos_xz.x, deck_y + 0.12, pos_xz.y), Vector3(safe_len, 0.24, 0.34), Vector3(0.0, yaw_tangent, 0.0), "stone_foundation", 3.0, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)
		_mats.add_solid_prop_box(parent, "%s_Rail_%d" % [prefix, si], Vector3(pos_xz.x, deck_y + height - 0.09, pos_xz.y), Vector3(safe_len + 0.02, 0.18, 0.40), Vector3(0.0, yaw_tangent, 0.0), "plaza_flagstone", 3.0, Color(1.04, 1.01, 0.96), LAYER_SOLID | LAYER_GUARDRAIL, true)

	for pi in range(n_segs + 1):
		var ap: float = ang0_deg + float(pi) * d_ang
		var p_xz: Vector2 = _polar_xz(radius, ap)
		var yaw_p: float = -ap + 90.0
		var post_h: float = maxf(0.35, height - 0.42)
		_mats.add_solid_prop_box(parent, "%s_Post_%d" % [prefix, pi], Vector3(p_xz.x, deck_y + 0.24 + post_h * 0.5, p_xz.y), Vector3(0.32, post_h, 0.38), Vector3(0.0, yaw_p, 0.0), "stone_foundation", 2.0, Color(0.95, 0.92, 0.88), LAYER_SOLID | LAYER_GUARDRAIL, true)


func _add_curved_retaining_wall_arc(
	parent: Node3D, prefix: String, base_y: float, top_y: float, radius: float,
	thickness: float, ang0_deg: float, ang1_deg: float, segs: int,
	tex_key: String = "stone_foundation", add_arches: bool = true
) -> void:
	var n_segs: int = maxi(1, segs)
	var span: float = ang1_deg - ang0_deg
	var d_ang: float = span / float(n_segs)
	var h: float = top_y - base_y
	var cy: float = (base_y + top_y) * 0.5
	var chord_in: float = 2.0 * (radius - thickness * 0.58) * sin(deg_to_rad(absf(d_ang) * 0.5)) - 0.10
	var seg_len: float = maxf(0.45, chord_in)

	for si in range(n_segs):
		var a_mid: float = ang0_deg + (float(si) + 0.5) * d_ang
		var pos_xz: Vector2 = _polar_xz(radius, a_mid)
		var yaw_t: float = -a_mid + 90.0
		var h_seg: float = h - (0.04 if (si % 2 == 1) else 0.0)
		var cy_seg: float = base_y + h_seg * 0.5
		_mats.add_solid_prop_box(parent, "%s_Wall_%d" % [prefix, si], Vector3(pos_xz.x, cy_seg, pos_xz.y), Vector3(seg_len, h_seg, thickness), Vector3(0.0, yaw_t, 0.0), tex_key, 3.8, Color.WHITE, LAYER_SOLID, true)
		if add_arches and h >= 5.2 and seg_len >= 2.2:
			var arch_xz: Vector2 = _polar_xz(radius + thickness * 0.5 + 0.18, a_mid)
			_mats.add_solid_prop_box(parent, "%s_Cornice_%d" % [prefix, si], Vector3(arch_xz.x, top_y - 0.34, arch_xz.y), Vector3(seg_len - 0.24, 0.42, 0.40), Vector3(0.0, yaw_t, 0.0), "curb_stone", 2.8, Color(0.97, 0.94, 0.89), LAYER_SOLID, true)
		if si > 0:
			var p_xz: Vector2 = _polar_xz(radius + 0.12, ang0_deg + float(si) * d_ang)
			var yaw_p: float = -ang0_deg - float(si) * d_ang + 90.0
			_mats.add_solid_prop_box(parent, "%s_Buttress_%d" % [prefix, si], Vector3(p_xz.x, cy, p_xz.y), Vector3(0.54, maxf(0.4, h - 0.12), thickness + 0.34), Vector3(0.0, yaw_p, 0.0), "curb_stone", 3.0, Color(0.95, 0.93, 0.90), LAYER_SOLID, true)


func _add_linear_balustrade(parent: Node3D, bname: String, p0: Vector3, p1: Vector3, height: float = 1.05) -> void:
	var span: Vector3 = p1 - p0
	var length: float = Vector2(span.x, span.z).length()
	if length < 0.25:
		return
	var mid: Vector3 = (p0 + p1) * 0.5
	var yaw: float = rad_to_deg(atan2(-span.z, span.x))
	_mats.add_solid_prop_box(parent, bname + "_Base", Vector3(mid.x, p0.y + 0.12, mid.z), Vector3(length, 0.24, 0.34), Vector3(0.0, yaw, 0.0), "stone_foundation", 3.0, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)
	_mats.add_solid_prop_box(parent, bname + "_Rail", Vector3(mid.x, p0.y + height - 0.09, mid.z), Vector3(length, 0.18, 0.40), Vector3(0.0, yaw, 0.0), "plaza_flagstone", 3.0, Color(1.04, 1.01, 0.96), LAYER_SOLID | LAYER_GUARDRAIL, true)
	var n_posts: int = maxi(2, int(ceil(length / 2.8)) + 1)
	var post_h: float = maxf(0.35, height - 0.42)
	for pi in range(n_posts):
		var pp: Vector3 = p0.lerp(p1, float(pi) / float(n_posts - 1))
		_mats.add_solid_prop_box(parent, "%s_Post_%d" % [bname, pi], Vector3(pp.x, p0.y + 0.24 + post_h * 0.5, pp.z), Vector3(0.32, post_h, 0.38), Vector3(0.0, yaw, 0.0), "stone_foundation", 2.0, Color(0.95, 0.92, 0.88), LAYER_SOLID | LAYER_GUARDRAIL, true)


func _add_stair_cheek_balustrades(parent: Node3D, prefix: String, p_low: Vector3, p_high: Vector3, half_width_m: float) -> void:
	var delta: Vector3 = p_high - p_low
	var horiz: Vector2 = Vector2(delta.x, delta.z)
	var run: float = maxf(0.2, horiz.length())
	var fwd: Vector3 = Vector3(horiz.x, 0.0, horiz.y).normalized()
	var right: Vector3 = Vector3(-fwd.z, 0.0, fwd.x).normalized()
	var yaw: float = rad_to_deg(atan2(-fwd.x, -fwd.z))
	var pitch: float = rad_to_deg(atan2(delta.y, run))
	var slope_len: float = sqrt(run * run + delta.y * delta.y)
	var mid: Vector3 = (p_low + p_high) * 0.5

	for sgn_v in [-1.0, 1.0]:
		var sgn: float = float(sgn_v)
		var lat: Vector3 = right * (sgn * (half_width_m + 0.30))
		var tag: String = "L" if sgn < 0.0 else "R"
		_mats.add_solid_prop_box(parent, "%s_Cheek_%s" % [prefix, tag], mid + lat + Vector3(0.0, 0.36, 0.0), Vector3(0.42, 0.88, slope_len + 0.30), Vector3(pitch, yaw, 0.0), "stone_foundation", 3.0, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)
		_mats.add_solid_prop_box(parent, "%s_Rail_%s" % [prefix, tag], mid + lat + Vector3(0.0, 0.92, 0.0), Vector3(0.46, 0.16, slope_len + 0.42), Vector3(pitch, yaw, 0.0), "plaza_flagstone", 3.0, Color(1.04, 1.01, 0.96), LAYER_SOLID | LAYER_GUARDRAIL, true)
		_mats.add_solid_prop_box(parent, "%s_BalNewelBot_%s" % [prefix, tag], p_low + lat + Vector3(0.0, 0.55, 0.0), Vector3(0.56, 1.24, 0.56), Vector3(0.0, yaw, 0.0), "curb_stone", 2.0, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)
		_mats.add_solid_prop_box(parent, "%s_BalNewelTop_%s" % [prefix, tag], p_high + lat + Vector3(0.0, 0.55, 0.0), Vector3(0.56, 1.24, 0.56), Vector3(0.0, yaw, 0.0), "curb_stone", 2.0, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)


func _build_two_flight_radial_stair(
	parent: Node3D, prefix: String, ang_deg: float,
	r_bot: float, y_bot: float, r_mid: float, y_mid: float, r_top: float, y_top: float,
	width_m: float, steps_per_flight: int = 12, base_embed_y: float = 0.0, vaulted_overpass: bool = false
) -> void:
	var landing_half_r: float = 1.15
	var p1_bot: Vector3 = _polar_v3(r_bot, ang_deg, y_bot - 0.04)
	var p1_top: Vector3 = _polar_v3(r_mid + landing_half_r + 0.04, ang_deg, y_mid - 0.04)
	_mats.add_stair_flight(parent, prefix + "_F1", p1_bot, p1_top, width_m, steps_per_flight, "plaza_flagstone", "stone_foundation", 3.6, true, true)
	_add_stair_cheek_balustrades(parent, prefix + "_F1", p1_bot + Vector3(0.0, 0.04, 0.0), p1_top + Vector3(0.0, 0.04, 0.0), width_m * 0.5)

	var yaw_r: float = -ang_deg + 90.0
	var mid_pos: Vector3 = _polar_v3(r_mid, ang_deg, 0.0)
	var fwd_in: Vector3 = _polar_v3(1.0, ang_deg + 180.0, 0.0).normalized()
	var right: Vector3 = Vector3(-fwd_in.z, 0.0, fwd_in.x).normalized()

	if vaulted_overpass:
		# Clear overpass viaduct deck at Y = +13.5m leaving 4.1m headroom over r = 65.6..68.9m Mid-Ring Boulevard!
		var pier_pos: Vector3 = _polar_v3(64.90, ang_deg, 0.0)
		var pier_bot: float = base_embed_y - 0.08
		var pier_top: float = y_mid - 0.68
		var pier_h: float = maxf(0.5, pier_top - pier_bot)
		for sgn_v in [-1.0, 1.0]:
			var sgn: float = float(sgn_v)
			var p_lat: Vector3 = right * (sgn * (width_m * 0.5 + 0.22))
			_mats.add_solid_prop_box(parent, "%s_ArchPier_%.0f" % [prefix, sgn], Vector3(pier_pos.x, (pier_bot + pier_top) * 0.5, pier_pos.z) + p_lat, Vector3(0.72, pier_h, 0.90), Vector3(0.0, yaw_r, 0.0), "stone_foundation", 3.4, Color(0.94, 0.92, 0.88), LAYER_SOLID, true)
			var b_pos: Vector3 = _polar_v3(67.10, ang_deg, 0.0)
			_mats.add_solid_prop_box(parent, "%s_ArchBeam_%.0f" % [prefix, sgn], Vector3(b_pos.x, y_mid - 0.51, b_pos.z) + p_lat, Vector3(0.56, 0.34, 4.90), Vector3(0.0, yaw_r, 0.0), "curb_stone", 3.0, Color(0.95, 0.92, 0.88), LAYER_SOLID, true)
		_mats.add_solid_prop_box(parent, prefix + "_MidLanding_Deck", Vector3(mid_pos.x, y_mid - 0.17, mid_pos.z), Vector3(width_m + 0.84, 0.34, landing_half_r * 2.0 + 0.12), Vector3(0.0, yaw_r, 0.0), "plaza_flagstone", 3.4, Color(1.03, 1.00, 0.95), LAYER_WALKABLE, true)
	else:
		var under_bot: float = base_embed_y - 0.12
		var under_top: float = y_mid - 0.24
		var under_h: float = maxf(0.4, under_top - under_bot)
		var base_depth: float = 1.15
		_mats.add_solid_prop_box(parent, prefix + "_MidBase", Vector3(mid_pos.x, (under_bot + under_top) * 0.5, mid_pos.z), Vector3(width_m + 0.72, under_h, base_depth), Vector3(0.0, yaw_r, 0.0), "stone_foundation", 3.6, Color(0.94, 0.92, 0.88), LAYER_SOLID, true)
		_mats.add_solid_prop_box(parent, prefix + "_MidLanding_Deck", Vector3(mid_pos.x, y_mid - 0.12, mid_pos.z), Vector3(width_m + 0.84, 0.24, landing_half_r * 2.0 + 0.12), Vector3(0.0, yaw_r, 0.0), "plaza_flagstone", 3.4, Color(1.03, 1.00, 0.95), LAYER_WALKABLE, true)

	for sgn_v in [-1.0, 1.0]:
		var sgn: float = float(sgn_v)
		var l_lat: Vector3 = right * (sgn * (width_m * 0.5 + 0.30))
		_mats.add_solid_prop_box(parent, "%s_MidCheek_%.0f" % [prefix, sgn], Vector3(mid_pos.x, y_mid + 0.44, mid_pos.z) + l_lat, Vector3(0.50, 0.92, landing_half_r * 2.0), Vector3(0.0, yaw_r, 0.0), "stone_foundation", 2.8, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)
		_mats.add_solid_prop_box(parent, "%s_MidRail_%.0f" % [prefix, sgn], Vector3(mid_pos.x, y_mid + 0.98, mid_pos.z) + l_lat, Vector3(0.54, 0.24, landing_half_r * 2.0 - 0.64), Vector3(0.0, yaw_r, 0.0), "plaza_flagstone", 2.8, Color(1.04, 1.01, 0.96), LAYER_SOLID | LAYER_GUARDRAIL, true)

	var p2_bot: Vector3 = _polar_v3(r_mid - landing_half_r - 0.04, ang_deg, y_mid - 0.04)
	var p2_top: Vector3 = _polar_v3(r_top, ang_deg, y_top - 0.04)
	_mats.add_stair_flight(parent, prefix + "_F2", p2_bot, p2_top, width_m, steps_per_flight, "plaza_flagstone", "stone_foundation", 3.6, true, true)
	_add_stair_cheek_balustrades(parent, prefix + "_F2", p2_bot + Vector3(0.0, 0.04, 0.0), p2_top + Vector3(0.0, 0.04, 0.0), width_m * 0.5)

	var lamp_top_y: float = y_top + (0.025 if not vaulted_overpass else 0.0)
	for sgn_v in [-1.0, 1.0]:
		var sgn: float = float(sgn_v)
		var lamp_lat: Vector3 = right * (sgn * (width_m * 0.5 + 1.15))
		_add_streetlamp(parent, "%s_LampBot_%.0f" % [prefix, sgn], Vector3(p1_bot.x, y_bot, p1_bot.z) + lamp_lat - fwd_in * 0.45, -ang_deg + 90.0, sgn < 0.0, 1.25, 10.5, ang_deg * 0.05)
		_add_streetlamp(parent, "%s_LampTop_%.0f" % [prefix, sgn], Vector3(p2_top.x, lamp_top_y, p2_top.z) + lamp_lat + fwd_in * 0.55, -ang_deg - 90.0, sgn > 0.0, 1.25, 10.5, ang_deg * 0.05 + 1.2)


func _add_river_boulder_with_col(parent: Node3D, bname: String, pos: Vector3, scale_v: Vector3, yaw_deg: float, large: bool, wet_y: float) -> void:
	var tri: ShaderMaterial = _mats.get_triplanar_cliff_mat(0.64, Color(0.85, 0.87, 0.89), Color(0.56, 0.76, 0.42), wet_y, 0.0, Color(0.45, 0.58, 0.72), 0.28)
	var b_inst: Node3D = _mats.add_r27_glb_instance(parent, bname, "river_boulder_b.glb" if large else "river_boulder_a.glb", pos, scale_v, yaw_deg, {"_all": tri}, true, true)
	var found_bmi: bool = false
	var stack: Array[Node] = [b_inst]
	while not stack.is_empty():
		var cur_n: Node = stack.pop_back() as Node
		for ch in cur_n.get_children():
			stack.append(ch)
		if cur_n is MeshInstance3D:
			var bmi: MeshInstance3D = cur_n as MeshInstance3D
			if bmi.mesh != null:
				var la: AABB = bmi.mesh.get_aabb()
				var rel_xf: Transform3D = Transform3D.IDENTITY
				var pnode: Node = bmi
				while pnode != null and pnode != parent:
					if pnode is Node3D:
						rel_xf = (pnode as Node3D).transform * rel_xf
					pnode = pnode.get_parent()
				var col_ctr: Vector3 = rel_xf * la.get_center()
				var sx: float = rel_xf.basis.x.length()
				var sy: float = rel_xf.basis.y.length()
				var sz: float = rel_xf.basis.z.length()
				var sb: StaticBody3D = StaticBody3D.new()
				sb.name = bname + "_Col"
				sb.transform = Transform3D(rel_xf.basis.orthonormalized(), col_ctr)
				sb.collision_layer = LAYER_SOLID
				sb.collision_mask = 0
				parent.add_child(sb)
				var cs: CollisionShape3D = CollisionShape3D.new()
				cs.name = "Shape"
				var bx: BoxShape3D = BoxShape3D.new()
				bx.size = Vector3(la.size.x * sx + 0.34, la.size.y * sy + 0.34, la.size.z * sz + 0.34)
				cs.shape = bx
				sb.add_child(cs)
				found_bmi = true
	if not found_bmi:
		_mats.add_world_collider_box(parent, bname + "_Col", pos + Vector3(0.0, scale_v.y * 1.15, 0.0), Vector3(4.2 * scale_v.x, 3.2 * scale_v.y, 4.2 * scale_v.z), yaw_deg, LAYER_SOLID, true)


func _upgrade_foliage_to_r29_low_sway(root: Node) -> void:
	if root == null:
		return
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			mi.visibility_range_end = 0.0
			mi.visibility_range_end_margin = 0.0
			mi.visibility_range_begin = 0.0
			mi.visibility_range_begin_margin = 0.0
			if _r29_foliage_sh == null or mi.mesh == null:
				continue
			for si in range(mi.mesh.get_surface_count()):
				var sm: Material = mi.get_surface_override_material(si)
				if sm == null:
					sm = mi.mesh.surface_get_material(si)
				if sm is ShaderMaterial:
					var shm: ShaderMaterial = sm as ShaderMaterial
					if shm.shader != null and ("r28_foliage_3d" in shm.shader.resource_path or "r29_foliage_3d" in shm.shader.resource_path):
						var rid_k: int = shm.get_rid().get_id()
						if not _foliage_mat_cache.has(rid_k):
							var dup: ShaderMaterial = shm.duplicate() as ShaderMaterial
							dup.shader = _r29_foliage_sh
							dup.set_shader_parameter(&"wind_sway", minf(float(dup.get_shader_parameter(&"wind_sway")), 0.010))
							dup.set_shader_parameter(&"wind_speed", 0.85)
							dup.set_shader_parameter(&"normal_strength", minf(float(dup.get_shader_parameter(&"normal_strength")), 0.46))
							dup.set_shader_parameter(&"roughness_base", maxf(float(dup.get_shader_parameter(&"roughness_base")), 0.48))
							_foliage_mat_cache[rid_k] = dup
						mi.set_surface_override_material(si, _foliage_mat_cache[rid_k] as Material)


# ---------------------------------------------------------------------------
# 1. TIER 3 — SUMMIT CROWN (+24.0m, r = 0..29.0m, 3 Crown Stairs, Colossal Windmill)
# ---------------------------------------------------------------------------
func _build_tier3_summit_crown() -> void:
	var g: Node3D = _make_group("Tier3_SummitCrown")

	# Core circular pad under windbell_chapel & central crown (r = 0..14.0m, Y = 24.0m, strictly clear below +24.03m InteriorFloorSlab)
	_mats.add_annulus_sector(g, "Crown_Deck_Core", CROWN_Y, 0.0, 14.00, 6.20, 0.0, 360.0, 48, "plaza_flagstone", 3.8, Color(1.03, 1.01, 0.96), true, LAYER_WALKABLE, false)

	# Disjoint outer crown ring sectors (r = 14.04..28.48m, clear inside CrownRetain r_in = 28.57m)
	var crown_wedges: Array = [
		[-152.00,  -42.00, 28.48, 0.0,   6.18, "plaza_flagstone",     "ChapelPad",          Color(1.02, 1.00, 0.95)],
		[ -41.92,   21.92, 28.48, 0.0,   6.15, "grass_terrace_wheat", "WindmillGardenE",    Color(0.98, 1.02, 0.94)],
		[  22.00,   81.92, 28.48, 0.025, 6.26, "plaza_flagstone",     "ForecourtE",         Color(1.03, 1.00, 0.95)],
		[  82.00,   98.00, 28.48, 0.0,   6.18, "plaza_flagstone",     "ForecourtStairS",    Color(1.03, 1.00, 0.95)],
		[  98.08,  133.92, 28.48, 0.025, 6.26, "plaza_flagstone",     "ForecourtW",         Color(1.03, 1.00, 0.95)],
		[ 134.00,  143.00, 26.50, 0.0,   6.18, "water_stone_moss",    "WaterfallSpringPad", Color(0.90, 0.94, 0.92)],
		[ 143.08,  145.00, 28.48, 0.0,   6.18, "water_stone_moss",    "WestGardenRim",      Color(0.84, 0.88, 0.86)],
		[ 145.08,  207.92, 28.48, 0.0,   6.15, "grass_terrace_wheat", "WestGarden",         Color(0.98, 1.02, 0.94)],
	]
	for cw in crown_wedges:
		var wa: Array = cw as Array
		var a0: float = float(wa[0])
		var a1: float = float(wa[1])
		var segs: int = maxi(4, int(ceil((a1 - a0) / 5.0)))
		_mats.add_annulus_sector(g, "Crown_Deck_" + str(wa[6]), CROWN_Y + float(wa[3]), 14.04, float(wa[2]), float(wa[4]), a0, a1, segs, str(wa[5]), 3.8, wa[7] as Color, true, LAYER_WALKABLE, false)

	# 6.0m-tall curved stone retaining cliff & arched buttresses (r = 28.98m, r_in = 28.57m) + rim balustrades (r = 28.16m)
	var crown_wall_arcs: Array = [
		[ 99.0, 133.0,  9],
		[143.0, 190.5, 12],
		[205.5, 334.5, 28],
		[349.5, 441.0, 20],
	]
	for ci in range(crown_wall_arcs.size()):
		var ca: Array = crown_wall_arcs[ci] as Array
		var a0: float = float(ca[0])
		var a1: float = float(ca[1])
		_add_curved_retaining_wall_arc(g, "CrownRetain_%d" % ci, UPPER_Y - 0.06, CROWN_Y - 0.06, 28.98, 0.82, a0, a1, int(ca[2]), "stone_foundation", true)
		var bal_y: float = CROWN_Y + (0.025 if (ci == 0 or ci == 3) else 0.0)
		_add_curbed_balustrade_arc(g, "CrownBal_%d" % ci, bal_y, 28.16, a0, a1, int(ca[2]), 1.05)

	# Hanging 3D cliff vines hugging the carved stone Crown retaining cliff directly (no flat dark strata slabs)
	for c_vine_spec in [
		["CrownCliffVine_SW", 120.0],
		["CrownCliffVine_W",  168.0],
		["CrownCliffVine_NW", 236.0],
		["CrownCliffVine_N",  274.0],
		["CrownCliffVine_NE", 312.0],
		["CrownCliffVine_E",   60.0],
	]:
		var cvs: Array = c_vine_spec as Array
		var vang: float = float(cvs[1])
		var vn: Node3D = R28Trees.add_3d_cliff_vine(g, _mats, str(cvs[0]), _polar_v3(29.46, vang, CROWN_Y - 0.35), Vector3(1.0, 0.95, 1.0), 90.0 - vang)
		_upgrade_foliage_to_r29_low_sway(vn)

	# 3 Crown Stairs (+18m r=40.80m -> +24m r=28.42m, 18 steps; y_bot +0.022m strictly clear above +18m deck!)
	var crown_stairs: Array = [
		["CrownStair_S",   90.0, 6.8, 18],
		["CrownStair_W", -162.0, 5.0, 18],
		["CrownStair_E",  -18.0, 5.0, 18],
	]
	for ss in crown_stairs:
		var sa: Array = ss as Array
		var sname: String = str(sa[0])
		var sang: float = float(sa[1])
		var sw: float = float(sa[2])
		var p_bot: Vector3 = _polar_v3(40.80, sang, UPPER_Y + 0.022)
		var p_top: Vector3 = _polar_v3(28.42, sang, CROWN_Y - 0.04)
		_mats.add_stair_flight(g, sname, p_bot, p_top, sw, int(sa[3]), "plaza_flagstone", "stone_foundation", 3.6, true, true)
		_add_stair_cheek_balustrades(parent_or_g(g), sname, p_bot, p_top + Vector3(0.0, 0.04, 0.0), sw * 0.5)
		var fwd: Vector3 = Vector3(p_top.x - p_bot.x, 0.0, p_top.z - p_bot.z).normalized()
		var right: Vector3 = Vector3(-fwd.z, 0.0, fwd.x).normalized()
		var crown_lamp_top_y: float = CROWN_Y + (0.025 if absf(sang - 90.0) < 1.0 else 0.0)
		for sgn_v in [-1.0, 1.0]:
			var sgn: float = float(sgn_v)
			_add_streetlamp(g, "%s_LampBot_%.0f" % [sname, sgn], Vector3(p_bot.x, UPPER_Y, p_bot.z) + right * (sgn * (sw * 0.5 + 1.15)) - fwd * 0.45, -sang + 90.0, sgn < 0.0, 1.25, 10.5, sang * 0.1)
			_add_streetlamp(g, "%s_LampTop_%.0f" % [sname, sgn], Vector3(p_top.x, crown_lamp_top_y, p_top.z) + right * (sgn * (sw * 0.5 + 1.15)) + fwd * 1.45, -sang - 90.0, sgn > 0.0, 1.25, 10.5, sang * 0.1 + 1.1)

	# Colossal Windmill on +24m Summit Crown (+18.5, 24.0, -14.0) with TRUE 3D door & >= 5.6m blade clearance
	_build_colossal_windmill(g)


func parent_or_g(n: Node3D) -> Node3D:
	return n


func _build_colossal_windmill(g: Node3D) -> void:
	var wm_root: Node3D = Node3D.new()
	wm_root.name = "ColossalWindmillRoot"
	wm_root.position = WINDMILL_POS
	wm_root.rotation_degrees.y = WINDMILL_YAW_DEG
	g.add_child(wm_root)

	_mats.add_solid_cylinder(wm_root, "WindmillPlinth", Vector3(0.0, -0.08, 0.0), 4.35, 0.28, "curb_stone", 12, 3.4, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_cylinder(wm_root, "WindmillStoneBase", Vector3(0.0, 0.20, 0.0), 3.85, 6.20, "stone_foundation", 12, 3.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_cylinder(wm_root, "WindmillUpperDrum", Vector3(0.0, 6.40, 0.0), 3.25, 14.92, "plaster_timber_cream", 12, 4.0, Color.WHITE, LAYER_SOLID, true)

	# Front stone entrance step & TRUE 3D Cottage Door (no flat tiled doors!)
	_mats.add_solid_prop_box(wm_root, "WindmillPorchStep", Vector3(0.0, 0.055, 4.18), Vector3(2.60, 0.33, 0.76), Vector3.ZERO, "curb_stone", 2.4, Color.WHITE, LAYER_WALKABLE, true)
	R30Kit.build_3d_static_door(wm_root, _mats, "Windmill3DDoor", Vector3(0.0, 0.22, 3.72), 2.10, 2.85, 0.0, "cottage", true)

	# Elevated timber gallery ring at Y = 14.4m
	_mats.add_solid_cylinder(wm_root, "WindmillGalleryDeck", Vector3(0.0, 14.40, 0.0), 4.05, 0.36, "timber_beam_dark", 12, 2.8, Color.WHITE, LAYER_SOLID, true)
	var gal_r: float = 3.88
	for gi in range(12):
		var a: float = float(gi) * TAU / 12.0
		var a_mid: float = (float(gi) + 0.5) * TAU / 12.0
		var yaw_p: float = -rad_to_deg(a) + 90.0
		var yaw_r: float = -rad_to_deg(a_mid) + 90.0
		_mats.add_solid_prop_box(wm_root, "GalPost_%d" % gi, Vector3(cos(a) * gal_r, 15.22, sin(a) * gal_r), Vector3(0.16, 0.96, 0.16), Vector3(0.0, yaw_p, 0.0), "timber_beam_dark", 1.8, Color.WHITE, LAYER_SOLID, true)
		var seg_l: float = (TAU * gal_r / 12.0) * 0.94
		_mats.add_solid_prop_box(wm_root, "GalRail_%d" % gi, Vector3(cos(a_mid) * gal_r, 15.70, sin(a_mid) * gal_r), Vector3(seg_l, 0.14, 0.14), Vector3(0.0, yaw_r, 0.0), "wood_oak_furniture", 1.8, Color.WHITE, LAYER_SOLID, true)

	var cwmc: int = wm_root.get_child_count()
	R27Props3D.add_3d_conical_turret(wm_root, _mats, "WindmillConicalCrown", Vector3(0.0, 21.36, 0.0), Vector3(1.56, 1.38, 1.56), 22.5, "roof_terracotta", Color(1.0, 0.94, 0.88))
	for ci in range(cwmc, wm_root.get_child_count()):
		_rename_child_meshes_prefix(wm_root.get_child(ci), "Roof_")

	for wy_v in [4.75, 9.80, 17.10]:
		var wy: float = float(wy_v)
		var wz: float = 3.30 if wy > 6.8 else 3.88
		_mats.add_solid_prop_box(wm_root, "WindmillWinF_%.1f" % wy, Vector3(0.0, wy, wz), Vector3(1.40, 1.70, 0.18), Vector3.ZERO, "window_warm_leaded", 1.6, Color(1.05, 0.98, 0.88), LAYER_SOLID, true)
		_mats.add_solid_prop_box(wm_root, "WindmillWinB_%.1f" % wy, Vector3(0.0, wy, -wz), Vector3(1.40, 1.70, 0.18), Vector3.ZERO, "window_warm_leaded", 1.6, Color(1.05, 0.98, 0.88), LAYER_SOLID, true)

	# Rotating Rotor Hub & 4 Tall Symmetric Canvas Sails (turned SE +84 deg so sails clear chapel roof by >= 3.1m; bottom tip >= 9.00m above +24m crown!)
	var wm_turret: Node3D = Node3D.new()
	wm_turret.name = "WindmillRotorTurretHead"
	wm_turret.position = Vector3(0.0, WINDMILL_HUB_LOCAL.y, 0.0)
	wm_turret.rotation_degrees.y = 84.0
	wm_root.add_child(wm_turret)

	_windmill_rotor = Node3D.new()
	_windmill_rotor.name = "ColossalWindmillRotor"
	_windmill_rotor.position = Vector3(0.0, 0.0, WINDMILL_HUB_LOCAL.z)
	_windmill_rotor.rotation_degrees = Vector3(0.0, 0.0, 45.0)
	_windmill_rotor.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	wm_turret.add_child(_windmill_rotor)
	_mats.mark_no_batch(_windmill_rotor)

	var axle_mi: MeshInstance3D = MeshInstance3D.new()
	axle_mi.name = "RotorAxle"
	axle_mi.mesh = _mats.make_box_mesh(Vector3(0.98, 0.98, 2.20), "timber_beam_dark", 2.0, Color.WHITE)
	axle_mi.position = Vector3(0.0, 0.0, -0.55)
	_windmill_rotor.add_child(axle_mi)

	var hub_mi: MeshInstance3D = MeshInstance3D.new()
	hub_mi.name = "RotorHubCap"
	hub_mi.mesh = _mats.make_box_mesh(Vector3(1.18, 1.18, 0.42), "wood_oak_furniture", 1.2, Color(1.28, 1.02, 0.50))
	hub_mi.position = Vector3(0.0, 0.0, 0.65)
	_windmill_rotor.add_child(hub_mi)

	var hub_light: OmniLight3D = OmniLight3D.new()
	hub_light.name = "WindmillHubBeacon"
	hub_light.position = Vector3(0.0, 0.0, 1.10)
	hub_light.light_color = Color("#FFDC8A")
	hub_light.light_energy = 2.2
	hub_light.omni_range = 16.0
	hub_light.shadow_enabled = false
	_windmill_rotor.add_child(hub_light)

	for bi in range(4):
		var blade: Node3D = Node3D.new()
		blade.name = "GiantSailBlade_%d" % bi
		blade.rotation_degrees.z = float(bi) * 90.0
		_windmill_rotor.add_child(blade)

		var spar: MeshInstance3D = MeshInstance3D.new()
		spar.name = "MainSpar"
		var spar_len: float = WINDMILL_SAIL_RADIUS - 0.75
		spar.mesh = _mats.make_box_mesh(Vector3(0.36, spar_len, 0.36), "timber_beam_dark", 2.8, Color.WHITE)
		spar.position = Vector3(0.0, 0.75 + spar_len * 0.5, 0.22)
		blade.add_child(spar)

		for ri in range(5):
			var ry: float = 2.4 + float(ri) * 2.10
			var rung: MeshInstance3D = MeshInstance3D.new()
			rung.name = "CrossRung_%d" % ri
			rung.mesh = _mats.make_box_mesh(Vector3(2.30, 0.14, 0.12), "wood_oak_furniture", 1.8, Color.WHITE)
			rung.position = Vector3(0.0, ry, 0.24)
			blade.add_child(rung)

		var sail: MeshInstance3D = MeshInstance3D.new()
		sail.name = "CanvasSail"
		sail.mesh = _mats.make_box_mesh(Vector3(2.14, 9.60, 0.08), "sail_cloth_cream", 2.4, Color(1.04, 1.01, 0.96))
		sail.material_override = _mats.get_world_mat("sail_cloth_cream", Vector2.ONE, Color(1.04, 1.01, 0.96), false, true)
		sail.position = Vector3(0.0, 6.95, 0.54)
		sail.rotation_degrees.y = 6.0
		blade.add_child(sail)

	_record_audit("landmark_colossal_windmill", "landmark", WINDMILL_POS, Vector3(8.7, 26.4, 8.7), CROWN_Y, wm_root)


# ---------------------------------------------------------------------------
# 2. TIER 2 — UPPER PLAZA RING (+18.0m, r = 29.0..60.0m + Bastion Lobes, Fountain, 4 Stairs)
# ---------------------------------------------------------------------------
func _build_tier2_upper_ring() -> void:
	var g: Node3D = _make_group("Tier2_UpperPlazaRing")

	# A. Building Pad Wedges (kept cleanly at Y = +18.000m so InteriorFloorSlab +18.030m has >= 0.030m separation!)
	# Guild Hall Pad (+0.5..+33.5 deg, flaring outer rim across +6..+27 deg out to r = 64.10m)
	_mats.add_annulus_sector(g, "Upper_Deck_GuildPadW", UPPER_Y, 29.04, 59.20, 9.15, 0.50, 5.92, 3, "plaza_flagstone", 4.0, Color(1.02, 1.00, 0.95), true, LAYER_WALKABLE, false)
	_mats.add_annulus_sector(g, "Upper_Deck_GuildLobe", UPPER_Y, 29.04, GUILD_LOBE_R, 9.15, GUILD_LOBE_A0, GUILD_LOBE_A1, 6, "plaza_flagstone", 4.0, Color(1.02, 1.00, 0.95), true, LAYER_WALKABLE, false)
	_mats.add_annulus_sector(g, "Upper_Deck_GuildPadE", UPPER_Y, 29.04, 59.20, 9.15, 27.08, 33.50, 3, "plaza_flagstone", 4.0, Color(1.02, 1.00, 0.95), true, LAYER_WALKABLE, false)

	# Mayor Manor Pad (+150.5..+183.0 deg, flaring outer rim across +156..+178 deg out to r = 62.90m)
	_mats.add_annulus_sector(g, "Upper_Deck_ManorPadS", UPPER_Y, 29.04, 59.20, 9.15, 150.50, 155.92, 3, "plaza_flagstone", 4.0, Color(1.02, 1.00, 0.95), true, LAYER_WALKABLE, false)
	_mats.add_annulus_sector(g, "Upper_Deck_ManorLobe", UPPER_Y, 29.04, MANOR_LOBE_R, 9.15, MANOR_LOBE_A0, MANOR_LOBE_A1, 6, "plaza_flagstone", 4.0, Color(1.02, 1.00, 0.95), true, LAYER_WALKABLE, false)
	_mats.add_annulus_sector(g, "Upper_Deck_ManorPadN", UPPER_Y, 29.04, 59.20, 9.15, 178.08, 183.00, 3, "plaza_flagstone", 4.0, Color(1.02, 1.00, 0.95), true, LAYER_WALKABLE, false)

	# B. Inner Verge (r = 29.04..40.96m) outside building pads & Fountain Plaza (with dark wet-stone gorge rims bordering 134.5..141.5 deg!)
	var inner_verges: Array = [
		[ 33.58,  75.92, "grass_terrace_wheat", "UpperInner_SE", Color(0.98, 1.02, 0.94)],
		[104.08, 132.32, "grass_terrace_wheat", "UpperInner_SW", Color(0.98, 1.02, 0.94)],
		[132.40, 134.42, "water_stone_moss",    "UpperInner_GorgeRimE", Color(0.84, 0.88, 0.86)],
		[141.58, 143.50, "water_stone_moss",    "UpperInner_GorgeRimW", Color(0.84, 0.88, 0.86)],
		[143.58, 150.42, "grass_terrace_wheat", "UpperInner_W1", Color(0.98, 1.02, 0.94)],
		[183.08, 224.92, "grass_terrace_wheat", "UpperInner_NW", Color(0.98, 1.02, 0.94)],
		[225.00, 239.00, "plaza_flagstone",     "UpperInner_StairNW", Color(1.02, 1.00, 0.95)],
		[239.08, 304.92, "grass_terrace_wheat", "UpperInner_N",  Color(0.98, 1.02, 0.94)],
		[305.00, 319.00, "plaza_flagstone",     "UpperInner_StairNE", Color(1.02, 1.00, 0.95)],
		[319.08, 360.42, "grass_terrace_wheat", "UpperInner_NE", Color(0.98, 1.02, 0.94)],
	]
	for iv in inner_verges:
		var va: Array = iv as Array
		var segs: int = maxi(3, int(ceil((float(va[1]) - float(va[0])) / 6.0)))
		_mats.add_annulus_sector(g, "Upper_Deck_" + str(va[3]), UPPER_Y, 29.04, 40.96, 9.15, float(va[0]), float(va[1]), segs, str(va[2]), 4.2, va[4] as Color, true, LAYER_WALKABLE, false)

	# C. Central Windbell Fountain Plaza (+76..+104 deg, r = 29.04..59.20m, exact Y = 18.000m; odd 11 segs so x=0 Morris has zero seam!)
	_mats.add_annulus_sector(g, "Upper_Plaza_FountainCore", UPPER_Y, 29.04, 59.20, 9.18, 76.00, 104.00, 11, "plaza_flagstone", 3.8, Color(1.04, 1.01, 0.96), true, LAYER_WALKABLE, false)

	# D. 360-deg Upper Ring Boulevard (cobble_street stepped +0.025m, r = 41.00..48.96m, outside pads/fountain/waterfall)
	for ra in [
		[ 33.58,  75.92, "UpperRoad_SE", 10],
		[104.08, 134.42, "UpperRoad_SW",  8],
		[141.58, 150.42, "UpperRoad_W1",  3],
		[183.08, 360.42, "UpperRoad_N",  36],
	]:
		var rarr: Array = ra as Array
		_mats.add_annulus_sector(g, "Upper_Road_" + str(rarr[2]), UPPER_Y + 0.025, 41.00, 48.96, 9.25, float(rarr[0]), float(rarr[1]), int(rarr[3]), "cobble_street", 3.8, Color(0.98, 0.96, 0.94), true, LAYER_WALKABLE, true)

	# E. Outer Upper Ring Terraces (r = 49.00..59.20m, Y = 18.000m, strictly inside UpperRetain r_in = 59.295m; wet-stone gorge rims bordering 134.5..141.5 deg!)
	var outer_verges: Array = [
		[ 33.58,  51.42, "grass_terrace_wheat", "UpperOuter_ESE", Color(0.98, 1.02, 0.94)],
		[ 51.50,  60.50, "plaza_flagstone",     "UpperOuter_StairSE", Color(1.03, 1.00, 0.95)],
		[ 60.58,  75.92, "grass_terrace_wheat", "UpperOuter_SSE", Color(0.98, 1.02, 0.94)],
		[104.08, 109.42, "grass_terrace_wheat", "UpperOuter_SSW", Color(0.98, 1.02, 0.94)],
		[109.50, 118.50, "plaza_flagstone",     "UpperOuter_StairSW", Color(1.03, 1.00, 0.95)],
		[118.58, 132.32, "grass_terrace_wheat", "UpperOuter_SW2", Color(0.98, 1.02, 0.94)],
		[132.40, 134.42, "water_stone_moss",    "UpperOuter_GorgeRimE", Color(0.84, 0.88, 0.86)],
		[141.58, 143.50, "water_stone_moss",    "UpperOuter_GorgeRimW", Color(0.84, 0.88, 0.86)],
		[143.58, 150.42, "grass_terrace_wheat", "UpperOuter_WSW", Color(0.98, 1.02, 0.94)],
		[183.08, 223.92, "grass_terrace_wheat", "UpperOuter_WNW", Color(0.98, 1.02, 0.94)],
		[224.00, 232.00, "plaza_flagstone",     "UpperOuter_StairNW", Color(1.03, 1.00, 0.95)],
		[232.08, 307.92, "grass_terrace_wheat", "UpperOuter_N",   Color(0.98, 1.02, 0.94)],
		[308.00, 316.00, "plaza_flagstone",     "UpperOuter_StairNE", Color(1.03, 1.00, 0.95)],
		[316.08, 360.42, "grass_terrace_wheat", "UpperOuter_ENE", Color(0.98, 1.02, 0.94)],
	]
	for ov in outer_verges:
		var oa: Array = ov as Array
		var segs: int = maxi(3, int(ceil((float(oa[1]) - float(oa[0])) / 6.0)))
		_mats.add_annulus_sector(g, "Upper_Deck_" + str(oa[3]), UPPER_Y, 49.00, 59.20, 9.15, float(oa[0]), float(oa[1]), segs, str(oa[2]), 4.2, oa[4] as Color, true, LAYER_WALKABLE, false)

	# Central Windbell Fountain at (0.0, 18.0, +50.5)
	_build_upper_fountain_plaza(g)

	# 9.0m-tall Curved Retaining Cliff & Balustrades (r_in >= 59.295m > UpperOuter 59.20m -> zero deck Z-fight!)
	var upper_cliff_arcs: Array = [
		[ -3.0,   5.4, 59.72, 59.00,  3],
		[  6.4,  26.6, 64.60, 63.90,  6],
		[ 27.6,  51.6, 59.72, 59.00,  6],
		[ 60.4, 109.6, 59.72, 59.00, 12],
		[118.4, 134.0, 59.72, 59.00,  5],
		[142.0, 155.4, 59.72, 59.00,  4],
		[156.4, 177.6, 63.40, 62.70,  6],
		[178.6, 224.0, 59.72, 59.00, 10],
		[232.0, 308.0, 59.72, 59.00, 18],
		[316.0, 357.0, 59.72, 59.00, 10],
	]
	for uci in range(upper_cliff_arcs.size()):
		var ua: Array = upper_cliff_arcs[uci] as Array
		_add_curved_retaining_wall_arc(g, "UpperRetain_%d" % uci, MID_Y - 0.08, UPPER_Y - 0.06, float(ua[2]), 0.85, float(ua[0]), float(ua[1]), int(ua[4]), "stone_foundation", true)
		var b_a0: float = float(ua[0]) + (0.8 if uci == 5 else 0.0)
		var b_a1: float = float(ua[1]) - (0.8 if (uci == 4 or uci == 9) else 0.0)
		_add_curbed_balustrade_arc(g, "UpperBal_%d" % uci, UPPER_Y, float(ua[3]), b_a0, b_a1, int(ua[4]), 1.05)

	# Close Bastion Lobe radial transitions cleanly (+6, +27, +156, +178 deg), trimmed clear of decks & retaining walls
	for rstep in [
		["GuildLobeW", 6.0, 59.72, 64.60, -1.0],
		["GuildLobeE", 27.0, 59.72, 64.60, 1.0],
		["ManorLobeS", 156.0, 59.72, 63.40, -1.0],
		["ManorLobeN", 178.0, 59.72, 63.40, 1.0],
	]:
		var rs: Array = rstep as Array
		var ang_d: float = float(rs[1])
		var p_a: Vector2 = _polar_xz(float(rs[2]), ang_d)
		var p_b: Vector2 = _polar_xz(float(rs[3]), ang_d)
		var b_a: Vector2 = _polar_xz(59.10, ang_d)
		var lobe_deck_r: float = GUILD_LOBE_R if float(rs[3]) > 64.0 else MANOR_LOBE_R
		var b_b: Vector2 = _polar_xz(lobe_deck_r - 0.25, ang_d)
		var mid_xz: Vector2 = (p_a + p_b) * 0.5
		var span_l: float = float(rs[3]) - float(rs[2])
		var lobe_wall_bot: float = MID_Y - 0.08
		var lobe_wall_top: float = UPPER_Y - 0.10
		_mats.add_solid_prop_box(g, str(rs[0]) + "_Wall", Vector3(mid_xz.x, (lobe_wall_bot + lobe_wall_top) * 0.5, mid_xz.y), Vector3(span_l, lobe_wall_top - lobe_wall_bot, 0.78), Vector3(0.0, -ang_d, 0.0), "stone_foundation", 3.6, Color.WHITE, LAYER_SOLID, true)
		_add_linear_balustrade(g, str(rs[0]) + "_Bal", Vector3(b_a.x, UPPER_Y, b_a.y), Vector3(b_b.x, UPPER_Y, b_b.y), 1.05)

	# Lush 3D cliff vines hugging the carved 9m stone retaining cliff directly (removed flat dark brown strata slabs)
	for uv_idx in range(7):
		var vine_specs: Array = [
			[ 19.5, 65.10],
			[ 75.0, 60.22],
			[105.0, 60.22],
			[170.0, 63.90],
			[217.0, 60.22],
			[251.0, 60.22],
			[295.0, 60.22],
		]
		var vs: Array = vine_specs[uv_idx] as Array
		var vang: float = float(vs[0])
		var vrad: float = float(vs[1])
		var vn: Node3D = R28Trees.add_3d_cliff_vine(g, _mats, "UpperCliffVine_%d" % uv_idx, _polar_v3(vrad, vang, UPPER_Y - 0.35), Vector3(1.15, 1.25, 1.0), 90.0 - vang)
		_upgrade_foliage_to_r29_low_sway(vn)

	# 4 Multi-Directional Mid-to-Upper 2-Flight Stairs (+9m r=76 -> mid +13.5m r=68 -> +18m r=59.16), vaulted over +9m ring boulevard
	_build_two_flight_radial_stair(g, "MidToUpperStair_SE",   56.0, 76.0, MID_Y, 68.0, 13.5, 59.16, UPPER_Y, 6.0, 12, MID_Y, true)
	_build_two_flight_radial_stair(g, "MidToUpperStair_SW",  114.0, 76.0, MID_Y, 68.0, 13.5, 59.16, UPPER_Y, 6.0, 12, MID_Y, true)
	_build_two_flight_radial_stair(g, "MidToUpperStair_NE",  -48.0, 76.0, MID_Y, 68.0, 13.5, 59.16, UPPER_Y, 5.4, 12, MID_Y, true)
	_build_two_flight_radial_stair(g, "MidToUpperStair_NW", -132.0, 76.0, MID_Y, 68.0, 13.5, 59.16, UPPER_Y, 5.4, 12, MID_Y, true)


func _build_upper_fountain_plaza(parent: Node3D) -> void:
	var g: Node3D = Node3D.new()
	g.name = "Plaza_CentralWindbellFountain"
	g.position = FOUNTAIN_POS
	parent.add_child(g)

	_mats.add_solid_cylinder(g, "FountainBasinFloor", Vector3(0.0, -0.14, 0.0), 2.55, 0.24, "water_stone_moss", 8, 2.2, Color(0.36, 0.44, 0.48), LAYER_SOLID, true)
	var wall_r: float = 2.45
	var seg_w: float = 2.0 * wall_r * tan(PI / 8.0) - 0.04
	for i in range(8):
		var ang_deg: float = float(i) * 45.0
		var pos_xz: Vector2 = _polar_xz(wall_r, ang_deg)
		var yaw_t: float = -ang_deg + 90.0
		_mats.add_solid_prop_box(g, "FountainWall_%d" % i, Vector3(pos_xz.x, 0.25, pos_xz.y), Vector3(seg_w, 0.66, 0.40), Vector3(0.0, yaw_t, 0.0), "stone_foundation", 2.2, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(g, "FountainCoping_%d" % i, Vector3(pos_xz.x, 0.66, pos_xz.y), Vector3(seg_w - 0.08, 0.16, 0.48), Vector3(0.0, yaw_t, 0.0), "plaza_flagstone", 2.0, Color(1.03, 1.0, 0.94), LAYER_SOLID, true)

	_mats.add_solid_cylinder(g, "FountainPlinth", Vector3(0.0, 0.10, 0.0), 0.78, 0.56, "stone_foundation", 8, 2.0, Color(0.92, 0.94, 0.96), LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "FountainPedestal", Vector3(0.0, 0.66, 0.0), 0.56, 1.02, "stone_foundation", 8, 2.0, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "FountainMidBowl", Vector3(0.0, 1.68, 0.0), 1.12, 0.24, "plaza_flagstone", 10, 2.0, Color(0.96, 0.93, 0.88), LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "FountainUpperShaft", Vector3(0.0, 1.92, 0.0), 0.34, 0.82, "stone_foundation", 8, 1.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "FountainTopBowl", Vector3(0.0, 2.74, 0.0), 0.58, 0.18, "plaza_flagstone", 10, 1.5, Color(0.96, 0.93, 0.88), LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "FountainBronzeBase", Vector3(0.0, 2.86, 0.0), 0.14, 0.24, "wood_oak_furniture", 10, 0.6, Color(1.24, 0.96, 0.44), LAYER_SOLID, true)

	var spire_mesh: ArrayMesh = R27Props3D._get_lathe_mesh(
		_mats,
		[
			Vector2(0.11, 0.00), Vector2(0.075, 0.12), Vector2(0.20, 0.17),
			Vector2(0.17, 0.23), Vector2(0.10, 0.31), Vector2(0.052, 0.37),
			Vector2(0.036, 0.49), Vector2(0.020, 0.58), Vector2(0.042, 0.62), Vector2(0.008, 0.66)
		],
		12, "wood_oak_furniture", 0.6, Color(1.34, 1.08, 0.52), 0.06, true, true
	)
	R27Props3D._spawn_mesh(g, _mats, "Spire_FountainFinial", spire_mesh, Vector3(0.0, 3.06, 0.0), Vector3.ZERO, true, false)

	for bi in range(4):
		var ba: float = float(bi) * 90.0 + 45.0
		_add_hanging_windbell(g, "FountainBell_%d" % bi, _polar_v3(0.95, ba, 1.66), float(bi) * 1.4, 0.78)

	_add_water_disc(g, "FountainWaterMain", Vector3(0.0, 0.54, 0.0), 2.25, 16, true, Vector2(0.0, 1.0), 22.0, 0.12, 0.94)
	_add_water_disc(g, "FountainWaterMid", Vector3(0.0, 1.94, 0.0), 0.94, 16, true, Vector2(0.0, 1.0), 24.0, 0.12, 0.94)
	_add_water_disc(g, "FountainWaterTop", Vector3(0.0, 2.94, 0.0), 0.42, 12, true, Vector2(0.0, 1.0), 24.0, 0.14, 0.94)
	_add_fountain_particles(g, Vector3(0.0, 3.72, 0.0))
	_record_audit("landmark_windbell_fountain", "landmark", FOUNTAIN_POS, Vector3(5.2, 3.6, 5.2), UPPER_Y, g)

	# 4 curved benches framing Fountain (open directly north for Morris & spawn sightline!)
	for qi in range(4):
		var center_ang: float = 45.0 + float(qi) * 90.0
		var b_node: Node3D = Node3D.new()
		b_node.name = "PlazaCurvedBench_%d" % qi
		g.add_child(b_node)
		for si in range(-1, 2):
			var sa: float = center_ang + float(si) * 19.0
			var pos_s: Vector3 = _polar_v3(5.4, sa, 0.0)
			var yaw_in: float = rad_to_deg(atan2(-pos_s.x, -pos_s.z))
			_mats.add_solid_prop_box(b_node, "SegLegL_%d" % (si + 1), pos_s + Vector3(0.0, 0.15, 0.0), Vector3(1.36, 0.42, 0.48), Vector3(0.0, yaw_in, 0.0), "stone_foundation", 1.8, Color.WHITE, LAYER_SOLID, true)
			_mats.add_solid_prop_box(b_node, "SegSeat_%d" % (si + 1), pos_s + Vector3(0.0, 0.43, 0.0), Vector3(1.44, 0.14, 0.60), Vector3(0.0, yaw_in, 0.0), "wood_oak_furniture", 2.0, Color(0.98, 0.92, 0.84), LAYER_SOLID, true)
			var back_off: Vector3 = -Vector3(sin(deg_to_rad(yaw_in)), 0.0, cos(deg_to_rad(yaw_in))) * 0.18
			_mats.add_solid_prop_box(b_node, "SegBack_%d" % (si + 1), pos_s + back_off + Vector3(0.0, 0.68, 0.0), Vector3(1.40, 0.44, 0.14), Vector3(0.0, yaw_in, 0.0), "stone_foundation", 1.8, Color(0.94, 0.90, 0.86), LAYER_SOLID, true)
		_record_audit("prop_plaza_bench_%d" % qi, "prop", FOUNTAIN_POS + _polar_v3(5.4, center_ang, 0.0), Vector3(2.8, 0.90, 1.4), UPPER_Y, b_node)

	for qi in range(4):
		var ang: float = 45.0 + float(qi) * 90.0
		_add_flower_planter(g, "PlazaPlanter_%d" % qi, _polar_v3(8.2, ang, 0.0), Vector2(2.1, 1.15), -ang + 90.0)
		var l_ang: float = ang + 14.0
		_add_streetlamp(g, "PlazaLamp_%d" % qi, _polar_v3(8.6, l_ang, 0.0), -l_ang + 90.0, true, 1.35, 11.5, float(qi) * 1.4)

	_pigeon_anchors = [
		FOUNTAIN_POS + Vector3(-3.4, 0.0, -3.2),
		FOUNTAIN_POS + Vector3( 3.4, 0.0, -3.0),
		FOUNTAIN_POS + Vector3(-3.8, 0.0,  2.8),
		FOUNTAIN_POS + Vector3( 3.6, 0.0,  3.1),
		FOUNTAIN_POS + Vector3( 1.9, 0.0,  6.1),
		FOUNTAIN_POS + Vector3(-2.3, 0.0,  6.3),
	]


# ---------------------------------------------------------------------------
# 3. TIER 1 — MID COMMERCIAL ARCADE RING (+9.0m, r = 60..92m, Gate, Arena, Curtain Wall)
# ---------------------------------------------------------------------------
func _build_tier1_mid_ring() -> void:
	var g: Node3D = _make_group("Tier1_MidCommercialRing")

	# A. Inner Verge (r = 60.04..65.56m, excluded under Guild/Manor lobes and Waterfall Canal +135.2..+140.8 deg)
	var mid_inner_arcs: Array = [
		[ -3.00,   5.80, "MidInner_E0", "grass_terrace_wheat", Color(0.98, 1.02, 0.94)],
		[ 27.20,  51.42, "MidInner_SE1", "grass_terrace_wheat", Color(0.98, 1.02, 0.94)],
		[ 51.50,  60.50, "MidInner_StairSE", "plaza_flagstone", Color(1.03, 1.00, 0.95)],
		[ 60.58, 109.42, "MidInner_S", "grass_terrace_wheat", Color(0.98, 1.02, 0.94)],
		[109.50, 118.50, "MidInner_StairSW", "plaza_flagstone", Color(1.03, 1.00, 0.95)],
		[118.58, 132.92, "MidInner_SW2", "grass_terrace_wheat", Color(0.98, 1.02, 0.94)],
		[133.00, 134.78, "MidInner_GorgeRimE", "water_stone_moss", Color(0.84, 0.88, 0.86)],
		[141.22, 142.92, "MidInner_GorgeRimW", "water_stone_moss", Color(0.84, 0.88, 0.86)],
		[143.00, 155.80, "MidInner_WSW", "grass_terrace_wheat", Color(0.98, 1.02, 0.94)],
		[178.20, 223.92, "MidInner_WNW", "grass_terrace_wheat", Color(0.98, 1.02, 0.94)],
		[224.00, 232.00, "MidInner_StairNW", "plaza_flagstone", Color(1.03, 1.00, 0.95)],
		[232.08, 307.92, "MidInner_N", "grass_terrace_wheat", Color(0.98, 1.02, 0.94)],
		[308.00, 316.00, "MidInner_StairNE", "plaza_flagstone", Color(1.03, 1.00, 0.95)],
		[316.08, 356.92, "MidInner_NE", "grass_terrace_wheat", Color(0.98, 1.02, 0.94)],
	]
	for mi in mid_inner_arcs:
		var ma: Array = mi as Array
		var segs: int = maxi(3, int(ceil((float(ma[1]) - float(ma[0])) / 6.0)))
		_mats.add_annulus_sector(g, "Mid_Deck_" + str(ma[2]), MID_Y, 60.04, 65.56, 9.15, float(ma[0]), float(ma[1]), segs, str(ma[3]), 4.2, ma[4] as Color, true, LAYER_WALKABLE, false)

	# Narrow apron sectors cleanly outside UpperRetain_1/6 Buttresses (65.315 / 64.115) & Mid_Road (65.60)
	_mats.add_annulus_sector(g, "Mid_Deck_GuildLobeApron", MID_Y, 65.38, 65.56, 9.15, 5.88, 27.12, 6, "grass_terrace_wheat", 4.2, Color(0.98, 1.02, 0.94), true, LAYER_WALKABLE, false)
	_mats.add_annulus_sector(g, "Mid_Deck_ManorLobeApron", MID_Y, 64.18, 65.56, 9.15, 155.88, 178.12, 6, "grass_terrace_wheat", 4.2, Color(0.98, 1.02, 0.94), true, LAYER_WALKABLE, false)

	# B. 360-deg Mid-Ring Circular Boulevard (cobble_street +0.025m, r = 65.60..68.90m, clear of ALL 4 mid buildings!)
	_mats.add_annulus_sector(g, "Mid_Road_RingA", MID_Y + 0.025, 65.60, 68.90, 9.25, -219.12, 135.12, 56, "cobble_street", 3.8, Color(0.98, 0.96, 0.94), true, LAYER_WALKABLE, true)

	# C. Outer Mid-Ring District Wedges (r = 68.94..91.74m, clear of CurtainWall/HarborCliff; HarborStair_E/S recessed!)
	var mid_outer_wedges: Array = [
		[  7.00,  23.00, 91.74, 0.0,   9.15, "plaza_flagstone",     "AlchemyPad",         Color(1.03, 1.00, 0.95)],
		[ 23.08,  40.42, 91.74, 0.0,   9.15, "grass_terrace_wheat", "Lawn_SE",            Color(0.98, 1.02, 0.94)],
		[ 40.50,  47.50, 87.92, 0.025, 9.25, "cobble_street",       "HarborStairE_Slot",  Color.WHITE],
		[ 47.58,  51.92, 91.74, 0.0,   9.15, "grass_terrace_wheat", "Lawn_SSE1",          Color(0.98, 1.02, 0.94)],
		[ 52.00,  60.00, 91.74, 0.0,   9.15, "plaza_flagstone",     "StairSE_Apron",      Color(1.03, 1.00, 0.95)],
		[ 60.08,  72.92, 91.74, 0.0,   9.15, "grass_terrace_wheat", "Lawn_SSE2",          Color(0.98, 1.02, 0.94)],
		[ 73.00,  89.00, 91.74, 0.0,   9.15, "plaza_flagstone",     "BakeryPad",          Color(1.03, 1.00, 0.95)],
		[ 89.08,  92.12, 91.74, 0.0,   9.15, "grass_terrace_wheat", "Lawn_S_Mid",         Color(0.98, 1.02, 0.94)],
		[ 92.20,  99.80, 85.42, 0.025, 9.25, "cobble_street",       "HarborStairS_Slot",  Color.WHITE],
		[ 99.88, 109.92, 91.74, 0.0,   9.15, "grass_terrace_wheat", "Lawn_SSW1",          Color(0.98, 1.02, 0.94)],
		[110.00, 118.00, 91.74, 0.0,   9.15, "plaza_flagstone",     "StairSW_Apron",      Color(1.03, 1.00, 0.95)],
		[118.08, 132.92, 91.74, 0.0,   9.15, "grass_terrace_wheat", "Lawn_SSW2",          Color(0.98, 1.02, 0.94)],
		[133.00, 134.00, 91.74, 0.0,   9.15, "water_stone_moss",    "GorgeRim_SSW",       Color(0.84, 0.88, 0.86)],
		[142.00, 142.92, 91.74, 0.0,   9.15, "water_stone_moss",    "GorgeRim_WSW",       Color(0.84, 0.88, 0.86)],
		[143.00, 143.92, 91.74, 0.0,   9.15, "grass_terrace_wheat", "Lawn_WSW0",          Color(0.98, 1.02, 0.94)],
		[144.00, 165.00, 91.74, 0.0,   9.15, "plaza_flagstone",     "TavernPad",          Color(1.03, 1.00, 0.95)],
		[165.08, 190.92, 91.74, 0.0,   9.15, "grass_terrace_wheat", "WestPark",           Color(0.98, 1.02, 0.94)],
		[191.00, 207.00, 91.74, 0.0,   9.15, "plaza_flagstone",     "SmithyPad",          Color(1.03, 1.00, 0.95)],
		[207.08, 223.92, 91.74, 0.0,   9.15, "grass_terrace_wheat", "Lawn_WNW1",          Color(0.98, 1.02, 0.94)],
		[224.00, 232.00, 91.74, 0.0,   9.15, "plaza_flagstone",     "StairNW_Apron",      Color(1.03, 1.00, 0.95)],
		[232.08, 263.92, 91.74, 0.0,   9.15, "grass_terrace_wheat", "NorthWestGrove",     Color(0.98, 1.02, 0.94)],
		[264.00, 276.00, 91.74, 0.025, 9.25, "cobble_street",       "NorthGateLane",      Color.WHITE],
		[276.08, 307.92, 91.74, 0.0,   9.15, "grass_terrace_wheat", "NorthEastPark",      Color(0.98, 1.02, 0.94)],
		[308.00, 316.00, 91.74, 0.0,   9.15, "plaza_flagstone",     "StairNE_Apron",      Color(1.03, 1.00, 0.95)],
		[316.08, 330.92, 91.74, 0.0,   9.15, "grass_terrace_wheat", "FlowerBazaarYard",   Color(0.98, 1.02, 0.94)],
		[331.00, 349.00, 91.74, 0.0,   9.15, "plaza_flagstone",     "EastArenaYard",      Color(1.02, 0.99, 0.93)],
		[349.08, 366.92, 91.74, 0.0,   9.15, "grass_terrace_wheat", "EastPark_S",         Color(0.98, 1.02, 0.94)],
	]
	for mw in mid_outer_wedges:
		var wa: Array = mw as Array
		var a0: float = float(wa[0])
		var a1: float = float(wa[1])
		var segs: int = maxi(3, int(ceil((a1 - a0) / 5.5)))
		_mats.add_annulus_sector(g, "Mid_Deck_" + str(wa[6]), MID_Y + float(wa[3]), 68.94, float(wa[2]), float(wa[4]), a0, a1, segs, str(wa[5]), 4.2, wa[7] as Color, true, LAYER_WALKABLE, str(wa[5]) == "cobble_street")

	# East Open Training Arena & Flower Bazaar (+73.0, 9.0, -26.0)
	_build_east_training_arena_and_bazaar(g)

	# North Twin-Tower Stone Gatehouse (0.0, 9.0, -89.5) with TRUE 3D Door
	_build_north_twin_gatehouse(g)

	# Outer 360-deg Curtain Wall (+148..+392 deg) + 6 Round Bastion Watchtowers + 9m Harbor Cliff Wall (+32..+148 deg)
	_build_mid_perimeter_walls_and_harbor_cliff(g)


func _build_east_training_arena_and_bazaar(parent: Node3D) -> void:
	var g: Node3D = Node3D.new()
	g.name = "East_TrainingArenaAndBazaar"
	parent.add_child(g)

	_mats.add_solid_cylinder(g, "Arena_Walk_StepRing", ARENA_POS + Vector3(0.0, -0.12, 0.0), 6.20, 0.21, "curb_stone", 20, 3.6, Color(0.96, 0.94, 0.90), LAYER_WALKABLE, true)
	_mats.add_solid_cylinder(g, "Arena_Walk_SparRing", ARENA_POS + Vector3(0.0, -0.20, 0.0), 5.65, 0.38, "plaza_flagstone", 20, 3.6, Color(1.04, 1.00, 0.92), LAYER_WALKABLE, true)

	for bi in range(3):
		var ba_deg: float = -78.0 + float(bi) * 78.0
		var bp: Vector3 = ARENA_POS + _polar_v3(7.4, ba_deg, 0.0)
		var yaw_in: float = rad_to_deg(atan2(ARENA_POS.x - bp.x, ARENA_POS.z - bp.z))
		var b_holder: Node3D = Node3D.new()
		b_holder.name = "ArenaSpectatorStand_%d" % bi
		b_holder.position = bp
		b_holder.rotation_degrees.y = yaw_in
		g.add_child(b_holder)
		_mats.add_solid_prop_box(b_holder, "Tier1", Vector3(0.0, 0.21, 0.35), Vector3(3.60, 0.54, 0.65), Vector3.ZERO, "stone_foundation", 2.4, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(b_holder, "Tier2", Vector3(0.0, 0.44, -0.32), Vector3(3.60, 1.04, 0.68), Vector3.ZERO, "curb_stone", 2.4, Color(0.95, 0.92, 0.88), LAYER_SOLID, true)
		_record_audit("prop_arena_stand_%d" % bi, "prop", bp, Vector3(3.6, 1.0, 1.4), MID_Y, b_holder)

	for wi in range(2):
		var wang: float = -118.0 if wi == 0 else 118.0
		var wp: Vector3 = ARENA_POS + _polar_v3(7.0, wang, 0.0)
		var wyaw: float = rad_to_deg(atan2(ARENA_POS.x - wp.x, ARENA_POS.z - wp.z))
		var wr: Node3D = Node3D.new()
		wr.name = "ArenaWeaponRack_%d" % wi
		wr.position = wp
		wr.rotation_degrees.y = wyaw
		g.add_child(wr)
		_mats.add_solid_prop_box(wr, "RackBase", Vector3(0.0, 0.09, 0.0), Vector3(1.80, 0.30, 0.56), Vector3.ZERO, "wood_oak_furniture", 1.8, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(wr, "RackPostL", Vector3(-0.78, 0.94, 0.0), Vector3(0.16, 1.48, 0.16), Vector3.ZERO, "timber_beam_dark", 1.5, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(wr, "RackPostR", Vector3( 0.78, 0.94, 0.0), Vector3(0.16, 1.48, 0.16), Vector3.ZERO, "timber_beam_dark", 1.5, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(wr, "RackBar", Vector3(0.0, 1.52, 0.0), Vector3(1.80, 0.16, 0.24), Vector3.ZERO, "timber_beam_dark", 1.5, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(wr, "RackMidBar", Vector3(0.0, 0.76, 0.0), Vector3(1.44, 0.16, 0.24), Vector3.ZERO, "timber_beam_dark", 1.5, Color.WHITE, LAYER_SOLID, true)
		for si in range(3):
			_mats.add_solid_prop_box(wr, "Blade_%d" % si, Vector3(-0.42 + float(si) * 0.42, 0.85, 0.10), Vector3(0.10, 1.24, 0.06), Vector3.ZERO, "curb_stone", 1.0, Color(0.86, 0.90, 0.96), LAYER_SOLID, true)
		_record_audit("prop_arena_rack_%d" % wi, "prop", wp, Vector3(1.8, 1.6, 0.6), MID_Y, wr)

	for di in range(3):
		var dang: float = -34.0 + float(di) * 34.0
		var dp: Vector3 = ARENA_POS + _polar_v3(4.6, dang, 0.18)
		var dyaw: float = rad_to_deg(atan2(ARENA_POS.x - dp.x, ARENA_POS.z - dp.z))
		var dm: Node3D = Node3D.new()
		dm.name = "ArenaDummy_%d" % di
		dm.position = dp
		dm.rotation_degrees.y = dyaw
		g.add_child(dm)
		_mats.add_solid_cylinder(dm, "DummyPost", Vector3(0.0, -0.04, 0.0), 0.12, 1.46, "timber_beam_dark", 8, 1.4, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(dm, "DummyTorso", Vector3(0.0, 1.15, 0.0), Vector3(0.56, 0.76, 0.42), Vector3.ZERO, "plaster_warm_ochre", 1.2, Color(1.04, 0.92, 0.62), LAYER_SOLID, true)
		_mats.add_solid_prop_box(dm, "DummyArmBar", Vector3(0.0, 1.28, 0.0), Vector3(1.16, 0.14, 0.14), Vector3.ZERO, "timber_beam_dark", 1.2, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(dm, "DummyHead", Vector3(0.0, 1.72, 0.0), Vector3(0.32, 0.34, 0.32), Vector3.ZERO, "plaster_warm_ochre", 1.0, Color(1.04, 0.92, 0.62), LAYER_SOLID, true)
		_record_audit("prop_arena_dummy_%d" % di, "prop", dp, Vector3(1.16, 1.9, 0.42), MID_Y + 0.18, dm)

	# 2 Festive Open Flower Bazaar Stalls cleanly north of the sparring ring
	for bz in [
		["FlowerBazaar_S", ARENA_POS + Vector3(0.5, 0.0, -10.8), 165.0, "awning_red_cream"],
		["FlowerBazaar_N", ARENA_POS + Vector3(5.2, 0.0, -15.2), -160.0, "awning_teal_gold"],
	]:
		var ba: Array = bz as Array
		_build_open_market_canopy(g, str(ba[0]), ba[1] as Vector3, float(ba[2]), str(ba[3]), false)

	_add_streetlamp(g, "ArenaLamp_NW", ARENA_POS + Vector3(-5.8, 0.0, -5.8), 45.0, true, 1.35, 11.0, 0.2)
	_add_streetlamp(g, "ArenaLamp_SW", ARENA_POS + Vector3(-5.8, 0.0,  5.8), 135.0, true, 1.35, 11.0, 1.8)
	_record_audit("landmark_east_arena", "landmark", ARENA_POS + Vector3(7.4, 0.0, 0.0), Vector3(12.5, 1.8, 12.5), MID_Y, g)


func _build_open_market_canopy(parent: Node3D, cname: String, pos: Vector3, yaw_deg: float, awning_tex: String, fish_style: bool) -> void:
	var c: Node3D = Node3D.new()
	c.name = cname
	c.position = pos
	c.rotation_degrees.y = yaw_deg
	parent.add_child(c)

	var half_w: float = 2.05 if fish_style else 1.55
	var half_d: float = 1.30 if fish_style else 1.05
	for px_v in [-half_w, half_w]:
		var px: float = float(px_v)
		for pz_v in [-half_d, half_d]:
			var pz: float = float(pz_v)
			_mats.add_solid_cylinder(c, "Post_%.1f_%.1f" % [px, pz], Vector3(px, -0.06, pz), 0.11, 2.80, "timber_beam_dark", 8, 1.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(c, "StallCounter", Vector3(0.0, 0.42, 0.34), Vector3(half_w * 1.72, 0.96, 0.84), Vector3.ZERO, "wood_oak_furniture", 2.0, Color.WHITE, LAYER_SOLID, true)
	if fish_style:
		_mats.add_solid_prop_box(c, "FishTrayL", Vector3(-0.90, 1.04, 0.34), Vector3(0.90, 0.28, 0.62), Vector3.ZERO, "curb_stone", 1.2, Color(0.86, 0.95, 1.02), LAYER_SOLID, true)
		_mats.add_solid_prop_box(c, "FishTrayR", Vector3( 0.90, 1.04, 0.34), Vector3(0.90, 0.28, 0.62), Vector3.ZERO, "market_fruit_crates", 1.2, Color(0.92, 0.88, 0.78), LAYER_SOLID, true)
		_add_r30_barrel(c, "FishBarrelL", Vector3(-half_w - 0.55, 0.0, 0.30), 0.95, 12.0)
		_add_r30_barrel(c, "FishBarrelR", Vector3( half_w + 0.55, 0.0, -0.25), 0.92, -18.0)
	else:
		_mats.add_solid_prop_box(c, "CrateL", Vector3(-0.75, 1.06, 0.32), Vector3(0.68, 0.32, 0.56), Vector3.ZERO, "market_fruit_crates", 1.2, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(c, "CrateR", Vector3( 0.75, 1.06, 0.32), Vector3(0.68, 0.32, 0.56), Vector3.ZERO, "market_fruit_crates", 1.2, Color(1.04, 0.96, 0.88), LAYER_SOLID, true)
		var sn: Node3D = R28Trees.add_3d_shrub_flowers(c, _mats, "StallBlooms", Vector3(0.0, 0.92, 0.32), 0.72, Color(1.12, 0.72, 0.82), 15.0)
		_upgrade_foliage_to_r29_low_sway(sn)

	_mats.add_solid_prop_box(c, "CanopyRoof", Vector3(0.0, 2.90, 0.0), Vector3(half_w * 2.35, 0.14, half_d * 2.45), Vector3(14.0, 0.0, 0.0), awning_tex, 2.0, Color.WHITE, LAYER_SOLID, true)
	var stall_wpos: Vector3 = _node_world_xf(c).origin
	_record_audit("stall_" + cname.to_lower(), "stall", stall_wpos, Vector3(half_w * 2.2, 3.0, half_d * 2.2), stall_wpos.y, c)


func _add_r30_barrel(parent: Node3D, bname: String, pos: Vector3, sc: float, yaw_deg: float) -> void:
	var g: Node3D = Node3D.new()
	g.name = bname
	g.position = pos
	g.rotation_degrees.y = yaw_deg
	g.scale = Vector3.ONE * sc
	parent.add_child(g)
	_mats.add_solid_cylinder(g, "Staves", Vector3(0.0, -0.02, 0.0), 0.38, 0.96, "wood_oak_furniture", 10, 1.5, Color(0.90, 0.78, 0.64), LAYER_SOLID, true)
	for hy_v in [0.18, 0.78]:
		var hy: float = float(hy_v)
		_mats.add_solid_cylinder(g, "Hoop_%.2f" % hy, Vector3(0.0, hy, 0.0), 0.425, 0.08, "curb_stone", 10, 1.0, Color(0.24, 0.26, 0.30), LAYER_SOLID, true)


func _build_north_twin_gatehouse(parent: Node3D) -> void:
	var g: Node3D = Node3D.new()
	g.name = "North_TwinTowerGatehouse"
	parent.add_child(g)
	var gp: Vector3 = NORTH_GATE_POS

	for sgn_v in [-1.0, 1.0]:
		var sgn: float = float(sgn_v)
		var tpos: Vector3 = gp + Vector3(sgn * 6.2, 0.0, 0.0)
		var tname: String = "NorthGateTowerL" if sgn < 0.0 else "NorthGateTowerR"
		_mats.add_solid_cylinder(g, tname + "_Plinth", tpos + Vector3(0.0, -0.10, 0.0), 2.85, 1.12, "curb_stone", 12, 3.2, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_cylinder(g, tname + "_Body", tpos + Vector3(0.0, 1.02, 0.0), 2.45, 7.60, "stone_foundation", 12, 3.5, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_cylinder(g, tname + "_Corbel", tpos + Vector3(0.0, 8.62, 0.0), 2.75, 0.60, "curb_stone", 12, 2.8, Color(0.98, 0.95, 0.90), LAYER_SOLID, true)
		for mi in range(8):
			var ma: float = float(mi) * TAU / 8.0
			var m_pos: Vector3 = tpos + Vector3(cos(ma) * 2.38, 9.57, sin(ma) * 2.38)
			_mats.add_solid_prop_box(g, "%s_Merlon_%d" % [tname, mi], m_pos, Vector3(0.68, 0.72, 0.44), Vector3(0.0, -rad_to_deg(ma) + 90.0, 0.0), "stone_foundation", 1.8, Color.WHITE, LAYER_SOLID, true)
		var ct: int = g.get_child_count()
		R27Props3D.add_3d_conical_turret(g, _mats, tname + "_Turret", tpos + Vector3(0.0, 9.25, 0.0), Vector3(1.18, 1.05, 1.18), 22.5, "roof_slate_blue", Color(0.90, 0.95, 1.0))
		for ci in range(ct, g.get_child_count()):
			_rename_child_meshes_prefix(g.get_child(ci), "Roof_")
		var cb: int = g.get_child_count()
		R30Kit.add_pennant_banner(g, _mats, tname + "_Banner", tpos + Vector3(0.0, 4.90, 2.58), 0.90, 2.05, 0.0, "crimson_gold", true)
		for ci in range(cb, g.get_child_count()):
			_rename_child_meshes_prefix(g.get_child(ci), "Banner_")

	# Stone gate piers + arch lintel + battlements + TRUE 3D Heavy Gate Doors (ZERO flat tiled doors!)
	_mats.add_solid_prop_box(g, "NorthGatePierL", gp + Vector3(-3.45, 2.53, 0.0), Vector3(0.72, 5.18, 2.60), Vector3.ZERO, "curb_stone", 2.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "NorthGatePierR", gp + Vector3( 3.45, 2.53, 0.0), Vector3(0.72, 5.18, 2.60), Vector3.ZERO, "curb_stone", 2.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "NorthGateArchLintel", gp + Vector3(0.0, 6.16, 0.0), Vector3(7.60, 2.08, 2.80), Vector3.ZERO, "stone_foundation", 3.5, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "NorthGateArchCap", gp + Vector3(0.0, 7.36, 0.0), Vector3(7.80, 0.32, 3.10), Vector3.ZERO, "curb_stone", 3.0, Color.WHITE, LAYER_SOLID, true)
	for gmi in range(5):
		var gx: float = lerpf(-2.8, 2.8, float(gmi) / 4.0)
		_mats.add_solid_prop_box(g, "NorthGateMerlon_%d" % gmi, gp + Vector3(gx, 7.82, 1.18), Vector3(0.76, 0.72, 0.44), Vector3.ZERO, "stone_foundation", 1.8, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(g, "NorthGateMerlonBack_%d" % gmi, gp + Vector3(gx, 7.82, -1.18), Vector3(0.76, 0.72, 0.44), Vector3.ZERO, "stone_foundation", 1.8, Color.WHITE, LAYER_SOLID, true)

	R30Kit.build_3d_static_door(g, _mats, "NorthGate3DDoor", gp + Vector3(0.0, 0.0, -0.96), 6.24, 4.60, 0.0, "smithy", true)
	_add_hanging_windbell(g, "NorthGateCenterBell", gp + Vector3(0.0, 5.10, 1.10), 0.7, 1.35)
	_record_audit("landmark_north_gate_l", "landmark", gp + Vector3(-6.2, 0.0, 0.0), Vector3(5.7, 12.2, 5.7), MID_Y, g)
	_record_audit("landmark_north_gate_r", "landmark", gp + Vector3( 6.2, 0.0, 0.0), Vector3(5.7, 12.2, 5.7), MID_Y, g)


func _build_mid_perimeter_walls_and_harbor_cliff(parent: Node3D) -> void:
	var g: Node3D = Node3D.new()
	g.name = "Perimeter_CurtainWallsAndHarborCliff"
	parent.add_child(g)

	# 6 Round Bastion Watchtowers on W/N/E curtain wall (r = 91.2m) + 2 Harbor Sea-Fort Towers (+32, +148 deg)
	var watchtower_angs: Array[float] = [175.0, 215.0, 242.0, 298.0, 325.0, 357.0]
	for wi in range(watchtower_angs.size()):
		var wang: float = watchtower_angs[wi]
		_build_round_bastion_tower(g, "CurtainBastion_%d" % wi, _polar_v3(91.2, wang, MID_Y), 3.15, 8.6, "roof_slate_blue", Color(0.90, 0.95, 1.0))

	# Outer 360-deg Curtain Wall segments cleanly spanning between Watchtowers & North Gatehouse (-90 = +270 deg)
	var curtain_arcs: Array = [
		[149.8, 171.6,  6],
		[178.4, 211.6,  8],
		[218.4, 238.6,  5],
		[245.4, 263.6,  5],
		[276.4, 294.6,  5],
		[301.4, 321.6,  5],
		[328.4, 353.6,  6],
		[360.4, 390.2,  8],
	]
	for ci in range(curtain_arcs.size()):
		var ca: Array = curtain_arcs[ci] as Array
		_build_crenellated_wall_arc(g, "CurtainWall_%d" % ci, MID_Y, 91.2, 1.45, 5.2, float(ca[0]), float(ca[1]), int(ca[2]))

	# 2 Harbor Sea-Fort Bastion Towers flanking +32 deg and +148 deg (rising from 0m Harbor up past +9m!)
	for sf in [
		["HarborSeaFort_E", _polar_v3(92.4,  32.0, HARBOR_Y)],
		["HarborSeaFort_W", _polar_v3(92.4, 148.0, HARBOR_Y)],
	]:
		var fa: Array = sf as Array
		_build_round_bastion_tower(g, str(fa[0]), fa[1] as Vector3, 3.30, 14.6, "roof_terracotta", Color(1.0, 0.94, 0.88))

	# 9.0m-tall Harbor Cliff Wall along southern crescent (+32..+148 deg, r = 91.5m, Y = 0..+9m)
	# Leaves clean openings for HarborStair_E (+39.8..+48.2), HarborStair_S (+91.5..+100.5), Waterfall Drop 3 (+134.0..+142.0)
	var harbor_cliff_arcs: Array = [
		[ 33.8,  39.8,  3],
		[ 48.2,  91.5, 12],
		[100.5, 134.0, 10],
		[142.0, 146.2,  2],
	]
	for hi in range(harbor_cliff_arcs.size()):
		var ha: Array = harbor_cliff_arcs[hi] as Array
		_add_curved_retaining_wall_arc(g, "HarborCliffWall_%d" % hi, HARBOR_Y - 0.10, MID_Y - 0.06, 91.55, 0.88, float(ha[0]), float(ha[1]), int(ha[2]), "water_stone_moss", true)
		_add_curbed_balustrade_arc(g, "HarborUpperBal_%d" % hi, MID_Y, 91.42, float(ha[0]), float(ha[1]), int(ha[2]), 1.05)

	# Close radial harbor stair notch walls (HarborStair_E r=88..91.0m, HarborStair_S r=85.5..91.0m)
	for notch_spec in [
		["HarborNotchE_L", 40.4, 87.9, 91.0],
		["HarborNotchE_R", 47.6, 87.9, 91.0],
		["HarborNotchS_L", 92.1, 85.4, 91.0],
		["HarborNotchS_R", 99.9, 85.4, 91.0],
	]:
		var ns: Array = notch_spec as Array
		var ang_d: float = float(ns[1])
		var p_a: Vector2 = _polar_xz(float(ns[2]), ang_d)
		var p_b: Vector2 = _polar_xz(float(ns[3]), ang_d)
		var p_bal_b: Vector2 = _polar_xz(float(ns[3]) + 0.42, ang_d)
		var mid_xz: Vector2 = (p_a + p_b) * 0.5
		_mats.add_solid_prop_box(g, str(ns[0]) + "_Retain", Vector3(mid_xz.x, (HARBOR_Y + MID_Y - 0.16) * 0.5, mid_xz.y), Vector3(float(ns[3]) - float(ns[2]), 9.0, 0.78), Vector3(0.0, -ang_d, 0.0), "water_stone_moss", 3.6, Color.WHITE, LAYER_SOLID, true)
		_add_linear_balustrade(g, str(ns[0]) + "_Bal", Vector3(p_a.x, MID_Y, p_a.y), Vector3(p_bal_b.x, MID_Y, p_bal_b.y), 1.05)

	# Hanging 3D cliff vines hugging the carved 9m Harbor Cliff Wall directly (removed flat dark brown strata slabs)
	var h_vine_angs: Array[float] = [58.5, 86.5, 122.5]
	for hvi in range(h_vine_angs.size()):
		var vang: float = h_vine_angs[hvi]
		var vn: Node3D = R28Trees.add_3d_cliff_vine(g, _mats, "HarborCliffVine_%d" % hvi, _polar_v3(92.06, vang, MID_Y - 0.35), Vector3(1.15, 1.25, 1.0), 90.0 - vang)
		_upgrade_foliage_to_r29_low_sway(vn)


func _build_crenellated_wall_arc(parent: Node3D, prefix: String, base_y: float, radius: float, thickness: float, height: float, ang0_deg: float, ang1_deg: float, segs: int) -> void:
	var n_segs: int = maxi(1, segs)
	var span: float = ang1_deg - ang0_deg
	var d_ang: float = span / float(n_segs)
	var chord_in: float = 2.0 * (radius - thickness * 0.58) * sin(deg_to_rad(absf(d_ang) * 0.5)) - 0.14
	var seg_len: float = maxf(0.48, chord_in)
	var cy: float = base_y - 0.08 + (height + 0.08) * 0.5
	var top_y: float = base_y + height

	for si in range(n_segs):
		var a_mid: float = ang0_deg + (float(si) + 0.5) * d_ang
		var p_xz: Vector2 = _polar_xz(radius, a_mid)
		var yaw_t: float = -a_mid + 90.0
		_mats.add_solid_prop_box(parent, "%s_Seg_%d" % [prefix, si], Vector3(p_xz.x, cy, p_xz.y), Vector3(seg_len, height + 0.08, thickness), Vector3(0.0, yaw_t, 0.0), "stone_foundation", 3.8, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(parent, "%s_Cap_%d" % [prefix, si], Vector3(p_xz.x, top_y + 0.08, p_xz.y), Vector3(seg_len + 0.08, 0.24, thickness + 0.16), Vector3(0.0, yaw_t, 0.0), "curb_stone", 3.2, Color(0.98, 0.95, 0.90), LAYER_SOLID, true)

		for m_off_v in [-seg_len * 0.25, seg_len * 0.25]:
			var m_off: float = float(m_off_v)
			var tang: Vector3 = Vector3(cos(deg_to_rad(yaw_t)), 0.0, -sin(deg_to_rad(yaw_t)))
			var m_pos: Vector3 = Vector3(p_xz.x, top_y + 0.52, p_xz.y) + tang * m_off
			_mats.add_solid_prop_box(parent, "%s_Merlon_%d_%.1f" % [prefix, si, m_off], m_pos, Vector3(minf(0.85, seg_len * 0.38), 0.72, thickness * 0.42), Vector3(0.0, yaw_t, 0.0), "stone_foundation", 2.0, Color.WHITE, LAYER_SOLID, true)

		if si % 2 == 0:
			var p_j: Vector2 = _polar_xz(radius, ang0_deg + float(si) * d_ang)
			var yaw_j: float = -ang0_deg - float(si) * d_ang + 90.0
			_mats.add_solid_prop_box(parent, "%s_Pilaster_%d" % [prefix, si], Vector3(p_j.x, cy, p_j.y), Vector3(0.58, maxf(0.4, height - 0.10), thickness + 0.26), Vector3(0.0, yaw_j, 0.0), "curb_stone", 3.2, Color(0.94, 0.92, 0.88), LAYER_SOLID, true)
			if si % 4 == 0 and height >= 4.0:
				var in_dir: Vector2 = Vector2(-p_xz.x, -p_xz.y).normalized()
				var ban_pos: Vector3 = Vector3(p_xz.x + in_dir.x * (thickness * 0.55 + 0.14), base_y + height * 0.46, p_xz.y + in_dir.y * (thickness * 0.55 + 0.14))
				var cwb: int = parent.get_child_count()
				R30Kit.add_pennant_banner(parent, _mats, "%s_Banner_%d" % [prefix, si], ban_pos, 0.84, 1.65, yaw_t, "crimson_gold", true)
				for ci in range(cwb, parent.get_child_count()):
					_rename_child_meshes_prefix(parent.get_child(ci), "Banner_")

	var audit_ang: float = ang0_deg + (floorf(float(n_segs) * 0.5) + 0.5) * d_ang
	_record_audit(prefix.to_lower(), "landmark", _polar_v3(radius, audit_ang, base_y), Vector3(2.0, height, 2.0), base_y, parent)


func _build_round_bastion_tower(parent: Node3D, tname: String, tpos: Vector3, radius: float, height: float, roof_tex: String, roof_tint: Color) -> void:
	if "HarborSeaFort" in tname:
		var foot_h: float = (tpos.y + 0.02) - (SEABED_Y - 0.20)
		_mats.add_solid_cylinder(parent, tname + "_SeaFooting", Vector3(tpos.x, SEABED_Y - 0.20, tpos.z), radius + 0.48, foot_h, "water_stone_moss", 12, 3.6, Color(0.86, 0.88, 0.90), LAYER_SOLID, true)
		_mats.add_solid_cylinder(parent, tname + "_Plinth", tpos + Vector3(0.0, 0.02, 0.0), radius + 0.42, 1.08, "curb_stone", 12, 3.2, Color.WHITE, LAYER_SOLID, true)
	else:
		_mats.add_solid_cylinder(parent, tname + "_Plinth", tpos + Vector3(0.0, -0.08, 0.0), radius + 0.42, 1.18, "curb_stone", 12, 3.2, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_cylinder(parent, tname + "_Shaft", tpos + Vector3(0.0, 1.10, 0.0), radius, height - 1.10, "stone_foundation", 12, 3.5, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_cylinder(parent, tname + "_Corbel", tpos + Vector3(0.0, height, 0.0), radius + 0.34, 0.52, "curb_stone", 12, 2.8, Color(0.98, 0.95, 0.90), LAYER_SOLID, true)
	for mi in range(8):
		var ma: float = float(mi) * TAU / 8.0
		_mats.add_solid_prop_box(parent, "%s_Merlon_%d" % [tname, mi], tpos + Vector3(cos(ma) * (radius + 0.05), height + 0.84, sin(ma) * (radius + 0.05)), Vector3(0.75, 0.72, 0.44), Vector3(0.0, -rad_to_deg(ma) + 90.0, 0.0), "stone_foundation", 1.8, Color.WHITE, LAYER_SOLID, true)
	var crt: int = parent.get_child_count()
	R27Props3D.add_3d_conical_turret(parent, _mats, tname + "_Turret", tpos + Vector3(0.0, height + 0.55, 0.0), Vector3(radius * 0.48, 1.05, radius * 0.48), 22.5, roof_tex, roof_tint)
	for ci in range(crt, parent.get_child_count()):
		_rename_child_meshes_prefix(parent.get_child(ci), "Roof_")
	_record_audit("landmark_" + tname.to_lower(), "landmark", tpos, Vector3(radius * 2.0, height + 3.0, radius * 2.0), tpos.y, parent)


# ---------------------------------------------------------------------------
# 4. TIER 0 — HARBOR BAY (0.0m, +32..+148 deg), 2 Stairs, Waterwheel Fish Market, Lighthouse, Piers, Ships
# ---------------------------------------------------------------------------
func _build_tier0_harbor_and_skirts() -> void:
	var g: Node3D = _make_group("Tier0_HarborBayAndSkirts")

	# A. Harbor Quay Deck Sectors (Y = 0.0m, r = 92.0..111.96m, thick = 3.85m -> bottom -3.85m; Plunge lagoon +133.5..+142.5 open!)
	var quay_wedges: Array = [
		[ 32.08,  40.42, "HarborQuay_E",       3],
		[ 40.50,  47.50, "HarborQuay_StairE",  3],
		[ 47.58,  92.12, "HarborQuay_Main",   14],
		[ 92.20,  99.80, "HarborQuay_StairS",  3],
		[ 99.88, 133.42, "HarborQuay_West",   10],
		[142.58, 147.92, "HarborQuay_FarW",    2],
	]
	for qw in quay_wedges:
		var qa: Array = qw as Array
		_mats.add_annulus_sector(g, str(qa[2]) + "_Deck", HARBOR_Y, 91.96, 111.96, 3.85, float(qa[0]), float(qa[1]), int(qa[3]), "plaza_flagstone", 4.2, Color(0.99, 0.96, 0.91), true, LAYER_WALKABLE, false)
	_mats.add_annulus_sector(g, "HarborQuay_StairE_NotchFloor_Deck", HARBOR_Y, 87.96, 91.92, 3.85, 40.50, 47.50, 3, "plaza_flagstone", 4.2, Color(0.99, 0.96, 0.91), true, LAYER_WALKABLE, false)
	_mats.add_annulus_sector(g, "HarborQuay_StairS_NotchFloor_Deck", HARBOR_Y, 85.46, 91.92, 3.85, 92.20, 99.80, 3, "plaza_flagstone", 4.2, Color(0.99, 0.96, 0.91), true, LAYER_WALKABLE, false)

	# B. Harbor & W/N/E Coastal Seabed (Y = -3.80m, thick = 0.15m -> bottom -3.95m, flush to r = 154.96m!)
	_mats.add_annulus_sector(g, "HarborSeabed_Bay", SEABED_Y, 112.02, 154.96, 0.15, 32.04, 147.96, 30, "water_stone_moss", 8.0, Color(0.28, 0.36, 0.40), true, LAYER_SOLID, false)
	_mats.add_annulus_sector(g, "HarborSeabed_Coastal_WNE", SEABED_Y, 100.74, 154.96, 0.15, 148.06, 391.94, 48, "water_stone_moss", 8.0, Color(0.28, 0.36, 0.40), true, LAYER_SOLID, false)
	_mats.add_annulus_sector(g, "HarborSeabed_Plunge", SEABED_Y, 92.00, 111.96, 0.15, 134.15, 141.85, 4, "water_stone_moss", 6.0, Color(0.28, 0.36, 0.40), true, LAYER_SOLID, false)

	# C. Seamless 360-deg Emerald Bay & Coastal Water (Y = -0.70m, r_out = 154.96m matching OuterSea r_in = 155.00m!)
	_build_bay_water_sector(g, "HarborBayWater_Main", WATER_Y, 112.02, 154.96, 32.00, 148.00, 32)
	_build_bay_water_sector(g, "HarborBayWater_Coastal_WNE", WATER_Y, 100.35, 154.96, 148.00, 392.00, 52)
	_build_bay_water_sector(g, "HarborBayWater_SeaFortCornerW", WATER_Y, 95.80, 100.35, 148.00, 150.60, 4)
	_build_bay_water_sector(g, "HarborBayWater_SeaFortCornerE", WATER_Y, 95.80, 100.35, 389.40, 392.00, 4)
	_build_bay_water_sector(g, "HarborBayWater_PlungeLagoon", WATER_Y, 92.00, 111.96, 133.80, 142.20, 5)

	# Stone lagoon quay walls & balustrades framing the Waterfall Plunge Basin (+133.76/+142.24 retain, +133.15/+142.85 quay guardrails)
	for lwall in [["PlungeQuayWall_E", 133.15, 133.76], ["PlungeQuayWall_W", 142.85, 142.24]]:
		var la: Array = lwall as Array
		var bal_ang: float = float(la[1])
		var wall_ang: float = float(la[2])
		var p_a: Vector2 = _polar_xz(92.45, bal_ang)
		var p_b: Vector2 = _polar_xz(111.35, bal_ang)
		var wa: Vector2 = _polar_xz(92.0, wall_ang)
		var wb: Vector2 = _polar_xz(111.8, wall_ang)
		var mid_xz: Vector2 = (wa + wb) * 0.5
		_mats.add_solid_prop_box(g, str(la[0]) + "_Retain", Vector3(mid_xz.x, -1.89, mid_xz.y), Vector3(19.8, 3.70, 0.72), Vector3(0.0, -wall_ang, 0.0), "water_stone_moss", 3.6, Color.WHITE, LAYER_SOLID, true)
		_add_linear_balustrade(g, str(la[0]) + "_Bal", Vector3(p_a.x, HARBOR_Y, p_a.y), Vector3(p_b.x, HARBOR_Y, p_b.y), 1.05)

	# D. Stepped Coastal Fortress Seawall & Stone Sea-Cliff Reef (W/N/E +150.6..+389.4 deg, +8.84m -> +3.60m -> +0.45m -> sea! Zero green lawn in ocean, chord-safe 0.12m radial steps!)
	_mats.add_annulus_sector(g, "CoastalFortressWall_WNE", MID_Y - 0.16, 91.84, 95.20, 12.80, 150.60, 389.40, 48, "stone_foundation", 4.5, Color(0.90, 0.89, 0.86), true, LAYER_SOLID, false)
	_mats.add_annulus_sector(g, "CoastalFortressShelf_WNE", 3.60, 95.32, 98.10, 7.50, 150.60, 389.40, 48, "water_stone_moss", 5.0, Color(0.84, 0.86, 0.85), true, LAYER_SOLID, false)
	_mats.add_annulus_sector(g, "CoastalSeaReef_WNE", 0.45, 98.22, 100.60, 4.29, 150.60, 389.40, 48, "cliff_rock_strata", 5.5, Color(0.76, 0.78, 0.78), true, LAYER_SOLID, false)
	for cbi in range(12):
		var c_ang: float = 160.0 + float(cbi) * 20.0
		var b_rad: float = 96.8 if (cbi % 2 == 0) else 99.1
		var b_y: float = 3.25 if (cbi % 2 == 0) else 0.10
		_add_river_boulder_with_col(g, "CoastalCliffBoulder_%d" % cbi, _polar_v3(b_rad, c_ang, b_y), Vector3(1.45, 1.35, 1.30), -c_ang + 25.0, (cbi % 2 == 0), WATER_Y + 0.9)

	# E. 2 Wide 2-Flight Harbor Stairs (0m -> +4.5m -> +9m)
	_build_two_flight_radial_stair(g, "HarborStair_S", 96.0, 101.5, HARBOR_Y, 93.5, 4.5, 85.5, MID_Y, 6.0, 12, HARBOR_Y)
	_build_two_flight_radial_stair(g, "HarborStair_E", 44.0, 104.0, HARBOR_Y, 96.0, 4.5, 88.0, MID_Y, 5.6, 12, HARBOR_Y)

	# F. Quay Bollard Guardrails along r = 111.75m (leaving openings for the 3 Cargo Piers at +75, +96, +114 deg & Plunge Lagoon)
	for qga in [
		[ 33.5,  72.6,  8],
		[ 77.4,  93.4,  4],
		[ 98.6, 111.6,  4],
		[116.4, 133.2,  5],
		[142.8, 146.5,  2],
	]:
		var qa: Array = qga as Array
		_add_quay_bollard_guard_arc(g, "QuayGuard_%.0f" % float(qa[0]), HARBOR_Y, 111.75, float(qa[0]), float(qa[1]), int(qa[2]))

	# G. 3 Radial Wooden Cargo Piers (+75, +96, +114 deg)
	_build_radial_cargo_pier(g, "CargoPier_East",    75.0, 111.4, 125.5, 4.6)
	_build_radial_cargo_pier(g, "CargoPier_Center",  96.0, 111.4, 127.0, 5.0)
	_build_radial_cargo_pier(g, "CargoPier_West",   114.0, 111.4, 125.5, 4.6)

	# H. 2 Detailed Sailboats + 1 Grand 3-Masted Galleon (all >= 7m clear of pier tips, 100% solid collided!)
	var sb_e_pos: Vector3 = _polar_v3(133.5, 63.0, WATER_Y + 0.22)
	var sb_e: Node3D = _build_solid_pixel_sailboat(g, "Sailboat_EastBay", sb_e_pos, -42.0, 1.08, false, false)
	_sailboats.append({"node": sb_e, "base_pos": sb_e_pos, "base_yaw": -42.0, "phase": 0.4})

	var gal_pos: Vector3 = _polar_v3(137.5, 85.0, WATER_Y + 0.25)
	var galleon: Node3D = _build_solid_pixel_sailboat(g, "GrandGalleon_Bay", gal_pos, -72.0, 1.32, false, true)
	_sailboats.append({"node": galleon, "base_pos": gal_pos, "base_yaw": -72.0, "phase": 1.6})

	var sb_w_pos: Vector3 = _polar_v3(134.0, 106.0, WATER_Y + 0.22)
	var sb_w: Node3D = _build_solid_pixel_sailboat(g, "Sailboat_WestBay", sb_w_pos, 38.0, 1.12, true, false)
	_sailboats.append({"node": sb_w, "base_pos": sb_w_pos, "base_yaw": 38.0, "phase": 2.9})

	# I. Open-Air Harbor Waterwheel Mill & Maritime Fish Market (+50.0, 0.0, +88.0)
	_build_harbor_waterwheel_fish_market(g)

	# J. SW Harbor Stone Lighthouse (-54.0, 0.0, +86.0) with TRUE 3D Door & Rotating Beacon
	_build_harbor_lighthouse(g)


func _get_soft_mist_texture() -> Texture2D:
	if _mist_tex_cache != null:
		return _mist_tex_cache
	var sz: int = 32
	var img: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz - 1) * 0.5
	for py in range(sz):
		for px in range(sz):
			var dx: float = (float(px) - half) / half
			var dy: float = (float(py) - half) / half
			var r2: float = dx * dx + dy * dy
			var r: float = sqrt(r2)
			var edge_fade: float = 1.0 - smoothstep(0.62, 1.0, r)
			var a: float = clampf(exp(-r2 * 4.2) * edge_fade, 0.0, 1.0)
			img.set_pixel(px, py, Color(0.92, 0.99, 0.97, a))
	_mist_tex_cache = ImageTexture.create_from_image(img)
	return _mist_tex_cache


func _add_fountain_particles(parent: Node3D, top_pos: Vector3) -> void:
	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 46.0
	pm.initial_velocity_min = 1.6
	pm.initial_velocity_max = 2.4
	pm.gravity = Vector3(0.0, -8.8, 0.0)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.20
	pm.scale_min = 0.75
	pm.scale_max = 1.15

	var d_mat: StandardMaterial3D = StandardMaterial3D.new()
	d_mat.albedo_texture = _get_soft_mist_texture()
	d_mat.albedo_color = Color(0.91, 0.98, 1.0, 0.42)
	d_mat.emission_enabled = true
	d_mat.emission = Color("#A8F2FF")
	d_mat.emission_energy_multiplier = 0.35
	d_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	d_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	d_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	d_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	d_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	var qm: QuadMesh = QuadMesh.new()
	qm.size = Vector2(0.055, 0.055)
	qm.material = d_mat

	var pt: GPUParticles3D = GPUParticles3D.new()
	pt.name = "FountainSplashParticles"
	pt.position = top_pos
	pt.amount = 20
	pt.lifetime = 1.15
	pt.preprocess = 1.5
	pt.randomness = 0.35
	pt.visibility_aabb = AABB(Vector3(-3.0, -3.5, -3.0), Vector3(6.0, 6.0, 6.0))
	pt.process_material = pm
	pt.draw_pass_1 = qm
	pt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pt.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(pt)
	_mats.mark_no_batch(pt)


func _add_mist_gpu_particles(
	parent: Node3D,
	p_name: String,
	center_pos: Vector3,
	box_extents: Vector3,
	amount: int,
	scale_min: float = 0.65,
	scale_max: float = 1.30
) -> GPUParticles3D:
	var particles: GPUParticles3D = GPUParticles3D.new()
	particles.name = p_name
	particles.position = center_pos
	particles.amount = mini(amount, 10)
	particles.lifetime = 1.6
	particles.preprocess = 1.5
	particles.explosiveness = 0.0
	particles.randomness = 0.55
	particles.emitting = true
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	particles.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

	var proc: ParticleProcessMaterial = ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = box_extents
	proc.direction = Vector3(0.0, 1.0, 0.35)
	proc.spread = 44.0
	proc.initial_velocity_min = 0.60
	proc.initial_velocity_max = 1.65
	proc.gravity = Vector3(0.0, -0.25, 0.0)
	proc.damping_min = 0.55
	proc.damping_max = 1.15
	proc.scale_min = scale_min
	proc.scale_max = minf(scale_max, 1.30)

	var grad: Gradient = Gradient.new()
	grad.set_color(0, Color(0.94, 1.0, 0.98, 0.0))
	grad.add_point(0.24, Color(0.90, 0.99, 0.97, 0.32))
	grad.add_point(0.68, Color(0.84, 0.97, 0.96, 0.18))
	grad.set_color(grad.get_point_count() - 1, Color(0.82, 0.96, 0.95, 0.0))
	var grad_tex: GradientTexture1D = GradientTexture1D.new()
	grad_tex.gradient = grad
	proc.color_ramp = grad_tex
	particles.process_material = proc

	var qm: QuadMesh = QuadMesh.new()
	qm.size = Vector2(0.72, 0.72)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = _get_soft_mist_texture()
	mat.albedo_color = Color(0.92, 0.99, 0.97, 0.38)
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	qm.material = mat
	particles.draw_pass_1 = qm
	particles.visibility_aabb = AABB(Vector3(-4.5, -2.0, -4.5), Vector3(9.0, 6.0, 9.0))

	parent.add_child(particles)
	_mats.mark_no_batch(particles)
	return particles


func _build_bay_water_sector(parent: Node3D, wname: String, y: float, r_in: float, r_out: float, ang0_deg: float, ang1_deg: float, segs: int) -> MeshInstance3D:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_up: Vector3 = Vector3.UP
	var n_segs: int = maxi(4, segs)
	for si in range(n_segs):
		var a0: float = deg_to_rad(lerpf(ang0_deg, ang1_deg, float(si) / float(n_segs)))
		var a1: float = deg_to_rad(lerpf(ang0_deg, ang1_deg, float(si + 1) / float(n_segs)))
		var p_i0: Vector3 = Vector3(cos(a0) * r_in, 0.0, sin(a0) * r_in)
		var p_i1: Vector3 = Vector3(cos(a1) * r_in, 0.0, sin(a1) * r_in)
		var p_o0: Vector3 = Vector3(cos(a0) * r_out, 0.0, sin(a0) * r_out)
		var p_o1: Vector3 = Vector3(cos(a1) * r_out, 0.0, sin(a1) * r_out)
		st.set_normal(n_up); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p_i0)
		st.set_normal(n_up); st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p_o0)
		st.set_normal(n_up); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p_o1)
		st.set_normal(n_up); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p_i0)
		st.set_normal(n_up); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p_o1)
		st.set_normal(n_up); st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p_i1)
	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	var mat: ShaderMaterial = _mats.get_emerald_water_mat(false, Vector2(0.0, 1.0), 18.0, 0.08, 0.94)
	_water_mats.append(mat)

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = wname
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = Vector3(0.0, y, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(mi)
	_mats.mark_no_batch(mi)
	return mi


func _add_water_disc(parent: Node3D, w_name: String, center_pos: Vector3, radius_m: float, segments: int, radial: bool, flow_dir: Vector2, px_density: float, foam_w: float, alpha: float = 0.94) -> MeshInstance3D:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = maxi(8, segments)
	var n_up: Vector3 = Vector3(0.0, 1.0, 0.0)
	for i in range(segs):
		var a0: float = float(i) / float(segs) * TAU
		var a1: float = float(i + 1) / float(segs) * TAU
		var c0: float = cos(a0)
		var s0: float = sin(a0)
		var c1: float = cos(a1)
		var s1: float = sin(a1)
		st.set_normal(n_up); st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(Vector3.ZERO)
		st.set_normal(n_up); st.set_uv(Vector2(0.5 + 0.5 * c0, 0.5 + 0.5 * s0)); st.add_vertex(Vector3(c0 * radius_m, 0.0, s0 * radius_m))
		st.set_normal(n_up); st.set_uv(Vector2(0.5 + 0.5 * c1, 0.5 + 0.5 * s1)); st.add_vertex(Vector3(c1 * radius_m, 0.0, s1 * radius_m))
	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	var mat: ShaderMaterial = _mats.get_emerald_water_mat(radial, flow_dir, px_density, foam_w, alpha)
	_water_mats.append(mat)

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = w_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = center_pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(mi)
	_mats.mark_no_batch(mi)
	return mi


func _add_quay_bollard_guard_arc(parent: Node3D, prefix: String, quay_y: float, radius: float, ang0_deg: float, ang1_deg: float, segs: int) -> void:
	var n_segs: int = maxi(1, segs)
	var span: float = ang1_deg - ang0_deg
	var d_ang: float = span / float(n_segs)
	var chord: float = 2.0 * radius * sin(deg_to_rad(absf(d_ang) * 0.5))
	for si in range(n_segs):
		var a_mid: float = ang0_deg + (float(si) + 0.5) * d_ang
		var p_xz: Vector2 = _polar_xz(radius, a_mid)
		var yaw_t: float = -a_mid + 90.0
		_mats.add_solid_prop_box(parent, "%s_Rail_%d" % [prefix, si], Vector3(p_xz.x, quay_y + 0.62, p_xz.y), Vector3(maxf(0.4, chord - 0.14), 0.14, 0.14), Vector3(0.0, yaw_t, 0.0), "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)
	for pi in range(n_segs + 1):
		var ap: float = ang0_deg + float(pi) * d_ang
		var b_xz: Vector2 = _polar_xz(radius, ap)
		_mats.add_solid_cylinder(parent, "%s_Bollard_%d" % [prefix, pi], Vector3(b_xz.x, quay_y - 0.06, b_xz.y), 0.18, 0.92, "timber_beam_dark", 8, 1.5, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)


func _build_radial_cargo_pier(parent: Node3D, pname: String, ang_deg: float, r_start: float, r_end: float, width_m: float) -> void:
	var pier: Node3D = Node3D.new()
	pier.name = pname
	pier.rotation_degrees.y = 90.0 - ang_deg
	parent.add_child(pier)

	var plen: float = r_end - r_start
	var cz: float = (r_start + r_end) * 0.5
	_mats.add_solid_prop_box(pier, "PierDeck", Vector3(0.0, HARBOR_Y - 0.08, cz), Vector3(width_m, 0.28, plen), Vector3.ZERO, "harbor_wood_pier", 3.0, Color.WHITE, LAYER_WALKABLE, true)
	_mats.add_solid_prop_box(pier, "CurbL", Vector3(-width_m * 0.45, HARBOR_Y + 0.08, cz), Vector3(0.24, 0.24, plen - 0.18), Vector3.ZERO, "timber_beam_dark", 2.4, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(pier, "CurbR", Vector3( width_m * 0.45, HARBOR_Y + 0.08, cz), Vector3(0.24, 0.24, plen - 0.18), Vector3.ZERO, "timber_beam_dark", 2.4, Color.WHITE, LAYER_SOLID, true)

	var n_piles: int = 4
	for pi in range(n_piles):
		var pz: float = lerpf(r_start + 1.6, r_end - 0.7, float(pi) / float(n_piles - 1))
		_mats.add_solid_cylinder(pier, "PileL_%d" % pi, Vector3(-width_m * 0.42, SEABED_Y - 0.08, pz), 0.20, 3.80, "timber_beam_dark", 8, 2.0, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_cylinder(pier, "PileR_%d" % pi, Vector3( width_m * 0.42, SEABED_Y - 0.08, pz), 0.20, 3.80, "timber_beam_dark", 8, 2.0, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_cylinder(pier, "BollardL_%d" % pi, Vector3(-width_m * 0.44, HARBOR_Y + 0.16, pz), 0.16, 0.76, "timber_beam_dark", 8, 1.5, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)
		_mats.add_solid_cylinder(pier, "BollardR_%d" % pi, Vector3( width_m * 0.44, HARBOR_Y + 0.16, pz), 0.16, 0.76, "timber_beam_dark", 8, 1.5, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)

	_mats.add_solid_prop_box(pier, "RailL", Vector3(-width_m * 0.46, HARBOR_Y + 0.74, cz), Vector3(0.14, 0.14, plen - 0.4), Vector3.ZERO, "wood_oak_furniture", 2.0, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)
	_mats.add_solid_prop_box(pier, "RailR", Vector3( width_m * 0.46, HARBOR_Y + 0.74, cz), Vector3(0.14, 0.14, plen - 0.4), Vector3.ZERO, "wood_oak_furniture", 2.0, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)
	_mats.add_solid_prop_box(pier, "RailTip", Vector3(0.0, HARBOR_Y + 0.74, r_end - 0.25), Vector3(width_m * 0.84, 0.14, 0.14), Vector3.ZERO, "wood_oak_furniture", 2.0, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)

	_add_r30_barrel(pier, "PierBarrelA", Vector3(-width_m * 0.24, HARBOR_Y + 0.06, r_start + 3.4), 0.92, 14.0)
	_add_r30_barrel(pier, "PierBarrelB", Vector3( width_m * 0.24, HARBOR_Y + 0.06, r_end - 3.6), 0.92, -18.0)
	_mats.add_solid_prop_box(pier, "PierCrate", Vector3(-width_m * 0.22, HARBOR_Y + 0.42, r_end - 2.0), Vector3(0.82, 0.72, 0.82), Vector3(0.0, 14.0, 0.0), "market_fruit_crates", 1.6, Color.WHITE, LAYER_SOLID, true)
	var crate_w: Vector3 = _node_world_xf(pier) * Vector3(-width_m * 0.22, HARBOR_Y + 0.06, r_end - 2.0)
	_record_audit(pname.to_lower() + "_crate", "prop", crate_w, Vector3(0.82, 0.72, 0.82), crate_w.y, pier)


func _build_solid_pixel_sailboat(parent: Node3D, bname: String, pos: Vector3, yaw_deg: float, sc: float, twin_masted: bool, three_masted: bool) -> Node3D:
	var b: Node3D = Node3D.new()
	b.name = bname
	b.position = pos
	b.rotation_degrees.y = yaw_deg
	b.scale = Vector3.ONE * sc
	b.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(b)
	_mats.mark_no_batch(b)

	var hull_len: float = 9.4 if three_masted else 7.6
	_mats.add_solid_prop_box(b, "HullKeel", Vector3(0.0, -0.25, 0.0), Vector3(1.90, 0.56, hull_len), Vector3.ZERO, "timber_beam_dark", 2.5, Color.WHITE, LAYER_SOLID, false)
	_mats.add_solid_prop_box(b, "HullMid", Vector3(0.0, 0.40, -0.20), Vector3(3.05, 0.74, hull_len - 1.3), Vector3.ZERO, "harbor_wood_pier", 2.5, Color(0.96, 0.92, 0.86), LAYER_SOLID, false)
	_mats.add_solid_prop_box(b, "HullDeck", Vector3(0.0, 0.82, -0.20), Vector3(2.75, 0.14, hull_len - 1.6), Vector3.ZERO, "wood_planks_oak", 2.2, Color.WHITE, LAYER_SOLID, false)
	_mats.add_solid_prop_box(b, "HullFore", Vector3(0.0, 0.48, hull_len * 0.47), Vector3(1.56, 0.86, 1.50), Vector3.ZERO, "harbor_wood_pier", 2.2, Color(0.96, 0.92, 0.86), LAYER_SOLID, false)
	_mats.add_solid_prop_box(b, "HullProw", Vector3(0.0, 0.66, hull_len * 0.60), Vector3(0.66, 0.96, 0.96), Vector3.ZERO, "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID, false)
	_mats.add_solid_prop_box(b, "Bowsprit", Vector3(0.0, 1.40, hull_len * 0.70), Vector3(0.16, 0.16, 2.40), Vector3(-14.0, 0.0, 0.0), "timber_beam_dark", 1.8, Color.WHITE, LAYER_SOLID, false)

	_mats.add_solid_prop_box(b, "GunwaleL", Vector3(-1.42, 1.00, -0.20), Vector3(0.18, 0.24, hull_len - 1.5), Vector3.ZERO, "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID, false)
	_mats.add_solid_prop_box(b, "GunwaleR", Vector3( 1.42, 1.00, -0.20), Vector3(0.18, 0.24, hull_len - 1.5), Vector3.ZERO, "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID, false)
	_mats.add_solid_prop_box(b, "SternCabin", Vector3(0.0, 1.32, -hull_len * 0.34), Vector3(2.25, 0.88, 2.10), Vector3.ZERO, "wood_oak_furniture", 2.0, Color.WHITE, LAYER_SOLID, false)
	_mats.add_solid_prop_box(b, "SternRudder", Vector3(0.0, 0.20, -hull_len * 0.52), Vector3(0.16, 1.15, 0.56), Vector3.ZERO, "timber_beam_dark", 1.5, Color.WHITE, LAYER_SOLID, false)

	var main_z: float = 0.0 if three_masted else (-0.35 if twin_masted else 0.35)
	var main_h: float = 9.20 if three_masted else (8.10 if twin_masted else 6.60)
	_mats.add_solid_cylinder(b, "MainMast", Vector3(0.0, 0.88, main_z), 0.16, main_h, "timber_beam_dark", 8, 2.4, Color.WHITE, LAYER_SOLID, false)
	_mats.add_solid_prop_box(b, "UpperYard", Vector3(0.0, main_h - 0.35, main_z + 0.18), Vector3(4.80, 0.15, 0.15), Vector3.ZERO, "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID, false)
	_mats.add_solid_prop_box(b, "LowerBoom", Vector3(0.0, 2.48, main_z + 0.18), Vector3(4.15, 0.14, 0.14), Vector3.ZERO, "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID, false)
	_add_boat_curved_sail(b, "MainSail", main_z + 0.22, main_h - 0.42, 2.62, 2.24, 1.96, 0.86)

	if twin_masted or three_masted:
		var fore_z: float = 2.85 if three_masted else 2.35
		var fore_h: float = 7.10 if three_masted else 6.20
		_mats.add_solid_cylinder(b, "ForeMast", Vector3(0.0, 0.88, fore_z), 0.13, fore_h, "timber_beam_dark", 8, 2.2, Color.WHITE, LAYER_SOLID, false)
		_mats.add_solid_prop_box(b, "ForeYard", Vector3(0.0, fore_h - 0.35, fore_z + 0.15), Vector3(3.45, 0.13, 0.13), Vector3.ZERO, "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID, false)
		_mats.add_solid_prop_box(b, "ForeBoom", Vector3(0.0, 2.58, fore_z + 0.15), Vector3(2.95, 0.12, 0.12), Vector3.ZERO, "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID, false)
		_add_boat_curved_sail(b, "ForeSail", fore_z + 0.20, fore_h - 0.42, 2.70, 1.62, 1.38, 0.65)
		var cfp: int = b.get_child_count()
		R30Kit.add_pennant_banner(b, _mats, "ForePennant", Vector3(0.0, fore_h + 0.68, fore_z), 0.62, 0.92, 18.0, "teal_festival", false)
		for ci in range(cfp, b.get_child_count()):
			_rename_child_meshes_prefix(b.get_child(ci), "Banner_")

	if three_masted:
		var miz_z: float = -2.60
		var miz_h: float = 6.30
		_mats.add_solid_cylinder(b, "MizzenMast", Vector3(0.0, 1.72, miz_z), 0.12, miz_h, "timber_beam_dark", 8, 2.2, Color.WHITE, LAYER_SOLID, false)
		_mats.add_solid_prop_box(b, "MizzenYard", Vector3(0.0, 7.40, miz_z + 0.14), Vector3(2.90, 0.12, 0.12), Vector3.ZERO, "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID, false)
		_add_boat_curved_sail(b, "MizzenSail", miz_z + 0.18, 7.34, 3.20, 1.34, 1.15, 0.54)
		var cmp_m: int = b.get_child_count()
		R30Kit.add_pennant_banner(b, _mats, "MizzenPennant", Vector3(0.0, 8.05, miz_z), 0.56, 0.85, 18.0, "chapel_blue", false)
		for ci in range(cmp_m, b.get_child_count()):
			_rename_child_meshes_prefix(b.get_child(ci), "Banner_")

	var cmp: int = b.get_child_count()
	R30Kit.add_pennant_banner(b, _mats, "MastPennant", Vector3(0.0, main_h + 0.68, main_z), 0.74, 1.08, 18.0, "crimson_gold", false)
	for ci in range(cmp, b.get_child_count()):
		_rename_child_meshes_prefix(b.get_child(ci), "Banner_")
	var cbl: int = b.get_child_count()
	R27Props3D.add_3d_lantern(b, _mats, "BowLantern", Vector3(0.0, 1.55, hull_len * 0.58), 0.40, 0.50, 1.4, false)
	for ci in range(cbl, b.get_child_count()):
		_rename_child_meshes_prefix(b.get_child(ci), "Lantern_")
	_mats.add_solid_cylinder(b, "CargoBarrel", Vector3(-0.55, 0.89, -0.75), 0.32, 0.78, "wood_oak_furniture", 8, 1.2, Color(0.92, 0.82, 0.70), LAYER_SOLID, false)
	_record_audit("ship_" + bname.to_lower(), "ship", Vector3(pos.x, WATER_Y, pos.z), Vector3(3.0 * sc, 2.0, hull_len * sc), WATER_Y, b)
	return b


func _add_boat_curved_sail(parent: Node3D, sname: String, z_pos: float, y_top: float, y_bot: float, hw_top: float, hw_bot: float, belly_depth: float) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: int = 3
	var cols: int = 3
	for ri in range(rows):
		for ci in range(cols):
			var p00: Vector3 = _sail_pt(ci, ri, cols, rows, z_pos, y_top, y_bot, hw_top, hw_bot, belly_depth)
			var p10: Vector3 = _sail_pt(ci + 1, ri, cols, rows, z_pos, y_top, y_bot, hw_top, hw_bot, belly_depth)
			var p01: Vector3 = _sail_pt(ci, ri + 1, cols, rows, z_pos, y_top, y_bot, hw_top, hw_bot, belly_depth)
			var p11: Vector3 = _sail_pt(ci + 1, ri + 1, cols, rows, z_pos, y_top, y_bot, hw_top, hw_bot, belly_depth)
			var u0: float = float(ci) / float(cols)
			var u1: float = float(ci + 1) / float(cols)
			var v0: float = float(ri) / float(rows)
			var v1: float = float(ri + 1) / float(rows)
			var n0: Vector3 = (p10 - p00).cross(p01 - p00).normalized()
			if n0.z < 0.0:
				n0 = -n0
			st.set_normal(n0); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_normal(n0); st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
			st.set_normal(n0); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_normal(n0); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_normal(n0); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_normal(n0); st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	if mesh != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, _mats.get_world_mat("sail_cloth_cream", Vector2.ONE, Color(1.03, 1.0, 0.96), false, true))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = sname
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	_mats.mark_no_batch(mi)


func _sail_pt(ci: int, ri: int, cols: int, rows: int, z_pos: float, y_top: float, y_bot: float, hw_top: float, hw_bot: float, belly_depth: float) -> Vector3:
	var u: float = float(ci) / float(cols)
	var v: float = float(ri) / float(rows)
	var half_w: float = lerpf(hw_top, hw_bot, v)
	var sx: float = lerpf(-half_w, half_w, u)
	var sy: float = lerpf(y_top, y_bot, v)
	var belly: float = belly_depth * sin(u * PI) * sin(v * PI) + 0.10 * sin(v * PI)
	return Vector3(sx, sy, z_pos + belly)


func _build_harbor_waterwheel_fish_market(parent: Node3D) -> void:
	var g: Node3D = Node3D.new()
	g.name = "Harbor_WaterwheelFishMarket"
	g.position = WATERWHEEL_MARKET_POS
	g.rotation_degrees.y = -32.0
	parent.add_child(g)

	# 1. Open-Air Maritime Fish Market Canopy & Counter
	_build_open_market_canopy(g, "MaritimeFishMarketStall", Vector3(-1.4, 0.0, 0.0), 0.0, "awning_blue_cream", true)
	var ml: OmniLight3D = OmniLight3D.new()
	ml.name = "FishMarketWarmLight"
	ml.position = Vector3(-1.4, 2.6, 0.4)
	ml.light_color = Color("#FFD488")
	ml.light_energy = 1.65
	ml.omni_range = 11.0
	ml.shadow_enabled = false
	g.add_child(ml)
	_lantern_lights.append({"light": ml, "base_energy": 1.65, "phase": 0.6})

	# 2. Stone Waterwheel Millhouse Support Wall, Catch-Basin, Millrace Flume & 14-Paddle Oak Waterwheel!
	var wc: Vector3 = Vector3(3.15, 2.02, 0.0)
	_mats.add_solid_prop_box(g, "MillStonePier", Vector3(2.25, 1.92, 0.0), Vector3(1.10, 4.00, 3.40), Vector3.ZERO, "water_stone_moss", 2.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "WaterwheelBasinFloor", Vector3(wc.x, 0.05, wc.z), Vector3(1.05, 0.22, 3.90), Vector3.ZERO, "water_stone_moss", 2.6, Color.WHITE, LAYER_SOLID, true)
	for sgn_xv in [-1.0, 1.0]:
		var sgn_x: float = float(sgn_xv)
		_mats.add_solid_prop_box(g, "BasinWall_%d" % int(sgn_x), Vector3(wc.x + sgn_x * 0.60, 0.22, wc.z), Vector3(0.15, 0.48, 3.90), Vector3.ZERO, "water_stone_moss", 2.2, Color.WHITE, LAYER_SOLID, true)
	for sgn_zv in [-1.0, 1.0]:
		var sgn_z: float = float(sgn_zv)
		_mats.add_solid_prop_box(g, "BasinEnd_%d" % int(sgn_z), Vector3(wc.x, 0.20, wc.z + sgn_z * 2.03), Vector3(1.36, 0.48, 0.16), Vector3.ZERO, "water_stone_moss", 2.0, Color.WHITE, LAYER_SOLID, true)

	var basin_water: MeshInstance3D = MeshInstance3D.new()
	basin_water.name = "WaterwheelBasinWaterDisc"
	var wp: PlaneMesh = PlaneMesh.new()
	wp.size = Vector2(0.96, 3.80)
	basin_water.mesh = wp
	var wmat: ShaderMaterial = _mats.get_emerald_water_mat(false, Vector2(0.0, 1.0), 18.0, 0.08, 0.92)
	_water_mats.append(wmat)
	basin_water.material_override = wmat
	basin_water.position = Vector3(wc.x, 0.24, wc.z)
	basin_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(basin_water)
	_mats.mark_no_batch(basin_water)

	# Raceway Flume + Support Posts (base +0.20m -> strictly clear above BasinFloor +0.16m!)
	for sgn_pv in [-1.0, 1.0]:
		var sgn_p: float = float(sgn_pv)
		_mats.add_solid_prop_box(g, "RacewayPost_%d" % int(sgn_p), Vector3(wc.x, 2.04, wc.z + sgn_p * 1.72), Vector3(0.22, 3.68, 0.22), Vector3.ZERO, "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "RacewayFlumeBed", Vector3(wc.x, 3.95, wc.z), Vector3(0.68, 0.14, 3.80), Vector3.ZERO, "harbor_wood_pier", 2.2, Color.WHITE, LAYER_SOLID, true)
	for sgn_wv in [-1.0, 1.0]:
		var sgn_w: float = float(sgn_wv)
		_mats.add_solid_prop_box(g, "RacewaySide_%d" % int(sgn_w), Vector3(wc.x + sgn_w * 0.30, 4.12, wc.z), Vector3(0.08, 0.20, 3.80), Vector3.ZERO, "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID, true)

	var flume_water: MeshInstance3D = MeshInstance3D.new()
	flume_water.name = "WaterwheelFlumeWaterDisc"
	var fwp: PlaneMesh = PlaneMesh.new()
	fwp.size = Vector2(0.48, 3.64)
	flume_water.mesh = fwp
	flume_water.material_override = wmat
	flume_water.position = Vector3(wc.x, 4.06, wc.z)
	flume_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(flume_water)
	_mats.mark_no_batch(flume_water)

	var axle: MeshInstance3D = _mats.add_solid_cylinder(g, "WaterwheelAxle", Vector3(2.70, wc.y, wc.z), 0.18, 1.10, "timber_beam_dark", 10, 1.6, Color.WHITE, LAYER_SOLID, true)
	axle.rotation_degrees.z = -90.0

	# Solid rotor collider covering the spinning 14-paddle waterwheel
	var rotor_col: StaticBody3D = StaticBody3D.new()
	rotor_col.name = "WaterwheelRotor_Col"
	rotor_col.position = wc
	rotor_col.rotation_degrees = Vector3(0.0, 0.0, -90.0)
	rotor_col.collision_layer = LAYER_SOLID
	rotor_col.collision_mask = 0
	var rcs: CollisionShape3D = CollisionShape3D.new()
	var rcy: CylinderShape3D = CylinderShape3D.new()
	rcy.radius = 1.92
	rcy.height = 0.78
	rcs.shape = rcy
	rotor_col.add_child(rcs)
	g.add_child(rotor_col)

	_waterwheel_rotor = Node3D.new()
	_waterwheel_rotor.name = "HarborWaterwheel14Paddle"
	_waterwheel_rotor.position = wc
	_waterwheel_rotor.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	g.add_child(_waterwheel_rotor)
	_mats.mark_no_batch(_waterwheel_rotor)

	var hub: MeshInstance3D = _mats.add_cylinder_pillar(_waterwheel_rotor, "WheelHub", Vector3(-0.24, 0.0, 0.0), 0.36, 0.48, "wood_oak_furniture", 10, 1.5, Color.WHITE, false, LAYER_SOLID, false)
	hub.rotation_degrees.z = -90.0

	var n_paddles: int = 14
	var rim_r: float = 1.48
	var blade_r: float = 1.70
	for bi in range(n_paddles):
		var a: float = float(bi) * TAU / float(n_paddles)
		var cy: float = cos(a)
		var cz: float = sin(a)

		var rim_mi: MeshInstance3D = MeshInstance3D.new()
		rim_mi.name = "WheelRim_%d" % bi
		rim_mi.mesh = _mats.make_box_mesh(Vector3(0.48, 0.16, 0.62), "timber_beam_dark", 1.8, Color.WHITE)
		rim_mi.position = Vector3(0.0, cy * rim_r, cz * rim_r)
		rim_mi.rotation.x = -a
		rim_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_waterwheel_rotor.add_child(rim_mi)

		var blade_mi: MeshInstance3D = MeshInstance3D.new()
		blade_mi.name = "WheelPaddle_%d" % bi
		blade_mi.mesh = _mats.make_box_mesh(Vector3(0.60, 0.44, 0.10), "harbor_wood_pier", 1.6, Color.WHITE)
		blade_mi.position = Vector3(0.0, cy * blade_r, cz * blade_r)
		blade_mi.rotation.x = -a + deg_to_rad(18.0)
		blade_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_waterwheel_rotor.add_child(blade_mi)

		if bi % 2 == 0:
			var spoke_mi: MeshInstance3D = MeshInstance3D.new()
			spoke_mi.name = "WheelSpoke_%d" % bi
			spoke_mi.mesh = _mats.make_box_mesh(Vector3(0.14, 1.00, 0.14), "timber_beam_dark", 1.5, Color.WHITE)
			spoke_mi.position = Vector3(0.0, cy * 0.88, cz * 0.88)
			spoke_mi.rotation.x = -a
			spoke_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			_waterwheel_rotor.add_child(spoke_mi)

	_mats.consolidate_rigid_group(_waterwheel_rotor)
	var pier_audit_pos: Vector3 = WATERWHEEL_MARKET_POS + Vector3(2.25 * cos(deg_to_rad(-32.0)), 0.0, -2.25 * sin(deg_to_rad(-32.0)))
	_record_audit("landmark_harbor_waterwheel_market", "landmark", pier_audit_pos, Vector3(6.8, 4.2, 4.2), HARBOR_Y, g)


func _build_harbor_lighthouse(parent: Node3D) -> void:
	var g: Node3D = Node3D.new()
	g.name = "SW_HarborLighthouse"
	g.position = LIGHTHOUSE_POS
	g.rotation_degrees.y = LIGHTHOUSE_YAW_DEG
	parent.add_child(g)

	_mats.add_solid_cylinder(g, "LighthousePlinth", Vector3(0.0, -0.06, 0.0), 3.45, 0.28, "curb_stone", 8, 3.2, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "LighthouseTier1", Vector3(0.0, 0.22, 0.0), 2.95, 3.48, "stone_foundation", 8, 3.2, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "LighthouseTier2", Vector3(0.0, 3.70, 0.0), 2.65, 3.40, "plaster_timber_cream", 8, 3.0, Color(1.04, 1.0, 0.94), LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "LighthouseTier3", Vector3(0.0, 7.10, 0.0), 2.38, 3.30, "stone_foundation", 8, 2.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "LighthouseTier4", Vector3(0.0, 10.40, 0.0), 2.12, 3.30, "plaster_timber_cream", 8, 2.8, Color(1.04, 1.0, 0.94), LAYER_SOLID, true)

	# Front step & TRUE 3D Lighthouse Door (ZERO flat tiled doors!)
	_mats.add_solid_prop_box(g, "LighthousePorchStep", Vector3(0.0, 0.075, 3.26), Vector3(2.20, 0.33, 0.76), Vector3.ZERO, "curb_stone", 2.2, Color.WHITE, LAYER_WALKABLE, true)
	R30Kit.build_3d_static_door(g, _mats, "Lighthouse3DDoor", Vector3(0.0, 0.24, 2.86), 1.65, 2.45, 0.0, "tavern", true)

	_mats.add_solid_cylinder(g, "LighthouseCorbel", Vector3(0.0, 13.70, 0.0), 2.62, 0.48, "curb_stone", 8, 2.6, Color(0.96, 0.94, 0.90), LAYER_SOLID, true)
	for gi in range(8):
		var a0: float = float(gi) * TAU / 8.0
		var a_mid: float = (float(gi) + 0.5) * TAU / 8.0
		_mats.add_solid_prop_box(g, "GalPost_%d" % gi, Vector3(cos(a0) * 2.50, 14.66, sin(a0) * 2.50), Vector3(0.12, 0.96, 0.12), Vector3(0.0, -rad_to_deg(a0), 0.0), "timber_beam_dark", 1.5, Color(0.28, 0.30, 0.34), LAYER_SOLID, true)
		var seg_l: float = (TAU * 2.50 / 8.0) * 1.02
		_mats.add_solid_prop_box(g, "GalRail_%d" % gi, Vector3(cos(a_mid) * 2.50, 15.10, sin(a_mid) * 2.50), Vector3(0.12, 0.12, seg_l), Vector3(0.0, -rad_to_deg(a_mid), 0.0), "timber_beam_dark", 1.5, Color(0.28, 0.30, 0.34), LAYER_SOLID, true)

	_mats.add_solid_cylinder(g, "LanternRoomGlass", Vector3(0.0, 14.18, 0.0), 1.48, 2.10, "window_warm_leaded", 8, 2.0, Color(1.12, 0.96, 0.62), LAYER_SOLID, true)
	for li in range(8):
		var la: float = float(li) * TAU / 8.0
		_mats.add_solid_prop_box(g, "LanternMullion_%d" % li, Vector3(cos(la) * 1.54, 15.22, sin(la) * 1.54), Vector3(0.14, 2.04, 0.14), Vector3(0.0, -rad_to_deg(la), 0.0), "timber_beam_dark", 1.5, Color(0.28, 0.30, 0.34), LAYER_SOLID, true)

	_lighthouse_beacon_piv = Node3D.new()
	_lighthouse_beacon_piv.name = "LighthouseBeaconPivot"
	_lighthouse_beacon_piv.position = Vector3(0.0, 15.25, 0.0)
	_lighthouse_beacon_piv.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	g.add_child(_lighthouse_beacon_piv)
	_mats.mark_no_batch(_lighthouse_beacon_piv)

	var lens: MeshInstance3D = MeshInstance3D.new()
	lens.name = "BeaconLens"
	lens.mesh = _mats.make_box_mesh(Vector3(0.55, 0.72, 1.35), "plaster_timber_cream", 0.8, Color(1.30, 1.08, 0.60))
	lens.material_override = _mats.get_world_mat("plaster_timber_cream", Vector2.ONE, Color(1.30, 1.08, 0.60), false, false, 1.4, Color(1.0, 0.84, 0.44))
	_lighthouse_beacon_piv.add_child(lens)

	var beacon_omni: OmniLight3D = OmniLight3D.new()
	beacon_omni.name = "LighthouseBeaconOmni"
	beacon_omni.light_color = Color("#FFCC70")
	beacon_omni.light_energy = 3.6
	beacon_omni.omni_range = 30.0
	beacon_omni.omni_attenuation = 1.15
	beacon_omni.shadow_enabled = false
	_lighthouse_beacon_piv.add_child(beacon_omni)
	_lantern_lights.append({"light": beacon_omni, "base_energy": 3.6, "phase": 0.4})

	var spot: SpotLight3D = SpotLight3D.new()
	spot.name = "LighthouseRotatingSpot"
	spot.position = Vector3(0.0, 0.0, 0.75)
	spot.light_color = Color("#FFE29A")
	spot.light_energy = 4.2
	spot.spot_range = 52.0
	spot.spot_angle = 24.0
	spot.shadow_enabled = false
	_lighthouse_beacon_piv.add_child(spot)

	var clc: int = g.get_child_count()
	R27Props3D.add_3d_conical_turret(g, _mats, "LighthouseCap", Vector3(0.0, 16.32, 0.0), Vector3(1.00, 1.05, 1.00), 22.5, "roof_terracotta", Color(1.02, 0.94, 0.88))
	for ci in range(clc, g.get_child_count()):
		_rename_child_meshes_prefix(g.get_child(ci), "Roof_")
	_record_audit("landmark_harbor_lighthouse", "landmark", LIGHTHOUSE_POS, Vector3(6.9, 20.0, 6.9), HARBOR_Y, g)


# ---------------------------------------------------------------------------
# 5. 4-TIER CASCADING WATERFALL & 2 STONE AQUEDUCT BRIDGES (angle = +138 deg)
# ---------------------------------------------------------------------------
func _add_waterfall_sheet_backing_col(parent: Node3D, cname: String, pos: Vector3, scale_v: Vector3, yaw_deg: float) -> void:
	var col_root: Node3D = Node3D.new()
	col_root.name = cname + "_BackingCol"
	col_root.position = pos
	col_root.rotation_degrees.y = yaw_deg
	parent.add_child(col_root)
	var bx_sz: Vector3 = Vector3(5.80 * absf(scale_v.x), 12.60 * absf(scale_v.y), 2.80 * absf(scale_v.z))
	var bx_ctr: Vector3 = Vector3(0.0, -6.25 * absf(scale_v.y), 1.30 * absf(scale_v.z))
	_mats.add_world_collider_box(col_root, "Shape", bx_ctr, bx_sz, 0.0, LAYER_SOLID, true)
	_mats.mark_no_batch(col_root)


func _build_cascading_waterfall() -> void:
	var g: Node3D = _make_group("Waterfall_4TierCascade")
	var wf_yaw: float = 90.0 - WATERFALL_ANG

	# 1. Tier 3 (+24m) Waterfall Spring Pool at (-18.5, 24.0, +16.5) + Drop 1 (+24 -> +18)
	var spring_pool: Node3D = Node3D.new()
	spring_pool.name = "SpringPoolRoot"
	spring_pool.position = WATERFALL_SPRING_POS
	spring_pool.rotation_degrees.y = wf_yaw
	g.add_child(spring_pool)

	_add_water_disc(spring_pool, "WaterfallSpringWaterDisc", Vector3(0.0, 0.06, 0.2), 2.8, 16, true, Vector2(0.0, 1.0), 22.0, 0.14, 0.94)
	for sb_spec in [
		["SpringBoulder_L", Vector3(-2.6, -0.15, 0.8), Vector3(0.82, 0.78, 0.82),  22.0, false],
		["SpringBoulder_R", Vector3( 2.6, -0.15, 0.8), Vector3(0.86, 0.82, 0.84), -18.0, false],
		["SpringBoulder_N", Vector3( 0.0, -0.15,-2.3), Vector3(1.05, 0.86, 0.90),  45.0, true],
	]:
		var sba: Array = sb_spec as Array
		_add_river_boulder_with_col(spring_pool, str(sba[0]), sba[1] as Vector3, sba[2] as Vector3, float(sba[3]), bool(sba[4]), 0.4)

	# Carved spillway channel out to r = 28.8m + solid wet mossy cliff backing walls (zero bright grass gap beside Drop 1!)
	_mats.add_solid_prop_box(g, "SpringSpillwayBed", _polar_v3(26.9, WATERFALL_ANG, CROWN_Y - 0.58), Vector3(2.90, 0.86, 4.00), Vector3(0.0, wf_yaw, 0.0), "water_stone_moss", 3.0, Color(0.55, 0.62, 0.60), LAYER_SOLID, true)
	for sgn_v in [-1.0, 1.0]:
		var sgn: float = float(sgn_v)
		_mats.add_solid_prop_box(g, "SpringSpillWall_%.0f" % sgn, _polar_v3(26.9, WATERFALL_ANG + sgn * 3.50, CROWN_Y + 0.26), Vector3(0.48, 0.72, 4.10), Vector3(0.0, wf_yaw, 0.0), "water_stone_moss", 2.6, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "WaterfallDrop1_CliffWallBot", _polar_v3(28.86, WATERFALL_ANG, (UPPER_Y - 0.08 + CROWN_Y - 1.05) * 0.5), Vector3(4.65, (CROWN_Y - 1.05) - (UPPER_Y - 0.08), 0.60), Vector3(0.0, wf_yaw, 0.0), "water_stone_moss", 3.2, Color(0.52, 0.58, 0.56), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "WaterfallDrop1_FlankE", _polar_v3(28.86, 134.55, (CROWN_Y - 1.04 + CROWN_Y - 0.10) * 0.5), Vector3(1.25, 0.94, 0.60), Vector3(0.0, wf_yaw, 0.0), "water_stone_moss", 2.8, Color(0.58, 0.64, 0.62), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "WaterfallDrop1_FlankW", _polar_v3(28.86, 141.45, (CROWN_Y - 1.04 + CROWN_Y - 0.10) * 0.5), Vector3(1.25, 0.94, 0.60), Vector3(0.0, wf_yaw, 0.0), "water_stone_moss", 2.8, Color(0.58, 0.64, 0.62), LAYER_SOLID, true)
	var wf_mat1: ShaderMaterial = _mats.get_waterfall_mat(1.55)
	_water_mats.append(wf_mat1)
	var wf_u_pos: Vector3 = _polar_v3(29.05, WATERFALL_ANG, CROWN_Y - 0.05)
	var wf_u_sc: Vector3 = Vector3(0.88, 0.50, 0.96)
	_mats.add_r27_glb_instance(g, "WaterfallUpperSheet", "curved_waterfall_sheet.glb", wf_u_pos, wf_u_sc, wf_yaw, {"_all": wf_mat1}, false, false)
	_add_waterfall_sheet_backing_col(g, "WaterfallUpperSheet", wf_u_pos, wf_u_sc, wf_yaw)

	# 2. Tier 2 (+18m) Recessed Stone Canal (r = 29.04..59.48m, bed +17.20m, water +17.55m) + Aqueduct Bridge #1 + Continuous Balustrades
	_mats.add_annulus_sector(g, "WaterfallCanal2_Bed", 17.20, 29.04, 59.48, 1.20, 134.50, 141.50, 6, "water_stone_moss", 3.6, Color(0.45, 0.52, 0.54), true, LAYER_SOLID, true)
	_build_bay_water_sector(g, "WaterfallCanal2_Water", 17.55, 29.04, 59.44, 134.55, 141.45, 6)
	for c2_spec in [[134.42, 134.18], [141.58, 141.82]]:
		var cs2: Array = c2_spec as Array
		var ang_w: float = float(cs2[0])
		var ang_b: float = float(cs2[1])
		for seg_r in [[29.22, 40.05], [48.45, 59.45]]:
			var ra: Array = seg_r as Array
			var pa: Vector2 = _polar_xz(float(ra[0]), ang_w)
			var pb: Vector2 = _polar_xz(float(ra[1]), ang_w)
			var mid: Vector2 = (pa + pb) * 0.5
			_mats.add_solid_prop_box(g, "Canal2Wall_%.0f_%.0f" % [ang_w, float(ra[0])], Vector3(mid.x, 17.54, mid.y), Vector3(float(ra[1]) - float(ra[0]), 0.84, 0.54), Vector3(0.0, -ang_w, 0.0), "water_stone_moss", 3.0, Color.WHITE, LAYER_SOLID, true)
			var ba: Vector2 = _polar_xz(float(ra[0]), ang_b)
			var bb: Vector2 = _polar_xz(float(ra[1]), ang_b)
			_add_linear_balustrade(g, "Canal2Bal_%.0f_%.0f" % [ang_w, float(ra[0])], Vector3(ba.x, UPPER_Y, ba.y), Vector3(bb.x, UPPER_Y, bb.y), 1.05)

	# Stone Waterfall Aqueduct Bridge #1 spanning r = 40.3..48.2m across +134.5..+141.5 deg!
	_build_waterfall_stone_bridge(g, "WaterfallAqueductBridge1", UPPER_Y + 0.065, 44.25, 9.40, 7.90, wf_yaw)
	_add_mist_gpu_particles(g, "UpperWaterfallMistGPU", _polar_v3(31.2, WATERFALL_ANG, UPPER_Y + 0.25), Vector3(1.9, 0.30, 1.4), 10, 0.65, 1.30)

	# Drop 2 (+18 -> +9) backed by continuous dark wet stone cliff wall across +134.2..+141.8 deg
	_mats.add_solid_prop_box(g, "WaterfallDrop2_CliffWall", _polar_v3(59.76, WATERFALL_ANG, (MID_Y - 0.08 + UPPER_Y - 0.12) * 0.5), Vector3(7.90, (UPPER_Y - 0.12) - (MID_Y - 0.08), 0.44), Vector3(0.0, wf_yaw, 0.0), "water_stone_moss", 3.4, Color(0.50, 0.56, 0.55), LAYER_SOLID, true)
	var wf_mat2: ShaderMaterial = _mats.get_waterfall_mat(1.60)
	_water_mats.append(wf_mat2)
	var wf_m_pos: Vector3 = _polar_v3(59.95, WATERFALL_ANG, UPPER_Y - 0.12)
	var wf_m_sc: Vector3 = Vector3(1.18, 0.74, 1.05)
	_mats.add_r27_glb_instance(g, "WaterfallMidSheet", "curved_waterfall_sheet.glb", wf_m_pos, wf_m_sc, wf_yaw, {"_all": wf_mat2}, false, false)
	_add_waterfall_sheet_backing_col(g, "WaterfallMidSheet", wf_m_pos, wf_m_sc, wf_yaw)

	# 3. Tier 1 (+9m) Recessed Stone Canal (r = 60.04..91.16m, bed +8.20m, water +8.55m) + Stone Bridge #2 + Continuous Balustrades
	_mats.add_annulus_sector(g, "WaterfallCanal1_Bed", 8.20, 60.04, 91.16, 1.20, 135.30, 140.70, 6, "water_stone_moss", 3.6, Color(0.45, 0.52, 0.54), true, LAYER_SOLID, true)
	_build_bay_water_sector(g, "WaterfallCanal1_Water", 8.55, 60.04, 91.12, 135.22, 140.78, 6)
	for c1_spec in [[135.04, 134.92], [140.96, 141.08]]:
		var cs1: Array = c1_spec as Array
		var ang_w: float = float(cs1[0])
		var ang_b: float = float(cs1[1])
		for seg_r in [[60.04, 65.65], [75.35, 91.14]]:
			var ra: Array = seg_r as Array
			var wall_r0: float = float(ra[0])
			var wall_r1: float = minf(65.54, float(ra[1])) if float(ra[1]) < 70.0 else minf(91.10, float(ra[1]))
			var pa: Vector2 = _polar_xz(wall_r0, ang_w)
			var pb: Vector2 = _polar_xz(wall_r1, ang_w)
			var mid: Vector2 = (pa + pb) * 0.5
			_mats.add_solid_prop_box(g, "Canal1Wall_%.0f_%.0f" % [ang_w, float(ra[0])], Vector3(mid.x, 8.60, mid.y), Vector3(wall_r1 - wall_r0, 0.72, 0.36), Vector3(0.0, -ang_w, 0.0), "water_stone_moss", 3.0, Color.WHITE, LAYER_SOLID, true)
			var ba: Vector2 = _polar_xz(float(ra[0]), ang_b)
			var bb: Vector2 = _polar_xz(float(ra[1]), ang_b)
			_add_linear_balustrade(g, "Canal1Bal_%.0f_%.0f" % [ang_w, float(ra[0])], Vector3(ba.x, MID_Y, ba.y), Vector3(bb.x, MID_Y, bb.y), 1.05)

	# Stone Waterfall Bridge #2 spanning r = 65.5..75.5m across +135.2..+140.8 deg!
	_build_waterfall_stone_bridge(g, "WaterfallStoneBridge2", MID_Y + 0.065, 70.50, 9.80, 9.20, wf_yaw)
	_add_mist_gpu_particles(g, "MidWaterfallMistGPU", _polar_v3(62.4, WATERFALL_ANG, MID_Y + 0.25), Vector3(2.2, 0.30, 1.5), 10, 0.65, 1.30)

	# Drop 3 (+9 -> -0.7m Plunge Pool) backed by dark wet stone cliff wall across +134.2..+141.8 deg
	_mats.add_solid_prop_box(g, "WaterfallDrop3_CliffWall", _polar_v3(91.48, WATERFALL_ANG, (HARBOR_Y - 0.10 + MID_Y - 0.12) * 0.5), Vector3(12.10, (MID_Y - 0.12) - (HARBOR_Y - 0.10), 0.56), Vector3(0.0, wf_yaw, 0.0), "water_stone_moss", 3.4, Color(0.50, 0.56, 0.55), LAYER_SOLID, true)
	var wf_mat3: ShaderMaterial = _mats.get_waterfall_mat(1.66)
	_water_mats.append(wf_mat3)
	var wf_l_pos: Vector3 = _polar_v3(91.80, WATERFALL_ANG, MID_Y - 0.12)
	var wf_l_sc: Vector3 = Vector3(1.30, 0.79, 1.15)
	_mats.add_r27_glb_instance(g, "WaterfallLowerSheet", "curved_waterfall_sheet.glb", wf_l_pos, wf_l_sc, wf_yaw, {"_all": wf_mat3}, false, false)
	_add_waterfall_sheet_backing_col(g, "WaterfallLowerSheet", wf_l_pos, wf_l_sc, wf_yaw)

	_add_mist_gpu_particles(g, "HarborPlungeMistGPU", WATERFALL_PLUNGE_POS + Vector3(0.0, 0.55, 0.0), Vector3(2.6, 0.36, 1.8), 10, 0.65, 1.30)
	_add_river_boulder_with_col(g, "PlungeBoulder_L", _polar_v3(96.5, 134.8, WATER_Y - 0.35), Vector3(1.25, 1.35, 1.15), 24.0, true, WATER_Y + 0.5)
	_add_river_boulder_with_col(g, "PlungeBoulder_R", _polar_v3(96.5, 141.2, WATER_Y - 0.35), Vector3(1.15, 1.25, 1.10), -36.0, true, WATER_Y + 0.5)


func _build_waterfall_stone_bridge(parent: Node3D, bname: String, deck_top_y: float, center_r: float, bridge_span_w: float, bridge_depth_r: float, wf_yaw: float) -> void:
	var br: Node3D = Node3D.new()
	br.name = bname
	br.position = _polar_v3(center_r, WATERFALL_ANG, deck_top_y)
	br.rotation_degrees.y = wf_yaw
	parent.add_child(br)

	# Walkable arched bridge stone deck (top at 0.0 -> deck_top_y, bottom -0.26m clear above water -0.52m!)
	_mats.add_solid_prop_box(br, bname + "_Deck", Vector3(0.0, -0.13, 0.0), Vector3(bridge_span_w, 0.26, bridge_depth_r), Vector3.ZERO, "plaza_flagstone", 3.4, Color(1.03, 1.00, 0.94), LAYER_WALKABLE, true)
	for sgn_xv in [-1.0, 1.0]:
		var sgn_x: float = float(sgn_xv)
		_mats.add_solid_prop_box(br, "Abutment_%d" % int(sgn_x), Vector3(sgn_x * (bridge_span_w * 0.425), -0.67, 0.0), Vector3(0.72, 0.96, bridge_depth_r + 0.12), Vector3.ZERO, "water_stone_moss", 3.0, Color.WHITE, LAYER_SOLID, true)
	for sgn_zv in [-1.0, 1.0]:
		var sgn_z: float = float(sgn_zv)
		var pz: float = sgn_z * (bridge_depth_r * 0.38)
		_mats.add_solid_prop_box(br, "BridgeArch_%d" % int(sgn_z), Vector3(0.0, -0.44, pz), Vector3(bridge_span_w * 0.85 - 0.82, 0.26, 0.38), Vector3.ZERO, "curb_stone", 2.8, Color(0.95, 0.93, 0.89), LAYER_SOLID, true)
		_add_linear_balustrade(br, "BridgeRail_%d" % int(sgn_z), Vector3(-bridge_span_w * 0.46, 0.0, sgn_z * (bridge_depth_r * 0.46)), Vector3(bridge_span_w * 0.46, 0.0, sgn_z * (bridge_depth_r * 0.46)), 1.05)

	_add_streetlamp(br, bname + "_LampNW", Vector3(-bridge_span_w * 0.40, 0.0, -bridge_depth_r * 0.38), 0.0, true, 1.30, 10.5, 0.5)
	_add_streetlamp(br, bname + "_LampSE", Vector3( bridge_span_w * 0.40, 0.0,  bridge_depth_r * 0.38), 180.0, true, 1.30, 10.5, 1.5)


# ---------------------------------------------------------------------------
# 6. Ring Streetlamps (Strategic OmniLight Budget)
# ---------------------------------------------------------------------------
func _build_ring_streetlamps() -> void:
	var g: Node3D = _make_group("Props_RingStreetlamps")

	# Tier 3 Crown Forecourt Lamps
	for lp in [Vector3(-7.0, CROWN_Y, 10.0), Vector3(7.0, CROWN_Y, 10.0), Vector3(13.5, CROWN_Y, -9.5)]:
		var p: Vector3 = lp as Vector3
		_add_streetlamp(g, "CrownLamp_%.0f_%.0f" % [p.x, p.z], p, 0.0, true, 1.30, 10.5, p.x * 0.1)

	# Tier 2 Upper Ring Boulevard Lamps (r = 49.4m)
	var upper_angs: Array[float] = [-145.0, -108.0, -72.0, -35.0, 38.0, 126.0, 192.0]
	for i in range(upper_angs.size()):
		var ang: float = upper_angs[i]
		var lpos: Vector3 = _polar_v3(49.4, ang, UPPER_Y)
		var yaw_in: float = rad_to_deg(atan2(-lpos.x, -lpos.z))
		_add_streetlamp(g, "UpperRingLamp_%d" % i, lpos, yaw_in, i % 2 == 0, 1.25, 10.5, float(i) * 0.8)

	# Tier 1 Mid Ring Boulevard Lamps (r = 69.3m)
	var mid_angs: Array[float] = [-176.0, -148.0, -105.0, -75.0, -36.0, 2.0, 34.0, 68.0, 126.0]
	for i in range(mid_angs.size()):
		var ang: float = mid_angs[i]
		var lpos: Vector3 = _polar_v3(69.3, ang, MID_Y)
		var yaw_in: float = rad_to_deg(atan2(-lpos.x, -lpos.z))
		_add_streetlamp(g, "MidRingLamp_%d" % i, lpos, yaw_in, i % 2 == 0, 1.25, 10.5, float(i) * 0.7)

	# Tier 0 Harbor Quay Lamps
	for h_ang_v in [52.0, 72.0, 88.0, 105.0, 126.0]:
		var hang: float = float(h_ang_v)
		var hp: Vector3 = _polar_v3(109.5, hang, HARBOR_Y)
		var yaw_in: float = rad_to_deg(atan2(-hp.x, -hp.z))
		_add_streetlamp(g, "HarborLamp_%.0f" % hang, hp, yaw_in, int(hang) % 2 == 0, 1.25, 10.5, hang * 0.05)


# ---------------------------------------------------------------------------
# 7. 3D Tree Groves & Shrubs (R28Tree3DLibrary -> r29_foliage_3d low-sway, ZERO floating!)
# ---------------------------------------------------------------------------
func _build_tree_groves_and_shrubs() -> void:
	var g: Node3D = _make_group("Foliage_CircularCapitalGroves")

	var tree_candidates: Array = [
		# Tier 3 Summit Crown (+24m)
		["cypress", Vector3(-18.5, CROWN_Y, -17.0), 0.96,  15.0],
		["oak",     Vector3( -6.5, CROWN_Y, -22.5), 0.96, -24.0],
		["cypress", Vector3(  6.5, CROWN_Y, -22.5), 1.00,  18.0],
		["oak",     Vector3( 23.0, CROWN_Y,  -2.0), 0.94,  40.0],
		["pine",    Vector3(-23.5, CROWN_Y,   3.0), 0.94, -30.0],
		["cypress", Vector3( 24.0, CROWN_Y,   2.5), 0.92,  25.0],
		["oak",     Vector3(-15.0, CROWN_Y, -21.5), 0.94, -25.0],

		# Tier 2 Upper Ring (+18m)
		["oak",     Vector3(-18.0, UPPER_Y, -32.0), 0.98,  20.0],
		["pine",    Vector3(  0.0, UPPER_Y, -34.5), 1.02, -12.0],
		["oak",     Vector3( 18.0, UPPER_Y, -32.0), 0.98, -32.0],
		["cypress", Vector3(-53.5, UPPER_Y,  -8.5), 1.02,  14.0],
		["cypress", Vector3( 53.5, UPPER_Y, -10.5), 1.02, -16.0],
		["oak",     Vector3( 24.0, UPPER_Y,  46.0), 0.96,  35.0],
		["pine",    Vector3(-24.0, UPPER_Y,  46.0), 0.96, -35.0],
		["oak",     Vector3( 14.0, UPPER_Y, -53.5), 1.04,  10.0],
		["pine",    Vector3(-14.0, UPPER_Y, -53.5), 1.04, -22.0],
		["oak",     Vector3(-48.5, UPPER_Y, -26.0), 1.02,  42.0],
		["pine",    Vector3( 48.5, UPPER_Y, -26.0), 1.02, -42.0],

		# Tier 1 Mid Ring (+9m)
		["oak",     Vector3(-34.0, MID_Y, -72.0), 1.06,  18.0],
		["pine",    Vector3(-22.0, MID_Y, -78.0), 1.08, -28.0],
		["oak",     Vector3( 22.0, MID_Y, -78.0), 1.06,  34.0],
		["pine",    Vector3( 34.0, MID_Y, -72.0), 1.08, -14.0],
		["oak",     Vector3(-82.0, MID_Y,   2.0), 1.04,  26.0],
		["cypress", Vector3(-78.0, MID_Y,  10.5), 1.02, -18.0],
		["oak",     Vector3( 82.0, MID_Y,  -4.0), 1.04, -36.0],
		["pine",    Vector3( 52.0, MID_Y,  64.0), 1.02,  22.0],
		["oak",     Vector3( 34.0, MID_Y,  74.0), 1.00, -30.0],
		["oak",     Vector3(-24.0, MID_Y,  76.0), 1.02,  16.0],
		["pine",    Vector3(-74.0, MID_Y, -45.0), 1.04, -24.0],

		# Inner Park & Upper Garden Trees (relocated strictly inside outer curtain wall so 0 trees float over sea cliffs!)
		["oak",     Vector3( 72.0, MID_Y,   39.0), 1.04,  20.0],
		["pine",    Vector3(-40.0, MID_Y,   69.0), 1.06, -35.0],
		["pine_c",  Vector3( 56.0, MID_Y,  -56.0), 1.06,  48.0],
		["pine",    Vector3( 18.0, MID_Y,  -76.0), 1.08,  12.0],
		["pine_c",  Vector3(-18.0, MID_Y,  -76.0), 1.06, -20.0],
		["oak",     Vector3(-56.0, MID_Y,  -56.0), 1.04,  28.0],
		["oak",     Vector3(-80.0, MID_Y,   14.0), 1.04, -16.0],
		["cypress", Vector3( 46.0, MID_Y,   64.0), 1.02,  32.0],
		["pine_c",  Vector3(-35.0, UPPER_Y,-42.0), 1.02, -26.0],
		["pine",    Vector3( 35.0, UPPER_Y,-42.0), 1.02,  42.0],
	]

	var t_idx: int = 0
	for tc in tree_candidates:
		var ta: Array = tc as Array
		var kind: String = str(ta[0])
		var pos: Vector3 = ta[1] as Vector3
		var sc: float = float(ta[2])
		var yaw: float = float(ta[3])
		if not _can_place_tree(pos):
			continue
		_placed_tree_positions.append(pos)
		var tname: String = "CapitalTree_%d_%s" % [t_idx, kind]
		t_idx += 1
		var tnode: Node3D = null
		if kind == "oak":
			tnode = R28Trees.add_3d_oak_organic(g, _mats, tname, pos, sc, yaw, Color(0.99, 1.01, 0.94))
		elif kind == "cypress":
			tnode = R28Trees.add_3d_cypress(g, _mats, tname, pos, sc, yaw, Color(0.95, 1.01, 0.94))
		elif kind == "pine_c":
			tnode = R28Trees.add_3d_pine_cluster(g, _mats, tname, pos, sc, yaw, Color(0.96, 1.02, 0.95))
		else:
			tnode = R28Trees.add_3d_pine_tall(g, _mats, tname, pos, sc, yaw, Color(0.98, 1.02, 0.96))
		_upgrade_foliage_to_r29_low_sway(tnode)
		_record_audit(tname, "tree", pos, Vector3(2.8 * sc, 6.2 * sc, 2.8 * sc), pos.y, tnode)

	# Decorative low flowering shrubs near trees & park corners
	var shrub_spots: Array[Vector3] = [
		Vector3(-13.5, CROWN_Y, -14.5), Vector3(13.5, CROWN_Y, -4.0),
		Vector3(-16.0, UPPER_Y, -34.0), Vector3(16.0, UPPER_Y, -34.0),
		Vector3( 22.0, UPPER_Y,  44.0), Vector3(-22.0, UPPER_Y, 44.0),
		Vector3(-32.0, MID_Y, -70.0), Vector3(32.0, MID_Y, -70.0),
		Vector3( 50.0, MID_Y,  62.0), Vector3(-26.0, MID_Y, 74.0),
	]
	for si in range(shrub_spots.size()):
		var sp: Vector3 = shrub_spots[si]
		var tint: Color = Color(1.10, 0.72, 0.80) if (si % 2 == 0) else Color(1.14, 0.94, 0.50)
		var sn: Node3D = R28Trees.add_3d_shrub_flowers(g, _mats, "ParkShrub_%d" % si, sp, 0.92, tint, float(si) * 41.0)
		_upgrade_foliage_to_r29_low_sway(sn)


# ---------------------------------------------------------------------------
# 8. NPCs, Harbor Fish Market Shop Anchor & Scenic Interactions
# ---------------------------------------------------------------------------
func _register_npcs_and_interactions() -> void:
	_shop_anchors = [
		{
			"id": "harbor_market",
			"name": "海港水车鱼市",
			"title": "海港水车鱼市 · 远洋海产与航海补给",
			"service": "item_shop",
			"shop_type": "harbor",
			"npc_id": "owen",
			"pos": Vector3(46.2, HARBOR_Y, 88.8),
			"yaw_deg": -60.0,
			"radius": 2.9,
			"label": "[E] 海港水车鱼市 · 远洋海产与航海补给",
			"prompt": "[E] 海港水车鱼市 · 远洋海产与航海补给",
		}
	]

	_npc_anchors = [
		{
			"id": "morris", "char_key": "morris", "name": "镇长莫里斯", "name_zh": "镇长莫里斯",
			"role": "晨风王都镇长", "service": "", "tier": "+18m",
			"pos": Vector3(0.0, UPPER_Y, 43.5), "yaw_deg": 0.0,
			"shop_id": "", "dialogue_id": "morris_locked",
		},
		{
			"id": "harold", "char_key": "harold", "name": "风车守望者 哈罗德", "name_zh": "风车守望者 哈罗德",
			"role": "顶冠巨风车守望者", "service": "", "tier": "+24m",
			"pos": Vector3(13.0, CROWN_Y, -18.0), "yaw_deg": 135.0,
			"shop_id": "", "dialogue_id": "harold_windmill_talk",
			"lines": [
				"站在 +24m 顶冠圣堂高台仰望这座旋转巨风车，整座四层阶梯环山王都、十八米喷泉广场与海湾巨帆尽收眼底！",
				"风车叶片下缘离顶冠花园足有五米六余，迎着山海海风散步再安心不过。",
			],
		},
		{
			"id": "owen", "char_key": "owen", "name": "海港商贩 欧文", "name_zh": "海港商贩 欧文",
			"role": "水车鱼市掌柜", "service": "item_shop", "tier": "0m",
			"pos": Vector3(48.0, HARBOR_Y, 88.0), "yaw_deg": -60.0,
			"shop_id": "harbor_market", "dialogue_id": "harbor_owen_talk",
			"lines": [
				"欢迎来到 0m 半月海湾水车鱼市！旁边那具十四叶橡木水车正推动着磨坊日夜运转。",
				"三条木栈桥外还泊着两艘白帆快船和一艘三桅大帆船，远洋银鳞鱼和航海补给任你挑选！",
			],
		},
		{
			"id": "guard_rain", "char_key": "guard_rain", "name": "北门卫兵 雷恩", "name_zh": "北门卫兵 雷恩",
			"role": "北城门守卫", "service": "", "tier": "+9m",
			"pos": Vector3(-4.0, MID_Y, -84.0), "yaw_deg": 0.0,
			"shop_id": "", "dialogue_id": "guard_rain_gate_talk",
			"lines": [
				"站稳了，旅人！这里是 +9m 环城大道北门双塔城楼，六米宽的雕花铁甲双门日夜守护着王都北境。",
				"顺着东边演武圆场热热身，或沿四条双跑长阶一路攀登至 +24m 大圣堂吧！",
			],
		},
		{
			"id": "arena_knight", "char_key": "guard_rain", "name": "演武教头 雷诺", "name_zh": "演武教头 雷诺",
			"role": "东外环演武场教头", "service": "", "tier": "+9m",
			"pos": Vector3(70.0, MID_Y + 0.18, -26.0), "yaw_deg": 90.0,
			"shop_id": "", "dialogue_id": "arena_knight_talk",
			"lines": [
				"东侧这座圆形石砌演武场专为晨风护卫与冒险者切磋剑术而建！",
				"北边鲜花露天集市摆满了新鲜水果与风铃花束，练完剑正好去补给一下。",
			],
		},
		{
			"id": "harbor_sailor", "char_key": "patron_a", "name": "码头领航员 贝克", "name_zh": "码头领航员 贝克",
			"role": "半月海湾领航员", "service": "", "tier": "0m",
			"pos": Vector3(-6.5, HARBOR_Y, 105.0), "yaw_deg": 15.0,
			"shop_id": "", "dialogue_id": "harbor_sailor_talk",
			"lines": [
				"西边翡翠海湾的四级大瀑布正从 +24m 顶冠源泉一路奔腾直落海湾深潭！",
				"西南角的海湾石灯塔每夜旋转放光，为三桅帆船和木栈桥护航。",
			],
		},
	]

	# 8 lively strolling villagers: 4 along +18m Upper Ring Boulevard + 4 along +9m Mid Ring Boulevard
	var upper_patrols: Array = [
		{"id": "upper_stroller_1", "char_key": "villager_f", "name": "上城镇民 安娜", "a0":  40.0, "a1": 126.0, "line": "沿着 +18m 上城环道散步，既能向莫里斯镇长问安，又能走上瀑布石桥俯瞰飞瀑！"},
		{"id": "upper_stroller_2", "char_key": "patron_a",   "name": "学者 莱斯",     "a0": 192.0, "a1": 258.0, "line": "总行会图书馆与镇长议事官邸就坐落在 +18m 上城东西两翼的高台之上呢。"},
		{"id": "upper_stroller_3", "char_key": "bard",       "name": "街头乐师 菲利", "a0": 244.0, "a1": 310.0, "line": "中央风铃喷泉的清脆叮当声和四级瀑布的水声交织在一起，真是最动听的交响曲！"},
		{"id": "upper_stroller_4", "char_key": "villager_f", "name": "巡礼者 艾琳",   "a0": 292.0, "a1": 354.0, "line": "沿着南向、西向或东向三条顶冠长阶都能直上 +24m 晨风大圣堂！"},
	]
	for ups in upper_patrols:
		var pd: Dictionary = ups as Dictionary
		var a0: float = float(pd["a0"])
		var a1: float = float(pd["a1"])
		var wps: Array[Vector3] = []
		var steps: int = 6
		for si in range(steps + 1):
			var aa: float = lerpf(a0, a1, float(si) / float(steps))
			var wy: float = UPPER_Y if (aa >= 76.0 and aa <= 104.0) else (UPPER_Y + 0.025)
			wps.append(_polar_v3(45.2, aa, wy))
		for si in range(steps - 1, 0, -1):
			var aa2: float = lerpf(a0, a1, float(si) / float(steps))
			var wy2: float = UPPER_Y if (aa2 >= 76.0 and aa2 <= 104.0) else (UPPER_Y + 0.025)
			wps.append(_polar_v3(45.2, aa2, wy2))
		_npc_anchors.append({
			"id": str(pd["id"]), "char_key": str(pd["char_key"]), "name": str(pd["name"]), "name_zh": str(pd["name"]),
			"role": "+18m 上城行人", "service": "", "kind": "patrol", "tier": "+18m",
			"pos": wps[0], "yaw_deg": -a0, "patrol": wps, "speed": 1.45, "line": str(pd["line"]),
		})

	var mid_patrols: Array = [
		{"id": "mid_stroller_1", "char_key": "patron_b",   "name": "商队随从 马可", "a0": -38.0, "a1":  38.0, "line": "+9m 环山商业拱廊大道把炼金奇珍馆和东演武场连成一体，走起来太宽敞了！"},
		{"id": "mid_stroller_2", "char_key": "villager_f", "name": "花农 莉莉",     "a0":  46.0, "a1": 124.0, "line": "闻到了吗？米娅蜂蜜面包工坊的甜香顺着南环大道一路飘到海湾阶梯了呢。"},
		{"id": "mid_stroller_3", "char_key": "patron_a",   "name": "铁匠学徒 托比", "a0": 152.0, "a1": 228.0, "line": "刚在霍克锻造厂打完钢锭，晚上就去南边二十四米大酒馆听吟游诗人弹唱！"},
		{"id": "mid_stroller_4", "char_key": "patron_b",   "name": "北境巡卫 卡尔", "a0": 236.0, "a1": 314.0, "line": "八座圆形石砌碉楼和北门双塔城楼连成完整的 360 度环形防线，坚不可摧。"},
	]
	for mps in mid_patrols:
		var pd: Dictionary = mps as Dictionary
		var a0: float = float(pd["a0"])
		var a1: float = float(pd["a1"])
		var wps: Array[Vector3] = []
		var steps: int = 6
		for si in range(steps + 1):
			wps.append(_polar_v3(67.2, lerpf(a0, a1, float(si) / float(steps)), MID_Y + 0.025))
		for si in range(steps - 1, 0, -1):
			wps.append(_polar_v3(67.2, lerpf(a0, a1, float(si) / float(steps)), MID_Y + 0.025))
		_npc_anchors.append({
			"id": str(pd["id"]), "char_key": str(pd["char_key"]), "name": str(pd["name"]), "name_zh": str(pd["name"]),
			"role": "+9m 商业街行人", "service": "", "kind": "patrol", "tier": "+9m",
			"pos": wps[0], "yaw_deg": -a0, "patrol": wps, "speed": 1.45, "line": str(pd["line"]),
		})

	_interact_anchors = [
		{
			"id": "central_fountain_plaque", "kind": "tavern", "name": "中央风铃喷泉铭碑",
			"label": "[E] 瞻仰中央风铃喷泉铭文",
			"pos": FOUNTAIN_POS + Vector3(0.0, 0.0, -3.2), "radius": 2.8,
			"line": "三层青铜风铃喷泉坐落于 +18m 环山广场南端，向外俯瞰 +9m 商业环廊与 0m 半月翡翠海湾，回望即见 +24m 顶冠大圣堂。",
		},
		{
			"id": "windmill_terrace_plaque", "kind": "summit_lore", "name": "顶冠巨风车风向标",
			"label": "[E] 查看顶冠巨风车日志",
			"pos": WINDMILL_POS + Vector3(-4.2, 0.0, 3.5), "radius": 2.8,
			"line": "二十三米高巨风车巍然屹立于 +24m 顶冠花园东隅，十二米白帆迎着海风旋转，叶尖距地面五米六以上。",
		},
		{
			"id": "waterfall_aqueduct_plaque", "kind": "chapel_lore", "name": "四级瀑布石桥观景碑",
			"label": "[E] 查看四级飞瀑石桥铭文",
			"pos": _polar_v3(44.2, 132.5, UPPER_Y + 0.025), "radius": 2.8,
			"line": "翡翠泉水自 +24m 顶冠源泉奔涌而下，连续跃过 +18m、+9m 与 0m 三道九米崖壁，最终注入半月海湾深潭！",
		},
		{
			"id": "north_gate_plaque", "kind": "chapel_lore", "name": "北门双塔城楼守望碑",
			"label": "[E] 查看北门城楼守望碑文",
			"pos": NORTH_GATE_POS + Vector3(3.6, 0.0, 4.0), "radius": 2.8,
			"line": "双圆石塔与铆铁橡木城门矗立于 +9m 北城垣中轴，守护着晨风阶梯环山王都的北境商道。",
		},
		{
			"id": "harbor_lighthouse_plaque", "kind": "summit_lore", "name": "西南灯塔航标日志",
			"label": "[E] 查阅海湾石灯塔日志",
			"pos": LIGHTHOUSE_POS + Vector3(4.5, 0.0, 0.5), "radius": 2.8,
			"line": "二十米高的条纹石灯塔昼夜旋转琥珀灯柱，照亮半月海湾的三条木栈桥与三桅大帆船。",
		},
	]
