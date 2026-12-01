extends Node3D
class_name R28GrandTavernBuilder

## Round 28 Expanded City 22.0m x 16.0m Double-Height Seamless Morningwind Grand Tavern Builder.
## Octopath II Chiaroscuro Showpiece (Target S2):
##   - Preserves exact 22x16m layout, automatic doors, cutaway reveal, 1F/2F/Balcony stairs,
##     Marta 30G inn, 8 locked Morris/Mia lines, and all colliders!
##   - Slanted Golden Window Sun-Shafts (5 volumetric god-ray beams streaming from South/West
##     leaded windows onto the oak floor & banquet tables).
##   - 3 Ornate Wrought-Iron Candle Chandeliers across the double-height nave + reduced 2F rail clutter.
##   - Twin Hearth Iron Cauldrons/Kettles + blazing 3D fire + rich #FF8C36 warm amber hearth pool.
##   - Exterior Euro Roof Dormers attached cleanly to South/North cutaway roof groups.

const R27Mats := preload("res://scripts/round27_nextgen/r27_hd2d_materials.gd")
const R27Props3D := preload("res://scripts/round27_nextgen/r27_prop_3d_library.gd")

const TAVERN_ORIGIN := Vector3(0.0, 26.4, -30.0)

const HALF_W := 11.0
const HALF_D := 8.0
const WALL_T := 0.40

const Y_FLOOR_1F := 0.04   # World Y = 26.44m
const Y_FLOOR_2F := 4.20   # World Y = 30.60m
const Y_EAVE := 7.00       # World Y = 33.40m
const Y_PEAK := 9.00       # World Y = 35.40m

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
const FLOOR_UP_WORLD_Y := 29.25
const FLOOR_DOWN_WORLD_Y := 28.75

const REC_CAM_DIST := 8.4
const REC_CAM_PITCH := -18.5
const REC_CAM_FOV := 52.0

var _mats: R27Mats = null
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
var _doors: Array[Dictionary] = []
var _hearth_flame_3d: Node3D = null
var _hearth_light: OmniLight3D = null
var _hearth_base_energy: float = 3.50
var _flicker_lights: Array[Dictionary] = []
var _godray_mats: Array[ShaderMaterial] = []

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


func build(parent: Node3D, mats: R27Mats) -> void:
	_mats = mats
	_clear_state()

	_root = Node3D.new()
	_root.name = "R28MorningwindGrandTavern"
	parent.add_child(_root)

	_persistent_group = _make_group("PersistentStructureGroup")
	_front_south_facade_group = _make_group("FrontSouthFacadeGroup")
	_south_bridge_2f_group = _make_group("SouthGallery2FBridgeGroup")
	_upper_roof_group = _make_group("UpperRoofGroup")
	_mats.mark_no_batch(_front_south_facade_group)
	_mats.mark_no_batch(_south_bridge_2f_group)
	_mats.mark_no_batch(_upper_roof_group)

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
	_build_chiaroscuro_window_sunshafts()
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
	_hearth_flame_3d = null
	_hearth_light = null
	_flicker_lights.clear()
	_godray_mats.clear()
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
	cs.position = _to_world(local_center)
	cs.rotation_degrees = rot_deg
	body.add_child(cs)


func _add_wedge_ramp_collider(body: StaticBody3D, cname: String, p_low_local: Vector3, p_high_local: Vector3, width_m: float, thick_m: float = 0.24) -> void:
	var p_low := _to_world(p_low_local)
	var p_high := _to_world(p_high_local)
	var delta := p_high - p_low
	var horiz := Vector3(delta.x, 0.0, delta.z)
	var hlen := horiz.length()
	if hlen < 0.05:
		return
	var fwd := horiz / hlen
	var side := Vector3(-fwd.z, 0.0, fwd.x).normalized() * (width_m * 0.5)
	var drop := Vector3(0.0, -thick_m, 0.0)

	var pts := PackedVector3Array([
		p_low - side, p_low + side, p_high + side, p_high - side,
		p_low - side + drop, p_low + side + drop, p_high + side + drop, p_high - side + drop,
	])
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	var cs := CollisionShape3D.new()
	cs.name = cname
	cs.shape = shape
	body.add_child(cs)


func _box_static(parent: Node3D, bname: String, local_center: Vector3, size: Vector3, tex_key: String, tile_m: float = 4.0, tint: Color = Color.WHITE, add_col: bool = true, col_layer: int = LAYER_SOLID) -> MeshInstance3D:
	return _mats.add_textured_box(parent, bname, _to_world(local_center), size, tex_key, tile_m, tint, add_col, col_layer)


func _box_vis_static(parent: Node3D, bname: String, local_center: Vector3, size: Vector3, tex_key: String, tile_m: float = 4.0, tint: Color = Color.WHITE) -> MeshInstance3D:
	return _mats.add_textured_box(parent, bname, _to_world(local_center), size, tex_key, tile_m, tint, false, LAYER_SOLID)


func _box_dyn(parent: Node3D, bname: String, local_center: Vector3, size: Vector3, tex_key: String, tile_m: float = 4.0, tint: Color = Color.WHITE, add_col: bool = false, col_layer: int = LAYER_SOLID) -> MeshInstance3D:
	return _mats.add_textured_box(parent, bname, _to_world(local_center), size, tex_key, tile_m, tint, add_col, col_layer, false)


func _panel_static(parent: Node3D, pname: String, local_center: Vector3, size: Vector3, tex_key: String, u_span: float, v_span: float, tint: Color = Color.WHITE, emissive: float = 0.0, add_col: bool = false, col_layer: int = LAYER_SOLID) -> MeshInstance3D:
	return _mats.add_panel_box(parent, pname, _to_world(local_center), size, tex_key, u_span, v_span, tint, emissive, add_col, col_layer, 0.0, true)


func _panel_dyn(parent: Node3D, pname: String, local_center: Vector3, size: Vector3, tex_key: String, u_span: float, v_span: float, tint: Color = Color.WHITE, emissive: float = 0.0, use_local_pos: bool = false) -> MeshInstance3D:
	var p := local_center if use_local_pos else _to_world(local_center)
	return _mats.add_panel_box(parent, pname, p, size, tex_key, u_span, v_span, tint, emissive, false, LAYER_SOLID, 0.0, false)


func _is_dyn_group(n: Node3D) -> bool:
	return n == _front_south_facade_group or n == _south_bridge_2f_group or n == _upper_roof_group


func _add_xform_box(parent: Node3D, bname: String, local_center: Vector3, rot_deg: Vector3, size: Vector3, tex_key: String, tile_m: float = 4.0, tint: Color = Color.WHITE) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b := Basis.from_euler(Vector3(deg_to_rad(rot_deg.x), deg_to_rad(rot_deg.y), deg_to_rad(rot_deg.z)))
	var hx := maxf(0.002, size.x * 0.5)
	var hy := maxf(0.002, size.y * 0.5)
	var hz := maxf(0.002, size.z * 0.5)
	var safe_t := maxf(0.25, tile_m)
	var ux := size.x / safe_t
	var uy := size.y / safe_t
	var uz := size.z / safe_t
	var c := [
		b * Vector3(-hx, -hy, -hz), b * Vector3( hx, -hy, -hz),
		b * Vector3( hx,  hy, -hz), b * Vector3(-hx,  hy, -hz),
		b * Vector3(-hx, -hy,  hz), b * Vector3( hx, -hy,  hz),
		b * Vector3( hx,  hy,  hz), b * Vector3(-hx,  hy,  hz),
	]
	_emit_quad(st, c[5], c[6], c[2], c[1], b * Vector3(1, 0, 0), Vector2(0, uy), Vector2(0, 0), Vector2(uz, 0), Vector2(uz, uy))
	_emit_quad(st, c[0], c[3], c[7], c[4], b * Vector3(-1, 0, 0), Vector2(0, uy), Vector2(0, 0), Vector2(uz, 0), Vector2(uz, uy))
	_emit_quad(st, c[3], c[2], c[6], c[7], b * Vector3(0, 1, 0), Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uz), Vector2(0, uz))
	_emit_quad(st, c[4], c[5], c[1], c[0], b * Vector3(0, -1, 0), Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uz), Vector2(0, uz))
	_emit_quad(st, c[4], c[7], c[6], c[5], b * Vector3(0, 0, 1), Vector2(0, uy), Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uy))
	_emit_quad(st, c[1], c[2], c[3], c[0], b * Vector3(0, 0, -1), Vector2(0, uy), Vector2(0, 0), Vector2(ux, 0), Vector2(ux, uy))
	st.generate_tangents()
	var mesh := st.commit()
	if mesh != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, _mats.get_world_mat(tex_key, Vector2.ONE, tint, false, false))
	var mi := MeshInstance3D.new()
	mi.name = bname
	mi.mesh = mesh
	mi.position = _to_world(local_center)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	return mi


func _add_glass_pane(parent: Node3D, pname: String, local_center: Vector3, size: Vector3, add_solid: bool = true) -> MeshInstance3D:
	var qm := BoxMesh.new()
	qm.size = size
	var mi := MeshInstance3D.new()
	mi.name = pname
	mi.mesh = qm
	mi.material_override = _glass_mat
	mi.position = _to_world(local_center)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if add_solid:
		_add_col_box(_solid_col_body, pname + "_Col", local_center, Vector3(maxf(0.18, size.x), size.y, maxf(0.18, size.z)))
	return mi


func _add_oak_mullion_window(vis_parent: Node3D, wname: String, center_pos: Vector3, width_m: float, height_m: float, along_x: bool, add_col: bool = true, cols: int = 2, rows: int = 2) -> void:
	var dyn := _is_dyn_group(vis_parent)
	var frame_t := 0.14
	var mull_t := 0.075
	var frame_d := 0.34
	var g_sz := Vector3(width_m - frame_t, height_m - frame_t, 0.04) if along_x else Vector3(0.04, height_m - frame_t, width_m - frame_t)
	_add_glass_pane(vis_parent, wname + "_Glass", center_pos, g_sz, add_col)

	var fn := Callable(self, "_box_dyn" if dyn else "_box_vis_static")
	if along_x:
		fn.call(vis_parent, wname + "_Sill", center_pos + Vector3(0.0, -height_m * 0.5 + 0.05, 0.0), Vector3(width_m + 0.14, 0.11, WALL_T + 0.12), "wood_oak_furniture", 2.0, Color.WHITE)
		fn.call(vis_parent, wname + "_Head", center_pos + Vector3(0.0, height_m * 0.5 - 0.05, 0.0), Vector3(width_m + 0.10, 0.12, WALL_T + 0.08), "timber_beam_dark", 2.0, Color.WHITE)
		for sgn: float in [-1.0, 1.0]:
			fn.call(vis_parent, wname + "_Jamb_%d" % int(sgn), center_pos + Vector3(sgn * (width_m * 0.5 - 0.05), 0.0, 0.0), Vector3(0.10, height_m - 0.12, frame_d), "timber_beam_dark", 2.0, Color.WHITE)
		for ci in range(1, cols):
			var mx := lerpf(-width_m * 0.5, width_m * 0.5, float(ci) / float(cols))
			fn.call(vis_parent, wname + "_VMull_%d" % ci, center_pos + Vector3(mx, 0.0, 0.0), Vector3(mull_t, height_m - 0.16, 0.12), "timber_beam_dark", 2.0, Color.WHITE)
		for ri in range(1, rows):
			var my := lerpf(-height_m * 0.5, height_m * 0.5, float(ri) / float(rows))
			fn.call(vis_parent, wname + "_HMull_%d" % ri, center_pos + Vector3(0.0, my, 0.0), Vector3(width_m - 0.16, mull_t, 0.12), "timber_beam_dark", 2.0, Color.WHITE)
	else:
		fn.call(vis_parent, wname + "_Sill", center_pos + Vector3(0.0, -height_m * 0.5 + 0.05, 0.0), Vector3(WALL_T + 0.12, 0.11, width_m + 0.14), "wood_oak_furniture", 2.0, Color.WHITE)
		fn.call(vis_parent, wname + "_Head", center_pos + Vector3(0.0, height_m * 0.5 - 0.05, 0.0), Vector3(WALL_T + 0.08, 0.12, width_m + 0.10), "timber_beam_dark", 2.0, Color.WHITE)
		for sgn: float in [-1.0, 1.0]:
			fn.call(vis_parent, wname + "_Jamb_%d" % int(sgn), center_pos + Vector3(0.0, 0.0, sgn * (width_m * 0.5 - 0.05)), Vector3(frame_d, height_m - 0.12, 0.10), "timber_beam_dark", 2.0, Color.WHITE)
		for ci in range(1, cols):
			var mz := lerpf(-width_m * 0.5, width_m * 0.5, float(ci) / float(cols))
			fn.call(vis_parent, wname + "_VMull_%d" % ci, center_pos + Vector3(0.0, 0.0, mz), Vector3(0.12, height_m - 0.16, mull_t), "timber_beam_dark", 2.0, Color.WHITE)
		for ri in range(1, rows):
			var my := lerpf(-height_m * 0.5, height_m * 0.5, float(ri) / float(rows))
			fn.call(vis_parent, wname + "_HMull_%d" % ri, center_pos + Vector3(0.0, my, 0.0), Vector3(0.12, mull_t, width_m - 0.16), "timber_beam_dark", 2.0, Color.WHITE)


