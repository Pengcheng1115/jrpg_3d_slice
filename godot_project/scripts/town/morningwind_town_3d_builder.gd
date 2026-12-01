extends Node3D
class_name MorningwindTown3DBuilder

const KK_HEX := "res://assets/kaykit_library/hexagon_buildings/"
const KK_MED := "res://assets/kaykit_library/medieval_builder/"
const KK_TINY := "res://assets/kaykit_library/tinytreats_props/"
const KK_NATURE := "res://assets/kaykit_library/forest_nature/"
const KK_DUNGEON := "res://assets/kaykit_library/dungeon/"
const KK_TOOLS := "res://assets/kaykit_library/weapons_tools/"

var whitebox_meshes: Array[MeshInstance3D] = []
var windmill_blades: Node3D = null
var north_exit_area: Area3D = null
var registered_obstacles: Array[Dictionary] = []
var registered_walkables: Array[Dictionary] = []
var anim_anchors: Dictionary = {}
var preset_1b_hide_fg: Array[Node3D] = []

var _buildings_root: Node3D = null
var _props_root: Node3D = null
var _ground_root: Node3D = null
var _bounds_root: Node3D = null
var _grass_mgr: GrassFieldManager = null
var _building_pads: Array[Dictionary] = []
var _grass_exclusions: Array[Dictionary] = []

var _cobble_tex: ImageTexture = null
var _sandstone_tex: ImageTexture = null
var _paver_tex: ImageTexture = null


func build_town(follow_cam: Camera3D = null) -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()

	whitebox_meshes.clear()
	windmill_blades = null
	north_exit_area = null
	registered_obstacles.clear()
	registered_walkables.clear()
	anim_anchors.clear()
	preset_1b_hide_fg.clear()
	_building_pads.clear()
	_grass_exclusions.clear()

	anim_anchors["chimneys"] = []
	anim_anchors["clotheslines"] = []
	anim_anchors["trees"] = []

	_ensure_procedural_textures()

	_ground_root = Node3D.new()
	_ground_root.name = "GroundAndTerrace"
	add_child(_ground_root)

	_bounds_root = Node3D.new()
	_bounds_root.name = "NorthGateAndBounds"
	add_child(_bounds_root)

	_buildings_root = Node3D.new()
	_buildings_root.name = "BuildingsRoot"
	add_child(_buildings_root)

	_props_root = Node3D.new()
	_props_root.name = "PropsRoot"
	add_child(_props_root)

	_prepare_terrain_pads()
	_build_ground_and_north_terrace()
	_build_north_gate_and_perimeter()
	_build_central_windbell_fountain()
	_build_town_buildings()
	_build_courtyard_and_shop_props()
	_build_plaza_details_and_trees()
	_build_outer_countryside(follow_cam)
	_set_layer_recursive(self, 1)


func get_terrain_height(x: float, z: float) -> float:
	if z <= -8.5 and x >= -16.6 and x <= 18.8 and z >= -15.7:
		return 0.60
	if z > -8.5 and z < -6.3:
		if (x >= -3.2 and x <= 3.2) or (x >= -10.8 and x <= -8.6) or (x >= 14.8 and x <= 17.2):
			var t := clampf((-6.3 - z) / 2.2, 0.0, 1.0)
			return 0.60 * t
	if x >= -16.6 and x <= 18.8 and z >= -8.5 and z <= 14.2:
		return 0.0
	if x >= -5.0 and x <= 5.0 and z >= 14.0 and z <= 18.2:
		return 0.0
	return TerrainBuilder.get_height_at(x, z, 0, _building_pads)


# ---------------------------------------------------------------------------
# 1. Ground, Cobblestones, North Terrace (+0.60m), 3 Stairways & Balustrades
# ---------------------------------------------------------------------------
func _prepare_terrain_pads() -> void:
	_building_pads = [
		{"pos": Vector3(0.0, 0.0, 2.0), "pad_radius": 22.0},
		{"pos": Vector3(0.0, 0.0, -14.0), "pad_radius": 18.0},
		{"pos": Vector3(0.0, 0.0, 14.0), "pad_radius": 10.0},
		{"pos": Vector3(-19.8, 0.0, -3.5), "pad_radius": 6.0},
		{"pos": Vector3(21.5, 0.0, -7.0), "pad_radius": 6.0},
		{"pos": Vector3(-20.4, 0.0, 8.8), "pad_radius": 6.0},
		{"pos": Vector3(21.2, 0.0, 4.2), "pad_radius": 6.0},
		{"pos": Vector3(-19.5, 0.0, -16.5), "pad_radius": 6.0},
	]


func _build_ground_and_north_terrace() -> void:
	# Main Plaza cobblestone footprint (top y = +0.012m to stay cleanly above Terrain3D y = 0.0 without z-fighting; zero tripping!)
	var cobble_mat := _make_textured_ground_mat(_cobble_tex, Vector2(9.0, 5.5), Color("#F6EFE2"))
	var cobble_sw_mat := _make_textured_ground_mat(_cobble_tex, Vector2(3.2, 1.0), Color("#F3EBDC"))
	var ave_mat := _make_textured_ground_mat(_paver_tex, Vector2(2.6, 2.2), Color("#F7F0E3"))
	var terrace_mat := _make_textured_ground_mat(_paver_tex, Vector2(9.0, 2.5), Color("#F8F1E5"))
	var wall_brick_mat := _make_textured_prop_mat(_sandstone_tex, Vector2(10.0, 0.4), Color("#EFE4D2"))

	_add_textured_box(_ground_root, "PlazaFloorMain", Vector3(35.4, 0.50, 19.7), Vector3(1.1, -0.238, 1.35), cobble_mat)
	_add_textured_box(_ground_root, "PlazaFloorSWCourtyard", Vector3(11.8, 0.50, 3.0), Vector3(-10.7, -0.238, 12.7), cobble_sw_mat)
	_add_textured_box(_ground_root, "PlazaFloorSouthAve", Vector3(10.0, 0.50, 7.0), Vector3(0.0, -0.238, 14.7), ave_mat)

	# Unified rock-solid lower plaza + South Ave walkable floor collider (top y = 0.00m)
	_add_static_box_col(_ground_root, Vector3(36.0, 1.0, 34.0), Vector3(1.1, -0.5, 7.0), Vector3.ZERO, "ground", "PlazaFloorCol", true)

	# Flush ornamental cobble inlays (height <= 0.012m above plaza -> zero tripping ledges!)
	var ring_mat := _make_textured_ground_mat(_paver_tex, Vector2(3.0, 3.0), Color("#EDE2CE"))
	_add_textured_box(_ground_root, "SouthAvePath", Vector3(4.6, 0.012, 11.4), Vector3(0.0, 0.012, 12.2), ring_mat)
	_add_textured_box(_ground_root, "NorthCentralWalk", Vector3(5.6, 0.012, 4.8), Vector3(0.0, 0.012, -4.1), ring_mat)
	_add_textured_box(_ground_root, "NorthGateCountryRoad", Vector3(4.0, 0.025, 19.5), Vector3(0.0, 0.008, -25.2), _make_textured_ground_mat(_cobble_tex, Vector2(1.4, 6.0), Color("#D8CBB6")))

	# North Terrace Deck (+0.60m, x in [-16.6, +18.8], z in [-15.7, -8.5])
	_add_textured_box(_ground_root, "NorthTerraceRetaining", Vector3(35.4, 0.56, 7.2), Vector3(1.1, 0.28, -12.1), wall_brick_mat)
	_add_textured_box(_ground_root, "NorthTerraceDeck", Vector3(35.4, 0.04, 7.2), Vector3(1.1, 0.58, -12.1), terrace_mat)
	_add_static_box_col(_ground_root, Vector3(36.0, 0.60, 10.0), Vector3(1.1, 0.30, -13.5), Vector3.ZERO, "terrace_stairs", "NorthTerraceDeckCol", true)

	# Stone Balustrades along z = -8.55 between the 3 stairways (matching 1:1 colliders + masonry textures)
	var bal_segments := [
		{"tag": "FarW", "x_min": -16.0, "x_max": -11.20},
		{"tag": "MidW", "x_min": -8.20, "x_max": -3.60},
		{"tag": "MidE", "x_min": 3.60, "x_max": 14.40},
	]
	var stone_light := _make_textured_prop_mat(_paver_tex, Vector2(2.6, 0.45), Color("#ECE3D2"), 0.005)
	var stone_mid := _make_textured_prop_mat(_paver_tex, Vector2(0.85, 0.85), Color("#D9CEBA"), 0.005)
	var stone_trim := _make_textured_prop_mat(_sandstone_tex, Vector2(3.2, 0.45), Color("#DFD4C0"), 0.005)

	for seg in bal_segments:
		var x0: float = float(seg["x_min"])
		var x1: float = float(seg["x_max"])
		var seg_w := x1 - x0
		var x_mid := (x0 + x1) * 0.5
		var tag: String = str(seg["tag"])

		var bal_grp := Node3D.new()
		bal_grp.name = "TerraceBalustrade_" + tag
		_ground_root.add_child(bal_grp)

		_add_colored_box(bal_grp, "Base_" + tag, Vector3(seg_w, 0.32, 0.42), Vector3(x_mid, 0.76, -8.55), Vector3.ZERO, stone_trim)
		_add_colored_box(bal_grp, "Top_" + tag, Vector3(seg_w, 0.14, 0.48), Vector3(x_mid, 1.26, -8.55), Vector3.ZERO, stone_light)

		var num_bal := int(floor((seg_w - 0.6) / 1.10)) + 1
		for i in range(num_bal):
			var bx := x0 + 0.45 + float(i) * 1.10
			if bx <= x1 - 0.35:
				_add_colored_box(bal_grp, "Baluster_%d" % i, Vector3(0.18, 0.36, 0.22), Vector3(bx, 1.01, -8.55), Vector3.ZERO, stone_mid)

		_add_static_box_col(bal_grp, Vector3(seg_w, 1.4, 0.50), Vector3(x_mid, 1.0, -8.55), Vector3.ZERO, "terrace_stairs", "TerraceBalustradeCol_" + tag)

	# 3 Walkable 4-Step Stone Stairways + Smooth ConvexPolygonShape3D Ramps (z = -6.30 -> -8.55)
	var stair_step_l := _make_textured_prop_mat(_paver_tex, Vector2(2.0, 0.5), Color("#EFE6D6"), 0.005)
	var stair_step_m := _make_textured_prop_mat(_paver_tex, Vector2(2.0, 0.5), Color("#E3D7C3"), 0.005)
	var stair_cheek_m := _make_textured_prop_mat(_sandstone_tex, Vector2(1.4, 0.8), Color("#CFC2AE"), 0.005)
	_build_4step_stair(_ground_root, "Central", -3.2, 3.2, -6.5, -8.5, stair_step_l, stair_step_m, stair_cheek_m)
	_add_smooth_ramp_col(_ground_root, "CentralStairsRampCollider", -3.2, 3.2, -6.30, 0.0, -8.30, 0.60, -8.55)

	_build_4step_stair(_ground_root, "WestSmithy", -10.8, -8.6, -6.5, -8.5, stair_step_l, stair_step_m, stair_cheek_m)
	_add_smooth_ramp_col(_ground_root, "WestStairsRampCollider", -10.8, -8.6, -6.30, 0.0, -8.30, 0.60, -8.55)

	_build_4step_stair(_ground_root, "EastTerrace", 14.8, 17.2, -6.5, -8.5, stair_step_l, stair_step_m, stair_cheek_m)
	_add_smooth_ramp_col(_ground_root, "EastStairsRampCollider", 14.8, 17.2, -6.30, 0.0, -8.30, 0.60, -8.55)


