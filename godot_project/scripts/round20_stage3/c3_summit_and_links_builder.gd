extends Node3D
class_name C3SummitAndLinksBuilder

## Round 20 Stage 3D: Summit Unification, Route A Cliffside Elevator Link,
## Unified Grounded Stairs & Platforms (0m -> +46m Observation Tower),
## Real AnimatableBody3D Elevator + Dynamic Shaft Safety Gates,
## plus Sunlit Plaza 2x7 Lina/Mia Embedded glTF Animation Audit Stage.

const VoxelTownBuilderScript := preload("res://scripts/voxel_r11/voxel_town_builder.gd")
const PlazaBuilderScript := preload("res://scripts/round20_stage3/c3_plaza_and_horizon_builder.gd")

const SHADER_PLAZA_COBBLE := "res://shaders/round20_stage3/plaza_cobble_s3.gdshader"
const GLB_LINA := "res://assets/round20_stage2/chars_chibi/voxel_lina_chibi.glb"
const GLB_MIA := "res://assets/round20_stage2/chars_chibi/voxel_mia_chibi.glb"
const GLB_PINE_TREE := "res://assets/voxel_r11/props/pine_tree_vox.glb"

const ELEVATOR_POS := Vector3(23.0, 0.0, 9.8)
# Surface Y stops (top surface of elevator car floor)
const ELEVATOR_STOPS_Y: Array[float] = [0.28, 12.56, 24.00]

const ANIMS_7: Array[String] = ["idle", "walk", "run", "attack", "hit", "jump", "glide"]
const ANIM_SAMPLE_FRACS: Array[float] = [0.15, 0.38, 0.32, 0.52, 0.34, 0.45, 0.48]

var elevator_platform_body: AnimatableBody3D = null
var _elevator_guard_body: AnimatableBody3D = null
var _car_gate_south: CollisionShape3D = null
var _car_gate_west: CollisionShape3D = null
var _shaft_gate_0m: CollisionShape3D = null
var _shaft_gate_12m: CollisionShape3D = null
var _shaft_gate_24m: CollisionShape3D = null

var _external_elevator_car: Node3D = null
var _counterweight_mesh: MeshInstance3D = null
var _elevator_y: float = 12.56
var _elevator_target_y: float = 12.56
var _elevator_auto_cycle: bool = true
var _anim_time: float = 0.0

var _world_root: Node3D = null
var _links_root: Node3D = null
var _shaft_gates_body: StaticBody3D = null
var _audit_stage_root: Node3D = null

var _proc_mat: Material = null
var _stone_mat: Material = null
var _st_stone: SurfaceTool = null
var _st_wood: SurfaceTool = null
var _st_iron: SurfaceTool = null

# Exposed to C3CollisionBuilder for 1:1 exact step/floor/guardrail colliders
var walkable_box_specs: Array[Dictionary] = []
var guardrail_box_specs: Array[Dictionary] = []
var solid_box_specs: Array[Dictionary] = []
var stair_bounds_for_blades: Array[Dictionary] = []
var elevator_call_spots: Array[Dictionary] = []

var asset_load_status: Dictionary = {}


