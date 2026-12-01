extends Node3D
class_name C2WhiteboxBuilder

## Round 20 Stage 2 C2 4-Tier Canyon Mountain Town Builder
## Coordinate convention (looking from South +Z toward Main Cliff -Z):
##   Left = West (-X), Right = East (+X), Front = South (+Z), Back = North (-Z), Up = +Y
## Tiers:
##   0m: West Wheat Canyon & Harbor Basin, Giant Waterwheel Mill (West), Small Arch Bridge, East Quay, 3 Boats
##   +12m: 4-Arch Stone Viaduct Bridge -> Mid-Cliff Gatehouse + Zigzag Stairs + +12.5m Boardwalk + Stilted Houses
##   +12..24m East Wing: Main Waterfall (X=+15.2) | 4.9m Clear Rock Gap | Unique Wooden Elevator Tower (X=+23.2)
##   +24m: Semicircular Fortress Main Plaza, Windbell Fountain, Focus Assets (Route A <-> B), Market Tents & Lamps
##   +34m..+46m: Secondary Small Chapel (X=+10.8, +34m) & Primary Giant Windmill (X=+2.5, +46m, 16m blades, fixed gallery bells)

const VoxelTownBuilderScript := preload("res://scripts/voxel_r11/voxel_town_builder.gd")
const VoxelProceduralRigScript := preload("res://scripts/voxel_r11/voxel_procedural_rig.gd")

const GLB_WATERWHEEL := "res://assets/voxel_r11/props/waterwheel_vox.glb"
const GLB_FOUNTAIN := "res://assets/voxel_r11/buildings/fountain_vox.glb"
const GLB_CHAPEL := "res://assets/voxel_r11/buildings/windbell_chapel_vox.glb"
const GLB_PINE := "res://assets/voxel_r11/props/pine_tree_vox.glb"
const GLB_WHEAT := "res://assets/voxel_r11/props/wheat_field_vox.glb"
const GLB_WAGON := "res://assets/voxel_r11/props/merchant_wagon_vox.glb"
const GLB_STALL_BLUE := "res://assets/voxel_r11/props/market_stall_blue_vox.glb"
const GLB_LAMP := "res://assets/voxel_r11/props/street_lamp_vox.glb"
const GLB_BENCH := "res://assets/voxel_r11/props/bench_vox.glb"
const GLB_BARREL_FLOWERS := "res://assets/voxel_r11/props/barrel_flowers_vox.glb"
const GLB_TAVERN_TABLE := "res://assets/voxel_r11/props/tavern_table_set_vox.glb"
const GLB_BANNER_ARCH := "res://assets/voxel_r11/props/banner_arch_vox.glb"
const GLB_TAVERN_INN := "res://assets/voxel_r11/buildings/tavern_inn_vox.glb"
const GLB_WEST_HOUSE := "res://assets/voxel_r11/buildings/west_house_vox.glb"
const GLB_HERBALIST := "res://assets/voxel_r11/buildings/herbalist_shop_vox.glb"
const GLB_BG_COTTAGE := "res://assets/voxel_r11/buildings/bg_cottage_vox.glb"
const GLB_TOWNHOUSE := "res://assets/voxel_r11/buildings/townhouse_tall_vox.glb"
const GLB_GRANARY := "res://assets/voxel_r11/buildings/granary_mill_vox.glb"

const FOCUS_ROUTE_A := {
	"house": "res://assets/voxel_r11/buildings/bakery_vox.glb",
	"stall": "res://assets/voxel_r11/props/market_stall_amber_vox.glb",
	"tree": "res://assets/voxel_r11/props/oak_tree_vox.glb",
}

const FOCUS_ROUTE_B := {
	"house": "res://assets/round20_stage2/route_b/b_house_vox.glb",
	"stall": "res://assets/round20_stage2/route_b/b_stall_vox.glb",
	"tree": "res://assets/round20_stage2/route_b/b_tree_vox.glb",
}

const CHAR_CAST_R19 := {
	"aren": "res://assets/voxel_r11/chars/voxel_aren_rigged.glb",
	"lina": "res://assets/voxel_r11/chars/voxel_lina.glb",
	"mia": "res://assets/voxel_r11/chars/voxel_mia.glb",
}

const CHAR_CAST_CHIBI := {
	"aren": "res://assets/round20_stage2/chars_chibi/voxel_aren_chibi_rigged.glb",
	"lina": "res://assets/round20_stage2/chars_chibi/voxel_lina_chibi.glb",
	"mia": "res://assets/round20_stage2/chars_chibi/voxel_mia_chibi.glb",
}

const FOCUS_HOUSE_POS := Vector3(-9.4, 24.0, -7.2)
const FOCUS_HOUSE_YAW := 22.0
const FOCUS_STALL_POS := Vector3(-7.2, 24.0, 0.8)
const FOCUS_STALL_YAW := 38.0
const FOCUS_TREE_POS := Vector3(-5.2, 24.0, -9.2)
const FOCUS_TREE_YAW := 15.0

const WATERFALL_CENTER_X := 15.2
const WATERFALL_WIDTH_M := 3.4
const WATERFALL_Z := 5.2
const ELEVATOR_CENTER_X := 23.2
const ELEVATOR_WIDTH_M := 2.8
const ELEVATOR_Z := 6.5

var detail_mode: bool = false
var ab_route: String = "A"
var use_chibi_cast: bool = false

var windmill_blades_pivot: Node3D = null
var waterwheel_pivot: Node3D = null
var waterwheel_axis: Vector3 = Vector3.RIGHT
var backdrop_node: Node3D = null
var lamp_lights: Array[OmniLight3D] = []
var cast_actors: Dictionary = {}
var landmark_meta: Dictionary = {}
var ab_load_status: Dictionary = {}
var chibi_load_status: Dictionary = {}

var _shared_root: Node3D = null
var _whitebox_root: Node3D = null
var _ceiling_root: Node3D = null
var _focus_a_root: Node3D = null
var _focus_b_root: Node3D = null
var _cast_root: Node3D = null

var _proc_mat: Material = null
var _water_mat: Material = null
var _emissive_win_mat: StandardMaterial3D = null
var _focus_a_nodes: Dictionary = {}
var _focus_b_nodes: Dictionary = {}
var _focus_b_loaded_keys: Dictionary = {}
var _lamps_enabled: bool = false

var _st_static: SurfaceTool = null
var _st_water: SurfaceTool = null
var _st_windows: SurfaceTool = null


func _ready() -> void:
	pass


