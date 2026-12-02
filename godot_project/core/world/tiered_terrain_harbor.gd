extends RefCounted

## Core Tiered Terrain Harbor, Mainland Plateaus, 3D Grass Meadows, Curbs & Retaining Wall Relief Helper.
## Owned by `TieredTerrainBuilder` (`res://core/world/tiered_terrain_builder.gd`).
## NOTE: Intentionally omits `class_name` to prevent cyclic preloads.

var _tb: Node = null
var _r41_north_terrain_mat: Material = null
var _sage_shrub_mat_cache: Dictionary = {}


func _init(tb: Node = null) -> void:
	_tb = tb


func _build_tier0_harbor_and_skirts() -> void:
	var g: Node3D = _tb._make_group("Tier0_HarborBayAndSkirts")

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
		_tb._mats.add_annulus_sector(g, str(qa[4]) + "_Deck", _tb.HARBOR_Y, float(qa[2]), float(qa[3]), 3.85, float(qa[0]), float(qa[1]), int(qa[5]), "plaza_flagstone", 4.2, Color(0.99, 0.96, 0.91), true, _tb.LAYER_WALKABLE, false)
	_tb._mats.add_annulus_sector(g, "HarborQuay_StairE_NotchFloor_Deck", _tb.HARBOR_Y, 87.96, 91.92, 3.85, 40.50, 47.50, 3, "plaza_flagstone", 4.2, Color(0.99, 0.96, 0.91), true, _tb.LAYER_WALKABLE, false)
	_tb._mats.add_annulus_sector(g, "HarborQuay_StairS_NotchFloor_Deck", _tb.HARBOR_Y, 85.46, 91.92, 3.85, 92.20, 99.80, 3, "plaza_flagstone", 4.2, Color(0.99, 0.96, 0.91), true, _tb.LAYER_WALKABLE, false)

	# B. South-Only Harbor & Lagoon Seabed (NO W/N/E coastal seabed)
	_tb._mats.add_annulus_sector(g, "HarborSeabed_Bay", _tb.SEABED_Y, 111.75, 154.96, 0.15, 32.04, 147.96, 30, "water_stone_moss", 8.0, Color(0.22, 0.30, 0.33), true, _tb.LAYER_SOLID, false)
	_tb._mats.add_annulus_sector(g, "HarborSeabed_Plunge", _tb.SEABED_Y, 92.00, 111.96, 0.15, 134.15, 141.85, 4, "water_stone_moss", 6.0, Color(0.22, 0.30, 0.33), true, _tb.LAYER_SOLID, false)
	_tb._mats.add_annulus_sector(g, "HarborSeabed_LagoonE", _tb.SEABED_Y, 97.10, 108.16, 0.15, 67.50, 92.12, 16, "water_stone_moss", 6.0, Color(0.18, 0.26, 0.28), true, _tb.LAYER_SOLID, false)
	_tb._mats.add_annulus_sector(g, "HarborSeabed_LagoonW", _tb.SEABED_Y, 97.10, 108.16, 0.15, 99.88, 113.50, 10, "water_stone_moss", 6.0, Color(0.18, 0.26, 0.28), true, _tb.LAYER_SOLID, false)

	# B2. Weathered dark stone canal coping & waterline facing covering quay side drops cleanly down to seabed (0 gap, 0 ZF2)
	for cwall_spec: Array in [
		["LagoonQuayWallE_In",  97.26,  97.54, 67.50,  92.12, 16],
		["LagoonQuayWallE_Out", 107.76, 108.04, 67.50,  92.12, 16],
		["LagoonQuayWallW_In",  97.26,  97.54, 99.88, 113.50, 10],
		["LagoonQuayWallW_Out", 107.76, 108.04, 99.88, 113.50, 10],
	]:
		var cw_mi: MeshInstance3D = _tb._mats.add_annulus_sector(
			g, str(cwall_spec[0]), _tb.HARBOR_Y + 0.022,
			float(cwall_spec[1]), float(cwall_spec[2]), 3.92,
			float(cwall_spec[3]), float(cwall_spec[4]), int(cwall_spec[5]),
			"water_stone_moss", 3.0, Color(0.35, 0.38, 0.36), false, 0, false
		)
		if cw_mi != null:
			cw_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# C. South-Only Emerald Bay & Lagoon Water (-0.70m, overlapping cleanly under quay rims -> zero edge gap)
	_tb._build_bay_water_sector(g, "HarborBayWater_Main", _tb.WATER_Y, 111.75, 154.96, 32.00, 148.00, 32)
	_tb._build_bay_water_sector(g, "HarborBayWater_PlungeLagoon", _tb.WATER_Y, 92.00, 111.96, 133.80, 142.20, 5)
	_tb._build_bay_water_sector(g, "HarborBayWater_LagoonE", _tb.WATER_Y, 97.10, 108.16, 67.50, 92.12, 16)
	_tb._build_bay_water_sector(g, "HarborBayWater_LagoonW", _tb.WATER_Y, 97.10, 108.16, 99.88, 113.50, 10)

	# Lagoon curbs & plunge basin rocks/walls
	_tb._add_quay_bollard_guard_arc(g, "LagoonInnerCurbE", _tb.HARBOR_Y, 97.10, 67.50, 92.00, 6)
	_tb._add_quay_bollard_guard_arc(g, "LagoonOuterCurbE", _tb.HARBOR_Y, 108.20, 67.50, 85.50, 5)
	_tb._add_quay_bollard_guard_arc(g, "LagoonInnerCurbW", _tb.HARBOR_Y, 97.10, 100.00, 113.40, 4)
	_tb._add_quay_bollard_guard_arc(g, "LagoonOuterCurbW", _tb.HARBOR_Y, 108.20, 100.00, 113.40, 4)

	for pr_spec: Variant in [
		["PlungeRock_E1", 93.4, 134.25, _tb.WATER_Y - 0.55, Vector3(0.74, 0.72, 0.80),  18.0, false],
		["PlungeRock_E2", 99.0, 134.15, _tb.WATER_Y - 0.42, Vector3(0.95, 0.85, 0.88), -28.0, true],
		["PlungeRock_E3", 102.8, 134.35, _tb.WATER_Y - 0.62, Vector3(0.68, 0.58, 0.72), 42.0, false],
		["PlungeRock_E4", 106.5, 134.10, _tb.WATER_Y - 0.48, Vector3(0.88, 0.76, 0.82), -14.0, true],
		["PlungeRock_E5", 110.2, 134.45, _tb.WATER_Y - 0.68, Vector3(0.62, 0.52, 0.65), 62.0, false],
		["PlungeRock_W1", 93.4, 141.75, _tb.WATER_Y - 0.55, Vector3(0.76, 0.74, 0.78), -22.0, false],
		["PlungeRock_W2", 99.0, 141.85, _tb.WATER_Y - 0.42, Vector3(0.92, 0.84, 0.90),  34.0, true],
		["PlungeRock_W3", 102.8, 141.65, _tb.WATER_Y - 0.62, Vector3(0.65, 0.56, 0.70), -46.0, false],
		["PlungeRock_W4", 106.5, 141.90, _tb.WATER_Y - 0.48, Vector3(0.86, 0.74, 0.84),  16.0, true],
		["PlungeRock_W5", 110.2, 141.55, _tb.WATER_Y - 0.68, Vector3(0.60, 0.50, 0.64), -58.0, false],
		["PlungeShelf_C1", 95.6, 136.20, _tb.WATER_Y - 0.82, Vector3(0.72, 0.48, 0.68), 11.0, false],
		["PlungeShelf_C2", 95.4, 139.80, _tb.WATER_Y - 0.82, Vector3(0.70, 0.46, 0.66), -19.0, false],
	]:
		var pra: Array = pr_spec as Array
		_tb._add_river_boulder_with_col(g, str(pra[0]), _tb._polar_v3(float(pra[1]), float(pra[2]), float(pra[3])), pra[4] as Vector3, float(pra[5]), bool(pra[6]), _tb.WATER_Y + 0.55)

	for lwall: Variant in [["PlungeQuayWall_E", 133.15, 133.76], ["PlungeQuayWall_W", 142.85, 142.24]]:
		var la: Array = lwall as Array
		var bal_ang: float = float(la[1])
		var wall_ang: float = float(la[2])
		var p_a: Vector2 = _tb._polar_xz(92.45, bal_ang)
		var p_b: Vector2 = _tb._polar_xz(111.35, bal_ang)
		var wa: Vector2 = _tb._polar_xz(92.0, wall_ang)
		var wb: Vector2 = _tb._polar_xz(111.8, wall_ang)
		var mid_xz: Vector2 = (wa + wb) * 0.5
		_tb._mats.add_solid_prop_box(g, str(la[0]) + "_Retain", Vector3(mid_xz.x, -1.89, mid_xz.y), Vector3(19.8, 3.70, 0.72), Vector3(0.0, -wall_ang, 0.0), "water_stone_moss", 3.6, Color.WHITE, _tb.LAYER_SOLID, true)
		_tb._add_linear_balustrade(g, str(la[0]) + "_Bal", Vector3(p_a.x, _tb.HARBOR_Y, p_a.y), Vector3(p_b.x, _tb.HARBOR_Y, p_b.y), 1.05)

	# D. Replace W/N/E Coastal Ocean with Grounded Mainland Plateaus (Y = 9.0m, bot = -4.15m)
	#    + Stepped Sea-Facing Cliff Masonry at ~149 deg & ~31 deg (0 ZF2!)
	_build_three_side_mainland_plateaus(g)

	# E. 2 Wide Harbor Stairs
	_tb._build_two_flight_radial_stair(g, "HarborStair_S", 96.0, 101.5, _tb.HARBOR_Y, 93.5, 4.5, 85.5, _tb.MID_Y, 6.0, 12, _tb.HARBOR_Y)
	_tb._build_two_flight_radial_stair(g, "HarborStair_E", 44.0, 104.0, _tb.HARBOR_Y, 96.0, 4.5, 88.0, _tb.MID_Y, 5.6, 12, _tb.HARBOR_Y)

	# F. Quay Bollard Guardrails
	for qga: Variant in [
		[ 33.5,  72.6,  8],
		[ 77.4,  93.4,  4],
		[ 98.6, 111.6,  4],
		[116.4, 133.2,  5],
		[142.8, 146.5,  2],
	]:
		var qa: Array = qga as Array
		_tb._add_quay_bollard_guard_arc(g, "QuayGuard_%.0f" % float(qa[0]), _tb.HARBOR_Y, 111.75, float(qa[0]), float(qa[1]), int(qa[2]))

	# Invisible 2.2m water-edge safety guardrails sparing the 2 South Bay passages & pier stairs
	_add_harbor_water_edge_guardrails(g)

	# G. 3 Cargo Piers
	_tb._build_radial_cargo_pier(g, "CargoPier_East",    75.0, 111.4, 125.5, 4.6)
	_tb._build_radial_cargo_pier(g, "CargoPier_Center",  96.0, 111.4, 127.0, 5.0)
	_tb._build_radial_cargo_pier(g, "CargoPier_West",   114.0, 111.4, 125.5, 4.6)

	# H. Sailboats & Grand Galleon
	var sb_e_pos: Vector3 = _tb._polar_v3(133.5, 63.0, _tb.WATER_Y + 0.22)
	var sb_e: Node3D = _tb._build_solid_pixel_sailboat(g, "Sailboat_EastBay", sb_e_pos, -42.0, 1.08, false, false)
	_tb._sailboats.append({"node": sb_e, "base_pos": sb_e_pos, "base_yaw": -42.0, "phase": 0.4})

	var gal_pos: Vector3 = _tb._polar_v3(137.5, 85.0, _tb.WATER_Y + 0.25)
	var galleon: Node3D = _tb._build_solid_pixel_sailboat(g, "GrandGalleon_Bay", gal_pos, -72.0, 1.32, false, true)
	_tb._sailboats.append({"node": galleon, "base_pos": gal_pos, "base_yaw": -72.0, "phase": 1.6})

	var sb_w_pos: Vector3 = _tb._polar_v3(134.0, 106.0, _tb.WATER_Y + 0.22)
	var sb_w: Node3D = _tb._build_solid_pixel_sailboat(g, "Sailboat_WestBay", sb_w_pos, 38.0, 1.12, true, false)
	_tb._sailboats.append({"node": sb_w, "base_pos": sb_w_pos, "base_yaw": 38.0, "phase": 2.9})

	_tb._build_harbor_waterwheel_fish_market(g)
	_tb._build_harbor_lighthouse(g)

func _build_three_side_mainland_plateaus(parent: Node3D) -> void:
	var g: Node3D = Node3D.new()
	g.name = "Mainland_WNE_Plateaus"
	parent.add_child(g)

	var meadow_tint: Color = Color(0.97, 1.01, 0.93)

	# 1. WSW & ESE plateaus hugging outside HarborSeaFort_W/E (r >= 96.24, 149.2..150.54 & 389.46..390.80)
	_tb._mats.add_annulus_sector(g, "Mainland_WSW_FortOut_Deck", _tb.MID_Y, 96.24, 160.0, _tb.MID_Y - _tb.SKIRT_BOT_Y, 149.20, 150.54, 2, "grass_terrace_wheat", 5.2, meadow_tint, true, _tb.LAYER_WALKABLE | _tb.LAYER_SOLID, false)
	_tb._mats.add_annulus_sector(g, "Mainland_ESE_FortOut_Deck", _tb.MID_Y, 96.24, 160.0, _tb.MID_Y - _tb.SKIRT_BOT_Y, 389.46, 390.80, 2, "grass_terrace_wheat", 5.2, meadow_tint, true, _tb.LAYER_WALKABLE | _tb.LAYER_SOLID, false)

	# 2. Main WSW / ESE meadows outside curtain wall (r = 92.04..160.0)
	_tb._mats.add_annulus_sector(g, "Mainland_WSW_Meadow_Deck", _tb.MID_Y, 92.04, 160.0, _tb.MID_Y - _tb.SKIRT_BOT_Y, 150.60, 155.56, 3, "grass_terrace_wheat", 5.2, meadow_tint, true, _tb.LAYER_WALKABLE | _tb.LAYER_SOLID, false)
	_tb._mats.add_annulus_sector(g, "Mainland_ESE_Meadow_Deck", _tb.MID_Y, 92.04, 160.0, _tb.MID_Y - _tb.SKIRT_BOT_Y, 384.44, 389.40, 3, "grass_terrace_wheat", 5.2, meadow_tint, true, _tb.LAYER_WALKABLE | _tb.LAYER_SOLID, false)

	# 3. Road-corner wedges stopping >= 0.04m clear of East/West Road Z = +-38.0m
	_add_clipped_radial_plateau(g, "Mainland_WSW_RoadCorner", 155.62, 166.22, 5, 92.04, 160.0, -999.0, 999.0, 38.04, 999.0, _tb.MID_Y, _tb.SKIRT_BOT_Y, "grass_terrace_wheat", 5.2, meadow_tint, _tb.LAYER_WALKABLE | _tb.LAYER_SOLID)
	_add_clipped_radial_plateau(g, "Mainland_WNW_RoadCorner", 193.78, 204.38, 5, 92.04, 160.0, -999.0, 999.0, -999.0, -38.04, _tb.MID_Y, _tb.SKIRT_BOT_Y, "grass_terrace_wheat", 5.2, meadow_tint, _tb.LAYER_WALKABLE | _tb.LAYER_SOLID)
	_add_clipped_radial_plateau(g, "Mainland_ENE_RoadCorner", 335.62, 346.22, 5, 92.04, 160.0, -999.0, 999.0, -999.0, -38.04, _tb.MID_Y, _tb.SKIRT_BOT_Y, "grass_terrace_wheat", 5.2, meadow_tint, _tb.LAYER_WALKABLE | _tb.LAYER_SOLID)
	_add_clipped_radial_plateau(g, "Mainland_ESE_RoadCorner", 373.78, 384.38, 5, 92.04, 160.0, -999.0, 999.0, 38.04, 999.0, _tb.MID_Y, _tb.SKIRT_BOT_Y, "grass_terrace_wheat", 5.2, meadow_tint, _tb.LAYER_WALKABLE | _tb.LAYER_SOLID)

	# 4. Crescent gap fillers between r = 92.04m curtain outer circle and |x| = 91.76m road start (|z| in [9.8, 37.96])
	for fspec: Variant in [
		["Mainland_WestRoadSeam_S", -1.0,  9.80,  37.96],
		["Mainland_WestRoadSeam_N", -1.0, -37.96, -9.80],
		["Mainland_EastRoadSeam_S",  1.0,  9.80,  37.96],
		["Mainland_EastRoadSeam_N",  1.0, -37.96, -9.80],
	]:
		var fa: Array = fspec as Array
		_add_circle_to_x_seam_strip(g, str(fa[0]), float(fa[1]), 92.04, 91.76, float(fa[2]), float(fa[3]), 6, _tb.MID_Y, _tb.SKIRT_BOT_Y, "grass_terrace_wheat", 4.8, meadow_tint)

	# 5. Seamless NW & NE Mainland Plateaus (r = 92.04..160.0m, z >= -153.40, |x| >= 8.24) using shared R41 wilderness blend
	_build_merged_north_meadow(g, "Mainland_NW_Wilderness_Deck", 204.44, 265.16, 18, -1.0, meadow_tint)
	_build_merged_north_meadow(g, "Mainland_NE_Wilderness_Deck", 274.84, 335.56, 18,  1.0, meadow_tint)

	# 6. Stepped Sea-Facing Cliff Masonry at ~149 deg (West) & ~31 deg (East) junctions
	var cliff_tint: Color = Color(0.86, 0.88, 0.86)
	_tb._mats.add_annulus_sector(g, "SeaJunctionCliff_W_Upper", 4.80, 96.24, 160.0, 4.80 - _tb.SKIRT_BOT_Y, 148.62, 149.14, 5, "r36_outskirts_cliff_rock", 4.6, cliff_tint, true, _tb.LAYER_SOLID, false)
	_tb._mats.add_annulus_sector(g, "SeaJunctionCliff_W_Lower", 1.60, 96.24, 160.0, 1.60 - _tb.SKIRT_BOT_Y, 148.06, 148.56, 5, "r36_outskirts_cliff_rock", 4.8, cliff_tint * 0.92, true, _tb.LAYER_SOLID, false)

	_tb._mats.add_annulus_sector(g, "SeaJunctionCliff_E_Upper", 4.80, 96.24, 160.0, 4.80 - _tb.SKIRT_BOT_Y, 390.86, 391.38, 5, "r36_outskirts_cliff_rock", 4.6, cliff_tint, true, _tb.LAYER_SOLID, false)
	_tb._mats.add_annulus_sector(g, "SeaJunctionCliff_E_Lower", 1.60, 96.24, 160.0, 1.60 - _tb.SKIRT_BOT_Y, 391.44, 391.94, 5, "r36_outskirts_cliff_rock", 4.8, cliff_tint * 0.92, true, _tb.LAYER_SOLID, false)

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
		var rail_a: Vector2 = _tb._polar_xz(96.6, crest_ang)
		var rail_b: Vector2 = _tb._polar_xz(159.1, crest_ang)
		var rmid: Vector2 = (rail_a + rail_b) * 0.5
		var rdelta: Vector2 = rail_b - rail_a
		var rlen: float = rdelta.length()
		var ryaw: float = rad_to_deg(atan2(-rdelta.y, rdelta.x))
		_tb._mats.add_world_collider_box(g, "SeaJunctionGuard_%s" % jtag, Vector3(rmid.x, _tb.MID_Y + 1.10, rmid.y), Vector3(rlen, 2.20, 0.44), ryaw, _tb.LAYER_GUARDRAIL, true)
		var n_posts: int = 12
		for pi: int in range(n_posts + 1):
			var rp2: Vector2 = rail_a.lerp(rail_b, float(pi) / float(n_posts))
			# Center at _tb.MID_Y + 0.56 (height 1.06 -> bot = _tb.MID_Y + 0.03) strictly clear of ground top & FortOut edges
			_tb._mats.add_solid_prop_box(g, "SeaJunctionPost_%s_%d" % [jtag, pi], Vector3(rp2.x, _tb.MID_Y + 0.56, rp2.y), Vector3(0.24, 1.06, 0.24), Vector3(0.0, ryaw, 0.0), "timber_beam_dark", 1.6, Color.WHITE, _tb.LAYER_SOLID | _tb.LAYER_GUARDRAIL, true)
		_tb._mats.add_solid_prop_box(g, "SeaJunctionRailTop_%s" % jtag, Vector3(rmid.x, _tb.MID_Y + 0.94, rmid.y), Vector3(maxf(0.4, rlen - 0.16), 0.14, 0.16), Vector3(0.0, ryaw, 0.0), "wood_oak_furniture", 2.0, Color(0.95, 0.88, 0.78), _tb.LAYER_SOLID | _tb.LAYER_GUARDRAIL, true)
		_tb._mats.add_solid_prop_box(g, "SeaJunctionRailMid_%s" % jtag, Vector3(rmid.x, _tb.MID_Y + 0.52, rmid.y), Vector3(maxf(0.4, rlen - 0.16), 0.12, 0.14), Vector3(0.0, ryaw, 0.0), "wood_oak_furniture", 2.0, Color(0.95, 0.88, 0.78), _tb.LAYER_SOLID | _tb.LAYER_GUARDRAIL, true)
		for bi: int in range(5):
			var br: float = 155.2 if bi == 4 else lerpf(104.0, 144.0, float(bi) / 3.0)
			var is_even: bool = (bi % 2 == 0)
			var by: float = 1.68 if is_even else 4.92
			var bang: float = (rock_low_ang if is_even else rock_hi_ang)
			_tb._add_river_boulder_with_col(g, "SeaJunctionRock_%s_%d" % [jtag, bi], _tb._polar_v3(br, bang, by), Vector3(1.35, 1.25, 1.25), bang + float(bi) * 28.0, is_even, _tb.WATER_Y + 0.9)

	# 7. Outer r = 159.35m mainland perimeter timber fences + 2.2m guardrails on outer rims (skipping NW/NE corner joins)
	for rim_arc: Variant in [
		["WSW", 149.6, 165.4, 6],
		["WNW", 194.6, 236.2, 12],
		["ENE", 303.8, 345.4, 12],
		["ESE", 374.6, 390.4, 6],
	]:
		var ra: Array = rim_arc as Array
		_add_outer_meadow_guard_arc(g, "MainlandRimGuard_%s" % str(ra[0]), _tb.MID_Y, 159.35, float(ra[1]), float(ra[2]), int(ra[3]))

