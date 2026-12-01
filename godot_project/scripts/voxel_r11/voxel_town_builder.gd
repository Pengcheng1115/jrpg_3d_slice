extends Node3D
class_name VoxelTownBuilder

## Round 18 Xenoblade Chronicles 2 (Alba Cavanich / Argentum) 5-Tier Vertical Main City
## + 4-Way Square District Expansion Builder (Stage 1A).
##
## Features:
##   - 5-Tier Z-axis Vertical City inside [-54, +54]:
##       T0 ( 0.00m): Cross-Vaulted Arcade Underpass (4.35m+ headroom), South/North/East/West Gates,
##                   West/East Canals + 3 Stone Arch Bridges + 3 Waterwheels, Weapon Smith & Mia Bakery.
##       T1 (+5.00m): Commercial Ring Terraces (Item/Alchemy Shop, Tavern/Inn, Promenade Arch, Tributary Channel).
##       T2 (+10.00m): Central Windbell Fountain Plaza (Morris) + Walkable West & East Overpass Skybridges
##                   to Manor/Clocktower and Adventurer Guild HQ.
##       T3 (+16.00m): Upper Sacred Sanctuary Terrace (Grand Cathedral + Windbell Monument) via Triumphal Stairs.
##       T4 (+22.00m): Crown Sky-Windmill Terrace & Cantilevered Glide Launch Pier (glide >= 42.0m horizontal).
##   - Strict exact modular stair generator _build_exact_modular_stair() (0.25m integer steps, zero overhang/gaps,
##     solid sloped masonry stringers to y_base, exact-slope pillars & handrails, 2-part convex walkable ramp).
##   - 2 Multi-stop Outdoor Mechanical Wind Lifts (city_lift_lower [0,5,10], city_lift_upper [10,16,22]).
##   - occluder_fade_nodes for Stage 1B native GeometryInstance3D.transparency anti-occlusion.
##   - 4-Way Square Districts (X, Z in [-128, +128], zero ring lake):
##       East  (X in [+56, +124]): 3-Tier Terraced Farmland & Windmills (0 -> +2.5 -> +5.0m)
##       West  (X in [-124, -56]): 3-Tier Ancient Forest, Waterfall Stream & Mossy Ruins (0 -> +3.0 -> +6.0m)
##       South (Z in [+56, +124]): Merchant Caravan Road, Square Stone Harbor & 3 Parallel Piers (z=+100..+122) + Ocean
##       North (Z in [-124, -56]): Highland Pasture & Stone Watchpost Tower (0 -> +4.0 -> +8.0 -> +11.5m)
##   - 8 Openable Outdoor Treasure Chests (with hinged lid_node), 6 Rest Benches, 6 Functional Interior Doors,
##     30 Living Outdoor NPCs (27 patrolling, >= 2.0m clear of doormats), zero-duplicate shared materials.

const MANIFEST_PATH := "res://assets/voxel_r11/voxel_manifest.json"
const PALETTE_TEX_PATH := "res://assets/voxel_r11/palette_v5_8x8.png"
const VOXEL_SIZE_M := 0.04

const TIER0_HEIGHT_M := 0.00
const TIER1_HEIGHT_M := 5.00
const TIER2_HEIGHT_M := 10.00
const TIER3_HEIGHT_M := 16.00
const TIER4_HEIGHT_M := 22.00
const TERRACE_HEIGHT_M := TIER2_HEIGHT_M
const WALL_HEIGHT_M := 4.50
const CHUNK_SIZE_M := 140.0

const CITY_HALF_EXTENT := 54.0
const WORLD_WALK_BOUND := 126.0

const DEFAULT_ASSETS := {
	# Buildings (24)
	"windmill_tower_vox": "res://assets/voxel_r11/buildings/windmill_tower_vox.glb",
	"windmill_blades_vox": "res://assets/voxel_r11/buildings/windmill_blades_vox.glb",
	"bakery_vox": "res://assets/voxel_r11/buildings/bakery_vox.glb",
	"west_house_vox": "res://assets/voxel_r11/buildings/west_house_vox.glb",
	"bg_cottage_vox": "res://assets/voxel_r11/buildings/bg_cottage_vox.glb",
	"north_gate_vox": "res://assets/voxel_r11/buildings/north_gate_vox.glb",
	"fountain_vox": "res://assets/voxel_r11/buildings/fountain_vox.glb",
	"tavern_inn_vox": "res://assets/voxel_r11/buildings/tavern_inn_vox.glb",
	"blacksmith_forge_vox": "res://assets/voxel_r11/buildings/blacksmith_forge_vox.glb",
	"mayor_manor_vox": "res://assets/voxel_r11/buildings/mayor_manor_vox.glb",
	"herbalist_shop_vox": "res://assets/voxel_r11/buildings/herbalist_shop_vox.glb",
	"south_gate_vox": "res://assets/voxel_r11/buildings/south_gate_vox.glb",
	"city_wall_seg_vox": "res://assets/voxel_r11/buildings/city_wall_seg_vox.glb",
	"corner_watchtower_vox": "res://assets/voxel_r11/buildings/corner_watchtower_vox.glb",
	"clock_tower_vox": "res://assets/voxel_r11/buildings/clock_tower_vox.glb",
	"windbell_chapel_vox": "res://assets/voxel_r11/buildings/windbell_chapel_vox.glb",
	"guild_hall_vox": "res://assets/voxel_r11/buildings/guild_hall_vox.glb",
	"garrison_barracks_vox": "res://assets/voxel_r11/buildings/garrison_barracks_vox.glb",
	"granary_mill_vox": "res://assets/voxel_r11/buildings/granary_mill_vox.glb",
	"townhouse_tall_vox": "res://assets/voxel_r11/buildings/townhouse_tall_vox.glb",
	"grand_cathedral_vox": "res://assets/voxel_r11/buildings/grand_cathedral_vox.glb",
	"windbell_monument_vox": "res://assets/voxel_r11/buildings/windbell_monument_vox.glb",
	"knights_library_hq_vox": "res://assets/voxel_r11/buildings/knights_library_hq_vox.glb",
	"alchemy_observatory_vox": "res://assets/voxel_r11/buildings/alchemy_observatory_vox.glb",
	# Props (20)
	"oak_tree_vox": "res://assets/voxel_r11/props/oak_tree_vox.glb",
	"pine_tree_vox": "res://assets/voxel_r11/props/pine_tree_vox.glb",
	"street_lamp_vox": "res://assets/voxel_r11/props/street_lamp_vox.glb",
	"bench_vox": "res://assets/voxel_r11/props/bench_vox.glb",
	"bakery_sign_vox": "res://assets/voxel_r11/props/bakery_sign_vox.glb",
	"barrel_flowers_vox": "res://assets/voxel_r11/props/barrel_flowers_vox.glb",
	"stone_balustrade_vox": "res://assets/voxel_r11/props/stone_balustrade_vox.glb",
	"wood_fence_vox": "res://assets/voxel_r11/props/wood_fence_vox.glb",
	"plaza_paver_tile_vox": "res://assets/voxel_r11/props/plaza_paver_tile_vox.glb",
	"grass_patch_vox": "res://assets/voxel_r11/props/grass_patch_vox.glb",
	"market_stall_blue_vox": "res://assets/voxel_r11/props/market_stall_blue_vox.glb",
	"market_stall_amber_vox": "res://assets/voxel_r11/props/market_stall_amber_vox.glb",
	"merchant_wagon_vox": "res://assets/voxel_r11/props/merchant_wagon_vox.glb",
	"stone_bridge_vox": "res://assets/voxel_r11/props/stone_bridge_vox.glb",
	"waterwheel_vox": "res://assets/voxel_r11/props/waterwheel_vox.glb",
	"stone_well_vox": "res://assets/voxel_r11/props/stone_well_vox.glb",
	"tavern_table_set_vox": "res://assets/voxel_r11/props/tavern_table_set_vox.glb",
	"wheat_field_vox": "res://assets/voxel_r11/props/wheat_field_vox.glb",
	"banner_arch_vox": "res://assets/voxel_r11/props/banner_arch_vox.glb",
	"voxel_windbell_glider": "res://assets/voxel_r11/props/voxel_windbell_glider.glb",
	# Workshop Props
	"int_bakery_oven_vox": "res://assets/voxel_r11/interiors/int_bakery_oven_vox.glb",
	"int_display_counter_vox": "res://assets/voxel_r11/interiors/int_display_counter_vox.glb",
	"int_pastry_table_vox": "res://assets/voxel_r11/interiors/int_pastry_table_vox.glb",
	"int_forge_hearth_anvil_vox": "res://assets/voxel_r11/interiors/int_forge_hearth_anvil_vox.glb",
	"int_weapon_rack_vox": "res://assets/voxel_r11/interiors/int_weapon_rack_vox.glb",
	"int_quest_board_vox": "res://assets/voxel_r11/interiors/int_quest_board_vox.glb",
	"int_guild_counter_vox": "res://assets/voxel_r11/interiors/int_guild_counter_vox.glb",
	"int_tactical_table_vox": "res://assets/voxel_r11/interiors/int_tactical_table_vox.glb",
	"int_alchemy_cauldron_orrery_vox": "res://assets/voxel_r11/interiors/int_alchemy_cauldron_orrery_vox.glb",
	"int_alchemy_shelf_vox": "res://assets/voxel_r11/interiors/int_alchemy_shelf_vox.glb",
	"int_herb_drying_planter_vox": "res://assets/voxel_r11/interiors/int_herb_drying_planter_vox.glb",
	"int_study_desk_vox": "res://assets/voxel_r11/interiors/int_study_desk_vox.glb",
	"int_millstone_gear_vox": "res://assets/voxel_r11/interiors/int_millstone_gear_vox.glb",
	"int_grain_sacks_crates_vox": "res://assets/voxel_r11/interiors/int_grain_sacks_crates_vox.glb",
	"int_armor_stand_vox": "res://assets/voxel_r11/interiors/int_armor_stand_vox.glb",
	# NPCs (6)
	"npc_guard_vox": "res://assets/voxel_r11/npcs/npc_guard_vox.glb",
	"npc_villager_m_vox": "res://assets/voxel_r11/npcs/npc_villager_m_vox.glb",
	"npc_villager_f_vox": "res://assets/voxel_r11/npcs/npc_villager_f_vox.glb",
	"npc_merchant_vox": "res://assets/voxel_r11/npcs/npc_merchant_vox.glb",
	"npc_scholar_nun_vox": "res://assets/voxel_r11/npcs/npc_scholar_nun_vox.glb",
	"npc_bard_child_vox": "res://assets/voxel_r11/npcs/npc_bard_child_vox.glb",
}

const BUILDING_IDS := [
	"windmill_tower_vox", "windmill_blades_vox", "bakery_vox", "west_house_vox",
	"bg_cottage_vox", "north_gate_vox", "fountain_vox", "tavern_inn_vox",
	"blacksmith_forge_vox", "mayor_manor_vox", "herbalist_shop_vox",
	"south_gate_vox", "city_wall_seg_vox", "corner_watchtower_vox",
	"clock_tower_vox", "windbell_chapel_vox", "guild_hall_vox",
	"garrison_barracks_vox", "granary_mill_vox", "townhouse_tall_vox",
	"grand_cathedral_vox", "windbell_monument_vox", "knights_library_hq_vox",
	"alchemy_observatory_vox",
]

# Crisp square fortress perimeter [-54, +54] (corners clockwise from +Z/+X)
const CITY_WALL_VERTICES: Array[Vector2] = [
	Vector2(54.0, 54.0),    # V0: SE Corner Watchtower
	Vector2(54.0, -54.0),   # V1: NE Corner Watchtower
	Vector2(-54.0, -54.0),  # V2: NW Corner Watchtower
	Vector2(-54.0, 54.0),   # V3: SW Corner Watchtower
]

# Clean city canals connecting West District forest stream -> Harbor Sea & East Canal -> Harbor Sea
const WEST_CANAL_POINTS: Array[Vector2] = [
	Vector2(-66.0, -16.0),
	Vector2(-36.0, -16.0),
	Vector2(-36.0, 100.5),
]
const EAST_CANAL_POINTS: Array[Vector2] = [
	Vector2(38.0, 18.0),
	Vector2(38.0, 100.5),
]
const CANAL_WIDTH := 3.6
const EAST_CANAL_WIDTH := 3.4
const CANAL_BED_Y := -0.56
const CANAL_WATER_Y := -0.14
const SEA_WATER_Y := -0.35
const SEA_COAST_Z := 100.0
const BRIDGE_POS := Vector3(-36.0, 0.0, 0.0)

const NORTH_ROAD_POINTS: Array[Vector2] = [
	Vector2(0.0, -54.0),
	Vector2(0.0, -75.0),
	Vector2(0.0, -83.0),
	Vector2(0.0, -96.0),
	Vector2(0.0, -104.0),
]
const EAST_ROAD_POINTS: Array[Vector2] = [
	Vector2(54.0, 0.0),
	Vector2(75.0, 0.0),
	Vector2(81.0, 0.0),
	Vector2(101.0, 0.0),
	Vector2(107.0, 0.0),
	Vector2(118.0, 0.0),
]
const WEST_ROAD_POINTS: Array[Vector2] = [
	Vector2(-54.0, 0.0),
	Vector2(-75.0, 0.0),
	Vector2(-82.0, 0.0),
	Vector2(-101.0, 6.0),
	Vector2(-108.0, 6.0),
	Vector2(-118.0, 6.0),
]
const SOUTH_ROAD_POINTS: Array[Vector2] = [
	Vector2(0.0, 54.0),
	Vector2(0.0, 99.5),
]

# Globally unique shared materials (never duplicated per mesh/tile)
static var _cached_palette_tex: Texture2D = null
static var _shared_voxel_mat: StandardMaterial3D = null
static var _shared_voxel_no_vc_mat: StandardMaterial3D = null
static var _shared_procedural_vc_mat: Material = null
static var _shared_canal_water_mat: Material = null
static var _shared_lake_water_mat: Material = null
static var _shared_lantern_glow_mat: ShaderMaterial = null
static var _shared_cathedral_mat: StandardMaterial3D = null
static var _shared_muted_paver_mat: StandardMaterial3D = null

var manifest_data: Dictionary = {}
var assets_by_id: Dictionary = {}

# Public references wired into MorningwindPlazaVoxelController & VoxelEnvironmentRig
var windmill_tower: Node3D = null
var windmill_blades: Node3D = null
var windmill_blades_all: Array[Node3D] = []
var waterwheel_node: Node3D = null
var waterwheels_all: Array[Node3D] = []
var waterwheel_axis: Vector3 = Vector3.RIGHT
var bakery_node: Node3D = null
var tavern_node: Node3D = null
var blacksmith_node: Node3D = null
var granary_node: Node3D = null
var manor_node: Node3D = null
var herbalist_node: Node3D = null
var fountain_node: Node3D = null
var clock_tower_node: Node3D = null
var chapel_node: Node3D = null
var guild_hall_node: Node3D = null
var barracks_node: Node3D = null
var cathedral_node: Node3D = null
var monument_node: Node3D = null
var knights_library_node: Node3D = null
var observatory_node: Node3D = null
var south_gate_node: Node3D = null
var north_gate_node: Node3D = null
var east_gate_node: Node3D = null
var west_gate_node: Node3D = null
var north_exit_area: Area3D = null

var chimney_world_pos: Vector3 = Vector3(28.2, 4.4, 25.5)
var chimney_positions: Array[Dictionary] = []
var forge_fire_world_pos: Vector3 = Vector3(-18.8, 1.0, 25.0)
var fountain_world_pos: Vector3 = Vector3(0.0, TIER2_HEIGHT_M, -2.0)
var waterfall_spray_pos: Vector3 = Vector3(-80.0, 0.40, -16.0)

var morris_world_pos: Vector3 = Vector3(3.2, TIER2_HEIGHT_M, 3.2)
var mia_world_pos: Vector3 = Vector3(21.8, 0.0, 26.0)
var baron_world_pos: Vector3 = Vector3(-3.6, 0.0, -47.0)
var lina_world_pos: Vector3 = Vector3(3.4, 0.0, -47.5)

var north_gate_world_pos: Vector3 = Vector3(0.0, 0.0, -54.0)
var north_gate_yaw_deg: float = 0.0
var south_gate_world_pos: Vector3 = Vector3(0.0, 0.0, 54.0)
var east_gate_world_pos: Vector3 = Vector3(54.0, 0.0, 0.0)
var west_gate_world_pos: Vector3 = Vector3(-54.0, 0.0, 0.0)
var north_return_world_pos: Vector3 = Vector3(0.0, 0.0, -44.5)
var north_return_yaw_rad: float = 0.0

# Round 18 Contracts
var stair_climb_waypoints: Dictionary = {}
var outer_district_waypoints: Dictionary = {}
var south_causeway_waypoints: Array[Dictionary] = []
var south_causeway_pier_waypoints: Array[Dictionary] = []
var open_workshops: Array[Dictionary] = []
var glide_launch_pos: Vector3 = Vector3(-26.2, TIER4_HEIGHT_M, -18.0)
var glide_target_pos: Vector3 = Vector3(21.0, TIER1_HEIGHT_M, 11.5)
var glide_route: Dictionary = {}
var outdoor_npc_specs: Array[Dictionary] = []
var outdoor_lifts: Array[Dictionary] = []
var occluder_fade_nodes: Array[Node3D] = []
var outdoor_mood_lights: Array[Dictionary] = []
var outdoor_chests: Array[Dictionary] = []
var interactive_seats: Array[Dictionary] = []
var zone_boxes: Array[Dictionary] = []
var zone_plaques: Array[Dictionary] = []
var zone_polygons: Array[Dictionary] = []
var bridge_specs: Array[Dictionary] = []
var stair_specs: Array[Dictionary] = []
var flora_cluster_count: int = 0
var countryside_farm_buildings: Array[Dictionary] = []
var wheat_patch_centers: Array[Vector2] = []

var registered_obstacles: Array[Dictionary] = []
var interior_doors: Array[Dictionary] = []
var building_count: int = 0
var chunked_multimesh_count: int = 0
var shadow_off_multimesh_count: int = 0
var lamp_light_count: int = 0

var _ground_root: Node3D = null
var _terrace_root: Node3D = null
var _canal_root: Node3D = null
var _walls_root: Node3D = null
var _buildings_root: Node3D = null
var _props_root: Node3D = null
var _countryside_root: Node3D = null
var _bounds_root: Node3D = null
var _lifts_root: Node3D = null
var _chests_root: Node3D = null

var _mesh_info_cache: Dictionary = {}
var _proc_ground_boxes: Array[Dictionary] = []
var _proc_masonry_boxes: Array[Dictionary] = []
var _proc_cloud_boxes: Array[Dictionary] = []
var _proc_ground_prisms: Array[Dictionary] = []
var _proc_masonry_prisms: Array[Dictionary] = []
var _proc_masonry_sloped_beams: Array[Dictionary] = []
var _terrace_rect_metas: Array[Dictionary] = []
var _skybridge_rect_metas: Array[Dictionary] = []
var _windmill_minimap_pts: Array[Vector2] = []
var _chest_minimap_pts: Array[Dictionary] = []


# ---------------------------------------------------------------------------
# Public Build Entry & Contract Getters
# ---------------------------------------------------------------------------
func _exit_tree() -> void:
	outdoor_mood_lights.clear()
	_mesh_info_cache.clear()
	_cached_palette_tex = null
	_shared_voxel_mat = null
	_shared_voxel_no_vc_mat = null
	_shared_procedural_vc_mat = null
	_shared_canal_water_mat = null
	_shared_lake_water_mat = null
	_shared_lantern_glow_mat = null
	_shared_cathedral_mat = null
	_shared_muted_paver_mat = null


func build_town() -> void:
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()

	registered_obstacles.clear()
	interior_doors.clear()
	open_workshops.clear()
	stair_climb_waypoints.clear()
	outer_district_waypoints.clear()
	south_causeway_waypoints.clear()
	south_causeway_pier_waypoints.clear()
	glide_route.clear()
	outdoor_npc_specs.clear()
	outdoor_lifts.clear()
	occluder_fade_nodes.clear()
	outdoor_mood_lights.clear()
	outdoor_chests.clear()
	interactive_seats.clear()
	zone_boxes.clear()
	zone_plaques.clear()
	zone_polygons.clear()
	bridge_specs.clear()
	stair_specs.clear()
	countryside_farm_buildings.clear()
	wheat_patch_centers.clear()
	windmill_blades_all.clear()
	waterwheels_all.clear()
	chimney_positions.clear()
	_mesh_info_cache.clear()
	_proc_ground_boxes.clear()
	_proc_masonry_boxes.clear()
	_proc_cloud_boxes.clear()
	_proc_ground_prisms.clear()
	_proc_masonry_prisms.clear()
	_proc_masonry_sloped_beams.clear()
	_terrace_rect_metas.clear()
	_skybridge_rect_metas.clear()
	_windmill_minimap_pts.clear()
	_chest_minimap_pts.clear()

	windmill_tower = null
	windmill_blades = null
	waterwheel_node = null
	bakery_node = null
	tavern_node = null
	blacksmith_node = null
	granary_node = null
	manor_node = null
	herbalist_node = null
	fountain_node = null
	clock_tower_node = null
	chapel_node = null
	guild_hall_node = null
	barracks_node = null
	cathedral_node = null
	monument_node = null
	knights_library_node = null
	observatory_node = null
	south_gate_node = null
	north_gate_node = null
	east_gate_node = null
	west_gate_node = null
	north_exit_area = null

	building_count = 0
	chunked_multimesh_count = 0
	shadow_off_multimesh_count = 0
	lamp_light_count = 0
	flora_cluster_count = 0

	_load_manifest()

	_ground_root = _make_section_node("GroundPavers")
	_terrace_root = _make_section_node("FiveTierVerticalCity")
	_canal_root = _make_section_node("CanalsBridgesAndWaterwheels")
	_walls_root = _make_section_node("SquareCityWallsAndFourGates")
	_buildings_root = _make_section_node("DistrictBuildingsAndWorkshops")
	_props_root = _make_section_node("PropsBenchesAndLanterns")
	_lifts_root = _make_section_node("OutdoorMechanicalWindLifts")
	_chests_root = _make_section_node("OutdoorTreasureChests")
	_countryside_root = _make_section_node("FourSquareOuterDistrictsAndSky")
	_bounds_root = _make_section_node("PerimeterAndWaterGuards")

	_build_city_ground_and_pavers()
	_build_city_walls_and_four_gates()
	_build_five_tier_vertical_city()
	_build_canals_bridges_and_waterwheels()
	_build_city_buildings_and_workshops()
	_build_outdoor_wind_lifts()
	_build_four_square_outer_districts()
	_build_outer_terrain_and_southern_sea()
	_build_batched_props_seats_and_lamps()
	_build_outdoor_chests()
	_build_perimeter_bounds()
	_build_interior_doors_and_mats()
	_register_glide_pad()
	_register_stair_climb_waypoints()
	_register_outer_district_waypoints()
	_register_outdoor_npc_specs()
	_register_zone_boxes_and_plaques()
	_flush_procedural_batches()
	print("[VoxelTownBuilder] Built Round 18 XC2 5-Tier City + 4 Square Districts: buildings=%d, doors=%d, lifts=%d, chests=%d, seats=%d, npcs=%d, windmills=%d, waterwheels=%d, stairs=%d, occluders=%d, lights=%d" % [
		building_count, interior_doors.size(), outdoor_lifts.size(), outdoor_chests.size(),
		interactive_seats.size(), outdoor_npc_specs.size(), windmill_blades_all.size(),
		waterwheels_all.size(), stair_specs.size(), occluder_fade_nodes.size(), lamp_light_count
	])


func _make_section_node(sec_name: String) -> Node3D:
	var n := Node3D.new()
	n.name = sec_name
	add_child(n)
	return n


func get_open_workshops() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for w in open_workshops:
		out.append(w.duplicate(true))
	return out


func get_south_causeway_waypoints() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for wp in south_causeway_waypoints:
		out.append(wp.duplicate(true))
	return out


func get_south_causeway_pier_waypoints() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for wp in south_causeway_pier_waypoints:
		out.append(wp.duplicate(true))
	return out


func get_outer_district_waypoints() -> Dictionary:
	return outer_district_waypoints.duplicate(true)


func get_glide_launch_data() -> Dictionary:
	return glide_route.duplicate(true)


func get_outdoor_npc_specs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for spec in outdoor_npc_specs:
		out.append(spec.duplicate(true))
	return out


func get_outdoor_lifts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for l in outdoor_lifts:
		out.append(l.duplicate(false))
	return out


func get_occluder_fade_nodes() -> Array[Node3D]:
	return occluder_fade_nodes.duplicate()


func get_outdoor_chests() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ch in outdoor_chests:
		out.append(ch.duplicate(false))
	return out


func get_interactive_seats() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in interactive_seats:
		out.append(s.duplicate(false))
	return out


func get_stair_climb_waypoints() -> Dictionary:
	return stair_climb_waypoints.duplicate(true)


func get_stair_climb_route() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rt: Variant = stair_climb_waypoints.get("route", [])
	if rt is Array:
		for item in (rt as Array):
			if item is Dictionary:
				out.append((item as Dictionary).duplicate(true))
	return out


func get_minimap_layout_meta() -> Dictionary:
	return {
		"city_half_extent": CITY_HALF_EXTENT,
		"city_wall_vertices": CITY_WALL_VERTICES.duplicate(),
		"west_canal_points": WEST_CANAL_POINTS.duplicate(),
		"east_canal_points": EAST_CANAL_POINTS.duplicate(),
		"north_road_points": NORTH_ROAD_POINTS.duplicate(),
		"east_road_points": EAST_ROAD_POINTS.duplicate(),
		"west_road_points": WEST_ROAD_POINTS.duplicate(),
		"south_road_points": SOUTH_ROAD_POINTS.duplicate(),
		"bridge_specs": bridge_specs.duplicate(true),
		"stair_specs": stair_specs.duplicate(true),
		"interior_doors": interior_doors.duplicate(true),
		"open_workshops": open_workshops.duplicate(true),
		"terrace_rects": _terrace_rect_metas.duplicate(true),
		"skybridge_rects": _skybridge_rect_metas.duplicate(true),
		"outdoor_lifts": outdoor_lifts.map(func(l: Dictionary) -> Dictionary: return {"id": l["id"], "pos": l["pos"], "label": l["label"]}),
		"outdoor_chests": _chest_minimap_pts.duplicate(true),
		"windmills": _windmill_minimap_pts.duplicate(),
		"farm_buildings": countryside_farm_buildings.duplicate(true),
		"wheat_patches": wheat_patch_centers.duplicate(),
		"sea_coast_z": SEA_COAST_Z,
	}


# ---------------------------------------------------------------------------
# Globally Shared Material Standards (Zero .duplicate())
# ---------------------------------------------------------------------------
static func _get_palette_texture() -> Texture2D:
	if _cached_palette_tex != null:
		return _cached_palette_tex
	if ResourceLoader.exists(PALETTE_TEX_PATH):
		var loaded := ResourceLoader.load(PALETTE_TEX_PATH) as Texture2D
		if loaded != null:
			_cached_palette_tex = loaded
			return _cached_palette_tex
	var abs_p := ProjectSettings.globalize_path(PALETTE_TEX_PATH)
	if FileAccess.file_exists(abs_p):
		var img := Image.load_from_file(abs_p)
		if img != null and not img.is_empty():
			_cached_palette_tex = ImageTexture.create_from_image(img)
			return _cached_palette_tex
	return null


static func get_shared_voxel_material() -> StandardMaterial3D:
	if _shared_voxel_mat == null:
		_shared_voxel_mat = StandardMaterial3D.new()
		_shared_voxel_mat.resource_name = "VoxelSharedPaletteV5Mat"
		var pal_tex := _get_palette_texture()
		if pal_tex != null:
			_shared_voxel_mat.albedo_texture = pal_tex
		_shared_voxel_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_shared_voxel_mat.vertex_color_use_as_albedo = true
		_shared_voxel_mat.vertex_color_is_srgb = false
		_shared_voxel_mat.roughness = 0.88
		_shared_voxel_mat.metallic = 0.0
		_shared_voxel_mat.metallic_specular = 0.15
	return _shared_voxel_mat


static func _get_shared_voxel_no_vc_material() -> StandardMaterial3D:
	if _shared_voxel_no_vc_mat == null:
		_shared_voxel_no_vc_mat = StandardMaterial3D.new()
		_shared_voxel_no_vc_mat.resource_name = "VoxelSharedPaletteNoVCMat"
		var pal_tex := _get_palette_texture()
		if pal_tex != null:
			_shared_voxel_no_vc_mat.albedo_texture = pal_tex
		_shared_voxel_no_vc_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_shared_voxel_no_vc_mat.vertex_color_use_as_albedo = false
		_shared_voxel_no_vc_mat.roughness = 0.88
		_shared_voxel_no_vc_mat.metallic = 0.0
		_shared_voxel_no_vc_mat.metallic_specular = 0.15
	return _shared_voxel_no_vc_mat


static func get_shared_procedural_vc_material() -> Material:
	return _get_shared_procedural_vc_material()


static func _get_shared_procedural_vc_material() -> Material:
	if _shared_procedural_vc_mat == null:
		var sh := load("res://shaders/voxel_proc_world.gdshader") as Shader
		if sh != null:
			var sm := ShaderMaterial.new()
			sm.resource_name = "VoxelSharedProceduralVCMat"
			sm.shader = sh
			sm.set_shader_parameter("mortar_strength", 0.22)
			sm.set_shader_parameter("paver_strength", 0.16)
			sm.set_shader_parameter("wood_plank_strength", 0.16)
			_shared_procedural_vc_mat = sm
		else:
			var fallback := StandardMaterial3D.new()
			fallback.resource_name = "VoxelSharedProceduralVCMat"
			fallback.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			fallback.vertex_color_use_as_albedo = true
			fallback.vertex_color_is_srgb = false
			fallback.roughness = 0.88
			fallback.metallic = 0.0
			fallback.metallic_specular = 0.15
			_shared_procedural_vc_mat = fallback
	return _shared_procedural_vc_mat


static func _get_shared_canal_water_material() -> Material:
	if _shared_canal_water_mat == null:
		var sh := load("res://shaders/voxel_water_r19.gdshader") as Shader
		if sh != null:
			var sm := ShaderMaterial.new()
			sm.resource_name = "VoxelCanalWaterMat"
			sm.shader = sh
			sm.set_shader_parameter("is_sea", 0.0)
			sm.set_shader_parameter("time_mood_dim", 1.0)
			_shared_canal_water_mat = sm
		else:
			var fallback := StandardMaterial3D.new()
			fallback.resource_name = "VoxelCanalWaterMat"
			fallback.albedo_color = Color(0.16, 0.50, 0.60, 0.86)
			fallback.roughness = 0.22
			fallback.metallic = 0.0
			fallback.metallic_specular = 0.34
			fallback.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_shared_canal_water_mat = fallback
	return _shared_canal_water_mat


static func _get_shared_lake_water_material() -> Material:
	if _shared_lake_water_mat == null:
		var sh := load("res://shaders/voxel_water_r19.gdshader") as Shader
		if sh != null:
			var sm := ShaderMaterial.new()
			sm.resource_name = "VoxelSouthSeaWaterMat"
			sm.shader = sh
			sm.set_shader_parameter("is_sea", 1.0)
			sm.set_shader_parameter("time_mood_dim", 1.0)
			_shared_lake_water_mat = sm
		else:
			var fallback := StandardMaterial3D.new()
			fallback.resource_name = "VoxelSouthSeaWaterMat"
			fallback.albedo_color = Color.WHITE
			fallback.vertex_color_use_as_albedo = true
			fallback.vertex_color_is_srgb = false
			fallback.roughness = 0.18
			fallback.metallic = 0.0
			fallback.metallic_specular = 0.38
			fallback.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_shared_lake_water_mat = fallback
	return _shared_lake_water_mat


static func _get_shared_lantern_glow_material() -> ShaderMaterial:
	if _shared_lantern_glow_mat == null:
		var pal_tex := _get_palette_texture()
		var sh := load("res://shaders/street_lamp_glow.gdshader") as Shader
		if sh != null and pal_tex != null:
			_shared_lantern_glow_mat = ShaderMaterial.new()
			_shared_lantern_glow_mat.resource_name = "VoxelStreetLampGlowMat"
			_shared_lantern_glow_mat.shader = sh
			_shared_lantern_glow_mat.set_shader_parameter("palette_tex", pal_tex)
			_shared_lantern_glow_mat.set_shader_parameter("lantern_glow", 1.8)
	return _shared_lantern_glow_mat


static func _get_shared_cathedral_material() -> StandardMaterial3D:
	if _shared_cathedral_mat == null:
		_shared_cathedral_mat = StandardMaterial3D.new()
		_shared_cathedral_mat.resource_name = "VoxelCathedralWarmMutedMat"
		var pal_tex := _get_palette_texture()
		if pal_tex != null:
			_shared_cathedral_mat.albedo_texture = pal_tex
		_shared_cathedral_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_shared_cathedral_mat.albedo_color = Color(0.79, 0.73, 0.65)
		_shared_cathedral_mat.vertex_color_use_as_albedo = true
		_shared_cathedral_mat.vertex_color_is_srgb = false
		_shared_cathedral_mat.roughness = 0.90
		_shared_cathedral_mat.metallic = 0.0
		_shared_cathedral_mat.metallic_specular = 0.14
	return _shared_cathedral_mat


