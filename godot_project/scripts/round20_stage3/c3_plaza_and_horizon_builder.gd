extends Node3D
class_name C3PlazaAndHorizonBuilder

## Round 20 Stage 3A (Round 3): Main Plaza + Stratified Canyon + 7-Arch Viaduct + Custom Panorama Horizon
## Upgrades from R2 Audit:
##   1. Deletes all 3D origami mountain meshes; CurvedHorizonPanorama loads s3_horizon_panorama.png
##      (arc_half=43 deg, y_top=124, y_bot=-56) for crisp hand-painted mountains & golden cumulus.
##   2. Removes all floating left pine trees beyond wheat terrain & embeds all pine roots -0.45m;
##      scatters right foothill pines organically along east ridge contours.
##   3. Deepens canyon_depth_s3 behind 7 bridge arches (#6E95B3 -> #1E3A52) + subtle gorge cliff flanks.
##   4. Breaks up bottom-left wheat cliff box into stepped warm-grey voxel rock buttresses & cliff shrubs;
##      softens old Chapel left wing with forward oak/shrub + adds dark-wood rim trim on bottom-right cart.

const VoxelTownBuilderScript := preload("res://scripts/voxel_r11/voxel_town_builder.gd")
const VoxelProceduralRigScript := preload("res://scripts/voxel_r11/voxel_procedural_rig.gd")

const SHADER_PLAZA_COBBLE := "res://shaders/round20_stage3/plaza_cobble_s3.gdshader"
const SHADER_CLIFF_SANDSTONE := "res://shaders/round20_stage3/cliff_sandstone_s3.gdshader"
const SHADER_HORIZON_BACKDROP := "res://shaders/round20_stage3/horizon_backdrop_s3.gdshader"
const SHADER_CANYON_DEPTH := "res://shaders/round20_stage3/canyon_depth_s3.gdshader"
const TEX_HORIZON_PANORAMA := "res://assets/round20_stage3/backdrop/s3_horizon_panorama.png"
const TEX_HORIZON_FALLBACK := "res://assets/round20_stage25/backdrop/s25_horizon_panorama.png"

const GLB_CHAPEL := "res://assets/voxel_r11/buildings/windbell_chapel_vox.glb"
const GLB_S3_CHAPEL_SUMMIT := "res://assets/round20_stage3/route_b_buildings/b_chapel_summit_delit_vox.glb"
const GLB_OAK_TREE := "res://assets/voxel_r11/props/oak_tree_vox.glb"
const GLB_PINE_TREE := "res://assets/voxel_r11/props/pine_tree_vox.glb"
const GLB_WHEAT_FIELD := "res://assets/voxel_r11/props/wheat_field_vox.glb"
const GLB_GRASS_PATCH := "res://assets/voxel_r11/props/grass_patch_vox.glb"
const GLB_BARREL_FLOWERS := "res://assets/voxel_r11/props/barrel_flowers_vox.glb"
const GLB_BENCH := "res://assets/voxel_r11/props/bench_vox.glb"
const GLB_TAVERN_TABLE := "res://assets/voxel_r11/props/tavern_table_set_vox.glb"

const CHIBI_HERO_CAST := {
	"aren": "res://assets/round20_stage2/chars_chibi/voxel_aren_chibi_rigged.glb",
	"lina": "res://assets/round20_stage2/chars_chibi/voxel_lina_chibi.glb",
	"mia": "res://assets/round20_stage2/chars_chibi/voxel_mia_chibi.glb",
}

const ROUTE_B_HOUSE_SPECS: Array[Dictionary] = [
	{
		"slot": 1,
		"id": "b_house_01",
		"role": "nw_back_row",
		"route_b": "res://assets/round20_stage25/route_b_houses/b_house_01_delit_vox.glb",
		"fallback": "res://assets/voxel_r11/buildings/bakery_vox.glb",
		"pos": Vector3(-4.2, 24.0, -19.4),
		"yaw_deg": 18.0,
		"route_b_yaw_offset": 0.0,
		"target_h": 4.9,
		"plinth_h": 0.55,
	},
	{
		"slot": 2,
		"id": "b_house_02",
		"role": "building_c_back_left",
		"route_b": "res://assets/round20_stage25/route_b_houses/b_house_02_delit_vox.glb",
		"fallback": "res://assets/voxel_r11/buildings/tavern_inn_vox.glb",
		"pos": Vector3(-1.8, 24.0, -15.4),
		"yaw_deg": 20.0,
		"route_b_yaw_offset": 0.0,
		"target_h": 6.3,
		"plinth_h": 0.40,
	},
	{
		"slot": 3,
		"id": "b_house_03",
		"role": "building_d_back_center",
		"route_b": "res://assets/round20_stage25/route_b_houses/b_house_03_delit_vox.glb",
		"fallback": "res://assets/voxel_r11/buildings/west_house_vox.glb",
		"pos": Vector3(3.2, 24.0, -14.6),
		"yaw_deg": -8.0,
		"route_b_yaw_offset": 0.0,
		"target_h": 6.75,
		"plinth_h": 0.55,
	},
	{
		"slot": 4,
		"id": "b_house_04",
		"role": "building_e_mid_right",
		"route_b": "res://assets/round20_stage25/route_b_houses/b_house_04_delit_vox.glb",
		"fallback": "res://assets/voxel_r11/buildings/guild_hall_vox.glb",
		"pos": Vector3(10.6, 24.0, -6.4),
		"yaw_deg": -72.0,
		"route_b_yaw_offset": 0.0,
		"target_h": 7.6,
		"plinth_h": 0.70,
	},
	{
		"slot": 5,
		"id": "b_house_05",
		"role": "building_f_front_right",
		"route_b": "res://assets/round20_stage25/route_b_houses/b_house_05_delit_vox.glb",
		"fallback": "res://assets/voxel_r11/buildings/townhouse_tall_vox.glb",
		"pos": Vector3(10.6, 24.0, 2.8),
		"yaw_deg": -78.0,
		"route_b_yaw_offset": 0.0,
		"target_h": 8.4,
		"plinth_h": 0.45,
	},
	{
		"slot": 6,
		"id": "b_house_06",
		"role": "east_second_row",
		"route_b": "res://assets/round20_stage25/route_b_houses/b_house_06_delit_vox.glb",
		"fallback": "res://assets/voxel_r11/buildings/herbalist_shop_vox.glb",
		"pos": Vector3(14.4, 26.8, -16.5),
		"yaw_deg": -32.0,
		"route_b_yaw_offset": 0.0,
		"target_h": 5.5,
		"plinth_h": 1.60,
	},
]

const VILLAGERS_DIR := "res://assets/round20_stage25/villagers_chibi"

const FOUNTAIN_CENTER := Vector3(-0.1, 24.0, -0.4)
const WINDMILL_BASE := Vector3(3.8, 26.8, -27.5)
const CHAPEL_BASE := Vector3(10.2, 26.1, -19.2)

var asset_load_status: Dictionary = {}
var full_city_cliff_mode: bool = false
var playable_cast_active: bool = false
var s3_chapel_yaw_offset: float = 0.0
var windmill_blades_pivot: Node3D = null
var backdrop_curtain: MeshInstance3D = null
var lamp_lights: Array[OmniLight3D] = []
var prop_collider_specs: Array[Dictionary] = []

var _world_root: Node3D = null
var _terrain_root: Node3D = null
var _plaza_root: Node3D = null
var _houses_root: Node3D = null
var _landmarks_root: Node3D = null
var _market_root: Node3D = null
var _lamps_root: Node3D = null
var _villagers_root: Node3D = null
var _backdrop_root: Node3D = null

var _proc_mat: Material = null
var _cliff_mat: Material = null
var _stucco_wood_mat: StandardMaterial3D = null
var _canyon_depth_mat: Material = null
var _cobble_mat: ShaderMaterial = null
var _water_canyon_mat: Material = null
var _fountain_water_mat: StandardMaterial3D = null
var _emissive_win_mat: StandardMaterial3D = null
var _flame_outer_mat: StandardMaterial3D = null
var _flame_core_mat: StandardMaterial3D = null
var _brass_bell_mat: StandardMaterial3D = null

var _st_terrain: SurfaceTool = null
var _st_terrain_noshadow: SurfaceTool = null
var _st_canyon_depth: SurfaceTool = null
var _st_plaza_static: SurfaceTool = null
var _st_market: SurfaceTool = null
var _st_windows: SurfaceTool = null
var _st_water_canyon: SurfaceTool = null