func build_scene(plaza_builder: Node3D, mid_cliff_builder: Node3D) -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()

	asset_load_status.clear()
	walkable_box_specs.clear()
	guardrail_box_specs.clear()
	solid_box_specs.clear()
	stair_bounds_for_blades.clear()
	elevator_call_spots.clear()

	elevator_platform_body = null
	_elevator_guard_body = null
	_car_gate_south = null
	_car_gate_west = null
	_shaft_gate_0m = null
	_shaft_gate_12m = null
	_shaft_gate_24m = null
	_external_elevator_car = null
	_counterweight_mesh = null
	_elevator_y = 12.56
	_elevator_target_y = 12.56
	_elevator_auto_cycle = true

	_proc_mat = VoxelTownBuilderScript.get_shared_procedural_vc_material()
	_init_materials()

	_world_root = _make_child("Stage3DSummitAndLinksWorld", self)
	_links_root = _make_child("SummitAndElevatorLinks", _world_root)

	_st_stone = _begin_st()
	_st_wood = _begin_st()
	_st_iron = _begin_st()

	_unify_chapel_and_windmill(plaza_builder)
	_attach_elevator_physics_and_counterweight(mid_cliff_builder)
	_build_0m_elevator_causeway_and_docks()
	_build_lower_and_mid_unified_stairs()
	_build_summit_34m_46m_grounded_tower()
	_build_east_ridge_foliage_and_terraces()
	_sync_elevator_transforms_and_gates()

	_commit_st(_st_stone, "Stage3DSummitStoneLinksMesh", _links_root, _stone_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	_commit_st(_st_wood, "Stage3DElevatorTimberLinksMesh", _links_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	_commit_st(_st_iron, "Stage3DElevatorControlIronMesh", _links_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)


func _init_materials() -> void:
	var qsh := load(SHADER_PLAZA_COBBLE) as Shader
	if qsh != null:
		var qsm := ShaderMaterial.new()
		qsm.shader = qsh
		qsm.set_shader_parameter("stone_warm_a", Color("#B5A58E"))
		qsm.set_shader_parameter("stone_warm_b", Color("#CABBA2"))
		qsm.set_shader_parameter("stone_weathered", Color("#91826E"))
		qsm.set_shader_parameter("mortar_color", Color("#5B4A3B"))
		qsm.set_shader_parameter("fountain_center_xz", Vector2(999.0, 999.0))
		qsm.set_shader_parameter("west_moss_x", -999.0)
		qsm.set_shader_parameter("balustrade_p0", Vector2(999.0, 999.0))
		qsm.set_shader_parameter("balustrade_p1", Vector2(999.0, 999.0))
		qsm.set_shader_parameter("balustrade_p2", Vector2(999.0, 999.0))
		qsm.set_shader_parameter("balustrade_p3", Vector2(999.0, 999.0))
		_stone_mat = qsm
	else:
		_stone_mat = _proc_mat


func _unify_chapel_and_windmill(plaza_builder: Node3D) -> void:
	if plaza_builder == null:
		return
	var chapel := plaza_builder.find_child("CliffsideWindbellChapel", true, false)
	if chapel != null:
		_apply_subtle_cool_tint(chapel, Color(0.89, 1.03, 1.17, 1.0))
		asset_load_status["summit_chapel_unified"] = {"path": PlazaBuilderScript.GLB_S3_CHAPEL_SUMMIT, "cool_tuned": true}
	var windmill_bells := plaza_builder.find_child("WindmillGalleryBells", true, false)
	var windmill_blades := plaza_builder.find_child("GiantWindmillSailRotor", true, false)
	asset_load_status["summit_windmill_unified"] = {
		"base": [3.8, 26.8, -27.5],
		"fixed_gallery_bells": windmill_bells != null,
		"blades_clean": windmill_blades != null,
	}


func _attach_elevator_physics_and_counterweight(mid_cliff_builder: Node3D) -> void:
	if mid_cliff_builder != null:
		_external_elevator_car = mid_cliff_builder.get("elevator_car_pivot") as Node3D

	# 1. Real AnimatableBody3D Platform (Layer 1 Walkable, sync_to_physics = true)
	elevator_platform_body = AnimatableBody3D.new()
	elevator_platform_body.name = "ElevatorMovablePlatformBody"
	elevator_platform_body.sync_to_physics = true
	elevator_platform_body.collision_layer = 1
	elevator_platform_body.collision_mask = 0
	elevator_platform_body.position = Vector3(ELEVATOR_POS.x, _elevator_y, ELEVATOR_POS.z)
	elevator_platform_body.set_meta("walkable_surface", true)
	_links_root.add_child(elevator_platform_body)

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.85, 0.36, 2.65)
	cs.shape = bs
	cs.position = Vector3(0.0, -0.18, 0.0) # Top surface at local Y=0.0 -> world Y=_elevator_y (flush with visual deck!)
	elevator_platform_body.add_child(cs)

	# 2. Moving Car Guardrails Body (Layer 32 Guardrails, sync_to_physics = true)
	_elevator_guard_body = AnimatableBody3D.new()
	_elevator_guard_body.name = "ElevatorCarGuardBody"
	_elevator_guard_body.sync_to_physics = true
	_elevator_guard_body.collision_layer = 32
	_elevator_guard_body.collision_mask = 0
	_elevator_guard_body.position = Vector3(ELEVATOR_POS.x, _elevator_y, ELEVATOR_POS.z)
	_links_root.add_child(_elevator_guard_body)

	var g_back := _make_box_col(Vector3(3.0, 4.4, 0.22), Vector3(0.0, 2.2, -1.32))
	var g_east := _make_box_col(Vector3(0.22, 4.4, 2.8), Vector3(1.42, 2.2, 0.0))
	_car_gate_south = _make_box_col(Vector3(3.0, 4.4, 0.22), Vector3(0.0, 2.2, 1.32))
	_car_gate_west = _make_box_col(Vector3(0.22, 4.4, 2.8), Vector3(-1.42, 2.2, 0.0))
	_elevator_guard_body.add_child(g_back)
	_elevator_guard_body.add_child(g_east)
	_elevator_guard_body.add_child(_car_gate_south)
	_elevator_guard_body.add_child(_car_gate_west)

	# 3. Stationary Landing Shaft Safety Gates (Layer 32 Guardrails)
	_shaft_gates_body = StaticBody3D.new()
	_shaft_gates_body.name = "ElevatorShaftSafetyGates"
	_shaft_gates_body.collision_layer = 32
	_shaft_gates_body.collision_mask = 0
	_links_root.add_child(_shaft_gates_body)

	_shaft_gate_0m = _make_box_col(Vector3(3.2, 4.4, 0.24), Vector3(ELEVATOR_POS.x, 2.48, ELEVATOR_POS.z + 1.56))
	_shaft_gate_12m = _make_box_col(Vector3(0.24, 4.4, 3.0), Vector3(ELEVATOR_POS.x - 1.62, 14.76, ELEVATOR_POS.z))
	_shaft_gate_24m = _make_box_col(Vector3(0.24, 4.4, 3.0), Vector3(ELEVATOR_POS.x - 1.62, 26.20, ELEVATOR_POS.z))
	_shaft_gates_body.add_child(_shaft_gate_0m)
	_shaft_gates_body.add_child(_shaft_gate_12m)
	_shaft_gates_body.add_child(_shaft_gate_24m)

	# Heavy carved stone counterweight riding opposite the cage along rear shaft
	var st_cw := _begin_st()
	_add_box(st_cw, Vector3(1.15, 1.55, 0.62), Vector3.ZERO, 0.0, Color("#7A7065"))
	_add_box(st_cw, Vector3(1.22, 0.22, 0.68), Vector3(0.0, 0.62, 0.0), 0.0, Color("#3E3834"))
	_counterweight_mesh = _commit_st(st_cw, "ElevatorCounterweightStone", _links_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	if _counterweight_mesh != null:
		_counterweight_mesh.position = Vector3(ELEVATOR_POS.x, 24.4 - _elevator_y, ELEVATOR_POS.z - 0.92)

	# Twin Timber Pulley Sheave Assembly at Tower Crown (Y=25.6m)
	_add_box(_st_wood, Vector3(0.32, 0.45, 2.9), Vector3(ELEVATOR_POS.x - 0.55, 25.5, ELEVATOR_POS.z), 0.0, Color("#4D311B"))
	_add_box(_st_wood, Vector3(0.32, 0.45, 2.9), Vector3(ELEVATOR_POS.x + 0.55, 25.5, ELEVATOR_POS.z), 0.0, Color("#4D311B"))
	for side_z in [-1.45, 1.45]:
		_add_box(_st_wood, Vector3(3.4, 0.95, 0.16), Vector3(ELEVATOR_POS.x, 24.45, ELEVATOR_POS.z + float(side_z)), 0.0, Color("#7D5230"))

	# 3 Flush Boarding Decks at 0m (0.28m), +12m (12.56m), +24m (24.00m) + visible call posts
	_add_box(_st_wood, Vector3(3.8, 0.30, 2.6), Vector3(ELEVATOR_POS.x, 0.13, ELEVATOR_POS.z + 2.45), 0.0, Color("#8C5D38"))
	walkable_box_specs.append({"id": "ElevDeck0m", "pos": Vector3(ELEVATOR_POS.x, 0.13, ELEVATOR_POS.z + 2.45), "size": Vector3(4.0, 0.30, 2.8), "yaw": 0.0})
	_add_call_lever_post(Vector3(21.25, 0.28, 13.35), "0m 河港停靠站", 0)

	_add_box(_st_wood, Vector3(4.4, 0.30, 3.0), Vector3(ELEVATOR_POS.x - 2.9, 12.41, ELEVATOR_POS.z + 0.3), 0.0, Color("#8C5D38"))
	walkable_box_specs.append({"id": "ElevDeck12m", "pos": Vector3(ELEVATOR_POS.x - 3.2, 12.41, ELEVATOR_POS.z + 0.3), "size": Vector3(5.2, 0.30, 3.4), "yaw": 0.0})
	_add_call_lever_post(Vector3(20.15, 12.56, 11.45), "+12m 崖壁停靠站", 1)

	_add_box(_st_wood, Vector3(5.6, 0.30, 3.0), Vector3(18.6, 23.85, ELEVATOR_POS.z - 0.5), 0.0, Color("#8C5D38"))
	walkable_box_specs.append({"id": "ElevDeck24m", "pos": Vector3(18.6, 23.85, ELEVATOR_POS.z - 0.5), "size": Vector3(6.2, 0.30, 3.2), "yaw": 0.0})
	_add_call_lever_post(Vector3(20.95, 24.00, 10.65), "+24m 主广场停靠站", 2)


func _add_call_lever_post(pos: Vector3, label_text: String, stop_idx: int) -> void:
	_add_box(_st_wood, Vector3(0.24, 1.20, 0.24), pos + Vector3(0.0, 0.60, 0.0), 0.0, Color("#5A3820"))
	_add_box(_st_iron, Vector3(0.32, 0.24, 0.32), pos + Vector3(0.0, 1.24, 0.0), 0.0, Color("#C8963C"))
	_add_box(_st_iron, Vector3(0.10, 0.40, 0.10), pos + Vector3(0.12, 1.38, 0.0), -25.0, Color("#3A383E"))
	solid_box_specs.append({"id": "ElevCallPost_%d" % stop_idx, "tier": label_text.split(" ")[0], "shape": "box", "pos": pos + Vector3(0.0, 0.65, 0.0), "size": Vector3(0.36, 1.30, 0.36), "yaw": 0.0})
	elevator_call_spots.append({"id": "elev_call_%d" % stop_idx, "pos": pos, "label": label_text, "stop_idx": stop_idx})


func _build_0m_elevator_causeway_and_docks() -> void:
	var p0 := Vector3(12.6, 0.27, 14.2)
	var p1 := Vector3(22.4, 0.27, 12.2)
	var span := p1 - p0
	var slen := span.length()
	var yaw := rad_to_deg(atan2(-span.z, span.x))
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	var mid := (p0 + p1) * 0.5
	var rail_p1 := p0.lerp(p1, 0.83)
	var rail_len := p0.distance_to(rail_p1)
	var rail_mid := (p0 + rail_p1) * 0.5
	_add_box_local(_st_wood, Vector3(slen + 0.8, 0.28, 2.8), mid - Vector3(0.0, 0.14, 0.0), yaw, Color("#96683F"))
	_add_box_local(_st_wood, Vector3(rail_len, 0.12, 0.14), rail_mid + b * Vector3(0.0, 0.92, 1.26), yaw, Color("#6E4626"))
	_add_box_local(_st_wood, Vector3(rail_len, 0.12, 0.14), rail_mid + b * Vector3(0.0, 0.92, -1.26), yaw, Color("#6E4626"))
	for pi in range(5):
		var t := float(pi) / 4.0
		var pp := p0.lerp(p1, t)
		for sz_v in [-1.20, 1.20]:
			var sz: float = float(sz_v)
			_add_box_local(_st_wood, Vector3(0.24, 2.1, 0.24), pp + b * Vector3(0.0, -0.1, sz), yaw, Color("#563820"))

	walkable_box_specs.append({"id": "Causeway0m", "pos": mid - Vector3(0.0, 0.14, 0.0), "size": Vector3(slen + 1.0, 0.28, 2.8), "yaw": yaw})
	guardrail_box_specs.append({"id": "Causeway0mRailS", "pos": rail_mid + b * Vector3(0.0, 1.1, 1.38), "size": Vector3(rail_len + 0.25, 2.4, 0.24), "yaw": yaw})
	guardrail_box_specs.append({"id": "Causeway0mRailN", "pos": rail_mid + b * Vector3(0.0, 1.1, -1.38), "size": Vector3(rail_len + 0.25, 2.4, 0.24), "yaw": yaw})
	guardrail_box_specs.append({"id": "Elev0mDock_NW", "pos": Vector3(21.1, 1.2, 11.10), "size": Vector3(1.1, 2.4, 0.24), "yaw": 0.0})


func _build_lower_and_mid_unified_stairs() -> void:
	var col_stone := Color("#BEB19C")
	var col_trim := Color("#D4C8B3")

	# 1. Grounded 0m East Quay -> +6.25m Landing -> +12.50m Boardwalk (West side, clear of buildings & MainWalk_3)
	_build_unified_grounded_stair("Stair_0m_6m", "0m", Vector3(-10.4, 0.25, 13.8), Vector3(-10.4, 6.25, 5.2), 2.0, 32, -0.6, true, true)
	_build_grounded_terrace("Landing_6m", "0m", Vector3(-8.0, 6.25, 4.0), Vector3(6.8, 0.36, 2.5), 0.0, -0.6, col_stone, ["S"])
	# Block south-center gap between Stair_0m_6m (X=-9.4) and Stair_6m_12m (X=-6.8) at Z=5.25
	guardrail_box_specs.append({"id": "Landing6mMidGuard", "pos": Vector3(-8.1, 7.3, 5.25), "size": Vector3(2.6, 2.4, 0.24), "yaw": 0.0})
	_build_unified_grounded_stair("Stair_6m_12m", "+12m", Vector3(-5.8, 6.25, 5.2), Vector3(-5.8, 12.50, 9.65), 2.0, 26, -0.6, true, true)
	walkable_box_specs.append({"id": "Landing_12m_SW_Apron", "pos": Vector3(-5.8, 12.34, 9.75), "size": Vector3(2.2, 0.32, 0.8), "yaw": 0.0})

	# 2. Grounded +12.50m Boardwalk -> +18.25m Landing -> +24.00m Plaza South Gateway (Bridge stair vaults cleanly over Stair_6m_12m & MainWalk_2!)
	_build_grounded_terrace("Landing_12m_SouthApproach", "+12m", Vector3(-2.2, 12.50, 8.15), Vector3(2.6, 0.32, 3.5), 0.0, -0.6, Color("#9A6B42"), ["S", "W"])
	_build_unified_grounded_stair("Stair_12m_18m_S", "+12m", Vector3(-3.2, 12.50, 7.6), Vector3(-13.8, 18.25, 7.6), 1.8, 28, -0.6, true, true, false, true)
	guardrail_box_specs.append({"id": "Landing12mSW_Close", "pos": Vector3(-3.5, 13.6, 9.2), "size": Vector3(0.24, 2.4, 1.4), "yaw": 0.0})
	_build_grounded_terrace("Landing_18m_S", "+12m", Vector3(-15.6, 18.25, 9.2), Vector3(3.6, 0.36, 5.2), 0.0, -0.6, col_trim, ["E"])
	guardrail_box_specs.append({"id": "Landing18mSMidGuard", "pos": Vector3(-13.8, 19.3, 9.15), "size": Vector3(0.24, 2.4, 1.55), "yaw": 0.0})
	guardrail_box_specs.append({"id": "Landing18mS_SECap", "pos": Vector3(-13.8, 19.3, 11.72), "size": Vector3(0.24, 2.4, 0.38), "yaw": 0.0})
	_build_unified_grounded_stair("Stair_18m_24m_S", "+24m", Vector3(-13.8, 18.25, 10.7), Vector3(-9.4, 24.00, 10.7), 1.8, 28, 14.0, true, true, false, true)
	# Top gateway deck bridging Z=10.7 -> Z=7.55 flush with +24m Plaza Gateway (West edge X=-9.4 meets Stair_18m_24m_S!)
	_build_grounded_terrace("Landing_24m_SouthBridge", "+24m", Vector3(-7.8, 24.00, 9.6), Vector3(3.2, 0.36, 4.3), 0.0, 23.6, col_trim, ["N", "W"])
	_add_box(_st_stone, Vector3(0.75, 11.4, 0.90), Vector3(-9.1, 18.2, 7.9), 0.0, Color("#9E907C"))
	_add_box(_st_stone, Vector3(0.75, 11.4, 0.90), Vector3(-6.5, 18.2, 7.9), 0.0, Color("#9E907C"))
	guardrail_box_specs.append({"id": "Bridge24mSouthRailE", "pos": Vector3(-6.2, 25.1, 9.6), "size": Vector3(0.24, 2.4, 4.4), "yaw": 0.0})
	guardrail_box_specs.append({"id": "Bridge24mSouthRailS", "pos": Vector3(-7.8, 25.1, 11.75), "size": Vector3(3.4, 2.4, 0.24), "yaw": 0.0})
	guardrail_box_specs.append({"id": "Bridge24mSouthRailW_N", "pos": Vector3(-9.4, 25.1, 8.62), "size": Vector3(0.26, 2.4, 2.45), "yaw": 0.0})

	# 3. Grounded +12.35m Gatehouse Courtyard -> +18.20m Landing -> +24.00m Plaza NW Gateway (Open sky!)
	_build_grounded_terrace("Landing_12m_NorthApproach", "+12m", Vector3(-11.8, 12.35, -12.0), Vector3(2.8, 0.36, 2.8), 0.0, 5.0, col_stone, ["S", "N", "E", "W"])
	guardrail_box_specs.append({"id": "GatehouseCourt_NE_Close", "pos": Vector3(-10.1, 13.4, -13.6), "size": Vector3(1.5, 2.4, 0.32), "yaw": 0.0})
	guardrail_box_specs.append({"id": "Landing12mNorth_NWing", "pos": Vector3(-13.0, 13.4, -13.4), "size": Vector3(0.45, 2.4, 0.26), "yaw": 0.0})
	_build_unified_grounded_stair("Stair_12m_18m_N", "+12m", Vector3(-11.8, 12.35, -13.2), Vector3(-11.4, 18.20, -20.8), 2.1, 28, 5.0, true, true)
	_build_grounded_terrace("Landing_18m_N", "+12m", Vector3(-9.6, 18.20, -22.2), Vector3(5.8, 0.36, 2.8), 0.0, 5.0, col_trim, ["S"])
	guardrail_box_specs.append({"id": "Landing18mNMidGuard", "pos": Vector3(-9.72, 19.3, -20.8), "size": Vector3(1.22, 2.4, 0.24), "yaw": 0.0})
	_build_unified_grounded_stair("Stair_18m_24m_N", "+24m", Vector3(-8.2, 18.20, -20.8), Vector3(-7.8, 24.00, -15.6), 1.8, 28, 10.0, true, true)
	_build_grounded_terrace("Landing_24m_NWBridge", "+24m", Vector3(-7.0, 24.00, -14.6), Vector3(4.6, 0.36, 2.0), 0.0, 12.0, col_trim, ["E", "N", "S"])
	guardrail_box_specs.append({"id": "Landing24mNWRail_SW", "pos": Vector3(-7.75, 25.1, -13.6), "size": Vector3(3.1, 2.4, 0.26), "yaw": 0.0})
	guardrail_box_specs.append({"id": "Landing24mNWRail_NW", "pos": Vector3(-9.05, 25.1, -15.6), "size": Vector3(0.50, 2.4, 0.26), "yaw": 0.0})
	guardrail_box_specs.append({"id": "Landing24mNWRail_NE", "pos": Vector3(-5.80, 25.1, -15.6), "size": Vector3(2.20, 2.4, 0.28), "yaw": 0.0})


func _build_summit_34m_46m_grounded_tower() -> void:
	var col_stone := Color("#BEB19C")
	var col_trim := Color("#D4C8B3")
	var col_wood := Color("#8C5D38")
	var col_timber := Color("#6E4626")

	# 1) +24.0m NE Plaza -> +26.1m Chapel SE Forecourt -> +30.0m Mid Bastion -> +34.0m Chapel Upper Terrace
	_build_unified_grounded_stair("Stair_24m_26m", "+24m", Vector3(11.6, 24.00, -12.6), Vector3(14.2, 26.10, -14.9), 2.4, 12, 22.5, true, true)
	_build_grounded_terrace("Terrace_26m_Chapel", "+24m", Vector3(13.8, 26.10, -16.4), Vector3(4.0, 0.36, 3.0), 0.0, 22.5, col_stone, ["N", "S", "W"])
	guardrail_box_specs.append({"id": "Terrace26m_RailN_W", "pos": Vector3(12.75, 27.2, -17.9), "size": Vector3(2.0, 2.4, 0.28), "yaw": 0.0})
	guardrail_box_specs.append({"id": "Terrace26m_RailS_W", "pos": Vector3(12.45, 27.2, -14.9), "size": Vector3(1.5, 2.4, 0.28), "yaw": 0.0})
	# Connect Chapel forecourt slab safely under Chapel front steps
	walkable_box_specs.append({"id": "ChapelForecourtPad", "pos": Vector3(11.4, 25.92, -16.2), "size": Vector3(4.8, 0.36, 3.0), "yaw": 0.0})
	guardrail_box_specs.append({"id": "ChapelForecourt_N", "pos": Vector3(10.6, 27.0, -17.75), "size": Vector3(3.4, 2.4, 0.28), "yaw": 0.0})
	guardrail_box_specs.append({"id": "ChapelForecourt_S", "pos": Vector3(10.6, 27.0, -14.75), "size": Vector3(3.4, 2.4, 0.28), "yaw": 0.0})

	_build_unified_grounded_stair("Stair_26m_30m", "+34m", Vector3(14.8, 26.10, -17.9), Vector3(15.2, 30.00, -22.0), 2.2, 18, 22.5, true, true)
	_build_grounded_terrace("Terrace_30m_Mid", "+34m", Vector3(15.0, 30.00, -23.55), Vector3(3.6, 0.36, 3.25), 0.0, 22.5, col_trim, ["N", "S"])
	guardrail_box_specs.append({"id": "Terrace30m_RailS_W", "pos": Vector3(13.68, 31.1, -21.95), "size": Vector3(1.05, 2.4, 0.28), "yaw": 0.0})
	guardrail_box_specs.append({"id": "Terrace30m_RailS_E", "pos": Vector3(16.52, 31.1, -21.95), "size": Vector3(0.65, 2.4, 0.28), "yaw": 0.0})
	guardrail_box_specs.append({"id": "Terrace30m_RailN_W", "pos": Vector3(13.50, 31.1, -25.15), "size": Vector3(0.65, 2.4, 0.28), "yaw": 0.0})
	guardrail_box_specs.append({"id": "Terrace30m_RailN_E", "pos": Vector3(16.32, 31.1, -25.15), "size": Vector3(1.05, 2.4, 0.28), "yaw": 0.0})
	_build_unified_grounded_stair("Stair_30m_34m", "+34m", Vector3(14.8, 30.00, -25.0), Vector3(14.2, 34.00, -29.1), 2.2, 20, 22.5, true, true)

	# +34.0m Grounded Chapel High Bastion Terrace (W floor extends to 11.20 safely under rising Stair_34m_37m!)
	_build_grounded_terrace("Terrace_34m_ChapelHigh", "+34m", Vector3(13.7, 34.00, -30.8), Vector3(5.0, 0.40, 3.4), 0.0, 22.5, col_trim, ["S", "W"])
	guardrail_box_specs.append({"id": "Terrace34m_RailS_W", "pos": Vector3(12.25, 35.1, -29.1), "size": Vector3(1.75, 2.4, 0.28), "yaw": 0.0})
	guardrail_box_specs.append({"id": "Terrace34m_RailS_E", "pos": Vector3(15.75, 35.1, -29.1), "size": Vector3(1.10, 2.4, 0.28), "yaw": 0.0})
	guardrail_box_specs.append({"id": "Terrace34m_RailW_S", "pos": Vector3(11.65, 35.1, -29.70), "size": Vector3(0.28, 2.4, 1.45), "yaw": 0.0})
	guardrail_box_specs.append({"id": "Terrace34m_RailW_N", "pos": Vector3(11.65, 35.1, -32.42), "size": Vector3(0.28, 2.4, 0.35), "yaw": 0.0})

	# 2) +34.0m -> +37.6m Grounded Stone Arch Bridge Stairway (strictly behind Windmill blades Z <= -31.0!)
	_build_unified_grounded_stair("Stair_34m_37m", "+34m", Vector3(11.8, 34.00, -31.2), Vector3(7.6, 37.60, -32.8), 2.2, 18, 22.5, true, true)

	# 3) Grounded Stone & Heavy Timber Observation Tower North of Windmill (+37.6m -> +41.8m -> +46.0m)
	# Massive carved stone substructure rising from mountain core (Y=22.5m) up to Y=37.6m!
	_add_box(_st_stone, Vector3(9.8, 14.4, 6.4), Vector3(2.8, 29.8, -34.2), 0.0, Color("#9E907C"))
	solid_box_specs.append({"id": "WindmillTowerStoneBase", "tier": "+34m", "shape": "box", "pos": Vector3(2.8, 29.8, -34.2), "size": Vector3(9.8, 14.4, 6.4), "yaw": 0.0})

	# +37.6m Gallery Floor (exact X=4.0..7.6 flush at Stair_34m_37m p1 & Stair_37m_41m p0; clear E/W wing rails)
	_build_grounded_terrace("Terrace_37m_Gallery", "+34m", Vector3(5.8, 37.60, -33.2), Vector3(3.6, 0.36, 4.0), 0.0, 37.0, col_wood, ["E", "W"])
	walkable_box_specs.append({"id": "Terrace37m_StairJoinApron", "pos": Vector3(7.80, 37.22, -33.25), "size": Vector3(0.80, 0.36, 1.90), "yaw": 0.0})
	guardrail_box_specs.append({"id": "Terrace37m_JoinGuardN", "pos": Vector3(7.82, 38.7, -33.85), "size": Vector3(0.56, 2.4, 0.28), "yaw": 0.0})
	guardrail_box_specs.append({"id": "Terrace37m_RailE_N", "pos": Vector3(7.6, 38.7, -34.62), "size": Vector3(0.28, 2.4, 1.45), "yaw": 0.0})
	guardrail_box_specs.append({"id": "Terrace37m_RailE_S", "pos": Vector3(7.6, 38.7, -31.42), "size": Vector3(0.28, 2.4, 0.65), "yaw": 0.0})
	guardrail_box_specs.append({"id": "Terrace37m_RailW_N", "pos": Vector3(4.0, 38.7, -34.72), "size": Vector3(0.28, 2.4, 1.15), "yaw": 0.0})
	guardrail_box_specs.append({"id": "Terrace37m_RailW_S", "pos": Vector3(4.0, 38.7, -31.52), "size": Vector3(0.28, 2.4, 0.80), "yaw": 0.0})

	# Heavy Vertical Timber Corner & Mid Posts capped cleanly to structural heights (no bare floating poles above +41.8m rail!)
	for tz_v in [-36.6, -31.4]:
		var tz := float(tz_v)
		_add_box(_st_wood, Vector3(0.42, 4.9, 0.42), Vector3(-2.6, 39.85, tz), 0.0, col_timber)
		_add_box(_st_wood, Vector3(0.42, 7.1, 0.42), Vector3(1.4, 40.95, tz), 0.0, col_timber)
		_add_box(_st_wood, Vector3(0.42, 8.8, 0.42), Vector3(6.6, 41.80, tz), 0.0, col_timber)
	_add_timber_diagonal_strut(Vector3(-2.6, 37.6, -31.4), Vector3(1.4, 41.8, -31.4), 0.24, col_timber)
	_add_timber_diagonal_strut(Vector3(1.4, 37.6, -36.6), Vector3(6.6, 41.8, -36.6), 0.24, col_timber)
	_add_timber_diagonal_strut(Vector3(1.4, 41.8, -31.4), Vector3(6.6, 46.0, -31.4), 0.24, col_timber)
	_add_timber_diagonal_strut(Vector3(6.6, 37.6, -36.6), Vector3(6.6, 46.0, -31.4), 0.24, col_timber)
	_add_timber_diagonal_strut(Vector3(-2.6, 37.6, -36.6), Vector3(-2.6, 41.8, -31.4), 0.24, col_timber)

	# Flight +37.6m -> +41.8m (Timber-Stone Stairs with Solid Stringer Underbelly + Guardrails)
	_build_unified_grounded_stair("Stair_37m_41m", "+46m", Vector3(4.0, 37.60, -33.0), Vector3(-0.5, 41.80, -33.0), 2.0, 20, 37.4, true, true, true)
	_build_grounded_terrace("Landing_41m_Tower", "+46m", Vector3(-1.7, 41.80, -34.5), Vector3(2.4, 0.36, 4.8), 0.0, 37.4, col_wood, ["E"])
	guardrail_box_specs.append({"id": "Landing41mMidGuard", "pos": Vector3(-0.5, 42.9, -34.18), "size": Vector3(0.28, 2.4, 0.32), "yaw": 0.0})
	guardrail_box_specs.append({"id": "Landing41m_RailE_N", "pos": Vector3(-0.5, 42.9, -36.58), "size": Vector3(0.28, 2.4, 0.80), "yaw": 0.0})
	guardrail_box_specs.append({"id": "Landing41m_RailE_S", "pos": Vector3(-0.5, 42.9, -32.05), "size": Vector3(0.28, 2.4, 0.28), "yaw": 0.0})

	# Flight +41.8m -> +46.0m (arrives flush at West mouth Z=-36.3..-34.3 of +46m deck)
	_build_unified_grounded_stair("Stair_41m_46m", "+46m", Vector3(-0.5, 41.80, -35.3), Vector3(3.4, 46.00, -35.3), 1.85, 20, 37.4, true, true, true)

	_build_grounded_terrace("Summit_46m_ObservationDeck", "+46m", Vector3(5.6, 46.00, -33.8), Vector3(4.4, 0.38, 5.0), 0.0, 45.62, col_wood, ["W_SW"])
	# Custom exact guardrails for +46m deck (leaving ONLY X=3.4, Z=-36.3..-34.3 stair entry open!)
	# North rail: (5.6, -36.3) width 4.6
	_add_box(_st_wood, Vector3(4.6, 1.05, 0.22), Vector3(5.6, 46.52, -36.22), 0.0, col_timber)
	guardrail_box_specs.append({"id": "Deck46RailN", "pos": Vector3(5.6, 47.1, -36.3), "size": Vector3(4.8, 2.4, 0.28), "yaw": 0.0})
	# South rail: (5.6, -31.3) width 4.6
	_add_box(_st_wood, Vector3(4.6, 1.05, 0.22), Vector3(5.6, 46.52, -31.38), 0.0, col_timber)
	guardrail_box_specs.append({"id": "Deck46RailS", "pos": Vector3(5.6, 47.1, -31.3), "size": Vector3(4.8, 2.4, 0.28), "yaw": 0.0})
	# East rail: (7.8, -33.8) depth 5.0
	_add_box(_st_wood, Vector3(0.22, 1.05, 5.0), Vector3(7.72, 46.52, -33.8), 0.0, col_timber)
	guardrail_box_specs.append({"id": "Deck46RailE", "pos": Vector3(7.8, 47.1, -33.8), "size": Vector3(0.28, 2.4, 5.2), "yaw": 0.0})
	# Partial West rail closing Z=-34.3 .. -31.3 (leaving Z=-36.3..-34.3 open for stair!)
	_add_box(_st_wood, Vector3(0.22, 1.05, 3.0), Vector3(3.48, 46.52, -32.8), 0.0, col_timber)
	guardrail_box_specs.append({"id": "Deck46RailWPartial", "pos": Vector3(3.4, 47.1, -32.8), "size": Vector3(0.28, 2.4, 3.1), "yaw": 0.0})
	# Corner posts + lanterns on +46m deck
	for lx in [3.55, 7.65]:
		_add_box(_st_wood, Vector3(0.26, 1.45, 0.26), Vector3(lx, 46.72, -31.45), 0.0, col_timber)
		_add_box(_st_iron, Vector3(0.24, 0.28, 0.24), Vector3(lx, 47.56, -31.45), 0.0, Color("#FFD27A"))

	# Also add a solid stone buttress linking Windmill drum back (-Z) cleanly to Tower at Y=37.6m & Y=42m
	_add_box(_st_stone, Vector3(3.4, 6.2, 2.8), Vector3(3.8, 34.6, -30.5), 0.0, Color("#A49682"))
	solid_box_specs.append({"id": "WindmillTowerButtress", "tier": "+34m", "shape": "box", "pos": Vector3(3.8, 34.6, -30.5), "size": Vector3(3.4, 6.2, 2.8), "yaw": 0.0})


func _build_unified_grounded_stair(
	stair_id: String,
	tier_tag: String,
	p0: Vector3,
	p1: Vector3,
	width_m: float,
	steps: int,
	support_bottom_y: float,
	rail_left: bool,
	rail_right: bool,
	is_timber: bool = false,
	bridge_clear_middle: bool = false
) -> void:
	var span := p1 - p0
	var h_span := Vector2(span.x, span.z)
	var h_len := h_span.length()
	var total_len := span.length()
	var yaw := rad_to_deg(atan2(-span.z, span.x))
	var pitch := rad_to_deg(atan2(span.y, maxf(0.01, h_len)))
	var b_yaw := Basis(Vector3.UP, deg_to_rad(yaw))
	var b_slope := b_yaw * Basis(Vector3.FORWARD, deg_to_rad(-pitch))

	var step_run := h_len / float(steps)
	var step_rise := (p1.y - p0.y) / float(steps)
	var st_target := _st_wood if is_timber else _st_stone
	var col_tread := Color("#8C5D38") if is_timber else Color("#BEB19C")
	var col_support := Color("#5A3820") if is_timber else Color("#9A8B76")
	var col_rail := Color("#6E4626") if is_timber else Color("#D4C8B3")

	for si in range(steps):
		var frac_c := (float(si) + 0.5) / float(steps)
		var frac_top := float(si + 1) / float(steps)
		var xz := Vector2(p0.x, p0.z).lerp(Vector2(p1.x, p1.z), frac_c)
		var y_top := lerpf(p0.y, p1.y, frac_top)
		var tread_thick := maxf(0.24, absf(step_rise) + 0.06)
		var tread_center := Vector3(xz.x, y_top - tread_thick * 0.5, xz.y)
		_add_box_local(st_target, Vector3(step_run + 0.05, tread_thick, width_m), tread_center, yaw, col_tread)

		# Grounded support directly under each stair segment (solid masonry wall, bridge arch span, or timber bents)
		if not is_timber:
			if bridge_clear_middle and si > 1 and si < steps - 2:
				_add_box_local(_st_stone, Vector3(step_run + 0.08, 0.44, width_m - 0.12), Vector3(xz.x, y_top - tread_thick - 0.18, xz.y), yaw, col_support)
			else:
				var sup_h := maxf(0.4, (y_top - tread_thick * 0.5) - support_bottom_y)
				_add_box_local(_st_stone, Vector3(step_run + 0.04, sup_h, width_m - 0.14), Vector3(xz.x, support_bottom_y + sup_h * 0.5, xz.y), yaw, col_support)
				if not bridge_clear_middle and (y_top - p0.y) > 0.65 and sup_h > 0.75:
					var col_sup_h := maxf(0.3, (y_top - tread_thick - 0.12) - support_bottom_y)
					solid_box_specs.append({
						"id": "%s_UnderWall_%d" % [stair_id, si],
						"tier": tier_tag,
						"shape": "box",
						"pos": Vector3(xz.x, support_bottom_y + col_sup_h * 0.5, xz.y),
						"size": Vector3(step_run + 0.04, col_sup_h, width_m - 0.14),
						"yaw": yaw,
						"register_entity": false,
					})
		elif si % 4 == 0 or si == steps - 1:
			var post_h := maxf(0.4, (y_top - 0.12) - support_bottom_y)
			for sz_v in [-width_m * 0.42, width_m * 0.42]:
				var post_p := Vector3(xz.x, support_bottom_y + post_h * 0.5, xz.y) + b_yaw * Vector3(0.0, 0.0, float(sz_v))
				_add_box_local(_st_wood, Vector3(0.24, post_h, 0.24), post_p, yaw, col_support)

	if is_timber:
		# Angled solid timber under-beams connecting support posts
		for sz_v in [-width_m * 0.42, width_m * 0.42]:
			var s_mid := (p0 + p1) * 0.5 + b_yaw * Vector3(0.0, -0.22, float(sz_v))
			_add_box_basis(_st_wood, Vector3(total_len + 0.3, 0.28, 0.22), s_mid, b_slope, col_support)

	# Continuous sloped Layer-1 walkable ramp flush along p0 -> p1 (widened laterally under rails so edge probes never miss)
	walkable_box_specs.append({
		"id": "%s_Ramp" % stair_id,
		"pos": (p0 + p1) * 0.5 + b_slope * Vector3(0.0, -0.11, 0.0),
		"size": Vector3(total_len + 0.22, 0.22, width_m + 0.36),
		"basis": b_slope,
	})

	# Side handrails + continuous sloped Layer-32 guardrails
	var side_flags := []
	if rail_left:
		side_flags.append(-1.0)
	if rail_right:
		side_flags.append(1.0)
	for sgn_v in side_flags:
		var sgn: float = float(sgn_v)
		var off_z := sgn * (width_m * 0.5 + 0.08)
		var rail_mid := (p0 + p1) * 0.5 + b_yaw * Vector3(0.0, 0.92, off_z)
		_add_box_basis(st_target, Vector3(total_len + 0.25, 0.14, 0.18), rail_mid, b_slope, col_rail)
		_add_box_basis(st_target, Vector3(total_len + 0.25, 0.45, 0.14), rail_mid - Vector3(0.0, 0.52, 0.0), b_slope, col_support)
		var n_posts := maxi(3, steps / 5)
		for pi in range(n_posts + 1):
			var tp := float(pi) / float(n_posts)
			var pp := p0.lerp(p1, tp) + b_yaw * Vector3(0.0, 0.48, off_z)
			_add_box_local(st_target, Vector3(0.20, 1.06, 0.20), pp, yaw, col_rail)

		# Upright vertical-sided stepped guardrail segments (b_yaw only, never leaning past p0/p1!)
		var n_rail_segs := maxi(4, int(ceil(h_len / 1.4)))
		var rail_step_h := absf(p1.y - p0.y) / float(n_rail_segs)
		var seg_horiz := h_len / float(n_rail_segs)
		for r_i in range(n_rail_segs):
			var t_m := (float(r_i) + 0.5) / float(n_rail_segs)
			# Trim outer ends slightly inside p0/p1 so side rails never obstruct landings/boardwalk
			var trimmed_len := maxf(0.35, seg_horiz - (0.14 if (r_i == 0 or r_i == n_rail_segs - 1) else 0.0) + 0.08)
			var rail_y_off := 1.45 if bridge_clear_middle else 1.15
			var rail_h := (2.00 + rail_step_h * 0.45) if bridge_clear_middle else (2.30 + rail_step_h * 0.85)
			var rp := p0.lerp(p1, t_m) + b_yaw * Vector3(0.0, rail_y_off, sgn * (width_m * 0.5 + 0.14))
			guardrail_box_specs.append({
				"id": "%s_Rail_%s_%d" % [stair_id, "L" if sgn < 0 else "R", r_i],
				"pos": rp,
				"size": Vector3(trimmed_len, rail_h, 0.24),
				"yaw": yaw,
			})

	stair_bounds_for_blades.append({
		"id": stair_id,
		"tier": tier_tag,
		"p0": p0,
		"p1": p1,
		"width": width_m,
	})


func _build_grounded_terrace(
	terrace_id: String,
	tier_tag: String,
	center_top: Vector3,
	size_xhy: Vector3,
	yaw_deg: float,
	support_bottom_y: float,
	col_top: Color,
	open_edges: Array[String]
) -> void:
	var w := size_xhy.x
	var thick := size_xhy.y
	var d := size_xhy.z
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))

	_add_box_local(_st_stone, Vector3(w, thick, d), center_top - Vector3(0.0, thick * 0.5, 0.0), yaw_deg, col_top)
	walkable_box_specs.append({
		"id": terrace_id,
		"pos": center_top - Vector3(0.0, thick * 0.5, 0.0),
		"size": Vector3(w, thick, d),
		"yaw": yaw_deg,
	})

	var sup_h := maxf(0.2, (center_top.y - thick) - support_bottom_y)
	if sup_h > 0.35:
		_add_box_local(_st_stone, Vector3(w - 0.24, sup_h, d - 0.24), Vector3(center_top.x, support_bottom_y + sup_h * 0.5, center_top.z), yaw_deg, Color("#9A8B76"))
		if sup_h > 2.2:
			solid_box_specs.append({
				"id": terrace_id + "_Pier",
				"tier": tier_tag,
				"shape": "box",
				"pos": Vector3(center_top.x, support_bottom_y + sup_h * 0.5, center_top.z),
				"size": Vector3(w - 0.24, sup_h, d - 0.24),
				"yaw": yaw_deg,
			})

	# Skip standard railings if caller handles custom partial edges (e.g. "W_SW")
	if "W_SW" in open_edges:
		stair_bounds_for_blades.append({"id": terrace_id, "tier": tier_tag, "p0": center_top - Vector3(w * 0.5, 0, d * 0.5), "p1": center_top + Vector3(w * 0.5, 0, d * 0.5), "width": d})
		return

	var edges := [
		{"tag": "N", "local": Vector3(0.0, 0.0, -d * 0.5), "sz": Vector3(w + 0.2, 1.0, 0.22), "gsz": Vector3(w + 0.3, 2.4, 0.26)},
		{"tag": "S", "local": Vector3(0.0, 0.0, d * 0.5),  "sz": Vector3(w + 0.2, 1.0, 0.22), "gsz": Vector3(w + 0.3, 2.4, 0.26)},
		{"tag": "W", "local": Vector3(-w * 0.5, 0.0, 0.0), "sz": Vector3(0.22, 1.0, d + 0.2), "gsz": Vector3(0.26, 2.4, d + 0.3)},
		{"tag": "E", "local": Vector3(w * 0.5, 0.0, 0.0),  "sz": Vector3(0.22, 1.0, d + 0.2), "gsz": Vector3(0.26, 2.4, d + 0.3)},
	]
	for ed in edges:
		var etag := str(ed["tag"])
		if etag in open_edges:
			continue
		var lp := ed["local"] as Vector3
		_add_box_local(_st_stone, ed["sz"] as Vector3, center_top + b * (lp + Vector3(0.0, 0.50, 0.0)), yaw_deg, Color("#D4C8B3"))
		guardrail_box_specs.append({
			"id": "%s_Rail_%s" % [terrace_id, etag],
			"pos": center_top + b * (lp + Vector3(0.0, 1.10, 0.0)),
			"size": ed["gsz"] as Vector3,
			"yaw": yaw_deg,
		})

	stair_bounds_for_blades.append({
		"id": terrace_id,
		"tier": tier_tag,
		"p0": center_top - Vector3(w * 0.5, 0, 0),
		"p1": center_top + Vector3(w * 0.5, 0, 0),
		"width": d,
	})