static func _get_shared_muted_paver_material() -> StandardMaterial3D:
	if _shared_muted_paver_mat == null:
		_shared_muted_paver_mat = StandardMaterial3D.new()
		_shared_muted_paver_mat.resource_name = "VoxelMutedDeckPaverMat"
		var pal_tex := _get_palette_texture()
		if pal_tex != null:
			_shared_muted_paver_mat.albedo_texture = pal_tex
		_shared_muted_paver_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_shared_muted_paver_mat.albedo_color = Color(0.86, 0.83, 0.78)
		_shared_muted_paver_mat.vertex_color_use_as_albedo = true
		_shared_muted_paver_mat.vertex_color_is_srgb = false
		_shared_muted_paver_mat.roughness = 0.88
		_shared_muted_paver_mat.metallic = 0.0
		_shared_muted_paver_mat.metallic_specular = 0.14
	return _shared_muted_paver_mat


static func get_shared_lantern_glow_material() -> ShaderMaterial:
	return _get_shared_lantern_glow_material()


static func get_shared_water_shader_materials() -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	var c := _get_shared_canal_water_material()
	if c is ShaderMaterial:
		out.append(c as ShaderMaterial)
	var l := _get_shared_lake_water_material()
	if l is ShaderMaterial:
		out.append(l as ShaderMaterial)
	return out


func get_outdoor_mood_lights() -> Array[Dictionary]:
	return outdoor_mood_lights.duplicate()


static func apply_voxel_material_standards(root: Node, shadow_setting: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON) -> void:
	if root == null:
		return
	var shared_vc := get_shared_voxel_material()
	var shared_no_vc := _get_shared_voxel_no_vc_material()
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D and cur.name != "ContactShadowDisc":
			var mi := cur as MeshInstance3D
			mi.cast_shadow = shadow_setting
			var mesh := mi.mesh
			if mesh != null:
				var surf_cnt := mesh.get_surface_count()
				for s_idx in range(surf_cnt):
					var arrays := mesh.surface_get_arrays(s_idx)
					var has_vc := arrays.size() > Mesh.ARRAY_COLOR and arrays[Mesh.ARRAY_COLOR] != null
					mi.set_surface_override_material(s_idx, shared_vc if has_vc else shared_no_vc)
		for ch in cur.get_children():
			stack.append(ch)


# ---------------------------------------------------------------------------
# Manifest Loading & Asset Instantiation
# ---------------------------------------------------------------------------
func _load_manifest() -> void:
	manifest_data.clear()
	assets_by_id.clear()
	for k in DEFAULT_ASSETS.keys():
		assets_by_id[k] = {"id": k, "glb_path": DEFAULT_ASSETS[k], "voxel_size_m": VOXEL_SIZE_M}

	var raw_txt := ""
	var abs_path := ProjectSettings.globalize_path(MANIFEST_PATH)
	if FileAccess.file_exists(abs_path):
		raw_txt = FileAccess.get_file_as_string(abs_path)
	elif FileAccess.file_exists(MANIFEST_PATH):
		raw_txt = FileAccess.get_file_as_string(MANIFEST_PATH)

	if raw_txt.is_empty():
		_fallback_load_individual_metas()
		return
	var parsed: Variant = JSON.parse_string(raw_txt)
	if not (parsed is Dictionary):
		_fallback_load_individual_metas()
		return
	manifest_data = parsed as Dictionary
	var container: Variant = manifest_data.get("assets", null)
	if container is Dictionary:
		var d := container as Dictionary
		for key in d.keys():
			_merge_manifest_entry(str(key), d[key])
	elif container is Array:
		for item in (container as Array):
			if item is Dictionary:
				var id_str := str((item as Dictionary).get("id", ""))
				if not id_str.is_empty():
					_merge_manifest_entry(id_str, item)
	_fallback_load_individual_metas(true)


func _fallback_load_individual_metas(only_missing_details: bool = false) -> void:
	for k in DEFAULT_ASSETS.keys():
		if only_missing_details:
			var cur: Dictionary = assets_by_id.get(k, {})
			if cur.has("size_m") and cur.has("collider_boxes"):
				continue
		var glb_p := str(DEFAULT_ASSETS[k])
		var meta_p := glb_p.get_basename() + ".meta.json"
		var abs_m := ProjectSettings.globalize_path(meta_p)
		if FileAccess.file_exists(abs_m):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(abs_m))
			if parsed is Dictionary:
				_merge_manifest_entry(k, parsed)


func _merge_manifest_entry(asset_id: String, entry_var: Variant) -> void:
	if not (entry_var is Dictionary):
		return
	var entry := (entry_var as Dictionary).duplicate(true)
	var clean_id := asset_id.trim_suffix(".glb")
	if not entry.has("id"):
		entry["id"] = clean_id
	var gpath := str(entry.get("glb_path", ""))
	if gpath.is_empty() and entry.has("glb_file"):
		var fname := str(entry["glb_file"])
		var cat := str(entry.get("category", ""))
		var sub_dir := cat if not cat.is_empty() else ("buildings" if (clean_id in BUILDING_IDS) else ("interiors" if clean_id.begins_with("int_") else ("npcs" if clean_id.begins_with("npc_") else "props")))
		gpath = "res://assets/voxel_r11/%s/%s" % [sub_dir, fname]
	if gpath.is_empty():
		gpath = str(DEFAULT_ASSETS.get(clean_id, ""))
	if not gpath.is_empty():
		if gpath.begins_with("godot_project/"):
			gpath = "res://" + gpath.trim_prefix("godot_project/")
		elif not gpath.begins_with("res://"):
			gpath = "res://assets/voxel_r11/" + gpath.trim_prefix("./")
		entry["glb_path"] = gpath
	assets_by_id[clean_id] = entry


func get_asset_meta(asset_id: String) -> Dictionary:
	return assets_by_id.get(asset_id, {})


func _resolve_glb_packed_scene(asset_id: String) -> PackedScene:
	var meta: Dictionary = get_asset_meta(asset_id)
	var glb_path := str(meta.get("glb_path", DEFAULT_ASSETS.get(asset_id, "")))
	if glb_path.is_empty():
		return null
	if not ResourceLoader.exists(glb_path):
		var abs_p := ProjectSettings.globalize_path(glb_path)
		if not FileAccess.file_exists(abs_p):
			return null
	return ResourceLoader.load(glb_path) as PackedScene


func _extract_primary_mesh_info(asset_id: String) -> Dictionary:
	if _mesh_info_cache.has(asset_id):
		return _mesh_info_cache[asset_id] as Dictionary
	var empty_info := {"mesh": null, "local_xf": Transform3D.IDENTITY, "aabb": AABB(), "multi_mesh": false}
	var packed := _resolve_glb_packed_scene(asset_id)
	if packed == null:
		_mesh_info_cache[asset_id] = empty_info
		return empty_info
	var inst := packed.instantiate() as Node3D
	if inst == null:
		_mesh_info_cache[asset_id] = empty_info
		return empty_info
	var found_mis: Array[MeshInstance3D] = []
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D and (cur as MeshInstance3D).mesh != null:
			found_mis.append(cur as MeshInstance3D)
		for c in cur.get_children():
			stack.append(c)
	if found_mis.is_empty():
		inst.free()
		_mesh_info_cache[asset_id] = empty_info
		return empty_info
	var primary_mi := found_mis[0]
	var local_xf := Transform3D.IDENTITY
	var p: Node = primary_mi
	while p != null and p != inst:
		if p is Node3D:
			local_xf = (p as Node3D).transform * local_xf
		p = p.get_parent()
	var info := {
		"mesh": primary_mi.mesh,
		"local_xf": local_xf,
		"aabb": _compute_mesh_aabb(inst),
		"multi_mesh": found_mis.size() > 1,
	}
	inst.free()
	_mesh_info_cache[asset_id] = info
	return info


func _build_chunked_multimesh_group(
	parent: Node3D,
	asset_id: String,
	transforms: Array[Transform3D],
	add_colliders: bool = false,
	col_kind: String = "box",
	cyl_r_override: float = 0.0,
	cast_shadow: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON,
	chunk_size_m: float = CHUNK_SIZE_M
) -> Array[MultiMeshInstance3D]:
	var out_nodes: Array[MultiMeshInstance3D] = []
	if transforms.is_empty():
		return out_nodes
	var info := _extract_primary_mesh_info(asset_id)
	var primary_mesh := info.get("mesh", null) as Mesh
	if primary_mesh == null:
		return out_nodes
	var local_xf: Transform3D = info.get("local_xf", Transform3D.IDENTITY)
	var aabb: AABB = info.get("aabb", AABB())
	if bool(info.get("multi_mesh", false)):
		for i in range(transforms.size()):
			var xf := transforms[i]
			var yaw_d := rad_to_deg(xf.basis.get_euler().y)
			_instantiate_voxel_asset(asset_id, "%s_%d" % [asset_id, i], xf.origin, yaw_d, parent, add_colliders, col_kind, cyl_r_override, true, cast_shadow)
		return out_nodes

	var snap_off := Vector3.ZERO
	if aabb.size.y > 0.01 and absf(aabb.position.y) > 0.002:
		snap_off.y = -aabb.position.y
	var snap_xf := Transform3D(Basis.IDENTITY, snap_off) * local_xf

	var buckets: Dictionary = {}
	if transforms.size() >= 8 and chunk_size_m > 1.0:
		for xf in transforms:
			var gx := floori(xf.origin.x / chunk_size_m)
			var gz := floori(xf.origin.z / chunk_size_m)
			var key := "%d_%d" % [gx, gz]
			if not buckets.has(key):
				var arr: Array[Transform3D] = []
				buckets[key] = arr
			(buckets[key] as Array[Transform3D]).append(xf)
	else:
		buckets["all"] = transforms.duplicate()

	for chunk_key in buckets.keys():
		var sub_xforms: Array[Transform3D] = buckets[chunk_key] as Array[Transform3D]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = false
		mm.use_custom_data = false
		mm.mesh = primary_mesh
		mm.instance_count = sub_xforms.size()
		for i in range(sub_xforms.size()):
			mm.set_instance_transform(i, sub_xforms[i] * snap_xf)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "MMI_%s_%s" % [asset_id, str(chunk_key)]
		mmi.multimesh = mm
		mmi.material_override = get_shared_voxel_material()
		mmi.cast_shadow = cast_shadow
		parent.add_child(mmi)
		out_nodes.append(mmi)
		chunked_multimesh_count += 1
		if cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			shadow_off_multimesh_count += 1

	if add_colliders:
		_add_batched_colliders(parent, asset_id, transforms, aabb, col_kind, cyl_r_override)
	return out_nodes


func _add_batched_colliders(
	parent: Node3D,
	asset_id: String,
	transforms: Array[Transform3D],
	aabb: AABB,
	col_kind: String,
	cyl_r_override: float
) -> void:
	var meta: Dictionary = get_asset_meta(asset_id)
	var col_boxes: Variant = meta.get("collider_boxes", null)
	var sb := StaticBody3D.new()
	sb.name = "MMICol_" + asset_id
	sb.set_meta("audit_kind", "obstacle")
	sb.set_meta("audit_semantic", asset_id)
	parent.add_child(sb)

	for xf in transforms:
		if col_kind == "cylinder":
			var rad := cyl_r_override if cyl_r_override > 0.05 else maxf(0.32, minf(aabb.size.x, aabb.size.z) * 0.44)
			var h := maxf(aabb.size.y, 1.4)
			var cs := CollisionShape3D.new()
			var cy := CylinderShape3D.new()
			cy.radius = rad
			cy.height = h
			cs.shape = cy
			cs.transform = Transform3D(Basis.IDENTITY, xf.origin + Vector3(0.0, h * 0.5, 0.0))
			sb.add_child(cs)
		elif col_boxes is Array and not (col_boxes as Array).is_empty():
			for cb in (col_boxes as Array):
				if cb is Dictionary:
					var cbd := cb as Dictionary
					var c_arr: Variant = cbd.get("center", cbd.get("pos", [0.0, 0.5, 0.0]))
					var s_arr: Variant = cbd.get("size", [1.0, 1.0, 1.0])
					if c_arr is Array and s_arr is Array and (c_arr as Array).size() >= 3 and (s_arr as Array).size() >= 3:
						var ca := c_arr as Array
						var sa := s_arr as Array
						var local_c := Vector3(float(ca[0]), float(ca[1]), float(ca[2]))
						var sz := Vector3(maxf(0.1, float(sa[0])), maxf(0.1, float(sa[1])), maxf(0.1, float(sa[2])))
						var cs := CollisionShape3D.new()
						var bs := BoxShape3D.new()
						bs.size = sz
						cs.shape = bs
						cs.transform = Transform3D(xf.basis.orthonormalized(), xf * local_c)
						sb.add_child(cs)
		elif aabb.size.x > 0.05 and aabb.size.z > 0.05:
			var csz := Vector3(maxf(aabb.size.x * 0.92, 0.36), maxf(aabb.size.y, 1.0), maxf(aabb.size.z * 0.92, 0.36))
			var local_c := aabb.position + aabb.size * 0.5
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = csz
			cs.shape = bs
			cs.transform = Transform3D(xf.basis.orthonormalized(), xf * Vector3(local_c.x, csz.y * 0.5, local_c.z))
			sb.add_child(cs)

	registered_obstacles.append({"node": sb, "shape": "multimesh_batch", "count": transforms.size(), "semantic_id": asset_id})


func _instantiate_voxel_asset(
	asset_id: String,
	node_name: String,
	pos: Vector3,
	yaw_deg: float,
	parent: Node3D,
	add_col: bool = false,
	col_kind: String = "box",
	cyl_radius_override: float = 0.0,
	snap_to_floor: bool = true,
	shadow_setting: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
) -> Node3D:
	var packed := _resolve_glb_packed_scene(asset_id)
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return null
	inst.name = node_name
	inst.position = pos
	inst.rotation_degrees.y = yaw_deg
	parent.add_child(inst)
	apply_voxel_material_standards(inst, shadow_setting)
	var aabb := _compute_mesh_aabb(inst)
	if snap_to_floor and aabb.size.y > 0.01:
		inst.position.y = pos.y - aabb.position.y

	if add_col:
		var meta: Dictionary = get_asset_meta(asset_id)
		if col_kind == "cylinder":
			var rad := cyl_radius_override if cyl_radius_override > 0.05 else maxf(0.32, minf(aabb.size.x, aabb.size.z) * 0.44)
			var h := maxf(aabb.size.y, 1.4)
			_add_static_cyl_col(parent, rad, h, Vector3(pos.x, pos.y + h * 0.5, pos.z), asset_id, node_name + "_Col")
		else:
			var col_boxes: Variant = meta.get("collider_boxes", null)
			if col_boxes is Array and not (col_boxes as Array).is_empty():
				var idx := 0
				for cb in (col_boxes as Array):
					if cb is Dictionary:
						_add_manifest_box_col(parent, cb as Dictionary, pos, yaw_deg, asset_id, "%s_Col_%d" % [node_name, idx])
						idx += 1
			elif aabb.size.x > 0.05 and aabb.size.z > 0.05:
				var csz := Vector3(maxf(aabb.size.x * 0.92, 0.36), maxf(aabb.size.y, 1.0), maxf(aabb.size.z * 0.92, 0.36))
				var local_c := aabb.position + aabb.size * 0.5
				var world_off := Vector3(local_c.x, csz.y * 0.5, local_c.z).rotated(Vector3.UP, deg_to_rad(yaw_deg))
				_add_static_box_col(parent, csz, pos + world_off, Vector3(0.0, yaw_deg, 0.0), asset_id, node_name + "_Col")
	return inst


func _add_manifest_box_col(parent: Node3D, cb: Dictionary, origin_pos: Vector3, yaw_deg: float, semantic_id: String, col_name: String) -> void:
	var c_arr: Variant = cb.get("center", cb.get("pos", [0.0, 0.5, 0.0]))
	var s_arr: Variant = cb.get("size", [1.0, 1.0, 1.0])
	if not (c_arr is Array) or not (s_arr is Array):
		return
	var ca := c_arr as Array
	var sa := s_arr as Array
	if ca.size() < 3 or sa.size() < 3:
		return
	var local_c := Vector3(float(ca[0]), float(ca[1]), float(ca[2]))
	var sz := Vector3(maxf(0.1, float(sa[0])), maxf(0.1, float(sa[1])), maxf(0.1, float(sa[2])))
	var world_c := origin_pos + local_c.rotated(Vector3.UP, deg_to_rad(yaw_deg))
	_add_static_box_col(parent, sz, world_c, Vector3(0.0, yaw_deg, 0.0), semantic_id, col_name)


# ---------------------------------------------------------------------------
# Strict Exact Modular Stair Generator (Zero Misalignment / Floating / Lip)
# ---------------------------------------------------------------------------
func _build_exact_modular_stair(
	p_bottom: Vector3,
	p_top: Vector3,
	width_m: float = 3.8,
	step_rise: float = 0.25,
	stair_name: String = "ModularStair",
	base_y_override: float = NAN,
	solid_to_base: bool = true
) -> Dictionary:
	var horiz := Vector2(p_top.x - p_bottom.x, p_top.z - p_bottom.z)
	var run_len := horiz.length()
	var total_dy := p_top.y - p_bottom.y
	if run_len < 0.35 or total_dy <= 0.05:
		return {}

	var dir2 := horiz / run_len
	var right2 := Vector2(-dir2.y, dir2.x)
	var hw := width_m * 0.5
	var yaw_deg := rad_to_deg(atan2(-dir2.y, dir2.x))

	var steps := maxi(1, roundi(total_dy / step_rise))
	var actual_rise := total_dy / float(steps)
	var step_run := run_len / float(steps)
	var y_base := p_bottom.y if is_nan(base_y_override) else base_y_override

	var col_tread := Color("#C9B496")
	var col_tread_alt := Color("#BDAA8C")
	var col_riser := Color("#8C775C")
	var col_stringer := Color("#89765C")
	var col_cap := Color("#B29B7B")
	var col_rail := Color("#CFC0A6")

	var p_bot2 := Vector2(p_bottom.x, p_bottom.z)
	var p_top2 := Vector2(p_top.x, p_top.z)

	# 1. Exact modular steps with 0.03m overlap into bottom landing & top terrace edge (zero lip/protrusion)
	for s in range(steps):
		var d0 := float(s) * step_run - (0.03 if s == 0 else 0.015)
		var d1 := float(s + 1) * step_run + 0.03
		var c0 := p_bot2 + dir2 * d0
		var c1 := p_bot2 + dir2 * d1
		var step_top_y := p_bottom.y + float(s + 1) * actual_rise
		var step_bot_y: float
		if solid_to_base:
			step_bot_y = minf(y_base, p_bottom.y) - 0.06
		else:
			step_bot_y = p_bottom.y + float(s) * actual_rise - 0.55

		var step_quad: Array[Vector2] = [
			c0 - right2 * hw,
			c1 - right2 * hw,
			c1 + right2 * hw,
			c0 + right2 * hw,
		]
		var tread_c := col_tread if (s % 2 == 0) else col_tread_alt
		# Riser masonry core + distinct 0.06m stone tread cap at exact step_top_y
		var cap_bot := maxf(step_bot_y + 0.02, step_top_y - 0.06)
		_queue_masonry_poly(step_quad, step_bot_y, cap_bot, col_riser)
		_queue_masonry_poly(step_quad, cap_bot, step_top_y, tread_c)

	# 2. Solid sloped masonry side cheek stringers down to y_base (zero floating) + exact-slope rails & pillars
	var cheek_w := 0.42
	var cheek_off := hw + cheek_w * 0.5
	var slope_dy_per_m := total_dy / run_len
	var ext_d0 := -0.04
	var ext_d1 := run_len + 0.04
	var y_beam_top_0 := p_bottom.y + ext_d0 * slope_dy_per_m + 0.28
	var y_beam_top_1 := p_bottom.y + ext_d1 * slope_dy_per_m + 0.28
	var y_rail_bot_0 := y_beam_top_0 + 0.72
	var y_rail_bot_1 := y_beam_top_1 + 0.72
	var rail_thick := 0.14

	for side_s: float in [-1.0, 1.0]:
		var lat := right2 * (side_s * cheek_off)
		var b_start2 := p_bot2 + dir2 * ext_d0 + lat
		var b_end2 := p_bot2 + dir2 * ext_d1 + lat
		var beam_bot_0 := (minf(y_base, p_bottom.y) - 0.06) if solid_to_base else (p_bottom.y + ext_d0 * slope_dy_per_m - 0.55)
		var beam_bot_1 := (minf(y_base, p_bottom.y) - 0.06) if solid_to_base else (p_bottom.y + ext_d1 * slope_dy_per_m - 0.55)

		# Solid side cheek beam (from y_base up to sloped coping line)
		_queue_masonry_sloped_beam(b_start2, b_end2, cheek_w, beam_bot_0, y_beam_top_0, beam_bot_1, y_beam_top_1, col_stringer)
		# Continuous sloped handrail centered cleanly on the stringer
		_queue_masonry_sloped_beam(b_start2, b_end2, 0.34, y_rail_bot_0, y_rail_bot_0 + rail_thick, y_rail_bot_1, y_rail_bot_1 + rail_thick, col_rail)

		# Stone balustrade pillars aligned strictly along stringer centerline & slope
		var post_cnt := maxi(2, ceili(run_len / 1.45) + 1)
		for pi in range(post_cnt):
			var frac := float(pi) / float(post_cnt - 1)
			var d_p := lerpf(0.04, run_len - 0.04, frac)
			var post_xy := p_bot2 + dir2 * d_p + lat
			var post_y0 := p_bottom.y + d_p * slope_dy_per_m + 0.22
			var post_y1 := post_y0 + 0.80
			var is_newel := (pi == 0 or pi == post_cnt - 1)
			var p_sz := 0.34 if is_newel else 0.22
			_queue_masonry_box(Vector3(p_sz, post_y1 - post_y0, p_sz), Vector3(post_xy.x, (post_y0 + post_y1) * 0.5, post_xy.y), Vector3(0.0, yaw_deg, 0.0), col_cap)
			if is_newel:
				_queue_masonry_box(Vector3(0.42, 0.14, 0.42), Vector3(post_xy.x, post_y1 + 0.12, post_xy.y), Vector3(0.0, yaw_deg, 0.0), col_rail)

		# Cheek wall collider keeping player cleanly inside stair tread lane
		var mid2 := (p_bot2 + p_top2) * 0.5 + lat
		var col_y_bot := minf(y_base, p_bottom.y)
		var col_h := (p_top.y + 1.25) - col_y_bot
		_add_static_box_col(_terrace_root, Vector3(run_len + 0.16, col_h, cheek_w), Vector3(mid2.x, col_y_bot + col_h * 0.5, mid2.y), Vector3(0.0, yaw_deg, 0.0), "stair_cheek", "%s_Cheek_%s" % [stair_name, "L" if side_s < 0.0 else "R"])

	# 3. Seamless strictly-convex 2-part walkable ramp collider:
	#    Part A: Sloped wedge with top plane strictly matching p_bottom.y at d=0 -> p_top.y at d=run_len
	#    Part B: Short flush horizontal landing apron at d in [run_len, run_len + 0.24] at y = p_top.y
	var ramp_sb := StaticBody3D.new()
	ramp_sb.name = stair_name + "_RampCol"
	ramp_sb.set_meta("audit_kind", "walkable")
	ramp_sb.set_meta("audit_semantic", "stair_ramp")
	_terrace_root.add_child(ramp_sb)

	var d_ext_bot := -0.14
	var y_ext_bot := p_bottom.y + d_ext_bot * slope_dy_per_m
	var y_wedge_bot := minf(y_base, p_bottom.y) - 0.35
	var p_b0 := p_bot2 + dir2 * d_ext_bot
	var p_t0 := p_top2
	var wedge_pts := PackedVector3Array([
		Vector3(p_b0.x - right2.x * hw, y_wedge_bot, p_b0.y - right2.y * hw),
		Vector3(p_b0.x + right2.x * hw, y_wedge_bot, p_b0.y + right2.y * hw),
		Vector3(p_b0.x - right2.x * hw, y_ext_bot, p_b0.y - right2.y * hw),
		Vector3(p_b0.x + right2.x * hw, y_ext_bot, p_b0.y + right2.y * hw),
		Vector3(p_t0.x - right2.x * hw, p_top.y, p_t0.y - right2.y * hw),
		Vector3(p_t0.x + right2.x * hw, p_top.y, p_t0.y + right2.y * hw),
		Vector3(p_t0.x - right2.x * hw, y_wedge_bot, p_t0.y - right2.y * hw),
		Vector3(p_t0.x + right2.x * hw, y_wedge_bot, p_t0.y + right2.y * hw),
	])
	var wedge_shp := ConvexPolygonShape3D.new()
	wedge_shp.points = wedge_pts
	var wedge_cs := CollisionShape3D.new()
	wedge_cs.shape = wedge_shp
	ramp_sb.add_child(wedge_cs)

	var p_t1 := p_top2 + dir2 * 0.24
	var lip_pts := PackedVector3Array([
		Vector3(p_t0.x - right2.x * hw, p_top.y - 0.35, p_t0.y - right2.y * hw),
		Vector3(p_t0.x + right2.x * hw, p_top.y - 0.35, p_t0.y + right2.y * hw),
		Vector3(p_t0.x - right2.x * hw, p_top.y, p_t0.y - right2.y * hw),
		Vector3(p_t0.x + right2.x * hw, p_top.y, p_t0.y + right2.y * hw),
		Vector3(p_t1.x - right2.x * hw, p_top.y, p_t1.y - right2.y * hw),
		Vector3(p_t1.x + right2.x * hw, p_top.y, p_t1.y + right2.y * hw),
		Vector3(p_t1.x - right2.x * hw, p_top.y - 0.35, p_t1.y - right2.y * hw),
		Vector3(p_t1.x + right2.x * hw, p_top.y - 0.35, p_t1.y + right2.y * hw),
	])
	var lip_shp := ConvexPolygonShape3D.new()
	lip_shp.points = lip_pts
	var lip_cs := CollisionShape3D.new()
	lip_cs.shape = lip_shp
	ramp_sb.add_child(lip_cs)

	var spec := {
		"name": stair_name,
		"p_bottom": p_bottom,
		"p_top": p_top,
		"pts": [p_bot2, p_top2],
		"y_bot": p_bottom.y,
		"y_top": p_top.y,
		"width": width_m,
		"steps": steps,
		"step_rise": actual_rise,
		"step_run": step_run,
	}
	stair_specs.append(spec)
	return spec


# ---------------------------------------------------------------------------
# 1. City Ground Pavers & Tight Walkable Floor (X, Z in [-54, +54])
# ---------------------------------------------------------------------------
func _build_city_ground_and_pavers() -> void:
	var tile_w := 1.92
	var tile_h := 0.08
	var tile_d := 1.92
	var paver_xforms: Array[Transform3D] = []

	var x := -52.5
	var row := 0
	while x <= 52.5:
		var z := -52.5
		var col_i := 0
		while z <= 52.5:
			var in_w_canal := (x >= -38.4 and x <= -33.6 and z >= -18.4) or (x >= -54.5 and x <= -33.6 and z >= -18.4 and z <= -13.6)
			var in_e_canal := (x >= 35.6 and x <= 40.4 and z >= 16.0)
			if not in_w_canal and not in_e_canal:
				var rot := deg_to_rad(float(((row * 3 + col_i * 5) % 4) * 90))
				paver_xforms.append(Transform3D(Basis(Vector3.UP, rot), Vector3(x, -tile_h, z)))
			z += tile_d
			col_i += 1
		x += tile_w
		row += 1

	var ground_pavers_mmis := _build_chunked_multimesh_group(
		_ground_root,
		"plaza_paver_tile_vox",
		paver_xforms,
		false,
		"box",
		0.0,
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		CHUNK_SIZE_M
	)
	var muted_paver_mat := _get_shared_muted_paver_material()
	for pm in ground_pavers_mmis:
		if pm != null:
			pm.material_override = muted_paver_mat

	# Continuous sub-slab inside city [-55, +55] (split clean of canal troughs so canals show deep bed)
	_queue_ground_box(Vector3(110.0, 0.24, 110.0), Vector3(0.0, -0.22, 0.0), Vector3.ZERO, Color("#A99474"))

	# Walkable city floor collider (excluding canal channels so canal beds/water remain recessed)
	# Left strip [-55, -37.8] Z[-55, -17.8] & Z[-14.2, +55], wait: canals have bridges & guardrails!
	# Splitting floor cleanly around West Canal (x=-36, z>=-16; z=-16, x<=-36) and East Canal (x=38, z>=18):
	# Exact non-overlapping ground floor slabs at top y = 0.00m:
	# 1. Center block: x in [-34.2, +36.2] -> width 70.4, center x = +1.0, z in [-55, +55]
	_add_static_box_col(_ground_root, Vector3(70.4, 0.80, 110.0), Vector3(1.0, -0.40, 0.0), Vector3.ZERO, "ground", "CityFloorCenterMainCol", true)
	# 2. West Strip North of West Canal EW leg: x in [-55.0, -34.2], z in [-55.0, -17.8]
	_add_static_box_col(_ground_root, Vector3(20.8, 0.80, 37.2), Vector3(-44.6, -0.40, -36.4), Vector3.ZERO, "ground", "CityFloorWNCol", true)
	# 3. West Strip South of West Canal EW leg & West of NS leg: x in [-55.0, -37.8], z in [-14.2, +55.0]
	_add_static_box_col(_ground_root, Vector3(17.2, 0.80, 69.2), Vector3(-46.4, -0.40, 20.4), Vector3.ZERO, "ground", "CityFloorWSCol", true)
	# 4. East Strip North of East Canal: x in [+36.2, +55.0], z in [-55.0, +16.2]
	_add_static_box_col(_ground_root, Vector3(18.8, 0.80, 71.2), Vector3(45.6, -0.40, -19.4), Vector3.ZERO, "ground", "CityFloorENCol", true)
	# 5. East Strip East of East Canal: x in [+39.8, +55.0], z in [+16.2, +55.0]
	_add_static_box_col(_ground_root, Vector3(15.2, 0.80, 38.8), Vector3(47.4, -0.40, 35.6), Vector3.ZERO, "ground", "CityFloorESCol", true)