func _add_balustrade_run(vis_parent: Node3D, rname: String, p0: Vector3, p1: Vector3, height_m: float = 1.05, add_guard_col: bool = true) -> void:
	var delta := p1 - p0
	var length := Vector2(delta.x, delta.z).length()
	if length < 0.2:
		return
	var mid := (p0 + p1) * 0.5
	var along_x := absf(delta.x) >= absf(delta.z)
	var dyn := _is_dyn_group(vis_parent)

	var sz_x := length if along_x else 0.12
	var sz_z := 0.12 if along_x else length

	if dyn:
		_box_dyn(vis_parent, rname + "_Curb", mid + Vector3(0.0, 0.07, 0.0), Vector3(sz_x, 0.14, sz_z), "timber_beam_dark", 2.0)
		_box_dyn(vis_parent, rname + "_Mid", mid + Vector3(0.0, height_m * 0.50, 0.0), Vector3(sz_x * 0.99, 0.08, sz_z * 0.85), "wood_oak_furniture", 2.0)
		_box_dyn(vis_parent, rname + "_Top", mid + Vector3(0.0, height_m - 0.05, 0.0), Vector3(sz_x + (0.08 if along_x else 0.04), 0.10, sz_z + (0.04 if along_x else 0.08)), "timber_beam_dark", 2.0)
	else:
		_box_vis_static(vis_parent, rname + "_Curb", mid + Vector3(0.0, 0.07, 0.0), Vector3(sz_x, 0.14, sz_z), "timber_beam_dark", 2.0)
		_box_vis_static(vis_parent, rname + "_Mid", mid + Vector3(0.0, height_m * 0.50, 0.0), Vector3(sz_x * 0.99, 0.08, sz_z * 0.85), "wood_oak_furniture", 2.0)
		_box_vis_static(vis_parent, rname + "_Top", mid + Vector3(0.0, height_m - 0.05, 0.0), Vector3(sz_x + (0.08 if along_x else 0.04), 0.10, sz_z + (0.04 if along_x else 0.08)), "timber_beam_dark", 2.0)

	var n_posts := maxi(2, int(ceil(length / 1.8)) + 1)
	for i in range(n_posts):
		var t := float(i) / float(n_posts - 1) - 0.5
		var off := Vector3(t * length, height_m * 0.5, 0.0) if along_x else Vector3(0.0, height_m * 0.5, t * length)
		if dyn:
			_box_dyn(vis_parent, "%s_Post_%d" % [rname, i], mid + off, Vector3(0.14, height_m, 0.14), "timber_beam_dark", 2.0)
		else:
			_box_vis_static(vis_parent, "%s_Post_%d" % [rname, i], mid + off, Vector3(0.14, height_m, 0.14), "timber_beam_dark", 2.0)
	var n_bal := maxi(1, int(floor(length / 0.48)))
	for bi in range(1, n_bal):
		var t2 := float(bi) / float(n_bal) - 0.5
		var off2 := Vector3(t2 * length, height_m * 0.48, 0.0) if along_x else Vector3(0.0, height_m * 0.48, t2 * length)
		if dyn:
			_box_dyn(vis_parent, "%s_Bal_%d" % [rname, bi], mid + off2, Vector3(0.06, height_m - 0.22, 0.06), "wood_oak_furniture", 2.0)
		else:
			_box_vis_static(vis_parent, "%s_Bal_%d" % [rname, bi], mid + off2, Vector3(0.06, height_m - 0.22, 0.06), "wood_oak_furniture", 2.0)

	if add_guard_col:
		var col_sz := Vector3(length, height_m + 0.15, 0.20) if along_x else Vector3(0.20, height_m + 0.15, length)
		_add_col_box(_rail_col_body, rname + "_GuardCol", mid + Vector3(0.0, (height_m + 0.15) * 0.5, 0.0), col_sz)


func _add_wall_lamp(parent: Node3D, lname: String, local_pos: Vector3, offset_dir: Vector3, light_energy: float = 1.15, light_range: float = 7.5, flicker: bool = false) -> void:
	var wpos := _to_world(local_pos)
	var dyn := _is_dyn_group(parent)
	R27Props3D.add_3d_lantern(parent, _mats, lname + "_Lantern3D", wpos + offset_dir * 0.18 - Vector3(0.0, 0.34, 0.0), 0.46, 0.56, 1.55, not dyn)
	var arm_sz := Vector3(0.06, 0.06, 0.24) if absf(offset_dir.z) > 0.5 else Vector3(0.24, 0.06, 0.06)
	if _is_dyn_group(parent):
		_box_dyn(parent, lname + "_Arm", local_pos + offset_dir * 0.10 + Vector3(0.0, 0.24, 0.0), arm_sz, "timber_beam_dark", 1.0)
	else:
		_box_vis_static(parent, lname + "_Arm", local_pos + offset_dir * 0.10 + Vector3(0.0, 0.24, 0.0), arm_sz, "timber_beam_dark", 1.0)
	var ol := OmniLight3D.new()
	ol.name = lname + "_Omni"
	ol.position = wpos + offset_dir * 0.36
	ol.light_color = Color("#FFCE7E")
	ol.light_energy = light_energy
	ol.omni_range = light_range
	ol.omni_attenuation = 1.35
	ol.shadow_enabled = false
	parent.add_child(ol)
	if flicker:
		_flicker_lights.append({"light": ol, "base": light_energy, "phase": local_pos.x * 0.7 + local_pos.z * 0.5})


