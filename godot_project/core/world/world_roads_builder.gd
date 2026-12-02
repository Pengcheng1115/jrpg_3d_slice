extends Node3D
class_name WorldRoadsBuilder

## Round 39 World-Class Expansion Roads, Gateways & Outer Zone Art Enrichment.
## Constructs all 5 strictly disjoint (0 ZF2, full colliders) Group B modules:
##   1. North Mainland Royal Highway Widening (z = -92.45..-153.46, |x| in [4.65, 8.20]
##      + NW/NE outer triangle fillers + East Brook Spring Basin; cleans obsolete R34
##      coastal seawalls/fences along z = -153.8).
##   2. North World Triumphal Gate & Far-World Highway (z = -456.08..-528.0, x = -26..+26,
##      Y = +26.0m; opens R37 Cloudcliff Altar north balustrade & splits north cliff).
##   3. East Royal Trade Road (x = +91.54..+242.0, z = -38..+38, Y = +9.0m, 12m cobble
##      road, orchards, pavilion, merchant camp, East World Gatehouse, perimeter rails).
##   4. West Emerald Forest Avenue (x = -91.54..-242.0, z = -38..+38, Y = +9.0m, 12m cobble
##      avenue, pine/oak groves, lumber camp, milestones, West World Archway, rails).
##   5. Outer Zone Art Enrichment across North Outskirts, Emerald Highlands & South Bay
##      (28 grounded 3D vignettes + South Bay Fishmonger Stall & NPC at (-46.5, 3.60, 212.5)).


const MID_Y: float = 9.0
const SKIRT_BOT_Y: float = -4.15
const HIGHLAND_GATE_Y: float = 26.0

const LAYER_WALKABLE: int = 1
const LAYER_SOLID: int = 2
const LAYER_GUARDRAIL: int = 32

var _root: Node3D = null
var _roads_root: Node3D = null
var _mats: Materials = null
var _contract: Dictionary = {}
var _r29_foliage_sh: Shader = null
var _foliage_mat_cache: Dictionary = {}
var _r41_terrain_sh: Shader = null
var _r41_terrain_mats: Dictionary = {}

var _anim_t: float = 0.0
var _all_lights: Array[Light3D] = []
var _flicker_lights: Array[Dictionary] = []
var _flame_plumes: Array[Dictionary] = []
var _fire_glow_tex: Texture2D = null
var _windbell_pivots: Array[Dictionary] = []
var _distant_detail_nodes: Array[Node3D] = []
var _distant_detail_visible: bool = true

var _mod1_group: Node3D = null
var _mod2_group: Node3D = null
var _mod3_group: Node3D = null
var _mod4_group: Node3D = null
var _mod5_group: Node3D = null
var _mod5_outskirts_group: Node3D = null
var _mod5_highlands_group: Node3D = null
var _mod5_southbay_group: Node3D = null

var _npc_anchors: Array[Dictionary] = []
var _shop_anchors: Array[Dictionary] = []
var _interact_anchors: Array[Dictionary] = []
var _audit_items: Array[Dictionary] = []
var _world_gate_markers: Array[Dictionary] = []

var _vignette_count: int = 0
var _tree_count: int = 0
var _cleaned_r34_count: int = 0
var _opened_r37_count: int = 0


func setup(root: Node3D, mats: Materials, contract: Dictionary) -> void:
	_root = root
	_mats = mats
	_contract = contract
	_clear_state()


func build_all() -> void:
	if _root == null or _mats == null:
		return
	_clear_state()
	_r41_terrain_mats.clear()

	_roads_root = Node3D.new()
	_roads_root.name = "WorldRoads"
	_root.add_child(_roads_root)
	_r29_foliage_sh = ResourceLoader.load("res://shaders/round29_circular_city/r29_foliage_3d.gdshader") as Shader
	_r41_terrain_sh = ResourceLoader.load("res://shaders/round41/r41_wilderness_terrain_blend.gdshader") as Shader

	_clean_r34_obsolete_north_coast()
	_open_r37_north_altar_exit()

	_build_module1_north_highway_widening()
	_build_module2_north_world_gate()
	_build_module3_east_royal_trade_road()
	_build_module4_west_forest_avenue()
	_build_module5_outer_zone_enrichment()
	_register_world_anchors()


func _clear_state() -> void:
	if _roads_root != null and is_instance_valid(_roads_root):
		_roads_root.queue_free()
	_roads_root = null
	_anim_t = 0.0
	_all_lights.clear()
	_flicker_lights.clear()
	_flame_plumes.clear()
	_windbell_pivots.clear()
	_distant_detail_nodes.clear()
	_foliage_mat_cache.clear()
	_distant_detail_visible = true
	_mod1_group = null
	_mod2_group = null
	_mod3_group = null
	_mod4_group = null
	_mod5_group = null
	_mod5_outskirts_group = null
	_mod5_highlands_group = null
	_mod5_southbay_group = null
	_npc_anchors.clear()
	_shop_anchors.clear()
	_interact_anchors.clear()
	_audit_items.clear()
	_world_gate_markers.clear()
	_vignette_count = 0
	_tree_count = 0
	_cleaned_r34_count = 0
	_opened_r37_count = 0


func step_animations(dt: float, elapsed: float = 0.0) -> void:
	var step_dt: float = clampf(dt, 0.0, 0.1)
	_anim_t = elapsed if elapsed > 0.0 else (_anim_t + step_dt)

	for fl: Dictionary in _flicker_lights:
		var raw_ol: Variant = fl.get("light", null)
		if raw_ol != null and is_instance_valid(raw_ol):
			var ol: OmniLight3D = raw_ol as OmniLight3D
			if ol.is_inside_tree() and not ol.is_visible_in_tree():
				continue
			var base_e: float = float(fl.get("base_energy", 1.4))
			var amp: float = float(fl.get("amp", 0.08))
			var ph: float = float(fl.get("phase", 0.0))
			ol.light_energy = base_e * ((1.0 - amp) + amp * sin(_anim_t * 4.8 + ph))

	for fp: Dictionary in _flame_plumes:
		var raw_mi: Variant = fp.get("node", null)
		if raw_mi != null and is_instance_valid(raw_mi):
			var mi: MeshInstance3D = raw_mi as MeshInstance3D
			if mi.is_inside_tree() and not mi.is_visible_in_tree():
				continue
			var ph: float = float(fp.get("phase", 0.0))
			var sxz: float = 0.90 + 0.16 * sin(_anim_t * 7.2 + ph)
			var sy: float = 0.92 + 0.24 * cos(_anim_t * 9.4 + ph * 1.3)
			mi.scale = Vector3(sxz, sy, sxz)

	for wp: Dictionary in _windbell_pivots:
		var raw_piv: Variant = wp.get("node", null)
		if raw_piv != null and is_instance_valid(raw_piv):
			var piv: Node3D = raw_piv as Node3D
			if piv.is_inside_tree() and not piv.is_visible_in_tree():
				continue
			var ph: float = float(wp.get("phase", 0.0))
			piv.rotation_degrees.z = sin(_anim_t * 1.9 + ph) * 3.8
			piv.rotation_degrees.x = cos(_anim_t * 1.4 + ph * 0.7) * 2.2


func _xz_box_dist_sq(p: Vector3, xmin: float, xmax: float, zmin: float, zmax: float) -> float:
	var dx: float = 0.0
	if p.x < xmin:
		dx = xmin - p.x
	elif p.x > xmax:
		dx = p.x - xmax
	var dz: float = 0.0
	if p.z < zmin:
		dz = zmin - p.z
	elif p.z > zmax:
		dz = p.z - zmax
	return dx * dx + dz * dz


func update_distance_culling(player_pos: Vector3) -> void:
	const MOD_CUT_SQ: float = 160.0 * 160.0
	if _mod1_group != null and is_instance_valid(_mod1_group):
		var v1: bool = _xz_box_dist_sq(player_pos, -88.0, 88.0, -156.5, -92.0) <= MOD_CUT_SQ
		if _mod1_group.visible != v1:
			_mod1_group.visible = v1
	if _mod2_group != null and is_instance_valid(_mod2_group):
		var v2: bool = _xz_box_dist_sq(player_pos, -26.0, 26.0, -640.0, -456.0) <= MOD_CUT_SQ
		if _mod2_group.visible != v2:
			_mod2_group.visible = v2
	if _mod3_group != null and is_instance_valid(_mod3_group):
		var v3: bool = _xz_box_dist_sq(player_pos, 91.5, 355.0, -38.0, 38.0) <= MOD_CUT_SQ
		if _mod3_group.visible != v3:
			_mod3_group.visible = v3
	if _mod4_group != null and is_instance_valid(_mod4_group):
		var v4: bool = _xz_box_dist_sq(player_pos, -355.0, -91.5, -38.0, 38.0) <= MOD_CUT_SQ
		if _mod4_group.visible != v4:
			_mod4_group.visible = v4
	if _mod5_outskirts_group != null and is_instance_valid(_mod5_outskirts_group):
		var v5o: bool = _xz_box_dist_sq(player_pos, -88.0, 88.0, -290.0, -150.0) <= MOD_CUT_SQ
		if _mod5_outskirts_group.visible != v5o:
			_mod5_outskirts_group.visible = v5o
	if _mod5_highlands_group != null and is_instance_valid(_mod5_highlands_group):
		var v5h: bool = _xz_box_dist_sq(player_pos, -92.0, 92.0, -460.0, -290.0) <= MOD_CUT_SQ
		if _mod5_highlands_group.visible != v5h:
			_mod5_highlands_group.visible = v5h
	if _mod5_southbay_group != null and is_instance_valid(_mod5_southbay_group):
		var v5s: bool = _xz_box_dist_sq(player_pos, -85.0, 85.0, 165.0, 260.0) <= MOD_CUT_SQ
		if _mod5_southbay_group.visible != v5s:
			_mod5_southbay_group.visible = v5s

	const DETAIL_CUT_SQ: float = 175.0 * 175.0
	for dn: Node3D in _distant_detail_nodes:
		if dn == null or not is_instance_valid(dn):
			continue
		var dist_sq: float = dn.position.distance_squared_to(player_pos)
		var show_node: bool = dist_sq <= DETAIL_CUT_SQ
		if dn.visible != show_node:
			dn.visible = show_node


func sample_ground_y(x: float, z: float) -> float:
	# Module 1: North Promenade flanking NorthSeaGrandBridge (sparing bridge arch |x| <= 4.64)
	if absf(x) >= 4.65 and absf(x) <= 8.20 and z >= -153.46 and z <= -92.45:
		return MID_Y + 0.025 if absf(x) <= 6.38 else MID_Y
	if z >= -156.50 and z <= -153.92 and absf(x) >= 4.34 and absf(x) <= 6.38:
		return MID_Y + 0.048
	# NW / NE Outer Corner Fillers outside r = 160.0m up to z = -153.32
	if absf(x) >= 45.45 and absf(x) <= 88.00 and z >= -153.32 and z <= -133.50:
		var r_pt: float = sqrt(x * x + z * z)
		if r_pt >= 160.02:
			return MID_Y

	# Module 2: North World Triumphal Gate & Far-World Highway (extended visually out to z = -640)
	if absf(x) <= 26.00 and z >= -640.00 and z <= -456.08:
		if absf(x) <= 7.00 or (z >= -505.00 and z <= -487.00 and absf(x) <= 13.00):
			return HIGHLAND_GATE_Y + 0.025
		return HIGHLAND_GATE_Y

	# Module 3: East Royal Trade Road (extended visually out to x = +355)
	if x >= 91.54 and x <= 355.00:
		if absf(z) <= 6.00:
			return MID_Y + 0.025
		if x >= 91.80 and absf(z) <= 38.00:
			if x >= 224.00 and x <= 238.00 and absf(z) <= 9.80:
				return MID_Y + 0.025
			return MID_Y

	# Module 4: West Emerald Forest Avenue (extended visually out to x = -355)
	if x <= -91.54 and x >= -355.00:
		if absf(z) <= 6.00:
			return MID_Y + 0.025
		if x <= -91.80 and absf(z) <= 38.00:
			if x <= -224.00 and x >= -238.00 and absf(z) <= 9.80:
				return MID_Y + 0.025
			return MID_Y

	return NAN


func get_npc_anchors() -> Array[Dictionary]:
	return _npc_anchors.duplicate(true)


func get_shop_anchors() -> Array[Dictionary]:
	return _shop_anchors.duplicate(true)


func get_interact_anchors() -> Array[Dictionary]:
	return _interact_anchors.duplicate(true)


func get_audit_items() -> Array[Dictionary]:
	return _audit_items.duplicate(true)


func get_world_gate_markers() -> Array[Dictionary]:
	return _world_gate_markers.duplicate(true)


func get_all_lights() -> Array[Light3D]:
	return _all_lights.duplicate()


func get_roads_stats() -> Dictionary:
	return {
		"modules": 5,
		"vignettes": _vignette_count,
		"trees": _tree_count,
		"npcs": _npc_anchors.size(),
		"shops": _shop_anchors.size(),
		"interacts": _interact_anchors.size(),
		"world_gates": _world_gate_markers.size(),
		"lights": _all_lights.size(),
		"cleaned_r34_north_coast": _cleaned_r34_count,
		"opened_r37_north_altar": _opened_r37_count,
		"has_contract": not _contract.is_empty(),
	}


# ---------------------------------------------------------------------------
# Internal R34 / R37 Boundary Cleanup
# ---------------------------------------------------------------------------
func _find_outskirts_node() -> Node:
	if _root == null:
		return null
	var hit: Node = _root.get_node_or_null("R34NorthOutskirts")
	if hit != null:
		return hit
	if _root.get_parent() != null:
		hit = _root.get_parent().get_node_or_null("R34NorthOutskirts")
	return hit


func _disable_and_free(node: Node) -> void:
	if node == null:
		return
	var st: Array[Node] = [node]
	while not st.is_empty():
		var cur: Node = st.pop_back() as Node
		if _mats != null:
			_mats.mark_no_batch(cur)
		if cur is Node3D:
			(cur as Node3D).visible = false
		if cur is CollisionObject3D:
			var co: CollisionObject3D = cur as CollisionObject3D
			co.collision_layer = 0
			co.collision_mask = 0
		if cur is CollisionShape3D:
			(cur as CollisionShape3D).disabled = true
		for ch: Node in cur.get_children():
			st.append(ch)


func _clean_r34_obsolete_north_coast() -> void:
	var out_node: Node = _find_outskirts_node()
	if out_node == null:
		return
	var target_prefixes: Array[String] = [
		"CoastFence_",
		"BridgeNorthWing",
		"Outskirts_CoastalMainlandCliff",
		"Outskirts_CoastalCliffLedge",
		"CoastSeaBoulder",
	]
	var to_remove: Array[Node] = []
	var st: Array[Node] = [out_node]
	while not st.is_empty():
		var cur: Node = st.pop_back() as Node
		var nm: String = String(cur.name)
		var matched: bool = false
		for pfx: String in target_prefixes:
			if nm.begins_with(pfx):
				matched = true
				break
		if matched:
			to_remove.append(cur)
			continue
		for ch: Node in cur.get_children():
			st.append(ch)

	for rm: Node in to_remove:
		_disable_and_free(rm)
		if rm.get_parent() != null:
			rm.get_parent().remove_child(rm)
		rm.queue_free()
		_cleaned_r34_count += 1


func _open_r37_north_altar_exit() -> void:
	var out_node: Node = _find_outskirts_node()
	if out_node == null:
		return
	var perim_grp: Node = out_node.get_node_or_null("R37_PerimetersAndTrees")
	if perim_grp != null and perim_grp is Node3D:
		var rm_list: Array[Node] = []
		for ch: Node in perim_grp.get_children():
			var nm: String = String(ch.name)
			if nm.begins_with("R37_AltarNorthBalustrade_"):
				rm_list.append(ch)
			elif (nm.begins_with("R37_NorthBaluster_") or nm.begins_with("R37_NorthVistaSentinel")) and ch is Node3D:
				if absf((ch as Node3D).position.x) < 7.85:
					rm_list.append(ch)
		for rm: Node in rm_list:
			_disable_and_free(rm)
			perim_grp.remove_child(rm)
			rm.queue_free()
			_opened_r37_count += 1

		# Rebuild West & East split balustrade wings strictly outside |x| >= 8.24m (0 ZF2 with newels)
		var p3d: Node3D = perim_grp as Node3D
		for wing_spec: Variant in [
			["W", -36.75, -8.24],
			["E",   8.24, 36.75],
		]:
			var wa: Array = wing_spec as Array
			var wtag: String = str(wa[0])
			var x0: float = float(wa[1])
			var x1: float = float(wa[2])
			var wlen: float = x1 - x0
			var wcx: float = (x0 + x1) * 0.5
			_mats.add_solid_prop_box(
				p3d, "R39_SplitAltarNorthSill_%s" % wtag, Vector3(wcx, HIGHLAND_GATE_Y + 0.12, -455.20),
				Vector3(wlen, 0.24, 0.46), Vector3.ZERO, "r36_ruins_carved_stone", 3.2,
				Color(0.89, 0.87, 0.82), LAYER_SOLID | LAYER_GUARDRAIL, true
			)
			_mats.add_solid_prop_box(
				p3d, "R39_SplitAltarNorthHandrail_%s" % wtag, Vector3(wcx, HIGHLAND_GATE_Y + 0.94, -455.20),
				Vector3(wlen, 0.14, 0.38), Vector3.ZERO, "r36_ruins_carved_stone", 3.2,
				Color(0.92, 0.90, 0.85), LAYER_SOLID | LAYER_GUARDRAIL, true
			)
			var post_x: float = -7.85 if wtag == "W" else 7.85
			_mats.add_solid_prop_box(
				p3d, "R39_SplitAltarNewel_%s" % wtag, Vector3(post_x, HIGHLAND_GATE_Y + 0.72, -455.20),
				Vector3(0.66, 1.44, 0.66), Vector3.ZERO, "r36_ruins_carved_stone", 2.0,
				Color(0.90, 0.88, 0.83), LAYER_SOLID | LAYER_GUARDRAIL, true
			)
			_mats.add_world_collider_box(
				p3d, "R39_SplitAltarNorth_Guard32_%s" % wtag, Vector3(wcx, HIGHLAND_GATE_Y + 1.60, -455.20),
				Vector3(wlen + 0.90, 3.20, 0.56), 0.0, LAYER_GUARDRAIL, true
			)

	var terr_grp: Node = out_node.get_node_or_null("R37_HighlandsTerrain")
	if terr_grp != null and terr_grp is Node3D:
		var north_cliff: Node = terr_grp.get_node_or_null("R37_PerimeterCliff_North")
		if north_cliff != null:
			_disable_and_free(north_cliff)
			terr_grp.remove_child(north_cliff)
			north_cliff.queue_free()
			_opened_r37_count += 1
		var t3d: Node3D = terr_grp as Node3D
		for cwing: Variant in [
			["W", -92.00, -26.04],
			["E",  26.04,  92.00],
		]:
			var ca: Array = cwing as Array
			_add_box_slab(
				t3d, "R39_SplitPerimeterCliffNorth_%s" % str(ca[0]),
				float(ca[1]), float(ca[2]), -462.00, -456.04, SKIRT_BOT_Y, HIGHLAND_GATE_Y - 0.04,
				"r36_outskirts_cliff_rock", 5.0, Color(0.84, 0.86, 0.84), LAYER_SOLID
			)