func _build_4step_stair(parent: Node3D, prefix: String, min_x: float, max_x: float, z_front: float, z_back: float, mat_l: Material, mat_m: Material, mat_d: Material) -> void:
	var stair_grp := Node3D.new()
	stair_grp.name = prefix + "Stairs"
	parent.add_child(stair_grp)

	var w := max_x - min_x
	var cx := (min_x + max_x) * 0.5
	var z_mid := (z_front + z_back) * 0.5
	for s in range(4):
		var step_h := 0.15 * float(s + 1)
		var step_z := z_front - 0.25 - float(s) * 0.50
		_add_colored_box(stair_grp, "%sStep_%d" % [prefix, s], Vector3(w, step_h, 0.52), Vector3(cx, step_h * 0.5, step_z), Vector3.ZERO, mat_l if (s % 2 == 0) else mat_m)

	for side_idx in range(2):
		var sx := (min_x - 0.20) if side_idx == 0 else (max_x + 0.20)
		var tag := "L" if side_idx == 0 else "R"
		_add_colored_box(stair_grp, "%sCheek_%s" % [prefix, tag], Vector3(0.38, 0.72, 2.2), Vector3(sx, 0.36, z_mid), Vector3.ZERO, mat_d)
		_add_colored_box(stair_grp, "%sPostFront_%s" % [prefix, tag], Vector3(0.46, 0.92, 0.46), Vector3(sx, 0.46, z_front + 0.12), Vector3.ZERO, mat_l)
		_add_colored_box(stair_grp, "%sPostTop_%s" % [prefix, tag], Vector3(0.48, 1.48, 0.48), Vector3(sx, 0.74, z_back - 0.05), Vector3.ZERO, mat_l)
		_add_static_box_col(stair_grp, Vector3(0.46, 1.6, 2.45), Vector3(sx, 0.8, z_mid), Vector3.ZERO, "terrace_stairs", "%sStairPostCol_%s" % [prefix, tag])


# ---------------------------------------------------------------------------
# 2. North Stone Gatehouse (open >=3.4m), Flanking Ramparts, Outer Walls, Exit
# ---------------------------------------------------------------------------
func _build_north_gate_and_perimeter() -> void:
	var gz := -14.8
	var gy := 0.60

	# Main Stone Gatehouse (mod_stone_wall_door.glb scaled 1.85x -> 3.70m wide open center archway x in [-1.85, +1.85])
	var gate := _instantiate_glb(KK_MED + "mod_stone_wall_door.glb", "NorthGateArchway", Vector3(0.0, gy, gz), 0.0, Vector3(1.85, 1.35, 1.20), "building", true, "default", _bounds_root, true)
	if gate == null:
		var stone_m := _make_toon_color_mat(Color("#BDB4A6"))
		_add_colored_box(_bounds_root, "GatePillarFallback_L", Vector3(1.2, 4.4, 1.3), Vector3(-2.3, gy + 2.2, gz), Vector3.ZERO, stone_m)
		_add_colored_box(_bounds_root, "GatePillarFallback_R", Vector3(1.2, 4.4, 1.3), Vector3(2.3, gy + 2.2, gz), Vector3.ZERO, stone_m)
		_add_colored_box(_bounds_root, "GateLintelFallback", Vector3(5.8, 1.15, 1.4), Vector3(0.0, gy + 4.2, gz), Vector3.ZERO, stone_m)

	# Flanking decorated stone pillars, royal banners & lit torches (keep [-1.75, +1.75] 100% open and 0 overlap!)
	_instantiate_glb(KK_DUNGEON + "pillar_decorated.glb", "GatePillar_L", Vector3(-2.45, gy, gz + 0.65), 0.0, Vector3(0.58, 1.12, 0.72), "building", true, "default", _bounds_root, true)
	_instantiate_glb(KK_DUNGEON + "pillar_decorated.glb", "GatePillar_R", Vector3(2.45, gy, gz + 0.65), 0.0, Vector3(0.58, 1.12, 0.72), "building", true, "default", _bounds_root, true)
	_instantiate_glb(KK_DUNGEON + "banner_blue.glb", "GateBanner_L", Vector3(-4.25, gy, gz + 0.58), 0.0, Vector3(0.68, 0.82, 0.68), "prop", true, "default", _bounds_root, true)
	_instantiate_glb(KK_DUNGEON + "banner_red.glb", "GateBanner_R", Vector3(4.25, gy, gz + 0.58), 0.0, Vector3(0.68, 0.82, 0.68), "prop", true, "default", _bounds_root, true)

	for tx in [-3.30, 3.30]:
		var tag := "L" if tx < 0.0 else "R"
		_instantiate_glb(KK_DUNGEON + "torch_lit.glb", "GateTorch_" + tag, Vector3(tx, gy, gz + 0.88), 0.0, Vector3(0.95, 1.05, 0.95), "prop", true, "default", _bounds_root, true)
		var omni := OmniLight3D.new()
		omni.name = "GateTorchLight_" + tag
		omni.position = Vector3(tx, gy + 1.35, gz + 1.12)
		omni.light_color = Color("#FFBA6E")
		omni.light_energy = 1.4
		omni.omni_range = 7.5
		omni.shadow_enabled = false
		omni.light_cull_mask = 3
		_bounds_root.add_child(omni)

	# Flanking West rampart walls (open East side x > 3.8 so rolling countryside & sky shine behind Manor & Windmill!)
	for wx in [-6.8, -10.8]:
		_instantiate_glb(KK_DUNGEON + "wall.glb", "NorthRampartWall_%.0f" % wx, Vector3(wx, gy, gz), 0.0, Vector3(1.0, 0.82, 1.0), "building", true, "default", _bounds_root, true)
	_instantiate_glb(KK_DUNGEON + "wall.glb", "NorthRearWall_W", Vector3(-14.2, gy, -16.45), 0.0, Vector3(1.0, 0.82, 1.0), "building", true, "default", _bounds_root, true)

	# Low 0.75m carved sandstone scenic overlook balustrade behind NE Manor & Windmill (z = -15.5, x in [4.2, 18.2])
	var stone_light := _make_textured_prop_mat(_paver_tex, Vector2(3.6, 0.5), Color("#ECE3D2"), 0.005)
	var stone_mid := _make_textured_prop_mat(_paver_tex, Vector2(0.85, 0.85), Color("#D9CEBA"), 0.005)
	var stone_trim := _make_textured_prop_mat(_sandstone_tex, Vector2(4.2, 0.5), Color("#DFD4C0"), 0.005)
	var ne_overlook := Node3D.new()
	ne_overlook.name = "TerraceBalustrade_NorthEastScenic"
	_bounds_root.add_child(ne_overlook)
	var ne_w := 14.0 # 18.2 - 4.2
	var ne_cx := 11.2
	_add_colored_box(ne_overlook, "NEScenicBalBase", Vector3(ne_w, 0.28, 0.42), Vector3(ne_cx, gy + 0.14, -15.5), Vector3.ZERO, stone_trim)
	_add_colored_box(ne_overlook, "NEScenicBalTop", Vector3(ne_w + 0.1, 0.14, 0.48), Vector3(ne_cx, gy + 0.68, -15.5), Vector3.ZERO, stone_light)
	for i in range(13):
		var bx := 4.6 + float(i) * 1.10
		_add_colored_box(ne_overlook, "NEScenicBaluster_%d" % i, Vector3(0.18, 0.34, 0.20), Vector3(bx, gy + 0.44, -15.5), Vector3.ZERO, stone_mid)
	_add_static_box_col(ne_overlook, Vector3(ne_w, 1.6, 0.55), Vector3(ne_cx, gy + 0.8, -15.5), Vector3.ZERO, "north_gate", "NEScenicOverlookCol", false, true)

	# Gate Wall Colliders (leaving 3.5m clear center gap x in [-1.75, +1.75] for NorthExitTrigger)
	_add_static_box_col(_bounds_root, Vector3(14.8, 4.5, 1.5), Vector3(-9.15, gy + 2.25, gz), Vector3.ZERO, "north_gate", "NorthGateWallCol_W", false, true)
	_add_static_box_col(_bounds_root, Vector3(16.8, 4.5, 1.5), Vector3(10.15, gy + 2.25, gz), Vector3.ZERO, "north_gate", "NorthGateWallCol_E", false, true)

	# West Perimeter Stone Wall along x = -16.0 (z in [-15.2, +14.2])
	for wz in [-13.5, -10.5, -7.5, -4.5, -1.5, 1.5, 4.5, 7.5, 10.5, 13.0]:
		var wy := gy if wz <= -8.8 else 0.0
		_instantiate_glb(KK_MED + "wall_straight.glb", "WestWallSeg_%.1f" % wz, Vector3(-16.0, wy, wz), 90.0, Vector3(1.55, 1.55, 1.25), "building", true, "default", _bounds_root, true)

	# East Lower Perimeter Wall along x = +17.8 (z in [-8.2, +10.8])
	for ez in [-6.5, -3.5, -0.5, 2.5, 5.5, 8.5, 10.4]:
		_instantiate_glb(KK_MED + "wall_straight.glb", "EastWallSeg_%.1f" % ez, Vector3(17.8, 0.0, ez), -90.0, Vector3(1.55, 1.45, 1.20), "building", true, "default", _bounds_root, true)

	# East Terrace Overlook Balustrade along x = +18.2 (z in [-15.5, -8.5], y = +0.60)
	var overlook := Node3D.new()
	overlook.name = "EastOverlookBalustrade"
	_bounds_root.add_child(overlook)
	_add_colored_box(overlook, "OverlookBalBase", Vector3(0.44, 0.30, 7.0), Vector3(18.2, gy + 0.15, -12.0), Vector3.ZERO, stone_trim)
	_add_colored_box(overlook, "OverlookBalTop", Vector3(0.50, 0.14, 7.1), Vector3(18.2, gy + 0.68, -12.0), Vector3.ZERO, stone_light)
	for i in range(6):
		var bz := -14.6 + float(i) * 1.05
		_add_colored_box(overlook, "OverlookBaluster_%d" % i, Vector3(0.20, 0.36, 0.18), Vector3(18.2, gy + 0.44, bz), Vector3.ZERO, stone_mid)

	# SW Courtyard South Stone Wall (z = +14.2, x in [-16.0, -4.8]) & SE Garden Hedge (z = +11.2, x in [+4.8, +17.8])
	for swx in [-14.2, -11.2, -8.2, -5.8]:
		_instantiate_glb(KK_MED + "wall_straight.glb", "SWSouthWall_%.1f" % swx, Vector3(swx, 0.0, 14.2), 0.0, Vector3(1.55, 1.35, 1.15), "building", true, "default", _bounds_root, true)
	for sex in [6.8, 10.8, 14.8]:
		_instantiate_glb(KK_TINY + "park_hedge_straight_long.glb", "SEGardenHedge_%.1f" % sex, Vector3(sex, 0.0, 11.2), 0.0, Vector3(1.0, 0.85, 0.62), "foliage", true, "tinytreats", _bounds_root, true)

	# South Welcome Avenue Flanking Low Stone Borders (x = ±4.8, open top so camera sightline is 100% clear!)
	for sz in [12.5, 15.5]:
		_instantiate_glb(KK_MED + "wall_straight.glb", "SouthAveWallW_%.1f" % sz, Vector3(-4.8, 0.0, sz), 90.0, Vector3(1.5, 1.2, 1.0), "building", true, "default", _bounds_root, true)
		_instantiate_glb(KK_MED + "wall_straight.glb", "SouthAveWallE_%.1f" % sz, Vector3(4.8, 0.0, sz), -90.0, Vector3(1.5, 1.2, 1.0), "building", true, "default", _bounds_root, true)
	for gx in [-4.75, 4.75]:
		_instantiate_glb(KK_DUNGEON + "pillar_decorated.glb", "SouthAvePost_%s" % ("W" if gx < 0.0 else "E"), Vector3(gx, 0.0, 17.4), 0.0, Vector3(0.65, 0.72, 0.65), "building", true, "default", _bounds_root, true)

	# Outer playable boundary colliders (exact match to ff9_plaza_whitebox.gd playable envelope)
	_add_static_box_col(_bounds_root, Vector3(1.0, 5.0, 32.0), Vector3(-16.0, 2.5, -0.5), Vector3.ZERO, "perimeter", "WestBoundCol", false, true)
	_add_static_box_col(_bounds_root, Vector3(1.0, 5.0, 22.0), Vector3(17.8, 2.5, 1.2), Vector3.ZERO, "perimeter", "EastBoundLowerCol", false, true)
	_add_static_box_col(_bounds_root, Vector3(1.0, 5.0, 8.0), Vector3(18.2, 2.5, -11.9), Vector3.ZERO, "perimeter", "EastBoundTerraceCol", false, true)
	_add_static_box_col(_bounds_root, Vector3(6.0, 5.0, 1.0), Vector3(0.0, 2.5, -16.8), Vector3.ZERO, "perimeter", "NorthExitBackstopCol", false, true)
	_add_static_box_col(_bounds_root, Vector3(11.6, 2.6, 0.8), Vector3(-10.4, 1.3, 14.2), Vector3.ZERO, "inn_courtyard", "SWCourtyardSouthBoundCol", false, true)
	_add_static_box_col(_bounds_root, Vector3(13.4, 2.6, 0.8), Vector3(11.3, 1.3, 11.2), Vector3.ZERO, "bakery", "SEGardenSouthBoundCol", false, true)
	_add_static_box_col(_bounds_root, Vector3(0.8, 2.6, 4.4), Vector3(-4.8, 1.3, 16.0), Vector3.ZERO, "south_arch", "SouthAveFlankCol_W", false, true)
	_add_static_box_col(_bounds_root, Vector3(0.8, 2.6, 7.2), Vector3(4.8, 1.3, 14.4), Vector3.ZERO, "south_arch", "SouthAveFlankCol_E", false, true)
	_add_static_box_col(_bounds_root, Vector3(10.6, 2.6, 1.0), Vector3(0.0, 1.3, 17.7), Vector3.ZERO, "south_arch", "SouthAveEndCol", false, true)

	# North Exit Trigger inside Stone Gatehouse
	north_exit_area = Area3D.new()
	north_exit_area.name = "NorthExitTrigger"
	north_exit_area.position = Vector3(0.0, 1.80, -14.9)
	var ex_col := CollisionShape3D.new()
	var ex_box := BoxShape3D.new()
	ex_box.size = Vector3(3.2, 2.4, 2.0)
	ex_col.shape = ex_box
	north_exit_area.add_child(ex_col)
	_bounds_root.add_child(north_exit_area)