# ---------------------------------------------------------------------------
# Floors, Decks, Perimeter Walls, Doors & Split Roof
# ---------------------------------------------------------------------------
func _build_floors_decks_and_balconies() -> void:
	_box_static(_persistent_group, "Floor1F_MainOak", Vector3(0.0, Y_FLOOR_1F - 0.12, 0.0), Vector3(22.0, 0.24, 16.0), "wood_planks_oak", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box_static(_persistent_group, "Porch1F_SouthDeck", Vector3(0.0, Y_FLOOR_1F - 0.12, 9.30), Vector3(22.0, 0.24, 2.60), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box_vis_static(_persistent_group, "Porch1F_ThresholdVisual", Vector3(0.0, 0.018, 10.74), Vector3(22.0, 0.036, 0.28), "curb_stone", 4.0)
	_add_wedge_ramp_collider(_walk_col_body, "Porch1F_EntryRamp", Vector3(0.0, 0.0, 10.96), Vector3(0.0, Y_FLOOR_1F, 10.60), 22.0, 0.20)

	# Rear North Sunset Viewing Deck
	_box_static(_persistent_group, "Deck1F_RearSunset", Vector3(0.0, Y_FLOOR_1F - 0.12, -10.10), Vector3(22.0, 0.24, 4.20), "wood_deck_bridge", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box_vis_static(_persistent_group, "Deck1F_NorthFascia", Vector3(0.0, -0.14, -12.14), Vector3(22.1, 0.36, 0.16), "timber_beam_dark", 4.0)
	for px: float in [-10.4, -5.2, 0.0, 5.2, 10.4]:
		_box_vis_static(_persistent_group, "Deck1F_Pier_%.1f" % px, Vector3(px, -0.18, -11.95), Vector3(0.45, 0.36, 0.45), "stone_foundation", 2.0)

	_add_balustrade_run(_persistent_group, "Deck1F_RailN", Vector3(-10.92, Y_FLOOR_1F, -12.12), Vector3(10.92, Y_FLOOR_1F, -12.12), 1.05, true)
	_add_balustrade_run(_persistent_group, "Deck1F_RailW", Vector3(-10.92, Y_FLOOR_1F, -12.12), Vector3(-10.92, Y_FLOOR_1F, -8.05), 1.05, true)
	_add_balustrade_run(_persistent_group, "Deck1F_RailE", Vector3(10.92, Y_FLOOR_1F, -12.12), Vector3(10.92, Y_FLOOR_1F, -8.05), 1.05, true)

	for tx: float in [-6.8, 4.4, 8.4]:
		var tb_pos := Vector3(tx, Y_FLOOR_1F, -10.20)
		_box_static(_persistent_group, "Deck1F_TableTop_%.1f" % tx, tb_pos + Vector3(0.0, 0.74, 0.0), Vector3(1.15, 0.10, 1.15), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
		_box_vis_static(_persistent_group, "Deck1F_TablePed_%.1f" % tx, tb_pos + Vector3(0.0, 0.35, 0.0), Vector3(0.28, 0.70, 0.28), "timber_beam_dark", 2.0)
		R27Props3D.add_3d_beer_mugs(_persistent_group, _mats, "Deck1F_TableMugs_%.1f" % tx, _to_world(tb_pos + Vector3(0.0, 0.79, 0.0)), 1.0, 0.0)
		for sx: float in [-0.82, 0.82]:
			_box_static(_persistent_group, "Deck1F_Stool_%.1f_%.1f" % [tx, sx], tb_pos + Vector3(sx, 0.24, 0.0), Vector3(0.42, 0.48, 0.42), "wood_oak_furniture", 1.5, Color.WHITE, true, LAYER_SOLID)
		_record_audit("deck1f_table_%.1f" % tx, "furniture", tb_pos, Vector3(1.15, 0.80, 1.15), 26.44, _persistent_group)

	for fx: float in [-9.0, -4.4, 4.4, 9.0]:
		R27Props3D.add_3d_flower_box(_persistent_group, _mats, "Deck1F_Flower_%.1f" % fx, _to_world(Vector3(fx, Y_FLOOR_1F, -11.75)), 1.15, 0.58, 0.0, true)
	for lx: float in [-7.6, -2.0, 2.0, 7.6]:
		_add_wall_lamp(_persistent_group, "Deck1F_RailLamp_%.1f" % lx, Vector3(lx, Y_FLOOR_1F + 1.35, -12.05), Vector3(0.0, 0.0, 0.12), 1.35, 9.0, false)

	# 2F South Balcony Colliders (persistent)
	_add_col_box(_walk_col_body, "Balcony2F_SouthFloor_Col", Vector3(0.0, Y_FLOOR_2F - 0.12, 9.20), Vector3(13.0, 0.24, 2.40))
	_add_col_box(_rail_col_body, "Balcony2F_SouthRailS_Col", Vector3(0.0, Y_FLOOR_2F + 0.56, 10.35), Vector3(13.0, 1.12, 0.20))
	_add_col_box(_rail_col_body, "Balcony2F_SouthRailW_Col", Vector3(-6.45, Y_FLOOR_2F + 0.56, 9.20), Vector3(0.20, 1.12, 2.40))
	_add_col_box(_rail_col_body, "Balcony2F_SouthRailE_Col", Vector3(6.45, Y_FLOOR_2F + 0.56, 9.20), Vector3(0.20, 1.12, 2.40))

	# 2F North Terrace overlooking Chapel & Summit
	_box_static(_persistent_group, "Terrace2F_NorthFloor", Vector3(0.0, Y_FLOOR_2F - 0.12, -9.20), Vector3(13.0, 0.24, 2.40), "wood_deck_bridge", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box_vis_static(_persistent_group, "Terrace2F_TrimEdge", Vector3(0.0, Y_FLOOR_2F - 0.14, -10.38), Vector3(13.1, 0.28, 0.12), "timber_beam_dark", 4.0)
	for tx2: float in [-6.2, -2.4, 2.4, 6.2]:
		_box_vis_static(_persistent_group, "Terrace2F_Post_%.1f" % tx2, Vector3(tx2, (Y_FLOOR_1F + Y_FLOOR_2F - 0.24) * 0.5, -10.22), Vector3(0.24, Y_FLOOR_2F - Y_FLOOR_1F - 0.24, 0.24), "timber_beam_dark", 2.0)
		_add_xform_box(_persistent_group, "Terrace2F_Brace_%.1f" % tx2, Vector3(tx2, Y_FLOOR_2F - 0.65, -9.50), Vector3(42.0, 0.0, 0.0), Vector3(0.18, 0.18, 1.35), "timber_beam_dark", 2.0)
	_add_balustrade_run(_persistent_group, "Terrace2F_RailN", Vector3(-6.45, Y_FLOOR_2F, -10.34), Vector3(6.45, Y_FLOOR_2F, -10.34), 1.05, true)
	_add_balustrade_run(_persistent_group, "Terrace2F_RailW", Vector3(-6.45, Y_FLOOR_2F, -10.34), Vector3(-6.45, Y_FLOOR_2F, -8.05), 1.05, true)
	_add_balustrade_run(_persistent_group, "Terrace2F_RailE", Vector3(6.45, Y_FLOOR_2F, -10.34), Vector3(6.45, Y_FLOOR_2F, -8.05), 1.05, true)
	for cx: float in [-4.2, 4.2]:
		_box_static(_persistent_group, "Terrace2F_Bistro_%.1f" % cx, Vector3(cx, Y_FLOOR_2F + 0.72, -9.25), Vector3(0.95, 0.08, 0.95), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
		_box_vis_static(_persistent_group, "Terrace2F_BistroLeg_%.1f" % cx, Vector3(cx, Y_FLOOR_2F + 0.34, -9.25), Vector3(0.22, 0.68, 0.22), "timber_beam_dark", 2.0)
		R27Props3D.add_3d_beer_mugs(_persistent_group, _mats, "Terrace2F_BistroMugs_%.1f" % cx, _to_world(Vector3(cx, Y_FLOOR_2F + 0.76, -9.25)), 0.90, 0.0)
	for f2x: float in [-4.8, 4.8]:
		R27Props3D.add_3d_flower_box(_persistent_group, _mats, "Terrace2F_Flower_%.1f" % f2x, _to_world(Vector3(f2x, Y_FLOOR_2F, -10.05)), 1.05, 0.54, 0.0, true)
	_add_wall_lamp(_persistent_group, "Terrace2F_LampL", Vector3(-1.75, Y_FLOOR_2F + 1.80, -8.04), Vector3(0.0, 0.0, -1.0), 1.85, 10.5, false)
	_add_wall_lamp(_persistent_group, "Terrace2F_LampR", Vector3(1.75, Y_FLOOR_2F + 1.80, -8.04), Vector3(0.0, 0.0, -1.0), 1.85, 10.5, false)
	_add_wall_lamp(_persistent_group, "Terrace2F_PostLampL", Vector3(-6.35, Y_FLOOR_2F + 1.39, -10.34), Vector3(0.0, 0.0, 0.12), 1.55, 9.5, false)
	_add_wall_lamp(_persistent_group, "Terrace2F_PostLampR", Vector3(6.35, Y_FLOOR_2F + 1.39, -10.34), Vector3(0.0, 0.0, 0.12), 1.55, 9.5, false)
	var ter_bounce := OmniLight3D.new()
	ter_bounce.name = "Terrace2F_WarmBounce"
	ter_bounce.position = _to_world(Vector3(0.0, Y_FLOOR_2F + 2.40, -9.80))
	ter_bounce.light_color = Color("#FFE2AA")
	ter_bounce.light_energy = 1.65
	ter_bounce.omni_range = 11.5
	ter_bounce.omni_attenuation = 1.25
	ter_bounce.shadow_enabled = false
	_persistent_group.add_child(ter_bounce)


func _build_perimeter_walls_and_windows() -> void:
	# ---- A. FRONT SOUTH FACADE (Cutaway Dynamic Group, static_batch = false!) ----
	for seg_x in [[-11.0, -1.80], [1.80, 11.0]]:
		var w := float(seg_x[1]) - float(seg_x[0])
		var cx := (float(seg_x[0]) + float(seg_x[1])) * 0.5
		_add_col_box(_solid_col_body, "WallSouth1F_Col_%.1f" % cx, Vector3(cx, 2.10, 7.80), Vector3(w, 4.16, WALL_T))
	for seg_2x in [[-11.0, -1.30], [1.30, 11.0]]:
		var w2 := float(seg_2x[1]) - float(seg_2x[0])
		var cx2 := (float(seg_2x[0]) + float(seg_2x[1])) * 0.5
		_add_col_box(_solid_col_body, "WallSouth2F_Col_%.1f" % cx2, Vector3(cx2, Y_FLOOR_2F + 1.40, 7.80), Vector3(w2, 2.80, WALL_T))

	var s_piers := [[-11.0, -9.6], [-6.8, -5.6], [-2.8, -1.8], [1.8, 2.8], [5.6, 6.8], [9.6, 11.0]]
	for p in s_piers:
		var x0 := float(p[0])
		var x1 := float(p[1])
		var pw := x1 - x0
		var pcx := (x0 + x1) * 0.5
		_box_dyn(_front_south_facade_group, "South1F_PierStone_%.1f" % pcx, Vector3(pcx, 0.36, 7.80), Vector3(pw, 0.72, WALL_T), "stone_foundation", 4.0)
		_box_dyn(_front_south_facade_group, "South1F_PierPlaster_%.1f" % pcx, Vector3(pcx, 2.46, 7.80), Vector3(pw, 3.48, WALL_T), "plaster_timber_cream", 4.0)
		_box_dyn(_front_south_facade_group, "South1F_PierTimber_%.1f" % pcx, Vector3(pcx, 2.10, 7.80), Vector3(0.22, 4.16, WALL_T + 0.06), "timber_beam_dark", 2.0)

	var s_wins := [[-9.6, -6.8], [-5.6, -2.8], [2.8, 5.6], [6.8, 9.6]]
	for wi in range(s_wins.size()):
		var wx0 := float(s_wins[wi][0])
		var wx1 := float(s_wins[wi][1])
		var ww := wx1 - wx0
		var wcx := (wx0 + wx1) * 0.5
		_box_dyn(_front_south_facade_group, "South1F_WinApron_%d" % wi, Vector3(wcx, 0.345, 7.80), Vector3(ww, 0.69, WALL_T), "stone_foundation", 4.0)
		_box_dyn(_front_south_facade_group, "South1F_WinLintel_%d" % wi, Vector3(wcx, 3.845, 7.80), Vector3(ww, 0.71, WALL_T), "plaster_timber_cream", 4.0)
		_add_oak_mullion_window(_front_south_facade_group, "South1F_Win_%d" % wi, Vector3(wcx, 2.09, 7.80), ww, 2.80, true, false, 3, 2)
		R27Props3D.add_3d_flower_box(_front_south_facade_group, _mats, "Porch1F_FlowerBox_%d" % wi, _to_world(Vector3(wcx, Y_FLOOR_1F, 8.28)), 1.35, 0.62, 0.0, false)

	_box_dyn(_front_south_facade_group, "South1F_DoorHeader", Vector3(0.0, 3.67, 7.80), Vector3(3.60, 1.06, WALL_T), "plaster_timber_cream", 4.0)
	_box_dyn(_front_south_facade_group, "South1F_DoorArchBeam", Vector3(0.0, 3.22, 7.80), Vector3(4.00, 0.22, WALL_T + 0.14), "timber_beam_dark", 2.0)
	_box_dyn(_front_south_facade_group, "South_BeltTimber", Vector3(0.0, Y_FLOOR_2F - 0.12, 7.80), Vector3(22.1, 0.24, WALL_T + 0.10), "timber_beam_dark", 4.0)

	var s2_piers := [[-11.0, -9.5], [-6.5, -5.5], [-2.5, -1.3], [1.3, 2.5], [5.5, 6.5], [9.5, 11.0]]
	for p2 in s2_piers:
		var x0 := float(p2[0])
		var x1 := float(p2[1])
		var pw := x1 - x0
		var pcx := (x0 + x1) * 0.5
		_box_dyn(_front_south_facade_group, "South2F_Pier_%.1f" % pcx, Vector3(pcx, Y_FLOOR_2F + 1.40, 7.80), Vector3(pw, 2.80, WALL_T), "plaster_timber_cream", 4.0)
		_box_dyn(_front_south_facade_group, "South2F_PierTrim_%.1f" % pcx, Vector3(pcx, Y_FLOOR_2F + 1.40, 7.80), Vector3(0.20, 2.80, WALL_T + 0.06), "timber_beam_dark", 2.0)

	var s2_wins := [[-9.5, -6.5], [-5.5, -2.5], [2.5, 5.5], [6.5, 9.5]]
	for w2i in range(s2_wins.size()):
		var wx0 := float(s2_wins[w2i][0])
		var wx1 := float(s2_wins[w2i][1])
		var ww := wx1 - wx0
		var wcx := (wx0 + wx1) * 0.5
		_box_dyn(_front_south_facade_group, "South2F_WinApron_%d" % w2i, Vector3(wcx, Y_FLOOR_2F + 0.28, 7.80), Vector3(ww, 0.56, WALL_T), "plaster_warm_ochre", 4.0)
		_box_dyn(_front_south_facade_group, "South2F_WinLintel_%d" % w2i, Vector3(wcx, Y_FLOOR_2F + 2.58, 7.80), Vector3(ww, 0.44, WALL_T), "plaster_timber_cream", 4.0)
		_add_oak_mullion_window(_front_south_facade_group, "South2F_Win_%d" % w2i, Vector3(wcx, Y_FLOOR_2F + 1.46, 7.80), ww, 1.80, true, false, 3, 2)

	_box_dyn(_front_south_facade_group, "South2F_DoorLintel", Vector3(0.0, Y_FLOOR_2F + 2.62, 7.80), Vector3(2.60, 0.36, WALL_T), "plaster_timber_cream", 4.0)
	_box_dyn(_front_south_facade_group, "South_TopEaveBeam", Vector3(0.0, Y_EAVE - 0.12, 7.80), Vector3(22.1, 0.24, WALL_T + 0.10), "timber_beam_dark", 4.0)

	for cx: float in [-10.5, -6.5, -2.4, 2.4, 6.5, 10.5]:
		_box_dyn(_front_south_facade_group, "PorchCol_Base_%.1f" % cx, Vector3(cx, Y_FLOOR_1F + 0.26, 10.32), Vector3(0.42, 0.52, 0.42), "stone_foundation", 2.0, Color.WHITE, true, LAYER_SOLID)
		_box_dyn(_front_south_facade_group, "PorchCol_Post_%.1f" % cx, Vector3(cx, 2.26, 10.32), Vector3(0.28, 3.48, 0.28), "timber_beam_dark", 2.0, Color.WHITE, true, LAYER_SOLID)
		_box_dyn(_front_south_facade_group, "PorchCol_Cap_%.1f" % cx, Vector3(cx, 3.92, 10.32), Vector3(0.42, 0.20, 0.42), "wood_oak_furniture", 2.0)

	_box_dyn(_front_south_facade_group, "Porch1F_CeilingBeamFront", Vector3(0.0, 3.96, 10.32), Vector3(22.0, 0.28, 0.32), "timber_beam_dark", 4.0)
	_box_dyn(_front_south_facade_group, "Porch1F_WingRoofW", Vector3(-8.75, 4.10, 9.30), Vector3(4.50, 0.24, 2.60), "roof_terracotta", 4.0)
	_box_dyn(_front_south_facade_group, "Porch1F_WingRoofE", Vector3(8.75, 4.10, 9.30), Vector3(4.50, 0.24, 2.60), "roof_terracotta", 4.0)
	_box_dyn(_front_south_facade_group, "Balcony2F_SouthDeck", Vector3(0.0, Y_FLOOR_2F - 0.12, 9.20), Vector3(13.0, 0.24, 2.40), "wood_deck_bridge", 4.0)
	_add_balustrade_run(_front_south_facade_group, "Balcony2F_SouthRailS", Vector3(-6.45, Y_FLOOR_2F, 10.34), Vector3(6.45, Y_FLOOR_2F, 10.34), 1.05, false)
	_add_balustrade_run(_front_south_facade_group, "Balcony2F_SouthRailW", Vector3(-6.45, Y_FLOOR_2F, 10.34), Vector3(-6.45, Y_FLOOR_2F, 8.05), 1.05, false)
	_add_balustrade_run(_front_south_facade_group, "Balcony2F_SouthRailE", Vector3(6.45, Y_FLOOR_2F, 10.34), Vector3(6.45, Y_FLOOR_2F, 8.05), 1.05, false)

	_box_dyn(_front_south_facade_group, "TavernSignBracket", Vector3(2.40, 3.45, 10.68), Vector3(0.10, 0.10, 0.72), "timber_beam_dark", 1.0)
	R27Props3D.add_3d_shop_sign(_front_south_facade_group, _mats, "TavernHangingSign", _to_world(Vector3(2.40, 2.22, 10.95)), "tavern", 1.45, 1.12, 0.0, false)
	for px_l: float in [-2.35, 2.35, -6.50, 6.50]:
		_add_wall_lamp(_front_south_facade_group, "PorchLamp_%.1f" % px_l, Vector3(px_l, 2.65, 10.42), Vector3(0.0, 0.0, 1.0), 1.35, 8.5, false)
	for b_fl: float in [-4.5, 4.5]:
		R27Props3D.add_3d_flower_box(_front_south_facade_group, _mats, "Balcony2F_Flower_%.1f" % b_fl, _to_world(Vector3(b_fl, Y_FLOOR_2F, 10.06)), 1.15, 0.56, 0.0, false)

	# ---- B. REAR NORTH CANYON WALL (Persistent Static Batched) ----
	var n_piers := [[-11.0, -6.2], [-2.2, -1.6], [1.6, 2.2], [6.2, 6.6], [10.6, 11.0]]
	for np in n_piers:
		var x0 := float(np[0])
		var x1 := float(np[1])
		var pw := x1 - x0
		var pcx := (x0 + x1) * 0.5
		if x0 < -10.5:
			_box_static(_persistent_group, "North1F_StairWallLow", Vector3(-8.60, 0.95, -7.80), Vector3(4.80, 1.90, WALL_T), "stone_foundation", 4.0)
			_box_static(_persistent_group, "North1F_StairWallPierL", Vector3(-10.60, 3.05, -7.80), Vector3(0.80, 2.30, WALL_T), "plaster_timber_cream", 4.0)
			_box_static(_persistent_group, "North1F_StairWallPierR", Vector3(-6.50, 3.05, -7.80), Vector3(0.60, 2.30, WALL_T), "plaster_timber_cream", 4.0)
			_add_oak_mullion_window(_persistent_group, "North1F_StairWin", Vector3(-8.50, 2.95, -7.80), 3.40, 2.10, true, true, 3, 2)
		else:
			_box_static(_persistent_group, "North1F_Pier_%.1f" % pcx, Vector3(pcx, 2.10, -7.80), Vector3(pw, 4.16, WALL_T), "plaster_timber_cream", 4.0)
			_box_vis_static(_persistent_group, "North1F_PierTrim_%.1f" % pcx, Vector3(pcx, 2.10, -7.80), Vector3(minf(pw, 0.24), 4.16, WALL_T + 0.08), "timber_beam_dark", 2.0)

	var n_wins := [[-6.2, -2.2], [2.2, 6.2], [6.6, 10.6]]
	for nwi in range(n_wins.size()):
		var nx0 := float(n_wins[nwi][0])
		var nx1 := float(n_wins[nwi][1])
		var nww := nx1 - nx0
		var nwcx := (nx0 + nx1) * 0.5
		_box_static(_persistent_group, "North1F_Curb_%d" % nwi, Vector3(nwcx, 0.12, -7.80), Vector3(nww, 0.24, WALL_T), "stone_foundation", 4.0)
		_box_static(_persistent_group, "North1F_Lintel_%d" % nwi, Vector3(nwcx, 3.82, -7.80), Vector3(nww, 0.76, WALL_T), "plaster_timber_cream", 4.0)
		_add_oak_mullion_window(_persistent_group, "North1F_CanyonWin_%d" % nwi, Vector3(nwcx, 1.84, -7.80), nww, 3.20, true, true, 4, 2)

	_box_static(_persistent_group, "North1F_DoorHeader", Vector3(0.0, 3.72, -7.80), Vector3(3.20, 0.96, WALL_T), "plaster_timber_cream", 4.0)
	_box_vis_static(_persistent_group, "North1F_DoorArchBeam", Vector3(0.0, 3.30, -7.80), Vector3(3.60, 0.20, WALL_T + 0.14), "timber_beam_dark", 2.0)
	_box_vis_static(_persistent_group, "North_BeltTimber", Vector3(0.0, Y_FLOOR_2F - 0.12, -7.80), Vector3(22.1, 0.24, WALL_T + 0.10), "timber_beam_dark", 4.0)

	var n2_piers := [[-11.0, -6.2], [-2.2, -1.8], [1.8, 2.2], [6.2, 6.8], [10.2, 11.0]]
	for np2 in n2_piers:
		var x0 := float(np2[0])
		var x1 := float(np2[1])
		var pw := x1 - x0
		var pcx := (x0 + x1) * 0.5
		_box_static(_persistent_group, "North2F_Pier_%.1f" % pcx, Vector3(pcx, Y_FLOOR_2F + 1.40, -7.80), Vector3(pw, 2.80, WALL_T), "plaster_timber_cream", 4.0)
		_box_vis_static(_persistent_group, "North2F_PierTrim_%.1f" % pcx, Vector3(pcx, Y_FLOOR_2F + 1.40, -7.80), Vector3(minf(pw, 0.22), 2.80, WALL_T + 0.06), "timber_beam_dark", 2.0)

	var n2_wins := [[-6.2, -2.2], [2.2, 6.2], [6.8, 10.2]]
	for n2i in range(n2_wins.size()):
		var wx0 := float(n2_wins[n2i][0])
		var wx1 := float(n2_wins[n2i][1])
		var ww := wx1 - wx0
		var wcx := (wx0 + wx1) * 0.5
		_box_static(_persistent_group, "North2F_WinApron_%d" % n2i, Vector3(wcx, Y_FLOOR_2F + 0.18, -7.80), Vector3(ww, 0.36, WALL_T), "tavern_wood_wainscot", 4.0)
		_box_static(_persistent_group, "North2F_WinLintel_%d" % n2i, Vector3(wcx, Y_FLOOR_2F + 2.60, -7.80), Vector3(ww, 0.40, WALL_T), "plaster_timber_cream", 4.0)
		_add_oak_mullion_window(_persistent_group, "North2F_Win_%d" % n2i, Vector3(wcx, Y_FLOOR_2F + 1.38, -7.80), ww, 2.04, true, true, 3, 2)

	_box_static(_persistent_group, "North2F_DoorLintel", Vector3(0.0, Y_FLOOR_2F + 2.62, -7.80), Vector3(3.60, 0.36, WALL_T), "plaster_timber_cream", 4.0)
	_box_vis_static(_persistent_group, "North_TopEaveBeam", Vector3(0.0, Y_EAVE - 0.12, -7.80), Vector3(22.1, 0.24, WALL_T + 0.10), "timber_beam_dark", 4.0)

	# ---- C. EAST & WEST SIDE WALLS + GABLE TRIANGLES ----
	for sgn: float in [-1.0, 1.0]:
		var wx: float = sgn * 10.80
		var side_tag := "E" if sgn > 0.0 else "W"
		_box_static(_persistent_group, "Wall%s_1F_Plinth" % side_tag, Vector3(wx, 0.38, 0.0), Vector3(WALL_T, 0.76, 15.20), "stone_foundation", 4.0)
		_box_static(_persistent_group, "Wall%s_1F_Upper" % side_tag, Vector3(wx, 2.48, 0.0), Vector3(WALL_T, 3.44, 15.20), "plaster_timber_cream", 5.0)
		_box_static(_persistent_group, "Wall%s_1F_Wainscot" % side_tag, Vector3(wx - sgn * 0.22, 0.72, 0.0), Vector3(0.06, 1.36, 15.10), "tavern_wood_wainscot", 4.0)

		var side2_piers := [[-7.6, -5.6], [-2.8, 2.4], [5.2, 7.6]]
		for sp2 in side2_piers:
			var z0 := float(sp2[0])
			var z1 := float(sp2[1])
			var pd := z1 - z0
			var pcz := (z0 + z1) * 0.5
			_box_static(_persistent_group, "Wall%s_2F_Pier_%.1f" % [side_tag, pcz], Vector3(wx, Y_FLOOR_2F + 1.40, pcz), Vector3(WALL_T, 2.80, pd), "plaster_timber_cream", 4.0)
		for sz_w in [[-5.6, -2.8], [2.4, 5.2]]:
			var z0 := float(sz_w[0])
			var z1 := float(sz_w[1])
			var wd := z1 - z0
			var wcz := (z0 + z1) * 0.5
			_box_static(_persistent_group, "Wall%s_2F_Apron_%.1f" % [side_tag, wcz], Vector3(wx, Y_FLOOR_2F + 0.32, wcz), Vector3(WALL_T, 0.64, wd), "plaster_warm_ochre", 4.0)
			_box_static(_persistent_group, "Wall%s_2F_Lintel_%.1f" % [side_tag, wcz], Vector3(wx, Y_FLOOR_2F + 2.58, wcz), Vector3(WALL_T, 0.44, wd), "plaster_timber_cream", 4.0)
			_add_oak_mullion_window(_persistent_group, "Wall%s_2F_Win_%.1f" % [side_tag, wcz], Vector3(wx, Y_FLOOR_2F + 1.48, wcz), wd, 1.68, false, true, 2, 2)

		_box_vis_static(_persistent_group, "Wall%s_Belt2F" % side_tag, Vector3(wx, Y_FLOOR_2F - 0.12, 0.0), Vector3(WALL_T + 0.08, 0.24, 15.20), "timber_beam_dark", 4.0)
		_box_vis_static(_persistent_group, "Wall%s_BeltEave" % side_tag, Vector3(wx, Y_EAVE - 0.12, 0.0), Vector3(WALL_T + 0.08, 0.24, 15.20), "timber_beam_dark", 4.0)
		for pz: float in [-6.8, -3.4, 0.0, 3.4, 6.8]:
			_box_vis_static(_persistent_group, "Wall%s_TimberPost_%.1f" % [side_tag, pz], Vector3(wx, Y_EAVE * 0.5, pz), Vector3(WALL_T + 0.08, Y_EAVE, 0.24), "timber_beam_dark", 2.0)

		_build_gable_prism(_persistent_group, "Wall%s_GablePeak" % side_tag, wx, WALL_T, 16.0, Y_EAVE, Y_PEAK)


func _build_gable_prism(parent: Node3D, gname: String, center_x: float, thick_x: float, base_z: float, y_base: float, y_peak: float) -> void:
	var hx := thick_x * 0.5
	var hz := base_z * 0.5
	var h := y_peak - y_base
	var tile := 4.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	_emit_tri(st, Vector3(hx, 0.0, -hz), Vector3(hx, h, 0.0), Vector3(hx, 0.0, hz), Vector3(1, 0, 0), Vector2(0.0, h / tile), Vector2(hz / tile, 0.0), Vector2(base_z / tile, h / tile))
	_emit_tri(st, Vector3(-hx, 0.0, hz), Vector3(-hx, h, 0.0), Vector3(-hx, 0.0, -hz), Vector3(-1, 0, 0), Vector2(0.0, h / tile), Vector2(hz / tile, 0.0), Vector2(base_z / tile, h / tile))
	var n_pz := Vector3(0.0, hz, h).normalized()
	var n_nz := Vector3(0.0, hz, -h).normalized()
	_emit_quad(st, Vector3(-hx, 0.0, hz), Vector3(-hx, h, 0.0), Vector3(hx, h, 0.0), Vector3(hx, 0.0, hz), n_pz, Vector2(0, 1), Vector2(0, 0), Vector2(0.2, 0), Vector2(0.2, 1))
	_emit_quad(st, Vector3(hx, 0.0, -hz), Vector3(hx, h, 0.0), Vector3(-hx, h, 0.0), Vector3(-hx, 0.0, -hz), n_nz, Vector2(0, 1), Vector2(0, 0), Vector2(0.2, 0), Vector2(0.2, 1))
	_emit_quad(st, Vector3(-hx, 0.0, -hz), Vector3(hx, 0.0, -hz), Vector3(hx, 0.0, hz), Vector3(-hx, 0.0, hz), Vector3(0, -1, 0), Vector2(0, 0), Vector2(0.2, 0), Vector2(0.2, 4.0), Vector2(0, 4.0))

	st.generate_tangents()
	var mesh := st.commit()
	if mesh != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, _mats.get_world_mat("plaster_timber_cream", Vector2.ONE, Color.WHITE, false, false))
	var mi := MeshInstance3D.new()
	mi.name = gname
	mi.mesh = mesh
	mi.position = _to_world(Vector3(center_x, y_base, 0.0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	var gsb := StaticBody3D.new()
	gsb.name = gname + "_Col"
	gsb.collision_layer = LAYER_SOLID
	gsb.collision_mask = 0
	var gcs := CollisionShape3D.new()
	var gbx := BoxShape3D.new()
	gbx.size = Vector3(thick_x, maxf(0.4, h * 0.72), maxf(1.0, base_z * 0.65))
	gcs.shape = gbx
	gcs.position = Vector3(0.0, h * 0.36, 0.0)
	gsb.add_child(gcs)
	mi.add_child(gsb)
	_mats._register_collider_for_batch(gsb, true)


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
	_add_auto_door(_front_south_facade_group, "Door1F_FrontSouth", Vector3(0.0, Y_FLOOR_1F, 7.80), 3.60, 3.10, true, -1.0)
	_add_auto_door(_persistent_group, "Door1F_RearNorth", Vector3(0.0, Y_FLOOR_1F, -7.80), 3.20, 3.20, false, -1.0)
	_add_auto_door(_persistent_group, "Door2F_NorthTerrace", Vector3(0.0, Y_FLOOR_2F, -7.80), 3.60, 2.44, false, -1.0)
	_add_auto_door(_front_south_facade_group, "Door2F_SouthBalcony", Vector3(0.0, Y_FLOOR_2F, 7.80), 2.60, 2.44, true, 1.0)


func _add_auto_door(vis_parent: Node3D, dname: String, local_base_center: Vector3, width_m: float, height_m: float, on_south_wall: bool, swing_z_sign: float) -> void:
	var w_center := _to_world(local_base_center)
	var root := Node3D.new()
	root.name = dname
	root.position = w_center
	vis_parent.add_child(root)

	var leaf_w := width_m * 0.5 - 0.03
	var leaf_h := height_m - 0.04
	var leaf_t := 0.10

	var piv_l := Node3D.new()
	piv_l.name = "HingeL"
	piv_l.position = Vector3(-width_m * 0.5 + 0.02, 0.0, 0.0)
	root.add_child(piv_l)
	_panel_dyn(piv_l, "LeafL", Vector3(leaf_w * 0.5, leaf_h * 0.5, 0.0), Vector3(leaf_w, leaf_h, leaf_t), "door_oak_arched", leaf_w, leaf_h, Color.WHITE, 0.0, true)

	var piv_r := Node3D.new()
	piv_r.name = "HingeR"
	piv_r.position = Vector3(width_m * 0.5 - 0.02, 0.0, 0.0)
	root.add_child(piv_r)
	_panel_dyn(piv_r, "LeafR", Vector3(-leaf_w * 0.5, leaf_h * 0.5, 0.0), Vector3(leaf_w, leaf_h, leaf_t), "door_oak_arched", leaf_w, leaf_h, Color.WHITE, 0.0, true)

	for sgn: float in [-1.0, 1.0]:
		_box_dyn(vis_parent, dname + "_Jamb_%d" % int(sgn), local_base_center + Vector3(sgn * (width_m * 0.5 + 0.09), height_m * 0.5, 0.0), Vector3(0.18, height_m, WALL_T + 0.08), "timber_beam_dark", 2.0)

	var closed_body := StaticBody3D.new()
	closed_body.name = dname + "_ClosedCol"
	closed_body.collision_layer = LAYER_SOLID
	closed_body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(width_m - 0.20, height_m, 0.24)
	cs.shape = bx
	cs.position = w_center + Vector3(0.0, height_m * 0.5, 0.0)
	closed_body.add_child(cs)
	_root.add_child(closed_body)

	_doors.append({
		"id": dname,
		"world_pos": w_center,
		"piv_l": piv_l,
		"piv_r": piv_r,
		"closed_body": closed_body,
		"swing_sign": swing_z_sign,
		"on_south_wall": on_south_wall,
		"open_ratio": 0.0,
		"is_open": false,
	})


func _build_roof_trusses_and_shell() -> void:
	var truss_xs := [-7.2, -3.6, 0.0, 3.6, 7.2]
	var half_span_z := 7.65
	var slope_len := sqrt(half_span_z * half_span_z + (Y_PEAK - Y_EAVE) * (Y_PEAK - Y_EAVE))
	var slope_deg := rad_to_deg(atan2(Y_PEAK - Y_EAVE, half_span_z))

	for tx: float in truss_xs:
		_box_vis_static(_persistent_group, "TrussTie_%.1f" % tx, Vector3(tx, Y_EAVE - 0.08, 0.0), Vector3(0.22, 0.26, 15.20), "timber_beam_dark", 4.0)
		_box_vis_static(_persistent_group, "TrussKing_%.1f" % tx, Vector3(tx, (Y_EAVE + Y_PEAK) * 0.5, 0.0), Vector3(0.22, Y_PEAK - Y_EAVE, 0.24), "timber_beam_dark", 2.0)
		for sgn: float in [-1.0, 1.0]:
			var r_mid := Vector3(tx, (Y_EAVE + Y_PEAK) * 0.5, sgn * half_span_z * 0.5)
			_add_xform_box(_persistent_group, "TrussRafter_%.1f_%d" % [tx, int(sgn)], r_mid, Vector3(sgn * slope_deg, 0.0, 0.0), Vector3(0.20, 0.24, slope_len), "timber_beam_dark", 4.0)
			_add_xform_box(_persistent_group, "TrussStrut_%.1f_%d" % [tx, int(sgn)], Vector3(tx, Y_EAVE + 0.52, sgn * 2.15), Vector3(-sgn * 28.0, 0.0, 0.0), Vector3(0.16, 0.18, 2.85), "timber_beam_dark", 2.0)
			_add_xform_box(_persistent_group, "TrussKnee_%.1f_%d" % [tx, int(sgn)], Vector3(tx, Y_EAVE - 0.65, sgn * 6.95), Vector3(sgn * 45.0, 0.0, 0.0), Vector3(0.18, 0.18, 1.55), "timber_beam_dark", 2.0)

	_box_vis_static(_persistent_group, "RoofRidgeTimber", Vector3(0.0, Y_PEAK - 0.10, 0.0), Vector3(22.2, 0.30, 0.28), "timber_beam_dark", 4.0)
	for pz: float in [-3.8, 3.8]:
		_box_vis_static(_persistent_group, "RoofPurlin_%.1f" % pz, Vector3(0.0, (Y_EAVE + Y_PEAK) * 0.5 - 0.04, pz), Vector3(21.6, 0.22, 0.22), "timber_beam_dark", 4.0)
	for px: float in [-5.4, -1.8, 1.8, 5.4]:
		R27Props3D.add_3d_pennant_banner(_persistent_group, _mats, "AtriumPennant_%.1f" % px, _to_world(Vector3(px, Y_EAVE - 0.85, 0.0)), 1.15, 0.82, 0.0, "crimson_gold", true)

	# Split Roof (North slope in _upper_roof_group, South slope in _front_south_facade_group)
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

	# North Roof Slope -> _upper_roof_group (trimmed at z = -0.02 so zero ridge Z-fighting with South slope)
	var ridge_y_n := Y_PEAK - (0.02 / over_hz) * rise_h
	var st_nr := SurfaceTool.new()
	st_nr.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_nz := Vector3(0.0, over_hz, -rise_h).normalized()
	_emit_quad(st_nr, Vector3(hw, eave_drop_y + ext_off, -over_hz), Vector3(hw, ridge_y_n + ext_off, -0.02), Vector3(-hw, ridge_y_n + ext_off, -0.02), Vector3(-hw, eave_drop_y + ext_off, -over_hz), n_nz, Vector2(0.0, vs), Vector2(0.0, 0.0), Vector2(uw, 0.0), Vector2(uw, vs))
	st_nr.generate_tangents()
	var nr_mesh := st_nr.commit()
	if nr_mesh != null and nr_mesh.get_surface_count() > 0:
		nr_mesh.surface_set_material(0, _mats.get_world_mat("roof_terracotta", Vector2.ONE, Color.WHITE, false, false))
	var nr_mi := MeshInstance3D.new()
	nr_mi.name = "NorthTerracottaRoofSlope"
	nr_mi.mesh = nr_mesh
	nr_mi.position = TAVERN_ORIGIN
	_upper_roof_group.add_child(nr_mi)

	var ridge_ceil_y := Y_PEAK - (0.06 / 8.10) * (Y_PEAK - Y_EAVE)
	var st_nc := SurfaceTool.new()
	st_nc.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_in_n := Vector3(0.0, -8.1, 2.0).normalized()
	_emit_quad(st_nc, Vector3(in_hw, Y_EAVE + ceil_off, -8.10), Vector3(-in_hw, Y_EAVE + ceil_off, -8.10), Vector3(-in_hw, ridge_ceil_y + ceil_off, -0.06), Vector3(in_hw, ridge_ceil_y + ceil_off, -0.06), n_in_n, Vector2(0.0, in_vs), Vector2(in_uw, in_vs), Vector2(in_uw, 0.0), Vector2(0.0, 0.0))
	st_nc.generate_tangents()
	var nc_mesh := st_nc.commit()
	if nc_mesh != null and nc_mesh.get_surface_count() > 0:
		nc_mesh.surface_set_material(0, _mats.get_world_mat("wood_planks_oak", Vector2.ONE, Color(0.95, 0.88, 0.78), false, false))
	var nc_mi := MeshInstance3D.new()
	nc_mi.name = "NorthOakCeilingPlanks"
	nc_mi.mesh = nc_mesh
	nc_mi.position = TAVERN_ORIGIN
	nc_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_upper_roof_group.add_child(nc_mi)

	_box_dyn(_upper_roof_group, "RoofRidgeCap", Vector3(0.0, Y_PEAK + ext_off + 0.06, 0.0), Vector3(24.0, 0.22, 0.44), "roof_terracotta", 4.0)
	_box_dyn(_upper_roof_group, "RoofEaveFascia_N", Vector3(0.0, eave_drop_y + ext_off - 0.02, -over_hz), Vector3(24.0, 0.22, 0.16), "timber_beam_dark", 4.0)
	for dx: float in [-5.8, 5.8]:
		R27Props3D.add_3d_roof_dormer(_upper_roof_group, _mats, "TavernNorthDormer_%.1f" % dx, _to_world(Vector3(dx, Y_EAVE + 0.36, -5.25)), 180.0, 1.15, "roof_terracotta", "plaster_timber_cream")

	# South Roof Slope -> _front_south_facade_group (trimmed at z = +0.02 so zero ridge Z-fighting with North slope)
	var st_sr := SurfaceTool.new()
	st_sr.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_pz := Vector3(0.0, over_hz, rise_h).normalized()
	_emit_quad(st_sr, Vector3(-hw, eave_drop_y + ext_off, over_hz), Vector3(-hw, ridge_y_n + ext_off, 0.02), Vector3(hw, ridge_y_n + ext_off, 0.02), Vector3(hw, eave_drop_y + ext_off, over_hz), n_pz, Vector2(0.0, vs), Vector2(0.0, 0.0), Vector2(uw, 0.0), Vector2(uw, vs))
	st_sr.generate_tangents()
	var sr_mesh := st_sr.commit()
	if sr_mesh != null and sr_mesh.get_surface_count() > 0:
		sr_mesh.surface_set_material(0, _mats.get_world_mat("roof_terracotta", Vector2.ONE, Color.WHITE, false, false))
	var sr_mi := MeshInstance3D.new()
	sr_mi.name = "SouthTerracottaRoofSlope"
	sr_mi.mesh = sr_mesh
	sr_mi.position = TAVERN_ORIGIN
	_front_south_facade_group.add_child(sr_mi)

	var st_sc := SurfaceTool.new()
	st_sc.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_in_s := Vector3(0.0, -8.1, -2.0).normalized()
	_emit_quad(st_sc, Vector3(-in_hw, Y_EAVE + ceil_off, 8.10), Vector3(in_hw, Y_EAVE + ceil_off, 8.10), Vector3(in_hw, ridge_ceil_y + ceil_off, 0.06), Vector3(-in_hw, ridge_ceil_y + ceil_off, 0.06), n_in_s, Vector2(0.0, in_vs), Vector2(in_uw, in_vs), Vector2(in_uw, 0.0), Vector2(0.0, 0.0))
	st_sc.generate_tangents()
	var sc_mesh := st_sc.commit()
	if sc_mesh != null and sc_mesh.get_surface_count() > 0:
		sc_mesh.surface_set_material(0, _mats.get_world_mat("wood_planks_oak", Vector2.ONE, Color(0.95, 0.88, 0.78), false, false))
	var sc_mi := MeshInstance3D.new()
	sc_mi.name = "SouthOakCeilingPlanks"
	sc_mi.mesh = sc_mesh
	sc_mi.position = TAVERN_ORIGIN
	sc_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_front_south_facade_group.add_child(sc_mi)

	_box_dyn(_front_south_facade_group, "RoofEaveFascia_S", Vector3(0.0, eave_drop_y + ext_off - 0.02, over_hz), Vector3(24.0, 0.22, 0.16), "timber_beam_dark", 4.0)
	for dx_s: float in [-5.8, 5.8]:
		R27Props3D.add_3d_roof_dormer(_front_south_facade_group, _mats, "TavernSouthDormer_%.1f" % dx_s, _to_world(Vector3(dx_s, Y_EAVE + 0.36, 5.25)), 0.0, 1.15, "roof_terracotta", "plaster_timber_cream")


func _build_chandeliers_and_lighting() -> void:
	# 3 Ornate Wrought-Iron Candle Chandeliers spanning the double-height nave
	var anchor_y := 7.15
	for cx: float in [-4.8, 0.0, 4.8]:
		var rod_h := (Y_PEAK - 0.15) - anchor_y
		_box_vis_static(_persistent_group, "ChanUpperRod_%.1f" % cx, Vector3(cx, anchor_y + rod_h * 0.5, 0.0), Vector3(0.08, rod_h, 0.08), "curb_stone", 1.0, Color(0.32, 0.33, 0.36))
		R27Props3D.add_3d_wrought_chandelier(
			_persistent_group, _mats, "WroughtChandelier_%.1f" % cx,
			_to_world(Vector3(cx, anchor_y, 0.0)), 2.15, 1.45, true, 2.8, 15.0, false
		)

	# Chiaroscuro wall sconces (restored 2F mezzanine sconces + East bar S for readable upper gallery)
	_add_wall_lamp(_persistent_group, "Sconce1F_NorthL", Vector3(-4.2, 2.85, -7.52), Vector3(0.0, 0.0, 1.0), 1.20, 8.5, false)
	_add_wall_lamp(_persistent_group, "Sconce1F_NorthR", Vector3(4.2, 2.85, -7.52), Vector3(0.0, 0.0, 1.0), 1.20, 8.5, false)
	_add_wall_lamp(_persistent_group, "Sconce1F_WestStage", Vector3(-10.52, 2.65, 6.10), Vector3(1.0, 0.0, 0.0), 1.25, 8.0, false)
	_add_wall_lamp(_persistent_group, "Sconce1F_EastBarN", Vector3(10.52, 2.65, -4.6), Vector3(-1.0, 0.0, 0.0), 1.25, 8.5, false)
	_add_wall_lamp(_persistent_group, "Sconce1F_EastBarS", Vector3(10.52, 2.65, 4.6), Vector3(-1.0, 0.0, 0.0), 1.35, 9.0, false)
	_add_wall_lamp(_persistent_group, "Sconce2F_NorthW", Vector3(-6.4, Y_FLOOR_2F + 2.05, -7.52), Vector3(0.0, 0.0, 1.0), 1.40, 9.5, false)
	_add_wall_lamp(_persistent_group, "Sconce2F_NorthE", Vector3(6.4, Y_FLOOR_2F + 2.05, -7.52), Vector3(0.0, 0.0, 1.0), 1.40, 9.5, false)

	# Warm amber bounce fills under 1F & along 2F mezzanine so dark_pixel_ratio stays crisp (< 0.22)
	for fill_pt: Vector3 in [Vector3(-6.8, 2.6, -4.8), Vector3(7.0, 2.6, 4.4)]:
		var fl := OmniLight3D.new()
		fl.name = "MezzAmberFill_%.1f" % fill_pt.x
		fl.position = _to_world(fill_pt)
		fl.light_color = Color("#FFDC9E")
		fl.light_energy = 1.00
		fl.omni_range = 9.5
		fl.omni_attenuation = 1.35
		fl.shadow_enabled = false
		_persistent_group.add_child(fl)
	for m2_pt: Vector3 in [Vector3(-7.6, Y_FLOOR_2F + 2.1, 2.2), Vector3(7.6, Y_FLOOR_2F + 2.1, 2.2), Vector3(0.0, Y_FLOOR_2F + 2.3, 5.2)]:
		var m2l := OmniLight3D.new()
		m2l.name = "Mezz2F_WarmBounce_%.1f_%.1f" % [m2_pt.x, m2_pt.z]
		m2l.position = _to_world(m2_pt)
		m2l.light_color = Color("#FFE0A4")
		m2l.light_energy = 1.15
		m2l.omni_range = 10.5
		m2l.omni_attenuation = 1.30
		m2l.shadow_enabled = false
		_persistent_group.add_child(m2l)


func _build_chiaroscuro_window_sunshafts() -> void:
	# 5 Slanted Golden Window Sun-Shafts (Octopath II Chiaroscuro S2!)
	# Attached to _persistent_group and bounded cleanly inside the 22x16m hall.
	var ray_dir := Vector3(0.62, -0.34, -0.71).normalized()
	var shafts := [
		["TavernSunShaft_SW",  Vector3(-8.05, 3.65, 6.85), 7.4, 0.55, 1.65, 0.18],
		["TavernSunShaft_SC",  Vector3(-3.8, 3.85, 6.85), 7.8, 0.58, 1.68, 0.18],
		["TavernSunShaft_SE",  Vector3( 2.6, 3.85, 6.85), 7.2, 0.55, 1.60, 0.17],
		["TavernSunShaft_W2F", Vector3(-9.7, 6.15, 3.80), 7.6, 0.55, 1.65, 0.17],
		["TavernSunShaft_S2F", Vector3(-4.2, 6.15, 6.75), 7.0, 0.52, 1.55, 0.16],
	]
	for sh in shafts:
		var sa := sh as Array
		var mi := _mats.add_godray_beam(
			_persistent_group, str(sa[0]), _to_world(sa[1] as Vector3),
			float(sa[2]), float(sa[3]), float(sa[4]), ray_dir, float(sa[5])
		)
		if mi != null and mi.material_override is ShaderMaterial:
			_godray_mats.append(mi.material_override as ShaderMaterial)


func _build_grand_nw_staircase() -> void:
	var y_mid := (Y_FLOOR_1F + Y_FLOOR_2F) * 0.5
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
		_box_vis_static(_persistent_group, "StairF1_Tread_%d" % i, Vector3(-9.10, step_top - 0.05, cz), Vector3(2.60, 0.10, step_d), "wood_oak_furniture", 2.0)
		_box_vis_static(_persistent_group, "StairF1_Riser_%d" % i, Vector3(-9.10, Y_FLOOR_1F + step_h * 0.5 - 0.02, cz), Vector3(2.44, step_h, step_d - 0.06), "tavern_wood_wainscot", 2.0)

	_add_wedge_ramp_collider(_walk_col_body, "StairF1_RampCol", Vector3(-9.10, Y_FLOOR_1F, f1_z0), Vector3(-9.10, y_mid, f1_z1), 2.60, 0.26)
	var f1_len := sqrt(pow(f1_z1 - 0.20, 2.0) + pow(y_mid - (Y_FLOOR_1F + 0.28), 2.0))
	var f1_pitch := rad_to_deg(atan2(y_mid - Y_FLOOR_1F, absf(f1_z1 - f1_z0)))
	_add_xform_box(_persistent_group, "StairF1_Handrail", Vector3(-7.75, (Y_FLOOR_1F + 0.28 + y_mid) * 0.5 + 0.96, (0.20 + f1_z1) * 0.5), Vector3(f1_pitch, 0.0, 0.0), Vector3(0.12, 0.10, f1_len + 0.20), "timber_beam_dark", 2.0)
	for pi in range(5):
		var pt := float(pi) / 4.0
		var pz := lerpf(0.20, f1_z1, pt)
		var py := lerpf(Y_FLOOR_1F + 0.28, y_mid, pt)
		_box_vis_static(_persistent_group, "StairF1_Post_%d" % pi, Vector3(-7.75, py + 0.48, pz), Vector3(0.10, 0.96, 0.10), "timber_beam_dark", 1.0)
	_add_col_box(_rail_col_body, "StairF1_RailCol", Vector3(-7.70, (Y_FLOOR_1F + 0.28 + y_mid) * 0.5 + 0.55, (0.20 + f1_z1) * 0.5), Vector3(0.18, 1.25, f1_len), Vector3(f1_pitch, 0.0, 0.0))

	_box_static(_persistent_group, "StairNW_Landing", Vector3(-9.30, y_mid - 0.12, -6.30), Vector3(2.20, 0.24, 2.60), "wood_planks_oak", 2.0, Color.WHITE, true, LAYER_WALKABLE)
	_box_vis_static(_persistent_group, "StairNW_LandingPost", Vector3(-8.14, y_mid * 0.5 + 0.45, -5.06), Vector3(0.24, y_mid + 0.90, 0.24), "timber_beam_dark", 2.0)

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
		_box_vis_static(_persistent_group, "StairF2_Tread_%d" % j, Vector3(cx, step_top - 0.05, -6.30), Vector3(step_w, 0.10, 2.60), "wood_oak_furniture", 2.0)
		_box_vis_static(_persistent_group, "StairF2_Riser_%d" % j, Vector3(cx, y_mid + step_h * 0.5 - 0.02, -6.30), Vector3(step_w - 0.06, step_h, 2.44), "tavern_wood_wainscot", 2.0)

	_add_wedge_ramp_collider(_walk_col_body, "StairF2_RampCol", Vector3(f2_x0, y_mid, -6.30), Vector3(f2_x1, Y_FLOOR_2F, -6.30), 2.60, 0.26)
	var f2_len := sqrt(pow(f2_x1 - f2_x0, 2.0) + pow(Y_FLOOR_2F - y_mid, 2.0))
	var f2_pitch := rad_to_deg(atan2(Y_FLOOR_2F - y_mid, absf(f2_x1 - f2_x0)))
	_add_xform_box(_persistent_group, "StairF2_Handrail", Vector3((f2_x0 + f2_x1) * 0.5, (y_mid + Y_FLOOR_2F) * 0.5 + 0.96, -4.96), Vector3(0.0, 0.0, f2_pitch), Vector3(f2_len + 0.20, 0.10, 0.12), "timber_beam_dark", 2.0)
	for pj in range(5):
		var pt := float(pj) / 4.0
		var px := lerpf(f2_x0, f2_x1, pt)
		var py := lerpf(y_mid, Y_FLOOR_2F, pt)
		_box_vis_static(_persistent_group, "StairF2_Post_%d" % pj, Vector3(px, py + 0.48, -4.96), Vector3(0.10, 0.96, 0.10), "timber_beam_dark", 1.0)
	_add_col_box(_rail_col_body, "StairF2_RailCol", Vector3((f2_x0 + f2_x1) * 0.5, (y_mid + Y_FLOOR_2F) * 0.5 + 0.55, -4.92), Vector3(f2_len, 1.25, 0.18), Vector3(0.0, 0.0, f2_pitch))


func _build_2f_mezzanine_gallery() -> void:
	var slab_y := Y_FLOOR_2F - 0.12
	_box_static(_persistent_group, "Mezz2F_NorthWing", Vector3(2.90, slab_y, -5.90), Vector3(15.40, 0.24, 3.40), "wood_planks_oak", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box_static(_persistent_group, "Mezz2F_NWBridge", Vector3(-6.50, slab_y, -3.875), Vector3(3.40, 0.24, 2.15), "wood_planks_oak", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box_static(_persistent_group, "Mezz2F_WestWing", Vector3(-8.90, slab_y, 2.40), Vector3(3.40, 0.24, 10.40), "wood_planks_oak", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box_static(_persistent_group, "Mezz2F_EastWing", Vector3(8.90, slab_y, 1.70), Vector3(3.40, 0.24, 11.80), "wood_planks_oak", 4.0, Color.WHITE, true, LAYER_WALKABLE)

	for col_pt: Vector3 in [Vector3(-7.25, Y_FLOOR_1F, 5.4), Vector3(-7.25, Y_FLOOR_1F, -2.6), Vector3(7.25, Y_FLOOR_1F, 5.4), Vector3(7.25, Y_FLOOR_1F, -4.1), Vector3(-4.6, Y_FLOOR_1F, -4.1), Vector3(2.8, Y_FLOOR_1F, -4.1)]:
		_box_static(_persistent_group, "Mezz2F_Post_%.1f_%.1f" % [col_pt.x, col_pt.z], col_pt + Vector3(0.0, (Y_FLOOR_2F - 0.24) * 0.5, 0.0), Vector3(0.24, Y_FLOOR_2F - 0.24, 0.24), "timber_beam_dark", 2.0, Color.WHITE, true, LAYER_SOLID)

	_add_balustrade_run(_persistent_group, "Mezz2F_Rail_NorthMain", Vector3(-4.80, Y_FLOOR_2F, -4.24), Vector3(7.20, Y_FLOOR_2F, -4.24), 1.05, true)
	_add_balustrade_run(_persistent_group, "Mezz2F_Rail_NorthStairRim", Vector3(-8.16, Y_FLOOR_2F, -4.92), Vector3(-4.80, Y_FLOOR_2F, -4.92), 1.05, true)
	_add_balustrade_run(_persistent_group, "Mezz2F_Rail_NWStairEdge", Vector3(-8.16, Y_FLOOR_2F, -4.92), Vector3(-8.16, Y_FLOOR_2F, -2.80), 1.05, true)
	_add_balustrade_run(_persistent_group, "Mezz2F_Rail_NWInner", Vector3(-7.20, Y_FLOOR_2F, -2.64), Vector3(-4.80, Y_FLOOR_2F, -2.64), 1.05, true)
	_add_balustrade_run(_persistent_group, "Mezz2F_Rail_NWStepJog", Vector3(-4.80, Y_FLOOR_2F, -4.24), Vector3(-4.80, Y_FLOOR_2F, -2.64), 1.05, true)
	_add_balustrade_run(_persistent_group, "Mezz2F_Rail_West", Vector3(-7.24, Y_FLOOR_2F, -2.64), Vector3(-7.24, Y_FLOOR_2F, 5.80), 1.05, true)
	_add_balustrade_run(_persistent_group, "Mezz2F_Rail_East", Vector3(7.24, Y_FLOOR_2F, -4.24), Vector3(7.24, Y_FLOOR_2F, 5.80), 1.05, true)

	_add_col_box(_walk_col_body, "Mezz2F_SouthBridge_Col", Vector3(0.0, slab_y, 6.70), Vector3(14.40, 0.24, 1.80))
	_add_col_box(_rail_col_body, "Mezz2F_SouthBridgeRail_Col", Vector3(0.0, Y_FLOOR_2F + 0.56, 5.84), Vector3(14.40, 1.12, 0.18))
	_box_dyn(_south_bridge_2f_group, "Mezz2F_SouthBridgeDeck", Vector3(0.0, slab_y, 6.70), Vector3(14.40, 0.24, 1.80), "wood_planks_oak", 4.0)
	_box_dyn(_south_bridge_2f_group, "Mezz2F_SouthBridgeBeam", Vector3(0.0, Y_FLOOR_2F - 0.30, 5.88), Vector3(14.60, 0.22, 0.24), "timber_beam_dark", 4.0)
	_add_balustrade_run(_south_bridge_2f_group, "Mezz2F_Rail_SouthBridge", Vector3(-7.20, Y_FLOOR_2F, 5.84), Vector3(7.20, Y_FLOOR_2F, 5.84), 1.05, false)


func _build_east_bar_wing() -> void:
	_box_static(_persistent_group, "Bar_BottleDisplayCabinet", Vector3(10.22, Y_FLOOR_1F + 1.60, 0.0), Vector3(0.62, 3.20, 8.60), "wood_oak_furniture", 3.0)
	_panel_static(_persistent_group, "Bar_BottleDisplayBack", Vector3(9.84, Y_FLOOR_1F + 1.60, 0.0), Vector3(0.06, 3.04, 8.40), "wood_planks_oak", 2.80, 3.04, Color(0.55, 0.44, 0.34), 0.0, true, LAYER_SOLID)
	R27Props3D.add_3d_bar_bottles_cabinet(_persistent_group, _mats, _to_world(Vector3(9.88, Y_FLOOR_1F, 0.0)), 8.0, -1.0)
	_box_vis_static(_persistent_group, "Bar_DisplayCornice", Vector3(10.05, Y_FLOOR_1F + 3.28, 0.0), Vector3(0.95, 0.22, 8.85), "timber_beam_dark", 4.0)
	_box_vis_static(_persistent_group, "Bar_BacklitStrip", Vector3(9.80, Y_FLOOR_1F + 2.25, 0.0), Vector3(0.06, 0.12, 8.20), "wood_oak_furniture", 2.0)
	var bar_glow := OmniLight3D.new()
	bar_glow.name = "BarBottleBacklight_Omni"
	bar_glow.position = _to_world(Vector3(8.60, Y_FLOOR_1F + 2.40, 0.0))
	bar_glow.light_color = Color("#FFCD74")
	bar_glow.light_energy = 1.85
	bar_glow.omni_range = 9.5
	bar_glow.shadow_enabled = false
	_persistent_group.add_child(bar_glow)

	_box_static(_persistent_group, "Bar_CounterBody", Vector3(6.35, Y_FLOOR_1F + 0.50, 0.0), Vector3(0.76, 1.00, 8.40), "tavern_wood_wainscot", 3.0)
	_box_static(_persistent_group, "Bar_CounterTop", Vector3(6.35, Y_FLOOR_1F + 1.04, 0.0), Vector3(0.92, 0.08, 8.55), "wood_oak_furniture", 3.0)
	for sgn_z: float in [-1.0, 1.0]:
		_box_static(_persistent_group, "Bar_ReturnEnd_%d" % int(sgn_z), Vector3(7.55, Y_FLOOR_1F + 0.52, sgn_z * 4.08), Vector3(1.80, 1.04, 0.52), "tavern_wood_wainscot", 2.0)
		_box_vis_static(_persistent_group, "Bar_ReturnTop_%d" % int(sgn_z), Vector3(7.55, Y_FLOOR_1F + 1.04, sgn_z * 4.08), Vector3(1.90, 0.08, 0.62), "wood_oak_furniture", 2.0)

	_box_vis_static(_persistent_group, "Bar_Footrail", Vector3(5.82, Y_FLOOR_1F + 0.16, 0.0), Vector3(0.07, 0.07, 8.20), "wood_oak_furniture", 2.0, Color(1.22, 1.00, 0.54))
	for fz: float in [-3.6, -1.2, 1.2, 3.6]:
		_box_vis_static(_persistent_group, "Bar_FootrailPost_%.1f" % fz, Vector3(5.92, Y_FLOOR_1F + 0.10, fz), Vector3(0.22, 0.06, 0.07), "timber_beam_dark", 1.0)

	for sz: float in [-3.4, -2.0, -0.6, 0.8, 2.2, 3.6]:
		var sp := Vector3(5.45, Y_FLOOR_1F, sz)
		_box_static(_persistent_group, "BarStool_Seat_%.1f" % sz, sp + Vector3(0.0, 0.66, 0.0), Vector3(0.42, 0.08, 0.42), "wood_oak_furniture", 1.5)
		_box_vis_static(_persistent_group, "BarStool_Leg_%.1f" % sz, sp + Vector3(0.0, 0.31, 0.0), Vector3(0.18, 0.62, 0.18), "timber_beam_dark", 1.5)
		_record_audit("bar_stool_%.1f" % sz, "furniture", sp, Vector3(0.42, 0.70, 0.42), 26.44, _persistent_group)

	for mz: float in [-3.0, -1.2, 0.6, 2.4]:
		R27Props3D.add_3d_beer_mugs(_persistent_group, _mats, "BarMugs_%.1f" % mz, _to_world(Vector3(6.28, Y_FLOOR_1F + 1.08, mz)), 1.0, 0.0)
	R27Props3D.add_3d_food_feast(_persistent_group, _mats, "BarFeast", _to_world(Vector3(6.34, Y_FLOOR_1F + 1.08, -2.1)), 1.0, 90.0)

	for bz: float in [-5.0, 5.0]:
		var rpos := Vector3(9.35, Y_FLOOR_1F, bz)
		_box_static(_persistent_group, "KegRack_Base_%.1f" % bz, rpos + Vector3(0.0, 0.22, 0.0), Vector3(1.65, 0.44, 1.15), "timber_beam_dark", 2.0)
		for row_y: float in [0.68, 1.34]:
			for ox: float in [-0.42, 0.42]:
				_add_xform_box(_persistent_group, "Keg_%.1f_%.1f_%.1f" % [bz, row_y, ox], rpos + Vector3(ox, row_y, 0.0), Vector3(0.0, 0.0, 0.0), Vector3(0.54, 0.54, 0.86), "wood_oak_furniture", 1.5, Color(0.86, 0.78, 0.68))
		_record_audit("bar_keg_rack_%.1f" % bz, "furniture", rpos, Vector3(1.65, 1.65, 1.15), 26.44, _persistent_group)
	_record_audit("bar_counter_main", "furniture", Vector3(6.35, Y_FLOOR_1F, 0.0), Vector3(0.92, 1.08, 8.55), 26.44, _persistent_group)


func _build_west_hearth_and_stage() -> void:
	var hz := 3.50
	var hp := Vector3(-9.90, Y_FLOOR_1F, hz)
	_box_static(_persistent_group, "Hearth_Apron", Vector3(-9.45, Y_FLOOR_1F + 0.08, hz), Vector3(2.10, 0.16, 2.60), "stone_foundation", 3.0, Color.WHITE, true, LAYER_WALKABLE)
	_box_static(_persistent_group, "Hearth_BackWall", Vector3(-10.30, Y_FLOOR_1F + 1.15, hz), Vector3(0.46, 2.30, 2.30), "hearth_brick_stone", 3.0)
	for sz_p: float in [-0.92, 0.92]:
		_box_static(_persistent_group, "Hearth_Pier_%.1f" % sz_p, Vector3(-9.75, Y_FLOOR_1F + 1.10, hz + sz_p), Vector3(1.25, 2.20, 0.50), "hearth_brick_stone", 3.0)
	_box_static(_persistent_group, "Hearth_MantelBeam", Vector3(-9.65, Y_FLOOR_1F + 2.22, hz), Vector3(1.50, 0.24, 2.55), "timber_beam_dark", 2.5)
	_box_static(_persistent_group, "Hearth_ChimneyHood", Vector3(-9.95, Y_FLOOR_1F + 3.10, hz), Vector3(1.10, 1.60, 1.90), "hearth_brick_stone", 3.5)
	_box_static(_persistent_group, "Hearth_ChimneyShaft", Vector3(-10.05, Y_FLOOR_2F + 2.86, hz), Vector3(0.95, 6.28, 1.50), "hearth_brick_stone", 4.0)
	_box_vis_static(_persistent_group, "Hearth_ChimneyCap", Vector3(-10.05, Y_PEAK + 1.25, hz), Vector3(1.18, 0.26, 1.72), "stone_foundation", 2.0)

	# Twin Suspended Wrought-Iron Hearth Cauldrons / Kettles + Blazing Fire + Warm #FF8C36 Pool!
	var k1 := R27Props3D.add_3d_hearth_kettle(_persistent_group, _mats, "Hearth_KettleNorth", _to_world(Vector3(-9.50, Y_FLOOR_1F + 0.18, hz - 0.36)), true)
	if k1 != null:
		k1.rotation_degrees.y = 90.0
		k1.scale = Vector3(0.84, 0.88, 0.84)
	var k2 := R27Props3D.add_3d_hearth_kettle(_persistent_group, _mats, "Hearth_KettleSouth", _to_world(Vector3(-9.50, Y_FLOOR_1F + 0.18, hz + 0.36)), true)
	if k2 != null:
		k2.rotation_degrees.y = 90.0
		k2.scale = Vector3(0.96, 1.00, 0.96)
	_hearth_flame_3d = R27Props3D.add_3d_hearth_fire(_persistent_group, _mats, "Hearth_Fire3D", _to_world(Vector3(-9.55, Y_FLOOR_1F + 0.16, hz)), 1.12, 90.0)

	_hearth_light = OmniLight3D.new()
	_hearth_light.name = "Hearth_FireOmni"
	_hearth_light.position = _to_world(Vector3(-8.40, Y_FLOOR_1F + 1.25, hz))
	_hearth_light.light_color = Color("#FF8C36")
	_hearth_light.light_energy = _hearth_base_energy
	_hearth_light.omni_range = 12.0
	_hearth_light.omni_attenuation = 1.20
	_hearth_light.shadow_enabled = false
	_persistent_group.add_child(_hearth_light)

	R27Props3D.add_3d_wall_shield(_persistent_group, _mats, "Hearth_WallShield", _to_world(Vector3(-9.35, Y_FLOOR_1F + 2.55, hz)), 1.05, 1.22, 90.0)
	_record_audit("hearth_fireplace", "furniture", hp, Vector3(1.90, 4.10, 2.50), 26.44, _persistent_group)

	var stg_pos := Vector3(-8.50, Y_FLOOR_1F, 6.10)
	_box_static(_persistent_group, "BardsStage_Platform", stg_pos + Vector3(0.0, 0.12, 0.0), Vector3(3.40, 0.24, 2.30), "wood_oak_furniture", 3.0, Color.WHITE, true, LAYER_WALKABLE)
	_box_static(_persistent_group, "BardsStage_Step", stg_pos + Vector3(1.88, 0.06, 0.0), Vector3(0.40, 0.12, 1.50), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_WALKABLE)
	_box_vis_static(_persistent_group, "BardsStage_Rug", stg_pos + Vector3(0.0, 0.254, 0.0), Vector3(2.60, 0.028, 1.80), "rug_crimson_gold", 2.5)
	R27Props3D.add_3d_potted_plant(_persistent_group, _mats, "BardsStage_Plant", _to_world(stg_pos + Vector3(-1.25, 0.24, 0.85)), 1.0, 20.0)
	_panel_static(_persistent_group, "BardsStage_TapestryBack", Vector3(-10.48, Y_FLOOR_1F + 2.05, 6.10), Vector3(0.06, 2.20, 2.20), "tapestry_windbell", 2.20, 2.20, Color.WHITE, 0.0, true, LAYER_SOLID)
	_record_audit("bards_stage", "furniture", stg_pos, Vector3(3.40, 0.24, 2.30), 26.44, _persistent_group)


func _build_central_banquet_hall() -> void:
	var west_zs := [-5.0, -1.0, 5.0]
	for wi in range(west_zs.size()):
		_add_banquet_set(_persistent_group, "BanquetW_%d" % wi, Vector3(-2.85, Y_FLOOR_1F, float(west_zs[wi])), true)

	var east_zs := [-2.2, 2.2]
	for ei in range(east_zs.size()):
		_add_banquet_set(_persistent_group, "BanquetE_%d" % ei, Vector3(2.30, Y_FLOOR_1F, float(east_zs[ei])), false)

	_box_vis_static(_persistent_group, "Hall1F_CenterRunner", Vector3(0.0, Y_FLOOR_1F + 0.014, 0.0), Vector3(2.10, 0.028, 13.80), "rug_crimson_gold", 3.0)
	_box_static(_persistent_group, "BountyBoard_Frame", Vector3(3.95, Y_FLOOR_1F + 1.55, 7.50), Vector3(1.50, 1.25, 0.14), "timber_beam_dark", 2.0)
	_panel_static(_persistent_group, "BountyBoard_Parchment", Vector3(3.95, Y_FLOOR_1F + 1.55, 7.41), Vector3(1.32, 1.06, 0.04), "bounty_board_parchment", 1.32, 1.06, Color.WHITE, 0.0, true, LAYER_SOLID)

	_box_static(_persistent_group, "Hall1F_BookshelfNW", Vector3(-6.35, Y_FLOOR_1F + 1.15, -7.28), Vector3(1.55, 2.30, 0.56), "wood_oak_furniture", 2.3)
	_panel_static(_persistent_group, "Hall1F_BookshelfNW_Back", Vector3(-6.35, Y_FLOOR_1F + 1.15, -6.99), Vector3(1.46, 2.20, 0.04), "wood_planks_oak", 1.46, 2.20, Color(0.45, 0.36, 0.28), 0.0, true, LAYER_SOLID)
	R27Props3D.add_3d_bookshelf_books(_persistent_group, _mats, "Hall1F_BookshelfNW_Books", _to_world(Vector3(-6.35, Y_FLOOR_1F + 1.15, -6.97)), 1.42, 2.12, 0.0)
	_record_audit("hall1f_bookshelf_nw", "furniture", Vector3(-6.35, Y_FLOOR_1F, -7.28), Vector3(1.55, 2.30, 0.56), 26.44, _persistent_group)

	for pp: Vector3 in [Vector3(-2.15, Y_FLOOR_1F, -7.20), Vector3(2.15, Y_FLOOR_1F, -7.20), Vector3(-5.80, Y_FLOOR_1F, 7.15), Vector3(5.80, Y_FLOOR_1F, 7.15)]:
		R27Props3D.add_3d_potted_plant(_persistent_group, _mats, "Hall1F_Plant_%.1f_%.1f" % [pp.x, pp.z], _to_world(pp), 1.0, pp.x * 12.0)


func _add_banquet_set(parent: Node3D, bname: String, base_pos: Vector3, ew_long: bool) -> void:
	var t_sz := Vector3(2.05, 0.08, 1.00) if ew_long else Vector3(1.15, 0.08, 2.05)
	var leg_dx := 0.76 if ew_long else 0.42
	var leg_dz := 0.34 if ew_long else 0.76
	var rug_sz := Vector3(2.55, 0.028, 2.35) if ew_long else Vector3(2.15, 0.028, 2.55)
	_box_vis_static(parent, bname + "_Rug", base_pos + Vector3(0.0, 0.014, 0.0), rug_sz, "rug_crimson_gold", 2.5)
	_box_static(parent, bname + "_Top", base_pos + Vector3(0.0, 0.76, 0.0), t_sz, "wood_oak_furniture", 2.0)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box_vis_static(parent, bname + "_Leg_%d_%d" % [int(sx), int(sz)], base_pos + Vector3(sx * leg_dx, 0.36, sz * leg_dz), Vector3(0.12, 0.72, 0.12), "timber_beam_dark", 1.0)
	if ew_long:
		for bz_s: float in [-0.78, 0.78]:
			_box_static(parent, bname + "_Bench_%.1f" % bz_s, base_pos + Vector3(0.0, 0.44, bz_s), Vector3(1.85, 0.08, 0.36), "wood_oak_furniture", 2.0)
			for lx: float in [-0.72, 0.72]:
				_box_vis_static(parent, bname + "_BLeg_%.1f_%.1f" % [bz_s, lx], base_pos + Vector3(lx, 0.20, bz_s), Vector3(0.10, 0.40, 0.28), "timber_beam_dark", 1.0)
	else:
		for bx_s: float in [-0.82, 0.82]:
			_box_static(parent, bname + "_Bench_%.1f" % bx_s, base_pos + Vector3(bx_s, 0.44, 0.0), Vector3(0.36, 0.08, 1.85), "wood_oak_furniture", 2.0)
			for lz: float in [-0.72, 0.72]:
				_box_vis_static(parent, bname + "_BLeg_%.1f_%.1f" % [bx_s, lz], base_pos + Vector3(bx_s, 0.20, lz), Vector3(0.28, 0.40, 0.10), "timber_beam_dark", 1.0)

	R27Props3D.add_3d_food_feast(parent, _mats, bname + "_Feast", _to_world(base_pos + Vector3(0.0, 0.80, 0.0)), 1.0, 0.0 if ew_long else 90.0)
	R27Props3D.add_3d_beer_mugs(parent, _mats, bname + "_Mugs", _to_world(base_pos + Vector3(0.48 if ew_long else 0.0, 0.80, 0.0 if ew_long else 0.54)), 0.95, 0.0)
	R27Props3D.add_3d_lantern(parent, _mats, bname + "_Candle", _to_world(base_pos + Vector3(-0.56 if ew_long else 0.0, 0.80, 0.0 if ew_long else -0.56)), 0.32, 0.40, 1.35, true)
	_record_audit(bname, "furniture", base_pos, Vector3(t_sz.x, 0.82, t_sz.z), 26.44, parent)


func _build_2f_guest_alcoves_and_lounge() -> void:
	_add_guest_alcove(_persistent_group, "Alcove2F_NE", Vector3(9.05, Y_FLOOR_2F, -4.55), false, "rug_teal_cream")
	_box_static(_persistent_group, "Alcove2F_EastScreen", Vector3(9.20, Y_FLOOR_2F + 0.72, -0.85), Vector3(2.80, 1.44, 0.12), "tavern_wood_wainscot", 2.0)
	_add_guest_alcove(_persistent_group, "Alcove2F_SE", Vector3(9.05, Y_FLOOR_2F, 3.65), false, "rug_crimson_gold")
	_add_guest_alcove(_persistent_group, "Alcove2F_SW", Vector3(-9.05, Y_FLOOR_2F, -0.35), true, "rug_teal_cream")

	_box_static(_persistent_group, "Lounge2F_Bookshelf", Vector3(5.60, Y_FLOOR_2F + 1.10, -7.28), Vector3(1.60, 2.20, 0.56), "wood_oak_furniture", 2.2)
	_panel_static(_persistent_group, "Lounge2F_Bookshelf_Back", Vector3(5.60, Y_FLOOR_2F + 1.10, -6.99), Vector3(1.50, 2.10, 0.04), "wood_planks_oak", 1.50, 2.10, Color(0.45, 0.36, 0.28), 0.0, true, LAYER_SOLID)
	R27Props3D.add_3d_bookshelf_books(_persistent_group, _mats, "Lounge2F_Bookshelf_Books", _to_world(Vector3(5.60, Y_FLOOR_2F + 1.10, -6.97)), 1.46, 2.02, 0.0)
	_box_static(_persistent_group, "Lounge2F_Bench", Vector3(3.50, Y_FLOOR_2F + 0.24, -7.05), Vector3(1.65, 0.48, 0.54), "wood_oak_furniture", 2.0)
	_panel_static(_persistent_group, "Lounge2F_Tapestry", Vector3(-4.20, Y_FLOOR_2F + 1.45, -7.52), Vector3(1.50, 1.95, 0.06), "tapestry_windbell", 1.50, 1.95, Color.WHITE, 0.0, true, LAYER_SOLID)
	_record_audit("lounge2f_bookshelf", "furniture", Vector3(5.60, Y_FLOOR_2F, -7.28), Vector3(1.60, 2.20, 0.56), 30.60, _persistent_group)


func _add_guest_alcove(parent: Node3D, aname: String, center_base: Vector3, on_west: bool, rug_tex: String) -> void:
	var wall_sgn := -1.0 if on_west else 1.0
	var bed_x := center_base.x + wall_sgn * 0.45
	var desk_z := center_base.z + (-1.65 if on_west else 1.65)
	_box_vis_static(parent, aname + "_Rug", center_base + Vector3(-wall_sgn * 0.20, 0.014, 0.0), Vector3(2.40, 0.028, 2.80), rug_tex, 2.5)
	_box_static(parent, aname + "_BedBase", Vector3(bed_x, center_base.y + 0.22, center_base.z), Vector3(1.90, 0.44, 1.30), "wood_oak_furniture", 2.0)
	_box_vis_static(parent, aname + "_Quilt", Vector3(bed_x - wall_sgn * 0.14, center_base.y + 0.48, center_base.z), Vector3(1.54, 0.14, 1.22), "bed_quilt_plaid", 2.0)
	_box_vis_static(parent, aname + "_Pillow", Vector3(bed_x + wall_sgn * 0.66, center_base.y + 0.52, center_base.z), Vector3(0.32, 0.14, 0.96), "plaster_timber_cream", 1.0)
	_box_vis_static(parent, aname + "_Headboard", Vector3(bed_x + wall_sgn * 0.92, center_base.y + 0.62, center_base.z), Vector3(0.12, 1.24, 1.36), "timber_beam_dark", 2.0)

	_box_static(parent, aname + "_Desk", Vector3(center_base.x + wall_sgn * 0.72, center_base.y + 0.38, desk_z), Vector3(0.86, 0.76, 1.10), "wood_oak_furniture", 2.0)
	R27Props3D.add_3d_lantern(parent, _mats, aname + "_DeskLamp", _to_world(Vector3(center_base.x + wall_sgn * 0.72, center_base.y + 0.76, desk_z)), 0.36, 0.46, 1.55, true)
	R27Props3D.add_3d_potted_plant(parent, _mats, aname + "_Plant", _to_world(Vector3(center_base.x - wall_sgn * 0.45, center_base.y, desk_z)), 0.92, wall_sgn * 25.0)
	_record_audit(aname + "_bed", "furniture", Vector3(bed_x, center_base.y, center_base.z), Vector3(1.90, 0.65, 1.30), 30.60, parent)


func _build_camera_blocker_volume() -> void:
	_add_col_box(_cam_blocker_body, "CamBlock_N", Vector3(0.0, 4.6, -7.80), Vector3(22.0, 8.8, 0.45))
	_add_col_box(_cam_blocker_body, "CamBlock_S", Vector3(0.0, 4.6, 7.80), Vector3(22.0, 8.8, 0.45))
	_add_col_box(_cam_blocker_body, "CamBlock_W", Vector3(-10.80, 4.6, 0.0), Vector3(0.45, 8.8, 16.0))
	_add_col_box(_cam_blocker_body, "CamBlock_E", Vector3(10.80, 4.6, 0.0), Vector3(0.45, 8.8, 16.0))


func _register_anchors() -> void:
	_npc_anchors = [
		{
			"id": "marta", "name": "掌柜 玛尔塔", "char_key": "marta",
			"pos": _to_world(Vector3(7.2, Y_FLOOR_1F, 0.5)), "yaw_deg": -90.0,
			"kind": "resident", "role": "innkeeper", "service": "inn_rest", "tier": "+26.4m",
			"lines": [
				"欢迎来到晨风大酒馆！22米挑高大厅和二楼观景露台今天都迎着暖风呢，刚出锅的麦酒和烤肉香气扑鼻！",
				"旅途辛苦了的话，只要 30G 就能在二楼的松软客房美美休整一晚，回复全队体力与魔力。",
			],
		},
		{
			"id": "tavern_bard", "name": "吟游诗人 布林", "char_key": "bard",
			"pos": _to_world(Vector3(-8.4, Y_FLOOR_1F + 0.24, 6.1)), "yaw_deg": 90.0,
			"kind": "resident", "role": "bard", "tier": "+26.4m",
			"lines": [
				"♪ 风铃声穿过喷泉广场，麦香飘进二十二米高的老松木梁间～",
				"等你们走上二楼回廊推开北门，就能把北边 +34m 晨风圣堂与 +46m 巨风车峰顶收进眼底！",
			],
		},
		{
			"id": "tavern_patron_gray", "name": "老水手 格雷", "char_key": "patron_a",
			"pos": _to_world(Vector3(-4.25, Y_FLOOR_1F, 5.0)), "yaw_deg": 90.0,
			"kind": "resident", "role": "patron", "tier": "+26.4m",
			"lines": [
				"今天刚从 0m 河港坐水力升降梯上来喝杯麦酒，这宽敞的落地窗真是好啊！",
				"玛尔塔柜台后面那整面墙的陈年酒桶，光是闻着橡木桶的香味就让人心情舒畅。",
			],
		},
		{
			"id": "tavern_patron_tomas", "name": "石桥匠 托马斯", "char_key": "patron_b",
			"pos": _to_world(Vector3(4.35, Y_FLOOR_1F, -4.2)), "yaw_deg": 135.0,
			"kind": "resident", "role": "patron", "tier": "+26.4m",
			"lines": [
				"你看酒馆这七米多高的双层大厅和靠墙橡木旋梯，一点儿也不觉得局促吧？",
				"修缮完 +12m 七孔古桥的活儿，我最喜欢坐在这宽敞吧台前跟玛尔塔要两杯泡沫麦酒。",
			],
		},
		{
			"id": "tavern_patron_helen", "name": "香料商 海伦", "char_key": "villager_f",
			"pos": _to_world(Vector3(-4.25, Y_FLOOR_1F, -5.0)), "yaw_deg": 90.0,
			"kind": "resident", "role": "patron", "tier": "+26.4m",
			"lines": [
				"从北面落地大窗望出去，就是高台上的晨风圣堂彩窗和山顶旋转的巨风车！",
				"我刚给米娅的面包坊送完肉桂香料，晚上就打算在二楼东翼的客房住下啦。",
			],
		},
		{
			"id": "tavern_patron_elise", "name": "旅商 艾莉丝", "char_key": "merchant",
			"pos": _to_world(Vector3(-7.45, Y_FLOOR_1F, 3.5)), "yaw_deg": -90.0,
			"kind": "resident", "role": "patron", "tier": "+26.4m",
			"lines": [
				"石砌大壁炉的松木火烧得真旺，连锅里的热汤都冒着香气！",
				"二楼回廊还连着南北两座露台，既能俯瞰风铃广场，又能遥望山顶风车。",
			],
		},
		{
			"id": "tavern_patron_karl", "name": "旅人 卡尔", "char_key": "patron_a",
			"pos": _to_world(Vector3(3.2, Y_FLOOR_2F, -5.8)), "yaw_deg": 180.0,
			"kind": "resident", "role": "patron", "tier": "+30.6m",
			"lines": [
				"站在二楼三面环形回廊往下看，一楼整座宴会大厅和吊灯尽收眼底，视野太棒了！",
				"前面那扇自动门推开就是二楼观景露台，抬头就能看到山顶巨大的风车叶轮。",
			],
		},
	]

	_interact_anchors = [
		{
			"id": "tavern_inn_rest", "kind": "tavern_inn_rest", "name": "晨风旅馆休息",
			"label": "[E] 晨风旅馆休息（30G · 回复全队 HP/MP）",
			"pos": _to_world(Vector3(5.45, Y_FLOOR_1F, 0.5)), "radius": 2.6, "cost_gold": 30, "floor_idx": 0,
		},
		{
			"id": "tavern_hearth_lore", "kind": "tavern", "name": "壁炉暖火与旅人手记",
			"label": "[E] 翻看壁炉旁的《风铃峡谷见闻录》",
			"pos": _to_world(Vector3(-8.4, Y_FLOOR_1F, 3.5)), "radius": 2.3, "floor_idx": 0,
			"line": "壁炉边放着一册旅人手记：『晨风大酒馆重建于百年前，二十二米宽的松木桁架大厅与南北落地大窗，让每个远行的人推门就能望见阳光、圣堂与山巅风车。』",
		},
		{
			"id": "tavern_bounty_board", "kind": "tavern", "name": "晨风酒馆委托榜",
			"label": "[E] 查看晨风冒险者委托榜",
			"pos": _to_world(Vector3(3.95, Y_FLOOR_1F, 6.8)), "radius": 2.4, "floor_idx": 0,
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
	for gm in _godray_mats:
		if gm != null:
			gm.set_shader_parameter("u_anim_time", _anim_t)
	if _hearth_flame_3d != null and is_instance_valid(_hearth_flame_3d):
		_hearth_flame_3d.scale = Vector3(
			1.0 + 0.06 * sin(_anim_t * 9.0),
			0.92 + 0.14 * sin(_anim_t * 13.0),
			1.0 + 0.06 * cos(_anim_t * 10.5)
		)
	if _hearth_light != null and is_instance_valid(_hearth_light):
		var pulse := 0.94 + 0.06 * sin(_anim_t * 7.2) + 0.03 * cos(_anim_t * 13.4)
		_hearth_light.light_energy = _hearth_base_energy * pulse
	for fl in _flicker_lights:
		var ol := fl["light"] as OmniLight3D
		if ol != null and is_instance_valid(ol):
			ol.light_energy = float(fl["base"]) * (0.96 + 0.04 * sin(_anim_t * 4.5 + float(fl["phase"])))


func update_player_state(player_pos: Vector3, party_positions: Array[Vector3], cam_fwd: Vector3, dt: float) -> Dictionary:
	step_animations(dt)

	var min_x := TAVERN_ORIGIN.x - HALF_W + 0.18
	var max_x := TAVERN_ORIGIN.x + HALF_W - 0.18
	var min_z := TAVERN_ORIGIN.z - HALF_D + 0.18
	var max_z := TAVERN_ORIGIN.z + HALF_D - 0.18
	var valid_y := (player_pos.y >= TAVERN_ORIGIN.y - 0.55) and (player_pos.y <= TAVERN_ORIGIN.y + 9.20)

	if _in_tavern:
		_in_tavern = (
			player_pos.x >= (min_x - HYST_XZ) and player_pos.x <= (max_x + HYST_XZ)
			and player_pos.z >= (min_z - HYST_XZ) and player_pos.z <= (max_z + HYST_XZ)
			and valid_y
		)
	else:
		_in_tavern = (
			player_pos.x >= min_x and player_pos.x <= max_x
			and player_pos.z >= min_z and player_pos.z <= max_z
			and valid_y
		)

	if _floor_idx == 0:
		if player_pos.y >= FLOOR_UP_WORLD_Y:
			_floor_idx = 1
	else:
		if player_pos.y <= FLOOR_DOWN_WORLD_Y:
			_floor_idx = 0

	_on_north_deck = (not _in_tavern) and absf(player_pos.x) <= 11.3 and player_pos.z >= (TAVERN_ORIGIN.z - 12.5) and player_pos.z < (TAVERN_ORIGIN.z - 7.95) and valid_y
	_on_south_balcony = (not _in_tavern) and _floor_idx == 1 and absf(player_pos.x) <= 6.8 and player_pos.z > (TAVERN_ORIGIN.z + 7.95) and player_pos.z <= (TAVERN_ORIGIN.z + 10.6) and player_pos.y >= 29.0

	if _hide_south_by_cam:
		if cam_fwd.z > 0.45:
			_hide_south_by_cam = false
	else:
		if cam_fwd.z < 0.25:
			_hide_south_by_cam = true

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

	var cam_outside_north := false
	if is_inside_tree() and get_viewport() != null:
		var acam := get_viewport().get_camera_3d()
		if acam != null:
			cam_outside_north = (acam.global_position.z < (TAVERN_ORIGIN.z - 7.2)) or (acam.global_position.y > (TAVERN_ORIGIN.y + 6.95) and acam.global_position.z < TAVERN_ORIGIN.z)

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

	if _cam_blocker_body != null:
		_cam_blocker_body.collision_layer = 0 if (_in_tavern or any_near_door or _on_south_balcony) else LAYER_CAMERA_WALL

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
		"building_id": "grand_tavern",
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
