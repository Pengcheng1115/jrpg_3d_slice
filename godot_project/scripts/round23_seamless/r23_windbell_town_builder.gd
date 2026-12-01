extends Node3D
class_name R23WindbellTownBuilder

## Round 21 Stage C5 Master Town Builder
## Orchestrates all 5 tiers (+0m, +12m, +24m, +34m, +46m), 16 zero-scaled R21 buildings,
## 10 grounded stairs, 3 bridges, mechanical elevator, waterfall, waterwheel, giant windmill,
## collisions, playable party, NPCs, shops, doors, and top-down / floating audit hooks.

const H := preload("res://scripts/round23_seamless/r23_layout_helpers.gd")
const R23ExteriorStairsBuilderScript := preload("res://scripts/round23_seamless/r23_exterior_stairs_builder.gd")
const R23SeamlessBuildingsBuilderScript := preload("res://scripts/round23_seamless/r23_seamless_buildings_builder.gd")
const R23LockedDoorsBuilderScript := preload("res://scripts/round23_seamless/r23_locked_doors_builder.gd")
const R23UIStyleAHUDScript := preload("res://scripts/round23_seamless/r23_ui_style_a_hud.gd")

var spec: Dictionary = {}
var wall_footprints: Dictionary = {}
var support_registry: H.SupportRegistry = H.SupportRegistry.new()

var plaza_builder: R23PlazaAndHorizonBuilder = null
var mid_cliff_builder: R23MidCliffBuilder = null
var harbor_builder: R23HarborLowerBuilder = null
var links_builder: R23SummitAndLinksBuilder = null
var exterior_stairs_builder: R23ExteriorStairsBuilder = null
var seamless_buildings_builder: R23SeamlessBuildingsBuilder = null
var locked_doors_builder: R23LockedDoorsBuilder = null
var collision_builder: R23CollisionBuilder = null
var player_controller: R23PlayerTraversalController = null
var interaction_manager: R23TownInteractionManager = null
var ui_hud: R23UIStyleAHUD = null

var _lighting_rig: R23GoldenLightingRig = null
var _actors_root: Node3D = null
var _built: bool = false
var _play_mode_active: bool = false


func build_town(lighting_rig: R23GoldenLightingRig, spawn_tier: String = "+24m") -> void:
	_lighting_rig = lighting_rig
	H.clear_recorded_visual_boxes()
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()

	spec = H.load_layout_spec()
	wall_footprints = H.load_wall_footprints()
	support_registry.clear()

	plaza_builder = R23PlazaAndHorizonBuilder.new()
	plaza_builder.name = "R23PlazaAndHorizonBuilder"
	add_child(plaza_builder)

	mid_cliff_builder = R23MidCliffBuilder.new()
	mid_cliff_builder.name = "R23MidCliffBuilder"
	add_child(mid_cliff_builder)

	harbor_builder = R23HarborLowerBuilder.new()
	harbor_builder.name = "R23HarborLowerBuilder"
	add_child(harbor_builder)

	links_builder = R23SummitAndLinksBuilder.new()
	links_builder.name = "R23SummitAndLinksBuilder"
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

	exterior_stairs_builder = R23ExteriorStairsBuilderScript.new()
	exterior_stairs_builder.name = "R23ExteriorStairsBuilder"
	exterior_stairs_builder.build(self, spec, support_registry)

	seamless_buildings_builder = R23SeamlessBuildingsBuilderScript.new()
	seamless_buildings_builder.name = "R23SeamlessBuildingsBuilder"
	add_child(seamless_buildings_builder)
	seamless_buildings_builder.build(self, spec, support_registry, _lighting_rig)

	# Phase 3: Exact collisions (layer 1 walkable, 2 solid/wall_footprints, 32 guardrails, 64 water audit)
	collision_builder = R23CollisionBuilder.new()
	collision_builder.name = "R23CollisionBuilder"
	add_child(collision_builder)
	collision_builder.build_all_collisions(
		plaza_builder,
		mid_cliff_builder,
		harbor_builder,
		links_builder,
		wall_footprints
	)

	locked_doors_builder = R23LockedDoorsBuilderScript.new()
	locked_doors_builder.name = "R23LockedDoorsBuilder"
	add_child(locked_doors_builder)
	locked_doors_builder.build(spec, wall_footprints, get_all_building_records(), self)

	# Phase 4: Playable party & town interactions
	_actors_root = H.make_child("R21PlayableActorsAndUI", self)
	player_controller = R23PlayerTraversalController.new()
	player_controller.name = "R23PlayerTraversalController"
	_actors_root.add_child(player_controller)
	player_controller.setup(_actors_root, _lighting_rig, collision_builder, spawn_tier, support_registry)

	interaction_manager = R23TownInteractionManager.new()
	interaction_manager.name = "R23TownInteractionManager"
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
	interaction_manager.bind_seamless_buildings_builder(seamless_buildings_builder)
	interaction_manager.bind_locked_doors_builder(locked_doors_builder)

	ui_hud = R23UIStyleAHUDScript.new()
	ui_hud.name = "R23UIStyleAHUD"
	_actors_root.add_child(ui_hud)
	ui_hud.set_active_town_refs(player_controller, interaction_manager, links_builder, interaction_manager.shop_ui)
	if player_controller != null and player_controller.has_method("bind_ui_hud"):
		player_controller.bind_ui_hud(ui_hud)
	if interaction_manager != null and interaction_manager.has_method("bind_ui_hud"):
		interaction_manager.bind_ui_hud(ui_hud)
	ui_hud.set_hud_visible(_play_mode_active)

	links_builder.optimize_full_city(self)
	step_seamless_buildings(0.0)
	_built = true