# ---------------------------------------------------------------------------
# Module 1: North Mainland Royal Highway Widening (z = -92.45..-153.46)
# ---------------------------------------------------------------------------
func _build_module1_north_highway_widening() -> void:
	var g: Node3D = _make_group("Module1_NorthHighwayWidening")
	_mod1_group = g

	# Flanking cobble promenades strictly outside NorthSeaGrandBridge (|x| >= 4.65m) & north of gate plinths
	for sgn: float in [-1.0, 1.0]:
		var tag: String = "W" if sgn < 0.0 else "E"
		var px0: float = minf(sgn * 4.65, sgn * 6.38)
		var px1: float = maxf(sgn * 4.65, sgn * 6.38)
		_add_box_slab(
			g, "NorthPromenade_Cobble_%s_Deck" % tag,
			px0, px1, -153.46, -92.45, 8.50, MID_Y + 0.025,
			"cobble_street", 3.6, Color(1.01, 0.99, 0.95), LAYER_WALKABLE
		)
		var ex0: float = minf(sgn * 6.42, sgn * 8.20)
		var ex1: float = maxf(sgn * 6.42, sgn * 8.20)
		_add_grass_cliff_box(
			g, "NorthPromenade_Embankment_%s" % tag,
			ex0, ex1, -153.46, -92.45, SKIRT_BOT_Y, MID_Y, Color(0.97, 1.02, 0.93)
		)
		# Crisp stone curb along |x| = 6.58 (0.07m clear of cobble edge 6.38, resting 0.03m atop 9.00 embankment)
		_add_box_slab(
			g, "NorthPromenade_Curb_%s" % tag,
			sgn * 6.58 - 0.13, sgn * 6.58 + 0.13, -153.20, -93.00, MID_Y + 0.03, MID_Y + 0.16,
			"curb_stone", 2.8, Color(0.97, 0.95, 0.90), LAYER_SOLID
		)
		# Bridgehead cobble flare strips sitting cleanly outside bridge deck (|x| >= 4.34) & south of -153.92 (0 ZF2)
		var bx0: float = minf(sgn * 4.34, sgn * 6.38)
		var bx1: float = maxf(sgn * 4.34, sgn * 6.38)
		_add_box_slab(
			g, "NorthBridgehead_Flare_%s_Deck" % tag,
			bx0, bx1, -156.50, -153.92, MID_Y + 0.018, MID_Y + 0.048,
			"cobble_street", 3.6, Color(1.01, 0.99, 0.95), LAYER_WALKABLE
		)

	for bz: float in [-108.0, -138.0]:
		for sgn_b: float in [-1.0, 1.0]:
			var bz_off: float = bz + (2.6 if sgn_b > 0.0 else -2.2)
			_add_wayside_bench(
				g, "NorthPromBench_%s_%.0f" % ["W" if sgn_b < 0.0 else "E", absf(bz)],
				Vector3(sgn_b * 7.55, MID_Y, bz_off), -90.0 if sgn_b > 0.0 else 90.0
			)

	# 2 High Royal Banner Arches spanning cleanly above NorthSeaGrandBridge (arch at z=-152.6 proportioned to fit cam04 sky)
	_add_high_road_banner_arch_z(g, "NorthPromBannerArch_118", Vector3(0.0, MID_Y, -118.0), 7.20, 6.20, "crimson_gold")
	_add_high_road_banner_arch_z(g, "NorthPromBannerArch_152", Vector3(0.0, MID_Y, -152.6), 7.45, 4.45, "crimson_gold")

	# Asymmetric Supply Carts & cargo barrels flanking outer embankment edges
	_add_merchant_cart(g, "NorthPromCart_W", Vector3(-9.8, MID_Y, -136.5), 14.0)
	_add_merchant_cart(g, "NorthPromCart_E", Vector3(10.4, MID_Y, -110.5), -158.0)
	_vignette_count += 2

	# Asymmetric Cypress & Oak clusters along outer N_Flank embankments
	for tz: float in [-102.0, -116.0, -130.0, -144.0]:
		_spawn_roadside_tree(g, "cypress", Vector3(-11.4 - fmod(absf(tz), 3.0) * 0.6, MID_Y, tz - 1.5), 1.08 if int(absf(tz)) % 4 == 0 else 0.96, 15.0 + tz * 0.2)
		_spawn_roadside_tree(g, "oak", Vector3(12.2 + fmod(absf(tz), 4.0) * 0.5, MID_Y, tz + 3.2), 1.04, -25.0 + tz * 0.3)

	# Seal NorthPromenade South bridgehead moat drops & East/West NorthGate->CurtainWall chasm pockets with 3.2m guardrails
	for sgn_pm: float in [-1.0, 1.0]:
		var pm_tag: String = "W" if sgn_pm < 0.0 else "E"
		var px_in: float = minf(sgn_pm * 4.45, sgn_pm * 8.20)
		var px_out: float = maxf(sgn_pm * 4.45, sgn_pm * 8.20)
		_add_split_rail_guard_line(g, "NorthPromSouthGuard_%s" % pm_tag, Vector3(px_in, MID_Y, -92.65), Vector3(px_out, MID_Y, -92.65))
		_add_split_rail_guard_line(g, "NorthPromCheekGuard_%s" % pm_tag, Vector3(sgn_pm * 4.55, MID_Y, -92.65), Vector3(sgn_pm * 4.55, MID_Y, -91.35))
		_add_split_rail_guard_line(g, "NorthPromEmbankRim_%s" % pm_tag, Vector3(sgn_pm * 8.15, MID_Y, -97.65), Vector3(sgn_pm * 8.15, MID_Y, -92.65))
		_add_split_rail_guard_line(g, "NorthMainlandCornerDiag_%s" % pm_tag, Vector3(sgn_pm * 8.15, MID_Y, -97.65), Vector3(sgn_pm * 13.35, MID_Y, -91.00))
		var tw_a := Vector2(sgn_pm * 8.20, -89.80)
		var tw_b := Vector2(sgn_pm * 10.65, -90.45)
		var tw_mid := (tw_a + tw_b) * 0.5
		var tw_d := tw_b - tw_a
		_mats.add_world_collider_box(
			g, "NorthGateTowerCurtainSeal_%s" % pm_tag,
			Vector3(tw_mid.x, MID_Y + 1.60, tw_mid.y),
			Vector3(tw_d.length() + 0.45, 3.20, 0.52),
			rad_to_deg(atan2(-tw_d.y, tw_d.x)), LAYER_GUARDRAIL, true
		)
		_mats.add_world_collider_box(
			g, "NorthPromOuterCheekSeal_%s" % pm_tag,
			Vector3(sgn_pm * 8.20, MID_Y + 1.60, -91.225),
			Vector3(0.52, 3.20, 3.10),
			0.0, LAYER_GUARDRAIL, true
		)

	# NW & NE Outer Corner Triangle Fillers + cam04 flush turf bridge & sunlit grass-tuft/shrub feathering
	_add_circle_to_z_north_filler(g, "NorthCornerFill_NW", -88.00, -45.45, 160.04, -153.32, 10, MID_Y, SKIRT_BOT_Y, "grass_terrace_wheat", Color(0.97, 1.01, 0.93))
	_add_circle_to_z_north_filler(g, "NorthCornerFill_NE",  45.45,  88.00, 160.04, -153.32, 10, MID_Y, SKIRT_BOT_Y, "grass_terrace_wheat", Color(0.97, 1.01, 0.93))
	for sgn_st: float in [-1.0, 1.0]:
		var st_tag: String = "W" if sgn_st < 0.0 else "E"
		var sx0_z: float = minf(sgn_st * 6.48, sgn_st * 45.40)
		var sx1_z: float = maxf(sgn_st * 6.48, sgn_st * 45.40)
		var turf_z: MeshInstance3D = _add_box_slab(
			g, "NorthSeamTurf_Z_%s" % st_tag, sx0_z, sx1_z, -153.62, -153.32,
			MID_Y - 0.16, MID_Y - 0.008, "grass_terrace_wheat", 4.8, Color(0.97, 1.02, 0.93), LAYER_WALKABLE
		)
		if turf_z != null:
			turf_z.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_mats.mark_no_batch(turf_z)
			turf_z.material_override = _get_r41_terrain_mat(Vector4(0.0, -90.0, 0.0, -160.0), 5.6, 1.0)
		var sx0_x: float = minf(sgn_st * 8.10, sgn_st * 8.38)
		var sx1_x: float = maxf(sgn_st * 8.10, sgn_st * 8.38)
		var turf_x: MeshInstance3D = _add_box_slab(
			g, "NorthSeamTurf_X_%s" % st_tag, sx0_x, sx1_x, -153.46, -92.45,
			MID_Y - 0.16, MID_Y - 0.008, "grass_terrace_wheat", 4.8, Color(0.97, 1.02, 0.93), LAYER_WALKABLE
		)
		if turf_x != null:
			turf_x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_mats.mark_no_batch(turf_x)
			turf_x.material_override = _get_r41_terrain_mat(Vector4(0.0, -90.0, 0.0, -160.0), 5.6, 1.0)
	_scatter_wilderness_dressings(g, "NorthProm_SeamDressMMI", [
		[-40.0, -7.2, -155.6, -151.4],
		[  7.2, 40.0, -155.6, -151.4],
		[-10.2, -7.2, -152.2, -114.0],
		[  7.2, 10.2, -152.2, -114.0],
	], MID_Y, 41042, 42, 92, 260)
	# Seal NorthPromenade <-> Bridge Deck chasm (|x| = 3.96..4.68, z = -153.80..-91.46) with 0 ZF2 walkable stone + 3.2m inner guardrail
	for sgn_gap: float in [-1.0, 1.0]:
		var gtag: String = "W" if sgn_gap < 0.0 else "E"
		var gx0: float = minf(sgn_gap * 4.24, sgn_gap * 4.64)
		var gx1: float = maxf(sgn_gap * 4.24, sgn_gap * 4.64)
		_add_box_slab(
			g, "NorthPromBridgeGapFill_%s" % gtag,
			gx0, gx1, -153.46, -91.52, 8.40, MID_Y - 0.005,
			"curb_stone", 2.6, Color(0.94, 0.92, 0.88), LAYER_WALKABLE | LAYER_SOLID
		)
		var wsb := StaticBody3D.new()
		wsb.name = "NorthPromBridgeGapWalkCol_%s" % gtag
		wsb.collision_layer = LAYER_WALKABLE
		wsb.collision_mask = 0
		wsb.position = Vector3(sgn_gap * 4.32, (8.20 + MID_Y + 0.005) * 0.5, -122.63)
		var wcs := CollisionShape3D.new()
		var wbx := BoxShape3D.new()
		wbx.size = Vector3(0.76, MID_Y + 0.005 - 8.20, 62.36)
		wcs.shape = wbx
		wsb.add_child(wcs)
		g.add_child(wsb)
		_mats._register_collider_for_batch(wsb, true)

		var gsb := StaticBody3D.new()
		gsb.name = "NorthPromBridgeSideGuard_%s" % gtag
		gsb.collision_layer = LAYER_GUARDRAIL
		gsb.collision_mask = 0
		gsb.position = Vector3(sgn_gap * 4.52, MID_Y + 1.60, -123.12)
		var gcs := CollisionShape3D.new()
		var gbx := BoxShape3D.new()
		gbx.size = Vector3(0.28, 3.20, 61.00)
		gcs.shape = gbx
		gsb.add_child(gcs)
		g.add_child(gsb)
		_mats._register_collider_for_batch(gsb, true)

	# Seal 21.4m outer corner gap between Outskirts x=+-87.2 (z=-154) & MainlandRimGuard_WNW/ENE (+-88.6, z=-132.2)
	_add_split_rail_guard_line(g, "NorthCornerFill_GuardW", Vector3(-87.2, MID_Y, -154.2), Vector3(-88.6, MID_Y, -132.0))
	_add_split_rail_guard_line(g, "NorthCornerFill_GuardE", Vector3( 87.2, MID_Y, -154.2), Vector3( 88.6, MID_Y, -132.0))

	# Graceful East Brook Mainland Stone Spring Headwall at x in [47.74, 52.26], z in [-153.18, -152.32] (0 ZF2)
	_add_box_slab(g, "EastBrook_SpringHeadwall", 47.74, 52.26, -153.18, -152.32, MID_Y + 0.02, MID_Y + 0.56, "water_stone_moss", 3.0, Color(0.84, 0.88, 0.86), LAYER_SOLID)
	_add_collided_boulder(g, "EastBrook_PoolRockW", Vector3(46.6, 8.95, -151.9), Vector3(1.10, 1.00, 1.10), 22.0, false, 9.1)
	_add_collided_boulder(g, "EastBrook_PoolRockE", Vector3(52.9, 8.95, -152.2), Vector3(1.10, 1.00, 1.10), -30.0, false, 9.1)


# ---------------------------------------------------------------------------
# Module 2: North World Triumphal Gate & Far-World Highway (z = -456.08..-640.0)
# ---------------------------------------------------------------------------
func _build_module2_north_world_gate() -> void:
	var g: Node3D = _make_group("Module2_NorthWorldGate")
	_mod2_group = g

	var road_tint: Color = Color(1.01, 0.99, 0.95)
	var meadow_tint: Color = Color(0.97, 1.02, 0.93)

	# 14m wide cobble highway (|x| <= 7.0) + Gatehouse side plazas (z = -505..-487) + grass terrace wings
	_add_road_cliff_box(g, "NorthWorld_Highway_Main", -7.00, 7.00, -528.00, -456.08, SKIRT_BOT_Y, HIGHLAND_GATE_Y + 0.025, "r36_outskirts_cobble_road", 3.8, road_tint)

	# Visual +110m open distant world highway continuation (z = -640.0..-528.04)
	_add_road_cliff_box(g, "NorthWorld_ExtHighway", -7.00, 7.00, -640.00, -528.04, SKIRT_BOT_Y, HIGHLAND_GATE_Y + 0.025, "r36_outskirts_cobble_road", 3.8, road_tint)

	for sgn: float in [-1.0, 1.0]:
		var tag: String = "W" if sgn < 0.0 else "E"
		var x_in: float = minf(sgn * 7.04, sgn * 26.00)
		var x_out: float = maxf(sgn * 7.04, sgn * 26.00)
		_add_grass_cliff_box(g, "NorthWorld_WingS_%s" % tag, x_in, x_out, -486.96, -456.08, SKIRT_BOT_Y, HIGHLAND_GATE_Y, meadow_tint)
		_add_grass_cliff_box(g, "NorthWorld_WingN_%s" % tag, x_in, x_out, -528.00, -505.04, SKIRT_BOT_Y, HIGHLAND_GATE_Y, meadow_tint)
		_add_grass_cliff_box(g, "NorthWorld_ExtWing_%s" % tag, x_in, x_out, -640.00, -528.04, SKIRT_BOT_Y, HIGHLAND_GATE_Y, meadow_tint)
		var px0: float = minf(sgn * 7.04, sgn * 13.00)
		var px1: float = maxf(sgn * 7.04, sgn * 13.00)
		_add_road_cliff_box(g, "NorthWorld_GatePlaza_%s" % tag, px0, px1, -505.00, -487.00, SKIRT_BOT_Y, HIGHLAND_GATE_Y + 0.025, "r36_ruins_flagstone_weathered", 3.8, Color(1.01, 0.99, 0.94))
		var wx0: float = minf(sgn * 13.04, sgn * 26.00)
		var wx1: float = maxf(sgn * 13.04, sgn * 26.00)
		_add_grass_cliff_box(g, "NorthWorld_GateWing_%s" % tag, wx0, wx1, -505.00, -487.00, SKIRT_BOT_Y, HIGHLAND_GATE_Y, meadow_tint)
		_add_box_slab(g, "NorthWorld_ExtCurb_%s" % tag, sgn * 7.20 - 0.12, sgn * 7.20 + 0.12, -638.00, -528.40, HIGHLAND_GATE_Y + 0.03, HIGHLAND_GATE_Y + 0.14, "curb_stone", 2.8, Color(0.95, 0.93, 0.88), LAYER_SOLID)

	# Monumental Twin-Tower Triumphal World Gate at z = -496.0m (12.4m clear passage)
	_build_world_triumphal_gate_node(g, "NorthWorld_TriumphalGate", Vector3(0.0, HIGHLAND_GATE_Y, -496.0), 0.0, 12.4, "crimson_gold")

	# Perimeter fences along x = +-25.4 & open frontier wings (|x| in [10.5, 25.4] -> road exit center wide open!)
	for sgn_f: float in [-1.0, 1.0]:
		var ftag: String = "W" if sgn_f < 0.0 else "E"
		_add_split_rail_guard_line(g, "NorthWorld_EdgeFence_%s" % ftag, Vector3(sgn_f * 25.4, HIGHLAND_GATE_Y, -454.8), Vector3(sgn_f * 25.4, HIGHLAND_GATE_Y, -523.5))
		_mats.add_world_collider_box(g, "NorthWorld_CornerGuard32_%s" % ftag, Vector3(sgn_f * 25.4, HIGHLAND_GATE_Y + 1.60, -455.85), Vector3(0.64, 3.20, 2.80), 0.0, LAYER_GUARDRAIL, true)
		_mats.add_world_collider_box(g, "NorthWorld_CornerPocketGuard_%s" % ftag, Vector3(sgn_f * 31.6, HIGHLAND_GATE_Y + 1.60, -455.65), Vector3(12.80, 3.20, 0.90), 0.0, LAYER_GUARDRAIL, true)
	var seam456_road: MeshInstance3D = _add_box_slab(
		g, "NorthWorld_Z456Seam_Road", -7.00, 7.00, -456.16, -455.94,
		HIGHLAND_GATE_Y - 0.36, HIGHLAND_GATE_Y - 0.014, "r36_outskirts_cobble_road", 3.8, road_tint, LAYER_WALKABLE
	)
	if seam456_road != null:
		seam456_road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for sgn_s4: float in [-1.0, 1.0]:
		var s4_tag: String = "W" if sgn_s4 < 0.0 else "E"
		var s4_mi: MeshInstance3D = _add_box_slab(
			g, "NorthWorld_Z456Seam_Meadow%s" % s4_tag,
			minf(sgn_s4 * 7.04, sgn_s4 * 25.40), maxf(sgn_s4 * 7.04, sgn_s4 * 25.40),
			-456.16, -455.94, HIGHLAND_GATE_Y - 0.36, HIGHLAND_GATE_Y - 0.015,
			"grass_terrace_wheat", 4.8, meadow_tint, LAYER_WALKABLE
		)
		if s4_mi != null:
			s4_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_mats.mark_no_batch(s4_mi)
			s4_mi.material_override = _get_r41_terrain_mat(Vector4(0.0, -456.0, 0.0, -640.0), 5.8, 1.0)
	_add_split_rail_guard_line(g, "NorthWorld_FarFrontierBarrier_W", Vector3(-25.4, HIGHLAND_GATE_Y, -523.5), Vector3(-10.5, HIGHLAND_GATE_Y, -523.5), true, false)
	_add_split_rail_guard_line(g, "NorthWorld_FarFrontierBarrier_E", Vector3(10.5, HIGHLAND_GATE_Y, -523.5), Vector3(25.4, HIGHLAND_GATE_Y, -523.5), false, true)
	# Invisible 2.2m world-exit collider keeping road sightline 100% open & unblocked visually
	_mats.add_world_collider_box(g, "NorthWorld_Exit_Guard22", Vector3(0.0, HIGHLAND_GATE_Y + 1.125, -523.5), Vector3(21.6, 2.20, 0.45), 0.0, LAYER_GUARDRAIL, true)

	# Waypost monolith, departing caravan wagon, approach vignettes, lamps & pines (z = -462..-515)
	_add_carved_waypost_monolith(g, "NorthWorld_WaypostMonolith", Vector3(8.6, HIGHLAND_GATE_Y, -468.0), -20.0)
	_add_merchant_cart(g, "NorthWorld_DepartingWagon", Vector3(4.1, HIGHLAND_GATE_Y + 0.025, -476.0), 178.0)
	_add_stone_brazier_stand(g, "NorthWorld_ApproachBrazier_SW", Vector3(-10.5, HIGHLAND_GATE_Y + 0.025, -488.2), 0.4)
	_add_stone_brazier_stand(g, "NorthWorld_ApproachBrazier_SE", Vector3( 10.5, HIGHLAND_GATE_Y + 0.025, -488.2), 1.4)
	_add_stone_brazier_stand(g, "NorthWorld_ApproachBrazier_NW", Vector3(-10.5, HIGHLAND_GATE_Y + 0.025, -503.8), 2.1)
	_add_stone_brazier_stand(g, "NorthWorld_ApproachBrazier_NE", Vector3( 10.5, HIGHLAND_GATE_Y + 0.025, -503.8), 2.9)
	_add_wayside_bench(g, "NorthWorld_ApproachBench_W", Vector3(-8.45, HIGHLAND_GATE_Y, -475.5), 90.0)
	_add_wayside_bench(g, "NorthWorld_ApproachBench_E", Vector3( 8.45, HIGHLAND_GATE_Y, -475.5), -90.0)
	_add_fruit_orchard_crates(g, "NorthWorld_SupplyCrates_SW", Vector3(-9.2, HIGHLAND_GATE_Y, -468.5))
	_add_flower_bed_planter(g, "NorthWorld_FlowerPlanter_NW", Vector3(-10.2, HIGHLAND_GATE_Y, -509.0), Color(1.06, 0.88, 0.72))
	_add_flower_bed_planter(g, "NorthWorld_FlowerPlanter_NE", Vector3( 10.2, HIGHLAND_GATE_Y, -509.0), Color(1.06, 0.88, 0.72))
	_add_hay_cart(g, "NorthWorld_CaravanHayCart_N", Vector3(11.0, HIGHLAND_GATE_Y, -514.5), 14.0)
	_add_wilderness_stone_cairn(g, "NorthWorld_Cairn_SW", Vector3(-7.5, HIGHLAND_GATE_Y, -472.0), 1.05, 18.0, true)
	_add_wilderness_stone_cairn(g, "NorthWorld_Cairn_SE", Vector3( 7.5, HIGHLAND_GATE_Y, -472.0), 1.02, -22.0, false)
	_add_wilderness_stone_cairn(g, "NorthWorld_Cairn_NW", Vector3(-7.5, HIGHLAND_GATE_Y, -512.0), 1.04, 34.0, false)
	_add_wilderness_stone_cairn(g, "NorthWorld_Cairn_NE", Vector3( 7.5, HIGHLAND_GATE_Y, -512.0), 1.06, -18.0, true)
	for ntp: Variant in [
		["pine", -16.5, -468.0, 1.08], ["cypress", -20.5, -482.0, 1.12],
		["pine",  16.5, -468.0, 1.10], ["cypress",  20.5, -482.0, 1.10],
		["oak",  -18.5, -496.0, 1.05], ["oak",      18.5, -496.0, 1.05],
		["pine", -17.5, -514.0, 1.12], ["pine",     17.5, -514.0, 1.08],
	]:
		var ta: Array = ntp as Array
		_spawn_roadside_tree(g, str(ta[0]), Vector3(float(ta[1]), HIGHLAND_GATE_Y, float(ta[2])), float(ta[3]), float(ta[1]) * 3.0)

	# Extended Distant North Highway Props (z = -530..-632)
	_add_high_road_banner_arch_z(g, "NorthWorld_ExtBannerArch_562", Vector3(0.0, HIGHLAND_GATE_Y, -562.0), 7.60, 6.20, "crimson_gold")
	_add_carved_waypost_monolith(g, "NorthWorld_ExtMilestone_558", Vector3(-8.6, HIGHLAND_GATE_Y, -558.0), 18.0)
	_add_carved_waypost_monolith(g, "NorthWorld_ExtMilestone_600", Vector3( 8.6, HIGHLAND_GATE_Y, -600.0), -18.0)
	_add_hay_cart(g, "NorthWorld_ExtHayCart_572", Vector3(-11.2, HIGHLAND_GATE_Y, -572.0), 165.0)
	for ez: float in [-548.0, -582.0, -616.0]:
		_add_wilderness_stone_cairn(g, "NorthWorld_ExtCairn_W_%.0f" % absf(ez), Vector3(-7.6, HIGHLAND_GATE_Y, ez), 0.98, ez * 0.4, false)
		_add_wilderness_stone_cairn(g, "NorthWorld_ExtCairn_E_%.0f" % absf(ez), Vector3( 7.6, HIGHLAND_GATE_Y, ez), 1.02, -ez * 0.4, int(absf(ez)) % 4 == 0)
	for nte: Variant in [
		["pine", -15.5, -542.0, 1.12], ["cypress",  16.0, -546.0, 1.10],
		["oak",  -20.0, -568.0, 1.08], ["pine",     19.5, -572.0, 1.14],
		["pine", -16.5, -594.0, 1.15], ["cypress",  16.5, -598.0, 1.12],
		["cypress", -21.0, -620.0, 1.14], ["pine",  20.5, -624.0, 1.16],
	]:
		var tea: Array = nte as Array
		_spawn_roadside_tree(g, str(tea[0]), Vector3(float(tea[1]), HIGHLAND_GATE_Y, float(tea[2])), float(tea[3]), float(tea[2]) * 0.4)
	_scatter_wilderness_dressings(g, "NorthWorld_WildDressMMI", [
		[-24.0, -9.2, -520.0, -464.0], [9.2, 24.0, -520.0, -464.0],
		[-24.0, -9.2, -624.0, -532.0], [9.2, 24.0, -624.0, -532.0],
	], HIGHLAND_GATE_Y, 39041)
	_vignette_count += 4


