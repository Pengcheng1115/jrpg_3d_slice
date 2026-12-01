extends Node3D
class_name R25HD2DGrandTavernBuilder

## Round 25 22.0m x 16.0m Double-Height Seamless Morningwind Grand Tavern Builder.
## Solves cramped interior feel with Xenoblade Chronicles 2 (Torigoth Inn) openness:
##   - Exterior hall 22.0m x 16.0m centered at (0.0, 2.4, -14.0), net interior 21.2m x 15.2m (322 m2)
##   - Double-height 7.6m open atrium with exposed dark-walnut trusses soaring to Y = 11.4m
##   - 1F flush floor Y = 2.44m, 2F three-sided mezzanine gallery Y = 6.60m, 4 automatic double doors
##   - Front South covered porch & 4 giant 2.8m x 2.8m low-sill sunlit windows
##   - Rear North 3 colossal 4.0m x 3.2m floor-to-ceiling canyon windows & 22m x 4.2m Sunset Viewing Deck
##   - Smoothly hides FrontSouthFacadeGroup, SouthGallery2FBridgeGroup (1F only), & UpperRoofGroup
##     with 0.35m spatial hysteresis while keeping trusses, chandeliers, E/W/N walls & 2F visible.

const R25Mats := preload("res://scripts/round25_hd2d_xc2/r25_hd2d_materials.gd")

const TAVERN_ORIGIN := Vector3(0.0, 2.4, -14.0)

const HALF_W := 11.0
const HALF_D := 8.0
const WALL_T := 0.40
const INNER_W := 10.6
const INNER_D := 7.6

const Y_FLOOR_1F := 0.04   # World Y = 2.44m (flush 0.04m sill above plaza 2.40m)
const Y_FLOOR_2F := 4.20   # World Y = 6.60m
const Y_EAVE := 7.00       # World Y = 9.40m
const Y_PEAK := 9.00       # World Y = 11.40m

const LAYER_WALKABLE := 1
const LAYER_SOLID := 2
const LAYER_GUARDRAIL := 32
const LAYER_CAMERA_WALL := 128

const DOOR_TRIGGER_DIST := 3.20
const DOOR_RELEASE_DIST := 3.55
const DOOR_OPEN_SEC := 0.25
const DOOR_CLOSE_SEC := 0.32
const REVEAL_SLIDE_SEC := 0.22

const HYST_XZ := 0.35
const FLOOR_UP_WORLD_Y := 5.25
const FLOOR_DOWN_WORLD_Y := 4.75

const REC_CAM_DIST := 8.4
const REC_CAM_PITCH := -18.5
const REC_CAM_FOV := 52.0

var _mats: R25Mats = null
var _root: Node3D = null
var _persistent_group: Node3D = null
var _front_south_facade_group: Node3D = null
var _south_bridge_2f_group: Node3D = null
var _upper_roof_group: Node3D = null
var _solid_col_body: StaticBody3D = null
var _walk_col_body: StaticBody3D = null
var _rail_col_body: StaticBody3D = null
var _cam_blocker_body: StaticBody3D = null

var _glass_mat: StandardMaterial3D = null
var _iron_mat: StandardMaterial3D = null
var _brass_mat: StandardMaterial3D = null

var _doors: Array[Dictionary] = []
var _hearth_fire_mat: ShaderMaterial = null
var _hearth_light: OmniLight3D = null
var _hearth_base_energy: float = 2.05
var _flicker_lights: Array[Dictionary] = []

var _npc_anchors: Array[Dictionary] = []
var _interact_anchors: Array[Dictionary] = []
var _audit_items: Array[Dictionary] = []

var _anim_t: float = 0.0
var _in_tavern: bool = false
var _floor_idx: int = 0
var _on_south_balcony: bool = false
var _on_north_deck: bool = false
var _hide_south_by_cam: bool = true
var _roof_hide_blend: float = 0.0
var _south_hide_blend: float = 0.0
var _bridge_hide_blend: float = 0.0
var _indoor_blend: float = 0.0


func build(parent: Node3D, mats: R25Mats) -> void:
	_mats = mats
	_clear_state()

	_root = Node3D.new()
	_root.name = "MorningwindGrandTavern"
	_root.position = TAVERN_ORIGIN
	parent.add_child(_root)

	_persistent_group = _make_group("PersistentStructureGroup")
	_front_south_facade_group = _make_group("FrontSouthFacadeGroup")
	_south_bridge_2f_group = _make_group("SouthGallery2FBridgeGroup")
	_upper_roof_group = _make_group("UpperRoofGroup")

	_solid_col_body = _make_static_body("TavernPersistentSolidBody", LAYER_SOLID)
	_walk_col_body = _make_static_body("TavernPersistentWalkBody", LAYER_WALKABLE)
	_rail_col_body = _make_static_body("TavernPersistentRailBody", LAYER_GUARDRAIL)
	_cam_blocker_body = _make_static_body("TavernCameraBlockerBody", LAYER_CAMERA_WALL)

	_init_accent_materials()

	_build_floors_decks_and_balconies()
	_build_perimeter_walls_and_windows()
	_build_all_automatic_doors()
	_build_roof_trusses_and_shell()
	_build_chandeliers_and_lighting()
	_build_grand_nw_staircase()
	_build_2f_mezzanine_gallery()
	_build_east_bar_wing()
	_build_west_hearth_and_stage()
	_build_central_banquet_hall()
	_build_2f_guest_alcoves_and_lounge()
	_build_camera_blocker_volume()
	_register_anchors()


func _clear_state() -> void:
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null
	_persistent_group = null
	_front_south_facade_group = null
	_south_bridge_2f_group = null
	_upper_roof_group = null
	_solid_col_body = null
	_walk_col_body = null
	_rail_col_body = null
	_cam_blocker_body = null
	_doors.clear()
	_hearth_fire_mat = null
	_hearth_light = null
	_flicker_lights.clear()
	_npc_anchors.clear()
	_interact_anchors.clear()
	_audit_items.clear()
	_anim_t = 0.0
	_in_tavern = false
	_floor_idx = 0
	_on_south_balcony = false
	_on_north_deck = false
	_hide_south_by_cam = true
	_roof_hide_blend = 0.0
	_south_hide_blend = 0.0
	_bridge_hide_blend = 0.0
	_indoor_blend = 0.0


func _make_group(gname: String) -> Node3D:
	var n := Node3D.new()
	n.name = gname
	_root.add_child(n)
	return n


func _make_static_body(bname: String, layer_bits: int) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = bname
	sb.collision_layer = layer_bits
	sb.collision_mask = 0
	_root.add_child(sb)
	return sb


func _init_accent_materials() -> void:
	_glass_mat = StandardMaterial3D.new()
	_glass_mat.albedo_color = Color(0.92, 0.96, 0.98, 0.16)
	_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_glass_mat.roughness = 0.08
	_glass_mat.metallic = 0.08
	_glass_mat.metallic_specular = 0.72
	_glass_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	_iron_mat = StandardMaterial3D.new()
	_iron_mat.albedo_color = Color("#2B2F36")
	_iron_mat.roughness = 0.55
	_iron_mat.metallic = 0.68

	_brass_mat = StandardMaterial3D.new()
	_brass_mat.albedo_color = Color("#D8A848")
	_brass_mat.roughness = 0.34
	_brass_mat.metallic = 0.82


func _to_world(local_pos: Vector3) -> Vector3:
	return TAVERN_ORIGIN + local_pos


func _record_audit(id_str: String, cat: String, local_base_pos: Vector3, size: Vector3, floor_world_y: float, node: Node3D = null) -> void:
	_audit_items.append({
		"id": id_str,
		"category": cat,
		"pos": _to_world(local_base_pos),
		"size": size,
		"floor_y": floor_world_y,
		"yaw": node.rotation_degrees.y if node != null else 0.0,
		"node": node,
	})