func _add_harbor_water_edge_guardrails(parent: Node3D) -> void:
	# Invisible 2.2m _tb.LAYER_GUARDRAIL along South Harbor Quay & Lagoon water edges,
	# strictly sparing the 2 South Bay passages (`x in [-17.5, -8.5], z >= 118` and
	# `x in [27.0, 42.5], z >= 115`) and pier entrances / stairs / Gazebo ramp!
	var gh: float = 2.20
	var cy: float = _tb.HARBOR_Y + gh * 0.5

	for arc_spec: Variant in [
		["QuayE",    111.78, 32.2,  73.95, 8, 2.20, _tb.HARBOR_Y + 1.10, 0.36],
		["QuayME",   111.78, 76.05, 94.85, 5, 2.20, _tb.HARBOR_Y + 1.10, 0.36],
		["QuayMW",   111.78, 97.15, 112.95, 4, 2.20, _tb.HARBOR_Y + 1.10, 0.36],
		["QuayW",    111.78, 115.05, 133.2, 5, 2.20, _tb.HARBOR_Y + 1.10, 0.36],
		["QuayFarW", 111.78, 142.8, 147.8, 2, 2.20, _tb.HARBOR_Y + 1.10, 0.36],
		["LagInE",    97.25,  67.5,  92.15, 6, 2.80, _tb.HARBOR_Y + 0.90, 0.68],
		["LagOutE",  108.05,  67.5,  92.15, 6, 2.80, _tb.HARBOR_Y + 0.90, 0.68],
		["LagInW",    97.25,  99.85, 113.45, 4, 2.80, _tb.HARBOR_Y + 0.90, 0.68],
		["LagOutW",  108.05,  99.85, 113.45, 4, 2.80, _tb.HARBOR_Y + 0.90, 0.68],
	]:
		var aa: Array = arc_spec as Array
		var rad: float = float(aa[1])
		var a0: float = float(aa[2])
		var a1: float = float(aa[3])
		var segs: int = int(aa[4])
		var a_gh: float = float(aa[5])
		var a_cy: float = float(aa[6])
		var a_th: float = float(aa[7])
		var d_ang: float = (a1 - a0) / float(segs)
		var chord: float = 2.0 * rad * sin(deg_to_rad(d_ang * 0.5))
		for si: int in range(segs):
			var a_mid: float = a0 + (float(si) + 0.5) * d_ang
			var p_xz: Vector2 = _tb._polar_xz(rad, a_mid)
			_tb._mats.add_world_collider_box(
				parent, "HarborWaterGuard_%s_%d" % [str(aa[0]), si],
				Vector3(p_xz.x, a_cy, p_xz.y), Vector3(chord + 0.24, a_gh, a_th), -a_mid + 90.0,
				_tb.LAYER_GUARDRAIL, true
			)

	# Lagoon radial sides (2.8m flush from HARBOR_Y-0.5..+2.3; low clearance under HarborLagoon bridge) & Plunge walls
	var lag_cy: float = _tb.HARBOR_Y + 0.90
	for rad_seg: Variant in [
		["LagSideE",  67.50,  97.20, 108.10, 2.80, lag_cy, 0.68],
		["LagSideW", 113.40,  97.20, 108.10, 2.80, lag_cy, 0.68],
		["LagSideSW_Open",  99.85,  97.20, 101.60, 2.80, lag_cy, 0.68],
		["LagSideSW_Under", 99.85, 101.40, 108.10, 1.75, _tb.HARBOR_Y + 0.375, 0.68],
		["LagSideSE_Open",  92.15,  97.20, 101.30, 2.80, lag_cy, 0.68],
		["LagSideSE_Under", 92.15, 101.10, 108.10, 1.55, _tb.HARBOR_Y + 0.275, 0.68],
		["PlungeE",  133.15,  92.30, 111.55, gh, cy, 0.36],
		["PlungeW",  142.85,  92.30, 111.55, gh, cy, 0.36],
	]:
		var rs: Array = rad_seg as Array
		var r_ang: float = float(rs[1])
		var p_a: Vector2 = _tb._polar_xz(float(rs[2]), r_ang)
		var p_b: Vector2 = _tb._polar_xz(float(rs[3]), r_ang)
		var mid: Vector2 = (p_a + p_b) * 0.5
		_tb._mats.add_world_collider_box(
			parent, "HarborWaterGuard_%s" % str(rs[0]),
			Vector3(mid.x, float(rs[5]), mid.y), Vector3(float(rs[3]) - float(rs[2]), float(rs[4]), float(rs[6])), -r_ang,
			_tb.LAYER_GUARDRAIL, true
		)

	# Pier side guardrails (2.2m height): full length up to SouthBridge / Causeway cheeks so pier sides never drop off!
	for pier_g: Variant in [
		["PierWest",   114.0, 111.30, 125.55, 4.6, true],
		["PierEast",    75.0, 111.30, 125.65, 4.6, false],
		["PierCenter",  96.0, 111.30, 127.15, 5.0, false],
	]:
		var pa: Array = pier_g as Array
		var pang: float = float(pa[1])
		var r0: float = float(pa[2])
		var r1: float = float(pa[3])
		var pw: float = float(pa[4])
		var has_tip: bool = bool(pa[5])
		var dir_v: Vector2 = _tb._polar_xz(1.0, pang)
		var right_v: Vector2 = Vector2(-dir_v.y, dir_v.x)
		var mid_r: float = (r0 + r1) * 0.5
		var plen: float = r1 - r0
		var yaw_p: float = 90.0 - pang
		for sgn_l: float in [-1.0, 1.0]:
			var pos2: Vector2 = dir_v * mid_r + right_v * (sgn_l * (pw * 0.46))
			_tb._mats.add_world_collider_box(
				parent, "HarborWaterGuard_%s_%d" % [str(pa[0]), int(sgn_l)],
				Vector3(pos2.x, cy, pos2.y), Vector3(0.30, gh, plen), yaw_p,
				_tb.LAYER_GUARDRAIL, true
			)
		if has_tip:
			var tip2: Vector2 = dir_v * (r1 - 0.25)
			_tb._mats.add_world_collider_box(
				parent, "HarborWaterGuard_%s_Tip" % str(pa[0]),
				Vector3(tip2.x, cy, tip2.y), Vector3(pw * 0.90, gh, 0.32), yaw_p,
				_tb.LAYER_GUARDRAIL, true
			)
		elif str(pa[0]) == "PierEast":
			for sgn_w: float in [-1.0, 1.0]:
				var wing2: Vector2 = dir_v * (r1 - 0.08) + right_v * (sgn_w * 2.68)
				_tb._mats.add_world_collider_box(
					parent, "HarborWaterGuard_PierEast_Wing_%d" % int(sgn_w),
					Vector3(wing2.x, cy, wing2.y), Vector3(1.25, gh, 0.36), yaw_p,
					_tb.LAYER_GUARDRAIL, true
				)

func _add_outer_meadow_guard_arc(
	parent: Node3D, prefix: String, base_y: float, radius: float, ang0_deg: float, ang1_deg: float, segs: int
) -> void:
	var n_segs: int = maxi(1, segs)
	var d_ang: float = (ang1_deg - ang0_deg) / float(n_segs)
	var chord: float = 2.0 * radius * sin(deg_to_rad(absf(d_ang) * 0.5))
	for si: int in range(n_segs):
		var a_mid: float = ang0_deg + (float(si) + 0.5) * d_ang
		var p_xz: Vector2 = _tb._polar_xz(radius, a_mid)
		var yaw_t: float = -a_mid + 90.0
		var rail_len: float = maxf(0.25, chord - 0.18)
		_tb._mats.add_solid_prop_box(parent, "%s_Rail_%d" % [prefix, si], Vector3(p_xz.x, base_y + 0.88, p_xz.y), Vector3(rail_len, 0.14, 0.14), Vector3(0.0, yaw_t, 0.0), "wood_oak_furniture", 2.0, Color(0.95, 0.88, 0.78), _tb.LAYER_SOLID | _tb.LAYER_GUARDRAIL, true)
		_tb._mats.add_solid_prop_box(parent, "%s_RailLow_%d" % [prefix, si], Vector3(p_xz.x, base_y + 0.46, p_xz.y), Vector3(rail_len, 0.12, 0.12), Vector3(0.0, yaw_t, 0.0), "wood_oak_furniture", 2.0, Color(0.95, 0.88, 0.78), _tb.LAYER_SOLID | _tb.LAYER_GUARDRAIL, true)
		_tb._mats.add_world_collider_box(parent, "%s_Guard_%d" % [prefix, si], Vector3(p_xz.x, base_y + 1.10, p_xz.y), Vector3(chord + 0.10, 2.20, 0.36), yaw_t, _tb.LAYER_GUARDRAIL, true)
	for pi: int in range(n_segs + 1):
		var ap: float = ang0_deg + float(pi) * d_ang
		var b_xz: Vector2 = _tb._polar_xz(radius, ap)
		_tb._mats.add_solid_prop_box(parent, "%s_Post_%d" % [prefix, pi], Vector3(b_xz.x, base_y + 0.54, b_xz.y), Vector3(0.22, 1.04, 0.22), Vector3(0.0, -ap + 90.0, 0.0), "timber_beam_dark", 1.6, Color.WHITE, _tb.LAYER_SOLID | _tb.LAYER_GUARDRAIL, true)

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
		_build_convex_prism(parent, "%s_%d_Deck" % [node_name, si], pts, tex_key, tile_m, tint, _tb.LAYER_WALKABLE | _tb.LAYER_SOLID, true)

func _get_r41_north_terrain_mat(tint: Color) -> Material:
	if _r41_north_terrain_mat != null:
		return _r41_north_terrain_mat
	var sh_p: String = "res://shaders/round41/r41_wilderness_terrain_blend.gdshader"
	var sh: Shader = ResourceLoader.load(sh_p) as Shader if ResourceLoader.exists(sh_p) else null
	if sh == null:
		_r41_north_terrain_mat = _tb._mats.get_world_mat("grass_terrace_wheat", Vector2.ONE, tint, false, false)
		return _r41_north_terrain_mat
	var sm: ShaderMaterial = ShaderMaterial.new()
	sm.shader = sh
	var base_p: String = "res://assets/round36_battle_cinema/textures/r36_outskirts_"
	for slot: Array in [["grass", "meadow_grass"], ["dirt", "dirt_edge"], ["gravel", "cobble_road"], ["rock", "cliff_rock"]]:
		var u: String = str(slot[0])
		var f: String = str(slot[1])
		sm.set_shader_parameter("%s_albedo" % u, ResourceLoader.load(base_p + f + ".png") as Texture2D)
		sm.set_shader_parameter("%s_normal" % u, ResourceLoader.load(base_p + f + "_normal.png") as Texture2D)
		sm.set_shader_parameter("%s_rough" % u, ResourceLoader.load(base_p + f + "_rough.png") as Texture2D)
	sm.set_shader_parameter("world_uv_scale", 0.21)
	sm.set_shader_parameter("normal_strength", 0.68)
	sm.set_shader_parameter("specular_strength", 0.07)
	var seg_a: Vector4 = Vector4(0.0, -90.0, 0.0, -290.0)
	sm.set_shader_parameter("road_segment_a", seg_a)
	sm.set_shader_parameter("road_segment_b", seg_a)
	sm.set_shader_parameter("road_half_width", 3.6)
	sm.set_shader_parameter("road_shoulder_width", 3.8)
	sm.set_shader_parameter("road_noise_warp", 1.75)
	sm.set_shader_parameter("road_blend_enabled", 1.0)
	_r41_north_terrain_mat = sm
	return _r41_north_terrain_mat


