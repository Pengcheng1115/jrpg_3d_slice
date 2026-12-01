extends R33TieredTerrainBuilder
class_name R34TieredTerrainBuilder

## Round 34 Open North Gate & Cross-Sea Bridge Threshold Extension.
## Inherits all R30/R31/R32/R33 4-tier town terrain, waterways, bridges,
## 15 chests, 3D grass/wildflower meadows, stone curbs, and masonry relief, and:
##   1. Splits Mid_Deck_NorthGateLane cleanly at r = 87.96m with a flush +9.025m
##      cobble threshold strip (`NorthGateThreshold_Deck`, x=-3.1..+3.1, z=-87.95..-91.46)
##      and flanking pier/tower aprons so stepping onto the Cross-Sea Bridge has 0 ZF2.
##   2. Overrides `_build_north_twin_gatehouse` to remove the closed `NorthGate3DDoor`
##      and mount TWO heavy 3D iron-strapped oak gate leaves swung wide open 74 deg
##      inward against stone hinge jambs and carved stone doorstops, leaving a
##      6.18m-wide (>= 5.4m) completely unobstructed walkable passage (`x in [-2.7, +2.7]`
##      at `z in [-92, -87]` 100% free of colliders).
##   3. Updates `guard_rain` dialogue and `north_gate_plaque` to reflect the newly
##      opened North Sea Bridge and North Outskirts route.

const GATE_DOOR_OPEN_DEG: float = 74.0
const GATE_LEAF_W: float = 2.86
const GATE_LEAF_H: float = 4.48


func setup(world_root: Node3D, mats: R30Materials, contract: Dictionary) -> void:
	super.setup(world_root, mats, contract)
	if _root != null:
		_root.name = "R34TieredTerrain"


func build(world_root: Node3D, mats: R30Materials, contract: Dictionary) -> void:
	super.build(world_root, mats, contract)
	if _root != null:
		_root.name = "R34TieredTerrain"


func _is_point_excluded_for_grass(pos: Vector3) -> bool:
	if super._is_point_excluded_for_grass(pos):
		return true
	if absf(pos.x) < 6.2 and pos.z < -81.0:
		return true
	return false