# ---------------------------------------------------------------------------
# 2. Square Fortress Walls, 4 Corner Bastions, 4 Gates & Water Gates
# ---------------------------------------------------------------------------
func _build_city_walls_and_four_gates() -> void:
	south_gate_world_pos = Vector3(0.0, 0.0, CITY_HALF_EXTENT)
	north_gate_world_pos = Vector3(0.0, 0.0, -CITY_HALF_EXTENT)
	north_gate_yaw_deg = 0.0
	east_gate_world_pos = Vector3(CITY_HALF_EXTENT, 0.0, 0.0)
	west_gate_world_pos = Vector3(-CITY_HALF_EXTENT, 0.0, 0.0)
	north_return_world_pos = Vector3(0.0, 0.0, -44.5)
	north_return_yaw_rad = 0.0

	south_gate_node = _instantiate_voxel_asset("south_gate_vox", "SouthGateArch", south_gate_world_pos, 0.0, _walls_root, false)
	_build_arch_gate_wing_colliders(_walls_root, "south_gate_vox", south_gate_world_pos, 0.0, 8.4, 5.4, 2.2, 3.6, 3.6, "SouthGate")

	north_gate_node = _instantiate_voxel_asset("north_gate_vox", "NorthGateArch", north_gate_world_pos, 0.0, _walls_root, false)
	_build_arch_gate_wing_colliders(_walls_root, "north_gate_vox", north_gate_world_pos, 0.0, 6.8, 4.8, 1.88, 2.8, 3.4, "NorthGate")

	east_gate_node = _instantiate_voxel_asset("north_gate_vox", "EastGateArch", east_gate_world_pos, 90.0, _walls_root, false)
	_build_arch_gate_wing_colliders(_walls_root, "north_gate_vox", east_gate_world_pos, 90.0, 6.8, 4.8, 1.88, 2.8, 3.4, "EastGate")

	west_gate_node = _instantiate_voxel_asset("north_gate_vox", "WestGateArch", west_gate_world_pos, 90.0, _walls_root, false)
	_build_arch_gate_wing_colliders(_walls_root, "north_gate_vox", west_gate_world_pos, 90.0, 6.8, 4.8, 1.88, 2.8, 3.4, "WestGate")

	# 4 Corner Watchtowers + Plinths
	var tower_xforms: Array[Transform3D] = []
	for ci in range(4):
		var c_pt := CITY_WALL_VERTICES[ci]
		var yaw_deg := -135.0 if ci == 0 else (-45.0 if ci == 1 else (45.0 if ci == 2 else 135.0))
		tower_xforms.append(Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg)), Vector3(c_pt.x, 0.0, c_pt.y)))
		_queue_masonry_box(Vector3(4.6, 1.2, 4.6), Vector3(c_pt.x, 0.6, c_pt.y), Vector3(0.0, yaw_deg, 0.0), Color("#A89271"))
		_add_static_box_col(_walls_root, Vector3(4.6, WALL_HEIGHT_M, 4.6), Vector3(c_pt.x, WALL_HEIGHT_M * 0.5, c_pt.y), Vector3(0.0, yaw_deg, 0.0), "watchtower_bastion", "CornerTowerCol_%d" % ci)

	_build_chunked_multimesh_group(_walls_root, "corner_watchtower_vox", tower_xforms, true, "box", 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, CHUNK_SIZE_M)

	# 4 Straight Fortress Curtain Walls along X = ±54, Z = ±54 (with gate & water-gate openings!)
	var wall_xforms: Array[Transform3D] = []
	var wall_stone := Color("#B59B76")
	var rampart_deck := Color("#DECBB0")
	var merlon_col := Color("#C8B18E")

	# Edge 0 (East X=+54, Z: +54 -> -54): Gate at Z=0 -> t in [0.465, 0.535]
	# Edge 1 (North Z=-54, X: +54 -> -54): Gate at X=0 -> t in [0.465, 0.535]
	# Edge 2 (West X=-54, Z: -54 -> +54): WaterGate at Z=-16 -> t in [0.330, 0.376], Gate at Z=0 -> t in [0.465, 0.535]
	# Edge 3 (South Z=+54, X: -54 -> +54): SW WaterGate X=-36 -> t in [0.145, 0.190], Gate X=0 -> t in [0.455, 0.545], SE WaterGate X=+38 -> t in [0.830, 0.874]
	var edge_openings := {
		0: [[0.465, 0.535]],
		1: [[0.465, 0.535]],
		2: [[0.330, 0.376], [0.465, 0.535]],
		3: [[0.145, 0.190], [0.455, 0.545], [0.830, 0.874]],
	}

	for ei in range(4):
		var a := CITY_WALL_VERTICES[ei]
		var b := CITY_WALL_VERTICES[(ei + 1) % 4]
		var edge_vec := b - a
		var edge_len := edge_vec.length()
		var dir2 := edge_vec / edge_len
		var out_n2 := Vector2(dir2.y, -dir2.x)
		var yaw_deg := rad_to_deg(atan2(-dir2.y, dir2.x))
		var yaw_rad := deg_to_rad(yaw_deg)

		var margin_t := 2.4 / edge_len
		var spans := _subtract_intervals(margin_t, 1.0 - margin_t, edge_openings.get(ei, []) as Array)
		for sp in spans:
			var t0 := float((sp as Vector2).x)
			var t1 := float((sp as Vector2).y)
			var span_len := (t1 - t0) * edge_len
			if span_len < 1.2:
				continue
			var p0 := a.lerp(b, t0)
			var p1 := a.lerp(b, t1)
			var mid := (p0 + p1) * 0.5
			var seg_cnt := maxi(1, floori(span_len / 6.2))
			for si in range(seg_cnt):
				var sp_pt := p0.lerp(p1, (float(si) + 0.5) / float(seg_cnt))
				wall_xforms.append(Transform3D(Basis(Vector3.UP, yaw_rad), Vector3(sp_pt.x, 0.0, sp_pt.y)))

			var inner_mid := mid - out_n2 * 1.05
			_queue_masonry_box(Vector3(span_len, WALL_HEIGHT_M, 1.40), Vector3(inner_mid.x, WALL_HEIGHT_M * 0.5, inner_mid.y), Vector3(0.0, yaw_deg, 0.0), wall_stone)
			_queue_masonry_box(Vector3(span_len, 0.14, 1.52), Vector3(inner_mid.x, WALL_HEIGHT_M + 0.05, inner_mid.y), Vector3(0.0, yaw_deg, 0.0), rampart_deck)
			var m_cnt := maxi(2, floori(span_len / 2.4))
			for mi in range(m_cnt):
				var mp := p0.lerp(p1, (float(mi) + 0.5) / float(m_cnt)) + out_n2 * 0.42
				_queue_masonry_box(Vector3(1.10, 0.62, 0.42), Vector3(mp.x, WALL_HEIGHT_M + 0.32, mp.y), Vector3(0.0, yaw_deg, 0.0), merlon_col)
			_add_static_box_col(_walls_root, Vector3(span_len, WALL_HEIGHT_M + 0.8, 2.20), Vector3((mid.x + inner_mid.x) * 0.5, (WALL_HEIGHT_M + 0.8) * 0.5, (mid.y + inner_mid.y) * 0.5), Vector3(0.0, yaw_deg, 0.0), "city_wall", "CityWallBody_%d" % ei)

	_build_chunked_multimesh_group(_walls_root, "city_wall_seg_vox", wall_xforms, true, "box", 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, CHUNK_SIZE_M)

	# Pilasters sealing gate edges cleanly
	for g_spec in [
		{"pos": south_gate_world_pos, "yaw": 0.0, "half_w": 4.35},
		{"pos": north_gate_world_pos, "yaw": 0.0, "half_w": 3.55},
		{"pos": east_gate_world_pos, "yaw": 90.0, "half_w": 3.55},
		{"pos": west_gate_world_pos, "yaw": 90.0, "half_w": 3.55},
	]:
		var gp: Vector3 = g_spec["pos"] as Vector3
		var gy: float = float(g_spec["yaw"])
		var hw: float = float(g_spec["half_w"])
		for side_s in [-1.0, 1.0]:
			var p_off := Vector3(side_s * hw, 0.0, 0.0).rotated(Vector3.UP, deg_to_rad(gy))
			_queue_masonry_box(Vector3(0.65, WALL_HEIGHT_M, 1.68), gp + p_off + Vector3(0.0, WALL_HEIGHT_M * 0.5, 0.0), Vector3(0.0, gy, 0.0), merlon_col)


func _subtract_intervals(start_t: float, end_t: float, cuts: Array) -> Array[Vector2]:
	var spans: Array[Vector2] = [Vector2(start_t, end_t)]
	for cut in cuts:
		var c0 := float(cut[0])
		var c1 := float(cut[1])
		var next_spans: Array[Vector2] = []
		for sp in spans:
			if c1 <= sp.x or c0 >= sp.y:
				next_spans.append(sp)
			else:
				if c0 > sp.x + 0.005:
					next_spans.append(Vector2(sp.x, c0))
				if c1 < sp.y - 0.005:
					next_spans.append(Vector2(c1, sp.y))
		spans = next_spans
	return spans


func _build_arch_gate_wing_colliders(
	parent: Node3D,
	asset_id: String,
	gate_pos: Vector3,
	yaw_deg: float,
	fallback_w: float,
	fallback_h: float,
	fallback_d: float,
	fallback_clear_w: float,
	fallback_clear_h: float,
	prefix: String
) -> void:
	var meta := get_asset_meta(asset_id)
	var clear_w := float(meta.get("arch_clear_width_m", fallback_clear_w))
	var clear_h := float(meta.get("arch_clear_height_m", fallback_clear_h))
	var col_boxes: Variant = meta.get("collider_boxes", null)
	if col_boxes is Array and not (col_boxes as Array).is_empty():
		var idx := 0
		for cb in (col_boxes as Array):
			if cb is Dictionary:
				var cbd := cb as Dictionary
				var c_arr: Variant = cbd.get("center", cbd.get("pos", [0.0, 0.0, 0.0]))
				var s_arr: Variant = cbd.get("size", [1.0, 1.0, 1.0])
				if c_arr is Array and s_arr is Array and (c_arr as Array).size() >= 3 and (s_arr as Array).size() >= 3:
					var lx := float((c_arr as Array)[0])
					var ly := float((c_arr as Array)[1])
					var sw := float((s_arr as Array)[0])
					var sh := float((s_arr as Array)[1])
					if absf(lx) < clear_w * 0.45 and (ly - sh * 0.5) < clear_h * 0.85 and sw > clear_w * 0.45:
						continue
				_add_manifest_box_col(parent, cbd, gate_pos, yaw_deg, asset_id + "_wing", "%sWingCol_%d" % [prefix, idx])
				idx += 1
	else:
		var wing_w := maxf(0.8, (fallback_w - clear_w) * 0.5)
		var wing_cx := clear_w * 0.5 + wing_w * 0.5
		var yaw_r := deg_to_rad(yaw_deg)
		for side_sign in [-1.0, 1.0]:
			var tag := "L" if side_sign < 0.0 else "R"
			var local_c := Vector3(side_sign * wing_cx, fallback_h * 0.5, 0.0)
			_add_static_box_col(parent, Vector3(wing_w, fallback_h, fallback_d), gate_pos + local_c.rotated(Vector3.UP, yaw_r), Vector3(0.0, yaw_deg, 0.0), asset_id + "_wing", "%sWingCol_%s" % [prefix, tag])


# ---------------------------------------------------------------------------
# 3. 5-Tier Vertical Main City (0 -> +5 -> +10 -> +16 -> +22m) & Modular Stairs
# ---------------------------------------------------------------------------
func _build_five_tier_vertical_city() -> void:
	var deck_pavers: Array[Transform3D] = []
	var bal_xforms: Array[Transform3D] = []

	# === T0 Cross-Vaulted Arcade Underpass (4.35m+ clear height along X=0 & Z=0) ===
	_build_vaulted_arcade_underpass()

	# === T1 (+5.00m): Commercial Ring Wings & South Promenade Overpass Bridge ===
	# T1 West Wing (Tavern & Inn): x in [-34.0, -13.4], z in [-14.0, +13.0], base_y = 0.0 (hollow E-W archway at z in [-3.5, +3.5])
	_add_rect_terrace_with_cross_arch(
		"T1_WestCommercialWing",
		Rect2(-34.0, -14.0, 20.6, 27.0),
		TIER1_HEIGHT_M, 1,
		deck_pavers, bal_xforms,
		[
			[Vector2(-15.5, 13.0), 3.2],   # T0->T1 West Stair landing
			[Vector2(-13.4, 10.5), 3.6],   # Connects to T1 South Promenade
			[Vector2(-25.6, 9.1), 3.0],    # T1->T2 West Stair start
		],
		true # create dedicated occluder node for cross-vault arch ceiling
	)

	# T1 East Wing (Item & Alchemy Shop + Herbalist): x in [+13.4, +34.0], z in [-14.0, +13.0]
	_add_rect_terrace_with_cross_arch(
		"T1_EastCommercialWing",
		Rect2(13.4, -14.0, 20.6, 27.0),
		TIER1_HEIGHT_M, 1,
		deck_pavers, bal_xforms,
		[
			[Vector2(15.5, 13.0), 3.2],    # T0->T1 East Stair landing
			[Vector2(13.4, 10.5), 3.6],    # Connects to T1 South Promenade
			[Vector2(25.6, 9.1), 3.0],     # T1->T2 East Stair start
			[Vector2(13.4, -5.5), 2.8],    # city_lift_lower +5m boarding gate
		],
		true
	)

	# T1 South Ring Promenade Overpass Bridge: x in [-13.4, +13.4], z in [+8.0, +13.0], y = +5.0m (4.35m clear vault!)
	_build_elevated_bridge_deck(
		"T1_SouthRingPromenadeBridge",
		Rect2(-13.4, 8.0, 26.8, 5.0),
		TIER1_HEIGHT_M, 0.65, 1,
		deck_pavers, bal_xforms,
		[[Vector2(-13.4, 10.5), 3.2], [Vector2(13.4, 10.5), 3.2]],
		true # Add to occluder_fade_nodes!
	)

	# T1 Decorative Fountain Tributary Water Channel along East & West Ring edges
	_build_t1_tributary_water_channel()

	# === T2 (+10.00m): Central Windbell Fountain Plaza + Walkable Overpass Skybridges ===
	# T2 Central Plaza: x in [-10.2, +10.2], z in [-12.0, +6.0], y = +10.0m (elevated above T0 Vaulted Arcade!)
	_build_elevated_bridge_deck(
		"T2_CentralWindbellPlaza",
		Rect2(-10.2, -12.0, 20.4, 18.0),
		TIER2_HEIGHT_M, 0.85, 2,
		deck_pavers, bal_xforms,
		[
			[Vector2(-10.2, -0.25), 3.4],  # West Overpass Skybridge mouth
			[Vector2(10.2, -0.25), 3.4],   # East Overpass Skybridge mouth
			[Vector2(10.2, -5.5), 2.8],    # city_lift_lower +10m boarding gate
			[Vector2(0.0, -10.5), 3.6],    # T2->T3 Triumphal Stair mouth
		],
		true # Add to occluder_fade_nodes!
	)

	# West Overpass Skybridge (+10.0m): x in [-34.0, -10.2], z in [-2.5, +2.0] (4.5m wide walkable bridge!)
	_build_elevated_bridge_deck(
		"T2_WestOverpassSkybridge",
		Rect2(-34.0, -2.5, 23.8, 4.5),
		TIER2_HEIGHT_M, 0.78, 2,
		deck_pavers, bal_xforms,
		[
			[Vector2(-10.2, -0.25), 3.4],
			[Vector2(-34.0, -0.25), 3.4],
			[Vector2(-18.6, 2.0), 3.0],    # T1->T2 West Stair landing
			[Vector2(-22.0, -2.5), 2.6],   # NW Lift Skybridge spur mouth
		],
		true
	)

	# East Overpass Skybridge (+10.0m): x in [+10.2, +34.0], z in [-2.5, +2.0]
	_build_elevated_bridge_deck(
		"T2_EastOverpassSkybridge",
		Rect2(10.2, -2.5, 23.8, 4.5),
		TIER2_HEIGHT_M, 0.78, 2,
		deck_pavers, bal_xforms,
		[
			[Vector2(10.2, -0.25), 3.4],
			[Vector2(34.0, -0.25), 3.4],
			[Vector2(18.6, 2.0), 3.0],     # T1->T2 East Stair landing
		],
		true
	)

	# NW Lift Skybridge Spur (+10.0m): x in [-23.8, -20.2], z in [-19.4, -2.5] -> connects West Skybridge to city_lift_upper!
	_build_elevated_bridge_deck(
		"T2_NWLiftSkybridgeSpur",
		Rect2(-23.8, -19.4, 3.6, 16.9),
		TIER2_HEIGHT_M, 0.72, 2,
		deck_pavers, bal_xforms,
		[
			[Vector2(-22.0, -2.5), 2.6],
			[Vector2(-22.0, -19.4), 2.6],  # city_lift_upper +10m boarding gate
		],
		true
	)

	# T2 West Overpass Plaza (Manor & Clocktower): x in [-48.0, -34.0], z in [-10.0, +10.0], y = +10.0m (open E-W cross arch at z in [-3.5, +3.5])
	_add_rect_terrace_with_cross_arch(
		"T2_WestManorClocktowerPlaza",
		Rect2(-48.0, -10.0, 14.0, 20.0),
		TIER2_HEIGHT_M, 2,
		deck_pavers, bal_xforms,
		[[Vector2(-34.0, -0.25), 3.4]],
		true,
		1.10
	)

	# T2 East Overpass Plaza (Adventurer Guild HQ): x in [+34.0, +48.0], z in [-10.0, +10.0], y = +10.0m (open E-W cross arch at z in [-3.5, +3.5])
	_add_rect_terrace_with_cross_arch(
		"T2_EastGuildPlaza",
		Rect2(34.0, -10.0, 14.0, 20.0),
		TIER2_HEIGHT_M, 2,
		deck_pavers, bal_xforms,
		[[Vector2(34.0, -0.25), 3.4]],
		true,
		1.10
	)

	# === T3 (+16.00m): Upper Sacred Sanctuary Terrace (Grand Cathedral + Windbell Monument) ===
	# Left & Right Solid Stone Towers + Central Elevated Sanctuary Span over North Ground Avenue (x in [-20.0, +22.0], z in [-38.0, -23.0])
	_build_elevated_bridge_deck(
		"T3_SacredSanctuaryTerrace",
		Rect2(-20.0, -38.0, 42.0, 15.0),
		TIER3_HEIGHT_M, 0.95, 3,
		deck_pavers, bal_xforms,
		[
			[Vector2(0.0, -23.0), 3.6],    # Triumphal Stair arrival
			[Vector2(-12.5, -33.0), 3.2],  # T3->T4 Stair start
			[Vector2(-20.0, -21.0), 3.0],  # city_lift_upper +16m spur
		],
		true
	)
	# T3 West & East Massive Support Buttress Towers down to T0 (flanking North Ground Avenue x in [-6.5, +6.5] completely clear!)
	_queue_masonry_box(Vector3(12.5, TIER3_HEIGHT_M - 0.95, 14.2), Vector3(-13.6, (TIER3_HEIGHT_M - 0.95) * 0.5, -30.5), Vector3.ZERO, Color("#B59B76"))
	_queue_masonry_box(Vector3(14.5, TIER3_HEIGHT_M - 0.95, 14.2), Vector3(14.6, (TIER3_HEIGHT_M - 0.95) * 0.5, -30.5), Vector3.ZERO, Color("#B59B76"))
	_add_static_box_col(_terrace_root, Vector3(12.5, TIER3_HEIGHT_M - 0.95, 14.2), Vector3(-13.6, (TIER3_HEIGHT_M - 0.95) * 0.5, -30.5), Vector3.ZERO, "sanctuary_buttress", "T3ButtressWestCol")
	_add_static_box_col(_terrace_root, Vector3(14.5, TIER3_HEIGHT_M - 0.95, 14.2), Vector3(14.6, (TIER3_HEIGHT_M - 0.95) * 0.5, -30.5), Vector3.ZERO, "sanctuary_buttress", "T3ButtressEastCol")

	# T3 West Lift Boarding Spur (+16.0m): x in [-20.4, -18.0], z in [-23.2, -19.2]
	_build_elevated_bridge_deck(
		"T3_UpperLiftBoardingSpur",
		Rect2(-20.4, -23.2, 3.0, 4.0),
		TIER3_HEIGHT_M, 0.72, 3,
		deck_pavers, bal_xforms,
		[[Vector2(-20.4, -21.0), 2.8], [Vector2(-17.4, -23.0), 2.8]],
		false
	)

	# === T4 (+22.00m): Crown Sky-Windmill Terrace & Cantilevered Glide Launch Pier ===
	# Main Crown Deck: x in [-42.0, -28.5], z in [-42.0, -22.0], y = +22.0m
	_add_rect_terrace_solid(
		"T4_CrownWindmillSkyDeck",
		Rect2(-42.0, -42.0, 13.5, 20.0),
		0.0, TIER4_HEIGHT_M, 4,
		deck_pavers, bal_xforms,
		[
			[Vector2(-28.5, -33.0), 3.2],  # T3->T4 Stair arrival
			[Vector2(-28.5, -23.5), 3.4],  # Connects to Glide Launch Pier
		]
	)

	# Cantilevered Glide Launch Sky-Pier (+22.0m): x in [-28.5, -23.6], z in [-25.5, -16.8] (zero balustrade on south glide lip!)
	_build_elevated_bridge_deck(
		"T4_GlideLaunchSkyPier",
		Rect2(-28.5, -25.5, 4.9, 8.7),
		TIER4_HEIGHT_M, 0.80, 4,
		deck_pavers, bal_xforms,
		[
			[Vector2(-28.5, -23.5), 3.4],
			[Vector2(-23.6, -21.0), 2.8],  # city_lift_upper +22m boarding gate
			[Vector2(-26.2, -16.8), 4.8],  # OPEN GLIDE LAUNCH LIP!
		],
		false
	)

	# === ALL EXACT MODULAR STAIRS (0 -> +5 -> +10 -> +16 -> +22m) ===
	# 1. T0 -> T1 East Twin-Wing Stair (0.0 -> +2.50 -> +5.00m, 10+10 exact 0.25m steps)
	_build_exact_modular_stair(Vector3(8.0, 0.0, 20.5), Vector3(13.0, 2.50, 20.5), 3.8, 0.25, "T0_T1_East_F1", 0.0, true)
	_add_stair_mid_landing("T0_T1_East_Mid", Rect2(13.0, 18.4, 4.6, 4.2), 0.0, 2.50)
	_build_exact_modular_stair(Vector3(15.5, 2.50, 18.4), Vector3(15.5, TIER1_HEIGHT_M, 13.0), 3.8, 0.25, "T0_T1_East_F2", 0.0, true)

	# 2. T0 -> T1 West Twin-Wing Stair (0.0 -> +2.50 -> +5.00m, 10+10 exact 0.25m steps)
	_build_exact_modular_stair(Vector3(-8.0, 0.0, 20.5), Vector3(-13.0, 2.50, 20.5), 3.8, 0.25, "T0_T1_West_F1", 0.0, true)
	_add_stair_mid_landing("T0_T1_West_Mid", Rect2(-17.6, 18.4, 4.6, 4.2), 0.0, 2.50)
	_build_exact_modular_stair(Vector3(-15.5, 2.50, 18.4), Vector3(-15.5, TIER1_HEIGHT_M, 13.0), 3.8, 0.25, "T0_T1_West_F2", 0.0, true)

	# 3. T1 -> T2 East Stair (+5.00 -> +7.50 -> +10.00m, 10+10 exact 0.25m steps; clear of T1 South Promenade at x in [13.4, 16.6])
	_build_exact_modular_stair(Vector3(25.6, TIER1_HEIGHT_M, 9.1), Vector3(20.6, 7.50, 9.1), 3.6, 0.25, "T1_T2_East_F1", TIER1_HEIGHT_M, true)
	_add_stair_mid_landing("T1_T2_East_Mid", Rect2(16.6, 7.0, 4.0, 4.2), TIER1_HEIGHT_M, 7.50)
	_build_exact_modular_stair(Vector3(18.6, 7.50, 7.0), Vector3(18.6, TIER2_HEIGHT_M, 2.0), 3.6, 0.25, "T1_T2_East_F2", TIER1_HEIGHT_M, true)

	# 4. T1 -> T2 West Stair (+5.00 -> +7.50 -> +10.00m, 10+10 exact 0.25m steps; clear of T1 South Promenade at x in [-16.6, -13.4])
	_build_exact_modular_stair(Vector3(-25.6, TIER1_HEIGHT_M, 9.1), Vector3(-20.6, 7.50, 9.1), 3.6, 0.25, "T1_T2_West_F1", TIER1_HEIGHT_M, true)
	_add_stair_mid_landing("T1_T2_West_Mid", Rect2(-20.6, 7.0, 4.0, 4.2), TIER1_HEIGHT_M, 7.50)
	_build_exact_modular_stair(Vector3(-18.6, 7.50, 7.0), Vector3(-18.6, TIER2_HEIGHT_M, 2.0), 3.6, 0.25, "T1_T2_West_F2", TIER1_HEIGHT_M, true)

	# 5. T2 -> T3 Triumphal Central Stair (+10.00 -> +13.00 -> +16.00m, 12+12 exact 0.25m steps, elevated over North Ave!)
	_build_exact_modular_stair(Vector3(0.0, TIER2_HEIGHT_M, -10.5), Vector3(0.0, 13.00, -15.5), 4.6, 0.25, "T2_T3_Triumphal_F1", TIER2_HEIGHT_M, false)
	_add_stair_mid_landing("T2_T3_Triumphal_Mid", Rect2(-2.6, -18.0, 5.2, 2.5), 12.15, 13.00)
	# Twin masonry support piers flanking North Avenue under T2->T3 mid landing (clear X in [-5.8, +5.8]!)
	for px in [-6.4, 6.4]:
		_queue_masonry_box(Vector3(1.6, 12.5, 2.6), Vector3(px, 6.25, -16.8), Vector3.ZERO, Color("#B59B76"))
		_add_static_box_col(_terrace_root, Vector3(1.6, 12.5, 2.6), Vector3(px, 6.25, -16.8), Vector3.ZERO, "stair_pier", "T2T3Pier_%s" % str(px))
	_queue_masonry_box(Vector3(14.0, 0.85, 2.5), Vector3(0.0, 12.15, -16.75), Vector3.ZERO, Color("#C8B18E"))
	_build_exact_modular_stair(Vector3(0.0, 13.00, -18.0), Vector3(0.0, TIER3_HEIGHT_M, -23.0), 4.6, 0.25, "T2_T3_Triumphal_F2", 12.15, false)

	# 6. T3 -> T4 Crown Sky Stair (+16.00 -> +19.00 -> +22.00m, 12+12 exact 0.25m steps)
	_build_exact_modular_stair(Vector3(-12.5, TIER3_HEIGHT_M, -33.0), Vector3(-18.0, 19.00, -33.0), 3.8, 0.25, "T3_T4_Crown_F1", TIER3_HEIGHT_M, true)
	_add_stair_mid_landing("T3_T4_Crown_Mid", Rect2(-23.0, -35.2, 5.0, 4.4), 0.0, 19.00)
	_build_exact_modular_stair(Vector3(-23.0, 19.00, -33.0), Vector3(-28.5, TIER4_HEIGHT_M, -33.0), 3.8, 0.25, "T3_T4_Crown_F2", 18.20, false)

	# Terrace Deck Pavers & Balustrades (MultiMesh, Shadow OFF)
	var deck_mmis := _build_chunked_multimesh_group(_terrace_root, "plaza_paver_tile_vox", deck_pavers, false, "box", 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, CHUNK_SIZE_M)
	var muted_paver_mat := _get_shared_muted_paver_material()
	for dm in deck_mmis:
		if dm != null:
			dm.material_override = muted_paver_mat
	_build_chunked_multimesh_group(_terrace_root, "stone_balustrade_vox", bal_xforms, true, "box", 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, CHUNK_SIZE_M)


func _build_vaulted_arcade_underpass() -> void:
	# Grand 4.35m+ clear height Vaulted Stone Colonnade beneath T2 Central Plaza & T1 Promenade (along X=0)
	var stone_wall := Color("#9E8767")
	var stone_trim := Color("#B29B7B")
	var stone_dark := Color("#8A7B6A")
	var arch_light := Color("#DECBB0")

	for z_pier in [12.5, 8.0, 4.0, -4.0, -8.0, -12.0]:
		for side_s in [-1.0, 1.0]:
			var px: float = side_s * 6.5
			var top_h: float = 4.35 if z_pier >= 7.5 else 9.15
			_queue_masonry_box(Vector3(1.5, top_h, 1.5), Vector3(px, top_h * 0.5, z_pier), Vector3.ZERO, stone_wall)
			_queue_masonry_box(Vector3(1.8, 0.36, 1.8), Vector3(px, 0.18, z_pier), Vector3.ZERO, stone_dark)
			_queue_masonry_box(Vector3(1.8, 0.30, 1.8), Vector3(px, 4.25, z_pier), Vector3.ZERO, stone_trim)
			_add_static_box_col(_terrace_root, Vector3(1.6, top_h, 1.6), Vector3(px, top_h * 0.5, z_pier), Vector3.ZERO, "arcade_pier", "ArcadePier_%s_%s" % [str(px), str(z_pier)])
			# Stepped stone arch haunches spanning inward toward avenue (clear center X in [-4.5, +4.5] at y>=4.35!)
			if z_pier < 7.5:
				_queue_masonry_box(Vector3(1.4, 1.4, 1.2), Vector3(px - side_s * 1.1, 8.45, z_pier), Vector3.ZERO, stone_trim)
				_queue_masonry_box(Vector3(2.2, 0.65, 1.1), Vector3(px - side_s * 2.0, 8.85, z_pier), Vector3.ZERO, arch_light)

	# Cross-arcade piers flanking E-W ground street at z = ±4.2m under T1 West/East Wings
	for x_pier in [-32.5, -24.0, -15.0, 15.0, 24.0, 32.5]:
		for side_z in [-4.2, 4.2]:
			_queue_masonry_box(Vector3(1.4, 4.35, 1.4), Vector3(x_pier, 2.175, side_z), Vector3.ZERO, stone_wall)
			_queue_masonry_box(Vector3(1.65, 0.32, 1.65), Vector3(x_pier, 0.16, side_z), Vector3.ZERO, stone_dark)
			_add_static_box_col(_terrace_root, Vector3(1.45, 4.35, 1.45), Vector3(x_pier, 2.175, side_z), Vector3.ZERO, "arcade_pier", "EWArcadePier_%s_%s" % [str(x_pier), str(side_z)])


func _add_rect_terrace_with_cross_arch(
	plat_name: String,
	rect: Rect2,
	top_y: float,
	tier: int,
	deck_pavers: Array[Transform3D],
	bal_xforms: Array[Transform3D],
	bal_gaps: Array,
	register_occluder: bool,
	arch_thick: float = 0.65
) -> void:
	# Splits into South solid mass (z in [+3.5, rect.end.y]), North solid mass (z in [rect.position.y, -3.5]),
	# and elevated vaulted ceiling bridge over z in [-3.5, +3.5] -> >= 4.35m clear E-W avenue!
	var x0 := rect.position.x
	var x1 := rect.end.x
	var z0 := rect.position.y
	var z1 := rect.end.y
	var cx := (x0 + x1) * 0.5
	var w := rect.size.x

	var stone_wall := Color("#B59B76")
	var stone_trim := Color("#C8B18E")
	var coping := Color("#DECBB0")
	var arch_z0 := -3.5
	var arch_z1 := 3.5

	# North & South solid masonry blocks (base_y = 0.0 -> top_y)
	for sub in [
		{"name": plat_name + "_North", "z_a": z0, "z_b": arch_z0},
		{"name": plat_name + "_South", "z_a": arch_z1, "z_b": z1},
	]:
		var za := float(sub["z_a"])
		var zb := float(sub["z_b"])
		var d := zb - za
		var cz := (za + zb) * 0.5
		_queue_masonry_box(Vector3(w, top_y - 0.375, d), Vector3(cx, (top_y - 0.375) * 0.5, cz), Vector3.ZERO, Color("#9E8767"))
		_queue_masonry_box(Vector3(w + 0.18, 0.35, d + 0.18), Vector3(cx, top_y - 0.20, cz), Vector3.ZERO, Color("#B29B7B"))
		_add_static_box_col(_terrace_root, Vector3(w, top_y, d), Vector3(cx, top_y * 0.5, cz), Vector3.ZERO, "terrace", str(sub["name"]) + "_Col", true)

	# Elevated central arch deck over z in [-3.5, +3.5] -> registered in occluder_fade_nodes!
	var arch_boxes := [
		{"size": Vector3(w, arch_thick - 0.105, arch_z1 - arch_z0), "pos": Vector3(cx, top_y - 0.105 - (arch_thick - 0.105) * 0.5, 0.0), "col": Color("#9E8767")},
		{"size": Vector3(w + 0.18, 0.08, arch_z1 - arch_z0), "pos": Vector3(cx, top_y - 0.065, 0.0), "col": Color("#C9B496")},
	]
	_build_dedicated_occluder_mesh(plat_name + "_VaultBridgeMesh", arch_boxes, _terrace_root, register_occluder)
	_add_static_box_col(_terrace_root, Vector3(w, arch_thick, arch_z1 - arch_z0), Vector3(cx, top_y - arch_thick * 0.5, 0.0), Vector3.ZERO, "terrace_arch_deck", plat_name + "_ArchCol", true)

	# Full deck pavers & perimeter balustrades across entire rect
	_fill_rect_deck_pavers(rect, top_y, deck_pavers)
	_add_rect_balustrades(rect, top_y, bal_xforms, bal_gaps)
	_terrace_rect_metas.append({"name": plat_name, "rect": rect, "tier": tier, "y": top_y})


func _add_rect_terrace_solid(
	plat_name: String,
	rect: Rect2,
	base_y: float,
	top_y: float,
	tier: int,
	deck_pavers: Array[Transform3D],
	bal_xforms: Array[Transform3D],
	bal_gaps: Array
) -> void:
	var h := top_y - base_y
	if h <= 0.1:
		return
	var cx := rect.position.x + rect.size.x * 0.5
	var cz := rect.position.y + rect.size.y * 0.5
	var w := rect.size.x
	var d := rect.size.y
	var stone_wall := Color("#9E8767")
	var stone_trim := Color("#B29B7B")
	var stone_dark := Color("#7C6D5D")
	var coping := Color("#C9B496")

	_queue_masonry_box(Vector3(w + 0.28, minf(0.40, h * 0.2), d + 0.28), Vector3(cx, base_y + minf(0.20, h * 0.1), cz), Vector3.ZERO, stone_dark)
	_queue_masonry_box(Vector3(w, h - 0.345, d), Vector3(cx, base_y + (h - 0.345) * 0.5, cz), Vector3.ZERO, stone_wall)
	_queue_masonry_box(Vector3(w + 0.16, 0.32, d + 0.16), Vector3(cx, top_y - 0.185, cz), Vector3.ZERO, stone_trim)
	_queue_masonry_box(Vector3(w, 0.06, d), Vector3(cx, top_y - 0.055, cz), Vector3.ZERO, coping)

	_add_static_box_col(_terrace_root, Vector3(w, h, d), Vector3(cx, base_y + h * 0.5, cz), Vector3.ZERO, "terrace", plat_name + "_Col", true)
	_fill_rect_deck_pavers(rect, top_y, deck_pavers)
	_add_rect_balustrades(rect, top_y, bal_xforms, bal_gaps)
	_terrace_rect_metas.append({"name": plat_name, "rect": rect, "tier": tier, "y": top_y})


