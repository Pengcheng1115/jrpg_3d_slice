extends Node3D
class_name R25HD2DMarketBuilder

## Round 25 XC2-Inspired Covered Arcade Market Street, Fountain Plaza,
## Elevated Skybridge & Golden-Hour Canyon Horizon Builder (76m x 64m).
## Strictly honors r25_contract.json -> world_coords and leaves
## X in [-11.4, +11.4], Z in [-26.5, -3.2] flat at Y = +2.4m for Grand Tavern.

const R25Materials := preload("res://scripts/round25_hd2d_xc2/r25_hd2d_materials.gd")

var _mats: R25Materials = null
var _root: Node3D = null
var _water_mats: Array[ShaderMaterial] = []
var _windmill_pivot: Node3D = null
var _fountain_droplets_mmi: MultiMeshInstance3D = null
var _fountain_droplets: Array[Dictionary] = []
var _windbell_pivots: Array[Dictionary] = []
var _lantern_lights: Array[Dictionary] = []
var _anim_t: float = 0.0

var _shop_anchors: Array[Dictionary] = []
var _npc_anchors: Array[Dictionary] = []
var _pigeon_anchors: Array[Vector3] = []
var _audit_items: Array[Dictionary] = []


func build(parent: Node3D, mats: R25Materials) -> void:
	_mats = mats
	_clear_state()

	_root = Node3D.new()
	_root.name = "R25HD2DMarketAndPlaza"
	parent.add_child(_root)

	_build_tier0_arcade_boulevard()
	_build_west_arcade_row()
	_build_east_arcade_row()
	_build_cross_street_skybridge()
	_build_grand_staircase_and_retaining()
	_build_tier1_fountain_plaza()
	_build_windbell_fountain(Vector3(0.0, 2.4, 1.0))
	_build_east_elevated_overlook_and_clocktower()
	_build_west_canyon_promenade()
	_build_perimeter_guardrails()
	_build_canyon_horizon_and_windmill()
	_register_anchors()


func _clear_state() -> void:
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null
	_water_mats.clear()
	_windmill_pivot = null
	_fountain_droplets_mmi = null
	_fountain_droplets.clear()
	_windbell_pivots.clear()
	_lantern_lights.clear()
	_shop_anchors.clear()
	_npc_anchors.clear()
	_pigeon_anchors.clear()
	_audit_items.clear()


func get_shop_anchors() -> Array[Dictionary]:
	return _shop_anchors.duplicate(true)


func get_npc_anchors() -> Array[Dictionary]:
	return _npc_anchors.duplicate(true)


func get_pigeon_anchors() -> Array[Vector3]:
	return _pigeon_anchors.duplicate()


func get_audit_items() -> Array[Dictionary]:
	return _audit_items.duplicate(true)


func step_animations(dt: float) -> void:
	_anim_t += dt
	for wm in _water_mats:
		if wm != null:
			wm.set_shader_parameter("u_anim_time", _anim_t)

	if _windmill_pivot != null and is_instance_valid(_windmill_pivot):
		_windmill_pivot.rotate_z(deg_to_rad(-10.0) * dt)

	for wb in _windbell_pivots:
		var node := wb["node"] as Node3D
		if node != null and is_instance_valid(node):
			var ph := float(wb["phase"])
			node.rotation.z = sin(_anim_t * 2.2 + ph) * 0.08
			node.rotation.x = cos(_anim_t * 1.7 + ph * 1.3) * 0.04

	for ll in _lantern_lights:
		var ol := ll["light"] as OmniLight3D
		if ol != null and is_instance_valid(ol):
			var base_e := float(ll["base_energy"])
			var ph := float(ll["phase"])
			ol.light_energy = base_e * (0.94 + 0.06 * sin(_anim_t * 4.5 + ph))

	_step_fountain_droplets(dt)


func _record_audit(id_str: String, cat: String, pos: Vector3, size: Vector3, floor_y: float, node: Node3D = null) -> void:
	_audit_items.append({
		"id": id_str,
		"category": cat,
		"pos": pos,
		"size": size,
		"floor_y": floor_y,
		"yaw": node.rotation_degrees.y if node != null else 0.0,
		"node": node,
	})


func _make_group(gname: String) -> Node3D:
	var n := Node3D.new()
	n.name = gname
	_root.add_child(n)
	return n


func _add_panel_box(
	parent: Node3D,
	pname: String,
	pos: Vector3,
	size: Vector3,
	tex_key: String,
	face_u_span: float,
	face_v_span: float,
	tint: Color = Color.WHITE,
	emissive: float = 0.0,
	add_collider: bool = false,
	col_layer: int = 2
) -> MeshInstance3D:
	var mi := _mats.add_textured_box(parent, pname, pos, size, tex_key, 1.0, tint, add_collider, col_layer)
	var mat := _mats.get_world_mat(tex_key, Vector2(1.0 / maxf(0.1, face_u_span), 1.0 / maxf(0.1, face_v_span)), tint, false, false)
	if emissive > 0.001:
		var dup := mat.duplicate() as ShaderMaterial
		dup.set_shader_parameter("emissive_strength", emissive)
		dup.set_shader_parameter("emissive_color", Color(1.0, 0.86, 0.56))
		mi.material_override = dup
	else:
		mi.material_override = mat
	return mi


func _add_streetlamp(parent: Node3D, l_name: String, base_pos: Vector3, light_energy: float = 1.15, range_m: float = 8.0, phase: float = 0.0) -> void:
	var g := Node3D.new()
	g.name = l_name
	g.position = base_pos
	parent.add_child(g)

	_mats.add_textured_box(g, "Plinth", Vector3(0.0, 0.22, 0.0), Vector3(0.38, 0.44, 0.38), "stone_foundation", 2.0, Color.WHITE, true, 2)
	_mats.add_cylinder_pillar(g, "Post", Vector3(0.0, 0.44, 0.0), 0.09, 2.70, "timber_beam_dark", 8, 2.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "Arm", Vector3(0.0, 3.06, 0.0), Vector3(0.46, 0.12, 0.14), "timber_beam_dark", 2.0, Color.WHITE, false, 2)
	_mats.add_prop_cutout(g, "LanternCutout", "prop_lantern_warm", Vector3(0.0, 2.52, 0.0), 0.48, 0.56, 0.0, true, 1.45)

	var ol := OmniLight3D.new()
	ol.name = "WarmLampLight"
	ol.position = Vector3(0.0, 2.80, 0.0)
	ol.light_color = Color("#FFD288")
	ol.light_energy = light_energy
	ol.omni_range = range_m
	ol.omni_attenuation = 1.25
	ol.shadow_enabled = false
	g.add_child(ol)
	_lantern_lights.append({"light": ol, "base_energy": light_energy, "phase": phase})
	_record_audit(l_name, "prop", base_pos, Vector3(0.42, 3.2, 0.42), base_pos.y, g)


func _add_hanging_windbell(parent: Node3D, b_name: String, pivot_pos: Vector3, phase: float) -> void:
	var pivot := Node3D.new()
	pivot.name = b_name
	pivot.position = pivot_pos
	parent.add_child(pivot)
	_mats.add_textured_box(pivot, "Cord", Vector3(0.0, -0.14, 0.0), Vector3(0.04, 0.28, 0.04), "timber_beam_dark", 2.0, Color.WHITE, false, 2)
	_mats.add_textured_box(pivot, "BellBody", Vector3(0.0, -0.34, 0.0), Vector3(0.18, 0.20, 0.18), "awning_teal_gold", 1.0, Color(1.15, 0.96, 0.55), false, 2)
	_mats.add_textured_box(pivot, "Tag", Vector3(0.0, -0.56, 0.0), Vector3(0.09, 0.24, 0.02), "awning_red_cream", 1.0, Color.WHITE, false, 2)
	_windbell_pivots.append({"node": pivot, "phase": phase})


func _add_water_quad(parent: Node3D, w_name: String, center_pos: Vector3, size_xz: Vector2, radial: bool, flow_dir: Vector2, px_density: float, foam_w: float, alpha: float = 0.90) -> MeshInstance3D:
	var pm := PlaneMesh.new()
	pm.size = size_xz
	pm.subdivide_width = 1
	pm.subdivide_depth = 1
	var mat := _mats.get_water_mat(radial, flow_dir, px_density, foam_w, not radial, alpha)
	_water_mats.append(mat)

	var mi := MeshInstance3D.new()
	mi.name = w_name
	mi.mesh = pm
	mi.material_override = mat
	mi.position = center_pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(mi)
	return mi


func _add_oak_tree(parent: Node3D, t_name: String, base_pos: Vector3, trunk_h: float = 2.6, canopy_scale: float = 1.0, yaw_deg: float = 0.0) -> void:
	var g := Node3D.new()
	g.name = t_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)

	# Grounded stone planter ring or moss mound + sturdy tapered oak trunk
	_mats.add_textured_box(g, "RootMound", Vector3(0.0, 0.06, 0.0), Vector3(1.15, 0.14, 1.15), "dirt_path_moss", 2.0, Color.WHITE, false, 2)
	_mats.add_cylinder_pillar(g, "Trunk", Vector3(0.0, 0.0, 0.0), 0.24 * canopy_scale, trunk_h, "timber_beam_dark", 8, 2.0, Color(1.08, 0.96, 0.86), true, 2)
	for bi in range(3):
		var ba := float(bi) * TAU / 3.0 + 0.35
		var br_pos := Vector3(cos(ba) * 0.45 * canopy_scale, trunk_h - 0.15, sin(ba) * 0.45 * canopy_scale)
		var br := _mats.add_rotated_textured_box(g, "Branch_%d" % bi, br_pos, Vector3(0.18 * canopy_scale, 0.95 * canopy_scale, 0.18 * canopy_scale), rad_to_deg(-ba), "timber_beam_dark", 2.0, Color.WHITE, false, 2)
		br.rotation_degrees.z = -32.0

	# Multi-plane crisp pixel-art foliage canopy (Octopath layered cutout crown - ZERO cubes!)
	var crown_base := Vector3(0.0, trunk_h - 0.85 * canopy_scale, 0.0)
	var cw := 3.6 * canopy_scale
	var ch := 3.2 * canopy_scale
	for ci in range(3):
		var cyaw := float(ci) * 60.0
		_mats.add_prop_cutout(g, "CrownPlane_%d" % ci, "prop_tree_canopy", crown_base, cw, ch, cyaw, false, 0.0)
	# Upper sun-kissed secondary crown slightly offset for lush 3D volume
	_mats.add_prop_cutout(g, "CrownUpper_A", "prop_tree_canopy", crown_base + Vector3(0.0, 0.85 * canopy_scale, 0.0), cw * 0.78, ch * 0.74, 30.0, false, 0.0)
	_mats.add_prop_cutout(g, "CrownUpper_B", "prop_tree_canopy", crown_base + Vector3(0.0, 0.85 * canopy_scale, 0.0), cw * 0.78, ch * 0.74, 120.0, false, 0.0)

	_record_audit(t_name, "tree", base_pos, Vector3(cw * 0.7, trunk_h + ch * 0.7, cw * 0.7), base_pos.y, g)