func compute_windmill_blade_min_clearance(plaza_builder: Node3D) -> Dictionary:
	if plaza_builder == null:
		return {"min_clearance_m": 999.0, "checked_angles": 0}
	var rotor := plaza_builder.find_child("GiantWindmillSailRotor", true, false) as Node3D
	if rotor == null:
		return {"min_clearance_m": 999.0, "checked_angles": 0}
	var hub := rotor.global_position
	var rotor_yaw_rad := rotor.global_rotation.y
	var min_clear := 999.0
	var worst_desc := ""
	var yaw_basis := Basis(Vector3.UP, rotor_yaw_rad)

	for deg_step in range(36):
		var z_ang := deg_to_rad(float(deg_step) * 10.0)
		for bi in range(4):
			var b_ang := z_ang + float(bi) * PI * 0.5
			var rot_b := yaw_basis * Basis(Vector3.BACK, b_ang)
			# Sample along the blade length (r = 1.8m .. 7.6m) and sail width (-0.6..+1.25m)
			for r in [2.0, 3.8, 5.6, 7.6]:
				for sx in [-0.58, 0.32, 1.22]:
					var pt := hub + rot_b * Vector3(sx, r, 0.16)
					for sb in stair_bounds_for_blades:
						var p0 := sb["p0"] as Vector3
						var p1 := sb["p1"] as Vector3
						var hw := float(sb["width"]) * 0.5
						var closest := _closest_pt_on_segment(pt, p0, p1)
						var d := maxf(0.0, pt.distance_to(closest) - hw)
						if d < min_clear:
							min_clear = d
							worst_desc = "%s@deg=%d" % [str(sb["id"]), deg_step * 10]
	return {
		"min_clearance_m": snappedf(min_clear, 0.01),
		"worst_target": worst_desc,
		"checked_angles": 36,
	}