func _build_elevated_bridge_deck(
	bridge_name: String,
	rect: Rect2,
	top_y: float,
	slab_thick: float,
	tier: int,
	deck_pavers: Array[Transform3D],
	bal_xforms: Array[Transform3D],
	bal_gaps: Array,
	register_occluder: bool
) -> void:
	var cx := rect.position.x + rect.size.x * 0.5
	var cz := rect.position.y + rect.size.y * 0.5
	var w := rect.size.x
	var d := rect.size.y
	var stone_wall := Color("#9E8767")
	var stone_trim := Color("#B29B7B")
	var coping := Color("#C9B496")

	var boxes := [
		{"size": Vector3(w, slab_thick - 0.165, d), "pos": Vector3(cx, top_y - 0.165 - (slab_thick - 0.165) * 0.5, cz), "col": stone_wall},
		{"size": Vector3(w + 0.16, 0.14, d + 0.16), "pos": Vector3(cx, top_y - 0.095, cz), "col": stone_trim},
		{"size": Vector3(w, 0.04, d), "pos": Vector3(cx, top_y - 0.045, cz), "col": coping},
	]
	_build_dedicated_occluder_mesh(bridge_name + "_Mesh", boxes, _terrace_root, register_occluder)
	_add_static_box_col(_terrace_root, Vector3(w, slab_thick, d), Vector3(cx, top_y - slab_thick * 0.5, cz), Vector3.ZERO, "skybridge_deck", bridge_name + "_Col", true)
	_fill_rect_deck_pavers(rect, top_y, deck_pavers)
	_add_rect_balustrades(rect, top_y, bal_xforms, bal_gaps)

	var meta := {"name": bridge_name, "rect": rect, "tier": tier, "y": top_y}
	if "Skybridge" in bridge_name or "Promenade" in bridge_name:
		_skybridge_rect_metas.append(meta)
	else:
		_terrace_rect_metas.append(meta)


func _add_stair_mid_landing(land_name: String, rect: Rect2, base_y: float, top_y: float) -> void:
	var h := top_y - base_y
	if h <= 0.1:
		return
	var cx := rect.position.x + rect.size.x * 0.5
	var cz := rect.position.y + rect.size.y * 0.5
	_queue_masonry_box(Vector3(rect.size.x, h - 0.105, rect.size.y), Vector3(cx, base_y + (h - 0.105) * 0.5, cz), Vector3.ZERO, Color("#9E8767"))
	_queue_masonry_box(Vector3(rect.size.x + 0.12, 0.08, rect.size.y + 0.12), Vector3(cx, top_y - 0.065, cz), Vector3.ZERO, Color("#C9B496"))
	_add_static_box_col(_terrace_root, Vector3(rect.size.x, h, rect.size.y), Vector3(cx, base_y + h * 0.5, cz), Vector3.ZERO, "stair_landing", land_name + "_Col", true)


func _fill_rect_deck_pavers(rect: Rect2, top_y: float, deck_pavers: Array[Transform3D]) -> void:
	var tile_sz := 1.92
	var x := rect.position.x + 1.15
	var r_idx := 0
	while x <= rect.end.x - 1.15:
		var z := rect.position.y + 1.15
		var c_idx := 0
		while z <= rect.end.y - 1.15:
			var rot := deg_to_rad(float(((r_idx * 3 + c_idx * 5) % 4) * 90))
			deck_pavers.append(Transform3D(Basis(Vector3.UP, rot), Vector3(x, top_y - 0.072, z)))
			z += tile_sz
			c_idx += 1
		x += tile_sz
		r_idx += 1


func _add_rect_balustrades(rect: Rect2, top_y: float, bal_xforms: Array[Transform3D], bal_gaps: Array) -> void:
	var corners: Array[Vector2] = [
		Vector2(rect.position.x, rect.position.y),
		Vector2(rect.end.x, rect.position.y),
		Vector2(rect.end.x, rect.end.y),
		Vector2(rect.position.x, rect.end.y),
	]
	for i in range(4):
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		var edge: Vector2 = b - a
		var elen: float = edge.length()
		if elen < 1.2:
			continue
		var dir2: Vector2 = edge / elen
		var out_n2 := Vector2(dir2.y, -dir2.x) # CW around screen rect -> outward
		var yaw_deg := rad_to_deg(atan2(-dir2.y, dir2.x))
		var yaw_rad := deg_to_rad(yaw_deg)
		var d := 1.25
		while d <= elen - 1.20:
			var pt: Vector2 = a + dir2 * d - out_n2 * 0.24
			if not _is_near_any_gap(pt, bal_gaps):
				bal_xforms.append(Transform3D(Basis(Vector3.UP, yaw_rad), Vector3(pt.x, top_y, pt.y)))
			d += 2.45


func _is_near_any_gap(pt: Vector2, gaps: Array) -> bool:
	for g in gaps:
		var gp := g[0] as Vector2
		var gr := float(g[1])
		if pt.distance_to(gp) <= gr:
			return true
	return false


func _build_t1_tributary_water_channel() -> void:
	# Decorative Xenoblade-style upper canal aqueduct running along T1 East outer rim (x=33.0, z=-12..+10, y=+5.0)
	var curb_col := Color("#C8B18E")
	var water_col := Color("#46B2AB")
	_queue_masonry_box(Vector3(0.24, 0.22, 22.0), Vector3(32.1, TIER1_HEIGHT_M + 0.11, -1.0), Vector3.ZERO, curb_col)
	_queue_masonry_box(Vector3(0.24, 0.22, 22.0), Vector3(33.5, TIER1_HEIGHT_M + 0.11, -1.0), Vector3.ZERO, curb_col)
	_queue_ground_box(Vector3(1.15, 0.12, 21.8), Vector3(32.8, TIER1_HEIGHT_M + 0.06, -1.0), Vector3.ZERO, water_col)
	# Spillway spout dropping visually into T0 East Canal at x=35..38, z=+10..+18
	_queue_ground_box(Vector3(1.10, 5.10, 0.45), Vector3(33.9, 2.50, 10.2), Vector3.ZERO, Color("#6FD3CA"))


func _build_dedicated_occluder_mesh(node_name: String, box_list: Array, parent: Node3D, register_occluder: bool) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in box_list:
		var sz: Vector3 = b["size"]
		var pos: Vector3 = b["pos"]
		var col: Color = (b["col"] as Color).srgb_to_linear()
		_append_box_to_st(st, sz, pos, 0.0, col)
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = _get_shared_procedural_vc_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	if register_occluder:
		occluder_fade_nodes.append(mi)
	return mi


# ---------------------------------------------------------------------------
# 4. City Canals, 3 Walkable Stone Arch Bridges & 3 Spinning Waterwheels
# ---------------------------------------------------------------------------
func _build_canals_bridges_and_waterwheels() -> void:
	var water_st := SurfaceTool.new()
	water_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	_build_polyline_canal("WestCityCanal", WEST_CANAL_POINTS, CANAL_WIDTH, water_st, [
		{"seg": 0, "t": 0.50, "half_t": 0.09}, # WestForestBridge (-66) or WestStreamBridge (-45, -16)
		{"seg": 1, "t": 0.137, "half_t": 0.015}, # WestGateBridge at (-36, 0)
		{"seg": 1, "t": 0.343, "half_t": 0.015}, # WestHarborBridge at (-36, +24)
		{"seg": 1, "t": 0.88, "half_t": 0.015},  # SouthHarborWestCanalBridge (-36, +86)
	])
	_build_polyline_canal("EastCityCanal", EAST_CANAL_POINTS, EAST_CANAL_WIDTH, water_st, [
		{"seg": 0, "t": 0.097, "half_t": 0.04}, # EastMarketBridge at (+38, +26)
		{"seg": 0, "t": 0.824, "half_t": 0.04}, # SouthHarborEastCanalBridge (+38, +86)
	])

	var water_mi := MeshInstance3D.new()
	water_mi.name = "CanalWaterSurface"
	water_mi.mesh = water_st.commit()
	water_mi.material_override = _get_shared_canal_water_material()
	water_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_canal_root.add_child(water_mi)

	# 3 Canal Water Gates where West & East Canals cross the city walls
	_build_diagonal_water_gate("WestWaterGate", Vector2(-54.0, -16.0), 90.0, 4.2)
	_build_diagonal_water_gate("SWWaterGate", Vector2(-36.0, 54.0), 0.0, 4.2)
	_build_diagonal_water_gate("SEWaterGate", Vector2(38.0, 54.0), 0.0, 4.0)

	# 3+ Walkable Stone Arch Bridges inside city + harbor channels
	var b_configs := [
		{"name": "WestGateBridge",   "pos": Vector3(-36.0, 0.0, 0.0),   "yaw_deg": 0.0},
		{"name": "WestHarborBridge", "pos": Vector3(-36.0, 0.0, 24.0),  "yaw_deg": 0.0},
		{"name": "EastMarketBridge", "pos": Vector3(38.0, 0.0, 26.0),   "yaw_deg": 0.0},
		{"name": "WestForestBridge", "pos": Vector3(-66.0, 0.0, 0.0),   "yaw_deg": 0.0},
		{"name": "SouthHarborWestBridge", "pos": Vector3(-36.0, 0.0, 86.0), "yaw_deg": 0.0},
		{"name": "SouthHarborEastBridge", "pos": Vector3(38.0, 0.0, 86.0),  "yaw_deg": 0.0},
	]
	for bc in b_configs:
		var bpos: Vector3 = bc["pos"] as Vector3
		var byaw: float = float(bc["yaw_deg"])
		_instantiate_voxel_asset("stone_bridge_vox", str(bc["name"]), bpos, byaw, _canal_root, true, "box")
		_build_stone_bridge_walkable_col(bpos, byaw, str(bc["name"]))
		bridge_specs.append({"name": str(bc["name"]), "pos": bpos, "yaw_deg": byaw})

	# 3 Spinning Canal Waterwheels
	_mount_canal_waterwheel("WestCanalWaterwheel_1", Vector3(-34.1, 1.04, 14.0), 0.0, Vector3(-32.2, 1.04, 14.0))
	_mount_canal_waterwheel("WestCanalWaterwheel_2", Vector3(-34.1, 1.04, 34.0), 0.0, Vector3(-32.2, 1.04, 34.0))
	_mount_canal_waterwheel("EastCanalWaterwheel_3", Vector3(36.2, 1.04, 34.0), 0.0, Vector3(34.3, 1.04, 34.0))


func _build_polyline_canal(tag: String, pts: Array[Vector2], width_m: float, water_st: SurfaceTool, bridge_gaps: Array) -> void:
	var n := pts.size()
	if n < 2:
		return
	var hw := width_m * 0.5
	var bank_w := 0.55
	var left_inner: Array[Vector2] = []
	var right_inner: Array[Vector2] = []
	var left_outer: Array[Vector2] = []
	var right_outer: Array[Vector2] = []
	for i in range(n):
		var d_prev := (pts[i] - pts[i - 1]).normalized() if i > 0 else (pts[1] - pts[0]).normalized()
		var d_next := (pts[i + 1] - pts[i]).normalized() if i < n - 1 else (pts[n - 1] - pts[n - 2]).normalized()
		var n1 := Vector2(d_prev.y, -d_prev.x)
		var n2 := Vector2(d_next.y, -d_next.x)
		var n_avg := (n1 + n2)
		n_avg = n1 if n_avg.length_squared() < 0.001 else n_avg.normalized()
		var scale := 1.0 / maxf(0.45, n_avg.dot(n1))
		left_inner.append(pts[i] + n_avg * (hw * scale))
		right_inner.append(pts[i] - n_avg * (hw * scale))
		left_outer.append(pts[i] + n_avg * ((hw + bank_w) * scale))
		right_outer.append(pts[i] - n_avg * ((hw + bank_w) * scale))

	var bed_col := Color("#5F5347")
	var bank_col := Color("#9B8C7B")
	var coping_col := Color("#B59B76")
	var quay_col := Color("#C8B18E")
	for i in range(n - 1):
		var bed_quad := _ensure_cw_poly([left_inner[i], left_inner[i + 1], right_inner[i + 1], right_inner[i]])
		_queue_ground_poly(bed_quad, CANAL_BED_Y - 0.24, CANAL_BED_Y, bed_col)
		var l_quay := _ensure_cw_poly([left_outer[i], left_outer[i + 1], left_inner[i + 1], left_inner[i]])
		var r_quay := _ensure_cw_poly([right_inner[i], right_inner[i + 1], right_outer[i + 1], right_outer[i]])
		_queue_masonry_poly(l_quay, CANAL_BED_Y, 0.05, bank_col)
		_queue_masonry_poly(r_quay, CANAL_BED_Y, 0.05, bank_col)
		_queue_ground_poly(l_quay, -0.35, -0.006, quay_col)
		_queue_ground_poly(r_quay, -0.35, -0.006, quay_col)
		var w_quad := _ensure_cw_poly([left_inner[i], left_inner[i + 1], right_inner[i + 1], right_inner[i]])
		_emit_water_quad(water_st, w_quad, CANAL_WATER_Y)

		var seg_dir := (pts[i + 1] - pts[i]).normalized()
		var seg_len := pts[i].distance_to(pts[i + 1])
		var yaw_deg := rad_to_deg(atan2(-seg_dir.y, seg_dir.x))
		var cuts: Array = []
		for bg in bridge_gaps:
			if int(bg["seg"]) == i:
				cuts.append([float(bg["t"]) - float(bg["half_t"]), float(bg["t"]) + float(bg["half_t"])])
		var spans := _subtract_intervals(0.01, 0.99, cuts)
		for sp in spans:
			var t0 := float((sp as Vector2).x)
			var t1 := float((sp as Vector2).y)
			var slen := (t1 - t0) * seg_len
			if slen < 1.0:
				continue
			var l_mid := left_inner[i].lerp(left_inner[i + 1], (t0 + t1) * 0.5) + Vector2(seg_dir.y, -seg_dir.x) * 0.24
			var r_mid := right_inner[i].lerp(right_inner[i + 1], (t0 + t1) * 0.5) - Vector2(seg_dir.y, -seg_dir.x) * 0.24
			_queue_masonry_box(Vector3(slen, 0.08, 0.60), Vector3(l_mid.x, 0.06, l_mid.y), Vector3(0.0, yaw_deg, 0.0), coping_col)
			_queue_masonry_box(Vector3(slen, 0.08, 0.60), Vector3(r_mid.x, 0.06, r_mid.y), Vector3(0.0, yaw_deg, 0.0), coping_col)
			_add_static_box_col(_canal_root, Vector3(slen, 1.35, 0.42), Vector3(l_mid.x, 0.675, l_mid.y), Vector3(0.0, yaw_deg, 0.0), "canal_guard", "%s_GuardL_%d" % [tag, i])
			_add_static_box_col(_canal_root, Vector3(slen, 1.35, 0.42), Vector3(r_mid.x, 0.675, r_mid.y), Vector3(0.0, yaw_deg, 0.0), "canal_guard", "%s_GuardR_%d" % [tag, i])


func _emit_water_quad(st: SurfaceTool, quad_cw: Array[Vector2], y: float) -> void:
	if quad_cw.size() < 4:
		return
	st.set_normal(Vector3.UP)
	st.add_vertex(Vector3(quad_cw[0].x, y, quad_cw[0].y))
	st.add_vertex(Vector3(quad_cw[1].x, y, quad_cw[1].y))
	st.add_vertex(Vector3(quad_cw[2].x, y, quad_cw[2].y))
	st.add_vertex(Vector3(quad_cw[0].x, y, quad_cw[0].y))
	st.add_vertex(Vector3(quad_cw[2].x, y, quad_cw[2].y))
	st.add_vertex(Vector3(quad_cw[3].x, y, quad_cw[3].y))


func _build_diagonal_water_gate(tag: String, center_xz: Vector2, yaw_deg: float, arch_span_w: float) -> void:
	var stone_col := Color("#B59B76")
	var dark_col := Color("#8A7B6A")
	var iron_col := Color("#4A4644")
	var top_col := Color("#DECBB0")
	var rot_r := deg_to_rad(yaw_deg)
	var pos := Vector3(center_xz.x, 0.0, center_xz.y)
	var pier_x := arch_span_w * 0.5 + 0.55
	for side_s in [-1.0, 1.0]:
		var p_off := Vector3(side_s * pier_x, 0.0, 0.0).rotated(Vector3.UP, rot_r)
		_queue_masonry_box(Vector3(1.10, WALL_HEIGHT_M, 1.48), pos + p_off + Vector3(0.0, WALL_HEIGHT_M * 0.5, 0.0), Vector3(0.0, yaw_deg, 0.0), stone_col)
		_queue_masonry_box(Vector3(1.22, 0.16, 1.60), pos + p_off + Vector3(0.0, WALL_HEIGHT_M + 0.08, 0.0), Vector3(0.0, yaw_deg, 0.0), top_col)
		_add_static_box_col(_walls_root, Vector3(1.10, WALL_HEIGHT_M, 1.48), pos + p_off + Vector3(0.0, WALL_HEIGHT_M * 0.5, 0.0), Vector3(0.0, yaw_deg, 0.0), "water_gate_pier", tag + "_Pier")
	_queue_masonry_box(Vector3(arch_span_w + 0.20, 2.20, 1.40), pos + Vector3(0.0, WALL_HEIGHT_M - 1.10, 0.0), Vector3(0.0, yaw_deg, 0.0), stone_col)
	_queue_masonry_box(Vector3(arch_span_w + 0.28, 0.24, 1.48), pos + Vector3(0.0, 2.30, 0.0), Vector3(0.0, yaw_deg, 0.0), dark_col)
	for bx_off in [-1.4, -0.7, 0.0, 0.7, 1.4]:
		var b_off := Vector3(bx_off, 1.72, 0.0).rotated(Vector3.UP, rot_r)
		_queue_masonry_box(Vector3(0.12, 1.10, 0.12), pos + b_off, Vector3(0.0, yaw_deg, 0.0), iron_col)
	_add_static_box_col(_walls_root, Vector3(arch_span_w, 2.40, 0.56), pos + Vector3(0.0, 1.20, 0.0), Vector3(0.0, yaw_deg, 0.0), "water_gate_grille", tag + "_GrilleCol")


func _build_stone_bridge_walkable_col(bridge_pos: Vector3, yaw_deg: float, prefix: String) -> void:
	var meta := get_asset_meta("stone_bridge_vox")
	var z_rng: Variant = meta.get("walkable_z_range_m", [-1.48, 1.48])
	var z_min := float((z_rng as Array)[0]) if (z_rng is Array and (z_rng as Array).size() >= 2) else -1.48
	var z_max := float((z_rng as Array)[1]) if (z_rng is Array and (z_rng as Array).size() >= 2) else 1.48
	var pts_raw: Variant = meta.get("deck_slope_control_points", null)
	var ctrl_pts: Array[Vector2] = []
	if pts_raw is Array and (pts_raw as Array).size() >= 2:
		for p in (pts_raw as Array):
			if p is Array and (p as Array).size() >= 2:
				ctrl_pts.append(Vector2(float((p as Array)[0]), float((p as Array)[1])))
	else:
		ctrl_pts = [Vector2(-2.40, 0.04), Vector2(-1.20, 0.36), Vector2(-0.40, 0.48), Vector2(0.40, 0.48), Vector2(1.20, 0.36), Vector2(2.40, 0.04)]
	if ctrl_pts[0].y > 0.01:
		ctrl_pts.insert(0, Vector2(ctrl_pts[0].x - 0.25, 0.0))
	if ctrl_pts[ctrl_pts.size() - 1].y > 0.01:
		ctrl_pts.append(Vector2(ctrl_pts[ctrl_pts.size() - 1].x + 0.25, 0.0))

	var sb := StaticBody3D.new()
	sb.name = prefix + "_DeckRampCol"
	sb.set_meta("audit_kind", "walkable")
	sb.set_meta("audit_semantic", "stone_bridge_deck")
	_canal_root.add_child(sb)
	var rot_r := deg_to_rad(yaw_deg)
	for i in range(ctrl_pts.size() - 1):
		var a := ctrl_pts[i]
		var b := ctrl_pts[i + 1]
		var y_bot := -0.25
		var local_verts := [
			Vector3(a.x, y_bot, z_min), Vector3(a.x, y_bot, z_max),
			Vector3(a.x, a.y, z_min),   Vector3(a.x, a.y, z_max),
			Vector3(b.x, y_bot, z_min), Vector3(b.x, y_bot, z_max),
			Vector3(b.x, b.y, z_min),   Vector3(b.x, b.y, z_max),
		]
		var world_verts := PackedVector3Array()
		for lv in local_verts:
			world_verts.append(bridge_pos + lv.rotated(Vector3.UP, rot_r))
		var shp := ConvexPolygonShape3D.new()
		shp.points = world_verts
		var cs := CollisionShape3D.new()
		cs.shape = shp
		sb.add_child(cs)


func _mount_canal_waterwheel(node_name: String, wheel_pos: Vector3, yaw_deg: float, pier_pos: Vector3) -> void:
	var wheel_meta := get_asset_meta("waterwheel_vox")
	waterwheel_axis = _parse_axis_local(wheel_meta.get("rotation_axis", "X"))
	var shaft_len := maxf(0.8, wheel_pos.distance_to(pier_pos))
	var shaft_mid := (wheel_pos + pier_pos) * 0.5
	_queue_masonry_box(Vector3(shaft_len + 0.35, 0.22, 0.22), shaft_mid, Vector3(0.0, yaw_deg, 0.0), Color("#643F27"))
	_queue_masonry_box(Vector3(0.62, wheel_pos.y + 0.22, 0.72), Vector3(pier_pos.x, (wheel_pos.y + 0.22) * 0.5, pier_pos.z), Vector3(0.0, yaw_deg, 0.0), Color("#9B8C7B"))
	var w_inst := _instantiate_voxel_asset("waterwheel_vox", node_name, wheel_pos, yaw_deg, _canal_root, false, "box", 0.0, false)
	if w_inst != null:
		w_inst.position = wheel_pos
		w_inst.rotation.y = deg_to_rad(yaw_deg)
		waterwheels_all.append(w_inst)
		if waterwheel_node == null:
			waterwheel_node = w_inst


static func _parse_axis_local(axis_var: Variant) -> Vector3:
	var s := str(axis_var).strip_edges().to_lower()
	match s:
		"-x": return Vector3.LEFT
		"y", "+y": return Vector3.UP
		"-y": return Vector3.DOWN
		"z", "+z": return Vector3.BACK
		"-z": return Vector3.FORWARD
		_: return Vector3.RIGHT


