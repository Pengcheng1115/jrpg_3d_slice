extends Node3D
class_name C3WindbellTownBuilder

## Round 20 Stage 3 Modular Master Town Assembler
## Hosts 3A (Main Plaza + Horizon/Canyon/Bridge/Windmill/Chapel) and provides clean slots
## for 3B (+12m Mid-Cliff City), 3C (0m Harbor/Waterwheel), and 3D (Summit/Connections/Cast).

const C3PlazaAndHorizonBuilderScript := preload("res://scripts/round20_stage3/c3_plaza_and_horizon_builder.gd")
const C3MidCliffBuilderScript := preload("res://scripts/round20_stage3/c3_mid_cliff_builder.gd")
const C3HarborLowerBuilderScript := preload("res://scripts/round20_stage3/c3_harbor_lower_builder.gd")
const C3SummitAndLinksBuilderScript := preload("res://scripts/round20_stage3/c3_summit_and_links_builder.gd")
const C3CollisionBuilderScript := preload("res://scripts/round20_stage3/c3_collision_builder.gd")
const C3PlayerTraversalControllerScript := preload("res://scripts/round20_stage3/c3_player_traversal_controller.gd")
const C3TownInteractionManagerScript := preload("res://scripts/round20_stage3/c3_town_interaction_manager.gd")

const _PLAYABLE_STEP_MODES := [
	"play", "play_smoke", "verify_traversal",
	"verify_random_walk", "verify_wall_ram", "capture_collision_wireframes",
	"profile_smoothness_60s", "record_smoothness_60s", "record_interaction_demo"
]

var plaza_builder: C3PlazaAndHorizonBuilderScript = null
var mid_cliff_builder: C3MidCliffBuilderScript = null
var harbor_lower_builder: C3HarborLowerBuilderScript = null
var summit_builder: C3SummitAndLinksBuilderScript = null
var collision_builder: C3CollisionBuilderScript = null
var traversal_controller: C3PlayerTraversalControllerScript = null
var interaction_manager: C3TownInteractionManagerScript = null
var optimization_stats: Dictionary = {}
var active_build_mode: String = "3a_plaza"


func build_scene(mode_name: String = "3a_plaza") -> void:
	active_build_mode = mode_name
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()

	var use_cliff := (mode_name != "3a_plaza")
	var use_harbor_3c := (mode_name != "3a_plaza" and mode_name != "3b_mid_cliff")
	var is_playable_mode := (mode_name in _PLAYABLE_STEP_MODES)
	var use_summit_3d := is_playable_mode or (mode_name in ["3d_summit", "3e_final", "3e_aerial", "roam_video_30s", "benchmark_cfg4"])

	plaza_builder = C3PlazaAndHorizonBuilderScript.new()
	plaza_builder.name = "Stage3A_PlazaAndHorizon"
	plaza_builder.full_city_cliff_mode = use_cliff
	plaza_builder.playable_cast_active = is_playable_mode
	add_child(plaza_builder)
	plaza_builder.build_scene()

	mid_cliff_builder = null
	if use_cliff:
		mid_cliff_builder = C3MidCliffBuilderScript.new()
		mid_cliff_builder.name = "Stage3B_MidCliffCity"
		mid_cliff_builder.harbor_mode_enabled = use_harbor_3c
		mid_cliff_builder.external_elevator_control = use_summit_3d
		add_child(mid_cliff_builder)
		mid_cliff_builder.build_scene()

	harbor_lower_builder = null
	if use_harbor_3c:
		harbor_lower_builder = C3HarborLowerBuilderScript.new()
		harbor_lower_builder.name = "Stage3C_HarborLowerCity"
		add_child(harbor_lower_builder)
		harbor_lower_builder.build_scene()

	summit_builder = null
	collision_builder = null
	traversal_controller = null
	interaction_manager = null
	if use_summit_3d:
		summit_builder = C3SummitAndLinksBuilderScript.new()
		summit_builder.name = "Stage3D_SummitAndLinks"
		add_child(summit_builder)
		summit_builder.build_scene(plaza_builder, mid_cliff_builder)

		# Build all physics colliders & occluder mesh bindings BEFORE MultiMesh batching frees leaf meshes
		collision_builder = C3CollisionBuilderScript.new()
		collision_builder.name = "Stage3_CollisionBuilder"
		add_child(collision_builder)
		collision_builder.build_all_collisions(self, plaza_builder, mid_cliff_builder, harbor_lower_builder, summit_builder)

		traversal_controller = C3PlayerTraversalControllerScript.new()
		traversal_controller.name = "Stage3D_PlayerTraversalController"
		add_child(traversal_controller)
		traversal_controller.build_actors(summit_builder, Vector3(-1.0, 24.05, 4.2))

		optimization_stats = summit_builder.optimize_full_city(self)

		interaction_manager = C3TownInteractionManagerScript.new()
		interaction_manager.name = "Stage3_TownInteractionManager"
		add_child(interaction_manager)
		interaction_manager.setup(self, summit_builder, traversal_controller)
	else:
		optimization_stats.clear()