func _build_tier0_arcade_boulevard() -> void:
	var g := _make_group("Tier0_ArcadeBoulevard")

	# 1. Main Cobblestone Road (X in [-4.8, +4.8], Z in [+12.0, +35.6], Y_top = 0.0)
	_mats.add_textured_box(g, "MainCobbleRoad", Vector3(0.0, -0.40, 23.8), Vector3(9.6, 0.80, 23.6), "cobble_street", 4.0, Color.WHITE, true, 1)

	# West & East Sidewalk / Shop Floors flush at Y = 0.0 so player steps straight into open shops cleanly
	_mats.add_textured_box(g, "WestArcadeFloor", Vector3(-9.4, -0.40, 23.8), Vector3(9.2, 0.80, 23.6), "plaza_flagstone", 4.0, Color(0.98, 0.96, 0.94), true, 1)
	_mats.add_textured_box(g, "EastArcadeFloor", Vector3(9.4, -0.40, 23.8), Vector3(9.2, 0.80, 23.6), "plaza_flagstone", 4.0, Color(0.98, 0.96, 0.94), true, 1)

	# Central Inlaid Flagstone Runner & Crosswalks (strictly staggered heights so 0 coplanar Z-fighting)
	_mats.add_textured_box(g, "CenterStoneRunner", Vector3(0.0, 0.008, 23.0), Vector3(1.8, 0.016, 21.0), "plaza_flagstone", 4.0, Color(1.04, 1.01, 0.96), false, 1)
	for cz in [27.0, 19.5, 13.8]:
		_mats.add_textured_box(g, "Crosswalk_%.1f" % cz, Vector3(0.0, 0.010, cz), Vector3(8.2, 0.020, 1.7), "plaza_flagstone", 4.0, Color(1.03, 1.00, 0.95), false, 1)

	# Raised Stone Curbs between open shop entryways (Y_top = +0.10m, leaving wide 3.0m shop entries flush!)
	for sx in [-4.92, 4.92]:
		var side_tag := "W" if sx < 0.0 else "E"
		for seg in [[31.8, 29.8], [24.2, 22.2], [16.8, 15.6]]:
			var z0 := float(seg[1])
			var z1 := float(seg[0])
			var cz := (z0 + z1) * 0.5
			_mats.add_textured_box(g, "Curb_%s_%.1f" % [side_tag, cz], Vector3(sx, 0.05, cz), Vector3(0.32, 0.10, z1 - z0), "curb_stone", 3.0, Color.WHITE, false, 2)

	# Street Drainage Rills + Iron-Stone Grates + Subtle Pixel Puddles
	for side_x in [-4.35, 4.35]:
		var tag := "W" if side_x < 0.0 else "E"
		_add_water_quad(g, "DrainRill_%s" % tag, Vector3(side_x, 0.012, 23.0), Vector2(0.38, 21.0), false, Vector2(0.0, 1.0), 32.0, 0.22, 0.86)
		for gz in [29.0, 23.0, 16.5]:
			_mats.add_textured_box(g, "DrainGrate_%s_%.0f" % [tag, gz], Vector3(side_x, 0.014, gz), Vector3(0.46, 0.022, 0.72), "curb_stone", 1.5, Color(0.62, 0.64, 0.68), false, 1)
			_mats.add_textured_box(g, "MossPatch_%s_%.0f" % [tag, gz], Vector3(side_x * 1.06, 0.006, gz + 1.2), Vector3(0.55, 0.012, 1.15), "dirt_path_moss", 2.0, Color.WHITE, false, 1)

	# 8 Warm Glowing Streetlamps flanking Boulevard
	var lamp_zs := [30.5, 24.4, 17.4, 12.8]
	for i in range(lamp_zs.size()):
		var lz := float(lamp_zs[i])
		_add_streetlamp(g, "StreetLamp_W_%d" % i, Vector3(-4.52, 0.0, lz), 1.65, 8.8, float(i) * 0.9)
		_add_streetlamp(g, "StreetLamp_E_%d" % i, Vector3(4.52, 0.0, lz), 1.65, 8.8, float(i) * 0.9 + 1.4)

	# South Entrance Stone Gateway Archway (Z = +34.9, cleanly South of showcase camera Z=+33.8!)
	_mats.add_arch_opening(g, "SouthMarketGateArch", Vector3(0.0, 0.0, 34.9), 6.8, 4.8, 1.1, 0.0, "stone_foundation", "timber_beam_dark", 4.0, true)
	_mats.add_textured_box(g, "SouthGateWallW", Vector3(-9.2, 2.3, 34.9), Vector3(9.2, 4.6, 1.1), "stone_foundation", 4.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "SouthGateWallE", Vector3(9.2, 2.3, 34.9), Vector3(9.2, 4.6, 1.1), "stone_foundation", 4.0, Color.WHITE, true, 2)
	_mats.add_sloped_roof(g, "SouthGateRoof", Vector3(0.0, 5.5, 34.9), 9.4, 2.2, 1.6, 0.0, "roof_slate_blue", 2.0, Color.WHITE, true, false, "plaster_timber_cream")
	_mats.add_prop_cutout(g, "SouthGateBannerL", "prop_pennant_banner", Vector3(-4.1, 3.4, 34.25), 0.72, 1.35, 0.0, false, 0.0)
	_mats.add_prop_cutout(g, "SouthGateBannerR", "prop_pennant_banner", Vector3(4.1, 3.4, 34.25), 0.72, 1.35, 0.0, false, 0.0)

	# 3 Overhead Festival Windbell Pennant Lines spanning across the Boulevard
	var line_zs := [30.0, 23.0, 14.6]
	for li in range(line_zs.size()):
		var pz := float(line_zs[li])
		_mats.add_textured_box(g, "FestivalRope_%d" % li, Vector3(0.0, 4.65, pz), Vector3(10.0, 0.05, 0.05), "timber_beam_dark", 2.0, Color.WHITE, false, 2)
		for bi in range(7):
			var bx := -3.6 + float(bi) * 1.2
			var sag := -0.24 * sin(float(bi + 1) / 8.0 * PI)
			_mats.add_prop_cutout(g, "Pennant_%d_%d" % [li, bi], "prop_pennant_banner", Vector3(bx, 3.85 + sag, pz), 0.65, 0.78, 0.0, false, 0.0)
			if bi % 2 == 1:
				_add_hanging_windbell(g, "LineBell_%d_%d" % [li, bi], Vector3(bx + 0.45, 4.60 + sag, pz), float(li + bi) * 0.7)


func _build_west_arcade_row() -> void:
	var g := _make_group("Tier0_WestArcadeRow")
	# Continuous 2.5-story half-timber arcade building with 4.2m deep open ground-floor shops (X in [-9.4, -5.0])
	# Back wall at X = -9.8 (with rear wing extending to X = -13.4 so town houses have full 8.6m XC2 depth!)
	_mats.add_textured_box(g, "WestBackWall", Vector3(-9.8, 3.7, 22.8), Vector3(0.55, 7.4, 21.4), "plaster_timber_cream", 4.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "WestRearTownVolume", Vector3(-11.7, 3.6, 22.8), Vector3(3.4, 7.2, 21.2), "plaster_timber_cream", 4.0, Color(0.95, 0.94, 0.92), true, 2)
	_mats.add_textured_box(g, "WestBackPlinth", Vector3(-11.4, 0.75, 22.8), Vector3(3.9, 1.5, 21.4), "stone_foundation", 4.0, Color.WHITE, false, 2)
	# Partition dividers separating the 3 shops cleanly while keeping full front openness
	for div_z in [33.0, 23.6, 16.5, 12.1]:
		_mats.add_textured_box(g, "WestShopDivider_%.1f" % div_z, Vector3(-7.4, 1.85, div_z), Vector3(4.6, 3.7, 0.36), "plaster_timber_cream", 4.0, Color.WHITE, true, 2)
		_mats.add_textured_box(g, "WestDividerTrim_%.1f" % div_z, Vector3(-7.4, 0.55, div_z), Vector3(4.64, 1.10, 0.40), "stone_foundation", 4.0, Color.WHITE, false, 2)

	# Timber colonnade pillars & open arcade lintels along X = -5.05
	var post_zs := [32.8, 29.8, 25.0, 23.6, 21.5, 17.6, 16.5, 14.8, 12.2]
	for pzi in range(post_zs.size()):
		var pz := float(post_zs[pzi])
		_mats.add_textured_box(g, "WestPostBase_%d" % pzi, Vector3(-5.05, 0.22, pz), Vector3(0.46, 0.44, 0.46), "stone_foundation", 2.0, Color.WHITE, true, 2)
		_mats.add_cylinder_pillar(g, "WestPost_%d" % pzi, Vector3(-5.05, 0.44, pz), 0.16, 3.06, "timber_beam_dark", 8, 2.0, Color.WHITE, true, 2)

	# Upper 2F Facade (Y = 3.5..7.2) with protruding bay windows, flower boxes & varied roofs
	_mats.add_textured_box(g, "West2F_FloorSlab", Vector3(-7.1, 3.62, 22.6), Vector3(5.8, 0.28, 21.2), "timber_beam_dark", 4.0, Color.WHITE, true, 2)
	# 3 Distinct Architectural Bays aligned flush along X = -4.4 so 0 corner step smudge
	_mats.add_textured_box(g, "West2F_BayForge", Vector3(-7.1, 5.45, 28.4), Vector3(5.4, 3.4, 9.2), "plaster_warm_ochre", 4.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "West2F_BayFruit", Vector3(-7.1, 5.45, 20.1), Vector3(5.4, 3.4, 7.2), "plaster_timber_cream", 4.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "West2F_BayAlchemy", Vector3(-7.1, 5.45, 14.3), Vector3(5.4, 3.4, 4.4), "plaster_sage_trim", 4.0, Color.WHITE, true, 2)

	# Protruding 2F Bay Windows, Flower Boxes & Warm Leaded Windows facing street (+X) (skip Z=18.6 where bridge meets facade)
	for wz in [30.2, 26.6, 21.8, 14.3]:
		_add_panel_box(g, "WestBayWin_%.1f" % wz, Vector3(-4.22, 5.35, wz), Vector3(0.68, 1.95, 2.15), "window_warm_leaded", 2.15, 1.95, Color(1.04, 0.99, 0.92), 0.20, false, 2)
		_mats.add_textured_box(g, "WestBayRoof_%.1f" % wz, Vector3(-4.18, 6.42, wz), Vector3(0.84, 0.22, 2.40), "roof_terracotta", 1.5, Color.WHITE, false, 2)
		_mats.add_textured_box(g, "WestBayCorbel_%.1f" % wz, Vector3(-4.26, 4.26, wz), Vector3(0.64, 0.24, 2.25), "timber_beam_dark", 2.0, Color.WHITE, false, 2)
		_mats.add_prop_cutout(g, "WestFlowerBox_%.1f" % wz, "prop_flower_box", Vector3(-3.84, 4.38, wz), 1.45, 0.65, 90.0, false, 0.0)
	# Decorative 2F arched guild door facing the West Bridge landing at Z=18.0
	_add_panel_box(g, "WestBridgeDoorFrame", Vector3(-4.26, 5.85, 18.0), Vector3(0.22, 2.35, 1.65), "door_oak_arched", 1.65, 2.35, Color.WHITE, 0.0, false, 2)

	# Pitched Roofs & Chimneys (tile_m=2.0 for crisp slate/terracotta shingle density)
	_mats.add_sloped_roof(g, "WestRoof_Forge", Vector3(-7.1, 7.15, 28.4), 6.8, 9.8, 2.2, 0.0, "roof_terracotta", 2.0, Color.WHITE, false, false, "plaster_warm_ochre")
	_mats.add_sloped_roof(g, "WestRoof_Fruit", Vector3(-7.0, 7.15, 20.1), 7.0, 7.4, 2.5, 0.0, "roof_slate_blue", 2.0, Color.WHITE, false, false, "plaster_timber_cream")
	_mats.add_sloped_roof(g, "WestRoof_Alchemy", Vector3(-7.1, 7.15, 14.3), 6.8, 4.8, 2.1, 0.0, "roof_terracotta", 2.0, Color.WHITE, false, false, "plaster_sage_trim")
	# Stone Chimneys
	_mats.add_textured_box(g, "WestChimney_Forge", Vector3(-8.8, 8.6, 27.0), Vector3(1.1, 3.6, 1.1), "hearth_brick_stone", 3.0, Color.WHITE, false, 2)
	_mats.add_textured_box(g, "WestChimney_Alchemy", Vector3(-8.8, 8.3, 14.2), Vector3(0.9, 3.0, 0.9), "stone_foundation", 3.0, Color.WHITE, false, 2)

	# --- SHOP 1: Hawk's Open Forge (Z = +27.0) ---
	_mats.add_textured_box(g, "ForgeHearthBase", Vector3(-8.8, 0.75, 27.0), Vector3(1.5, 1.5, 2.4), "hearth_brick_stone", 2.5, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "ForgeHood", Vector3(-8.7, 2.45, 27.0), Vector3(1.3, 1.9, 2.0), "stone_foundation", 2.5, Color(0.75, 0.72, 0.70), false, 2)
	_mats.add_textured_box(g, "ForgeEmbers", Vector3(-8.12, 0.95, 27.0), Vector3(0.38, 0.44, 1.05), "hearth_brick_stone", 1.0, Color(1.4, 0.75, 0.35), false, 2)
	var forge_mat := _mats.get_world_mat("hearth_brick_stone", Vector2.ONE, Color(1.15, 0.65, 0.30), false, false).duplicate() as ShaderMaterial
	forge_mat.set_shader_parameter("emissive_strength", 1.15)
	var forge_glow := _mats.add_textured_box(g, "ForgeGlowFire", Vector3(-8.06, 1.15, 27.0), Vector3(0.24, 0.56, 0.95), "hearth_brick_stone", 1.0, Color.WHITE, false, 2)
	forge_glow.material_override = forge_mat
	var forge_light := OmniLight3D.new()
	forge_light.name = "ForgeHearthLight"
	forge_light.position = Vector3(-7.4, 1.45, 27.0)
	forge_light.light_color = Color("#FF8E3C")
	forge_light.light_energy = 1.35
	forge_light.omni_range = 6.5
	forge_light.shadow_enabled = false
	g.add_child(forge_light)
	_lantern_lights.append({"light": forge_light, "base_energy": 1.35, "phase": 0.4})

	# Anvil, Weapon Rack, Ingots, Awning & Hanging Sign
	_mats.add_textured_box(g, "ForgeAnvilBlock", Vector3(-6.7, 0.32, 28.4), Vector3(0.55, 0.64, 0.55), "wood_oak_furniture", 2.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "ForgeAnvilTop", Vector3(-6.7, 0.76, 28.4), Vector3(0.44, 0.24, 0.78), "curb_stone", 1.5, Color(0.55, 0.58, 0.62), false, 2)
	_mats.add_textured_box(g, "ForgeCounter", Vector3(-6.4, 0.46, 25.4), Vector3(0.95, 0.92, 2.2), "wood_oak_furniture", 2.5, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "ForgeWeaponRack", Vector3(-8.8, 1.1, 30.2), Vector3(0.55, 2.2, 1.8), "wood_oak_furniture", 2.0, Color.WHITE, true, 2)
	_mats.add_prop_cutout(g, "ForgeShieldWall", "prop_wall_shield", Vector3(-9.42, 1.45, 29.8), 0.95, 0.95, 90.0, false, 0.0)
	_mats.add_prop_cutout(g, "ForgeSign", "prop_sign_forge", Vector3(-4.65, 2.45, 27.0), 1.05, 0.95, 90.0, false, 0.25)
	_add_slanted_awning(g, "ForgeAwning", Vector3(-4.25, 3.05, 28.2), 1.65, 5.2, "awning_red_cream", -1.0)
	_record_audit("shop_hawk_forge", "stall", Vector3(-6.8, 0.0, 27.0), Vector3(3.8, 3.2, 6.2), 0.0, g)

	# --- SHOP 2: Sunfruit & Flower Stall (Z = +19.5) ---
	_mats.add_textured_box(g, "FruitCounterMain", Vector3(-6.5, 0.44, 19.6), Vector3(1.15, 0.88, 3.4), "market_fruit_crates", 2.2, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "FruitTieredCrates", Vector3(-8.2, 0.65, 19.6), Vector3(1.20, 1.30, 3.2), "market_fruit_crates", 2.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "FruitFrontBasketA", Vector3(-5.55, 0.34, 21.0), Vector3(0.68, 0.68, 0.68), "market_fruit_crates", 1.5, Color.WHITE, true, 2)
	_mats.add_prop_cutout(g, "FruitFlowerL", "prop_shrub_flowers", Vector3(-5.45, 0.0, 17.9), 1.15, 0.95, 75.0, false, 0.0)
	_mats.add_prop_cutout(g, "FruitFlowerR", "prop_flower_box", Vector3(-6.45, 0.88, 20.4), 1.10, 0.56, 90.0, false, 0.0)
	_mats.add_prop_cutout(g, "FruitHangingHerbs", "prop_hanging_herbs", Vector3(-5.15, 2.35, 19.5), 1.10, 0.85, 90.0, false, 0.0)
	_add_slanted_awning(g, "FruitAwning", Vector3(-4.25, 3.05, 19.8), 1.65, 4.4, "awning_red_cream", -1.0)
	_record_audit("shop_fruit_stall", "stall", Vector3(-6.8, 0.0, 19.5), Vector3(3.6, 3.0, 4.4), 0.0, g)

	# --- SHOP 3: Apothecary & Potion Open Stall (Z = +13.8) ---
	var alch_bottles := _mats.add_textured_box(g, "AlchemyBottleWall", Vector3(-9.1, 1.55, 14.0), Vector3(0.75, 3.1, 3.2), "tavern_bottle_wall", 2.0, Color(0.88, 1.08, 0.94), true, 2)
	var alch_mat := _mats.get_world_mat("tavern_bottle_wall", Vector2.ONE, Color(0.88, 1.08, 0.94), false, false).duplicate() as ShaderMaterial
	alch_mat.set_shader_parameter("emissive_strength", 0.22)
	alch_mat.set_shader_parameter("emissive_color", Color(0.76, 1.0, 0.82))
	alch_bottles.material_override = alch_mat
	_mats.add_textured_box(g, "AlchemyDesk", Vector3(-6.5, 0.45, 14.0), Vector3(1.05, 0.90, 2.5), "wood_oak_furniture", 2.2, Color.WHITE, true, 2)
	_mats.add_prop_cutout(g, "AlchemyHerbs", "prop_hanging_herbs", Vector3(-5.3, 2.35, 13.8), 1.05, 0.85, 90.0, false, 0.0)
	_mats.add_prop_cutout(g, "AlchemySign", "prop_sign_alchemy", Vector3(-4.65, 2.45, 14.2), 0.95, 0.90, 90.0, false, 0.30)
	_add_slanted_awning(g, "AlchemyAwning", Vector3(-4.25, 3.05, 14.1), 1.60, 3.4, "awning_teal_gold", -1.0)
	var alch_light := OmniLight3D.new()
	alch_light.name = "AlchemyGlow"
	alch_light.position = Vector3(-7.2, 1.85, 14.0)
	alch_light.light_color = Color("#88F0C4")
	alch_light.light_energy = 1.45
	alch_light.omni_range = 6.2
	alch_light.shadow_enabled = false
	g.add_child(alch_light)
	_record_audit("shop_alchemy_stall", "stall", Vector3(-6.8, 0.0, 14.0), Vector3(3.4, 3.0, 3.4), 0.0, g)