static func _closest_pt_on_segment(p: Vector3, a: Vector3, b: Vector3) -> Vector3:
	var ab := b - a
	var denom := ab.length_squared()
	if denom < 1e-6:
		return a
	var t := clampf((p - a).dot(ab) / denom, 0.0, 1.0)
	return a + ab * t


func set_elevator_target_y(target_y: float, auto_cycle: bool = false) -> void:
	_elevator_auto_cycle = auto_cycle
	_elevator_target_y = clampf(target_y, ELEVATOR_STOPS_Y[0], ELEVATOR_STOPS_Y[2])


func get_elevator_y() -> float:
	return _elevator_y


func is_elevator_moving() -> bool:
	return absf(_elevator_y - _elevator_target_y) > 0.06


func get_current_stop_idx() -> int:
	if is_elevator_moving():
		return -1
	for i in range(ELEVATOR_STOPS_Y.size()):
		if absf(_elevator_y - ELEVATOR_STOPS_Y[i]) <= 0.12:
			return i
	return -1


func step_elevator(dt: float, speed_mps: float = 5.5) -> float:
	var prev_y := _elevator_y
	if _elevator_auto_cycle:
		_anim_time += dt
		_elevator_y = 12.56 + sin(_anim_time * 0.45) * 4.5
	else:
		_elevator_y = move_toward(_elevator_y, _elevator_target_y, speed_mps * dt)
	var dy := _elevator_y - prev_y
	_sync_elevator_transforms_and_gates()
	return dy