func _build_tier1_mid_ring() -> void:
	var g: Node3D = _make_group("Tier1_MidCommercialRing")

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
		_mats.add_annulus_sector(
			g, "Mid_Deck_" + str(ma[2]), MID_Y, 60.04, 65.56, 9.15,
			float(ma[0]), float(ma[1]), segs, str(ma[3]), 4.2, ma[4] as Color,
			true, LAYER_WALKABLE, false
		)

	_mats.add_annulus_sector(
		g, "Mid_Deck_GuildLobeApron", MID_Y, 65.06, 65.78, 9.15, 5.88, 27.12, 6,
		"grass_terrace_wheat", 4.2, Color(0.98, 1.02, 0.94), true, LAYER_WALKABLE, false
	)
	_mats.add_annulus_sector(
		g, "Mid_Deck_ManorLobeApron", MID_Y, 64.18, 65.56, 9.15, 155.88, 178.12, 6,
		"grass_terrace_wheat", 4.2, Color(0.98, 1.02, 0.94), true, LAYER_WALKABLE, false
	)

	_mats.add_annulus_sector(
		g, "Mid_Road_RingA", MID_Y + 0.025, 65.82, 68.90, 9.25, -219.12, 135.12, 56,
		"cobble_street", 3.8, Color(0.98, 0.96, 0.94), true, LAYER_WALKABLE, true
	)

	# Outer Mid-Ring Wedges (NorthGateLane stops at r=87.96 so NorthGateThreshold_Deck has 0 ZF2)
	var mid_outer_wedges: Array = [
		[  7.00,  23.00, 91.74, 0.0,   9.15, "plaza_flagstone",     "AlchemyPad",         Color(1.03, 1.00, 0.95)],
		[ 23.08,  40.42, 91.74, 0.0,   9.15, "grass_terrace_wheat", "Lawn_SE",            Color(0.98, 1.02, 0.94)],
		[ 40.50,  47.50, 87.92, 0.025, 9.25, "cobble_street",       "HarborStairE_Slot",  Color.WHITE],
		[ 47.58,  51.92, 91.74, 0.0,   9.15, "grass_terrace_wheat", "Lawn_SSE1",          Color(0.98, 1.02, 0.94)],
		[ 52.00,  60.00, 91.74, 0.0,   9.15, "plaza_flagstone",     "StairSE_Apron",      Color(1.03, 1.00, 0.95)],
		[ 60.08,  72.92, 91.74, 0.0,   9.15, "grass_terrace_wheat", "Lawn_SSE2",          Color(0.98, 1.02, 0.94)],
		[ 73.00,  90.80, 91.74, 0.0,   9.15, "plaza_flagstone",     "BakeryPad",          Color(1.03, 1.00, 0.95)],
		[ 90.88,  92.12, 91.74, 0.0,   9.15, "grass_terrace_wheat", "Lawn_S_Mid",         Color(0.98, 1.02, 0.94)],
		[ 92.20,  99.80, 85.42, 0.025, 9.25, "cobble_street",       "HarborStairS_Slot",  Color.WHITE],
		[ 99.88, 109.92, 91.74, 0.0,   9.15, "grass_terrace_wheat", "Lawn_SSW1",          Color(0.98, 1.02, 0.94)],
		[110.00, 118.00, 91.74, 0.0,   9.15, "plaza_flagstone",     "StairSW_Apron",      Color(1.03, 1.00, 0.95)],
		[118.08, 132.92, 91.74, 0.0,   9.15, "grass_terrace_wheat", "Lawn_SSW2",          Color(0.98, 1.02, 0.94)],
		[133.00, 134.00, 91.74, 0.0,   9.15, "water_stone_moss",    "GorgeRim_SSW",       Color(0.84, 0.88, 0.86)],
		[142.00, 142.92, 91.74, 0.0,   9.15, "water_stone_moss",    "GorgeRim_WSW",       Color(0.84, 0.88, 0.86)],
		[143.00, 143.92, 91.74, 0.0,   9.15, "grass_terrace_wheat", "Lawn_WSW0",          Color(0.98, 1.02, 0.94)],
		[165.08, 190.92, 91.74, 0.0,   9.15, "grass_terrace_wheat", "WestPark",           Color(0.98, 1.02, 0.94)],
		[191.00, 207.00, 91.74, 0.0,   9.15, "plaza_flagstone",     "SmithyPad",          Color(1.03, 1.00, 0.95)],
		[207.08, 223.92, 91.74, 0.0,   9.15, "grass_terrace_wheat", "Lawn_WNW1",          Color(0.98, 1.02, 0.94)],
		[224.00, 232.00, 91.74, 0.0,   9.15, "plaza_flagstone",     "StairNW_Apron",      Color(1.03, 1.00, 0.95)],
		[232.08, 263.92, 91.74, 0.0,   9.15, "grass_terrace_wheat", "NorthWestGrove",     Color(0.98, 1.02, 0.94)],
		[264.00, 276.00, 87.96, 0.025, 9.25, "cobble_street",       "NorthGateLane",      Color.WHITE],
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
		_mats.add_annulus_sector(
			g, "Mid_Deck_" + str(wa[6]), MID_Y + float(wa[3]), 68.94, float(wa[2]),
			float(wa[4]), a0, a1, segs, str(wa[5]), 4.2, wa[7] as Color,
			true, LAYER_WALKABLE, str(wa[5]) == "cobble_street"
		)

	# Disjoint gatehouse flanking aprons & central 0.025m-flush cobble threshold strip
	_mats.add_annulus_sector(
		g, "Mid_Deck_NorthGateTowerApronL", MID_Y + 0.025, 88.00, 91.74, 9.25,
		264.00, 267.32, 2, "cobble_street", 4.2, Color.WHITE, true, LAYER_WALKABLE, true
	)
	_mats.add_annulus_sector(
		g, "Mid_Deck_NorthGateTowerApronR", MID_Y + 0.025, 88.00, 91.74, 9.25,
		272.68, 276.00, 2, "cobble_street", 4.2, Color.WHITE, true, LAYER_WALKABLE, true
	)
	_build_north_gate_threshold_decks(g)

	_build_mid_tavern_cutout_deck(g)
	_build_east_training_arena_and_bazaar(g)
	_build_north_twin_gatehouse(g)
	_build_mid_perimeter_walls_and_harbor_cliff(g)


func _build_north_gate_threshold_decks(parent: Node3D) -> void:
	# Flush Y = +9.025m decks (thickness 9.25m -> bottom -0.225m), strictly disjoint >= 0.03m
	# from NorthGateLane (r <= 87.96), TowerApronL/R (|x| >= 4.09), and Bridge (z <= -91.50).
	var top_y: float = MID_Y + 0.025
	var deck_h: float = 9.25
	var cy: float = top_y - deck_h * 0.5
	var z0: float = -87.95
	var z1: float = -91.46
	var cz: float = (z0 + z1) * 0.5
	var dz: float = absf(z1 - z0)

	_mats.add_solid_prop_box(
		parent, "NorthGateThreshold_Deck",
		Vector3(0.0, cy, cz), Vector3(6.20, deck_h, dz), Vector3.ZERO,
		"cobble_street", 3.6, Color(1.02, 1.00, 0.96), LAYER_WALKABLE, true
	)
	for sgn: float in [-1.0, 1.0]:
		var tag: String = "L" if sgn < 0.0 else "R"
		_mats.add_solid_prop_box(
			parent, "Mid_Deck_NorthGatePierApron_%s" % tag,
			Vector3(sgn * 3.59, cy, cz), Vector3(0.90, deck_h, dz), Vector3.ZERO,
			"cobble_street", 3.6, Color.WHITE, LAYER_WALKABLE, true
		)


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
			_mats.add_solid_prop_box(
				g, "%s_Merlon_%d" % [tname, mi], m_pos, Vector3(0.68, 0.72, 0.44),
				Vector3(0.0, -rad_to_deg(ma) + 90.0, 0.0), "stone_foundation", 1.8, Color.WHITE, LAYER_SOLID, true
			)
		var ct: int = g.get_child_count()
		R27Props3D.add_3d_conical_turret(g, _mats, tname + "_Turret", tpos + Vector3(0.0, 9.25, 0.0), Vector3(1.18, 1.05, 1.18), 22.5, "roof_slate_blue", Color(0.90, 0.95, 1.0))
		for ci in range(ct, g.get_child_count()):
			_rename_child_meshes_prefix(g.get_child(ci), "Roof_")
		var cb: int = g.get_child_count()
		R30Kit.add_pennant_banner(g, _mats, tname + "_Banner", tpos + Vector3(0.0, 4.90, 2.58), 0.90, 2.05, 0.0, "crimson_gold", true)
		for ci in range(cb, g.get_child_count()):
			_rename_child_meshes_prefix(g.get_child(ci), "Banner_")

	# Stone gate piers + pier plinths + arch lintel + battlements (clear width = 6.18m)
	_mats.add_solid_prop_box(g, "NorthGatePierL", gp + Vector3(-3.45, 2.53, 0.0), Vector3(0.72, 5.18, 2.60), Vector3.ZERO, "curb_stone", 2.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "NorthGatePierR", gp + Vector3( 3.45, 2.53, 0.0), Vector3(0.72, 5.18, 2.60), Vector3.ZERO, "curb_stone", 2.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "NorthGatePierPlinthL", gp + Vector3(-3.45, 0.21, 0.0), Vector3(0.86, 0.42, 2.74), Vector3.ZERO, "stone_foundation", 2.4, Color(0.94, 0.92, 0.88), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "NorthGatePierPlinthR", gp + Vector3( 3.45, 0.21, 0.0), Vector3(0.86, 0.42, 2.74), Vector3.ZERO, "stone_foundation", 2.4, Color(0.94, 0.92, 0.88), LAYER_SOLID, true)

	_mats.add_solid_prop_box(g, "NorthGateArchLintel", gp + Vector3(0.0, 6.16, 0.0), Vector3(7.60, 2.08, 2.80), Vector3.ZERO, "stone_foundation", 3.5, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "NorthGateArchCap", gp + Vector3(0.0, 7.36, 0.0), Vector3(7.80, 0.32, 3.10), Vector3.ZERO, "curb_stone", 3.0, Color.WHITE, LAYER_SOLID, true)
	for gmi in range(5):
		var gx: float = lerpf(-2.8, 2.8, float(gmi) / 4.0)
		_mats.add_solid_prop_box(g, "NorthGateMerlon_%d" % gmi, gp + Vector3(gx, 7.82, 1.18), Vector3(0.76, 0.72, 0.44), Vector3.ZERO, "stone_foundation", 1.8, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(g, "NorthGateMerlonBack_%d" % gmi, gp + Vector3(gx, 7.82, -1.18), Vector3(0.76, 0.72, 0.44), Vector3.ZERO, "stone_foundation", 1.8, Color.WHITE, LAYER_SOLID, true)

	# Heavy 3D Iron-Strapped Oak Gate Leaves swung wide open 74 deg inward (+Z)
	# Hinges at x = +-3.16, z_local = +1.38 -> zero collider in x=[-2.7, +2.7], z=[-92, -87]!
	_build_open_north_gate_leaf(g, "L", gp + Vector3(-3.16, 0.030, 1.38), 1.0, -GATE_DOOR_OPEN_DEG)
	_build_open_north_gate_leaf(g, "R", gp + Vector3( 3.16, 0.030, 1.38), -1.0, GATE_DOOR_OPEN_DEG)

	# Stone hinge jambs & carved stone doorstops behind the swung-open leaves
	for sgn_j: float in [-1.0, 1.0]:
		var tag: String = "L" if sgn_j < 0.0 else "R"
		_mats.add_solid_prop_box(
			g, "NorthGateHingeJamb_%s" % tag,
			gp + Vector3(sgn_j * 3.25, 2.55, 1.35), Vector3(0.42, 4.26, 0.24), Vector3.ZERO,
			"curb_stone", 2.2, Color(0.92, 0.90, 0.86), LAYER_SOLID, true
		)
		var stop_pos: Vector3 = gp + Vector3(sgn_j * 2.66, 0.24, 4.25)
		_mats.add_solid_prop_box(
			g, "NorthGateDoorstop_%s" % tag,
			stop_pos, Vector3(0.48, 0.48, 0.48), Vector3(0.0, sgn_j * -16.0, 0.0),
			"curb_stone", 1.6, Color(0.95, 0.93, 0.89), LAYER_SOLID, true
		)
		_record_audit("north_gate_doorstop_" + tag.to_lower(), "prop", stop_pos, Vector3(0.48, 0.48, 0.48), MID_Y + 0.025, g)

	_add_hanging_windbell(g, "NorthGateCenterBell", gp + Vector3(0.0, 5.10, 1.10), 0.7, 1.35)
	_record_audit("landmark_north_gate_l", "landmark", gp + Vector3(-6.2, 0.0, 0.0), Vector3(5.7, 12.2, 5.7), MID_Y, g)
	_record_audit("landmark_north_gate_r", "landmark", gp + Vector3( 6.2, 0.0, 0.0), Vector3(5.7, 12.2, 5.7), MID_Y, g)


func _build_open_north_gate_leaf(
	parent: Node3D, tag: String, hinge_pos: Vector3, side_sign: float, open_yaw_deg: float
) -> void:
	var piv: Node3D = Node3D.new()
	piv.name = "NorthGateOpenDoor_%s" % tag
	piv.position = hinge_pos
	piv.rotation_degrees.y = open_yaw_deg
	parent.add_child(piv)

	R30Kit._build_3d_door_leaf(piv, _mats, "DoorLeaf" + tag, side_sign, GATE_LEAF_W, GATE_LEAF_H, "smithy", true, false)

	var sb: StaticBody3D = StaticBody3D.new()
	sb.name = "NorthGateOpenLeaf_%s_Col" % tag
	sb.collision_layer = LAYER_SOLID | LAYER_CAMERA_WALL
	sb.collision_mask = 0
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.name = "Shape"
	var bx: BoxShape3D = BoxShape3D.new()
	bx.size = Vector3(GATE_LEAF_W, GATE_LEAF_H, 0.18)
	cs.shape = bx
	cs.position = Vector3(side_sign * GATE_LEAF_W * 0.5, 0.018 + GATE_LEAF_H * 0.5, 0.0)
	sb.add_child(cs)
	piv.add_child(sb)
	if _mats != null and _mats.has_method("_register_collider_for_batch"):
		_mats._register_collider_for_batch(sb, true)

	var mid_local: Vector3 = Vector3(side_sign * GATE_LEAF_W * 0.5, 0.0, 0.0)
	var mid_world: Vector3 = hinge_pos + (Basis(Vector3.UP, deg_to_rad(open_yaw_deg)) * mid_local)
	_record_audit("north_gate_open_door_" + tag.to_lower(), "prop", mid_world, Vector3(0.24, GATE_LEAF_H, GATE_LEAF_W), MID_Y + 0.025, piv)


func _register_npcs_and_interactions() -> void:
	super._register_npcs_and_interactions()
	for nd in _npc_anchors:
		if str(nd.get("id", "")) == "guard_rain":
			nd["lines"] = [
				"北城门的铁甲橡木双门已经彻底敞开！沿着这座跨海四拱石桥一路向北，就能抵达晨风北郊的商队驿站、金色麦田梯田与古代遗迹！",
				"过桥后的商队驿站十分安全，但更北边的麦田与林溪地带游荡着草原史莱姆、灰鬃野狼和遗迹骷髅，出发前记得备好补给！",
			]
	for ia in _interact_anchors:
		if str(ia.get("id", "")) == "north_gate_plaque":
			ia["pos"] = NORTH_GATE_POS + Vector3(4.3, 0.0, 4.8)
			ia["label"] = "[E] 查看北门城楼与跨海石桥碑文"
			ia["line"] = "双圆石塔与铆铁橡木城门现已向北敞开，宏伟的北门跨海四拱石桥横跨碧海海峡，连通晨风北郊的商队驿站、麦田风车与古代遗迹。"
