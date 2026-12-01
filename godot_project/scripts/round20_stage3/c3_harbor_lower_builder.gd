extends Node3D
class_name C3HarborLowerBuilder

## Round 20 Stage 3C: 0m Valley Harbor & Lower City Builder
## Matches C2_01_aerial & C2_05_section lower basin while keeping 3A & 3B regression-free:
##   - Textured river/harbor water (Y=-0.25m) with shoreline & plunge-basin foam ripples
##   - West Quay + Route B Mill House (-30.5, 11.2) + UNIQUE Route A 16-Blade Rotating Timber Waterwheel (-25.4, 2.55, 11.2)
##   - Low Single-Arch Stone Footbridge (-24.2..-12.2, Z=16.5)
##   - East Cobblestone Quay & Stepped Sea-Wall Stairs (X=-12.5..+13.0, Z=10..23.6) + Route B Warehouses + Market Stalls
##   - 3 Detailed Rigged Moored Wooden Sailboats + 8 Chibi Harbor Villagers
##   - Soft-Feathered Waterfall Plunge Basin (X=15.2) + ~4.3m Dry Bare-Rock Gap to Elevator (X=23.0)

const VoxelTownBuilderScript := preload("res://scripts/voxel_r11/voxel_town_builder.gd")
const PlazaBuilderScript := preload("res://scripts/round20_stage3/c3_plaza_and_horizon_builder.gd")

const SHADER_RIVER_WATER := "res://shaders/round20_stage3/river_harbor_water_s3.gdshader"
const SHADER_WATERFALL_MIST := "res://shaders/round20_stage3/waterfall_mist_s3.gdshader"
const SHADER_PLAZA_COBBLE := "res://shaders/round20_stage3/plaza_cobble_s3.gdshader"
const SHADER_CLIFF_SANDSTONE := "res://shaders/round20_stage3/cliff_sandstone_s3.gdshader"
const SHADER_HORIZON_BACKDROP := "res://shaders/round20_stage3/horizon_backdrop_s3.gdshader"
const TEX_HORIZON_PANORAMA := "res://assets/round20_stage3/backdrop/s3_horizon_panorama.png"

const GLB_BARREL_FLOWERS := "res://assets/voxel_r11/props/barrel_flowers_vox.glb"
const GLB_PINE_TREE := "res://assets/voxel_r11/props/pine_tree_vox.glb"

const STAGE3_ROUTE_B_DIR := "res://assets/round20_stage3/route_b_buildings"
const STAGE25_ROUTE_B_DIR := "res://assets/round20_stage25/route_b_houses"
const VILLAGERS_DIR := "res://assets/round20_stage25/villagers_chibi"

const STAGE3_YAW_OFFSETS := {
	"mill_house": 0.0,
	"harbor_warehouse": -90.0,
}

var asset_load_status: Dictionary = {}
var prop_collider_specs: Array[Dictionary] = []
var waterwheel_pivot: Node3D = null
var _anim_time: float = 0.0

var _world_root: Node3D = null
var _water_root: Node3D = null
var _west_quay_root: Node3D = null
var _east_quay_root: Node3D = null
var _bridge_0m_root: Node3D = null
var _boats_root: Node3D = null
var _waterfall_basin_root: Node3D = null
var _props_root: Node3D = null
var _villagers_root: Node3D = null
var _horizon_root: Node3D = null
var _pano_harbor: MeshInstance3D = null

var _proc_mat: Material = null
var _cliff_mat: Material = null
var _masonry_mat: Material = null
var _quay_cobble_mat: Material = null
var _water_mat: Material = null
var _mist_mat: Material = null
var _flame_outer_mat: StandardMaterial3D = null
var _flame_core_mat: StandardMaterial3D = null

var _st_cliff: SurfaceTool = null
var _st_masonry: SurfaceTool = null
var _st_harbor_stone: SurfaceTool = null
var _st_wood: SurfaceTool = null
var _st_foliage: SurfaceTool = null
var _st_water: SurfaceTool = null
var _st_mist: SurfaceTool = null
var _st_flame_outer: SurfaceTool = null
var _st_flame_core: SurfaceTool = null


