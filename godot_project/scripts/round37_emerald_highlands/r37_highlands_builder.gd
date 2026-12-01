extends R36OutskirtsBuilder
class_name R37HighlandsBuilder

## Round 37 Windchime Emerald Valley & Cloudcliff Highlands Builder (`z = -290..-458m`).
## - Preserves 100% of R34/R36 Bridge + Zones 1..5, chests, NPCs, and 0 Z-fighting.
## - Seamlessly parts the North Pass barrier (`z = -290, x in [-5.0, +5.0]`) and links
##   via wide walkable stone gateway ramp into 4 multi-tier highland zones (`Y = 11.4..26.0m`):
##     * Zone 6: Wind-Carved Canyon Gate & Wayfarer Campfire Outpost (`Y = 14.0m`)
##     * Zone 7: Emerald Alpine Pool (`Y = 11.4m`), +24m->11.4m Waterfall & Lakeside Pavilion (`Y = 12.6m`)
##     * Zone 8: Amber & Sky-Blue Windbell Flower Terraces (`14 -> 17.5 -> 21.0m`) & Highland Windmill
##     * Zone 9: Cloudcliff Windbell Altar (`+26.0m`, open Boss Arena + Bronze Sacred Windbell Arch)
## - Adds 8 interactive hinged chests (`r37_chest_01..08`), Ranger NPC, campfire rest & altar anchors,
##   continuous perimeter cliff walls (`x = +-92, z = -462`), and distance culling.

const H_BASE_Y: float = 14.00
const H_POOL_BED_Y: float = 9.80
const H_WATER_Y: float = 11.40
const H_PAVILION_Y: float = 12.60
const H_T1_Y: float = 14.00
const H_T2_Y: float = 17.50
const H_T3_Y: float = 21.00
const H_Z9_MID_Y: float = 22.00
const H_Z9_ALTAR_Y: float = 26.00
const H_CLIFF_TOP_Y: float = 29.00
const H_FOUNDATION_Y: float = 0.00

var _highland_windmill_rotor: Node3D = null
var _sacred_windbell_pivot: Node3D = null
var _r37_foliage_chunks: Array[MultiMeshInstance3D] = []
var _r37_foliage_visible: bool = true

var _r37_amber_flower_count: int = 0
var _r37_sky_flower_count: int = 0
var _r37_grass_count: int = 0
var _r37_chest_count: int = 0
var _r37_tree_count: int = 0


func _clear_state() -> void:
	super._clear_state()
	_highland_windmill_rotor = null
	_sacred_windbell_pivot = null
	_r37_foliage_chunks.clear()
	_r37_foliage_visible = true
	_r37_amber_flower_count = 0
	_r37_sky_flower_count = 0
	_r37_grass_count = 0
	_r37_chest_count = 0
	_r37_tree_count = 0


func build_all() -> void:
	super.build_all()
	if _root == null or _mats == null:
		return
	_open_r34_north_pass_for_highlands()
	_build_r37_highlands_terrain()
	_build_r37_zone6_canyon_gate_and_outpost()
	_build_r37_zone7_emerald_waterfall_and_pavilion()
	_build_r37_zone8_flower_terraces_and_windmill()
	_build_r37_zone9_cloudcliff_windbell_altar()
	_build_r37_perimeters_and_trees()
	_build_r37_windbell_flower_multimesh()
	_build_r37_treasure_chests_and_anchors()


func step_animations(dt: float, elapsed: float = 0.0) -> void:
	super.step_animations(dt, elapsed)
	var step_dt: float = clampf(dt, 0.0, 0.1)
	if _highland_windmill_rotor != null and is_instance_valid(_highland_windmill_rotor):
		_highland_windmill_rotor.rotate_z(deg_to_rad(-22.0) * step_dt)
	if _sacred_windbell_pivot != null and is_instance_valid(_sacred_windbell_pivot):
		_sacred_windbell_pivot.rotation_degrees.x = sin(_anim_t * 1.45) * 4.5
		_sacred_windbell_pivot.rotation_degrees.z = cos(_anim_t * 1.12) * 2.2


func update_distance_culling(player_pos: Vector3) -> void:
	super.update_distance_culling(player_pos)
	var want_r37: bool = (player_pos.z <= -205.0)
	if want_r37 != _r37_foliage_visible:
		_r37_foliage_visible = want_r37
		for mmi: MultiMeshInstance3D in _r37_foliage_chunks:
			if mmi != null and is_instance_valid(mmi):
				mmi.visible = want_r37


func sample_ground_y(x: float, z: float) -> float:
	if z >= -290.00:
		return super.sample_ground_y(x, z)

	# Pass Gateway Ramp: z = -290.00 -> -296.00, x in [-5.0, +5.0], Y = 12.50 -> 14.00
	if absf(x) <= 5.00 and z >= -296.00:
		var tg: float = clampf((-290.00 - z) / 6.00, 0.0, 1.0)
		return lerpf(PASS_Y, H_BASE_Y, tg)

	# Zone 9: Cloudcliff Altar (+26.0m), Mid Landing (+22.0m), Lower & Upper Grand Stairs
	if z <= -406.00 and absf(x) <= 38.00:
		return H_Z9_ALTAR_Y
	if z >= -406.00 and z <= -399.00 and absf(x) <= 8.05:
		var tu: float = clampf((-399.00 - z) / 7.00, 0.0, 1.0)
		return lerpf(H_Z9_MID_Y, H_Z9_ALTAR_Y, tu)
	if z >= -399.00 and z <= -394.00 and absf(x) <= 16.00:
		return H_Z9_MID_Y
	if z >= -394.00 and z <= -382.00 and absf(x) <= 8.05:
		var tl: float = clampf((-382.00 - z) / 12.00, 0.0, 1.0)
		return lerpf(H_BASE_Y, H_Z9_MID_Y, tl)

	# Zone 8: Flower Sea Terraces (T1=14.0 -> T2=17.5 -> T3=21.0) + Jumpable Overlook Ledges
	if x >= -83.50 and x <= -75.00 and z >= -346.00 and z <= -338.00:
		return 22.60 if x <= -77.50 else 21.80
	if x >= -48.00 and x <= -38.00 and z >= -370.00 and z <= -362.00:
		var t23: float = clampf((-38.00 - x) / 10.00, 0.0, 1.0)
		return lerpf(H_T2_Y, H_T3_Y, t23)
	if (x <= -48.00 and z >= -406.00 and z <= -360.00) or (x <= -60.00 and z >= -360.00 and z <= -328.00):
		return H_T3_Y
	if x >= -30.00 and x <= -20.00 and z >= -348.00 and z <= -340.00:
		var t12: float = clampf((-20.00 - x) / 10.00, 0.0, 1.0)
		return lerpf(H_T1_Y, H_T2_Y, t12)
	if (x >= -60.00 and x <= -30.00 and z >= -360.00 and z <= -328.00) or (x >= -48.00 and x <= -30.00 and z >= -404.00 and z <= -360.00):
		return H_T2_Y
	if x <= -12.00 and z >= -404.00 and z <= -328.00:
		return H_T1_Y

	# Zone 7: Timber Arch Footbridge, Lakeside Pavilion, Stepping Causeways, Emerald Lakebed & Shoreline
	if x >= 42.40 and x <= 53.60 and z >= -369.60 and z <= -358.40:
		return H_PAVILION_Y + 0.025
	if x >= 30.00 and x <= 42.40 and z >= -366.20 and z <= -361.80:
		var tb: float = clampf((x - 30.00) / 12.40, 0.0, 1.0)
		return H_PAVILION_Y + 0.72 * sin(tb * PI)
	if x >= 22.00 and x <= 30.00 and z >= -366.60 and z <= -361.40:
		var tc: float = clampf((x - 22.00) / 8.00, 0.0, 1.0)
		return lerpf(H_BASE_Y, H_PAVILION_Y, tc)
	if x >= 45.60 and x <= 50.40 and z >= -386.50 and z <= -369.60:
		return lerpf(H_PAVILION_Y, H_BASE_Y, clampf((-369.60 - z) / 16.90, 0.0, 1.0))
	if x >= 32.00 and x <= 44.00 and z >= -334.00 and z <= -328.00:
		var td: float = clampf((-328.00 - z) / 6.00, 0.0, 1.0)
		return lerpf(H_BASE_Y, H_PAVILION_Y, td)
	if x >= 28.00 and x <= 78.00 and z >= -394.00 and z <= -340.00:
		return H_POOL_BED_Y
	if x >= 12.00 and x <= 28.00 and z >= -382.00 and z <= -340.00:
		var ts: float = clampf((x - 16.00) / 12.00, 0.0, 1.0)
		return lerpf(H_BASE_Y, H_PAVILION_Y, ts)
	if x >= 58.00 and x <= 76.00 and z >= -404.00 and z <= -384.00:
		return H_BASE_Y

	# Zone 6 Central Highland Road
	if absf(x) <= 4.20 and z >= -382.00 and z <= -296.00:
		return H_BASE_Y + 0.025
	return H_BASE_Y


func get_outskirts_stats() -> Dictionary:
	var stats: Dictionary = super.get_outskirts_stats()
	stats["zones_built"] = 9
	stats["highlands_chests"] = _r37_chest_count
	stats["highlands_amber_flowers"] = _r37_amber_flower_count
	stats["highlands_sky_flowers"] = _r37_sky_flower_count
	stats["highlands_grass_tufts"] = _r37_grass_count
	stats["trees"] = _tree_count + _r37_tree_count
	stats["north_pass_opened"] = true
	return stats


# ---------------------------------------------------------------------------
# 1. Seamlessly Open R34 North Pass (`z = -290, x in [-5, +5]`)
# ---------------------------------------------------------------------------
func _open_r34_north_pass_for_highlands() -> void:
	var z5: Node = _root.get_node_or_null("Zone5_NorthPassAndPerimeters")
	if z5 != null:
		var to_remove: Array[Node] = []
		for ch: Node in z5.get_children():
			var nm: String = String(ch.name)
			if nm.begins_with("NorthPassEndRail") or nm.begins_with("PassBarrierBoulder_"):
				to_remove.append(ch)
		for rm: Node in to_remove:
			z5.remove_child(rm)
			rm.queue_free()

	for ai: int in range(_audit_items.size() - 1, -1, -1):
		var id_s: String = str((_audit_items[ai] as Dictionary).get("id", ""))
		if "passbarrierboulder" in id_s or "pass_barrier_boulder" in id_s or "north_pass_end" in id_s:
			_audit_items.remove_at(ai)

	for ia: Dictionary in _interact_anchors:
		if str(ia.get("id", "")) == "outskirts_north_pass_exit":
			ia["label"] = "[E] 北境石关路标 · 前往风鸣翠谷与云崖高地"
			ia["line"] = "石关前方山道已被打通：顺着这条古驿坡道向北即可无缝步入「风鸣翠谷与云崖高地」，探索双峡哨站、翡翠溪瀑、琥珀花海与山巅风神祭坛！"


func _remap_r37_slab_world_uv(mi: MeshInstance3D, tile_m: float) -> void:
	_remap_slab_mesh_world_uv(mi, tile_m)


func _add_r37_box_uv(
	parent: Node3D, node_name: String,
	x0: float, x1: float, z0: float, z1: float, y_bot: float, y_top: float,
	tex_key: String, tile_m: float, tint: Color, col_layer: int, world_uv: bool = true
) -> MeshInstance3D:
	var mi: MeshInstance3D = _add_grounded_box(parent, node_name, x0, x1, z0, z1, y_bot, y_top, tex_key, tile_m, tint, col_layer)
	if world_uv:
		_remap_r37_slab_world_uv(mi, tile_m)
	return mi


func _add_r37_grass_cliff_box(
	parent: Node3D, node_name: String,
	x0: float, x1: float, z0: float, z1: float, y_bot: float, y_top: float,
	tint: Color, col_layer: int = LAYER_WALKABLE, rock_tex: String = "r36_outskirts_cliff_rock"
) -> void:
	# 0.36m walkable grass turf crown + recessed solid cliff-rock retaining body (`0.04m` inset -> 0 ZF, 0 stretched green walls!)
	var turf_bot: float = maxf(y_bot, y_top - 0.36)
	_add_r37_box_uv(parent, node_name, x0, x1, z0, z1, turf_bot, y_top, "r36_outskirts_meadow_grass", 4.4, tint, col_layer, true)
	if y_top - y_bot > 0.48 and (x1 - x0) > 0.24 and (z1 - z0) > 0.24:
		_add_r37_box_uv(
			parent, node_name + "_RockMass",
			x0 + 0.04, x1 - 0.04, z0 + 0.04, z1 - 0.04,
			y_bot, y_top - 0.04, rock_tex, 4.6, Color(0.88, 0.89, 0.86), LAYER_SOLID, true
		)


func _add_r37_grass_cliff_sloped_x(
	parent: Node3D, node_name: String,
	x_west: float, x_east: float, z_north: float, z_south: float,
	y_top_w: float, y_top_e: float, y_bot_w: float, y_bot_e: float,
	tex_key: String, tile_m: float, tint: Color, col_layer: int = LAYER_WALKABLE
) -> void:
	var cap_bw: float = maxf(y_bot_w, y_top_w - 0.38)
	var cap_be: float = maxf(y_bot_e, y_top_e - 0.38)
	_add_sloped_x_slab(
		parent, node_name,
		x_west, x_east, z_north, z_south, y_top_w, y_top_e, cap_bw, cap_be,
		tex_key, tile_m, tint, col_layer
	)
	if minf(y_top_w - y_bot_w, y_top_e - y_bot_e) > 0.50:
		_add_sloped_x_slab(
			parent, node_name + "_UnderSlab",
			x_west + 0.04, x_east - 0.04, z_north + 0.04, z_south - 0.04,
			y_top_w - 0.04, y_top_e - 0.04, y_bot_w, y_bot_e,
			"r36_outskirts_cliff_rock", 4.6, Color(0.88, 0.89, 0.86), LAYER_SOLID
		)