func set_playable_active(enabled: bool) -> void:
	_play_mode_active = enabled
	if player_controller != null:
		player_controller.set_active(enabled)
	if ui_hud != null:
		var allow_hud := enabled and (player_controller == null or not player_controller.has_method("is_hud_visible") or player_controller.is_hud_visible())
		ui_hud.set_hud_visible(allow_hud)


func set_world_visible(vis: bool) -> void:
	for b in [plaza_builder, mid_cliff_builder, harbor_builder, links_builder, exterior_stairs_builder, seamless_buildings_builder, locked_doors_builder]:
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
	if seamless_buildings_builder != null:
		seamless_buildings_builder.set_world_visible(tier_key in ["+24m", "+34m", "+46m", "all"])
	if mid_cliff_builder != null:
		mid_cliff_builder.set_world_visible(tier_key in ["+12m", "+24m", "+34m", "+46m", "all"])
	if harbor_builder != null:
		harbor_builder.set_world_visible(true)
	if links_builder != null:
		links_builder.set_world_visible(true)


func step_seamless_buildings(dt: float) -> Dictionary:
	if seamless_buildings_builder == null or player_controller == null:
		return {}
	var s_state := seamless_buildings_builder.update_seamless_buildings(
		dt,
		player_controller.player_body,
		player_controller.companions,
		player_controller.player_cam
	)
	if player_controller.has_method("set_seamless_interior_state"):
		player_controller.set_seamless_interior_state(s_state)
	return s_state


func step_physics_animations(dt: float) -> void:
	if links_builder != null:
		links_builder.step_physics_animations(dt)
	step_seamless_buildings(dt)


func update_animations(dt: float) -> void:
	if plaza_builder != null:
		plaza_builder.update_animations(dt)
	if harbor_builder != null:
		harbor_builder.update_animations(dt)
	if seamless_buildings_builder != null and player_controller != null:
		seamless_buildings_builder.update_cutaway_for_camera(player_controller.player_cam)
	if interaction_manager != null:
		interaction_manager.update_npcs_and_prompts(dt, _play_mode_active)


func _physics_process(dt: float) -> void:
	if not _built:
		return
	if player_controller != null and "_manual_physics_only" in player_controller and bool(player_controller.get("_manual_physics_only")):
		return
	step_physics_animations(dt)


func _process(dt: float) -> void:
	if not _built:
		return
	update_animations(dt)


func get_all_audit_items() -> Array[Dictionary]:
	var merged: Array[Dictionary] = []
	for src in [plaza_builder, mid_cliff_builder, harbor_builder, links_builder, exterior_stairs_builder, seamless_buildings_builder, locked_doors_builder, interaction_manager]:
		if src != null and "audit_items" in src:
			for it in (src.audit_items as Array):
				merged.append(it as Dictionary)
	return merged


func get_all_building_records() -> Array[Dictionary]:
	var merged: Array[Dictionary] = []
	for src in [plaza_builder, mid_cliff_builder, harbor_builder, seamless_buildings_builder]:
		if src != null and "building_records" in src:
			for r in (src.building_records as Array):
				merged.append(r as Dictionary)
	return merged


func get_asset_load_status() -> Dictionary:
	var out: Dictionary = {}
	for src in [plaza_builder, mid_cliff_builder, harbor_builder, links_builder, seamless_buildings_builder]:
		if src != null and "asset_load_status" in src:
			out.merge(src.asset_load_status as Dictionary, true)
	return out


func get_windmill_blade_clearance() -> Dictionary:
	if links_builder == null:
		return {}
	return links_builder.compute_windmill_blade_min_clearance(Vector3(-0.8, 41.0, -31.8), -15.0, 10.6)