# ---------------------------------------------------------------------------
# Module 3: East Royal Trade Road (x = +91.54..+355.0, z = -38..+38, Y = 9.0m)
# ---------------------------------------------------------------------------
func _build_module3_east_royal_trade_road() -> void:
	var g: Node3D = _make_group("Module3_EastRoyalTradeRoad")
	_mod3_group = g

	var road_tint: Color = Color(1.01, 0.99, 0.95)
	var meadow_tint: Color = Color(0.98, 1.02, 0.93)

	# Unified 12.04m cobble road deck with subtle sandy-ochre & moss fBM breakup (no monotonous stripe in cam05)
	_add_road_cliff_box(g, "EastRoad_GateApron", 91.54, 91.80, -4.04, 4.04, SKIRT_BOT_Y, MID_Y + 0.025, "r36_outskirts_cobble_road", 4.2, Color(0.96, 0.94, 0.89))
	var east_cobble_mat: ShaderMaterial = _get_r42_east_road_cobble_mat()
	var ec_main: MeshInstance3D = _add_road_cliff_box(g, "EastRoad_Cobble_Main", 91.80, 242.00, -6.02, 6.02, SKIRT_BOT_Y, MID_Y + 0.025, "r36_outskirts_cobble_road", 4.2, Color(0.96, 0.94, 0.89))
	if ec_main != null and east_cobble_mat != null:
		_mats.mark_no_batch(ec_main)
		ec_main.material_override = east_cobble_mat
	# Open +110m distant world trade road continuation (x = +242.00..+355.00)
	var ec_ext: MeshInstance3D = _add_road_cliff_box(g, "EastRoad_ExtCobble_Main", 242.00, 355.00, -6.02, 6.02, SKIRT_BOT_Y, MID_Y + 0.025, "r36_outskirts_cobble_road", 4.2, Color(0.96, 0.94, 0.89))
	if ec_ext != null and east_cobble_mat != null:
		_mats.mark_no_batch(ec_ext)
		ec_ext.material_override = east_cobble_mat

	for sgn_z: float in [-1.0, 1.0]:
		var ztag: String = "N" if sgn_z < 0.0 else "S"

		var zm0: float = minf(sgn_z * 6.02, sgn_z * 38.00)
		var zm1: float = maxf(sgn_z * 6.02, sgn_z * 38.00)
		_add_grass_cliff_box(g, "EastRoad_MeadowW_%s" % ztag, 91.80, 223.96, zm0, zm1, SKIRT_BOT_Y, MID_Y, meadow_tint)
		_add_grass_cliff_box(g, "EastRoad_MeadowE_%s" % ztag, 238.04, 242.00, zm0, zm1, SKIRT_BOT_Y, MID_Y, meadow_tint)
		_add_grass_cliff_box(g, "EastRoad_ExtMeadow_%s" % ztag, 242.04, 355.00, zm0, zm1, SKIRT_BOT_Y, MID_Y, meadow_tint)

		var zp0: float = minf(sgn_z * 6.02, sgn_z * 9.80)
		var zp1: float = maxf(sgn_z * 6.02, sgn_z * 9.80)
		_add_road_cliff_box(g, "EastRoad_GatePlaza_%s" % ztag, 224.00, 238.00, zp0, zp1, SKIRT_BOT_Y, MID_Y + 0.025, "plaza_flagstone", 3.8, Color(1.02, 1.00, 0.95))

		var zo0: float = minf(sgn_z * 9.84, sgn_z * 38.00)
		var zo1: float = maxf(sgn_z * 9.84, sgn_z * 38.00)
		_add_grass_cliff_box(g, "EastRoad_GateWing_%s" % ztag, 224.00, 238.00, zo0, zo1, SKIRT_BOT_Y, MID_Y, meadow_tint)

	# Organic irregular pebble & mossy fieldstone road edge clusters extending past camp (x = 98..330)
	var edge_rng := RandomNumberGenerator.new()
	edge_rng.seed = 4205
	for ci_x: int in range(98, 330, 5):
		if ci_x >= 222 and ci_x <= 240:
			continue
		for csgn: float in [-1.0, 1.0]:
			if edge_rng.randf() < 0.24:
				continue
			var cx_j: float = float(ci_x) + edge_rng.randf_range(-2.1, 2.1)
			var cz_j: float = csgn * edge_rng.randf_range(4.85, 6.85)
			var cw_j: float = edge_rng.randf_range(0.42, 1.22)
			var cd_j: float = edge_rng.randf_range(0.24, 0.72)
			var pebble_mi: MeshInstance3D = _mats.add_solid_prop_box(
				g, "EastRoad_EdgeStone_%s_%d" % ["S" if csgn > 0.0 else "N", ci_x],
				Vector3(cx_j, MID_Y + 0.012, cz_j),
				Vector3(cw_j, 0.055, cd_j),
				Vector3(0.0, edge_rng.randf_range(-44.0, 44.0), 0.0),
				"water_stone_moss" if (ci_x % 2 == 0) else "r36_outskirts_cliff_rock",
				1.6, Color(0.84, 0.84, 0.78), 0, false
			)
			pebble_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pebble_mi.visibility_range_end = 96.0
	_scatter_wilderness_dressings(g, "EastRoad_BorderTuftsMMI", [
		[100.0, 222.0, -7.35, -4.85],
		[100.0, 222.0,  4.85,  7.35],
		[240.0, 336.0, -7.45, -4.85],
		[240.0, 336.0,  4.85,  7.45],
	], MID_Y + 0.004, 42059, 82, 220, 128)

	# Roadside milestones & clean mossy cairns along x = 104..222 (no stray pole on EastRoad_Cairn_164)
	for mx: float in [128.0, 172.0, 208.0]:
		_add_carved_waypost_monolith(g, "EastRoad_Milestone_%.0f" % mx, Vector3(mx, MID_Y, -7.8), 180.0)
	for lx: float in [104.0, 134.0, 164.0, 194.0, 220.0]:
		var on_south: bool = (int(lx) % 20 == 4)
		var lz: float = 6.90 if on_south else -6.90
		_add_wilderness_stone_cairn(g, "EastRoad_Cairn_%.0f" % lx, Vector3(lx, MID_Y, lz), 1.02, 180.0 if on_south else 0.0, false)

	# East World Gate Approach Enrichment (x = 185..235)
	_add_road_lantern_post(g, "EastRoad_GatePlazaLamp_N", Vector3(225.2, MID_Y + 0.025, -8.8), 0.0, true, 1.50, 14.0, 0.5)
	_add_road_lantern_post(g, "EastRoad_GatePlazaLamp_S", Vector3(225.2, MID_Y + 0.025,  8.8), 180.0, true, 1.50, 14.0, 1.4)
	_add_stone_brazier_stand(g, "EastRoad_GateBrazier_N", Vector3(225.8, MID_Y + 0.025, -6.9), 0.7)
	_add_stone_brazier_stand(g, "EastRoad_GateBrazier_S", Vector3(225.8, MID_Y + 0.025,  6.9), 1.8)
	_add_wayside_bench(g, "EastRoad_GateBench_N", Vector3(219.5, MID_Y, -8.2), 0.0)
	_add_wayside_bench(g, "EastRoad_GateBench_S", Vector3(219.5, MID_Y,  8.2), 180.0)
	_add_fruit_orchard_crates(g, "EastRoad_ApproachCrates_N", Vector3(204.0, MID_Y, -10.8))
	_add_flower_bed_planter(g, "EastRoad_GateFlower_N", Vector3(228.0, MID_Y, -12.0), Color(1.08, 0.86, 0.74))
	_add_flower_bed_planter(g, "EastRoad_GateFlower_S", Vector3(236.5, MID_Y + 0.025, 8.2), Color(1.08, 0.86, 0.74))

	# Wayside Stone Pavilion at (146.0, 9.0, -14.5)
	_build_wayside_pavilion(g, "EastRoad_WaysidePavilion", Vector3(146.0, MID_Y, -14.5), 0.0, "roof_terracotta", true)

	# Merchant Rest Camp & Wagon at (186.0, 9.0, 14.5)
	_build_merchant_rest_camp(g, "EastRoad_MerchantCamp", Vector3(186.0, MID_Y, 14.5), -150.0)

	# Sunlit Fruit Orchards, Timber Split-Rail Orchard Fences w/ Stone Terminal Posts & Bushes
	_add_split_rail_fence_plain(g, "EastRoad_OrchardFence_N", Vector3(114.0, MID_Y, -19.5), Vector3(210.0, MID_Y, -19.5))
	_add_split_rail_fence_plain(g, "EastRoad_OrchardFence_S", Vector3(114.0, MID_Y,  21.5), Vector3(172.0, MID_Y,  21.5))
	for f_end: Array in [
		[Vector3(114.0, MID_Y, -19.5), "NW"], [Vector3(210.0, MID_Y, -19.5), "NE"],
		[Vector3(114.0, MID_Y,  21.5), "SW"], [Vector3(172.0, MID_Y,  21.5), "SE"],
	]:
		var fp: Vector3 = f_end[0] as Vector3
		var ftag: String = str(f_end[1])
		_mats.add_solid_prop_box(g, "EastRoad_FenceEndPost_%s" % ftag, fp + Vector3(0.0, 0.62, 0.0), Vector3(0.56, 1.24, 0.56), Vector3.ZERO, "r36_ruins_carved_stone", 1.8, Color(0.86, 0.85, 0.79), LAYER_SOLID | LAYER_GUARDRAIL, true)
		_mats.add_solid_prop_box(g, "EastRoad_FenceEndCap_%s" % ftag, fp + Vector3(0.0, 1.30, 0.0), Vector3(0.68, 0.16, 0.68), Vector3.ZERO, "curb_stone", 1.6, Color(0.90, 0.89, 0.83), 0, true).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_scatter_wilderness_dressings(g, "EastRoad_FenceShrub_%s" % ftag, [[fp.x - 1.6, fp.x + 1.6, fp.z - 1.5, fp.z + 1.5]], MID_Y, 42080 + ftag.hash() % 97, 3, 12, 6)
	var e_olive: Color = Color(0.76, 0.84, 0.72)
	var e_cedar: Color = Color(0.72, 0.80, 0.69)
	var e_cypress: Color = Color(0.75, 0.83, 0.71)
	var e_ochre: Color = Color(0.96, 0.89, 0.70)
	for ox: float in [106.0, 118.0, 130.0, 144.0, 156.0, 168.0, 182.0, 196.0, 210.0, 222.0]:
		_spawn_roadside_tree(g, "oak" if int(ox) % 3 == 0 else "cypress", Vector3(ox, MID_Y, -30.5 - fmod(ox, 4.0)), 1.06 + 0.08 * float(int(ox) % 3), ox * 2.1, e_ochre if int(ox) % 3 == 0 else e_cypress)
		_spawn_roadside_tree(g, "pine_c" if int(ox) % 4 == 0 else "oak", Vector3(ox + 5.0, MID_Y, 30.0 + fmod(ox, 4.0)), 1.02 + 0.08 * float(int(ox) % 3), -ox * 1.7, e_cedar if int(ox) % 4 == 0 else e_ochre)
	for aex: Variant in [
		["oak", 192.0, -21.0, 1.04, e_ochre], ["cypress", 206.0, 21.0, 1.08, e_cypress],
		["pine", 140.0, -34.0, 1.18, e_olive], ["pine_c", 162.0, -34.5, 1.12, e_cedar], ["cypress", 188.0, -34.0, 1.24, e_cypress],
		["pine", 150.0,  34.0, 1.14, e_olive], ["pine_c", 174.0,  34.5, 1.08, e_cedar], ["cypress", 200.0,  34.0, 1.20, e_cypress],
		["oak", 228.0, -23.0, 1.08, e_ochre], ["oak",     228.0, 23.0, 1.06, e_ochre],
	]:
		var ae: Array = aex as Array
		_spawn_roadside_tree(g, str(ae[0]), Vector3(float(ae[1]), MID_Y, float(ae[2])), float(ae[3]), float(ae[1]) * 1.1, ae[4] as Color)
	_add_fruit_orchard_crates(g, "EastRoad_OrchardHarvest_S", Vector3(124.0, MID_Y, 12.5))

	# Low craggy stone border embankments softening EastRoad outer perimeter edges
	for rx_e: float in [112.0, 138.0, 166.0, 194.0, 220.0]:
		for sgn_re: float in [-1.0, 1.0]:
			var rk_mi: MeshInstance3D = _mats.add_solid_prop_box(
				g, "EastRoad_EdgeRock_%s_%d" % ["S" if sgn_re > 0.0 else "N", int(rx_e)],
				Vector3(rx_e + sgn_re * 4.0, MID_Y + 0.24, sgn_re * 35.6),
				Vector3(2.8, 0.72, 1.4), Vector3(4.0, sgn_re * (rx_e * 0.7), 3.0),
				"r36_outskirts_cliff_rock", 2.0, Color(0.76, 0.75, 0.68), 0, false
			)
			rk_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			rk_mi.visibility_range_end = 115.0

	# East World Stone Watch-Pillars at x = 232.0m (proportioned cleanly inside cam05 sky without decapitated roof)
	_build_world_triumphal_gate_node(g, "EastWorld_Gatehouse", Vector3(232.0, MID_Y, 0.0), -90.0, 11.8, "crimson_gold", true)

	# Continuous Perimeter Guardrails (z = -37.2, z = +37.2 extending inside curtain wall x=82.8, open East road wings at x = +240.5)
	_add_split_rail_guard_line(g, "EastRoad_PerimN", Vector3(82.8, MID_Y, -37.2), Vector3(240.5, MID_Y, -37.2))
	_add_split_rail_guard_line(g, "EastRoad_PerimS", Vector3(82.8, MID_Y,  37.2), Vector3(240.5, MID_Y,  37.2))
	_add_split_rail_guard_line(g, "EastRoad_PerimE_N", Vector3(240.5, MID_Y, -37.2), Vector3(240.5, MID_Y, -8.8), true, false)
	_add_split_rail_guard_line(g, "EastRoad_PerimE_S", Vector3(240.5, MID_Y,   8.8), Vector3(240.5, MID_Y, 37.2), false, true)
	# Invisible 2.2m world-exit collider keeping road sightline open at x = +244.5
	_mats.add_world_collider_box(g, "EastRoad_WorldExit_Guard22", Vector3(244.5, MID_Y + 1.125, 0.0), Vector3(0.45, 2.20, 18.4), 0.0, LAYER_GUARDRAIL, true)
	_mats.add_world_collider_box(g, "EastRoad_WorldExit_CheekN", Vector3(242.5, MID_Y + 1.10, -9.0), Vector3(4.2, 2.20, 0.40), 0.0, LAYER_GUARDRAIL, true)
	_mats.add_world_collider_box(g, "EastRoad_WorldExit_CheekS", Vector3(242.5, MID_Y + 1.10,  9.0), Vector3(4.2, 2.20, 0.40), 0.0, LAYER_GUARDRAIL, true)

	# Extended Distant East Royal Highway Scenery (x = +248..+346)
	for emx: float in [268.0, 304.0, 336.0]:
		_add_carved_waypost_monolith(g, "EastRoad_ExtMilestone_%.0f" % emx, Vector3(emx, MID_Y, -7.8), 180.0)
	for elx: float in [258.0, 286.0, 314.0, 342.0]:
		_add_wilderness_stone_cairn(g, "EastRoad_ExtCairnN_%.0f" % elx, Vector3(elx, MID_Y, -6.9), 0.98, elx * 0.3, false)
		_add_wilderness_stone_cairn(g, "EastRoad_ExtCairnS_%.0f" % elx, Vector3(elx, MID_Y,  6.9), 1.02, -elx * 0.3, int(elx) % 4 == 0)
	_add_split_rail_fence_plain(g, "EastRoad_ExtOrchardFence_N", Vector3(248.0, MID_Y, -17.5), Vector3(342.0, MID_Y, -17.5))
	_add_split_rail_fence_plain(g, "EastRoad_ExtOrchardFence_S", Vector3(248.0, MID_Y,  18.5), Vector3(342.0, MID_Y,  18.5))
	_add_merchant_cart(g, "EastRoad_ExtCaravanCart", Vector3(264.0, MID_Y, 9.2), -165.0)
	_add_hay_cart(g, "EastRoad_ExtHayCart", Vector3(284.0, MID_Y, -10.5), 16.0)
	_add_fruit_orchard_crates(g, "EastRoad_ExtCrates", Vector3(252.0, MID_Y, -8.5))
	for eox: float in [254.0, 272.0, 290.0, 308.0, 326.0, 344.0]:
		_spawn_roadside_tree(g, "oak", Vector3(eox, MID_Y, -24.5), 1.08, eox * 1.3, e_ochre)
		_spawn_roadside_tree(g, "cypress", Vector3(eox + 3.0, MID_Y, 24.5), 1.12, -eox * 1.1, e_cypress)
	_scatter_wilderness_dressings(g, "EastRoad_WildDressMMI", [
		[96.0, 222.0, -34.0, -7.2], [96.0, 222.0, 7.2, 34.0],
		[244.0, 336.0, -34.0, -8.2], [244.0, 336.0, 8.2, 34.0],
	], MID_Y, 39011)
	_build_east_horizon_landscape(g)
	_vignette_count += 6


# ---------------------------------------------------------------------------
# Module 4: West Emerald Forest Avenue (x = -355.0..-91.54, z = -38..+38, Y = 9.0m)
# ---------------------------------------------------------------------------
func _build_module4_west_forest_avenue() -> void:
	var g: Node3D = _make_group("Module4_WestForestAvenue")
	_mod4_group = g

	var road_tint: Color = Color(0.99, 1.00, 0.95)
	var forest_tint: Color = Color(0.95, 1.01, 0.91)

	# Unified 12.04m cobble forest avenue deck (no center crack, no shoulder brick seam)
	_add_road_cliff_box(g, "WestRoad_GateApron", -91.80, -91.54, -4.04, 4.04, SKIRT_BOT_Y, MID_Y + 0.025, "r36_outskirts_cobble_road", 3.8, road_tint)
	_add_road_cliff_box(g, "WestRoad_Cobble_Main", -242.00, -91.80, -6.02, 6.02, SKIRT_BOT_Y, MID_Y + 0.025, "r36_outskirts_cobble_road", 3.8, road_tint)
	# Open +110m distant world forest avenue continuation (x = -355.00..-242.00)
	_add_road_cliff_box(g, "WestRoad_ExtCobble_Main", -355.00, -242.00, -6.02, 6.02, SKIRT_BOT_Y, MID_Y + 0.025, "r36_outskirts_cobble_road", 3.8, road_tint)

	for sgn_z: float in [-1.0, 1.0]:
		var ztag: String = "N" if sgn_z < 0.0 else "S"
		var zv0: float = minf(sgn_z * 6.02, sgn_z * 6.66)
		var zv1: float = maxf(sgn_z * 6.02, sgn_z * 6.66)
		_add_road_cliff_box(g, "WestRoad_VergeE_%s" % ztag, -223.98, -91.80, zv0, zv1, SKIRT_BOT_Y, MID_Y + 0.012, "r36_outskirts_dirt_edge", 3.2, Color(0.93, 0.96, 0.87))
		_add_road_cliff_box(g, "WestRoad_ExtVerge_%s" % ztag, -355.00, -238.02, zv0, zv1, SKIRT_BOT_Y, MID_Y + 0.012, "r36_outskirts_dirt_edge", 3.2, Color(0.93, 0.96, 0.87))

		var zm0: float = minf(sgn_z * 6.02, sgn_z * 38.00)
		var zm1: float = maxf(sgn_z * 6.02, sgn_z * 38.00)
		_add_grass_cliff_box(g, "WestRoad_MeadowE_%s" % ztag, -223.96, -91.80, zm0, zm1, SKIRT_BOT_Y, MID_Y, forest_tint)
		_add_grass_cliff_box(g, "WestRoad_MeadowW_%s" % ztag, -242.00, -238.04, zm0, zm1, SKIRT_BOT_Y, MID_Y, forest_tint)
		_add_grass_cliff_box(g, "WestRoad_ExtMeadow_%s" % ztag, -355.00, -242.04, zm0, zm1, SKIRT_BOT_Y, MID_Y, forest_tint)

		var zp0: float = minf(sgn_z * 6.02, sgn_z * 9.80)
		var zp1: float = maxf(sgn_z * 6.02, sgn_z * 9.80)
		_add_road_cliff_box(g, "WestRoad_GatePlaza_%s" % ztag, -238.00, -224.00, zp0, zp1, SKIRT_BOT_Y, MID_Y + 0.025, "r36_ruins_flagstone_weathered", 3.8, Color(0.99, 0.99, 0.94))

		var zo0: float = minf(sgn_z * 9.84, sgn_z * 38.00)
		var zo1: float = maxf(sgn_z * 9.84, sgn_z * 38.00)
		_add_grass_cliff_box(g, "WestRoad_GateWing_%s" % ztag, -238.00, -224.00, zo0, zo1, SKIRT_BOT_Y, MID_Y, forest_tint)

	for wci_x: int in range(-220, -96, 6):
		var wc_len: float = 1.42 + 0.24 * float((absi(wci_x) / 6) % 3)
		for wcsgn: float in [-1.0, 1.0]:
			var wcz: float = wcsgn * (6.06 + 0.05 * float(((absi(wci_x) + (3 if wcsgn > 0.0 else 0)) / 6) % 2))
			var wcurb_mi: MeshInstance3D = _mats.add_solid_prop_box(
				g, "WestRoad_CurbStone_%s_%d" % ["S" if wcsgn > 0.0 else "N", absi(wci_x)],
				Vector3(float(wci_x) + wcsgn * 1.0, MID_Y + 0.015, wcz),
				Vector3(wc_len, 0.06, 0.34),
				Vector3(0.0, wcsgn * 2.5 * float(((absi(wci_x) / 6) % 3) - 1), 0.0),
				"curb_stone", 1.6, Color(0.84, 0.91, 0.80), 0, false
			)
			wcurb_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			wcurb_mi.visibility_range_end = 78.0

	# Moss milestones & avenue lanterns (clear of (-214, 9.5) herb node!)
	for mx: float in [-128.0, -172.0, -208.0]:
		_add_carved_waypost_monolith(g, "WestRoad_MossMilestone_%.0f" % absf(mx), Vector3(mx, MID_Y, 7.8), 25.0)
	for lx: float in [-104.0, -134.0, -164.0, -194.0, -220.0]:
		var on_north: bool = (int(absf(lx)) % 20 == 4)
		var lz: float = -6.90 if on_north else 6.90
		_add_wilderness_stone_cairn(g, "WestRoad_Cairn_%.0f" % absf(lx), Vector3(lx, MID_Y, lz), 1.02, 0.0 if on_north else 180.0, int(absf(lx)) % 20 == 4)

	# West World Gate Approach Enrichment (x = -235..-185)
	_add_road_lantern_post(g, "WestRoad_GatePlazaLamp_N", Vector3(-225.2, MID_Y + 0.025, -8.8), 0.0, true, 1.50, 14.0, 0.4)
	_add_road_lantern_post(g, "WestRoad_GatePlazaLamp_S", Vector3(-225.2, MID_Y + 0.025,  8.8), 180.0, true, 1.50, 14.0, 1.3)
	_add_stone_brazier_stand(g, "WestRoad_GateBrazier_N", Vector3(-225.8, MID_Y + 0.025, -6.9), 0.9)
	_add_stone_brazier_stand(g, "WestRoad_GateBrazier_S", Vector3(-225.8, MID_Y + 0.025,  6.9), 2.1)
	_add_wayside_bench(g, "WestRoad_GateBench_N", Vector3(-219.5, MID_Y, -8.2), 0.0)
	_add_wayside_bench(g, "WestRoad_GateBench_S", Vector3(-219.5, MID_Y,  8.2), 180.0)
	_add_windbell_cairn(g, "WestRoad_ApproachCairn_N", Vector3(-204.0, MID_Y, -10.5), 1.6)
	_add_flower_bed_planter(g, "WestRoad_GateFlower_S", Vector3(-228.0, MID_Y, 12.0), Color(0.84, 1.06, 0.90))
	_add_flower_bed_planter(g, "WestRoad_GateFlower_N", Vector3(-236.5, MID_Y + 0.025, -8.2), Color(0.84, 1.06, 0.90))

	# Lumberjack Camp & Stacked Logs at (-146.0, 9.0, 15.0)
	_build_lumberjack_camp(g, "WestRoad_LumberCamp", Vector3(-146.0, MID_Y, 15.0))

	# Forest Shelter Pavilion at (-184.0, 9.0, -14.5)
	_build_wayside_pavilion(g, "WestRoad_ForestPavilion", Vector3(-184.0, MID_Y, -14.5), 180.0, "roof_slate_blue", false)

	# Dense Emerald Pine, Cluster Pine, Cypress & Oak Groves masking horizon borders
	var w_olive: Color = Color(0.76, 0.84, 0.72)
	var w_cedar: Color = Color(0.72, 0.80, 0.69)
	var w_cypress: Color = Color(0.75, 0.83, 0.71)
	var w_ochre: Color = Color(0.96, 0.89, 0.70)
	for tx: float in [-106.0, -118.0, -130.0, -144.0, -158.0, -170.0, -182.0, -194.0, -206.0, -218.0]:
		_spawn_roadside_tree(g, "pine" if int(absf(tx)) % 3 != 0 else "oak", Vector3(tx, MID_Y, -29.5 - fmod(absf(tx), 5.0)), 1.04 + 0.08 * float(int(absf(tx)) % 3), tx * 1.9, w_ochre if int(absf(tx)) % 3 == 0 else w_olive)
		_spawn_roadside_tree(g, "pine_c", Vector3(tx - 6.0, MID_Y, 30.0 + fmod(absf(tx), 4.0)), 0.96 + 0.08 * float(int(absf(tx)) % 3), -tx * 2.3, w_cedar)
		if int(absf(tx)) % 24 == 0:
			_spawn_roadside_tree(g, "cypress", Vector3(tx + 5.0, MID_Y, -15.5 if absf(tx) < 170.0 else 16.5), 1.14, 18.0, w_cypress)
	for awx: Variant in [
		["pine", -192.0, 20.0, 1.04, w_olive], ["cypress", -206.0, -20.0, 1.08, w_cypress],
		["pine_c", -228.0, -22.0, 1.02, w_cedar], ["pine", -228.0, 22.0, 1.12, w_olive],
		["oak", -248.0, -29.5, 1.14, w_ochre], ["pine_c", -262.0, -32.0, 1.10, w_cedar],
		["cypress", -276.0, -28.0, 1.18, w_cypress], ["pine", -292.0, -32.5, 1.24, w_olive],
		["oak", -254.0, 29.0, 1.12, w_ochre], ["pine_c", -270.0, 32.0, 1.06, w_cedar],
	]:
		var aw: Array = awx as Array
		_spawn_roadside_tree(g, str(aw[0]), Vector3(float(aw[1]), MID_Y, float(aw[2])), float(aw[3]), float(aw[1]) * 0.9, aw[4] as Color)

	# West World Archway at x = -232.0m (facing +X -> rot_y = +90 deg)
	_build_world_triumphal_gate_node(g, "WestWorld_Archway", Vector3(-232.0, MID_Y, 0.0), 90.0, 11.8, "teal_festival")

	# Continuous Perimeter Guardrails (extending inside curtain wall x=-82.8, open West road wings at x = -240.5)
	_add_split_rail_guard_line(g, "WestRoad_PerimN", Vector3(-240.5, MID_Y, -37.2), Vector3(-82.8, MID_Y, -37.2))
	_add_split_rail_guard_line(g, "WestRoad_PerimS", Vector3(-240.5, MID_Y,  37.2), Vector3(-82.8, MID_Y,  37.2))
	_add_split_rail_guard_line(g, "WestRoad_PerimW_N", Vector3(-240.5, MID_Y, -37.2), Vector3(-240.5, MID_Y, -8.8), true, false)
	_add_split_rail_guard_line(g, "WestRoad_PerimW_S", Vector3(-240.5, MID_Y,   8.8), Vector3(-240.5, MID_Y, 37.2), false, true)
	# Invisible 2.2m world-exit collider keeping road sightline open at x = -244.5
	_mats.add_world_collider_box(g, "WestRoad_WorldExit_Guard22", Vector3(-244.5, MID_Y + 1.125, 0.0), Vector3(0.45, 2.20, 18.4), 0.0, LAYER_GUARDRAIL, true)
	_mats.add_world_collider_box(g, "WestRoad_WorldExit_CheekN", Vector3(-242.5, MID_Y + 1.10, -9.0), Vector3(4.2, 2.20, 0.40), 0.0, LAYER_GUARDRAIL, true)
	_mats.add_world_collider_box(g, "WestRoad_WorldExit_CheekS", Vector3(-242.5, MID_Y + 1.10,  9.0), Vector3(4.2, 2.20, 0.40), 0.0, LAYER_GUARDRAIL, true)

	# Extended Distant West Emerald Avenue Scenery (x = -346..-248)
	for wmx: float in [-268.0, -304.0, -336.0]:
		_add_carved_waypost_monolith(g, "WestRoad_ExtMilestone_%.0f" % absf(wmx), Vector3(wmx, MID_Y, 7.8), 22.0)
	for wlx: float in [-258.0, -286.0, -314.0, -342.0]:
		_add_wilderness_stone_cairn(g, "WestRoad_ExtCairnN_%.0f" % absf(wlx), Vector3(wlx, MID_Y, -6.9), 0.98, wlx * 0.3, false)
		_add_wilderness_stone_cairn(g, "WestRoad_ExtCairnS_%.0f" % absf(wlx), Vector3(wlx, MID_Y,  6.9), 1.02, -wlx * 0.3, int(absf(wlx)) % 4 == 0)
	_add_hay_cart(g, "WestRoad_ExtHayCart", Vector3(-264.0, MID_Y, -10.0), -22.0)
	_add_wayside_bench(g, "WestRoad_ExtBench", Vector3(-252.0, MID_Y, 8.6), 180.0)
	_add_flower_bed_planter(g, "WestRoad_ExtFlowers", Vector3(-248.0, MID_Y, -8.2), Color(0.84, 1.06, 0.90))
	for wtx: float in [-252.0, -268.0, -286.0, -304.0, -322.0, -342.0]:
		_spawn_roadside_tree(g, "pine", Vector3(wtx, MID_Y, -21.5), 1.08, wtx * 1.4, w_olive)
		_spawn_roadside_tree(g, "pine_c", Vector3(wtx - 4.0, MID_Y, 22.5), 1.04, -wtx * 1.2, w_cedar)
		_spawn_roadside_tree(g, "cypress", Vector3(wtx + 4.0, MID_Y, 13.5), 1.10, 15.0, w_cypress)
	_scatter_wilderness_dressings(g, "WestRoad_WildDressMMI", [
		[-222.0, -96.0, -34.0, -7.2], [-222.0, -96.0, 7.2, 34.0],
		[-336.0, -244.0, -34.0, -8.2], [-336.0, -244.0, 8.2, 34.0],
	], MID_Y, 39027)
	_vignette_count += 6


