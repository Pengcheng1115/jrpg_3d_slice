extends Node3D
class_name R24PlazaAndHorizonBuilder

## Round 21 Stage C5-A: +24m Main Plaza, +34m Chapel Bastion, +40m/+46m Summit Tower,
## Giant Windmill, Octagonal Fountain, Mountain Massif, West Wheat Hills & 360 Horizon Panorama.

const H := preload("res://scripts/round24_grand/r24_layout_helpers.gd")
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

const VILLAGER_CHIBI_DIR := "res://assets/round20_stage25/villagers_chibi"
const PLAZA_VOX_FILES := {
	"r22_plaza_stall_conical": "res://assets/round22_polish/plaza_vox/r22_plaza_stall_conical_vox.glb",
	"r22_plaza_stall_striped_item": "res://assets/round22_polish/plaza_vox/r22_plaza_stall_striped_item_vox.glb",
	"r22_plaza_stall_weapon": "res://assets/round22_polish/plaza_vox/r22_plaza_stall_weapon_vox.glb",
	"r22_plaza_barrel_crate_a": "res://assets/round22_polish/plaza_vox/r22_plaza_barrel_crate_a_vox.glb",
	"r22_plaza_cargo_cart": "res://assets/round22_polish/plaza_vox/r22_plaza_cargo_cart_vox.glb",
	"r22_plaza_stone_flowerbed": "res://assets/round22_polish/plaza_vox/r22_plaza_stone_flowerbed_vox.glb",
	"r22_plaza_park_bench": "res://assets/round22_polish/plaza_vox/r22_plaza_park_bench_vox.glb",
	"r22_plaza_notice_board": "res://assets/round22_polish/plaza_vox/r22_plaza_notice_board_vox.glb",
}

var asset_load_status: Dictionary = {}
var prop_collider_specs: Array[Dictionary] = []
var walkable_box_specs: Array[Dictionary] = []
var guardrail_box_specs: Array[Dictionary] = []
var solid_box_specs: Array[Dictionary] = []
var stair_bounds_for_blades: Array[Dictionary] = []
var building_records: Array[Dictionary] = []
var audit_items: Array[Dictionary] = []
var extra_plaza_villagers_spec: Array[Dictionary] = []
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
var _wall_facades_root: Node3D = null
var _pennants_root: Node3D = null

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
var _st_lamp_outer: SurfaceTool = null
var _st_lamp_core: SurfaceTool = null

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
	extra_plaza_villagers_spec.clear()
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
	_wall_facades_root = H.make_child("RetainingWallFacades", _world_root)
	_pennants_root = H.make_child("PlazaFestivePennants", _world_root)

	_st_terrain = H.begin_st()
	_st_foliage = H.begin_st()
	_st_plaza_static = H.begin_st()
	_st_masonry = H.begin_st()
	_st_wood = H.begin_st()
	_st_market = H.begin_st()
	_st_lamp_outer = H.begin_st()
	_st_lamp_core = H.begin_st()

	_build_360_panorama_horizon()
	_build_mountain_massif_and_wheat_hills()
	_build_24m_plaza_decks_and_balustrades()
	_build_34m_and_46m_plateaus_and_tower_base()
	_build_giant_windmill()
	_build_octagonal_fountain()
	_build_fountain_paving_rings()