# ---------------------------------------------------------------------------
# 3. Central Windbell Fountain (0.0, 0.0, 0.5) matching ff9_local_bg_anims.gd tiers
# ---------------------------------------------------------------------------
func _build_central_windbell_fountain() -> void:
	var f_root := Node3D.new()
	f_root.name = "CentralFountain"
	f_root.position = Vector3(0.0, 0.0, 0.5)
	_props_root.add_child(f_root)

	var stone_light := _make_toon_color_mat(Color("#E3DACB"))
	var stone_mid := _make_toon_color_mat(Color("#CEC3B2"))
	var stone_trim := _make_toon_color_mat(Color("#B8AC9A"))
	var curb_outer_mat := _make_textured_prop_mat(_sandstone_tex, Vector2(4.2, 0.32), Color("#DDD1BE"), 0.005)
	var curb_inner_mat := _make_textured_prop_mat(_sandstone_tex, Vector2(3.8, 0.45), Color("#EAE0D0"), 0.005)
	var brass_mat := _make_toon_color_mat(Color("#D8A64A"))
	var bell_mat := _make_toon_color_mat(Color("#F2D27A"))

	# Stepped carved sandstone 2-step fountain curb & basin floor matching ff9_local_bg_anims.gd LowerPool (y=0.805, r=1.92)
	_add_textured_cyl(f_root, "FountainCurbStep1", 2.52, 2.54, 0.10, 32, Vector3(0.0, 0.05, 0.0), curb_outer_mat)
	_add_textured_cyl(f_root, "FountainCurbStep2", 2.30, 2.32, 0.18, 32, Vector3(0.0, 0.14, 0.0), curb_inner_mat)
	_add_colored_cyl(f_root, "FountainLowerFloor", 1.98, 1.98, 0.24, 28, Vector3(0.0, 0.26, 0.0), Vector3.ZERO, stone_mid)

	var glb_fountain := _instantiate_glb(KK_TINY + "park_fountain.glb", "ParkFountainCore", Vector3(0.0, 0.12, 0.0), 0.0, Vector3.ONE * 1.04, "prop", true, "tinytreats", f_root, false)
	if glb_fountain != null:
		var old_water := _find_node_recursive(glb_fountain, "fountain_water")
		if old_water != null:
			old_water.visible = false
		var leaves := _find_node_recursive(glb_fountain, "fountain_leaves")
		if leaves != null:
			leaves.position.y += 0.26

	# Hollow carved stone coping ring around LowerPool (r_inner=1.93, r_outer=2.16, y=0.68..0.86 -> water at y=0.805 never floats or clips!)
	_add_annular_rim(f_root, "FountainLowerCopingRing", 1.93, 2.16, 0.18, 28, Vector3(0.0, 0.68, 0.0), stone_light)

	# Multi-tier sculpted column & upper stone bowls matching MidPool (y=1.995, r=1.10) and UpperPool (y=2.742, r=0.56)
	_add_colored_cyl(f_root, "FountainCenterPedestal", 0.40, 0.50, 1.12, 16, Vector3(0.0, 1.32, 0.0), Vector3.ZERO, stone_mid)
	_add_colored_cyl(f_root, "FountainMidBowlBase", 1.16, 0.56, 0.22, 24, Vector3(0.0, 1.84, 0.0), Vector3.ZERO, stone_mid)
	_add_annular_rim(f_root, "FountainMidRim", 1.10, 1.24, 0.12, 24, Vector3(0.0, 1.91, 0.0), stone_light)

	_add_colored_cyl(f_root, "FountainUpperPedestal", 0.24, 0.34, 0.66, 16, Vector3(0.0, 2.32, 0.0), Vector3.ZERO, stone_mid)
	_add_colored_cyl(f_root, "FountainUpperBowlBase", 0.64, 0.32, 0.18, 20, Vector3(0.0, 2.63, 0.0), Vector3.ZERO, stone_mid)
	_add_annular_rim(f_root, "FountainUpperRim", 0.56, 0.68, 0.10, 20, Vector3(0.0, 2.68, 0.0), stone_light)

	# Custom Brass Windbell Finial Spire (crest of Morningwind Town!)
	_add_colored_cyl(f_root, "WindbellSpirePost", 0.08, 0.18, 0.64, 12, Vector3(0.0, 3.04, 0.0), Vector3.ZERO, brass_mat)
	_add_colored_cyl(f_root, "WindbellFinialCone", 0.01, 0.14, 0.24, 12, Vector3(0.0, 3.48, 0.0), Vector3.ZERO, bell_mat)
	_add_annular_rim(f_root, "WindbellCrownRing", 0.28, 0.34, 0.06, 16, Vector3(0.0, 3.30, 0.0), brass_mat)
	for bi in range(4):
		var ang := deg_to_rad(float(bi) * 90.0 + 45.0)
		var bx := cos(ang) * 0.31
		var bz := sin(ang) * 0.31
		_add_colored_cyl(f_root, "WindbellTube_%d" % bi, 0.045, 0.055, 0.24, 10, Vector3(bx, 3.16, bz), Vector3.ZERO, bell_mat)

	_add_static_cyl_col(f_root, 1.88, 2.6, Vector3(0.0, 1.3, 0.0), "fountain", "FountainCol")
	anim_anchors["fountain_center"] = f_root.position


