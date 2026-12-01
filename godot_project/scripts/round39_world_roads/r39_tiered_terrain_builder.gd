extends R34TieredTerrainBuilder
class_name R39TieredTerrainBuilder

## Round 39 Three-Side Mainland + South-Only Harbor + Open East & West Twin-Tower Gates.
## Inherits all R30/R31/R32/R33/R34 4-tier mountain capital slabs, waterways, bridges,
## 15 town chests, 3D grass/wildflower meadows, and relief masonry, and adds:
##   1. Three-Side Mainland / South-Only Harbor Outlet:
##      - Keeps South Harbor Bay (+32..+148 deg), R32 Lagoons, Cargo Piers, Sailboats,
##        Waterwheel Market & Lighthouse 100% intact.
##      - Removes W/N/E coastal ocean & coastal fortress walls (`HarborBayWater_Coastal_WNE`,
##        `CoastalFortressWall_WNE`, `CoastalFortressShelf_WNE`, `CoastalSeaReef_WNE`,
##        `HarborSeabed_Coastal_WNE`, `CoastalCliffBoulder_*`, `R33_Coast*`).
##      - Builds solid walkable W/N/E mainland plateau sectors (Y = MID_Y = 9.0m, bot = -4.15m)
##        strictly disjoint (>= 0.04m) from East/West Roads, North Promenade, North Outskirts
##        (z = -153.50), and HarborSeaFort towers, bordered at ~149 deg & ~31 deg by
##        stepped sea-facing cliff masonry (`r36_outskirts_cliff_rock`) down to sea level.
##      - Adds invisible 2.2m LAYER_GUARDRAIL safety barriers along harbor quay & lagoon edges
##        sparing the 2 South Bay passages (`x in [-17.5, -8.5], z >= 118` and
##        `x in [27.0, 42.5], z >= 115`) and pier stairs.
##   2. Open East Gate (`0 deg`, x = +89.5, z = 0) & West Gate (`180 deg`, x = -89.5, z = 0):
##      - Splits `EastPark_S` & `WestPark` around 354..366 deg and 174..186 deg with flush
##        `cobble_street` (MID_Y + 0.025) lanes + threshold/pier aprons (0 ZF2).
##      - Opens 12-deg curtain wall gaps at East & West, relocates watchtowers (175, 357)
##        into flanking twin round gatehouse towers (+-6.2m lateral), and mounts matching
##        open 3D iron-strapped oak gate leaves (6.18m clear passage, swung 74 deg inward).

const EAST_GATE_POS: Vector3 = Vector3(89.5, MID_Y, 0.0)
const WEST_GATE_POS: Vector3 = Vector3(-89.5, MID_Y, 0.0)
const SKIRT_BOT_Y: float = -4.15


func setup(world_root: Node3D, mats: R30Materials, contract: Dictionary) -> void:
	super.setup(world_root, mats, contract)
	if _root != null:
		_root.name = "R39TieredTerrain"


func build(world_root: Node3D, mats: R30Materials, contract: Dictionary) -> void:
	super.build(world_root, mats, contract)
	if _root != null:
		_root.name = "R39TieredTerrain"


func _is_point_excluded_for_grass(pos: Vector3) -> bool:
	if super._is_point_excluded_for_grass(pos):
		return true
	var p2: Vector2 = Vector2(pos.x, pos.z)
	if absf(pos.y - MID_Y) < 0.60 and absf(pos.z) < 7.60 and absf(pos.x) > 64.50:
		return true
	for tp: Vector2 in [
		Vector2(89.5, -6.2), Vector2(89.5, 6.2),
		Vector2(-89.5, -6.2), Vector2(-89.5, 6.2),
	]:
		if p2.distance_to(tp) < 4.55:
			return true
	return false


func _is_curb_blocked(p2: Vector2, y_deck: float) -> bool:
	if super._is_curb_blocked(p2, y_deck):
		return true
	if absf(y_deck - MID_Y) < 0.50 and absf(p2.x) > 64.50 and absf(p2.y) < 7.50:
		return true
	return false


func _can_place_tree(
	pos: Vector3, min_bldg_margin: float = 4.2, min_lamp_dist: float = 3.8, min_stair_dist: float = 5.6
) -> bool:
	if absf(pos.y - MID_Y) < 0.50:
		if absf(pos.z) < 8.60 and absf(pos.x) > 64.00:
			return false
		var p2: Vector2 = Vector2(pos.x, pos.z)
		if p2.distance_to(Vector2(EAST_GATE_POS.x, EAST_GATE_POS.z)) < 10.50:
			return false
		if p2.distance_to(Vector2(WEST_GATE_POS.x, WEST_GATE_POS.z)) < 10.50:
			return false
	return super._can_place_tree(pos, min_bldg_margin, min_lamp_dist, min_stair_dist)


