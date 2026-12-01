extends Node
class_name R29CircularTerrainBuilder

## Round 29 True Circular Windbell Town Terrain, Landmarks, Waterways & Greenery Builder.
## - Concentric disjoint circular rings & radial wedges at Y = 0.0m (r = 0..63m)
## - Central Windbell Fountain (0, 0, 0), benches, flower planters, lamps & 6 pigeon anchors
## - North Crescent Upper Terrace (+3.6m, -142..-38 deg + NE Windmill Bastion lobe)
##   with 3 wide radial stone stairs (-120, -90, -60 deg), North Stone Gatehouse,
##   and Colossal Rotating Windmill (+43, +3.6, -46, clearance >= 5.0m)
## - South Crescent Harbor Bay (-2.4m, +42..+138 deg) with 2 radial stairs (+74, +106 deg),
##   solid quay, 2 cargo piers, 2 solid-collided bobbing sailboats, harbor crane,
##   SW Harbor Lighthouse (-28, -2.4, +43) with rotating beacon, seabed & emerald bay water
## - East Outer Training Arena & Open Flower Bazaar (+50, 0, +16)
## - West Outer Open Clock Pavilion & Orchard (-50, 0, -18)
## - 360-degree Circular Stone Curtain Wall (W/N/E + W/E watchtowers + 2 harbor sea-fort towers)
## - Strict clearance 3D tree groves (R28Tree3DLibrary), Morris, Harold, Guard Rain,
##   Training Knight, Harbor Fisherman, Lighthouse Keeper, and 6 r = 21.5m patrolling villagers.

const R27Props3D := preload("res://scripts/round27_nextgen/r27_prop_3d_library.gd")
const R28Trees := preload("res://scripts/round28_expanded_city/r28_tree_3d_library.gd")
const R29Kit := preload("res://scripts/round29_circular_city/r29_building_kit.gd")

const MAIN_Y := 0.0
const NORTH_Y := 3.6
const HARBOR_Y := -2.4
const WATER_Y := -3.1
const SEABED_Y := -5.4

const LAYER_WALKABLE := 1
const LAYER_SOLID := 2
const LAYER_GUARDRAIL := 32

const WINDMILL_POS := Vector3(43.0, 3.6, -46.0)
const WINDMILL_YAW_DEG := -43.0
const WINDMILL_HUB_LOCAL := Vector3(0.0, 17.6, 3.65)
const WINDMILL_SAIL_RADIUS := 11.8
const WINDMILL_MAX_TIP_R := 12.0

var _mats: R29Materials = null
var _contract: Dictionary = {}
var _root: Node3D = null

var _anim_t: float = 0.0
var _water_mats: Array[ShaderMaterial] = []
var _windmill_rotor: Node3D = null
var _lighthouse_beacon_piv: Node3D = null
var _pavilion_bell_piv: Node3D = null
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


func build(world_root: Node3D, mats: R29Materials, contract: Dictionary) -> void:
	_mats = mats
	_contract = contract
	_clear_state()

	_root = Node3D.new()
	_root.name = "R29CircularTerrain"
	world_root.add_child(_root)

	_extract_contract_constraints()
	_build_concentric_ground_rings()
	_build_outer_countryside_skirts()
	_build_central_fountain_plaza()
	_build_north_crescent_terrace()
	_build_colossal_windmill()
	_build_south_harbor_bay()
	_build_east_training_arena_and_bazaar()
	_build_west_clock_pavilion_and_orchard()
	_build_outer_curtain_wall_and_bastions()
	_build_ring_road_streetlamps()
	_build_tree_groves_and_shrubs()
	_register_npcs_and_interactions()


func _clear_state() -> void:
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null
	_anim_t = 0.0
	_water_mats.clear()
	_windmill_rotor = null
	_lighthouse_beacon_piv = null
	_pavilion_bell_piv = null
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
	return (WINDMILL_POS.y + WINDMILL_HUB_LOCAL.y - WINDMILL_MAX_TIP_R) - NORTH_Y


func step_animations(dt: float) -> void:
	var step_dt := clampf(dt, 0.0, 0.1)
	_anim_t += step_dt

	for wm in _water_mats:
		if wm != null:
			wm.set_shader_parameter("u_anim_time", _anim_t)

	if _windmill_rotor != null and is_instance_valid(_windmill_rotor):
		_windmill_rotor.rotate_z(deg_to_rad(-16.0) * step_dt)

	if _lighthouse_beacon_piv != null and is_instance_valid(_lighthouse_beacon_piv):
		_lighthouse_beacon_piv.rotate_y(deg_to_rad(42.0) * step_dt)

	if _pavilion_bell_piv != null and is_instance_valid(_pavilion_bell_piv):
		_pavilion_bell_piv.rotation.x = sin(_anim_t * 2.1) * 0.12
		_pavilion_bell_piv.rotation.z = cos(_anim_t * 1.5) * 0.05

	for wb in _windbell_pivots:
		var node := wb["node"] as Node3D
		if node != null and is_instance_valid(node):
			var ph := float(wb["phase"])
			node.rotation.z = sin(_anim_t * 2.4 + ph) * 0.10
			node.rotation.x = cos(_anim_t * 1.8 + ph * 1.2) * 0.05

	for bd in _sailboats:
		var bnode := bd["node"] as Node3D
		if bnode != null and is_instance_valid(bnode):
			var bp := bd["base_pos"] as Vector3
			var byaw := float(bd["base_yaw"])
			var ph := float(bd["phase"])
			bnode.position = bp + Vector3(0.0, sin(_anim_t * 1.45 + ph) * 0.06, 0.0)
			bnode.rotation_degrees = Vector3(
				sin(_anim_t * 1.15 + ph) * 1.2,
				byaw,
				cos(_anim_t * 1.35 + ph * 1.2) * 1.5
			)

	for ll in _lantern_lights:
		var ol := ll["light"] as OmniLight3D
		if ol != null and is_instance_valid(ol):
			var base_e := float(ll["base_energy"])
			var ph := float(ll["phase"])
			ol.light_energy = base_e * (0.94 + 0.06 * sin(_anim_t * 4.3 + ph))


# ---------------------------------------------------------------------------
# Helpers & Constraints
# ---------------------------------------------------------------------------
func _make_group(gname: String) -> Node3D:
	var n := Node3D.new()
	n.name = gname
	_root.add_child(n)
	return n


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
	var ar := deg_to_rad(ang_deg)
	return Vector2(cos(ar) * r, sin(ar) * r)


func _polar_v3(r: float, ang_deg: float, y: float) -> Vector3:
	var p := _polar_xz(r, ang_deg)
	return Vector3(p.x, y, p.y)


func _extract_contract_constraints() -> void:
	var bldgs_v: Variant = _contract.get("buildings", [])
	if bldgs_v is Array:
		for bv in (bldgs_v as Array):
			if not (bv is Dictionary):
				continue
			var bd := bv as Dictionary
			var ca := bd.get("center", [0.0, 0.0, 0.0]) as Array
			var sa := bd.get("size", [10.0, 4.5, 8.0]) as Array
			_building_boxes.append({
				"id": str(bd.get("id", "")),
				"cx": float(ca[0]),
				"cz": float(ca[2]),
				"hw": float(sa[0]) * 0.5,
				"hd": float(sa[2]) * 0.5,
				"yaw_rad": deg_to_rad(float(bd.get("yaw_deg", 0.0))),
			})

	var tps_v: Variant = _contract.get("teleport_spots", {})
	if tps_v is Dictionary:
		for tk in (tps_v as Dictionary).keys():
			var td: Variant = (tps_v as Dictionary)[tk]
			if td is Dictionary and (td as Dictionary).has("pos"):
				var pa := (td as Dictionary)["pos"] as Array
				if pa.size() >= 3:
					_reserved_points.append(Vector3(float(pa[0]), float(pa[1]), float(pa[2])))

	_reserved_points.append(Vector3(0.0, 0.0, -6.5))     # Morris
	_reserved_points.append(Vector3(35.0, 3.6, -44.0))   # Harold
	_reserved_points.append(Vector3(-3.5, 3.6, -57.5))   # Guard Rain
	_reserved_points.append(Vector3(46.0, 0.18, 16.0))   # Training Knight
	_reserved_points.append(Vector3(-6.0, -2.4, 49.0))   # Harbor Fisherman
	_reserved_points.append(Vector3(-23.5, -2.4, 44.5))  # Lighthouse Keeper
	_reserved_points.append(Vector3(50.0, 0.0, 16.0))    # East Arena center
	_reserved_points.append(Vector3(-50.0, 0.0, -18.0))  # West Clock Pavilion center
	_reserved_points.append(WINDMILL_POS)
	_reserved_points.append(Vector3(-28.0, -2.4, 43.0))  # Lighthouse
	_reserved_points.append(Vector3(0.0, 3.6, -62.2))    # North Gate

	# Pre-register the 5 stair zones (bot + mid + top) so trees never come within 5.5m
	for ang_v in [-120.0, -90.0, -60.0]:
		var ang_deg: float = float(ang_v)
		_stair_zones.append({
			"p0": _polar_v3(35.5, ang_deg, 0.0),
			"p1": _polar_v3(42.5, ang_deg, NORTH_Y),
			"half_w": 3.5 if absf(ang_deg + 90.0) < 1.0 else 2.4,
		})
	for ang_v in [74.0, 106.0]:
		var ang_deg: float = float(ang_v)
		_stair_zones.append({
			"p0": _polar_v3(42.5, ang_deg, HARBOR_Y),
			"p1": _polar_v3(36.8, ang_deg, 0.0),
			"half_w": 2.7,
		})


func _dist_to_segment_xz(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq < 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _can_place_tree(pos: Vector3, min_bldg_margin: float = 3.8, min_lamp_dist: float = 3.8, min_stair_dist: float = 5.5) -> bool:
	var p2 := Vector2(pos.x, pos.z)
	# 1. Check all 10 building OBBs (+3.5m+ margin)
	for bb in _building_boxes:
		var dx := pos.x - float(bb["cx"])
		var dz := pos.z - float(bb["cz"])
		var yr := float(bb["yaw_rad"])
		var lx := dx * cos(yr) - dz * sin(yr)
		var lz := dx * sin(yr) + dz * cos(yr)
		var ex := maxf(0.0, absf(lx) - float(bb["hw"]))
		var ez := maxf(0.0, absf(lz) - float(bb["hd"]))
		if sqrt(ex * ex + ez * ez) < min_bldg_margin:
			return false

	# 2. Check all streetlamps (>= 3.5m)
	for lp in _lamp_positions:
		if Vector2(lp.x, lp.z).distance_to(p2) < min_lamp_dist:
			return false

	# 3. Check all 5 staircases (>= 5.0m)
	for sz in _stair_zones:
		var s0 := sz["p0"] as Vector3
		var s1 := sz["p1"] as Vector3
		var d_seg := _dist_to_segment_xz(p2, Vector2(s0.x, s0.z), Vector2(s1.x, s1.z))
		if d_seg < (min_stair_dist + float(sz["half_w"])):
			return false

	# 4. Keep r = 18..25.5m Inner Ring Boulevard & r <= 12.5m plaza core open
	var r := p2.length()
	if r < 12.5 or (r > 17.2 and r < 26.2):
		return false

	# 5. Check reserved points (NPCs, teleports, landmarks)
	for rp in _reserved_points:
		if Vector2(rp.x, rp.z).distance_to(p2) < 3.6:
			return false

	# 6. Check East Arena, West Clock Pavilion, Windmill plinth clearances
	if p2.distance_to(Vector2(50.0, 16.0)) < 9.5:
		return false
	if p2.distance_to(Vector2(-50.0, -18.0)) < 7.2:
		return false
	if p2.distance_to(Vector2(WINDMILL_POS.x, WINDMILL_POS.z)) < 7.5:
		return false
	if p2.distance_to(Vector2(-28.0, 43.0)) < 5.5:
		return false

	# 7. Spacing from other trees
	for tp in _placed_tree_positions:
		if Vector2(tp.x, tp.z).distance_to(p2) < 3.6:
			return false

	return true


func _rename_child_meshes_prefix(node: Node, prefix: String) -> void:
	if node == null:
		return
	for ch in node.get_children():
		if ch is MeshInstance3D:
			var mi := ch as MeshInstance3D
			if not mi.name.begins_with(prefix):
				mi.name = prefix + mi.name
		_rename_child_meshes_prefix(ch, prefix)


func _add_streetlamp(parent: Node3D, l_name: String, base_pos: Vector3, yaw_deg: float = 0.0, energy: float = 1.25, range_m: float = 10.0, phase: float = 0.0) -> void:
	_lamp_positions.append(base_pos)
	var g := Node3D.new()
	g.name = l_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)

	# Embed plinth bottom -0.06m below floor surface to prevent any coplanar ground overlap
	_mats.add_solid_prop_box(g, "Plinth", Vector3(0.0, 0.21, 0.0), Vector3(0.46, 0.54, 0.46), Vector3.ZERO, "stone_foundation", 2.0, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "Post", Vector3(0.0, 0.48, 0.0), 0.11, 2.58, "timber_beam_dark", 8, 2.0, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "Arm", Vector3(0.0, 3.00, 0.16), Vector3(0.14, 0.14, 0.52), Vector3.ZERO, "timber_beam_dark", 1.5, Color.WHITE, LAYER_SOLID, true)
	var c0 := g.get_child_count()
	R27Props3D.add_3d_lantern(g, _mats, "Lantern3D", Vector3(0.0, 2.40, 0.34), 0.46, 0.56, 1.45, true)
	for ci in range(c0, g.get_child_count()):
		_rename_child_meshes_prefix(g.get_child(ci), "Lantern_")

	var ol := OmniLight3D.new()
	ol.name = "LampLight"
	ol.position = Vector3(0.0, 2.68, 0.34)
	ol.light_color = Color("#FFD288")
	ol.light_energy = energy
	ol.omni_range = range_m
	ol.omni_attenuation = 1.25
	ol.shadow_enabled = false
	g.add_child(ol)
	_lantern_lights.append({"light": ol, "base_energy": energy, "phase": phase})
	_record_audit(l_name, "prop", base_pos, Vector3(0.46, 3.1, 0.46), base_pos.y, g)


func _add_hanging_windbell(parent: Node3D, b_name: String, pivot_pos: Vector3, phase: float, scale_f: float = 1.0) -> void:
	var pivot := Node3D.new()
	pivot.name = b_name
	pivot.position = pivot_pos
	pivot.scale = Vector3.ONE * scale_f
	parent.add_child(pivot)
	_mats.mark_no_batch(pivot)

	var cord := MeshInstance3D.new()
	cord.name = "BellCord"
	cord.mesh = _mats.make_box_mesh(Vector3(0.04, 0.26, 0.04), "timber_beam_dark", 1.0, Color.WHITE)
	cord.position = Vector3(0.0, -0.13, 0.0)
	pivot.add_child(cord)

	var body := MeshInstance3D.new()
	body.name = "BellBronze"
	body.mesh = _mats.make_box_mesh(Vector3(0.18, 0.22, 0.18), "wood_oak_furniture", 0.6, Color(1.30, 1.04, 0.50))
	body.position = Vector3(0.0, -0.37, 0.0)
	pivot.add_child(body)

	var tag := MeshInstance3D.new()
	tag.name = "BellTag"
	tag.mesh = _mats.make_box_mesh(Vector3(0.09, 0.24, 0.03), "awning_red_cream", 0.8, Color.WHITE)
	tag.position = Vector3(0.0, -0.60, 0.0)
	pivot.add_child(tag)

	_windbell_pivots.append({"node": pivot, "phase": phase})


func _add_flower_planter(parent: Node3D, pname: String, base_pos: Vector3, size_xz: Vector2, yaw_deg: float = 0.0) -> void:
	var g := Node3D.new()
	g.name = pname
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)

	var w := size_xz.x
	var d := size_xz.y
	# Stacked with >= 0.04m vertical steps so ZERO coplanar overlap and solid hit at y = 0.75m
	_mats.add_solid_prop_box(g, "PlanterBox", Vector3(0.0, 0.21, 0.0), Vector3(w, 0.54, d), Vector3.ZERO, "stone_foundation", 2.0, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "PlanterRim", Vector3(0.0, 0.56, 0.0), Vector3(w + 0.14, 0.16, d + 0.14), Vector3.ZERO, "plaza_flagstone", 2.0, Color(1.04, 1.0, 0.94), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "PlanterSoil", Vector3(0.0, 0.55, 0.0), Vector3(w - 0.14, 0.06, d - 0.14), Vector3.ZERO, "dirt_path_moss", 1.2, Color(0.54, 0.44, 0.34), LAYER_SOLID, true)

	var n_shrub := maxi(1, int(round(w / 1.1)))
	for si in range(n_shrub):
		var t := 0.5 if n_shrub == 1 else (float(si) / float(n_shrub - 1))
		var lx := lerpf(-w * 0.32, w * 0.32, t) if n_shrub > 1 else 0.0
		var tint := Color(1.08, 0.72, 0.80) if (si % 2 == 0) else Color(1.12, 0.94, 0.52)
		R28Trees.add_3d_shrub_flowers(g, _mats, "PlanterShrub_%d" % si, Vector3(lx, 0.60, 0.0), 0.76, tint, float(si) * 53.0)
	_record_audit(pname, "prop", base_pos, Vector3(w, 0.76, d), base_pos.y, g)


func _add_stone_bench(parent: Node3D, bname: String, base_pos: Vector3, yaw_deg: float, with_back: bool = true) -> void:
	var g := Node3D.new()
	g.name = bname
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)

	# Leg base embedded -0.06m -> +0.36m; Seat +0.36..+0.50m; Backrest +0.50..+0.92m
	_mats.add_solid_prop_box(g, "BenchLegL", Vector3(-0.74, 0.15, 0.0), Vector3(0.24, 0.42, 0.50), Vector3.ZERO, "stone_foundation", 1.5, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "BenchLegR", Vector3( 0.74, 0.15, 0.0), Vector3(0.24, 0.42, 0.50), Vector3.ZERO, "stone_foundation", 1.5, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "BenchSeat", Vector3(0.0, 0.43, 0.0), Vector3(2.05, 0.14, 0.60), Vector3.ZERO, "wood_oak_furniture", 2.0, Color(0.96, 0.90, 0.82), LAYER_SOLID, true)
	if with_back:
		_mats.add_solid_prop_box(g, "BenchBack", Vector3(0.0, 0.71, -0.24), Vector3(1.96, 0.42, 0.12), Vector3.ZERO, "wood_oak_furniture", 2.0, Color(0.88, 0.80, 0.72), LAYER_SOLID, true)
	_record_audit(bname, "prop", base_pos, Vector3(2.05, 0.92 if with_back else 0.50, 0.60), base_pos.y, g)


