extends R31TieredTerrainBuilder
class_name R32TieredTerrainBuilder

## Round 32 Seamless In-Place Multi-Floor & Xenoblade-2 Verticality Terrain Extension.
## - Grand Tavern B1 Ground Cutout: replaces solid `Mid_Deck_TavernPad` with 4 disjoint
##   walkable stone aprons flush at +9.0m (`0.04m` clear around `grand_tavern` 24x18m)
##   and a solid bedrock sub-floor at +4.35m, keeping +4.4m..+9.0m hollow for B1 cellar.
## - Widens `Upper_Deck_GuildPadE` to +35.5 deg (`UpperInner_SE`/`UpperRoad_SE`/
##   `UpperOuter_ESE` trimmed to +35.58 deg) so 24x18m `guild_hall` sits 100% on stone.
## - Opens clean >= 4.2m walk-through gateways in Upper Ring & Waterfall Gorge balustrades.
## - Carves East & West Emerald Harbor Lagoon Basins under `bridge_harbor_lagoon`.
## - Builds 5 Xenoblade-2 Bridges & Sky-Walkways, 6 Jumpable Parkour Routes, and
##   15 Interactive 3D Hinged Treasure Chests (`Chest_01..15`) with smooth lid animation.
## Zero ZF2, zero COL2, zero floating items (`SF = 0`).

const TAVERN_POS_XZ: Vector2 = Vector2(-71.0, 34.0)
const TAVERN_HALF_W: float = 12.04
const TAVERN_HALF_D: float = 9.04
const TAVERN_CELLAR_BED_Y: float = 4.35

var _r32_built: bool = false
var _xc2_bridges: Array[Dictionary] = []
var _parkour_routes: Array[Dictionary] = []
var _treasure_chests: Array[Dictionary] = []
var _chest_by_id: Dictionary = {}
var _chest_anim_entries: Array[Dictionary] = []


func setup(world_root: Node3D, mats: R30Materials, contract: Dictionary) -> void:
	super.setup(world_root, mats, contract)
	if _root != null:
		_root.name = "R32TieredTerrain"


func build(world_root: Node3D, mats: R30Materials, contract: Dictionary) -> void:
	_r32_built = false
	super.build(world_root, mats, contract)
	if _root != null:
		_root.name = "R32TieredTerrain"
	_build_xc2_bridges()
	_build_parkour_routes()
	_build_treasure_chests()
	_r32_built = true


func _clear_state() -> void:
	super._clear_state()
	_r32_built = false
	_xc2_bridges.clear()
	_parkour_routes.clear()
	_treasure_chests.clear()
	_chest_by_id.clear()
	_chest_anim_entries.clear()


func get_xc2_bridges() -> Array[Dictionary]:
	return _xc2_bridges.duplicate(true)


func get_parkour_routes() -> Array[Dictionary]:
	return _parkour_routes.duplicate(true)


func get_treasure_chests() -> Array[Dictionary]:
	return _treasure_chests.duplicate()


func open_treasure_chest(chest_id: String) -> Dictionary:
	if not _chest_by_id.has(chest_id):
		return {}
	var cd: Dictionary = _chest_by_id[chest_id] as Dictionary
	var already_open: bool = bool(cd.get("opened", false))
	cd["opened"] = true
	for ae: Dictionary in _chest_anim_entries:
		if str(ae.get("id", "")) == chest_id:
			ae["target_deg"] = -105.0
			ae["opened"] = true
			_reveal_opened_chest_visuals(ae, false)
	var out: Dictionary = cd.duplicate()
	out["already_opened"] = already_open
	return out


func force_open_instant(chest_id: String) -> Dictionary:
	var out: Dictionary = open_treasure_chest(chest_id)
	if out.is_empty():
		return out
	for ae: Dictionary in _chest_anim_entries:
		if str(ae.get("id", "")) == chest_id:
			ae["cur_deg"] = -105.0
			ae["target_deg"] = -105.0
			var piv: Node3D = ae.get("lid_pivot", null) as Node3D
			if piv != null and is_instance_valid(piv):
				piv.rotation_degrees.x = -105.0
			_reveal_opened_chest_visuals(ae, true)
	return out


func _reveal_opened_chest_visuals(ae: Dictionary, snap_instant: bool) -> void:
	var gem: MeshInstance3D = ae.get("gem", null) as MeshInstance3D
	if gem != null and is_instance_valid(gem):
		gem.visible = true
		if snap_instant:
			gem.position.y = 0.62
	var gold_int: Node3D = ae.get("gold_interior", null) as Node3D
	if gold_int != null and is_instance_valid(gold_int):
		gold_int.visible = true
	var sparkles: Array = ae.get("sparkles", []) as Array
	for si in range(sparkles.size()):
		var sp: MeshInstance3D = sparkles[si] as MeshInstance3D
		if sp != null and is_instance_valid(sp):
			sp.visible = true
			if snap_instant:
				var ft: float = 0.18 + float(si) * 0.21
				var ph: float = float(si) * 1.57
				sp.position = Vector3(cos(ph) * 0.24, 0.52 + ft * 0.68, sin(ph) * 0.16)
				sp.scale = Vector3.ONE * (0.75 + 0.45 * sin(ft * PI))
	var gl: OmniLight3D = ae.get("light", null) as OmniLight3D
	if gl != null and is_instance_valid(gl):
		gl.light_energy = 3.20
		gl.omni_range = 6.5


func step_animations(dt: float) -> void:
	super.step_animations(dt)
	var step_dt: float = clampf(dt, 0.0, 0.1)
	for ae: Dictionary in _chest_anim_entries:
		var is_open: bool = bool(ae.get("opened", false))
		var piv: Node3D = ae.get("lid_pivot", null) as Node3D
		var cur_deg: float = float(ae.get("cur_deg", 0.0))
		var tgt_deg: float = float(ae.get("target_deg", 0.0))
		if piv != null and is_instance_valid(piv) and absf(cur_deg - tgt_deg) > 0.05:
			cur_deg = move_toward(cur_deg, tgt_deg, 240.0 * step_dt)
			ae["cur_deg"] = cur_deg
			piv.rotation_degrees.x = cur_deg
		var ph: float = float(ae.get("phase", 0.0))
		var gl: OmniLight3D = ae.get("light", null) as OmniLight3D
		if gl != null and is_instance_valid(gl):
			var base_e: float = 3.20 if is_open else 0.72
			gl.light_energy = base_e * (0.88 + 0.12 * sin(_anim_t * 3.8 + ph))
		var gem: MeshInstance3D = ae.get("gem", null) as MeshInstance3D
		if gem != null and is_instance_valid(gem) and is_open:
			gem.position.y = 0.62 + sin(_anim_t * 2.8 + ph) * 0.035
			gem.rotation_degrees.y = wrapf(gem.rotation_degrees.y + 55.0 * step_dt, 0.0, 360.0)
		if is_open:
			var sparkles: Array = ae.get("sparkles", []) as Array
			for si in range(sparkles.size()):
				var sp: MeshInstance3D = sparkles[si] as MeshInstance3D
				if sp != null and is_instance_valid(sp):
					var ft: float = fposmod(_anim_t * 0.65 + float(si) * 0.25 + ph * 0.1, 1.0)
					var ang: float = _anim_t * 2.1 + float(si) * 1.57 + ph
					sp.position = Vector3(cos(ang) * 0.25, 0.50 + ft * 0.72, sin(ang) * 0.17)
					sp.rotation_degrees.y = wrapf(sp.rotation_degrees.y + 110.0 * step_dt, 0.0, 360.0)
					sp.scale = Vector3.ONE * (0.65 + 0.55 * sin(ft * PI))


# ---------------------------------------------------------------------------
# Exclusion Zones for Trees (keep bridges, parkour routes, & chests clear)
# ---------------------------------------------------------------------------
func _extract_contract_constraints() -> void:
	super._extract_contract_constraints()
	for seg: Array in [
		[Vector3(8.6, UPPER_Y, 58.6), Vector3(11.2, 17.6, 70.1), 2.8],
		[Vector3(58.5, UPPER_Y, 15.5), Vector3(68.4, UPPER_Y, 18.0), 2.8],
		[Vector3(-61.8, 13.6, 26.8), Vector3(-54.2, UPPER_Y, 21.8), 2.8],
		[Vector3(-36.5, UPPER_Y, 39.5), Vector3(-43.1, UPPER_Y, 32.2), 2.8],
		[Vector3(-46.0, HARBOR_Y, 91.0), Vector3(0.0, 1.2, 105.0), 3.0],
		[Vector3(0.0, 1.2, 105.0), Vector3(42.0, HARBOR_Y, 93.0), 3.0],
		[Vector3(12.0, MID_Y, -87.4), Vector3(25.0, 14.5, -86.8), 2.8],
		[Vector3(81.5, MID_Y, -29.0), Vector3(87.0, 14.5, -22.5), 2.8],
		[Vector3(-64.5, MID_Y, -33.5), Vector3(-74.5, 13.2, -37.2), 2.6],
		[Vector3(1.2, MID_Y, 72.5), Vector3(2.0, 13.4, 82.5), 2.6],
	]:
		var sa: Array = seg as Array
		_stair_zones.append({"p0": sa[0], "p1": sa[1], "half_w": float(sa[2])})

	for pt: Vector3 in [
		Vector3(-53.0, HARBOR_Y, 81.5),
		Vector3(-13.5, UPPER_Y, 52.8),
		Vector3(0.0, CROWN_Y, -22.5),
		Vector3(16.5, CROWN_Y, -17.5),
		Vector3(14.0, CROWN_Y, -14.2),
	]:
		_reserved_points.append(pt)


