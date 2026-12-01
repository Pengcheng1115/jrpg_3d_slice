extends Node3D
class_name C25PlazaSceneBuilder

## Round 20 Stage 2.5 Single-Shot C2_03_square.png Precision Scene Builder
## Coordinate convention:
##   Left = West (-X), Right = East (+X), Front = South (+Z), Back = North (-Z), Up = +Y
##   Main Plaza Floor = Y 24.0m
## Key Features:
##   1. Zero floating cuboid backdrop mountains; replaced by curved horizon panorama curtain
##      (R=185m, soft edges) + deep 3D canyon gorge, 7-arch stone viaduct (Y_deck=25.6m),
##      stepped golden wheat terraces & cliffside pine forests.
##   2. West plaza rim (X ~ -11.4 .. -5.8) opens onto carved openwork stone balustrade + cliff wall.
##   3. Warm sandstone 0.04m voxel cobblestone plaza shader with concentric fountain rings & west moss.
##   4. 6 Route B de-lit plaza houses (b_house_01..06_delit_vox.glb, safe Route A fallback) lining North & East.
##   5. Rebuilt +45m Giant Windmill (curved stucco drum, 12 wood ribs, bell gallery + 8 brass bells,
##      4 ivory lattice sails angled ~38 deg) & +35m Cliffside Chapel (rose window, porch, 3 buttresses).
##   6. Octagonal turquoise fountain, 7 striped market tents/carts + goods, 2 catenary pennant ropes,
##      vertical banners, flower boxes, Route A oaks/pines, 5 slender iron lamps (tiny dual-tone flame),
##      and 10 Chibi villagers (2.6 head-body ratio).

const VoxelTownBuilderScript := preload("res://scripts/voxel_r11/voxel_town_builder.gd")
const VoxelProceduralRigScript := preload("res://scripts/voxel_r11/voxel_procedural_rig.gd")

const SHADER_PLAZA_COBBLE := "res://shaders/round20_stage25/plaza_cobble_s25.gdshader"
const SHADER_HORIZON_BACKDROP := "res://shaders/round20_stage25/horizon_backdrop_s25.gdshader"
const TEX_HORIZON_PANORAMA := "res://assets/round20_stage25/backdrop/s25_horizon_panorama.png"

const GLB_CHAPEL := "res://assets/voxel_r11/buildings/windbell_chapel_vox.glb"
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
		"pos": Vector3(-7.6, 24.0, -17.8),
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
		"pos": Vector3(-3.0, 24.0, -14.8),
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
		"pos": Vector3(3.0, 24.0, -14.6),
		"yaw_deg": -8.0,
		"route_b_yaw_offset": 0.0,
		"target_h": 6.5,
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
		"pos": Vector3(14.2, 26.8, -16.5),
		"yaw_deg": -32.0,
		"route_b_yaw_offset": 0.0,
		"target_h": 5.5,
		"plinth_h": 1.60,
	},
]

const VILLAGERS_DIR := "res://assets/round20_stage25/villagers_chibi"

const FOUNTAIN_CENTER := Vector3(-0.3, 24.0, -1.7)
const WINDMILL_BASE := Vector3(4.2, 26.0, -24.5)
const CHAPEL_BASE := Vector3(10.0, 26.1, -19.0)

var asset_load_status: Dictionary = {}
var windmill_blades_pivot: Node3D = null
var backdrop_curtain: MeshInstance3D = null
var lamp_lights: Array[OmniLight3D] = []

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
var _cobble_mat: ShaderMaterial = null
var _water_canyon_mat: Material = null
var _fountain_water_mat: StandardMaterial3D = null
var _emissive_win_mat: StandardMaterial3D = null
var _flame_outer_mat: StandardMaterial3D = null
var _flame_core_mat: StandardMaterial3D = null
var _brass_bell_mat: StandardMaterial3D = null