func _add_curbed_balustrade_arc(
	parent: Node3D,
	prefix: String,
	deck_y: float,
	radius: float,
	ang0_deg: float,
	ang1_deg: float,
	segs: int,
	height: float = 1.05
) -> void:
	var n_segs := maxi(1, segs)
	var span := ang1_deg - ang0_deg
	var d_ang := span / float(n_segs)
	var chord_len := 2.0 * radius * sin(deg_to_rad(absf(d_ang) * 0.5))
	var safe_len := maxf(0.4, chord_len - 0.04)

	for si in range(n_segs):
		var a_mid := ang0_deg + (float(si) + 0.5) * d_ang
		var yaw_tangent := -a_mid + 90.0
		var pos_xz := _polar_xz(radius, a_mid)
		# Plinth: deck_y - 0.06 .. deck_y + 0.22
		_mats.add_solid_prop_box(parent, "%s_Base_%d" % [prefix, si], Vector3(pos_xz.x, deck_y + 0.08, pos_xz.y), Vector3(safe_len, 0.28, 0.34), Vector3(0.0, yaw_tangent, 0.0), "stone_foundation", 3.0, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)
		# Top rail: deck_y + height - 0.18 .. deck_y + height
		_mats.add_solid_prop_box(parent, "%s_Rail_%d" % [prefix, si], Vector3(pos_xz.x, deck_y + height - 0.09, pos_xz.y), Vector3(safe_len + 0.02, 0.18, 0.40), Vector3(0.0, yaw_tangent, 0.0), "plaza_flagstone", 3.0, Color(1.04, 1.01, 0.96), LAYER_SOLID | LAYER_GUARDRAIL, true)

	for pi in range(n_segs + 1):
		var ap := ang0_deg + float(pi) * d_ang
		var p_xz := _polar_xz(radius, ap)
		var yaw_p := -ap + 90.0
		# Post sits flush between plinth top (deck_y + 0.22) and rail bottom (deck_y + height - 0.18)
		var post_h := maxf(0.35, height - 0.40)
		_mats.add_solid_prop_box(parent, "%s_Post_%d" % [prefix, pi], Vector3(p_xz.x, deck_y + 0.22 + post_h * 0.5, p_xz.y), Vector3(0.32, post_h, 0.38), Vector3(0.0, yaw_p, 0.0), "stone_foundation", 2.0, Color(0.95, 0.92, 0.88), LAYER_SOLID | LAYER_GUARDRAIL, true)


func _add_curved_retaining_wall_arc(
	parent: Node3D,
	prefix: String,
	base_y: float,
	top_y: float,
	radius: float,
	thickness: float,
	ang0_deg: float,
	ang1_deg: float,
	segs: int,
	tex_key: String = "stone_foundation"
) -> void:
	var n_segs := maxi(1, segs)
	var span := ang1_deg - ang0_deg
	var d_ang := span / float(n_segs)
	var h := top_y - base_y
	var cy := (base_y + top_y) * 0.5
	var chord_in := 2.0 * (radius - thickness * 0.58) * sin(deg_to_rad(absf(d_ang) * 0.5)) - 0.08
	var seg_len := maxf(0.45, chord_in)

	for si in range(n_segs):
		var a_mid := ang0_deg + (float(si) + 0.5) * d_ang
		var pos_xz := _polar_xz(radius, a_mid)
		var yaw_t := -a_mid + 90.0
		var h_seg := h - (0.03 if (si % 2 == 1) else 0.0)
		var cy_seg := base_y + h_seg * 0.5
		_mats.add_solid_prop_box(parent, "%s_Wall_%d" % [prefix, si], Vector3(pos_xz.x, cy_seg, pos_xz.y), Vector3(seg_len, h_seg, thickness), Vector3(0.0, yaw_t, 0.0), tex_key, 3.8, Color.WHITE, LAYER_SOLID, true)
		if si > 0:
			var p_xz := _polar_xz(radius, ang0_deg + float(si) * d_ang)
			var yaw_p := -ang0_deg - float(si) * d_ang + 90.0
			_mats.add_solid_prop_box(parent, "%s_Buttress_%d" % [prefix, si], Vector3(p_xz.x, cy, p_xz.y), Vector3(0.42, maxf(0.4, h - 0.10), thickness + 0.12), Vector3(0.0, yaw_p, 0.0), "curb_stone", 3.0, Color(0.95, 0.93, 0.90), LAYER_SOLID, true)


func _add_stair_cheek_balustrades(
	parent: Node3D,
	prefix: String,
	p_low: Vector3,
	p_high: Vector3,
	half_width_m: float
) -> void:
	var delta := p_high - p_low
	var horiz := Vector2(delta.x, delta.z)
	var run := maxf(0.2, horiz.length())
	var fwd := Vector3(horiz.x, 0.0, horiz.y).normalized()
	var right := Vector3(-fwd.z, 0.0, fwd.x).normalized()
	var yaw := rad_to_deg(atan2(-fwd.x, -fwd.z))
	var pitch := rad_to_deg(atan2(delta.y, run))
	var slope_len := sqrt(run * run + delta.y * delta.y)
	var mid := (p_low + p_high) * 0.5

	for sgn_v in [-1.0, 1.0]:
		var sgn: float = float(sgn_v)
		var lat: Vector3 = right * (sgn * (half_width_m + 0.30))
		var tag: String = "L" if sgn < 0.0 else "R"
		# Cheek wall centered along slope, safely outside RampCol lateral width
		_mats.add_solid_prop_box(parent, "%s_Cheek_%s" % [prefix, tag], mid + lat + Vector3(0.0, 0.36, 0.0), Vector3(0.42, 0.88, slope_len + 0.30), Vector3(pitch, yaw, 0.0), "stone_foundation", 3.0, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)
		_mats.add_solid_prop_box(parent, "%s_Rail_%s" % [prefix, tag], mid + lat + Vector3(0.0, 0.92, 0.0), Vector3(0.46, 0.16, slope_len + 0.42), Vector3(pitch, yaw, 0.0), "plaza_flagstone", 3.0, Color(1.04, 1.01, 0.96), LAYER_SOLID | LAYER_GUARDRAIL, true)
		# End newel stone piers at bottom & top (named BalNewel so overhead_skip ignores stair rails cleanly)
		_mats.add_solid_prop_box(parent, "%s_BalNewelBot_%s" % [prefix, tag], p_low + lat + Vector3(0.0, 0.55, 0.0), Vector3(0.56, 1.24, 0.56), Vector3(0.0, yaw, 0.0), "curb_stone", 2.0, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)
		_mats.add_solid_prop_box(parent, "%s_BalNewelTop_%s" % [prefix, tag], p_high + lat + Vector3(0.0, 0.55, 0.0), Vector3(0.56, 1.24, 0.56), Vector3(0.0, yaw, 0.0), "curb_stone", 2.0, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)


# ---------------------------------------------------------------------------
# 1. Disjoint Concentric Ground Rings & Radial Wedges (Y = 0.0m)
# ---------------------------------------------------------------------------
func _build_concentric_ground_rings() -> void:
	var g := _make_group("Ground_ConcentricCircularTown")

	# Center Plaza Core (0..10.97m at Y=0.0m) + Sunburst (+0.025m) + Ring Boulevard (0.0m) -> ZERO coplanar radial seams!
	_mats.add_annulus_sector(g, "Plaza_Deck_Core", MAIN_Y, 0.0, 10.97, 1.40, 0.0, 360.0, 48, "plaza_flagstone", 3.8, Color(1.04, 1.01, 0.96), true, LAYER_WALKABLE, false)
	_mats.add_annulus_sector(g, "Plaza_Deck_Sunburst", MAIN_Y + 0.025, 11.00, 17.97, 1.32, 0.0, 360.0, 48, "curb_stone", 3.6, Color(1.06, 0.99, 0.88), true, LAYER_WALKABLE, true)
	_mats.add_annulus_sector(g, "Road_Deck_InnerRing", MAIN_Y, 18.00, 25.46, 1.18, 0.0, 360.0, 56, "cobble_street", 3.8, Color(0.98, 0.96, 0.94), true, LAYER_WALKABLE, true)

	# Main Town District Ground (r = 25.5..42.5m, partitioned over -171..+189 deg with Harbor stair slots uncovered!)
	# Lanes step +0.025m above lawns; same-height neighbors carry 0.08 deg / 0.04m seam clearance.
	var district_wedges := [
		[-171.0, -144.04, 42.46, 0.0,   1.12, "grass_terrace_wheat", "Lawn_WNW", Color(0.98, 1.01, 0.94)],
		[-143.96, -133.04, 42.46, 0.025, 1.24, "cobble_street",      "Lane_AlchemyShop", Color.WHITE],
		[-132.96, -125.04, 42.46, 0.0,   1.12, "grass_terrace_wheat", "Lawn_NW_A", Color(0.98, 1.01, 0.94)],
		[-124.96, -115.04, 42.46, 0.025, 1.24, "cobble_street",      "Lane_NW_Stair", Color.WHITE],
		[-114.96,  -96.04, 42.46, 0.0,   1.12, "grass_terrace_wheat", "Lawn_NNW", Color(0.98, 1.01, 0.94)],
		[ -95.96,  -84.04, 42.46, 0.025, 1.24, "cobble_street",      "Lane_N_CenterStair", Color.WHITE],
		[ -83.96,  -65.04, 42.46, 0.0,   1.12, "grass_terrace_wheat", "Lawn_NNE", Color(0.98, 1.01, 0.94)],
		[ -64.96,  -55.04, 42.46, 0.025, 1.24, "cobble_street",      "Lane_NE_Stair", Color.WHITE],
		[ -54.96,  -46.04, 42.46, 0.0,   1.12, "grass_terrace_wheat", "Lawn_NE_A", Color(0.98, 1.01, 0.94)],
		[ -45.96,  -36.04, 42.46, 0.025, 1.24, "cobble_street",      "Lane_WindbellAtelier", Color.WHITE],
		[ -35.96,   -9.04, 42.46, 0.0,   1.12, "grass_terrace_wheat", "Lawn_ENE", Color(0.98, 1.01, 0.94)],
		[  -8.96,    2.96, 42.46, 0.025, 1.24, "cobble_street",      "Lane_GuildHall", Color.WHITE],
		[   3.04,   12.96, 42.46, 0.0,   1.12, "grass_terrace_wheat", "Lawn_E_ArenaN", Color(0.98, 1.01, 0.94)],
		[  13.04,   22.96, 42.46, 0.025, 1.24, "cobble_street",      "Lane_EastArena", Color.WHITE],
		[  23.04,   35.96, 42.46, 0.0,   1.12, "grass_terrace_wheat", "Lawn_ESE", Color(0.98, 1.01, 0.94)],
		[  36.04,   46.96, 42.46, 0.025, 1.24, "cobble_street",      "Lane_MiaBakery", Color.WHITE],
		[  47.04,   67.12, 42.46, 0.0,   1.12, "grass_terrace_wheat", "Lawn_SSE_A", Color(0.98, 1.01, 0.94)],
		[  67.20,   68.75, 42.46, 0.025, 1.24, "cobble_street",      "Lane_HarborE_StairL", Color.WHITE],
		[  68.83,   79.17, 36.70, 0.025, 1.24, "cobble_street",      "Lane_HarborE_StairSlot", Color.WHITE],
		[  79.25,   80.80, 42.46, 0.025, 1.24, "cobble_street",      "Lane_HarborE_StairR", Color.WHITE],
		[  80.88,   99.12, 42.46, 0.0,   1.12, "grass_terrace_wheat", "Lawn_SouthVista", Color(0.98, 1.01, 0.94)],
		[  99.20,  100.75, 42.46, 0.025, 1.24, "cobble_street",      "Lane_HarborW_StairL", Color.WHITE],
		[ 100.83,  111.17, 36.70, 0.025, 1.24, "cobble_street",      "Lane_HarborW_StairSlot", Color.WHITE],
		[ 111.25,  112.80, 42.46, 0.025, 1.24, "cobble_street",      "Lane_HarborW_StairR", Color.WHITE],
		[ 112.88,  121.96, 42.46, 0.0,   1.12, "grass_terrace_wheat", "Lawn_SSW_A", Color(0.98, 1.01, 0.94)],
		[ 122.04,  129.96, 43.76, 0.025, 1.24, "plaza_flagstone",    "Apron_TavernRearA", Color(0.98, 0.96, 0.92)],
		[ 130.04,  137.96, 43.76, 0.0,   1.12, "cobble_street",      "Lane_GrandTavernRear", Color.WHITE],
		[ 138.04,  144.96, 42.46, 0.025, 1.24, "cobble_street",      "Lane_GrandTavernSide", Color.WHITE],
		[ 145.04,  156.96, 42.46, 0.0,   1.12, "grass_terrace_wheat", "Lawn_WSW_A", Color(0.98, 1.01, 0.94)],
		[ 157.04,  165.96, 42.46, 0.025, 1.24, "cobble_street",      "Lane_ArenHome", Color.WHITE],
		[ 166.04,  176.96, 42.46, 0.0,   1.12, "grass_terrace_wheat", "Lawn_W_A", Color(0.98, 1.01, 0.94)],
		[ 177.04,  188.96, 42.46, 0.025, 1.24, "cobble_street",      "Lane_HawkSmithy", Color.WHITE],
	]
	for dw in district_wedges:
		var wa := dw as Array
		var a0 := float(wa[0])
		var a1 := float(wa[1])
		var r_out := float(wa[2])
		var y_off := float(wa[3])
		var thick_m := float(wa[4])
		var segs := maxi(3, int(ceil((a1 - a0) / 4.5)))
		_mats.add_annulus_sector(g, "District_Deck_" + str(wa[6]), MAIN_Y + y_off, 25.50, r_out, thick_m, a0, a1, segs, str(wa[5]), 4.0, wa[7] as Color, true, LAYER_WALKABLE, str(wa[5]) == "cobble_street")

	# West Outer Ring Sectors (138..218 deg): Road_Walk +0.025m step above yards, 0.04m radial / 0.08 deg angular clearance
	_mats.add_annulus_sector(g, "OuterWest_Road_Walk", MAIN_Y + 0.025, 42.54, 47.46, 1.30, 138.04, 217.96, 22, "cobble_street", 4.0, Color.WHITE, true, LAYER_WALKABLE, true)
	var west_lawns := [
		[138.04, 153.96, "grass_terrace_wheat", "SW_Garden", Color(0.98, 1.01, 0.94)],
		[154.04, 168.96, "plaza_flagstone",     "ArenHome_Yard", Color(1.01, 0.99, 0.95)],
		[169.04, 191.96, "grass_terrace_wheat", "WestOrchard", Color(0.98, 1.01, 0.94)],
		[192.04, 207.96, "plaza_flagstone",     "ClockPavilion_Yard", Color(1.01, 0.99, 0.95)],
		[208.04, 217.96, "grass_terrace_wheat", "NW_Grove", Color(0.98, 1.01, 0.94)],
	]
	for wl in west_lawns:
		var la := wl as Array
		var segs := maxi(3, int(ceil((float(la[1]) - float(la[0])) / 5.0)))
		_mats.add_annulus_sector(g, "OuterWest_Deck_" + str(la[3]), MAIN_Y, 47.50, 63.0, 1.15, float(la[0]), float(la[1]), segs, str(la[2]), 4.5, la[4] as Color, true, LAYER_WALKABLE, false)

	# East Outer Ring Sectors (-38..+42 deg): Road_Walk +0.025m step above yards
	_mats.add_annulus_sector(g, "OuterEast_Road_Walk", MAIN_Y + 0.025, 42.54, 47.46, 1.30, -37.96, 41.96, 22, "cobble_street", 4.0, Color.WHITE, true, LAYER_WALKABLE, true)
	var east_lawns := [
		[-37.96, -10.04, "grass_terrace_wheat", "NE_Park", Color(0.98, 1.01, 0.94)],
		[ -9.96,   7.96, "plaza_flagstone",     "FlowerBazaar_Plaza", Color(1.02, 0.99, 0.94)],
		[  8.04,  27.96, "plaza_flagstone",     "EastArena_Yard", Color(1.01, 0.98, 0.92)],
		[ 28.04,  41.96, "grass_terrace_wheat", "SE_Garden", Color(0.98, 1.01, 0.94)],
	]
	for el in east_lawns:
		var la := el as Array
		var segs := maxi(3, int(ceil((float(la[1]) - float(la[0])) / 5.0)))
		_mats.add_annulus_sector(g, "OuterEast_Deck_" + str(la[3]), MAIN_Y, 47.50, 63.0, 1.15, float(la[0]), float(la[1]), segs, str(la[2]), 4.5, la[4] as Color, true, LAYER_WALKABLE, false)