# ---------------------------------------------------------------------------
# 4. Town Buildings & Skyline Flanking Cottages
# ---------------------------------------------------------------------------
func _build_town_buildings() -> void:
	# 1. SW Morningwind Tavern (Building_Inn)
	var inn := _place_building(KK_HEX + "building_tavern_red.glb", "Building_Inn", Vector3(-12.6, 0.0, 3.2), 72.0, 3.9, "inn", "default")
	if inn != null:
		(anim_anchors["chimneys"] as Array).append({"name": "InnChimney", "pos": inn.position + Vector3(-1.1, 5.2, -0.6), "amount": 20})

	# 2. SE Bakery & Cafe (Building_Bakery) — keeps >= 1.5m clear around Mia (7.8, 0, 5.6) & right behind her shopfront!
	var bk := _place_building(KK_HEX + "building_market_yellow.glb", "Building_Bakery", Vector3(11.4, 0.0, 4.6), -55.0, 3.8, "bakery", "default")
	if bk != null:
		(anim_anchors["chimneys"] as Array).append({"name": "BakeryChimney", "pos": bk.position + Vector3(0.4, 3.6, -0.4), "amount": 18})

	# 3. NW Hawk's Blacksmith (Building_Blacksmith) on NW terrace, clear of West Stairs (-9.7, -10.0)
	var bs := _place_building(KK_HEX + "building_blacksmith_blue.glb", "Building_Blacksmith", Vector3(-13.4, 0.60, -12.4), 32.0, 3.6, "blacksmith", "default")
	if bs != null:
		(anim_anchors["chimneys"] as Array).append({"name": "BlacksmithRoofChimney", "pos": bs.position + Vector3(-0.6, 3.7, -0.4), "amount": 22})

	# 4. NE Terrace Mayor Manor (Building_MayorManor) — stylized blue timber house (~4.2m tall, clear East of North Gate)
	var mm := _place_building(KK_HEX + "building_home_A_blue.glb", "Building_MayorManor", Vector3(8.2, 0.60, -13.8), -8.0, 4.5, "mayor_manor", "default")
	if mm != null:
		(anim_anchors["chimneys"] as Array).append({"name": "ManorChimney", "pos": mm.position + Vector3(0.65, 4.1, -0.35), "amount": 16})

	# 5. NE Grand Windmill (Building_Windmill) — hide awkward built-in fan & mount crisp front 4-sail wooden+canvas rotor
	var wm := _place_building(KK_HEX + "building_windmill_red.glb", "Building_Windmill", Vector3(14.4, 0.60, -13.4), -16.0, 3.55, "windmill", "default")
	if wm != null:
		var orig_fan := _find_node_recursive(wm, "fan")
		if orig_fan != null:
			orig_fan.visible = false
		windmill_blades = _build_custom_windmill_rotor(wm)

	# 6. Skyline Flank Framing Cottages & Watchtower outside town walls (grounded cleanly on TerrainBuilder height)
	var outer_buildings := [
		{"path": KK_HEX + "building_home_B_red.glb", "name": "Building_WestCottage", "x": -19.8, "z": -3.5, "yaw": 84.0, "scale": 4.2},
		{"path": KK_HEX + "building_tower_A_yellow.glb", "name": "Building_EastWatchtower", "x": 21.5, "z": -7.0, "yaw": -75.0, "scale": 4.2},
		{"path": KK_HEX + "building_home_A_yellow.glb", "name": "Building_SWCottage", "x": -20.4, "z": 8.8, "yaw": 64.0, "scale": 4.1},
		{"path": KK_HEX + "building_home_A_green.glb", "name": "Building_SECottage", "x": 21.2, "z": 4.2, "yaw": -105.0, "scale": 4.1},
		{"path": KK_HEX + "building_home_B_blue.glb", "name": "Building_NWCottage", "x": -19.5, "z": -16.5, "yaw": 42.0, "scale": 4.0},
	]
	for ob in outer_buildings:
		var oy := TerrainBuilder.get_height_at(float(ob["x"]), float(ob["z"]), 0, _building_pads)
		_place_building(ob["path"], ob["name"], Vector3(float(ob["x"]), oy, float(ob["z"])), float(ob["yaw"]), float(ob["scale"]), "perimeter", "default", true)