# ---------------------------------------------------------------------------
# 2. Disjoint Multi-Tier Highland Terrain (`z = -290.04..-462.0`, 0 Z-fighting!)
# ---------------------------------------------------------------------------
func _build_r37_highlands_terrain() -> void:
	var g: Node3D = _make_group("R37_HighlandsTerrain")

	# Pass Gateway Ramp (`z = -290.04..-296.00`, `x = -4.96..+4.96`, `12.50m -> 14.00m`)
	_add_sloped_z_slab(
		g, "R37_PassGateway_Ramp",
		-4.96, 4.96, -290.04, -296.00, PASS_Y, H_BASE_Y, H_FOUNDATION_Y, H_FOUNDATION_Y,
		"r36_outskirts_cobble_road", 3.8, Color(1.01, 0.99, 0.95), LAYER_WALKABLE
	)
	for sgn_gc: float in [-1.0, 1.0]:
		_add_sloped_z_slab(
			g, "R37_PassGateway_Guardrail_%s" % ("W" if sgn_gc < 0.0 else "E"),
			sgn_gc * 5.20 - 0.20, sgn_gc * 5.20 + 0.20, -290.04, -296.00,
			PASS_Y + 0.85, H_BASE_Y + 0.85, PASS_Y - 0.20, H_BASE_Y - 0.20,
			"r36_ruins_carved_stone", 2.8, Color(0.94, 0.92, 0.87), LAYER_SOLID | LAYER_GUARDRAIL
		)
	# Recessed cobble transition fill at z = -290.02 (y = PASS_Y - 0.025 -> 0 ZF!)
	_add_r37_box_uv(g, "R37_SeamFill_PassJoin", -4.40, 4.40, -290.08, -289.96, PASS_Y - 0.16, PASS_Y - 0.025, "r36_outskirts_cobble_road", 3.8, Color(1.0, 0.98, 0.94), 0, true)

	# Zone 6 Canyon Wing Cliffs (`z = -290.04..-296.00`, clear of central [-5, +5]) + Stepped Canyon Shoulders
	for sgn_cw: float in [-1.0, 1.0]:
		var ctag: String = "W" if sgn_cw < 0.0 else "E"
		var cx0: float = -24.00 if sgn_cw < 0.0 else 5.44
		var cx1: float = -5.44 if sgn_cw < 0.0 else 24.00
		_add_r37_box_uv(g, "R37_CanyonPassCliff_%s" % ctag, cx0, cx1, -296.00, -290.04, H_FOUNDATION_Y, 17.60, "r36_outskirts_cliff_rock", 4.6, Color(0.88, 0.87, 0.83), LAYER_SOLID)

	# Zone 6 Valley Floor (`z = -296.04..-328.00`, `x = -24..+24`, Y = 14.0m) + Central Highland Road to Zone 9
	_add_r37_box_uv(g, "R37_Z6_MainRoad_Plaza", -4.20, 4.20, -381.96, -296.04, H_FOUNDATION_Y, H_BASE_Y + 0.025, "r36_outskirts_cobble_road", 3.8, Color(1.01, 0.99, 0.95), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z6_WestMeadow_Ground", -24.00, -4.24, -328.00, -296.04, H_FOUNDATION_Y, H_BASE_Y, Color(0.98, 1.02, 0.94), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z6_EastMeadow_Ground",  4.24,  24.00, -328.00, -296.04, H_FOUNDATION_Y, H_BASE_Y, Color(0.98, 1.02, 0.94), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z6_SpineWest_Ground", -12.00, -4.24, -381.96, -328.04, H_FOUNDATION_Y, H_BASE_Y, Color(0.98, 1.02, 0.94), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z6_SpineEast_Ground",  4.24,  12.00, -381.96, -328.04, H_FOUNDATION_Y, H_BASE_Y, Color(0.98, 1.02, 0.94), LAYER_WALKABLE)

	# Zone 7 South Approach & East Emerald Lake / Waterfall Terraces (`x = +12.04..+88.00`)
	_add_r37_grass_cliff_box(g, "R37_Z7_SouthApproach_Ground", 24.04, 88.00, -328.00, -290.04, H_FOUNDATION_Y, H_BASE_Y, Color(0.97, 1.02, 0.93), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z7_WestShoreFlat_Ground", 12.04, 21.96, -381.96, -328.04, H_FOUNDATION_Y, H_BASE_Y, Color(0.97, 1.02, 0.93), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z7_WestShoreRim_Ground",  22.00, 27.96, -340.00, -328.04, H_FOUNDATION_Y, H_BASE_Y, Color(0.97, 1.02, 0.93), LAYER_WALKABLE)
	_add_sloped_z_slab(
		g, "R37_Z7_LakeApproach_Ramp",
		32.00, 44.00, -328.04, -334.00, H_BASE_Y, H_PAVILION_Y, H_FOUNDATION_Y, H_FOUNDATION_Y,
		"r36_outskirts_dirt_edge", 3.6, Color(0.96, 0.94, 0.88), LAYER_WALKABLE
	)
	_add_r37_grass_cliff_box(g, "R37_Z7_SouthLakeRim_Ground", 28.00, 78.00, -339.96, -334.04, H_FOUNDATION_Y, H_PAVILION_Y, Color(0.96, 1.00, 0.92), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z7_SouthEastBank_Ground", 44.04, 78.00, -334.00, -328.04, H_FOUNDATION_Y, H_BASE_Y, Color(0.97, 1.02, 0.93), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z7_SouthWestCorner_Ground", 28.00, 31.96, -334.00, -328.04, H_FOUNDATION_Y, H_BASE_Y, Color(0.97, 1.02, 0.93), LAYER_WALKABLE)

	# Emerald Lakebed (`x = +28..+78, z = -394..-340, y = 9.80m`) + North Waterfall Shelf + East Cliff Wall
	_add_r37_box_uv(g, "R37_Z7_LakeBed_Ground", 28.00, 78.00, -394.00, -340.00, H_FOUNDATION_Y, H_POOL_BED_Y, "water_stone_moss", 3.8, Color(0.56, 0.68, 0.64), LAYER_WALKABLE)
	_add_r37_grass_cliff_sloped_x(
		g, "R37_Z7_WestShoreRamp_S",
		22.00, 27.96, -361.46, -340.04, H_BASE_Y, H_PAVILION_Y, H_FOUNDATION_Y, H_FOUNDATION_Y,
		"r36_outskirts_meadow_grass", 4.4, Color(0.96, 1.00, 0.92), LAYER_WALKABLE
	)
	_add_r37_grass_cliff_sloped_x(
		g, "R37_Z7_WestShoreRamp_N",
		22.00, 27.96, -381.96, -366.54, H_BASE_Y, H_PAVILION_Y, H_FOUNDATION_Y, H_FOUNDATION_Y,
		"r36_outskirts_meadow_grass", 4.4, Color(0.96, 1.00, 0.92), LAYER_WALKABLE
	)
	_add_r37_grass_cliff_box(g, "R37_Z7_NorthShore_Ground", 16.04, 78.00, -405.96, -394.04, H_FOUNDATION_Y, H_BASE_Y, Color(0.97, 1.02, 0.93), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z7_WestNorthPocket_Ground", 12.04, 27.96, -394.00, -382.00, H_FOUNDATION_Y, H_BASE_Y, Color(0.97, 1.02, 0.93), LAYER_WALKABLE)
	_add_r37_box_uv(g, "R37_Z7_WaterfallCliff_East", 78.04, 88.00, -405.96, -328.04, H_FOUNDATION_Y, 24.40, "r36_outskirts_cliff_rock", 4.8, Color(0.86, 0.88, 0.85), LAYER_SOLID)
	_add_r37_box_uv(g, "R37_Z7_WaterfallHead_Shelf", 71.20, 78.00, -379.50, -372.50, 22.80, 24.20, "r36_outskirts_cliff_rock", 4.4, Color(0.84, 0.88, 0.86), LAYER_SOLID)

	# Zone 8 Amber & Sky-Blue Windbell Flower Sea Terraces (`x = -88.00..-12.04`) — 0 stretched green cliff drops!
	_add_r37_grass_cliff_box(g, "R37_Z8_SouthApproach_Ground", -88.00, -24.04, -328.00, -290.04, H_FOUNDATION_Y, H_BASE_Y, Color(0.98, 1.02, 0.94), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z8_Terrace1_South_Ground", -29.96, -12.04, -340.00, -328.04, H_FOUNDATION_Y, H_T1_Y, Color(0.99, 1.03, 0.92), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z8_Terrace1_Mid_Ground",   -19.96, -12.04, -348.00, -340.04, H_FOUNDATION_Y, H_T1_Y, Color(0.99, 1.03, 0.92), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z8_Terrace1_North_Ground", -29.96, -16.04, -405.96, -348.04, H_FOUNDATION_Y, H_T1_Y, Color(0.99, 1.03, 0.92), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z8_Terrace1_EastWing_Ground", -16.00, -12.04, -394.00, -348.04, H_FOUNDATION_Y, H_T1_Y, Color(0.99, 1.03, 0.92), LAYER_WALKABLE)

	# Terrace 2 (`17.50m`) + Ramp 1->2 (`x = -30..-20, z = -348..-340`)
	_add_r37_grass_cliff_sloped_x(
		g, "R37_Z8_Ramp12_Ramp",
		-29.96, -20.00, -348.00, -340.04, H_T2_Y, H_T1_Y, H_FOUNDATION_Y, H_FOUNDATION_Y,
		"r36_outskirts_dirt_edge", 3.6, Color(0.98, 0.95, 0.86), LAYER_WALKABLE
	)
	_add_r37_grass_cliff_box(g, "R37_Z8_Terrace2_South_Ground", -59.96, -30.00, -359.96, -328.04, H_FOUNDATION_Y, H_T2_Y, Color(1.01, 1.04, 0.91), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z8_Terrace2_MidA_Ground",  -47.96, -30.00, -361.96, -360.00, H_FOUNDATION_Y, H_T2_Y, Color(1.01, 1.04, 0.91), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z8_Terrace2_MidB_Ground",  -37.96, -30.00, -370.00, -362.00, H_FOUNDATION_Y, H_T2_Y, Color(1.01, 1.04, 0.91), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z8_Terrace2_North_Ground", -47.96, -30.00, -405.96, -370.04, H_FOUNDATION_Y, H_T2_Y, Color(1.01, 1.04, 0.91), LAYER_WALKABLE)

	# Terrace 3 (`21.00m`, holds Windmill at (-56, 21, -382)) + Ramp 2->3 (`x = -48..-38, z = -370..-362`)
	_add_r37_grass_cliff_sloped_x(
		g, "R37_Z8_Ramp23_Ramp",
		-47.96, -38.00, -370.00, -362.00, H_T3_Y, H_T2_Y, H_FOUNDATION_Y, H_FOUNDATION_Y,
		"r36_outskirts_dirt_edge", 3.6, Color(0.98, 0.95, 0.86), LAYER_WALKABLE
	)
	_add_r37_grass_cliff_box(g, "R37_Z8_Terrace3_West_Ground",  -88.00, -60.00, -359.96, -328.04, H_FOUNDATION_Y, H_T3_Y, Color(1.03, 1.05, 0.90), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z8_Terrace3_Mill_Ground",  -88.00, -48.00, -405.96, -360.00, H_FOUNDATION_Y, H_T3_Y, Color(1.03, 1.05, 0.90), LAYER_WALKABLE)

	# Zone 9 Grand Stair Ascent (`z = -382..-406`) + Mid Landing (`Y = 22.0m`) + Monumental Cloudcliff Altar (`Y = 26.0m`)
	_add_r37_box_uv(g, "R37_Z9_StairMid_Plaza", -16.00, 16.00, -398.96, -394.04, H_FOUNDATION_Y, H_Z9_MID_Y, "r36_ruins_flagstone_weathered", 4.0, Color(0.99, 0.97, 0.92), LAYER_WALKABLE)
	_add_r37_box_uv(g, "R37_Z9_SideCliff_W", -88.00, -38.04, -456.00, -406.04, H_FOUNDATION_Y, H_Z9_ALTAR_Y, "r36_outskirts_cliff_rock", 4.8, Color(0.88, 0.89, 0.86), LAYER_SOLID)
	_add_r37_box_uv(g, "R37_Z9_SideCliff_E",  38.04,  88.00, -456.00, -406.04, H_FOUNDATION_Y, H_Z9_ALTAR_Y, "r36_outskirts_cliff_rock", 4.8, Color(0.88, 0.89, 0.86), LAYER_SOLID)
	_add_r37_grass_cliff_box(g, "R37_Z9_LowerFlank_W", -12.00, -8.68, -394.00, -382.00, H_FOUNDATION_Y, H_BASE_Y, Color(0.97, 1.01, 0.93), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z9_LowerFlank_E",   8.68, 12.00, -394.00, -382.00, H_FOUNDATION_Y, H_BASE_Y, Color(0.97, 1.01, 0.93), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z9_StairFlank_Ground_W", -16.00, -8.68, -405.96, -399.04, H_FOUNDATION_Y, H_BASE_Y, Color(0.96, 1.00, 0.92), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z9_StairFlank_Ground_E",   8.68, 16.00, -405.96, -399.04, H_FOUNDATION_Y, H_BASE_Y, Color(0.96, 1.00, 0.92), LAYER_WALKABLE)
	_add_r37_box_uv(g, "R37_Z9_AltarCourtyard_Plaza", -24.00, 24.00, -452.00, -406.04, H_FOUNDATION_Y, H_Z9_ALTAR_Y, "r36_ruins_flagstone_weathered", 4.0, Color(1.01, 0.99, 0.94), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z9_AltarWingW_Ground", -38.00, -24.04, -456.00, -406.04, H_FOUNDATION_Y, H_Z9_ALTAR_Y, Color(0.97, 1.01, 0.92), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z9_AltarWingE_Ground",  24.04,  38.00, -456.00, -406.04, H_FOUNDATION_Y, H_Z9_ALTAR_Y, Color(0.97, 1.01, 0.92), LAYER_WALKABLE)
	_add_r37_grass_cliff_box(g, "R37_Z9_AltarNorth_Ground", -24.00,  24.00, -456.00, -452.04, H_FOUNDATION_Y, H_Z9_ALTAR_Y, Color(0.97, 1.01, 0.92), LAYER_WALKABLE)

	# Open +26m North Cliff Drop (`H_Z9_ALTAR_Y - 0.04 = 25.96m` so sky & distant Alpine Peaks shine past Altar!) + Craggy Side Buttresses
	_add_r37_box_uv(g, "R37_PerimeterCliff_North", -92.00, 92.00, -462.00, -456.04, H_FOUNDATION_Y, H_Z9_ALTAR_Y - 0.04, "r36_outskirts_cliff_rock", 5.0, Color(0.84, 0.86, 0.84), LAYER_SOLID)
	_add_r37_box_uv(g, "R37_PerimeterButtress_NW", -92.00, -40.50, -462.00, -456.04, H_Z9_ALTAR_Y, H_CLIFF_TOP_Y + 1.5, "r36_outskirts_cliff_rock", 4.8, Color(0.84, 0.86, 0.84), LAYER_SOLID)
	_add_r37_box_uv(g, "R37_PerimeterButtress_NE",  40.50,  92.00, -462.00, -456.04, H_Z9_ALTAR_Y, H_CLIFF_TOP_Y + 1.5, "r36_outskirts_cliff_rock", 4.8, Color(0.84, 0.86, 0.84), LAYER_SOLID)
	_add_r37_box_uv(g, "R37_PerimeterCliff_West",  -92.00, -88.04, -456.00, -290.04, H_FOUNDATION_Y, H_CLIFF_TOP_Y, "r36_outskirts_cliff_rock", 5.0, Color(0.84, 0.86, 0.84), LAYER_SOLID)
	_add_r37_box_uv(g, "R37_PerimeterCliff_East",   88.04,  92.00, -456.00, -290.04, H_FOUNDATION_Y, H_CLIFF_TOP_Y, "r36_outskirts_cliff_rock", 5.0, Color(0.84, 0.86, 0.84), LAYER_SOLID)

	# Clean recessed seam fillers strictly across open walkable strips (0 ZF!)
	var open_seams: Array[Array] = [
		["R37_SeamFill_Z6W", -23.50, -4.22, -328.08, -327.96, H_BASE_Y, "r36_outskirts_meadow_grass"],
		["R37_SeamFill_Z6E",   4.22, 23.50, -328.08, -327.96, H_BASE_Y, "r36_outskirts_meadow_grass"],
		["R37_SeamFill_Z9N", -23.00, 23.00, -452.08, -451.96, H_Z9_ALTAR_Y, "r36_outskirts_meadow_grass"],
	]
	for sp: Array in open_seams:
		var sy: float = float(sp[5])
		var smi: MeshInstance3D = _add_r37_box_uv(
			g, str(sp[0]), float(sp[1]), float(sp[2]), float(sp[3]), float(sp[4]),
			sy - 0.14, sy - 0.025, str(sp[6]), 4.4, Color(0.98, 1.02, 0.94), 0, true
		)
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ---------------------------------------------------------------------------
# 3. Zone 6: Wind-Carved Canyon Gate & Wayfarer Campfire Outpost
# ---------------------------------------------------------------------------
func _build_r37_zone6_canyon_gate_and_outpost() -> void:
	var g: Node3D = _make_group("R37_Zone6_CanyonGateOutpost")

	# Sculpted canyon boulders atop the stepped cliffs framing the pass (`x = +-10.2`, clear of gateway curbs)
	for sgn: float in [-1.0, 1.0]:
		var tag: String = "W" if sgn < 0.0 else "E"
		_add_outskirts_boulder(g, "R37_CanyonGateBoulder_%s0" % tag, Vector3(sgn * 10.2, 17.60 - 0.14, -292.6), Vector3(1.5, 1.8, 1.5), sgn * 24.0, sgn < 0.0, 17.8, 17.60)
		_add_outskirts_boulder(g, "R37_CanyonRimBoulder_%s1" % tag, Vector3(sgn * 16.5, 17.60 - 0.12, -293.0), Vector3(1.8, 1.9, 1.6), sgn * -36.0, sgn > 0.0, 17.8, 17.60)

		# Stepped rocky canyon shoulders framing Zone 6 north of the stone archway (`>=3m` clear of chests & camp, 0 coplanar faces!)
		var sx0: float = -23.80 if sgn < 0.0 else 20.20
		var sx1: float = -20.20 if sgn < 0.0 else 23.80
		var sx0_2: float = -23.80 if sgn < 0.0 else 20.80
		var sx1_2: float = -20.80 if sgn < 0.0 else 23.80
		_add_r37_box_uv(g, "R37_CanyonPassShoulder_%s1" % tag, sx0, sx1, -310.00, -296.24, H_BASE_Y + 0.02, 17.10, "r36_outskirts_cliff_rock", 4.2, Color(0.86, 0.87, 0.83), LAYER_SOLID, true)
		_add_r37_box_uv(g, "R37_CanyonPassShoulder_%s2" % tag, sx0_2, sx1_2, -324.00, -310.12, H_BASE_Y + 0.02, 15.85, "r36_outskirts_cliff_rock", 4.2, Color(0.88, 0.88, 0.84), LAYER_SOLID, true)
		_add_outskirts_boulder(g, "R37_CanyonPassCrag_%s0" % tag, Vector3(sgn * 7.8, H_BASE_Y - 0.16, -300.8), Vector3(1.20, 1.30, 1.20), sgn * 32.0, sgn > 0.0, H_BASE_Y + 0.3, H_BASE_Y)
		_add_outskirts_boulder(g, "R37_CanyonPassCrag_%s1" % tag, Vector3(sgn * 19.2, H_BASE_Y - 0.16, -299.6), Vector3(1.45, 1.60, 1.40), sgn * -22.0, sgn < 0.0, H_BASE_Y + 0.3, H_BASE_Y)
		_add_outskirts_boulder(g, "R37_CanyonPassCrag_%s2" % tag, Vector3(sgn * 22.4, 15.85 - 0.16, -314.0), Vector3(1.50, 1.55, 1.45), sgn * 48.0, sgn > 0.0, 16.0, 15.85)

	# Carved Twin-Pillar Stone Gateway Archway at (0.0, 14.0, -297.0)
	var arch_z: float = -297.0
	for sgn_a: float in [-1.0, 1.0]:
		var atag: String = "W" if sgn_a < 0.0 else "E"
		var ax: float = sgn_a * 5.60
		_mats.add_solid_prop_box(g, "CanyonGatePlinth_%s" % atag, Vector3(ax, H_BASE_Y + 0.28, arch_z), Vector3(2.20, 0.56, 2.20), Vector3.ZERO, "r36_ruins_carved_stone", 2.4, Color(0.92, 0.90, 0.85), LAYER_SOLID, true)
		_mats.add_solid_prop_box(g, "CanyonGatePillar_%s" % atag, Vector3(ax, H_BASE_Y + 3.25, arch_z), Vector3(1.70, 5.40, 1.70), Vector3.ZERO, "r36_ruins_carved_stone", 3.0, Color(0.89, 0.88, 0.84), LAYER_SOLID, true)
		_mats.add_solid_prop_box(g, "CanyonGateCap_%s" % atag, Vector3(ax, H_BASE_Y + 6.15, arch_z), Vector3(2.14, 0.42, 2.14), Vector3.ZERO, "r36_ruins_carved_stone", 2.4, Color(0.96, 0.93, 0.88), LAYER_SOLID, true)
		var lpos: Vector3 = Vector3(ax - sgn_a * 1.10, H_BASE_Y + 4.35, arch_z)
		var c_l: int = g.get_child_count()
		R27Props3D.add_3d_lantern(g, _mats, "CanyonGateLantern_%s" % atag, lpos, 0.46, 0.56, 1.60, true)
		for ci: int in range(c_l, g.get_child_count()):
			_rename_child_meshes_prefix(g.get_child(ci), "Lantern_")
		var gl: OmniLight3D = OmniLight3D.new()
		gl.name = "CanyonGateLight_%s" % atag
		gl.position = lpos + Vector3(0.0, 0.35, 0.0)
		gl.light_color = Color("#FFD288")
		gl.light_energy = 1.65
		gl.omni_range = 13.0
		gl.shadow_enabled = false
		g.add_child(gl)
		_register_light(gl, true, 0.08, 0.8 if sgn_a < 0.0 else 1.9)
		var b_arm: Node3D = Node3D.new()
		b_arm.name = "R37_GateBannerArm_%s" % atag
		b_arm.position = Vector3(ax, H_BASE_Y, arch_z)
		g.add_child(b_arm)
		_mats.add_solid_prop_box(b_arm, "ArmBar", Vector3(0.0, 4.90, 0.98), Vector3(0.14, 0.12, 0.34), Vector3.ZERO, "timber_beam_dark", 1.4, Color.WHITE, LAYER_SOLID, true)
		var c_b: int = b_arm.get_child_count()
		R30Kit.add_pennant_banner(b_arm, _mats, "GateBanner_%s" % atag, Vector3(0.0, 3.00, 1.14), 0.76, 1.82, 0.0, "teal_festival", true)
		for ci: int in range(c_b, b_arm.get_child_count()):
			_rename_child_meshes_prefix(b_arm.get_child(ci), "Banner_")
		_record_audit("r37_canyon_gate_pillar_%s" % atag.to_lower(), "landmark", Vector3(ax, H_BASE_Y, arch_z), Vector3(2.2, 6.4, 2.2), H_BASE_Y, g)

	_mats.add_solid_prop_box(g, "CanyonGateLintel", Vector3(0.0, H_BASE_Y + 6.80, arch_z), Vector3(13.60, 0.92, 1.92), Vector3.ZERO, "r36_ruins_carved_stone", 3.2, Color(0.92, 0.90, 0.86), LAYER_SOLID, true)
	_mats.add_solid_prop_box(g, "CanyonGateKeystone", Vector3(0.0, H_BASE_Y + 7.50, arch_z), Vector3(1.55, 0.56, 2.12), Vector3.ZERO, "r36_ruins_carved_stone", 1.8, Color(0.98, 0.96, 0.90), LAYER_SOLID, true)

	# Roadside highway lanterns along Zone 6 spine
	for lz: float in [-312.0, -338.0, -366.0]:
		_add_outskirts_lantern_post(g, "R37_HighwayLamp_W_%.0f" % absf(lz), Vector3(-4.55, H_BASE_Y, lz), 90.0, true, 1.45, 9.5, absf(lz) * 0.1)
		_add_outskirts_lantern_post(g, "R37_HighwayLamp_E_%.0f" % absf(lz), Vector3( 4.55, H_BASE_Y, lz), -90.0, false, 1.4, 8.0, absf(lz) * 0.13)

	# Wayfarer Campfire Outpost at (-10.5, 14.0, -314.0)
	var camp_pos: Vector3 = Vector3(-10.5, H_BASE_Y, -314.0)
	var cf: Node3D = Node3D.new()
	cf.name = "R37_WayfarerCampfire"
	cf.position = camp_pos
	g.add_child(cf)
	for si: int in range(8):
		var ang: float = float(si) * TAU / 8.0
		var sp: Vector3 = Vector3(cos(ang) * 0.82, 0.16, sin(ang) * 0.82)
		_mats.add_solid_prop_box(cf, "CampStone_%d" % si, sp, Vector3(0.40, 0.34, 0.36), Vector3(0.0, -rad_to_deg(ang), 0.0), "r36_ruins_carved_stone", 1.4, Color(0.84, 0.82, 0.78), LAYER_SOLID, true)
	for li: int in range(3):
		var la: float = float(li) * 60.0 + 18.0
		_mats.add_solid_prop_box(cf, "CampLog_%d" % li, Vector3(0.0, 0.16 + float(li) * 0.055, 0.0), Vector3(1.02, 0.18, 0.18), Vector3(8.0, la, 0.0), "timber_beam_dark", 1.2, Color(0.55, 0.42, 0.34), LAYER_SOLID, true)
	var camp_ember_mat: ShaderMaterial = _mats.get_world_mat("r36_ruins_carved_stone", Vector2.ONE, Color(1.52, 0.56, 0.14), false, false, 2.25, Color(1.0, 0.40, 0.08))
	var camp_ember_poly: Array[Vector2] = []
	for cei: int in range(8):
		var cea: float = float(cei) / 8.0 * TAU
		camp_ember_poly.append(Vector2(cos(cea) * 0.44, sin(cea) * 0.44))
	var c_emb: MeshInstance3D = MeshInstance3D.new()
	c_emb.name = "CampfireEmberGlow"
	c_emb.mesh = _build_chamfered_patch_mesh(camp_ember_poly, -0.02, 0.09, 0.10, 0.8, camp_ember_mat)
	c_emb.position = Vector3(0.0, 0.12, 0.0)
	c_emb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c_emb.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	cf.add_child(c_emb)
	_mats.mark_no_batch(c_emb)

	var c_fl_mat: ShaderMaterial = _make_r36_brazier_nova_flame_mat()
	var c_fl: MeshInstance3D = MeshInstance3D.new()
	c_fl.name = "CampfireFlame"
	c_fl.mesh = _build_crossed_tapered_flame_quads_mesh(c_fl_mat)
	c_fl.position = Vector3(0.0, 0.18, 0.0)
	c_fl.scale = Vector3(0.85, 0.82, 0.85)
	c_fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c_fl.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	cf.add_child(c_fl)
	_mats.mark_no_batch(c_fl)
	_flame_plumes.append({"node": c_fl, "base_pos": c_fl.position, "phase": 0.42})

	var c_ol: OmniLight3D = OmniLight3D.new()
	c_ol.name = "CampfireWarmLight"
	c_ol.position = Vector3(0.0, 1.15, 0.0)
	c_ol.light_color = Color("#FFA44C")
	c_ol.light_energy = 2.35
	c_ol.omni_range = 13.0
	c_ol.omni_attenuation = 1.20
	c_ol.shadow_enabled = false
	cf.add_child(c_ol)
	_register_light(c_ol, true, 0.16, 0.5)
	_record_audit("r37_wayfarer_campfire", "prop", camp_pos, Vector3(1.7, 0.55, 1.7), H_BASE_Y, cf)

	_build_canvas_tent(g, "R37_RangerTent", Vector3(-15.5, H_BASE_Y, -317.8), 32.0, "awning_teal_gold")
	_build_log_bench(g, "R37_CampBench_E", Vector3(-8.2, H_BASE_Y, -315.4), -68.0)
	_build_log_bench(g, "R37_CampBench_N", Vector3(-10.8, H_BASE_Y, -316.8), 10.0)
	_add_barrel(g, "R37_CampBarrel_0", Vector3(-12.6, H_BASE_Y, -315.5), 1.0, 22.0)
	_mats.add_solid_prop_box(g, "R37_CampSupplyCrate", Vector3(-13.4, H_BASE_Y + 0.34, -314.2), Vector3(0.76, 0.68, 0.76), Vector3(0.0, 14.0, 0.0), "market_fruit_crates", 1.2, Color.WHITE, LAYER_SOLID, true)
	_record_audit("r37_camp_supply_crate", "prop", Vector3(-13.4, H_BASE_Y, -314.2), Vector3(0.76, 0.68, 0.76), H_BASE_Y, g)


# ---------------------------------------------------------------------------
# 4. Zone 7: Emerald Alpine Pool, Waterfall (`+24m->11.4m`), Footbridge & Pavilion
# ---------------------------------------------------------------------------
func _build_r37_zone7_emerald_waterfall_and_pavilion() -> void:
	var g: Node3D = _make_group("R37_Zone7_EmeraldLakePavilion")

	# 1. Emerald Alpine Pool Sheet (`x: +28..+78, z: -394..-340, Y = 11.40m`)
	var wmat: ShaderMaterial = _mats.get_emerald_water_mat(false, Vector2(-0.8, 0.25), 22.0, 0.09, 0.94)
	_water_mats.append(wmat)
	var wst: SurfaceTool = SurfaceTool.new()
	wst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p00: Vector3 = Vector3(28.0, H_WATER_Y, -394.0)
	var p10: Vector3 = Vector3(78.0, H_WATER_Y, -394.0)
	var p11: Vector3 = Vector3(78.0, H_WATER_Y, -340.0)
	var p01: Vector3 = Vector3(28.0, H_WATER_Y, -340.0)
	_mats._emit_quad_uv(wst, p00, p10, p11, p01, Vector3.UP, Vector2(0.0, 0.0), Vector2(5.0, 0.0), Vector2(5.0, 5.4), Vector2(0.0, 5.4))
	wst.generate_tangents()
	var wmi: MeshInstance3D = MeshInstance3D.new()
	wmi.name = "R37_EmeraldLakeWater"
	wmi.mesh = wst.commit()
	wmi.material_override = wmat
	wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	g.add_child(wmi)
	_mats.mark_no_batch(wmi)

	# 2. Dramatic Highland Waterfall (`+24.0m -> +11.4m` at `x = 72.0, z = -376.0`) seated on lakebed `H_POOL_BED_Y` (`gap=0`)
	_add_outskirts_boulder(g, "R37_WaterfallCliffRock_N", Vector3(75.5, H_POOL_BED_Y - 0.15, -381.2), Vector3(2.1, 4.2, 2.0), 22.0, true, H_WATER_Y + 1.0, H_POOL_BED_Y)
	_add_outskirts_boulder(g, "R37_WaterfallCliffRock_S", Vector3(75.5, H_POOL_BED_Y - 0.15, -370.8), Vector3(2.1, 4.1, 2.0), -28.0, false, H_WATER_Y + 1.0, H_POOL_BED_Y)
	_add_outskirts_boulder(g, "R37_WaterfallPlungeRock", Vector3(69.8, H_POOL_BED_Y - 0.18, -376.0), Vector3(1.5, 2.4, 1.6), 48.0, false, H_WATER_Y + 0.5, H_POOL_BED_Y)
	# Waterfall lip gorge rocks + staggered rear-corner cliff buttress boulders (`02` polish)
	_add_outskirts_boulder(g, "R37_WaterfallLipRock_N", Vector3(78.9, 24.40 - 0.16, -380.8), Vector3(1.25, 1.40, 1.35), -24.0, true, 24.6, 24.40)
	_add_outskirts_boulder(g, "R37_WaterfallLipRock_S", Vector3(78.9, 24.40 - 0.16, -371.2), Vector3(1.25, 1.38, 1.35),  28.0, false, 24.6, 24.40)
	_add_outskirts_boulder(g, "R37_WaterfallCrestRock_Back", Vector3(83.2, 24.40 - 0.18, -376.0), Vector3(1.65, 2.05, 1.80),  12.0, true, 24.6, 24.40)
	_add_outskirts_boulder(g, "R37_LakeCornerButtress_0", Vector3(75.8, H_BASE_Y - 0.16, -403.4), Vector3(1.55, 2.30, 1.55), -36.0, true, H_BASE_Y + 0.5, H_BASE_Y)
	_add_outskirts_boulder(g, "R37_LakeCornerButtress_1", Vector3(75.6, H_BASE_Y - 0.16, -396.6), Vector3(1.25, 1.55, 1.25),  44.0, false, H_BASE_Y + 0.4, H_BASE_Y)
	var wf_mat: ShaderMaterial = _mats.get_waterfall_mat(1.78)
	_water_mats.append(wf_mat)
	_mats.add_r27_glb_instance(
		g, "R37_HighlandWaterfallSheet_Main", "curved_waterfall_sheet.glb",
		Vector3(72.6, 23.6, -376.0), Vector3(1.55, 1.48, 1.15), -90.0, {"_all": wf_mat}, false, false
	)
	_mats.add_r27_glb_instance(
		g, "R37_HighlandWaterfallSheet_Foam", "curved_waterfall_sheet.glb",
		Vector3(71.8, 22.8, -376.0), Vector3(1.20, 1.38, 0.95), -90.0, {"_all": wf_mat}, false, false
	)

	# 3. West Stone Stepping Causeway (`x = 22..30, Y = 14.0 -> 12.6m`) + Timber Arch Footbridge (`x = 30.04..42.40`)
	_add_sloped_x_slab(
		g, "R37_LakeCauseway_Ramp",
		22.00, 29.96, -366.50, -361.50, H_BASE_Y, H_PAVILION_Y, H_POOL_BED_Y - 0.5, H_POOL_BED_Y - 0.5,
		"r36_ruins_flagstone_weathered", 3.6, Color(0.96, 0.94, 0.89), LAYER_WALKABLE
	)
	var fx0: float = 30.04
	var fx1: float = 42.36
	var f_segs: int = 6
	var f_zc: float = -364.0
	for si: int in range(f_segs):
		var sx0: float = lerpf(fx0, fx1, float(si) / float(f_segs))
		var sx1: float = lerpf(fx0, fx1, float(si + 1) / float(f_segs)) - 0.004
		var t0: float = (sx0 - fx0) / (fx1 - fx0)
		var t1: float = (sx1 - fx0) / (fx1 - fx0)
		var y0: float = H_PAVILION_Y + 0.72 * sin(t0 * PI)
		var y1: float = H_PAVILION_Y + 0.72 * sin(t1 * PI)
		_add_sloped_x_slab(
			g, "R37_LakeFootbridge_Deck_%d" % si,
			sx0, sx1, f_zc - 2.10, f_zc + 2.10, y0, y1, y0 - 0.28, y1 - 0.28,
			"wood_deck_bridge", 2.4, Color(0.98, 0.90, 0.78), LAYER_WALKABLE
		)
		for sz_s: float in [-1.0, 1.0]:
			var z_r0: float = f_zc + sz_s * 1.94 - 0.11
			var z_r1: float = f_zc + sz_s * 1.94 + 0.11
			_add_sloped_x_slab(
				g, "R37_LakeFootbridge_Rail_%d_%d" % [si, int(sz_s)],
				sx0, sx1, z_r0, z_r1, y0 + 0.96, y1 + 0.96, y0 + 0.80, y1 + 0.80,
				"wood_oak_furniture", 2.0, Color.WHITE, LAYER_SOLID | LAYER_GUARDRAIL
			)
	for x_bent: float in [30.2, 34.2, 38.2, 42.1]:
		var yb: float = H_PAVILION_Y + 0.72 * sin(((x_bent - fx0) / (fx1 - fx0)) * PI)
		for sz_b: float in [-1.94, 1.94]:
			_mats.add_solid_prop_box(
				g, "R37_LakeFootbridge_Post_%.0f_%.0f" % [x_bent, sz_b],
				Vector3(x_bent, (H_POOL_BED_Y + yb + 1.08) * 0.5, f_zc + sz_b),
				Vector3(0.28, (yb + 1.08) - H_POOL_BED_Y, 0.28),
				Vector3.ZERO, "timber_beam_dark", 1.8, Color.WHITE, LAYER_SOLID, true
			)

	# North Stepping-Stone Causeway linking Pavilion (+48, 12.6, -364) to Waterfall North Shore (+48, 14.0, -394)
	for st_i: int in range(6):
		var t_s: float = (float(st_i) + 0.5) / 6.0
		var sz_c: float = lerpf(-370.2, -392.8, t_s)
		var sy_top: float = lerpf(H_PAVILION_Y, H_BASE_Y, t_s)
		_add_r37_box_uv(
			g, "R37_LakeSteppingGround_%d" % st_i,
			45.80, 50.20, sz_c - 1.65, sz_c + 1.65, H_POOL_BED_Y - 0.30, sy_top,
			"r36_ruins_flagstone_weathered", 2.6, Color(0.95, 0.94, 0.90), LAYER_WALKABLE
		)

	# 4. Octagonal Lakeside Stone Pavilion at (+48.0, 12.6, -364.0)
	var pav_pos: Vector3 = Vector3(48.0, H_PAVILION_Y, -364.0)
	var pav: Node3D = Node3D.new()
	pav.name = "R37_LakesideStonePavilion"
	pav.position = pav_pos
	g.add_child(pav)

	var dais_poly: Array[Vector2] = []
	for oi: int in range(8):
		var oa: float = float(oi) / 8.0 * TAU + deg_to_rad(22.5)
		dais_poly.append(Vector2(cos(oa) * 5.45, sin(oa) * 5.45))
	var dais_mat: ShaderMaterial = _mats.get_world_mat("r36_ruins_flagstone_weathered", Vector2.ONE, Color(0.99, 0.97, 0.93), false, false)
	var dais_mi: MeshInstance3D = MeshInstance3D.new()
	dais_mi.name = "PavilionOctagonDais"
	dais_mi.mesh = _build_chamfered_patch_mesh(dais_poly, H_POOL_BED_Y - H_PAVILION_Y - 0.40, 0.025, 0.25, 3.6, dais_mat)
	dais_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	dais_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	pav.add_child(dais_mi)
	_mats._register_mesh_for_batch(dais_mi, true)
	_mats.add_world_collider_box(pav, "PavilionDais_Col", Vector3(0.0, -1.40, 0.0), Vector3(10.60, 2.85, 10.60), 0.0, LAYER_WALKABLE, true)

	for pi: int in range(8):
		var pa: float = float(pi) / 8.0 * TAU + deg_to_rad(22.5)
		var px: float = cos(pa) * 4.25
		var pz: float = sin(pa) * 4.25
		_mats.add_solid_prop_box(pav, "PavilionColBase_%d" % pi, Vector3(px, 0.24, pz), Vector3(0.76, 0.44, 0.76), Vector3.ZERO, "r36_ruins_carved_stone", 1.8, Color(0.94, 0.92, 0.88), LAYER_SOLID, true)
		_mats.add_solid_cylinder(pav, "PavilionCol_%d" % pi, Vector3(px, 0.46, pz), 0.28, 3.60, "r36_ruins_carved_stone", 8, 2.2, Color(0.92, 0.90, 0.86), LAYER_SOLID, true)
	_mats.add_solid_prop_box(pav, "PavilionRoofDeck", Vector3(0.0, 4.18, 0.0), Vector3(9.40, 0.34, 9.40), Vector3.ZERO, "timber_beam_dark", 2.4, Color.WHITE, LAYER_SOLID, true)
	R27Props3D.add_3d_conical_turret(pav, _mats, "PavilionRoofCone", Vector3(0.0, 4.35, 0.0), Vector3(4.25, 2.40, 4.25), 22.5, "roof_slate_blue", Color(0.88, 0.95, 1.00))
	var c_pl: int = pav.get_child_count()
	R27Props3D.add_3d_lantern(pav, _mats, "PavilionCenterLantern", Vector3(0.0, 3.35, 0.0), 0.50, 0.62, 1.65, true)
	for ci: int in range(c_pl, pav.get_child_count()):
		_rename_child_meshes_prefix(pav.get_child(ci), "Lantern_")
	var pav_ol: OmniLight3D = OmniLight3D.new()
	pav_ol.name = "PavilionWarmLight"
	pav_ol.position = Vector3(0.0, 3.20, 0.0)
	pav_ol.light_color = Color("#FFD288")
	pav_ol.light_energy = 2.05
	pav_ol.omni_range = 14.0
	pav_ol.shadow_enabled = false
	pav.add_child(pav_ol)
	_register_light(pav_ol, true, 0.08, 1.4)
	_mats.add_solid_cylinder(pav, "PavilionTeaPedestal", Vector3(0.0, -0.01, 0.0), 0.58, 0.88, "r36_ruins_carved_stone", 8, 1.6, Color(0.95, 0.93, 0.88), LAYER_SOLID, true)
	_record_audit("r37_lakeside_pavilion", "landmark", pav_pos, Vector3(10.5, 6.8, 10.5), H_PAVILION_Y, pav)


# ---------------------------------------------------------------------------
# 5. Zone 8: Amber & Sky-Blue Flower Terraces, Jumpable Ledges & Windmill
# ---------------------------------------------------------------------------
func _build_r37_zone8_flower_terraces_and_windmill() -> void:
	var g: Node3D = _make_group("R37_Zone8_FlowerTerracesWindmill")

	# Sculpted stone ramp cheek guardrails (1->2 and 2->3) + continuous retaining walls matching Terrace 2/3 rims
	for rz1: float in [-348.18, -339.82]:
		_add_sloped_x_slab(
			g, "R37_Ramp12_Guardrail_%.0f" % rz1,
			-29.96, -20.00, rz1 - 0.16, rz1 + 0.16, H_T2_Y + 0.36, H_T1_Y + 0.36, H_T2_Y - 0.38, H_T1_Y - 0.38,
			"r36_ruins_carved_stone", 2.4, Color(0.92, 0.90, 0.85), LAYER_SOLID | LAYER_GUARDRAIL
		)
	for rz2: float in [-370.18, -361.82]:
		_add_sloped_x_slab(
			g, "R37_Ramp23_Guardrail_%.0f" % rz2,
			-47.96, -38.00, rz2 - 0.16, rz2 + 0.16, H_T3_Y + 0.36, H_T2_Y + 0.36, H_T3_Y - 0.38, H_T2_Y - 0.38,
			"r36_ruins_carved_stone", 2.4, Color(0.92, 0.90, 0.85), LAYER_SOLID | LAYER_GUARDRAIL
		)
	_add_retaining_parapet_x(g, "R37_T2Wall_EastS", -30.00, -339.40, -328.40, H_T1_Y, H_T2_Y)
	_add_retaining_parapet_x(g, "R37_T2Wall_EastN", -30.00, -403.50, -348.60, H_T1_Y, H_T2_Y)
	_add_retaining_parapet_x(g, "R37_T3Wall_EastN", -48.00, -405.50, -370.60, H_T2_Y, H_T3_Y)
	_add_retaining_parapet_x(g, "R37_T3Wall_WestS", -60.00, -359.40, -328.40, H_T2_Y, H_T3_Y)
	_add_retaining_parapet_z(g, "R37_T3Wall_NorthRim", -87.40, -48.40, -406.00, H_BASE_Y, H_T3_Y)
	# South step retaining wall (`x = -59.80..-48.30`, `z = -360.00`) closing Terrace 3's drop cleanly (`0` stray plank near Ramp23!)
	_mats.add_solid_prop_box(
		g, "R37_T3Wall_SouthStep_Face", Vector3(-54.05, (H_T2_Y + H_T3_Y) * 0.5, -359.86),
		Vector3(11.30, (H_T3_Y - H_T2_Y) - 0.04, 0.44), Vector3.ZERO,
		"stone_foundation", 3.4, Color(0.92, 0.90, 0.86), LAYER_SOLID, true
	)
	_mats.add_solid_prop_box(
		g, "R37_T3Wall_SouthStep_Cope", Vector3(-54.05, H_T3_Y + 0.17, -360.22),
		Vector3(11.50, 0.30, 0.54), Vector3.ZERO,
		"curb_stone", 2.8, Color(0.98, 0.95, 0.90), LAYER_SOLID | LAYER_GUARDRAIL, true
	)
	_add_split_rail_fence(g, "R37_T3Wall_SouthStep_Fence", Vector3(-59.60, H_T3_Y, -360.28), Vector3(-48.70, H_T3_Y, -360.28))

	# Natural mossy cliff rock clusters anchoring Terrace slopes & drops (`>= 3.6m` clear of all fences, paths, ramps, windmill & chests!)
	var terrace_rocks: Array[Array] = [
		["R37_Z8_RockT2_S1", Vector3(-26.0, H_T1_Y - 0.15, -333.5), Vector3(0.95, 1.00, 1.00),  22.0, true,  H_T1_Y],
		["R37_Z8_RockT2_N1", Vector3(-25.8, H_T1_Y - 0.15, -355.0), Vector3(1.00, 1.05, 1.00), -34.0, false, H_T1_Y],
		["R37_Z8_RockT2_N2", Vector3(-25.8, H_T1_Y - 0.15, -384.0), Vector3(1.00, 1.08, 1.05),  48.0, true,  H_T1_Y],
		["R37_Z8_RockT3_S1", Vector3(-56.0, H_T2_Y - 0.15, -336.5), Vector3(0.96, 1.00, 1.00), -18.0, true,  H_T2_Y],
		["R37_Z8_RockT3_S2", Vector3(-53.5, H_T2_Y - 0.15, -355.8), Vector3(0.95, 0.96, 0.95),  36.0, false, H_T2_Y],
		["R37_Z8_RockT3_N1", Vector3(-44.0, H_T2_Y - 0.15, -382.5), Vector3(0.96, 1.00, 1.00), -28.0, true,  H_T2_Y],
		["R37_Z8_RockT3_Over", Vector3(-83.2, H_T3_Y - 0.15, -366.0), Vector3(1.18, 1.25, 1.15),  16.0, true,  H_T3_Y],
		["R37_Z8_RockT3_Mill", Vector3(-70.5, H_T3_Y - 0.15, -395.5), Vector3(1.30, 1.40, 1.25), -42.0, false, H_T3_Y],
	]
	for tr: Array in terrace_rocks:
		var r_fy: float = float(tr[5])
		_add_outskirts_boulder(g, str(tr[0]), tr[1] as Vector3, tr[2] as Vector3, float(tr[3]), bool(tr[4]), r_fy + 0.3, r_fy)

	# Jumpable Rocky Overlook Ledges (`-83.5..-75.0, z=-346..-338`, +0.8m -> +1.6m) holding cliff chest
	_add_r37_box_uv(g, "R37_CliffOverlook_Floor1", -77.46, -75.00, -346.00, -338.00, H_T3_Y - 0.15, 21.80, "r36_outskirts_cliff_rock", 3.4, Color(0.88, 0.90, 0.87), LAYER_WALKABLE)
	_add_r37_box_uv(g, "R37_CliffOverlook_Floor2", -83.50, -77.50, -346.00, -338.00, H_T3_Y - 0.15, 22.60, "r36_outskirts_cliff_rock", 3.4, Color(0.90, 0.92, 0.88), LAYER_WALKABLE)

	# Ancient Highland Stone Windmill Tower at (-56.0, 21.0, -382.0)
	var wm_pos: Vector3 = Vector3(-56.0, H_T3_Y, -382.0)
	var m: Node3D = Node3D.new()
	m.name = "R37_AncientHighlandWindmill"
	m.position = wm_pos
	m.rotation_degrees.y = 148.0
	g.add_child(m)

	_mats.add_solid_prop_box(m, "MillPlinth", Vector3(0.0, 0.22, 0.0), Vector3(5.80, 0.48, 5.80), Vector3.ZERO, "r36_ruins_carved_stone", 2.8, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(m, "MillStoneBase", Vector3(0.0, 2.55, 0.0), Vector3(5.00, 4.20, 5.00), Vector3.ZERO, "r36_ruins_carved_stone", 3.2, Color.WHITE, LAYER_SOLID, true)
	_mats.add_solid_prop_box(m, "MillUpperLoft", Vector3(0.0, 6.45, 0.0), Vector3(4.36, 3.60, 4.36), Vector3.ZERO, "plaster_timber_cream", 3.2, Color.WHITE, LAYER_SOLID, true)
	_mats.add_sloped_roof(m, "MillRoof", Vector3(0.0, 8.26, 0.0), 5.20, 5.20, 2.25, 0.0, "roof_slate_blue", 2.6, Color(0.92, 0.96, 1.00), true, false, "plaster_timber_cream", true)
	_mats.add_solid_prop_box(m, "MillPorchDeck", Vector3(0.0, 0.11, 3.10), Vector3(2.90, 0.24, 1.38), Vector3.ZERO, "wood_planks_oak", 1.8, Color.WHITE, LAYER_WALKABLE, true)
	for px: float in [-1.25, 1.25]:
		_mats.add_solid_prop_box(m, "MillPorchPost_%.1f" % px, Vector3(px, 1.50, 3.62), Vector3(0.22, 2.55, 0.22), Vector3.ZERO, "timber_beam_dark", 1.6, Color.WHITE, LAYER_SOLID, true)
	_mats.add_sloped_roof(m, "MillPorchRoof", Vector3(0.0, 2.80, 3.16), 3.20, 1.52, 0.66, 0.0, "roof_slate_blue", 2.0, Color.WHITE, true, false, "timber_beam_dark", true)
	R30Kit.build_3d_static_door(m, _mats, "MillBarn3DDoor", Vector3(0.0, 0.24, 2.52), 1.86, 2.48, 0.0, "cottage", true)
	for wz_y: float in [2.45, 6.35]:
		var wz: float = 2.56 if wz_y < 4.0 else 2.24
		_mats.add_solid_prop_box(m, "MillWinE_%.1f" % wz_y, Vector3(wz, wz_y, 0.0), Vector3(0.16, 1.25, 1.05), Vector3.ZERO, "window_warm_leaded", 1.4, Color(1.06, 0.98, 0.86), LAYER_SOLID, true)
		_mats.add_solid_prop_box(m, "MillWinW_%.1f" % wz_y, Vector3(-wz, wz_y, 0.0), Vector3(0.16, 1.25, 1.05), Vector3.ZERO, "window_warm_leaded", 1.4, Color(1.06, 0.98, 0.86), LAYER_SOLID, true)
	var m_ol: OmniLight3D = OmniLight3D.new()
	m_ol.name = "HighlandMillLight"
	m_ol.position = Vector3(0.0, 2.50, 3.70)
	m_ol.light_color = Color("#FFD288")
	m_ol.light_energy = 1.60
	m_ol.omni_range = 12.0
	m_ol.shadow_enabled = false
	m.add_child(m_ol)
	_register_light(m_ol, true, 0.08, 2.1)

	_highland_windmill_rotor = Node3D.new()
	_highland_windmill_rotor.name = "HighlandWindmillRotor"
	_highland_windmill_rotor.position = Vector3(0.0, 7.95, 2.68)
	_highland_windmill_rotor.rotation_degrees.z = 18.0
	_highland_windmill_rotor.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	m.add_child(_highland_windmill_rotor)
	_mats.mark_no_batch(_highland_windmill_rotor)

	var hub: MeshInstance3D = MeshInstance3D.new()
	hub.name = "HighlandMillHub"
	hub.mesh = _mats.make_box_mesh(Vector3(0.62, 0.62, 1.02), "timber_beam_dark", 1.4, Color.WHITE)
	_highland_windmill_rotor.add_child(hub)
	for bi: int in range(4):
		var blade: Node3D = Node3D.new()
		blade.name = "HighlandMillBlade_%d" % bi
		blade.rotation_degrees.z = float(bi) * 90.0
		_highland_windmill_rotor.add_child(blade)
		var spar: MeshInstance3D = MeshInstance3D.new()
		spar.name = "BladeSpar"
		spar.mesh = _mats.make_box_mesh(Vector3(0.18, 3.45, 0.18), "timber_beam_dark", 2.0, Color.WHITE)
		spar.position = Vector3(0.0, 1.94, 0.16)
		blade.add_child(spar)
		var sail: MeshInstance3D = MeshInstance3D.new()
		sail.name = "BladeSail"
		sail.mesh = _mats.make_box_mesh(Vector3(1.00, 2.75, 0.05), "sail_cloth_cream", 2.0, Color(1.02, 0.98, 0.90))
		sail.material_override = _mats.get_world_mat("sail_cloth_cream", Vector2.ONE, Color(1.02, 0.98, 0.90), false, true)
		sail.position = Vector3(0.42, 2.15, 0.24)
		sail.rotation_degrees.y = 8.0
		blade.add_child(sail)
	_record_audit("r37_highland_windmill", "landmark", wm_pos, Vector3(5.8, 9.2, 6.4), H_T3_Y, m)


# ---------------------------------------------------------------------------
# 6. Zone 9: Cloudcliff Windbell Altar (`+26.0m`, Open Boss Arena + Sacred Arch)
# ---------------------------------------------------------------------------
func _build_r37_zone9_cloudcliff_windbell_altar() -> void:
	var g: Node3D = _make_group("R37_Zone9_CloudcliffAltar")

	# 1. Grand Two-Tier Stone Stair Ascent (`14m -> 22m -> 26m`) with Cheek Guardrails
	_mats.add_stair_flight(
		g, "R37_Cloudcliff_GrandStair_Lower",
		Vector3(0.0, H_BASE_Y, -382.00), Vector3(0.0, H_Z9_MID_Y, -394.00),
		16.0, 18, "r36_ruins_flagstone_weathered", "r36_ruins_carved_stone", 3.6, true, true
	)
	_mats.add_stair_flight(
		g, "R37_Cloudcliff_GrandStair_Upper",
		Vector3(0.0, H_Z9_MID_Y, -399.00), Vector3(0.0, H_Z9_ALTAR_Y, -406.00),
		16.0, 10, "r36_ruins_flagstone_weathered", "r36_ruins_carved_stone", 3.6, true, true
	)
	for sgn_c: float in [-1.0, 1.0]:
		_add_sloped_z_slab(
			g, "R37_Cloudcliff_LowerCheek_%d" % int(sgn_c),
			sgn_c * 8.32 - 0.30, sgn_c * 8.32 + 0.30, -382.00, -394.00,
			H_BASE_Y + 0.96, H_Z9_MID_Y + 0.96, H_BASE_Y - 0.15, H_BASE_Y - 0.15,
			"r36_ruins_carved_stone", 2.8, Color(0.92, 0.90, 0.86), LAYER_SOLID | LAYER_GUARDRAIL
		)
		_add_sloped_z_slab(
			g, "R37_Cloudcliff_UpperCheek_%d" % int(sgn_c),
			sgn_c * 8.32 - 0.30, sgn_c * 8.32 + 0.30, -399.00, -406.00,
			H_Z9_MID_Y + 0.96, H_Z9_ALTAR_Y + 0.96, H_Z9_MID_Y - 0.15, H_Z9_MID_Y - 0.15,
			"r36_ruins_carved_stone", 2.8, Color(0.92, 0.90, 0.86), LAYER_SOLID | LAYER_GUARDRAIL
		)
	_add_retaining_parapet_z(g, "R37_AltarSouthWall_W", -37.60, -8.80, -405.78, H_BASE_Y, H_Z9_ALTAR_Y)
	_add_retaining_parapet_z(g, "R37_AltarSouthWall_E",  8.80,  37.60, -405.78, H_BASE_Y, H_Z9_ALTAR_Y)

	# 2. Carved Sacred Sun-Inlay Ring around Arena Center (0.0, 26.0, -430.0) — open 20m combat radius!
	var inlay_mat: ShaderMaterial = _mats.get_world_mat("r36_ruins_carved_stone", Vector2.ONE, Color(0.96, 0.93, 0.86), false, false)
	var sun_ring: MeshInstance3D = MeshInstance3D.new()
	sun_ring.name = "R37_CloudcliffSunRing_Inlay"
	sun_ring.mesh = _build_chamfered_annulus_ring_mesh(
		Vector2(0.0, -430.0), 6.20, 7.60,
		H_Z9_ALTAR_Y - 0.04, H_Z9_ALTAR_Y + 0.022, 0.16, 12, 3.0, inlay_mat
	)
	sun_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sun_ring.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	g.add_child(sun_ring)
	_mats._register_mesh_for_batch(sun_ring, true)

	# 3. 8 Weathered Carved Stone Rune Pillars strictly outside 20m combat lane (r = 21.6m)
	for pi: int in range(8):
		var pa: float = float(pi) / 8.0 * TAU + deg_to_rad(22.5)
		var px: float = cos(pa) * 21.6
		var pz: float = -430.0 + sin(pa) * 21.6
		var p_n: Node3D = Node3D.new()
		p_n.name = "R37_AltarRunePillar_%d" % pi
		p_n.position = Vector3(px, H_Z9_ALTAR_Y, pz)
		p_n.rotation_degrees.y = -rad_to_deg(pa)
		g.add_child(p_n)
		_mats.add_solid_prop_box(p_n, "PillarPlinth", Vector3(0.0, 0.28, 0.0), Vector3(1.52, 0.56, 1.52), Vector3.ZERO, "r36_ruins_carved_stone", 2.0, Color(0.92, 0.90, 0.86), LAYER_SOLID, true)
		_mats.add_solid_prop_box(p_n, "PillarShaft", Vector3(0.0, 2.30, 0.0), Vector3(1.06, 3.60, 1.06), Vector3.ZERO, "r36_ruins_carved_stone", 2.4, Color(0.90, 0.89, 0.85), LAYER_SOLID, true)
		_mats.add_solid_prop_box(p_n, "PillarCap", Vector3(0.0, 4.24, 0.0), Vector3(1.36, 0.34, 1.36), Vector3.ZERO, "r36_ruins_carved_stone", 1.8, Color(0.96, 0.94, 0.89), LAYER_SOLID, true)
		_record_audit("r37_altar_pillar_%d" % pi, "prop", Vector3(px, H_Z9_ALTAR_Y, pz), Vector3(1.52, 4.4, 1.52), H_Z9_ALTAR_Y, p_n)

	# 4. 4 Heroic Sculpted Octagonal Stone Braziers with 1.15m Crossed Shader Flames
	var b_stone_mat: ShaderMaterial = _mats.get_world_mat("r36_ruins_carved_stone", Vector2.ONE, Color(0.92, 0.90, 0.86), false, false)
	var b_stone_mesh: ArrayMesh = _build_sculpted_octagonal_brazier_mesh(b_stone_mat)
	var b_ember_mat: ShaderMaterial = _mats.get_world_mat("r36_ruins_carved_stone", Vector2.ONE, Color(1.52, 0.54, 0.14), false, false, 2.25, Color(1.0, 0.40, 0.08))
	var b_fl_mat: ShaderMaterial = _make_r36_brazier_nova_flame_mat()
	var b_fl_mesh: ArrayMesh = _build_crossed_tapered_flame_quads_mesh(b_fl_mat)
	var b_emb_poly: Array[Vector2] = []
	for ei: int in range(8):
		var ea: float = float(ei) / 8.0 * TAU
		b_emb_poly.append(Vector2(cos(ea) * 0.45, sin(ea) * 0.45))
	var b_emb_mesh: ArrayMesh = _build_chamfered_patch_mesh(b_emb_poly, -0.02, 0.10, 0.12, 0.8, b_ember_mat)
	var altar_braziers: Array[Vector3] = [
		Vector3(-17.5, H_Z9_ALTAR_Y, -416.0),
		Vector3( 17.5, H_Z9_ALTAR_Y, -416.0),
		Vector3(-17.5, H_Z9_ALTAR_Y, -442.0),
		Vector3( 17.5, H_Z9_ALTAR_Y, -442.0),
	]
	for bi: int in range(altar_braziers.size()):
		var bp: Vector3 = altar_braziers[bi]
		var br: Node3D = Node3D.new()
		br.name = "R37_AltarBrazier_%d" % bi
		br.position = bp
		g.add_child(br)
		var bs: MeshInstance3D = MeshInstance3D.new()
		bs.name = "BrazierStone_%d" % bi
		bs.mesh = b_stone_mesh
		bs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		bs.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		br.add_child(bs)
		_mats._register_mesh_for_batch(bs, true)
		_mats.add_world_collider_box(br, "Brazier_Col", Vector3(0.0, 0.75, 0.0), Vector3(1.34, 1.50, 1.34), 0.0, LAYER_SOLID, true)

		var emb: MeshInstance3D = MeshInstance3D.new()
		emb.name = "BrazierEmberGlow_%d" % bi
		emb.mesh = b_emb_mesh
		emb.position = Vector3(0.0, 1.40, 0.0)
		emb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		emb.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		br.add_child(emb)
		_mats.mark_no_batch(emb)

		var fl: MeshInstance3D = MeshInstance3D.new()
		fl.name = "BrazierFlame_%d" % bi
		fl.mesh = b_fl_mesh
		fl.position = Vector3(0.0, 1.38, 0.0)
		fl.rotation_degrees.y = 45.0 * float(bi)
		fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fl.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		br.add_child(fl)
		_mats.mark_no_batch(fl)
		_flame_plumes.append({"node": fl, "base_pos": fl.position, "phase": float(bi) * 1.55 + 0.8})

		var bol: OmniLight3D = OmniLight3D.new()
		bol.name = "AltarBrazierLight_%d" % bi
		bol.position = Vector3(0.0, 2.25, 0.0)
		bol.light_color = Color("#FFA244")
		bol.light_energy = 2.45
		bol.omni_range = 12.5
		bol.omni_attenuation = 1.25
		bol.shadow_enabled = false
		br.add_child(bol)
		_register_light(bol, true, 0.14, float(bi) * 1.3)
		_record_audit("r37_altar_brazier_%d" % bi, "prop", bp, Vector3(1.34, 1.55, 1.34), H_Z9_ALTAR_Y, br)

	# 5. 4 Ancient Wind-Banners framing Altar Stair & North Arch (0 Z-fighting arm spacing!)
	for bni: int in range(4):
		var bx: float = -10.5 if (bni % 2 == 0) else 10.5
		var bz: float = -411.0 if bni < 2 else -445.0
		var bpost: Node3D = Node3D.new()
		bpost.name = "R37_AltarBannerPost_%d" % bni
		bpost.position = Vector3(bx, H_Z9_ALTAR_Y, bz)
		g.add_child(bpost)
		_mats.add_solid_cylinder(bpost, "BannerPole", Vector3.ZERO, 0.10, 4.10, "timber_beam_dark", 8, 2.0, Color(0.88, 0.85, 0.80), LAYER_SOLID, true)
		_mats.add_solid_prop_box(bpost, "BannerArm", Vector3(0.0, 3.92, 0.16), Vector3(0.12, 0.10, 0.34), Vector3.ZERO, "timber_beam_dark", 1.5, Color.WHITE, LAYER_SOLID, true)
		var cb0: int = bpost.get_child_count()
		R30Kit.add_pennant_banner(bpost, _mats, "R37_AltarBanner_%d" % bni, Vector3(0.0, 1.90, 0.32), 0.78, 1.94, 0.0, "teal_festival" if bni < 2 else "crimson_guild", true)
		for ci: int in range(cb0, bpost.get_child_count()):
			_rename_child_meshes_prefix(bpost.get_child(ci), "Banner_")
		_record_audit("r37_altar_banner_post_%d" % bni, "prop", Vector3(bx, H_Z9_ALTAR_Y, bz), Vector3(0.45, 4.1, 0.45), H_Z9_ALTAR_Y, bpost)

	# 6. Monumental Weathered-Stone & Oxidized-Bronze Sacred Windbell Arch at (0.0, 26.0, -448.0)
	var wb_arch: Node3D = Node3D.new()
	wb_arch.name = "R37_SacredWindbellArch"
	wb_arch.position = Vector3(0.0, H_Z9_ALTAR_Y, -448.0)
	g.add_child(wb_arch)

	var col_stone_tint: Color = Color(0.87, 0.86, 0.81)
	var bronze_tint: Color = Color(0.62, 0.49, 0.29)
	var dark_bronze_tint: Color = Color(0.36, 0.31, 0.24)
	for sgn_w: float in [-1.0, 1.0]:
		var wtag: String = "W" if sgn_w < 0.0 else "E"
		var wx: float = sgn_w * 6.20
		_mats.add_solid_prop_box(wb_arch, "ArchPlinthBase_%s" % wtag, Vector3(wx, 0.31, 0.0), Vector3(2.48, 0.62, 2.48), Vector3.ZERO, "r36_ruins_carved_stone", 2.4, col_stone_tint, LAYER_SOLID, true)
		_mats.add_solid_prop_box(wb_arch, "ArchPlinthTier_%s" % wtag, Vector3(wx, 0.79, 0.0), Vector3(2.04, 0.34, 2.04), Vector3.ZERO, "r36_ruins_carved_stone", 2.0, Color(0.89, 0.88, 0.83), LAYER_SOLID, true)
		_mats.add_solid_cylinder(wb_arch, "ArchCol_%s" % wtag, Vector3(wx, 0.96, 0.0), 0.82, 6.90, "r36_ruins_carved_stone", 8, 2.8, col_stone_tint, LAYER_SOLID, true)
		for bi_c: int in range(3):
			var cy_r: float = [1.48, 4.42, 7.36][bi_c]
			_mats.add_solid_prop_box(wb_arch, "ArchBronzeCollar_%s_%d" % [wtag, bi_c], Vector3(wx, cy_r, 0.0), Vector3(1.80, 0.24, 1.80), Vector3.ZERO, "r36_ruins_carved_stone", 1.8, dark_bronze_tint, LAYER_SOLID, true)
		_mats.add_solid_prop_box(wb_arch, "ArchCap_%s" % wtag, Vector3(wx, 8.08, 0.0), Vector3(2.38, 0.44, 2.38), Vector3.ZERO, "r36_ruins_carved_stone", 2.2, col_stone_tint, LAYER_SOLID, true)
		_record_audit("r37_windbell_arch_pillar_%s" % wtag.to_lower(), "landmark", Vector3(wx, H_Z9_ALTAR_Y, -448.0), Vector3(2.5, 8.5, 2.5), H_Z9_ALTAR_Y, wb_arch)

	# Sculpted multi-tier sanctuary lintel + swept upturned cornice wings (0 raw yellow blocks!)
	_mats.add_solid_prop_box(wb_arch, "ArchStoneArchitrave", Vector3(0.0, 8.63, 0.0), Vector3(14.80, 0.66, 2.10), Vector3.ZERO, "r36_ruins_carved_stone", 3.2, col_stone_tint, LAYER_SOLID, true)
	_mats.add_solid_prop_box(wb_arch, "ArchBronzeFrieze", Vector3(0.0, 9.18, 0.0), Vector3(13.80, 0.44, 2.26), Vector3.ZERO, "r36_ruins_carved_stone", 2.8, dark_bronze_tint, LAYER_SOLID, true)
	_mats.add_solid_prop_box(wb_arch, "ArchCrownStone", Vector3(0.0, 9.61, 0.0), Vector3(15.60, 0.42, 2.48), Vector3.ZERO, "r36_ruins_carved_stone", 3.0, Color(0.90, 0.88, 0.83), LAYER_SOLID, true)
	for sgn_e: float in [-1.0, 1.0]:
		var etag: String = "W" if sgn_e < 0.0 else "E"
		_mats.add_solid_prop_box(wb_arch, "ArchEaveWing_%s" % etag, Vector3(sgn_e * 8.10, 9.86, 0.0), Vector3(2.20, 0.34, 2.62), Vector3(0.0, 0.0, sgn_e * 12.0), "r36_ruins_carved_stone", 2.4, dark_bronze_tint, LAYER_SOLID, true)
		var cb_rib: int = wb_arch.get_child_count()
		R30Kit.add_pennant_banner(wb_arch, _mats, "R37_ArchRibbon_%s" % etag, Vector3(sgn_e * 4.35, 6.90, 0.0), 0.72, 2.45, 0.0, "crimson_guild" if sgn_e < 0.0 else "teal_festival", true)
		for ci_r: int in range(cb_rib, wb_arch.get_child_count()):
			_rename_child_meshes_prefix(wb_arch.get_child(ci_r), "Banner_")
	_mats.add_solid_prop_box(wb_arch, "ArchCenterPedestal", Vector3(0.0, 10.06, 0.0), Vector3(3.10, 0.48, 2.18), Vector3.ZERO, "r36_ruins_carved_stone", 2.0, bronze_tint, LAYER_SOLID, true)
	_mats.add_solid_prop_box(wb_arch, "ArchCenterNeck", Vector3(0.0, 10.52, 0.0), Vector3(1.55, 0.44, 1.55), Vector3.ZERO, "r36_ruins_carved_stone", 1.6, dark_bronze_tint, LAYER_SOLID, true)
	_mats.add_solid_prop_box(wb_arch, "ArchSacredFinial", Vector3(0.0, 11.06, 0.0), Vector3(0.86, 0.64, 0.86), Vector3.ZERO, "r36_ruins_carved_stone", 1.4, bronze_tint, LAYER_SOLID, true)

	# Giant 24-sided Antique-Bronze Sacred Windbell + Relief Bands + Dark Metallic Clapper & Wind-Vane
	_sacred_windbell_pivot = Node3D.new()
	_sacred_windbell_pivot.name = "SacredWindbellPivot"
	_sacred_windbell_pivot.position = Vector3(0.0, 8.28, 0.0)
	_sacred_windbell_pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	wb_arch.add_child(_sacred_windbell_pivot)
	_mats.mark_no_batch(_sacred_windbell_pivot)

	var r37_mats_b: R37Materials = _mats as R37Materials
	var bronze_bell_mat: ShaderMaterial = r37_mats_b.get_highlands_bronze_mat(false) if r37_mats_b != null else _mats.get_world_mat("r36_ruins_carved_stone", Vector2.ONE, bronze_tint, false, false)
	var dark_bronze_mat: ShaderMaterial = r37_mats_b.get_highlands_bronze_mat(true) if r37_mats_b != null else _mats.get_world_mat("r36_ruins_carved_stone", Vector2.ONE, dark_bronze_tint, false, false)

	var bell_st: SurfaceTool = SurfaceTool.new()
	bell_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_emit_frustum_tier(bell_st, 0.16, 0.16, -0.96, 0.00, 12, 1.2, false, false)
	_emit_frustum_tier(bell_st, 0.96, 0.64, -1.96, -0.94, 24, 2.2, true, true)
	_emit_frustum_tier(bell_st, 1.32, 0.96, -2.76, -1.95, 24, 2.2, false, true)
	_emit_frustum_tier(bell_st, 1.48, 1.31, -3.02, -2.75, 24, 2.2, false, true)
	bell_st.generate_tangents()
	var bell_mesh: ArrayMesh = bell_st.commit()
	if bell_mesh != null and bell_mesh.get_surface_count() > 0:
		bell_mesh.surface_set_material(0, bronze_bell_mat)
	var bell_mi: MeshInstance3D = MeshInstance3D.new()
	bell_mi.name = "SacredBronzeWindbell"
	bell_mi.mesh = bell_mesh
	bell_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_sacred_windbell_pivot.add_child(bell_mi)

	var band_st: SurfaceTool = SurfaceTool.new()
	band_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_emit_frustum_tier(band_st, 1.03, 0.97, -1.90, -1.72, 24, 1.6, true, true)
	_emit_frustum_tier(band_st, 1.39, 1.31, -2.70, -2.52, 24, 1.6, true, true)
	band_st.generate_tangents()
	var band_mesh: ArrayMesh = band_st.commit()
	if band_mesh != null and band_mesh.get_surface_count() > 0:
		band_mesh.surface_set_material(0, dark_bronze_mat)
	var band_mi: MeshInstance3D = MeshInstance3D.new()
	band_mi.name = "SacredBellPatinaBands"
	band_mi.mesh = band_mesh
	band_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_sacred_windbell_pivot.add_child(band_mi)

	var clapper_st: SurfaceTool = SurfaceTool.new()
	clapper_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_emit_frustum_tier(clapper_st, 0.06, 0.06, -3.26, -2.35, 8, 1.0, true, true)
	_emit_frustum_tier(clapper_st, 0.28, 0.14, -3.52, -3.25, 12, 1.2, true, true)
	_emit_frustum_tier(clapper_st, 0.14, 0.28, -3.78, -3.52, 12, 1.2, true, true)
	clapper_st.generate_tangents()
	var clapper_mesh: ArrayMesh = clapper_st.commit()
	if clapper_mesh != null and clapper_mesh.get_surface_count() > 0:
		clapper_mesh.surface_set_material(0, dark_bronze_mat)
	var clapper_mi: MeshInstance3D = MeshInstance3D.new()
	clapper_mi.name = "SacredBronzeClapper"
	clapper_mi.mesh = clapper_mesh
	clapper_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_sacred_windbell_pivot.add_child(clapper_mi)

	var vane_mi: MeshInstance3D = MeshInstance3D.new()
	vane_mi.name = "SacredWindVanePlaque"
	vane_mi.mesh = _mats.make_box_mesh(Vector3(0.42, 0.72, 0.08), "r36_ruins_carved_stone", 1.2, bronze_tint)
	vane_mi.material_override = bronze_bell_mat
	vane_mi.position = Vector3(0.0, -4.18, 0.0)
	vane_mi.rotation_degrees.y = 24.0
	vane_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_sacred_windbell_pivot.add_child(vane_mi)

	var bell_light: OmniLight3D = OmniLight3D.new()
	bell_light.name = "SacredWindbellLight"
	bell_light.position = Vector3(0.0, 5.20, 1.60)
	bell_light.light_color = Color("#FFE2A8")
	bell_light.light_energy = 1.65
	bell_light.omni_range = 15.0
	bell_light.shadow_enabled = false
	wb_arch.add_child(bell_light)
	_register_light(bell_light, true, 0.10, 0.4)


# ---------------------------------------------------------------------------
# 7. Perimeters, Spaced Highland Pines/Cypress & MultiMesh Windbell Flowers
# ---------------------------------------------------------------------------
func _build_r37_perimeters_and_trees() -> void:
	var g: Node3D = _make_group("R37_PerimetersAndTrees")

	# Safety split-rail cliff guardrails on side/west rims + OPEN carved stone balustrade on +26m North Cliff Vista!
	_add_split_rail_fence(g, "R37_AltarWestFence", Vector3(-37.2, H_Z9_ALTAR_Y, -455.2), Vector3(-37.2, H_Z9_ALTAR_Y, -406.8))
	_add_split_rail_fence(g, "R37_AltarEastFence", Vector3( 37.2, H_Z9_ALTAR_Y, -455.2), Vector3( 37.2, H_Z9_ALTAR_Y, -406.8))
	_add_split_rail_fence(g, "R37_T3WestFence", Vector3(-87.2, H_T3_Y, -405.2), Vector3(-87.2, H_T3_Y, -328.8))
	_add_split_rail_fence(g, "R37_EastRimFence", Vector3( 87.2, H_BASE_Y, -327.2), Vector3(87.2, H_BASE_Y, -290.8))

	# Open Carved Stone North Balustrade (`z = -455.20, x = -36.8..+36.8`) opening 85% view to sky & Alpine peaks!
	_mats.add_solid_prop_box(
		g, "R37_AltarNorthBalustrade_GuardrailSill", Vector3(0.0, H_Z9_ALTAR_Y + 0.12, -455.20),
		Vector3(73.60, 0.24, 0.46), Vector3.ZERO, "r36_ruins_carved_stone", 3.2, Color(0.89, 0.87, 0.82), LAYER_SOLID | LAYER_GUARDRAIL, true
	)
	_mats.add_solid_prop_box(
		g, "R37_AltarNorthBalustrade_Handrail", Vector3(0.0, H_Z9_ALTAR_Y + 0.94, -455.20),
		Vector3(73.60, 0.14, 0.38), Vector3.ZERO, "r36_ruins_carved_stone", 3.2, Color(0.92, 0.90, 0.85), LAYER_SOLID | LAYER_GUARDRAIL, true
	)
	for b_i: int in range(31):
		var bx_s: float = -34.8 + float(b_i) * 2.32
		var is_sentinel: bool = (absf(absf(bx_s) - 14.0) < 1.0 or absf(absf(bx_s) - 25.5) < 1.0)
		if is_sentinel:
			var sh_p: float = 2.15 if absf(bx_s) > 20.0 else 1.72
			_mats.add_solid_prop_box(
				g, "R37_NorthVistaSentinel_%d" % b_i, Vector3(bx_s, H_Z9_ALTAR_Y + 0.24 + sh_p * 0.5, -455.20),
				Vector3(0.68, sh_p, 0.68), Vector3.ZERO, "r36_ruins_carved_stone", 2.0, Color(0.88, 0.86, 0.81), LAYER_SOLID | LAYER_GUARDRAIL, true
			)
			_mats.add_solid_prop_box(
				g, "R37_NorthVistaSentinelCap_%d" % b_i, Vector3(bx_s, H_Z9_ALTAR_Y + 0.24 + sh_p + 0.12, -455.20),
				Vector3(0.84, 0.24, 0.84), Vector3.ZERO, "r36_ruins_carved_stone", 1.6, Color(0.58, 0.46, 0.28), LAYER_SOLID | LAYER_GUARDRAIL, true
			)
		else:
			_mats.add_solid_prop_box(
				g, "R37_NorthBaluster_%d" % b_i, Vector3(bx_s, H_Z9_ALTAR_Y + 0.55, -455.20),
				Vector3(0.24, 0.64, 0.24), Vector3.ZERO, "r36_ruins_carved_stone", 1.4, Color(0.90, 0.88, 0.83), LAYER_SOLID | LAYER_GUARDRAIL, true
			)

	# Mossy Cliff Crags framing the +26m Altar wings & North Cliff edge (strictly outside arena lanes!)
	for ab_spec: Array in [
		["R37_AltarCrag_NW", Vector3(-31.5, H_Z9_ALTAR_Y - 0.14, -451.5), Vector3(1.65, 1.85, 1.60),  28.0, true],
		["R37_AltarCrag_NE", Vector3( 31.5, H_Z9_ALTAR_Y - 0.14, -451.5), Vector3(1.65, 1.85, 1.60), -28.0, false],
		["R37_AltarCrag_SW", Vector3(-32.8, H_Z9_ALTAR_Y - 0.14, -412.5), Vector3(1.50, 1.70, 1.50), -36.0, false],
		["R37_AltarCrag_SE", Vector3( 32.8, H_Z9_ALTAR_Y - 0.14, -412.5), Vector3(1.50, 1.70, 1.50),  36.0, true],
	]:
		_add_outskirts_boulder(g, str(ab_spec[0]), ab_spec[1] as Vector3, ab_spec[2] as Vector3, float(ab_spec[3]), bool(ab_spec[4]), H_Z9_ALTAR_Y + 0.4, H_Z9_ALTAR_Y)

	var tree_specs: Array[Array] = [
		["pine_tall",    Vector3(-22.2, 17.10, -304.0), 1.24,  22.0, Color(0.94, 0.99, 0.92)],
		["cypress",      Vector3( 22.2, 17.10, -304.0), 1.24, -18.0, Color(0.92, 0.98, 0.92)],
		["pine_cluster", Vector3(-22.6, 15.85, -319.5), 1.18,  48.0, Color(0.95, 1.00, 0.92)],
		["pine_tall",    Vector3( 22.6, 15.85, -319.5), 1.20, -40.0, Color(0.94, 1.00, 0.92)],
		["cypress",      Vector3(-18.2, H_BASE_Y, -325.8), 1.16,  30.0, Color(0.92, 0.98, 0.92)],
		["oak_organic",  Vector3( 18.2, H_BASE_Y, -325.8), 1.12, -28.0, Color(0.98, 1.00, 0.90)],
		["pine_tall",    Vector3( 15.5, H_BASE_Y, -342.0), 1.18,  34.0, Color(0.94, 0.99, 0.92)],
		["cypress",      Vector3( 16.0, H_BASE_Y, -374.0), 1.22, -16.0, Color(0.92, 0.98, 0.92)],
		["oak_organic",  Vector3( 36.0, H_BASE_Y, -398.5), 1.14,  84.0, Color(0.98, 1.00, 0.90)],
		["pine_tall",    Vector3( 62.5, H_BASE_Y, -399.5), 1.20, -52.0, Color(0.94, 0.99, 0.92)],
		["cypress",      Vector3( 52.0, H_BASE_Y, -312.0), 1.18,  14.0, Color(0.92, 0.98, 0.92)],
		["pine_cluster", Vector3( 72.0, H_BASE_Y, -310.0), 1.14,  68.0, Color(0.94, 1.00, 0.92)],
		["pine_tall",    Vector3(-68.0, H_BASE_Y, -312.0), 1.18, -32.0, Color(0.94, 0.99, 0.92)],
		["oak_organic",  Vector3(-38.0, H_T2_Y,   -334.0), 1.12,  28.0, Color(1.00, 0.98, 0.88)],
		["cypress",      Vector3(-82.0, H_T3_Y,   -394.0), 1.26,  16.0, Color(0.92, 0.98, 0.92)],
		["pine_tall",    Vector3(-72.0, H_T3_Y,   -400.0), 1.22, -44.0, Color(0.94, 0.99, 0.92)],
		["pine_cluster", Vector3(-68.0, H_T3_Y,   -365.0), 1.18,  26.0, Color(0.96, 1.00, 0.92)],
		["cypress",      Vector3(-82.5, H_T3_Y,   -354.0), 1.22, -20.0, Color(0.92, 0.98, 0.92)],
		["cypress",      Vector3(-32.5, H_Z9_ALTAR_Y, -418.0), 1.24,  24.0, Color(0.92, 0.98, 0.92)],
		["cypress",      Vector3( 32.5, H_Z9_ALTAR_Y, -418.0), 1.24, -24.0, Color(0.92, 0.98, 0.92)],
		["pine_cluster", Vector3(-28.5, H_Z9_ALTAR_Y, -432.0), 1.20,  38.0, Color(0.94, 0.99, 0.92)],
		["pine_cluster", Vector3( 28.5, H_Z9_ALTAR_Y, -432.0), 1.20, -38.0, Color(0.94, 0.99, 0.92)],
		["pine_tall",    Vector3(-33.5, H_Z9_ALTAR_Y, -445.0), 1.26,  52.0, Color(0.94, 0.99, 0.92)],
		["pine_tall",    Vector3( 33.5, H_Z9_ALTAR_Y, -445.0), 1.26, -52.0, Color(0.94, 0.99, 0.92)],
		["cypress",      Vector3(-23.0, H_Z9_ALTAR_Y, -451.0), 1.14,  18.0, Color(0.92, 0.98, 0.92)],
		["cypress",      Vector3( 23.0, H_Z9_ALTAR_Y, -451.0), 1.14, -18.0, Color(0.92, 0.98, 0.92)],
		["pine_cluster", Vector3( 82.8, 24.40, -385.5), 1.24,  38.0, Color(0.94, 1.00, 0.92)],
		["cypress",      Vector3( 82.8, 24.40, -366.5), 1.22, -26.0, Color(0.92, 0.98, 0.92)],
	]
	_r37_tree_count = 0
	for ti: int in range(tree_specs.size()):
		var ts: Array = tree_specs[ti]
		var kind: String = str(ts[0])
		var tp: Vector3 = ts[1] as Vector3
		var sc: float = float(ts[2])
		var yaw: float = float(ts[3])
		var tint: Color = ts[4] as Color
		var tn: Node3D
		if kind == "pine_tall":
			tn = R28Trees.add_3d_pine_tall(g, _mats, "R37_Tree_%d" % ti, tp, sc, yaw, tint)
		elif kind == "pine_cluster":
			tn = R28Trees.add_3d_pine_cluster(g, _mats, "R37_Tree_%d" % ti, tp, sc, yaw, tint)
		elif kind == "cypress":
			tn = R28Trees.add_3d_cypress(g, _mats, "R37_Tree_%d" % ti, tp, sc, yaw, tint)
		else:
			tn = R28Trees.add_3d_oak_organic(g, _mats, "R37_Tree_%d" % ti, tp, sc, yaw, tint)
		_upgrade_foliage_to_r29_low_sway(tn)
		_record_audit("r37_tree_%d" % ti, "tree", tp, Vector3(1.2, 5.2, 1.2), tp.y, tn)
		_r37_tree_count += 1


func _is_r37_foliage_excluded(x: float, z: float) -> bool:
	if absf(x) <= 4.65 and z >= -382.5 and z <= -290.0:
		return true
	if absf(x) >= 18.8 and z >= -324.8 and z <= -290.0:
		return true
	if x >= -19.5 and x <= -6.0 and z >= -322.5 and z <= -310.0:
		return true
	if x >= 27.5 and x <= 88.5 and z >= -394.5 and z <= -339.5:
		return true
	if x >= -62.0 and x <= -50.0 and z >= -389.0 and z <= -375.0:
		return true
	if x >= -84.0 and x <= -74.5 and z >= -346.5 and z <= -337.5:
		return true
	if absf(x) <= 24.5 and z >= -453.0 and z <= -405.5:
		return true
	if absf(x) <= 8.8 and z >= -406.5 and z <= -381.5:
		return true
	if x >= -30.5 and x <= -19.5 and z >= -349.0 and z <= -339.5:
		return true
	if x >= -48.5 and x <= -37.5 and z >= -371.0 and z <= -361.5:
		return true
	return false


func _build_r37_windbell_blossom_mesh() -> ArrayMesh:
	# Lush 5-stem crossed 3D bellflower bouquet (`0.46..0.68m` scaled height) visible in BOTH oblique (03) & overhead (10) views.
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for li: int in range(4):
		var a_rad: float = deg_to_rad(float(li) * 90.0 + 22.0)
		var dx: float = cos(a_rad)
		var dz: float = sin(a_rad)
		var tx: float = -dz
		var tz: float = dx
		var nrm: Vector3 = Vector3(dx * 0.25, 0.96, dz * 0.25).normalized()
		var p_base: Vector3 = Vector3(dx * 0.015, -0.01, dz * 0.015)
		var p_ml: Vector3 = Vector3(dx * 0.11 - tx * 0.055, 0.11, dz * 0.11 - tz * 0.055)
		var p_mr: Vector3 = Vector3(dx * 0.11 + tx * 0.055, 0.11, dz * 0.11 + tz * 0.055)
		var p_tip: Vector3 = Vector3(dx * 0.20, 0.19, dz * 0.20)
		st.set_normal(nrm); st.set_color(Color(0.0, 0.0, 0.0, 1.0)); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(p_base)
		st.set_normal(nrm); st.set_color(Color(0.24, 0.24, 0.24, 1.0)); st.set_uv(Vector2(0.0, 0.5)); st.add_vertex(p_ml)
		st.set_normal(nrm); st.set_color(Color(0.38, 0.38, 0.38, 1.0)); st.set_uv(Vector2(0.5, 0.85)); st.add_vertex(p_tip)
		st.set_normal(nrm); st.set_color(Color(0.0, 0.0, 0.0, 1.0)); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(p_base)
		st.set_normal(nrm); st.set_color(Color(0.38, 0.38, 0.38, 1.0)); st.set_uv(Vector2(0.5, 0.85)); st.add_vertex(p_tip)
		st.set_normal(nrm); st.set_color(Color(0.24, 0.24, 0.24, 1.0)); st.set_uv(Vector2(1.0, 0.5)); st.add_vertex(p_mr)

	var stems: Array[Array] = [
		[15.0, 0.44, 0.095], [88.0, 0.39, 0.115], [162.0, 0.47, 0.088],
		[234.0, 0.41, 0.112], [306.0, 0.45, 0.098],
	]
	for ss: Array in stems:
		var a_r: float = deg_to_rad(float(ss[0]))
		var dx: float = cos(a_r)
		var dz: float = sin(a_r)
		var tx: float = -dz
		var tz: float = dx
		var top_c: Vector3 = Vector3(dx * float(ss[2]), float(ss[1]), dz * float(ss[2]))
		var stem_n: Vector3 = Vector3(dx * 0.18, 0.98, dz * 0.18).normalized()
		st.set_normal(stem_n); st.set_color(Color(0.0, 0.0, 0.0, 1.0)); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(Vector3(-tx * 0.020, 0.0, -tz * 0.020))
		st.set_normal(stem_n); st.set_color(Color(0.42, 0.42, 0.42, 1.0)); st.set_uv(Vector2(0.5, 0.8)); st.add_vertex(top_c)
		st.set_normal(stem_n); st.set_color(Color(0.0, 0.0, 0.0, 1.0)); st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(Vector3(tx * 0.020, 0.0, tz * 0.020))

		# 4 flared bell petals (wide open upward cup + side petal fins -> 100% crisp blossom hue via COLOR.r >= 0.88)
		for pi: int in range(4):
			var pa0: float = a_r + float(pi) * (TAU / 4.0)
			var pdx: float = cos(pa0)
			var pdz: float = sin(pa0)
			var ptx: float = -pdz
			var ptz: float = pdx
			var p_nrm: Vector3 = Vector3(pdx * 0.35, 0.93, pdz * 0.35).normalized()
			var c_bot: Vector3 = top_c + Vector3(0.0, -0.015, 0.0)
			var p_w1: Vector3 = top_c + Vector3(pdx * 0.068 - ptx * 0.046, 0.036, pdz * 0.068 - ptz * 0.046)
			var p_w2: Vector3 = top_c + Vector3(pdx * 0.068 + ptx * 0.046, 0.036, pdz * 0.068 + ptz * 0.046)
			var p_end: Vector3 = top_c + Vector3(pdx * 0.122, 0.066, pdz * 0.122)
			st.set_normal(p_nrm); st.set_color(Color(0.88, 0.88, 0.88, 1.0)); st.set_uv(Vector2(0.5, 0.85)); st.add_vertex(c_bot)
			st.set_normal(p_nrm); st.set_color(Color(0.96, 0.96, 0.96, 1.0)); st.set_uv(Vector2(0.1, 0.95)); st.add_vertex(p_w1)
			st.set_normal(p_nrm); st.set_color(Color(1.00, 1.00, 1.00, 1.0)); st.set_uv(Vector2(0.5, 1.00)); st.add_vertex(p_end)
			st.set_normal(p_nrm); st.set_color(Color(0.88, 0.88, 0.88, 1.0)); st.set_uv(Vector2(0.5, 0.85)); st.add_vertex(c_bot)
			st.set_normal(p_nrm); st.set_color(Color(1.00, 1.00, 1.00, 1.0)); st.set_uv(Vector2(0.5, 1.00)); st.add_vertex(p_end)
			st.set_normal(p_nrm); st.set_color(Color(0.96, 0.96, 0.96, 1.0)); st.set_uv(Vector2(0.9, 0.95)); st.add_vertex(p_w2)
	return st.commit()


func _build_r37_windbell_flower_multimesh() -> void:
	var g: Node3D = _make_group("R37_WindbellFlowerMeadows")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 370811

	# Linear-space saturated hues (INSTANCE_CUSTOM skips sRGB->Linear!) so blossoms stay vivid marigold & sky-blue under sun!
	var amber_palette: Array[Color] = [
		Color(0.94, 0.26, 0.015, 1.0),
		Color(0.82, 0.17, 0.010, 1.0),
		Color(1.00, 0.36, 0.025, 1.0),
	]
	var sky_palette: Array[Color] = [
		Color(0.030, 0.28, 0.96, 1.0),
		Color(0.055, 0.38, 1.00, 1.0),
		Color(0.020, 0.20, 0.86, 1.0),
	]

	var flower_zones: Array[Dictionary] = [
		{"x0": -28.0, "x1": -13.0, "z0": -401.0, "z1": -330.0, "y": H_T1_Y, "w": 0.15},
		{"x0": -58.0, "x1": -31.5, "z0": -358.0, "z1": -330.0, "y": H_T2_Y, "w": 0.21},
		{"x0": -46.5, "x1": -31.5, "z0": -401.0, "z1": -372.0, "y": H_T2_Y, "w": 0.14},
		{"x0": -85.5, "x1": -61.5, "z0": -358.0, "z1": -330.0, "y": H_T3_Y, "w": 0.15},
		{"x0": -85.5, "x1": -49.5, "z0": -403.0, "z1": -362.0, "y": H_T3_Y, "w": 0.19},
		{"x0": -18.5, "x1": -5.0,  "z0": -326.0, "z1": -298.0, "y": H_BASE_Y, "w": 0.05},
		{"x0":   5.0, "x1": 18.5,  "z0": -326.0, "z1": -298.0, "y": H_BASE_Y, "w": 0.04},
		{"x0": -36.5, "x1": -25.0, "z0": -452.5, "z1": -408.0, "y": H_Z9_ALTAR_Y, "w": 0.035},
		{"x0":  25.0, "x1":  36.5, "z0": -452.5, "z1": -408.0, "y": H_Z9_ALTAR_Y, "w": 0.035},
	]

	var amber_xfs: Array[Transform3D] = []
	var amber_cust: Array[Color] = []
	var sky_xfs: Array[Transform3D] = []
	var sky_cust: Array[Color] = []
	var grass_xfs: Array[Transform3D] = []
	var grass_cust: Array[Color] = []

	var total_amber: int = 3800
	var total_sky: int = 2600
	var total_grass: int = 1800

	for zd: Dictionary in flower_zones:
		var qa: int = int(round(float(total_amber) * float(zd["w"])))
		var qs: int = int(round(float(total_sky) * float(zd["w"])))
		var qg: int = int(round(float(total_grass) * float(zd["w"])))
		_scatter_r37_tufts(rng, zd, qa, amber_xfs, amber_cust, 1.06, 1.38, 1.12, 1.46, true, amber_palette)
		_scatter_r37_tufts(rng, zd, qs, sky_xfs, sky_cust, 1.04, 1.34, 1.08, 1.42, true, sky_palette)
		_scatter_r37_tufts(rng, zd, qg, grass_xfs, grass_cust, 1.00, 1.38, 0.96, 1.34, false, [])

	var flower_mesh: ArrayMesh = _build_r37_windbell_blossom_mesh()
	var grass_mesh: ArrayMesh = _build_r36_grass_tuft_mesh()
	var r37_mats: R37Materials = _mats as R37Materials
	var amber_mat: ShaderMaterial = r37_mats.get_highlands_flower_blades_3d_mat("amber") if r37_mats != null else _mats.get_grass_blades_3d_mat(true)
	var sky_mat: ShaderMaterial = r37_mats.get_highlands_flower_blades_3d_mat("sky") if r37_mats != null else _mats.get_grass_blades_3d_mat(true)
	var grass_mat: ShaderMaterial = r37_mats.get_highlands_flower_blades_3d_mat("meadow") if r37_mats != null else _mats.get_grass_blades_3d_mat(false)

	var c_before: int = _foliage_chunks.size()
	_spawn_chunked_multimeshes(g, "R37_AmberWindbells3D_MMI", flower_mesh, amber_mat, amber_xfs, amber_cust, 56.0, 104.0)
	_spawn_chunked_multimeshes(g, "R37_SkyWindbells3D_MMI", flower_mesh, sky_mat, sky_xfs, sky_cust, 56.0, 104.0)
	_spawn_chunked_multimeshes(g, "R37_HighlandGrass3D_MMI", grass_mesh, grass_mat, grass_xfs, grass_cust, 56.0, 104.0)
	while _foliage_chunks.size() > c_before:
		var popped: MultiMeshInstance3D = _foliage_chunks.pop_back() as MultiMeshInstance3D
		if popped != null:
			_r37_foliage_chunks.append(popped)

	_r37_amber_flower_count = amber_xfs.size()
	_r37_sky_flower_count = sky_xfs.size()
	_r37_grass_count = grass_xfs.size()


func _scatter_r37_tufts(
	rng: RandomNumberGenerator, zd: Dictionary, quota: int,
	xfs: Array[Transform3D], customs: Array[Color],
	sxz_min: float, sxz_max: float, sy_min: float, sy_max: float,
	use_pal: bool, palette: Array[Color]
) -> void:
	var placed: int = 0
	var tries: int = 0
	var x0: float = float(zd["x0"])
	var x1: float = float(zd["x1"])
	var z0: float = float(zd["z0"])
	var z1: float = float(zd["z1"])
	var py: float = float(zd["y"])
	while placed < quota and tries < quota * 6:
		tries += 1
		var px: float = rng.randf_range(x0, x1)
		var pz: float = rng.randf_range(z0, z1)
		if _is_r37_foliage_excluded(px, pz):
			continue
		var b: Basis = Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis(Vector3.RIGHT, deg_to_rad(rng.randf_range(-8.0, 8.0)))
		var sxz: float = rng.randf_range(sxz_min, sxz_max)
		var sy: float = rng.randf_range(sy_min, sy_max)
		b = b.scaled(Vector3(sxz, sy, sxz))
		xfs.append(Transform3D(b, Vector3(px, py, pz)))
		if use_pal and not palette.is_empty():
			var fc: Color = palette[rng.randi() % palette.size()]
			customs.append(Color(fc.r, fc.g, fc.b, rng.randf()))
		else:
			customs.append(Color(rng.randf(), 0.0, 0.0, rng.randf()))
		placed += 1


# ---------------------------------------------------------------------------
# 8. 8 Interactive Hinged Chests (`r37_chest_01..08`), Ranger NPC & Anchors
# ---------------------------------------------------------------------------
func _build_r37_treasure_chests_and_anchors() -> void:
	var g: Node3D = _make_group("R37_HighlandsTreasureChests")
	var specs: Array[Dictionary] = [
		{
			"id": "r37_chest_01", "name_zh": "风蚀石门补给箱",
			"pos": Vector3(16.5, H_BASE_Y, -306.0), "yaw": -135.0,
			"gold": 240, "item_id": "wind_canyon_tonic", "item_name": "风谷强效恢复药",
		},
		{
			"id": "r37_chest_02", "name_zh": "巡林哨站军需箱",
			"pos": Vector3(-18.5, H_BASE_Y, -319.5), "yaw": 55.0,
			"gold": 260, "item_id": "ranger_cloak_pin", "item_name": "翠谷巡林徽章",
		},
		{
			"id": "r37_chest_03", "name_zh": "沉水石亭秘宝箱",
			"pos": Vector3(48.0, H_PAVILION_Y + 0.025, -365.5), "yaw": 180.0,
			"gold": 320, "item_id": "emerald_spring_dew", "item_name": "翡翠清泉圣露",
		},
		{
			"id": "r37_chest_04", "name_zh": "飞瀑观澜岸边箱",
			"pos": Vector3(67.5, H_BASE_Y, -396.5), "yaw": -160.0,
			"gold": 350, "item_id": "cascade_pearl", "item_name": "云瀑鸣珠",
		},
		{
			"id": "r37_chest_05", "name_zh": "琥珀花海梯田箱",
			"pos": Vector3(-39.0, H_T2_Y, -352.0), "yaw": 35.0,
			"gold": 360, "item_id": "amber_bell_petal", "item_name": "琥珀风铃花蜜",
		},
		{
			"id": "r37_chest_06", "name_zh": "古风车磨坊藏宝箱",
			"pos": Vector3(-65.5, H_T3_Y, -382.0), "yaw": 90.0,
			"gold": 400, "item_id": "highland_gale_charm", "item_name": "高地疾风护符",
		},
		{
			"id": "r37_chest_07", "name_zh": "云崖跳台远眺箱",
			"pos": Vector3(-79.5, 22.60, -342.0), "yaw": 90.0,
			"gold": 450, "item_id": "skyward_feather_crest", "item_name": "云崖风羽纹章",
		},
		{
			"id": "r37_chest_08", "name_zh": "风神古祭坛圣遗箱",
			"pos": Vector3(16.0, H_Z9_ALTAR_Y, -445.0), "yaw": -145.0,
			"gold": 600, "item_id": "sacred_windbell_core", "item_name": "风神巨铃共鸣核心",
		},
	]

	var gold_pile_mat: ShaderMaterial = _mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.38, 1.12, 0.34), false, false, 1.45, Color(1.0, 0.84, 0.22))
	var ruby_gem_mat: ShaderMaterial = _mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.30, 0.22, 0.30), false, false, 1.65, Color(1.0, 0.20, 0.32))
	var sparkle_mat: ShaderMaterial = _mats.get_world_mat("plaster_warm_ochre", Vector2.ONE, Color(1.45, 1.28, 0.55), false, false, 1.90, Color(1.0, 0.92, 0.45))

	_r37_chest_count = 0
	for si: int in range(specs.size()):
		var sp: Dictionary = specs[si]
		var cid: String = str(sp["id"])
		var cname: String = str(sp["name_zh"])
		var cpos: Vector3 = sp["pos"] as Vector3

		var root: Node3D = Node3D.new()
		root.name = cid
		root.position = cpos
		root.rotation_degrees.y = float(sp["yaw"])
		g.add_child(root)
		_mats.mark_no_batch(root)

		_mats.add_solid_prop_box(root, "ChestBase", Vector3(0.0, 0.17, 0.0), Vector3(0.96, 0.34, 0.62), Vector3.ZERO, "wood_oak_furniture", 1.2, Color(0.84, 0.62, 0.40), LAYER_SOLID, false)
		for bx: float in [-0.36, 0.36]:
			_mats.add_solid_prop_box(root, "BrassBand_%.2f" % bx, Vector3(bx, 0.20, 0.0), Vector3(0.08, 0.34, 0.66), Vector3.ZERO, "plaster_warm_ochre", 0.6, Color(1.28, 1.04, 0.42), LAYER_SOLID, false)
		_mats.add_solid_prop_box(root, "BrassLock", Vector3(0.0, 0.28, 0.33), Vector3(0.16, 0.16, 0.05), Vector3.ZERO, "plaster_warm_ochre", 0.5, Color(1.32, 1.08, 0.46), LAYER_SOLID, false)

		var lid_piv: Node3D = Node3D.new()
		lid_piv.name = "LidPivot"
		lid_piv.position = Vector3(0.0, 0.37, -0.31)
		root.add_child(lid_piv)
		_mats.mark_no_batch(lid_piv)

		var lid_mi: MeshInstance3D = MeshInstance3D.new()
		lid_mi.name = "ChestLid"
		lid_mi.mesh = _mats.make_box_mesh(Vector3(0.98, 0.22, 0.64), "wood_oak_furniture", 1.2, Color(0.90, 0.68, 0.44))
		lid_mi.position = Vector3(0.0, 0.11, 0.31)
		lid_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		lid_piv.add_child(lid_mi)

		for lbx: float in [-0.36, 0.36]:
			var band_mi: MeshInstance3D = MeshInstance3D.new()
			band_mi.name = "LidBrass_%.2f" % lbx
			band_mi.mesh = _mats.make_box_mesh(Vector3(0.08, 0.22, 0.68), "plaster_warm_ochre", 0.6, Color(1.28, 1.04, 0.42))
			band_mi.position = Vector3(lbx, 0.14, 0.31)
			lid_piv.add_child(band_mi)

		var gold_int: Node3D = Node3D.new()
		gold_int.name = "GoldInterior"
		gold_int.visible = false
		root.add_child(gold_int)
		for gp_spec: Array in [
			["GoldCoinBed", Vector3(0.0, 0.452, 0.0), Vector3(0.74, 0.06, 0.38), Vector3.ZERO, false],
			["RubyGem", Vector3(0.0, 0.54, 0.02), Vector3(0.12, 0.12, 0.12), Vector3(22.0, 35.0, 14.0), true],
		]:
			var g_mi: MeshInstance3D = MeshInstance3D.new()
			g_mi.name = str(gp_spec[0])
			g_mi.mesh = _mats._build_uv_box_mesh(gp_spec[2] as Vector3, 0.5, 0.5, ruby_gem_mat if bool(gp_spec[4]) else gold_pile_mat)
			g_mi.position = gp_spec[1] as Vector3
			g_mi.rotation_degrees = gp_spec[3] as Vector3
			g_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			gold_int.add_child(g_mi)

		var gem_mi: MeshInstance3D = MeshInstance3D.new()
		gem_mi.name = "TreasureGem"
		gem_mi.mesh = _mats._build_uv_box_mesh(Vector3(0.20, 0.20, 0.20), 0.5, 0.5, gold_pile_mat)
		gem_mi.position = Vector3(0.0, 0.62, 0.0)
		gem_mi.rotation_degrees = Vector3(15.0, 45.0, 15.0)
		gem_mi.visible = false
		gem_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(gem_mi)

		var sparkles: Array[MeshInstance3D] = []
		for spi: int in range(4):
			var sp_mi: MeshInstance3D = MeshInstance3D.new()
			sp_mi.name = "Sparkle_%d" % spi
			sp_mi.mesh = _mats._build_uv_box_mesh(Vector3(0.075, 0.075, 0.075), 0.5, 0.5, sparkle_mat)
			sp_mi.rotation_degrees = Vector3(45.0, 45.0, 0.0)
			sp_mi.position = Vector3(0.0, 0.60, 0.0)
			sp_mi.visible = false
			sp_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(sp_mi)
			sparkles.append(sp_mi)

		var gl: OmniLight3D = OmniLight3D.new()
		gl.name = "ChestGlowLight"
		gl.position = Vector3(0.0, 0.72, 0.10)
		gl.light_color = Color("#FFE078")
		gl.light_energy = 0.72
		gl.omni_range = 3.8
		gl.shadow_enabled = false
		root.add_child(gl)
		_outskirts_lights.append(gl)

		var col_b: StaticBody3D = StaticBody3D.new()
		col_b.name = cid + "_Col"
		col_b.collision_layer = LAYER_SOLID
		col_b.collision_mask = 0
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.name = "CylCol"
		var cy: CylinderShape3D = CylinderShape3D.new()
		cy.radius = 0.62
		cy.height = 0.64
		cs.shape = cy
		cs.position = Vector3(0.0, 0.32, 0.0)
		col_b.add_child(cs)
		root.add_child(col_b)

		var entry: Dictionary = {
			"id": cid,
			"name_zh": cname,
			"pos": cpos,
			"space": "exterior",
			"floor_idx": 0,
			"attached_building_id": "",
			"attached_floor_idx": -99,
			"root_node": root,
			"reward_gold": int(sp["gold"]),
			"reward_item_id": str(sp["item_id"]),
			"reward_item_name": str(sp["item_name"]),
			"gold": int(sp["gold"]),
			"item": str(sp["item_name"]),
			"opened": false,
			"lid_pivot": lid_piv,
			"lid_node": lid_piv,
			"glow_light": gl,
			"glow_node": gl,
		}
		_treasure_chests.append(entry)
		_chest_by_id[cid] = entry
		_chest_anim_entries.append({
			"id": cid, "lid_pivot": lid_piv, "light": gl, "gem": gem_mi,
			"gold_interior": gold_int, "sparkles": sparkles,
			"cur_deg": 0.0, "target_deg": 0.0, "opened": false, "phase": float(si + 3) * 0.7,
		})
		_record_audit("treasure_" + cid, "prop", cpos, Vector3(1.0, 0.62, 0.66), cpos.y, root)
		_r37_chest_count += 1

	_npc_anchors.append({
		"id": "npc_highlands_ranger", "char_key": "guard_rain",
		"name": "高地巡林官 雷恩", "name_zh": "高地巡林官 雷恩",
		"role": "风鸣翠谷巡林哨卫", "service": "", "tier": "风鸣翠谷",
		"pos": Vector3(-7.8, H_BASE_Y, -312.5), "yaw_deg": 35.0,
		"shop_id": "", "dialogue_id": "r37_ranger_talk",
		"lines": [
			"跨过北境石关便是「风鸣翠谷与云崖高地」了！哨站篝火旁可以随时整备休息。",
			"东面是翡翠溪瀑与沉水石亭，西边三层琥珀风铃花梯田通往山顶古风车；若要挑战云崖 +26m 祭坛上的Lv.13岩石魔像，请先沿北方大石阶登上山巅！",
		],
	})

	_interact_anchors.append({
		"id": "highlands_campfire_rest", "kind": "camp_rest", "name": "高地商旅营地篝火",
		"label": "[E] 营地篝火 · 整备并恢复全队体力",
		"pos": Vector3(-10.5, H_BASE_Y, -312.2), "radius": 2.9,
		"line": "跃动的暖橙营火驱散了高地的凉风——队员们围绕篝火整备行囊，体力与灵韵渐渐充盈。",
	})
	_interact_anchors.append({
		"id": "cloudcliff_windbell_altar", "kind": "chapel_lore", "name": "云崖风神巨铃圣拱",
		"label": "[E] 瞻仰风神古铃圣拱 · 俯瞰风鸣翠谷与晨风王都",
		"pos": Vector3(0.0, H_Z9_ALTAR_Y, -444.5), "radius": 3.4,
		"line": "青铜风神巨铃在 +26m 云崖山风中发出清越悠长的共鸣！向南极目远眺：翡翠瀑布、琥珀花田、古遗址与跨海石桥尽收眼底，一直延伸至海畔的晨风王都！",
	})