# ---------------------------------------------------------------------------
# 5. Main City Buildings Across T0..T4 + Mia Open Courtyard + Skyline
# ---------------------------------------------------------------------------
func _build_city_buildings_and_workshops() -> void:
	# === T0 (y = 0.0m): Weapon Smith Shop (SW), Mia Bakery Courtyard (SE), North Gate Forecourt ===
	# weapon_smith_shop (blacksmith_forge_vox) at (-20.0, 0.0, 26.0), >= 41m from Mia!
	var smith_pos := Vector3(-20.0, 0.0, 26.0)
	blacksmith_node = _instantiate_voxel_asset("blacksmith_forge_vox", "WeaponSmithShop", smith_pos, 28.0, _buildings_root, true, "box")
	_register_chimney_from_node(blacksmith_node, "blacksmith_forge_vox", "BlacksmithChimneySmoke", smith_pos + Vector3(0.8, 4.6, -1.0))
	_resolve_forge_fire_pos(blacksmith_node, smith_pos)
	var anvil_pos := smith_pos + Vector3(2.2, 0.0, 3.6).rotated(Vector3.UP, deg_to_rad(28.0))
	_instantiate_voxel_asset("int_forge_hearth_anvil_vox", "OpenForge_Anvil", anvil_pos, 14.0, _buildings_root, true, "box", 0.0, true, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_instantiate_voxel_asset("int_weapon_rack_vox", "OpenForge_WeaponRack", smith_pos + Vector3(3.8, 0.0, 1.8).rotated(Vector3.UP, deg_to_rad(28.0)), 40.0, _buildings_root, true, "box", 0.0, true, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	building_count += 1
	open_workshops.append({
		"id": "open_blacksmith_forge", "title": "露天铁匠锻造棚", "short_label": "铁匠棚",
		"pos": anvil_pos, "inspect_pos": smith_pos + Vector3(2.4, 0.0, 5.2).rotated(Vector3.UP, deg_to_rad(28.0)),
		"yaw_deg": 28.0, "description": "霍克师傅的露天打铁砧与兵器架，走进铺内可选购各色精钢武器与铠甲。", "color": Color("#C9422B"),
	})

	# Mia's Open Bakery Courtyard (mia_world_pos = (21.8, 0.0, 26.0), 12m+ door-free!)
	mia_world_pos = Vector3(21.8, 0.0, 26.0)
	var bpos := Vector3(28.2, 0.0, 25.5)
	bakery_node = _instantiate_voxel_asset("bakery_vox", "OpenBakeryCourtyard", bpos, -68.0, _buildings_root, true, "box")
	_register_chimney_from_node(bakery_node, "bakery_vox", "BakeryChimneySmoke", bpos + Vector3(0.0, 4.4, 0.0))
	chimney_world_pos = bpos + Vector3(0.0, 4.4, 0.0)
	var oven_pos := Vector3(27.0, 0.0, 20.6)
	_instantiate_voxel_asset("int_bakery_oven_vox", "OpenBakery_Oven", oven_pos, -24.0, _buildings_root, true, "box", 0.0, true, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_instantiate_voxel_asset("int_pastry_table_vox", "OpenBakery_PastryTable", Vector3(24.6, 0.0, 21.6), -20.0, _buildings_root, true, "box", 0.0, true, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_build_open_timber_pergola(Vector3(25.6, 0.0, 21.0), -22.0, 4.6, 2.8, Color("#7A4F2F"), Color("#D99636"))
	building_count += 1
	open_workshops.append({
		"id": "open_bakery_courtyard", "title": "米娅露天面点庭院", "short_label": "面包坊",
		"pos": oven_pos, "inspect_pos": Vector3(25.6, 0.0, 22.8),
		"yaw_deg": -24.0, "description": "香气扑鼻的露天石砌烤炉与蜜饼展柜，刚出炉的软白蜜饼正在木棚下晾凉。", "color": Color("#D98829"),
	})

	# T0 North Gate Garrison Forecourt (baron & lina preserved at exact P0_S02 coordinates!)
	baron_world_pos = Vector3(-3.6, 0.0, -47.0)
	lina_world_pos = Vector3(3.4, 0.0, -47.5)
	barracks_node = _instantiate_voxel_asset("garrison_barracks_vox", "GarrisonBarracks", Vector3(-16.5, 0.0, -44.5), 72.0, _buildings_root, true, "box")
	building_count += 1

	# T0 Canal Mill & Waterfront Buildings (clear of canals/bridges/roads)
	granary_node = _instantiate_voxel_asset("granary_mill_vox", "WestCanalMill", Vector3(-44.5, 0.0, 12.5), 14.0, _buildings_root, true, "box")
	building_count += 1
	open_workshops.append({
		"id": "open_lakeside_mill", "title": "西渠水车磨坊", "short_label": "水车磨",
		"pos": Vector3(-44.5, 0.0, 12.5), "inspect_pos": Vector3(-42.5, 0.0, 16.5),
		"yaw_deg": 14.0, "description": "西渠清流推动水车日夜旋转，磨坊将东区麦田的新麦磨成雪白面粉。", "color": Color("#8C6D3F"),
	})

	# === T1 (+5.00m): Commercial Ring Wings ===
	# T1 West Wing: tavern_inn
	var tavern_pos := Vector3(-26.5, TIER1_HEIGHT_M, -3.0)
	tavern_node = _instantiate_voxel_asset("tavern_inn_vox", "MorningwindTavernInn", tavern_pos, 68.0, _buildings_root, true, "box")
	_register_chimney_from_node(tavern_node, "tavern_inn_vox", "TavernChimneySmoke", tavern_pos + Vector3(0.0, 5.4, 0.0))
	if tavern_node != null:
		occluder_fade_nodes.append(tavern_node)
	building_count += 1

	# T1 East Wing: item_alchemy_shop (alchemy_observatory_vox) + companion herbalist_shop_vox
	var obs_pos := Vector3(28.0, TIER1_HEIGHT_M, -4.0)
	observatory_node = _instantiate_voxel_asset("alchemy_observatory_vox", "ItemAlchemyShop", obs_pos, -72.0, _buildings_root, true, "box")
	_register_chimney_from_node(observatory_node, "alchemy_observatory_vox", "AlchemyChimneySmoke", obs_pos + Vector3(0.0, 4.72, 0.0))
	if observatory_node != null:
		occluder_fade_nodes.append(observatory_node)
	building_count += 1

	herbalist_node = _instantiate_voxel_asset("herbalist_shop_vox", "T1HerbalistAnnex", Vector3(31.2, TIER1_HEIGHT_M, 9.2), -76.0, _buildings_root, true, "box")
	building_count += 1
	var caul_pos := Vector3(24.0, TIER1_HEIGHT_M, 3.8)
	_instantiate_voxel_asset("int_alchemy_cauldron_orrery_vox", "T1OpenAlchemyCauldron", caul_pos, -20.0, _buildings_root, true, "box", 0.0, true, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	open_workshops.append({
		"id": "open_alchemy_bench", "title": "商业环台露天炼金釜", "short_label": "炼金釜",
		"pos": caul_pos, "inspect_pos": Vector3(22.2, TIER1_HEIGHT_M, 4.4),
		"yaw_deg": -20.0, "description": "翠青炼金坩埚冒泡沸腾，楼内炼金坊可合成晨风圣露等高阶秘药。", "color": Color("#2E8F82"),
	})

	# === T2 (+10.00m): Central Windbell Fountain Plaza, Guild HQ, Manor & Clocktower ===
	fountain_world_pos = Vector3(0.0, TIER2_HEIGHT_M, -2.0)
	fountain_node = _instantiate_voxel_asset("fountain_vox", "CentralWindbellFountain", fountain_world_pos, 0.0, _buildings_root, true, "cylinder", 1.58)
	morris_world_pos = Vector3(3.2, TIER2_HEIGHT_M, 3.2)

	# East Overpass Plaza: adventurer_guild_hq + 5th Open Workshop (Outdoor Guild Quest Board)
	var guild_pos := Vector3(43.0, TIER2_HEIGHT_M, -0.5)
	guild_hall_node = _instantiate_voxel_asset("guild_hall_vox", "AdventurerGuildHQ", guild_pos, -90.0, _buildings_root, true, "box")
	if guild_hall_node != null:
		occluder_fade_nodes.append(guild_hall_node)
	building_count += 1
	var qboard_pos := Vector3(36.8, TIER2_HEIGHT_M, 5.6)
	_instantiate_voxel_asset("int_quest_board_vox", "OpenGuild_QuestBoard", qboard_pos, -35.0, _buildings_root, true, "box", 0.0, true, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	open_workshops.append({
		"id": "open_adventurer_guild", "title": "冒险者公会室外悬赏栏", "short_label": "悬赏栏",
		"pos": qboard_pos, "inspect_pos": Vector3(36.2, TIER2_HEIGHT_M, 3.8),
		"yaw_deg": -35.0, "description": "冒险者公会门前的室外布告悬赏栏，走进总部二楼柜台即可接取城邦赏金委托。", "color": Color("#3C6EB8"),
	})

	# West Overpass Plaza: manor_clocktower (mayor_manor_vox + clock_tower_vox)
	var manor_pos := Vector3(-43.0, TIER2_HEIGHT_M, -2.5)
	manor_node = _instantiate_voxel_asset("mayor_manor_vox", "MayorManor", manor_pos, 90.0, _buildings_root, true, "box")
	if manor_node != null:
		occluder_fade_nodes.append(manor_node)
	building_count += 1

	clock_tower_node = _instantiate_voxel_asset("clock_tower_vox", "ManorClocktower", Vector3(-43.0, TIER2_HEIGHT_M, 5.5), 90.0, _buildings_root, true, "box")
	if clock_tower_node != null:
		occluder_fade_nodes.append(clock_tower_node)
	building_count += 1

	# === T3 (+16.00m): Sacred Sanctuary Terrace (Grand Cathedral + Windbell Monument) ===
	cathedral_node = _instantiate_voxel_asset("grand_cathedral_vox", "GrandCathedral", Vector3(9.5, TIER3_HEIGHT_M, -32.5), -14.0, _buildings_root, true, "box")
	if cathedral_node != null:
		var cath_mat := _get_shared_cathedral_material()
		var c_stack: Array[Node] = [cathedral_node]
		while not c_stack.is_empty():
			var c_cur: Node = c_stack.pop_back()
			if c_cur is MeshInstance3D and c_cur.name != "ContactShadowDisc":
				var c_mi := c_cur as MeshInstance3D
				if c_mi.mesh != null:
					for s_i in range(c_mi.mesh.get_surface_count()):
						c_mi.set_surface_override_material(s_i, cath_mat)
			for ch in c_cur.get_children():
				c_stack.append(ch)
		occluder_fade_nodes.append(cathedral_node)
	building_count += 1
	monument_node = _instantiate_voxel_asset("windbell_monument_vox", "WindbellMonument", Vector3(-7.5, TIER3_HEIGHT_M, -28.0), 18.0, _buildings_root, true, "box")
	building_count += 1

	# === T4 (+22.00m): Crown Sky-Windmill Terrace ===
	var wm1 := _mount_windmill("Windmill_CrownSky_1", Vector3(-36.5, TIER4_HEIGHT_M, -34.5), 24.0, true)
	windmill_tower = wm1.get("tower") as Node3D
	windmill_blades = wm1.get("blades") as Node3D
	_mount_windmill("Windmill_CrownSky_2", Vector3(-36.5, TIER4_HEIGHT_M, -25.5), 52.0, true)
	# City Watch/Harbor Windmill #3 on T0 NE Quarter (+0m)
	_mount_windmill("Windmill_CityNE_3", Vector3(38.5, 0.0, -34.0), -28.0, true)

	# === City Scenic Townhouses & Cottages (Ground Level T0 Outer Quarters, MultiMesh) ===
	var townhouse_xforms: Array[Transform3D] = [
		Transform3D(Basis(Vector3.UP, deg_to_rad(18.0)), Vector3(-46.5, 0.0, 26.5)),
		Transform3D(Basis(Vector3.UP, deg_to_rad(-24.0)), Vector3(45.5, 0.0, 22.0)),
		Transform3D(Basis(Vector3.UP, deg_to_rad(-16.0)), Vector3(16.0, 0.0, -45.5)),
		Transform3D(Basis(Vector3.UP, deg_to_rad(12.0)), Vector3(26.5, 0.0, -45.5)),
	]
	_build_chunked_multimesh_group(_buildings_root, "townhouse_tall_vox", townhouse_xforms, true, "box", 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, CHUNK_SIZE_M)
	building_count += townhouse_xforms.size()

	var west_house_xforms: Array[Transform3D] = [
		Transform3D(Basis(Vector3.UP, deg_to_rad(14.0)), Vector3(-28.0, 0.0, 42.5)),
		Transform3D(Basis(Vector3.UP, deg_to_rad(-12.0)), Vector3(14.5, 0.0, 44.0)),
		Transform3D(Basis(Vector3.UP, deg_to_rad(28.0)), Vector3(-45.5, 0.0, -36.0)),
	]
	_build_chunked_multimesh_group(_buildings_root, "west_house_vox", west_house_xforms, true, "box", 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, CHUNK_SIZE_M)
	building_count += west_house_xforms.size()

	var cottage_xforms: Array[Transform3D] = [
		Transform3D(Basis(Vector3.UP, deg_to_rad(18.0)), Vector3(-46.0, 0.0, 38.0)),
		Transform3D(Basis(Vector3.UP, deg_to_rad(-22.0)), Vector3(46.0, 0.0, 38.0)),
	]
	_build_chunked_multimesh_group(_buildings_root, "bg_cottage_vox", cottage_xforms, true, "box", 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, CHUNK_SIZE_M)
	building_count += cottage_xforms.size()

	if chimney_positions.size() > 6:
		chimney_positions = chimney_positions.slice(0, 6)


func _build_open_timber_pergola(center_pos: Vector3, yaw_deg: float, width_m: float, depth_m: float, post_col: Color, roof_col: Color) -> void:
	var rot_r := deg_to_rad(yaw_deg)
	var hw := width_m * 0.45
	var hd := depth_m * 0.45
	for sx in [-hw, hw]:
		for sz in [-hd, hd]:
			var p_off := Vector3(sx, 1.35, sz).rotated(Vector3.UP, rot_r)
			_queue_masonry_box(Vector3(0.18, 2.70, 0.18), center_pos + p_off, Vector3(0.0, yaw_deg, 0.0), post_col)
	_queue_masonry_box(Vector3(width_m, 0.12, depth_m), center_pos + Vector3(0.0, 2.74, 0.0), Vector3(0.0, yaw_deg, 0.0), post_col)
	_queue_masonry_box(Vector3(width_m + 0.24, 0.10, depth_m + 0.24), center_pos + Vector3(0.0, 2.86, 0.0), Vector3(0.0, yaw_deg, 0.0), roof_col)


func _mount_windmill(node_prefix: String, tower_pos: Vector3, yaw_deg: float, cast_shadow: bool = true) -> Dictionary:
	building_count += 1
	_windmill_minimap_pts.append(Vector2(tower_pos.x, tower_pos.z))
	var sh_set := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tower := _instantiate_voxel_asset("windmill_tower_vox", node_prefix + "_Tower", tower_pos, yaw_deg, _buildings_root, true, "cylinder", 1.85, true, sh_set)
	var blades: Node3D = null
	if tower != null:
		var wm_meta := get_asset_meta("windmill_tower_vox")
		var hub_local := Vector3(0.0, 4.56, 2.08)
		var hub_raw: Variant = wm_meta.get("hub_local_pos", null)
		if hub_raw is Array and (hub_raw as Array).size() >= 3:
			var ha := hub_raw as Array
			hub_local = Vector3(float(ha[0]), float(ha[1]), float(ha[2]))
		blades = _instantiate_voxel_asset("windmill_blades_vox", node_prefix + "_Blades", hub_local, 0.0, tower, false, "box", 0.0, false, sh_set)
		if blades != null:
			blades.position = hub_local
			windmill_blades_all.append(blades)
	else:
		blades = Node3D.new()
		blades.name = node_prefix + "_BladesFallback"
		blades.position = tower_pos + Vector3(0.0, 4.56, 2.08)
		_buildings_root.add_child(blades)
		windmill_blades_all.append(blades)
	return {"tower": tower, "blades": blades}


func _register_chimney_from_node(bldg: Node3D, asset_id: String, smoke_name: String, fallback_pos: Vector3) -> void:
	var meta := get_asset_meta(asset_id)
	var ch_raw: Variant = meta.get("chimney_top_pos", null)
	if bldg != null and ch_raw is Array and (ch_raw as Array).size() >= 3:
		var ca := ch_raw as Array
		var local_p := Vector3(float(ca[0]), float(ca[1]), float(ca[2]))
		var world_p := bldg.to_global(local_p) if bldg.is_inside_tree() else (bldg.position + local_p.rotated(Vector3.UP, bldg.rotation.y))
		chimney_positions.append({"name": smoke_name, "pos": world_p})
	elif bldg != null:
		chimney_positions.append({"name": smoke_name, "pos": fallback_pos})


func _resolve_forge_fire_pos(bldg: Node3D, forge_pos: Vector3) -> void:
	var meta := get_asset_meta("blacksmith_forge_vox")
	var ff_raw: Variant = meta.get("forge_fire_pos", null)
	if bldg != null and ff_raw is Array and (ff_raw as Array).size() >= 3:
		var fa := ff_raw as Array
		var local_p := Vector3(float(fa[0]), float(fa[1]), float(fa[2]))
		forge_fire_world_pos = bldg.to_global(local_p) if bldg.is_inside_tree() else (bldg.position + local_p.rotated(Vector3.UP, bldg.rotation.y))
	else:
		forge_fire_world_pos = forge_pos + Vector3(1.16, 1.0, -0.88)


# ---------------------------------------------------------------------------
# 6. 2 Multi-Stop Outdoor Mechanical Wind Lifts (city_lift_lower / city_lift_upper)
# ---------------------------------------------------------------------------
func _build_outdoor_wind_lifts() -> void:
	var lift_defs := [
		{
			"id": "city_lift_lower",
			"label": "下城风场升降梯",
			"pos": Vector3(11.8, 0.0, -5.5),
			"stops_y": [0.0, TIER1_HEIGHT_M, TIER2_HEIGHT_M],
			"stop_labels": ["T0 底层工坊街 (0m)", "T1 商业环台 (+5m)", "T2 喷泉广场 (+10m)"],
			"board_dirs": [Vector3(0.0, 0.0, -1.0), Vector3(1.0, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0)],
		},
		{
			"id": "city_lift_upper",
			"label": "上城风场升降梯",
			"pos": Vector3(-22.0, TIER2_HEIGHT_M, -21.0),
			"stops_y": [TIER2_HEIGHT_M, TIER3_HEIGHT_M, TIER4_HEIGHT_M],
			"stop_labels": ["T2 天桥支台 (+10m)", "T3 大圣堂圣台 (+16m)", "T4 风车天空台 (+22m)"],
			"board_dirs": [Vector3(0.0, 0.0, 1.0), Vector3(1.0, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0)],
		},
	]

	for ld in lift_defs:
		var l_id := str(ld["id"])
		var base_pos: Vector3 = ld["pos"] as Vector3
		var stops_y: Array = ld["stops_y"] as Array
		var stop_labels: Array = ld["stop_labels"] as Array
		var b_dirs: Array = ld["board_dirs"] as Array
		var min_y: float = 0.0
		var max_y: float = float(stops_y[stops_y.size() - 1])

		var shaft_root := Node3D.new()
		shaft_root.name = "OutdoorLift_" + l_id
		shaft_root.position = Vector3(base_pos.x, 0.0, base_pos.z)
		_lifts_root.add_child(shaft_root)

		# 4 Corner Bronze Guide Columns from y=0 up to max_y + 2.6m
		var col_bronze := Color("#8B6D3F")
		var col_brass := Color("#C99E46")
		var col_cyan := Color("#4D7E79")
		var col_deck := Color("#C2AE90")
		var shaft_st := SurfaceTool.new()
		shaft_st.begin(Mesh.PRIMITIVE_TRIANGLES)

		for sx in [-1.62, 1.62]:
			for sz in [-1.62, 1.62]:
				var col_h := max_y + 2.6 - min_y
				_append_box_to_st(shaft_st, Vector3(0.24, col_h, 0.24), Vector3(sx, min_y + col_h * 0.5, sz), 0.0, col_bronze.srgb_to_linear())
				_append_box_to_st(shaft_st, Vector3(0.32, 0.22, 0.32), Vector3(sx, max_y + 2.65, sz), 0.0, col_brass.srgb_to_linear())
		# Top bronze ring arch crown
		_append_box_to_st(shaft_st, Vector3(3.52, 0.20, 0.28), Vector3(0.0, max_y + 2.55, -1.62), 0.0, col_brass.srgb_to_linear())
		_append_box_to_st(shaft_st, Vector3(3.52, 0.20, 0.28), Vector3(0.0, max_y + 2.55, 1.62), 0.0, col_brass.srgb_to_linear())
		_append_box_to_st(shaft_st, Vector3(0.28, 0.20, 3.52), Vector3(-1.62, max_y + 2.55, 0.0), 0.0, col_brass.srgb_to_linear())
		_append_box_to_st(shaft_st, Vector3(0.28, 0.20, 3.52), Vector3(1.62, max_y + 2.55, 0.0), 0.0, col_brass.srgb_to_linear())

		# Glowing cyan wind-rune beacon strips at each stop
		var stop_pads: Array[Dictionary] = []
		for si in range(stops_y.size()):
			var sy := float(stops_y[si])
			var bd: Vector3 = b_dirs[si] as Vector3
			var stop_world := Vector3(base_pos.x, sy, base_pos.z)
			var board_world := stop_world + bd * 2.25
			_append_box_to_st(shaft_st, Vector3(3.10, 0.08, 3.10), Vector3(0.0, sy - 0.06, 0.0), 0.0, Color("#3B6978").srgb_to_linear())
			# Small flush boarding threshold plate linking shaft edge to terrace
			_append_box_to_st(shaft_st, Vector3(2.8, 0.16, 0.72) if absf(bd.z) > 0.5 else Vector3(0.72, 0.16, 2.8), Vector3(bd.x * 1.70, sy - 0.08, bd.z * 1.70), 0.0, col_deck.srgb_to_linear())
			stop_pads.append({
				"stop_idx": si,
				"y": sy,
				"label": str(stop_labels[si]),
				"pos": stop_world,
				"board_pos": board_world,
				"exit_pos": board_world,
			})

		var shaft_mi := MeshInstance3D.new()
		shaft_mi.name = "LiftShaftMesh"
		shaft_mi.mesh = shaft_st.commit()
		shaft_mi.material_override = _get_shared_procedural_vc_material()
		shaft_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shaft_root.add_child(shaft_mi)

		# Movable glowing wind-platform node (starts at stops_y[0])
		var plat_node := Node3D.new()
		plat_node.name = "LiftPlatform"
		plat_node.position = Vector3(0.0, float(stops_y[0]), 0.0)
		shaft_root.add_child(plat_node)

		var plat_st := SurfaceTool.new()
		plat_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_append_box_to_st(plat_st, Vector3(3.04, 0.16, 3.04), Vector3(0.0, -0.08, 0.0), 0.0, col_bronze.srgb_to_linear())
		_append_box_to_st(plat_st, Vector3(2.86, 0.04, 2.86), Vector3(0.0, -0.02, 0.0), 0.0, col_deck.srgb_to_linear())
		_append_box_to_st(plat_st, Vector3(1.65, 0.03, 1.65), Vector3(0.0, -0.005, 0.0), 0.0, col_cyan.srgb_to_linear())
		var plat_mi := MeshInstance3D.new()
		plat_mi.name = "LiftDeckMesh"
		plat_mi.mesh = plat_st.commit()
		plat_mi.material_override = _get_shared_procedural_vc_material()
		plat_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plat_node.add_child(plat_mi)

		# Solid walkable platform collider inside plat_node (moves with plat_node!)
		var plat_sb := StaticBody3D.new()
		plat_sb.name = "LiftPlatformCol"
		plat_sb.set_meta("audit_kind", "walkable")
		plat_sb.set_meta("audit_semantic", "outdoor_lift_deck")
		var plat_cs := CollisionShape3D.new()
		var plat_box := BoxShape3D.new()
		plat_box.size = Vector3(3.16, 0.36, 3.16)
		plat_cs.shape = plat_box
		plat_cs.position = Vector3(0.0, -0.18, 0.0)
		plat_sb.add_child(plat_cs)
		plat_node.add_child(plat_sb)

		# Also place resting static floor support discs at stops_y[1..] so player never falls if boarding edge before lift arrives
		for si in range(1, stops_y.size()):
			var sy := float(stops_y[si])
			var bd: Vector3 = b_dirs[si] as Vector3
			_add_static_box_col(shaft_root, Vector3(3.0, 0.25, 0.72) if absf(bd.z) > 0.5 else Vector3(0.72, 0.25, 3.0), Vector3(bd.x * 1.70, sy - 0.125, bd.z * 1.70), Vector3.ZERO, "lift_threshold", "LiftStopThreshold_%d" % si, true)

		if l_id == "city_lift_lower" and lamp_light_count < 26:
			var glow := OmniLight3D.new()
			glow.name = "LiftCyanLight_" + l_id
			glow.position = Vector3(0.0, 0.85, 0.0)
			glow.light_color = Color("#B8DCD4")
			glow.light_energy = 0.42
			glow.omni_range = 5.5
			glow.omni_attenuation = 1.65
			glow.shadow_enabled = false
			plat_node.add_child(glow)
			outdoor_mood_lights.append({"light": glow, "day_e": 0.42, "dusk_e": 0.72, "night_e": 1.15})
			lamp_light_count += 1

		outdoor_lifts.append({
			"id": l_id,
			"label": str(ld["label"]),
			"pos": base_pos,
			"stops_y": stops_y,
			"stop_labels": stop_labels,
			"current_stop_idx": 0,
			"trigger_radius": 2.15,
			"platform_size": Vector2(3.16, 3.16),
			"shaft_node": shaft_root,
			"platform_node": plat_node,
			"platform_body": plat_sb,
			"stop_pads": stop_pads,
		})


# ---------------------------------------------------------------------------
# 7. Four Square Outer Districts (X, Z in [-128, +128]) & Horizon Terrain
# ---------------------------------------------------------------------------
func _build_four_square_outer_districts() -> void:
	# === EAST DISTRICT: Terraced Farmland & Windmills (X in [+55, +124], Z in [-52, +52], 0 -> +2.5 -> +5.0m) ===
	_build_east_farmland_district()
	# === WEST DISTRICT: Ancient Forest, Waterfall Stream & Mossy Ruins (X in [-124, -55], 0 -> +3.0 -> +6.0m) ===
	_build_west_forest_ruins_district()
	# === SOUTH DISTRICT: Caravan Post Road, Stone Harbor Plaza & 3 Parallel Piers (Z in [+55, +124]) ===
	_build_south_harbor_district()
	# === NORTH DISTRICT: Highland Pasture & Stone Watchpost Tower (Z in [-124, -55], 0 -> +4.0 -> +8.0 -> +11.5m) ===
	_build_north_highland_watchpost_district()


func _build_east_farmland_district() -> void:
	# E0 (y=0.0m): X in [54, 76], Z in [-54, +54]
	_add_static_box_col(_countryside_root, Vector3(22.0, 0.80, 108.0), Vector3(65.0, -0.40, 0.0), Vector3.ZERO, "outer_east_e0", "EastE0FloorCol", true)
	# E1 (y=+2.50m): X in [81, 102], Z in [-52, +52]
	_build_terrace_block_with_retaining_wall("EastE1", Rect2(81.0, -52.0, 21.0, 104.0), 0.0, 2.50, Color("#7AA642"), Color("#9B8C7B"))
	# E2 (y=+5.00m): X in [107, 125], Z in [-50, +50]
	_build_terrace_block_with_retaining_wall("EastE2", Rect2(107.0, -50.0, 18.0, 100.0), 2.50, 5.00, Color("#88B44B"), Color("#9B8C7B"))

	# Exact Modular Country Stairs: E0->E1 & E1->E2 (10 + 10 exact 0.25m steps!)
	_build_exact_modular_stair(Vector3(75.0, 0.0, 0.0), Vector3(81.0, 2.50, 0.0), 4.4, 0.25, "East_E0_E1_Stair", 0.0, true)
	_build_exact_modular_stair(Vector3(101.0, 2.50, 0.0), Vector3(107.0, 5.00, 0.0), 4.4, 0.25, "East_E1_E2_Stair", 2.50, true)

	# East District Farmhouses (2), Granaries (2), & 3 Countryside Windmills (total windmills >= 6!)
	var east_buildings := [
		{"id": "bg_cottage_vox", "name": "EastFarmhouse_1", "pos": Vector3(65.5, 0.0, -14.0), "yaw": 12.0, "shadow": GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "label": "东原农舍"},
		{"id": "granary_mill_vox", "name": "EastGranary_1", "pos": Vector3(66.5, 0.0, 16.0), "yaw": -14.0, "shadow": GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "label": "东原粮仓"},
		{"id": "bg_cottage_vox", "name": "EastFarmhouse_2", "pos": Vector3(91.5, 2.50, 18.0), "yaw": -20.0, "shadow": GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "label": "高坡农舍"},
		{"id": "granary_mill_vox", "name": "EastGranary_2", "pos": Vector3(91.5, 2.50, -18.0), "yaw": 16.0, "shadow": GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "label": "梯田粮仓"},
	]
	for eb in east_buildings:
		var ep: Vector3 = eb["pos"] as Vector3
		_instantiate_voxel_asset(str(eb["id"]), str(eb["name"]), ep, float(eb["yaw"]), _countryside_root, true, "box", 0.0, true, eb["shadow"])
		building_count += 1
		countryside_farm_buildings.append({"name": str(eb["label"]), "pos": ep, "kind": str(eb["id"])})

	_mount_windmill("Windmill_EastMid_4", Vector3(93.5, 2.50, -35.0), -22.0, false)
	_mount_windmill("Windmill_EastHighN_5", Vector3(115.5, 5.00, -22.0), -28.0, false)
	_mount_windmill("Windmill_EastHighS_6", Vector3(115.5, 5.00, 22.0), -18.0, false)

	# Neat Stepped Rectangular Wheat Plots across E0, E1, E2 (Shadow OFF, 280m batch)
	var wheat_xforms: Array[Transform3D] = []
	var wheat_plots := [
		{"cx": 66.0, "cz": -32.0, "y": 0.0,  "nx": 2, "nz": 3},
		{"cx": 66.0, "cz": 34.0,  "y": 0.0,  "nx": 2, "nz": 3},
		{"cx": 91.0, "cz": -32.0, "y": 2.50, "nx": 2, "nz": 2},
		{"cx": 91.0, "cz": 34.0,  "y": 2.50, "nx": 2, "nz": 3},
		{"cx": 115.0, "cz": -10.0,"y": 5.00, "nx": 2, "nz": 2},
		{"cx": 115.0, "cz": 10.0, "y": 5.00, "nx": 2, "nz": 2},
	]
	for wp in wheat_plots:
		var wcx := float(wp["cx"])
		var wcz := float(wp["cz"])
		var wy := float(wp["y"])
		wheat_patch_centers.append(Vector2(wcx, wcz))
		var nx_p := int(wp["nx"])
		var nz_p := int(wp["nz"])
		for ix in range(nx_p):
			for iz in range(nz_p):
				var wx := wcx + (float(ix) - float(nx_p - 1) * 0.5) * 4.4
				var wz := wcz + (float(iz) - float(nz_p - 1) * 0.5) * 4.4
				var b_w := Basis(Vector3.UP, float((ix + iz) % 4) * PI * 0.5).scaled(Vector3(1.80, 1.0, 1.80))
				wheat_xforms.append(Transform3D(b_w, Vector3(wx, wy - 0.02, wz)))
	_build_chunked_multimesh_group(_countryside_root, "wheat_field_vox", wheat_xforms, false, "box", 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, 280.0)


func _build_west_forest_ruins_district() -> void:
	# W0 (y=0.0m): X in [-76, -54], Z in [-54, +54] (split around stream at z in [-18, -14] near bridge x=-66)
	_add_static_box_col(_countryside_root, Vector3(22.0, 0.80, 108.0), Vector3(-65.0, -0.40, 0.0), Vector3.ZERO, "outer_west_w0", "WestW0FloorCol", true)
	# W1 (y=+3.00m): X in [-102, -82], Z in [-52, +52]
	_build_terrace_block_with_retaining_wall("WestW1", Rect2(-102.0, -52.0, 20.0, 104.0), 0.0, 3.00, Color("#568B3C"), Color("#7E7668"))
	# W2 (y=+6.00m): X in [-125, -108], Z in [-50, +50]
	_build_terrace_block_with_retaining_wall("WestW2", Rect2(-125.0, -50.0, 17.0, 100.0), 3.00, 6.00, Color("#4D7E36"), Color("#726A5C"))

	# Exact Modular Forest Stairs: W0->W1 & W1->W2 (12 + 12 exact 0.25m steps!)
	_build_exact_modular_stair(Vector3(-75.0, 0.0, 0.0), Vector3(-82.0, 3.00, 0.0), 4.2, 0.25, "West_W0_W1_Stair", 0.0, true)
	_build_exact_modular_stair(Vector3(-101.0, 3.00, 6.0), Vector3(-108.0, 6.00, 6.0), 4.2, 0.25, "West_W1_W2_Stair", 3.00, true)

	# Stepped Forest Cliff Waterfall cascading from W2 (+6m) -> W1 (+3m) -> W0 (-0.14m stream) along z = -16.0
	var wf_z := -16.0
	var rock_c := Color("#746B5E")
	var wf_water_lin := Color("#2B7D92").srgb_to_linear()
	wf_water_lin.a = 0.88
	var wf_foam_lin := Color("#74C4C8").srgb_to_linear()
	wf_foam_lin.a = 0.92
	_queue_masonry_box(Vector3(1.6, 3.10, 2.8), Vector3(-107.2, 4.50, wf_z), Vector3.ZERO, rock_c)
	_queue_masonry_box(Vector3(1.6, 3.10, 2.8), Vector3(-81.2, 1.50, wf_z), Vector3.ZERO, rock_c)
	var wf_st := SurfaceTool.new()
	wf_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# W2 upper trough -> W1 pool -> W0 city-bound stream + stepped plunge foam ribbons
	_append_box_to_st(wf_st, Vector3(12.0, 0.14, 2.4), Vector3(-114.0, 6.07, wf_z), 0.0, wf_water_lin)
	_append_box_to_st(wf_st, Vector3(0.6, 3.20, 2.2), Vector3(-106.5, 4.50, wf_z), 0.0, wf_water_lin)
	_append_box_to_st(wf_st, Vector3(1.1, 0.10, 2.4), Vector3(-105.6, 3.09, wf_z), 0.0, wf_foam_lin)
	_append_box_to_st(wf_st, Vector3(23.0, 0.14, 2.4), Vector3(-93.5, 3.06, wf_z), 0.0, wf_water_lin)
	_append_box_to_st(wf_st, Vector3(0.6, 3.20, 2.2), Vector3(-80.5, 1.50, wf_z), 0.0, wf_water_lin)
	_append_box_to_st(wf_st, Vector3(1.3, 0.09, 2.5), Vector3(-79.4, 0.01, wf_z), 0.0, wf_foam_lin)
	_append_box_to_st(wf_st, Vector3(13.5, 0.10, 3.2), Vector3(-72.5, -0.06, wf_z), 0.0, wf_water_lin)
	var wf_mi := MeshInstance3D.new()
	wf_mi.name = "WestCascadeWaterSurface"
	wf_mi.mesh = wf_st.commit()
	wf_mi.material_override = _get_shared_canal_water_material()
	wf_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_canal_root.add_child(wf_mi)
	waterfall_spray_pos = Vector3(-79.5, 0.45, wf_z)

	# Ancient Mossy Pillar Arch Shrine Ruins on W2 (+6.00m) centered around (-118.5, 6.00, 6.0)
	var ru_c := Vector3(-118.5, 6.00, 6.0)
	var ru_stone := Color("#8D877C")
	var ru_moss := Color("#6E9D40")
	# Flush inlaid shrine pavement at exact y=6.00m (zero vertical step snag!)
	_queue_ground_box(Vector3(7.4, 0.08, 8.6), ru_c + Vector3(0.0, -0.02, 0.0), Vector3.ZERO, ru_stone)
	for px in [-2.6, 2.6]:
		for pz in [-3.0, 3.0]:
			_queue_masonry_box(Vector3(0.85, 3.80, 0.85), ru_c + Vector3(px, 1.90, pz), Vector3.ZERO, ru_stone)
			_queue_masonry_box(Vector3(1.05, 0.24, 1.05), ru_c + Vector3(px, 3.82, pz), Vector3.ZERO, ru_moss)
			_add_static_box_col(_countryside_root, Vector3(0.9, 4.0, 0.9), ru_c + Vector3(px, 2.00, pz), Vector3.ZERO, "ruins_pillar", "WestRuinsPillarCol")
	_queue_masonry_box(Vector3(0.95, 0.65, 7.2), ru_c + Vector3(-2.6, 4.26, 0.0), Vector3.ZERO, ru_stone)
	_queue_masonry_box(Vector3(0.95, 0.65, 7.2), ru_c + Vector3(2.6, 4.26, 0.0), Vector3.ZERO, ru_stone)
	_queue_masonry_box(Vector3(6.2, 0.72, 0.95), ru_c + Vector3(0.0, 4.32, -3.0), Vector3.ZERO, ru_stone)
	_queue_masonry_box(Vector3(4.6, 0.32, 0.85), ru_c + Vector3(0.0, 4.84, -3.0), Vector3.ZERO, ru_moss)


func _build_south_harbor_district() -> void:
	# South Road & Harbor Quay (Z in [+54, +100.0], X in [-54, +54], y = 0.0m, split cleanly by West & East Canals!)
	_add_static_box_col(_countryside_root, Vector3(70.4, 0.80, 46.0), Vector3(1.0, -0.40, 77.0), Vector3.ZERO, "south_harbor_quay", "SouthHarborCenterCol", true)
	_add_static_box_col(_countryside_root, Vector3(17.2, 0.80, 46.0), Vector3(-46.4, -0.40, 77.0), Vector3.ZERO, "south_harbor_quay", "SouthHarborWestCol", true)
	_add_static_box_col(_countryside_root, Vector3(15.2, 0.80, 46.0), Vector3(47.4, -0.40, 77.0), Vector3.ZERO, "south_harbor_quay", "SouthHarborEastCol", true)

	# Straight South Flagged Merchant Post Road + Dressed Stone Harbor Quay Apron (z = 88..100)
	_queue_ground_box(Vector3(9.0, 0.04, 38.0), Vector3(0.0, 0.01, 73.0), Vector3.ZERO, Color("#C9B28E"))
	_queue_ground_box(Vector3(106.0, 0.14, 12.2), Vector3(0.0, -0.05, 94.0), Vector3.ZERO, Color("#B59B76"))
	_queue_ground_box(Vector3(106.0, 0.04, 11.4), Vector3(0.0, 0.015, 94.0), Vector3.ZERO, Color("#DECBB0"))
	# Seawall coping along z = 100.0
	_queue_masonry_box(Vector3(108.0, 0.90, 0.70), Vector3(0.0, -0.25, 100.1), Vector3.ZERO, Color("#8A7B6A"))

	# Caravan Tent Camp (x ≈ -18..-26, z ≈ 70..78, y = 0.0m)
	var camp_c := Vector3(-21.0, 0.0, 74.0)
	_build_open_timber_pergola(camp_c + Vector3(-1.5, 0.0, -1.5), 14.0, 4.6, 3.2, Color("#6D472B"), Color("#3E867B"))
	_build_open_timber_pergola(camp_c + Vector3(-2.5, 0.0, 3.5), -18.0, 4.2, 2.8, Color("#6D472B"), Color("#C98E3A"))
	# Warm campfire ring
	for ri in range(8):
		var a := float(ri) / 8.0 * TAU
		_queue_masonry_box(Vector3(0.36, 0.24, 0.34), camp_c + Vector3(2.8 + cos(a) * 0.65, 0.12, 1.0 + sin(a) * 0.65), Vector3.ZERO, Color("#7A7065"))
	_queue_ground_box(Vector3(0.42, 0.34, 0.42), camp_c + Vector3(2.8, 0.25, 1.0), Vector3(0.0, 22.0, 0.0), Color("#FF7D24"))
	_queue_ground_box(Vector3(0.24, 0.46, 0.24), camp_c + Vector3(2.8, 0.44, 1.0), Vector3(0.0, 45.0, 0.0), Color("#FFD25A"))
	_add_static_cyl_col(_props_root, 0.85, 1.1, camp_c + Vector3(2.8, 0.55, 1.0), "caravan_campfire", "SouthCaravanFireCol")
	if lamp_light_count < 26:
		var fl := OmniLight3D.new()
		fl.name = "SouthCaravanFireLight"
		fl.position = camp_c + Vector3(2.8, 1.25, 1.0)
		fl.light_color = Color("#FFAE48")
		fl.light_energy = 1.85
		fl.omni_range = 8.5
		fl.omni_attenuation = 1.65
		fl.shadow_enabled = false
		_props_root.add_child(fl)
		outdoor_mood_lights.append({"light": fl, "day_e": 1.85, "dusk_e": 2.9, "night_e": 4.2})
		lamp_light_count += 1

	# 3 Parallel Walkable Wooden Harbor Piers (z = +100.0 .. +122.0, flush deck y = +0.04m)
	for p_spec in [
		{"name": "SouthHarborPier_West",   "x": -22.0, "w": 4.4},
		{"name": "SouthHarborPier_Center", "x": 0.0,   "w": 5.2},
		{"name": "SouthHarborPier_East",   "x": 22.0,  "w": 4.4},
	]:
		_build_wooden_pier(Vector3(float(p_spec["x"]), 0.04, 111.0), float(p_spec["w"]), 22.0, 0.0, true, str(p_spec["name"]))

	# Cargo crates & moored sailboats alongside piers (procedural voxel ships!)
	for cr_p in [Vector3(-19.5, 0.04, 108.0), Vector3(2.0, 0.04, 104.5), Vector3(20.0, 0.04, 112.0), Vector3(-12.0, 0.02, 95.0), Vector3(14.0, 0.02, 95.5)]:
		_queue_masonry_box(Vector3(0.9, 0.72, 0.9), cr_p + Vector3(0.0, 0.36, 0.0), Vector3(0.0, 12.0, 0.0), Color("#8B5F3C"))
		_queue_masonry_box(Vector3(0.68, 0.54, 0.68), cr_p + Vector3(0.75, 0.27, 0.25), Vector3(0.0, -18.0, 0.0), Color("#A67549"))
		_add_static_box_col(_props_root, Vector3(1.6, 0.85, 1.3), cr_p + Vector3(0.35, 0.425, 0.1), Vector3.ZERO, "harbor_crates", "HarborCrateCol")


func _build_north_highland_watchpost_district() -> void:
	# N0 (y=0.0m): Z in [-75, -54], X in [-54, +54]
	_add_static_box_col(_countryside_root, Vector3(108.0, 0.80, 21.0), Vector3(0.0, -0.40, -64.5), Vector3.ZERO, "outer_north_n0", "NorthN0FloorCol", true)
	# N1 (y=+4.00m): Highland Pasture Z in [-98, -83], X in [-52, +52]
	_build_terrace_block_with_retaining_wall("NorthN1", Rect2(-52.0, -98.0, 104.0, 15.0), 0.0, 4.00, Color("#7CB248"), Color("#8A7B6A"))
	# N2 (y=+8.00m): Watchpost Plateau Z in [-125, -104], X in [-50, +50]
	_build_terrace_block_with_retaining_wall("NorthN2", Rect2(-50.0, -125.0, 100.0, 21.0), 4.00, 8.00, Color("#6EA43E"), Color("#7E7366"))

	# Exact Modular Highland Stairs: N0->N1 (16 steps) & N1->N2 (16 steps)
	_build_exact_modular_stair(Vector3(0.0, 0.0, -75.0), Vector3(0.0, 4.00, -83.0), 5.0, 0.25, "North_N0_N1_Stair", 0.0, true)
	_build_exact_modular_stair(Vector3(0.0, 4.00, -96.0), Vector3(0.0, 8.00, -104.0), 4.8, 0.25, "North_N1_N2_Stair", 4.00, true)

	# Northern Stone Watchpost & Walkable Battlement Lookout Tower at (0.0, 8.00, -114.5) -> summit y = +11.50m!
	var wp_c := Vector3(0.0, 8.00, -114.5)
	var stone_wall := Color("#9E8E7A")
	var stone_trim := Color("#C8B18E")
	var stone_deck := Color("#DECBB0")
	# Walkable Keep Base Block (12m x 3.5m x 8m -> top y = 11.50m!)
	_queue_masonry_box(Vector3(12.0, 3.30, 8.0), wp_c + Vector3(0.0, 1.65, 0.0), Vector3.ZERO, stone_wall)
	_queue_masonry_box(Vector3(12.4, 0.20, 8.4), wp_c + Vector3(0.0, 3.40, 0.0), Vector3.ZERO, stone_deck)
	_add_static_box_col(_countryside_root, Vector3(12.0, 3.50, 8.0), wp_c + Vector3(0.0, 1.75, 0.0), Vector3.ZERO, "north_watchpost", "NorthWatchpostBaseCol", true)
	# Battlement merlons along roof rim (leaving stair mouth open on East side x = +6.0, z = -114.5!)
	for mx in [-5.4, -2.8, 0.0, 2.8, 5.4]:
		_queue_masonry_box(Vector3(1.3, 0.65, 0.42), wp_c + Vector3(mx, 3.82, -3.9), Vector3.ZERO, stone_trim)
		_queue_masonry_box(Vector3(1.3, 0.65, 0.42), wp_c + Vector3(mx, 3.82, 3.9), Vector3.ZERO, stone_trim)
	for mz in [-2.6, 0.0, 2.6]:
		_queue_masonry_box(Vector3(0.42, 0.65, 1.3), wp_c + Vector3(-5.9, 3.82, mz), Vector3.ZERO, stone_trim)
	_add_static_box_col(_countryside_root, Vector3(12.2, 1.2, 0.45), wp_c + Vector3(0.0, 4.10, -4.0), Vector3.ZERO, "watchpost_rail", "NorthWatchpostRailN")
	_add_static_box_col(_countryside_root, Vector3(12.2, 1.2, 0.45), wp_c + Vector3(0.0, 4.10, 4.0), Vector3.ZERO, "watchpost_rail", "NorthWatchpostRailS")
	_add_static_box_col(_countryside_root, Vector3(0.45, 1.2, 8.2), wp_c + Vector3(-6.0, 4.10, 0.0), Vector3.ZERO, "watchpost_rail", "NorthWatchpostRailW")
	# Decorative tall corner lookout turret (NE corner, clear of summit deck & chest!)
	_instantiate_voxel_asset("corner_watchtower_vox", "NorthWatchpostTurret", wp_c + Vector3(-4.2, 3.50, -2.2), 0.0, _countryside_root, true, "box", 0.0, true, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	building_count += 1

	# Exact Modular Stair climbing East flank of North Watchpost (+8.00m -> +11.50m, 14 exact 0.25m steps!)
	_build_exact_modular_stair(Vector3(13.0, 8.00, -114.5), Vector3(6.0, 11.50, -114.5), 3.6, 0.25, "North_Watchpost_Summit_Stair", 8.00, true)

	# Northern Wilds Signpost Trigger Area (preserved for North Exit signpost prompt!)
	north_exit_area = Area3D.new()
	north_exit_area.name = "NorthExitTrigger"
	north_exit_area.position = Vector3(0.0, 1.35, -73.0)
	var ex_col := CollisionShape3D.new()
	var ex_box := BoxShape3D.new()
	ex_box.size = Vector3(10.0, 2.7, 2.8)
	ex_col.shape = ex_box
	north_exit_area.add_child(ex_col)
	_bounds_root.add_child(north_exit_area)


func _build_terrace_block_with_retaining_wall(tag: String, rect: Rect2, base_y: float, top_y: float, grass_col: Color, wall_col: Color) -> void:
	var cx := rect.position.x + rect.size.x * 0.5
	var cz := rect.position.y + rect.size.y * 0.5
	var w := rect.size.x
	var d := rect.size.y
	var h := top_y - base_y
	_queue_ground_box(Vector3(w, h - 0.16, d), Vector3(cx, base_y + (h - 0.16) * 0.5, cz), Vector3.ZERO, wall_col)
	_queue_ground_box(Vector3(w, 0.16, d), Vector3(cx, top_y - 0.08, cz), Vector3.ZERO, grass_col)
	_add_static_box_col(_countryside_root, Vector3(w, top_y, d), Vector3(cx, top_y * 0.5, cz), Vector3.ZERO, "outer_terrace", tag + "_FloorCol", true)


func _build_wooden_pier(center_pos: Vector3, width_m: float, length_m: float, yaw_deg: float, add_walk_col: bool, pier_name: String) -> void:
	var wood_dark := Color("#6D472B")
	var wood_plank := Color("#9E6D43")
	var wood_trim := Color("#B58253")
	var rot_r := deg_to_rad(yaw_deg)
	var deck_y := center_pos.y
	_queue_ground_box(Vector3(width_m, 0.16, length_m), Vector3(center_pos.x, deck_y - 0.08, center_pos.z), Vector3(0.0, yaw_deg, 0.0), wood_dark)
	var p_cnt := maxi(10, floori(length_m / 0.75))
	for pi in range(p_cnt):
		var lz := -length_m * 0.48 + (float(pi) + 0.5) / float(p_cnt) * (length_m * 0.96)
		var off := Vector3(0.0, 0.015, lz).rotated(Vector3.UP, rot_r)
		_queue_ground_box(Vector3(width_m - 0.22, 0.05, 0.58), center_pos + off, Vector3(0.0, yaw_deg, 0.0), wood_plank if (pi % 2 == 0) else wood_trim)
	var hw := width_m * 0.44
	var hl := length_m * 0.44
	var rows := maxi(3, floori(length_m / 4.2))
	for ri in range(rows + 1):
		var pz := -hl + float(ri) / float(rows) * (hl * 2.0)
		for sx in [-hw, hw]:
			var post_off := Vector3(sx, 0.0, pz).rotated(Vector3.UP, rot_r)
			_queue_masonry_box(Vector3(0.28, deck_y + 2.1, 0.28), Vector3(center_pos.x + post_off.x, (deck_y - 1.45) * 0.5 + 0.55, center_pos.z + post_off.z), Vector3(0.0, yaw_deg, 0.0), wood_dark)
	if add_walk_col:
		_add_static_box_col(_terrace_root, Vector3(width_m, 0.60, length_m), Vector3(center_pos.x, deck_y - 0.30, center_pos.z), Vector3(0.0, yaw_deg, 0.0), "wooden_pier", pier_name + "_WalkCol", true)
		for side_s in [-1.0, 1.0]:
			var r_off := Vector3(side_s * (width_m * 0.5 + 0.14), 0.70, 0.0).rotated(Vector3.UP, rot_r)
			_add_static_box_col(_bounds_root, Vector3(0.32, 1.8, length_m), center_pos + r_off, Vector3(0.0, yaw_deg, 0.0), "pier_guard", "%s_Rail_%s" % [pier_name, "L" if side_s < 0.0 else "R"])
		var tip_off := Vector3(0.0, 0.70, (length_m * 0.5 + 0.14)).rotated(Vector3.UP, rot_r)
		_add_static_box_col(_bounds_root, Vector3(width_m + 0.5, 1.8, 0.32), center_pos + tip_off, Vector3(0.0, yaw_deg, 0.0), "pier_guard", pier_name + "_TipRail")


# ---------------------------------------------------------------------------
# 8. Outer Horizon Terrain (±260m), Straight Southern Sea, Sailboats, Flora & Clouds
# ---------------------------------------------------------------------------
func get_terrain_height(x: float, z: float) -> float:
	return _get_terrain_height(x, z)


func _get_terrain_height(x: float, z: float) -> float:
	# Playable [-126, +126] square zones use deterministic terrace heights
	if absf(x) <= 55.0 and absf(z) <= 55.0:
		return 0.0
	if x > 54.0 and x <= 125.0 and absf(z) <= 54.0:
		if x >= 107.0:
			return 5.00
		if x >= 81.0:
			return 2.50
		return 0.0
	if x < -54.0 and x >= -125.0 and absf(z) <= 54.0:
		if x <= -108.0:
			return 6.00
		if x <= -82.0:
			return 3.00
		return 0.0
	if z < -54.0 and z >= -125.0 and absf(x) <= 54.0:
		if z <= -104.0:
			return 8.00
		if z <= -83.0:
			return 4.00
		return 0.0
	if z > 54.0 and z <= 100.0 and absf(x) <= 55.0:
		return 0.0
	if z > 100.0 and absf(x) <= 58.0:
		return -1.45 # Southern Ocean harbor basin
	# Distant outer backdrop mountains/sea outside playable [-126, +126]
	if z > 102.0:
		return -1.45
	var dx_out := maxf(0.0, absf(x) - 125.0)
	var dz_out := maxf(0.0, -z - 125.0)
	var d_out := maxf(dx_out, dz_out)
	if d_out <= 0.1:
		return 1.2
	return 2.5 + d_out * 0.24 + 5.5 * sin(x * 0.035) * cos(z * 0.035)


func _build_outer_terrain_and_southern_sea() -> void:
	# Ground backdrop slab covering [-260, +260] (with Southern Sea z > 100) + stepped distant alpine peaks + sailboats
	var ter_st := SurfaceTool.new()
	ter_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var col_meadow_e := Color("#88B44B").srgb_to_linear()
	var col_meadow_w := Color("#538438").srgb_to_linear()
	var col_meadow_n := Color("#6CA240").srgb_to_linear()
	var col_road := Color("#BDA37B").srgb_to_linear()
	var col_sand := Color("#DEC58D").srgb_to_linear()
	var col_cliff := Color("#7E776B").srgb_to_linear()
	var col_peak := Color("#7B989F").srgb_to_linear()
	var col_snow := Color("#DCE9EE").srgb_to_linear()

	# Base flat green terrain under E0/W0/N0 and corner buffers [-128, +128] x [-128, +100]
	_append_box_to_st(ter_st, Vector3(256.0, 0.40, 228.0), Vector3(0.0, -0.22, -14.0), 0.0, col_meadow_n)
	# E0 meadow apron & East road overlay
	_append_box_to_st(ter_st, Vector3(24.0, 0.04, 108.0), Vector3(66.0, -0.01, 0.0), 0.0, col_meadow_e)
	_append_box_to_st(ter_st, Vector3(22.0, 0.04, 4.0), Vector3(65.0, 0.015, 0.0), 0.0, col_road)
	_append_box_to_st(ter_st, Vector3(21.0, 0.04, 4.0), Vector3(91.5, 2.515, 0.0), 0.0, col_road)
	_append_box_to_st(ter_st, Vector3(14.0, 0.04, 4.0), Vector3(114.0, 5.015, 0.0), 0.0, col_road)
	# W0 forest floor & West trail overlay
	_append_box_to_st(ter_st, Vector3(24.0, 0.04, 108.0), Vector3(-66.0, -0.01, 0.0), 0.0, col_meadow_w)
	_append_box_to_st(ter_st, Vector3(22.0, 0.04, 3.6), Vector3(-65.0, 0.015, 0.0), 0.0, col_road)
	_append_box_to_st(ter_st, Vector3(20.0, 0.04, 3.6), Vector3(-92.0, 3.015, 2.8), -0.28, col_road)
	_append_box_to_st(ter_st, Vector3(12.0, 0.04, 3.6), Vector3(-113.0, 6.015, 6.0), 0.0, col_road)
	# N0 highland floor & North road overlay
	_append_box_to_st(ter_st, Vector3(4.2, 0.04, 22.0), Vector3(0.0, 0.015, -65.0), 0.0, col_road)
	_append_box_to_st(ter_st, Vector3(4.2, 0.04, 15.0), Vector3(0.0, 4.015, -90.0), 0.0, col_road)
	# South coast sandy shoulders flanking harbor (|x| > 54, z in [80, 102])
	_append_box_to_st(ter_st, Vector3(84.0, 0.30, 26.0), Vector3(-96.0, -0.10, 90.0), 0.0, col_sand)
	_append_box_to_st(ter_st, Vector3(84.0, 0.30, 26.0), Vector3(96.0, -0.10, 90.0), 0.0, col_sand)

	# Stylized Stepped Alpine Mountains framing North, West, and East horizon (±130m .. ±260m)
	for mi in range(36):
		var side := mi % 3 # 0: North, 1: West, 2: East
		var t := float(mi / 3) / 11.0
		var pos_v := lerpf(-230.0, 230.0, t)
		var mx := pos_v if side == 0 else (-165.0 - float((mi * 17) % 65) if side == 1 else 165.0 + float((mi * 17) % 65))
		var mz := (-165.0 - float((mi * 23) % 65)) if side == 0 else lerpf(-220.0, 90.0, t)
		var mh := 24.0 + float((mi * 13) % 28)
		var mw := 34.0 + float((mi * 7) % 18)
		_append_box_to_st(ter_st, Vector3(mw, mh * 0.55, mw), Vector3(mx, mh * 0.275 - 1.0, mz), float(mi) * 0.3, col_cliff)
		_append_box_to_st(ter_st, Vector3(mw * 0.68, mh * 0.45, mw * 0.68), Vector3(mx, mh * 0.72 - 1.0, mz), float(mi) * 0.3, col_peak)
		if mh >= 36.0:
			_append_box_to_st(ter_st, Vector3(mw * 0.40, mh * 0.22, mw * 0.40), Vector3(mx, mh * 0.98 - 1.0, mz), float(mi) * 0.3, col_snow)

	var ter_mi := MeshInstance3D.new()
	ter_mi.name = "OuterDistrictTerrain"
	ter_mi.mesh = ter_st.commit()
	ter_mi.material_override = _get_shared_procedural_vc_material()
	ter_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_countryside_root.add_child(ter_mi)

	# Southern Sea Water Mesh (z in [100.0, +260.0], x in [-260.0, +260.0], shallow turquoise near quay -> deep navy at z > 118)
	var sea_st := SurfaceTool.new()
	sea_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sea_shallow := Color("#4AB2AC").srgb_to_linear()
	sea_shallow.a = 0.80
	var sea_mid := Color("#2D8294").srgb_to_linear()
	sea_mid.a = 0.90
	var sea_deep := Color("#1C4E73").srgb_to_linear()
	sea_deep.a = 0.96
	var sea_strips := [[100.0, 118.0, sea_shallow, sea_mid], [118.0, 260.0, sea_mid, sea_deep]]
	for ss in sea_strips:
		var z_a := float(ss[0])
		var z_b := float(ss[1])
		var c_a: Color = ss[2] as Color
		var c_b: Color = ss[3] as Color
		sea_st.set_normal(Vector3.UP)
		sea_st.set_color(c_a); sea_st.add_vertex(Vector3(-260.0, SEA_WATER_Y, z_a))
		sea_st.set_color(c_a); sea_st.add_vertex(Vector3(260.0, SEA_WATER_Y, z_a))
		sea_st.set_color(c_b); sea_st.add_vertex(Vector3(260.0, SEA_WATER_Y, z_b))
		sea_st.set_color(c_a); sea_st.add_vertex(Vector3(-260.0, SEA_WATER_Y, z_a))
		sea_st.set_color(c_b); sea_st.add_vertex(Vector3(260.0, SEA_WATER_Y, z_b))
		sea_st.set_color(c_b); sea_st.add_vertex(Vector3(-260.0, SEA_WATER_Y, z_b))
	var sea_mi := MeshInstance3D.new()
	sea_mi.name = "SouthernHarborSeaWater"
	sea_mi.mesh = sea_st.commit()
	sea_mi.material_override = _get_shared_lake_water_material()
	sea_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_countryside_root.add_child(sea_mi)

	# Batched Countryside Flora, Trees, Fences, Moored Harbor Sailboats & Distant Horizon Clouds
	_build_outer_flora_sailboats_and_clouds()


func _build_outer_flora_sailboats_and_clouds() -> void:
	# Pine & Oak Trees in West Forest & North Highland (Shadow OFF, 280m batch)
	var pine_xforms: Array[Transform3D] = []
	var oak_xforms: Array[Transform3D] = []
	var west_trees := [
		[-60, -40, "oak"], [-70, -32, "pine"], [-62, -26, "pine"], [-72, 16, "oak"], [-62, 32, "pine"], [-70, 44, "oak"],
		[-86, -42, "pine"], [-96, -30, "oak"], [-88, -6, "pine"], [-94, 20, "oak"], [-86, 38, "pine"], [-98, 42, "pine"],
		[-112, -38, "oak"], [-120, -28, "pine"], [-112, -6, "pine"], [-116, 26, "oak"], [-120, 40, "pine"],
		# North Highland trees
		[-26, -64, "pine"], [26, -64, "pine"], [-38, -90, "oak"], [38, -90, "oak"],
		[-28, -114, "pine"], [28, -114, "pine"], [-42, -118, "pine"], [42, -118, "oak"],
		# East Windmill borders
		[70, -44, "oak"], [70, 44, "oak"], [98, -46, "pine"], [98, 46, "pine"],
	]
	for wt in west_trees:
		var tx := float(wt[0])
		var tz := float(wt[1])
		var ty := _get_terrain_height(tx, tz)
		var xf := Transform3D(Basis(Vector3.UP, fposmod(tx * 0.7 + tz * 0.3, TAU)), Vector3(tx, ty, tz))
		if str(wt[2]) == "oak":
			oak_xforms.append(xf)
		else:
			pine_xforms.append(xf)
	_build_chunked_multimesh_group(_countryside_root, "pine_tree_vox", pine_xforms, true, "cylinder", 0.36, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, 280.0)
	_build_chunked_multimesh_group(_countryside_root, "oak_tree_vox", oak_xforms, true, "cylinder", 0.44, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, 280.0)

	# Wooden Fences along East Farmland, South Merchant Road & North Pasture
	var fence_xforms: Array[Transform3D] = []
	for fz in [-46.0, -34.0, -22.0, -10.0, 10.0, 22.0, 34.0, 46.0]:
		fence_xforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(58.0, 0.0, fz)))
	for fz in [60.0, 64.0, 68.0, 72.0, 76.0, 80.0, 84.0]:
		fence_xforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(5.6, 0.0, fz)))
		if fz < 68.0 or fz > 80.0:
			fence_xforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-5.6, 0.0, fz)))
	for fx in [-38.0, -32.0, -26.0, -20.0, -14.0, 14.0, 20.0, 26.0, 32.0, 38.0]:
		fence_xforms.append(Transform3D(Basis.IDENTITY, Vector3(fx, 4.00, -84.0)))
	_build_chunked_multimesh_group(_countryside_root, "wood_fence_vox", fence_xforms, true, "box", 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, 280.0)

	# Single-Batch Procedural Wildflowers, Autumn Trees, Haystacks, Boulders & Moored Harbor Sailboats
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col_leaf := Color("#4B7330").srgb_to_linear()
	var col_rock := Color("#847E73").srgb_to_linear()
	var col_moss := Color("#5D7D38").srgb_to_linear()
	var col_hay := Color("#D6A744").srgb_to_linear()
	var col_hull := Color("#6D4427").srgb_to_linear()
	var col_deck := Color("#9A6A42").srgb_to_linear()
	var col_sail := Color("#E8E1D1").srgb_to_linear()
	var col_sail_trim := Color("#2B7D72").srgb_to_linear()
	var flower_cols := [
		Color("#E5B83B").srgb_to_linear(), Color("#EAE4D6").srgb_to_linear(),
		Color("#4E7CA6").srgb_to_linear(), Color("#916BC4").srgb_to_linear(),
	]
	var autumn_cols := [
		Color("#DE6A2A").srgb_to_linear(), Color("#EB9E34").srgb_to_linear(), Color("#F0C44C").srgb_to_linear(),
	]

	# Wildflower clusters across East, West, North, and South coastal grass
	for fi in range(480):
		var region := fi % 4
		var fx: float
		var fz: float
		var seed_a := float(fi) * 2.39996
		if region == 0: # West Forest
			fx = -60.0 - fposmod(float(fi) * 5.7, 58.0)
			fz = sin(seed_a * 1.4) * 44.0
			if absf(fz) < 9.0 or absf(fz + 16.0) < 4.5 or (fx < -111.0 and absf(fz - 6.0) < 8.0):
				continue
		elif region == 1: # East Meadow borders
			fx = 60.0 + fposmod(float(fi) * 6.3, 60.0)
			fz = cos(seed_a * 1.3) * 44.0
			if absf(fz) < 7.0:
				continue
		elif region == 2: # North Highland Pasture (keep clear of road, watchpost plateau & NE stairs)
			fx = sin(seed_a * 1.6) * 44.0
			fz = -58.0 - fposmod(float(fi) * 4.3, 62.0)
			if absf(fx) < 9.5 or (absf(fx) < 18.0 and fz < -102.0):
				continue
		else: # South road flanks
			fx = (10.0 + fposmod(float(fi) * 3.9, 22.0)) * (1.0 if fi % 2 == 0 else -1.0)
			fz = 58.0 + fposmod(float(fi) * 3.1, 28.0)
			if absf(fx + 21.0) < 8.0 and absf(fz - 74.0) < 8.0:
				continue
		var fy := _get_terrain_height(fx, fz)
		var fcol := flower_cols[fi % flower_cols.size()] as Color
		_append_box_to_st(st, Vector3(0.48, 0.10, 0.44), Vector3(fx, fy + 0.05, fz), seed_a, col_leaf)
		_append_box_to_st(st, Vector3(0.18, 0.24, 0.18), Vector3(fx - 0.1, fy + 0.17, fz), seed_a, fcol)
		_append_box_to_st(st, Vector3(0.18, 0.26, 0.18), Vector3(fx + 0.1, fy + 0.19, fz + 0.08), seed_a, fcol)
		flora_cluster_count += 1

	# West Forest Autumn Maple Trees & Mossy Boulders
	for ai in range(14):
		var ax := -64.0 - float((ai * 19) % 52)
		var az := -40.0 + float((ai * 27) % 80)
		if absf(az) < 10.0 or absf(az + 16.0) < 5.0 or absf(az - 6.0) < 7.5:
			continue
		var ay := _get_terrain_height(ax, az)
		var ccol := autumn_cols[ai % autumn_cols.size()] as Color
		_append_box_to_st(st, Vector3(0.44, 2.2, 0.44), Vector3(ax, ay + 1.1, az), float(ai), Color("#6B4529").srgb_to_linear())
		_append_box_to_st(st, Vector3(2.2, 1.4, 2.2), Vector3(ax, ay + 2.7, az), float(ai), ccol)
		_append_box_to_st(st, Vector3(1.4, 1.0, 1.4), Vector3(ax + 0.1, ay + 3.6, az), float(ai), ccol)
		_add_static_cyl_col(_countryside_root, 0.42, 2.5, Vector3(ax, ay + 1.25, az), "autumn_tree", "WestAutumnTree_%d" % ai)

	for bi in range(16):
		var bx := -60.0 - float((bi * 23) % 58)
		var bz := -44.0 + float((bi * 31) % 88)
		if absf(bz) < 7.0 or absf(bz + 16.0) < 4.0:
			continue
		var by := _get_terrain_height(bx, bz)
		_append_box_to_st(st, Vector3(1.3, 0.72, 1.1), Vector3(bx, by + 0.36, bz), float(bi), col_rock)
		_append_box_to_st(st, Vector3(0.9, 0.16, 0.8), Vector3(bx, by + 0.78, bz), float(bi), col_moss)

	# East Farmland Golden Haystacks
	for hp: Vector2 in [Vector2(62.0, -24.0), Vector2(70.0, 26.0), Vector2(88.0, -28.0), Vector2(88.0, 28.0), Vector2(114.0, -32.0)]:
		var hy := _get_terrain_height(hp.x, hp.y)
		_append_box_to_st(st, Vector3(1.5, 0.9, 1.4), Vector3(hp.x, hy + 0.45, hp.y), 0.2, col_hay)
		_append_box_to_st(st, Vector3(1.0, 0.55, 1.0), Vector3(hp.x, hy + 1.05, hp.y), 0.5, col_hay)

	# 4 Moored Harbor Sailing Ships along the 3 South Piers (z = 104..120)
	var ship_specs := [
		{"pos": Vector3(-28.0, SEA_WATER_Y, 112.0), "yaw": 4.0},
		{"pos": Vector3(-7.0, SEA_WATER_Y, 114.0),  "yaw": -3.0},
		{"pos": Vector3(8.5, SEA_WATER_Y, 110.0),   "yaw": 6.0},
		{"pos": Vector3(28.5, SEA_WATER_Y, 115.0),  "yaw": -4.0},
	]
	for sp in ship_specs:
		var p: Vector3 = sp["pos"] as Vector3
		var yr := deg_to_rad(float(sp["yaw"]))
		_append_box_to_st(st, Vector3(2.8, 0.95, 7.6), p + Vector3(0.0, 0.42, 0.0), yr, col_hull)
		_append_box_to_st(st, Vector3(2.3, 0.25, 6.8), p + Vector3(0.0, 0.95, 0.0), yr, col_deck)
		_append_box_to_st(st, Vector3(2.1, 0.85, 2.0), p + Vector3(0.0, 1.40, -2.0).rotated(Vector3.UP, yr), yr, col_hull)
		# Tall mast + Windbell Teal-Trimmed Mainsail
		_append_box_to_st(st, Vector3(0.24, 6.2, 0.24), p + Vector3(0.0, 4.0, 0.4), yr, col_hull)
		_append_box_to_st(st, Vector3(3.4, 3.2, 0.18), p + Vector3(0.0, 4.4, 0.55), yr, col_sail)
		_append_box_to_st(st, Vector3(3.4, 0.45, 0.20), p + Vector3(0.0, 2.95, 0.55), yr, col_sail_trim)

	var flora_mi := MeshInstance3D.new()
	flora_mi.name = "OuterFloraAndSailboatsBatch"
	flora_mi.mesh = st.commit()
	flora_mi.material_override = _get_shared_procedural_vc_material()
	flora_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_countryside_root.add_child(flora_mi)

	# Distant Northern Sky Clouds
	var cld_white := Color("#FFFFFF")
	var cld_cream := Color("#F2F7FC")
	for ci in range(14):
		var ang := lerpf(-PI * 0.88, -PI * 0.12, float(ci) / 13.0)
		var rad := 215.0 + float((ci * 29) % 45)
		var cx := cos(ang) * rad
		var cz := sin(ang) * rad
		var cy := 78.0 + float((ci * 7) % 16)
		_queue_cloud_box(Vector3(20.0, 2.8, 11.0), Vector3(cx, cy, cz), Vector3(0.0, rad_to_deg(-ang), 0.0), cld_cream)
		_queue_cloud_box(Vector3(12.0, 2.4, 7.0), Vector3(cx, cy + 2.2, cz), Vector3(0.0, rad_to_deg(-ang), 0.0), cld_white)