func _build_ring_streetlamps() -> void:
	var g: Node3D = _make_group("Props_RingStreetlamps")

	for lp: Variant in [Vector3(-7.0, CROWN_Y, 10.0), Vector3(7.0, CROWN_Y, 10.0), Vector3(13.5, CROWN_Y, -9.5)]:
		var p: Vector3 = lp as Vector3
		_add_streetlamp(g, "CrownLamp_%.0f_%.0f" % [p.x, p.z], p, 0.0, true, 1.30, 10.5, p.x * 0.1)

	var upper_angs: Array[float] = [-145.0, -108.0, -72.0, -35.0, 38.0, 126.0, 192.0]
	for i: int in range(upper_angs.size()):
		var ang: float = upper_angs[i]
		var lpos: Vector3 = _polar_v3(49.4, ang, UPPER_Y)
		var yaw_in: float = rad_to_deg(atan2(-lpos.x, -lpos.z))
		_add_streetlamp(g, "UpperRingLamp_%d" % i, lpos, yaw_in, i % 2 == 0, 1.25, 10.5, float(i) * 0.8)

	# Shifted -176 -> -188.5 and +2.0 -> -8.0 cleanly clear of open West & East Gate lanes
	var mid_angs: Array[float] = [-188.5, -148.0, -105.0, -75.0, -36.0, -8.0, 34.0, 68.0, 126.0]
	for i: int in range(mid_angs.size()):
		var ang: float = mid_angs[i]
		var lpos: Vector3 = _polar_v3(69.3, ang, MID_Y)
		var yaw_in: float = rad_to_deg(atan2(-lpos.x, -lpos.z))
		_add_streetlamp(g, "MidRingLamp_%d" % i, lpos, yaw_in, i % 2 == 0, 1.25, 10.5, float(i) * 0.7)

	for h_ang_v: float in [52.0, 72.0, 88.0, 105.0, 126.0]:
		var hp: Vector3 = _polar_v3(109.5, h_ang_v, HARBOR_Y)
		var yaw_in: float = rad_to_deg(atan2(-hp.x, -hp.z))
		_add_streetlamp(g, "HarborLamp_%.0f" % h_ang_v, hp, yaw_in, int(h_ang_v) % 2 == 0, 1.25, 10.5, h_ang_v * 0.05)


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
	for mi: Variant in mid_inner_arcs:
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

	# Outer Mid-Ring Wedges: splits WestPark (174..186 deg) & EastPark_S (354..366 deg) into flush Gate Lanes!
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
		[165.08, 173.92, 91.74, 0.0,   9.15, "grass_terrace_wheat", "WestPark_S",         Color(0.98, 1.02, 0.94)],
		[174.00, 186.00, 87.96, 0.025, 9.25, "cobble_street",       "WestGateLane",       Color.WHITE],
		[186.08, 190.92, 91.74, 0.0,   9.15, "grass_terrace_wheat", "WestPark_N",         Color(0.98, 1.02, 0.94)],
		[191.00, 207.00, 91.74, 0.0,   9.15, "plaza_flagstone",     "SmithyPad",          Color(1.03, 1.00, 0.95)],
		[207.08, 223.92, 91.74, 0.0,   9.15, "grass_terrace_wheat", "Lawn_WNW1",          Color(0.98, 1.02, 0.94)],
		[224.00, 232.00, 91.74, 0.0,   9.15, "plaza_flagstone",     "StairNW_Apron",      Color(1.03, 1.00, 0.95)],
		[232.08, 263.92, 91.74, 0.0,   9.15, "grass_terrace_wheat", "NorthWestGrove",     Color(0.98, 1.02, 0.94)],
		[264.00, 276.00, 87.96, 0.025, 9.25, "cobble_street",       "NorthGateLane",      Color.WHITE],
		[276.08, 307.92, 91.74, 0.0,   9.15, "grass_terrace_wheat", "NorthEastPark",      Color(0.98, 1.02, 0.94)],
		[308.00, 316.00, 91.74, 0.0,   9.15, "plaza_flagstone",     "StairNE_Apron",      Color(1.03, 1.00, 0.95)],
		[316.08, 330.92, 91.74, 0.0,   9.15, "grass_terrace_wheat", "FlowerBazaarYard",   Color(0.98, 1.02, 0.94)],
		[331.00, 349.00, 91.74, 0.0,   9.15, "plaza_flagstone",     "EastArenaYard",      Color(1.02, 0.99, 0.93)],
		[349.08, 353.92, 91.74, 0.0,   9.15, "grass_terrace_wheat", "EastPark_N",         Color(0.98, 1.02, 0.94)],
		[354.00, 366.00, 87.96, 0.025, 9.25, "cobble_street",       "EastGateLane",       Color.WHITE],
		[366.08, 366.92, 91.74, 0.0,   9.15, "grass_terrace_wheat", "EastPark_S",         Color(0.98, 1.02, 0.94)],
	]
	for mw: Variant in mid_outer_wedges:
		var wa: Array = mw as Array
		var a0: float = float(wa[0])
		var a1: float = float(wa[1])
		var segs: int = maxi(2, int(ceil((a1 - a0) / 5.5)))
		_mats.add_annulus_sector(
			g, "Mid_Deck_" + str(wa[6]), MID_Y + float(wa[3]), 68.94, float(wa[2]),
			float(wa[4]), a0, a1, segs, str(wa[5]), 4.2, wa[7] as Color,
			true, LAYER_WALKABLE, str(wa[5]) == "cobble_street"
		)

	# North Gate TowerAprons & Threshold Decks
	_mats.add_annulus_sector(
		g, "Mid_Deck_NorthGateTowerApronL", MID_Y + 0.025, 88.00, 91.74, 9.25,
		264.00, 267.32, 2, "cobble_street", 4.2, Color.WHITE, true, LAYER_WALKABLE, true
	)
	_mats.add_annulus_sector(
		g, "Mid_Deck_NorthGateTowerApronR", MID_Y + 0.025, 88.00, 91.74, 9.25,
		272.68, 276.00, 2, "cobble_street", 4.2, Color.WHITE, true, LAYER_WALKABLE, true
	)
	_build_north_gate_threshold_decks(g)

	# West Gate TowerAprons (174..186 deg) & East Gate TowerAprons (354..366 deg) + Threshold Decks
	_mats.add_annulus_sector(
		g, "Mid_Deck_WestGateTowerApronS", MID_Y + 0.025, 88.00, 91.74, 9.25,
		174.00, 177.32, 2, "cobble_street", 4.2, Color.WHITE, true, LAYER_WALKABLE, true
	)
	_mats.add_annulus_sector(
		g, "Mid_Deck_WestGateTowerApronN", MID_Y + 0.025, 88.00, 91.74, 9.25,
		182.68, 186.00, 2, "cobble_street", 4.2, Color.WHITE, true, LAYER_WALKABLE, true
	)
	_mats.add_annulus_sector(
		g, "Mid_Deck_EastGateTowerApronN", MID_Y + 0.025, 88.00, 91.74, 9.25,
		354.00, 357.32, 2, "cobble_street", 4.2, Color.WHITE, true, LAYER_WALKABLE, true
	)
	_mats.add_annulus_sector(
		g, "Mid_Deck_EastGateTowerApronS", MID_Y + 0.025, 88.00, 91.74, 9.25,
		362.68, 366.00, 2, "cobble_street", 4.2, Color.WHITE, true, LAYER_WALKABLE, true
	)
	_build_side_gate_threshold_decks(g, "East", 1.0)
	_build_side_gate_threshold_decks(g, "West", -1.0)

	_build_mid_tavern_cutout_deck(g)
	_build_east_training_arena_and_bazaar(g)
	_build_north_twin_gatehouse(g)
	_build_side_twin_gatehouse(g, "East", EAST_GATE_POS, -90.0)
	_build_side_twin_gatehouse(g, "West", WEST_GATE_POS, 90.0)
	_build_mid_perimeter_walls_and_harbor_cliff(g)


func _build_side_gate_threshold_decks(parent: Node3D, dir_tag: String, x_sign: float) -> void:
	# Flush Y = +9.025m decks strictly disjoint (>= 0.04m) from East/WestGateLane (r <= 87.96),
	# TowerAprons (|z| >= 4.11), and East/West World Roads (|x| >= 91.54).
	var top_y: float = MID_Y + 0.025
	var deck_h: float = 9.25
	var cy: float = top_y - deck_h * 0.5
	var cx: float = x_sign * 89.74
	var dx: float = 3.48 # spans |x| in [88.00, 91.48]

	_mats.add_solid_prop_box(
		parent, "%sGateThreshold_Deck" % dir_tag,
		Vector3(cx, cy, 0.0), Vector3(dx, deck_h, 6.20), Vector3.ZERO,
		"cobble_street", 3.6, Color(1.02, 1.00, 0.96), LAYER_WALKABLE, true
	)
	for sgn_z: float in [-1.0, 1.0]:
		var z_tag: String = "L" if sgn_z < 0.0 else "R"
		_mats.add_solid_prop_box(
			parent, "Mid_Deck_%sGatePierApron_%s" % [dir_tag, z_tag],
			Vector3(cx, cy, sgn_z * 3.59), Vector3(dx, deck_h, 0.90), Vector3.ZERO,
			"cobble_street", 3.6, Color.WHITE, LAYER_WALKABLE, true
		)


