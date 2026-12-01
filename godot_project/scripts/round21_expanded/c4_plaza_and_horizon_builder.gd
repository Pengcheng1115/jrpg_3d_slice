extends Node3D
class_name C4PlazaAndHorizonBuilder

## Round 21 Stage C4-A: +24m Main Plaza, +34m Chapel Bastion, +40m/+46m Summit Tower,
## Giant Windmill, Octagonal Fountain, Mountain Massif, West Wheat Hills & 360 Horizon Panorama.

const H := preload("res://scripts/round21_expanded/c4_layout_helpers.gd")
const VoxelTownBuilderScript := preload("res://scripts/voxel_r11/voxel_town_builder.gd")

const SHADER_HORIZON_R21 := "res://shaders/round21_expanded/horizon_backdrop_r21.gdshader"
const TEX_HORIZON_PANORAMA := "res://assets/round20_stage3/backdrop/s3_horizon_panorama.png"
const TEX_HORIZON_FALLBACK := "res://assets/round20_stage25/backdrop/s25_horizon_panorama.png"

const GLB_OAK_TREE := "res://assets/voxel_r11/props/oak_tree_vox.glb"
const GLB_PINE_TREE := "res://assets/voxel_r11/props/pine_tree_vox.glb"
const GLB_WHEAT_FIELD := "res://assets/voxel_r11/props/wheat_field_vox.glb"
const GLB_GRASS_PATCH := "res://assets/voxel_r11/props/grass_patch_vox.glb"
const GLB_BARREL_FLOWERS := "res://assets/voxel_r11/props/barrel_flowers_vox.glb"
const GLB_BENCH := "res://assets/voxel_r11/props/bench_vox.glb"
const GLB_TAVERN_TABLE := "res://assets/voxel_r11/props/tavern_table_set_vox.glb"

var asset_load_status: Dictionary = {}
var prop_collider_specs: Array[Dictionary] = []
var walkable_box_specs: Array[Dictionary] = []
var guardrail_box_specs: Array[Dictionary] = []
var solid_box_specs: Array[Dictionary] = []
var stair_bounds_for_blades: Array[Dictionary] = []
var building_records: Array[Dictionary] = []
var audit_items: Array[Dictionary] = []
var windmill_blades_pivot: Node3D = null
var backdrop_curtain: MeshInstance3D = null

var _world_root: Node3D = null
var _backdrop_root: Node3D = null
var _terrain_root: Node3D = null
var _plaza_root: Node3D = null
var _houses_root: Node3D = null
var _landmarks_root: Node3D = null
var _market_root: Node3D = null
var _lamps_root: Node3D = null

var _proc_mat: Material = null
var _cliff_mat: Material = null
var _masonry_mat: Material = null
var _cobble_mat: Material = null
var _stucco_wood_mat: StandardMaterial3D = null
var _fountain_water_mat: StandardMaterial3D = null
var _flame_outer_mat: StandardMaterial3D = null
var _flame_core_mat: StandardMaterial3D = null
var _brass_bell_mat: StandardMaterial3D = null

var _st_terrain: SurfaceTool = null
var _st_foliage: SurfaceTool = null
var _st_plaza_static: SurfaceTool = null
var _st_masonry: SurfaceTool = null
var _st_wood: SurfaceTool = null
var _st_market: SurfaceTool = null

var _spec: Dictionary = {}
var _sup: H.SupportRegistry = null
var _placed_bal_posts: Dictionary = {}
var _placed_timber_posts: Dictionary = {}


func build_terrain_and_decks(spec: Dictionary, sup: H.SupportRegistry) -> void:
	H.current_box_source = "plaza_terrain"
	_placed_bal_posts.clear()
	_placed_timber_posts.clear()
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
	stair_bounds_for_blades.clear()
	building_records.clear()
	audit_items.clear()
	windmill_blades_pivot = null
	backdrop_curtain = null

	_init_materials()

	_world_root = H.make_child("R21PlazaAndHorizonWorld", self)
	_backdrop_root = H.make_child("HorizonBackdrop360", _world_root)
	_terrain_root = H.make_child("MountainAndWheatFoothills", _world_root)
	_plaza_root = H.make_child("PlazaDecksAndBalustrades", _world_root)
	_houses_root = H.make_child("UpperTierBuildings", _world_root)
	_landmarks_root = H.make_child("WindmillAndFountain", _world_root)
	_market_root = H.make_child("PlazaMarketAndTrees", _world_root)
	_lamps_root = H.make_child("PlazaStreetLamps", _world_root)

	_st_terrain = H.begin_st()
	_st_foliage = H.begin_st()
	_st_plaza_static = H.begin_st()
	_st_masonry = H.begin_st()
	_st_wood = H.begin_st()
	_st_market = H.begin_st()

	_build_360_panorama_horizon()
	_build_mountain_massif_and_wheat_hills()
	_build_24m_plaza_decks_and_balustrades()
	_build_34m_and_46m_plateaus_and_tower_base()
	_build_giant_windmill()
	_build_octagonal_fountain()


