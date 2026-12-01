extends Node3D
class_name R24MidCliffBuilder

## Round 21 Stage C5-B: +12m Mid-Cliff City, 7.6m 7-Arch Entrance Viaduct,
## Sculpted Terraced Sandstone Cliffs, Flowing Waterfall (X=22.0),
## West/South/East-Wing Promenades & Grounded +12m Buildings (scale = Vector3.ONE).

const H := preload("res://scripts/round24_grand/r24_layout_helpers.gd")
const VoxelTownBuilderScript := preload("res://scripts/voxel_r11/voxel_town_builder.gd")

const SHADER_WATERFALL_R24 := "res://shaders/round24_grand/r24_waterfall_flow.gdshader"
const SHADER_WATERFALL_R21 := "res://shaders/round21_expanded/waterfall_r21.gdshader"
const SHADER_WATERFALL_MIST := "res://shaders/round20_stage3/waterfall_mist_s3.gdshader"
const GLB_PINE_TREE := "res://assets/voxel_r11/props/pine_tree_vox.glb"
const GLB_BARREL_FLOWERS := "res://assets/voxel_r11/props/barrel_flowers_vox.glb"

var asset_load_status: Dictionary = {}
var prop_collider_specs: Array[Dictionary] = []
var walkable_box_specs: Array[Dictionary] = []
var guardrail_box_specs: Array[Dictionary] = []
var solid_box_specs: Array[Dictionary] = []
var building_records: Array[Dictionary] = []
var audit_items: Array[Dictionary] = []

var _world_root: Node3D = null
var _cliff_root: Node3D = null
var _bridge_root: Node3D = null
var _decks_root: Node3D = null
var _houses_root: Node3D = null
var _waterfall_root: Node3D = null
var _props_root: Node3D = null

var _proc_mat: Material = null
var _cliff_mat: Material = null
var _masonry_mat: Material = null
var _waterfall_mat: Material = null
var _foam_mat: StandardMaterial3D = null
var _mist_mat: Material = null

var _st_cliff: SurfaceTool = null
var _st_foliage: SurfaceTool = null
var _st_masonry: SurfaceTool = null
var _st_wood: SurfaceTool = null
var _st_waterfall: SurfaceTool = null
var _st_mist: SurfaceTool = null
var _st_flame_outer: SurfaceTool = null
var _st_flame_core: SurfaceTool = null

var _spec: Dictionary = {}
var _sup: H.SupportRegistry = null
var _placed_mid_posts: Dictionary = {}
var _elapsed_s: float = 0.0


func build_terrain_and_decks(spec: Dictionary, sup: H.SupportRegistry) -> void:
	H.current_box_source = "midcliff_terrain"
	_placed_mid_posts.clear()
	_spec = spec
	_sup = sup
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()

	asset_load_status.clear()
	prop_collider_specs.clear()
	walkable_box_specs.clear()
	guardrail_box_specs.clear()
	solid_box_specs.clear()
	building_records.clear()
	audit_items.clear()

	_init_materials()

	_world_root = H.make_child("R21MidCliffWorld", self)
	_cliff_root = H.make_child("TerracedSandstoneCliffs", _world_root)
	_bridge_root = H.make_child("Viaduct7ArchAndBastion", _world_root)
	_decks_root = H.make_child("MidCliffDecksAndEastWing", _world_root)
	_houses_root = H.make_child("MidCliffBuildings", _world_root)
	_waterfall_root = H.make_child("WaterfallAndDryGap", _world_root)
	_props_root = H.make_child("MidCliffPropsAndLamps", _world_root)

	_st_cliff = H.begin_st()
	_st_foliage = H.begin_st()
	_st_masonry = H.begin_st()
	_st_wood = H.begin_st()
	_st_waterfall = H.begin_st()
	_st_mist = H.begin_st()
	_st_flame_outer = H.begin_st()
	_st_flame_core = H.begin_st()

	_build_sculpted_cliff_crags()
	_build_7arch_bridge_and_west_bridgehead()
	_build_12m_walkable_decks_and_rails()
	_build_waterfall_and_gorge()


