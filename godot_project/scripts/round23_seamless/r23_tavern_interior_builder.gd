extends Node3D
class_name R23TavernInteriorBuilder

## Round 22 Task 3.1: Fine Two-Story Morningwind Tavern & Inn Interior
## Aligned strictly to tavern_1f_concept.png and tavern_2f_concept.png:
##   - 1F Hall (y_base = 0.0, X in [-5.8, +5.8], Z in [-5.4, +5.4]):
##       Flagstone floor, walnut cutaway trim, fireplace + iron cauldron, 2 banquet tables on red-gold Persian rug,
##       bar counter + 3 barstools + tall bottle shelf + 3-tier barrel rack, 8-candle chandelier,
##       leaded diamond-mullion windows with warm sunbeam shafts, 1.70m open-baluster oak stair -> 2F.
##   - 2F Attic Guestrooms & Gallery (y_base = 3.60):
##       Stairwell cutout X in [3.3, 5.8], Z in [-2.6, +4.4], turned-baluster overlook gallery,
##       2 independent guestrooms (NW & SW) with open archways, beds, desks, wardrobes/chests, rugs,
##       exposed roof trusses & 2 West dormers with golden skylight beams, NE landing planters & lantern.
##   - Interface compatible with VoxelInteriorBuilder.build_interior("tavern_inn", lighting_rig, origin).

const H := preload("res://scripts/round23_seamless/r23_layout_helpers.gd")
const VoxelTownBuilderScript := preload("res://scripts/voxel_r11/voxel_town_builder.gd")

const TAVERN_VOX_DIR := "res://assets/round22_polish/tavern_vox"
const VILLAGER_CHIBI_DIR := "res://assets/round20_stage25/villagers_chibi"

const ROOM_HALF_W := 5.80
const ROOM_HALF_D := 5.40
const FLOOR_2F_Y := 3.60
const WALL_THICK := 0.36
const BORDER_THICK := 0.42

const COL_WALNUT := Color("#4A2E1B")
const COL_WALNUT_DARK := Color("#362012")
const COL_OAK_DARK := Color("#4A2C18")
const COL_OAK_WAINSCOT := Color("#7A4E2D")
const COL_OAK_MID := Color("#9C6B3B")
const COL_OAK_WARM := Color("#B5804B")
const COL_PLASTER := Color("#E5D7B8")
const COL_PLASTER_SHADE := Color("#D5C5A3")
const COL_STONE_QUOIN := Color("#8C857B")
const COL_STONE_MORTAR := Color("#5A5B5F")
const COL_RUG_RED := Color("#8B1E1E")
const COL_RUG_GOLD := Color("#D4A84F")
const COL_RUG_BLUE := Color("#2F4E73")
const COL_RUG_SAGE := Color("#3A6B52")
const COL_BRASS := Color("#D8A642")
const COL_IRON := Color("#2E3238")

const TAVERN_PROP_FILES := {
	"r22_tav_bar_counter": "res://assets/round22_polish/tavern_vox/r22_tav_bar_counter_vox.glb",
	"r22_tav_barrel_rack": "res://assets/round22_polish/tavern_vox/r22_tav_barrel_rack_vox.glb",
	"r22_tav_banquet_table": "res://assets/round22_polish/tavern_vox/r22_tav_banquet_table_vox.glb",
	"r22_tav_fireplace": "res://assets/round22_polish/tavern_vox/r22_tav_fireplace_vox.glb",
	"r22_tav_bottle_shelf": "res://assets/round22_polish/tavern_vox/r22_tav_bottle_shelf_vox.glb",
	"r22_tav_guest_bed": "res://assets/round22_polish/tavern_vox/r22_tav_guest_bed_vox.glb",
	"r22_tav_nightstand_desk": "res://assets/round22_polish/tavern_vox/r22_tav_nightstand_desk_vox.glb",
	"r22_tav_wardrobe_chest": "res://assets/round22_polish/tavern_vox/r22_tav_wardrobe_chest_vox.glb",
}

var _built_nodes: Array[Node] = []
var _last_meta: Dictionary = {}
var _prop_load_status: Dictionary = {}
var _floor_layers: Array[Dictionary] = []
var _cutaway_walls: Array[Dictionary] = []
var _service_points: Array[Dictionary] = []
var _indoor_npcs: Array[Dictionary] = []
var _stairs_test_specs: Array[Dictionary] = []
var _concept_cameras: Dictionary = {}

var _floor_1f_root: Node3D = null
var _floor_2f_root: Node3D = null
var _floor_2f_upper_root: Node3D = null
var _floor_2f_roof_root: Node3D = null
var _stairwell_1f_enclosure_root: Node3D = null
var _showcase_floor_mode: String = ""
var _proc_mat: Material = null
var _glass_mat: StandardMaterial3D = null
var _beam_mat: StandardMaterial3D = null
var _ember_mat: StandardMaterial3D = null
var _brass_mat: StandardMaterial3D = null


func clear_interior() -> void:
	for bn in _built_nodes:
		if is_instance_valid(bn):
			if bn.get_parent() != null:
				bn.get_parent().remove_child(bn)
			bn.queue_free()
	_built_nodes.clear()
	for ch in get_children():
		remove_child(ch)
		ch.queue_free()

	_floor_layers.clear()
	_cutaway_walls.clear()
	_service_points.clear()
	_indoor_npcs.clear()
	_stairs_test_specs.clear()
	_concept_cameras.clear()
	_prop_load_status.clear()
	_last_meta.clear()

	_floor_1f_root = null
	_floor_2f_root = null
	_floor_2f_upper_root = null
	_floor_2f_roof_root = null
	_stairwell_1f_enclosure_root = null
	_showcase_floor_mode = ""


func get_last_meta() -> Dictionary:
	return _last_meta.duplicate(true)


func get_prop_load_status() -> Dictionary:
	return _prop_load_status.duplicate(true)


func get_stairs_test_specs() -> Array[Dictionary]:
	return _stairs_test_specs.duplicate(true)


func get_concept_cameras() -> Dictionary:
	return _concept_cameras.duplicate(true)


func set_showcase_floor_mode(mode: String) -> void:
	_showcase_floor_mode = mode
	if mode == "1F" or mode == "1F_cutaway":
		update_floor_slicing(0.0)
	elif mode == "2F" or mode == "2F_cutaway":
		update_floor_slicing(FLOOR_2F_Y)


func update_floor_slicing(rel_y: float) -> void:
	# Keep 1F visible at all times so 2F overlook gallery looks down into the warm 1F hall.
	if _floor_1f_root != null and is_instance_valid(_floor_1f_root):
		_floor_1f_root.visible = true
	var is_1f_cutaway := (_showcase_floor_mode == "1F" or _showcase_floor_mode == "1F_cutaway")
	var is_2f_cutaway := (_showcase_floor_mode == "2F" or _showcase_floor_mode == "2F_cutaway")
	var show_2f := true if is_2f_cutaway else (false if is_1f_cutaway else (rel_y >= 1.90))
	if _floor_2f_root != null and is_instance_valid(_floor_2f_root):
		_floor_2f_root.visible = not is_1f_cutaway
	if _floor_2f_upper_root != null and is_instance_valid(_floor_2f_upper_root):
		_floor_2f_upper_root.visible = show_2f
	if _floor_2f_roof_root != null and is_instance_valid(_floor_2f_roof_root):
		_floor_2f_roof_root.visible = show_2f
	if _stairwell_1f_enclosure_root != null and is_instance_valid(_stairwell_1f_enclosure_root):
		_stairwell_1f_enclosure_root.visible = (not is_1f_cutaway and not show_2f)


func update_cutaway_for_camera(cam_pos_world: Vector3, focus_pos_world: Vector3) -> void:
	var cam_xz := Vector2(cam_pos_world.x - focus_pos_world.x, cam_pos_world.z - focus_pos_world.z)
	if cam_xz.length_squared() < 0.0001:
		return
	cam_xz = cam_xz.normalized()
	for cw in _cutaway_walls:
		var node: Variant = cw.get("node", null)
		if node is Node3D and is_instance_valid(node):
			var out_dir: Vector2 = cw.get("outward_dir", Vector2.ZERO) as Vector2
			if out_dir.length_squared() > 0.001:
				out_dir = out_dir.normalized()
			(node as Node3D).visible = (out_dir.dot(cam_xz) <= 0.22)
	# Auto-hide 2F floor ceiling when an elevated 1F isometric cutaway camera looks down into 1F
	if _showcase_floor_mode.is_empty() and _floor_2f_root != null and is_instance_valid(_floor_2f_root):
		var showing_2f_upper := (_floor_2f_upper_root != null and is_instance_valid(_floor_2f_upper_root) and _floor_2f_upper_root.visible)
		if not showing_2f_upper:
			_floor_2f_root.visible = ((cam_pos_world.y - focus_pos_world.y) <= 4.20)


func build_interior(
	room_id: String = "tavern_inn",
	parent_or_env: Node = null,
	stage_origin: Vector3 = Vector3(0.0, -80.0, 0.0)
) -> Dictionary:
	clear_interior()
	if room_id != "tavern_inn" and room_id != "tavern_inn_r22":
		push_warning("[R23TavernInteriorBuilder] Unsupported room_id '%s' (expected 'tavern_inn')" % room_id)
		return {}

	var env_rig: Node = null
	var target_root: Node3D = self
	var resolved_origin := stage_origin

	if parent_or_env != null:
		if parent_or_env.has_method("attach_interior_warm_light"):
			env_rig = parent_or_env
			target_root = self
		elif parent_or_env is Node3D:
			var p3 := parent_or_env as Node3D
			target_root = self if (p3 == self or p3 == get_parent()) else p3
			if p3.is_inside_tree():
				resolved_origin = p3.global_position
			elif p3.position != Vector3.ZERO:
				resolved_origin = p3.position
			elif is_inside_tree():
				resolved_origin = global_position
			else:
				resolved_origin = Vector3.ZERO

	_init_materials()

	_floor_1f_root = Node3D.new()
	_floor_1f_root.name = "Floor_1F"
	_attach_built(target_root, _floor_1f_root)

	_floor_2f_root = Node3D.new()
	_floor_2f_root.name = "Floor_2F"
	_attach_built(target_root, _floor_2f_root)

	_build_1f_hall(resolved_origin, env_rig)
	_build_2f_attic(resolved_origin)
	_setup_stairs_and_camera_contracts(resolved_origin)

	var spawn_local := Vector3(-0.80, 0.0, 3.60)
	var exit_local := Vector3(-0.80, 0.0, 4.70)
	var cam_focus_local := Vector3(0.0, 1.50, 0.0)
	var rec_cam_dist := 12.5

	var zone_targets: Array[Dictionary] = [
		{"zone_label": "1F 酒馆正厅与壁炉吧台", "floor_label": "1F 酒馆正厅", "pos_local": Vector3(-0.60, 0.0, -1.55), "pos_world": resolved_origin + Vector3(-0.60, 0.0, -1.55)},
		{"zone_label": "2F 旅馆客房与挑台走廊", "floor_label": "2F 旅馆客房", "pos_local": Vector3(2.40, FLOOR_2F_Y, -2.60), "pos_world": resolved_origin + Vector3(2.40, FLOOR_2F_Y, -2.60)},
	]

	var explore_local: Array[Vector3] = [
		spawn_local,
		Vector3(-0.60, 0.0, -1.55),
		Vector3(-3.40, 0.0, 0.40),
		Vector3(2.40, 0.0, 3.80),
		Vector3(4.30, 0.0, 3.40),
		Vector3(4.30, FLOOR_2F_Y, -2.60),
		Vector3(2.20, FLOOR_2F_Y, -2.40),
		Vector3(-2.40, FLOOR_2F_Y, -2.40),
		Vector3(2.20, FLOOR_2F_Y, 2.40),
		Vector3(-2.40, FLOOR_2F_Y, 2.40),
	]
	var explore_world: Array[Vector3] = []
	for wp in explore_local:
		explore_world.append(resolved_origin + wp)

	var stair_wps: Array[Vector3] = (_stairs_test_specs[0]["climb_waypoints_local"] as Array).duplicate()
	var stair_wps_world: Array[Vector3] = (_stairs_test_specs[0]["climb_waypoints_world"] as Array).duplicate()

	var env_cfg := {
		"use_warm_mist_backdrop": true,
		"bg_color": Color("#9C9183"),
		"use_sky_windows": false,
		"ambient_color": Color("#ABA092"),
		"ambient_energy": 0.44,
		"key_color": Color("#FFE0B5"),
		"key_energy": 0.54,
	}

	_last_meta = {
		"id": "tavern_inn",
		"interior_id": "tavern_inn",
		"title": "晨风酒馆与旅馆",
		"display_name": "晨风酒馆与旅馆",
		"archetype": "two_story_tavern_inn_r22",
		"size": Vector2(ROOM_HALF_W * 2.0, ROOM_HALF_D * 2.0),
		"wall_h": 7.40,
		"ceiling_height_m": 7.40,
		"use_sky_windows": false,
		"use_warm_mist_backdrop": true,
		"bg_color": Color("#9C9183"),
		"floor_sfx": "stone_oak",
		"env_cfg": env_cfg,
		"spawn_local_pos": spawn_local,
		"spawn_world_pos": resolved_origin + spawn_local,
		"spawn_yaw_rad": PI,
		"exit_local_pos": exit_local,
		"exit_world_pos": resolved_origin + exit_local,
		"cam_focus_local": cam_focus_local,
		"cam_focus_world": resolved_origin + cam_focus_local,
		"cam_distance": rec_cam_dist,
		"recommended_cam_dist": rec_cam_dist,
		"floor_layers": _floor_layers.duplicate(),
		"cutaway_walls": _cutaway_walls.duplicate(),
		"indoor_npcs": _indoor_npcs.duplicate(),
		"service_points": _service_points.duplicate(),
		"stairs_test_specs": _stairs_test_specs.duplicate(true),
		"concept_cameras": _concept_cameras.duplicate(true),
		"prop_load_status": _prop_load_status.duplicate(true),
		"zone_targets": zone_targets,
		"floor_targets": zone_targets.duplicate(true),
		"explore_waypoints": explore_local,
		"explore_waypoints_world": explore_world,
		"stair_climb_waypoints": stair_wps,
		"stair_climb_waypoints_world": stair_wps_world,
		"upper_floor_y": FLOOR_2F_Y,
		"has_upper_floor": true,
		"has_stairs": true,
	}
	update_floor_slicing(0.0)
	return _last_meta


func _attach_built(target_root: Node3D, node: Node) -> void:
	target_root.add_child(node)
	_built_nodes.append(node)


func _init_materials() -> void:
	_proc_mat = VoxelTownBuilderScript.get_shared_procedural_vc_material()

	_glass_mat = StandardMaterial3D.new()
	_glass_mat.albedo_color = Color("#F5DFAD")
	_glass_mat.emission_enabled = true
	_glass_mat.emission = Color("#E8BA62")
	_glass_mat.emission_energy_multiplier = 0.65
	_glass_mat.roughness = 0.36

	_beam_mat = StandardMaterial3D.new()
	_beam_mat.albedo_color = Color(1.0, 0.80, 0.38, 0.0)
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beam_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_beam_mat.no_depth_test = false

	_ember_mat = StandardMaterial3D.new()
	_ember_mat.vertex_color_use_as_albedo = true
	_ember_mat.vertex_color_is_srgb = false
	_ember_mat.emission_enabled = true
	_ember_mat.emission = Color("#FFAA38")
	_ember_mat.emission_energy_multiplier = 2.25
	_ember_mat.roughness = 0.32

	_brass_mat = StandardMaterial3D.new()
	_brass_mat.vertex_color_use_as_albedo = true
	_brass_mat.vertex_color_is_srgb = false
	_brass_mat.metallic = 0.72
	_brass_mat.roughness = 0.28
	_brass_mat.emission_enabled = true
	_brass_mat.emission = Color("#8C6422")
	_brass_mat.emission_energy_multiplier = 0.14