func _build_east_arcade_row() -> void:
	var g := _make_group("Tier0_EastArcadeRow")
	# Back wall at X = +9.8 (1F continuous; 2F leaves Z in [16.2, 19.8] OPEN for Skybridge Passage!)
	_mats.add_textured_box(g, "EastBackWall1F", Vector3(9.8, 2.28, 22.8), Vector3(0.55, 4.56, 21.4), "plaster_warm_ochre", 4.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "EastBackWall2FN", Vector3(9.8, 6.2, 14.15), Vector3(0.55, 2.8, 4.1), "plaster_warm_ochre", 4.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "EastBackWall2FS", Vector3(9.8, 6.2, 26.65), Vector3(0.55, 2.8, 13.7), "plaster_warm_ochre", 4.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "EastRearTownVolume1F", Vector3(11.7, 2.28, 22.8), Vector3(3.4, 4.56, 21.2), "stone_foundation", 4.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "EastRearTownVolume2FN", Vector3(11.7, 6.2, 14.15), Vector3(3.4, 2.8, 4.1), "plaster_warm_ochre", 4.0, Color(0.95, 0.94, 0.92), true, 2)
	_mats.add_textured_box(g, "EastRearTownVolume2FS", Vector3(11.7, 6.2, 26.65), Vector3(3.4, 2.8, 13.7), "plaster_warm_ochre", 4.0, Color(0.95, 0.94, 0.92), true, 2)
	_mats.add_textured_box(g, "EastBackPlinth", Vector3(9.75, 0.75, 22.8), Vector3(0.62, 1.5, 21.4), "stone_foundation", 4.0, Color.WHITE, false, 2)

	for div_z in [33.0, 23.6, 16.5, 12.1]:
		_mats.add_textured_box(g, "EastShopDivider_%.1f" % div_z, Vector3(7.4, 1.85, div_z), Vector3(4.6, 3.7, 0.36), "plaster_warm_ochre", 4.0, Color.WHITE, true, 2)
		_mats.add_textured_box(g, "EastDividerTrim_%.1f" % div_z, Vector3(7.4, 0.55, div_z), Vector3(4.64, 1.10, 0.40), "stone_foundation", 4.0, Color.WHITE, false, 2)

	var post_zs := [32.8, 29.8, 25.0, 23.6, 21.5, 17.6, 16.5, 14.8, 12.2]
	for pzi in range(post_zs.size()):
		var pz := float(post_zs[pzi])
		_mats.add_textured_box(g, "EastPostBase_%d" % pzi, Vector3(5.05, 0.22, pz), Vector3(0.46, 0.44, 0.46), "stone_foundation", 2.0, Color.WHITE, true, 2)
		_mats.add_cylinder_pillar(g, "EastPost_%d" % pzi, Vector3(5.05, 0.44, pz), 0.16, 3.06, "timber_beam_dark", 8, 2.0, Color.WHITE, true, 2)

	# Upper 2F Split around Bridge Passage at Z in [16.3, 19.7] so player walks straight from +4.8m East Overlook onto the Bridge!
	_mats.add_textured_box(g, "East2F_FloorNorth", Vector3(7.2, 3.62, 14.2), Vector3(5.6, 0.28, 4.2), "timber_beam_dark", 4.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "East2F_FloorSouth", Vector3(7.2, 3.62, 26.4), Vector3(5.6, 0.28, 13.4), "timber_beam_dark", 4.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "East2F_BayBakery", Vector3(7.2, 5.45, 28.4), Vector3(5.4, 3.4, 9.2), "plaster_timber_cream", 4.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "East2F_BayCraft", Vector3(7.2, 5.45, 21.8), Vector3(5.4, 3.4, 3.8), "plaster_warm_ochre", 4.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "East2F_BayCafe", Vector3(7.2, 5.45, 14.2), Vector3(5.4, 3.4, 4.2), "plaster_sage_trim", 4.0, Color.WHITE, true, 2)

	# Bridge Passage Floor, Safety Parapets & Overhead Archway through East Arcade at Y = +4.80m, Z in [16.4, 19.6]
	_mats.add_textured_box(g, "EastBridgePassageDeck", Vector3(9.15, 4.66, 18.0), Vector3(8.7, 0.28, 3.4), "wood_deck_bridge", 4.0, Color.WHITE, true, 1)
	_mats.add_textured_box(g, "EastBridgePassageRailN", Vector3(9.15, 5.32, 16.36), Vector3(8.7, 1.05, 0.24), "stone_foundation", 3.0, Color.WHITE, true, 32)
	_mats.add_textured_box(g, "EastBridgePassageRailS", Vector3(9.15, 5.32, 19.64), Vector3(8.7, 1.05, 0.24), "stone_foundation", 3.0, Color.WHITE, true, 32)
	_mats.add_textured_box(g, "EastBridgePassageRoof", Vector3(7.2, 7.65, 18.0), Vector3(5.6, 0.36, 3.8), "roof_slate_blue", 2.0, Color.WHITE, false, 2)

	for wz in [30.2, 26.6, 21.8, 14.2]:
		_add_panel_box(g, "EastBayWin_%.1f" % wz, Vector3(4.32, 5.35, wz), Vector3(0.66, 1.90, 2.10), "window_warm_leaded", 2.10, 1.90, Color(1.04, 0.99, 0.92), 0.20, false, 2)
		_mats.add_textured_box(g, "EastBayRoof_%.1f" % wz, Vector3(4.28, 6.40, wz), Vector3(0.82, 0.22, 2.35), "roof_slate_blue", 1.5, Color.WHITE, false, 2)
		_mats.add_prop_cutout(g, "EastFlowerBox_%.1f" % wz, "prop_flower_box", Vector3(3.92, 4.38, wz), 1.45, 0.65, -90.0, false, 0.0)

	_mats.add_sloped_roof(g, "EastRoof_Bakery", Vector3(7.2, 7.15, 28.4), 6.8, 9.8, 2.3, 0.0, "roof_slate_blue", 2.0, Color.WHITE, false, false, "plaster_timber_cream")
	_mats.add_sloped_roof(g, "EastRoof_Craft", Vector3(7.2, 7.15, 21.8), 6.2, 4.0, 1.55, 0.0, "roof_terracotta", 2.0, Color.WHITE, false, false, "plaster_warm_ochre")
	_mats.add_sloped_roof(g, "EastRoof_Cafe", Vector3(7.2, 7.15, 14.2), 6.8, 4.4, 2.1, 0.0, "roof_terracotta", 2.0, Color.WHITE, false, false, "plaster_sage_trim")
	_mats.add_textured_box(g, "EastChimney_Bakery", Vector3(8.8, 8.6, 27.0), Vector3(1.1, 3.6, 1.1), "hearth_brick_stone", 3.0, Color.WHITE, false, 2)

	# --- SHOP 4: Mia's Open Morningwind Bakery (Z = +27.0) ---
	_mats.add_textured_box(g, "BakeryBrickOven", Vector3(8.8, 1.05, 27.0), Vector3(1.4, 2.1, 2.2), "hearth_brick_stone", 2.5, Color.WHITE, true, 2)
	var oven_mat := _mats.get_world_mat("hearth_brick_stone", Vector2.ONE, Color(1.15, 0.72, 0.35), false, false).duplicate() as ShaderMaterial
	oven_mat.set_shader_parameter("emissive_strength", 1.05)
	var oven_fire := _mats.add_textured_box(g, "BakeryOvenGlow", Vector3(8.05, 1.02, 27.0), Vector3(0.22, 0.56, 0.90), "hearth_brick_stone", 1.0, Color.WHITE, false, 2)
	oven_fire.material_override = oven_mat
	var oven_light := OmniLight3D.new()
	oven_light.name = "BakeryOvenLight"
	oven_light.position = Vector3(7.4, 1.5, 27.0)
	oven_light.light_color = Color("#FFAE58")
	oven_light.light_energy = 1.05
	oven_light.omni_range = 5.6
	oven_light.shadow_enabled = false
	g.add_child(oven_light)
	_lantern_lights.append({"light": oven_light, "base_energy": 1.05, "phase": 1.2})

	_mats.add_textured_box(g, "BakeryDisplayCounter", Vector3(6.2, 0.45, 27.2), Vector3(1.05, 0.90, 3.2), "wood_oak_furniture", 2.4, Color.WHITE, true, 2)
	_mats.add_prop_cutout(g, "BakeryBreadPlatter", "prop_food_feast", Vector3(6.1, 0.90, 27.2), 1.15, 0.72, -90.0, false, 0.0)
	_mats.add_textured_box(g, "BakeryFlourPallet", Vector3(8.2, 0.08, 29.4), Vector3(0.95, 0.16, 1.35), "wood_oak_furniture", 2.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "BakeryFlourSackA", Vector3(8.2, 0.46, 29.1), Vector3(0.62, 0.60, 0.52), "plaster_timber_cream", 1.8, Color(0.94, 0.87, 0.72), true, 2)
	_mats.add_textured_box(g, "BakeryFlourSackB", Vector3(8.2, 0.42, 29.7), Vector3(0.58, 0.52, 0.50), "plaster_warm_ochre", 1.8, Color(0.98, 0.92, 0.78), true, 2)
	_mats.add_prop_cutout(g, "BakerySign", "prop_sign_bakery", Vector3(4.65, 2.45, 27.0), 1.05, 0.95, -90.0, false, 0.25)
	_add_slanted_awning(g, "BakeryAwning", Vector3(4.25, 3.05, 28.0), 1.65, 5.2, "awning_blue_cream", 1.0)
	_record_audit("shop_mia_bakery", "stall", Vector3(6.8, 0.0, 27.0), Vector3(3.8, 3.2, 6.2), 0.0, g)

	# --- SHOP 5: Windbell Craft & Tapestry Stall (Z = +19.5) ---
	_add_panel_box(g, "CraftTapestryWallA", Vector3(9.15, 1.65, 18.65), Vector3(0.20, 2.5, 1.55), "tapestry_windbell", 1.55, 2.5, Color.WHITE, 0.0, false, 2)
	_add_panel_box(g, "CraftTapestryWallB", Vector3(9.15, 1.65, 20.55), Vector3(0.20, 2.5, 1.55), "tapestry_windbell", 1.55, 2.5, Color.WHITE, 0.0, false, 2)
	_mats.add_textured_box(g, "CraftCounter", Vector3(6.4, 0.45, 19.6), Vector3(1.05, 0.90, 3.2), "wood_oak_furniture", 2.2, Color.WHITE, true, 2)
	_add_panel_box(g, "CraftBannerDrapeA", Vector3(5.84, 0.44, 18.9), Vector3(0.10, 0.78, 1.15), "tapestry_windbell", 1.15, 0.78, Color.WHITE, 0.0, false, 2)
	_add_panel_box(g, "CraftBannerDrapeB", Vector3(5.84, 0.44, 20.3), Vector3(0.10, 0.78, 1.15), "tapestry_windbell", 1.15, 0.78, Color.WHITE, 0.0, false, 2)
	for bi in range(4):
		_add_hanging_windbell(g, "CraftBell_%d" % bi, Vector3(5.45, 2.85, 18.2 + float(bi) * 0.95), float(bi) * 1.1)
	_add_slanted_awning(g, "CraftAwning", Vector3(4.25, 3.05, 19.8), 1.65, 4.4, "awning_teal_gold", 1.0)
	_record_audit("shop_craft_stall", "stall", Vector3(6.8, 0.0, 19.5), Vector3(3.6, 3.0, 4.4), 0.0, g)

	# --- SHOP 6: Street Cafe, Cargo Wagon & Bounty Board Nook (Z = +14.0) ---
	for ti in range(2):
		var tz := 15.0 - float(ti) * 1.9
		_mats.add_textured_box(g, "CafeTable_%d" % ti, Vector3(6.4, 0.39, tz), Vector3(1.15, 0.78, 1.15), "wood_oak_furniture", 2.0, Color.WHITE, true, 2)
		_mats.add_textured_box(g, "CafeBenchA_%d" % ti, Vector3(5.55, 0.24, tz), Vector3(0.42, 0.48, 1.05), "wood_oak_furniture", 2.0, Color.WHITE, true, 2)
		_mats.add_textured_box(g, "CafeBenchB_%d" % ti, Vector3(7.25, 0.24, tz), Vector3(0.42, 0.48, 1.05), "wood_oak_furniture", 2.0, Color.WHITE, true, 2)
		_mats.add_prop_cutout(g, "CafeMugs_%d" % ti, "prop_beer_mugs", Vector3(6.4, 0.78, tz), 0.62, 0.46, -90.0, false, 0.0)

	# Parked Oak Wooden Cargo Wagon
	var wg_pos := Vector3(8.35, 0.0, 13.8)
	_mats.add_textured_box(g, "CargoWagonBed", wg_pos + Vector3(0.0, 0.68, 0.0), Vector3(1.45, 0.36, 2.35), "wood_oak_furniture", 2.2, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "CargoWagonRails", wg_pos + Vector3(0.0, 1.02, 0.0), Vector3(1.42, 0.42, 2.30), "wood_planks_oak", 2.2, Color(0.95, 0.90, 0.84), false, 2)
	for wx in [-0.76, 0.76]:
		for wz in [-0.78, 0.78]:
			var wh := _mats.add_cylinder_pillar(g, "WagonWheel_%.1f_%.1f" % [wx, wz], wg_pos + Vector3(wx, 0.42, wz), 0.42, 0.12, "timber_beam_dark", 10, 1.5, Color.WHITE, false, 2)
			wh.rotation_degrees.z = 90.0
	_mats.add_textured_box(g, "WagonCrate", wg_pos + Vector3(0.0, 1.15, 0.45), Vector3(0.85, 0.68, 0.85), "market_fruit_crates", 1.8, Color.WHITE, false, 2)
	_record_audit("prop_cargo_wagon", "prop", wg_pos, Vector3(1.6, 1.5, 2.4), 0.0, g)

	# Bounty Notice Board
	_mats.add_textured_box(g, "BountyBoardPostL", Vector3(5.35, 1.05, 12.6), Vector3(0.16, 2.1, 0.16), "timber_beam_dark", 2.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "BountyBoardPostR", Vector3(6.95, 1.05, 12.6), Vector3(0.16, 2.1, 0.16), "timber_beam_dark", 2.0, Color.WHITE, true, 2)
	_add_panel_box(g, "BountyBoardPanel", Vector3(6.15, 1.45, 12.6), Vector3(1.55, 1.22, 0.12), "bounty_board_parchment", 1.55, 1.22, Color.WHITE, 0.0, true, 2)
	_mats.add_sloped_roof(g, "BountyBoardRoof", Vector3(6.15, 2.10, 12.6), 1.85, 0.62, 0.36, 0.0, "roof_terracotta", 2.0, Color.WHITE, true, false, "timber_beam_dark")
	_record_audit("prop_market_bounty_board", "prop", Vector3(6.15, 0.0, 12.6), Vector3(1.85, 2.45, 0.62), 0.0, g)