func _place_building(glb_path: String, node_name: String, pos: Vector3, yaw_deg: float, uni_scale: float, semantic_id: String, tone: String, is_boundary: bool = false) -> Node3D:
	if not ResourceLoader.exists(glb_path):
		push_warning("[MorningwindTown3D] Missing building GLB: " + glb_path)
		return null
	var packed := ResourceLoader.load(glb_path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return null

	inst.name = node_name
	inst.position = pos
	inst.rotation_degrees.y = yaw_deg
	inst.scale = Vector3.ONE * uni_scale
	_buildings_root.add_child(inst)
	MaterialStylizer.stylize_node(inst, "building", true, tone)

	var aabb := _compute_mesh_aabb(inst)
	if aabb.size.y > 0.1:
		inst.position.y = pos.y - aabb.position.y * uni_scale
		# Attach collider in _buildings_root space oriented with building so scale=uni_scale doesn't distort BoxShape3D
		var col_sz := Vector3(maxf(aabb.size.x * uni_scale * 0.90, 1.2), maxf(aabb.size.y * uni_scale, 3.2), maxf(aabb.size.z * uni_scale * 0.90, 1.2))
		var local_c := aabb.position + aabb.size * 0.5
		var world_off := Vector3(local_c.x * uni_scale, col_sz.y * 0.5, local_c.z * uni_scale).rotated(Vector3.UP, deg_to_rad(yaw_deg))
		_add_static_box_col(_buildings_root, col_sz, Vector3(pos.x, pos.y, pos.z) + world_off, Vector3(0.0, yaw_deg, 0.0), semantic_id, node_name + "_Col", false, is_boundary)

	return inst


# ---------------------------------------------------------------------------
# 5. Courtyard, Bakery, Blacksmith Yard, & NE Terrace Props
# ---------------------------------------------------------------------------
func _build_courtyard_and_shop_props() -> void:
	# --- A. SW Morningwind Tavern Courtyard (west of x=-10.2 or south courtyard edge, keeping (-8.5, 0, 6.5) clear!) ---
	var pic1 := _place_prop(KK_TINY + "playground_picnic_table.glb", "InnPicnicTable_1", Vector3(-12.6, 0.0, 10.6), 14.0, 0.88, "inn_courtyard", "tinytreats", true)
	if pic1 != null:
		# Tabletop mugs & teapot nested inside table node so table collider covers them & zero floating top-level props!
		_instantiate_glb(KK_TINY + "picnic_teapot.glb", "InnTeapot", Vector3(-0.18, 0.72, 0.08), 25.0, Vector3.ONE * 0.42, "prop", true, "tinytreats", pic1, false)
		_instantiate_glb(KK_TINY + "picnic_mug.glb", "InnMug_1", Vector3(0.28, 0.72, -0.15), -15.0, Vector3.ONE * 0.36, "prop", true, "tinytreats", pic1, false)
		_instantiate_glb(KK_TINY + "picnic_mug.glb", "InnMug_2", Vector3(0.10, 0.72, 0.28), 75.0, Vector3.ONE * 0.36, "prop", true, "tinytreats", pic1, false)

	var pic2 := _place_prop(KK_TINY + "playground_picnic_table.glb", "InnPicnicTable_2", Vector3(-13.8, 0.0, 7.6), -12.0, 0.86, "inn_courtyard", "tinytreats", true)
	if pic2 != null:
		_instantiate_glb(KK_TINY + "picnic_mug.glb", "InnMug_3", Vector3(-0.20, 0.72, 0.12), 40.0, Vector3.ONE * 0.36, "prop", true, "tinytreats", pic2, false)

	_place_prop(KK_MED + "mod_barrel.glb", "InnBarrel_1", Vector3(-10.8, 0.0, 6.5), 18.0, 0.90, "inn_courtyard", "default", true)
	_place_prop(KK_MED + "mod_barrel.glb", "InnBarrel_2", Vector3(-11.4, 0.0, 7.3), -24.0, 0.86, "inn_courtyard", "default", true)
	_place_prop(KK_MED + "mod_crate.glb", "InnCrate_1", Vector3(-14.6, 0.0, 12.6), 12.0, 0.52, "inn_courtyard", "default", true)

	# Cozy overhead clothesline in SW Tavern Courtyard (strictly on far west side x<-11, high y=3.65m, zero camera sightline impact!)
	var cl_grp := Node3D.new()
	cl_grp.name = "InnCourtyardClothesline"
	_props_root.add_child(cl_grp)
	var wood_m := _make_toon_color_mat(Color("#7C5F47"))
	var rope_m := _make_toon_color_mat(Color("#8A7760"))
	var pole_a := Vector3(-12.6, 0.0, 5.4)
	var pole_b := Vector3(-14.8, 0.0, 13.0)
	_add_colored_cyl(cl_grp, "ClothesPole_A", 0.08, 0.10, 3.85, 8, pole_a + Vector3(0.0, 1.925, 0.0), Vector3.ZERO, wood_m)
	_add_colored_cyl(cl_grp, "ClothesPole_B", 0.08, 0.10, 3.85, 8, pole_b + Vector3(0.0, 1.925, 0.0), Vector3.ZERO, wood_m)
	_add_catenary_rope(cl_grp, "ClothesRope", pole_a + Vector3(0.0, 3.65, 0.0), pole_b + Vector3(0.0, 3.65, 0.0), 0.30, rope_m)
	_add_static_cyl_col(cl_grp, 0.22, 2.4, pole_a + Vector3(0.0, 1.2, 0.0), "clothesline", "ClothesPoleACol")
	_add_static_cyl_col(cl_grp, 0.22, 2.4, pole_b + Vector3(0.0, 1.2, 0.0), "clothesline", "ClothesPoleBCol")
	(anim_anchors["clotheslines"] as Array).append({
		"name": "InnCourtyardClothesline",
		"start": pole_a + Vector3(0.0, 3.65, 0.0),
		"end": pole_b + Vector3(0.0, 3.65, 0.0),
		"sag": 0.30,
	})

	# --- B. SE Bakery & Cafe Props (kept >= 1.50m clear of Mia (7.8, 0, 5.6), outside Building_Bakery, & baskets ON tabletop!) ---
	var bk_tbl := _place_prop(KK_TINY + "bakery_counter_table.glb", "BakeryCounterTable", Vector3(8.7, 0.0, 2.1), -35.0, 0.85, "bakery", "tinytreats", true)
	if bk_tbl != null:
		_place_on_tabletop(bk_tbl, KK_TINY + "bakery_basket_A.glb", "BakeryBasket_A", Vector3(-0.34, 1.00, 0.08), 20.0, 0.72, "tinytreats")
		_place_on_tabletop(bk_tbl, KK_TINY + "bakery_croissant.glb", "BakeryCroissant", Vector3(0.32, 1.00, 0.10), -18.0, 0.65, "tinytreats")
		_place_on_tabletop(bk_tbl, KK_TINY + "bakery_bread.glb", "BakeryBread", Vector3(0.10, 1.00, -0.24), 32.0, 0.65, "tinytreats")
	_place_prop(KK_TINY + "bakery_display_case_long.glb", "BakeryDisplayCase", Vector3(9.0, 0.0, 7.7), -55.0, 0.82, "bakery", "tinytreats", true)
	_place_prop(KK_TINY + "bakery_pastry_stand_A_decorated.glb", "BakeryPastryStand_A", Vector3(10.6, 0.0, 9.0), -55.0, 1.05, "bakery", "tinytreats", true)
	_place_prop(KK_TINY + "bakery_pastry_stand_B_decorated.glb", "BakeryPastryStand_B", Vector3(12.2, 0.0, 9.8), -68.0, 1.05, "bakery", "tinytreats", true)
	_place_prop(KK_TINY + "bakery_flour_sack_open.glb", "BakeryFlourSack", Vector3(7.5, 0.0, 2.9), -25.0, 1.20, "bakery", "tinytreats", true)
	_place_prop(KK_TINY + "bakery_table_round_A.glb", "BakeryCafeTable", Vector3(15.2, 0.0, 9.6), 0.0, 0.78, "bakery", "tinytreats", true)
	_place_prop(KK_TINY + "bakery_chair.glb", "BakeryCafeChair_L", Vector3(14.2, 0.0, 9.6), 88.0, 0.75, "bakery", "tinytreats", true)
	_place_prop(KK_TINY + "bakery_chair.glb", "BakeryCafeChair_R", Vector3(16.2, 0.0, 9.6), -88.0, 0.75, "bakery", "tinytreats", true)

	# --- C. NW Hawk's Blacksmith Yard (west of x=-11.2, leaving (-9.7, -5.5) -> (-8.5, 6.5) 100% open!) ---
	_build_outdoor_stone_forge(Vector3(-14.4, 0.0, -4.4))
	_build_blacksmith_water_trough(Vector3(-14.3, 0.0, -1.5))
	_place_prop(KK_TOOLS + "tool_anvil.glb", "SmithyAnvil", Vector3(-12.2, 0.0, -4.4), 35.0, 1.05, "smithy_props", "default", true)
	_place_prop(KK_MED + "mod_weaponrack.glb", "SmithyWeaponRack", Vector3(-15.0, 0.0, -7.2), 90.0, 1.35, "smithy_props", "default", true)
	_place_prop(KK_MED + "mod_cart.glb", "SmithyCart", Vector3(-12.8, 0.0, -7.2), 28.0, 0.85, "smithy_props", "default", true)
	_place_prop(KK_MED + "mod_barrel.glb", "SmithyBarrel", Vector3(-14.8, 0.0, -5.9), 15.0, 0.90, "smithy_props", "default", true)

	# --- D. NE Mayor Manor & Windmill Terrace Props (y=+0.60, separated >= 1.2m from doors & zero overlap!) ---
	_place_prop(KK_TINY + "plant_monstera_plant_large_potted.glb", "ManorMonstera_L", Vector3(5.4, 0.60, -12.6), 10.0, 0.42, "ne_terrace_props", "tinytreats", true)
	_place_prop(KK_TINY + "plant_monstera_plant_large_potted.glb", "ManorMonstera_R", Vector3(11.1, 0.60, -12.7), -18.0, 0.42, "ne_terrace_props", "tinytreats", true)
	_place_prop(KK_HEX + "hexprop_wheelbarrow.glb", "WindmillWheelbarrow", Vector3(16.8, 0.60, -11.6), -35.0, 2.6, "ne_terrace_props", "default", true)
	_place_prop(KK_HEX + "hexprop_barrel.glb", "WindmillGrainBarrel", Vector3(17.2, 0.60, -13.1), 12.0, 2.8, "ne_terrace_props", "default", true)
	_place_prop(KK_HEX + "hexprop_sack.glb", "WindmillGrainSack", Vector3(16.65, 0.60, -13.95), 24.0, 2.6, "ne_terrace_props", "default", true)


func _build_outdoor_stone_forge(pos: Vector3) -> void:
	var fg := Node3D.new()
	fg.name = "OutdoorStoneForge"
	fg.position = pos
	_props_root.add_child(fg)

	var st_dark := _make_toon_color_mat(Color("#7C746B"))
	var st_mid := _make_toon_color_mat(Color("#9A9086"))
	var st_top := _make_toon_color_mat(Color("#B6ACA0"))

	_add_colored_box(fg, "ForgeBase", Vector3(1.85, 1.10, 1.95), Vector3(0.0, 0.55, 0.0), Vector3.ZERO, st_mid)
	_add_colored_box(fg, "ForgeHearthBack", Vector3(0.60, 1.20, 1.85), Vector3(-0.60, 1.70, 0.0), Vector3.ZERO, st_dark)
	_add_colored_box(fg, "ForgeHearthSide_N", Vector3(1.75, 1.20, 0.38), Vector3(0.0, 1.70, -0.74), Vector3.ZERO, st_dark)
	_add_colored_box(fg, "ForgeHearthSide_S", Vector3(1.75, 1.20, 0.38), Vector3(0.0, 1.70, 0.74), Vector3.ZERO, st_dark)
	_add_colored_box(fg, "ForgeHood", Vector3(1.75, 0.95, 1.85), Vector3(-0.05, 2.75, 0.0), Vector3.ZERO, st_top)
	var ch := _add_colored_box(fg, "ForgeChimney", Vector3(0.95, 2.45, 0.95), Vector3(-0.35, 4.45, 0.0), Vector3.ZERO, st_mid)
	_add_colored_box(fg, "ForgeChimneyCap", Vector3(1.14, 0.20, 1.14), Vector3(-0.35, 5.75, 0.0), Vector3.ZERO, st_top)

	_add_static_box_col(fg, Vector3(2.15, 3.6, 2.15), Vector3(-0.15, 1.8, 0.0), Vector3.ZERO, "smithy_props", "OutdoorForgeCol")
	anim_anchors["forge_fire"] = pos + Vector3(0.35, 1.15, 0.0)
	(anim_anchors["chimneys"] as Array).append({"name": "YardForgeChimney", "pos": pos + ch.position + Vector3(0.0, 1.45, 0.0), "amount": 22})


func _build_blacksmith_water_trough(pos: Vector3) -> void:
	var tr := Node3D.new()
	tr.name = "SmithyWaterTrough"
	tr.position = pos
	_props_root.add_child(tr)

	var st_m := _make_toon_color_mat(Color("#B2A99D"))
	var st_in := _make_toon_color_mat(Color("#698B91"))
	_add_colored_box(tr, "TroughWall_W", Vector3(0.16, 0.78, 1.85), Vector3(-0.34, 0.39, 0.0), Vector3.ZERO, st_m)
	_add_colored_box(tr, "TroughWall_E", Vector3(0.16, 0.78, 1.85), Vector3(0.34, 0.39, 0.0), Vector3.ZERO, st_m)
	_add_colored_box(tr, "TroughWall_N", Vector3(0.84, 0.78, 0.16), Vector3(0.0, 0.39, -0.84), Vector3.ZERO, st_m)
	_add_colored_box(tr, "TroughWall_S", Vector3(0.84, 0.78, 0.16), Vector3(0.0, 0.39, 0.84), Vector3.ZERO, st_m)
	_add_colored_box(tr, "TroughBase", Vector3(0.84, 0.56, 1.85), Vector3(0.0, 0.28, 0.0), Vector3.ZERO, st_in)
	_add_static_box_col(tr, Vector3(0.90, 0.9, 1.90), Vector3(0.0, 0.45, 0.0), Vector3.ZERO, "smithy_props", "SmithyWaterTroughCol")
	anim_anchors["blacksmith_trough"] = {"pos": pos + Vector3(0.0, 0.69, 0.0), "size": Vector2(0.56, 1.52)}


# ---------------------------------------------------------------------------
# 6. Cozy Plaza Details: Benches, Lanterns, Planters, Inner Trees
# ---------------------------------------------------------------------------
func _build_plaza_details_and_trees() -> void:
	# Plaza Benches (strictly clear of walk routes & NPC clearances)
	_place_prop(KK_TINY + "park_bench.glb", "PlazaBench_NW", Vector3(-4.4, 0.0, -3.6), 22.0, 0.84, "bench", "tinytreats", true)
	_place_prop(KK_TINY + "park_bench.glb", "PlazaBench_East", Vector3(11.4, 0.0, -0.8), -90.0, 0.84, "bench", "tinytreats", true)
	_place_prop(KK_TINY + "park_bench.glb", "PlazaBench_OverlookNE", Vector3(17.1, 0.60, -13.6), -90.0, 0.82, "bench", "tinytreats", true)

	# Park Street Lanterns along corners & avenue flanks (never blocking center camera sightline!)
	var lantern_spots := [
		{"name": "Lantern_SouthAveW", "pos": Vector3(-4.35, 0.0, 10.6), "yaw": 90.0},
		{"name": "Lantern_SouthAveE", "pos": Vector3(4.35, 0.0, 10.6), "yaw": -90.0},
		{"name": "Lantern_SouthGateW", "pos": Vector3(-4.35, 0.0, 16.8), "yaw": 90.0},
		{"name": "Lantern_SouthGateE", "pos": Vector3(4.35, 0.0, 16.8), "yaw": -90.0},
		{"name": "Lantern_TerraceW", "pos": Vector3(-3.95, 0.60, -8.85), "yaw": 0.0},
		{"name": "Lantern_TerraceE", "pos": Vector3(3.95, 0.60, -8.85), "yaw": 0.0},
		{"name": "Lantern_InnCourtyard", "pos": Vector3(-5.05, 0.0, 10.2), "yaw": 90.0},
		{"name": "Lantern_BakeryGarden", "pos": Vector3(15.2, 0.0, 1.8), "yaw": -90.0},
	]
	for ls in lantern_spots:
		var lp: Vector3 = ls["pos"]
		var ln := _place_prop(KK_TINY + "park_street_lantern.glb", ls["name"], lp, float(ls["yaw"]), 0.78, "foreground_lamp", "tinytreats", true)
		if ln != null:
			var l_omni := OmniLight3D.new()
			l_omni.name = "WarmBulb"
			l_omni.position = Vector3(0.0, 2.8, 0.0)
			l_omni.light_color = Color("#FFD78C")
			l_omni.light_energy = 0.95
			l_omni.omni_range = 6.5
			l_omni.shadow_enabled = false
			l_omni.light_cull_mask = 3
			ln.add_child(l_omni)

	# Plaza Low Stone Planter Flowerbeds tucked cleanly near perimeter walls
	_build_flower_planter(Vector3(-6.2, 0.0, 13.0), "PlazaFlowerbed_SW")
	_build_flower_planter(Vector3(7.4, 0.0, 9.8), "PlazaFlowerbed_SE")

	# Flower accents tucked along walls & fountain edges (non-blocking)
	var flower_spots := [
		Vector3(-2.6, 0.0, -5.6), Vector3(2.6, 0.0, -5.6),
		Vector3(6.2, 0.0, 10.2), Vector3(9.4, 0.0, 10.2),
		Vector3(-6.8, 0.0, 10.2), Vector3(-9.6, 0.0, 13.2),
		Vector3(12.2, 0.60, -13.6), Vector3(13.2, 0.60, -13.6),
	]
	for fi in range(flower_spots.size()):
		var fpath := KK_TINY + ("park_flower_A.glb" if (fi % 2 == 0) else "park_flower_B.glb")
		_place_prop(fpath, "PlazaFlower_%d" % fi, flower_spots[fi], float((fi * 53) % 360), 1.45, "foliage", "tinytreats", false)

	# Stylized Inner Plaza Trees (outside all paths & camera sightlines!)
	var tree_defs := [
		{"name": "SW_OakTree", "path": KK_NATURE + "Tree_1_A_Color1.glb", "pos": Vector3(-5.6, 0.0, 5.2), "scale": 1.05, "r": 1.65, "tone": "default", "cyl": 0.56},
		{"name": "East_GardenTree", "path": KK_TINY + "park_tree_large.glb", "pos": Vector3(13.8, 0.0, 0.4), "scale": 0.88, "r": 1.45, "tone": "tinytreats", "cyl": 0.52},
		{"name": "NW_TerraceTree", "path": KK_NATURE + "Tree_2_A_Color1.glb", "pos": Vector3(-15.0, 0.60, -9.6), "scale": 0.98, "r": 1.35, "tone": "default", "cyl": 0.56},
	]
	for td in tree_defs:
		var tpos: Vector3 = td["pos"]
		var tr := _place_prop(td["path"], td["name"], tpos, 25.0, float(td["scale"]), "oak_tree", str(td["tone"]), true, float(td["cyl"]))
		if tr != null:
			(anim_anchors["trees"] as Array).append({"name": td["name"], "pos": tpos, "canopy_radius": float(td["r"])})


func _build_flower_planter(pos: Vector3, node_name: String) -> void:
	var grp := Node3D.new()
	grp.name = node_name
	grp.position = pos
	_props_root.add_child(grp)

	var stone_m := _make_toon_color_mat(Color("#C9C0B2"))
	var cap_m := _make_toon_color_mat(Color("#DED5C7"))
	_add_colored_box(grp, "PlanterBody", Vector3(1.80, 0.58, 0.72), Vector3(0.0, 0.29, 0.0), Vector3.ZERO, stone_m)
	_add_colored_box(grp, "PlanterRim", Vector3(1.90, 0.12, 0.82), Vector3(0.0, 0.62, 0.0), Vector3.ZERO, cap_m)
	_instantiate_glb(KK_NATURE + "Bush_3_A_Color1.glb", "PlanterBush_L", Vector3(-0.42, 0.62, 0.0), 15.0, Vector3.ONE * 0.65, "foliage", true, "default", grp, false)
	_instantiate_glb(KK_NATURE + "Bush_3_A_Color1.glb", "PlanterBush_R", Vector3(0.42, 0.62, 0.0), -25.0, Vector3.ONE * 0.62, "foliage", true, "default", grp, false)
	_add_static_box_col(grp, Vector3(1.90, 1.15, 0.84), Vector3(0.0, 0.58, 0.0), Vector3.ZERO, "foreground_lamp", node_name + "_Col")


# ---------------------------------------------------------------------------
# 7. Outer Rolling Countryside (Terrain3D + GrassFieldManager + Outer Groves)
# ---------------------------------------------------------------------------
func _build_outer_countryside(follow_cam: Camera3D) -> void:
	var t_res := TerrainBuilder.build_terrain(self, 0, follow_cam, _building_pads)
	set_meta("terrain_data", t_res)

	if not bool(t_res.get("using_terrain3d", false)):
		var ground_body := StaticBody3D.new()
		ground_body.name = "FallbackCountrysideCol"
		_ground_root.add_child(ground_body)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(220.0, 1.0, 220.0)
		cs.shape = bs
		cs.position = Vector3(0.0, -0.52, 0.0)
		ground_body.add_child(cs)

	var outer_trees := [
		{"p": KK_NATURE + "Tree_1_A_Color1.glb", "x": -18.5, "z": -19.5, "s": 1.25},
		{"p": KK_NATURE + "Tree_3_A_Color1.glb", "x": -10.5, "z": -20.5, "s": 1.20},
		{"p": KK_NATURE + "Tree_2_A_Color1.glb", "x": -5.8, "z": -22.5, "s": 1.28},
		{"p": KK_NATURE + "Tree_4_A_Color1.glb", "x": 5.8, "z": -22.0, "s": 1.22},
		{"p": KK_NATURE + "Tree_1_A_Color1.glb", "x": 11.5, "z": -20.0, "s": 1.25},
		{"p": KK_NATURE + "Tree_3_A_Color1.glb", "x": 18.8, "z": -18.8, "s": 1.22},
		{"p": KK_NATURE + "Tree_2_A_Color1.glb", "x": 22.8, "z": -13.5, "s": 1.25},
		{"p": KK_NATURE + "Tree_1_A_Color1.glb", "x": 22.5, "z": 10.5, "s": 1.28},
		{"p": KK_NATURE + "Tree_4_A_Color1.glb", "x": 14.5, "z": 16.5, "s": 1.20},
		{"p": KK_NATURE + "Tree_3_A_Color1.glb", "x": -13.5, "z": 17.5, "s": 1.18},
		{"p": KK_NATURE + "Tree_2_A_Color1.glb", "x": -21.8, "z": 2.5, "s": 1.28},
		{"p": KK_NATURE + "Tree_1_A_Color1.glb", "x": -23.5, "z": -10.5, "s": 1.32},
		{"p": KK_NATURE + "Tree_4_A_Color1.glb", "x": -28.0, "z": -26.0, "s": 1.40},
		{"p": KK_NATURE + "Tree_1_A_Color1.glb", "x": 28.0, "z": -26.0, "s": 1.40},
		{"p": KK_NATURE + "Tree_2_A_Color1.glb", "x": -28.0, "z": 24.0, "s": 1.35},
		{"p": KK_NATURE + "Tree_3_A_Color1.glb", "x": 28.0, "z": 24.0, "s": 1.35},
		{"p": KK_NATURE + "Tree_1_A_Color1.glb", "x": -7.2, "z": 22.5, "s": 1.15},
		{"p": KK_NATURE + "Tree_3_A_Color1.glb", "x": 7.2, "z": 22.5, "s": 1.15},
	]
	for i in range(outer_trees.size()):
		var ot: Dictionary = outer_trees[i]
		var tx := float(ot["x"])
		var tz := float(ot["z"])
		var ty := TerrainBuilder.get_height_at(tx, tz, 0, _building_pads)
		var sc := float(ot["s"])
		_place_prop(ot["p"], "CountryTree_%d" % i, Vector3(tx, ty - 0.04, tz), float((i * 57) % 360), sc, "perimeter", "default", true, 0.58 * sc, true)
		_grass_exclusions.append({"pos2": Vector2(tx, tz), "radius": 1.0})

	var outer_rocks := [
		{"p": KK_NATURE + "Rock_3_A_Color1.glb", "x": -18.2, "z": 14.5, "s": 1.45},
		{"p": KK_NATURE + "Rock_1_A_Color1.glb", "x": 19.5, "z": 12.0, "s": 1.60},
		{"p": KK_NATURE + "Rock_3_A_Color1.glb", "x": -8.5, "z": -18.2, "s": 1.40},
		{"p": KK_NATURE + "Rock_1_A_Color1.glb", "x": 8.5, "z": -18.2, "s": 1.45},
		{"p": KK_NATURE + "Bush_3_A_Color1.glb", "x": -6.2, "z": 16.4, "s": 1.15},
		{"p": KK_NATURE + "Bush_3_A_Color1.glb", "x": 6.4, "z": 15.8, "s": 1.15},
		{"p": KK_NATURE + "Bush_3_A_Color1.glb", "x": -17.6, "z": -17.5, "s": 1.25},
		{"p": KK_NATURE + "Bush_3_A_Color1.glb", "x": 19.8, "z": -15.5, "s": 1.20},
	]
	for j in range(outer_rocks.size()):
		var rk: Dictionary = outer_rocks[j]
		var rx := float(rk["x"])
		var rz := float(rk["z"])
		var ry := TerrainBuilder.get_height_at(rx, rz, 0, _building_pads)
		var rs := float(rk["s"])
		var sem := "foliage" if "Bush" in String(rk["p"]) else "prop"
		_place_prop(rk["p"], "CountryAccent_%d" % j, Vector3(rx, ry - 0.02, rz), float((j * 73) % 360), rs, "perimeter", "default", true, 0.55 * rs, true, sem)

	_grass_mgr = GrassFieldManager.new()
	_grass_mgr.name = "GrassFieldManager"
	add_child(_grass_mgr)

	_grass_mgr.populate_grass(
		0,
		t_res["textures"],
		t_res["splat_tex"],
		_building_pads,
		_grass_exclusions,
		44.0,
		0.48,
		1.0
	)
	_trim_town_footprint_grass()


func _is_inside_town_footprint(x: float, z: float) -> bool:
	# Main town rectangle + North Terrace + SW Courtyard + SE Garden
	if x >= -16.9 and x <= 19.1 and z >= -16.0 and z <= 11.6:
		return true
	if x >= -16.9 and x <= -4.6 and z >= 11.4 and z <= 14.6:
		return true
	# South Welcome Avenue & North Gate country road
	if absf(x) <= 5.4 and z >= 11.4 and z <= 18.6:
		return true
	if absf(x) <= 2.6 and z >= -35.0 and z <= -15.0:
		return true
	# Outer cottages
	for c_pos in [
		Vector2(-19.8, -3.5), Vector2(21.5, -7.0),
		Vector2(-20.4, 8.8), Vector2(21.2, 4.2), Vector2(-19.5, -16.5),
	]:
		if Vector2(x, z).distance_to(c_pos) < 4.2:
			return true
	return false


func _trim_town_footprint_grass() -> void:
	if _grass_mgr == null:
		return
	var total := 0
	for ch in _grass_mgr.get_children():
		if ch is MultiMeshInstance3D:
			var mmi := ch as MultiMeshInstance3D
			var mm := mmi.multimesh
			if mm == null:
				continue
			var kept: Array[Transform3D] = []
			for i in range(mm.instance_count):
				var xf := mm.get_instance_transform(i)
				if _is_inside_town_footprint(xf.origin.x, xf.origin.z):
					continue
				kept.append(xf)
			mm.instance_count = kept.size()
			for j in range(kept.size()):
				mm.set_instance_transform(j, kept[j])
			total += kept.size()
	set_meta("grass_tufts", total)


func set_tracked_grass_actors(actors: Array[Node3D]) -> void:
	if _grass_mgr != null:
		_grass_mgr.set_tracked_actors(actors)


# ---------------------------------------------------------------------------
# Helpers: GLB Instantiation, AABB Snapping, Colliders & Stylized Textures
# ---------------------------------------------------------------------------
func _instantiate_glb(glb_path: String, node_name: String, pos: Vector3, yaw_deg: float, scl: Vector3, preset: String, add_outline: bool, tone: String, parent: Node3D, snap_to_pos_y: bool) -> Node3D:
	if not ResourceLoader.exists(glb_path):
		push_warning("[MorningwindTown3D] Missing GLB: " + glb_path)
		return null
	var packed := ResourceLoader.load(glb_path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return null
	inst.name = node_name
	inst.position = pos
	inst.rotation_degrees.y = yaw_deg
	inst.scale = scl
	parent.add_child(inst)
	MaterialStylizer.stylize_node(inst, preset, add_outline, tone)
	if snap_to_pos_y:
		var aabb := _compute_mesh_aabb(inst)
		if aabb.size.y > 0.02:
			inst.position.y = pos.y - aabb.position.y * scl.y
	return inst


func _place_prop(glb_path: String, node_name: String, pos: Vector3, yaw_deg: float, uni_scale: float, semantic_id: String, tone: String, add_col: bool, cyl_radius_override: float = -1.0, is_boundary: bool = false, preset_override: String = "prop") -> Node3D:
	var inst := _instantiate_glb(glb_path, node_name, pos, yaw_deg, Vector3.ONE * uni_scale, preset_override, true, tone, _props_root, true)
	if inst == null:
		return null
	if add_col:
		var aabb := _compute_mesh_aabb(inst)
		if cyl_radius_override > 0.05:
			var h := maxf(aabb.size.y * uni_scale, 2.0)
			_add_static_cyl_col(_props_root, cyl_radius_override, h, Vector3(pos.x, pos.y + h * 0.5, pos.z), semantic_id, node_name + "_Col", is_boundary)
		elif aabb.size.y > 0.05:
			var col_sz := Vector3(maxf(aabb.size.x * uni_scale * 0.90, 0.35), maxf(aabb.size.y * uni_scale, 0.8), maxf(aabb.size.z * uni_scale * 0.90, 0.35))
			var local_c := aabb.position + aabb.size * 0.5
			var world_off := Vector3(local_c.x * uni_scale, col_sz.y * 0.5, local_c.z * uni_scale).rotated(Vector3.UP, deg_to_rad(yaw_deg))
			_add_static_box_col(_props_root, col_sz, Vector3(pos.x, pos.y, pos.z) + world_off, Vector3(0.0, yaw_deg, 0.0), semantic_id, node_name + "_Col", false, is_boundary)
	return inst


func _add_textured_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_textured_cyl(parent: Node3D, node_name: String, rt: float, rb: float, h: float, segs: int, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = rt
	cm.bottom_radius = rb
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_colored_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, rot_deg: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_colored_cyl(parent: Node3D, node_name: String, rt: float, rb: float, h: float, segs: int, pos: Vector3, rot_deg: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = rt
	cm.bottom_radius = rb
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_annular_rim(parent: Node3D, node_name: String, r_in: float, r_out: float, height: float, segs: int, base_pos: Vector3, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segs):
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var c0 := cos(a0); var s0 := sin(a0)
		var c1 := cos(a1); var s1 := sin(a1)

		var b_i0 := Vector3(c0 * r_in, 0.0, s0 * r_in)
		var b_i1 := Vector3(c1 * r_in, 0.0, s1 * r_in)
		var b_o0 := Vector3(c0 * r_out, 0.0, s0 * r_out)
		var b_o1 := Vector3(c1 * r_out, 0.0, s1 * r_out)

		var t_i0 := Vector3(c0 * r_in, height, s0 * r_in)
		var t_i1 := Vector3(c1 * r_in, height, s1 * r_in)
		var t_o0 := Vector3(c0 * r_out, height, s0 * r_out)
		var t_o1 := Vector3(c1 * r_out, height, s1 * r_out)

		_quad(st, t_i0, t_o0, t_o1, t_i1)
		_quad(st, b_o0, b_o1, t_o1, t_o0)
		_quad(st, b_i1, b_i0, t_i0, t_i1)
		_quad(st, b_o0, b_i0, b_i1, b_o1)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.position = base_pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_catenary_rope(parent: Node3D, rope_name: String, p_a: Vector3, p_b: Vector3, sag: float, mat: Material) -> void:
	var segs := 12
	var r := 0.022
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segs):
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var pt0 := p_a.lerp(p_b, t0)
		var pt1 := p_a.lerp(p_b, t1)
		pt0.y -= 4.0 * sag * t0 * (1.0 - t0)
		pt1.y -= 4.0 * sag * t1 * (1.0 - t1)
		var seg_dir := (pt1 - pt0).normalized()
		var side := seg_dir.cross(Vector3.UP)
		if side.length_squared() < 0.001:
			side = Vector3.RIGHT
		side = side.normalized() * r
		var up := Vector3.UP * r
		_quad(st, pt0 - side, pt1 - side, pt1 + side, pt0 + side)
		_quad(st, pt0 - up, pt1 - up, pt1 + up, pt0 + up)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = rope_name
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.set_uv(Vector2(0, 0)); st.add_vertex(a)
	st.set_uv(Vector2(1, 0)); st.add_vertex(b)
	st.set_uv(Vector2(1, 1)); st.add_vertex(c)
	st.set_uv(Vector2(0, 0)); st.add_vertex(a)
	st.set_uv(Vector2(1, 1)); st.add_vertex(c)
	st.set_uv(Vector2(0, 1)); st.add_vertex(d)


func _add_static_box_col(parent: Node3D, size: Vector3, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, semantic_id: String = "obstacle", col_name: String = "", is_walkable: bool = false, is_boundary: bool = false) -> StaticBody3D:
	var sb := StaticBody3D.new()
	if not col_name.is_empty():
		sb.name = col_name
	sb.position = pos
	sb.rotation_degrees = rot_deg
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	parent.add_child(sb)

	sb.set_meta("audit_kind", "walkable" if is_walkable else "obstacle")
	sb.set_meta("audit_shape", "box")
	sb.set_meta("audit_size", size)
	sb.set_meta("audit_semantic", semantic_id)
	sb.set_meta("audit_boundary", is_boundary)
	if is_walkable:
		registered_walkables.append({"node": sb, "shape": "box", "size": size, "semantic_id": semantic_id})
	else:
		registered_obstacles.append({"node": sb, "shape": "box", "size": size, "semantic_id": semantic_id, "is_boundary": is_boundary})
	return sb


func _add_static_cyl_col(parent: Node3D, radius: float, height: float, pos: Vector3, semantic_id: String = "obstacle", col_name: String = "", is_boundary: bool = false) -> StaticBody3D:
	var sb := StaticBody3D.new()
	if not col_name.is_empty():
		sb.name = col_name
	sb.position = pos
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = radius
	cy.height = height
	cs.shape = cy
	sb.add_child(cs)
	parent.add_child(sb)

	sb.set_meta("audit_kind", "obstacle")
	sb.set_meta("audit_shape", "cylinder")
	sb.set_meta("audit_radius", radius)
	sb.set_meta("audit_height", height)
	sb.set_meta("audit_semantic", semantic_id)
	sb.set_meta("audit_boundary", is_boundary)
	registered_obstacles.append({"node": sb, "shape": "cylinder", "radius": radius, "height": height, "semantic_id": semantic_id, "is_boundary": is_boundary})
	return sb


func _add_smooth_ramp_col(parent: Node3D, ramp_name: String, min_x: float, max_x: float, z_low: float, y_low: float, z_high: float, y_high: float, z_flat_end: float = -9999.0) -> void:
	var z_top_back := z_high if z_flat_end < -9000.0 else z_flat_end
	var pts := PackedVector3Array([
		Vector3(min_x, y_low, z_low), Vector3(max_x, y_low, z_low),
		Vector3(min_x, y_high, z_high), Vector3(max_x, y_high, z_high),
		Vector3(min_x, y_high, z_top_back), Vector3(max_x, y_high, z_top_back),
		Vector3(min_x, y_low, z_top_back), Vector3(max_x, y_low, z_top_back),
	])
	var ramp_shape := ConvexPolygonShape3D.new()
	ramp_shape.points = pts
	var ramp_sb := StaticBody3D.new()
	ramp_sb.name = ramp_name
	var ramp_cs := CollisionShape3D.new()
	ramp_cs.shape = ramp_shape
	ramp_sb.add_child(ramp_cs)
	parent.add_child(ramp_sb)
	registered_walkables.append({
		"node": ramp_sb,
		"shape": "ramp",
		"min_x": min_x,
		"max_x": max_x,
		"z_low": z_low,
		"z_high": z_high,
		"y_low": y_low,
		"y_high": y_high,
		"semantic_id": "terrace_stairs"
	})


func _ensure_procedural_textures() -> void:
	if _cobble_tex == null:
		_cobble_tex = _gen_warm_cobble_tex()
	if _sandstone_tex == null:
		_sandstone_tex = SceneEnvironmentHelper.create_sandstone_brick_texture()
	if _paver_tex == null:
		_paver_tex = _gen_warm_paver_tex()


func _gen_warm_cobble_tex() -> ImageTexture:
	var sz := 512
	var img := Image.create(sz, sz, true, Image.FORMAT_RGBA8)
	var tones := [Color("#D4C4AB"), Color("#C9B79C"), Color("#DDD0BA"), Color("#C2AF93")]
	var mortar := Color("#9A8B76")
	var rows := 8
	var cols := 8
	var rh := sz / rows
	var cw := sz / cols
	for y in range(sz):
		var r := y / rh
		var offset := (cw / 2) if (r % 2 == 1) else 0
		var in_y := y % rh
		for x in range(sz):
			var lx := (x + offset) % sz
			var c := lx / cw
			var in_x := lx % cw
			var edge_dist := mini(mini(in_x, cw - in_x), mini(in_y, rh - in_y))
			if edge_dist < 3:
				img.set_pixel(x, y, mortar)
			else:
				var idx := (r * 13 + c * 7) % tones.size()
				var h := float(((x * 73856093) ^ (y * 19349663)) & 1023) / 1023.0
				var grain := (h - 0.5) * 0.05
				var col: Color = tones[idx]
				col = Color(clampf(col.r + grain, 0.0, 1.0), clampf(col.g + grain, 0.0, 1.0), clampf(col.b + grain, 0.0, 1.0))
				if edge_dist < 6:
					col = col.lerp(mortar, 0.20)
				img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _gen_warm_paver_tex() -> ImageTexture:
	var sz := 256
	var img := Image.create(sz, sz, true, Image.FORMAT_RGBA8)
	var base := Color("#E2D5BE")
	var alt1 := Color("#D8C8AF")
	var alt2 := Color("#EAE0CD")
	var seam := Color("#AE9E87")
	var rows := 4
	var cols := 4
	var rh := sz / rows
	var cw := sz / cols
	for y in range(sz):
		var r := y / rh
		var in_y := y % rh
		for x in range(sz):
			var c := x / cw
			var in_x := x % cw
			var ed := mini(mini(in_x, cw - in_x), mini(in_y, rh - in_y))
			if ed < 2:
				img.set_pixel(x, y, seam)
			else:
				var pick := (r * 5 + c * 9) % 3
				var col := base if pick == 0 else (alt1 if pick == 1 else alt2)
				img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _make_textured_ground_mat(tex: Texture2D, uv_sc: Vector2, tint: Color) -> ShaderMaterial:
	var sh := load(MaterialStylizer.TOON_SHADER_PATH) as Shader
	var mat := ShaderMaterial.new()
	mat.shader = sh
	if tex != null:
		mat.set_shader_parameter("albedo_tex", tex)
	mat.set_shader_parameter("albedo_color", tint)
	mat.set_shader_parameter("roughness_val", 0.94)
	mat.set_shader_parameter("specular_val", 0.06)
	mat.set_shader_parameter("sat_adjust", 1.02)
	mat.set_shader_parameter("val_adjust", 1.0)
	mat.set_shader_parameter("use_three_band", false)
	mat.set_shader_parameter("shadow_min_brightness", 0.62)
	mat.set_shader_parameter("shadow_tint", Color("#6E6278"))
	mat.set_shader_parameter("rim_intensity", 0.04)
	mat.set_shader_parameter("uv_scale", uv_sc)
	return mat


func _make_textured_prop_mat(tex: Texture2D, uv_sc: Vector2, tint: Color, outline_w: float = 0.0) -> ShaderMaterial:
	var mat := _make_textured_ground_mat(tex, uv_sc, tint)
	mat.set_shader_parameter("rim_intensity", 0.12)
	if outline_w > 0.0005:
		var out_sh := load(MaterialStylizer.OUTLINE_SHADER_PATH) as Shader
		if out_sh != null:
			var omat := ShaderMaterial.new()
			omat.shader = out_sh
			omat.set_shader_parameter("outline_color", Color("#2A1E1B"))
			omat.set_shader_parameter("outline_width", outline_w)
			mat.next_pass = omat
	return mat


func _place_on_tabletop(table_node: Node3D, glb_path: String, node_name: String, local_pos: Vector3, yaw_deg: float, local_scale: float, tone: String) -> Node3D:
	var item := _instantiate_glb(glb_path, node_name, local_pos, yaw_deg, Vector3.ONE * local_scale, "prop", true, tone, table_node, false)
	if item != null:
		var aabb := _compute_mesh_aabb(item)
		if aabb.size.y > 0.01:
			item.position.y = local_pos.y - aabb.position.y * local_scale
	return item


func _build_custom_windmill_rotor(wm: Node3D) -> Node3D:
	var rotor := Node3D.new()
	rotor.name = "WindmillBlades"
	rotor.position = Vector3(0.0, 0.957, 0.365)
	wm.add_child(rotor)

	var wood_dark := _make_toon_color_mat(Color("#5C3A24"), 0.004)
	var wood_rib := _make_toon_color_mat(Color("#7C4E30"), 0.003)
	var sail_linen := _make_toon_color_mat(Color("#F6ECD7"), 0.004)
	var brass_cap := _make_toon_color_mat(Color("#D8A64A"), 0.003)

	_add_colored_cyl(rotor, "RotorHub", 0.052, 0.052, 0.08, 12, Vector3(0.0, 0.0, 0.0), Vector3(90.0, 0.0, 0.0), wood_dark)
	_add_colored_cyl(rotor, "RotorBrassCap", 0.030, 0.036, 0.035, 10, Vector3(0.0, 0.0, 0.045), Vector3(90.0, 0.0, 0.0), brass_cap)

	for bi in range(4):
		var arm := Node3D.new()
		arm.name = "SailArm_%d" % bi
		arm.rotation_degrees.z = float(bi) * 90.0 + 18.0
		rotor.add_child(arm)

		_add_colored_box(arm, "Spar_%d" % bi, Vector3(0.022, 0.42, 0.022), Vector3(0.0, 0.22, 0.0), Vector3.ZERO, wood_dark)
		for ri in range(3):
			var ry := 0.16 + float(ri) * 0.115
			_add_colored_box(arm, "Rib_%d_%d" % [bi, ri], Vector3(0.115, 0.014, 0.014), Vector3(0.045, ry, 0.0), Vector3.ZERO, wood_rib)
		_add_colored_box(arm, "SailCanvas_%d" % bi, Vector3(0.105, 0.27, 0.008), Vector3(0.052, 0.275, 0.009), Vector3(0.0, 8.0, 0.0), sail_linen)

	return rotor


func _make_toon_color_mat(albedo_col: Color, outline_w: float = 0.006) -> Material:
	var sh := load(MaterialStylizer.TOON_SHADER_PATH) as Shader
	var out_sh := load(MaterialStylizer.OUTLINE_SHADER_PATH) as Shader
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("albedo_color", albedo_col)
	mat.set_shader_parameter("roughness_val", 0.92)
	mat.set_shader_parameter("specular_val", 0.08)
	mat.set_shader_parameter("sat_adjust", 1.02)
	mat.set_shader_parameter("val_adjust", 1.0)
	mat.set_shader_parameter("use_three_band", false)
	mat.set_shader_parameter("shadow_min_brightness", 0.58)
	mat.set_shader_parameter("shadow_tint", Color("#6E6278"))
	mat.set_shader_parameter("rim_intensity", 0.14)
	if out_sh != null and outline_w > 0.0005:
		var omat := ShaderMaterial.new()
		omat.shader = out_sh
		omat.set_shader_parameter("outline_color", Color("#2A1E1B"))
		omat.set_shader_parameter("outline_width", outline_w)
		mat.next_pass = omat
	return mat


func _set_layer_recursive(node: Node, mask: int) -> void:
	if node is VisualInstance3D and not (node is MultiMeshInstance3D):
		(node as VisualInstance3D).layers = mask
	for ch in node.get_children():
		_set_layer_recursive(ch, mask)


func _find_node_recursive(root: Node, target_name: String) -> Node3D:
	if root.name.to_lower().contains(target_name.to_lower()) and root is Node3D:
		return root as Node3D
	for ch in root.get_children():
		var found := _find_node_recursive(ch, target_name)
		if found != null:
			return found
	return null


func _compute_mesh_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var has_any := false
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				var aabb := mi.mesh.get_aabb()
				var xf := Transform3D.IDENTITY
				var p: Node = mi
				while p != null and p != root:
					if p is Node3D:
						xf = (p as Node3D).transform * xf
					p = p.get_parent()
				for i in range(8):
					var pt := xf * aabb.get_endpoint(i)
					if not has_any:
						result = AABB(pt, Vector3.ZERO)
						has_any = true
					else:
						result = result.expand(pt)
		for c in cur.get_children():
			stack.append(c)
	return result