func populate_buildings_and_props() -> void:
	H.current_box_source = "midcliff_props"
	_place_12m_buildings()
	_build_midcliff_props_and_pennants()

	H.commit_st(_st_cliff, "R21MidSandstoneCliffMesh", _cliff_root, _cliff_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(_st_foliage, "R21MidCliffMossShrubsMesh", _cliff_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(_st_masonry, "R21ViaductAndBastionMasonryMesh", _bridge_root, _masonry_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(_st_wood, "R21MidDecksTimberMesh", _decks_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(_st_waterfall, "R21WaterfallCascadeMesh", _waterfall_root, _waterfall_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)
	H.commit_st(_st_mist, "R21WaterfallMistVeilMesh", _waterfall_root, _mist_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)

	var outer_m := StandardMaterial3D.new()
	outer_m.vertex_color_use_as_albedo = true
	outer_m.vertex_color_is_srgb = false
	outer_m.emission_enabled = true
	outer_m.emission = Color("#FFA030")
	outer_m.emission_energy_multiplier = 3.0
	H.commit_st(_st_flame_outer, "R21MidLampHalos", _props_root, outer_m, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)

	var core_m := StandardMaterial3D.new()
	core_m.vertex_color_use_as_albedo = true
	core_m.vertex_color_is_srgb = false
	core_m.emission_enabled = true
	core_m.emission = Color("#FFF4B8")
	core_m.emission_energy_multiplier = 4.5
	H.commit_st(_st_flame_core, "R21MidLampCores", _props_root, core_m, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)


func update_animations(dt: float) -> void:
	_elapsed_s += dt
	if _waterfall_mat is ShaderMaterial and _elapsed_s > 0.0:
		(_waterfall_mat as ShaderMaterial).set_shader_parameter("u_anim_time", _elapsed_s)


func set_world_visible(vis: bool) -> void:
	if _world_root != null:
		_world_root.visible = vis


func _init_materials() -> void:
	_proc_mat = VoxelTownBuilderScript.get_shared_procedural_vc_material()
	_cliff_mat = H.create_cliff_sandstone_material()
	_masonry_mat = H.create_masonry_material()

	var wfsh := load(SHADER_WATERFALL_R24) as Shader
	if wfsh == null:
		wfsh = load(SHADER_WATERFALL_R21) as Shader
	if wfsh != null:
		var wfsm := ShaderMaterial.new()
		wfsm.shader = wfsh
		wfsm.set_shader_parameter("u_anim_time", -1.0)
		_waterfall_mat = wfsm
	else:
		var fb := StandardMaterial3D.new()
		fb.albedo_color = Color("#52D0E1", 0.80)
		fb.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_waterfall_mat = fb

	_foam_mat = StandardMaterial3D.new()
	_foam_mat.vertex_color_use_as_albedo = true
	_foam_mat.vertex_color_is_srgb = false
	_foam_mat.roughness = 0.72
	_foam_mat.emission_enabled = true
	_foam_mat.emission = Color("#D8F4F8")
	_foam_mat.emission_energy_multiplier = 0.14

	var msh := load(SHADER_WATERFALL_MIST) as Shader
	if msh != null:
		var msm := ShaderMaterial.new()
		msm.shader = msh
		_mist_mat = msm
	else:
		var mfb := StandardMaterial3D.new()
		mfb.albedo_color = Color(0.88, 0.98, 0.99, 0.65)
		mfb.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mist_mat = mfb


func _build_sculpted_cliff_crags() -> void:
	var col_lit := Color("#D89C56")
	var col_mid := Color("#BC7E3E")
	var col_deep := Color("#985F2D")
	var col_dark := Color("#744724")
	var col_grass := Color("#528036")
	var col_ivy := Color("#39682B")

	# 1. Core cliff masses under GatehouseForecourtPlaza & WestCliffPromenade (X in [-41, -22], Z in [-20, +15])
	_add_cliff_box(Vector3(-31.5, 5.2, -11.0), Vector3(18.5, 14.4, 17.5), 0.0, col_mid)
	_add_cliff_box(Vector3(-30.0, 5.2, 6.5), Vector3(15.5, 14.4, 17.0), 0.0, col_deep)

	# 2. Core cliff masses under EastCliffWingNorth / East (keep X<=39.0 EastQuayWaterfrontSE and X=31.6..36.4 Causeway0mElev 100% open at 0m!)
	_add_cliff_box(Vector3(44.0, 5.2, 1.5), Vector3(9.2, 14.4, 16.5), 0.0, col_mid)
	_add_cliff_box(Vector3(44.0, 5.2, 17.8), Vector3(9.2, 14.4, 15.8), 0.0, col_lit)
	# Flanking cliff wall north of Causeway0mElev & waterfall gorge (Z<=9.6 only, never blocking waterfront Z>=20 or causeway X=31.6..36.4!)
	_add_cliff_box(Vector3(34.0, 5.2, 2.0), Vector3(9.8, 14.4, 15.4), 0.0, col_deep)

	#    Continuous sculpted cliff shelf backing SouthCliffTerrace & supporting Stair_12m_18m_S / Stair_18m_24m_S cleanly (keeps X>=17.5 waterfall gorge open!)
	_add_cliff_box(Vector3(-4.5, 4.30, 13.0), Vector3(29.0, 14.30, 5.6), 0.0, col_deep)

	# 3. Sculpted South-Central Cliff Buttress Pillars (between Z=+6 and Z=+15, Y=0..12.5m)
	#    Breaks up vertical sandstone walls behind SouthCliffTerrace; avoids waterfall chute X=18.5..25.5 & stairs!
	var buttresses: Array[Array] = [
		[-24.0, 12.0, 15.2, 4.4, 3.6, 8.0],
		[-18.0, 11.72, 15.0, 4.8, 3.8, -6.0],
		[-12.0, 11.34, 14.8, 4.6, 3.6, 5.0],
		[-6.0,  10.8, 13.8, 4.4, 3.4, -5.0],
		[0.0,   11.68, 13.6, 4.8, 3.6, 6.0],
		[6.0,   11.2, 13.4, 4.6, 3.6, -4.0],
		[12.5,  11.82, 13.8, 4.8, 3.6, 7.0],
		[16.2,  10.4, 14.2, 3.8, 3.4, -8.0],
		# Lower waterline rocky ledges (Y=0..6m, Z=15..20) grounding SouthCliffTerrace behind harbor!
		[-16.0, 6.0, 18.5, 5.4, 4.2, 10.0],
		[-8.5,  5.6, 18.8, 5.6, 4.4, -8.0],
		[-1.0,  6.2, 18.2, 5.8, 4.2, 6.0],
		[6.5,   5.4, 18.6, 5.4, 4.2, -10.0],
		[13.5,  5.8, 18.0, 4.8, 4.0, 12.0],
	]
	for bi in range(buttresses.size()):
		var bt: Array = buttresses[bi]
		var bx := float(bt[0])
		var bh := float(bt[1])
		var bz := float(bt[2])
		var bw := float(bt[3])
		var bd := float(bt[4])
		var byaw := float(bt[5])
		var col := col_lit if bi % 2 == 0 else col_mid
		var bot_pad := 0.8 + 0.06 * float(bi)
		var tot_h := bh + 0.8 + bot_pad
		_add_cliff_box(Vector3(bx, bh - tot_h * 0.5, bz), Vector3(bw, tot_h, bd), byaw, col)
		H._add_box_local(_st_foliage, Vector3(bw * 0.80, 0.40, bd * 0.72), Vector3(bx, bh + 0.14, bz), byaw, col_grass)
		if bi % 2 == 0:
			H._add_box_local(_st_foliage, Vector3(0.75, 2.6, 0.42), Vector3(bx + 0.4, bh - 1.4, bz + bd * 0.48), byaw, col_ivy)

	# 4. Sculpted West & East Shoreline Talus Crags + Upper Cliff Outcrops (kept clear of 7-Arch Bridge, East Wing houses & 0m SE Quay)
	var shoreline_crags: Array[Array] = [
		[-48.5, 11.2, 12.5, 6.2, 5.8, 12.0],
		[-46.5, 11.6, -9.5, 6.5, 6.5, -10.0],
		[-45.8, 11.8, -17.5, 6.5, 6.8, 8.0],
		[-45.5, 11.5, -24.5, 6.5, 6.5, -14.0],
		[52.8,  11.2, 2.0,  6.2, 6.8, 6.0],
		[53.2,  11.0, 12.0, 6.4, 6.8, -6.0],
		[52.8,  10.8, 22.0, 6.2, 6.4, 8.0],
		[45.5,  6.2,  28.5, 7.6, 5.0, 6.0],
		[45.0,  5.8,  19.8, 6.8, 5.0, -8.0],
	]
	for si in range(shoreline_crags.size()):
		var sc: Array = shoreline_crags[si]
		var sx := float(sc[0])
		var sh := float(sc[1])
		var sz := float(sc[2])
		var sw := float(sc[3])
		var sd := float(sc[4])
		var syaw := float(sc[5])
		var sbot_pad := 1.2 + 0.06 * float(si)
		var stot_h := sh + 1.2 + sbot_pad
		_add_cliff_box(Vector3(sx, sh - stot_h * 0.5, sz), Vector3(sw, stot_h, sd), syaw, col_deep if si % 2 == 0 else col_lit)
		H._add_box_local(_st_foliage, Vector3(sw * 0.82, 0.42, sd * 0.82), Vector3(sx, sh + 0.14, sz), syaw, col_grass)
		if si % 2 == 1:
			var pinst := H.place_prop_glb(GLB_PINE_TREE, "ShoreCragPine_%d" % si, Vector3(sx, sh + 0.30, sz), float(si) * 43.0, 1.08, _cliff_root, false, 0.30)
			if pinst != null:
				H.tint_subtree_albedo(pinst, Color(0.74, 0.90, 0.72, 1.0))

	# 5. Upper West Crag Buttresses between +12m Forecourt & +24m Plaza (X in [-22..-19], Z in [-20..+12])
	for ui in range(6):
		var uz := -14.0 + float(ui) * 5.0
		var uy_top := 23.6
		_add_cliff_box(Vector3(-20.4, 17.8, uz), Vector3(3.6, 11.6, 4.4), float(ui % 3 - 1) * 8.0, col_lit if ui % 2 == 0 else col_dark)


func _build_7arch_bridge_and_west_bridgehead() -> void:
	var bridges := (_spec.get("connections", {}) as Dictionary).get("bridges", []) as Array
	var b_spec: Dictionary = {}
	for bv in bridges:
		if str((bv as Dictionary)["id"]) == "Viaduct7Arch12m":
			b_spec = bv as Dictionary
			break
	var p0_arr := b_spec.get("p0", [-64.0, 12.0, 14.0]) as Array
	var p1_arr := b_spec.get("p1", [-32.5, 12.5, -10.0]) as Array
	var b_start := Vector3(float(p0_arr[0]), float(p0_arr[1]), float(p0_arr[2]))
	var b_end := Vector3(float(p1_arr[0]), float(p1_arr[1]), float(p1_arr[2]))
	var deck_w := float(b_spec.get("width_m", 7.6))
	var num_arches := int(b_spec.get("arches", 7))

	var span := b_end - b_start
	var h_len := Vector2(span.x, span.z).length()
	var b_yaw := rad_to_deg(atan2(-span.z, span.x))
	var b_basis := Basis(Vector3.UP, deg_to_rad(b_yaw))
	var slope_deg := rad_to_deg(atan2(span.y, h_len))
	var b_slope := b_basis * Basis(Vector3.FORWARD, deg_to_rad(-slope_deg))

	var col_stone := Color("#BEB19D")
	var col_stone_dark := Color("#938572")
	var col_coping := Color("#D5C9B5")
	var col_road := Color("#AA9C87")

	# 1. WestBridgeheadPad (cx=-70.36, cz=18.85, w=16.0, d=10.0, yaw=37.304, y=12.0)
	var wh_center := Vector3(-70.36, 12.0, 18.85)
	H._add_box_local(_st_masonry, Vector3(15.90, 14.30, 9.90), Vector3(wh_center.x, 4.45, wh_center.z), b_yaw, col_stone_dark)
	H._add_box_local(_st_masonry, Vector3(16.0, 0.40, 10.0), Vector3(wh_center.x, 11.80, wh_center.z), b_yaw, col_road)
	_sup.add_box("WestBridgeheadPad", Vector3(wh_center.x, 11.6, wh_center.z), Vector3(16.0, 0.8, 10.0), b_yaw)
	walkable_box_specs.append({"id": "WestBridgeheadPad", "pos": Vector3(wh_center.x, 11.6, wh_center.z), "size": Vector3(16.0, 0.8, 10.0), "yaw": b_yaw})
	# WestBridgehead guardrails (West closed, North/South closed, East joins bridge)
	H._add_box_local(_st_masonry, Vector3(15.44, 1.0, 0.44), wh_center + b_basis * Vector3(0.28, 0.52, -4.76), b_yaw, col_stone)
	H._add_box_local(_st_masonry, Vector3(15.44, 1.0, 0.44), wh_center + b_basis * Vector3(0.28, 0.52, 4.76), b_yaw, col_stone)
	H._add_box_local(_st_masonry, Vector3(0.50, 1.1, 9.94), wh_center + b_basis * Vector3(-7.75, 0.57, 0.0), b_yaw, col_coping)
	guardrail_box_specs.append({"id": "WestBridgeheadRail_L", "pos": wh_center + b_basis * Vector3(0.0, 1.2, -4.78), "size": Vector3(16.2, 2.4, 0.48), "yaw": b_yaw})
	guardrail_box_specs.append({"id": "WestBridgeheadRail_R", "pos": wh_center + b_basis * Vector3(0.0, 1.2, 4.78), "size": Vector3(16.2, 2.4, 0.48), "yaw": b_yaw})
	guardrail_box_specs.append({"id": "WestBridgeheadRail_End", "pos": wh_center + b_basis * Vector3(-7.75, 1.2, 0.0), "size": Vector3(0.54, 2.4, 10.2), "yaw": b_yaw})

	# 2. 7.6m 7-Arch Bridge Deck & Parapets
	var b_mid := (b_start + b_end) * 0.5
	var deck_len := span.length() + 1.4
	H._add_box_basis(_st_masonry, Vector3(deck_len, 0.80, deck_w), b_mid - Vector3(0.0, 0.40, 0.0), b_slope, col_road)
	_sup.add_box("Bridge7ArchDeck", b_mid - Vector3(0.0, 0.40, 0.0), Vector3(deck_len, 0.80, deck_w), b_yaw)
	walkable_box_specs.append({"id": "Bridge7ArchDeck", "pos": b_mid - Vector3(0.0, 0.40, 0.0), "size": Vector3(deck_len, 0.80, deck_w), "basis": b_slope})

	for side_v in [-1.0, 1.0]:
		var pz := float(side_v) * (deck_w * 0.5 - 0.22)
		H._add_box_basis(_st_masonry, Vector3(deck_len, 0.92, 0.42), b_mid + b_slope * Vector3(0.0, 0.46, pz), b_slope, col_stone)
		H._add_box_basis(_st_masonry, Vector3(deck_len + 0.06, 0.16, 0.52), b_mid + b_slope * Vector3(0.0, 0.98, pz), b_slope, col_coping)
		guardrail_box_specs.append({"id": "Bridge7ArchRail_%s" % ("N" if side_v < 0 else "S"), "pos": b_mid + b_slope * Vector3(0.0, 1.2, pz), "size": Vector3(deck_len, 2.4, 0.46), "basis": b_slope})

	# 8 Grounded Piers & 7 Arches
	var arch_span := h_len / float(num_arches)
	for pi in range(num_arches + 1):
		var t := float(pi) / float(num_arches)
		var pp := b_start.lerp(b_end, t)
		var pier_h := pp.y + 3.0
		if pi < num_arches:
			H._add_box_local(_st_masonry, Vector3(1.18, pier_h, deck_w + 0.22), Vector3(pp.x, (pp.y - 3.0) * 0.5, pp.z), b_yaw, col_stone_dark)
			H._add_box_local(_st_masonry, Vector3(1.70, 3.6, deck_w + 0.80), Vector3(pp.x, 0.0, pp.z), b_yaw, col_stone_dark)
		if pi >= 1 and pi <= num_arches - 1:
			for side_v in [-1.0, 1.0]:
				var post_pos := pp + b_basis * Vector3(0.0, 0.0, float(side_v) * (deck_w * 0.5 - 0.18))
				H._add_box_local(_st_masonry, Vector3(0.70, 1.44, 0.70), post_pos + Vector3(0.0, 0.72, 0.0), b_yaw, col_coping)
				solid_box_specs.append({"id": "BridgePierCap_%d_%d" % [pi, int(side_v)], "tier": "+12m", "shape": "box", "pos": post_pos + Vector3(0.0, 0.72, 0.0), "size": Vector3(0.70, 1.44, 0.70), "yaw": b_yaw, "register_entity": false})
				H.add_wooden_pole_lantern(_st_wood, _st_flame_outer, _st_flame_core, _props_root, post_pos + Vector3(0.0, 1.44, 0.0), "+12m", "BridgePostLamp_%d_%d" % [pi, int(side_v)], pi == 2 or pi == 5, prop_collider_specs, audit_items)

	for ai in range(num_arches):
		var p0 := b_start.lerp(b_end, float(ai) / float(num_arches))
		var p1 := b_start.lerp(b_end, float(ai + 1) / float(num_arches))
		var ac := (p0 + p1) * 0.5
		var ar := (arch_span - 1.18) * 0.5
		var spring_y := ac.y - ar - 0.95
		var segs := 12
		for si in range(segs):
			var am0 := float(si) / float(segs) * PI
			var am1 := float(si + 1) / float(segs) * PI
			var am := (am0 + am1) * 0.5
			var x_a := -cos(am0) * (ar - 0.02)
			var x_b := -cos(am1) * (ar - 0.02)
			var off_x := (x_a + x_b) * 0.5
			var vy := spring_y + sin(am) * ar
			var spandrel_h := maxf(0.28, (ac.y - 0.65) - (vy + 0.14))
			var seg_w := maxf(0.03, absf(x_b - x_a) - 0.004)
			H._add_box_local(_st_masonry, Vector3(seg_w, spandrel_h, deck_w - 0.10), Vector3(ac.x, (vy + 0.14) + spandrel_h * 0.5, ac.z) + b_basis * Vector3(off_x, 0.0, 0.0), b_yaw, col_stone)
			H._add_box_local(_st_masonry, Vector3(maxf(0.02, seg_w * 0.88), 0.28, deck_w + 0.14), Vector3(ac.x, vy, ac.z) + b_basis * Vector3(off_x, 0.0, 0.0), b_yaw, col_coping)

	# 3. GatehouseBastionPad (cx=-32.5, cz=-10.0, w=10.6, d=15.6, yaw=37.304, y=12.5)
	var gp := Vector3(-32.5, 12.5, -10.0)
	H._add_box_local(_st_masonry, Vector3(10.50, 14.30, 15.50), Vector3(gp.x, 4.45, gp.z), b_yaw, col_stone_dark)
	H._add_box_local(_st_masonry, Vector3(10.40, 0.36, 15.40), Vector3(gp.x, 11.78, gp.z), b_yaw, col_road)
	_sup.add_box("GatehouseBastionPad", Vector3(gp.x, 12.1, gp.z), Vector3(10.6, 0.8, 15.6), b_yaw)
	walkable_box_specs.append({"id": "GatehouseBastionPad", "pos": Vector3(gp.x, 12.1, gp.z), "size": Vector3(10.6, 0.8, 15.6), "yaw": b_yaw})

	# Overhead festive bridge pennant ropes (>= 4.2m clearance!)
	var banner_cols: Array[Color] = [Color("#C9362B"), Color("#E6B330"), Color("#2E6CA8"), Color("#ECE2CC"), Color("#D96E2B")]
	for ri in range(5):
		var rp := b_start.lerp(b_end, 0.18 + float(ri) * 0.15)
		var p_l := rp + b_basis * Vector3(0.0, 4.35, -(deck_w * 0.5 - 0.24))
		var p_r := rp + b_basis * Vector3(0.0, 4.35, (deck_w * 0.5 - 0.24))
		H._add_box_local(_st_wood, Vector3(0.12, 3.6, 0.12), p_l - Vector3(0.0, 1.8, 0.0), b_yaw, Color("#2A282E"))
		H._add_box_local(_st_wood, Vector3(0.12, 3.6, 0.12), p_r - Vector3(0.0, 1.8, 0.0), b_yaw, Color("#2A282E"))
		H._add_box_local(_st_wood, Vector3(0.05, 0.05, deck_w), rp + Vector3(0.0, 4.28, 0.0), b_yaw, Color("#4E3320"))
		for fi in range(7):
			var ft := lerpf(0.12, 0.88, float(fi) / 6.0)
			var fp := p_l.lerp(p_r, ft)
			var fsag := sin(ft * PI) * 0.38
			H._add_box_local(_st_wood, Vector3(0.06, 0.56, 0.44), fp - Vector3(0.0, 0.34 + fsag, 0.0), b_yaw + 6.0, banner_cols[(ri + fi) % banner_cols.size()])

	# Covered Caravan Wagons tucked along bridge flanks leaving central >= 4.5m clear lane
	_build_bridge_caravan_wagon(b_start.lerp(b_end, 0.26) + b_basis * Vector3(0.0, 0.0, -2.2), b_yaw + 3.0)
	_build_bridge_caravan_wagon(b_start.lerp(b_end, 0.62) + b_basis * Vector3(0.0, 0.0, 2.2), b_yaw - 4.0)


func _build_12m_walkable_decks_and_rails() -> void:
	var t12: Dictionary = (_spec.get("tiers", {}) as Dictionary).get("+12m", {}) as Dictionary
	var decks := t12.get("walkable_decks", []) as Array

	var col_cobble := Color("#BEB19D")
	var col_plank := Color("#9A6B42")
	var col_beam := Color("#5E3C22")
	var col_rail := Color("#6E4626")

	for d_v in decks:
		var dk := d_v as Dictionary
		var did := str(dk["id"])
		if did in ["WestBridgeheadPad", "Bridge7ArchDeck", "GatehouseBastionPad", "ElevCarDeck12m"]:
			continue
		var x0 := float(dk["x0"])
		var x1 := float(dk["x1"])
		var z0 := float(dk["z0"])
		var z1 := float(dk["z1"])
		var dy := float(dk["y"])
		var cx := (x0 + x1) * 0.5
		var cz := (z0 + z1) * 0.5
		var w := x1 - x0
		var d := z1 - z0
		var mat_k := str(dk.get("material", "stone"))

		var deck_col := col_plank if ("timber" in mat_k) else col_cobble
		var thick := 0.38 if ("timber" in mat_k) else 0.50
		var st_tgt := _st_wood if ("timber" in mat_k) else _st_masonry

		if did == "SouthCliffTerrace":
			# Notch out Z in [21.45, 22.0] along X in [-24.2, -13.5] so Stair_6m_12m (Z=[21.5, 24.5]) is 100% clear!
			var segs_sct: Array[Array] = [
				["SouthCliffTerrace_W", -35.0, -24.2, 15.5, 22.0],
				["SouthCliffTerrace_MidN", -24.2, -13.5, 15.5, 21.45],
				["SouthCliffTerrace_E", -13.5, 28.5, 15.5, 22.0],
			]
			for sg in segs_sct:
				var sx0 := float(sg[1])
				var sx1 := float(sg[2])
				var sz0 := float(sg[3])
				var sz1 := float(sg[4])
				var scx := (sx0 + sx1) * 0.5
				var scz := (sz0 + sz1) * 0.5
				var sw := sx1 - sx0
				var sd := sz1 - sz0
				H._add_box(st_tgt, Vector3(sw, thick, sd), Vector3(scx, dy - thick * 0.5, scz), 0.0, deck_col)
				_sup.add_box(str(sg[0]), Vector3(scx, dy - thick * 0.5, scz), Vector3(sw, thick, sd), 0.0)
				walkable_box_specs.append({"id": str(sg[0]), "pos": Vector3(scx, dy - thick * 0.5, scz), "size": Vector3(sw, thick, sd), "yaw": 0.0})
		else:
			var vis_d := (z1 - 22.02) if did == "Landing12mSW_StairApron" else d
			var vis_cz := ((22.02 + z1) * 0.5) if did == "Landing12mSW_StairApron" else cz
			H._add_box(st_tgt, Vector3(w, thick, vis_d), Vector3(cx, dy - thick * 0.5, vis_cz), 0.0, deck_col)
			_sup.add_box(did, Vector3(cx, dy - thick * 0.5, cz), Vector3(w, thick, d), 0.0)
			walkable_box_specs.append({"id": did, "pos": Vector3(cx, dy - thick * 0.5, cz), "size": Vector3(w, thick, d), "yaw": 0.0})

		# Solid support under intermediate landings & aprons stopping cleanly below deck bottom
		if did == "Landing_18m_S" or did == "Landing18m_S":
			H._add_box(_st_masonry, Vector3(w - 0.16, dy - 11.2, d - 0.16), Vector3(cx, (dy + 11.2) * 0.5 - 0.1, cz), 0.0, Color("#988A76"))
		elif did == "Landing18m_NW":
			H._add_box(_st_masonry, Vector3(w - 0.16, dy - 10.2, d - 0.16), Vector3(cx, (dy + 10.2) * 0.5 - 0.1, cz), 0.0, Color("#988A76"))
		elif did == "Landing12mSW_StairApron":
			var sw_d := z1 - 22.02
			var sw_cz := (22.02 + z1) * 0.5
			H._add_box(_st_masonry, Vector3(w - 0.16, 14.8, sw_d - 0.16), Vector3(cx, 4.55, sw_cz), 0.0, Color("#988A76"))
		elif did == "Landing12mS_StairApproach":
			H._add_box(_st_masonry, Vector3(w - 0.16, 14.9, d - 0.16), Vector3(cx, 4.50, cz), 0.0, Color("#988A76"))
		elif did == "SouthCliffTerrace":
			# Full-height heavy timber trestle bents grounded onto 0m quays / -2.8m riverbed + stone plinth footings (skipping waterfall gorge X=17..27!)
			var sx := -32.5
			while sx <= 28.0:
				var in_existing_pier := (sx >= -28.5 and sx <= -23.5) or (sx >= -14.0 and sx <= -9.0) or (sx >= 17.0 and sx <= 27.0)
				if not in_existing_pier:
					var bot_y := -2.9
					var col_h := (dy - 0.25) - bot_y
					var col_cy := bot_y + col_h * 0.5
					var tz := 20.95 if (sx >= -24.0 and sx <= -13.8) else 21.45
					var beam_d := maxf(2.0, (tz - 0.22) - 15.95)
					var beam_cz := 15.95 + beam_d * 0.5
					H._add_box(_st_wood, Vector3(0.42, col_h, 0.42), Vector3(sx, col_cy, tz), 0.0, Color("#56381F"))
					H._add_box(_st_masonry, Vector3(0.76, 0.90, 0.76), Vector3(sx, 0.35, tz), 0.0, Color("#968875"))
					H._add_box(_st_wood, Vector3(0.36, 0.34, beam_d), Vector3(sx, dy - 0.46, beam_cz), 0.0, col_beam)
					H.add_timber_diagonal_strut(_st_wood, Vector3(sx, dy - 3.6, tz), Vector3(sx, dy - 0.35, 16.2), 0.26, col_beam)
					H.add_timber_diagonal_strut(_st_wood, Vector3(sx, dy - 3.4, tz), Vector3(clampf(sx + 2.4, -34.0, 28.0), dy - 0.35, tz), 0.24, col_beam)
				sx += 5.4
			# Horizontal ledger tie beam tying SouthCliffTerrace trestles east of Landing_6.25m (X=-23.5..+17.0)
			H._add_box(_st_wood, Vector3(40.5, 0.32, 0.32), Vector3(-3.25, 6.2, 21.45), 0.0, col_beam)
			# Stone waterfall-gorge bridge piers framing X=17.8 & X=26.2 cleanly all the way down to -2.9m riverbed!
			H._add_box(_st_masonry, Vector3(1.6, 15.0, 6.32), Vector3(17.8, 4.6, 18.7), 0.0, Color("#968875"))
			H._add_box(_st_masonry, Vector3(1.6, 15.0, 6.32), Vector3(26.2, 4.6, 18.7), 0.0, Color("#968875"))
			# Sculpted Harbor Retaining-Wall Arcade behind 0m blue-white awning (X=1.2..9.6, Z=22.2) replacing blank tan wall!
			H._add_box(_st_masonry, Vector3(8.8, 7.8, 1.4), Vector3(5.4, 3.7, 21.6), 0.0, Color("#8E7F6B"))
			H._add_box(_st_masonry, Vector3(9.1, 0.42, 1.65), Vector3(5.4, 7.6, 21.6), 0.0, Color("#C6B8A2"))
			for ai in range(3):
				var ax := 2.4 + float(ai) * 3.0
				H._add_box(_st_masonry, Vector3(1.55, 4.2, 0.45), Vector3(ax, 2.35, 22.30), 0.0, Color("#4D4238"))
				H._add_box(_st_masonry, Vector3(0.55, 5.80, 0.65), Vector3(ax - 1.5, 2.75, 22.35), 0.0, Color("#B4A690"))
			H._add_box(_st_masonry, Vector3(0.55, 5.80, 0.65), Vector3(9.9, 2.75, 22.35), 0.0, Color("#B4A690"))
			# Soft warm fill OmniLight3D inside Gatehouse Arch & under SouthCliffTerrace / Causeway0mElev so zero dead-black shadows
			var fill_spots: Array[Array] = [
				["GatehouseArchFillLight", Vector3(-32.5, 15.8, -10.0), 2.2, 11.5],
				["SouthTerraceUnderLightW", Vector3(6.5, 4.2, 23.0), 1.6, 13.0],
				["SouthTerraceUnderLightE", Vector3(28.5, 4.5, 18.0), 1.8, 12.5],
				["CausewayTunnelFillLight", Vector3(34.0, 5.2, 16.5), 1.8, 11.5],
			]
			for fl in fill_spots:
				var omni := OmniLight3D.new()
				omni.name = str(fl[0])
				omni.position = fl[1] as Vector3
				omni.light_color = Color("#FFCA7A")
				omni.light_energy = float(fl[2])
				omni.omni_range = float(fl[3])
				omni.omni_attenuation = 1.4
				omni.shadow_enabled = false
				_props_root.add_child(omni)
		elif did == "WestCliffPromenade":
			var wz := -1.0
			while wz <= 14.5:
				H.add_timber_diagonal_strut(_st_wood, Vector3(-28.0, dy - 3.6, wz), Vector3(-41.6, dy - 0.25, wz), 0.26, col_beam)
				wz += 4.5

	# Complete +12m Perimeter Guardrails (leaving exact openings for 7-arch bridge, stairs & elevator!)
	# 1. GatehouseForecourtPlaza & WestCliffPromenade outer edges
	_add_rail("Forecourt_N_W", Vector3(-42.0, 12.5, -20.0), Vector3(-30.5, 12.5, -20.0), col_rail)
	_add_rail("Forecourt_N_E", Vector3(-27.5, 12.5, -20.0), Vector3(-22.5, 12.5, -20.0), col_rail)
	_add_rail("Forecourt_E", Vector3(-22.5, 12.5, -20.0), Vector3(-22.5, 12.5, 15.5), col_rail)
	_add_rail("WestProm_W_S", Vector3(-42.0, 12.5, 2.6), Vector3(-42.0, 12.5, 15.5), col_rail)
	_add_rail("WestProm_W_N", Vector3(-42.0, 12.5, -20.0), Vector3(-42.0, 12.5, -13.0), col_rail)
	_add_rail("WestProm_S_W", Vector3(-42.0, 12.5, 15.5), Vector3(-35.0, 12.5, 15.5), col_rail)
	_add_rail("WestProm_W_Corner", Vector3(-35.0, 12.5, 15.5), Vector3(-35.0, 12.5, 22.0), col_rail)

	# 2. SouthCliffTerrace N & S edges (leaving X=7.5..11.5 on N and X=-13.5..-9.5 on S open, and jogging cleanly past Stair_6m_12m!)
	_add_rail("SouthTerr_N_W", Vector3(-22.5, 12.5, 15.5), Vector3(7.5, 12.5, 15.5), col_rail)
	_add_rail("SouthTerr_N_E", Vector3(11.5, 12.5, 15.5), Vector3(28.5, 12.5, 15.5), col_rail)
	_add_rail("SouthTerr_S_W", Vector3(-35.0, 12.5, 22.0), Vector3(-24.2, 12.5, 22.0), col_rail)
	_add_rail("SouthTerr_S_Jog", Vector3(-24.2, 12.5, 22.0), Vector3(-24.2, 12.5, 21.38), col_rail)
	_add_rail("SouthTerr_S_StairN", Vector3(-24.2, 12.5, 21.38), Vector3(-13.5, 12.5, 21.38), col_rail)
	_add_rail("SouthTerr_S_E", Vector3(-9.5, 12.5, 22.0), Vector3(28.5, 12.5, 22.0), col_rail)
	_add_rail("Apron12SW_S", Vector3(-13.5, 12.5, 25.0), Vector3(-9.5, 12.5, 25.0), col_rail)
	_add_rail("Apron12SW_E", Vector3(-9.5, 12.5, 22.0), Vector3(-9.5, 12.5, 25.0), col_rail)
	_add_rail("Apron12S_N", Vector3(7.5, 12.5, 12.5), Vector3(11.5, 12.5, 12.5), col_rail)
	_add_rail("Apron12S_E", Vector3(11.5, 12.5, 12.5), Vector3(11.5, 12.5, 15.5), col_rail)

	# 3. East Wing & ElevHall12m outer edges
	_add_rail("EastWing_Bypass_W", Vector3(28.5, 12.5, 22.0), Vector3(28.5, 12.5, 26.0), col_rail)
	_add_rail("EastWing_S", Vector3(28.5, 12.5, 26.0), Vector3(48.5, 12.5, 26.0), col_rail)
	_add_rail("EastWing_E", Vector3(48.5, 12.5, -6.5), Vector3(48.5, 12.5, 26.0), col_rail)
	_add_rail("EastWing_N", Vector3(31.0, 12.5, -6.5), Vector3(48.5, 12.5, -6.5), col_rail)
	_add_rail("EastWing_NW", Vector3(31.0, 12.5, -6.5), Vector3(31.0, 12.5, 9.8), col_rail)
	_add_rail("ElevHall12m_N", Vector3(28.5, 12.5, 9.8), Vector3(31.8, 12.5, 9.8), col_rail)
	_add_rail("ElevHall12m_W", Vector3(28.5, 12.5, 9.8), Vector3(28.5, 12.5, 15.5), col_rail)

	# 4. Intermediate +18.25m Landings guardrails
	# Landing18m_S (X=-7..-3, Z=12.5..15.8): West open to Stair_18m_24m_S, East open to Stair_12m_18m_S!
	_add_rail("Land18S_N", Vector3(-7.0, 18.25, 12.5), Vector3(-3.0, 18.25, 12.5), Color("#C2B49F"))
	_add_rail("Land18S_S", Vector3(-7.0, 18.25, 15.8), Vector3(-3.0, 18.25, 15.8), Color("#C2B49F"))
	# Landing18m_NW (X=-31..-23, Z=-34.5..-30.5): South open at X=-30.5..-27.5 & X=-26.0..-23.0 for stairs!
	_add_rail("Land18NW_N", Vector3(-31.0, 18.25, -34.5), Vector3(-23.0, 18.25, -34.5), Color("#C2B49F"))
	_add_rail("Land18NW_W", Vector3(-31.0, 18.25, -34.5), Vector3(-31.0, 18.25, -30.5), Color("#C2B49F"))
	_add_rail("Land18NW_E", Vector3(-23.0, 18.25, -34.5), Vector3(-23.0, 18.25, -30.5), Color("#C2B49F"))
	_add_rail("Land18NW_S_Mid", Vector3(-27.5, 18.25, -30.5), Vector3(-26.0, 18.25, -30.5), Color("#C2B49F"))


func _build_waterfall_and_gorge() -> void:
	var wf: Dictionary = (_spec.get("landmarks", {}) as Dictionary).get("waterfall", {}) as Dictionary
	var wf_x := float(wf.get("x", 22.0))
	var crest_y := float(wf.get("crest_y", 22.2))
	var crest_z := float(wf.get("crest_z", 10.8))
	var plunge_z := float(wf.get("plunge_z", 14.8))
	var width_m := float(wf.get("width_m", 4.2))

	var col_wet := Color("#6E4C36")
	var col_dark := Color("#564034")
	var col_dry_lit := Color("#D89C56")

	# Wet rock chute backdrop behind waterfall (Z=8.4..10.6, safely behind SouthCliffTerrace Z=15.5)
	_add_cliff_box(Vector3(wf_x, 11.2, crest_z - 1.6), Vector3(width_m + 2.4, 24.4, 2.2), 0.0, col_wet)
	_add_cliff_box(Vector3(wf_x - width_m * 0.62, 10.5, crest_z - 0.3), Vector3(2.2, 22.0, 3.0), 16.0, col_dark)
	_add_cliff_box(Vector3(wf_x + width_m * 0.62, 10.5, crest_z - 0.3), Vector3(2.2, 22.0, 3.0), -16.0, col_dark)
	# Mid-cliff wet splash shelf
	_add_cliff_box(Vector3(wf_x, 12.6, crest_z + 0.6), Vector3(width_m + 0.6, 1.4, 1.8), 0.0, col_dark)
	# Stone crest weir lip at Y=22.2
	H._add_box(_st_masonry, Vector3(width_m + 1.4, 1.6, 2.6), Vector3(wf_x, crest_y + 0.2, crest_z - 0.8), 0.0, Color("#887E70"))

	# Dry rock ridge between waterfall (X=22+2.1=24.1) and Elevator shaft (X=34, Z=12)
	_add_cliff_box(Vector3(27.5, 5.4, 11.8), Vector3(4.2, 13.0, 4.4), 0.0, col_dry_lit)

	# Curved double-layer translucent flowing water ribbons
	var wf_cols: Array[Color] = [Color("#2B9BB0"), Color("#42BFCF"), Color("#56D0DE"), Color("#6EE0EB")]
	var upper_b := Basis(Vector3.RIGHT, deg_to_rad(-8.0))
	var lower_b := Basis(Vector3.RIGHT, deg_to_rad(-11.0))
	for col_i in range(9):
		var t_c := float(col_i) / 8.0
		var sgn_c := (t_c - 0.5) * 2.0
		var wx := wf_x + lerpf(-width_m * 0.44, width_m * 0.44, t_c)
		var arc_z := (1.0 - sgn_c * sgn_c) * 0.55
		var col_w := wf_cols[col_i % wf_cols.size()]
		var ribbon_yaw := deg_to_rad(-sgn_c * 12.0)
		var up_basis := Basis(Vector3.UP, ribbon_yaw) * upper_b
		var low_basis := Basis(Vector3.UP, ribbon_yaw) * lower_b
		H._add_box_basis(_st_waterfall, Vector3(0.60, 9.6, 0.24), Vector3(wx, 17.6, crest_z + 0.6 + arc_z), up_basis, col_w)
		H._add_box_basis(_st_waterfall, Vector3(0.42, 9.2, 0.16), Vector3(wx, 17.6, crest_z + 0.9 + arc_z), up_basis, Color("#E8FAFD"))
		H._add_box_basis(_st_waterfall, Vector3(0.68, 13.8, 0.24), Vector3(wx + sgn_c * 0.2, 6.6, lerpf(crest_z + 1.0, plunge_z - 0.6, 0.5) + arc_z), low_basis, col_w)
		H._add_box_basis(_st_waterfall, Vector3(0.44, 13.2, 0.16), Vector3(wx + sgn_c * 0.2, 6.6, lerpf(crest_z + 1.3, plunge_z - 0.3, 0.5) + arc_z), low_basis, Color("#F2FCFE"))

	# Soft plunge mist strips & particle spray
	for mi in range(12):
		var ang := float(mi) / 12.0 * TAU
		var rad := 1.4 + float(mi % 3) * 0.95
		var mx := wf_x + cos(ang) * rad
		var mz := plunge_z + sin(ang) * (rad * 0.72)
		H.add_mist_quad(_st_mist, Vector3(mx, 0.22 + float(mi % 3) * 0.14, mz), Vector2(2.6, 2.2), -76.0, rad_to_deg(ang), Color("#F0FCFD"))

	var drop_mesh := BoxMesh.new()
	drop_mesh.size = Vector3(0.24, 0.24, 0.24)
	var spray := CPUParticles3D.new()
	spray.name = "R21WaterfallSpray"
	spray.position = Vector3(wf_x, 0.85, plunge_z)
	spray.amount = 36
	spray.lifetime = 0.95
	spray.preprocess = 0.8
	spray.mesh = drop_mesh
	spray.material_override = _foam_mat
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	spray.emission_box_extents = Vector3(2.4, 0.35, 1.2)
	spray.direction = Vector3(0.0, 1.0, 0.35)
	spray.spread = 48.0
	spray.gravity = Vector3(0.0, -3.2, 0.0)
	spray.initial_velocity_min = 1.4
	spray.initial_velocity_max = 2.8
	_waterfall_root.add_child(spray)


func _place_12m_buildings() -> void:
	for b_v in (_spec.get("buildings", []) as Array):
		var b := b_v as Dictionary
		if str(b["tier"]) != "+12m":
			continue
		var rec := H.place_r21_building(_houses_root, b, _sup, _st_masonry, _st_wood, solid_box_specs, audit_items)
		building_records.append(rec)
		asset_load_status["bld_" + str(b["id"])] = {"path": rec["glb_path"], "loaded": rec["loaded"], "scale": rec["scale"]}


func _build_midcliff_props_and_pennants() -> void:
	# High-hung colorful laundry/pennant ropes above +12m walkways (>= 3.8m above floor!)
	var lines: Array[Array] = [
		[Vector3(-34.0, 16.6, 17.0), Vector3(-24.0, 16.6, 17.0)],
		[Vector3(-12.0, 16.6, 16.8), Vector3(4.0, 16.6, 16.8)],
		[Vector3(28.0, 16.6, 16.8), Vector3(39.0, 16.6, 16.8)],
		[Vector3(38.0, 16.6, 3.0), Vector3(45.0, 16.6, 3.0)],
	]
	var cloth_cols: Array[Color] = [Color("#ECE5D8"), Color("#D44A3A"), Color("#3B7AB8"), Color("#EAB838"), Color("#56985C")]
	for li in range(lines.size()):
		var p0 := (lines[li] as Array)[0] as Vector3
		var p1 := (lines[li] as Array)[1] as Vector3
		var span := p1 - p0
		var lyaw := rad_to_deg(atan2(-span.z, span.x))
		H._add_box_local(_st_wood, Vector3(span.length(), 0.04, 0.04), (p0 + p1) * 0.5, lyaw, Color("#4E3320"))
		for ci in range(5):
			var t := lerpf(0.15, 0.85, float(ci) / 4.0)
			var cp := p0.lerp(p1, t)
			var sag := sin(t * PI) * 0.28
			H._add_box_local(_st_wood, Vector3(0.46, 0.62, 0.06), cp - Vector3(0.0, 0.34 + sag, 0.0), lyaw + 4.0, cloth_cols[(li + ci) % cloth_cols.size()])

	# Crates, Flower Barrels & Lamps on +12m walkable decks (snapped to support surface)
	var crate_spots: Array[Vector3] = [
		Vector3(-25.5, 12.5, -17.5), Vector3(-40.6, 12.5, -14.2), Vector3(-39.5, 12.5, 12.5),
		Vector3(-20.0, 12.5, 20.4), Vector3(2.0, 12.5, 20.4), Vector3(24.0, 12.5, 20.4),
		Vector3(34.5, 12.5, 23.5), Vector3(36.0, 12.5, -4.0),
	]
	for ci in range(crate_spots.size()):
		var cp := crate_spots[ci]
		H.add_crate_barrel_cluster(_st_wood, cp, float(ci) * 28.0, "+12m", "MidCrate_%d" % ci, prop_collider_specs, audit_items)
		H.place_prop_glb(GLB_BARREL_FLOWERS, "MidFlower_%d" % ci, cp + Vector3(-0.85, 0.0, -0.35), float(ci) * 35.0, 0.95, _props_root, true)
		prop_collider_specs.append({"id": "MidFlower_%d" % ci, "tier": "+12m", "shape": "cylinder", "radius": 0.42, "height": 0.90, "pos": cp + Vector3(-0.85, 0.45, -0.35), "yaw": 0.0})
		audit_items.append({"id": "mid_flower_%d" % ci, "category": "flower_barrel", "tier": "+12m", "pos": cp + Vector3(-0.85, 0.0, -0.35), "size": Vector3(0.8, 0.9, 0.8), "yaw": 0.0, "sample_mode": "center", "allow_water": false})

	var lamps: Array[Vector3] = [
		Vector3(-26.0, 12.5, -5.0), Vector3(-40.8, 12.5, 14.2), Vector3(-18.0, 12.5, 21.0),
		Vector3(1.5, 12.5, 21.0), Vector3(16.0, 12.5, 21.0), Vector3(29.8, 12.5, 24.5),
		Vector3(37.5, 12.5, 4.5), Vector3(38.0, 12.5, 16.5),
	]
	for li in range(lamps.size()):
		H.add_wooden_pole_lantern(_st_wood, _st_flame_outer, _st_flame_core, _props_root, lamps[li], "+12m", "MidLamp_%d" % li, li % 2 == 0, prop_collider_specs, audit_items)


func _build_bridge_caravan_wagon(pos: Vector3, yaw_deg: float) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var col_wood := Color("#6E4424")
	var col_trim := Color("#462B18")
	H._add_box_local(_st_wood, Vector3(2.45, 0.42, 1.28), pos + Vector3(0.0, 0.56, 0.0), yaw_deg, col_wood)
	for sx_v in [-0.78, 0.78]:
		for sz_v in [-0.68, 0.68]:
			var wc := pos + b * Vector3(float(sx_v), 0.36, float(sz_v))
			H._add_box_local(_st_wood, Vector3(0.68, 0.68, 0.12), wc, yaw_deg, col_trim)
	# Warm ochre-terracotta woven canvas wagon tilt over dark timber ribs (replaces white stair-stepped blocks!)
	H._add_box_local(_st_wood, Vector3(1.88, 0.88, 1.22), pos + b * Vector3(-0.14, 1.16, 0.0), yaw_deg, Color("#C69B62"))
	H._add_box_local(_st_wood, Vector3(1.92, 0.16, 1.16), pos + b * Vector3(-0.14, 1.62, 0.0), yaw_deg, Color("#A45234"))
	for rx_i in [-0.95, -0.45, 0.05, 0.55]:
		H._add_box_local(_st_wood, Vector3(0.10, 0.96, 1.34), pos + b * Vector3(float(rx_i), 1.18, 0.0), yaw_deg, col_trim)
	# Wooden supply barrel & crate tucked on front wagon tray
	H._add_box_local(_st_wood, Vector3(0.42, 0.44, 0.42), pos + b * Vector3(0.95, 0.96, -0.26), yaw_deg + 14.0, Color("#8E5D32"))
	H._add_box_local(_st_wood, Vector3(0.38, 0.36, 0.38), pos + b * Vector3(0.96, 0.92, 0.24), yaw_deg - 10.0, Color("#B5804B"))
	prop_collider_specs.append({"id": "BridgeWagon_%d_%d" % [roundi(pos.x), roundi(pos.z)], "tier": "+12m", "shape": "box", "pos": pos + Vector3(0.0, 0.85, 0.0), "size": Vector3(2.55, 1.65, 1.48), "yaw": yaw_deg})
	audit_items.append({"id": "bridge_wagon_%d_%d" % [roundi(pos.x), roundi(pos.z)], "category": "wagon", "tier": "+12m", "pos": pos, "size": Vector3(2.45, 1.65, 1.40), "yaw": yaw_deg, "sample_mode": "corners_and_center", "allow_water": false})


func _add_rail(rid: String, p0: Vector3, p1: Vector3, col: Color) -> void:
	var span := p1 - p0
	var slen := Vector2(span.x, span.z).length()
	if slen < 0.1:
		return
	var yaw := rad_to_deg(atan2(-span.z, span.x))
	var mid := (p0 + p1) * 0.5
	var bar_len := maxf(0.10, slen - 0.18)
	H._add_box_local(_st_wood, Vector3(bar_len, 0.12, 0.12), mid + Vector3(0.0, 0.96, 0.0), yaw, col)
	H._add_box_local(_st_wood, Vector3(bar_len, 0.10, 0.10), mid + Vector3(0.0, 0.55, 0.0), yaw, col)
	var posts := maxi(2, int(round(slen / 2.4)))
	for pi in range(posts + 1):
		var pp := p0.lerp(p1, float(pi) / float(posts))
		var pkey := "%d_%d_%d" % [roundi(pp.x * 10.0), roundi(p0.y * 10.0), roundi(pp.z * 10.0)]
		if not _placed_mid_posts.has(pkey):
			_placed_mid_posts[pkey] = true
			H._add_box_local(_st_wood, Vector3(0.18, 1.12, 0.18), pp + Vector3(0.0, 0.52, 0.0), yaw, Color("#563820"))
	guardrail_box_specs.append({"id": rid, "pos": mid + Vector3(0.0, 1.15, 0.0), "size": Vector3(slen + 0.25, 2.4, 0.28), "yaw": yaw})


func _add_cliff_box(center: Vector3, size: Vector3, yaw_deg: float, col: Color) -> void:
	H._add_box_local(_st_cliff, size, center, yaw_deg, col)
	_sup.add_box("Cliff_%d_%d" % [roundi(center.x), roundi(center.z)], center, size, yaw_deg)
	solid_box_specs.append({"id": "CliffBox_%d_%d_%d" % [roundi(center.x), roundi(center.y), roundi(center.z)], "tier": "+12m", "shape": "box", "pos": center, "size": size, "yaw": yaw_deg, "register_entity": false})