# ---------------------------------------------------------------------------
# Module 5: Outer Zone Art Enrichment (28 Grounded 3D Vignettes + South Bay Stall)
# ---------------------------------------------------------------------------
func _build_module5_outer_zone_enrichment() -> void:
	var g: Node3D = _make_group("Module5_OuterZoneArtEnrichment")
	_mod5_group = g
	var g_out: Node3D = Node3D.new()
	g_out.name = "Mod5_NorthOutskirts"
	g.add_child(g_out)
	_mod5_outskirts_group = g_out
	var g_high: Node3D = Node3D.new()
	g_high.name = "Mod5_EmeraldHighlands"
	g.add_child(g_high)
	_mod5_highlands_group = g_high
	var g_bay: Node3D = Node3D.new()
	g_bay.name = "Mod5_SouthBay"
	g.add_child(g_bay)
	_mod5_southbay_group = g_bay

	# --- A. North Outskirts (10 vignettes) ---
	_add_scarecrow_with_wheat(g_out, "Outskirts_Scarecrow_T1", Vector3(-46.0, 11.4, -196.0), 32.0)
	_add_split_rail_fence_plain(g_out, "Outskirts_WheatFieldFence", Vector3(-68.0, 11.4, -189.0), Vector3(-56.0, 11.4, -189.0))
	_add_hay_cart(g_out, "Outskirts_HayCart_T2", Vector3(-58.0, 13.8, -228.0), -28.0)
	_add_picnic_stone_table(g_out, "Outskirts_PicnicTable", Vector3(12.0, 9.0, -162.5), 15.0)
	_add_wayside_bench(g_out, "Outskirts_BrookBench", Vector3(42.5, 9.0, -168.0), -78.0)
	_add_flower_bed_planter(g_out, "Outskirts_FlowerBed_W", Vector3(-16.0, 9.0, -164.0), Color(1.12, 0.78, 0.84))
	_add_carved_waypost_monolith(g_out, "Outskirts_NorthRoadPost", Vector3(5.8, 9.0, -182.0), -15.0)
	_add_fruit_orchard_crates(g_out, "Outskirts_CaravanSupplyRack", Vector3(25.0, 9.0, -174.0))
	_add_ruined_stone_pillar_trio(g_out, "Outskirts_RuinsPillars_W", Vector3(-16.0, 12.0, -248.0), 22.0)
	_add_windbell_cairn(g_out, "Outskirts_RuinsShrine_E", Vector3(16.0, 12.0, -250.0), 0.6)
	_vignette_count += 10

	# --- B. Emerald Highlands (9 vignettes) ---
	_add_stone_brazier_stand(g_high, "Highlands_CanyonBrazier_W", Vector3(-7.6, 14.0, -304.0), 0.3)
	_add_wooden_watchpost_frame(g_high, "Highlands_ScoutPost_E", Vector3(14.0, 14.0, -318.0), -35.0)
	_add_windbell_cairn(g_high, "Highlands_LakeCairn_W", Vector3(21.0, 14.0, -356.0), 1.4)
	_add_lake_fishing_rack(g_high, "Highlands_LakeFishRack", Vector3(40.0, 11.4, -337.0), 14.0)
	_add_windbell_cairn(g_high, "Highlands_FlowerShrine_T1", Vector3(-20.0, 15.8, -366.0), 2.1)
	_add_picnic_stone_table(g_high, "Highlands_TerraceTable_T2", Vector3(-44.0, 17.5, -342.0), -24.0)
	_add_hay_cart(g_high, "Highlands_WindmillCart_T3", Vector3(-72.0, 21.0, -348.0), 65.0)
	_add_stone_brazier_stand(g_high, "Highlands_AltarPrayerUrn_W", Vector3(-14.5, 26.0, -428.0), 0.9)
	_add_ruined_stone_pillar_trio(g_high, "Highlands_AltarRuinedArch_E", Vector3(14.5, 26.0, -428.0), -18.0)
	_vignette_count += 9

	# --- C. South Bay Archipelago (9 vignettes + Fishmonger Stall) ---
	_add_beached_wooden_skiff(g_bay, "SouthBay_BeachedSkiff_W", Vector3(-24.0, 0.85, 182.0), 24.0)
	_add_beach_parasol_set(g_bay, "SouthBay_Parasol_W", Vector3(-18.0, 0.85, 192.0), -18.0, "awning_teal_gold")
	_add_beach_parasol_set(g_bay, "SouthBay_Parasol_E", Vector3( 18.5, 0.85, 190.0),  32.0, "awning_red_cream")
	_add_driftwood_lantern_cluster(g_bay, "SouthBay_DriftwoodShell_E", Vector3(28.0, 0.85, 178.0), 1.1)
	_add_fruit_orchard_crates(g_bay, "SouthBay_SandbarCrates", Vector3(36.0, 0.85, 188.0))
	_add_wayside_bench(g_bay, "SouthBay_OverlookBench", Vector3(-76.0, 7.20, 246.0), 180.0)
	_add_lake_fishing_rack(g_bay, "SouthBay_VillageNetRack", Vector3(-64.5, 3.60, 221.0), -40.0)
	_add_stone_brazier_stand(g_bay, "SouthBay_CoralBrazier", Vector3(62.0, 4.80, 206.0), 1.8)
	_add_windbell_cairn(g_bay, "SouthBay_LighthouseCairn", Vector3(66.0, 12.00, 244.0), 2.7)

	# South Bay Fishmonger Market Stall grounded in clear open S2 plaza behind NPC (-57.2, 3.60, 215.6) (>10m from R38 cypresses/cottages/cliff!)
	_build_south_bay_fishmonger_stall(g_bay, "SouthBay_FishmongerStall", Vector3(-58.8, 3.60, 217.5))
	_vignette_count += 9


func _register_world_anchors() -> void:
	_npc_anchors = [
		{
			"id": "npc_r39_north_world_warden", "char_key": "guard_rain",
			"name": "北境远行关守将 凯尔", "name_zh": "北境远行关守将 凯尔",
			"role": "北境通世凯旋界门守将", "service": "", "tier": "北境界门",
			"pos": Vector3(-8.5, HIGHLAND_GATE_Y + 0.025, -491.5), "yaw_deg": 145.0,
			"shop_id": "", "dialogue_id": "r39_north_world_warden_talk",
			"lines": [
				"穿过云崖大风铃门，前方就是连往外大陆王都官道的「北境通世凯旋界门」！",
				"沿着新开拓的 14 米石板官道直行便能远眺雪峰延绵的北方群山——晨风再也不是四面隔海的孤岛了。",
			],
		},
		{
			"id": "npc_r39_east_gate_captain", "char_key": "guard_rain",
			"name": "东境守关队长 莱昂", "name_zh": "东境守关队长 莱昂",
			"role": "东境商旅王道守关队长", "service": "", "tier": "东境王道",
			"pos": Vector3(108.0, MID_Y + 0.025, 6.0), "yaw_deg": -125.0,
			"shop_id": "", "dialogue_id": "r39_east_gate_captain_talk",
			"lines": [
				"东城门已经彻底敞开，12 米宽的东境商旅王道直抵东境商旅凯旋关城！",
				"大道两侧的果园石堆和矿脉常常藏着晨风精铁矿与风鸣原石，巡视关门的同时不妨顺手采集一番。",
			],
		},
		{
			"id": "npc_r39_west_forest_ranger", "char_key": "clara",
			"name": "西境巡林官 席琳", "name_zh": "西境巡林官 席琳",
			"role": "西境翡翠林道巡林官", "service": "", "tier": "西境林道",
			"pos": Vector3(-108.0, MID_Y + 0.025, 6.0), "yaw_deg": 125.0,
			"shop_id": "", "dialogue_id": "r39_west_forest_ranger_talk",
			"lines": [
				"欢迎来到西境翡翠林道！伐木营地和古老青苔路碑一路延伸到西境翡翠巡林关。",
				"林道两旁生长着极品星辉薄荷草与风铃香草，记得随手收进背包带给炼金工房或用来接取巡林委托！",
			],
		},
		{
			"id": "npc_r39_south_fishmonger", "char_key": "villager_f",
			"name": "南湾海货摊主 玛琳", "name_zh": "南湾海货摊主 玛琳",
			"role": "南湾渔村海货珍品摊主", "service": "south_bay_stall", "tier": "南湾群岛",
			"pos": Vector3(-57.2, 3.60, 215.6), "yaw_deg": -140.0,
			"shop_id": "south_bay_stall", "dialogue_id": "r39_south_fishmonger_talk",
			"lines": [
				"今天退潮后刚收拢了一批南湾珍珠贝、珊瑚粗盐和现熬海鲜浓汤，快来挑挑看！",
				"冒险捡到的多余战利品与素材也可以直接在摊位上一键出售换金币哦。",
			],
		},
	]

	_shop_anchors = [
		{
			"id": "south_bay_stall",
			"name": "南湾渔村海货珍品摊",
			"title": "南湾渔村海货珍品摊 · 珊瑚饰品与海鲜补给",
			"service": "south_bay_stall",
			"shop_type": "south_bay_stall",
			"npc_id": "npc_r39_south_fishmonger",
			"pos": Vector3(-57.2, 3.60, 215.6),
			"yaw_deg": -140.0,
			"radius": 3.0,
			"label": "[E] 南湾渔村海货珍品摊 · 海鲜珍品与回收",
			"prompt": "[E] 南湾渔村海货珍品摊 · 海鲜珍品与回收",
		},
	]

	_interact_anchors = [
		{
			"id": "world_gate_north",
			"kind": "world_gate",
			"zone_zh": "北境通世凯旋界门",
			"pos": Vector3(0.0, HIGHLAND_GATE_Y + 0.025, -496.0),
			"radius": 3.8,
			"label": "[E] 通往世界 · 北境王都官道",
			"prompt": "[E] 通往世界 · 北境王都官道",
			"line": "石雕凯旋门外即是大洲北境王都官道，风车与雪峰在日光下连成一线。",
		},
		{
			"id": "world_gate_east",
			"kind": "world_gate",
			"zone_zh": "东境商旅凯旋关城",
			"pos": Vector3(232.0, MID_Y + 0.025, 0.0),
			"radius": 3.8,
			"label": "[E] 通往世界 · 东境商旅王道",
			"prompt": "[E] 通往世界 · 东境商旅王道",
			"line": "东境商旅关城扼守着晨风王都通往东方富庶商港平原的大道。",
		},
		{
			"id": "world_gate_west",
			"kind": "world_gate",
			"zone_zh": "西境翡翠巡林关",
			"pos": Vector3(-232.0, MID_Y + 0.025, 0.0),
			"radius": 3.8,
			"label": "[E] 通往世界 · 西境翡翠林道",
			"prompt": "[E] 通往世界 · 西境翡翠林道",
			"line": "穿行于西境苍翠松林之间的林间石门，直指大陆西疆古林原野。",
		},
	]

	_world_gate_markers = [
		{
			"id": "world_gate_north",
			"label_zh": "北境通世凯旋界门",
			"pos": Vector3(0.0, HIGHLAND_GATE_Y + 0.025, -496.0),
			"dir_zh": "北",
		},
		{
			"id": "world_gate_east",
			"label_zh": "东境商旅凯旋关城",
			"pos": Vector3(232.0, MID_Y + 0.025, 0.0),
			"dir_zh": "东",
		},
		{
			"id": "world_gate_west",
			"label_zh": "西境翡翠巡林关",
			"pos": Vector3(-232.0, MID_Y + 0.025, 0.0),
			"dir_zh": "西",
		},
	]


# ---------------------------------------------------------------------------
# Architectural & Prop Building Helpers (Strictly Disjoint, Full Colliders)
# ---------------------------------------------------------------------------
func _make_group(gname: String) -> Node3D:
	var g: Node3D = Node3D.new()
	g.name = gname
	_roads_root.add_child(g)
	return g


func _register_light(ol: OmniLight3D, flickers: bool = false, amp: float = 0.07, phase: float = 0.0) -> void:
	_all_lights.append(ol)
	if flickers:
		_flicker_lights.append({
			"light": ol,
			"base_energy": ol.light_energy,
			"amp": amp,
			"phase": phase,
		})


func _record_audit(id_str: String, kind_str: String, pos: Vector3, size_v: Vector3, floor_y: float, node_ref: Node = null) -> void:
	_audit_items.append({
		"id": id_str,
		"kind": kind_str,
		"pos": pos,
		"size": size_v,
		"floor_y": floor_y,
		"node": node_ref,
	})


func _add_box_slab(
	parent: Node3D, node_name: String,
	x0: float, x1: float, z0: float, z1: float, y_bot: float, y_top: float,
	tex_key: String, tile_m: float = 4.2, tint: Color = Color.WHITE, col_layer: int = LAYER_WALKABLE
) -> MeshInstance3D:
	var w: float = absf(x1 - x0)
	var d: float = absf(z1 - z0)
	var h: float = absf(y_top - y_bot)
	var ctr: Vector3 = Vector3((x0 + x1) * 0.5, (y_bot + y_top) * 0.5, (z0 + z1) * 0.5)
	return _mats.add_solid_prop_box(parent, node_name, ctr, Vector3(w, h, d), Vector3.ZERO, tex_key, tile_m, tint, col_layer, true)


func _add_grass_cliff_box(
	parent: Node3D, node_name: String,
	x0: float, x1: float, z0: float, z1: float, y_bot: float, y_top: float,
	grass_tint: Color
) -> void:
	var cap_bot: float = y_top - 0.50
	var top_mi: MeshInstance3D = _add_box_slab(parent, node_name + "_Deck", x0, x1, z0, z1, cap_bot, y_top, "grass_terrace_wheat", 4.8, grass_tint, LAYER_WALKABLE)
	if top_mi != null:
		_mats.mark_no_batch(top_mi)
		var seg_a: Vector4 = Vector4(0.0, -90.0, 0.0, -160.0)
		var road_hw: float = 5.6
		if node_name.begins_with("EastRoad_"):
			seg_a = Vector4(91.5, 0.0, 355.0, 0.0)
			road_hw = 5.4
		elif node_name.begins_with("WestRoad_"):
			seg_a = Vector4(-91.5, 0.0, -355.0, 0.0)
			road_hw = 5.4
		elif node_name.begins_with("NorthWorld_"):
			seg_a = Vector4(0.0, -456.0, 0.0, -640.0)
			road_hw = 5.8
		top_mi.material_override = _get_r41_terrain_mat(seg_a, road_hw, 1.0)
	if cap_bot - y_bot > 0.30:
		_add_box_slab(
			parent, node_name + "_CliffUnder",
			minf(x0, x1) + 0.04, maxf(x0, x1) - 0.04,
			minf(z0, z1) + 0.04, maxf(z0, z1) - 0.04,
			y_bot, cap_bot - 0.04,
			"r36_outskirts_cliff_rock", 5.0, Color(0.86, 0.88, 0.85), LAYER_SOLID
		)


func _get_r41_terrain_mat(road_seg_a: Vector4, road_hw: float = 5.4, road_enabled: float = 1.0) -> Material:
	var mkey: String = "%.1f_%.1f_%.1f_%.1f_%.2f_%.1f" % [road_seg_a.x, road_seg_a.y, road_seg_a.z, road_seg_a.w, road_hw, road_enabled]
	if _r41_terrain_mats.has(mkey):
		return _r41_terrain_mats[mkey] as Material
	if _r41_terrain_sh == null:
		return _mats.get_world_mat("grass_terrace_wheat", Vector2.ONE, Color.WHITE, false, false)
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = _r41_terrain_sh
	var base_p: String = "res://assets/round36_battle_cinema/textures/r36_outskirts_"
	for slot: Array in [["grass", "meadow_grass"], ["dirt", "dirt_edge"], ["gravel", "cobble_road"], ["rock", "cliff_rock"]]:
		var u: String = str(slot[0])
		var f: String = str(slot[1])
		sm.set_shader_parameter("%s_albedo" % u, ResourceLoader.load(base_p + f + ".png") as Texture2D)
		sm.set_shader_parameter("%s_normal" % u, ResourceLoader.load(base_p + f + "_normal.png") as Texture2D)
		sm.set_shader_parameter("%s_rough" % u, ResourceLoader.load(base_p + f + "_rough.png") as Texture2D)
	sm.set_shader_parameter("world_uv_scale", 0.20)
	sm.set_shader_parameter("normal_strength", 0.70)
	sm.set_shader_parameter("specular_strength", 0.07)
	sm.set_shader_parameter("road_segment_a", road_seg_a)
	sm.set_shader_parameter("road_segment_b", road_seg_a)
	sm.set_shader_parameter("road_half_width", 4.6)
	sm.set_shader_parameter("road_shoulder_width", 2.6)
	sm.set_shader_parameter("road_noise_warp", 2.50)
	sm.set_shader_parameter("road_blend_enabled", road_enabled)
	_r41_terrain_mats[mkey] = sm
	return sm


func _add_wilderness_stone_cairn(
	parent: Node3D, cname: String, pos: Vector3, sc: float = 1.0, yaw_deg: float = 0.0, with_post: bool = false
) -> void:
	var g: Node3D = Node3D.new()
	g.name = cname
	g.position = pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	_mats.add_solid_prop_box(g, "CairnBase", Vector3(0.0, 0.19 * sc, 0.0), Vector3(0.84 * sc, 0.38 * sc, 0.76 * sc), Vector3(0.0, 14.0, 0.0), "r36_outskirts_cliff_rock", 1.8, Color(0.92, 0.90, 0.85), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "CairnMid", Vector3(0.04 * sc, 0.48 * sc, -0.02 * sc), Vector3(0.54 * sc, 0.28 * sc, 0.50 * sc), Vector3(4.0, -24.0, 2.0), "r36_ruins_carved_stone", 1.5, Color(0.95, 0.93, 0.88), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "CairnCap", Vector3(-0.02 * sc, 0.72 * sc, 0.02 * sc), Vector3(0.32 * sc, 0.22 * sc, 0.30 * sc), Vector3(-3.0, 32.0, 0.0), "curb_stone", 1.2, Color(0.98, 0.96, 0.90), LAYER_SOLID, true).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if with_post:
		_mats.add_solid_cylinder(g, "MilePost", Vector3(0.28 * sc, 0.0, 0.0), 0.08 * sc, 1.48 * sc, "timber_beam_dark", 7, 1.6, Color(0.94, 0.88, 0.78), LAYER_SOLID, true)
		_mats.add_solid_prop_box(g, "MileSign", Vector3(0.52 * sc, 1.24 * sc, 0.0), Vector3(0.60 * sc, 0.19 * sc, 0.08 * sc), Vector3(0.0, -10.0, 0.0), "wood_oak_furniture", 1.2, Color(0.98, 0.90, 0.74), 0, true).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_record_audit(cname.to_lower(), "prop", pos, Vector3(0.9 * sc, 1.4 * sc, 0.9 * sc), pos.y, g)