func _build_side_twin_gatehouse(parent: Node3D, dir_tag: String, gate_pos: Vector3, rot_y_deg: float) -> void:
	var g: Node3D = Node3D.new()
	g.name = "%s_TwinTowerGatehouse" % dir_tag
	g.position = gate_pos
	g.rotation_degrees.y = rot_y_deg
	parent.add_child(g)

	var basis_w: Basis = Basis(Vector3.UP, deg_to_rad(rot_y_deg))

	for sgn: float in [-1.0, 1.0]:
		var tpos: Vector3 = Vector3(sgn * 6.2, 0.0, 0.0)
		var tname: String = "%sGateTower%s" % [dir_tag, "L" if sgn < 0.0 else "R"]
		_mats.add_solid_cylinder(g, tname + "_Plinth", tpos + Vector3(0.0, -0.10, 0.0), 2.85, 1.12, "curb_stone", 12, 3.2, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_cylinder(g, tname + "_Body", tpos + Vector3(0.0, 1.02, 0.0), 2.45, 7.60, "stone_foundation", 12, 3.5, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_cylinder(g, tname + "_Corbel", tpos + Vector3(0.0, 8.62, 0.0), 2.75, 0.60, "curb_stone", 12, 2.8, Color(0.98, 0.95, 0.90), LAYER_SOLID, true)
		for mi: int in range(8):
			var ma: float = float(mi) * TAU / 8.0
			var m_pos: Vector3 = tpos + Vector3(cos(ma) * 2.38, 9.57, sin(ma) * 2.38)
			_mats.add_solid_prop_box(
				g, "%s_Merlon_%d" % [tname, mi], m_pos, Vector3(0.68, 0.72, 0.44),
				Vector3(0.0, -rad_to_deg(ma) + 90.0, 0.0), "stone_foundation", 1.8, Color.WHITE, LAYER_SOLID, true
			)
		var ct: int = g.get_child_count()
		R27Props3D.add_3d_conical_turret(g, _mats, tname + "_Turret", tpos + Vector3(0.0, 9.25, 0.0), Vector3(1.18, 1.05, 1.18), 22.5, "roof_slate_blue", Color(0.90, 0.95, 1.0))
		for ci: int in range(ct, g.get_child_count()):
			_rename_child_meshes_prefix(g.get_child(ci), "Roof_")
		var cb_in: int = g.get_child_count()
		R30Kit.add_pennant_banner(g, _mats, tname + "_BannerIn", tpos + Vector3(0.0, 4.90, 2.58), 0.90, 2.05, 0.0, "crimson_gold", true)
		R30Kit.add_pennant_banner(g, _mats, tname + "_BannerOut", tpos + Vector3(0.0, 4.90, -2.58), 0.90, 2.05, 180.0, "crimson_gold", true)
		for ci: int in range(cb_in, g.get_child_count()):
			_rename_child_meshes_prefix(g.get_child(ci), "Banner_")

	# Piers, pier plinths, arch lintel, cap, merlons (6.18m clear passage width)
	_mats.add_solid_prop_box(g, "%sGatePierL" % dir_tag, Vector3(-3.45, 2.53, 0.0), Vector3(0.72, 5.18, 2.60), Vector3.ZERO, "curb_stone", 2.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "%sGatePierR" % dir_tag, Vector3( 3.45, 2.53, 0.0), Vector3(0.72, 5.18, 2.60), Vector3.ZERO, "curb_stone", 2.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "%sGatePierPlinthL" % dir_tag, Vector3(-3.45, 0.21, 0.0), Vector3(0.86, 0.42, 2.74), Vector3.ZERO, "stone_foundation", 2.4, Color(0.94, 0.92, 0.88), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "%sGatePierPlinthR" % dir_tag, Vector3( 3.45, 0.21, 0.0), Vector3(0.86, 0.42, 2.74), Vector3.ZERO, "stone_foundation", 2.4, Color(0.94, 0.92, 0.88), LAYER_SOLID, true)

	_mats.add_solid_prop_box(g, "%sGateArchLintel" % dir_tag, Vector3(0.0, 6.16, 0.0), Vector3(7.60, 2.08, 2.80), Vector3.ZERO, "stone_foundation", 3.5, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "%sGateArchCap" % dir_tag, Vector3(0.0, 7.36, 0.0), Vector3(7.80, 0.32, 3.10), Vector3.ZERO, "curb_stone", 3.0, Color.WHITE, LAYER_SOLID, true)
	for gmi: int in range(5):
		var gx: float = lerpf(-2.8, 2.8, float(gmi) / 4.0)
		_mats.add_solid_prop_box(g, "%sGateMerlon_%d" % [dir_tag, gmi], Vector3(gx, 7.82, 1.18), Vector3(0.76, 0.72, 0.44), Vector3.ZERO, "stone_foundation", 1.8, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(g, "%sGateMerlonBack_%d" % [dir_tag, gmi], Vector3(gx, 7.82, -1.18), Vector3(0.76, 0.72, 0.44), Vector3.ZERO, "stone_foundation", 1.8, Color.WHITE, LAYER_SOLID, true)

	# Heavy 3D Iron-Strapped Oak Gate Leaves swung wide open 74 deg inward (+Z_local)
	_build_open_side_gate_leaf(g, dir_tag, "L", Vector3(-3.16, 0.030, 1.38), 1.0, -GATE_DOOR_OPEN_DEG, gate_pos, basis_w)
	_build_open_side_gate_leaf(g, dir_tag, "R", Vector3( 3.16, 0.030, 1.38), -1.0, GATE_DOOR_OPEN_DEG, gate_pos, basis_w)

	for sgn_j: float in [-1.0, 1.0]:
		var ztag: String = "L" if sgn_j < 0.0 else "R"
		_mats.add_solid_prop_box(
			g, "%sGateHingeJamb_%s" % [dir_tag, ztag],
			Vector3(sgn_j * 3.25, 2.55, 1.35), Vector3(0.42, 4.26, 0.24), Vector3.ZERO,
			"curb_stone", 2.2, Color(0.92, 0.90, 0.86), LAYER_SOLID, true
		)
		var stop_local: Vector3 = Vector3(sgn_j * 2.66, 0.24, 4.25)
		_mats.add_solid_prop_box(
			g, "%sGateDoorstop_%s" % [dir_tag, ztag],
			stop_local, Vector3(0.48, 0.48, 0.48), Vector3(0.0, sgn_j * -16.0, 0.0),
			"curb_stone", 1.6, Color(0.95, 0.93, 0.89), LAYER_SOLID, true
		)
		_record_audit("%s_gate_doorstop_%s" % [dir_tag.to_lower(), ztag.to_lower()], "prop", gate_pos + (basis_w * stop_local), Vector3(0.48, 0.48, 0.48), MID_Y + 0.025, g)

	# Keep doorway center sightline unobstructed; mount twin side-pier windbells
	_add_hanging_windbell(g, "%sGatePierBell_L" % dir_tag, Vector3(-2.68, 5.20, 1.10), 0.7 if dir_tag == "East" else 1.4, 0.80)
	_add_hanging_windbell(g, "%sGatePierBell_R" % dir_tag, Vector3( 2.68, 5.20, 1.10), 1.3 if dir_tag == "East" else 2.0, 0.80)
	_record_audit("landmark_%s_gate_l" % dir_tag.to_lower(), "landmark", gate_pos + (basis_w * Vector3(-6.2, 0.0, 0.0)), Vector3(5.7, 12.2, 5.7), MID_Y, g)
	_record_audit("landmark_%s_gate_r" % dir_tag.to_lower(), "landmark", gate_pos + (basis_w * Vector3( 6.2, 0.0, 0.0)), Vector3(5.7, 12.2, 5.7), MID_Y, g)


func _build_open_side_gate_leaf(
	parent: Node3D, dir_tag: String, tag: String, hinge_local: Vector3, side_sign: float,
	open_yaw_deg: float, gate_origin: Vector3, gate_basis: Basis
) -> void:
	var piv: Node3D = Node3D.new()
	piv.name = "%sGateOpenDoor_%s" % [dir_tag, tag]
	piv.position = hinge_local
	piv.rotation_degrees.y = open_yaw_deg
	parent.add_child(piv)

	R30Kit._build_3d_door_leaf(piv, _mats, "DoorLeaf" + tag, side_sign, GATE_LEAF_W, GATE_LEAF_H, "smithy", true, false)

	var sb: StaticBody3D = StaticBody3D.new()
	sb.name = "%sGateOpenLeaf_%s_Col" % [dir_tag, tag]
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

	var mid_local: Vector3 = hinge_local + (Basis(Vector3.UP, deg_to_rad(open_yaw_deg)) * Vector3(side_sign * GATE_LEAF_W * 0.5, 0.0, 0.0))
	var mid_world: Vector3 = gate_origin + (gate_basis * mid_local)
	_record_audit("%s_gate_open_door_%s" % [dir_tag.to_lower(), tag.to_lower()], "prop", mid_world, Vector3(2.8, GATE_LEAF_H, 2.8), MID_Y + 0.025, piv)


func _build_mid_perimeter_walls_and_harbor_cliff(parent: Node3D) -> void:
	var g: Node3D = Node3D.new()
	g.name = "Perimeter_CurtainWallsAndHarborCliff"
	parent.add_child(g)

	# 4 Round Bastion Watchtowers on remaining W/N/E curtain wall (175 & 357 deg replaced by East/West Twin Gatehouses!)
	var watchtower_angs: Array[float] = [215.0, 242.0, 298.0, 325.0]
	for wi: int in range(watchtower_angs.size()):
		var wang: float = watchtower_angs[wi]
		_build_round_bastion_tower(g, "CurtainBastion_%d" % wi, _polar_v3(91.2, wang, MID_Y), 3.15, 8.6, "roof_slate_blue", Color(0.90, 0.95, 1.0))

	# Outer Curtain Wall segments opening 12-deg gaps at East (354..366), West (174..186), and North (264..276)
	var curtain_arcs: Array = [
		[149.8, 173.8, 6],
		[186.2, 211.6, 7],
		[218.4, 238.6, 5],
		[245.4, 263.6, 5],
		[276.4, 294.6, 5],
		[301.4, 321.6, 5],
		[328.4, 353.8, 6],
		[366.2, 390.2, 6],
	]
	for ci: int in range(curtain_arcs.size()):
		var ca: Array = curtain_arcs[ci] as Array
		_build_crenellated_wall_arc(g, "CurtainWall_%d" % ci, MID_Y, 91.2, 1.45, 5.2, float(ca[0]), float(ca[1]), int(ca[2]))

	for sf: Variant in [
		["HarborSeaFort_E", _polar_v3(92.4,  32.0, HARBOR_Y)],
		["HarborSeaFort_W", _polar_v3(92.4, 148.0, HARBOR_Y)],
	]:
		var fa: Array = sf as Array
		_build_round_bastion_tower(g, str(fa[0]), fa[1] as Vector3, 3.30, 14.6, "roof_terracotta", Color(1.0, 0.94, 0.88))

	var harbor_cliff_arcs: Array = [
		[ 33.8,  39.8,  3],
		[ 48.2,  91.5, 12],
		[100.5, 134.0, 10],
		[142.0, 146.2,  2],
	]
	for hi: int in range(harbor_cliff_arcs.size()):
		var ha: Array = harbor_cliff_arcs[hi] as Array
		_add_curved_retaining_wall_arc(g, "HarborCliffWall_%d" % hi, HARBOR_Y - 0.10, MID_Y - 0.06, 91.55, 0.88, float(ha[0]), float(ha[1]), int(ha[2]), "water_stone_moss", true)
		_add_curbed_balustrade_arc(g, "HarborUpperBal_%d" % hi, MID_Y, 91.42, float(ha[0]), float(ha[1]), int(ha[2]), 1.05)

	for notch_spec: Variant in [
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

	var h_vine_angs: Array[float] = [58.5, 86.5, 122.5]
	for hvi: int in range(h_vine_angs.size()):
		var vang: float = h_vine_angs[hvi]
		var vn: Node3D = R28Trees.add_3d_cliff_vine(g, _mats, "HarborCliffVine_%d" % hvi, _polar_v3(92.06, vang, MID_Y - 0.35), Vector3(1.15, 1.25, 1.0), 90.0 - vang)
		_upgrade_foliage_to_r29_low_sway(vn)


func _build_r33_retaining_wall_relief() -> void:
	super._build_r33_retaining_wall_relief()
	if _root == null:
		return
	var relief_group: Node = _root.get_node_or_null("R33_RetainingWallRelief")
	if relief_group == null:
		return
	var to_remove: Array[Node] = []
	for ch: Node in relief_group.get_children():
		if String(ch.name).begins_with("R33_Coast"):
			to_remove.append(ch)
	for rm: Node in to_remove:
		_disable_and_free_node(rm)
		relief_group.remove_child(rm)
		rm.queue_free()


func _disable_and_free_node(node: Node) -> void:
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


func _build_tier0_harbor_and_skirts() -> void:
	var g: Node3D = _make_group("Tier0_HarborBayAndSkirts")

	# A. R32 South Harbor Quay Deck Sectors (+32..+148 deg) with Lagoon Pools preserved 100%
	var quay_wedges: Array = [
		[ 32.08,  40.42, 91.96, 111.96, "HarborQuay_E", 3],
		[ 40.50,  47.50, 91.96, 111.96, "HarborQuay_StairE", 3],
		[ 47.58,  67.42, 91.96, 111.96, "HarborQuay_MainE", 6],
		[ 67.50,  92.12, 91.96,  97.46, "HarborQuay_LagoonE_Inner", 8],
		[ 67.50,  92.12, 107.84, 111.96, "HarborQuay_LagoonE_Outer", 8],
		[ 92.20,  99.80, 91.96, 111.96, "HarborQuay_StairS", 3],
		[ 99.88, 113.50, 91.96,  97.46, "HarborQuay_LagoonW_Inner", 5],
		[ 99.88, 113.50, 107.84, 111.96, "HarborQuay_LagoonW_Outer", 5],
		[113.58, 133.42, 91.96, 111.96, "HarborQuay_West", 6],
		[142.58, 147.92, 91.96, 111.96, "HarborQuay_FarW", 2],
	]
	for qw: Variant in quay_wedges:
		var qa: Array = qw as Array
		_mats.add_annulus_sector(g, str(qa[4]) + "_Deck", HARBOR_Y, float(qa[2]), float(qa[3]), 3.85, float(qa[0]), float(qa[1]), int(qa[5]), "plaza_flagstone", 4.2, Color(0.99, 0.96, 0.91), true, LAYER_WALKABLE, false)
	_mats.add_annulus_sector(g, "HarborQuay_StairE_NotchFloor_Deck", HARBOR_Y, 87.96, 91.92, 3.85, 40.50, 47.50, 3, "plaza_flagstone", 4.2, Color(0.99, 0.96, 0.91), true, LAYER_WALKABLE, false)
	_mats.add_annulus_sector(g, "HarborQuay_StairS_NotchFloor_Deck", HARBOR_Y, 85.46, 91.92, 3.85, 92.20, 99.80, 3, "plaza_flagstone", 4.2, Color(0.99, 0.96, 0.91), true, LAYER_WALKABLE, false)

	# B. South-Only Harbor & Lagoon Seabed (NO W/N/E coastal seabed)
	_mats.add_annulus_sector(g, "HarborSeabed_Bay", SEABED_Y, 112.02, 154.96, 0.15, 32.04, 147.96, 30, "water_stone_moss", 8.0, Color(0.28, 0.36, 0.40), true, LAYER_SOLID, false)
	_mats.add_annulus_sector(g, "HarborSeabed_Plunge", SEABED_Y, 92.00, 111.96, 0.15, 134.15, 141.85, 4, "water_stone_moss", 6.0, Color(0.28, 0.36, 0.40), true, LAYER_SOLID, false)
	_mats.add_annulus_sector(g, "HarborSeabed_LagoonE", SEABED_Y, 97.50, 107.80, 0.15, 67.50, 92.12, 8, "water_stone_moss", 6.0, Color(0.28, 0.36, 0.40), true, LAYER_SOLID, false)
	_mats.add_annulus_sector(g, "HarborSeabed_LagoonW", SEABED_Y, 97.50, 107.80, 0.15, 99.88, 113.50, 5, "water_stone_moss", 6.0, Color(0.28, 0.36, 0.40), true, LAYER_SOLID, false)

	# C. South-Only Emerald Bay & Lagoon Water (-0.70m, strictly +32..+148 deg; NO W/N/E coastal water!)
	_build_bay_water_sector(g, "HarborBayWater_Main", WATER_Y, 112.02, 154.96, 32.00, 148.00, 32)
	_build_bay_water_sector(g, "HarborBayWater_PlungeLagoon", WATER_Y, 92.00, 111.96, 133.80, 142.20, 5)
	_build_bay_water_sector(g, "HarborBayWater_LagoonE", WATER_Y, 97.48, 107.82, 67.50, 92.12, 8)
	_build_bay_water_sector(g, "HarborBayWater_LagoonW", WATER_Y, 97.48, 107.82, 99.88, 113.50, 5)

	# Lagoon curbs & plunge basin rocks/walls
	_add_quay_bollard_guard_arc(g, "LagoonInnerCurbE", HARBOR_Y, 97.10, 67.50, 92.00, 6)
	_add_quay_bollard_guard_arc(g, "LagoonOuterCurbE", HARBOR_Y, 108.20, 67.50, 85.50, 5)
	_add_quay_bollard_guard_arc(g, "LagoonInnerCurbW", HARBOR_Y, 97.10, 100.00, 113.40, 4)
	_add_quay_bollard_guard_arc(g, "LagoonOuterCurbW", HARBOR_Y, 108.20, 100.00, 113.40, 4)

	for pr_spec: Variant in [
		["PlungeRock_E1", 93.4, 134.25, WATER_Y - 0.55, Vector3(0.74, 0.72, 0.80),  18.0, false],
		["PlungeRock_E2", 99.0, 134.15, WATER_Y - 0.42, Vector3(0.95, 0.85, 0.88), -28.0, true],
		["PlungeRock_E3", 102.8, 134.35, WATER_Y - 0.62, Vector3(0.68, 0.58, 0.72), 42.0, false],
		["PlungeRock_E4", 106.5, 134.10, WATER_Y - 0.48, Vector3(0.88, 0.76, 0.82), -14.0, true],
		["PlungeRock_E5", 110.2, 134.45, WATER_Y - 0.68, Vector3(0.62, 0.52, 0.65), 62.0, false],
		["PlungeRock_W1", 93.4, 141.75, WATER_Y - 0.55, Vector3(0.76, 0.74, 0.78), -22.0, false],
		["PlungeRock_W2", 99.0, 141.85, WATER_Y - 0.42, Vector3(0.92, 0.84, 0.90),  34.0, true],
		["PlungeRock_W3", 102.8, 141.65, WATER_Y - 0.62, Vector3(0.65, 0.56, 0.70), -46.0, false],
		["PlungeRock_W4", 106.5, 141.90, WATER_Y - 0.48, Vector3(0.86, 0.74, 0.84),  16.0, true],
		["PlungeRock_W5", 110.2, 141.55, WATER_Y - 0.68, Vector3(0.60, 0.50, 0.64), -58.0, false],
		["PlungeShelf_C1", 95.6, 136.20, WATER_Y - 0.82, Vector3(0.72, 0.48, 0.68), 11.0, false],
		["PlungeShelf_C2", 95.4, 139.80, WATER_Y - 0.82, Vector3(0.70, 0.46, 0.66), -19.0, false],
	]:
		var pra: Array = pr_spec as Array
		_add_river_boulder_with_col(g, str(pra[0]), _polar_v3(float(pra[1]), float(pra[2]), float(pra[3])), pra[4] as Vector3, float(pra[5]), bool(pra[6]), WATER_Y + 0.55)

	for lwall: Variant in [["PlungeQuayWall_E", 133.15, 133.76], ["PlungeQuayWall_W", 142.85, 142.24]]:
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

	# D. Replace W/N/E Coastal Ocean with Grounded Mainland Plateaus (Y = 9.0m, bot = -4.15m)
	#    + Stepped Sea-Facing Cliff Masonry at ~149 deg & ~31 deg (0 ZF2!)
	_build_three_side_mainland_plateaus(g)

	# E. 2 Wide Harbor Stairs
	_build_two_flight_radial_stair(g, "HarborStair_S", 96.0, 101.5, HARBOR_Y, 93.5, 4.5, 85.5, MID_Y, 6.0, 12, HARBOR_Y)
	_build_two_flight_radial_stair(g, "HarborStair_E", 44.0, 104.0, HARBOR_Y, 96.0, 4.5, 88.0, MID_Y, 5.6, 12, HARBOR_Y)

	# F. Quay Bollard Guardrails
	for qga: Variant in [
		[ 33.5,  72.6,  8],
		[ 77.4,  93.4,  4],
		[ 98.6, 111.6,  4],
		[116.4, 133.2,  5],
		[142.8, 146.5,  2],
	]:
		var qa: Array = qga as Array
		_add_quay_bollard_guard_arc(g, "QuayGuard_%.0f" % float(qa[0]), HARBOR_Y, 111.75, float(qa[0]), float(qa[1]), int(qa[2]))

	# Invisible 2.2m water-edge safety guardrails sparing the 2 South Bay passages & pier stairs
	_add_harbor_water_edge_guardrails(g)

	# G. 3 Cargo Piers
	_build_radial_cargo_pier(g, "CargoPier_East",    75.0, 111.4, 125.5, 4.6)
	_build_radial_cargo_pier(g, "CargoPier_Center",  96.0, 111.4, 127.0, 5.0)
	_build_radial_cargo_pier(g, "CargoPier_West",   114.0, 111.4, 125.5, 4.6)

	# H. Sailboats & Grand Galleon
	var sb_e_pos: Vector3 = _polar_v3(133.5, 63.0, WATER_Y + 0.22)
	var sb_e: Node3D = _build_solid_pixel_sailboat(g, "Sailboat_EastBay", sb_e_pos, -42.0, 1.08, false, false)
	_sailboats.append({"node": sb_e, "base_pos": sb_e_pos, "base_yaw": -42.0, "phase": 0.4})

	var gal_pos: Vector3 = _polar_v3(137.5, 85.0, WATER_Y + 0.25)
	var galleon: Node3D = _build_solid_pixel_sailboat(g, "GrandGalleon_Bay", gal_pos, -72.0, 1.32, false, true)
	_sailboats.append({"node": galleon, "base_pos": gal_pos, "base_yaw": -72.0, "phase": 1.6})

	var sb_w_pos: Vector3 = _polar_v3(134.0, 106.0, WATER_Y + 0.22)
	var sb_w: Node3D = _build_solid_pixel_sailboat(g, "Sailboat_WestBay", sb_w_pos, 38.0, 1.12, true, false)
	_sailboats.append({"node": sb_w, "base_pos": sb_w_pos, "base_yaw": 38.0, "phase": 2.9})

	_build_harbor_waterwheel_fish_market(g)
	_build_harbor_lighthouse(g)


func _build_three_side_mainland_plateaus(parent: Node3D) -> void:
	var g: Node3D = Node3D.new()
	g.name = "Mainland_WNE_Plateaus"
	parent.add_child(g)

	var meadow_tint: Color = Color(0.97, 1.01, 0.93)

	# 1. WSW & ESE plateaus hugging outside HarborSeaFort_W/E (r >= 96.24, 149.2..150.54 & 389.46..390.80)
	_mats.add_annulus_sector(g, "Mainland_WSW_FortOut_Deck", MID_Y, 96.24, 160.0, MID_Y - SKIRT_BOT_Y, 149.20, 150.54, 2, "grass_terrace_wheat", 5.2, meadow_tint, true, LAYER_WALKABLE | LAYER_SOLID, false)
	_mats.add_annulus_sector(g, "Mainland_ESE_FortOut_Deck", MID_Y, 96.24, 160.0, MID_Y - SKIRT_BOT_Y, 389.46, 390.80, 2, "grass_terrace_wheat", 5.2, meadow_tint, true, LAYER_WALKABLE | LAYER_SOLID, false)

	# 2. Main WSW / ESE meadows outside curtain wall (r = 92.04..160.0)
	_mats.add_annulus_sector(g, "Mainland_WSW_Meadow_Deck", MID_Y, 92.04, 160.0, MID_Y - SKIRT_BOT_Y, 150.60, 155.56, 3, "grass_terrace_wheat", 5.2, meadow_tint, true, LAYER_WALKABLE | LAYER_SOLID, false)
	_mats.add_annulus_sector(g, "Mainland_ESE_Meadow_Deck", MID_Y, 92.04, 160.0, MID_Y - SKIRT_BOT_Y, 384.44, 389.40, 3, "grass_terrace_wheat", 5.2, meadow_tint, true, LAYER_WALKABLE | LAYER_SOLID, false)

	# 3. Road-corner wedges stopping >= 0.04m clear of East/West Road Z = +-38.0m
	_add_clipped_radial_plateau(g, "Mainland_WSW_RoadCorner", 155.62, 166.22, 5, 92.04, 160.0, -999.0, 999.0, 38.04, 999.0, MID_Y, SKIRT_BOT_Y, "grass_terrace_wheat", 5.2, meadow_tint, LAYER_WALKABLE | LAYER_SOLID)
	_add_clipped_radial_plateau(g, "Mainland_WNW_RoadCorner", 193.78, 204.38, 5, 92.04, 160.0, -999.0, 999.0, -999.0, -38.04, MID_Y, SKIRT_BOT_Y, "grass_terrace_wheat", 5.2, meadow_tint, LAYER_WALKABLE | LAYER_SOLID)
	_add_clipped_radial_plateau(g, "Mainland_ENE_RoadCorner", 335.62, 346.22, 5, 92.04, 160.0, -999.0, 999.0, -999.0, -38.04, MID_Y, SKIRT_BOT_Y, "grass_terrace_wheat", 5.2, meadow_tint, LAYER_WALKABLE | LAYER_SOLID)
	_add_clipped_radial_plateau(g, "Mainland_ESE_RoadCorner", 373.78, 384.38, 5, 92.04, 160.0, -999.0, 999.0, 38.04, 999.0, MID_Y, SKIRT_BOT_Y, "grass_terrace_wheat", 5.2, meadow_tint, LAYER_WALKABLE | LAYER_SOLID)

	# 4. Crescent gap fillers between r = 92.04m curtain outer circle and |x| = 91.76m road start (|z| in [9.8, 37.96])
	for fspec: Variant in [
		["Mainland_WestRoadSeam_S", -1.0,  9.80,  37.96],
		["Mainland_WestRoadSeam_N", -1.0, -37.96, -9.80],
		["Mainland_EastRoadSeam_S",  1.0,  9.80,  37.96],
		["Mainland_EastRoadSeam_N",  1.0, -37.96, -9.80],
	]:
		var fa: Array = fspec as Array
		_add_circle_to_x_seam_strip(g, str(fa[0]), float(fa[1]), 92.04, 91.76, float(fa[2]), float(fa[3]), 6, MID_Y, SKIRT_BOT_Y, "grass_terrace_wheat", 4.8, meadow_tint)

	# 5. Broad NW & NE Mainland Plateaus (r = 92.04..160.0m, clipped z >= -153.40 and |x| >= 8.24)
	_add_clipped_radial_plateau(g, "Mainland_NW_Plateau", 204.44, 252.96, 12, 92.04, 160.0, -999.0, -8.24, -153.40, 999.0, MID_Y, SKIRT_BOT_Y, "grass_terrace_wheat", 5.2, meadow_tint, LAYER_WALKABLE | LAYER_SOLID)
	_add_clipped_radial_plateau(g, "Mainland_N_FlankW",   253.04, 265.16,  6, 92.04, 160.0, -999.0, -8.24, -153.40, 999.0, MID_Y, SKIRT_BOT_Y, "grass_terrace_wheat", 5.0, meadow_tint, LAYER_WALKABLE | LAYER_SOLID)
	_add_clipped_radial_plateau(g, "Mainland_N_FlankE",   274.84, 286.96,  6, 92.04, 160.0,  8.24,  999.0, -153.40, 999.0, MID_Y, SKIRT_BOT_Y, "grass_terrace_wheat", 5.0, meadow_tint, LAYER_WALKABLE | LAYER_SOLID)
	_add_clipped_radial_plateau(g, "Mainland_NE_Plateau", 287.04, 335.56, 12, 92.04, 160.0,  8.24,  999.0, -153.40, 999.0, MID_Y, SKIRT_BOT_Y, "grass_terrace_wheat", 5.2, meadow_tint, LAYER_WALKABLE | LAYER_SOLID)

	# Fill wedge between ang = 265.16 / 274.84 and |x| = 8.24 strictly clear of neighbors & 0.04m stepped down (0 ZF2!)
	for nsgn: float in [-1.0, 1.0]:
		var ntag: String = "W" if nsgn < 0.0 else "E"
		var ang_edge: float = deg_to_rad(265.30 if nsgn < 0.0 else 274.70)
		var x_a0: float = 105.0 * cos(ang_edge)
		var z_a0: float = 105.0 * sin(ang_edge)
		var r_a1: float = minf(159.85, -153.20 / sin(ang_edge))
		var x_a1: float = r_a1 * cos(ang_edge)
		var z_a1: float = r_a1 * sin(ang_edge)
		var x_in: float = nsgn * 8.40
		var y_seam_top: float = MID_Y - 0.04
		var pts_tri: Array[Vector3]
		if nsgn < 0.0:
			pts_tri = [
				Vector3(x_a1, SKIRT_BOT_Y, z_a1), Vector3(x_in, SKIRT_BOT_Y, z_a1),
				Vector3(x_in, y_seam_top, z_a1), Vector3(x_a1, y_seam_top, z_a1),
				Vector3(x_a0, SKIRT_BOT_Y, z_a0), Vector3(x_in, SKIRT_BOT_Y, z_a0),
				Vector3(x_in, y_seam_top, z_a0), Vector3(x_a0, y_seam_top, z_a0),
			]
		else:
			pts_tri = [
				Vector3(x_in, SKIRT_BOT_Y, z_a1), Vector3(x_a1, SKIRT_BOT_Y, z_a1),
				Vector3(x_a1, y_seam_top, z_a1), Vector3(x_in, y_seam_top, z_a1),
				Vector3(x_in, SKIRT_BOT_Y, z_a0), Vector3(x_a0, SKIRT_BOT_Y, z_a0),
				Vector3(x_a0, y_seam_top, z_a0), Vector3(x_in, y_seam_top, z_a0),
			]
		_build_convex_prism(g, "Mainland_N_PromSeam_%s_Deck" % ntag, pts_tri, "grass_terrace_wheat", 4.8, meadow_tint, LAYER_WALKABLE | LAYER_SOLID, true)

	# 6. Stepped Sea-Facing Cliff Masonry at ~149 deg (West) & ~31 deg (East) junctions
	var cliff_tint: Color = Color(0.86, 0.88, 0.86)
	_mats.add_annulus_sector(g, "SeaJunctionCliff_W_Upper", 4.80, 96.24, 160.0, 4.80 - SKIRT_BOT_Y, 148.62, 149.14, 5, "r36_outskirts_cliff_rock", 4.6, cliff_tint, true, LAYER_SOLID, false)
	_mats.add_annulus_sector(g, "SeaJunctionCliff_W_Lower", 1.60, 96.24, 160.0, 1.60 - SKIRT_BOT_Y, 148.06, 148.56, 5, "r36_outskirts_cliff_rock", 4.8, cliff_tint * 0.92, true, LAYER_SOLID, false)

	_mats.add_annulus_sector(g, "SeaJunctionCliff_E_Upper", 4.80, 96.24, 160.0, 4.80 - SKIRT_BOT_Y, 390.86, 391.38, 5, "r36_outskirts_cliff_rock", 4.6, cliff_tint, true, LAYER_SOLID, false)
	_mats.add_annulus_sector(g, "SeaJunctionCliff_E_Lower", 1.60, 96.24, 160.0, 1.60 - SKIRT_BOT_Y, 391.44, 391.94, 5, "r36_outskirts_cliff_rock", 4.8, cliff_tint * 0.92, true, LAYER_SOLID, false)

	# Sea-junction boulders, rustic cliff parapet rails, and 2.2m cliff-crest guardrails at ~149 deg & ~31 deg
	for j_spec: Variant in [
		["West", 149.45, 147.40, 147.85],
		["East",  30.55,  32.60,  32.15],
	]:
		var ja: Array = j_spec as Array
		var jtag: String = str(ja[0])
		var crest_ang: float = float(ja[1])
		var rock_low_ang: float = float(ja[2])
		var rock_hi_ang: float = float(ja[3])
		var rail_a: Vector2 = _polar_xz(96.6, crest_ang)
		var rail_b: Vector2 = _polar_xz(159.1, crest_ang)
		var rmid: Vector2 = (rail_a + rail_b) * 0.5
		var rdelta: Vector2 = rail_b - rail_a
		var rlen: float = rdelta.length()
		var ryaw: float = rad_to_deg(atan2(-rdelta.y, rdelta.x))
		_mats.add_world_collider_box(g, "SeaJunctionGuard_%s" % jtag, Vector3(rmid.x, MID_Y + 1.10, rmid.y), Vector3(rlen, 2.20, 0.44), ryaw, LAYER_GUARDRAIL, true)
		var n_posts: int = 12
		for pi: int in range(n_posts + 1):
			var rp2: Vector2 = rail_a.lerp(rail_b, float(pi) / float(n_posts))
			# Center at MID_Y + 0.56 (height 1.06 -> bot = MID_Y + 0.03) strictly clear of ground top & FortOut edges
			_mats.add_solid_prop_box(g, "SeaJunctionPost_%s_%d" % [jtag, pi], Vector3(rp2.x, MID_Y + 0.56, rp2.y), Vector3(0.24, 1.06, 0.24), Vector3(0.0, ryaw, 0.0), "timber_beam_dark", 1.6, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)
		_mats.add_solid_prop_box(g, "SeaJunctionRailTop_%s" % jtag, Vector3(rmid.x, MID_Y + 0.94, rmid.y), Vector3(maxf(0.4, rlen - 0.16), 0.14, 0.16), Vector3(0.0, ryaw, 0.0), "wood_oak_furniture", 2.0, Color(0.95, 0.88, 0.78), LAYER_SOLID | LAYER_GUARDRAIL, true)
		_mats.add_solid_prop_box(g, "SeaJunctionRailMid_%s" % jtag, Vector3(rmid.x, MID_Y + 0.52, rmid.y), Vector3(maxf(0.4, rlen - 0.16), 0.12, 0.14), Vector3(0.0, ryaw, 0.0), "wood_oak_furniture", 2.0, Color(0.95, 0.88, 0.78), LAYER_SOLID | LAYER_GUARDRAIL, true)
		for bi: int in range(5):
			var br: float = 155.2 if bi == 4 else lerpf(104.0, 144.0, float(bi) / 3.0)
			var is_even: bool = (bi % 2 == 0)
			var by: float = 1.68 if is_even else 4.92
			var bang: float = (rock_low_ang if is_even else rock_hi_ang)
			_add_river_boulder_with_col(g, "SeaJunctionRock_%s_%d" % [jtag, bi], _polar_v3(br, bang, by), Vector3(1.35, 1.25, 1.25), bang + float(bi) * 28.0, is_even, WATER_Y + 0.9)

	# 7. Outer r = 159.35m mainland perimeter timber fences + 2.2m guardrails on outer rims (skipping NW/NE corner joins)
	for rim_arc: Variant in [
		["WSW", 149.6, 165.4, 6],
		["WNW", 194.6, 236.2, 12],
		["ENE", 303.8, 345.4, 12],
		["ESE", 374.6, 390.4, 6],
	]:
		var ra: Array = rim_arc as Array
		_add_outer_meadow_guard_arc(g, "MainlandRimGuard_%s" % str(ra[0]), MID_Y, 159.35, float(ra[1]), float(ra[2]), int(ra[3]))


func _add_harbor_water_edge_guardrails(parent: Node3D) -> void:
	# Invisible 2.2m LAYER_GUARDRAIL along South Harbor Quay & Lagoon water edges,
	# strictly sparing the 2 South Bay passages (`x in [-17.5, -8.5], z >= 118` and
	# `x in [27.0, 42.5], z >= 115`) and pier entrances / stairs / Gazebo ramp!
	var gh: float = 2.20
	var cy: float = HARBOR_Y + gh * 0.5

	for arc_spec: Variant in [
		["QuayE",    111.78, 32.2,  72.6, 8],
		["QuayME",   111.78, 77.4,  93.4, 4],
		["QuayMW",   111.78, 98.6, 111.6, 4],
		["QuayW",    111.78, 116.4, 133.2, 5],
		["QuayFarW", 111.78, 142.8, 147.8, 2],
		["LagInE",    97.10,  67.5,  92.0, 6],
		["LagOutE",  108.20,  67.5,  85.5, 5],
		["LagInW",    97.10, 100.0, 113.4, 4],
		["LagOutW",  108.20, 100.0, 113.4, 4],
	]:
		var aa: Array = arc_spec as Array
		var rad: float = float(aa[1])
		var a0: float = float(aa[2])
		var a1: float = float(aa[3])
		var segs: int = int(aa[4])
		var d_ang: float = (a1 - a0) / float(segs)
		var chord: float = 2.0 * rad * sin(deg_to_rad(d_ang * 0.5))
		for si: int in range(segs):
			var a_mid: float = a0 + (float(si) + 0.5) * d_ang
			var p_xz: Vector2 = _polar_xz(rad, a_mid)
			_mats.add_world_collider_box(
				parent, "HarborWaterGuard_%s_%d" % [str(aa[0]), si],
				Vector3(p_xz.x, cy, p_xz.y), Vector3(chord + 0.16, gh, 0.36), -a_mid + 90.0,
				LAYER_GUARDRAIL, true
			)

	# Lagoon radial sides & Plunge basin quay walls
	for rad_seg: Variant in [
		["LagSideE", 67.50, 97.25, 108.05],
		["LagSideW", 113.40, 97.25, 108.05],
		["PlungeE", 133.15, 92.30, 111.55],
		["PlungeW", 142.85, 92.30, 111.55],
	]:
		var rs: Array = rad_seg as Array
		var r_ang: float = float(rs[1])
		var p_a: Vector2 = _polar_xz(float(rs[2]), r_ang)
		var p_b: Vector2 = _polar_xz(float(rs[3]), r_ang)
		var mid: Vector2 = (p_a + p_b) * 0.5
		_mats.add_world_collider_box(
			parent, "HarborWaterGuard_%s" % str(rs[0]),
			Vector3(mid.x, cy, mid.y), Vector3(float(rs[3]) - float(rs[2]), gh, 0.36), -r_ang,
			LAYER_GUARDRAIL, true
		)

	# Pier side guardrails (2.2m height): West Pier full; East & Center Piers stop BEFORE z >= 115 / z >= 118!
	for pier_g: Variant in [
		["PierWest",   114.0, 111.5, 125.4, 4.6, true],
		["PierEast",    75.0, 111.5, 118.2, 4.6, false],
		["PierCenter",  96.0, 111.5, 118.0, 5.0, false],
	]:
		var pa: Array = pier_g as Array
		var pang: float = float(pa[1])
		var r0: float = float(pa[2])
		var r1: float = float(pa[3])
		var pw: float = float(pa[4])
		var has_tip: bool = bool(pa[5])
		var dir_v: Vector2 = _polar_xz(1.0, pang)
		var right_v: Vector2 = Vector2(-dir_v.y, dir_v.x)
		var mid_r: float = (r0 + r1) * 0.5
		var plen: float = r1 - r0
		var yaw_p: float = 90.0 - pang
		for sgn_l: float in [-1.0, 1.0]:
			var pos2: Vector2 = dir_v * mid_r + right_v * (sgn_l * (pw * 0.46))
			_mats.add_world_collider_box(
				parent, "HarborWaterGuard_%s_%d" % [str(pa[0]), int(sgn_l)],
				Vector3(pos2.x, cy, pos2.y), Vector3(0.30, gh, plen), yaw_p,
				LAYER_GUARDRAIL, true
			)
		if has_tip:
			var tip2: Vector2 = dir_v * (r1 - 0.25)
			_mats.add_world_collider_box(
				parent, "HarborWaterGuard_%s_Tip" % str(pa[0]),
				Vector3(tip2.x, cy, tip2.y), Vector3(pw * 0.90, gh, 0.32), yaw_p,
				LAYER_GUARDRAIL, true
			)


func _add_outer_meadow_guard_arc(
	parent: Node3D, prefix: String, base_y: float, radius: float, ang0_deg: float, ang1_deg: float, segs: int
) -> void:
	var n_segs: int = maxi(1, segs)
	var d_ang: float = (ang1_deg - ang0_deg) / float(n_segs)
	var chord: float = 2.0 * radius * sin(deg_to_rad(absf(d_ang) * 0.5))
	for si: int in range(n_segs):
		var a_mid: float = ang0_deg + (float(si) + 0.5) * d_ang
		var p_xz: Vector2 = _polar_xz(radius, a_mid)
		var yaw_t: float = -a_mid + 90.0
		var rail_len: float = maxf(0.25, chord - 0.18)
		_mats.add_solid_prop_box(parent, "%s_Rail_%d" % [prefix, si], Vector3(p_xz.x, base_y + 0.88, p_xz.y), Vector3(rail_len, 0.14, 0.14), Vector3(0.0, yaw_t, 0.0), "wood_oak_furniture", 2.0, Color(0.95, 0.88, 0.78), LAYER_SOLID | LAYER_GUARDRAIL, true)
		_mats.add_solid_prop_box(parent, "%s_RailLow_%d" % [prefix, si], Vector3(p_xz.x, base_y + 0.46, p_xz.y), Vector3(rail_len, 0.12, 0.12), Vector3(0.0, yaw_t, 0.0), "wood_oak_furniture", 2.0, Color(0.95, 0.88, 0.78), LAYER_SOLID | LAYER_GUARDRAIL, true)
		_mats.add_world_collider_box(parent, "%s_Guard_%d" % [prefix, si], Vector3(p_xz.x, base_y + 1.10, p_xz.y), Vector3(chord + 0.10, 2.20, 0.36), yaw_t, LAYER_GUARDRAIL, true)
	for pi: int in range(n_segs + 1):
		var ap: float = ang0_deg + float(pi) * d_ang
		var b_xz: Vector2 = _polar_xz(radius, ap)
		_mats.add_solid_prop_box(parent, "%s_Post_%d" % [prefix, pi], Vector3(b_xz.x, base_y + 0.54, b_xz.y), Vector3(0.22, 1.04, 0.22), Vector3(0.0, -ap + 90.0, 0.0), "timber_beam_dark", 1.6, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)


func _add_clipped_radial_plateau(
	parent: Node3D, node_name: String,
	ang0_deg: float, ang1_deg: float, segs: int,
	r_in_base: float, r_out_base: float,
	x_min: float, x_max: float, z_min: float, z_max: float,
	y_top: float, y_bot: float, tex_key: String, tile_m: float, tint: Color, col_layer: int
) -> void:
	var n_segs: int = maxi(1, segs)
	var d_ang: float = (ang1_deg - ang0_deg) / float(n_segs)
	for si: int in range(n_segs):
		var a0: float = deg_to_rad(ang0_deg + float(si) * d_ang)
		var a1: float = deg_to_rad(ang0_deg + float(si + 1) * d_ang)
		var b0: Array[float] = _clipped_ray_r_bounds(a0, r_in_base, r_out_base, x_min, x_max, z_min, z_max)
		var b1: Array[float] = _clipped_ray_r_bounds(a1, r_in_base, r_out_base, x_min, x_max, z_min, z_max)
		var ri0: float = b0[0]
		var ro0: float = b0[1]
		var ri1: float = b1[0]
		var ro1: float = b1[1]
		if ro0 - ri0 < 0.25 or ro1 - ri1 < 0.25:
			continue
		var p_in0: Vector2 = Vector2(cos(a0) * ri0, sin(a0) * ri0)
		var p_out0: Vector2 = Vector2(cos(a0) * ro0, sin(a0) * ro0)
		var p_out1: Vector2 = Vector2(cos(a1) * ro1, sin(a1) * ro1)
		var p_in1: Vector2 = Vector2(cos(a1) * ri1, sin(a1) * ri1)
		var pts: Array[Vector3] = [
			Vector3(p_in0.x,  y_bot, p_in0.y),
			Vector3(p_out0.x, y_bot, p_out0.y),
			Vector3(p_out0.x, y_top, p_out0.y),
			Vector3(p_in0.x,  y_top, p_in0.y),
			Vector3(p_in1.x,  y_bot, p_in1.y),
			Vector3(p_out1.x, y_bot, p_out1.y),
			Vector3(p_out1.x, y_top, p_out1.y),
			Vector3(p_in1.x,  y_top, p_in1.y),
		]
		_build_convex_prism(parent, "%s_%d_Deck" % [node_name, si], pts, tex_key, tile_m, tint, col_layer, true)


func _clipped_ray_r_bounds(
	ang_rad: float, r_in: float, r_out: float,
	x_min: float, x_max: float, z_min: float, z_max: float
) -> Array[float]:
	var ca: float = cos(ang_rad)
	var sa: float = sin(ang_rad)
	var lo: float = r_in
	var hi: float = r_out
	for plane_spec: Array in [
		[ca, x_min, 1.0],
		[ca, x_max, -1.0],
		[sa, z_min, 1.0],
		[sa, z_max, -1.0],
	]:
		var coeff: float = float(plane_spec[0]) * float(plane_spec[2])
		var rhs: float = float(plane_spec[1]) * float(plane_spec[2])
		if absf(coeff) > 1e-4:
			var r_hit: float = rhs / coeff
			if coeff > 0.0:
				lo = maxf(lo, r_hit)
			else:
				hi = minf(hi, r_hit)
		else:
			if 0.0 < rhs:
				hi = lo - 1.0
	return [lo, hi]


func _add_circle_to_x_seam_strip(
	parent: Node3D, node_name: String, x_sign: float, r_circle: float, x_edge_abs: float,
	z0: float, z1: float, segs: int, y_top: float, y_bot: float,
	tex_key: String, tile_m: float, tint: Color
) -> void:
	for si: int in range(segs):
		var za: float = lerpf(z0, z1, float(si) / float(segs))
		var zb: float = lerpf(z0, z1, float(si + 1) / float(segs))
		var xa_c: float = x_sign * sqrt(maxf(0.0, r_circle * r_circle - za * za))
		var xb_c: float = x_sign * sqrt(maxf(0.0, r_circle * r_circle - zb * zb))
		var x_ed: float = x_sign * x_edge_abs
		if absf(x_ed - xa_c) < 0.04 or absf(x_ed - xb_c) < 0.04:
			continue
		var xa0: float = minf(xa_c, x_ed)
		var xa1: float = maxf(xa_c, x_ed)
		var xb0: float = minf(xb_c, x_ed)
		var xb1: float = maxf(xb_c, x_ed)
		var pts: Array[Vector3] = [
			Vector3(xa0, y_bot, za), Vector3(xa1, y_bot, za),
			Vector3(xa1, y_top, za), Vector3(xa0, y_top, za),
			Vector3(xb0, y_bot, zb), Vector3(xb1, y_bot, zb),
			Vector3(xb1, y_top, zb), Vector3(xb0, y_top, zb),
		]
		_build_convex_prism(parent, "%s_%d_Deck" % [node_name, si], pts, tex_key, tile_m, tint, LAYER_WALKABLE | LAYER_SOLID, true)


func _build_convex_prism(
	parent: Node3D, node_name: String, pts: Array[Vector3],
	tex_key: String, tile_m: float, tint: Color, col_layer: int, static_batch: bool = true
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
	_mats._register_mesh_for_batch(mi, static_batch)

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
		_mats._register_collider_for_batch(sb, static_batch)
	return mi