func _add_slanted_awning(parent: Node3D, a_name: String, pos: Vector3, depth_x: float, len_z: float, tex_key: String, dir_sign: float) -> void:
	# dir_sign = -1 slopes toward +X (West row), +1 slopes toward -X (East row)
	var mi := _mats.add_rotated_textured_box(parent, a_name, pos, Vector3(depth_x, 0.08, len_z), 0.0, tex_key, 2.0, Color.WHITE, false, 2, true)
	mi.rotation_degrees.z = 22.0 * dir_sign
	# Support awning struts back to colonnade
	for sz in [-len_z * 0.42, len_z * 0.42]:
		var strut := _mats.add_rotated_textured_box(parent, "%s_Strut_%.1f" % [a_name, sz],
			pos + Vector3(dir_sign * depth_x * 0.28, -0.32, sz), Vector3(depth_x * 0.75, 0.09, 0.09), 0.0, "timber_beam_dark", 2.0, Color.WHITE, false, 2)
		strut.rotation_degrees.z = -35.0 * dir_sign


func _build_cross_street_skybridge() -> void:
	var g := _make_group("Tier2_CrossStreetSkybridge")
	# Walkable Windbell Archway Bridge at Z = +18.0, top Y = +4.80m spanning cleanly X in [-4.5, +4.8]
	_mats.add_textured_box(g, "BridgeWalkDeck", Vector3(0.15, 4.66, 18.0), Vector3(9.3, 0.28, 3.2), "wood_deck_bridge", 4.0, Color.WHITE, true, 1)
	_mats.add_textured_box(g, "BridgeStoneSpanBeamN", Vector3(0.15, 4.44, 16.45), Vector3(9.2, 0.28, 0.26), "stone_foundation", 4.0, Color.WHITE, false, 2)
	_mats.add_textured_box(g, "BridgeStoneSpanBeamS", Vector3(0.15, 4.44, 19.55), Vector3(9.2, 0.28, 0.26), "stone_foundation", 4.0, Color.WHITE, false, 2)

	# Bridge Stone & Timber Parapets (height = 1.05m above deck, col_layer = 32)
	_mats.add_textured_box(g, "BridgeParapetN", Vector3(0.15, 5.32, 16.50), Vector3(9.3, 1.05, 0.24), "stone_foundation", 3.0, Color.WHITE, true, 32)
	_mats.add_textured_box(g, "BridgeParapetS", Vector3(0.15, 5.32, 19.50), Vector3(9.3, 1.05, 0.24), "stone_foundation", 3.0, Color.WHITE, true, 32)
	# West Balcony cap at X = -4.40 flush against West Arcade 2F facade
	_mats.add_textured_box(g, "BridgeWestCap", Vector3(-4.40, 5.32, 18.0), Vector3(0.28, 1.05, 2.8), "stone_foundation", 3.0, Color.WHITE, true, 32)

	# Bridge Timber Archway & Gabled Covered Center Pavilion (XC2 Torigoth covered bridge silhouette!)
	for px in [-4.3, -1.4, 1.4, 4.4]:
		_mats.add_cylinder_pillar(g, "BridgePostN_%.1f" % px, Vector3(px, 4.80, 16.52), 0.14, 2.55, "timber_beam_dark", 8, 2.0, Color.WHITE, false, 2)
		_mats.add_cylinder_pillar(g, "BridgePostS_%.1f" % px, Vector3(px, 4.80, 19.48), 0.14, 2.55, "timber_beam_dark", 8, 2.0, Color.WHITE, false, 2)
	_mats.add_sloped_roof(g, "BridgeCoveredRoof", Vector3(0.15, 7.35, 18.0), 9.6, 3.8, 1.65, 0.0, "roof_slate_blue", 1.8, Color.WHITE, true, false, "plaster_timber_cream")

	# Diagonal timber braces supporting bridge at road edges + hanging lanterns & windbells beneath!
	for sgn in [-1.0, 1.0]:
		for bz in [16.55, 19.45]:
			var br := _mats.add_rotated_textured_box(g, "BridgeKneeBrace_%.0f_%.1f" % [sgn, bz],
				Vector3(sgn * 4.0, 3.92, bz), Vector3(1.8, 0.24, 0.22), 0.0, "timber_beam_dark", 2.0, Color.WHITE, false, 2)
			br.rotation_degrees.z = sgn * 42.0
		_mats.add_prop_cutout(g, "BridgeLantern_%.0f" % sgn, "prop_lantern_warm", Vector3(sgn * 2.2, 4.10, 18.0), 0.52, 0.62, 0.0, true, 1.45)
		var bl := OmniLight3D.new()
		bl.position = Vector3(sgn * 2.2, 4.25, 18.0)
		bl.light_color = Color("#FFD48E")
		bl.light_energy = 1.15
		bl.omni_range = 7.5
		bl.shadow_enabled = false
		g.add_child(bl)
		_add_hanging_windbell(g, "BridgeBell_%.0f" % sgn, Vector3(sgn * 0.9, 4.50, 16.55), sgn * 1.1 + 0.5)