func _build_merged_north_meadow(
	parent: Node3D, node_name: String, ang0_deg: float, ang1_deg: float, segs: int, x_sign: float, tint: Color
) -> void:
	var x_min: float = -999.0 if x_sign < 0.0 else 8.24
	var x_max: float = -8.24 if x_sign < 0.0 else 999.0
	var prisms: Array[Array] = []
	var d_ang: float = (ang1_deg - ang0_deg) / float(segs)
	for si: int in range(segs):
		var a0: float = deg_to_rad(ang0_deg + float(si) * d_ang)
		var a1: float = deg_to_rad(ang0_deg + float(si + 1) * d_ang)
		var b0: Array[float] = _clipped_ray_r_bounds(a0, 92.04, 160.0, x_min, x_max, -153.40, 999.0)
		var b1: Array[float] = _clipped_ray_r_bounds(a1, 92.04, 160.0, x_min, x_max, -153.40, 999.0)
		if b0[1] - b0[0] < 0.25 or b1[1] - b1[0] < 0.25:
			continue
		var p_in0: Vector2 = Vector2(cos(a0) * b0[0], sin(a0) * b0[0])
		var p_out0: Vector2 = Vector2(cos(a0) * b0[1], sin(a0) * b0[1])
		var p_out1: Vector2 = Vector2(cos(a1) * b1[1], sin(a1) * b1[1])
		var p_in1: Vector2 = Vector2(cos(a1) * b1[0], sin(a1) * b1[0])
		prisms.append([
			Vector3(p_in0.x, _tb.SKIRT_BOT_Y, p_in0.y), Vector3(p_out0.x, _tb.SKIRT_BOT_Y, p_out0.y),
			Vector3(p_out0.x, _tb.MID_Y, p_out0.y), Vector3(p_in0.x, _tb.MID_Y, p_in0.y),
			Vector3(p_in1.x, _tb.SKIRT_BOT_Y, p_in1.y), Vector3(p_out1.x, _tb.SKIRT_BOT_Y, p_out1.y),
			Vector3(p_out1.x, _tb.MID_Y, p_out1.y), Vector3(p_in1.x, _tb.MID_Y, p_in1.y),
		])

	var ang_edge: float = deg_to_rad(265.16 if x_sign < 0.0 else 274.84)
	var x_a0: float = 105.0 * cos(ang_edge)
	var z_a0: float = 105.0 * sin(ang_edge)
	var r_a1: float = minf(159.85, -153.40 / sin(ang_edge))
	var x_a1: float = r_a1 * cos(ang_edge)
	var z_a1: float = r_a1 * sin(ang_edge)
	var x_in: float = x_sign * 8.24
	if x_sign < 0.0:
		prisms.append([
			Vector3(x_a1, _tb.SKIRT_BOT_Y, z_a1), Vector3(x_in, _tb.SKIRT_BOT_Y, z_a1),
			Vector3(x_in, _tb.MID_Y, z_a1), Vector3(x_a1, _tb.MID_Y, z_a1),
			Vector3(x_a0, _tb.SKIRT_BOT_Y, z_a0), Vector3(x_in, _tb.SKIRT_BOT_Y, z_a0),
			Vector3(x_in, _tb.MID_Y, z_a0), Vector3(x_a0, _tb.MID_Y, z_a0),
		])
	else:
		prisms.append([
			Vector3(x_in, _tb.SKIRT_BOT_Y, z_a1), Vector3(x_a1, _tb.SKIRT_BOT_Y, z_a1),
			Vector3(x_a1, _tb.MID_Y, z_a1), Vector3(x_in, _tb.MID_Y, z_a1),
			Vector3(x_in, _tb.SKIRT_BOT_Y, z_a0), Vector3(x_a0, _tb.SKIRT_BOT_Y, z_a0),
			Vector3(x_a0, _tb.MID_Y, z_a0), Vector3(x_in, _tb.MID_Y, z_a0),
		])

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var last_rad_idx: int = prisms.size() - 2
	for pi: int in range(prisms.size()):
		var pts: Array = prisms[pi] as Array
		var is_seam: bool = (pi == prisms.size() - 1)
		var face_list: Array[Array] = [[pts[3], pts[2], pts[6], pts[7]], [pts[4], pts[7], pts[6], pts[5]], [pts[1], pts[2], pts[3], pts[0]]]
		if is_seam:
			face_list.append([pts[5], pts[6], pts[2], pts[1]])
			face_list.append([pts[0], pts[3], pts[7], pts[4]])
		elif pi == 0:
			face_list.append([pts[0], pts[3], pts[7], pts[4]])
		elif pi == last_rad_idx:
			face_list.append([pts[5], pts[6], pts[2], pts[1]])
		_append_prism_faces_to_st(st, face_list, Vector3.ZERO, 4.8)

	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	if mesh != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, _get_r41_north_terrain_mat(tint))
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	_tb._mats.mark_no_batch(mi)

	for pi: int in range(prisms.size()):
		var pts: Array = prisms[pi] as Array
		var typed_pts: Array[Vector3] = []
		for pt_v: Variant in pts:
			typed_pts.append(pt_v as Vector3)
		_attach_prism_collider(mi, "%s_%d" % [node_name, pi], typed_pts, _tb.LAYER_WALKABLE | _tb.LAYER_SOLID, true)


func _append_prism_faces_to_st(st: SurfaceTool, faces: Array[Array], center: Vector3, safe_tile: float) -> void:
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
		_tb._mats._emit_quad_uv(st, p0 - center, p1 - center, p2 - center, p3 - center, nrm, uv0, uv1, uv2, uv3)


func _attach_prism_collider(parent_node: Node3D, col_name: String, local_pts: Array[Vector3], col_layer: int, static_batch: bool) -> void:
	if col_layer == 0:
		return
	var sb: StaticBody3D = StaticBody3D.new()
	sb.name = col_name + "_Col"
	sb.collision_layer = col_layer
	sb.collision_mask = 0
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.name = "Shape"
	var shp: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	shp.points = PackedVector3Array(local_pts)
	cs.shape = shp
	sb.add_child(cs)
	parent_node.add_child(sb)
	_tb._mats._register_collider_for_batch(sb, static_batch)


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
	var faces: Array[Array] = [
		[pts[5], pts[6], pts[2], pts[1]],
		[pts[0], pts[3], pts[7], pts[4]],
		[pts[3], pts[2], pts[6], pts[7]],
		[pts[4], pts[5], pts[1], pts[0]],
		[pts[4], pts[7], pts[6], pts[5]],
		[pts[1], pts[2], pts[3], pts[0]],
	]
	_append_prism_faces_to_st(st, faces, center, maxf(0.25, tile_m))

	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	if mesh != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, _tb._mats.get_world_mat(tex_key, Vector2.ONE, tint, false, false))

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = center
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	_tb._mats._register_mesh_for_batch(mi, static_batch)
	_attach_prism_collider(mi, node_name, local_pts, col_layer, static_batch)
	return mi

func _collect_r33_building_ext_exclusions() -> void:
	_tb._r33_ext_stair_boxes.clear()
	var bldgs_v: Variant = _tb._contract.get("buildings", [])
	if not (bldgs_v is Array):
		return
	for bv in (bldgs_v as Array):
		if not (bv is Dictionary):
			continue
		var bd: Dictionary = bv as Dictionary
		var ca: Array = bd.get("center", [0.0, 0.0, 0.0]) as Array
		var sa: Array = bd.get("size", [10.0, 4.5, 8.0]) as Array
		var cx: float = float(ca[0])
		var cz: float = float(ca[2])
		var hw: float = float(sa[0]) * 0.5
		var hd: float = float(sa[2]) * 0.5
		var yaw_deg: float = float(bd.get("yaw_deg", 0.0))
		if bd.has("face_target_xz"):
			var fta: Array = bd["face_target_xz"] as Array
			if fta.size() >= 2:
				yaw_deg = rad_to_deg(atan2(float(fta[0]) - cx, float(fta[1]) - cz))
		var ext_side: String = str(bd.get("ext_stair_side", ""))
		_tb._r33_ext_stair_boxes.append({
			"id": str(bd.get("id", "")),
			"cx": cx,
			"cz": cz,
			"hw": hw,
			"hd": hd,
			"yaw_rad": deg_to_rad(yaw_deg),
			"ext_side": ext_side,
			"has_bal": bool(bd.get("has_2f_ext_balcony", false)),
		})

func _is_point_in_building_pad_or_stair(pos_xz: Vector2, pad_m: float = 1.40) -> bool:
	for eb: Dictionary in _tb._r33_ext_stair_boxes:
		var dx: float = pos_xz.x - float(eb["cx"])
		var dz: float = pos_xz.y - float(eb["cz"])
		var yr: float = float(eb["yaw_rad"])
		var lx: float = dx * cos(yr) - dz * sin(yr)
		var lz: float = dx * sin(yr) + dz * cos(yr)
		var hw: float = float(eb["hw"])
		var hd: float = float(eb["hd"])
		var pad_pos_x: float = pad_m + (2.6 if (bool(eb["has_bal"]) and str(eb["ext_side"]) == "east") else 0.0)
		var pad_neg_x: float = pad_m + (2.6 if (bool(eb["has_bal"]) and str(eb["ext_side"]) == "west") else 0.0)
		var pad_front_z: float = pad_m + 1.6
		if lx >= -(hw + pad_neg_x) and lx <= (hw + pad_pos_x) and lz >= -(hd + pad_m) and lz <= (hd + pad_front_z):
			return true
	for bb: Dictionary in _tb._building_boxes:
		var dx2: float = pos_xz.x - float(bb["cx"])
		var dz2: float = pos_xz.y - float(bb["cz"])
		var yr2: float = float(bb["yaw_rad"])
		var lx2: float = dx2 * cos(yr2) - dz2 * sin(yr2)
		var lz2: float = dx2 * sin(yr2) + dz2 * cos(yr2)
		if absf(lx2) < float(bb["hw"]) + pad_m and absf(lz2) < float(bb["hd"]) + pad_m:
			return true
	return false

func _is_point_near_stair_zone(pos_xz: Vector2, extra_margin_m: float = 1.50) -> bool:
	for sz: Dictionary in _tb._stair_zones:
		var s0: Vector3 = sz["p0"] as Vector3
		var s1: Vector3 = sz["p1"] as Vector3
		var a: Vector2 = Vector2(s0.x, s0.z)
		var b: Vector2 = Vector2(s1.x, s1.z)
		var d: Vector2 = b - a
		if d.length_squared() > 0.01:
			var dn: Vector2 = d.normalized()
			a -= dn * 1.4
			b += dn * 1.4
		if _tb._dist_to_segment_xz(pos_xz, a, b) < float(sz["half_w"]) + extra_margin_m:
			return true
	return false

func _is_angle_in_ranges(ang_deg: float, ranges: Array) -> bool:
	var a: float = fposmod(ang_deg, 360.0)
	for rg: Variant in ranges:
		var ra: Array = rg as Array
		var r0: float = fposmod(float(ra[0]), 360.0)
		var r1: float = fposmod(float(ra[1]), 360.0)
		if r0 <= r1:
			if a >= r0 and a <= r1:
				return true
		else:
			if a >= r0 or a <= r1:
				return true
	return false