func _add_col_box(body: StaticBody3D, cname: String, local_center: Vector3, size: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var cs := CollisionShape3D.new()
	cs.name = cname
	var bx := BoxShape3D.new()
	bx.size = size
	cs.shape = bx
	cs.position = local_center
	cs.rotation_degrees = rot_deg
	body.add_child(cs)


func _add_wedge_ramp_collider(body: StaticBody3D, cname: String, p_low: Vector3, p_high: Vector3, width_m: float, thick_m: float = 0.24) -> void:
	var delta := p_high - p_low
	var horiz := Vector3(delta.x, 0.0, delta.z)
	var hlen := horiz.length()
	if hlen < 0.05:
		return
	var fwd := horiz / hlen
	var side := Vector3(-fwd.z, 0.0, fwd.x).normalized() * (width_m * 0.5)
	var drop := Vector3(0.0, -thick_m, 0.0)

	var pts := PackedVector3Array([
		p_low - side,
		p_low + side,
		p_high + side,
		p_high - side,
		p_low - side + drop,
		p_low + side + drop,
		p_high + side + drop,
		p_high - side + drop,
	])
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	var cs := CollisionShape3D.new()
	cs.name = cname
	cs.shape = shape
	body.add_child(cs)


func _add_box_visual_only(parent: Node3D, bname: String, local_center: Vector3, size: Vector3, tex_key: String, tile_m: float = 4.0, tint: Color = Color.WHITE) -> MeshInstance3D:
	return _mats.add_textured_box(parent, bname, local_center, size, tex_key, tile_m, tint, false, LAYER_SOLID)


func _add_panel_box(parent: Node3D, pname: String, local_center: Vector3, size: Vector3, tex_key: String, face_u_span: float, face_v_span: float, tint: Color = Color.WHITE, emissive: float = 0.0) -> MeshInstance3D:
	var mi := _mats.add_textured_box(parent, pname, local_center, size, tex_key, 1.0, tint, false, LAYER_SOLID)
	var mat := _mats.get_world_mat(tex_key, Vector2(1.0 / maxf(0.1, face_u_span), 1.0 / maxf(0.1, face_v_span)), tint, false, false)
	if emissive > 0.001:
		var dup := mat.duplicate() as ShaderMaterial
		dup.set_shader_parameter("emissive_strength", emissive)
		mi.material_override = dup
	else:
		mi.material_override = mat
	return mi


func _add_glass_pane(parent: Node3D, pname: String, local_center: Vector3, size: Vector3, add_solid: bool = true) -> MeshInstance3D:
	var qm := BoxMesh.new()
	qm.size = size
	var mi := MeshInstance3D.new()
	mi.name = pname
	mi.mesh = qm
	mi.material_override = _glass_mat
	mi.position = local_center
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if add_solid:
		_add_col_box(_solid_col_body, pname + "_Col", local_center, Vector3(maxf(0.18, size.x), size.y, maxf(0.18, size.z)))
	return mi


func _add_oak_mullion_window(
	vis_parent: Node3D,
	wname: String,
	center_pos: Vector3,
	width_m: float,
	height_m: float,
	along_x: bool,
	add_col: bool = true,
	cols: int = 2,
	rows: int = 2
) -> void:
	var frame_t := 0.14
	var mull_t := 0.075
	var frame_d := 0.34
	var g_sz := Vector3(width_m - frame_t, height_m - frame_t, 0.04) if along_x else Vector3(0.04, height_m - frame_t, width_m - frame_t)
	_add_glass_pane(vis_parent, wname + "_Glass", center_pos, g_sz, add_col)

	if along_x:
		# Sill, header, left/right jambs
		_add_box_visual_only(vis_parent, wname + "_Sill", center_pos + Vector3(0.0, -height_m * 0.5 + 0.05, 0.0), Vector3(width_m + 0.14, 0.11, WALL_T + 0.12), "wood_oak_furniture", 2.0)
		_add_box_visual_only(vis_parent, wname + "_Head", center_pos + Vector3(0.0, height_m * 0.5 - 0.05, 0.0), Vector3(width_m + 0.10, 0.12, WALL_T + 0.08), "timber_beam_dark", 2.0)
		for sgn in [-1.0, 1.0]:
			_add_box_visual_only(vis_parent, wname + "_Jamb_%d" % int(sgn), center_pos + Vector3(sgn * (width_m * 0.5 - 0.05), 0.0, 0.0), Vector3(0.10, height_m - 0.12, frame_d), "timber_beam_dark", 2.0)
		for ci in range(1, cols):
			var mx := lerpf(-width_m * 0.5, width_m * 0.5, float(ci) / float(cols))
			_add_box_visual_only(vis_parent, wname + "_VMull_%d" % ci, center_pos + Vector3(mx, 0.0, 0.0), Vector3(mull_t, height_m - 0.16, 0.12), "timber_beam_dark", 2.0)
		for ri in range(1, rows):
			var my := lerpf(-height_m * 0.5, height_m * 0.5, float(ri) / float(rows))
			_add_box_visual_only(vis_parent, wname + "_HMull_%d" % ri, center_pos + Vector3(0.0, my, 0.0), Vector3(width_m - 0.16, mull_t, 0.12), "timber_beam_dark", 2.0)
	else:
		_add_box_visual_only(vis_parent, wname + "_Sill", center_pos + Vector3(0.0, -height_m * 0.5 + 0.05, 0.0), Vector3(WALL_T + 0.12, 0.11, width_m + 0.14), "wood_oak_furniture", 2.0)
		_add_box_visual_only(vis_parent, wname + "_Head", center_pos + Vector3(0.0, height_m * 0.5 - 0.05, 0.0), Vector3(WALL_T + 0.08, 0.12, width_m + 0.10), "timber_beam_dark", 2.0)
		for sgn in [-1.0, 1.0]:
			_add_box_visual_only(vis_parent, wname + "_Jamb_%d" % int(sgn), center_pos + Vector3(0.0, 0.0, sgn * (width_m * 0.5 - 0.05)), Vector3(frame_d, height_m - 0.12, 0.10), "timber_beam_dark", 2.0)
		for ci in range(1, cols):
			var mz := lerpf(-width_m * 0.5, width_m * 0.5, float(ci) / float(cols))
			_add_box_visual_only(vis_parent, wname + "_VMull_%d" % ci, center_pos + Vector3(0.0, 0.0, mz), Vector3(0.12, height_m - 0.16, mull_t), "timber_beam_dark", 2.0)
		for ri in range(1, rows):
			var my := lerpf(-height_m * 0.5, height_m * 0.5, float(ri) / float(rows))
			_add_box_visual_only(vis_parent, wname + "_HMull_%d" % ri, center_pos + Vector3(0.0, my, 0.0), Vector3(0.12, mull_t, width_m - 0.16), "timber_beam_dark", 2.0)


func _add_balustrade_run(
	vis_parent: Node3D,
	rname: String,
	p0: Vector3,
	p1: Vector3,
	height_m: float = 1.05,
	add_guard_col: bool = true
) -> void:
	var delta := p1 - p0
	var length := Vector2(delta.x, delta.z).length()
	if length < 0.2:
		return
	var mid := (p0 + p1) * 0.5
	var yaw := rad_to_deg(atan2(delta.x, delta.z))
	var along_x := absf(delta.x) >= absf(delta.z)
	var holder := Node3D.new()
	holder.name = rname
	holder.position = mid
	if not along_x and absf(delta.x) > 0.02:
		holder.rotation_degrees.y = yaw
	vis_parent.add_child(holder)

	var sz_x := length if along_x else 0.12
	var sz_z := 0.12 if along_x else length

	# Curb, mid rail, top handrail
	_add_box_visual_only(holder, "Curb", Vector3(0.0, 0.07, 0.0), Vector3(sz_x, 0.14, sz_z), "timber_beam_dark", 2.0)
	_add_box_visual_only(holder, "MidRail", Vector3(0.0, height_m * 0.50, 0.0), Vector3(sz_x * 0.99, 0.08, sz_z * 0.85), "wood_oak_furniture", 2.0)
	_add_box_visual_only(holder, "TopRail", Vector3(0.0, height_m - 0.05, 0.0), Vector3(sz_x + (0.08 if along_x else 0.04), 0.10, sz_z + (0.04 if along_x else 0.08)), "timber_beam_dark", 2.0)

	# Newel posts & balusters
	var n_posts := maxi(2, int(ceil(length / 1.8)) + 1)
	for i in range(n_posts):
		var t := float(i) / float(n_posts - 1) - 0.5
		var off := Vector3(t * length, height_m * 0.5, 0.0) if along_x else Vector3(0.0, height_m * 0.5, t * length)
		_add_box_visual_only(holder, "Post_%d" % i, off, Vector3(0.14, height_m, 0.14), "timber_beam_dark", 2.0)
	var n_bal := maxi(1, int(floor(length / 0.48)))
	for bi in range(1, n_bal):
		var t2 := float(bi) / float(n_bal) - 0.5
		var off2 := Vector3(t2 * length, height_m * 0.48, 0.0) if along_x else Vector3(0.0, height_m * 0.48, t2 * length)
		_add_box_visual_only(holder, "Baluster_%d" % bi, off2, Vector3(0.06, height_m - 0.22, 0.06), "wood_oak_furniture", 2.0)

	if add_guard_col:
		var col_sz := Vector3(length, height_m + 0.15, 0.20) if along_x else Vector3(0.20, height_m + 0.15, length)
		_add_col_box(_rail_col_body, rname + "_GuardCol", mid + Vector3(0.0, (height_m + 0.15) * 0.5, 0.0), col_sz)


func _add_wall_lamp(parent: Node3D, lname: String, local_pos: Vector3, offset_dir: Vector3, light_energy: float = 1.15, light_range: float = 7.5, flicker: bool = false) -> void:
	_mats.add_prop_cutout(parent, lname + "_Sprite", "prop_lantern_warm", local_pos + offset_dir * 0.18 - Vector3(0.0, 0.34, 0.0), 0.46, 0.56, 0.0, true, 1.55)
	_add_box_visual_only(parent, lname + "_Arm", local_pos + offset_dir * 0.10 + Vector3(0.0, 0.24, 0.0), Vector3(0.06, 0.06, 0.24) if absf(offset_dir.z) > 0.5 else Vector3(0.24, 0.06, 0.06), "timber_beam_dark", 1.0)
	var ol := OmniLight3D.new()
	ol.name = lname + "_Omni"
	ol.position = local_pos + offset_dir * 0.36
	ol.light_color = Color("#FFCE7E")
	ol.light_energy = light_energy
	ol.omni_range = light_range
	ol.omni_attenuation = 1.35
	ol.shadow_enabled = false
	parent.add_child(ol)
	if flicker:
		_flicker_lights.append({"light": ol, "base": light_energy, "phase": local_pos.x * 0.7 + local_pos.z * 0.5})


func _build_floors_decks_and_balconies() -> void:
	# 1F Main Oak Hall Floor (top Y_local = +0.04 -> world +2.44m, slab thickness 0.24m)
	_mats.add_textured_box(_persistent_group, "Floor1F_MainOak", Vector3(0.0, Y_FLOOR_1F - 0.12, 0.0), Vector3(22.0, 0.24, 16.0), "wood_planks_oak", 4.0, Color.WHITE, true, LAYER_WALKABLE)

	# Front South Covered Porch Deck (Z_world in [-6.0, -3.4] -> Z_local in [+8.0, +10.6], top Y = 2.44m)
	_mats.add_textured_box(_persistent_group, "Porch1F_SouthDeck", Vector3(0.0, Y_FLOOR_1F - 0.12, 9.30), Vector3(22.0, 0.24, 2.60), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	# Stone curb trim + zero-snag beveled entry threshold ramp (Z_local +10.60 -> +10.96, Y 0.04 -> 0.00)
	_add_box_visual_only(_persistent_group, "Porch1F_ThresholdVisual", Vector3(0.0, 0.018, 10.74), Vector3(22.0, 0.036, 0.28), "curb_stone", 4.0)
	_add_wedge_ramp_collider(_walk_col_body, "Porch1F_EntryRamp", Vector3(0.0, 0.0, 10.96), Vector3(0.0, Y_FLOOR_1F, 10.60), 22.0, 0.20)

	# Rear North Sunset Canyon Viewing Deck (Z_world in [-26.2, -22.0] -> Z_local in [-12.2, -8.0], top Y = 2.44m)
	_mats.add_textured_box(_persistent_group, "Deck1F_RearSunset", Vector3(0.0, Y_FLOOR_1F - 0.12, -10.10), Vector3(22.0, 0.24, 4.20), "wood_deck_bridge", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	# Under-deck stone & timber rim piers grounded down into Tier 1 plaza/cliff
	_add_box_visual_only(_persistent_group, "Deck1F_NorthFascia", Vector3(0.0, -0.14, -12.14), Vector3(22.1, 0.36, 0.16), "timber_beam_dark", 4.0)
	for px in [-10.4, -5.2, 0.0, 5.2, 10.4]:
		_add_box_visual_only(_persistent_group, "Deck1F_Pier_%.1f" % px, Vector3(px, -0.55, -11.95), Vector3(0.45, 1.10, 0.45), "stone_foundation", 2.0)

	# Rear Sunset Deck Guardrail (col_layer = 32)
	_add_balustrade_run(_persistent_group, "Deck1F_RailN", Vector3(-10.92, Y_FLOOR_1F, -12.12), Vector3(10.92, Y_FLOOR_1F, -12.12), 1.05, true)
	_add_balustrade_run(_persistent_group, "Deck1F_RailW", Vector3(-10.92, Y_FLOOR_1F, -12.12), Vector3(-10.92, Y_FLOOR_1F, -8.05), 1.05, true)
	_add_balustrade_run(_persistent_group, "Deck1F_RailE", Vector3(10.92, Y_FLOOR_1F, -12.12), Vector3(10.92, Y_FLOOR_1F, -8.05), 1.05, true)

	# Rear Sunset Deck Outdoor Cafe Tables, Flowerboxes & Lanterns (leaving 3.6m center vista clear!)
	for tx in [-6.8, 4.4, 8.4]:
		var tb_pos := Vector3(tx, Y_FLOOR_1F, -10.20)
		_mats.add_textured_box(_persistent_group, "Deck1F_TableTop_%.1f" % tx, tb_pos + Vector3(0.0, 0.74, 0.0), Vector3(1.15, 0.10, 1.15), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
		_add_box_visual_only(_persistent_group, "Deck1F_TablePed_%.1f" % tx, tb_pos + Vector3(0.0, 0.35, 0.0), Vector3(0.28, 0.70, 0.28), "timber_beam_dark", 2.0)
		_mats.add_prop_cutout(_persistent_group, "Deck1F_TableMugs_%.1f" % tx, "prop_beer_mugs", tb_pos + Vector3(0.0, 0.79, 0.0), 0.56, 0.42, 0.0, true, 0.0)
		for sx in [-0.82, 0.82]:
			_mats.add_textured_box(_persistent_group, "Deck1F_Stool_%.1f_%.1f" % [tx, sx], tb_pos + Vector3(sx, 0.24, 0.0), Vector3(0.42, 0.48, 0.42), "wood_oak_furniture", 1.5, Color.WHITE, true, LAYER_SOLID)
		_record_audit("deck1f_table_%.1f" % tx, "furniture", tb_pos, Vector3(1.15, 0.80, 1.15), 2.44, _persistent_group)

	for fx in [-9.0, -4.4, 4.4, 9.0]:
		_mats.add_prop_cutout(_persistent_group, "Deck1F_Flower_%.1f" % fx, "prop_flower_box", Vector3(fx, Y_FLOOR_1F, -11.75), 1.15, 0.58, 0.0, false, 0.0)
	for lx in [-7.6, -2.0, 2.0, 7.6]:
		_add_wall_lamp(_persistent_group, "Deck1F_RailLamp_%.1f" % lx, Vector3(lx, Y_FLOOR_1F + 1.35, -12.05), Vector3(0.0, 0.0, 0.12), 1.10, 7.5, false)

	# 2F South Plaza Balcony (Z_world in [-6.0, -3.6] -> Z_local in [+8.0, +10.4], Y_local = 4.20 = 6.60m)
	# Persistent floor & rail colliders keep 2F Balcony solid; visuals live in FrontSouthFacadeGroup so 1F camera stays clear.
	_add_col_box(_walk_col_body, "Balcony2F_SouthFloor_Col", Vector3(0.0, Y_FLOOR_2F - 0.12, 9.20), Vector3(13.0, 0.24, 2.40))
	_add_col_box(_rail_col_body, "Balcony2F_SouthRailS_Col", Vector3(0.0, Y_FLOOR_2F + 0.56, 10.35), Vector3(13.0, 1.12, 0.20))
	_add_col_box(_rail_col_body, "Balcony2F_SouthRailW_Col", Vector3(-6.45, Y_FLOOR_2F + 0.56, 9.20), Vector3(0.20, 1.12, 2.40))
	_add_col_box(_rail_col_body, "Balcony2F_SouthRailE_Col", Vector3(6.45, Y_FLOOR_2F + 0.56, 9.20), Vector3(0.20, 1.12, 2.40))

	# 2F North Canyon Terrace (Z_world in [-24.4, -22.0] -> Z_local in [-10.4, -8.0], Y_local = 4.20 = 6.60m)
	_mats.add_textured_box(_persistent_group, "Terrace2F_NorthFloor", Vector3(0.0, Y_FLOOR_2F - 0.12, -9.20), Vector3(13.0, 0.24, 2.40), "wood_deck_bridge", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_add_box_visual_only(_persistent_group, "Terrace2F_TrimEdge", Vector3(0.0, Y_FLOOR_2F - 0.14, -10.38), Vector3(13.1, 0.28, 0.12), "timber_beam_dark", 4.0)
	for tx2 in [-6.2, -2.4, 2.4, 6.2]:
		_add_box_visual_only(_persistent_group, "Terrace2F_Post_%.1f" % tx2, Vector3(tx2, (Y_FLOOR_1F + Y_FLOOR_2F - 0.24) * 0.5, -10.22), Vector3(0.24, Y_FLOOR_2F - Y_FLOOR_1F - 0.24, 0.24), "timber_beam_dark", 2.0)
		var brace := _add_box_visual_only(_persistent_group, "Terrace2F_Brace_%.1f" % tx2, Vector3(tx2, Y_FLOOR_2F - 0.65, -9.50), Vector3(0.18, 0.18, 1.35), "timber_beam_dark", 2.0)
		brace.rotation_degrees.x = 42.0
	_add_balustrade_run(_persistent_group, "Terrace2F_RailN", Vector3(-6.45, Y_FLOOR_2F, -10.34), Vector3(6.45, Y_FLOOR_2F, -10.34), 1.05, true)
	_add_balustrade_run(_persistent_group, "Terrace2F_RailW", Vector3(-6.45, Y_FLOOR_2F, -10.34), Vector3(-6.45, Y_FLOOR_2F, -8.05), 1.05, true)
	_add_balustrade_run(_persistent_group, "Terrace2F_RailE", Vector3(6.45, Y_FLOOR_2F, -10.34), Vector3(6.45, Y_FLOOR_2F, -8.05), 1.05, true)
	for cx in [-4.2, 4.2]:
		_mats.add_textured_box(_persistent_group, "Terrace2F_Bistro_%.1f" % cx, Vector3(cx, Y_FLOOR_2F + 0.72, -9.25), Vector3(0.95, 0.08, 0.95), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
		_add_box_visual_only(_persistent_group, "Terrace2F_BistroLeg_%.1f" % cx, Vector3(cx, Y_FLOOR_2F + 0.34, -9.25), Vector3(0.22, 0.68, 0.22), "timber_beam_dark", 2.0)
		_mats.add_prop_cutout(_persistent_group, "Terrace2F_BistroMugs_%.1f" % cx, "prop_beer_mugs", Vector3(cx, Y_FLOOR_2F + 0.76, -9.25), 0.48, 0.36, 0.0, true, 0.0)
	for f2x in [-4.8, 4.8]:
		_mats.add_prop_cutout(_persistent_group, "Terrace2F_Flower_%.1f" % f2x, "prop_flower_box", Vector3(f2x, Y_FLOOR_2F, -10.05), 1.05, 0.54, 0.0, false, 0.0)
	_add_wall_lamp(_persistent_group, "Terrace2F_LampL", Vector3(-1.75, Y_FLOOR_2F + 1.80, -8.04), Vector3(0.0, 0.0, -1.0), 1.15, 7.0, false)
	_add_wall_lamp(_persistent_group, "Terrace2F_LampR", Vector3(1.75, Y_FLOOR_2F + 1.80, -8.04), Vector3(0.0, 0.0, -1.0), 1.15, 7.0, false)


func _build_perimeter_walls_and_windows() -> void:
	# ---- A. FRONT SOUTH FACADE (Z_local = +7.8, world Z = -6.2..-5.8) ----
	# Persistent solid wall colliders stay active even when FrontSouthFacadeGroup visually hides!
	for seg_x in [[-11.0, -1.80], [1.80, 11.0]]:
		var w := float(seg_x[1]) - float(seg_x[0])
		var cx := (float(seg_x[0]) + float(seg_x[1])) * 0.5
		_add_col_box(_solid_col_body, "WallSouth1F_Col_%.1f" % cx, Vector3(cx, 2.10, 7.80), Vector3(w, 4.16, WALL_T))
	for seg_2x in [[-11.0, -1.30], [1.30, 11.0]]:
		var w2 := float(seg_2x[1]) - float(seg_2x[0])
		var cx2 := (float(seg_2x[0]) + float(seg_2x[1])) * 0.5
		_add_col_box(_solid_col_body, "WallSouth2F_Col_%.1f" % cx2, Vector3(cx2, Y_FLOOR_2F + 1.40, 7.80), Vector3(w2, 2.80, WALL_T))

	# FrontSouthFacadeGroup Visuals:
	# 1F South Wall: 4 huge 2.8m x 2.8m low-sill sunlit windows (sill = +0.65m above 1F floor -> Y_local 0.69..3.49)
	# X spans: [-9.6,-6.8], [-5.6,-2.8], [+2.8,+5.6], [+6.8,+9.6]; Door opening [-1.8, +1.8] (Y 0.04..3.14)
	var s_piers := [
		[-11.0, -9.6], [-6.8, -5.6], [-2.8, -1.8],
		[1.8, 2.8], [5.6, 6.8], [9.6, 11.0],
	]
	for p in s_piers:
		var x0 := float(p[0])
		var x1 := float(p[1])
		var pw := x1 - x0
		var pcx := (x0 + x1) * 0.5
		_add_box_visual_only(_front_south_facade_group, "South1F_PierStone_%.1f" % pcx, Vector3(pcx, 0.36, 7.80), Vector3(pw, 0.72, WALL_T), "stone_foundation", 4.0)
		_add_box_visual_only(_front_south_facade_group, "South1F_PierPlaster_%.1f" % pcx, Vector3(pcx, 2.46, 7.80), Vector3(pw, 3.48, WALL_T), "plaster_timber_cream", 4.0)
		_add_box_visual_only(_front_south_facade_group, "South1F_PierTimber_%.1f" % pcx, Vector3(pcx, 2.10, 7.80), Vector3(0.22, 4.16, WALL_T + 0.06), "timber_beam_dark", 2.0)

	var s_wins := [[-9.6, -6.8], [-5.6, -2.8], [2.8, 5.6], [6.8, 9.6]]
	for wi in range(s_wins.size()):
		var wx0 := float(s_wins[wi][0])
		var wx1 := float(s_wins[wi][1])
		var ww := wx1 - wx0
		var wcx := (wx0 + wx1) * 0.5
		# Stone apron below sill (Y 0.0..0.69) + plaster lintel above window (Y 3.49..4.20)
		_add_box_visual_only(_front_south_facade_group, "South1F_WinApron_%d" % wi, Vector3(wcx, 0.345, 7.80), Vector3(ww, 0.69, WALL_T), "stone_foundation", 4.0)
		_add_box_visual_only(_front_south_facade_group, "South1F_WinLintel_%d" % wi, Vector3(wcx, 3.845, 7.80), Vector3(ww, 0.71, WALL_T), "plaster_timber_cream", 4.0)
		_add_oak_mullion_window(_front_south_facade_group, "South1F_Win_%d" % wi, Vector3(wcx, 2.09, 7.80), ww, 2.80, true, false, 3, 2)
		# Planter box resting flush on Porch floor beneath window
		_mats.add_prop_cutout(_front_south_facade_group, "Porch1F_FlowerBox_%d" % wi, "prop_flower_box", Vector3(wcx, Y_FLOOR_1F, 8.28), 1.35, 0.62, 0.0, false, 0.0)

	# 1F Central Front Door Header (X in [-1.8, +1.8], Y 3.14..4.20) + Timber Arch Frame
	_add_box_visual_only(_front_south_facade_group, "South1F_DoorHeader", Vector3(0.0, 3.67, 7.80), Vector3(3.60, 1.06, WALL_T), "plaster_timber_cream", 4.0)
	_add_box_visual_only(_front_south_facade_group, "South1F_DoorArchBeam", Vector3(0.0, 3.22, 7.80), Vector3(4.00, 0.22, WALL_T + 0.14), "timber_beam_dark", 2.0)

	# Horizontal 2F Sill Belt Beam on South facade
	_add_box_visual_only(_front_south_facade_group, "South_BeltTimber", Vector3(0.0, Y_FLOOR_2F - 0.12, 7.80), Vector3(22.1, 0.24, WALL_T + 0.10), "timber_beam_dark", 4.0)

	# 2F South Wall (Y 4.20..7.00): 2F Balcony Door [-1.3,+1.3] + 4 big sunlit 2F windows
	var s2_piers := [[-11.0, -9.5], [-6.5, -5.5], [-2.5, -1.3], [1.3, 2.5], [5.5, 6.5], [9.5, 11.0]]
	for p2 in s2_piers:
		var x0 := float(p2[0])
		var x1 := float(p2[1])
		var pw := x1 - x0
		var pcx := (x0 + x1) * 0.5
		_add_box_visual_only(_front_south_facade_group, "South2F_Pier_%.1f" % pcx, Vector3(pcx, Y_FLOOR_2F + 1.40, 7.80), Vector3(pw, 2.80, WALL_T), "plaster_timber_cream", 4.0)
		_add_box_visual_only(_front_south_facade_group, "South2F_PierTrim_%.1f" % pcx, Vector3(pcx, Y_FLOOR_2F + 1.40, 7.80), Vector3(0.20, 2.80, WALL_T + 0.06), "timber_beam_dark", 2.0)

	var s2_wins := [[-9.5, -6.5], [-5.5, -2.5], [2.5, 5.5], [6.5, 9.5]]
	for w2i in range(s2_wins.size()):
		var wx0 := float(s2_wins[w2i][0])
		var wx1 := float(s2_wins[w2i][1])
		var ww := wx1 - wx0
		var wcx := (wx0 + wx1) * 0.5
		_add_box_visual_only(_front_south_facade_group, "South2F_WinApron_%d" % w2i, Vector3(wcx, Y_FLOOR_2F + 0.28, 7.80), Vector3(ww, 0.56, WALL_T), "plaster_warm_ochre", 4.0)
		_add_box_visual_only(_front_south_facade_group, "South2F_WinLintel_%d" % w2i, Vector3(wcx, Y_FLOOR_2F + 2.58, 7.80), Vector3(ww, 0.44, WALL_T), "plaster_timber_cream", 4.0)
		_add_oak_mullion_window(_front_south_facade_group, "South2F_Win_%d" % w2i, Vector3(wcx, Y_FLOOR_2F + 1.46, 7.80), ww, 1.80, true, false, 3, 2)

	_add_box_visual_only(_front_south_facade_group, "South2F_DoorLintel", Vector3(0.0, Y_FLOOR_2F + 2.62, 7.80), Vector3(2.60, 0.36, WALL_T), "plaster_timber_cream", 4.0)
	_add_box_visual_only(_front_south_facade_group, "South_TopEaveBeam", Vector3(0.0, Y_EAVE - 0.12, 7.80), Vector3(22.1, 0.24, WALL_T + 0.10), "timber_beam_dark", 4.0)

	# South Covered Porch Columns, Porch Awning/2F Balcony Deck & Railing, Tavern Hanging Sign & Outdoor Lanterns
	for cx in [-10.5, -6.5, -2.4, 2.4, 6.5, 10.5]:
		_mats.add_textured_box(_front_south_facade_group, "PorchCol_Base_%.1f" % cx, Vector3(cx, Y_FLOOR_1F + 0.26, 10.32), Vector3(0.42, 0.52, 0.42), "stone_foundation", 2.0, Color.WHITE, true, LAYER_SOLID)
		_mats.add_textured_box(_front_south_facade_group, "PorchCol_Post_%.1f" % cx, Vector3(cx, 2.26, 10.32), Vector3(0.28, 3.48, 0.28), "timber_beam_dark", 2.0, Color.WHITE, true, LAYER_SOLID)
		_add_box_visual_only(_front_south_facade_group, "PorchCol_Cap_%.1f" % cx, Vector3(cx, 3.92, 10.32), Vector3(0.42, 0.20, 0.42), "wood_oak_furniture", 2.0)

	# Porch Ceiling / 2F South Balcony Deck (visual inside FrontSouthFacadeGroup)
	_add_box_visual_only(_front_south_facade_group, "Porch1F_CeilingBeamFront", Vector3(0.0, 3.96, 10.32), Vector3(22.0, 0.28, 0.32), "timber_beam_dark", 4.0)
	_add_box_visual_only(_front_south_facade_group, "Porch1F_WingRoofW", Vector3(-8.75, 4.10, 9.30), Vector3(4.50, 0.24, 2.60), "roof_terracotta", 4.0)
	_add_box_visual_only(_front_south_facade_group, "Porch1F_WingRoofE", Vector3(8.75, 4.10, 9.30), Vector3(4.50, 0.24, 2.60), "roof_terracotta", 4.0)
	_add_box_visual_only(_front_south_facade_group, "Balcony2F_SouthDeck", Vector3(0.0, Y_FLOOR_2F - 0.12, 9.20), Vector3(13.0, 0.24, 2.40), "wood_deck_bridge", 4.0)
	_add_balustrade_run(_front_south_facade_group, "Balcony2F_SouthRailS", Vector3(-6.45, Y_FLOOR_2F, 10.34), Vector3(6.45, Y_FLOOR_2F, 10.34), 1.05, false)
	_add_balustrade_run(_front_south_facade_group, "Balcony2F_SouthRailW", Vector3(-6.45, Y_FLOOR_2F, 10.34), Vector3(-6.45, Y_FLOOR_2F, 8.05), 1.05, false)
	_add_balustrade_run(_front_south_facade_group, "Balcony2F_SouthRailE", Vector3(6.45, Y_FLOOR_2F, 10.34), Vector3(6.45, Y_FLOOR_2F, 8.05), 1.05, false)

	# Glowing Tavern Hanging Sign & Outdoor Lanterns on Porch
	_add_box_visual_only(_front_south_facade_group, "TavernSignBracket", Vector3(2.40, 3.45, 10.68), Vector3(0.10, 0.10, 0.72), "timber_beam_dark", 1.0)
	_mats.add_prop_cutout(_front_south_facade_group, "TavernHangingSign", "prop_sign_tavern", Vector3(2.40, 2.22, 10.95), 1.55, 1.18, 0.0, false, 0.45)
	for px_l in [-2.35, 2.35, -6.50, 6.50]:
		_add_wall_lamp(_front_south_facade_group, "PorchLamp_%.1f" % px_l, Vector3(px_l, 2.65, 10.42), Vector3(0.0, 0.0, 1.0), 1.35, 8.5, false)
	for b_fl in [-4.5, 4.5]:
		_mats.add_prop_cutout(_front_south_facade_group, "Balcony2F_Flower_%.1f" % b_fl, "prop_flower_box", Vector3(b_fl, Y_FLOOR_2F, 10.06), 1.15, 0.56, 0.0, false, 0.0)

	# ---- B. REAR NORTH CANYON WALL (Z_local = -7.8, world Z = -22.2..-21.8) ----
	# 3 Colossal 4.0m x 3.2m floor-to-ceiling canyon windows: [-6.2,-2.2], [+2.2,+6.2], [+6.6,+10.6] + 3.2m Door [-1.6,+1.6]
	var n_piers := [[-11.0, -6.2], [-2.2, -1.6], [1.6, 2.2], [6.2, 6.6], [10.6, 11.0]]
	for np in n_piers:
		var x0 := float(np[0])
		var x1 := float(np[1])
		var pw := x1 - x0
		var pcx := (x0 + x1) * 0.5
		if x0 < -10.5:
			# West stairwell pier: lower solid + large stairwell window [-10.2, -6.8] above stair landing!
			_mats.add_textured_box(_persistent_group, "North1F_StairWallLow", Vector3(-8.60, 0.95, -7.80), Vector3(4.80, 1.90, WALL_T), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
			_mats.add_textured_box(_persistent_group, "North1F_StairWallPierL", Vector3(-10.60, 3.05, -7.80), Vector3(0.80, 2.30, WALL_T), "plaster_timber_cream", 4.0, Color.WHITE, true, LAYER_SOLID)
			_mats.add_textured_box(_persistent_group, "North1F_StairWallPierR", Vector3(-6.50, 3.05, -7.80), Vector3(0.60, 2.30, WALL_T), "plaster_timber_cream", 4.0, Color.WHITE, true, LAYER_SOLID)
			_add_oak_mullion_window(_persistent_group, "North1F_StairWin", Vector3(-8.50, 2.95, -7.80), 3.40, 2.10, true, true, 3, 2)
		else:
			_mats.add_textured_box(_persistent_group, "North1F_Pier_%.1f" % pcx, Vector3(pcx, 2.10, -7.80), Vector3(pw, 4.16, WALL_T), "plaster_timber_cream", 4.0, Color.WHITE, true, LAYER_SOLID)
			_add_box_visual_only(_persistent_group, "North1F_PierTrim_%.1f" % pcx, Vector3(pcx, 2.10, -7.80), Vector3(minf(pw, 0.24), 4.16, WALL_T + 0.08), "timber_beam_dark", 2.0)

	var n_wins := [[-6.2, -2.2], [2.2, 6.2], [6.6, 10.6]]
	for nwi in range(n_wins.size()):
		var nx0 := float(n_wins[nwi][0])
		var nx1 := float(n_wins[nwi][1])
		var nww := nx1 - nx0
		var nwcx := (nx0 + nx1) * 0.5
		_mats.add_textured_box(_persistent_group, "North1F_Curb_%d" % nwi, Vector3(nwcx, 0.12, -7.80), Vector3(nww, 0.24, WALL_T), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
		_mats.add_textured_box(_persistent_group, "North1F_Lintel_%d" % nwi, Vector3(nwcx, 3.82, -7.80), Vector3(nww, 0.76, WALL_T), "plaster_timber_cream", 4.0, Color.WHITE, true, LAYER_SOLID)
		_add_oak_mullion_window(_persistent_group, "North1F_CanyonWin_%d" % nwi, Vector3(nwcx, 1.84, -7.80), nww, 3.20, true, true, 4, 2)

	_mats.add_textured_box(_persistent_group, "North1F_DoorHeader", Vector3(0.0, 3.72, -7.80), Vector3(3.20, 0.96, WALL_T), "plaster_timber_cream", 4.0, Color.WHITE, true, LAYER_SOLID)
	_add_box_visual_only(_persistent_group, "North1F_DoorArchBeam", Vector3(0.0, 3.30, -7.80), Vector3(3.60, 0.20, WALL_T + 0.14), "timber_beam_dark", 2.0)
	_add_box_visual_only(_persistent_group, "North_BeltTimber", Vector3(0.0, Y_FLOOR_2F - 0.12, -7.80), Vector3(22.1, 0.24, WALL_T + 0.10), "timber_beam_dark", 4.0)

	# 2F North Wall (Y 4.20..7.00): Stair/Corner solid [-11.0, -6.2], Canyon Win [-6.2, -2.2], Door [-1.8, +1.8], Canyon Win [+2.2, +6.2], East Win [+6.8, +10.2]
	var n2_piers := [[-11.0, -6.2], [-2.2, -1.8], [1.8, 2.2], [6.2, 6.8], [10.2, 11.0]]
	for np2 in n2_piers:
		var x0 := float(np2[0])
		var x1 := float(np2[1])
		var pw := x1 - x0
		var pcx := (x0 + x1) * 0.5
		_mats.add_textured_box(_persistent_group, "North2F_Pier_%.1f" % pcx, Vector3(pcx, Y_FLOOR_2F + 1.40, -7.80), Vector3(pw, 2.80, WALL_T), "plaster_timber_cream", 4.0, Color.WHITE, true, LAYER_SOLID)
		_add_box_visual_only(_persistent_group, "North2F_PierTrim_%.1f" % pcx, Vector3(pcx, Y_FLOOR_2F + 1.40, -7.80), Vector3(minf(pw, 0.22), 2.80, WALL_T + 0.06), "timber_beam_dark", 2.0)

	var n2_wins := [[-6.2, -2.2], [2.2, 6.2], [6.8, 10.2]]
	for n2i in range(n2_wins.size()):
		var wx0 := float(n2_wins[n2i][0])
		var wx1 := float(n2_wins[n2i][1])
		var ww := wx1 - wx0
		var wcx := (wx0 + wx1) * 0.5
		_mats.add_textured_box(_persistent_group, "North2F_WinApron_%d" % n2i, Vector3(wcx, Y_FLOOR_2F + 0.18, -7.80), Vector3(ww, 0.36, WALL_T), "tavern_wood_wainscot", 4.0, Color.WHITE, true, LAYER_SOLID)
		_mats.add_textured_box(_persistent_group, "North2F_WinLintel_%d" % n2i, Vector3(wcx, Y_FLOOR_2F + 2.60, -7.80), Vector3(ww, 0.40, WALL_T), "plaster_timber_cream", 4.0, Color.WHITE, true, LAYER_SOLID)
		_add_oak_mullion_window(_persistent_group, "North2F_Win_%d" % n2i, Vector3(wcx, Y_FLOOR_2F + 1.38, -7.80), ww, 2.04, true, true, 3, 2)

	_mats.add_textured_box(_persistent_group, "North2F_DoorLintel", Vector3(0.0, Y_FLOOR_2F + 2.62, -7.80), Vector3(3.60, 0.36, WALL_T), "plaster_timber_cream", 4.0, Color.WHITE, true, LAYER_SOLID)
	_add_box_visual_only(_persistent_group, "North_TopEaveBeam", Vector3(0.0, Y_EAVE - 0.12, -7.80), Vector3(22.1, 0.24, WALL_T + 0.10), "timber_beam_dark", 4.0)

	# ---- C. EAST & WEST SIDE WALLS + GABLE TRIANGLES (X_local = +/- 10.8, 100% ALWAYS VISIBLE) ----
	for sgn: float in [-1.0, 1.0]:
		var wx: float = sgn * 10.80
		var side_tag := "E" if sgn > 0.0 else "W"
		# 1F stone plinth + cream plaster + interior oak wainscot
		_mats.add_textured_box(_persistent_group, "Wall%s_1F_Plinth" % side_tag, Vector3(wx, 0.38, 0.0), Vector3(WALL_T, 0.76, 15.20), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
		_mats.add_textured_box(_persistent_group, "Wall%s_1F_Upper" % side_tag, Vector3(wx, 2.48, 0.0), Vector3(WALL_T, 3.44, 15.20), "plaster_timber_cream", 4.0, Color.WHITE, true, LAYER_SOLID)
		_add_box_visual_only(_persistent_group, "Wall%s_1F_Wainscot" % side_tag, Vector3(wx - sgn * 0.22, 0.72, 0.0), Vector3(0.06, 1.36, 15.10), "tavern_wood_wainscot", 4.0)

		# 2F Side Wall with 2 warm side windows (Z = -4.2 and Z = +3.8)
		var side2_piers := [[-7.6, -5.6], [-2.8, 2.4], [5.2, 7.6]]
		for sp2 in side2_piers:
			var z0 := float(sp2[0])
			var z1 := float(sp2[1])
			var pd := z1 - z0
			var pcz := (z0 + z1) * 0.5
			_mats.add_textured_box(_persistent_group, "Wall%s_2F_Pier_%.1f" % [side_tag, pcz], Vector3(wx, Y_FLOOR_2F + 1.40, pcz), Vector3(WALL_T, 2.80, pd), "plaster_timber_cream", 4.0, Color.WHITE, true, LAYER_SOLID)
		for sz_w in [[-5.6, -2.8], [2.4, 5.2]]:
			var z0 := float(sz_w[0])
			var z1 := float(sz_w[1])
			var wd := z1 - z0
			var wcz := (z0 + z1) * 0.5
			_mats.add_textured_box(_persistent_group, "Wall%s_2F_Apron_%.1f" % [side_tag, wcz], Vector3(wx, Y_FLOOR_2F + 0.32, wcz), Vector3(WALL_T, 0.64, wd), "plaster_warm_ochre", 4.0, Color.WHITE, true, LAYER_SOLID)
			_mats.add_textured_box(_persistent_group, "Wall%s_2F_Lintel_%.1f" % [side_tag, wcz], Vector3(wx, Y_FLOOR_2F + 2.58, wcz), Vector3(WALL_T, 0.44, wd), "plaster_timber_cream", 4.0, Color.WHITE, true, LAYER_SOLID)
			_add_oak_mullion_window(_persistent_group, "Wall%s_2F_Win_%.1f" % [side_tag, wcz], Vector3(wx, Y_FLOOR_2F + 1.48, wcz), wd, 1.68, false, true, 2, 2)

		# Half-timber exterior/interior belt & vertical framing posts on East/West walls
		_add_box_visual_only(_persistent_group, "Wall%s_Belt2F" % side_tag, Vector3(wx, Y_FLOOR_2F - 0.12, 0.0), Vector3(WALL_T + 0.08, 0.24, 15.20), "timber_beam_dark", 4.0)
		_add_box_visual_only(_persistent_group, "Wall%s_BeltEave" % side_tag, Vector3(wx, Y_EAVE - 0.12, 0.0), Vector3(WALL_T + 0.08, 0.24, 15.20), "timber_beam_dark", 4.0)
		for pz in [-6.8, -3.4, 0.0, 3.4, 6.8]:
			_add_box_visual_only(_persistent_group, "Wall%s_TimberPost_%.1f" % [side_tag, pz], Vector3(wx, Y_EAVE * 0.5, pz), Vector3(WALL_T + 0.08, Y_EAVE, 0.24), "timber_beam_dark", 2.0)

		# Triangular Gable Masonry Peak rising Y_EAVE (7.00) -> Y_PEAK (9.00)
		_build_gable_prism(_persistent_group, "Wall%s_GablePeak" % side_tag, wx, WALL_T, 16.0, Y_EAVE, Y_PEAK)


func _build_gable_prism(parent: Node3D, gname: String, center_x: float, thick_x: float, base_z: float, y_base: float, y_peak: float) -> void:
	var hx := thick_x * 0.5
	var hz := base_z * 0.5
	var h := y_peak - y_base
	var tile := 4.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# +X face (CW from +X: (-hz,0) -> (0,h) -> (+hz,0))
	_emit_tri(st, Vector3(hx, 0.0, -hz), Vector3(hx, h, 0.0), Vector3(hx, 0.0, hz), Vector3(1, 0, 0),
		Vector2(0.0, h / tile), Vector2(hz / tile, 0.0), Vector2(base_z / tile, h / tile))
	# -X face (CW from -X: (+hz,0) -> (0,h) -> (-hz,0))
	_emit_tri(st, Vector3(-hx, 0.0, hz), Vector3(-hx, h, 0.0), Vector3(-hx, 0.0, -hz), Vector3(-1, 0, 0),
		Vector2(0.0, h / tile), Vector2(hz / tile, 0.0), Vector2(base_z / tile, h / tile))
	# Sloped top edges + bottom cap
	var n_pz := Vector3(0.0, hz, h).normalized()
	var n_nz := Vector3(0.0, hz, -h).normalized()
	_emit_quad(st, Vector3(-hx, 0.0, hz), Vector3(-hx, h, 0.0), Vector3(hx, h, 0.0), Vector3(hx, 0.0, hz), n_pz,
		Vector2(0, 1), Vector2(0, 0), Vector2(0.2, 0), Vector2(0.2, 1))
	_emit_quad(st, Vector3(hx, 0.0, -hz), Vector3(hx, h, 0.0), Vector3(-hx, h, 0.0), Vector3(-hx, 0.0, -hz), n_nz,
		Vector2(0, 1), Vector2(0, 0), Vector2(0.2, 0), Vector2(0.2, 1))
	_emit_quad(st, Vector3(-hx, 0.0, -hz), Vector3(hx, 0.0, -hz), Vector3(hx, 0.0, hz), Vector3(-hx, 0.0, hz), Vector3(0, -1, 0),
		Vector2(0, 0), Vector2(0.2, 0), Vector2(0.2, 4.0), Vector2(0, 4.0))

	st.generate_tangents()
	var mesh := st.commit()
	if mesh != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, _mats.get_world_mat("plaster_timber_cream", Vector2.ONE, Color.WHITE, false, false))
	var mi := MeshInstance3D.new()
	mi.name = gname
	mi.mesh = mesh
	mi.position = Vector3(center_x, y_base, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)


func _emit_tri(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, nrm: Vector3, uv0: Vector2, uv1: Vector2, uv2: Vector2) -> void:
	st.set_normal(nrm)
	st.set_uv(uv0)
	st.add_vertex(p0)
	st.set_normal(nrm)
	st.set_uv(uv1)
	st.add_vertex(p1)
	st.set_normal(nrm)
	st.set_uv(uv2)
	st.add_vertex(p2)


func _emit_quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, nrm: Vector3, uv0: Vector2, uv1: Vector2, uv2: Vector2, uv3: Vector2) -> void:
	_emit_tri(st, p0, p1, p2, nrm, uv0, uv1, uv2)
	_emit_tri(st, p0, p2, p3, nrm, uv0, uv2, uv3)


func _build_all_automatic_doors() -> void:
	# 1. Front 1F Double-Leaf Arched Oak Doors (3.6m wide at world (0.0, 2.44, -6.0)) -> inside FrontSouthFacadeGroup
	_add_auto_door(_front_south_facade_group, "Door1F_FrontSouth", Vector3(0.0, Y_FLOOR_1F, 7.80), 3.60, 3.10, true, -1.0)
	# 2. Rear 1F Double-Leaf Canyon Doors (3.2m wide at world (0.0, 2.44, -22.0)) -> Persistent
	_add_auto_door(_persistent_group, "Door1F_RearNorth", Vector3(0.0, Y_FLOOR_1F, -7.80), 3.20, 3.20, false, -1.0)
	# 3. North 2F Canyon Terrace Door (3.6m wide at world (0.0, 6.60, -22.0)) -> Persistent
	_add_auto_door(_persistent_group, "Door2F_NorthTerrace", Vector3(0.0, Y_FLOOR_2F, -7.80), 3.60, 2.44, false, -1.0)
	# 4. South 2F Plaza Balcony Door (2.6m wide at world (0.0, 6.60, -6.0)) -> inside FrontSouthFacadeGroup
	_add_auto_door(_front_south_facade_group, "Door2F_SouthBalcony", Vector3(0.0, Y_FLOOR_2F, 7.80), 2.60, 2.44, true, 1.0)


func _add_auto_door(
	vis_parent: Node3D,
	dname: String,
	local_base_center: Vector3,
	width_m: float,
	height_m: float,
	on_south_wall: bool,
	swing_z_sign: float
) -> void:
	var root := Node3D.new()
	root.name = dname
	root.position = local_base_center
	vis_parent.add_child(root)

	var leaf_w := width_m * 0.5 - 0.03
	var leaf_h := height_m - 0.04
	var leaf_t := 0.10

	# Left & right hinge pivots at outer jamb edges
	var piv_l := Node3D.new()
	piv_l.name = "HingeL"
	piv_l.position = Vector3(-width_m * 0.5 + 0.02, 0.0, 0.0)
	root.add_child(piv_l)
	_add_panel_box(piv_l, "LeafL", Vector3(leaf_w * 0.5, leaf_h * 0.5, 0.0), Vector3(leaf_w, leaf_h, leaf_t), "door_oak_arched", leaf_w, leaf_h)

	var piv_r := Node3D.new()
	piv_r.name = "HingeR"
	piv_r.position = Vector3(width_m * 0.5 - 0.02, 0.0, 0.0)
	root.add_child(piv_r)
	_add_panel_box(piv_r, "LeafR", Vector3(-leaf_w * 0.5, leaf_h * 0.5, 0.0), Vector3(leaf_w, leaf_h, leaf_t), "door_oak_arched", leaf_w, leaf_h)

	# Door frame jambs (visual only so zero snagging)
	for sgn in [-1.0, 1.0]:
		_add_box_visual_only(root, "DoorJamb_%d" % int(sgn), Vector3(sgn * (width_m * 0.5 + 0.09), height_m * 0.5, 0.0), Vector3(0.18, height_m, WALL_T + 0.08), "timber_beam_dark", 2.0)

	# Gentle closed-door physics blocker (only blocks when open_ratio < 0.15 so approach auto-opens smoothly!)
	var closed_body := StaticBody3D.new()
	closed_body.name = dname + "_ClosedCol"
	closed_body.collision_layer = LAYER_SOLID
	closed_body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(width_m - 0.20, height_m, 0.24)
	cs.shape = bx
	cs.position = local_base_center + Vector3(0.0, height_m * 0.5, 0.0)
	closed_body.add_child(cs)
	_root.add_child(closed_body)

	_doors.append({
		"id": dname,
		"world_pos": _to_world(local_base_center),
		"piv_l": piv_l,
		"piv_r": piv_r,
		"closed_body": closed_body,
		"swing_sign": swing_z_sign,
		"on_south_wall": on_south_wall,
		"open_ratio": 0.0,
		"is_open": false,
	})


func _build_roof_trusses_and_shell() -> void:
	# Exposed Dark-Walnut Timber Roof Trusses (STAY 100% VISIBLE inside PersistentStructureGroup!)
	var truss_xs := [-7.2, -3.6, 0.0, 3.6, 7.2]
	var half_span_z := 7.65
	var slope_len := sqrt(half_span_z * half_span_z + (Y_PEAK - Y_EAVE) * (Y_PEAK - Y_EAVE))
	var slope_deg := rad_to_deg(atan2(Y_PEAK - Y_EAVE, half_span_z))

	for tx in truss_xs:
		# Horizontal tie beam across full span at Y_EAVE - 0.10
		_add_box_visual_only(_persistent_group, "TrussTie_%.1f" % tx, Vector3(tx, Y_EAVE - 0.08, 0.0), Vector3(0.22, 0.26, 15.20), "timber_beam_dark", 4.0)
		# Central King Post from tie beam to ridge peak
		_add_box_visual_only(_persistent_group, "TrussKing_%.1f" % tx, Vector3(tx, (Y_EAVE + Y_PEAK) * 0.5, 0.0), Vector3(0.22, Y_PEAK - Y_EAVE, 0.24), "timber_beam_dark", 2.0)
		# Sloped rafters (South & North slopes)
		for sgn in [-1.0, 1.0]:
			var r_mid := Vector3(tx, (Y_EAVE + Y_PEAK) * 0.5, sgn * half_span_z * 0.5)
			var rafter := _add_box_visual_only(_persistent_group, "TrussRafter_%.1f_%d" % [tx, int(sgn)], r_mid, Vector3(0.20, 0.24, slope_len), "timber_beam_dark", 4.0)
			rafter.rotation_degrees.x = sgn * slope_deg
			# Diagonal queen/king struts from king post base up to mid-rafter
			var strut := _add_box_visual_only(_persistent_group, "TrussStrut_%.1f_%d" % [tx, int(sgn)], Vector3(tx, Y_EAVE + 0.52, sgn * 2.15), Vector3(0.16, 0.18, 2.85), "timber_beam_dark", 2.0)
			strut.rotation_degrees.x = -sgn * 28.0
			# Wall knee braces connecting North/South upper piers to tie beam
			var knee := _add_box_visual_only(_persistent_group, "TrussKnee_%.1f_%d" % [tx, int(sgn)], Vector3(tx, Y_EAVE - 0.65, sgn * 6.95), Vector3(0.18, 0.18, 1.55), "timber_beam_dark", 2.0)
			knee.rotation_degrees.x = sgn * 45.0

	# Continuous Ridge Beam & Longitudinal Purlins + Festive Windbell Pennants under ridge
	_add_box_visual_only(_persistent_group, "RoofRidgeTimber", Vector3(0.0, Y_PEAK - 0.10, 0.0), Vector3(22.2, 0.30, 0.28), "timber_beam_dark", 4.0)
	for pz in [-3.8, 3.8]:
		_add_box_visual_only(_persistent_group, "RoofPurlin_%.1f" % pz, Vector3(0.0, (Y_EAVE + Y_PEAK) * 0.5 - 0.04, pz), Vector3(21.6, 0.22, 0.22), "timber_beam_dark", 4.0)
	for px in [-5.4, -1.8, 1.8, 5.4]:
		_mats.add_prop_cutout(_persistent_group, "AtriumPennant_%.1f" % px, "prop_pennant_banner", Vector3(px, Y_EAVE - 0.72, 0.0), 2.40, 0.68, 0.0, false, 0.0)

	# Split roof cleanly into North Slope (UpperRoofGroup, visible inside unless camera is outside North looking South)
	# and South Slope (FrontSouthFacadeGroup, hides cleanly when looking North from outside South).
	# Each slope includes an outer terracotta roof AND a warm oak-planked interior ceiling underside!
	var over_w := 23.8
	var over_hz := 8.90
	var eave_drop_y := Y_EAVE - (over_hz - 8.0) * ((Y_PEAK - Y_EAVE) / 8.0)
	var rise_h := Y_PEAK - eave_drop_y
	var r_slope_len := sqrt(over_hz * over_hz + rise_h * rise_h)
	var tile := 4.0
	var uw := over_w / tile
	var vs := r_slope_len / tile
	var hw := over_w * 0.5
	var in_hw := 10.90
	var in_uw := (in_hw * 2.0) / 3.5
	var in_vs := sqrt(8.2 * 8.2 + (Y_PEAK - Y_EAVE) * (Y_PEAK - Y_EAVE)) / 3.5
	var ceil_off := -0.02
	var ext_off := 0.16

	# --- North Roof Slope (Z_local <= +0.15) -> _upper_roof_group ---
	var st_nr := SurfaceTool.new()
	st_nr.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_nz := Vector3(0.0, over_hz, -rise_h).normalized()
	_emit_quad(st_nr, Vector3(hw, eave_drop_y + ext_off, -over_hz), Vector3(hw, Y_PEAK + ext_off, 0.15), Vector3(-hw, Y_PEAK + ext_off, 0.15), Vector3(-hw, eave_drop_y + ext_off, -over_hz),
		n_nz, Vector2(0.0, vs), Vector2(0.0, 0.0), Vector2(uw, 0.0), Vector2(uw, vs))
	st_nr.generate_tangents()
	var nr_mesh := st_nr.commit()
	if nr_mesh != null and nr_mesh.get_surface_count() > 0:
		nr_mesh.surface_set_material(0, _mats.get_world_mat("roof_terracotta", Vector2.ONE, Color.WHITE, false, false))
	var nr_mi := MeshInstance3D.new()
	nr_mi.name = "NorthTerracottaRoofSlope"
	nr_mi.mesh = nr_mesh
	nr_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	nr_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	_upper_roof_group.add_child(nr_mi)

	var st_nc := SurfaceTool.new()
	st_nc.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_in_n := Vector3(0.0, -8.1, 2.0).normalized()
	_emit_quad(st_nc, Vector3(in_hw, Y_EAVE + ceil_off, -8.10), Vector3(-in_hw, Y_EAVE + ceil_off, -8.10), Vector3(-in_hw, Y_PEAK + ceil_off, 0.15), Vector3(in_hw, Y_PEAK + ceil_off, 0.15),
		n_in_n, Vector2(0.0, in_vs), Vector2(in_uw, in_vs), Vector2(in_uw, 0.0), Vector2(0.0, 0.0))
	st_nc.generate_tangents()
	var nc_mesh := st_nc.commit()
	if nc_mesh != null and nc_mesh.get_surface_count() > 0:
		nc_mesh.surface_set_material(0, _mats.get_world_mat("wood_planks_oak", Vector2.ONE, Color(0.95, 0.88, 0.78), false, false))
	var nc_mi := MeshInstance3D.new()
	nc_mi.name = "NorthOakCeilingPlanks"
	nc_mi.mesh = nc_mesh
	nc_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	nc_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	_upper_roof_group.add_child(nc_mi)

	_add_box_visual_only(_upper_roof_group, "RoofRidgeCap", Vector3(0.0, Y_PEAK + ext_off + 0.06, 0.0), Vector3(24.0, 0.22, 0.44), "roof_terracotta", 4.0)
	_add_box_visual_only(_upper_roof_group, "RoofEaveFascia_N", Vector3(0.0, eave_drop_y + ext_off - 0.02, -over_hz), Vector3(24.0, 0.22, 0.16), "timber_beam_dark", 4.0)

	# --- South Roof Slope (Z_local >= -0.15) -> _front_south_facade_group ---
	var st_sr := SurfaceTool.new()
	st_sr.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_pz := Vector3(0.0, over_hz, rise_h).normalized()
	_emit_quad(st_sr, Vector3(-hw, eave_drop_y + ext_off, over_hz), Vector3(-hw, Y_PEAK + ext_off, -0.15), Vector3(hw, Y_PEAK + ext_off, -0.15), Vector3(hw, eave_drop_y + ext_off, over_hz),
		n_pz, Vector2(0.0, vs), Vector2(0.0, 0.0), Vector2(uw, 0.0), Vector2(uw, vs))
	st_sr.generate_tangents()
	var sr_mesh := st_sr.commit()
	if sr_mesh != null and sr_mesh.get_surface_count() > 0:
		sr_mesh.surface_set_material(0, _mats.get_world_mat("roof_terracotta", Vector2.ONE, Color.WHITE, false, false))
	var sr_mi := MeshInstance3D.new()
	sr_mi.name = "SouthTerracottaRoofSlope"
	sr_mi.mesh = sr_mesh
	sr_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sr_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	_front_south_facade_group.add_child(sr_mi)

	var st_sc := SurfaceTool.new()
	st_sc.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_in_s := Vector3(0.0, -8.1, -2.0).normalized()
	_emit_quad(st_sc, Vector3(-in_hw, Y_EAVE + ceil_off, 8.10), Vector3(in_hw, Y_EAVE + ceil_off, 8.10), Vector3(in_hw, Y_PEAK + ceil_off, -0.15), Vector3(-in_hw, Y_PEAK + ceil_off, -0.15),
		n_in_s, Vector2(0.0, in_vs), Vector2(in_uw, in_vs), Vector2(in_uw, 0.0), Vector2(0.0, 0.0))
	st_sc.generate_tangents()
	var sc_mesh := st_sc.commit()
	if sc_mesh != null and sc_mesh.get_surface_count() > 0:
		sc_mesh.surface_set_material(0, _mats.get_world_mat("wood_planks_oak", Vector2.ONE, Color(0.95, 0.88, 0.78), false, false))
	var sc_mi := MeshInstance3D.new()
	sc_mi.name = "SouthOakCeilingPlanks"
	sc_mi.mesh = sc_mesh
	sc_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sc_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	_front_south_facade_group.add_child(sc_mi)

	_add_box_visual_only(_front_south_facade_group, "RoofEaveFascia_S", Vector3(0.0, eave_drop_y + ext_off - 0.02, over_hz), Vector3(24.0, 0.22, 0.16), "timber_beam_dark", 4.0)


func _build_chandeliers_and_lighting() -> void:
	# 3 Pixel-Textured Oak & Brass Suspended Chandeliers at world Y = 7.20m (Y_local = 4.80m)
	var chan_y := 4.80
	for cx: float in [-4.8, 0.0, 4.8]:
		var holder := Node3D.new()
		holder.name = "GrandChandelier_%.1f" % cx
		holder.position = Vector3(cx, chan_y, 0.0)
		_persistent_group.add_child(holder)

		# Pixel-textured dark-oak / iron suspension rod + forged collar bands
		var chain_h := Y_PEAK - 0.25 - chan_y
		_add_box_visual_only(holder, "ChainRod", Vector3(0.0, chain_h * 0.5, 0.0), Vector3(0.08, chain_h, 0.08), "timber_beam_dark", 1.5, Color(0.65, 0.60, 0.56))
		for cy_off: float in [0.45, 1.55, 2.75]:
			_add_box_visual_only(holder, "ChainRing_%.1f" % cy_off, Vector3(0.0, cy_off, 0.0), Vector3(0.16, 0.10, 0.16), "wood_oak_furniture", 1.2, Color(1.18, 0.96, 0.52))

		# Stepped pixel-textured carved oak & warm-brass octagonal hub
		_add_box_visual_only(holder, "HubMain", Vector3(0.0, 0.02, 0.0), Vector3(0.46, 0.16, 0.46), "wood_oak_furniture", 1.5, Color(1.06, 0.94, 0.74))
		var hub_rot := _add_box_visual_only(holder, "HubDiag", Vector3(0.0, 0.02, 0.0), Vector3(0.46, 0.14, 0.46), "timber_beam_dark", 1.5)
		hub_rot.rotation_degrees.y = 45.0
		_add_box_visual_only(holder, "HubBrassRing", Vector3(0.0, -0.09, 0.0), Vector3(0.30, 0.08, 0.30), "wood_oak_furniture", 1.2, Color(1.25, 1.02, 0.52))
		_add_box_visual_only(holder, "HubFinial", Vector3(0.0, -0.19, 0.0), Vector3(0.16, 0.14, 0.16), "timber_beam_dark", 1.2)

		var n_arms := 6
		var ring_r := 1.05
		for ai in range(n_arms):
			var ang := float(ai) * TAU / float(n_arms)
			var arm_dir := Vector3(cos(ang), 0.0, sin(ang))
			var arm_yaw := rad_to_deg(atan2(arm_dir.x, arm_dir.z))
			var arm := _add_box_visual_only(holder, "Arm_%d" % ai, arm_dir * (ring_r * 0.5), Vector3(0.08, 0.08, ring_r), "timber_beam_dark", 1.5)
			arm.rotation_degrees.y = arm_yaw

			var rim := _add_box_visual_only(holder, "WheelRim_%d" % ai, arm_dir * ring_r, Vector3(1.12, 0.15, 0.11), "wood_oak_furniture", 1.5, Color(1.02, 0.92, 0.76))
			rim.rotation_degrees.y = arm_yaw

			var stud := _add_box_visual_only(holder, "WheelStud_%d" % ai, arm_dir * ring_r, Vector3(0.18, 0.18, 0.18), "timber_beam_dark", 1.2)
			stud.rotation_degrees.y = arm_yaw

			# Glowing lantern candles around the oak wheel
			_mats.add_prop_cutout(holder, "Lantern_%d" % ai, "prop_lantern_warm", arm_dir * ring_r + Vector3(0.0, 0.08, 0.0), 0.36, 0.44, 0.0, true, 1.65)

		# Warm golden chandelier pool light
		var cl := OmniLight3D.new()
		cl.name = "ChandelierOmni"
		cl.position = Vector3(0.0, -0.35, 0.0)
		cl.light_color = Color("#FFD48C")
		cl.light_energy = 2.15
		cl.omni_range = 14.5
		cl.omni_attenuation = 1.15
		cl.shadow_enabled = false
		holder.add_child(cl)

	# Warm Interior Wall Sconces & Sunlight Fill Pools on 1F & 2F (zero dark corners!)
	_add_wall_lamp(_persistent_group, "Sconce1F_NorthL", Vector3(-4.2, 2.85, -7.52), Vector3(0.0, 0.0, 1.0), 1.15, 8.0, false)
	_add_wall_lamp(_persistent_group, "Sconce1F_NorthR", Vector3(4.2, 2.85, -7.52), Vector3(0.0, 0.0, 1.0), 1.15, 8.0, false)
	_add_wall_lamp(_persistent_group, "Sconce1F_WestStage", Vector3(-10.52, 2.65, 6.10), Vector3(1.0, 0.0, 0.0), 1.25, 7.5, false)
	_add_wall_lamp(_persistent_group, "Sconce1F_EastBarN", Vector3(10.52, 2.65, -4.6), Vector3(-1.0, 0.0, 0.0), 1.25, 8.0, false)
	_add_wall_lamp(_persistent_group, "Sconce1F_EastBarS", Vector3(10.52, 2.65, 4.6), Vector3(-1.0, 0.0, 0.0), 1.25, 8.0, false)
	_add_wall_lamp(_persistent_group, "Sconce2F_NorthW", Vector3(-6.4, Y_FLOOR_2F + 2.05, -7.52), Vector3(0.0, 0.0, 1.0), 1.15, 8.0, false)
	_add_wall_lamp(_persistent_group, "Sconce2F_NorthE", Vector3(6.4, Y_FLOOR_2F + 2.05, -7.52), Vector3(0.0, 0.0, 1.0), 1.15, 8.0, false)


func _build_grand_nw_staircase() -> void:
	# Flight 1: West wall X_local in [-10.4, -7.8], Z_local +1.00 (world -13.0) -> -5.00 (world -19.0), Y 0.04 -> 2.12 (world 4.52)
	# Corner Landing: X_local in [-10.4, -8.2], Z_local in [-7.60, -5.00], Y 2.12 (world 4.52)
	# Flight 2: North wall Z_local in [-7.60, -5.00], X_local -8.20 -> -4.80, Y 2.12 -> 4.20 (world 6.60)
	var y_mid := (Y_FLOOR_1F + Y_FLOOR_2F) * 0.5  # 2.12m (world 4.52m)

	# Flight 1 Steps (10 oak treads climbing -Z)
	var f1_z0 := 1.00
	var f1_z1 := -5.00
	var n1 := 10
	for i in range(n1):
		var t0 := float(i) / float(n1)
		var t1 := float(i + 1) / float(n1)
		var cz := lerpf(f1_z0, f1_z1, (t0 + t1) * 0.5)
		var step_top := lerpf(Y_FLOOR_1F, y_mid, t1)
		var step_d := absf(f1_z1 - f1_z0) / float(n1) + 0.04
		var step_h := step_top - Y_FLOOR_1F
		_add_box_visual_only(_persistent_group, "StairF1_Tread_%d" % i, Vector3(-9.10, step_top - 0.05, cz), Vector3(2.60, 0.10, step_d), "wood_oak_furniture", 2.0)
		_add_box_visual_only(_persistent_group, "StairF1_Riser_%d" % i, Vector3(-9.10, Y_FLOOR_1F + step_h * 0.5 - 0.02, cz), Vector3(2.44, step_h, step_d - 0.04), "tavern_wood_wainscot", 2.0)

	_add_wedge_ramp_collider(_walk_col_body, "StairF1_RampCol", Vector3(-9.10, Y_FLOOR_1F, f1_z0), Vector3(-9.10, y_mid, f1_z1), 2.60, 0.26)
	# Flight 1 inner sloped handrail (X_local = -7.75, starting after first open step so approach never snags!)
	var f1_len := sqrt(pow(f1_z1 - 0.20, 2.0) + pow(y_mid - (Y_FLOOR_1F + 0.28), 2.0))
	var f1_pitch := rad_to_deg(atan2(y_mid - Y_FLOOR_1F, absf(f1_z1 - f1_z0)))
	var f1_rail := _add_box_visual_only(_persistent_group, "StairF1_Handrail", Vector3(-7.75, (Y_FLOOR_1F + 0.28 + y_mid) * 0.5 + 0.96, (0.20 + f1_z1) * 0.5), Vector3(0.12, 0.10, f1_len + 0.20), "timber_beam_dark", 2.0)
	f1_rail.rotation_degrees.x = f1_pitch
	for pi in range(5):
		var pt := float(pi) / 4.0
		var pz := lerpf(0.20, f1_z1, pt)
		var py := lerpf(Y_FLOOR_1F + 0.28, y_mid, pt)
		_add_box_visual_only(_persistent_group, "StairF1_Post_%d" % pi, Vector3(-7.75, py + 0.48, pz), Vector3(0.10, 0.96, 0.10), "timber_beam_dark", 1.0)
	_add_col_box(_rail_col_body, "StairF1_RailCol", Vector3(-7.70, (Y_FLOOR_1F + 0.28 + y_mid) * 0.5 + 0.55, (0.20 + f1_z1) * 0.5), Vector3(0.18, 1.25, f1_len), Vector3(f1_pitch, 0.0, 0.0))

	# NW Corner Landing (X in [-10.4, -8.2], Z in [-7.60, -5.00], top Y = y_mid)
	_mats.add_textured_box(_persistent_group, "StairNW_Landing", Vector3(-9.30, y_mid - 0.12, -6.30), Vector3(2.20, 0.24, 2.60), "wood_planks_oak", 2.0, Color.WHITE, true, LAYER_WALKABLE)
	_add_box_visual_only(_persistent_group, "StairNW_LandingPost", Vector3(-8.14, y_mid * 0.5 + 0.45, -5.06), Vector3(0.24, y_mid + 0.90, 0.24), "timber_beam_dark", 2.0)

	# Flight 2 Steps (10 oak treads climbing +X from X = -8.20 -> -4.80)
	var f2_x0 := -8.20
	var f2_x1 := -4.80
	var n2 := 10
	for j in range(n2):
		var t0 := float(j) / float(n2)
		var t1 := float(j + 1) / float(n2)
		var cx := lerpf(f2_x0, f2_x1, (t0 + t1) * 0.5)
		var step_top := lerpf(y_mid, Y_FLOOR_2F, t1)
		var step_w := absf(f2_x1 - f2_x0) / float(n2) + 0.04
		var step_h := step_top - y_mid
		_add_box_visual_only(_persistent_group, "StairF2_Tread_%d" % j, Vector3(cx, step_top - 0.05, -6.30), Vector3(step_w, 0.10, 2.60), "wood_oak_furniture", 2.0)
		_add_box_visual_only(_persistent_group, "StairF2_Riser_%d" % j, Vector3(cx, y_mid + step_h * 0.5 - 0.02, -6.30), Vector3(step_w - 0.04, step_h, 2.44), "tavern_wood_wainscot", 2.0)

	_add_wedge_ramp_collider(_walk_col_body, "StairF2_RampCol", Vector3(f2_x0, y_mid, -6.30), Vector3(f2_x1, Y_FLOOR_2F, -6.30), 2.60, 0.26)
	var f2_len := sqrt(pow(f2_x1 - f2_x0, 2.0) + pow(Y_FLOOR_2F - y_mid, 2.0))
	var f2_pitch := rad_to_deg(atan2(Y_FLOOR_2F - y_mid, absf(f2_x1 - f2_x0)))
	var f2_rail := _add_box_visual_only(_persistent_group, "StairF2_Handrail", Vector3((f2_x0 + f2_x1) * 0.5, (y_mid + Y_FLOOR_2F) * 0.5 + 0.96, -4.96), Vector3(f2_len + 0.20, 0.10, 0.12), "timber_beam_dark", 2.0)
	f2_rail.rotation_degrees.z = f2_pitch
	for pj in range(5):
		var pt := float(pj) / 4.0
		var px := lerpf(f2_x0, f2_x1, pt)
		var py := lerpf(y_mid, Y_FLOOR_2F, pt)
		_add_box_visual_only(_persistent_group, "StairF2_Post_%d" % pj, Vector3(px, py + 0.48, -4.96), Vector3(0.10, 0.96, 0.10), "timber_beam_dark", 1.0)
	_add_col_box(_rail_col_body, "StairF2_RailCol", Vector3((f2_x0 + f2_x1) * 0.5, (y_mid + Y_FLOOR_2F) * 0.5 + 0.55, -4.92), Vector3(f2_len, 1.25, 0.18), Vector3(0.0, 0.0, f2_pitch))


func _build_2f_mezzanine_gallery() -> void:
	var slab_y := Y_FLOOR_2F - 0.12  # top flush at Y_local = 4.20 (world 6.60m)

	# 1. North Mezzanine Wing (X in [-4.80, +10.60], Z in [-7.60, -4.20] -> width 15.4m, depth 3.4m)
	_mats.add_textured_box(_persistent_group, "Mezz2F_NorthWing", Vector3(2.90, slab_y, -5.90), Vector3(15.40, 0.24, 3.40), "wood_planks_oak", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	# 2. NW Corner Mezzanine Link (X in [-8.20, -4.80], Z in [-4.95, -2.60] -> smoothly links North wing to West wing while keeping stair headroom >= 2.6m!)
	_mats.add_textured_box(_persistent_group, "Mezz2F_NWBridge", Vector3(-6.50, slab_y, -3.775), Vector3(3.40, 0.24, 2.35), "wood_planks_oak", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	# 3. West Mezzanine Wing (X in [-10.60, -7.20], Z in [-2.80, +7.60] -> width 3.4m, depth 10.4m)
	_mats.add_textured_box(_persistent_group, "Mezz2F_WestWing", Vector3(-8.90, slab_y, 2.40), Vector3(3.40, 0.24, 10.40), "wood_planks_oak", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	# 4. East Mezzanine Wing (X in [+7.20, +10.60], Z in [-4.20, +7.60] -> width 3.4m, depth 11.8m)
	_mats.add_textured_box(_persistent_group, "Mezz2F_EastWing", Vector3(8.90, slab_y, 1.70), Vector3(3.40, 0.24, 11.80), "wood_planks_oak", 4.0, Color.WHITE, true, LAYER_WALKABLE)

	# Support timber columns holding 2F mezzanine inner corners (cleanly clear of aisles!)
	for col_pt in [Vector3(-7.25, Y_FLOOR_1F, 5.4), Vector3(-7.25, Y_FLOOR_1F, -2.6), Vector3(7.25, Y_FLOOR_1F, 5.4), Vector3(7.25, Y_FLOOR_1F, -4.1), Vector3(-4.6, Y_FLOOR_1F, -4.1), Vector3(2.8, Y_FLOOR_1F, -4.1)]:
		_mats.add_textured_box(_persistent_group, "Mezz2F_SupportPost_%.1f_%.1f" % [col_pt.x, col_pt.z], col_pt + Vector3(0.0, (Y_FLOOR_2F - 0.24) * 0.5, 0.0), Vector3(0.24, Y_FLOOR_2F - 0.24, 0.24), "timber_beam_dark", 2.0, Color.WHITE, true, LAYER_SOLID)

	# Continuous Carved Oak Atrium Balustrade around open 14.4m x 10.0m center void + stairwell drop-off
	_add_balustrade_run(_persistent_group, "Mezz2F_Rail_NorthMain", Vector3(-4.80, Y_FLOOR_2F, -4.24), Vector3(7.20, Y_FLOOR_2F, -4.24), 1.05, true)
	_add_balustrade_run(_persistent_group, "Mezz2F_Rail_NorthStairRim", Vector3(-8.16, Y_FLOOR_2F, -4.92), Vector3(-4.80, Y_FLOOR_2F, -4.92), 1.05, true)
	_add_balustrade_run(_persistent_group, "Mezz2F_Rail_NWStairEdge", Vector3(-8.16, Y_FLOOR_2F, -4.92), Vector3(-8.16, Y_FLOOR_2F, -2.80), 1.05, true)
	_add_balustrade_run(_persistent_group, "Mezz2F_Rail_NWInner", Vector3(-7.20, Y_FLOOR_2F, -2.64), Vector3(-4.80, Y_FLOOR_2F, -2.64), 1.05, true)
	_add_balustrade_run(_persistent_group, "Mezz2F_Rail_NWStepJog", Vector3(-4.80, Y_FLOOR_2F, -4.24), Vector3(-4.80, Y_FLOOR_2F, -2.64), 1.05, true)
	_add_balustrade_run(_persistent_group, "Mezz2F_Rail_West", Vector3(-7.24, Y_FLOOR_2F, -2.64), Vector3(-7.24, Y_FLOOR_2F, 5.80), 1.05, true)
	_add_balustrade_run(_persistent_group, "Mezz2F_Rail_East", Vector3(7.24, Y_FLOOR_2F, -4.24), Vector3(7.24, Y_FLOOR_2F, 5.80), 1.05, true)

	# 2F South Gallery Bridge (X in [-7.20, +7.20], Z_local in [+5.80, +7.60], width 14.4m x 1.8m)
	# Persistent walkable + rail colliders; visual lives in SouthGallery2FBridgeGroup (auto-hides on 1F!)
	_add_col_box(_walk_col_body, "Mezz2F_SouthBridge_Col", Vector3(0.0, slab_y, 6.70), Vector3(14.40, 0.24, 1.80))
	_add_col_box(_rail_col_body, "Mezz2F_SouthBridgeRail_Col", Vector3(0.0, Y_FLOOR_2F + 0.56, 5.84), Vector3(14.40, 1.12, 0.18))
	_add_box_visual_only(_south_bridge_2f_group, "Mezz2F_SouthBridgeDeck", Vector3(0.0, slab_y, 6.70), Vector3(14.40, 0.24, 1.80), "wood_planks_oak", 4.0)
	_add_box_visual_only(_south_bridge_2f_group, "Mezz2F_SouthBridgeBeam", Vector3(0.0, Y_FLOOR_2F - 0.30, 5.88), Vector3(14.60, 0.22, 0.24), "timber_beam_dark", 4.0)
	_add_balustrade_run(_south_bridge_2f_group, "Mezz2F_Rail_SouthBridge", Vector3(-7.20, Y_FLOOR_2F, 5.84), Vector3(7.20, Y_FLOOR_2F, 5.84), 1.05, false)


func _build_east_bar_wing() -> void:
	# East Bar Wing: X_world in [+5.2, +10.2], Z_world in [-19.5, -8.5] -> Z_local in [-5.5, +5.5]
	# Towering Backlit Oak Bottle & Keg Display Wall against East Wall (X_local = +10.18)
	_mats.add_textured_box(_persistent_group, "Bar_BottleDisplayCabinet", Vector3(10.22, Y_FLOOR_1F + 1.60, 0.0), Vector3(0.62, 3.20, 8.60), "wood_oak_furniture", 3.0, Color.WHITE, true, LAYER_SOLID)
	_add_panel_box(_persistent_group, "Bar_BottleDisplayWall", Vector3(9.88, Y_FLOOR_1F + 1.60, 0.0), Vector3(0.06, 3.04, 8.40), "tavern_bottle_wall", 2.80, 3.04, Color.WHITE, 0.22)
	_add_box_visual_only(_persistent_group, "Bar_DisplayCornice", Vector3(10.05, Y_FLOOR_1F + 3.28, 0.0), Vector3(0.95, 0.22, 8.85), "timber_beam_dark", 4.0)
	_add_box_visual_only(_persistent_group, "Bar_BacklitStrip", Vector3(9.80, Y_FLOOR_1F + 2.25, 0.0), Vector3(0.06, 0.12, 8.20), "wood_oak_furniture", 2.0)
	var bar_glow := OmniLight3D.new()
	bar_glow.name = "BarBottleBacklight_Omni"
	bar_glow.position = Vector3(8.60, Y_FLOOR_1F + 2.40, 0.0)
	bar_glow.light_color = Color("#FFCD74")
	bar_glow.light_energy = 1.50
	bar_glow.omni_range = 8.5
	bar_glow.shadow_enabled = false
	_persistent_group.add_child(bar_glow)

	# Grand 8.5m-long Carved Oak Bar Counter (X_local = +6.35 -> [5.95, 6.75], leaving Marta behind at X=+7.20!)
	_mats.add_textured_box(_persistent_group, "Bar_CounterBody", Vector3(6.35, Y_FLOOR_1F + 0.50, 0.0), Vector3(0.76, 1.00, 8.40), "tavern_wood_wainscot", 3.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(_persistent_group, "Bar_CounterTop", Vector3(6.35, Y_FLOOR_1F + 1.04, 0.0), Vector3(0.92, 0.08, 8.55), "wood_oak_furniture", 3.0, Color.WHITE, true, LAYER_SOLID)
	# Return wings closing north/south ends of bar counter cleanly
	for sgn_z in [-1.0, 1.0]:
		_mats.add_textured_box(_persistent_group, "Bar_ReturnEnd_%d" % int(sgn_z), Vector3(7.55, Y_FLOOR_1F + 0.52, sgn_z * 4.08), Vector3(1.80, 1.04, 0.52), "tavern_wood_wainscot", 2.0, Color.WHITE, true, LAYER_SOLID)
		_add_box_visual_only(_persistent_group, "Bar_ReturnTop_%d" % int(sgn_z), Vector3(7.55, Y_FLOOR_1F + 1.04, sgn_z * 4.08), Vector3(1.90, 0.08, 0.62), "wood_oak_furniture", 2.0)

	# Pixel-textured warm-brass Footrail along West customer front of bar
	_add_box_visual_only(_persistent_group, "Bar_Footrail", Vector3(5.82, Y_FLOOR_1F + 0.16, 0.0), Vector3(0.07, 0.07, 8.20), "wood_oak_furniture", 2.0, Color(1.22, 1.00, 0.54))
	for fz: float in [-3.6, -1.2, 1.2, 3.6]:
		_add_box_visual_only(_persistent_group, "Bar_FootrailPost_%.1f" % fz, Vector3(5.92, Y_FLOOR_1F + 0.10, fz), Vector3(0.22, 0.06, 0.07), "timber_beam_dark", 1.0)

	# 6 Carved Bar Stools along X_local = +5.45 (generous 2.5m+ aisle clear to East banquet tables!)
	for sz in [-3.4, -2.0, -0.6, 0.8, 2.2, 3.6]:
		var sp := Vector3(5.45, Y_FLOOR_1F, sz)
		_mats.add_textured_box(_persistent_group, "BarStool_Seat_%.1f" % sz, sp + Vector3(0.0, 0.66, 0.0), Vector3(0.42, 0.08, 0.42), "wood_oak_furniture", 1.5, Color.WHITE, true, LAYER_SOLID)
		_add_box_visual_only(_persistent_group, "BarStool_Leg_%.1f" % sz, sp + Vector3(0.0, 0.31, 0.0), Vector3(0.18, 0.62, 0.18), "timber_beam_dark", 1.5)
		_record_audit("bar_stool_%.1f" % sz, "furniture", sp, Vector3(0.42, 0.70, 0.42), 2.44, _persistent_group)

	# Foaming Beer Mugs & Feast Platters on Bar Counter Top (Y_local = 1.08)
	for mz in [-3.0, -1.2, 0.6, 2.4]:
		_mats.add_prop_cutout(_persistent_group, "BarMugs_%.1f" % mz, "prop_beer_mugs", Vector3(6.28, Y_FLOOR_1F + 1.08, mz), 0.56, 0.42, 0.0, true, 0.0)
	_mats.add_prop_cutout(_persistent_group, "BarFeast", "prop_food_feast", Vector3(6.34, Y_FLOOR_1F + 1.08, -2.1), 0.72, 0.48, 0.0, true, 0.0)

	# Stacked Oak Wine Barrels on Timber Racks at North (Z=-4.95) & South (Z=+4.95) ends of Bar Wing
	for bz in [-5.0, 5.0]:
		var rpos := Vector3(9.35, Y_FLOOR_1F, bz)
		_mats.add_textured_box(_persistent_group, "KegRack_Base_%.1f" % bz, rpos + Vector3(0.0, 0.22, 0.0), Vector3(1.65, 0.44, 1.15), "timber_beam_dark", 2.0, Color.WHITE, true, LAYER_SOLID)
		for row_y in [0.68, 1.34]:
			for ox in [-0.42, 0.42]:
				var keg := MeshInstance3D.new()
				var km := CylinderMesh.new()
				km.top_radius = 0.28
				km.bottom_radius = 0.28
				km.height = 0.86
				keg.mesh = km
				keg.material_override = _mats.get_world_mat("wood_oak_furniture", Vector2.ONE, Color(0.86, 0.78, 0.68), false, false)
				keg.position = rpos + Vector3(ox, row_y, 0.0)
				keg.rotation_degrees.x = 90.0
				_persistent_group.add_child(keg)
		_record_audit("bar_keg_rack_%.1f" % bz, "furniture", rpos, Vector3(1.65, 1.65, 1.15), 2.44, _persistent_group)
	_record_audit("bar_counter_main", "furniture", Vector3(6.35, Y_FLOOR_1F, 0.0), Vector3(0.92, 1.08, 8.55), 2.44, _persistent_group)


func _build_west_hearth_and_stage() -> void:
	# 1. Monumental Stone Roaring Hearth Fireplace (X_local = -9.90, Z_local = +3.50 -> world Z = -10.5, clear of NW stair foot (-9.0, -12.8)!)
	var hz := 3.50
	var hp := Vector3(-9.90, Y_FLOOR_1F, hz)
	# Hearth raised stone apron & fire surround piers
	_mats.add_textured_box(_persistent_group, "Hearth_Apron", Vector3(-9.45, Y_FLOOR_1F + 0.08, hz), Vector3(2.10, 0.16, 2.60), "stone_foundation", 3.0, Color.WHITE, true, LAYER_WALKABLE)
	_mats.add_textured_box(_persistent_group, "Hearth_BackWall", Vector3(-10.35, Y_FLOOR_1F + 1.15, hz), Vector3(0.50, 2.30, 2.30), "hearth_brick_stone", 3.0, Color.WHITE, true, LAYER_SOLID)
	for sz_p: float in [-0.92, 0.92]:
		_mats.add_textured_box(_persistent_group, "Hearth_Pier_%.1f" % sz_p, Vector3(-9.75, Y_FLOOR_1F + 1.10, hz + sz_p), Vector3(1.25, 2.20, 0.50), "hearth_brick_stone", 3.0, Color.WHITE, true, LAYER_SOLID)
	# Carved Oak Mantel & Stone Hood + Wall Shield above
	_mats.add_textured_box(_persistent_group, "Hearth_MantelBeam", Vector3(-9.65, Y_FLOOR_1F + 2.22, hz), Vector3(1.50, 0.24, 2.55), "timber_beam_dark", 2.5, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(_persistent_group, "Hearth_ChimneyHood", Vector3(-9.95, Y_FLOOR_1F + 3.25, hz), Vector3(1.10, 1.85, 1.90), "hearth_brick_stone", 3.5, Color.WHITE, true, LAYER_SOLID)
	# Continuous Stone Chimney rising straight through 2F mezzanine & roof peak!
	_mats.add_textured_box(_persistent_group, "Hearth_ChimneyShaft", Vector3(-10.05, Y_FLOOR_2F + 2.90, hz), Vector3(0.95, 6.20, 1.50), "hearth_brick_stone", 4.0, Color.WHITE, true, LAYER_SOLID)
	_add_box_visual_only(_persistent_group, "Hearth_ChimneyCap", Vector3(-10.05, Y_PEAK + 1.25, hz), Vector3(1.18, 0.26, 1.72), "stone_foundation", 2.0)

	# Burning Logs, Pixel-Textured Iron Cauldron, Animated 4-Frame Pixel Hearth Fire & Flickering OmniLight3D
	_add_box_visual_only(_persistent_group, "Hearth_Logs", Vector3(-9.75, Y_FLOOR_1F + 0.24, hz), Vector3(0.45, 0.22, 1.05), "timber_beam_dark", 1.5, Color(0.42, 0.22, 0.14))
	_add_box_visual_only(_persistent_group, "Hearth_KettleBody", Vector3(-9.45, Y_FLOOR_1F + 0.52, hz + 0.38), Vector3(0.36, 0.32, 0.36), "cliff_rock_strata", 1.0, Color(0.34, 0.32, 0.34))
	_add_box_visual_only(_persistent_group, "Hearth_KettleRim", Vector3(-9.45, Y_FLOOR_1F + 0.70, hz + 0.38), Vector3(0.40, 0.08, 0.40), "cliff_rock_strata", 1.0, Color(0.40, 0.38, 0.40))

	var fire_tex: Texture2D = _mats.get_prop_texture("prop_hearth_fire_sheet")
	_hearth_fire_mat = _mats.make_sprite_shader_mat(fire_tex, 4, 1, 1.65)
	_hearth_fire_mat.set_shader_parameter("billboard_y", false)
	var fquad := QuadMesh.new()
	fquad.size = Vector2(1.32, 1.24)
	fquad.center_offset = Vector3(0.0, 0.62, 0.0)
	var fire_mi := MeshInstance3D.new()
	fire_mi.name = "Hearth_PixelFireAnim"
	fire_mi.mesh = fquad
	fire_mi.material_override = _hearth_fire_mat
	fire_mi.position = Vector3(-9.60, Y_FLOOR_1F + 0.22, hz)
	fire_mi.rotation_degrees.y = 90.0
	fire_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_persistent_group.add_child(fire_mi)

	_hearth_light = OmniLight3D.new()
	_hearth_light.name = "Hearth_FireOmni"
	_hearth_light.position = Vector3(-8.60, Y_FLOOR_1F + 1.15, hz)
	_hearth_light.light_color = Color("#FF943D")
	_hearth_light.light_energy = _hearth_base_energy
	_hearth_light.omni_range = 10.5
	_hearth_light.omni_attenuation = 1.25
	_hearth_light.shadow_enabled = false
	_persistent_group.add_child(_hearth_light)

	_mats.add_prop_cutout(_persistent_group, "Hearth_WallShield", "prop_wall_shield", Vector3(-9.35, Y_FLOOR_1F + 2.55, hz), 1.05, 1.22, 90.0, false, 0.0)
	_record_audit("hearth_fireplace", "furniture", hp, Vector3(1.90, 4.10, 2.50), 2.44, _persistent_group)

	# 2. Raised Oak Bard's Stage (local (-8.50, 0.04, +6.10) -> world (-8.5, 2.44, -7.9), 3.4m x 2.3m x 0.24m)
	var stg_pos := Vector3(-8.50, Y_FLOOR_1F, 6.10)
	_mats.add_textured_box(_persistent_group, "BardsStage_Platform", stg_pos + Vector3(0.0, 0.12, 0.0), Vector3(3.40, 0.24, 2.30), "wood_oak_furniture", 3.0, Color.WHITE, true, LAYER_WALKABLE)
	_mats.add_textured_box(_persistent_group, "BardsStage_Step", stg_pos + Vector3(1.88, 0.06, 0.0), Vector3(0.40, 0.12, 1.50), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_WALKABLE)
	_add_box_visual_only(_persistent_group, "BardsStage_Rug", stg_pos + Vector3(0.0, 0.248, 0.0), Vector3(2.60, 0.016, 1.80), "rug_crimson_gold", 2.5)
	_mats.add_prop_cutout(_persistent_group, "BardsStage_Plant", "prop_potted_plant", stg_pos + Vector3(-1.25, 0.24, 0.85), 0.78, 1.05, 0.0, true, 0.0)
	_add_panel_box(_persistent_group, "BardsStage_TapestryBack", Vector3(-10.52, Y_FLOOR_1F + 2.05, 6.10), Vector3(0.06, 2.20, 2.20), "tapestry_windbell", 2.20, 2.20)
	_record_audit("bards_stage", "furniture", stg_pos, Vector3(3.40, 0.24, 2.30), 2.44, _persistent_group)


func _build_central_banquet_hall() -> void:
	# Central North-South Promenade X in [-1.80, +1.70] (3.50m completely clear!)
	# 3 West banquet tables at X_local = -2.85, Z_local = -5.0, -1.0, +5.0 (leaving clean walk corridor to NW stair!)
	# 2 East banquet tables at X_local = +2.30, Z_local = -2.2, +2.2 (East aisle >= 2.45m!)
	var west_zs := [-5.0, -1.0, 5.0]
	for wi in range(west_zs.size()):
		var tz := float(west_zs[wi])
		_add_banquet_set(_persistent_group, "BanquetW_%d" % wi, Vector3(-2.85, Y_FLOOR_1F, tz), true)

	var east_zs := [-2.2, 2.2]
	for ei in range(east_zs.size()):
		var tz := float(east_zs[ei])
		_add_banquet_set(_persistent_group, "BanquetE_%d" % ei, Vector3(2.30, Y_FLOOR_1F, tz), false)

	# Central crimson-gold runner carpet down the grand promenade (non-overlapping with side table rugs)
	_add_box_visual_only(_persistent_group, "Hall1F_CenterRunner", Vector3(0.0, Y_FLOOR_1F + 0.008, 0.0), Vector3(2.10, 0.016, 13.80), "rug_crimson_gold", 3.0)

	# Wall Decor: Bounty Board inside South-East pier, Bookshelves & Potted Plants along clean perimeter corners
	_mats.add_textured_box(_persistent_group, "BountyBoard_Frame", Vector3(3.95, Y_FLOOR_1F + 1.55, 7.50), Vector3(1.50, 1.25, 0.14), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)
	_add_panel_box(_persistent_group, "BountyBoard_Parchment", Vector3(3.95, Y_FLOOR_1F + 1.55, 7.41), Vector3(1.32, 1.06, 0.04), "bounty_board_parchment", 1.32, 1.06)

	_mats.add_textured_box(_persistent_group, "Hall1F_BookshelfNW", Vector3(-6.35, Y_FLOOR_1F + 1.15, -7.28), Vector3(1.55, 2.30, 0.56), "wood_oak_furniture", 2.3, Color.WHITE, true, LAYER_SOLID)
	_add_panel_box(_persistent_group, "Hall1F_BookshelfNW_Face", Vector3(-6.35, Y_FLOOR_1F + 1.15, -6.98), Vector3(1.46, 2.20, 0.04), "bookshelf_scrolls", 1.46, 2.20)
	_record_audit("hall1f_bookshelf_nw", "furniture", Vector3(-6.35, Y_FLOOR_1F, -7.28), Vector3(1.55, 2.30, 0.56), 2.44, _persistent_group)

	for pp in [Vector3(-2.15, Y_FLOOR_1F, -7.20), Vector3(2.15, Y_FLOOR_1F, -7.20), Vector3(-5.80, Y_FLOOR_1F, 7.15), Vector3(5.80, Y_FLOOR_1F, 7.15)]:
		_mats.add_prop_cutout(_persistent_group, "Hall1F_Plant_%.1f_%.1f" % [pp.x, pp.z], "prop_potted_plant", pp, 0.78, 1.05, 0.0, true, 0.0)


func _add_banquet_set(parent: Node3D, bname: String, base_pos: Vector3, ew_long: bool) -> void:
	var t_sz := Vector3(2.05, 0.08, 1.00) if ew_long else Vector3(1.15, 0.08, 2.05)
	var leg_dx := 0.76 if ew_long else 0.42
	var leg_dz := 0.34 if ew_long else 0.76

	# Woven crimson-gold carpet underneath
	var rug_sz := Vector3(2.55, 0.014, 2.35) if ew_long else Vector3(2.15, 0.014, 2.55)
	_add_box_visual_only(parent, bname + "_Rug", base_pos + Vector3(0.0, 0.007, 0.0), rug_sz, "rug_crimson_gold", 2.5)

	# Table top + 4 carved legs
	_mats.add_textured_box(parent, bname + "_Top", base_pos + Vector3(0.0, 0.76, 0.0), t_sz, "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_add_box_visual_only(parent, bname + "_Leg_%d_%d" % [int(sx), int(sz)], base_pos + Vector3(sx * leg_dx, 0.36, sz * leg_dz), Vector3(0.12, 0.72, 0.12), "timber_beam_dark", 1.0)

	# Flanking benches
	if ew_long:
		for bz_s in [-0.78, 0.78]:
			_mats.add_textured_box(parent, bname + "_Bench_%.1f" % bz_s, base_pos + Vector3(0.0, 0.44, bz_s), Vector3(1.85, 0.08, 0.36), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
			for lx in [-0.72, 0.72]:
				_add_box_visual_only(parent, bname + "_BLeg_%.1f_%.1f" % [bz_s, lx], base_pos + Vector3(lx, 0.20, bz_s), Vector3(0.10, 0.40, 0.28), "timber_beam_dark", 1.0)
	else:
		for bx_s in [-0.82, 0.82]:
			_mats.add_textured_box(parent, bname + "_Bench_%.1f" % bx_s, base_pos + Vector3(bx_s, 0.44, 0.0), Vector3(0.36, 0.08, 1.85), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
			for lz in [-0.72, 0.72]:
				_add_box_visual_only(parent, bname + "_BLeg_%.1f_%.1f" % [bx_s, lz], base_pos + Vector3(bx_s, 0.20, lz), Vector3(0.28, 0.40, 0.10), "timber_beam_dark", 1.0)

	# Roast platters, foamy beer mugs & table lantern
	_mats.add_prop_cutout(parent, bname + "_Feast", "prop_food_feast", base_pos + Vector3(0.0, 0.80, 0.0), 0.78, 0.52, 0.0, true, 0.0)
	_mats.add_prop_cutout(parent, bname + "_Mugs", "prop_beer_mugs", base_pos + Vector3(0.45 if ew_long else 0.0, 0.80, 0.0 if ew_long else 0.52), 0.50, 0.38, 0.0, true, 0.0)
	_mats.add_prop_cutout(parent, bname + "_Candle", "prop_lantern_warm", base_pos + Vector3(-0.55 if ew_long else 0.0, 0.80, 0.0 if ew_long else -0.55), 0.32, 0.40, 0.0, true, 1.35)
	_record_audit(bname, "furniture", base_pos, Vector3(t_sz.x, 0.82, t_sz.z), 2.44, parent)


func _build_2f_guest_alcoves_and_lounge() -> void:
	# 1. Two Open Cozy Guest Alcoves on East 2F Wing (NE & SE)
	_add_guest_alcove(_persistent_group, "Alcove2F_NE", Vector3(9.05, Y_FLOOR_2F, -4.55), false, "rug_teal_cream")
	# Low airy slatted oak divider between NE & SE guest alcoves (Z = -1.2)
	_mats.add_textured_box(_persistent_group, "Alcove2F_EastScreen", Vector3(9.20, Y_FLOOR_2F + 0.72, -0.85), Vector3(2.80, 1.44, 0.12), "tavern_wood_wainscot", 2.0, Color.WHITE, true, LAYER_SOLID)
	_add_guest_alcove(_persistent_group, "Alcove2F_SE", Vector3(9.05, Y_FLOOR_2F, 3.65), false, "rug_crimson_gold")

	# 2. One Open Cozy Guest Alcove on West 2F Wing (SW, clear north of chimney shaft Z = +3.5)
	_add_guest_alcove(_persistent_group, "Alcove2F_SW", Vector3(-9.05, Y_FLOOR_2F, -0.35), true, "rug_teal_cream")

	# 3. 2F North Canyon Lounge flanking the 2F Terrace door
	_mats.add_textured_box(_persistent_group, "Lounge2F_Bookshelf", Vector3(5.60, Y_FLOOR_2F + 1.10, -7.28), Vector3(1.60, 2.20, 0.56), "wood_oak_furniture", 2.2, Color.WHITE, true, LAYER_SOLID)
	_add_panel_box(_persistent_group, "Lounge2F_Bookshelf_Face", Vector3(5.60, Y_FLOOR_2F + 1.10, -6.98), Vector3(1.50, 2.10, 0.04), "bookshelf_scrolls", 1.50, 2.10)
	_mats.add_textured_box(_persistent_group, "Lounge2F_Bench", Vector3(3.50, Y_FLOOR_2F + 0.24, -7.05), Vector3(1.65, 0.48, 0.54), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
	_add_panel_box(_persistent_group, "Lounge2F_Tapestry", Vector3(-4.20, Y_FLOOR_2F + 1.45, -7.52), Vector3(1.50, 1.95, 0.06), "tapestry_windbell", 1.50, 1.95)
	_record_audit("lounge2f_bookshelf", "furniture", Vector3(5.60, Y_FLOOR_2F, -7.28), Vector3(1.60, 2.20, 0.56), 6.60, _persistent_group)


func _add_guest_alcove(parent: Node3D, aname: String, center_base: Vector3, on_west: bool, rug_tex: String) -> void:
	var wall_sgn := -1.0 if on_west else 1.0
	var bed_x := center_base.x + wall_sgn * 0.45
	var desk_z := center_base.z + (-1.65 if on_west else 1.65)

	_add_box_visual_only(parent, aname + "_Rug", center_base + Vector3(-wall_sgn * 0.20, 0.008, 0.0), Vector3(2.40, 0.016, 2.80), rug_tex, 2.5)
	# Carved Oak Bed (bed_quilt_plaid top + oak frame headboard)
	_mats.add_textured_box(parent, aname + "_BedBase", Vector3(bed_x, center_base.y + 0.22, center_base.z), Vector3(1.90, 0.44, 1.30), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
	_add_box_visual_only(parent, aname + "_Quilt", Vector3(bed_x - wall_sgn * 0.14, center_base.y + 0.48, center_base.z), Vector3(1.54, 0.14, 1.22), "bed_quilt_plaid", 2.0)
	_add_box_visual_only(parent, aname + "_Pillow", Vector3(bed_x + wall_sgn * 0.66, center_base.y + 0.52, center_base.z), Vector3(0.32, 0.14, 0.96), "plaster_timber_cream", 1.0)
	_add_box_visual_only(parent, aname + "_Headboard", Vector3(bed_x + wall_sgn * 0.92, center_base.y + 0.62, center_base.z), Vector3(0.12, 1.24, 1.36), "timber_beam_dark", 2.0)

	# Writing desk with glowing bedside lamp + bookshelf + potted plant
	_mats.add_textured_box(parent, aname + "_Desk", Vector3(center_base.x + wall_sgn * 0.72, center_base.y + 0.38, desk_z), Vector3(0.86, 0.76, 1.10), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_prop_cutout(parent, aname + "_DeskLamp", "prop_lantern_warm", Vector3(center_base.x + wall_sgn * 0.72, center_base.y + 0.76, desk_z), 0.36, 0.46, 0.0, true, 1.55)
	_mats.add_prop_cutout(parent, aname + "_Plant", "prop_potted_plant", Vector3(center_base.x - wall_sgn * 0.45, center_base.y, desk_z), 0.72, 0.98, 0.0, true, 0.0)
	_record_audit(aname + "_bed", "furniture", Vector3(bed_x, center_base.y, center_base.z), Vector3(1.90, 0.65, 1.30), 6.60, parent)


func _build_camera_blocker_volume() -> void:
	# Exterior camera blocker active ONLY when player is outside and away from doors
	_add_col_box(_cam_blocker_body, "CamBlock_N", Vector3(0.0, 4.6, -7.80), Vector3(22.0, 8.8, 0.45))
	_add_col_box(_cam_blocker_body, "CamBlock_S", Vector3(0.0, 4.6, 7.80), Vector3(22.0, 8.8, 0.45))
	_add_col_box(_cam_blocker_body, "CamBlock_W", Vector3(-10.80, 4.6, 0.0), Vector3(0.45, 8.8, 16.0))
	_add_col_box(_cam_blocker_body, "CamBlock_E", Vector3(10.80, 4.6, 0.0), Vector3(0.45, 8.8, 16.0))


func _register_anchors() -> void:
	# 7 Tavern NPCs: Marta + Bard + 5 Patrons with generous clearance & authentic flavor lines
	_npc_anchors = [
		{
			"id": "marta",
			"name": "掌柜 玛尔塔",
			"char_key": "marta",
			"pos": Vector3(7.2, 2.44, -13.5),
			"yaw_deg": -90.0,
			"kind": "resident",
			"role": "innkeeper",
			"service": "inn_rest",
			"tier": "+24m",
			"lines": [
				"欢迎来到晨风大酒馆！22米挑高大厅和二楼观景露台今天都迎着暖风呢，刚出锅的麦酒和烤肉香气扑鼻！",
				"旅途辛苦了的话，只要 30G 就能在二楼的松软客房美美休整一晚，回复全队体力与魔力。",
			],
		},
		{
			"id": "tavern_bard",
			"name": "吟游诗人 布林",
			"char_key": "bard",
			"pos": Vector3(-8.4, 2.68, -7.9),
			"yaw_deg": 90.0,
			"kind": "resident",
			"role": "bard",
			"tier": "+24m",
			"lines": [
				"♪ 风铃声穿过喷泉广场，麦香飘进二十二米高的老松木梁间～",
				"等你们走上二楼回廊推开北门，就能把整座西峡谷、七孔石桥和大风车的日落收进眼底！",
			],
		},
		{
			"id": "tavern_patron_gray",
			"name": "老水手 格雷",
			"char_key": "patron_a",
			"pos": Vector3(-4.25, 2.44, -9.0),
			"yaw_deg": 90.0,
			"kind": "resident",
			"role": "patron",
			"tier": "+24m",
			"lines": [
				"这宽敞的落地窗真是好啊，坐在餐桌旁就能望见南边集市人来人往！",
				"玛尔塔柜台后面那整面墙的陈年酒桶，光是闻着橡木桶的香味就让人心情舒畅。",
			],
		},
		{
			"id": "tavern_patron_tomas",
			"name": "石桥匠 托马斯",
			"char_key": "patron_b",
			"pos": Vector3(4.35, 2.44, -18.2),
			"yaw_deg": 135.0,
			"kind": "resident",
			"role": "patron",
			"tier": "+24m",
			"lines": [
				"你看酒馆这七米多高的双层大厅和靠墙橡木旋梯，一点儿也不觉得局促吧？",
				"干完拱桥修缮的活儿，我最喜欢坐在这宽敞吧台前跟玛尔塔要两杯泡沫麦酒。",
			],
		},
		{
			"id": "tavern_patron_helen",
			"name": "香料商 海伦",
			"char_key": "villager_f",
			"pos": Vector3(-4.25, 2.44, -19.0),
			"yaw_deg": 90.0,
			"kind": "resident",
			"role": "patron",
			"tier": "+24m",
			"lines": [
				"从北面落地大窗望出去，就是河谷阶梯麦田和远方的石拱长桥，夕阳照进来暖洋洋的。",
				"我刚给米娅的面包坊送完肉桂香料，晚上就打算在二楼东翼的客房住下啦。",
			],
		},
		{
			"id": "tavern_patron_elise",
			"name": "旅商 艾莉丝",
			"char_key": "merchant",
			"pos": Vector3(-7.45, 2.44, -10.5),
			"yaw_deg": -90.0,
			"kind": "resident",
			"role": "patron",
			"tier": "+24m",
			"lines": [
				"石砌大壁炉的松木火烧得真旺，连锅里的热汤都冒着香气！",
				"二楼回廊还连着南北两座露台，既能俯瞰风铃广场，又能看西峡谷风景。",
			],
		},
		{
			"id": "tavern_patron_karl",
			"name": "旅人 卡尔",
			"char_key": "patron_a",
			"pos": Vector3(3.2, 6.60, -19.8),
			"yaw_deg": 180.0,
			"kind": "resident",
			"role": "patron",
			"tier": "+24m",
			"lines": [
				"站在二楼三面环形回廊往下看，一楼整座宴会大厅和吊灯尽收眼底，视野太棒了！",
				"前面那扇自动门推开就是二楼峡谷观景露台，海风和山风吹过来特别惬意。",
			],
		},
	]

	_interact_anchors = [
		{
			"id": "tavern_inn_rest",
			"kind": "tavern_inn_rest",
			"name": "晨风旅馆休息",
			"label": "[E] 晨风旅馆休息（30G · 回复全队 HP/MP）",
			"pos": Vector3(5.45, 2.44, -13.5),
			"radius": 2.6,
			"cost_gold": 30,
			"floor_idx": 0,
		},
		{
			"id": "tavern_hearth_lore",
			"kind": "tavern",
			"name": "壁炉暖火与旅人手记",
			"label": "[E] 翻看壁炉旁的《风铃峡谷见闻录》",
			"pos": Vector3(-8.4, 2.44, -10.5),
			"radius": 2.3,
			"floor_idx": 0,
			"line": "壁炉边放着一册旅人手记：『晨风大酒馆重建于百年前，二十二米宽的松木桁架大厅与南北落地大窗，让每个远行的人推门就能望见阳光与峡谷。』",
		},
		{
			"id": "tavern_bounty_board",
			"kind": "tavern",
			"name": "晨风酒馆委托榜",
			"label": "[E] 查看晨风冒险者委托榜",
			"pos": Vector3(3.95, 2.44, -7.2),
			"radius": 2.4,
			"floor_idx": 0,
		},
	]


func get_npc_anchors() -> Array[Dictionary]:
	return _npc_anchors.duplicate(true)


func get_interact_anchors() -> Array[Dictionary]:
	return _interact_anchors.duplicate(true)


func get_audit_items() -> Array[Dictionary]:
	return _audit_items.duplicate(true)


func get_camera_exclude_rids() -> Array[RID]:
	var out: Array[RID] = []
	if _cam_blocker_body != null and is_instance_valid(_cam_blocker_body):
		out.append(_cam_blocker_body.get_rid())
	return out


func get_door_states() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for d in _doors:
		out.append({
			"id": str(d["id"]),
			"open_ratio": float(d["open_ratio"]),
			"is_open": bool(d["is_open"]),
		})
	return out


func step_animations(dt: float) -> void:
	var step_dt := clampf(dt, 0.0, 0.1)
	_anim_t += step_dt
	if _hearth_fire_mat != null:
		var frame := int(floor(_anim_t * 8.0)) % 4
		_hearth_fire_mat.set_shader_parameter("frame_col", frame)
	if _hearth_light != null and is_instance_valid(_hearth_light):
		var pulse := 0.94 + 0.06 * sin(_anim_t * 7.2) + 0.03 * cos(_anim_t * 13.4)
		_hearth_light.light_energy = _hearth_base_energy * pulse
	for fl in _flicker_lights:
		var ol := fl["light"] as OmniLight3D
		if ol != null and is_instance_valid(ol):
			ol.light_energy = float(fl["base"]) * (0.96 + 0.04 * sin(_anim_t * 4.5 + float(fl["phase"])))


func update_player_state(
	player_pos: Vector3,
	party_positions: Array[Vector3],
	cam_fwd: Vector3,
	dt: float
) -> Dictionary:
	step_animations(dt)

	# 1. Detect spatial containment with 0.35m hysteresis (ZERO doorway flicker!)
	var enter_x := absf(player_pos.x) <= (HALF_W - 0.18)
	var exit_x := absf(player_pos.x) <= (HALF_W + HYST_XZ - 0.18)
	var enter_z := (player_pos.z >= (-22.0 + 0.18)) and (player_pos.z <= (-6.0 - 0.18))
	var exit_z := (player_pos.z >= (-22.0 - HYST_XZ + 0.18)) and (player_pos.z <= (-6.0 + HYST_XZ - 0.18))
	var valid_y := (player_pos.y >= 1.85) and (player_pos.y <= 11.6)

	if _in_tavern:
		_in_tavern = exit_x and exit_z and valid_y
	else:
		_in_tavern = enter_x and enter_z and valid_y

	# 2. Floor detection with 0.50m vertical hysteresis
	if _floor_idx == 0:
		if player_pos.y >= FLOOR_UP_WORLD_Y:
			_floor_idx = 1
	else:
		if player_pos.y <= FLOOR_DOWN_WORLD_Y:
			_floor_idx = 0

	# 3. Outdoor decks / canyon terrace detection
	_on_north_deck = (not _in_tavern) and absf(player_pos.x) <= 11.3 and player_pos.z >= -26.5 and player_pos.z < -21.95 and player_pos.y >= 1.85
	_on_south_balcony = (not _in_tavern) and _floor_idx == 1 and absf(player_pos.x) <= 6.8 and player_pos.z > -6.05 and player_pos.z <= -3.4 and player_pos.y >= 5.0

	# Camera-direction hysteresis for South Facade visibility inside tavern
	if _hide_south_by_cam:
		if cam_fwd.z > 0.45:
			_hide_south_by_cam = false
	else:
		if cam_fwd.z < 0.25:
			_hide_south_by_cam = true

	# 4. Animate automatic double-leaf doors for player + party proximity (<= 3.2m)
	var all_party: Array[Vector3] = [player_pos]
	for pp in party_positions:
		all_party.append(pp)

	var any_near_door := false
	for d in _doors:
		var dpos := d["world_pos"] as Vector3
		var is_open := bool(d["is_open"])
		var trig := DOOR_RELEASE_DIST if is_open else DOOR_TRIGGER_DIST
		var near := false
		for p in all_party:
			if absf(p.y - dpos.y) <= 2.30 and Vector2(p.x - dpos.x, p.z - dpos.z).length() <= trig:
				near = true
				break
		if near:
			any_near_door = true
		d["is_open"] = near

		var ratio := float(d["open_ratio"])
		if dt >= 0.45:
			ratio = 1.0 if near else 0.0
		else:
			var rate := clampf(dt, 0.0, 0.1) / (DOOR_OPEN_SEC if near else DOOR_CLOSE_SEC)
			ratio = move_toward(ratio, 1.0 if near else 0.0, rate)
		d["open_ratio"] = ratio

		var ease := ratio * ratio * (3.0 - 2.0 * ratio)
		var open_rad := deg_to_rad(92.0) * ease * float(d["swing_sign"])
		var piv_l := d["piv_l"] as Node3D
		var piv_r := d["piv_r"] as Node3D
		if piv_l != null:
			piv_l.rotation.y = open_rad
		if piv_r != null:
			piv_r.rotation.y = -open_rad
		var cbody := d["closed_body"] as StaticBody3D
		if cbody != null:
			cbody.collision_layer = LAYER_SOLID if ratio < 0.15 else 0

	# 5. Smoothly reveal/slide North Roof (only when outside North looking South), FrontSouthFacadeGroup (including South roof slope), & 2F South Bridge
	var cam_outside_north := false
	if is_inside_tree() and get_viewport() != null:
		var acam := get_viewport().get_camera_3d()
		if acam != null:
			cam_outside_north = (acam.global_position.z < -21.2) or (acam.global_position.y > 9.35 and acam.global_position.z < -14.0)

	var roof_target := 1.0 if (_in_tavern and cam_fwd.z > 0.35 and cam_outside_north) else 0.0
	var south_target := 1.0 if (_in_tavern and not _on_south_balcony and _hide_south_by_cam) else 0.0
	var bridge_target := 1.0 if (_in_tavern and _floor_idx == 0) else 0.0
	var indoor_target := 1.0 if _in_tavern else 0.0

	if dt >= 0.45:
		_roof_hide_blend = roof_target
		_south_hide_blend = south_target
		_bridge_hide_blend = bridge_target
		_indoor_blend = indoor_target
	else:
		var rstep := clampf(dt, 0.0, 0.1) / REVEAL_SLIDE_SEC
		_roof_hide_blend = move_toward(_roof_hide_blend, roof_target, rstep)
		_south_hide_blend = move_toward(_south_hide_blend, south_target, rstep)
		_bridge_hide_blend = move_toward(_bridge_hide_blend, bridge_target, rstep)
		_indoor_blend = move_toward(_indoor_blend, indoor_target, rstep)

	_apply_reveal_transform(_upper_roof_group, _roof_hide_blend, Vector3(0.0, 6.2, 0.0))
	_apply_reveal_transform(_front_south_facade_group, _south_hide_blend, Vector3(0.0, -7.2, 0.0))
	_apply_reveal_transform(_south_bridge_2f_group, _bridge_hide_blend, Vector3(0.0, 0.0, 2.4))

	# 6. Camera blocker disengages cleanly inside or near doors
	if _cam_blocker_body != null:
		_cam_blocker_body.collision_layer = 0 if (_in_tavern or any_near_door or _on_south_balcony) else LAYER_CAMERA_WALL

	# 7. Room Title
	var room_title := ""
	if _on_north_deck:
		room_title = "晨风大酒馆 · 峡谷观景露台"
	elif _on_south_balcony:
		room_title = "晨风大酒馆 · 2F 广场阳台"
	elif _in_tavern:
		room_title = "晨风大酒馆 · 2F 环形回廊" if _floor_idx == 1 else "晨风大酒馆 · 1F 挑高大厅"

	return {
		"in_tavern": _in_tavern,
		"in_seamless_interior": _in_tavern,
		"floor_idx": _floor_idx,
		"room_title": room_title,
		"recommended_cam_dist": REC_CAM_DIST,
		"recommended_cam_pitch": REC_CAM_PITCH,
		"recommended_cam_fov": REC_CAM_FOV,
		"indoor_blend": _indoor_blend,
		"active_cam_blocker_rid": _cam_blocker_body.get_rid() if (_cam_blocker_body != null and _cam_blocker_body.collision_layer != 0) else RID(),
	}


func _apply_reveal_transform(grp: Node3D, blend: float, slide_offset: Vector3) -> void:
	if grp == null or not is_instance_valid(grp):
		return
	var t := clampf(blend, 0.0, 1.0)
	var ease := t * t * (3.0 - 2.0 * t)
	grp.position = slide_offset * ease
	grp.visible = t < 0.99