# ---------------------------------------------------------------------------
# 9. Props, 6 Interactive Rest Benches, Street Lamps & 8 Openable Chests
# ---------------------------------------------------------------------------
func _build_batched_props_seats_and_lamps() -> void:
	# Banner arches along South & North ground avenues
	var arch_xforms: Array[Transform3D] = [
		Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 38.0)),
		Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -40.0)),
		Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 66.0)),
	]
	_build_chunked_multimesh_group(_props_root, "banner_arch_vox", arch_xforms, true, "box", 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, CHUNK_SIZE_M)

	# Merchant Wagons (South Caravan Camp + Market Avenues)
	var wagon_xforms: Array[Transform3D] = [
		Transform3D(Basis(Vector3.UP, deg_to_rad(72.0)), Vector3(-7.2, 0.0, 44.5)),
		Transform3D(Basis(Vector3.UP, deg_to_rad(-78.0)), Vector3(8.5, 0.0, 44.5)),
		Transform3D(Basis(Vector3.UP, deg_to_rad(24.0)), Vector3(-16.0, 0.0, 74.0)),
		Transform3D(Basis(Vector3.UP, deg_to_rad(-18.0)), Vector3(-24.5, 0.0, 68.5)),
		Transform3D(Basis(Vector3.UP, deg_to_rad(14.0)), Vector3(64.0, 0.0, 8.0)),
	]
	_build_chunked_multimesh_group(_props_root, "merchant_wagon_vox", wagon_xforms, true, "box", 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, CHUNK_SIZE_M)

	# Market Stalls (T0 avenues & T1 commercial wings)
	var blue_stalls: Array[Transform3D] = [
		Transform3D(Basis(Vector3.UP, deg_to_rad(90.0)), Vector3(-9.5, 0.0, 32.0)),
		Transform3D(Basis(Vector3.UP, deg_to_rad(-90.0)), Vector3(9.5, 0.0, 32.0)),
		Transform3D(Basis(Vector3.UP, deg_to_rad(15.0)), Vector3(-18.5, TIER1_HEIGHT_M, -10.5)),
		Transform3D(Basis(Vector3.UP, deg_to_rad(-15.0)), Vector3(18.5, TIER1_HEIGHT_M, -10.5)),
	]
	_build_chunked_multimesh_group(_props_root, "market_stall_blue_vox", blue_stalls, true, "box", 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, CHUNK_SIZE_M)

	var amber_stalls: Array[Transform3D] = [
		Transform3D(Basis(Vector3.UP, deg_to_rad(90.0)), Vector3(-9.5, 0.0, 38.0)),
		Transform3D(Basis(Vector3.UP, deg_to_rad(-90.0)), Vector3(9.5, 0.0, 38.0)),
		Transform3D(Basis(Vector3.UP, deg_to_rad(0.0)), Vector3(0.0, TIER1_HEIGHT_M, 9.5)),
		Transform3D(Basis(Vector3.UP, deg_to_rad(180.0)), Vector3(18.0, 0.0, 21.0)),
	]
	_build_chunked_multimesh_group(_props_root, "market_stall_amber_vox", amber_stalls, true, "box", 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, CHUNK_SIZE_M)

	# Tavern outdoor patio tables on T1 West Wing
	var table_xforms: Array[Transform3D] = [
		Transform3D(Basis(Vector3.UP, deg_to_rad(22.0)), Vector3(-20.5, TIER1_HEIGHT_M, 2.5)),
		Transform3D(Basis(Vector3.UP, deg_to_rad(-18.0)), Vector3(-27.5, TIER1_HEIGHT_M, 5.5)),
	]
	_build_chunked_multimesh_group(_props_root, "tavern_table_set_vox", table_xforms, true, "box", 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, CHUNK_SIZE_M)

	# Signposts (North Wilds Signpost at (3.8, 0, -73.0), South Harbor Signpost)
	var sign_xforms: Array[Transform3D] = [
		Transform3D(Basis(Vector3.UP, deg_to_rad(-18.0)), Vector3(23.5, 0.0, 22.0)),
		Transform3D(Basis(Vector3.UP, deg_to_rad(0.0)), Vector3(3.8, 0.0, -73.0)),
		Transform3D(Basis(Vector3.UP, deg_to_rad(180.0)), Vector3(-5.0, 0.0, 88.0)),
	]
	_build_chunked_multimesh_group(_props_root, "bakery_sign_vox", sign_xforms, true, "box", 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, CHUNK_SIZE_M)

	# City Oak Trees across T0, T2, T3 (clear of walkways/stairs/glide path)
	var city_oaks: Array[Transform3D] = [
		Transform3D(Basis(Vector3.UP, 0.4), Vector3(-11.0, 0.0, 47.0)),
		Transform3D(Basis(Vector3.UP, 1.2), Vector3(11.0, 0.0, 47.0)),
		Transform3D(Basis(Vector3.UP, 2.1), Vector3(-26.0, 0.0, -34.0)),
		Transform3D(Basis(Vector3.UP, 0.8), Vector3(26.0, 0.0, -40.0)),
		Transform3D(Basis(Vector3.UP, 1.9), Vector3(-7.5, TIER2_HEIGHT_M, -8.0)),
		Transform3D(Basis(Vector3.UP, 2.7), Vector3(7.5, TIER2_HEIGHT_M, -8.0)),
		Transform3D(Basis(Vector3.UP, 0.5), Vector3(17.5, TIER3_HEIGHT_M, -26.0)),
		Transform3D(Basis(Vector3.UP, 1.4), Vector3(-16.5, TIER3_HEIGHT_M, -26.0)),
	]
	_build_chunked_multimesh_group(_props_root, "oak_tree_vox", city_oaks, true, "cylinder", 0.44, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, CHUNK_SIZE_M)

	# 6 Interactive Rest Benches (interactive_seats) + Extra Scenic Benches
	var seat_defs := [
		{"id": "seat_t0_south_avenue",   "label": "南门林荫休息长椅",   "pos": Vector3(-6.8, 0.0, 38.0),             "facing_yaw_deg": 90.0},
		{"id": "seat_t1_tavern_terrace", "label": "酒馆商业露台长椅",   "pos": Vector3(-29.2, TIER1_HEIGHT_M, 11.0), "facing_yaw_deg": 45.0},
		{"id": "seat_t2_fountain_plaza", "label": "风铃喷泉观景长椅",   "pos": Vector3(-5.8, TIER2_HEIGHT_M, -2.0), "facing_yaw_deg": 90.0},
		{"id": "seat_t4_sky_lookout",    "label": "皇冠风车天空观景座", "pos": Vector3(-39.0, TIER4_HEIGHT_M, -25.0),"facing_yaw_deg": 25.0},
		{"id": "seat_south_harbor_quay", "label": "南港湾海景长椅",     "pos": Vector3(-11.0, 0.0, 97.5),            "facing_yaw_deg": 0.0},
		{"id": "seat_north_watchpost",   "label": "北境哨所瞭望长椅",   "pos": Vector3(-5.0, 8.0, -106.5),           "facing_yaw_deg": 0.0},
	]
	var bench_xforms: Array[Transform3D] = []
	for sd in seat_defs:
		var bp: Vector3 = sd["pos"] as Vector3
		var byaw := float(sd["facing_yaw_deg"])
		bench_xforms.append(Transform3D(Basis(Vector3.UP, deg_to_rad(byaw)), bp))
		var sit_off := Vector3(0.0, 0.0, 0.14).rotated(Vector3.UP, deg_to_rad(byaw))
		interactive_seats.append({
			"id": str(sd["id"]),
			"label": str(sd["label"]),
			"pos": bp,
			"sit_pos": bp + sit_off,
			"facing_yaw_deg": byaw,
		})
	_build_chunked_multimesh_group(_props_root, "bench_vox", bench_xforms, true, "box", 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, CHUNK_SIZE_M)

	# Barrel Flowers (+ Harbor Quay & Cathedral edge accents)
	var flower_xforms: Array[Transform3D] = [
		Transform3D(Basis(Vector3.UP, 0.3), Vector3(-5.2, 0.0, 48.0)),
		Transform3D(Basis(Vector3.UP, -0.3), Vector3(5.2, 0.0, 48.0)),
		Transform3D(Basis(Vector3.UP, 0.5), Vector3(-14.6, TIER1_HEIGHT_M, -7.5)),
		Transform3D(Basis(Vector3.UP, -0.4), Vector3(14.6, TIER1_HEIGHT_M, -7.5)),
		Transform3D(Basis(Vector3.UP, 0.8), Vector3(-6.2, TIER2_HEIGHT_M, 3.2)),
		Transform3D(Basis(Vector3.UP, -0.8), Vector3(6.2, TIER2_HEIGHT_M, -5.2)),
		Transform3D(Basis(Vector3.UP, 0.2), Vector3(5.0, TIER3_HEIGHT_M, -26.0)),
		Transform3D(Basis(Vector3.UP, -0.2), Vector3(-30.5, TIER4_HEIGHT_M, -38.5)),
		Transform3D(Basis(Vector3.UP, 0.6), Vector3(-13.5, 0.0, 98.2)),
		Transform3D(Basis(Vector3.UP, -0.6), Vector3(13.5, 0.0, 98.2)),
		Transform3D(Basis(Vector3.UP, 1.1), Vector3(-13.5, TIER3_HEIGHT_M, -27.5)),
		Transform3D(Basis(Vector3.UP, -1.1), Vector3(14.8, TIER3_HEIGHT_M, -27.5)),
	]
	_build_chunked_multimesh_group(_props_root, "barrel_flowers_vox", flower_xforms, true, "box", 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, 999.0)

	# Batched Cargo Crates & Sacks on Harbor Quay corners & Arcade recesses (clear of paths)
	var cargo_xforms: Array[Transform3D] = [
		Transform3D(Basis(Vector3.UP, deg_to_rad(14.0)), Vector3(-16.0, 0.0, 96.5)),
		Transform3D(Basis(Vector3.UP, deg_to_rad(-22.0)), Vector3(16.0, 0.0, 96.5)),
		Transform3D(Basis(Vector3.UP, deg_to_rad(35.0)), Vector3(-19.5, 0.0, 108.5)),
		Transform3D(Basis(Vector3.UP, deg_to_rad(-18.0)), Vector3(19.5, 0.0, 108.5)),
		Transform3D(Basis(Vector3.UP, deg_to_rad(90.0)), Vector3(-7.8, 0.0, 13.8)),
		Transform3D(Basis(Vector3.UP, deg_to_rad(-90.0)), Vector3(7.8, 0.0, 13.8)),
	]
	_build_chunked_multimesh_group(_props_root, "int_grain_sacks_crates_vox", cargo_xforms, true, "box", 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, 999.0)

	# Street Lamps across T0..T4 & South Harbor Piers (non-shadowing GrimKill warm pools, <= 24 total)
	var lamp_positions: Array[Vector3] = [
		Vector3(-5.0, 0.0, 46.0), Vector3(5.0, 0.0, 46.0),
		Vector3(-5.2, 0.0, 6.0),  Vector3(5.2, 0.0, -6.0), # Inside Vaulted Arcade Underpass!
		Vector3(-5.0, 0.0, -45.0), Vector3(5.0, 0.0, -45.0),
		Vector3(-19.5, TIER1_HEIGHT_M, 0.0), Vector3(19.5, TIER1_HEIGHT_M, 0.0),
		Vector3(-5.2, TIER2_HEIGHT_M, 3.5), Vector3(5.2, TIER2_HEIGHT_M, -5.5),
		Vector3(-25.0, TIER2_HEIGHT_M, -1.8), Vector3(25.0, TIER2_HEIGHT_M, 1.8),
		Vector3(-4.5, TIER3_HEIGHT_M, -24.5), Vector3(4.5, TIER3_HEIGHT_M, -24.5),
		Vector3(-28.0, TIER4_HEIGHT_M, -20.5),
		Vector3(-2.4, 0.04, 108.0), Vector3(2.4, 0.04, 118.0),
		Vector3(60.0, 0.0, 3.0), Vector3(-60.0, 0.0, 3.0),
	]
	var lamp_xforms: Array[Transform3D] = []
	for i in range(lamp_positions.size()):
		var lp := lamp_positions[i]
		lamp_xforms.append(Transform3D(Basis.IDENTITY, lp))
		if lamp_light_count < 26:
			var is_arcade := (i == 2 or i == 3)
			var is_harbor_or_road := (i >= 15)
			var day_e := 2.75 if is_arcade else (1.45 if is_harbor_or_road else 1.75)
			var dusk_e := 3.6 if is_arcade else (2.35 if is_harbor_or_road else 2.65)
			var night_e := 4.8 if is_arcade else (3.35 if is_harbor_or_road else 3.85)
			var bulb := OmniLight3D.new()
			bulb.name = "WarmLanternLight_%d" % i
			bulb.position = lp + Vector3(0.0, 2.35, 0.0)
			bulb.light_color = Color("#FFBF6E") if is_arcade else Color("#FFC67A")
			bulb.light_energy = day_e
			bulb.omni_range = 9.0 if is_arcade else 8.2
			bulb.omni_attenuation = 1.65
			bulb.shadow_enabled = false
			_props_root.add_child(bulb)
			outdoor_mood_lights.append({"light": bulb, "day_e": day_e, "dusk_e": dusk_e, "night_e": night_e})
			lamp_light_count += 1
	var lamp_mmis := _build_chunked_multimesh_group(_props_root, "street_lamp_vox", lamp_xforms, true, "cylinder", 0.22, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, CHUNK_SIZE_M)
	var lantern_mat := _get_shared_lantern_glow_material()
	if lantern_mat != null:
		for l_mmi in lamp_mmis:
			if l_mmi != null:
				l_mmi.material_override = lantern_mat


