extends R32TieredTerrainBuilder
class_name R33TieredTerrainBuilder

## Round 33 Craft Relief Terrain Extension.
## Inherits all R30/R31/R32 concentric 4-tier terrain, waterways, XC2 bridges,
## parkour routes, and 15 treasure chests, and adds:
##   1. True 3D Grass & Wildflower MultiMesh System (`R33_GrassBlades3D_MMI` and
##      `R33_Wildflowers3D_MMI`) scattered strictly across outdoor grass terraces
##      (+24m, +18m, +9m) with exact building/road/stair/gorge/pier exclusions
##      and border-overhang density along stone curbs (0 rooftop interior overlap).
##   2. Staggered 3D Chamfered Grass-to-Road & Grass-to-Flagstone Curbstones
##      (`h = 0.075m`, non-tripping, batched into static mega-batch, 0 ZF2/COL2).
##   3. 3D Retaining Wall & Cliff Masonry Relief (stepped stone pilasters with
##      LAYER_SOLID colliders, staggered protruding ashlar stone blocks, thick
##      overhanging coping stone ledges, and draping moss/ivy clusters).
##   4. Proper 3D Stone Sluice Arch Mouth at +138 deg (7-8 o'clock) where the
##      cascading waterfall canal meets the outer harbor cliff wall.

var _r33_built: bool = false
var _r33_grass_tuft_count: int = 0
var _r33_flower_tuft_count: int = 0
var _r33_curb_block_count: int = 0
var _r33_wall_pilaster_count: int = 0
var _r33_protruding_block_count: int = 0
var _r33_coping_count: int = 0
var _r33_vine_count: int = 0
var _r33_sluice_arch_built: bool = false

var _r33_curb_mesh_cache: Dictionary = {}
var _r33_pilaster_zones: Array[Vector2] = []
var _r33_ext_stair_boxes: Array[Dictionary] = []


func setup(world_root: Node3D, mats: R30Materials, contract: Dictionary) -> void:
	super.setup(world_root, mats, contract)
	if _root != null:
		_root.name = "R33TieredTerrain"


func build(world_root: Node3D, mats: R30Materials, contract: Dictionary) -> void:
	_r33_built = false
	super.build(world_root, mats, contract)
	if _root != null:
		_root.name = "R33TieredTerrain"
	_collect_r33_building_ext_exclusions()
	_build_r33_retaining_wall_relief()
	_build_r33_canal_sluice_arch()
	_build_r33_road_curbs()
	_build_r33_3d_grass_meadows()
	_r33_built = true


func _clear_state() -> void:
	super._clear_state()
	_r33_built = false
	_r33_grass_tuft_count = 0
	_r33_flower_tuft_count = 0
	_r33_curb_block_count = 0
	_r33_wall_pilaster_count = 0
	_r33_protruding_block_count = 0
	_r33_coping_count = 0
	_r33_vine_count = 0
	_r33_sluice_arch_built = false
	_r33_curb_mesh_cache.clear()
	_r33_pilaster_zones.clear()
	_r33_ext_stair_boxes.clear()


func get_r33_relief_stats() -> Dictionary:
	return {
		"built": _r33_built,
		"grass_tuft_count": _r33_grass_tuft_count,
		"flower_tuft_count": _r33_flower_tuft_count,
		"curb_block_count": _r33_curb_block_count,
		"wall_pilaster_count": _r33_wall_pilaster_count,
		"protruding_block_count": _r33_protruding_block_count,
		"coping_count": _r33_coping_count,
		"vine_count": _r33_vine_count,
		"sluice_arch_built": _r33_sluice_arch_built,
	}