func build_scene() -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()

	asset_load_status.clear()
	lamp_lights.clear()
	prop_collider_specs.clear()
	windmill_blades_pivot = null
	backdrop_curtain = null

	_init_shared_materials()

	_world_root = _make_child("Stage3AWorld", self)
	_backdrop_root = _make_child("HorizonBackdrop", _world_root)
	_terrain_root = _make_child("CanyonAndTerraces", _world_root)
	_plaza_root = _make_child("MainPlazaDeckAndBalustrade", _world_root)
	_houses_root = _make_child("RouteBPlazaHouses", _world_root)
	_landmarks_root = _make_child("SummitWindmillAndChapel", _world_root)
	_market_root = _make_child("MarketTentsPropsAndTrees", _world_root)
	_lamps_root = _make_child("IronStreetLamps", _world_root)
	_villagers_root = _make_child("ChibiVillagers", _world_root)

	_st_terrain = _begin_st()
	_st_terrain_noshadow = _begin_st()
	_st_canyon_depth = _begin_st()
	_st_plaza_static = _begin_st()
	_st_market = _begin_st()
	_st_windows = _begin_st()
	_st_water_canyon = _begin_st()

	if not full_city_cliff_mode:
		_build_horizon_panorama_curtain()
	_build_canyon_viaduct_and_wheat_hills()
	_build_plaza_cobble_deck_and_balustrade()
	if not full_city_cliff_mode:
		_build_offscreen_sw_shadow_caster()
	_build_route_b_houses()
	_build_giant_windmill()
	_build_cliff_chapel()
	_build_octagonal_fountain()
	_build_market_tents_and_carts()
	_build_pennant_ropes_and_banners()
	_build_trees_flowers_and_grass()
	_build_iron_street_lamps()
	_build_ten_chibi_villagers()

	_commit_st(_st_terrain, "CanyonViaductAndCliffsMesh", _terrain_root, _cliff_mat if _cliff_mat != null else _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	_commit_st(_st_terrain_noshadow, "WheatAndFoothillsMesh", _terrain_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_STATIC)
	if not full_city_cliff_mode:
		_commit_st(_st_canyon_depth, "CanyonAbyssDepthMesh", _terrain_root, _canyon_depth_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)
		_commit_st(_st_water_canyon, "CanyonDeepWaterMesh", _terrain_root, _water_canyon_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)
	_commit_st(_st_plaza_static, "BalustradeAndMasonryMesh", _plaza_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	_commit_st(_st_market, "MarketTentsCartsAndPropsMesh", _market_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	_commit_st(_st_windows, "WarmEmissiveWindowsMesh", _landmarks_root, _emissive_win_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)


func update_animations(dt: float) -> void:
	if windmill_blades_pivot != null and is_instance_valid(windmill_blades_pivot):
		windmill_blades_pivot.rotate_z(deg_to_rad(-8.0) * dt)


func reset_windmill_for_capture(total_anim_frames: int, dt: float, target_z_deg: float = 44.0) -> void:
	if windmill_blades_pivot != null and is_instance_valid(windmill_blades_pivot):
		windmill_blades_pivot.rotation_degrees.z = target_z_deg + float(total_anim_frames) * dt * 8.0


func set_world_visible(vis: bool) -> void:
	if _world_root != null:
		_world_root.visible = vis


func get_house_specs() -> Array[Dictionary]:
	return ROUTE_B_HOUSE_SPECS


# ---------------------------------------------------------------------------
# Materials
# ---------------------------------------------------------------------------
func _init_shared_materials() -> void:
	_proc_mat = VoxelTownBuilderScript.get_shared_procedural_vc_material()

	var csh := load(SHADER_CLIFF_SANDSTONE) as Shader
	if csh != null:
		var csm := ShaderMaterial.new()
		csm.shader = csh
		_cliff_mat = csm
	else:
		_cliff_mat = _proc_mat

	# Clean matte plaster & wood material for Windmill drum (eliminates grey brick mortar lines!)
	_stucco_wood_mat = StandardMaterial3D.new()
	_stucco_wood_mat.vertex_color_use_as_albedo = true
	_stucco_wood_mat.vertex_color_is_srgb = false
	_stucco_wood_mat.roughness = 0.88
	_stucco_wood_mat.metallic = 0.0
	_stucco_wood_mat.metallic_specular = 0.12

	var cdepth_sh := load(SHADER_CANYON_DEPTH) as Shader
	if cdepth_sh != null:
		var csm := ShaderMaterial.new()
		csm.shader = cdepth_sh
		_canyon_depth_mat = csm
	else:
		var cfb := StandardMaterial3D.new()
		cfb.vertex_color_use_as_albedo = true
		cfb.vertex_color_is_srgb = false
		cfb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_canyon_depth_mat = cfb

	var cobble_sh := load(SHADER_PLAZA_COBBLE) as Shader
	if cobble_sh != null:
		_cobble_mat = ShaderMaterial.new()
		_cobble_mat.shader = cobble_sh
		_cobble_mat.set_shader_parameter("fountain_center_xz", Vector2(FOUNTAIN_CENTER.x, FOUNTAIN_CENTER.z))
		_cobble_mat.set_shader_parameter("west_moss_x", -12.8)
		_cobble_mat.set_shader_parameter("west_moss_band", 1.5)
		_cobble_mat.set_shader_parameter("balustrade_p0", Vector2(-13.8, 8.2))
		_cobble_mat.set_shader_parameter("balustrade_p1", Vector2(-13.6, 4.4))
		_cobble_mat.set_shader_parameter("balustrade_p2", Vector2(-11.4, 3.2))
		_cobble_mat.set_shader_parameter("balustrade_p3", Vector2(-7.4, -8.2))

	var wsh := load("res://shaders/voxel_water_r19.gdshader") as Shader
	if wsh != null:
		var wsm := ShaderMaterial.new()
		wsm.shader = wsh
		wsm.set_shader_parameter("is_sea", 0.0)
		wsm.set_shader_parameter("time_mood_dim", 0.48)
		_water_canyon_mat = wsm
	else:
		var wfb := StandardMaterial3D.new()
		wfb.albedo_color = Color("#164052")
		wfb.roughness = 0.28
		_water_canyon_mat = wfb

	_fountain_water_mat = StandardMaterial3D.new()
	_fountain_water_mat.albedo_color = Color("#2CB0BE", 0.88)
	_fountain_water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fountain_water_mat.roughness = 0.16
	_fountain_water_mat.metallic_specular = 0.42
	_fountain_water_mat.emission_enabled = true
	_fountain_water_mat.emission = Color("#1A8A96")
	_fountain_water_mat.emission_energy_multiplier = 0.14

	_emissive_win_mat = StandardMaterial3D.new()
	_emissive_win_mat.albedo_color = Color("#FFE296")
	_emissive_win_mat.emission_enabled = true
	_emissive_win_mat.emission = Color("#FFAE3E")
	_emissive_win_mat.emission_energy_multiplier = 1.55
	_emissive_win_mat.roughness = 0.40

	# Warm golden glowing street lamp cores to illuminate cool indigo shadow zones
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
	_brass_bell_mat.metallic_specular = 0.60


# ---------------------------------------------------------------------------
# 1. Curved Distant Horizon Panorama (Custom s3_horizon_panorama.png)
# ---------------------------------------------------------------------------
func _build_horizon_panorama_curtain() -> void:
	var used_path := TEX_HORIZON_PANORAMA
	var pano_tex := _load_texture_safe(used_path)
	var used_fallback := false
	if pano_tex == null:
		used_fallback = true
		used_path = TEX_HORIZON_FALLBACK
		pano_tex = _load_texture_safe(used_path)
	asset_load_status["horizon_panorama"] = {
		"path": used_path,
		"loaded": (pano_tex != null),
		"fallback_used": used_fallback,
	}

	var cam_pos := Vector3(-10.6, 30.4, 17.4)
	var cam_tgt := Vector3(0.5, 29.4, -20.0)
	var fwd := Vector3(cam_tgt.x - cam_pos.x, 0.0, cam_tgt.z - cam_pos.z).normalized()
	var center_az := atan2(fwd.x, fwd.z)

	var radius_m := 205.0
	var arc_half_rad := deg_to_rad(42.5)
	var y_top := 126.0
	var y_bot := -24.0
	var segs_u := 40
	var segs_v := 8

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iu in range(segs_u):
		var u0 := float(iu) / float(segs_u)
		var u1 := float(iu + 1) / float(segs_u)
		var a0 := center_az + lerpf(arc_half_rad, -arc_half_rad, u0)
		var a1 := center_az + lerpf(arc_half_rad, -arc_half_rad, u1)
		for iv in range(segs_v):
			var v0 := float(iv) / float(segs_v)
			var v1 := float(iv + 1) / float(segs_v)
			var py0 := lerpf(y_top, y_bot, v0)
			var py1 := lerpf(y_top, y_bot, v1)

			var p00 := Vector3(cam_pos.x + sin(a0) * radius_m, py0, cam_pos.z + cos(a0) * radius_m)
			var p10 := Vector3(cam_pos.x + sin(a1) * radius_m, py0, cam_pos.z + cos(a1) * radius_m)
			var p11 := Vector3(cam_pos.x + sin(a1) * radius_m, py1, cam_pos.z + cos(a1) * radius_m)
			var p01 := Vector3(cam_pos.x + sin(a0) * radius_m, py1, cam_pos.z + cos(a0) * radius_m)

			var n0 := (cam_pos - p00).normalized()
			var n1 := (cam_pos - p10).normalized()

			st.set_normal(n0)
			st.set_uv(Vector2(u0, v0))
			st.add_vertex(p00)
			st.set_normal(n1)
			st.set_uv(Vector2(u1, v0))
			st.add_vertex(p10)
			st.set_normal(n1)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(p11)

			st.set_normal(n0)
			st.set_uv(Vector2(u0, v0))
			st.add_vertex(p00)
			st.set_normal(n1)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(p11)
			st.set_normal(n0)
			st.set_uv(Vector2(u0, v1))
			st.add_vertex(p01)

	var mat: Material = null
	var sh := load(SHADER_HORIZON_BACKDROP) as Shader
	if sh != null and pano_tex != null:
		var sm := ShaderMaterial.new()
		sm.shader = sh
		sm.set_shader_parameter("panorama_tex", pano_tex)
		sm.set_shader_parameter("horizon_mist_color", Color("#E8D5B2"))
		sm.set_shader_parameter("canyon_depth_color", Color("#1E3A52"))
		sm.set_shader_parameter("distant_valley_tint", Color("#608E98"))
		sm.set_shader_parameter("mist_blend", 0.08)
		sm.set_shader_parameter("exposure_boost", 0.98)
		mat = sm
	else:
		var fb := StandardMaterial3D.new()
		fb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fb.cull_mode = BaseMaterial3D.CULL_DISABLED
		fb.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fb.albedo_color = Color("#58869C", 0.35)
		mat = fb

	backdrop_curtain = MeshInstance3D.new()
	backdrop_curtain.name = "CurvedHorizonPanorama"
	backdrop_curtain.mesh = st.commit()
	backdrop_curtain.material_override = mat
	backdrop_curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	backdrop_curtain.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_backdrop_root.add_child(backdrop_curtain)


# ---------------------------------------------------------------------------
# 2. Stratified Canyon Gorge, Exposed 7-Arch Bridge, Sweeping Wheat & Stepped Voxel Alpine Ridges
# ---------------------------------------------------------------------------
func _build_canyon_viaduct_and_wheat_hills() -> void:
	var col_gorge_water := Color("#16465A")
	var col_cliff_warm := Color("#9A8870")
	var col_cliff_ochre := Color("#A28B6D")
	var col_cliff_grey := Color("#867D72")
	var col_cliff_slate := Color("#6B6E76")
	var col_cliff_dark := Color("#544F4A")

	var col_grass := Color("#527A3A")
	var col_wheat_a := Color("#E2C264")
	var col_wheat_b := Color("#D2B04E")
	var col_bridge := Color("#9EA6AC")
	var col_bridge_trim := Color("#B8BDC2")
	var col_bridge_arch := Color("#828C96")
	var col_mist_deep := Color("#1A354C")

	if full_city_cliff_mode:
		# In full-town 3B+ modes, c3_mid_cliff_builder owns cliff mountain & waterfall.
		# Keep NW hillside crag AND seal entire East hillside behind b_house_06 / EastHillCottage (X >= 18.0, Z <= +4.0; SE wing X >= 26.5 clear of Elevator!)
		_add_box(_st_terrain, Vector3(3.2, 12.2, 3.4), Vector3(-5.0, 17.2, -18.4), 14.0, col_cliff_warm)
		_add_box(_st_terrain, Vector3(3.4, 0.7, 3.6), Vector3(-5.0, 23.5, -18.4), 14.0, col_grass)
		_add_box(_st_terrain, Vector3(64.0, 26.0, 62.0), Vector3(45.5, 10.92, -26.0), 0.0, col_cliff_grey)
		_add_box(_st_terrain, Vector3(58.0, 1.4, 60.0), Vector3(47.2, 23.7, -26.0), 0.0, col_grass)
		_add_box(_st_terrain, Vector3(48.0, 26.0, 24.0), Vector3(50.5, 10.92, 14.0), 0.0, col_cliff_grey)
		_add_box(_st_terrain, Vector3(46.0, 1.4, 22.0), Vector3(49.5, 23.7, 13.0), 0.0, col_grass)
		var rp_subset: Array[Array] = [
			[16.0, -22.5, 0.92, 0.0], [18.4, -26.2, 1.24, 0.3], [20.6, -23.0, 1.05, -0.2], [22.8, -30.5, 1.38, 0.4],
			[25.4, -35.2, 1.18, 0.2], [27.2, -26.8, 1.36, 0.1], [18.8, -33.8, 1.12, 0.3], [30.2, -36.8, 1.32, 0.4],
			[23.8, -41.2, 1.16, 0.2], [32.4, -23.5, 1.04, 0.0], [35.8, -31.2, 1.28, 0.3], [39.0, -37.8, 1.42, 0.5],
			[42.4, -31.5, 1.20, 0.2], [46.2, -40.2, 1.34, 0.4], [49.8, -33.2, 1.28, 0.2], [53.6, -39.5, 1.44, 0.5],
			[34.8, -43.2, 1.24, 0.4], [26.8, -21.6, 0.88, 0.0], [30.8, -26.8, 1.14, 0.1], [34.0, -35.8, 1.02, 0.2],
			[37.5, -28.4, 1.18, 0.1], [41.2, -42.5, 1.30, 0.5], [44.6, -25.2, 0.96, 0.0], [48.0, -30.8, 1.20, 0.2],
		]
		for rp_i in range(rp_subset.size()):
			var rp := rp_subset[rp_i] as Array
			var px: float = float(rp[0])
			var pz: float = float(rp[1])
			var psc: float = float(rp[2])
			var py_jit: float = float(rp[3])
			var py: float = 24.2 + maxf(0.0, (-pz - 28.0) * 0.20) + py_jit
			var pine_inst := _place_voxel_glb(GLB_PINE_TREE, "CliffPineR_%d" % rp_i, Vector3(px, py, pz), px * 19.0 + pz * 7.0, psc, _terrain_root, false)
			if pine_inst != null:
				pine_inst.position.y -= 0.40
				var tint := Color(0.68, 0.84, 0.72, 1.0) if pz >= -34.0 else Color(0.80, 1.00, 1.02, 1.0)
				_tint_subtree_albedo(pine_inst, tint)
		return

	# Deep misty canyon abyss & muted dark river surface far below bridge (ZERO cyan stripe!)
	_add_box(_st_canyon_depth, Vector3(185.0, 2.0, 195.0), Vector3(-28.0, -14.0, -64.0), 0.0, col_mist_deep)
	_add_box(_st_water_canyon, Vector3(120.0, 0.20, 155.0), Vector3(-28.0, -8.5, -64.0), 0.0, col_gorge_water)

	# 2a. Dressed Stone Retaining Wall & Canyon Cliff Wall directly beneath Plaza Balustrade
	var rim_pts: Array[Vector2] = [
		Vector2(-13.8, 11.5),
		Vector2(-13.8, 8.2),
		Vector2(-13.6, 4.4),
		Vector2(-11.4, 3.2),
		Vector2(-9.5, -2.6),
		Vector2(-7.4, -8.2),
		Vector2(-6.2, -13.8),
	]
	for si in range(rim_pts.size() - 1):
		var a: Vector2 = rim_pts[si]
		var b: Vector2 = rim_pts[si + 1]
		var span := b - a
		var yaw := rad_to_deg(atan2(-span.y, span.x))
		var seg_b := Basis(Vector3.UP, deg_to_rad(yaw))
		var steps := maxi(3, int(ceil(span.length() / 1.3)))
		for ki in range(steps):
			var t := (float(ki) + 0.5) / float(steps)
			var p := a.lerp(b, t)
			var bw := span.length() / float(steps) + 0.22
			var wall_in := Vector3(p.x, 21.8, p.y) + seg_b * Vector3(0.0, 0.0, -0.68)
			_add_box_local(_st_plaza_static, Vector3(bw, 4.4, 1.7), wall_in, yaw, col_cliff_warm if ki % 2 == 0 else col_cliff_grey)
			var col_r := col_cliff_ochre if (ki % 3 == 0) else (col_cliff_grey if (ki % 3 == 1) else col_cliff_dark)
			var cliff_pos := Vector3(p.x, 3.9, p.y) + seg_b * Vector3(0.0, 0.0, -1.30)
			_add_box_local(_st_terrain, Vector3(bw * 0.92, 32.0, 2.1), cliff_pos, yaw, col_r)
			if ki % 2 == 0:
				var rib_pos := Vector3(p.x, 1.4, p.y) + seg_b * Vector3(0.0, 0.0, -2.0)
				_add_box_local(_st_terrain, Vector3(bw * 0.48, 25.6, 1.3), rib_pos, yaw, col_cliff_slate)

	# 2b. Finely Stepped Left Foreground Canyon Strata (ZERO blocky flat slabs or isolated floating tiles!)
	_build_stratified_left_canyon_cliff(col_cliff_warm, col_cliff_ochre, col_cliff_grey, col_cliff_slate, col_cliff_dark, col_grass)

	# 2c. Broad Sunlit Left Golden Wheat Terraces (10 cascading steps wrapping south-west smoothly!)
	# East edge stays strictly West of Bridge Arch #2 (X <= -24.5) so 6 full arches + left half 7th stay 100% clear!
	var wheat_tiers: Array[Dictionary] = [
		{"x": -25.6, "y": 21.2, "w": 3.2, "z": -30.5, "d": 23.0},
		{"x": -27.8, "y": 21.8, "w": 3.5, "z": -31.5, "d": 25.0},
		{"x": -30.1, "y": 22.4, "w": 3.7, "z": -32.2, "d": 26.5},
		{"x": -32.4, "y": 23.0, "w": 3.9, "z": -33.0, "d": 28.0},
		{"x": -34.8, "y": 23.6, "w": 4.1, "z": -33.8, "d": 29.0},
		{"x": -37.2, "y": 24.2, "w": 4.3, "z": -34.6, "d": 30.0},
		{"x": -39.6, "y": 24.8, "w": 4.5, "z": -35.4, "d": 31.0},
		{"x": -42.0, "y": 25.4, "w": 4.7, "z": -36.2, "d": 32.0},
		{"x": -44.4, "y": 26.0, "w": 4.9, "z": -37.0, "d": 33.0},
		{"x": -46.8, "y": 26.6, "w": 5.1, "z": -37.8, "d": 34.0},
	]
	var wheat_basis := Basis(Vector3.UP, deg_to_rad(11.0))
	for ti in range(wheat_tiers.size()):
		var td: Dictionary = wheat_tiers[ti]
		var tx := float(td["x"])
		var ty := float(td["y"])
		var tw := float(td["w"])
		var tz := float(td["z"])
		var td_z := float(td["d"])
		var t_center := Vector3(tx, ty, tz)
		# Natural rocky riser tucked under terrace + stepped warm-grey voxel rock cliff buttresses on front edge
		_add_box(_st_terrain_noshadow, Vector3(tw, ty + 14.0, td_z), Vector3(tx, ty * 0.5 - 7.0, tz), 11.0, col_cliff_warm if ti % 2 == 0 else col_cliff_grey)
		_add_box(_st_terrain_noshadow, Vector3(tw + 0.18, 0.24, td_z + 0.18), Vector3(tx, ty + 0.08, tz), 11.0, col_grass)
		_add_box(_st_terrain_noshadow, Vector3(tw * 0.88, 0.20, td_z * 0.92), Vector3(tx, ty + 0.23, tz), 11.0, col_wheat_a if ti % 2 == 0 else col_wheat_b)
		var front_edge := t_center + wheat_basis * Vector3(0.0, 0.0, td_z * 0.50)
		var rock_drop_h := 2.4 + float((ti * 3) % 4) * 0.85
		_add_box(_st_terrain, Vector3(tw * 0.94, rock_drop_h + 10.0, 2.2), front_edge + Vector3(0.0, -rock_drop_h * 0.5 - 4.8, 0.4), 11.0 + float((ti % 3) - 1) * 8.0, col_cliff_warm if ti % 2 == 0 else col_cliff_ochre)
		_add_box(_st_terrain, Vector3(tw * 0.62, rock_drop_h * 0.7 + 8.0, 1.8), front_edge + Vector3(0.3, -rock_drop_h * 0.65 - 4.0, 1.2), -14.0, col_cliff_grey)
		_add_box(_st_market, Vector3(1.55, 0.72, 1.45), front_edge + Vector3(0.15, 0.16, 0.65), float(ti) * 29.0, Color("#497A36") if ti % 2 == 0 else Color("#5C9442"))
		if ti % 2 == 0:
			_add_box(_st_market, Vector3(1.15, 0.65, 1.15), front_edge + Vector3(0.45, -3.2 - float(ti % 3) * 0.8, 1.4), float(ti) * 19.0, Color("#3E6E30"))

		var row_offsets: Array[float] = []
		if ti <= 6:
			row_offsets = [-tw * 0.16, tw * 0.16]
		else:
			row_offsets = [0.0]
		var wheat_count := 8
		for row_i in range(row_offsets.size()):
			var lx: float = float(row_offsets[row_i])
			for wz_idx in range(wheat_count):
				var frac: float = (float(wz_idx) + 0.25 * float(row_i)) / (float(wheat_count - 1) + 0.25)
				var local_z: float = lerpf(-td_z * 0.44, td_z * 0.44, clampf(frac, 0.0, 1.0))
				var w_pos: Vector3 = t_center + wheat_basis * Vector3(lx, 0.14, local_z)
				var w_scale: float = 1.38 if row_i == 1 else 1.32
				var w_inst := _place_voxel_glb(GLB_WHEAT_FIELD, "WestWheat_%d_%d_%d" % [ti, row_i, wz_idx], w_pos, 11.0 + float(row_i) * 5.0, w_scale, _terrain_root, false)
				if w_inst != null:
					_tint_subtree_albedo(w_inst, Color(0.98, 1.02, 0.86, 1.0))

	# 2d. 7-Arch High Stone Viaduct Bridge (X=-29.0..-3.5, Y_deck=21.8, Z=-48.6..-49.6)
	var v_start := Vector3(-29.0, 21.8, -48.6)
	var v_end := Vector3(-3.5, 21.8, -49.6)
	var v_span := v_end - v_start
	var v_len := v_span.length()
	var v_yaw := rad_to_deg(atan2(-v_span.z, v_span.x))
	var num_arches := 7
	var arch_span := v_len / float(num_arches)
	var deck_w := 3.0
	var deck_mid := (v_start + v_end) * 0.5

	_add_box_local(_st_terrain_noshadow, Vector3(v_len + 2.4, 0.70, deck_w), deck_mid - Vector3(0.0, 0.35, 0.0), v_yaw, col_bridge)
	_add_box_local(_st_terrain_noshadow, Vector3(v_len + 2.6, 0.18, deck_w + 0.32), deck_mid + Vector3(0.0, 0.06, 0.0), v_yaw, col_bridge_trim)
	var vb := Basis(Vector3.UP, deg_to_rad(v_yaw))
	for side_z in [-deck_w * 0.5 + 0.20, deck_w * 0.5 - 0.20]:
		_add_box_local(_st_terrain_noshadow, Vector3(v_len + 2.0, 0.64, 0.28), deck_mid + vb * Vector3(0.0, 0.40, side_z), v_yaw, col_bridge_trim)

	# 8 Slim 0.48m Stone Piers descending cleanly into canyon abyss + 7 Tall Arches
	for pi in range(num_arches + 1):
		var t := float(pi) / float(num_arches)
		var pp := v_start.lerp(v_end, t)
		_add_box_local(_st_terrain_noshadow, Vector3(0.48, 35.4, deck_w + 0.12), Vector3(pp.x, 3.8, pp.z), v_yaw, col_bridge)
		_add_box_local(_st_terrain_noshadow, Vector3(0.76, 5.5, deck_w + 0.38), Vector3(pp.x, -11.0, pp.z), v_yaw, col_cliff_slate)
	for ai in range(num_arches):
		var t0 := float(ai) / float(num_arches)
		var t1 := float(ai + 1) / float(num_arches)
		var p0 := v_start.lerp(v_end, t0)
		var p1 := v_start.lerp(v_end, t1)
		var ac := (p0 + p1) * 0.5
		var ar := (arch_span - 0.48) * 0.5
		var spring_y := 18.6
		var segs := 10
		for si in range(segs):
			var a0 := float(si) / float(segs) * PI
			var a1 := float(si + 1) / float(segs) * PI
			var am := (a0 + a1) * 0.5
			var off_x := -cos(am) * (ar - 0.03)
			var vy := spring_y + sin(am) * ar
			var spandrel_h := maxf(0.36, (v_start.y - 0.66) - vy)
			var seg_w := (arch_span - 0.44) / float(segs) + 0.10
			_add_box_local(_st_terrain_noshadow, Vector3(seg_w, spandrel_h, deck_w - 0.08), ac + vb * Vector3(off_x, (vy + spandrel_h * 0.5) - v_start.y, 0.0), v_yaw, col_bridge)
			_add_box_local(_st_terrain_noshadow, Vector3(seg_w * 0.92, 0.22, deck_w + 0.06), ac + vb * Vector3(off_x, vy - v_start.y, 0.0), v_yaw, col_bridge_arch)

	# Bridgehead stone walkway tying smoothly toward left plaza cliff
	_add_box(_st_terrain_noshadow, Vector3(11.0, 0.9, 3.6), Vector3(-1.5, 21.4, -49.6), 0.0, col_bridge_arch)

	# 2e. Deep Smooth Misty Canyon Abyss Behind Bridge (kept strictly below bridge deck sightline Y<=17.2m!)
	_add_canyon_abyss_curtain(_st_canyon_depth, -64.0, 24.0, -76.0, -14.0, 11.5, 17.0, Color("#6E95B3"), Color("#1E3A52"))
	# Faint flanking deep gorge cliff wall silhouettes behind bridge left & right wings (below bridge deck)
	_add_box(_st_canyon_depth, Vector3(11.0, 25.0, 5.5), Vector3(-25.5, 3.0, -67.0), 16.0, Color("#2D4F6A"))
	_add_box(_st_canyon_depth, Vector3(11.0, 25.0, 5.5), Vector3(-5.0, 3.0, -68.5), -18.0, Color("#2A4A64"))

	# Compact stepped crag tucked strictly under NW house b_house_01
	_add_box(_st_terrain, Vector3(3.8, 24.2, 3.6), Vector3(-4.2, 11.2, -19.4), 14.0, col_cliff_warm)
	_add_box(_st_terrain, Vector3(3.2, 18.8, 3.0), Vector3(-4.8, 9.0, -18.4), 20.0, col_cliff_dark)
	_add_box(_st_terrain, Vector3(4.0, 0.7, 3.8), Vector3(-4.2, 23.5, -19.4), 14.0, col_grass)

	# East hillside massif supporting Windmill, Chapel & East Spruce Forest (sealed SE wing East of Elevator X>=26.5)
	_add_box(_st_terrain, Vector3(68.0, 26.0, 68.0), Vector3(46.5, 11.1, -27.0), 0.0, col_cliff_grey)
	_add_box(_st_terrain, Vector3(66.0, 1.4, 66.0), Vector3(45.5, 24.1, -27.0), 0.0, col_grass)
	# SE East-slope backdrop filling behind b_house_06 / EastHillCottage cleanly without blocking Elevator (X=23, Z=9.8)
	_add_box(_st_terrain, Vector3(52.0, 26.0, 26.0), Vector3(52.5, 11.1, 14.0), 0.0, col_cliff_grey)
	_add_box(_st_terrain, Vector3(50.0, 1.4, 24.0), Vector3(51.5, 24.1, 13.0), 0.0, col_grass)
	_add_box(_st_terrain, Vector3(14.0, 24.0, 20.0), Vector3(25.8, 11.6, -15.5), 14.0, col_cliff_warm)
	_add_box(_st_terrain, Vector3(13.0, 1.4, 19.0), Vector3(25.5, 24.0, -15.5), 14.0, col_grass)

	# 2g. Grounded Pine Forest Belts (Left wheat upper hillside ONLY - zero floating trees! + Organic Right Foothills)
	var left_pine_spots: Array[Array] = [
		[-48.5, 26.8, -33.0, 1.44], [-46.2, 26.3, -36.5, 1.30], [-44.2, 25.8, -32.0, 1.22],
		[-42.5, 25.4, -39.0, 1.54], [-40.4, 24.9, -35.0, 1.36], [-38.4, 24.4, -40.5, 1.58],
		[-36.5, 23.9, -36.5, 1.26], [-34.6, 23.5, -41.5, 1.46], [-32.8, 23.0, -37.8, 1.18],
		[-31.2, 22.6, -42.5, 1.38], [-29.4, 22.2, -39.0, 1.12], [-27.8, 21.8, -43.0, 1.22],
		[-46.8, 26.4, -42.5, 1.62], [-43.8, 25.8, -43.5, 1.54], [-40.2, 24.9, -43.2, 1.48],
		[-36.8, 24.0, -43.2, 1.40], [-33.5, 23.2, -43.5, 1.32],
	]
	for ps_v in left_pine_spots:
		var ps := ps_v as Array
		var lp_inst := _place_voxel_glb(GLB_PINE_TREE, "CliffPineL", Vector3(float(ps[0]), float(ps[1]), float(ps[2])), float(ps[0]) * 17.0, float(ps[3]), _terrain_root, false)
		if lp_inst != null:
			# Sink trunk root 0.45m solidly into wheat hillside slope (ZERO floating!)
			lp_inst.position.y -= 0.45

	# Varied organic two-tone spruce clusters along right foothills (staggered heights & depths, no fence row)
	var right_pine_xzs: Array[Array] = [
		[16.0, -22.5, 0.92, 0.0], [18.4, -26.2, 1.24, 0.3], [20.6, -23.0, 1.05, -0.2], [22.8, -30.5, 1.38, 0.4],
		[25.4, -35.2, 1.18, 0.2], [27.2, -26.8, 1.36, 0.1], [18.8, -33.8, 1.12, 0.3], [30.2, -36.8, 1.32, 0.4],
		[23.8, -41.2, 1.16, 0.2], [32.4, -23.5, 1.04, 0.0], [35.8, -31.2, 1.28, 0.3], [39.0, -37.8, 1.42, 0.5],
		[42.4, -31.5, 1.20, 0.2], [46.2, -40.2, 1.34, 0.4], [49.8, -33.2, 1.28, 0.2], [53.6, -39.5, 1.44, 0.5],
		[34.8, -43.2, 1.24, 0.4], [26.8, -21.6, 0.88, 0.0], [30.8, -26.8, 1.14, 0.1], [34.0, -35.8, 1.02, 0.2],
		[37.5, -28.4, 1.18, 0.1], [41.2, -42.5, 1.30, 0.5], [44.6, -25.2, 0.96, 0.0], [48.0, -30.8, 1.20, 0.2],
		[51.8, -44.8, 1.36, 0.6], [55.4, -31.2, 1.12, 0.2], [59.2, -37.2, 1.34, 0.4], [62.4, -42.0, 1.40, 0.5],
		[65.8, -34.8, 1.22, 0.3], [21.5, -19.5, 0.86, 0.0], [28.6, -39.6, 1.18, 0.3], [54.6, -26.0, 0.92, 0.1],
	]
	for rp_v in right_pine_xzs:
		var rp := rp_v as Array
		var px: float = float(rp[0])
		var pz: float = float(rp[1])
		var psc: float = float(rp[2])
		var py_jit: float = float(rp[3])
		var py: float = 24.4 + maxf(0.0, (-pz - 28.0) * 0.20) + py_jit
		var pine_inst := _place_voxel_glb(GLB_PINE_TREE, "CliffPineR", Vector3(px, py, pz), px * 19.0 + pz * 7.0, psc, _terrain_root, false)
		if pine_inst != null:
			pine_inst.position.y -= 0.40
			var tint := Color(0.68, 0.84, 0.72, 1.0) if pz >= -34.0 else Color(0.80, 1.00, 1.02, 1.0)
			_tint_subtree_albedo(pine_inst, tint)


func _build_stratified_left_canyon_cliff(
	col_warm: Color,
	col_ochre: Color,
	col_grey: Color,
	col_slate: Color,
	col_dark: Color,
	col_grass: Color
) -> void:
	# Multi-tiered voxel rock strata stepping down far-left margin (X=-27..-19, Z=-24..+8)
	# Eliminates blocky grey-brown rectangles & flat grass squares.
	var cliff_cols: Array[Color] = [col_warm, col_grey, col_ochre, col_slate, col_dark]
	var rib_x_base := -20.8
	for ri in range(18):
		var z_c := 7.5 - float(ri) * 1.85
		var w_off := sin(float(ri) * 0.95) * 1.15 - float(ri) * 0.16
		var x_face := rib_x_base + w_off
		var top_y := 19.2 + sin(float(ri) * 0.75) * 1.1 + cos(float(ri) * 1.4) * 0.65
		var col_a: Color = cliff_cols[ri % cliff_cols.size()]
		var col_b: Color = cliff_cols[(ri + 2) % cliff_cols.size()]
		var col_c: Color = cliff_cols[(ri + 3) % cliff_cols.size()]

		# 3 stepped rock tiers per column for authentic horizontal+vertical cliff strata
		var h_main := top_y + 13.0
		_add_box(_st_terrain, Vector3(2.4, h_main, 1.9), Vector3(x_face - 1.6, top_y - h_main * 0.5, z_c), 8.0 + float((ri * 13) % 14) - 7.0, col_a)
		var tier2_y := top_y - 2.2 - float((ri * 3) % 3) * 0.7
		_add_box(_st_terrain, Vector3(1.8, tier2_y + 13.0, 1.5), Vector3(x_face - 0.3, tier2_y * 0.5 - 6.5, z_c + 0.3), -10.0, col_b)
		var tier3_y := top_y - 5.0 - float((ri * 5) % 4) * 0.6
		_add_box(_st_terrain, Vector3(1.4, tier3_y + 13.0, 1.3), Vector3(x_face + 0.8, tier3_y * 0.5 - 6.5, z_c - 0.2), 14.0, col_c)
		# Back solid gorge wall out to X=-34
		_add_box(_st_terrain, Vector3(11.0, top_y + 13.0, 2.2), Vector3(x_face - 7.6, top_y - (top_y + 13.0) * 0.5, z_c), 0.0, col_slate)

		# Irregular organic cliff shrubs & mossy tufts nestled in rock pockets (no flat top boxes!)
		if ri % 2 == 0:
			_add_box(_st_market, Vector3(1.2, 0.65, 1.1), Vector3(x_face - 1.1, top_y + 0.22, z_c), float(ri) * 23.0, Color("#3E6E30"))
			_add_box(_st_market, Vector3(0.75, 0.50, 0.75), Vector3(x_face - 0.6, top_y + 0.45, z_c + 0.2), float(ri) * 19.0, col_grass)
		if ri == 4 or ri == 8 or ri == 12 or ri == 15:
			var p_scale := 0.82 + float((ri % 3)) * 0.14
			_place_voxel_glb(GLB_PINE_TREE, "CliffEdgePine_%d" % ri, Vector3(x_face - 1.7, top_y + 0.10, z_c), float(ri) * 29.0, p_scale, _terrain_root, false)


# ---------------------------------------------------------------------------
# 3. Main Plaza Ivory-Sandstone Cobblestone Deck & Openwork Balustrade Bastion
# ---------------------------------------------------------------------------
func _build_plaza_cobble_deck_and_balustrade() -> void:
	var south_edge_z := 7.6 if full_city_cliff_mode else 11.5
	var west_sw_x := -11.8 if full_city_cliff_mode else -13.8
	var west_poly: Array[Vector2] = [
		Vector2(west_sw_x, south_edge_z),
		Vector2(west_sw_x, 7.6 if full_city_cliff_mode else 8.2),
		Vector2(-11.8 if full_city_cliff_mode else -13.6, 4.4),
		Vector2(-11.0 if full_city_cliff_mode else -11.4, 3.2),
		Vector2(-9.5, -2.6),
		Vector2(-7.4, -8.2),
		Vector2(-6.2, -13.8),
		Vector2(-5.4, -18.5),
	]
	var east_x := 18.0

	var st_floor := SurfaceTool.new()
	st_floor.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(west_poly.size() - 1):
		var a: Vector2 = west_poly[i]
		var b: Vector2 = west_poly[i + 1]
		var p00 := Vector3(a.x, 24.0, a.y)
		var p10 := Vector3(east_x, 24.0, a.y)
		var p11 := Vector3(east_x, 24.0, b.y)
		var p01 := Vector3(b.x, 24.0, b.y)
		st_floor.set_color(Color.WHITE)
		st_floor.set_normal(Vector3.UP)
		st_floor.add_vertex(p00)
		st_floor.add_vertex(p01)
		st_floor.add_vertex(p11)
		st_floor.add_vertex(p00)
		st_floor.add_vertex(p11)
		st_floor.add_vertex(p10)

	var floor_mi := MeshInstance3D.new()
	floor_mi.name = "PlazaCobbleDeckMesh"
	floor_mi.mesh = st_floor.commit()
	floor_mi.material_override = _cobble_mat if _cobble_mat != null else _proc_mat
	floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	_plaza_root.add_child(floor_mi)

	if full_city_cliff_mode:
		_add_box(_st_plaza_static, Vector3(24.0, 1.4, 26.1), Vector3(6.0, 23.28, -5.45), 0.0, Color("#A48B6E"))
		_add_box(_st_plaza_static, Vector3(8.6, 1.4, 3.8), Vector3(-7.0, 23.28, 5.7), 0.0, Color("#A48B6E"))
	else:
		_add_box(_st_plaza_static, Vector3(24.0, 2.4, 30.5), Vector3(6.0, 22.78, -3.25), 0.0, Color("#887C6A"))
		_add_box(_st_plaza_static, Vector3(11.0, 2.4, 7.6), Vector3(-7.6, 22.78, 7.6), 0.0, Color("#887C6A"))

	# Refined Carved Openwork Stone Viewing Balustrade sweeping seamlessly along West Rim
	var col_stone := Color("#BEB19D")
	var col_cap := Color("#D6CBB8")
	var col_trim := Color("#9E907C")
	var bal_pts: Array[Vector2] = [
		Vector2(west_sw_x, 7.6 if full_city_cliff_mode else 8.2),
		Vector2(-11.4 if full_city_cliff_mode else -13.6, 4.4),
		Vector2(-10.6 if full_city_cliff_mode else -11.4, 3.2),
		Vector2(-9.5, -2.6),
		Vector2(-7.4, -8.2),
		Vector2(-6.2, -13.6),
	]
	for si in range(bal_pts.size() - 1):
		var a: Vector2 = bal_pts[si]
		var b: Vector2 = bal_pts[si + 1]
		var seg := b - a
		var slen := seg.length()
		var yaw := rad_to_deg(atan2(-seg.y, seg.x))
		var mid := (a + b) * 0.5

		# Sleeker carved coping & curb so openwork balusters read crisp and airy
		_add_box_local(_st_plaza_static, Vector3(slen + 0.28, 0.36, 0.50), Vector3(mid.x, 24.18, mid.y), yaw, col_stone)
		_add_box_local(_st_plaza_static, Vector3(slen + 0.28, 0.12, 0.58), Vector3(mid.x, 24.40, mid.y), yaw, col_trim)
		_add_box_local(_st_plaza_static, Vector3(slen + 0.28, 0.18, 0.56), Vector3(mid.x, 25.24, mid.y), yaw, col_cap)

		var bays := maxi(2, int(round(slen / 2.2)))
		for bi in range(bays + 1):
			var tp := float(bi) / float(bays)
			var pp := a.lerp(b, tp)
			_add_box_local(_st_plaza_static, Vector3(0.44, 1.42, 0.46), Vector3(pp.x, 24.71, pp.y), yaw, col_stone)
			_add_box_local(_st_plaza_static, Vector3(0.56, 0.16, 0.58), Vector3(pp.x, 25.48, pp.y), yaw, col_cap)
			_add_box_local(_st_plaza_static, Vector3(0.36, 0.12, 0.38), Vector3(pp.x, 25.60, pp.y), yaw, col_cap)

			if bi < bays:
				var tp_next := float(bi + 1) / float(bays)
				var bal_count := 4
				for ki in range(bal_count):
					var tb := lerpf(tp, tp_next, (float(ki) + 1.0) / float(bal_count + 1))
					var bp := a.lerp(b, tb)
					_add_box_local(_st_plaza_static, Vector3(0.20, 0.12, 0.26), Vector3(bp.x, 24.50, bp.y), yaw, col_trim)
					_add_box_local(_st_plaza_static, Vector3(0.14, 0.58, 0.16), Vector3(bp.x, 24.80, bp.y), yaw, col_cap)
					_add_box_local(_st_plaza_static, Vector3(0.20, 0.12, 0.26), Vector3(bp.x, 25.10, bp.y), yaw, col_trim)

	# Stepped stone terrace spur leading visually from balustrade end toward the 7-arch bridge approach
	for step_i in range(4):
		var sx := -6.2 - float(step_i) * 0.45
		var sz := -14.2 - float(step_i) * 1.4
		var sy := 24.0 - float(step_i) * 0.45
		_add_box(_st_plaza_static, Vector3(1.6, 1.4, 1.5), Vector3(sx, sy - 0.3, sz), 16.0, col_stone)
		_add_box(_st_plaza_static, Vector3(0.45, 0.9, 1.5), Vector3(sx - 0.6, sy + 0.5, sz), 16.0, col_cap)

	# Right-side stone steps between houses (b_house_04 <-> b_house_05 alley & Chapel alley)
	for si in range(6):
		var sh_step := 0.24 + float(si) * 0.24
		var sx := 9.2 + float(si) * 0.46
		_add_box(_st_plaza_static, Vector3(0.54, sh_step, 2.2), Vector3(sx, 24.0 + sh_step * 0.5, -1.8), 0.0, col_stone if si % 2 == 0 else col_trim)
	for si in range(5):
		var step_h := 0.28 + float(si) * 0.28
		_add_box(_st_plaza_static, Vector3(2.4, step_h, 0.52), Vector3(11.4, 24.0 + step_h * 0.5, -10.2 - float(si) * 0.48), -18.0, col_cap if si % 2 == 0 else col_stone)

	if full_city_cliff_mode:
		# South Plaza Fortress Parapet & Retaining Rim along Z=7.55 (leaves SW stair gap -9.4..-6.2 & SE Elevator Skybridge gap 14.4..17.8 open!)
		var south_spans: Array[Vector2] = [Vector2(-11.8, -9.4), Vector2(-6.2, 14.4)]
		for span_v in south_spans:
			var sx0 := span_v.x
			var sx1 := span_v.y
			var sw := sx1 - sx0
			var smid := (sx0 + sx1) * 0.5
			_add_box(_st_plaza_static, Vector3(sw, 0.30, 0.46), Vector3(smid, 24.15, 7.55), 0.0, col_stone)
			_add_box(_st_plaza_static, Vector3(sw + 0.14, 0.14, 0.56), Vector3(smid, 24.92, 7.55), 0.0, col_cap)
			_add_box(_st_plaza_static, Vector3(sw + 0.24, 0.48, 0.78), Vector3(smid, 23.72, 7.55), 0.0, col_trim)
			var sbays := maxi(2, int(round(sw / 2.6)))
			for bi in range(sbays + 1):
				var bx := lerpf(sx0, sx1, float(bi) / float(sbays))
				_add_box(_st_plaza_static, Vector3(0.42, 1.05, 0.44), Vector3(bx, 24.52, 7.55), 0.0, col_stone)
				_add_box(_st_plaza_static, Vector3(0.52, 0.14, 0.54), Vector3(bx, 25.10, 7.55), 0.0, col_cap)
				if bi < sbays:
					for ki in range(4):
						var kx := lerpf(bx, lerpf(sx0, sx1, float(bi + 1) / float(sbays)), (float(ki) + 1.0) / 5.0)
						_add_box(_st_plaza_static, Vector3(0.14, 0.46, 0.14), Vector3(kx, 24.60, 7.55), 0.0, col_cap)


# ---------------------------------------------------------------------------
# 4. Off-Screen SW Balcony Shadow-Caster (Lets Balustrade Rim Catch Sun!)
# ---------------------------------------------------------------------------
func _build_offscreen_sw_shadow_caster() -> void:
	var st_sh := SurfaceTool.new()
	st_sh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col_s := Color("#888888")
	_add_box(st_sh, Vector3(4.2, 4.4, 7.6), Vector3(-14.6, 26.2, 9.6), 14.0, col_s)
	_add_box(st_sh, Vector3(3.8, 5.0, 5.2), Vector3(-13.0, 26.5, 11.8), 14.0, col_s)
	_add_box(st_sh, Vector3(2.8, 3.2, 5.2), Vector3(-13.8, 25.5, 4.8), 14.0, col_s)
	_commit_st(st_sh, "SWOffscreenShadowCaster", _plaza_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, GeometryInstance3D.GI_MODE_DISABLED)


# ---------------------------------------------------------------------------
# 5. Six Route B De-Lit Houses
# ---------------------------------------------------------------------------
func _build_route_b_houses() -> void:
	var loaded_list: Array[Dictionary] = []
	for spec_v in ROUTE_B_HOUSE_SPECS:
		var spec := spec_v as Dictionary
		var hid := str(spec["id"])
		var rb_path := str(spec["route_b"])
		var fb_path := str(spec["fallback"])
		var pos: Vector3 = spec["pos"] as Vector3
		var yaw_deg := float(spec["yaw_deg"])
		var rb_yaw := float(spec["route_b_yaw_offset"])
		var target_h := float(spec["target_h"])
		var plinth_h := float(spec["plinth_h"])
		if full_city_cliff_mode:
			if hid == "b_house_04":
				pos = Vector3(15.2, 24.0, -9.8)
				target_h = 6.0
			elif hid == "b_house_05":
				pos = Vector3(16.6, 24.0, -1.2)
				target_h = 5.8
			elif hid == "b_house_06":
				pos = Vector3(20.2, 24.8, -14.4)
				plinth_h = 1.8

		_add_box_local(_st_plaza_static, Vector3(4.8, plinth_h + 2.4, 4.4), pos + Vector3(0.0, (plinth_h - 2.4) * 0.5, 0.0), yaw_deg, Color("#988B78"))

		var inst := load_glb_node(rb_path)
		var used_fallback := false
		var actual_path := rb_path
		if inst == null:
			used_fallback = true
			actual_path = fb_path
			print("[C3A][FALLBACK] Missing Route B house '%s'; using Route A placeholder '%s'" % [rb_path, fb_path])
			inst = load_glb_node(fb_path)

		if inst != null:
			inst.name = "PlazaHouse_%s" % hid
			inst.position = pos + Vector3(0.0, plinth_h, 0.0)
			inst.rotation_degrees.y = yaw_deg + (0.0 if used_fallback else rb_yaw)
			_houses_root.add_child(inst)
			if used_fallback:
				VoxelTownBuilderScript.apply_voxel_material_standards(inst, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
			else:
				prepare_route_b_instance(inst)
			_set_gi_mode_recursive(inst, GeometryInstance3D.GI_MODE_STATIC)
			normalize_instance_to_height_and_ground(inst, target_h)

		loaded_list.append({
			"id": hid,
			"role": str(spec["role"]),
			"path": actual_path,
			"used_fallback": used_fallback,
		})

	_place_voxel_glb("res://assets/voxel_r11/buildings/bg_cottage_vox.glb", "EastHillCottage", Vector3(20.4, 24.4, -21.5), -28.0, 1.20, _houses_root, true)
	asset_load_status["houses"] = loaded_list


# ---------------------------------------------------------------------------
# 6. Giant Windmill (Creamy Ivory Plaster #EFE3CA without Grey Brick Mortar Lines!)
# ---------------------------------------------------------------------------
func _build_giant_windmill() -> void:
	var base := WINDMILL_BASE
	var col_stone_base := Color("#837869")
	var col_stucco_a := Color("#EFE3CA")
	var col_rib_wood := Color("#4A2F1D")
	var col_gallery := Color("#6E482C")
	var col_roof_a := Color("#AC462A")
	var col_roof_b := Color("#8F3620")
	var col_sail := Color("#F7EED8")

	# Grassy summit terrace & masonry plinth (uses _proc_mat)
	_add_box(_st_plaza_static, Vector3(15.0, 3.4, 12.5), Vector3(base.x, 25.1, base.z), 0.0, Color("#5A7E3C"))
	_add_frustum_24(_st_plaza_static, Vector3(base.x, base.y - 2.2, base.z), 3.85, 3.55, 2.3, 24, col_stone_base)
	_add_frustum_24(_st_plaza_static, base, 3.34, 3.12, 2.4, 24, col_stone_base)

	# Smooth creamy-ivory plaster drum + ribs + gallery + shingle roof (clean _stucco_wood_mat!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var drum_bot := base.y + 2.4
	var drum_h := 10.6
	_add_frustum_24(st, Vector3(base.x, drum_bot, base.z), 3.12, 2.18, drum_h, 24, col_stucco_a)

	for rbi in range(12):
		var ang := float(rbi) / 12.0 * TAU
		var dir_xz := Vector3(cos(ang), 0.0, sin(ang))
		var mid_r := 2.69
		var rib_pos := Vector3(base.x, drum_bot + drum_h * 0.5, base.z) + dir_xz * mid_r
		var tilt_axis := Vector3(-sin(ang), 0.0, cos(ang)).normalized()
		var rib_b := Basis(tilt_axis, deg_to_rad(-5.1)) * Basis(Vector3.UP, -ang)
		_add_box_basis(st, Vector3(0.16, drum_h + 0.15, 0.24), rib_pos, rib_b, col_rib_wood)

	_add_box(st, Vector3(0.36, 0.54, 0.14), Vector3(base.x - 0.55, base.y + 10.3, base.z + 2.38), -14.0, Color("#463020"))

	# Mid-drum overhanging bell gallery (tucked cleanly inside blade clearance radius) + 10 hanging brass bells
	var gal_y := base.y + 7.6
	_add_frustum_24(st, Vector3(base.x, gal_y - 0.14, base.z), 3.16, 3.22, 0.28, 24, col_gallery, true)
	for gi in range(16):
		var ang0 := float(gi) / 16.0 * TAU
		var ang1 := float(gi + 1) / 16.0 * TAU
		var am := (ang0 + ang1) * 0.5
		var p0 := Vector3(base.x + cos(ang0) * 3.14, gal_y + 0.88, base.z + sin(ang0) * 3.14)
		var p1 := Vector3(base.x + cos(ang1) * 3.14, gal_y + 0.88, base.z + sin(ang1) * 3.14)
		var mid_r := (p0 + p1) * 0.5
		var yaw_r := rad_to_deg(atan2(-(p1.z - p0.z), p1.x - p0.x))
		_add_box_local(st, Vector3((p1 - p0).length() + 0.06, 0.10, 0.12), mid_r, yaw_r, col_rib_wood)
		_add_box(st, Vector3(0.10, 0.82, 0.10), Vector3(p0.x, gal_y + 0.48, p0.z), 0.0, col_rib_wood)
		if gi % 2 == 0:
			var br_pos := Vector3(base.x + cos(am) * 2.62, gal_y - 0.48, base.z + sin(am) * 2.62)
			var br_b := Basis(Vector3(-sin(am), 0.0, cos(am)), deg_to_rad(30.0))
			_add_box_basis(st, Vector3(0.14, 1.10, 0.16), br_pos, br_b, col_rib_wood)

	var st_bells := SurfaceTool.new()
	st_bells.begin(Mesh.PRIMITIVE_TRIANGLES)
	for bi in range(10):
		var ang := float(bi) / 10.0 * TAU + 0.15
		var bx := base.x + cos(ang) * 2.94
		var bz := base.z + sin(ang) * 2.94
		_add_box(st, Vector3(0.08, 0.28, 0.08), Vector3(bx, gal_y - 0.28, bz), 0.0, col_rib_wood)
		_add_frustum_24(st_bells, Vector3(bx, gal_y - 0.88, bz), 0.26, 0.14, 0.50, 12, Color("#EAC04C"))
		_add_frustum_24(st_bells, Vector3(bx, gal_y - 0.94, bz), 0.30, 0.26, 0.10, 12, Color("#EAC04C"))
	_commit_st(st_bells, "WindmillGalleryBells", _landmarks_root, _brass_bell_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)

	var roof_bot := base.y + 13.0
	var roof_h := 4.4
	_add_frustum_24(st, Vector3(base.x, roof_bot - 0.12, base.z), 2.68, 2.25, 0.98, 24, col_roof_b)
	_add_frustum_24(st, Vector3(base.x, roof_bot + 0.82, base.z), 2.25, 1.25, 1.78, 24, col_roof_a)
	_add_frustum_24(st, Vector3(base.x, roof_bot + 2.58, base.z), 1.25, 0.14, 1.82, 24, col_roof_b)
	_add_box(st, Vector3(0.18, 0.72, 0.18), Vector3(base.x, roof_bot + roof_h + 0.22, base.z), 0.0, Color("#D6A542"))

	# Extended forward timber-and-iron axle housing connecting drum cleanly to rotor hub (prevents blade clipping)
	_add_box(st, Vector3(0.92, 0.92, 2.40), Vector3(base.x - 0.72, base.y + 13.8, base.z + 3.05), -16.0, col_rib_wood)

	_commit_st(st, "GiantWindmillTowerMesh", _landmarks_root, _stucco_wood_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)

	windmill_blades_pivot = Node3D.new()
	windmill_blades_pivot.name = "GiantWindmillSailRotor"
	windmill_blades_pivot.position = Vector3(base.x - 1.05, base.y + 13.8, base.z + 4.25)
	windmill_blades_pivot.rotation_degrees = Vector3(0.0, -16.0, 44.0)
	_landmarks_root.add_child(windmill_blades_pivot)

	var bst := SurfaceTool.new()
	bst.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_box(bst, Vector3(0.84, 0.84, 1.35), Vector3(0.0, 0.0, -0.28), 0.0, col_rib_wood)
	_add_box(bst, Vector3(0.54, 0.54, 0.44), Vector3(0.0, 0.0, 0.46), 0.0, Color("#D6A542"))

	for bi in range(4):
		var ang_deg := float(bi) * 90.0
		var br := Basis(Vector3.BACK, deg_to_rad(ang_deg))
		_add_box_basis(bst, Vector3(0.24, 7.60, 0.24), br * Vector3(0.0, 3.90, 0.14), br, col_rib_wood)
		var sail_b := br * Basis(Vector3.UP, deg_to_rad(8.0))
		_add_box_basis(bst, Vector3(1.80, 5.75, 0.07), br * Vector3(0.32, 4.65, 0.16), sail_b, col_sail)
		_add_box_basis(bst, Vector3(0.12, 5.85, 0.12), br * Vector3(1.22, 4.65, 0.16), sail_b, col_rib_wood)
		_add_box_basis(bst, Vector3(0.10, 5.85, 0.12), br * Vector3(-0.58, 4.65, 0.16), sail_b, col_rib_wood)
		_add_box_basis(bst, Vector3(1.88, 0.12, 0.12), br * Vector3(0.32, 7.55, 0.16), sail_b, col_rib_wood)
		_add_box_basis(bst, Vector3(1.88, 0.12, 0.12), br * Vector3(0.32, 1.75, 0.16), sail_b, col_rib_wood)
		for ri in range(6):
			var ry := 2.45 + float(ri) * 0.85
			_add_box_basis(bst, Vector3(1.80, 0.09, 0.11), br * Vector3(0.32, ry, 0.16), sail_b, col_rib_wood)

	_commit_st(bst, "GiantWindmillSailBladesMesh", windmill_blades_pivot, _stucco_wood_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_DYNAMIC)


func _build_cliff_chapel() -> void:
	_add_box(_st_plaza_static, Vector3(7.2, 3.0, 7.6), Vector3(CHAPEL_BASE.x, 24.6, CHAPEL_BASE.z), -26.0, Color("#A09280"))

	var chapel_b := Basis(Vector3.UP, deg_to_rad(-26.0))
	for si in range(4):
		var step_h: float = 2.0 - float(si) * 0.48
		var step_z: float = 3.9 + float(si) * 0.52
		var step_p: Vector3 = Vector3(CHAPEL_BASE.x, 24.0 + step_h * 0.5, CHAPEL_BASE.z) + chapel_b * Vector3(0.0, 0.0, step_z)
		_add_box_local(_st_plaza_static, Vector3(2.3, step_h, 0.60), step_p, -26.0, Color("#B4A690") if si % 2 == 0 else Color("#9C8E7A"))
	for side_x in [-1.45, 1.45]:
		var wall_p: Vector3 = Vector3(CHAPEL_BASE.x, 25.0, CHAPEL_BASE.z) + chapel_b * Vector3(side_x, 0.0, 4.6)
		_add_box_local(_st_plaza_static, Vector3(0.46, 2.0, 2.3), wall_p, -26.0, Color("#8C7E6D"))
		var shrub_p: Vector3 = Vector3(CHAPEL_BASE.x, 24.42, CHAPEL_BASE.z) + chapel_b * Vector3(side_x * 1.35, 0.0, 5.1)
		_add_box_local(_st_market, Vector3(0.85, 0.72, 0.85), shrub_p, -26.0 + side_x * 14.0, Color("#4A7D36"))
		_add_box_local(_st_market, Vector3(0.55, 0.55, 0.55), shrub_p + Vector3(0.12, 0.34, 0.08), -12.0, Color("#5E9642"))
	_place_voxel_glb(GLB_BARREL_FLOWERS, "ChapelStepBarrelL", Vector3(6.3, 24.0, -14.6), 18.0, 0.95, _market_root, true)
	_place_voxel_glb(GLB_BARREL_FLOWERS, "ChapelStepBarrelR", Vector3(9.6, 24.0, -13.4), -32.0, 0.95, _market_root, true)

	var use_s3_chapel := full_city_cliff_mode and ResourceLoader.exists(GLB_S3_CHAPEL_SUMMIT)
	var chapel_path := GLB_S3_CHAPEL_SUMMIT if use_s3_chapel else GLB_CHAPEL
	var chapel := load_glb_node(chapel_path)
	if chapel == null and use_s3_chapel:
		use_s3_chapel = false
		chapel_path = GLB_CHAPEL
		chapel = load_glb_node(GLB_CHAPEL)
	if chapel != null:
		chapel.name = "CliffsideWindbellChapel"
		chapel.position = CHAPEL_BASE
		chapel.rotation_degrees.y = -26.0 + (s3_chapel_yaw_offset if use_s3_chapel else 0.0)
		_landmarks_root.add_child(chapel)
		if use_s3_chapel:
			prepare_route_b_instance(chapel)
		else:
			VoxelTownBuilderScript.apply_voxel_material_standards(chapel, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		_set_gi_mode_recursive(chapel, GeometryInstance3D.GI_MODE_STATIC)
		normalize_instance_to_height_and_ground(chapel, 10.6 if use_s3_chapel else 9.6)
		asset_load_status["chapel"] = {"path": chapel_path, "loaded": true, "used_s3_route_b": use_s3_chapel}
	else:
		asset_load_status["chapel"] = {"path": chapel_path, "loaded": false, "used_s3_route_b": false}


# ---------------------------------------------------------------------------
# 7. Octagonal Turquoise Fountain (Slightly Enlarged Basin for Hero Anchor)
# ---------------------------------------------------------------------------
func _build_octagonal_fountain() -> void:
	var c := FOUNTAIN_CENTER
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col_stone := Color("#B8AC9A")
	var col_trim := Color("#D1C4B0")
	var col_dark := Color("#8A7E6E")

	for si in range(8):
		var a := float(si) / 8.0 * TAU + PI / 8.0
		var p_wall := Vector3(c.x + cos(a) * 2.12, c.y + 0.30, c.z + sin(a) * 2.12)
		var yaw_d := rad_to_deg(-a) + 90.0
		_add_box_local(st, Vector3(1.78, 0.58, 0.36), p_wall, yaw_d, col_stone)
		_add_box_local(st, Vector3(1.86, 0.14, 0.44), p_wall + Vector3(0.0, 0.32, 0.0), yaw_d, col_trim)

	_add_box(st, Vector3(3.65, 0.14, 3.65), Vector3(c.x, c.y + 0.08, c.z), 22.5, col_dark)
	_add_box(st, Vector3(1.02, 1.22, 1.02), Vector3(c.x, c.y + 0.68, c.z), 22.5, col_stone)
	for rot_a in [0.0, 45.0]:
		_add_box(st, Vector3(1.68, 0.24, 1.68), Vector3(c.x, c.y + 1.34, c.z), rot_a, col_trim)
	_add_box(st, Vector3(0.62, 0.76, 0.62), Vector3(c.x, c.y + 1.80, c.z), 0.0, col_stone)
	for rot_a in [0.0, 45.0]:
		_add_box(st, Vector3(0.98, 0.20, 0.98), Vector3(c.x, c.y + 2.22, c.z), rot_a, col_trim)
	_add_box(st, Vector3(0.32, 0.58, 0.32), Vector3(c.x, c.y + 2.58, c.z), 0.0, col_trim)
	_commit_st(st, "OctagonalFountainStoneMesh", _market_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)

	var st_w := SurfaceTool.new()
	st_w.begin(Mesh.PRIMITIVE_TRIANGLES)
	for rot_a in [0.0, 45.0]:
		_add_box(st_w, Vector3(3.38, 0.08, 3.38), Vector3(c.x, c.y + 0.44, c.z), rot_a, Color("#2CB0BE"))
		_add_box(st_w, Vector3(1.36, 0.06, 1.36), Vector3(c.x, c.y + 1.48, c.z), rot_a, Color("#40C4D0"))
		_add_box(st_w, Vector3(0.74, 0.05, 0.74), Vector3(c.x, c.y + 2.34, c.z), rot_a, Color("#5CD8E2"))
	for fi in range(8):
		var fa := float(fi) / 8.0 * TAU + PI / 8.0
		var fp := Vector3(c.x + cos(fa) * 1.56, c.y + 0.485, c.z + sin(fa) * 1.56)
		_add_box_local(st_w, Vector3(1.24, 0.03, 0.14), fp, rad_to_deg(-fa) + 90.0, Color("#C6F2F6"))
	for rot_a in [0.0, 45.0]:
		_add_box(st_w, Vector3(1.40, 0.06, 1.40), Vector3(c.x, c.y + 0.475, c.z), rot_a, Color("#C6F2F6"))
	for ci in range(4):
		var ca := float(ci) / 4.0 * TAU + 0.4
		_add_box_local(st_w, Vector3(0.32, 0.96, 0.10), Vector3(c.x + cos(ca) * 0.80, c.y + 0.96, c.z + sin(ca) * 0.80), rad_to_deg(-ca) + 90.0, Color("#B4ECEF"))
		_add_box_local(st_w, Vector3(0.22, 0.82, 0.09), Vector3(c.x + cos(ca) * 0.46, c.y + 1.84, c.z + sin(ca) * 0.46), rad_to_deg(-ca) + 90.0, Color("#C8F2F6"))
	_commit_st(st_w, "OctagonalFountainWaterMesh", _market_root, _fountain_water_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)

	var p_mat := StandardMaterial3D.new()
	p_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	p_mat.albedo_color = Color("#D8F6FA", 0.80)
	var drop_mesh := BoxMesh.new()
	drop_mesh.size = Vector3(0.055, 0.055, 0.055)
	drop_mesh.material = p_mat

	var spray := CPUParticles3D.new()
	spray.name = "FountainSprayParticles"
	spray.position = c + Vector3(0.0, 2.86, 0.0)
	spray.amount = 36
	spray.lifetime = 0.85
	spray.preprocess = 1.0
	spray.mesh = drop_mesh
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	spray.emission_sphere_radius = 0.18
	spray.direction = Vector3(0.0, 1.0, 0.0)
	spray.spread = 36.0
	spray.gravity = Vector3(0.0, -4.6, 0.0)
	spray.initial_velocity_min = 0.9
	spray.initial_velocity_max = 1.6
	spray.emitting = true
	_market_root.add_child(spray)

	prop_collider_specs.append({
		"id": "PlazaOctagonalFountain",
		"tier": "+24m",
		"shape": "cylinder",
		"radius": 2.32,
		"height": 2.80,
		"pos": c + Vector3(0.0, 1.40, 0.0),
		"yaw": 0.0,
	})


# ---------------------------------------------------------------------------
# 8. Market Tents & Handcarts (Removed Boxy Bottom-Right Stall; Added Corner Goods)
# ---------------------------------------------------------------------------
func _build_market_tents_and_carts() -> void:
	# Split each tent/pavilion/cart into its own MeshInstance3D so camera occlusion can fade individual tents cleanly!
	# 1. Left-front colorful striped conical pavilion inside balustrade corner
	var st_t0 := _begin_st()
	_build_striped_conical_pavilion_st(st_t0, Vector3(-8.4, 24.0, 1.0), 2.8, 2.75, 18.0, [
		Color("#D63E2E"), Color("#F2C438"), Color("#2A72B8"), Color("#2E9E8E")
	])
	var mi_t0 := _commit_st(st_t0, "PlazaMarketTent_0_ConicalWest", _market_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	prop_collider_specs.append({"id": "PlazaMarketTent_0", "tier": "+24m", "shape": "box", "pos": Vector3(-8.4, 25.1, 1.0), "size": Vector3(2.4, 2.2, 2.0), "yaw": 18.0, "occluder_meshes": [mi_t0]})
	_add_fruit_crate_cluster(Vector3(-7.0, 24.0, 2.2), 16.0, true)
	_add_fruit_crate_cluster(Vector3(-8.2, 24.0, 2.4), 6.0, true)
	_add_fruit_crate_cluster(Vector3(-9.8, 24.0, 2.6), 24.0, true)

	# 2. Purple-and-white striped handcart behind Pavilion #1
	var st_t1 := _begin_st()
	_build_striped_market_cart_st(st_t1, Vector3(-6.2, 24.0, -2.5), 2.3, 2.2, 28.0, Color("#8E52A8"), Color("#F6EFE2"))
	var mi_t1 := _commit_st(st_t1, "PlazaMarketCart_1_Purple", _market_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	prop_collider_specs.append({"id": "PlazaMarketCart_1", "tier": "+24m", "shape": "box", "pos": Vector3(-6.2, 25.1, -2.5), "size": Vector3(2.2, 2.2, 1.45), "yaw": 28.0, "occluder_meshes": [mi_t1]})

	# 3. Center-back olive-green 4-corner tent in front of Building D
	var st_t2 := _begin_st()
	_build_four_corner_tent_st(st_t2, Vector3(0.2, 24.0, -8.8), 2.8, 2.6, 6.0, Color("#6C8E2E"), Color("#4B641E"))
	var mi_t2 := _commit_st(st_t2, "PlazaMarketTent_2_Olive", _market_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	prop_collider_specs.append({"id": "PlazaMarketTent_2", "tier": "+24m", "shape": "box", "pos": Vector3(0.2, 25.1, -8.8), "size": Vector3(2.5, 2.2, 2.3), "yaw": 6.0, "occluder_meshes": [mi_t2]})
	_add_fruit_crate_cluster(Vector3(-1.4, 24.0, -7.8), 12.0, false)

	# 4. Mid-right red-and-yellow striped handcart
	var st_t3 := _begin_st()
	_build_striped_market_cart_st(st_t3, Vector3(5.2, 24.0, -5.8), 2.5, 2.25, -42.0, Color("#D63C2C"), Color("#F4C834"))
	var mi_t3 := _commit_st(st_t3, "PlazaMarketCart_3_RedGold", _market_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	prop_collider_specs.append({"id": "PlazaMarketCart_3", "tier": "+24m", "shape": "box", "pos": Vector3(5.2, 25.1, -5.8), "size": Vector3(2.35, 2.2, 1.45), "yaw": -42.0, "occluder_meshes": [mi_t3]})

	# 5. Mid-right cyan-turquoise-and-white striped handcart
	var st_t4 := _begin_st()
	_build_striped_market_cart_st(st_t4, Vector3(6.8, 24.0, -2.0), 2.5, 2.2, -55.0, Color("#2EA6AE"), Color("#F5EFE0"))
	var mi_t4 := _commit_st(st_t4, "PlazaMarketCart_4_Cyan", _market_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	prop_collider_specs.append({"id": "PlazaMarketCart_4", "tier": "+24m", "shape": "box", "pos": Vector3(6.8, 25.1, -2.0), "size": Vector3(2.35, 2.2, 1.45), "yaw": -55.0, "occluder_meshes": [mi_t4]})

	# 6. Front-right lime-green-and-cream striped wooden stall
	var st_t5 := _begin_st()
	_build_striped_gable_stall_st(st_t5, Vector3(7.4, 24.0, 1.8), 2.3, 2.15, -74.0, Color("#6BA832"), Color("#EDE3C6"))
	var mi_t5 := _commit_st(st_t5, "PlazaMarketStall_5_Lime", _market_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	prop_collider_specs.append({"id": "PlazaMarketStall_5", "tier": "+24m", "shape": "box", "pos": Vector3(7.4, 25.0, 1.8), "size": Vector3(2.15, 2.0, 1.45), "yaw": -74.0, "occluder_meshes": [mi_t5]})

	# 7. Bottom-right yellow-blue striped conical pavilion
	var st_t6 := _begin_st()
	_build_striped_conical_pavilion_st(st_t6, Vector3(4.2, 24.0, 4.4), 2.8, 2.60, -24.0, [
		Color("#EBB828"), Color("#2468A8"), Color("#EBB828"), Color("#2468A8")
	])
	var mi_t6 := _commit_st(st_t6, "PlazaMarketTent_6_GoldBlue", _market_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	prop_collider_specs.append({"id": "PlazaMarketTent_6", "tier": "+24m", "shape": "box", "pos": Vector3(4.2, 25.1, 4.4), "size": Vector3(2.4, 2.2, 2.0), "yaw": -24.0, "occluder_meshes": [mi_t6]})
	_add_fruit_crate_cluster(Vector3(2.8, 24.0, 4.8), -16.0, true)

	# 8. Compact colorful red-white striped produce handcart peeking neatly at bottom-center-right
	var st_t7 := _begin_st()
	_build_striped_market_cart_st(st_t7, Vector3(1.6, 24.0, 6.5), 2.3, 2.05, 8.0, Color("#D84A3A"), Color("#F5EFE0"))
	var mi_t7 := _commit_st(st_t7, "PlazaMarketCart_7_RedWhite", _market_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	prop_collider_specs.append({"id": "PlazaMarketCart_7", "tier": "+24m", "shape": "box", "pos": Vector3(1.6, 25.0, 6.5), "size": Vector3(2.2, 2.0, 1.4), "yaw": 8.0, "occluder_meshes": [mi_t7]})

	var barrel_spots: Array[Vector3] = [
		Vector3(-10.4, 24.0, 2.0), Vector3(-9.4, 24.0, 2.6), Vector3(-5.0, 24.0, -4.4),
		Vector3(-2.4, 24.0, -9.2), Vector3(2.8, 24.0, -9.0), Vector3(6.8, 24.0, -7.8),
		Vector3(8.2, 24.0, -0.2), Vector3(8.4, 24.0, 3.8), Vector3(3.6, 24.0, 2.6),
	]
	for bi in range(barrel_spots.size()):
		var bp: Vector3 = barrel_spots[bi]
		_add_box(_st_market, Vector3(0.56, 0.72, 0.56), bp + Vector3(0.0, 0.36, 0.0), 12.0, Color("#7D5230"))
		_add_box(_st_market, Vector3(0.60, 0.10, 0.60), bp + Vector3(0.0, 0.54, 0.0), 12.0, Color("#4A3E36"))
		_add_box(_st_market, Vector3(0.36, 0.44, 0.36), bp + Vector3(0.52, 0.22, 0.18), -18.0, Color("#C46E44"))
		prop_collider_specs.append({"id": "PlazaBarrelCluster_%d" % bi, "tier": "+24m", "shape": "box", "pos": bp + Vector3(0.22, 0.40, 0.08), "size": Vector3(1.06, 0.80, 0.78), "yaw": 6.0})


func _build_striped_conical_pavilion_st(st: SurfaceTool, pos: Vector3, width_m: float, height_m: float, yaw_deg: float, stripe_cols: Array[Color]) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var col_wood := Color("#6E482C")
	for sx in [-width_m * 0.38, width_m * 0.38]:
		for sz in [-width_m * 0.38, width_m * 0.38]:
			_add_box_local(st, Vector3(0.12, height_m * 0.62, 0.12), pos + b * Vector3(sx, height_m * 0.31, sz), yaw_deg, col_wood)
	_add_box_local(st, Vector3(width_m * 0.78, 0.72, width_m * 0.54), pos + b * Vector3(0.0, 0.36, 0.0), yaw_deg, Color("#8A5B36"))

	var eave_y := height_m * 0.60
	var cone_h := height_m * 0.44
	var radius := width_m * 0.56
	_add_cone_pavilion_canopy(st, pos + Vector3(0.0, eave_y, 0.0), radius, cone_h, 12, yaw_deg, stripe_cols)
	_add_box_local(st, Vector3(0.18, 0.24, 0.18), pos + Vector3(0.0, eave_y + cone_h + 0.08, 0.0), yaw_deg, Color("#E5B842"))


func _build_four_corner_tent_st(st: SurfaceTool, pos: Vector3, width_m: float, height_m: float, yaw_deg: float, col_main: Color, col_trim: Color) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	for sx in [-width_m * 0.42, width_m * 0.42]:
		for sz in [-width_m * 0.42, width_m * 0.42]:
			_add_box_local(st, Vector3(0.14, height_m * 0.64, 0.14), pos + b * Vector3(sx, height_m * 0.32, sz), yaw_deg, Color("#5E3E26"))
	_add_box_local(st, Vector3(width_m * 0.72, 0.72, width_m * 0.48), pos + b * Vector3(0.0, 0.36, 0.0), yaw_deg, Color("#8C5D38"))
	for ti in range(5):
		var frac := float(ti) / 4.0
		var tw := lerpf(width_m + 0.2, 0.35, frac)
		var cy := height_m * 0.62 + frac * height_m * 0.36
		_add_box_local(st, Vector3(tw, 0.22, tw * 0.94), pos + b * Vector3(0.0, cy, 0.0), yaw_deg, col_trim if ti == 0 else col_main)


func _build_striped_market_cart_st(st: SurfaceTool, pos: Vector3, width_m: float, height_m: float, yaw_deg: float, col_a: Color, col_b: Color) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var col_wood := Color("#784E2E")
	var col_trim := Color("#4A2F1C")
	_add_box_local(st, Vector3(width_m * 0.86, 0.48, 1.25), pos + b * Vector3(0.0, 0.62, 0.0), yaw_deg, col_wood)
	for sz_r in [-0.63, 0.63]:
		_add_box_local(st, Vector3(width_m * 0.88, 0.12, 0.08), pos + b * Vector3(0.0, 0.84, sz_r), yaw_deg, col_trim)
	for sx_r in [-width_m * 0.43, width_m * 0.43]:
		_add_box_local(st, Vector3(0.08, 0.48, 1.29), pos + b * Vector3(sx_r, 0.64, 0.0), yaw_deg, col_trim)
	for sx in [-width_m * 0.32, width_m * 0.32]:
		for sz in [-0.68, 0.68]:
			_add_box_local(st, Vector3(0.68, 0.68, 0.12), pos + b * Vector3(sx, 0.34, sz), yaw_deg, Color("#4E321E"))
			_add_box_local(st, Vector3(0.20, 0.20, 0.16), pos + b * Vector3(sx, 0.34, sz), yaw_deg, Color("#C49A56"))
	_add_box_local(st, Vector3(0.65, 0.10, 0.10), pos + b * Vector3(-width_m * 0.56, 0.68, -0.35), yaw_deg, col_wood)
	_add_box_local(st, Vector3(0.65, 0.10, 0.10), pos + b * Vector3(-width_m * 0.56, 0.68, 0.35), yaw_deg, col_wood)

	for sx in [-width_m * 0.38, width_m * 0.38]:
		for sz in [-0.55, 0.55]:
			_add_box_local(st, Vector3(0.11, height_m * 0.64, 0.11), pos + b * Vector3(sx, 0.85 + height_m * 0.26, sz), yaw_deg, col_wood)
	var stripes := 7
	var sw := (width_m + 0.24) / float(stripes)
	for si in range(stripes):
		var ox := -width_m * 0.5 - 0.12 + (float(si) + 0.5) * sw
		var col := col_a if (si % 2 == 0) else col_b
		_add_box_basis(st, Vector3(sw + 0.01, 0.16, 1.56), pos + b * Vector3(ox, height_m - 0.15, 0.0), b * Basis(Vector3.RIGHT, deg_to_rad(10.0)), col)

	_add_box_local(st, Vector3(0.60, 0.26, 0.48), pos + b * Vector3(-0.36, 0.98, 0.0), yaw_deg, Color("#D94232"))
	_add_box_local(st, Vector3(0.60, 0.26, 0.48), pos + b * Vector3(0.36, 0.98, 0.0), yaw_deg, Color("#E2AE52"))


func _build_striped_gable_stall_st(st: SurfaceTool, pos: Vector3, width_m: float, height_m: float, yaw_deg: float, col_a: Color, col_b: Color) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var col_wood := Color("#6E482C")
	for sx in [-width_m * 0.40, width_m * 0.40]:
		for sz in [-0.62, 0.62]:
			_add_box_local(st, Vector3(0.12, height_m * 0.80, 0.12), pos + b * Vector3(sx, height_m * 0.40, sz), yaw_deg, col_wood)
	_add_box_local(st, Vector3(width_m * 0.82, 0.68, 0.88), pos + b * Vector3(0.0, 0.34, 0.0), yaw_deg, Color("#8E5E36"))
	var stripes := 7
	var sw := (width_m + 0.20) / float(stripes)
	for si in range(stripes):
		var ox := -width_m * 0.5 - 0.10 + (float(si) + 0.5) * sw
		var col := col_a if (si % 2 == 0) else col_b
		_add_box_basis(st, Vector3(sw + 0.01, 0.15, 1.66), pos + b * Vector3(ox, height_m * 0.86, 0.0), b * Basis(Vector3.RIGHT, deg_to_rad(14.0)), col)


func _add_fruit_crate_cluster(pos: Vector3, yaw_deg: float, include_apples: bool) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	_add_box_local(_st_market, Vector3(0.62, 0.42, 0.54), pos + b * Vector3(0.0, 0.21, 0.0), yaw_deg, Color("#8E5F38"))
	_add_box_local(_st_market, Vector3(0.58, 0.38, 0.52), pos + b * Vector3(0.68, 0.19, 0.12), yaw_deg + 14.0, Color("#9E6D42"))
	if include_apples:
		_add_box_local(_st_market, Vector3(0.48, 0.16, 0.42), pos + b * Vector3(0.0, 0.46, 0.0), yaw_deg, Color("#EE3B2E"))
		_add_box_local(_st_market, Vector3(0.44, 0.16, 0.40), pos + b * Vector3(0.68, 0.42, 0.12), yaw_deg + 14.0, Color("#76C83A"))
		_add_box_local(_st_market, Vector3(0.46, 0.32, 0.40), pos + b * Vector3(0.32, 0.16, -0.44), yaw_deg - 10.0, Color("#9E6D42"))
		_add_box_local(_st_market, Vector3(0.38, 0.14, 0.32), pos + b * Vector3(0.32, 0.36, -0.44), yaw_deg - 10.0, Color("#F6CE3A"))
	else:
		_add_box_local(_st_market, Vector3(0.46, 0.16, 0.38), pos + b * Vector3(0.0, 0.46, 0.0), yaw_deg, Color("#E0AE56"))
	prop_collider_specs.append({"id": "PlazaFruitCrate_%d_%d" % [roundi(pos.x * 10.0), roundi(pos.z * 10.0)], "tier": "+24m", "shape": "box", "pos": pos + b * Vector3(0.32, 0.28, -0.05), "size": Vector3(1.36, 0.58, 1.05), "yaw": yaw_deg})


# ---------------------------------------------------------------------------
# 9. Pennant Flag Ropes + Vertical Street Banners
# ---------------------------------------------------------------------------
func _build_pennant_ropes_and_banners() -> void:
	_add_catenary_pennant_rope(Vector3(5.2, 26.8, -12.6), Vector3(8.8, 26.8, -9.0))
	_add_catenary_pennant_rope(Vector3(9.4, 28.8, -3.2), Vector3(9.6, 28.4, 0.2))

	var banner_specs: Array[Array] = [
		[Vector3(-3.4, 26.8, -12.5), 12.0, Color("#C9362C")],
		[Vector3(-2.2, 26.8, -12.2), 12.0, Color("#E8B432")],
		[Vector3(2.4,  27.2, -12.2), -8.0, Color("#2E8E5A")],
		[Vector3(3.6,  27.2, -12.1), -8.0, Color("#C9362C")],
		[Vector3(8.4,  26.8, 2.2), -78.0, Color("#D8402E")],
		[Vector3(8.5,  26.8, 3.4), -78.0, Color("#E6B836")],
	]
	for bs_v in banner_specs:
		var bs := bs_v as Array
		_add_box_local(_st_market, Vector3(0.32, 1.05, 0.08), bs[0] as Vector3, float(bs[1]), bs[2] as Color)


func _add_catenary_pennant_rope(p0: Vector3, p1: Vector3) -> void:
	var span := p1 - p0
	var slen := span.length()
	var yaw := rad_to_deg(atan2(-span.z, span.x))
	_add_box_local(_st_market, Vector3(slen, 0.05, 0.05), (p0 + p1) * 0.5 - Vector3(0.0, 0.14, 0.0), yaw, Color("#4A3422"))
	var cols: Array[Color] = [
		Color("#D93E32"), Color("#F2C43C"), Color("#2E78B8"),
		Color("#3CA25E"), Color("#D93E32"), Color("#F2C43C"),
	]
	for i in range(cols.size()):
		var t := lerpf(0.10, 0.90, float(i) / float(cols.size() - 1))
		var cp := p0.lerp(p1, t)
		var sag := sin(t * PI) * 0.42
		_add_box_local(_st_market, Vector3(0.38, 0.56, 0.07), cp - Vector3(0.0, 0.34 + sag, 0.0), yaw, cols[i])


# ---------------------------------------------------------------------------
# 10. Oaks, Flower Boxes & Edge Grass Tufts
# ---------------------------------------------------------------------------
func _build_trees_flowers_and_grass() -> void:
	# Left Oak frames the left foot of Windmill behind b_house_01
	_place_voxel_glb(GLB_OAK_TREE, "PlazaOakLeftWindmill", Vector3(-2.4, 25.4, -24.8), 22.0, 1.08, _market_root, true)
	# Softens the old Chapel's wide left terracotta wing until new s3_b_chapel_summit lands in 3D
	_place_voxel_glb(GLB_OAK_TREE, "PlazaOakChapelLeft", Vector3(6.2, 25.4, -17.0), 14.0, 1.24, _market_root, true)
	_place_voxel_glb(GLB_OAK_TREE, "PlazaOakRightChapel", Vector3(19.0, 25.0, -18.0), -35.0, 1.18, _market_root, true)

	for bi in range(5):
		_add_box(_st_market, Vector3(1.2, 1.0, 1.1), Vector3(-7.4 + float(bi) * 0.52, 24.45, -8.8 - float(bi) * 1.15), float(bi) * 24.0, Color("#477834"))

	var flower_barrels: Array[Vector3] = [
		Vector3(-11.4, 24.0, 2.8), Vector3(-10.4, 24.0, 2.0), Vector3(-9.2, 24.0, -1.4),
		Vector3(-8.0, 24.0, -5.6), Vector3(-7.2, 24.0, -8.4), Vector3(-8.4, 24.0, 2.8),
		Vector3(8.4, 24.0, -3.6), Vector3(8.6, 24.0, 0.4),
	]
	for fi in range(flower_barrels.size()):
		_place_voxel_glb(GLB_BARREL_FLOWERS, "PlazaFlowerBarrel_%d" % fi, flower_barrels[fi], float(fi) * 35.0, 1.0, _market_root, true)

	var box_spots: Array[Array] = [
		[Vector3(-11.8, 24.0, 3.6), 18.0],
		[Vector3(-10.8, 24.0, 2.6), 14.0],
		[Vector3(-9.8, 24.0, 2.0), 12.0],
		[Vector3(-7.0, 24.0, 2.4), 18.0],
		[Vector3(10.2, 26.1, -15.4), -26.0],
	]
	for bxi in range(box_spots.size()):
		var bx := box_spots[bxi] as Array
		var bp: Vector3 = bx[0] as Vector3
		var byaw := float(bx[1])
		_add_box_local(_st_market, Vector3(1.15, 0.36, 0.46), bp + Vector3(0.0, 0.18, 0.0), byaw, Color("#7A4D2E"))
		_add_box_local(_st_market, Vector3(1.02, 0.18, 0.36), bp + Vector3(0.0, 0.41, 0.0), byaw, Color("#56903B"))
		_add_box_local(_st_market, Vector3(0.32, 0.18, 0.26), bp + Vector3(-0.24, 0.50, 0.0), byaw, Color("#F26692"))
		_add_box_local(_st_market, Vector3(0.30, 0.18, 0.26), bp + Vector3(0.22, 0.50, 0.04), byaw, Color("#F9D63E"))
		prop_collider_specs.append({"id": "PlazaFlowerBox_%d" % bxi, "tier": "+24m", "shape": "box", "pos": bp + Vector3(0.0, 0.28, 0.0), "size": Vector3(1.18, 0.56, 0.50), "yaw": byaw})

	var grass_spots: Array[Vector3] = [
		Vector3(-12.6, 24.0, 4.4), Vector3(-11.0, 24.0, 2.8), Vector3(-9.8, 24.0, -0.4),
		Vector3(-8.8, 24.0, -3.8), Vector3(-7.4, 24.0, -7.2), Vector3(-6.2, 24.0, -11.4),
		Vector3(8.9, 24.0, -8.5),
	]
	for gi in range(grass_spots.size()):
		_place_voxel_glb(GLB_GRASS_PATCH, "PlazaEdgeGrass_%d" % gi, grass_spots[gi], float(gi) * 42.0, 1.15, _market_root, false)

	_place_voxel_glb(GLB_TAVERN_TABLE, "LeftBalustradeTable", Vector3(-8.2, 24.0, -3.8), 16.0, 1.0, _market_root, true)
	_place_voxel_glb(GLB_BENCH, "PlazaBenchNorth", Vector3(2.2, 24.0, -11.4), 12.0, 1.0, _market_root, true)


# ---------------------------------------------------------------------------
# 11. Six Slender Iron Street Lamps with Warm Glowing Cores & OmniLight3D Pools
# ---------------------------------------------------------------------------
func _build_iron_street_lamps() -> void:
	var lamp_positions: Array[Vector3] = [
		Vector3(-11.2, 24.0, 3.0),  # Left-front corner bastion lamp illuminating cool shadow foreground
		Vector3(-10.2, 24.0, 0.8),  # Beside Pavilion #1
		Vector3(-9.2,  24.0, -1.8), # Left balustrade mid
		Vector3(-3.8,  24.0, -5.8), # Plaza center-left mid lane
		Vector3(-4.4,  24.0, 2.6),  # Foreground center-left clear of fountain
		Vector3(3.4,   24.0, -8.2), # Back-right in front of Building D/E alley
	]
	var st_iron := SurfaceTool.new()
	st_iron.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_outer := SurfaceTool.new()
	st_outer.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_core := SurfaceTool.new()
	st_core.begin(Mesh.PRIMITIVE_TRIANGLES)

	var col_iron := Color("#23252C")
	for li in range(lamp_positions.size()):
		var lp: Vector3 = lamp_positions[li]
		prop_collider_specs.append({"id": "PlazaIronLamp_%d" % li, "tier": "+24m", "shape": "cylinder", "radius": 0.22, "height": 2.85, "pos": lp + Vector3(0.0, 1.42, 0.0), "yaw": 0.0})
		_add_box(st_iron, Vector3(0.28, 0.24, 0.28), lp + Vector3(0.0, 0.12, 0.0), 0.0, col_iron)
		_add_box(st_iron, Vector3(0.08, 2.26, 0.08), lp + Vector3(0.0, 1.25, 0.0), 0.0, col_iron)
		_add_box(st_iron, Vector3(0.26, 0.05, 0.26), lp + Vector3(0.0, 2.38, 0.0), 0.0, col_iron)
		for sx in [-0.10, 0.10]:
			for sz in [-0.10, 0.10]:
				_add_box(st_iron, Vector3(0.025, 0.30, 0.025), lp + Vector3(sx, 2.55, sz), 0.0, col_iron)
		_add_box(st_iron, Vector3(0.32, 0.07, 0.32), lp + Vector3(0.0, 2.72, 0.0), 0.0, col_iron)
		_add_box(st_iron, Vector3(0.16, 0.11, 0.16), lp + Vector3(0.0, 2.80, 0.0), 0.0, col_iron)

		_add_box(st_outer, Vector3(0.18, 0.24, 0.18), lp + Vector3(0.0, 2.55, 0.0), 0.0, Color("#FFAA32"))
		_add_box(st_core, Vector3(0.11, 0.16, 0.11), lp + Vector3(0.0, 2.56, 0.0), 0.0, Color("#FFF4B2"))

		var omni := OmniLight3D.new()
		omni.name = "LampWarmGlow_%d" % li
		omni.position = lp + Vector3(0.0, 2.55, 0.0)
		omni.light_color = Color("#FFAA3D")
		omni.light_energy = 1.85
		omni.omni_range = 6.2
		omni.omni_attenuation = 1.45
		omni.shadow_enabled = false
		omni.distance_fade_enabled = true
		omni.distance_fade_begin = 32.0
		omni.distance_fade_length = 12.0
		_lamps_root.add_child(omni)
		lamp_lights.append(omni)

	var iron_mat := StandardMaterial3D.new()
	iron_mat.albedo_color = Color("#24262E")
	iron_mat.roughness = 0.72
	iron_mat.metallic = 0.35
	_commit_st(st_iron, "SlenderIronLampPosts", _lamps_root, iron_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	_commit_st(st_outer, "LampEmberHalos", _lamps_root, _flame_outer_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)
	_commit_st(st_core, "LampEmberCores", _lamps_root, _flame_core_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)


# ---------------------------------------------------------------------------
# 12. Ten 2.6-Head-Body Chibi Villagers
# ---------------------------------------------------------------------------
func _build_ten_chibi_villagers() -> void:
	var villager_specs: Array[Dictionary] = [
		{"prefix": "villager_01", "fallback": "aren", "pos": Vector3(-3.0, 24.0, 1.8),  "yaw": 68.0,  "motion": "walk"},
		{"prefix": "villager_02", "fallback": "mia",  "pos": Vector3(2.2, 24.0, 2.4),   "yaw": -55.0, "motion": "idle"},
		{"prefix": "villager_05", "fallback": "aren", "pos": Vector3(-1.4, 24.0, 3.6),  "yaw": 125.0, "motion": "walk"},
		{"prefix": "villager_08", "fallback": "aren", "pos": Vector3(-8.8, 24.0, -2.6), "yaw": 82.0,  "motion": "idle"},
		{"prefix": "villager_03", "fallback": "lina", "pos": Vector3(-5.2, 24.0, -1.2), "yaw": -28.0, "motion": "idle"},
		{"prefix": "villager_04", "fallback": "lina", "pos": Vector3(-0.9, 24.0, -5.8), "yaw": 74.0,  "motion": "idle"},
		{"prefix": "villager_06", "fallback": "mia",  "pos": Vector3(0.3, 24.0, -5.6),  "yaw": -105.0,"motion": "idle"},
		{"prefix": "villager_07", "fallback": "lina", "pos": Vector3(4.2, 24.0, -3.6),  "yaw": 35.0,  "motion": "idle"},
		{"prefix": "aren",        "fallback": "aren", "pos": Vector3(5.6, 24.0, 0.2),   "yaw": -42.0, "motion": "idle"},
		{"prefix": "mia",         "fallback": "mia",  "pos": Vector3(8.0, 24.0, 3.0),   "yaw": -62.0, "motion": "idle"},
	]

	var loaded_villagers: Array[Dictionary] = []
	for idx in range(villager_specs.size()):
		var vs: Dictionary = villager_specs[idx]
		var pref := str(vs["prefix"])
		if playable_cast_active and pref in ["aren", "mia"]:
			continue
		var fb_id := str(vs["fallback"])
		var fb_path := str(CHIBI_HERO_CAST.get(fb_id, CHIBI_HERO_CAST["aren"]))
		var resolved_path := _resolve_villager_glb_path(pref, fb_path)
		var is_fallback: bool = (resolved_path == fb_path) and not (pref in ["aren", "lina", "mia"])

		var model := load_glb_node(resolved_path)
		if model == null and resolved_path != fb_path:
			resolved_path = fb_path
			is_fallback = true
			model = load_glb_node(fb_path)
		if model == null:
			continue

		var holder := Node3D.new()
		holder.name = "PlazaVillager_%02d_%s" % [idx + 1, pref]
		holder.position = vs["pos"] as Vector3
		holder.rotation_degrees.y = float(vs["yaw"])
		_villagers_root.add_child(holder)
		holder.add_child(model)

		VoxelTownBuilderScript.apply_voxel_material_standards(model, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		_set_gi_mode_recursive(model, GeometryInstance3D.GI_MODE_DYNAMIC)
		_snap_node_min_y_to_zero(model)
		_stop_animation_players(model)

		var mstate := str(vs["motion"])
		var use_proc_rig: bool = (mstate == "walk") or (pref in ["aren", "lina", "mia"]) or is_fallback
		if use_proc_rig:
			var rig := VoxelProceduralRigScript.new()
			rig.name = "VoxelProceduralRig"
			model.add_child(rig)
			var rmeta := load_rig_meta(resolved_path)
			if rig.setup(model, rmeta):
				rig.reset_foot_locks(holder.global_position)
				if mstate == "walk":
					var fwd := Vector3(sin(holder.rotation.y), 0.0, cos(holder.rotation.y)) * 1.15
					rig.set_motion_state("walk", fwd, true)
					rig.update_rig(0.24, holder.global_position + fwd * 0.24, holder.rotation.y, fwd, true)
				else:
					rig.set_motion_state("idle")
					rig.update_rig(0.016, holder.global_position, holder.rotation.y)

		loaded_villagers.append({
			"slot": idx + 1,
			"prefix": pref,
			"path": resolved_path,
			"fallback_used": is_fallback,
		})

	asset_load_status["villagers"] = loaded_villagers


func _resolve_villager_glb_path(prefix: String, fallback_path: String) -> String:
	if CHIBI_HERO_CAST.has(prefix):
		return str(CHIBI_HERO_CAST[prefix])
	var abs_dir := ProjectSettings.globalize_path(VILLAGERS_DIR)
	if DirAccess.dir_exists_absolute(abs_dir):
		var d := DirAccess.open(abs_dir)
		if d != null:
			d.list_dir_begin()
			var fname := d.get_next()
			var matches: Array[String] = []
			while not fname.is_empty():
				if not d.current_is_dir() and fname.ends_with(".glb") and fname.begins_with(prefix):
					matches.append(fname)
				fname = d.get_next()
			d.list_dir_end()
			matches.sort()
			if not matches.is_empty():
				return VILLAGERS_DIR.path_join(matches[0])
	return fallback_path


# ---------------------------------------------------------------------------
# Shared GLB, Material & Geometry Helpers
# ---------------------------------------------------------------------------
static func load_glb_node(res_path: String) -> Node3D:
	if res_path.is_empty():
		return null
	if ResourceLoader.exists(res_path):
		var packed := ResourceLoader.load(res_path) as PackedScene
		if packed != null:
			var inst := packed.instantiate()
			if inst is Node3D:
				return inst as Node3D
			if inst != null:
				inst.queue_free()
	var abs_p := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var gltf := GLTFDocument.new()
		var state := GLTFState.new()
		if gltf.append_from_file(abs_p, state) == OK:
			var gen := gltf.generate_scene(state)
			if gen is Node3D:
				return gen as Node3D
			if gen != null:
				gen.queue_free()
	return null


static func load_rig_meta(model_path: String) -> Dictionary:
	var meta_path := ProjectSettings.globalize_path(model_path.get_basename() + ".meta.json")
	if not FileAccess.file_exists(meta_path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
	if parsed is Dictionary:
		var mr: Variant = (parsed as Dictionary).get("modular_rig", {})
		if mr is Dictionary:
			return mr as Dictionary
	return {}


static func prepare_route_b_instance(root: Node3D) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			if mi.mesh != null:
				for si in range(mi.mesh.get_surface_count()):
					var mat := mi.get_active_material(si)
					if mat is StandardMaterial3D:
						var sm := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
						sm.albedo_color = Color(sm.albedo_color.r * 0.98, sm.albedo_color.g * 1.04, sm.albedo_color.b * 1.11, sm.albedo_color.a)
						sm.roughness = maxf(sm.roughness, 0.86)
						sm.metallic = minf(sm.metallic, 0.05)
						sm.metallic_specular = minf(sm.metallic_specular, 0.14)
						sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
						mi.set_surface_override_material(si, sm)
		for ch in cur.get_children():
			stack.append(ch)


static func compute_node_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var has_any := false
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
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
		for ch in cur.get_children():
			stack.append(ch)
	return result


static func normalize_instance_to_height_and_ground(inst: Node3D, target_height: float) -> void:
	var aabb := compute_node_aabb(inst)
	if aabb.size.y > 0.05:
		var s := target_height / aabb.size.y
		inst.scale = Vector3(s, s, s)
	if aabb.size.y > 0.01:
		var local_center_bot := Vector3(
			aabb.position.x + aabb.size.x * 0.5,
			aabb.position.y,
			aabb.position.z + aabb.size.z * 0.5
		)
		inst.position -= inst.transform.basis * local_center_bot


func _load_texture_safe(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var tex := ResourceLoader.load(res_path) as Texture2D
		if tex != null:
			return tex
	var abs_p := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var img := Image.load_from_file(abs_p)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _place_voxel_glb(
	path: String,
	nname: String,
	pos: Vector3,
	yaw_deg: float,
	scale_u: float,
	parent: Node3D,
	cast_shadow: bool = true
) -> Node3D:
	var inst := load_glb_node(path)
	if inst == null:
		return null
	inst.name = nname
	inst.position = pos
	inst.rotation_degrees.y = yaw_deg
	inst.scale = Vector3(scale_u, scale_u, scale_u)
	parent.add_child(inst)
	var sh := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	VoxelTownBuilderScript.apply_voxel_material_standards(inst, sh)
	_set_gi_mode_recursive(inst, GeometryInstance3D.GI_MODE_STATIC)
	_snap_node_min_y_to_zero(inst)
	return inst


func _snap_node_min_y_to_zero(inst: Node3D) -> void:
	var aabb := compute_node_aabb(inst)
	if aabb.size.y > 0.01:
		inst.position.y -= aabb.position.y * inst.scale.y


func _stop_animation_players(root: Node) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		if cur is AnimationPlayer:
			(cur as AnimationPlayer).stop()
		for ch in cur.get_children():
			stack.append(ch)


func _set_gi_mode_recursive(root: Node, gi_mode: GeometryInstance3D.GIMode) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		if cur is MeshInstance3D:
			(cur as MeshInstance3D).gi_mode = gi_mode
		for ch in cur.get_children():
			stack.append(ch)


func _make_child(nname: String, parent: Node) -> Node3D:
	var n := Node3D.new()
	n.name = nname
	parent.add_child(n)
	return n


func _begin_st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


func _commit_st(
	st: SurfaceTool,
	node_name: String,
	parent: Node3D,
	mat: Material,
	shadow_setting: GeometryInstance3D.ShadowCastingSetting,
	gi_mode: GeometryInstance3D.GIMode
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = shadow_setting
	mi.gi_mode = gi_mode
	parent.add_child(mi)
	return mi


func _add_box(st: SurfaceTool, size: Vector3, pos: Vector3, yaw_deg: float, srgb_col: Color) -> void:
	_add_box_basis(st, size, pos, Basis(Vector3.UP, deg_to_rad(yaw_deg)), srgb_col)


func _add_box_local(st: SurfaceTool, size: Vector3, pos: Vector3, yaw_deg: float, srgb_col: Color) -> void:
	_add_box_basis(st, size, pos, Basis(Vector3.UP, deg_to_rad(yaw_deg)), srgb_col)


func _add_box_basis(st: SurfaceTool, size: Vector3, pos: Vector3, basis: Basis, srgb_col: Color) -> void:
	const CORNERS := [
		Vector3(-0.5, -0.5, -0.5), Vector3(0.5, -0.5, -0.5),
		Vector3(0.5,  0.5, -0.5),  Vector3(-0.5,  0.5, -0.5),
		Vector3(-0.5, -0.5,  0.5), Vector3(0.5, -0.5,  0.5),
		Vector3(0.5,  0.5,  0.5),  Vector3(-0.5,  0.5,  0.5),
	]
	const QUADS := [
		[5, 6, 2, 1, Vector3(1, 0, 0)],
		[0, 3, 7, 4, Vector3(-1, 0, 0)],
		[3, 2, 6, 7, Vector3(0, 1, 0)],
		[4, 5, 1, 0, Vector3(0, -1, 0)],
		[4, 7, 6, 5, Vector3(0, 0, 1)],
		[0, 1, 2, 3, Vector3(0, 0, -1)],
	]
	var lin_col := srgb_col.srgb_to_linear()
	var xf := Transform3D(basis, pos)
	for q_v in QUADS:
		var q := q_v as Array
		var nrm: Vector3 = (basis * (q[4] as Vector3)).normalized()
		var v0: Vector3 = xf * ((CORNERS[int(q[0])] as Vector3) * size)
		var v1: Vector3 = xf * ((CORNERS[int(q[1])] as Vector3) * size)
		var v2: Vector3 = xf * ((CORNERS[int(q[2])] as Vector3) * size)
		var v3: Vector3 = xf * ((CORNERS[int(q[3])] as Vector3) * size)
		st.set_color(lin_col)
		st.set_normal(nrm)
		st.add_vertex(v0)
		st.add_vertex(v1)
		st.add_vertex(v2)
		st.add_vertex(v0)
		st.add_vertex(v2)
		st.add_vertex(v3)


func _add_frustum_24(st: SurfaceTool, center_bot: Vector3, r_bot: float, r_top: float, height_m: float, segs: int, srgb_col: Color, cap_ends: bool = false) -> void:
	var lin_col := srgb_col.srgb_to_linear()
	var slope_y := (r_bot - r_top) / maxf(0.01, height_m)
	var center_top := center_bot + Vector3(0.0, height_m, 0.0)
	for i in range(segs):
		var a0 := float(i) / float(segs) * TAU
		var a1 := float(i + 1) / float(segs) * TAU
		var am := (a0 + a1) * 0.5
		var b0 := center_bot + Vector3(cos(a0) * r_bot, 0.0, sin(a0) * r_bot)
		var b1 := center_bot + Vector3(cos(a1) * r_bot, 0.0, sin(a1) * r_bot)
		var t0 := center_bot + Vector3(cos(a0) * r_top, height_m, sin(a0) * r_top)
		var t1 := center_bot + Vector3(cos(a1) * r_top, height_m, sin(a1) * r_top)
		var nrm := Vector3(cos(am), slope_y, sin(am)).normalized()
		st.set_color(lin_col)
		st.set_normal(nrm)
		st.add_vertex(b1)
		st.add_vertex(t1)
		st.add_vertex(t0)
		st.add_vertex(b1)
		st.add_vertex(t0)
		st.add_vertex(b0)
		if cap_ends:
			st.set_color(lin_col)
			st.set_normal(Vector3.UP)
			st.add_vertex(center_top)
			st.add_vertex(t0)
			st.add_vertex(t1)
			st.set_color(lin_col)
			st.set_normal(Vector3.DOWN)
			st.add_vertex(center_bot)
			st.add_vertex(b1)
			st.add_vertex(b0)


func _add_cone_pavilion_canopy(
	st: SurfaceTool,
	eave_center: Vector3,
	radius: float,
	cone_h: float,
	num_wedges: int,
	yaw_deg: float,
	stripe_cols: Array[Color]
) -> void:
	var apex := eave_center + Vector3(0.0, cone_h, 0.0)
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	for wi in range(num_wedges):
		var a0 := float(wi) / float(num_wedges) * TAU
		var a1 := float(wi + 1) / float(num_wedges) * TAU
		var am := (a0 + a1) * 0.5
		var p0 := eave_center + b * Vector3(cos(a0) * radius, 0.0, sin(a0) * radius)
		var p1 := eave_center + b * Vector3(cos(a1) * radius, 0.0, sin(a1) * radius)
		var col: Color = stripe_cols[wi % stripe_cols.size()]
		var lin_col := col.srgb_to_linear()
		var out_xz := (b * Vector3(cos(am), 0.0, sin(am))).normalized()
		var nrm_out := Vector3(out_xz.x * cone_h, radius, out_xz.z * cone_h).normalized()

		st.set_color(lin_col)
		st.set_normal(nrm_out)
		st.add_vertex(p1)
		st.add_vertex(apex)
		st.add_vertex(p0)

		var lin_dark := col.darkened(0.22).srgb_to_linear()
		st.set_color(lin_dark)
		st.set_normal(-nrm_out)
		st.add_vertex(p0)
		st.add_vertex(apex)
		st.add_vertex(p1)

		var skirt_mid := (p0 + p1) * 0.5 - Vector3(0.0, 0.08, 0.0)
		var seg_w := (p1 - p0).length() + 0.02
		var seg_yaw := rad_to_deg(atan2(-(p1.z - p0.z), p1.x - p0.x))
		_add_box_local(st, Vector3(seg_w, 0.16, 0.06), skirt_mid, seg_yaw, col)


func _tint_subtree_albedo(root: Node3D, tint_mul: Color) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				for si in range(mi.mesh.get_surface_count()):
					var mat := mi.get_active_material(si)
					if mat is StandardMaterial3D:
						var sm := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
						sm.albedo_color = Color(
							sm.albedo_color.r * tint_mul.r,
							sm.albedo_color.g * tint_mul.g,
							sm.albedo_color.b * tint_mul.b,
							sm.albedo_color.a
						)
						mi.set_surface_override_material(si, sm)
		for ch in cur.get_children():
			stack.append(ch)


func _add_canyon_abyss_curtain(
	st: SurfaceTool,
	x_min: float,
	x_max: float,
	z_pos: float,
	y_bot: float,
	y_mid: float,
	y_rim: float,
	col_top: Color,
	col_bot: Color
) -> void:
	var segs: int = 34
	var rows: int = 6
	var grid: Array = []
	for ix in range(segs + 1):
		var fx: float = float(ix) / float(segs)
		var x: float = lerpf(x_min, x_max, fx)
		var gorge_u: float = clampf((x + 15.0) / 18.0, -1.0, 1.0)
		var valley_t: float = pow(absf(gorge_u), 1.4)
		var crag: float = sin(x * 0.22 + 0.5) * 0.75 + cos(x * 0.41) * 0.35
		var y_top: float = clampf(lerpf(y_mid, y_rim, valley_t) + crag, y_bot + 4.0, 23.0)
		var col_pts: Array[Vector3] = []
		var col_cols: Array[Color] = []
		for iy in range(rows + 1):
			var fy: float = float(iy) / float(rows)
			var y: float = lerpf(y_bot, y_top, fy)
			var z: float = z_pos + sin(x * 0.14 + fy * 1.4) * 2.4
			col_pts.append(Vector3(x, y, z))
			var col: Color = col_bot.lerp(col_top, pow(fy, 0.90))
			col_cols.append(col.srgb_to_linear())
		grid.append({"pts": col_pts, "cols": col_cols})

	for ix in range(segs):
		var c0: Dictionary = grid[ix]
		var c1: Dictionary = grid[ix + 1]
		var p0s: Array = c0["pts"] as Array
		var p1s: Array = c1["pts"] as Array
		var col0s: Array = c0["cols"] as Array
		var col1s: Array = c1["cols"] as Array
		for iy in range(rows):
			var p_bl: Vector3 = p0s[iy]
			var p_tl: Vector3 = p0s[iy + 1]
			var p_br: Vector3 = p1s[iy]
			var p_tr: Vector3 = p1s[iy + 1]
			var c_bl: Color = col0s[iy]
			var c_tl: Color = col0s[iy + 1]
			var c_br: Color = col1s[iy]
			var c_tr: Color = col1s[iy + 1]
			st.set_normal(Vector3(0.0, 0.15, 0.99).normalized())
			st.set_color(c_tl)
			st.add_vertex(p_tl)
			st.set_color(c_tr)
			st.add_vertex(p_tr)
			st.set_color(c_br)
			st.add_vertex(p_br)

			st.set_color(c_tl)
			st.add_vertex(p_tl)
			st.set_color(c_br)
			st.add_vertex(p_br)
			st.set_color(c_bl)
			st.add_vertex(p_bl)