func _build_outdoor_chests() -> void:
	# Exactly 8 openable outdoor treasure chests (4 outer districts + 4 city levels +5/+10/+16/+22m)
	var chest_defs := [
		{"id": "chest_east_wheat",      "title": "东区麦田风车坡宝箱",   "district": "east",  "pos": Vector3(117.5, 5.00, 2.0),           "yaw": -90.0, "gold": 120, "item_id": "hi_potion",   "item_name": "高级回春药", "item_count": 2},
		{"id": "chest_west_ruins",      "title": "西区古林遗迹神龛宝箱", "district": "west",  "pos": Vector3(-118.5, 6.00, 6.0),          "yaw": 90.0,  "gold": 150, "item_id": "wind_elixir", "item_name": "晨风圣露",   "item_count": 1},
		{"id": "chest_south_pier",      "title": "南区东栈桥尽头宝箱",   "district": "south", "pos": Vector3(22.0, 0.04, 119.5),          "yaw": 180.0, "gold": 140, "item_id": "ether",       "item_name": "魔力以太",   "item_count": 2},
		{"id": "chest_north_watchpost", "title": "北区北境哨所顶层宝箱", "district": "north", "pos": Vector3(0.0, 11.50, -113.5),         "yaw": 0.0,   "gold": 180, "item_id": "wind_elixir", "item_name": "晨风圣露",   "item_count": 2},
		{"id": "chest_city_t1_alcove",  "title": "商业环台隐秘角落宝箱", "district": "city",  "pos": Vector3(31.5, TIER1_HEIGHT_M, -11.5),"yaw": -45.0, "gold": 100, "item_id": "honey_bread", "item_name": "蜂蜜烤面包", "item_count": 2},
		{"id": "chest_city_t2_plaza",   "title": "钟楼后庭天桥宝箱",     "district": "city",  "pos": Vector3(-46.0, TIER2_HEIGHT_M, 7.8), "yaw": 45.0,  "gold": 110, "item_id": "herb",        "item_name": "治疗草药",   "item_count": 3},
		{"id": "chest_city_t3_cathedral","title": "圣堂侧庭密藏宝箱",    "district": "city",  "pos": Vector3(19.0, TIER3_HEIGHT_M, -35.5),"yaw": -135.0,"gold": 160, "item_id": "hi_potion",   "item_name": "高级回春药", "item_count": 2},
		{"id": "chest_city_t4_crown",   "title": "皇冠天空风车宝箱",     "district": "city",  "pos": Vector3(-39.5, TIER4_HEIGHT_M,-39.5),"yaw": 135.0, "gold": 220, "item_id": "wind_elixir", "item_name": "晨风圣露",   "item_count": 2},
	]

	var col_wood := Color("#7A4A28").srgb_to_linear()
	var col_wood_dark := Color("#543118").srgb_to_linear()
	var col_brass := Color("#E2B14C").srgb_to_linear()

	for cd in chest_defs:
		var cid := str(cd["id"])
		var cpos: Vector3 = cd["pos"] as Vector3
		var cyaw := float(cd["yaw"])

		var chest_root := Node3D.new()
		chest_root.name = "Chest_" + cid
		chest_root.position = cpos
		chest_root.rotation_degrees.y = cyaw
		_chests_root.add_child(chest_root)

		# Chest Body Mesh
		var body_st := SurfaceTool.new()
		body_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_append_box_to_st(body_st, Vector3(0.92, 0.44, 0.58), Vector3(0.0, 0.22, 0.0), 0.0, col_wood)
		_append_box_to_st(body_st, Vector3(0.96, 0.08, 0.62), Vector3(0.0, 0.04, 0.0), 0.0, col_wood_dark)
		_append_box_to_st(body_st, Vector3(0.10, 0.44, 0.62), Vector3(-0.36, 0.22, 0.0), 0.0, col_brass)
		_append_box_to_st(body_st, Vector3(0.10, 0.44, 0.62), Vector3(0.36, 0.22, 0.0), 0.0, col_brass)
		_append_box_to_st(body_st, Vector3(0.16, 0.14, 0.06), Vector3(0.0, 0.34, 0.31), 0.0, col_brass)
		var body_mi := MeshInstance3D.new()
		body_mi.name = "ChestBodyMesh"
		body_mi.mesh = body_st.commit()
		body_mi.material_override = _get_shared_procedural_vc_material()
		body_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chest_root.add_child(body_mi)

		# Separate Hinged Lid Node (pivoted cleanly at back top hinge (0, 0.44, -0.29))
		var lid_node := Node3D.new()
		lid_node.name = "ChestLidPivot"
		lid_node.position = Vector3(0.0, 0.44, -0.29)
		chest_root.add_child(lid_node)

		var lid_st := SurfaceTool.new()
		lid_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_append_box_to_st(lid_st, Vector3(0.96, 0.18, 0.62), Vector3(0.0, 0.09, 0.29), 0.0, col_wood_dark)
		_append_box_to_st(lid_st, Vector3(0.84, 0.08, 0.50), Vector3(0.0, 0.20, 0.29), 0.0, col_wood)
		_append_box_to_st(lid_st, Vector3(0.11, 0.22, 0.64), Vector3(-0.36, 0.10, 0.29), 0.0, col_brass)
		_append_box_to_st(lid_st, Vector3(0.11, 0.22, 0.64), Vector3(0.36, 0.10, 0.29), 0.0, col_brass)
		var lid_mi := MeshInstance3D.new()
		lid_mi.name = "ChestLidMesh"
		lid_mi.mesh = lid_st.commit()
		lid_mi.material_override = _get_shared_procedural_vc_material()
		lid_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lid_node.add_child(lid_mi)

		_add_static_box_col(chest_root, Vector3(1.0, 0.72, 0.68), Vector3(0.0, 0.36, 0.0), Vector3.ZERO, "treasure_chest", "ChestCol_" + cid)

		outdoor_chests.append({
			"id": cid,
			"title": str(cd["title"]),
			"district": str(cd["district"]),
			"pos": cpos,
			"yaw_deg": cyaw,
			"chest_node": chest_root,
			"lid_node": lid_node,
			"opened": false,
			"reward_gold": int(cd["gold"]),
			"reward_item_id": str(cd["item_id"]),
			"reward_item_name": str(cd["item_name"]),
			"reward_item_count": int(cd["item_count"]),
		})
		_chest_minimap_pts.append({"id": cid, "pos": cpos, "opened": false})


# ---------------------------------------------------------------------------
# 10. Outer District Perimeter Walls & Waterfront Anti-Fall Air Guards
# ---------------------------------------------------------------------------
func _build_perimeter_wall_chain(pts: Array[Vector2], prefix: String, height_m: float = 3.2) -> void:
	for i in range(pts.size() - 1):
		var a := pts[i]
		var b := pts[i + 1]
		var seg := b - a
		var slen := seg.length()
		if slen < 0.3:
			continue
		var mid := (a + b) * 0.5
		var yaw_d := rad_to_deg(atan2(-seg.y, seg.x))
		var ym := _get_terrain_height(mid.x, mid.y)
		_add_static_box_col(_bounds_root, Vector3(slen + 0.6, height_m, 0.85), Vector3(mid.x, ym + height_m * 0.45, mid.y), Vector3(0.0, yaw_d, 0.0), "perimeter_guard", "%s_%d" % [prefix, i])


func _build_perimeter_bounds() -> void:
	# East District bounds (X in [54, 125], Z in [-54, +54])
	_build_perimeter_wall_chain([
		Vector2(54.0, -54.0), Vector2(125.0, -54.0), Vector2(125.0, 54.0), Vector2(54.0, 54.0),
	], "EastDistrictGuard")
	# West District bounds (X in [-125, -54], Z in [-54, +54])
	_build_perimeter_wall_chain([
		Vector2(-54.0, -54.0), Vector2(-125.0, -54.0), Vector2(-125.0, 54.0), Vector2(-54.0, 54.0),
	], "WestDistrictGuard")
	# North District bounds (Z in [-125, -54], X in [-54, +54])
	_build_perimeter_wall_chain([
		Vector2(-54.0, -54.0), Vector2(-54.0, -125.0), Vector2(54.0, -125.0), Vector2(54.0, -54.0),
	], "NorthDistrictGuard")
	# South District bounds + Seawall air barriers between the 3 piers (z = 100.0!)
	_build_perimeter_wall_chain([
		Vector2(-54.0, 54.0), Vector2(-54.0, 100.0), Vector2(-24.2, 100.0),
	], "SouthWestQuayGuard")
	_build_perimeter_wall_chain([Vector2(-19.8, 100.0), Vector2(-2.6, 100.0)], "SouthCenterLeftQuayGuard")
	_build_perimeter_wall_chain([Vector2(2.6, 100.0), Vector2(19.8, 100.0)], "SouthCenterRightQuayGuard")
	_build_perimeter_wall_chain([Vector2(24.2, 100.0), Vector2(54.0, 100.0), Vector2(54.0, 54.0)], "SouthEastQuayGuard")


# ---------------------------------------------------------------------------
# 11. Exactly 6 Functional Interior Doors & Warm-Gold Doormats
# ---------------------------------------------------------------------------
func _build_interior_doors_and_mats() -> void:
	var specs := [
		{
			"interior_id": "weapon_smith_shop", "door_uid": "weapon_smith_shop", "display_name": "武器锻造铺",
			"bldg_pos": Vector3(-20.0, 0.0, 26.0), "yaw_deg": 28.0,
			"door_local": Vector3(-1.36, 0.0, 1.35), "return_local": Vector3(-1.36, 0.0, 1.75),
		},
		{
			"interior_id": "item_alchemy_shop", "door_uid": "item_alchemy_shop", "display_name": "道具炼金坊",
			"bldg_pos": Vector3(28.0, TIER1_HEIGHT_M, -4.0), "yaw_deg": -72.0,
			"door_local": Vector3(0.50, 0.0, 2.45), "return_local": Vector3(0.50, 0.0, 2.85),
		},
		{
			"interior_id": "tavern_inn", "door_uid": "tavern_inn", "display_name": "晨风酒馆与旅馆",
			"bldg_pos": Vector3(-26.5, TIER1_HEIGHT_M, -3.0), "yaw_deg": 68.0,
			"door_local": Vector3(-1.32, 0.0, 2.97), "return_local": Vector3(-1.32, 0.0, 3.28),
		},
		{
			"interior_id": "adventurer_guild_hq", "door_uid": "adventurer_guild_hq", "display_name": "冒险者公会总部",
			"bldg_pos": Vector3(43.0, TIER2_HEIGHT_M, -0.5), "yaw_deg": -90.0,
			"door_local": Vector3(-0.60, 0.0, 2.75), "return_local": Vector3(-0.60, 0.0, 3.15),
		},
		{
			"interior_id": "manor_clocktower", "door_uid": "manor_clocktower", "display_name": "城主官邸与钟楼机芯塔",
			"bldg_pos": Vector3(-43.0, TIER2_HEIGHT_M, -2.5), "yaw_deg": 90.0,
			"door_local": Vector3(0.0, 0.0, 2.84), "return_local": Vector3(0.0, 0.0, 3.16),
		},
		{
			"interior_id": "grand_cathedral", "door_uid": "grand_cathedral", "display_name": "晨风大圣堂",
			"bldg_pos": Vector3(9.5, TIER3_HEIGHT_M, -32.5), "yaw_deg": -14.0,
			"door_local": Vector3(0.0, 0.0, 4.88), "return_local": Vector3(0.0, 0.0, 5.20),
		},
	]

	var rim_col := Color("#643F27")
	var brass_col := Color("#D7A94A")
	var mat_gold_col := Color("#E6BD5A")
	var mat_glow_col := Color("#F8DFC9")

	for sp in specs:
		var bpos: Vector3 = sp["bldg_pos"] as Vector3
		var yaw_d := float(sp["yaw_deg"])
		var yaw_r := deg_to_rad(yaw_d)
		var door_world := bpos + (sp["door_local"] as Vector3).rotated(Vector3.UP, yaw_r)
		var ret_world := bpos + (sp["return_local"] as Vector3).rotated(Vector3.UP, yaw_r)
		var rot_v := Vector3(0.0, yaw_d, 0.0)

		_queue_ground_box(Vector3(1.06, 0.022, 0.62), door_world + Vector3(0.0, 0.013, 0.0), rot_v, rim_col)
		_queue_ground_box(Vector3(0.94, 0.014, 0.50), door_world + Vector3(0.0, 0.031, 0.0), rot_v, brass_col)
		_queue_ground_box(Vector3(0.78, 0.010, 0.36), door_world + Vector3(0.0, 0.043, 0.0), rot_v, mat_gold_col)
		_queue_ground_box(Vector3(0.46, 0.008, 0.16), door_world + Vector3(0.0, 0.052, 0.0), rot_v, mat_glow_col)

		interior_doors.append({
			"interior_id": str(sp["interior_id"]),
			"door_uid": str(sp["door_uid"]),
			"display_name": str(sp["display_name"]),
			"door_pos": door_world,
			"return_pos": ret_world,
			"return_yaw_rad": yaw_r,
			"facing_deg": yaw_d,
			"building_yaw_deg": yaw_d,
		})


# ---------------------------------------------------------------------------
# 12. Glide Launch Pier (+22m -> +5m, >= 42m), Stair Routes, District Routes & 30 NPCs
# ---------------------------------------------------------------------------
func _register_glide_pad() -> void:
	glide_launch_pos = Vector3(-26.2, TIER4_HEIGHT_M, -18.0)
	glide_target_pos = Vector3(21.0, TIER1_HEIGHT_M, 11.5)
	var g_dir := Vector2(glide_target_pos.x - glide_launch_pos.x, glide_target_pos.z - glide_launch_pos.z)
	var g_horiz_dist := g_dir.length()
	var g_yaw_deg := rad_to_deg(atan2(g_dir.x, g_dir.y))

	_queue_ground_box(Vector3(3.2, 0.04, 3.2), glide_launch_pos + Vector3(0.0, 0.02, 0.0), Vector3(0.0, g_yaw_deg, 0.0), Color("#D7A94A"))
	_queue_ground_box(Vector3(2.4, 0.03, 2.4), glide_launch_pos + Vector3(0.0, 0.04, 0.0), Vector3(0.0, g_yaw_deg, 0.0), Color("#3EB6AC"))
	_queue_ground_box(Vector3(3.0, 0.02, 3.0), glide_target_pos + Vector3(0.0, 0.015, 0.0), Vector3(0.0, g_yaw_deg, 0.0), Color("#E6BD5A"))

	glide_route = {
		"launch_pos": glide_launch_pos,
		"target_pos": glide_target_pos,
		"horizontal_dist_m": snappedf(g_horiz_dist, 0.01),
		"drop_m": TIER4_HEIGHT_M - TIER1_HEIGHT_M,
		"facing_yaw_deg": snappedf(g_yaw_deg, 0.1),
	}


func _register_stair_climb_waypoints() -> void:
	var route: Array[Dictionary] = [
		{"step_name": "t0_south_spawn",        "elevation_m": 0.00,           "pos": Vector3(0.0, 0.0, 47.0)},
		{"step_name": "t0_t1_east_foot",       "elevation_m": 0.00,           "pos": Vector3(7.6, 0.0, 20.5)},
		{"step_name": "t1_east_mid",           "elevation_m": 2.50,           "pos": Vector3(15.5, 2.50, 20.5)},
		{"step_name": "t1_east_arrival",       "elevation_m": TIER1_HEIGHT_M, "pos": Vector3(15.5, TIER1_HEIGHT_M, 12.6)},
		{"step_name": "t1_t2_east_turn",       "elevation_m": TIER1_HEIGHT_M, "pos": Vector3(27.5, TIER1_HEIGHT_M, 11.6)},
		{"step_name": "t1_t2_east_foot",       "elevation_m": TIER1_HEIGHT_M, "pos": Vector3(26.0, TIER1_HEIGHT_M, 9.1)},
		{"step_name": "t2_east_mid",           "elevation_m": 7.50,           "pos": Vector3(18.6, 7.50, 9.1)},
		{"step_name": "t2_east_skybridge",     "elevation_m": TIER2_HEIGHT_M, "pos": Vector3(18.6, TIER2_HEIGHT_M, -0.25)},
		{"step_name": "t2_east_plaza_entry",   "elevation_m": TIER2_HEIGHT_M, "pos": Vector3(6.5, TIER2_HEIGHT_M, -0.25)},
		{"step_name": "t2_central_plaza",      "elevation_m": TIER2_HEIGHT_M, "pos": Vector3(0.0, TIER2_HEIGHT_M, 2.0)},
		{"step_name": "t2_fountain_east",      "elevation_m": TIER2_HEIGHT_M, "pos": Vector3(3.6, TIER2_HEIGHT_M, -2.0)},
		{"step_name": "t2_t3_triumphal_foot",  "elevation_m": TIER2_HEIGHT_M, "pos": Vector3(0.0, TIER2_HEIGHT_M, -10.1)},
		{"step_name": "t3_triumphal_mid",      "elevation_m": 13.00,          "pos": Vector3(0.0, 13.00, -16.8)},
		{"step_name": "t3_sacred_arrival",     "elevation_m": TIER3_HEIGHT_M, "pos": Vector3(0.0, TIER3_HEIGHT_M, -23.5)},
		{"step_name": "t3_t4_crown_foot",      "elevation_m": TIER3_HEIGHT_M, "pos": Vector3(-12.1, TIER3_HEIGHT_M, -33.0)},
		{"step_name": "t4_crown_mid",          "elevation_m": 19.00,          "pos": Vector3(-20.5, 19.00, -33.0)},
		{"step_name": "t4_crown_arrival",      "elevation_m": TIER4_HEIGHT_M, "pos": Vector3(-31.2, TIER4_HEIGHT_M, -33.0)},
		{"step_name": "t4_pier_entry",         "elevation_m": TIER4_HEIGHT_M, "pos": Vector3(-31.2, TIER4_HEIGHT_M, -23.5)},
		{"step_name": "t4_pier_mid",           "elevation_m": TIER4_HEIGHT_M, "pos": Vector3(-26.2, TIER4_HEIGHT_M, -23.5)},
		{"step_name": "t4_glide_launch",       "elevation_m": TIER4_HEIGHT_M, "pos": glide_launch_pos},
	]
	stair_climb_waypoints = {
		"south_spawn": Vector3(0.0, 0.0, 47.0),
		"tier0_pos": Vector3(0.0, 0.0, 20.5),
		"tier1_top": Vector3(15.5, TIER1_HEIGHT_M, 12.6),
		"tier2_top": Vector3(18.6, TIER2_HEIGHT_M, -0.25),
		"tier3_top": Vector3(0.0, TIER3_HEIGHT_M, -23.5),
		"tier4_top": Vector3(-31.2, TIER4_HEIGHT_M, -33.0),
		"route": route,
		"west_t0_t1_t2_route": [
			{"step_name": "t0_t1_west_foot",   "elevation_m": 0.00,           "pos": Vector3(-7.6, 0.0, 20.5)},
			{"step_name": "t1_west_mid",       "elevation_m": 2.50,           "pos": Vector3(-15.5, 2.50, 20.5)},
			{"step_name": "t1_west_arrival",   "elevation_m": TIER1_HEIGHT_M, "pos": Vector3(-15.5, TIER1_HEIGHT_M, 12.6)},
			{"step_name": "t1_t2_west_turn",   "elevation_m": TIER1_HEIGHT_M, "pos": Vector3(-27.5, TIER1_HEIGHT_M, 11.6)},
			{"step_name": "t1_t2_west_foot",   "elevation_m": TIER1_HEIGHT_M, "pos": Vector3(-26.0, TIER1_HEIGHT_M, 9.1)},
			{"step_name": "t2_west_mid",       "elevation_m": 7.50,           "pos": Vector3(-18.6, 7.50, 9.1)},
			{"step_name": "t2_west_skybridge", "elevation_m": TIER2_HEIGHT_M, "pos": Vector3(-18.6, TIER2_HEIGHT_M, -0.25)},
		],
		"vaulted_arcade_route": [
			{"step_name": "arcade_south",  "elevation_m": 0.00, "pos": Vector3(0.0, 0.0, 18.0)},
			{"step_name": "arcade_center", "elevation_m": 0.00, "pos": Vector3(0.0, 0.0, 0.0)},
			{"step_name": "arcade_north",  "elevation_m": 0.00, "pos": Vector3(0.0, 0.0, -16.0)},
		],
		"ew_arcade_through_route": [
			{"step_name": "ew_west_gate_in",  "elevation_m": 0.00, "pos": Vector3(-52.0, 0.0, 0.0)},
			{"step_name": "ew_west_bridge_w", "elevation_m": 0.00, "pos": Vector3(-39.0, 0.0, 0.0)},
			{"step_name": "ew_west_bridge_e", "elevation_m": 0.00, "pos": Vector3(-33.0, 0.0, 0.0)},
			{"step_name": "ew_arcade_center", "elevation_m": 0.00, "pos": Vector3(0.0, 0.0, 0.0)},
			{"step_name": "ew_east_wing",     "elevation_m": 0.00, "pos": Vector3(33.0, 0.0, 0.0)},
			{"step_name": "ew_east_gate_in",  "elevation_m": 0.00, "pos": Vector3(52.0, 0.0, 0.0)},
		],
		"bridges": bridge_specs.map(func(b: Dictionary) -> Vector3: return b["pos"] as Vector3),
	}


func _register_outer_district_waypoints() -> void:
	outer_district_waypoints = {
		"east_farmland": [
			{"step_name": "east_gate_exit",   "elevation_m": 0.00, "pos": Vector3(54.0, 0.0, 0.0)},
			{"step_name": "east_e0_stair_bot","elevation_m": 0.00, "pos": Vector3(74.6, 0.0, 0.0)},
			{"step_name": "east_e1_top",      "elevation_m": 2.50, "pos": Vector3(81.5, 2.50, 0.0)},
			{"step_name": "east_e1_stair_bot","elevation_m": 2.50, "pos": Vector3(100.6, 2.50, 0.0)},
			{"step_name": "east_e2_top",      "elevation_m": 5.00, "pos": Vector3(107.5, 5.00, 0.0)},
			{"step_name": "east_e2_chest",    "elevation_m": 5.00, "pos": Vector3(115.5, 5.00, 2.0)},
		],
		"west_forest_ruins": [
			{"step_name": "west_gate_exit",   "elevation_m": 0.00, "pos": Vector3(-54.0, 0.0, 0.0)},
			{"step_name": "west_w0_stair_bot","elevation_m": 0.00, "pos": Vector3(-74.6, 0.0, 0.0)},
			{"step_name": "west_w1_top",      "elevation_m": 3.00, "pos": Vector3(-82.5, 3.00, 0.0)},
			{"step_name": "west_w1_stair_bot","elevation_m": 3.00, "pos": Vector3(-100.6, 3.00, 6.0)},
			{"step_name": "west_w2_top",      "elevation_m": 6.00, "pos": Vector3(-108.5, 6.00, 6.0)},
			{"step_name": "west_ruins_shrine","elevation_m": 6.00, "pos": Vector3(-116.5, 6.00, 6.0)},
		],
		"south_harbor": [
			{"step_name": "south_gate_exit",  "elevation_m": 0.00, "pos": Vector3(0.0, 0.0, 54.0)},
			{"step_name": "south_road_mid",   "elevation_m": 0.00, "pos": Vector3(0.0, 0.0, 76.0)},
			{"step_name": "south_quay",       "elevation_m": 0.00, "pos": Vector3(0.0, 0.0, 96.0)},
			{"step_name": "south_center_pier","elevation_m": 0.04, "pos": Vector3(0.0, 0.04, 118.0)},
		],
		"north_highland_watchpost": [
			{"step_name": "north_gate_exit",  "elevation_m": 0.00, "pos": Vector3(0.0, 0.0, -54.0)},
			{"step_name": "north_n0_stair",   "elevation_m": 0.00, "pos": Vector3(0.0, 0.0, -74.6)},
			{"step_name": "north_n1_top",     "elevation_m": 4.00, "pos": Vector3(0.0, 4.00, -83.5)},
			{"step_name": "north_n1_stair",   "elevation_m": 4.00, "pos": Vector3(0.0, 4.00, -95.6)},
			{"step_name": "north_n2_top",     "elevation_m": 8.00, "pos": Vector3(0.0, 8.00, -104.5)},
			{"step_name": "north_tower_turn1","elevation_m": 8.00, "pos": Vector3(15.4, 8.00, -106.5)},
			{"step_name": "north_tower_turn2","elevation_m": 8.00, "pos": Vector3(15.4, 8.00, -114.5)},
			{"step_name": "north_tower_foot", "elevation_m": 8.00, "pos": Vector3(13.4, 8.00, -114.5)},
			{"step_name": "north_tower_top",  "elevation_m": 11.50,"pos": Vector3(4.5, 11.50, -114.5)},
		],
	}
	south_causeway_waypoints.clear()
	for wp_v in (outer_district_waypoints["south_harbor"] as Array):
		if wp_v is Dictionary:
			south_causeway_waypoints.append((wp_v as Dictionary).duplicate(true))
	south_causeway_pier_waypoints = [
		{"step_name": "south_east_quay", "elevation_m": 0.00, "pos": Vector3(22.0, 0.0, 96.0)},
		{"step_name": "south_east_pier", "elevation_m": 0.04, "pos": Vector3(22.0, 0.04, 117.0)},
	]