# ---------------------------------------------------------------------------
# Building Exterior Stair, Porch & Exclusion Helpers
# ---------------------------------------------------------------------------
func _collect_r33_building_ext_exclusions() -> void:
	_r33_ext_stair_boxes.clear()
	var bldgs_v: Variant = _contract.get("buildings", [])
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
		_r33_ext_stair_boxes.append({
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
	for eb: Dictionary in _r33_ext_stair_boxes:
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
	for bb: Dictionary in _building_boxes:
		var dx2: float = pos_xz.x - float(bb["cx"])
		var dz2: float = pos_xz.y - float(bb["cz"])
		var yr2: float = float(bb["yaw_rad"])
		var lx2: float = dx2 * cos(yr2) - dz2 * sin(yr2)
		var lz2: float = dx2 * sin(yr2) + dz2 * cos(yr2)
		if absf(lx2) < float(bb["hw"]) + pad_m and absf(lz2) < float(bb["hd"]) + pad_m:
			return true
	return false


func _is_point_near_stair_zone(pos_xz: Vector2, extra_margin_m: float = 1.50) -> bool:
	for sz: Dictionary in _stair_zones:
		var s0: Vector3 = sz["p0"] as Vector3
		var s1: Vector3 = sz["p1"] as Vector3
		var a: Vector2 = Vector2(s0.x, s0.z)
		var b: Vector2 = Vector2(s1.x, s1.z)
		var d: Vector2 = b - a
		if d.length_squared() > 0.01:
			var dn: Vector2 = d.normalized()
			a -= dn * 1.4
			b += dn * 1.4
		if _dist_to_segment_xz(pos_xz, a, b) < float(sz["half_w"]) + extra_margin_m:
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


func _is_point_excluded_for_grass(pos: Vector3) -> bool:
	var p2: Vector2 = Vector2(pos.x, pos.z)
	if _is_point_in_building_pad_or_stair(p2, 1.45):
		return true
	if _is_point_near_stair_zone(p2, 1.55):
		return true
	if _is_point_in_waterfall_corridor(p2, 6.8):
		return true

	# Landmarks, plazas, bastion watchtowers & sea forts
	if p2.distance_to(Vector2(FOUNTAIN_POS.x, FOUNTAIN_POS.z)) < 11.4:
		return true
	if p2.distance_to(Vector2(ARENA_POS.x, ARENA_POS.z)) < 12.2:
		return true
	if p2.distance_to(Vector2(ARENA_POS.x + 0.5, ARENA_POS.z - 10.8)) < 3.4:
		return true
	if p2.distance_to(Vector2(ARENA_POS.x + 5.2, ARENA_POS.z - 15.2)) < 3.4:
		return true
	if p2.distance_to(Vector2(NORTH_GATE_POS.x, NORTH_GATE_POS.z)) < 11.4:
		return true
	if p2.distance_to(Vector2(WINDMILL_POS.x, WINDMILL_POS.z)) < 8.4:
		return true

	for wang: float in [175.0, 215.0, 242.0, 298.0, 325.0, 357.0]:
		if p2.distance_to(_polar_xz(91.2, wang)) < 4.35:
			return true
	for sfang: float in [32.0, 148.0]:
		if p2.distance_to(_polar_xz(92.4, sfang)) < 4.55:
			return true

	# Skybridge piers on +9m mid ring
	for pier_pt: Vector2 in [
		_polar_xz(64.20, 81.65),
		_polar_xz(65.56, 14.80),
		_polar_xz(62.94, 159.5),
	]:
		if p2.distance_to(pier_pt) < 3.1:
			return true

	# Retaining wall pilasters
	for pp: Vector2 in _r33_pilaster_zones:
		if p2.distance_to(pp) < 0.92:
			return true

	# Parkour routes, chests, lamps, trees, shrubs
	for pk: Dictionary in _parkour_routes:
		var steps_v: Variant = pk.get("step_tops", [])
		if steps_v is Array:
			for sp_v: Variant in (steps_v as Array):
				if sp_v is Vector3:
					var sp3: Vector3 = sp_v as Vector3
					if absf(sp3.y - pos.y) < 5.0 and p2.distance_to(Vector2(sp3.x, sp3.z)) < 2.1:
						return true

	for cd: Dictionary in _treasure_chests:
		var cp: Vector3 = cd.get("pos", Vector3.ZERO) as Vector3
		if absf(cp.y - pos.y) < 1.5 and p2.distance_to(Vector2(cp.x, cp.z)) < 1.15:
			return true

	for lp: Vector3 in _lamp_positions:
		if absf(lp.y - pos.y) < 1.2 and p2.distance_to(Vector2(lp.x, lp.z)) < 0.90:
			return true

	for tp: Vector3 in _placed_tree_positions:
		if absf(tp.y - pos.y) < 1.2 and p2.distance_to(Vector2(tp.x, tp.z)) < 0.72:
			return true

	for sp: Vector3 in [
		Vector3(-13.5, CROWN_Y, -14.5), Vector3(13.5, CROWN_Y, -4.0),
		Vector3(-16.0, UPPER_Y, -34.0), Vector3(16.0, UPPER_Y, -34.0),
		Vector3( 22.0, UPPER_Y,  44.0), Vector3(-22.0, UPPER_Y, 44.0),
		Vector3(-32.0, MID_Y, -70.0), Vector3(32.0, MID_Y, -70.0),
		Vector3( 50.0, MID_Y,  62.0), Vector3(-26.0, MID_Y, 74.0),
	]:
		if absf(sp.y - pos.y) < 1.2 and p2.distance_to(Vector2(sp.x, sp.z)) < 1.15:
			return true

	for rp: Vector3 in _reserved_points:
		if absf(rp.y - pos.y) < 1.2 and p2.distance_to(Vector2(rp.x, rp.z)) < 1.25:
			return true

	# Cobble road radial bands
	var r: float = p2.length()
	var ang: float = fposmod(rad_to_deg(atan2(pos.z, pos.x)), 360.0)
	if absf(pos.y - UPPER_Y) < 0.4:
		if r >= 40.82 and r <= 49.14:
			return true
	elif absf(pos.y - MID_Y) < 0.4:
		if r >= 65.58 and r <= 69.06:
			return true
		if ang >= 263.5 and ang <= 276.5:
			return true
	elif absf(pos.y - CROWN_Y) < 0.4:
		if r < 14.08 or r > 27.90:
			return true

	return false


# ---------------------------------------------------------------------------
# 1. True 3D Grass & Wildflower MultiMesh System
# ---------------------------------------------------------------------------
func _build_r33_3d_grass_meadows() -> void:
	if _root == null:
		return
	var g: Node3D = _make_group("R33_GrassMeadows")

	var tr_cfg: Dictionary = _contract.get("terrain_relief", {}) as Dictionary
	var target_grass: int = clampi(int(tr_cfg.get("target_grass_tufts", 9600)), 8500, 11000)
	var target_flowers: int = clampi(int(tr_cfg.get("target_flower_tufts", 1200)), 1000, 1400)

	# Strictly outdoor grass sectors (+24m Crown, +18m Upper Inner/Outer, +9m Mid Inner/Outer).
	# Rooftop gardens are intentionally excluded so 0 grass floats over 1F cutaway interiors.
	var sectors: Array[Dictionary] = [
		# Tier 3 Crown (+24m)
		{"name": "Crown_WindmillE", "y": CROWN_Y, "r0": 14.12, "r1": 27.86, "a0": -41.80, "a1":  21.80, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		{"name": "Crown_West",      "y": CROWN_Y, "r0": 14.12, "r1": 27.86, "a0": 145.20, "a1": 207.80, "br_in": true,  "br_out": false, "ba0": false, "ba1": true},
		# Tier 2 Upper Inner (+18m)
		{"name": "UpperIn_SE",      "y": UPPER_Y, "r0": 29.82, "r1": 40.84, "a0":  35.70, "a1":  75.80, "br_in": false, "br_out": true,  "ba0": true,  "ba1": true},
		{"name": "UpperIn_SW",      "y": UPPER_Y, "r0": 29.82, "r1": 40.84, "a0": 104.20, "a1": 132.20, "br_in": false, "br_out": true,  "ba0": true,  "ba1": false},
		{"name": "UpperIn_W1",      "y": UPPER_Y, "r0": 29.82, "r1": 40.84, "a0": 143.70, "a1": 150.30, "br_in": false, "br_out": true,  "ba0": false, "ba1": true},
		{"name": "UpperIn_NW",      "y": UPPER_Y, "r0": 29.82, "r1": 40.84, "a0": 183.20, "a1": 224.80, "br_in": false, "br_out": true,  "ba0": true,  "ba1": true},
		{"name": "UpperIn_N",       "y": UPPER_Y, "r0": 29.82, "r1": 40.84, "a0": 239.20, "a1": 304.80, "br_in": false, "br_out": true,  "ba0": true,  "ba1": true},
		{"name": "UpperIn_NE",      "y": UPPER_Y, "r0": 29.82, "r1": 40.84, "a0": 319.20, "a1": 360.30, "br_in": false, "br_out": true,  "ba0": true,  "ba1": true},
		# Tier 2 Upper Outer (+18m)
		{"name": "UpperOut_ESE",    "y": UPPER_Y, "r0": 49.12, "r1": 58.65, "a0":  35.70, "a1":  51.30, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		{"name": "UpperOut_SSE",    "y": UPPER_Y, "r0": 49.12, "r1": 58.65, "a0":  60.70, "a1":  75.80, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		{"name": "UpperOut_SSW",    "y": UPPER_Y, "r0": 49.12, "r1": 58.65, "a0": 104.20, "a1": 109.30, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		{"name": "UpperOut_SW2",    "y": UPPER_Y, "r0": 49.12, "r1": 58.65, "a0": 118.70, "a1": 132.20, "br_in": true,  "br_out": false, "ba0": true,  "ba1": false},
		{"name": "UpperOut_WSW",    "y": UPPER_Y, "r0": 49.12, "r1": 58.65, "a0": 143.70, "a1": 150.30, "br_in": true,  "br_out": false, "ba0": false, "ba1": true},
		{"name": "UpperOut_WNW",    "y": UPPER_Y, "r0": 49.12, "r1": 58.65, "a0": 183.20, "a1": 223.80, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		{"name": "UpperOut_N",      "y": UPPER_Y, "r0": 49.12, "r1": 58.65, "a0": 232.20, "a1": 307.80, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		{"name": "UpperOut_ENE",    "y": UPPER_Y, "r0": 49.12, "r1": 58.65, "a0": 316.20, "a1": 360.30, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		# Tier 1 Mid Inner (+9m)
		{"name": "MidIn_E0",        "y": MID_Y,   "r0": 60.68, "r1": 65.48, "a0":  -2.90, "a1":   5.70, "br_in": false, "br_out": true,  "ba0": true,  "ba1": true},
		{"name": "MidIn_SE1",       "y": MID_Y,   "r0": 60.68, "r1": 65.48, "a0":  27.30, "a1":  51.35, "br_in": false, "br_out": true,  "ba0": true,  "ba1": true},
		{"name": "MidIn_S",         "y": MID_Y,   "r0": 60.68, "r1": 65.48, "a0":  60.65, "a1": 109.35, "br_in": false, "br_out": true,  "ba0": true,  "ba1": true},
		{"name": "MidIn_SW2",       "y": MID_Y,   "r0": 60.68, "r1": 65.48, "a0": 118.65, "a1": 132.85, "br_in": false, "br_out": true,  "ba0": true,  "ba1": false},
		{"name": "MidIn_WSW",       "y": MID_Y,   "r0": 60.68, "r1": 65.48, "a0": 143.10, "a1": 155.70, "br_in": false, "br_out": true,  "ba0": false, "ba1": true},
		{"name": "MidIn_ManorApr",  "y": MID_Y,   "r0": 64.35, "r1": 65.48, "a0": 161.60, "a1": 177.80, "br_in": false, "br_out": true,  "ba0": false, "ba1": false},
		{"name": "MidIn_WNW",       "y": MID_Y,   "r0": 60.68, "r1": 65.48, "a0": 178.30, "a1": 223.85, "br_in": false, "br_out": true,  "ba0": true,  "ba1": true},
		{"name": "MidIn_N",         "y": MID_Y,   "r0": 60.68, "r1": 65.48, "a0": 232.15, "a1": 307.85, "br_in": false, "br_out": true,  "ba0": true,  "ba1": true},
		{"name": "MidIn_NE",        "y": MID_Y,   "r0": 60.68, "r1": 65.48, "a0": 316.15, "a1": 356.85, "br_in": false, "br_out": true,  "ba0": true,  "ba1": true},
		# Tier 1 Mid Outer (+9m)
		{"name": "MidOut_SE",       "y": MID_Y,   "r0": 69.06, "r1": 90.80, "a0":  23.15, "a1":  40.35, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		{"name": "MidOut_SSE1",     "y": MID_Y,   "r0": 69.06, "r1": 90.80, "a0":  47.65, "a1":  51.85, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		{"name": "MidOut_SSE2",     "y": MID_Y,   "r0": 69.06, "r1": 90.80, "a0":  60.15, "a1":  72.85, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		{"name": "MidOut_SSW1",     "y": MID_Y,   "r0": 69.06, "r1": 90.80, "a0":  99.95, "a1": 109.85, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		{"name": "MidOut_SSW2",     "y": MID_Y,   "r0": 69.06, "r1": 90.80, "a0": 118.15, "a1": 132.85, "br_in": true,  "br_out": false, "ba0": true,  "ba1": false},
		{"name": "MidOut_WestPark", "y": MID_Y,   "r0": 69.06, "r1": 89.90, "a0": 165.15, "a1": 190.85, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		{"name": "MidOut_WNW1",     "y": MID_Y,   "r0": 69.06, "r1": 89.90, "a0": 207.15, "a1": 223.85, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		{"name": "MidOut_NWGrove",  "y": MID_Y,   "r0": 69.06, "r1": 89.90, "a0": 232.15, "a1": 263.85, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		{"name": "MidOut_NEPark",   "y": MID_Y,   "r0": 69.06, "r1": 89.90, "a0": 276.15, "a1": 307.85, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		{"name": "MidOut_Bazaar",   "y": MID_Y,   "r0": 69.06, "r1": 89.90, "a0": 316.15, "a1": 330.85, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
		{"name": "MidOut_EastPark", "y": MID_Y,   "r0": 69.06, "r1": 89.90, "a0": 349.15, "a1": 366.85, "br_in": true,  "br_out": false, "ba0": true,  "ba1": true},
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
	if _root.is_inside_tree() and _root.get_world_3d() != null:
		space = _root.get_world_3d().direct_space_state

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
			var p2: Vector2 = _polar_xz(rr, aa)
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
			var ctr2: Vector2 = _polar_xz(rr_c, aa_c)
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
		var p2: Vector2 = _polar_xz(rr, aa)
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
		var p2: Vector2 = _polar_xz(rr, aa)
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

	_r33_grass_tuft_count = grass_xfs.size()
	_r33_flower_tuft_count = flower_xfs.size()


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

	var p2: Vector2 = _polar_xz(rr, aa)
	return {"pos": Vector3(p2.x, sy, p2.y), "out_yaw": out_yaw}


func _is_grass_spot_valid(pos: Vector3, space: PhysicsDirectSpaceState3D) -> bool:
	if _is_point_excluded_for_grass(pos):
		return false
	if space != null:
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			Vector3(pos.x, pos.y + 1.85, pos.z),
			Vector3(pos.x, pos.y - 0.65, pos.z)
		)
		q.collision_mask = LAYER_WALKABLE | LAYER_SOLID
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
	if _mats != null and _mats.has_method("get_grass_blades_3d_mat"):
		var m: Variant = _mats.call("get_grass_blades_3d_mat", is_flower)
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
		if _mats != null:
			_mats.mark_no_batch(mmi)
		chunk_idx += 1


# ---------------------------------------------------------------------------
# 2. 3D Irregular Grass-to-Road & Grass-to-Flagstone Stone Curbs
# ---------------------------------------------------------------------------
func _build_r33_road_curbs() -> void:
	if _root == null or _mats == null:
		return
	var g: Node3D = _make_group("R33_RoadCurbs")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 330901

	# Circular ring curb arcs [radius, y_deck, ang0, ang1]
	var arc_specs: Array[Array] = [
		# +18m Upper Cobble Ring Inner (r = 40.98) — skips CrownStair_E (337.5..346.5) & CrownStair_W (193.5..202.5)
		[40.98, UPPER_Y,  36.2,  75.3],
		[40.98, UPPER_Y, 104.7, 131.8],
		[40.98, UPPER_Y, 144.2, 149.8],
		[40.98, UPPER_Y, 183.7, 193.2],
		[40.98, UPPER_Y, 202.8, 224.2],
		[40.98, UPPER_Y, 239.6, 304.4],
		[40.98, UPPER_Y, 319.6, 337.2],
		[40.98, UPPER_Y, 346.8, 359.8],
		# +18m Upper Cobble Ring Outer (r = 48.98)
		[48.98, UPPER_Y,  36.2,  50.8],
		[48.98, UPPER_Y,  61.2,  75.3],
		[48.98, UPPER_Y, 104.7, 108.8],
		[48.98, UPPER_Y, 119.2, 131.8],
		[48.98, UPPER_Y, 144.2, 149.8],
		[48.98, UPPER_Y, 183.7, 223.3],
		[48.98, UPPER_Y, 232.7, 307.3],
		[48.98, UPPER_Y, 316.7, 359.8],
		# +9m Mid Cobble Ring Inner (r = 65.72) — skips Bakery bridge pier (78.5..84.8)
		[65.72, MID_Y,  -2.4,   5.2],
		[65.72, MID_Y,  27.8,  50.8],
		[65.72, MID_Y,  61.2,  78.2],
		[65.72, MID_Y,  85.0, 108.8],
		[65.72, MID_Y, 119.2, 132.3],
		[65.72, MID_Y, 143.6, 155.2],
		[65.72, MID_Y, 178.8, 223.3],
		[65.72, MID_Y, 232.7, 307.3],
		[65.72, MID_Y, 316.7, 356.3],
		# +9m Mid Cobble Ring Outer (r = 68.92)
		[68.92, MID_Y,  23.8,  39.8],
		[68.92, MID_Y,  48.2,  51.4],
		[68.92, MID_Y,  60.6,  72.3],
		[68.92, MID_Y, 100.5, 109.3],
		[68.92, MID_Y, 118.7, 132.3],
		[68.92, MID_Y, 165.8, 190.3],
		[68.92, MID_Y, 207.8, 223.3],
		[68.92, MID_Y, 232.7, 263.3],
		[68.92, MID_Y, 276.7, 307.3],
		[68.92, MID_Y, 316.7, 330.3],
		[68.92, MID_Y, 349.7, 366.3],
		# +24m Crown Grass-to-Flagstone Inner Border (r = 14.02, clear of Windbell Chapel)
		[14.02, CROWN_Y, -28.0,  21.4],
		[14.02, CROWN_Y, 145.6, 207.3],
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
			var p2: Vector2 = _polar_xz(rad, ang_d)
			var h_var: float = rng.randf_range(0.92, 1.06)
			var rad_jit: float = rad + rng.randf_range(-0.015, 0.015)
			var p2_j: Vector2 = _polar_xz(rad_jit, ang_d)
			if not _is_curb_blocked(p2_j, y_deck):
				var yaw_t: float = -ang_d + 90.0 + rng.randf_range(-1.8, 1.8)
				var tint: Color = tints[rng.randi() % tints.size()]
				_spawn_chamfered_curb(g, "CurbArc_%d_%d" % [ai, _r33_curb_block_count], Vector3(p2_j.x, y_deck, p2_j.y), yaw_t, blen, 0.24, 0.075 * h_var, tint)
			s += blen + rng.randf_range(0.07, 0.14)

	# Radial grass-to-flagstone / grass-to-NorthGateLane borders
	var radial_specs: Array[Array] = [
		[UPPER_Y,  75.95, 30.2, 40.3],
		[UPPER_Y, 104.05, 30.2, 40.3],
		[UPPER_Y,  75.95, 49.6, 58.2],
		[UPPER_Y, 104.05, 49.6, 58.2],
		[MID_Y,   263.95, 69.5, 87.2],
		[MID_Y,   276.05, 69.5, 87.2],
	]
	for ri: int in range(radial_specs.size()):
		var rs: Array = radial_specs[ri]
		var y_deck: float = float(rs[0])
		var ang_d: float = float(rs[1])
		var r_cur: float = float(rs[2])
		var r_end: float = float(rs[3])
		while r_cur < r_end - 0.55:
			var blen: float = rng.randf_range(0.86, 1.20)
			if r_cur + blen > r_end - 0.15:
				break
			var rm: float = r_cur + blen * 0.5
			var p2: Vector2 = _polar_xz(rm, ang_d)
			if not _is_curb_blocked(p2, y_deck):
				var h_var: float = rng.randf_range(0.92, 1.06)
				var yaw_r: float = -ang_d + rng.randf_range(-1.5, 1.5)
				var tint: Color = tints[rng.randi() % tints.size()]
				_spawn_chamfered_curb(g, "CurbRad_%d_%d" % [ri, _r33_curb_block_count], Vector3(p2.x, y_deck, p2.y), yaw_r, blen, 0.24, 0.075 * h_var, tint)
			r_cur += blen + rng.randf_range(0.07, 0.14)


func _is_curb_blocked(p2: Vector2, y_deck: float) -> bool:
	if _is_point_in_building_pad_or_stair(p2, 1.60):
		return true
	if _is_point_near_stair_zone(p2, 1.65):
		return true
	if _is_point_in_waterfall_corridor(p2, 6.8):
		return true
	for lp: Vector3 in _lamp_positions:
		if absf(lp.y - y_deck) < 1.2 and p2.distance_to(Vector2(lp.x, lp.z)) < 0.85:
			return true
	for pier_pt: Vector2 in [_polar_xz(64.20, 81.65), _polar_xz(65.56, 14.80), _polar_xz(62.94, 159.5)]:
		if absf(y_deck - MID_Y) < 0.5 and p2.distance_to(pier_pt) < 2.8:
			return true
	return false


func _get_chamfered_curb_mesh(len_m: float, width_m: float, height_m: float, tint: Color) -> ArrayMesh:
	var lq: float = snappedf(len_m, 0.08)
	var hq: float = snappedf(height_m, 0.005)
	var mkey: String = "%.2f|%.2f|%.3f|%s" % [lq, width_m, hq, tint.to_html(false)]
	if _r33_curb_mesh_cache.has(mkey):
		return _r33_curb_mesh_cache[mkey] as ArrayMesh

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
	_emit_quad_uv(st, t0, t1, t2, t3, Vector3.UP, Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uz), Vector2(0, uz))
	_emit_quad_uv(st, b3, b2, b1, b0, Vector3.DOWN, Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uz), Vector2(0, uz))

	# Vertical lower sides
	_emit_quad_uv(st, b3, s3, s2, b2, Vector3(0, 0, 1), Vector2(0, uy_s), Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uy_s))
	_emit_quad_uv(st, b1, s1, s0, b0, Vector3(0, 0, -1), Vector2(0, uy_s), Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uy_s))
	_emit_quad_uv(st, b2, s2, s1, b1, Vector3(1, 0, 0), Vector2(0, uy_s), Vector2(0, 0), Vector2(uz, 0), Vector2(uz, uy_s))
	_emit_quad_uv(st, b0, s0, s3, b3, Vector3(-1, 0, 0), Vector2(0, uy_s), Vector2(0, 0), Vector2(uz, 0), Vector2(uz, uy_s))

	# Top 45-degree chamfer bevels
	_emit_quad_uv(st, s3, t3, t2, s2, Vector3(0, 0.707, 0.707), Vector2(0, uy_b), Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uy_b))
	_emit_quad_uv(st, s1, t1, t0, s0, Vector3(0, 0.707, -0.707), Vector2(0, uy_b), Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uy_b))
	_emit_quad_uv(st, s2, t2, t1, s1, Vector3(0.707, 0.707, 0), Vector2(0, uy_b), Vector2(0, 0), Vector2(uz, 0), Vector2(uz, uy_b))
	_emit_quad_uv(st, s0, t0, t3, s3, Vector3(-0.707, 0.707, 0), Vector2(0, uy_b), Vector2(0, 0), Vector2(uz, 0), Vector2(uz, uy_b))

	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	var mat: ShaderMaterial = _mats.get_world_mat("curb_stone", Vector2.ONE, tint, false, false)
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)
	_r33_curb_mesh_cache[mkey] = mesh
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
	_mats._register_mesh_for_batch(mi, true)
	_r33_curb_block_count += 1


# ---------------------------------------------------------------------------
# 3. 3D Retaining Wall & Cliff Masonry Relief
# ---------------------------------------------------------------------------
func _build_r33_retaining_wall_relief() -> void:
	if _root == null or _mats == null:
		return
	var g: Node3D = _make_group("R33_RetainingWallRelief")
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
		{"tag": "Crown0", "base_y": UPPER_Y - 0.06, "deck_y": UPPER_Y, "top_y": CROWN_Y - 0.06, "r": 28.98, "th": 0.82, "bal_out": 28.33, "a0":  99.0, "a1": 133.0, "segs":  9, "pil_step": 3, "lobe": false, "skip": [[118.0, 122.0]]},
		{"tag": "Crown1", "base_y": UPPER_Y - 0.06, "deck_y": UPPER_Y, "top_y": CROWN_Y - 0.06, "r": 28.98, "th": 0.82, "bal_out": 28.33, "a0": 143.0, "a1": 190.5, "segs": 12, "pil_step": 3, "lobe": false, "skip": [[166.0, 170.0]]},
		{"tag": "Crown2", "base_y": UPPER_Y - 0.06, "deck_y": UPPER_Y, "top_y": CROWN_Y - 0.06, "r": 28.98, "th": 0.82, "bal_out": 28.33, "a0": 205.5, "a1": 334.5, "segs": 28, "pil_step": 3, "lobe": false, "skip": [[234.0, 238.0], [272.0, 276.0], [310.0, 314.0]]},
		{"tag": "Crown3", "base_y": UPPER_Y - 0.06, "deck_y": UPPER_Y, "top_y": CROWN_Y - 0.06, "r": 28.98, "th": 0.82, "bal_out": 28.33, "a0": 349.5, "a1": 441.0, "segs": 20, "pil_step": 3, "lobe": false, "skip": [[58.0, 62.0]]},
		# UpperRetain (+9m -> +18m)
		{"tag": "Upper0", "base_y": MID_Y - 0.08,   "deck_y": MID_Y,   "top_y": UPPER_Y - 0.06, "r": 59.72, "th": 0.85, "bal_out": 59.17, "a0":  -3.0, "a1":   5.4, "segs":  3, "pil_step": 3, "lobe": false, "skip": []},
		{"tag": "Upper1", "base_y": MID_Y - 0.08,   "deck_y": MID_Y,   "top_y": UPPER_Y - 0.06, "r": 64.60, "th": 0.85, "bal_out": 64.07, "a0":   6.4, "a1":  26.6, "segs":  6, "pil_step": 3, "lobe": true,  "skip": [[11.2, 18.8]]},
		{"tag": "Upper2", "base_y": MID_Y - 0.08,   "deck_y": MID_Y,   "top_y": UPPER_Y - 0.06, "r": 59.72, "th": 0.85, "bal_out": 59.17, "a0":  27.6, "a1":  51.6, "segs":  6, "pil_step": 3, "lobe": false, "skip": [[27.6, 35.2]]},
		{"tag": "Upper3", "base_y": MID_Y - 0.08,   "deck_y": MID_Y,   "top_y": UPPER_Y - 0.06, "r": 59.72, "th": 0.85, "bal_out": 59.17, "a0":  60.4, "a1": 109.6, "segs": 12, "pil_step": 3, "lobe": false, "skip": [[73.5, 76.5], [78.4, 85.2], [103.5, 106.5]]},
		{"tag": "Upper4", "base_y": MID_Y - 0.08,   "deck_y": MID_Y,   "top_y": UPPER_Y - 0.06, "r": 59.72, "th": 0.85, "bal_out": 59.17, "a0": 118.4, "a1": 134.0, "segs":  5, "pil_step": 3, "lobe": false, "skip": []},
		{"tag": "Upper5", "base_y": MID_Y - 0.08,   "deck_y": MID_Y,   "top_y": UPPER_Y - 0.06, "r": 59.72, "th": 0.85, "bal_out": 59.17, "a0": 142.0, "a1": 155.4, "segs":  4, "pil_step": 3, "lobe": false, "skip": []},
		{"tag": "Upper6", "base_y": MID_Y - 0.08,   "deck_y": MID_Y,   "top_y": UPPER_Y - 0.06, "r": 63.40, "th": 0.85, "bal_out": 62.87, "a0": 161.2, "a1": 177.6, "segs":  5, "pil_step": 3, "lobe": true,  "skip": [[161.0, 163.5], [168.5, 171.5]]},
		{"tag": "Upper7", "base_y": MID_Y - 0.08,   "deck_y": MID_Y,   "top_y": UPPER_Y - 0.06, "r": 59.72, "th": 0.85, "bal_out": 59.17, "a0": 178.6, "a1": 224.0, "segs": 10, "pil_step": 3, "lobe": false, "skip": [[215.5, 218.5]]},
		{"tag": "Upper8", "base_y": MID_Y - 0.08,   "deck_y": MID_Y,   "top_y": UPPER_Y - 0.06, "r": 59.72, "th": 0.85, "bal_out": 59.17, "a0": 232.0, "a1": 308.0, "segs": 18, "pil_step": 3, "lobe": false, "skip": [[249.5, 252.5], [293.5, 296.5]]},
		{"tag": "Upper9", "base_y": MID_Y - 0.08,   "deck_y": MID_Y,   "top_y": UPPER_Y - 0.06, "r": 59.72, "th": 0.85, "bal_out": 59.17, "a0": 316.0, "a1": 357.0, "segs": 10, "pil_step": 3, "lobe": false, "skip": []},
		# HarborCliffWall (0m -> +9m)
		{"tag": "Harb0",  "base_y": HARBOR_Y - 0.10,"deck_y": HARBOR_Y,"top_y": MID_Y - 0.06,   "r": 91.55, "th": 0.88, "bal_out": 91.59, "a0":  33.8, "a1":  39.8, "segs":  3, "pil_step": 3, "lobe": false, "skip": [[33.8, 36.2]]},
		{"tag": "Harb1",  "base_y": HARBOR_Y - 0.10,"deck_y": HARBOR_Y,"top_y": MID_Y - 0.06,   "r": 91.55, "th": 0.88, "bal_out": 91.59, "a0":  48.2, "a1":  91.5, "segs": 12, "pil_step": 3, "lobe": false, "skip": [[54.2, 60.4], [85.0, 88.0]]},
		{"tag": "Harb2",  "base_y": HARBOR_Y - 0.10,"deck_y": HARBOR_Y,"top_y": MID_Y - 0.06,   "r": 91.55, "th": 0.88, "bal_out": 91.59, "a0": 100.5, "a1": 134.0, "segs": 10, "pil_step": 3, "lobe": false, "skip": [[121.0, 124.0]]},
		{"tag": "Harb3",  "base_y": HARBOR_Y - 0.10,"deck_y": HARBOR_Y,"top_y": MID_Y - 0.06,   "r": 91.55, "th": 0.88, "bal_out": 91.59, "a0": 142.0, "a1": 146.2, "segs":  2, "pil_step": 2, "lobe": false, "skip": [[142.0, 145.0]]},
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
			var seg_ctr_xz: Vector2 = _polar_xz(radius, a_mid)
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
				_mats.add_solid_prop_box(
					g, "R33_PilPlinth_%s_%d" % [tag, si],
					Vector3(pl_xz.x, (pl_bot + pl_top) * 0.5, pl_xz.y),
					Vector3(1.00, pl_top - pl_bot, pl_d),
					Vector3(0.0, yaw_t, 0.0), "curb_stone", 2.8, Color(0.92, 0.90, 0.86), LAYER_SOLID, true
				)

				# 2. Main stepped shaft (deck_y + 1.18 .. top_y - 0.60 -> distinct back embed_sh = 0.11m -> 0 ZF2)
				var sh_bot: float = deck_y + 1.18
				var sh_top: float = top_y - 0.60
				if sh_top > sh_bot + 0.35:
					var sh_d: float = p_proj + embed_sh
					var sh_off_z: float = thickness * 0.5 - embed_sh + sh_d * 0.5
					var sh_xz: Vector2 = seg_ctr_xz + outward_xz * sh_off_z
					_mats.add_solid_prop_box(
						g, "R33_PilShaft_%s_%d" % [tag, si],
						Vector3(sh_xz.x, (sh_bot + sh_top) * 0.5, sh_xz.y),
						Vector3(0.80, sh_top - sh_bot, sh_d),
						Vector3(0.0, yaw_t, 0.0), "curb_stone", 2.8, Color(0.97, 0.95, 0.91), LAYER_SOLID, true
					)

				# 3. Upper capital corbel (top_y - 0.66 .. top_y - 0.02 -> distinct back embed_cp = 0.04m -> 0 ZF2)
				var cp_bot: float = top_y - 0.66
				var cp_top: float = top_y - 0.02
				var cp_d: float = p_cap_proj + embed_cp
				var cp_off_z: float = thickness * 0.5 - embed_cp + cp_d * 0.5
				var cp_xz: Vector2 = seg_ctr_xz + outward_xz * cp_off_z
				_mats.add_solid_prop_box(
					g, "R33_PilCap_%s_%d" % [tag, si],
					Vector3(cp_xz.x, (cp_bot + cp_top) * 0.5, cp_xz.y),
					Vector3(0.96, cp_top - cp_bot, cp_d),
					Vector3(0.0, yaw_t, 0.0), "curb_stone", 2.4, Color(1.01, 0.98, 0.93), LAYER_SOLID, true
				)

				_r33_pilaster_zones.append(pl_xz)
				_r33_wall_pilaster_count += 1

			# B. Thick 3D Overhanging Coping Stone Ledges along wall crest (top_y + 0.02 .. top_y + 0.18)
			if not skip_pil_or_cope and seg_len >= 1.10:
				var r_cope_in: float = maxf(bal_out + 0.10, radius - thickness * 0.40)
				var r_cope_out: float = wall_out + (0.32 if is_lobe else 0.44)
				var cope_d: float = r_cope_out - r_cope_in
				if cope_d >= 0.28:
					var cope_off_z: float = ((r_cope_in + r_cope_out) * 0.5) - radius
					var cope_xz: Vector2 = seg_ctr_xz + outward_xz * cope_off_z
					var cope_w: float = maxf(0.45, seg_len - 0.68)
					var cope_mi: MeshInstance3D = _mats.add_solid_prop_box(
						g, "R33_Coping_%s_%d" % [tag, si],
						Vector3(cope_xz.x, top_y + 0.10, cope_xz.y),
						Vector3(cope_w, 0.16, cope_d),
						Vector3(0.0, yaw_t, 0.0), "curb_stone", 2.4, Color(0.99, 0.97, 0.92), LAYER_SOLID, true
					)
					if cope_mi != null:
						cope_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					_r33_coping_count += 1

			# C. Staggered Protruding 3D Ashlar Stone Blocks (0.09..0.14m proud of wall face)
			if not want_pilaster and not skip_pil_or_cope:
				var clear_half_x: float = seg_len * 0.5 - 0.42
				var y_min: float = deck_y + 0.36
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
							var ash_mi: MeshInstance3D = _mats.add_solid_prop_box(
								g, "R33_Ashlar_%s_%d_%d_%d" % [tag, si, ci, bi],
								Vector3(blk_xz.x, cy_blk, blk_xz.y),
								Vector3(bw, sz2.y, blk_d),
								Vector3(0.0, yaw_t, 0.0), blk_tex, 2.2, tint, LAYER_SOLID, true
							)
							if ash_mi != null:
								ash_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
							_r33_protruding_block_count += 1

			# D. Draping Moss / Ivy Clusters tucked onto coping & ledges
			if not skip_pil_or_cope and not want_pilaster and ((si + n_segs) % 5 == 2):
				var v_xz: Vector2 = seg_ctr_xz + outward_xz * (thickness * 0.5 + 0.18)
				var v_sc: Vector3 = Vector3(rng.randf_range(0.82, 1.12), rng.randf_range(0.75, 1.15), rng.randf_range(0.85, 1.08))
				var vn: Node3D = R28Trees.add_3d_cliff_vine(
					g, _mats, "R33_WallVine_%s_%d" % [tag, si],
					Vector3(v_xz.x, top_y - rng.randf_range(0.18, 0.45), v_xz.y),
					v_sc, 90.0 - a_mid
				)
				_upgrade_foliage_to_r29_low_sway(vn)
				_r33_vine_count += 1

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
		var ctr_xz: Vector2 = _polar_xz(coast_r_face, a_mid)

		if csi % 3 == 1:
			var cp_d: float = 0.54
			var cp_xz: Vector2 = ctr_xz + out_xz * (cp_d * 0.5 - 0.14)
			_mats.add_solid_prop_box(
				g, "R33_CoastPilPlinth_%d" % csi,
				Vector3(cp_xz.x, (3.52 + 4.85) * 0.5, cp_xz.y),
				Vector3(1.10, 4.85 - 3.52, cp_d + 0.08),
				Vector3(0.0, yaw_t, 0.0), "water_stone_moss", 3.0, Color(0.88, 0.90, 0.89), LAYER_SOLID, true
			)
			_mats.add_solid_prop_box(
				g, "R33_CoastPilShaft_%d" % csi,
				Vector3(cp_xz.x, (4.82 + 8.76) * 0.5, cp_xz.y),
				Vector3(0.88, 8.76 - 4.82, cp_d),
				Vector3(0.0, yaw_t, 0.0), "curb_stone", 3.0, Color(0.93, 0.92, 0.89), LAYER_SOLID, true
			)
			_r33_wall_pilaster_count += 1
		else:
			var ab_xz: Vector2 = ctr_xz + out_xz * (0.115 - 0.14)
			var sz2: Vector2 = ashlar_sizes[csi % ashlar_sizes.size()]
			var tint: Color = stone_tints[csi % stone_tints.size()]
			var cash_mi: MeshInstance3D = _mats.add_solid_prop_box(
				g, "R33_CoastAshlar_%d" % csi,
				Vector3(ab_xz.x, 6.20 + float(csi % 3) * 0.72, ab_xz.y),
				Vector3(minf(0.95, coast_seg_len - 0.65), sz2.y, 0.28),
				Vector3(0.0, yaw_t, 0.0), "curb_stone", 2.4, tint, LAYER_SOLID, true
			)
			if cash_mi != null:
				cash_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_r33_protruding_block_count += 1


# ---------------------------------------------------------------------------
# 4. 3D Stone Sluice Arch Mouth at +138 deg (7-8 o'clock Canal Outer Wall)
# ---------------------------------------------------------------------------
func _build_r33_canal_sluice_arch() -> void:
	if _root == null or _mats == null:
		return
	var g: Node3D = _make_group("R33_CanalSluiceArch")
	var wf_yaw: float = 90.0 - WATERFALL_ANG

	# Anchor local frame directly on WaterfallDrop3_CliffWall at r = 91.48, ang = +138 deg (7-8 o'clock)
	var arch_root: Node3D = Node3D.new()
	arch_root.name = "OuterCanal_StoneSluiceArch"
	arch_root.position = _polar_v3(91.48, WATERFALL_ANG, 0.0)
	arch_root.rotation_degrees.y = wf_yaw
	g.add_child(arch_root)

	# 1. Twin Massive Grounded Sluice Piers (grounded down to SEABED_Y - 0.25m -> 0 floating, 0 COL2, 0 ZF2)
	var pier_bot: float = SEABED_Y - 0.25
	var plinth_top: float = HARBOR_Y + 1.45
	var shaft_top: float = 11.20
	var cap_top: float = 11.68
	var pier_x: float = 4.80
	var pier_z: float = 0.34

	for sgn: float in [-1.0, 1.0]:
		var px: float = sgn * pier_x
		var tag: String = "L" if sgn < 0.0 else "R"
		_mats.add_solid_prop_box(
			arch_root, "SluiceArch_Footing_%s" % tag,
			Vector3(px, (pier_bot + plinth_top) * 0.5, pier_z),
			Vector3(1.76, plinth_top - pier_bot, 1.12),
			Vector3.ZERO, "water_stone_moss", 3.0, Color(0.86, 0.90, 0.89), LAYER_SOLID, true
		)
		_mats.add_solid_prop_box(
			arch_root, "SluiceArch_Pier_%s" % tag,
			Vector3(px, (plinth_top - 0.04 + shaft_top) * 0.5, pier_z),
			Vector3(1.46, shaft_top - (plinth_top - 0.04), 0.90),
			Vector3.ZERO, "stone_foundation", 3.2, Color(0.95, 0.93, 0.89), LAYER_SOLID, true
		)
		_mats.add_solid_prop_box(
			arch_root, "SluiceArch_Capital_%s" % tag,
			Vector3(px, (shaft_top - 0.04 + cap_top) * 0.5, pier_z),
			Vector3(1.72, cap_top - (shaft_top - 0.04), 1.10),
			Vector3.ZERO, "curb_stone", 2.4, Color(1.01, 0.98, 0.93), LAYER_SOLID, true
		)
		_mats.add_solid_prop_box(
			arch_root, "SluiceArch_Finial_%s" % tag,
			Vector3(px, 14.08, pier_z),
			Vector3(1.18, 0.62, 1.08),
			Vector3.ZERO, "curb_stone", 2.0, Color(1.02, 0.99, 0.94), LAYER_SOLID, true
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
		_mats.add_solid_prop_box(
			arch_root, "SluiceArch_Voussoir_%d" % vi,
			Vector3(vx, vy, pier_z),
			v_sz,
			Vector3(0.0, 0.0, slope_deg), "curb_stone", 2.2, v_tint, LAYER_SOLID, true
		)

	# Top spandrel parapet beam bridging pier tops cleanly above voussoir ring
	_mats.add_solid_prop_box(
		arch_root, "SluiceArch_CrownBeam",
		Vector3(0.0, 13.56, pier_z),
		Vector3(11.30, 0.44, 1.00),
		Vector3.ZERO, "curb_stone", 2.8, Color(0.98, 0.95, 0.90), LAYER_SOLID, true
	)

	# 3. Timber-Iron Sluice Gate Crossbeam & 3 Recessed Spillway Baffle Piers framing water drop
	_mats.add_solid_prop_box(
		arch_root, "SluiceArch_GateCrossbeam",
		Vector3(0.0, 10.68, 0.04),
		Vector3(8.20, 0.34, 0.38),
		Vector3.ZERO, "timber_beam_dark", 2.2, Color.WHITE, LAYER_SOLID, true
	)
	for bx: float in [-2.10, 0.0, 2.10]:
		_mats.add_solid_prop_box(
			arch_root, "SluiceArch_WeirPier_%.1f" % bx,
			Vector3(bx, 8.95, -0.04),
			Vector3(0.46, 1.08, 0.34),
			Vector3.ZERO, "water_stone_moss", 2.0, Color(0.86, 0.91, 0.90), LAYER_SOLID, true
		)

	_r33_sluice_arch_built = true