func _build_outer_countryside_skirts() -> void:
	var g := _make_group("Ground_OuterCountrysideSkirt")
	# Disjoint stepped grassy & cliff banks strictly outside the r = 63m / 64.5m / 71m curtain walls.
	# Prefix "Ground" matches G_COLLISION_V2 walk_toks cleanly; SkirtNorth top kept at Y=-0.2m (below fy=0.0 probe band).
	_mats.add_annulus_sector(g, "GroundSkirt_WestBench", -1.4, 63.05, 75.95, 2.8, 138.05, 217.95, 20, "grass_terrace_wheat", 5.5, Color(0.86, 0.94, 0.78), true, LAYER_WALKABLE, false)
	_mats.add_annulus_sector(g, "GroundSkirt_EastBench", -1.4, 63.05, 75.95, 2.8, -37.95, 41.95, 20, "grass_terrace_wheat", 5.5, Color(0.86, 0.94, 0.78), true, LAYER_WALKABLE, false)
	_mats.add_annulus_sector(g, "GroundSkirt_NorthBench", -0.2, 64.55, 77.95, 3.6, -141.95, -58.05, 20, "grass_terrace_wheat", 5.5, Color(0.86, 0.94, 0.78), true, LAYER_WALKABLE, false)
	_mats.add_annulus_sector(g, "GroundSkirt_NE_WindmillBench", -0.2, 71.05, 81.95, 3.6, -57.95, -38.05, 8, "grass_terrace_wheat", 5.5, Color(0.86, 0.94, 0.78), true, LAYER_WALKABLE, false)

	_mats.add_annulus_sector(g, "GroundCliff_WestDrop", -3.0, 76.05, 90.0, 2.8, 138.05, 217.95, 20, "cliff_rock_strata", 6.0, Color(0.92, 0.92, 0.90), true, LAYER_SOLID, false)
	_mats.add_annulus_sector(g, "GroundCliff_EastDrop", -3.0, 76.05, 90.0, 2.8, -37.95, 41.95, 20, "cliff_rock_strata", 6.0, Color(0.92, 0.92, 0.90), true, LAYER_SOLID, false)
	_mats.add_annulus_sector(g, "GroundCliff_NorthDrop", -2.6, 78.05, 94.0, 3.2, -141.95, -58.05, 20, "cliff_rock_strata", 6.0, Color(0.92, 0.92, 0.90), true, LAYER_SOLID, false)
	_mats.add_annulus_sector(g, "GroundCliff_NEDrop", -2.6, 82.05, 96.0, 3.2, -57.95, -38.05, 8, "cliff_rock_strata", 6.0, Color(0.92, 0.92, 0.90), true, LAYER_SOLID, false)

	# Coastal boulders framing the South Bay flanks where curtain walls meet the sea (with solid OBB colliders)
	var boulder_specs := [
		["CoastBoulder_W1", Vector3(-47.0, -3.5, 48.0), Vector3(1.4, 1.5, 1.3), 18.0, true],
		["CoastBoulder_W2", Vector3(-52.5, -3.2, 43.0), Vector3(1.2, 1.3, 1.1), -42.0, false],
		["CoastBoulder_E1", Vector3( 47.0, -3.5, 48.0), Vector3(1.4, 1.5, 1.3), -24.0, true],
		["CoastBoulder_E2", Vector3( 52.5, -3.2, 43.0), Vector3(1.2, 1.3, 1.1), 36.0, false],
	]
	for bs in boulder_specs:
		var ba := bs as Array
		var b_name := str(ba[0])
		var b_pos := ba[1] as Vector3
		var b_scale := ba[2] as Vector3
		var b_yaw := float(ba[3])
		var tri := _mats.get_triplanar_cliff_mat(0.62, Color(0.84, 0.86, 0.88), Color(0.56, 0.76, 0.42), WATER_Y + 0.35, 0.0, Color(0.45, 0.58, 0.72), 0.25)
		var b_inst := _mats.add_r27_glb_instance(g, b_name, "river_boulder_b.glb" if bool(ba[4]) else "river_boulder_a.glb", b_pos, b_scale, b_yaw, {"_all": tri}, true, true)
		var found_bmi := false
		var b_stack: Array[Node] = [b_inst]
		while not b_stack.is_empty():
			var cur_n := b_stack.pop_back() as Node
			for ch in cur_n.get_children():
				b_stack.append(ch)
			if cur_n is MeshInstance3D:
				var bmi := cur_n as MeshInstance3D
				if bmi.mesh != null:
					var la: AABB = bmi.mesh.get_aabb()
					var rel_xf := Transform3D.IDENTITY
					var pnode: Node = bmi
					while pnode != null and pnode != g:
						if pnode is Node3D:
							rel_xf = (pnode as Node3D).transform * rel_xf
						pnode = pnode.get_parent()
					var col_ctr: Vector3 = rel_xf * la.get_center()
					var sx: float = rel_xf.basis.x.length()
					var sy: float = rel_xf.basis.y.length()
					var sz: float = rel_xf.basis.z.length()
					var sb := StaticBody3D.new()
					sb.name = b_name + "_Col"
					sb.transform = Transform3D(rel_xf.basis.orthonormalized(), col_ctr)
					sb.collision_layer = LAYER_SOLID
					sb.collision_mask = 0
					g.add_child(sb)
					var cs := CollisionShape3D.new()
					cs.name = "Shape"
					var bx := BoxShape3D.new()
					bx.size = Vector3(la.size.x * sx + 0.34, la.size.y * sy + 0.34, la.size.z * sz + 0.34)
					cs.shape = bx
					sb.add_child(cs)
					found_bmi = true
		if not found_bmi:
			_mats.add_world_collider_box(g, b_name + "_Col", b_pos + Vector3(0.0, b_scale.y * 1.15, 0.0), Vector3(4.2 * b_scale.x, 3.2 * b_scale.y, 4.2 * b_scale.z), b_yaw, LAYER_SOLID, true)