func _register_outdoor_npc_specs() -> void:
	# 30 Living Outdoor NPCs (27 patrolling >= 24, all >= 2.0m clear of every door return_pos & story actor)
	var npc_defs := [
		# --- T0 (0.0m, 8 NPCs) ---
		{"id": "guard_south_gate_patrol", "name": "城卫海因茨", "title": "南门城防卫队", "model_id": "npc_guard_vox",
			"pos": Vector3(-4.0, 0.0, 42.0), "yaw_deg": 0.0, "speed": 1.35, "pause": 1.4,
			"waypoints": [Vector3(-4.0, 0.0, 42.0), Vector3(-4.0, 0.0, 32.0), Vector3(-2.5, 0.0, 32.0), Vector3(-2.5, 0.0, 42.0)],
			"line": "抬头看看上方两层和三层的跨街天桥，这才是晨风商港立体都市的气派！"},
		{"id": "merchant_south_market", "name": "香料商阿布", "title": "南街市集摊贩", "model_id": "npc_merchant_vox",
			"pos": Vector3(4.2, 0.0, 34.0), "yaw_deg": -20.0, "speed": 1.20, "pause": 1.6,
			"waypoints": [Vector3(4.2, 0.0, 34.0), Vector3(4.2, 0.0, 26.0), Vector3(7.0, 0.0, 26.0), Vector3(7.0, 0.0, 34.0)],
			"line": "刚到的南方港湾海盐和香料，沿着南北拱廊大道直走就能逛遍底层街市！"},
		{"id": "bard_south_stair_runner", "name": "少年信使里奥", "title": "南城奔跑者", "model_id": "npc_bard_child_vox",
			"pos": Vector3(2.8, 0.0, 24.5), "yaw_deg": 90.0, "speed": 1.42, "pause": 1.1,
			"waypoints": [Vector3(2.8, 0.0, 24.5), Vector3(7.0, 0.0, 22.0), Vector3(7.0, 0.0, 28.0)],
			"line": "东侧那段双折石梯直接通往五米高的炼金商业环台，不用跳就能一口气走上去！"},
		{"id": "smith_apprentice_static", "name": "铁匠学徒托比", "title": "武器锻造铺", "model_id": "npc_villager_m_vox",
			"pos": Vector3(-12.5, 0.0, 30.5), "yaw_deg": -45.0, "speed": 0.0, "pause": 0.0, "waypoints": [],
			"line": "霍克师傅的锻炉就在旁边，想换一把顺手的风钢长剑就推门进去挑挑吧！"},
		{"id": "harbor_canal_worker", "name": "船工汉斯", "title": "西渠磨坊码工", "model_id": "npc_villager_m_vox",
			"pos": Vector3(-40.5, 0.0, 22.0), "yaw_deg": 0.0, "speed": 1.28, "pause": 1.5,
			"waypoints": [Vector3(-40.5, 0.0, 22.0), Vector3(-40.5, 0.0, 28.0), Vector3(-43.5, 0.0, 28.0)],
			"line": "西门外林谷的瀑布水顺着石渠流进城里，推动三座大水车再流向南大海港。"},
		{"id": "villager_bakery_guest", "name": "常客索菲亚", "title": "晨风镇民", "model_id": "npc_villager_f_vox",
			"pos": Vector3(16.5, 0.0, 28.5), "yaw_deg": 45.0, "speed": 1.15, "pause": 1.8,
			"waypoints": [Vector3(16.5, 0.0, 28.5), Vector3(14.5, 0.0, 25.0), Vector3(17.5, 0.0, 24.0)],
			"line": "米娅的面点庭院永远飘着蜂蜜面包的甜香，周边空地特别宽敞舒服！"},
		{"id": "guard_vault_arcade", "name": "拱廊卫兵卡尔", "title": "拱廊底街巡逻", "model_id": "npc_guard_vox",
			"pos": Vector3(-2.4, 0.0, 10.0), "yaw_deg": 180.0, "speed": 1.32, "pause": 1.3,
			"waypoints": [Vector3(-2.4, 0.0, 10.0), Vector3(-2.4, 0.0, -8.0), Vector3(2.4, 0.0, -8.0), Vector3(2.4, 0.0, 10.0)],
			"line": "这座四米多净空的石拱底街直接穿通十字主轴，东边那台风场升降梯能直达十米天桥！"},
		{"id": "guard_north_avenue_patrol", "name": "哨兵克劳斯", "title": "北门卫戍兵", "model_id": "npc_guard_vox",
			"pos": Vector3(-6.2, 0.0, -35.5), "yaw_deg": 180.0, "speed": 1.36, "pause": 1.2,
			"waypoints": [Vector3(-6.2, 0.0, -35.5), Vector3(-6.2, 0.0, -28.0), Vector3(-3.0, 0.0, -28.0)],
			"line": "穿过北城门就进入北境高地牧场，爬上两级石阶便是北境哨所瞭望台！"},

		# --- T1 (+5.0m, 5 NPCs) ---
		{"id": "villager_tavern_maid", "name": "侍应露茜", "title": "晨风酒馆", "model_id": "npc_villager_f_vox",
			"pos": Vector3(-22.2, TIER1_HEIGHT_M, 4.5), "yaw_deg": -45.0, "speed": 1.22, "pause": 1.5,
			"waypoints": [Vector3(-22.2, TIER1_HEIGHT_M, 4.5), Vector3(-24.5, TIER1_HEIGHT_M, 1.5), Vector3(-22.2, TIER1_HEIGHT_M, 0.5)],
			"line": "晨风酒馆的一楼盛宴厅、地下酒窖和二楼客房都已经整修妥当，欢迎旅人投宿！"},
		{"id": "bard_t1_promenade", "name": "小吟游诗人米洛", "title": "环台游歌者", "model_id": "npc_bard_child_vox",
			"pos": Vector3(-8.5, TIER1_HEIGHT_M, 10.5), "yaw_deg": 90.0, "speed": 1.40, "pause": 1.1,
			"waypoints": [Vector3(-8.5, TIER1_HEIGHT_M, 10.5), Vector3(8.5, TIER1_HEIGHT_M, 10.5)],
			"line": "站在五米商业环廊正中央，下面南大街的车马声和上面十米天桥全收眼底！"},
		{"id": "scholar_alchemy_bench", "name": "炼金学徒艾琳", "title": "道具炼金坊", "model_id": "npc_scholar_nun_vox",
			"pos": Vector3(22.0, TIER1_HEIGHT_M, 2.8), "yaw_deg": 150.0, "speed": 0.0, "pause": 0.0, "waypoints": [],
			"line": "楼内一楼卖治疗草药和圣露，二楼魔导炼金阵还能合成高阶恢复秘药！"},
		{"id": "merchant_t1_east", "name": "药材商诺亚", "title": "环台药铺", "model_id": "npc_merchant_vox",
			"pos": Vector3(17.5, TIER1_HEIGHT_M, -8.0), "yaw_deg": 0.0, "speed": 1.20, "pause": 1.5,
			"waypoints": [Vector3(17.5, TIER1_HEIGHT_M, -8.0), Vector3(22.0, TIER1_HEIGHT_M, -8.0), Vector3(22.0, TIER1_HEIGHT_M, -2.5)],
			"line": "想直接坐风场升降梯去十米喷泉广场的话，走环台西北角的升降梯口最省力！"},
		{"id": "villager_t1_shopper", "name": "少女安娜", "title": "商业环台游客", "model_id": "npc_villager_f_vox",
			"pos": Vector3(27.5, TIER1_HEIGHT_M, 11.8), "yaw_deg": -90.0, "speed": 1.14, "pause": 1.6,
			"waypoints": [Vector3(27.5, TIER1_HEIGHT_M, 11.8), Vector3(27.5, TIER1_HEIGHT_M, 5.0), Vector3(24.5, TIER1_HEIGHT_M, 11.8)],
			"line": "东翼环台的水道一直流着清凉的山泉，旁边那架炼金釜冒泡可有趣啦。"},

		# --- T2 (+10.0m, 5 NPCs) ---
		{"id": "villager_plaza_stroll", "name": "花店姑娘艾米", "title": "风铃喷泉广场", "model_id": "npc_villager_f_vox",
			"pos": Vector3(-3.8, TIER2_HEIGHT_M, -6.0), "yaw_deg": 35.0, "speed": 1.15, "pause": 1.6,
			"waypoints": [Vector3(-3.8, TIER2_HEIGHT_M, -6.0), Vector3(4.2, TIER2_HEIGHT_M, -6.0), Vector3(4.2, TIER2_HEIGHT_M, -2.0)],
			"line": "站在这座十米高的风铃喷泉广场上，东西两侧的高空天桥就像巨龙双翼一样张开！"},
		{"id": "bard_plaza_loop", "name": "小吟游诗人提米", "title": "晨风竖琴手", "model_id": "npc_bard_child_vox",
			"pos": Vector3(-5.0, TIER2_HEIGHT_M, 3.0), "yaw_deg": 0.0, "speed": 1.44, "pause": 1.1,
			"waypoints": [Vector3(-5.0, TIER2_HEIGHT_M, 3.0), Vector3(-8.0, TIER2_HEIGHT_M, 3.0), Vector3(-8.0, TIER2_HEIGHT_M, -3.5)],
			"line": "走东边天桥能去冒险者公会接委托，走西边天桥能去城主官邸看大钟楼齿轮！"},
		{"id": "guard_east_skybridge", "name": "东天桥仪仗卫", "title": "上城巡逻队", "model_id": "npc_guard_vox",
			"pos": Vector3(15.0, TIER2_HEIGHT_M, -0.5), "yaw_deg": 90.0, "speed": 1.32, "pause": 1.3,
			"waypoints": [Vector3(15.0, TIER2_HEIGHT_M, -0.5), Vector3(32.5, TIER2_HEIGHT_M, -0.5)],
			"line": "东侧天桥直通冒险者公会总部，完成城市探索或开启宝箱可以回去领赏金！"},
		{"id": "guard_west_skybridge", "name": "西天桥仪仗卫", "title": "上城巡逻队", "model_id": "npc_guard_vox",
			"pos": Vector3(-15.0, TIER2_HEIGHT_M, -0.5), "yaw_deg": -90.0, "speed": 1.32, "pause": 1.3,
			"waypoints": [Vector3(-15.0, TIER2_HEIGHT_M, -0.5), Vector3(-32.5, TIER2_HEIGHT_M, -0.5)],
			"line": "西侧天桥北边还分出一条栈道连着上城风场升降梯，一路直达二十二米风车天空台！"},
		{"id": "nun_manor_court", "name": "记录官克莱尔", "title": "城主官邸与钟楼", "model_id": "npc_scholar_nun_vox",
			"pos": Vector3(-36.5, TIER2_HEIGHT_M, 4.5), "yaw_deg": 90.0, "speed": 1.12, "pause": 1.7,
			"waypoints": [Vector3(-36.5, TIER2_HEIGHT_M, 4.5), Vector3(-36.5, TIER2_HEIGHT_M, 8.0), Vector3(-39.2, TIER2_HEIGHT_M, 8.0)],
			"line": "城主官邸内部装有三层联动升降梯和四枚咬合大钟楼齿轮，还有调速机关拉杆呢。"},

		# --- T3 (+16.0m, 2 NPCs) ---
		{"id": "nun_cathedral_plaza", "name": "修女玛格丽特", "title": "晨风大圣堂", "model_id": "npc_scholar_nun_vox",
			"pos": Vector3(2.0, TIER3_HEIGHT_M, -26.5), "yaw_deg": 180.0, "speed": 1.10, "pause": 1.8,
			"waypoints": [Vector3(2.0, TIER3_HEIGHT_M, -26.5), Vector3(-3.0, TIER3_HEIGHT_M, -29.0), Vector3(2.0, TIER3_HEIGHT_M, -33.0)],
			"line": "欢迎来到十六米高的圣殿圣台，进晨风大圣堂祈福可以免费恢复全队全部生命与魔力！"},
		{"id": "bard_sacred_steps", "name": "唱诗班少年菲利普", "title": "大圣堂唱诗班", "model_id": "npc_bard_child_vox",
			"pos": Vector3(-11.5, TIER3_HEIGHT_M, -27.5), "yaw_deg": 45.0, "speed": 1.38, "pause": 1.2,
			"waypoints": [Vector3(-11.5, TIER3_HEIGHT_M, -27.5), Vector3(-11.5, TIER3_HEIGHT_M, -35.0), Vector3(-5.0, TIER3_HEIGHT_M, -35.0)],
			"line": "顺着西侧折返石阶再向上登六米，就能站在晨风城至高的二十二米皇冠风车台！"},

		# --- T4 (+22.0m, 1 NPC) ---
		{"id": "villager_sky_watcher", "name": "天台观测员莉娅", "title": "皇冠风车台", "model_id": "npc_villager_f_vox",
			"pos": Vector3(-34.0, TIER4_HEIGHT_M, -29.0), "yaw_deg": 135.0, "speed": 0.0, "pause": 0.0, "waypoints": [],
			"line": "从前面这座二十二米风铃滑翔跳台纵身一跃，能斜穿天桥俯瞰整座立体城邦飞落商业环台！"},

		# --- East District (3 NPCs) ---
		{"id": "east_farmer_e0", "name": "麦田农夫佩特", "title": "东区阶梯农庄", "model_id": "npc_villager_m_vox",
			"pos": Vector3(62.0, 0.0, -4.0), "yaw_deg": 90.0, "speed": 1.22, "pause": 1.6,
			"waypoints": [Vector3(62.0, 0.0, -4.0), Vector3(71.0, 0.0, -4.0), Vector3(71.0, 0.0, -7.5)],
			"line": "东门外是一级级规整的金色阶梯麦田，沿着中心大路爬两段石阶直上风车高坡！"},
		{"id": "east_farmer_e1", "name": "农妇玛莎", "title": "东区二阶梯田", "model_id": "npc_villager_f_vox",
			"pos": Vector3(85.0, 2.50, 6.0), "yaw_deg": -90.0, "speed": 1.18, "pause": 1.7,
			"waypoints": [Vector3(85.0, 2.50, 6.0), Vector3(96.0, 2.50, 6.0), Vector3(96.0, 2.50, 9.5)],
			"line": "第二阶的农舍和石粮仓今年大丰收，最顶上的五米麦田风车坡风景绝佳。"},
		{"id": "east_miller_e2", "name": "磨坊主奥托", "title": "东区风车高坡", "model_id": "npc_merchant_vox",
			"pos": Vector3(111.5, 5.00, -4.0), "yaw_deg": 180.0, "speed": 1.20, "pause": 1.6,
			"waypoints": [Vector3(111.5, 5.00, -4.0), Vector3(116.5, 5.00, -4.0), Vector3(116.5, 5.00, -6.5)],
			"line": "麦田深处还藏着一只金色宝箱呢，从这儿往西望回去，二十二米高的风车塔真壮观！"},

		# --- West District (2 NPCs) ---
		{"id": "west_ranger_w0", "name": "游林猎手格雷", "title": "西区古林溪谷", "model_id": "npc_guard_vox",
			"pos": Vector3(-60.0, 0.0, 6.0), "yaw_deg": -90.0, "speed": 1.30, "pause": 1.5,
			"waypoints": [Vector3(-60.0, 0.0, 6.0), Vector3(-72.0, 0.0, 6.0), Vector3(-72.0, 0.0, -5.0)],
			"line": "西门外是橡树与红枫交错的古林溪谷，顺着石阶爬上去能看到悬崖瀑布和古老石柱神龛。"},
		{"id": "west_scholar_w2", "name": "遗迹学者维克多", "title": "西区苔藓神龛", "model_id": "npc_scholar_nun_vox",
			"pos": Vector3(-112.0, 6.00, 12.0), "yaw_deg": 180.0, "speed": 1.12, "pause": 1.8,
			"waypoints": [Vector3(-112.0, 6.00, 12.0), Vector3(-112.0, 6.00, 0.0), Vector3(-115.0, 6.00, 0.0)],
			"line": "这座六米山巅的苔藓石柱遗迹年代比晨风主城还要久远，神龛里正静静躺着先民秘宝。"},

		# --- South District (2 NPCs) ---
		{"id": "south_caravan_merchant", "name": "驼队行商赫尔曼", "title": "南郊商旅营地", "model_id": "npc_merchant_vox",
			"pos": Vector3(-16.0, 0.0, 78.0), "yaw_deg": 45.0, "speed": 1.22, "pause": 1.5,
			"waypoints": [Vector3(-16.0, 0.0, 78.0), Vector3(-10.0, 0.0, 78.0), Vector3(-10.0, 0.0, 70.0)],
			"line": "沿着插旗商旅驿道往南就是正南大港湾，三条木制栈桥停满远航帆船！"},
		{"id": "south_pier_fisherman", "name": "垂钓渔夫老乔", "title": "南港湾中心栈桥", "model_id": "npc_villager_m_vox",
			"pos": Vector3(-1.4, 0.04, 115.0), "yaw_deg": -90.0, "speed": 0.0, "pause": 0.0, "waypoints": [],
			"line": "南边这条正南大海蓝得像宝石一样，三条平行码头天天都在装卸货箱。"},

		# --- North District (2 NPCs) ---
		{"id": "north_shepherd_n1", "name": "高地牧童凯文", "title": "北境高地牧场", "model_id": "npc_bard_child_vox",
			"pos": Vector3(-12.0, 4.00, -89.0), "yaw_deg": 90.0, "speed": 1.38, "pause": 1.4,
			"waypoints": [Vector3(-12.0, 4.00, -89.0), Vector3(12.0, 4.00, -89.0), Vector3(12.0, 4.00, -93.0)],
			"line": "出北门顺着宽石梯走上来就是北境高地牧场，再往上走八米石台就是北境大哨所！"},
		{"id": "north_watchpost_guard", "name": "北境哨长罗兰", "title": "北境石砌哨所", "model_id": "npc_guard_vox",
			"pos": Vector3(-8.0, 8.00, -108.0), "yaw_deg": 0.0, "speed": 1.30, "pause": 1.6,
			"waypoints": [Vector3(-8.0, 8.00, -108.0), Vector3(8.0, 8.00, -108.0), Vector3(8.0, 8.00, -110.5)],
			"line": "守在北境哨所高台能把远方雪山和整座五级晨风主城尽收眼底，东侧石梯能登上哨所顶！"},
	]

	for nd: Dictionary in npc_defs:
		var mid := str(nd["model_id"])
		var mpath := str(DEFAULT_ASSETS.get(mid, "res://assets/voxel_r11/npcs/%s.glb" % mid))
		var entry: Dictionary = nd.duplicate(true)
		entry["model_path"] = mpath
		entry["cast_shadow"] = false
		var wps: Array = nd.get("waypoints", []) as Array
		var wp_vec: Array[Vector3] = []
		for w in wps:
			wp_vec.append(w as Vector3)
		entry["patrol_waypoints"] = wp_vec
		entry.erase("waypoints")
		outdoor_npc_specs.append(entry)


func _register_zone_boxes_and_plaques() -> void:
	zone_boxes = [
		{"id": "east_farmland", "name": "东区·阶梯农庄麦田与风车坡", "tier": 0, "rect": Rect2(54.0, -54.0, 72.0, 108.0), "min_y": -1.0, "max_y": 14.0},
		{"id": "west_forest_ruins", "name": "西区·古林溪谷瀑布与苔藓遗迹", "tier": 0, "rect": Rect2(-126.0, -54.0, 72.0, 108.0), "min_y": -1.0, "max_y": 14.0},
		{"id": "south_harbor", "name": "南区·商旅驿道与正南港湾码头", "tier": 0, "rect": Rect2(-54.0, 54.0, 108.0, 72.0), "min_y": -1.0, "max_y": 14.0},
		{"id": "north_highland_watchpost", "name": "北区·高地牧场与北境哨所瞭望台", "tier": 0, "rect": Rect2(-54.0, -126.0, 108.0, 72.0), "min_y": -1.0, "max_y": 18.0},
	]
	for zb in zone_boxes:
		var r: Rect2 = zb["rect"] as Rect2
		var c := r.position + r.size * 0.5
		zone_plaques.append({"id": zb["id"], "name": zb["name"], "tier": zb["tier"], "center": Vector3(c.x, 0.0, c.y)})


func compute_zone_name(pos: Vector3) -> String:
	if pos.x > 54.0:
		if pos.x >= 107.0:
			return "东区·高坡风车麦田 (+5m)"
		if pos.x >= 81.0:
			return "东区·二阶农庄麦田 (+2.5m)"
		return "东区·农庄麦田入口"
	if pos.x < -54.0:
		if pos.x <= -108.0:
			return "西区·苔藓神龛遗迹 (+6m)"
		if pos.x <= -82.0:
			return "西区·溪谷悬崖瀑布 (+3m)"
		return "西区·古林溪谷入口"
	if pos.z > 54.0:
		if pos.z >= 99.5:
			return "南区·正南港湾栈桥码头"
		if pos.z >= 88.0:
			return "南区·正南石砌港湾广场"
		return "南区·商旅驿道与营地"
	if pos.z < -54.0:
		if pos.y >= 11.0:
			return "北区·北境哨所顶层瞭望台 (+11.5m)"
		if pos.z <= -104.0:
			return "北区·北境石砌哨所高台 (+8m)"
		if pos.z <= -83.0:
			return "北区·北境高地牧场 (+4m)"
		return "北区·北门高地牧道"

	if pos.y >= 21.0:
		return "T4 皇冠风车天空栈台 (+22m)"
	if pos.y >= 15.0:
		return "T3 晨风大圣堂圣台 (+16m)"
	if pos.y >= 9.0:
		if pos.x <= -34.0:
			return "T2 城主官邸与钟楼高台 (+10m)"
		if pos.x >= 34.0:
			return "T2 冒险者公会天桥高台 (+10m)"
		if absf(pos.x) > 10.2:
			return "T2 跨街高空天桥 (+10m)"
		return "T2 中央风铃喷泉大广场 (+10m)"
	if pos.y >= 4.0:
		if pos.x <= -13.0:
			return "T1 西翼晨风酒馆商业环台 (+5m)"
		if pos.x >= 13.0:
			return "T1 东翼道具炼金商业环台 (+5m)"
		return "T1 商业环廊跨街天台 (+5m)"

	if absf(pos.x) <= 6.2 and pos.z >= -12.0 and pos.z <= 14.0:
		return "T0 巨型石拱柱廊底街"
	if pos.z <= -36.0:
		return "T0 北门卫戍内坪"
	if pos.x <= -12.0 and pos.z >= 14.0:
		return "T0 西南武器锻造与水渠街"
	if pos.x >= 12.0 and pos.z >= 14.0:
		return "T0 东南面包庭院与东市"
	return "T0 南门下层大道"


# ---------------------------------------------------------------------------
# Polygon / Geometry & Procedural Batching Helpers
# ---------------------------------------------------------------------------
static func _ensure_cw_poly(pts: Array[Vector2]) -> Array[Vector2]:
	var area2 := 0.0
	var n := pts.size()
	for i in range(n):
		var a := pts[i]
		var b := pts[(i + 1) % n]
		area2 += a.x * b.y - b.x * a.y
	if area2 >= 0.0:
		return pts.duplicate()
	var rev: Array[Vector2] = []
	for i in range(n - 1, -1, -1):
		rev.append(pts[i])
	return rev


func _queue_ground_box(size: Vector3, pos: Vector3, rot_deg: Vector3, srgb_col: Color) -> void:
	_proc_ground_boxes.append({"size": size, "pos": pos, "rot": rot_deg, "col": srgb_col})


func _queue_masonry_box(size: Vector3, pos: Vector3, rot_deg: Vector3, srgb_col: Color) -> void:
	_proc_masonry_boxes.append({"size": size, "pos": pos, "rot": rot_deg, "col": srgb_col})


func _queue_cloud_box(size: Vector3, pos: Vector3, rot_deg: Vector3, srgb_col: Color) -> void:
	_proc_cloud_boxes.append({"size": size, "pos": pos, "rot": rot_deg, "col": srgb_col})


func _queue_ground_poly(pts_xz: Array[Vector2], base_y: float, top_y: float, srgb_col: Color) -> void:
	_proc_ground_prisms.append({"pts": _ensure_cw_poly(pts_xz), "y0": base_y, "y1": top_y, "col": srgb_col})


func _queue_masonry_poly(pts_xz: Array[Vector2], base_y: float, top_y: float, srgb_col: Color) -> void:
	_proc_masonry_prisms.append({"pts": _ensure_cw_poly(pts_xz), "y0": base_y, "y1": top_y, "col": srgb_col})


func _queue_masonry_sloped_beam(p0: Vector2, p1: Vector2, width_m: float, y_bot_0: float, y_top_0: float, y_bot_1: float, y_top_1: float, srgb_col: Color) -> void:
	_proc_masonry_sloped_beams.append({
		"p0": p0, "p1": p1, "w": width_m,
		"yb0": y_bot_0, "yt0": y_top_0,
		"yb1": y_bot_1, "yt1": y_top_1,
		"col": srgb_col,
	})


func _flush_procedural_batches() -> void:
	_flush_geometry_queue(_proc_ground_boxes, _proc_ground_prisms, [], "ProceduralGroundBatch", _ground_root, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_proc_ground_boxes.clear()
	_proc_ground_prisms.clear()

	_flush_geometry_queue(_proc_masonry_boxes, _proc_masonry_prisms, _proc_masonry_sloped_beams, "ProceduralMasonryBatch", _terrace_root, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	_proc_masonry_boxes.clear()
	_proc_masonry_prisms.clear()
	_proc_masonry_sloped_beams.clear()

	_flush_geometry_queue(_proc_cloud_boxes, [], [], "ProceduralSkyCloudsBatch", _countryside_root, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_proc_cloud_boxes.clear()


func _append_box_to_st(st: SurfaceTool, size: Vector3, pos: Vector3, yaw_rad: float, lin_col: Color) -> void:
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
	var basis := Basis(Vector3.UP, yaw_rad)
	var xf := Transform3D(basis, pos)
	for q in QUADS:
		var nrm: Vector3 = basis * (q[4] as Vector3)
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


func _emit_sloped_beam_to_st(st: SurfaceTool, bm: Dictionary) -> void:
	var p0: Vector2 = bm["p0"] as Vector2
	var p1: Vector2 = bm["p1"] as Vector2
	var w := float(bm["w"])
	var yb0 := float(bm["yb0"])
	var yt0 := float(bm["yt0"])
	var yb1 := float(bm["yb1"])
	var yt1 := float(bm["yt1"])
	var lin_col: Color = (bm["col"] as Color).srgb_to_linear()

	var d2 := (p1 - p0).normalized()
	var r2 := Vector2(-d2.y, d2.x) * (w * 0.5)

	# 8 vertices of sloped hexahedron prism
	var b0l := Vector3(p0.x - r2.x, yb0, p0.y - r2.y)
	var b0r := Vector3(p0.x + r2.x, yb0, p0.y + r2.y)
	var t0l := Vector3(p0.x - r2.x, yt0, p0.y - r2.y)
	var t0r := Vector3(p0.x + r2.x, yt0, p0.y + r2.y)

	var b1l := Vector3(p1.x - r2.x, yb1, p1.y - r2.y)
	var b1r := Vector3(p1.x + r2.x, yb1, p1.y + r2.y)
	var t1l := Vector3(p1.x - r2.x, yt1, p1.y - r2.y)
	var t1r := Vector3(p1.x + r2.x, yt1, p1.y + r2.y)

	# CW outward quads (verified in Godot right-handed coordinates: (v2-v0)x(v1-v0) points outward)
	var quads := [
		[t0l, t1l, t1r, t0r], # Top
		[b0r, b1r, b1l, b0l], # Bottom
		[b0l, t0l, t0r, b0r], # Front (p0 end)
		[b1r, t1r, t1l, b1l], # Back (p1 end)
		[b1l, t1l, t0l, b0l], # Left side (-r2)
		[b0r, t0r, t1r, b1r], # Right side (+r2)
	]
	for q in quads:
		var v0: Vector3 = q[0]
		var v1: Vector3 = q[1]
		var v2: Vector3 = q[2]
		var v3: Vector3 = q[3]
		var nrm := (v2 - v0).cross(v1 - v0).normalized()
		st.set_color(lin_col)
		st.set_normal(nrm)
		st.add_vertex(v0); st.add_vertex(v1); st.add_vertex(v2)
		st.add_vertex(v0); st.add_vertex(v2); st.add_vertex(v3)


func _flush_geometry_queue(
	boxes: Array[Dictionary],
	prisms: Array[Dictionary],
	sloped_beams: Array[Dictionary],
	node_name: String,
	parent: Node3D,
	shadow_setting: GeometryInstance3D.ShadowCastingSetting
) -> void:
	if boxes.is_empty() and prisms.is_empty() and sloped_beams.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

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

	for b in boxes:
		var sz: Vector3 = b["size"]
		var pos: Vector3 = b["pos"]
		var rot_d: Vector3 = b["rot"]
		var lin_col: Color = (b["col"] as Color).srgb_to_linear()
		var basis := Basis.from_euler(Vector3(deg_to_rad(rot_d.x), deg_to_rad(rot_d.y), deg_to_rad(rot_d.z)))
		var xf := Transform3D(basis, pos)
		for q in QUADS:
			var nrm: Vector3 = basis * (q[4] as Vector3)
			var v0: Vector3 = xf * ((CORNERS[int(q[0])] as Vector3) * sz)
			var v1: Vector3 = xf * ((CORNERS[int(q[1])] as Vector3) * sz)
			var v2: Vector3 = xf * ((CORNERS[int(q[2])] as Vector3) * sz)
			var v3: Vector3 = xf * ((CORNERS[int(q[3])] as Vector3) * sz)
			st.set_color(lin_col)
			st.set_normal(nrm)
			st.add_vertex(v0); st.add_vertex(v1); st.add_vertex(v2)
			st.add_vertex(v0); st.add_vertex(v2); st.add_vertex(v3)

	for pr in prisms:
		var pts: Array[Vector2] = pr["pts"] as Array[Vector2]
		var y0 := float(pr["y0"])
		var y1 := float(pr["y1"])
		var lin_col: Color = (pr["col"] as Color).srgb_to_linear()
		var n := pts.size()
		if n < 3 or y1 <= y0:
			continue
		var p0 := pts[0]
		for i in range(1, n - 1):
			var p1 := pts[i]
			var p2 := pts[i + 1]
			st.set_color(lin_col); st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(p0.x, y1, p0.y)); st.add_vertex(Vector3(p1.x, y1, p1.y)); st.add_vertex(Vector3(p2.x, y1, p2.y))
			st.set_color(lin_col); st.set_normal(Vector3.DOWN)
			st.add_vertex(Vector3(p0.x, y0, p0.y)); st.add_vertex(Vector3(p2.x, y0, p2.y)); st.add_vertex(Vector3(p1.x, y0, p1.y))
		for i in range(n):
			var a := pts[i]
			var b := pts[(i + 1) % n]
			var out_n := Vector3(b.y - a.y, 0.0, -(b.x - a.x)).normalized()
			var b_bot := Vector3(b.x, y0, b.y)
			var b_top := Vector3(b.x, y1, b.y)
			var a_top := Vector3(a.x, y1, a.y)
			var a_bot := Vector3(a.x, y0, a.y)
			st.set_color(lin_col); st.set_normal(out_n)
			st.add_vertex(b_bot); st.add_vertex(b_top); st.add_vertex(a_top)
			st.add_vertex(b_bot); st.add_vertex(a_top); st.add_vertex(a_bot)

	for bm in sloped_beams:
		_emit_sloped_beam_to_st(st, bm)

	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = _get_shared_procedural_vc_material()
	mi.cast_shadow = shadow_setting
	parent.add_child(mi)


# ---------------------------------------------------------------------------
# Collider Helpers
# ---------------------------------------------------------------------------
func _add_static_box_col(parent: Node3D, size: Vector3, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, semantic_id: String = "obstacle", col_name: String = "", is_walkable: bool = false) -> StaticBody3D:
	var sb := StaticBody3D.new()
	if not col_name.is_empty():
		sb.name = col_name
	sb.position = pos
	sb.rotation_degrees = rot_deg
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	parent.add_child(sb)
	sb.set_meta("audit_kind", "walkable" if is_walkable else "obstacle")
	sb.set_meta("audit_semantic", semantic_id)
	if not is_walkable:
		registered_obstacles.append({"node": sb, "shape": "box", "size": size, "semantic_id": semantic_id})
	return sb


func _add_static_cyl_col(parent: Node3D, radius: float, height: float, pos: Vector3, semantic_id: String = "obstacle", col_name: String = "") -> StaticBody3D:
	var sb := StaticBody3D.new()
	if not col_name.is_empty():
		sb.name = col_name
	sb.position = pos
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = radius
	cy.height = height
	cs.shape = cy
	sb.add_child(cs)
	parent.add_child(sb)
	sb.set_meta("audit_kind", "obstacle")
	sb.set_meta("audit_semantic", semantic_id)
	registered_obstacles.append({"node": sb, "shape": "cylinder", "radius": radius, "height": height, "semantic_id": semantic_id})
	return sb


func _compute_mesh_aabb(root: Node3D) -> AABB:
	var result := AABB()
	var has_any := false
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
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
		for c in cur.get_children():
			stack.append(c)
	return result