# ---------------------------------------------------------------------------
# Tier 2 Upper Ring (+18m): Widen GuildPadE + Open Balustrade Sky-Bridge Gateways
# ---------------------------------------------------------------------------
func _build_tier2_upper_ring() -> void:
	var g: Node3D = _make_group("Tier2_UpperPlazaRing")

	# A. Building Pad Wedges (GuildPadE widened to +35.50 deg for 24x18m in-place Guild Hall)
	_mats.add_annulus_sector(g, "Upper_Deck_GuildPadW", UPPER_Y, 29.04, 59.20, 9.15, 0.50, 5.92, 3, "plaza_flagstone", 4.0, Color(1.02, 1.00, 0.95), true, LAYER_WALKABLE, false)
	_mats.add_annulus_sector(g, "Upper_Deck_GuildLobe", UPPER_Y, 29.04, GUILD_LOBE_R, 9.15, GUILD_LOBE_A0, GUILD_LOBE_A1, 6, "plaza_flagstone", 4.0, Color(1.02, 1.00, 0.95), true, LAYER_WALKABLE, false)
	_mats.add_annulus_sector(g, "Upper_Deck_GuildPadE", UPPER_Y, 29.04, 59.20, 9.15, 27.08, 35.50, 4, "plaza_flagstone", 4.0, Color(1.02, 1.00, 0.95), true, LAYER_WALKABLE, false)

	_mats.add_annulus_sector(g, "Upper_Deck_ManorPadS", UPPER_Y, 29.04, 59.20, 9.15, 150.50, 155.92, 3, "plaza_flagstone", 4.0, Color(1.02, 1.00, 0.95), true, LAYER_WALKABLE, false)
	_mats.add_annulus_sector(g, "Upper_Deck_ManorLobe", UPPER_Y, 29.04, MANOR_LOBE_R, 9.15, MANOR_LOBE_A0, MANOR_LOBE_A1, 6, "plaza_flagstone", 4.0, Color(1.02, 1.00, 0.95), true, LAYER_WALKABLE, false)
	_mats.add_annulus_sector(g, "Upper_Deck_ManorPadN", UPPER_Y, 29.04, 59.20, 9.15, 178.08, 183.00, 3, "plaza_flagstone", 4.0, Color(1.02, 1.00, 0.95), true, LAYER_WALKABLE, false)

	# B. Inner Verge (UpperInner_SE trimmed to 35.58 deg)
	var inner_verges: Array = [
		[ 35.58,  75.92, "grass_terrace_wheat", "UpperInner_SE", Color(0.98, 1.02, 0.94)],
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

	# C. Central Windbell Fountain Plaza
	_mats.add_annulus_sector(g, "Upper_Plaza_FountainCore", UPPER_Y, 29.04, 59.20, 9.18, 76.00, 104.00, 11, "plaza_flagstone", 3.8, Color(1.04, 1.01, 0.96), true, LAYER_WALKABLE, false)

	# D. 360-deg Upper Ring Boulevard (UpperRoad_SE trimmed to 35.58 deg)
	for ra in [
		[ 35.58,  75.92, "UpperRoad_SE", 10],
		[104.08, 134.42, "UpperRoad_SW",  8],
		[141.58, 150.42, "UpperRoad_W1",  3],
		[183.08, 360.42, "UpperRoad_N",  36],
	]:
		var rarr: Array = ra as Array
		_mats.add_annulus_sector(g, "Upper_Road_" + str(rarr[2]), UPPER_Y + 0.025, 41.00, 48.96, 9.25, float(rarr[0]), float(rarr[1]), int(rarr[3]), "cobble_street", 3.8, Color(0.98, 0.96, 0.94), true, LAYER_WALKABLE, true)

	# E. Outer Upper Ring Terraces (UpperOuter_ESE trimmed to 35.58 deg)
	var outer_verges: Array = [
		[ 35.58,  51.42, "grass_terrace_wheat", "UpperOuter_ESE", Color(0.98, 1.02, 0.94)],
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

	_build_upper_fountain_plaza(g)

	# 9.0m Curved Retaining Cliff & Balustrades with REAL >= 4.2m Gateways at the 3 Upper Sky-Bridge Connections!
	# Retaining cliff #6 split at 161.2 deg so `bridge_tavern_manor_cliff` steps pass cleanly onto Manor Lobe!
	var upper_cliff_arcs: Array = [
		[ -3.0,   5.4, 59.72, 59.00,  3, []],
		[  6.4,  26.6, 64.60, 63.90,  6, [[6.4, 12.2, 2], [17.4, 26.6, 3]]],   # Gap [12.2..17.4] (5.80m) -> bridge_alchemy_guild_sky
		[ 27.6,  51.6, 59.72, 59.00,  6, [[34.0, 51.6, 5]]],                     # Open [27.6..34.0] behind GuildExtStair_1F_2F -> 0 ZF2!
		[ 60.4, 109.6, 59.72, 59.00, 12, [[60.4, 79.1, 5], [84.3, 109.6, 7]]], # Gap [79.1..84.3] (5.35m) -> bridge_bakery_plaza_sky
		[118.4, 134.0, 59.72, 59.00,  5, []],
		[142.0, 155.4, 59.72, 59.00,  4, []],
		[161.2, 177.6, 63.40, 62.70,  5, []],                                  # Gap [156.4..161.2] (5.25m) -> bridge_tavern_manor_cliff
		[178.6, 224.0, 59.72, 59.00, 10, []],
		[232.0, 308.0, 59.72, 59.00, 18, []],
		[316.0, 357.0, 59.72, 59.00, 10, []],
	]
	for uci in range(upper_cliff_arcs.size()):
		var ua: Array = upper_cliff_arcs[uci] as Array
		_add_curved_retaining_wall_arc(g, "UpperRetain_%d" % uci, MID_Y - 0.08, UPPER_Y - 0.06, float(ua[2]), 0.85, float(ua[0]), float(ua[1]), int(ua[4]), "stone_foundation", true)
		var sub_bals: Array = ua[5] as Array
		if sub_bals.is_empty():
			var b_a0: float = float(ua[0]) + (0.8 if uci == 5 else 0.0)
			var b_a1: float = float(ua[1]) - (0.8 if (uci == 4 or uci == 9) else 0.0)
			_add_curbed_balustrade_arc(g, "UpperBal_%d" % uci, UPPER_Y, float(ua[3]), b_a0, b_a1, int(ua[4]), 1.05)
		else:
			for sbi in range(sub_bals.size()):
				var sb: Array = sub_bals[sbi] as Array
				_add_curbed_balustrade_arc(g, "UpperBal_%d_%d" % [uci, sbi], UPPER_Y, float(ua[3]), float(sb[0]), float(sb[1]), int(sb[2]), 1.05)

	# Lowered masonry wall under the Manor-Tavern stair opening [156.4..161.2] (0.04m clear below 16.50m)
	_add_curved_retaining_wall_arc(g, "UpperRetain_ManorGateSill", MID_Y - 0.08, 16.10, 63.40, 0.85, 156.4, 161.12, 2, "stone_foundation", false)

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
		var b_a: Vector2 = _polar_xz(60.65 if str(rs[0]) == "GuildLobeE" else 59.10, ang_d)
		var lobe_deck_r: float = GUILD_LOBE_R if float(rs[3]) > 64.0 else MANOR_LOBE_R
		var b_b: Vector2 = _polar_xz(lobe_deck_r - 0.25, ang_d)
		var mid_xz: Vector2 = (p_a + p_b) * 0.5
		var span_l: float = float(rs[3]) - float(rs[2])
		var lobe_wall_bot: float = MID_Y - 0.08
		var lobe_wall_top: float = UPPER_Y - 0.10
		_mats.add_solid_prop_box(g, str(rs[0]) + "_Wall", Vector3(mid_xz.x, (lobe_wall_bot + lobe_wall_top) * 0.5, mid_xz.y), Vector3(span_l, lobe_wall_top - lobe_wall_bot, 0.78), Vector3(0.0, -ang_d, 0.0), "stone_foundation", 3.6, Color.WHITE, LAYER_SOLID, true)
		_add_linear_balustrade(g, str(rs[0]) + "_Bal", Vector3(b_a.x, UPPER_Y, b_a.y), Vector3(b_b.x, UPPER_Y, b_b.y), 1.05)

	for uv_idx in range(7):
		var vine_specs: Array = [
			[ 19.5, 65.10], [ 75.0, 60.22], [105.0, 60.22], [170.0, 63.90],
			[217.0, 60.22], [251.0, 60.22], [295.0, 60.22],
		]
		var vs: Array = vine_specs[uv_idx] as Array
		var vang: float = float(vs[0])
		var vn: Node3D = R28Trees.add_3d_cliff_vine(g, _mats, "UpperCliffVine_%d" % uv_idx, _polar_v3(float(vs[1]), vang, UPPER_Y - 0.35), Vector3(1.15, 1.25, 1.0), 90.0 - vang)
		_upgrade_foliage_to_r29_low_sway(vn)

	_build_two_flight_radial_stair(g, "MidToUpperStair_SE",   56.0, 76.0, MID_Y, 68.0, 13.5, 59.16, UPPER_Y, 6.0, 12, MID_Y, true)
	_build_two_flight_radial_stair(g, "MidToUpperStair_SW",  114.0, 76.0, MID_Y, 68.0, 13.5, 59.16, UPPER_Y, 6.0, 12, MID_Y, true)
	_build_two_flight_radial_stair(g, "MidToUpperStair_NE",  -48.0, 76.0, MID_Y, 68.0, 13.5, 59.16, UPPER_Y, 5.4, 12, MID_Y, true)
	_build_two_flight_radial_stair(g, "MidToUpperStair_NW", -132.0, 76.0, MID_Y, 68.0, 13.5, 59.16, UPPER_Y, 5.4, 12, MID_Y, true)


# ---------------------------------------------------------------------------
# Tier 1 Mid Ring (+9m): Seamless Tavern B1 Basement Cavity in [144..165 deg]
# ---------------------------------------------------------------------------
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
		_mats.add_annulus_sector(g, "Mid_Deck_" + str(ma[2]), MID_Y, 60.04, 65.56, 9.15, float(ma[0]), float(ma[1]), segs, str(ma[3]), 4.2, ma[4] as Color, true, LAYER_WALKABLE, false)

	_mats.add_annulus_sector(g, "Mid_Deck_GuildLobeApron", MID_Y, 65.06, 65.78, 9.15, 5.88, 27.12, 6, "grass_terrace_wheat", 4.2, Color(0.98, 1.02, 0.94), true, LAYER_WALKABLE, false)
	_mats.add_annulus_sector(g, "Mid_Deck_ManorLobeApron", MID_Y, 64.18, 65.56, 9.15, 155.88, 178.12, 6, "grass_terrace_wheat", 4.2, Color(0.98, 1.02, 0.94), true, LAYER_WALKABLE, false)

	_mats.add_annulus_sector(g, "Mid_Road_RingA", MID_Y + 0.025, 65.82, 68.90, 9.25, -219.12, 135.12, 56, "cobble_street", 3.8, Color(0.98, 0.96, 0.94), true, LAYER_WALKABLE, true)

	# Outer Mid-Ring Wedges (skipping TavernPad [144..165] which is built with B1 cavity below!)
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

	# Replace Mid_Deck_TavernPad [144..165] with exact 4-apron + hollow B1 cellar cavity!
	_build_mid_tavern_cutout_deck(g)

	_build_east_training_arena_and_bazaar(g)
	_build_north_twin_gatehouse(g)
	_build_mid_perimeter_walls_and_harbor_cliff(g)


func _build_mid_tavern_cutout_deck(parent: Node3D) -> void:
	var tavern_yaw: float = atan2(-TAVERN_POS_XZ.x, -TAVERN_POS_XZ.y)
	var cos_y: float = cos(tavern_yaw)
	var sin_y: float = sin(tavern_yaw)
	var to_local: Callable = func(wx: float, wz: float) -> Vector2:
		var dx: float = wx - TAVERN_POS_XZ.x
		var dz: float = wz - TAVERN_POS_XZ.y
		return Vector2(dx * cos_y - dz * sin_y, dx * sin_y + dz * cos_y)
	var to_world: Callable = func(lx: float, lz: float) -> Vector2:
		return Vector2(TAVERN_POS_XZ.x + lx * cos_y + lz * sin_y, TAVERN_POS_XZ.y - lx * sin_y + lz * cos_y)

	var segs: int = 8
	var r_in: float = 68.95
	var r_out: float = 91.74
	var ang0: float = 144.0
	var ang1: float = 165.0
	var hw: float = TAVERN_HALF_W
	var hd: float = TAVERN_HALF_D

	var buckets: Dictionary = {"S": [], "N": [], "W": [], "E": [], "HOLE": []}
	for i in range(segs):
		var aa0: float = lerpf(ang0, ang1, float(i) / float(segs))
		var aa1: float = lerpf(ang0, ang1, float(i + 1) / float(segs))
		var w00: Vector2 = _polar_xz(r_in, aa0)
		var w10: Vector2 = _polar_xz(r_out, aa0)
		var w11: Vector2 = _polar_xz(r_out, aa1)
		var w01: Vector2 = _polar_xz(r_in, aa1)
		var q: Array[Vector2] = [
			to_local.call(w00.x, w00.y) as Vector2,
			to_local.call(w10.x, w10.y) as Vector2,
			to_local.call(w11.x, w11.y) as Vector2,
			to_local.call(w01.x, w01.y) as Vector2,
		]
		var p_s: Array[Vector2] = _clip_poly_2d(q, 0.0, 1.0, -hd)
		var p_n: Array[Vector2] = _clip_poly_2d(q, 0.0, -1.0, -hd)
		var p_mid_z: Array[Vector2] = _clip_poly_2d(_clip_poly_2d(q, 0.0, 1.0, hd), 0.0, -1.0, hd)
		var p_w: Array[Vector2] = _clip_poly_2d(p_mid_z, -1.0, 0.0, -hw)
		var p_e: Array[Vector2] = _clip_poly_2d(p_mid_z, 1.0, 0.0, -hw)
		var p_hole: Array[Vector2] = _clip_poly_2d(_clip_poly_2d(p_mid_z, 1.0, 0.0, hw), -1.0, 0.0, hw)

		for pair in [["S", p_s], ["N", p_n], ["W", p_w], ["E", p_e], ["HOLE", p_hole]]:
			var pa: Array = pair as Array
			var lpoly: Array[Vector2] = pa[1] as Array[Vector2]
			if lpoly.size() >= 3 and _poly_area_2d(lpoly) > 0.002:
				var wpoly: Array[Vector2] = []
				for lv: Vector2 in lpoly:
					wpoly.append(to_world.call(lv.x, lv.y) as Vector2)
				(buckets[str(pa[0])] as Array).append(_ensure_cw_top_2d(wpoly))

	for tag: String in ["S", "N", "W", "E"]:
		var polys: Array = buckets[tag] as Array
		if not polys.is_empty():
			_build_extruded_poly_group(
				parent, "Mid_Deck_TavernApron_" + tag, polys,
				MID_Y - 9.15, MID_Y, "plaza_flagstone", 4.2, Color(1.03, 1.00, 0.95), LAYER_WALKABLE
			)

	var hole_polys: Array = buckets["HOLE"] as Array
	if not hole_polys.is_empty():
		_build_extruded_poly_group(
			parent, "Mid_Deck_TavernCellarBed", hole_polys,
			MID_Y - 9.15, TAVERN_CELLAR_BED_Y, "stone_foundation", 4.2, Color(0.84, 0.86, 0.88), LAYER_SOLID
		)


static func _clip_poly_2d(poly: Array[Vector2], a: float, b: float, c: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	if poly.is_empty():
		return out
	var n: int = poly.size()
	for i in range(n):
		var p: Vector2 = poly[i]
		var q: Vector2 = poly[(i + 1) % n]
		var dp: float = a * p.x + b * p.y + c
		var dq: float = a * q.x + b * q.y + c
		if dp >= -1e-6:
			out.append(p)
			if dq < -1e-6:
				var t: float = dp / (dp - dq)
				out.append(p.lerp(q, t))
		elif dq >= -1e-6:
			var t2: float = dp / (dp - dq)
			out.append(p.lerp(q, t2))
	# Deduplicate near-identical consecutive vertices
	var clean: Array[Vector2] = []
	for pt in out:
		if clean.is_empty() or clean[clean.size() - 1].distance_to(pt) > 1e-4:
			clean.append(pt)
	if clean.size() >= 2 and clean[0].distance_to(clean[clean.size() - 1]) <= 1e-4:
		clean.pop_back()
	return clean


static func _signed_area_xz(poly: Array[Vector2]) -> float:
	var s: float = 0.0
	var n: int = poly.size()
	for i in range(n):
		var p: Vector2 = poly[i]
		var q: Vector2 = poly[(i + 1) % n]
		s += p.x * q.y - q.x * p.y
	return s * 0.5


static func _poly_area_2d(poly: Array[Vector2]) -> float:
	return absf(_signed_area_xz(poly))


static func _ensure_cw_top_2d(poly: Array[Vector2]) -> Array[Vector2]:
	if _signed_area_xz(poly) < 0.0:
		var rev: Array[Vector2] = poly.duplicate()
		rev.reverse()
		return rev
	return poly


static func _edge_shared_in_polys(polys: Array, skip_pi: int, a: Vector2, b: Vector2) -> bool:
	for pj in range(polys.size()):
		if pj == skip_pi:
			continue
		var other: Array[Vector2] = polys[pj] as Array[Vector2]
		var m: int = other.size()
		for k in range(m):
			var oa: Vector2 = other[k]
			var ob: Vector2 = other[(k + 1) % m]
			if oa.distance_to(b) < 0.004 and ob.distance_to(a) < 0.004:
				return true
	return false


func _build_extruded_poly_group(
	parent: Node3D,
	node_name: String,
	polys: Array,
	y_bot: float,
	y_top: float,
	tex_key: String,
	tile_m: float,
	tint: Color,
	col_layer: int
) -> void:
	var safe_tile: float = maxf(0.25, tile_m)
	var v_h: float = maxf(0.10, (y_top - y_bot) / safe_tile)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var sb: StaticBody3D = StaticBody3D.new()
	sb.name = node_name + "_Col"
	sb.collision_layer = col_layer
	sb.collision_mask = 0

	for pi in range(polys.size()):
		var poly: Array[Vector2] = polys[pi] as Array[Vector2]
		var n: int = poly.size()
		if n < 3:
			continue
		var p0: Vector2 = poly[0]
		for ti in range(1, n - 1):
			var p1: Vector2 = poly[ti]
			var p2: Vector2 = poly[ti + 1]
			var t0: Vector3 = Vector3(p0.x, y_top, p0.y)
			var t1: Vector3 = Vector3(p1.x, y_top, p1.y)
			var t2: Vector3 = Vector3(p2.x, y_top, p2.y)
			_emit_tri_uv(st, t0, t1, t2, Vector3.UP, Vector2(p0.x / safe_tile, p0.y / safe_tile), Vector2(p1.x / safe_tile, p1.y / safe_tile), Vector2(p2.x / safe_tile, p2.y / safe_tile))
			var b0: Vector3 = Vector3(p0.x, y_bot, p0.y)
			var b1: Vector3 = Vector3(p1.x, y_bot, p1.y)
			var b2: Vector3 = Vector3(p2.x, y_bot, p2.y)
			_emit_tri_uv(st, b0, b2, b1, Vector3.DOWN, Vector2(p0.x / safe_tile, p0.y / safe_tile), Vector2(p2.x / safe_tile, p2.y / safe_tile), Vector2(p1.x / safe_tile, p1.y / safe_tile))

		for ei in range(n):
			var ea: Vector2 = poly[ei]
			var eb: Vector2 = poly[(ei + 1) % n]
			if ea.distance_to(eb) < 0.004 or _edge_shared_in_polys(polys, pi, ea, eb):
				continue
			var edge_v: Vector2 = eb - ea
			var elen: float = edge_v.length()
			var n_out: Vector3 = Vector3(edge_v.y / elen, 0.0, -edge_v.x / elen)
			var u_e: float = elen / safe_tile
			_emit_quad_uv(
				st,
				Vector3(eb.x, y_bot, eb.y), Vector3(eb.x, y_top, eb.y),
				Vector3(ea.x, y_top, ea.y), Vector3(ea.x, y_bot, ea.y),
				n_out,
				Vector2(u_e, v_h), Vector2(u_e, 0.0), Vector2(0.0, 0.0), Vector2(0.0, v_h)
			)

		var pts: PackedVector3Array = PackedVector3Array()
		for v2 in poly:
			pts.append(Vector3(v2.x, y_top, v2.y))
			pts.append(Vector3(v2.x, y_bot, v2.y))
		var shp: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
		shp.points = pts
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.name = "PolyCol_%d" % pi
		cs.shape = shp
		sb.add_child(cs)

	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	var mat: ShaderMaterial = _mats.get_world_mat(tex_key, Vector2.ONE, tint, false, false)
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	_mats._register_mesh_for_batch(mi, true)
	mi.add_child(sb)
	_mats._register_collider_for_batch(sb, true)


static func _emit_tri_uv(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, nrm: Vector3, u0: Vector2, u1: Vector2, u2: Vector2) -> void:
	st.set_normal(nrm); st.set_uv(u0); st.add_vertex(p0)
	st.set_normal(nrm); st.set_uv(u1); st.add_vertex(p1)
	st.set_normal(nrm); st.set_uv(u2); st.add_vertex(p2)


static func _emit_quad_uv(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, nrm: Vector3, u0: Vector2, u1: Vector2, u2: Vector2, u3: Vector2) -> void:
	_emit_tri_uv(st, p0, p1, p2, nrm, u0, u1, u2)
	_emit_tri_uv(st, p0, p2, p3, nrm, u0, u2, u3)


# ---------------------------------------------------------------------------
# Tier 0 Harbor Bay (0m): Open Emerald Lagoon Basins Under `bridge_harbor_lagoon`
# ---------------------------------------------------------------------------
func _build_tier0_harbor_and_skirts() -> void:
	var g: Node3D = _make_group("Tier0_HarborBayAndSkirts")

	# A. Harbor Quay Deck Sectors split cleanly around East [67.50..92.12] & West [99.88..113.50] Lagoons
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
	for qw in quay_wedges:
		var qa: Array = qw as Array
		_mats.add_annulus_sector(g, str(qa[4]) + "_Deck", HARBOR_Y, float(qa[2]), float(qa[3]), 3.85, float(qa[0]), float(qa[1]), int(qa[5]), "plaza_flagstone", 4.2, Color(0.99, 0.96, 0.91), true, LAYER_WALKABLE, false)
	_mats.add_annulus_sector(g, "HarborQuay_StairE_NotchFloor_Deck", HARBOR_Y, 87.96, 91.92, 3.85, 40.50, 47.50, 3, "plaza_flagstone", 4.2, Color(0.99, 0.96, 0.91), true, LAYER_WALKABLE, false)
	_mats.add_annulus_sector(g, "HarborQuay_StairS_NotchFloor_Deck", HARBOR_Y, 85.46, 91.92, 3.85, 92.20, 99.80, 3, "plaza_flagstone", 4.2, Color(0.99, 0.96, 0.91), true, LAYER_WALKABLE, false)

	# B. Harbor, Lagoon Basins & Coastal Seabed
	_mats.add_annulus_sector(g, "HarborSeabed_Bay", SEABED_Y, 112.02, 154.96, 0.15, 32.04, 147.96, 30, "water_stone_moss", 8.0, Color(0.28, 0.36, 0.40), true, LAYER_SOLID, false)
	_mats.add_annulus_sector(g, "HarborSeabed_Coastal_WNE", SEABED_Y, 100.74, 154.96, 0.15, 148.06, 391.94, 48, "water_stone_moss", 8.0, Color(0.28, 0.36, 0.40), true, LAYER_SOLID, false)
	_mats.add_annulus_sector(g, "HarborSeabed_Plunge", SEABED_Y, 92.00, 111.96, 0.15, 134.15, 141.85, 4, "water_stone_moss", 6.0, Color(0.28, 0.36, 0.40), true, LAYER_SOLID, false)
	_mats.add_annulus_sector(g, "HarborSeabed_LagoonE", SEABED_Y, 97.50, 107.80, 0.15, 67.50, 92.12, 8, "water_stone_moss", 6.0, Color(0.28, 0.36, 0.40), true, LAYER_SOLID, false)
	_mats.add_annulus_sector(g, "HarborSeabed_LagoonW", SEABED_Y, 97.50, 107.80, 0.15, 99.88, 113.50, 5, "water_stone_moss", 6.0, Color(0.28, 0.36, 0.40), true, LAYER_SOLID, false)

	# C. Emerald Bay & Lagoon Water (-0.70m)
	_build_bay_water_sector(g, "HarborBayWater_Main", WATER_Y, 112.02, 154.96, 32.00, 148.00, 32)
	_build_bay_water_sector(g, "HarborBayWater_Coastal_WNE", WATER_Y, 100.35, 154.96, 148.00, 392.00, 52)
	_build_bay_water_sector(g, "HarborBayWater_SeaFortCornerW", WATER_Y, 95.80, 100.35, 148.00, 150.60, 4)
	_build_bay_water_sector(g, "HarborBayWater_SeaFortCornerE", WATER_Y, 95.80, 100.35, 389.40, 392.00, 4)
	_build_bay_water_sector(g, "HarborBayWater_PlungeLagoon", WATER_Y, 92.00, 111.96, 133.80, 142.20, 5)
	_build_bay_water_sector(g, "HarborBayWater_LagoonE", WATER_Y, 97.48, 107.82, 67.50, 92.12, 8)
	_build_bay_water_sector(g, "HarborBayWater_LagoonW", WATER_Y, 97.48, 107.82, 99.88, 113.50, 5)

	# Low stone coping curbs framing the East & West Harbor Lagoons (0.36m inset from deck edge -> 0 ZF2; open [85.5..92.1] around central Harbor Gazebo!)
	_add_quay_bollard_guard_arc(g, "LagoonInnerCurbE", HARBOR_Y, 97.10, 67.50, 92.00, 6)
	_add_quay_bollard_guard_arc(g, "LagoonOuterCurbE", HARBOR_Y, 108.20, 67.50, 85.50, 5)
	_add_quay_bollard_guard_arc(g, "LagoonInnerCurbW", HARBOR_Y, 97.10, 100.00, 113.40, 4)
	_add_quay_bollard_guard_arc(g, "LagoonOuterCurbW", HARBOR_Y, 108.20, 100.00, 113.40, 4)

	# Organic mossy stepped stone shoreline rock clusters softening the square Plunge Lagoon walls
	for pr_spec in [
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

	# D. Stepped Coastal Fortress Seawall & Reef
	_mats.add_annulus_sector(g, "CoastalFortressWall_WNE", MID_Y - 0.16, 91.84, 95.20, 12.80, 150.60, 389.40, 48, "stone_foundation", 4.5, Color(0.90, 0.89, 0.86), true, LAYER_SOLID, false)
	_mats.add_annulus_sector(g, "CoastalFortressShelf_WNE", 3.60, 95.32, 98.10, 7.50, 150.60, 389.40, 48, "water_stone_moss", 5.0, Color(0.84, 0.86, 0.85), true, LAYER_SOLID, false)
	_mats.add_annulus_sector(g, "CoastalSeaReef_WNE", 0.45, 98.22, 100.60, 4.29, 150.60, 389.40, 48, "cliff_rock_strata", 5.5, Color(0.76, 0.78, 0.78), true, LAYER_SOLID, false)
	for cbi in range(12):
		var c_ang: float = 160.0 + float(cbi) * 20.0
		var b_rad: float = 96.8 if (cbi % 2 == 0) else 99.1
		var b_y: float = 3.25 if (cbi % 2 == 0) else 0.10
		_add_river_boulder_with_col(g, "CoastalCliffBoulder_%d" % cbi, _polar_v3(b_rad, c_ang, b_y), Vector3(1.45, 1.35, 1.30), -c_ang + 25.0, (cbi % 2 == 0), WATER_Y + 0.9)

	# E. 2 Wide Harbor Stairs
	_build_two_flight_radial_stair(g, "HarborStair_S", 96.0, 101.5, HARBOR_Y, 93.5, 4.5, 85.5, MID_Y, 6.0, 12, HARBOR_Y)
	_build_two_flight_radial_stair(g, "HarborStair_E", 44.0, 104.0, HARBOR_Y, 96.0, 4.5, 88.0, MID_Y, 5.6, 12, HARBOR_Y)

	# F. Quay Bollard Guardrails
	for qga in [
		[ 33.5,  72.6,  8],
		[ 77.4,  93.4,  4],
		[ 98.6, 111.6,  4],
		[116.4, 133.2,  5],
		[142.8, 146.5,  2],
	]:
		var qa: Array = qga as Array
		_add_quay_bollard_guard_arc(g, "QuayGuard_%.0f" % float(qa[0]), HARBOR_Y, 111.75, float(qa[0]), float(qa[1]), int(qa[2]))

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


# ---------------------------------------------------------------------------
# Cascading Waterfall: Open 4.3m Canal2Bal Gateway at r = 51.65..55.95m for Gorge Arch Bridge
# ---------------------------------------------------------------------------
func _build_cascading_waterfall() -> void:
	var g: Node3D = _make_group("Waterfall_4TierCascade")
	var wf_yaw: float = 90.0 - WATERFALL_ANG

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
			_mats.add_solid_prop_box(g, "Canal2Wall_%.0f_%.0f" % [ang_w, float(ra[0])], Vector3(mid.x, 17.36, mid.y), Vector3(float(ra[1]) - float(ra[0]), 0.72, 0.54), Vector3(0.0, -ang_w, 0.0), "water_stone_moss", 3.0, Color.WHITE, LAYER_SOLID, true)
		# Split outer balustrade [48.45..59.45] leaving 4.85m gateway at r=[51.40..56.25] for bridge_waterfall_gorge_arch!
		for bal_r in [[29.22, 40.05], [48.45, 51.40], [56.25, 59.45]]:
			var bra: Array = bal_r as Array
			var ba: Vector2 = _polar_xz(float(bra[0]), ang_b)
			var bb: Vector2 = _polar_xz(float(bra[1]), ang_b)
			_add_linear_balustrade(g, "Canal2Bal_%.0f_%.0f" % [ang_w, float(bra[0])], Vector3(ba.x, UPPER_Y, ba.y), Vector3(bb.x, UPPER_Y, bb.y), 1.05)

	_build_waterfall_stone_bridge(g, "WaterfallAqueductBridge1", UPPER_Y + 0.065, 44.25, 9.40, 7.90, wf_yaw)
	_add_mist_gpu_particles(g, "UpperWaterfallMistGPU", _polar_v3(31.2, WATERFALL_ANG, UPPER_Y + 0.25), Vector3(1.9, 0.30, 1.4), 10, 0.65, 1.30)

	_mats.add_solid_prop_box(g, "WaterfallDrop2_CliffWall", _polar_v3(59.76, WATERFALL_ANG, (MID_Y - 0.08 + UPPER_Y - 0.12) * 0.5), Vector3(7.90, (UPPER_Y - 0.12) - (MID_Y - 0.08), 0.44), Vector3(0.0, wf_yaw, 0.0), "water_stone_moss", 3.4, Color(0.50, 0.56, 0.55), LAYER_SOLID, true)
	var wf_mat2: ShaderMaterial = _mats.get_waterfall_mat(1.60)
	_water_mats.append(wf_mat2)
	var wf_m_pos: Vector3 = _polar_v3(59.95, WATERFALL_ANG, UPPER_Y - 0.12)
	var wf_m_sc: Vector3 = Vector3(1.18, 0.74, 1.05)
	_mats.add_r27_glb_instance(g, "WaterfallMidSheet", "curved_waterfall_sheet.glb", wf_m_pos, wf_m_sc, wf_yaw, {"_all": wf_mat2}, false, false)
	_add_waterfall_sheet_backing_col(g, "WaterfallMidSheet", wf_m_pos, wf_m_sc, wf_yaw)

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

	_build_waterfall_stone_bridge(g, "WaterfallStoneBridge2", MID_Y + 0.065, 70.50, 9.80, 9.20, wf_yaw)
	_add_mist_gpu_particles(g, "MidWaterfallMistGPU", _polar_v3(62.4, WATERFALL_ANG, MID_Y + 0.25), Vector3(2.2, 0.30, 1.5), 10, 0.65, 1.30)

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
	for wp_b in [
		["UpperPoolRock_E1", 31.8, 135.25, 17.28, Vector3(0.55, 0.44, 0.62),  18.0, false, 17.75],
		["UpperPoolRock_W1", 31.8, 140.75, 17.28, Vector3(0.54, 0.42, 0.60), -22.0, false, 17.75],
		["UpperPoolRock_E2", 34.6, 135.15, 17.34, Vector3(0.46, 0.36, 0.54),  40.0, false, 17.75],
		["UpperPoolRock_W2", 34.6, 140.85, 17.34, Vector3(0.48, 0.38, 0.56), -35.0, false, 17.75],
		["MidPoolRock_E1",   61.6, 136.55,  8.18, Vector3(0.48, 0.40, 0.50),  25.0, true,   8.80],
		["MidPoolRock_W1",   61.6, 139.45,  8.18, Vector3(0.48, 0.40, 0.50), -28.0, true,   8.80],
		["MidPoolRock_E2",   65.0, 136.35,  8.34, Vector3(0.46, 0.38, 0.48), -12.0, false,  8.80],
		["MidPoolRock_W2",   65.0, 139.65,  8.34, Vector3(0.45, 0.36, 0.48),  32.0, false,  8.80],
	]:
		var wba: Array = wp_b as Array
		_add_river_boulder_with_col(g, str(wba[0]), _polar_v3(float(wba[1]), float(wba[2]), float(wba[3])), wba[4] as Vector3, float(wba[5]), bool(wba[6]), float(wba[7]))


# ---------------------------------------------------------------------------
# 5 Xenoblade 2 Bridges & Sky-Walkways
# ---------------------------------------------------------------------------
func _build_xc2_bridges() -> void:
	var g: Node3D = _make_group("XC2_SkyBridgesAndWalkways")

	# 1. bridge_bakery_plaza_sky (Collinear Sill -> Mia-aligned Landing -> Mia Rooftop, 0 skew & 0 ZF2!)
	var b1_sill1: Vector3 = _polar_v3(60.58, 81.65, UPPER_Y)
	var b1_end: Vector3 = _bld_l2w(Vector3(12.0, MID_Y, 77.0), Vector2(10.0, 52.0), 0.20, Vector3(0.25, 8.472, 8.24))
	var b1_dir_xz: Vector3 = Vector3(b1_end.x - b1_sill1.x, 0.0, b1_end.z - b1_sill1.z).normalized()
	var b1_sill0: Vector3 = Vector3(b1_sill1.x, UPPER_Y + 0.032, b1_sill1.z) - b1_dir_xz * 1.62
	_build_sky_pergola_bridge(
		g, "Bridge_BakeryPlazaSky",
		b1_sill0, b1_sill1, b1_end, 3.20,
		[_polar_v3(64.20, 81.65, MID_Y)],
		Color(0.98, 0.90, 0.78), true, 3
	)
	# Mia-aligned non-skewed rooftop connector landing (top 17.60m, bot 17.51m -> 0.03m over BridgeMouthApron 17.57m, 0.06m over bot 17.45m, 0.115m over CorniceZ_1!)
	var bk_land_yaw: float = rad_to_deg(atan2(10.0 - 12.0, 52.0 - 77.0))
	var bk_land_pos: Vector3 = _bld_l2w(Vector3(12.0, MID_Y, 77.0), Vector2(10.0, 52.0), 0.20, Vector3(0.25, 8.40, 7.88))
	_mats.add_solid_prop_box(g, "BakeryBridge_Landing_Deck", bk_land_pos + Vector3(0.0, -0.045, 0.0), Vector3(3.28, 0.09, 0.84), Vector3(0.0, bk_land_yaw, 0.0), "harbor_wood_pier", 2.4, Color(0.98, 0.94, 0.88), LAYER_WALKABLE, true)
	for sgn_bk: float in [-1.0, 1.0]:
		var bk_rail_pos: Vector3 = _bld_l2w(Vector3(12.0, MID_Y, 77.0), Vector2(10.0, 52.0), 0.20, Vector3(0.25 + sgn_bk * 1.71, 8.40, 7.85))
		_mats.add_solid_prop_box(g, "BakeryBridge_LandRail_%d" % int(sgn_bk), bk_rail_pos + Vector3(0.0, 0.94, 0.0), Vector3(0.22, 0.12, 0.74), Vector3(0.0, bk_land_yaw, 0.0), "wood_oak_furniture", 1.8, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)
		_mats.add_world_collider_box(g, "BakeryBridge_LandGuard_%d" % int(sgn_bk), bk_rail_pos + Vector3(0.0, 0.50, 0.0), Vector3(0.22, 1.04, 0.74), bk_land_yaw, LAYER_GUARDRAIL, true)
	_xc2_bridges.append({
		"id": "bridge_bakery_plaza_sky",
		"name_zh": "蜂蜜茶园跨街天桥",
		"waypoints": [Vector3(8.6, 18.0, 58.6), Vector3(9.9, 17.8, 64.1), Vector3(11.1, 17.6, 70.6)],
		"width_m": 3.2,
	})

	# 2. bridge_alchemy_guild_sky (Collinear Sill -> Guild Lobe -> Alchemy Rooftop, >= 0.04m clear of UpperRetain_1 Buttress/Cornice!)
	var b2_sill1: Vector3 = _polar_v3(65.50, 14.80, UPPER_Y)
	var b2_end: Vector3 = _bld_l2w(Vector3(76.0, MID_Y, 20.0), Vector2.ZERO, 0.20, Vector3(0.0, 8.80, 8.32))
	var b2_dir_xz: Vector3 = Vector3(b2_end.x - b2_sill1.x, 0.0, b2_end.z - b2_sill1.z).normalized()
	var b2_sill0: Vector3 = Vector3(b2_sill1.x, UPPER_Y + 0.032, b2_sill1.z) - b2_dir_xz * 1.68
	_build_sky_pergola_bridge(
		g, "Bridge_AlchemyGuildSky",
		b2_sill0, b2_sill1, b2_end, 3.20,
		[_polar_v3(65.56, 14.80, MID_Y)],
		Color(0.84, 0.96, 0.86), true, 2
	)
	# Seamless Alchemy Rooftop threshold apron (top 18.032m, bot 17.942m, width 3.28m -> 0 gap & 0 ZF2!)
	var al_land_yaw: float = rad_to_deg(atan2(-76.0, -20.0))
	var al_land_pos: Vector3 = _bld_l2w(Vector3(76.0, MID_Y, 20.0), Vector2.ZERO, 0.20, Vector3(0.0, 8.832, 7.94))
	_mats.add_solid_prop_box(g, "AlchemyBridge_Landing_Deck", al_land_pos + Vector3(0.0, -0.045, 0.0), Vector3(3.28, 0.09, 0.92), Vector3(0.0, al_land_yaw, 0.0), "harbor_wood_pier", 2.4, Color(0.98, 0.94, 0.88), LAYER_WALKABLE, true)
	for sgn_al: float in [-1.0, 1.0]:
		var al_rail_pos: Vector3 = _bld_l2w(Vector3(76.0, MID_Y, 20.0), Vector2.ZERO, 0.20, Vector3(sgn_al * 1.54, 8.80, 7.92))
		_mats.add_solid_prop_box(g, "AlchemyBridge_LandRail_%d" % int(sgn_al), al_rail_pos + Vector3(0.0, 0.94, 0.0), Vector3(0.16, 0.12, 0.62), Vector3(0.0, al_land_yaw, 0.0), "wood_oak_furniture", 1.8, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)
		_mats.add_world_collider_box(g, "AlchemyBridge_LandGuard_%d" % int(sgn_al), al_rail_pos + Vector3(0.0, 0.50, 0.0), Vector3(0.18, 1.04, 0.62), al_land_yaw, LAYER_GUARDRAIL, true)
	_xc2_bridges.append({
		"id": "bridge_alchemy_guild_sky",
		"name_zh": "星露草药跨街花桥",
		"waypoints": [Vector3(58.5, 18.0, 15.5), Vector3(65.1, 18.0, 17.2), Vector3(68.8, 18.0, 18.1)],
		"width_m": 3.2,
	})

	# 3. bridge_tavern_manor_cliff (Tavern 2F Balcony [-61.8, 13.6, 26.8] -> Manor Lobe [-54.2, 18.0, 21.8])
	_build_tavern_manor_cliff_bridge(g)
	_xc2_bridges.append({
		"id": "bridge_tavern_manor_cliff",
		"name_zh": "酒馆崖壁阶梯栈桥",
		"waypoints": [Vector3(-61.8, 13.6, 26.8), _polar_v3(62.94, 159.5, UPPER_Y), Vector3(-54.2, 18.0, 21.8)],
		"width_m": 2.8,
	})

	# 4. bridge_waterfall_gorge_arch (Sleek arch over Waterfall Canal 2 at r = 53.8m, open sightline to Upper_Road!)
	var wf_p0: Vector3 = _polar_v3(53.8, 132.8, UPPER_Y)
	var wf_mid: Vector3 = _polar_v3(53.8, 138.0, UPPER_Y + 0.90)
	var wf_p1: Vector3 = _polar_v3(53.8, 143.2, UPPER_Y)
	_build_waterfall_gorge_arch_bridge(g, wf_p0, wf_mid, wf_p1, 3.60)
	_xc2_bridges.append({
		"id": "bridge_waterfall_gorge_arch",
		"name_zh": "飞瀑观景高空拱桥",
		"waypoints": [wf_p0, wf_mid, wf_p1],
		"width_m": 3.6,
	})

	# 5. bridge_harbor_lagoon (Lighthouse quay -> High Harbor Arch over HarborStair_S promenade -> Octagonal Gazebo [0, 1.2, 104.5] -> Waterwheel quay)
	var hb_pts: Array[Vector3] = [
		Vector3(-46.0, 0.03, 91.0),
		Vector3(-35.0, 0.65, 97.6),
		Vector3(-23.0, 1.20, 103.0),
		Vector3(-11.0, 2.72, 106.4),
		Vector3(  0.0, 1.20, 104.5),
		Vector3( 14.0, 1.00, 102.0),
		Vector3( 28.0, 0.55, 98.0),
		Vector3( 42.0, 0.03, 93.0),
	]
	_build_harbor_lagoon_bridge(g, hb_pts, 3.60)
	_xc2_bridges.append({
		"id": "bridge_harbor_lagoon",
		"name_zh": "翡翠海湾跨水连廊桥",
		"waypoints": hb_pts,
		"width_m": 3.6,
	})


func _build_sky_pergola_bridge(
	parent: Node3D,
	bname: String,
	sill_start: Vector3,
	deck_start: Vector3,
	deck_end: Vector3,
	width_m: float,
	pier_bases: Array,
	flower_tint: Color,
	with_pergola: bool,
	pergola_bays: int
) -> void:
	var br: Node3D = Node3D.new()
	br.name = bname
	parent.add_child(br)

	# 0.09m-thick flat stone sill plate at sill_start.y (+0.032m over Upper_Deck 18.00m & Main_Deck, width +0.08 -> 0 gap & 0 ZF2!)
	var sill_delta: Vector3 = deck_start - sill_start
	var sill_horiz: Vector2 = Vector2(sill_delta.x, sill_delta.z)
	var sill_len: float = maxf(0.4, sill_horiz.length())
	var sill_fwd: Vector3 = Vector3(sill_horiz.x, 0.0, sill_horiz.y).normalized()
	var sill_yaw: float = atan2(-sill_fwd.x, -sill_fwd.z)
	var sill_full_len: float = sill_len + 0.14
	var sill_node: Node3D = Node3D.new()
	sill_node.name = bname + "_Sill"
	sill_node.position = Vector3(sill_start.x, sill_start.y, sill_start.z) + sill_fwd * (sill_len * 0.5 + 0.02)
	sill_node.rotation = Vector3(0.0, sill_yaw, 0.0)
	br.add_child(sill_node)
	_mats.add_solid_prop_box(sill_node, "Sill_Deck", Vector3(0.0, -0.045, 0.0), Vector3(width_m + 0.08, 0.09, sill_full_len), Vector3.ZERO, "plaza_flagstone", 2.4, Color(1.03, 1.00, 0.95), LAYER_WALKABLE, true)
	var s_rail_len: float = maxf(0.25, sill_len - 0.24)
	for sgn_s: float in [-1.0, 1.0]:
		var ssx: float = sgn_s * (width_m * 0.5 + 0.13)
		_mats.add_solid_prop_box(sill_node, "SillRail_%d" % int(sgn_s), Vector3(ssx, 0.94, 0.06), Vector3(0.14, 0.12, s_rail_len), Vector3.ZERO, "wood_oak_furniture", 1.8, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)
		_mats.add_solid_prop_box(sill_node, "SillGatePost_%d" % int(sgn_s), Vector3(ssx, 0.50, -sill_full_len * 0.5 + 0.12), Vector3(0.24, 1.06, 0.24), Vector3.ZERO, "timber_beam_dark", 1.6, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)
		_mats.add_world_collider_box(sill_node, "SillGuardCol_%d" % int(sgn_s), Vector3(ssx, 0.50, 0.0), Vector3(0.22, 1.04, sill_full_len), 0.0, LAYER_GUARDRAIL, true)

	# Main structural timber-oak bridge span (overlaps cleanly under Sill_Deck & stops 0.04m back of Landing_Deck edge -> 0 gap & 0 ZF2!)
	var delta: Vector3 = deck_end - deck_start
	var horiz: Vector2 = Vector2(delta.x, delta.z)
	var run: float = maxf(0.6, horiz.length())
	var fwd: Vector3 = Vector3(horiz.x, 0.0, horiz.y).normalized()
	var right: Vector3 = Vector3(-fwd.z, 0.0, fwd.x).normalized()
	var yaw_rad: float = atan2(-fwd.x, -fwd.z)
	var yaw_deg: float = rad_to_deg(yaw_rad)
	var pitch_rad: float = atan2(delta.y, run)
	var slope_len: float = sqrt(run * run + delta.y * delta.y)

	var span_root: Node3D = Node3D.new()
	span_root.name = bname + "_Span"
	span_root.position = (deck_start + deck_end) * 0.5
	span_root.rotation = Vector3(pitch_rad, yaw_rad, 0.0)
	br.add_child(span_root)

	_mats.add_solid_prop_box(span_root, "Main_Deck", Vector3(0.0, -0.12, -0.05), Vector3(width_m, 0.24, slope_len + 0.04), Vector3.ZERO, "harbor_wood_pier", 2.8, Color(0.98, 0.94, 0.88), LAYER_WALKABLE, true)
	for sgn: float in [-1.0, 1.0]:
		var sx: float = sgn * (width_m * 0.5 + 0.13)
		_mats.add_solid_prop_box(span_root, "BridgeStringer_%d" % int(sgn), Vector3(sx, -0.18, 0.0), Vector3(0.18, 0.36, slope_len), Vector3.ZERO, "timber_beam_dark", 2.4, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(span_root, "BridgeRail_%d" % int(sgn), Vector3(sx, 0.94, 0.0), Vector3(0.16, 0.12, slope_len), Vector3.ZERO, "wood_oak_furniture", 2.0, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)
		_mats.add_world_collider_box(span_root, "BridgeGuardCol_%d" % int(sgn), Vector3(sx, 0.50, 0.0), Vector3(0.20, 1.04, slope_len), 0.0, LAYER_GUARDRAIL, true)
		var n_posts: int = maxi(3, pergola_bays + 2)
		for pi in range(n_posts):
			var pz: float = lerpf(-slope_len * 0.46, slope_len * 0.46, float(pi) / float(n_posts - 1))
			_mats.add_solid_prop_box(span_root, "BalPost_%d_%d" % [int(sgn), pi], Vector3(sx, 0.43, pz), Vector3(0.10, 0.84, 0.10), Vector3.ZERO, "timber_beam_dark", 1.5, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)

	if with_pergola:
		var n_arch: int = maxi(2, pergola_bays + 1)
		for ai in range(n_arch):
			var az: float = lerpf(-slope_len * 0.44, slope_len * 0.44, float(ai) / float(n_arch - 1))
			for sgn_a: float in [-1.0, 1.0]:
				_mats.add_solid_prop_box(span_root, "PergolaPost_Arch_%d_%d" % [ai, int(sgn_a)], Vector3(sgn_a * (width_m * 0.5 + 0.13), 1.85, az), Vector3(0.16, 1.66, 0.16), Vector3.ZERO, "timber_beam_dark", 1.8, Color.WHITE, LAYER_SOLID, true)
			_mats.add_solid_prop_box(span_root, "PergolaCrossArch_%d" % ai, Vector3(0.0, 2.86, az), Vector3(width_m + 0.64, 0.16, 0.22), Vector3.ZERO, "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID, true)
			_mats.add_solid_prop_box(span_root, "PergolaGarland_%d" % ai, Vector3(0.0, 2.70, az), Vector3(width_m - 0.10, 0.12, 0.18), Vector3.ZERO, "grass_terrace_wheat", 1.2, flower_tint, LAYER_SOLID, true)
		for sgn_r: float in [-1.0, 1.0]:
			_mats.add_solid_prop_box(span_root, "PergolaBeamAwning_%d" % int(sgn_r), Vector3(sgn_r * (width_m * 0.5 + 0.13), 2.74, 0.0), Vector3(0.20, 0.12, slope_len * 0.94), Vector3.ZERO, "wood_oak_furniture", 2.0, Color.WHITE, LAYER_SOLID, true)
		_add_hanging_windbell(span_root, bname + "_Bell", Vector3(0.0, 2.78, 0.0), run * 0.2, 0.92)
		var l_node: Node3D = Node3D.new()
		l_node.name = "BridgePergolaLantern"
		l_node.position = Vector3(0.0, 2.42, slope_len * 0.24)
		span_root.add_child(l_node)
		R27Props3D.add_3d_lantern(l_node, _mats, "Lantern3D", Vector3.ZERO, 0.34, 0.42, 1.45, true)
		var ol: OmniLight3D = OmniLight3D.new()
		ol.name = "BridgeLight"
		ol.position = Vector3(0.0, -0.05, 0.0)
		ol.light_color = Color("#FFD68A")
		ol.light_energy = 1.45
		ol.omni_range = 10.5
		ol.shadow_enabled = false
		l_node.add_child(ol)
		_lantern_lights.append({"light": ol, "base_energy": 1.45, "phase": run * 0.3})

	# Grounded Support Piers down to MID_Y - 0.10m + overhead timber knee-brace struts across Mid_Road_RingA!
	for pbi in range(pier_bases.size()):
		var pbase: Vector3 = pier_bases[pbi] as Vector3
		var t_proj: float = clampf(Vector2(pbase.x - deck_start.x, pbase.z - deck_start.z).dot(Vector2(fwd.x, fwd.z)) / run, 0.02, 0.92)
		var deck_pt: Vector3 = deck_start.lerp(deck_end, t_proj)
		var beam_top_y: float = deck_pt.y - 0.27
		var beam_bot_y: float = beam_top_y - 0.24
		var pier_top_y: float = beam_bot_y + 0.08
		var pier_bot_y: float = pbase.y - 0.10
		var pier_h: float = maxf(1.0, pier_top_y - pier_bot_y)
		for sgn_p: float in [-1.0, 1.0]:
			var pp: Vector3 = Vector3(pbase.x, (pier_top_y + pier_bot_y) * 0.5, pbase.z) + right * (sgn_p * (width_m * 0.46))
			_mats.add_solid_prop_box(br, "PierPost_%d_%d" % [pbi, int(sgn_p)], pp, Vector3(0.42, pier_h, 0.18), Vector3(0.0, yaw_deg, 0.0), "stone_foundation", 3.0, Color.WHITE, LAYER_SOLID, true)
			_mats.add_solid_prop_box(br, "PierPlinth_%d_%d" % [pbi, int(sgn_p)], Vector3(pp.x, pbase.y + 0.24, pp.z), Vector3(0.64, 0.56, 0.30), Vector3(0.0, yaw_deg, 0.0), "curb_stone", 2.2, Color.WHITE, LAYER_SOLID, true)
			# Angled overhead timber knee-brace strut supporting span toward deck_end (> 6.4m above road)
			var brace_a: Vector3 = Vector3(pbase.x, beam_bot_y - 1.50, pbase.z) + right * (sgn_p * (width_m * 0.46))
			var t_fwd: float = clampf(t_proj + 0.34, t_proj + 0.12, 0.90)
			var deck_fwd: Vector3 = deck_start.lerp(deck_end, t_fwd)
			var brace_b: Vector3 = Vector3(deck_fwd.x, deck_fwd.y - 0.42, deck_fwd.z) + right * (sgn_p * (width_m * 0.46))
			var b_delta: Vector3 = brace_b - brace_a
			var b_hrun: float = maxf(0.4, Vector2(b_delta.x, b_delta.z).length())
			var b_pitch: float = rad_to_deg(atan2(b_delta.y, b_hrun))
			_mats.add_solid_prop_box(br, "PierKneeBrace_%d_%d" % [pbi, int(sgn_p)], (brace_a + brace_b) * 0.5, Vector3(0.24, 0.24, b_delta.length()), Vector3(b_pitch, yaw_deg, 0.0), "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(br, "PierSleeper_%d" % pbi, Vector3(pbase.x, pbase.y + 0.24, pbase.z), Vector3(width_m - 1.00, 0.56, 0.28), Vector3(0.0, yaw_deg, 0.0), "curb_stone", 2.2, Color.WHITE, LAYER_SOLID, true)
		_mats.add_solid_prop_box(br, "PierCrossBeam_%d" % pbi, Vector3(pbase.x, (beam_top_y + beam_bot_y) * 0.5, pbase.z), Vector3(width_m + 0.48, 0.24, 0.22), Vector3(0.0, yaw_deg, 0.0), "timber_beam_dark", 2.2, Color.WHITE, LAYER_SOLID, true)
		_record_audit("bridge_pier_%s_%d" % [bname.to_lower(), pbi], "landmark", Vector3(pbase.x, pbase.y, pbase.z), Vector3(width_m + 0.6, pier_h, 0.7), pbase.y, br)

	var mid_pt: Vector3 = (deck_start + deck_end) * 0.5
	_record_audit("bridge_%s" % bname.to_lower(), "landmark", Vector3(mid_pt.x, mid_pt.y, mid_pt.z), Vector3(width_m, 0.3, slope_len), mid_pt.y, br)


func _build_tavern_manor_cliff_bridge(parent: Node3D) -> void:
	var br: Node3D = Node3D.new()
	br.name = "Bridge_TavernManorCliff"
	parent.add_child(br)

	var p_bal: Vector3 = Vector3(-61.8, 13.60, 26.8)
	# Stop stair cleanly outside MANOR_LOBE_R (62.90m) at r=62.94m so Upper_Deck_ManorLobe never clips treads
	var p_top: Vector3 = _polar_v3(62.94, 159.5, UPPER_Y)
	var delta: Vector3 = p_top - p_bal
	var horiz: Vector2 = Vector2(delta.x, delta.z)
	var run: float = horiz.length()
	var fwd: Vector3 = Vector3(horiz.x, 0.0, horiz.y).normalized()
	var right: Vector3 = Vector3(-fwd.z, 0.0, fwd.x).normalized()
	var yaw_deg: float = rad_to_deg(atan2(-fwd.x, -fwd.z))

	# Small grounded 2F balcony connector landing at p_bal (-0.025m below 13.60m -> 0 ZF2 against 2F balcony!)
	var land_center: Vector3 = p_bal + fwd * 0.36
	_mats.add_solid_prop_box(br, "TavernCliff_Landing_Deck", land_center + Vector3(0.0, -0.145, 0.0), Vector3(3.10, 0.24, 1.00), Vector3(0.0, yaw_deg, 0.0), "harbor_wood_pier", 2.4, Color(0.98, 0.94, 0.88), LAYER_WALKABLE, true)

	# 18-tread timber-stone Stair Flight outside MANOR_LOBE_R (62.90m) up to p_top (0 ZF2!)
	var st_bot: Vector3 = p_bal + fwd * 0.65 + Vector3(0.0, -0.025, 0.0)
	_mats.add_stair_flight(br, "TavernManorSkyStair", st_bot, p_top - Vector3(0.0, 0.02, 0.0), 2.80, 18, "harbor_wood_pier", "timber_beam_dark", 2.4, true, true)
	_add_stair_cheek_balustrades(br, "TavernManorSkyStair", st_bot + Vector3(0.0, 0.02, 0.0), p_top, 1.40)

	# Flush +0.025m Manor Rim Threshold Sill bridging 62.94 -> 62.10 onto Upper_Deck_ManorLobe (0 ZF2!)
	var rim_sill: Vector3 = _polar_v3(62.54, 159.5, UPPER_Y + 0.012)
	_mats.add_solid_prop_box(br, "ManorBridge_TopSill", rim_sill, Vector3(2.90, 0.026, 0.90), Vector3(0.0, yaw_deg, 0.0), "plaza_flagstone", 2.4, Color(1.03, 1.00, 0.95), LAYER_WALKABLE, true)

	# Grounded Support Bent centered directly under stair on Mid_Deck_ManorLobeApron (r ~ 64.9m, clear of Mid_Road_RingA!)
	var b_mid: Vector3 = (st_bot + p_top) * 0.5
	var p_in: Vector3 = st_bot.lerp(p_top, 0.48)
	var beam_top_y: float = p_in.y - 0.34
	var beam_bot_y: float = beam_top_y - 0.28
	var pier_top_y: float = beam_bot_y + 0.08
	var pier_h: float = pier_top_y - (MID_Y - 0.10)
	for sgn_p: float in [-1.0, 1.0]:
		var post_p: Vector3 = Vector3(p_in.x, (pier_top_y + MID_Y - 0.10) * 0.5, p_in.z) + right * (sgn_p * 1.42)
		_mats.add_solid_prop_box(br, "CliffPier_In_%d" % int(sgn_p), post_p, Vector3(0.46, pier_h, 0.46), Vector3(0.0, yaw_deg, 0.0), "stone_foundation", 3.0, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(br, "CliffBeam_In", Vector3(p_in.x, (beam_top_y + beam_bot_y) * 0.5, p_in.z), Vector3(3.40, 0.28, 0.52), Vector3(0.0, yaw_deg, 0.0), "timber_beam_dark", 2.2, Color.WHITE, LAYER_SOLID, true)
	_record_audit("bridge_tavern_pier_in", "landmark", Vector3(p_in.x, MID_Y, p_in.z), Vector3(3.4, pier_h, 0.6), MID_Y, br)

	_add_streetlamp(br, "TavernBridge_LampBot", _polar_v3(61.40, 157.40, UPPER_Y), yaw_deg, true, 1.35, 10.5, 0.4)
	_record_audit("bridge_tavern_manor_cliff", "landmark", Vector3(b_mid.x, b_mid.y, b_mid.z), Vector3(3.0, 0.3, run), b_mid.y, br)


func _build_waterfall_gorge_arch_bridge(parent: Node3D, p0: Vector3, p_mid: Vector3, p1: Vector3, width_m: float) -> void:
	var br: Node3D = Node3D.new()
	br.name = "Bridge_WaterfallGorgeArch"
	parent.add_child(br)

	# Start/end inside Canal2Bal gateway at +0.030m over UpperOuter_GorgeRimE/W (18.00m -> 0 ZF2!)
	var arch_p0: Vector3 = _polar_v3(53.8, 134.10, UPPER_Y + 0.030)
	var arch_p1: Vector3 = _polar_v3(53.8, 141.90, UPPER_Y + 0.030)
	var arch_pts: Array[Vector3] = []
	var segs: int = 8
	for i in range(segs + 1):
		var t: float = float(i) / float(segs)
		var xz_p: Vector3 = arch_p0.lerp(arch_p1, t)
		var arch_y: float = (UPPER_Y + 0.030) + sin(t * PI) * (p_mid.y - (UPPER_Y + 0.030))
		arch_pts.append(Vector3(xz_p.x, arch_y, xz_p.z))

	_build_curved_mitered_bridge_mesh(br, "WaterfallGorgeArch", arch_pts, width_m, "plaza_flagstone", "timber_beam_dark", true, true)

	# Grounded Stone Arch Abutments cleanly underneath Gorge Rim & Deck (16.92m..17.75m -> 0 ZF2!)
	for ap in [["AbutE", arch_p0], ["AbutW", arch_p1]]:
		var aa: Array = ap as Array
		var pt: Vector3 = aa[1] as Vector3
		_mats.add_solid_prop_box(br, str(aa[0]), Vector3(pt.x, 17.335, pt.z), Vector3(3.8, 0.83, 2.0), Vector3(0.0, 90.0 - WATERFALL_ANG, 0.0), "water_stone_moss", 3.0, Color.WHITE, LAYER_SOLID, true)
		_record_audit("bridge_wf_" + str(aa[0]).to_lower(), "landmark", Vector3(pt.x, UPPER_Y, pt.z), Vector3(3.8, 0.83, 2.0), UPPER_Y, br)

	_add_streetlamp(br, "WaterfallArchLamp_E", p0 + Vector3(0.6, 0.0, 1.9), 45.0, true, 1.40, 11.0, 0.8)
	_add_streetlamp(br, "WaterfallArchLamp_W", p1 + Vector3(-0.9, 0.0, -1.7), -135.0, true, 1.40, 11.0, 1.9)
	_record_audit("bridge_waterfall_gorge_arch", "landmark", p_mid, Vector3(width_m, 0.4, p0.distance_to(p1)), p_mid.y, br)


func _build_harbor_lagoon_bridge(parent: Node3D, pts: Array[Vector3], width_m: float) -> void:
	var br: Node3D = Node3D.new()
	br.name = "Bridge_HarborLagoon"
	parent.add_child(br)

	# Extend West/East bridge ribbons inside Octagonal Gazebo (r = 3.45m, centered [0, 1.2, 104.5] so [0, 1.25, 105] is well inside!)
	var gz_pos: Vector3 = Vector3(0.0, 1.20, 104.5)
	var gz_r: float = 3.45
	var w_dir: Vector3 = Vector3(pts[3].x - gz_pos.x, 0.0, pts[3].z - gz_pos.z).normalized()
	var e_dir: Vector3 = Vector3(pts[5].x - gz_pos.x, 0.0, pts[5].z - gz_pos.z).normalized()
	var w_end: Vector3 = gz_pos + w_dir * (gz_r - 0.35)
	w_end.y = gz_pos.y - 0.035
	var e_start: Vector3 = gz_pos + e_dir * (gz_r - 0.35)
	e_start.y = gz_pos.y - 0.035
	var west_pts: Array[Vector3] = [pts[0], pts[1], pts[2], pts[3], w_end]
	var east_pts: Array[Vector3] = [e_start, pts[5], pts[6], pts[7]]
	_build_curved_mitered_bridge_mesh(br, "HarborLagoonW", west_pts, width_m, "harbor_wood_pier", "timber_beam_dark", false)
	_build_curved_mitered_bridge_mesh(br, "HarborLagoonE", east_pts, width_m, "harbor_wood_pier", "timber_beam_dark", false)

	# Clean Stone Landing Threshold Steps & Newel Pedestals where West/East bridge ramps meet Harbor Quay (0.018m anti-ZF2 step!)
	for qspec in [
		["West", pts[0], pts[1]],
		["East", pts[7], pts[6]],
	]:
		var qa: Array = qspec as Array
		var qtag: String = str(qa[0])
		var qp0: Vector3 = qa[1] as Vector3
		var qp1: Vector3 = qa[2] as Vector3
		var qdir: Vector3 = Vector3(qp1.x - qp0.x, 0.0, qp1.z - qp0.z).normalized()
		var qright: Vector3 = Vector3(-qdir.z, 0.0, qdir.x).normalized()
		var qyaw: float = rad_to_deg(atan2(-qdir.x, -qdir.z))
		var apron_pos: Vector3 = Vector3(qp0.x, HARBOR_Y, qp0.z) - qdir * 0.78
		_mats.add_solid_prop_box(br, "LagoonQuayStep_" + qtag, apron_pos + Vector3(0.0, -0.038, 0.0), Vector3(width_m + 0.64, 0.12, 1.44), Vector3(0.0, qyaw, 0.0), "plaza_flagstone", 2.4, Color(1.02, 0.99, 0.94), LAYER_WALKABLE, true)
		for sgn_q: float in [-1.0, 1.0]:
			var npos: Vector3 = apron_pos + qright * (sgn_q * (width_m * 0.5 + 0.24)) - qdir * 0.25
			_mats.add_solid_prop_box(br, "LagoonQuayNewel_%s_%d" % [qtag, int(sgn_q)], npos + Vector3(0.0, 0.48, 0.0), Vector3(0.44, 1.08, 0.44), Vector3(0.0, qyaw, 0.0), "curb_stone", 2.0, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)

	# Central Over-Water Octagonal Harbor Gazebo Deck at [0.0, 1.2, 104.5] (0.35m thick -> bottom 0.85m, >= 0.07m clear of 0.925m bridge bottom!)
	_mats.add_solid_cylinder(br, "HarborGazebo_Deck", gz_pos + Vector3(0.0, -0.35, 0.0), gz_r, 0.35, "harbor_wood_pier", 8, 2.8, Color(1.02, 0.98, 0.92), LAYER_WALKABLE, true)
	_mats.add_solid_cylinder(br, "HarborGazebo_SubRim", gz_pos + Vector3(0.0, -0.54, 0.0), gz_r - 0.12, 0.16, "curb_stone", 8, 2.6, Color.WHITE, LAYER_SOLID, true)

	# 8 Grounded Stone Seabed Piers (-4.15m -> 0.20m below seabed -3.95m!) + Pavilion Posts at ±42/75/105/138 deg
	var post_angles_deg: Array[float] = [42.0, 75.0, 105.0, 138.0, 222.0, 255.0, 285.0, 318.0]
	for gi in range(post_angles_deg.size()):
		var deg_g: float = post_angles_deg[gi]
		var ga: float = deg_to_rad(deg_g)
		var px: float = gz_pos.x + cos(ga) * (gz_r - 0.34)
		var pz: float = gz_pos.z + sin(ga) * (gz_r - 0.34)
		var pier_h: float = (gz_pos.y - 0.48) - (SEABED_Y - 0.35)
		_mats.add_solid_cylinder(br, "GazeboSeabedPier_%d" % gi, Vector3(px, SEABED_Y - 0.35, pz), 0.28, pier_h, "water_stone_moss", 8, 3.0, Color(0.88, 0.92, 0.90), LAYER_SOLID, true)
		_mats.add_solid_prop_box(br, "GazeboPavilionPost_%d" % gi, Vector3(px, gz_pos.y + 1.55, pz), Vector3(0.18, 3.10, 0.18), Vector3.ZERO, "timber_beam_dark", 1.8, Color.WHITE, LAYER_SOLID, true)

	# Side rails strictly along the closed North & South bays (leaving East [-42..+42] & West [138..222] wide open!)
	for bay: Array in [[42.0, 75.0], [75.0, 105.0], [105.0, 138.0], [222.0, 255.0], [255.0, 285.0], [285.0, 318.0]]:
		var a0_r: float = deg_to_rad(float(bay[0]))
		var a1_r: float = deg_to_rad(float(bay[1]))
		var p_a: Vector3 = Vector3(gz_pos.x + cos(a0_r) * (gz_r - 0.34), gz_pos.y, gz_pos.z + sin(a0_r) * (gz_r - 0.34))
		var p_b: Vector3 = Vector3(gz_pos.x + cos(a1_r) * (gz_r - 0.34), gz_pos.y, gz_pos.z + sin(a1_r) * (gz_r - 0.34))
		var r_mid: Vector3 = (p_a + p_b) * 0.5
		var r_span: Vector3 = p_b - p_a
		var r_len: float = maxf(0.4, Vector2(r_span.x, r_span.z).length() - 0.22)
		var r_yaw: float = rad_to_deg(atan2(-r_span.z, r_span.x))
		_mats.add_solid_prop_box(br, "GazeboRail_%.0f" % float(bay[0]), r_mid + Vector3(0.0, 0.92, 0.0), Vector3(r_len, 0.14, 0.12), Vector3(0.0, r_yaw, 0.0), "wood_oak_furniture", 1.6, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)
		_mats.add_world_collider_box(br, "GazeboGuardCol_%.0f" % float(bay[0]), r_mid + Vector3(0.0, 0.52, 0.0), Vector3(r_len, 1.04, 0.20), r_yaw, LAYER_GUARDRAIL, true)

	R27Props3D.add_3d_conical_turret(br, _mats, "HarborGazebo_RoofCanopy", gz_pos + Vector3(0.0, 3.12, 0.0), Vector3(1.56, 0.95, 1.56), 22.5, "roof_slate_blue", Color(0.92, 0.97, 1.0))
	var gz_light: OmniLight3D = OmniLight3D.new()
	gz_light.name = "HarborGazeboWarmLight"
	gz_light.position = gz_pos + Vector3(0.0, 2.75, 0.0)
	gz_light.light_color = Color("#FFD688")
	gz_light.light_energy = 2.0
	gz_light.omni_range = 14.0
	gz_light.shadow_enabled = false
	br.add_child(gz_light)
	_lantern_lights.append({"light": gz_light, "base_energy": 2.0, "phase": 1.1})
	_add_hanging_windbell(br, "HarborGazeboBell", gz_pos + Vector3(0.0, 2.95, 0.0), 0.5, 1.10)
	_record_audit("bridge_harbor_gazebo", "landmark", gz_pos, Vector3(gz_r * 2.0, 4.8, gz_r * 2.0), gz_pos.y, br)

	# Grounded Bridge Support Piers: at wi == 3 (HarborQuay_StairS promenade), place piers OUTSIDE the 6.0m HarborStair_S->CargoPier_Center axis!
	for wi in range(1, pts.size() - 1):
		if wi == 4:
			continue # Gazebo center already has 8 seabed piers
		if wi == 3:
			# Flanking arch piers at x=-15.8 (over LagoonW water edge) and x=-6.2 (east rim of HarborQuay_StairS) -> wide 8.8m x 2.42m open passage!
			for arch_p_spec in [
				["ArchFlankW", pts[2].lerp(pts[3], 0.62), HARBOR_Y - 0.35, pts[2], pts[3]],
				["ArchFlankE", pts[3].lerp(gz_pos, 0.44), HARBOR_Y - 0.35, pts[3], gz_pos],
			]:
				var afa: Array = arch_p_spec as Array
				var af_tag: String = str(afa[0])
				var af_wp: Vector3 = afa[1] as Vector3
				var af_bot_y: float = float(afa[2])
				var af_p0: Vector3 = afa[3] as Vector3
				var af_p1: Vector3 = afa[4] as Vector3
				var af_cap_top: float = af_wp.y - 0.42
				var af_cap_bot: float = af_cap_top - 0.24
				var af_ph: float = maxf(0.4, (af_cap_bot + 0.08) - af_bot_y)
				var af_dir: Vector2 = Vector2(af_p1.x - af_p0.x, af_p1.z - af_p0.z).normalized()
				var af_nrm: Vector3 = Vector3(-af_dir.y, 0.0, af_dir.x)
				var af_yaw: float = rad_to_deg(atan2(-af_dir.x, -af_dir.y))
				for sgn_a: float in [-1.0, 1.0]:
					var ap_pos: Vector3 = Vector3(af_wp.x, af_bot_y, af_wp.z) + af_nrm * (sgn_a * (width_m * 0.34))
					_mats.add_solid_cylinder(br, "LagoonPier_%s_%d" % [af_tag, int(sgn_a)], ap_pos, 0.28, af_ph, "water_stone_moss", 8, 2.8, Color(0.90, 0.94, 0.92), LAYER_SOLID, true)
				_mats.add_solid_prop_box(br, "LagoonPierCap_" + af_tag, Vector3(af_wp.x, (af_cap_top + af_cap_bot) * 0.5, af_wp.z), Vector3(width_m - 0.14, 0.24, 0.80), Vector3(0.0, af_yaw, 0.0), "curb_stone", 2.2, Color.WHITE, LAYER_SOLID, true)
				var ground_fy: float = HARBOR_Y if af_bot_y > -1.0 else SEABED_Y
				_record_audit("bridge_lagoon_" + af_tag.to_lower(), "landmark", Vector3(af_wp.x, ground_fy, af_wp.z), Vector3(width_m, af_ph, 0.80), ground_fy, br)
			continue
		var wp: Vector3 = pts[wi]
		var bot_y: float = SEABED_Y - 0.35
		var cap_top_y: float = wp.y - 0.28
		var cap_bot_y: float = cap_top_y - 0.24
		var ph: float = maxf(0.4, (cap_bot_y + 0.08) - bot_y)
		var prev_p: Vector3 = pts[wi - 1]
		var next_p: Vector3 = pts[wi + 1]
		var tang: Vector2 = Vector2(next_p.x - prev_p.x, next_p.z - prev_p.z).normalized()
		var nrm_r: Vector3 = Vector3(-tang.y, 0.0, tang.x)
		var yaw_p: float = rad_to_deg(atan2(-tang.x, -tang.y))
		for sgn_p: float in [-1.0, 1.0]:
			var ppos: Vector3 = Vector3(wp.x, bot_y, wp.z) + nrm_r * (sgn_p * (width_m * 0.42))
			_mats.add_solid_cylinder(br, "LagoonPier_%d_%d" % [wi, int(sgn_p)], ppos, 0.30, ph, "water_stone_moss", 8, 2.8, Color(0.90, 0.94, 0.92), LAYER_SOLID, true)
		_mats.add_solid_prop_box(br, "LagoonPierCap_%d" % wi, Vector3(wp.x, (cap_top_y + cap_bot_y) * 0.5, wp.z), Vector3(width_m + 0.36, 0.24, 0.80), Vector3(0.0, yaw_p, 0.0), "curb_stone", 2.2, Color.WHITE, LAYER_SOLID, true)
		_record_audit("bridge_lagoon_pier_%d" % wi, "landmark", Vector3(wp.x, SEABED_Y, wp.z), Vector3(width_m, ph, 0.80), SEABED_Y, br)


func _build_curved_mitered_bridge_mesh(
	parent: Node3D,
	prefix: String,
	pts: Array[Vector3],
	width_m: float,
	deck_tex: String,
	trim_tex: String,
	stone_rails: bool,
	slim_arch: bool = false
) -> void:
	var n_pts: int = pts.size()
	if n_pts < 2:
		return
	var hw: float = width_m * 0.5
	var thick: float = 0.24

	# Compute smooth mitered left/right offsets at every waypoint so ZERO span-joint overlap (0 ZF2!)
	var left_pts: Array[Vector3] = []
	var right_pts: Array[Vector3] = []
	for i in range(n_pts):
		var d_prev: Vector2 = Vector2.ZERO
		var d_next: Vector2 = Vector2.ZERO
		if i > 0:
			d_prev = Vector2(pts[i].x - pts[i - 1].x, pts[i].z - pts[i - 1].z).normalized()
		if i < n_pts - 1:
			d_next = Vector2(pts[i + 1].x - pts[i].x, pts[i + 1].z - pts[i].z).normalized()
		var t_dir: Vector2 = (d_prev + d_next).normalized() if (i > 0 and i < n_pts - 1) else (d_next if i == 0 else d_prev)
		var r_dir: Vector3 = Vector3(-t_dir.y, 0.0, t_dir.x).normalized()
		left_pts.append(pts[i] - r_dir * hw)
		right_pts.append(pts[i] + r_dir * hw)

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sb_walk: StaticBody3D = StaticBody3D.new()
	sb_walk.name = prefix + "_WalkCol"
	sb_walk.collision_layer = LAYER_WALKABLE
	sb_walk.collision_mask = 0

	var u_acc: float = 0.0
	var tile_m: float = 3.0
	for i in range(n_pts - 1):
		var seg_len: float = pts[i].distance_to(pts[i + 1])
		var u0: float = u_acc / tile_m
		var u1: float = (u_acc + seg_len) / tile_m
		u_acc += seg_len
		var v_w: float = width_m / tile_m
		var v_t: float = thick / tile_m

		var lt0: Vector3 = left_pts[i]
		var rt0: Vector3 = right_pts[i]
		var lt1: Vector3 = left_pts[i + 1]
		var rt1: Vector3 = right_pts[i + 1]
		var lb0: Vector3 = lt0 - Vector3(0.0, thick, 0.0)
		var rb0: Vector3 = rt0 - Vector3(0.0, thick, 0.0)
		var lb1: Vector3 = lt1 - Vector3(0.0, thick, 0.0)
		var rb1: Vector3 = rt1 - Vector3(0.0, thick, 0.0)

		var n_top: Vector3 = (rt0 - lt0).cross(lt1 - lt0).normalized()
		if n_top.y < 0.0:
			n_top = -n_top
		_emit_quad_uv(st, lt0, lt1, rt1, rt0, n_top, Vector2(0.0, u0), Vector2(0.0, u1), Vector2(v_w, u1), Vector2(v_w, u0))
		_emit_quad_uv(st, rb0, rb1, lb1, lb0, -n_top, Vector2(v_w, u0), Vector2(v_w, u1), Vector2(0.0, u1), Vector2(0.0, u0))

		var n_l: Vector3 = (lt0 - rt0).normalized()
		var n_r: Vector3 = -n_l
		_emit_quad_uv(st, lb0, lt0, lt1, lb1, n_l, Vector2(u0, v_t), Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, v_t))
		_emit_quad_uv(st, rb1, rt1, rt0, rb0, n_r, Vector2(u1, v_t), Vector2(u1, 0.0), Vector2(u0, 0.0), Vector2(u0, v_t))

		var shp: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
		shp.points = PackedVector3Array([lt0, rt0, lt1, rt1, lb0, rb0, lb1, rb1])
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.name = "DeckSegCol_%d" % i
		cs.shape = shp
		sb_walk.add_child(cs)

	# End caps
	_emit_quad_uv(st, left_pts[0] - Vector3(0, thick, 0), right_pts[0] - Vector3(0, thick, 0), right_pts[0], left_pts[0], (pts[0] - pts[1]).normalized(), Vector2(0, 0.2), Vector2(1, 0.2), Vector2(1, 0), Vector2(0, 0))
	_emit_quad_uv(st, right_pts[n_pts - 1] - Vector3(0, thick, 0), left_pts[n_pts - 1] - Vector3(0, thick, 0), left_pts[n_pts - 1], right_pts[n_pts - 1], (pts[n_pts - 1] - pts[n_pts - 2]).normalized(), Vector2(0, 0.2), Vector2(1, 0.2), Vector2(1, 0), Vector2(0, 0))

	st.generate_tangents()
	var deck_mesh: ArrayMesh = st.commit()
	var deck_mat: ShaderMaterial = _mats.get_world_mat(deck_tex, Vector2.ONE, Color(1.02, 0.98, 0.92), false, false)
	if deck_mesh != null and deck_mesh.get_surface_count() > 0:
		deck_mesh.surface_set_material(0, deck_mat)
	var deck_mi: MeshInstance3D = MeshInstance3D.new()
	deck_mi.name = prefix + "_Deck"
	deck_mi.mesh = deck_mesh
	deck_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	deck_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(deck_mi)
	_mats._register_mesh_for_batch(deck_mi, true)
	deck_mi.add_child(sb_walk)
	_mats._register_collider_for_batch(sb_walk, true)

	# Side Guardrails & Baluster Posts: posts span [-0.06..+1.04] x 0.26x0.26, bay rails fit cleanly between posts (0 ZF2!)
	var rail_tex: String = "plaza_flagstone" if stone_rails else "wood_oak_furniture"
	var post_tex: String = "stone_foundation" if stone_rails else trim_tex
	for sgn_r: float in [-1.0, 1.0]:
		var arr_s: Array[Vector3] = left_pts if sgn_r < 0.0 else right_pts
		var post_pts: Array[Vector3] = []
		for i in range(n_pts - 1):
			var d_seg: Vector3 = pts[i + 1] - pts[i]
			var seg_len: float = d_seg.length()
			var p_a: Vector3 = arr_s[i] + (arr_s[i] - pts[i]).normalized() * 0.16
			var p_b: Vector3 = arr_s[i + 1] + (arr_s[i + 1] - pts[i + 1]).normalized() * 0.16
			var n_posts: int = maxi(2, int(round(seg_len / 2.8)) + 1)
			for pi in range(n_posts):
				if i > 0 and pi == 0:
					continue
				post_pts.append(p_a.lerp(p_b, float(pi) / float(n_posts - 1)))

		var post_w: float = 0.18 if slim_arch else 0.24
		var post_h_vis: float = 0.96 if slim_arch else 1.10
		var post_cy_off: float = 0.42 if slim_arch else 0.49
		for pk in range(post_pts.size()):
			var pp: Vector3 = post_pts[pk]
			var tang_v: Vector3 = (post_pts[mini(pk + 1, post_pts.size() - 1)] - post_pts[maxi(pk - 1, 0)])
			var p_yaw: float = rad_to_deg(atan2(-tang_v.x, -tang_v.z)) if Vector2(tang_v.x, tang_v.z).length_squared() > 1e-4 else 0.0
			var out_n: Vector3 = Vector3(cos(deg_to_rad(p_yaw)), 0.0, -sin(deg_to_rad(p_yaw))) * sgn_r
			_mats.add_solid_prop_box(parent, "%s_Post_%d_%d" % [prefix, int(sgn_r), pk], pp + Vector3(0.0, post_cy_off, 0.0), Vector3(post_w, post_h_vis, post_w), Vector3(0.0, p_yaw, 0.0), post_tex, 1.8, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)
			_mats.add_solid_prop_box(parent, "%s_PostBracket_%d_%d" % [prefix, int(sgn_r), pk], pp - out_n * 0.07 + Vector3(0.0, -0.12, 0.0), Vector3(0.22, 0.12, 0.14), Vector3(0.0, p_yaw, 0.0), post_tex, 1.4, Color.WHITE, LAYER_SOLID, true)

		var rail_y_off: float = 0.84 if slim_arch else 0.92
		var rail_thick_w: float = 0.10 if slim_arch else 0.14
		var curb_h: float = 0.07 if slim_arch else 0.22
		var curb_y_off: float = 0.035 if slim_arch else 0.09
		for bk in range(post_pts.size() - 1):
			var bp0: Vector3 = post_pts[bk]
			var bp1: Vector3 = post_pts[bk + 1]
			var bv: Vector3 = bp1 - bp0
			var blen: float = bv.length()
			var b_h: float = maxf(0.2, Vector2(bv.x, bv.z).length())
			var b_yaw: float = rad_to_deg(atan2(-bv.x, -bv.z))
			var b_pitch: float = rad_to_deg(atan2(bv.y, b_h))
			var b_mid: Vector3 = (bp0 + bp1) * 0.5
			var bay_inner: float = maxf(0.15, blen - 0.20)
			_mats.add_solid_prop_box(parent, "%s_Rail_%d_%d" % [prefix, int(sgn_r), bk], b_mid + Vector3(0.0, rail_y_off, 0.0), Vector3(rail_thick_w, 0.10 if slim_arch else 0.12, bay_inner), Vector3(b_pitch, b_yaw, 0.0), rail_tex, 2.0, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)
			_mats.add_solid_prop_box(parent, "%s_RailCurb_%d_%d" % [prefix, int(sgn_r), bk], b_mid + Vector3(0.0, curb_y_off, 0.0), Vector3(rail_thick_w, curb_h, bay_inner), Vector3(b_pitch, b_yaw, 0.0), post_tex, 2.0, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL, true)
			_mats.add_world_collider_box(parent, "%s_GuardCol_%d_%d" % [prefix, int(sgn_r), bk], b_mid + Vector3(0.0, 0.50, 0.0), Vector3(0.20, 1.04, blen), b_yaw, LAYER_GUARDRAIL, true)


# ---------------------------------------------------------------------------
# 6 Xenoblade 2 Jumpable Crate / Awning / Ledge Parkour Routes
# ---------------------------------------------------------------------------
func _build_parkour_routes() -> void:
	var g: Node3D = _make_group("XC2_ParkourRoutes")

	# Route 1: Harbor Cargo Stacks -> Dock Shed Awning -> Harbor Lighthouse Balcony (+4.20m, >= 0.4m clear of Lighthouse shaft)
	var pk1_ctr := Vector3(-54.0, 4.20, 80.30)
	_build_single_parkour_route(g, "parkour_harbor_lighthouse", "海湾灯塔货箱跳跳乐", HARBOR_Y, Vector3(-47.4, HARBOR_Y, 81.8), [
		{"pos": Vector3(-48.8, 0.70, 80.9), "size": Vector2(1.35, 1.35), "yaw": 10.0, "kind": "crate"},
		{"pos": Vector3(-50.3, 1.40, 79.4), "size": Vector2(1.35, 1.35), "yaw": 15.0, "kind": "crate"},
		{"pos": Vector3(-51.8, 2.10, 77.3), "size": Vector2(1.65, 1.55), "yaw":  0.0, "kind": "awning"},
		{"pos": Vector3(-54.4, 2.80, 77.2), "size": Vector2(1.35, 1.35), "yaw":  0.0, "kind": "crate"},
		{"pos": Vector3(-56.9, 3.50, 79.4), "size": Vector2(1.35, 1.35), "yaw":  0.0, "kind": "crate"},
		{"pos": pk1_ctr, "stand_pos": pk1_ctr + Vector3(-0.88, 0.0, 0.88), "size": Vector2(4.00, 4.00), "yaw": 0.0, "kind": "balcony"},
	])

	# Route 2: Smithy Alley Crates -> Forge Awning -> Hawk Smithy East 2F Balcony (+13.20m)
	var sm_yaw_deg: float = rad_to_deg(atan2(74.0, 25.0))
	var pk2_ctr: Vector3 = _bld_l2w(Vector3(-74.0, MID_Y, -25.0), Vector2.ZERO, 0.0, Vector3(12.8, 4.20, -5.0))
	var pk2_stand: Vector3 = _bld_l2w(Vector3(-74.0, MID_Y, -25.0), Vector2.ZERO, 0.0, Vector3(12.8 - 0.88, 4.20, -5.0 + 0.88))
	_build_single_parkour_route(g, "parkour_smithy_alley", "霍克铁匠铺檐角跳跳乐", MID_Y, _bld_l2w(Vector3(-74.0, MID_Y, -25.0), Vector2(0.0, 0.0), 0.0, Vector3(11.4, 0.0, 7.2)), [
		{"pos": _bld_l2w(Vector3(-74.0, MID_Y, -25.0), Vector2.ZERO, 0.0, Vector3(11.4, 0.70, 5.6)), "size": Vector2(1.5, 1.5), "yaw": sm_yaw_deg, "kind": "crate"},
		{"pos": _bld_l2w(Vector3(-74.0, MID_Y, -25.0), Vector2.ZERO, 0.0, Vector3(11.4, 1.40, 3.8)), "size": Vector2(1.5, 1.5), "yaw": sm_yaw_deg + 8.0, "kind": "crate"},
		{"pos": _bld_l2w(Vector3(-74.0, MID_Y, -25.0), Vector2.ZERO, 0.0, Vector3(11.6, 2.10, 1.7)), "size": Vector2(1.8, 2.0), "yaw": sm_yaw_deg, "kind": "awning"},
		{"pos": _bld_l2w(Vector3(-74.0, MID_Y, -25.0), Vector2.ZERO, 0.0, Vector3(11.4, 2.80,-0.2)), "size": Vector2(1.5, 1.5), "yaw": sm_yaw_deg - 6.0, "kind": "crate"},
		{"pos": _bld_l2w(Vector3(-74.0, MID_Y, -25.0), Vector2.ZERO, 0.0, Vector3(11.4, 3.50,-2.0)), "size": Vector2(1.5, 1.5), "yaw": sm_yaw_deg, "kind": "crate"},
		{"pos": pk2_ctr, "stand_pos": pk2_stand, "size": Vector2(4.20, 4.20), "yaw": sm_yaw_deg, "kind": "balcony"},
	])

	# Route 3: Bakery Side Crates -> Timber Canopy -> Mia Bakery East 2F Balcony (+13.40m)
	var bk_yaw_deg: float = rad_to_deg(atan2(10.0 - 12.0, 52.0 - 77.0))
	var pk3_ctr: Vector3 = _bld_l2w(Vector3(12.0, MID_Y, 77.0), Vector2(10.0, 52.0), 0.0, Vector3(11.52, 4.40, -5.1))
	var pk3_stand: Vector3 = _bld_l2w(Vector3(12.0, MID_Y, 77.0), Vector2(10.0, 52.0), 0.0, Vector3(10.92, 4.40, -5.1))
	_build_single_parkour_route(g, "parkour_bakery_crates", "米娅面包坊外墙跳跳乐", MID_Y, _bld_l2w(Vector3(12.0, MID_Y, 77.0), Vector2(10.0, 52.0), 0.0, Vector3(10.4, 0.0, 6.8)), [
		{"pos": _bld_l2w(Vector3(12.0, MID_Y, 77.0), Vector2(10.0, 52.0), 0.0, Vector3(10.4, 0.70, 5.2)), "size": Vector2(1.5, 1.5), "yaw": bk_yaw_deg, "kind": "crate"},
		{"pos": _bld_l2w(Vector3(12.0, MID_Y, 77.0), Vector2(10.0, 52.0), 0.0, Vector3(10.4, 1.40, 3.4)), "size": Vector2(1.5, 1.5), "yaw": bk_yaw_deg - 8.0, "kind": "crate"},
		{"pos": _bld_l2w(Vector3(12.0, MID_Y, 77.0), Vector2(10.0, 52.0), 0.0, Vector3(10.5, 2.10, 1.3)), "size": Vector2(1.8, 2.0), "yaw": bk_yaw_deg, "kind": "awning"},
		{"pos": _bld_l2w(Vector3(12.0, MID_Y, 77.0), Vector2(10.0, 52.0), 0.0, Vector3(10.4, 2.85,-0.5)), "size": Vector2(1.4, 1.4), "yaw": bk_yaw_deg + 6.0, "kind": "crate"},
		{"pos": _bld_l2w(Vector3(12.0, MID_Y, 77.0), Vector2(10.0, 52.0), 0.0, Vector3(10.4, 3.60,-2.1)), "size": Vector2(1.4, 1.4), "yaw": bk_yaw_deg, "kind": "crate"},
		{"pos": pk3_ctr, "stand_pos": pk3_stand, "size": Vector2(3.70, 3.70), "yaw": bk_yaw_deg, "kind": "balcony"},
	])

	# Route 4: North Gate Parapet Climb -> North Curtain Wall Parapet Bastion (+14.50m)
	var pk4_ctr := Vector3(24.2, 14.50, -84.2)
	_build_single_parkour_route(g, "parkour_north_parapet", "北门城墙垛口攀登线", MID_Y, Vector3(11.3, MID_Y, -87.4), [
		{"pos": Vector3(12.8,  9.70, -87.4), "size": Vector2(1.45, 1.45), "yaw":  0.0, "kind": "crate"},
		{"pos": Vector3(14.5, 10.45, -87.5), "size": Vector2(1.45, 1.45), "yaw": -4.0, "kind": "crate"},
		{"pos": Vector3(16.2, 11.20, -87.6), "size": Vector2(1.45, 1.45), "yaw":  4.0, "kind": "crate"},
		{"pos": Vector3(18.0, 12.00, -87.6), "size": Vector2(1.65, 1.65), "yaw":  0.0, "kind": "awning"},
		{"pos": Vector3(19.8, 12.80, -87.5), "size": Vector2(1.45, 1.45), "yaw": -4.0, "kind": "crate"},
		{"pos": Vector3(21.6, 13.65, -87.3), "size": Vector2(1.45, 1.45), "yaw":  4.0, "kind": "crate"},
		{"pos": pk4_ctr, "stand_pos": pk4_ctr + Vector3(-0.88, 0.0, 0.88), "size": Vector2(4.00, 4.00), "yaw": 0.0, "kind": "balcony"},
	])

	# Route 5: East Arena Watchtower -> East Bastion Lookout (+14.50m, all steps inside EastArenaYard r<=90.5m & OBB disjoint)
	var pk5_ctr := Vector3(85.0, 14.50, -22.2)
	_build_single_parkour_route(g, "parkour_east_arena", "东演武场瞭望台攀登线", MID_Y, Vector3(80.2, MID_Y, -30.5), [
		{"pos": Vector3(81.5,  9.70, -30.0), "size": Vector2(1.45, 1.45), "yaw":  0.0, "kind": "crate"},
		{"pos": Vector3(83.2, 10.45, -29.2), "size": Vector2(1.45, 1.45), "yaw":  0.0, "kind": "crate"},
		{"pos": Vector3(84.9, 11.20, -28.0), "size": Vector2(1.65, 1.65), "yaw":  0.0, "kind": "awning"},
		{"pos": Vector3(86.8, 12.00, -26.4), "size": Vector2(1.45, 1.45), "yaw":  0.0, "kind": "crate"},
		{"pos": Vector3(84.8, 12.85, -25.8), "size": Vector2(1.45, 1.45), "yaw":  0.0, "kind": "crate"},
		{"pos": Vector3(83.0, 13.70, -25.1), "size": Vector2(1.45, 1.45), "yaw":  0.0, "kind": "crate"},
		{"pos": pk5_ctr, "stand_pos": pk5_ctr + Vector3(-0.88, 0.0, 0.88), "size": Vector2(4.00, 4.00), "yaw": 0.0, "kind": "balcony"},
	])

	# Route 6: Crown Windmill East Stone Ledges -> Elevated Windmill Vista Deck (+27.20m, >= 9m clear of Windbell Chapel!)
	var wm_steps: Array = []
	var wm_specs: Array = [
		[-72.0, 24.64, 1.80, "ledge"],
		[-41.0, 25.28, 1.80, "ledge"],
		[-10.0, 25.92, 1.80, "ledge"],
		[ 21.0, 26.56, 1.80, "ledge"],
		[ 56.0, 27.20, 4.20, "balcony"],
	]
	for ws in wm_specs:
		var wa: Array = ws as Array
		var ang_r: float = deg_to_rad(float(wa[0]))
		var r_wm: float = 5.15 if float(wa[1]) < 27.0 else 6.50
		var sz_f: float = float(wa[2])
		var wyaw: float = -float(wa[0]) + 90.0
		var wpos: Vector3 = Vector3(WINDMILL_POS.x + cos(ang_r) * r_wm, float(wa[1]), WINDMILL_POS.z + sin(ang_r) * r_wm)
		var step_d: Dictionary = {"pos": wpos, "size": Vector2(sz_f, sz_f), "yaw": wyaw, "kind": str(wa[3])}
		if str(wa[3]) == "balcony":
			var yr_w: float = deg_to_rad(wyaw)
			var l_st := Vector3(-0.88, 0.0, 0.88)
			step_d["stand_pos"] = wpos + Vector3(l_st.x * cos(yr_w) + l_st.z * sin(yr_w), 0.0, -l_st.x * sin(yr_w) + l_st.z * cos(yr_w))
		wm_steps.append(step_d)
	_build_single_parkour_route(g, "parkour_crown_windmill", "顶冠巨风车观景高台", CROWN_Y, Vector3(20.6, CROWN_Y, -19.8), wm_steps)


func _build_single_parkour_route(
	parent: Node3D,
	rid: String,
	name_zh: String,
	ground_y: float,
	start_pos: Vector3,
	steps: Array
) -> void:
	var route_root: Node3D = Node3D.new()
	route_root.name = rid
	parent.add_child(route_root)

	var step_tops: Array[Vector3] = []
	for si in range(steps.size()):
		var sd: Dictionary = steps[si] as Dictionary
		var pos: Vector3 = sd["pos"] as Vector3
		var sz_xz: Vector2 = sd["size"] as Vector2
		var yaw_d: float = float(sd.get("yaw", 0.0))
		var kind: String = str(sd.get("kind", "crate"))
		step_tops.append(sd.get("stand_pos", pos) as Vector3)

		var top_y: float = pos.y
		var cap_h: float = 0.20 if kind == "balcony" else 0.14
		var sn_prefix: String = "%s_Step%d" % [rid, si]
		var cap_tex: String = "plaza_flagstone" if kind == "ledge" else ("harbor_wood_pier" if kind == "balcony" else ("awning_teal_gold" if kind == "awning" else "market_fruit_crates"))

		# Top walkable cap (named with "_Walk" so COL2 classifies as walkable & player steps cleanly!)
		_mats.add_solid_prop_box(
			route_root, sn_prefix + "_Walk",
			Vector3(pos.x, top_y - cap_h * 0.5, pos.z), Vector3(sz_xz.x, cap_h, sz_xz.y),
			Vector3(0.0, yaw_d, 0.0), cap_tex, 1.6, Color(1.03, 1.00, 0.94), LAYER_WALKABLE, true
		)

		if kind == "balcony":
			# Chunky solid 2-tier cargo-crate / stone masonry core + stout corner piers, stacked crates & back-outer rim curb (0 ZF2!)
			var yr: float = deg_to_rad(yaw_d)
			_mats.add_solid_prop_box(
				route_root, sn_prefix + "_Frame",
				Vector3(pos.x, top_y - cap_h - 0.10, pos.z), Vector3(sz_xz.x - 0.18, 0.22, sz_xz.y - 0.18),
				Vector3(0.0, yaw_d, 0.0), "timber_beam_dark", 1.8, Color.WHITE, LAYER_SOLID, true
			)
			var core_bot: float = ground_y - 0.12
			var core_top: float = top_y - cap_h - 0.18
			var core_h: float = maxf(0.40, core_top - core_bot)
			var h_lo: float = core_h * 0.56
			var h_hi: float = core_h - h_lo + 0.04
			var lower_tex: String = "stone_foundation" if "windmill" in rid else "market_fruit_crates"
			var upper_tex: String = "timber_beam_dark" if "windmill" in rid else "wood_oak_furniture"
			_mats.add_solid_prop_box(
				route_root, sn_prefix + "_CoreLo",
				Vector3(pos.x, core_bot + h_lo * 0.5, pos.z),
				Vector3(sz_xz.x * 0.86, h_lo, sz_xz.y * 0.86),
				Vector3(0.0, yaw_d, 0.0), lower_tex, 1.8, Color(0.95, 0.90, 0.84), LAYER_SOLID, true
			)
			_mats.add_solid_prop_box(
				route_root, sn_prefix + "_CoreHi",
				Vector3(pos.x, core_bot + h_lo - 0.04 + h_hi * 0.5, pos.z),
				Vector3(sz_xz.x * 0.78, h_hi, sz_xz.y * 0.78),
				Vector3(0.0, yaw_d, 0.0), upper_tex, 1.8, Color(0.96, 0.91, 0.85), LAYER_SOLID, true
			)
			var post_h: float = (top_y - cap_h - 0.02) - (ground_y - 0.06)
			var post_cy: float = (ground_y - 0.06) + post_h * 0.5
			var hx: float = sz_xz.x * 0.5 - 0.20
			var hz: float = sz_xz.y * 0.5 - 0.20
			for sx: float in [-hx, hx]:
				for sz: float in [-hz, hz]:
					var wx: float = pos.x + sx * cos(yr) + sz * sin(yr)
					var wz: float = pos.z - sx * sin(yr) + sz * cos(yr)
					_mats.add_solid_prop_box(
						route_root, "%s_Pier_%.0f_%.0f" % [sn_prefix, sx * 10.0, sz * 10.0],
						Vector3(wx, post_cy, wz), Vector3(0.32, post_h, 0.32),
						Vector3(0.0, yaw_d, 0.0), "timber_beam_dark", 1.8, Color.WHITE, LAYER_SOLID, true
					)
			var mid_brace_y: float = ground_y + (top_y - ground_y) * 0.52
			var cx_z_off: float = sz_xz.y * 0.5 - 0.13
			var cx_x_off: float = sz_xz.x * 0.5 - 0.13
			for side_z: float in [-cx_z_off, cx_z_off]:
				var bx: float = pos.x + side_z * sin(yr)
				var bz: float = pos.z + side_z * cos(yr)
				_mats.add_solid_prop_box(
					route_root, "%s_CrossZ_%.0f" % [sn_prefix, side_z * 10.0],
					Vector3(bx, mid_brace_y + 0.10, bz), Vector3(sz_xz.x - 0.72, 0.16, 0.16),
					Vector3(0.0, yaw_d, 0.0), "wood_oak_furniture", 1.8, Color.WHITE, LAYER_SOLID, true
				)
			for side_x: float in [-cx_x_off, cx_x_off]:
				var bx2: float = pos.x + side_x * cos(yr)
				var bz2: float = pos.z - side_x * sin(yr)
				_mats.add_solid_prop_box(
					route_root, "%s_CrossX_%.0f" % [sn_prefix, side_x * 10.0],
					Vector3(bx2, mid_brace_y - 0.10, bz2), Vector3(0.16, 0.16, sz_xz.y - 0.72),
					Vector3(0.0, yaw_d, 0.0), "wood_oak_furniture", 1.8, Color.WHITE, LAYER_SOLID, true
				)
			# Decorative 2-crate stacked cargo cluster at back-left corner local (-1.30, 0, -1.30) + 0.26m back-outer rim curb
			var cr1_lx: float = -1.30
			var cr1_lz: float = -1.30
			var cr1_wx: float = pos.x + cr1_lx * cos(yr) + cr1_lz * sin(yr)
			var cr1_wz: float = pos.z - cr1_lx * sin(yr) + cr1_lz * cos(yr)
			_mats.add_solid_prop_box(
				route_root, sn_prefix + "_CrateStackLo",
				Vector3(cr1_wx, top_y + 0.305, cr1_wz), Vector3(0.72, 0.66, 0.72),
				Vector3(0.0, yaw_d + 5.0, 0.0), "market_fruit_crates", 1.6, Color(1.02, 0.98, 0.92), LAYER_SOLID, true
			)
			var cr2_lx: float = -1.28
			var cr2_lz: float = -1.32
			var cr2_wx: float = pos.x + cr2_lx * cos(yr) + cr2_lz * sin(yr)
			var cr2_wz: float = pos.z - cr2_lx * sin(yr) + cr2_lz * cos(yr)
			_mats.add_solid_prop_box(
				route_root, sn_prefix + "_CrateStackHi",
				Vector3(cr2_wx, top_y + 0.850, cr2_wz), Vector3(0.50, 0.48, 0.50),
				Vector3(0.0, yaw_d - 16.0, 0.0), "wood_oak_furniture", 1.4, Color(0.98, 0.92, 0.84), LAYER_SOLID, true
			)
			var curb_lx: float = sz_xz.x * 0.5 - 0.13
			var curb_wx: float = pos.x + curb_lx * cos(yr)
			var curb_wz: float = pos.z - curb_lx * sin(yr)
			_mats.add_solid_prop_box(
				route_root, sn_prefix + "_RimCurb",
				Vector3(curb_wx, top_y + 0.10, curb_wz), Vector3(0.18, 0.26, sz_xz.y - 0.26),
				Vector3(0.0, yaw_d, 0.0), "timber_beam_dark", 1.8, Color.WHITE, LAYER_SOLID, true
			)
		elif kind == "awning":
			_mats.add_solid_prop_box(
				route_root, sn_prefix + "_Frame",
				Vector3(pos.x, top_y - cap_h - 0.10, pos.z), Vector3(sz_xz.x - 0.06, 0.16, sz_xz.y - 0.06),
				Vector3(0.0, yaw_d, 0.0), "timber_beam_dark", 1.8, Color.WHITE, LAYER_SOLID, true
			)
			var yr: float = deg_to_rad(yaw_d)
			var post_h: float = (top_y - cap_h - 0.18) - (ground_y - 0.06)
			var post_cy: float = (ground_y - 0.06) + post_h * 0.5
			var hx: float = sz_xz.x * 0.5 - 0.18
			var hz: float = sz_xz.y * 0.5 - 0.18
			for sx: float in [-hx, hx]:
				for sz: float in [-hz, hz]:
					var wx: float = pos.x + sx * cos(yr) + sz * sin(yr)
					var wz: float = pos.z - sx * sin(yr) + sz * cos(yr)
					_mats.add_solid_prop_box(
						route_root, "%s_Post_%.0f_%.0f" % [sn_prefix, sx * 10.0, sz * 10.0],
						Vector3(wx, post_cy, wz), Vector3(0.26, post_h, 0.26),
						Vector3(0.0, yaw_d, 0.0), "timber_beam_dark", 1.8, Color.WHITE, LAYER_SOLID, true
					)
			_mats.add_solid_prop_box(
				route_root, sn_prefix + "_BraceTie",
				Vector3(pos.x, top_y - cap_h - 0.42, pos.z), Vector3(sz_xz.x - 0.26, 0.16, sz_xz.y - 0.26),
				Vector3(0.0, yaw_d, 0.0), "wood_oak_furniture", 1.8, Color.WHITE, LAYER_SOLID, true
			)
		else:
			# Solid grounded crate / stone plinth from ground_y - 0.06 up to top_y - cap_h - 0.02 (0 ZF2!)
			var body_top: float = top_y - cap_h - 0.02
			var body_bot: float = ground_y - 0.06
			var body_h: float = maxf(0.32, body_top - body_bot)
			var body_tex: String = "stone_foundation" if kind == "ledge" else "wood_oak_furniture"
			_mats.add_solid_prop_box(
				route_root, sn_prefix + "_Body",
				Vector3(pos.x, body_bot + body_h * 0.5, pos.z),
				Vector3(sz_xz.x - 0.08, body_h, sz_xz.y - 0.08),
				Vector3(0.0, yaw_d, 0.0), body_tex, 1.8, Color(0.95, 0.90, 0.84), LAYER_SOLID, true
			)

		_record_audit("%s_s%d" % [rid, si], "prop", Vector3(pos.x, ground_y, pos.z), Vector3(sz_xz.x, top_y - ground_y, sz_xz.y), ground_y, route_root)

	var goal_pos: Vector3 = step_tops[step_tops.size() - 1]
	_parkour_routes.append({
		"id": rid,
		"name_zh": name_zh,
		"start_pos": start_pos,
		"step_tops": step_tops,
		"goal_pos": goal_pos,
	})


func _bld_l2w(center: Vector3, face_xz: Vector2, plinth_y: float, local_pos: Vector3) -> Vector3:
	var yaw: float = atan2(face_xz.x - center.x, face_xz.y - center.z)
	return Vector3(
		center.x + local_pos.x * cos(yaw) + local_pos.z * sin(yaw),
		center.y + plinth_y + local_pos.y,
		center.z - local_pos.x * sin(yaw) + local_pos.z * cos(yaw)
	)


# ---------------------------------------------------------------------------
# 15 Interactive 3D Hinged Treasure Chests (Chest_01..Chest_15)
# ---------------------------------------------------------------------------
func _build_treasure_chests() -> void:
	var g: Node3D = _make_group("XC2_TreasureChests")

	var sm_yaw_ch: float = rad_to_deg(atan2(74.0, 25.0))
	var wm_yr_ch: float = deg_to_rad(34.0)
	var wm_ctr_ch := Vector3(WINDMILL_POS.x + cos(deg_to_rad(56.0)) * 6.50, 27.20, WINDMILL_POS.z + sin(deg_to_rad(56.0)) * 6.50)
	var wm_ch_pos := wm_ctr_ch + Vector3(0.68 * cos(wm_yr_ch) - 0.68 * sin(wm_yr_ch), 0.0, -0.68 * sin(wm_yr_ch) - 0.68 * cos(wm_yr_ch))

	var specs: Array = [
		# 4 Rooftop Gardens (attached for interior cutaway hiding below 2F!)
		{"id": "Chest_01", "name_zh": "蜂蜜茶园屋顶宝箱", "space": "mia_bakery",      "floor_idx": 2, "att_bid": "mia_bakery",      "att_fl": 2, "yaw": -175.0, "gold": 180, "item_id": "honey_bread", "item_name": "蜂蜜烤面包",
			"pos": _bld_l2w(Vector3(12.0, 9.0, 77.0), Vector2(10.0, 52.0), 0.20, Vector3(4.5, 8.40, -3.5))},
		{"id": "Chest_02", "name_zh": "星露药园屋顶宝箱", "space": "alchemy_atelier", "floor_idx": 2, "att_bid": "alchemy_atelier", "att_fl": 2, "yaw": -105.0, "gold": 220, "item_id": "wind_elixir", "item_name": "晨风圣露",
			"pos": _bld_l2w(Vector3(76.0, 9.0, 20.0), Vector2(0.0, 0.0),   0.20, Vector3(-4.5, 8.80, -3.5))},
		{"id": "Chest_03", "name_zh": "总行会星台宝箱",   "space": "guild_hall",      "floor_idx": 2, "att_bid": "guild_hall",      "att_fl": 2, "yaw":  -44.0, "gold": 320, "item_id": "wind_elixir", "item_name": "晨风圣露",
			"pos": _bld_l2w(Vector3(45.0, 18.0, 16.0), Vector2(26.0, 36.0), 0.20, Vector3(5.5, 9.20, -3.5))},
		{"id": "Chest_04", "name_zh": "玫瑰空中花园宝箱", "space": "mayor_manor",     "floor_idx": 2, "att_bid": "mayor_manor",     "att_fl": 2, "yaw":   44.0, "gold": 350, "item_id": "hi_potion",   "item_name": "高级回春药",
			"pos": _bld_l2w(Vector3(-45.0, 18.0, 12.0), Vector2(-26.0, 32.0), 0.20, Vector3(-5.0, 8.80, -3.5))},
		# 3 Bridge & Lookout Spots
		{"id": "Chest_05", "name_zh": "海湾跨水亭宝箱",   "space": "exterior", "floor_idx": 0, "att_bid": "", "att_fl": -99, "yaw": 180.0, "gold": 150, "item_id": "mint_salve",  "item_name": "蜜草药膏",
			"pos": Vector3(0.0, 1.20, 106.4)},
		{"id": "Chest_06", "name_zh": "飞瀑拱桥观景宝箱", "space": "exterior", "floor_idx": 0, "att_bid": "", "att_fl": -99, "yaw": 138.0, "gold": 240, "item_id": "wind_elixir", "item_name": "晨风圣露",
			"pos": Vector3(-38.63, 18.88, 36.09)},
		{"id": "Chest_07", "name_zh": "崖壁天桥平台宝箱", "space": "exterior", "floor_idx": 0, "att_bid": "", "att_fl": -99, "yaw": 158.0, "gold": 180, "item_id": "hi_potion",   "item_name": "高级回春药",
			"pos": Vector3(-56.5, 18.00, 22.4)},
		# 4 Crate-Parkour Summits (neatly tucked in far back corner, >= 2.2m clear front standing space!)
		{"id": "Chest_08", "name_zh": "灯塔眺望台宝箱",   "space": "exterior", "floor_idx": 0, "att_bid": "", "att_fl": -99, "yaw": -45.0, "gold": 260, "item_id": "ether",       "item_name": "魔力以太",
			"pos": Vector3(-53.32, 4.20, 79.62)},
		{"id": "Chest_09", "name_zh": "北门城垛宝箱",     "space": "exterior", "floor_idx": 0, "att_bid": "", "att_fl": -99, "yaw": -45.0, "gold": 280, "item_id": "hi_potion",   "item_name": "高级回春药",
			"pos": Vector3(24.88, 14.50, -84.88)},
		{"id": "Chest_10", "name_zh": "东演武哨塔宝箱",   "space": "exterior", "floor_idx": 0, "att_bid": "", "att_fl": -99, "yaw": -45.0, "gold": 280, "item_id": "wind_elixir", "item_name": "晨风圣露",
			"pos": Vector3(85.68, 14.50, -22.88)},
		{"id": "Chest_11", "name_zh": "顶冠巨风车宝箱",   "space": "exterior", "floor_idx": 0, "att_bid": "", "att_fl": -99, "yaw": -11.0, "gold": 500, "item_id": "wind_elixir", "item_name": "晨风圣露",
			"pos": wm_ch_pos},
		# 4 Scenic Town & Balcony Nooks (Chest_12 synced to hawk_smithy floor 1 cutaway!)
		{"id": "Chest_12", "name_zh": "工坊二楼阳台宝箱", "space": "exterior", "floor_idx": 0, "att_bid": "hawk_smithy", "att_fl": 1, "yaw": sm_yaw_ch - 45.0, "gold": 200, "item_id": "mint_salve", "item_name": "蜜草药膏",
			"pos": _bld_l2w(Vector3(-74.0, MID_Y, -25.0), Vector2.ZERO, 0.0, Vector3(13.48, 4.20, -5.68))},
		{"id": "Chest_13", "name_zh": "风铃喷泉西角宝箱", "space": "exterior", "floor_idx": 0, "att_bid": "", "att_fl": -99, "yaw":  45.0, "gold": 120, "item_id": "herb",        "item_name": "治疗草药",
			"pos": Vector3(-10.2, 18.00, 53.2)},
		{"id": "Chest_14", "name_zh": "水车东栈桥尽头宝箱","space": "exterior","floor_idx": 0, "att_bid": "", "att_fl": -99, "yaw": -105.0,"gold": 160, "item_id": "honey_bread", "item_name": "蜂蜜烤面包",
			"pos": Vector3(31.84, 0.06, 118.81)},
		{"id": "Chest_15", "name_zh": "圣堂北花园宝箱",   "space": "exterior", "floor_idx": 0, "att_bid": "", "att_fl": -99, "yaw":   0.0, "gold": 300, "item_id": "ether",       "item_name": "魔力以太",
			"pos": Vector3(-11.4, 24.00, -22.8)},
	]

	var gold_pile_mat: ShaderMaterial = _mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.38, 1.12, 0.34), false, false, 1.45, Color(1.0, 0.84, 0.22))
	var ruby_gem_mat: ShaderMaterial = _mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.30, 0.22, 0.30), false, false, 1.65, Color(1.0, 0.20, 0.32))
	var sparkle_mat: ShaderMaterial = _mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.45, 1.28, 0.55), false, false, 1.90, Color(1.0, 0.92, 0.45))

	for si in range(specs.size()):
		var sp: Dictionary = specs[si] as Dictionary
		var cid: String = str(sp["id"])
		var cname: String = str(sp["name_zh"])
		var cpos: Vector3 = sp["pos"] as Vector3
		var cyaw: float = float(sp["yaw"])

		var root: Node3D = Node3D.new()
		root.name = cid
		root.position = cpos
		root.rotation_degrees.y = cyaw
		g.add_child(root)
		_mats.mark_no_batch(root)

		# Solid wooden chest base + brass banding + front lock plate (>= 0.03m clear on all parallel faces -> 0 ZF2!)
		_mats.add_solid_prop_box(root, "ChestBase", Vector3(0.0, 0.17, 0.0), Vector3(0.96, 0.34, 0.62), Vector3.ZERO, "wood_oak_furniture", 1.2, Color(0.84, 0.62, 0.40), LAYER_SOLID, false)
		for bx: float in [-0.36, 0.36]:
			_mats.add_solid_prop_box(root, "BrassBand_%.2f" % bx, Vector3(bx, 0.20, 0.0), Vector3(0.08, 0.34, 0.66), Vector3.ZERO, "plaster_warm_ochre", 0.6, Color(1.28, 1.04, 0.42), LAYER_SOLID, false)
		_mats.add_solid_prop_box(root, "BrassLock", Vector3(0.0, 0.28, 0.33), Vector3(0.16, 0.16, 0.05), Vector3.ZERO, "plaster_warm_ochre", 0.5, Color(1.32, 1.08, 0.46), LAYER_SOLID, false)

		# Hinged LidPivot (swings open 0 -> -105 deg on open_treasure_chest!)
		var lid_piv: Node3D = Node3D.new()
		lid_piv.name = "LidPivot"
		lid_piv.position = Vector3(0.0, 0.37, -0.31)
		root.add_child(lid_piv)

		var lid_mi: MeshInstance3D = MeshInstance3D.new()
		lid_mi.name = "ChestLid"
		lid_mi.mesh = _mats.make_box_mesh(Vector3(0.98, 0.22, 0.64), "wood_oak_furniture", 1.2, Color(0.90, 0.68, 0.44))
		lid_mi.position = Vector3(0.0, 0.11, 0.31)
		lid_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		lid_piv.add_child(lid_mi)

		for lbx: float in [-0.36, 0.36]:
			var band_mi: MeshInstance3D = MeshInstance3D.new()
			band_mi.name = "LidBrass_%.2f" % lbx
			band_mi.mesh = _mats.make_box_mesh(Vector3(0.08, 0.22, 0.68), "plaster_warm_ochre", 0.6, Color(1.28, 1.04, 0.42))
			band_mi.position = Vector3(lbx, 0.14, 0.31)
			lid_piv.add_child(band_mi)

		# Glowing Gold Coins & Rubies Interior (hidden when closed, revealed inside open lid!)
		var gold_int: Node3D = Node3D.new()
		gold_int.name = "GoldInterior"
		gold_int.visible = false
		root.add_child(gold_int)
		for gp_spec in [
			["GoldCoinBed",    Vector3( 0.00, 0.452, 0.00), Vector3(0.74, 0.06, 0.38), Vector3.ZERO, false],
			["GoldCoinMoundL", Vector3(-0.16, 0.515, 0.02), Vector3(0.34, 0.06, 0.24), Vector3(6.0, 12.0, 8.0), false],
			["GoldCoinMoundR", Vector3( 0.17, 0.512,-0.02), Vector3(0.30, 0.055, 0.22), Vector3(-5.0, -14.0, -7.0), false],
			["RubyLeft",       Vector3(-0.18, 0.560, 0.06), Vector3(0.11, 0.11, 0.11), Vector3(24.0, 30.0, 18.0), true],
			["RubyRight",      Vector3( 0.18, 0.550,-0.04), Vector3(0.10, 0.10, 0.10), Vector3(-22.0, 42.0, -16.0), true],
		]:
			var gpa: Array = gp_spec as Array
			var g_mi: MeshInstance3D = MeshInstance3D.new()
			g_mi.name = str(gpa[0])
			g_mi.mesh = _mats._build_uv_box_mesh(gpa[2] as Vector3, 0.5, 0.5, ruby_gem_mat if bool(gpa[4]) else gold_pile_mat)
			g_mi.position = gpa[1] as Vector3
			g_mi.rotation_degrees = gpa[3] as Vector3
			g_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			gold_int.add_child(g_mi)

		# Glowing Golden Jewel revealed inside when opened
		var gem_mi: MeshInstance3D = MeshInstance3D.new()
		gem_mi.name = "TreasureGem"
		gem_mi.mesh = _mats._build_uv_box_mesh(Vector3(0.20, 0.20, 0.20), 0.5, 0.5, _mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.38, 1.18, 0.48), false, false, 1.85, Color(1.0, 0.88, 0.36)))
		gem_mi.position = Vector3(0.0, 0.62, 0.0)
		gem_mi.rotation_degrees = Vector3(15.0, 45.0, 15.0)
		gem_mi.visible = false
		gem_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(gem_mi)

		# 4 Floating Animated Golden Sparkle Particles rising from opened chest
		var sparkles: Array[MeshInstance3D] = []
		for spi in range(4):
			var sp_mi: MeshInstance3D = MeshInstance3D.new()
			sp_mi.name = "Sparkle_%d" % spi
			sp_mi.mesh = _mats._build_uv_box_mesh(Vector3(0.075, 0.075, 0.075), 0.5, 0.5, sparkle_mat)
			sp_mi.rotation_degrees = Vector3(45.0, 45.0, 0.0)
			sp_mi.position = Vector3(0.0, 0.60, 0.0)
			sp_mi.visible = false
			sp_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(sp_mi)
			sparkles.append(sp_mi)

		# Warm golden sparkle OmniLight
		var gl: OmniLight3D = OmniLight3D.new()
		gl.name = "ChestGlowLight"
		gl.position = Vector3(0.0, 0.72, 0.10)
		gl.light_color = Color("#FFE078")
		gl.light_energy = 0.72
		gl.omni_range = 3.8
		gl.shadow_enabled = false
		root.add_child(gl)

		# Smooth CylinderShape3D solid collider (0 snagging, 100% COL2 coverage!)
		var col_b: StaticBody3D = StaticBody3D.new()
		col_b.name = cid + "_Col"
		col_b.collision_layer = LAYER_SOLID
		col_b.collision_mask = 0
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.name = "CylCol"
		var cy: CylinderShape3D = CylinderShape3D.new()
		cy.radius = 0.62
		cy.height = 0.64
		cs.shape = cy
		cs.position = Vector3(0.0, 0.32, 0.0)
		col_b.add_child(cs)
		root.add_child(col_b)

		var entry: Dictionary = {
			"id": cid,
			"name_zh": cname,
			"pos": cpos,
			"space": str(sp["space"]),
			"floor_idx": int(sp["floor_idx"]),
			"attached_building_id": str(sp.get("att_bid", "")),
			"attached_floor_idx": int(sp.get("att_fl", -99)),
			"root_node": root,
			"reward_gold": int(sp["gold"]),
			"reward_item_id": str(sp["item_id"]),
			"reward_item_name": str(sp["item_name"]),
			"opened": false,
			"lid_pivot": lid_piv,
			"glow_light": gl,
		}
		_treasure_chests.append(entry)
		_chest_by_id[cid] = entry
		_chest_anim_entries.append({
			"id": cid,
			"lid_pivot": lid_piv,
			"light": gl,
			"gem": gem_mi,
			"gold_interior": gold_int,
			"sparkles": sparkles,
			"cur_deg": 0.0,
			"target_deg": 0.0,
			"opened": false,
			"phase": float(si) * 0.7,
		})
		_record_audit("treasure_" + cid.to_lower(), "prop", cpos, Vector3(1.0, 0.62, 0.66), cpos.y, root)


# ---------------------------------------------------------------------------
# NPC Adjustment: Seat Harbor Sailor Cleanly on HarborStair_S Quay Peninsula
# ---------------------------------------------------------------------------
func _register_npcs_and_interactions() -> void:
	super._register_npcs_and_interactions()
	for nd in _npc_anchors:
		if str(nd.get("id", "")) == "harbor_sailor":
			nd["pos"] = Vector3(-4.8, HARBOR_Y, 100.6)
			nd["yaw_deg"] = -15.0