var _st_terrain: SurfaceTool = null
var _st_terrain_noshadow: SurfaceTool = null
var _st_canyon_mist: SurfaceTool = null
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
	windmill_blades_pivot = null
	backdrop_curtain = null

	_init_shared_materials()

	_world_root = _make_child("Stage25World", self)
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
	_st_canyon_mist = _begin_st()
	_st_plaza_static = _begin_st()
	_st_market = _begin_st()
	_st_windows = _begin_st()
	_st_water_canyon = _begin_st()

	_build_horizon_panorama_curtain()
	_build_canyon_viaduct_and_wheat_hills()
	_build_plaza_cobble_deck_and_balustrade()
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

	_commit_st(_st_terrain, "CanyonViaductAndHillsMesh", _terrain_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	_commit_st(_st_terrain_noshadow, "WheatAndRightMountainsMesh", _terrain_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_STATIC)
	var mist_mat := StandardMaterial3D.new()
	mist_mat.vertex_color_use_as_albedo = true
	mist_mat.vertex_color_is_srgb = false
	mist_mat.roughness = 1.0
	mist_mat.metallic = 0.0
	mist_mat.metallic_specular = 0.0
	mist_mat.emission_enabled = true
	mist_mat.emission = Color("#6E9BB0")
	mist_mat.emission_energy_multiplier = 0.24
	_commit_st(_st_canyon_mist, "CanyonMistBackdropMesh", _terrain_root, mist_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)
	_commit_st(_st_water_canyon, "CanyonDeepWaterMesh", _terrain_root, _water_canyon_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)
	_commit_st(_st_plaza_static, "BalustradeAndMasonryMesh", _plaza_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	_commit_st(_st_market, "MarketTentsCartsAndPropsMesh", _market_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	_commit_st(_st_windows, "WarmEmissiveWindowsMesh", _landmarks_root, _emissive_win_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)


func update_animations(dt: float) -> void:
	if windmill_blades_pivot != null and is_instance_valid(windmill_blades_pivot):
		windmill_blades_pivot.rotate_z(deg_to_rad(-8.0) * dt)


func reset_windmill_for_capture(total_anim_frames: int, dt: float, target_z_deg: float = 44.0) -> void:
	if windmill_blades_pivot != null and is_instance_valid(windmill_blades_pivot):
		# Pre-wind so continuous -8 deg/s animation lands cleanly on 44 deg X-wing pose at capture frame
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

	var cobble_sh := load(SHADER_PLAZA_COBBLE) as Shader
	if cobble_sh != null:
		_cobble_mat = ShaderMaterial.new()
		_cobble_mat.shader = cobble_sh
		_cobble_mat.set_shader_parameter("fountain_center_xz", Vector2(FOUNTAIN_CENTER.x, FOUNTAIN_CENTER.z))
		_cobble_mat.set_shader_parameter("west_moss_x", -12.5)
		_cobble_mat.set_shader_parameter("west_moss_band", 1.8)
		_cobble_mat.set_shader_parameter("balustrade_p0", Vector2(-11.0, 6.6))
		_cobble_mat.set_shader_parameter("balustrade_p1", Vector2(-9.4, -2.5))
		_cobble_mat.set_shader_parameter("balustrade_p2", Vector2(-5.8, -13.0))

	var wsh := load("res://shaders/voxel_water_r19.gdshader") as Shader
	if wsh != null:
		var wsm := ShaderMaterial.new()
		wsm.shader = wsh
		wsm.set_shader_parameter("is_sea", 0.0)
		wsm.set_shader_parameter("time_mood_dim", 0.85)
		_water_canyon_mat = wsm
	else:
		var wfb := StandardMaterial3D.new()
		wfb.albedo_color = Color("#1E5D70")
		wfb.roughness = 0.25
		_water_canyon_mat = wfb

	_fountain_water_mat = StandardMaterial3D.new()
	_fountain_water_mat.albedo_color = Color("#34D6E0", 0.90)
	_fountain_water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fountain_water_mat.roughness = 0.14
	_fountain_water_mat.metallic_specular = 0.45
	_fountain_water_mat.emission_enabled = true
	_fountain_water_mat.emission = Color("#1AA8BA")
	_fountain_water_mat.emission_energy_multiplier = 0.35

	_emissive_win_mat = StandardMaterial3D.new()
	_emissive_win_mat.albedo_color = Color("#FFE296")
	_emissive_win_mat.emission_enabled = true
	_emissive_win_mat.emission = Color("#FFAE3E")
	_emissive_win_mat.emission_energy_multiplier = 1.65
	_emissive_win_mat.roughness = 0.40

	_flame_outer_mat = StandardMaterial3D.new()
	_flame_outer_mat.albedo_color = Color("#FF9E2C")
	_flame_outer_mat.emission_enabled = true
	_flame_outer_mat.emission = Color("#FF9E2C")
	_flame_outer_mat.emission_energy_multiplier = 2.0
	_flame_outer_mat.roughness = 0.35

	_flame_core_mat = StandardMaterial3D.new()
	_flame_core_mat.albedo_color = Color("#FFE270")
	_flame_core_mat.emission_enabled = true
	_flame_core_mat.emission = Color("#FFE270")
	_flame_core_mat.emission_energy_multiplier = 2.8
	_flame_core_mat.roughness = 0.25

	_brass_bell_mat = StandardMaterial3D.new()
	_brass_bell_mat.albedo_color = Color("#E0AE42")
	_brass_bell_mat.roughness = 0.42
	_brass_bell_mat.metallic = 0.55
	_brass_bell_mat.metallic_specular = 0.60


# ---------------------------------------------------------------------------
# 1. Curved Distant Horizon Panorama Curtain (R = 185m, Zero Hard Edges)
# ---------------------------------------------------------------------------
func _build_horizon_panorama_curtain() -> void:
	var pano_tex := _load_texture_safe(TEX_HORIZON_PANORAMA)
	asset_load_status["horizon_panorama"] = {
		"path": TEX_HORIZON_PANORAMA,
		"loaded": (pano_tex != null),
	}

	var cam_pos := Vector3(-9.6, 31.6, 15.6)
	var cam_tgt := Vector3(0.0, 29.2, -18.5)
	var fwd := Vector3(cam_tgt.x - cam_pos.x, 0.0, cam_tgt.z - cam_pos.z).normalized()
	var center_az := atan2(fwd.x, fwd.z)

	var radius_m := 185.0
	var arc_half_rad := deg_to_rad(46.0)
	var y_top := 116.0
	var y_bot := -48.0
	var segs_u := 40
	var segs_v := 8

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iu in range(segs_u):
		var u0 := float(iu) / float(segs_u)
		var u1 := float(iu + 1) / float(segs_u)
		# U=0 is left edge of view (+arc_half around UP from forward), U=1 is right edge (-arc_half)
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
		sm.set_shader_parameter("horizon_mist_color", Color("#EED2A2"))
		sm.set_shader_parameter("canyon_depth_color", Color("#26435C"))
		sm.set_shader_parameter("mist_blend", 0.16)
		sm.set_shader_parameter("exposure_boost", 1.04)
		mat = sm
	else:
		var fb := StandardMaterial3D.new()
		fb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fb.cull_mode = BaseMaterial3D.CULL_DISABLED
		fb.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fb.albedo_color = Color("#749AB4", 0.35)
		mat = fb

	backdrop_curtain = MeshInstance3D.new()
	backdrop_curtain.name = "CurvedHorizonPanorama"
	backdrop_curtain.mesh = st.commit()
	backdrop_curtain.material_override = mat
	backdrop_curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	backdrop_curtain.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_backdrop_root.add_child(backdrop_curtain)


# ---------------------------------------------------------------------------
# 2. Left/NW Canyon Gorge, 7-Arch Viaduct Bridge, Terraced Wheat Hills & Pine Ridges
# ---------------------------------------------------------------------------
func _build_canyon_viaduct_and_wheat_hills() -> void:
	var col_gorge_water := Color("#237890")
	var col_cliff_a := Color("#9A9082")
	var col_cliff_b := Color("#788090")
	var col_cliff_dark := Color("#606878")
	var col_cliff_warm := Color("#A89C8B")
	var col_grass := Color("#5D893D")
	var col_wheat_a := Color("#E8C24E")
	var col_wheat_b := Color("#D8B03C")
	var col_bridge := Color("#B5AA9A")
	var col_bridge_trim := Color("#CFC5B4")
	var col_mist_wall := Color("#6898AC")
	var col_mist_deep := Color("#527E94")
	var col_mtn_lit := Color("#74A8A0")
	var col_mtn_shadow := Color("#416B80")
	var col_mtn_foot := Color("#2E5B42")

	# Deep canyon floor & hazy river spanning West & North gorge down to Y=-14m (ZERO white gap under arches)
	_add_box(_st_canyon_mist, Vector3(165.0, 2.0, 175.0), Vector3(-25.0, -13.0, -60.0), 0.0, col_mist_deep)
	_add_box(_st_water_canyon, Vector3(110.0, 0.20, 140.0), Vector3(-25.0, -4.5, -62.0), 0.0, col_gorge_water)

	# Steep masonry + layered sandstone/granite cliff wall directly beneath West Balustrade (X_screen = 0%..22%)
	var rim_pts: Array[Vector2] = [
		Vector2(-12.2, 11.0),
		Vector2(-11.4, 6.6),
		Vector2(-9.8, -2.5),
		Vector2(-6.4, -13.0),
	]
	for si in range(rim_pts.size() - 1):
		var a: Vector2 = rim_pts[si]
		var b: Vector2 = rim_pts[si + 1]
		var span := b - a
		var yaw := rad_to_deg(atan2(-span.y, span.x))
		var steps := 7
		for ki in range(steps):
			var t := (float(ki) + 0.5) / float(steps)
			var p := a.lerp(b, t)
			var bw := span.length() / float(steps) + 0.35
			# Stepped grey limestone & cool slate cliff buttresses (#9A9082 / #606878)
			_add_box_local(_st_terrain, Vector3(bw, 26.2, 3.2), Vector3(p.x - 1.2, 10.9, p.y), yaw, col_cliff_a if ki % 2 == 0 else col_cliff_b)
			_add_box_local(_st_terrain, Vector3(bw * 0.78, 19.0, 3.8), Vector3(p.x - 2.4, 7.2, p.y), yaw, col_cliff_dark)
			if ki % 2 == 0:
				_add_box_local(_st_terrain, Vector3(bw * 0.65, 22.0, 2.2), Vector3(p.x - 3.6, 8.8, p.y), yaw, col_cliff_warm)

	# Foreground-left craggy grey-stone canyon outcrops & mossy ledges in Z > -23 (ZERO dark geometric slabs!)
	var left_crags: Array[Array] = [
		[-16.4, 18.8, 3.2, 4.0, 8.8, 5.2, 22.0, col_cliff_a],
		[-18.8, 13.5, 2.4, 5.6, 17.6, 6.4, -14.0, col_cliff_dark],
		[-15.4, 15.2, -1.8, 3.6, 13.4, 4.8, 32.0, col_cliff_b],
		[-17.6, 19.6, -5.8, 4.6, 5.4, 5.0, -24.0, col_cliff_warm],
		[-19.8, 14.0, -5.6, 6.2, 18.2, 6.8, 14.0, col_cliff_dark],
		[-16.6, 17.0, -9.2, 3.8, 11.2, 4.6, -32.0, col_cliff_a],
		[-19.8, 20.6, -11.4, 4.8, 6.2, 5.6, 18.0, col_cliff_b],
		[-22.6, 15.2, -12.0, 6.8, 19.0, 7.2, -8.0, col_cliff_dark],
		[-18.2, 18.2, -15.6, 4.4, 11.8, 5.2, 26.0, col_cliff_warm],
		[-21.4, 21.4, -17.8, 5.2, 6.8, 5.8, -18.0, col_cliff_a],
		[-24.8, 16.5, -19.2, 7.2, 20.4, 7.4, 12.0, col_cliff_b],
		[-15.8, 21.8, -0.8, 2.8, 1.4, 3.8, 16.0, col_cliff_warm],
		[-17.4, 22.1, -5.6, 3.2, 0.7, 3.6, -20.0, col_grass],
		[-19.6, 23.4, -11.4, 3.4, 0.7, 3.8, 14.0, col_grass],
		[-21.2, 24.4, -17.6, 3.8, 0.7, 4.2, -10.0, col_grass],
	]
	for cr_v in left_crags:
		var cr := cr_v as Array
		_add_box(_st_terrain, Vector3(float(cr[3]), float(cr[4]), float(cr[5])), Vector3(float(cr[0]), float(cr[1]), float(cr[2])), float(cr[6]), cr[7] as Color)
	# Mossy grass tufts perched along the left cliff crags + 2 dwarf cliffside pines rooted in rock shelves
	var cliff_tufts: Array[Vector3] = [
		Vector3(-15.8, 22.4, -1.2), Vector3(-17.4, 22.4, -5.8),
		Vector3(-19.6, 23.7, -11.5), Vector3(-21.2, 24.7, -17.8),
	]
	for ci in range(cliff_tufts.size()):
		_place_voxel_glb(GLB_GRASS_PATCH, "WestCliffTuft_%d" % ci, cliff_tufts[ci], float(ci) * 37.0, 1.25, _terrain_root, false)
	_place_voxel_glb(GLB_PINE_TREE, "WestCliffDwarfPine_0", Vector3(-17.2, 21.9, -5.8), 28.0, 0.72, _terrain_root, false)
	_place_voxel_glb(GLB_PINE_TREE, "WestCliffDwarfPine_1", Vector3(-19.8, 23.3, -11.4), -42.0, 0.85, _terrain_root, false)

	# 8 Fine Compact Golden Wheat Terraces tucked neatly onto upper-rear slope (Z=-47.5..-23.5 -> X=0%..18%, Y=46%..64%)
	# Thin 0.65m steps, warm grey rock risers, densely carpeted in wheat_field_vox with ZERO bare flat slabs!
	var wheat_tiers: Array[Dictionary] = [
		{"x": -18.0, "y": 24.8, "w": 3.9, "z": -33.8, "d": 21.5},
		{"x": -20.2, "y": 25.45, "w": 4.1, "z": -34.6, "d": 22.0},
		{"x": -22.4, "y": 26.10, "w": 4.2, "z": -35.4, "d": 22.5},
		{"x": -24.6, "y": 26.75, "w": 4.4, "z": -36.2, "d": 23.0},
		{"x": -26.8, "y": 27.40, "w": 4.6, "z": -37.0, "d": 23.5},
		{"x": -29.0, "y": 28.05, "w": 4.8, "z": -37.8, "d": 24.0},
		{"x": -31.2, "y": 28.70, "w": 5.0, "z": -38.6, "d": 24.5},
		{"x": -33.4, "y": 29.35, "w": 5.2, "z": -39.4, "d": 25.0},
	]
	var wheat_basis := Basis(Vector3.UP, deg_to_rad(12.0))
	for ti in range(wheat_tiers.size()):
		var td: Dictionary = wheat_tiers[ti]
		var tx := float(td["x"])
		var ty := float(td["y"])
		var tw := float(td["w"])
		var tz := float(td["z"])
		var td_z := float(td["d"])
		var t_center := Vector3(tx, ty, tz)
		_add_box(_st_terrain_noshadow, Vector3(tw, ty + 2.0, td_z), Vector3(tx, ty * 0.5 - 1.0, tz), 12.0, col_cliff_a if ti % 2 == 0 else col_cliff_b)
		_add_box(_st_terrain_noshadow, Vector3(tw + 0.18, 0.22, td_z + 0.18), Vector3(tx, ty + 0.08, tz), 12.0, col_grass)
		_add_box(_st_terrain_noshadow, Vector3(tw * 0.84, 0.18, td_z * 0.92), Vector3(tx, ty + 0.22, tz), 12.0, col_wheat_a if ti % 2 == 0 else col_wheat_b)
		var row_offsets: Array[float] = []
		if ti <= 5:
			row_offsets = [-tw * 0.16, tw * 0.15]
		else:
			row_offsets = [0.0]
		var wheat_count: int = 7 if ti <= 5 else 7
		for row_i in range(row_offsets.size()):
			var lx: float = float(row_offsets[row_i])
			for wz_idx in range(wheat_count):
				var frac: float = (float(wz_idx) + 0.25 * float(row_i)) / (float(wheat_count - 1) + 0.25)
				var local_z: float = lerpf(-td_z * 0.43, td_z * 0.43, clampf(frac, 0.0, 1.0))
				var w_pos: Vector3 = t_center + wheat_basis * Vector3(lx, 0.14, local_z)
				var w_scale: float = 1.44 if row_i == 1 else 1.38
				_place_voxel_glb(GLB_WHEAT_FIELD, "WestWheat_%d_%d_%d" % [ti, row_i, wz_idx], w_pos, 12.0 + float(row_i) * 5.0, w_scale, _terrain_root, false)

	# 7-Arch High Stone Viaduct Bridge spanning the NW Canyon (bright sunlit stone, narrow 0.65m piers)
	var v_start := Vector3(-25.0, 25.6, -48.0)
	var v_end := Vector3(-3.2, 25.6, -49.2)
	var v_span := v_end - v_start
	var v_len := v_span.length()
	var v_yaw := rad_to_deg(atan2(-v_span.z, v_span.x))
	var num_arches := 7
	var arch_span := v_len / float(num_arches)
	var deck_w := 3.4
	var deck_mid := (v_start + v_end) * 0.5

	# Continuous bridge roadway deck & stone parapets
	_add_box_local(_st_terrain, Vector3(v_len + 2.6, 0.78, deck_w), deck_mid - Vector3(0.0, 0.39, 0.0), v_yaw, col_bridge)
	_add_box_local(_st_terrain, Vector3(v_len + 2.8, 0.20, deck_w + 0.35), deck_mid + Vector3(0.0, 0.06, 0.0), v_yaw, col_bridge_trim)
	var vb := Basis(Vector3.UP, deg_to_rad(v_yaw))
	for side_z in [-deck_w * 0.5 + 0.22, deck_w * 0.5 - 0.22]:
		_add_box_local(_st_terrain, Vector3(v_len + 2.2, 0.74, 0.34), deck_mid + vb * Vector3(0.0, 0.46, side_z), v_yaw, col_bridge_trim)

	# 8 Slimmer Stone Piers (0.65m wide) descending deep to Y=-12m + 7 Open Semicircular Arches
	for pi in range(num_arches + 1):
		var t := float(pi) / float(num_arches)
		var pp := v_start.lerp(v_end, t)
		_add_box_local(_st_terrain, Vector3(0.65, 36.4, deck_w + 0.16), Vector3(pp.x, 7.0, pp.z), v_yaw, col_bridge)
		_add_box_local(_st_terrain, Vector3(0.92, 6.0, deck_w + 0.44), Vector3(pp.x, -9.0, pp.z), v_yaw, col_cliff_dark)
	for ai in range(num_arches):
		var t0 := float(ai) / float(num_arches)
		var t1 := float(ai + 1) / float(num_arches)
		var p0 := v_start.lerp(v_end, t0)
		var p1 := v_start.lerp(v_end, t1)
		var ac := (p0 + p1) * 0.5
		var ar := (arch_span - 0.65) * 0.5
		var spring_y := 22.3
		var segs := 8
		for si in range(segs):
			var a0 := float(si) / float(segs) * PI
			var a1 := float(si + 1) / float(segs) * PI
			var am := (a0 + a1) * 0.5
			var off_x := -cos(am) * (ar - 0.04)
			var vy := spring_y + sin(am) * ar
			var spandrel_h := maxf(0.40, (v_start.y - 0.70) - vy)
			var seg_w := (arch_span - 0.60) / float(segs) + 0.14
			_add_box_local(_st_terrain, Vector3(seg_w, spandrel_h, deck_w - 0.1), ac + vb * Vector3(off_x, (vy + spandrel_h * 0.5) - v_start.y, 0.0), v_yaw, col_bridge)

	# Full-Span Undulating Canyon Gorge Walls (X=-52..+18, buried down to Y=-14m -> ZERO 90-deg edges or white bottom gaps!)
	_add_canyon_gorge_wall(_st_terrain_noshadow, -52.0, 18.0, -63.0, -14.0, 15.8, 22.0, Color("#446B80"), Color("#6898AC"), 1.0)
	_add_canyon_gorge_wall(_st_terrain_noshadow, -54.0, 20.0, -78.0, -14.0, 17.6, 20.8, Color("#568096"), Color("#78A8BA"), -1.0)
	_add_box(_st_canyon_mist, Vector3(84.0, 18.0, 18.0), Vector3(-16.0, -4.5, -70.0), 0.0, col_mist_wall)

	# 2-Layer Crisp-Faceted Misty Alpine Mountain Ridges behind Chapel & Right Plaza (crest Y_screen ~ 26%..38%)
	_add_right_alpine_ridges_r2(_st_terrain_noshadow, col_mtn_lit, col_mtn_shadow, col_mtn_foot)

	# Compact stepped crag tucked strictly under NW house b_house_01 (4.0m x 3.8m) + mossy boulders & bushes
	_add_box(_st_terrain, Vector3(4.0, 24.4, 3.8), Vector3(-7.3, 11.3, -17.8), 16.0, col_cliff_a)
	_add_box(_st_terrain, Vector3(3.4, 19.0, 3.2), Vector3(-8.0, 9.2, -16.8), 22.0, col_cliff_dark)
	_add_box(_st_terrain, Vector3(4.2, 0.7, 4.0), Vector3(-7.3, 23.6, -17.8), 16.0, col_grass)
	for bi in range(5):
		_add_box(_st_terrain, Vector3(1.3, 1.1, 1.2), Vector3(-9.4 + float(bi) * 0.75, 24.0, -15.4 - float(bi) * 0.65), float(bi) * 24.0, Color("#4D7E36"))

	# East hillside massif (Chapel/Windmill/East pines, X=12.5..68.5, Z=-48..+4, top Y=24.8m behind Building E/F)
	_add_box(_st_terrain, Vector3(58.0, 26.0, 54.0), Vector3(41.5, 11.1, -22.0), 0.0, col_cliff_a)
	_add_box(_st_terrain, Vector3(56.0, 1.4, 52.0), Vector3(40.5, 24.1, -22.0), 0.0, col_grass)

	# Continuous Multi-Scale Pine Forest Ridge (left rear wheat crest + two-tone right foothills!)
	var left_pine_spots: Array[Array] = [
		[-34.5, 29.2, -38.0, 1.50], [-31.8, 28.7, -35.5, 1.22], [-29.4, 28.2, -39.0, 1.56],
		[-27.2, 27.6, -34.0, 1.08], [-25.0, 26.8, -37.5, 1.38], [-22.8, 25.8, -33.0, 0.94],
		[-23.2, 25.6, -41.5, 1.36], [-25.8, 25.6, -45.5, 1.48], [-28.5, 26.4, -44.0, 1.16],
		[-32.0, 28.6, -43.0, 1.60], [-21.6, 25.2, -36.0, 0.90],
	]
	for ps_v in left_pine_spots:
		var ps := ps_v as Array
		_place_voxel_glb(GLB_PINE_TREE, "CliffPineL", Vector3(float(ps[0]), float(ps[1]), float(ps[2])), float(ps[0]) * 17.0, float(ps[3]), _terrain_root, false)

	var right_pine_xzs: Array[Array] = [
		[15.8, -22.5, 0.92], [18.2, -25.8, 1.22], [20.8, -23.5, 1.05], [22.6, -29.8, 1.35],
		[25.0, -34.5, 1.18], [27.4, -27.2, 1.40], [18.8, -33.5, 1.10], [29.8, -35.8, 1.28],
		[23.5, -40.8, 1.15], [32.2, -23.8, 1.02], [35.4, -30.5, 1.25], [38.6, -36.5, 1.38],
		[42.2, -31.8, 1.18], [45.8, -39.5, 1.32], [49.4, -33.6, 1.26], [53.2, -38.8, 1.40],
		[34.6, -42.5, 1.20], [26.8, -21.8, 0.88], [30.6, -26.5, 1.12], [33.8, -35.2, 0.96],
		[37.2, -28.0, 1.15], [40.8, -42.0, 1.28], [44.2, -25.4, 0.95], [47.6, -31.0, 1.18],
		[51.4, -44.2, 1.35], [55.2, -31.5, 1.12], [58.8, -36.8, 1.30], [62.0, -41.5, 1.38],
		[65.5, -35.0, 1.22], [21.5, -19.5, 0.85], [28.4, -39.2, 1.14], [54.6, -26.2, 0.90],
	]
	for rp_v in right_pine_xzs:
		var rp := rp_v as Array
		var px: float = float(rp[0])
		var pz: float = float(rp[1])
		var psc: float = float(rp[2])
		var py: float = maxf(24.5, _right_fore_ridge_height(px, pz) - 0.35)
		var pine_inst := _place_voxel_glb(GLB_PINE_TREE, "CliffPineR", Vector3(px, py, pz), px * 19.0 + pz * 7.0, psc, _terrain_root, false)
		if pine_inst != null:
			# Two-tone depth separation: foreground deep spruce (#244832 feel) vs rear misty spruce (#3E6E64 feel)
			var tint := Color(0.74, 0.88, 0.78, 1.0) if pz >= -31.5 else Color(0.94, 1.14, 1.16, 1.0)
			_tint_subtree_albedo(pine_inst, tint)


# ---------------------------------------------------------------------------
# 3. Main Plaza Warm Sandstone Cobblestone Deck & Carved Stone Viewing Balustrade
# ---------------------------------------------------------------------------
func _build_plaza_cobble_deck_and_balustrade() -> void:
	# West edge polyline runs diagonally across left of frame (X_screen = 16%..41%)
	var west_poly: Array[Vector2] = [
		Vector2(-12.0, 12.0),
		Vector2(-11.0, 6.6),
		Vector2(-9.4, -2.5),
		Vector2(-5.8, -13.0),
		Vector2(-4.8, -18.0),
	]
	var east_x := 17.5

	# Build seamless cobblestone top deck mesh at Y = 24.0m using plaza_cobble_s25.gdshader
	var st_floor := SurfaceTool.new()
	st_floor.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(west_poly.size() - 1):
		var a: Vector2 = west_poly[i]
		var b: Vector2 = west_poly[i + 1]
		var p00 := Vector3(a.x, 24.0, a.y)
		var p10 := Vector3(east_x, 24.0, a.y)
		var p11 := Vector3(east_x, 24.0, b.y)
		var p01 := Vector3(b.x, 24.0, b.y)
		# Clockwise winding viewed from +Y (matches Godot cull_back top-face convention)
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

	# Solid stone substructure underneath plaza deck so low-angle sun never leaks below
	_add_box(_st_plaza_static, Vector3(26.0, 2.2, 30.0), Vector3(4.5, 22.88, -3.0), 0.0, Color("#8D7E6A"))

	# Carved Openwork Stone Viewing Balustrade along West edge: (-11.6, 10.0) -> (-11.0, 6.6) -> (-9.4, -2.5) -> (-5.8, -13.0)
	var col_stone := Color("#B8A892")
	var col_cap := Color("#CEBEAA")
	var col_trim := Color("#9A8B76")
	var bal_pts: Array[Vector2] = [
		Vector2(-11.6, 10.0),
		Vector2(-11.0, 6.6),
		Vector2(-9.4, -2.5),
		Vector2(-5.8, -13.0),
	]
	for si in range(bal_pts.size() - 1):
		var a: Vector2 = bal_pts[si]
		var b: Vector2 = bal_pts[si + 1]
		var seg := b - a
		var slen := seg.length()
		var yaw := rad_to_deg(atan2(-seg.y, seg.x))
		var mid := (a + b) * 0.5

		# Lower stone curb & continuous upper stone handrail coping
		_add_box_local(_st_plaza_static, Vector3(slen + 0.3, 0.42, 0.56), Vector3(mid.x, 24.21, mid.y), yaw, col_stone)
		_add_box_local(_st_plaza_static, Vector3(slen + 0.3, 0.14, 0.64), Vector3(mid.x, 24.44, mid.y), yaw, col_trim)
		_add_box_local(_st_plaza_static, Vector3(slen + 0.3, 0.22, 0.62), Vector3(mid.x, 25.30, mid.y), yaw, col_cap)

		# Square stone pier posts with chamfered caps every ~2.3m + openwork stone balusters between
		var bays := maxi(2, int(round(slen / 2.3)))
		for bi in range(bays + 1):
			var tp := float(bi) / float(bays)
			var pp := a.lerp(b, tp)
			_add_box_local(_st_plaza_static, Vector3(0.56, 1.48, 0.58), Vector3(pp.x, 24.74, pp.y), yaw, col_stone)
			_add_box_local(_st_plaza_static, Vector3(0.66, 0.18, 0.68), Vector3(pp.x, 25.54, pp.y), yaw, col_cap)
			_add_box_local(_st_plaza_static, Vector3(0.42, 0.14, 0.44), Vector3(pp.x, 25.68, pp.y), yaw, col_cap)

			if bi < bays:
				var tp_next := float(bi + 1) / float(bays)
				var bal_count := 3
				for ki in range(bal_count):
					var tb := lerpf(tp, tp_next, (float(ki) + 1.0) / float(bal_count + 1))
					var bp := a.lerp(b, tb)
					_add_box_local(_st_plaza_static, Vector3(0.24, 0.14, 0.30), Vector3(bp.x, 24.54, bp.y), yaw, col_trim)
					_add_box_local(_st_plaza_static, Vector3(0.16, 0.60, 0.18), Vector3(bp.x, 24.84, bp.y), yaw, col_cap)
					_add_box_local(_st_plaza_static, Vector3(0.24, 0.14, 0.30), Vector3(bp.x, 25.14, bp.y), yaw, col_trim)


# ---------------------------------------------------------------------------
# 4. Off-Screen SW Balcony Shadow-Caster (~40%-45% Cool Indigo Ground Shadows)
# ---------------------------------------------------------------------------
func _build_offscreen_sw_shadow_caster() -> void:
	# Uses SHADOW_CASTING_SETTING_SHADOWS_ONLY so ZERO red/brown geometry ever pokes into
	# the bottom-left frame while casting crisp diagonal evening shadows across ~40%-45% of plaza cobbles.
	var st_sh := SurfaceTool.new()
	st_sh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col_s := Color("#888888")
	_add_box(st_sh, Vector3(4.2, 4.4, 7.6), Vector3(-14.2, 26.2, 9.2), 14.0, col_s)
	_add_box(st_sh, Vector3(3.8, 5.2, 5.4), Vector3(-12.6, 26.6, 11.4), 14.0, col_s)
	_add_box(st_sh, Vector3(3.2, 3.6, 5.6), Vector3(-13.4, 25.8, 4.0), 14.0, col_s)
	_commit_st(st_sh, "SWOffscreenShadowCaster", _plaza_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, GeometryInstance3D.GI_MODE_DISABLED)


# ---------------------------------------------------------------------------
# 5. Six Route B De-Lit Houses Lining North & East Plaza (Safe Route A Fallback)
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

		# Grounded stone masonry plinth for staggered terrace elevation (extends 2.4m below pos.y so high hillside steps stay embedded)
		_add_box_local(_st_plaza_static, Vector3(4.8, plinth_h + 2.4, 4.4), pos + Vector3(0.0, (plinth_h - 2.4) * 0.5, 0.0), yaw_deg, Color("#9C8E7A"))

		var inst := load_glb_node(rb_path)
		var used_fallback := false
		var actual_path := rb_path
		if inst == null:
			used_fallback = true
			actual_path = fb_path
			print("[C25][FALLBACK] Missing Route B house '%s'; using Route A placeholder '%s'" % [rb_path, fb_path])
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

	# Subtle East hillside cottages peeking behind the right street ridge
	var bg_right := _place_voxel_glb("res://assets/voxel_r11/buildings/bg_cottage_vox.glb", "EastHillCottage", Vector3(17.2, 24.4, -20.5), -28.0, 1.20, _houses_root, true)
	if bg_right != null:
		pass
	asset_load_status["houses"] = loaded_list


# ---------------------------------------------------------------------------
# 6. Rebuilt Giant Windmill (+26m -> +43.3m, Mid-Drum Bell Gallery & Smooth 24-Gon)
# ---------------------------------------------------------------------------
func _build_giant_windmill() -> void:
	var base := WINDMILL_BASE
	var col_stone_base := Color("#837768")
	var col_stucco_a := Color("#E5D7BA")
	var col_rib_wood := Color("#4A2F1D")
	var col_gallery := Color("#6E482C")
	var col_roof_a := Color("#A84426")
	var col_roof_b := Color("#8C341C")
	var col_sail := Color("#F7EED8")

	# Grassy summit terrace & octagonal masonry plinth
	_add_box(_st_plaza_static, Vector3(14.0, 2.8, 11.5), Vector3(base.x, 24.6, base.z), 0.0, Color("#6C8E42"))
	_add_frustum_24(_st_plaza_static, Vector3(base.x, base.y - 1.8, base.z), 3.75, 3.55, 1.9, 24, col_stone_base)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1. Stone Skirt (Y = base .. base + 2.4m)
	_add_frustum_24(st, base, 3.32, 3.12, 2.4, 24, col_stone_base)

	# 2. Smooth Tapered 24-Sided Stucco Drum (Y = base + 2.4m .. base + 13.0m)
	var drum_bot := base.y + 2.4
	var drum_h := 10.6
	_add_frustum_24(st, Vector3(base.x, drum_bot, base.z), 3.12, 2.18, drum_h, 24, col_stucco_a)

	# 12 Vertical Dark-Wood Structural Ribs tapering cleanly along the full stucco drum (+crisp shadow depth)
	for rbi in range(12):
		var ang := float(rbi) / 12.0 * TAU
		var dir_xz := Vector3(cos(ang), 0.0, sin(ang))
		var mid_r := 2.69
		var rib_pos := Vector3(base.x, drum_bot + drum_h * 0.5, base.z) + dir_xz * mid_r
		var tilt_axis := Vector3(-sin(ang), 0.0, cos(ang)).normalized()
		var rib_b := Basis(tilt_axis, deg_to_rad(-5.1)) * Basis(Vector3.UP, -ang)
		_add_box_basis(st, Vector3(0.16, drum_h + 0.15, 0.24), rib_pos, rib_b, col_rib_wood)

	# Pure clean cream-white stucco upper drum (removed glaring white sticker window; subtle recessed wood shutter)
	_add_box(st, Vector3(0.36, 0.54, 0.14), Vector3(base.x - 0.55, base.y + 10.3, base.z + 2.38), -14.0, Color("#463020"))

	# 3. Overhanging Wood Bell Gallery at Mid-Upper Drum (gal_y = base.y + 7.6m)
	# Leaves ~5.4m of upper tapered cream drum above it, exposing 10 hanging brass bells cleanly!
	var gal_y := base.y + 7.6
	_add_frustum_24(st, Vector3(base.x, gal_y - 0.14, base.z), 3.55, 3.60, 0.28, 24, col_gallery, true)
	for gi in range(16):
		var ang0 := float(gi) / 16.0 * TAU
		var ang1 := float(gi + 1) / 16.0 * TAU
		var am := (ang0 + ang1) * 0.5
		var p0 := Vector3(base.x + cos(ang0) * 3.48, gal_y + 0.88, base.z + sin(ang0) * 3.48)
		var p1 := Vector3(base.x + cos(ang1) * 3.48, gal_y + 0.88, base.z + sin(ang1) * 3.48)
		var mid_r := (p0 + p1) * 0.5
		var yaw_r := rad_to_deg(atan2(-(p1.z - p0.z), p1.x - p0.x))
		_add_box_local(st, Vector3((p1 - p0).length() + 0.06, 0.10, 0.12), mid_r, yaw_r, col_rib_wood)
		_add_box(st, Vector3(0.10, 0.82, 0.10), Vector3(p0.x, gal_y + 0.48, p0.z), 0.0, col_rib_wood)
		if gi % 2 == 0:
			var br_pos := Vector3(base.x + cos(am) * 2.88, gal_y - 0.48, base.z + sin(am) * 2.88)
			var br_b := Basis(Vector3(-sin(am), 0.0, cos(am)), deg_to_rad(30.0))
			_add_box_basis(st, Vector3(0.14, 1.10, 0.16), br_pos, br_b, col_rib_wood)

	var st_bells := SurfaceTool.new()
	st_bells.begin(Mesh.PRIMITIVE_TRIANGLES)
	for bi in range(10):
		var ang := float(bi) / 10.0 * TAU + 0.15
		var bx := base.x + cos(ang) * 3.26
		var bz := base.z + sin(ang) * 3.26
		_add_box(st, Vector3(0.08, 0.28, 0.08), Vector3(bx, gal_y - 0.28, bz), 0.0, col_rib_wood)
		_add_frustum_24(st_bells, Vector3(bx, gal_y - 0.88, bz), 0.26, 0.14, 0.50, 12, Color("#F0C24A"))
		_add_frustum_24(st_bells, Vector3(bx, gal_y - 0.94, bz), 0.30, 0.26, 0.10, 12, Color("#F0C24A"))
	_commit_st(st_bells, "WindmillGalleryBells", _landmarks_root, _brass_bell_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)

	# 4. Compact Smooth 24-Sided Terracotta Conical Shingle Roof (roof_h = 4.3m)
	var roof_bot := base.y + 13.0
	var roof_h := 4.3
	_add_frustum_24(st, Vector3(base.x, roof_bot - 0.12, base.z), 2.68, 2.25, 0.95, 24, col_roof_b)
	_add_frustum_24(st, Vector3(base.x, roof_bot + 0.80, base.z), 2.25, 1.25, 1.75, 24, col_roof_a)
	_add_frustum_24(st, Vector3(base.x, roof_bot + 2.52, base.z), 1.25, 0.14, 1.78, 24, col_roof_b)
	_add_box(st, Vector3(0.18, 0.72, 0.18), Vector3(base.x, roof_bot + roof_h + 0.22, base.z), 0.0, Color("#D9A640"))

	_commit_st(st, "GiantWindmillTowerMesh", _landmarks_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)

	# 5. Wider 4-Vane Ivory Lattice Sail Rotor mounted at cone base (base.y + 13.6m, default 44 deg X-pose)
	windmill_blades_pivot = Node3D.new()
	windmill_blades_pivot.name = "GiantWindmillSailRotor"
	windmill_blades_pivot.position = Vector3(base.x - 0.52, base.y + 13.6, base.z + 2.45)
	windmill_blades_pivot.rotation_degrees = Vector3(0.0, -16.0, 44.0)
	_landmarks_root.add_child(windmill_blades_pivot)

	var bst := SurfaceTool.new()
	bst.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_box(bst, Vector3(0.84, 0.84, 1.35), Vector3(0.0, 0.0, -0.28), 0.0, col_rib_wood)
	_add_box(bst, Vector3(0.54, 0.54, 0.44), Vector3(0.0, 0.0, 0.46), 0.0, Color("#D6A542"))

	# 8.2m blades (1.85m sail width) angled at 44 deg reach top Y ~ 45.5m without top clipping
	for bi in range(4):
		var ang_deg := float(bi) * 90.0
		var br := Basis(Vector3.BACK, deg_to_rad(ang_deg))
		_add_box_basis(bst, Vector3(0.24, 8.20, 0.24), br * Vector3(0.0, 4.18, 0.14), br, col_rib_wood)
		var sail_b := br * Basis(Vector3.UP, deg_to_rad(8.0))
		_add_box_basis(bst, Vector3(1.85, 6.25, 0.07), br * Vector3(0.32, 4.95, 0.16), sail_b, col_sail)
		_add_box_basis(bst, Vector3(0.12, 6.35, 0.12), br * Vector3(1.24, 4.95, 0.16), sail_b, col_rib_wood)
		_add_box_basis(bst, Vector3(0.10, 6.35, 0.12), br * Vector3(-0.60, 4.95, 0.16), sail_b, col_rib_wood)
		_add_box_basis(bst, Vector3(1.92, 0.12, 0.12), br * Vector3(0.32, 8.10, 0.16), sail_b, col_rib_wood)
		_add_box_basis(bst, Vector3(1.92, 0.12, 0.12), br * Vector3(0.32, 1.80, 0.16), sail_b, col_rib_wood)
		for ri in range(6):
			var ry := 2.75 + float(ri) * 0.88
			_add_box_basis(bst, Vector3(1.85, 0.09, 0.11), br * Vector3(0.32, ry, 0.16), sail_b, col_rib_wood)

	_commit_st(bst, "GiantWindmillSailBladesMesh", windmill_blades_pivot, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_DYNAMIC)


func _build_cliff_chapel() -> void:
	# Raised stone pedestal terrace for Chapel (~55% of Windmill height; yaw -26 trims wide left roof wing behind raised Building D)
	_add_box(_st_plaza_static, Vector3(7.2, 3.0, 7.6), Vector3(CHAPEL_BASE.x, 24.6, CHAPEL_BASE.z), -26.0, Color("#A29480"))

	# 4-tier stone staircase leading down from Chapel terrace (Y=26.1m) to plaza alley (Y=24.0m) + flanking shrubs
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
		_add_box_local(_st_market, Vector3(0.85, 0.72, 0.85), shrub_p, -26.0 + side_x * 14.0, Color("#4E8438"))
		_add_box_local(_st_market, Vector3(0.55, 0.55, 0.55), shrub_p + Vector3(0.12, 0.34, 0.08), -12.0, Color("#629E44"))
	_place_voxel_glb(GLB_BARREL_FLOWERS, "ChapelStepBarrelL", Vector3(7.4, 24.0, -13.6), 18.0, 0.95, _market_root, true)
	_place_voxel_glb(GLB_BARREL_FLOWERS, "ChapelStepBarrelR", Vector3(10.8, 24.0, -13.8), -32.0, 0.95, _market_root, true)

	var chapel := load_glb_node(GLB_CHAPEL)
	if chapel != null:
		chapel.name = "CliffsideWindbellChapel"
		chapel.position = CHAPEL_BASE
		chapel.rotation_degrees.y = -26.0
		_landmarks_root.add_child(chapel)
		VoxelTownBuilderScript.apply_voxel_material_standards(chapel, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		_set_gi_mode_recursive(chapel, GeometryInstance3D.GI_MODE_STATIC)
		normalize_instance_to_height_and_ground(chapel, 9.6)
		asset_load_status["chapel"] = {"path": GLB_CHAPEL, "loaded": true}
	else:
		asset_load_status["chapel"] = {"path": GLB_CHAPEL, "loaded": false}


# ---------------------------------------------------------------------------
# 7. Octagonal Turquoise Fountain (X ~ 63%, Y ~ 83%, Clear Water Surface)
# ---------------------------------------------------------------------------
func _build_octagonal_fountain() -> void:
	var c := FOUNTAIN_CENTER
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col_stone := Color("#B8AC9A")
	var col_trim := Color("#D1C4B0")
	var col_dark := Color("#8A7E6E")

	# Low octagonal stone basin (rim height 0.56m so camera at Y=30.8m sees inside clearly!)
	for si in range(8):
		var a := float(si) / 8.0 * TAU + PI / 8.0
		var p_wall := Vector3(c.x + cos(a) * 1.98, c.y + 0.30, c.z + sin(a) * 1.98)
		var yaw_d := rad_to_deg(-a) + 90.0
		_add_box_local(st, Vector3(1.66, 0.58, 0.34), p_wall, yaw_d, col_stone)
		_add_box_local(st, Vector3(1.74, 0.14, 0.42), p_wall + Vector3(0.0, 0.32, 0.0), yaw_d, col_trim)

	# Dark pool floor + Central fluted pedestal + 2 wide stone water bowls + finial
	_add_box(st, Vector3(3.4, 0.14, 3.4), Vector3(c.x, c.y + 0.08, c.z), 22.5, col_dark)
	_add_box(st, Vector3(0.95, 1.15, 0.95), Vector3(c.x, c.y + 0.65, c.z), 22.5, col_stone)
	for rot_a in [0.0, 45.0]:
		_add_box(st, Vector3(1.55, 0.24, 1.55), Vector3(c.x, c.y + 1.28, c.z), rot_a, col_trim)
	_add_box(st, Vector3(0.58, 0.72, 0.58), Vector3(c.x, c.y + 1.72, c.z), 0.0, col_stone)
	for rot_a in [0.0, 45.0]:
		_add_box(st, Vector3(0.92, 0.20, 0.92), Vector3(c.x, c.y + 2.12, c.z), rot_a, col_trim)
	_add_box(st, Vector3(0.30, 0.55, 0.30), Vector3(c.x, c.y + 2.48, c.z), 0.0, col_trim)
	_commit_st(st, "OctagonalFountainStoneMesh", _market_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)

	# Luminous Turquoise Water Pool, Outer Crisp Foam Ring & Cascading Rim Streams
	var st_w := SurfaceTool.new()
	st_w.begin(Mesh.PRIMITIVE_TRIANGLES)
	for rot_a in [0.0, 45.0]:
		_add_box(st_w, Vector3(3.15, 0.08, 3.15), Vector3(c.x, c.y + 0.44, c.z), rot_a, Color("#34D6E0"))
		_add_box(st_w, Vector3(1.26, 0.06, 1.26), Vector3(c.x, c.y + 1.41, c.z), rot_a, Color("#4AE6EE"))
		_add_box(st_w, Vector3(0.70, 0.05, 0.70), Vector3(c.x, c.y + 2.23, c.z), rot_a, Color("#6AF2F6"))
	# Crisp light-cyan foam ring + central splash cushion on main water pool
	for fi in range(8):
		var fa := float(fi) / 8.0 * TAU + PI / 8.0
		var fp := Vector3(c.x + cos(fa) * 1.46, c.y + 0.485, c.z + sin(fa) * 1.46)
		_add_box_local(st_w, Vector3(1.18, 0.03, 0.14), fp, rad_to_deg(-fa) + 90.0, Color("#D8FBFF"))
	for rot_a in [0.0, 45.0]:
		_add_box(st_w, Vector3(1.36, 0.06, 1.36), Vector3(c.x, c.y + 0.475, c.z), rot_a, Color("#D8FBFF"))
	for ci in range(4):
		var ca := float(ci) / 4.0 * TAU + 0.4
		_add_box_local(st_w, Vector3(0.36, 0.92, 0.12), Vector3(c.x + cos(ca) * 0.76, c.y + 0.92, c.z + sin(ca) * 0.76), rad_to_deg(-ca) + 90.0, Color("#C6FAFF"))
		_add_box_local(st_w, Vector3(0.24, 0.78, 0.10), Vector3(c.x + cos(ca) * 0.44, c.y + 1.76, c.z + sin(ca) * 0.44), rad_to_deg(-ca) + 90.0, Color("#D8FBFF"))
	_commit_st(st_w, "OctagonalFountainWaterMesh", _market_root, _fountain_water_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)

	# Crisp Fountain Splash Droplets
	var p_mat := StandardMaterial3D.new()
	p_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	p_mat.albedo_color = Color("#E0FCFF", 0.85)
	var drop_mesh := BoxMesh.new()
	drop_mesh.size = Vector3(0.06, 0.06, 0.06)
	drop_mesh.material = p_mat

	var spray := CPUParticles3D.new()
	spray.name = "FountainSprayParticles"
	spray.position = c + Vector3(0.0, 2.75, 0.0)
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


# ---------------------------------------------------------------------------
# 8. Seven Striped Market Tents / Handcarts & Goods (Aligned to C2_03)
# ---------------------------------------------------------------------------
func _build_market_tents_and_carts() -> void:
	# 1. Left-front colorful striped conical pavilion (pulled inside frame so crates & flower boxes sit at Y=92..97%)
	_build_striped_conical_pavilion(Vector3(-7.2, 24.0, 0.2), 2.8, 2.75, 18.0, [
		Color("#D63E2E"), Color("#F2C438"), Color("#2A72B8"), Color("#2E9E8E")
	])
	_add_fruit_crate_cluster(Vector3(-5.8, 24.0, 1.4), 16.0, true)
	_add_fruit_crate_cluster(Vector3(-6.9, 24.0, 1.5), 6.0, true)

	# 2. Purple-and-white striped handcart behind pavilion #1
	_build_striped_market_cart(Vector3(-5.0, 24.0, -3.2), 2.3, 2.2, 28.0, Color("#8E52A8"), Color("#F6EFE2"))

	# 3. Center-back olive-green 4-corner tent in front of Building D
	_build_four_corner_tent(Vector3(0.2, 24.0, -8.8), 2.8, 2.6, 6.0, Color("#6C8E2E"), Color("#4B641E"))
	_add_fruit_crate_cluster(Vector3(-1.4, 24.0, -7.8), 12.0, false)

	# 4. Mid-right red-and-yellow striped handcart
	_build_striped_market_cart(Vector3(5.2, 24.0, -5.8), 2.5, 2.25, -42.0, Color("#D63C2C"), Color("#F4C834"))

	# 5. Mid-right cyan-turquoise-and-white striped handcart
	_build_striped_market_cart(Vector3(6.8, 24.0, -2.0), 2.5, 2.2, -55.0, Color("#2EA6AE"), Color("#F5EFE0"))

	# 6. Front-right lime-green-and-cream striped wooden stall
	_build_striped_gable_stall(Vector3(7.8, 24.0, 2.2), 2.4, 2.2, -74.0, Color("#6BA832"), Color("#EDE3C6"))

	# 7. Bottom-right yellow-blue striped pavilion + bottom-edge red-white awning peek
	_build_striped_conical_pavilion(Vector3(5.2, 24.0, 5.0), 2.7, 2.55, -24.0, [
		Color("#EBB828"), Color("#2468A8"), Color("#EBB828"), Color("#2468A8")
	])
	_build_striped_gable_stall(Vector3(2.2, 24.0, 6.8), 2.4, 2.0, 8.0, Color("#D84A3A"), Color("#F5EFE0"))

	# Rich barrels, ceramic pots, grain sacks & crates tucked beside stalls
	var barrel_spots: Array[Vector3] = [
		Vector3(-7.4, 24.0, 1.5), Vector3(-4.2, 24.0, -4.6), Vector3(-2.4, 24.0, -9.2),
		Vector3(2.8, 24.0, -9.0), Vector3(6.8, 24.0, -7.8), Vector3(8.2, 24.0, -0.2),
		Vector3(8.8, 24.0, 4.2), Vector3(4.0, 24.0, 2.6),
	]
	for bp_v in barrel_spots:
		var bp := bp_v as Vector3
		_add_box(_st_market, Vector3(0.56, 0.72, 0.56), bp + Vector3(0.0, 0.36, 0.0), 12.0, Color("#7D5230"))
		_add_box(_st_market, Vector3(0.60, 0.10, 0.60), bp + Vector3(0.0, 0.54, 0.0), 12.0, Color("#4A3E36"))
		_add_box(_st_market, Vector3(0.36, 0.44, 0.36), bp + Vector3(0.52, 0.22, 0.18), -18.0, Color("#C46E44"))


func _build_striped_conical_pavilion(pos: Vector3, width_m: float, height_m: float, yaw_deg: float, stripe_cols: Array[Color]) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var col_wood := Color("#6E482C")
	for sx in [-width_m * 0.38, width_m * 0.38]:
		for sz in [-width_m * 0.38, width_m * 0.38]:
			_add_box_local(_st_market, Vector3(0.12, height_m * 0.62, 0.12), pos + b * Vector3(sx, height_m * 0.31, sz), yaw_deg, col_wood)
	_add_box_local(_st_market, Vector3(width_m * 0.78, 0.72, width_m * 0.54), pos + b * Vector3(0.0, 0.36, 0.0), yaw_deg, Color("#8A5B36"))

	# Clean 12-sided radial sloped cone canopy + scalloped hanging skirt valance (zero blocky steps)
	var eave_y := height_m * 0.60
	var cone_h := height_m * 0.44
	var radius := width_m * 0.56
	_add_cone_pavilion_canopy(_st_market, pos + Vector3(0.0, eave_y, 0.0), radius, cone_h, 12, yaw_deg, stripe_cols)
	_add_box_local(_st_market, Vector3(0.18, 0.24, 0.18), pos + Vector3(0.0, eave_y + cone_h + 0.08, 0.0), yaw_deg, Color("#E5B842"))


func _build_four_corner_tent(pos: Vector3, width_m: float, height_m: float, yaw_deg: float, col_main: Color, col_trim: Color) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	for sx in [-width_m * 0.42, width_m * 0.42]:
		for sz in [-width_m * 0.42, width_m * 0.42]:
			_add_box_local(_st_market, Vector3(0.14, height_m * 0.64, 0.14), pos + b * Vector3(sx, height_m * 0.32, sz), yaw_deg, Color("#5E3E26"))
	_add_box_local(_st_market, Vector3(width_m * 0.72, 0.72, width_m * 0.48), pos + b * Vector3(0.0, 0.36, 0.0), yaw_deg, Color("#8C5D38"))
	for ti in range(5):
		var frac := float(ti) / 4.0
		var tw := lerpf(width_m + 0.2, 0.35, frac)
		var cy := height_m * 0.62 + frac * height_m * 0.36
		_add_box_local(_st_market, Vector3(tw, 0.22, tw * 0.94), pos + b * Vector3(0.0, cy, 0.0), yaw_deg, col_trim if ti == 0 else col_main)


func _build_striped_market_cart(pos: Vector3, width_m: float, height_m: float, yaw_deg: float, col_a: Color, col_b: Color) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var col_wood := Color("#784E2E")
	# Cart bed + wooden spoked wheels + front push handles
	_add_box_local(_st_market, Vector3(width_m * 0.86, 0.48, 1.25), pos + b * Vector3(0.0, 0.62, 0.0), yaw_deg, col_wood)
	for sx in [-width_m * 0.32, width_m * 0.32]:
		for sz in [-0.68, 0.68]:
			_add_box_local(_st_market, Vector3(0.68, 0.68, 0.12), pos + b * Vector3(sx, 0.34, sz), yaw_deg, Color("#4E321E"))
			_add_box_local(_st_market, Vector3(0.20, 0.20, 0.16), pos + b * Vector3(sx, 0.34, sz), yaw_deg, Color("#C49A56"))
	_add_box_local(_st_market, Vector3(0.65, 0.10, 0.10), pos + b * Vector3(-width_m * 0.56, 0.68, -0.35), yaw_deg, col_wood)
	_add_box_local(_st_market, Vector3(0.65, 0.10, 0.10), pos + b * Vector3(-width_m * 0.56, 0.68, 0.35), yaw_deg, col_wood)

	# 4 corner posts & striped canopy stripes along width
	for sx in [-width_m * 0.38, width_m * 0.38]:
		for sz in [-0.55, 0.55]:
			_add_box_local(_st_market, Vector3(0.11, height_m * 0.64, 0.11), pos + b * Vector3(sx, 0.85 + height_m * 0.26, sz), yaw_deg, col_wood)
	var stripes := 7
	var sw := (width_m + 0.24) / float(stripes)
	for si in range(stripes):
		var ox := -width_m * 0.5 - 0.12 + (float(si) + 0.5) * sw
		var col := col_a if (si % 2 == 0) else col_b
		_add_box_basis(_st_market, Vector3(sw + 0.01, 0.16, 1.56), pos + b * Vector3(ox, height_m - 0.15, 0.0), b * Basis(Vector3.RIGHT, deg_to_rad(10.0)), col)

	# Goods on cart bed (bread & colored produce)
	_add_box_local(_st_market, Vector3(0.60, 0.26, 0.48), pos + b * Vector3(-0.36, 0.98, 0.0), yaw_deg, Color("#D94232"))
	_add_box_local(_st_market, Vector3(0.60, 0.26, 0.48), pos + b * Vector3(0.36, 0.98, 0.0), yaw_deg, Color("#E2AE52"))


func _build_striped_gable_stall(pos: Vector3, width_m: float, height_m: float, yaw_deg: float, col_a: Color, col_b: Color) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var col_wood := Color("#6E482C")
	for sx in [-width_m * 0.40, width_m * 0.40]:
		for sz in [-0.62, 0.62]:
			_add_box_local(_st_market, Vector3(0.12, height_m * 0.80, 0.12), pos + b * Vector3(sx, height_m * 0.40, sz), yaw_deg, col_wood)
	_add_box_local(_st_market, Vector3(width_m * 0.82, 0.68, 0.88), pos + b * Vector3(0.0, 0.34, 0.0), yaw_deg, Color("#8E5E36"))
	var stripes := 7
	var sw := (width_m + 0.20) / float(stripes)
	for si in range(stripes):
		var ox := -width_m * 0.5 - 0.10 + (float(si) + 0.5) * sw
		var col := col_a if (si % 2 == 0) else col_b
		_add_box_basis(_st_market, Vector3(sw + 0.01, 0.15, 1.66), pos + b * Vector3(ox, height_m * 0.86, 0.0), b * Basis(Vector3.RIGHT, deg_to_rad(14.0)), col)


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


# ---------------------------------------------------------------------------
# 9. Two Hanging Pennant Flag Ropes + Vertical Street Banners
# ---------------------------------------------------------------------------
func _build_pennant_ropes_and_banners() -> void:
	# Rope 1: Lowered cleanly into the D-E open alley below Chapel doorway (Y_screen ~ 60%..63%, zero Chapel occlusion)
	_add_catenary_pennant_rope(Vector3(5.2, 26.8, -12.6), Vector3(8.8, 26.8, -9.0))
	# Rope 2: Cleanly spanning open alley between Building E & Building F
	_add_catenary_pennant_rope(Vector3(9.4, 28.8, -3.2), Vector3(9.6, 28.4, 0.2))

	# Vertical cloth shop banners along Building C, D, E, F eaves
	var banner_specs: Array[Array] = [
		[Vector3(-3.6, 26.8, -12.5), 12.0, Color("#C9362C")],
		[Vector3(-2.4, 26.8, -12.2), 12.0, Color("#E8B432")],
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
# 10. Route A Oaks, Flower Boxes & Edge Grass Tufts (ZERO Route B Trees!)
# ---------------------------------------------------------------------------
func _build_trees_flowers_and_grass() -> void:
	# Two lush Route A 3D volumetric white-oak trees tucked cleanly on backdrop ledges (unblocking b_house_01 & b_house_06)
	_place_voxel_glb(GLB_OAK_TREE, "PlazaOakLeftCliff", Vector3(-4.9, 23.8, -16.8), 22.0, 1.05, _market_root, true)
	_place_voxel_glb(GLB_OAK_TREE, "PlazaOakRightChapel", Vector3(19.0, 25.0, -18.0), -35.0, 1.18, _market_root, true)

	# Flower barrels along west balustrade, fountain border, and shop fronts (in-frame foreground positions)
	var flower_barrels: Array[Vector3] = [
		Vector3(-9.2, 24.0, 1.6), Vector3(-9.1, 24.0, 1.8), Vector3(-8.4, 24.0, -1.6),
		Vector3(-7.4, 24.0, -5.8), Vector3(-6.4, 24.0, -9.8), Vector3(-7.6, 24.0, 2.0),
		Vector3(8.4, 24.0, -3.6), Vector3(8.6, 24.0, 0.4),
	]
	for fi in range(flower_barrels.size()):
		_place_voxel_glb(GLB_BARREL_FLOWERS, "PlazaFlowerBarrel_%d" % fi, flower_barrels[fi], float(fi) * 35.0, 1.0, _market_root, true)

	# Custom rectangular blooming flower boxes cleanly unclipped in lower-left market & beside Chapel stairway
	var box_spots: Array[Array] = [
		[Vector3(-8.0, 24.0, 1.2), 14.0],
		[Vector3(-9.2, 24.0, 0.8), 10.0],
		[Vector3(-5.6, 24.0, 2.0), 18.0],
		[Vector3(10.0, 26.1, -15.3), -26.0],
	]
	for bx_v in box_spots:
		var bx := bx_v as Array
		var bp: Vector3 = bx[0] as Vector3
		var byaw := float(bx[1])
		_add_box_local(_st_market, Vector3(1.15, 0.36, 0.46), bp + Vector3(0.0, 0.18, 0.0), byaw, Color("#7A4D2E"))
		_add_box_local(_st_market, Vector3(1.02, 0.18, 0.36), bp + Vector3(0.0, 0.41, 0.0), byaw, Color("#56903B"))
		_add_box_local(_st_market, Vector3(0.32, 0.18, 0.26), bp + Vector3(-0.24, 0.50, 0.0), byaw, Color("#F26692"))
		_add_box_local(_st_market, Vector3(0.30, 0.18, 0.26), bp + Vector3(0.22, 0.50, 0.04), byaw, Color("#F9D63E"))

	# Edge grass tufts (Route A grass_patch_vox) along West balustrade base & cliff stones
	var grass_spots: Array[Vector3] = [
		Vector3(-10.4, 24.0, 6.2), Vector3(-9.8, 24.0, 3.4), Vector3(-9.0, 24.0, -0.4),
		Vector3(-8.2, 24.0, -3.8), Vector3(-7.0, 24.0, -7.8), Vector3(-6.0, 24.0, -11.4),
		Vector3(-4.6, 24.0, -13.2), Vector3(8.9, 24.0, -8.5),
	]
	for gi in range(grass_spots.size()):
		_place_voxel_glb(GLB_GRASS_PATCH, "PlazaEdgeGrass_%d" % gi, grass_spots[gi], float(gi) * 42.0, 1.15, _market_root, false)

	# Rest benches & wooden tavern table set near left balustrade
	_place_voxel_glb(GLB_TAVERN_TABLE, "LeftBalustradeTable", Vector3(-7.8, 24.0, -3.8), 16.0, 1.0, _market_root, true)
	_place_voxel_glb(GLB_BENCH, "PlazaBenchNorth", Vector3(2.2, 24.0, -11.4), 12.0, 1.0, _market_root, true)


# ---------------------------------------------------------------------------
# 11. Five Slender Black Wrought-Iron Street Lamps (NO Giant White Blocks!)
# ---------------------------------------------------------------------------
func _build_iron_street_lamps() -> void:
	var lamp_positions: Array[Vector3] = [
		Vector3(-8.4, 24.0, 0.2),   # Left balustrade mid-back
		Vector3(-8.6, 24.0, 1.4),   # Left foreground cleanly visible inside bottom-left frame beside Pavilion #1
		Vector3(-3.6, 24.0, -5.8),  # Plaza center-left mid lane
		Vector3(-4.5, 24.0, 2.2),   # Foreground center-left cleanly LEFT of fountain (X_screen ~ 53%, zero fountain overlap!)
		Vector3(3.4,  24.0, -8.2),  # Back-right in front of Building D/E alley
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
		# Stepped cast-iron base + slender 0.08m post + lantern frame & pointed hood
		_add_box(st_iron, Vector3(0.28, 0.24, 0.28), lp + Vector3(0.0, 0.12, 0.0), 0.0, col_iron)
		_add_box(st_iron, Vector3(0.08, 2.26, 0.08), lp + Vector3(0.0, 1.25, 0.0), 0.0, col_iron)
		_add_box(st_iron, Vector3(0.24, 0.05, 0.24), lp + Vector3(0.0, 2.38, 0.0), 0.0, col_iron)
		# 4 slim corner ribs framing the open lantern cage
		for sx in [-0.09, 0.09]:
			for sz in [-0.09, 0.09]:
				_add_box(st_iron, Vector3(0.025, 0.28, 0.025), lp + Vector3(sx, 2.54, sz), 0.0, col_iron)
		_add_box(st_iron, Vector3(0.30, 0.07, 0.30), lp + Vector3(0.0, 2.70, 0.0), 0.0, col_iron)
		_add_box(st_iron, Vector3(0.16, 0.11, 0.16), lp + Vector3(0.0, 2.78, 0.0), 0.0, col_iron)

		# Small high-contrast dual-tone warm orange-gold ember inside lantern (never an opaque white block!)
		_add_box(st_outer, Vector3(0.14, 0.20, 0.14), lp + Vector3(0.0, 2.53, 0.0), 0.0, Color("#FF9018"))
		_add_box(st_core, Vector3(0.08, 0.12, 0.08), lp + Vector3(0.0, 2.54, 0.0), 0.0, Color("#FFF094"))

		var omni := OmniLight3D.new()
		omni.name = "LampWarmGlow_%d" % li
		omni.position = lp + Vector3(0.0, 2.54, 0.0)
		omni.light_color = Color("#FFAA44")
		omni.light_energy = 0.65
		omni.omni_range = 4.0
		omni.omni_attenuation = 1.60
		omni.shadow_enabled = false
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
# 12. Ten 2.6-Head-Body Chibi Villagers Positioned Per C2_03 Blueprint
# ---------------------------------------------------------------------------
func _build_ten_chibi_villagers() -> void:
	var villager_specs: Array[Dictionary] = [
		# 1. Blue-vest traveler walking right-southeast across foreground plaza
		{"prefix": "villager_01", "fallback": "aren", "pos": Vector3(-3.2, 24.0, 1.4), "yaw": 68.0, "motion": "walk"},
		# 2. Baker woman with apron standing bottom-right of fountain facing left
		{"prefix": "villager_02", "fallback": "mia",  "pos": Vector3(2.4, 24.0, 2.2),  "yaw": -55.0, "motion": "idle"},
		# 3. Foreground-bottom center figure peeking near bottom frame by fountain
		{"prefix": "villager_05", "fallback": "aren", "pos": Vector3(-1.0, 24.0, 4.4), "yaw": 125.0, "motion": "walk"},
		# 4. Resident resting/chatting beside left balustrade table
		{"prefix": "villager_08", "fallback": "aren", "pos": Vector3(-8.4, 24.0, -3.0), "yaw": 82.0, "motion": "idle"},
		# 5. Patron/merchant standing beside purple-white striped cart
		{"prefix": "villager_03", "fallback": "lina", "pos": Vector3(-4.2, 24.0, -1.6), "yaw": -28.0, "motion": "idle"},
		# 6. Woman in rose dress chatting in front of center olive-green tent
		{"prefix": "villager_04", "fallback": "lina", "pos": Vector3(-0.9, 24.0, -5.8), "yaw": 74.0, "motion": "idle"},
		# 7. Kid/companion facing woman in front of olive-green tent
		{"prefix": "villager_06", "fallback": "mia",  "pos": Vector3(0.3, 24.0, -5.6),  "yaw": -105.0, "motion": "idle"},
		# 8. Florist inspecting mid-right red-yellow / cyan-white market carts
		{"prefix": "villager_07", "fallback": "lina", "pos": Vector3(4.2, 24.0, -3.6),  "yaw": 35.0, "motion": "idle"},
		# 9. Craftsman standing near cyan-white cart & lime stall
		{"prefix": "aren",        "fallback": "aren", "pos": Vector3(5.8, 24.0, 0.2),   "yaw": -42.0, "motion": "idle"},
		# 10. Shopkeeper/Mia welcoming customers at Building F corner
		{"prefix": "mia",         "fallback": "mia",  "pos": Vector3(8.4, 24.0, 3.4),   "yaw": -62.0, "motion": "idle"},
	]

	var loaded_villagers: Array[Dictionary] = []
	for idx in range(villager_specs.size()):
		var vs: Dictionary = villager_specs[idx]
		var pref := str(vs["prefix"])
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

		# Preserve handcrafted baked poses (holding baskets/flour/cane) on idle villager_02..08,
		# and run procedural 2-bone IK rig on walking travelers or hero cast members.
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
						# Cool-neutral lift neutralizes warm sun caramel cast so stucco reads crisp cream white (#F0E4CC)
						sm.albedo_color = Color(sm.albedo_color.r * 1.04, sm.albedo_color.g * 1.09, sm.albedo_color.b * 1.14, sm.albedo_color.a)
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
		# Clockwise viewed from outside
		st.set_color(lin_col)
		st.set_normal(nrm)
		st.add_vertex(b1)
		st.add_vertex(t1)
		st.add_vertex(t0)
		st.add_vertex(b1)
		st.add_vertex(t0)
		st.add_vertex(b0)
		if cap_ends:
			# Top cap (+Y normal, clockwise viewed from +Y: center -> t0 -> t1)
			st.set_color(lin_col)
			st.set_normal(Vector3.UP)
			st.add_vertex(center_top)
			st.add_vertex(t0)
			st.add_vertex(t1)
			# Bottom cap (-Y normal, clockwise viewed from -Y: center -> b1 -> b0)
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

		# Outer radial roof wedge (clockwise viewed from outside)
		st.set_color(lin_col)
		st.set_normal(nrm_out)
		st.add_vertex(p1)
		st.add_vertex(apex)
		st.add_vertex(p0)

		# Underside roof facet so canopy looks solid from low angle too
		var lin_dark := col.darkened(0.22).srgb_to_linear()
		st.set_color(lin_dark)
		st.set_normal(-nrm_out)
		st.add_vertex(p0)
		st.add_vertex(apex)
		st.add_vertex(p1)

		# Crisp hanging scalloped rim skirt along outer eave edge
		var skirt_mid := (p0 + p1) * 0.5 - Vector3(0.0, 0.08, 0.0)
		var seg_w := (p1 - p0).length() + 0.02
		var seg_yaw := rad_to_deg(atan2(-(p1.z - p0.z), p1.x - p0.x))
		_add_box_local(st, Vector3(seg_w, 0.16, 0.06), skirt_mid, seg_yaw, col)


func _right_back_ridge_height(x: float, z: float) -> float:
	# Distant faceted V-ridge skyline (strictly capped Y <= 48.0m -> Y_screen ~ 28%..38%, sky open above!)
	var h: float = 16.0
	# Main right alpine crest around (X=88, Z=-90) -> peak Y ~ 47.0m (Y_screen ~ 30%)
	var u1: float = (x - 88.0) / 48.0
	var v1: float = (z + 90.0) / 22.0
	var r1: float = maxf(0.0, 1.0 - sqrt(u1 * u1 + v1 * v1 + 0.015))
	var crest1: float = 16.0 + pow(r1, 1.08) * 31.0
	# Secondary right shoulder crest around (X=124, Z=-80) -> peak Y ~ 43.0m
	var u2: float = (x - 124.0) / 38.0
	var v2: float = (z + 80.0) / 20.0
	var r2: float = maxf(0.0, 1.0 - sqrt(u2 * u2 + v2 * v2 + 0.018))
	var crest2: float = 16.0 + pow(r2, 1.12) * 27.0
	# Low saddle dipping behind Chapel toward valley (X=52, Z=-84) -> Y ~ 34.5m (Y_screen ~ 42%)
	var u3: float = (x - 52.0) / 28.0
	var v3: float = (z + 84.0) / 18.0
	var r3: float = maxf(0.0, 1.0 - sqrt(u3 * u3 + v3 * v3 + 0.02))
	var crest3: float = 16.0 + pow(r3, 1.15) * 18.5
	h = maxf(crest1, maxf(crest2, crest3))
	# Crisp lateral mountain ridge ribs (non-uniform angled spurs instead of smooth dome)
	var rib_env: float = clampf((h - 20.0) / 22.0, 0.0, 1.0)
	h += rib_env * (sin(x * 0.16 + z * 0.11) * 1.45 + cos(x * 0.27 - z * 0.21) * 0.85)
	return minf(h, 48.0)


func _right_fore_ridge_height(x: float, z: float) -> float:
	# Closer forested spur descending behind east street (Y = 24..37.5m -> Y_screen ~ 38%..47%)
	var u1: float = (x - 74.0) / 46.0
	var v1: float = (z + 52.0) / 22.0
	var r1: float = maxf(0.0, 1.0 - sqrt(u1 * u1 + v1 * v1 + 0.02))
	var spur1: float = 16.0 + pow(r1, 1.10) * 21.5
	var u2: float = (x - 36.0) / 28.0
	var v2: float = (z + 44.0) / 22.0
	var r2: float = maxf(0.0, 1.0 - sqrt(u2 * u2 + v2 * v2 + 0.025))
	var spur2: float = 16.0 + pow(r2, 1.15) * 13.5
	var h: float = maxf(spur1, spur2)
	var rib_env: float = clampf((h - 20.0) / 14.0, 0.0, 1.0)
	h += rib_env * (sin(x * 0.18 - z * 0.14) * 1.05 + cos(x * 0.31 + z * 0.19) * 0.65)
	return minf(h, 38.5)


func _emit_faceted_ridge_layer(
	st: SurfaceTool,
	x_min: float,
	x_max: float,
	z_min: float,
	z_max: float,
	nx: int,
	nz: int,
	is_fore_layer: bool,
	col_lit: Color,
	col_shadow: Color,
	col_foot: Color
) -> void:
	var pts: Array[Array] = []
	for ix in range(nx + 1):
		var col_pts: Array[Vector3] = []
		var fx: float = float(ix) / float(nx)
		var base_x: float = lerpf(x_min, x_max, fx)
		for iz in range(nz + 1):
			var fz: float = float(iz) / float(nz)
			var base_z: float = lerpf(z_min, z_max, fz)
			# Jitter interior grid nodes organically so ZERO square checkerboard strips appear
			var edge_mask: float = 1.0 if (ix > 0 and ix < nx and iz > 0 and iz < nz) else 0.0
			var jx: float = edge_mask * sin(float(ix) * 1.93 + float(iz) * 2.41) * 2.1
			var jz: float = edge_mask * cos(float(ix) * 2.67 - float(iz) * 1.57) * 1.6
			var x: float = base_x + jx
			var z: float = base_z + jz
			var y: float = _right_fore_ridge_height(x, z) if is_fore_layer else _right_back_ridge_height(x, z)
			col_pts.append(Vector3(x, y, z))
		pts.append(col_pts)

	for ix in range(nx):
		for iz in range(nz):
			var p00: Vector3 = pts[ix][iz]
			var p10: Vector3 = pts[ix + 1][iz]
			var p01: Vector3 = pts[ix][iz + 1]
			var p11: Vector3 = pts[ix + 1][iz + 1]
			var tris: Array = []
			if (ix + iz) % 2 == 0:
				tris = [[p00, p10, p11], [p00, p11, p01]]
			else:
				tris = [[p00, p10, p01], [p10, p11, p01]]
			for tri_v in tris:
				var tri := tri_v as Array
				var a: Vector3 = tri[0] as Vector3
				var b: Vector3 = tri[1] as Vector3
				var c: Vector3 = tri[2] as Vector3
				var nrm: Vector3 = -((b - a).cross(c - a)).normalized()
				if nrm.y < 0.0:
					nrm = -nrm
				var avg_y: float = (a.y + b.y + c.y) / 3.0
				var lit_t: float = dot_sun_approx(nrm)
				var col: Color = col_shadow.lerp(col_lit, lit_t)
				if is_fore_layer:
					var foot_t: float = clampf(1.0 - (avg_y - 24.5) / 10.5, 0.0, 1.0)
					col = col.lerp(col_foot, foot_t * 0.80)
				else:
					var ridge_mist: float = clampf(1.0 - (avg_y - 26.0) / 18.0, 0.0, 1.0) * 0.34
					col = col.lerp(Color("#88B2BC"), ridge_mist)
				var lin_col: Color = col.srgb_to_linear()
				st.set_color(lin_col)
				st.set_normal(nrm)
				st.add_vertex(a)
				st.add_vertex(b)
				st.add_vertex(c)


func _add_right_alpine_ridges_r2(
	st: SurfaceTool,
	col_lit: Color,
	col_shadow: Color,
	col_foot: Color
) -> void:
	# Layer A: Distant crisp-faceted alpine skyline (Z=-106..-72, max Y_world=48.0m -> Y_screen~28..38%)
	_emit_faceted_ridge_layer(st, 30.0, 154.0, -106.0, -72.0, 22, 9, false, col_lit, col_shadow, col_foot)
	# Layer B: Midground forested spur & mist transition (Z=-68..-22, max Y_world=38.5m -> Y_screen~38..47%)
	_emit_faceted_ridge_layer(st, 18.0, 144.0, -68.0, -22.0, 20, 10, true, col_lit, col_shadow, col_foot)


static func dot_sun_approx(nrm: Vector3) -> float:
	var sun_dir := Vector3(-0.88, 0.36, 0.30).normalized()
	return clampf(nrm.dot(sun_dir) * 0.90 + 0.46, 0.0, 1.0)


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


func _add_canyon_gorge_wall(
	st: SurfaceTool,
	x_min: float,
	x_max: float,
	z_pos: float,
	y_bot: float,
	y_mid: float,
	y_rim: float,
	col_top: Color,
	col_bot: Color,
	phase_sign: float
) -> void:
	# Wide full-span river gorge cliff silhouette (eliminates ALL 90-deg edges and bottom white gaps!)
	var segs: int = 34
	var rows: int = 5
	var grid: Array = []
	for ix in range(segs + 1):
		var fx: float = float(ix) / float(segs)
		var x: float = lerpf(x_min, x_max, fx)
		var gorge_u: float = clampf((x + 15.0) / 17.5, -1.0, 1.0)
		var valley_t: float = pow(absf(gorge_u), 1.35)
		var crag: float = sin(x * 0.24 * phase_sign + 0.7) * 0.85 + cos(x * 0.47 - phase_sign) * 0.45
		var y_top: float = lerpf(y_mid, y_rim, valley_t) + crag
		y_top = clampf(y_top, y_bot + 4.0, 22.4)
		var col_pts: Array[Vector3] = []
		var col_cols: Array[Color] = []
		for iy in range(rows + 1):
			var fy: float = float(iy) / float(rows)
			var y: float = lerpf(y_bot, y_top, fy)
			var z: float = z_pos + sin(x * 0.14 + fy * 1.6) * 2.2
			col_pts.append(Vector3(x, y, z))
			var col: Color = col_bot.lerp(col_top, pow(fy, 0.85))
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
			# Clockwise viewed from +Z: p_tl -> p_tr -> p_br, and p_tl -> p_br -> p_bl
			st.set_normal(Vector3(0.0, 0.18, 0.98).normalized())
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
