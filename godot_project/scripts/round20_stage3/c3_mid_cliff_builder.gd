extends Node3D
class_name C3MidCliffBuilder

## Round 20 Stage 3B (Round 2 Overhaul): +12m Mid-Cliff City, 7-Arch Entrance Bridge,
## Continuous Terraced Warm-Ochre Sandstone Cliffs (ZERO black blinds), Route B Buildings,
## Smooth Teal Harbor Water, Foaming Waterfall, Chunky Timber Elevator & 180-deg Painted Panorama.

const VoxelTownBuilderScript := preload("res://scripts/voxel_r11/voxel_town_builder.gd")
const PlazaBuilderScript := preload("res://scripts/round20_stage3/c3_plaza_and_horizon_builder.gd")

const SHADER_CLIFF_SANDSTONE := "res://shaders/round20_stage3/cliff_sandstone_s3.gdshader"
const SHADER_HARBOR_WATER := "res://shaders/round20_stage3/harbor_water_s3.gdshader"
const SHADER_WATERFALL := "res://shaders/round20_stage3/waterfall_s3.gdshader"
const SHADER_PLAZA_COBBLE := "res://shaders/round20_stage3/plaza_cobble_s3.gdshader"
const SHADER_HORIZON_BACKDROP := "res://shaders/round20_stage3/horizon_backdrop_s3.gdshader"
const TEX_HORIZON_PANORAMA := "res://assets/round20_stage3/backdrop/s3_horizon_panorama.png"

const GLB_PINE_TREE := "res://assets/voxel_r11/props/pine_tree_vox.glb"
const GLB_WHEAT_FIELD := "res://assets/voxel_r11/props/wheat_field_vox.glb"
const GLB_BARREL_FLOWERS := "res://assets/voxel_r11/props/barrel_flowers_vox.glb"
const GLB_WATERWHEEL := "res://assets/voxel_r11/props/waterwheel_vox.glb"

const STAGE3_ROUTE_B_DIR := "res://assets/round20_stage3/route_b_buildings"
const STAGE25_ROUTE_B_DIR := "res://assets/round20_stage25/route_b_houses"
const VILLAGERS_DIR := "res://assets/round20_stage25/villagers_chibi"

# Adjust per-asset yaw offset here after s3_buildings_studio.png front (+Z) review
const STAGE3_YAW_OFFSETS := {
	"cliff_stilt_a": 0.0,
	"cliff_carved_b": 0.0,
	"cliff_gatehouse_c": 0.0,
	"mill_house": 0.0,
	"harbor_warehouse": -90.0,
}

# Collinear bridge axis leading straight from foreground bridge deck -> Gatehouse -> Windmill & Chapel!
const BRIDGE_START := Vector3(-46.0, 11.6, 12.0)
const BRIDGE_END := Vector3(-12.6, 12.2, -9.6)
const WATERFALL_X := 15.2
const WATERFALL_Z := 7.8
const ELEVATOR_POS := Vector3(23.0, 0.0, 9.8)

var harbor_mode_enabled: bool = false
var external_elevator_control: bool = false
var asset_load_status: Dictionary = {}
var prop_collider_specs: Array[Dictionary] = []
var elevator_car_pivot: Node3D = null
var waterwheel_pivot: Node3D = null
var _lamp_lights: Array[OmniLight3D] = []
var _anim_time: float = 0.0

var _world_root: Node3D = null
var _cliff_root: Node3D = null
var _bridge_root: Node3D = null
var _houses_root: Node3D = null
var _boardwalk_root: Node3D = null
var _water_elev_root: Node3D = null
var _harbor_root: Node3D = null
var _horizon_root: Node3D = null
var _props_root: Node3D = null
var _villagers_root: Node3D = null
var _pano_cliff: MeshInstance3D = null
var _pano_bridge: MeshInstance3D = null

var _proc_mat: Material = null
var _cliff_mat: Material = null
var _masonry_mat: Material = null
var _quay_cobble_mat: Material = null
var _water_mat: Material = null
var _waterfall_mat: Material = null
var _foam_mat: StandardMaterial3D = null
var _horizon_mat: StandardMaterial3D = null
var _emissive_win_mat: StandardMaterial3D = null
var _flame_outer_mat: StandardMaterial3D = null
var _flame_core_mat: StandardMaterial3D = null

var _st_cliff: SurfaceTool = null
var _st_masonry: SurfaceTool = null
var _st_harbor_stone: SurfaceTool = null
var _st_wood: SurfaceTool = null
var _st_foliage: SurfaceTool = null
var _st_water: SurfaceTool = null
var _st_waterfall: SurfaceTool = null
var _st_foam: SurfaceTool = null
var _st_windows: SurfaceTool = null
var _st_flame_outer: SurfaceTool = null
var _st_flame_core: SurfaceTool = null