func _build_r33_3d_grass_meadows() -> void:
	if _tb._root == null:
		return
	var g: Node3D = _tb._make_group("R33_GrassMeadows")

	var tr_cfg: Dictionary = _tb._contract.get("terrain_relief", {}) as Dictionary
	var target_grass: int = clampi(int(tr_cfg.get("target_grass_tufts", 9600)), 8500, 11000)
	var target_flowers: int = clampi(int(tr_cfg.get("target_flower_tufts", 1200)), 1000, 1400)

	# Strictly outdoor grass sectors (+24m Crown, +18m Upper Inner/Outer, +9m Mid Inner/Outer).
	# Rooftop gardens are intentionally excluded so 0 grass floats over 1F cutaway interiors.
	var sectors: Array[Dictionary] = [
		# Tier 3 Crown (+24m)
		{"name": "Crown_WindmillE", "y": _tb.CROWN_Y, "r0": 14.12, "r1": 27.86, "a0": -41.80, "a1":  21.80, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		{"name": "Crown_West",      "y": _tb.CROWN_Y, "r0": 14.12, "r1": 27.86, "a0": 145.20, "a1": 207.80, "br_in": true,  "br_out": false, "ba0": false, "ba1": true},
		# Tier 2 Upper Inner (+18m)
		{"name": "UpperIn_SE",      "y": _tb.UPPER_Y, "r0": 29.82, "r1": 40.84, "a0":  35.70, "a1":  75.80, "br_in": false, "br_out": true,  "ba0": true,  "ba1": true},
		{"name": "UpperIn_SW",      "y": _tb.UPPER_Y, "r0": 29.82, "r1": 40.84, "a0": 104.20, "a1": 132.20, "br_in": false, "br_out": true,  "ba0": true,  "ba1": false},
		{"name": "UpperIn_W1",      "y": _tb.UPPER_Y, "r0": 29.82, "r1": 40.84, "a0": 143.70, "a1": 150.30, "br_in": false, "br_out": true,  "ba0": false, "ba1": true},
		{"name": "UpperIn_NW",      "y": _tb.UPPER_Y, "r0": 29.82, "r1": 40.84, "a0": 183.20, "a1": 224.80, "br_in": false, "br_out": true,  "ba0": true,  "ba1": true},
		{"name": "UpperIn_N",       "y": _tb.UPPER_Y, "r0": 29.82, "r1": 40.84, "a0": 239.20, "a1": 304.80, "br_in": false, "br_out": true,  "ba0": true,  "ba1": true},
		{"name": "UpperIn_NE",      "y": _tb.UPPER_Y, "r0": 29.82, "r1": 40.84, "a0": 319.20, "a1": 360.30, "br_in": false, "br_out": true,  "ba0": true,  "ba1": true},
		# Tier 2 Upper Outer (+18m)
		{"name": "UpperOut_ESE",    "y": _tb.UPPER_Y, "r0": 49.12, "r1": 58.65, "a0":  35.70, "a1":  51.30, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		{"name": "UpperOut_SSE",    "y": _tb.UPPER_Y, "r0": 49.12, "r1": 58.65, "a0":  60.70, "a1":  75.80, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		{"name": "UpperOut_SSW",    "y": _tb.UPPER_Y, "r0": 49.12, "r1": 58.65, "a0": 104.20, "a1": 109.30, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		{"name": "UpperOut_SW2",    "y": _tb.UPPER_Y, "r0": 49.12, "r1": 58.65, "a0": 118.70, "a1": 132.20, "br_in": true,  "br_out": false, "ba0": true,  "ba1": false},
		{"name": "UpperOut_WSW",    "y": _tb.UPPER_Y, "r0": 49.12, "r1": 58.65, "a0": 143.70, "a1": 150.30, "br_in": true,  "br_out": false, "ba0": false, "ba1": true},
		{"name": "UpperOut_WNW",    "y": _tb.UPPER_Y, "r0": 49.12, "r1": 58.65, "a0": 183.20, "a1": 223.80, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		{"name": "UpperOut_N",      "y": _tb.UPPER_Y, "r0": 49.12, "r1": 58.65, "a0": 232.20, "a1": 307.80, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		{"name": "UpperOut_ENE",    "y": _tb.UPPER_Y, "r0": 49.12, "r1": 58.65, "a0": 316.20, "a1": 360.30, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		# Tier 1 Mid Inner (+9m)
		{"name": "MidIn_E0",        "y": _tb.MID_Y,   "r0": 60.68, "r1": 65.48, "a0":  -2.90, "a1":   5.70, "br_in": false, "br_out": true,  "ba0": true,  "ba1": true},
		{"name": "MidIn_SE1",       "y": _tb.MID_Y,   "r0": 60.68, "r1": 65.48, "a0":  27.30, "a1":  51.35, "br_in": false, "br_out": true,  "ba0": true,  "ba1": true},
		{"name": "MidIn_S",         "y": _tb.MID_Y,   "r0": 60.68, "r1": 65.48, "a0":  60.65, "a1": 109.35, "br_in": false, "br_out": true,  "ba0": true,  "ba1": true},
		{"name": "MidIn_SW2",       "y": _tb.MID_Y,   "r0": 60.68, "r1": 65.48, "a0": 118.65, "a1": 132.85, "br_in": false, "br_out": true,  "ba0": true,  "ba1": false},
		{"name": "MidIn_WSW",       "y": _tb.MID_Y,   "r0": 60.68, "r1": 65.48, "a0": 143.10, "a1": 155.70, "br_in": false, "br_out": true,  "ba0": false, "ba1": true},
		{"name": "MidIn_ManorApr",  "y": _tb.MID_Y,   "r0": 64.35, "r1": 65.48, "a0": 161.60, "a1": 177.80, "br_in": false, "br_out": true,  "ba0": false, "ba1": false},
		{"name": "MidIn_WNW",       "y": _tb.MID_Y,   "r0": 60.68, "r1": 65.48, "a0": 178.30, "a1": 223.85, "br_in": false, "br_out": true,  "ba0": true,  "ba1": true},
		{"name": "MidIn_N",         "y": _tb.MID_Y,   "r0": 60.68, "r1": 65.48, "a0": 232.15, "a1": 307.85, "br_in": false, "br_out": true,  "ba0": true,  "ba1": true},
		{"name": "MidIn_NE",        "y": _tb.MID_Y,   "r0": 60.68, "r1": 65.48, "a0": 316.15, "a1": 356.85, "br_in": false, "br_out": true,  "ba0": true,  "ba1": true},
		# Tier 1 Mid Outer (+9m)
		{"name": "MidOut_SE",       "y": _tb.MID_Y,   "r0": 69.06, "r1": 90.80, "a0":  23.15, "a1":  40.35, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		{"name": "MidOut_SSE1",     "y": _tb.MID_Y,   "r0": 69.06, "r1": 90.80, "a0":  47.65, "a1":  51.85, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		{"name": "MidOut_SSE2",     "y": _tb.MID_Y,   "r0": 69.06, "r1": 90.80, "a0":  60.15, "a1":  72.85, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		{"name": "MidOut_SSW1",     "y": _tb.MID_Y,   "r0": 69.06, "r1": 90.80, "a0":  99.95, "a1": 109.85, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		{"name": "MidOut_SSW2",     "y": _tb.MID_Y,   "r0": 69.06, "r1": 90.80, "a0": 118.15, "a1": 132.85, "br_in": true,  "br_out": false, "ba0": true,  "ba1": false},
		{"name": "MidOut_WestPark", "y": _tb.MID_Y,   "r0": 69.06, "r1": 89.90, "a0": 165.15, "a1": 190.85, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		{"name": "MidOut_WNW1",     "y": _tb.MID_Y,   "r0": 69.06, "r1": 89.90, "a0": 207.15, "a1": 223.85, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		{"name": "MidOut_NWGrove",  "y": _tb.MID_Y,   "r0": 69.06, "r1": 89.90, "a0": 232.15, "a1": 263.85, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		{"name": "MidOut_NEPark",   "y": _tb.MID_Y,   "r0": 69.06, "r1": 89.90, "a0": 276.15, "a1": 307.85, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		{"name": "MidOut_Bazaar",   "y": _tb.MID_Y,   "r0": 69.06, "r1": 89.90, "a0": 316.15, "a1": 330.85, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		{"name": "MidOut_EastPark", "y": _tb.MID_Y,   "r0": 69.06, "r1": 89.90, "a0": 349.15, "a1": 366.85, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
	]

	var total_area: float = 0.0
	for sec: Dictionary in sectors:
		var r0: float = float(sec["r0"])
		var r1: float = float(sec["r1"])
		var d_rad: float = deg_to_rad(float(sec["a1"]) - float(sec["a0"]))
		var area: float = maxf(1.0, 0.5 * (r1 * r1 - r0 * r0) * d_rad)
		sec["area"] = area
		total_area += area

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 330719

	var space: PhysicsDirectSpaceState3D = null
	if _tb._root.is_inside_tree() and _tb._root.get_world_3d() != null:
		space = _tb._root.get_world_3d().direct_space_state

	var grass_xfs: Array[Transform3D] = []
	var grass_customs: Array[Color] = []
	var flower_xfs: Array[Transform3D] = []
	var flower_customs: Array[Color] = []

	var flower_palette: Array[Color] = [
		Color(0.98, 0.95, 0.85, 1.0), # warm ivory daisy
		Color(0.99, 0.82, 0.26, 1.0), # buttercup gold
		Color(0.48, 0.76, 0.98, 1.0), # sky-blue forget-me-not
		Color(0.96, 0.66, 0.75, 1.0), # soft meadow rose
	]

	for sec: Dictionary in sectors:
		var area: float = float(sec["area"])
		var share: float = area / maxf(1.0, total_area)
		var sec_grass_quota: int = maxi(4, int(round(float(target_grass) * share)))
		var sec_flower_quota: int = maxi(1, int(round(float(target_flowers) * share)))
		var sy: float = float(sec["y"])
		var r0: float = float(sec["r0"])
		var r1: float = float(sec["r1"])
		var a0: float = float(sec["a0"])
		var a1: float = float(sec["a1"])

		# ~30% border-hugging tufts along stone curbs & flagstone edges for natural overhang
		var border_quota: int = int(round(float(sec_grass_quota) * 0.30))
		var placed_border: int = 0
		var border_tries: int = 0
		var max_border_tries: int = maxi(30, border_quota * 4)
		while placed_border < border_quota and border_tries < max_border_tries:
			border_tries += 1
			var cand: Dictionary = _sample_sector_border_point(rng, sec)
			if cand.is_empty():
				break
			var p: Vector3 = cand["pos"] as Vector3
			if not _is_grass_spot_valid(p, space):
				continue
			var lean_yaw: float = float(cand["out_yaw"]) + rng.randf_range(-38.0, 38.0)
			var scale_xz: float = rng.randf_range(0.92, 1.24)
			var scale_y: float = rng.randf_range(0.88, 1.20)
			var xf: Transform3D = _make_tuft_xf(p, lean_yaw, rng.randf_range(3.0, 11.0), scale_xz, scale_y)
			grass_xfs.append(xf)
			grass_customs.append(Color(rng.randf(), 0.0, 0.0, rng.randf()))
			placed_border += 1

		# ~70% organic meadow scatter across sector interior
		var meadow_quota: int = sec_grass_quota - placed_border
		var placed_meadow: int = 0
		var meadow_tries: int = 0
		var max_meadow_tries: int = maxi(40, meadow_quota * 5)
		while placed_meadow < meadow_quota and meadow_tries < max_meadow_tries:
			meadow_tries += 1
			var rr: float = sqrt(lerpf(r0 * r0, r1 * r1, rng.randf()))
			var aa: float = rng.randf_range(a0, a1)
			var p2: Vector2 = _tb._polar_xz(rr, aa)
			# Smooth organic clumping density gate
			var patch_n: float = 0.55 + 0.45 * sin(p2.x * 0.24 + p2.y * 0.17) * cos(p2.x * 0.13 - p2.y * 0.29)
			if rng.randf() > clampf(patch_n + 0.22, 0.35, 1.0):
				continue
			var pos: Vector3 = Vector3(p2.x, sy, p2.y)
			if not _is_grass_spot_valid(pos, space):
				continue
			var scale_xz: float = rng.randf_range(0.88, 1.24)
			var scale_y: float = rng.randf_range(0.84, 1.20)
			var xf: Transform3D = _make_tuft_xf(pos, rng.randf_range(0.0, 360.0), rng.randf_range(-8.5, 8.5), scale_xz, scale_y)
			grass_xfs.append(xf)
			grass_customs.append(Color(rng.randf(), 0.0, 0.0, rng.randf()))
			placed_meadow += 1

		# Clustered wildflower & clover drifts
		var placed_fl: int = 0
		var fl_tries: int = 0
		var max_fl_tries: int = maxi(30, sec_flower_quota * 6)
		while placed_fl < sec_flower_quota and fl_tries < max_fl_tries:
			fl_tries += 1
			var rr_c: float = sqrt(lerpf(r0 * r0, r1 * r1, rng.randf()))
			var aa_c: float = rng.randf_range(a0, a1)
			var ctr2: Vector2 = _tb._polar_xz(rr_c, aa_c)
			var cluster_col: Color = flower_palette[rng.randi() % flower_palette.size()]
			var cluster_sz: int = mini(sec_flower_quota - placed_fl, rng.randi_range(2, 5))
			for _ci: int in range(cluster_sz):
				var off_r: float = rng.randf_range(0.0, 1.35)
				var off_a: float = rng.randf_range(0.0, TAU)
				var fp: Vector3 = Vector3(ctr2.x + cos(off_a) * off_r, sy, ctr2.y + sin(off_a) * off_r)
				if fp.x * fp.x + fp.z * fp.z < r0 * r0 or fp.x * fp.x + fp.z * fp.z > r1 * r1:
					continue
				if not _is_grass_spot_valid(fp, space):
					continue
				var f_sxz: float = rng.randf_range(0.85, 1.22)
				var f_sy: float = rng.randf_range(0.82, 1.18)
				var fxf: Transform3D = _make_tuft_xf(fp, rng.randf_range(0.0, 360.0), rng.randf_range(-4.0, 4.0), f_sxz, f_sy)
				flower_xfs.append(fxf)
				flower_customs.append(Color(cluster_col.r, cluster_col.g, cluster_col.b, rng.randf()))
				placed_fl += 1

	# Top up broad open park sectors so counts always hit target range (8,500..11,000 grass, 1,000..1,400 flowers)
	var broad_indices: Array[int] = [0, 1, 6, 14, 15, 22, 23, 30, 32, 33, 35]
	var topup_tries: int = 0
	while grass_xfs.size() < target_grass and topup_tries < target_grass * 2:
		topup_tries += 1
		var sec: Dictionary = sectors[broad_indices[topup_tries % broad_indices.size()]]
		var r0: float = float(sec["r0"])
		var r1: float = float(sec["r1"])
		var rr: float = sqrt(lerpf(r0 * r0, r1 * r1, rng.randf()))
		var aa: float = rng.randf_range(float(sec["a0"]), float(sec["a1"]))
		var p2: Vector2 = _tb._polar_xz(rr, aa)
		var pos: Vector3 = Vector3(p2.x, float(sec["y"]), p2.y)
		if not _is_grass_spot_valid(pos, space):
			continue
		grass_xfs.append(_make_tuft_xf(pos, rng.randf_range(0.0, 360.0), rng.randf_range(-8.5, 8.5), rng.randf_range(0.88, 1.24), rng.randf_range(0.84, 1.20)))
		grass_customs.append(Color(rng.randf(), 0.0, 0.0, rng.randf()))

	var fl_topup_tries: int = 0
	while flower_xfs.size() < target_flowers and fl_topup_tries < target_flowers * 3:
		fl_topup_tries += 1
		var sec: Dictionary = sectors[broad_indices[fl_topup_tries % broad_indices.size()]]
		var r0: float = float(sec["r0"])
		var r1: float = float(sec["r1"])
		var rr: float = sqrt(lerpf(r0 * r0, r1 * r1, rng.randf()))
		var aa: float = rng.randf_range(float(sec["a0"]), float(sec["a1"]))
		var p2: Vector2 = _tb._polar_xz(rr, aa)
		var pos: Vector3 = Vector3(p2.x, float(sec["y"]), p2.y)
		if not _is_grass_spot_valid(pos, space):
			continue
		var fc: Color = flower_palette[rng.randi() % flower_palette.size()]
		flower_xfs.append(_make_tuft_xf(pos, rng.randf_range(0.0, 360.0), rng.randf_range(-6.0, 6.0), rng.randf_range(0.90, 1.24), rng.randf_range(0.86, 1.20)))
		flower_customs.append(Color(fc.r, fc.g, fc.b, rng.randf()))

	var grass_mesh: ArrayMesh = _build_grass_tuft_mesh()
	var flower_mesh: ArrayMesh = _build_wildflower_tuft_mesh()

	var grass_mat: Material = _resolve_grass_material(false)
	var flower_mat: Material = _resolve_grass_material(true)
	var fade_end_m: float = float(tr_cfg.get("grass_fade_end_m", 48.0))

	_spawn_chunked_grass_multimeshes(g, "R33_GrassBlades3D_MMI", grass_mesh, grass_mat, grass_xfs, grass_customs, 36.0, fade_end_m)
	_spawn_chunked_grass_multimeshes(g, "R33_Wildflowers3D_MMI", flower_mesh, flower_mat, flower_xfs, flower_customs, 36.0, fade_end_m)

	_tb._r33_grass_tuft_count = grass_xfs.size()
	_tb._r33_flower_tuft_count = flower_xfs.size()

func _sample_sector_border_point(rng: RandomNumberGenerator, sec: Dictionary) -> Dictionary:
	var sy: float = float(sec["y"])
	var r0: float = float(sec["r0"])
	var r1: float = float(sec["r1"])
	var a0: float = float(sec["a0"])
	var a1: float = float(sec["a1"])
	var edges: Array[String] = []
	if bool(sec.get("br_in", false)):
		edges.append("r0")
	if bool(sec.get("br_out", false)):
		edges.append("r1")
	if bool(sec.get("ba0", false)):
		edges.append("a0")
	if bool(sec.get("ba1", false)):
		edges.append("a1")
	if edges.is_empty():
		return {}

	var edge: String = edges[rng.randi() % edges.size()]
	var rr: float = 0.0
	var aa: float = 0.0
	var out_yaw: float = 0.0
	if edge == "r0":
		rr = r0 + rng.randf_range(0.03, 0.40)
		aa = rng.randf_range(a0, a1)
		out_yaw = -aa - 90.0
	elif edge == "r1":
		rr = r1 - rng.randf_range(0.03, 0.40)
		aa = rng.randf_range(a0, a1)
		out_yaw = -aa + 90.0
	elif edge == "a0":
		rr = lerpf(r0 + 0.15, r1 - 0.15, rng.randf())
		var da: float = rad_to_deg(rng.randf_range(0.06, 0.42) / maxf(10.0, rr))
		aa = minf(a1, a0 + da)
		out_yaw = -aa
	else:
		rr = lerpf(r0 + 0.15, r1 - 0.15, rng.randf())
		var da2: float = rad_to_deg(rng.randf_range(0.06, 0.42) / maxf(10.0, rr))
		aa = maxf(a0, a1 - da2)
		out_yaw = -aa + 180.0

	var p2: Vector2 = _tb._polar_xz(rr, aa)
	return {"pos": Vector3(p2.x, sy, p2.y), "out_yaw": out_yaw}

func _is_grass_spot_valid(pos: Vector3, space: PhysicsDirectSpaceState3D) -> bool:
	if _is_point_excluded_for_grass(pos):
		return false
	if space != null:
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			Vector3(pos.x, pos.y + 1.85, pos.z),
			Vector3(pos.x, pos.y - 0.65, pos.z)
		)
		q.collision_mask = _tb.LAYER_WALKABLE | _tb.LAYER_SOLID
		q.collide_with_areas = false
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty():
			var hy: float = float((hit["position"] as Vector3).y)
			if absf(hy - pos.y) > 0.08:
				return false
	return true

static func _make_tuft_xf(pos: Vector3, yaw_deg: float, pitch_deg: float, scale_xz: float, scale_y: float) -> Transform3D:
	var b: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg)) * Basis(Vector3.RIGHT, deg_to_rad(pitch_deg))
	b = b.scaled(Vector3(scale_xz, scale_y, scale_xz))
	return Transform3D(b, pos)

func _build_grass_tuft_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 3 crossed curved tapered blades per tuft (2 segments -> 3 tris/blade = 9 tris/tuft, w ~ 0.36..0.46m, h ~ 0.34..0.44m)
	var blade_angles: Array[float] = [0.0, 120.0, 240.0]
	var blade_leans: Array[float] = [0.125, 0.145, 0.115]
	var blade_heights: Array[float] = [0.36, 0.33, 0.39]
	var base_half_w: float = 0.088
	var t_steps: Array[float] = [0.0, 0.46, 1.0]
	var segs: int = t_steps.size() - 1

	for bi: int in range(3):
		var a_rad: float = deg_to_rad(blade_angles[bi])
		var dir_x: float = cos(a_rad)
		var dir_z: float = sin(a_rad)
		var tan_x: float = -dir_z
		var tan_z: float = dir_x
		var rad_off: float = 0.042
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

func _build_wildflower_tuft_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 3 lush pointed diamond leaves (2 tris/leaf -> 6 tris; grayscale COLOR <= 0.42)
	for li: int in range(3):
		var a_rad: float = deg_to_rad(float(li) * 120.0 + 18.0)
		var dx: float = cos(a_rad)
		var dz: float = sin(a_rad)
		var tx: float = -dz
		var tz: float = dx
		var nrm: Vector3 = Vector3(dx * 0.28, 0.94, dz * 0.28).normalized()
		var p_base_c: Vector3 = Vector3(dx * 0.01, -0.01, dz * 0.01)
		var p_mid_l: Vector3 = Vector3(dx * 0.085 - tx * 0.050, 0.082, dz * 0.085 - tz * 0.050)
		var p_mid_r: Vector3 = Vector3(dx * 0.085 + tx * 0.050, 0.082, dz * 0.085 + tz * 0.050)
		var p_tip: Vector3 = Vector3(dx * 0.16, 0.13, dz * 0.16)
		var c0: Color = Color(0.0, 0.0, 0.0, 1.0)
		var c1: Color = Color(0.26, 0.26, 0.26, 1.0)
		var c2: Color = Color(0.42, 0.42, 0.42, 1.0)

		st.set_normal(nrm); st.set_color(c0); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(p_base_c)
		st.set_normal(nrm); st.set_color(c1); st.set_uv(Vector2(0.0, 0.5)); st.add_vertex(p_mid_l)
		st.set_normal(nrm); st.set_color(c2); st.set_uv(Vector2(0.5, 0.85)); st.add_vertex(p_tip)
		st.set_normal(nrm); st.set_color(c0); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(p_base_c)
		st.set_normal(nrm); st.set_color(c2); st.set_uv(Vector2(0.5, 0.85)); st.add_vertex(p_tip)
		st.set_normal(nrm); st.set_color(c1); st.set_uv(Vector2(1.0, 0.5)); st.add_vertex(p_mid_r)

	# 3 slender green stems (1 tri/stem -> 3 tris, COLOR <= 0.46) + 3-petal blossom caps (9 tris -> 18 tris/tuft total)
	var stalk_specs: Array[Array] = [
		[45.0,  0.29, 0.075],
		[170.0, 0.25, 0.085],
		[285.0, 0.31, 0.068],
	]
	for ss: Array in stalk_specs:
		var a_rad: float = deg_to_rad(float(ss[0]))
		var sh: float = float(ss[1])
		var lean: float = float(ss[2])
		var dx: float = cos(a_rad)
		var dz: float = sin(a_rad)
		var tx: float = -dz
		var tz: float = dx
		var stem_n: Vector3 = Vector3(dx * 0.20, 0.96, dz * 0.20).normalized()
		var top_ctr: Vector3 = Vector3(dx * lean, sh, dz * lean)
		var sb0: Vector3 = Vector3(-tx * 0.017, 0.0, -tz * 0.017)
		var sb1: Vector3 = Vector3( tx * 0.017, 0.0,  tz * 0.017)
		var st_tip: Vector3 = top_ctr + Vector3(0.0, 0.008, 0.0)
		var sc_bot: Color = Color(0.0, 0.0, 0.0, 1.0)
		var sc_top: Color = Color(0.46, 0.46, 0.46, 1.0)
		st.set_normal(stem_n); st.set_color(sc_bot); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(sb0)
		st.set_normal(stem_n); st.set_color(sc_top); st.set_uv(Vector2(0.5, 0.8)); st.add_vertex(st_tip)
		st.set_normal(stem_n); st.set_color(sc_bot); st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(sb1)

		# 3-petal cup blossom cap
		var pet_r: float = 0.074
		var cap_col_c: Color = Color(0.84, 0.84, 0.84, 1.0)
		var cap_col_o: Color = Color(1.00, 1.00, 1.00, 1.0)
		for pi: int in range(3):
			var pa0: float = a_rad + float(pi) * (TAU / 3.0)
			var pa_l: float = pa0 - 0.46
			var pa_r: float = pa0 + 0.46
			var p_c: Vector3 = top_ctr + Vector3(0.0, -0.006, 0.0)
			var p_l: Vector3 = top_ctr + Vector3(cos(pa_l) * pet_r, 0.022, sin(pa_l) * pet_r)
			var p_r: Vector3 = top_ctr + Vector3(cos(pa_r) * pet_r, 0.022, sin(pa_r) * pet_r)
			st.set_normal(Vector3.UP); st.set_color(cap_col_c); st.set_uv(Vector2(0.5, 0.88)); st.add_vertex(p_c)
			st.set_normal(Vector3.UP); st.set_color(cap_col_o); st.set_uv(Vector2(0.2, 1.00)); st.add_vertex(p_l)
			st.set_normal(Vector3.UP); st.set_color(cap_col_o); st.set_uv(Vector2(0.8, 1.00)); st.add_vertex(p_r)

	return st.commit()

func _resolve_grass_material(is_flower: bool) -> Material:
	if _tb._mats != null and _tb._mats.has_method("get_grass_blades_3d_mat"):
		var m: Variant = _tb._mats.call("get_grass_blades_3d_mat", is_flower)
		if m is Material:
			return m as Material
	var std: StandardMaterial3D = StandardMaterial3D.new()
	std.cull_mode = BaseMaterial3D.CULL_DISABLED
	std.roughness = 0.88
	std.metallic = 0.0
	std.metallic_specular = 0.05
	std.albedo_color = Color(0.56, 0.78, 0.36) if not is_flower else Color(0.84, 0.86, 0.64)
	return std

func _spawn_chunked_grass_multimeshes(
	parent: Node3D,
	base_name: String,
	mesh: ArrayMesh,
	mat: Material,
	xfs: Array[Transform3D],
	customs: Array[Color],
	cell_size_m: float,
	fade_end_m: float
) -> void:
	if xfs.is_empty() or mesh == null:
		return
	var mm_mesh: ArrayMesh = mesh.duplicate() as ArrayMesh
	if mat != null and mm_mesh.get_surface_count() > 0:
		mm_mesh.surface_set_material(0, mat)

	var cells: Dictionary = {}
	for i: int in range(xfs.size()):
		var xf: Transform3D = xfs[i]
		var p: Vector3 = xf.origin
		var gx: int = int(floor(p.x / cell_size_m))
		var gz: int = int(floor(p.z / cell_size_m))
		var key: String = "%d,%d" % [gx, gz]
		if not cells.has(key):
			cells[key] = {
				"xfs": [] as Array[Transform3D],
				"cust": [] as Array[Color],
				"min": p,
				"max": p,
			}
		var cd: Dictionary = cells[key] as Dictionary
		(cd["xfs"] as Array[Transform3D]).append(xf)
		(cd["cust"] as Array[Color]).append(customs[i] if i < customs.size() else Color(0.0, 0.0, 0.0, 0.0))
		cd["min"] = (cd["min"] as Vector3).min(p)
		cd["max"] = (cd["max"] as Vector3).max(p)

	var keys: Array = cells.keys()
	keys.sort()
	var chunk_idx: int = 0
	for k_v: Variant in keys:
		var cd: Dictionary = cells[k_v] as Dictionary
		var cxfs: Array[Transform3D] = cd["xfs"] as Array[Transform3D]
		var ccust: Array[Color] = cd["cust"] as Array[Color]
		if cxfs.is_empty():
			continue

		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = false
		mm.use_custom_data = true
		mm.instance_count = cxfs.size()
		mm.mesh = mm_mesh
		for ci: int in range(cxfs.size()):
			mm.set_instance_transform(ci, cxfs[ci])
			mm.set_instance_custom_data(ci, ccust[ci])

		var p_min: Vector3 = (cd["min"] as Vector3) - Vector3(0.45, 0.10, 0.45)
		var p_max: Vector3 = (cd["max"] as Vector3) + Vector3(0.45, 0.55, 0.45)
		var cell_aabb: AABB = AABB(p_min, p_max - p_min)
		var half_diag: float = cell_aabb.size.length() * 0.5

		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "%s_%d" % [base_name, chunk_idx]
		mmi.multimesh = mm
		mmi.custom_aabb = cell_aabb
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		mmi.visibility_range_end = fade_end_m + half_diag + 3.0
		mmi.visibility_range_end_margin = 3.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		parent.add_child(mmi)
		if _tb._mats != null:
			_tb._mats.mark_no_batch(mmi)
		chunk_idx += 1


# ---------------------------------------------------------------------------
# 2. 3D Irregular Grass-to-Road & Grass-to-Flagstone Stone Curbs
# ---------------------------------------------------------------------------

func _build_r33_road_curbs() -> void:
	if _tb._root == null or _tb._mats == null:
		return
	var g: Node3D = _tb._make_group("R33_RoadCurbs")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 330901

	# Circular ring curb arcs [radius, y_deck, ang0, ang1]
	var arc_specs: Array[Array] = [
		# +18m Upper Cobble Ring Inner (r = 40.98) — skips CrownStair_E (337.5..346.5) & CrownStair_W (193.5..202.5)
		[40.98, _tb.UPPER_Y,  36.2,  75.3],
		[40.98, _tb.UPPER_Y, 104.7, 131.8],
		[40.98, _tb.UPPER_Y, 144.2, 149.8],
		[40.98, _tb.UPPER_Y, 183.7, 193.2],
		[40.98, _tb.UPPER_Y, 202.8, 224.2],
		[40.98, _tb.UPPER_Y, 239.6, 304.4],
		[40.98, _tb.UPPER_Y, 319.6, 337.2],
		[40.98, _tb.UPPER_Y, 346.8, 359.8],
		# +18m Upper Cobble Ring Outer (r = 48.98)
		[48.98, _tb.UPPER_Y,  36.2,  50.8],
		[48.98, _tb.UPPER_Y,  61.2,  75.3],
		[48.98, _tb.UPPER_Y, 104.7, 108.8],
		[48.98, _tb.UPPER_Y, 119.2, 131.8],
		[48.98, _tb.UPPER_Y, 144.2, 149.8],
		[48.98, _tb.UPPER_Y, 183.7, 223.3],
		[48.98, _tb.UPPER_Y, 232.7, 307.3],
		[48.98, _tb.UPPER_Y, 316.7, 359.8],
		# +9m Mid Cobble Ring Inner (r = 65.72) — skips Bakery bridge pier (78.5..84.8)
		[65.72, _tb.MID_Y,  -2.4,   5.2],
		[65.72, _tb.MID_Y,  27.8,  50.8],
		[65.72, _tb.MID_Y,  61.2,  78.2],
		[65.72, _tb.MID_Y,  85.0, 108.8],
		[65.72, _tb.MID_Y, 119.2, 132.3],
		[65.72, _tb.MID_Y, 143.6, 155.2],
		[65.72, _tb.MID_Y, 178.8, 223.3],
		[65.72, _tb.MID_Y, 232.7, 307.3],
		[65.72, _tb.MID_Y, 316.7, 356.3],
		# +9m Mid Cobble Ring Outer (r = 68.92)
		[68.92, _tb.MID_Y,  23.8,  39.8],
		[68.92, _tb.MID_Y,  48.2,  51.4],
		[68.92, _tb.MID_Y,  60.6,  72.3],
		[68.92, _tb.MID_Y, 100.5, 109.3],
		[68.92, _tb.MID_Y, 118.7, 132.3],
		[68.92, _tb.MID_Y, 165.8, 190.3],
		[68.92, _tb.MID_Y, 207.8, 223.3],
		[68.92, _tb.MID_Y, 232.7, 263.3],
		[68.92, _tb.MID_Y, 276.7, 307.3],
		[68.92, _tb.MID_Y, 316.7, 330.3],
		[68.92, _tb.MID_Y, 349.7, 366.3],
		# +24m Crown Grass-to-Flagstone Inner Border (r = 14.02, clear of Windbell Chapel)
		[14.02, _tb.CROWN_Y, -28.0,  21.4],
		[14.02, _tb.CROWN_Y, 145.6, 207.3],
	]

	var tints: Array[Color] = [
		Color(0.92, 0.91, 0.89),
		Color(0.97, 0.95, 0.92),
		Color(1.01, 0.98, 0.94),
		Color(1.05, 1.01, 0.96),
	]

	for ai: int in range(arc_specs.size()):
		var sp: Array = arc_specs[ai]
		var rad: float = float(sp[0])
		var y_deck: float = float(sp[1])
		var a0: float = float(sp[2])
		var a1: float = float(sp[3])
		var arc_len: float = rad * deg_to_rad(a1 - a0)
		var s: float = 0.35
		while s < arc_len - 0.50:
			var blen: float = rng.randf_range(0.86, 1.22)
			if s + blen > arc_len - 0.15:
				break
			var s_mid: float = s + blen * 0.5
			var ang_d: float = a0 + rad_to_deg(s_mid / rad)
			var p2: Vector2 = _tb._polar_xz(rad, ang_d)
			var h_var: float = rng.randf_range(0.92, 1.06)
			var rad_jit: float = rad + rng.randf_range(-0.015, 0.015)
			var p2_j: Vector2 = _tb._polar_xz(rad_jit, ang_d)
			if not _is_curb_blocked(p2_j, y_deck):
				var yaw_t: float = -ang_d + 90.0 + rng.randf_range(-1.8, 1.8)
				var tint: Color = tints[rng.randi() % tints.size()]
				_spawn_chamfered_curb(g, "CurbArc_%d_%d" % [ai, _tb._r33_curb_block_count], Vector3(p2_j.x, y_deck, p2_j.y), yaw_t, blen, 0.24, 0.075 * h_var, tint)
			s += blen + rng.randf_range(0.07, 0.14)

	# Radial grass-to-flagstone / grass-to-NorthGateLane borders
	var radial_specs: Array[Array] = [
		[_tb.UPPER_Y,  75.95, 29.35, 40.75],
		[_tb.UPPER_Y, 104.05, 29.35, 40.75],
		[_tb.UPPER_Y,  75.95, 49.6, 58.2],
		[_tb.UPPER_Y, 104.05, 49.6, 58.2],
		[_tb.MID_Y,   263.95, 69.5, 87.2],
		[_tb.MID_Y,   276.05, 69.5, 87.2],
	]
	for ri: int in range(radial_specs.size()):
		var rs: Array = radial_specs[ri]
		var y_deck: float = float(rs[0])
		var ang_d: float = float(rs[1])
		var r_cur: float = float(rs[2])
		var r_end: float = float(rs[3])
		var is_plaza_seam: bool = (ri <= 1)
		while r_cur < r_end - 0.55:
			var blen: float = rng.randf_range(0.76, 1.18)
			if r_cur + blen > r_end - 0.12:
				break
			var rm: float = r_cur + blen * 0.5
			var lat_jit: float = rng.randf_range(-0.10, 0.10) if is_plaza_seam else 0.0
			var p2: Vector2 = _tb._polar_xz(rm, ang_d) + Vector2(-sin(deg_to_rad(ang_d)), cos(deg_to_rad(ang_d))) * lat_jit
			if not _is_curb_blocked(p2, y_deck):
				var h_var: float = rng.randf_range(0.95, 1.24) if is_plaza_seam else rng.randf_range(0.92, 1.06)
				var w_curb: float = rng.randf_range(0.28, 0.42) if is_plaza_seam else 0.24
				var yaw_r: float = -ang_d + (rng.randf_range(-4.5, 4.5) if is_plaza_seam else rng.randf_range(-1.5, 1.5))
				var tint: Color = tints[rng.randi() % tints.size()]
				_spawn_chamfered_curb(g, "CurbRad_%d_%d" % [ri, _tb._r33_curb_block_count], Vector3(p2.x, y_deck, p2.y), yaw_r, blen, w_curb, 0.075 * h_var, tint)
			r_cur += blen + rng.randf_range(0.06, 0.14)

	# Soften cam01/cam02 upper plaza grass-to-flagstone radial edges with calm olive-sage shrub clumps & flat stepping stones
	var edge_tints: Array[Color] = [
		Color(0.98, 0.84, 0.72),
		Color(1.04, 0.86, 0.72),
		Color(0.94, 0.82, 0.74),
		Color(1.06, 0.82, 0.74),
	]
	var sage_tints: Array[Color] = [
		Color(0.68, 0.56, 0.44),
		Color(0.74, 0.58, 0.42),
		Color(0.64, 0.54, 0.46),
		Color(0.76, 0.54, 0.46),
	]
	var cluster_radii: Array[float] = [31.3, 34.6, 37.8, 39.5]
	for side_idx: int in range(2):
		var seam_ang: float = 75.95 if side_idx == 0 else 104.05
		var into_grass: float = -1.0 if side_idx == 0 else 1.0
		for ci: int in range(cluster_radii.size()):
			var base_r: float = cluster_radii[ci] + rng.randf_range(-0.65, 0.65)
			var base_ang_off: float = into_grass * rng.randf_range(0.85, 2.85)
			var n_sub: int = 2 if (ci % 2 == 0) else 1
			for sub_i: int in range(n_sub):
				var rr: float = base_r + float(sub_i) * rng.randf_range(0.55, 0.95)
				var ang_off: float = base_ang_off + into_grass * float(sub_i) * rng.randf_range(-0.75, 1.15)
				var tuft_xz: Vector2 = _tb._polar_xz(rr, seam_ang + ang_off)
				if _is_curb_blocked(tuft_xz, _tb.UPPER_Y):
					continue
				var sc_f: float = rng.randf_range(0.72, 1.30) * (0.84 if sub_i > 0 else 1.0)
				var tint_idx: int = (ci * 2 + sub_i + side_idx) % edge_tints.size()
				var sn: Node3D = Tree3DLibrary.add_3d_shrub_flowers(
					g, _tb._mats, "PlazaEdgeHerb_%d_%d_%d" % [side_idx, ci, sub_i],
					Vector3(tuft_xz.x, _tb.UPPER_Y - 0.03, tuft_xz.y),
					sc_f, edge_tints[tint_idx], rng.randf_range(0.0, 360.0)
				)
				sn.scale.y *= rng.randf_range(0.62, 0.78)
				_tb._upgrade_foliage_to_r29_low_sway(sn)
				_apply_olive_sage_shrub_tint(sn, sage_tints[tint_idx], 0.12)
				_set_harbor_accent_lod(sn, 90.0)
			if ci % 2 == 0:
				var paver_xz: Vector2 = _tb._polar_xz(base_r + 0.3, seam_ang - into_grass * rng.randf_range(0.35, 0.75))
				if not _is_curb_blocked(paver_xz, _tb.UPPER_Y):
					_spawn_chamfered_curb(
						g, "PlazaEdgePaver_%d_%d" % [side_idx, ci],
						Vector3(paver_xz.x, _tb.UPPER_Y, paver_xz.y),
						-seam_ang + rng.randf_range(-12.0, 12.0),
						rng.randf_range(0.48, 0.72), rng.randf_range(0.38, 0.54), 0.036,
						tints[ci % tints.size()]
					)

func _get_chamfered_curb_mesh(len_m: float, width_m: float, height_m: float, tint: Color) -> ArrayMesh:
	var lq: float = snappedf(len_m, 0.08)
	var hq: float = snappedf(height_m, 0.005)
	var mkey: String = "%.2f|%.2f|%.3f|%s" % [lq, width_m, hq, tint.to_html(false)]
	if _tb._r33_curb_mesh_cache.has(mkey):
		return _tb._r33_curb_mesh_cache[mkey] as ArrayMesh

	var hx: float = lq * 0.5
	var hz: float = width_m * 0.5
	var cham: float = 0.026
	var ix: float = maxf(0.05, hx - cham)
	var iz: float = maxf(0.03, hz - cham)
	var y_bot: float = -0.028
	var y_sh: float = maxf(0.015, hq - cham)
	var y_top: float = hq

	var b0: Vector3 = Vector3(-hx, y_bot, -hz)
	var b1: Vector3 = Vector3( hx, y_bot, -hz)
	var b2: Vector3 = Vector3( hx, y_bot,  hz)
	var b3: Vector3 = Vector3(-hx, y_bot,  hz)
	var s0: Vector3 = Vector3(-hx, y_sh, -hz)
	var s1: Vector3 = Vector3( hx, y_sh, -hz)
	var s2: Vector3 = Vector3( hx, y_sh,  hz)
	var s3: Vector3 = Vector3(-hx, y_sh,  hz)
	var t0: Vector3 = Vector3(-ix, y_top, -iz)
	var t1: Vector3 = Vector3( ix, y_top, -iz)
	var t2: Vector3 = Vector3( ix, y_top,  iz)
	var t3: Vector3 = Vector3(-ix, y_top,  iz)

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tm: float = 1.6
	var ux: float = lq / tm
	var uz: float = width_m / tm
	var uy_s: float = (y_sh - y_bot) / tm
	var uy_b: float = (y_top - y_sh) / tm

	# Top & bottom (CW winding for Godot back-face culling)
	_tb._emit_quad_uv(st, t0, t1, t2, t3, Vector3.UP, Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uz), Vector2(0, uz))
	_tb._emit_quad_uv(st, b3, b2, b1, b0, Vector3.DOWN, Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uz), Vector2(0, uz))

	# Vertical lower sides
	_tb._emit_quad_uv(st, b3, s3, s2, b2, Vector3(0, 0, 1), Vector2(0, uy_s), Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uy_s))
	_tb._emit_quad_uv(st, b1, s1, s0, b0, Vector3(0, 0, -1), Vector2(0, uy_s), Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uy_s))
	_tb._emit_quad_uv(st, b2, s2, s1, b1, Vector3(1, 0, 0), Vector2(0, uy_s), Vector2(0, 0), Vector2(uz, 0), Vector2(uz, uy_s))
	_tb._emit_quad_uv(st, b0, s0, s3, b3, Vector3(-1, 0, 0), Vector2(0, uy_s), Vector2(0, 0), Vector2(uz, 0), Vector2(uz, uy_s))

	# Top 45-degree chamfer bevels
	_tb._emit_quad_uv(st, s3, t3, t2, s2, Vector3(0, 0.707, 0.707), Vector2(0, uy_b), Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uy_b))
	_tb._emit_quad_uv(st, s1, t1, t0, s0, Vector3(0, 0.707, -0.707), Vector2(0, uy_b), Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uy_b))
	_tb._emit_quad_uv(st, s2, t2, t1, s1, Vector3(0.707, 0.707, 0), Vector2(0, uy_b), Vector2(0, 0), Vector2(uz, 0), Vector2(uz, uy_b))
	_tb._emit_quad_uv(st, s0, t0, t3, s3, Vector3(-0.707, 0.707, 0), Vector2(0, uy_b), Vector2(0, 0), Vector2(uz, 0), Vector2(uz, uy_b))

	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	var mat: ShaderMaterial = _tb._mats.get_world_mat("curb_stone", Vector2.ONE, tint, false, false)
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)
	_tb._r33_curb_mesh_cache[mkey] = mesh
	return mesh

func _spawn_chamfered_curb(
	parent: Node3D,
	cname: String,
	pos: Vector3,
	yaw_deg: float,
	len_m: float,
	width_m: float,
	height_m: float,
	tint: Color
) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = cname
	mi.mesh = _get_chamfered_curb_mesh(len_m, width_m, height_m, tint)
	mi.position = pos
	mi.rotation_degrees.y = yaw_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	_tb._mats._register_mesh_for_batch(mi, true)
	_tb._r33_curb_block_count += 1


# ---------------------------------------------------------------------------
# 3. 3D Retaining Wall & Cliff Masonry Relief
# ---------------------------------------------------------------------------

func _build_r33_canal_sluice_arch() -> void:
	if _tb._root == null or _tb._mats == null:
		return
	var g: Node3D = _tb._make_group("R33_CanalSluiceArch")
	var wf_yaw: float = 90.0 - _tb.WATERFALL_ANG

	# Anchor local frame directly on WaterfallDrop3_CliffWall at r = 91.48, ang = +138 deg (7-8 o'clock)
	var arch_root: Node3D = Node3D.new()
	arch_root.name = "OuterCanal_StoneSluiceArch"
	arch_root.position = _tb._polar_v3(91.48, _tb.WATERFALL_ANG, 0.0)
	arch_root.rotation_degrees.y = wf_yaw
	g.add_child(arch_root)

	# 1. Twin Massive Grounded Sluice Piers (grounded down to _tb.SEABED_Y - 0.25m -> 0 floating, 0 COL2, 0 ZF2)
	var pier_bot: float = _tb.SEABED_Y - 0.25
	var plinth_top: float = _tb.HARBOR_Y + 1.45
	var shaft_top: float = 11.20
	var cap_top: float = 11.68
	var pier_x: float = 4.80
	var pier_z: float = 0.34

	for sgn: float in [-1.0, 1.0]:
		var px: float = sgn * pier_x
		var tag: String = "L" if sgn < 0.0 else "R"
		_tb._mats.add_solid_prop_box(
			arch_root, "SluiceArch_Footing_%s" % tag,
			Vector3(px, (pier_bot + plinth_top) * 0.5, pier_z),
			Vector3(1.76, plinth_top - pier_bot, 1.12),
			Vector3.ZERO, "water_stone_moss", 3.0, Color(0.86, 0.90, 0.89), _tb.LAYER_SOLID, true
		)
		_tb._mats.add_solid_prop_box(
			arch_root, "SluiceArch_Pier_%s" % tag,
			Vector3(px, (plinth_top - 0.04 + shaft_top) * 0.5, pier_z),
			Vector3(1.46, shaft_top - (plinth_top - 0.04), 0.90),
			Vector3.ZERO, "stone_foundation", 3.2, Color(0.95, 0.93, 0.89), _tb.LAYER_SOLID, true
		)
		_tb._mats.add_solid_prop_box(
			arch_root, "SluiceArch_Capital_%s" % tag,
			Vector3(px, (shaft_top - 0.04 + cap_top) * 0.5, pier_z),
			Vector3(1.72, cap_top - (shaft_top - 0.04), 1.10),
			Vector3.ZERO, "curb_stone", 2.4, Color(1.01, 0.98, 0.93), _tb.LAYER_SOLID, true
		)
		_tb._mats.add_solid_prop_box(
			arch_root, "SluiceArch_Finial_%s" % tag,
			Vector3(px, 14.08, pier_z),
			Vector3(1.18, 0.62, 1.08),
			Vector3.ZERO, "curb_stone", 2.0, Color(1.02, 0.99, 0.94), _tb.LAYER_SOLID, true
		)

	# 2. Stepped Stone Voussoir Arch + Protruding Keystone + Spandrel Coping Crown over Canal Mouth
	var arch_span_x: float = 4.45
	var n_voussoirs: int = 9
	for vi: int in range(n_voussoirs):
		var t: float = (float(vi) + 0.5) / float(n_voussoirs)
		var vx: float = lerpf(-arch_span_x, arch_span_x, t)
		var arch_angle: float = t * PI
		var is_center: bool = (vi == n_voussoirs / 2)
		var is_odd: bool = (vi % 2 == 1)
		var vy: float = 11.45 + sin(arch_angle) * 1.85 + (0.06 if is_center else (0.04 if is_odd else -0.04))
		var slope_deg: float = rad_to_deg(atan2(1.85 * cos(arch_angle) * PI, 2.0 * arch_span_x))
		var v_depth: float = 1.14 if is_center else (0.92 if is_odd else 0.82)
		var v_h: float = 0.96 if is_center else (0.76 if is_odd else 0.60)
		var v_sz: Vector3 = Vector3(0.82, v_h, v_depth) if is_center else Vector3(0.92, v_h, v_depth)
		var v_tint: Color = Color(1.04, 1.00, 0.94) if is_center else Color(0.96, 0.94, 0.89)
		_tb._mats.add_solid_prop_box(
			arch_root, "SluiceArch_Voussoir_%d" % vi,
			Vector3(vx, vy, pier_z),
			v_sz,
			Vector3(0.0, 0.0, slope_deg), "curb_stone", 2.2, v_tint, _tb.LAYER_SOLID, true
		)

	# Top spandrel parapet beam bridging pier tops cleanly above voussoir ring
	_tb._mats.add_solid_prop_box(
		arch_root, "SluiceArch_CrownBeam",
		Vector3(0.0, 13.56, pier_z),
		Vector3(11.30, 0.44, 1.00),
		Vector3.ZERO, "curb_stone", 2.8, Color(0.98, 0.95, 0.90), _tb.LAYER_SOLID, true
	)

	# 3. Timber-Iron Sluice Gate Crossbeam & 3 Recessed Spillway Baffle Piers framing water drop
	_tb._mats.add_solid_prop_box(
		arch_root, "SluiceArch_GateCrossbeam",
		Vector3(0.0, 10.68, 0.04),
		Vector3(8.20, 0.34, 0.38),
		Vector3.ZERO, "timber_beam_dark", 2.2, Color.WHITE, _tb.LAYER_SOLID, true
	)
	for bx: float in [-2.10, 0.0, 2.10]:
		_tb._mats.add_solid_prop_box(
			arch_root, "SluiceArch_WeirPier_%.1f" % bx,
			Vector3(bx, 8.95, -0.04),
			Vector3(0.46, 1.08, 0.34),
			Vector3.ZERO, "water_stone_moss", 2.0, Color(0.86, 0.91, 0.90), _tb.LAYER_SOLID, true
		)

	_tb._r33_sluice_arch_built = true

func _is_point_excluded_for_grass(pos: Vector3) -> bool:
	var p2: Vector2 = Vector2(pos.x, pos.z)
	if _is_point_in_building_pad_or_stair(p2, 1.45):
		return true
	if _is_point_near_stair_zone(p2, 1.55):
		return true
	if _tb._is_point_in_waterfall_corridor(p2, 6.8):
		return true

	# Landmarks, plazas, bastion watchtowers & sea forts
	if p2.distance_to(Vector2(_tb.FOUNTAIN_POS.x, _tb.FOUNTAIN_POS.z)) < 11.4:
		return true
	if p2.distance_to(Vector2(_tb.ARENA_POS.x, _tb.ARENA_POS.z)) < 12.2:
		return true
	if p2.distance_to(Vector2(_tb.ARENA_POS.x + 0.5, _tb.ARENA_POS.z - 10.8)) < 3.4:
		return true
	if p2.distance_to(Vector2(_tb.ARENA_POS.x + 5.2, _tb.ARENA_POS.z - 15.2)) < 3.4:
		return true
	if p2.distance_to(Vector2(_tb.NORTH_GATE_POS.x, _tb.NORTH_GATE_POS.z)) < 11.4:
		return true
	if p2.distance_to(Vector2(_tb.WINDMILL_POS.x, _tb.WINDMILL_POS.z)) < 8.4:
		return true

	for wang: float in [175.0, 215.0, 242.0, 298.0, 325.0, 357.0]:
		if p2.distance_to(_tb._polar_xz(91.2, wang)) < 4.35:
			return true
	for sfang: float in [32.0, 148.0]:
		if p2.distance_to(_tb._polar_xz(92.4, sfang)) < 4.55:
			return true

	# Skybridge piers on +9m mid ring
	for pier_pt: Vector2 in [
		_tb._polar_xz(64.20, 81.65),
		_tb._polar_xz(65.56, 14.80),
		_tb._polar_xz(62.94, 159.5),
	]:
		if p2.distance_to(pier_pt) < 3.1:
			return true

	# Retaining wall pilasters
	for pp: Vector2 in _tb._r33_pilaster_zones:
		if p2.distance_to(pp) < 0.92:
			return true

	# Parkour routes, chests, lamps, trees, shrubs
	for pk: Dictionary in _tb._parkour_routes:
		var steps_v: Variant = pk.get("step_tops", [])
		if steps_v is Array:
			for sp_v: Variant in (steps_v as Array):
				if sp_v is Vector3:
					var sp3: Vector3 = sp_v as Vector3
					if absf(sp3.y - pos.y) < 5.0 and p2.distance_to(Vector2(sp3.x, sp3.z)) < 2.1:
						return true

	for cd: Dictionary in _tb._treasure_chests:
		var cp: Vector3 = cd.get("pos", Vector3.ZERO) as Vector3
		if absf(cp.y - pos.y) < 1.5 and p2.distance_to(Vector2(cp.x, cp.z)) < 1.15:
			return true

	for lp: Vector3 in _tb._lamp_positions:
		if absf(lp.y - pos.y) < 1.2 and p2.distance_to(Vector2(lp.x, lp.z)) < 0.90:
			return true

	for tp: Vector3 in _tb._placed_tree_positions:
		if absf(tp.y - pos.y) < 1.2 and p2.distance_to(Vector2(tp.x, tp.z)) < 0.72:
			return true

	for sp: Vector3 in [
		Vector3(-13.5, _tb.CROWN_Y, -14.5), Vector3(13.5, _tb.CROWN_Y, -4.0),
		Vector3(-16.0, _tb.UPPER_Y, -34.0), Vector3(16.0, _tb.UPPER_Y, -34.0),
		Vector3( 22.0, _tb.UPPER_Y,  44.0), Vector3(-22.0, _tb.UPPER_Y, 44.0),
		Vector3(-32.0, _tb.MID_Y, -70.0), Vector3(32.0, _tb.MID_Y, -70.0),
		Vector3( 50.0, _tb.MID_Y,  62.0), Vector3(-26.0, _tb.MID_Y, 74.0),
	]:
		if absf(sp.y - pos.y) < 1.2 and p2.distance_to(Vector2(sp.x, sp.z)) < 1.15:
			return true

	for rp: Vector3 in _tb._reserved_points:
		if absf(rp.y - pos.y) < 1.2 and p2.distance_to(Vector2(rp.x, rp.z)) < 1.25:
			return true

	# Cobble road radial bands
	var r: float = p2.length()
	var ang: float = fposmod(rad_to_deg(atan2(pos.z, pos.x)), 360.0)
	if absf(pos.y - _tb.UPPER_Y) < 0.4:
		if r >= 40.82 and r <= 49.14:
			return true
	elif absf(pos.y - _tb.MID_Y) < 0.4:
		if r >= 65.58 and r <= 69.06:
			return true
		if ang >= 263.5 and ang <= 276.5:
			return true
	elif absf(pos.y - _tb.CROWN_Y) < 0.4:
		if r < 14.08 or r > 27.90:
			return true

	if absf(pos.x) < 6.2 and pos.z < -81.0:
		return true
	if absf(pos.y - _tb.MID_Y) < 0.60 and absf(pos.z) < 7.60 and absf(pos.x) > 64.50:
		return true
	for tp: Vector2 in [
		Vector2(89.5, -6.2), Vector2(89.5, 6.2),
		Vector2(-89.5, -6.2), Vector2(-89.5, 6.2),
	]:
		if p2.distance_to(tp) < 4.55:
			return true
	return false


func _is_curb_blocked(p2: Vector2, y_deck: float) -> bool:
	if _is_point_in_building_pad_or_stair(p2, 1.60):
		return true
	if _is_point_near_stair_zone(p2, 1.65):
		return true
	if _tb._is_point_in_waterfall_corridor(p2, 6.8):
		return true
	for lp: Vector3 in _tb._lamp_positions:
		if absf(lp.y - y_deck) < 1.2 and p2.distance_to(Vector2(lp.x, lp.z)) < 0.85:
			return true
	for pier_pt: Vector2 in [_tb._polar_xz(64.20, 81.65), _tb._polar_xz(65.56, 14.80), _tb._polar_xz(62.94, 159.5)]:
		if absf(y_deck - _tb.MID_Y) < 0.5 and p2.distance_to(pier_pt) < 2.8:
			return true
	if absf(y_deck - _tb.MID_Y) < 0.50 and absf(p2.x) > 64.50 and absf(p2.y) < 7.50:
		return true
	return false


func _build_r33_retaining_wall_relief() -> void:
	if _tb._root == null or _tb._mats == null:
		return
	var g: Node3D = _tb._make_group("R33_RetainingWallRelief")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 330417

	var stone_tints: Array[Color] = [
		Color(0.88, 0.87, 0.85),
		Color(0.94, 0.92, 0.88),
		Color(0.99, 0.96, 0.91),
		Color(0.90, 0.93, 0.95),
		Color(1.05, 1.01, 0.94),
	]
	var ashlar_sizes: Array[Vector2] = [
		Vector2(0.64, 0.34),
		Vector2(0.82, 0.38),
		Vector2(0.94, 0.32),
	]

	# Exact retaining wall specs matching R30/R32 (skip_ranges avoid bridges/stairs/sluice/vines)
	var wall_tiers: Array[Dictionary] = [
		# CrownRetain (+18m -> +24m)
		{"tag": "Crown0", "base_y": _tb.UPPER_Y - 0.06, "deck_y": _tb.UPPER_Y, "top_y": _tb.CROWN_Y - 0.06, "r": 28.98, "th": 0.82, "bal_out": 28.33, "a0":  99.0, "a1": 133.0, "segs":  9, "pil_step": 3, "lobe": false, "skip": [[118.0, 122.0]]},
		{"tag": "Crown1", "base_y": _tb.UPPER_Y - 0.06, "deck_y": _tb.UPPER_Y, "top_y": _tb.CROWN_Y - 0.06, "r": 28.98, "th": 0.82, "bal_out": 28.33, "a0": 143.0, "a1": 190.5, "segs": 12, "pil_step": 3, "lobe": false, "skip": [[166.0, 170.0]]},
		{"tag": "Crown2", "base_y": _tb.UPPER_Y - 0.06, "deck_y": _tb.UPPER_Y, "top_y": _tb.CROWN_Y - 0.06, "r": 28.98, "th": 0.82, "bal_out": 28.33, "a0": 205.5, "a1": 334.5, "segs": 28, "pil_step": 3, "lobe": false, "skip": [[234.0, 238.0], [272.0, 276.0], [310.0, 314.0]]},
		{"tag": "Crown3", "base_y": _tb.UPPER_Y - 0.06, "deck_y": _tb.UPPER_Y, "top_y": _tb.CROWN_Y - 0.06, "r": 28.98, "th": 0.82, "bal_out": 28.33, "a0": 349.5, "a1": 441.0, "segs": 20, "pil_step": 3, "lobe": false, "skip": [[58.0, 62.0]]},
		# UpperRetain (+9m -> +18m)
		{"tag": "Upper0", "base_y": _tb.MID_Y - 0.08,   "deck_y": _tb.MID_Y,   "top_y": _tb.UPPER_Y - 0.06, "r": 59.72, "th": 0.85, "bal_out": 59.17, "a0":  -3.0, "a1":   5.4, "segs":  3, "pil_step": 3, "lobe": false, "skip": []},
		{"tag": "Upper1", "base_y": _tb.MID_Y - 0.08,   "deck_y": _tb.MID_Y,   "top_y": _tb.UPPER_Y - 0.06, "r": 64.60, "th": 0.85, "bal_out": 64.07, "a0":   6.4, "a1":  26.6, "segs":  6, "pil_step": 3, "lobe": true,  "skip": [[11.2, 18.8]]},
		{"tag": "Upper2", "base_y": _tb.MID_Y - 0.08,   "deck_y": _tb.MID_Y,   "top_y": _tb.UPPER_Y - 0.06, "r": 59.72, "th": 0.85, "bal_out": 59.17, "a0":  27.6, "a1":  51.6, "segs":  6, "pil_step": 3, "lobe": false, "skip": [[27.6, 35.2]]},
		{"tag": "Upper3", "base_y": _tb.MID_Y - 0.08,   "deck_y": _tb.MID_Y,   "top_y": _tb.UPPER_Y - 0.06, "r": 59.72, "th": 0.85, "bal_out": 59.17, "a0":  60.4, "a1": 109.6, "segs": 12, "pil_step": 3, "lobe": false, "skip": [[73.5, 76.5], [78.4, 85.2], [103.5, 106.5]]},
		{"tag": "Upper4", "base_y": _tb.MID_Y - 0.08,   "deck_y": _tb.MID_Y,   "top_y": _tb.UPPER_Y - 0.06, "r": 59.72, "th": 0.85, "bal_out": 59.17, "a0": 118.4, "a1": 134.0, "segs":  5, "pil_step": 3, "lobe": false, "skip": []},
		{"tag": "Upper5", "base_y": _tb.MID_Y - 0.08,   "deck_y": _tb.MID_Y,   "top_y": _tb.UPPER_Y - 0.06, "r": 59.72, "th": 0.85, "bal_out": 59.17, "a0": 142.0, "a1": 155.4, "segs":  4, "pil_step": 3, "lobe": false, "skip": []},
		{"tag": "Upper6", "base_y": _tb.MID_Y - 0.08,   "deck_y": _tb.MID_Y,   "top_y": _tb.UPPER_Y - 0.06, "r": 63.40, "th": 0.85, "bal_out": 62.87, "a0": 161.2, "a1": 177.6, "segs":  5, "pil_step": 3, "lobe": true,  "skip": [[161.0, 163.5], [168.5, 171.5]]},
		{"tag": "Upper7", "base_y": _tb.MID_Y - 0.08,   "deck_y": _tb.MID_Y,   "top_y": _tb.UPPER_Y - 0.06, "r": 59.72, "th": 0.85, "bal_out": 59.17, "a0": 178.6, "a1": 224.0, "segs": 10, "pil_step": 3, "lobe": false, "skip": [[215.5, 218.5]]},
		{"tag": "Upper8", "base_y": _tb.MID_Y - 0.08,   "deck_y": _tb.MID_Y,   "top_y": _tb.UPPER_Y - 0.06, "r": 59.72, "th": 0.85, "bal_out": 59.17, "a0": 232.0, "a1": 308.0, "segs": 18, "pil_step": 3, "lobe": false, "skip": [[249.5, 252.5], [293.5, 296.5]]},
		{"tag": "Upper9", "base_y": _tb.MID_Y - 0.08,   "deck_y": _tb.MID_Y,   "top_y": _tb.UPPER_Y - 0.06, "r": 59.72, "th": 0.85, "bal_out": 59.17, "a0": 316.0, "a1": 357.0, "segs": 10, "pil_step": 3, "lobe": false, "skip": []},
		# HarborCliffWall (0m -> +9m)
		{"tag": "Harb0",  "base_y": _tb.HARBOR_Y - 0.10,"deck_y": _tb.HARBOR_Y,"top_y": _tb.MID_Y - 0.06,   "r": 91.55, "th": 0.88, "bal_out": 91.59, "a0":  33.8, "a1":  39.8, "segs":  3, "pil_step": 3, "lobe": false, "skip": [[33.8, 36.2]]},
		{"tag": "Harb1",  "base_y": _tb.HARBOR_Y - 0.10,"deck_y": _tb.HARBOR_Y,"top_y": _tb.MID_Y - 0.06,   "r": 91.55, "th": 0.88, "bal_out": 91.59, "a0":  48.2, "a1":  91.5, "segs": 12, "pil_step": 3, "lobe": false, "skip": [[54.2, 60.4], [85.0, 88.0]]},
		{"tag": "Harb2",  "base_y": _tb.HARBOR_Y - 0.10,"deck_y": _tb.HARBOR_Y,"top_y": _tb.MID_Y - 0.06,   "r": 91.55, "th": 0.88, "bal_out": 91.59, "a0": 100.5, "a1": 134.0, "segs": 10, "pil_step": 3, "lobe": false, "skip": [[121.0, 124.0]]},
		{"tag": "Harb3",  "base_y": _tb.HARBOR_Y - 0.10,"deck_y": _tb.HARBOR_Y,"top_y": _tb.MID_Y - 0.06,   "r": 91.55, "th": 0.88, "bal_out": 91.59, "a0": 142.0, "a1": 146.2, "segs":  2, "pil_step": 2, "lobe": false, "skip": [[142.0, 145.0]]},
	]

	for wt: Dictionary in wall_tiers:
		var tag: String = str(wt["tag"])
		var base_y: float = float(wt["base_y"])
		var deck_y: float = float(wt["deck_y"])
		var top_y: float = float(wt["top_y"])
		var radius: float = float(wt["r"])
		var thickness: float = float(wt["th"])
		var bal_out: float = float(wt["bal_out"])
		var a0: float = float(wt["a0"])
		var a1: float = float(wt["a1"])
		var n_segs: int = int(wt["segs"])
		var pil_step: int = int(wt["pil_step"])
		var is_lobe: bool = bool(wt["lobe"])
		var skip_ranges: Array = wt["skip"] as Array

		var d_ang: float = (a1 - a0) / float(n_segs)
		var chord_in: float = 2.0 * (radius - thickness * 0.58) * sin(deg_to_rad(absf(d_ang) * 0.5)) - 0.10
		var seg_len: float = maxf(0.45, chord_in)
		var wall_out: float = radius + thickness * 0.5
		var wall_h: float = top_y - base_y

		for si: int in range(n_segs):
			var a_mid: float = a0 + (float(si) + 0.5) * d_ang
			var yaw_t: float = -a_mid + 90.0
			var yaw_rad: float = deg_to_rad(yaw_t)
			var seg_ctr_xz: Vector2 = _tb._polar_xz(radius, a_mid)
			var tangent_xz: Vector2 = Vector2(cos(yaw_rad), -sin(yaw_rad))
			var outward_xz: Vector2 = Vector2(sin(yaw_rad), cos(yaw_rad))

			var skip_pil_or_cope: bool = _is_angle_in_ranges(a_mid, skip_ranges)
			var near_end: bool = (si == 0 and n_segs >= 4) or (si == n_segs - 1 and n_segs >= 4)

			# A. Stepped 3D Stone Pilaster every ~10-14 deg (pil_step segments; shift Crown2_7 -> 8 away from UpperInner_N 239.08 deg radial cap)
			var want_pilaster: bool = (not skip_pil_or_cope) and (not near_end) and ((si % pil_step) == 1 or (n_segs <= 3 and si == n_segs / 2))
			if tag == "Crown2" and (si == 7 or si == 8):
				want_pilaster = (not skip_pil_or_cope) and (si == 8)
			if want_pilaster:
				var p_proj: float = 0.34 if is_lobe else 0.42  # >= 0.04m clear of 0.38m Cornice outer face
				var p_plinth_proj: float = p_proj + 0.09
				var p_cap_proj: float = p_proj + 0.08
				var embed_pl: float = 0.22
				var embed_sh: float = 0.11
				var embed_cp: float = 0.04

				# 1. Grounded lower plinth (deck_y - 0.22 .. deck_y + 1.24 -> >=0.07m clear of deck top/bottom & wall base_y, back inside deck inner face -> 0 ZF2)
				var pl_bot: float = deck_y - 0.22
				var pl_top: float = deck_y + 1.24
				var pl_d: float = p_plinth_proj + embed_pl
				var pl_off_z: float = thickness * 0.5 - embed_pl + pl_d * 0.5
				var pl_xz: Vector2 = seg_ctr_xz + outward_xz * pl_off_z
				_tb._mats.add_solid_prop_box(
					g, "R33_PilPlinth_%s_%d" % [tag, si],
					Vector3(pl_xz.x, (pl_bot + pl_top) * 0.5, pl_xz.y),
					Vector3(1.00, pl_top - pl_bot, pl_d),
					Vector3(0.0, yaw_t, 0.0), "curb_stone", 2.8, Color(0.92, 0.90, 0.86), _tb.LAYER_SOLID, true
				)

				# 2. Main stepped shaft (deck_y + 1.18 .. top_y - 0.60 -> distinct back embed_sh = 0.11m -> 0 ZF2)
				var sh_bot: float = deck_y + 1.18
				var sh_top: float = top_y - 0.60
				if sh_top > sh_bot + 0.35:
					var sh_d: float = p_proj + embed_sh
					var sh_off_z: float = thickness * 0.5 - embed_sh + sh_d * 0.5
					var sh_xz: Vector2 = seg_ctr_xz + outward_xz * sh_off_z
					_tb._mats.add_solid_prop_box(
						g, "R33_PilShaft_%s_%d" % [tag, si],
						Vector3(sh_xz.x, (sh_bot + sh_top) * 0.5, sh_xz.y),
						Vector3(0.80, sh_top - sh_bot, sh_d),
						Vector3(0.0, yaw_t, 0.0), "curb_stone", 2.8, Color(0.97, 0.95, 0.91), _tb.LAYER_SOLID, true
					)

				# 3. Upper capital corbel (top_y - 0.66 .. top_y - 0.02 -> distinct back embed_cp = 0.04m -> 0 ZF2)
				var cp_bot: float = top_y - 0.66
				var cp_top: float = top_y - 0.02
				var cp_d: float = p_cap_proj + embed_cp
				var cp_off_z: float = thickness * 0.5 - embed_cp + cp_d * 0.5
				var cp_xz: Vector2 = seg_ctr_xz + outward_xz * cp_off_z
				_tb._mats.add_solid_prop_box(
					g, "R33_PilCap_%s_%d" % [tag, si],
					Vector3(cp_xz.x, (cp_bot + cp_top) * 0.5, cp_xz.y),
					Vector3(0.96, cp_top - cp_bot, cp_d),
					Vector3(0.0, yaw_t, 0.0), "curb_stone", 2.4, Color(1.01, 0.98, 0.93), _tb.LAYER_SOLID, true
				)

				_tb._r33_pilaster_zones.append(pl_xz)
				_tb._r33_wall_pilaster_count += 1

			# B. Thick 3D Overhanging Coping Stone Ledges along wall crest (top_y + 0.02 .. top_y + 0.18)
			if not skip_pil_or_cope and seg_len >= 1.10:
				var r_cope_in: float = maxf(bal_out + 0.10, radius - thickness * 0.40)
				var r_cope_out: float = wall_out + (0.32 if is_lobe else 0.44)
				var cope_d: float = r_cope_out - r_cope_in
				if cope_d >= 0.28:
					var cope_off_z: float = ((r_cope_in + r_cope_out) * 0.5) - radius
					var cope_xz: Vector2 = seg_ctr_xz + outward_xz * cope_off_z
					var cope_w: float = maxf(0.45, seg_len - 0.68)
					var cope_mi: MeshInstance3D = _tb._mats.add_solid_prop_box(
						g, "R33_Coping_%s_%d" % [tag, si],
						Vector3(cope_xz.x, top_y + 0.10, cope_xz.y),
						Vector3(cope_w, 0.16, cope_d),
						Vector3(0.0, yaw_t, 0.0), "curb_stone", 2.4, Color(0.99, 0.97, 0.92), _tb.LAYER_SOLID, true
					)
					if cope_mi != null:
						cope_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					_tb._r33_coping_count += 1

			# C. Staggered Protruding 3D Ashlar Stone Blocks (0.09..0.14m proud of wall face)
			if not want_pilaster and not skip_pil_or_cope:
				var clear_half_x: float = seg_len * 0.5 - 0.42
				var y_min: float = deck_y + 1.38
				var y_max: float = top_y - 0.78
				if clear_half_x >= 0.34 and y_max > y_min + 0.45:
					var n_courses: int = 3 if wall_h >= 7.5 else 2
					for ci: int in range(n_courses):
						var cy_course: float = lerpf(y_min + 0.25, y_max - 0.20, float(ci) / maxf(1.0, float(n_courses - 1)))
						var n_per_course: int = 2 if clear_half_x >= 1.15 else 1
						for bi: int in range(n_per_course):
							if rng.randf() < 0.18:
								continue
							var sz2: Vector2 = ashlar_sizes[rng.randi() % ashlar_sizes.size()]
							var bw: float = minf(sz2.x, clear_half_x * (0.85 if n_per_course == 2 else 1.70))
							if bw < 0.42:
								continue
							var lx: float = 0.0
							if n_per_course == 2:
								var base_lx: float = (-0.52 if bi == 0 else 0.52) * clear_half_x
								lx = clampf(base_lx + rng.randf_range(-0.14, 0.14), -clear_half_x + bw * 0.5, clear_half_x - bw * 0.5)
							else:
								var max_shift: float = maxf(0.02, clear_half_x - bw * 0.5)
								lx = rng.randf_range(-max_shift, max_shift)
							var cy_blk: float = clampf(cy_course + rng.randf_range(-0.18, 0.18), y_min, y_max)
							var proud: float = rng.randf_range(0.095, 0.135)
							var blk_d: float = 0.28
							var off_z: float = thickness * 0.5 + proud - blk_d * 0.5
							var blk_xz: Vector2 = seg_ctr_xz + tangent_xz * lx + outward_xz * off_z
							var tint: Color = stone_tints[rng.randi() % stone_tints.size()]
							var blk_tex: String = "curb_stone" if ((ci + bi) % 2 == 0) else "stone_foundation"
							var ash_mi: MeshInstance3D = _tb._mats.add_solid_prop_box(
								g, "R33_Ashlar_%s_%d_%d_%d" % [tag, si, ci, bi],
								Vector3(blk_xz.x, cy_blk, blk_xz.y),
								Vector3(bw, sz2.y, blk_d),
								Vector3(0.0, yaw_t, 0.0), blk_tex, 2.2, tint, _tb.LAYER_SOLID, true
							)
							if ash_mi != null:
								ash_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
							_tb._r33_protruding_block_count += 1

			# D. Draping Moss / Ivy Clusters tucked onto coping & ledges
			if not skip_pil_or_cope and not want_pilaster and ((si + n_segs) % 5 == 2):
				var v_xz: Vector2 = seg_ctr_xz + outward_xz * (thickness * 0.5 + 0.18)
				var v_sc: Vector3 = Vector3(rng.randf_range(0.82, 1.12), rng.randf_range(0.75, 1.15), rng.randf_range(0.85, 1.08))
				var vn: Node3D = Tree3DLibrary.add_3d_cliff_vine(
					g, _tb._mats, "R33_WallVine_%s_%d" % [tag, si],
					Vector3(v_xz.x, top_y - rng.randf_range(0.18, 0.45), v_xz.y),
					v_sc, 90.0 - a_mid
				)
				_tb._upgrade_foliage_to_r29_low_sway(vn)
				_tb._r33_vine_count += 1

	# E. Coastal Fortress Seawall W/N/E (150.6..389.4 deg, r_out = 95.20, seated on CoastalFortressShelf at y = 3.60)
	var coast_segs: int = 48
	var coast_a0: float = 150.60
	var coast_a1: float = 389.40
	var coast_da: float = (coast_a1 - coast_a0) / float(coast_segs)
	var coast_r_face: float = 95.20 * cos(deg_to_rad(coast_da * 0.5))
	var coast_seg_len: float = 2.0 * 95.20 * sin(deg_to_rad(coast_da * 0.5))
	for csi: int in range(coast_segs):
		var a_mid: float = coast_a0 + (float(csi) + 0.5) * coast_da
		if a_mid < 153.5 or a_mid > 386.5:
			continue
		var yaw_t: float = -a_mid + 90.0
		var yaw_rad: float = deg_to_rad(yaw_t)
		var out_xz: Vector2 = Vector2(sin(yaw_rad), cos(yaw_rad))
		var ctr_xz: Vector2 = _tb._polar_xz(coast_r_face, a_mid)

		if csi % 3 == 1:
			var cp_d: float = 0.54
			var cp_xz: Vector2 = ctr_xz + out_xz * (cp_d * 0.5 - 0.14)
			_tb._mats.add_solid_prop_box(
				g, "R33_CoastPilPlinth_%d" % csi,
				Vector3(cp_xz.x, (3.52 + 4.85) * 0.5, cp_xz.y),
				Vector3(1.10, 4.85 - 3.52, cp_d + 0.08),
				Vector3(0.0, yaw_t, 0.0), "water_stone_moss", 3.0, Color(0.88, 0.90, 0.89), _tb.LAYER_SOLID, true
			)
			_tb._mats.add_solid_prop_box(
				g, "R33_CoastPilShaft_%d" % csi,
				Vector3(cp_xz.x, (4.82 + 8.76) * 0.5, cp_xz.y),
				Vector3(0.88, 8.76 - 4.82, cp_d),
				Vector3(0.0, yaw_t, 0.0), "curb_stone", 3.0, Color(0.93, 0.92, 0.89), _tb.LAYER_SOLID, true
			)
			_tb._r33_wall_pilaster_count += 1
		else:
			var ab_xz: Vector2 = ctr_xz + out_xz * (0.115 - 0.14)
			var sz2: Vector2 = ashlar_sizes[csi % ashlar_sizes.size()]
			var tint: Color = stone_tints[csi % stone_tints.size()]
			var cash_mi: MeshInstance3D = _tb._mats.add_solid_prop_box(
				g, "R33_CoastAshlar_%d" % csi,
				Vector3(ab_xz.x, 6.20 + float(csi % 3) * 0.72, ab_xz.y),
				Vector3(minf(0.95, coast_seg_len - 0.65), sz2.y, 0.28),
				Vector3(0.0, yaw_t, 0.0), "curb_stone", 2.4, tint, _tb.LAYER_SOLID, true
			)
			if cash_mi != null:
				cash_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_tb._r33_protruding_block_count += 1

	_build_r41_cam03_harbor_wall_craft(g)

# ---------------------------------------------------------------------------
# 4. 3D Stone Sluice Arch Mouth at +138 deg (7-8 o'clock Canal Outer Wall)
# ---------------------------------------------------------------------------
	if _tb._root == null:
		return
	var relief_group: Node = _tb._root.get_node_or_null("R33_RetainingWallRelief")
	if relief_group == null:
		return
	var to_remove: Array[Node] = []
	for ch: Node in relief_group.get_children():
		if String(ch.name).begins_with("R33_Coast"):
			to_remove.append(ch)
	for rm: Node in to_remove:
		_tb._disable_and_free_node(rm)
		relief_group.remove_child(rm)
		rm.queue_free()


func _set_harbor_accent_lod(n: Node, vis_end: float = 95.0) -> void:
	if n == null:
		return
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is GeometryInstance3D:
			var gi: GeometryInstance3D = cur as GeometryInstance3D
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			gi.visibility_range_end = vis_end


func _build_r41_cam03_harbor_wall_craft(g: Node3D) -> void:
	if g == null or _tb == null or _tb._mats == null:
		return
	# Enrich Harb1/Harb2 retaining wall along cam03_harbor_market right side & z~80..94 corridor
	# Strictly clear of HarborCliffsideArcade booths (r >= 92.60m) and open walkways.
	var wall_r: float = 91.55
	var wall_half_th: float = 0.44
	var wall_face_r: float = wall_r + wall_half_th  # 91.99m

	# 1. Projecting stone pilasters/buttresses (full-height in open gaps; upper corbel piers y>=3.55m above booth roofs)
	var open_buttress_angs: Array[float] = [65.2, 89.3, 101.6]
	for obi: int in range(open_buttress_angs.size()):
		var ang: float = open_buttress_angs[obi]
		var yaw_t: float = -ang + 90.0
		var pos_pl: Vector2 = _tb._polar_xz(wall_face_r + 0.16, ang)
		_tb._mats.add_solid_prop_box(
			g, "R41_HarbOpenPlinth_%d" % obi,
			Vector3(pos_pl.x, (_tb.HARBOR_Y - 0.16 + 1.28) * 0.5, pos_pl.y),
			Vector3(1.02, 1.44, 0.54),
			Vector3(0.0, yaw_t, 0.0), "curb_stone", 2.8, Color(0.92, 0.90, 0.85), _tb.LAYER_SOLID, true
		)
		var pos_sh: Vector2 = _tb._polar_xz(wall_face_r + 0.14, ang)
		_tb._mats.add_solid_prop_box(
			g, "R41_HarbOpenShaft_%d" % obi,
			Vector3(pos_sh.x, (1.22 + _tb.MID_Y - 0.52) * 0.5, pos_sh.y),
			Vector3(0.80, (_tb.MID_Y - 0.52) - 1.22, 0.44),
			Vector3(0.0, yaw_t, 0.0), "curb_stone", 2.8, Color(0.98, 0.95, 0.90), _tb.LAYER_SOLID, true
		)
		var pos_cp: Vector2 = _tb._polar_xz(wall_face_r + 0.22, ang)
		_tb._mats.add_solid_prop_box(
			g, "R41_HarbOpenCap_%d" % obi,
			Vector3(pos_cp.x, _tb.MID_Y - 0.34, pos_cp.y),
			Vector3(0.98, 0.56, 0.56),
			Vector3(0.0, yaw_t, 0.0), "curb_stone", 2.4, Color(1.02, 0.99, 0.94), _tb.LAYER_SOLID, true
		)

	var upper_pil_angs: Array[float] = [70.2, 79.8, 84.6, 105.6, 110.0, 114.2]
	for upi: int in range(upper_pil_angs.size()):
		var ang_u: float = upper_pil_angs[upi]
		var yaw_u: float = -ang_u + 90.0
		var corbel_xz: Vector2 = _tb._polar_xz(wall_face_r + 0.12, ang_u)
		var c_mi: MeshInstance3D = _tb._mats.add_solid_prop_box(
			g, "R41_HarbUpperCorbel_%d" % upi,
			Vector3(corbel_xz.x, 3.68, corbel_xz.y),
			Vector3(0.92, 0.42, 0.42),
			Vector3(0.0, yaw_u, 0.0), "curb_stone", 2.4, Color(0.92, 0.89, 0.84), _tb.LAYER_SOLID, false
		)
		_set_harbor_accent_lod(c_mi, 95.0)
		var shaft_xz: Vector2 = _tb._polar_xz(wall_face_r + 0.15, ang_u)
		var s_mi: MeshInstance3D = _tb._mats.add_solid_prop_box(
			g, "R41_HarbUpperPilaster_%d" % upi,
			Vector3(shaft_xz.x, (3.85 + 8.55) * 0.5, shaft_xz.y),
			Vector3(0.76, 4.70, 0.42),
			Vector3(0.0, yaw_u, 0.0), "curb_stone", 2.6, Color(0.99, 0.96, 0.91), _tb.LAYER_SOLID, false
		)
		_set_harbor_accent_lod(s_mi, 95.0)

	# 2. Horizontal limestone belt stringcourses & blind masonry arcade ribs breaking flat upper wall
	for belt_arc: Array in [[63.0, 91.2, 8], [100.8, 120.5, 6]]:
		var ba0: float = float(belt_arc[0])
		var ba1: float = float(belt_arc[1])
		var bsegs: int = int(belt_arc[2])
		var bda: float = (ba1 - ba0) / float(bsegs)
		var blen: float = 2.0 * (wall_face_r + 0.14) * sin(deg_to_rad(bda * 0.5)) - 0.14
		for bsi: int in range(bsegs):
			var amid: float = ba0 + (float(bsi) + 0.5) * bda
			var byaw: float = -amid + 90.0
			var belt_xz: Vector2 = _tb._polar_xz(wall_face_r + 0.12, amid)
			var belt_mi: MeshInstance3D = _tb._mats.add_solid_prop_box(
				g, "R41_HarbStringcourse_%d_%d" % [int(ba0), bsi],
				Vector3(belt_xz.x, 4.42, belt_xz.y),
				Vector3(maxf(0.6, blen), 0.24, 0.28),
				Vector3(0.0, byaw, 0.0), "curb_stone", 2.4, Color(0.97, 0.94, 0.88), _tb.LAYER_SOLID, false
			)
			_set_harbor_accent_lod(belt_mi, 95.0)
			var arch_xz: Vector2 = _tb._polar_xz(wall_face_r + 0.09, amid)
			var arch_mi: MeshInstance3D = _tb._mats.add_solid_prop_box(
				g, "R41_HarbFriezeBand_%d_%d" % [int(ba0), bsi],
				Vector3(arch_xz.x, 7.62, arch_xz.y),
				Vector3(maxf(0.5, blen - 0.30), 0.30, 0.22),
				Vector3(0.0, byaw, 0.0), "plaster_warm_ochre", 2.2, Color(0.95, 0.89, 0.78), 0, false
			)
			_set_harbor_accent_lod(arch_mi, 95.0)

	# 3. Decorative warm-gold & cerulean hanging pennants along upper bays (y = 5.0..8.1m)
	var pennant_angs: Array[float] = [68.0, 72.8, 77.6, 82.4, 87.0, 103.5, 107.8, 112.1]
	for pni: int in range(pennant_angs.size()):
		var pang: float = pennant_angs[pni]
		var pyaw: float = -pang + 90.0
		var is_gold: bool = (pni % 2 == 0)
		var p_tex: String = "awning_teal_gold" if is_gold else "awning_blue_cream"
		var p_col: Color = Color(1.06, 0.84, 0.32) if is_gold else Color(0.32, 0.72, 0.98)
		var bar_xz: Vector2 = _tb._polar_xz(wall_face_r + 0.24, pang)
		var bar_mi: MeshInstance3D = _tb._mats.add_solid_prop_box(
			g, "R41_HarbPenBar_%d" % pni,
			Vector3(bar_xz.x, 8.06, bar_xz.y),
			Vector3(1.18, 0.09, 0.34),
			Vector3(0.0, pyaw, 0.0), "timber_beam_dark", 1.4, Color.WHITE, 0, false
		)
		_set_harbor_accent_lod(bar_mi, 95.0)
		var cloth_xz: Vector2 = _tb._polar_xz(wall_face_r + 0.34, pang)
		var upper_mi: MeshInstance3D = _tb._mats.add_solid_prop_box(
			g, "R41_HarbPenTop_%d" % pni,
			Vector3(cloth_xz.x, 6.95, cloth_xz.y),
			Vector3(0.96, 2.08, 0.07),
			Vector3(0.0, pyaw, 0.0), p_tex, 1.4, p_col, 0, false
		)
		_set_harbor_accent_lod(upper_mi, 95.0)
		var tail_mi: MeshInstance3D = _tb._mats.add_solid_prop_box(
			g, "R41_HarbPenTail_%d" % pni,
			Vector3(cloth_xz.x, 5.56, cloth_xz.y),
			Vector3(0.56, 0.78, 0.06),
			Vector3(0.0, pyaw, 0.0), "plaster_warm_ochre", 1.0, Color(1.02, 0.82, 0.34) if not is_gold else Color(0.28, 0.64, 0.90), 0, false
		)
		_set_harbor_accent_lod(tail_mi, 95.0)

	# 4. Clinging organic olive-moss & recessed cascading ivy clusters along upper retaining wall masonry
	var ivy_angs: Array[float] = [66.8, 72.2, 77.2, 82.2, 86.8, 102.6, 107.6, 112.4]
	var moss_tints: Array[Color] = [
		Color(0.28, 0.37, 0.25),
		Color(0.34, 0.42, 0.28),
		Color(0.25, 0.34, 0.23),
	]
	for ivi: int in range(ivy_angs.size()):
		var iang: float = ivy_angs[ivi]
		var iyaw: float = -iang + 90.0
		var v_xz: Vector2 = _tb._polar_xz(wall_face_r + 0.10, iang)
		var v_h: float = 0.88 if (ivi % 2 == 0) else 1.08
		var vn: Node3D = Tree3DLibrary.add_3d_cliff_vine(
			g, _tb._mats, "R41_HarbIvy_%d" % ivi,
			Vector3(v_xz.x, _tb.MID_Y - 0.38 - float(ivi % 3) * 0.28, v_xz.y),
			Vector3(0.86, v_h, 0.84), 90.0 - iang, Color(0.76, 0.80, 0.68)
		)
		_tb._upgrade_foliage_to_r29_low_sway(vn)
		_set_harbor_accent_lod(vn, 95.0)
		_tb._r33_vine_count += 1
		# Irregular stepped small mossy joint tufts (no flat green rectangular panels!)
		var moss_xz: Vector2 = _tb._polar_xz(wall_face_r + 0.05, iang + (0.45 if (ivi % 2 == 0) else -0.40))
		var moss_mi: MeshInstance3D = _tb._mats.add_solid_prop_box(
			g, "R41_HarbMossCluster_%d" % ivi,
			Vector3(moss_xz.x, 4.55 + float(ivi % 3) * 0.58, moss_xz.y),
			Vector3(0.46 + float(ivi % 2) * 0.16, 0.44 + float(ivi % 3) * 0.18, 0.09),
			Vector3(0.0, iyaw + (3.5 if (ivi % 2 == 0) else -3.5), 4.0 if (ivi % 2 == 0) else -4.0),
			"water_stone_moss", 1.8, moss_tints[ivi % moss_tints.size()], 0, false
		)
		_set_harbor_accent_lod(moss_mi, 95.0)
		var fern_xz: Vector2 = _tb._polar_xz(wall_face_r + 0.14, iang - 0.35)
		var fn: Node3D = Tree3DLibrary.add_3d_shrub_flowers(
			g, _tb._mats, "R41_HarbWallTuft_%d" % ivi,
			Vector3(fern_xz.x, 4.35 + float((ivi + 1) % 3) * 0.52, fern_xz.y),
			0.38 + float(ivi % 2) * 0.08, Color(0.96, 0.84, 0.72), float(ivi) * 31.0
		)
		_tb._upgrade_foliage_to_r29_low_sway(fn)
		_apply_olive_sage_shrub_tint(fn, Color(0.66, 0.56, 0.44), 0.12)
		_set_harbor_accent_lod(fn, 95.0)

	# 5. Rustic merchant wall awnings & stacked cargo crate clusters in open wall bays (z~80..93m)
	var bay_specs: Array = [
		{"ang":  62.8, "awn": "awning_red_cream"},
		{"ang":  89.6, "awn": "awning_teal_gold"},
		{"ang": 101.4, "awn": "awning_blue_cream"},
		{"ang": 120.4, "awn": "awning_red_cream"},
	]
	for byi: int in range(bay_specs.size()):
		var bs: Dictionary = bay_specs[byi] as Dictionary
		var bang: float = float(bs["ang"])
		var byaw: float = -bang + 90.0
		var yaw_r: float = deg_to_rad(byaw)
		var tan_xz: Vector2 = Vector2(cos(yaw_r), -sin(yaw_r))
		var out_xz: Vector2 = Vector2(sin(yaw_r), cos(yaw_r))
		var base_xz: Vector2 = _tb._polar_xz(wall_face_r, bang)

		var awn_xz: Vector2 = base_xz + out_xz * 0.64
		var awn_mi: MeshInstance3D = _tb._mats.add_solid_prop_box(
			g, "R41_HarbBayAwning_%d" % byi,
			Vector3(awn_xz.x, _tb.HARBOR_Y + 2.84, awn_xz.y),
			Vector3(2.45, 0.09, 1.38),
			Vector3(16.0, byaw, 0.0), str(bs["awn"]), 1.6, Color.WHITE, 0, false
		)
		_set_harbor_accent_lod(awn_mi, 95.0)
		for sgn_s: float in [-1.0, 1.0]:
			var strut_xz: Vector2 = base_xz + tan_xz * (sgn_s * 1.02) + out_xz * 0.44
			var st_mi: MeshInstance3D = _tb._mats.add_solid_prop_box(
				g, "R41_HarbBayStrut_%d_%d" % [byi, int(sgn_s)],
				Vector3(strut_xz.x, _tb.HARBOR_Y + 2.42, strut_xz.y),
				Vector3(0.11, 0.11, 0.96),
				Vector3(-32.0, byaw, 0.0), "timber_beam_dark", 1.2, Color.WHITE, 0, false
			)
			_set_harbor_accent_lod(st_mi, 95.0)

		# Stacked cargo crates & oak barrel tucked tight against wall (r <= 93.05m)
		var c1_xz: Vector2 = base_xz + tan_xz * -0.45 + out_xz * 0.46
		var c1_mi: MeshInstance3D = _tb._mats.add_solid_prop_box(
			g, "R41_HarbCrateBig_%d" % byi,
			Vector3(c1_xz.x, _tb.HARBOR_Y + 0.38, c1_xz.y),
			Vector3(0.84, 0.76, 0.76),
			Vector3(0.0, byaw + 6.0, 0.0), "wood_planks_oak", 1.4, Color(0.95, 0.87, 0.76), _tb.LAYER_SOLID, false
		)
		_set_harbor_accent_lod(c1_mi, 95.0)
		var c2_xz: Vector2 = base_xz + tan_xz * -0.42 + out_xz * 0.44
		var c2_mi: MeshInstance3D = _tb._mats.add_solid_prop_box(
			g, "R41_HarbCrateTop_%d" % byi,
			Vector3(c2_xz.x, _tb.HARBOR_Y + 1.01, c2_xz.y),
			Vector3(0.56, 0.50, 0.54),
			Vector3(0.0, byaw - 14.0, 0.0), "wood_oak_furniture", 1.2, Color(1.02, 0.94, 0.82), _tb.LAYER_SOLID, false
		)
		_set_harbor_accent_lod(c2_mi, 95.0)
		var c3_xz: Vector2 = base_xz + tan_xz * 0.52 + out_xz * 0.42
		var c3_mi: MeshInstance3D = _tb._mats.add_solid_prop_box(
			g, "R41_HarbCrateSide_%d" % byi,
			Vector3(c3_xz.x, _tb.HARBOR_Y + 0.31, c3_xz.y),
			Vector3(0.68, 0.62, 0.64),
			Vector3(0.0, byaw - 8.0, 0.0), "wood_oak_furniture", 1.3, Color(0.88, 0.78, 0.66), _tb.LAYER_SOLID, false
		)
		_set_harbor_accent_lod(c3_mi, 95.0)


func _apply_olive_sage_shrub_tint(root: Node, sage_tint: Color, backlight: float = 0.12) -> void:
	if root == null:
		return
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch in cur.get_children():
			stack.append(ch)
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh == null:
				continue
			for si: int in range(mi.mesh.get_surface_count()):
				var sm: Material = mi.get_surface_override_material(si)
				if sm == null:
					sm = mi.mesh.surface_get_material(si)
				if sm is ShaderMaterial:
					var shm: ShaderMaterial = sm as ShaderMaterial
					if float(shm.get_shader_parameter(&"backlight_strength")) <= 0.15:
						continue
					var key: String = "%d|%s|%.2f" % [shm.get_rid().get_id(), sage_tint.to_html(false), backlight]
					if not _sage_shrub_mat_cache.has(key):
						var dup: ShaderMaterial = shm.duplicate() as ShaderMaterial
						dup.set_shader_parameter(&"tint", sage_tint)
						dup.set_shader_parameter(&"backlight_strength", backlight)
						dup.set_shader_parameter(&"rim_strength", 0.08)
						_sage_shrub_mat_cache[key] = dup
					mi.set_surface_override_material(si, _sage_shrub_mat_cache[key] as Material)