func _sync_elevator_transforms_and_gates() -> void:
	if elevator_platform_body != null and is_instance_valid(elevator_platform_body):
		elevator_platform_body.position.y = _elevator_y
	if _elevator_guard_body != null and is_instance_valid(_elevator_guard_body):
		_elevator_guard_body.position.y = _elevator_y
	if _external_elevator_car != null and is_instance_valid(_external_elevator_car):
		_external_elevator_car.position.y = _elevator_y - 0.28
	if _counterweight_mesh != null and is_instance_valid(_counterweight_mesh):
		_counterweight_mesh.position.y = 24.4 - _elevator_y

	var stop_idx := get_current_stop_idx()
	# Car gates open ONLY when parked at the matching landing
	if _car_gate_south != null:
		_car_gate_south.disabled = (stop_idx == 0)
	if _car_gate_west != null:
		_car_gate_west.disabled = (stop_idx == 1 or stop_idx == 2)
	# Landing shaft safety gates open ONLY when elevator car is parked at that landing!
	if _shaft_gate_0m != null:
		_shaft_gate_0m.disabled = (stop_idx == 0)
	if _shaft_gate_12m != null:
		_shaft_gate_12m.disabled = (stop_idx == 1)
	if _shaft_gate_24m != null:
		_shaft_gate_24m.disabled = (stop_idx == 2)