func populate_buildings_and_props() -> void:
	H.current_box_source = "plaza_props"
	_place_tier_buildings("+24m")
	_place_tier_buildings("+34m")
	_build_plaza_shops_and_market()
	_build_plaza_trees_lamps_and_pennants()

	H.commit_st(_st_terrain, "R21UpperMountainAndWheatMesh", _terrain_root, _cliff_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(_st_foliage, "R21UpperGrassAndWheatMesh", _terrain_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(_st_plaza_static, "R21PlazaBalustradeAndStoneMesh", _plaza_root, _masonry_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(_st_masonry, "R21UpperFoundationsMesh", _plaza_root, _masonry_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(_st_wood, "R21UpperTimberFoundationsMesh", _plaza_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(_st_market, "R21MarketTentsAndPropsMesh", _market_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)


func update_animations(dt: float) -> void:
	if windmill_blades_pivot != null and is_instance_valid(windmill_blades_pivot):
		windmill_blades_pivot.rotate_z(deg_to_rad(-8.0) * dt)


func reset_windmill_for_capture(total_anim_frames: int, dt: float, target_z_deg: float = 44.0) -> void:
	if windmill_blades_pivot != null and is_instance_valid(windmill_blades_pivot):
		windmill_blades_pivot.rotation_degrees.z = target_z_deg + float(total_anim_frames) * dt * 8.0


func set_world_visible(vis: bool) -> void:
	if _world_root != null:
		_world_root.visible = vis


func _init_materials() -> void:
	_proc_mat = VoxelTownBuilderScript.get_shared_procedural_vc_material()
	_cliff_mat = H.create_cliff_sandstone_material()
	_masonry_mat = H.create_masonry_material()

	var ft: Dictionary = (_spec.get("landmarks", {}) as Dictionary).get("fountain", {}) as Dictionary
	var fx := float(ft.get("x", 0.0))
	var fz := float(ft.get("z", -4.0))
	var bal_pts: Array[Vector2] = [
		Vector2(-22.5, 12.5),
		Vector2(-22.0, 4.0),
		Vector2(-21.5, -4.0),
		Vector2(-21.0, -30.5),
	]
	_cobble_mat = H.create_cobble_material(Vector2(fx, fz), -22.2, bal_pts)

	_stucco_wood_mat = StandardMaterial3D.new()
	_stucco_wood_mat.vertex_color_use_as_albedo = true
	_stucco_wood_mat.vertex_color_is_srgb = false
	_stucco_wood_mat.roughness = 0.88
	_stucco_wood_mat.metallic = 0.0
	_stucco_wood_mat.metallic_specular = 0.12

	_fountain_water_mat = StandardMaterial3D.new()
	_fountain_water_mat.albedo_color = Color("#2CB0BE", 0.88)
	_fountain_water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fountain_water_mat.roughness = 0.16
	_fountain_water_mat.metallic_specular = 0.42
	_fountain_water_mat.emission_enabled = true
	_fountain_water_mat.emission = Color("#1A8A96")
	_fountain_water_mat.emission_energy_multiplier = 0.14

	_flame_outer_mat = StandardMaterial3D.new()
	_flame_outer_mat.albedo_color = Color("#FFB23C")
	_flame_outer_mat.emission_enabled = true
	_flame_outer_mat.emission = Color("#FFA42C")
	_flame_outer_mat.emission_energy_multiplier = 3.20
	_flame_outer_mat.roughness = 0.30

	_flame_core_mat = StandardMaterial3D.new()
	_flame_core_mat.albedo_color = Color("#FFF2A8")
	_flame_core_mat.emission_enabled = true
	_flame_core_mat.emission = Color("#FFF0A0")
	_flame_core_mat.emission_energy_multiplier = 4.60
	_flame_core_mat.roughness = 0.20

	_brass_bell_mat = StandardMaterial3D.new()
	_brass_bell_mat.albedo_color = Color("#DCA83E")
	_brass_bell_mat.roughness = 0.42
	_brass_bell_mat.metallic = 0.55


func _build_360_panorama_horizon() -> void:
	var used_path := TEX_HORIZON_PANORAMA
	var pano_tex := H.load_texture_safe(used_path)
	if pano_tex == null:
		used_path = TEX_HORIZON_FALLBACK
		pano_tex = H.load_texture_safe(used_path)
	asset_load_status["horizon_panorama"] = {"path": used_path, "loaded": pano_tex != null}
	if pano_tex == null:
		return

	var sh := load(SHADER_HORIZON_R21) as Shader
	if sh == null:
		return
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("panorama_tex", pano_tex)
	mat.set_shader_parameter("mist_blend", 0.06)
	mat.set_shader_parameter("exposure_boost", 0.98)
	mat.set_shader_parameter("canyon_depth_color", Color("#1E3A52"))

	var st := H.begin_st()
	var center := Vector3(-10.0, 0.0, -8.0)
	var p_rad := 265.0
	var y_bot := -64.0
	var y_top := 195.0
	var segs := 64
	for i in range(segs):
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var a0 := t0 * TAU - PI * 0.75
		var a1 := t1 * TAU - PI * 0.75
		var p00 := center + Vector3(cos(a0) * p_rad, y_bot, sin(a0) * p_rad)
		var p10 := center + Vector3(cos(a1) * p_rad, y_bot, sin(a1) * p_rad)
		var p11 := center + Vector3(cos(a1) * p_rad, y_top, sin(a1) * p_rad)
		var p01 := center + Vector3(cos(a0) * p_rad, y_top, sin(a0) * p_rad)
		var n := Vector3(-cos((a0 + a1) * 0.5), 0.0, -sin((a0 + a1) * 0.5))

		st.set_normal(n)
		st.set_uv(Vector2(t0, 1.0))
		st.add_vertex(p00)
		st.set_uv(Vector2(t1, 1.0))
		st.add_vertex(p10)
		st.set_uv(Vector2(t1, 0.0))
		st.add_vertex(p11)

		st.set_uv(Vector2(t0, 1.0))
		st.add_vertex(p00)
		st.set_uv(Vector2(t1, 0.0))
		st.add_vertex(p11)
		st.set_uv(Vector2(t0, 0.0))
		st.add_vertex(p01)

	backdrop_curtain = H.commit_st(st, "R21HorizonPanorama360", _backdrop_root, mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)


func _build_mountain_massif_and_wheat_hills() -> void:
	var col_lit := Color("#D89C56")
	var col_mid := Color("#BC7E3E")
	var col_deep := Color("#985F2D")
	var col_grass := Color("#528036")
	var col_wheat_a := Color("#D8B452")
	var col_wheat_b := Color("#C29E42")

	# 1. Main City Mountain Massif strictly backing +24m Main Plaza (X in [-21.5, +19.0], Z in [-30.5, +10.2])
	#    Recessed north of Z=+10.2 so +12m sculpted cliff crags pop out 2..4m without flat boxes!
	_add_rock_block(Vector3(-1.25, 10.9, -10.15), Vector3(40.5, 25.8, 40.7), 0.0, col_mid)
	#    MainPlazaEastDistrict core (X in [19.0, +31.0], Z in [-30.5, +6.8]), keeping Z >= 7.5 clear for waterfall & +12m EastWing
	_add_rock_block(Vector3(25.0, 10.85, -11.83), Vector3(12.0, 25.7, 37.26), 0.0, col_mid)

	# 2. Windmill & North Summit Massif: keep rear behind Windmill (X < 4.5) low (Y_top=26.5) for crisp sky silhouette, while East ridge (X>=4.5) supports +34m/+46m
	_add_rock_block(Vector3(0.0, 12.2, -39.5), Vector3(30.0, 28.6, 18.0), 0.0, col_lit)
	_add_rock_block(Vector3(28.0, 15.8, -43.5), Vector3(28.0, 35.6, 21.0), 0.0, col_mid)
	_add_rock_block(Vector3(-2.8, 11.22, -53.5), Vector3(14.6, 30.44, 17.0), 0.0, col_deep)
	_add_rock_block(Vector3(11.0, 15.80, -53.5), Vector3(13.0, 36.0, 17.0), 0.0, col_mid)
	# Grassy mound supporting Giant Windmill at (0, 26.8, -36.0)
	_add_rock_block(Vector3(0.0, 24.8, -36.2), Vector3(17.5, 3.6, 14.5), 0.0, col_mid)
	H._add_box(_st_foliage, Vector3(17.8, 0.45, 14.8), Vector3(0.0, 26.75, -36.2), 0.0, col_grass)
	_sup.add_box("WindmillMoundTop", Vector3(0.0, 25.0, -36.2), Vector3(17.8, 3.8, 14.8), 0.0)

	# 2b. Solid terraced sandstone cliff cores supporting NW (+12m->+24m) and NE (+24m->+34m) mountain stairs cleanly from harbor bed
	_add_rock_block(Vector3(-26.8, 4.6, -27.5), Vector3(11.5, 14.8, 16.0), 0.0, col_deep)
	_add_rock_block(Vector3(30.54, 9.9, -31.0), Vector3(22.92, 25.4, 5.2), 0.0, col_mid)

	# 3. Sculpted Stepped East & North Ridge Terraces (clear >= 4m behind East Wing buildings X<=46.3, staggered organically)
	var east_terraces: Array[Array] = [
		[41.0, 19.5, -21.0, 15.0, 23.0, 12.0, 6.0],
		[55.5, 22.0, -13.0, 11.0, 26.0, 16.0, -7.0],
		[58.5, 24.5, -1.0,  11.0, 28.5, 19.0, 5.0],
		[58.0, 20.5, 17.0,  11.0, 24.5, 19.0, -5.0],
		[52.5, 30.5, -39.0, 13.0, 34.5, 22.0, 8.0],
		[34.0, 32.0, -59.5, 22.0, 36.0, 12.0, -4.0],
		[-13.5, 26.5, -56.0, 14.0, 30.5, 14.0, 10.0],
		[-22.0, 20.5, -44.0, 12.0, 24.5, 18.0, -12.0],
	]
	for ti in range(east_terraces.size()):
		var td: Array = east_terraces[ti]
		var tx := float(td[0])
		var ty_top := float(td[1])
		var tz := float(td[2])
		var tw := float(td[3])
		var th := float(td[4]) + 0.06 * float(ti + 1)
		var tdp := float(td[5])
		var tyaw := float(td[6])
		var c := col_lit if ti % 2 == 0 else col_deep
		_add_rock_block(Vector3(tx, ty_top - th * 0.5, tz), Vector3(tw, th, tdp), tyaw, c)
		H._add_box_local(_st_foliage, Vector3(tw * 0.94, 0.48, tdp * 0.94), Vector3(tx, ty_top + 0.16, tz), tyaw, col_grass)
		# Place grounded pine clusters on these terraced hilltops
		for pi in range(3):
			var px := tx + (float(pi) - 1.0) * (tw * 0.28)
			var pz := tz + sin(float(pi + ti) * 1.4) * (tdp * 0.25)
			var pinst := H.place_prop_glb(GLB_PINE_TREE, "EastRidgePine_%d_%d" % [ti, pi], Vector3(px, ty_top + 0.35, pz), float(ti * 37 + pi * 53), 1.05 + float(pi) * 0.12, _terrain_root, false, 0.35)
			if pinst != null:
				H.tint_subtree_albedo(pinst, Color(0.74, 0.90, 0.72, 1.0))

	# 4. West Wheat Headland Stepped Terraces (natural staggered sandstone terraces & pines around WestBridgeheadPad (-70.36, 12.0, 18.85))
	var west_headlands: Array[Array] = [
		[-76.5, 11.4, 20.5, 16.5, 14.8, 13.5, 12.0],
		[-85.5, 13.2, 13.0, 15.0, 16.6, 16.0, -8.0],
		[-72.0, 9.6, 29.0, 13.0, 13.0, 11.0, 18.0],
	]
	for hi in range(west_headlands.size()):
		var hd: Array = west_headlands[hi]
		var hx := float(hd[0])
		var hy := float(hd[1])
		var hz := float(hd[2])
		var hw := float(hd[3])
		var hh := float(hd[4]) + 0.50 + 0.08 * float(hi)
		var hdp := float(hd[5])
		var hyaw := float(hd[6])
		_add_rock_block(Vector3(hx, hy - hh * 0.5, hz), Vector3(hw, hh, hdp), hyaw, col_mid if hi % 2 == 0 else col_deep)
		H._add_box_local(_st_foliage, Vector3(hw * 0.92, 0.44, hdp * 0.92), Vector3(hx, hy + 0.14, hz), hyaw, col_grass)
		for pi in range(2):
			var px := hx + (float(pi) - 0.5) * (hw * 0.48)
			var pz := hz + (0.25 if pi == 0 else -0.25) * hdp
			H.place_prop_glb(GLB_PINE_TREE, "WestHeadPine_%d_%d" % [hi, pi], Vector3(px, hy + 0.30, pz), float(hi * 41 + pi * 29), 1.15, _terrain_root, true, 0.30)
		if hi == 0:
			H.place_prop_glb(GLB_WHEAT_FIELD, "WestHeadWheat_%d" % hi, Vector3(hx - 2.5, hy + 0.38, hz + 2.2), hyaw, 1.45, _terrain_root, false, 0.12)
	for wi in range(8):
		var wy := 12.0 + float(wi) * 1.15
		var wx := -74.0 - float(wi) * 2.6
		var wz := -12.0 - float(wi) * 3.8
		var ww := 32.0 + float(wi) * 2.0
		var wd := 5.6
		var bot_off := 2.1 + 0.08 * float(wi)
		_add_rock_block(Vector3(wx, (wy - bot_off) * 0.5, wz), Vector3(ww, wy + bot_off, wd), 10.0, col_lit if wi % 2 == 0 else col_deep)
		H._add_box_local(_st_foliage, Vector3(ww - 0.08, 0.34, wd - 0.08), Vector3(wx, wy + 0.14, wz), 10.0, col_grass)
		H._add_box_local(_st_foliage, Vector3(ww - 1.5, 0.28, wd - 0.9), Vector3(wx, wy + 0.32, wz), 10.0, col_wheat_a if wi % 2 == 0 else col_wheat_b)
		if wi <= 5:
			for k in range(6):
				var wpx := wx - 11.0 + float(k) * 4.4
				var wp_inst := H.place_prop_glb(GLB_WHEAT_FIELD, "R21WestWheat_%d_%d" % [wi, k], Vector3(wpx, wy + 0.42, wz), 10.0, 1.65, _terrain_root, false, 0.10)
				if wp_inst != null:
					H.tint_subtree_albedo(wp_inst, Color(0.92, 0.94, 0.72, 1.0))
		if wi >= 5:
			for pk in range(4):
				var ppx := wx - 12.0 + float(pk) * 7.2
				H.place_prop_glb(GLB_PINE_TREE, "R21WheatPine_%d_%d" % [wi, pk], Vector3(ppx, wy + 0.25, wz - 0.6), float(pk * 41 + wi * 19), 1.22, _terrain_root, false, 0.35)


func _build_24m_plaza_decks_and_balustrades() -> void:
	var t24: Dictionary = (_spec.get("tiers", {}) as Dictionary).get("+24m", {}) as Dictionary
	var decks := t24.get("walkable_decks", []) as Array

	for d_v in decks:
		var dk := d_v as Dictionary
		var did := str(dk["id"])
		var dy := float(dk.get("y", 24.0))
		var mat_k := str(dk.get("material", "cobble"))
		if did == "ElevHall24m":
			continue # Movable elevator car occupies [32..36, 10..14]

		if str(dk["kind"]) == "poly":
			var pts := H.deck_to_poly(dk)
			_build_cobble_poly_deck(did, pts, dy, 1.2)
		else:
			var x0 := float(dk["x0"])
			var x1 := float(dk["x1"])
			var z0 := float(dk["z0"])
			var z1 := float(dk["z1"])
			var cx := (x0 + x1) * 0.5
			var cz := (z0 + z1) * 0.5
			var w := x1 - x0
			var d := z1 - z0
			if mat_k == "cobble":
				if did == "MainPlazaEastDistrict":
					# Keep X in [19.5, 28.2], Z < -29.20 clear so Stair_24m_29m ascends unobstructed
					_build_cobble_rect_deck("MainPlazaEastDistrict_S", 25.0, -10.85, 12.0, 36.7, dy, 1.2)
					_build_cobble_rect_deck("MainPlazaEastDistrict_NE", 29.6, -29.85, 2.8, 1.3, dy, 1.2)
					_build_cobble_rect_deck("MainPlazaEastDistrict_NW", 19.25, -29.85, 0.5, 1.3, dy, 1.2)
				else:
					_build_cobble_rect_deck(did, cx, cz, w, d, dy, 1.2)
			elif mat_k == "timber":
				H._add_box(_st_wood, Vector3(w - 0.08, 0.36, d - 0.08), Vector3(cx, dy - 0.18, cz), 0.0, Color("#96683F"))
				H.add_timber_diagonal_strut(_st_wood, Vector3(x0 + 0.3, dy - 3.6, cz), Vector3(x1 - 0.3, dy - 0.25, cz), 0.28, Color("#5E3C22"))
				_sup.add_box(did, Vector3(cx, dy - 0.18, cz), Vector3(w, 0.36, d), 0.0)
				walkable_box_specs.append({"id": did, "pos": Vector3(cx, dy - 0.18, cz), "size": Vector3(w, 0.36, d), "yaw": 0.0})
			else:
				var vis_w := (w - 0.54) if did == "PlazaNE_ChapelApproach" else w
				var vis_cx := (cx - 0.27) if did == "PlazaNE_ChapelApproach" else cx
				var vis_d := 2.08 if did == "PlazaNE_ChapelApproach" else d
				var vis_cz := -31.56 if did == "PlazaNE_ChapelApproach" else cz
				H._add_box(_st_plaza_static, Vector3(vis_w, 1.8, vis_d), Vector3(vis_cx, dy - 0.90, vis_cz), 0.0, Color("#B4A690"))
				_sup.add_box(did, Vector3(cx, dy - 0.90, cz), Vector3(w, 1.8, d), 0.0)
				walkable_box_specs.append({"id": did, "pos": Vector3(cx, dy - 0.90, cz), "size": Vector3(w, 1.8, d), "yaw": 0.0})
				if did == "PlazaNWGatewayBalcony":
					# Solid stone bastion under NW balcony stopping strictly below 1.8m deck (Z inset from -20.0 Forecourt edge & rail)
					H._add_box(_st_plaza_static, Vector3(w, 10.66, d - 0.16), Vector3(cx, dy - 1.82 - 5.33, cz + 0.08), 0.0, Color("#988A76"))
				elif did == "PlazaSouthGatewayApron":
					H._add_box(_st_plaza_static, Vector3(w, 11.66, d), Vector3(cx, dy - 1.82 - 5.83, cz), 0.0, Color("#988A76"))
				elif did == "MainPlazaSE_SkybridgeApron":
					# Align East gorge pier strictly East of Waterfall plunge basin (X=25.6..27.5) below 1.8m deck down to -2.9m riverbed
					H._add_box(_st_plaza_static, Vector3(1.9, 25.08, d), Vector3(26.55, 9.64, cz), 0.0, Color("#948672"))
					H._add_box(_st_terrain, Vector3(2.1, 14.90, d + 0.20), Vector3(26.55, 4.48, cz), 0.0, Color("#BC7E3E"))

	# +24m Openwork Stone Balustrades & Perimeter Parapets (exact openings preserved!)
	# West rim segments (gap at Z in [-20.0, -15.0] for PlazaNWGatewayBalcony!)
	var west_bal_segs: Array[Array] = [
		[Vector2(-22.5, 12.5), Vector2(-22.0, 4.0)],
		[Vector2(-22.0, 4.0), Vector2(-21.5, -4.0)],
		[Vector2(-21.5, -4.0), Vector2(-21.5, -15.0)],
		[Vector2(-21.5, -20.0), Vector2(-21.0, -30.5)],
	]
	for bi in range(west_bal_segs.size()):
		var seg := west_bal_segs[bi] as Array
		_build_openwork_balustrade("PlazaWestBal_%d" % bi, seg[0] as Vector2, seg[1] as Vector2, 24.0)

	# South plaza parapet along Z=12.5 (X=-22.5..19.0, leaving X=-21.5..-17.5 open if SouthGatewayApron covers it; close South rim of PlazaSouthGatewayApron!)
	_build_openwork_balustrade("PlazaSouthBal_Main", Vector2(-17.5, 12.5), Vector2(19.0, 12.5), 24.0)
	_build_openwork_balustrade("PlazaSouthBal_WCorner", Vector2(-22.5, 12.5), Vector2(-21.5, 12.5), 24.0)
	_build_openwork_balustrade("PlazaSouthApron_S", Vector2(-21.5, 15.5), Vector2(-17.5, 15.5), 24.0)
	_build_openwork_balustrade("PlazaSouthApron_W", Vector2(-21.5, 12.5), Vector2(-21.5, 15.5), 24.0)
	_build_openwork_balustrade("PlazaNWApron_W", Vector2(-26.2, -20.0), Vector2(-26.2, -15.0), 24.0)
	_build_openwork_balustrade("PlazaNWApron_S", Vector2(-26.2, -15.0), Vector2(-21.5, -15.0), 24.0)
	_build_openwork_balustrade("PlazaNWApron_NClose", Vector2(-23.0, -20.0), Vector2(-21.5, -20.0), 24.0)

	# North & East Plaza Rims (leaving PlazaNE_ChapelApproach X=15..19.5 at Z=-30.5 open, and routing around Stair_24m_29m south cheek!)
	_build_openwork_balustrade("PlazaNorth_RimW", Vector2(-21.0, -30.5), Vector2(15.0, -30.5), 24.0)
	_build_openwork_balustrade("PlazaNorth_RimE_StairS", Vector2(19.5, -29.20), Vector2(28.2, -29.20), 24.0)
	_build_openwork_balustrade("PlazaNorth_RimE_Step", Vector2(28.2, -30.5), Vector2(28.2, -29.20), 24.0)
	_build_openwork_balustrade("PlazaNorth_RimE", Vector2(28.2, -30.5), Vector2(31.0, -30.5), 24.0)
	_build_openwork_balustrade("PlazaNE_Approach_W", Vector2(15.0, -32.6), Vector2(15.0, -30.5), 24.0)
	_build_openwork_balustrade("PlazaNE_Approach_N", Vector2(15.0, -32.6), Vector2(19.5, -32.6), 24.0)
	_build_openwork_balustrade("PlazaEast_Rim", Vector2(31.0, -30.5), Vector2(31.0, 7.5), 24.0)
	_build_openwork_balustrade("PlazaSE_EastCut", Vector2(24.8, 7.5), Vector2(31.0, 7.5), 24.0)
	# Waterfall overlook parapet along MainPlazaSE_Setback (Z=9.5, X=19..24.8) & SkybridgeApron (Z=14.2, X=24.8..27.5)
	_build_openwork_balustrade("PlazaSE_Setback_W", Vector2(19.0, 9.5), Vector2(19.0, 12.5), 24.0)
	_build_openwork_balustrade("PlazaSE_Setback_S", Vector2(19.0, 9.5), Vector2(24.8, 9.5), 24.0)
	_build_openwork_balustrade("PlazaSE_Apron_W", Vector2(24.8, 9.5), Vector2(24.8, 14.2), 24.0)
	_build_openwork_balustrade("PlazaSE_Apron_S", Vector2(24.8, 14.2), Vector2(27.5, 14.2), 24.0)
	_build_openwork_balustrade("PlazaSE_Apron_N", Vector2(27.5, 7.78), Vector2(27.5, 9.8), 24.0)
	# Timber rails on Skybridge24mElev (X=27.5..31.48 clear of ElevCornerPost at X=31.53, Z=9.85 & 14.15)
	for rz_v in [9.85, 14.15]:
		var rz := float(rz_v)
		H._add_box(_st_wood, Vector3(3.92, 0.14, 0.14), Vector3(29.52, 24.95, rz), 0.0, Color("#6E4626"))
		H._add_box(_st_wood, Vector3(3.92, 0.10, 0.10), Vector3(29.52, 24.52, rz), 0.0, Color("#6E4626"))
		guardrail_box_specs.append({"id": "Skybridge24mRail_%.1f" % rz, "pos": Vector3(29.75, 25.1, rz), "size": Vector3(4.5, 2.4, 0.24), "yaw": 0.0})


func _build_34m_and_46m_plateaus_and_tower_base() -> void:
	# +29m Intermediate Stair Terrace connecting Stair_24m_29m ([28,29,-31]) to Stair_29m_34m ([32,29,-31]), grounded by North pier
	_build_cobble_rect_deck("Terrace29m_Mid", 30.0, -31.0, 4.0, 4.0, 29.0, 1.8)
	H._add_box(_st_plaza_static, Vector3(3.84, 6.2, 2.05), Vector3(30.0, 24.2, -31.9), 0.0, Color("#988A76"))
	_sup.add_box("Terrace29m_Pier", Vector3(30.0, 24.2, -31.9), Vector3(3.84, 6.2, 2.05), 0.0)
	_build_openwork_balustrade("Terrace29m_N", Vector2(28.15, -32.82), Vector2(31.85, -32.82), 29.0)
	_build_openwork_balustrade("Terrace29m_S", Vector2(28.15, -29.18), Vector2(31.85, -29.18), 29.0)

	# +34m Chapel Plateau (X in [14..42], Z in [-54..-33]) + SE Arrival Apron (X in [40.45..42.4], Z in [-33..-29.4], strictly clear of Stair_29m_34m!)
	_build_cobble_rect_deck("ChapelBastionPlateau34m", 28.0, -43.5, 28.0, 21.0, 34.0, 2.4)
	_build_cobble_rect_deck("ChapelSE_ArrivalApron34m", 41.425, -31.2, 1.95, 3.6, 34.0, 11.2)

	# Perimeter balustrades on +34m (open at X=40.45..42.4 where Stair_29m_34m arrives at X=40.5, Z=-31.0!)
	_build_openwork_balustrade("Chapel34_S_W", Vector2(14.0, -33.0), Vector2(40.45, -33.0), 34.0)
	_build_openwork_balustrade("Chapel34_Apron_S", Vector2(40.45, -29.4), Vector2(42.4, -29.4), 34.0)
	_build_openwork_balustrade("Chapel34_Apron_E", Vector2(42.4, -32.45), Vector2(42.4, -29.4), 34.0)
	_build_openwork_balustrade("Chapel34_E", Vector2(42.0, -54.0), Vector2(42.0, -33.0), 34.0)
	_build_openwork_balustrade("Chapel34_N", Vector2(14.0, -54.0), Vector2(42.0, -54.0), 34.0)
	# West edge X=14.0 leaves Z in [-46.5, -43.5] open for Stair_34m_40m (width 3.0 centered Z=-45.0)!
	_build_openwork_balustrade("Chapel34_W_S", Vector2(14.0, -43.5), Vector2(14.0, -33.0), 34.0)
	_build_openwork_balustrade("Chapel34_W_N", Vector2(14.0, -54.0), Vector2(14.0, -46.5), 34.0)

	# +40m Tower Gallery (X in [-7.5, 4.0], Z in [-50.5, -42.5]) & NW Apron (X in [-7.5, -4.8], Z in [-53.8, -50.5])
	# Slender timber-and-stone skywalk frame anchored cleanly to 26.5m ridge so blue sky fills behind Windmill blades
	H._add_box(_st_wood, Vector3(11.5, 0.44, 8.0), Vector3(-1.75, 39.78, -46.5), 0.0, Color("#8C5D38"))
	H._add_box(_st_wood, Vector3(2.7, 0.44, 3.3), Vector3(-6.15, 39.78, -52.15), 0.0, Color("#8C5D38"))
	for px_t in [-6.85, 3.35]:
		for pz_t in [-49.85, -43.15]:
			H._add_box(_st_plaza_static, Vector3(0.85, 2.2, 0.85), Vector3(px_t, 27.1, pz_t), 0.0, Color("#988A76"))
			H._add_box(_st_wood, Vector3(0.40, 12.6, 0.40), Vector3(px_t, 33.4, pz_t), 0.0, Color("#5E3C22"))
	# Light timber cross-braces between slender corner posts
	H._add_box(_st_wood, Vector3(10.4, 0.30, 0.30), Vector3(-1.75, 34.0, -43.15), 0.0, Color("#614023"))
	H._add_box(_st_wood, Vector3(10.4, 0.30, 0.30), Vector3(-1.75, 34.0, -49.85), 0.0, Color("#614023"))
	H.add_timber_diagonal_strut(_st_wood, Vector3(-6.8, 28.5, -43.15), Vector3(-1.8, 39.42, -43.15), 0.24, Color("#5A3B22"))
	H.add_timber_diagonal_strut(_st_wood, Vector3(3.3, 28.5, -43.15), Vector3(-1.8, 39.36, -43.15), 0.20, Color("#5A3B22"))
	H._add_box(_st_wood, Vector3(0.40, 12.6, 0.40), Vector3(-6.9, 33.4, -53.2), 0.0, Color("#5E3C22"))
	_sup.add_box("TowerGallery40m", Vector3(-1.75, 39.8, -46.5), Vector3(11.5, 0.4, 8.0), 0.0)
	_sup.add_box("Tower40mNWApron", Vector3(-6.15, 39.8, -52.15), Vector3(2.7, 0.4, 3.3), 0.0)
	walkable_box_specs.append({"id": "TowerGallery40m", "pos": Vector3(-1.75, 39.8, -46.5), "size": Vector3(11.5, 0.4, 8.0), "yaw": 0.0})
	walkable_box_specs.append({"id": "Tower40mNWApron", "pos": Vector3(-6.15, 39.8, -52.15), "size": Vector3(2.7, 0.4, 3.3), "yaw": 0.0})
	stair_bounds_for_blades.append({"id": "TowerGallery40m", "tier": "+46m", "p0": Vector3(-7.5, 40.0, -46.5), "p1": Vector3(4.0, 40.0, -46.5), "width": 8.0})

	# +40m Guardrails (East X=4.0 opens at Z=-46.5..-43.5 for Stair_34m_40m; Apron East X=-4.8 opens at Z=-53.7..-50.7 for Stair_40m_46m)
	_build_openwork_balustrade("T40_S", Vector2(-7.5, -42.5), Vector2(4.0, -42.5), 40.0)
	_build_openwork_balustrade("T40_W", Vector2(-7.5, -53.8), Vector2(-7.5, -42.5), 40.0)
	_build_openwork_balustrade("T40_N_E", Vector2(-4.4, -50.5), Vector2(4.0, -50.5), 40.0)
	_build_openwork_balustrade("T40_E_N", Vector2(4.0, -50.5), Vector2(4.0, -46.5), 40.0)
	_build_openwork_balustrade("T40_E_S", Vector2(4.0, -43.5), Vector2(4.0, -42.5), 40.0)
	_build_openwork_balustrade("T40_Apron_N", Vector2(-7.5, -53.8), Vector2(-4.8, -53.8), 40.0)

	# +46m Summit Observation Deck (X in [5.0, 17.5], Z in [-59.0, -47.5]) — Open timber lookout scaffolding on stepped low stone plinths!
	var deck46_c := Vector3(11.25, 45.72, -53.25)
	var deck46_sz := Vector3(12.5, 0.56, 11.5)
	H._add_box(_st_wood, deck46_sz, deck46_c, 0.0, Color("#8C5D38"))
	H._add_box(_st_wood, Vector3(12.6, 0.24, 11.6), Vector3(11.25, 45.36, -53.25), 0.0, Color("#56381F"))
	# Stepped low stone corner/mid plinth bases on +34m ridge + heavy timber vertical posts + X-bracing (open air sky view!)
	var x_offs46: Array[float] = [-5.6, 0.0, 5.6]
	var z_offs46: Array[float] = [-5.1, 5.1]
	for cx_o in x_offs46:
		for cz_o in z_offs46:
			var px46: float = 11.25 + cx_o
			var pz46: float = -53.25 + cz_o
			H._add_box(_st_plaza_static, Vector3(1.15, 2.8, 1.15), Vector3(px46, 34.4, pz46), 0.0, Color("#988A76"))
			H._add_box(_st_wood, Vector3(0.46, 10.6, 0.46), Vector3(px46, 40.4, pz46), 0.0, Color("#5E3C22"))
	for ring_y46 in [38.8, 42.2]:
		H._add_box(_st_wood, Vector3(11.8, 0.30, 0.30), Vector3(11.25, ring_y46, -58.35), 0.0, Color("#6D4829"))
		H._add_box(_st_wood, Vector3(11.8, 0.30, 0.30), Vector3(11.25, ring_y46, -48.15), 0.0, Color("#6D4829"))
		H._add_box(_st_wood, Vector3(0.30, 0.30, 9.60), Vector3(5.65, ring_y46, -53.25), 0.0, Color("#6D4829"))
		H._add_box(_st_wood, Vector3(0.30, 0.30, 9.60), Vector3(16.85, ring_y46, -53.25), 0.0, Color("#6D4829"))
	H.add_timber_diagonal_strut(_st_wood, Vector3(5.65, 35.8, -48.15), Vector3(11.25, 45.22, -48.15), 0.24, Color("#56381F"))
	H.add_timber_diagonal_strut(_st_wood, Vector3(16.85, 35.8, -48.15), Vector3(11.25, 45.16, -48.15), 0.20, Color("#56381F"))
	H.add_timber_diagonal_strut(_st_wood, Vector3(5.65, 35.8, -58.35), Vector3(11.25, 45.22, -58.35), 0.24, Color("#56381F"))
	H.add_timber_diagonal_strut(_st_wood, Vector3(16.85, 35.8, -58.35), Vector3(11.25, 45.16, -58.35), 0.20, Color("#56381F"))
	_sup.add_box("SummitObservationDeck46m", deck46_c, deck46_sz, 0.0)
	walkable_box_specs.append({"id": "SummitObservationDeck46m", "pos": Vector3(11.25, 45.8, -53.25), "size": Vector3(12.5, 0.40, 11.5), "yaw": 0.0})
	stair_bounds_for_blades.append({"id": "SummitObservationDeck46m", "tier": "+46m", "p0": Vector3(5.0, 46.0, -53.25), "p1": Vector3(17.5, 46.0, -53.25), "width": 11.5})

	# +46m Guardrails (West X=5.0 opens ONLY at Z=-53.7..-50.7 for Stair_40m_46m!)
	var col_rail := Color("#6E4626")
	_add_timber_rail("Deck46_N", Vector3(5.0, 46.0, -59.0), Vector3(17.5, 46.0, -59.0), col_rail)
	_add_timber_rail("Deck46_E", Vector3(17.5, 46.0, -59.0), Vector3(17.5, 46.0, -47.5), col_rail)
	_add_timber_rail("Deck46_S", Vector3(5.0, 46.0, -47.5), Vector3(17.5, 46.0, -47.5), col_rail)
	_add_timber_rail("Deck46_W_N", Vector3(5.0, 46.0, -59.0), Vector3(5.0, 46.0, -53.7), col_rail)
	_add_timber_rail("Deck46_W_S", Vector3(5.0, 46.0, -50.7), Vector3(5.0, 46.0, -47.5), col_rail)


func _build_giant_windmill() -> void:
	var wm: Dictionary = (_spec.get("landmarks", {}) as Dictionary).get("giant_windmill", {}) as Dictionary
	var base := Vector3(float(wm.get("base_x", 0.0)), float(wm.get("base_y", 26.8)), float(wm.get("base_z", -36.0)))
	var hub_arr := wm.get("rotor_hub", [-0.8, 41.0, -31.8]) as Array
	var hub := Vector3(float(hub_arr[0]), float(hub_arr[1]), float(hub_arr[2]))
	var rotor_yaw := float(wm.get("rotor_yaw_deg", -15.0))

	var col_stone_base := Color("#837869")
	var col_stucco_a := Color("#EFE3CA")
	var col_rib_wood := Color("#4A2F1D")
	var col_gallery := Color("#6E482C")
	var col_roof_a := Color("#AC462A")
	var col_roof_b := Color("#8F3620")
	var col_sail := Color("#F7EED8")

	H.add_frustum_24(_st_plaza_static, Vector3(base.x, base.y - 2.8, base.z), 4.5, 4.1, 2.8, 24, col_stone_base)
	H.add_frustum_24(_st_plaza_static, base, 3.8, 3.55, 2.6, 24, col_stone_base)
	solid_box_specs.append({"id": "WindmillStoneMound", "tier": "+24m", "shape": "cylinder", "radius": 4.2, "height": 2.9, "pos": Vector3(base.x, base.y - 1.45, base.z), "yaw": 0.0, "register_entity": false})

	var st := H.begin_st()
	var drum_bot := base.y + 2.6
	var drum_h := 11.4
	H.add_frustum_24(st, Vector3(base.x, drum_bot, base.z), 3.55, 2.42, drum_h, 24, col_stucco_a)

	for rbi in range(12):
		var ang := float(rbi) / 12.0 * TAU
		var dir_xz := Vector3(cos(ang), 0.0, sin(ang))
		var mid_r := 3.02
		var rib_pos := Vector3(base.x, drum_bot + drum_h * 0.5, base.z) + dir_xz * mid_r
		var tilt_axis := Vector3(-sin(ang), 0.0, cos(ang)).normalized()
		var rib_b := Basis(tilt_axis, deg_to_rad(-5.6)) * Basis(Vector3.UP, -ang)
		H._add_box_basis(st, Vector3(0.18, drum_h + 0.15, 0.26), rib_pos, rib_b, col_rib_wood)

	var gal_y := base.y + 8.4
	H.add_frustum_24(st, Vector3(base.x, gal_y - 0.14, base.z), 3.45, 3.52, 0.30, 24, col_gallery, true)
	for gi in range(16):
		var ang0 := float(gi) / 16.0 * TAU
		var ang1 := float(gi + 1) / 16.0 * TAU
		var am := (ang0 + ang1) * 0.5
		var p0 := Vector3(base.x + cos(ang0) * 3.44, gal_y + 0.90, base.z + sin(ang0) * 3.44)
		var p1 := Vector3(base.x + cos(ang1) * 3.44, gal_y + 0.90, base.z + sin(ang1) * 3.44)
		var yaw_r := rad_to_deg(atan2(-(p1.z - p0.z), p1.x - p0.x))
		H._add_box_local(st, Vector3(maxf(0.1, (p1 - p0).length() - 0.12), 0.10, 0.12), (p0 + p1) * 0.5, yaw_r, col_rib_wood)
		H._add_box(st, Vector3(0.10, 0.90, 0.10), Vector3(p0.x, gal_y + 0.49, p0.z), 0.0, col_rib_wood)
		if gi % 2 == 0:
			var br_pos := Vector3(base.x + cos(am) * 2.90, gal_y - 0.50, base.z + sin(am) * 2.90)
			var br_b := Basis(Vector3(-sin(am), 0.0, cos(am)), deg_to_rad(30.0))
			H._add_box_basis(st, Vector3(0.16, 1.15, 0.18), br_pos, br_b, col_rib_wood)

	var st_bells := H.begin_st()
	for bi in range(10):
		var ang := float(bi) / 10.0 * TAU + 0.15
		var bx := base.x + cos(ang) * 3.22
		var bz := base.z + sin(ang) * 3.22
		H._add_box(st, Vector3(0.08, 0.28, 0.08), Vector3(bx, gal_y - 0.28, bz), 0.0, col_rib_wood)
		H.add_frustum_24(st_bells, Vector3(bx, gal_y - 0.88, bz), 0.28, 0.15, 0.52, 12, Color("#EAC04C"))
		H.add_frustum_24(st_bells, Vector3(bx, gal_y - 0.94, bz), 0.32, 0.28, 0.10, 12, Color("#EAC04C"))
	H.commit_st(st_bells, "WindmillGalleryBells", _landmarks_root, _brass_bell_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)

	var roof_bot := drum_bot + drum_h
	H.add_frustum_24(st, Vector3(base.x, roof_bot - 0.12, base.z), 2.95, 2.48, 1.05, 24, col_roof_b)
	H.add_frustum_24(st, Vector3(base.x, roof_bot + 0.90, base.z), 2.48, 1.38, 1.90, 24, col_roof_a)
	H.add_frustum_24(st, Vector3(base.x, roof_bot + 2.75, base.z), 1.38, 0.16, 1.95, 24, col_roof_b)
	H._add_box(st, Vector3(0.20, 0.76, 0.20), Vector3(base.x, roof_bot + 4.95, base.z), 0.0, Color("#D6A542"))

	var axle_mid := (Vector3(base.x, hub.y, base.z) + hub) * 0.5
	var axle_len := Vector3(base.x, hub.y, base.z).distance_to(hub) + 0.8
	H._add_box(st, Vector3(0.95, 0.95, axle_len), axle_mid, rotor_yaw, col_rib_wood)
	H.commit_st(st, "GiantWindmillTowerMesh", _landmarks_root, _stucco_wood_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)

	windmill_blades_pivot = Node3D.new()
	windmill_blades_pivot.name = "GiantWindmillSailRotor"
	windmill_blades_pivot.position = hub
	windmill_blades_pivot.rotation_degrees = Vector3(0.0, rotor_yaw, 44.0)
	_landmarks_root.add_child(windmill_blades_pivot)

	var bst := H.begin_st()
	H.current_box_offset = hub
	H.current_box_basis = windmill_blades_pivot.transform.basis
	H._add_box(bst, Vector3(0.88, 0.88, 1.40), Vector3(0.0, 0.0, -0.28), 0.0, col_rib_wood)
	H._add_box(bst, Vector3(0.56, 0.56, 0.46), Vector3(0.0, 0.0, 0.48), 0.0, Color("#D6A542"))
	for bi in range(4):
		var br := Basis(Vector3.BACK, deg_to_rad(float(bi) * 90.0))
		H._add_box_basis(bst, Vector3(0.26, 7.90, 0.26), br * Vector3(0.0, 4.05, 0.14), br, col_rib_wood)
		var sail_b := br * Basis(Vector3.UP, deg_to_rad(8.0))
		H._add_box_basis(bst, Vector3(1.80, 5.88, 0.07), br * Vector3(0.32, 4.85, 0.16), sail_b, col_sail)
		H._add_box_basis(bst, Vector3(0.12, 5.90, 0.12), br * Vector3(1.22, 4.85, 0.16), sail_b, col_rib_wood)
		H._add_box_basis(bst, Vector3(0.10, 5.90, 0.12), br * Vector3(-0.58, 4.85, 0.16), sail_b, col_rib_wood)
		H._add_box_basis(bst, Vector3(1.92, 0.14, 0.16), br * Vector3(0.32, 7.87, 0.16), sail_b, col_rib_wood)
		H._add_box_basis(bst, Vector3(1.92, 0.14, 0.16), br * Vector3(0.32, 1.83, 0.16), sail_b, col_rib_wood)
		for ri in range(6):
			H._add_box_basis(bst, Vector3(1.66, 0.09, 0.12), br * Vector3(0.32, 2.55 + float(ri) * 0.88, 0.16), sail_b, col_rib_wood)
	H.current_box_offset = Vector3.ZERO
	H.current_box_basis = Basis.IDENTITY
	H.commit_st(bst, "GiantWindmillSailBladesMesh", windmill_blades_pivot, _stucco_wood_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_DYNAMIC)

	prop_collider_specs.append({"id": "GiantWindmillTower", "tier": "+24m", "shape": "cylinder", "radius": 4.2, "height": 18.0, "pos": base + Vector3(0.0, 9.0, 0.0), "yaw": 0.0})
	audit_items.append({"id": "landmark_giant_windmill", "category": "landmark", "tier": "+24m", "pos": base, "size": Vector3(8.4, 18.0, 8.4), "yaw": 0.0, "sample_mode": "center", "allow_water": false})


func _build_octagonal_fountain() -> void:
	var ft: Dictionary = (_spec.get("landmarks", {}) as Dictionary).get("fountain", {}) as Dictionary
	var c := Vector3(float(ft.get("x", 0.0)), float(ft.get("y", 24.0)), float(ft.get("z", -4.0)))
	var st := H.begin_st()
	var col_stone := Color("#B8AC9A")
	var col_trim := Color("#D1C4B0")
	var col_dark := Color("#8A7E6E")

	for si in range(8):
		var a := float(si) / 8.0 * TAU + PI / 8.0
		var p_wall := Vector3(c.x + cos(a) * 2.24, c.y + 0.32, c.z + sin(a) * 2.24)
		var yaw_d := rad_to_deg(-a) + 90.0
		if si % 2 == 0:
			H._add_box_local(st, Vector3(1.94, 0.62, 0.38), p_wall, yaw_d, col_stone)
			H._add_box_local(st, Vector3(2.02, 0.14, 0.46), p_wall + Vector3(0.0, 0.38, 0.0), yaw_d, col_trim)
		else:
			H._add_box_local(st, Vector3(1.66, 0.50, 0.34), p_wall - Vector3(0.0, 0.02, 0.0), yaw_d, col_stone)
			H._add_box_local(st, Vector3(1.70, 0.12, 0.42), p_wall + Vector3(0.0, 0.29, 0.0), yaw_d, col_trim)

	H._add_box(st, Vector3(3.90, 0.16, 3.90), Vector3(c.x, c.y + 0.07, c.z), 22.5, col_dark)
	H._add_box(st, Vector3(1.06, 1.24, 1.06), Vector3(c.x, c.y + 0.68, c.z), 22.5, col_stone)
	H._add_box(st, Vector3(1.74, 0.24, 1.74), Vector3(c.x, c.y + 1.36, c.z), 0.0, col_trim)
	H._add_box(st, Vector3(1.70, 0.20, 1.70), Vector3(c.x, c.y + 1.36, c.z), 45.0, col_trim)
	H._add_box(st, Vector3(0.64, 0.78, 0.64), Vector3(c.x, c.y + 1.82, c.z), 0.0, col_stone)
	H._add_box(st, Vector3(1.02, 0.20, 1.02), Vector3(c.x, c.y + 2.24, c.z), 0.0, col_trim)
	H._add_box(st, Vector3(0.98, 0.16, 0.98), Vector3(c.x, c.y + 2.24, c.z), 45.0, col_trim)
	H._add_box(st, Vector3(0.34, 0.58, 0.34), Vector3(c.x, c.y + 2.58, c.z), 0.0, col_trim)
	H.commit_st(st, "OctagonalFountainStoneMesh", _landmarks_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)

	var st_w := H.begin_st()
	H._add_box(st_w, Vector3(3.60, 0.08, 3.60), Vector3(c.x, c.y + 0.44, c.z), 0.0, Color("#2CB0BE"))
	H._add_box(st_w, Vector3(3.52, 0.04, 3.52), Vector3(c.x, c.y + 0.44, c.z), 45.0, Color("#2CB0BE"))
	H._add_box(st_w, Vector3(1.42, 0.06, 1.42), Vector3(c.x, c.y + 1.50, c.z), 0.0, Color("#40C4D0"))
	H._add_box(st_w, Vector3(1.36, 0.03, 1.36), Vector3(c.x, c.y + 1.50, c.z), 45.0, Color("#40C4D0"))
	H._add_box(st_w, Vector3(0.76, 0.06, 0.76), Vector3(c.x, c.y + 2.36, c.z), 0.0, Color("#5CD8E2"))
	H._add_box(st_w, Vector3(0.72, 0.03, 0.72), Vector3(c.x, c.y + 2.36, c.z), 45.0, Color("#5CD8E2"))
	H.commit_st(st_w, "OctagonalFountainWaterMesh", _landmarks_root, _fountain_water_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)

	prop_collider_specs.append({"id": "PlazaOctagonalFountain", "tier": "+24m", "shape": "cylinder", "radius": 2.45, "height": 2.85, "pos": c + Vector3(0.0, 1.42, 0.0), "yaw": 0.0})
	audit_items.append({"id": "landmark_fountain", "category": "landmark", "tier": "+24m", "pos": c, "size": Vector3(4.8, 2.85, 4.8), "yaw": 0.0, "sample_mode": "center", "allow_water": false})


func _place_tier_buildings(tier_name: String) -> void:
	for b_v in (_spec.get("buildings", []) as Array):
		var b := b_v as Dictionary
		if str(b["tier"]) != tier_name:
			continue
		var rec := H.place_r21_building(_houses_root, b, _sup, _st_masonry, _st_wood, solid_box_specs, audit_items)
		building_records.append(rec)
		asset_load_status["bld_" + str(b["id"])] = {"path": rec["glb_path"], "loaded": rec["loaded"], "scale": rec["scale"]}


func _build_plaza_shops_and_market() -> void:
	var shops := (_spec.get("interactions", {}) as Dictionary).get("shops", []) as Array
	for sh_v in shops:
		var sh := sh_v as Dictionary
		if str(sh["tier"]) != "+24m":
			continue
		var mi := H.build_walkable_shop_awning(_st_wood, sh, prop_collider_specs, audit_items)
		_market_root.add_child(mi)

	# Perimeter colorful decorative market tents & flower barrels along plaza edges (keep central Ø32m open!)
	var pav_specs: Array[Dictionary] = [
		{"id": "DecorPavilionNW", "pos": Vector3(-16.2, 24.0, -10.5), "yaw": 22.0, "cols": [Color("#D63E2E"), Color("#F2C438"), Color("#2A72B8"), Color("#2E9E8E")]},
		{"id": "DecorPavilionNE", "pos": Vector3(14.5, 24.0, -12.8), "yaw": -28.0, "cols": [Color("#EBB828"), Color("#2468A8"), Color("#EBB828"), Color("#2468A8")]},
	]
	for pv in pav_specs:
		var st_p := H.begin_st()
		var ppos := pv["pos"] as Vector3
		var pyaw := float(pv["yaw"])
		var b := Basis(Vector3.UP, deg_to_rad(pyaw))
		var eave_h := 2.42
		for sx in [-1.15, 1.15]:
			for sz in [-1.15, 1.15]:
				H._add_box_local(st_p, Vector3(0.14, eave_h - 0.18, 0.14), ppos + b * Vector3(sx, (eave_h - 0.18) * 0.5, sz), pyaw, Color("#6E482C"))
		H._add_box_local(st_p, Vector3(2.0, 0.72, 1.1), ppos + b * Vector3(0.0, 0.36, -0.35), pyaw, Color("#8A5B36"))
		# Colorful display goods on decorative pavilion counters
		H._add_box_local(st_p, Vector3(0.48, 0.20, 0.38), ppos + b * Vector3(-0.52, 0.82, -0.32), pyaw + 12.0, Color("#D94A38"))
		H._add_box_local(st_p, Vector3(0.44, 0.18, 0.36), ppos + b * Vector3(0.50, 0.81, -0.35), pyaw - 10.0, Color("#E5B842"))
		H._add_box_local(st_p, Vector3(0.28, 0.24, 0.28), ppos + b * Vector3(0.02, 0.84, -0.30), pyaw, Color("#569E3E"))
		var cone_cols: Array[Color] = []
		for c_v in (pv["cols"] as Array):
			cone_cols.append(c_v as Color)
		H.add_cone_pavilion_canopy(st_p, ppos + Vector3(0.0, eave_h, 0.0), 1.68, 1.15, 12, pyaw, cone_cols)
		var pmi := H.commit_st(st_p, str(pv["id"]), _market_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
		for sx in [-1.15, 1.15]:
			for sz in [-1.15, 1.15]:
				var post_w := ppos + b * Vector3(sx, eave_h * 0.5, sz)
				prop_collider_specs.append({"id": "%s_Post_%.1f_%.1f" % [str(pv["id"]), sx, sz], "tier": "+24m", "shape": "cylinder", "radius": 0.09, "height": eave_h, "pos": post_w, "yaw": pyaw, "register_entity": true})
		prop_collider_specs.append({"id": str(pv["id"]) + "_Counter", "tier": "+24m", "shape": "box", "pos": ppos + b * Vector3(0.0, 0.4, -0.35), "size": Vector3(2.1, 0.85, 1.2), "yaw": pyaw, "occluder_meshes": [pmi]})
		audit_items.append({"id": str(pv["id"]), "category": "decor_tent", "tier": "+24m", "pos": ppos, "size": Vector3(2.4, 2.4, 2.4), "yaw": pyaw, "sample_mode": "corners_and_center", "allow_water": false})

	# Grounded Crates, Flower Barrels, Flower Boxes, Benches
	var crate_spots: Array[Array] = [
		[Vector3(-18.6, 24.0, 4.8), 16.0], [Vector3(-18.8, 24.0, -5.2), 12.0],
		[Vector3(16.8, 24.0, -4.5), -18.0], [Vector3(15.2, 24.0, 8.6), -24.0],
		[Vector3(-7.2, 24.0, -21.2), 18.0], [Vector3(7.6, 24.0, -21.2), -10.0],
	]
	for ci in range(crate_spots.size()):
		var cs := crate_spots[ci] as Array
		H.add_crate_barrel_cluster(_st_market, cs[0] as Vector3, float(cs[1]), "+24m", "PlazaCrate_%d" % ci, prop_collider_specs, audit_items)

	var flower_barrels: Array[Vector3] = [
		Vector3(-20.4, 24.0, 2.0), Vector3(-20.0, 24.0, -2.5), Vector3(-19.8, 24.0, -10.0),
		Vector3(17.8, 24.0, -17.5), Vector3(18.2, 24.0, -7.8), Vector3(17.6, 24.0, 6.8),
		Vector3(21.2, 34.0, -37.2), Vector3(29.8, 34.0, -36.5),
	]
	for fi in range(flower_barrels.size()):
		var fp := flower_barrels[fi]
		var q := _sup.query_top_y(fp.x, fp.z, fp.y + 0.2, false)
		var fy := float(q["y"]) if bool(q["hit"]) else fp.y
		var grounded := Vector3(fp.x, fy, fp.z)
		H.place_prop_glb(GLB_BARREL_FLOWERS, "PlazaFlowerBarrel_%d" % fi, grounded, float(fi) * 35.0, 1.0, _market_root, true)
		var tr := "+34m" if fy > 30.0 else "+24m"
		prop_collider_specs.append({"id": "FlowerBarrel_%d" % fi, "tier": tr, "shape": "cylinder", "radius": 0.42, "height": 0.90, "pos": grounded + Vector3(0.0, 0.45, 0.0), "yaw": 0.0})
		audit_items.append({"id": "flower_barrel_%d" % fi, "category": "flower_barrel", "tier": tr, "pos": grounded, "size": Vector3(0.8, 0.9, 0.8), "yaw": 0.0, "sample_mode": "center", "allow_water": false})

	var bench_spots: Array[Array] = [
		[Vector3(-19.6, 24.0, 0.0), 90.0, "+24m"],
		[Vector3(6.8, 24.0, -19.2), 180.0, "+24m"],
		[Vector3(17.2, 34.0, -40.5), 90.0, "+34m"],
		[Vector3(13.5, 46.0, -52.5), -90.0, "+46m"],
	]
	for bi in range(bench_spots.size()):
		var bs := bench_spots[bi] as Array
		var bp := bs[0] as Vector3
		var byaw := float(bs[1])
		var btier := str(bs[2])
		H.place_prop_glb(GLB_BENCH, "R21Bench_%d" % bi, bp, byaw, 1.0, _market_root, true)
		prop_collider_specs.append({"id": "R21Bench_%d" % bi, "tier": btier, "shape": "box", "pos": bp + Vector3(0.0, 0.35, 0.0), "size": Vector3(1.6, 0.70, 0.70), "yaw": byaw})
		audit_items.append({"id": "bench_%d" % bi, "category": "bench", "tier": btier, "pos": bp, "size": Vector3(1.6, 0.70, 0.70), "yaw": byaw, "sample_mode": "center", "allow_water": false})


func _build_plaza_trees_lamps_and_pennants() -> void:
	# Grounded Oak Trees on outer terraces/planters (zero floating)
	var oaks: Array[Array] = [
		[Vector3(-18.5, 24.0, -27.5), 22.0, 1.05, "+24m"],
		[Vector3(17.5, 24.0, -27.0), -35.0, 1.05, "+24m"],
		[Vector3(36.5, 34.0, -48.5), 18.0, 1.12, "+34m"],
		[Vector3(17.5, 34.0, -50.5), -20.0, 1.05, "+34m"],
	]
	for oi in range(oaks.size()):
		var od := oaks[oi] as Array
		var op := od[0] as Vector3
		var q := _sup.query_top_y(op.x, op.z, op.y + 0.3, false)
		var gy := float(q["y"]) if bool(q["hit"]) else op.y
		var gp := Vector3(op.x, gy, op.z)
		H.place_prop_glb(GLB_OAK_TREE, "R21Oak_%d" % oi, gp, float(od[1]), float(od[2]), _market_root, true, 0.06)
		prop_collider_specs.append({"id": "R21Oak_%d" % oi, "tier": str(od[3]), "shape": "cylinder", "radius": 0.46, "height": 5.2, "pos": gp + Vector3(0.0, 2.2, 0.0), "yaw": 0.0})
		audit_items.append({"id": "oak_%d" % oi, "category": "tree", "tier": str(od[3]), "pos": gp, "size": Vector3(1.0, 4.5, 1.0), "yaw": 0.0, "sample_mode": "center", "allow_water": false})

	# Warm Street Lamps on +24m, +34m, +46m
	var lamps: Array[Array] = [
		[Vector3(-20.2, 24.0, 8.8), "+24m", true],
		[Vector3(-19.8, 24.0, -6.8), "+24m", true],
		[Vector3(-19.8, 24.0, -14.2), "+24m", false],
		[Vector3(-6.2, 24.0, -19.5), "+24m", true],
		[Vector3(5.8, 24.0, -19.5), "+24m", false],
		[Vector3(17.8, 24.0, -15.5), "+24m", true],
		[Vector3(17.8, 24.0, -1.5), "+24m", false],
		[Vector3(26.5, 24.0, 8.8), "+24m", true],
		[Vector3(19.5, 34.0, -34.5), "+34m", true],
		[Vector3(34.5, 34.0, -34.5), "+34m", false],
		[Vector3(15.8, 46.0, -49.0), "+46m", true],
	]
	for li in range(lamps.size()):
		var ld := lamps[li] as Array
		var lp := ld[0] as Vector3
		H.add_wooden_pole_lantern(_st_wood, _st_market, _st_market, _lamps_root, lp, str(ld[1]), "UpperLamp_%d" % li, bool(ld[2]), prop_collider_specs, audit_items)

	# High-hung festive pennant ropes (>= 3.8m above plaza floor so never obstructs movement!)
	var ropes: Array[Array] = [
		[Vector3(-6.8, 28.0, -21.8), Vector3(4.8, 28.0, -21.8)],
		[Vector3(16.2, 28.2, -18.5), Vector3(21.2, 28.2, -14.2)],
		[Vector3(18.5, 28.2, -4.8), Vector3(19.2, 28.2, 1.5)],
	]
	var cols: Array[Color] = [Color("#D93E32"), Color("#F2C43C"), Color("#2E78B8"), Color("#3CA25E")]
	for ri in range(ropes.size()):
		var rp := ropes[ri] as Array
		var p0 := rp[0] as Vector3
		var p1 := rp[1] as Vector3
		var span := p1 - p0
		var yaw := rad_to_deg(atan2(-span.z, span.x))
		H._add_box_local(_st_market, Vector3(span.length(), 0.05, 0.05), (p0 + p1) * 0.5, yaw, Color("#4A3422"))
		for fi in range(6):
			var t := lerpf(0.12, 0.88, float(fi) / 5.0)
			var cp := p0.lerp(p1, t)
			var sag := sin(t * PI) * 0.42
			H._add_box_local(_st_market, Vector3(0.38, 0.56, 0.07), cp - Vector3(0.0, 0.34 + sag, 0.0), yaw, cols[(ri + fi) % cols.size()])

	# +46m Summit Observation Deck Landmark Props (Brass Spyglass, Windbell Banner Pole, Crates & Flowers)
	var spy_pos := Vector3(11.4, 46.0, -49.1)
	H._add_box(_st_wood, Vector3(0.14, 1.12, 0.14), spy_pos + Vector3(-0.22, 0.52, 0.0), 15.0, Color("#4E321C"))
	H._add_box(_st_wood, Vector3(0.14, 1.12, 0.14), spy_pos + Vector3(0.22, 0.52, 0.0), -15.0, Color("#4E321C"))
	H._add_box(_st_wood, Vector3(0.14, 1.12, 0.14), spy_pos + Vector3(0.0, 0.52, -0.22), 0.0, Color("#4E321C"))
	H._add_box_basis(_st_market, Vector3(0.18, 0.18, 1.05), spy_pos + Vector3(0.0, 1.12, 0.0), Basis(Vector3.UP, deg_to_rad(18.0)) * Basis(Vector3.RIGHT, deg_to_rad(-16.0)), Color("#D9A840"))
	prop_collider_specs.append({"id": "SummitSpyglass", "tier": "+46m", "shape": "cylinder", "radius": 0.42, "height": 1.35, "pos": spy_pos + Vector3(0.0, 0.65, 0.0), "yaw": 0.0})
	audit_items.append({"id": "summit_spyglass", "category": "summit_prop", "tier": "+46m", "pos": spy_pos, "size": Vector3(0.7, 1.3, 0.7), "yaw": 0.0, "sample_mode": "center", "allow_water": false})

	var flag_pos := Vector3(6.4, 46.0, -56.4)
	H._add_box(_st_plaza_static, Vector3(0.56, 0.24, 0.56), flag_pos + Vector3(0.0, 0.12, 0.0), 0.0, Color("#B4A690"))
	H._add_box(_st_wood, Vector3(0.18, 3.56, 0.18), flag_pos + Vector3(0.0, 2.02, 0.0), 0.0, Color("#56381F"))
	H._add_box(_st_market, Vector3(0.08, 0.72, 1.35), flag_pos + Vector3(0.0, 3.35, 0.68), 0.0, Color("#C9382B"))
	H._add_box(_st_market, Vector3(0.24, 0.28, 0.24), flag_pos + Vector3(0.0, 2.75, 0.45), 0.0, Color("#EAC04C"))
	prop_collider_specs.append({"id": "SummitBannerPole", "tier": "+46m", "shape": "cylinder", "radius": 0.35, "height": 3.8, "pos": flag_pos + Vector3(0.0, 1.8, 0.0), "yaw": 0.0})
	audit_items.append({"id": "summit_banner_pole", "category": "summit_prop", "tier": "+46m", "pos": flag_pos, "size": Vector3(0.6, 3.8, 0.6), "yaw": 0.0, "sample_mode": "center", "allow_water": false})

	H.add_crate_barrel_cluster(_st_market, Vector3(15.8, 46.0, -56.8), -22.0, "+46m", "SummitCrateCluster", prop_collider_specs, audit_items)
	var sf_pos := Vector3(15.8, 46.0, -51.5)
	H.place_prop_glb(GLB_BARREL_FLOWERS, "SummitFlowerBarrel", sf_pos, 32.0, 1.0, _market_root, true)
	prop_collider_specs.append({"id": "SummitFlowerBarrel", "tier": "+46m", "shape": "cylinder", "radius": 0.42, "height": 0.90, "pos": sf_pos + Vector3(0.0, 0.45, 0.0), "yaw": 0.0})
	audit_items.append({"id": "summit_flower_barrel", "category": "flower_barrel", "tier": "+46m", "pos": sf_pos, "size": Vector3(0.8, 0.9, 0.8), "yaw": 0.0, "sample_mode": "center", "allow_water": false})


func _build_cobble_rect_deck(did: String, cx: float, cz: float, w: float, d: float, y_top: float, thick: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x0 := cx - w * 0.5
	var x1 := cx + w * 0.5
	var z0 := cz - d * 0.5
	var z1 := cz + d * 0.5
	st.set_color(Color.WHITE)
	st.set_normal(Vector3.UP)
	st.add_vertex(Vector3(x0, y_top, z0))
	st.add_vertex(Vector3(x1, y_top, z0))
	st.add_vertex(Vector3(x1, y_top, z1))
	st.add_vertex(Vector3(x0, y_top, z0))
	st.add_vertex(Vector3(x1, y_top, z1))
	st.add_vertex(Vector3(x0, y_top, z1))
	H.commit_st(st, "CobbleDeck_%s" % did, _plaza_root, _cobble_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_STATIC)
	H.record_visual_quad_box("PlazaCobble_%s" % did, Vector3(w, 0.01, d), Vector3(cx, y_top - 0.005, cz), Basis.IDENTITY)

	H._add_box(_st_plaza_static, Vector3(maxf(0.2, w - 0.06), maxf(0.2, thick - 0.02), maxf(0.2, d - 0.06)), Vector3(cx, y_top - thick * 0.5 - 0.02, cz), 0.0, Color("#9E8E78"))
	_sup.add_box(did, Vector3(cx, y_top - thick * 0.5, cz), Vector3(w, thick, d), 0.0)
	walkable_box_specs.append({"id": did, "pos": Vector3(cx, y_top - thick * 0.5, cz), "size": Vector3(w, thick, d), "yaw": 0.0})


func _build_cobble_poly_deck(did: String, pts: Array[Vector2], y_top: float, thick: float) -> void:
	# Triangulate fan around centroid for convex/star-convex MainPlazaWestPolygon + create clean rectangular sub-colliders
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c2 := Vector2.ZERO
	for p in pts:
		c2 += p
	c2 /= float(maxi(1, pts.size()))
	var vc := Vector3(c2.x, y_top, c2.y)
	for i in range(pts.size()):
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		var va := Vector3(a.x, y_top, a.y)
		var vb := Vector3(b.x, y_top, b.y)
		# Winding check for +Y normal
		if (va.x - vc.x) * (vb.z - vc.z) - (va.z - vc.z) * (vb.x - vc.x) < 0.0:
			var tmp := va
			va = vb
			vb = tmp
		st.set_color(Color.WHITE)
		st.set_normal(Vector3.UP)
		st.add_vertex(vc)
		st.add_vertex(va)
		st.add_vertex(vb)
	H.commit_st(st, "CobblePolyDeck_%s" % did, _plaza_root, _cobble_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_STATIC)

	# Register polygon support and horizontal strip walkable boxes matching exact polygon edge
	_sup.add_poly(did, pts, y_top, y_top - thick)
	var west_edge: Array[Vector2] = [
		Vector2(-22.5, 12.5), Vector2(-22.0, 4.0), Vector2(-21.5, -4.0),
		Vector2(-21.5, -15.0), Vector2(-21.5, -21.0), Vector2(-21.0, -30.5),
	]
	var east_x := 19.0
	for i in range(west_edge.size() - 1):
		var p_a := west_edge[i]
		var p_b := west_edge[i + 1]
		var lx := minf(p_a.x, p_b.x)
		var z0 := minf(p_a.y, p_b.y)
		var z1 := maxf(p_a.y, p_b.y)
		var sw := east_x - lx
		var sd := z1 - z0
		var box_c := Vector3((lx + east_x) * 0.5, y_top - thick * 0.5, (z0 + z1) * 0.5)
		H.record_visual_quad_box("PlazaCobblePoly_%s_%d" % [did, i], Vector3(sw, 0.01, sd), Vector3(box_c.x, y_top - 0.005, box_c.z), Basis.IDENTITY)
		H._add_box(_st_plaza_static, Vector3(maxf(0.2, sw - 0.06), maxf(0.2, thick - 0.02), maxf(0.2, sd - 0.04)), box_c - Vector3(0.0, 0.02, 0.0), 0.0, Color("#9E8E78"))
		walkable_box_specs.append({"id": "%s_Strip_%d" % [did, i], "pos": box_c, "size": Vector3(sw, thick, sd + 0.2), "yaw": 0.0})


func _build_openwork_balustrade(rid: String, a: Vector2, b: Vector2, y_base: float) -> void:
	var seg := b - a
	var slen := seg.length()
	if slen < 0.1:
		return
	var yaw := rad_to_deg(atan2(-seg.y, seg.x))
	var mid := (a + b) * 0.5
	var col_stone := Color("#BEB19D")
	var col_cap := Color("#D6CBB8")
	var col_trim := Color("#9E907C")

	var rail_len := maxf(0.08, slen - 0.50)
	if rail_len > 0.12:
		H._add_box_local(_st_plaza_static, Vector3(rail_len, 0.32, 0.44), Vector3(mid.x, y_base + 0.16, mid.y), yaw, col_stone)
		H._add_box_local(_st_plaza_static, Vector3(rail_len, 0.16, 0.50), Vector3(mid.x, y_base + 1.08, mid.y), yaw, col_cap)
	var bays := maxi(1, int(round(slen / 2.4)))
	for bi in range(bays + 1):
		var tp := float(bi) / float(bays)
		var pp := a.lerp(b, tp)
		var pkey := "%d_%d_%d" % [roundi(pp.x * 10.0), roundi(y_base * 10.0), roundi(pp.y * 10.0)]
		if not _placed_bal_posts.has(pkey):
			_placed_bal_posts[pkey] = true
			H._add_box_local(_st_plaza_static, Vector3(0.38, 1.28, 0.38), Vector3(pp.x, y_base + 0.61, pp.y), yaw, col_stone)
			H._add_box_local(_st_plaza_static, Vector3(0.48, 0.14, 0.48), Vector3(pp.x, y_base + 1.32, pp.y), yaw, col_cap)
		if bi < bays and slen > 0.55:
			var tp_next := float(bi + 1) / float(bays)
			for ki in range(3):
				var bp := a.lerp(b, lerpf(tp, tp_next, (float(ki) + 1.0) / 4.0))
				H._add_box_local(_st_plaza_static, Vector3(0.14, 0.68, 0.16), Vector3(bp.x, y_base + 0.66, bp.y), yaw, col_trim)

	guardrail_box_specs.append({"id": rid, "pos": Vector3(mid.x, y_base + 1.15, mid.y), "size": Vector3(slen + 0.30, 2.4, 0.44), "yaw": yaw})


func _add_timber_rail(rid: String, p0: Vector3, p1: Vector3, col: Color) -> void:
	var span := p1 - p0
	var slen := Vector2(span.x, span.z).length()
	var yaw := rad_to_deg(atan2(-span.z, span.x))
	var mid := (p0 + p1) * 0.5
	var bar_len := maxf(0.10, slen - 0.18)
	H._add_box_local(_st_wood, Vector3(bar_len, 0.12, 0.12), mid + Vector3(0.0, 0.96, 0.0), yaw, col)
	H._add_box_local(_st_wood, Vector3(bar_len, 0.10, 0.10), mid + Vector3(0.0, 0.52, 0.0), yaw, col)
	var posts := maxi(2, int(round(slen / 2.2)))
	for pi in range(posts + 1):
		var pp := p0.lerp(p1, float(pi) / float(posts))
		var pkey := "%d_%d_%d" % [roundi(pp.x * 10.0), roundi(p0.y * 10.0), roundi(pp.z * 10.0)]
		if not _placed_timber_posts.has(pkey):
			_placed_timber_posts[pkey] = true
			H._add_box_local(_st_wood, Vector3(0.18, 1.12, 0.18), pp + Vector3(0.0, 0.52, 0.0), yaw, Color("#563820"))
	guardrail_box_specs.append({"id": rid, "pos": mid + Vector3(0.0, 1.15, 0.0), "size": Vector3(slen + 0.25, 2.4, 0.28), "yaw": yaw})


func _add_rock_block(center: Vector3, size: Vector3, yaw_deg: float, col: Color) -> void:
	H._add_box_local(_st_terrain, size, center, yaw_deg, col)
	_sup.add_box("Rock_%d_%d" % [roundi(center.x), roundi(center.z)], center, size, yaw_deg)
	solid_box_specs.append({"id": "RockCore_%d_%d_%d" % [roundi(center.x), roundi(center.y), roundi(center.z)], "tier": "+24m", "shape": "box", "pos": center, "size": size, "yaw": yaw_deg, "register_entity": false})
