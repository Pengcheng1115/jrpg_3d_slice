extends Node3D
class_name C4WindbellTownBuilder

## Round 21 Stage C4 Master Town Builder
## Orchestrates all 5 tiers (+0m, +12m, +24m, +34m, +46m), 16 zero-scaled R21 buildings,
## 10 grounded stairs, 3 bridges, mechanical elevator, waterfall, waterwheel, giant windmill,
## collisions, playable party, NPCs, shops, doors, and top-down / floating audit hooks.

const H := preload("res://scripts/round21_expanded/c4_layout_helpers.gd")

var spec: Dictionary = {}
var wall_footprints: Dictionary = {}
var support_registry: H.SupportRegistry = H.SupportRegistry.new()

var plaza_builder: C4PlazaAndHorizonBuilder = null
var mid_cliff_builder: C4MidCliffBuilder = null
var harbor_builder: C4HarborLowerBuilder = null
var links_builder: C4SummitAndLinksBuilder = null
var collision_builder: C4CollisionBuilder = null
var player_controller: C4PlayerTraversalController = null
var interaction_manager: C4TownInteractionManager = null

var _lighting_rig: C4GoldenLightingRig = null
var _actors_root: Node3D = null
var _built: bool = false
var _play_mode_active: bool = false


func build_town(lighting_rig: C4GoldenLightingRig, spawn_tier: String = "+24m") -> void:
	_lighting_rig = lighting_rig
	H.clear_recorded_visual_boxes()
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()

	spec = H.load_layout_spec()
	wall_footprints = H.load_wall_footprints()
	support_registry.clear()

	plaza_builder = C4PlazaAndHorizonBuilder.new()
	plaza_builder.name = "C4PlazaAndHorizonBuilder"
	add_child(plaza_builder)

	mid_cliff_builder = C4MidCliffBuilder.new()
	mid_cliff_builder.name = "C4MidCliffBuilder"
	add_child(mid_cliff_builder)

	harbor_builder = C4HarborLowerBuilder.new()
	harbor_builder.name = "C4HarborLowerBuilder"
	add_child(harbor_builder)

	links_builder = C4SummitAndLinksBuilder.new()
	links_builder.name = "C4SummitAndLinksBuilder"
	add_child(links_builder)

	# Phase 1: Register all terrain, massifs, 5-tier decks, bridges, stairs & elevator into SupportRegistry
	plaza_builder.build_terrain_and_decks(spec, support_registry)
	mid_cliff_builder.build_terrain_and_decks(spec, support_registry)
	harbor_builder.build_terrain_and_decks(spec, support_registry)
	links_builder.build_terrain_and_decks(spec, support_registry)

	# Phase 2: Place all 16 scale=Vector3.ONE buildings + auto plinth/stilt grounding + props & props
	plaza_builder.populate_buildings_and_props()
	mid_cliff_builder.populate_buildings_and_props()
	harbor_builder.populate_buildings_and_props()
	links_builder.populate_buildings_and_props()

	# Phase 3: Exact collisions (layer 1 walkable, 2 solid/wall_footprints, 32 guardrails, 64 water audit)
	collision_builder = C4CollisionBuilder.new()
	collision_builder.name = "C4CollisionBuilder"
	add_child(collision_builder)
	collision_builder.build_all_collisions(
		plaza_builder,
		mid_cliff_builder,
		harbor_builder,
		links_builder,
		wall_footprints
	)

	# Phase 4: Playable party & town interactions
	_actors_root = H.make_child("R21PlayableActorsAndUI", self)
	player_controller = C4PlayerTraversalController.new()
	player_controller.name = "C4PlayerTraversalController"
	_actors_root.add_child(player_controller)
	player_controller.setup(_actors_root, _lighting_rig, collision_builder, spawn_tier)

	interaction_manager = C4TownInteractionManager.new()
	interaction_manager.name = "C4TownInteractionManager"
	_actors_root.add_child(interaction_manager)
	interaction_manager.setup(
		spec,
		support_registry,
		_actors_root,
		self,
		_lighting_rig,
		player_controller,
		links_builder
	)

	links_builder.optimize_full_city(self)
	_built = true


func set_playable_active(enabled: bool) -> void:
	_play_mode_active = enabled
	if player_controller != null:
		player_controller.set_active(enabled)


func set_world_visible(vis: bool) -> void:
	for b in [plaza_builder, mid_cliff_builder, harbor_builder, links_builder]:
		if b != null and b.has_method("set_world_visible"):
			b.call("set_world_visible", vis)


func set_exterior_only_visible(exterior_only: bool) -> void:
	if _actors_root != null:
		for ch in _actors_root.get_children():
			if ch is Node3D and ch.name.begins_with("NPC_"):
				(ch as Node3D).visible = not exterior_only
	if player_controller != null and player_controller.player_body != null:
		player_controller.player_body.visible = not exterior_only
	for c in (player_controller.companions if player_controller != null else []):
		var cb := c.get("body", null) as Node3D
		if cb != null:
			cb.visible = not exterior_only


func set_topdown_slice_visibility(tier_key: String) -> void:
	## Optional visibility isolation for strict top-down orthographic inspection of lower tiers
	## so overhanging +24m/+34m cliff decks don't occlude 0m and +12m floor plans.
	if plaza_builder != null:
		plaza_builder.set_world_visible(tier_key in ["+24m", "+34m", "+46m", "all"])
	if mid_cliff_builder != null:
		mid_cliff_builder.set_world_visible(tier_key in ["+12m", "+24m", "+34m", "+46m", "all"])
	if harbor_builder != null:
		harbor_builder.set_world_visible(true)
	if links_builder != null:
		links_builder.set_world_visible(true)


func step_physics_animations(dt: float) -> void:
	if links_builder != null:
		links_builder.step_physics_animations(dt)


func update_animations(dt: float) -> void:
	if plaza_builder != null:
		plaza_builder.update_animations(dt)
	if harbor_builder != null:
		harbor_builder.update_animations(dt)
	if interaction_manager != null:
		interaction_manager.update_npcs_and_prompts(dt, _play_mode_active)


func _physics_process(dt: float) -> void:
	if not _built:
		return
	step_physics_animations(dt)


func _process(dt: float) -> void:
	if not _built:
		return
	update_animations(dt)


func get_all_audit_items() -> Array[Dictionary]:
	var merged: Array[Dictionary] = []
	for src in [plaza_builder, mid_cliff_builder, harbor_builder, links_builder, interaction_manager]:
		if src != null and "audit_items" in src:
			for it in (src.audit_items as Array):
				merged.append(it as Dictionary)
	return merged


func get_all_building_records() -> Array[Dictionary]:
	var merged: Array[Dictionary] = []
	for src in [plaza_builder, mid_cliff_builder, harbor_builder]:
		if src != null and "building_records" in src:
			for r in (src.building_records as Array):
				merged.append(r as Dictionary)
	return merged


func get_asset_load_status() -> Dictionary:
	var out: Dictionary = {}
	for src in [plaza_builder, mid_cliff_builder, harbor_builder, links_builder]:
		if src != null and "asset_load_status" in src:
			out.merge(src.asset_load_status as Dictionary, true)
	return out


func get_windmill_blade_clearance() -> Dictionary:
	if links_builder == null:
		return {}
	return links_builder.compute_windmill_blade_min_clearance(Vector3(-0.8, 41.0, -31.8), -15.0, 10.6)