func _make_box_col(sz: Vector3, pos: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	cs.position = pos
	return cs


# ---------------------------------------------------------------------------
# Audit Stage & Helpers (unchanged compatibility)
# ---------------------------------------------------------------------------
func _set_plaza_clutter_hidden(hidden: bool) -> void:
	var p := get_parent()
	if p == null:
		return
	var plaza := p.get_node_or_null("Stage3A_PlazaAndHorizon")
	if plaza == null:
		return
	for sub_name in ["MarketTentsPropsAndTrees", "ChibiVillagers"]:
		var node := plaza.find_child(sub_name, true, false) as Node3D
		if node != null:
			node.visible = not hidden


func build_lina_mia_audit_stage() -> Dictionary:
	clear_lina_mia_audit_stage()
	_set_plaza_clutter_hidden(true)
	_audit_stage_root = _make_child("Stage3DLinaMiaAnimAuditStage", _world_root)

	var st_stage := _begin_st()
	_add_box(st_stage, Vector3(13.6, 0.65, 2.2), Vector3(-0.2, 24.32, 3.0), 0.0, Color("#BEB19C"))
	_add_box(st_stage, Vector3(14.0, 0.08, 2.5), Vector3(-0.2, 23.98, 5.4), 0.0, Color("#D2C4AD"))
	_commit_st(st_stage, "AuditDaisTerraceMesh", _audit_stage_root, _stone_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)

	var char_specs := [
		{"id": "lina", "path": GLB_LINA, "z": 3.0, "y": 24.65},
		{"id": "mia",  "path": GLB_MIA,  "z": 5.4, "y": 24.02},
	]
	var records: Array[Dictionary] = []

	for row_spec in char_specs:
		var cid := str(row_spec["id"])
		var glb_path := str(row_spec["path"])
		var row_z := float(row_spec["z"])
		var row_y := float(row_spec["y"])
		var rest_pose := _capture_idle_rest_transforms(glb_path)

		for col_i in range(ANIMS_7.size()):
			var anim_name := ANIMS_7[col_i]
			var px := lerpf(-4.8, 4.8, float(col_i) / float(ANIMS_7.size() - 1))
			var inst := PlazaBuilderScript.load_glb_node(glb_path)
			if inst == null:
				continue
			inst.name = "Audit_%s_%s" % [cid, anim_name]
			inst.position = Vector3(px, row_y, row_z)
			inst.rotation_degrees.y = 10.0
			_audit_stage_root.add_child(inst)
			VoxelTownBuilderScript.apply_voxel_material_standards(inst, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)

			var ap := _find_animation_player(inst)
			var played := false
			var clip_len := 0.0
			var sample_t := 0.0
			if ap != null and ap.has_animation(anim_name):
				var anim_res := ap.get_animation(anim_name)
				clip_len = anim_res.length if anim_res != null else 0.8
				sample_t = clampf(clip_len * ANIM_SAMPLE_FRACS[col_i], 0.04, maxf(0.05, clip_len - 0.04))
				ap.play(anim_name)
				ap.seek(sample_t, true)
				ap.advance(0.0)
				ap.pause()
				played = true

			var delta_info := _measure_pose_delta(inst, rest_pose)
			records.append({
				"actor": cid,
				"anim": anim_name,
				"pos": [snappedf(px, 0.01), snappedf(row_y, 0.01), snappedf(row_z, 0.01)],
				"anim_played": played,
				"clip_len_sec": snappedf(clip_len, 0.001),
				"sample_t_sec": snappedf(sample_t, 0.001),
				"max_rot_delta_deg": delta_info["max_rot_delta_deg"],
				"max_pos_delta_m": delta_info["max_pos_delta_m"],
				"moved_parts": delta_info["moved_parts"],
			})

	return {
		"stage_pos": [-0.2, 24.02, 4.2],
		"animations_expected": ANIMS_7,
		"total_slots": records.size(),
		"records": records,
	}


func clear_lina_mia_audit_stage() -> void:
	_set_plaza_clutter_hidden(false)
	if _audit_stage_root != null and is_instance_valid(_audit_stage_root):
		_audit_stage_root.queue_free()
		_audit_stage_root = null


func _capture_idle_rest_transforms(glb_path: String) -> Dictionary:
	var tmp := PlazaBuilderScript.load_glb_node(glb_path)
	if tmp == null:
		return {}
	_audit_stage_root.add_child(tmp)
	var ap := _find_animation_player(tmp)
	if ap != null and ap.has_animation("idle"):
		ap.play("idle")
		ap.seek(0.0, true)
		ap.advance(0.0)
		ap.pause()
	var parts := _collect_parts(tmp)
	var out: Dictionary = {}
	for k in parts.keys():
		var nd := parts[k] as Node3D
		out[k] = {"pos": nd.position, "rot": nd.rotation_degrees}
	_audit_stage_root.remove_child(tmp)
	tmp.queue_free()
	return out


func _measure_pose_delta(inst: Node3D, rest_pose: Dictionary) -> Dictionary:
	var parts := _collect_parts(inst)
	var max_rot := 0.0
	var max_pos := 0.0
	var moved := 0
	for k in parts.keys():
		if not rest_pose.has(k):
			continue
		var nd := parts[k] as Node3D
		var ref := rest_pose[k] as Dictionary
		var r0 := ref["rot"] as Vector3
		var p0 := ref["pos"] as Vector3
		var dr := (nd.rotation_degrees - r0).length()
		var dp := (nd.position - p0).length()
		max_rot = maxf(max_rot, dr)
		max_pos = maxf(max_pos, dp)
		if dr > 0.5 or dp > 0.005:
			moved += 1
	return {
		"max_rot_delta_deg": snappedf(max_rot, 0.1),
		"max_pos_delta_m": snappedf(max_pos, 0.001),
		"moved_parts": moved,
	}


func _collect_parts(root: Node) -> Dictionary:
	var found: Dictionary = {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		if cur is Node3D and str(cur.name).begins_with("Part_"):
			found[str(cur.name)] = cur
		for ch in cur.get_children():
			stack.append(ch)
	return found


func _find_animation_player(root: Node) -> AnimationPlayer:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		if cur is AnimationPlayer:
			return cur as AnimationPlayer
		for ch in cur.get_children():
			stack.append(ch)
	return null


func _apply_subtle_cool_tint(root: Node, mult: Color) -> void:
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
	st.set_color(col.srgb_to_linear())
	st.set_normal(n)
	st.add_vertex(p0)
	st.add_vertex(p2)
	st.add_vertex(p1)
	st.add_vertex(p0)
	st.add_vertex(p3)
	st.add_vertex(p2)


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


func _build_east_ridge_foliage_and_terraces() -> void:
	var st_moss := _begin_st()
	var col_moss := Color("#4B7E38")
	var col_moss_lit := Color("#5F9246")
	var col_ivy := Color("#3B6A2E")
	var col_rock_lit := Color("#BE8346")
	var col_rock_deep := Color("#986130")

	var shelves: Array[Array] = [
		[31.2, 26.8, 12.0, 5.4, 4.2, 6.0, 8.0],
		[35.4, 28.4, 14.5, 6.2, 4.6, 8.5, -6.0],
		[39.0, 27.6, 9.5,  5.6, 5.4, 7.2, 10.0],
		[34.0, 22.8, 18.8, 4.8, 4.2, 6.0, -8.0],
		[38.2, 19.6, 17.5, 5.4, 4.6, 7.5, 6.0],
		[32.2, 21.8, 21.2, 5.2, 3.8, 6.8, -6.0],
		[36.4, 24.4, 21.4, 5.6, 4.0, 7.2, 8.0],
		[34.2, 18.2, 22.8, 5.0, 3.8, 6.4, -4.0],
		[32.6, 14.2, 21.8, 4.6, 4.0, 5.5, -10.0],
		[36.4, 10.4, 22.8, 5.2, 4.4, 6.0, 12.0],
		[29.8, 5.4,  24.6, 4.4, 3.8, 5.0, -5.0],
		[33.8, 4.2,  26.2, 5.0, 4.2, 4.4, 8.0],
	]
	for si in range(shelves.size()):
		var sd := shelves[si] as Array
		var sx := float(sd[0])
		var sy := float(sd[1])
		var sz := float(sd[2])
		var sw := float(sd[3])
		var sd_z := float(sd[4])
		var sh := float(sd[5])
		var syaw := float(sd[6])
		_add_box_local(st_moss, Vector3(sw, sh, sd_z), Vector3(sx, sy - sh * 0.5, sz), syaw, col_rock_lit if si % 2 == 0 else col_rock_deep)
		_add_box_local(st_moss, Vector3(sw * 0.94, 0.52, sd_z * 0.94), Vector3(sx, sy + 0.16, sz), syaw, col_moss_lit if si % 2 == 0 else col_moss)
		_add_box_local(st_moss, Vector3(0.45, 2.4, 1.3), Vector3(sx - sw * 0.48, sy - 1.2, sz + 0.3), syaw, col_ivy)

	_commit_st(st_moss, "Stage3EEastRidgeTerracesMesh", _links_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)

	var east_pines: Array[Array] = [
		[27.4, 23.6, -2.5, 1.05], [30.2, 23.8, 4.2, 1.18],  [32.4, 26.8, 11.2, 1.24],
		[36.0, 28.5, 14.0, 1.30], [39.2, 27.6, 8.5, 1.22],  [38.8, 28.4, 18.2, 1.16],
		[34.2, 22.8, 18.8, 1.12], [38.2, 19.6, 17.6, 1.14], [32.6, 14.2, 21.8, 1.06],
		[36.2, 10.4, 22.8, 1.10], [27.2, 4.8,  22.5, 1.02], [29.8, 5.4,  24.6, 1.12],
		[33.8, 4.2,  26.2, 1.18], [31.2, 2.2,  27.8, 1.05], [32.2, 21.8, 21.2, 1.14],
		[36.4, 24.4, 21.4, 1.20], [27.4, 3.2,  25.8, 1.04],
	]
	for pi in range(east_pines.size()):
		var pd := east_pines[pi] as Array
		var inst := PlazaBuilderScript.load_glb_node(GLB_PINE_TREE)
		if inst == null:
			continue
		inst.name = "EastCliffPine_%d" % pi
		inst.position = Vector3(float(pd[0]), float(pd[1]) - 0.15, float(pd[2]))
		inst.rotation_degrees.y = float(pi) * 41.0
		inst.scale = Vector3.ONE * float(pd[3])
		_links_root.add_child(inst)
		VoxelTownBuilderScript.apply_voxel_material_standards(inst, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		_tint_pine_subtree(inst, Color(0.72, 0.90, 0.72, 1.0))


func _tint_pine_subtree(root: Node, mult: Color) -> void:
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


func optimize_full_city(town_root: Node3D) -> Dictionary:
	if town_root == null:
		return {}
	var old_batch := town_root.get_node_or_null("Stage3EMultiMeshBatches")
	if old_batch != null:
		town_root.remove_child(old_batch)
		old_batch.queue_free()

	var batch_root := Node3D.new()
	batch_root.name = "Stage3EMultiMeshBatches"
	town_root.add_child(batch_root)

	var omnilights_tuned := 0
	var groups: Dictionary = {}
	var prefixes_tree: Array[String] = ["CliffPine", "CliffEdgePine", "CrownPine", "WheatCrestPine", "WheatGrovePine", "WestBridgePine", "WestQuayPine", "EastCliffPine", "BridgeWestWheat"]
	var prefixes_scatter: Array[String] = ["PlazaFlowerBarrel", "PlazaEdgeGrass"]
	var market_node := town_root.find_child("MarketTentsPropsAndTrees", true, false) as Node3D

	var stack: Array[Node] = [town_root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		if cur == batch_root:
			continue
		if cur is OmniLight3D:
			var ol := cur as OmniLight3D
			ol.shadow_enabled = false
			ol.distance_fade_enabled = true
			ol.distance_fade_begin = 32.0
			ol.distance_fade_length = 12.0
			omnilights_tuned += 1
		elif cur is MeshInstance3D and cur.name != "ContactShadowDisc":
			var mi := cur as MeshInstance3D
			var batch_tag := _match_batch_tag(mi, town_root, prefixes_tree, prefixes_scatter)
			if not batch_tag.is_empty() and mi.mesh != null:
				var is_scatter := (batch_tag == "scatter")
				var target_parent := market_node if (is_scatter and market_node != null) else batch_root
				var rel_xf := _compute_relative_transform(mi, target_parent)
				var surf_cnt := mi.mesh.get_surface_count()
				var mat_sig := ""
				var mats: Array[Material] = []
				for si in range(surf_cnt):
					var m := mi.get_active_material(si)
					mats.append(m)
					if m is StandardMaterial3D:
						var sm := m as StandardMaterial3D
						mat_sig += sm.albedo_color.to_html(false) + "_"
					elif m != null:
						mat_sig += str(m.get_rid().get_id()) + "_"
				var sh_mode := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if (is_scatter or rel_xf.origin.z < -28.0) else mi.cast_shadow
				var gkey := "%d|%s|%d|%d" % [mi.mesh.get_rid().get_id(), mat_sig, int(sh_mode), 1 if is_scatter else 0]
				if not groups.has(gkey):
					groups[gkey] = {
						"mesh": mi.mesh,
						"mats": mats,
						"shadow": sh_mode,
						"small_scatter": is_scatter,
						"target_parent": target_parent,
						"items": [],
					}
				(groups[gkey]["items"] as Array).append({"mi": mi, "xform": rel_xf})
		for ch in cur.get_children():
			stack.append(ch)

	var batches_created := 0
	var instances_batched := 0
	for gkey in groups.keys():
		var g := groups[gkey] as Dictionary
		var items := g["items"] as Array
		if items.size() < 2:
			continue
		var src_mesh := g["mesh"] as Mesh
		var mats := g["mats"] as Array
		var is_scatter := bool(g["small_scatter"])
		var target_parent := g["target_parent"] as Node3D
		var sh_mode: GeometryInstance3D.ShadowCastingSetting = g["shadow"]

		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.instance_count = items.size()
		if mats.size() == 1:
			mm.mesh = src_mesh
		else:
			var dup_mesh := src_mesh.duplicate() as Mesh
			for si in range(mini(mats.size(), dup_mesh.get_surface_count())):
				if mats[si] != null:
					dup_mesh.surface_set_material(si, mats[si])
			mm.mesh = dup_mesh

		for ii in range(items.size()):
			var it := items[ii] as Dictionary
			mm.set_instance_transform(ii, it["xform"] as Transform3D)
			var orig_mi := it["mi"] as MeshInstance3D
			orig_mi.visible = false
			orig_mi.queue_free()

		var mmi := MultiMeshInstance3D.new()
		mmi.name = "MMBatch_%d" % batches_created
		mmi.multimesh = mm
		if mats.size() == 1 and mats[0] != null:
			mmi.material_override = mats[0]
		mmi.cast_shadow = sh_mode
		mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if is_scatter:
			mmi.visibility_range_end = 75.0
		target_parent.add_child(mmi)
		batches_created += 1
		instances_batched += items.size()

	return {
		"multimesh_batches": batches_created,
		"instances_batched": instances_batched,
		"omnilights_tuned": omnilights_tuned,
	}


func _match_batch_tag(mi: MeshInstance3D, stop_root: Node, tree_prefixes: Array[String], scatter_prefixes: Array[String]) -> String:
	var cur: Node = mi
	while cur != null and cur != stop_root:
		var nm := str(cur.name)
		for p in tree_prefixes:
			if nm.begins_with(p):
				return "tree"
		for p in scatter_prefixes:
			if nm.begins_with(p):
				return "scatter"
		cur = cur.get_parent()
	return ""


func _compute_relative_transform(node: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != root:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf
