extends RefCounted

## Core Tiered Terrain City Geometry Helper (Tier 1..3 decks, Twin Gatehouses, XC2 Bridges, Parkour & Treasure Chests).
## Owned by `TieredTerrainBuilder` (`res://core/world/tiered_terrain_builder.gd`).
## NOTE: Intentionally omits `class_name` to prevent cyclic preloads.

var _tb: Node = null
var _r42_soft_plaza_mat: ShaderMaterial = null
var _r42_fountain_water_mat: ShaderMaterial = null
var _r42_pier_wood_mat: ShaderMaterial = null


func _init(tb: Node = null) -> void:
	_tb = tb


func _build_tier3_summit_crown() -> void:
	var g: Node3D = _tb._make_group("Tier3_SummitCrown")

	# Core circular pad under windbell_chapel & central crown (r = 0..14.0m, Y = 24.0m, strictly clear below +24.03m InteriorFloorSlab)
	_tb._mats.add_annulus_sector(g, "Crown_Deck_Core", _tb.CROWN_Y, 0.0, 14.00, 6.20, 0.0, 360.0, 48, "plaza_flagstone", 3.8, Color(1.03, 1.01, 0.96), true, _tb.LAYER_WALKABLE, false)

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
		_tb._mats.add_annulus_sector(g, "Crown_Deck_" + str(wa[6]), _tb.CROWN_Y + float(wa[3]), 14.04, float(wa[2]), float(wa[4]), a0, a1, segs, str(wa[5]), 3.8, wa[7] as Color, true, _tb.LAYER_WALKABLE, false)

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
		_tb._add_curved_retaining_wall_arc(g, "CrownRetain_%d" % ci, _tb.UPPER_Y - 0.06, _tb.CROWN_Y - 0.06, 28.98, 0.82, a0, a1, int(ca[2]), "stone_foundation", true)
		var bal_y: float = _tb.CROWN_Y + (0.025 if (ci == 0 or ci == 3) else 0.0)
		_tb._add_curbed_balustrade_arc(g, "CrownBal_%d" % ci, bal_y, 28.16, a0, a1, int(ca[2]), 1.05)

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
		var vn: Node3D = Tree3DLibrary.add_3d_cliff_vine(g, _tb._mats, str(cvs[0]), _tb._polar_v3(29.46, vang, _tb.CROWN_Y - 0.35), Vector3(1.0, 0.95, 1.0), 90.0 - vang)
		_tb._upgrade_foliage_to_r29_low_sway(vn)

	# 3 Crown Stairs (+18m -> +24m r=28.42m, 18 steps; CrownStair_S starts at r=40.00m so heroes stand clear of newel post)
	var crown_stairs: Array = [
		["CrownStair_S",   90.0, 6.8, 18, 40.00],
		["CrownStair_W", -162.0, 5.0, 18, 40.80],
		["CrownStair_E",  -18.0, 5.0, 18, 40.80],
	]
	for ss in crown_stairs:
		var sa: Array = ss as Array
		var sname: String = str(sa[0])
		var sang: float = float(sa[1])
		var sw: float = float(sa[2])
		var r_bot: float = float(sa[4])
		var p_bot: Vector3 = _tb._polar_v3(r_bot, sang, _tb.UPPER_Y + 0.022)
		var p_top: Vector3 = _tb._polar_v3(28.42, sang, _tb.CROWN_Y - 0.04)
		_tb._mats.add_stair_flight(g, sname, p_bot, p_top, sw, int(sa[3]), "plaza_flagstone", "stone_foundation", 3.6, true, true)
		_tb._add_stair_cheek_balustrades(_tb.parent_or_g(g), sname, p_bot, p_top + Vector3(0.0, 0.04, 0.0), sw * 0.5)
		var fwd: Vector3 = Vector3(p_top.x - p_bot.x, 0.0, p_top.z - p_bot.z).normalized()
		var right: Vector3 = Vector3(-fwd.z, 0.0, fwd.x).normalized()
		var is_south_stair: bool = absf(sang - 90.0) < 1.0
		var crown_lamp_top_y: float = _tb.CROWN_Y + (0.025 if is_south_stair else 0.0)
		var bot_lat_off: float = (sw * 0.5 + 4.40) if is_south_stair else (sw * 0.5 + 1.15)
		var bot_fwd_off: float = 0.35 if is_south_stair else 0.45
		for sgn_v in [-1.0, 1.0]:
			var sgn: float = float(sgn_v)
			var bot_yaw: float = (-sang + 90.0 - sgn * 28.0) if is_south_stair else (-sang + 90.0)
			_tb._add_streetlamp(g, "%s_LampBot_%.0f" % [sname, sgn], Vector3(p_bot.x, _tb.UPPER_Y, p_bot.z) + right * (sgn * bot_lat_off) - fwd * bot_fwd_off, bot_yaw, sgn < 0.0, 1.25, 10.5, sang * 0.1)
			_tb._add_streetlamp(g, "%s_LampTop_%.0f" % [sname, sgn], Vector3(p_top.x, crown_lamp_top_y, p_top.z) + right * (sgn * (sw * 0.5 + 1.15)) + fwd * 1.45, -sang - 90.0, sgn > 0.0, 1.25, 10.5, sang * 0.1 + 1.1)

	# Colossal Windmill on +24m Summit Crown (+18.5, 24.0, -14.0) with TRUE 3D door & >= 5.6m blade clearance
	_build_colossal_windmill(g)

func _build_colossal_windmill(g: Node3D) -> void:
	var wm_root: Node3D = Node3D.new()
	wm_root.name = "ColossalWindmillRoot"
	wm_root.position = _tb.WINDMILL_POS
	wm_root.rotation_degrees.y = _tb.WINDMILL_YAW_DEG
	g.add_child(wm_root)

	_tb._mats.add_solid_cylinder(wm_root, "WindmillPlinth", Vector3(0.0, -0.08, 0.0), 4.35, 0.28, "curb_stone", 12, 3.4, Color.WHITE, _tb.LAYER_SOLID, true)
	_tb._mats.add_solid_cylinder(wm_root, "WindmillStoneBase", Vector3(0.0, 0.20, 0.0), 3.85, 6.20, "stone_foundation", 12, 3.8, Color.WHITE, _tb.LAYER_SOLID, true)
	_tb._mats.add_solid_cylinder(wm_root, "WindmillUpperDrum", Vector3(0.0, 6.40, 0.0), 3.25, 14.92, "plaster_timber_cream", 12, 4.0, Color.WHITE, _tb.LAYER_SOLID, true)

	# Front stone entrance step & TRUE 3D Cottage Door (no flat tiled doors!)
	_tb._mats.add_solid_prop_box(wm_root, "WindmillPorchStep", Vector3(0.0, 0.055, 4.18), Vector3(2.60, 0.33, 0.76), Vector3.ZERO, "curb_stone", 2.4, Color.WHITE, _tb.LAYER_WALKABLE, true)
	BuildingKitR30.build_3d_static_door(wm_root, _tb._mats, "Windmill3DDoor", Vector3(0.0, 0.22, 3.72), 2.10, 2.85, 0.0, "cottage", true)

	# Elevated timber gallery ring at Y = 14.4m
	_tb._mats.add_solid_cylinder(wm_root, "WindmillGalleryDeck", Vector3(0.0, 14.40, 0.0), 4.05, 0.36, "timber_beam_dark", 12, 2.8, Color.WHITE, _tb.LAYER_SOLID, true)
	var gal_r: float = 3.88
	for gi in range(12):
		var a: float = float(gi) * TAU / 12.0
		var a_mid: float = (float(gi) + 0.5) * TAU / 12.0
		var yaw_p: float = -rad_to_deg(a) + 90.0
		var yaw_r: float = -rad_to_deg(a_mid) + 90.0
		_tb._mats.add_solid_prop_box(wm_root, "GalPost_%d" % gi, Vector3(cos(a) * gal_r, 15.22, sin(a) * gal_r), Vector3(0.16, 0.96, 0.16), Vector3(0.0, yaw_p, 0.0), "timber_beam_dark", 1.8, Color.WHITE, _tb.LAYER_SOLID, true)
		var seg_l: float = (TAU * gal_r / 12.0) * 0.94
		_tb._mats.add_solid_prop_box(wm_root, "GalRail_%d" % gi, Vector3(cos(a_mid) * gal_r, 15.70, sin(a_mid) * gal_r), Vector3(seg_l, 0.14, 0.14), Vector3(0.0, yaw_r, 0.0), "wood_oak_furniture", 1.8, Color.WHITE, _tb.LAYER_SOLID, true)

	var cwmc: int = wm_root.get_child_count()
	Prop3DLibrary.add_3d_conical_turret(wm_root, _tb._mats, "WindmillConicalCrown", Vector3(0.0, 21.36, 0.0), Vector3(1.56, 1.38, 1.56), 22.5, "roof_terracotta", Color(1.0, 0.94, 0.88))
	for ci in range(cwmc, wm_root.get_child_count()):
		_tb._rename_child_meshes_prefix(wm_root.get_child(ci), "Roof_")

	for wy_v in [4.75, 9.80, 17.10]:
		var wy: float = float(wy_v)
		var wz: float = 3.30 if wy > 6.8 else 3.88
		_tb._mats.add_solid_prop_box(wm_root, "WindmillWinF_%.1f" % wy, Vector3(0.0, wy, wz), Vector3(1.40, 1.70, 0.18), Vector3.ZERO, "window_warm_leaded", 1.6, Color(1.05, 0.98, 0.88), _tb.LAYER_SOLID, true)
		_tb._mats.add_solid_prop_box(wm_root, "WindmillWinB_%.1f" % wy, Vector3(0.0, wy, -wz), Vector3(1.40, 1.70, 0.18), Vector3.ZERO, "window_warm_leaded", 1.6, Color(1.05, 0.98, 0.88), _tb.LAYER_SOLID, true)

	# Rotating Rotor Hub & 4 Tall Symmetric Canvas Sails (turned SE +84 deg so sails clear chapel roof by >= 3.1m; bottom tip >= 9.00m above +24m crown!)
	var wm_turret: Node3D = Node3D.new()
	wm_turret.name = "WindmillRotorTurretHead"
	wm_turret.position = Vector3(0.0, _tb.WINDMILL_HUB_LOCAL.y, 0.0)
	wm_turret.rotation_degrees.y = 84.0
	wm_root.add_child(wm_turret)

	_tb._windmill_rotor = Node3D.new()
	_tb._windmill_rotor.name = "ColossalWindmillRotor"
	_tb._windmill_rotor.position = Vector3(0.0, 0.0, _tb.WINDMILL_HUB_LOCAL.z)
	_tb._windmill_rotor.rotation_degrees = Vector3(0.0, 0.0, 45.0)
	_tb._windmill_rotor.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	wm_turret.add_child(_tb._windmill_rotor)
	_tb._mats.mark_no_batch(_tb._windmill_rotor)

	var axle_mi: MeshInstance3D = MeshInstance3D.new()
	axle_mi.name = "RotorAxle"
	axle_mi.mesh = _tb._mats.make_box_mesh(Vector3(0.98, 0.98, 2.20), "timber_beam_dark", 2.0, Color.WHITE)
	axle_mi.position = Vector3(0.0, 0.0, -0.55)
	_tb._windmill_rotor.add_child(axle_mi)

	var hub_mi: MeshInstance3D = MeshInstance3D.new()
	hub_mi.name = "RotorHubCap"
	hub_mi.mesh = _tb._mats.make_box_mesh(Vector3(1.18, 1.18, 0.42), "wood_oak_furniture", 1.2, Color(1.28, 1.02, 0.50))
	hub_mi.position = Vector3(0.0, 0.0, 0.65)
	_tb._windmill_rotor.add_child(hub_mi)

	var hub_light: OmniLight3D = OmniLight3D.new()
	hub_light.name = "WindmillHubBeacon"
	hub_light.position = Vector3(0.0, 0.0, 1.10)
	hub_light.light_color = Color("#FFDC8A")
	hub_light.light_energy = 2.2
	hub_light.omni_range = 16.0
	hub_light.shadow_enabled = false
	_tb._windmill_rotor.add_child(hub_light)

	for bi in range(4):
		var blade: Node3D = Node3D.new()
		blade.name = "GiantSailBlade_%d" % bi
		blade.rotation_degrees.z = float(bi) * 90.0
		_tb._windmill_rotor.add_child(blade)

		var spar: MeshInstance3D = MeshInstance3D.new()
		spar.name = "MainSpar"
		var spar_len: float = _tb.WINDMILL_SAIL_RADIUS - 0.75
		spar.mesh = _tb._mats.make_box_mesh(Vector3(0.36, spar_len, 0.36), "timber_beam_dark", 2.8, Color.WHITE)
		spar.position = Vector3(0.0, 0.75 + spar_len * 0.5, 0.22)
		blade.add_child(spar)

		for ri in range(5):
			var ry: float = 2.4 + float(ri) * 2.10
			var rung: MeshInstance3D = MeshInstance3D.new()
			rung.name = "CrossRung_%d" % ri
			rung.mesh = _tb._mats.make_box_mesh(Vector3(2.30, 0.14, 0.12), "wood_oak_furniture", 1.8, Color.WHITE)
			rung.position = Vector3(0.0, ry, 0.24)
			blade.add_child(rung)

		var sail: MeshInstance3D = MeshInstance3D.new()
		sail.name = "CanvasSail"
		sail.mesh = _tb._mats.make_box_mesh(Vector3(2.14, 9.60, 0.08), "sail_cloth_cream", 2.4, Color(1.04, 1.01, 0.96))
		sail.material_override = _tb._mats.get_world_mat("sail_cloth_cream", Vector2.ONE, Color(1.04, 1.01, 0.96), false, true)
		sail.position = Vector3(0.0, 6.95, 0.54)
		sail.rotation_degrees.y = 6.0
		blade.add_child(sail)

	_tb._record_audit("landmark_colossal_windmill", "landmark", _tb.WINDMILL_POS, Vector3(8.7, 26.4, 8.7), _tb.CROWN_Y, wm_root)


# ---------------------------------------------------------------------------
# 2. TIER 2 — UPPER PLAZA RING (+18.0m, r = 29.0..60.0m + Bastion Lobes, Fountain, 4 Stairs)
# ---------------------------------------------------------------------------

func _build_upper_fountain_plaza(parent: Node3D) -> void:
	var g: Node3D = Node3D.new()
	g.name = "Plaza_CentralWindbellFountain"
	g.position = _tb.FOUNTAIN_POS
	parent.add_child(g)

	_tb._mats.add_solid_cylinder(g, "FountainBasinFloor", Vector3(0.0, -0.08, 0.0), 2.14, 0.14, "water_stone_moss", 8, 2.2, Color(0.34, 0.40, 0.37), _tb.LAYER_SOLID, true)
	var wall_r: float = 2.20
	var seg_w: float = 2.0 * wall_r * tan(PI / 8.0) + 0.04
	var liner_r: float = 2.06
	var liner_w: float = 2.0 * liner_r * tan(PI / 8.0) + 0.08
	var coping_w: float = 2.0 * (wall_r + 0.22) * tan(PI / 8.0) + 0.02
	var mid_rim_r: float = 0.78
	var mid_rim_w: float = 2.0 * (mid_rim_r + 0.07) * tan(PI / 8.0) + 0.02
	var top_rim_r: float = 0.45
	var top_rim_w: float = 2.0 * (top_rim_r + 0.06) * tan(PI / 8.0) + 0.02
	for i in range(8):
		var ang_deg: float = float(i) * 45.0
		var pos_xz: Vector2 = _tb._polar_xz(wall_r, ang_deg)
		var liner_xz: Vector2 = _tb._polar_xz(liner_r, ang_deg)
		var yaw_t: float = -ang_deg + 90.0
		_tb._mats.add_solid_prop_box(g, "FountainWall_%d" % i, Vector3(pos_xz.x, 0.21, pos_xz.y), Vector3(seg_w, 0.44, 0.36), Vector3(0.0, yaw_t, 0.0), "stone_foundation", 2.2, Color.WHITE, _tb.LAYER_SOLID, true)
		_tb._mats.add_solid_prop_box(g, "FountainInnerLiner_%d" % i, Vector3(liner_xz.x, 0.22, liner_xz.y), Vector3(liner_w, 0.42, 0.14), Vector3(0.0, yaw_t, 0.0), "water_stone_moss", 2.0, Color(0.36, 0.43, 0.42), _tb.LAYER_SOLID, true)
		_tb._mats.add_solid_prop_box(g, "FountainCoping_%d" % i, Vector3(pos_xz.x, 0.47, pos_xz.y), Vector3(coping_w, 0.12, 0.44), Vector3(0.0, yaw_t, 0.0), "plaza_flagstone", 2.0, Color(1.03, 1.0, 0.94), _tb.LAYER_SOLID, true)
		var mid_rim_xz: Vector2 = _tb._polar_xz(mid_rim_r, ang_deg)
		_tb._mats.add_solid_prop_box(g, "FountainMidRim_%d" % i, Vector3(mid_rim_xz.x, 1.15, mid_rim_xz.y), Vector3(mid_rim_w, 0.09, 0.12), Vector3(0.0, yaw_t, 0.0), "plaza_flagstone", 1.8, Color(0.98, 0.95, 0.90), 0, true)
		var top_rim_xz: Vector2 = _tb._polar_xz(top_rim_r, ang_deg)
		_tb._mats.add_solid_prop_box(g, "FountainTopRim_%d" % i, Vector3(top_rim_xz.x, 2.27, top_rim_xz.y), Vector3(top_rim_w, 0.08, 0.11), Vector3(0.0, yaw_t, 0.0), "plaza_flagstone", 1.6, Color(0.98, 0.95, 0.90), 0, true)

	_tb._mats.add_solid_cylinder(g, "FountainPlinth", Vector3(0.0, 0.04, 0.0), 0.70, 0.44, "stone_foundation", 8, 2.0, Color(0.92, 0.94, 0.96), _tb.LAYER_SOLID, true)
	_tb._mats.add_solid_cylinder(g, "FountainPedestal", Vector3(0.0, 0.46, 0.0), 0.44, 0.56, "stone_foundation", 8, 2.0, Color.WHITE, _tb.LAYER_SOLID, true)
	_tb._mats.add_solid_cylinder(g, "FountainMidBowl", Vector3(0.0, 0.96, 0.0), 0.84, 0.18, "plaza_flagstone", 12, 2.0, Color(0.96, 0.93, 0.88), _tb.LAYER_SOLID, true)
	_tb._mats.add_solid_cylinder(g, "FountainUpperShaft", Vector3(0.0, 1.14, 0.0), 0.28, 0.96, "stone_foundation", 8, 1.8, Color.WHITE, _tb.LAYER_SOLID, true)
	_tb._mats.add_solid_cylinder(g, "FountainTopBowl", Vector3(0.0, 2.08, 0.0), 0.50, 0.18, "plaza_flagstone", 10, 1.5, Color(0.96, 0.93, 0.88), _tb.LAYER_SOLID, true)
	_tb._mats.add_solid_cylinder(g, "FountainStoneCollar", Vector3(0.0, 2.20, 0.0), 0.15, 0.22, "curb_stone", 10, 0.8, Color(0.90, 0.88, 0.82), _tb.LAYER_SOLID, true)

	# Sculpted pixel-stone tiered windbell finial + weathered bronze windbell pendants & spire tip (replaces smooth brown cone)
	var finial_tex: Texture2D = null
	var finial_abs: String = ProjectSettings.globalize_path("res://assets/round42/textures/pixel_ancient_finial_stone.png")
	if FileAccess.file_exists(finial_abs):
		var fimg := Image.load_from_file(finial_abs)
		if fimg != null and not fimg.is_empty():
			finial_tex = ImageTexture.create_from_image(fimg)
	var finial_mat := StandardMaterial3D.new()
	if finial_tex != null:
		finial_mat.albedo_texture = finial_tex
	finial_mat.albedo_color = Color(0.96, 0.94, 0.88)
	finial_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	finial_mat.roughness = 0.86
	finial_mat.uv1_scale = Vector3(2.0, 2.0, 1.0)
	var spire_mesh: ArrayMesh = Prop3DLibrary._get_lathe_mesh(
		_tb._mats,
		[
			Vector2(0.13, 0.00), Vector2(0.10, 0.10), Vector2(0.24, 0.16),
			Vector2(0.22, 0.22), Vector2(0.11, 0.27), Vector2(0.08, 0.35),
			Vector2(0.15, 0.41), Vector2(0.06, 0.48), Vector2(0.036, 0.58), Vector2(0.014, 0.68)
		],
		12, "curb_stone", 0.8, Color(0.95, 0.93, 0.88), 0.06, true, true
	)
	var spire_mi := MeshInstance3D.new()
	spire_mi.name = "Spire_FountainFinial"
	spire_mi.mesh = spire_mesh
	spire_mi.material_override = finial_mat
	spire_mi.position = Vector3(0.0, 2.38, 0.0)
	spire_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	g.add_child(spire_mi)
	_tb._mats.mark_no_batch(spire_mi)

	var bronze_abs: String = ProjectSettings.globalize_path("res://assets/round42/textures/bronze_organ_pipe_pixel.png")
	var bell_mat := StandardMaterial3D.new()
	if FileAccess.file_exists(bronze_abs):
		var bimg := Image.load_from_file(bronze_abs)
		if bimg != null and not bimg.is_empty():
			bell_mat.albedo_texture = ImageTexture.create_from_image(bimg)
	bell_mat.albedo_color = Color(0.84, 0.78, 0.62)
	bell_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	bell_mat.metallic = 0.36
	bell_mat.roughness = 0.56
	var apex_cm := CylinderMesh.new(); apex_cm.top_radius = 0.006; apex_cm.bottom_radius = 0.042; apex_cm.height = 0.18; apex_cm.radial_segments = 8
	var apex_mi := MeshInstance3D.new(); apex_mi.name = "FountainFinialBronzeTip"; apex_mi.mesh = apex_cm; apex_mi.material_override = bell_mat
	apex_mi.position = Vector3(0.0, 3.09, 0.0); apex_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(apex_mi); _tb._mats.mark_no_batch(apex_mi)
	var charm_cm := CylinderMesh.new(); charm_cm.top_radius = 0.024; charm_cm.bottom_radius = 0.040; charm_cm.height = 0.09; charm_cm.radial_segments = 6
	for ci_b: int in range(4):
		var ca_b: float = float(ci_b) * PI * 0.5 + PI * 0.25
		var c_mi := MeshInstance3D.new(); c_mi.name = "FountainFinialBell_%d" % ci_b
		c_mi.mesh = charm_cm; c_mi.material_override = bell_mat
		c_mi.position = Vector3(cos(ca_b) * 0.18, 2.50, sin(ca_b) * 0.18)
		c_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(c_mi); _tb._mats.mark_no_batch(c_mi)

	# Carved stone scroll corbel brackets supporting MidBowl (replaces dangling red tags)
	for bi in range(4):
		var ba: float = float(bi) * 90.0 + 45.0
		var corbel_pos: Vector3 = _tb._polar_v3(0.54, ba, 0.84)
		_tb._mats.add_solid_prop_box(g, "FountainCorbel_%d" % bi, corbel_pos, Vector3(0.18, 0.28, 0.28), Vector3(18.0, -ba + 90.0, 0.0), "curb_stone", 1.8, Color(0.98, 0.95, 0.90), 0, true)

	_tb._add_water_disc(g, "FountainWaterMain", Vector3(0.0, 0.42, 0.0), 2.04, 32, true, Vector2(0.0, 1.0), 32.0, 0.015, 0.96)
	_tb._add_water_disc(g, "FountainWaterMid", Vector3(0.0, 1.15, 0.0), 0.74, 24, true, Vector2(0.0, 1.0), 32.0, 0.015, 0.96)
	_tb._add_water_disc(g, "FountainWaterTop", Vector3(0.0, 2.27, 0.0), 0.41, 16, true, Vector2(0.0, 1.0), 32.0, 0.015, 0.96)
	var fw_mat: ShaderMaterial = _get_r42_fountain_water_mat()
	for fw_name: String in ["FountainWaterMain", "FountainWaterMid", "FountainWaterTop"]:
		var fw_node: Node = g.get_node_or_null(fw_name)
		if fw_node is MeshInstance3D:
			var fw_mi := fw_node as MeshInstance3D
			fw_mi.material_override = fw_mat
			_tb._mats.mark_no_batch(fw_mi)
	_tb._add_water_foam_ring(g, "FountainPlinthFoamRing", Vector3(0.0, 0.435, 0.0), 0.64, 1.04, 0.24, 24)
	_add_fountain_arched_water_jets(g)
	_tb._add_fountain_particles(g, Vector3(0.0, 3.04, 0.0))
	_tb._record_audit("landmark_windbell_fountain", "landmark", _tb.FOUNTAIN_POS, Vector3(5.2, 3.6, 5.2), _tb.UPPER_Y, g)

	# 4 clean, symmetrically aligned stone-oak plaza benches framing Fountain (r = 6.55m, >= 1.5m clear of cam02 Baron)
	for qi in range(4):
		var center_ang: float = 45.0 + float(qi) * 90.0
		var b_node: Node3D = Node3D.new()
		b_node.name = "PlazaCurvedBench_%d" % qi
		g.add_child(b_node)
		var pos_s: Vector3 = _tb._polar_v3(6.55, center_ang, 0.0)
		var yaw_in: float = rad_to_deg(atan2(-pos_s.x, -pos_s.z))
		var fwd_in: Vector3 = Vector3(sin(deg_to_rad(yaw_in)), 0.0, cos(deg_to_rad(yaw_in)))
		var right_t: Vector3 = Vector3(cos(deg_to_rad(yaw_in)), 0.0, -sin(deg_to_rad(yaw_in)))
		for lx_s: float in [-0.96, 0.96]:
			_tb._mats.add_solid_prop_box(b_node, "BenchLeg_%.0f" % lx_s, pos_s + right_t * lx_s + Vector3(0.0, 0.16, 0.0), Vector3(0.32, 0.44, 0.56), Vector3(0.0, yaw_in, 0.0), "stone_foundation", 1.8, Color.WHITE, _tb.LAYER_SOLID, true)
		_tb._mats.add_solid_prop_box(b_node, "BenchSeat", pos_s + Vector3(0.0, 0.43, 0.0), Vector3(2.48, 0.14, 0.62), Vector3(0.0, yaw_in, 0.0), "wood_oak_furniture", 2.0, Color(0.98, 0.92, 0.84), _tb.LAYER_SOLID, true)
		var back_pos: Vector3 = pos_s - fwd_in * 0.22
		_tb._mats.add_solid_prop_box(b_node, "BenchBack", back_pos + Vector3(0.0, 0.68, 0.0), Vector3(2.38, 0.44, 0.16), Vector3(0.0, yaw_in, 0.0), "stone_foundation", 1.8, Color(0.94, 0.90, 0.86), _tb.LAYER_SOLID, true)
		_tb._mats.add_solid_prop_box(b_node, "BenchBackCap", back_pos + Vector3(0.0, 0.92, 0.0), Vector3(2.46, 0.08, 0.22), Vector3(0.0, yaw_in, 0.0), "plaza_flagstone", 1.6, Color(1.02, 0.99, 0.94), _tb.LAYER_SOLID, true)
		_tb._record_audit("prop_plaza_bench_%d" % qi, "prop", _tb.FOUNTAIN_POS + pos_s, Vector3(2.50, 0.96, 0.72), _tb.UPPER_Y, b_node)

	var plaza_lamp_angs: Array[float] = [31.0, 149.0, 211.0, 329.0]
	for qi in range(4):
		var ang: float = 45.0 + float(qi) * 90.0
		_tb._add_flower_planter(g, "PlazaPlanter_%d" % qi, _tb._polar_v3(8.85, ang, 0.0), Vector2(2.1, 1.15), -ang + 90.0)
		var l_ang: float = plaza_lamp_angs[qi]
		_tb._add_streetlamp(g, "PlazaLamp_%d" % qi, _tb._polar_v3(9.45, l_ang, 0.0), -l_ang + 90.0, true, 1.35, 11.5, float(qi) * 1.4)

	_tb._pigeon_anchors.assign([
		_tb.FOUNTAIN_POS + Vector3(-2.65, 0.0,  1.45),
		_tb.FOUNTAIN_POS + Vector3( 2.85, 0.0,  1.55),
		_tb.FOUNTAIN_POS + Vector3(-3.8, 0.0,  2.8),
		_tb.FOUNTAIN_POS + Vector3( 3.6, 0.0,  3.1),
		_tb.FOUNTAIN_POS + Vector3( 1.9, 0.0,  6.1),
		_tb.FOUNTAIN_POS + Vector3(-2.3, 0.0,  6.3),
	])


func _add_fountain_arched_water_jets(g: Node3D) -> void:
	var sz: int = 32
	var jimg: Image = Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for py: int in range(sz):
		var v: float = float(py) / float(sz - 1)
		for px: int in range(sz):
			var u: float = float(px) / float(sz - 1)
			var side_fade: float = sin(u * PI)
			var streak: float = 0.72 + 0.28 * sin(v * TAU * 3.0 + u * 5.0)
			var end_soft: float = 0.78 + 0.22 * sin(v * PI)
			jimg.set_pixel(px, py, Color(0.84, 0.96, 1.0, clampf(side_fade * streak * end_soft * 0.34, 0.0, 0.38)))
	var jet_mat: StandardMaterial3D = StandardMaterial3D.new()
	jet_mat.albedo_texture = ImageTexture.create_from_image(jimg)
	jet_mat.albedo_color = Color(0.92, 0.99, 1.0, 1.0)
	jet_mat.emission_enabled = true
	jet_mat.emission = Color(0.76, 0.95, 1.0)
	jet_mat.emission_energy_multiplier = 0.16
	jet_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	jet_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	jet_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	jet_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	jet_mat.render_priority = 2
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 8
	for tier_spec: Array in [[0.42, 2.27, 0.68, 1.14, 0.14, 0.032, 0.050], [0.76, 1.15, 1.38, 0.40, 0.16, 0.040, 0.068]]:
		var r0: float = float(tier_spec[0]); var y0: float = float(tier_spec[1])
		var r1: float = float(tier_spec[2]); var y1: float = float(tier_spec[3])
		var arc_h: float = float(tier_spec[4]); var hw0: float = float(tier_spec[5]) * 0.5; var hw1: float = float(tier_spec[6]) * 0.5
		for ji: int in range(4):
			var ang: float = deg_to_rad(38.0 + float(ji) * 90.0)
			var dir_xz: Vector3 = Vector3(cos(ang), 0.0, sin(ang))
			var tan_xz: Vector3 = Vector3(-sin(ang), 0.0, cos(ang))
			for si: int in range(segs):
				var t0: float = float(si) / float(segs)
				var t1: float = float(si + 1) / float(segs)
				var p0: Vector3 = dir_xz * lerpf(r0, r1, t0) + Vector3(0.0, lerpf(y0, y1, t0) + sin(t0 * PI) * arc_h, 0.0)
				var p1: Vector3 = dir_xz * lerpf(r0, r1, t1) + Vector3(0.0, lerpf(y0, y1, t1) + sin(t1 * PI) * arc_h, 0.0)
				var w0: float = lerpf(hw0, hw1, t0)
				var w1: float = lerpf(hw0, hw1, t1)
				var n_out: Vector3 = (dir_xz + Vector3(0.0, 0.45, 0.0)).normalized()
				_tb._emit_quad_uv(st, p0 - tan_xz * w0, p1 - tan_xz * w1, p1 + tan_xz * w1, p0 + tan_xz * w0, n_out, Vector2(0.05, t0), Vector2(0.05, t1), Vector2(0.95, t1), Vector2(0.95, t0))
			if y1 < 0.5:
				_tb._add_water_foam_ring(g, "FountainJetSplash_%d" % ji, dir_xz * r1 + Vector3(0.0, 0.432, 0.0), 0.04, 0.20, 0.22, 12)
	var mesh: ArrayMesh = st.commit()
	if mesh != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, jet_mat)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "FountainArchedWaterJets"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	g.add_child(mi)
	_tb._mats.mark_no_batch(mi)


# ---------------------------------------------------------------------------
# 3. TIER 1 — MID COMMERCIAL ARCADE RING (+9.0m, r = 60..92m, Gate, Arena, Curtain Wall)
# ---------------------------------------------------------------------------

func _build_east_training_arena_and_bazaar(parent: Node3D) -> void:
	var g: Node3D = Node3D.new()
	g.name = "East_TrainingArenaAndBazaar"
	parent.add_child(g)

	_tb._mats.add_solid_cylinder(g, "Arena_Walk_StepRing", _tb.ARENA_POS + Vector3(0.0, -0.12, 0.0), 6.20, 0.21, "curb_stone", 20, 3.6, Color(0.96, 0.94, 0.90), _tb.LAYER_WALKABLE, true)
	_tb._mats.add_solid_cylinder(g, "Arena_Walk_SparRing", _tb.ARENA_POS + Vector3(0.0, -0.20, 0.0), 5.65, 0.38, "plaza_flagstone", 20, 3.6, Color(1.04, 1.00, 0.92), _tb.LAYER_WALKABLE, true)

	for bi in range(3):
		var ba_deg: float = -78.0 + float(bi) * 78.0
		var bp: Vector3 = _tb.ARENA_POS + _tb._polar_v3(7.4, ba_deg, 0.0)
		var yaw_in: float = rad_to_deg(atan2(_tb.ARENA_POS.x - bp.x, _tb.ARENA_POS.z - bp.z))
		var b_holder: Node3D = Node3D.new()
		b_holder.name = "ArenaSpectatorStand_%d" % bi
		b_holder.position = bp
		b_holder.rotation_degrees.y = yaw_in
		g.add_child(b_holder)
		_tb._mats.add_solid_prop_box(b_holder, "Tier1", Vector3(0.0, 0.21, 0.35), Vector3(3.60, 0.54, 0.65), Vector3.ZERO, "stone_foundation", 2.4, Color.WHITE, _tb.LAYER_SOLID, true)
		_tb._mats.add_solid_prop_box(b_holder, "Tier2", Vector3(0.0, 0.44, -0.32), Vector3(3.60, 1.04, 0.68), Vector3.ZERO, "curb_stone", 2.4, Color(0.95, 0.92, 0.88), _tb.LAYER_SOLID, true)
		_tb._record_audit("prop_arena_stand_%d" % bi, "prop", bp, Vector3(3.6, 1.0, 1.4), _tb.MID_Y, b_holder)

	for wi in range(2):
		var wang: float = -118.0 if wi == 0 else 118.0
		var wp: Vector3 = _tb.ARENA_POS + _tb._polar_v3(7.0, wang, 0.0)
		var wyaw: float = rad_to_deg(atan2(_tb.ARENA_POS.x - wp.x, _tb.ARENA_POS.z - wp.z))
		var wr: Node3D = Node3D.new()
		wr.name = "ArenaWeaponRack_%d" % wi
		wr.position = wp
		wr.rotation_degrees.y = wyaw
		g.add_child(wr)
		_tb._mats.add_solid_prop_box(wr, "RackBase", Vector3(0.0, 0.09, 0.0), Vector3(1.80, 0.30, 0.56), Vector3.ZERO, "wood_oak_furniture", 1.8, Color.WHITE, _tb.LAYER_SOLID, true)
		_tb._mats.add_solid_prop_box(wr, "RackPostL", Vector3(-0.78, 0.94, 0.0), Vector3(0.16, 1.48, 0.16), Vector3.ZERO, "timber_beam_dark", 1.5, Color.WHITE, _tb.LAYER_SOLID, true)
		_tb._mats.add_solid_prop_box(wr, "RackPostR", Vector3( 0.78, 0.94, 0.0), Vector3(0.16, 1.48, 0.16), Vector3.ZERO, "timber_beam_dark", 1.5, Color.WHITE, _tb.LAYER_SOLID, true)
		_tb._mats.add_solid_prop_box(wr, "RackBar", Vector3(0.0, 1.52, 0.0), Vector3(1.80, 0.16, 0.24), Vector3.ZERO, "timber_beam_dark", 1.5, Color.WHITE, _tb.LAYER_SOLID, true)
		_tb._mats.add_solid_prop_box(wr, "RackMidBar", Vector3(0.0, 0.76, 0.0), Vector3(1.44, 0.16, 0.24), Vector3.ZERO, "timber_beam_dark", 1.5, Color.WHITE, _tb.LAYER_SOLID, true)
		for si in range(3):
			_tb._mats.add_solid_prop_box(wr, "Blade_%d" % si, Vector3(-0.42 + float(si) * 0.42, 0.85, 0.10), Vector3(0.10, 1.24, 0.06), Vector3.ZERO, "curb_stone", 1.0, Color(0.86, 0.90, 0.96), _tb.LAYER_SOLID, true)
		_tb._record_audit("prop_arena_rack_%d" % wi, "prop", wp, Vector3(1.8, 1.6, 0.6), _tb.MID_Y, wr)

	for di in range(3):
		var dang: float = -34.0 + float(di) * 34.0
		var dp: Vector3 = _tb.ARENA_POS + _tb._polar_v3(4.6, dang, 0.18)
		var dyaw: float = rad_to_deg(atan2(_tb.ARENA_POS.x - dp.x, _tb.ARENA_POS.z - dp.z))
		var dm: Node3D = Node3D.new()
		dm.name = "ArenaDummy_%d" % di
		dm.position = dp
		dm.rotation_degrees.y = dyaw
		g.add_child(dm)
		_tb._mats.add_solid_cylinder(dm, "DummyPost", Vector3(0.0, -0.04, 0.0), 0.12, 1.46, "timber_beam_dark", 8, 1.4, Color.WHITE, _tb.LAYER_SOLID, true)
		_tb._mats.add_solid_prop_box(dm, "DummyTorso", Vector3(0.0, 1.15, 0.0), Vector3(0.56, 0.76, 0.42), Vector3.ZERO, "plaster_warm_ochre", 1.2, Color(1.04, 0.92, 0.62), _tb.LAYER_SOLID, true)
		_tb._mats.add_solid_prop_box(dm, "DummyArmBar", Vector3(0.0, 1.28, 0.0), Vector3(1.16, 0.14, 0.14), Vector3.ZERO, "timber_beam_dark", 1.2, Color.WHITE, _tb.LAYER_SOLID, true)
		_tb._mats.add_solid_prop_box(dm, "DummyHead", Vector3(0.0, 1.72, 0.0), Vector3(0.32, 0.34, 0.32), Vector3.ZERO, "plaster_warm_ochre", 1.0, Color(1.04, 0.92, 0.62), _tb.LAYER_SOLID, true)
		_tb._record_audit("prop_arena_dummy_%d" % di, "prop", dp, Vector3(1.16, 1.9, 0.42), _tb.MID_Y + 0.18, dm)

	# 2 Festive Open Flower Bazaar Stalls cleanly north of the sparring ring
	for bz in [
		["FlowerBazaar_S", _tb.ARENA_POS + Vector3(0.5, 0.0, -10.8), 165.0, "awning_red_cream"],
		["FlowerBazaar_N", _tb.ARENA_POS + Vector3(5.2, 0.0, -15.2), -160.0, "awning_teal_gold"],
	]:
		var ba: Array = bz as Array
		_tb._build_open_market_canopy(g, str(ba[0]), ba[1] as Vector3, float(ba[2]), str(ba[3]), false)

	_tb._add_streetlamp(g, "ArenaLamp_NW", _tb.ARENA_POS + Vector3(-5.8, 0.0, -5.8), 45.0, true, 1.35, 11.0, 0.2)
	_tb._add_streetlamp(g, "ArenaLamp_SW", _tb.ARENA_POS + Vector3(-5.8, 0.0,  5.8), 135.0, true, 1.35, 11.0, 1.8)
	_tb._record_audit("landmark_east_arena", "landmark", _tb.ARENA_POS + Vector3(7.4, 0.0, 0.0), Vector3(12.5, 1.8, 12.5), _tb.MID_Y, g)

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
		var p_xz: Vector2 = _tb._polar_xz(radius, a_mid)
		var yaw_t: float = -a_mid + 90.0
		_tb._mats.add_solid_prop_box(parent, "%s_Seg_%d" % [prefix, si], Vector3(p_xz.x, cy, p_xz.y), Vector3(seg_len, height + 0.08, thickness), Vector3(0.0, yaw_t, 0.0), "stone_foundation", 3.8, Color.WHITE, _tb.LAYER_SOLID, true)
		_tb._mats.add_solid_prop_box(parent, "%s_Cap_%d" % [prefix, si], Vector3(p_xz.x, top_y + 0.08, p_xz.y), Vector3(seg_len + 0.08, 0.24, thickness + 0.16), Vector3(0.0, yaw_t, 0.0), "curb_stone", 3.2, Color(0.98, 0.95, 0.90), _tb.LAYER_SOLID, true)

		for m_off_v in [-seg_len * 0.25, seg_len * 0.25]:
			var m_off: float = float(m_off_v)
			var tang: Vector3 = Vector3(cos(deg_to_rad(yaw_t)), 0.0, -sin(deg_to_rad(yaw_t)))
			var m_pos: Vector3 = Vector3(p_xz.x, top_y + 0.52, p_xz.y) + tang * m_off
			_tb._mats.add_solid_prop_box(parent, "%s_Merlon_%d_%.1f" % [prefix, si, m_off], m_pos, Vector3(minf(0.85, seg_len * 0.38), 0.72, thickness * 0.42), Vector3(0.0, yaw_t, 0.0), "stone_foundation", 2.0, Color.WHITE, _tb.LAYER_SOLID, true)

		if si % 2 == 0:
			var p_j: Vector2 = _tb._polar_xz(radius, ang0_deg + float(si) * d_ang)
			var yaw_j: float = -ang0_deg - float(si) * d_ang + 90.0
			_tb._mats.add_solid_prop_box(parent, "%s_Pilaster_%d" % [prefix, si], Vector3(p_j.x, cy, p_j.y), Vector3(0.58, maxf(0.4, height - 0.10), thickness + 0.26), Vector3(0.0, yaw_j, 0.0), "curb_stone", 3.2, Color(0.94, 0.92, 0.88), _tb.LAYER_SOLID, true)
			if si % 4 == 0 and height >= 4.0:
				var in_dir: Vector2 = Vector2(-p_xz.x, -p_xz.y).normalized()
				var ban_pos: Vector3 = Vector3(p_xz.x + in_dir.x * (thickness * 0.55 + 0.14), base_y + height * 0.46, p_xz.y + in_dir.y * (thickness * 0.55 + 0.14))
				var cwb: int = parent.get_child_count()
				BuildingKitR30.add_pennant_banner(parent, _tb._mats, "%s_Banner_%d" % [prefix, si], ban_pos, 0.84, 1.65, yaw_t, "crimson_gold", true)
				for ci in range(cwb, parent.get_child_count()):
					_tb._rename_child_meshes_prefix(parent.get_child(ci), "Banner_")

	var audit_ang: float = ang0_deg + (floorf(float(n_segs) * 0.5) + 0.5) * d_ang
	_tb._record_audit(prefix.to_lower(), "landmark", _tb._polar_v3(radius, audit_ang, base_y), Vector3(2.0, height, 2.0), base_y, parent)

func _build_round_bastion_tower(parent: Node3D, tname: String, tpos: Vector3, radius: float, height: float, roof_tex: String, roof_tint: Color) -> void:
	if "HarborSeaFort" in tname:
		var foot_h: float = (tpos.y + 0.02) - (_tb.SEABED_Y - 0.20)
		_tb._mats.add_solid_cylinder(parent, tname + "_SeaFooting", Vector3(tpos.x, _tb.SEABED_Y - 0.20, tpos.z), radius + 0.48, foot_h, "water_stone_moss", 12, 3.6, Color(0.86, 0.88, 0.90), _tb.LAYER_SOLID, true)
		_tb._mats.add_solid_cylinder(parent, tname + "_Plinth", tpos + Vector3(0.0, 0.02, 0.0), radius + 0.42, 1.08, "curb_stone", 12, 3.2, Color.WHITE, _tb.LAYER_SOLID, true)
	else:
		_tb._mats.add_solid_cylinder(parent, tname + "_Plinth", tpos + Vector3(0.0, -0.08, 0.0), radius + 0.42, 1.18, "curb_stone", 12, 3.2, Color.WHITE, _tb.LAYER_SOLID, true)
	_tb._mats.add_solid_cylinder(parent, tname + "_Shaft", tpos + Vector3(0.0, 1.10, 0.0), radius, height - 1.10, "stone_foundation", 12, 3.5, Color.WHITE, _tb.LAYER_SOLID, true)
	_tb._mats.add_solid_cylinder(parent, tname + "_Corbel", tpos + Vector3(0.0, height, 0.0), radius + 0.34, 0.52, "curb_stone", 12, 2.8, Color(0.98, 0.95, 0.90), _tb.LAYER_SOLID, true)
	for mi in range(8):
		var ma: float = float(mi) * TAU / 8.0
		_tb._mats.add_solid_prop_box(parent, "%s_Merlon_%d" % [tname, mi], tpos + Vector3(cos(ma) * (radius + 0.05), height + 0.84, sin(ma) * (radius + 0.05)), Vector3(0.75, 0.72, 0.44), Vector3(0.0, -rad_to_deg(ma) + 90.0, 0.0), "stone_foundation", 1.8, Color.WHITE, _tb.LAYER_SOLID, true)
	var crt: int = parent.get_child_count()
	Prop3DLibrary.add_3d_conical_turret(parent, _tb._mats, tname + "_Turret", tpos + Vector3(0.0, height + 0.55, 0.0), Vector3(radius * 0.48, 1.05, radius * 0.48), 22.5, roof_tex, roof_tint)
	for ci in range(crt, parent.get_child_count()):
		_tb._rename_child_meshes_prefix(parent.get_child(ci), "Roof_")
	_tb._record_audit("landmark_" + tname.to_lower(), "landmark", tpos, Vector3(radius * 2.0, height + 3.0, radius * 2.0), tpos.y, parent)


# ---------------------------------------------------------------------------
# 4. TIER 0 — HARBOR BAY (0.0m, +32..+148 deg), 2 Stairs, Waterwheel Fish Market, Lighthouse, Piers, Ships
# ---------------------------------------------------------------------------

func _build_tier2_upper_ring() -> void:
	var g: Node3D = _tb._make_group("Tier2_UpperPlazaRing")

	# A. Building Pad Wedges (GuildPadE widened to +35.50 deg for 24x18m in-place Guild Hall)
	_tb._mats.add_annulus_sector(g, "Upper_Deck_GuildPadW", _tb.UPPER_Y, 29.04, 59.20, 9.15, 0.50, 5.92, 3, "plaza_flagstone", 4.0, Color(1.02, 1.00, 0.95), true, _tb.LAYER_WALKABLE, false)
	_tb._mats.add_annulus_sector(g, "Upper_Deck_GuildLobe", _tb.UPPER_Y, 29.04, _tb.GUILD_LOBE_R, 9.15, _tb.GUILD_LOBE_A0, _tb.GUILD_LOBE_A1, 6, "plaza_flagstone", 4.0, Color(1.02, 1.00, 0.95), true, _tb.LAYER_WALKABLE, false)
	_tb._mats.add_annulus_sector(g, "Upper_Deck_GuildPadE", _tb.UPPER_Y, 29.04, 59.20, 9.15, 27.08, 35.50, 4, "plaza_flagstone", 4.0, Color(1.02, 1.00, 0.95), true, _tb.LAYER_WALKABLE, false)

	_tb._mats.add_annulus_sector(g, "Upper_Deck_ManorPadS", _tb.UPPER_Y, 29.04, 59.20, 9.15, 150.50, 155.92, 3, "plaza_flagstone", 4.0, Color(1.02, 1.00, 0.95), true, _tb.LAYER_WALKABLE, false)
	_tb._mats.add_annulus_sector(g, "Upper_Deck_ManorLobe", _tb.UPPER_Y, 29.04, _tb.MANOR_LOBE_R, 9.15, _tb.MANOR_LOBE_A0, _tb.MANOR_LOBE_A1, 6, "plaza_flagstone", 4.0, Color(1.02, 1.00, 0.95), true, _tb.LAYER_WALKABLE, false)
	_tb._mats.add_annulus_sector(g, "Upper_Deck_ManorPadN", _tb.UPPER_Y, 29.04, 59.20, 9.15, 178.08, 183.00, 3, "plaza_flagstone", 4.0, Color(1.02, 1.00, 0.95), true, _tb.LAYER_WALKABLE, false)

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
		_tb._mats.add_annulus_sector(g, "Upper_Deck_" + str(va[3]), _tb.UPPER_Y, 29.04, 40.96, 9.15, float(va[0]), float(va[1]), segs, str(va[2]), 4.2, va[4] as Color, true, _tb.LAYER_WALKABLE, false)

	# C. Central Windbell Fountain Plaza
	_tb._mats.add_annulus_sector(g, "Upper_Plaza_FountainCore", _tb.UPPER_Y, 29.04, 59.20, 9.18, 76.00, 104.00, 11, "plaza_flagstone", 3.8, Color(1.04, 1.01, 0.96), true, _tb.LAYER_WALKABLE, false)

	# D. 360-deg Upper Ring Boulevard (UpperRoad_SE trimmed to 35.58 deg)
	for ra in [
		[ 35.58,  75.92, "UpperRoad_SE", 10],
		[104.08, 134.42, "UpperRoad_SW",  8],
		[141.58, 150.42, "UpperRoad_W1",  3],
		[183.08, 360.42, "UpperRoad_N",  36],
	]:
		var rarr: Array = ra as Array
		_tb._mats.add_annulus_sector(g, "Upper_Road_" + str(rarr[2]), _tb.UPPER_Y + 0.025, 41.00, 48.96, 9.25, float(rarr[0]), float(rarr[1]), int(rarr[3]), "cobble_street", 3.8, Color(0.98, 0.96, 0.94), true, _tb.LAYER_WALKABLE, true)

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
		_tb._mats.add_annulus_sector(g, "Upper_Deck_" + str(oa[3]), _tb.UPPER_Y, 49.00, 59.20, 9.15, float(oa[0]), float(oa[1]), segs, str(oa[2]), 4.2, oa[4] as Color, true, _tb.LAYER_WALKABLE, false)

	_build_upper_fountain_plaza(g)
	_apply_soft_plaza_mortar(g)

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
		_tb._add_curved_retaining_wall_arc(g, "UpperRetain_%d" % uci, _tb.MID_Y - 0.08, _tb.UPPER_Y - 0.06, float(ua[2]), 0.85, float(ua[0]), float(ua[1]), int(ua[4]), "stone_foundation", true)
		var sub_bals: Array = ua[5] as Array
		if sub_bals.is_empty():
			var b_a0: float = float(ua[0]) + (0.8 if uci == 5 else 0.0)
			var b_a1: float = float(ua[1]) - (0.8 if (uci == 4 or uci == 9) else 0.0)
			_tb._add_curbed_balustrade_arc(g, "UpperBal_%d" % uci, _tb.UPPER_Y, float(ua[3]), b_a0, b_a1, int(ua[4]), 1.05)
		else:
			for sbi in range(sub_bals.size()):
				var sb: Array = sub_bals[sbi] as Array
				_tb._add_curbed_balustrade_arc(g, "UpperBal_%d_%d" % [uci, sbi], _tb.UPPER_Y, float(ua[3]), float(sb[0]), float(sb[1]), int(sb[2]), 1.05)

	for ug_pair: Variant in [["UpperGorgeCornerE", 133.1, 135.0, 59.05, 59.50], ["UpperGorgeCornerW", 141.0, 142.9, 59.50, 59.05]]:
		var uga: Array = ug_pair as Array
		var p_ga: Vector2 = _tb._polar_xz(float(uga[3]), float(uga[1]))
		var p_gb: Vector2 = _tb._polar_xz(float(uga[4]), float(uga[2]))
		var ug_span: Vector2 = p_gb - p_ga
		var ug_mid: Vector2 = (p_ga + p_gb) * 0.5
		_tb._mats.add_world_collider_box(g, str(uga[0]) + "_Guard22", Vector3(ug_mid.x, _tb.UPPER_Y + 1.10, ug_mid.y), Vector3(ug_span.length() + 0.36, 2.20, 0.40), rad_to_deg(atan2(-ug_span.y, ug_span.x)), _tb.LAYER_GUARDRAIL, true)

	# Lowered masonry wall under the Manor-Tavern stair opening [156.4..161.2] (0.04m clear below 16.50m)
	_tb._add_curved_retaining_wall_arc(g, "UpperRetain_ManorGateSill", _tb.MID_Y - 0.08, 16.10, 63.40, 0.85, 156.4, 161.12, 2, "stone_foundation", false)

	for rstep in [
		["GuildLobeW", 6.0, 59.72, 64.60, -1.0],
		["GuildLobeE", 27.0, 59.72, 64.60, 1.0],
		["ManorLobeS", 156.0, 59.72, 63.40, -1.0],
		["ManorLobeN", 178.0, 59.72, 63.40, 1.0],
	]:
		var rs: Array = rstep as Array
		var ang_d: float = float(rs[1])
		var p_a: Vector2 = _tb._polar_xz(float(rs[2]), ang_d)
		var p_b: Vector2 = _tb._polar_xz(float(rs[3]), ang_d)
		var b_a: Vector2 = _tb._polar_xz(60.65 if str(rs[0]) == "GuildLobeE" else 59.10, ang_d)
		var lobe_deck_r: float = _tb.GUILD_LOBE_R if float(rs[3]) > 64.0 else _tb.MANOR_LOBE_R
		var b_b: Vector2 = _tb._polar_xz(lobe_deck_r - 0.25, ang_d)
		var mid_xz: Vector2 = (p_a + p_b) * 0.5
		var span_l: float = float(rs[3]) - float(rs[2])
		var lobe_wall_bot: float = _tb.MID_Y - 0.08
		var lobe_wall_top: float = _tb.UPPER_Y - 0.10
		_tb._mats.add_solid_prop_box(g, str(rs[0]) + "_Wall", Vector3(mid_xz.x, (lobe_wall_bot + lobe_wall_top) * 0.5, mid_xz.y), Vector3(span_l, lobe_wall_top - lobe_wall_bot, 0.78), Vector3(0.0, -ang_d, 0.0), "stone_foundation", 3.6, Color.WHITE, _tb.LAYER_SOLID, true)
		_tb._add_linear_balustrade(g, str(rs[0]) + "_Bal", Vector3(b_a.x, _tb.UPPER_Y, b_a.y), Vector3(b_b.x, _tb.UPPER_Y, b_b.y), 1.05)

	for uv_idx in range(7):
		var vine_specs: Array = [
			[ 19.5, 65.10], [ 75.0, 60.22], [105.0, 60.22], [170.0, 63.90],
			[217.0, 60.22], [251.0, 60.22], [295.0, 60.22],
		]
		var vs: Array = vine_specs[uv_idx] as Array
		var vang: float = float(vs[0])
		var vn: Node3D = Tree3DLibrary.add_3d_cliff_vine(g, _tb._mats, "UpperCliffVine_%d" % uv_idx, _tb._polar_v3(float(vs[1]), vang, _tb.UPPER_Y - 0.35), Vector3(1.15, 1.25, 1.0), 90.0 - vang)
		_tb._upgrade_foliage_to_r29_low_sway(vn)

	_tb._build_two_flight_radial_stair(g, "MidToUpperStair_SE",   56.0, 76.0, _tb.MID_Y, 68.0, 13.5, 59.16, _tb.UPPER_Y, 6.0, 12, _tb.MID_Y, true)
	_tb._build_two_flight_radial_stair(g, "MidToUpperStair_SW",  114.0, 76.0, _tb.MID_Y, 68.0, 13.5, 59.16, _tb.UPPER_Y, 6.0, 12, _tb.MID_Y, true)
	_tb._build_two_flight_radial_stair(g, "MidToUpperStair_NE",  -48.0, 76.0, _tb.MID_Y, 68.0, 13.5, 59.16, _tb.UPPER_Y, 5.4, 12, _tb.MID_Y, true)
	_tb._build_two_flight_radial_stair(g, "MidToUpperStair_NW", -132.0, 76.0, _tb.MID_Y, 68.0, 13.5, 59.16, _tb.UPPER_Y, 5.4, 12, _tb.MID_Y, true)


# ---------------------------------------------------------------------------
# Tier 1 Mid Ring (+9m): Seamless Tavern B1 Basement Cavity in [144..165 deg]
# ---------------------------------------------------------------------------