func build_scene() -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()

	asset_load_status.clear()
	prop_collider_specs.clear()
	_lamp_lights.clear()
	elevator_car_pivot = null
	waterwheel_pivot = null
	_pano_cliff = null
	_pano_bridge = null

	_init_materials()

	_world_root = _make_child("Stage3BMidCliffWorld", self)
	_horizon_root = _make_child("ValleyAndWheatHorizon", _world_root)
	_cliff_root = _make_child("TerracedSandstoneCliffMountain", _world_root)
	_bridge_root = _make_child("EntranceBridgeAndGatehouse", _world_root)
	_houses_root = _make_child("MidCliffHangingHouses", _world_root)
	_boardwalk_root = _make_child("CantileveredBoardwalkAndStairs", _world_root)
	_water_elev_root = _make_child("WaterfallAndTimberElevator", _world_root)
	_harbor_root = _make_child("HarborBasinAndWaterwheel", _world_root)
	_props_root = _make_child("MidCliffPropsAndLanterns", _world_root)
	_villagers_root = _make_child("MidCliffVillagers", _world_root)

	_st_cliff = _begin_st()
	_st_masonry = _begin_st()
	_st_harbor_stone = _begin_st()
	_st_wood = _begin_st()
	_st_foliage = _begin_st()
	_st_water = _begin_st()
	_st_waterfall = _begin_st()
	_st_foam = _begin_st()
	_st_windows = _begin_st()
	_st_flame_outer = _begin_st()
	_st_flame_core = _begin_st()

	_build_terraced_sandstone_cliff_mountain()
	_build_entrance_bridge()
	_build_gatehouse_and_midcliff_houses()
	_build_boardwalk_stairs_and_props()
	_build_waterfall_and_elevator()
	_build_harbor_and_wheat_horizon()
	_build_midcliff_villagers()

	_commit_st(_st_cliff, "TerracedSandstoneCliffMesh", _cliff_root, _cliff_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	_commit_st(_st_masonry, "BridgeAndGatehouseMasonryMesh", _bridge_root, _masonry_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	_commit_st(_st_harbor_stone, "HarborQuayCobbleMesh", _harbor_root, _quay_cobble_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	_commit_st(_st_wood, "BoardwalkTimberAndCraftMesh", _boardwalk_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	_commit_st(_st_foliage, "CliffShrubsAndWheatMesh", _cliff_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_STATIC)
	_commit_st(_st_water, "HarborSmoothTurquoiseWaterMesh", _harbor_root, _water_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)
	_commit_st(_st_waterfall, "CliffWaterfallStreamMesh", _water_elev_root, _waterfall_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)
	_commit_st(_st_foam, "WaterfallFoamAndMistMesh", _water_elev_root, _foam_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)
	_commit_st(_st_windows, "MidCliffWarmWindowsMesh", _houses_root, _emissive_win_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)
	_commit_st(_st_flame_outer, "MidCliffLampHalosMesh", _props_root, _flame_outer_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)
	_commit_st(_st_flame_core, "MidCliffLampCoresMesh", _props_root, _flame_core_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)


func update_animations(dt: float) -> void:
	_anim_time += dt
	if waterwheel_pivot != null and is_instance_valid(waterwheel_pivot):
		waterwheel_pivot.rotate_x(deg_to_rad(-18.0) * dt)
	if not external_elevator_control and elevator_car_pivot != null and is_instance_valid(elevator_car_pivot):
		elevator_car_pivot.position.y = 16.2 + sin(_anim_time * 0.45) * 2.4


func set_world_visible(vis: bool) -> void:
	if _world_root != null:
		_world_root.visible = vis


func set_horizon_for_preset(preset_name: String) -> void:
	if preset_name.begins_with("3c_") or preset_name.begins_with("3d_") or preset_name.begins_with("3e_"):
		if _pano_cliff != null and is_instance_valid(_pano_cliff):
			_pano_cliff.visible = false
		if _pano_bridge != null and is_instance_valid(_pano_bridge):
			_pano_bridge.visible = false
		return
	var use_bridge := (preset_name == "3b_bridge")
	if _pano_cliff != null and is_instance_valid(_pano_cliff):
		_pano_cliff.visible = not use_bridge
	if _pano_bridge != null and is_instance_valid(_pano_bridge):
		_pano_bridge.visible = use_bridge


func _init_materials() -> void:
	_proc_mat = VoxelTownBuilderScript.get_shared_procedural_vc_material()

	var cliff_sh := load(SHADER_CLIFF_SANDSTONE) as Shader
	if cliff_sh != null:
		var csm := ShaderMaterial.new()
		csm.shader = cliff_sh
		_cliff_mat = csm
	else:
		var cfb := StandardMaterial3D.new()
		cfb.vertex_color_use_as_albedo = true
		cfb.vertex_color_is_srgb = false
		cfb.roughness = 0.89
		_cliff_mat = cfb

	var msm_sh := load(SHADER_CLIFF_SANDSTONE) as Shader
	if msm_sh != null:
		var msm := ShaderMaterial.new()
		msm.shader = msm_sh
		msm.set_shader_parameter("strata_contrast", 0.09)
		msm.set_shader_parameter("strata_scale_y", 1.75)
		msm.set_shader_parameter("relief_strength", 0.16)
		msm.set_shader_parameter("warm_lit_ochre", Color("#C2B49F"))
		msm.set_shader_parameter("warm_mid_ochre", Color("#AA9C87"))
		msm.set_shader_parameter("deep_amber_rock", Color("#877966"))
		_masonry_mat = msm
	else:
		_masonry_mat = _proc_mat

	var qsh := load(SHADER_PLAZA_COBBLE) as Shader
	if qsh != null:
		var qsm := ShaderMaterial.new()
		qsm.shader = qsh
		qsm.set_shader_parameter("stone_warm_a", Color("#A89882"))
		qsm.set_shader_parameter("stone_warm_b", Color("#BEB09A"))
		qsm.set_shader_parameter("stone_weathered", Color("#867864"))
		qsm.set_shader_parameter("mortar_color", Color("#544537"))
		qsm.set_shader_parameter("fountain_center_xz", Vector2(999.0, 999.0))
		qsm.set_shader_parameter("west_moss_x", -999.0)
		qsm.set_shader_parameter("balustrade_p0", Vector2(999.0, 999.0))
		qsm.set_shader_parameter("balustrade_p1", Vector2(999.0, 999.0))
		qsm.set_shader_parameter("balustrade_p2", Vector2(999.0, 999.0))
		qsm.set_shader_parameter("balustrade_p3", Vector2(999.0, 999.0))
		_quay_cobble_mat = qsm
	else:
		_quay_cobble_mat = _masonry_mat

	var wsh := load(SHADER_HARBOR_WATER) as Shader
	if wsh != null:
		var wsm := ShaderMaterial.new()
		wsm.shader = wsh
		_water_mat = wsm
	else:
		var wfb := StandardMaterial3D.new()
		wfb.albedo_color = Color("#248394")
		wfb.roughness = 0.22
		_water_mat = wfb

	var wfsh := load(SHADER_WATERFALL) as Shader
	if wfsh != null:
		var wfsm := ShaderMaterial.new()
		wfsm.shader = wfsh
		_waterfall_mat = wfsm
	else:
		var wffb := StandardMaterial3D.new()
		wffb.vertex_color_use_as_albedo = true
		wffb.vertex_color_is_srgb = false
		wffb.roughness = 0.34
		wffb.emission_enabled = true
		wffb.emission = Color("#5EC6D4")
		wffb.emission_energy_multiplier = 0.08
		_waterfall_mat = wffb

	_foam_mat = StandardMaterial3D.new()
	_foam_mat.vertex_color_use_as_albedo = true
	_foam_mat.vertex_color_is_srgb = false
	_foam_mat.roughness = 0.72
	_foam_mat.emission_enabled = true
	_foam_mat.emission = Color("#D8F4F8")
	_foam_mat.emission_energy_multiplier = 0.14

	_horizon_mat = StandardMaterial3D.new()
	_horizon_mat.vertex_color_use_as_albedo = true
	_horizon_mat.vertex_color_is_srgb = false
	_horizon_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_horizon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_emissive_win_mat = StandardMaterial3D.new()
	_emissive_win_mat.vertex_color_use_as_albedo = true
	_emissive_win_mat.vertex_color_is_srgb = false
	_emissive_win_mat.emission_enabled = true
	_emissive_win_mat.emission = Color("#E89E42")
	_emissive_win_mat.emission_energy_multiplier = 0.85

	_flame_outer_mat = StandardMaterial3D.new()
	_flame_outer_mat.vertex_color_use_as_albedo = true
	_flame_outer_mat.vertex_color_is_srgb = false
	_flame_outer_mat.emission_enabled = true
	_flame_outer_mat.emission = Color("#FFA030")
	_flame_outer_mat.emission_energy_multiplier = 3.0

	_flame_core_mat = StandardMaterial3D.new()
	_flame_core_mat.vertex_color_use_as_albedo = true
	_flame_core_mat.vertex_color_is_srgb = false
	_flame_core_mat.emission_enabled = true
	_flame_core_mat.emission = Color("#FFF4B8")
	_flame_core_mat.emission_energy_multiplier = 4.5


# ---------------------------------------------------------------------------
# 1. Sculpted Asymmetric Stepped Warm-Ochre Sandstone Cliff Mountain
#    (Deep 1.5m..3.5m crag buttresses, mossy ledges & ivy — ZERO flat butter walls!)
# ---------------------------------------------------------------------------
func _build_terraced_sandstone_cliff_mountain() -> void:
	var col_lit := Color("#D89C56")
	var col_mid := Color("#BC7E3E")
	var col_deep := Color("#985F2D")
	var col_dark := Color("#744724")
	var col_wet := Color("#5A3E2D")
	var col_grass := Color("#528036")
	var col_ivy := Color("#39682B")

	# A. Solid NW Windmill Mountain & Upper Terrace Core (supports Windmill Z=-34..-21, Chapel & +46m North Tower! ZERO cantilever!)
	_add_box(_st_cliff, Vector3(26.5, 25.4, 28.5), Vector3(4.5, 11.9, -26.5), 0.0, col_mid)
	_add_box(_st_cliff, Vector3(22.0, 23.6, 20.5), Vector3(1.8, 11.0, -29.5), 0.0, col_lit)
	# Stepped rock ledges stepping down West & North from Windmill summit (-3.7..-10.5, Z=-35..-18)
	_add_box(_st_cliff, Vector3(11.0, 20.4, 17.5), Vector3(-6.2, 9.4, -26.5), 8.0, col_lit)
	_add_box(_st_cliff, Vector3(12.0, 14.5, 19.0), Vector3(-9.5, 6.4, -25.0), 14.0, col_mid)
	_add_box(_st_cliff, Vector3(13.0, 8.2, 22.0), Vector3(-11.8, 3.3, -24.5), 10.0, col_deep)
	_add_box(_st_foliage, Vector3(11.0, 0.55, 17.5), Vector3(-6.2, 19.7, -26.5), 8.0, col_grass)
	_add_box(_st_foliage, Vector3(12.0, 0.55, 19.0), Vector3(-9.5, 13.8, -25.0), 14.0, col_grass)

	# B. Recessed South-Central Cliff Core (kept back at Z<=5.8 so sculpted crag pillars pop out 1.6..3.4m!)
	_add_box(_st_cliff, Vector3(25.2, 23.8, 20.0), Vector3(1.2, 11.3, -5.2), 0.0, col_mid)
	_add_box(_st_cliff, Vector3(25.0, 2.8, 6.2), Vector3(1.1, 22.4, 2.6), 0.0, col_lit)   # Upper Plaza rim recessed to Z=5.7
	_add_box(_st_cliff, Vector3(24.8, 6.2, 6.4), Vector3(1.0, 17.8, 2.2), 0.0, col_mid)   # Mid-upper rock wall Z=5.4
	_add_box(_st_cliff, Vector3(25.2, 12.2, 7.6), Vector3(1.1, 5.6, 2.8), 0.0, col_deep)  # Lower bank recessed to Z=6.6
	_add_box(_st_cliff, Vector3(25.6, 4.4, 8.8), Vector3(1.2, 1.8, 3.6), 0.0, col_mid)   # Harbor waterline ledge Z=8.0

	# C1. Sculpted Upper Cliff Crag Ridges (Y=18..23.8m, 1.5..2.8m depth relief, mossy caps + hanging ivy!)
	var upper_crags: Array[Array] = [
		[-11.6, 20.6, -21.0, 3.6, 5.0, 3.8, 12.0],
		[-10.4, 21.0, -14.5, 3.8, 4.8, 3.6, -8.0],
		[-9.4,  21.4, -7.2,  3.6, 4.6, 3.4, 9.0],
		[-8.8,  20.6, -1.0,  3.8, 4.8, 3.4, -7.0],
		[-9.0,  21.4, 5.2,   4.2, 3.8, 3.0, 7.0],
		[-5.4,  20.8, 5.6,   3.8, 4.4, 3.2, -6.0],
		[-1.6,  21.6, 5.4,   4.0, 3.6, 3.0, 5.0],
		[2.2,   21.0, 5.7,   3.8, 4.2, 3.2, -5.0],
		[6.0,   20.6, 5.5,   4.2, 4.4, 3.0, 6.0],
		[9.6,   21.2, 5.4,   3.8, 3.8, 3.2, -4.0],
		[12.6,  20.0, 5.6,   3.4, 5.2, 3.2, 8.0],
		[-11.4, 15.8, -1.5,  3.6, 5.4, 3.6, 14.0],
	]
	if harbor_mode_enabled:
		upper_crags.append([-7.2, 20.2, 2.8, 3.6, 5.2, 3.6, 11.0])
		upper_crags.append([-5.0, 20.6, 4.2, 3.8, 4.8, 3.4, -9.0])
	for uci in range(upper_crags.size()):
		var uc: Array = upper_crags[uci]
		var ux := float(uc[0])
		var uy := float(uc[1])
		var uz := float(uc[2])
		var uw := float(uc[3])
		var uh := float(uc[4])
		var ud := float(uc[5])
		var uyaw := float(uc[6])
		var ucol := col_lit if uci % 3 == 0 else (col_mid if uci % 3 == 1 else col_deep)
		_add_box(_st_cliff, Vector3(uw, uh, ud), Vector3(ux, uy, uz), uyaw, ucol)
		_add_box(_st_cliff, Vector3(uw * 0.68, uh * 0.62, ud + 0.9), Vector3(ux + (0.35 if uci % 2 == 0 else -0.35), uy - 0.6, uz + 0.35), uyaw * 0.6, col_lit if uci % 2 == 1 else col_deep)
		_add_box(_st_foliage, Vector3(uw * 0.86, 0.44, ud * 0.72), Vector3(ux, uy + uh * 0.5 + 0.16, uz + 0.15), uyaw, col_grass)
		if uci % 2 == 0:
			_add_box(_st_foliage, Vector3(0.75, 2.2, 0.45), Vector3(ux + 0.6, uy + uh * 0.25, uz + ud * 0.52), uyaw, col_ivy)

	# C2. Bold Lower/Mid Sculpted Cliff Buttress Pillars (Y=0..12.2m, 1.8..3.4m stepped depth relief!)
	# Completely breaks up the flat South & West lower walls in BOTH 3b_cliff and 3b_bridge!
	var buttresses: Array[Array] = [
		[-10.6, 11.4, 6.2,  3.6, 2.8, 12.0],
		[-8.2,  10.2, 7.6,  3.8, 3.2, -6.0],
		[-5.4,  11.8, 7.2,  3.4, 3.0, 5.0],
		[-2.6,  9.8,  7.9,  3.8, 3.4, -4.0],
		[0.4,   11.6, 7.4,  3.6, 3.0, 6.0],
		[3.2,   10.0, 8.0,  3.8, 3.4, -5.0],
		[6.0,   11.4, 7.5,  3.4, 3.0, 4.0],
		[8.8,   9.6,  7.8,  3.6, 3.2, -6.0],
		[11.4,  11.2, 7.3,  3.4, 3.0, 5.0],
		[13.2,  8.6,  7.4,  2.8, 2.8, -4.0],
		[-7.0,  5.4,  9.2,  4.4, 3.2, 3.0],
		[-1.8,  5.8,  9.4,  4.6, 3.4, -3.0],
		[3.8,   5.2,  9.3,  4.8, 3.2, 4.0],
		[9.2,   5.6,  9.1,  4.2, 3.2, -4.0],
		[12.4,  4.4,  8.8,  3.2, 2.8, 6.0],
	]
	for bi in range(buttresses.size()):
		var bt: Array = buttresses[bi]
		var bx := float(bt[0])
		var bh := float(bt[1])
		var bz := float(bt[2])
		var bw := float(bt[3])
		var bd := float(bt[4])
		var byaw := float(bt[5])
		var bcol := col_lit if bi % 2 == 0 else col_mid
		_add_box(_st_cliff, Vector3(bw, bh, bd), Vector3(bx, bh * 0.5, bz), byaw, bcol)
		# Asymmetric jutting shoulder & overhanging sandstone cap + lush moss rim
		_add_box(_st_cliff, Vector3(bw * 0.62, bh * 0.55, bd * 0.82), Vector3(bx + (0.65 if bi % 2 == 0 else -0.65), bh * 0.28, bz + 0.95), byaw + 8.0, col_deep)
		_add_box(_st_cliff, Vector3(bw * 0.96, 0.58, bd + 0.55), Vector3(bx, bh + 0.14, bz + 0.20), byaw, col_lit)
		_add_box(_st_foliage, Vector3(bw * 0.72, 0.42, 1.35), Vector3(bx, bh + 0.44, bz + 0.25), byaw, col_grass)
		if bi % 3 == 0:
			_add_box(_st_foliage, Vector3(0.85, 2.6, 0.40), Vector3(bx - 0.5, bh - 1.2, bz + bd * 0.52), byaw, col_ivy)

	# Waterfall Dark Wet Rock Chute Backdrop & Stepped Jagged Crag Shelves (X=12.8..18.2, strictly <=17.4 East for >4m dry gap!)
	# Sculpted multi-angle sandstone crag shoulders flanking the waterfall (replaces boxy orthogonal blocks)
	_add_box(_st_cliff, Vector3(5.2, 24.0, 6.4), Vector3(WATERFALL_X, 11.4, 1.8), 0.0, col_wet)
	_add_box(_st_cliff, Vector3(2.8, 16.5, 3.6), Vector3(WATERFALL_X - 2.3, 8.2, 6.0), 22.0, col_dark)
	_add_box(_st_cliff, Vector3(2.4, 11.0, 3.2), Vector3(WATERFALL_X - 3.2, 5.4, 7.1), -26.0, col_mid)
	_add_box(_st_cliff, Vector3(2.6, 15.0, 3.6), Vector3(WATERFALL_X + 2.4, 7.5, 6.2), -24.0, col_dark)
	_add_box(_st_cliff, Vector3(2.2, 9.8, 3.0), Vector3(WATERFALL_X + 3.1, 4.9, 7.2), 28.0, col_lit)
	# Pure visual craggy sandstone ledges tucked under +12m mid-cliff wall (clear of MainWalk Z=11.4 & Stair_6m_12m)
	_add_box(_st_cliff, Vector3(3.4, 10.6, 3.6), Vector3(6.8, 4.8, 3.2), 14.0, col_deep)
	_add_box(_st_cliff, Vector3(2.8, 6.4, 3.2), Vector3(10.2, 2.7, 4.4), -16.0, col_mid)
	_add_box(_st_cliff, Vector3(3.6, 8.8, 3.8), Vector3(2.2, 3.9, 2.6), -12.0, col_lit)
	_add_box(_st_foliage, Vector3(2.6, 0.44, 2.8), Vector3(6.8, 10.2, 3.2), 14.0, col_grass)
	_add_box(_st_foliage, Vector3(1.8, 0.45, 2.0), Vector3(WATERFALL_X - 2.3, 16.1, 6.2), 12.0, col_grass)
	_add_box(_st_foliage, Vector3(1.8, 0.45, 2.0), Vector3(WATERFALL_X + 2.4, 14.6, 6.4), -10.0, col_grass)

	# D. West Sculpted Cliff Bank (craggy terraces East of Gatehouse (-12.6, -9.6) + North of Gatehouse!)
	_add_box(_st_cliff, Vector3(5.4, 24.0, 13.0), Vector3(-7.4, 11.4, 0.4), 4.0, col_lit)
	_add_box(_st_cliff, Vector3(4.6, 12.2, 14.5), Vector3(-9.2, 5.5, 1.0), 8.0, col_mid)
	_add_box(_st_cliff, Vector3(4.4, 5.4, 15.5), Vector3(-10.4, 2.0, 1.8), 6.0, col_deep)
	for wi in range(7):
		var wz := -22.5 + float(wi) * 4.6
		var wx := -11.4 + (0.9 if wi % 2 == 0 else -0.5)
		var wh := 11.2 + float(wi % 3) * 2.8
		_add_box(_st_cliff, Vector3(3.4, wh, 3.8), Vector3(wx, wh * 0.5, wz), float(wi % 3 - 1) * 10.0, col_lit if wi % 2 == 0 else col_deep)
		_add_box(_st_foliage, Vector3(2.8, 0.46, 3.2), Vector3(wx, wh + 0.16, wz), float(wi % 3 - 1) * 10.0, col_grass)

	# E. East Cliff & Sculpted Stepped Crag Ridges + 0m Rock Talus Shoreline (grounded into harbor water, open lens!)
	_add_box(_st_cliff, Vector3(14.0, 24.4, 24.0), Vector3(28.2, 11.5, -4.5), 0.0, col_mid)
	_add_box(_st_cliff, Vector3(11.0, 29.0, 18.0), Vector3(35.0, 13.8, 12.0), -4.0, col_lit)
	_add_box(_st_cliff, Vector3(7.0, 25.0, 16.0), Vector3(31.2, 11.8, 13.5), -3.0, col_mid)
	_add_box(_st_cliff, Vector3(7.2, 12.0, 18.0), Vector3(29.0, 5.2, 15.5), 0.0, col_lit)
	# Stepped craggy sandstone buttresses & mossy shelves along East Cliff (stops at Z=24.0 so right edge stays clean!)
	for ei in range(6):
		var ez := 8.2 + float(ei) * 3.1
		var eh := 24.6 - float(ei % 3) * 3.4
		var ex := 26.8 + float(ei) * 0.35 + (0.6 if ei % 2 == 0 else -0.2)
		_add_box(_st_cliff, Vector3(3.6, eh, 3.6), Vector3(ex, eh * 0.5, ez), float(ei % 3 - 1) * 8.0, col_lit if ei % 2 == 0 else col_deep)
		_add_box(_st_cliff, Vector3(2.4, eh * 0.52, 2.8), Vector3(ex - 1.2, eh * 0.26, ez + 0.3), float(ei % 2) * 8.0, col_mid)
		_add_box(_st_foliage, Vector3(3.2, 0.52, 3.4), Vector3(ex - 0.3, eh + 0.16, ez), 0.0, col_grass)
		_add_box(_st_foliage, Vector3(0.45, 2.8, 1.1), Vector3(ex - 1.80, eh - 2.6, ez + 0.5), 0.0, col_ivy)
	# East 0m Rocky Shoreline Talus Boulders & Moss Caps (eliminates flat floating edge over water in 3b_bridge!)
	for eri in range(8):
		var erz := 6.5 + float(eri) * 3.2
		var erx := 25.4 + float(eri % 3) * 1.4
		var erh := 3.6 + float(eri % 3) * 1.8
		_add_box(_st_cliff, Vector3(4.6, erh + 2.0, 4.0), Vector3(erx, erh * 0.5 - 1.0, erz), float(eri * 13 % 25 - 12), col_deep if eri % 2 == 0 else col_dark)
		_add_box(_st_foliage, Vector3(3.8, 0.42, 3.2), Vector3(erx, erh + 0.12, erz), float(eri * 13 % 25 - 12), col_grass)

	# Pine clusters ONLY on grounded grassy cliff crowns (NEVER floating beside boardwalk!)
	var crown_pines: Array[Array] = [
		[-8.2, 19.8, -24.5, 0.96], [-11.5, 14.0, -22.5, 1.05], [-6.8, 23.4, -18.2, 0.92],
		[21.0, 23.8, -3.5, 0.98], [28.0, 24.8, 10.5, 1.06], [28.8, 21.8, 16.5, 1.02],
		[29.2, 24.0, 22.0, 1.04],
	]
	for pi in range(crown_pines.size()):
		var pd: Array = crown_pines[pi]
		var inst := _place_glb(GLB_PINE_TREE, "CrownPine_%d" % pi, Vector3(float(pd[0]), float(pd[1]) - 0.45, float(pd[2])), float(pi) * 37.0, float(pd[3]), _cliff_root, false)
		if inst != null:
			_tint_subtree(inst, Color(0.74, 0.90, 0.72, 1.0))


# ---------------------------------------------------------------------------
# 2. 7-Arch Entrance Bridge Aligned to C2_04 Centerline, Pennant Ropes & Caravan
# ---------------------------------------------------------------------------
func _build_entrance_bridge() -> void:
	var col_stone := Color("#BEB19D")
	var col_stone_dark := Color("#938572")
	var col_coping := Color("#D5C9B5")
	var col_road := Color("#AA9C87")

	var b_start := BRIDGE_START
	var b_end := BRIDGE_END
	var span := b_end - b_start
	var h_span := Vector2(span.x, span.z)
	var b_len := h_span.length()
	var b_yaw := rad_to_deg(atan2(-span.z, span.x))
	var b_basis := Basis(Vector3.UP, deg_to_rad(b_yaw))
	var deck_w := 6.0
	var num_arches := 7
	var arch_span := b_len / float(num_arches)

	var deck_segs := 14
	for di in range(deck_segs):
		var t0 := float(di) / float(deck_segs)
		var t1 := float(di + 1) / float(deck_segs)
		var tm := (t0 + t1) * 0.5
		var pos_m := b_start.lerp(b_end, tm)
		var seg_l := b_len / float(deck_segs) + 0.14
		var slope_deg := rad_to_deg(atan2(span.y, b_len))
		var seg_basis := b_basis * Basis(Vector3.FORWARD, deg_to_rad(-slope_deg))

		_add_box_basis(_st_masonry, Vector3(seg_l, 0.72, deck_w), pos_m - Vector3(0.0, 0.36, 0.0), seg_basis, col_road)
		for side_v in [-1.0, 1.0]:
			var side: float = float(side_v)
			var pz: float = side * (deck_w * 0.5 - 0.24)
			_add_box_basis(_st_masonry, Vector3(seg_l, 0.88, 0.44), pos_m + seg_basis * Vector3(0.0, 0.44, pz), seg_basis, col_stone)
			_add_box_basis(_st_masonry, Vector3(seg_l + 0.04, 0.16, 0.56), pos_m + seg_basis * Vector3(0.0, 0.94, pz), seg_basis, col_coping)

	for pi in range(num_arches + 1):
		var t := float(pi) / float(num_arches)
		var pp := b_start.lerp(b_end, t)
		var pier_h := pp.y + 3.2
		_add_box_local(_st_masonry, Vector3(1.12, pier_h, deck_w + 0.22), Vector3(pp.x, (pp.y - 3.2) * 0.5, pp.z), b_yaw, col_stone_dark)
		_add_box_local(_st_masonry, Vector3(1.65, 3.8, deck_w + 0.80), Vector3(pp.x, 0.2, pp.z), b_yaw, col_stone_dark)

		if pi >= 1 and pi <= num_arches - 1:
			for side_v in [-1.0, 1.0]:
				var side: float = float(side_v)
				var post_pos := pp + b_basis * Vector3(0.0, 0.0, side * (deck_w * 0.5 - 0.18))
				_add_box_local(_st_masonry, Vector3(0.74, 1.48, 0.74), post_pos + Vector3(0.0, 0.74, 0.0), b_yaw, col_coping)
				_add_iron_lantern(post_pos + Vector3(0.0, 1.48, 0.0), 1.45, pi == 2 or pi == 4 or pi == 6)

	# 7 Semicircular Arches (tall, airy, visible from both 3b_cliff & 3b_bridge!)
	for ai in range(num_arches):
		var p0 := b_start.lerp(b_end, float(ai) / float(num_arches))
		var p1 := b_start.lerp(b_end, float(ai + 1) / float(num_arches))
		var ac := (p0 + p1) * 0.5
		var ar := (arch_span - 1.12) * 0.5
		var spring_y := ac.y - ar - 0.85
		var segs := 12
		for si in range(segs):
			var am := (float(si) + 0.5) / float(segs) * PI
			var off_x := -cos(am) * (ar - 0.02)
			var vy := spring_y + sin(am) * ar
			var spandrel_h := maxf(0.35, (ac.y - 0.65) - vy)
			var seg_w := (arch_span - 1.0) / float(segs) + 0.12
			_add_box_local(_st_masonry, Vector3(seg_w, spandrel_h, deck_w - 0.10), Vector3(ac.x, vy + spandrel_h * 0.5, ac.z) + b_basis * Vector3(off_x, 0.0, 0.0), b_yaw, col_stone)
			_add_box_local(_st_masonry, Vector3(seg_w * 0.92, 0.28, deck_w + 0.14), Vector3(ac.x, vy, ac.z) + b_basis * Vector3(off_x, 0.0, 0.0), b_yaw, col_coping)

	# West Bridgehead Approach Ramp + Natural Terraced Sandstone Canyon Boulders & Shoreline Pines!
	_add_box_local(_st_masonry, Vector3(14.0, 13.0, deck_w + 1.8), b_start + b_basis * Vector3(-6.8, -6.5, 0.0), b_yaw, col_stone_dark)
	_add_box_local(_st_masonry, Vector3(14.0, 0.4, deck_w + 1.4), b_start + b_basis * Vector3(-6.8, -0.2, 0.0), b_yaw, col_road)
	_add_box(_st_cliff, Vector3(24.0, 11.0, 22.0), Vector3(-58.0, 4.7, 21.0), -14.0, Color("#C28444"))
	_add_box(_st_foliage, Vector3(22.0, 0.65, 20.0), Vector3(-58.0, 10.3, 21.0), -14.0, Color("#528036"))
	var west_rocks: Array[Array] = [
		[-49.5, 8.2, 17.5, 5.5, 9.6, 5.2, 12.0],
		[-54.0, 6.2, 14.5, 6.4, 7.6, 5.8, -10.0],
		[-46.8, 5.0, 19.2, 4.8, 6.4, 4.8, 16.0],
		[-51.5, 4.2, 21.5, 6.2, 5.6, 5.6, -8.0],
		[-57.5, 3.8, 12.0, 6.8, 5.2, 5.4, 8.0],
	]
	for wri in range(west_rocks.size()):
		var wr: Array = west_rocks[wri]
		var wr_h := float(wr[4])
		_add_box(_st_cliff, Vector3(float(wr[3]), wr_h, float(wr[5])), Vector3(float(wr[0]), wr_h * 0.5 - 1.0, float(wr[2])), float(wr[6]), Color("#D29450") if wri % 2 == 0 else Color("#A86E38"))
		_add_box(_st_foliage, Vector3(float(wr[3]) * 0.86, 0.44, float(wr[5]) * 0.86), Vector3(float(wr[0]), wr_h - 0.82, float(wr[2])), float(wr[6]), Color("#528036"))
	_place_glb(GLB_PINE_TREE, "WestBridgePine_0", Vector3(-50.0, 8.4, 17.5), 22.0, 1.15, _cliff_root, false)
	_place_glb(GLB_PINE_TREE, "WestBridgePine_1", Vector3(-54.2, 6.4, 14.5), 68.0, 1.05, _cliff_root, false)

	# 5 Overhead Festive Pennant Strings ACROSS the bridge + Parapet Banners + 4 Covered Caravan Wagons!
	var banner_cols: Array[Color] = [Color("#C9362B"), Color("#E6B330"), Color("#2E6CA8"), Color("#ECE2CC"), Color("#D96E2B")]
	for ri in range(5):
		var rt := 0.22 + float(ri) * 0.15
		var rp := b_start.lerp(b_end, rt)
		var p_left := rp + b_basis * Vector3(0.0, 3.85, -(deck_w * 0.5 - 0.18))
		var p_right := rp + b_basis * Vector3(0.0, 3.85, (deck_w * 0.5 - 0.18))
		_add_box_local(_st_wood, Vector3(0.10, 1.35, 0.10), p_left - Vector3(0.0, 0.68, 0.0), b_yaw, Color("#2A282E"))
		_add_box_local(_st_wood, Vector3(0.10, 1.35, 0.10), p_right - Vector3(0.0, 0.68, 0.0), b_yaw, Color("#2A282E"))
		_add_box_local(_st_wood, Vector3(0.05, 0.05, deck_w), rp + Vector3(0.0, 3.72, 0.0), b_yaw, Color("#4E3320"))
		for fi in range(7):
			var ft := lerpf(0.12, 0.88, float(fi) / 6.0)
			var fp := p_left.lerp(p_right, ft)
			var fsag := sin(ft * PI) * 0.42
			_add_box_local(_st_wood, Vector3(0.06, 0.58, 0.46), fp - Vector3(0.0, 0.34 + fsag, 0.0), b_yaw + 8.0, banner_cols[(ri + fi) % banner_cols.size()])

	for bi in range(8):
		var t := 0.16 + float(bi) * 0.105
		var bp := b_start.lerp(b_end, t)
		for side_v in [-1.0, 1.0]:
			var side: float = float(side_v)
			var flag_pos := bp + b_basis * Vector3(0.0, 0.36, side * (deck_w * 0.5 + 0.10))
			_add_box_local(_st_wood, Vector3(0.56, 0.98, 0.08), flag_pos, b_yaw, banner_cols[(bi + (1 if side > 0 else 0)) % banner_cols.size()])

	_build_bridge_caravan_wagon(b_start.lerp(b_end, 0.24) + b_basis * Vector3(0.0, 0.0, -1.25), b_yaw + 4.0)
	_build_bridge_caravan_wagon(b_start.lerp(b_end, 0.36) + b_basis * Vector3(0.0, 0.0, 1.25), b_yaw - 5.0)
	_build_bridge_caravan_wagon(b_start.lerp(b_end, 0.56) + b_basis * Vector3(0.0, 0.0, -1.10), b_yaw + 3.0)
	_build_bridge_caravan_wagon(b_start.lerp(b_end, 0.76) + b_basis * Vector3(0.0, 0.0, 1.05), b_yaw - 4.0)
	for ci in range(7):
		var ct := 0.15 + float(ci) * 0.12
		var c_side := 1.95 if ci % 2 == 0 else -1.95
		var cpos := b_start.lerp(b_end, ct) + b_basis * Vector3(0.0, 0.0, c_side)
		_add_crate_barrel_cluster(cpos, b_yaw + float(ci) * 18.0)
		prop_collider_specs.append({"id": "BridgeCargo_%d" % ci, "tier": "+12m", "shape": "box", "pos": cpos + Vector3(0.0, 0.38, 0.0), "size": Vector3(1.25, 0.76, 0.90), "yaw": b_yaw + float(ci) * 18.0})


# ---------------------------------------------------------------------------
# 3. +12m Stone Arch Gatehouse (Centered & Pulled Out) & Multi-Tier Mid-Cliff Houses
# ---------------------------------------------------------------------------
func _build_gatehouse_and_midcliff_houses() -> void:
	var b_span := BRIDGE_END - BRIDGE_START
	var gate_yaw := rad_to_deg(atan2(-b_span.z, b_span.x))
	var gate_pos := BRIDGE_END

	var colab_gate := STAGE3_ROUTE_B_DIR.path_join("b_cliff_gatehouse_c_delit_vox.glb")
	if ResourceLoader.exists(colab_gate):
		var g_inst := PlazaBuilderScript.load_glb_node(colab_gate)
		if g_inst != null:
			var gb := Basis(Vector3.UP, deg_to_rad(gate_yaw))
			# Full-width stone bastion courtyard plinth backing Gatehouse completely outside cliff wall!
			_add_box_local(_st_masonry, Vector3(8.6, 12.6, 9.8), gate_pos + gb * Vector3(2.4, -6.3, 0.0), gate_yaw, Color("#968875"))
			_add_box_local(_st_masonry, Vector3(8.4, 0.32, 9.6), gate_pos + gb * Vector3(2.4, 0.05, 0.0), gate_yaw, Color("#BEB19D"))
			g_inst.name = "Stage3RouteBGatehouse"
			g_inst.position = gate_pos + gb * Vector3(-0.6, 0.0, 0.0)
			g_inst.rotation_degrees.y = gate_yaw - 90.0 + float(STAGE3_YAW_OFFSETS.get("cliff_gatehouse_c", 0.0))
			_bridge_root.add_child(g_inst)
			PlazaBuilderScript.prepare_route_b_instance(g_inst)
			PlazaBuilderScript.normalize_instance_to_height_and_ground(g_inst, 9.2)
			asset_load_status["gatehouse"] = {"path": colab_gate, "used_fallback": false}
		else:
			_build_custom_stone_arch_gatehouse(gate_pos, gate_yaw)
	else:
		_build_custom_stone_arch_gatehouse(gate_pos, gate_yaw)

	var rb_stilt := STAGE3_ROUTE_B_DIR.path_join("b_cliff_stilt_a_delit_vox.glb")
	var rb_carved := STAGE3_ROUTE_B_DIR.path_join("b_cliff_carved_b_delit_vox.glb")
	var has_stilt := ResourceLoader.exists(rb_stilt)
	var has_carved := ResourceLoader.exists(rb_carved)

	# 18 Layered Mid/Upper/East-Wing Hanging & Carved Route B Houses (ALL <= +23.8m, ZERO fake window boxes!)
	var mid_specs: Array[Dictionary] = [
		# West Cliff Lower-Mid Tier (clear of Gatehouse at (-12.6, -9.6))
		{"id": "west_north",   "path": rb_stilt if has_stilt else STAGE25_ROUTE_B_DIR.path_join("b_house_02_delit_vox.glb"),  "key": "cliff_stilt_a" if has_stilt else "",  "pos": Vector3(-17.8, 13.0, -19.5), "yaw": -68.0, "h": 5.6, "kind": "stilt"},
		{"id": "west_mid_1",   "path": rb_carved if has_carved else STAGE25_ROUTE_B_DIR.path_join("b_house_01_delit_vox.glb"),"key": "cliff_carved_b" if has_carved else "","pos": Vector3(-15.8, 12.8, -2.8),  "yaw": -82.0, "h": 5.6, "kind": "stilt"},
		{"id": "west_mid_2",   "path": rb_stilt if has_stilt else STAGE25_ROUTE_B_DIR.path_join("b_house_03_delit_vox.glb"),  "key": "cliff_stilt_a" if has_stilt else "",  "pos": Vector3(-15.4, 12.8, 2.2),   "yaw": -75.0, "h": 5.6, "kind": "stilt"},
		{"id": "west_corner",  "path": STAGE25_ROUTE_B_DIR.path_join("b_house_04_delit_vox.glb"),                             "key": "",                                    "pos": Vector3(-19.2, 12.8, 5.2),   "yaw": -45.0, "h": 5.4, "kind": "stilt"},
		# South Mid-Cliff Tier (+12.7m boardwalk, Waterfall X=16.0 & Elevator X=23.0 wide open!)
		{"id": "south_low_1",  "path": rb_carved if has_carved else STAGE25_ROUTE_B_DIR.path_join("b_house_03_delit_vox.glb"),"key": "cliff_carved_b" if has_carved else "","pos": Vector3(-2.4,  12.7, 4.2),   "yaw": 0.0,   "h": 5.5, "kind": "carved"},
		{"id": "south_low_2",  "path": rb_stilt if has_stilt else STAGE25_ROUTE_B_DIR.path_join("b_house_04_delit_vox.glb"),  "key": "cliff_stilt_a" if has_stilt else "",  "pos": Vector3(0.2,   12.7, 6.2),   "yaw": -3.0,  "h": 5.6, "kind": "stilt"},
		{"id": "south_low_3",  "path": STAGE25_ROUTE_B_DIR.path_join("b_house_05_delit_vox.glb"),                             "key": "",                                    "pos": Vector3(4.2,   12.7, 6.2),   "yaw": 4.0,   "h": 5.4, "kind": "carved"},
		{"id": "south_low_4",  "path": rb_carved if has_carved else STAGE25_ROUTE_B_DIR.path_join("b_house_02_delit_vox.glb"),"key": "cliff_carved_b" if has_carved else "","pos": Vector3(8.0,   12.7, 6.2),   "yaw": 6.0,   "h": 5.3, "kind": "stilt"},
		# Upper-Cliff Tier above Gatehouse & South Rim (clear of North & South stairwells!)
		{"id": "up_west_1",    "path": rb_carved if has_carved else STAGE25_ROUTE_B_DIR.path_join("b_house_06_delit_vox.glb"),"key": "cliff_carved_b" if has_carved else "","pos": Vector3(-14.4, 16.8, -25.4), "yaw": -68.0, "h": 4.6, "kind": "carved"},
		{"id": "up_west_2",    "path": rb_stilt if has_stilt else STAGE25_ROUTE_B_DIR.path_join("b_house_05_delit_vox.glb"),  "key": "cliff_stilt_a" if has_stilt else "",  "pos": Vector3(-15.0, 18.0, -21.0), "yaw": -72.0, "h": 4.6, "kind": "stilt"},
		{"id": "up_gate_l",    "path": STAGE25_ROUTE_B_DIR.path_join("b_house_06_delit_vox.glb"),                             "key": "",                                    "pos": Vector3(-15.0, 17.8, -15.4), "yaw": -62.0, "h": 4.5, "kind": "carved"},
		{"id": "up_gate_r",    "path": rb_carved if has_carved else STAGE25_ROUTE_B_DIR.path_join("b_house_02_delit_vox.glb"),"key": "cliff_carved_b" if has_carved else "","pos": Vector3(-9.2,  18.4, -5.8),  "yaw": -54.0, "h": 4.5, "kind": "carved"},
		{"id": "up_south_1",   "path": rb_carved if has_carved else STAGE25_ROUTE_B_DIR.path_join("b_house_02_delit_vox.glb"),"key": "cliff_carved_b" if has_carved else "","pos": Vector3(-8.0,  17.8, 0.2),   "yaw": -42.0, "h": 4.6, "kind": "carved"},
		{"id": "up_south_2",   "path": rb_stilt if has_stilt else STAGE25_ROUTE_B_DIR.path_join("b_house_06_delit_vox.glb"),  "key": "cliff_stilt_a" if has_stilt else "",  "pos": Vector3(-2.8,  17.4, 6.4),   "yaw": 2.0,   "h": 4.6, "kind": "stilt"},
		{"id": "up_south_3",   "path": STAGE25_ROUTE_B_DIR.path_join("b_house_06_delit_vox.glb"),                             "key": "",                                    "pos": Vector3(2.8,   17.6, 6.4),   "yaw": -2.0,  "h": 4.6, "kind": "carved"},
		{"id": "up_south_4",   "path": rb_carved if has_carved else STAGE25_ROUTE_B_DIR.path_join("b_house_01_delit_vox.glb"),"key": "cliff_carved_b" if has_carved else "","pos": Vector3(7.4,   17.4, 6.4),   "yaw": 4.0,   "h": 4.5, "kind": "stilt"},
		# East Wing Multi-Tier Cliff Village (fills bridge_entry right wing X=75..100% AND cliff_walk right foreground!)
		{"id": "east_winch",   "path": rb_stilt if has_stilt else STAGE25_ROUTE_B_DIR.path_join("b_house_01_delit_vox.glb"),  "key": "cliff_stilt_a" if has_stilt else "",  "pos": Vector3(19.8,  12.8, 3.8),   "yaw": -24.0, "h": 5.0, "kind": "stilt"},
		{"id": "east_mid_low", "path": STAGE25_ROUTE_B_DIR.path_join("b_house_03_delit_vox.glb"),                             "key": "",                                    "pos": Vector3(23.5,  12.6, 20.5),  "yaw": -90.0, "h": 5.0, "kind": "stilt"},
		{"id": "east_high_1",  "path": rb_stilt if has_stilt else STAGE25_ROUTE_B_DIR.path_join("b_house_02_delit_vox.glb"),  "key": "cliff_stilt_a" if has_stilt else "",  "pos": Vector3(24.2,  16.0, 17.2),  "yaw": -90.0, "h": 5.0, "kind": "stilt"},
		{"id": "east_high_2",  "path": rb_carved if has_carved else STAGE25_ROUTE_B_DIR.path_join("b_house_04_delit_vox.glb"),"key": "cliff_carved_b" if has_carved else "","pos": Vector3(24.6,  16.4, 24.0),  "yaw": -90.0, "h": 5.0, "kind": "carved"},
		{"id": "east_upper_1", "path": STAGE25_ROUTE_B_DIR.path_join("b_house_06_delit_vox.glb"),                             "key": "",                                    "pos": Vector3(25.0,  19.0, 19.5),  "yaw": -88.0, "h": 4.5, "kind": "carved"},
	]
	var house_logs: Array[Dictionary] = []
	for hi in range(mid_specs.size()):
		var sp := mid_specs[hi]
		var hpos: Vector3 = sp["pos"] as Vector3
		var hyaw := float(sp["yaw"])
		var rkey := str(sp["key"])
		var yoff := float(STAGE3_YAW_OFFSETS.get(rkey, 0.0)) if not rkey.is_empty() else 0.0
		var target_h := float(sp["h"])
		var kind := str(sp["kind"])
		var hb := Basis(Vector3.UP, deg_to_rad(hyaw))

		_add_box_local(_st_wood, Vector3(4.8, 0.34, 4.4), hpos - Vector3(0.0, 0.17, 0.0), hyaw, Color("#6D482B"))
		if kind == "stilt":
			for sx_v in [-1.8, 0.0, 1.8]:
				var sx: float = float(sx_v)
				_add_box_local(_st_wood, Vector3(0.28, 3.0, 0.28), hpos + hb * Vector3(sx, -1.6, 1.80), hyaw, Color("#563820"))
				_add_timber_diagonal_strut(hpos + hb * Vector3(sx, -3.3, -0.4), hpos + hb * Vector3(sx, -0.25, 1.90), 0.24, Color("#5A3B22"))
		else:
			_add_box_local(_st_cliff, Vector3(5.4, 5.4, 1.8), hpos + hb * Vector3(0.0, 2.5, -1.6), hyaw, Color("#B07840"))
			_add_box_local(_st_wood, Vector3(5.0, 0.32, 0.48), hpos + hb * Vector3(0.0, 4.4, 1.6), hyaw, Color("#4E321D"))

		var h_inst := PlazaBuilderScript.load_glb_node(str(sp["path"]))
		if h_inst != null:
			h_inst.name = "MidCliffHouse_%s" % str(sp["id"])
			h_inst.position = hpos
			h_inst.rotation_degrees.y = hyaw + yoff
			_houses_root.add_child(h_inst)
			PlazaBuilderScript.prepare_route_b_instance(h_inst)
			PlazaBuilderScript.normalize_instance_to_height_and_ground(h_inst, target_h)
			house_logs.append({"id": str(sp["id"]), "path": str(sp["path"]), "used_fallback": not has_stilt})
	asset_load_status["mid_cliff_houses"] = house_logs


func _build_custom_stone_arch_gatehouse(pos: Vector3, yaw_deg: float) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var col_stone := Color("#B8AB98")
	var col_trim := Color("#D0C4AE")
	var col_dark := Color("#8B7E6C")
	var col_roof := Color("#9E4228")
	var col_slate := Color("#4A5D6E")

	_add_box_local(_st_masonry, Vector3(7.6, 12.6, 8.6), pos + b * Vector3(2.8, -6.3, 0.0), yaw_deg, col_dark)
	_add_box_local(_st_masonry, Vector3(7.4, 0.25, 8.4), pos + b * Vector3(2.8, 0.05, 0.0), yaw_deg, col_stone)

	for side_v in [-1.0, 1.0]:
		var side: float = float(side_v)
		var tp := pos + b * Vector3(0.6, 0.0, side * 2.85)
		_add_box_local(_st_masonry, Vector3(3.4, 5.4, 2.6), tp + Vector3(0.0, 2.7, 0.0), yaw_deg, col_stone)
		_add_box_local(_st_masonry, Vector3(3.6, 0.35, 2.8), tp + Vector3(0.0, 5.4, 0.0), yaw_deg, col_trim)
		_add_box_local(_st_wood, Vector3(3.2, 2.0, 2.4), tp + Vector3(0.0, 6.4, 0.0), yaw_deg, Color("#D6C7AA"))
		for ti in range(4):
			var tw := lerpf(3.9, 0.8, float(ti) / 3.0)
			var td := lerpf(3.1, 0.7, float(ti) / 3.0)
			_add_box_local(_st_wood, Vector3(tw, 0.45, td), tp + Vector3(0.0, 7.45 + float(ti) * 0.40, 0.0), yaw_deg, col_roof if side < 0 else col_slate)
		_add_box_local(_st_windows, Vector3(0.16, 0.95, 0.65), tp + b * Vector3(-1.72, 3.3, 0.0), yaw_deg, Color("#FFD67C"))
		_add_iron_lantern(tp + b * Vector3(-1.85, 2.8, -side * 1.15), 1.65, true)

	_add_box_local(_st_masonry, Vector3(3.6, 2.2, 3.6), pos + b * Vector3(0.6, 5.3, 0.0), yaw_deg, col_stone)
	_add_box_local(_st_masonry, Vector3(3.9, 0.42, 3.9), pos + b * Vector3(0.6, 6.5, 0.0), yaw_deg, col_trim)
	for si in range(9):
		var ang := (float(si) + 0.5) / 9.0 * PI
		var az := cos(ang) * 1.62
		var ay := 3.15 + sin(ang) * 1.45
		_add_box_local(_st_masonry, Vector3(3.7, 0.38, 0.46), pos + b * Vector3(0.6, ay, az), yaw_deg, col_trim if si == 4 else col_dark)
	_add_box_local(_st_wood, Vector3(2.8, 1.4, 3.0), pos + b * Vector3(0.6, 7.3, 0.0), yaw_deg, Color("#D8C9AE"))
	_add_box_local(_st_wood, Vector3(3.3, 0.8, 3.5), pos + b * Vector3(0.6, 8.3, 0.0), yaw_deg, col_roof)
	_add_box_local(_st_wood, Vector3(0.12, 1.35, 1.15), pos + b * Vector3(-1.26, 5.5, 0.0), yaw_deg, Color("#C6382C"))
	_add_box_local(_st_wood, Vector3(0.16, 0.65, 0.55), pos + b * Vector3(-1.28, 5.5, 0.0), yaw_deg, Color("#F0C23C"))
	asset_load_status["gatehouse"] = {"path": "custom_stone_arch_gatehouse", "used_fallback": true}


# ---------------------------------------------------------------------------
# 4. Double-Tier Sunlit Cantilevered Boardwalk, Zigzag Stairs, Clotheslines & Lanterns
# ---------------------------------------------------------------------------
func _build_boardwalk_stairs_and_props() -> void:
	var col_plank := Color("#9A6B42")
	var col_beam := Color("#5E3C22")
	var col_rail := Color("#7D5230")
	var col_stone := Color("#BEB19D")

	var main_walk: Array[Vector3] = [
		Vector3(-12.2, 12.2, -7.8),
		Vector3(-11.4, 12.4, -1.0),
		Vector3(-11.0, 12.5, 5.4),
		Vector3(-8.2,  12.5, 11.4),
		Vector3(0.0,   12.5, 11.6),
		Vector3(9.5,   12.5, 11.4),
		Vector3(15.2,  12.6, 11.8),
		Vector3(22.4,  12.6, 11.2),
		Vector3(21.4,  12.6, 18.0),
		Vector3(21.4,  12.6, 28.5),
	]
	_build_boardwalk_polyline(main_walk, 3.8, true, col_plank, col_beam, col_rail)

	var upper_walk: Array[Vector3] = [
		Vector3(-3.4, 17.4, 7.8),
		Vector3(2.2,  17.4, 8.0),
		Vector3(10.8, 17.4, 7.8),
	]
	_build_boardwalk_polyline(upper_walk, 2.2, false, col_plank, col_beam, col_rail)

	# Upper East Timber Gallery Catwalk linking east_high_1 & east_high_2
	var east_upper_walk: Array[Vector3] = [
		Vector3(22.6, 16.0, 14.5),
		Vector3(22.8, 16.2, 20.5),
		Vector3(23.0, 16.4, 26.2),
	]
	_build_boardwalk_polyline(east_upper_walk, 2.3, true, col_plank, col_beam, col_rail)

	# When external_elevator_control == false (standalone 3B/3C renders), render preview stairs;
	# in full-city playable modes (Stage 3D+), c3_summit_and_links_builder renders unified grounded stairs + exact step colliders.
	if not external_elevator_control:
		_build_stair_flight(Vector3(-11.6, 12.4, -12.6), Vector3(-10.0, 17.8, -16.2), 14, 1.8, col_stone)
		_add_box(_st_masonry, Vector3(2.8, 5.6, 2.8), Vector3(-10.0, 15.0, -16.4), 0.0, Color("#A49682"))
		_build_stair_flight(Vector3(-9.8, 17.8, -15.8), Vector3(-8.4, 24.0, -9.8), 16, 1.9, col_stone)
		_build_stair_flight(Vector3(-9.8, 12.4, -6.8), Vector3(-9.0, 18.2, -1.6), 14, 1.7, col_stone)
		_build_stair_flight(Vector3(-9.0, 18.2, -1.2), Vector3(-8.2, 24.0, 6.2), 16, 1.7, col_stone)

		if harbor_mode_enabled:
			_add_box(_st_cliff, Vector3(3.6, 6.2, 3.6), Vector3(-11.4, 3.0, 8.4), 10.0, Color("#B47A40"))
			_add_box(_st_masonry, Vector3(3.0, 0.35, 3.0), Vector3(-11.4, 6.25, 8.4), 0.0, col_stone)
			_build_stair_flight(Vector3(-10.2, 0.4, 12.6), Vector3(-11.2, 6.2, 8.8), 16, 1.9, Color("#B4A58E"))
		else:
			_build_stair_flight(Vector3(-10.2, 0.4, 12.6), Vector3(-11.2, 6.2, 8.6), 16, 1.9, col_stone)
			_add_box(_st_masonry, Vector3(2.8, 6.2, 2.8), Vector3(-11.4, 3.1, 8.2), 0.0, col_stone)
		_build_stair_flight(Vector3(-11.2, 6.2, 7.8), Vector3(-10.2, 12.5, 9.2), 16, 1.9, col_stone)
		_build_stair_flight(Vector3(-7.4, 12.5, 9.2), Vector3(-7.4, 17.4, 6.8), 12, 1.8, col_stone)
		_build_stair_flight(Vector3(-7.8, 17.4, 6.8), Vector3(-8.0, 24.0, 7.6), 18, 2.0, col_stone)

	# +24.0m Upper Skybridge to Elevator Tower (X=18.2..21.4, Z=9.2)
	_add_box(_st_wood, Vector3(5.6, 0.35, 2.8), Vector3(19.0, 23.85, 9.4), 0.0, col_plank)
	_add_box(_st_wood, Vector3(5.6, 0.95, 0.16), Vector3(19.0, 24.45, 10.7), 0.0, col_rail)
	_add_box(_st_wood, Vector3(5.6, 0.95, 0.16), Vector3(19.0, 24.45, 8.1), 0.0, col_rail)
	_add_timber_diagonal_strut(Vector3(17.2, 20.5, 9.4), Vector3(21.2, 23.6, 9.4), 0.28, col_beam)

	# 10 Festive Sagging Clotheslines across Gatehouse Rim, South/West Galleries & East Foreground!
	var laundry_cols: Array[Color] = [
		Color("#ECE5D8"), Color("#D44A3A"), Color("#3B7AB8"),
		Color("#EAB838"), Color("#56985C"), Color("#C8649A"),
	]
	var lines: Array[Array] = [
		[Vector3(-13.4, 17.4, -22.2), Vector3(-11.4, 17.2, -16.8)],
		[Vector3(-11.4, 18.2, -15.4), Vector3(-9.8,  18.0, -9.8)],
		[Vector3(-9.8,  17.8, -8.2),  Vector3(-8.2,  17.6, -2.5)],
		[Vector3(-9.8,  15.9, 3.8),   Vector3(-6.2,  15.7, 7.2)],
		[Vector3(-3.2,  16.4, 7.2),   Vector3(1.4,   16.2, 7.2)],
		[Vector3(3.4,   16.3, 7.2),   Vector3(7.6,   16.5, 7.2)],
		[Vector3(8.8,   16.2, 7.4),   Vector3(12.2,  15.6, 8.6)],
		[Vector3(-11.4, 15.7, -2.5),  Vector3(-11.2, 15.6, 2.5)],
		[Vector3(23.2,  16.2, 17.8),  Vector3(19.9,  15.7, 22.0)],
		[Vector3(23.6,  16.5, 23.0),  Vector3(20.0,  15.9, 26.8)],
	]
	for li in range(lines.size()):
		var p0: Vector3 = (lines[li] as Array)[0] as Vector3
		var p1: Vector3 = (lines[li] as Array)[1] as Vector3
		var lspan := p1 - p0
		var lyaw := rad_to_deg(atan2(-lspan.z, lspan.x))
		_add_box_local(_st_wood, Vector3(lspan.length(), 0.04, 0.04), (p0 + p1) * 0.5, lyaw, col_beam)
		for ci in range(5):
			var t := lerpf(0.16, 0.84, float(ci) / 4.0)
			var cp := p0.lerp(p1, t)
			var sag := sin(t * PI) * 0.28
			var col_cloth := laundry_cols[(li + ci) % laundry_cols.size()]
			_add_box_local(_st_wood, Vector3(0.46, 0.62, 0.06), cp - Vector3(0.0, 0.34 + sag, 0.0), lyaw + 6.0, col_cloth)

	var walk_props: Array[Vector3] = [
		Vector3(-9.6, 12.5, 11.4), Vector3(-1.5, 12.5, 12.8), Vector3(6.8, 12.5, 12.6),
		Vector3(12.4, 12.5, 12.6), Vector3(21.4, 12.6, 12.6), Vector3(22.2, 12.6, 19.5),
		Vector3(22.2, 12.6, 25.5), Vector3(22.2, 16.2, 18.8), Vector3(22.4, 16.4, 24.4),
	]
	for wi in range(walk_props.size()):
		var wp: Vector3 = walk_props[wi]
		_add_crate_barrel_cluster(wp, float(wi) * 28.0)
		prop_collider_specs.append({"id": "WalkCrateCluster_%d" % wi, "tier": "+12m", "shape": "box", "pos": wp + Vector3(0.0, 0.36, 0.0), "size": Vector3(1.22, 0.72, 0.88), "yaw": float(wi) * 28.0})
		_place_glb(GLB_BARREL_FLOWERS, "WalkFlower_%d" % wi, wp + Vector3(-0.7, 0.0, -0.35), float(wi) * 40.0, 0.95, _props_root, not harbor_mode_enabled)

	var lamp_spots: Array[Vector3] = [
		Vector3(-9.5, 12.5, 5.1), Vector3(-4.0, 12.5, 12.8), Vector3(4.5, 12.5, 12.8),
		Vector3(12.8, 12.6, 12.8), Vector3(20.6, 12.6, 12.4), Vector3(20.0, 12.6, 21.8),
		Vector3(20.2, 12.6, 27.2), Vector3(22.2, 16.2, 22.0),
	]
	for lsi in range(lamp_spots.size()):
		_add_wooden_pole_lantern(lamp_spots[lsi], lsi % 2 == 0)
		prop_collider_specs.append({"id": "MidCliffLamp_%d" % lsi, "tier": "+12m", "shape": "cylinder", "radius": 0.22, "height": 2.5, "pos": lamp_spots[lsi] + Vector3(0.0, 1.25, 0.0), "yaw": 0.0})


func _build_boardwalk_polyline(pts: Array[Vector3], width_m: float, add_struts: bool, col_plank: Color, col_beam: Color, col_rail: Color) -> void:
	for si in range(pts.size() - 1):
		var a := pts[si]
		var b := pts[si + 1]
		var seg := b - a
		var h_len := Vector2(seg.x, seg.z).length()
		var yaw := rad_to_deg(atan2(-seg.z, seg.x))
		var mid := (a + b) * 0.5
		var seg_b := Basis(Vector3.UP, deg_to_rad(yaw))

		_add_box_local(_st_wood, Vector3(h_len + 0.35, 0.24, width_m), mid - Vector3(0.0, 0.12, 0.0), yaw, col_plank)
		_add_box_local(_st_wood, Vector3(h_len + 0.35, 0.28, 0.26), mid + seg_b * Vector3(0.0, -0.34, width_m * 0.38), yaw, col_beam)
		_add_box_local(_st_wood, Vector3(h_len + 0.35, 0.28, 0.26), mid + seg_b * Vector3(0.0, -0.34, -width_m * 0.38), yaw, col_beam)

		var outer_side := width_m * 0.5 - 0.14
		var rail_mid := mid + seg_b * Vector3(0.0, 0.0, outer_side)
		_add_box_local(_st_wood, Vector3(h_len + 0.2, 0.12, 0.14), rail_mid + Vector3(0.0, 0.96, 0.0), yaw, col_rail)
		_add_box_local(_st_wood, Vector3(h_len + 0.2, 0.09, 0.11), rail_mid + Vector3(0.0, 0.52, 0.0), yaw, col_rail)

		var posts := maxi(2, int(round(h_len / 2.2)))
		for pi in range(posts + 1):
			var t := float(pi) / float(posts)
			var pp := a.lerp(b, t)
			var post_p := pp + seg_b * Vector3(0.0, 0.0, outer_side)
			_add_box_local(_st_wood, Vector3(0.18, 1.12, 0.18), post_p + Vector3(0.0, 0.52, 0.0), yaw, col_beam)
			_add_box_local(_st_wood, Vector3(0.24, 0.10, 0.24), post_p + Vector3(0.0, 1.08, 0.0), yaw, col_plank)

			if add_struts and pi < posts:
				var wall_in := pp + seg_b * Vector3(0.0, -2.9, -outer_side * 1.45)
				_add_timber_diagonal_strut(wall_in, pp + seg_b * Vector3(0.0, -0.22, outer_side * 0.85), 0.24, col_beam)


# ---------------------------------------------------------------------------
# 5. Non-Neon Textured Cascade Waterfall & Prominent Timber Elevator Tower
# ---------------------------------------------------------------------------
func _build_waterfall_and_elevator() -> void:
	_add_box(_st_masonry, Vector3(4.6, 1.4, 2.8), Vector3(WATERFALL_X, 21.8, WATERFALL_Z - 0.8), 0.0, Color("#887E70"))
	_add_box(_st_cliff, Vector3(4.0, 0.9, 1.5), Vector3(WATERFALL_X, 13.8, WATERFALL_Z + 0.4), 0.0, Color("#564034"))

	# Curved double-layer translucent flowing water ribbons (pitched smoothly with gravity, no blocky slabs!)
	var wf_cols: Array[Color] = [Color("#2B9BB0"), Color("#42BFCF"), Color("#56D0DE"), Color("#6EE0EB")]
	var upper_b := Basis(Vector3.RIGHT, deg_to_rad(-4.5))
	var lower_b := Basis(Vector3.RIGHT, deg_to_rad(-7.5))
	for col_i in range(9):
		var t_c := float(col_i) / 8.0
		var sgn_c := (t_c - 0.5) * 2.0
		var wx := WATERFALL_X + lerpf(-1.65, 1.65, t_c)
		var arc_z := (1.0 - sgn_c * sgn_c) * 0.52
		var col_w := wf_cols[col_i % wf_cols.size()]
		var ribbon_yaw := deg_to_rad(-sgn_c * 14.0)
		var up_basis := Basis(Vector3.UP, ribbon_yaw) * upper_b
		var low_basis := Basis(Vector3.UP, ribbon_yaw) * lower_b
		# Outer translucent sheet + faster inner foam ribbon for parallax cascade depth
		_add_box_basis(_st_waterfall, Vector3(0.56, 8.9, 0.22), Vector3(wx, 17.6, WATERFALL_Z + 0.42 + arc_z), up_basis, col_w)
		_add_box_basis(_st_waterfall, Vector3(0.42, 8.5, 0.16), Vector3(wx * 0.999 + sgn_c * 0.04, 17.5, WATERFALL_Z + 0.72 + arc_z), up_basis, Color("#E8FAFD"))
		_add_box_basis(_st_waterfall, Vector3(0.68, 14.1, 0.24), Vector3(wx + sgn_c * 0.28, 6.9, WATERFALL_Z + 1.18 + arc_z * 1.35), low_basis, col_w)
		_add_box_basis(_st_waterfall, Vector3(0.44, 13.5, 0.16), Vector3(wx + sgn_c * 0.30, 6.9, WATERFALL_Z + 1.48 + arc_z * 1.35), low_basis, Color("#F2FCFE"))

	# Soft translucent animated crest lip (Y=21.5) & mid-ledge cascade veil (Y=13.5, tucked tightly to wet rock so no opaque white block sits behind +12m NPC)
	for ci in range(7):
		var fx := WATERFALL_X + lerpf(-1.45, 1.45, float(ci) / 6.0)
		_add_box_basis(_st_waterfall, Vector3(0.68, 0.72, 0.36), Vector3(fx, 21.45, WATERFALL_Z + 0.55), Basis(Vector3.UP, deg_to_rad(float(ci) * 14.0 - 40.0)) * upper_b, Color("#BCEEF5"))
		_add_box_basis(_st_waterfall, Vector3(0.66, 0.90, 0.34), Vector3(fx, 13.45, WATERFALL_Z + 0.85), Basis(Vector3.UP, deg_to_rad(float(ci) * 12.0 - 36.0)) * lower_b, Color("#7CDCE7"))

	if not harbor_mode_enabled:
		for sp_i in range(28):
			var ang := float(sp_i) / 28.0 * TAU
			var rad := 2.25 + float(sp_i % 3) * 0.55
			var sx := WATERFALL_X + cos(ang) * rad
			var sz := WATERFALL_Z + 2.55 + sin(ang) * (rad * 0.74)
			_add_box_basis(_st_waterfall, Vector3(0.85, 0.18 + float(sp_i % 3) * 0.08, 0.72), Vector3(sx, 0.10, sz), Basis(Vector3.UP, ang), Color("#DDF7FA") if sp_i % 2 == 0 else Color("#9EE3EC"))
		for ir_i in range(18):
			var iang := float(ir_i) / 18.0 * TAU
			var irad := 3.55 + float(ir_i % 2) * 0.42
			_add_box_basis(_st_waterfall, Vector3(1.10, 0.07, 0.55), Vector3(WATERFALL_X + cos(iang) * irad, 0.04, WATERFALL_Z + 2.55 + sin(iang) * (irad * 0.74)), Basis(Vector3.UP, iang + PI * 0.5), Color("#BCEEF5"))

		var drop_mesh := BoxMesh.new()
		drop_mesh.size = Vector3(0.24, 0.24, 0.24)
		var spray := CPUParticles3D.new()
		spray.name = "WaterfallPlungeSpray"
		spray.position = Vector3(WATERFALL_X, 0.9, WATERFALL_Z + 2.7)
		spray.amount = 42
		spray.lifetime = 0.95
		spray.preprocess = 0.8
		spray.mesh = drop_mesh
		spray.material_override = _foam_mat
		spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		spray.emission_box_extents = Vector3(2.6, 0.40, 1.3)
		spray.direction = Vector3(0.0, 1.0, 0.45)
		spray.spread = 52.0
		spray.gravity = Vector3(0.0, -3.5, 0.0)
		spray.initial_velocity_min = 1.6
		spray.initial_velocity_max = 3.2
		_water_elev_root.add_child(spray)

	# 5b. Chunky Warm-Brown Timber Cliff Elevator Tower (X=22.6, Z=8.8)
	var ep := ELEVATOR_POS
	var col_t := Color("#6E4626")
	var col_t_lit := Color("#926038")
	var col_roof := Color("#A8452A")
	var col_iron := Color("#3D3632")

	_add_box(_st_masonry, Vector3(5.0, 1.6, 4.6), Vector3(ep.x, 0.5, ep.z), 0.0, Color("#A49682"))
	for sx_v in [-1.65, 1.65]:
		var sx: float = float(sx_v)
		for sz_v in [-1.50, 1.50]:
			var sz: float = float(sz_v)
			_add_box(_st_wood, Vector3(0.36, 26.2, 0.36), Vector3(ep.x + sx, 13.6, ep.z + sz), 0.0, col_t)
			prop_collider_specs.append({"id": "ElevatorCornerPost_%.1f_%.1f" % [sx, sz], "tier": "+12m", "shape": "box", "pos": Vector3(ep.x + sx, 13.6, ep.z + sz), "size": Vector3(0.40, 26.2, 0.40), "yaw": 0.0})
	for tier_v in [4.2, 8.4, 12.6, 17.0, 21.4, 25.4]:
		var tier_y: float = float(tier_v)
		# Keep +Z doorway at 0m (Y<4.5), -X doorway at +12m (Y=12.6..16.8), and -X doorway at +24m (Y=21.4..25.4) open!
		if tier_y > 4.5:
			_add_box(_st_wood, Vector3(3.6, 0.28, 0.26), Vector3(ep.x, tier_y, ep.z + 1.50), 0.0, col_t_lit)
		_add_box(_st_wood, Vector3(3.6, 0.28, 0.26), Vector3(ep.x, tier_y, ep.z - 1.50), 0.0, col_t_lit)
		if absf(tier_y - 12.6) > 0.5 and absf(tier_y - 25.4) > 0.5:
			_add_box(_st_wood, Vector3(0.26, 0.28, 3.2), Vector3(ep.x - 1.65, tier_y, ep.z), 0.0, col_t_lit)
		_add_box(_st_wood, Vector3(0.26, 0.28, 3.2), Vector3(ep.x + 1.65, tier_y, ep.z), 0.0, col_t_lit)
		_add_timber_diagonal_strut(Vector3(ep.x + 1.65, tier_y - 3.9, ep.z - 1.35), Vector3(ep.x + 1.65, tier_y, ep.z + 1.35), 0.20, col_t_lit)
		if tier_y < 12.0 or (tier_y > 17.5 and tier_y < 23.0):
			_add_timber_diagonal_strut(Vector3(ep.x - 1.65, tier_y - 3.9, ep.z + 1.35), Vector3(ep.x - 1.65, tier_y, ep.z - 1.35), 0.20, col_t_lit)
		if tier_y > 4.5:
			_add_timber_diagonal_strut(Vector3(ep.x - 1.45, tier_y - 3.9, ep.z + 1.50), Vector3(ep.x + 1.45, tier_y, ep.z + 1.50), 0.18, col_t)

	_add_box(_st_wood, Vector3(4.6, 0.34, 3.6), Vector3(ep.x - 1.6, 12.40, ep.z + 0.6), 0.0, Color("#9A6B42"))
	_add_wooden_pole_lantern(Vector3(ep.x - 1.85, 12.6, ep.z + 2.3), true)

	_add_box(_st_wood, Vector3(4.4, 0.42, 4.0), Vector3(ep.x, 26.2, ep.z), 0.0, col_t_lit)
	for ri in range(5):
		var rw := lerpf(4.8, 0.6, float(ri) / 4.0)
		var rd := lerpf(4.4, 0.6, float(ri) / 4.0)
		_add_box(_st_wood, Vector3(rw, 0.42, rd), Vector3(ep.x, 26.55 + float(ri) * 0.38, ep.z), 0.0, col_roof)
	_add_box(_st_wood, Vector3(1.6, 1.6, 0.36), Vector3(ep.x, 25.4, ep.z + 0.1), 15.0, col_iron)
	_add_box(_st_wood, Vector3(0.10, 10.5, 0.10), Vector3(ep.x - 0.55, 20.6, ep.z), 0.0, col_iron)
	_add_box(_st_wood, Vector3(0.10, 10.5, 0.10), Vector3(ep.x + 0.55, 20.6, ep.z), 0.0, col_iron)

	elevator_car_pivot = Node3D.new()
	elevator_car_pivot.name = "ElevatorCageCar"
	elevator_car_pivot.position = Vector3(ep.x, 12.28, ep.z)
	_water_elev_root.add_child(elevator_car_pivot)
	var st_car := _begin_st()
	_add_box(st_car, Vector3(2.8, 0.28, 2.6), Vector3(0.0, 0.14, 0.0), 0.0, Color("#9A6B42"))
	for cx_v in [-1.24, 1.24]:
		var cx: float = float(cx_v)
		for cz_v in [-1.14, 1.14]:
			var cz: float = float(cz_v)
			_add_box(st_car, Vector3(0.18, 2.25, 0.18), Vector3(cx, 1.14, cz), 0.0, col_t)
	_add_box(st_car, Vector3(2.7, 0.20, 2.5), Vector3(0.0, 2.26, 0.0), 0.0, col_t_lit)
	_add_box(st_car, Vector3(2.6, 0.82, 0.14), Vector3(0.0, 0.64, -1.14), 0.0, Color("#7D5230"))
	_add_box(st_car, Vector3(0.14, 0.82, 2.4), Vector3(1.24, 0.64, 0.0), 0.0, Color("#7D5230"))
	_commit_st(st_car, "ElevatorCarMesh", elevator_car_pivot, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)


# ---------------------------------------------------------------------------
# 6. 0m Harbor (Textured Quays + Awnings + Left River Cove) & Separate 3B Panoramas
# ---------------------------------------------------------------------------
func _build_harbor_and_wheat_horizon() -> void:
	var col_quay := Color("#A89A84")
	var col_quay_trim := Color("#C2B49C")
	var col_grass := Color("#528036")
	var col_wheat_a := Color("#C49A3E")
	var col_wheat_b := Color("#B08632")

	if not harbor_mode_enabled:
		# Continuous Smooth Non-Checkerboard 0m River & Harbor Water Sheet
		_add_box(_st_water, Vector3(150.0, 0.18, 136.0), Vector3(-16.0, -0.35, 10.0), 0.0, Color("#247488"))

		# 0m Harbor Stone Quays (using textured plaza_cobble_s3 shader -> _st_harbor_stone, ZERO blank grey box!)
		_add_box(_st_harbor_stone, Vector3(38.0, 1.5, 7.4), Vector3(1.0, -0.2, 11.4), 0.0, col_quay)
		_add_box(_st_masonry, Vector3(38.0, 0.28, 0.56), Vector3(1.0, 0.58, 14.9), 0.0, col_quay_trim)
		_add_box(_st_harbor_stone, Vector3(12.0, 1.5, 16.0), Vector3(-15.8, -0.2, 18.0), 0.0, col_quay)
		_add_box(_st_masonry, Vector3(0.56, 0.28, 16.0), Vector3(-9.9, 0.58, 18.0), 0.0, col_quay_trim)

		# West River Quay visible in 3b_bridge bottom-left alongside bridge arches!
		_add_box(_st_harbor_stone, Vector3(10.5, 1.5, 10.0), Vector3(-21.0, -0.2, -16.5), 14.0, col_quay)
		_add_box_local(_st_masonry, Vector3(10.5, 0.28, 0.52), Vector3(-21.0, 0.58, -11.6), 14.0, col_quay_trim)
		_build_harbor_awning(Vector3(-20.2, 0.55, -15.8), 14.0, Color("#C43E2D"), Color("#EFE4CC"))
		_add_crate_barrel_cluster(Vector3(-23.0, 0.55, -14.2), 28.0)
		_add_wooden_pole_lantern(Vector3(-17.8, 0.55, -13.2), true)
		for bpi in range(4):
			var bp_pos := Vector3(-24.2 + float(bpi) * 2.2, 0.92, -12.6 - float(bpi) * 0.55)
			_add_box(_st_wood, Vector3(0.32, 0.85, 0.32), bp_pos, 14.0, Color("#563820"))

		# Arched 0m Stone River Footbridge at (2.2, 0.4, 16.5) with textured arch & carved masonry balustrade + end pillars!
		_add_box_local(_st_harbor_stone, Vector3(2.4, 1.5, 3.2), Vector3(-2.6, 0.1, 17.4), 14.0, col_quay_trim)
		_add_box_local(_st_harbor_stone, Vector3(2.4, 1.5, 3.2), Vector3(7.0, 0.1, 15.2), 14.0, col_quay_trim)
		var ab_b := Basis(Vector3.UP, deg_to_rad(14.0))
		for abi in range(11):
			var t := float(abi) / 10.0
			var ang := t * PI
			var ax := lerpf(-2.2, 6.6, t)
			var az := lerpf(17.3, 15.3, t)
			var ay := 1.15 + sin(ang) * 0.95
			var ap := Vector3(ax, ay, az)
			_add_box_local(_st_harbor_stone, Vector3(1.25, 0.44, 3.0), ap, 14.0, col_quay_trim)
			_add_box_local(_st_masonry, Vector3(1.25, 0.62, 0.28), ap + ab_b * Vector3(0.0, 0.50, 1.36), 14.0, col_quay)
			_add_box_local(_st_masonry, Vector3(1.25, 0.62, 0.28), ap + ab_b * Vector3(0.0, 0.50, -1.36), 14.0, col_quay)
			_add_box_local(_st_masonry, Vector3(1.28, 0.14, 0.36), ap + ab_b * Vector3(0.0, 0.86, 1.36), 14.0, col_quay_trim)
			_add_box_local(_st_masonry, Vector3(1.28, 0.14, 0.36), ap + ab_b * Vector3(0.0, 0.86, -1.36), 14.0, col_quay_trim)
			if abi % 2 == 0:
				_add_box_local(_st_masonry, Vector3(0.32, 0.88, 0.36), ap + ab_b * Vector3(0.0, 0.62, 1.36), 14.0, col_quay_trim)
				_add_box_local(_st_masonry, Vector3(0.32, 0.88, 0.36), ap + ab_b * Vector3(0.0, 0.62, -1.36), 14.0, col_quay_trim)

		# Route B Harbor Mill House + Giant Rotating Waterwheel ((-12.8, 0.55, 16.8))
		var rb_mill := STAGE3_ROUTE_B_DIR.path_join("b_mill_house_delit_vox.glb")
		if ResourceLoader.exists(rb_mill):
			var m_inst := PlazaBuilderScript.load_glb_node(rb_mill)
			if m_inst != null:
				m_inst.name = "HarborRouteBMillHouse"
				m_inst.position = Vector3(-13.2, 0.55, 16.8)
				m_inst.rotation_degrees.y = 14.0 + float(STAGE3_YAW_OFFSETS.get("mill_house", 0.0))
				_harbor_root.add_child(m_inst)
				PlazaBuilderScript.prepare_route_b_instance(m_inst)
				PlazaBuilderScript.normalize_instance_to_height_and_ground(m_inst, 6.2)
				asset_load_status["mill_house"] = {"path": rb_mill, "used_fallback": false}
		else:
			_add_box(_st_masonry, Vector3(6.2, 4.4, 5.2), Vector3(-13.6, 2.0, 17.0), 10.0, Color("#B8A890"))
			_add_box(_st_wood, Vector3(6.8, 2.0, 5.8), Vector3(-13.6, 5.0, 17.0), 10.0, Color("#9C442A"))
			asset_load_status["mill_house"] = {"path": "custom_mill", "used_fallback": true}

		_add_box(_st_wood, Vector3(4.8, 0.38, 0.72), Vector3(-10.4, 5.2, 16.8), 0.0, Color("#5E3C22"))
		var ww_inst := _place_glb(GLB_WATERWHEEL, "HarborWaterwheel", Vector3(-9.2, 2.7, 16.8), 10.0, 1.62, _harbor_root, true)
		if ww_inst != null:
			waterwheel_pivot = ww_inst

		# Route B Harbor Warehouse along 0m Quay ((-18.8, 0.55, 22.0) & (-5.8, 0.55, 12.6))
		var rb_wh := STAGE3_ROUTE_B_DIR.path_join("b_harbor_warehouse_delit_vox.glb")
		if ResourceLoader.exists(rb_wh):
			var wh_a := PlazaBuilderScript.load_glb_node(rb_wh)
			if wh_a != null:
				wh_a.name = "HarborRouteBWarehouse"
				wh_a.position = Vector3(-18.6, 0.55, 22.0)
				wh_a.rotation_degrees.y = 42.0 + float(STAGE3_YAW_OFFSETS.get("harbor_warehouse", 0.0))
				_harbor_root.add_child(wh_a)
				PlazaBuilderScript.prepare_route_b_instance(wh_a)
				PlazaBuilderScript.normalize_instance_to_height_and_ground(wh_a, 5.4)
			var wh_b := PlazaBuilderScript.load_glb_node(rb_wh)
			if wh_b != null:
				wh_b.name = "HarborNorthQuayStorehouse"
				wh_b.position = Vector3(-5.8, 0.55, 12.6)
				wh_b.rotation_degrees.y = 0.0 + float(STAGE3_YAW_OFFSETS.get("harbor_warehouse", 0.0))
				_harbor_root.add_child(wh_b)
				PlazaBuilderScript.prepare_route_b_instance(wh_b)
				PlazaBuilderScript.normalize_instance_to_height_and_ground(wh_b, 4.8)
			asset_load_status["harbor_warehouse"] = {"path": rb_wh, "used_fallback": false}
		else:
			_add_box(_st_masonry, Vector3(5.5, 4.2, 4.4), Vector3(-18.6, 2.1, 22.0), 42.0, Color("#B2A48E"))
			_add_box(_st_wood, Vector3(6.0, 1.8, 4.8), Vector3(-18.6, 4.8, 22.0), 42.0, Color("#6C5242"))
			asset_load_status["harbor_warehouse"] = {"path": "custom_warehouse", "used_fallback": true}

		# 2 Vibrant Harbor Market Striped Awnings, Mooring Pilings, Crates/Barrels & 4 Moored Sailboats!
		_build_harbor_awning(Vector3(-4.2, 0.55, 13.8), -8.0, Color("#C6382B"), Color("#EFE4CE"))
		_build_harbor_awning(Vector3(1.8, 0.55, 12.0), 6.0, Color("#2E6BA8"), Color("#EFE4CE"))
		for pi in range(8):
			var px := -10.5 + float(pi) * 3.4
			_add_box(_st_wood, Vector3(0.32, 0.92, 0.32), Vector3(px, 0.96, 14.9), 0.0, Color("#54361F"))
		_add_wooden_pole_lantern(Vector3(-6.2, 0.55, 14.2), true)
		_add_wooden_pole_lantern(Vector3(4.8, 0.55, 12.8), true)

		_build_harbor_sailboat(Vector3(-3.5, 0.0, 19.2), -22.0)
		_build_harbor_sailboat(Vector3(-15.4, 0.0, 12.2), 18.0)
		_build_harbor_sailboat(Vector3(6.2, 0.0, 16.5), 34.0)
		_build_harbor_sailboat(Vector3(-24.2, 0.0, -12.8), 32.0)
		_add_crate_barrel_cluster(Vector3(-8.5, 0.55, 13.6), 24.0)
		_add_crate_barrel_cluster(Vector3(-1.4, 0.55, 13.2), -14.0)
		_add_crate_barrel_cluster(Vector3(4.2, 0.55, 11.8), 18.0)
		_add_crate_barrel_cluster(Vector3(-12.2, 0.55, 20.4), -15.0)

	# Left/West Sunlit Wheat Headland (trimmed east of X=-36.0 so river harbor shows cleanly in 3b_bridge bottom-left!)
	_add_box(_st_cliff, Vector3(38.0, 11.4, 36.0), Vector3(-58.0, 4.4, -27.5), 4.0, Color("#C68949"))
	for ci in range(12):
		var cx := -68.5 + float(ci) * 2.7
		var cz := -10.5 - float(ci) * 0.30 + sin(float(ci) * 0.6) * 0.7
		var ch := 10.0 + sin(float(ci) * 0.5) * 0.4
		_add_box(_st_cliff, Vector3(4.2, ch + 2.0, 5.0), Vector3(cx, ch * 0.5 - 1.0, cz), 0.0, Color("#D29450") if ci % 2 == 0 else Color("#B87B3E"))
	for ti in range(7):
		var tz := -12.5 - float(ti) * 3.8
		var ty := 10.2 + float(ti) * 0.78
		var tw := 36.0 + float(ti) * 1.3
		var tx := -57.5 - float(ti) * 0.4
		_add_box(_st_cliff, Vector3(tw, ty + 1.5, 5.2), Vector3(tx, ty * 0.5 - 0.8, tz), 4.0, Color("#B47A40"))
		_add_box(_st_foliage, Vector3(tw + 0.4, 0.34, 5.2), Vector3(tx, ty + 0.12, tz), 4.0, col_grass)
		_add_box(_st_foliage, Vector3(tw - 1.4, 0.28, 4.2), Vector3(tx, ty + 0.34, tz), 4.0, col_wheat_a if ti % 2 == 0 else col_wheat_b)
		if ti <= 5:
			var wheat_n := 6 if harbor_mode_enabled else 9
			var wheat_step := 5.2 if harbor_mode_enabled else 3.6
			var wheat_sc := 2.04 if harbor_mode_enabled else 1.82
			for wi in range(wheat_n):
				var wx := tx - 14.5 + float(wi) * wheat_step
				var w_inst := _place_glb(GLB_WHEAT_FIELD, "BridgeWestWheat_%d_%d" % [ti, wi], Vector3(wx, ty + 0.18, tz), 4.0, wheat_sc, _horizon_root, false)
				if w_inst != null:
					_tint_subtree(w_inst, Color(0.84, 0.80, 0.58, 1.0))
		if ti >= 5 and not harbor_mode_enabled:
			for pi in range(5):
				var px := tx - 15.0 + float(pi) * 6.4
				_place_glb(GLB_PINE_TREE, "WheatCrestPine_%d_%d" % [ti, pi], Vector3(px, ty + 0.08, tz - 1.0), float(pi + ti) * 31.0, 1.24, _horizon_root, false)
	if harbor_mode_enabled:
		# Organic staggered multi-scale pine grove on wheat crest (replaces uniform straight row!)
		var grove: Array[Array] = [
			[-71.0, 14.0, -32.2, 1.36], [-67.2, 14.8, -35.6, 1.08], [-64.5, 14.1, -31.8, 1.44],
			[-60.2, 14.8, -36.5, 0.96], [-56.0, 14.2, -33.4, 1.32], [-51.8, 14.9, -37.2, 1.15],
			[-47.5, 14.1, -31.5, 1.42], [-44.2, 14.8, -35.0, 1.04], [-41.6, 13.4, -27.2, 1.26],
			[-42.8, 11.2, -16.8, 1.12], [-45.5, 11.9, -20.5, 1.30],
		]
		for gi in range(grove.size()):
			var gd: Array = grove[gi]
			_place_glb(GLB_PINE_TREE, "WheatGrovePine_%d" % gi, Vector3(float(gd[0]), float(gd[1]) + 0.06, float(gd[2])), float(gi) * 43.0, float(gd[3]), _horizon_root, false)

	# Dedicated Seamless Painted Horizon Panorama Curtains (toggled cleanly per 3B preset!)
	_build_symmetrical_panorama_horizon()


func _build_symmetrical_panorama_horizon() -> void:
	var pano_tex: Texture2D = null
	if ResourceLoader.exists(TEX_HORIZON_PANORAMA):
		pano_tex = load(TEX_HORIZON_PANORAMA) as Texture2D
	if pano_tex == null:
		return

	var pano_sh := load(SHADER_HORIZON_BACKDROP) as Shader
	if pano_sh == null:
		return
	var mat := ShaderMaterial.new()
	mat.shader = pano_sh
	mat.set_shader_parameter("panorama_tex", pano_tex)
	mat.set_shader_parameter("mist_blend", 0.05)
	mat.set_shader_parameter("exposure_boost", 0.96)
	mat.set_shader_parameter("canyon_depth_color", Color("#1E3A52"))

	_pano_cliff = _build_panorama_arc("HorizonPanorama_Cliff", -215.0, -55.0, 200.0, mat)
	_pano_bridge = _build_panorama_arc("HorizonPanorama_Bridge", -120.0, 45.0, 210.0, mat)
	set_horizon_for_preset("3b_cliff")


func _build_panorama_arc(node_name: String, deg_start: float, deg_end: float, p_rad: float, mat: ShaderMaterial) -> MeshInstance3D:
	var st := _begin_st()
	var center := Vector3(-6.0, 0.0, -4.0)
	var y_bot := -52.0
	var y_top := 175.0
	var a_start := deg_to_rad(deg_start)
	var a_end := deg_to_rad(deg_end)
	var segs := 32
	for i in range(segs):
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var a0 := lerpf(a_start, a_end, t0)
		var a1 := lerpf(a_start, a_end, t1)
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

	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_horizon_root.add_child(mi)
	return mi


# ---------------------------------------------------------------------------
# 7. Lively Mid-Cliff, Bridge Caravan & 0m Harbor Villagers
# ---------------------------------------------------------------------------
func _build_midcliff_villagers() -> void:
	var b_mid_a := BRIDGE_START.lerp(BRIDGE_END, 0.28)
	var b_mid_b := BRIDGE_START.lerp(BRIDGE_END, 0.50)
	var b_mid_c := BRIDGE_START.lerp(BRIDGE_END, 0.72)
	var cast_spots: Array[Dictionary] = [
		{"prefix": "villager_01", "pos": b_mid_a + Vector3(0.8, 0.0, 1.5),   "yaw": 120.0},
		{"prefix": "villager_03", "pos": b_mid_b + Vector3(-0.9, 0.0, -1.6), "yaw": -35.0},
		{"prefix": "villager_06", "pos": b_mid_c + Vector3(0.8, 0.0, 1.5),   "yaw": 140.0},
		{"prefix": "villager_07", "pos": BRIDGE_END + Vector3(-2.6, 0.0, -0.5),"yaw": -65.0},
		{"prefix": "villager_02", "pos": Vector3(-5.0, 12.5, 12.7),           "yaw": 40.0},
		{"prefix": "villager_05", "pos": Vector3(3.2, 12.5, 10.4),           "yaw": -25.0},
		{"prefix": "villager_04", "pos": Vector3(14.5, 12.6, 10.7),          "yaw": -15.0},
		{"prefix": "villager_08", "pos": Vector3(21.4, 12.6, 22.8),          "yaw": -145.0},
	]
	if not harbor_mode_enabled:
		cast_spots.append({"prefix": "villager_02", "pos": Vector3(-3.2, 0.55, 13.6),   "yaw": 20.0})
		cast_spots.append({"prefix": "villager_05", "pos": Vector3(-19.5, 0.55, -17.5), "yaw": 120.0})
	for ci in range(cast_spots.size()):
		var cs := cast_spots[ci]
		var glb_path := _find_villager_glb(str(cs["prefix"]))
		if glb_path.is_empty():
			continue
		var inst := PlazaBuilderScript.load_glb_node(glb_path)
		if inst != null:
			inst.name = "MidCliffVillager_%d" % ci
			inst.position = cs["pos"] as Vector3
			inst.rotation_degrees.y = float(cs["yaw"])
			_villagers_root.add_child(inst)
			PlazaBuilderScript.prepare_route_b_instance(inst)
			PlazaBuilderScript.normalize_instance_to_height_and_ground(inst, 1.34)
			if harbor_mode_enabled:
				VoxelTownBuilderScript.apply_voxel_material_standards(inst, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


func _find_villager_glb(prefix: String) -> String:
	var abs_dir := ProjectSettings.globalize_path(VILLAGERS_DIR)
	if DirAccess.dir_exists_absolute(abs_dir):
		var d := DirAccess.open(abs_dir)
		if d != null:
			var matches: Array[String] = []
			d.list_dir_begin()
			var fname := d.get_next()
			while fname != "":
				if not d.current_is_dir() and fname.ends_with(".glb") and fname.begins_with(prefix):
					matches.append(fname)
				fname = d.get_next()
			d.list_dir_end()
			matches.sort()
			if not matches.is_empty():
				return VILLAGERS_DIR.path_join(matches[0])
	return ""


# ---------------------------------------------------------------------------
# Reusable Architectural Helpers
# ---------------------------------------------------------------------------
func _build_bridge_caravan_wagon(pos: Vector3, yaw_deg: float) -> void:
	prop_collider_specs.append({"id": "BridgeWagon_%d_%d" % [roundi(pos.x * 10.0), roundi(pos.z * 10.0)], "tier": "+12m", "shape": "box", "pos": pos + Vector3(0.0, 0.85, 0.0), "size": Vector3(2.60, 1.70, 1.48), "yaw": yaw_deg})
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var col_wood := Color("#6E4424")
	var col_trim := Color("#462B18")
	var col_canvas_a := Color("#DEC79C") if harbor_mode_enabled else Color("#E4D0AA")
	var col_canvas_b := Color("#C2A678") if harbor_mode_enabled else Color("#CEB78E")
	# Timber wagon bed + side rails + driver bench
	_add_box_local(_st_wood, Vector3(2.45, 0.42, 1.28), pos + Vector3(0.0, 0.56, 0.0), yaw_deg, col_wood)
	_add_box_local(_st_wood, Vector3(0.45, 0.34, 1.18), pos + b * Vector3(1.15, 0.88, 0.0), yaw_deg, col_trim)
	# Spoked wooden wheels (rim + inner spoke crossbars!)
	for sx_v in [-0.78, 0.78]:
		var sx: float = float(sx_v)
		for sz_v in [-0.68, 0.68]:
			var sz: float = float(sz_v)
			var wc := pos + b * Vector3(sx, 0.36, sz)
			_add_box_local(_st_wood, Vector3(0.68, 0.10, 0.12), wc + Vector3(0.0, 0.28, 0.0), yaw_deg, col_trim)
			_add_box_local(_st_wood, Vector3(0.68, 0.10, 0.12), wc - Vector3(0.0, 0.28, 0.0), yaw_deg, col_trim)
			_add_box_local(_st_wood, Vector3(0.10, 0.66, 0.12), wc + b * Vector3(0.28, 0.0, 0.0), yaw_deg, col_trim)
			_add_box_local(_st_wood, Vector3(0.10, 0.66, 0.12), wc + b * Vector3(-0.28, 0.0, 0.0), yaw_deg, col_trim)
			_add_box_local(_st_wood, Vector3(0.58, 0.09, 0.10), wc, yaw_deg, col_wood)
			_add_box_local(_st_wood, Vector3(0.09, 0.58, 0.10), wc, yaw_deg, col_wood)
	# Ribbed arched canvas canopy (alternating warm oatmeal canvas + exposed dark wood hoops + crimson/cobalt trim edge!)
	for si in range(5):
		var rx := lerpf(-0.98, 0.88, float(si) / 4.0)
		var is_rib := (si % 2 == 0)
		for hi in range(5):
			var frac := float(hi) / 4.0
			var arch_d := lerpf(1.36, 0.48, frac)
			var ay := 0.90 + frac * 0.70
			var seg_c := col_canvas_a if (si + hi) % 2 == 0 else col_canvas_b
			if harbor_mode_enabled and hi == 0 and si % 2 == 1:
				seg_c = Color("#A84232")
			_add_box_local(_st_wood, Vector3(0.46, 0.23, arch_d), pos + b * Vector3(rx, ay, 0.0), yaw_deg, seg_c)
			if is_rib:
				_add_box_local(_st_wood, Vector3(0.08, 0.25, arch_d + 0.06), pos + b * Vector3(rx, ay, 0.0), yaw_deg, col_trim)
	_add_box_local(_st_wood, Vector3(0.75, 0.10, 0.10), pos + b * Vector3(-1.45, 0.58, -0.32), yaw_deg, col_wood)
	_add_box_local(_st_wood, Vector3(0.75, 0.10, 0.10), pos + b * Vector3(-1.45, 0.58, 0.32), yaw_deg, col_wood)


func _build_harbor_awning(pos: Vector3, yaw_deg: float, col_a: Color, col_b: Color) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var col_post := Color("#5A3B22")
	for px_v in [-1.45, 1.45]:
		var px: float = float(px_v)
		for pz_v in [-1.05, 1.05]:
			var pz: float = float(pz_v)
			_add_box_local(_st_wood, Vector3(0.16, 2.35, 0.16), pos + b * Vector3(px, 1.18, pz), yaw_deg, col_post)
	for si in range(6):
		var sx := lerpf(-1.35, 1.35, float(si) / 5.0)
		var sc := col_a if si % 2 == 0 else col_b
		_add_box_local(_st_wood, Vector3(0.56, 0.18, 2.45), pos + b * Vector3(sx, 2.38, 0.0), yaw_deg, sc)
	_add_box_local(_st_wood, Vector3(2.8, 0.72, 1.1), pos + b * Vector3(0.0, 0.36, 0.0), yaw_deg, Color("#8D5F38"))


func _add_crate_barrel_cluster(pos: Vector3, yaw_deg: float) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	_add_box_local(_st_wood, Vector3(0.54, 0.68, 0.54), pos + Vector3(0.0, 0.34, 0.0), yaw_deg, Color("#7A5030"))
	_add_box_local(_st_wood, Vector3(0.58, 0.10, 0.58), pos + Vector3(0.0, 0.52, 0.0), yaw_deg, Color("#3E342E"))
	_add_box_local(_st_wood, Vector3(0.52, 0.44, 0.48), pos + b * Vector3(0.62, 0.22, 0.12), yaw_deg + 14.0, Color("#96643C"))
	_add_box_local(_st_wood, Vector3(0.46, 0.38, 0.42), pos + b * Vector3(-0.56, 0.19, 0.18), yaw_deg - 12.0, Color("#D8C6A2"))


func _build_harbor_sailboat(pos: Vector3, yaw_deg: float) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var col_hull := Color("#744A2A")
	var col_deck := Color("#9A6E44")
	var col_sail := Color("#F4EBD6")
	_add_box_local(_st_wood, Vector3(4.2, 0.68, 1.75), pos + Vector3(0.0, 0.16, 0.0), yaw_deg, col_hull)
	_add_box_local(_st_wood, Vector3(3.6, 0.16, 1.38), pos + Vector3(0.0, 0.50, 0.0), yaw_deg, col_deck)
	_add_box_local(_st_wood, Vector3(0.14, 4.1, 0.14), pos + b * Vector3(0.2, 2.4, 0.0), yaw_deg, Color("#563620"))
	_add_box_local(_st_wood, Vector3(2.4, 0.10, 0.10), pos + b * Vector3(-0.6, 1.25, 0.0), yaw_deg, Color("#563620"))
	# Tapered triangular voxel lateen sail (5 ascending bands!)
	for si in range(5):
		var sw := lerpf(2.2, 0.45, float(si) / 4.0)
		var sy := 1.55 + float(si) * 0.54
		_add_box_local(_st_wood, Vector3(sw, 0.52, 0.08), pos + b * Vector3(0.2 - (2.2 - sw) * 0.35, sy, 0.06), yaw_deg + 8.0, col_sail)


func _add_iron_lantern(base_pos: Vector3, energy: float, spawn_light: bool) -> void:
	_add_box(_st_wood, Vector3(0.10, 1.10, 0.10), base_pos + Vector3(0.0, 0.55, 0.0), 0.0, Color("#24262E"))
	_add_box(_st_wood, Vector3(0.30, 0.08, 0.30), base_pos + Vector3(0.0, 1.10, 0.0), 0.0, Color("#24262E"))
	_add_box(_st_wood, Vector3(0.32, 0.08, 0.32), base_pos + Vector3(0.0, 1.42, 0.0), 0.0, Color("#24262E"))
	_add_box(_st_flame_outer, Vector3(0.20, 0.24, 0.20), base_pos + Vector3(0.0, 1.26, 0.0), 0.0, Color("#FFA834"))
	_add_box(_st_flame_core, Vector3(0.12, 0.16, 0.12), base_pos + Vector3(0.0, 1.26, 0.0), 0.0, Color("#FFF4B8"))
	if spawn_light and (not harbor_mode_enabled or base_pos.x > -20.0):
		var omni := OmniLight3D.new()
		omni.position = base_pos + Vector3(0.0, 1.28, 0.0)
		omni.light_color = Color("#FFAA3C")
		omni.light_energy = energy
		omni.omni_range = 6.5
		omni.omni_attenuation = 1.4
		omni.shadow_enabled = false
		omni.distance_fade_enabled = true
		omni.distance_fade_begin = 32.0
		omni.distance_fade_length = 12.0
		_props_root.add_child(omni)
		_lamp_lights.append(omni)


func _add_wooden_pole_lantern(base_pos: Vector3, spawn_light: bool) -> void:
	_add_box(_st_wood, Vector3(0.16, 2.45, 0.16), base_pos + Vector3(0.0, 1.22, 0.0), 0.0, Color("#4D321E"))
	_add_box(_st_wood, Vector3(0.54, 0.12, 0.14), base_pos + Vector3(0.20, 2.40, 0.0), 0.0, Color("#4D321E"))
	_add_box(_st_flame_outer, Vector3(0.22, 0.28, 0.22), base_pos + Vector3(0.36, 2.18, 0.0), 0.0, Color("#FFA834"))
	_add_box(_st_flame_core, Vector3(0.13, 0.18, 0.13), base_pos + Vector3(0.36, 2.18, 0.0), 0.0, Color("#FFF4B8"))
	if spawn_light and (not harbor_mode_enabled or base_pos.x < -5.0):
		var omni := OmniLight3D.new()
		omni.position = base_pos + Vector3(0.36, 2.18, 0.0)
		omni.light_color = Color("#FFAA3C")
		omni.light_energy = 1.65
		omni.omni_range = 6.8
		omni.omni_attenuation = 1.4
		omni.shadow_enabled = false
		omni.distance_fade_enabled = true
		omni.distance_fade_begin = 32.0
		omni.distance_fade_length = 12.0
		_props_root.add_child(omni)
		_lamp_lights.append(omni)


func _build_stair_flight(p0: Vector3, p1: Vector3, steps: int, width_m: float, col: Color) -> void:
	var span := p1 - p0
	var yaw := rad_to_deg(atan2(-span.z, span.x))
	var step_len := Vector2(span.x, span.z).length() / float(steps) + 0.10
	var step_h := absf(span.y) / float(steps) + 0.12
	for si in range(steps):
		var t := (float(si) + 0.5) / float(steps)
		var sp := p0.lerp(p1, t)
		_add_box_local(_st_masonry, Vector3(step_len, step_h + 0.35, width_m), sp - Vector3(0.0, 0.18, 0.0), yaw, col)


func _add_timber_diagonal_strut(p0: Vector3, p1: Vector3, thick: float, col: Color) -> void:
	var span := p1 - p0
	var slen := span.length()
	if slen < 0.05:
		return
	var dir := span / slen
	var up_ref := Vector3.UP if absf(dir.y) < 0.94 else Vector3.RIGHT
	var z_axis := dir.cross(up_ref).normalized()
	var y_axis := z_axis.cross(dir).normalized()
	var basis := Basis(dir, y_axis, z_axis)
	_add_box_basis(_st_wood, Vector3(slen, thick, thick), (p0 + p1) * 0.5, basis, col)


func _place_glb(res_path: String, node_name: String, pos: Vector3, yaw_deg: float, scale_uni: float, parent: Node3D, cast_shadow: bool) -> Node3D:
	var inst := PlazaBuilderScript.load_glb_node(res_path)
	if inst == null:
		return null
	inst.name = node_name
	inst.position = pos
	inst.rotation_degrees.y = yaw_deg
	inst.scale = Vector3.ONE * scale_uni
	parent.add_child(inst)
	VoxelTownBuilderScript.apply_voxel_material_standards(inst, GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	return inst


func _tint_subtree(root: Node, mult: Color) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				for si in range(mi.mesh.get_surface_count()):
					var mat := mi.get_active_material(si)
					if mat is StandardMaterial3D:
						var sm := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
						sm.albedo_color = Color(sm.albedo_color.r * mult.r, sm.albedo_color.g * mult.g, sm.albedo_color.b * mult.b, sm.albedo_color.a)
						mi.set_surface_override_material(si, sm)
		for ch in cur.get_children():
			stack.append(ch)


func _make_child(node_name: String, parent: Node) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	parent.add_child(n)
	return n


func _begin_st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


func _commit_st(st: SurfaceTool, mesh_name: String, parent: Node3D, mat: Material, shadow_mode: GeometryInstance3D.ShadowCastingSetting, gi_mode: GeometryInstance3D.GIMode) -> MeshInstance3D:
	var mesh := st.commit()
	if mesh == null or mesh.get_surface_count() == 0:
		return null
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = shadow_mode
	mi.gi_mode = gi_mode
	parent.add_child(mi)
	return mi


func _add_box(st: SurfaceTool, sz: Vector3, center: Vector3, yaw_deg: float, col: Color) -> void:
	_add_box_basis(st, sz, center, Basis(Vector3.UP, deg_to_rad(yaw_deg)), col)


func _add_box_local(st: SurfaceTool, sz: Vector3, center: Vector3, yaw_deg: float, col: Color) -> void:
	_add_box_basis(st, sz, center, Basis(Vector3.UP, deg_to_rad(yaw_deg)), col)


func _add_box_basis(st: SurfaceTool, sz: Vector3, center: Vector3, basis: Basis, col: Color) -> void:
	var hx := sz.x * 0.5
	var hy := sz.y * 0.5
	var hz := sz.z * 0.5
	var c000 := center + basis * Vector3(-hx, -hy, -hz)
	var c100 := center + basis * Vector3(hx, -hy, -hz)
	var c110 := center + basis * Vector3(hx, hy, -hz)
	var c010 := center + basis * Vector3(-hx, hy, -hz)
	var c001 := center + basis * Vector3(-hx, -hy, hz)
	var c101 := center + basis * Vector3(hx, -hy, hz)
	var c111 := center + basis * Vector3(hx, hy, hz)
	var c011 := center + basis * Vector3(-hx, hy, hz)

	_add_quad_flat(st, c011, c111, c110, c010, basis * Vector3.UP, col)
	_add_quad_flat(st, c000, c100, c101, c001, basis * Vector3.DOWN, col * 0.72)
	_add_quad_flat(st, c001, c101, c111, c011, basis * Vector3.BACK, col * 0.94)
	_add_quad_flat(st, c100, c000, c010, c110, basis * Vector3.FORWARD, col * 0.88)
	_add_quad_flat(st, c101, c100, c110, c111, basis * Vector3.RIGHT, col * 0.92)
	_add_quad_flat(st, c000, c001, c011, c010, basis * Vector3.LEFT, col * 0.86)


func _add_quad_flat(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3, col: Color) -> void:
	# Godot 4 SurfaceTool expects Clockwise (CW) front-face winding and linear vertex color!
	st.set_color(col.srgb_to_linear())
	st.set_normal(n)
	st.add_vertex(p0)
	st.add_vertex(p2)
	st.add_vertex(p1)
	st.add_vertex(p0)
	st.add_vertex(p3)
	st.add_vertex(p2)