func populate_buildings_and_props() -> void:
	H.current_box_source = "plaza_props"
	_place_tier_buildings("+24m")
	_place_tier_buildings("+34m")
	_build_plaza_shops_and_market()
	_build_plaza_trees_lamps_and_pennants()
	_build_retaining_wall_facades()
	_build_extra_plaza_villagers_spec()

	H.commit_st(_st_terrain, "R21UpperMountainAndWheatMesh", _terrain_root, _cliff_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(_st_foliage, "R21UpperGrassAndWheatMesh", _terrain_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(_st_plaza_static, "R21PlazaBalustradeAndStoneMesh", _plaza_root, _masonry_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(_st_masonry, "R21UpperFoundationsMesh", _plaza_root, _masonry_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(_st_wood, "R21UpperTimberFoundationsMesh", _plaza_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(_st_market, "R21MarketTentsAndPropsMesh", _market_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(_st_lamp_outer, "R22PlazaLampHalosMesh", _lamps_root, _flame_outer_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)
	H.commit_st(_st_lamp_core, "R22PlazaLampCoresMesh", _lamps_root, _flame_core_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)


func get_extra_plaza_villagers_spec() -> Array[Dictionary]:
	return extra_plaza_villagers_spec.duplicate(true)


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
	# Dressed limestone-and-plaster masonry arcade bastion anchored cleanly to 26.5m ridge (eliminates bare dark timber scaffolding!)
	H._add_box(_st_plaza_static, Vector3(11.5, 0.44, 8.0), Vector3(-1.75, 39.62, -46.5), 0.0, Color("#B4A690"))
	H._add_box(_st_wood, Vector3(11.3, 0.16, 7.8), Vector3(-1.75, 39.92, -46.5), 0.0, Color("#8C5D38"))
	H._add_box(_st_plaza_static, Vector3(2.7, 0.44, 3.3), Vector3(-6.15, 39.62, -52.15), 0.0, Color("#B4A690"))
	H._add_box(_st_wood, Vector3(2.5, 0.16, 3.1), Vector3(-6.15, 39.92, -52.15), 0.0, Color("#8C5D38"))
	for px_t in [-6.85, -1.75, 3.35]:
		for pz_t in [-49.85, -43.15]:
			H._add_box(_st_plaza_static, Vector3(1.12, 2.4, 1.12), Vector3(px_t, 27.1, pz_t), 0.0, Color("#988A76"))
			H._add_box(_st_plaza_static, Vector3(0.84, 12.6, 0.84), Vector3(px_t, 33.4, pz_t), 0.0, Color("#D8CCB8"))
	# Carved stone arcade arches & warm cornice band spanning between masonry piers along Z=-43.15 & -49.85
	H._add_box(_st_plaza_static, Vector3(11.1, 1.25, 0.64), Vector3(-1.75, 38.85, -43.15), 0.0, Color("#C4B7A1"))
	H._add_box(_st_plaza_static, Vector3(11.1, 1.25, 0.64), Vector3(-1.75, 38.85, -49.85), 0.0, Color("#C4B7A1"))
	H._add_box(_st_plaza_static, Vector3(0.76, 12.6, 0.76), Vector3(-6.85, 33.4, -53.2), 0.0, Color("#D8CCB8"))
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
	var col_roof_a := Color("#AC562A")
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
	var col_trim := Color("#D1C5B0")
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
	H._add_box(st_w, Vector3(1.42, 0.06, 1.42), Vector3(c.x, c.y + 1.50, c.z), 0.0, Color("#40C5D0"))
	H._add_box(st_w, Vector3(1.36, 0.03, 1.36), Vector3(c.x, c.y + 1.50, c.z), 45.0, Color("#40C5D0"))
	H._add_box(st_w, Vector3(0.76, 0.06, 0.76), Vector3(c.x, c.y + 2.36, c.z), 0.0, Color("#5CD8E2"))
	H._add_box(st_w, Vector3(0.72, 0.03, 0.72), Vector3(c.x, c.y + 2.36, c.z), 45.0, Color("#5CD8E2"))
	# Tiered sparkling water plume, cascading waterfall streams & white-foam splash rings (>= 0.025m clear!)
	H._add_box(st_w, Vector3(0.22, 0.62, 0.22), Vector3(c.x, c.y + 3.12, c.z), 0.0, Color("#A8F2FA"))
	H._add_box(st_w, Vector3(0.42, 0.14, 0.42), Vector3(c.x, c.y + 3.44, c.z), 45.0, Color("#DCF9FF"))
	for fi in range(4):
		var fa := float(fi) * PI * 0.5 + PI * 0.25
		var p_top := Vector3(c.x + cos(fa) * 0.44, c.y + 2.02, c.z + sin(fa) * 0.44)
		H._add_box_local(st_w, Vector3(0.14, 0.92, 0.16), p_top, rad_to_deg(-fa), Color("#7CE4EF"))
		var p_sp1 := Vector3(c.x + cos(fa) * 0.48, c.y + 1.56, c.z + sin(fa) * 0.48)
		H._add_box_local(st_w, Vector3(0.28, 0.06, 0.28), p_sp1, rad_to_deg(-fa), Color("#D8F7FC"))
	for fj in range(8):
		var fb := float(fj) * TAU / 8.0
		var p_mid := Vector3(c.x + cos(fb) * 0.94, c.y + 0.96, c.z + sin(fb) * 0.94)
		H._add_box_local(st_w, Vector3(0.16, 0.80, 0.18), p_mid, rad_to_deg(-fb), Color("#6BD8E4"))
		var p_sp2 := Vector3(c.x + cos(fb) * 1.10, c.y + 0.50, c.z + sin(fb) * 1.10)
		H._add_box_local(st_w, Vector3(0.38, 0.06, 0.34), p_sp2, rad_to_deg(-fb), Color("#D4F6FA"))
	H.commit_st(st_w, "OctagonalFountainWaterMesh", _landmarks_root, _fountain_water_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)

	prop_collider_specs.append({"id": "PlazaOctagonalFountain", "tier": "+24m", "shape": "cylinder", "radius": 2.45, "height": 2.85, "pos": c + Vector3(0.0, 1.42, 0.0), "yaw": 0.0})
	audit_items.append({"id": "landmark_fountain", "category": "landmark", "tier": "+24m", "pos": c, "size": Vector3(4.8, 2.85, 4.8), "yaw": 0.0, "sample_mode": "center", "allow_water": false})


const SEAMLESS_HOLLOW_BUILDING_IDS := {
	"plaza_house_02": true,
	"plaza_house_04": true,
}


func _place_tier_buildings(tier_name: String) -> void:
	for b_v in (_spec.get("buildings", []) as Array):
		var b := b_v as Dictionary
		if str(b["tier"]) != tier_name:
			continue
		if SEAMLESS_HOLLOW_BUILDING_IDS.has(str(b.get("id", ""))):
			continue
		var rec := H.place_r21_building(_houses_root, b, _sup, _st_masonry, _st_wood, solid_box_specs, audit_items)
		building_records.append(rec)
		asset_load_status["bld_" + str(b["id"])] = {"path": rec["glb_path"], "loaded": rec["loaded"], "scale": rec["scale"]}


func _build_plaza_shops_and_market() -> void:
	# Round 22 Upgrade: All +24m blocky code stalls/pavilions/crates replaced with Route B voxel GLBs
	# (scale = Vector3.ONE, AABB min_y == floor_y, mild warning on missing GLB, stalls -> small_prop_occluders).

	# 1. 6 Route B Market Stalls (leaving central fountain ring & all building doors wide open!)
	var r22_stalls: Array[Dictionary] = [
		{
			"id": "plaza_cart7_item", "asset": "r22_plaza_stall_striped_item",
			"pos": Vector3(-14.8, 24.0, 7.5), "yaw": 25.0,
			"counter_offset": Vector3(0.0, 0.0, -0.35), "counter_size": Vector3(2.4, 0.90, 1.15),
			"post_hx": 1.48, "post_hz": 1.08, "cat": "shop_awning",
		},
		{
			"id": "plaza_stall_striped_midsw", "asset": "r22_plaza_stall_striped_item",
			"pos": Vector3(-13.6, 24.0, -3.2), "yaw": 65.0,
			"counter_offset": Vector3(0.0, 0.0, -0.35), "counter_size": Vector3(2.4, 0.90, 1.15),
			"post_hx": 1.48, "post_hz": 1.08, "cat": "shop_awning",
		},
		{
			"id": "plaza_stall5_weapon", "asset": "r22_plaza_stall_weapon",
			"pos": Vector3(16.5, 24.0, 3.2), "yaw": -78.0,
			"counter_offset": Vector3(0.0, 0.0, -0.32), "counter_size": Vector3(2.3, 0.90, 1.12),
			"post_hx": 1.38, "post_hz": 1.08, "cat": "shop_awning",
		},
		{
			"id": "plaza_stall_conical_nw", "asset": "r22_plaza_stall_conical",
			"pos": Vector3(-15.5, 24.0, -9.8), "yaw": 22.0,
			"counter_offset": Vector3(0.0, 0.0, -0.15), "counter_size": Vector3(1.95, 0.88, 1.15),
			"post_hx": 1.32, "post_hz": 1.32, "cat": "decor_tent",
		},
		{
			"id": "plaza_stall_conical_ne", "asset": "r22_plaza_stall_conical",
			"pos": Vector3(13.8, 24.0, -12.2), "yaw": -28.0,
			"counter_offset": Vector3(0.0, 0.0, -0.15), "counter_size": Vector3(1.95, 0.88, 1.15),
			"post_hx": 1.32, "post_hz": 1.32, "cat": "decor_tent",
		},
		{
			"id": "plaza_stall_conical_se", "asset": "r22_plaza_stall_conical",
			"pos": Vector3(8.2, 24.0, 6.2), "yaw": -155.0,
			"counter_offset": Vector3(0.0, 0.0, -0.15), "counter_size": Vector3(1.95, 0.88, 1.15),
			"post_hx": 1.32, "post_hz": 1.32, "cat": "decor_tent",
		},
	]
	for st_def in r22_stalls:
		var sid := str(st_def["id"])
		var aid := str(st_def["asset"])
		var spos := _ground_on_sup(st_def["pos"] as Vector3)
		var syaw := float(st_def["yaw"])
		var res := _place_route_b_plaza_prop(aid, "Stall_%s" % sid, spos, syaw, _market_root, true)
		var b := Basis(Vector3.UP, deg_to_rad(syaw))
		var post_hx := float(st_def["post_hx"])
		var post_hz := float(st_def["post_hz"])
		for sx in [-post_hx, post_hx]:
			for sz in [-post_hz, post_hz]:
				prop_collider_specs.append({
					"id": "%s_Post_%.1f_%.1f" % [sid, sx, sz],
					"tier": "+24m",
					"shape": "cylinder",
					"radius": 0.09,
					"height": 2.40,
					"pos": spos + b * Vector3(sx, 1.20, sz),
					"yaw": syaw,
					"register_entity": true,
				})
		var c_off := st_def["counter_offset"] as Vector3
		var c_sz := st_def["counter_size"] as Vector3
		var c_spec := {
			"id": "%s_Counter" % sid,
			"tier": "+24m",
			"shape": "box",
			"pos": spos + b * Vector3(c_off.x, c_sz.y * 0.5, c_off.z),
			"size": c_sz,
			"yaw": syaw,
		}
		var stall_meshes := res.get("meshes", []) as Array[MeshInstance3D]
		if not stall_meshes.is_empty():
			c_spec["occluder_meshes"] = stall_meshes
		prop_collider_specs.append(c_spec)
		audit_items.append({
			"id": sid,
			"category": str(st_def["cat"]),
			"tier": "+24m",
			"pos": spos,
			"size": Vector3(post_hx * 2.0, 2.8, post_hz * 2.0),
			"yaw": syaw,
			"sample_mode": "corners_and_center",
			"allow_water": false,
		})

	# 2. 10 Route B Barrel/Crate/Flour-Sack Clusters on +24m
	var barrel_crates: Array[Array] = [
		[Vector3(-18.6, 24.0, 4.8), 18.0],
		[Vector3(-19.2, 24.0, -4.2), 82.0],
		[Vector3(-19.5, 24.0, -9.8), 28.0],
		[Vector3(-2.4, 24.0, -28.0), 14.0],
		[Vector3(8.6, 24.0, -21.2), -12.0],
		[Vector3(5.8, 24.0, -21.8), 10.0],
		[Vector3(17.2, 24.0, -16.8), -24.0],
		[Vector3(18.0, 24.0, -3.5), -82.0],
		[Vector3(14.2, 24.0, 8.6), -28.0],
		[Vector3(28.8, 24.0, -16.8), -72.0],
	]
	for bi in range(barrel_crates.size()):
		var bc := barrel_crates[bi] as Array
		var bp := _ground_on_sup(bc[0] as Vector3)
		var byaw := float(bc[1])
		_place_route_b_plaza_prop("r22_plaza_barrel_crate_a", "PlazaBarrelCrate_%d" % bi, bp, byaw, _market_root, false)
		prop_collider_specs.append({"id": "PlazaBarrelCrate_%d" % bi, "tier": "+24m", "shape": "box", "pos": bp + Vector3(0.0, 0.47, 0.0), "size": Vector3(1.60, 0.94, 1.56), "yaw": byaw})
		audit_items.append({"id": "plaza_barrel_crate_%d" % bi, "category": "crate_barrel", "tier": "+24m", "pos": bp, "size": Vector3(1.56, 0.94, 1.56), "yaw": byaw, "sample_mode": "center", "allow_water": false})

	# 3. 3 Route B Merchant Cargo Carts on +24m
	var cargo_carts: Array[Array] = [
		[Vector3(-11.2, 24.0, 1.8), 38.0],
		[Vector3(11.8, 24.0, -4.6), -65.0],
		[Vector3(2.2, 24.0, 8.8), 165.0],
	]
	for ci in range(cargo_carts.size()):
		var cc := cargo_carts[ci] as Array
		var cp := _ground_on_sup(cc[0] as Vector3)
		var cyaw := float(cc[1])
		_place_route_b_plaza_prop("r22_plaza_cargo_cart", "PlazaCargoCart_%d" % ci, cp, cyaw, _market_root, false)
		prop_collider_specs.append({"id": "PlazaCargoCart_%d" % ci, "tier": "+24m", "shape": "box", "pos": cp + Vector3(0.0, 0.65, 0.0), "size": Vector3(2.20, 1.30, 1.28), "yaw": cyaw})
		audit_items.append({"id": "plaza_cargo_cart_%d" % ci, "category": "cargo_cart", "tier": "+24m", "pos": cp, "size": Vector3(2.20, 1.30, 1.28), "yaw": cyaw, "sample_mode": "center", "allow_water": false})

	# 4. 8 Route B Carved Stone Flowerbeds (4 fountain middle ring + 4 west/south balustrade rim)
	var flowerbeds: Array[Array] = [
		[Vector3(-5.6, 24.0, -9.2), 45.0],
		[Vector3(5.6, 24.0, -9.2), -45.0],
		[Vector3(-7.6, 24.0, -1.2), 75.0],
		[Vector3(5.8, 24.0, 1.2), 45.0],
		[Vector3(-19.8, 24.0, -1.5), 90.0],
		[Vector3(-19.8, 24.0, -12.8), 90.0],
		[Vector3(-19.6, 24.0, -23.5), 88.0],
		[Vector3(-10.5, 24.0, 10.8), 0.0],
	]
	for fi in range(flowerbeds.size()):
		var fb := flowerbeds[fi] as Array
		var fp := _ground_on_sup(fb[0] as Vector3)
		var fyaw := float(fb[1])
		_place_route_b_plaza_prop("r22_plaza_stone_flowerbed", "PlazaStoneFlowerbed_%d" % fi, fp, fyaw, _market_root, false)
		prop_collider_specs.append({"id": "PlazaStoneFlowerbed_%d" % fi, "tier": "+24m", "shape": "box", "pos": fp + Vector3(0.0, 0.46, 0.0), "size": Vector3(2.00, 0.92, 1.66), "yaw": fyaw})
		audit_items.append({"id": "plaza_flowerbed_%d" % fi, "category": "flowerbed", "tier": "+24m", "pos": fp, "size": Vector3(1.96, 0.92, 1.62), "yaw": fyaw, "sample_mode": "center", "allow_water": false})

	# 5. 6 Route B Carved Oak Park Benches on +24m (all oriented toward central plaza / fountain)
	var r22_benches: Array[Array] = [
		[Vector3(-19.9, 24.0, 2.0), 90.0],
		[Vector3(-19.6, 24.0, -6.8), 90.0],
		[Vector3(5.8, 24.0, -14.8), 0.0],
		[Vector3(-6.0, 24.0, -6.4), -35.0],
		[Vector3(0.0, 24.0, 10.8), 180.0],
		[Vector3(12.8, 24.0, 10.8), 180.0],
	]
	for bki in range(r22_benches.size()):
		var bk := r22_benches[bki] as Array
		var bp := _ground_on_sup(bk[0] as Vector3)
		var byaw := float(bk[1])
		_place_route_b_plaza_prop("r22_plaza_park_bench", "PlazaParkBench_%d" % bki, bp, byaw, _market_root, false)
		prop_collider_specs.append({"id": "PlazaParkBench_%d" % bki, "tier": "+24m", "shape": "box", "pos": bp + Vector3(0.0, 0.45, 0.0), "size": Vector3(1.82, 0.90, 0.78), "yaw": byaw})
		audit_items.append({"id": "plaza_park_bench_%d" % bki, "category": "bench", "tier": "+24m", "pos": bp, "size": Vector3(1.82, 0.90, 0.78), "yaw": byaw, "sample_mode": "center", "allow_water": false})

	# 6. 2 Route B Town Notice Boards near South & North Plaza Entrances
	var notice_boards: Array[Array] = [
		[Vector3(-16.2, 24.0, 11.0), -35.0],
		[Vector3(19.6, 24.0, -20.4), -40.0],
	]
	for ni in range(notice_boards.size()):
		var nb := notice_boards[ni] as Array
		var np := _ground_on_sup(nb[0] as Vector3)
		var nyaw := float(nb[1])
		_place_route_b_plaza_prop("r22_plaza_notice_board", "PlazaNoticeBoard_%d" % ni, np, nyaw, _market_root, false)
		prop_collider_specs.append({"id": "PlazaNoticeBoard_%d" % ni, "tier": "+24m", "shape": "box", "pos": np + Vector3(0.0, 1.15, 0.0), "size": Vector3(1.82, 2.30, 0.74), "yaw": nyaw})
		audit_items.append({"id": "plaza_notice_board_%d" % ni, "category": "notice_board", "tier": "+24m", "pos": np, "size": Vector3(1.82, 2.30, 0.74), "yaw": nyaw, "sample_mode": "center", "allow_water": false})

	# Preserve +34m / +46m legacy upper-tier flower barrels & benches untouched
	var upper_flower_barrels: Array[Vector3] = [
		Vector3(21.2, 34.0, -37.2), Vector3(29.8, 34.0, -36.5),
	]
	for ufi in range(upper_flower_barrels.size()):
		var grounded := _ground_on_sup(upper_flower_barrels[ufi])
		H.place_prop_glb(GLB_BARREL_FLOWERS, "UpperFlowerBarrel34_%d" % ufi, grounded, float(ufi) * 35.0, 1.0, _market_root, true)
		prop_collider_specs.append({"id": "UpperFlowerBarrel34_%d" % ufi, "tier": "+34m", "shape": "cylinder", "radius": 0.42, "height": 0.90, "pos": grounded + Vector3(0.0, 0.45, 0.0), "yaw": 0.0})
		audit_items.append({"id": "upper_flower_barrel34_%d" % ufi, "category": "flower_barrel", "tier": "+34m", "pos": grounded, "size": Vector3(0.8, 0.9, 0.8), "yaw": 0.0, "sample_mode": "center", "allow_water": false})

	var upper_benches: Array[Array] = [
		[Vector3(17.2, 34.0, -40.5), 90.0, "+34m"],
		[Vector3(13.5, 46.0, -52.5), -90.0, "+46m"],
	]
	for ubi in range(upper_benches.size()):
		var bs := upper_benches[ubi] as Array
		var bp := bs[0] as Vector3
		var byaw := float(bs[1])
		var btier := str(bs[2])
		H.place_prop_glb(GLB_BENCH, "R21UpperBench_%d" % ubi, bp, byaw, 1.0, _market_root, true)
		prop_collider_specs.append({"id": "R21UpperBench_%d" % ubi, "tier": btier, "shape": "box", "pos": bp + Vector3(0.0, 0.35, 0.0), "size": Vector3(1.6, 0.70, 0.70), "yaw": byaw})
		audit_items.append({"id": "upper_bench_%d" % ubi, "category": "bench", "tier": btier, "pos": bp, "size": Vector3(1.6, 0.70, 0.70), "yaw": byaw, "sample_mode": "center", "allow_water": false})


func _build_fountain_paving_rings() -> void:
	var ft: Dictionary = (_spec.get("landmarks", {}) as Dictionary).get("fountain", {}) as Dictionary
	var fc := Vector3(float(ft.get("x", 0.0)), float(ft.get("y", 24.0)), float(ft.get("z", -4.0)))
	var col_ring_a := Color("#D8CCB8")
	var col_ring_b := Color("#9E8E76")
	var col_accent := Color("#B87A56")

	# Inner concentric stone curb ring (radius 3.25m, top at y+0.032 -> >= 0.020m clear of cobble y=24.0!)
	var n_inner := 16
	for i in range(n_inner):
		var a := float(i) / float(n_inner) * TAU
		var yaw := rad_to_deg(-a) + 90.0
		var pos := Vector3(fc.x + cos(a) * 3.25, fc.y + 0.011, fc.z + sin(a) * 3.25)
		H._add_box_local(_st_plaza_static, Vector3(1.08, 0.042, 0.42), pos, yaw, col_ring_a if i % 2 == 0 else col_ring_b)

	# Outer concentric stone paving band (radius 5.45m, top at y+0.024 -> zero Z-fighting!)
	var n_outer := 24
	for j in range(n_outer):
		var a := float(j) / float(n_outer) * TAU + PI / float(n_outer)
		var yaw := rad_to_deg(-a) + 90.0
		var pos := Vector3(fc.x + cos(a) * 5.45, fc.y + 0.007, fc.z + sin(a) * 5.45)
		H._add_box_local(_st_plaza_static, Vector3(1.22, 0.034, 0.46), pos, yaw, col_ring_b if j % 3 == 0 else col_ring_a)

	# 4 Cardinal radial stone bands between inner & outer rings (3.65m..5.05m)
	for k in range(4):
		var a := float(k) * PI * 0.5
		var yaw := rad_to_deg(-a)
		for step_i in range(2):
			var r := 3.92 + float(step_i) * 0.72
			var pos := Vector3(fc.x + cos(a) * r, fc.y + 0.009, fc.z + sin(a) * r)
			H._add_box_local(_st_plaza_static, Vector3(0.56, 0.036, 0.56), pos, yaw, col_accent if step_i == 0 else col_ring_a)


func _build_plaza_trees_lamps_and_pennants() -> void:
	# Grounded Oak Trees on outer terraces/planters (zero floating)
	var oaks: Array[Array] = [
		[Vector3(-19.4, 24.0, -29.0), 22.0, 1.05, "+24m"],
		[Vector3(28.4, 24.0, -28.6), -35.0, 1.05, "+24m"],
		[Vector3(36.5, 34.0, -48.5), 18.0, 1.12, "+34m"],
		[Vector3(17.5, 34.0, -50.5), -20.0, 1.05, "+34m"],
	]
	for oi in range(oaks.size()):
		var od := oaks[oi] as Array
		var gp := _ground_on_sup(od[0] as Vector3)
		H.place_prop_glb(GLB_OAK_TREE, "R21Oak_%d" % oi, gp, float(od[1]), float(od[2]), _market_root, true, 0.06)
		prop_collider_specs.append({"id": "R21Oak_%d" % oi, "tier": str(od[3]), "shape": "cylinder", "radius": 0.46, "height": 5.2, "pos": gp + Vector3(0.0, 2.2, 0.0), "yaw": 0.0})
		audit_items.append({"id": "oak_%d" % oi, "category": "tree", "tier": str(od[3]), "pos": gp, "size": Vector3(1.0, 4.5, 1.0), "yaw": 0.0, "sample_mode": "center", "allow_water": false})

	# 14 Warm Street Lamps on +24m (6 along West balustrade + 8 around plaza/east street) + 3 upper tier
	var lamps: Array[Array] = [
		# West Balustrade 6 Lamps
		[Vector3(-20.4, 24.0, 9.5), "+24m", true],
		[Vector3(-20.2, 24.0, 4.2), "+24m", false],
		[Vector3(-19.9, 24.0, -3.8), "+24m", true],
		[Vector3(-19.9, 24.0, -8.5), "+24m", false],
		[Vector3(-19.8, 24.0, -13.8), "+24m", true],
		[Vector3(-19.6, 24.0, -22.0), "+24m", false],
		# Plaza & East Street 8 Lamps
		[Vector3(-1.4, 24.0, -13.6), "+24m", true],
		[Vector3(5.8, 24.0, -19.5), "+24m", false],
		[Vector3(17.8, 24.0, -15.5), "+24m", true],
		[Vector3(18.0, 24.0, -7.2), "+24m", false],
		[Vector3(17.8, 24.0, -1.5), "+24m", true],
		[Vector3(26.5, 24.0, 8.8), "+24m", false],
		[Vector3(-13.5, 24.0, 11.0), "+24m", true],
		[Vector3(11.5, 24.0, 11.0), "+24m", false],
		# +34m & +46m
		[Vector3(19.5, 34.0, -34.5), "+34m", true],
		[Vector3(34.5, 34.0, -34.5), "+34m", false],
		[Vector3(15.8, 46.0, -49.0), "+46m", true],
	]
	for li in range(lamps.size()):
		var ld := lamps[li] as Array
		var lp := ld[0] as Vector3
		H.add_wooden_pole_lantern(_st_wood, _st_lamp_outer, _st_lamp_core, _lamps_root, lp, str(ld[1]), "UpperLamp_%d" % li, bool(ld[2]), prop_collider_specs, audit_items)

	# 2 Tall Timber Festoon Banner Posts on West Rim anchoring West pennant ropes directly onto tent peaks (zero floating bars!)
	var festoon_posts: Array[Array] = [
		[Vector3(-19.5, 24.0, -12.0), 3.30],
		[Vector3(-19.5, 24.0, 8.8), 3.20],
	]
	for fpi in range(festoon_posts.size()):
		var fspec := festoon_posts[fpi] as Array
		var fp := _ground_on_sup(fspec[0] as Vector3)
		var fh := float(fspec[1])
		H._add_box(_st_plaza_static, Vector3(0.42, 0.24, 0.42), fp + Vector3(0.0, 0.12, 0.0), 0.0, Color("#B4A690"))
		H._add_box(_st_wood, Vector3(0.18, fh, 0.18), fp + Vector3(0.0, 0.24 + fh * 0.5, 0.0), 0.0, Color("#56381F"))
		H._add_box(_st_market, Vector3(0.24, 0.24, 0.24), fp + Vector3(0.0, 0.24 + fh + 0.08, 0.0), 0.0, Color("#D8A642"))
		prop_collider_specs.append({"id": "PlazaFestoonPost_%d" % fpi, "tier": "+24m", "shape": "cylinder", "radius": 0.16, "height": fh + 0.4, "pos": fp + Vector3(0.0, (fh + 0.4) * 0.5, 0.0), "yaw": 0.0})

	# 7 High-Hung Festive Pennant Ropes with curved catenary cords & triangular pennants (named Pennant_Plaza_*)
	# Adjusted anchors around expanded Grand Tavern (b_grand_tavern_r24), H01, H03 & H06 eaves so zero ropes cross balconies!
	var ropes: Array[Array] = [
		[Vector3(-0.2, 31.0, -18.9), Vector3(0.7, 28.2, -23.6)],
		[Vector3(7.0, 28.2, -24.2), Vector3(10.5, 28.2, -23.0)],
		[Vector3(16.9, 28.2, -21.9), Vector3(21.0, 28.2, -23.2)],
		[Vector3(21.4, 28.2, -21.5), Vector3(20.6, 29.2, -14.8)],
		[Vector3(21.4, 29.2, -8.8), Vector3(21.2, 28.2, 2.0)],
		[Vector3(-19.5, 27.45, -12.0), Vector3(-15.5, 27.32, -9.8)],
		[Vector3(-19.5, 27.35, 8.8), Vector3(-14.8, 27.14, 7.5)],
	]
	for ri in range(ropes.size()):
		var rp := ropes[ri] as Array
		_build_single_festive_rope("Pennant_Plaza_%d" % ri, rp[0] as Vector3, rp[1] as Vector3, ri, false)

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


# ---------------------------------------------------------------------------
# Route A Architectural Facade Details on Bare Sandstone Retaining Walls
# ---------------------------------------------------------------------------
func _build_retaining_wall_facades() -> void:
	var st_fac := H.begin_st()
	var st_glow := H.begin_st()

	# A. Grand +34m Chapel Bastion Retaining Wall (X in [14.0, 40.45], Z = -33.0, Y = 24.0..34.0)
	#    + Stair_29m_34m south masonry face (X in [32.0, 40.5], Z = -29.74, Y = 24.0..28.8)
	#    + ChapelSE_ArrivalApron34m south face (X in [40.45, 42.4], Z = -29.40, Y = 24.0..33.8)
	#    Zero doors placed behind balustrades, zero floating elements in empty air!
	for px34 in [16.0, 20.6, 24.8, 29.2, 34.4, 39.2]:
		_add_wall_buttress_pier(st_fac, Vector3(float(px34), 24.08, -33.22), 9.5)
	for px29 in [32.8, 36.8, 40.1]:
		_add_wall_buttress_pier(st_fac, Vector3(float(px29), 24.08, -29.74), 4.7)
	_add_wall_buttress_pier(st_fac, Vector3(42.1, 24.08, -29.40), 9.7)

	# Horizontal dressed limestone belt-course moldings (recessed behind buttress faces so zero Z-fighting)
	H._add_box(st_fac, Vector3(26.2, 0.34, 0.24), Vector3(27.2, 28.60, -33.14), 0.0, Color("#C8BBA5"))
	H._add_box(st_fac, Vector3(26.2, 0.30, 0.26), Vector3(27.2, 31.85, -33.14), 0.0, Color("#D6C9B2"))
	H._add_box(st_fac, Vector3(8.2, 0.30, 0.24), Vector3(36.2, 28.68, -29.68), 0.0, Color("#C8BBA5"))

	# Recessed blind stone masonry arch ribs along +34m retaining wall bays (Y >= 25.6, strictly clear of balustrades)
	for arch_x in [18.2, 22.8, 27.0]:
		_add_wall_blind_arch(st_fac, st_glow, Vector3(float(arch_x), 25.60, -33.24), true)

	# 2. 8 Glowing Diamond-Lattice Shuttered Upper Windows with Overflowing Flower-Boxes (clear of +29m balustrade posts)
	_add_wall_shuttered_window(st_fac, st_glow, Vector3(34.8, 26.65, -29.74), true)
	_add_wall_shuttered_window(st_fac, st_glow, Vector3(38.5, 26.65, -29.74), true)
	_add_wall_shuttered_window(st_fac, st_glow, Vector3(41.3, 26.75, -29.40), true)
	_add_wall_shuttered_window(st_fac, st_glow, Vector3(41.3, 30.55, -29.40), true)
	_add_wall_shuttered_window(st_fac, st_glow, Vector3(18.2, 30.95, -33.22), true)
	_add_wall_shuttered_window(st_fac, st_glow, Vector3(22.8, 30.95, -33.22), true)
	_add_wall_shuttered_window(st_fac, st_glow, Vector3(27.0, 30.95, -33.22), true)
	_add_wall_shuttered_window(st_fac, st_glow, Vector3(34.4, 30.95, -33.22), true)

	# 3. Windbell Town Vertical Hanging Banners & Wrought-Iron Wall Lanterns (cleanly above +29m rail at Y=30.16)
	_add_wall_vertical_banner(st_fac, Vector3(20.6, 32.45, -33.04), Color("#C73B35"), Color("#E6B84C"))
	_add_wall_vertical_banner(st_fac, Vector3(24.8, 32.45, -33.04), Color("#2D7A8E"), Color("#E6B84C"))
	_add_wall_vertical_banner(st_fac, Vector3(29.2, 32.45, -33.04), Color("#C73B35"), Color("#E6B84C"))
	_add_wall_hanging_sign(st_fac, st_glow, Vector3(33.4, 27.15, -29.74), Color("#C94A32"), Color("#E6B84C"))
	_add_wall_hanging_sign(st_fac, st_glow, Vector3(18.2, 28.05, -33.22), Color("#2D6E96"), Color("#F2C956"))

	# 4. Lush Leafy Cascading Voxel Ivy hanging cleanly from +34m parapet & +29m cornices (zero balustrade overlap)
	var ivy_spots: Array[Array] = [
		[Vector3(32.5, 29.0, -29.66), 3.4],
		[Vector3(36.7, 29.0, -29.66), 3.0],
		[Vector3(39.7, 30.2, -29.66), 3.6],
		[Vector3(40.7, 33.8, -29.32), 4.6],
		[Vector3(42.0, 33.8, -29.32), 4.2],
		[Vector3(16.6, 33.8, -33.16), 4.6],
		[Vector3(19.4, 33.8, -33.16), 3.5],
		[Vector3(21.6, 33.8, -33.16), 4.1],
		[Vector3(23.8, 33.8, -33.16), 3.55],
		[Vector3(26.1, 33.8, -33.16), 4.2],
		[Vector3(28.2, 33.8, -33.16), 3.1],
		[Vector3(30.6, 33.8, -33.16), 3.0],
	]
	for iv in ivy_spots:
		_add_wall_cascading_ivy(st_fac, iv[0] as Vector3, float(iv[1]))

	# 5. Stone plinth ledge under NE retaining wall (X in [31.22, 42.4], Z in [-29.95, -27.35], Y=22.0..24.0)
	#    Grounds buttresses, stone flower planters & barrel clusters cleanly at Y=24.0 (0.00m floating gap)
	var plinth_c := Vector3(36.81, 23.00, -28.65)
	var plinth_sz := Vector3(11.18, 2.00, 2.60)
	H._add_box(_st_plaza_static, plinth_sz, plinth_c, 0.0, Color("#988A76"))
	_sup.add_box("NEAlleyWallPlinth24m", plinth_c, plinth_sz, 0.0)
	solid_box_specs.append({"id": "NEAlleyWallPlinth24m", "tier": "+24m", "shape": "box", "pos": plinth_c, "size": plinth_sz, "yaw": 0.0, "register_entity": false})

	for fpx in [34.4, 39.0]:
		_add_wall_stone_planter(st_fac, Vector3(float(fpx), 24.0, -28.75))

	var wall_barrels: Array[Vector3] = [
		Vector3(36.4, 24.0, -28.55),
	]
	for wbi in range(wall_barrels.size()):
		var wbp := _ground_on_sup(wall_barrels[wbi])
		_place_route_b_plaza_prop("r22_plaza_barrel_crate_a", "AlleyWallBarrel_%d" % wbi, wbp, 8.0 * float(wbi + 1), _wall_facades_root, false)

	H.commit_st(st_fac, "R22RetainingWallFacadesMesh", _wall_facades_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	H.commit_st(st_glow, "R22RetainingWallWarmGlowMesh", _wall_facades_root, _flame_outer_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)

	# 6. 2 High-Strung Festive Pennant Ropes anchored solidly to houses/piers across NE Alley (Y >= 27.6m)
	_build_single_festive_rope("FestiveRope_Alley_0", Vector3(26.8, 28.0, -21.2), Vector3(32.6, 28.4, -29.6), 3, false)
	_build_single_festive_rope("FestiveRope_Alley_1", Vector3(22.6, 27.8, -24.2), Vector3(19.0, 28.4, -32.8), 5, false)


func _add_wall_buttress_pier(st: SurfaceTool, base_pos: Vector3, height_m: float) -> void:
	# Buried 0.12m behind wall_z, sunk 0.04m below base_pos.y -> zero coplanar Z-fighting
	var z_mid := base_pos.z + 0.12
	H._add_box(st, Vector3(0.76, 0.58, 0.48), Vector3(base_pos.x, base_pos.y + 0.25, z_mid), 0.0, Color("#8E806C"))
	var shaft_h := maxf(0.8, height_m - 0.78)
	H._add_box(st, Vector3(0.62, shaft_h, 0.38), Vector3(base_pos.x, base_pos.y + 0.56 + shaft_h * 0.5, z_mid - 0.03), 0.0, Color("#9F917C"))
	H._add_box(st, Vector3(0.72, 0.20, 0.46), Vector3(base_pos.x, base_pos.y + height_m - 0.10, z_mid), 0.0, Color("#C4B6A0"))


func _add_wall_arched_door(st: SurfaceTool, st_glow: SurfaceTool, base_pos: Vector3, door_id: String, with_lamp: bool) -> void:
	# Non-overlapping stone arch surround + recessed oak door leaf + overhead iron lantern -> zero Z-fighting
	var dw := 1.48
	var dh := 2.24
	var cz := base_pos.z + 0.09
	H._add_box(st, Vector3(dw + 0.52, 0.20, 0.36), Vector3(base_pos.x, base_pos.y + 0.06, cz + 0.04), 0.0, Color("#968874"))
	H._add_box(st, Vector3(0.28, dh - 0.22, 0.34), Vector3(base_pos.x - dw * 0.5 - 0.12, base_pos.y + 0.17 + (dh - 0.22) * 0.5, cz + 0.04), 0.0, Color("#AA9C87"))
	H._add_box(st, Vector3(0.28, dh - 0.22, 0.34), Vector3(base_pos.x + dw * 0.5 + 0.12, base_pos.y + 0.17 + (dh - 0.22) * 0.5, cz + 0.04), 0.0, Color("#AA9C87"))
	H._add_box(st, Vector3(dw + 0.56, 0.34, 0.38), Vector3(base_pos.x, base_pos.y + dh + 0.14, cz + 0.05), 0.0, Color("#BFB19C"))
	H._add_box(st, Vector3(0.32, 0.50, 0.42), Vector3(base_pos.x, base_pos.y + dh + 0.18, cz + 0.09), 0.0, Color("#D2C4AE"))
	# Recessed oak plank door + iron strap hinges + brass handle
	H._add_box(st, Vector3(dw - 0.04, dh - 0.22, 0.18), Vector3(base_pos.x, base_pos.y + 0.17 + (dh - 0.22) * 0.5, base_pos.z + 0.04), 0.0, Color("#6D4426"))
	for hy in [0.68, 1.56]:
		H._add_box(st, Vector3(dw - 0.20, 0.10, 0.06), Vector3(base_pos.x, base_pos.y + hy, base_pos.z + 0.16), 0.0, Color("#2E3238"))
	H._add_box(st, Vector3(0.12, 0.22, 0.08), Vector3(base_pos.x + 0.34, base_pos.y + 1.06, base_pos.z + 0.18), 0.0, Color("#D8A642"))
	if with_lamp:
		var lp := Vector3(base_pos.x, base_pos.y + dh + 0.68, base_pos.z + 0.28)
		H._add_box(st, Vector3(0.12, 0.12, 0.38), lp - Vector3(0.0, 0.0, 0.10), 0.0, Color("#2E3238"))
		H._add_box(st_glow, Vector3(0.22, 0.26, 0.22), lp - Vector3(0.0, 0.20, -0.06), 0.0, Color("#FFA834"))
		var lt := OmniLight3D.new()
		lt.name = "WallLantern_%s" % door_id
		lt.position = lp + Vector3(0.0, -0.20, 0.24)
		lt.light_color = Color("#FFAA3C")
		lt.light_energy = 1.40
		lt.omni_range = 6.2
		lt.omni_attenuation = 1.45
		lt.shadow_enabled = false
		_wall_facades_root.add_child(lt)


func _add_wall_shuttered_window(st: SurfaceTool, st_glow: SurfaceTool, center_pos: Vector3, with_flowerbox: bool) -> void:
	var ww := 1.16
	var wh := 1.24
	# Oak frame proud of wall face (no overlapping back planes)
	H._add_box(st, Vector3(ww + 0.24, 0.14, 0.26), Vector3(center_pos.x, center_pos.y + wh * 0.5 + 0.08, center_pos.z + 0.08), 0.0, Color("#56361E"))
	H._add_box(st, Vector3(ww + 0.34, 0.14, 0.32), Vector3(center_pos.x, center_pos.y - wh * 0.5 - 0.08, center_pos.z + 0.11), 0.0, Color("#6E4626"))
	H._add_box(st, Vector3(0.12, wh - 0.04, 0.22), Vector3(center_pos.x - ww * 0.5 - 0.06, center_pos.y, center_pos.z + 0.06), 0.0, Color("#56361E"))
	H._add_box(st, Vector3(0.12, wh - 0.04, 0.22), Vector3(center_pos.x + ww * 0.5 + 0.06, center_pos.y, center_pos.z + 0.06), 0.0, Color("#56361E"))
	# Warm glowing diamond-lattice pane (vertical vs horizontal bars stepped in Z to avoid coplanar overlap)
	H._add_box(st_glow, Vector3(ww - 0.08, wh - 0.08, 0.08), Vector3(center_pos.x, center_pos.y, center_pos.z + 0.04), 0.0, Color("#FFB838"))
	H._add_box(st, Vector3(0.06, wh - 0.08, 0.14), Vector3(center_pos.x, center_pos.y, center_pos.z + 0.09), 0.0, Color("#2E3238"))
	H._add_box(st, Vector3(ww - 0.08, 0.06, 0.10), Vector3(center_pos.x, center_pos.y, center_pos.z + 0.09), 0.0, Color("#2E3238"))
	# Open wooden shutters flanking window
	for sgn in [-1.0, 1.0]:
		H._add_box(st, Vector3(0.36, wh - 0.04, 0.10), Vector3(center_pos.x + sgn * (ww * 0.5 + 0.34), center_pos.y, center_pos.z + 0.08), 0.0, Color("#4D7652"))
	if with_flowerbox:
		var fpos := Vector3(center_pos.x, center_pos.y - wh * 0.5 - 0.26, center_pos.z + 0.24)
		H._add_box(st, Vector3(ww + 0.16, 0.22, 0.28), fpos, 0.0, Color("#7A4E2D"))
		H._add_box(st, Vector3(ww + 0.08, 0.12, 0.24), fpos + Vector3(0.0, 0.15, 0.0), 0.0, Color("#4A8638"))
		for fl_i in range(3):
			var fx := fpos.x + (float(fl_i) - 1.0) * 0.36
			var fc := Color("#E24B3B") if fl_i == 1 else Color("#F2C844")
			H._add_box(st, Vector3(0.18, 0.14, 0.18), Vector3(fx, fpos.y + 0.35, fpos.z + 0.02), 0.0, fc)


func _add_wall_hanging_sign(st: SurfaceTool, st_glow: SurfaceTool, pos: Vector3, board_col: Color, trim_col: Color) -> void:
	H._add_box(st, Vector3(0.10, 0.10, 0.88), Vector3(pos.x, pos.y + 0.42, pos.z + 0.36), 0.0, Color("#2E3238"))
	H._add_box(st, Vector3(0.92, 0.62, 0.10), Vector3(pos.x, pos.y, pos.z + 0.52), 0.0, board_col)
	H._add_box(st, Vector3(0.54, 0.36, 0.12), Vector3(pos.x, pos.y, pos.z + 0.54), 0.0, trim_col)
	H._add_box(st_glow, Vector3(0.16, 0.20, 0.16), Vector3(pos.x, pos.y + 0.24, pos.z + 0.72), 0.0, Color("#FFBA42"))


func _add_wall_blind_arch(st: SurfaceTool, st_glow: SurfaceTool, base_pos: Vector3, with_lamp: bool) -> void:
	var aw := 1.90
	var ah := 2.40
	var cz := base_pos.z + 0.11
	H._add_box(st, Vector3(aw + 0.56, 0.20, 0.36), Vector3(base_pos.x, base_pos.y + 0.06, cz + 0.04), 0.0, Color("#968874"))
	H._add_box(st, Vector3(0.32, ah - 0.18, 0.34), Vector3(base_pos.x - aw * 0.5 - 0.14, base_pos.y + 0.16 + (ah - 0.18) * 0.5, cz + 0.04), 0.0, Color("#B2A48E"))
	H._add_box(st, Vector3(0.32, ah - 0.18, 0.34), Vector3(base_pos.x + aw * 0.5 + 0.14, base_pos.y + 0.16 + (ah - 0.18) * 0.5, cz + 0.04), 0.0, Color("#B2A48E"))
	H._add_box(st, Vector3(aw + 0.62, 0.34, 0.38), Vector3(base_pos.x, base_pos.y + ah + 0.14, cz + 0.05), 0.0, Color("#C6B8A2"))
	H._add_box(st, Vector3(0.34, 0.50, 0.42), Vector3(base_pos.x, base_pos.y + ah + 0.18, cz + 0.09), 0.0, Color("#D6C8B2"))
	H._add_box(st, Vector3(aw - 0.06, ah - 0.22, 0.16), Vector3(base_pos.x, base_pos.y + 0.16 + (ah - 0.22) * 0.5, base_pos.z + 0.05), 0.0, Color("#7A6C5B"))
	if with_lamp:
		var lp := Vector3(base_pos.x, base_pos.y + ah + 0.56, base_pos.z + 0.30)
		H._add_box(st, Vector3(0.10, 0.10, 0.38), lp - Vector3(0.0, 0.0, 0.10), 0.0, Color("#2E3238"))
		H._add_box(st_glow, Vector3(0.20, 0.24, 0.20), lp - Vector3(0.0, 0.18, -0.06), 0.0, Color("#FFA834"))


func _add_wall_vertical_banner(st: SurfaceTool, top_pos: Vector3, cloth_col: Color, trim_col: Color) -> void:
	H._add_box(st, Vector3(1.12, 0.08, 0.28), top_pos, 0.0, Color("#3B2B1E"))
	H._add_box(st, Vector3(0.90, 1.85, 0.08), top_pos + Vector3(0.0, -0.96, 0.08), 0.0, cloth_col)
	H._add_box(st, Vector3(0.56, 0.42, 0.10), top_pos + Vector3(0.0, -0.78, 0.10), 0.0, trim_col)
	H._add_box(st, Vector3(0.46, 0.38, 0.08), top_pos + Vector3(0.0, -2.02, 0.08), 0.0, cloth_col)
	H._add_box(st, Vector3(0.84, 0.08, 0.10), top_pos + Vector3(0.0, -1.85, 0.10), 0.0, trim_col)


func _add_wall_stone_planter(st: SurfaceTool, base_pos: Vector3) -> void:
	H._add_box(st, Vector3(2.20, 0.62, 0.92), base_pos + Vector3(0.0, 0.27, 0.0), 0.0, Color("#A89A84"))
	H._add_box(st, Vector3(2.32, 0.12, 1.02), base_pos + Vector3(0.0, 0.62, 0.0), 0.0, Color("#C6B8A2"))
	H._add_box(st, Vector3(1.98, 0.14, 0.74), base_pos + Vector3(0.0, 0.72, 0.0), 0.0, Color("#4D8838"))
	var b_cols: Array[Color] = [Color("#DF6E7E"), Color("#F2C444"), Color("#DF738A"), Color("#E68A3E")]
	for bi in range(5):
		var bx := base_pos.x + (float(bi) - 2.0) * 0.40
		H._add_box(st, Vector3(0.24, 0.22, 0.24), Vector3(bx, base_pos.y + 0.88, base_pos.z + (0.10 if bi % 2 == 0 else -0.08)), 0.0, Color("#3E7630"))
		H._add_box(st, Vector3(0.16, 0.16, 0.16), Vector3(bx, base_pos.y + 1.00, base_pos.z + (0.10 if bi % 2 == 0 else -0.08)), 0.0, b_cols[bi % b_cols.size()])


func _add_wall_cascading_ivy(st: SurfaceTool, top_pos: Vector3, drop_h: float) -> void:
	# Continuous overlapping lush green voxel leaf clusters cleanly proud of belt courses (zero coplanar Z-fighting!)
	var segs := maxi(6, int(round(drop_h / 0.50)))
	var cols: Array[Color] = [Color("#2F6426"), Color("#3E7E32"), Color("#4E923B"), Color("#356E2A")]
	var step_y := drop_h / float(segs)
	for i in range(segs):
		var t := float(i) / float(segs)
		var w := lerpf(1.06, 0.44, t * 0.85)
		var h := step_y + 0.12
		var cx := top_pos.x + (0.09 if i % 2 == 0 else -0.07)
		var cy := top_pos.y - (float(i) + 0.5) * step_y
		var z_off := 0.20 if i % 2 == 0 else 0.27
		var z_d := 0.42 if i % 2 == 0 else 0.34
		H._add_box(st, Vector3(w, h, z_d), Vector3(cx, cy, top_pos.z + z_off), 0.0, cols[i % cols.size()])
		if i < segs - 1:
			var lx := cx + ((w * 0.34 + 0.14) if i % 2 == 0 else -(w * 0.34 + 0.14))
			var lz_off := 0.36 if i % 2 == 0 else 0.41
			H._add_box(st, Vector3(0.42, step_y * 0.56, 0.16), Vector3(lx, cy - step_y * 0.14, top_pos.z + lz_off), 0.0, cols[(i + 1) % cols.size()])
		if i % 3 == 1:
			H._add_box(st, Vector3(0.17, 0.17, 0.14), Vector3(cx + (0.11 if i % 2 == 0 else -0.11), cy + 0.04, top_pos.z + 0.47), 0.0, Color("#F2C448") if i % 6 == 1 else Color("#E46878"))


func _build_single_festive_rope(node_name: String, p0: Vector3, p1: Vector3, seed_idx: int, _is_laundry: bool) -> void:
	var st_r := H.begin_st()
	var sag_max := clampf(p0.distance_to(p1) * 0.085, 0.26, 0.58)
	var cord_segs := 8
	for ci in range(cord_segs):
		var t0 := float(ci) / float(cord_segs)
		var t1 := float(ci + 1) / float(cord_segs)
		var q0 := p0.lerp(p1, t0) - Vector3(0.0, sin(t0 * PI) * sag_max, 0.0)
		var q1 := p0.lerp(p1, t1) - Vector3(0.0, sin(t1 * PI) * sag_max, 0.0)
		var d := q1 - q0
		var dlen := maxf(0.05, d.length())
		var yaw_c := rad_to_deg(atan2(-d.z, d.x))
		var pitch_c := rad_to_deg(atan2(d.y, maxf(0.01, Vector2(d.x, d.z).length())))
		var basis_c := Basis(Vector3.UP, deg_to_rad(yaw_c)) * Basis(Vector3.FORWARD, deg_to_rad(-pitch_c))
		H._add_box_basis(st_r, Vector3(dlen + 0.03, 0.04, 0.04), (q0 + q1) * 0.5, basis_c, Color("#4A3422"))

	var flag_cols: Array[Color] = [Color("#D93E32"), Color("#F2C53C"), Color("#2E78B8"), Color("#3CA25E")]
	var count := maxi(5, int(round(p0.distance_to(p1) / 1.05)))
	var span_xz := p1 - p0
	var yaw_f := rad_to_deg(atan2(-span_xz.z, span_xz.x))
	for fi in range(count):
		var t := lerpf(0.10, 0.90, float(fi) / float(maxi(1, count - 1)))
		var cp := p0.lerp(p1, t) - Vector3(0.0, sin(t * PI) * sag_max, 0.0)
		var col := flag_cols[(seed_idx + fi) % flag_cols.size()]
		# Tapered 3-tier triangular pennant flush with curved catenary cord (zero gap!)
		H._add_box_local(st_r, Vector3(0.38, 0.16, 0.05), cp - Vector3(0.0, 0.09, 0.0), yaw_f, col)
		H._add_box_local(st_r, Vector3(0.24, 0.16, 0.05), cp - Vector3(0.0, 0.24, 0.0), yaw_f, col)
		H._add_box_local(st_r, Vector3(0.11, 0.14, 0.05), cp - Vector3(0.0, 0.38, 0.0), yaw_f, col)
	H.commit_st(st_r, node_name, _pennants_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)


# ---------------------------------------------------------------------------
# Extra +24m Plaza Villagers Spec (10 New Chibi Villagers = 14 Total Active on +24m)
# ---------------------------------------------------------------------------
func _build_extra_plaza_villagers_spec() -> void:
	var specs: Array[Dictionary] = [
		{
			"id": "plaza_traveler_elias", "name": "旅人以利亚", "title": "喷泉广场旅人",
			"tier": "+24m", "kind": "patrol",
			"model_glb": VILLAGER_CHIBI_DIR.path_join("villager_03_merchant.glb"),
			"x": -3.2, "y": 24.0, "z": -9.6, "yaw_deg": 90.0, "speed": 1.35,
			"patrol": [[-3.2, 24.0, -9.6], [3.8, 24.0, -9.6], [4.2, 24.0, 0.2], [-4.2, 24.0, 0.2]],
			"line": "中心喷泉周围新铺了环形石砖花纹，逛起来特别热闹。",
		},
		{
			"id": "plaza_florist_iris", "name": "花匠艾丽丝", "title": "西台花坛照料人",
			"tier": "+24m", "kind": "patrol",
			"model_glb": VILLAGER_CHIBI_DIR.path_join("villager_07_florist.glb"),
			"x": -16.8, "y": 24.0, "z": 4.2, "yaw_deg": 180.0, "speed": 1.25,
			"patrol": [[-16.8, 24.0, 4.2], [-16.8, 24.0, -12.6]],
			"line": "西侧栏杆旁摆满新砌石花坛，站这儿能望见整条七孔长桥和金色麦田呢！",
		},
		{
			"id": "plaza_child_timo", "name": "奔跑少年提莫", "title": "广场孩童",
			"tier": "+24m", "kind": "patrol",
			"model_glb": VILLAGER_CHIBI_DIR.path_join("villager_06_kid.glb"),
			"x": -2.5, "y": 24.0, "z": 8.8, "yaw_deg": 20.0, "speed": 1.75,
			"patrol": [[-2.5, 24.0, 8.8], [4.8, 24.0, 4.2], [6.5, 24.0, -2.5], [-1.5, 24.0, 3.8]],
			"line": "快看那边的大风车和彩旗绳！我每天都要绕着喷泉跑三圈！",
		},
		{
			"id": "plaza_housewife_claire", "name": "主妇克莱尔", "title": "北街采买居民",
			"tier": "+24m", "kind": "patrol",
			"model_glb": VILLAGER_CHIBI_DIR.path_join("villager_02_baker.glb"),
			"x": -12.2, "y": 24.0, "z": -4.5, "yaw_deg": 180.0, "speed": 1.30,
			"patrol": [[-12.2, 24.0, -4.5], [-3.8, 24.0, -11.2], [4.2, 24.0, -16.8], [-4.8, 24.0, -8.5]],
			"line": "刚才在米娅的面包坊买了蜂蜜面包，再去杂货摊挑点鲜果。",
		},
		{
			"id": "plaza_artisan_bram", "name": "木匠布拉姆", "title": "东街工匠",
			"tier": "+24m", "kind": "patrol",
			"model_glb": VILLAGER_CHIBI_DIR.path_join("villager_05_craftsman.glb"),
			"x": 18.7, "y": 24.0, "z": -18.0, "yaw_deg": 0.0, "speed": 1.35,
			"patrol": [[18.7, 24.0, -18.0], [18.7, 24.0, 3.5]],
			"line": "东边行会和北面崖壁挡墙的石雕花箱全都翻新好了，走起来别有一番风味。",
		},
		{
			"id": "plaza_baker_martha", "name": "点心师玛莎", "title": "南门行商",
			"tier": "+24m", "kind": "patrol",
			"model_glb": VILLAGER_CHIBI_DIR.path_join("villager_08_diner.glb"),
			"x": 10.5, "y": 24.0, "z": 9.2, "yaw_deg": -90.0, "speed": 1.25,
			"patrol": [[10.5, 24.0, 9.2], [-9.5, 24.0, 9.2]],
			"line": "南边集市大棚刚开张，满车面粉和甜果正好赶上早市。",
		},
		{
			"id": "plaza_vendor_hugo", "name": "杂货摊主雨果", "title": "西北集市摊主",
			"tier": "+24m", "kind": "resident",
			"model_glb": VILLAGER_CHIBI_DIR.path_join("villager_03_merchant.glb"),
			"x": -14.2, "y": 24.0, "z": -7.2, "yaw_deg": 22.0,
			"line": "新鲜采摘的苹果柑橘和优质布匹，欢迎随时来挑一挑！",
		},
		{
			"id": "plaza_vendor_nora", "name": "香草商诺拉", "title": "东南集市摊主",
			"tier": "+24m", "kind": "resident",
			"model_glb": VILLAGER_CHIBI_DIR.path_join("villager_07_florist.glb"),
			"x": 5.6, "y": 24.0, "z": 3.8, "yaw_deg": -145.0,
			"line": "花束、奶酪和旅途干粮都摆得整整齐齐，祝你们旅途愉快！",
		},
		{
			"id": "plaza_viewer_finn", "name": "长椅旅人芬恩", "title": "观景台游客",
			"tier": "+24m", "kind": "resident",
			"model_glb": VILLAGER_CHIBI_DIR.path_join("villager_01_traveler.glb"),
			"x": -18.5, "y": 24.0, "z": -7.0, "yaw_deg": -90.0,
			"line": "夕阳照在西边麦田和七孔长桥上时，整个晨风镇都在发光。",
		},
		{
			"id": "plaza_scholar_adele", "name": "游学者阿黛尔", "title": "告示牌读者",
			"tier": "+24m", "kind": "resident",
			"model_glb": VILLAGER_CHIBI_DIR.path_join("villager_04_woman_rose.glb"),
			"x": 18.8, "y": 24.0, "z": -19.2, "yaw_deg": 25.0,
			"line": "告示牌上贴着圣堂庆典和商会委托，沿东北阶梯就能一路登上风铃圣堂。",
		},
	]
	for sp in specs:
		var gp := _ground_on_sup(Vector3(float(sp["x"]), float(sp["y"]), float(sp["z"])))
		sp["y"] = gp.y
		if sp.has("patrol"):
			var new_patrol: Array = []
			for wp_v in (sp["patrol"] as Array):
				var wp := wp_v as Array
				var gwp := _ground_on_sup(Vector3(float(wp[0]), float(wp[1]), float(wp[2])))
				new_patrol.append([float(wp[0]), gwp.y, float(wp[2])])
			sp["patrol"] = new_patrol
		extra_plaza_villagers_spec.append(sp)


# ---------------------------------------------------------------------------
# Route B Plaza GLB Placer (scale = Vector3.ONE, AABB Grounded, Mild Warning)
# ---------------------------------------------------------------------------
func _ground_on_sup(p: Vector3) -> Vector3:
	if _sup == null:
		return p
	var q := _sup.query_top_y(p.x, p.z, p.y + 0.35, false)
	if bool(q["hit"]):
		return Vector3(p.x, float(q["y"]), p.z)
	return p


func _collect_meshes_unique_mats(root: Node, make_fade_safe: bool) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if make_fade_safe and mi.mesh != null:
				for si in range(mi.mesh.get_surface_count()):
					var m := mi.get_active_material(si)
					if m != null:
						mi.set_surface_override_material(si, m.duplicate(false) as Material)
			out.append(mi)
		for ch in cur.get_children():
			stack.append(ch)
	return out


func _place_route_b_plaza_prop(
	prop_id: String,
	node_name: String,
	pos: Vector3,
	yaw_deg: float,
	parent: Node3D,
	is_occluder_prop: bool
) -> Dictionary:
	var glb_path := str(PLAZA_VOX_FILES.get(prop_id, "res://assets/round22_polish/plaza_vox/%s_vox.glb" % prop_id))
	var inst := H.load_glb_node(glb_path)
	if inst == null:
		push_warning("[R24PlazaAndHorizonBuilder] Route B GLB not ready yet: %s (deferred until asset-pipeline completes)" % glb_path)
		asset_load_status[node_name] = {"id": prop_id, "path": glb_path, "loaded": false, "scale": [1.0, 1.0, 1.0]}
		return {"node": null, "meshes": [] as Array[MeshInstance3D]}

	inst.name = node_name
	inst.scale = Vector3.ONE
	inst.rotation_degrees.y = yaw_deg
	parent.add_child(inst)
	H.prepare_route_b_instance(inst)
	H.set_gi_mode_recursive(inst, GeometryInstance3D.GI_MODE_STATIC)

	var aabb := H.compute_node_aabb(inst)
	var center_off := Vector3(aabb.position.x + aabb.size.x * 0.5, aabb.position.y, aabb.position.z + aabb.size.z * 0.5)
	var rot_b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	inst.position = pos - rot_b * center_off

	var meshes := _collect_meshes_unique_mats(inst, is_occluder_prop)
	asset_load_status[node_name] = {
		"id": prop_id,
		"path": glb_path,
		"loaded": true,
		"scale": [1.0, 1.0, 1.0],
		"min_y": snappedf(pos.y, 0.001),
		"size": [snappedf(aabb.size.x, 0.01), snappedf(aabb.size.y, 0.01), snappedf(aabb.size.z, 0.01)],
	}
	return {"node": inst, "meshes": meshes}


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