func _build_grand_staircase_and_retaining() -> void:
	var g := _make_group("GrandMarketStaircase")
	# 12 smooth stone steps climbing Y = 0.0 -> +2.385m along Z = +12.0 -> +7.02 (1.5cm below +2.40m plaza lip -> 0 Z-fighting!)
	_mats.add_stair_flight(g, "MarketGrandStairs", Vector3(0.0, 0.0, 12.0), Vector3(0.0, 2.385, 7.02), 10.0, 12, "plaza_flagstone", "stone_foundation", 4.0, true)

	# Stair Cheek Balustrades & Planter Pedestals (X = +/- 5.35)
	for sgn: float in [-1.0, 1.0]:
		var sx: float = sgn * 5.35
		_mats.add_textured_box(g, "StairCheek_%.0f" % sgn, Vector3(sx, 1.45, 9.5), Vector3(0.68, 2.9, 5.2), "stone_foundation", 4.0, Color.WHITE, true, 32)
		_mats.add_textured_box(g, "StairCapPedestalBot_%.0f" % sgn, Vector3(sx, 0.85, 12.1), Vector3(0.86, 1.7, 0.86), "plaza_flagstone", 2.0, Color.WHITE, true, 32)
		_mats.add_textured_box(g, "StairCapPedestalTop_%.0f" % sgn, Vector3(sx, 2.15, 7.0), Vector3(0.92, 2.3, 0.92), "plaza_flagstone", 2.0, Color.WHITE, true, 32)
		_mats.add_prop_cutout(g, "StairPedestalFlowers_%.0f" % sgn, "prop_flower_box", Vector3(sx, 1.70, 12.1), 0.88, 0.52, 0.0, true, 0.0)
		_add_streetlamp(g, "PlazaGateLamp_%.0f" % sgn, Vector3(sx, 2.40, 6.75), 1.9, 9.5, sgn * 0.8)

	# Retaining Walls closing Tier 0 -> Tier 1 transition cleanly across West & East flanks (Z = +7.0..+12.2, top = +2.38m strictly below +2.40m!)
	_mats.add_textured_box(g, "Tier1RetainingWest", Vector3(-16.2, 1.19, 9.6), Vector3(21.0, 2.38, 5.2), "stone_foundation", 4.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "Tier1RetainingEast", Vector3(16.2, 1.19, 9.6), Vector3(21.0, 2.38, 5.2), "stone_foundation", 4.0, Color.WHITE, true, 2)


func _build_tier1_fountain_plaza() -> void:
	var g := _make_group("Tier1_FountainPlaza")

	# Main Plaza Deck: X in [-27.0, +27.0], Z in [-26.5, +7.00], top flush at EXACT Y = +2.40m
	# Reserved Grand Tavern footprint X in [-11.4, +11.4], Z in [-26.5, -3.2] stays 100% flat and clear!
	_mats.add_textured_box(g, "Tier1PlazaDeck", Vector3(0.0, 1.60, -9.75), Vector3(54.0, 1.60, 33.50), "plaza_flagstone", 4.0, Color.WHITE, true, 1)

	# Ornamental Cobble Border Rings & Promenade Strips (trimmed cleanly at corners so 0 coplanar Z-fighting!)
	_mats.add_textured_box(g, "FountainSquareRingN", Vector3(0.0, 2.408, -2.5), Vector3(15.05, 0.016, 0.85), "cobble_street", 4.0, Color(0.92, 0.90, 0.86), false, 1)
	_mats.add_textured_box(g, "FountainSquareRingS", Vector3(0.0, 2.408, 5.4), Vector3(15.05, 0.016, 0.85), "cobble_street", 4.0, Color(0.92, 0.90, 0.86), false, 1)
	_mats.add_textured_box(g, "FountainSquareRingW", Vector3(-7.1, 2.408, 1.45), Vector3(0.85, 0.016, 7.05), "cobble_street", 4.0, Color(0.92, 0.90, 0.86), false, 1)
	_mats.add_textured_box(g, "FountainSquareRingE", Vector3(7.1, 2.408, 1.45), Vector3(0.85, 0.016, 7.05), "cobble_street", 4.0, Color(0.92, 0.90, 0.86), false, 1)

	# 4 Curved/Angled Plaza Benches around Fountain (strictly Z >= -1.8, keeping Grand Tavern porch clear)
	var bench_specs := [
		[Vector3(-4.4, 2.4, 3.8), -45.0],
		[Vector3(4.4, 2.4, 3.8), 45.0],
		[Vector3(-4.6, 2.4, -1.2), -135.0],
		[Vector3(4.6, 2.4, -1.2), 135.0],
	]
	for bi in range(bench_specs.size()):
		var bp: Vector3 = bench_specs[bi][0] as Vector3
		var byaw := float(bench_specs[bi][1])
		_mats.add_rotated_textured_box(g, "PlazaBenchSeat_%d" % bi, bp + Vector3(0.0, 0.42, 0.0), Vector3(1.85, 0.14, 0.56), byaw, "wood_oak_furniture", 2.0, Color.WHITE, true, 2)
		_mats.add_rotated_textured_box(g, "PlazaBenchLeg_%d" % bi, bp + Vector3(0.0, 0.20, 0.0), Vector3(1.55, 0.40, 0.42), byaw, "stone_foundation", 2.0, Color.WHITE, false, 2)
		_record_audit("plaza_bench_%d" % bi, "prop", bp, Vector3(1.85, 0.50, 0.56), 2.4, g)

	# Lush Blooming Pixel Flowerbeds & Layered Pixel Oak Trees around Plaza Perimeter
	var flower_spots: Array[Vector3] = [
		Vector3(-9.4, 2.4, 4.6), Vector3(9.4, 2.4, 4.6),
		Vector3(-12.6, 2.4, -0.5), Vector3(12.6, 2.4, -0.5),
		Vector3(-14.2, 2.4, -9.5), Vector3(14.2, 2.4, -9.5),
	]
	for fi in range(flower_spots.size()):
		var fp: Vector3 = flower_spots[fi]
		_mats.add_textured_box(g, "PlazaPlanter_%d" % fi, fp + Vector3(0.0, 0.24, 0.0), Vector3(1.55, 0.48, 0.95), "stone_foundation", 2.0, Color.WHITE, true, 2)
		_mats.add_prop_cutout(g, "PlazaFlowers_%d" % fi, "prop_shrub_flowers", fp + Vector3(0.0, 0.46, 0.0), 1.45, 0.92, float(fi) * 35.0, true, 0.0)
		_record_audit("plaza_planter_%d" % fi, "prop", fp, Vector3(1.55, 1.30, 0.95), 2.4, g)

	# 6 Layered Pixel Oak Trees framing the plaza & canyon (ALL strictly outside [-11.4..11.4, -26.5..-3.2])
	_add_oak_tree(g, "PlazaOak_SW", Vector3(-16.2, 2.4, 4.2), 2.8, 1.12, 15.0)
	_add_oak_tree(g, "PlazaOak_WMid", Vector3(-16.5, 2.4, -8.5), 2.9, 1.15, 48.0)
	_add_oak_tree(g, "PlazaOak_WNorth", Vector3(-16.0, 2.4, -21.5), 2.7, 1.05, -22.0)
	_add_oak_tree(g, "PlazaOak_SE", Vector3(11.6, 2.4, 4.4), 2.7, 1.05, 72.0)
	_add_oak_tree(g, "PlazaOak_EMid", Vector3(15.2, 2.4, -12.0), 2.9, 1.10, -40.0)
	_add_oak_tree(g, "PlazaOak_ENorth", Vector3(15.5, 2.4, -22.5), 2.8, 1.08, 105.0)

	# East Plaza Guildhouse / Town Wing (X in [+17.0, +26.5], Z in [-23.5, -2.5]) — framing East plaza cleanly without blocking East Stair at X=+15, Z=+3.5..+9.0!
	_mats.add_textured_box(g, "EastGuildBase", Vector3(21.8, 4.1, -13.0), Vector3(9.4, 3.4, 19.0), "stone_foundation", 4.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "EastGuildUpper", Vector3(21.8, 7.6, -13.0), Vector3(9.6, 3.6, 19.2), "plaster_timber_cream", 4.0, Color.WHITE, true, 2)
	_mats.add_sloped_roof(g, "EastGuildRoof", Vector3(21.8, 9.4, -13.0), 10.6, 20.0, 2.8, 0.0, "roof_slate_blue", 2.2, Color.WHITE, false, false, "plaster_timber_cream")
	for gz in [-19.5, -13.0, -6.5]:
		_add_panel_box(g, "EastGuildWin_%.0f" % gz, Vector3(17.02, 7.5, gz), Vector3(0.24, 1.95, 2.1), "window_warm_leaded", 2.1, 1.95, Color(1.06, 1.0, 0.92), 0.25, false, 2)
		_mats.add_prop_cutout(g, "EastGuildFlowers_%.0f" % gz, "prop_flower_box", Vector3(16.82, 6.45, gz), 1.45, 0.65, -90.0, false, 0.0)
		_mats.add_prop_cutout(g, "EastGuildBanner_%.0f" % gz, "prop_pennant_banner", Vector3(16.92, 4.8, gz + 2.4), 0.72, 1.45, -90.0, false, 0.0)
	_record_audit("bld_east_guildhouse", "building", Vector3(21.8, 2.4, -13.0), Vector3(9.4, 9.6, 19.0), 2.4, g)

	# Plaza Streetlamps
	_add_streetlamp(g, "PlazaLamp_NW", Vector3(-12.2, 2.4, -2.2), 1.8, 9.5, 0.3)
	_add_streetlamp(g, "PlazaLamp_NE", Vector3(12.2, 2.4, -2.2), 1.8, 9.5, 1.7)
	_add_streetlamp(g, "PlazaLamp_EastStair", Vector3(13.2, 2.4, 3.2), 1.8, 9.5, 2.5)