func bind_interaction_runtime(lighting_rig: Node, hero_cam: Camera3D) -> void:
	if interaction_manager != null and is_instance_valid(interaction_manager):
		interaction_manager.bind_runtime(lighting_rig, hero_cam)


func step_physics_animations(dt: float) -> void:
	if summit_builder != null and is_instance_valid(summit_builder):
		summit_builder.step_elevator(dt)
	if interaction_manager != null and is_instance_valid(interaction_manager):
		interaction_manager.step_physics(dt)


func update_animations(dt: float) -> void:
	if plaza_builder != null and is_instance_valid(plaza_builder):
		plaza_builder.update_animations(dt)
	if mid_cliff_builder != null and is_instance_valid(mid_cliff_builder):
		mid_cliff_builder.update_animations(dt)
	if harbor_lower_builder != null and is_instance_valid(harbor_lower_builder):
		harbor_lower_builder.update_animations(dt)
	if not (active_build_mode in _PLAYABLE_STEP_MODES) and summit_builder != null and is_instance_valid(summit_builder):
		summit_builder.step_elevator(dt)
	if interaction_manager != null and is_instance_valid(interaction_manager):
		interaction_manager.update_visual(dt)


func reset_windmill_for_capture(total_anim_frames: int, dt: float, target_z_deg: float = 44.0) -> void:
	if plaza_builder != null and is_instance_valid(plaza_builder):
		plaza_builder.reset_windmill_for_capture(total_anim_frames, dt, target_z_deg)


func set_exterior_only_visible(vis: bool) -> void:
	if plaza_builder != null and is_instance_valid(plaza_builder):
		plaza_builder.set_world_visible(vis)
	if mid_cliff_builder != null and is_instance_valid(mid_cliff_builder):
		mid_cliff_builder.set_world_visible(vis)
	if harbor_lower_builder != null and is_instance_valid(harbor_lower_builder):
		harbor_lower_builder.set_world_visible(vis)
	if summit_builder != null and is_instance_valid(summit_builder):
		summit_builder.visible = vis
	if interaction_manager != null and is_instance_valid(interaction_manager):
		interaction_manager.set_exterior_visible_state(vis)
	var batch_node := get_node_or_null("Stage3EMultiMeshBatches") as Node3D
	if batch_node != null:
		batch_node.visible = vis


func set_world_visible(vis: bool) -> void:
	set_exterior_only_visible(vis)
	if traversal_controller != null and is_instance_valid(traversal_controller):
		traversal_controller.visible = vis
	if interaction_manager != null and is_instance_valid(interaction_manager):
		interaction_manager.visible = vis


func set_horizon_for_preset(preset_name: String) -> void:
	if mid_cliff_builder != null and is_instance_valid(mid_cliff_builder):
		mid_cliff_builder.set_horizon_for_preset(preset_name)
	if harbor_lower_builder != null and is_instance_valid(harbor_lower_builder):
		harbor_lower_builder.set_horizon_for_preset(preset_name)


func get_asset_load_status() -> Dictionary:
	var out: Dictionary = {}
	if plaza_builder != null and is_instance_valid(plaza_builder):
		out.merge(plaza_builder.asset_load_status, true)
	if mid_cliff_builder != null and is_instance_valid(mid_cliff_builder):
		out.merge(mid_cliff_builder.asset_load_status, true)
	if harbor_lower_builder != null and is_instance_valid(harbor_lower_builder):
		out.merge(harbor_lower_builder.asset_load_status, true)
	if summit_builder != null and is_instance_valid(summit_builder):
		out.merge(summit_builder.asset_load_status, true)
	if traversal_controller != null and is_instance_valid(traversal_controller):
		out.merge(traversal_controller.asset_load_status, true)
	return out