func _scatter_wilderness_dressings(
	parent: Node3D, prefix: String, rects: Array, floor_y: float, seed_val: int,
	rock_n: int = 140, bush_n: int = 220, flower_n: int = 140
) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val
	var add_dome_lobe := func(
		st: SurfaceTool, ctr: Vector3, rx: float, ry: float, rz: float,
		rings: int, segs: int, col_bot: Color, col_top: Color, up_bias: float,
		crag_amp: float = 0.14, phase_seed: float = 0.0
	) -> void:
		for r: int in range(rings):
			var v0: float = float(r) / float(rings)
			var v1: float = float(r + 1) / float(rings)
			var phi0: float = v0 * PI * 0.56
			var phi1: float = v1 * PI * 0.56
			var y0: float = cos(phi0)
			var y1: float = cos(phi1)
			var r0: float = sin(phi0)
			var r1: float = sin(phi1)
			var c0: Color = col_top.lerp(col_bot, v0)
			var c1: Color = col_top.lerp(col_bot, v1)
			for s: int in range(segs):
				var u0: float = float(s) / float(segs)
				var u1: float = float(s + 1) / float(segs)
				var th0: float = u0 * TAU
				var th1: float = u1 * TAU
				var j00: float = 1.0 + crag_amp * sin(th0 * 5.0 + float(r) * 1.4 + phase_seed) * cos(th0 * 2.0 - phase_seed * 0.7)
				var j10: float = 1.0 + crag_amp * sin(th1 * 5.0 + float(r) * 1.4 + phase_seed) * cos(th1 * 2.0 - phase_seed * 0.7)
				var j01: float = 1.0 + crag_amp * sin(th0 * 5.0 + float(r + 1) * 1.4 + phase_seed) * cos(th0 * 2.0 - phase_seed * 0.7)
				var j11: float = 1.0 + crag_amp * sin(th1 * 5.0 + float(r + 1) * 1.4 + phase_seed) * cos(th1 * 2.0 - phase_seed * 0.7)
				var n00: Vector3 = Vector3(r0 * cos(th0), y0, r0 * sin(th0)).lerp(Vector3.UP, up_bias).normalized()
				var n10: Vector3 = Vector3(r0 * cos(th1), y0, r0 * sin(th1)).lerp(Vector3.UP, up_bias).normalized()
				var n01: Vector3 = Vector3(r1 * cos(th0), y1, r1 * sin(th0)).lerp(Vector3.UP, up_bias).normalized()
				var n11: Vector3 = Vector3(r1 * cos(th1), y1, r1 * sin(th1)).lerp(Vector3.UP, up_bias).normalized()
				var p00: Vector3 = ctr + Vector3(r0 * cos(th0) * rx * j00, y0 * ry, r0 * sin(th0) * rz * j00)
				var p10: Vector3 = ctr + Vector3(r0 * cos(th1) * rx * j10, y0 * ry, r0 * sin(th1) * rz * j10)
				var p01: Vector3 = ctr + Vector3(r1 * cos(th0) * rx * j01, y1 * ry, r1 * sin(th0) * rz * j01)
				var p11: Vector3 = ctr + Vector3(r1 * cos(th1) * rx * j11, y1 * ry, r1 * sin(th1) * rz * j11)
				st.set_color(c0); st.set_normal(n00); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
				st.set_color(c1); st.set_normal(n01); st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
				st.set_color(c1); st.set_normal(n11); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
				if r > 0:
					st.set_color(c0); st.set_normal(n00); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
					st.set_color(c1); st.set_normal(n11); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
					st.set_color(c0); st.set_normal(n10); st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)

	# Smooth 2-lobe craggy weathered limestone boulders (natural Mediterranean stone shading, zero dark mud dots)
	var st_r: SurfaceTool = SurfaceTool.new()
	st_r.begin(Mesh.PRIMITIVE_TRIANGLES)
	add_dome_lobe.call(st_r, Vector3(-0.04, -0.02, 0.0), 0.44, 0.22, 0.36, 4, 8, Color(0.76, 0.75, 0.69), Color(0.98, 0.96, 0.90), 0.24, 0.16, 0.4)
	add_dome_lobe.call(st_r, Vector3(0.22, -0.03, 0.12), 0.29, 0.16, 0.26, 4, 7, Color(0.74, 0.73, 0.67), Color(0.96, 0.94, 0.88), 0.24, 0.18, 1.9)
	var rock_mesh: ArrayMesh = st_r.commit()
	var rock_mat: StandardMaterial3D = StandardMaterial3D.new()
	var rock_src: Material = _mats.get_world_mat("r36_outskirts_cliff_rock", Vector2.ONE, Color.WHITE, false, false)
	if rock_src is ShaderMaterial:
		rock_mat.albedo_texture = (rock_src as ShaderMaterial).get_shader_parameter("albedo_tex") as Texture2D
	elif rock_src is StandardMaterial3D:
		rock_mat.albedo_texture = (rock_src as StandardMaterial3D).albedo_texture
	rock_mat.albedo_color = Color(0.96, 0.94, 0.88)
	rock_mat.roughness = 0.94
	rock_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	rock_mat.vertex_color_use_as_albedo = true
	rock_mat.uv1_scale = Vector3(1.8, 1.8, 1.0)

	# Crossed arched fern/rosemary grass-shrub tufts + pale-gold wildflower tips (cull_disabled, zero mud-blobs)
	var st_s: SurfaceTool = SurfaceTool.new()
	st_s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for bi: int in range(9):
		var ba: float = float(bi) / 9.0 * TAU + (0.28 if (bi % 2 == 1) else 0.0)
		var ring_r: float = 0.06 if bi < 3 else 0.15
		var lean: float = 0.22 if bi < 3 else (0.40 if bi < 6 else 0.52)
		var bh: float = 0.68 if bi < 3 else (0.54 if bi < 6 else 0.40)
		var w0: float = 0.072 if bi < 3 else 0.062
		var dir: Vector3 = Vector3(cos(ba), 0.0, sin(ba))
		var side: Vector3 = Vector3(-sin(ba), 0.0, cos(ba))
		var p_b0: Vector3 = dir * ring_r - side * w0
		var p_b1: Vector3 = dir * ring_r + side * w0
		var p_m0: Vector3 = dir * (ring_r + lean * 0.46) - side * (w0 * 0.52) + Vector3(0.0, bh * 0.55, 0.0)
		var p_m1: Vector3 = dir * (ring_r + lean * 0.46) + side * (w0 * 0.52) + Vector3(0.0, bh * 0.55, 0.0)
		var p_tip: Vector3 = dir * (ring_r + lean) + Vector3(0.0, bh, 0.0)
		var bn: Vector3 = (dir * 0.30 + Vector3.UP).lerp(Vector3.UP, 0.72).normalized()
		var cb: Color = Color(0.56, 0.72, 0.34)
		var cm: Color = Color(0.84, 0.94, 0.48)
		var ct: Color = Color(1.00, 1.02, 0.66) if (bi % 3 != 0) else Color(1.10, 1.02, 0.68)
		st_s.set_color(cb); st_s.set_normal(bn); st_s.set_uv(Vector2(0.0, 1.0)); st_s.add_vertex(p_b0)
		st_s.set_color(cb); st_s.set_normal(bn); st_s.set_uv(Vector2(1.0, 1.0)); st_s.add_vertex(p_b1)
		st_s.set_color(cm); st_s.set_normal(bn); st_s.set_uv(Vector2(0.8, 0.5)); st_s.add_vertex(p_m1)
		st_s.set_color(cb); st_s.set_normal(bn); st_s.set_uv(Vector2(0.0, 1.0)); st_s.add_vertex(p_b0)
		st_s.set_color(cm); st_s.set_normal(bn); st_s.set_uv(Vector2(0.8, 0.5)); st_s.add_vertex(p_m1)
		st_s.set_color(cm); st_s.set_normal(bn); st_s.set_uv(Vector2(0.2, 0.5)); st_s.add_vertex(p_m0)
		st_s.set_color(cm); st_s.set_normal(bn); st_s.set_uv(Vector2(0.2, 0.5)); st_s.add_vertex(p_m0)
		st_s.set_color(cm); st_s.set_normal(bn); st_s.set_uv(Vector2(0.8, 0.5)); st_s.add_vertex(p_m1)
		st_s.set_color(ct); st_s.set_normal(Vector3.UP); st_s.set_uv(Vector2(0.5, 0.0)); st_s.add_vertex(p_tip)
	var shrub_mesh: ArrayMesh = st_s.commit()
	var shrub_mat: StandardMaterial3D = StandardMaterial3D.new()
	shrub_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	shrub_mat.albedo_color = Color(0.84, 0.88, 0.74)
	shrub_mat.roughness = 0.90
	shrub_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	shrub_mat.vertex_color_use_as_albedo = true

	# Slender curved tapered green grass tufts & small warm wildflower buds
	var st_f: SurfaceTool = SurfaceTool.new()
	st_f.begin(Mesh.PRIMITIVE_TRIANGLES)
	for bi: int in range(5):
		var byaw: float = float(bi) / 5.0 * TAU + 0.22
		var dir_xz := Vector3(cos(byaw), 0.0, sin(byaw))
		var side := Vector3(-dir_xz.z, 0.0, dir_xz.x)
		var base_c: Vector3 = dir_xz * 0.06
		var lean: float = 0.18 + 0.03 * float(bi % 2)
		var h_b: float = 0.42 + 0.08 * float(bi % 3)
		var p_b0: Vector3 = base_c - side * 0.032
		var p_b1: Vector3 = base_c + side * 0.032
		var p_m0: Vector3 = base_c + dir_xz * (lean * 0.45) - side * 0.018 + Vector3(0.0, h_b * 0.52, 0.0)
		var p_m1: Vector3 = base_c + dir_xz * (lean * 0.45) + side * 0.018 + Vector3(0.0, h_b * 0.52, 0.0)
		var p_tip: Vector3 = base_c + dir_xz * lean + Vector3(0.0, h_b, 0.0)
		var cb := Color(0.24, 0.40, 0.14)
		var cm := Color(0.46, 0.66, 0.26)
		var ct := Color(0.68, 0.84, 0.38)
		var bn := Vector3.UP
		var uv_b0 := Vector2(0.0, 1.0)
		var uv_b1 := Vector2(1.0, 1.0)
		var uv_m0 := Vector2(0.2, 0.48)
		var uv_m1 := Vector2(0.8, 0.48)
		var uv_tip := Vector2(0.5, 0.0)
		st_f.set_color(cb); st_f.set_normal(bn); st_f.set_uv(uv_b0);  st_f.add_vertex(p_b0)
		st_f.set_color(cm); st_f.set_normal(bn); st_f.set_uv(uv_m0);  st_f.add_vertex(p_m0)
		st_f.set_color(cm); st_f.set_normal(bn); st_f.set_uv(uv_m1);  st_f.add_vertex(p_m1)
		st_f.set_color(cb); st_f.set_normal(bn); st_f.set_uv(uv_b0);  st_f.add_vertex(p_b0)
		st_f.set_color(cm); st_f.set_normal(bn); st_f.set_uv(uv_m1);  st_f.add_vertex(p_m1)
		st_f.set_color(cb); st_f.set_normal(bn); st_f.set_uv(uv_b1);  st_f.add_vertex(p_b1)
		st_f.set_color(cm); st_f.set_normal(bn); st_f.set_uv(uv_m0);  st_f.add_vertex(p_m0)
		st_f.set_color(ct); st_f.set_normal(bn); st_f.set_uv(uv_tip); st_f.add_vertex(p_tip)
		st_f.set_color(cm); st_f.set_normal(bn); st_f.set_uv(uv_m1);  st_f.add_vertex(p_m1)
		if bi < 2:
			add_dome_lobe.call(
				st_f, p_tip + Vector3(0.0, -0.02, 0.0), 0.068, 0.050, 0.068,
				2, 5, Color(1.00, 0.72, 0.24), Color(1.18, 0.94, 0.44), 0.75, 0.08, 0.0
			)
	var flower_mesh: ArrayMesh = st_f.commit()
	var flower_mat: StandardMaterial3D = StandardMaterial3D.new()
	flower_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	flower_mat.albedo_color = Color(0.84, 0.92, 0.72)
	flower_mat.roughness = 0.90
	flower_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	flower_mat.vertex_color_use_as_albedo = true

	var bush_pal: Array[Color] = [
		Color(0.68, 0.80, 0.52, 1.0),
		Color(0.76, 0.84, 0.56, 1.0),
		Color(0.62, 0.74, 0.48, 1.0),
	]
	var flower_pal: Array[Color] = [
		Color(0.68, 0.80, 0.46, 1.0),
		Color(0.58, 0.74, 0.40, 1.0),
		Color(0.76, 0.82, 0.50, 1.0),
	]
	var rock_pal: Array[Color] = [
		Color(0.88, 0.84, 0.76, 1.0),
		Color(0.82, 0.83, 0.74, 1.0),
		Color(0.85, 0.81, 0.74, 1.0),
	]
	var specs: Array[Array] = [
		[prefix + "_Rocks", rock_mesh, rock_mat, rock_n, 0.44, 0.92, 0.32, 0.62, 82.0, "rock"],
		[prefix + "_Shrubs", shrub_mesh, shrub_mat, bush_n, 0.76, 1.18, 0.62, 1.02, 86.0, "bush"],
		[prefix + "_Flowers", flower_mesh, flower_mat, flower_n, 0.68, 1.14, 0.62, 1.08, 80.0, "flower"],
	]
	for sp: Array in specs:
		var count_n: int = int(sp[3])
		var kind_tag: String = str(sp[9])
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.instance_count = count_n
		mm.mesh = sp[1] as Mesh
		for ii: int in range(count_n):
			var rc: Array = rects[rng.randi() % rects.size()] as Array
			var rx: float = rng.randf_range(float(rc[0]), float(rc[1]))
			var rz: float = rng.randf_range(float(rc[2]), float(rc[3]))
			var bs: Basis = Basis(Vector3.UP, rng.randf_range(0.0, TAU))
			var sxz: float = rng.randf_range(float(sp[4]), float(sp[5]))
			var sy: float = rng.randf_range(float(sp[6]), float(sp[7]))
			mm.set_instance_transform(ii, Transform3D(bs.scaled(Vector3(sxz, sy, sxz)), Vector3(rx, floor_y, rz)))
			if kind_tag == "flower":
				mm.set_instance_color(ii, flower_pal[ii % flower_pal.size()])
			elif kind_tag == "bush":
				mm.set_instance_color(ii, bush_pal[ii % bush_pal.size()])
			else:
				mm.set_instance_color(ii, rock_pal[ii % rock_pal.size()])
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = str(sp[0])
		mmi.multimesh = mm
		mmi.material_override = sp[2] as Material
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		mmi.visibility_range_end = float(sp[8])
		mmi.visibility_range_end_margin = 4.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		parent.add_child(mmi)
		_mats.mark_no_batch(mmi)


func _add_road_cliff_box(
	parent: Node3D, node_name: String,
	x0: float, x1: float, z0: float, z1: float, y_bot: float, y_top: float,
	tex_key: String, tile_m: float = 3.8, tint: Color = Color.WHITE
) -> MeshInstance3D:
	var cap_bot: float = y_top - 0.50
	var top_mi: MeshInstance3D = _add_box_slab(parent, node_name + "_Deck", x0, x1, z0, z1, cap_bot, y_top, tex_key, tile_m, tint, LAYER_WALKABLE)
	if cap_bot - y_bot > 0.30:
		_add_box_slab(
			parent, node_name + "_CliffUnder",
			minf(x0, x1) + 0.04, maxf(x0, x1) - 0.04,
			minf(z0, z1) + 0.04, maxf(z0, z1) - 0.04,
			y_bot, cap_bot - 0.04,
			"r36_outskirts_cliff_rock", 5.0, Color(0.85, 0.87, 0.84), LAYER_SOLID
		)
	return top_mi


func _add_circle_to_z_north_filler(
	parent: Node3D, node_name: String,
	x_min: float, x_max: float, r_circle: float, z_north: float, segs: int,
	y_top: float, y_bot: float, tex_key: String, tint: Color
) -> void:
	for si: int in range(segs):
		var xa: float = lerpf(x_min, x_max, float(si) / float(segs))
		var xb: float = lerpf(x_min, x_max, float(si + 1) / float(segs))
		var za_s: float = -sqrt(maxf(0.0, r_circle * r_circle - xa * xa))
		var zb_s: float = -sqrt(maxf(0.0, r_circle * r_circle - xb * xb))
		if z_north >= za_s - 0.04 or z_north >= zb_s - 0.04:
			continue
		var pts: Array[Vector3] = [
			Vector3(xa, y_bot, z_north), Vector3(xb, y_bot, z_north),
			Vector3(xb, y_top, z_north), Vector3(xa, y_top, z_north),
			Vector3(xa, y_bot, za_s), Vector3(xb, y_bot, zb_s),
			Vector3(xb, y_top, zb_s), Vector3(xa, y_top, za_s),
		]
		var nc_mi: MeshInstance3D = _build_convex_prism(parent, "%s_%d_Deck" % [node_name, si], pts, tex_key, 4.8, tint, LAYER_WALKABLE | LAYER_SOLID)
		if nc_mi != null and tex_key == "grass_terrace_wheat":
			_mats.mark_no_batch(nc_mi)
			nc_mi.material_override = _get_r41_terrain_mat(Vector4(0.0, -90.0, 0.0, -160.0), 5.6, 1.0)


func _build_convex_prism(
	parent: Node3D, node_name: String, pts: Array[Vector3],
	tex_key: String, tile_m: float, tint: Color, col_layer: int
) -> MeshInstance3D:
	var center: Vector3 = Vector3.ZERO
	for pt: Vector3 in pts:
		center += pt
	if not pts.is_empty():
		center /= float(pts.size())
	var local_pts: Array[Vector3] = []
	for pt: Vector3 in pts:
		local_pts.append(pt - center)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var safe_tile: float = maxf(0.25, tile_m)
	var faces: Array[Array] = [
		[pts[5], pts[6], pts[2], pts[1]],
		[pts[0], pts[3], pts[7], pts[4]],
		[pts[3], pts[2], pts[6], pts[7]],
		[pts[4], pts[5], pts[1], pts[0]],
		[pts[4], pts[7], pts[6], pts[5]],
		[pts[1], pts[2], pts[3], pts[0]],
	]
	for f: Array in faces:
		var p0: Vector3 = f[0] as Vector3
		var p1: Vector3 = f[1] as Vector3
		var p2: Vector3 = f[2] as Vector3
		var p3: Vector3 = f[3] as Vector3
		var nrm: Vector3 = (p2 - p0).cross(p1 - p0)
		if nrm.length_squared() < 1e-8:
			continue
		nrm = nrm.normalized()
		var uv0: Vector2
		var uv1: Vector2
		var uv2: Vector2
		var uv3: Vector2
		if absf(nrm.y) >= 0.72:
			uv0 = Vector2(p0.x / safe_tile, p0.z / safe_tile)
			uv1 = Vector2(p1.x / safe_tile, p1.z / safe_tile)
			uv2 = Vector2(p2.x / safe_tile, p2.z / safe_tile)
			uv3 = Vector2(p3.x / safe_tile, p3.z / safe_tile)
		elif absf(nrm.x) >= 0.72:
			uv0 = Vector2(p0.z / safe_tile, -p0.y / safe_tile)
			uv1 = Vector2(p1.z / safe_tile, -p1.y / safe_tile)
			uv2 = Vector2(p2.z / safe_tile, -p2.y / safe_tile)
			uv3 = Vector2(p3.z / safe_tile, -p3.y / safe_tile)
		else:
			uv0 = Vector2(p0.x / safe_tile, -p0.y / safe_tile)
			uv1 = Vector2(p1.x / safe_tile, -p1.y / safe_tile)
			uv2 = Vector2(p2.x / safe_tile, -p2.y / safe_tile)
			uv3 = Vector2(p3.x / safe_tile, -p3.y / safe_tile)
		_mats._emit_quad_uv(st, p0 - center, p1 - center, p2 - center, p3 - center, nrm, uv0, uv1, uv2, uv3)

	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	if mesh != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, _mats.get_world_mat(tex_key, Vector2.ONE, tint, false, false))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = center
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	_mats._register_mesh_for_batch(mi, true)
	if col_layer != 0:
		var sb: StaticBody3D = StaticBody3D.new()
		sb.name = node_name + "_Col"
		sb.collision_layer = col_layer
		sb.collision_mask = 0
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.name = "Shape"
		var shp: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
		shp.points = PackedVector3Array(local_pts)
		cs.shape = shp
		sb.add_child(cs)
		mi.add_child(sb)
		_mats._register_collider_for_batch(sb, true)
	return mi


func _add_water_quad(parent: Node3D, wname: String, pos: Vector3, sz: Vector2) -> void:
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = sz
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = wname
	mi.mesh = pm
	mi.position = pos
	mi.material_override = _mats.get_emerald_water_mat(false, Vector2(0.0, 1.0), 16.0, 0.08, 0.90)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(mi)
	_mats.mark_no_batch(mi)