func _build_windbell_fountain(c: Vector3) -> void:
	var g := _make_group("WindbellOctagonalFountain")

	# Outer Octagonal Stone Basin (radius 2.45m, height 0.68m)
	for si in range(8):
		var a := float(si) / 8.0 * TAU + PI / 8.0
		var p_wall := Vector3(c.x + cos(a) * 2.26, c.y + 0.34, c.z + sin(a) * 2.26)
		var yaw_d := rad_to_deg(-a) + 90.0
		_mats.add_rotated_textured_box(g, "BasinWall_%d" % si, p_wall, Vector3(1.96, 0.68, 0.36), yaw_d, "stone_foundation", 2.5, Color.WHITE, true, 2)
		_mats.add_rotated_textured_box(g, "BasinCoping_%d" % si, p_wall + Vector3(0.0, 0.39, 0.0), Vector3(2.04, 0.14, 0.44), yaw_d, "plaza_flagstone", 2.5, Color(1.06, 1.04, 1.0), false, 2)

	_mats.add_cylinder_pillar(g, "BasinFloor", c + Vector3(0.0, 0.0, 0.0), 2.22, 0.18, "cobble_street", 8, 2.5, Color(0.84, 0.90, 0.92), false, 2)

	# Central Sculpted Stone Spire & Tiered Bowls
	_mats.add_cylinder_pillar(g, "SpirePedestal", c + Vector3(0.0, 0.16, 0.0), 0.62, 1.35, "stone_foundation", 8, 2.0, Color.WHITE, true, 2)
	_mats.add_cylinder_pillar(g, "MidBowl", c + Vector3(0.0, 1.48, 0.0), 1.08, 0.24, "plaza_flagstone", 8, 2.0, Color(1.05, 1.03, 1.0), false, 2)
	_mats.add_cylinder_pillar(g, "UpperShaft", c + Vector3(0.0, 1.72, 0.0), 0.36, 0.85, "stone_foundation", 8, 2.0, Color.WHITE, false, 2)
	_mats.add_cylinder_pillar(g, "TopBowl", c + Vector3(0.0, 2.54, 0.0), 0.56, 0.18, "plaza_flagstone", 8, 1.5, Color(1.06, 1.04, 1.0), false, 2)
	_mats.add_cylinder_pillar(g, "Finial", c + Vector3(0.0, 2.72, 0.0), 0.16, 0.44, "awning_teal_gold", 8, 1.0, Color(1.15, 0.98, 0.62), false, 2)

	# Crisp Pixel-Quantized Water Pools (radial concentric ripples!)
	_add_water_quad(g, "FountainMainPool", c + Vector3(0.0, 0.54, 0.0), Vector2(4.2, 4.2), true, Vector2(0.0, 1.0), 28.0, 0.12, 0.90)
	_add_water_quad(g, "FountainMidPool", c + Vector3(0.0, 1.74, 0.0), Vector2(1.9, 1.9), true, Vector2(0.0, 1.0), 32.0, 0.16, 0.92)

	# 8 Curved Translucent Pixel Water Jet Arcs pouring down into basin
	var jet_mat := _mats.get_water_mat(false, Vector2(0.0, -1.0), 32.0, 0.22, false, 0.84)
	_water_mats.append(jet_mat)
	for ji in range(8):
		var ja := float(ji) * TAU / 8.0
		var jet_qm := QuadMesh.new()
		jet_qm.size = Vector2(0.18, 1.15)
		var jmi := MeshInstance3D.new()
		jmi.name = "WaterJet_%d" % ji
		jmi.mesh = jet_qm
		jmi.material_override = jet_mat
		jmi.position = c + Vector3(cos(ja) * 0.86, 1.10, sin(ja) * 0.86)
		jmi.rotation = Vector3(deg_to_rad(-16.0), -ja + PI * 0.5, 0.0)
		jmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(jmi)

	# Top Crown Water Spray Plume
	for pi in range(2):
		var plume := MeshInstance3D.new()
		plume.name = "TopPlume_%d" % pi
		var pqm := QuadMesh.new()
		pqm.size = Vector2(0.32, 0.68)
		plume.mesh = pqm
		plume.material_override = jet_mat
		plume.position = c + Vector3(0.0, 3.22, 0.0)
		plume.rotation_degrees.y = float(pi) * 90.0 + 45.0
		plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(plume)

	# Sparkling Pixel-Droplet Splash Particle System (tiny crisp flecks, ZERO cubes!)
	var drop_count := 48
	var d_mm := MultiMesh.new()
	d_mm.transform_format = MultiMesh.TRANSFORM_3D
	d_mm.instance_count = drop_count
	var d_quad := QuadMesh.new()
	d_quad.size = Vector2(0.055, 0.055)
	var d_mat := StandardMaterial3D.new()
	d_mat.albedo_color = Color("#E8FBFF")
	d_mat.emission_enabled = true
	d_mat.emission = Color("#A8F2FF")
	d_mat.emission_energy_multiplier = 1.25
	d_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	d_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	d_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	d_quad.material = d_mat
	d_mm.mesh = d_quad

	_fountain_droplets_mmi = MultiMeshInstance3D.new()
	_fountain_droplets_mmi.name = "FountainPixelDroplets"
	_fountain_droplets_mmi.multimesh = d_mm
	_fountain_droplets_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(_fountain_droplets_mmi)

	var rng := RandomNumberGenerator.new()
	rng.seed = 25101
	_fountain_droplets.clear()
	for di in range(drop_count):
		var ang := rng.randf_range(0.0, TAU)
		var ring_r := rng.randf_range(0.35, 1.55)
		_fountain_droplets.append({
			"origin": c + Vector3(cos(ang) * 0.25, 2.95 if di < 16 else 1.65, sin(ang) * 0.25),
			"vel": Vector3(cos(ang) * ring_r * 0.85, rng.randf_range(1.2, 2.2), sin(ang) * ring_r * 0.85),
			"phase": rng.randf_range(0.0, 1.0),
			"period": rng.randf_range(0.75, 1.25),
			"scale": rng.randf_range(0.75, 1.35),
		})
	_step_fountain_droplets(0.0)
	_record_audit("landmark_windbell_fountain", "landmark", c, Vector3(4.9, 3.6, 4.9), c.y, g)


func _step_fountain_droplets(dt: float) -> void:
	if _fountain_droplets_mmi == null or _fountain_droplets_mmi.multimesh == null:
		return
	var mm := _fountain_droplets_mmi.multimesh
	for i in range(_fountain_droplets.size()):
		var d := _fountain_droplets[i]
		var ph := fmod(float(d["phase"]) + dt / float(d["period"]), 1.0)
		d["phase"] = ph
		var orig := d["origin"] as Vector3
		var vel := d["vel"] as Vector3
		var t := ph * float(d["period"])
		var pos := orig + vel * t + Vector3(0.0, -4.9 * t * t, 0.0)
		pos.y = maxf(2.96, pos.y)
		var sc := float(d["scale"]) * (1.0 - ph * 0.35)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * sc), pos))


func _build_east_elevated_overlook_and_clocktower() -> void:
	var g := _make_group("Tier2_EastOverlookAndClocktower")
	# Wide Stone Staircase at X = +15.0, Z = +3.5 -> +9.02 climbing Y = +2.4m -> +4.785m (1.5cm below +4.80m deck -> 0 Z-fighting!)
	_mats.add_stair_flight(g, "EastOverlookStairs", Vector3(15.0, 2.4, 3.5), Vector3(15.0, 4.785, 9.02), 3.2, 12, "plaza_flagstone", "stone_foundation", 4.0, true)
	for sx in [13.2, 16.8]:
		_mats.add_textured_box(g, "EastStairCheek_%.1f" % sx, Vector3(sx, 3.85, 6.25), Vector3(0.45, 2.9, 5.7), "stone_foundation", 3.0, Color.WHITE, true, 32)

	# East Elevated Arcade & Overlook Terrace (Y = +4.80m, X in [+13.5, +25.0], Z in [+9.0, +21.5])
	_mats.add_textured_box(g, "EastOverlookDeck", Vector3(19.25, 3.60, 15.25), Vector3(11.5, 2.40, 12.5), "plaza_flagstone", 4.0, Color.WHITE, true, 1)
	# Solid masonry foundation drop below East Overlook strictly under 2.40m deck bottom
	_mats.add_textured_box(g, "EastOverlookSubBase", Vector3(19.25, 1.19, 15.25), Vector3(11.4, 2.38, 12.4), "stone_foundation", 4.0, Color.WHITE, true, 2)

	# Perimeter Guardrails on East Overlook (leaving stair arrival X=13.4..16.6 at Z=9.0 AND bridge passage Z=16.3..19.7 at X=13.5 open!)
	_mats.add_textured_box(g, "EastOverlookRail_N_W", Vector3(13.56, 5.32, 9.0), Vector3(0.24, 1.05, 0.30), "stone_foundation", 2.0, Color.WHITE, true, 32)
	_mats.add_textured_box(g, "EastOverlookRail_N_E", Vector3(20.9, 5.32, 9.0), Vector3(8.2, 1.05, 0.34), "stone_foundation", 3.0, Color.WHITE, true, 32)
	_mats.add_textured_box(g, "EastOverlookRail_W_N", Vector3(13.65, 5.32, 12.65), Vector3(0.34, 1.05, 7.2), "stone_foundation", 3.0, Color.WHITE, true, 32)
	_mats.add_textured_box(g, "EastOverlookRail_W_S", Vector3(13.65, 5.32, 20.6), Vector3(0.34, 1.05, 1.8), "stone_foundation", 3.0, Color.WHITE, true, 32)
	_mats.add_textured_box(g, "EastOverlookRail_S", Vector3(19.25, 5.32, 21.35), Vector3(11.5, 1.05, 0.36), "stone_foundation", 3.0, Color.WHITE, true, 32)
	_add_streetlamp(g, "EastOverlookLamp", Vector3(14.3, 4.8, 10.2), 1.8, 9.0, 2.1)

	# Tall Windbell Clocktower Facade backing the East Overlook (X in [+19.8, +24.8], Z in [+12.5, +17.5], Y_base = +4.8)
	var ct_pos := Vector3(22.3, 4.8, 15.0)
	_mats.add_textured_box(g, "ClocktowerStoneBase", ct_pos + Vector3(0.0, 2.2, 0.0), Vector3(5.0, 4.4, 5.0), "stone_foundation", 4.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "ClocktowerMidShaft", ct_pos + Vector3(0.0, 6.9, 0.0), Vector3(4.6, 5.0, 4.6), "plaster_timber_cream", 4.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "ClocktowerBelfry", ct_pos + Vector3(0.0, 10.6, 0.0), Vector3(4.8, 2.4, 4.8), "plaster_warm_ochre", 4.0, Color.WHITE, true, 2)
	_mats.add_sloped_roof(g, "ClocktowerSpire", ct_pos + Vector3(0.0, 11.8, 0.0), 5.6, 5.6, 4.2, 0.0, "roof_slate_blue", 2.0, Color.WHITE, true, false, "plaster_timber_cream")
	_mats.add_cylinder_pillar(g, "ClocktowerFinial", ct_pos + Vector3(0.0, 15.9, 0.0), 0.14, 1.4, "awning_teal_gold", 8, 1.0, Color(1.2, 1.0, 0.55), false, 2)

	# Glowing Brass Clock Dial facing West (-X) over the entire Market & Plaza
	var dial_mat := _mats.get_world_mat("awning_teal_gold", Vector2.ONE, Color(1.3, 1.1, 0.65), false, false)
	dial_mat.set_shader_parameter("emissive_strength", 1.1)
	var dial_bg := _mats.add_textured_box(g, "ClockDialRim", ct_pos + Vector3(-2.36, 8.2, 0.0), Vector3(0.20, 2.35, 2.35), "timber_beam_dark", 2.0, Color.WHITE, false, 2)
	var dial_face := _mats.add_textured_box(g, "ClockDialFace", ct_pos + Vector3(-2.42, 8.2, 0.0), Vector3(0.14, 1.95, 1.95), "awning_teal_gold", 2.0, Color.WHITE, false, 2)
	dial_face.material_override = dial_mat
	_mats.add_textured_box(g, "ClockHandHour", ct_pos + Vector3(-2.48, 8.38, 0.0), Vector3(0.08, 0.62, 0.12), "timber_beam_dark", 1.0, Color.WHITE, false, 2)
	_mats.add_textured_box(g, "ClockHandMin", ct_pos + Vector3(-2.48, 8.2, 0.34), Vector3(0.08, 0.10, 0.78), "timber_beam_dark", 1.0, Color.WHITE, false, 2)
	_mats.add_prop_cutout(g, "ClocktowerBannerA", "prop_pennant_banner", ct_pos + Vector3(-2.42, 4.8, -1.35), 0.85, 1.75, -90.0, false, 0.0)
	_mats.add_prop_cutout(g, "ClocktowerBannerB", "prop_pennant_banner", ct_pos + Vector3(-2.42, 4.8, 1.35), 0.85, 1.75, -90.0, false, 0.0)
	_record_audit("landmark_clocktower", "landmark", ct_pos, Vector3(5.0, 17.0, 5.0), 4.8, g)