# ---------------------------------------------------------------------------
# 2. Central Windbell Fountain (0, 0, 0) & Plaza Furnishings
# ---------------------------------------------------------------------------
func _build_central_fountain_plaza() -> void:
	var g := _make_group("Plaza_CentralWindbellFountain")

	# Solid octagonal basin floor + 8 individual solid-collided wall blocks & copings
	_mats.add_solid_cylinder(g, "FountainBasinFloor", Vector3(0.0, -0.14, 0.0), 2.55, 0.24, "water_stone_moss", 8, 2.2, Color(0.36, 0.44, 0.48), LAYER_SOLID, true)
	var wall_r := 2.45
	var seg_w := 2.0 * wall_r * tan(PI / 8.0) - 0.04
	for i in range(8):
		var ang_deg := float(i) * 45.0
		var pos_xz := _polar_xz(wall_r, ang_deg)
		var yaw_t := -ang_deg + 90.0
		# Lower wall (-0.08..+0.58m), upper coping (+0.58..+0.74m)
		_mats.add_solid_prop_box(g, "FountainWall_%d" % i, Vector3(pos_xz.x, 0.25, pos_xz.y), Vector3(seg_w, 0.66, 0.40), Vector3(0.0, yaw_t, 0.0), "stone_foundation", 2.2, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(g, "FountainCoping_%d" % i, Vector3(pos_xz.x, 0.66, pos_xz.y), Vector3(seg_w - 0.08, 0.16, 0.48), Vector3(0.0, yaw_t, 0.0), "plaza_flagstone", 2.0, Color(1.03, 1.0, 0.94), LAYER_SOLID, true)

	# Multi-tier bronze & stone central spout
	_mats.add_solid_cylinder(g, "FountainPlinth", Vector3(0.0, 0.10, 0.0), 0.78, 0.56, "stone_foundation", 8, 2.0, Color(0.92, 0.94, 0.96), LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "FountainPedestal", Vector3(0.0, 0.66, 0.0), 0.56, 1.02, "stone_foundation", 8, 2.0, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "FountainMidBowl", Vector3(0.0, 1.68, 0.0), 1.12, 0.24, "plaza_flagstone", 10, 2.0, Color(0.96, 0.93, 0.88), LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "FountainUpperShaft", Vector3(0.0, 1.92, 0.0), 0.34, 0.82, "stone_foundation", 8, 1.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "FountainTopBowl", Vector3(0.0, 2.74, 0.0), 0.58, 0.18, "plaza_flagstone", 10, 1.5, Color(0.96, 0.93, 0.88), LAYER_SOLID, true)
	# Slender tapered bronze spire + brass windbell dome finial (non-coplanar, single seamless lathe above solid base)
	_mats.add_solid_cylinder(g, "FountainBronzeBase", Vector3(0.0, 2.86, 0.0), 0.14, 0.24, "wood_oak_furniture", 10, 0.6, Color(1.24, 0.96, 0.44), LAYER_SOLID, true)
	var spire_mesh := R27Props3D._get_lathe_mesh(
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
		var ba := float(bi) * 90.0 + 45.0
		var bp := _polar_v3(0.95, ba, 1.66)
		_add_hanging_windbell(g, "FountainBell_%d" % bi, bp, float(bi) * 1.4, 0.78)

	# Animated emerald water discs
	_add_water_disc(g, "FountainWaterMain", Vector3(0.0, 0.54, 0.0), 2.25, 16, true, Vector2(0.0, 1.0), 22.0, 0.12, 0.94)
	_add_water_disc(g, "FountainWaterMid", Vector3(0.0, 1.94, 0.0), 0.94, 16, true, Vector2(0.0, 1.0), 24.0, 0.12, 0.94)
	_add_water_disc(g, "FountainWaterTop", Vector3(0.0, 2.94, 0.0), 0.42, 12, true, Vector2(0.0, 1.0), 24.0, 0.14, 0.94)

	_add_fountain_particles(g, Vector3(0.0, 3.72, 0.0))
	_record_audit("landmark_windbell_fountain", "landmark", Vector3.ZERO, Vector3(5.2, 3.6, 5.2), 0.0, g)

	# 4 Curved stone benches (3 segments each at r = 5.5m, diagonal angles 45, 135, -135, -45 deg; 19 deg separation avoids coplanar corner overlap)
	for qi in range(4):
		var center_ang := 45.0 + float(qi) * 90.0
		var b_node := Node3D.new()
		b_node.name = "PlazaCurvedBench_%d" % qi
		g.add_child(b_node)
		for si in range(-1, 2):
			var sa := center_ang + float(si) * 19.0
			var pos_s := _polar_v3(5.5, sa, 0.0)
			# Face inward toward fountain center (0, 0, 0)
			var yaw_in := rad_to_deg(atan2(-pos_s.x, -pos_s.z))
			_mats.add_solid_prop_box(b_node, "SegLegL_%d" % (si + 1), pos_s + Vector3(0.0, 0.15, 0.0), Vector3(1.36, 0.42, 0.48), Vector3(0.0, yaw_in, 0.0), "stone_foundation", 1.8, Color.WHITE, LAYER_SOLID, true)
			_mats.add_solid_prop_box(b_node, "SegSeat_%d" % (si + 1), pos_s + Vector3(0.0, 0.43, 0.0), Vector3(1.44, 0.14, 0.60), Vector3(0.0, yaw_in, 0.0), "wood_oak_furniture", 2.0, Color(0.98, 0.92, 0.84), LAYER_SOLID, true)
			var back_off := -Vector3(sin(deg_to_rad(yaw_in)), 0.0, cos(deg_to_rad(yaw_in))) * 0.18
			_mats.add_solid_prop_box(b_node, "SegBack_%d" % (si + 1), pos_s + back_off + Vector3(0.0, 0.68, 0.0), Vector3(1.40, 0.44, 0.14), Vector3(0.0, yaw_in, 0.0), "stone_foundation", 1.8, Color(0.94, 0.90, 0.86), LAYER_SOLID, true)
		var b_center := _polar_v3(5.5, center_ang, 0.0)
		_record_audit("prop_plaza_bench_%d" % qi, "prop", b_center, Vector3(2.8, 0.90, 1.4), 0.0, b_node)

	# 4 Flower planters & 4 warm streetlamps on diagonal plaza axes (leaving N/S/E/W wide open!)
	for qi in range(4):
		var ang := 45.0 + float(qi) * 90.0
		var p_pos := _polar_v3(8.5, ang, 0.0)
		_add_flower_planter(g, "PlazaPlanter_%d" % qi, p_pos, Vector2(2.2, 1.2), -ang + 90.0)

		var l_ang := ang + 14.0
		var l_pos := _polar_v3(10.2, l_ang, 0.0)
		_add_streetlamp(g, "PlazaLamp_%d" % qi, l_pos, -l_ang + 90.0, 1.35, 11.5, float(qi) * 1.4)

	# 6 pigeon anchors scattered across central plaza
	_pigeon_anchors = [
		Vector3(-3.6, 0.0, -3.2),
		Vector3( 3.5, 0.0, -3.0),
		Vector3(-4.2, 0.0,  2.8),
		Vector3( 3.8, 0.0,  3.1),
		Vector3( 1.8, 0.0,  6.2),
		Vector3(-2.4, 0.0,  6.4),
	]


func _add_water_disc(parent: Node3D, w_name: String, center_pos: Vector3, radius_m: float, segments: int, radial: bool, flow_dir: Vector2, px_density: float, foam_w: float, alpha: float = 0.94) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := maxi(8, segments)
	var n_up := Vector3(0.0, 1.0, 0.0)
	for i in range(segs):
		var a0 := float(i) / float(segs) * TAU
		var a1 := float(i + 1) / float(segs) * TAU
		var c0 := cos(a0)
		var s0 := sin(a0)
		var c1 := cos(a1)
		var s1 := sin(a1)
		st.set_normal(n_up)
		st.set_uv(Vector2(0.5, 0.5))
		st.add_vertex(Vector3.ZERO)
		st.set_normal(n_up)
		st.set_uv(Vector2(0.5 + 0.5 * c0, 0.5 + 0.5 * s0))
		st.add_vertex(Vector3(c0 * radius_m, 0.0, s0 * radius_m))
		st.set_normal(n_up)
		st.set_uv(Vector2(0.5 + 0.5 * c1, 0.5 + 0.5 * s1))
		st.add_vertex(Vector3(c1 * radius_m, 0.0, s1 * radius_m))
	st.generate_tangents()
	var mesh := st.commit()
	var mat := _mats.get_emerald_water_mat(radial, flow_dir, px_density, foam_w, alpha)
	_water_mats.append(mat)

	var mi := MeshInstance3D.new()
	mi.name = w_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = center_pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(mi)
	_mats.mark_no_batch(mi)
	return mi


func _add_fountain_particles(parent: Node3D, top_pos: Vector3) -> void:
	var sz := 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz - 1) * 0.5
	for py in range(sz):
		for px in range(sz):
			var dx := (float(px) - half) / half
			var dy := (float(py) - half) / half
			var r2 := dx * dx + dy * dy
			var a := clampf(exp(-r2 * 4.5) * (1.0 - smoothstep(0.65, 1.0, sqrt(r2))), 0.0, 1.0)
			img.set_pixel(px, py, Color(0.92, 0.99, 1.0, a))
	var tex := ImageTexture.create_from_image(img)

	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 46.0
	pm.initial_velocity_min = 2.4
	pm.initial_velocity_max = 3.7
	pm.gravity = Vector3(0.0, -8.8, 0.0)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.20
	pm.scale_min = 0.85
	pm.scale_max = 1.40

	var d_mat := StandardMaterial3D.new()
	d_mat.albedo_texture = tex
	d_mat.albedo_color = Color("#E8FBFF")
	d_mat.emission_enabled = true
	d_mat.emission = Color("#A8F2FF")
	d_mat.emission_energy_multiplier = 1.25
	d_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	d_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	d_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	d_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	d_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	var qm := QuadMesh.new()
	qm.size = Vector2(0.11, 0.11)
	qm.material = d_mat

	var pt := GPUParticles3D.new()
	pt.name = "FountainSplashParticles"
	pt.position = top_pos
	pt.amount = 28
	pt.lifetime = 1.32
	pt.preprocess = 1.5
	pt.randomness = 0.35
	pt.visibility_aabb = AABB(Vector3(-3.0, -3.5, -3.0), Vector3(6.0, 6.0, 6.0))
	pt.process_material = pm
	pt.draw_pass_1 = qm
	pt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pt.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(pt)
	_mats.mark_no_batch(pt)


# ---------------------------------------------------------------------------
# 3. North Crescent Upper Terrace (+3.6m), 3 Stairs & North Stone Gatehouse
# ---------------------------------------------------------------------------
func _build_north_crescent_terrace() -> void:
	var g := _make_group("North_CrescentTerraceAndGate")

	# Disjoint terrace sectors at Y = +3.6m (thickness = 4.55/4.65m -> bottom -0.95/-1.02m, strictly clear of District -1.12/-1.24m!)
	_mats.add_annulus_sector(g, "Terrace_Deck_ChapelW", NORTH_Y, 42.54, 64.5, 4.55, -142.0, -95.06, 22, "plaza_flagstone", 4.2, Color(1.03, 1.00, 0.95), true, LAYER_WALKABLE, false)
	_mats.add_annulus_sector(g, "Terrace_Deck_NorthRoad", NORTH_Y + 0.025, 42.54, 64.5, 4.65, -94.94, -85.06, 5, "cobble_street", 3.8, Color.WHITE, true, LAYER_WALKABLE, true)
	_mats.add_annulus_sector(g, "Terrace_Deck_ManorE", NORTH_Y, 42.54, 64.5, 4.55, -84.94, -58.06, 14, "plaza_flagstone", 4.2, Color(1.03, 1.00, 0.95), true, LAYER_WALKABLE, false)
	# NE Windmill Bastion lobe out to r = 71.0m
	_mats.add_annulus_sector(g, "Terrace_Deck_WindmillPlaza", NORTH_Y + 0.025, 42.54, 54.96, 4.65, -57.94, -38.0, 10, "plaza_flagstone", 4.2, Color(1.02, 0.99, 0.94), true, LAYER_WALKABLE, false)
	_mats.add_annulus_sector(g, "Terrace_Deck_WindmillLawn", NORTH_Y, 55.02, 71.0, 4.55, -57.94, -38.0, 10, "grass_terrace_wheat", 4.5, Color(0.98, 1.02, 0.94), true, LAYER_WALKABLE, false)

	# Curved retaining wall (r = 42.15m, Y = -0.06..+3.54m) & stone balustrade (r = 42.78m, Y = 3.54..4.64m)
	# Trimmed 0.8+ deg outside stair newels & flank walls to eliminate any coplanar overlap
	var wall_arcs := [
		[-141.1, -125.0, 5],
		[-115.0,  -96.5, 6],
		[ -83.5,  -65.0, 6],
		[ -55.0,  -38.9, 5],
	]
	for ai in range(wall_arcs.size()):
		var wa := wall_arcs[ai] as Array
		_add_curved_retaining_wall_arc(g, "NorthRetain_%d" % ai, -0.06, NORTH_Y - 0.06, 41.92, 0.72, float(wa[0]), float(wa[1]), int(wa[2]), "stone_foundation")
		_add_curbed_balustrade_arc(g, "NorthBal_%d" % ai, NORTH_Y, 42.78, float(wa[0]), float(wa[1]), int(wa[2]), 1.05)

	# Close radial cliff flanks at -142 deg (r=43.35..60.75m) & -38 deg (r=43.35..67.8m) clear of NorthBal, CurtainWalls & Banners
	for side_spec in [
		["WestFlank", -142.0, 43.35, 60.75, 5, 1.0],
		["EastFlank",  -38.0, 43.35, 67.80, 6, -1.0],
	]:
		var sa := side_spec as Array
		var ang_d := float(sa[1])
		var r_a := float(sa[2])
		var r_b := float(sa[3])
		var n_s := int(sa[4])
		var sgn := float(sa[5])
		var p_a := _polar_xz(r_a, ang_d)
		var p_b := _polar_xz(r_b, ang_d)
		var dir_v := (p_b - p_a).normalized()
		var in_n := Vector2(-dir_v.y, dir_v.x) * sgn
		var yaw_r := -ang_d
		var span_len := r_b - r_a
		var mid_xz := (p_a + p_b) * 0.5
		_mats.add_solid_prop_box(g, str(sa[0]) + "_Retain", Vector3(mid_xz.x, (NORTH_Y - 0.10) * 0.5, mid_xz.y), Vector3(span_len, NORTH_Y - 0.02, 0.72), Vector3(0.0, yaw_r, 0.0), "stone_foundation", 3.8, Color.WHITE, LAYER_SOLID, true)
		var bal_mid := mid_xz + in_n * 0.45
		_mats.add_solid_prop_box(g, str(sa[0]) + "_BalBase", Vector3(bal_mid.x, NORTH_Y + 0.08, bal_mid.y), Vector3(span_len, 0.28, 0.34), Vector3(0.0, yaw_r, 0.0), "stone_foundation", 3.0, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)
		_mats.add_solid_prop_box(g, str(sa[0]) + "_BalRail", Vector3(bal_mid.x, NORTH_Y + 0.96, bal_mid.y), Vector3(span_len, 0.18, 0.40), Vector3(0.0, yaw_r, 0.0), "plaza_flagstone", 3.0, Color(1.04, 1.01, 0.96), LAYER_SOLID | LAYER_GUARDRAIL, true)
		for pi in range(n_s + 1):
			var rp := p_a.lerp(p_b, float(pi) / float(n_s)) + in_n * 0.45
			_mats.add_solid_prop_box(g, "%s_Post_%d" % [str(sa[0]), pi], Vector3(rp.x, NORTH_Y + 0.54, rp.y), Vector3(0.32, 0.64, 0.38), Vector3(0.0, yaw_r, 0.0), "stone_foundation", 2.0, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)

	# 3 Wide Radial Staircases from Y = 0.0 -> Y = +3.6m (12 steps each, top strictly clear of Terrace_Deck_r=42.54)
	var stair_specs := [
		["NorthCenterStair", -90.0, 35.4, 42.46, 7.0, 12],
		["NorthNWStair",    -120.0, 35.4, 42.46, 4.8, 12],
		["NorthNEStair",     -60.0, 35.4, 42.46, 4.8, 12],
	]
	for ss in stair_specs:
		var st_a := ss as Array
		var sname := str(st_a[0])
		var sang := float(st_a[1])
		var p_bot := _polar_v3(float(st_a[2]), sang, -0.04)
		var p_top := _polar_v3(float(st_a[3]), sang, NORTH_Y - 0.04)
		var sw := float(st_a[4])
		_mats.add_stair_flight(g, sname, p_bot, p_top, sw, int(st_a[5]), "plaza_flagstone", "stone_foundation", 3.6, true, true)
		_add_stair_cheek_balustrades(g, sname, p_bot + Vector3(0.0, 0.04, 0.0), p_top + Vector3(0.0, 0.04, 0.0), sw * 0.5)

		# Twin flanking streetlamps cleanly outside stair width at bottom & top
		var fwd := Vector3(p_top.x - p_bot.x, 0.0, p_top.z - p_bot.z).normalized()
		var right := Vector3(-fwd.z, 0.0, fwd.x).normalized()
		for sgn_v in [-1.0, 1.0]:
			var sgn: float = float(sgn_v)
			var l_bot: Vector3 = Vector3(p_bot.x, 0.0, p_bot.z) + right * (sgn * (sw * 0.5 + 1.15)) - fwd * 0.4
			_add_streetlamp(g, "%s_LampBot_%.0f" % [sname, sgn], l_bot, -sang + 90.0, 1.25, 10.0, sang * 0.1)
			var l_top: Vector3 = Vector3(p_top.x, NORTH_Y, p_top.z) + right * (sgn * (sw * 0.5 + 1.15)) + fwd * 0.6
			_add_streetlamp(g, "%s_LampTop_%.0f" % [sname, sgn], l_top, -sang - 90.0, 1.25, 10.0, sang * 0.1 + 1.0)

	# North Stone Gatehouse at (0, +3.6, -62.2) — Twin round stone towers + 6.4m arched gate + portcullis
	var gp := Vector3(0.0, NORTH_Y, -62.2)
	for sgn_v in [-1.0, 1.0]:
		var sgn: float = float(sgn_v)
		var tpos: Vector3 = gp + Vector3(sgn * 5.6, 0.0, 0.0)
		var tname: String = "NorthGateTowerL" if sgn < 0.0 else "NorthGateTowerR"
		_mats.add_solid_cylinder(g, tname + "_Plinth", tpos + Vector3(0.0, -0.12, 0.0), 2.75, 1.12, "curb_stone", 12, 3.2, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_cylinder(g, tname + "_Body", tpos + Vector3(0.0, 1.00, 0.0), 2.38, 7.60, "stone_foundation", 12, 3.5, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_cylinder(g, tname + "_Corbel", tpos + Vector3(0.0, 8.60, 0.0), 2.68, 0.60, "curb_stone", 12, 2.8, Color(0.98, 0.95, 0.90), LAYER_SOLID, true)
		for mi in range(8):
			var ma := float(mi) * TAU / 8.0
			var m_pos := tpos + Vector3(cos(ma) * 2.32, 9.55, sin(ma) * 2.32)
			_mats.add_solid_prop_box(g, "%s_Merlon_%d" % [tname, mi], m_pos, Vector3(0.68, 0.72, 0.44), Vector3(0.0, -rad_to_deg(ma) + 90.0, 0.0), "stone_foundation", 1.8, Color.WHITE, LAYER_SOLID, true)
		var ct := g.get_child_count()
		R27Props3D.add_3d_conical_turret(g, _mats, tname + "_Turret", tpos + Vector3(0.0, 9.16, 0.0), Vector3(1.16, 1.05, 1.16), 22.5, "roof_slate_blue", Color(0.90, 0.95, 1.0))
		for ci in range(ct, g.get_child_count()):
			_rename_child_meshes_prefix(g.get_child(ci), "Roof_")
		var cb := g.get_child_count()
		R29Kit.add_pennant_banner(g, _mats, tname + "_Banner", tpos + Vector3(0.0, 4.80, 2.52), 0.85, 1.95, 0.0, "crimson_gold", true)
		for ci in range(cb, g.get_child_count()):
			_rename_child_meshes_prefix(g.get_child(ci), "Banner_")

	# 6.4m wide central gate arch lintel & battlement bridge (vertical embeds prevent coplanar Y contacts!)
	_mats.add_solid_prop_box(g, "NorthGateArchLintel", gp + Vector3(0.0, 5.80, 0.0), Vector3(7.40, 2.00, 2.80), Vector3.ZERO, "stone_foundation", 3.5, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "NorthGateArchCap", gp + Vector3(0.0, 6.90, 0.0), Vector3(7.60, 0.32, 3.10), Vector3.ZERO, "curb_stone", 3.0, Color.WHITE, LAYER_SOLID, true)
	for gmi in range(5):
		var gx := lerpf(-2.8, 2.8, float(gmi) / 4.0)
		_mats.add_solid_prop_box(g, "NorthGateMerlon_%d" % gmi, gp + Vector3(gx, 7.36, 1.18), Vector3(0.76, 0.72, 0.44), Vector3.ZERO, "stone_foundation", 1.8, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(g, "NorthGateMerlonBack_%d" % gmi, gp + Vector3(gx, 7.36, -1.18), Vector3(0.76, 0.72, 0.44), Vector3.ZERO, "stone_foundation", 1.8, Color.WHITE, LAYER_SOLID, true)

	# Heavy oak/iron gate leaves closing the outer boundary cleanly at Z = -63.4m (zero overlap with Piers)
	_mats.add_solid_prop_box(g, "NorthGateOakLeafL", gp + Vector3(-1.57, 2.36, -1.15), Vector3(3.08, 4.72, 0.34), Vector3.ZERO, "door_oak_arched", 3.2, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "NorthGateOakLeafR", gp + Vector3( 1.57, 2.36, -1.15), Vector3(3.08, 4.72, 0.34), Vector3.ZERO, "door_oak_arched", 3.2, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "NorthGatePierL", gp + Vector3(-3.36, 2.42, 0.0), Vector3(0.56, 4.92, 2.50), Vector3.ZERO, "curb_stone", 2.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "NorthGatePierR", gp + Vector3( 3.36, 2.42, 0.0), Vector3(0.56, 4.92, 2.50), Vector3.ZERO, "curb_stone", 2.8, Color.WHITE, LAYER_SOLID, true)
	_add_hanging_windbell(g, "NorthGateCenterBell", gp + Vector3(0.0, 4.76, 1.10), 0.7, 1.35)
	_record_audit("landmark_north_gate_l", "landmark", gp + Vector3(-5.6, 0.0, 0.0), Vector3(5.6, 12.0, 5.4), NORTH_Y, g)
	_record_audit("landmark_north_gate_r", "landmark", gp + Vector3( 5.6, 0.0, 0.0), Vector3(5.6, 12.0, 5.4), NORTH_Y, g)


# ---------------------------------------------------------------------------
# 4. Colossal Rotating Windmill (+43.0, +3.6, -46.0)
# ---------------------------------------------------------------------------
func _build_colossal_windmill() -> void:
	var g := _make_group("North_ColossalWindmill")
	var wm_root := Node3D.new()
	wm_root.name = "ColossalWindmillRoot"
	wm_root.position = WINDMILL_POS
	wm_root.rotation_degrees.y = WINDMILL_YAW_DEG
	g.add_child(wm_root)

	# Solid tiered octagonal/cylindrical mill tower (stone base -> tapered cream plaster mill body)
	_mats.add_solid_cylinder(wm_root, "WindmillPlinth", Vector3(0.0, -0.08, 0.0), 4.80, 1.18, "curb_stone", 12, 3.6, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_cylinder(wm_root, "WindmillStoneBase", Vector3(0.0, 1.10, 0.0), 4.10, 5.90, "stone_foundation", 12, 3.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_cylinder(wm_root, "WindmillUpperDrum", Vector3(0.0, 7.00, 0.0), 3.40, 11.00, "plaster_timber_cream", 12, 4.0, Color.WHITE, LAYER_SOLID, true)

	# Elevated timber gallery ring at Y = 11.2m (high overhead)
	_mats.add_solid_cylinder(wm_root, "WindmillGalleryDeck", Vector3(0.0, 11.20, 0.0), 4.15, 0.36, "timber_beam_dark", 12, 2.8, Color.WHITE, LAYER_SOLID, true)
	var gal_r := 3.98
	for gi in range(12):
		var a := float(gi) * TAU / 12.0
		var a_mid := (float(gi) + 0.5) * TAU / 12.0
		var yaw_p := -rad_to_deg(a) + 90.0
		var yaw_r := -rad_to_deg(a_mid) + 90.0
		_mats.add_solid_prop_box(wm_root, "GalPost_%d" % gi, Vector3(cos(a) * gal_r, 12.02, sin(a) * gal_r), Vector3(0.16, 0.96, 0.16), Vector3(0.0, yaw_p, 0.0), "timber_beam_dark", 1.8, Color.WHITE, LAYER_SOLID, true)
		var seg_l := (TAU * gal_r / 12.0) * 0.96
		_mats.add_solid_prop_box(wm_root, "GalRail_%d" % gi, Vector3(cos(a_mid) * gal_r, 12.50, sin(a_mid) * gal_r), Vector3(seg_l, 0.14, 0.14), Vector3(0.0, yaw_r, 0.0), "wood_oak_furniture", 1.8, Color.WHITE, LAYER_SOLID, true)

	var cwmc := wm_root.get_child_count()
	R27Props3D.add_3d_conical_turret(wm_root, _mats, "WindmillConicalCrown", Vector3(0.0, 17.95, 0.0), Vector3(1.58, 1.38, 1.58), 22.5, "roof_terracotta", Color(1.0, 0.94, 0.88))
	for ci in range(cwmc, wm_root.get_child_count()):
		_rename_child_meshes_prefix(wm_root.get_child(ci), "Roof_")

	# Front arched oak door & leaded windows (proud by >= 0.08m to avoid Z-fighting)
	_mats.add_solid_prop_box(wm_root, "WindmillDoor", Vector3(0.0, 1.55, 4.12), Vector3(2.10, 3.00, 0.24), Vector3.ZERO, "door_oak_arched", 2.2, Color.WHITE, LAYER_SOLID, true)
	for wy_v in [5.4, 9.6, 14.0]:
		var wy: float = float(wy_v)
		var wz: float = 3.44 if wy > 7.0 else 4.12
		_mats.add_solid_prop_box(wm_root, "WindmillWinF_%.1f" % wy, Vector3(0.0, wy, wz), Vector3(1.40, 1.80, 0.20), Vector3.ZERO, "window_warm_leaded", 1.6, Color(1.05, 0.98, 0.88), LAYER_SOLID, true)
		_mats.add_solid_prop_box(wm_root, "WindmillWinB_%.1f" % wy, Vector3(0.0, wy, -wz), Vector3(1.40, 1.80, 0.20), Vector3.ZERO, "window_warm_leaded", 1.6, Color(1.05, 0.98, 0.88), LAYER_SOLID, true)

	# Rotating Rotor Hub & 4 Huge Canvas Sails (bottom tip >= 5.60m clear above +3.6m terrace!)
	_windmill_rotor = Node3D.new()
	_windmill_rotor.name = "ColossalWindmillRotor"
	_windmill_rotor.position = WINDMILL_HUB_LOCAL
	_windmill_rotor.rotation_degrees = Vector3(0.0, 0.0, 22.0)
	_windmill_rotor.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	wm_root.add_child(_windmill_rotor)
	_mats.mark_no_batch(_windmill_rotor)

	var axle_mi := MeshInstance3D.new()
	axle_mi.name = "RotorAxle"
	axle_mi.mesh = _mats.make_box_mesh(Vector3(0.98, 0.98, 2.20), "timber_beam_dark", 2.0, Color.WHITE)
	axle_mi.position = Vector3(0.0, 0.0, -0.55)
	_windmill_rotor.add_child(axle_mi)

	var hub_mi := MeshInstance3D.new()
	hub_mi.name = "RotorHubCap"
	hub_mi.mesh = _mats.make_box_mesh(Vector3(1.18, 1.18, 0.42), "wood_oak_furniture", 1.2, Color(1.28, 1.02, 0.50))
	hub_mi.position = Vector3(0.0, 0.0, 0.65)
	_windmill_rotor.add_child(hub_mi)

	var hub_light := OmniLight3D.new()
	hub_light.name = "WindmillHubBeacon"
	hub_light.position = Vector3(0.0, 0.0, 1.10)
	hub_light.light_color = Color("#FFDC8A")
	hub_light.light_energy = 2.2
	hub_light.omni_range = 16.0
	hub_light.shadow_enabled = false
	_windmill_rotor.add_child(hub_light)

	for bi in range(4):
		var blade := Node3D.new()
		blade.name = "GiantSailBlade_%d" % bi
		blade.rotation_degrees.z = float(bi) * 90.0
		_windmill_rotor.add_child(blade)

		var spar := MeshInstance3D.new()
		spar.name = "MainSpar"
		var spar_len := WINDMILL_SAIL_RADIUS - 0.75
		spar.mesh = _mats.make_box_mesh(Vector3(0.36, spar_len, 0.36), "timber_beam_dark", 2.8, Color.WHITE)
		spar.position = Vector3(0.0, 0.75 + spar_len * 0.5, 0.22)
		blade.add_child(spar)

		for ri in range(5):
			var ry := 2.4 + float(ri) * 2.10
			var rung := MeshInstance3D.new()
			rung.name = "CrossRung_%d" % ri
			rung.mesh = _mats.make_box_mesh(Vector3(2.25, 0.14, 0.12), "wood_oak_furniture", 1.8, Color.WHITE)
			rung.position = Vector3(0.82, ry, 0.24)
			blade.add_child(rung)

		var sail := MeshInstance3D.new()
		sail.name = "CanvasSail"
		sail.mesh = _mats.make_box_mesh(Vector3(2.10, 9.60, 0.08), "sail_cloth_cream", 2.4, Color(1.04, 1.01, 0.96))
		sail.material_override = _mats.get_world_mat("sail_cloth_cream", Vector2.ONE, Color(1.04, 1.01, 0.96), false, true)
		sail.position = Vector3(0.92, 6.95, 0.54)
		sail.rotation_degrees.y = 8.0
		blade.add_child(sail)

	_record_audit("landmark_colossal_windmill", "landmark", WINDMILL_POS, Vector3(9.6, 23.0, 9.6), NORTH_Y, wm_root)


# ---------------------------------------------------------------------------
# 5. South Crescent Harbor Bay (-2.4m), 2 Stairs, Quay, Piers, Boats & Lighthouse
# ---------------------------------------------------------------------------
func _build_south_harbor_bay() -> void:
	var g := _make_group("South_HarborBay")

	# Quay deck at Y = -2.4m (clean radial & angular gaps prevent any seam overlap)
	_mats.add_annulus_sector(g, "HarborQuay_Deck_Main", HARBOR_Y, 42.54, 57.56, 3.00, 42.06, 121.94, 22, "plaza_flagstone", 4.0, Color(0.98, 0.95, 0.90), true, LAYER_WALKABLE, false)
	_mats.add_annulus_sector(g, "HarborQuay_Deck_West", HARBOR_Y, 43.84, 57.56, 2.90, 122.06, 137.94, 6, "plaza_flagstone", 4.0, Color(0.98, 0.95, 0.90), true, LAYER_WALKABLE, false)
	# Bastion pier lobes stepped +0.025m above Quay
	_mats.add_annulus_sector(g, "HarborQuay_BastionLobe_E", HARBOR_Y + 0.025, 57.62, 66.50, 2.84, 42.06, 51.00, 4, "stone_foundation", 3.8, Color.WHITE, true, LAYER_WALKABLE, false)
	_mats.add_annulus_sector(g, "HarborQuay_BastionLobe_W", HARBOR_Y + 0.025, 57.62, 66.50, 2.84, 129.00, 137.94, 4, "stone_foundation", 3.8, Color.WHITE, true, LAYER_WALKABLE, false)

	# Deep harbor seabed (Y = -5.45m, 0.05m below Quay bottom -5.40m, clear of LightingRig -5.60m)
	_mats.add_annulus_sector(g, "HarborSeabed_Center", SEABED_Y - 0.05, 57.62, 136.0, 1.0, 51.04, 128.96, 22, "water_stone_moss", 8.0, Color(0.28, 0.36, 0.40), true, LAYER_SOLID, false)
	_mats.add_annulus_sector(g, "HarborSeabed_FlankE", SEABED_Y - 0.05, 66.54, 136.0, 1.0, 42.04, 50.96, 4, "water_stone_moss", 8.0, Color(0.28, 0.36, 0.40), true, LAYER_SOLID, false)
	_mats.add_annulus_sector(g, "HarborSeabed_FlankW", SEABED_Y - 0.05, 66.54, 136.0, 1.0, 129.04, 137.96, 4, "water_stone_moss", 8.0, Color(0.28, 0.36, 0.40), true, LAYER_SOLID, false)

	# Animated emerald bay water at Y = -3.1m (disjoint from quay, seamless at r = 135m with outer horizon sea)
	_build_bay_water_sector(g, "HarborBayWater_Center", WATER_Y, 57.62, 135.0, 51.04, 128.96, 24)
	_build_bay_water_sector(g, "HarborBayWater_FlankE", WATER_Y, 66.54, 135.0, 42.04, 50.96, 6)
	_build_bay_water_sector(g, "HarborBayWater_FlankW", WATER_Y, 66.54, 135.0, 129.04, 137.96, 6)

	# Curved harbor drop retaining wall tucked at r = 42.10/43.40 (clear of Quay & Wing & Stair Newels)
	var harbor_wall_arcs := [
		[ 42.8,  68.5, 41.92, 42.05, 7],
		[ 79.5, 100.5, 41.92, 42.05, 6],
		[111.5, 121.4, 41.92, 42.05, 4],
		[122.6, 137.2, 43.22, 43.35, 5],
	]
	for hi in range(harbor_wall_arcs.size()):
		var ha := harbor_wall_arcs[hi] as Array
		_add_curved_retaining_wall_arc(g, "HarborDropWall_%d" % hi, HARBOR_Y - 0.14, -0.06, float(ha[2]), 0.72, float(ha[0]), float(ha[1]), int(ha[4]), "water_stone_moss")
		_add_curbed_balustrade_arc(g, "HarborUpperBal_%d" % hi, MAIN_Y, float(ha[3]), float(ha[0]), float(ha[1]), int(ha[4]), 1.05)

	# Radial retaining walls at +42 and +138 deg connecting Y = -2.4m quay edge to Y = 0.0m outer wings
	for flank_spec in [
		["HarborWingE", 42.0, 43.1, 57.1, 1.0],
		["HarborWingW", 138.0, 44.4, 57.1, -1.0],
	]:
		var fa := flank_spec as Array
		var ang_d := float(fa[1])
		var p_a := _polar_xz(float(fa[2]), ang_d)
		var p_b := _polar_xz(float(fa[3]), ang_d)
		var mid_xz := (p_a + p_b) * 0.5
		var span_l := float(fa[3]) - float(fa[2])
		var yaw_r := -ang_d
		_mats.add_solid_prop_box(g, str(fa[0]) + "_Retain", Vector3(mid_xz.x, (HARBOR_Y - 0.10) * 0.5, mid_xz.y), Vector3(span_l, 2.38, 0.72), Vector3(0.0, yaw_r, 0.0), "water_stone_moss", 3.6, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(g, str(fa[0]) + "_Guard", Vector3(mid_xz.x, MAIN_Y + 0.52, mid_xz.y), Vector3(span_l, 1.08, 0.34), Vector3(0.0, yaw_r, 0.0), "stone_foundation", 3.0, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)

	# 2 Sweeping Harbor Stairs (ALWAYS call add_stair_flight from lower point HARBOR_Y up to higher point MAIN_Y!)
	for h_ang_v in [74.0, 106.0]:
		var h_ang: float = float(h_ang_v)
		var sname: String = "HarborStairE" if h_ang < 90.0 else "HarborStairW"
		var p_bot := _polar_v3(42.54, h_ang, HARBOR_Y - 0.04)
		var p_top := _polar_v3(36.80, h_ang, MAIN_Y - 0.04)
		_mats.add_stair_flight(g, sname, p_bot, p_top, 5.4, 9, "plaza_flagstone", "stone_foundation", 3.4, true, true)
		_add_stair_cheek_balustrades(g, sname, p_bot + Vector3(0.0, 0.04, 0.0), p_top + Vector3(0.0, 0.04, 0.0), 2.7)

		var fwd := Vector3(p_top.x - p_bot.x, 0.0, p_top.z - p_bot.z).normalized()
		var right := Vector3(-fwd.z, 0.0, fwd.x).normalized()
		for sgn_v in [-1.0, 1.0]:
			var sgn: float = float(sgn_v)
			_add_streetlamp(g, "%s_LampTop_%.0f" % [sname, sgn], Vector3(p_top.x, MAIN_Y, p_top.z) + right * (sgn * 3.85) + fwd * 0.5, -h_ang + 90.0, 1.25, 10.0, h_ang * 0.05)
			_add_streetlamp(g, "%s_LampBot_%.0f" % [sname, sgn], Vector3(p_bot.x, HARBOR_Y, p_bot.z) + right * (sgn * 3.85) - fwd * 0.6, -h_ang - 90.0, 1.25, 10.0, h_ang * 0.05 + 1.1)

	# Quay outer guardrails (along r = 57.3m over +51..+129 deg, leaving openings for the 2 Cargo Piers at X = -11.5 and X = +9.5)
	# Pier W (-11.5 +- 2.35): ang in [99.1, 103.8] deg; Pier E (+9.5 +- 2.35): ang in [78.1, 82.9] deg
	var quay_guard_arcs := [
		[ 51.0,  77.6, 5],
		[ 83.4,  98.6, 4],
		[104.4, 129.0, 6],
	]
	for qgi in range(quay_guard_arcs.size()):
		var qga := quay_guard_arcs[qgi] as Array
		_add_quay_bollard_guard_arc(g, "QuayGuard_%d" % qgi, HARBOR_Y, 57.25, float(qga[0]), float(qga[1]), int(qga[2]))

	# 2 Wooden Cargo Piers extending South (X = -11.5 and X = +9.5, matching minimap markers!)
	_build_cargo_pier(g, "CargoPier_West", -11.5, 56.44, 68.0, 4.4)
	_build_cargo_pier(g, "CargoPier_East",   9.5, 56.81, 68.0, 4.4)

	# Harbor Cargo Crane on Quay West of West Pier
	_build_harbor_crane(g, Vector3(-16.5, HARBOR_Y, 53.5), 14.0)

	# 2 Detailed Multi-Part Pixel Sailboats moored beside the piers (100% solid collided!)
	var boat_w := _build_solid_pixel_sailboat(g, "Sailboat_WestBay", Vector3(-17.8, WATER_Y + 0.22, 63.5), 16.0, 1.04, false)
	_sailboats.append({"node": boat_w, "base_pos": Vector3(-17.8, WATER_Y + 0.22, 63.5), "base_yaw": 16.0, "phase": 0.0})
	var boat_e := _build_solid_pixel_sailboat(g, "Sailboat_EastBay", Vector3( 17.6, WATER_Y + 0.22, 64.0), -18.0, 1.10, true)
	_sailboats.append({"node": boat_e, "base_pos": Vector3( 17.6, WATER_Y + 0.22, 64.0), "base_yaw": -18.0, "phase": 2.4})

	# SW Harbor Lighthouse at (-28.0, -2.4, +43.0) with rotating beacon
	_build_harbor_lighthouse(g, Vector3(-28.0, HARBOR_Y, 43.0))


func _build_bay_water_sector(parent: Node3D, wname: String, y: float, r_in: float, r_out: float, ang0_deg: float, ang1_deg: float, segs: int) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_up := Vector3.UP
	var n_segs := maxi(4, segs)
	for si in range(n_segs):
		var a0 := deg_to_rad(lerpf(ang0_deg, ang1_deg, float(si) / float(n_segs)))
		var a1 := deg_to_rad(lerpf(ang0_deg, ang1_deg, float(si + 1) / float(n_segs)))
		var p_i0 := Vector3(cos(a0) * r_in, 0.0, sin(a0) * r_in)
		var p_i1 := Vector3(cos(a1) * r_in, 0.0, sin(a1) * r_in)
		var p_o0 := Vector3(cos(a0) * r_out, 0.0, sin(a0) * r_out)
		var p_o1 := Vector3(cos(a1) * r_out, 0.0, sin(a1) * r_out)
		st.set_normal(n_up); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p_i0)
		st.set_normal(n_up); st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p_o0)
		st.set_normal(n_up); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p_o1)
		st.set_normal(n_up); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p_i0)
		st.set_normal(n_up); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p_o1)
		st.set_normal(n_up); st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p_i1)
	st.generate_tangents()
	var mesh := st.commit()
	var mat := _mats.get_emerald_water_mat(false, Vector2(0.0, 1.0), 18.0, 0.08, 0.94)
	_water_mats.append(mat)

	var mi := MeshInstance3D.new()
	mi.name = wname
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = Vector3(0.0, y, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(mi)
	_mats.mark_no_batch(mi)
	return mi


func _add_quay_bollard_guard_arc(parent: Node3D, prefix: String, quay_y: float, radius: float, ang0_deg: float, ang1_deg: float, segs: int) -> void:
	var n_segs := maxi(1, segs)
	var span := ang1_deg - ang0_deg
	var d_ang := span / float(n_segs)
	var chord := 2.0 * radius * sin(deg_to_rad(absf(d_ang) * 0.5))
	for si in range(n_segs):
		var a_mid := ang0_deg + (float(si) + 0.5) * d_ang
		var p_xz := _polar_xz(radius, a_mid)
		var yaw_t := -a_mid + 90.0
		_mats.add_solid_prop_box(parent, "%s_Rail_%d" % [prefix, si], Vector3(p_xz.x, quay_y + 0.62, p_xz.y), Vector3(maxf(0.4, chord - 0.14), 0.14, 0.14), Vector3(0.0, yaw_t, 0.0), "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)
	for pi in range(n_segs + 1):
		var ap := ang0_deg + float(pi) * d_ang
		var b_xz := _polar_xz(radius, ap)
		_mats.add_solid_cylinder(parent, "%s_Bollard_%d" % [prefix, pi], Vector3(b_xz.x, quay_y - 0.06, b_xz.y), 0.18, 0.92, "timber_beam_dark", 8, 1.5, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)


func _build_cargo_pier(parent: Node3D, pname: String, px: float, z_start: float, z_end: float, width_m: float) -> void:
	var plen := z_end - z_start
	var cz := (z_start + z_end) * 0.5
	# Plank deck top at HARBOR_Y + 0.06m (-2.34m), bottom at -2.62m -> zero Z-fight with -2.40m quay!
	_mats.add_solid_prop_box(parent, pname + "_Deck", Vector3(px, HARBOR_Y - 0.08, cz), Vector3(width_m, 0.28, plen), Vector3.ZERO, "harbor_wood_pier", 3.0, Color.WHITE, LAYER_WALKABLE, true)
	_mats.add_solid_prop_box(parent, pname + "_CurbL", Vector3(px - width_m * 0.45, HARBOR_Y, cz), Vector3(0.24, 0.36, plen - 0.14), Vector3.ZERO, "timber_beam_dark", 2.4, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(parent, pname + "_CurbR", Vector3(px + width_m * 0.45, HARBOR_Y, cz), Vector3(0.24, 0.36, plen - 0.14), Vector3.ZERO, "timber_beam_dark", 2.4, Color.WHITE, LAYER_SOLID, true)

	# Structural support piles below deck + mooring bollards above deck + side guardrails
	var n_piles := 4
	for pi in range(n_piles):
		var pz := lerpf(z_start + 1.6, z_end - 0.6, float(pi) / float(n_piles - 1))
		_mats.add_solid_cylinder(parent, "%s_PileL_%d" % [pname, pi], Vector3(px - width_m * 0.42, SEABED_Y - 0.08, pz), 0.20, 2.82, "timber_beam_dark", 8, 2.0, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_cylinder(parent, "%s_PileR_%d" % [pname, pi], Vector3(px + width_m * 0.42, SEABED_Y - 0.08, pz), 0.20, 2.82, "timber_beam_dark", 8, 2.0, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_cylinder(parent, "%s_BollardL_%d" % [pname, pi], Vector3(px - width_m * 0.44, HARBOR_Y + 0.14, pz), 0.16, 0.78, "timber_beam_dark", 8, 1.5, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)
		_mats.add_solid_cylinder(parent, "%s_BollardR_%d" % [pname, pi], Vector3(px + width_m * 0.44, HARBOR_Y + 0.14, pz), 0.16, 0.78, "timber_beam_dark", 8, 1.5, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)

	_mats.add_solid_prop_box(parent, pname + "_RailL", Vector3(px - width_m * 0.46, HARBOR_Y + 0.74, cz), Vector3(0.14, 0.14, plen - 0.4), Vector3.ZERO, "wood_oak_furniture", 2.0, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)
	_mats.add_solid_prop_box(parent, pname + "_RailR", Vector3(px + width_m * 0.46, HARBOR_Y + 0.74, cz), Vector3(0.14, 0.14, plen - 0.4), Vector3.ZERO, "wood_oak_furniture", 2.0, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)
	_mats.add_solid_prop_box(parent, pname + "_RailTip", Vector3(px, HARBOR_Y + 0.74, z_end - 0.25), Vector3(width_m * 0.84, 0.14, 0.14), Vector3.ZERO, "wood_oak_furniture", 2.0, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)

	# Pier cargo barrels & crates (all solid collided!)
	_mats.add_solid_cylinder(parent, pname + "_BarrelA", Vector3(px - width_m * 0.24, HARBOR_Y + 0.06, z_start + 3.2), 0.36, 0.88, "wood_oak_furniture", 8, 1.4, Color(0.92, 0.82, 0.70), LAYER_SOLID, true)
	_mats.add_solid_cylinder(parent, pname + "_BarrelB", Vector3(px + width_m * 0.24, HARBOR_Y + 0.06, z_end - 3.6), 0.36, 0.88, "wood_oak_furniture", 8, 1.4, Color(0.92, 0.82, 0.70), LAYER_SOLID, true)
	_mats.add_solid_prop_box(parent, pname + "_Crate", Vector3(px - width_m * 0.22, HARBOR_Y + 0.42, z_end - 2.1), Vector3(0.82, 0.72, 0.82), Vector3(0.0, 14.0, 0.0), "market_fruit_crates", 1.6, Color.WHITE, LAYER_SOLID, true)
	_record_audit(pname + "_crate", "prop", Vector3(px - width_m * 0.22, HARBOR_Y + 0.06, z_end - 2.1), Vector3(0.82, 0.72, 0.82), HARBOR_Y + 0.06, parent)


func _build_harbor_crane(parent: Node3D, base_pos: Vector3, yaw_deg: float) -> void:
	var g := Node3D.new()
	g.name = "HarborCargoCrane"
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)

	_mats.add_solid_prop_box(g, "CranePlinth", Vector3(0.0, 0.21, 0.0), Vector3(1.20, 0.54, 1.20), Vector3.ZERO, "stone_foundation", 2.0, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "CraneMast", Vector3(0.0, 0.48, 0.0), 0.22, 4.10, "timber_beam_dark", 8, 2.0, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "CraneBoom", Vector3(0.0, 4.30, 1.35), Vector3(0.24, 0.24, 3.60), Vector3(-16.0, 0.0, 0.0), "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "HoistRope", Vector3(0.0, 3.80, 2.65), Vector3(0.08, 1.72, 0.08), Vector3.ZERO, "timber_beam_dark", 1.2, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "PulleyBlock", Vector3(0.0, 2.94, 2.65), Vector3(0.26, 0.28, 0.26), Vector3.ZERO, "curb_stone", 1.4, Color(0.85, 0.86, 0.88), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "CargoCrate", Vector3(0.0, 2.41, 2.65), Vector3(0.86, 0.82, 0.86), Vector3.ZERO, "market_fruit_crates", 1.4, Color.WHITE, LAYER_SOLID, true)
	_record_audit("prop_harbor_crane", "prop", base_pos, Vector3(1.2, 4.7, 1.2), base_pos.y, g)


func _build_solid_pixel_sailboat(parent: Node3D, bname: String, pos: Vector3, yaw_deg: float, sc: float, twin_masted: bool) -> Node3D:
	var b := Node3D.new()
	b.name = bname
	b.position = pos
	b.rotation_degrees.y = yaw_deg
	b.scale = Vector3.ONE * sc
	b.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(b)
	_mats.mark_no_batch(b)

	# Stepped 3D pixel hull constructed from solid-collided timber boxes (100% OBB collision accuracy!)
	_mats.add_solid_prop_box(b, "HullKeel", Vector3(0.0, -0.25, 0.0), Vector3(1.80, 0.56, 7.60), Vector3.ZERO, "timber_beam_dark", 2.5, Color.WHITE, LAYER_SOLID, false)
	_mats.add_solid_prop_box(b, "HullMid", Vector3(0.0, 0.40, -0.20), Vector3(2.85, 0.74, 6.20), Vector3.ZERO, "harbor_wood_pier", 2.5, Color(0.96, 0.92, 0.86), LAYER_SOLID, false)
	_mats.add_solid_prop_box(b, "HullDeck", Vector3(0.0, 0.82, -0.20), Vector3(2.55, 0.14, 5.90), Vector3.ZERO, "wood_planks_oak", 2.2, Color.WHITE, LAYER_SOLID, false)
	_mats.add_solid_prop_box(b, "HullFore", Vector3(0.0, 0.48, 3.60), Vector3(1.56, 0.86, 1.50), Vector3.ZERO, "harbor_wood_pier", 2.2, Color(0.96, 0.92, 0.86), LAYER_SOLID, false)
	_mats.add_solid_prop_box(b, "HullProw", Vector3(0.0, 0.66, 4.70), Vector3(0.66, 0.96, 0.96), Vector3.ZERO, "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID, false)
	_mats.add_solid_prop_box(b, "Bowsprit", Vector3(0.0, 1.40, 5.40), Vector3(0.16, 0.16, 2.20), Vector3(-14.0, 0.0, 0.0), "timber_beam_dark", 1.8, Color.WHITE, LAYER_SOLID, false)

	# Gunwales & Stern Cabin
	_mats.add_solid_prop_box(b, "GunwaleL", Vector3(-1.32, 1.00, -0.20), Vector3(0.18, 0.24, 6.00), Vector3.ZERO, "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID, false)
	_mats.add_solid_prop_box(b, "GunwaleR", Vector3( 1.32, 1.00, -0.20), Vector3(0.18, 0.24, 6.00), Vector3.ZERO, "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID, false)
	_mats.add_solid_prop_box(b, "SternCabin", Vector3(0.0, 1.24, -2.35), Vector3(2.05, 0.72, 1.80), Vector3.ZERO, "wood_oak_furniture", 2.0, Color.WHITE, LAYER_SOLID, false)
	_mats.add_solid_prop_box(b, "SternRudder", Vector3(0.0, 0.20, -3.95), Vector3(0.16, 1.15, 0.56), Vector3.ZERO, "timber_beam_dark", 1.5, Color.WHITE, LAYER_SOLID, false)

	# Mast, booms & curved billowed sail
	var main_z := -0.35 if twin_masted else 0.35
	var main_h := 8.10 if twin_masted else 6.60
	_mats.add_solid_cylinder(b, "MainMast", Vector3(0.0, 0.88, main_z), 0.15, main_h, "timber_beam_dark", 8, 2.4, Color.WHITE, LAYER_SOLID, false)
	_mats.add_solid_prop_box(b, "UpperYard", Vector3(0.0, main_h - 0.35, main_z + 0.18), Vector3(4.50, 0.15, 0.15), Vector3.ZERO, "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID, false)
	_mats.add_solid_prop_box(b, "LowerBoom", Vector3(0.0, 2.55, main_z + 0.18), Vector3(3.95, 0.14, 0.14), Vector3.ZERO, "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID, false)
	_add_boat_curved_sail(b, "MainSail", main_z + 0.22, main_h - 0.42, 2.62, 2.12, 1.86, 0.80)

	if twin_masted:
		_mats.add_solid_cylinder(b, "ForeMast", Vector3(0.0, 0.88, 2.35), 0.12, 6.20, "timber_beam_dark", 8, 2.2, Color.WHITE, LAYER_SOLID, false)
		_mats.add_solid_prop_box(b, "ForeYard", Vector3(0.0, 6.45, 2.50), Vector3(3.25, 0.13, 0.13), Vector3.ZERO, "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID, false)
		_mats.add_solid_prop_box(b, "ForeBoom", Vector3(0.0, 2.65, 2.50), Vector3(2.85, 0.12, 0.12), Vector3.ZERO, "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID, false)
		_add_boat_curved_sail(b, "ForeSail", 2.54, 6.40, 2.70, 1.52, 1.32, 0.60)
		var cfp := b.get_child_count()
		R29Kit.add_pennant_banner(b, _mats, "ForePennant", Vector3(0.0, 7.05, 2.35), 0.60, 0.88, 18.0, "teal_festival", false)
		for ci in range(cfp, b.get_child_count()):
			_rename_child_meshes_prefix(b.get_child(ci), "Banner_")

	var cmp := b.get_child_count()
	R29Kit.add_pennant_banner(b, _mats, "MastPennant", Vector3(0.0, main_h + 0.68, main_z), 0.72, 1.05, 18.0, "crimson_gold", false)
	for ci in range(cmp, b.get_child_count()):
		_rename_child_meshes_prefix(b.get_child(ci), "Banner_")
	var cbl := b.get_child_count()
	R27Props3D.add_3d_lantern(b, _mats, "BowLantern", Vector3(0.0, 1.55, 4.45), 0.40, 0.50, 1.4, false)
	for ci in range(cbl, b.get_child_count()):
		_rename_child_meshes_prefix(b.get_child(ci), "Lantern_")
	_mats.add_solid_cylinder(b, "CargoBarrel", Vector3(-0.55, 0.89, -0.75), 0.32, 0.78, "wood_oak_furniture", 8, 1.2, Color(0.92, 0.82, 0.70), LAYER_SOLID, false)
	_record_audit("ship_" + bname.to_lower(), "ship", Vector3(pos.x, WATER_Y, pos.z), Vector3(2.85 * sc, 2.0, 7.6 * sc), WATER_Y, b)
	return b


func _add_boat_curved_sail(parent: Node3D, sname: String, z_pos: float, y_top: float, y_bot: float, hw_top: float, hw_bot: float, belly_depth: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 3
	var cols := 3
	for ri in range(rows):
		for ci in range(cols):
			var p00 := _sail_pt(ci, ri, cols, rows, z_pos, y_top, y_bot, hw_top, hw_bot, belly_depth)
			var p10 := _sail_pt(ci + 1, ri, cols, rows, z_pos, y_top, y_bot, hw_top, hw_bot, belly_depth)
			var p01 := _sail_pt(ci, ri + 1, cols, rows, z_pos, y_top, y_bot, hw_top, hw_bot, belly_depth)
			var p11 := _sail_pt(ci + 1, ri + 1, cols, rows, z_pos, y_top, y_bot, hw_top, hw_bot, belly_depth)
			var u0 := float(ci) / float(cols)
			var u1 := float(ci + 1) / float(cols)
			var v0 := float(ri) / float(rows)
			var v1 := float(ri + 1) / float(rows)
			var n0 := (p10 - p00).cross(p01 - p00).normalized()
			if n0.z < 0.0:
				n0 = -n0
			st.set_normal(n0); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_normal(n0); st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
			st.set_normal(n0); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_normal(n0); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_normal(n0); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_normal(n0); st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
	st.generate_tangents()
	var mesh := st.commit()
	if mesh != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, _mats.get_world_mat("sail_cloth_cream", Vector2.ONE, Color(1.03, 1.0, 0.96), false, true))
	var mi := MeshInstance3D.new()
	mi.name = sname
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	_mats.mark_no_batch(mi)


func _sail_pt(ci: int, ri: int, cols: int, rows: int, z_pos: float, y_top: float, y_bot: float, hw_top: float, hw_bot: float, belly_depth: float) -> Vector3:
	var u := float(ci) / float(cols)
	var v := float(ri) / float(rows)
	var half_w := lerpf(hw_top, hw_bot, v)
	var sx := lerpf(-half_w, half_w, u)
	var sy := lerpf(y_top, y_bot, v)
	var belly := belly_depth * sin(u * PI) * sin(v * PI) + 0.10 * sin(v * PI)
	return Vector3(sx, sy, z_pos + belly)


func _build_harbor_lighthouse(parent: Node3D, lp: Vector3) -> void:
	var g := Node3D.new()
	g.name = "SW_HarborLighthouse"
	g.position = lp
	parent.add_child(g)

	# 4-tier striped stone & plaster tower (embedded -0.06m below quay)
	_mats.add_solid_cylinder(g, "LighthousePlinth", Vector3(0.0, -0.06, 0.0), 3.40, 1.26, "curb_stone", 8, 3.2, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "LighthouseTier1", Vector3(0.0, 1.20, 0.0), 2.95, 3.30, "stone_foundation", 8, 3.2, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "LighthouseTier2", Vector3(0.0, 4.50, 0.0), 2.65, 3.20, "plaster_timber_cream", 8, 3.0, Color(1.04, 1.0, 0.94), LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "LighthouseTier3", Vector3(0.0, 7.70, 0.0), 2.38, 3.10, "stone_foundation", 8, 2.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "LighthouseTier4", Vector3(0.0, 10.80, 0.0), 2.12, 2.90, "plaster_timber_cream", 8, 2.8, Color(1.04, 1.0, 0.94), LAYER_SOLID, true)

	_mats.add_solid_cylinder(g, "LighthouseCorbel", Vector3(0.0, 13.70, 0.0), 2.62, 0.48, "curb_stone", 8, 2.6, Color(0.96, 0.94, 0.90), LAYER_SOLID, true)
	for gi in range(8):
		var a0 := float(gi) * TAU / 8.0
		var a_mid := (float(gi) + 0.5) * TAU / 8.0
		_mats.add_solid_prop_box(g, "GalPost_%d" % gi, Vector3(cos(a0) * 2.50, 14.66, sin(a0) * 2.50), Vector3(0.12, 0.96, 0.12), Vector3(0.0, -rad_to_deg(a0), 0.0), "timber_beam_dark", 1.5, Color(0.28, 0.30, 0.34), LAYER_SOLID, true)
		var seg_l := (TAU * 2.50 / 8.0) * 1.02
		_mats.add_solid_prop_box(g, "GalRail_%d" % gi, Vector3(cos(a_mid) * 2.50, 15.10, sin(a_mid) * 2.50), Vector3(0.12, 0.12, seg_l), Vector3(0.0, -rad_to_deg(a_mid), 0.0), "timber_beam_dark", 1.5, Color(0.28, 0.30, 0.34), LAYER_SOLID, true)

	# Glowing lantern room & rotating golden beacon!
	_mats.add_solid_cylinder(g, "LanternRoomGlass", Vector3(0.0, 14.18, 0.0), 1.48, 2.10, "window_warm_leaded", 8, 2.0, Color(1.12, 0.96, 0.62), LAYER_SOLID, true)
	for li in range(8):
		var la := float(li) * TAU / 8.0
		_mats.add_solid_prop_box(g, "LanternMullion_%d" % li, Vector3(cos(la) * 1.54, 15.22, sin(la) * 1.54), Vector3(0.14, 2.12, 0.14), Vector3(0.0, -rad_to_deg(la), 0.0), "timber_beam_dark", 1.5, Color(0.28, 0.30, 0.34), LAYER_SOLID, true)

	_lighthouse_beacon_piv = Node3D.new()
	_lighthouse_beacon_piv.name = "LighthouseBeaconPivot"
	_lighthouse_beacon_piv.position = Vector3(0.0, 15.25, 0.0)
	_lighthouse_beacon_piv.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	g.add_child(_lighthouse_beacon_piv)
	_mats.mark_no_batch(_lighthouse_beacon_piv)

	var lens := MeshInstance3D.new()
	lens.name = "BeaconLens"
	lens.mesh = _mats.make_box_mesh(Vector3(0.55, 0.72, 1.35), "plaster_timber_cream", 0.8, Color(1.30, 1.08, 0.60))
	lens.material_override = _mats.get_world_mat("plaster_timber_cream", Vector2.ONE, Color(1.30, 1.08, 0.60), false, false, 1.4, Color(1.0, 0.84, 0.44))
	_lighthouse_beacon_piv.add_child(lens)

	var beacon_omni := OmniLight3D.new()
	beacon_omni.name = "LighthouseBeaconOmni"
	beacon_omni.light_color = Color("#FFCC70")
	beacon_omni.light_energy = 3.6
	beacon_omni.omni_range = 30.0
	beacon_omni.omni_attenuation = 1.15
	beacon_omni.shadow_enabled = false
	_lighthouse_beacon_piv.add_child(beacon_omni)
	_lantern_lights.append({"light": beacon_omni, "base_energy": 3.6, "phase": 0.4})

	var spot := SpotLight3D.new()
	spot.name = "LighthouseRotatingSpot"
	spot.position = Vector3(0.0, 0.0, 0.75)
	spot.light_color = Color("#FFE29A")
	spot.light_energy = 4.2
	spot.spot_range = 48.0
	spot.spot_angle = 24.0
	spot.shadow_enabled = false
	_lighthouse_beacon_piv.add_child(spot)

	var clc := g.get_child_count()
	R27Props3D.add_3d_conical_turret(g, _mats, "LighthouseCap", Vector3(0.0, 16.22, 0.0), Vector3(1.00, 1.05, 1.00), 22.5, "roof_terracotta", Color(1.02, 0.94, 0.88))
	for ci in range(clc, g.get_child_count()):
		_rename_child_meshes_prefix(g.get_child(ci), "Roof_")
	_mats.add_solid_prop_box(g, "LighthouseDoor", Vector3(2.96, 1.35, 0.0), Vector3(0.20, 2.40, 1.48), Vector3.ZERO, "door_oak_arched", 2.0, Color.WHITE, LAYER_SOLID, true)
	_record_audit("landmark_harbor_lighthouse", "landmark", lp, Vector3(6.8, 20.0, 6.8), HARBOR_Y, g)


# ---------------------------------------------------------------------------
# 6. East Outer Training Arena & Open Flower Bazaar (+50.0, 0.0, +16.0)
# ---------------------------------------------------------------------------
func _build_east_training_arena_and_bazaar() -> void:
	var g := _make_group("East_TrainingArenaAndBazaar")
	var ap := Vector3(50.0, MAIN_Y, 16.0)

	# Walkable circular raised stone sparring ring (R=6.0m top +0.18m) + bevel step ring (R=6.5m top +0.09m)
	# Leaves West approach at (43.0, 0.0, 16.0) flush at Y = 0.0!
	_mats.add_solid_cylinder(g, "Arena_Walk_StepRing", ap + Vector3(0.0, -0.12, 0.0), 6.50, 0.21, "curb_stone", 20, 3.6, Color(0.96, 0.94, 0.90), LAYER_WALKABLE, true)
	_mats.add_solid_cylinder(g, "Arena_Walk_SparRing", ap + Vector3(0.0, -0.20, 0.0), 6.00, 0.38, "plaza_flagstone", 20, 3.6, Color(1.04, 1.00, 0.92), LAYER_WALKABLE, true)

	# 3 Tiered Stone Spectator Benches on N, E, S arcs (around r_arena = 7.4..8.6m)
	for bi in range(3):
		var ba_deg := -78.0 + float(bi) * 78.0
		var bp := ap + _polar_v3(7.6, ba_deg, 0.0)
		var yaw_in := rad_to_deg(atan2(ap.x - bp.x, ap.z - bp.z))
		var b_holder := Node3D.new()
		b_holder.name = "ArenaSpectatorStand_%d" % bi
		b_holder.position = bp
		b_holder.rotation_degrees.y = yaw_in
		g.add_child(b_holder)
		# Lower stone bench + upper stone tier
		_mats.add_solid_prop_box(b_holder, "Tier1", Vector3(0.0, 0.21, 0.35), Vector3(3.60, 0.54, 0.65), Vector3.ZERO, "stone_foundation", 2.4, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(b_holder, "Tier2", Vector3(0.0, 0.45, -0.32), Vector3(3.60, 1.02, 0.68), Vector3.ZERO, "curb_stone", 2.4, Color(0.95, 0.92, 0.88), LAYER_SOLID, true)
		_record_audit("prop_arena_stand_%d" % bi, "prop", bp, Vector3(3.6, 1.0, 1.4), 0.0, b_holder)

	# 2 Weapon Racks & 3 Training Dummies
	for wi in range(2):
		var wang := -115.0 if wi == 0 else 115.0
		var wp := ap + _polar_v3(7.2, wang, 0.0)
		var wyaw := rad_to_deg(atan2(ap.x - wp.x, ap.z - wp.z))
		var wr := Node3D.new()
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
		_record_audit("prop_arena_rack_%d" % wi, "prop", wp, Vector3(1.8, 1.6, 0.6), 0.0, wr)

	for di in range(3):
		var dang := -32.0 + float(di) * 32.0
		var dp := ap + _polar_v3(5.0, dang, 0.18)
		var dyaw := rad_to_deg(atan2(ap.x - dp.x, ap.z - dp.z))
		var dm := Node3D.new()
		dm.name = "ArenaDummy_%d" % di
		dm.position = dp
		dm.rotation_degrees.y = dyaw
		g.add_child(dm)
		_mats.add_solid_cylinder(dm, "DummyPost", Vector3(0.0, -0.04, 0.0), 0.12, 1.46, "timber_beam_dark", 8, 1.4, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(dm, "DummyTorso", Vector3(0.0, 1.15, 0.0), Vector3(0.56, 0.76, 0.42), Vector3.ZERO, "plaster_warm_ochre", 1.2, Color(1.04, 0.92, 0.62), LAYER_SOLID, true)
		_mats.add_solid_prop_box(dm, "DummyArmBar", Vector3(0.0, 1.28, 0.0), Vector3(1.16, 0.14, 0.14), Vector3.ZERO, "timber_beam_dark", 1.2, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(dm, "DummyHead", Vector3(0.0, 1.72, 0.0), Vector3(0.32, 0.34, 0.32), Vector3.ZERO, "plaster_warm_ochre", 1.0, Color(1.04, 0.92, 0.62), LAYER_SOLID, true)
		_record_audit("prop_arena_dummy_%d" % di, "prop", dp, Vector3(1.16, 1.9, 0.42), 0.18, dm)

	# 2 Festive Open Flower Bazaar Canopies north of the arena
	var bazaar_specs := [
		["FlowerBazaar_South", Vector3(49.5, MAIN_Y, 2.5),  170.0, "awning_red_cream"],
		["FlowerBazaar_North", Vector3(53.0, MAIN_Y, -4.0), -165.0, "awning_teal_gold"],
	]
	for bz in bazaar_specs:
		var ba := bz as Array
		_build_open_market_canopy(g, str(ba[0]), ba[1] as Vector3, float(ba[2]), str(ba[3]))

	# Arena perimeter streetlamps
	_add_streetlamp(g, "ArenaLamp_NW", ap + Vector3(-5.8, 0.0, -5.6), 45.0, 1.35, 11.0, 0.2)
	_add_streetlamp(g, "ArenaLamp_SW", ap + Vector3(-5.8, 0.0,  5.6), 135.0, 1.35, 11.0, 1.8)
	_record_audit("landmark_east_arena", "landmark", ap + Vector3(7.6, 0.0, 0.0), Vector3(13.0, 1.8, 13.0), MAIN_Y, g)


func _build_open_market_canopy(parent: Node3D, cname: String, pos: Vector3, yaw_deg: float, awning_tex: String) -> void:
	var c := Node3D.new()
	c.name = cname
	c.position = pos
	c.rotation_degrees.y = yaw_deg
	parent.add_child(c)

	# 4 timber corner posts (LAYER_SOLID) + counter + flower/fruit crates + high slanted striped canopy (>= 2.55m)
	for px_v in [-1.55, 1.55]:
		var px: float = float(px_v)
		for pz_v in [-1.05, 1.05]:
			var pz: float = float(pz_v)
			_mats.add_solid_cylinder(c, "Post_%.1f_%.1f" % [px, pz], Vector3(px, -0.06, pz), 0.11, 2.76, "timber_beam_dark", 8, 1.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(c, "StallCounter", Vector3(0.0, 0.42, 0.32), Vector3(2.70, 0.96, 0.80), Vector3.ZERO, "wood_oak_furniture", 2.0, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(c, "CrateL", Vector3(-0.75, 1.06, 0.32), Vector3(0.68, 0.32, 0.56), Vector3.ZERO, "market_fruit_crates", 1.2, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(c, "CrateR", Vector3( 0.75, 1.06, 0.32), Vector3(0.68, 0.32, 0.56), Vector3.ZERO, "market_fruit_crates", 1.2, Color(1.04, 0.96, 0.88), LAYER_SOLID, true)
	R28Trees.add_3d_shrub_flowers(c, _mats, "StallBlooms", Vector3(0.0, 0.92, 0.32), 0.72, Color(1.12, 0.72, 0.82), 15.0)
	_mats.add_solid_prop_box(c, "CanopyRoof", Vector3(0.0, 2.86, 0.0), Vector3(3.60, 0.14, 2.65), Vector3(14.0, 0.0, 0.0), awning_tex, 2.0, Color.WHITE, LAYER_SOLID, true)
	_record_audit("stall_" + cname.to_lower(), "stall", pos, Vector3(3.6, 3.0, 2.6), MAIN_Y, c)


# ---------------------------------------------------------------------------
# 7. West Outer Open Clock Pavilion & Orchard (-50.0, 0.0, -18.0)
# ---------------------------------------------------------------------------
func _build_west_clock_pavilion_and_orchard() -> void:
	var g := _make_group("West_ClockPavilionAndOrchard")
	var pp := Vector3(-50.0, MAIN_Y, -18.0)

	# Walkable octagonal stone floor plinth (R=5.5m, top +0.12m, open-sided inside!)
	_mats.add_solid_cylinder(g, "Pavilion_Walk_Plinth", pp + Vector3(0.0, -0.15, 0.0), 5.50, 0.27, "plaza_flagstone", 8, 3.4, Color(1.04, 1.00, 0.94), LAYER_WALKABLE, true)

	# 8 octagonal stone & timber support columns at R = 4.75m
	var pier_r := 4.75
	for pi in range(8):
		var a := float(pi) * TAU / 8.0 + PI / 8.0
		var p_pos := pp + Vector3(cos(a) * pier_r, 0.0, sin(a) * pier_r)
		_mats.add_solid_prop_box(g, "PavilionPierBase_%d" % pi, p_pos + Vector3(0.0, 0.28, 0.0), Vector3(0.56, 0.44, 0.56), Vector3.ZERO, "stone_foundation", 2.0, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_cylinder(g, "PavilionPierPost_%d" % pi, p_pos + Vector3(0.0, 0.50, 0.0), 0.18, 3.30, "timber_beam_dark", 8, 2.2, Color.WHITE, LAYER_SOLID, true)

		var a_mid := (float(pi) + 0.5) * TAU / 8.0 + PI / 8.0
		var yaw_m := -rad_to_deg(a_mid) + 90.0
		var seg_l := (TAU * pier_r / 8.0) * 0.96
		_mats.add_solid_prop_box(g, "PavilionRingBeam_%d" % pi, pp + Vector3(cos(a_mid) * pier_r, 3.92, sin(a_mid) * pier_r), Vector3(seg_l, 0.34, 0.34), Vector3(0.0, yaw_m, 0.0), "timber_beam_dark", 2.4, Color.WHITE, LAYER_SOLID, true)

	# Conical slate-blue pavilion roof + 4 decorative cardinal clock dial medallions on frieze
	var cpr := g.get_child_count()
	R27Props3D.add_3d_conical_turret(g, _mats, "ClockPavilionRoof", pp + Vector3(0.0, 4.10, 0.0), Vector3(1.88, 1.25, 1.88), 22.5, "roof_slate_blue", Color(0.92, 0.96, 1.02))
	for ci in range(cpr, g.get_child_count()):
		_rename_child_meshes_prefix(g.get_child(ci), "Roof_")
	for fi in range(4):
		var fang := float(fi) * 90.0
		var fpos := pp + _polar_v3(4.92, fang, 4.10)
		_mats.add_solid_prop_box(g, "PavilionClockFace_%d" % fi, fpos, Vector3(0.95, 0.95, 0.18), Vector3(0.0, -fang + 90.0, 0.0), "plaster_timber_cream", 1.0, Color(1.16, 1.10, 0.92), LAYER_SOLID, true)

	# Animated swinging brass bell hanging safely overhead (Y = 2.6..3.8m)
	_mats.add_solid_prop_box(g, "BellCrossYoke", pp + Vector3(0.0, 3.88, 0.0), Vector3(4.20, 0.24, 0.24), Vector3.ZERO, "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID, true)
	_pavilion_bell_piv = Node3D.new()
	_pavilion_bell_piv.name = "PavilionBellPivot"
	_pavilion_bell_piv.position = pp + Vector3(0.0, 3.76, 0.0)
	_pavilion_bell_piv.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	g.add_child(_pavilion_bell_piv)
	_mats.mark_no_batch(_pavilion_bell_piv)

	var bell_mesh := R27Props3D._get_lathe_mesh(
		_mats,
		[Vector2(0.56, -1.02), Vector2(0.50, -0.88), Vector2(0.38, -0.64), Vector2(0.32, -0.22), Vector2(0.18, -0.04)],
		14, "wood_oak_furniture", 0.8, Color(1.28, 1.00, 0.44), 0.06
	)
	R27Props3D._spawn_mesh(_pavilion_bell_piv, _mats, "Bell_PavilionBrass", bell_mesh, Vector3.ZERO, Vector3.ZERO, true, false)

	var pv_light := OmniLight3D.new()
	pv_light.name = "PavilionWarmLight"
	pv_light.position = pp + Vector3(0.0, 3.30, 0.0)
	pv_light.light_color = Color("#FFD488")
	pv_light.light_energy = 1.65
	pv_light.omni_range = 12.0
	pv_light.shadow_enabled = false
	g.add_child(pv_light)
	_lantern_lights.append({"light": pv_light, "base_energy": 1.65, "phase": 0.9})

	# 4 courtyard benches & flowerbeds around the pavilion
	for bi in range(4):
		var bang := 45.0 + float(bi) * 90.0
		var b_pos := pp + _polar_v3(6.8, bang, 0.0)
		var yaw_in := rad_to_deg(atan2(pp.x - b_pos.x, pp.z - b_pos.z))
		_add_stone_bench(g, "PavilionBench_%d" % bi, b_pos, yaw_in, true)
		var fp := pp + _polar_v3(6.9, bang + 45.0, 0.0)
		_add_flower_planter(g, "PavilionPlanter_%d" % bi, fp, Vector2(1.8, 1.1), -bang - 45.0 + 90.0)

	_add_streetlamp(g, "PavilionLamp_E", pp + Vector3(7.2, 0.0, 2.8), -70.0, 1.30, 10.5, 0.7)
	_add_streetlamp(g, "PavilionLamp_S", pp + Vector3(2.2, 0.0, 7.2), 180.0, 1.30, 10.5, 1.9)
	var pier0_pos := pp + Vector3(cos(PI / 8.0) * pier_r, 0.0, sin(PI / 8.0) * pier_r)
	_record_audit("landmark_west_clock_pavilion", "landmark", pier0_pos, Vector3(11.0, 7.8, 11.0), MAIN_Y, g)


# ---------------------------------------------------------------------------
# 8. 360-Degree Circular Stone Curtain Wall & Bastion Watchtowers
# ---------------------------------------------------------------------------
func _build_outer_curtain_wall_and_bastions() -> void:
	var g := _make_group("Perimeter_CircularCurtainWall")

	# West & East Curtain Walls at r = 62.2m (with openings around West/East Bastion Watchtowers at 180 and 0 deg!)
	var main_wall_arcs := [
		[138.9, 175.6, 8],
		[184.4, 217.1, 8],
		[-37.1,  -4.4, 8],
		[  4.4,  41.1, 8],
	]
	for wi in range(main_wall_arcs.size()):
		var wa := main_wall_arcs[wi] as Array
		_build_crenellated_wall_arc(g, "CurtainWallMain_%d" % wi, MAIN_Y, 61.85, 1.45, 5.4, float(wa[0]), float(wa[1]), int(wa[2]))

	# North Terrace Curtain Wall (r = 63.60m so even Pilaster r_out=64.43m clears 64.5m terrace rim!)
	var north_wall_arcs := [
		[-141.1, -97.8, 10],
		[ -82.2, -58.6, 6],
	]
	for nwi in range(north_wall_arcs.size()):
		var na := north_wall_arcs[nwi] as Array
		_build_crenellated_wall_arc(g, "CurtainWallNorth_%d" % nwi, NORTH_Y, 63.60, 1.40, 4.8, float(na[0]), float(na[1]), int(na[2]))

	# NE Windmill Bastion Rim Parapet (r = 70.0m strictly inside 71.0m lawn rim, clear of EastFlank)
	_build_crenellated_wall_arc(g, "WindmillBastionParapet", NORTH_Y, 70.0, 1.15, 2.0, -57.4, -38.9, 6)

	# West & East Round Bastion Watchtowers at (-62, 0, 0) & (+62, 0, 0)
	for side in [["WestWatchtower", Vector3(-62.0, MAIN_Y, 0.0)], ["EastWatchtower", Vector3(62.0, MAIN_Y, 0.0)]]:
		var sa := side as Array
		_build_round_bastion_tower(g, str(sa[0]), sa[1] as Vector3, 3.15, 8.6, "roof_slate_blue", Color(0.90, 0.95, 1.0))

	# 2 Harbor Sea-Fort Bastion Towers at (-42, -2.4, +46) & (+42, -2.4, +46) + stepped wing links to Curtain Wall
	for sfort in [["HarborSeaFort_W", Vector3(-42.0, HARBOR_Y, 46.0), Vector3(-46.1, MAIN_Y, 41.5)], ["HarborSeaFort_E", Vector3(42.0, HARBOR_Y, 46.0), Vector3(46.1, MAIN_Y, 41.5)]]:
		var fa := sfort as Array
		var tpos := fa[1] as Vector3
		var wend := fa[2] as Vector3
		_build_round_bastion_tower(g, str(fa[0]), tpos, 3.25, 9.6, "roof_terracotta", Color(1.0, 0.94, 0.88))
		var mid_link := Vector3((tpos.x + wend.x) * 0.5, 2.2, (tpos.z + wend.z) * 0.5)
		var d_link := Vector2(wend.x - tpos.x, wend.z - tpos.z)
		var yaw_l := -rad_to_deg(atan2(d_link.y, d_link.x))
		_mats.add_solid_prop_box(g, str(fa[0]) + "_LinkWall", mid_link, Vector3(maxf(1.0, d_link.length() - 1.2), 6.8, 1.35), Vector3(0.0, yaw_l, 0.0), "stone_foundation", 3.6, Color.WHITE, LAYER_SOLID, true)


func _build_crenellated_wall_arc(parent: Node3D, prefix: String, base_y: float, radius: float, thickness: float, height: float, ang0_deg: float, ang1_deg: float, segs: int) -> void:
	var n_segs := maxi(1, segs)
	var span := ang1_deg - ang0_deg
	var d_ang := span / float(n_segs)
	var chord_in := 2.0 * (radius - thickness * 0.58) * sin(deg_to_rad(absf(d_ang) * 0.5)) - 0.14
	var seg_len := maxf(0.48, chord_in)
	var cy := base_y - 0.08 + (height + 0.08) * 0.5
	var top_y := base_y + height

	for si in range(n_segs):
		var a_mid := ang0_deg + (float(si) + 0.5) * d_ang
		var p_xz := _polar_xz(radius, a_mid)
		var yaw_t := -a_mid + 90.0
		_mats.add_solid_prop_box(parent, "%s_Seg_%d" % [prefix, si], Vector3(p_xz.x, cy, p_xz.y), Vector3(seg_len, height + 0.08, thickness), Vector3(0.0, yaw_t, 0.0), "stone_foundation", 3.8, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(parent, "%s_Cap_%d" % [prefix, si], Vector3(p_xz.x, top_y + 0.08, p_xz.y), Vector3(seg_len + 0.08, 0.24, thickness + 0.16), Vector3(0.0, yaw_t, 0.0), "curb_stone", 3.2, Color(0.98, 0.95, 0.90), LAYER_SOLID, true)

		# Merlons embedded inside Cap top with zero coplanar overlap
		for m_off_v in [-seg_len * 0.25, seg_len * 0.25]:
			var m_off: float = float(m_off_v)
			var tang := Vector3(cos(deg_to_rad(yaw_t)), 0.0, -sin(deg_to_rad(yaw_t)))
			var m_pos: Vector3 = Vector3(p_xz.x, top_y + 0.52, p_xz.y) + tang * m_off
			_mats.add_solid_prop_box(parent, "%s_Merlon_%d_%.1f" % [prefix, si, m_off], m_pos, Vector3(minf(0.85, seg_len * 0.38), 0.72, thickness * 0.42), Vector3(0.0, yaw_t, 0.0), "stone_foundation", 2.0, Color.WHITE, LAYER_SOLID, true)

		if si % 2 == 0:
			var p_j := _polar_xz(radius, ang0_deg + float(si) * d_ang)
			var yaw_j := -ang0_deg - float(si) * d_ang + 90.0
			_mats.add_solid_prop_box(parent, "%s_Pilaster_%d" % [prefix, si], Vector3(p_j.x, cy, p_j.y), Vector3(0.58, maxf(0.4, height - 0.10), thickness + 0.26), Vector3(0.0, yaw_j, 0.0), "curb_stone", 3.2, Color(0.94, 0.92, 0.88), LAYER_SOLID, true)
			if si % 4 == 0 and height >= 4.0:
				var in_dir := Vector2(-p_xz.x, -p_xz.y).normalized()
				var ban_pos := Vector3(p_xz.x + in_dir.x * (thickness * 0.55 + 0.14), base_y + height * 0.46, p_xz.y + in_dir.y * (thickness * 0.55 + 0.14))
				var cwb := parent.get_child_count()
				R29Kit.add_pennant_banner(parent, _mats, "%s_Banner_%d" % [prefix, si], ban_pos, 0.84, 1.65, yaw_t, "crimson_gold", true)
				for ci in range(cwb, parent.get_child_count()):
					_rename_child_meshes_prefix(parent.get_child(ci), "Banner_")

	var audit_ang: float = ang0_deg + (floorf(float(n_segs) * 0.5) + 0.5) * d_ang
	_record_audit(prefix.to_lower(), "landmark", _polar_v3(radius, audit_ang, base_y), Vector3(2.0, height, 2.0), base_y, parent)


func _build_round_bastion_tower(parent: Node3D, tname: String, tpos: Vector3, radius: float, height: float, roof_tex: String, roof_tint: Color) -> void:
	_mats.add_solid_cylinder(parent, tname + "_Plinth", tpos + Vector3(0.0, -0.08, 0.0), radius + 0.42, 1.18, "curb_stone", 12, 3.2, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_cylinder(parent, tname + "_Shaft", tpos + Vector3(0.0, 1.10, 0.0), radius, height - 1.10, "stone_foundation", 12, 3.5, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_cylinder(parent, tname + "_Corbel", tpos + Vector3(0.0, height, 0.0), radius + 0.34, 0.52, "curb_stone", 12, 2.8, Color(0.98, 0.95, 0.90), LAYER_SOLID, true)
	for mi in range(8):
		var ma := float(mi) * TAU / 8.0
		_mats.add_solid_prop_box(parent, "%s_Merlon_%d" % [tname, mi], tpos + Vector3(cos(ma) * (radius + 0.05), height + 0.84, sin(ma) * (radius + 0.05)), Vector3(0.75, 0.72, 0.44), Vector3(0.0, -rad_to_deg(ma) + 90.0, 0.0), "stone_foundation", 1.8, Color.WHITE, LAYER_SOLID, true)
	var crt := parent.get_child_count()
	R27Props3D.add_3d_conical_turret(parent, _mats, tname + "_Turret", tpos + Vector3(0.0, height + 0.55, 0.0), Vector3(radius * 0.48, 1.05, radius * 0.48), 22.5, roof_tex, roof_tint)
	for ci in range(crt, parent.get_child_count()):
		_rename_child_meshes_prefix(parent.get_child(ci), "Roof_")
	_record_audit("landmark_" + tname.to_lower(), "landmark", tpos, Vector3(radius * 2.0, height + 3.0, radius * 2.0), tpos.y, parent)


# ---------------------------------------------------------------------------
# 9. Ring Road & Harbor Streetlamps (strictly off patrol paths)
# ---------------------------------------------------------------------------
func _build_ring_road_streetlamps() -> void:
	var g := _make_group("Props_RingRoadStreetlamps")
	# 8 warm streetlamps on outer curb of Inner Ring Boulevard (r = 25.0m) between radial lanes
	var ring_lamp_angles := [-158.0, -106.0, -74.0, -22.0, 22.0, 60.0, 120.0, 154.0]
	for i in range(ring_lamp_angles.size()):
		var ang := float(ring_lamp_angles[i])
		var lpos := _polar_v3(25.0, ang, MAIN_Y)
		var yaw_in := rad_to_deg(atan2(-lpos.x, -lpos.z))
		_add_streetlamp(g, "RingBlvdLamp_%d" % i, lpos, yaw_in, 1.25, 10.5, float(i) * 0.9)

	# Outer Ring West & East lamps at r = 43.0m
	for ang_v in [148.0, 178.0, 206.0, -28.0, 8.0, 32.0]:
		var ang: float = float(ang_v)
		var lp := _polar_v3(43.0, ang, MAIN_Y)
		var yaw_out := rad_to_deg(atan2(lp.x, lp.z))
		_add_streetlamp(g, "OuterRingLamp_%.0f" % ang, lp, yaw_out, 1.20, 10.0, ang * 0.07)

	# North Terrace promenade lamps
	for lp_v in [Vector3(-12.0, NORTH_Y, -44.2), Vector3(12.0, NORTH_Y, -44.2), Vector3(-31.0, NORTH_Y, -42.0), Vector3(31.0, NORTH_Y, -41.5)]:
		var lp: Vector3 = lp_v as Vector3
		_add_streetlamp(g, "NorthTerraceLamp_%.0f" % lp.x, lp, 0.0, 1.25, 10.5, lp.x * 0.1)

	# South Harbor Quay lamps
	for lp_v in [Vector3(-2.0, HARBOR_Y, 55.2), Vector3(-21.0, HARBOR_Y, 50.5), Vector3(12.5, HARBOR_Y, 54.0), Vector3(32.0, HARBOR_Y, 44.0)]:
		var lp: Vector3 = lp_v as Vector3
		_add_streetlamp(g, "HarborQuayLamp_%.0f" % lp.x, lp, 180.0, 1.25, 10.5, lp.x * 0.1)


# ---------------------------------------------------------------------------
# 10. 3D Tree Groves & Flowering Shrubs (Strict Clearance Enforced!)
# ---------------------------------------------------------------------------
func _build_tree_groves_and_shrubs() -> void:
	var g := _make_group("Foliage_CircularTownGroves")

	var tree_candidates := [
		# Inner District Park Wedges (r = 31..39m, strictly clear of doors/lamps/stairs)
		["oak",     Vector3( -6.5, MAIN_Y, -34.5), 0.94,  18.0],
		["oak",     Vector3(  6.5, MAIN_Y, -34.5), 0.92, -24.0],
		["cypress", Vector3(-11.0, MAIN_Y, -31.0), 1.00,  12.0],
		["cypress", Vector3( 11.0, MAIN_Y, -31.0), 1.00, -15.0],
		["oak",     Vector3( 31.5, MAIN_Y, -14.5), 0.95,  32.0],
		["oak",     Vector3(-31.5, MAIN_Y, -14.5), 0.95, -40.0],
		["oak",     Vector3( 32.0, MAIN_Y,  11.5), 0.94,  54.0],
		["pine",    Vector3(-35.5, MAIN_Y,  11.0), 0.92, -18.0],
		["cypress", Vector3(  2.5, MAIN_Y,  34.0), 0.96,  20.0],
		["cypress", Vector3( -2.5, MAIN_Y,  34.0), 0.96, -22.0],
		["oak",     Vector3( 19.5, MAIN_Y,  31.5), 0.90,  42.0],
		["oak",     Vector3(-19.5, MAIN_Y,  32.5), 0.90, -35.0],

		# West Outer Orchard & Park (around Clock Pavilion & Aren's Home)
		["oak",     Vector3(-56.0, MAIN_Y,  -6.5), 1.05,  15.0],
		["oak",     Vector3(-56.5, MAIN_Y,   3.5), 1.02, -32.0],
		["oak",     Vector3(-52.5, MAIN_Y, -27.5), 1.00,  48.0],
		["pine",    Vector3(-48.0, MAIN_Y, -32.5), 1.04, -12.0],
		["oak",     Vector3(-52.0, MAIN_Y,  26.0), 1.02,  26.0],
		["cypress", Vector3(-44.0, MAIN_Y,  31.5), 1.04, -18.0],
		["pine",    Vector3(-57.5, MAIN_Y,  19.0), 1.00,  62.0],

		# East Outer Park & Gardens (around Arena & NE)
		["oak",     Vector3( 52.0, MAIN_Y, -18.5), 1.04, -22.0],
		["pine",    Vector3( 53.5, MAIN_Y, -24.5), 1.06,  35.0],
		["cypress", Vector3( 46.5, MAIN_Y, -26.5), 1.02, -14.0],
		["oak",     Vector3( 56.5, MAIN_Y, -10.5), 0.98,  44.0],
		["oak",     Vector3( 50.5, MAIN_Y,  29.0), 1.02, -28.0],
		["pine",    Vector3( 46.5, MAIN_Y,  34.5), 1.00,  16.0],

		# North Crescent Terrace Framing Pines & Cypresses
		["cypress", Vector3(-34.5, NORTH_Y, -46.5), 1.06,  10.0],
		["pine",    Vector3(-39.5, NORTH_Y, -41.0), 1.04, -26.0],
		["cypress", Vector3( -7.5, NORTH_Y, -54.0), 1.04,   5.0],
		["cypress", Vector3(  7.5, NORTH_Y, -54.0), 1.04,  -5.0],
		["oak",     Vector3( 31.5, NORTH_Y, -53.5), 0.96,  34.0],
		["pine",    Vector3( 50.0, NORTH_Y, -42.0), 1.05, -42.0],
		["pine",    Vector3( 37.5, NORTH_Y, -54.5), 1.08,  18.0],

		# Outer Hillside Grove outside Curtain Wall (gives lush perimeter silhouette!)
		["pine_c",  Vector3(-68.5, -1.4, -24.0), 1.18,  20.0],
		["pine",    Vector3(-70.0, -1.4,  10.0), 1.22, -35.0],
		["oak",     Vector3(-67.5, -1.4,  28.0), 1.12,  52.0],
		["pine_c",  Vector3( 68.5, -1.4, -18.0), 1.18, -28.0],
		["pine",    Vector3( 70.0, -1.4,  14.0), 1.22,  40.0],
		["oak",     Vector3( 67.5, -1.4,  30.0), 1.12, -16.0],
		["pine_c",  Vector3(-28.0, -0.2, -67.5), 1.20,  14.0],
		["pine",    Vector3( 18.0, -0.2, -68.5), 1.22, -22.0],
		["pine_c",  Vector3( 56.0, -0.2, -51.5), 1.18,  32.0],
	]

	var t_idx := 0
	for tc in tree_candidates:
		var ta := tc as Array
		var kind := str(ta[0])
		var pos := ta[1] as Vector3
		var sc := float(ta[2])
		var yaw := float(ta[3])
		if not _can_place_tree(pos):
			continue
		_placed_tree_positions.append(pos)
		var tname := "TownTree_%d_%s" % [t_idx, kind]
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
		_record_audit(tname, "tree", pos, Vector3(2.8 * sc, 6.2 * sc, 2.8 * sc), pos.y, tnode)

	# Decorative low flowering shrubs tucked beside tree bases & park lawns
	var shrub_spots: Array[Vector3] = [
		Vector3(-8.5, MAIN_Y, -32.8), Vector3(8.5, MAIN_Y, -32.8),
		Vector3(30.2, MAIN_Y, -12.8), Vector3(-30.2, MAIN_Y, -12.8),
		Vector3(30.8, MAIN_Y, 13.0), Vector3(-47.5, MAIN_Y, -28.0),
		Vector3(-54.5, MAIN_Y, -8.5), Vector3(50.5, MAIN_Y, -16.5),
		Vector3(-33.0, NORTH_Y, -44.8), Vector3(30.0, NORTH_Y, -51.8),
	]
	for si in range(shrub_spots.size()):
		var sp: Vector3 = shrub_spots[si]
		var tint := Color(1.10, 0.72, 0.80) if (si % 2 == 0) else Color(1.14, 0.94, 0.50)
		R28Trees.add_3d_shrub_flowers(g, _mats, "ParkShrub_%d" % si, sp, 0.92, tint, float(si) * 41.0)


# ---------------------------------------------------------------------------
# 11. NPCs (Morris, Harold, Guard Rain, Knight, Fisherman, 6 Ring Strollers) & Lore Anchors
# ---------------------------------------------------------------------------
func _register_npcs_and_interactions() -> void:
	_shop_anchors = []

	_npc_anchors = [
		{
			"id": "morris", "char_key": "morris", "name": "镇长莫里斯", "name_zh": "镇长莫里斯",
			"role": "晨风镇镇长", "service": "", "tier": "0m",
			"pos": Vector3(0.0, 0.0, -6.5), "yaw_deg": 0.0,
			"shop_id": "", "dialogue_id": "morris_locked",
		},
		{
			"id": "harold", "char_key": "harold", "name": "风车守望者 哈罗德", "name_zh": "风车守望者 哈罗德",
			"role": "东北风车高台守望者", "service": "", "tier": "+3.6m",
			"pos": Vector3(35.0, NORTH_Y, -44.0), "yaw_deg": -135.0,
			"shop_id": "", "dialogue_id": "harold_windmill_talk",
			"lines": [
				"站在东北半月高台仰望这座旋转巨风车，整座圆形晨风镇、中央喷泉广场和南湾帆影尽收眼底！",
				"风车叶片下缘离高台足有五米半余，即使站在这里吹风观景也宽敞安全得很。",
			],
		},
		{
			"id": "guard_rain", "char_key": "guard_rain", "name": "北门卫兵 雷恩", "name_zh": "北门卫兵 雷恩",
			"role": "北城门守卫", "service": "", "tier": "+3.6m",
			"pos": Vector3(-3.5, NORTH_Y, -57.5), "yaw_deg": 0.0,
			"shop_id": "", "dialogue_id": "guard_rain_gate_talk",
			"lines": [
				"镇长说得没错，北城门外的原野近来聚集了不少魔物，我们正在双塔城门楼轮班戒备。",
				"进门前先去广场东边演武圆场热热身，或者到晨风圣堂祈福补给再出发吧！",
			],
		},
		{
			"id": "arena_knight", "char_key": "guard_rain", "name": "演武教头 雷诺", "name_zh": "演武教头 雷诺",
			"role": "东外环演武场教头", "service": "", "tier": "0m",
			"pos": Vector3(46.0, 0.18, 16.0), "yaw_deg": -90.0,
			"shop_id": "", "dialogue_id": "arena_knight_talk",
			"lines": [
				"东外环这座圆形石砌演武场专为镇里的护卫与冒险者切磋剑术而建！",
				"北边鲜花露天集市摆满了新鲜水果与风铃花束，练完剑顺手带点补给最合适不过。",
			],
		},
		{
			"id": "harbor_fisherman", "char_key": "owen", "name": "港湾水手 欧文", "name_zh": "港湾水手 欧文",
			"role": "南湾码头领航员", "service": "", "tier": "-2.4m",
			"pos": Vector3(-6.0, HARBOR_Y, 49.0), "yaw_deg": 180.0,
			"shop_id": "", "dialogue_id": "harbor_owen_talk",
			"lines": [
				"潮水正稳！两艘白帆大船已经稳稳泊在南半月翡翠港湾的双木栈桥旁。",
				"西边那座条纹石灯塔顶上的旋转琥珀光束整夜都会为返航水手指引方向！",
			],
		},
		{
			"id": "lighthouse_keeper", "char_key": "patron_a", "name": "灯塔守望者 奥尔", "name_zh": "灯塔守望者 奥尔",
			"role": "西南港湾灯塔看守人", "service": "", "tier": "-2.4m",
			"pos": Vector3(-23.5, HARBOR_Y, 44.5), "yaw_deg": 120.0,
			"shop_id": "", "dialogue_id": "lighthouse_keeper_talk",
			"line": "这座二十米高的西南海湾石灯塔昼夜旋转放光，连外海岬角的商船都能清晰看见。",
		},
	]

	# 6 lively strolling villagers patrolling strictly along r = 21.5m Circular Ring Boulevard!
	var patrol_specs := [
		{"id": "ring_stroller_1", "char_key": "villager_f", "name": "晨风镇民 安娜", "a0":   0.0, "a1":  90.0, "line": "沿着 360 度内环石板大道散步一圈，酒馆、面包坊、铁匠铺和行会都能一眼望见呢！"},
		{"id": "ring_stroller_2", "char_key": "patron_a",   "name": "旅人 莱斯",     "a0":  60.0, "a1": 150.0, "line": "南边顺着两条宽阔阶梯走下去就是翡翠港湾，听着海浪声散步真惬意。"},
		{"id": "ring_stroller_3", "char_key": "villager_f", "name": "花农 莉莉",     "a0": 120.0, "a1": 210.0, "line": "西外环钟亭果园的苹果快熟啦，艾伦家门前的青草花圃开得可热闹了！"},
		{"id": "ring_stroller_4", "char_key": "patron_b",   "name": "商队随从 马可", "a0": 180.0, "a1": 270.0, "line": "圆形城墙把整座晨风镇护得严严实实，北门双塔城楼的气势真雄伟。"},
		{"id": "ring_stroller_5", "char_key": "bard",       "name": "街头乐师 菲利", "a0": 240.0, "a1": 330.0, "line": "中央风铃喷泉的水花声和西外环钟亭的铜钟声，正是最美的晨风小调。"},
		{"id": "ring_stroller_6", "char_key": "patron_a",   "name": "见习剑士 托比", "a0": 300.0, "a1": 390.0, "line": "早上先到东外环演武圆场练剑，下午再去行会和老酒馆找伙伴聚聚！"},
	]
	for ps in patrol_specs:
		var pd := ps as Dictionary
		var a0 := float(pd["a0"])
		var a1 := float(pd["a1"])
		var wps: Array[Vector3] = []
		# Outbound arc + return arc strictly along r = 21.5m (15-deg steps stay inside [21.3, 21.5]m)
		var steps := 6
		for si in range(steps + 1):
			wps.append(_polar_v3(21.5, lerpf(a0, a1, float(si) / float(steps)), MAIN_Y))
		for si in range(steps - 1, 0, -1):
			wps.append(_polar_v3(21.5, lerpf(a0, a1, float(si) / float(steps)), MAIN_Y))
		var start_p := wps[0]
		_npc_anchors.append({
			"id": str(pd["id"]),
			"char_key": str(pd["char_key"]),
			"name": str(pd["name"]),
			"name_zh": str(pd["name"]),
			"role": "环城行人",
			"service": "",
			"kind": "patrol",
			"tier": "0m",
			"pos": start_p,
			"yaw_deg": -a0,
			"patrol": wps,
			"speed": 1.45,
			"line": str(pd["line"]),
		})

	_interact_anchors = [
		{
			"id": "central_fountain_plaque", "kind": "tavern", "name": "中央风铃喷泉铭碑",
			"label": "[E] 瞻仰中央风铃喷泉铭文",
			"pos": Vector3(0.0, MAIN_Y, 3.2), "radius": 2.6,
			"line": "青铜风铃泉立于晨风圆形王都圆心，三层碧水喷泉昼夜鸣响，四通八达的石板辐射大道由此通向十座坊舍与南北山海。",
		},
		{
			"id": "north_gate_plaque", "kind": "chapel_lore", "name": "北石门守望碑",
			"label": "[E] 查看北城门守望碑文",
			"pos": Vector3(3.4, NORTH_Y, -58.2), "radius": 2.6,
			"line": "双圆石塔夹峙六米四宽门洞，俯瞰北半月高台晨风圣堂与镇长官邸，守护晨风镇北疆商路。",
		},
		{
			"id": "windmill_terrace_plaque", "kind": "summit_lore", "name": "东北巨风车风向标",
			"label": "[E] 查看东北高台巨风车日志",
			"pos": Vector3(37.5, NORTH_Y, -42.5), "radius": 2.8,
			"line": "二十三米高巨型风车立于东北高台堡垒之上，十二米白帆迎着海风旋转，扇叶下缘距地面五米六以上。",
		},
		{
			"id": "harbor_lighthouse_plaque", "kind": "summit_lore", "name": "西南灯塔航标日志",
			"label": "[E] 查阅西南海湾灯塔日志",
			"pos": Vector3(-24.2, HARBOR_Y, 42.8), "radius": 2.8,
			"line": "灯塔旋转琥珀聚光灯每夜照亮南半月翡翠港湾与双木栈桥，指引远洋帆船安全靠泊。",
		},
		{
			"id": "east_arena_plaque", "kind": "guild_lore", "name": "东外环演武场告示",
			"label": "[E] 查看东外环演武圆场赛程",
			"pos": Vector3(43.5, MAIN_Y, 13.5), "radius": 2.8,
			"line": "晨风镇护卫队每日清晨于此开展木剑切磋，旁边鲜花露天集市全天供应麦茶与鲜果补给。",
		},
		{
			"id": "west_pavilion_plaque", "kind": "chapel_lore", "name": "西外环八角钟亭碑",
			"label": "[E] 敲响西外环八角钟亭铜钟",
			"pos": Vector3(-46.5, MAIN_Y, -14.5), "radius": 2.8,
			"line": "八角木石钟亭内悬青铜报时钟，随西园苹果与橡树林间吹来的微风轻轻摆动鸣响。",
		},
	]