func _build_world_triumphal_gate_node(
	parent: Node3D, gname: String, pos: Vector3, yaw_deg: float, clear_span_w: float, banner_theme: String,
	compact_pillars: bool = false
) -> void:
	var g: Node3D = Node3D.new()
	g.name = gname
	g.position = pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)

	var half_span: float = clear_span_w * 0.5
	var tower_x: float = half_span + 2.85

	if compact_pillars:
		# Twin sculpted stone watch-pillars & glowing iron braziers (<= 4.95m tall so 100% fits below cam05 top border!)
		for sgn: float in [-1.0, 1.0]:
			var ttag: String = "W" if sgn < 0.0 else "E"
			var tx: float = sgn * tower_x
			_mats.add_solid_cylinder(g, "TowerPlinth_%s" % ttag, Vector3(tx, -0.04, 0.0), 2.45, 0.72, "curb_stone", 12, 2.8, Color.WHITE, LAYER_SOLID, true)
			_mats.add_solid_cylinder(g, "TowerShaft_%s" % ttag, Vector3(tx, 0.68, 0.0), 2.02, 2.90, "stone_foundation", 12, 3.2, Color(0.95, 0.94, 0.90), LAYER_SOLID, true)
			_mats.add_solid_cylinder(g, "TowerCorbel_%s" % ttag, Vector3(tx, 3.58, 0.0), 2.28, 0.34, "curb_stone", 12, 2.6, Color(0.98, 0.95, 0.90), LAYER_SOLID, true)
			for mi: int in range(6):
				var ma: float = float(mi) * TAU / 6.0
				_mats.add_solid_prop_box(
					g, "TowerMerlon_%s_%d" % [ttag, mi],
					Vector3(tx + cos(ma) * 1.92, 4.18, sin(ma) * 1.92),
					Vector3(0.62, 0.52, 0.42), Vector3(0.0, -rad_to_deg(ma) + 90.0, 0.0),
					"stone_foundation", 1.8, Color.WHITE, LAYER_SOLID, true
				)
			var cb: int = g.get_child_count()
			BuildingKitR30.add_pennant_banner(g, _mats, "TowerBannerF_%s" % ttag, Vector3(tx, 2.55, 2.12), 0.88, 1.85, 0.0, banner_theme, true)
			BuildingKitR30.add_pennant_banner(g, _mats, "TowerBannerB_%s" % ttag, Vector3(tx, 2.55, -2.12), 0.88, 1.85, 180.0, banner_theme, true)
			for ci: int in range(cb, g.get_child_count()):
				_rename_prefix(g.get_child(ci), "Banner_")
			var lpos: Vector3 = Vector3(sgn * (half_span + 0.15), 2.65, 1.15)
			var cl: int = g.get_child_count()
			Prop3DLibrary.add_3d_lantern(g, _mats, "GateLantern_%s" % ttag, lpos, 0.48, 0.58, 1.65, true)
			for ci: int in range(cl, g.get_child_count()):
				_rename_prefix(g.get_child(ci), "Lantern_")
			var gl: OmniLight3D = OmniLight3D.new()
			gl.name = "GateLight_%s" % ttag
			gl.position = lpos + Vector3(0.0, 0.35, 0.0)
			gl.light_color = Color("#FFD288")
			gl.light_energy = 1.75
			gl.omni_range = 14.5
			gl.shadow_enabled = false
			g.add_child(gl)
			_register_light(gl, true, 0.07, sgn * 0.9)
			_add_stone_brazier_stand(g, "GatePillarBrazier_%s" % ttag, Vector3(sgn * (half_span + 0.25), 0.025, 2.10), 0.5 + sgn * 0.4)
		_record_audit("world_gate_" + gname.to_lower(), "landmark", pos, Vector3(clear_span_w + 6.0, 4.8, 4.5), pos.y, g)
		return

	for sgn: float in [-1.0, 1.0]:
		var ttag: String = "W" if sgn < 0.0 else "E"
		var tx: float = sgn * tower_x
		_mats.add_solid_cylinder(g, "TowerPlinth_%s" % ttag, Vector3(tx, -0.04, 0.0), 2.75, 1.08, "curb_stone", 12, 3.0, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_cylinder(g, "TowerShaft_%s" % ttag, Vector3(tx, 1.04, 0.0), 2.35, 8.20, "stone_foundation", 12, 3.6, Color(0.95, 0.94, 0.90), LAYER_SOLID, true)
		_mats.add_solid_cylinder(g, "TowerCorbel_%s" % ttag, Vector3(tx, 9.24, 0.0), 2.65, 0.58, "curb_stone", 12, 2.8, Color(0.98, 0.95, 0.90), LAYER_SOLID, true)
		for mi: int in range(8):
			var ma: float = float(mi) * TAU / 8.0
			_mats.add_solid_prop_box(
				g, "TowerMerlon_%s_%d" % [ttag, mi],
				Vector3(tx + cos(ma) * 2.30, 10.16, sin(ma) * 2.30),
				Vector3(0.66, 0.72, 0.44), Vector3(0.0, -rad_to_deg(ma) + 90.0, 0.0),
				"stone_foundation", 1.8, Color.WHITE, LAYER_SOLID, true
			)
		var ct: int = g.get_child_count()
		Prop3DLibrary.add_3d_conical_turret(g, _mats, "TowerRoof_%s" % ttag, Vector3(tx, 9.84, 0.0), Vector3(1.16, 1.06, 1.16), 22.5, "roof_slate_blue" if banner_theme == "teal_festival" else "roof_terracotta", Color.WHITE)
		for ci: int in range(ct, g.get_child_count()):
			_rename_prefix(g.get_child(ci), "Roof_")
		_mats.add_solid_prop_box(g, "Pier_%s" % ttag, Vector3(sgn * (half_span + 0.55), 3.30, 0.0), Vector3(1.05, 6.72, 2.50), Vector3.ZERO, "curb_stone", 2.8, Color(0.96, 0.94, 0.89), LAYER_SOLID, true)
		var cb: int = g.get_child_count()
		BuildingKitR30.add_pennant_banner(g, _mats, "TowerBannerF_%s" % ttag, Vector3(tx, 5.10, 2.48), 0.92, 2.20, 0.0, banner_theme, true)
		BuildingKitR30.add_pennant_banner(g, _mats, "TowerBannerB_%s" % ttag, Vector3(tx, 5.10, -2.48), 0.92, 2.20, 180.0, banner_theme, true)
		for ci: int in range(cb, g.get_child_count()):
			_rename_prefix(g.get_child(ci), "Banner_")
		var lpos: Vector3 = Vector3(sgn * (half_span - 0.12), 4.10, 1.38)
		var cl: int = g.get_child_count()
		Prop3DLibrary.add_3d_lantern(g, _mats, "GateLantern_%s" % ttag, lpos, 0.48, 0.58, 1.65, true)
		for ci: int in range(cl, g.get_child_count()):
			_rename_prefix(g.get_child(ci), "Lantern_")
		var gl: OmniLight3D = OmniLight3D.new()
		gl.name = "GateLight_%s" % ttag
		gl.position = lpos + Vector3(0.0, 0.35, 0.0)
		gl.light_color = Color("#FFD288")
		gl.light_energy = 1.70
		gl.omni_range = 14.5
		gl.shadow_enabled = false
		g.add_child(gl)
		_register_light(gl, true, 0.07, sgn * 0.9)

	# Elevated Stone Archway Lintel & Battlement Crest (>= 6.7m above road -> 0 walk interference!)
	var lintel_w: float = clear_span_w + 3.20
	_mats.add_solid_prop_box(g, "GateLintel", Vector3(0.0, 7.65, 0.0), Vector3(lintel_w, 1.96, 2.60), Vector3.ZERO, "stone_foundation", 3.6, Color(0.96, 0.94, 0.90), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "GateCornice", Vector3(0.0, 8.79, 0.0), Vector3(lintel_w + 0.40, 0.32, 2.94), Vector3.ZERO, "curb_stone", 3.2, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "GateKeystone", Vector3(0.0, 7.20, 1.42), Vector3(1.50, 1.25, 0.34), Vector3.ZERO, "curb_stone", 1.8, Color(1.0, 0.95, 0.85), LAYER_SOLID, true)
	for gmi: int in range(7):
		var gx: float = lerpf(-half_span * 0.85, half_span * 0.85, float(gmi) / 6.0)
		_mats.add_solid_prop_box(g, "GateCrestMerlonF_%d" % gmi, Vector3(gx, 9.29, 1.15), Vector3(0.84, 0.68, 0.42), Vector3.ZERO, "stone_foundation", 1.8, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(g, "GateCrestMerlonB_%d" % gmi, Vector3(gx, 9.29, -1.15), Vector3(0.84, 0.68, 0.42), Vector3.ZERO, "stone_foundation", 1.8, Color.WHITE, LAYER_SOLID, true)

	_add_hanging_windbell(g, gname + "_BellW", Vector3(-half_span + 1.45, 6.72, 0.0), 0.8, 0.88)
	_add_hanging_windbell(g, gname + "_BellE", Vector3( half_span - 1.45, 6.72, 0.0), 1.7, 0.88)
	_record_audit("world_gate_" + gname.to_lower(), "landmark", pos, Vector3(lintel_w, 11.5, 4.5), pos.y, g)


func _add_high_road_banner_arch_z(
	parent: Node3D, aname: String, pos: Vector3, half_span_x: float, clear_h: float, banner_theme: String
) -> void:
	var g: Node3D = Node3D.new()
	g.name = aname
	g.position = pos
	parent.add_child(g)
	for sgn: float in [-1.0, 1.0]:
		var tag: String = "W" if sgn < 0.0 else "E"
		var px: float = sgn * half_span_x
		_mats.add_solid_prop_box(g, "ArchPlinth_%s" % tag, Vector3(px, 0.28, 0.0), Vector3(1.15, 0.60, 1.15), Vector3.ZERO, "curb_stone", 2.0, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(g, "ArchPillar_%s" % tag, Vector3(px, 0.58 + clear_h * 0.5, 0.0), Vector3(0.82, clear_h, 0.82), Vector3.ZERO, "stone_foundation", 2.8, Color(0.95, 0.93, 0.89), LAYER_SOLID, true)
		_mats.add_solid_prop_box(g, "ArchCap_%s" % tag, Vector3(px, clear_h + 0.72, 0.0), Vector3(1.10, 0.30, 1.10), Vector3.ZERO, "curb_stone", 2.0, Color.WHITE, LAYER_SOLID, true)
		var cb: int = g.get_child_count()
		BuildingKitR30.add_pennant_banner(g, _mats, "ArchBanner_%s" % tag, Vector3(px - sgn * 0.56, clear_h - 1.15, 0.0), 0.74, 1.85, 0.0, banner_theme, true)
		for ci: int in range(cb, g.get_child_count()):
			_rename_prefix(g.get_child(ci), "Banner_")
	_mats.add_solid_prop_box(g, "ArchBeam", Vector3(0.0, clear_h + 1.12, 0.0), Vector3(half_span_x * 2.0 + 1.40, 0.52, 0.86), Vector3.ZERO, "timber_beam_dark", 2.8, Color.WHITE, LAYER_SOLID, true)
	# Sculpted wrought-iron & amber glass hanging lantern on iron chain links (replaces crude orange box under beam in cam04)
	var iron_col := Color(0.24, 0.22, 0.21)
	_mats.add_solid_prop_box(g, "ArchChainAnchor", Vector3(0.0, clear_h + 0.84, 0.0), Vector3(0.14, 0.08, 0.14), Vector3.ZERO, "timber_beam_dark", 1.0, iron_col, 0, true).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for lki: int in range(3):
		var ly: float = clear_h + 0.72 - float(lki) * 0.14
		var rot_y: float = 45.0 if (lki % 2 == 1) else 0.0
		_mats.add_solid_prop_box(g, "ArchChainLink_%d" % lki, Vector3(0.0, ly, 0.0), Vector3(0.055, 0.16, 0.045), Vector3(0.0, rot_y, 0.0), "timber_beam_dark", 1.0, iron_col, 0, true).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cl_c: int = g.get_child_count()
	Prop3DLibrary.add_3d_lantern(g, _mats, aname + "_Lantern", Vector3(0.0, clear_h - 0.16, 0.0), 0.54, 0.66, 1.45, true)
	for ci: int in range(cl_c, g.get_child_count()):
		_rename_prefix(g.get_child(ci), "Lantern_")


func _add_hanging_windbell(parent: Node3D, bname: String, pivot_pos: Vector3, phase: float, scale_f: float = 1.0) -> void:
	var piv: Node3D = Node3D.new()
	piv.name = bname
	piv.position = pivot_pos
	piv.scale = Vector3.ONE * scale_f
	piv.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(piv)
	_mats.mark_no_batch(piv)
	_mats.add_solid_prop_box(piv, "IronHangRing", Vector3(0.0, 0.02, 0.0), Vector3(0.09, 0.14, 0.09), Vector3.ZERO, "timber_beam_dark", 1.0, Color(0.24, 0.22, 0.20), 0, false).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mats.add_solid_cylinder(piv, "Cord", Vector3(0.0, -0.22, 0.0), 0.032, 0.44, "timber_beam_dark", 6, 1.0, Color(0.26, 0.24, 0.22), 0, false)
	_mats.add_solid_cylinder(piv, "BellCap", Vector3(0.0, -0.58, 0.0), 0.24, 0.28, "plaster_warm_ochre", 10, 1.2, Color(0.95, 0.80, 0.42), 0, false)
	_mats.add_solid_prop_box(piv, "Vane", Vector3(0.0, -0.92, 0.0), Vector3(0.14, 0.26, 0.03), Vector3.ZERO, "plaster_warm_ochre", 1.0, Color(0.80, 0.62, 0.34), 0, false)
	_windbell_pivots.append({"node": piv, "phase": phase})


func _build_wayside_pavilion(parent: Node3D, pname: String, pos: Vector3, yaw_deg: float, roof_tex: String, is_stone: bool) -> void:
	var g: Node3D = Node3D.new()
	g.name = pname
	g.position = pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	_mats.add_solid_prop_box(g, "PavilionBase", Vector3(0.0, 0.14, 0.0), Vector3(6.20, 0.32, 5.40), Vector3.ZERO, "curb_stone" if is_stone else "wood_planks_oak", 3.2, Color(0.96, 0.94, 0.89), LAYER_WALKABLE | LAYER_SOLID, true)
	for sx: float in [-2.55, 2.55]:
		for sz: float in [-2.15, 2.15]:
			_mats.add_solid_prop_box(g, "Post_%.0f_%.0f" % [sx, sz], Vector3(sx, 1.80, sz), Vector3(0.32, 3.10, 0.32), Vector3.ZERO, "stone_foundation" if is_stone else "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID, true)
	_mats.add_sloped_roof(g, "PavilionRoof", Vector3(0.0, 3.30, 0.0), 6.90, 6.10, 1.75, 0.0, roof_tex, 2.6, Color.WHITE, true, false, "plaster_timber_cream", true)
	_mats.add_solid_prop_box(g, "TableTop", Vector3(0.0, 0.92, 0.0), Vector3(1.80, 0.14, 1.15), Vector3.ZERO, "wood_oak_furniture", 1.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "TablePedestal", Vector3(0.0, 0.56, 0.0), Vector3(0.90, 0.62, 0.55), Vector3.ZERO, "timber_beam_dark", 1.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "BenchN", Vector3(0.0, 0.52, -1.25), Vector3(2.20, 0.24, 0.50), Vector3.ZERO, "wood_oak_furniture", 1.8, Color.WHITE, LAYER_SOLID, true)
	var cl: int = g.get_child_count()
	Prop3DLibrary.add_3d_lantern(g, _mats, "PavilionLantern", Vector3(0.0, 2.65, 0.0), 0.42, 0.50, 1.50, true)
	for ci: int in range(cl, g.get_child_count()):
		_rename_prefix(g.get_child(ci), "Lantern_")
	var ol: OmniLight3D = OmniLight3D.new()
	ol.name = "PavilionLight"
	ol.position = Vector3(0.0, 2.95, 0.0)
	ol.light_color = Color("#FFD48C")
	ol.light_energy = 1.65
	ol.omni_range = 12.5
	ol.shadow_enabled = false
	g.add_child(ol)
	_register_light(ol, true, 0.07, pos.x * 0.05)
	_record_audit(pname.to_lower(), "prop", pos, Vector3(6.4, 4.9, 5.6), pos.y, g)


func _build_merchant_rest_camp(parent: Node3D, cname: String, pos: Vector3, yaw_deg: float) -> void:
	var g: Node3D = Node3D.new()
	g.name = cname
	g.position = pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	_add_merchant_cart(g, cname + "_Wagon", Vector3(-3.2, 0.0, -1.0), 22.0)
	# Trade tent awning + poles
	_mats.add_solid_prop_box(g, "TentRoof", Vector3(2.4, 2.55, -0.4), Vector3(4.20, 0.20, 3.40), Vector3(-12.0, 0.0, 0.0), "awning_red_cream", 2.2, Color.WHITE, LAYER_SOLID, true)
	for px: float in [0.55, 4.25]:
		for pz: float in [-1.85, 1.05]:
			_mats.add_solid_cylinder(g, "TentPole_%.0f_%.0f" % [px * 10.0, pz * 10.0], Vector3(px, -0.02, pz), 0.09, 2.65, "timber_beam_dark", 6, 1.6, Color.WHITE, LAYER_SOLID, true)
	_add_stone_brazier_stand(g, cname + "_Campfire", Vector3(2.8, 0.0, 2.1), 0.5)
	_add_fruit_orchard_crates(g, cname + "_Goods", Vector3(2.6, 0.0, -0.4))
	_record_audit(cname.to_lower(), "prop", pos, Vector3(9.0, 3.2, 7.0), pos.y, g)


func _build_lumberjack_camp(parent: Node3D, lname: String, pos: Vector3) -> void:
	var g: Node3D = Node3D.new()
	g.name = lname
	g.position = pos
	parent.add_child(g)
	# Stacked timber logs pyramid (3 bottom + 2 top)
	for li: int in range(3):
		var lx: float = -1.2 + float(li) * 0.58
		_mats.add_solid_prop_box(g, "LogBot_%d" % li, Vector3(lx, 0.28, 0.0), Vector3(0.52, 0.52, 4.20), Vector3.ZERO, "timber_beam_dark", 2.0, Color(0.92, 0.84, 0.72), LAYER_SOLID, true)
	for ui: int in range(2):
		var ux: float = -0.9 + float(ui) * 0.58
		_mats.add_solid_prop_box(g, "LogTop_%d" % ui, Vector3(ux, 0.76, 0.0), Vector3(0.50, 0.50, 4.10), Vector3.ZERO, "timber_beam_dark", 2.0, Color(0.96, 0.88, 0.76), LAYER_SOLID, true)
	# Carpenter sawbench & barrel
	_mats.add_solid_prop_box(g, "SawBench", Vector3(2.8, 0.76, 0.8), Vector3(2.20, 0.16, 0.90), Vector3.ZERO, "wood_planks_oak", 1.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "BenchLegL", Vector3(2.0, 0.36, 0.8), Vector3(0.22, 0.72, 0.75), Vector3.ZERO, "timber_beam_dark", 1.5, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "BenchLegR", Vector3(3.6, 0.36, 0.8), Vector3(0.22, 0.72, 0.75), Vector3.ZERO, "timber_beam_dark", 1.5, Color.WHITE, LAYER_SOLID, true)
	_add_merchant_cart(g, lname + "_LogCart", Vector3(-3.8, 0.0, 1.8), 35.0)
	_add_stone_brazier_stand(g, lname + "_Brazier", Vector3(1.6, 0.0, -2.2), 1.3)
	_record_audit(lname.to_lower(), "prop", pos, Vector3(9.5, 2.2, 6.2), pos.y, g)


func _build_south_bay_fishmonger_stall(parent: Node3D, sname: String, pos: Vector3) -> void:
	var g: Node3D = Node3D.new()
	g.name = sname
	g.position = pos
	parent.add_child(g)
	# Grounded cleanly at (-58.8, 3.60, 217.5) in open S2 Fishing Village plaza (poles clear of counter & awning!)
	_mats.add_solid_prop_box(g, "StallCounter", Vector3(0.0, 0.46, 0.0), Vector3(2.10, 0.92, 1.15), Vector3.ZERO, "wood_oak_furniture", 2.0, Color(0.98, 0.94, 0.88), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "IceTray", Vector3(0.0, 1.02, -0.05), Vector3(1.86, 0.14, 0.86), Vector3.ZERO, "curb_stone", 1.6, Color(0.86, 0.95, 1.0), LAYER_SOLID, true)
	for px: float in [-1.14, 1.14]:
		for pz: float in [-0.66, 0.66]:
			_mats.add_solid_cylinder(g, "AwningPole_%.0f_%.0f" % [px * 10.0, pz * 10.0], Vector3(px, 0.0, pz), 0.07, 2.28, "timber_beam_dark", 6, 1.5, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "StallAwning", Vector3(0.0, 2.58, 0.0), Vector3(2.64, 0.16, 1.66), Vector3(12.0, 0.0, 0.0), "awning_teal_gold", 2.0, Color.WHITE, LAYER_SOLID, true)
	var cf: int = g.get_child_count()
	var stall_barrel: Node3D = Prop3DLibrary.add_3d_fish_barrel(g, _mats, "StallFishBarrel", Vector3(0.95, 0.0, -1.05), 0.72, 22.0, true)
	for ci: int in range(cf, g.get_child_count()):
		_rename_prefix(g.get_child(ci), "Fish_")
	_add_barrel_cylinder_col(stall_barrel, "StallFishBarrel_SolidCol", 0.38, 0.82)
	_record_audit("south_bay_fishmonger_stall", "prop", pos, Vector3(2.7, 2.7, 1.8), pos.y, g)


func _add_road_lantern_post(
	parent: Node3D, lname: String, base_pos: Vector3, yaw_deg: float,
	add_light: bool, energy: float, range_m: float, phase: float
) -> void:
	var g: Node3D = Node3D.new()
	g.name = lname
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	_mats.add_solid_prop_box(g, "Plinth", Vector3(0.0, 0.28, 0.0), Vector3(0.46, 0.56, 0.46), Vector3.ZERO, "stone_foundation", 2.0, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "Post", Vector3(0.0, 0.50, 0.0), 0.11, 2.55, "timber_beam_dark", 8, 2.0, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "Arm", Vector3(0.0, 2.98, 0.16), Vector3(0.14, 0.14, 0.52), Vector3.ZERO, "timber_beam_dark", 1.5, Color.WHITE, LAYER_SOLID, true)
	var cl: int = g.get_child_count()
	Prop3DLibrary.add_3d_lantern(g, _mats, "Lantern3D", Vector3(0.0, 2.38, 0.34), 0.46, 0.56, 1.45, true)
	for ci: int in range(cl, g.get_child_count()):
		_rename_prefix(g.get_child(ci), "Lantern_")
	if add_light:
		var ol: OmniLight3D = OmniLight3D.new()
		ol.name = "LampLight"
		ol.position = Vector3(0.0, 2.66, 0.34)
		ol.light_color = Color("#FFD288")
		ol.light_energy = energy
		ol.omni_range = range_m
		ol.omni_attenuation = 1.25
		ol.shadow_enabled = false
		g.add_child(ol)
		_register_light(ol, true, 0.07, phase)
	_record_audit(lname.to_lower(), "prop", base_pos, Vector3(0.5, 3.1, 0.5), base_pos.y, g)


func _add_wayside_bench(parent: Node3D, bname: String, pos: Vector3, yaw_deg: float) -> void:
	var g: Node3D = Node3D.new()
	g.name = bname
	g.position = pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	# Embedded stone paving pad (-0.05..+0.09m -> 0 ZF2 with grass/road, solidly anchors legs on every terrain)
	_mats.add_solid_prop_box(g, "Pad", Vector3(0.0, 0.02, 0.0), Vector3(2.22, 0.14, 0.94), Vector3.ZERO, "curb_stone", 2.4, Color(0.92, 0.90, 0.85), LAYER_WALKABLE | LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "Seat", Vector3(0.0, 0.52, 0.0), Vector3(1.88, 0.12, 0.58), Vector3.ZERO, "wood_oak_furniture", 1.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "Back", Vector3(0.0, 0.90, -0.24), Vector3(1.88, 0.34, 0.10), Vector3(-8.0, 0.0, 0.0), "wood_oak_furniture", 1.8, Color.WHITE, LAYER_SOLID, true)
	for lx: float in [-0.72, 0.72]:
		var ltag: String = "L" if lx < 0.0 else "R"
		_mats.add_solid_prop_box(g, "Leg_%s" % ltag, Vector3(lx, 0.28, 0.0), Vector3(0.20, 0.44, 0.54), Vector3.ZERO, "timber_beam_dark", 1.4, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(g, "BackPost_%s" % ltag, Vector3(lx, 0.72, -0.22), Vector3(0.12, 0.36, 0.10), Vector3.ZERO, "timber_beam_dark", 1.4, Color.WHITE, LAYER_SOLID, true)
	_record_audit(bname.to_lower(), "prop", pos, Vector3(2.25, 1.15, 0.96), pos.y, g)


func _add_merchant_cart(parent: Node3D, cname: String, pos: Vector3, yaw_deg: float) -> void:
	var g: Node3D = Node3D.new()
	g.name = cname
	g.position = pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	_mats.add_solid_prop_box(g, "CartBed", Vector3(0.0, 0.62, 0.0), Vector3(1.75, 0.22, 2.85), Vector3.ZERO, "wood_planks_oak", 2.0, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "CartSideL", Vector3(-0.81, 1.03, 0.0), Vector3(0.12, 0.54, 2.80), Vector3.ZERO, "wood_oak_furniture", 1.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "CartSideR", Vector3( 0.81, 1.03, 0.0), Vector3(0.12, 0.54, 2.80), Vector3.ZERO, "wood_oak_furniture", 1.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "CartCargo", Vector3(0.0, 1.07, -0.2), Vector3(1.30, 0.62, 1.65), Vector3.ZERO, "market_fruit_crates", 1.8, Color.WHITE, LAYER_SOLID, true)
	for wx: float in [-0.98, 0.98]:
		for wz: float in [-0.85, 0.85]:
			_mats.add_solid_prop_box(g, "Wheel_%.0f_%.0f" % [wx * 10.0, wz * 10.0], Vector3(wx, 0.42, wz), Vector3(0.14, 0.84, 0.84), Vector3.ZERO, "timber_beam_dark", 1.6, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "ShaftL", Vector3(-0.56, 0.48, 2.08), Vector3(0.10, 0.10, 1.25), Vector3(10.0, 0.0, 0.0), "timber_beam_dark", 1.5, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "ShaftR", Vector3( 0.56, 0.48, 2.08), Vector3(0.10, 0.10, 1.25), Vector3(10.0, 0.0, 0.0), "timber_beam_dark", 1.5, Color.WHITE, LAYER_SOLID, true)
	_record_audit(cname.to_lower(), "prop", pos, Vector3(2.1, 1.4, 4.0), pos.y, g)


func _add_hay_cart(parent: Node3D, hname: String, pos: Vector3, yaw_deg: float) -> void:
	var g: Node3D = Node3D.new()
	g.name = hname
	g.position = pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	_mats.add_solid_prop_box(g, "Bed", Vector3(0.0, 0.56, 0.0), Vector3(1.65, 0.20, 2.55), Vector3.ZERO, "wood_planks_oak", 2.0, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "HayBaleA", Vector3(0.0, 1.06, -0.42), Vector3(1.38, 0.72, 1.25), Vector3.ZERO, "grass_terrace_wheat", 2.2, Color(1.25, 1.05, 0.55), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "HayBaleB", Vector3(0.0, 1.06,  0.82), Vector3(1.25, 0.64, 0.85), Vector3(8.0, 12.0, 0.0), "grass_terrace_wheat", 2.0, Color(1.22, 1.02, 0.52), LAYER_SOLID, true)
	for wx: float in [-0.93, 0.93]:
		_mats.add_solid_prop_box(g, "Wheel_%.0f" % (wx * 10.0), Vector3(wx, 0.40, 0.0), Vector3(0.14, 0.80, 0.80), Vector3.ZERO, "timber_beam_dark", 1.5, Color.WHITE, LAYER_SOLID, true)
	_distant_detail_nodes.append(g)
	_record_audit(hname.to_lower(), "prop", pos, Vector3(2.0, 1.5, 2.7), pos.y, g)


func _add_scarecrow_with_wheat(parent: Node3D, sname: String, pos: Vector3, yaw_deg: float) -> void:
	var g: Node3D = Node3D.new()
	g.name = sname
	g.position = pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	_mats.add_solid_cylinder(g, "Stake", Vector3(0.0, -0.04, 0.0), 0.08, 2.15, "timber_beam_dark", 6, 1.5, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "Crossbar", Vector3(0.0, 1.48, 0.0), Vector3(1.45, 0.12, 0.12), Vector3.ZERO, "wood_oak_furniture", 1.5, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "Tunic", Vector3(0.0, 1.25, 0.0), Vector3(0.54, 0.72, 0.34), Vector3.ZERO, "awning_teal_gold", 1.6, Color(0.95, 0.90, 0.76), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "StrawHead", Vector3(0.0, 1.85, 0.0), Vector3(0.34, 0.36, 0.34), Vector3.ZERO, "grass_terrace_wheat", 1.2, Color(1.26, 1.05, 0.52), LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "HatBrim", Vector3(0.0, 2.02, 0.0), 0.38, 0.08, "timber_beam_dark", 8, 1.2, Color(0.84, 0.70, 0.45), LAYER_SOLID, true)
	var cw: int = g.get_child_count()
	Prop3DLibrary.add_3d_wheat_sheaf(g, _mats, "WheatSheaf", Vector3(0.55, 0.0, 0.38), 0.95, 18.0)
	for ci: int in range(cw, g.get_child_count()):
		_rename_prefix(g.get_child(ci), "Wheat_")
	_distant_detail_nodes.append(g)
	_record_audit(sname.to_lower(), "prop", pos, Vector3(1.5, 2.2, 1.0), pos.y, g)


func _add_picnic_stone_table(parent: Node3D, tname: String, pos: Vector3, yaw_deg: float) -> void:
	var g: Node3D = Node3D.new()
	g.name = tname
	g.position = pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	_mats.add_solid_cylinder(g, "TablePedestal", Vector3(0.0, -0.02, 0.0), 0.34, 0.72, "stone_foundation", 8, 1.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "TableTop", Vector3(0.0, 0.70, 0.0), 0.96, 0.14, "curb_stone", 10, 2.0, Color(0.98, 0.95, 0.90), LAYER_SOLID, true)
	for sa: float in [0.0, 120.0, 240.0]:
		var ar: float = deg_to_rad(sa)
		_mats.add_solid_cylinder(g, "Stool_%.0f" % sa, Vector3(cos(ar) * 1.25, -0.02, sin(ar) * 1.25), 0.28, 0.48, "curb_stone", 8, 1.5, Color.WHITE, LAYER_SOLID, true)
	_distant_detail_nodes.append(g)
	_record_audit(tname.to_lower(), "prop", pos, Vector3(2.8, 0.9, 2.8), pos.y, g)


func _add_flower_bed_planter(parent: Node3D, fname: String, pos: Vector3, blossom_tint: Color) -> void:
	var g: Node3D = Node3D.new()
	g.name = fname
	g.position = pos
	parent.add_child(g)
	_mats.add_solid_prop_box(g, "BoxFrame", Vector3(0.0, 0.24, 0.0), Vector3(2.60, 0.48, 1.15), Vector3.ZERO, "curb_stone", 2.0, Color(0.95, 0.92, 0.87), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "Soil", Vector3(0.0, 0.42, 0.0), Vector3(2.30, 0.18, 0.86), Vector3.ZERO, "dirt_path_moss", 1.8, Color(0.75, 0.65, 0.55), LAYER_SOLID, true)
	for sx: float in [-0.65, 0.65]:
		var sn: Node3D = Tree3DLibrary.add_3d_shrub_flowers(g, _mats, "Bloom_%.0f" % (sx * 10.0), Vector3(sx, 0.48, 0.0), 0.78, blossom_tint, sx * 30.0)
		_upgrade_foliage_to_r29_low_sway(sn)
	_distant_detail_nodes.append(g)
	_record_audit(fname.to_lower(), "prop", pos, Vector3(2.6, 1.1, 1.2), pos.y, g)


func _add_barrel_cylinder_col(barrel_node: Node3D, col_name: String, radius_m: float, height_m: float) -> void:
	if barrel_node == null:
		return
	var bcol: StaticBody3D = StaticBody3D.new()
	bcol.name = col_name
	bcol.collision_layer = LAYER_SOLID
	bcol.collision_mask = 0
	bcol.position = Vector3(0.0, height_m * 0.5, 0.0)
	var bcs: CollisionShape3D = CollisionShape3D.new()
	bcs.name = "Shape"
	var bcyl: CylinderShape3D = CylinderShape3D.new()
	bcyl.radius = radius_m
	bcyl.height = height_m
	bcs.shape = bcyl
	bcol.add_child(bcs)
	barrel_node.add_child(bcol)
	_mats._register_collider_for_batch(bcol, true)


func _add_fruit_orchard_crates(parent: Node3D, cname: String, pos: Vector3) -> void:
	var g: Node3D = Node3D.new()
	g.name = cname
	g.position = pos
	parent.add_child(g)
	_mats.add_solid_prop_box(g, "CrateA", Vector3(-0.45, 0.36, 0.0), Vector3(0.84, 0.72, 0.84), Vector3(0.0, 12.0, 0.0), "market_fruit_crates", 1.6, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "CrateB", Vector3( 0.55, 0.36, 0.15), Vector3(0.84, 0.72, 0.84), Vector3(0.0, -18.0, 0.0), "market_fruit_crates", 1.6, Color.WHITE, LAYER_SOLID, true)
	var cb: int = g.get_child_count()
	var barrel_node: Node3D = Prop3DLibrary.add_3d_fish_barrel(g, _mats, "SideBarrel", Vector3(0.08, 0.0, -0.78), 0.86, 25.0, true)
	for ci: int in range(cb, g.get_child_count()):
		_rename_prefix(g.get_child(ci), "Barrel_")
	_add_barrel_cylinder_col(barrel_node, "SideBarrel_SolidCol", 0.45, 0.95)
	_distant_detail_nodes.append(g)
	_record_audit(cname.to_lower(), "prop", pos, Vector3(2.0, 1.0, 1.8), pos.y, g)


func _add_carved_waypost_monolith(parent: Node3D, wname: String, pos: Vector3, yaw_deg: float) -> void:
	var g: Node3D = Node3D.new()
	g.name = wname
	g.position = pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	_mats.add_solid_prop_box(g, "Plinth", Vector3(0.0, 0.22, 0.0), Vector3(1.20, 0.44, 1.20), Vector3.ZERO, "curb_stone", 1.8, Color(0.95, 0.93, 0.88), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "Stele", Vector3(0.0, 1.38, 0.0), Vector3(0.72, 1.95, 0.48), Vector3.ZERO, "r36_ruins_carved_stone", 2.0, Color(0.90, 0.89, 0.85), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "Crown", Vector3(0.0, 2.48, 0.0), Vector3(0.86, 0.28, 0.62), Vector3.ZERO, "curb_stone", 1.6, Color.WHITE, LAYER_SOLID, true)
	_record_audit(wname.to_lower(), "prop", pos, Vector3(1.2, 2.7, 1.2), pos.y, g)


func _add_ruined_stone_pillar_trio(parent: Node3D, rname: String, pos: Vector3, yaw_deg: float) -> void:
	var g: Node3D = Node3D.new()
	g.name = rname
	g.position = pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	_mats.add_solid_cylinder(g, "BrokenPillarA", Vector3(-0.95, -0.04, 0.0), 0.36, 2.45, "r36_ruins_carved_stone", 8, 2.2, Color(0.90, 0.88, 0.83), LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "BrokenPillarB", Vector3( 0.85, -0.04, 0.35), 0.34, 1.65, "r36_ruins_carved_stone", 8, 2.2, Color(0.88, 0.86, 0.81), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "FallenSlab", Vector3(0.05, 0.24, -0.75), Vector3(1.85, 0.44, 0.72), Vector3(0.0, 24.0, 0.0), "r36_ruins_flagstone_weathered", 2.0, Color(0.88, 0.86, 0.80), LAYER_SOLID, true)
	_distant_detail_nodes.append(g)
	_record_audit(rname.to_lower(), "prop", pos, Vector3(2.6, 2.5, 2.0), pos.y, g)


func _add_windbell_cairn(parent: Node3D, cname: String, pos: Vector3, phase: float) -> void:
	var g: Node3D = Node3D.new()
	g.name = cname
	g.position = pos
	parent.add_child(g)
	_mats.add_solid_cylinder(g, "StoneBase", Vector3(0.0, -0.02, 0.0), 0.72, 0.52, "r36_ruins_carved_stone", 8, 1.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "StoneMid", Vector3(0.0, 0.48, 0.0), 0.48, 0.48, "curb_stone", 8, 1.6, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "BellPost", Vector3(0.0, 0.94, 0.0), 0.08, 1.45, "timber_beam_dark", 6, 1.5, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "BellArm", Vector3(0.24, 2.34, 0.0), Vector3(0.58, 0.10, 0.10), Vector3.ZERO, "timber_beam_dark", 1.2, Color.WHITE, LAYER_SOLID, true)
	_add_hanging_windbell(g, cname + "_Bell", Vector3(0.46, 2.30, 0.0), phase, 0.82)
	_distant_detail_nodes.append(g)
	_record_audit(cname.to_lower(), "prop", pos, Vector3(1.5, 2.5, 1.5), pos.y, g)


func _add_stone_brazier_stand(parent: Node3D, bname: String, pos: Vector3, phase: float) -> void:
	var g: Node3D = Node3D.new()
	g.name = bname
	g.position = pos
	parent.add_child(g)
	_mats.add_solid_cylinder(g, "BowlBase", Vector3(0.0, -0.02, 0.0), 0.48, 0.78, "r36_ruins_carved_stone", 8, 1.8, Color(0.86, 0.84, 0.80), LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "BowlRim", Vector3(0.0, 0.74, 0.0), 0.62, 0.24, "curb_stone", 8, 1.6, Color(0.92, 0.90, 0.85), LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "IronFireBowl", Vector3(0.0, 0.92, 0.0), 0.54, 0.14, "timber_beam_dark", 10, 1.2, Color(0.28, 0.26, 0.24), LAYER_SOLID, true)
	var ember_mat: StandardMaterial3D = StandardMaterial3D.new()
	ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ember_mat.albedo_color = Color(1.0, 0.42, 0.08)
	var emb_mesh: CylinderMesh = CylinderMesh.new()
	emb_mesh.top_radius = 0.44
	emb_mesh.bottom_radius = 0.48
	emb_mesh.height = 0.08
	emb_mesh.radial_segments = 10
	var emb_mi: MeshInstance3D = MeshInstance3D.new()
	emb_mi.name = "EmberBed"
	emb_mi.mesh = emb_mesh
	emb_mi.material_override = ember_mat
	emb_mi.position = Vector3(0.0, 0.98, 0.0)
	emb_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(emb_mi)
	_mats.mark_no_batch(emb_mi)
	var pflame_abs: String = ProjectSettings.globalize_path("res://assets/round42/textures/pixel_campfire_flame.png")
	var pflame_tex: Texture2D = null
	if FileAccess.file_exists(pflame_abs):
		var pfimg := Image.load_from_file(pflame_abs)
		if pfimg != null and not pfimg.is_empty():
			pflame_tex = ImageTexture.create_from_image(pfimg)
	var flame_mat := StandardMaterial3D.new()
	flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	flame_mat.alpha_scissor_threshold = 0.25
	flame_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	flame_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if pflame_tex != null:
		flame_mat.albedo_texture = pflame_tex
		flame_mat.emission_enabled = true
		flame_mat.emission = Color(1.0, 0.66, 0.22)
		flame_mat.emission_energy_multiplier = 2.10
		flame_mat.emission_texture = pflame_tex
	var fq := QuadMesh.new(); fq.size = Vector2(0.56, 0.62); fq.material = flame_mat
	for bfi: int in range(2):
		var flame := MeshInstance3D.new()
		flame.name = "FlamePlume_%d" % bfi
		flame.mesh = fq
		flame.material_override = flame_mat
		flame.position = Vector3(0.0, 1.18, 0.0)
		flame.rotation_degrees.y = float(bfi) * 75.0 + 18.0
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(flame)
		_mats.mark_no_batch(flame)
		_flame_plumes.append({"node": flame, "phase": phase + float(bfi) * 0.7})
	_add_brazier_gpu_particles(g, Vector3(0.0, 1.04, 0.0), 10, 10)
	var ol: OmniLight3D = OmniLight3D.new()
	ol.name = "BrazierWarmLight"
	ol.position = Vector3(0.0, 1.55, 0.0)
	ol.light_color = Color("#FF9E42")
	ol.light_energy = 2.60
	ol.omni_range = 9.5
	ol.omni_attenuation = 1.18
	ol.shadow_enabled = false
	g.add_child(ol)
	_register_light(ol, true, 0.12, phase)
	_record_audit(bname.to_lower(), "prop", pos, Vector3(1.3, 1.4, 1.3), pos.y, g)


func _add_wooden_watchpost_frame(parent: Node3D, wname: String, pos: Vector3, yaw_deg: float) -> void:
	var g: Node3D = Node3D.new()
	g.name = wname
	g.position = pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	for sx: float in [-0.95, 0.95]:
		_mats.add_solid_cylinder(g, "Post_%.0f" % (sx * 10.0), Vector3(sx, -0.02, 0.0), 0.10, 2.75, "timber_beam_dark", 6, 1.6, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "SignRoof", Vector3(0.0, 2.72, 0.0), Vector3(2.45, 0.22, 1.10), Vector3(-14.0, 0.0, 0.0), "wood_planks_oak", 1.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "Board", Vector3(0.0, 1.55, 0.0), Vector3(1.56, 0.96, 0.14), Vector3.ZERO, "bounty_board_parchment", 1.4, Color.WHITE, LAYER_SOLID, true)
	_distant_detail_nodes.append(g)
	_record_audit(wname.to_lower(), "prop", pos, Vector3(2.5, 2.9, 1.2), pos.y, g)


func _add_lake_fishing_rack(parent: Node3D, rname: String, pos: Vector3, yaw_deg: float) -> void:
	var g: Node3D = Node3D.new()
	g.name = rname
	g.position = pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	for sx: float in [-1.15, 1.15]:
		_mats.add_solid_cylinder(g, "Post_%.0f" % (sx * 10.0), Vector3(sx, -0.02, 0.0), 0.08, 1.85, "timber_beam_dark", 6, 1.4, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "CrossBar", Vector3(0.0, 1.72, 0.0), Vector3(2.60, 0.10, 0.10), Vector3.ZERO, "wood_oak_furniture", 1.5, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "DryingNet", Vector3(0.0, 1.12, 0.0), Vector3(2.10, 1.12, 0.06), Vector3.ZERO, "sail_cloth_cream", 1.4, Color(0.86, 0.84, 0.78), LAYER_SOLID, true)
	_distant_detail_nodes.append(g)
	_record_audit(rname.to_lower(), "prop", pos, Vector3(2.6, 1.9, 0.6), pos.y, g)


func _add_beached_wooden_skiff(parent: Node3D, sname: String, pos: Vector3, yaw_deg: float) -> void:
	var g: Node3D = Node3D.new()
	g.name = sname
	g.position = pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	_mats.add_solid_prop_box(g, "HullBase", Vector3(0.0, 0.24, 0.0), Vector3(1.48, 0.44, 3.65), Vector3(4.0, 0.0, -6.0), "harbor_wood_pier", 2.2, Color(0.96, 0.90, 0.82), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "SeatA", Vector3(0.0, 0.50, -0.55), Vector3(1.26, 0.10, 0.34), Vector3(4.0, 0.0, -6.0), "wood_oak_furniture", 1.6, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "SeatB", Vector3(0.0, 0.50, 0.55), Vector3(1.26, 0.10, 0.34), Vector3(4.0, 0.0, -6.0), "wood_oak_furniture", 1.6, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "Oar", Vector3(0.45, 0.58, 0.20), Vector3(0.10, 0.08, 2.30), Vector3(4.0, 14.0, -6.0), "wood_oak_furniture", 1.4, Color.WHITE, LAYER_SOLID, true)
	_distant_detail_nodes.append(g)
	_record_audit(sname.to_lower(), "prop", pos, Vector3(1.6, 0.8, 3.8), pos.y, g)


func _add_beach_parasol_set(parent: Node3D, pname: String, pos: Vector3, yaw_deg: float, awning_tex: String) -> void:
	var g: Node3D = Node3D.new()
	g.name = pname
	g.position = pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	_mats.add_solid_cylinder(g, "Pole", Vector3(0.0, -0.02, 0.0), 0.06, 2.48, "wood_oak_furniture", 6, 1.5, Color.WHITE, LAYER_SOLID, true)
	_mats.add_sloped_roof(g, "ParasolCap", Vector3(0.0, 2.28, 0.0), 2.85, 2.85, 0.72, 22.0, awning_tex, 1.8, Color.WHITE, false, false, awning_tex, true)
	_mats.add_solid_prop_box(g, "LoungeMat", Vector3(0.75, 0.08, 0.25), Vector3(0.88, 0.14, 1.75), Vector3(0.0, 12.0, 0.0), "sail_cloth_cream", 1.6, Color(0.98, 0.94, 0.86), LAYER_SOLID, true)
	_distant_detail_nodes.append(g)
	_record_audit(pname.to_lower(), "prop", pos, Vector3(2.9, 2.9, 2.9), pos.y, g)


func _add_driftwood_lantern_cluster(parent: Node3D, dname: String, pos: Vector3, phase: float) -> void:
	var g: Node3D = Node3D.new()
	g.name = dname
	g.position = pos
	parent.add_child(g)
	_mats.add_solid_prop_box(g, "DriftwoodLog", Vector3(0.0, 0.22, 0.0), Vector3(1.65, 0.38, 0.46), Vector3(0.0, 32.0, 6.0), "timber_beam_dark", 1.8, Color(0.86, 0.82, 0.74), LAYER_SOLID, true)
	_mats.add_solid_cylinder(g, "LanternPost", Vector3(-0.35, 0.0, -0.25), 0.08, 1.45, "timber_beam_dark", 6, 1.4, Color.WHITE, LAYER_SOLID, true)
	var cl: int = g.get_child_count()
	Prop3DLibrary.add_3d_lantern(g, _mats, "ShoreLantern", Vector3(-0.35, 1.40, -0.25), 0.36, 0.44, 1.40, true)
	for ci: int in range(cl, g.get_child_count()):
		_rename_prefix(g.get_child(ci), "Lantern_")
	_distant_detail_nodes.append(g)
	_record_audit(dname.to_lower(), "prop", pos, Vector3(1.8, 1.8, 1.2), pos.y + phase * 0.0, g)


func _add_split_rail_fence_plain(
	parent: Node3D, prefix: String, p0: Vector3, p1: Vector3,
	skip_start_post: bool = false, skip_end_post: bool = false
) -> void:
	var delta: Vector3 = p1 - p0
	var length: float = Vector2(delta.x, delta.z).length()
	if length < 0.4:
		return
	var yaw: float = rad_to_deg(atan2(-delta.z, delta.x))
	var n_posts: int = maxi(2, int(ceil(length / 3.2)) + 1)
	for pi: int in range(n_posts):
		if pi == 0 and skip_start_post:
			continue
		if pi == n_posts - 1 and skip_end_post:
			continue
		var pp: Vector3 = p0.lerp(p1, float(pi) / float(n_posts - 1))
		_mats.add_solid_prop_box(parent, "%s_Post_%d" % [prefix, pi], Vector3(pp.x, pp.y + 0.50, pp.z), Vector3(0.20, 1.06, 0.20), Vector3(0.0, yaw, 0.0), "timber_beam_dark", 1.8, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)
	for si: int in range(n_posts - 1):
		var pa: Vector3 = p0.lerp(p1, float(si) / float(n_posts - 1))
		var pb: Vector3 = p0.lerp(p1, float(si + 1) / float(n_posts - 1))
		var smid: Vector3 = (pa + pb) * 0.5
		var slen: float = Vector2(pb.x - pa.x, pb.z - pa.z).length()
		var rail_len: float = maxf(0.18, slen - 0.26)
		for ry_off: float in [0.46, 0.88]:
			_mats.add_solid_prop_box(parent, "%s_Rail_%d_%d" % [prefix, si, int(ry_off * 100.0)], Vector3(smid.x, smid.y + ry_off, smid.z), Vector3(rail_len, 0.14, 0.14), Vector3(0.0, yaw, 0.0), "wood_oak_furniture", 2.0, Color(0.95, 0.88, 0.78), LAYER_SOLID | LAYER_GUARDRAIL, true)


func _add_split_rail_guard_line(
	parent: Node3D, prefix: String, p0: Vector3, p1: Vector3,
	skip_start_post: bool = false, skip_end_post: bool = false
) -> void:
	_add_split_rail_fence_plain(parent, prefix, p0, p1, skip_start_post, skip_end_post)
	var delta: Vector3 = p1 - p0
	var length: float = Vector2(delta.x, delta.z).length()
	if length < 0.4:
		return
	var yaw: float = rad_to_deg(atan2(-delta.z, delta.x))
	var mid: Vector3 = (p0 + p1) * 0.5
	_mats.add_world_collider_box(parent, prefix + "_Guard22", Vector3(mid.x, mid.y + 1.60, mid.z), Vector3(length + 0.25, 3.20, 0.48), yaw, LAYER_GUARDRAIL, true)


func _add_collided_boulder(
	parent: Node3D, bname: String, pos: Vector3, scale_v: Vector3, yaw_deg: float, large: bool, wet_y: float
) -> void:
	var tri: ShaderMaterial = _mats.get_triplanar_cliff_mat(0.64, Color(0.84, 0.86, 0.88), Color(0.56, 0.76, 0.42), wet_y, 0.0, Color(0.45, 0.58, 0.72), 0.28)
	var b_inst: Node3D = _mats.add_r27_glb_instance(parent, bname, "river_boulder_b.glb" if large else "river_boulder_a.glb", pos, scale_v, yaw_deg, {"_all": tri}, true, true)
	if b_inst == null:
		return
	var found_bmi: bool = false
	var st: Array[Node] = [b_inst]
	var col_idx: int = 0
	while not st.is_empty():
		var cur: Node = st.pop_back() as Node
		for ch: Node in cur.get_children():
			st.append(ch)
		if cur is MeshInstance3D:
			var bmi: MeshInstance3D = cur as MeshInstance3D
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
				sb.name = "%s_Col_%d" % [bname, col_idx]
				col_idx += 1
				sb.transform = Transform3D(rel_xf.basis.orthonormalized(), col_ctr)
				sb.collision_layer = LAYER_SOLID
				sb.collision_mask = 0
				parent.add_child(sb)
				var cs: CollisionShape3D = CollisionShape3D.new()
				cs.name = "Shape"
				var bx: BoxShape3D = BoxShape3D.new()
				bx.size = Vector3(maxf(0.25, la.size.x * sx + 0.34), maxf(0.25, la.size.y * sy + 0.34), maxf(0.25, la.size.z * sz + 0.34))
				cs.shape = bx
				sb.add_child(cs)
				_mats._register_collider_for_batch(sb, true)
				found_bmi = true
	if not found_bmi:
		_mats.add_world_collider_box(parent, bname + "_Col", pos + Vector3(0.0, scale_v.y * 1.15, 0.0), Vector3(4.2 * scale_v.x, 3.2 * scale_v.y, 4.2 * scale_v.z), yaw_deg, LAYER_SOLID, true)


func _spawn_roadside_tree(
	parent: Node3D, kind: String, pos: Vector3, scale_f: float, yaw_deg: float, tint: Color = Color(0.96, 1.01, 0.93)
) -> void:
	var tname: String = "R39RoadTree_%d_%s" % [_tree_count, kind]
	_tree_count += 1
	var tnode: Node3D = null
	if kind == "oak":
		tnode = Tree3DLibrary.add_3d_oak_organic(parent, _mats, tname, pos, scale_f, yaw_deg, tint)
	elif kind == "pine_c":
		tnode = Tree3DLibrary.add_3d_pine_cluster(parent, _mats, tname, pos, scale_f, yaw_deg, tint)
	elif kind == "cypress":
		tnode = Tree3DLibrary.add_3d_cypress(parent, _mats, tname, pos, scale_f, yaw_deg, tint)
	else:
		tnode = Tree3DLibrary.add_3d_pine_tall(parent, _mats, tname, pos, scale_f, yaw_deg, tint)
	if tnode != null:
		_upgrade_foliage_to_r29_low_sway(tnode)
	_record_audit("tree_" + tname.to_lower(), "prop", pos, Vector3(1.6, 5.2, 1.6), pos.y, tnode)


func _upgrade_foliage_to_r29_low_sway(root: Node) -> void:
	if root == null:
		return
	var st: Array[Node] = [root]
	while not st.is_empty():
		var cur: Node = st.pop_back() as Node
		for ch: Node in cur.get_children():
			st.append(ch)
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			mi.visibility_range_end = 130.0
			mi.visibility_range_end_margin = 8.0
			if _r29_foliage_sh == null or mi.mesh == null:
				continue
			for si: int in range(mi.mesh.get_surface_count()):
				var sm: Material = mi.get_surface_override_material(si)
				if sm == null:
					sm = mi.mesh.surface_get_material(si)
				if sm is ShaderMaterial:
					var shm: ShaderMaterial = sm as ShaderMaterial
					if shm.shader != null and ("r28_foliage_3d" in shm.shader.resource_path or "r29_foliage_3d" in shm.shader.resource_path):
						mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						var rid_k: int = shm.get_rid().get_id()
						if not _foliage_mat_cache.has(rid_k):
							var dup: ShaderMaterial = shm.duplicate() as ShaderMaterial
							dup.shader = _r29_foliage_sh
							dup.set_shader_parameter(&"wind_sway", minf(float(dup.get_shader_parameter(&"wind_sway")), 0.010))
							dup.set_shader_parameter(&"wind_speed", 0.85)
							var atex: Variant = dup.get_shader_parameter(&"albedo_tex")
							if atex is Texture2D and "pine" in (atex as Texture2D).resource_path:
								dup.set_shader_parameter(&"rim_strength", 0.04)
								dup.set_shader_parameter(&"backlight_strength", 0.20)
								dup.set_shader_parameter(&"roughness_base", 0.90)
							_foliage_mat_cache[rid_k] = dup
						mi.set_surface_override_material(si, _foliage_mat_cache[rid_k] as Material)


func _rename_prefix(node: Node, prefix: String) -> void:
	if node == null:
		return
	for ch: Node in node.get_children():
		if ch is MeshInstance3D:
			var mi: MeshInstance3D = ch as MeshInstance3D
			if not mi.name.begins_with(prefix):
				mi.name = prefix + mi.name
		_rename_prefix(ch, prefix)


func _add_brazier_gpu_particles(parent: Node3D, local_pos: Vector3, flame_n: int, spark_n: int) -> void:
	if _fire_glow_tex == null:
		var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for py: int in range(32):
			for px: int in range(32):
				var d: float = Vector2(float(px) - 15.5, float(py) - 15.5).length() / 15.0
				var a: float = pow(clampf(1.0 - d, 0.0, 1.0), 1.8)
				img.set_pixel(px, py, Color(1.0, 1.0, 1.0, a))
		_fire_glow_tex = ImageTexture.create_from_image(img)
	var crv := Curve.new()
	crv.add_point(Vector2(0.0, 0.55)); crv.add_point(Vector2(0.25, 1.0)); crv.add_point(Vector2(1.0, 0.0))
	var crv_tex := CurveTexture.new()
	crv_tex.curve = crv
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1.0, 0.94, 0.55, 0.0), Color(1.0, 0.78, 0.22, 0.92), Color(1.0, 0.42, 0.06, 0.65), Color(0.50, 0.12, 0.02, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.15, 0.58, 1.0])
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad
	for spec: Array in [[flame_n, 0.72, 0.14, 16.0, 0.85, 1.45, Vector2(0.38, 0.48), "BrazierFireGP"], [spark_n, 1.25, 0.18, 28.0, 1.15, 2.05, Vector2(0.06, 0.06), "BrazierEmberGP"]]:
		var gp := GPUParticles3D.new()
		gp.name = str(spec[7]); gp.position = local_pos
		gp.amount = int(spec[0]); gp.lifetime = float(spec[1]); gp.preprocess = 1.4
		gp.emitting = true; gp.one_shot = false; gp.local_coords = true
		gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gp.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		gp.visibility_aabb = AABB(Vector3(-1.8, -0.4, -1.8), Vector3(3.6, 3.6, 3.6))
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = float(spec[2])
		pm.direction = Vector3.UP; pm.spread = float(spec[3])
		pm.initial_velocity_min = float(spec[4]); pm.initial_velocity_max = float(spec[5])
		pm.gravity = Vector3(0.0, 0.35, 0.0)
		pm.scale_curve = crv_tex; pm.color_ramp = grad_tex
		var qm := QuadMesh.new(); qm.size = spec[6] as Vector2
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.vertex_color_use_as_albedo = true; mat.albedo_texture = _fire_glow_tex
		qm.material = mat; gp.draw_pass_1 = qm; gp.process_material = pm
		parent.add_child(gp); _mats.mark_no_batch(gp)


func _get_r42_east_road_cobble_mat() -> ShaderMaterial:
	var ref_mat: Material = _mats.get_world_mat("r36_outskirts_cobble_road", Vector2.ONE, Color(0.96, 0.94, 0.89), false, false)
	var alb: Texture2D = null
	var nrm: Texture2D = null
	var rgh: Texture2D = null
	var dirt_ref: Material = _mats.get_world_mat("r36_outskirts_dirt_edge", Vector2.ONE, Color.WHITE, false, false)
	var dirt_alb: Texture2D = null
	if ref_mat is ShaderMaterial:
		var sr: ShaderMaterial = ref_mat as ShaderMaterial
		alb = sr.get_shader_parameter("albedo_tex") as Texture2D
		nrm = sr.get_shader_parameter("normal_tex") as Texture2D
		rgh = sr.get_shader_parameter("rough_tex") as Texture2D
	if dirt_ref is ShaderMaterial:
		dirt_alb = (dirt_ref as ShaderMaterial).get_shader_parameter("albedo_tex") as Texture2D
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 v_wpos;
varying vec3 v_wnrm;
void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec2 wuv = (abs(v_wnrm.y) > 0.55) ? (v_wpos.xz * 0.28) : UV;
	float n_rot = sin(v_wpos.x * 0.14 + v_wpos.z * 0.17) * 0.5 + 0.5;
	vec2 wuv2 = vec2(wuv.x * 0.86 - wuv.y * 0.50, wuv.x * 0.50 + wuv.y * 0.86) * 0.92 + vec2(3.1, 1.7);
	vec3 cob_a = texture(albedo_tex, wuv).rgb;
	vec3 cob_b = texture(albedo_tex, wuv2).rgb;
	vec3 cob = mix(cob_a, cob_b, smoothstep(0.28, 0.72, n_rot) * 0.55) * vec3(0.95, 0.93, 0.88);
	vec3 sand = texture(dirt_tex, v_wpos.xz * 0.24).rgb * vec3(0.98, 0.89, 0.74);
	float n1 = sin(v_wpos.x * 0.21 + sin(v_wpos.z * 0.31) * 1.9) * cos(v_wpos.z * 0.19 - v_wpos.x * 0.13);
	float n2 = cos(v_wpos.x * 0.08 - sin(v_wpos.z * 0.24) * 1.5);
	float z_warp = abs(v_wpos.z) + n1 * 0.92 + n2 * 0.42;
	float wheel_rut = (exp(-pow((v_wpos.z - 1.55) / 0.85, 2.0)) + exp(-pow((v_wpos.z + 1.55) / 0.85, 2.0))) * 0.32;
	float edge_sand = smoothstep(3.15, 5.85, z_warp) * 0.56;
	float patch_sand = smoothstep(0.26, 0.80, n1 * 0.5 + 0.5) * 0.42;
	float dirt_mix = clamp(edge_sand + patch_sand + wheel_rut * (0.45 + 0.35 * n2), 0.0, 0.72);
	vec3 moss = cob * vec3(0.74, 0.82, 0.58);
	float moss_w = smoothstep(3.85, 5.90, z_warp) * smoothstep(0.32, 0.85, n2 * 0.5 + 0.5) * 0.48;
	vec3 col = mix(cob, sand, dirt_mix);
	col = mix(col, moss, moss_w);
	ALBEDO = col;
	NORMAL_MAP = texture(normal_tex, wuv).rgb;
	NORMAL_MAP_DEPTH = mix(0.62, 0.28, dirt_mix);
	ROUGHNESS = clamp(mix(texture(rough_tex, wuv).r, 0.92, dirt_mix), 0.48, 0.98);
	SPECULAR = 0.10;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	if alb != null:
		sm.set_shader_parameter("albedo_tex", alb)
	if nrm != null:
		sm.set_shader_parameter("normal_tex", nrm)
	if rgh != null:
		sm.set_shader_parameter("rough_tex", rgh)
	if dirt_alb != null:
		sm.set_shader_parameter("dirt_tex", dirt_alb)
	return sm


func _build_east_horizon_landscape(parent: Node3D) -> void:
	# Soft rolling meadow mounds + dense multi-layered Mediterranean tree groves & hedgerows (ZERO angular rock pyramids!)
	var h_group := Node3D.new()
	h_group.name = "EastRoad_HorizonLandscape"
	parent.add_child(h_group)

	var mound_mat: Material = _get_r41_terrain_mat(Vector4(91.5, 0.0, 355.0, 0.0), 5.4, 0.0)
	var mound_mesh := SphereMesh.new()
	mound_mesh.radius = 0.5
	mound_mesh.height = 1.0
	mound_mesh.radial_segments = 14
	mound_mesh.rings = 8
	for hm: Array in [
		["EastHorizon_MeadowHill_NW", Vector3(178.0, MID_Y - 1.2, -46.0), Vector3(44.0, 5.2, 26.0), 12.0],
		["EastHorizon_MeadowHill_N1", Vector3(224.0, MID_Y - 1.1, -50.0), Vector3(52.0, 6.4, 30.0), -10.0],
		["EastHorizon_MeadowHill_N2", Vector3(278.0, MID_Y - 1.2, -52.0), Vector3(56.0, 7.2, 32.0), 8.0],
		["EastHorizon_MeadowHill_NE", Vector3(332.0, MID_Y - 1.1, -48.0), Vector3(54.0, 6.8, 30.0), -14.0],
		["EastHorizon_MeadowHill_SW", Vector3(180.0, MID_Y - 1.2,  46.0), Vector3(44.0, 5.0, 26.0), -14.0],
		["EastHorizon_MeadowHill_S1", Vector3(230.0, MID_Y - 1.1,  50.0), Vector3(50.0, 6.2, 30.0), 12.0],
		["EastHorizon_MeadowHill_S2", Vector3(286.0, MID_Y - 1.2,  52.0), Vector3(56.0, 6.8, 32.0), -8.0],
		["EastHorizon_MeadowHill_SE", Vector3(336.0, MID_Y - 1.1,  46.0), Vector3(52.0, 6.4, 28.0), 16.0],
		["EastHorizon_MeadowHill_EN", Vector3(362.0, MID_Y - 1.0, -20.0), Vector3(34.0, 6.2, 28.0), 22.0],
		["EastHorizon_MeadowHill_ES", Vector3(362.0, MID_Y - 1.0,  22.0), Vector3(34.0, 6.0, 28.0), -20.0],
		["EastHorizon_MeadowHill_VanishN", Vector3(336.0, MID_Y - 1.1, -14.0), Vector3(36.0, 5.8, 28.0), -18.0],
		["EastHorizon_MeadowHill_VanishC", Vector3(364.0, MID_Y - 0.8,   0.0), Vector3(44.0, 8.4, 58.0),   6.0],
		["EastHorizon_MeadowHill_VanishS", Vector3(298.0, MID_Y - 1.3,  16.0), Vector3(32.0, 4.2, 24.0),  14.0],
	]:
		var m_mi := MeshInstance3D.new()
		m_mi.name = str(hm[0])
		m_mi.mesh = mound_mesh
		m_mi.position = hm[1] as Vector3
		m_mi.scale = hm[2] as Vector3
		m_mi.rotation_degrees.y = float(hm[3])
		m_mi.material_override = mound_mat
		m_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		m_mi.visibility_range_end = 260.0
		h_group.add_child(m_mi)
		_mats.mark_no_batch(m_mi)

	# Dense multi-layered MultiMesh Mediterranean woodland groves & shrub hedgerows framing East Road (<= 5 DCs!)
	var g_rng := RandomNumberGenerator.new()
	g_rng.seed = 42305
	var east_bands: Array[Array] = [
		[155.0, 354.0, -49.0, -25.0],
		[155.0, 354.0,  25.0,  49.0],
		[252.0, 358.0, -25.0, -10.5],
		[252.0, 358.0,  10.5,  25.0],
		[292.0, 344.0, -14.0,  -6.2],
		[292.0, 344.0,   6.2,  14.0],
		[344.0, 366.0, -14.0,  14.0],
	]
	var groove_pal: Array[Color] = [
		Color(0.76, 0.84, 0.72),
		Color(0.72, 0.80, 0.69),
		Color(0.79, 0.86, 0.73),
		Color(0.94, 0.87, 0.68),
	]
	for sp_spec: Array in [
		["cypress", 30, 0.95, 1.55],
		["pine",    26, 0.88, 1.44],
		["pine_c",  22, 0.80, 1.28],
		["oak",     22, 0.84, 1.32],
		["shrub",   38, 0.95, 1.65],
	]:
		var kind_k: String = str(sp_spec[0])
		var cnt_k: int = int(sp_spec[1])
		var xfs: Array[Transform3D] = []
		var cols: Array[Color] = []
		for ti: int in range(cnt_k):
			var b: Array = east_bands[ti % east_bands.size()]
			var tx: float = g_rng.randf_range(float(b[0]), float(b[1]))
			var tz: float = g_rng.randf_range(float(b[2]), float(b[3]))
			if Vector2(tx - 232.0, tz).length() < 11.5:
				tz += (12.0 if tz >= 0.0 else -12.0)
			if Vector2(tx - 294.0, tz + 45.5).length() < 6.5:
				tx -= 8.0
			var sc: float = g_rng.randf_range(float(sp_spec[2]), float(sp_spec[3]))
			var bs := Basis(Vector3.UP, g_rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * sc)
			xfs.append(Transform3D(bs, Vector3(tx, MID_Y - 0.06, tz)))
			cols.append(groove_pal[3] if (kind_k == "oak" and ti % 2 == 0) else groove_pal[ti % 3])
		Tree3DLibrary.add_3d_grove_multimesh(h_group, _mats, "EastHorizon_Grove_%s" % kind_k, kind_k, xfs, cols, 210.0, false)

	# Staggered foreground/midground accent trees framing East road & distant farm props
	var h_olive := Color(0.75, 0.83, 0.71)
	var h_cedar := Color(0.70, 0.78, 0.68)
	var h_cypress := Color(0.74, 0.82, 0.70)
	var h_ochre := Color(0.95, 0.88, 0.69)
	for ht: Array in [
		["cypress", 196.0, MID_Y, -41.5, 1.30, h_cypress], ["pine", 214.0, MID_Y, -42.5, 0.92, h_olive],
		["oak", 236.0, MID_Y, -42.0, 1.24, h_ochre], ["pine_c", 256.0, MID_Y, -43.0, 1.06, h_cedar],
		["cypress", 278.0, MID_Y, -42.0, 1.38, h_cypress], ["pine", 306.0, MID_Y, -43.5, 1.18, h_olive],
		["oak", 334.0, MID_Y, -42.5, 1.28, h_ochre], ["pine_c", 352.0, MID_Y, -41.5, 1.12, h_cedar],
		["pine_c", 202.0, MID_Y, 41.5, 1.04, h_cedar], ["cypress", 224.0, MID_Y, 42.5, 1.34, h_cypress],
		["pine", 248.0, MID_Y, 42.0, 0.94, h_olive], ["oak", 274.0, MID_Y, 43.0, 1.26, h_ochre],
		["cypress", 302.0, MID_Y, 42.5, 1.36, h_cypress], ["pine_c", 330.0, MID_Y, 43.5, 1.10, h_cedar],
		["cypress", 346.0, MID_Y, -14.0, 1.34, h_cypress], ["pine", 350.0, MID_Y, -8.8, 1.28, h_cedar],
		["oak", 349.0, MID_Y, 9.2, 1.24, h_ochre], ["cypress", 346.0, MID_Y, 16.5, 1.32, h_cypress],
	]:
		_spawn_roadside_tree(h_group, str(ht[0]), Vector3(float(ht[1]), float(ht[2]), float(ht[3])), float(ht[4]), float(ht[1]) * 1.4, ht[5] as Color)

	# Rustic distant country haystacks & weathered hilltop stone farm windmill silhouette
	var straw_mat: Material = _mats.get_world_mat("grass_terrace_wheat", Vector2(1.4, 1.4), Color(1.14, 0.94, 0.56), false, false)
	for hpos: Vector3 in [Vector3(258.0, MID_Y, -27.5), Vector3(286.0, MID_Y, 27.5)]:
		var hs_n := Node3D.new()
		hs_n.name = "EastHorizon_Haystack_%d" % int(absf(hpos.x))
		hs_n.position = hpos
		h_group.add_child(hs_n)
		var base_c := CylinderMesh.new()
		base_c.top_radius = 1.32; base_c.bottom_radius = 1.44; base_c.height = 1.25; base_c.radial_segments = 10
		var b_mi := MeshInstance3D.new(); b_mi.mesh = base_c; b_mi.material_override = straw_mat
		b_mi.position = Vector3(0.0, 0.62, 0.0); b_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hs_n.add_child(b_mi); _mats.mark_no_batch(b_mi)
		var top_c := CylinderMesh.new()
		top_c.top_radius = 0.22; top_c.bottom_radius = 1.42; top_c.height = 1.15; top_c.radial_segments = 10
		var t_mi := MeshInstance3D.new(); t_mi.mesh = top_c; t_mi.material_override = straw_mat
		t_mi.position = Vector3(0.0, 1.72, 0.0); t_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hs_n.add_child(t_mi); _mats.mark_no_batch(t_mi)

	var wm := Node3D.new()
	wm.name = "EastHorizon_DistantWindmill"
	wm.position = Vector3(294.0, MID_Y + 1.8, -45.5)
	wm.rotation_degrees.y = -58.0
	h_group.add_child(wm)
	var wm_tower := CylinderMesh.new()
	wm_tower.top_radius = 1.35; wm_tower.bottom_radius = 1.95; wm_tower.height = 6.2; wm_tower.radial_segments = 10
	var wm_tmi := MeshInstance3D.new(); wm_tmi.mesh = wm_tower
	wm_tmi.material_override = _mats.get_world_mat("plaster_warm_ochre", Vector2(2.0, 2.0), Color(0.92, 0.88, 0.78), false, false)
	wm_tmi.position = Vector3(0.0, 3.1, 0.0); wm_tmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wm.add_child(wm_tmi); _mats.mark_no_batch(wm_tmi)
	var wm_roof := CylinderMesh.new()
	wm_roof.top_radius = 0.12; wm_roof.bottom_radius = 1.65; wm_roof.height = 1.8; wm_roof.radial_segments = 10
	var wm_rmi := MeshInstance3D.new(); wm_rmi.mesh = wm_roof
	wm_rmi.material_override = _mats.get_world_mat("roof_terracotta", Vector2(1.5, 1.5), Color(0.94, 0.86, 0.80), false, false)
	wm_rmi.position = Vector3(0.0, 7.0, 0.0); wm_rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wm.add_child(wm_rmi); _mats.mark_no_batch(wm_rmi)
	for bi: int in range(4):
		var blade := MeshInstance3D.new()
		blade.mesh = _mats.make_box_mesh(Vector3(0.55, 3.4, 0.08), "sail_cloth_cream", 1.5, Color(0.94, 0.90, 0.82))
		blade.position = Vector3(0.0, 5.6, 1.55)
		blade.rotation_degrees.z = float(bi) * 90.0 + 18.0
		blade.translate_object_local(Vector3(0.0, 1.8, 0.0))
		blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wm.add_child(blade); _mats.mark_no_batch(blade)