func _build_west_canyon_promenade() -> void:
	var g := _make_group("Tier1_WestCanyonPromenade")
	# Stone Benches & Viewing Lamps along West Rim (X = -25.2, Z in [-15.0, +5.5], Y = +2.4)
	for bz in [-11.0, -3.5, 3.0]:
		_mats.add_rotated_textured_box(g, "WestBenchSeat_%.0f" % bz, Vector3(-24.8, 2.82, bz), Vector3(0.56, 0.14, 1.9), 0.0, "wood_oak_furniture", 2.0, Color.WHITE, true, 2)
		_mats.add_rotated_textured_box(g, "WestBenchLeg_%.0f" % bz, Vector3(-24.8, 2.60, bz), Vector3(0.42, 0.40, 1.5), 0.0, "stone_foundation", 2.0, Color.WHITE, false, 2)
		_add_streetlamp(g, "WestRimLamp_%.0f" % bz, Vector3(-25.8, 2.4, bz + 2.2), 1.65, 8.5, bz * 0.3)

	# Carved Openwork Stone Balustrade along West Canyon Rim (X = -26.8, Z in [-26.5, +7.2])
	_add_balustrade_segment(g, "WestCanyonBal", Vector3(-26.8, 2.4, -26.5), Vector3(-26.8, 2.4, 7.2), 1.05)


func _add_balustrade_segment(parent: Node3D, b_name: String, p0: Vector3, p1: Vector3, height: float = 1.05) -> void:
	var span := p1 - p0
	var length := span.length()
	if length < 0.2:
		return
	var mid := (p0 + p1) * 0.5
	var yaw := rad_to_deg(atan2(-span.z, span.x))

	# Base curb, top rail, and spaced carved stone balusters (clean openwork so canyon view stays wide open!)
	_mats.add_rotated_textured_box(parent, b_name + "_Base", mid + Vector3(0.0, 0.14, 0.0), Vector3(length, 0.28, 0.34), yaw, "stone_foundation", 3.0, Color.WHITE, false, 32)
	_mats.add_rotated_textured_box(parent, b_name + "_Rail", mid + Vector3(0.0, height - 0.09, 0.0), Vector3(length, 0.18, 0.38), yaw, "plaza_flagstone", 3.0, Color(1.05, 1.03, 1.0), false, 32)

	var post_step := 2.4
	var n_posts := maxi(2, int(ceil(length / post_step)) + 1)
	for i in range(n_posts):
		var t := float(i) / float(n_posts - 1)
		var pp := p0.lerp(p1, t)
		_mats.add_rotated_textured_box(parent, "%s_Post_%d" % [b_name, i], pp + Vector3(0.0, height * 0.5, 0.0), Vector3(0.28, height, 0.30), yaw, "stone_foundation", 2.0, Color.WHITE, false, 32)

	# Continuous safety collider on layer 32
	_mats.add_world_collider_box(parent, b_name + "_GuardCol", mid + Vector3(0.0, 1.15, 0.0), Vector3(length + 0.3, 2.3, 0.45), yaw, 32)


func _build_perimeter_guardrails() -> void:
	var g := _make_group("PerimeterSafetyGuardrails")
	# Tier 1 South edge overlooking Tier 0 (seated flush on Tier1Retaining top Y=2.38m, leaving stairways open!)
	_add_balustrade_segment(g, "Tier1SouthBal_W", Vector3(-26.5, 2.38, 7.1), Vector3(-5.5, 2.38, 7.1), 1.07)
	_add_balustrade_segment(g, "Tier1SouthBal_E", Vector3(5.5, 2.38, 7.1), Vector3(13.3, 2.38, 7.1), 1.07)
	_add_balustrade_segment(g, "Tier1SouthBal_EE", Vector3(16.7, 2.38, 7.1), Vector3(26.5, 2.38, 7.1), 1.07)

	# Tier 1 North Canyon Rim flanking Grand Tavern (leaving Grand Tavern X in [-11.2, +11.2] open for rear deck!)
	_add_balustrade_segment(g, "Tier1NorthBal_W", Vector3(-26.5, 2.4, -26.3), Vector3(-11.2, 2.4, -26.3), 1.05)
	_add_balustrade_segment(g, "Tier1NorthBal_E", Vector3(11.2, 2.4, -26.3), Vector3(26.5, 2.4, -26.3), 1.05)

	# Tier 1 East Rim
	_add_balustrade_segment(g, "Tier1EastBal_N", Vector3(26.8, 2.4, -26.0), Vector3(26.8, 2.4, 6.8), 1.05)

	# Tier 0 West & East outer boundaries behind Arcade rows (safety colliders layer 32)
	_mats.add_world_collider_box(g, "Tier0_WestBoundCol", Vector3(-14.0, 1.5, 23.8), Vector3(0.6, 3.0, 24.0), 0.0, 32)
	_mats.add_world_collider_box(g, "Tier0_EastBoundCol", Vector3(14.0, 1.5, 23.8), Vector3(0.6, 3.0, 24.0), 0.0, 32)
	_mats.add_world_collider_box(g, "Tier0_SouthBoundCol", Vector3(0.0, 1.5, 35.6), Vector3(28.0, 3.0, 0.8), 0.0, 32)


func _build_canyon_horizon_and_windmill() -> void:
	var g := _make_group("CanyonHorizonAndWindmill")

	# 1. Town Foundation Cliff Skirt strictly BELOW floor slabs (0 coplanar Z-fighting!)
	_mats.add_textured_box(g, "PlazaCliffSkirtCore", Vector3(0.0, -6.7, -9.65), Vector3(53.4, 15.0, 33.4), "cliff_rock_strata", 8.0, Color.WHITE, false, 2)
	_mats.add_textured_box(g, "BoulevardCliffSkirt", Vector3(0.0, -7.75, 23.8), Vector3(27.6, 13.8, 23.4), "cliff_rock_strata", 8.0, Color.WHITE, false, 2)

	# 2. Deep Flowing Canyon River Valley (Y = -12.2m) winding West & North out into misty horizon
	_add_water_quad(g, "CanyonRiverMain", Vector3(-56.0, -12.2, -16.0), Vector2(56.0, 360.0), false, Vector2(0.15, 1.0), 6.0, 0.05, 0.94)
	_add_water_quad(g, "CanyonRiverNorthBend", Vector3(-24.0, -12.2, -98.0), Vector2(340.0, 72.0), false, Vector2(-1.0, 0.25), 6.0, 0.05, 0.94)

	# 3. Terraced Sunlit Wheat Fields & Sandstone Canyon Steps (West & North)
	for wi in range(6):
		var wy := -9.5 + float(wi) * 2.1
		var wx := -78.0 - float(wi) * 5.2
		var wz := -14.0 - float(wi) * 4.5
		_mats.add_rotated_textured_box(g, "WestWheatCliff_%d" % wi, Vector3(wx, wy - 4.0, wz), Vector3(36.0, 8.0, 10.5), 14.0, "cliff_rock_strata", 8.0, Color.WHITE, false, 2)
		_mats.add_rotated_textured_box(g, "WestWheatTop_%d" % wi, Vector3(wx, wy + 0.15, wz), Vector3(35.6, 0.45, 10.0), 14.0, "grass_terrace_wheat", 6.0, Color(1.06, 1.0, 0.88), false, 2)

	# 4. Distant 7-Arch Stone Viaduct Bridge spanning the Canyon River (West-Northwest vista)
	var v_center := Vector3(-50.0, -2.2, -26.0)
	var v_yaw := 22.0
	var v_len := 46.0
	_mats.add_rotated_textured_box(g, "ViaductDeck", v_center, Vector3(v_len, 1.3, 4.2), v_yaw, "stone_foundation", 6.0, Color.WHITE, false, 2)
	_mats.add_rotated_textured_box(g, "ViaductParapetN", v_center + Vector3(0.0, 0.95, -1.8), Vector3(v_len, 0.85, 0.45), v_yaw, "plaza_flagstone", 4.0, Color.WHITE, false, 2)
	_mats.add_rotated_textured_box(g, "ViaductParapetS", v_center + Vector3(0.0, 0.95, 1.8), Vector3(v_len, 0.85, 0.45), v_yaw, "plaza_flagstone", 4.0, Color.WHITE, false, 2)
	var v_basis := Basis(Vector3.UP, deg_to_rad(v_yaw))
	for pi in range(8):
		var lx := -v_len * 0.45 + float(pi) * (v_len * 0.90 / 7.0)
		var pier_p := v_center + v_basis * Vector3(lx, -6.5, 0.0)
		_mats.add_rotated_textured_box(g, "ViaductPier_%d" % pi, pier_p, Vector3(1.65, 12.2, 4.4), v_yaw, "stone_foundation", 5.0, Color.WHITE, false, 2)

	# 5. Giant Windmill Landmark standing proudly West-Northwest of Grand Tavern (-25.5, +6.2, -46.0)
	var wm_base := Vector3(-25.5, 6.2, -46.0)
	_mats.add_textured_box(g, "WindmillRidgeMound", Vector3(wm_base.x, -3.5, wm_base.z), Vector3(22.0, 19.4, 20.0), "cliff_rock_strata", 8.0, Color.WHITE, false, 2)
	_mats.add_textured_box(g, "WindmillGrassCap", Vector3(wm_base.x, wm_base.y + 0.1, wm_base.z), Vector3(21.0, 0.4, 19.0), "grass_terrace_wheat", 5.0, Color(0.88, 1.0, 0.78), false, 2)
	_mats.add_cylinder_pillar(g, "WindmillStoneBase", wm_base, 3.6, 3.2, "stone_foundation", 12, 4.0, Color.WHITE, false, 2)
	_mats.add_cylinder_pillar(g, "WindmillTowerDrum", wm_base + Vector3(0.0, 3.2, 0.0), 2.85, 9.8, "plaster_timber_cream", 12, 4.0, Color.WHITE, false, 2)
	_mats.add_cylinder_pillar(g, "WindmillGalleryDeck", wm_base + Vector3(0.0, 10.0, 0.0), 3.45, 0.35, "timber_beam_dark", 12, 3.0, Color.WHITE, false, 2)
	_mats.add_sloped_roof(g, "WindmillRoofCone", wm_base + Vector3(0.0, 12.9, 0.0), 6.2, 6.2, 3.6, 20.0, "roof_terracotta", 2.4, Color.WHITE, true, false, "plaster_timber_cream")

	_windmill_pivot = Node3D.new()
	_windmill_pivot.name = "GiantWindmillRotor"
	_windmill_pivot.position = wm_base + Vector3(1.3, 11.7, 3.15)
	_windmill_pivot.rotation_degrees = Vector3(0.0, 22.0, 35.0)
	g.add_child(_windmill_pivot)
	_mats.add_textured_box(_windmill_pivot, "RotorHub", Vector3(0.0, 0.0, -0.45), Vector3(0.85, 0.85, 2.1), "timber_beam_dark", 2.0, Color.WHITE, false, 2)
	for bi in range(4):
		var blade_arm := Node3D.new()
		blade_arm.name = "Blade_%d" % bi
		blade_arm.rotation_degrees.z = float(bi) * 90.0
		_windmill_pivot.add_child(blade_arm)
		_mats.add_textured_box(blade_arm, "Spar", Vector3(0.0, 4.4, 0.2), Vector3(0.28, 8.6, 0.28), "timber_beam_dark", 3.0, Color.WHITE, false, 2)
		_mats.add_rotated_textured_box(blade_arm, "Sail", Vector3(0.45, 4.8, 0.26), Vector3(1.85, 6.2, 0.08), 8.0, "awning_blue_cream", 3.0, Color(1.06, 1.02, 0.94), false, 2, true)

	# 6. Wide Pixel-Textured Deep Valley Floor & Stepped Misty Teal-Blue Mountain Ridges
	var valley_floor := MeshInstance3D.new()
	valley_floor.name = "DistantCanyonValleyFloor"
	var vf_mesh := PlaneMesh.new()
	vf_mesh.size = Vector2(960.0, 960.0)
	valley_floor.mesh = vf_mesh
	valley_floor.material_override = _mats.get_world_mat("grass_terrace_wheat", Vector2(95.0, 95.0), Color("#4A7570"), false, false)
	valley_floor.position = Vector3(0.0, -14.2, -20.0)
	valley_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.add_child(valley_floor)

	var ridge_specs := [
		[Vector3(-170.0, -14.5, -105.0), 110.0, 34.0, 75.0, 22.0,  Color("#6A95AA"), Color("#63948E")],
		[Vector3(-115.0, -14.5, -172.0), 135.0, 42.0, 80.0, -14.0, Color("#5B869E"), Color("#578886")],
		[Vector3(-25.0,  -14.5, -198.0), 150.0, 46.0, 82.0, 8.0,   Color("#517C96"), Color("#4F8080")],
		[Vector3(75.0,   -14.5, -186.0), 135.0, 40.0, 78.0, 26.0,  Color("#5A859D"), Color("#568684")],
		[Vector3(165.0,  -14.5, -125.0), 120.0, 36.0, 76.0, -18.0, Color("#6691A6"), Color("#608F8A")],
		[Vector3(185.0,  -14.5, -20.0),  115.0, 30.0, 85.0, -8.0,  Color("#6E98AC"), Color("#679590")],
		[Vector3(-185.0, -14.5, 25.0),   115.0, 30.0, 85.0, 12.0,  Color("#709AAE"), Color("#699792")],
		[Vector3(0.0,    -14.5, 190.0),  200.0, 28.0, 80.0, 4.0,   Color("#6A94A8"), Color("#63928D")],
	]
	for ri in range(ridge_specs.size()):
		var rs := ridge_specs[ri] as Array
		_add_terraced_pixel_mountain(g, "PixelMountainRidge_%d" % ri, rs[0] as Vector3, float(rs[1]), float(rs[2]), float(rs[3]), float(rs[4]), rs[5] as Color, rs[6] as Color)