# ---------------------------------------------------------------------------
# 1F: Tavern Main Hall (y_base = 0.0)
# ---------------------------------------------------------------------------
func _build_1f_hall(resolved_origin: Vector3, env_rig: Node) -> void:
	var walk_1f := StaticBody3D.new()
	walk_1f.name = "Walkable_1F"
	_floor_1f_root.add_child(walk_1f)

	var solid_1f := StaticBody3D.new()
	solid_1f.name = "SolidWalls_1F"
	_floor_1f_root.add_child(solid_1f)

	var walk_stairs := StaticBody3D.new()
	walk_stairs.name = "Walkable_Stairs_1F2F"
	_floor_1f_root.add_child(walk_stairs)

	var stair_rails := StaticBody3D.new()
	stair_rails.name = "StairRails_1F2F"
	_floor_1f_root.add_child(stair_rails)

	var st_arch := _begin_st()
	var st_ember := _begin_st()
	var st_brass := _begin_st()
	var st_glass := _begin_st()
	var st_beams := _begin_st()

	# 1. Cold Neutral Grey Flagstone Floor (zero coplanar Z-fighting) + Dark Walnut Section Border
	_build_flagstone_floor_1f(st_arch, walk_1f)
	_build_section_border(st_arch, -ROOM_HALF_W, ROOM_HALF_W, -ROOM_HALF_D, ROOM_HALF_D, 0.0, BORDER_THICK, COL_WALNUT, COL_WALNUT_DARK)

	# Doorway welcome mat at exit_local_pos = (-0.8, 0.0, 4.7)
	_build_framed_rug(st_arch, Vector2(-0.80, 4.72), Vector2(1.72, 0.86), 0.0, Color("#613B22"), COL_RUG_GOLD)
	# Red-Gold Persian Carpet under banquet tables
	_build_framed_rug(st_arch, Vector2(-1.80, 0.90), Vector2(4.70, 5.10), 0.0, COL_RUG_RED, COL_RUG_GOLD)

	# 2. Permanent West (-X) and North (-Z) Full Facades (1.0m warm wainscot + stone quoins + plaster + timber frame)
	_build_west_wall_1f(st_arch, st_glass, st_beams, solid_1f)
	_build_north_wall_1f(st_arch, st_glass, st_beams, solid_1f)

	# 3. South (+Z) & East (+X) Cutaway Walls + Framing Half-Height Stubs + Doorway
	_build_south_and_east_cutaway_1f(st_arch, st_glass, st_beams, solid_1f)

	# 4. Exposed 1F Ceiling Beams & Stairwell 1F-POV Upper Enclosure (parented to _floor_2f_root so 1F cutaway hides cleanly!)
	var st_1f_ceil := _begin_st()
	_build_1f_ceiling_beams_and_cornice(st_1f_ceil)
	_commit_st(st_1f_ceil, "CeilingBeams_1F", _floor_2f_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	_build_1f_stairwell_enclosure()

	# 5. Route A 8-Candle Wrought-Iron & Brass Chandelier (Y=3.20m -> ring at Y=2.48m)
	_build_chandelier(st_arch, st_brass, st_ember, Vector3(-1.00, 3.20, -1.30))

	# 6. Route A Black Cast-Iron Stew Pot & Hearth Glowing Logs (West Fireplace side)
	_build_hearth_fire_and_cauldron(st_arch, st_ember, _floor_1f_root, solid_1f)

	# 7. Route A 3 Round Wooden Barstools in front of bar counter & Brass Counter Mug/Keg Accents
	_build_barstools(st_arch, solid_1f, Vector3(-0.60, 0.0, -2.02))
	_emit_box(st_brass, Vector3(0.14, 0.18, 0.14), Vector3(0.45, 1.07, -2.65), Vector3.ZERO, Color("#C99A3B"))
	_emit_box(st_brass, Vector3(0.12, 0.16, 0.12), Vector3(-1.35, 1.06, -2.62), Vector3.ZERO, Color("#C99A3B"))
	_build_wall_sconce(st_arch, st_glass, Vector3(-2.10, 2.05, -5.24), 0.0)
	_build_wall_sconce(st_arch, st_glass, Vector3(0.95, 2.05, -5.24), 0.0)

	# 8. Open-Baluster Oak Staircase (X=+4.30, Z=+3.40 -> -2.60, Y=0.0 -> 3.60, W=1.70m)
	_build_tavern_1f_2f_staircase(st_arch, walk_stairs, stair_rails)

	_commit_st(st_arch, "Tavern1F_Architecture", _floor_1f_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	_commit_st(st_brass, "Tavern1F_BrassChandelier", _floor_1f_root, _brass_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	_commit_st(st_ember, "Tavern1F_EmbersAndCandles", _floor_1f_root, _ember_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)
	_commit_st(st_glass, "Tavern1F_WarmWindowGlass", _floor_1f_root, _glass_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)
	_commit_st(st_beams, "Tavern1F_WindowSunbeams", _floor_1f_root, _beam_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)

	# 9. 1F Route B Furniture (5 assets placed via exact path, scale=1, AABB grounded min_y==0.0)
	var furn_1f := Node3D.new()
	furn_1f.name = "Furniture_1F"
	_floor_1f_root.add_child(furn_1f)

	_place_route_b_prop("r22_tav_fireplace", "Tav1F_Fireplace", Vector3(-4.90, 0.0, 0.0), 90.0, furn_1f, solid_1f, Vector3(0.98, 2.50, 1.92))
	_place_route_b_prop("r22_tav_banquet_table", "Tav1F_BanquetTable_N", Vector3(-2.00, 0.0, -0.40), 0.0, furn_1f, solid_1f, Vector3(2.12, 0.90, 1.50))
	_place_route_b_prop("r22_tav_banquet_table", "Tav1F_BanquetTable_S", Vector3(-1.60, 0.0, 2.20), 0.0, furn_1f, solid_1f, Vector3(2.12, 0.90, 1.50))
	_place_route_b_prop("r22_tav_bar_counter", "Tav1F_BarCounter", Vector3(-0.60, 0.0, -2.80), 0.0, furn_1f, solid_1f, Vector3(3.12, 1.15, 1.04))
	_place_route_b_prop("r22_tav_bottle_shelf", "Tav1F_BottleShelf", Vector3(-0.60, 0.0, -4.75), 0.0, furn_1f, solid_1f, Vector3(2.36, 2.35, 0.72))
	_place_route_b_prop("r22_tav_barrel_rack", "Tav1F_BarrelRack", Vector3(-4.20, 0.0, -4.10), 14.0, furn_1f, solid_1f, Vector3(2.12, 1.75, 0.92))

	# 10. 1F Calibrated Warm Lighting (cozy localized firelight + bright golden chandelier, zero orange wash blotches)
	var lights_1f := Node3D.new()
	lights_1f.name = "Lights_1F"
	_floor_1f_root.add_child(lights_1f)
	_add_omni(lights_1f, "TavernHearth1F", Vector3(-4.15, 1.25, 0.15), Color("#FF9E44"), 2.15, 5.6, 1.65)
	_add_omni(lights_1f, "TavernChandelier1F", Vector3(-1.00, 2.38, -1.30), Color("#FFE0A6"), 2.45, 9.6, 1.40)
	_add_omni(lights_1f, "TavernBarWarm1F", Vector3(-0.60, 2.15, -3.50), Color("#FFDCA0"), 1.05, 5.2, 1.50)
	_add_omni(lights_1f, "TavernWindowWarm1F", Vector3(-4.35, 1.75, 2.60), Color("#FFE2AE"), 1.15, 6.2, 1.65)
	if env_rig != null and env_rig.has_method("attach_interior_hearth_fire"):
		env_rig.call("attach_interior_hearth_fire", resolved_origin + Vector3(-4.45, 0.55, 0.0), "TavernHearthPulse1F", Color("#FF8C36"), 0.70, 3.8)

	# 11. 1F Chibi Indoor NPCs (Innkeeper Margery & Bard Puck)
	var npcs_1f := Node3D.new()
	npcs_1f.name = "NPCs_1F"
	_floor_1f_root.add_child(npcs_1f)
	var npc_nodes_1f: Array[Node3D] = []
	var margery := _spawn_chibi_npc(
		"tavern_innkeeper", "酒馆老板娘玛格丽",
		"villager_04_woman_rose.glb", "res://assets/voxel_r11/chars_vox/npc_villager_f_vox.glb",
		Vector3(1.55, 0.0, -2.75), -24.0, 1.44,
		"欢迎来到晨风酒馆！壁炉刚添了干栎木，吧台热麦酒和二楼暖床都备好啦。",
		"1F", 0.0, npcs_1f, resolved_origin
	)
	if margery != null:
		npc_nodes_1f.append(margery)

	var puck := _spawn_chibi_npc(
		"tavern_bard", "吟游诗人帕克",
		"villager_06_kid.glb", "res://assets/voxel_r11/chars_vox/npc_bard_child_vox.glb",
		Vector3(-3.85, 0.0, 2.75), 62.0, 1.24,
		"听这壁炉柴火噼啪作响，正是吟唱《风铃海港谣》的好时节呢！",
		"1F", 0.0, npcs_1f, resolved_origin
	)
	if puck != null:
		npc_nodes_1f.append(puck)

	_service_points.append({
		"id": "svc_tavern_inn_1f",
		"service_type": "inn_service",
		"label": "[E] 酒馆食宿与休息",
		"floor_id": "1F",
		"pos": Vector3(-0.60, 0.0, -1.55),
		"world_pos": resolved_origin + Vector3(-0.60, 0.0, -1.55),
		"radius": 2.35,
	})

	_floor_layers.append({
		"floor_id": "1F",
		"label": "1F 酒馆正厅",
		"y_base": 0.0,
		"y_min": -0.50,
		"y_max": 3.55,
		"switch_rel_y": 0.0,
		"visual_root": _floor_1f_root,
		"npc_nodes": npc_nodes_1f,
	})


func _build_flagstone_floor_1f(st: SurfaceTool, walk_1f: StaticBody3D) -> void:
	var stone_cols: Array[Color] = [
		Color("#6E7175"), Color("#7B7E82"), Color("#8A8B88"), Color("#74777B"), Color("#828481")
	]
	var nx := 12
	var nz := 11
	var tile_w := (ROOM_HALF_W * 2.0) / float(nx)
	var tile_d := (ROOM_HALF_D * 2.0) / float(nz)
	# Solid subfloor under flagstone tiles
	_emit_box(st, Vector3(ROOM_HALF_W * 2.0, 0.32, ROOM_HALF_D * 2.0), Vector3(0.0, -0.26, 0.0), Vector3.ZERO, COL_STONE_MORTAR)
	for ix in range(nx):
		for iz in range(nz):
			var cx := -ROOM_HALF_W + (float(ix) + 0.5) * tile_w
			var cz := -ROOM_HALF_D + (float(iz) + 0.5) * tile_d
			var c_idx := (ix * 7 + iz * 11) % stone_cols.size()
			# Slight 0.004m mortar gap between flagstones; top face flush at Y = 0.0
			_emit_box(st, Vector3(tile_w - 0.02, 0.10, tile_d - 0.02), Vector3(cx, -0.05, cz), Vector3.ZERO, stone_cols[c_idx])
	_add_col_box(walk_1f, Vector3(ROOM_HALF_W * 2.0, 0.44, ROOM_HALF_D * 2.0), Vector3(0.0, -0.22, 0.0))


func _build_west_wall_1f(st_arch: SurfaceTool, st_glass: SurfaceTool, st_beams: SurfaceTool, solid_1f: StaticBody3D) -> void:
	var wx := -ROOM_HALF_W - WALL_THICK * 0.5
	var len_z := ROOM_HALF_D * 2.0
	var top_1f := FLOOR_2F_Y - 0.04
	var win_zs: Array[float] = [-2.35, 2.55, 4.25]
	var win_w := 1.04
	var win_y0 := 1.18
	var win_y1 := 2.48
	_build_segmented_wall_x(st_arch, st_glass, wx, -ROOM_HALF_D, ROOM_HALF_D, 0.0, top_1f, 1.00, 1.0, win_zs, win_w, win_y0, win_y1, true)
	_add_col_box(solid_1f, Vector3(WALL_THICK, FLOOR_2F_Y, len_z + WALL_THICK * 2.0), Vector3(wx, FLOOR_2F_Y * 0.5, 0.0))

	# Stone corner piers (NW & SW)
	_emit_box(st_arch, Vector3(0.46, top_1f, 0.46), Vector3(-ROOM_HALF_W - 0.18, top_1f * 0.5, -ROOM_HALF_D - 0.18), Vector3.ZERO, COL_STONE_QUOIN)
	_emit_box(st_arch, Vector3(0.46, top_1f, 0.46), Vector3(-ROOM_HALF_W - 0.18, top_1f * 0.5, ROOM_HALF_D + 0.18), Vector3.ZERO, COL_STONE_QUOIN)

	# Wall sconces (removed blocky volumetric beam meshes -> clean OmniLight warmth)
	_build_wall_sconce(st_arch, st_glass, Vector3(-ROOM_HALF_W + 0.16, 2.25, -1.30), 90.0)
	_build_wall_sconce(st_arch, st_glass, Vector3(-ROOM_HALF_W + 0.16, 2.25, 1.30), 90.0)


func _build_north_wall_1f(st_arch: SurfaceTool, st_glass: SurfaceTool, _st_beams: SurfaceTool, solid_1f: StaticBody3D) -> void:
	var nz := -ROOM_HALF_D - WALL_THICK * 0.5
	var len_x := ROOM_HALF_W * 2.0
	var top_1f := FLOOR_2F_Y - 0.04
	# North wall east end stair landing window at X = +4.35
	var win_xs: Array[float] = [4.35]
	_build_segmented_wall_z(st_arch, st_glass, nz, -ROOM_HALF_W, ROOM_HALF_W, 0.0, top_1f, 1.00, 1.0, win_xs, 1.10, 1.85, 3.05, true)
	_add_col_box(solid_1f, Vector3(len_x + WALL_THICK * 2.0, FLOOR_2F_Y, WALL_THICK), Vector3(0.0, FLOOR_2F_Y * 0.5, nz))
	_emit_box(st_arch, Vector3(0.46, top_1f, 0.46), Vector3(ROOM_HALF_W + 0.18, top_1f * 0.5, -ROOM_HALF_D - 0.18), Vector3.ZERO, COL_STONE_QUOIN)
	_build_wall_sconce(st_arch, st_glass, Vector3(2.75, 2.25, -ROOM_HALF_D + 0.16), 0.0)


func _build_south_and_east_cutaway_1f(st_arch: SurfaceTool, st_glass: SurfaceTool, _st_beams: SurfaceTool, solid_1f: StaticBody3D) -> void:
	var sz := ROOM_HALF_D + WALL_THICK * 0.5
	# Doorway centered at X = -0.80, width = 1.90m (X in [-1.75, +0.15], height = 2.40m)
	# Permanent SE framing half-height short window wall (X in [+0.40, +3.10], height = 1.95m, Z = +5.4) matching concept
	var stub_x0 := 0.40
	var stub_x1 := 3.10
	var stub_h := 1.95
	var stub_win_c := 1.75
	_build_segmented_wall_z(st_arch, st_glass, sz, stub_x0, stub_x1, 0.0, stub_h, 0.72, 1.0, [stub_win_c], 0.96, 0.78, 1.56, false)
	# Corner timber post & top cap on SE stub wall
	_emit_box(st_arch, Vector3(0.28, stub_h + 0.04, WALL_THICK + 0.06), Vector3(stub_x0 - 0.08, (stub_h + 0.04) * 0.5, sz), Vector3.ZERO, COL_OAK_DARK)
	_emit_box(st_arch, Vector3(0.28, stub_h + 0.04, WALL_THICK + 0.06), Vector3(stub_x1 + 0.08, (stub_h + 0.04) * 0.5, sz), Vector3.ZERO, COL_OAK_DARK)
	_emit_box(st_arch, Vector3((stub_x1 - stub_x0) + 0.40, 0.10, WALL_THICK + 0.08), Vector3((stub_x0 + stub_x1) * 0.5, stub_h + 0.05, sz), Vector3.ZERO, COL_WALNUT)

	# Low permanent stone/walnut curb along rest of South perimeter (leaving doorway X in [-1.75, +0.15] flat!)
	_emit_box(st_arch, Vector3(4.05, 0.34, WALL_THICK), Vector3(-3.775, 0.17, sz), Vector3.ZERO, COL_STONE_QUOIN)
	_emit_box(st_arch, Vector3(2.70, 0.34, WALL_THICK), Vector3(4.45, 0.17, sz), Vector3.ZERO, COL_STONE_QUOIN)
	# Permanent low under-stair plaster/wainscot along East wall (X = +5.8) so 1F SE stair stays completely open visually
	var ex := ROOM_HALF_W + WALL_THICK * 0.5
	_build_segmented_wall_x(st_arch, st_glass, ex, -ROOM_HALF_D, 1.60, 0.0, 1.85, 0.85, -1.0, [], 0.0, 0.0, 0.0, false)
	_emit_box(st_arch, Vector3(WALL_THICK, 0.34, 3.80), Vector3(ex, 0.17, 3.50), Vector3.ZERO, COL_STONE_QUOIN)
	_emit_box(st_arch, Vector3(0.46, 1.90, 0.46), Vector3(ROOM_HALF_W + 0.18, 0.95, ROOM_HALF_D + 0.18), Vector3.ZERO, COL_STONE_QUOIN)

	# Permanent Perimeter Collisions on South & East (with clear doorway gap X in [-1.75, +0.15]!)
	_add_col_box(solid_1f, Vector3(4.05, FLOOR_2F_Y, WALL_THICK), Vector3(-3.775, FLOOR_2F_Y * 0.5, sz))
	_add_col_box(solid_1f, Vector3(5.65, FLOOR_2F_Y, WALL_THICK), Vector3(2.975, FLOOR_2F_Y * 0.5, sz))
	_add_col_box(solid_1f, Vector3(WALL_THICK, FLOOR_2F_Y, ROOM_HALF_D * 2.0), Vector3(ex, FLOOR_2F_Y * 0.5, 0.0))

	# Upper Cutaway South Wall (outward = +Z -> hidden when camera is in SE/S)
	var top_1f := FLOOR_2F_Y - 0.04
	var st_cut_s := _begin_st()
	_build_segmented_wall_z(st_cut_s, null, sz, -ROOM_HALF_W, -1.75, 0.34, top_1f, 1.00, 1.0, [], 0.0, 0.0, 0.0, false)
	_build_segmented_wall_z(st_cut_s, null, sz, -1.75, 0.15, 2.40, top_1f, 2.40, 1.0, [], 0.0, 0.0, 0.0, false)
	_build_segmented_wall_z(st_cut_s, null, sz, stub_x0, stub_x1, stub_h + 0.10, top_1f, stub_h + 0.10, 1.0, [], 0.0, 0.0, 0.0, false)
	_build_segmented_wall_z(st_cut_s, null, sz, stub_x1, ROOM_HALF_W, 0.34, top_1f, 1.00, 1.0, [], 0.0, 0.0, 0.0, false)
	var mi_cut_s := _commit_st(st_cut_s, "CutawayWall_1F_S", _floor_1f_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	if mi_cut_s != null:
		_cutaway_walls.append({"floor_id": "1F", "node": mi_cut_s, "outward_dir": Vector2(0.0, 1.0)})

	# Upper Cutaway East Wall (outward = +X -> hidden when camera is in SE/E)
	var st_cut_e := _begin_st()
	_build_segmented_wall_x(st_cut_e, null, ex, -ROOM_HALF_D, 1.60, 1.85, top_1f, 1.85, -1.0, [], 0.0, 0.0, 0.0, false)
	_build_segmented_wall_x(st_cut_e, null, ex, 1.60, ROOM_HALF_D, 0.34, top_1f, 1.00, -1.0, [], 0.0, 0.0, 0.0, false)
	var mi_cut_e := _commit_st(st_cut_e, "CutawayWall_1F_E", _floor_1f_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	if mi_cut_e != null:
		_cutaway_walls.append({"floor_id": "1F", "node": mi_cut_e, "outward_dir": Vector2(1.0, 0.0)})


func _build_1f_ceiling_beams_and_cornice(st: SurfaceTool) -> void:
	# Overhead structural dark-oak cross-beams, warm honey-oak joists & recessed coffer deck strictly below 2F_UnderSlab (Y=3.42..3.52)
	var beam_zs: Array[float] = [-3.20, -1.30, 1.00, 3.20]
	for bz in beam_zs:
		_emit_box(st, Vector3(8.88, 0.22, 0.26), Vector3(-1.30, 3.21, bz), Vector3.ZERO, COL_OAK_DARK)
		_emit_box(st, Vector3(0.68, 0.16, 0.18), Vector3(-5.36, 2.94, bz), Vector3(0.0, 0.0, 42.0), COL_OAK_DARK)
	# Warm honey-oak ceiling joists & coffer deck flush below 2F under-slab (Y=3.26..3.39)
	for jz in [-4.30, -2.25, -0.15, 2.10, 4.30]:
		_emit_box(st, Vector3(8.76, 0.08, 0.14), Vector3(-1.36, 3.30, jz), Vector3.ZERO, COL_OAK_MID)
	_emit_box(st, Vector3(8.76, 0.04, 10.64), Vector3(-1.36, 3.36, 0.0), Vector3.ZERO, Color("#7A502E"))
	# North-South longitudinal girder along X = +3.14 (embedded framing clear of 2F stairwell rim X=3.25)
	_emit_box(st, Vector3(0.26, 0.28, 10.64), Vector3(3.14, 3.21, 0.0), Vector3.ZERO, COL_WALNUT)


func _build_1f_stairwell_enclosure() -> void:
	# Seals upper stairwell bay (Y=3.60..4.85) in 1F POV so zero blue sky wedge leaks above East stairs;
	# parented inside _floor_2f_root so 1F cutaway hides it cleanly, and toggled off automatically on 2F.
	_stairwell_1f_enclosure_root = Node3D.new()
	_stairwell_1f_enclosure_root.name = "StairwellUpperEnclosure_1F"
	_floor_2f_root.add_child(_stairwell_1f_enclosure_root)

	var st_nw := _begin_st()
	var nz := -ROOM_HALF_D - WALL_THICK * 0.5
	var ex := ROOM_HALF_W + WALL_THICK * 0.5
	_build_segmented_wall_z(st_nw, null, nz, 3.15, ROOM_HALF_W, FLOOR_2F_Y, FLOOR_2F_Y + 1.25, 0.0, 1.0, [], 0.0, 0.0, 0.0, false)
	_emit_box(st_nw, Vector3(2.85, 0.16, 10.20), Vector3(4.48, FLOOR_2F_Y + 1.25, -0.25), Vector3.ZERO, COL_WALNUT)
	_commit_st(st_nw, "StairwellSoffitAndNorth_1F", _stairwell_1f_enclosure_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)

	var st_ee := _begin_st()
	_build_segmented_wall_x(st_ee, null, ex, -ROOM_HALF_D, ROOM_HALF_D, FLOOR_2F_Y, FLOOR_2F_Y + 1.25, 0.0, -1.0, [], 0.0, 0.0, 0.0, false)
	var mi_ee := _commit_st(st_ee, "StairwellUpper_1F_E", _stairwell_1f_enclosure_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	if mi_ee != null:
		_cutaway_walls.append({"floor_id": "1F", "node": mi_ee, "outward_dir": Vector2(1.0, 0.0)})


func _build_chandelier(st_arch: SurfaceTool, st_brass: SurfaceTool, st_ember: SurfaceTool, hang_top: Vector3) -> void:
	var ring_y := hang_top.y - 0.72
	var col_brass_warm := Color("#E2B857")
	var col_brass_trim := Color("#C99A3B")
	# Central brass chain/rod & carved brass ceiling rosette
	_emit_box(st_brass, Vector3(0.10, 0.72, 0.10), Vector3(hang_top.x, (hang_top.y + ring_y) * 0.5, hang_top.z), Vector3.ZERO, col_brass_trim)
	_emit_box(st_brass, Vector3(0.26, 0.10, 0.26), hang_top + Vector3(0.0, 0.08, 0.0), Vector3.ZERO, col_brass_warm)
	_emit_box(st_brass, Vector3(0.22, 0.14, 0.22), Vector3(hang_top.x, ring_y, hang_top.z), Vector3.ZERO, col_brass_warm)

	var rad := 0.78
	var segs := 8
	for i in range(segs):
		var a0 := float(i) / float(segs) * TAU
		var a1 := float(i + 1) / float(segs) * TAU
		var am := (a0 + a1) * 0.5
		var p0 := Vector3(hang_top.x + cos(a0) * rad, ring_y, hang_top.z + sin(a0) * rad)
		var p1 := Vector3(hang_top.x + cos(a1) * rad, ring_y, hang_top.z + sin(a1) * rad)
		var yaw_s := rad_to_deg(atan2(-(p1.z - p0.z), p1.x - p0.x))
		_emit_box(st_brass, Vector3((p1 - p0).length() + 0.06, 0.10, 0.09), (p0 + p1) * 0.5, Vector3(0.0, yaw_s, 0.0), col_brass_warm)

		# 4 radial brass arms + 4 suspension chains
		if i % 2 == 0:
			var arm_mid := Vector3(hang_top.x + cos(a0) * (rad * 0.5), ring_y, hang_top.z + sin(a0) * (rad * 0.5))
			_emit_box(st_brass, Vector3(rad, 0.06, 0.06), arm_mid, Vector3(0.0, rad_to_deg(-a0), 0.0), col_brass_trim)
			var strut_p := Vector3(hang_top.x + cos(a0) * (rad * 0.45), (hang_top.y + ring_y) * 0.5 - 0.04, hang_top.z + sin(a0) * (rad * 0.45))
			_emit_box(st_brass, Vector3(0.05, 0.92, 0.05), strut_p, Vector3(0.0, rad_to_deg(-a0), 42.0), col_brass_trim)

		# Brass candle cup + ivory wax body + bright warm flame tip
		var cp := Vector3(hang_top.x + cos(am) * (rad + 0.06), ring_y + 0.06, hang_top.z + sin(am) * (rad + 0.06))
		_emit_box(st_brass, Vector3(0.13, 0.06, 0.13), cp, Vector3.ZERO, col_brass_warm)
		_emit_box(st_arch, Vector3(0.07, 0.15, 0.07), cp + Vector3(0.0, 0.10, 0.0), Vector3.ZERO, Color("#FAF0DA"))
		_emit_box(st_ember, Vector3(0.06, 0.10, 0.06), cp + Vector3(0.0, 0.22, 0.0), Vector3.ZERO, Color("#FFE89E"))


func _build_hearth_fire_and_cauldron(st_arch: SurfaceTool, st_ember: SurfaceTool, parent: Node3D, solid_1f: StaticBody3D) -> void:
	# Stone chimney breast extending cleanly from GLB top (2.5m) up to 2F slab
	_emit_box(st_arch, Vector3(0.76, 1.15, 1.38), Vector3(-5.38, 3.05, 0.0), Vector3.ZERO, COL_STONE_QUOIN)

	# Glowing hearth logs inside fireplace mouth
	_emit_box(st_arch, Vector3(0.22, 0.14, 0.52), Vector3(-4.72, 0.16, -0.06), Vector3(0.0, 14.0, 0.0), COL_WALNUT_DARK)
	_emit_box(st_arch, Vector3(0.20, 0.14, 0.48), Vector3(-4.68, 0.24, 0.08), Vector3(0.0, -22.0, 0.0), COL_WALNUT_DARK)
	_emit_box(st_ember, Vector3(0.24, 0.22, 0.36), Vector3(-4.68, 0.34, 0.0), Vector3.ZERO, Color("#FF7A1C"))
	_emit_box(st_ember, Vector3(0.14, 0.30, 0.20), Vector3(-4.66, 0.44, 0.0), Vector3.ZERO, Color("#FFD25A"))

	# Route A Cast-Iron Stew Pot on stone pad just South of fireplace (matches concept bottom-left)
	var pot_c := Vector3(-4.92, 0.0, 1.56)
	_emit_box(st_arch, Vector3(1.12, 0.08, 1.04), pot_c + Vector3(0.0, 0.04, 0.0), Vector3.ZERO, COL_STONE_MORTAR)
	_emit_box(st_arch, Vector3(0.46, 0.08, 0.10), pot_c + Vector3(0.0, 0.12, 0.0), Vector3(0.0, 25.0, 0.0), COL_WALNUT_DARK)
	_emit_box(st_arch, Vector3(0.10, 0.08, 0.46), pot_c + Vector3(0.0, 0.12, 0.0), Vector3(0.0, -18.0, 0.0), COL_WALNUT_DARK)
	_emit_box(st_ember, Vector3(0.24, 0.10, 0.24), pot_c + Vector3(0.0, 0.16, 0.0), Vector3.ZERO, Color("#FF6B14"))
	# Three iron tripod legs + pot belly + simmering golden stew + ladle
	for li in range(3):
		var la := float(li) * TAU / 3.0
		_emit_box(st_arch, Vector3(0.06, 0.24, 0.06), pot_c + Vector3(cos(la) * 0.20, 0.20, sin(la) * 0.20), Vector3.ZERO, COL_IRON)
	_emit_box(st_arch, Vector3(0.56, 0.36, 0.56), pot_c + Vector3(0.0, 0.44, 0.0), Vector3.ZERO, COL_IRON)
	_emit_box(st_arch, Vector3(0.62, 0.08, 0.62), pot_c + Vector3(0.0, 0.62, 0.0), Vector3.ZERO, COL_IRON)
	_emit_box(st_arch, Vector3(0.44, 0.05, 0.44), pot_c + Vector3(0.0, 0.64, 0.0), Vector3.ZERO, Color("#D88C28"))
	_emit_box(st_arch, Vector3(0.05, 0.44, 0.05), pot_c + Vector3(0.18, 0.78, -0.06), Vector3(0.0, 0.0, -28.0), COL_OAK_MID)
	_add_col_box(solid_1f, Vector3(0.90, 0.85, 0.90), pot_c + Vector3(0.0, 0.42, 0.0))

	# Gentle rising fireplace sparks
	var sparks := CPUParticles3D.new()
	sparks.name = "HearthSparks_1F"
	sparks.position = Vector3(-4.66, 0.34, 0.0)
	sparks.amount = 14
	sparks.lifetime = 0.9
	sparks.preprocess = 0.4
	var smesh := BoxMesh.new()
	smesh.size = Vector3(0.04, 0.04, 0.04)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.vertex_color_use_as_albedo = true
	smat.emission_enabled = true
	smat.emission = Color("#FFB240")
	smat.emission_energy_multiplier = 2.0
	smesh.material = smat
	sparks.mesh = smesh
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 0.14
	sparks.direction = Vector3(0.06, 1.0, 0.0)
	sparks.spread = 22.0
	sparks.gravity = Vector3(0.0, -1.6, 0.0)
	sparks.initial_velocity_min = 0.65
	sparks.initial_velocity_max = 1.25
	parent.add_child(sparks)


func _build_barstools(st: SurfaceTool, solid_1f: StaticBody3D, row_center: Vector3) -> void:
	for i in range(-1, 2):
		var sp := row_center + Vector3(float(i) * 0.88, 0.0, 0.0)
		# Round-profile octagonal seat & splayed walnut legs with brass foot ring
		_emit_box(st, Vector3(0.42, 0.08, 0.42), sp + Vector3(0.0, 0.62, 0.0), Vector3.ZERO, COL_OAK_WARM)
		_emit_box(st, Vector3(0.34, 0.06, 0.34), sp + Vector3(0.0, 0.24, 0.0), Vector3.ZERO, COL_WALNUT)
		for lx in [-0.14, 0.14]:
			for lz in [-0.14, 0.14]:
				_emit_box(st, Vector3(0.06, 0.60, 0.06), sp + Vector3(lx, 0.30, lz), Vector3.ZERO, COL_OAK_DARK)
		_add_col_box(solid_1f, Vector3(0.46, 0.72, 0.46), sp + Vector3(0.0, 0.36, 0.0))


func _build_tavern_1f_2f_staircase(st_arch: SurfaceTool, walk_stairs: StaticBody3D, stair_rails: StaticBody3D) -> void:
	# Straight wide oak staircase ascending North along East wall:
	# p0 = (4.30, 0.0, +3.40) -> p1 = (4.30, 3.60, -2.60), width = 1.70m, 18 steps, slope = 30.96 deg
	var p0 := Vector3(4.30, 0.0, 3.40)
	var p1 := Vector3(4.30, FLOOR_2F_Y, -2.60)
	var width_m := 1.70
	var steps := 18
	var horiz_len := 6.00
	var tread_run := horiz_len / float(steps)
	var tread_rise := FLOOR_2F_Y / float(steps)
	var slope_angle := atan2(FLOOR_2F_Y, horiz_len)
	var raw_len := sqrt(horiz_len * horiz_len + FLOOR_2F_Y * FLOOR_2F_Y)

	# 1. Visual Steps & Diagonal Oak Stringers (Route A openwork stair)
	for si in range(steps):
		var z_mid := lerpf(p0.z, p1.z, (float(si) + 0.5) / float(steps))
		var top_y := tread_rise * float(si + 1)
		# Crisp oak tread overhanging slightly + walnut riser below
		_emit_box(st_arch, Vector3(width_m - 0.18, 0.09, tread_run + 0.02), Vector3(p0.x, top_y - 0.045, z_mid), Vector3.ZERO, COL_OAK_WARM)
		_emit_box(st_arch, Vector3(width_m - 0.22, tread_rise - 0.04, 0.06), Vector3(p0.x, top_y - tread_rise * 0.5 - 0.02, z_mid + tread_run * 0.42), Vector3.ZERO, COL_OAK_MID)

	var mid_p := (p0 + p1) * 0.5
	for sx in [-width_m * 0.5 + 0.07, width_m * 0.5 - 0.07]:
		# Diagonal oak stringer beam
		_emit_box(st_arch, Vector3(0.14, 0.28, raw_len + 0.20), Vector3(p0.x + sx, mid_p.y - 0.10, mid_p.z), Vector3(rad_to_deg(slope_angle), 0.0, 0.0), COL_OAK_DARK)
		# Sloped handrail & lower rail
		_emit_box(st_arch, Vector3(0.12, 0.11, raw_len + 0.15), Vector3(p0.x + sx, mid_p.y + 0.92, mid_p.z), Vector3(rad_to_deg(slope_angle), 0.0, 0.0), COL_OAK_MID)
		_emit_box(st_arch, Vector3(0.09, 0.08, raw_len + 0.10), Vector3(p0.x + sx, mid_p.y + 0.24, mid_p.z), Vector3(rad_to_deg(slope_angle), 0.0, 0.0), COL_WALNUT)
		# Turned balusters along the stringer
		for bi in range(1, 15):
			var bt := float(bi) / 15.0
			var bp := p0.lerp(p1, bt)
			_emit_box(st_arch, Vector3(0.06, 0.66, 0.06), Vector3(p0.x + sx, bp.y + 0.55, bp.z), Vector3.ZERO, COL_OAK_WARM)
			_emit_box(st_arch, Vector3(0.10, 0.10, 0.10), Vector3(p0.x + sx, bp.y + 0.55, bp.z), Vector3.ZERO, COL_OAK_MID)
		# Carved square newel posts at bottom, mid & top
		for nt in [0.0, 0.5, 1.0]:
			var np := p0.lerp(p1, float(nt))
			_emit_box(st_arch, Vector3(0.18, 1.12, 0.18), Vector3(p0.x + sx, np.y + 0.54, np.z), Vector3.ZERO, COL_OAK_DARK)
			_emit_box(st_arch, Vector3(0.22, 0.08, 0.22), Vector3(p0.x + sx, np.y + 1.12, np.z), Vector3.ZERO, COL_WALNUT)

	# Supporting vertical timber columns under mid & top stair stringers
	for sx in [-width_m * 0.5 + 0.07, width_m * 0.5 - 0.07]:
		_emit_box(st_arch, Vector3(0.18, 1.80, 0.18), Vector3(p0.x + sx, 0.90, 0.40), Vector3.ZERO, COL_OAK_DARK)
		_emit_box(st_arch, Vector3(0.18, FLOOR_2F_Y, 0.18), Vector3(p0.x + sx, FLOOR_2F_Y * 0.5, -2.60), Vector3.ZERO, COL_OAK_DARK)

	# 2. Invisible Smooth 8-Vertex ConvexPolygonShape3D Ramp Collider (Walkable_Stairs_1F2F)
	#    Plus two explicit flush horizontal BoxShape3D transition lips at bottom (+3.40 -> +3.65) and top (-2.60 -> -2.85).
	var min_x := p0.x - width_m * 0.5 + 0.06
	var max_x := p0.x + width_m * 0.5 - 0.06
	var ramp_pts := PackedVector3Array([
		Vector3(min_x, 0.0, p0.z), Vector3(max_x, 0.0, p0.z),
		Vector3(min_x, -0.24, p0.z), Vector3(max_x, -0.24, p0.z),
		Vector3(min_x, FLOOR_2F_Y, p1.z), Vector3(max_x, FLOOR_2F_Y, p1.z),
		Vector3(min_x, FLOOR_2F_Y - 0.28, p1.z), Vector3(max_x, FLOOR_2F_Y - 0.28, p1.z),
	])
	var ramp_shape := ConvexPolygonShape3D.new()
	ramp_shape.points = ramp_pts
	var ramp_cs := CollisionShape3D.new()
	ramp_cs.name = "SmoothRamp_1F_2F"
	ramp_cs.shape = ramp_shape
	walk_stairs.add_child(ramp_cs)
	_add_col_box(walk_stairs, Vector3(max_x - min_x, 0.20, 0.26), Vector3(p0.x, -0.10, p0.z + 0.13))
	_add_col_box(walk_stairs, Vector3(max_x - min_x, 0.24, 0.26), Vector3(p0.x, FLOOR_2F_Y - 0.12, p1.z - 0.13))

	# 3. Continuous Sloped Stair Handrail Colliders (StairRails_1F2F -> LAYER_SOLID)
	var rail_basis := Basis(Vector3.RIGHT, slope_angle)
	var sides: Array[float] = [-1.0, 1.0]
	for side: float in sides:
		var rx: float = p0.x + side * (width_m * 0.5 - 0.04)
		_add_col_box_basis(stair_rails, Vector3(0.22, 1.85, raw_len + 0.20), Vector3(rx, mid_p.y + 0.85, mid_p.z), rail_basis)


# ---------------------------------------------------------------------------
# 2F: Attic Guestrooms & Overlook Gallery (y_base = 3.60)
# ---------------------------------------------------------------------------
func _build_2f_attic(resolved_origin: Vector3) -> void:
	var walk_2f := StaticBody3D.new()
	walk_2f.name = "Walkable_2F"
	_floor_2f_root.add_child(walk_2f)

	var solid_2f := StaticBody3D.new()
	solid_2f.name = "SolidWalls_2F"
	_floor_2f_root.add_child(solid_2f)

	_floor_2f_upper_root = Node3D.new()
	_floor_2f_upper_root.name = "GuestroomsUpper_2F"
	_floor_2f_root.add_child(_floor_2f_upper_root)

	_floor_2f_roof_root = Node3D.new()
	_floor_2f_roof_root.name = "RoofTrussesAndDormers_2F"
	_floor_2f_root.add_child(_floor_2f_roof_root)

	var st_floor := _begin_st()
	var st_walls := _begin_st()
	var st_glass := _begin_st()
	var st_roof := _begin_st()
	var st_roof_glass := _begin_st()
	var st_roof_beams := _begin_st()
	var st_ember := _begin_st()

	# 1. Warm Honey Oak Plank 2F Floor with Clean Stairwell Cutout X in [3.3, 5.8], Z in [-2.6, +4.4]
	_build_2f_plank_floor_with_cutout(st_floor, walk_2f)

	# 2. Turned-Baluster Overlook Gallery Railing around Stairwell Cutout
	_build_turned_baluster_railing(st_floor, solid_2f, Vector2(3.30, -2.60), Vector2(3.30, 4.40), FLOOR_2F_Y, 0.94)
	_build_turned_baluster_railing(st_floor, solid_2f, Vector2(3.30, 4.40), Vector2(5.70, 4.40), FLOOR_2F_Y, 0.94)
	_build_turned_baluster_railing(st_floor, solid_2f, Vector2(5.70, -2.60), Vector2(5.70, 4.40), FLOOR_2F_Y, 0.94)

	# 3. 2F Area Rugs (NW room, SW room, NE stair landing) & Wall Paintings
	_build_framed_rug(st_walls, Vector2(-2.25, -2.50), Vector2(2.80, 2.50), FLOOR_2F_Y, COL_RUG_RED, COL_RUG_GOLD)
	_build_framed_rug(st_walls, Vector2(-2.25, 2.70), Vector2(2.80, 2.50), FLOOR_2F_Y, COL_RUG_BLUE, COL_RUG_GOLD)
	_build_framed_rug(st_walls, Vector2(4.55, -4.00), Vector2(1.80, 1.50), FLOOR_2F_Y, COL_RUG_SAGE, COL_RUG_GOLD)

	# 4. 2F Perimeter Walls (West & North permanent; South & East cutaway)
	var wall_2f_h := 2.65
	var wx := -ROOM_HALF_W - WALL_THICK * 0.5
	var nz := -ROOM_HALF_D - WALL_THICK * 0.5
	var sz := ROOM_HALF_D + WALL_THICK * 0.5
	var ex := ROOM_HALF_W + WALL_THICK * 0.5

	_build_segmented_wall_x(st_walls, st_glass, wx, -ROOM_HALF_D, ROOM_HALF_D, FLOOR_2F_Y, FLOOR_2F_Y + wall_2f_h, 0.88, 1.0, [-2.80, 2.80], 1.10, FLOOR_2F_Y + 0.98, FLOOR_2F_Y + 2.18, true)
	_build_segmented_wall_z(st_walls, st_glass, nz, -ROOM_HALF_W, ROOM_HALF_W, FLOOR_2F_Y, FLOOR_2F_Y + wall_2f_h, 0.88, 1.0, [4.35], 1.15, FLOOR_2F_Y + 0.98, FLOOR_2F_Y + 2.18, true)
	_add_col_box(solid_2f, Vector3(WALL_THICK, wall_2f_h + 1.2, ROOM_HALF_D * 2.0 + WALL_THICK * 2.0), Vector3(wx, FLOOR_2F_Y + wall_2f_h * 0.5, 0.0))
	_add_col_box(solid_2f, Vector3(ROOM_HALF_W * 2.0 + WALL_THICK * 2.0, wall_2f_h + 1.2, WALL_THICK), Vector3(0.0, FLOOR_2F_Y + wall_2f_h * 0.5, nz))
	_add_col_box(solid_2f, Vector3(ROOM_HALF_W * 2.0 + WALL_THICK * 2.0, wall_2f_h + 1.2, WALL_THICK), Vector3(0.0, FLOOR_2F_Y + wall_2f_h * 0.5, sz))
	_add_col_box(solid_2f, Vector3(WALL_THICK, wall_2f_h + 1.2, ROOM_HALF_D * 2.0 + WALL_THICK * 2.0), Vector3(ex, FLOOR_2F_Y + wall_2f_h * 0.5, 0.0))

	# Cutaway South & East 2F upper walls (start flush at FLOOR_2F_Y so zero overlap with 2F border rim)
	var st_cut2_s := _begin_st()
	_build_segmented_wall_z(st_cut2_s, null, sz, -ROOM_HALF_W, ROOM_HALF_W, FLOOR_2F_Y, FLOOR_2F_Y + wall_2f_h, 0.88, 1.0, [], 0.0, 0.0, 0.0, false)
	var mi_cut2_s := _commit_st(st_cut2_s, "CutawayWall_2F_S", _floor_2f_upper_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	if mi_cut2_s != null:
		_cutaway_walls.append({"floor_id": "2F", "node": mi_cut2_s, "outward_dir": Vector2(0.0, 1.0)})

	var st_cut2_e := _begin_st()
	_build_segmented_wall_x(st_cut2_e, null, ex, -ROOM_HALF_D, ROOM_HALF_D, FLOOR_2F_Y, FLOOR_2F_Y + wall_2f_h, 0.88, -1.0, [], 0.0, 0.0, 0.0, false)
	# Fill East gable slope above NE landing up to ridge Z=-2.60 so zero sky hole when camera sees East wall
	var eave_2f := FLOOR_2F_Y + wall_2f_h
	var ridge_2f := FLOOR_2F_Y + 4.35
	for egi in range(6):
		var t0 := float(egi) / 6.0
		var t1 := float(egi + 1) / 6.0
		var gz0 := lerpf(-ROOM_HALF_D, -2.60, t0)
		var gz1 := lerpf(-ROOM_HALF_D, -2.60, t1)
		var gh := lerpf(eave_2f, ridge_2f, (t0 + t1) * 0.5) - eave_2f
		if gh > 0.08:
			_emit_box(st_cut2_e, Vector3(WALL_THICK, gh, gz1 - gz0 + 0.02), Vector3(ex, eave_2f + gh * 0.5, (gz0 + gz1) * 0.5), Vector3.ZERO, COL_PLASTER)
	var mi_cut2_e := _commit_st(st_cut2_e, "CutawayWall_2F_E", _floor_2f_upper_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	if mi_cut2_e != null:
		_cutaway_walls.append({"floor_id": "2F", "node": mi_cut2_e, "outward_dir": Vector2(1.0, 0.0)})

	# 5. Half-Timber Interior Partition Walls Dividing NW & SW Guestrooms with Wide Open Arches
	_build_2f_guestroom_partitions(st_walls, solid_2f)

	# 6. Wall Paintings, Bookshelf, Sconces, Leafy Potted Plants & Hanging Corridor Brass Lanterns
	_build_wall_painting(st_walls, Vector3(-5.74, FLOOR_2F_Y + 1.65, -4.45), 90.0, Color("#B45A36"), Color("#5C8AB8"))
	_build_wall_painting(st_walls, Vector3(-5.74, FLOOR_2F_Y + 1.65, 4.35), 90.0, Color("#4D7C58"), Color("#D8A642"))
	_build_wall_painting(st_walls, Vector3(-2.60, FLOOR_2F_Y + 1.60, -0.15), 180.0, Color("#C48A3E"), Color("#76A340"))
	_build_wall_painting(st_walls, Vector3(2.35, FLOOR_2F_Y + 1.68, -5.34), 0.0, Color("#8C4A32"), Color("#5682B4"))
	_build_wall_bookshelf(st_walls, Vector3(0.36, FLOOR_2F_Y + 1.28, -0.35), 90.0)
	_build_wall_sconce(st_walls, st_glass, Vector3(-5.64, FLOOR_2F_Y + 1.68, -4.65), 90.0)
	_build_wall_sconce(st_walls, st_glass, Vector3(-5.64, FLOOR_2F_Y + 1.68, 4.35), 90.0)
	_build_wall_sconce(st_walls, st_glass, Vector3(3.05, FLOOR_2F_Y + 1.68, -5.24), 0.0)
	_build_potted_plant(st_walls, Vector3(5.28, FLOOR_2F_Y, -4.82), 1.05)
	_build_potted_plant(st_walls, Vector3(3.68, FLOOR_2F_Y, -4.92), 0.88)
	_build_floor_lantern(st_walls, st_ember, Vector3(5.26, FLOOR_2F_Y, -3.20))
	_build_hanging_brass_lantern(st_roof, st_ember, Vector3(1.85, FLOOR_2F_Y + 2.70, 0.0), 0.85)
	_build_hanging_brass_lantern(st_roof, st_ember, Vector3(4.35, FLOOR_2F_Y + 2.75, -3.55), 0.72)

	# 7. Exposed Attic Roof Trusses, Sealed North Gable & Recessed Oak Dormers (zero sky gaps / yellow blocks)
	_build_2f_roof_trusses_and_dormers(st_roof, st_roof_glass, st_roof_beams)

	_commit_st(st_floor, "Tavern2F_FloorAndGallery", _floor_2f_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	_commit_st(st_walls, "Tavern2F_WallsAndDecor", _floor_2f_upper_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	_commit_st(st_glass, "Tavern2F_WindowGlass", _floor_2f_upper_root, _glass_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)
	_commit_st(st_ember, "Tavern2F_LanternGlow", _floor_2f_upper_root, _ember_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)
	_commit_st(st_roof, "Tavern2F_RoofTrussesAndDormers", _floor_2f_roof_root, _proc_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.GI_MODE_STATIC)
	_commit_st(st_roof_glass, "Tavern2F_DormerGlass", _floor_2f_roof_root, _glass_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)
	_commit_st(st_roof_beams, "Tavern2F_DormerSunbeams", _floor_2f_roof_root, _beam_mat, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.GI_MODE_DISABLED)

	# 8. 2F Route B Guestroom Furniture (2x sets of Guest Bed, Nightstand Desk, Wardrobe+Chest)
	var furn_2f := Node3D.new()
	furn_2f.name = "Furniture_2F"
	_floor_2f_upper_root.add_child(furn_2f)

	# NW Guestroom
	_place_route_b_prop("r22_tav_guest_bed", "Tav2F_NW_Bed", Vector3(-4.40, FLOOR_2F_Y, -3.70), 90.0, furn_2f, solid_2f, Vector3(2.04, 1.12, 1.38))
	_place_route_b_prop("r22_tav_nightstand_desk", "Tav2F_NW_Desk", Vector3(-4.50, FLOOR_2F_Y, -1.50), 90.0, furn_2f, solid_2f, Vector3(0.76, 1.00, 1.36))
	_place_route_b_prop("r22_tav_wardrobe_chest", "Tav2F_NW_Wardrobe", Vector3(-2.00, FLOOR_2F_Y, -4.80), 0.0, furn_2f, solid_2f, Vector3(1.96, 2.20, 0.78))

	# SW Guestroom
	_place_route_b_prop("r22_tav_guest_bed", "Tav2F_SW_Bed", Vector3(-4.40, FLOOR_2F_Y, 2.85), 90.0, furn_2f, solid_2f, Vector3(2.04, 1.12, 1.38))
	_place_route_b_prop("r22_tav_nightstand_desk", "Tav2F_SW_Desk", Vector3(-4.50, FLOOR_2F_Y, 1.10), 90.0, furn_2f, solid_2f, Vector3(0.76, 1.00, 1.36))
	_place_route_b_prop("r22_tav_wardrobe_chest", "Tav2F_SW_Wardrobe", Vector3(-2.10, FLOOR_2F_Y, 0.70), 0.0, furn_2f, solid_2f, Vector3(1.96, 2.20, 0.78))

	# 9. 2F Candle, Hanging Corridor Lantern & Rising 1F Stairwell Hearth Glow
	var lights_2f := Node3D.new()
	lights_2f.name = "Lights_2F"
	_floor_2f_upper_root.add_child(lights_2f)
	_add_omni(lights_2f, "TavernRoomNW_Candle2F", Vector3(-3.40, FLOOR_2F_Y + 1.55, -2.40), Color("#FFD896"), 1.75, 7.4, 1.45)
	_add_omni(lights_2f, "TavernRoomSW_Candle2F", Vector3(-3.40, FLOOR_2F_Y + 1.55, 2.50), Color("#FFD896"), 1.75, 7.4, 1.45)
	_add_omni(lights_2f, "TavernCorridorLantern2F", Vector3(1.85, FLOOR_2F_Y + 1.75, 0.0), Color("#FFE0A4"), 1.55, 6.8, 1.45)
	_add_omni(lights_2f, "TavernLandingLantern2F", Vector3(4.35, FLOOR_2F_Y + 1.80, -3.55), Color("#FFE0A0"), 1.90, 7.8, 1.45)
	_add_omni(lights_2f, "TavernStairwellHearthGlow2F", Vector3(3.95, 2.55, -0.50), Color("#FFA64C"), 1.25, 6.5, 1.40)

	_service_points.append({
		"id": "svc_tavern_inn_2f",
		"service_type": "inn_service",
		"label": "[E] 客房休息恢复",
		"floor_id": "2F",
		"pos": Vector3(2.40, FLOOR_2F_Y, -2.60),
		"world_pos": resolved_origin + Vector3(2.40, FLOOR_2F_Y, -2.60),
		"radius": 2.30,
	})

	_floor_layers.append({
		"floor_id": "2F",
		"label": "2F 旅馆客房与挑台",
		"y_base": FLOOR_2F_Y,
		"y_min": 1.90,
		"y_max": 8.20,
		"switch_rel_y": 1.90,
		"visual_root": _floor_2f_root,
		"upper_root": _floor_2f_upper_root,
		"roof_root": _floor_2f_roof_root,
		"npc_nodes": [],
	})


func _build_2f_plank_floor_with_cutout(st: SurfaceTool, walk_2f: StaticBody3D) -> void:
	# Exact stairwell opening: X in [3.30, 5.80], Z in [-2.60, +4.40]
	var slabs: Array[Array] = [
		[-ROOM_HALF_W, 3.30, -ROOM_HALF_D, ROOM_HALF_D],
		[3.30, ROOM_HALF_W, -ROOM_HALF_D, -2.60],
		[3.30, ROOM_HALF_W, 4.40, ROOM_HALF_D],
	]
	var plank_cols: Array[Color] = [Color("#9C6B3B"), Color("#A97542"), Color("#B5804B"), Color("#8F6034")]
	for sl in slabs:
		var x0 := float(sl[0])
		var x1 := float(sl[1])
		var z0 := float(sl[2])
		var z1 := float(sl[3])
		var w := x1 - x0
		var d := z1 - z0
		var cx := (x0 + x1) * 0.5
		var cz := (z0 + z1) * 0.5
		# Dark walnut under-slab (Y = 3.42..3.52) + walkable collision (3.36..3.60)
		_emit_box(st, Vector3(w, 0.10, d), Vector3(cx, FLOOR_2F_Y - 0.13, cz), Vector3.ZERO, COL_WALNUT)
		_add_col_box(walk_2f, Vector3(w, 0.24, d), Vector3(cx, FLOOR_2F_Y - 0.12, cz))
		# Individual warm honey oak floorboards (Y = 3.52..3.60)
		var n_planks := maxi(3, roundi(w / 0.34))
		var pw := w / float(n_planks)
		for pi in range(n_planks):
			var px := x0 + (float(pi) + 0.5) * pw
			var segs := maxi(2, roundi(d / 1.8))
			var sd := d / float(segs)
			for si in range(segs):
				var pz := z0 + (float(si) + 0.5) * sd
				_emit_box(st, Vector3(pw - 0.008, 0.08, sd - 0.008), Vector3(px, FLOOR_2F_Y - 0.04, pz), Vector3.ZERO, plank_cols[(pi * 3 + si) % plank_cols.size()])

	# Outer walnut fascia rim around 2F (offset 0.02m outside room inner plane to avoid coplanar overlap with 1F walls)
	_build_section_border(st, -ROOM_HALF_W - 0.02, ROOM_HALF_W + 0.02, -ROOM_HALF_D - 0.02, ROOM_HALF_D + 0.02, FLOOR_2F_Y, 0.26, COL_WALNUT, COL_WALNUT_DARK)
	# Crisp trim along stairwell rim (clear of 1F ceiling girder X=3.14 & 2F floor planks)
	_emit_box(st, Vector3(0.14, 0.20, 7.00), Vector3(3.37, FLOOR_2F_Y - 0.10, 0.90), Vector3.ZERO, COL_WALNUT_DARK)
	_emit_box(st, Vector3(2.36, 0.20, 0.14), Vector3(4.62, FLOOR_2F_Y - 0.10, 4.33), Vector3.ZERO, COL_WALNUT_DARK)


func _build_turned_baluster_railing(st: SurfaceTool, solid_2f: StaticBody3D, p0: Vector2, p1: Vector2, y_base: float, height: float) -> void:
	var seg := p1 - p0
	var slen := seg.length()
	if slen < 0.15:
		return
	var mid := (p0 + p1) * 0.5
	var yaw := rad_to_deg(atan2(-seg.y, seg.x))
	# Bottom shoe rail & molded top handrail
	_emit_box(st, Vector3(slen, 0.08, 0.12), Vector3(mid.x, y_base + 0.06, mid.y), Vector3(0.0, yaw, 0.0), COL_WALNUT)
	_emit_box(st, Vector3(slen + 0.08, 0.11, 0.16), Vector3(mid.x, y_base + height, mid.y), Vector3(0.0, yaw, 0.0), COL_OAK_MID)

	var posts := maxi(2, int(ceil(slen / 2.2)))
	for pi in range(posts + 1):
		var pp := p0.lerp(p1, float(pi) / float(posts))
		_emit_box(st, Vector3(0.18, height + 0.14, 0.18), Vector3(pp.x, y_base + (height + 0.14) * 0.5, pp.y), Vector3.ZERO, COL_OAK_DARK)
		_emit_box(st, Vector3(0.22, 0.07, 0.22), Vector3(pp.x, y_base + height + 0.16, pp.y), Vector3.ZERO, COL_WALNUT)

	var bals := maxi(2, int(round(slen / 0.28)))
	for bi in range(1, bals):
		var bp := p0.lerp(p1, float(bi) / float(bals))
		var too_close := false
		for pi in range(posts + 1):
			if bp.distance_to(p0.lerp(p1, float(pi) / float(posts))) < 0.16:
				too_close = true
				break
		if too_close:
			continue
		_emit_box(st, Vector3(0.06, height - 0.14, 0.06), Vector3(bp.x, y_base + height * 0.5, bp.y), Vector3.ZERO, COL_OAK_WARM)
		_emit_box(st, Vector3(0.11, 0.11, 0.11), Vector3(bp.x, y_base + height * 0.48, bp.y), Vector3.ZERO, COL_OAK_MID)

	_add_col_box(solid_2f, Vector3(slen + 0.12, 1.35, 0.22), Vector3(mid.x, y_base + 0.68, mid.y), Vector3(0.0, yaw, 0.0))


func _build_2f_guestroom_partitions(st: SurfaceTool, solid_2f: StaticBody3D) -> void:
	var ph := 2.35
	var pt := 0.24
	# 1. Center E-W partition between NW & SW Guestrooms at Z = 0.0, X in [-5.80, +0.20]
	_build_partition_segment(st, solid_2f, Vector2(-ROOM_HALF_W, 0.0), Vector2(0.20, 0.0), FLOOR_2F_Y, ph, pt)

	# 2. N-S corridor wall at X = +0.20 with TWO wide open 1.80m doorways:
	#    - NW Room Arch: Z in [-3.10, -1.30]
	#    - SW Room Arch: Z in [+1.30, +3.10]
	_build_partition_segment(st, solid_2f, Vector2(0.20, -ROOM_HALF_D), Vector2(0.20, -3.10), FLOOR_2F_Y, ph, pt)
	_build_partition_arch_lintel(st, Vector2(0.20, -3.10), Vector2(0.20, -1.30), FLOOR_2F_Y, 2.02, ph, pt)
	_build_partition_segment(st, solid_2f, Vector2(0.20, -1.30), Vector2(0.20, 1.30), FLOOR_2F_Y, ph, pt)
	_build_partition_arch_lintel(st, Vector2(0.20, 1.30), Vector2(0.20, 3.10), FLOOR_2F_Y, 2.02, ph, pt)
	_build_partition_segment(st, solid_2f, Vector2(0.20, 3.10), Vector2(0.20, ROOM_HALF_D), FLOOR_2F_Y, ph, pt)


func _build_partition_segment(st: SurfaceTool, solid_2f: StaticBody3D, p0: Vector2, p1: Vector2, y0: float, h: float, thick: float) -> void:
	var seg := p1 - p0
	var slen := seg.length()
	if slen < 0.08:
		return
	var mid := (p0 + p1) * 0.5
	var yaw := rad_to_deg(atan2(-seg.y, seg.x))
	var wh := 0.88
	_emit_box(st, Vector3(slen, wh, thick), Vector3(mid.x, y0 + wh * 0.5, mid.y), Vector3(0.0, yaw, 0.0), COL_OAK_WAINSCOT)
	_emit_box(st, Vector3(slen, h - wh - 0.14, thick), Vector3(mid.x, y0 + wh + (h - wh - 0.14) * 0.5, mid.y), Vector3(0.0, yaw, 0.0), COL_PLASTER)
	_emit_box(st, Vector3(slen + 0.04, 0.14, thick + 0.06), Vector3(mid.x, y0 + h - 0.07, mid.y), Vector3(0.0, yaw, 0.0), COL_OAK_DARK)
	_emit_box(st, Vector3(slen + 0.02, 0.08, thick + 0.04), Vector3(mid.x, y0 + wh, mid.y), Vector3(0.0, yaw, 0.0), COL_OAK_DARK)
	_add_col_box(solid_2f, Vector3(slen, h, thick), Vector3(mid.x, y0 + h * 0.5, mid.y), Vector3(0.0, yaw, 0.0))


func _build_partition_arch_lintel(st: SurfaceTool, p0: Vector2, p1: Vector2, y0: float, head_h: float, total_h: float, thick: float) -> void:
	var seg := p1 - p0
	var slen := seg.length()
	var mid := (p0 + p1) * 0.5
	var yaw := rad_to_deg(atan2(-seg.y, seg.x))
	var lh := total_h - head_h
	_emit_box(st, Vector3(slen, lh, thick + 0.04), Vector3(mid.x, y0 + head_h + lh * 0.5, mid.y), Vector3(0.0, yaw, 0.0), COL_OAK_DARK)
	for ep in [p0, p1]:
		_emit_box(st, Vector3(0.14, head_h, thick + 0.06), Vector3(ep.x, y0 + head_h * 0.5, ep.y), Vector3.ZERO, COL_OAK_DARK)


func _build_2f_roof_trusses_and_dormers(st_roof: SurfaceTool, st_glass: SurfaceTool, _st_beams: SurfaceTool) -> void:
	# Grounded attic timber trusses sitting cleanly on full-height X=+0.15 corridor piers & West wall,
	# plus sealed North gable masonry triangle (zero sky-void triangle holes) & recessed oak dormers.
	var ridge_y := FLOOR_2F_Y + 4.35
	var eave_y := FLOOR_2F_Y + 2.65
	var pitch_deg := rad_to_deg(atan2(ridge_y - eave_y, 6.0))
	var rafter_len := sqrt(6.0 * 6.0 + (ridge_y - eave_y) * (ridge_y - eave_y)) + 0.50

	# Continuous longitudinal corridor top girder & exposed structural oak posts (aligned to X=+0.20 partition)
	_emit_box(st_roof, Vector3(0.32, 0.24, 11.20), Vector3(0.20, eave_y - 0.03, 0.0), Vector3.ZERO, COL_OAK_DARK)
	for pz in [-5.30, -0.95, 0.95, 5.30]:
		var post_h := eave_y - FLOOR_2F_Y + 0.07
		_emit_box(st_roof, Vector3(0.28, post_h, 0.22), Vector3(0.20, FLOOR_2F_Y - 0.02 + post_h * 0.5, pz), Vector3.ZERO, COL_OAK_DARK)

	# Ridge spine beams along N-S and E-W intersection
	_emit_box(st_roof, Vector3(0.32, 0.36, 11.40), Vector3(0.0, ridge_y, 0.0), Vector3.ZERO, COL_OAK_DARK)
	_emit_box(st_roof, Vector3(6.20, 0.34, 0.30), Vector3(2.90, ridge_y - 0.10, -2.60), Vector3.ZERO, COL_OAK_DARK)

	# Grounded tie beams, diagonal knee-braces & sloped rafters at structural bays (grounded on X=+0.20 girder!)
	for rz in [-5.30, -2.60, 0.0, 2.70, 5.30]:
		_emit_box(st_roof, Vector3(6.24, 0.24, 0.24), Vector3(-2.82, eave_y + 0.05, rz), Vector3.ZERO, COL_OAK_DARK)
		_emit_box(st_roof, Vector3(0.22, ridge_y - eave_y, 0.22), Vector3(0.0, (eave_y + ridge_y) * 0.5, rz), Vector3.ZERO, COL_OAK_DARK)
		_emit_box(st_roof, Vector3(rafter_len, 0.20, 0.22), Vector3(-3.00, (eave_y + ridge_y) * 0.5, rz), Vector3(0.0, 0.0, pitch_deg), COL_OAK_DARK)
		_emit_box(st_roof, Vector3(0.75, 0.16, 0.18), Vector3(-5.32, eave_y - 0.30, rz), Vector3(0.0, 0.0, 42.0), COL_OAK_DARK)
		_emit_box(st_roof, Vector3(0.75, 0.16, 0.18), Vector3(-0.34, eave_y - 0.30, rz), Vector3(0.0, 0.0, -42.0), COL_OAK_DARK)

	# Seal North Gable Triangle (Z = -5.58, X in [-5.90, +0.20], Y = eave_y..ridge_y) with leaded gable window!
	var nz := -ROOM_HALF_D - WALL_THICK * 0.5
	var n_slices := 10
	for gi in range(n_slices):
		var gx0 := lerpf(-ROOM_HALF_W - 0.18, 0.20, float(gi) / float(n_slices))
		var gx1 := lerpf(-ROOM_HALF_W - 0.18, 0.20, float(gi + 1) / float(n_slices))
		var gxm := (gx0 + gx1) * 0.5
		var roof_h := lerpf(eave_y, ridge_y, clampf((gxm + 6.0) / 6.0, 0.0, 1.0))
		var fill_h := roof_h - eave_y
		if fill_h > 0.06:
			_emit_box(st_roof, Vector3(gx1 - gx0 + 0.02, fill_h, WALL_THICK), Vector3(gxm, eave_y + fill_h * 0.5, nz), Vector3.ZERO, COL_PLASTER)
	# Vertical & horizontal gable timber studs + soft leaded gable window (X = -2.10, Y = eave_y+0.55)
	_emit_box(st_roof, Vector3(0.18, 0.90, WALL_THICK + 0.06), Vector3(-3.40, eave_y + 0.45, nz), Vector3.ZERO, COL_OAK_DARK)
	_emit_box(st_roof, Vector3(0.18, 1.35, WALL_THICK + 0.06), Vector3(-1.10, eave_y + 0.68, nz), Vector3.ZERO, COL_OAK_DARK)
	_build_leaded_window_z(st_roof, st_glass, nz, -2.25, 0.92, eave_y + 0.18, eave_y + 0.92, 1.0)

	# Sloped roof boarding planks along West slope (open on SE for diorama view)
	var n_boards := 7
	for bi in range(n_boards):
		var t := (float(bi) + 0.5) / float(n_boards)
		var bx := lerpf(-6.10, 0.0, t)
		var by := lerpf(eave_y, ridge_y, t) + 0.14
		_emit_box(st_roof, Vector3(0.86, 0.08, 11.40), Vector3(bx, by, 0.0), Vector3(0.0, 0.0, pitch_deg), COL_WALNUT if bi % 2 == 0 else COL_OAK_DARK)

	# North slope rafters & roof deck above NE stairwell landing (exact span Z=-5.58..-2.60)
	var n_run := 2.98
	var n_pitch := rad_to_deg(atan2(ridge_y - eave_y, n_run))
	var n_len := sqrt(n_run * n_run + (ridge_y - eave_y) * (ridge_y - eave_y)) + 0.45
	var n_mid_z := (-5.58 + -2.60) * 0.5
	for rx in [0.0, 2.90, 5.70]:
		_emit_box(st_roof, Vector3(0.22, 0.20, n_len), Vector3(rx, (eave_y + ridge_y) * 0.5, n_mid_z), Vector3(-n_pitch, 0.0, 0.0), COL_OAK_DARK)
	_emit_box(st_roof, Vector3(6.20, 0.10, n_len), Vector3(2.90, (eave_y + ridge_y) * 0.5 + 0.14, n_mid_z), Vector3(-n_pitch, 0.0, 0.0), COL_WALNUT)

	# 2 Recessed Dark-Oak Dormer Windows on West slope with diamond-mullion soft cream panes (zero neon slabs!)
	for dz in [-2.80, 2.80]:
		var dpos := Vector3(-3.80, eave_y + 0.88, dz)
		# Cheek walls & overhanging gable roof cap
		_emit_box(st_roof, Vector3(1.12, 0.92, 0.14), dpos + Vector3(0.0, 0.0, -0.58), Vector3.ZERO, COL_OAK_DARK)
		_emit_box(st_roof, Vector3(1.12, 0.92, 0.14), dpos + Vector3(0.0, 0.0, 0.58), Vector3.ZERO, COL_OAK_DARK)
		_emit_box(st_roof, Vector3(1.12, 0.14, 1.30), dpos + Vector3(0.0, -0.44, 0.0), Vector3.ZERO, COL_WALNUT)
		_emit_box(st_roof, Vector3(1.28, 0.22, 1.46), dpos + Vector3(0.0, 0.54, 0.0), Vector3.ZERO, COL_WALNUT)
		# Recessed window frame & crossed oak/iron mullions over soft-cream glass
		_emit_box(st_roof, Vector3(0.12, 0.10, 1.06), dpos + Vector3(0.46, 0.36, 0.0), Vector3.ZERO, COL_OAK_MID)
		_emit_box(st_roof, Vector3(0.12, 0.10, 1.06), dpos + Vector3(0.46, -0.34, 0.0), Vector3.ZERO, COL_OAK_MID)
		_emit_box(st_glass, Vector3(0.05, 0.62, 0.96), dpos + Vector3(0.44, 0.01, 0.0), Vector3.ZERO, Color("#F5DFAD"))
		_emit_box(st_roof, Vector3(0.09, 0.66, 0.07), dpos + Vector3(0.48, 0.01, 0.0), Vector3.ZERO, COL_IRON)
		_emit_box(st_roof, Vector3(0.09, 0.07, 0.98), dpos + Vector3(0.48, 0.01, 0.0), Vector3.ZERO, COL_IRON)
		for dm in [-0.26, 0.26]:
			_emit_box(st_roof, Vector3(0.08, 0.58, 0.04), dpos + Vector3(0.47, 0.01, dm), Vector3(28.0, 0.0, 0.0), COL_IRON)
			_emit_box(st_roof, Vector3(0.08, 0.58, 0.04), dpos + Vector3(0.47, 0.01, dm), Vector3(-28.0, 0.0, 0.0), COL_IRON)


# ---------------------------------------------------------------------------
# Architectural Wall Segment & Decorative Route A Helpers
# ---------------------------------------------------------------------------
func _build_segmented_wall_x(
	st_arch: SurfaceTool,
	st_glass: SurfaceTool,
	wall_x: float,
	z0: float,
	z1: float,
	y_bot: float,
	y_top: float,
	wainscot_h: float,
	inward_x_sign: float,
	win_zs: Array,
	win_w: float,
	win_y0: float,
	win_y1: float,
	add_timber_studs: bool
) -> void:
	var z_cuts: Array[float] = [z0, z1]
	var valid_wins: Array[Vector2] = []
	for wz_v in win_zs:
		var wz := float(wz_v)
		var a := clampf(wz - win_w * 0.5, z0 + 0.22, z1 - 0.22)
		var b := clampf(wz + win_w * 0.5, a + 0.25, z1 - 0.22)
		valid_wins.append(Vector2(a, b))
		z_cuts.append(a)
		z_cuts.append(b)
	z_cuts = _dedupe_sorted(z_cuts, 0.02)

	var wain_top := clampf(y_bot + wainscot_h, y_bot + 0.08, y_top - 0.08)
	var y_cuts: Array[float] = [y_bot, wain_top, y_top - 0.16, y_top]
	if not valid_wins.is_empty():
		y_cuts.append(clampf(win_y0, y_bot + 0.10, y_top - 0.20))
		y_cuts.append(clampf(win_y1, win_y0 + 0.20, y_top - 0.16))
	y_cuts = _dedupe_sorted(y_cuts, 0.02)

	for zi in range(z_cuts.size() - 1):
		var a := z_cuts[zi]
		var b := z_cuts[zi + 1]
		var zm := (a + b) * 0.5
		for yi in range(y_cuts.size() - 1):
			var ya := y_cuts[yi]
			var yb := y_cuts[yi + 1]
			var ym := (ya + yb) * 0.5
			var in_win := false
			for vw in valid_wins:
				if zm > vw.x and zm < vw.y and ym > win_y0 and ym < win_y1:
					in_win = true
					break
			if in_win:
				continue
			var col := COL_PLASTER
			if yb <= wain_top + 0.01:
				col = COL_OAK_WAINSCOT
			elif ya >= y_top - 0.17:
				col = COL_OAK_DARK
			_emit_box(st_arch, Vector3(WALL_THICK, yb - ya, b - a), Vector3(wall_x, ym, zm), Vector3.ZERO, col)

	if add_timber_studs:
		# Horizontal wainscot cap rail (projects 0.04m into room -> zero Z-fighting)
		_emit_box(st_arch, Vector3(0.08, 0.08, z1 - z0), Vector3(wall_x + inward_x_sign * (WALL_THICK * 0.5 + 0.04), wain_top, (z0 + z1) * 0.5), Vector3.ZERO, COL_OAK_DARK)
		var studs := maxi(2, int(round((z1 - z0) / 2.2)))
		for si in range(studs + 1):
			var sz := lerpf(z0 + 0.25, z1 - 0.25, float(si) / float(studs))
			var hit_win := false
			for vw in valid_wins:
				if sz > vw.x - 0.15 and sz < vw.y + 0.15:
					hit_win = true
					break
			if not hit_win:
				_emit_box(st_arch, Vector3(0.08, y_top - wain_top - 0.16, 0.14), Vector3(wall_x + inward_x_sign * (WALL_THICK * 0.5 + 0.04), (wain_top + y_top - 0.16) * 0.5, sz), Vector3.ZERO, COL_OAK_DARK)

	for vw in valid_wins:
		_build_leaded_window_x(st_arch, st_glass, wall_x, (vw.x + vw.y) * 0.5, vw.y - vw.x, win_y0, win_y1, inward_x_sign)


func _build_segmented_wall_z(
	st_arch: SurfaceTool,
	st_glass: SurfaceTool,
	wall_z: float,
	x0: float,
	x1: float,
	y_bot: float,
	y_top: float,
	wainscot_h: float,
	inward_z_sign: float,
	win_xs: Array,
	win_w: float,
	win_y0: float,
	win_y1: float,
	add_timber_studs: bool
) -> void:
	var x_cuts: Array[float] = [x0, x1]
	var valid_wins: Array[Vector2] = []
	for wx_v in win_xs:
		var wx := float(wx_v)
		var a := clampf(wx - win_w * 0.5, x0 + 0.22, x1 - 0.22)
		var b := clampf(wx + win_w * 0.5, a + 0.25, x1 - 0.22)
		valid_wins.append(Vector2(a, b))
		x_cuts.append(a)
		x_cuts.append(b)
	x_cuts = _dedupe_sorted(x_cuts, 0.02)

	var wain_top := clampf(y_bot + wainscot_h, y_bot + 0.08, y_top - 0.08)
	var y_cuts: Array[float] = [y_bot, wain_top, y_top - 0.16, y_top]
	if not valid_wins.is_empty():
		y_cuts.append(clampf(win_y0, y_bot + 0.10, y_top - 0.20))
		y_cuts.append(clampf(win_y1, win_y0 + 0.20, y_top - 0.16))
	y_cuts = _dedupe_sorted(y_cuts, 0.02)

	for xi in range(x_cuts.size() - 1):
		var a := x_cuts[xi]
		var b := x_cuts[xi + 1]
		var xm := (a + b) * 0.5
		for yi in range(y_cuts.size() - 1):
			var ya := y_cuts[yi]
			var yb := y_cuts[yi + 1]
			var ym := (ya + yb) * 0.5
			var in_win := false
			for vw in valid_wins:
				if xm > vw.x and xm < vw.y and ym > win_y0 and ym < win_y1:
					in_win = true
					break
			if in_win:
				continue
			var col := COL_PLASTER
			if yb <= wain_top + 0.01:
				col = COL_OAK_WAINSCOT
			elif ya >= y_top - 0.17:
				col = COL_OAK_DARK
			_emit_box(st_arch, Vector3(b - a, yb - ya, WALL_THICK), Vector3(xm, ym, wall_z), Vector3.ZERO, col)

	if add_timber_studs:
		_emit_box(st_arch, Vector3(x1 - x0, 0.08, 0.08), Vector3((x0 + x1) * 0.5, wain_top, wall_z + inward_z_sign * (WALL_THICK * 0.5 + 0.04)), Vector3.ZERO, COL_OAK_DARK)
		var studs := maxi(2, int(round((x1 - x0) / 2.2)))
		for si in range(studs + 1):
			var sx := lerpf(x0 + 0.25, x1 - 0.25, float(si) / float(studs))
			var hit_win := false
			for vw in valid_wins:
				if sx > vw.x - 0.15 and sx < vw.y + 0.15:
					hit_win = true
					break
			if not hit_win:
				_emit_box(st_arch, Vector3(0.14, y_top - wain_top - 0.16, 0.08), Vector3(sx, (wain_top + y_top - 0.16) * 0.5, wall_z + inward_z_sign * (WALL_THICK * 0.5 + 0.04)), Vector3.ZERO, COL_OAK_DARK)

	for vw in valid_wins:
		_build_leaded_window_z(st_arch, st_glass, wall_z, (vw.x + vw.y) * 0.5, vw.y - vw.x, win_y0, win_y1, inward_z_sign)


func _build_leaded_window_x(st_arch: SurfaceTool, st_glass: SurfaceTool, wx: float, cz: float, w: float, y0: float, y1: float, inward_sign: float) -> void:
	var h := y1 - y0
	var yc := (y0 + y1) * 0.5
	# Oak window frame & protruding sill
	_emit_box(st_arch, Vector3(WALL_THICK + 0.08, 0.09, w + 0.14), Vector3(wx + inward_sign * 0.04, y0 + 0.04, cz), Vector3.ZERO, COL_OAK_MID)
	_emit_box(st_arch, Vector3(WALL_THICK + 0.06, 0.08, w + 0.08), Vector3(wx, y1 - 0.04, cz), Vector3.ZERO, COL_OAK_DARK)
	_emit_box(st_arch, Vector3(WALL_THICK + 0.06, h, 0.07), Vector3(wx, yc, cz - w * 0.5 + 0.035), Vector3.ZERO, COL_OAK_DARK)
	_emit_box(st_arch, Vector3(WALL_THICK + 0.06, h, 0.07), Vector3(wx, yc, cz + w * 0.5 - 0.035), Vector3.ZERO, COL_OAK_DARK)
	# Diamond-lattice iron lead mullions proud of glowing glass pane
	for d_ang in [-35.0, 35.0]:
		for off in [-0.22, 0.0, 0.22]:
			_emit_box(st_arch, Vector3(0.06, h * 0.95, 0.03), Vector3(wx + inward_sign * 0.02, yc, cz + off), Vector3(d_ang, 0.0, 0.0), COL_IRON)
	if st_glass != null:
		_emit_box(st_glass, Vector3(0.03, h - 0.12, w - 0.12), Vector3(wx, yc, cz), Vector3.ZERO, Color("#FFB833"))


func _build_leaded_window_z(st_arch: SurfaceTool, st_glass: SurfaceTool, wz: float, cx: float, w: float, y0: float, y1: float, inward_sign: float) -> void:
	var h := y1 - y0
	var yc := (y0 + y1) * 0.5
	_emit_box(st_arch, Vector3(w + 0.14, 0.09, WALL_THICK + 0.08), Vector3(cx, y0 + 0.04, wz + inward_sign * 0.04), Vector3.ZERO, COL_OAK_MID)
	_emit_box(st_arch, Vector3(w + 0.08, 0.08, WALL_THICK + 0.06), Vector3(cx, y1 - 0.04, wz), Vector3.ZERO, COL_OAK_DARK)
	_emit_box(st_arch, Vector3(0.07, h, WALL_THICK + 0.06), Vector3(cx - w * 0.5 + 0.035, yc, wz), Vector3.ZERO, COL_OAK_DARK)
	_emit_box(st_arch, Vector3(0.07, h, WALL_THICK + 0.06), Vector3(cx + w * 0.5 - 0.035, yc, wz), Vector3.ZERO, COL_OAK_DARK)
	for d_ang in [-35.0, 35.0]:
		for off in [-0.22, 0.0, 0.22]:
			_emit_box(st_arch, Vector3(0.03, h * 0.95, 0.06), Vector3(cx + off, yc, wz + inward_sign * 0.02), Vector3(0.0, 0.0, d_ang), COL_IRON)
	if st_glass != null:
		_emit_box(st_glass, Vector3(w - 0.12, h - 0.12, 0.03), Vector3(cx, yc, wz), Vector3.ZERO, Color("#FFB833"))


func _emit_window_sunbeam_x(st_beams: SurfaceTool, origin: Vector3, dir_x_sign: float, width_z: float, reach_x: float) -> void:
	# Slanted translucent warm-gold sunbeam shaft + soft floor glow pool
	var end_p := origin + Vector3(dir_x_sign * reach_x, -1.65, 0.18)
	var mid := (origin + end_p) * 0.5
	var span := end_p - origin
	var pitch := rad_to_deg(atan2(span.y, absf(span.x)))
	_emit_box(st_beams, Vector3(span.length(), 0.55, width_z * 0.90), mid, Vector3(0.0, 0.0, pitch * dir_x_sign), Color("#FFD468"))


func _emit_window_sunbeam_z(st_beams: SurfaceTool, origin: Vector3, dir_z_sign: float, width_x: float, reach_z: float) -> void:
	var end_p := origin + Vector3(0.0, -1.45, dir_z_sign * reach_z)
	var mid := (origin + end_p) * 0.5
	var span := end_p - origin
	var pitch := rad_to_deg(atan2(-span.y, absf(span.z)))
	_emit_box(st_beams, Vector3(width_x * 0.90, 0.52, span.length()), mid, Vector3(pitch * dir_z_sign, 0.0, 0.0), Color("#FFD468"))


func _build_wall_sconce(st_arch: SurfaceTool, st_glass: SurfaceTool, pos: Vector3, yaw_deg: float) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	_emit_box_basis(st_arch, Vector3(0.08, 0.24, 0.12), pos - b * Vector3(0.0, 0.0, 0.08), b, COL_IRON)
	_emit_box_basis(st_arch, Vector3(0.18, 0.05, 0.18), pos + b * Vector3(0.0, 0.16, 0.08), b, COL_IRON)
	_emit_box_basis(st_glass, Vector3(0.14, 0.20, 0.14), pos + b * Vector3(0.0, 0.03, 0.08), b, Color("#FFCA64"))


func _build_floor_lantern(st_arch: SurfaceTool, st_ember: SurfaceTool, pos: Vector3) -> void:
	_emit_box(st_arch, Vector3(0.28, 0.08, 0.28), pos + Vector3(0.0, 0.04, 0.0), Vector3.ZERO, COL_OAK_DARK)
	_emit_box(st_arch, Vector3(0.24, 0.06, 0.24), pos + Vector3(0.0, 0.36, 0.0), Vector3.ZERO, COL_IRON)
	_emit_box(st_arch, Vector3(0.14, 0.12, 0.14), pos + Vector3(0.0, 0.44, 0.0), Vector3.ZERO, COL_BRASS)
	_emit_box(st_ember, Vector3(0.20, 0.24, 0.20), pos + Vector3(0.0, 0.20, 0.0), Vector3.ZERO, Color("#FFBE48"))


func _build_wall_painting(st: SurfaceTool, pos: Vector3, yaw_deg: float, art_col: Color, sky_col: Color = Color("#6C95BA")) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	_emit_box_basis(st, Vector3(0.84, 0.64, 0.05), pos, b, COL_WALNUT)
	_emit_box_basis(st, Vector3(0.70, 0.50, 0.05), pos + b * Vector3(0.0, 0.0, 0.02), b, COL_RUG_GOLD)
	_emit_box_basis(st, Vector3(0.60, 0.20, 0.05), pos + b * Vector3(0.0, 0.11, 0.04), b, sky_col)
	_emit_box_basis(st, Vector3(0.60, 0.22, 0.05), pos + b * Vector3(0.0, -0.10, 0.04), b, art_col)


func _build_wall_bookshelf(st: SurfaceTool, pos: Vector3, yaw_deg: float) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	_emit_box_basis(st, Vector3(1.16, 0.86, 0.24), pos, b, COL_OAK_DARK)
	_emit_box_basis(st, Vector3(1.06, 0.05, 0.26), pos + b * Vector3(0.0, -0.36, 0.02), b, COL_OAK_MID)
	_emit_box_basis(st, Vector3(1.06, 0.05, 0.26), pos + b * Vector3(0.0, 0.02, 0.02), b, COL_OAK_MID)
	_emit_box_basis(st, Vector3(1.06, 0.05, 0.26), pos + b * Vector3(0.0, 0.40, 0.02), b, COL_OAK_MID)
	var book_cols: Array[Color] = [Color("#B83B32"), Color("#326492"), Color("#4C8444"), Color("#D8A642"), Color("#7E4C36")]
	for row_y in [-0.18, 0.20]:
		for bi in range(8):
			var bx := -0.40 + float(bi) * 0.115
			var bh := 0.24 if bi % 2 == 0 else 0.20
			_emit_box_basis(st, Vector3(0.08, bh, 0.18), pos + b * Vector3(bx, row_y, 0.04), b, book_cols[(bi + int(row_y > 0.0)) % book_cols.size()])


func _build_hanging_brass_lantern(st_roof: SurfaceTool, st_ember: SurfaceTool, hang_pos: Vector3, drop_len: float) -> void:
	var lantern_c := hang_pos - Vector3(0.0, drop_len, 0.0)
	_emit_box(st_roof, Vector3(0.05, drop_len, 0.05), hang_pos - Vector3(0.0, drop_len * 0.5, 0.0), Vector3.ZERO, COL_IRON)
	_emit_box(st_roof, Vector3(0.28, 0.07, 0.28), lantern_c + Vector3(0.0, 0.16, 0.0), Vector3.ZERO, COL_BRASS)
	_emit_box(st_roof, Vector3(0.24, 0.06, 0.24), lantern_c - Vector3(0.0, 0.16, 0.0), Vector3.ZERO, COL_BRASS)
	for cx in [-0.10, 0.10]:
		for cz in [-0.10, 0.10]:
			_emit_box(st_roof, Vector3(0.04, 0.28, 0.04), lantern_c + Vector3(cx, 0.0, cz), Vector3.ZERO, COL_IRON)
	_emit_box(st_ember, Vector3(0.18, 0.24, 0.18), lantern_c, Vector3.ZERO, Color("#FFE28A"))


func _build_potted_plant(st: SurfaceTool, pos: Vector3, sc: float) -> void:
	# Multi-layered 0.04m-style terracotta pot + dark soil + staggered leafy voxel foliage + blossoms
	_emit_box(st, Vector3(0.34 * sc, 0.26 * sc, 0.34 * sc), pos + Vector3(0.0, 0.13 * sc, 0.0), Vector3.ZERO, Color("#A45632"))
	_emit_box(st, Vector3(0.40 * sc, 0.07 * sc, 0.40 * sc), pos + Vector3(0.0, 0.28 * sc, 0.0), Vector3.ZERO, Color("#BD693E"))
	_emit_box(st, Vector3(0.32 * sc, 0.03 * sc, 0.32 * sc), pos + Vector3(0.0, 0.32 * sc, 0.0), Vector3.ZERO, COL_WALNUT_DARK)
	_emit_box(st, Vector3(0.06 * sc, 0.54 * sc, 0.06 * sc), pos + Vector3(0.0, 0.56 * sc, 0.0), Vector3.ZERO, COL_OAK_MID)
	var leaf_clusters: Array[Array] = [
		[0.0, 0.46, 0.0, 0.28, 0.12, 0.28, 12.0, "#2F5829"],
		[-0.14, 0.56, 0.10, 0.20, 0.14, 0.18, 28.0, "#3F7A38"],
		[0.14, 0.58, -0.09, 0.20, 0.14, 0.18, -22.0, "#4E8D3F"],
		[0.08, 0.66, 0.14, 0.18, 0.14, 0.18, 40.0, "#589A46"],
		[-0.12, 0.70, -0.12, 0.18, 0.14, 0.18, -35.0, "#3F7A38"],
		[0.0, 0.80, 0.0, 0.24, 0.18, 0.24, 18.0, "#589A46"],
		[0.05, 0.94, 0.04, 0.15, 0.14, 0.15, 45.0, "#76A340"],
	]
	for lc in leaf_clusters:
		_emit_box(
			st,
			Vector3(float(lc[3]) * sc, float(lc[4]) * sc, float(lc[5]) * sc),
			pos + Vector3(float(lc[0]) * sc, float(lc[1]) * sc, float(lc[2]) * sc),
			Vector3(0.0, float(lc[6]), 0.0),
			Color(str(lc[7]))
		)
	_emit_box(st, Vector3(0.09 * sc, 0.09 * sc, 0.09 * sc), pos + Vector3(-0.11 * sc, 0.76 * sc, 0.11 * sc), Vector3.ZERO, Color("#DF738A"))
	_emit_box(st, Vector3(0.09 * sc, 0.09 * sc, 0.09 * sc), pos + Vector3(0.11 * sc, 0.72 * sc, -0.08 * sc), Vector3.ZERO, Color("#E3C14F"))


func _build_framed_rug(st: SurfaceTool, center_xz: Vector2, sz: Vector2, y_floor: float, fill_col: Color, border_col: Color) -> void:
	# Non-overlapping border frame strips (+0.028m) + inner center field (+0.014m) -> zero Z-fighting
	var bw := 0.16
	var ry := y_floor + 0.014
	var cx := center_xz.x
	var cz := center_xz.y
	var iw := maxf(0.20, sz.x - bw * 2.0)
	var id := maxf(0.20, sz.y - bw * 2.0)
	_emit_box(st, Vector3(sz.x, 0.028, bw), Vector3(cx, ry, cz - sz.y * 0.5 + bw * 0.5), Vector3.ZERO, border_col)
	_emit_box(st, Vector3(sz.x, 0.028, bw), Vector3(cx, ry, cz + sz.y * 0.5 - bw * 0.5), Vector3.ZERO, border_col)
	_emit_box(st, Vector3(bw, 0.028, id), Vector3(cx - sz.x * 0.5 + bw * 0.5, ry, cz), Vector3.ZERO, border_col)
	_emit_box(st, Vector3(bw, 0.028, id), Vector3(cx + sz.x * 0.5 - bw * 0.5, ry, cz), Vector3.ZERO, border_col)
	_emit_box(st, Vector3(iw, 0.014, id), Vector3(cx, y_floor + 0.007, cz), Vector3.ZERO, fill_col)


func _build_section_border(st: SurfaceTool, x0: float, x1: float, z0: float, z1: float, top_y: float, thick: float, main_col: Color, trim_col: Color) -> void:
	var t := BORDER_THICK
	var full_w := (x1 - x0) + t * 2.0
	var inner_d := z1 - z0
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	var ym := top_y - thick * 0.5
	_emit_box(st, Vector3(full_w, thick, t), Vector3(cx, ym, z0 - t * 0.5), Vector3.ZERO, main_col)
	_emit_box(st, Vector3(full_w, thick, t), Vector3(cx, ym, z1 + t * 0.5), Vector3.ZERO, main_col)
	_emit_box(st, Vector3(t, thick, inner_d), Vector3(x0 - t * 0.5, ym, cz), Vector3.ZERO, main_col)
	_emit_box(st, Vector3(t, thick, inner_d), Vector3(x1 + t * 0.5, ym, cz), Vector3.ZERO, main_col)
	# Lower bevel lip strictly below main band
	_emit_box(st, Vector3(full_w + 0.06, 0.06, t + 0.06), Vector3(cx, top_y - thick - 0.03, z0 - t * 0.5), Vector3.ZERO, trim_col)
	_emit_box(st, Vector3(full_w + 0.06, 0.06, t + 0.06), Vector3(cx, top_y - thick - 0.03, z1 + t * 0.5), Vector3.ZERO, trim_col)
	_emit_box(st, Vector3(t + 0.06, 0.06, inner_d), Vector3(x0 - t * 0.5, top_y - thick - 0.03, cz), Vector3.ZERO, trim_col)
	_emit_box(st, Vector3(t + 0.06, 0.06, inner_d), Vector3(x1 + t * 0.5, top_y - thick - 0.03, cz), Vector3.ZERO, trim_col)


# ---------------------------------------------------------------------------
# Route B Prop Loader (Strict scale = Vector3.ONE, AABB Grounded, Mild Fallback)
# ---------------------------------------------------------------------------
func _place_route_b_prop(
	prop_id: String,
	node_name: String,
	target_pos: Vector3,
	yaw_deg: float,
	parent: Node3D,
	solid_body: StaticBody3D,
	fallback_col_sz: Vector3
) -> Node3D:
	var glb_path := str(TAVERN_PROP_FILES.get(prop_id, "%s/%s_vox.glb" % [TAVERN_VOX_DIR, prop_id]))
	var inst := H.load_glb_node(glb_path)
	if inst == null:
		push_warning("[R23TavernInteriorBuilder] Route B GLB not ready yet: %s (deferred until asset-pipeline completes)" % glb_path)
		_prop_load_status[node_name] = {"id": prop_id, "path": glb_path, "loaded": false, "scale": [1.0, 1.0, 1.0]}
		if solid_body != null:
			_add_col_box(solid_body, fallback_col_sz, target_pos + Vector3(0.0, fallback_col_sz.y * 0.5, 0.0), Vector3(0.0, yaw_deg, 0.0))
		return null

	inst.name = node_name
	inst.scale = Vector3.ONE
	inst.rotation_degrees.y = yaw_deg
	parent.add_child(inst)
	H.prepare_route_b_instance(inst)
	_clean_tavern_prop_uv_and_materials(inst, prop_id)
	H.set_gi_mode_recursive(inst, GeometryInstance3D.GI_MODE_STATIC)

	var aabb := H.compute_node_aabb(inst)
	var center_off := Vector3(aabb.position.x + aabb.size.x * 0.5, aabb.position.y, aabb.position.z + aabb.size.z * 0.5)
	var rot_b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	inst.position = target_pos - rot_b * center_off

	var col_sz := Vector3(
		maxf(0.32, aabb.size.x * 0.90) if aabb.size.x > 0.1 else fallback_col_sz.x,
		maxf(0.45, aabb.size.y) if aabb.size.y > 0.1 else fallback_col_sz.y,
		maxf(0.32, aabb.size.z * 0.90) if aabb.size.z > 0.1 else fallback_col_sz.z
	)
	if solid_body != null:
		_add_col_box(solid_body, col_sz, target_pos + Vector3(0.0, col_sz.y * 0.5, 0.0), Vector3(0.0, yaw_deg, 0.0))

	_prop_load_status[node_name] = {
		"id": prop_id,
		"path": glb_path,
		"loaded": true,
		"scale": [1.0, 1.0, 1.0],
		"min_y": snappedf(target_pos.y, 0.001),
		"size": [snappedf(aabb.size.x, 0.01), snappedf(aabb.size.y, 0.01), snappedf(aabb.size.z, 0.01)],
	}
	return inst


func _clean_tavern_prop_uv_and_materials(root: Node3D, prop_id: String) -> void:
	# Eliminates noisy Hunyuan terracotta/crimson/chestnut quantization speckles on tavern wood/stone
	# by remapping vertex TEXCOORD_0 palette cells to clean warm oak/walnut/sandstone entries of palette_v5,
	# and enforces linear vertex AO + matte Lambert shading (zero harsh orange/red blotches).
	var is_fireplace := (prop_id == "r22_tav_fireplace")
	var is_bed := (prop_id == "r22_tav_guest_bed")
	var wood_remap := {
		9: 28,   # chestnut_dark -> walnut_timber (#643F27)
		10: 27,  # chestnut_mid -> oak_mid (#8F5E36)
		11: 26,  # chestnut_bright -> oak_light (#B88450)
		16: 28,  # auburn_mia -> walnut_timber
		31: 26,  # terracotta_bright -> oak_light
		32: 27,  # terracotta_mid -> oak_mid
		33: 28,  # terracotta_dark -> walnut_timber
	}
	var chimney_stone_remap := {
		9: 22,   # -> stone_cool_mid
		10: 21,  # -> sandstone_warm
		11: 20,  # -> paver_mid
		16: 22,
		31: 21,
		32: 22,
		33: 23,
	}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur := stack.pop_back() as Node
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				var src_mesh := mi.mesh
				var dst_mesh := ArrayMesh.new()
				for si in range(src_mesh.get_surface_count()):
					var arrays := src_mesh.surface_get_arrays(si)
					var mats: Material = mi.get_active_material(si)
					if arrays.size() > Mesh.ARRAY_TEX_UV and arrays[Mesh.ARRAY_TEX_UV] != null and arrays[Mesh.ARRAY_VERTEX] != null:
						var verts := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
						var uvs := (arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array).duplicate()
						for vi in range(uvs.size()):
							var uv := uvs[vi]
							var col_i := clampi(int(uv.x * 8.0), 0, 7)
							var row_i := clampi(int(uv.y * 8.0), 0, 7)
							var pidx := row_i * 8 + col_i
							var vpos := verts[vi]
							var new_idx := pidx
							if is_fireplace and vpos.y > 1.32:
								if chimney_stone_remap.has(pidx):
									new_idx = int(chimney_stone_remap[pidx])
							elif is_bed and pidx == 34:
								# Keep crimson blanket quilt only on central upper mattress
								if not (vpos.y > 0.36 and absf(vpos.x) < 0.56 and absf(vpos.z) < 0.80):
									new_idx = 28
							elif wood_remap.has(pidx):
								new_idx = int(wood_remap[pidx])
							elif not is_bed and pidx == 34:
								new_idx = 28
							if new_idx != pidx:
								var n_col := new_idx % 8
								var n_row := new_idx / 8
								uvs[vi] = Vector2((float(n_col) + 0.5) / 8.0, (float(n_row) + 0.5) / 8.0)
						arrays[Mesh.ARRAY_TEX_UV] = uvs
					dst_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
					if mats is StandardMaterial3D:
						var sm := (mats as StandardMaterial3D).duplicate() as StandardMaterial3D
						sm.albedo_color = Color(0.98, 0.99, 1.00, 1.0)
						sm.vertex_color_is_srgb = false
						sm.roughness = 0.92
						sm.metallic = 0.0
						sm.metallic_specular = 0.08
						sm.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
						sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
						dst_mesh.surface_set_material(si, sm)
				mi.mesh = dst_mesh
				for si in range(dst_mesh.get_surface_count()):
					mi.set_surface_override_material(si, dst_mesh.surface_get_material(si))
		for ch in cur.get_children():
			stack.append(ch)


func _spawn_chibi_npc(
	npc_id: String,
	npc_name: String,
	chibi_filename: String,
	fallback_path: String,
	local_pos: Vector3,
	facing_deg: float,
	target_h: float,
	line: String,
	floor_id: String,
	y_base: float,
	parent: Node3D,
	resolved_origin: Vector3
) -> Node3D:
	var glb_path := VILLAGER_CHIBI_DIR.path_join(chibi_filename)
	var vis := H.load_glb_node(glb_path)
	if vis == null and not fallback_path.is_empty():
		glb_path = fallback_path
		vis = H.load_glb_node(glb_path)

	var npc_root := Node3D.new()
	npc_root.name = "IndoorNPC_" + npc_id
	npc_root.position = local_pos
	npc_root.rotation_degrees.y = facing_deg
	parent.add_child(npc_root)

	if vis != null:
		vis.name = "Visual"
		npc_root.add_child(vis)
		VoxelTownBuilderScript.apply_voxel_material_standards(vis, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
		var ab := H.compute_node_aabb(vis)
		if ab.size.y > 0.1:
			var sc := target_h / ab.size.y
			vis.scale = Vector3.ONE * sc
			vis.position.y = -ab.position.y * sc
	else:
		push_warning("[R23TavernInteriorBuilder] Missing chibi NPC model for %s: %s" % [npc_id, glb_path])

	var sb := StaticBody3D.new()
	sb.name = "IndoorNPCCol_" + npc_id
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.34
	cyl.height = 1.55
	cs.shape = cyl
	cs.position = Vector3(0.0, 0.78, 0.0)
	sb.add_child(cs)
	npc_root.add_child(sb)

	_indoor_npcs.append({
		"id": npc_id,
		"name": npc_name,
		"glb_path": glb_path,
		"floor_id": floor_id,
		"floor_y": y_base,
		"local_pos": local_pos,
		"world_pos": resolved_origin + local_pos,
		"facing_deg": facing_deg,
		"line": line,
		"node": npc_root,
	})
	return npc_root


func _setup_stairs_and_camera_contracts(resolved_origin: Vector3) -> void:
	var climb_local: Array[Vector3] = [
		Vector3(-0.80, 0.0, 3.60),
		Vector3(2.20, 0.0, 3.80),
		Vector3(4.30, 0.0, 4.10),
		Vector3(4.30, 0.0, 3.40),
		Vector3(4.30, 1.80, 0.40),
		Vector3(4.30, FLOOR_2F_Y, -2.60),
		Vector3(4.30, FLOOR_2F_Y, -3.70),
		Vector3(2.40, FLOOR_2F_Y, -3.20),
	]
	var climb_world: Array[Vector3] = []
	for p in climb_local:
		climb_world.append(resolved_origin + p)

	_stairs_test_specs.append({
		"id": "S15_Tavern_1F_to_2F",
		"tier": "interior",
		"from_floor": "1F",
		"to_floor": "2F",
		"p_bottom": Vector3(4.30, 0.0, 3.40),
		"p_top": Vector3(4.30, FLOOR_2F_Y, -2.60),
		"p_bottom_world": resolved_origin + Vector3(4.30, 0.0, 3.40),
		"p_top_world": resolved_origin + Vector3(4.30, FLOOR_2F_Y, -2.60),
		"width_m": 1.70,
		"slope_deg": 30.96,
		"climb_waypoints_local": climb_local,
		"climb_waypoints_world": climb_world,
	})

	# Exact concept-art diorama camera poses: pitch = -33 deg, yaw = +45 deg (SE looking NW)
	var yaw_r := deg_to_rad(45.0)
	var pitch_r := deg_to_rad(-33.0)
	var back_dir := Vector3(sin(yaw_r) * cos(pitch_r), -sin(pitch_r), cos(yaw_r) * cos(pitch_r)).normalized()

	var f1 := Vector3(-0.35, 1.25, -0.20)
	var d1 := 14.8
	_concept_cameras["1F"] = {
		"pitch_deg": -33.0,
		"yaw_deg": 45.0,
		"fov_deg": 42.0,
		"dist_m": d1,
		"focus_local": f1,
		"focus_world": resolved_origin + f1,
		"cam_pos_local": f1 + back_dir * d1,
		"cam_pos_world": resolved_origin + f1 + back_dir * d1,
	}

	var f2 := Vector3(-0.35, FLOOR_2F_Y + 1.45, -0.20)
	var d2 := 15.2
	_concept_cameras["2F"] = {
		"pitch_deg": -33.0,
		"yaw_deg": 45.0,
		"fov_deg": 42.0,
		"dist_m": d2,
		"focus_local": f2,
		"focus_world": resolved_origin + f2,
		"cam_pos_local": f2 + back_dir * d2,
		"cam_pos_world": resolved_origin + f2 + back_dir * d2,
	}


# ---------------------------------------------------------------------------
# Low-Level Helpers (CW SurfaceTool, Colliders, Lights)
# ---------------------------------------------------------------------------
func _add_omni(parent: Node3D, lname: String, pos: Vector3, col: Color, energy: float, range_m: float, atten: float) -> OmniLight3D:
	var lt := OmniLight3D.new()
	lt.name = lname
	lt.position = pos
	lt.light_color = col
	lt.light_energy = energy
	lt.omni_range = range_m
	lt.omni_attenuation = atten
	lt.shadow_enabled = false
	parent.add_child(lt)
	return lt


func _add_col_box(sb: StaticBody3D, size: Vector3, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = pos
	cs.rotation_degrees = rot_deg
	sb.add_child(cs)


func _add_col_box_basis(sb: StaticBody3D, size: Vector3, pos: Vector3, basis: Basis) -> void:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.transform = Transform3D(basis, pos)
	sb.add_child(cs)


func _begin_st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


func _commit_st(
	st: SurfaceTool,
	mesh_name: String,
	parent: Node3D,
	mat: Material,
	shadow_mode: GeometryInstance3D.ShadowCastingSetting,
	gi_mode: GeometryInstance3D.GIMode
) -> MeshInstance3D:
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


func _emit_box(st: SurfaceTool, sz: Vector3, center: Vector3, rot_deg: Vector3, col: Color) -> void:
	var basis := Basis.IDENTITY
	if rot_deg != Vector3.ZERO:
		basis = Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z)))
	_emit_box_basis(st, sz, center, basis, col)


func _emit_box_basis(st: SurfaceTool, sz: Vector3, center: Vector3, basis: Basis, col: Color) -> void:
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
	var lin_col := col.srgb_to_linear()
	var xf := Transform3D(basis, center)
	for q_v in QUADS:
		var q := q_v as Array
		var nrm: Vector3 = (basis * (q[4] as Vector3)).normalized()
		var v0: Vector3 = xf * ((CORNERS[int(q[0])] as Vector3) * sz)
		var v1: Vector3 = xf * ((CORNERS[int(q[1])] as Vector3) * sz)
		var v2: Vector3 = xf * ((CORNERS[int(q[2])] as Vector3) * sz)
		var v3: Vector3 = xf * ((CORNERS[int(q[3])] as Vector3) * sz)
		st.set_color(lin_col)
		st.set_normal(nrm)
		st.add_vertex(v0)
		st.add_vertex(v1)
		st.add_vertex(v2)
		st.add_vertex(v0)
		st.add_vertex(v2)
		st.add_vertex(v3)


func _dedupe_sorted(vals: Array[float], eps: float) -> Array[float]:
	var s := vals.duplicate()
	s.sort()
	var out: Array[float] = []
	for v in s:
		if out.is_empty() or absf(v - out[out.size() - 1]) > eps:
			out.append(v)
	return out