func _build_mid_tavern_cutout_deck(parent: Node3D) -> void:
	var tavern_yaw: float = atan2(-_tb.TAVERN_POS_XZ.x, -_tb.TAVERN_POS_XZ.y)
	var cos_y: float = cos(tavern_yaw)
	var sin_y: float = sin(tavern_yaw)
	var to_local: Callable = func(wx: float, wz: float) -> Vector2:
		var dx: float = wx - _tb.TAVERN_POS_XZ.x
		var dz: float = wz - _tb.TAVERN_POS_XZ.y
		return Vector2(dx * cos_y - dz * sin_y, dx * sin_y + dz * cos_y)
	var to_world: Callable = func(lx: float, lz: float) -> Vector2:
		return Vector2(_tb.TAVERN_POS_XZ.x + lx * cos_y + lz * sin_y, _tb.TAVERN_POS_XZ.y - lx * sin_y + lz * cos_y)

	var segs: int = 8
	var r_in: float = 68.95
	var r_out: float = 91.74
	var ang0: float = 144.0
	var ang1: float = 165.0
	var hw: float = _tb.TAVERN_HALF_W
	var hd: float = _tb.TAVERN_HALF_D

	var buckets: Dictionary = {"S": [], "N": [], "W": [], "E": [], "HOLE": []}
	for i in range(segs):
		var aa0: float = lerpf(ang0, ang1, float(i) / float(segs))
		var aa1: float = lerpf(ang0, ang1, float(i + 1) / float(segs))
		var w00: Vector2 = _tb._polar_xz(r_in, aa0)
		var w10: Vector2 = _tb._polar_xz(r_out, aa0)
		var w11: Vector2 = _tb._polar_xz(r_out, aa1)
		var w01: Vector2 = _tb._polar_xz(r_in, aa1)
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
				_tb.MID_Y - 9.15, _tb.MID_Y, "plaza_flagstone", 4.2, Color(1.03, 1.00, 0.95), _tb.LAYER_WALKABLE
			)

	var hole_polys: Array = buckets["HOLE"] as Array
	if not hole_polys.is_empty():
		_build_extruded_poly_group(
			parent, "Mid_Deck_TavernCellarBed", hole_polys,
			_tb.MID_Y - 9.15, _tb.TAVERN_CELLAR_BED_Y, "stone_foundation", 4.2, Color(0.84, 0.86, 0.88), _tb.LAYER_SOLID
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
			_tb._emit_tri_uv(st, t0, t1, t2, Vector3.UP, Vector2(p0.x / safe_tile, p0.y / safe_tile), Vector2(p1.x / safe_tile, p1.y / safe_tile), Vector2(p2.x / safe_tile, p2.y / safe_tile))
			var b0: Vector3 = Vector3(p0.x, y_bot, p0.y)
			var b1: Vector3 = Vector3(p1.x, y_bot, p1.y)
			var b2: Vector3 = Vector3(p2.x, y_bot, p2.y)
			_tb._emit_tri_uv(st, b0, b2, b1, Vector3.DOWN, Vector2(p0.x / safe_tile, p0.y / safe_tile), Vector2(p2.x / safe_tile, p2.y / safe_tile), Vector2(p1.x / safe_tile, p1.y / safe_tile))

		for ei in range(n):
			var ea: Vector2 = poly[ei]
			var eb: Vector2 = poly[(ei + 1) % n]
			if ea.distance_to(eb) < 0.004 or _edge_shared_in_polys(polys, pi, ea, eb):
				continue
			var edge_v: Vector2 = eb - ea
			var elen: float = edge_v.length()
			var n_out: Vector3 = Vector3(edge_v.y / elen, 0.0, -edge_v.x / elen)
			var u_e: float = elen / safe_tile
			_tb._emit_quad_uv(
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
	var mat: ShaderMaterial = _tb._mats.get_world_mat(tex_key, Vector2.ONE, tint, false, false)
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	_tb._mats._register_mesh_for_batch(mi, true)
	mi.add_child(sb)
	_tb._mats._register_collider_for_batch(sb, true)

func _build_xc2_bridges() -> void:
	var g: Node3D = _tb._make_group("XC2_SkyBridgesAndWalkways")

	# 1. bridge_bakery_plaza_sky (Collinear Sill -> Mia-aligned Landing -> Mia Rooftop, 0 skew & 0 ZF2!)
	var b1_sill1: Vector3 = _tb._polar_v3(60.58, 81.65, _tb.UPPER_Y)
	var b1_end: Vector3 = _tb._bld_l2w(Vector3(12.0, _tb.MID_Y, 77.0), Vector2(10.0, 52.0), 0.20, Vector3(0.25, 8.472, 8.24))
	var b1_dir_xz: Vector3 = Vector3(b1_end.x - b1_sill1.x, 0.0, b1_end.z - b1_sill1.z).normalized()
	var b1_sill0: Vector3 = Vector3(b1_sill1.x, _tb.UPPER_Y + 0.032, b1_sill1.z) - b1_dir_xz * 1.62
	_build_sky_pergola_bridge(
		g, "Bridge_BakeryPlazaSky",
		b1_sill0, b1_sill1, b1_end, 3.20,
		[_tb._polar_v3(64.20, 81.65, _tb.MID_Y)],
		Color(0.98, 0.90, 0.78), true, 3
	)
	# Mia-aligned non-skewed rooftop connector landing (top 17.60m, bot 17.51m -> 0.03m over BridgeMouthApron 17.57m, 0.06m over bot 17.45m, 0.115m over CorniceZ_1!)
	var bk_land_yaw: float = rad_to_deg(atan2(10.0 - 12.0, 52.0 - 77.0))
	var bk_land_pos: Vector3 = _tb._bld_l2w(Vector3(12.0, _tb.MID_Y, 77.0), Vector2(10.0, 52.0), 0.20, Vector3(0.25, 8.40, 7.88))
	_tb._mats.add_solid_prop_box(g, "BakeryBridge_Landing_Deck", bk_land_pos + Vector3(0.0, -0.045, 0.0), Vector3(3.28, 0.09, 0.84), Vector3(0.0, bk_land_yaw, 0.0), "harbor_wood_pier", 2.4, Color(0.98, 0.94, 0.88), _tb.LAYER_WALKABLE, true)
	for sgn_bk: float in [-1.0, 1.0]:
		var bk_rail_pos: Vector3 = _tb._bld_l2w(Vector3(12.0, _tb.MID_Y, 77.0), Vector2(10.0, 52.0), 0.20, Vector3(0.25 + sgn_bk * 1.71, 8.40, 7.85))
		_tb._mats.add_solid_prop_box(g, "BakeryBridge_LandRail_%d" % int(sgn_bk), bk_rail_pos + Vector3(0.0, 0.94, 0.0), Vector3(0.22, 0.12, 0.74), Vector3(0.0, bk_land_yaw, 0.0), "wood_oak_furniture", 1.8, Color.WHITE, _tb.LAYER_SOLID | _tb.LAYER_GUARDRAIL, true)
		_tb._mats.add_world_collider_box(g, "BakeryBridge_LandGuard_%d" % int(sgn_bk), bk_rail_pos + Vector3(0.0, 0.50, 0.0), Vector3(0.22, 1.04, 0.74), bk_land_yaw, _tb.LAYER_GUARDRAIL, true)
	_tb._xc2_bridges.append({
		"id": "bridge_bakery_plaza_sky",
		"name_zh": "蜂蜜茶园跨街天桥",
		"waypoints": [Vector3(8.6, 18.0, 58.6), Vector3(9.9, 17.8, 64.1), Vector3(11.1, 17.6, 70.6)],
		"width_m": 3.2,
	})

	# 2. bridge_alchemy_guild_sky (Collinear Sill -> Guild Lobe -> Alchemy Rooftop, >= 0.04m clear of UpperRetain_1 Buttress/Cornice!)
	var b2_sill1: Vector3 = _tb._polar_v3(65.50, 14.80, _tb.UPPER_Y)
	var b2_end: Vector3 = _tb._bld_l2w(Vector3(76.0, _tb.MID_Y, 20.0), Vector2.ZERO, 0.20, Vector3(0.0, 8.80, 8.32))
	var b2_dir_xz: Vector3 = Vector3(b2_end.x - b2_sill1.x, 0.0, b2_end.z - b2_sill1.z).normalized()
	var b2_sill0: Vector3 = Vector3(b2_sill1.x, _tb.UPPER_Y + 0.032, b2_sill1.z) - b2_dir_xz * 1.68
	_build_sky_pergola_bridge(
		g, "Bridge_AlchemyGuildSky",
		b2_sill0, b2_sill1, b2_end, 3.20,
		[_tb._polar_v3(65.56, 14.80, _tb.MID_Y)],
		Color(0.84, 0.96, 0.86), true, 2
	)
	# Seamless Alchemy Rooftop threshold apron (top 18.032m, bot 17.942m, width 3.28m -> 0 gap & 0 ZF2!)
	var al_land_yaw: float = rad_to_deg(atan2(-76.0, -20.0))
	var al_land_pos: Vector3 = _tb._bld_l2w(Vector3(76.0, _tb.MID_Y, 20.0), Vector2.ZERO, 0.20, Vector3(0.0, 8.832, 7.94))
	_tb._mats.add_solid_prop_box(g, "AlchemyBridge_Landing_Deck", al_land_pos + Vector3(0.0, -0.045, 0.0), Vector3(3.28, 0.09, 0.92), Vector3(0.0, al_land_yaw, 0.0), "harbor_wood_pier", 2.4, Color(0.98, 0.94, 0.88), _tb.LAYER_WALKABLE, true)
	for sgn_al: float in [-1.0, 1.0]:
		var al_rail_pos: Vector3 = _tb._bld_l2w(Vector3(76.0, _tb.MID_Y, 20.0), Vector2.ZERO, 0.20, Vector3(sgn_al * 1.54, 8.80, 7.92))
		_tb._mats.add_solid_prop_box(g, "AlchemyBridge_LandRail_%d" % int(sgn_al), al_rail_pos + Vector3(0.0, 0.94, 0.0), Vector3(0.16, 0.12, 0.62), Vector3(0.0, al_land_yaw, 0.0), "wood_oak_furniture", 1.8, Color.WHITE, _tb.LAYER_SOLID | _tb.LAYER_GUARDRAIL, true)
		_tb._mats.add_world_collider_box(g, "AlchemyBridge_LandGuard_%d" % int(sgn_al), al_rail_pos + Vector3(0.0, 0.50, 0.0), Vector3(0.18, 1.04, 0.62), al_land_yaw, _tb.LAYER_GUARDRAIL, true)
	_tb._xc2_bridges.append({
		"id": "bridge_alchemy_guild_sky",
		"name_zh": "星露草药跨街花桥",
		"waypoints": [Vector3(58.5, 18.0, 15.5), Vector3(65.1, 18.0, 17.2), Vector3(68.8, 18.0, 18.1)],
		"width_m": 3.2,
	})

	# 3. bridge_tavern_manor_cliff (Tavern 2F Balcony [-61.8, 13.6, 26.8] -> Manor Lobe [-54.2, 18.0, 21.8])
	_build_tavern_manor_cliff_bridge(g)
	_tb._xc2_bridges.append({
		"id": "bridge_tavern_manor_cliff",
		"name_zh": "酒馆崖壁阶梯栈桥",
		"waypoints": [Vector3(-61.8, 13.6, 26.8), _tb._polar_v3(62.94, 159.5, _tb.UPPER_Y), Vector3(-54.2, 18.0, 21.8)],
		"width_m": 2.8,
	})

	# 4. bridge_waterfall_gorge_arch (Sleek arch over Waterfall Canal 2 at r = 53.8m, open sightline to Upper_Road!)
	var wf_p0: Vector3 = _tb._polar_v3(53.8, 132.8, _tb.UPPER_Y)
	var wf_mid: Vector3 = _tb._polar_v3(53.8, 138.0, _tb.UPPER_Y + 0.90)
	var wf_p1: Vector3 = _tb._polar_v3(53.8, 143.2, _tb.UPPER_Y)
	_build_waterfall_gorge_arch_bridge(g, wf_p0, wf_mid, wf_p1, 3.60)
	_tb._xc2_bridges.append({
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
	_tb._xc2_bridges.append({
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
	_tb._mats.add_solid_prop_box(sill_node, "Sill_Deck", Vector3(0.0, -0.045, 0.0), Vector3(width_m + 0.08, 0.09, sill_full_len), Vector3.ZERO, "plaza_flagstone", 2.4, Color(1.03, 1.00, 0.95), _tb.LAYER_WALKABLE, true)
	var s_rail_len: float = maxf(0.25, sill_len - 0.24)
	for sgn_s: float in [-1.0, 1.0]:
		var ssx: float = sgn_s * (width_m * 0.5 + 0.13)
		_tb._mats.add_solid_prop_box(sill_node, "SillRail_%d" % int(sgn_s), Vector3(ssx, 0.94, 0.06), Vector3(0.14, 0.12, s_rail_len), Vector3.ZERO, "wood_oak_furniture", 1.8, Color.WHITE, _tb.LAYER_SOLID | _tb.LAYER_GUARDRAIL, true)
		_tb._mats.add_solid_prop_box(sill_node, "SillGatePost_%d" % int(sgn_s), Vector3(ssx, 0.50, -sill_full_len * 0.5 + 0.12), Vector3(0.24, 1.06, 0.24), Vector3.ZERO, "timber_beam_dark", 1.6, Color.WHITE, _tb.LAYER_SOLID | _tb.LAYER_GUARDRAIL, true)
		_tb._mats.add_world_collider_box(sill_node, "SillGuardCol_%d" % int(sgn_s), Vector3(ssx, 0.50, 0.0), Vector3(0.22, 1.04, sill_full_len), 0.0, _tb.LAYER_GUARDRAIL, true)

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

	_tb._mats.add_solid_prop_box(span_root, "Main_Deck", Vector3(0.0, -0.12, -0.05), Vector3(width_m, 0.24, slope_len + 0.04), Vector3.ZERO, "harbor_wood_pier", 2.8, Color(0.98, 0.94, 0.88), _tb.LAYER_WALKABLE, true)
	for sgn: float in [-1.0, 1.0]:
		var sx: float = sgn * (width_m * 0.5 + 0.13)
		_tb._mats.add_solid_prop_box(span_root, "BridgeStringer_%d" % int(sgn), Vector3(sx, -0.18, 0.0), Vector3(0.18, 0.36, slope_len), Vector3.ZERO, "timber_beam_dark", 2.4, Color.WHITE, _tb.LAYER_SOLID, true)
		_tb._mats.add_solid_prop_box(span_root, "BridgeRail_%d" % int(sgn), Vector3(sx, 0.94, 0.0), Vector3(0.16, 0.12, slope_len), Vector3.ZERO, "wood_oak_furniture", 2.0, Color.WHITE, _tb.LAYER_SOLID | _tb.LAYER_GUARDRAIL, true)
		_tb._mats.add_world_collider_box(span_root, "BridgeGuardCol_%d" % int(sgn), Vector3(sx, 0.50, 0.0), Vector3(0.20, 1.04, slope_len), 0.0, _tb.LAYER_GUARDRAIL, true)
		var n_posts: int = maxi(3, pergola_bays + 2)
		for pi in range(n_posts):
			var pz: float = lerpf(-slope_len * 0.46, slope_len * 0.46, float(pi) / float(n_posts - 1))
			_tb._mats.add_solid_prop_box(span_root, "BalPost_%d_%d" % [int(sgn), pi], Vector3(sx, 0.43, pz), Vector3(0.10, 0.84, 0.10), Vector3.ZERO, "timber_beam_dark", 1.5, Color.WHITE, _tb.LAYER_SOLID | _tb.LAYER_GUARDRAIL, true)

	if with_pergola:
		var n_arch: int = maxi(2, pergola_bays + 1)
		for ai in range(n_arch):
			var az: float = lerpf(-slope_len * 0.44, slope_len * 0.44, float(ai) / float(n_arch - 1))
			for sgn_a: float in [-1.0, 1.0]:
				_tb._mats.add_solid_prop_box(span_root, "PergolaPost_Arch_%d_%d" % [ai, int(sgn_a)], Vector3(sgn_a * (width_m * 0.5 + 0.13), 1.85, az), Vector3(0.16, 1.66, 0.16), Vector3.ZERO, "timber_beam_dark", 1.8, Color.WHITE, _tb.LAYER_SOLID, true)
			_tb._mats.add_solid_prop_box(span_root, "PergolaCrossArch_%d" % ai, Vector3(0.0, 2.86, az), Vector3(width_m + 0.64, 0.16, 0.22), Vector3.ZERO, "timber_beam_dark", 2.0, Color.WHITE, _tb.LAYER_SOLID, true)
			_tb._mats.add_solid_prop_box(span_root, "PergolaGarland_%d" % ai, Vector3(0.0, 2.70, az), Vector3(width_m - 0.10, 0.12, 0.18), Vector3.ZERO, "grass_terrace_wheat", 1.2, flower_tint, _tb.LAYER_SOLID, true)
		for sgn_r: float in [-1.0, 1.0]:
			_tb._mats.add_solid_prop_box(span_root, "PergolaBeamAwning_%d" % int(sgn_r), Vector3(sgn_r * (width_m * 0.5 + 0.13), 2.74, 0.0), Vector3(0.20, 0.12, slope_len * 0.94), Vector3.ZERO, "wood_oak_furniture", 2.0, Color.WHITE, _tb.LAYER_SOLID, true)
		_tb._add_hanging_windbell(span_root, bname + "_Bell", Vector3(0.0, 2.78, 0.0), run * 0.2, 0.92)
		var l_node: Node3D = Node3D.new()
		l_node.name = "BridgePergolaLantern"
		l_node.position = Vector3(0.0, 2.42, slope_len * 0.24)
		span_root.add_child(l_node)
		Prop3DLibrary.add_3d_lantern(l_node, _tb._mats, "Lantern3D", Vector3.ZERO, 0.34, 0.42, 1.45, true)
		var ol: OmniLight3D = OmniLight3D.new()
		ol.name = "BridgeLight"
		ol.position = Vector3(0.0, -0.05, 0.0)
		ol.light_color = Color("#FFD68A")
		ol.light_energy = 1.45
		ol.omni_range = 10.5
		ol.shadow_enabled = false
		l_node.add_child(ol)
		_tb._lantern_lights.append({"light": ol, "base_energy": 1.45, "phase": run * 0.3})

	# Grounded Support Piers down to _tb.MID_Y - 0.10m + overhead timber knee-brace struts across Mid_Road_RingA!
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
			_tb._mats.add_solid_prop_box(br, "PierPost_%d_%d" % [pbi, int(sgn_p)], pp, Vector3(0.42, pier_h, 0.18), Vector3(0.0, yaw_deg, 0.0), "stone_foundation", 3.0, Color.WHITE, _tb.LAYER_SOLID, true)
			_tb._mats.add_solid_prop_box(br, "PierPlinth_%d_%d" % [pbi, int(sgn_p)], Vector3(pp.x, pbase.y + 0.24, pp.z), Vector3(0.64, 0.56, 0.30), Vector3(0.0, yaw_deg, 0.0), "curb_stone", 2.2, Color.WHITE, _tb.LAYER_SOLID, true)
			# Angled overhead timber knee-brace strut supporting span toward deck_end (> 6.4m above road)
			var brace_a: Vector3 = Vector3(pbase.x, beam_bot_y - 1.50, pbase.z) + right * (sgn_p * (width_m * 0.46))
			var t_fwd: float = clampf(t_proj + 0.34, t_proj + 0.12, 0.90)
			var deck_fwd: Vector3 = deck_start.lerp(deck_end, t_fwd)
			var brace_b: Vector3 = Vector3(deck_fwd.x, deck_fwd.y - 0.42, deck_fwd.z) + right * (sgn_p * (width_m * 0.46))
			var b_delta: Vector3 = brace_b - brace_a
			var b_hrun: float = maxf(0.4, Vector2(b_delta.x, b_delta.z).length())
			var b_pitch: float = rad_to_deg(atan2(b_delta.y, b_hrun))
			_tb._mats.add_solid_prop_box(br, "PierKneeBrace_%d_%d" % [pbi, int(sgn_p)], (brace_a + brace_b) * 0.5, Vector3(0.24, 0.24, b_delta.length()), Vector3(b_pitch, yaw_deg, 0.0), "timber_beam_dark", 2.0, Color.WHITE, _tb.LAYER_SOLID, true)
		_tb._mats.add_solid_prop_box(br, "PierSleeper_%d" % pbi, Vector3(pbase.x, pbase.y + 0.24, pbase.z), Vector3(width_m - 1.00, 0.56, 0.28), Vector3(0.0, yaw_deg, 0.0), "curb_stone", 2.2, Color.WHITE, _tb.LAYER_SOLID, true)
		_tb._mats.add_solid_prop_box(br, "PierCrossBeam_%d" % pbi, Vector3(pbase.x, (beam_top_y + beam_bot_y) * 0.5, pbase.z), Vector3(width_m + 0.48, 0.24, 0.22), Vector3(0.0, yaw_deg, 0.0), "timber_beam_dark", 2.2, Color.WHITE, _tb.LAYER_SOLID, true)
		_tb._record_audit("bridge_pier_%s_%d" % [bname.to_lower(), pbi], "landmark", Vector3(pbase.x, pbase.y, pbase.z), Vector3(width_m + 0.6, pier_h, 0.7), pbase.y, br)

	var mid_pt: Vector3 = (deck_start + deck_end) * 0.5
	_tb._record_audit("bridge_%s" % bname.to_lower(), "landmark", Vector3(mid_pt.x, mid_pt.y, mid_pt.z), Vector3(width_m, 0.3, slope_len), mid_pt.y, br)

func _build_tavern_manor_cliff_bridge(parent: Node3D) -> void:
	var br: Node3D = Node3D.new()
	br.name = "Bridge_TavernManorCliff"
	parent.add_child(br)

	var p_bal: Vector3 = Vector3(-61.8, 13.60, 26.8)
	# Stop stair cleanly outside _tb.MANOR_LOBE_R (62.90m) at r=62.94m so Upper_Deck_ManorLobe never clips treads
	var p_top: Vector3 = _tb._polar_v3(62.94, 159.5, _tb.UPPER_Y)
	var delta: Vector3 = p_top - p_bal
	var horiz: Vector2 = Vector2(delta.x, delta.z)
	var run: float = horiz.length()
	var fwd: Vector3 = Vector3(horiz.x, 0.0, horiz.y).normalized()
	var right: Vector3 = Vector3(-fwd.z, 0.0, fwd.x).normalized()
	var yaw_deg: float = rad_to_deg(atan2(-fwd.x, -fwd.z))

	# Small grounded 2F balcony connector landing at p_bal (-0.025m below 13.60m -> 0 ZF2 against 2F balcony!)
	var land_center: Vector3 = p_bal + fwd * 0.36
	_tb._mats.add_solid_prop_box(br, "TavernCliff_Landing_Deck", land_center + Vector3(0.0, -0.145, 0.0), Vector3(3.10, 0.24, 1.00), Vector3(0.0, yaw_deg, 0.0), "harbor_wood_pier", 2.4, Color(0.98, 0.94, 0.88), _tb.LAYER_WALKABLE, true)

	# 18-tread timber-stone Stair Flight outside _tb.MANOR_LOBE_R (62.90m) up to p_top (0 ZF2!)
	var st_bot: Vector3 = p_bal + fwd * 0.65 + Vector3(0.0, -0.025, 0.0)
	_tb._mats.add_stair_flight(br, "TavernManorSkyStair", st_bot, p_top - Vector3(0.0, 0.02, 0.0), 2.80, 18, "harbor_wood_pier", "timber_beam_dark", 2.4, true, true)
	_tb._add_stair_cheek_balustrades(br, "TavernManorSkyStair", st_bot + Vector3(0.0, 0.02, 0.0), p_top, 1.40)

	# Flush +0.025m Manor Rim Threshold Sill bridging 62.94 -> 62.10 onto Upper_Deck_ManorLobe (0 ZF2!)
	var rim_sill: Vector3 = _tb._polar_v3(62.54, 159.5, _tb.UPPER_Y + 0.012)
	_tb._mats.add_solid_prop_box(br, "ManorBridge_TopSill", rim_sill, Vector3(2.90, 0.026, 0.90), Vector3(0.0, yaw_deg, 0.0), "plaza_flagstone", 2.4, Color(1.03, 1.00, 0.95), _tb.LAYER_WALKABLE, true)

	# Grounded Support Bent centered directly under stair on Mid_Deck_ManorLobeApron (r ~ 64.9m, clear of Mid_Road_RingA!)
	var b_mid: Vector3 = (st_bot + p_top) * 0.5
	var p_in: Vector3 = st_bot.lerp(p_top, 0.48)
	var beam_top_y: float = p_in.y - 0.34
	var beam_bot_y: float = beam_top_y - 0.28
	var pier_top_y: float = beam_bot_y + 0.08
	var pier_h: float = pier_top_y - (_tb.MID_Y - 0.10)
	for sgn_p: float in [-1.0, 1.0]:
		var post_p: Vector3 = Vector3(p_in.x, (pier_top_y + _tb.MID_Y - 0.10) * 0.5, p_in.z) + right * (sgn_p * 1.42)
		_tb._mats.add_solid_prop_box(br, "CliffPier_In_%d" % int(sgn_p), post_p, Vector3(0.46, pier_h, 0.46), Vector3(0.0, yaw_deg, 0.0), "stone_foundation", 3.0, Color.WHITE, _tb.LAYER_SOLID, true)
	_tb._mats.add_solid_prop_box(br, "CliffBeam_In", Vector3(p_in.x, (beam_top_y + beam_bot_y) * 0.5, p_in.z), Vector3(3.40, 0.28, 0.52), Vector3(0.0, yaw_deg, 0.0), "timber_beam_dark", 2.2, Color.WHITE, _tb.LAYER_SOLID, true)
	_tb._record_audit("bridge_tavern_pier_in", "landmark", Vector3(p_in.x, _tb.MID_Y, p_in.z), Vector3(3.4, pier_h, 0.6), _tb.MID_Y, br)

	_tb._add_streetlamp(br, "TavernBridge_LampBot", _tb._polar_v3(61.40, 157.40, _tb.UPPER_Y), yaw_deg, true, 1.35, 10.5, 0.4)
	_tb._record_audit("bridge_tavern_manor_cliff", "landmark", Vector3(b_mid.x, b_mid.y, b_mid.z), Vector3(3.0, 0.3, run), b_mid.y, br)

func _build_waterfall_gorge_arch_bridge(parent: Node3D, p0: Vector3, p_mid: Vector3, p1: Vector3, width_m: float) -> void:
	var br: Node3D = Node3D.new()
	br.name = "Bridge_WaterfallGorgeArch"
	parent.add_child(br)

	# Start/end inside Canal2Bal gateway at +0.030m over UpperOuter_GorgeRimE/W (18.00m -> 0 ZF2!)
	var arch_p0: Vector3 = _tb._polar_v3(53.8, 134.10, _tb.UPPER_Y + 0.030)
	var arch_p1: Vector3 = _tb._polar_v3(53.8, 141.90, _tb.UPPER_Y + 0.030)
	var arch_pts: Array[Vector3] = []
	var segs: int = 8
	for i in range(segs + 1):
		var t: float = float(i) / float(segs)
		var xz_p: Vector3 = arch_p0.lerp(arch_p1, t)
		var arch_y: float = (_tb.UPPER_Y + 0.030) + sin(t * PI) * (p_mid.y - (_tb.UPPER_Y + 0.030))
		arch_pts.append(Vector3(xz_p.x, arch_y, xz_p.z))

	_build_curved_mitered_bridge_mesh(br, "WaterfallGorgeArch", arch_pts, width_m, "plaza_flagstone", "timber_beam_dark", true, true)

	# Grounded Stone Arch Abutments cleanly underneath Gorge Rim & Deck (16.92m..17.75m -> 0 ZF2!)
	for ap in [["AbutE", arch_p0], ["AbutW", arch_p1]]:
		var aa: Array = ap as Array
		var pt: Vector3 = aa[1] as Vector3
		_tb._mats.add_solid_prop_box(br, str(aa[0]), Vector3(pt.x, 17.335, pt.z), Vector3(3.8, 0.83, 2.0), Vector3(0.0, 90.0 - _tb.WATERFALL_ANG, 0.0), "water_stone_moss", 3.0, Color.WHITE, _tb.LAYER_SOLID, true)
		_tb._record_audit("bridge_wf_" + str(aa[0]).to_lower(), "landmark", Vector3(pt.x, _tb.UPPER_Y, pt.z), Vector3(3.8, 0.83, 2.0), _tb.UPPER_Y, br)

	_tb._add_streetlamp(br, "WaterfallArchLamp_E", p0 + Vector3(0.6, 0.0, 1.9), 45.0, true, 1.40, 11.0, 0.8)
	_tb._add_streetlamp(br, "WaterfallArchLamp_W", p1 + Vector3(-0.9, 0.0, -1.7), -135.0, true, 1.40, 11.0, 1.9)
	_tb._record_audit("bridge_waterfall_gorge_arch", "landmark", p_mid, Vector3(width_m, 0.4, p0.distance_to(p1)), p_mid.y, br)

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
		var apron_pos: Vector3 = Vector3(qp0.x, _tb.HARBOR_Y, qp0.z) - qdir * 0.78
		_tb._mats.add_solid_prop_box(br, "LagoonQuayStep_" + qtag, apron_pos + Vector3(0.0, -0.038, 0.0), Vector3(width_m + 0.64, 0.12, 1.44), Vector3(0.0, qyaw, 0.0), "plaza_flagstone", 2.4, Color(1.02, 0.99, 0.94), _tb.LAYER_WALKABLE, true)
		for sgn_q: float in [-1.0, 1.0]:
			var npos: Vector3 = apron_pos + qright * (sgn_q * (width_m * 0.5 + 0.24)) - qdir * 0.25
			_tb._mats.add_solid_prop_box(br, "LagoonQuayNewel_%s_%d" % [qtag, int(sgn_q)], npos + Vector3(0.0, 0.48, 0.0), Vector3(0.44, 1.08, 0.44), Vector3(0.0, qyaw, 0.0), "curb_stone", 2.0, Color.WHITE, _tb.LAYER_SOLID | _tb.LAYER_GUARDRAIL, true)

	# Central Over-Water Octagonal Harbor Gazebo Deck at [0.0, 1.2, 104.5] (0.35m thick -> bottom 0.85m, >= 0.07m clear of 0.925m bridge bottom!)
	_tb._mats.add_solid_cylinder(br, "HarborGazebo_Deck", gz_pos + Vector3(0.0, -0.35, 0.0), gz_r, 0.35, "harbor_wood_pier", 8, 2.8, Color(1.02, 0.98, 0.92), _tb.LAYER_WALKABLE, true)
	_tb._mats.add_solid_cylinder(br, "HarborGazebo_SubRim", gz_pos + Vector3(0.0, -0.54, 0.0), gz_r - 0.12, 0.16, "curb_stone", 8, 2.6, Color.WHITE, _tb.LAYER_SOLID, true)
	_add_harbor_shoreline_foam(br, gz_pos, gz_r)

	# 8 Grounded Stone Seabed Piers (-4.15m -> 0.20m below seabed -3.95m!) + Pavilion Posts at +-44/75/105/134/224/255/285/312 deg
	var post_angles_deg: Array[float] = [44.0, 75.0, 105.0, 134.0, 224.0, 255.0, 285.0, 312.0]
	for gi in range(post_angles_deg.size()):
		var deg_g: float = post_angles_deg[gi]
		var ga: float = deg_to_rad(deg_g)
		var px: float = gz_pos.x + cos(ga) * (gz_r - 0.34)
		var pz: float = gz_pos.z + sin(ga) * (gz_r - 0.34)
		var pier_h: float = (gz_pos.y - 0.48) - (_tb.SEABED_Y - 0.35)
		_tb._mats.add_solid_cylinder(br, "GazeboSeabedPier_%d" % gi, Vector3(px, _tb.SEABED_Y - 0.35, pz), 0.28, pier_h, "water_stone_moss", 8, 3.0, Color(0.88, 0.92, 0.90), _tb.LAYER_SOLID, true)
		_tb._mats.add_solid_prop_box(br, "GazeboPavilionPost_%d" % gi, Vector3(px, gz_pos.y + 1.55, pz), Vector3(0.18, 3.10, 0.18), Vector3.ZERO, "timber_beam_dark", 1.8, Color.WHITE, _tb.LAYER_SOLID, true)

	# Side rails strictly along the closed North & South bays (leaving East [-48..+44] & West [134..224] wide open!)
	for bay: Array in [[44.0, 75.0], [75.0, 105.0], [105.0, 134.0], [224.0, 255.0], [255.0, 285.0], [285.0, 312.0]]:
		var a0_r: float = deg_to_rad(float(bay[0]))
		var a1_r: float = deg_to_rad(float(bay[1]))
		var p_a: Vector3 = Vector3(gz_pos.x + cos(a0_r) * (gz_r - 0.34), gz_pos.y, gz_pos.z + sin(a0_r) * (gz_r - 0.34))
		var p_b: Vector3 = Vector3(gz_pos.x + cos(a1_r) * (gz_r - 0.34), gz_pos.y, gz_pos.z + sin(a1_r) * (gz_r - 0.34))
		var r_mid: Vector3 = (p_a + p_b) * 0.5
		var r_span: Vector3 = p_b - p_a
		var r_len: float = maxf(0.4, Vector2(r_span.x, r_span.z).length() - 0.22)
		var r_yaw: float = rad_to_deg(atan2(-r_span.z, r_span.x))
		var out_dir: Vector3 = Vector3(r_mid.x - gz_pos.x, 0.0, r_mid.z - gz_pos.z).normalized()
		_tb._mats.add_solid_prop_box(br, "GazeboRail_%.0f" % float(bay[0]), r_mid + Vector3(0.0, 0.92, 0.0), Vector3(r_len, 0.14, 0.12), Vector3(0.0, r_yaw, 0.0), "wood_oak_furniture", 1.6, Color.WHITE, _tb.LAYER_SOLID | _tb.LAYER_GUARDRAIL, true)
		_tb._mats.add_world_collider_box(br, "GazeboGuardCol_%.0f" % float(bay[0]), r_mid + out_dir * 0.14 + Vector3(0.0, 0.80, 0.0), Vector3(r_len + 0.44, 3.20, 0.40), r_yaw, _tb.LAYER_GUARDRAIL, true)

	Prop3DLibrary.add_3d_conical_turret(br, _tb._mats, "HarborGazebo_RoofCanopy", gz_pos + Vector3(0.0, 3.12, 0.0), Vector3(1.56, 0.95, 1.56), 22.5, "roof_slate_blue", Color(1.24, 1.36, 1.46))
	var soffit_mi: MeshInstance3D = _tb._mats.add_solid_cylinder(br, "HarborGazebo_EaveSoffit", gz_pos + Vector3(0.0, 3.04, 0.0), gz_r - 0.12, 0.10, "wood_oak_furniture", 8, 2.4, Color(1.16, 0.96, 0.72), 0, false)
	if soffit_mi != null:
		soffit_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		soffit_mi.material_override = _tb._mats.get_world_mat("wood_oak_furniture", Vector2(2.4, 2.4), Color(1.16, 0.96, 0.72), false, false, 0.07, Color(1.0, 0.84, 0.54))
		_tb._mats.mark_no_batch(soffit_mi)
	var gz_light: OmniLight3D = OmniLight3D.new()
	gz_light.name = "HarborGazeboWarmLight"
	gz_light.position = gz_pos + Vector3(0.0, 2.55, 0.0)
	gz_light.light_color = Color("#FFD688")
	gz_light.light_energy = 3.6
	gz_light.omni_range = 16.5
	gz_light.shadow_enabled = false
	br.add_child(gz_light)
	_tb._lantern_lights.append({"light": gz_light, "base_energy": 3.6, "phase": 1.1})
	_tb._add_hanging_windbell(br, "HarborGazeboBell", gz_pos + Vector3(0.0, 2.95, 0.0), 0.5, 1.10)
	_tb._record_audit("bridge_harbor_gazebo", "landmark", gz_pos, Vector3(gz_r * 2.0, 4.8, gz_r * 2.0), gz_pos.y, br)

	# Grounded Bridge Support Piers: at wi == 3 (HarborQuay_StairS promenade), place piers OUTSIDE the 6.0m HarborStair_S->CargoPier_Center axis!
	for wi in range(1, pts.size() - 1):
		if wi == 4:
			continue # Gazebo center already has 8 seabed piers
		if wi == 3:
			# Flanking arch piers at x=-15.8 (over LagoonW water edge) and x=-6.2 (east rim of HarborQuay_StairS) -> wide 8.8m x 2.42m open passage!
			for arch_p_spec in [
				["ArchFlankW", pts[2].lerp(pts[3], 0.62), _tb.HARBOR_Y - 0.35, pts[2], pts[3]],
				["ArchFlankE", pts[3].lerp(gz_pos, 0.44), _tb.HARBOR_Y - 0.35, pts[3], gz_pos],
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
					_tb._mats.add_solid_cylinder(br, "LagoonPier_%s_%d" % [af_tag, int(sgn_a)], ap_pos, 0.28, af_ph, "water_stone_moss", 8, 2.8, Color(0.90, 0.94, 0.92), _tb.LAYER_SOLID, true)
				_tb._mats.add_solid_prop_box(br, "LagoonPierCap_" + af_tag, Vector3(af_wp.x, (af_cap_top + af_cap_bot) * 0.5, af_wp.z), Vector3(width_m - 0.14, 0.24, 0.80), Vector3(0.0, af_yaw, 0.0), "curb_stone", 2.2, Color.WHITE, _tb.LAYER_SOLID, true)
				var ground_fy: float = _tb.HARBOR_Y if af_bot_y > -1.0 else _tb.SEABED_Y
				_tb._record_audit("bridge_lagoon_" + af_tag.to_lower(), "landmark", Vector3(af_wp.x, ground_fy, af_wp.z), Vector3(width_m, af_ph, 0.80), ground_fy, br)
			continue
		var wp: Vector3 = pts[wi]
		var bot_y: float = _tb.SEABED_Y - 0.35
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
			_tb._mats.add_solid_cylinder(br, "LagoonPier_%d_%d" % [wi, int(sgn_p)], ppos, 0.30, ph, "water_stone_moss", 8, 2.8, Color(0.90, 0.94, 0.92), _tb.LAYER_SOLID, true)
		_tb._mats.add_solid_prop_box(br, "LagoonPierCap_%d" % wi, Vector3(wp.x, (cap_top_y + cap_bot_y) * 0.5, wp.z), Vector3(width_m + 0.36, 0.24, 0.80), Vector3(0.0, yaw_p, 0.0), "curb_stone", 2.2, Color.WHITE, _tb.LAYER_SOLID, true)
		_tb._record_audit("bridge_lagoon_pier_%d" % wi, "landmark", Vector3(wp.x, _tb.SEABED_Y, wp.z), Vector3(width_m, ph, 0.80), _tb.SEABED_Y, br)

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
	sb_walk.collision_layer = _tb.LAYER_WALKABLE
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
		_tb._emit_quad_uv(st, lt0, lt1, rt1, rt0, n_top, Vector2(0.0, u0), Vector2(0.0, u1), Vector2(v_w, u1), Vector2(v_w, u0))
		_tb._emit_quad_uv(st, rb0, rb1, lb1, lb0, -n_top, Vector2(v_w, u0), Vector2(v_w, u1), Vector2(0.0, u1), Vector2(0.0, u0))

		var n_l: Vector3 = (lt0 - rt0).normalized()
		var n_r: Vector3 = -n_l
		_tb._emit_quad_uv(st, lb0, lt0, lt1, lb1, n_l, Vector2(u0, v_t), Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, v_t))
		_tb._emit_quad_uv(st, rb1, rt1, rt0, rb0, n_r, Vector2(u1, v_t), Vector2(u1, 0.0), Vector2(u0, 0.0), Vector2(u0, v_t))

		var shp: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
		shp.points = PackedVector3Array([lt0, rt0, lt1, rt1, lb0, rb0, lb1, rb1])
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.name = "DeckSegCol_%d" % i
		cs.shape = shp
		sb_walk.add_child(cs)

	# End caps
	_tb._emit_quad_uv(st, left_pts[0] - Vector3(0, thick, 0), right_pts[0] - Vector3(0, thick, 0), right_pts[0], left_pts[0], (pts[0] - pts[1]).normalized(), Vector2(0, 0.2), Vector2(1, 0.2), Vector2(1, 0), Vector2(0, 0))
	_tb._emit_quad_uv(st, right_pts[n_pts - 1] - Vector3(0, thick, 0), left_pts[n_pts - 1] - Vector3(0, thick, 0), left_pts[n_pts - 1], right_pts[n_pts - 1], (pts[n_pts - 1] - pts[n_pts - 2]).normalized(), Vector2(0, 0.2), Vector2(1, 0.2), Vector2(1, 0), Vector2(0, 0))

	st.generate_tangents()
	var deck_mesh: ArrayMesh = st.commit()
	var is_pier_wood: bool = (deck_tex == "harbor_wood_pier")
	var deck_mat: ShaderMaterial = _get_r42_soft_pier_wood_mat() if is_pier_wood else _tb._mats.get_world_mat(deck_tex, Vector2.ONE, Color(1.02, 0.98, 0.92), false, false)
	if deck_mesh != null and deck_mesh.get_surface_count() > 0:
		deck_mesh.surface_set_material(0, deck_mat)
	var deck_mi: MeshInstance3D = MeshInstance3D.new()
	deck_mi.name = prefix + "_Deck"
	deck_mi.mesh = deck_mesh
	if is_pier_wood:
		deck_mi.material_override = deck_mat
	deck_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	deck_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(deck_mi)
	if is_pier_wood:
		_tb._mats.mark_no_batch(deck_mi)
	else:
		_tb._mats._register_mesh_for_batch(deck_mi, true)
	deck_mi.add_child(sb_walk)
	_tb._mats._register_collider_for_batch(sb_walk, true)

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
			_tb._mats.add_solid_prop_box(parent, "%s_Post_%d_%d" % [prefix, int(sgn_r), pk], pp + Vector3(0.0, post_cy_off, 0.0), Vector3(post_w, post_h_vis, post_w), Vector3(0.0, p_yaw, 0.0), post_tex, 1.8, Color.WHITE, _tb.LAYER_SOLID | _tb.LAYER_GUARDRAIL, true)
			_tb._mats.add_solid_prop_box(parent, "%s_PostBracket_%d_%d" % [prefix, int(sgn_r), pk], pp - out_n * 0.07 + Vector3(0.0, -0.12, 0.0), Vector3(0.22, 0.12, 0.14), Vector3(0.0, p_yaw, 0.0), post_tex, 1.4, Color.WHITE, _tb.LAYER_SOLID, true)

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
			_tb._mats.add_solid_prop_box(parent, "%s_Rail_%d_%d" % [prefix, int(sgn_r), bk], b_mid + Vector3(0.0, rail_y_off, 0.0), Vector3(rail_thick_w, 0.10 if slim_arch else 0.12, bay_inner), Vector3(b_pitch, b_yaw, 0.0), rail_tex, 2.0, Color.WHITE, _tb.LAYER_SOLID | _tb.LAYER_GUARDRAIL, true)
			_tb._mats.add_solid_prop_box(parent, "%s_RailCurb_%d_%d" % [prefix, int(sgn_r), bk], b_mid + Vector3(0.0, curb_y_off, 0.0), Vector3(rail_thick_w, curb_h, bay_inner), Vector3(b_pitch, b_yaw, 0.0), post_tex, 2.0, Color.WHITE, _tb.LAYER_SOLID | _tb.LAYER_GUARDRAIL, true)
			var guard_out: Vector3 = Vector3(cos(deg_to_rad(b_yaw)), 0.0, -sin(deg_to_rad(b_yaw))) * (sgn_r * 0.09)
			_tb._mats.add_world_collider_box(parent, "%s_GuardCol_%d_%d" % [prefix, int(sgn_r), bk], b_mid + guard_out + Vector3(0.0, 0.98, 0.0), Vector3(0.42, 2.40, blen + 0.16), b_yaw, _tb.LAYER_GUARDRAIL, true)


# ---------------------------------------------------------------------------
# 6 Xenoblade 2 Jumpable Crate / Awning / Ledge Parkour Routes
# ---------------------------------------------------------------------------

func _build_parkour_routes() -> void:
	var g: Node3D = _tb._make_group("XC2_ParkourRoutes")

	# Route 1: Harbor Cargo Stacks -> Dock Shed Awning -> Harbor Lighthouse Balcony (+4.20m, >= 0.4m clear of Lighthouse shaft)
	var pk1_ctr := Vector3(-54.0, 4.20, 80.30)
	_build_single_parkour_route(g, "parkour_harbor_lighthouse", "海湾灯塔货箱跳跳乐", _tb.HARBOR_Y, Vector3(-47.4, _tb.HARBOR_Y, 81.8), [
		{"pos": Vector3(-48.8, 0.70, 80.9), "size": Vector2(1.35, 1.35), "yaw": 10.0, "kind": "crate"},
		{"pos": Vector3(-50.3, 1.40, 79.4), "size": Vector2(1.35, 1.35), "yaw": 15.0, "kind": "crate"},
		{"pos": Vector3(-51.8, 2.10, 77.3), "size": Vector2(1.65, 1.55), "yaw":  0.0, "kind": "awning"},
		{"pos": Vector3(-54.4, 2.80, 77.2), "size": Vector2(1.35, 1.35), "yaw":  0.0, "kind": "crate"},
		{"pos": Vector3(-56.9, 3.50, 79.4), "size": Vector2(1.35, 1.35), "yaw":  0.0, "kind": "crate"},
		{"pos": pk1_ctr, "stand_pos": pk1_ctr + Vector3(-0.88, 0.0, 0.88), "size": Vector2(4.00, 4.00), "yaw": 0.0, "kind": "balcony"},
	])

	# Route 2: Smithy Alley Crates -> Forge Awning -> Hawk Smithy East 2F Balcony (+13.20m)
	var sm_yaw_deg: float = rad_to_deg(atan2(74.0, 25.0))
	var pk2_ctr: Vector3 = _tb._bld_l2w(Vector3(-74.0, _tb.MID_Y, -25.0), Vector2.ZERO, 0.0, Vector3(12.8, 4.20, -5.0))
	var pk2_stand: Vector3 = _tb._bld_l2w(Vector3(-74.0, _tb.MID_Y, -25.0), Vector2.ZERO, 0.0, Vector3(12.8 - 0.88, 4.20, -5.0 + 0.88))
	_build_single_parkour_route(g, "parkour_smithy_alley", "霍克铁匠铺檐角跳跳乐", _tb.MID_Y, _tb._bld_l2w(Vector3(-74.0, _tb.MID_Y, -25.0), Vector2(0.0, 0.0), 0.0, Vector3(11.4, 0.0, 7.2)), [
		{"pos": _tb._bld_l2w(Vector3(-74.0, _tb.MID_Y, -25.0), Vector2.ZERO, 0.0, Vector3(11.4, 0.70, 5.6)), "size": Vector2(1.5, 1.5), "yaw": sm_yaw_deg, "kind": "crate"},
		{"pos": _tb._bld_l2w(Vector3(-74.0, _tb.MID_Y, -25.0), Vector2.ZERO, 0.0, Vector3(11.4, 1.40, 3.8)), "size": Vector2(1.5, 1.5), "yaw": sm_yaw_deg + 8.0, "kind": "crate"},
		{"pos": _tb._bld_l2w(Vector3(-74.0, _tb.MID_Y, -25.0), Vector2.ZERO, 0.0, Vector3(11.6, 2.10, 1.7)), "size": Vector2(1.8, 2.0), "yaw": sm_yaw_deg, "kind": "awning"},
		{"pos": _tb._bld_l2w(Vector3(-74.0, _tb.MID_Y, -25.0), Vector2.ZERO, 0.0, Vector3(11.4, 2.80,-0.2)), "size": Vector2(1.5, 1.5), "yaw": sm_yaw_deg - 6.0, "kind": "crate"},
		{"pos": _tb._bld_l2w(Vector3(-74.0, _tb.MID_Y, -25.0), Vector2.ZERO, 0.0, Vector3(11.4, 3.50,-2.0)), "size": Vector2(1.5, 1.5), "yaw": sm_yaw_deg, "kind": "crate"},
		{"pos": pk2_ctr, "stand_pos": pk2_stand, "size": Vector2(4.20, 4.20), "yaw": sm_yaw_deg, "kind": "balcony"},
	])

	# Route 3: Bakery Side Crates -> Timber Canopy -> Mia Bakery East 2F Balcony (+13.40m)
	var bk_yaw_deg: float = rad_to_deg(atan2(10.0 - 12.0, 52.0 - 77.0))
	var pk3_ctr: Vector3 = _tb._bld_l2w(Vector3(12.0, _tb.MID_Y, 77.0), Vector2(10.0, 52.0), 0.0, Vector3(11.52, 4.40, -5.1))
	var pk3_stand: Vector3 = _tb._bld_l2w(Vector3(12.0, _tb.MID_Y, 77.0), Vector2(10.0, 52.0), 0.0, Vector3(10.92, 4.40, -5.1))
	_build_single_parkour_route(g, "parkour_bakery_crates", "米娅面包坊外墙跳跳乐", _tb.MID_Y, _tb._bld_l2w(Vector3(12.0, _tb.MID_Y, 77.0), Vector2(10.0, 52.0), 0.0, Vector3(10.4, 0.0, 6.8)), [
		{"pos": _tb._bld_l2w(Vector3(12.0, _tb.MID_Y, 77.0), Vector2(10.0, 52.0), 0.0, Vector3(10.4, 0.70, 5.2)), "size": Vector2(1.5, 1.5), "yaw": bk_yaw_deg, "kind": "crate"},
		{"pos": _tb._bld_l2w(Vector3(12.0, _tb.MID_Y, 77.0), Vector2(10.0, 52.0), 0.0, Vector3(10.4, 1.40, 3.4)), "size": Vector2(1.5, 1.5), "yaw": bk_yaw_deg - 8.0, "kind": "crate"},
		{"pos": _tb._bld_l2w(Vector3(12.0, _tb.MID_Y, 77.0), Vector2(10.0, 52.0), 0.0, Vector3(10.5, 2.10, 1.3)), "size": Vector2(1.8, 2.0), "yaw": bk_yaw_deg, "kind": "awning"},
		{"pos": _tb._bld_l2w(Vector3(12.0, _tb.MID_Y, 77.0), Vector2(10.0, 52.0), 0.0, Vector3(10.4, 2.85,-0.5)), "size": Vector2(1.4, 1.4), "yaw": bk_yaw_deg + 6.0, "kind": "crate"},
		{"pos": _tb._bld_l2w(Vector3(12.0, _tb.MID_Y, 77.0), Vector2(10.0, 52.0), 0.0, Vector3(10.4, 3.60,-2.1)), "size": Vector2(1.4, 1.4), "yaw": bk_yaw_deg, "kind": "crate"},
		{"pos": pk3_ctr, "stand_pos": pk3_stand, "size": Vector2(3.70, 3.70), "yaw": bk_yaw_deg, "kind": "balcony"},
	])

	# Route 4: North Gate Parapet Climb -> North Curtain Wall Parapet Bastion (+14.50m)
	var pk4_ctr := Vector3(24.2, 14.50, -84.2)
	_build_single_parkour_route(g, "parkour_north_parapet", "北门城墙垛口攀登线", _tb.MID_Y, Vector3(11.3, _tb.MID_Y, -87.4), [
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
	_build_single_parkour_route(g, "parkour_east_arena", "东演武场瞭望台攀登线", _tb.MID_Y, Vector3(80.2, _tb.MID_Y, -30.5), [
		{"pos": Vector3(81.5,  9.70, -30.0), "size": Vector2(1.45, 1.45), "yaw":  0.0, "kind": "crate"},
		{"pos": Vector3(83.2, 10.45, -29.2), "size": Vector2(1.45, 1.45), "yaw":  0.0, "kind": "crate"},
		{"pos": Vector3(84.9, 11.20, -28.0), "size": Vector2(1.65, 1.65), "yaw":  0.0, "kind": "awning"},
		{"pos": Vector3(86.8, 12.00, -26.4), "size": Vector2(1.45, 1.45), "yaw":  0.0, "kind": "crate"},
		{"pos": Vector3(84.8, 12.85, -25.8), "size": Vector2(1.45, 1.45), "yaw":  0.0, "kind": "crate"},
		{"pos": Vector3(83.0, 13.70, -25.1), "size": Vector2(1.45, 1.45), "yaw":  0.0, "kind": "crate"},
		{"pos": pk5_ctr, "stand_pos": pk5_ctr + Vector3(-0.88, 0.0, 0.88), "size": Vector2(4.00, 4.00), "yaw": 0.0, "kind": "balcony"},
	])

	# Route 6: Crown Windmill Inner-Crown Stone Ledges -> Elevated Windmill Vista Deck (+27.20m, >= 2.1m clear inside CrownBal & >= 9m clear of Windbell Chapel!)
	var wm_steps: Array = []
	var wm_specs: Array = [
		[184.0, 24.64, 1.70, "ledge",   5.10],
		[154.0, 25.28, 1.70, "ledge",   5.30],
		[118.0, 25.92, 1.70, "ledge",   6.00],
		[ 86.0, 26.56, 1.70, "ledge",   5.65],
		[ 56.0, 27.20, 4.20, "balcony", 6.50],
	]
	for ws in wm_specs:
		var wa: Array = ws as Array
		var ang_r: float = deg_to_rad(float(wa[0]))
		var r_wm: float = float(wa[4])
		var sz_f: float = float(wa[2])
		var wyaw: float = -float(wa[0]) + 90.0
		var wpos: Vector3 = Vector3(_tb.WINDMILL_POS.x + cos(ang_r) * r_wm, float(wa[1]), _tb.WINDMILL_POS.z + sin(ang_r) * r_wm)
		var step_d: Dictionary = {"pos": wpos, "size": Vector2(sz_f, sz_f), "yaw": wyaw, "kind": str(wa[3])}
		if str(wa[3]) == "balcony":
			var yr_w: float = deg_to_rad(wyaw)
			var l_st := Vector3(-0.88, 0.0, 0.88)
			step_d["stand_pos"] = wpos + Vector3(l_st.x * cos(yr_w) + l_st.z * sin(yr_w), 0.0, -l_st.x * sin(yr_w) + l_st.z * cos(yr_w))
		wm_steps.append(step_d)
	_build_single_parkour_route(g, "parkour_crown_windmill", "顶冠巨风车观景高台", _tb.CROWN_Y, Vector3(12.2, _tb.CROWN_Y, -16.4), wm_steps)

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
		_tb._mats.add_solid_prop_box(
			route_root, sn_prefix + "_Walk",
			Vector3(pos.x, top_y - cap_h * 0.5, pos.z), Vector3(sz_xz.x, cap_h, sz_xz.y),
			Vector3(0.0, yaw_d, 0.0), cap_tex, 1.6, Color(1.03, 1.00, 0.94), _tb.LAYER_WALKABLE, true
		)

		if kind == "balcony":
			# Chunky solid 2-tier cargo-crate / stone masonry core + stout corner piers, stacked crates & back-outer rim curb (0 ZF2!)
			var yr: float = deg_to_rad(yaw_d)
			_tb._mats.add_solid_prop_box(
				route_root, sn_prefix + "_Frame",
				Vector3(pos.x, top_y - cap_h - 0.10, pos.z), Vector3(sz_xz.x - 0.18, 0.22, sz_xz.y - 0.18),
				Vector3(0.0, yaw_d, 0.0), "timber_beam_dark", 1.8, Color.WHITE, _tb.LAYER_SOLID, true
			)
			var core_bot: float = ground_y - 0.12
			var core_top: float = top_y - cap_h - 0.18
			var core_h: float = maxf(0.40, core_top - core_bot)
			var h_lo: float = core_h * 0.56
			var h_hi: float = core_h - h_lo + 0.04
			var lower_tex: String = "stone_foundation" if "windmill" in rid else "market_fruit_crates"
			var upper_tex: String = "timber_beam_dark" if "windmill" in rid else "wood_oak_furniture"
			_tb._mats.add_solid_prop_box(
				route_root, sn_prefix + "_CoreLo",
				Vector3(pos.x, core_bot + h_lo * 0.5, pos.z),
				Vector3(sz_xz.x * 0.86, h_lo, sz_xz.y * 0.86),
				Vector3(0.0, yaw_d, 0.0), lower_tex, 1.8, Color(0.95, 0.90, 0.84), _tb.LAYER_SOLID, true
			)
			_tb._mats.add_solid_prop_box(
				route_root, sn_prefix + "_CoreHi",
				Vector3(pos.x, core_bot + h_lo - 0.04 + h_hi * 0.5, pos.z),
				Vector3(sz_xz.x * 0.78, h_hi, sz_xz.y * 0.78),
				Vector3(0.0, yaw_d, 0.0), upper_tex, 1.8, Color(0.96, 0.91, 0.85), _tb.LAYER_SOLID, true
			)
			var post_h: float = (top_y - cap_h - 0.02) - (ground_y - 0.06)
			var post_cy: float = (ground_y - 0.06) + post_h * 0.5
			var hx: float = sz_xz.x * 0.5 - 0.20
			var hz: float = sz_xz.y * 0.5 - 0.20
			for sx: float in [-hx, hx]:
				for sz: float in [-hz, hz]:
					var wx: float = pos.x + sx * cos(yr) + sz * sin(yr)
					var wz: float = pos.z - sx * sin(yr) + sz * cos(yr)
					_tb._mats.add_solid_prop_box(
						route_root, "%s_Pier_%.0f_%.0f" % [sn_prefix, sx * 10.0, sz * 10.0],
						Vector3(wx, post_cy, wz), Vector3(0.32, post_h, 0.32),
						Vector3(0.0, yaw_d, 0.0), "timber_beam_dark", 1.8, Color.WHITE, _tb.LAYER_SOLID, true
					)
			var mid_brace_y: float = ground_y + (top_y - ground_y) * 0.52
			var cx_z_off: float = sz_xz.y * 0.5 - 0.13
			var cx_x_off: float = sz_xz.x * 0.5 - 0.13
			for side_z: float in [-cx_z_off, cx_z_off]:
				var bx: float = pos.x + side_z * sin(yr)
				var bz: float = pos.z + side_z * cos(yr)
				_tb._mats.add_solid_prop_box(
					route_root, "%s_CrossZ_%.0f" % [sn_prefix, side_z * 10.0],
					Vector3(bx, mid_brace_y + 0.10, bz), Vector3(sz_xz.x - 0.72, 0.16, 0.16),
					Vector3(0.0, yaw_d, 0.0), "wood_oak_furniture", 1.8, Color.WHITE, _tb.LAYER_SOLID, true
				)
			for side_x: float in [-cx_x_off, cx_x_off]:
				var bx2: float = pos.x + side_x * cos(yr)
				var bz2: float = pos.z - side_x * sin(yr)
				_tb._mats.add_solid_prop_box(
					route_root, "%s_CrossX_%.0f" % [sn_prefix, side_x * 10.0],
					Vector3(bx2, mid_brace_y - 0.10, bz2), Vector3(0.16, 0.16, sz_xz.y - 0.72),
					Vector3(0.0, yaw_d, 0.0), "wood_oak_furniture", 1.8, Color.WHITE, _tb.LAYER_SOLID, true
				)
			# Decorative 2-crate stacked cargo cluster at back-left corner local (-1.30, 0, -1.30) + 0.26m back-outer rim curb
			var cr1_lx: float = -1.30
			var cr1_lz: float = -1.30
			var cr1_wx: float = pos.x + cr1_lx * cos(yr) + cr1_lz * sin(yr)
			var cr1_wz: float = pos.z - cr1_lx * sin(yr) + cr1_lz * cos(yr)
			_tb._mats.add_solid_prop_box(
				route_root, sn_prefix + "_CrateStackLo",
				Vector3(cr1_wx, top_y + 0.305, cr1_wz), Vector3(0.72, 0.66, 0.72),
				Vector3(0.0, yaw_d + 5.0, 0.0), "market_fruit_crates", 1.6, Color(1.02, 0.98, 0.92), _tb.LAYER_SOLID, true
			)
			var cr2_lx: float = -1.28
			var cr2_lz: float = -1.32
			var cr2_wx: float = pos.x + cr2_lx * cos(yr) + cr2_lz * sin(yr)
			var cr2_wz: float = pos.z - cr2_lx * sin(yr) + cr2_lz * cos(yr)
			_tb._mats.add_solid_prop_box(
				route_root, sn_prefix + "_CrateStackHi",
				Vector3(cr2_wx, top_y + 0.850, cr2_wz), Vector3(0.50, 0.48, 0.50),
				Vector3(0.0, yaw_d - 16.0, 0.0), "wood_oak_furniture", 1.4, Color(0.98, 0.92, 0.84), _tb.LAYER_SOLID, true
			)
			var curb_lx: float = sz_xz.x * 0.5 - 0.13
			var curb_wx: float = pos.x + curb_lx * cos(yr)
			var curb_wz: float = pos.z - curb_lx * sin(yr)
			_tb._mats.add_solid_prop_box(
				route_root, sn_prefix + "_RimCurb",
				Vector3(curb_wx, top_y + 0.10, curb_wz), Vector3(0.18, 0.26, sz_xz.y - 0.26),
				Vector3(0.0, yaw_d, 0.0), "timber_beam_dark", 1.8, Color.WHITE, _tb.LAYER_SOLID, true
			)
		elif kind == "awning":
			_tb._mats.add_solid_prop_box(
				route_root, sn_prefix + "_Frame",
				Vector3(pos.x, top_y - cap_h - 0.10, pos.z), Vector3(sz_xz.x - 0.06, 0.16, sz_xz.y - 0.06),
				Vector3(0.0, yaw_d, 0.0), "timber_beam_dark", 1.8, Color.WHITE, _tb.LAYER_SOLID, true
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
					_tb._mats.add_solid_prop_box(
						route_root, "%s_Post_%.0f_%.0f" % [sn_prefix, sx * 10.0, sz * 10.0],
						Vector3(wx, post_cy, wz), Vector3(0.26, post_h, 0.26),
						Vector3(0.0, yaw_d, 0.0), "timber_beam_dark", 1.8, Color.WHITE, _tb.LAYER_SOLID, true
					)
			_tb._mats.add_solid_prop_box(
				route_root, sn_prefix + "_BraceTie",
				Vector3(pos.x, top_y - cap_h - 0.42, pos.z), Vector3(sz_xz.x - 0.26, 0.16, sz_xz.y - 0.26),
				Vector3(0.0, yaw_d, 0.0), "wood_oak_furniture", 1.8, Color.WHITE, _tb.LAYER_SOLID, true
			)
		else:
			# Solid grounded crate / stone plinth from ground_y - 0.06 up to top_y - cap_h - 0.02 (0 ZF2!)
			var body_top: float = top_y - cap_h - 0.02
			var body_bot: float = ground_y - 0.06
			var body_h: float = maxf(0.32, body_top - body_bot)
			var body_tex: String = "stone_foundation" if kind == "ledge" else "wood_oak_furniture"
			_tb._mats.add_solid_prop_box(
				route_root, sn_prefix + "_Body",
				Vector3(pos.x, body_bot + body_h * 0.5, pos.z),
				Vector3(sz_xz.x - 0.08, body_h, sz_xz.y - 0.08),
				Vector3(0.0, yaw_d, 0.0), body_tex, 1.8, Color(0.95, 0.90, 0.84), _tb.LAYER_SOLID, true
			)

		_tb._record_audit("%s_s%d" % [rid, si], "prop", Vector3(pos.x, ground_y, pos.z), Vector3(sz_xz.x, top_y - ground_y, sz_xz.y), ground_y, route_root)

	var goal_pos: Vector3 = step_tops[step_tops.size() - 1]
	_tb._parkour_routes.append({
		"id": rid,
		"name_zh": name_zh,
		"start_pos": start_pos,
		"step_tops": step_tops,
		"goal_pos": goal_pos,
	})

func _build_treasure_chests() -> void:
	var g: Node3D = _tb._make_group("XC2_TreasureChests")

	var sm_yaw_ch: float = rad_to_deg(atan2(74.0, 25.0))
	var wm_yr_ch: float = deg_to_rad(34.0)
	var wm_ctr_ch := Vector3(_tb.WINDMILL_POS.x + cos(deg_to_rad(56.0)) * 6.50, 27.20, _tb.WINDMILL_POS.z + sin(deg_to_rad(56.0)) * 6.50)
	var wm_ch_pos := wm_ctr_ch + Vector3(0.68 * cos(wm_yr_ch) - 0.68 * sin(wm_yr_ch), 0.0, -0.68 * sin(wm_yr_ch) - 0.68 * cos(wm_yr_ch))

	var specs: Array = [
		# 4 Rooftop Gardens (attached for interior cutaway hiding below 2F!)
		{"id": "Chest_01", "name_zh": "蜂蜜茶园屋顶宝箱", "space": "mia_bakery",      "floor_idx": 2, "att_bid": "mia_bakery",      "att_fl": 2, "yaw": -175.0, "gold": 180, "item_id": "honey_bread", "item_name": "蜂蜜烤面包",
			"pos": _tb._bld_l2w(Vector3(12.0, 9.0, 77.0), Vector2(10.0, 52.0), 0.20, Vector3(4.5, 8.40, -3.5))},
		{"id": "Chest_02", "name_zh": "星露药园屋顶宝箱", "space": "alchemy_atelier", "floor_idx": 2, "att_bid": "alchemy_atelier", "att_fl": 2, "yaw": -105.0, "gold": 220, "item_id": "wind_elixir", "item_name": "晨风圣露",
			"pos": _tb._bld_l2w(Vector3(76.0, 9.0, 20.0), Vector2(0.0, 0.0),   0.20, Vector3(-4.5, 8.80, -3.5))},
		{"id": "Chest_03", "name_zh": "总行会星台宝箱",   "space": "guild_hall",      "floor_idx": 2, "att_bid": "guild_hall",      "att_fl": 2, "yaw":  -44.0, "gold": 320, "item_id": "wind_elixir", "item_name": "晨风圣露",
			"pos": _tb._bld_l2w(Vector3(45.0, 18.0, 16.0), Vector2(26.0, 36.0), 0.20, Vector3(5.5, 9.20, -3.5))},
		{"id": "Chest_04", "name_zh": "玫瑰空中花园宝箱", "space": "mayor_manor",     "floor_idx": 2, "att_bid": "mayor_manor",     "att_fl": 2, "yaw":   44.0, "gold": 350, "item_id": "hi_potion",   "item_name": "高级回春药",
			"pos": _tb._bld_l2w(Vector3(-45.0, 18.0, 12.0), Vector2(-26.0, 32.0), 0.20, Vector3(-5.0, 8.80, -3.5))},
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
			"pos": _tb._bld_l2w(Vector3(-74.0, _tb.MID_Y, -25.0), Vector2.ZERO, 0.0, Vector3(13.48, 4.20, -5.68))},
		{"id": "Chest_13", "name_zh": "风铃喷泉西角宝箱", "space": "exterior", "floor_idx": 0, "att_bid": "", "att_fl": -99, "yaw":  45.0, "gold": 120, "item_id": "herb",        "item_name": "治疗草药",
			"pos": Vector3(-10.2, 18.00, 53.2)},
		{"id": "Chest_14", "name_zh": "水车东栈桥尽头宝箱","space": "exterior","floor_idx": 0, "att_bid": "", "att_fl": -99, "yaw": -105.0,"gold": 160, "item_id": "honey_bread", "item_name": "蜂蜜烤面包",
			"pos": Vector3(31.84, 0.06, 118.81)},
		{"id": "Chest_15", "name_zh": "圣堂北花园宝箱",   "space": "exterior", "floor_idx": 0, "att_bid": "", "att_fl": -99, "yaw":   0.0, "gold": 300, "item_id": "ether",       "item_name": "魔力以太",
			"pos": Vector3(-11.4, 24.00, -22.8)},
	]

	var gold_pile_mat: ShaderMaterial = _tb._mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.38, 1.12, 0.34), false, false, 1.45, Color(1.0, 0.84, 0.22))
	var ruby_gem_mat: ShaderMaterial = _tb._mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.30, 0.22, 0.30), false, false, 1.65, Color(1.0, 0.20, 0.32))
	var sparkle_mat: ShaderMaterial = _tb._mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.45, 1.28, 0.55), false, false, 1.90, Color(1.0, 0.92, 0.45))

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
		_tb._mats.mark_no_batch(root)

		# Solid wooden chest base + brass banding + front lock plate (>= 0.03m clear on all parallel faces -> 0 ZF2!)
		_tb._mats.add_solid_prop_box(root, "ChestBase", Vector3(0.0, 0.17, 0.0), Vector3(0.96, 0.34, 0.62), Vector3.ZERO, "wood_oak_furniture", 1.2, Color(0.84, 0.62, 0.40), _tb.LAYER_SOLID, false)
		for bx: float in [-0.36, 0.36]:
			_tb._mats.add_solid_prop_box(root, "BrassBand_%.2f" % bx, Vector3(bx, 0.20, 0.0), Vector3(0.08, 0.34, 0.66), Vector3.ZERO, "plaster_warm_ochre", 0.6, Color(1.28, 1.04, 0.42), _tb.LAYER_SOLID, false)
		_tb._mats.add_solid_prop_box(root, "BrassLock", Vector3(0.0, 0.28, 0.33), Vector3(0.16, 0.16, 0.05), Vector3.ZERO, "plaster_warm_ochre", 0.5, Color(1.32, 1.08, 0.46), _tb.LAYER_SOLID, false)

		# Hinged LidPivot (swings open 0 -> -105 deg on open_treasure_chest!)
		var lid_piv: Node3D = Node3D.new()
		lid_piv.name = "LidPivot"
		lid_piv.position = Vector3(0.0, 0.37, -0.31)
		root.add_child(lid_piv)

		var lid_mi: MeshInstance3D = MeshInstance3D.new()
		lid_mi.name = "ChestLid"
		lid_mi.mesh = _tb._mats.make_box_mesh(Vector3(0.98, 0.22, 0.64), "wood_oak_furniture", 1.2, Color(0.90, 0.68, 0.44))
		lid_mi.position = Vector3(0.0, 0.11, 0.31)
		lid_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		lid_piv.add_child(lid_mi)

		for lbx: float in [-0.36, 0.36]:
			var band_mi: MeshInstance3D = MeshInstance3D.new()
			band_mi.name = "LidBrass_%.2f" % lbx
			band_mi.mesh = _tb._mats.make_box_mesh(Vector3(0.08, 0.22, 0.68), "plaster_warm_ochre", 0.6, Color(1.28, 1.04, 0.42))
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
			g_mi.mesh = _tb._mats._build_uv_box_mesh(gpa[2] as Vector3, 0.5, 0.5, ruby_gem_mat if bool(gpa[4]) else gold_pile_mat)
			g_mi.position = gpa[1] as Vector3
			g_mi.rotation_degrees = gpa[3] as Vector3
			g_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			gold_int.add_child(g_mi)

		# Glowing Golden Jewel revealed inside when opened
		var gem_mi: MeshInstance3D = MeshInstance3D.new()
		gem_mi.name = "TreasureGem"
		gem_mi.mesh = _tb._mats._build_uv_box_mesh(Vector3(0.20, 0.20, 0.20), 0.5, 0.5, _tb._mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.38, 1.18, 0.48), false, false, 1.85, Color(1.0, 0.88, 0.36)))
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
			sp_mi.mesh = _tb._mats._build_uv_box_mesh(Vector3(0.075, 0.075, 0.075), 0.5, 0.5, sparkle_mat)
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
		col_b.collision_layer = _tb.LAYER_SOLID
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
		_tb._treasure_chests.append(entry)
		_tb._chest_by_id[cid] = entry
		_tb._chest_anim_entries.append({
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
		_tb._record_audit("treasure_" + cid.to_lower(), "prop", cpos, Vector3(1.0, 0.62, 0.66), cpos.y, root)


# ---------------------------------------------------------------------------
# NPC Adjustment: Seat Harbor Sailor Cleanly on HarborStair_S Quay Peninsula
# ---------------------------------------------------------------------------

func _build_north_gate_threshold_decks(parent: Node3D) -> void:
	# Flush Y = +9.025m decks (thickness 9.25m -> bottom -0.225m), strictly disjoint >= 0.03m
	# from NorthGateLane (r <= 87.96), TowerApronL/R (|x| >= 4.09), and Bridge (z <= -91.50).
	var top_y: float = _tb.MID_Y + 0.025
	var deck_h: float = 9.25
	var cy: float = top_y - deck_h * 0.5
	var z0: float = -87.95
	var z1: float = -91.46
	var cz: float = (z0 + z1) * 0.5
	var dz: float = absf(z1 - z0)

	_tb._mats.add_solid_prop_box(
		parent, "NorthGateThreshold_Deck",
		Vector3(0.0, cy, cz), Vector3(6.20, deck_h, dz), Vector3.ZERO,
		"cobble_street", 3.6, Color(1.02, 1.00, 0.96), _tb.LAYER_WALKABLE, true
	)
	for sgn: float in [-1.0, 1.0]:
		var tag: String = "L" if sgn < 0.0 else "R"
		_tb._mats.add_solid_prop_box(
			parent, "Mid_Deck_NorthGatePierApron_%s" % tag,
			Vector3(sgn * 3.59, cy, cz), Vector3(0.90, deck_h, dz), Vector3.ZERO,
			"cobble_street", 3.6, Color.WHITE, _tb.LAYER_WALKABLE, true
		)

func _build_north_twin_gatehouse(parent: Node3D) -> void:
	var g: Node3D = Node3D.new()
	g.name = "North_TwinTowerGatehouse"
	parent.add_child(g)
	var gp: Vector3 = _tb.NORTH_GATE_POS

	for sgn_v in [-1.0, 1.0]:
		var sgn: float = float(sgn_v)
		var tpos: Vector3 = gp + Vector3(sgn * 6.2, 0.0, 0.0)
		var tname: String = "NorthGateTowerL" if sgn < 0.0 else "NorthGateTowerR"
		_tb._mats.add_solid_cylinder(g, tname + "_Plinth", tpos + Vector3(0.0, -0.10, 0.0), 2.85, 1.12, "curb_stone", 12, 3.2, Color.WHITE, _tb.LAYER_SOLID, true)
		_tb._mats.add_solid_cylinder(g, tname + "_Body", tpos + Vector3(0.0, 1.02, 0.0), 2.45, 7.60, "stone_foundation", 12, 3.5, Color.WHITE, _tb.LAYER_SOLID, true)
		_tb._mats.add_solid_cylinder(g, tname + "_Corbel", tpos + Vector3(0.0, 8.62, 0.0), 2.75, 0.60, "curb_stone", 12, 2.8, Color(0.98, 0.95, 0.90), _tb.LAYER_SOLID, true)
		for mi in range(8):
			var ma: float = float(mi) * TAU / 8.0
			var m_pos: Vector3 = tpos + Vector3(cos(ma) * 2.38, 9.57, sin(ma) * 2.38)
			_tb._mats.add_solid_prop_box(
				g, "%s_Merlon_%d" % [tname, mi], m_pos, Vector3(0.68, 0.72, 0.44),
				Vector3(0.0, -rad_to_deg(ma) + 90.0, 0.0), "stone_foundation", 1.8, Color.WHITE, _tb.LAYER_SOLID, true
			)
		var ct: int = g.get_child_count()
		Prop3DLibrary.add_3d_conical_turret(g, _tb._mats, tname + "_Turret", tpos + Vector3(0.0, 9.25, 0.0), Vector3(1.18, 1.05, 1.18), 22.5, "roof_slate_blue", Color(0.90, 0.95, 1.0))
		for ci in range(ct, g.get_child_count()):
			_tb._rename_child_meshes_prefix(g.get_child(ci), "Roof_")
		var cb: int = g.get_child_count()
		BuildingKitR30.add_pennant_banner(g, _tb._mats, tname + "_Banner", tpos + Vector3(0.0, 4.90, 2.58), 0.90, 2.05, 0.0, "crimson_gold", true)
		for ci in range(cb, g.get_child_count()):
			_tb._rename_child_meshes_prefix(g.get_child(ci), "Banner_")

	# Stone gate piers + pier plinths + arch lintel + battlements (clear width = 6.18m)
	_tb._mats.add_solid_prop_box(g, "NorthGatePierL", gp + Vector3(-3.45, 2.53, 0.0), Vector3(0.72, 5.18, 2.60), Vector3.ZERO, "curb_stone", 2.8, Color.WHITE, _tb.LAYER_SOLID, true)
	_tb._mats.add_solid_prop_box(g, "NorthGatePierR", gp + Vector3( 3.45, 2.53, 0.0), Vector3(0.72, 5.18, 2.60), Vector3.ZERO, "curb_stone", 2.8, Color.WHITE, _tb.LAYER_SOLID, true)
	_tb._mats.add_solid_prop_box(g, "NorthGatePierPlinthL", gp + Vector3(-3.45, 0.21, 0.0), Vector3(0.86, 0.42, 2.74), Vector3.ZERO, "stone_foundation", 2.4, Color(0.94, 0.92, 0.88), _tb.LAYER_SOLID, true)
	_tb._mats.add_solid_prop_box(g, "NorthGatePierPlinthR", gp + Vector3( 3.45, 0.21, 0.0), Vector3(0.86, 0.42, 2.74), Vector3.ZERO, "stone_foundation", 2.4, Color(0.94, 0.92, 0.88), _tb.LAYER_SOLID, true)

	_tb._mats.add_solid_prop_box(g, "NorthGateArchLintel", gp + Vector3(0.0, 6.16, 0.0), Vector3(7.60, 2.08, 2.80), Vector3.ZERO, "stone_foundation", 3.5, Color.WHITE, _tb.LAYER_SOLID, true)
	_tb._mats.add_solid_prop_box(g, "NorthGateArchCap", gp + Vector3(0.0, 7.36, 0.0), Vector3(7.80, 0.32, 3.10), Vector3.ZERO, "curb_stone", 3.0, Color.WHITE, _tb.LAYER_SOLID, true)
	for gmi in range(5):
		var gx: float = lerpf(-2.8, 2.8, float(gmi) / 4.0)
		_tb._mats.add_solid_prop_box(g, "NorthGateMerlon_%d" % gmi, gp + Vector3(gx, 7.82, 1.18), Vector3(0.76, 0.72, 0.44), Vector3.ZERO, "stone_foundation", 1.8, Color.WHITE, _tb.LAYER_SOLID, true)
		_tb._mats.add_solid_prop_box(g, "NorthGateMerlonBack_%d" % gmi, gp + Vector3(gx, 7.82, -1.18), Vector3(0.76, 0.72, 0.44), Vector3.ZERO, "stone_foundation", 1.8, Color.WHITE, _tb.LAYER_SOLID, true)

	# Heavy 3D Iron-Strapped Oak Gate Leaves swung wide open 74 deg inward (+Z)
	# Hinges at x = +-3.16, z_local = +1.38 -> zero collider in x=[-2.7, +2.7], z=[-92, -87]!
	_build_open_north_gate_leaf(g, "L", gp + Vector3(-3.16, 0.030, 1.38), 1.0, -_tb.GATE_DOOR_OPEN_DEG)
	_build_open_north_gate_leaf(g, "R", gp + Vector3( 3.16, 0.030, 1.38), -1.0, _tb.GATE_DOOR_OPEN_DEG)

	# Stone hinge jambs & carved stone doorstops behind the swung-open leaves
	for sgn_j: float in [-1.0, 1.0]:
		var tag: String = "L" if sgn_j < 0.0 else "R"
		_tb._mats.add_solid_prop_box(
			g, "NorthGateHingeJamb_%s" % tag,
			gp + Vector3(sgn_j * 3.25, 2.55, 1.35), Vector3(0.42, 4.26, 0.24), Vector3.ZERO,
			"curb_stone", 2.2, Color(0.92, 0.90, 0.86), _tb.LAYER_SOLID, true
		)
		var stop_pos: Vector3 = gp + Vector3(sgn_j * 2.66, 0.24, 4.25)
		_tb._mats.add_solid_prop_box(
			g, "NorthGateDoorstop_%s" % tag,
			stop_pos, Vector3(0.48, 0.48, 0.48), Vector3(0.0, sgn_j * -16.0, 0.0),
			"curb_stone", 1.6, Color(0.95, 0.93, 0.89), _tb.LAYER_SOLID, true
		)
		_tb._record_audit("north_gate_doorstop_" + tag.to_lower(), "prop", stop_pos, Vector3(0.48, 0.48, 0.48), _tb.MID_Y + 0.025, g)

	_tb._add_hanging_windbell(g, "NorthGateCenterBell", gp + Vector3(0.0, 5.10, 1.10), 0.7, 1.35)
	_tb._record_audit("landmark_north_gate_l", "landmark", gp + Vector3(-6.2, 0.0, 0.0), Vector3(5.7, 12.2, 5.7), _tb.MID_Y, g)
	_tb._record_audit("landmark_north_gate_r", "landmark", gp + Vector3( 6.2, 0.0, 0.0), Vector3(5.7, 12.2, 5.7), _tb.MID_Y, g)

func _build_open_north_gate_leaf(
	parent: Node3D, tag: String, hinge_pos: Vector3, side_sign: float, open_yaw_deg: float
) -> void:
	var piv: Node3D = Node3D.new()
	piv.name = "NorthGateOpenDoor_%s" % tag
	piv.position = hinge_pos
	piv.rotation_degrees.y = open_yaw_deg
	parent.add_child(piv)

	BuildingKitR30._build_3d_door_leaf(piv, _tb._mats, "DoorLeaf" + tag, side_sign, _tb.GATE_LEAF_W, _tb.GATE_LEAF_H, "smithy", true, false)

	var sb: StaticBody3D = StaticBody3D.new()
	sb.name = "NorthGateOpenLeaf_%s_Col" % tag
	sb.collision_layer = _tb.LAYER_SOLID | _tb.LAYER_CAMERA_WALL
	sb.collision_mask = 0
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.name = "Shape"
	var bx: BoxShape3D = BoxShape3D.new()
	bx.size = Vector3(_tb.GATE_LEAF_W, _tb.GATE_LEAF_H, 0.18)
	cs.shape = bx
	cs.position = Vector3(side_sign * _tb.GATE_LEAF_W * 0.5, 0.018 + _tb.GATE_LEAF_H * 0.5, 0.0)
	sb.add_child(cs)
	piv.add_child(sb)
	if _tb._mats != null and _tb._mats.has_method("_register_collider_for_batch"):
		_tb._mats._register_collider_for_batch(sb, true)

	var mid_local: Vector3 = Vector3(side_sign * _tb.GATE_LEAF_W * 0.5, 0.0, 0.0)
	var mid_world: Vector3 = hinge_pos + (Basis(Vector3.UP, deg_to_rad(open_yaw_deg)) * mid_local)
	_tb._record_audit("north_gate_open_door_" + tag.to_lower(), "prop", mid_world, Vector3(0.24, _tb.GATE_LEAF_H, _tb.GATE_LEAF_W), _tb.MID_Y + 0.025, piv)

func _build_tier1_mid_ring() -> void:
	var g: Node3D = _tb._make_group("Tier1_MidCommercialRing")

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
		var r_in_arc: float = 59.14 if str(ma[2]).begins_with("MidInner_Stair") else 59.68
		_tb._mats.add_annulus_sector(
			g, "Mid_Deck_" + str(ma[2]), _tb.MID_Y, r_in_arc, 65.86, 9.15,
			float(ma[0]), float(ma[1]), segs, str(ma[3]), 4.2, ma[4] as Color,
			true, _tb.LAYER_WALKABLE, false
		)

	_tb._mats.add_annulus_sector(
		g, "Mid_Deck_GuildLobeApron", _tb.MID_Y, 64.55, 65.86, 9.15, 5.88, 27.12, 6,
		"grass_terrace_wheat", 4.2, Color(0.98, 1.02, 0.94), true, _tb.LAYER_WALKABLE, false
	)
	_tb._mats.add_annulus_sector(
		g, "Mid_Deck_ManorLobeApron", _tb.MID_Y, 63.35, 65.86, 9.15, 155.88, 178.12, 6,
		"grass_terrace_wheat", 4.2, Color(0.98, 1.02, 0.94), true, _tb.LAYER_WALKABLE, false
	)

	_tb._mats.add_annulus_sector(
		g, "Mid_Road_RingA", _tb.MID_Y + 0.025, 65.82, 68.90, 9.25, -219.12, 135.12, 56,
		"cobble_street", 3.8, Color(0.98, 0.96, 0.94), true, _tb.LAYER_WALKABLE, true
	)

	for seam_ang: float in [5.84, 27.16, 51.46, 60.54, 109.46, 118.54, 155.84, 178.16, 223.96, 232.04, 307.96, 316.04, 356.96]:
		var s_in: Vector2 = _tb._polar_xz(59.68, seam_ang)
		var s_out: Vector2 = _tb._polar_xz(65.90, seam_ang)
		var s_mid: Vector2 = (s_in + s_out) * 0.5
		_tb._mats.add_world_collider_box(g, "MidInnerSeamCol_%.2f" % seam_ang, Vector3(s_mid.x, _tb.MID_Y - 0.20, s_mid.y), Vector3(6.28, 0.40, 0.60), -seam_ang, _tb.LAYER_WALKABLE, true)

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
		var w_r_in: float = 68.94 if float(wa[3]) > 0.01 else 68.74
		_tb._mats.add_annulus_sector(
			g, "Mid_Deck_" + str(wa[6]), _tb.MID_Y + float(wa[3]), w_r_in, float(wa[2]),
			float(wa[4]), a0, a1, segs, str(wa[5]), 4.2, wa[7] as Color,
			true, _tb.LAYER_WALKABLE, str(wa[5]) == "cobble_street"
		)

	for c_slot: Variant in [[40.5, 47.5], [92.2, 99.8], [174.0, 186.0], [264.0, 276.0], [354.0, 366.0]]:
		var csa: Array = c_slot as Array
		var cmid_ang: float = (float(csa[0]) + float(csa[1])) * 0.5
		var cspan_w: float = 2.0 * 68.92 * sin(deg_to_rad((float(csa[1]) - float(csa[0])) * 0.5))
		var cp2: Vector2 = _tb._polar_xz(68.92, cmid_ang)
		_tb._mats.add_world_collider_box(g, "MidCobbleJointCol_%.0f" % cmid_ang, Vector3(cp2.x, _tb.MID_Y - 0.175, cp2.y), Vector3(cspan_w + 0.20, 0.40, 0.36), -cmid_ang + 90.0, _tb.LAYER_WALKABLE, true)

	for o_seam: float in [23.04, 47.54, 51.96, 60.04, 72.96, 90.84, 99.84, 109.96, 118.04, 173.96, 186.04, 190.96, 207.04, 223.96, 232.04, 263.96, 276.04, 307.96, 316.04, 330.96, 349.04, 353.96, 366.04]:
		var o_in: Vector2 = _tb._polar_xz(68.75, o_seam)
		var o_out: Vector2 = _tb._polar_xz(91.74, o_seam)
		var o_mid: Vector2 = (o_in + o_out) * 0.5
		_tb._mats.add_world_collider_box(g, "MidOuterSeamCol_%.2f" % o_seam, Vector3(o_mid.x, _tb.MID_Y - 0.20, o_mid.y), Vector3(23.05, 0.40, 0.62), -o_seam, _tb.LAYER_WALKABLE, true)

	# North Gate TowerAprons & Threshold Decks
	_tb._mats.add_annulus_sector(
		g, "Mid_Deck_NorthGateTowerApronL", _tb.MID_Y + 0.025, 88.00, 91.74, 9.25,
		264.00, 267.32, 2, "cobble_street", 4.2, Color.WHITE, true, _tb.LAYER_WALKABLE, true
	)
	_tb._mats.add_annulus_sector(
		g, "Mid_Deck_NorthGateTowerApronR", _tb.MID_Y + 0.025, 88.00, 91.74, 9.25,
		272.68, 276.00, 2, "cobble_street", 4.2, Color.WHITE, true, _tb.LAYER_WALKABLE, true
	)
	_build_north_gate_threshold_decks(g)

	# West Gate TowerAprons (174..186 deg) & East Gate TowerAprons (354..366 deg) + Threshold Decks
	_tb._mats.add_annulus_sector(
		g, "Mid_Deck_WestGateTowerApronS", _tb.MID_Y + 0.025, 88.00, 91.74, 9.25,
		174.00, 177.32, 2, "cobble_street", 4.2, Color.WHITE, true, _tb.LAYER_WALKABLE, true
	)
	_tb._mats.add_annulus_sector(
		g, "Mid_Deck_WestGateTowerApronN", _tb.MID_Y + 0.025, 88.00, 91.74, 9.25,
		182.68, 186.00, 2, "cobble_street", 4.2, Color.WHITE, true, _tb.LAYER_WALKABLE, true
	)
	_tb._mats.add_annulus_sector(
		g, "Mid_Deck_EastGateTowerApronN", _tb.MID_Y + 0.025, 88.00, 91.74, 9.25,
		354.00, 357.32, 2, "cobble_street", 4.2, Color.WHITE, true, _tb.LAYER_WALKABLE, true
	)
	_tb._mats.add_annulus_sector(
		g, "Mid_Deck_EastGateTowerApronS", _tb.MID_Y + 0.025, 88.00, 91.74, 9.25,
		362.68, 366.00, 2, "cobble_street", 4.2, Color.WHITE, true, _tb.LAYER_WALKABLE, true
	)
	_build_side_gate_threshold_decks(g, "East", 1.0)
	_build_side_gate_threshold_decks(g, "West", -1.0)

	_build_mid_tavern_cutout_deck(g)
	_build_east_training_arena_and_bazaar(g)
	_build_north_twin_gatehouse(g)
	_build_side_twin_gatehouse(g, "East", _tb.EAST_GATE_POS, -90.0)
	_build_side_twin_gatehouse(g, "West", _tb.WEST_GATE_POS, 90.0)
	_build_mid_perimeter_walls_and_harbor_cliff(g)

func _build_side_gate_threshold_decks(parent: Node3D, dir_tag: String, x_sign: float) -> void:
	# Flush Y = +9.025m decks strictly disjoint (>= 0.04m) from East/WestGateLane (r <= 87.96),
	# TowerAprons (|z| >= 4.11), and East/West World Roads (|x| >= 91.54).
	var top_y: float = _tb.MID_Y + 0.025
	var deck_h: float = 9.25
	var cy: float = top_y - deck_h * 0.5
	var cx: float = x_sign * 89.74
	var dx: float = 3.48 # spans |x| in [88.00, 91.48]

	_tb._mats.add_solid_prop_box(
		parent, "%sGateThreshold_Deck" % dir_tag,
		Vector3(cx, cy, 0.0), Vector3(dx, deck_h, 6.20), Vector3.ZERO,
		"cobble_street", 3.6, Color(1.02, 1.00, 0.96), _tb.LAYER_WALKABLE, true
	)
	for sgn_z: float in [-1.0, 1.0]:
		var z_tag: String = "L" if sgn_z < 0.0 else "R"
		_tb._mats.add_solid_prop_box(
			parent, "Mid_Deck_%sGatePierApron_%s" % [dir_tag, z_tag],
			Vector3(cx, cy, sgn_z * 3.59), Vector3(dx, deck_h, 0.90), Vector3.ZERO,
			"cobble_street", 3.6, Color.WHITE, _tb.LAYER_WALKABLE, true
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
		_tb._mats.add_solid_cylinder(g, tname + "_Plinth", tpos + Vector3(0.0, -0.10, 0.0), 2.85, 1.12, "curb_stone", 12, 3.2, Color.WHITE, _tb.LAYER_SOLID, true)
		_tb._mats.add_solid_cylinder(g, tname + "_Body", tpos + Vector3(0.0, 1.02, 0.0), 2.45, 7.60, "stone_foundation", 12, 3.5, Color.WHITE, _tb.LAYER_SOLID, true)
		_tb._mats.add_solid_cylinder(g, tname + "_Corbel", tpos + Vector3(0.0, 8.62, 0.0), 2.75, 0.60, "curb_stone", 12, 2.8, Color(0.98, 0.95, 0.90), _tb.LAYER_SOLID, true)
		for mi: int in range(8):
			var ma: float = float(mi) * TAU / 8.0
			var m_pos: Vector3 = tpos + Vector3(cos(ma) * 2.38, 9.57, sin(ma) * 2.38)
			_tb._mats.add_solid_prop_box(
				g, "%s_Merlon_%d" % [tname, mi], m_pos, Vector3(0.68, 0.72, 0.44),
				Vector3(0.0, -rad_to_deg(ma) + 90.0, 0.0), "stone_foundation", 1.8, Color.WHITE, _tb.LAYER_SOLID, true
			)
		var ct: int = g.get_child_count()
		Prop3DLibrary.add_3d_conical_turret(g, _tb._mats, tname + "_Turret", tpos + Vector3(0.0, 9.25, 0.0), Vector3(1.18, 1.05, 1.18), 22.5, "roof_slate_blue", Color(0.90, 0.95, 1.0))
		for ci: int in range(ct, g.get_child_count()):
			_tb._rename_child_meshes_prefix(g.get_child(ci), "Roof_")
		var cb_in: int = g.get_child_count()
		BuildingKitR30.add_pennant_banner(g, _tb._mats, tname + "_BannerIn", tpos + Vector3(0.0, 4.90, 2.58), 0.90, 2.05, 0.0, "crimson_gold", true)
		BuildingKitR30.add_pennant_banner(g, _tb._mats, tname + "_BannerOut", tpos + Vector3(0.0, 4.90, -2.58), 0.90, 2.05, 180.0, "crimson_gold", true)
		for ci: int in range(cb_in, g.get_child_count()):
			_tb._rename_child_meshes_prefix(g.get_child(ci), "Banner_")

	# Piers, pier plinths, arch lintel, cap, merlons (6.18m clear passage width)
	_tb._mats.add_solid_prop_box(g, "%sGatePierL" % dir_tag, Vector3(-3.45, 2.53, 0.0), Vector3(0.72, 5.18, 2.60), Vector3.ZERO, "curb_stone", 2.8, Color.WHITE, _tb.LAYER_SOLID, true)
	_tb._mats.add_solid_prop_box(g, "%sGatePierR" % dir_tag, Vector3( 3.45, 2.53, 0.0), Vector3(0.72, 5.18, 2.60), Vector3.ZERO, "curb_stone", 2.8, Color.WHITE, _tb.LAYER_SOLID, true)
	_tb._mats.add_solid_prop_box(g, "%sGatePierPlinthL" % dir_tag, Vector3(-3.45, 0.21, 0.0), Vector3(0.86, 0.42, 2.74), Vector3.ZERO, "stone_foundation", 2.4, Color(0.94, 0.92, 0.88), _tb.LAYER_SOLID, true)
	_tb._mats.add_solid_prop_box(g, "%sGatePierPlinthR" % dir_tag, Vector3( 3.45, 0.21, 0.0), Vector3(0.86, 0.42, 2.74), Vector3.ZERO, "stone_foundation", 2.4, Color(0.94, 0.92, 0.88), _tb.LAYER_SOLID, true)

	_tb._mats.add_solid_prop_box(g, "%sGateArchLintel" % dir_tag, Vector3(0.0, 6.16, 0.0), Vector3(7.60, 2.08, 2.80), Vector3.ZERO, "stone_foundation", 3.5, Color.WHITE, _tb.LAYER_SOLID, true)
	_tb._mats.add_solid_prop_box(g, "%sGateArchCap" % dir_tag, Vector3(0.0, 7.36, 0.0), Vector3(7.80, 0.32, 3.10), Vector3.ZERO, "curb_stone", 3.0, Color.WHITE, _tb.LAYER_SOLID, true)
	for gmi: int in range(5):
		var gx: float = lerpf(-2.8, 2.8, float(gmi) / 4.0)
		_tb._mats.add_solid_prop_box(g, "%sGateMerlon_%d" % [dir_tag, gmi], Vector3(gx, 7.82, 1.18), Vector3(0.76, 0.72, 0.44), Vector3.ZERO, "stone_foundation", 1.8, Color.WHITE, _tb.LAYER_SOLID, true)
		_tb._mats.add_solid_prop_box(g, "%sGateMerlonBack_%d" % [dir_tag, gmi], Vector3(gx, 7.82, -1.18), Vector3(0.76, 0.72, 0.44), Vector3.ZERO, "stone_foundation", 1.8, Color.WHITE, _tb.LAYER_SOLID, true)

	# Heavy 3D Iron-Strapped Oak Gate Leaves swung wide open 74 deg inward (+Z_local)
	_build_open_side_gate_leaf(g, dir_tag, "L", Vector3(-3.16, 0.030, 1.38), 1.0, -_tb.GATE_DOOR_OPEN_DEG, gate_pos, basis_w)
	_build_open_side_gate_leaf(g, dir_tag, "R", Vector3( 3.16, 0.030, 1.38), -1.0, _tb.GATE_DOOR_OPEN_DEG, gate_pos, basis_w)

	for sgn_j: float in [-1.0, 1.0]:
		var ztag: String = "L" if sgn_j < 0.0 else "R"
		_tb._mats.add_solid_prop_box(
			g, "%sGateHingeJamb_%s" % [dir_tag, ztag],
			Vector3(sgn_j * 3.25, 2.55, 1.35), Vector3(0.42, 4.26, 0.24), Vector3.ZERO,
			"curb_stone", 2.2, Color(0.92, 0.90, 0.86), _tb.LAYER_SOLID, true
		)
		var stop_local: Vector3 = Vector3(sgn_j * 2.66, 0.24, 4.25)
		_tb._mats.add_solid_prop_box(
			g, "%sGateDoorstop_%s" % [dir_tag, ztag],
			stop_local, Vector3(0.48, 0.48, 0.48), Vector3(0.0, sgn_j * -16.0, 0.0),
			"curb_stone", 1.6, Color(0.95, 0.93, 0.89), _tb.LAYER_SOLID, true
		)
		_tb._record_audit("%s_gate_doorstop_%s" % [dir_tag.to_lower(), ztag.to_lower()], "prop", gate_pos + (basis_w * stop_local), Vector3(0.48, 0.48, 0.48), _tb.MID_Y + 0.025, g)

	# Keep doorway center sightline unobstructed; mount twin side-pier windbells
	_tb._add_hanging_windbell(g, "%sGatePierBell_L" % dir_tag, Vector3(-2.68, 5.20, 1.10), 0.7 if dir_tag == "East" else 1.4, 0.80)
	_tb._add_hanging_windbell(g, "%sGatePierBell_R" % dir_tag, Vector3( 2.68, 5.20, 1.10), 1.3 if dir_tag == "East" else 2.0, 0.80)
	_tb._record_audit("landmark_%s_gate_l" % dir_tag.to_lower(), "landmark", gate_pos + (basis_w * Vector3(-6.2, 0.0, 0.0)), Vector3(5.7, 12.2, 5.7), _tb.MID_Y, g)
	_tb._record_audit("landmark_%s_gate_r" % dir_tag.to_lower(), "landmark", gate_pos + (basis_w * Vector3( 6.2, 0.0, 0.0)), Vector3(5.7, 12.2, 5.7), _tb.MID_Y, g)

func _build_open_side_gate_leaf(
	parent: Node3D, dir_tag: String, tag: String, hinge_local: Vector3, side_sign: float,
	open_yaw_deg: float, gate_origin: Vector3, gate_basis: Basis
) -> void:
	var piv: Node3D = Node3D.new()
	piv.name = "%sGateOpenDoor_%s" % [dir_tag, tag]
	piv.position = hinge_local
	piv.rotation_degrees.y = open_yaw_deg
	parent.add_child(piv)

	BuildingKitR30._build_3d_door_leaf(piv, _tb._mats, "DoorLeaf" + tag, side_sign, _tb.GATE_LEAF_W, _tb.GATE_LEAF_H, "smithy", true, false)

	var sb: StaticBody3D = StaticBody3D.new()
	sb.name = "%sGateOpenLeaf_%s_Col" % [dir_tag, tag]
	sb.collision_layer = _tb.LAYER_SOLID | _tb.LAYER_CAMERA_WALL
	sb.collision_mask = 0
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.name = "Shape"
	var bx: BoxShape3D = BoxShape3D.new()
	bx.size = Vector3(_tb.GATE_LEAF_W, _tb.GATE_LEAF_H, 0.18)
	cs.shape = bx
	cs.position = Vector3(side_sign * _tb.GATE_LEAF_W * 0.5, 0.018 + _tb.GATE_LEAF_H * 0.5, 0.0)
	sb.add_child(cs)
	piv.add_child(sb)
	if _tb._mats != null and _tb._mats.has_method("_register_collider_for_batch"):
		_tb._mats._register_collider_for_batch(sb, true)

	var mid_local: Vector3 = hinge_local + (Basis(Vector3.UP, deg_to_rad(open_yaw_deg)) * Vector3(side_sign * _tb.GATE_LEAF_W * 0.5, 0.0, 0.0))
	var mid_world: Vector3 = gate_origin + (gate_basis * mid_local)
	_tb._record_audit("%s_gate_open_door_%s" % [dir_tag.to_lower(), tag.to_lower()], "prop", mid_world, Vector3(2.8, _tb.GATE_LEAF_H, 2.8), _tb.MID_Y + 0.025, piv)

func _build_mid_perimeter_walls_and_harbor_cliff(parent: Node3D) -> void:
	var g: Node3D = Node3D.new()
	g.name = "Perimeter_CurtainWallsAndHarborCliff"
	parent.add_child(g)

	# 4 Round Bastion Watchtowers on remaining W/N/E curtain wall (175 & 357 deg replaced by East/West Twin Gatehouses!)
	var watchtower_angs: Array[float] = [215.0, 242.0, 298.0, 325.0]
	for wi: int in range(watchtower_angs.size()):
		var wang: float = watchtower_angs[wi]
		_build_round_bastion_tower(g, "CurtainBastion_%d" % wi, _tb._polar_v3(91.2, wang, _tb.MID_Y), 3.15, 8.6, "roof_slate_blue", Color(0.90, 0.95, 1.0))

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
		_build_crenellated_wall_arc(g, "CurtainWall_%d" % ci, _tb.MID_Y, 91.2, 1.45, 5.2, float(ca[0]), float(ca[1]), int(ca[2]))

	for sf: Variant in [
		["HarborSeaFort_E", _tb._polar_v3(92.4,  32.0, _tb.HARBOR_Y)],
		["HarborSeaFort_W", _tb._polar_v3(92.4, 148.0, _tb.HARBOR_Y)],
	]:
		var fa: Array = sf as Array
		_build_round_bastion_tower(g, str(fa[0]), fa[1] as Vector3, 3.30, 14.6, "roof_terracotta", Color(1.0, 0.94, 0.88))

	for rim_g: Variant in [[22.0, 26.2], [26.2, 30.2], [30.2, 34.2]]:
		var ra: Array = rim_g as Array
		var r_pa: Vector2 = _tb._polar_xz(91.55, float(ra[0]))
		var r_pb: Vector2 = _tb._polar_xz(91.55, float(ra[1]))
		var r_span: Vector2 = r_pb - r_pa
		var r_mid: Vector2 = (r_pa + r_pb) * 0.5
		_tb._mats.add_world_collider_box(g, "CurtainWall7_HarborFort_Guard22_%.0f" % float(ra[0]), Vector3(r_mid.x, _tb.MID_Y + 1.80, r_mid.y), Vector3(r_span.length() + 0.45, 3.60, 0.52), rad_to_deg(atan2(-r_span.y, r_span.x)), _tb.LAYER_GUARDRAIL, true)

	var harbor_cliff_arcs: Array = [
		[ 33.8,  39.8,  3],
		[ 48.2,  91.5, 12],
		[100.5, 134.0, 10],
		[142.0, 146.2,  2],
	]
	for hi: int in range(harbor_cliff_arcs.size()):
		var ha: Array = harbor_cliff_arcs[hi] as Array
		_tb._add_curved_retaining_wall_arc(g, "HarborCliffWall_%d" % hi, _tb.HARBOR_Y - 0.10, _tb.MID_Y - 0.06, 91.55, 0.88, float(ha[0]), float(ha[1]), int(ha[2]), "water_stone_moss", true)
		_tb._add_curbed_balustrade_arc(g, "HarborUpperBal_%d" % hi, _tb.MID_Y, 91.42, float(ha[0]), float(ha[1]), int(ha[2]), 1.05)

	for hg_pair: Variant in [["HarborGorgeCornerE", 133.9, 135.02], ["HarborGorgeCornerW", 140.98, 142.1]]:
		var hga: Array = hg_pair as Array
		var hp_a: Vector2 = _tb._polar_xz(91.42, float(hga[1]))
		var hp_b: Vector2 = _tb._polar_xz(91.42, float(hga[2]))
		var hg_span: Vector2 = hp_b - hp_a
		var hg_mid: Vector2 = (hp_a + hp_b) * 0.5
		_tb._mats.add_world_collider_box(g, str(hga[0]) + "_Guard22", Vector3(hg_mid.x, _tb.MID_Y + 1.10, hg_mid.y), Vector3(hg_span.length() + 0.42, 2.20, 0.42), rad_to_deg(atan2(-hg_span.y, hg_span.x)), _tb.LAYER_GUARDRAIL, true)

	for notch_spec: Variant in [
		["HarborNotchE_L", 40.4, 87.9, 91.0],
		["HarborNotchE_R", 47.6, 87.9, 91.0],
		["HarborNotchS_L", 92.1, 85.4, 91.0],
		["HarborNotchS_R", 99.9, 85.4, 91.0],
	]:
		var ns: Array = notch_spec as Array
		var ang_d: float = float(ns[1])
		var p_a: Vector2 = _tb._polar_xz(float(ns[2]), ang_d)
		var p_b: Vector2 = _tb._polar_xz(float(ns[3]), ang_d)
		var p_bal_b: Vector2 = _tb._polar_xz(float(ns[3]) + 0.42, ang_d)
		var mid_xz: Vector2 = (p_a + p_b) * 0.5
		_tb._mats.add_solid_prop_box(g, str(ns[0]) + "_Retain", Vector3(mid_xz.x, (_tb.HARBOR_Y + _tb.MID_Y - 0.16) * 0.5, mid_xz.y), Vector3(float(ns[3]) - float(ns[2]), 9.0, 0.78), Vector3(0.0, -ang_d, 0.0), "water_stone_moss", 3.6, Color.WHITE, _tb.LAYER_SOLID, true)
		_tb._add_linear_balustrade(g, str(ns[0]) + "_Bal", Vector3(p_a.x, _tb.MID_Y, p_a.y), Vector3(p_bal_b.x, _tb.MID_Y, p_bal_b.y), 1.05)

	var h_vine_angs: Array[float] = [58.5, 86.5, 122.5]
	for hvi: int in range(h_vine_angs.size()):
		var vang: float = h_vine_angs[hvi]
		var vn: Node3D = Tree3DLibrary.add_3d_cliff_vine(g, _tb._mats, "HarborCliffVine_%d" % hvi, _tb._polar_v3(92.06, vang, _tb.MID_Y - 0.35), Vector3(1.15, 1.25, 1.0), 90.0 - vang)
		_tb._upgrade_foliage_to_r29_low_sway(vn)

	_seal_mid_sw_waterfall_gorge_edges(g)


func _seal_mid_sw_waterfall_gorge_edges(parent: Node3D) -> void:
	if parent == null or _tb == null or _tb._mats == null:
		return
	# Seal Mid-Tier SW Waterfall Gorge (128..150 deg, r = 59..93m) flush up to Canal1 & bridge flanks
	# while keeping WaterfallStoneBridge2 deck (r = 65.9..75.1, ang ~ 134..142) open for crossing.
	for rim_deck: Array in [
		["Mid_Deck_GorgeSealE",       68.91, 91.74, 134.01, 135.12, 4],
		["Mid_Deck_GorgeSealW",       68.91, 91.74, 140.88, 141.99, 4],
		["MidInner_Deck_GorgeSealE",  59.68, 65.85, 134.79, 135.14, 2],
		["MidInner_Deck_GorgeSealW",  59.68, 65.85, 140.86, 141.21, 2],
	]:
		_tb._mats.add_annulus_sector(
			parent, str(rim_deck[0]), _tb.MID_Y, float(rim_deck[1]), float(rim_deck[2]), 9.15,
			float(rim_deck[3]), float(rim_deck[4]), int(rim_deck[5]), "water_stone_moss", 4.2,
			Color(0.84, 0.88, 0.86), true, _tb.LAYER_WALKABLE | _tb.LAYER_SOLID, true
		)

	for seam_ang: float in [134.00, 142.00]:
		var sp0: Vector2 = _tb._polar_xz(68.75, seam_ang)
		var sp1: Vector2 = _tb._polar_xz(91.74, seam_ang)
		var sp_mid: Vector2 = (sp0 + sp1) * 0.5
		_tb._mats.add_world_collider_box(
			parent, "MidGorgeSeamCol_%.0f" % seam_ang,
			Vector3(sp_mid.x, _tb.MID_Y - 0.20, sp_mid.y),
			Vector3(23.05, 0.40, 0.64), -seam_ang, _tb.LAYER_WALKABLE | _tb.LAYER_SOLID, true
		)

	# Seam aprons locking WaterfallStoneBridge2 abutment corners flush to flanking rims
	for bridge_corner: Array in [
		["GorgeBridgeApron_NE", 65.85, 134.45],
		["GorgeBridgeApron_NW", 65.85, 141.55],
		["GorgeBridgeApron_SE", 75.05, 134.45],
		["GorgeBridgeApron_SW", 75.05, 141.55],
	]:
		var bc_xz: Vector2 = _tb._polar_xz(float(bridge_corner[1]), float(bridge_corner[2]))
		_tb._mats.add_solid_prop_box(
			parent, str(bridge_corner[0]),
			Vector3(bc_xz.x, _tb.MID_Y - 0.21, bc_xz.y),
			Vector3(1.85, 0.36, 1.95),
			Vector3(0.0, -float(bridge_corner[2]) + 90.0, 0.0),
			"water_stone_moss", 2.4, Color(0.84, 0.88, 0.86), _tb.LAYER_WALKABLE | _tb.LAYER_SOLID, true
		)

	# Continuous radial balustrades + 2.6m LAYER_GUARDRAIL along gorge walls (outside bridge span)
	for edge_ang: float in [134.86, 141.14]:
		var tag: String = "E" if edge_ang < 138.0 else "W"
		for rad_span: Array in [[59.55, 66.30, "In"], [74.65, 91.60, "Out"]]:
			var r0: float = float(rad_span[0])
			var r1: float = float(rad_span[1])
			var seg_tag: String = str(rad_span[2])
			var p0: Vector2 = _tb._polar_xz(r0, edge_ang)
			var p1: Vector2 = _tb._polar_xz(r1, edge_ang)
			_tb._add_linear_balustrade(
				parent, "GorgeRimSeal_%s_%s" % [tag, seg_tag],
				Vector3(p0.x, _tb.MID_Y, p0.y), Vector3(p1.x, _tb.MID_Y, p1.y), 1.05
			)
			var mid: Vector2 = (p0 + p1) * 0.5
			var r_len: float = p0.distance_to(p1) + 0.55
			var r_yaw: float = rad_to_deg(atan2(-(p1.y - p0.y), p1.x - p0.x))
			_tb._mats.add_world_collider_box(
				parent, "GorgeRimGuard26_%s_%s" % [tag, seg_tag],
				Vector3(mid.x, _tb.MID_Y + 1.30, mid.y),
				Vector3(r_len, 2.60, 0.58), r_yaw, _tb.LAYER_GUARDRAIL, true
			)

		# Seal inner cliff corner behind UpperRetain foot (r = 59.55)
		var foot_xz: Vector2 = _tb._polar_xz(59.60, edge_ang)
		_tb._mats.add_world_collider_box(
			parent, "GorgeFootSeal_%s_Guard26" % tag,
			Vector3(foot_xz.x, _tb.MID_Y + 1.30, foot_xz.y),
			Vector3(1.10, 2.60, 0.72), -edge_ang + 90.0, _tb.LAYER_GUARDRAIL, true
		)

	# Continuous overlapping outer cliff 2.6m LAYER_GUARDRAIL across 128..135.30 & 140.70..148.0 deg
	for outer_arc: Array in [["OuterGorgeArcE", 128.0, 135.30, 5], ["OuterGorgeArcW", 140.70, 148.0, 5]]:
		var arc_tag: String = str(outer_arc[0])
		var oa0: float = float(outer_arc[1])
		var oa1: float = float(outer_arc[2])
		var osegs: int = int(outer_arc[3])
		var oda: float = (oa1 - oa0) / float(osegs)
		var ochord: float = 2.0 * 91.45 * sin(deg_to_rad(absf(oda) * 0.5)) + 0.45
		for osi: int in range(osegs):
			var amid: float = oa0 + (float(osi) + 0.5) * oda
			var oxz: Vector2 = _tb._polar_xz(91.45, amid)
			_tb._mats.add_world_collider_box(
				parent, "%s_Guard26_%d" % [arc_tag, osi],
				Vector3(oxz.x, _tb.MID_Y + 1.30, oxz.y),
				Vector3(ochord, 2.60, 0.62), -amid + 90.0, _tb.LAYER_GUARDRAIL, true
			)


func _get_r42_fountain_water_mat() -> ShaderMaterial:
	if _r42_fountain_water_mat != null:
		return _r42_fountain_water_mat
	var sh: Shader = ResourceLoader.load("res://shaders/round42/r42_fountain_water.gdshader") as Shader
	if sh == null:
		sh = Shader.new()
		sh.code = """shader_type spatial;
render_mode cull_back, depth_draw_never, blend_mix, specular_schlick_ggx;
void fragment() {
	ALBEDO = vec3(0.18, 0.62, 0.74);
	ALPHA = 0.78;
	ROUGHNESS = 0.04;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	_r42_fountain_water_mat = sm
	return sm


func _get_r42_soft_plaza_mat() -> ShaderMaterial:
	if _r42_soft_plaza_mat != null:
		return _r42_soft_plaza_mat
	var ref_mat: Material = _tb._mats.get_world_mat("plaza_flagstone", Vector2.ONE, Color(1.02, 1.00, 0.95), false, false)
	var alb: Texture2D = null
	var nrm: Texture2D = null
	var rgh: Texture2D = null
	if ref_mat is ShaderMaterial:
		var sref: ShaderMaterial = ref_mat as ShaderMaterial
		alb = sref.get_shader_parameter("albedo_tex") as Texture2D
		nrm = sref.get_shader_parameter("normal_tex") as Texture2D
		rgh = sref.get_shader_parameter("rough_tex") as Texture2D
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
void fragment() {
	vec3 col = texture(albedo_tex, UV).rgb * vec3(1.02, 1.00, 0.95);
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	float mortar_t = 1.0 - smoothstep(0.22, 0.52, luma);
	col = mix(col, vec3(0.56, 0.53, 0.47), mortar_t * 0.62);
	ALBEDO = col;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 0.52;
	ROUGHNESS = clamp(texture(rough_tex, UV).r * 0.94, 0.45, 0.98);
	SPECULAR = 0.12;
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
	_r42_soft_plaza_mat = sm
	return sm


func _apply_soft_plaza_mortar(group: Node3D) -> void:
	if group == null:
		return
	var mat: ShaderMaterial = _get_r42_soft_plaza_mat()
	for ch: Node in group.get_children():
		if ch is MeshInstance3D:
			var mi: MeshInstance3D = ch as MeshInstance3D
			var nm: String = String(mi.name)
			if "FountainCore" in nm or "GuildLobe" in nm or "GuildPad" in nm or "ManorLobe" in nm or "ManorPad" in nm or "Stair" in nm:
				mi.material_override = mat
				_tb._mats.mark_no_batch(mi)


func _get_r42_soft_pier_wood_mat() -> ShaderMaterial:
	if _r42_pier_wood_mat != null:
		return _r42_pier_wood_mat
	var ref_mat: Material = _tb._mats.get_world_mat("harbor_wood_pier", Vector2.ONE, Color(1.02, 0.98, 0.92), false, false)
	var alb: Texture2D = null
	var nrm: Texture2D = null
	var rgh: Texture2D = null
	if ref_mat is ShaderMaterial:
		var sref: ShaderMaterial = ref_mat as ShaderMaterial
		alb = sref.get_shader_parameter("albedo_tex") as Texture2D
		nrm = sref.get_shader_parameter("normal_tex") as Texture2D
		rgh = sref.get_shader_parameter("rough_tex") as Texture2D
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 v_wpos;
void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec3 near_col = texture(albedo_tex, UV).rgb * vec3(1.02, 0.98, 0.92);
	vec3 far_col = textureLod(albedo_tex, UV, 2.8).rgb * vec3(1.02, 0.98, 0.92);
	float cam_d = length(CAMERA_POSITION_WORLD - v_wpos);
	float dist_t = smoothstep(8.0, 24.0, cam_d);
	vec3 warm_wood = vec3(0.46, 0.35, 0.25);
	vec3 col = mix(near_col, mix(far_col, warm_wood, 0.24), dist_t);
	ALBEDO = col;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = mix(0.58, 0.16, dist_t);
	ROUGHNESS = clamp(texture(rough_tex, UV).r * 0.96, 0.62, 0.98);
	SPECULAR = 0.08;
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
	_r42_pier_wood_mat = sm
	return sm


func _add_harbor_shoreline_foam(parent: Node3D, _gz_pos: Vector3, _gz_r: float) -> void:
	# Soft procedural frothy foam ribbon hugging strictly along the curved stone quay waterline (zero pier rectangular patch!)
	var f_sh := Shader.new()
	f_sh.code = """shader_type spatial;
render_mode cull_back, depth_draw_never, blend_mix, unshaded;
void fragment() {
	float v_edge = smoothstep(0.0, 0.22, UV.y) * (1.0 - smoothstep(0.58, 1.0, UV.y));
	float u_fade = smoothstep(0.0, 0.06, UV.x) * (1.0 - smoothstep(0.94, 1.0, UV.x));
	float wave = 0.5 + 0.5 * sin(UV.x * 58.0 + TIME * 2.1) * cos(UV.y * 8.0 - TIME * 1.4);
	float wisp = smoothstep(0.28, 0.84, wave);
	ALBEDO = vec3(0.90, 0.96, 1.0);
	ALPHA = v_edge * u_fade * mix(0.24, 0.56, wisp);
}
"""
	var f_mat := ShaderMaterial.new()
	f_mat.shader = f_sh
	f_mat.render_priority = 2

	var water_y: float = _tb.WATER_Y
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r_in: float = 59.82
	var r_out: float = 60.86
	var segs: int = 28
	for i: int in range(segs):
		var u0: float = float(i) / float(segs)
		var u1: float = float(i + 1) / float(segs)
		var a0: float = deg_to_rad(lerpf(46.0, 134.0, u0))
		var a1: float = deg_to_rad(lerpf(46.0, 134.0, u1))
		var p00 := Vector3(cos(a0) * r_in, water_y + 0.025, sin(a0) * r_in)
		var p01 := Vector3(cos(a0) * r_out, water_y + 0.025, sin(a0) * r_out)
		var p11 := Vector3(cos(a1) * r_out, water_y + 0.025, sin(a1) * r_out)
		var p10 := Vector3(cos(a1) * r_in, water_y + 0.025, sin(a1) * r_in)
		_tb._emit_quad_uv(st, p00, p01, p11, p10, Vector3.UP, Vector2(u0, 0.0), Vector2(u0, 1.0), Vector2(u1, 1.0), Vector2(u1, 0.0))
	var quay_mesh: ArrayMesh = st.commit()
	var q_mi := MeshInstance3D.new()
	q_mi.name = "HarborQuayFoamStrip"
	q_mi.mesh = quay_mesh
	q_mi.material_override = f_mat
	q_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(q_mi)
	_tb._mats.mark_no_batch(q_mi)