func _add_terraced_pixel_mountain(
	parent: Node3D,
	mname: String,
	base_pos: Vector3,
	width_x: float,
	total_h: float,
	depth_z: float,
	yaw_deg: float,
	rock_tint: Color,
	cap_tint: Color
) -> void:
	# 3-tiered pixel-textured terraced massif (cliff_rock_strata + grass_terrace_wheat caps) anchored at Y=-14.5m
	var tiers := [
		[1.00, 0.42, 0.00],
		[0.68, 0.34, 0.40],
		[0.38, 0.26, 0.72],
	]
	for ti in range(tiers.size()):
		var td := tiers[ti] as Array
		var s_xz := float(td[0])
		var h_frac := float(td[1])
		var y_frac := float(td[2])
		var th := total_h * h_frac
		var ty := base_pos.y + total_h * y_frac + th * 0.5
		var w := width_x * s_xz
		var d := depth_z * s_xz
		_mats.add_rotated_textured_box(parent, "%s_Tier_%d" % [mname, ti], Vector3(base_pos.x, ty, base_pos.z), Vector3(w, th, d), yaw_deg, "cliff_rock_strata", 14.0, rock_tint, false, 2)
		_mats.add_rotated_textured_box(parent, "%s_Cap_%d" % [mname, ti], Vector3(base_pos.x, ty + th * 0.5 + 0.25, base_pos.z), Vector3(w * 0.96, 0.55, d * 0.96), yaw_deg, "grass_terrace_wheat", 10.0, cap_tint, false, 2)


func _register_anchors() -> void:
	# 5 Open-Air XC2 Market Shop Anchors
	_shop_anchors = [
		{
			"id": "hawk_forge",
			"name": "霍克的露天铁匠铺",
			"title": "霍克的露天铁匠铺",
			"service": "weapon_shop",
			"shop_type": "weapon",
			"pos": Vector3(-6.2, 0.0, 27.0),
			"yaw_deg": 90.0,
			"npc_id": "hawk",
			"radius": 2.8,
			"label": "[E] 霍克铁匠铺（武器与护甲）",
			"prompt": "[E] 霍克铁匠铺 · 武器锻造",
		},
		{
			"id": "fruit_stall",
			"name": "晨露鲜果与花艺摊",
			"title": "晨露鲜果与花艺摊",
			"service": "fruit",
			"shop_type": "fruit",
			"pos": Vector3(-6.2, 0.0, 19.5),
			"yaw_deg": 90.0,
			"npc_id": "villager_f_fruit",
			"radius": 2.8,
			"label": "[E] 鲜果花摊（晨露果篮与风铃花）",
			"prompt": "[E] 鲜果花摊 · 挑选旅途补给",
			"line": "刚摘下的日照金橘和风铃蓝花篮！旅途累了随时来闻闻花香吧。",
		},
		{
			"id": "item_alchemy",
			"name": "风铃炼金药剂屋",
			"title": "风铃炼金药剂屋",
			"service": "item_shop",
			"shop_type": "item",
			"pos": Vector3(-6.2, 0.0, 13.8),
			"yaw_deg": 90.0,
			"npc_id": "merchant_alchemy",
			"radius": 2.8,
			"label": "[E] 炼金药铺（治疗药草与魔力以太）",
			"prompt": "[E] 炼金药铺 · 购买回复药水",
		},
		{
			"id": "mia_bakery",
			"name": "米娅的晨风面包坊",
			"title": "米娅的晨风面包坊",
			"service": "bakery",
			"shop_type": "bakery",
			"pos": Vector3(6.2, 0.0, 27.0),
			"yaw_deg": -90.0,
			"npc_id": "mia",
			"radius": 2.8,
			"label": "[E] 与米娅交谈（晨风面包坊）",
			"prompt": "[E] 与米娅交谈 / 购买现烤面包",
		},
		{
			"id": "craft_stall",
			"name": "风铃织锦工艺摊",
			"title": "风铃织锦工艺摊",
			"service": "craft",
			"shop_type": "craft",
			"pos": Vector3(6.2, 0.0, 19.5),
			"yaw_deg": -90.0,
			"npc_id": "merchant_craft",
			"radius": 2.8,
			"label": "[E] 织锦工艺摊（晨风铜铃与挂毯）",
			"prompt": "[E] 织锦工艺摊 · 查看晨风特产",
			"line": "风铃镇手工编织的黄铜风铃与庆典挂毯，在拱廊的微风里会叮咚作响呢！",
		},
	]

	# Market Street, Plaza & Overlook NPC Anchors
	_npc_anchors = [
		{
			"id": "hawk",
			"char_key": "hawk",
			"name": "铁匠霍克",
			"name_zh": "铁匠霍克",
			"role": "武器店老板",
			"service": "weapon_shop",
			"pos": Vector3(-7.4, 0.0, 27.0),
			"yaw_deg": 90.0,
			"shop_id": "hawk_forge",
			"dialogue_id": "hawk_forge_talk",
		},
		{
			"id": "villager_f_fruit",
			"char_key": "villager_f",
			"name": "花果摊主艾琳",
			"name_zh": "花果摊主艾琳",
			"role": "集市摊主",
			"service": "",
			"pos": Vector3(-7.4, 0.0, 19.5),
			"yaw_deg": 90.0,
			"shop_id": "fruit_stall",
			"dialogue_id": "fruit_stall_talk",
			"line": "今天的日照金橘特别甜！买一篮放在广场长椅旁晒太阳最舒服了。",
		},
		{
			"id": "merchant_alchemy",
			"char_key": "merchant",
			"name": "炼金药师莱昂",
			"name_zh": "炼金药师莱昂",
			"role": "道具店老板",
			"service": "item_shop",
			"pos": Vector3(-7.4, 0.0, 13.8),
			"yaw_deg": 90.0,
			"shop_id": "item_alchemy",
			"dialogue_id": "alchemy_talk",
			"line": "各种草药和以太我都配齐了，出城之前随时来补给！",
		},
		{
			"id": "mia",
			"char_key": "mia",
			"name": "面包师米娅",
			"name_zh": "面包师米娅",
			"role": "晨风面包坊店主",
			"service": "",
			"pos": Vector3(7.2, 0.0, 27.0),
			"yaw_deg": -90.0,
			"shop_id": "mia_bakery",
			"dialogue_id": "mia_locked",
		},
		{
			"id": "merchant_craft",
			"char_key": "merchant",
			"name": "风铃织锦匠",
			"name_zh": "风铃织锦匠",
			"role": "工艺品商人",
			"service": "",
			"pos": Vector3(7.4, 0.0, 19.5),
			"yaw_deg": -90.0,
			"shop_id": "craft_stall",
			"dialogue_id": "craft_talk",
			"line": "听见拱廊上风铃的声音了吗？那可是晨风镇守护旅人的祝福哦。",
		},
		{
			"id": "morris",
			"char_key": "morris",
			"name": "镇长莫里斯",
			"name_zh": "镇长莫里斯",
			"role": "晨风镇镇长",
			"service": "",
			"pos": Vector3(3.0, 2.4, 3.2),
			"yaw_deg": -35.0,
			"shop_id": "",
			"dialogue_id": "morris_locked",
		},
		{
			"id": "market_shopper_w",
			"char_key": "villager_f",
			"name": "集市居民",
			"name_zh": "集市居民",
			"role": "行人",
			"service": "",
			"pos": Vector3(-3.4, 0.0, 21.8),
			"yaw_deg": -80.0,
			"shop_id": "",
			"dialogue_id": "town_chatter_market",
			"line": "清晨的面包香和铁匠铺的炉火声一响，整条拱廊大街就热闹起来了！",
		},
		{
			"id": "cafe_guest_e",
			"char_key": "patron_a",
			"name": "休假旅人",
			"name_zh": "休假旅人",
			"role": "咖啡座客人",
			"service": "",
			"pos": Vector3(5.6, 0.0, 15.0),
			"yaw_deg": 90.0,
			"shop_id": "",
			"dialogue_id": "town_chatter_cafe",
			"line": "坐在露天咖啡座喝麦芽饮，看着风铃天桥下往来的行人真是惬意。",
		},
		{
			"id": "canyon_watcher",
			"char_key": "patron_b",
			"name": "眺望旅人",
			"name_zh": "眺望旅人",
			"role": "广场游客",
			"service": "",
			"pos": Vector3(-23.5, 2.4, -2.5),
			"yaw_deg": -90.0,
			"shop_id": "",
			"dialogue_id": "town_chatter_canyon",
			"line": "黄昏的阳光照在七孔石桥和麦田梯田上，大风车也在缓缓转动呢。",
		},
		{
			"id": "overlook_watcher",
			"char_key": "villager_f",
			"name": "天桥旅人",
			"name_zh": "天桥旅人",
			"role": "风铃桥游人",
			"service": "",
			"pos": Vector3(1.5, 4.8, 17.8),
			"yaw_deg": 180.0,
			"shop_id": "",
			"dialogue_id": "town_chatter_bridge",
			"line": "站在横跨集市的风铃天桥上，下面铁匠铺和面包坊的香气都飘上来了！",
		},
	]

	# 6 Fountain Plaza Pixel Pigeon Anchors (Y = 2.40m, clear of party close-up spot at (1.6, 2.4, 3.4))
	_pigeon_anchors = [
		Vector3(-2.6, 2.4, 3.6),
		Vector3(-3.6, 2.4, 4.8),
		Vector3(3.8, 2.4, 4.6),
		Vector3(3.3, 2.4, 0.2),
		Vector3(-3.4, 2.4, -0.6),
		Vector3(1.8, 2.4, -2.2),
	]