func build_scene() -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()

	asset_load_status.clear()
	prop_collider_specs.clear()
	waterwheel_pivot = null
	_pano_harbor = null

	_init_materials()

	_world_root = _make_child("Stage3CHarborLowerWorld", self)
	_water_root = _make_child("HarborRiverWaterBasin", _world_root)
	_west_quay_root = _make_child("WestQuayMillAndWaterwheel", _world_root)
	_bridge_0m_root = _make_child("SingleArchHarborBridge", _world_root)
	_east_quay_root = _make_child("EastCobbleQuayAndWarehouses", _world_root)
	_boats_root = _make_child("DetailedMooredSailboats", _world_root)
	_waterfall_basin_root = _make_child("WaterfallBasinAndDryGap", _world_root)
	_props_root = _make_child("HarborStallsCratesAndLanterns", _world_root)
	_villagers_root = _make_child("HarborVillagers", _world_root)
	_horizon_root = _make_child("HarborWidePanoramaHorizon", _world_root)

	_st_cliff = _begin_st()
	_st_masonry = _begin_st()
	_st_harbor_stone = _begin_st()
	_st_wood = _begin_st()
	_st_foliage = _begin_st()
	_st_water = _begin_st()
	_st_mist = _begin_st()
	_st_flame_outer = _begin_st()
	_st_flame_core = _begin_st()

	_build_river_and_harbor_water()
	_build_west_quay_mill_and_waterwheel()
	_build_arch_0m_bridge()
	_build_east_quay_warehouses_and_stalls()
	_build_detailed_sailboats()
	_build_waterfall_basin_and_dry_gap()
	_build_harbor_villagers()
	_build_harbor_panorama()

	_commit_st(_st_cliff, "HarborDryCliffAndBankMesh", _waterfall_basin_root, _cliff_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	_commit_st(_st_masonry, "HarborMasonryAndStairsMesh", _east_quay_root, _masonry_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	_commit_st(_st_harbor_stone, "HarborCobbleQuaysAndBridgeMesh", _east_quay_root, _quay_cobble_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	_commit_st(_st_wood, "HarborBoatsStallsTimberMesh", _props_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	_commit_st(_st_foliage, "HarborMossAndShrubsMesh", _props_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_STATIC)
	_commit_st(_st_water, "HarborRiverWaterMesh", _water_root, _water_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)
	_commit_st(_st_mist, "WaterfallSoftMistVeilMesh", _waterfall_basin_root, _mist_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)
	_commit_st(_st_flame_outer, "HarborLampHalosMesh", _props_root, _flame_outer_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)
	_commit_st(_st_flame_core, "HarborLampCoresMesh", _props_root, _flame_core_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)


func update_animations(dt: float) -> void:
	_anim_time += dt
	if waterwheel_pivot != null and is_instance_valid(waterwheel_pivot):
		waterwheel_pivot.rotate_z(deg_to_rad(-22.0) * dt)


func set_world_visible(vis: bool) -> void:
	if _world_root != null:
		_world_root.visible = vis


func set_horizon_for_preset(preset_name: String) -> void:
	if _pano_harbor != null and is_instance_valid(_pano_harbor):
		_pano_harbor.visible = (preset_name.begins_with("3c_") or preset_name.begins_with("3d_") or preset_name.begins_with("3e_"))


func _init_materials() -> void:
	_proc_mat = VoxelTownBuilderScript.get_shared_procedural_vc_material()

	var csh := load(SHADER_CLIFF_SANDSTONE) as Shader
	if csh != null:
		var csm := ShaderMaterial.new()
		csm.shader = csh
		_cliff_mat = csm

		var msm := ShaderMaterial.new()
		msm.shader = csh
		msm.set_shader_parameter("strata_contrast", 0.09)
		msm.set_shader_parameter("strata_scale_y", 1.75)
		msm.set_shader_parameter("relief_strength", 0.16)
		msm.set_shader_parameter("warm_lit_ochre", Color("#C2B49F"))
		msm.set_shader_parameter("warm_mid_ochre", Color("#AA9C87"))
		msm.set_shader_parameter("deep_amber_rock", Color("#877966"))
		_masonry_mat = msm
	else:
		_cliff_mat = _proc_mat
		_masonry_mat = _proc_mat

	var qsh := load(SHADER_PLAZA_COBBLE) as Shader
	if qsh != null:
		var qsm := ShaderMaterial.new()
		qsm.shader = qsh
		qsm.set_shader_parameter("stone_warm_a", Color("#AA9A84"))
		qsm.set_shader_parameter("stone_warm_b", Color("#C0B29C"))
		qsm.set_shader_parameter("stone_weathered", Color("#887A66"))
		qsm.set_shader_parameter("mortar_color", Color("#564638"))
		qsm.set_shader_parameter("fountain_center_xz", Vector2(999.0, 999.0))
		qsm.set_shader_parameter("west_moss_x", -999.0)
		qsm.set_shader_parameter("balustrade_p0", Vector2(999.0, 999.0))
		qsm.set_shader_parameter("balustrade_p1", Vector2(999.0, 999.0))
		qsm.set_shader_parameter("balustrade_p2", Vector2(999.0, 999.0))
		qsm.set_shader_parameter("balustrade_p3", Vector2(999.0, 999.0))
		_quay_cobble_mat = qsm
	else:
		_quay_cobble_mat = _masonry_mat

	var wsh := load(SHADER_RIVER_WATER) as Shader
	if wsh != null:
		var wsm := ShaderMaterial.new()
		wsm.shader = wsh
		_water_mat = wsm
	else:
		var wfb := StandardMaterial3D.new()
		wfb.albedo_color = Color("#248394")
		wfb.roughness = 0.22
		_water_mat = wfb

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
# 1. Smooth 0m River Gorge & Harbor Water Surface (Y = -0.25m)
# ---------------------------------------------------------------------------
func _build_river_and_harbor_water() -> void:
	_add_box(_st_water, Vector3(160.0, 0.14, 140.0), Vector3(-16.0, -0.32, 6.0), 0.0, Color("#247A8E"))


# ---------------------------------------------------------------------------
# 2. West Bank Quay, Route B Mill House (-30.5, 11.2) & UNIQUE 16-Blade Waterwheel (-25.4, 2.55, 11.2)
# ---------------------------------------------------------------------------
func _build_west_quay_mill_and_waterwheel() -> void:
	var col_quay := Color("#AA9B85")
	var col_trim := Color("#C4B69E")

	# Main West Quay stone platform (X in [-39.0..-24.4], Z in [12.8..24.8], Y_top=+0.25m)
	_add_box(_st_harbor_stone, Vector3(14.6, 1.5, 12.0), Vector3(-31.7, -0.50, 18.8), 0.0, col_quay)
	_add_box(_st_masonry, Vector3(0.54, 0.30, 12.0), Vector3(-24.4, 0.22, 18.8), 0.0, col_trim)
	_add_box(_st_masonry, Vector3(14.6, 0.30, 0.54), Vector3(-31.7, 0.22, 24.7), 0.0, col_trim)
	# North Mill Terrace Platform stopping at X=-26.8 to carve a real open water millrace channel around the Waterwheel!
	_add_box(_st_harbor_stone, Vector3(12.2, 1.5, 6.8), Vector3(-32.9, -0.50, 9.8), 0.0, col_quay)
	_add_box(_st_masonry, Vector3(0.54, 0.30, 6.8), Vector3(-26.8, 0.22, 9.8), 0.0, col_trim)
	# Sculpted Sandstone Canyon Crags & Terraced Mossy Boulders West of Quay (ZERO flat vertical slab!)
	var west_crags: Array[Array] = [
		[-44.5, 9.6, 14.0, 9.5, 10.6, 10.0, 12.0],
		[-41.5, 7.2, 19.5, 7.5, 8.2, 8.5, -10.0],
		[-46.2, 6.5, 22.8, 8.8, 7.4, 7.8, 16.0],
		[-39.8, 4.4, 21.8, 5.4, 5.2, 6.2, -14.0],
		[-42.2, 5.2, 9.2,  6.8, 6.2, 6.6, 8.0],
		[-48.5, 10.8, 18.0, 9.2, 11.8, 11.0, -8.0],
	]
	for wci in range(west_crags.size()):
		var wc: Array = west_crags[wci]
		var wh := float(wc[4])
		_add_box(_st_cliff, Vector3(float(wc[3]), wh, float(wc[5])), Vector3(float(wc[0]), wh * 0.5 - 1.0, float(wc[2])), float(wc[6]), Color("#C88A46") if wci % 2 == 0 else Color("#A86E38"))
		_add_box(_st_foliage, Vector3(float(wc[3]) * 0.84, 0.44, float(wc[5]) * 0.84), Vector3(float(wc[0]), wh - 0.82, float(wc[2])), float(wc[6]), Color("#528036"))
	_place_glb(GLB_PINE_TREE, "WestQuayPine_0", Vector3(-39.4, 0.25, 8.2), 18.0, 1.12, _west_quay_root, false)
	_place_glb(GLB_PINE_TREE, "WestQuayPine_1", Vector3(-40.8, 4.4, 21.2), 52.0, 1.18, _west_quay_root, false)
	_place_glb(GLB_PINE_TREE, "WestQuayPine_2", Vector3(-43.6, 7.2, 16.2), 84.0, 1.08, _west_quay_root, false)

	# West Quay Mooring Pilings & Bollards
	for pz_v in [13.5, 19.2, 22.5, 24.4]:
		var pz: float = float(pz_v)
		_add_box(_st_wood, Vector3(0.36, 1.25, 0.36), Vector3(-24.3, 0.42, pz), 0.0, Color("#563820"))
		prop_collider_specs.append({"id": "WestPiling_%.1f" % pz, "tier": "0m", "shape": "box", "pos": Vector3(-24.3, 0.55, pz), "size": Vector3(0.42, 1.35, 0.42), "yaw": 0.0})

	# Route B Mill House at (-30.5, 0.25, 11.2)
	var rb_mill := STAGE3_ROUTE_B_DIR.path_join("b_mill_house_delit_vox.glb")
	if ResourceLoader.exists(rb_mill):
		var m_inst := PlazaBuilderScript.load_glb_node(rb_mill)
		if m_inst != null:
			m_inst.name = "WestHarborRouteBMillHouse"
			m_inst.position = Vector3(-30.5, 0.25, 11.2)
			m_inst.rotation_degrees.y = 6.0 + float(STAGE3_YAW_OFFSETS.get("mill_house", 0.0))
			_west_quay_root.add_child(m_inst)
			PlazaBuilderScript.prepare_route_b_instance(m_inst)
			PlazaBuilderScript.normalize_instance_to_height_and_ground(m_inst, 6.4)
			asset_load_status["mill_house"] = {"path": rb_mill, "used_fallback": false}
	else:
		_add_box(_st_masonry, Vector3(6.2, 4.4, 5.2), Vector3(-30.5, 2.4, 11.2), 6.0, Color("#B8A890"))
		asset_load_status["mill_house"] = {"path": "custom_mill", "used_fallback": true}

	# Companion West Quay House (-35.6, 0.25, 16.4) anchoring C2_01 bottom-left village cluster
	var h_west := STAGE25_ROUTE_B_DIR.path_join("b_house_04_delit_vox.glb")
	if ResourceLoader.exists(h_west):
		var hw := PlazaBuilderScript.load_glb_node(h_west)
		if hw != null:
			hw.name = "WestQuayCompanionHouse"
			hw.position = Vector3(-35.6, 0.25, 16.4)
			hw.rotation_degrees.y = 18.0
			_west_quay_root.add_child(hw)
			PlazaBuilderScript.prepare_route_b_instance(hw)
			PlazaBuilderScript.normalize_instance_to_height_and_ground(hw, 5.6)

	# Blue-Cream Striped Harbor Stall & Cargo on West Quay
	_build_harbor_awning(Vector3(-29.8, 0.25, 18.2), 8.0, Color("#2E6BA8"), Color("#EFE4CE"))
	_add_crate_barrel_cluster(Vector3(-27.2, 0.25, 14.6), 16.0)
	_add_crate_barrel_cluster(Vector3(-33.4, 0.25, 21.8), -22.0)
	_add_wooden_pole_lantern(Vector3(-25.4, 0.25, 13.8), true)
	_add_wooden_pole_lantern(Vector3(-32.2, 0.25, 23.6), false)
	_place_glb(GLB_BARREL_FLOWERS, "WestQuayFlowers_0", Vector3(-28.4, 0.25, 15.2), 20.0, 1.0, _props_root, false)

	# UNIQUE Route A 16-Blade Chunky Timber Waterwheel at (-25.4, 2.55, 11.2)
	_build_route_a_16blade_waterwheel(Vector3(-25.4, 2.55, 11.2), 10.0)


func _build_route_a_16blade_waterwheel(center_pos: Vector3, yaw_deg: float) -> void:
	# Support stone axle pier & elevated timber water flume pouring onto upper wheel paddles
	var wb := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	_add_box_local(_st_masonry, Vector3(1.8, 3.6, 1.5), center_pos + wb * Vector3(-1.3, -1.2, -1.2), yaw_deg, Color("#968875"))
	_add_box_local(_st_wood, Vector3(3.4, 0.42, 1.25), center_pos + wb * Vector3(-2.0, 2.65, -0.45), yaw_deg, Color("#6A4224"))
	_add_box_local(_st_wood, Vector3(3.4, 0.26, 0.14), center_pos + wb * Vector3(-2.0, 2.95, 0.14), yaw_deg, Color("#4D2E18"))
	_add_box_local(_st_wood, Vector3(3.4, 0.26, 0.14), center_pos + wb * Vector3(-2.0, 2.95, -1.04), yaw_deg, Color("#4D2E18"))

	waterwheel_pivot = Node3D.new()
	waterwheel_pivot.name = "UniqueRouteA16BladeWaterwheel"
	waterwheel_pivot.position = center_pos
	waterwheel_pivot.rotation_degrees.y = yaw_deg
	_west_quay_root.add_child(waterwheel_pivot)
	prop_collider_specs.append({"id": "WestWaterwheelAndPier", "tier": "0m", "shape": "box", "pos": center_pos + Vector3(-0.3, 0.0, -0.3), "size": Vector3(5.6, 5.4, 2.8), "yaw": yaw_deg})

	var st := _begin_st()
	var col_oak := Color("#6E4526")
	var col_rim := Color("#885832")
	var col_paddle := Color("#55351C")
	var col_iron := Color("#353438")

	# Heavy central axle & iron collar
	_add_box(st, Vector3(0.75, 0.75, 1.95), Vector3(0.0, 0.0, -0.15), 0.0, col_iron)
	_add_box(st, Vector3(1.05, 1.05, 1.38), Vector3(0.0, 0.0, 0.0), 0.0, col_oak)

	# 16 Radial Spokes + 16 Rim Arcs + 16 Water-Catching Bucket Paddles
	var outer_r := 2.62
	var inner_r := 2.02
	var blades := 16
	for bi in range(blades):
		var ang := float(bi) / float(blades) * TAU
		var br := Basis(Vector3.BACK, ang)
		# Dual parallel radial spokes
		for dz_v in [-0.46, 0.46]:
			var dz: float = float(dz_v)
			_add_box_basis(st, Vector3(0.16, outer_r - 0.35, 0.18), br * Vector3(0.0, (outer_r + 0.35) * 0.5, dz), br, col_oak)
			# Outer curved rim arc segment + inner rim ring segment
			var rim_ang := ang + PI / float(blades)
			var rb := Basis(Vector3.BACK, rim_ang)
			_add_box_basis(st, Vector3(1.08, 0.26, 0.22), rb * Vector3(0.0, outer_r, dz), rb, col_rim)
			_add_box_basis(st, Vector3(0.86, 0.22, 0.20), rb * Vector3(0.0, inner_r, dz), rb, col_oak)
		# Chunky wooden bucket paddle tilted slightly to scoop channel water
		var pad_b := br * Basis(Vector3.BACK, deg_to_rad(18.0))
		_add_box_basis(st, Vector3(0.16, 0.64, 1.18), br * Vector3(0.0, outer_r - 0.16, 0.0), pad_b, col_paddle)
		_add_box_basis(st, Vector3(0.22, 0.14, 1.24), br * Vector3(0.04, outer_r + 0.12, 0.0), pad_b, col_rim)

	_commit_st(st, "RouteA16BladeWaterwheelMesh", waterwheel_pivot, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_DYNAMIC)
	asset_load_status["waterwheel"] = {"type": "route_a_16blade_timber", "count": 1, "pos": [center_pos.x, center_pos.y, center_pos.z]}

	# Churning splash mist around lower wheel paddles dipping into water
	for si in range(6):
		var sx := center_pos.x + lerpf(-1.8, 1.8, float(si) / 5.0)
		var sz := center_pos.z + 0.4 + sin(float(si) * 1.1) * 0.55
		_add_mist_quad(Vector3(sx, 0.08, sz), Vector2(1.4, 0.9), -78.0, 0.0, Color("#DCF7FA"))


# ---------------------------------------------------------------------------
# 3. Low Single-Arch Stone Harbor Bridge (X = -24.2 .. -12.2, Z = 16.5)
# ---------------------------------------------------------------------------
func _build_arch_0m_bridge() -> void:
	var p0 := Vector3(-24.2, 0.25, 16.5)
	var p1 := Vector3(-12.2, 0.25, 16.5)
	var col_stone := Color("#B8AA94")
	var col_trim := Color("#D0C3AC")
	var col_dark := Color("#8B7E6B")
	var width_m := 3.4
	var segs := 13

	_add_box(_st_harbor_stone, Vector3(2.4, 1.8, width_m + 0.5), p0 - Vector3(0.4, 0.55, 0.0), 0.0, col_dark)
	_add_box(_st_harbor_stone, Vector3(2.4, 1.8, width_m + 0.5), p1 + Vector3(0.4, -0.55, 0.0), 0.0, col_dark)

	for si in range(segs):
		var t := (float(si) + 0.5) / float(segs)
		var ang := t * PI
		var ax := lerpf(p0.x, p1.x, t)
		var ay := 0.28 + sin(ang) * 1.48
		var seg_l := (p1.x - p0.x) / float(segs) + 0.12
		var pitch := rad_to_deg(atan2(cos(ang) * 1.48 * PI, p1.x - p0.x))
		var sb := Basis(Vector3.FORWARD, deg_to_rad(-pitch))

		_add_box_basis(_st_harbor_stone, Vector3(seg_l, 0.52, width_m), Vector3(ax, ay, p0.z), sb, col_stone)
		for sz_v in [-1.0, 1.0]:
			var sz: float = float(sz_v) * (width_m * 0.5 - 0.16)
			_add_box_basis(_st_masonry, Vector3(seg_l, 0.68, 0.30), Vector3(ax, ay + 0.54, p0.z + sz), sb, col_stone)
			_add_box_basis(_st_masonry, Vector3(seg_l + 0.04, 0.14, 0.38), Vector3(ax, ay + 0.92, p0.z + sz), sb, col_trim)
			if si % 3 == 0:
				_add_box(_st_masonry, Vector3(0.36, 1.02, 0.42), Vector3(ax, ay + 0.68, p0.z + sz), 0.0, col_trim)

	# 4 End Stone Lantern Posts anchoring both sides of Arch_0m
	for ex_v in [p0.x + 0.3, p1.x - 0.3]:
		var ex: float = float(ex_v)
		for ez_v in [-1.0, 1.0]:
			var ez: float = p0.z + float(ez_v) * (width_m * 0.5 - 0.16)
			_add_box(_st_masonry, Vector3(0.56, 1.25, 0.56), Vector3(ex, 0.90, ez), 0.0, col_trim)
			_add_iron_lantern(Vector3(ex, 1.52, ez), 1.4, ex > -15.0 and ez > 16.5)
			prop_collider_specs.append({"id": "Arch0mPost_%.1f_%.1f" % [ex, ez], "tier": "0m", "shape": "box", "pos": Vector3(ex, 1.45, ez), "size": Vector3(0.60, 2.70, 0.60), "yaw": 0.0})


# ---------------------------------------------------------------------------
# 4. East Cobblestone Quay, Sea-Wall Stairs, Route B Warehouses & Market Stalls
# ---------------------------------------------------------------------------
func _build_east_quay_warehouses_and_stalls() -> void:
	var col_quay := Color("#AA9B85")
	var col_trim := Color("#C4B69E")

	# East Quay Stone Platform (X in [-12.5..+13.0], Z in [10.0..23.6], Y_top=+0.25m)
	_add_box(_st_harbor_stone, Vector3(25.5, 1.5, 13.6), Vector3(0.25, -0.50, 16.8), 0.0, col_quay)
	_add_box(_st_masonry, Vector3(25.5, 0.30, 0.56), Vector3(0.25, 0.22, 23.4), 0.0, col_trim)
	_add_box(_st_masonry, Vector3(0.56, 0.30, 13.6), Vector3(-12.2, 0.22, 16.8), 0.0, col_trim)
	_add_box(_st_masonry, Vector3(0.56, 0.30, 13.6), Vector3(12.7, 0.22, 16.8), 0.0, col_trim)

	# Two Recessed Sea-Wall Stone Stair Landings descending down into 0m harbor water!
	for sx_v in [-5.5, 2.8]:
		var sx: float = float(sx_v)
		for sti in range(4):
			var sy := 0.12 - float(sti) * 0.16
			var sz := 23.4 + float(sti) * 0.44
			_add_box(_st_harbor_stone, Vector3(3.0, 0.42, 0.52), Vector3(sx, sy, sz), 0.0, col_trim if sti % 2 == 0 else col_quay)
		_add_box(_st_masonry, Vector3(0.46, 0.92, 1.8), Vector3(sx - 1.65, 0.18, 24.0), 0.0, col_trim)
		_add_box(_st_masonry, Vector3(0.46, 0.92, 1.8), Vector3(sx + 1.65, 0.18, 24.0), 0.0, col_trim)

	# Mooring Pilings & Timber Dock Jetty Aprons along East Seawall
	for px_v in [-11.5, -8.5, -2.5, 0.2, 5.8, 9.2, 12.2]:
		var px: float = float(px_v)
		_add_box(_st_wood, Vector3(0.36, 1.28, 0.36), Vector3(px, 0.44, 23.7), 0.0, Color("#563820"))
		prop_collider_specs.append({"id": "EastPiling_%.1f" % px, "tier": "0m", "shape": "box", "pos": Vector3(px, 0.55, 23.7), "size": Vector3(0.42, 1.35, 0.42), "yaw": 0.0})
	_add_box(_st_wood, Vector3(2.8, 0.22, 2.2), Vector3(-1.2, 0.08, 24.6), 0.0, Color("#7A4F2C"))
	_add_box(_st_wood, Vector3(0.24, 0.95, 0.24), Vector3(-2.3, 0.42, 25.4), 0.0, Color("#54361F"))
	_add_box(_st_wood, Vector3(0.24, 0.95, 0.24), Vector3(-0.1, 0.42, 25.4), 0.0, Color("#54361F"))

	# Route B Harbor Warehouses (yaw_offset = -90.0 so red-signed storefront/gable faces harbor waterfront!)
	var rb_wh := STAGE3_ROUTE_B_DIR.path_join("b_harbor_warehouse_delit_vox.glb")
	if ResourceLoader.exists(rb_wh):
		var wh_a := PlazaBuilderScript.load_glb_node(rb_wh)
		if wh_a != null:
			wh_a.name = "EastQuayWarehouseA"
			wh_a.position = Vector3(-1.4, 0.25, 13.8)
			wh_a.rotation_degrees.y = 0.0 + float(STAGE3_YAW_OFFSETS.get("harbor_warehouse", 0.0))
			_east_quay_root.add_child(wh_a)
			PlazaBuilderScript.prepare_route_b_instance(wh_a)
			PlazaBuilderScript.normalize_instance_to_height_and_ground(wh_a, 5.6)
		var wh_b := PlazaBuilderScript.load_glb_node(rb_wh)
		if wh_b != null:
			wh_b.name = "EastQuayWarehouseB"
			wh_b.position = Vector3(6.2, 0.25, 13.6)
			wh_b.rotation_degrees.y = 6.0 + float(STAGE3_YAW_OFFSETS.get("harbor_warehouse", 0.0))
			_east_quay_root.add_child(wh_b)
			PlazaBuilderScript.prepare_route_b_instance(wh_b)
			PlazaBuilderScript.normalize_instance_to_height_and_ground(wh_b, 5.4)
		asset_load_status["harbor_warehouse"] = {"path": rb_wh, "used_fallback": false}
	else:
		_add_box(_st_masonry, Vector3(5.5, 4.2, 4.4), Vector3(-2.0, 2.3, 14.2), 0.0, Color("#B2A48E"))
		asset_load_status["harbor_warehouse"] = {"path": "custom_warehouse", "used_fallback": true}

	# Cozy East Quay Corner Shop (leaves X <= -8.6 open for 0m -> +12.5m grounded stair!)
	var h_shop := STAGE25_ROUTE_B_DIR.path_join("b_house_05_delit_vox.glb")
	if ResourceLoader.exists(h_shop):
		var hs := PlazaBuilderScript.load_glb_node(h_shop)
		if hs != null:
			hs.name = "EastQuayCornerShop"
			hs.position = Vector3(-6.4, 0.25, 13.8)
			hs.rotation_degrees.y = 18.0
			_east_quay_root.add_child(hs)
			PlazaBuilderScript.prepare_route_b_instance(hs)
			PlazaBuilderScript.normalize_instance_to_height_and_ground(hs, 4.6)

	# 2 Vibrant Harbor Market Stalls + Rich Cargo Crates, Barrels, Flower Barrels & Lanterns
	_build_harbor_awning(Vector3(-1.4, 0.25, 18.4), -6.0, Color("#C6382B"), Color("#EFE4CE"))
	_build_harbor_awning(Vector3(9.4, 0.25, 17.8), 10.0, Color("#2E8668"), Color("#EFE4CE"))
	var cargo_spots: Array[Vector3] = [
		Vector3(-9.8, 0.25, 19.6), Vector3(-4.2, 0.25, 20.6), Vector3(1.8, 0.25, 19.8),
		Vector3(6.8, 0.25, 20.8), Vector3(11.4, 0.25, 11.4), Vector3(10.8, 0.25, 21.2),
		Vector3(-8.4, 0.25, 22.6), Vector3(0.4, 0.25, 22.6), Vector3(7.6, 0.25, 22.4),
	]
	for ci in range(cargo_spots.size()):
		_add_crate_barrel_cluster(cargo_spots[ci], float(ci) * 23.0)
		if ci % 3 == 0:
			_place_glb(GLB_BARREL_FLOWERS, "EastQuayFlowers_%d" % ci, cargo_spots[ci] + Vector3(0.95, 0.0, -0.3), float(ci) * 35.0, 0.95, _props_root, false)

	var east_lamps: Array[Vector3] = [
		Vector3(-11.2, 0.25, 21.8), Vector3(-4.2, 0.25, 22.8),
		Vector3(4.2, 0.25, 22.6), Vector3(11.6, 0.25, 22.2),
	]
	for li in range(east_lamps.size()):
		_add_wooden_pole_lantern(east_lamps[li], li == 1)


# ---------------------------------------------------------------------------
# 5. 3 Detailed Moored Wooden Sailboats (Tapered Bows, Raked Sails, Rigging, Cargo)
# ---------------------------------------------------------------------------
func _build_detailed_sailboats() -> void:
	_build_detailed_sailboat(Vector3(-20.4, -0.25, 22.8), 24.0, Color("#2C7D72"))
	_build_detailed_sailboat(Vector3(-1.6, -0.25, 27.2), -18.0, Color("#B83E30"))
	_build_detailed_sailboat(Vector3(8.8, -0.25, 26.8), 26.0, Color("#356CA2"))


func _build_detailed_sailboat(pos: Vector3, yaw_deg: float, trim_col: Color) -> void:
	prop_collider_specs.append({"id": "HarborSailboat_%d_%d" % [roundi(pos.x), roundi(pos.z)], "tier": "0m", "shape": "box", "pos": pos + Vector3(0.0, 1.4, -0.4), "size": Vector3(2.4, 3.0, 6.8), "yaw": yaw_deg})
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var col_hull := Color("#6E4427")
	var col_keel := Color("#4B2E18")
	var col_deck := Color("#9E6C42")
	var col_sail := Color("#F2E8D2")

	# Sculpted multi-step tapered bow prow + main hull + raised stern quarterdeck + gunwale rails
	_add_box_local(_st_wood, Vector3(2.2, 0.88, 4.4), pos + b * Vector3(0.0, 0.36, 0.3), yaw_deg, col_hull)
	_add_box_local(_st_wood, Vector3(1.65, 0.80, 1.25), pos + b * Vector3(0.0, 0.42, -2.3), yaw_deg, col_hull)
	_add_box_local(_st_wood, Vector3(1.10, 0.72, 1.05), pos + b * Vector3(0.0, 0.48, -3.2), yaw_deg, col_hull)
	_add_box_local(_st_wood, Vector3(0.55, 0.62, 0.85), pos + b * Vector3(0.0, 0.54, -3.95), yaw_deg, col_keel)
	_add_box_local(_st_wood, Vector3(1.85, 0.22, 4.4), pos + b * Vector3(0.0, 0.84, 0.2), yaw_deg, col_deck)
	_add_box_local(_st_wood, Vector3(1.85, 0.62, 1.45), pos + b * Vector3(0.0, 1.12, 1.75), yaw_deg, col_hull)
	_add_box_local(_st_wood, Vector3(0.16, 0.82, 0.45), pos + b * Vector3(0.0, 0.25, 2.75), yaw_deg, col_keel)
	for sx_v in [-1.02, 1.02]:
		var sx: float = float(sx_v)
		_add_box_local(_st_wood, Vector3(0.14, 0.34, 4.5), pos + b * Vector3(sx, 0.96, 0.3), yaw_deg, trim_col)

	# Tall Mast, Yardarm, Bowsprit, Billowing Tapered Sail & Rope Rigging Stays!
	_add_box_local(_st_wood, Vector3(0.22, 5.2, 0.22), pos + b * Vector3(0.0, 3.2, -0.2), yaw_deg, col_keel)
	_add_box_local(_st_wood, Vector3(3.1, 0.16, 0.16), pos + b * Vector3(0.0, 4.9, -0.35), yaw_deg + 4.0, col_keel)
	_add_box_local(_st_wood, Vector3(2.9, 0.14, 0.14), pos + b * Vector3(0.0, 2.2, -0.35), yaw_deg, col_keel)
	_add_box_local(_st_wood, Vector3(0.14, 0.14, 2.2), pos + b * Vector3(0.0, 1.02, -4.1), yaw_deg - 10.0, col_keel)
	_add_timber_diagonal_strut(pos + b * Vector3(0.0, 5.4, -0.2), pos + b * Vector3(0.0, 1.1, -4.1), 0.05, Color("#C6B292"))
	_add_timber_diagonal_strut(pos + b * Vector3(0.0, 5.4, -0.2), pos + b * Vector3(0.0, 1.4, 2.1), 0.05, Color("#C6B292"))

	for si in range(5):
		var sy := 2.45 + float(si) * 0.56
		var sw := lerpf(2.85, 2.05, float(si) / 4.0)
		var sz_bulge := -0.44 - sin(float(si + 1) / 6.0 * PI) * 0.38
		_add_box_local(_st_wood, Vector3(sw, 0.52, 0.10), pos + b * Vector3(0.0, sy, sz_bulge), yaw_deg + 5.0, trim_col if si == 0 else col_sail)

	# Onboard barrel, crate & bow warm lantern
	_add_box_local(_st_wood, Vector3(0.48, 0.58, 0.48), pos + b * Vector3(0.45, 1.16, 0.55), yaw_deg + 14.0, Color("#7A5030"))
	_add_box_local(_st_wood, Vector3(0.50, 0.42, 0.46), pos + b * Vector3(-0.42, 1.08, 0.65), yaw_deg - 10.0, Color("#96643C"))
	_add_iron_lantern(pos + b * Vector3(0.0, 1.42, 2.1), 1.1, false)


# ---------------------------------------------------------------------------
# 6. Soft-Feathered Waterfall Basin (X=15.2) & ~4.3m Dry Bare-Rock Gap to Elevator (X=23.0)
# ---------------------------------------------------------------------------
func _build_waterfall_basin_and_dry_gap() -> void:
	var wf_x := 15.2
	var wf_z := 7.8

	# Sculpted flanking dark-amber wet cliff shoulders softening rectangular waterfall edges
	var col_wet := Color("#6E4C36")
	var col_dry := Color("#BC7E3E")
	var col_dry_lit := Color("#D89C56")
	_add_box(_st_cliff, Vector3(1.8, 17.5, 2.6), Vector3(wf_x - 1.9, 8.6, wf_z + 0.6), 14.0, col_wet)
	_add_box(_st_cliff, Vector3(1.8, 16.0, 2.6), Vector3(wf_x + 2.0, 7.8, wf_z + 0.7), -12.0, col_wet)

	# Alpha-feathered soft side-veil mist strips hugging waterfall chute & breaking straight box edge!
	for side_v in [-1.0, 1.0]:
		var side: float = float(side_v)
		for yi in range(4):
			var my := 3.2 + float(yi) * 4.8
			_add_mist_quad(Vector3(wf_x + side * 1.45, my, wf_z + 1.35), Vector2(2.4, 5.6), -12.0, side * 18.0, Color("#E6FAFC"))
	# Rising sunlit mist wisps along mid-ledge splash (Y=13.5) & 0m plunge basin (strictly R<=3.7m -> X<=18.9!)
	for mi in range(14):
		var ang := float(mi) / 14.0 * TAU
		var rad := 1.2 + float(mi % 3) * 0.95
		var mx := wf_x + cos(ang) * rad
		var mz := wf_z + 2.0 + sin(ang) * (rad * 0.72)
		_add_mist_quad(Vector3(mx, 0.20 + float(mi % 3) * 0.16, mz), Vector2(2.8, 2.4), -76.0, rad_to_deg(ang), Color("#F0FCFD"))
		if mi % 2 == 0:
			_add_mist_quad(Vector3(mx * 0.55 + wf_x * 0.45, 1.1 + float(mi % 3) * 0.48, mz), Vector2(2.6, 2.0), 0.0, rad_to_deg(ang) * 0.5, Color("#E8FAFC"))

	for lmi in range(4):
		var lx := wf_x + lerpf(-1.0, 1.0, float(lmi) / 3.0)
		_add_mist_quad(Vector3(lx, 12.75, wf_z + 0.55), Vector2(1.05, 0.85), -30.0, float(lmi) * 14.0, Color("#D8F5F8"))

	# Sculpted sandstone boulder outcrops softening cliff shoulders on both sides of waterfall & harbor bank
	_add_box(_st_cliff, Vector3(3.4, 7.8, 3.2), Vector3(wf_x - 3.6, 4.0, wf_z + 1.2), 24.0, col_dry)
	_add_box(_st_cliff, Vector3(2.8, 5.2, 2.8), Vector3(wf_x - 5.2, 2.6, wf_z + 2.0), -18.0, col_wet)
	_add_box(_st_cliff, Vector3(3.0, 9.6, 2.8), Vector3(wf_x + 3.2, 5.2, wf_z + 0.8), -22.0, col_dry_lit)

	# Soft alpha-feathered Mist Particle Plume (NO white square pixel blocks!)
	var quad := QuadMesh.new()
	quad.size = Vector2(1.5, 1.5)
	var mist_fx := CPUParticles3D.new()
	mist_fx.name = "WaterfallSoftMistPlume"
	mist_fx.position = Vector3(wf_x, 0.85, wf_z + 2.1)
	mist_fx.amount = 18
	mist_fx.lifetime = 1.15
	mist_fx.preprocess = 0.9
	mist_fx.mesh = quad
	mist_fx.material_override = _mist_mat
	mist_fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist_fx.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist_fx.emission_box_extents = Vector3(2.0, 0.35, 1.0)
	mist_fx.direction = Vector3(0.0, 1.0, 0.35)
	mist_fx.spread = 42.0
	mist_fx.gravity = Vector3(0.0, -1.8, 0.0)
	mist_fx.initial_velocity_min = 1.2
	mist_fx.initial_velocity_max = 2.4
	_waterfall_basin_root.add_child(mist_fx)

	# STRICT ~4.3m Dry Bare-Rock Cliff Ridge (X = 17.5..21.3) + Dry Stone Plinth grounding Elevator (23.0, 0.0, 9.8)!
	_add_box(_st_cliff, Vector3(4.2, 23.8, 5.8), Vector3(19.6, 11.4, 5.2), 0.0, col_dry_lit)
	_add_box(_st_cliff, Vector3(4.4, 6.2, 5.2), Vector3(19.6, 2.4, 7.0), 4.0, col_dry)
	_add_box(_st_cliff, Vector3(2.8, 4.6, 3.0), Vector3(19.2, 1.8, 6.2), 18.0, col_dry_lit)
	_add_box(_st_cliff, Vector3(2.4, 3.4, 2.8), Vector3(12.2, 1.4, 7.4), -16.0, col_wet)
	_add_box(_st_cliff, Vector3(6.8, 2.0, 7.2), Vector3(23.2, 0.1, 10.2), 0.0, col_dry)
	_add_box(_st_masonry, Vector3(4.6, 1.6, 4.4), Vector3(23.0, 0.45, 9.8), 0.0, Color("#A49682"))
	_add_crate_barrel_cluster(Vector3(4.6, 0.25, 18.4), -18.0)


# ---------------------------------------------------------------------------
# 7. Lively 0m Harbor Villagers & Dockworkers (Zero Fallback)
# ---------------------------------------------------------------------------
func _build_harbor_villagers() -> void:
	var cast_spots: Array[Dictionary] = [
		{"prefix": "villager_01", "pos": Vector3(-28.4, 0.25, 15.8), "yaw": 35.0},
		{"prefix": "villager_03", "pos": Vector3(-25.8, 0.25, 16.5), "yaw": 85.0},
		{"prefix": "villager_06", "pos": Vector3(-18.2, 1.65, 15.25), "yaw": -85.0},
		{"prefix": "villager_02", "pos": Vector3(-4.2,  0.25, 19.2), "yaw": 12.0},
		{"prefix": "villager_05", "pos": Vector3(-0.2,  0.25, 17.8), "yaw": -35.0},
		{"prefix": "villager_07", "pos": Vector3(3.4,   0.25, 20.4), "yaw": 160.0},
		{"prefix": "villager_04", "pos": Vector3(8.2,   0.25, 18.8), "yaw": -25.0},
		{"prefix": "villager_08", "pos": Vector3(-8.4,  0.25, 19.0), "yaw": 48.0},
	]
	var vlogs: Array[Dictionary] = []
	for ci in range(cast_spots.size()):
		var cs := cast_spots[ci]
		var glb_path := _find_villager_glb(str(cs["prefix"]))
		if glb_path.is_empty():
			vlogs.append({"slot": ci + 1, "prefix": str(cs["prefix"]), "fallback_used": true})
			continue
		var inst := PlazaBuilderScript.load_glb_node(glb_path)
		if inst != null:
			inst.name = "HarborVillager_%d" % ci
			inst.position = cs["pos"] as Vector3
			inst.rotation_degrees.y = float(cs["yaw"])
			_villagers_root.add_child(inst)
			PlazaBuilderScript.prepare_route_b_instance(inst)
			PlazaBuilderScript.normalize_instance_to_height_and_ground(inst, 1.34)
			VoxelTownBuilderScript.apply_voxel_material_standards(inst, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			vlogs.append({"slot": ci + 1, "prefix": str(cs["prefix"]), "path": glb_path, "fallback_used": false})
	asset_load_status["harbor_villagers"] = vlogs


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
# 8. Dedicated Wide Seamless 3C Harbor Panorama (-195..+30 deg)
# ---------------------------------------------------------------------------
func _build_harbor_panorama() -> void:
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

	var st := _begin_st()
	var center := Vector3(-6.0, 0.0, -4.0)
	var p_rad := 225.0
	var y_bot := -52.0
	var y_top := 185.0
	var a_start := deg_to_rad(-195.0)
	var a_end := deg_to_rad(30.0)
	var segs := 36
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

	_pano_harbor = MeshInstance3D.new()
	_pano_harbor.name = "HorizonPanorama_Harbor"
	_pano_harbor.mesh = st.commit()
	_pano_harbor.material_override = mat
	_pano_harbor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pano_harbor.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_pano_harbor.visible = false
	_horizon_root.add_child(_pano_harbor)


# ---------------------------------------------------------------------------
# Shared Architectural Helpers (CW Winding + Linear Vertex Colors!)
# ---------------------------------------------------------------------------
func _build_harbor_awning(pos: Vector3, yaw_deg: float, col_a: Color, col_b: Color) -> void:
	var st_aw := _begin_st()
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var col_post := Color("#5A3B22")
	for px_v in [-1.55, 1.55]:
		var px: float = float(px_v)
		for pz_v in [-1.1, 1.1]:
			var pz: float = float(pz_v)
			_add_box_local(st_aw, Vector3(0.16, 2.38, 0.16), pos + b * Vector3(px, 1.19, pz), yaw_deg, col_post)
	for si in range(6):
		var sx := lerpf(-1.45, 1.45, float(si) / 5.0)
		var sc := col_a if si % 2 == 0 else col_b
		_add_box_local(st_aw, Vector3(0.58, 0.18, 2.55), pos + b * Vector3(sx, 2.40, 0.0), yaw_deg, sc)
	_add_box_local(st_aw, Vector3(2.9, 0.74, 1.15), pos + b * Vector3(0.0, 0.37, 0.0), yaw_deg, Color("#8D5F38"))
	var aw_mi := _commit_st(st_aw, "HarborAwning_%d_%d" % [roundi(pos.x), roundi(pos.z)], _props_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	prop_collider_specs.append({"id": "HarborAwning_%d_%d" % [roundi(pos.x), roundi(pos.z)], "tier": "0m", "shape": "box", "pos": pos + Vector3(0.0, 1.15, 0.0), "size": Vector3(3.15, 2.3, 1.45), "yaw": yaw_deg, "occluder_meshes": [aw_mi]})


func _add_crate_barrel_cluster(pos: Vector3, yaw_deg: float) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	_add_box_local(_st_wood, Vector3(0.56, 0.70, 0.56), pos + Vector3(0.0, 0.35, 0.0), yaw_deg, Color("#7A5030"))
	_add_box_local(_st_wood, Vector3(0.60, 0.10, 0.60), pos + Vector3(0.0, 0.54, 0.0), yaw_deg, Color("#3E342E"))
	_add_box_local(_st_wood, Vector3(0.54, 0.46, 0.50), pos + b * Vector3(0.64, 0.23, 0.12), yaw_deg + 14.0, Color("#96643C"))
	_add_box_local(_st_wood, Vector3(0.46, 0.38, 0.42), pos + b * Vector3(-0.56, 0.19, 0.18), yaw_deg - 12.0, Color("#D8C6A2"))
	prop_collider_specs.append({"id": "HarborCargo_%d_%d" % [roundi(pos.x * 10.0), roundi(pos.z * 10.0)], "tier": "0m", "shape": "box", "pos": pos + Vector3(0.0, 0.36, 0.0), "size": Vector3(1.55, 0.74, 0.86), "yaw": yaw_deg})


func _add_iron_lantern(base_pos: Vector3, energy: float, spawn_light: bool) -> void:
	_add_box(_st_wood, Vector3(0.10, 1.05, 0.10), base_pos + Vector3(0.0, 0.52, 0.0), 0.0, Color("#24262E"))
	_add_box(_st_wood, Vector3(0.30, 0.08, 0.30), base_pos + Vector3(0.0, 1.06, 0.0), 0.0, Color("#24262E"))
	_add_box(_st_wood, Vector3(0.32, 0.08, 0.32), base_pos + Vector3(0.0, 1.38, 0.0), 0.0, Color("#24262E"))
	_add_box(_st_flame_outer, Vector3(0.20, 0.24, 0.20), base_pos + Vector3(0.0, 1.22, 0.0), 0.0, Color("#FFA834"))
	_add_box(_st_flame_core, Vector3(0.12, 0.16, 0.12), base_pos + Vector3(0.0, 1.22, 0.0), 0.0, Color("#FFF4B8"))
	if spawn_light:
		var omni := OmniLight3D.new()
		omni.position = base_pos + Vector3(0.0, 1.24, 0.0)
		omni.light_color = Color("#FFAA3C")
		omni.light_energy = energy
		omni.omni_range = 6.5
		omni.omni_attenuation = 1.4
		omni.shadow_enabled = false
		omni.distance_fade_enabled = true
		omni.distance_fade_begin = 32.0
		omni.distance_fade_length = 12.0
		_props_root.add_child(omni)


func _add_wooden_pole_lantern(base_pos: Vector3, spawn_light: bool) -> void:
	prop_collider_specs.append({"id": "HarborLamp_%d_%d" % [roundi(base_pos.x * 10.0), roundi(base_pos.z * 10.0)], "tier": "0m", "shape": "cylinder", "radius": 0.20, "height": 2.5, "pos": base_pos + Vector3(0.0, 1.25, 0.0), "yaw": 0.0})
	_add_box(_st_wood, Vector3(0.16, 2.45, 0.16), base_pos + Vector3(0.0, 1.22, 0.0), 0.0, Color("#4D321E"))
	_add_box(_st_wood, Vector3(0.54, 0.12, 0.14), base_pos + Vector3(0.20, 2.40, 0.0), 0.0, Color("#4D321E"))
	_add_box(_st_flame_outer, Vector3(0.22, 0.28, 0.22), base_pos + Vector3(0.36, 2.18, 0.0), 0.0, Color("#FFA834"))
	_add_box(_st_flame_core, Vector3(0.13, 0.18, 0.13), base_pos + Vector3(0.36, 2.18, 0.0), 0.0, Color("#FFF4B8"))
	if spawn_light:
		var omni := OmniLight3D.new()
		omni.position = base_pos + Vector3(0.36, 2.18, 0.0)
		omni.light_color = Color("#FFAA3C")
		omni.light_energy = 1.55
		omni.omni_range = 6.8
		omni.omni_attenuation = 1.4
		omni.shadow_enabled = false
		omni.distance_fade_enabled = true
		omni.distance_fade_begin = 32.0
		omni.distance_fade_length = 12.0
		_props_root.add_child(omni)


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


func _add_mist_quad(center: Vector3, sz: Vector2, pitch_deg: float, yaw_deg: float, col: Color) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg)) * Basis(Vector3.RIGHT, deg_to_rad(pitch_deg))
	var hx := sz.x * 0.5
	var hy := sz.y * 0.5
	var p0 := center + b * Vector3(-hx, -hy, 0.0)
	var p1 := center + b * Vector3(hx, -hy, 0.0)
	var p2 := center + b * Vector3(hx, hy, 0.0)
	var p3 := center + b * Vector3(-hx, hy, 0.0)
	var n := b * Vector3.BACK
	var lcol := col.srgb_to_linear()

	_st_mist.set_color(lcol)
	_st_mist.set_normal(n)
	_st_mist.set_uv(Vector2(0.0, 1.0))
	_st_mist.add_vertex(p0)
	_st_mist.set_uv(Vector2(1.0, 0.0))
	_st_mist.add_vertex(p2)
	_st_mist.set_uv(Vector2(1.0, 1.0))
	_st_mist.add_vertex(p1)

	_st_mist.set_uv(Vector2(0.0, 1.0))
	_st_mist.add_vertex(p0)
	_st_mist.set_uv(Vector2(0.0, 0.0))
	_st_mist.add_vertex(p3)
	_st_mist.set_uv(Vector2(1.0, 0.0))
	_st_mist.add_vertex(p2)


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
	st.set_color(col.srgb_to_linear())
	st.set_normal(n)
	st.add_vertex(p0)
	st.add_vertex(p2)
	st.add_vertex(p1)
	st.add_vertex(p0)
	st.add_vertex(p3)
	st.add_vertex(p2)