func build_town() -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()

	lamp_lights.clear()
	cast_actors.clear()
	_focus_a_nodes.clear()
	_focus_b_nodes.clear()
	_focus_b_loaded_keys.clear()
	ab_load_status.clear()
	chibi_load_status.clear()
	windmill_blades_pivot = null
	waterwheel_pivot = null

	_proc_mat = VoxelTownBuilderScript.get_shared_procedural_vc_material()
	_water_mat = _build_water_material()
	_emissive_win_mat = _build_emissive_window_material()

	_shared_root = _make_child_node("SharedTownStructure", self)
	_whitebox_root = _make_child_node("WhiteboxDetails", self)
	_ceiling_root = _make_child_node("CeilingDetails", self)
	_focus_a_root = _make_child_node("FocusRouteA", self)
	_focus_b_root = _make_child_node("FocusRouteB", self)
	_cast_root = _make_child_node("PlazaCast", self)
	backdrop_node = _make_child_node("BackdropMountainsAndClouds", self)

	_st_static = SurfaceTool.new()
	_st_static.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st_water = SurfaceTool.new()
	_st_water.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st_windows = SurfaceTool.new()
	_st_windows.begin(Mesh.PRIMITIVE_TRIANGLES)

	_build_canyon_river_and_west_wheat_cliffs()
	_build_harbor_0m_mill_bridge_quay_and_boats()
	_build_viaduct_12m_and_mid_cliff_city()
	_build_main_cliff_waterfall_and_elevator()
	_build_plaza_24m_and_summit_landmarks()

	_commit_surface_tool(_st_static, "SharedTownStaticMesh", _shared_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	_commit_surface_tool(_st_water, "CanyonRiverAndWaterfallMesh", _shared_root, _water_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)
	_commit_surface_tool(_st_windows, "WarmEmissiveWindowsMesh", _shared_root, _emissive_win_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)

	_build_backdrop_mountains_and_clouds()
	_build_whitebox_specific_details()
	_build_ceiling_specific_details()
	_build_focus_assets()
	_record_landmark_meta()

	set_detail_mode(false)
	set_ab_route("A")
	set_lamps_enabled(false)
	mount_chibi_or_r19_cast(false)


func set_detail_mode(is_ceiling: bool) -> void:
	detail_mode = is_ceiling
	if _whitebox_root != null:
		_whitebox_root.visible = not is_ceiling
	if _ceiling_root != null:
		_ceiling_root.visible = is_ceiling
	_refresh_focus_visibility()
	_refresh_lamp_lights()


func set_ab_route(route: String) -> void:
	var norm := route.strip_edges().to_upper()
	if norm == "B":
		ab_route = "B"
	elif norm == "HYBRID":
		ab_route = "HYBRID"
	else:
		ab_route = "A"
	if ab_route == "B" or ab_route == "HYBRID":
		_ensure_route_b_loaded()
	_refresh_focus_visibility()


func set_lamps_enabled(enabled: bool) -> void:
	_lamps_enabled = enabled
	_refresh_lamp_lights()


func set_backdrop_visible(vis: bool) -> void:
	if backdrop_node != null:
		backdrop_node.visible = vis


func set_cast_visible(vis: bool) -> void:
	if _cast_root != null:
		_cast_root.visible = vis


func mount_chibi_or_r19_cast(use_chibi: bool) -> void:
	use_chibi_cast = use_chibi
	if _cast_root == null:
		return
	for ch in _cast_root.get_children():
		_cast_root.remove_child(ch)
		ch.queue_free()
	cast_actors.clear()
	chibi_load_status.clear()

	var actor_specs := [
		{"id": "aren", "pos": Vector3(-2.6, 24.0, 2.2), "yaw_deg": 24.0},
		{"id": "lina", "pos": Vector3(-4.2, 24.0, 1.5), "yaw_deg": 18.0},
		{"id": "mia", "pos": Vector3(-1.1, 24.0, 1.8), "yaw_deg": -15.0},
	]
	for spec_v in actor_specs:
		var spec := spec_v as Dictionary
		var aid := str(spec["id"])
		var target_path := str(CHAR_CAST_CHIBI[aid]) if use_chibi else str(CHAR_CAST_R19[aid])
		var fallback_path := str(CHAR_CAST_R19[aid])
		var loaded_path := target_path
		var model := load_glb_node(target_path)
		var used_fallback := false
		if model == null:
			push_warning("[C2WhiteboxBuilder] Missing character GLB (%s), falling back to %s" % [target_path, fallback_path])
			model = load_glb_node(fallback_path)
			loaded_path = fallback_path
			used_fallback = true
		chibi_load_status[aid] = {
			"requested_chibi": use_chibi,
			"loaded_path": loaded_path,
			"fallback_used": used_fallback,
		}
		if model == null:
			continue

		var holder := Node3D.new()
		holder.name = "PlazaActor_" + aid
		holder.position = spec["pos"] as Vector3
		holder.rotation_degrees.y = float(spec["yaw_deg"])
		_cast_root.add_child(holder)

		holder.add_child(model)
		VoxelTownBuilderScript.apply_voxel_material_standards(model, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		_set_gi_mode_recursive(model, GeometryInstance3D.GI_MODE_DYNAMIC)
		_snap_node_min_y_to_zero(model)
		_stop_animation_players(model)

		var rig := VoxelProceduralRigScript.new()
		rig.name = "VoxelProceduralRig"
		model.add_child(rig)
		var rmeta := load_rig_meta(loaded_path)
		rig.setup(model, rmeta)
		rig.reset_foot_locks(holder.global_position)
		rig.set_motion_state("idle")
		rig.update_rig(0.016, holder.global_position, holder.rotation.y)

		cast_actors[aid] = {
			"id": aid,
			"holder": holder,
			"model": model,
			"rig": rig,
			"is_chibi": use_chibi and not used_fallback,
			"path": loaded_path,
		}


func update_animations(dt: float) -> void:
	if windmill_blades_pivot != null and is_instance_valid(windmill_blades_pivot):
		windmill_blades_pivot.rotate_z(deg_to_rad(-34.0) * dt)
	if waterwheel_pivot != null and is_instance_valid(waterwheel_pivot):
		waterwheel_pivot.rotate_object_local(waterwheel_axis, deg_to_rad(38.0) * dt)


# ---------------------------------------------------------------------------
# Static GLB & Geometry Helpers (shared with capture_r20_stage2.gd)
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
						sm.roughness = maxf(sm.roughness, 0.76)
						sm.metallic = minf(sm.metallic, 0.12)
						mi.set_surface_override_material(si, sm)
		for ch in cur.get_children():
			stack.append(ch)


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


# ---------------------------------------------------------------------------
# 1. Canyon River & West Stepped Golden Wheat Cliffs (X in [-58, -14])
# ---------------------------------------------------------------------------
func _build_canyon_river_and_west_wheat_cliffs() -> void:
	var col_river_bed := Color("#3E4C4A")
	var col_rock_a := Color("#C98F4B")
	var col_rock_b := Color("#D8A562")
	var col_rock_dark := Color("#9B6B38")
	var col_grass := Color("#6E9E42")
	var col_wheat_a := Color("#E5B842")
	var col_wheat_b := Color("#D6A232")
	var col_road := Color("#B8A488")

	# Deep river gorge bed beneath canyon & harbor basin
	_add_box(_st_static, Vector3(92.0, 0.6, 98.0), Vector3(-16.0, -1.7, -4.0), 0.0, col_river_bed)

	# Continuous canyon river & harbor basin water surface at Y = -0.25m
	var wcol := Color("#1E7B8C")
	_add_box(_st_water, Vector3(24.0, 0.08, 62.0), Vector3(-23.0, -0.25, -24.0), 0.0, wcol)
	_add_box(_st_water, Vector3(68.0, 0.08, 40.0), Vector3(-4.0, -0.25, 22.0), 0.0, wcol)

	# West Cliff retaining rock wall along X = -34.0 .. -58.0 rising from Y=-1.4m to Y=+12.0m
	_add_box(_st_static, Vector3(26.0, 13.4, 72.0), Vector3(-47.0, 5.3, -10.0), 0.0, col_rock_a)
	for ci in range(18):
		var cz := -42.0 + float(ci) * 4.0
		var w_var := 1.4 + float((ci * 7) % 3) * 0.45
		var h_var := 12.2 + float((ci * 5) % 4) * 0.6
		var rcol := col_rock_b if (ci % 2 == 0) else col_rock_dark
		_add_box(_st_static, Vector3(w_var, h_var, 3.6), Vector3(-33.6 + float(ci % 3) * 0.35, h_var * 0.5 - 1.4, cz), 0.0, rcol)

	# West Bridge Approach Road at Y = +12.0m (Z in [-7.6, -2.4])
	_add_box(_st_static, Vector3(26.0, 0.36, 5.4), Vector3(-46.5, 11.88, -5.0), 0.0, col_road)
	# Bridgehead stone arch portal on West Bank (X = -34.0, Y = +12.0m)
	_add_box(_st_static, Vector3(1.8, 3.8, 1.1), Vector3(-34.2, 13.9, -7.2), 0.0, Color("#A49582"))
	_add_box(_st_static, Vector3(1.8, 3.8, 1.1), Vector3(-34.2, 13.9, -2.8), 0.0, Color("#A49582"))
	_add_box(_st_static, Vector3(2.0, 1.3, 6.2), Vector3(-34.2, 16.3, -5.0), 0.0, Color("#B8A894"))

	# Stepped Golden Wheat Terraces North & South of West Bridge Road (4 rising terraces)
	var tiers := [
		{"x": -39.5, "w": 11.0, "y": 12.0},
		{"x": -46.5, "w": 9.0,  "y": 14.5},
		{"x": -53.0, "w": 8.0,  "y": 17.0},
		{"x": -59.5, "w": 9.0,  "y": 19.6},
	]
	for ti in range(tiers.size()):
		var td := tiers[ti] as Dictionary
		var tx := float(td["x"])
		var tw := float(td["w"])
		var ty := float(td["y"])
		for side_z in [-1.0, 1.0]:
			var z_span := 30.0 if side_z < 0.0 else 16.0
			var z_cen := -24.5 if side_z < 0.0 else 6.5
			_add_box(_st_static, Vector3(tw, ty - 11.5 + 1.0, z_span), Vector3(tx, (ty + 11.5) * 0.5 - 0.5, z_cen), 0.0, col_rock_a)
			_add_box(_st_static, Vector3(tw + 0.2, 0.35, z_span + 0.2), Vector3(tx, ty - 0.15, z_cen), 0.0, col_grass)
			var strip_col := col_wheat_a if (ti % 2 == 0) else col_wheat_b
			_add_box(_st_static, Vector3(tw * 0.72, 0.58, z_span * 0.86), Vector3(tx, ty + 0.29, z_cen), 0.0, strip_col)

	# West Lower Slope Grass Shoulder along canyon bend
	_add_box(_st_static, Vector3(10.0, 1.2, 18.0), Vector3(-36.5, 0.2, -32.0), 0.0, col_grass)


# ---------------------------------------------------------------------------
# 2. 0m Harbor Basin: West Waterwheel Mill, Small Stone Bridge, East Quay, 3 Boats
# ---------------------------------------------------------------------------
func _build_harbor_0m_mill_bridge_quay_and_boats() -> void:
	var col_stone := Color("#B2A490")
	var col_paver := Color("#C9B79C")
	var col_wall := Color("#E5D8C0")
	var col_timber := Color("#6E482C")
	var col_roof := Color("#B84D38")

	# West Quay Platform (Y = 0.0m, X in [-42, -25.2], Z in [+7.5, +28.0])
	_add_box(_st_static, Vector3(17.5, 1.6, 20.5), Vector3(-33.8, -0.8, 17.8), 0.0, col_stone)
	_add_box(_st_static, Vector3(17.7, 0.14, 20.7), Vector3(-33.8, 0.01, 17.8), 0.0, col_paver)
	# Timber quay pilings along West bank edge
	for pz in [9.0, 13.0, 20.0, 24.5]:
		_add_box(_st_static, Vector3(0.45, 1.4, 0.45), Vector3(-25.1, -0.2, pz), 0.0, col_timber)

	# Unique Giant Waterwheel Mill House on LEFT of Wheel (X in [-36.0, -26.8], Z in [+8.5, +15.0])
	_build_architectural_house(_st_static, _st_windows, Vector3(-31.2, 0.0, 11.8), 5.6, 4.4, 5.2, 0.0, col_wall, col_roof, col_timber)
	_build_architectural_house(_st_static, _st_windows, Vector3(-36.4, 0.0, 13.5), 4.6, 5.0, 5.4, 8.0, col_wall, col_roof, col_timber)
	_build_architectural_house(_st_static, _st_windows, Vector3(-36.2, 0.0, 22.0), 5.2, 4.2, 4.8, 12.0, col_wall, col_roof, col_timber)
	# Blue-striped riverside stall & crates on West quay
	_add_box(_st_static, Vector3(3.2, 1.1, 2.0), Vector3(-30.5, 0.55, 18.2), 0.0, col_timber)
	_add_box(_st_static, Vector3(3.5, 0.25, 2.3), Vector3(-30.5, 2.35, 18.2), 0.0, Color("#3E78A8"))
	_add_box(_st_static, Vector3(3.2, 0.25, 2.3), Vector3(-30.5, 2.42, 18.2), 0.0, Color("#EFE8D8"))

	# Single Giant Waterwheel RIGHT of Millhouse overhanging water at (-25.3, 2.4, 11.8)
	_build_giant_waterwheel(Vector3(-25.3, 2.45, 11.8))

	# Single-Arch Small Stone Footbridge spanning West (-23.8, 16.8) -> East (-12.5, 16.8)
	_build_curved_footbridge(Vector3(-23.8, 0.0, 16.8), Vector3(-12.5, 0.0, 16.8), 3.1, 1.75)

	# East Main Harbor Quay along cliff southern toe (Y = 0.0m, X in [-12.5, +12.0], Z in [+10.5, +23.5])
	_add_box(_st_static, Vector3(24.6, 1.6, 13.0), Vector3(-0.2, -0.8, 17.0), 0.0, col_stone)
	_add_box(_st_static, Vector3(24.8, 0.14, 13.2), Vector3(-0.2, 0.01, 17.0), 0.0, col_paver)
	# Harbor landing steps dipping down to water along South edge of East Quay
	for sx in [-4.5, 2.5]:
		for step_i in range(4):
			_add_box(_st_static, Vector3(2.8, 0.24, 0.55), Vector3(sx, -0.12 - float(step_i) * 0.18, 23.6 + float(step_i) * 0.45), 0.0, col_stone)
	# Waterfront Shops / Warehouses on East Quay (2~3 lively dockside buildings)
	_build_architectural_house(_st_static, _st_windows, Vector3(-6.2, 0.0, 14.5), 4.6, 3.8, 4.2, -4.0, col_wall, col_roof, col_timber)
	_build_architectural_house(_st_static, _st_windows, Vector3(1.2, 0.0, 15.8), 4.8, 4.0, 4.4, 4.0, col_wall, col_roof, col_timber)
	_build_architectural_house(_st_static, _st_windows, Vector3(6.6, 0.0, 16.6), 4.4, 3.8, 4.2, -6.0, col_wall, col_roof, col_timber)
	# Red-cream striped waterfront awning stall & barrels
	_add_box(_st_static, Vector3(2.8, 1.0, 1.8), Vector3(-3.0, 0.5, 19.6), 0.0, col_timber)
	_add_box(_st_static, Vector3(3.1, 0.24, 2.1), Vector3(-3.0, 2.15, 19.6), 0.0, Color("#CC4A36"))
	for cr_p in [Vector3(-9.5, 0.4, 20.5), Vector3(4.5, 0.4, 21.0), Vector3(9.2, 0.4, 20.5), Vector3(-1.5, 0.35, 21.8)]:
		_add_box(_st_static, Vector3(0.85, 0.8, 0.85), cr_p, 14.0, Color("#8E613A"))
		_add_box(_st_static, Vector3(0.65, 0.65, 0.65), cr_p + Vector3(0.75, -0.05, 0.25), -20.0, Color("#A87748"))

	# 3 Moored Wooden Sailboats (Left off small bridge/West bank, Center off East steps, Right off East quay corner)
	_build_wooden_sailboat(Vector3(-19.5, -0.25, 22.8), 18.0)
	_build_wooden_sailboat(Vector3(-2.5, -0.25, 26.2), -12.0)
	_build_wooden_sailboat(Vector3(7.5, -0.25, 27.0), 8.0)


# ---------------------------------------------------------------------------
# 3. +12m 4-Arch Stone Viaduct Bridge & +8~18m Mid-Cliff City
# ---------------------------------------------------------------------------
func _build_viaduct_12m_and_mid_cliff_city() -> void:
	var col_bridge := Color("#ACA090")
	var col_bridge_trim := Color("#C9BDAA")
	var col_roof := Color("#B84D38")
	var col_wall := Color("#E5D8C0")
	var col_timber := Color("#6E482C")

	# 4-Arch Stone Viaduct: X = -34.0 .. -11.0 (span = 23.0m), Y_deck = +12.0m, Z = -5.0, width = 5.2m
	var x_start := -34.0
	var x_end := -11.0
	var num_arches := 4
	var span_each := (x_end - x_start) / float(num_arches) # 5.75m
	var deck_y := 12.0
	var deck_w := 5.2

	# Continuous bridge roadway deck & stone parapets
	_add_box(_st_static, Vector3(x_end - x_start + 1.0, 0.72, deck_w), Vector3((x_start + x_end) * 0.5, deck_y - 0.36, -5.0), 0.0, col_bridge)
	_add_box(_st_static, Vector3(x_end - x_start + 1.0, 0.14, deck_w + 0.3), Vector3((x_start + x_end) * 0.5, deck_y - 0.02, -5.0), 0.0, col_bridge_trim)
	for side_z in [-deck_w * 0.5 + 0.22, deck_w * 0.5 - 0.22]:
		_add_box(_st_static, Vector3(x_end - x_start, 0.95, 0.42), Vector3((x_start + x_end) * 0.5, deck_y + 0.48, -5.0 + side_z), 0.0, col_bridge_trim)

	# 5 Tall Tapered Stone Piers descending to riverbed Y = -1.6m + True Semicircular Arch Rings
	for pi in range(num_arches + 1):
		var px := x_start + float(pi) * span_each
		_add_box(_st_static, Vector3(1.45, 13.6, deck_w + 0.25), Vector3(px, 5.2, -5.0), 0.0, col_bridge)
		_add_box(_st_static, Vector3(1.85, 2.2, deck_w + 0.65), Vector3(px, -0.3, -5.0), 0.0, Color("#8E8274"))
		# Pier parapet pilasters + lantern posts above deck
		for side_z in [-deck_w * 0.5 + 0.18, deck_w * 0.5 - 0.18]:
			_add_box(_st_static, Vector3(0.75, 1.35, 0.68), Vector3(px, deck_y + 0.68, -5.0 + side_z), 0.0, col_bridge_trim)
			if pi == 1 or pi == 3:
				_add_box(_st_static, Vector3(0.14, 1.6, 0.14), Vector3(px, deck_y + 2.0, -5.0 + side_z), 0.0, col_timber)
				_add_box(_st_windows, Vector3(0.28, 0.36, 0.28), Vector3(px, deck_y + 2.8, -5.0 + side_z), 0.0, Color("#FFD26E"))

	for ai in range(num_arches):
		var ax0 := x_start + float(ai) * span_each + 0.72
		var ax1 := x_start + float(ai + 1) * span_each - 0.72
		var acx := (ax0 + ax1) * 0.5
		var ar := (ax1 - ax0) * 0.5
		var spring_y := 8.8
		var segs := 8
		for si in range(segs):
			var t0 := float(si) / float(segs) * PI
			var t1 := float(si + 1) / float(segs) * PI
			var tm := (t0 + t1) * 0.5
			var vx := acx - cos(tm) * (ar - 0.2)
			var vy := spring_y + sin(tm) * ar
			var spandrel_h := maxf(0.45, (deck_y - 0.70) - vy)
			var seg_w := (ax1 - ax0) / float(segs) + 0.18
			_add_box(_st_static, Vector3(seg_w, spandrel_h, deck_w - 0.1), Vector3(vx, vy + spandrel_h * 0.5, -5.0), 0.0, col_bridge)

	# Mid-Cliff Red-Roofed Stone Arch Gatehouse at right end of bridge (X = -10.5, Y = +12.0m, roof = +17.5m << +24m!)
	var gh_x := -10.2
	_add_box(_st_static, Vector3(3.6, 4.2, 1.5), Vector3(gh_x, 14.1, -7.2), 0.0, col_bridge)
	_add_box(_st_static, Vector3(3.6, 4.2, 1.5), Vector3(gh_x, 14.1, -2.8), 0.0, col_bridge)
	_add_box(_st_static, Vector3(3.8, 1.4, 5.9), Vector3(gh_x, 16.5, -5.0), 0.0, col_bridge_trim)
	_build_gable_roof(_st_static, Vector3(gh_x, 17.2, -5.0), 4.4, 1.6, 6.2, 90.0, col_roof)

	# Left Mid-Cliff Zigzag Stone Staircase: Gatehouse (+12.0m) -> Mid Landing (+6.0m) -> 0m East Quay
	_build_stone_stair_flight(Vector3(-9.2, 12.0, -2.0), Vector3(-7.6, 6.0, 5.0), 2.4, 12, col_bridge, col_bridge_trim)
	_add_box(_st_static, Vector3(3.6, 6.2, 3.6), Vector3(-7.8, 3.0, 5.8), 0.0, col_bridge)
	_build_stone_stair_flight(Vector3(-7.6, 6.0, 7.2), Vector3(-7.6, 0.0, 12.4), 2.4, 12, col_bridge, col_bridge_trim)
	# Upper Stair Flight: Gatehouse flank (+12.0m) -> +24m West Plaza Terrace
	_build_stone_stair_flight(Vector3(-10.4, 12.0, -7.2), Vector3(-11.0, 24.0, -14.2), 2.4, 20, col_bridge, col_bridge_trim)

	# Left Mid-Cliff Carved Half-Timber Houses flanking zigzag stairs
	_build_architectural_house(_st_static, _st_windows, Vector3(-10.8, 6.0, 0.5), 3.6, 3.2, 3.4, 12.0, col_wall, col_roof, col_timber)
	_build_architectural_house(_st_static, _st_windows, Vector3(-4.2, 12.6, 4.8), 3.8, 3.4, 3.6, -8.0, col_wall, col_roof, col_timber)
	_build_architectural_house(_st_static, _st_windows, Vector3(-1.5, 14.2, 3.6), 3.4, 3.2, 3.2, 6.0, col_wall, col_roof, col_timber)

	# Center Cantilevered Wooden Cliffside Boardwalk (Y = +12.5m) + Diagonal Timber Struts + Laundry Clotheslines
	var bw_y := 12.5
	var bw_segments := [
		{"p0": Vector2(-6.5, 8.6), "p1": Vector2(0.0, 9.5)},
		{"p0": Vector2(0.0, 9.5),  "p1": Vector2(7.0, 9.6)},
		{"p0": Vector2(7.0, 9.6),  "p1": Vector2(12.2, 8.6)},
	]
	for seg_v in bw_segments:
		var seg := seg_v as Dictionary
		_build_wooden_boardwalk_segment(seg["p0"] as Vector2, seg["p1"] as Vector2, bw_y, 2.5)

	# Connected Elevator Mid-Level (+12.5m) Observation Deck integrated onto Elevator Tower front (X>=21.6 keeps waterfall gap 100% clear)
	_build_wooden_boardwalk_segment(Vector2(21.6, 10.3), Vector2(26.2, 10.3), 12.5, 4.4)
	# Overhead colorful laundry clotheslines across center boardwalk
	_build_clothesline(Vector3(-2.5, 15.6, 8.2), Vector3(5.8, 15.4, 9.8))
	_build_clothesline(Vector3(7.4, 15.6, 8.4), Vector3(11.6, 15.4, 8.4))
	# Carved Rock Cave Windows & Doors on Central Bare Rock Ridge (Y = +13.0m)
	for wx in [0.5, 3.6, 6.2]:
		_add_box(_st_static, Vector3(1.1, 1.9, 0.5), Vector3(wx, 13.8, 7.2), 0.0, col_timber)
		_add_box(_st_windows, Vector3(0.68, 1.0, 0.2), Vector3(wx, 14.1, 7.42), 0.0, Color("#FFD274"))

	# Right Mid-Cliff Stilted Houses (吊脚楼, X in [+8.2, +11.8], terminating strictly BEFORE waterfall X=+13.5!)
	_build_stilted_cliff_house(Vector3(9.4, 12.8, 6.6), 3.6, 3.2, 3.4, -8.0)
	_build_stilted_cliff_house(Vector3(10.6, 17.0, 5.2), 3.4, 3.0, 3.2, -12.0)


# ---------------------------------------------------------------------------
# 4. Main Sandstone Cliff Mass, Waterfall (X=+15.2) & Unique Elevator Tower (X=+23.2)
# ---------------------------------------------------------------------------
func _build_main_cliff_waterfall_and_elevator() -> void:
	var col_rock_a := Color("#D49B54")
	var col_rock_b := Color("#C28844")
	var col_rock_light := Color("#E2B16D")
	var col_rock_dark := Color("#9A6A34")
	var col_grass := Color("#6E9E42")
	var col_bridge := Color("#ACA090")
	var col_timber := Color("#6E482C")
	var col_roof := Color("#B84D38")

	# Core stepped Main Mountain Cliff Mass supporting +24m Plaza & +34/+46m Peaks
	_add_box(_st_static, Vector3(34.0, 25.2, 24.0), Vector3(6.0, 11.2, -6.5), 0.0, col_rock_b)
	_add_box(_st_static, Vector3(17.0, 25.2, 12.0), Vector3(17.5, 11.2, -2.0), 0.0, col_rock_a)

	# Sculpted Bare Sandstone Rock Ridge Buttresses along front South cliff face
	# All pillar tops stay strictly <= +23.2m so nothing ever pokes through the +24.0m plaza floor!
	var rock_pillars := [
		[-7.5, 11.2, 4.2, 23.6, 5.2, col_rock_a],
		[-3.2, 10.5, 3.8, 22.8, 6.8, col_rock_b],
		[1.4,  11.1, 4.4, 23.8, 6.8, col_rock_light], # Central bare rock ridge under fountain (top = 23.0m < 24m)
		[5.6,  11.0, 4.0, 23.6, 6.6, col_rock_a],
		[9.6,  10.8, 3.6, 22.8, 5.8, col_rock_dark],
		# Dry East cliff wall behind waterfall & elevator gap (X in [+18.0, +25.8], flush back behind Z=6.5)
		[19.2, 11.1, 3.8, 23.8, 5.2, col_rock_light], # Clear 4.9m dry rock ridge between waterfall & elevator!
		[23.5, 11.2, 4.4, 24.0, 4.2, col_rock_a],
		[25.6, 11.2, 3.2, 24.0, 9.0, col_rock_b],
	]
	for rp_v in rock_pillars:
		var rp := rp_v as Array
		_add_box(_st_static, Vector3(float(rp[2]), float(rp[3]), float(rp[4])), Vector3(float(rp[0]), float(rp[1]), float(rp[4]) * 0.5 + 0.4), 0.0, rp[5] as Color)

	# Dry rocky shore plinth on East side of plunge pool (supports Elevator Tower cleanly above water!)
	_add_box(_st_static, Vector3(7.0, 2.2, 7.6), Vector3(ELEVATOR_CENTER_X, 0.2, ELEVATOR_Z + 0.5), 0.0, col_rock_dark)
	_add_box(_st_static, Vector3(3.8, 1.8, 4.0), Vector3(ELEVATOR_CENTER_X, 0.9, ELEVATOR_Z), 0.0, col_bridge)

	# Single-Arch Stone Aqueduct Bridge at Cliff Top (+24.2m) feeding the Waterfall
	_add_box(_st_static, Vector3(7.5, 0.85, 3.4), Vector3(16.6, 24.1, 2.6), 0.0, col_bridge)
	_add_box(_st_static, Vector3(1.2, 2.6, 3.6), Vector3(13.0, 23.0, 2.6), 0.0, col_bridge)
	_add_box(_st_static, Vector3(1.2, 2.6, 3.6), Vector3(20.2, 23.0, 2.6), 0.0, col_bridge)
	# Aqueduct stream water channel flowing under arch toward waterfall lip
	_add_box(_st_water, Vector3(3.4, 0.16, 10.5), Vector3(WATERFALL_CENTER_X, 23.95, 0.2), 0.0, Color("#24899A"))
	_add_box(_st_static, Vector3(6.8, 0.5, 6.0), Vector3(16.0, 23.75, -2.5), 0.0, col_grass)

	# Main Peak Dynamic White-Foam Waterfall (X = +15.2, width = 3.4m, Z = +5.2, plunging +24m -> 0m!)
	var wf_cols := 14
	for wi in range(wf_cols):
		var frac := float(wi) / float(wf_cols - 1)
		var wx := WATERFALL_CENTER_X - WATERFALL_WIDTH_M * 0.5 + frac * WATERFALL_WIDTH_M
		var wz := WATERFALL_Z + sin(frac * PI) * 0.65 + (0.14 if wi % 2 == 0 else -0.06)
		var col_w := WATERFALL_WIDTH_M / float(wf_cols) + 0.08
		_add_box(_st_water, Vector3(col_w, 24.4, 0.42), Vector3(wx, 11.9, wz), 0.0, Color("#2D9DB0"))
	# White crest lip & plunge pool foam ring
	_add_box(_st_water, Vector3(WATERFALL_WIDTH_M + 0.4, 0.55, 0.9), Vector3(WATERFALL_CENTER_X, 23.85, WATERFALL_Z + 0.2), 0.0, Color("#C4F2F6"))
	_add_box(_st_water, Vector3(WATERFALL_WIDTH_M + 2.6, 0.24, 3.2), Vector3(WATERFALL_CENTER_X, -0.12, WATERFALL_Z + 1.2), 0.0, Color("#D8F8FC"))

	# Unique Wooden Cliffside Elevator Tower at X = +23.2 (4.9m clear rock gap East of Waterfall!)
	_build_cliff_elevator_tower(Vector3(ELEVATOR_CENTER_X, 0.0, ELEVATOR_Z), ELEVATOR_WIDTH_M, 24.0, col_timber, col_roof)


# ---------------------------------------------------------------------------
# 5. +24m Semicircular Fortress Plaza & +34m Chapel + +46m Giant Windmill
# ---------------------------------------------------------------------------
func _build_plaza_24m_and_summit_landmarks() -> void:
	var col_stone := Color("#B8AB98")
	var col_paver := Color("#D8C7AD")
	var col_parapet := Color("#C9BAA2")
	var col_grass := Color("#6E9E42")
	var col_wall := Color("#EAE0CC")
	var col_roof := Color("#B84D38")
	var col_timber := Color("#6E482C")

	# Broad +24m Semicircular Grey-Stone Plaza Deck (base + curved southern bastion apron)
	_add_box(_st_static, Vector3(31.0, 2.0, 24.0), Vector3(0.0, 23.0, -7.5), 0.0, col_stone)
	_add_box(_st_static, Vector3(30.4, 0.16, 23.4), Vector3(0.0, 24.0, -7.5), 0.0, col_paver)
	# Semicircular Southern Apron Extension (radius 13.6m centered at (0, 24, -2.0))
	var arc_segs := 16
	var arc_r := 13.4
	var arc_c := Vector2(0.0, -2.0)
	for si in range(arc_segs):
		var a0 := lerpf(0.05, PI - 0.05, float(si) / float(arc_segs))
		var a1 := lerpf(0.05, PI - 0.05, float(si + 1) / float(arc_segs))
		var am := (a0 + a1) * 0.5
		var p_m := arc_c + Vector2(cos(am), sin(am)) * (arc_r * 0.5)
		var yaw_d := rad_to_deg(am - PI * 0.5)
		var seg_w := 2.85
		# Wedge floor tile + curved southern parapet wall + coping
		_add_box(_st_static, Vector3(seg_w, 2.2, arc_r), Vector3(p_m.x, 22.9, p_m.y), -yaw_d, col_stone)
		_add_box(_st_static, Vector3(seg_w + 0.15, 0.16, arc_r), Vector3(p_m.x, 24.0, p_m.y), -yaw_d, col_paver)
		var rim := arc_c + Vector2(cos(am), sin(am)) * arc_r
		_add_box(_st_static, Vector3(seg_w + 0.15, 1.25, 0.62), Vector3(rim.x, 24.62, rim.y), -yaw_d, col_parapet)
		_add_box(_st_static, Vector3(seg_w + 0.25, 0.22, 0.80), Vector3(rim.x, 25.30, rim.y), -yaw_d, col_paver)
		if si % 2 == 0:
			_add_box(_st_static, Vector3(0.66, 1.55, 0.72), Vector3(rim.x, 24.80, rim.y), -yaw_d, col_stone)

	# West Scenic Overlook Spur at +24m strictly NORTH of bridge (Z in [-15.5, -8.5]) so +12m gatehouse roof is 100% clear!
	_add_box(_st_static, Vector3(4.5, 2.0, 7.0), Vector3(-16.5, 23.0, -12.0), 0.0, col_stone)
	_add_box(_st_static, Vector3(4.3, 0.16, 6.6), Vector3(-16.5, 24.0, -12.0), 0.0, col_grass)
	_add_box(_st_static, Vector3(3.4, 4.5, 6.0), Vector3(-15.6, 19.8, -12.0), 0.0, Color("#C28844"))
	_add_box(_st_static, Vector3(2.8, 6.2, 5.4), Vector3(-14.6, 15.0, -12.2), 0.0, Color("#9A6A34"))
	_add_box_basis(_st_static, Vector3(1.1, 4.8, 1.8), Vector3(-16.0, 19.8, -10.2), Basis(Vector3.BACK, deg_to_rad(-26.0)), col_stone)
	_add_box_basis(_st_static, Vector3(1.1, 4.8, 1.8), Vector3(-16.0, 19.8, -13.8), Basis(Vector3.BACK, deg_to_rad(-26.0)), col_stone)

	# +26m Raised Octagonal Plinth for Primary Giant Windmill (X = +2.5, Z = -18.5)
	_add_box(_st_static, Vector3(11.5, 2.2, 11.5), Vector3(2.5, 25.0, -18.5), 22.5, col_stone)
	_add_box(_st_static, Vector3(11.8, 0.2, 11.8), Vector3(2.5, 26.05, -18.5), 22.5, col_paver)

	# +46m Primary Giant Windmill Tower + Fixed Gallery + 8 Suspended Fixed Bells + 16m 4-Vane Rotor
	_build_giant_windmill_46m(Vector3(2.5, 26.0, -18.5))

	# +25.2m Terrace Base for Secondary Small Chapel (X = +10.8, Z = -14.8, height ~55% of Windmill!)
	_add_box(_st_static, Vector3(7.6, 1.4, 8.6), Vector3(10.8, 24.6, -14.8), 0.0, col_stone)


# ---------------------------------------------------------------------------
# 6. Whitebox vs Ceiling Detail Layering & Route A/B Focus Assets
# ---------------------------------------------------------------------------
func _build_whitebox_specific_details() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_win := SurfaceTool.new()
	st_win.begin(Mesh.PRIMITIVE_TRIANGLES)

	var col_wall := Color("#EAE0CC")
	var col_roof := Color("#B84D38")
	var col_timber := Color("#6E482C")
	var col_stone := Color("#B2A490")
	var col_water := Color("#3FB8C4")
	var col_leaf := Color("#4C8838")
	var col_pine := Color("#2F6434")

	# Whitebox Cottages Right of Chapel bridging smoothly toward the +24m Aqueduct Bridge
	_build_architectural_house(st, st_win, Vector3(17.8, 24.0, -10.5), 4.6, 4.0, 4.2, -14.0, col_wall, col_roof, col_timber)
	_build_architectural_house(st, st_win, Vector3(16.8, 24.0, -4.5), 4.2, 3.8, 4.0, 8.0, col_wall, col_roof, col_timber)

	# Whitebox Central Fountain at (0.0, 24.0, -0.8)
	_add_box(st, Vector3(4.2, 0.55, 4.2), Vector3(0.0, 24.28, -0.8), 0.0, col_stone)
	_add_box(st, Vector3(3.4, 0.14, 3.4), Vector3(0.0, 24.58, -0.8), 0.0, col_water)
	_add_box(st, Vector3(1.8, 1.3, 1.8), Vector3(0.0, 25.1, -0.8), 0.0, col_stone)
	_add_box(st, Vector3(2.2, 0.25, 2.2), Vector3(0.0, 25.8, -0.8), 0.0, col_stone)
	_add_box(st, Vector3(0.8, 1.1, 0.8), Vector3(0.0, 26.35, -0.8), 0.0, col_stone)

	# Whitebox Secondary Small Chapel (+34m) at (10.8, 25.2, -14.8)
	_build_architectural_house(st, st_win, Vector3(10.8, 25.2, -14.8), 5.2, 4.8, 6.8, -10.0, Color("#EFE9DC"), col_roof, col_timber)
	_add_box(st, Vector3(1.5, 2.2, 1.5), Vector3(10.8, 31.2, -12.6), -10.0, Color("#EFE9DC"))
	_build_gable_roof(st, Vector3(10.8, 32.3, -12.6), 1.8, 1.3, 1.8, -10.0, col_roof)
	_add_box(st, Vector3(0.18, 0.95, 0.18), Vector3(10.8, 33.8, -12.6), -10.0, Color("#D6A546"))
	_add_box(st, Vector3(0.62, 0.18, 0.18), Vector3(10.8, 34.0, -12.6), -10.0, Color("#D6A546"))

	# Whitebox Surrounding Plaza Shops (North/West/East rim)
	_build_architectural_house(st, st_win, Vector3(-4.2, 24.0, -14.8), 6.2, 4.4, 4.4, 4.0, col_wall, col_roof, col_timber)
	_build_architectural_house(st, st_win, Vector3(-11.8, 24.0, -12.8), 5.0, 4.2, 4.2, 18.0, col_wall, col_roof, col_timber)
	_build_architectural_house(st, st_win, Vector3(11.6, 24.0, -3.2), 4.6, 4.0, 5.0, -82.0, col_wall, col_roof, col_timber)

	# Whitebox Focus Slots (Bakery House, Amber Stall, Oak Tree)
	_build_architectural_house(st, st_win, FOCUS_HOUSE_POS, 4.7, 4.2, 3.4, FOCUS_HOUSE_YAW, col_wall, col_roof, col_timber)
	_build_market_tent(st, FOCUS_STALL_POS, 2.8, 2.5, FOCUS_STALL_YAW, Color("#E89B32"), Color("#FFF2D4"))
	_add_box(st, Vector3(0.55, 2.1, 0.55), FOCUS_TREE_POS + Vector3(0.0, 1.05, 0.0), 0.0, col_timber)
	_add_box(st, Vector3(2.8, 1.8, 2.6), FOCUS_TREE_POS + Vector3(0.0, 2.9, 0.0), 15.0, col_leaf)
	_add_box(st, Vector3(2.0, 1.2, 1.9), FOCUS_TREE_POS + Vector3(0.0, 4.0, 0.0), 32.0, col_leaf)

	# Whitebox Market Tents arranged on Plaza sides (keeping central entrance -> fountain -> windmill axis wide open!)
	_build_market_tent(st, Vector3(6.2, 24.0, 2.4), 3.0, 2.8, -28.0, Color("#338A5C"), Color("#F5EFE0"))
	_build_market_tent(st, Vector3(6.8, 24.0, -5.4), 2.9, 2.7, -75.0, Color("#D1493B"), Color("#F2C448"))
	_build_market_tent(st, Vector3(-0.6, 24.0, -8.2), 2.8, 2.6, 8.0, Color("#3B76B6"), Color("#F5EFE0"))
	_build_market_tent(st, Vector3(9.4, 24.0, 3.6), 2.7, 2.5, -42.0, Color("#C44E7C"), Color("#F4D47C"))

	# Whitebox Covered Merchant Wagons on +12m Viaduct Bridge (staggered along bridge edges for clean forward sightline)
	var wb_wagons := [
		Vector3(-24.8, 12.6, -5.7),
		Vector3(-19.0, 12.6, -4.3),
		Vector3(-14.0, 12.6, -5.6),
	]
	for wpos_v in wb_wagons:
		var wpos := wpos_v as Vector3
		_add_box(st, Vector3(2.8, 0.75, 1.55), wpos, 4.0, col_timber)
		_add_box(st, Vector3(2.5, 1.25, 1.48), wpos + Vector3(0.0, 0.9, 0.0), 4.0, Color("#EFE6D2"))

	# Whitebox Pine Trees strictly grounded on West Wheat Terraces & East Cliff Plateau (zero floating!)
	for px in [-52.0, -45.0, -38.0, -56.0]:
		for pz in [-34.0, -22.0, 10.0, 22.0]:
			var py := 17.0 if px < -50.0 else (14.5 if px < -43.0 else 12.0)
			_add_box(st, Vector3(0.42, 1.4, 0.42), Vector3(px, py + 0.7, pz), 0.0, col_timber)
			_add_box(st, Vector3(2.2, 2.0, 2.2), Vector3(px, py + 2.2, pz), 18.0, col_pine)
			_add_box(st, Vector3(1.5, 1.8, 1.5), Vector3(px, py + 3.6, pz), 40.0, col_pine)
	for ep_v in [Vector3(21.2, 23.6, -11.0), Vector3(23.2, 23.6, -6.0)]:
		var ep := ep_v as Vector3
		_add_box(st, Vector3(0.42, 1.4, 0.42), ep + Vector3(0.0, 0.7, 0.0), 0.0, col_timber)
		_add_box(st, Vector3(2.2, 2.0, 2.2), ep + Vector3(0.0, 2.2, 0.0), 18.0, col_pine)
		_add_box(st, Vector3(1.5, 1.8, 1.5), ep + Vector3(0.0, 3.6, 0.0), 40.0, col_pine)

	_commit_surface_tool(st, "WhiteboxPropsAndRoofs", _whitebox_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	_commit_surface_tool(st_win, "WhiteboxWindows", _whitebox_root, _emissive_win_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)


func _build_ceiling_specific_details() -> void:
	# 1. Secondary Small Chapel (+34m) using real 0.04m voxel chapel GLB
	_place_voxel_glb(GLB_CHAPEL, "CeilingSmallChapel", Vector3(10.8, 25.2, -14.8), -10.0, 1.12, _ceiling_root)

	# 2. Enlarged Multi-Tiered Windbell Fountain at Plaza Center
	_place_voxel_glb(GLB_FOUNTAIN, "CeilingCentralFountain", Vector3(0.0, 24.0, -0.8), 0.0, 1.38, _ceiling_root)

	# 3. High-Density Surrounding Plaza Half-Timber Shops & Cottages
	_place_voxel_glb(GLB_TAVERN_INN, "CeilingPlazaNorthInn", Vector3(-3.8, 24.0, -14.6), 4.0, 1.04, _ceiling_root)
	_place_voxel_glb(GLB_WEST_HOUSE, "CeilingPlazaNWShop", Vector3(-11.8, 24.0, -12.5), 24.0, 1.04, _ceiling_root)
	_place_voxel_glb(GLB_HERBALIST, "CeilingPlazaEastShop", Vector3(11.8, 24.0, -3.5), -82.0, 1.04, _ceiling_root)
	_place_voxel_glb(GLB_TOWNHOUSE, "CeilingPlazaNEHouse", Vector3(16.6, 24.0, -11.0), -25.0, 1.0, _ceiling_root)
	_place_voxel_glb(GLB_BG_COTTAGE, "CeilingPlazaAqueductCottage", Vector3(17.5, 24.0, -4.5), -15.0, 1.05, _ceiling_root)

	# 4. Colorful Voxel Tents + Market Stalls + Bridge Wagons + Harbor / Wheat GLBs (clear central plaza sightline!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_build_market_tent(st, Vector3(6.2, 24.0, 2.4), 3.0, 2.8, -28.0, Color("#338A5C"), Color("#F5EFE0"))
	_build_market_tent(st, Vector3(6.8, 24.0, -5.4), 2.9, 2.7, -75.0, Color("#D1493B"), Color("#F2C448"))
	_build_market_tent(st, Vector3(-0.6, 24.0, -8.2), 2.8, 2.6, 8.0, Color("#3B76B6"), Color("#F5EFE0"))
	_build_market_tent(st, Vector3(9.4, 24.0, 3.6), 2.7, 2.5, -42.0, Color("#C44E7C"), Color("#F4D47C"))

	# Dense Plaza Crates, Barrels, Planters & Festival Pennant Strings (preserving clear West-Center promenade)
	for cr_p in [
		Vector3(-7.8, 24.0, -0.4), Vector3(-8.4, 24.0, 2.2), Vector3(3.8, 24.0, 2.6),
		Vector3(4.8, 24.0, -3.8), Vector3(-4.8, 24.0, -6.2), Vector3(7.4, 24.0, -1.2),
	]:
		_add_box(st, Vector3(0.62, 0.56, 0.62), cr_p + Vector3(0.0, 0.28, 0.0), 16.0, Color("#8A5E36"))
		_add_box(st, Vector3(0.46, 0.52, 0.46), cr_p + Vector3(0.58, 0.26, 0.22), -12.0, Color("#A47444"))
	_build_clothesline(Vector3(-8.8, 27.6, -5.0), Vector3(-0.8, 27.4, -10.8))
	_build_clothesline(Vector3(6.2, 27.5, -10.2), Vector3(11.4, 27.6, -5.5))
	_commit_surface_tool(st, "CeilingTentsCratesAndPennants", _ceiling_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)

	_place_voxel_glb(GLB_STALL_BLUE, "CeilingStallBlue1", Vector3(4.8, 24.0, 5.2), -135.0, 1.0, _ceiling_root)
	_place_voxel_glb(GLB_STALL_BLUE, "CeilingStallBlue2", Vector3(-10.8, 24.0, -3.2), 75.0, 1.0, _ceiling_root)
	_place_voxel_glb(GLB_WAGON, "CeilingBridgeWagon1", Vector3(-24.8, 12.0, -5.7), 4.0, 1.0, _ceiling_root)
	_place_voxel_glb(GLB_WAGON, "CeilingBridgeWagon2", Vector3(-19.0, 12.0, -4.3), -4.0, 1.0, _ceiling_root)
	_place_voxel_glb(GLB_WAGON, "CeilingBridgeWagon3", Vector3(-14.0, 12.0, -5.6), 3.0, 1.0, _ceiling_root)
	_place_voxel_glb(GLB_GRANARY, "CeilingWestMillRearGranary", Vector3(-31.8, 0.0, 5.2), 12.0, 1.05, _ceiling_root)

	# Plaza Benches, Flower Barrels & Tavern Tables
	for bp in [
		[Vector3(-6.8, 24.0, 5.6), 24.0],
		[Vector3(3.6, 24.0, -2.0), -28.0],
		[Vector3(2.8, 24.0, -5.4), 170.0],
	]:
		_place_voxel_glb(GLB_BENCH, "CeilingPlazaBench", bp[0] as Vector3, float(bp[1]), 1.0, _ceiling_root)

	for fp in [
		Vector3(-6.8, 24.0, 3.8), Vector3(-5.2, 24.0, 6.4), Vector3(3.4, 24.0, 5.8),
		Vector3(-7.4, 24.0, -5.8), Vector3(8.5, 24.0, -7.0), Vector3(8.2, 24.0, 0.8),
	]:
		_place_voxel_glb(GLB_BARREL_FLOWERS, "CeilingFlowerBarrel", fp, 25.0, 1.05, _ceiling_root)

	_place_voxel_glb(GLB_TAVERN_TABLE, "CeilingPlazaTable1", Vector3(-7.0, 24.0, -10.5), 12.0, 1.0, _ceiling_root)
	_place_voxel_glb(GLB_TAVERN_TABLE, "CeilingPlazaTable2", Vector3(7.4, 24.0, -8.5), -20.0, 1.0, _ceiling_root)

	# West Wheat Field GLBs & Grounded Pines (Ceiling Detail, zero floating trees!)
	for wi in range(6):
		for wz in [-36.0, -28.0, -20.0, -12.0]:
			var wx := -39.0 - float(wi % 3) * 6.5
			var wy := 12.0 + float(wi % 3) * 2.5
			_place_voxel_glb(GLB_WHEAT, "CeilingWheat_%d_%d" % [wi, int(wz)], Vector3(wx, wy, wz), 0.0, 1.85, _ceiling_root, false)
	for px in [-52.0, -45.0, -38.0, -56.0]:
		for pz in [-34.0, -22.0, 10.0, 22.0]:
			var py := 17.0 if px < -50.0 else (14.5 if px < -43.0 else 12.0)
			_place_voxel_glb(GLB_PINE, "CeilingPine", Vector3(px, py, pz), px * 13.0, 1.25, _ceiling_root, false)
	for ep_v in [Vector3(21.2, 23.6, -11.0), Vector3(23.2, 23.6, -6.0)]:
		var ep := ep_v as Vector3
		_place_voxel_glb(GLB_PINE, "CeilingEastPine", ep, ep.x * 9.0, 1.25, _ceiling_root, false)

	# 16 Wrought-Iron Street Lamps with real warm-orange OmniLight3D (strictly clear of central camera sightlines)
	var lamp_spots: Array[Vector3] = [
		Vector3(-9.2, 24.0, 4.4), Vector3(-6.2, 24.0, 6.8), Vector3(3.4, 24.0, 6.8),
		Vector3(8.2, 24.0, 4.4), Vector3(-9.8, 24.0, -1.6), Vector3(-4.2, 24.0, -5.8),
		Vector3(4.5, 24.0, -5.8), Vector3(9.6, 24.0, -1.5), Vector3(-6.8, 24.0, -11.4),
		Vector3(5.6, 24.0, -12.2), Vector3(0.4, 26.0, -13.6), Vector3(5.4, 26.0, -13.6),
		Vector3(-24.0, 12.0, -7.2), Vector3(-15.5, 12.0, -2.8), Vector3(2.0, 12.5, 10.2),
		Vector3(23.2, 12.5, 10.4),
	]
	var lantern_mat := VoxelTownBuilderScript.get_shared_lantern_glow_material()
	for li in range(lamp_spots.size()):
		var lp := lamp_spots[li]
		var lamp_inst := _place_voxel_glb(GLB_LAMP, "CeilingStreetLamp_%d" % li, lp, 0.0, 1.0, _ceiling_root, false)
		if lamp_inst != null and lantern_mat != null:
			_apply_material_override_recursive(lamp_inst, lantern_mat)
		var omni := OmniLight3D.new()
		omni.name = "CeilingWarmLampLight_%d" % li
		omni.position = lp + Vector3(0.0, 2.35, 0.0)
		omni.light_color = Color("#FFA94D")
		omni.light_energy = 3.2
		omni.omni_range = 8.5
		omni.omni_attenuation = 1.65
		omni.shadow_enabled = false
		omni.visible = _lamps_enabled
		_ceiling_root.add_child(omni)
		lamp_lights.append(omni)

	# Fountain & Waterfall Plunge Splash Particles
	_build_water_splash_particles()


func _build_focus_assets() -> void:
	var focus_defs := {
		"house": {"pos": FOCUS_HOUSE_POS, "yaw": FOCUS_HOUSE_YAW, "target_h": 4.4},
		"stall": {"pos": FOCUS_STALL_POS, "yaw": FOCUS_STALL_YAW, "target_h": 2.5},
		"tree":  {"pos": FOCUS_TREE_POS,  "yaw": FOCUS_TREE_YAW,  "target_h": 4.4},
	}
	for key in ["house", "stall", "tree"]:
		var d := focus_defs[key] as Dictionary
		var pos := d["pos"] as Vector3
		var yaw := float(d["yaw"])
		var th := float(d["target_h"])

		var a_node := load_glb_node(str(FOCUS_ROUTE_A[key]))
		if a_node != null:
			a_node.name = "FocusA_" + key
			a_node.position = pos
			a_node.rotation_degrees.y = yaw
			_focus_a_root.add_child(a_node)
			VoxelTownBuilderScript.apply_voxel_material_standards(a_node, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
			_set_gi_mode_recursive(a_node, GeometryInstance3D.GI_MODE_STATIC)
			if key == "tree":
				a_node.scale = Vector3(1.15, 1.15, 1.15)
			_snap_node_min_y_to_zero(a_node)
			_focus_a_nodes[key] = a_node

		# Also try loading Route B immediately if present
		_try_load_route_b_slot(key, pos, yaw, th)


func _ensure_route_b_loaded() -> void:
	var focus_defs := {
		"house": {"pos": FOCUS_HOUSE_POS, "yaw": FOCUS_HOUSE_YAW, "target_h": 4.4},
		"stall": {"pos": FOCUS_STALL_POS, "yaw": FOCUS_STALL_YAW, "target_h": 2.5},
		"tree":  {"pos": FOCUS_TREE_POS,  "yaw": FOCUS_TREE_YAW,  "target_h": 4.4},
	}
	for key in ["house", "stall", "tree"]:
		if ab_route == "HYBRID" and key != "house":
			continue
		if not _focus_b_loaded_keys.has(key):
			var d := focus_defs[key] as Dictionary
			_try_load_route_b_slot(key, d["pos"] as Vector3, float(d["yaw"]), float(d["target_h"]))


func _try_load_route_b_slot(key: String, pos: Vector3, yaw: float, target_h: float) -> void:
	var b_path := str(FOCUS_ROUTE_B[key])
	var b_node := load_glb_node(b_path)
	if b_node != null:
		b_node.name = "FocusB_" + key
		b_node.position = pos
		b_node.rotation_degrees.y = yaw
		_focus_b_root.add_child(b_node)
		prepare_route_b_instance(b_node)
		normalize_instance_to_height_and_ground(b_node, target_h)
		_focus_b_nodes[key] = b_node
		_focus_b_loaded_keys[key] = true
		ab_load_status[key] = {"route_b_path": b_path, "loaded": true, "fallback": false}
	else:
		ab_load_status[key] = {"route_b_path": b_path, "loaded": false, "fallback": true}
		if ab_route == "B" or (ab_route == "HYBRID" and key == "house"):
			push_warning("[C2WhiteboxBuilder] Route B asset missing (%s); keeping Route A fallback for slot '%s'." % [b_path, key])


func _refresh_focus_visibility() -> void:
	if _focus_a_root != null:
		_focus_a_root.visible = detail_mode
	if _focus_b_root != null:
		_focus_b_root.visible = detail_mode and (ab_route == "B" or ab_route == "HYBRID")
	for key in ["house", "stall", "tree"]:
		var want_b: bool = (ab_route == "B") or (ab_route == "HYBRID" and str(key) == "house")
		var use_b: bool = want_b and _focus_b_nodes.has(key)
		if _focus_a_nodes.has(key):
			(_focus_a_nodes[key] as Node3D).visible = not use_b
		if _focus_b_nodes.has(key):
			(_focus_b_nodes[key] as Node3D).visible = use_b


func _refresh_lamp_lights() -> void:
	var on := detail_mode and _lamps_enabled
	for l in lamp_lights:
		if l != null and is_instance_valid(l):
			l.visible = on


# ---------------------------------------------------------------------------
# Architectural Sub-Builders
# ---------------------------------------------------------------------------
func _build_architectural_house(
	st: SurfaceTool,
	st_win: SurfaceTool,
	base_pos: Vector3,
	w: float,
	h: float,
	d: float,
	yaw_deg: float,
	wall_col: Color,
	roof_col: Color,
	timber_col: Color
) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	# Stone plinth
	_add_box_local(st, Vector3(w + 0.2, 0.55, d + 0.2), base_pos + b * Vector3(0.0, 0.275, 0.0), yaw_deg, Color("#9E9280"))
	# Main timber-framed plaster walls
	_add_box_local(st, Vector3(w, h - 0.55, d), base_pos + b * Vector3(0.0, 0.55 + (h - 0.55) * 0.5, 0.0), yaw_deg, wall_col)
	# Corner timber posts + mid horizontal beam
	for sx in [-w * 0.48, w * 0.48]:
		for sz in [-d * 0.48, d * 0.48]:
			_add_box_local(st, Vector3(0.22, h, 0.22), base_pos + b * Vector3(sx, h * 0.5, sz), yaw_deg, timber_col)
	_add_box_local(st, Vector3(w + 0.14, 0.22, d + 0.14), base_pos + b * Vector3(0.0, h * 0.55, 0.0), yaw_deg, timber_col)
	# Warm glowing door & windows on front (+Z) and back (-Z)
	_add_box_local(st, Vector3(0.85, 1.55, 0.16), base_pos + b * Vector3(0.0, 0.95, d * 0.5 + 0.02), yaw_deg, timber_col)
	for wx in [-w * 0.26, w * 0.26]:
		for wy in [h * 0.36, h * 0.74]:
			_add_box_local(st_win, Vector3(0.55, 0.62, 0.12), base_pos + b * Vector3(wx, wy, d * 0.5 + 0.04), yaw_deg, Color("#FFD274"))
	# Stepped pitched roof
	_build_gable_roof(st, base_pos + Vector3(0.0, h, 0.0), w + 0.7, maxf(1.3, h * 0.42), d + 0.7, yaw_deg, roof_col)


func _build_gable_roof(st: SurfaceTool, base_pos: Vector3, w: float, roof_h: float, d: float, yaw_deg: float, roof_col: Color) -> void:
	var steps := 5
	for i in range(steps):
		var t := float(i) / float(steps)
		var sw := lerpf(w, 0.35, t)
		var sh := roof_h / float(steps) + 0.02
		var cy := base_pos.y + (float(i) + 0.5) * (roof_h / float(steps))
		_add_box_local(st, Vector3(sw, sh, d), Vector3(base_pos.x, cy, base_pos.z), yaw_deg, roof_col)


func _build_market_tent(st: SurfaceTool, base_pos: Vector3, w: float, h: float, yaw_deg: float, col_a: Color, col_b: Color) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	for sx in [-w * 0.42, w * 0.42]:
		for sz in [-w * 0.36, w * 0.36]:
			_add_box_local(st, Vector3(0.14, h * 0.65, 0.14), base_pos + b * Vector3(sx, h * 0.325, sz), yaw_deg, Color("#6E482C"))
	_add_box_local(st, Vector3(w * 0.86, 0.72, w * 0.55), base_pos + b * Vector3(0.0, 0.36, 0.0), yaw_deg, Color("#8E613A"))
	# Stepped conical/pyramid tent canopy alternating bright stripes
	var tiers := 4
	for ti in range(tiers):
		var frac := float(ti) / float(tiers)
		var tw := lerpf(w + 0.25, 0.45, frac)
		var th := h * 0.38 / float(tiers) + 0.03
		var cy := h * 0.62 + float(ti) * (h * 0.38 / float(tiers))
		_add_box_local(st, Vector3(tw, th, tw * 0.92), base_pos + b * Vector3(0.0, cy, 0.0), yaw_deg, col_a if (ti % 2 == 0) else col_b)


func _build_giant_windmill_46m(base_pos: Vector3) -> void:
	var col_limestone := Color("#EDE5D4")
	var col_limestone_rib := Color("#DDD2BC")
	var col_wood := Color("#6E482C")
	var col_gallery := Color("#8B5C38")
	var col_roof := Color("#B84D38")
	var col_bell := Color("#E2B14C")
	var col_sail := Color("#F6EFE2")

	# 1. Tapered Cylindrical Limestone Tower (Y = +26m .. +40.0m, 6 octagonal stepped rings)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring_h := 2.35
	for ri in range(6):
		var t := float(ri) / 5.0
		var r_m := lerpf(3.45, 2.35, t)
		var cy := base_pos.y + (float(ri) + 0.5) * ring_h
		for rot_a in [0.0, 45.0]:
			_add_box(st, Vector3(r_m * 1.84, ring_h + 0.04, r_m * 1.84), Vector3(base_pos.x, cy, base_pos.z), rot_a, col_limestone if ri % 2 == 0 else col_limestone_rib)
	# Vertical masonry buttress ribs + arched wood door + warm windows
	for ai in range(8):
		var ang := float(ai) / 8.0 * TAU
		var rx := base_pos.x + cos(ang) * 2.85
		var rz := base_pos.z + sin(ang) * 2.85
		_add_box(st, Vector3(0.45, 13.8, 0.45), Vector3(rx, base_pos.y + 6.9, rz), rad_to_deg(-ang), col_limestone_rib)
	_add_box(st, Vector3(1.5, 2.5, 0.5), Vector3(base_pos.x, base_pos.y + 1.25, base_pos.z + 3.25), 0.0, col_wood)
	for wy in [base_pos.y + 5.0, base_pos.y + 8.6]:
		_add_box(_st_windows, Vector3(0.75, 1.05, 0.35), Vector3(base_pos.x, wy, base_pos.z + 2.95), 0.0, Color("#FFD274"))

	# 2. Fixed Circular Wooden Overhang Gallery at Y = +38.2m (bells hang ONLY here, NEVER on blades!)
	var gal_y := base_pos.y + 12.2 # +38.2m
	for rot_a in [0.0, 22.5, 45.0, 67.5]:
		_add_box(st, Vector3(6.6, 0.34, 6.6), Vector3(base_pos.x, gal_y, base_pos.z), rot_a, col_gallery)
	# Gallery railing posts + ring + 8 suspended golden brass bells underneath fixed gallery (Y = +37.3m)
	for bi in range(8):
		var ang := float(bi) / 8.0 * TAU + 0.2
		var gx := base_pos.x + cos(ang) * 3.15
		var gz := base_pos.z + sin(ang) * 3.15
		_add_box(st, Vector3(0.16, 1.0, 0.16), Vector3(gx, gal_y + 0.55, gz), 0.0, col_wood)
		# Diagonal gallery support strut
		_add_box(st, Vector3(0.20, 1.35, 0.20), Vector3(base_pos.x + cos(ang) * 2.55, gal_y - 0.55, base_pos.z + sin(ang) * 2.55), rad_to_deg(-ang), col_wood)
		# Brass Windbell suspended firmly beneath fixed gallery eaves
		var bx := base_pos.x + cos(ang) * 3.05
		var bz := base_pos.z + sin(ang) * 3.05
		_add_box(st, Vector3(0.08, 0.34, 0.08), Vector3(bx, gal_y - 0.32, bz), 0.0, col_wood)
		_add_box(st, Vector3(0.46, 0.56, 0.46), Vector3(bx, gal_y - 0.72, bz), 0.0, col_bell)
		_add_box(st, Vector3(0.58, 0.14, 0.58), Vector3(bx, gal_y - 0.96, bz), 0.0, col_bell)

	# 3. Conical Terracotta-Red Shingle Roof (Y = +39.8m .. +46.0m)
	var roof_base_y := base_pos.y + 13.8 # +39.8m
	var roof_steps := 8
	for si in range(roof_steps):
		var t := float(si) / float(roof_steps - 1)
		var rr := lerpf(3.05, 0.35, t)
		var sh := 6.0 / float(roof_steps) + 0.06
		var cy := roof_base_y + (float(si) + 0.5) * (6.0 / float(roof_steps))
		for rot_a in [0.0, 45.0]:
			_add_box(st, Vector3(rr * 1.82, sh, rr * 1.82), Vector3(base_pos.x, cy, base_pos.z), rot_a, col_roof)
	_add_box(st, Vector3(0.24, 0.95, 0.24), Vector3(base_pos.x, roof_base_y + 6.25, base_pos.z), 0.0, col_bell)

	_commit_surface_tool(st, "GiantWindmillTower46m", _shared_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)

	# 4. Giant 16m-Diameter 4-Vane Ivory-Framed Wooden Sail Rotor (clean, ZERO bells on blades!)
	windmill_blades_pivot = Node3D.new()
	windmill_blades_pivot.name = "GiantWindmillBlades16m"
	windmill_blades_pivot.position = Vector3(base_pos.x, base_pos.y + 13.2, base_pos.z + 2.85) # Y = +39.2m facing South (+Z)
	windmill_blades_pivot.rotation_degrees.z = 22.0
	_shared_root.add_child(windmill_blades_pivot)

	var bst := SurfaceTool.new()
	bst.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Central timber axle hub
	_add_box(bst, Vector3(0.85, 0.85, 1.35), Vector3(0.0, 0.0, -0.25), 0.0, col_wood)
	_add_box(bst, Vector3(0.55, 0.55, 0.45), Vector3(0.0, 0.0, 0.48), 0.0, col_bell)

	# 4 Radial Sail Blades (radius = 8.0m -> total diameter = 16.0m!)
	for bi in range(4):
		var ang_deg := float(bi) * 90.0
		var br := Basis(Vector3.BACK, deg_to_rad(ang_deg))
		# Main timber spar (8.0m long)
		_add_box_basis(bst, Vector3(0.28, 7.9, 0.28), br * Vector3(0.0, 4.05, 0.15), br, col_wood)
		# Outer wooden frame & lattice sailcloth panel (radius 1.4m .. 7.9m, width 1.65m)
		var sail_b := br * Basis(Vector3.UP, deg_to_rad(10.0))
		_add_box_basis(bst, Vector3(1.62, 6.2, 0.08), br * Vector3(0.32, 4.75, 0.18), sail_b, col_sail)
		# Crisp dark-wood frame rails around sail edge
		_add_box_basis(bst, Vector3(0.14, 6.3, 0.14), br * Vector3(1.14, 4.75, 0.18), sail_b, col_wood)
		_add_box_basis(bst, Vector3(1.68, 0.14, 0.14), br * Vector3(0.32, 7.86, 0.18), sail_b, col_wood)
		_add_box_basis(bst, Vector3(1.68, 0.14, 0.14), br * Vector3(0.32, 1.66, 0.18), sail_b, col_wood)
		for ri in range(4):
			var ry := 2.8 + float(ri) * 1.25
			_add_box_basis(bst, Vector3(1.62, 0.10, 0.12), br * Vector3(0.32, ry, 0.18), sail_b, col_wood)

	_commit_surface_tool(bst, "GiantWindmillRotorMesh", windmill_blades_pivot, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_DYNAMIC)


func _build_giant_waterwheel(center_pos: Vector3) -> void:
	# Support masonry pier & trough BEHIND (-Z) the rotated waterwheel so circular face opens toward South harbor!
	_add_box(_st_static, Vector3(2.0, 3.0, 1.6), Vector3(center_pos.x, 1.1, center_pos.z - 1.45), 0.0, Color("#8E8274"))
	_add_box(_st_static, Vector3(1.2, 0.45, 2.8), Vector3(center_pos.x, 4.8, center_pos.z - 1.3), 0.0, Color("#6E482C"))

	waterwheel_pivot = Node3D.new()
	waterwheel_pivot.name = "SingleGiantWaterwheel"
	waterwheel_pivot.position = center_pos
	waterwheel_pivot.rotation_degrees.y = 90.0 # Face huge circular wheel toward front harbor / aerial / section!
	_shared_root.add_child(waterwheel_pivot)
	waterwheel_axis = Vector3.RIGHT

	# Load waterwheel_vox.glb proportionally scaled (2.35x -> diameter 5.64m!)
	var ww := load_glb_node(GLB_WATERWHEEL)
	if ww != null:
		ww.scale = Vector3(2.35, 2.35, 2.35)
		waterwheel_pivot.add_child(ww)
		VoxelTownBuilderScript.apply_voxel_material_standards(ww, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		_set_gi_mode_recursive(ww, GeometryInstance3D.GI_MODE_DYNAMIC)
	else:
		# Fallback clean procedural wheel
		var wst := SurfaceTool.new()
		wst.begin(Mesh.PRIMITIVE_TRIANGLES)
		for si in range(8):
			var a := float(si) / 8.0 * PI
			var b := Basis(Vector3.RIGHT, a)
			_add_box_basis(wst, Vector3(0.55, 5.4, 0.24), Vector3.ZERO, b, Color("#6E482C"))
		_commit_surface_tool(wst, "WaterwheelFallback", waterwheel_pivot, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_DYNAMIC)


func _build_curved_footbridge(p0: Vector3, p1: Vector3, width_m: float, arch_h: float) -> void:
	var segs := 9
	var col_stone := Color("#B2A490")
	var col_trim := Color("#D0C2AA")
	var span := p1 - p0
	var yaw := rad_to_deg(atan2(-span.z, span.x))
	var seg_len := span.length() / float(segs) + 0.12
	for i in range(segs):
		var t := (float(i) + 0.5) / float(segs)
		var pos := p0.lerp(p1, t)
		var y := sin(t * PI) * arch_h
		_add_box_local(_st_static, Vector3(seg_len, 0.65, width_m), Vector3(pos.x, y - 0.15, pos.z), yaw, col_stone)
		for sz in [-width_m * 0.45, width_m * 0.45]:
			var b := Basis(Vector3.UP, deg_to_rad(yaw))
			_add_box_local(_st_static, Vector3(seg_len, 0.72, 0.34), Vector3(pos.x, y + 0.48, pos.z) + b * Vector3(0.0, 0.0, sz), yaw, col_trim)
	# Small bridge side stone steps + lantern posts
	for end_x in [p0.x, p1.x]:
		_add_box(_st_static, Vector3(0.65, 1.4, 0.65), Vector3(end_x, 0.5, p0.z + width_m * 0.45), 0.0, col_trim)
		_add_box(_st_windows, Vector3(0.30, 0.35, 0.30), Vector3(end_x, 1.38, p0.z + width_m * 0.45), 0.0, Color("#FFD274"))


func _build_wooden_sailboat(pos: Vector3, yaw_deg: float) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var col_hull := Color("#6E4427")
	var col_deck := Color("#9E6C42")
	var col_sail := Color("#F4ECE0")
	var col_trim := Color("#2B7D72")
	_add_box_local(_st_static, Vector3(2.2, 0.85, 5.6), pos + Vector3(0.0, 0.35, 0.0), yaw_deg, col_hull)
	_add_box_local(_st_static, Vector3(1.8, 0.24, 4.9), pos + Vector3(0.0, 0.82, 0.0), yaw_deg, col_deck)
	_add_box_local(_st_static, Vector3(1.6, 0.72, 1.5), pos + b * Vector3(0.0, 1.15, -1.5), yaw_deg, col_hull)
	_add_box_local(_st_static, Vector3(0.20, 4.8, 0.20), pos + b * Vector3(0.0, 3.1, 0.2), yaw_deg, col_hull)
	_add_box_local(_st_static, Vector3(2.7, 2.5, 0.14), pos + b * Vector3(0.0, 3.45, 0.35), yaw_deg, col_sail)
	_add_box_local(_st_static, Vector3(2.7, 0.38, 0.16), pos + b * Vector3(0.0, 2.35, 0.35), yaw_deg, col_trim)


func _build_stone_stair_flight(p_bot: Vector3, p_top: Vector3, width_m: float, steps: int, col_body: Color, col_tread: Color) -> void:
	var h_diff := p_top.y - p_bot.y
	var horiz := Vector2(p_top.x - p_bot.x, p_top.z - p_bot.z)
	var yaw := rad_to_deg(atan2(-horiz.y, horiz.x))
	var step_len := horiz.length() / float(steps) + 0.08
	var step_h := h_diff / float(steps)
	for i in range(steps):
		var t := (float(i) + 0.5) / float(steps)
		var p := p_bot.lerp(p_top, t)
		var top_y := p_bot.y + float(i + 1) * step_h
		var base_h := maxf(0.6, top_y - p_bot.y + 0.8)
		_add_box_local(_st_static, Vector3(step_len, base_h, width_m), Vector3(p.x, top_y - base_h * 0.5, p.z), yaw, col_body)
		_add_box_local(_st_static, Vector3(step_len + 0.04, 0.10, width_m + 0.1), Vector3(p.x, top_y - 0.03, p.z), yaw, col_tread)


func _build_wooden_boardwalk_segment(p0: Vector2, p1: Vector2, deck_y: float, width_m: float) -> void:
	var seg := p1 - p0
	var slen := seg.length()
	var mid := (p0 + p1) * 0.5
	var yaw := rad_to_deg(atan2(-seg.y, seg.x))
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	var col_deck := Color("#8C5D39")
	var col_post := Color("#5E3C22")
	_add_box_local(_st_static, Vector3(slen + 0.25, 0.28, width_m), Vector3(mid.x, deck_y - 0.14, mid.y), yaw, col_deck)
	# Outer timber railing + glowing lantern posts + diagonal support struts anchored into cliff below
	var rail_off := width_m * 0.46
	_add_box_local(_st_static, Vector3(slen + 0.2, 0.14, 0.14), Vector3(mid.x, deck_y + 0.92, mid.y) + b * Vector3(0.0, 0.0, rail_off), yaw, col_post)
	var posts := maxi(2, int(round(slen / 2.4)) + 1)
	for pi in range(posts):
		var t := float(pi) / float(posts - 1)
		var pp := p0.lerp(p1, t)
		var r_pos := Vector3(pp.x, deck_y, pp.y) + b * Vector3(0.0, 0.0, rail_off)
		_add_box_local(_st_static, Vector3(0.16, 1.0, 0.16), r_pos + Vector3(0.0, 0.5, 0.0), yaw, col_post)
		# Diagonal timber brace down to cliff
		var strut_pos := Vector3(pp.x, deck_y - 1.6, pp.y) + b * Vector3(0.0, 0.0, 0.1)
		_add_box_basis(_st_static, Vector3(0.22, 3.6, 0.22), strut_pos, b * Basis(Vector3.RIGHT, deg_to_rad(-32.0)), col_post)
		if pi % 2 == 1:
			_add_box_local(_st_static, Vector3(0.14, 0.85, 0.14), r_pos + Vector3(0.0, 1.35, 0.0), yaw, col_post)
			_add_box_local(_st_windows, Vector3(0.26, 0.34, 0.26), r_pos + Vector3(0.0, 1.72, 0.0), yaw, Color("#FFD274"))
	# Flower planter box & wooden crate accent along deck
	var fx_pos := Vector3(mid.x, deck_y + 0.22, mid.y) + b * Vector3(0.0, 0.0, rail_off - 0.42)
	_add_box_local(_st_static, Vector3(1.1, 0.38, 0.42), fx_pos, yaw, col_post)
	_add_box_local(_st_static, Vector3(0.95, 0.22, 0.30), fx_pos + Vector3(0.0, 0.24, 0.0), yaw, Color("#56903E"))


func _build_clothesline(p0: Vector3, p1: Vector3) -> void:
	var span := p1 - p0
	var slen := span.length()
	var mid := (p0 + p1) * 0.5
	var yaw := rad_to_deg(atan2(-span.z, span.x))
	_add_box_local(_st_static, Vector3(slen, 0.05, 0.05), mid, yaw, Color("#4E3522"))
	var cloth_cols := [
		Color("#D94B43"), Color("#F2C14E"), Color("#4589C9"),
		Color("#F7F3E9"), Color("#5BA66B"), Color("#D94B43"), Color("#F2C14E"),
	]
	for ci in range(cloth_cols.size()):
		var t := lerpf(0.12, 0.88, float(ci) / float(cloth_cols.size() - 1))
		var cp := p0.lerp(p1, t)
		var sag := sin(t * PI) * 0.28
		_add_box_local(_st_static, Vector3(0.46, 0.58, 0.07), cp - Vector3(0.0, 0.30 + sag, 0.0), yaw, cloth_cols[ci] as Color)


func _build_stilted_cliff_house(base_pos: Vector3, w: float, h: float, d: float, yaw_deg: float) -> void:
	var col_wall := Color("#E5D8C0")
	var col_roof := Color("#B84D38")
	var col_timber := Color("#6E482C")
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	# Timber deck platform & tall diagonal stilts rooted deep into cliff rock below
	_add_box_local(_st_static, Vector3(w + 0.8, 0.28, d + 1.0), base_pos + Vector3(0.0, -0.14, 0.0), yaw_deg, col_timber)
	for sx in [-w * 0.45, w * 0.45]:
		for sz in [-d * 0.42, d * 0.45]:
			_add_box_local(_st_static, Vector3(0.26, 6.4, 0.26), base_pos + b * Vector3(sx, -3.2, sz), yaw_deg, col_timber)
	_build_architectural_house(_st_static, _st_windows, base_pos, w, h, d, yaw_deg, col_wall, col_roof, col_timber)


func _build_cliff_elevator_tower(base_pos: Vector3, width_m: float, height_m: float, col_timber: Color, col_roof: Color) -> void:
	var hw := width_m * 0.5 - 0.16
	# 4 corner heavy vertical timber posts from Y = 0.0m -> Y = 24.4m
	for sx in [-hw, hw]:
		for sz in [-hw, hw]:
			_add_box(_st_static, Vector3(0.32, height_m + 0.4, 0.32), Vector3(base_pos.x + sx, height_m * 0.5, base_pos.z + sz), 0.0, col_timber)
	# Horizontal tier beams & cross-braces every 4.0m
	var tiers := 6
	for ti in range(tiers + 1):
		var ty := float(ti) * (height_m / float(tiers)) + 0.5
		if ty > height_m:
			ty = height_m
		_add_box(_st_static, Vector3(width_m, 0.22, 0.22), Vector3(base_pos.x, ty, base_pos.z + hw), 0.0, col_timber)
		_add_box(_st_static, Vector3(width_m, 0.22, 0.22), Vector3(base_pos.x, ty, base_pos.z - hw), 0.0, col_timber)
		_add_box(_st_static, Vector3(0.22, 0.22, width_m), Vector3(base_pos.x - hw, ty, base_pos.z), 0.0, col_timber)
		_add_box(_st_static, Vector3(0.22, 0.22, width_m), Vector3(base_pos.x + hw, ty, base_pos.z), 0.0, col_timber)
		if ti < tiers:
			var by := ty + (height_m / float(tiers)) * 0.5
			_add_box_basis(_st_static, Vector3(0.14, 4.4, 0.14), Vector3(base_pos.x, by, base_pos.z + hw), Basis(Vector3.BACK, deg_to_rad(32.0)), col_timber)
			_add_box_basis(_st_static, Vector3(0.14, 4.4, 0.14), Vector3(base_pos.x, by, base_pos.z + hw), Basis(Vector3.BACK, deg_to_rad(-32.0)), col_timber)
	# Elevator wooden cage car at mid-height (Y = +11.2m)
	_add_box(_st_static, Vector3(width_m - 0.65, 2.2, width_m - 0.65), Vector3(base_pos.x, 11.2, base_pos.z), 0.0, Color("#8E5D36"))
	_add_box(_st_windows, Vector3(0.32, 0.42, 0.32), Vector3(base_pos.x, 12.1, base_pos.z + hw - 0.2), 0.0, Color("#FFD274"))
	# Red-tiled machine house at Y = +24.0m .. +27.5m + flush bridge linking to aqueduct bridgehead
	_build_architectural_house(_st_static, _st_windows, Vector3(base_pos.x, height_m, base_pos.z), width_m + 0.4, 2.4, width_m + 0.4, 0.0, Color("#E5D8C0"), col_roof, col_timber)
	_add_box(_st_static, Vector3(3.4, 0.32, 2.4), Vector3(base_pos.x - width_m * 0.5 - 1.2, height_m - 0.08, 3.8), 0.0, col_timber)


func _build_backdrop_mountains_and_clouds() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var col_mtn_near := Color("#5A8C56")
	var col_mtn_mid := Color("#5E9696")
	var col_mtn_far := Color("#7AAACC")

	# Layered green-blue distant mountain ridges framing North & West/East valley (stepped organic ridge silhouettes)
	var ridges := [
		[-82.0, -76.0, 34.0, 22.0, 24.0, col_mtn_near],
		[-48.0, -86.0, 42.0, 28.0, 26.0, col_mtn_mid],
		[-12.0, -94.0, 46.0, 32.0, 28.0, col_mtn_far],
		[28.0,  -88.0, 44.0, 30.0, 26.0, col_mtn_mid],
		[70.0,  -76.0, 38.0, 26.0, 24.0, col_mtn_near],
		[-96.0, -34.0, 30.0, 24.0, 30.0, col_mtn_near],
		[-102.0, 14.0, 32.0, 22.0, 32.0, col_mtn_mid],
		[88.0,  -30.0, 30.0, 26.0, 28.0, col_mtn_near],
	]
	for r_v in ridges:
		var r := r_v as Array
		var rx := float(r[0])
		var rz := float(r[1])
		var rw := float(r[2])
		var rh := float(r[3])
		var rd := float(r[4])
		var rc := r[5] as Color
		for si in range(5):
			var frac := float(si) / 4.0
			var sw := lerpf(rw, rw * 0.20, frac)
			var sd := lerpf(rd, rd * 0.20, frac)
			var sh := rh * 0.30
			var cy := frac * rh * 1.15 + sh * 0.5 - 2.0
			_add_box(st, Vector3(sw, sh, sd), Vector3(rx + frac * 1.8, cy, rz), 14.0 + frac * 24.0, rc)

	_commit_surface_tool(st, "BackdropMountainsMesh", backdrop_node, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)


func _build_water_splash_particles() -> void:
	var p_mat := StandardMaterial3D.new()
	p_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	p_mat.albedo_color = Color("#E4FAFC", 0.85)
	var splash_mesh := BoxMesh.new()
	splash_mesh.size = Vector3(0.08, 0.08, 0.08)
	splash_mesh.material = p_mat

	# Main Waterfall plunge spray
	var wf_spray := CPUParticles3D.new()
	wf_spray.name = "WaterfallPlungeSpray"
	wf_spray.position = Vector3(WATERFALL_CENTER_X, 0.15, WATERFALL_Z + 0.9)
	wf_spray.amount = 64
	wf_spray.lifetime = 0.85
	wf_spray.preprocess = 1.0
	wf_spray.mesh = splash_mesh
	wf_spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wf_spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	wf_spray.emission_box_extents = Vector3(1.8, 0.25, 0.9)
	wf_spray.direction = Vector3(0.0, 1.0, 0.45)
	wf_spray.spread = 45.0
	wf_spray.gravity = Vector3(0.0, -4.2, 0.0)
	wf_spray.initial_velocity_min = 1.2
	wf_spray.initial_velocity_max = 2.4
	wf_spray.emitting = true
	_ceiling_root.add_child(wf_spray)

	# Plaza Central Fountain spray
	var ft_spray := CPUParticles3D.new()
	ft_spray.name = "PlazaFountainSpray"
	ft_spray.position = Vector3(0.0, 26.8, -0.8)
	ft_spray.amount = 36
	ft_spray.lifetime = 0.9
	ft_spray.preprocess = 1.0
	ft_spray.mesh = splash_mesh
	ft_spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ft_spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	ft_spray.emission_sphere_radius = 0.25
	ft_spray.direction = Vector3(0.0, 1.0, 0.0)
	ft_spray.spread = 38.0
	ft_spray.gravity = Vector3(0.0, -4.5, 0.0)
	ft_spray.initial_velocity_min = 1.0
	ft_spray.initial_velocity_max = 1.8
	ft_spray.emitting = true
	_ceiling_root.add_child(ft_spray)


# ---------------------------------------------------------------------------
# Internal Helpers
# ---------------------------------------------------------------------------
func _make_child_node(nname: String, parent: Node) -> Node3D:
	var n := Node3D.new()
	n.name = nname
	parent.add_child(n)
	return n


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


func _apply_material_override_recursive(root: Node, mat: Material) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		if cur is MeshInstance3D:
			(cur as MeshInstance3D).material_override = mat
		for ch in cur.get_children():
			stack.append(ch)


func _build_water_material() -> Material:
	var sh := load("res://shaders/voxel_water_r19.gdshader") as Shader
	if sh != null:
		var sm := ShaderMaterial.new()
		sm.shader = sh
		sm.set_shader_parameter("is_sea", 0.0)
		sm.set_shader_parameter("time_mood_dim", 1.0)
		return sm
	var fb := StandardMaterial3D.new()
	fb.albedo_color = Color("#24899A", 0.88)
	fb.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fb.roughness = 0.22
	return fb


func _build_emissive_window_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#FFE08E")
	m.emission_enabled = true
	m.emission = Color("#FFAE42")
	m.emission_energy_multiplier = 2.1
	m.roughness = 0.35
	return m


func _commit_surface_tool(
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
	for q in QUADS:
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


func _record_landmark_meta() -> void:
	var wf_right_edge := WATERFALL_CENTER_X + WATERFALL_WIDTH_M * 0.5
	var elev_left_edge := ELEVATOR_CENTER_X - ELEVATOR_WIDTH_M * 0.5
	var gap_m := elev_left_edge - wf_right_edge
	landmark_meta = {
		"coord_system": "left=West(-X), right=East(+X), front=South(+Z), back=North(-Z), up=+Y",
		"tiers_y_m": {
			"harbor_water_y": -0.25,
			"harbor_quay_y": 0.0,
			"viaduct_bridge_deck_y": 12.0,
			"gatehouse_roof_peak_y": 18.8,
			"cliff_boardwalk_y": 12.5,
			"east_overlook_walkway_y": 14.0,
			"main_plaza_y": 24.0,
			"chapel_peak_y": 34.0,
			"windmill_peak_y": 46.0,
		},
		"waterfall": {
			"center_x": WATERFALL_CENTER_X,
			"width_m": WATERFALL_WIDTH_M,
			"right_edge_x": wf_right_edge,
			"z": WATERFALL_Z,
		},
		"elevator_tower": {
			"center_x": ELEVATOR_CENTER_X,
			"width_m": ELEVATOR_WIDTH_M,
			"left_edge_x": elev_left_edge,
			"z": ELEVATOR_Z,
			"rock_gap_from_waterfall_m": snappedf(gap_m, 0.01),
			"gap_to_tower_width_ratio": snappedf(gap_m / ELEVATOR_WIDTH_M, 0.02),
			"zero_clipping": gap_m >= 4.5,
		},
		"windmill": {
			"pos": [2.5, 26.0, -18.5],
			"peak_y": 46.0,
			"rotor_diameter_m": 16.0,
			"fixed_gallery_bells": 8,
			"bells_on_blades": 0,
		},
		"boats_count": 3,
		"waterwheel_count": 1,
		"focus_slots_world": {
			"house": [FOCUS_HOUSE_POS.x, FOCUS_HOUSE_POS.y, FOCUS_HOUSE_POS.z],
			"stall": [FOCUS_STALL_POS.x, FOCUS_STALL_POS.y, FOCUS_STALL_POS.z],
			"tree":  [FOCUS_TREE_POS.x, FOCUS_TREE_POS.y, FOCUS_TREE_POS.z],
		},
	}
