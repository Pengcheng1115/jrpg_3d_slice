extends Node3D
class_name R28Tier3SummitBuilder

## Round 28 Grand Capital 5.5x:
##   - Tier 3 Expanded Chapel Sanctuary (+34.0m, X in [-112, +116], Z in [-84, -42]):
##     Windbell Chapel, West Sanctuary Cloister & West Monastery Wing (-88, 34, -60),
##     East Ceremonial Lawn Gazebo & East Chime Pavilion Reflecting Pool (94, 34, -60),
##     NE Sanctuary Stair & West Sanctuary Stairway (-41).
##   - Tier 4 Expanded Triple-Windmill Highland Park (+46.0m, X in [-96, +96], Z in [-114, -68]):
##     Central Colossal Windmill (0, 46, -88, clearance >= 5.0m) & Flanking 14m Windmills
##     at (-56, 46, -96) & (+56, 46, -96), sculpted stone-curbed wildflower rockeries & cobble trails.
##   - Tier 5 NEW Royal Sky-Observatory Citadel (+54.0m, X in [-36, +36], Z in [-146, -112]):
##     Twin Ceremonial Staircases (X=+-18), Octagonal Observatory, Twin Watchtowers,
##     Flying Buttresses & Rotating Golden Brass Astrolabe Dome.
##   - G5 Visual Audit fixes: strict >= 3.2m tree-to-lantern spacing & natural curved/curbed rockeries.

const R27Materials := preload("res://scripts/round27_nextgen/r27_hd2d_materials.gd")
const R27Props3D := preload("res://scripts/round27_nextgen/r27_prop_3d_library.gd")
const R28Trees := preload("res://scripts/round28_expanded_city/r28_tree_3d_library.gd")

const PLAZA_Y := 26.4
const CHAPEL_Y := 34.0
const SUMMIT_Y := 46.0
const CITADEL_Y := 54.0

const CHAPEL_POS := Vector3(18.0, 34.0, -58.0)
const WEST_CLOISTER_CENTER := Vector3(-38.0, 34.0, -58.0)
const WEST_MONASTERY_POS := Vector3(-88.0, 34.0, -68.0)
const EAST_GAZEBO_POS := Vector3(54.0, 34.0, -56.0)
const EAST_CHIME_POOL_POS := Vector3(94.0, 34.0, -60.0)

const WINDMILL_POS := Vector3(0.0, 46.0, -88.0)
const WINDMILL_TOWER_H := 22.0
const WINDMILL_HUB_WORLD_Y := 64.5
const WINDMILL_SAIL_RADIUS := 13.5
const WINDMILL_HUB_LOCAL := Vector3(0.0, 18.5, 4.8)

const WEST_MINOR_WINDMILL_POS := Vector3(-56.0, 46.0, -96.0)
const EAST_MINOR_WINDMILL_POS := Vector3(56.0, 46.0, -96.0)
const MINOR_HUB_LOCAL := Vector3(0.0, 11.2, 2.8)
const MINOR_SAIL_RADIUS := 6.0

const OBSERVATORY_POS := Vector3(0.0, 54.0, -132.5)

const R28_MESH_DIR := "res://assets/round28_expanded_city/meshes"

const LAYER_WALKABLE := 1
const LAYER_SOLID := 2
const LAYER_GUARDRAIL := 32

var _mats: R27Materials = null
var _root: Node3D = null
var _windmill_pivot: Node3D = null
var _minor_windmill_pivots: Array[Dictionary] = []
var _chapel_bell_pivot: Node3D = null
var _astrolabe_pivot: Node3D = null
var _astrolabe_ring_b: Node3D = null
var _windbell_pivots: Array[Dictionary] = []
var _lantern_lights: Array[Dictionary] = []
var _water_mats: Array[ShaderMaterial] = []
var _godray_mats: Array[ShaderMaterial] = []
var _anim_t: float = 0.0

var _npc_anchors: Array[Dictionary] = []
var _interact_anchors: Array[Dictionary] = []
var _audit_items: Array[Dictionary] = []


func build(parent: Node3D, mats: R27Materials) -> void:
	_mats = mats
	_clear_state()

	_root = Node3D.new()
	_root.name = "R28Tier3ChapelAndSummit"
	parent.add_child(_root)

	_build_ne_sanctuary_stairs()
	_build_west_sanctuary_stairs()
	_build_chapel_plateau_and_wings()
	_build_windbell_chapel_sanctuary()
	_build_west_cloister_and_cypress_garden()
	_build_west_monastery_and_bell_garden()
	_build_east_ceremonial_lawn_and_gazebo()
	_build_east_chime_pavilion_park()
	_build_summit_switchback_stairs()
	_build_summit_plateau_and_highlands()
	_build_colossal_rotating_windmill()
	_build_flanking_rustic_windmills()
	_build_tier5_citadel_stairs()
	_build_tier5_royal_sky_observatory()
	_build_tier3_cliffs_foliage_and_godrays()
	_register_anchors()


func _clear_state() -> void:
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null
	_windmill_pivot = null
	_minor_windmill_pivots.clear()
	_chapel_bell_pivot = null
	_astrolabe_pivot = null
	_astrolabe_ring_b = null
	_windbell_pivots.clear()
	_lantern_lights.clear()
	_water_mats.clear()
	_godray_mats.clear()
	_npc_anchors.clear()
	_interact_anchors.clear()
	_audit_items.clear()


func get_npc_anchors() -> Array[Dictionary]:
	return _npc_anchors.duplicate(true)


func get_interact_anchors() -> Array[Dictionary]:
	return _interact_anchors.duplicate(true)


func get_audit_items() -> Array[Dictionary]:
	return _audit_items.duplicate(true)


func get_windmill_blade_clearance_m() -> float:
	var main_clear := (WINDMILL_HUB_WORLD_Y - WINDMILL_SAIL_RADIUS) - SUMMIT_Y
	var minor_clear := (SUMMIT_Y + MINOR_HUB_LOCAL.y - MINOR_SAIL_RADIUS) - SUMMIT_Y
	return minf(main_clear, minor_clear)


func step_animations(dt: float) -> void:
	var step_dt := clampf(dt, 0.0, 0.1)
	_anim_t += step_dt

	for gm in _godray_mats:
		if gm != null:
			gm.set_shader_parameter("u_anim_time", _anim_t)
	for wm in _water_mats:
		if wm != null:
			wm.set_shader_parameter("u_anim_time", _anim_t)

	if _windmill_pivot != null and is_instance_valid(_windmill_pivot):
		_windmill_pivot.rotate_z(deg_to_rad(-14.0) * step_dt)

	for mw in _minor_windmill_pivots:
		var mnode := mw["node"] as Node3D
		if mnode != null and is_instance_valid(mnode):
			mnode.rotate_z(deg_to_rad(float(mw["speed_deg"])) * step_dt)

	if _astrolabe_pivot != null and is_instance_valid(_astrolabe_pivot):
		_astrolabe_pivot.rotate_y(deg_to_rad(16.0) * step_dt)
	if _astrolabe_ring_b != null and is_instance_valid(_astrolabe_ring_b):
		_astrolabe_ring_b.rotate_x(deg_to_rad(22.0) * step_dt)

	if _chapel_bell_pivot != null and is_instance_valid(_chapel_bell_pivot):
		_chapel_bell_pivot.rotation.x = sin(_anim_t * 1.9) * 0.11
		_chapel_bell_pivot.rotation.z = cos(_anim_t * 1.4) * 0.05

	for wb in _windbell_pivots:
		var node := wb["node"] as Node3D
		if node != null and is_instance_valid(node):
			var ph := float(wb["phase"])
			node.rotation.z = sin(_anim_t * 2.3 + ph) * 0.09
			node.rotation.x = cos(_anim_t * 1.8 + ph * 1.2) * 0.05

	for ll in _lantern_lights:
		var ol := ll["light"] as OmniLight3D
		if ol != null and is_instance_valid(ol):
			ol.light_energy = float(ll["base_energy"]) * (0.94 + 0.06 * sin(_anim_t * 4.5 + float(ll["phase"])))


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
func _make_group(gname: String) -> Node3D:
	var n := Node3D.new()
	n.name = gname
	_root.add_child(n)
	return n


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


func _box(parent: Node3D, pname: String, pos: Vector3, size: Vector3, tex_key: String, tile_m: float = 4.0, tint: Color = Color.WHITE, add_col: bool = true, col_layer: int = LAYER_SOLID, static_batch: bool = true) -> MeshInstance3D:
	if static_batch:
		return _mats.add_textured_box(parent, pname, pos, size, tex_key, tile_m, tint, add_col, col_layer)
	return _mats.add_textured_box(parent, pname, pos, size, tex_key, tile_m, tint, add_col, col_layer, false)


func _panel(parent: Node3D, pname: String, pos: Vector3, size: Vector3, tex_key: String, u_span: float, v_span: float, tint: Color = Color.WHITE, emissive: float = 0.0, add_col: bool = false, col_layer: int = LAYER_SOLID, static_batch: bool = true) -> MeshInstance3D:
	return _mats.add_panel_box(parent, pname, pos, size, tex_key, u_span, v_span, tint, emissive, add_col, col_layer, 0.0, static_batch)


func _roof(parent: Node3D, rname: String, pos: Vector3, width_x: float, depth_z: float, ridge_h: float, yaw_deg: float = 0.0, tex_key: String = "roof_slate_blue", tile_m: float = 2.2, tint: Color = Color.WHITE, ridge_along_x: bool = true, add_col: bool = false, gable_tex: String = "plaster_timber_cream") -> MeshInstance3D:
	return _mats.add_sloped_roof(parent, rname, pos, width_x, depth_z, ridge_h, yaw_deg, tex_key, tile_m, tint, ridge_along_x, add_col, gable_tex)


func _stair(parent: Node3D, sname: String, p0: Vector3, p1: Vector3, width_m: float, steps: int, tread_tex: String = "plaza_flagstone", riser_tex: String = "stone_foundation", tile_m: float = 4.0) -> Node3D:
	return _mats.add_stair_flight(parent, sname, p0, p1, width_m, steps, tread_tex, riser_tex, tile_m, true)


func _add_xform_box(parent: Node3D, bname: String, center: Vector3, rot_deg: Vector3, size: Vector3, tex_key: String, tile_m: float = 4.0, tint: Color = Color.WHITE, double_sided: bool = false, add_col: bool = false, col_layer: int = LAYER_SOLID, static_batch: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = bname
	mi.mesh = _mats.make_box_mesh(size, tex_key, tile_m, tint)
	if double_sided:
		mi.material_override = _mats.get_world_mat(tex_key, Vector2.ONE, tint, false, true)
	mi.position = center
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	_mats._register_mesh_for_batch(mi, static_batch)
	if add_col:
		var eff_layer := col_layer
		if (col_layer & LAYER_SOLID) != 0 and size.y >= 2.6:
			eff_layer = col_layer | 128
		var sb := _mats.add_box_collider(mi, size, eff_layer, bname + "_Col")
		_mats._register_collider_for_batch(sb, static_batch)
	return mi


func _emit_tri_st(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, nrm: Vector3, uv0: Vector2, uv1: Vector2, uv2: Vector2) -> void:
	st.set_normal(nrm)
	st.set_uv(uv0)
	st.add_vertex(p0)
	st.set_normal(nrm)
	st.set_uv(uv1)
	st.add_vertex(p1)
	st.set_normal(nrm)
	st.set_uv(uv2)
	st.add_vertex(p2)


func _emit_quad_st(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, nrm: Vector3, uv0: Vector2, uv1: Vector2, uv2: Vector2, uv3: Vector2) -> void:
	_emit_tri_st(st, p0, p1, p2, nrm, uv0, uv1, uv2)
	_emit_tri_st(st, p0, p2, p3, nrm, uv0, uv2, uv3)


func _subtract_interval(a0: float, a1: float, blocks: Array[Vector2]) -> Array[Vector2]:
	var segs: Array[Vector2] = [Vector2(a0, a1)]
	for b in blocks:
		var b0 := minf(b.x, b.y)
		var b1 := maxf(b.x, b.y)
		var next_segs: Array[Vector2] = []
		for s in segs:
			if b1 <= s.x + 0.0005 or b0 >= s.y - 0.0005:
				next_segs.append(s)
			else:
				if b0 > s.x + 0.0005:
					next_segs.append(Vector2(s.x, b0))
				if b1 < s.y - 0.0005:
					next_segs.append(Vector2(b1, s.y))
		segs = next_segs
	return segs


func _emit_wall_seg(st: SurfaceTool, ax: float, az: float, bx: float, bz: float, y_bot: float, y_top: float, safe_t: float) -> void:
	var nrm := Vector3(bz - az, 0.0, -(bx - ax)).normalized()
	var u_len := Vector2(bx - ax, bz - az).length() / safe_t
	var v_h := (y_top - y_bot) / safe_t
	_emit_quad_st(
		st,
		Vector3(bx, y_bot, bz), Vector3(bx, y_top, bz),
		Vector3(ax, y_top, az), Vector3(ax, y_bot, az),
		nrm, Vector2(0.0, v_h), Vector2(0.0, 0.0), Vector2(u_len, 0.0), Vector2(u_len, v_h)
	)


func _add_polygon_prism(parent: Node3D, pname: String, pts_xz: PackedVector2Array, y_bot: float, y_top: float, tex_key: String, tile_m: float = 4.0, tint: Color = Color.WHITE, add_col: bool = true, col_layer: int = LAYER_WALKABLE, static_batch: bool = true) -> MeshInstance3D:
	var n := pts_xz.size()
	var safe_t := maxf(0.25, tile_m)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p0 := pts_xz[0]
	for i in range(1, n - 1):
		var p1 := pts_xz[i]
		var p2 := pts_xz[i + 1]
		_emit_tri_st(st, Vector3(p0.x, y_top, p0.y), Vector3(p1.x, y_top, p1.y), Vector3(p2.x, y_top, p2.y), Vector3.UP, Vector2(p0.x / safe_t, p0.y / safe_t), Vector2(p1.x / safe_t, p1.y / safe_t), Vector2(p2.x / safe_t, p2.y / safe_t))
		_emit_tri_st(st, Vector3(p0.x, y_bot, p0.y), Vector3(p2.x, y_bot, p2.y), Vector3(p1.x, y_bot, p1.y), Vector3.DOWN, Vector2(p0.x / safe_t, p0.y / safe_t), Vector2(p2.x / safe_t, p2.y / safe_t), Vector2(p1.x / safe_t, p1.y / safe_t))
	for i in range(n):
		var a := pts_xz[i]
		var b := pts_xz[(i + 1) % n]
		_emit_wall_seg(st, a.x, a.y, b.x, b.y, y_bot, y_top, safe_t)
	st.generate_tangents()
	var mesh := st.commit()
	if mesh != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, _mats.get_world_mat(tex_key, Vector2.ONE, tint, false, false))
	var mi := MeshInstance3D.new()
	mi.name = pname
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	_mats._register_mesh_for_batch(mi, static_batch)
	if add_col:
		var sb := StaticBody3D.new()
		sb.name = pname + "_Col"
		sb.collision_layer = col_layer
		sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		var cshape := ConvexPolygonShape3D.new()
		var cpts := PackedVector3Array()
		for pt in pts_xz:
			cpts.append(Vector3(pt.x, y_bot, pt.y))
			cpts.append(Vector3(pt.x, y_top, pt.y))
		cshape.points = cpts
		cs.shape = cshape
		sb.add_child(cs)
		mi.add_child(sb)
		_mats._register_collider_for_batch(sb, static_batch)
	return mi


func _add_unified_rect_deck(parent: Node3D, dname: String, rects: Array[Rect2], y_bot: float, y_top: float, tex_key: String, tile_m: float = 4.0, tint: Color = Color.WHITE, add_col: bool = true, col_layer: int = LAYER_WALKABLE, extra_polys: Array = [], omit_blocks: Array[Rect2] = []) -> MeshInstance3D:
	var safe_t := maxf(0.25, tile_m)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var all_block_rects: Array[Rect2] = []
	all_block_rects.append_array(rects)
	all_block_rects.append_array(omit_blocks)

	for r in rects:
		var x0 := r.position.x
		var z0 := r.position.y
		var x1 := r.end.x
		var z1 := r.end.y
		_emit_quad_st(
			st,
			Vector3(x0, y_top, z0), Vector3(x1, y_top, z0),
			Vector3(x1, y_top, z1), Vector3(x0, y_top, z1),
			Vector3.UP,
			Vector2(x0 / safe_t, z0 / safe_t), Vector2(x1 / safe_t, z0 / safe_t),
			Vector2(x1 / safe_t, z1 / safe_t), Vector2(x0 / safe_t, z1 / safe_t)
		)
		_emit_quad_st(
			st,
			Vector3(x0, y_bot, z1), Vector3(x1, y_bot, z1),
			Vector3(x1, y_bot, z0), Vector3(x0, y_bot, z0),
			Vector3.DOWN,
			Vector2(x0 / safe_t, z1 / safe_t), Vector2(x1 / safe_t, z1 / safe_t),
			Vector2(x1 / safe_t, z0 / safe_t), Vector2(x0 / safe_t, z0 / safe_t)
		)

		var blk_n: Array[Vector2] = []
		var blk_s: Array[Vector2] = []
		var blk_w: Array[Vector2] = []
		var blk_e: Array[Vector2] = []
		for r2 in all_block_rects:
			if r2 == r:
				continue
			if absf(r2.end.y - z0) < 0.001 or (r2.position.y < z0 - 0.001 and r2.end.y > z0 + 0.001):
				blk_n.append(Vector2(r2.position.x, r2.end.x))
			if absf(r2.position.y - z1) < 0.001 or (r2.position.y < z1 - 0.001 and r2.end.y > z1 + 0.001):
				blk_s.append(Vector2(r2.position.x, r2.end.x))
			if absf(r2.end.x - x0) < 0.001 or (r2.position.x < x0 - 0.001 and r2.end.x > x0 + 0.001):
				blk_w.append(Vector2(r2.position.y, r2.end.y))
			if absf(r2.position.x - x1) < 0.001 or (r2.position.x < x1 - 0.001 and r2.end.x > x1 + 0.001):
				blk_e.append(Vector2(r2.position.y, r2.end.y))
		for ep in extra_polys:
			var epts := ep["pts"] as PackedVector2Array
			var en := epts.size()
			for ei in range(en):
				var ea := epts[ei]
				var eb := epts[(ei + 1) % en]
				if absf(ea.y - eb.y) < 0.001:
					if absf(ea.y - z0) < 0.001:
						blk_n.append(Vector2(minf(ea.x, eb.x), maxf(ea.x, eb.x)))
					if absf(ea.y - z1) < 0.001:
						blk_s.append(Vector2(minf(ea.x, eb.x), maxf(ea.x, eb.x)))
				if absf(ea.x - eb.x) < 0.001:
					if absf(ea.x - x0) < 0.001:
						blk_w.append(Vector2(minf(ea.y, eb.y), maxf(ea.y, eb.y)))
					if absf(ea.x - x1) < 0.001:
						blk_e.append(Vector2(minf(ea.y, eb.y), maxf(ea.y, eb.y)))

		for seg in _subtract_interval(x0, x1, blk_n):
			_emit_wall_seg(st, seg.x, z0, seg.y, z0, y_bot, y_top, safe_t)
		for seg in _subtract_interval(x0, x1, blk_s):
			_emit_wall_seg(st, seg.y, z1, seg.x, z1, y_bot, y_top, safe_t)
		for seg in _subtract_interval(z0, z1, blk_w):
			_emit_wall_seg(st, x0, seg.y, x0, seg.x, y_bot, y_top, safe_t)
		for seg in _subtract_interval(z0, z1, blk_e):
			_emit_wall_seg(st, x1, seg.x, x1, seg.y, y_bot, y_top, safe_t)

	for ep in extra_polys:
		var epts := ep["pts"] as PackedVector2Array
		var outer_edges := ep["outer_edges"] as Array
		var ep0 := epts[0]
		for i in range(1, epts.size() - 1):
			var ep1 := epts[i]
			var ep2 := epts[i + 1]
			_emit_tri_st(st, Vector3(ep0.x, y_top, ep0.y), Vector3(ep1.x, y_top, ep1.y), Vector3(ep2.x, y_top, ep2.y), Vector3.UP, Vector2(ep0.x / safe_t, ep0.y / safe_t), Vector2(ep1.x / safe_t, ep1.y / safe_t), Vector2(ep2.x / safe_t, ep2.y / safe_t))
			_emit_tri_st(st, Vector3(ep0.x, y_bot, ep0.y), Vector3(ep2.x, y_bot, ep2.y), Vector3(ep1.x, y_bot, ep1.y), Vector3.DOWN, Vector2(ep0.x / safe_t, ep0.y / safe_t), Vector2(ep2.x / safe_t, ep2.y / safe_t), Vector2(ep1.x / safe_t, ep1.y / safe_t))
		for ei in outer_edges:
			var idx := int(ei)
			var ea := epts[idx]
			var eb := epts[(idx + 1) % epts.size()]
			_emit_wall_seg(st, ea.x, ea.y, eb.x, eb.y, y_bot, y_top, safe_t)

	st.generate_tangents()
	var mesh := st.commit()
	if mesh != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, _mats.get_world_mat(tex_key, Vector2.ONE, tint, false, false))
	var mi := MeshInstance3D.new()
	mi.name = dname
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	_mats._register_mesh_for_batch(mi, true)

	if add_col:
		var sb := StaticBody3D.new()
		sb.name = dname + "_Col"
		sb.collision_layer = col_layer
		sb.collision_mask = 0
		var h := y_top - y_bot
		var cy_mid := (y_bot + y_top) * 0.5
		for ri in range(rects.size()):
			var r := rects[ri]
			var cs := CollisionShape3D.new()
			cs.name = "Box_%d" % ri
			var bx := BoxShape3D.new()
			bx.size = Vector3(r.size.x, h, r.size.y)
			cs.shape = bx
			cs.position = Vector3(r.position.x + r.size.x * 0.5, cy_mid, r.position.y + r.size.y * 0.5)
			sb.add_child(cs)
		for epi in range(extra_polys.size()):
			var epts := (extra_polys[epi] as Dictionary)["pts"] as PackedVector2Array
			var cs := CollisionShape3D.new()
			cs.name = "Poly_%d" % epi
			var cshape := ConvexPolygonShape3D.new()
			var cpts := PackedVector3Array()
			for pt in epts:
				cpts.append(Vector3(pt.x, y_bot, pt.y))
				cpts.append(Vector3(pt.x, y_top, pt.y))
			cshape.points = cpts
			cs.shape = cshape
			sb.add_child(cs)
		mi.add_child(sb)
		_mats._register_collider_for_batch(sb, true)
	return mi


func _add_stone_lantern(parent: Node3D, lname: String, base_pos: Vector3, energy: float = 1.45, range_m: float = 9.0, phase: float = 0.0) -> void:
	_box(parent, lname + "_Plinth", base_pos + Vector3(0.0, 0.24, 0.0), Vector3(0.46, 0.48, 0.46), "stone_foundation", 2.0, Color.WHITE, true, LAYER_SOLID)
	_box(parent, lname + "_Shaft", base_pos + Vector3(0.0, 1.38, 0.0), Vector3(0.24, 1.80, 0.24), "stone_foundation", 2.0, Color.WHITE, true, LAYER_SOLID)
	_box(parent, lname + "_Cap", base_pos + Vector3(0.0, 2.55, 0.0), Vector3(0.56, 0.18, 0.56), "roof_slate_blue", 1.5, Color.WHITE, false, LAYER_SOLID)
	R27Props3D.add_3d_lantern(parent, _mats, lname + "_Lantern3D", base_pos + Vector3(0.0, 1.98, 0.0), 0.48, 0.58, 1.55, true)

	var ol := OmniLight3D.new()
	ol.name = lname + "_Omni"
	ol.position = base_pos + Vector3(0.0, 2.30, 0.0)
	ol.light_color = Color("#FFD48C")
	ol.light_energy = energy
	ol.omni_range = range_m
	ol.omni_attenuation = 1.25
	ol.shadow_enabled = false
	ol.distance_fade_enabled = true
	ol.distance_fade_begin = 58.0
	ol.distance_fade_length = 18.0
	parent.add_child(ol)
	_lantern_lights.append({"light": ol, "base_energy": energy, "phase": phase})
	_record_audit(lname, "prop", base_pos, Vector3(0.50, 2.6, 0.50), base_pos.y, parent)


func _add_bench(parent: Node3D, bname: String, pos: Vector3, yaw_deg: float = 0.0, width_m: float = 2.0) -> void:
	_add_xform_box(parent, bname + "_Seat", pos + Vector3(0.0, 0.42, 0.0), Vector3(0.0, yaw_deg, 0.0), Vector3(width_m, 0.14, 0.56), "wood_oak_furniture", 2.0, Color.WHITE, false, true, LAYER_SOLID)
	_add_xform_box(parent, bname + "_Leg", pos + Vector3(0.0, 0.20, 0.0), Vector3(0.0, yaw_deg, 0.0), Vector3(width_m * 0.78, 0.40, 0.42), "stone_foundation", 2.0)
	_record_audit(bname, "prop", pos, Vector3(width_m, 0.5, 0.56), pos.y, parent)


func _add_hanging_windbell(parent: Node3D, b_name: String, pivot_pos: Vector3, phase: float, scale_k: float = 1.0) -> void:
	var pivot := Node3D.new()
	pivot.name = b_name
	pivot.position = pivot_pos
	parent.add_child(pivot)
	_mats.mark_no_batch(pivot)
	_box(pivot, "Cord", Vector3(0.0, -0.16 * scale_k, 0.0), Vector3(0.05 * scale_k, 0.32 * scale_k, 0.05 * scale_k), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID, false)
	_box(pivot, "BellBody", Vector3(0.0, -0.40 * scale_k, 0.0), Vector3(0.22 * scale_k, 0.26 * scale_k, 0.22 * scale_k), "wood_oak_furniture", 0.6, Color(1.32, 1.06, 0.52), false, LAYER_SOLID, false)
	_box(pivot, "Tag", Vector3(0.0, -0.68 * scale_k, 0.0), Vector3(0.11 * scale_k, 0.30 * scale_k, 0.02 * scale_k), "awning_red_cream", 1.0, Color.WHITE, false, LAYER_SOLID, false)
	_windbell_pivots.append({"node": pivot, "phase": phase})


func _add_balustrade_segment(parent: Node3D, b_name: String, p0: Vector3, p1: Vector3, height: float = 1.05) -> void:
	var span := p1 - p0
	var length := span.length()
	if length < 0.2:
		return
	var mid := (p0 + p1) * 0.5
	var yaw := rad_to_deg(atan2(-span.z, span.x))

	_add_xform_box(parent, b_name + "_Base", mid + Vector3(0.0, 0.14, 0.0), Vector3(0.0, yaw, 0.0), Vector3(length, 0.28, 0.34), "stone_foundation", 3.0)
	_add_xform_box(parent, b_name + "_Rail", mid + Vector3(0.0, height - 0.09, 0.0), Vector3(0.0, yaw, 0.0), Vector3(length, 0.18, 0.38), "plaza_flagstone", 3.0, Color(1.05, 1.03, 1.0))

	var n_posts := maxi(2, int(ceil(length / 2.6)) + 1)
	for i in range(n_posts):
		var t := float(i) / float(n_posts - 1)
		var pp := p0.lerp(p1, t)
		_add_xform_box(parent, "%s_Post_%d" % [b_name, i], pp + Vector3(0.0, height * 0.5, 0.0), Vector3(0.0, yaw, 0.0), Vector3(0.28, height, 0.30), "stone_foundation", 2.0)

	_mats.add_world_collider_box(parent, b_name + "_GuardCol", mid + Vector3(0.0, 1.15, 0.0), Vector3(length + 0.3, 2.3, 0.45), yaw, LAYER_GUARDRAIL)


func _add_stair_side_railing(parent: Node3D, rname: String, p0: Vector3, p1: Vector3, lateral_offset: Vector3) -> void:
	var a := p0 + lateral_offset
	var b := p1 + lateral_offset
	var delta := b - a
	var length := delta.length()
	var mid := (a + b) * 0.5
	var horiz := Vector2(delta.x, delta.z).length()
	var yaw := rad_to_deg(atan2(-delta.x, -delta.z))
	var pitch := rad_to_deg(atan2(delta.y, maxf(0.1, horiz)))

	_add_xform_box(parent, rname + "_Rail", mid + Vector3(0.0, 0.85, 0.0), Vector3(pitch, yaw, 0.0), Vector3(0.32, 0.22, length + 0.4), "plaza_flagstone", 3.0)
	_add_xform_box(parent, rname + "_Wall", mid + Vector3(0.0, 0.22, 0.0), Vector3(pitch, yaw, 0.0), Vector3(0.28, 0.90, length + 0.2), "stone_foundation", 3.0)
	_mats.add_world_collider_box(parent, rname + "_Col", mid + Vector3(0.0, 0.70, 0.0), Vector3(0.36, 1.80, length + 0.3), yaw, LAYER_GUARDRAIL)


func _add_windbell_festival_arch(parent: Node3D, aname: String, center_base: Vector3, width_m: float, height_m: float, yaw_deg: float, phase: float) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var hx := width_m * 0.5
	for sgn: float in [-1.0, 1.0]:
		var p_off := b * Vector3(sgn * hx, 0.0, 0.0)
		_box(parent, "%s_Post_%d" % [aname, int(sgn)], center_base + p_off + Vector3(0.0, height_m * 0.5, 0.0), Vector3(0.26, height_m, 0.26), "timber_beam_dark", 2.0)
	_add_xform_box(parent, aname + "_CrossBeam", center_base + Vector3(0.0, height_m + 0.14, 0.0), Vector3(0.0, yaw_deg, 0.0), Vector3(width_m + 0.8, 0.28, 0.32), "timber_beam_dark", 2.0)
	R27Props3D.add_3d_windbell_arch_garland(parent, _mats, aname + "_Garland3D", center_base + Vector3(0.0, height_m - 1.15, 0.0), width_m * 0.90, 1.15, yaw_deg)
	_add_hanging_windbell(parent, aname + "_Bell", center_base + Vector3(0.0, height_m - 0.10, 0.0), phase, 0.95)


func _add_curbed_wildflower_bed(parent: Node3D, bname: String, center: Vector3, size_xz: Vector2, seed_idx: int, with_boulder: bool = true) -> void:
	var w := size_xz.x
	var d := size_xz.y
	# Sculpted stone retaining curb + sunken meadow soil bed (non-overlapping corners)
	_box(parent, bname + "_CurbN", center + Vector3(0.0, 0.14, -d * 0.5), Vector3(w + 0.32, 0.28, 0.32), "curb_stone", 2.0, Color.WHITE, true, LAYER_SOLID)
	_box(parent, bname + "_CurbS", center + Vector3(0.0, 0.14,  d * 0.5), Vector3(w + 0.32, 0.28, 0.32), "curb_stone", 2.0, Color.WHITE, true, LAYER_SOLID)
	_box(parent, bname + "_CurbW", center + Vector3(-w * 0.5, 0.14, 0.0), Vector3(0.32, 0.28, maxf(0.20, d - 0.32)), "curb_stone", 2.0, Color.WHITE, true, LAYER_SOLID)
	_box(parent, bname + "_CurbE", center + Vector3( w * 0.5, 0.14, 0.0), Vector3(0.32, 0.28, maxf(0.20, d - 0.32)), "curb_stone", 2.0, Color.WHITE, true, LAYER_SOLID)
	_box(parent, bname + "_Soil", center + Vector3(0.0, 0.125, 0.0), Vector3(maxf(0.4, w - 0.34), 0.25, maxf(0.4, d - 0.34)), "grass_terrace_wheat", 2.8, Color(0.92, 1.03, 0.86), false, LAYER_SOLID)
	var fl_tints: Array[Color] = [
		Color(1.03, 0.96, 0.98),
		Color(1.02, 1.00, 0.93),
		Color(0.96, 1.00, 1.04),
		Color(1.04, 0.98, 0.94),
	]
	var fl_cnt := maxi(2, int(round(w * d / 16.0)))
	for fi in range(fl_cnt):
		var t := (float(fi) + 0.5) / float(fl_cnt)
		var ox := lerpf(-w * 0.32, w * 0.32, t)
		var oz := sin(float(seed_idx + fi) * 1.9) * d * 0.24
		R28Trees.add_3d_shrub_flowers(parent, _mats, "%s_Fl_%d" % [bname, fi], center + Vector3(ox, 0.25, oz), 1.12, fl_tints[(seed_idx + fi) % fl_tints.size()])
	if with_boulder:
		var is_large := (seed_idx % 2 == 1)
		var boulder_glb := "river_boulder_b.glb" if is_large else "river_boulder_a.glb"
		if _mats.has_r27_glb(boulder_glb):
			var bmat := _mats.get_triplanar_cliff_mat(0.55, Color("#8E857B"), Color("#6C8254"), 0.5, 0.04)
			var yaw_b := float(seed_idx) * 35.0
			_mats.add_r27_glb_instance(
				parent, bname + "_RockOutcrop", boulder_glb,
				center + Vector3(0.0, 0.18, 0.0), Vector3(0.75, 0.65, 0.72), yaw_b,
				{"_all": bmat}, true, true
			)
			var col_w := 3.4 if is_large else 2.4
			var col_d := 2.9 if is_large else 2.2
			var col_h := 1.95 if is_large else 1.40
			_mats.add_world_collider_box(parent, bname + "_BoulderCol", center + Vector3(0.0, col_h * 0.5 + 0.10, 0.0), Vector3(col_w, col_h, col_d), yaw_b, LAYER_SOLID, true)
	_record_audit(bname, "prop", center, Vector3(w + 0.4, 1.35, d + 0.4), center.y, parent)


# ---------------------------------------------------------------------------
# 1. NE Ceremonial Sanctuary Stairs (+26.4m -> +34.0m)
# ---------------------------------------------------------------------------
func _build_ne_sanctuary_stairs() -> void:
	var g := _make_group("Tier3_NESanctuaryStairs")
	var p_bot := Vector3(16.0, PLAZA_Y, -34.0)
	var p_mid_in := Vector3(20.0, 30.2, -40.0)
	var p_mid := Vector3(20.0, 30.2, -42.0)
	var p_mid_out := Vector3(20.0, 30.2, -44.0)
	var p_top := Vector3(20.0, CHAPEL_Y - 0.020, -48.06)

	_stair(g, "NESanctuaryFlight1", p_bot, p_mid_in, 4.6, 16, "plaza_flagstone", "stone_foundation", 4.0)
	_box(g, "NESanctuaryMidLanding", p_mid + Vector3(0.0, -0.175, 0.0), Vector3(5.0, 0.35, 4.4), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "NESanctuaryMidLandingPier", p_mid + Vector3(0.0, -2.175, 0.0), Vector3(4.84, 3.65, 4.24), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "NESanctuaryMidPier", p_mid + Vector3(0.0, -5.8, 0.0), Vector3(4.9, 4.0, 4.3), "cliff_rock_strata", 6.0, Color.WHITE, true, LAYER_SOLID)
	_stair(g, "NESanctuaryFlight2", p_mid_out, p_top, 4.6, 16, "plaza_flagstone", "stone_foundation", 4.0)
	_box(g, "NESanctuaryFlight2_Base", Vector3(20.0, 28.25, -46.0), Vector3(4.5, 3.7, 4.2), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)

	var f1_dir := Vector3(p_mid_in.x - p_bot.x, 0.0, p_mid_in.z - p_bot.z).normalized()
	var f1_right := Vector3(-f1_dir.z, 0.0, f1_dir.x) * 2.55
	_add_stair_side_railing(g, "NEFlight1_RailL", p_bot, p_mid_in, -f1_right)
	_add_stair_side_railing(g, "NEFlight1_RailR", p_bot, p_mid_in, f1_right)
	_add_balustrade_segment(g, "NEMid_RailW", Vector3(17.55, 30.2, -44.0), Vector3(17.55, 30.2, -40.0), 1.05)
	_add_balustrade_segment(g, "NEMid_RailE", Vector3(22.45, 30.2, -44.0), Vector3(22.45, 30.2, -40.0), 1.05)
	_add_stair_side_railing(g, "NEFlight2_RailW", p_mid_out, p_top, Vector3(-2.55, 0.0, 0.0))
	_add_stair_side_railing(g, "NEFlight2_RailE", p_mid_out, p_top, Vector3(2.55, 0.0, 0.0))

	_add_windbell_festival_arch(g, "NEStairArch_Bot", p_bot + Vector3(0.0, 0.0, -0.4), 5.0, 3.6, -32.0, 0.2)
	_add_windbell_festival_arch(g, "NEStairArch_Mid", p_mid, 4.9, 3.6, 0.0, 1.3)
	_add_windbell_festival_arch(g, "NEStairArch_Top", Vector3(20.0, CHAPEL_Y, -48.1), 5.0, 3.6, 0.0, 2.4)
	_add_stone_lantern(g, "NEStairLamp_BotL", p_bot + Vector3(-2.7, 0.0, 0.5), 1.45, 9.0, 0.4)
	_add_stone_lantern(g, "NEStairLamp_BotR", p_bot + Vector3(2.7, 0.0, 0.5), 1.45, 9.0, 1.2)
	_add_stone_lantern(g, "NEStairLamp_Mid", p_mid + Vector3(2.1, 0.0, 0.0), 1.45, 9.0, 2.0)


# ---------------------------------------------------------------------------
# 1B. West Sanctuary Stairway (+26.4m Clocktower Quarter -> +34.0m West Cloister)
# ---------------------------------------------------------------------------
func _build_west_sanctuary_stairs() -> void:
	var g := _make_group("Tier3_WestSanctuaryStairs")
	var p_bot := Vector3(-41.0, PLAZA_Y, -38.0)
	var p_mid_in := Vector3(-41.0, 30.2, -42.0)
	var p_mid := Vector3(-41.0, 30.2, -43.0)
	var p_mid_out := Vector3(-41.0, 30.2, -44.0)
	var p_top := Vector3(-41.0, CHAPEL_Y - 0.020, -48.06)

	_stair(g, "WestSanctuaryFlight1", p_bot, p_mid_in, 5.2, 16, "plaza_flagstone", "stone_foundation", 4.0)
	_box(g, "WestSanctuaryMidLanding", p_mid + Vector3(0.0, -0.175, 0.0), Vector3(5.4, 0.35, 2.3), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "WestSanctuaryMidLandingPier", p_mid + Vector3(0.0, -2.075, 0.0), Vector3(5.30, 3.45, 2.24), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "WestSanctuaryMidPier", p_mid + Vector3(0.0, -5.2, 0.0), Vector3(5.2, 3.4, 2.2), "cliff_rock_strata", 6.0, Color.WHITE, true, LAYER_SOLID)
	_stair(g, "WestSanctuaryFlight2", p_mid_out, p_top, 5.2, 16, "plaza_flagstone", "stone_foundation", 4.0)
	_box(g, "WestSanctuaryFlight2_Base", Vector3(-41.0, 28.25, -46.0), Vector3(5.0, 3.7, 4.2), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)

	_add_stair_side_railing(g, "WestFlight1_RailW", p_bot, p_mid_in, Vector3(-2.78, 0.0, 0.0))
	_add_stair_side_railing(g, "WestFlight1_RailE", p_bot, p_mid_in, Vector3(2.78, 0.0, 0.0))
	_add_balustrade_segment(g, "WestMid_RailW", Vector3(-43.78, 30.2, -44.1), Vector3(-43.78, 30.2, -41.9), 1.05)
	_add_balustrade_segment(g, "WestMid_RailE", Vector3(-38.22, 30.2, -44.1), Vector3(-38.22, 30.2, -41.9), 1.05)
	_add_stair_side_railing(g, "WestFlight2_RailW", p_mid_out, p_top, Vector3(-2.78, 0.0, 0.0))
	_add_stair_side_railing(g, "WestFlight2_RailE", p_mid_out, p_top, Vector3(2.78, 0.0, 0.0))

	_add_windbell_festival_arch(g, "WestStairArch_Mid", p_mid, 5.4, 3.6, 0.0, 1.8)
	_add_windbell_festival_arch(g, "WestStairArch_Top", Vector3(-41.0, CHAPEL_Y, -48.1), 5.6, 3.8, 0.0, 2.7)
	_add_stone_lantern(g, "WestStairLamp_BotW", Vector3(-44.6, PLAZA_Y, -37.2), 1.45, 9.5, 0.5)
	_add_stone_lantern(g, "WestStairLamp_TopW", Vector3(-44.0, CHAPEL_Y, -48.2), 1.50, 9.5, 2.3)


# ---------------------------------------------------------------------------
# 2. +34m Expanded Chapel Plateau (X in [-112, +116], Z in [-84, -42])
# ---------------------------------------------------------------------------
func _build_chapel_plateau_and_wings() -> void:
	var g := _make_group("Tier3_ChapelPlateau")
	var cy := CHAPEL_Y

	# Unified watertight +34m plateau deck split cleanly around West & NE stairs (0/12 stair AABB hits, 0 internal seams!)
	var north_rects: Array[Rect2] = [
		Rect2(-104.0, -84.0,  40.0,  3.0), # WestMonasteryDeckN
		Rect2(-112.0, -81.0,  48.0, 33.0), # WestMonasteryDeckMain_N
		Rect2( -64.0, -74.0,   8.0,  6.0), # WestCloisterDeckNW
		Rect2( -64.0, -68.0,  52.0, 20.0), # WestCloisterDeckMain
		Rect2( -12.0, -68.0,  50.0, 20.0), # ChapelDeckMain
		Rect2(  56.0, -72.0,  16.0,  4.0), # EastLawnDeckNE
		Rect2(  38.0, -68.0,  34.0, 20.0), # EastLawnDeckMain_N
		Rect2(  72.0, -78.0,  44.0, 30.0), # EastChimeDeckMain_N
	]
	var south_w_rects: Array[Rect2] = [
		Rect2(-112.0, -48.0, 48.0, 5.0), # WestMonasteryDeckMain_S
		Rect2( -64.0, -48.0, 20.2, 4.0), # WestCloisterDeckSouthW
	]
	var south_mid_rects: Array[Rect2] = [
		Rect2( -38.2, -48.0, 55.6, 4.0), # WestCloisterDeckSouthE + ChapelDeckSouthOverlookW
	]
	var south_e_rects: Array[Rect2] = [
		Rect2(  22.6, -48.0, 15.4, 4.0), # ChapelDeckSouthWingE
		Rect2(  38.0, -48.0, 34.0, 4.0), # EastLawnDeckMain_S
		Rect2(  72.0, -48.0, 44.0, 6.0), # EastChimeDeckMain_S
	]
	var all_south_rects: Array[Rect2] = []
	all_south_rects.append_array(south_w_rects)
	all_south_rects.append_array(south_mid_rects)
	all_south_rects.append_array(south_e_rects)
	_add_unified_rect_deck(g, "ChapelPlateauNorth", north_rects, cy - 2.40, cy, "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE, [], [])
	_add_unified_rect_deck(g, "ChapelPlateauSouthW", south_w_rects, cy - 1.15, cy, "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE, [], north_rects)
	_add_unified_rect_deck(g, "ChapelPlateauSouthMid", south_mid_rects, cy - 1.15, cy, "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE, [], north_rects)
	_add_unified_rect_deck(g, "ChapelPlateauSouthE", south_e_rects, cy - 1.15, cy, "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE, [], north_rects)

	# Recessed Solid Cliff Bastion Cores (Y_top <= 32.9m, seated continuously down to +12m/+24m)
	_box(g, "ChapelCliffBastionMain", Vector3(13.0, 28.0, -58.2), Vector3(48.2, 9.6, 18.8), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "ChapelCliffBastionSouthW", Vector3(2.5, 27.45, -46.45), Vector3(28.4, 10.9, 2.50), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "ChapelCliffBastionSouthE", Vector3(30.3, 27.45, -46.45), Vector3(14.2, 10.9, 2.50), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "ChapelCliffSubBase", Vector3(2.0, 17.6, -59.0), Vector3(218.0, 12.8, 30.0), "cliff_rock_strata", 10.0, Color.WHITE, true, LAYER_SOLID)

	_box(g, "WestCloisterBastionMain", Vector3(-38.0, 28.0, -58.0), Vector3(50.0, 9.6, 18.8), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "WestCloisterBastionNW", Vector3(-60.0, 24.0, -70.6), Vector3(6.8, 17.6, 5.2), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "WestCloisterBastionSouthW", Vector3(-53.8, 27.45, -46.45), Vector3(18.6, 10.9, 2.50), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "WestCloisterBastionSouthE", Vector3(-25.1, 27.45, -46.45), Vector3(24.6, 10.9, 2.50), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "WestMonasteryBastion", Vector3(-88.0, 22.0, -62.0), Vector3(46.2, 21.8, 36.2), "cliff_rock_strata", 9.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "WestMonasteryBastionN", Vector3(-84.0, 22.0, -82.0), Vector3(38.0, 21.8, 2.4), "cliff_rock_strata", 9.0, Color.WHITE, true, LAYER_SOLID)

	_box(g, "EastLawnBastionMain", Vector3(55.0, 28.1, -56.2), Vector3(32.0, 9.8, 22.8), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "EastLawnBastionNE", Vector3(64.0, 24.0, -69.6), Vector3(14.4, 17.6, 3.4), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "EastChimeBastion", Vector3(94.0, 22.0, -60.15), Vector3(42.2, 21.8, 33.9), "cliff_rock_strata", 9.0, Color.WHITE, true, LAYER_SOLID)

	# Courtyard Paving Inlays & Planters (>= 0.024m above deck, clear of NE stair!)
	_box(g, "ChapelForecourtInlay", Vector3(18.0, cy + 0.012, -49.9), Vector3(12.0, 0.024, 3.4), "cobble_street", 4.0, Color(0.96, 0.94, 0.90), false, LAYER_WALKABLE)
	_box(g, "MidOverlookMedallion", Vector3(0.0, cy + 0.012, -46.0), Vector3(6.8, 0.024, 2.8), "cobble_street", 3.5, Color(1.04, 1.01, 0.96), false, LAYER_WALKABLE)

	var garden_pts: Array[Vector3] = [
		Vector3(2.5, cy, -51.0), Vector3(6.5, cy, -51.0),
		Vector3(10.5, cy, -49.5), Vector3(25.5, cy, -49.5),
		Vector3(31.5, cy, -55.0), Vector3(31.5, cy, -62.0),
	]
	for gi in range(garden_pts.size()):
		var gp := garden_pts[gi]
		_box(g, "ChapelPlanter_%d" % gi, gp + Vector3(0.0, 0.24, 0.0), Vector3(1.65, 0.48, 0.95), "stone_foundation", 2.0, Color.WHITE, true, LAYER_SOLID)
		R28Trees.add_3d_shrub_flowers(g, _mats, "ChapelRoses3D_%d" % gi, gp + Vector3(0.0, 0.48, 0.0), 1.08, Color(1.03, 0.96, 0.96))
		_record_audit("chapel_planter_%d" % gi, "prop", gp, Vector3(1.65, 1.35, 0.95), cy, g)

	for bx: float in [-4.5, 0.0, 4.5, 30.0]:
		var bz := -45.6 if bx < 10.0 else -58.0
		var byaw := 0.0 if bx < 10.0 else 90.0
		_add_bench(g, "ChapelBench_%.1f" % bx, Vector3(bx, cy, bz), byaw, 1.9)

	for lp: Vector3 in [Vector3(-10.2, cy, -45.5), Vector3(-2.5, cy, -45.5), Vector3(4.5, cy, -45.5), Vector3(14.5, cy, -47.2), Vector3(25.2, cy, -47.2), Vector3(32.5, cy, -50.0)]:
		_add_stone_lantern(g, "ChapelLantern_%.0f_%.0f" % [lp.x, lp.z], lp, 1.50, 10.0, lp.x * 0.2)

	# Perimeter Balustrades — OPENED at X=-63.8 (Z in [-62..-48]) & X=+71.8 (Z in [-62..-48]) for East/West Wings!
	_add_balustrade_segment(g, "WestMonasteryBal_W", Vector3(-111.8, cy, -80.8), Vector3(-111.8, cy, -43.2), 1.05)
	_add_balustrade_segment(g, "WestMonasteryBal_S", Vector3(-111.8, cy, -43.2), Vector3(-64.2, cy, -43.2), 1.05)
	_add_balustrade_segment(g, "WestMonasteryBal_NW", Vector3(-111.8, cy, -80.8), Vector3(-104.0, cy, -80.8), 1.05)
	_add_balustrade_segment(g, "WestMonasteryBal_NStepW", Vector3(-104.0, cy, -83.8), Vector3(-104.0, cy, -80.8), 1.05)
	_add_balustrade_segment(g, "WestMonasteryBal_N", Vector3(-104.0, cy, -83.8), Vector3(-64.0, cy, -83.8), 1.05)
	_add_balustrade_segment(g, "WestCloisterJoin_NW", Vector3(-63.8, cy, -83.8), Vector3(-63.8, cy, -62.0), 1.05)
	_add_balustrade_segment(g, "WestCloisterJoin_SW", Vector3(-63.8, cy, -48.0), Vector3(-63.8, cy, -44.2), 1.05)
	_add_balustrade_segment(g, "WestCloisterBal_NW", Vector3(-63.8, cy, -73.8), Vector3(-56.2, cy, -73.8), 1.05)
	_add_balustrade_segment(g, "WestCloisterBal_SW", Vector3(-63.8, cy, -44.2), Vector3(-43.8, cy, -44.2), 1.05)
	_add_balustrade_segment(g, "WestCloisterBal_StairW", Vector3(-43.8, cy, -48.0), Vector3(-43.8, cy, -44.2), 1.05)
	_add_balustrade_segment(g, "WestCloisterBal_StairE", Vector3(-38.2, cy, -48.0), Vector3(-38.2, cy, -44.2), 1.05)
	_add_balustrade_segment(g, "ChapelBal_SouthOverlookW", Vector3(-38.2, cy, -44.2), Vector3(17.4, cy, -44.2), 1.05)
	_add_balustrade_segment(g, "ChapelBal_StairNotchW", Vector3(17.4, cy, -48.0), Vector3(17.4, cy, -44.2), 1.05)
	_add_balustrade_segment(g, "ChapelBal_StairNotchE", Vector3(22.6, cy, -48.0), Vector3(22.6, cy, -44.2), 1.05)
	_add_balustrade_segment(g, "EastLawnBal_South", Vector3(22.6, cy, -44.2), Vector3(71.8, cy, -44.2), 1.05)
	_add_balustrade_segment(g, "EastLawnJoin_NE", Vector3(71.8, cy, -77.8), Vector3(71.8, cy, -62.0), 1.05)
	_add_balustrade_segment(g, "EastLawnJoin_SE", Vector3(71.8, cy, -48.0), Vector3(71.8, cy, -42.2), 1.05)
	_add_balustrade_segment(g, "EastLawnBal_NE", Vector3(56.2, cy, -71.8), Vector3(71.8, cy, -71.8), 1.05)
	_add_balustrade_segment(g, "ChapelBal_NorthMidE", Vector3(27.0, cy, -67.8), Vector3(44.0, cy, -67.8), 1.05)
	_add_balustrade_segment(g, "EastChimeBal_N", Vector3(71.8, cy, -77.8), Vector3(115.8, cy, -77.8), 1.05)
	_add_balustrade_segment(g, "EastChimeBal_E", Vector3(115.8, cy, -77.8), Vector3(115.8, cy, -42.2), 1.05)
	_add_balustrade_segment(g, "EastChimeBal_S", Vector3(71.8, cy, -42.2), Vector3(115.8, cy, -42.2), 1.05)


# ---------------------------------------------------------------------------
# 3. Windbell Chapel Sanctuary (18m x 13m, Conical Turret Bell Spire + Dormers)
# ---------------------------------------------------------------------------
func _build_windbell_chapel_sanctuary() -> void:
	var g := _make_group("Tier3_WindbellChapelSanctuary")
	var c := CHAPEL_POS
	var hw := 9.0
	var hd := 6.5
	var wall_h := 6.6

	_box(g, "ChapelStonePlinth", c + Vector3(0.0, 0.55, 0.0), Vector3(hw * 2.0 + 0.6, 1.10, hd * 2.0 + 0.6), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "ChapelNaveBody", c + Vector3(0.0, wall_h * 0.5 + 0.8, 0.0), Vector3(hw * 2.0, wall_h - 0.8, hd * 2.0), "plaster_timber_cream", 4.0, Color.WHITE, true, LAYER_SOLID)

	for bx: float in [-8.6, -4.4, 4.4, 8.6]:
		for sz: float in [-hd - 0.35, hd + 0.35]:
			_box(g, "ChapelButtress_%.1f_%.1f" % [bx, sz], c + Vector3(bx, 3.4, sz), Vector3(0.85, 6.8, 0.90), "stone_foundation", 3.0, Color.WHITE, true, LAYER_SOLID)
			_box(g, "ChapelButtressCap_%.1f_%.1f" % [bx, sz], c + Vector3(bx, 6.95, sz), Vector3(0.98, 0.32, 1.02), "roof_slate_blue", 2.0, Color.WHITE, false, LAYER_SOLID)
	for sx: float in [-hw - 0.35, hw + 0.35]:
		for bz: float in [-4.2, 0.0, 4.2]:
			_box(g, "ChapelSideButt_%.1f_%.1f" % [sx, bz], c + Vector3(sx, 3.4, bz), Vector3(0.90, 6.8, 0.85), "stone_foundation", 3.0, Color.WHITE, true, LAYER_SOLID)

	_roof(g, "ChapelMainNaveRoof", c + Vector3(0.0, wall_h, 0.0), hw * 2.0 + 1.4, hd * 2.0 + 1.2, 4.4, 0.0, "roof_slate_blue", 2.0, Color.WHITE, true, false, "plaster_timber_cream")
	for dx: float in [-5.2, 5.2]:
		R27Props3D.add_3d_roof_dormer(g, _mats, "ChapelDormerS_%.1f" % dx, c + Vector3(dx, wall_h + 0.65, 4.6), 0.0, 1.08, "roof_slate_blue", "plaster_timber_cream")
		R27Props3D.add_3d_roof_dormer(g, _mats, "ChapelDormerN_%.1f" % dx, c + Vector3(dx, wall_h + 0.65, -4.6), 180.0, 1.08, "roof_slate_blue", "plaster_timber_cream")

	var bt_c := Vector3(c.x, c.y, c.z + 2.0)
	_box(g, "ChapelTowerShaft", bt_c + Vector3(0.0, 6.0, 0.0), Vector3(4.6, 12.0, 4.6), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "ChapelTowerBelfry", bt_c + Vector3(0.0, 11.2, 0.0), Vector3(4.2, 2.4, 4.2), "plaster_warm_ochre", 3.5, Color.WHITE, true, LAYER_SOLID)
	_panel(g, "ChapelTowerGlassS", bt_c + Vector3(0.0, 9.0, 2.34), Vector3(1.8, 2.4, 0.12), "stained_glass_chapel", 1.8, 2.4, Color.WHITE, 0.38, false, LAYER_SOLID)
	R27Props3D.add_3d_conical_turret(
		g, _mats, "ChapelTowerConicalSpire",
		bt_c + Vector3(0.0, 12.25, 0.0), Vector3(1.14, 1.32, 1.14), 22.5,
		"roof_slate_blue", Color(0.92, 0.96, 1.0)
	)

	_chapel_bell_pivot = Node3D.new()
	_chapel_bell_pivot.name = "ChapelSanctuaryBellPivot"
	_chapel_bell_pivot.position = bt_c + Vector3(0.0, 12.0, 2.15)
	g.add_child(_chapel_bell_pivot)
	_mats.mark_no_batch(_chapel_bell_pivot)
	_box(_chapel_bell_pivot, "SanctuaryBell", Vector3(0.0, -0.55, 0.0), Vector3(0.75, 0.85, 0.75), "wood_oak_furniture", 0.8, Color(1.32, 1.06, 0.50), false, LAYER_SOLID, false)

	for lx: float in [-6.5, -2.5, 2.5, 6.5]:
		var w_h := 3.6 if absf(lx) > 4.0 else 3.2
		_panel(g, "ChapelStainedS_%.1f" % lx, c + Vector3(lx, 3.5, hd + 0.06), Vector3(1.55, w_h, 0.14), "stained_glass_chapel", 1.55, w_h, Color.WHITE, 0.38, false, LAYER_SOLID)
	_panel(g, "ChapelRoseWindowS", c + Vector3(0.0, 5.8, hd + 0.10), Vector3(2.8, 2.8, 0.16), "stained_glass_chapel", 2.8, 2.8, Color(1.02, 0.99, 0.94), 0.40, false, LAYER_SOLID)

	for nx: float in [-6.4, 0.0, 6.4]:
		_panel(g, "ChapelStainedN_%.1f" % nx, c + Vector3(nx, 3.6, -hd - 0.06), Vector3(2.0, 4.0, 0.14), "stained_glass_chapel", 2.0, 4.0, Color.WHITE, 0.38, false, LAYER_SOLID)
	for sx: float in [-hw - 0.06, hw + 0.06]:
		for bz: float in [-2.2, 2.2]:
			_panel(g, "ChapelStainedSide_%.0f_%.1f" % [sx, bz], c + Vector3(sx, 3.6, bz), Vector3(0.14, 3.6, 1.65), "stained_glass_chapel", 1.65, 3.6, Color.WHITE, 0.38, false, LAYER_SOLID)

	var porch_pos := c + Vector3(0.0, 0.0, hd + 1.3)
	_box(g, "ChapelPorchFloor", porch_pos + Vector3(0.0, 0.12, 0.0), Vector3(5.6, 0.24, 2.8), "plaza_flagstone", 3.0, Color.WHITE, true, LAYER_WALKABLE)
	_stair(g, "ChapelPorchSteps", porch_pos + Vector3(0.0, 0.0, 1.65), porch_pos + Vector3(0.0, 0.24, 1.38), 4.6, 2, "plaza_flagstone", "stone_foundation", 3.0)
	_mats.add_arch_opening(g, "ChapelPorchArch", porch_pos + Vector3(0.0, 0.24, 1.1), 3.8, 3.8, 0.85, 0.0, "stone_foundation", "timber_beam_dark", 3.5, true)
	_roof(g, "ChapelPorchRoof", porch_pos + Vector3(0.0, 4.4, 0.0), 5.8, 3.2, 1.6, 0.0, "roof_terracotta", 1.8, Color.WHITE, false, false, "plaster_timber_cream")
	_panel(g, "ChapelMainDoors", c + Vector3(0.0, 1.85, hd + 0.06), Vector3(2.8, 3.3, 0.14), "door_oak_arched", 2.8, 3.3, Color.WHITE, 0.0, true, LAYER_SOLID)

	R27Props3D.add_3d_chapel_banner(g, _mats, "ChapelBannerL", porch_pos + Vector3(-2.45, 1.8, 1.45), 0.78, 1.85, 0.0, true)
	R27Props3D.add_3d_chapel_banner(g, _mats, "ChapelBannerR", porch_pos + Vector3(2.45, 1.8, 1.45), 0.78, 1.85, 0.0, true)
	_add_hanging_windbell(g, "ChapelPorchBell", porch_pos + Vector3(0.0, 3.85, 1.15), 0.9, 1.15)

	var chapel_glow := OmniLight3D.new()
	chapel_glow.name = "ChapelPorchWarmLight"
	chapel_glow.position = porch_pos + Vector3(0.0, 3.2, 0.4)
	chapel_glow.light_color = Color("#FFE0A4")
	chapel_glow.light_energy = 1.85
	chapel_glow.omni_range = 12.0
	chapel_glow.shadow_enabled = false
	chapel_glow.distance_fade_enabled = true
	chapel_glow.distance_fade_begin = 85.0
	chapel_glow.distance_fade_length = 28.0
	g.add_child(chapel_glow)
	_record_audit("bld_windbell_chapel", "building", c, Vector3(18.0, 14.5, 13.0), CHAPEL_Y, g)


# ---------------------------------------------------------------------------
# 3B. West Sanctuary Cloister & Cypress Garden (X in [-64, -12], Y = 34.0m)
# ---------------------------------------------------------------------------
func _build_west_cloister_and_cypress_garden() -> void:
	var g := _make_group("Tier3_WestSanctuaryCloister")
	var cy := CHAPEL_Y

	var col_z_front := -62.6
	var col_z_back := -67.2
	_box(g, "CloisterBackWall", Vector3(-36.0, cy + 2.1, col_z_back), Vector3(41.2, 4.2, 0.55), "stone_foundation", 4.0, Color(0.95, 0.93, 0.90), true, LAYER_SOLID)
	_box(g, "CloisterFloorInlay", Vector3(-36.0, cy + 0.012, -64.9), Vector3(40.8, 0.024, 4.6), "cobble_street", 3.5, Color(0.98, 0.95, 0.89), false, LAYER_WALKABLE)
	_box(g, "CloisterArchBeam", Vector3(-36.0, cy + 4.05, col_z_front), Vector3(41.2, 0.55, 0.55), "stone_foundation", 3.0, Color.WHITE, true, LAYER_SOLID)
	_roof(g, "CloisterSlateRoof", Vector3(-36.0, cy + 4.25, -64.9), 41.6, 5.4, 2.2, 0.0, "roof_slate_blue", 2.0, Color(0.92, 0.95, 1.0), true, false, "plaster_timber_cream")

	for ci in range(6):
		var px := -56.0 + float(ci) * 8.0
		_box(g, "CloisterPlinth_%d" % ci, Vector3(px, cy + 0.25, col_z_front), Vector3(0.76, 0.50, 0.76), "stone_foundation", 2.0)
		_mats.add_cylinder_pillar(g, "CloisterCol_%d" % ci, Vector3(px, cy + 0.50, col_z_front), 0.28, 3.4, "stone_foundation", 10, 2.5, Color(1.04, 1.02, 0.98), true, LAYER_SOLID)
		if ci < 5:
			var bay_x := px + 4.0
			_panel(g, "CloisterNicheGlass_%d" % ci, Vector3(bay_x, cy + 2.2, col_z_back + 0.30), Vector3(1.6, 2.4, 0.12), "stained_glass_chapel", 1.6, 2.4, Color.WHITE, 0.36, false, LAYER_SOLID)
			_add_hanging_windbell(g, "CloisterBell_%d" % ci, Vector3(bay_x, cy + 3.72, col_z_front), float(ci) * 0.85, 0.9)
			_box(g, "CloisterVaultBeam_%d" % ci, Vector3(bay_x, cy + 3.9, -64.9), Vector3(0.28, 0.30, 4.6), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)

	var mem := Vector3(-38.0, cy, -55.0)
	_mats.add_cylinder_pillar(g, "CloisterMemorialDisc", mem, 5.8, 0.026, "cobble_street", 16, 3.0, Color(1.02, 0.98, 0.92), false, LAYER_WALKABLE)
	_mats.add_cylinder_pillar(g, "CloisterShrinePlinth", mem, 1.65, 0.42, "stone_foundation", 8, 2.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "CloisterShrinePedestal", mem + Vector3(0.0, 0.42, 0.0), 1.15, 0.74, "stone_foundation", 8, 2.5, Color(1.02, 1.00, 0.96), true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "CloisterShrineColumn", mem + Vector3(0.0, 0.42, 0.0), 0.58, 3.2, "plaster_timber_cream", 8, 2.5, Color.WHITE, true, LAYER_SOLID)
	R27Props3D.add_3d_conical_turret(g, _mats, "CloisterShrineSpire", mem + Vector3(0.0, 3.55, 0.0), Vector3(0.45, 0.55, 0.45), 0.0, "roof_slate_blue", Color(0.92, 0.96, 1.0))
	_add_hanging_windbell(g, "CloisterMemorialBell", mem + Vector3(0.0, 3.35, 0.95), 0.3, 1.05)
	_record_audit("cloister_memorial_shrine", "landmark", mem, Vector3(3.3, 5.8, 3.3), cy, g)

	# Connecting gateway arch west toward West Monastery Wing (non-overlapping XZ)
	_add_windbell_festival_arch(g, "WestMonasteryGatewayArch", Vector3(-64.0, cy, -55.0), 6.2, 4.2, 90.0, 0.9)
	_box(g, "CloisterToMonasteryWalk", Vector3(-64.0, cy + 0.013, -55.0), Vector3(12.0, 0.026, 5.6), "cobble_street", 3.5, Color(1.02, 0.98, 0.92), false, LAYER_WALKABLE)

	var beds: Array[Vector3] = [
		Vector3(-50.0, cy, -52.2), Vector3(-50.0, cy, -58.2),
		Vector3(-26.0, cy, -52.2), Vector3(-26.0, cy, -58.2),
		Vector3(-55.5, cy, -62.0), Vector3(-18.5, cy, -50.5),
	]
	for bi in range(beds.size()):
		var bp := beds[bi]
		_box(g, "CloisterHerbBed_%d" % bi, bp + Vector3(0.0, 0.24, 0.0), Vector3(2.4, 0.48, 1.15), "stone_foundation", 2.0)
		_box(g, "CloisterHerbTurf_%d" % bi, bp + Vector3(0.0, 0.49, 0.0), Vector3(2.1, 0.04, 0.90), "grass_terrace_wheat", 1.5, Color(0.95, 1.03, 0.88), false, LAYER_SOLID)
		R28Trees.add_3d_shrub_flowers(g, _mats, "CloisterRoses_%d" % bi, bp + Vector3(-0.45, 0.51, 0.0), 0.90, Color(1.03, 0.96, 0.96))
		R28Trees.add_3d_shrub_flowers(g, _mats, "CloisterHerbs_%d" % bi, bp + Vector3(0.48, 0.51, 0.0), 0.84, Color(0.96, 1.02, 0.95))
		_record_audit("cloister_herb_bed_%d" % bi, "prop", bp, Vector3(2.4, 1.3, 1.15), cy, g)

	for bpos: Array in [
		[Vector3(-48.5, cy, -46.0), 0.0],
		[Vector3(-33.5, cy, -46.0), 0.0],
		[Vector3(-23.0, cy, -46.0), 0.0],
	]:
		_add_bench(g, "CloisterBench_%.0f_%.0f" % [(bpos[0] as Vector3).x, (bpos[0] as Vector3).z], bpos[0] as Vector3, float(bpos[1]), 2.0)

	# Lanterns placed >= 3.5m clear of all cypress trees
	for lp: Vector3 in [
		Vector3(-56.5, cy, -46.2), Vector3(-46.0, cy, -46.2),
		Vector3(-35.8, cy, -46.2), Vector3(-24.0, cy, -46.2),
		Vector3(-56.0, cy, -60.5), Vector3(-38.0, cy, -61.0), Vector3(-18.5, cy, -61.0),
	]:
		_add_stone_lantern(g, "CloisterLamp_%.0f_%.0f" % [lp.x, lp.z], lp, 1.45, 10.0, lp.x * 0.15)

	# Cypress grove (>= 3.4m away from all CloisterLamp_* positions)
	var cypress_specs := [
		["CloisterCypress_NW1", Vector3(-60.8, cy, -70.6), 1.24,  18.0, Color(0.96, 1.01, 0.95)],
		["CloisterCypress_NW2", Vector3(-58.0, cy, -69.2), 1.06, -34.0, Color(0.98, 1.02, 0.94)],
		["CloisterCypress_W1",  Vector3(-61.2, cy, -62.5), 1.14,  45.0, Color(0.95, 1.00, 0.96)],
		["CloisterCypress_SW",  Vector3(-61.5, cy, -46.2), 1.02,  60.0, Color(1.00, 1.03, 0.95)],
		["CloisterCypress_NE",  Vector3(-11.4, cy, -62.2), 1.02, -16.0, Color(0.97, 1.01, 0.94)],
	]
	for cs in cypress_specs:
		var ca := cs as Array
		var sc := float(ca[2])
		var pos_v := ca[1] as Vector3
		var pnode := R28Trees.add_3d_cypress(g, _mats, str(ca[0]), pos_v, sc, float(ca[3]), ca[4] as Color)
		_record_audit(str(ca[0]), "tree", pos_v, Vector3(3.4 * sc, 8.2 * sc, 3.4 * sc), pos_v.y, pnode)


# ---------------------------------------------------------------------------
# 3B-2. NEW West Sanctuary Monastery Wing & Bell-Garden (X in [-112, -64], Y = 34.0m)
# ---------------------------------------------------------------------------
func _build_west_monastery_and_bell_garden() -> void:
	var g := _make_group("Tier3_WestMonasteryAndBellGarden")
	var cy := CHAPEL_Y
	var mp := WEST_MONASTERY_POS  # (-88.0, 34.0, -68.0)

	# 1. Monastery Sanctuary Hall (18m x 12m, centered Z=-68 so Z in [-74, -62], leaves Z=-55 promenade clear!)
	var hw := 9.0
	var hd := 6.0
	_box(g, "MonasteryPlinth", mp + Vector3(0.0, 0.45, 0.0), Vector3(18.8, 0.90, 12.8), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "MonasteryBody", mp + Vector3(0.0, 3.5, 0.0), Vector3(hw * 2.0, 5.4, hd * 2.0), "plaster_timber_cream", 4.0, Color(0.98, 0.96, 0.92), true, LAYER_SOLID)
	_roof(g, "MonasteryMainRoof", mp + Vector3(0.0, 6.1, 0.0), hw * 2.0 + 1.4, hd * 2.0 + 1.4, 3.8, 0.0, "roof_slate_blue", 2.0, Color(0.92, 0.95, 1.0), true, false, "plaster_timber_cream")

	# Bell-Gable Turret crowning the Monastery center
	_box(g, "MonasteryBellTower", mp + Vector3(0.0, 8.2, 2.5), Vector3(3.6, 5.0, 3.6), "stone_foundation", 3.5, Color.WHITE, true, LAYER_SOLID)
	R27Props3D.add_3d_conical_turret(g, _mats, "MonasteryBellSpire", mp + Vector3(0.0, 10.65, 2.5), Vector3(0.92, 1.05, 0.92), 22.5, "roof_slate_blue", Color(0.92, 0.96, 1.0))
	_add_hanging_windbell(g, "MonasteryTowerBell", mp + Vector3(0.0, 10.35, 4.1), 1.6, 1.15)

	for sx: float in [-5.8, 0.0, 5.8]:
		var z_off := hd + (0.09 if absf(sx) < 0.1 else 0.06)
		_panel(g, "MonasteryGlassS_%.1f" % sx, mp + Vector3(sx, 3.2, z_off), Vector3(1.6, 2.8, 0.14), "stained_glass_chapel", 1.6, 2.8, Color.WHITE, 0.38, false, LAYER_SOLID)
		_panel(g, "MonasteryGlassN_%.1f" % sx, mp + Vector3(sx, 3.2, -hd - 0.06), Vector3(1.6, 2.8, 0.14), "stained_glass_chapel", 1.6, 2.8, Color.WHITE, 0.35, false, LAYER_SOLID)

	var m_porch := mp + Vector3(0.0, 0.0, hd + 1.4)
	_box(g, "MonasteryPorchDeck", m_porch + Vector3(0.0, 0.12, 0.0), Vector3(5.4, 0.24, 2.6), "plaza_flagstone", 3.0, Color.WHITE, true, LAYER_WALKABLE)
	_panel(g, "MonasteryDoor", mp + Vector3(0.0, 1.8, hd + 0.06), Vector3(2.5, 3.1, 0.14), "door_oak_arched", 2.5, 3.1, Color.WHITE, 0.0, true, LAYER_SOLID)
	_roof(g, "MonasteryPorchRoof", m_porch + Vector3(0.0, 4.1, 0.0), 5.6, 3.0, 1.4, 0.0, "roof_terracotta", 1.8, Color.WHITE, false, false, "plaster_timber_cream")
	_record_audit("bld_west_monastery", "building", mp, Vector3(18.8, 12.5, 13.0), cy, g)

	# 2. Bell-Garden Promenades (strictly non-overlapping XZ segments, +0.026m above deck)
	_box(g, "MonasteryMainWalk_E", Vector3(-75.0, cy + 0.013, -55.0), Vector3(10.0, 0.026, 4.8), "cobble_street", 3.5, Color(1.02, 0.98, 0.92), false, LAYER_WALKABLE)
	_box(g, "MonasteryMainWalk_W", Vector3(-100.5, cy + 0.013, -55.0), Vector3(9.0, 0.026, 4.8), "cobble_street", 3.5, Color(1.02, 0.98, 0.92), false, LAYER_WALKABLE)
	_box(g, "MonasteryForecourtPlaza", Vector3(-88.0, cy + 0.013, -52.0), Vector3(16.0, 0.026, 12.0), "cobble_street", 3.8, Color(1.0, 0.97, 0.90), false, LAYER_WALKABLE)

	for ri in range(2):
		var rx := -94.0 if ri == 0 else -82.0
		var rpos := Vector3(rx, cy, -47.5)
		_box(g, "BellRackPostL_%d" % ri, rpos + Vector3(-1.8, 1.5, 0.0), Vector3(0.24, 3.0, 0.24), "timber_beam_dark", 2.0, Color.WHITE, true, LAYER_SOLID)
		_box(g, "BellRackPostR_%d" % ri, rpos + Vector3( 1.8, 1.5, 0.0), Vector3(0.24, 3.0, 0.24), "timber_beam_dark", 2.0, Color.WHITE, true, LAYER_SOLID)
		_box(g, "BellRackBeam_%d" % ri, rpos + Vector3(0.0, 2.9, 0.0), Vector3(4.2, 0.24, 0.28), "timber_beam_dark", 2.0)
		_roof(g, "BellRackRoof_%d" % ri, rpos + Vector3(0.0, 3.05, 0.0), 4.4, 1.4, 0.7, 0.0, "roof_slate_blue", 1.8, Color.WHITE, true, false, "plaster_timber_cream")
		for bi in range(3):
			_add_hanging_windbell(g, "MonasteryGardenBell_%d_%d" % [ri, bi], rpos + Vector3(-1.1 + float(bi) * 1.1, 2.75, 0.0), float(ri * 3 + bi) * 0.7, 0.85)
		_record_audit("monastery_bell_rack_%d" % ri, "prop", rpos, Vector3(4.2, 3.4, 1.4), cy, g)

	_add_curbed_wildflower_bed(g, "MonasteryRockGardenW", Vector3(-103.5, cy, -50.5), Vector2(6.5, 5.2), 11, true)
	_add_curbed_wildflower_bed(g, "MonasteryRockGardenE", Vector3(-73.5, cy, -49.5), Vector2(5.8, 4.4), 12, true)
	_add_curbed_wildflower_bed(g, "MonasteryHerbGardenN", Vector3(-103.0, cy, -69.5), Vector2(6.0, 5.5), 13, true)

	for bpos: Array in [
		[Vector3(-99.5, cy, -56.0), 0.0],
		[Vector3(-88.0, cy, -44.8), 0.0],
		[Vector3(-76.5, cy, -58.5), 0.0],
	]:
		_add_bench(g, "MonasteryBench_%.0f_%.0f" % [(bpos[0] as Vector3).x, (bpos[0] as Vector3).z], bpos[0] as Vector3, float(bpos[1]), 2.0)

	# Lanterns strictly >= 3.5m away from all trees
	for lp: Vector3 in [
		Vector3(-96.0, cy, -58.5), Vector3(-80.0, cy, -58.5),
		Vector3(-99.0, cy, -45.5), Vector3(-76.0, cy, -45.5),
		Vector3(-68.0, cy, -52.0),
	]:
		_add_stone_lantern(g, "MonasteryLamp_%.0f_%.0f" % [lp.x, lp.z], lp, 1.50, 10.0, lp.x * 0.18)

	var m_trees := [
		["MonasteryCypress_NW", Vector3(-107.0, cy, -78.0), 1.20,  22.0, "cypress", Color(0.96, 1.01, 0.95)],
		["MonasteryPine_W1",    Vector3(-108.5, cy, -62.0), 1.12, -18.0, "cluster", Color(0.99, 1.03, 0.94)],
		["MonasteryCypress_SW", Vector3(-108.0, cy, -46.5), 1.08,  40.0, "cypress", Color(0.95, 1.00, 0.94)],
		["MonasteryPine_NE",    Vector3( -71.0, cy, -76.5), 1.15, -35.0, "tall",    Color(1.01, 1.02, 0.93)],
	]
	for mt in m_trees:
		var ma := mt as Array
		var pos_v := ma[1] as Vector3
		var sc := float(ma[2])
		var kind := str(ma[4])
		var tint := ma[5] as Color
		var pnode: Node3D
		if kind == "cypress":
			pnode = R28Trees.add_3d_cypress(g, _mats, str(ma[0]), pos_v, sc, float(ma[3]), tint)
		elif kind == "cluster":
			pnode = R28Trees.add_3d_pine_cluster(g, _mats, str(ma[0]), pos_v, sc, float(ma[3]), tint)
		else:
			pnode = R28Trees.add_3d_pine_tall(g, _mats, str(ma[0]), pos_v, sc, float(ma[3]), tint)
		_record_audit(str(ma[0]), "tree", pos_v, Vector3(3.4 * sc, 8.2 * sc, 3.4 * sc), cy, pnode)


# ---------------------------------------------------------------------------
# 3C. East Chapel Ceremonial Lawn & Gazebo (X in [+38, +72], Y = 34.0m)
# ---------------------------------------------------------------------------
func _build_east_ceremonial_lawn_and_gazebo() -> void:
	var g := _make_group("Tier3_EastCeremonialLawnAndGazebo")
	var cy := CHAPEL_Y

	# Framed Ceremonial Lawn (+0.024m above deck) & Walkways (+0.050m above deck, +0.026m above grass!)
	_box(g, "EastCeremonialGrassA", Vector3(55.0, cy + 0.012, -56.0), Vector3(29.0, 0.024, 19.5), "grass_terrace_wheat", 5.0, Color(0.95, 1.03, 0.88), false, LAYER_WALKABLE)
	_box(g, "EastCeremonialGrassNE", Vector3(64.0, cy + 0.012, -68.8), Vector3(13.0, 0.024, 4.8), "grass_terrace_wheat", 5.0, Color(0.95, 1.03, 0.88), false, LAYER_WALKABLE)
	_box(g, "EastLawnCurbS_W", Vector3(46.3, cy + 0.10, -46.2), Vector3(12.0, 0.20, 0.30), "curb_stone", 2.5, Color.WHITE, true, LAYER_SOLID)
	_box(g, "EastLawnCurbS_E", Vector3(62.7, cy + 0.10, -46.2), Vector3(14.0, 0.20, 0.30), "curb_stone", 2.5, Color.WHITE, true, LAYER_SOLID)
	_box(g, "EastLawnCurbN", Vector3(55.0, cy + 0.10, -65.8), Vector3(29.4, 0.20, 0.30), "curb_stone", 2.5, Color.WHITE, true, LAYER_SOLID)

	_box(g, "EastWalkwayMain", Vector3(43.75, cy + 0.025, -56.0), Vector3(11.5, 0.050, 3.8), "cobble_street", 3.5, Color(1.02, 0.98, 0.92), false, LAYER_WALKABLE)
	_box(g, "EastWalkwayOverlook", Vector3(65.25, cy + 0.025, -56.0), Vector3(13.5, 0.050, 4.4), "cobble_street", 3.5, Color(1.02, 0.98, 0.92), false, LAYER_WALKABLE)
	_box(g, "EastWalkwaySouth", Vector3(54.0, cy + 0.025, -48.65), Vector3(3.4, 0.050, 5.7), "cobble_street", 3.5, Color(1.02, 0.98, 0.92), false, LAYER_WALKABLE)

	_add_windbell_festival_arch(g, "EastLawnEntryArch", Vector3(39.0, cy, -56.0), 4.4, 3.6, 90.0, 0.7)
	_add_windbell_festival_arch(g, "EastChimeGatewayArch", Vector3(72.0, cy, -56.0), 6.2, 4.2, 90.0, 1.5)

	var gz := EAST_GAZEBO_POS
	_mats.add_cylinder_pillar(g, "GazeboBasePlinth", gz, 4.5, 0.22, "plaza_flagstone", 8, 3.0, Color(1.04, 1.01, 0.96), true, LAYER_WALKABLE)
	_mats.add_cylinder_pillar(g, "GazeboInnerMedallion", gz + Vector3(0.0, 0.22, 0.0), 2.8, 0.026, "cobble_street", 8, 2.5, Color(1.08, 1.04, 0.96), false, LAYER_WALKABLE)
	_mats.add_cylinder_pillar(g, "GazeboCenterPedestal", gz + Vector3(0.0, 0.22, 0.0), 0.65, 1.12, "stone_foundation", 8, 2.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "GazeboCenterCap", gz + Vector3(0.0, 1.34, 0.0), 0.78, 0.14, "wood_oak_furniture", 8, 1.5, Color(1.26, 1.02, 0.54), false, LAYER_SOLID)
	var col_r := 3.75
	for gi in range(8):
		var ang := (float(gi) + 0.5) * TAU / 8.0
		var cp := gz + Vector3(cos(ang) * col_r, 0.22, sin(ang) * col_r)
		_box(g, "GazeboColBase_%d" % gi, cp + Vector3(0.0, 0.22, 0.0), Vector3(0.56, 0.44, 0.56), "stone_foundation", 2.0, Color.WHITE, true, LAYER_SOLID)
		_mats.add_cylinder_pillar(g, "GazeboCol_%d" % gi, cp + Vector3(0.0, 0.44, 0.0), 0.22, 3.45, "stone_foundation", 8, 2.0, Color(1.04, 1.02, 0.98), true, LAYER_SOLID)
		var next_ang := (float(gi + 1) + 0.5) * TAU / 8.0
		var np := gz + Vector3(cos(next_ang) * col_r, 0.22, sin(next_ang) * col_r)
		var mid := (cp + np) * 0.5
		var seg_l := cp.distance_to(np) + 0.2
		var seg_yaw := rad_to_deg(atan2(-(np.z - cp.z), np.x - cp.x))
		_add_xform_box(g, "GazeboRingBeam_%d" % gi, mid + Vector3(0.0, 3.95, 0.0), Vector3(0.0, seg_yaw, 0.0), Vector3(seg_l, 0.34, 0.40), "timber_beam_dark", 2.5)
		# Keep East (7), South (1), and West (3) entryways completely open; close N/NE/NW/SE/SW bays with solid stone parapets
		if gi in [0, 2, 4, 5, 6]:
			var bay_len := maxf(0.4, cp.distance_to(np) - 0.56)
			_add_xform_box(g, "GazeboParapet_%d" % gi, mid + Vector3(0.0, 0.46, 0.0), Vector3(0.0, seg_yaw, 0.0), Vector3(bay_len, 0.92, 0.30), "stone_foundation", 2.5, Color(1.02, 1.00, 0.96), false, true, LAYER_SOLID)
			_add_xform_box(g, "GazeboParapetCap_%d" % gi, mid + Vector3(0.0, 0.96, 0.0), Vector3(0.0, seg_yaw, 0.0), Vector3(bay_len + 0.08, 0.10, 0.36), "plaza_flagstone", 2.0, Color(1.04, 1.02, 0.98), false, true, LAYER_SOLID)
	R27Props3D.add_3d_conical_turret(g, _mats, "GazeboSlateConicalRoof", gz + Vector3(0.0, 4.05, 0.0), Vector3(1.88, 1.08, 1.88), 22.5, "roof_slate_blue", Color(0.92, 0.96, 1.02))
	_add_hanging_windbell(g, "GazeboCentralBell", gz + Vector3(0.0, 3.85, 0.0), 1.4, 1.15)
	var gz_light := OmniLight3D.new()
	gz_light.name = "GazeboWarmLight"
	gz_light.position = gz + Vector3(0.0, 3.4, 0.0)
	gz_light.light_color = Color("#FFE2A8")
	gz_light.light_energy = 1.65
	gz_light.omni_range = 11.0
	gz_light.shadow_enabled = false
	gz_light.distance_fade_enabled = true
	gz_light.distance_fade_begin = 85.0
	gz_light.distance_fade_length = 28.0
	g.add_child(gz_light)
	_record_audit("landmark_east_gazebo", "building", gz, Vector3(9.0, 8.6, 9.0), cy, g)

	for bp: Array in [
		[Vector3(46.0, cy, -45.6), 0.0],
		[Vector3(62.0, cy, -45.6), 0.0],
	]:
		_add_bench(g, "EastLawnBench_%.0f_%.0f" % [(bp[0] as Vector3).x, (bp[0] as Vector3).z], bp[0] as Vector3, float(bp[1]), 2.0)

	for fp: Vector3 in [
		Vector3(44.0, cy, -61.5), Vector3(44.0, cy, -50.5),
		Vector3(63.5, cy, -61.5), Vector3(63.5, cy, -50.5),
	]:
		_box(g, "EastFlowerBed_%.0f_%.0f" % [fp.x, fp.z], fp + Vector3(0.0, 0.22, 0.0), Vector3(1.8, 0.44, 1.0), "stone_foundation", 2.0)
		R28Trees.add_3d_shrub_flowers(g, _mats, "EastRoses_%.0f_%.0f" % [fp.x, fp.z], fp + Vector3(0.0, 0.44, 0.0), 1.12, Color(1.04, 0.96, 0.95))
		_record_audit("east_flower_bed_%.0f_%.0f" % [fp.x, fp.z], "prop", fp, Vector3(1.8, 1.2, 1.0), cy, g)

	# Lanterns strictly >= 3.5m away from all trees
	for lp: Vector3 in [
		Vector3(41.5, cy, -53.2), Vector3(41.5, cy, -58.8),
		Vector3(62.0, cy, -45.6), Vector3(67.5, cy, -64.5),
		Vector3(51.5, cy, -45.6),
	]:
		_add_stone_lantern(g, "EastLawnLamp_%.0f_%.0f" % [lp.x, lp.z], lp, 1.45, 10.0, lp.z * 0.2)

	var east_trees := [
		["EastLawnPine_NE1", Vector3(68.0, cy, -69.5), 1.12,  22.0, "tall",    Color(0.96, 1.01, 0.94)],
		["EastLawnPine_NE2", Vector3(59.0, cy, -69.5), 1.02, -40.0, "cluster", Color(0.98, 1.02, 0.95)],
		["EastLawnOak_SE",   Vector3(67.8, cy, -47.5), 1.04,  15.0, "oak",     Color(1.02, 1.00, 0.94)],
		["EastLawnPine_S",   Vector3(44.5, cy, -47.2), 0.96, -24.0, "cluster", Color(0.95, 1.00, 0.96)],
	]
	for et in east_trees:
		var ea := et as Array
		var pos_v := ea[1] as Vector3
		var sc := float(ea[2])
		var kind := str(ea[4])
		var tint := ea[5] as Color
		var tnode: Node3D = null
		if kind == "oak":
			tnode = R28Trees.add_3d_oak_organic(g, _mats, str(ea[0]), pos_v, sc, float(ea[3]), tint)
		elif kind == "cluster":
			tnode = R28Trees.add_3d_pine_cluster(g, _mats, str(ea[0]), pos_v, sc, float(ea[3]), tint)
		else:
			tnode = R28Trees.add_3d_pine_tall(g, _mats, str(ea[0]), pos_v, sc, float(ea[3]), tint)
		_record_audit(str(ea[0]), "tree", pos_v, Vector3(3.6 * sc, 7.6 * sc, 3.6 * sc), pos_v.y, tnode)


# ---------------------------------------------------------------------------
# 3C-2. NEW East Chime Pavilion Park & Circular Reflecting Pool (X in [72, 116], Y = 34.0m)
# ---------------------------------------------------------------------------
func _build_east_chime_pavilion_park() -> void:
	var g := _make_group("Tier3_EastChimePavilionPark")
	var cy := CHAPEL_Y
	var pc := EAST_CHIME_POOL_POS  # (94.0, 34.0, -60.0)

	# Approaches (+0.050m, clear of basin) & Unified Cross-Pool Stone Bridges (fully walkable across pool!)
	_box(g, "EastChimeApproachW", Vector3(79.5, cy + 0.025, -57.9), Vector3(15.0, 0.050, 7.4), "cobble_street", 3.5, Color(1.02, 0.98, 0.92), false, LAYER_WALKABLE)
	var bridge_rects: Array[Rect2] = [
		Rect2(pc.x - 7.0, pc.z - 1.6, 5.4, 3.2),
		Rect2(pc.x + 1.6, pc.z - 1.6, 5.4, 3.2),
		Rect2(pc.x - 1.6, pc.z - 7.0, 3.2, 14.0),
	]
	_add_unified_rect_deck(g, "EastChimeCrossBridge", bridge_rects, cy - 0.01, cy + 0.21, "plaza_flagstone", 3.0, Color.WHITE, true, LAYER_WALKABLE)
	_mats.add_cylinder_pillar(g, "EastChimeCenterIsland", pc, 3.4, 0.24, "plaza_flagstone", 12, 3.0, Color(1.04, 1.01, 0.96), true, LAYER_WALKABLE)

	# Circular Stone-Coping Reflecting Pool (shallow luminous emerald water inlay)
	_mats.add_cylinder_pillar(g, "EastChimePoolBasinBed", pc + Vector3(0.0, 0.01, 0.0), 6.2, 0.02, "water_stone_moss", 24, 3.5, Color(0.45, 0.56, 0.52), false, LAYER_SOLID)
	var water_mi := MeshInstance3D.new()
	water_mi.name = "EastChimeReflectingWater"
	var water_cm := CylinderMesh.new()
	water_cm.top_radius = 6.05
	water_cm.bottom_radius = 6.05
	water_cm.height = 0.04
	water_cm.radial_segments = 24
	water_mi.mesh = water_cm
	water_mi.position = pc + Vector3(0.0, 0.07, 0.0)
	var wmat := _mats.get_emerald_water_mat(false, Vector2(0.0, 0.4), 18.0, 0.0, 0.94)
	_water_mats.append(wmat)
	water_mi.material_override = wmat
	water_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	g.add_child(water_mi)
	_mats.mark_no_batch(water_mi)

	# 4 Cleanly Mitered Disjoint Quadrant Pool Curbs (16°..74° etc., zero corner Z-fighting, solid colliders, open bridges!)
	var quad_defs := [
		["SE", 16.0, 74.0],
		["SW", 106.0, 164.0],
		["NW", 196.0, 254.0],
		["NE", 286.0, 344.0],
	]
	var r_in := 6.04
	var r_out := 6.48
	var curb_h := 0.34
	var safe_t := 2.0
	for qd in quad_defs:
		var qa := qd as Array
		var qtag := str(qa[0])
		var a_start := deg_to_rad(float(qa[1]))
		var a_end := deg_to_rad(float(qa[2]))
		var n_sub := 4
		var st_c := SurfaceTool.new()
		st_c.begin(Mesh.PRIMITIVE_TRIANGLES)
		var sb_c := StaticBody3D.new()
		sb_c.name = "ChimePoolCurb_%s_Col" % qtag
		sb_c.collision_layer = LAYER_SOLID
		sb_c.collision_mask = 0
		for si in range(n_sub):
			var t0 := float(si) / float(n_sub)
			var t1 := float(si + 1) / float(n_sub)
			var ang0 := lerpf(a_start, a_end, t0)
			var ang1 := lerpf(a_start, a_end, t1)
			var p0_in := Vector2(pc.x + cos(ang0) * r_in, pc.z + sin(ang0) * r_in)
			var p0_out := Vector2(pc.x + cos(ang0) * r_out, pc.z + sin(ang0) * r_out)
			var p1_out := Vector2(pc.x + cos(ang1) * r_out, pc.z + sin(ang1) * r_out)
			var p1_in := Vector2(pc.x + cos(ang1) * r_in, pc.z + sin(ang1) * r_in)
			var u0 := float(si) * 0.8
			var u1 := float(si + 1) * 0.8
			_emit_quad_st(
				st_c,
				Vector3(p0_in.x, cy + curb_h, p0_in.y), Vector3(p0_out.x, cy + curb_h, p0_out.y),
				Vector3(p1_out.x, cy + curb_h, p1_out.y), Vector3(p1_in.x, cy + curb_h, p1_in.y),
				Vector3.UP, Vector2(u0, 0.0), Vector2(u0, 0.25), Vector2(u1, 0.25), Vector2(u1, 0.0)
			)
			_emit_quad_st(
				st_c,
				Vector3(p0_in.x, cy, p0_in.y), Vector3(p1_in.x, cy, p1_in.y),
				Vector3(p1_out.x, cy, p1_out.y), Vector3(p0_out.x, cy, p0_out.y),
				Vector3.DOWN, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 0.25), Vector2(u0, 0.25)
			)
			_emit_wall_seg(st_c, p0_out.x, p0_out.y, p1_out.x, p1_out.y, cy, cy + curb_h, safe_t)
			_emit_wall_seg(st_c, p1_in.x, p1_in.y, p0_in.x, p0_in.y, cy, cy + curb_h, safe_t)
			if si == 0:
				_emit_wall_seg(st_c, p0_in.x, p0_in.y, p0_out.x, p0_out.y, cy, cy + curb_h, safe_t)
			if si == n_sub - 1:
				_emit_wall_seg(st_c, p1_out.x, p1_out.y, p1_in.x, p1_in.y, cy, cy + curb_h, safe_t)
			var cs := CollisionShape3D.new()
			cs.name = "CurbSeg_%d" % si
			var csh := ConvexPolygonShape3D.new()
			csh.points = PackedVector3Array([
				Vector3(p0_in.x, cy, p0_in.y), Vector3(p0_out.x, cy, p0_out.y),
				Vector3(p1_out.x, cy, p1_out.y), Vector3(p1_in.x, cy, p1_in.y),
				Vector3(p0_in.x, cy + curb_h, p0_in.y), Vector3(p0_out.x, cy + curb_h, p0_out.y),
				Vector3(p1_out.x, cy + curb_h, p1_out.y), Vector3(p1_in.x, cy + curb_h, p1_in.y),
			])
			cs.shape = csh
			sb_c.add_child(cs)
		st_c.generate_tangents()
		var cm := st_c.commit()
		if cm != null and cm.get_surface_count() > 0:
			cm.surface_set_material(0, _mats.get_world_mat("stone_foundation", Vector2.ONE, Color.WHITE, false, false))
		var cmi := MeshInstance3D.new()
		cmi.name = "ChimePoolCurb_%s" % qtag
		cmi.mesh = cm
		cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		cmi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		g.add_child(cmi)
		_mats._register_mesh_for_batch(cmi, true)
		cmi.add_child(sb_c)
		_mats._register_collider_for_batch(sb_c, true)

	# Bronze Chime Belfry Pavilion rising cleanly from the central pool island
	_mats.add_cylinder_pillar(g, "ChimeCenterPedestal", pc + Vector3(0.0, 0.24, 0.0), 0.65, 1.12, "stone_foundation", 8, 2.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "ChimeCenterCap", pc + Vector3(0.0, 1.36, 0.0), 0.78, 0.14, "wood_oak_furniture", 8, 1.5, Color(1.26, 1.02, 0.54), false, LAYER_SOLID)
	var col_r := 2.75
	for gi in range(8):
		var ang := (float(gi) + 0.5) * TAU / 8.0
		var cp := pc + Vector3(cos(ang) * col_r, 0.24, sin(ang) * col_r)
		_box(g, "ChimeColPlinth_%d" % gi, cp + Vector3(0.0, 0.20, 0.0), Vector3(0.46, 0.40, 0.46), "stone_foundation", 2.0, Color.WHITE, true, LAYER_SOLID)
		_mats.add_cylinder_pillar(g, "ChimeCol_%d" % gi, cp + Vector3(0.0, 0.40, 0.0), 0.18, 3.8, "timber_beam_dark", 8, 2.0, Color.WHITE, true, LAYER_SOLID)
		var next_ang := (float(gi + 1) + 0.5) * TAU / 8.0
		var np := pc + Vector3(cos(next_ang) * col_r, 0.24, sin(next_ang) * col_r)
		var mid := (cp + np) * 0.5
		var seg_l := cp.distance_to(np) + 0.18
		var seg_yaw := rad_to_deg(atan2(-(np.z - cp.z), np.x - cp.x))
		_add_xform_box(g, "ChimeRingBeam_%d" % gi, mid + Vector3(0.0, 4.25, 0.0), Vector3(0.0, seg_yaw, 0.0), Vector3(seg_l, 0.30, 0.34), "timber_beam_dark", 2.5)
		# Keep all 4 cardinal bridge entrances (E=7, S=1, W=3, N=5) clear; add solid stone railings on diagonal bays
		if gi in [0, 2, 4, 6]:
			var bay_len := maxf(0.4, cp.distance_to(np) - 0.48)
			_add_xform_box(g, "ChimeParapet_%d" % gi, mid + Vector3(0.0, 0.45, 0.0), Vector3(0.0, seg_yaw, 0.0), Vector3(bay_len, 0.90, 0.28), "stone_foundation", 2.5, Color(1.02, 1.00, 0.96), false, true, LAYER_SOLID)
			_add_xform_box(g, "ChimeParapetCap_%d" % gi, mid + Vector3(0.0, 0.94, 0.0), Vector3(0.0, seg_yaw, 0.0), Vector3(bay_len + 0.06, 0.10, 0.34), "plaza_flagstone", 2.0, Color(1.04, 1.02, 0.98), false, true, LAYER_SOLID)
	R27Props3D.add_3d_conical_turret(g, _mats, "EastChimePavilionRoof", pc + Vector3(0.0, 4.35, 0.0), Vector3(1.48, 1.05, 1.48), 22.5, "roof_slate_blue", Color(0.92, 0.96, 1.0))
	for bi in range(4):
		var ba := float(bi) * TAU / 4.0 + 0.4
		_add_hanging_windbell(g, "ChimePavilionBell_%d" % bi, pc + Vector3(cos(ba) * 1.4, 4.10, sin(ba) * 1.4), float(bi) * 0.9, 1.05)

	var chime_ol := OmniLight3D.new()
	chime_ol.name = "EastChimeWarmLight"
	chime_ol.position = pc + Vector3(0.0, 3.6, 0.0)
	chime_ol.light_color = Color("#FFE29E")
	chime_ol.light_energy = 1.80
	chime_ol.omni_range = 12.0
	chime_ol.shadow_enabled = false
	chime_ol.distance_fade_enabled = true
	chime_ol.distance_fade_begin = 85.0
	chime_ol.distance_fade_length = 28.0
	g.add_child(chime_ol)
	_record_audit("landmark_east_chime_pavilion", "building", pc, Vector3(13.0, 8.8, 13.0), cy, g)

	# Perimeter Flower Rockeries, Benches, Lanterns & Overlook Trees
	_add_curbed_wildflower_bed(g, "ChimeGardenNW", Vector3(80.5, cy, -70.5), Vector2(6.5, 4.8), 21, true)
	_add_curbed_wildflower_bed(g, "ChimeGardenSW", Vector3(80.5, cy, -47.5), Vector2(6.5, 4.6), 22, true)
	_add_curbed_wildflower_bed(g, "ChimeGardenNE", Vector3(107.5, cy, -70.5), Vector2(6.2, 4.8), 23, true)
	_add_curbed_wildflower_bed(g, "ChimeGardenSE", Vector3(107.5, cy, -47.5), Vector2(6.2, 4.6), 24, true)

	for bp: Array in [
		[Vector3(88.0, cy, -44.2), 0.0],
		[Vector3(100.0, cy, -44.2), 0.0],
		[Vector3(112.5, cy, -60.0), 90.0],
	]:
		_add_bench(g, "EastChimeBench_%.0f_%.0f" % [(bp[0] as Vector3).x, (bp[0] as Vector3).z], bp[0] as Vector3, float(bp[1]), 2.0)

	# Lanterns strictly >= 3.5m clear of all trees & clear of West Bridge approach
	for lp: Vector3 in [
		Vector3(77.0, cy, -53.4), Vector3(77.0, cy, -62.4),
		Vector3(94.0, cy, -45.2), Vector3(94.0, cy, -74.5),
		Vector3(106.5, cy, -55.0),
	]:
		_add_stone_lantern(g, "EastChimeLamp_%.0f_%.0f" % [lp.x, lp.z], lp, 1.50, 10.5, lp.z * 0.25)

	var chime_trees := [
		["ChimePine_NE", Vector3(112.0, cy, -74.0), 1.15,  18.0, "tall",    Color(0.97, 1.02, 0.94)],
		["ChimeOak_SE",  Vector3(111.5, cy, -46.0), 1.05, -28.0, "oak",     Color(1.03, 1.01, 0.94)],
		["ChimePine_NW", Vector3( 75.5, cy, -74.0), 1.08,  36.0, "cluster", Color(0.96, 1.00, 0.95)],
	]
	for ct in chime_trees:
		var ca := ct as Array
		var pos_v := ca[1] as Vector3
		var sc := float(ca[2])
		var k := str(ca[4])
		var tint := ca[5] as Color
		var tn: Node3D = null
		if k == "oak":
			tn = R28Trees.add_3d_oak_organic(g, _mats, str(ca[0]), pos_v, sc, float(ca[3]), tint)
		elif k == "cluster":
			tn = R28Trees.add_3d_pine_cluster(g, _mats, str(ca[0]), pos_v, sc, float(ca[3]), tint)
		else:
			tn = R28Trees.add_3d_pine_tall(g, _mats, str(ca[0]), pos_v, sc, float(ca[3]), tint)
		_record_audit(str(ca[0]), "tree", pos_v, Vector3(3.6 * sc, 7.6 * sc, 3.6 * sc), cy, tn)


# ---------------------------------------------------------------------------
# 4. Summit Switchback Stairs (+34.0m -> +46.0m)
# ---------------------------------------------------------------------------
func _build_summit_switchback_stairs() -> void:
	var g := _make_group("Tier3_SummitSwitchbackStairs")
	var p_bot := Vector3(-14.3, CHAPEL_Y, -55.5)
	var p_mid_in := Vector3(-6.24, 39.98, -55.5)
	var p_mid := Vector3(-3.9, 40.0, -56.85)
	var p_mid_out := Vector3(-4.0, 40.0, -60.44)
	var p_top := Vector3(-4.0, SUMMIT_Y - 0.020, -70.06)

	_stair(g, "SummitStairFlight1", p_bot, p_mid_in, 4.2, 24, "plaza_flagstone", "stone_foundation", 4.0)
	_box(g, "SummitMidLanding", p_mid + Vector3(0.0, -0.175, 0.0), Vector3(4.8, 0.35, 7.3), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "SummitMidLandingPier", p_mid + Vector3(0.0, -3.175, 0.0), Vector3(4.70, 5.65, 7.14), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "SummitMidBastion", p_mid + Vector3(0.0, -8.8, 0.0), Vector3(4.2, 5.6, 6.6), "cliff_rock_strata", 6.0, Color.WHITE, true, LAYER_SOLID)
	_stair(g, "SummitStairFlight2", p_mid_out, p_top, 4.2, 24, "plaza_flagstone", "stone_foundation", 4.0)
	# 3 stepped cliff buttresses strictly under SummitStairFlight2 slope (0/12 stair obstruction!)
	_box(g, "SummitFlight2_Buttress_0", Vector3(-4.0, 36.90, -65.40), Vector3(3.80, 5.80, 8.80), "cliff_rock_strata", 5.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "SummitFlight2_Buttress_1", Vector3(-4.0, 40.90, -67.15), Vector3(3.60, 2.20, 5.30), "cliff_rock_strata", 5.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "SummitFlight2_Buttress_2", Vector3(-4.0, 42.95, -68.65), Vector3(3.40, 1.90, 2.30), "cliff_rock_strata", 5.0, Color.WHITE, true, LAYER_SOLID)

	var f1_dir := Vector3(p_mid_in.x - p_bot.x, 0.0, p_mid_in.z - p_bot.z).normalized()
	var f1_r := Vector3(-f1_dir.z, 0.0, f1_dir.x) * 2.32
	_add_stair_side_railing(g, "SummitF1_RailL", p_bot, p_mid_in, -f1_r)
	_add_stair_side_railing(g, "SummitF1_RailR", p_bot, p_mid_in, f1_r)

	var f2_dir := Vector3(p_top.x - p_mid_out.x, 0.0, p_top.z - p_mid_out.z).normalized()
	var f2_r := Vector3(-f2_dir.z, 0.0, f2_dir.x) * 2.32
	_add_stair_side_railing(g, "SummitF2_RailL", p_mid_out, p_top, -f2_r)
	_add_stair_side_railing(g, "SummitF2_RailR", p_mid_out, p_top, f2_r)

	_add_balustrade_segment(g, "SummitMid_RailW_N", Vector3(-6.3, 40.0, -60.5), Vector3(-6.3, 40.0, -57.8), 1.05)
	_add_balustrade_segment(g, "SummitMid_RailE", Vector3(-1.5, 40.0, -60.5), Vector3(-1.5, 40.0, -53.2), 1.05)
	_add_balustrade_segment(g, "SummitMid_RailS", Vector3(-6.3, 40.0, -53.2), Vector3(-1.5, 40.0, -53.2), 1.05)

	_add_windbell_festival_arch(g, "SummitArch_Bot", p_bot, 4.6, 3.6, 90.0, 0.5)
	_add_windbell_festival_arch(g, "SummitArch_Mid", Vector3(-4.0, 40.0, -60.5), 4.6, 3.6, 0.0, 1.7)
	_add_windbell_festival_arch(g, "SummitArch_Top", Vector3(-4.0, SUMMIT_Y, -70.1), 4.8, 3.6, 0.0, 2.9)
	_add_stone_lantern(g, "SummitLamp_BotL", Vector3(-14.0, CHAPEL_Y, -58.2), 1.50, 9.5, 0.3)
	_add_stone_lantern(g, "SummitLamp_MidW", Vector3(-2.1, 40.0, -54.0), 1.50, 9.5, 1.1)
	_add_stone_lantern(g, "SummitLamp_TopR", Vector3(-1.4, SUMMIT_Y, -70.4), 1.55, 10.0, 2.1)


# ---------------------------------------------------------------------------
# 5. +46m Expanded Triple-Windmill Highland Park (192m x 46m)
# ---------------------------------------------------------------------------
func _build_summit_plateau_and_highlands() -> void:
	var g := _make_group("Tier4_SummitHighlandPark")
	var sy := SUMMIT_Y

	# Unified watertight +46m Summit Plateau split cleanly around Twin Citadel Stairs & SummitStairFlight2 (0/12 AABB hits!)
	var summit_north_rects: Array[Rect2] = [
		Rect2(-96.0, -114.0, 75.20,  2.0), # NorthW
		Rect2(-15.2, -114.0, 30.40,  2.0), # NorthM
		Rect2( 20.8, -114.0, 75.20,  2.0), # NorthE
		Rect2(-96.0, -112.0, 192.0, 42.0), # Main (Z in [-112, -70])
	]
	var summit_sw_rects: Array[Rect2] = [
		Rect2(-96.0,  -70.0, 89.40,  2.0), # WingW (X in [-96.0, -6.6])
	]
	var summit_se_rects: Array[Rect2] = [
		Rect2( -1.4,  -70.0, 97.40,  2.0), # WingE (X in [-1.4, +96.0])
	]
	var summit_south_all: Array[Rect2] = []
	summit_south_all.append_array(summit_sw_rects)
	summit_south_all.append_array(summit_se_rects)
	_add_unified_rect_deck(g, "SummitDeckNorth", summit_north_rects, sy - 2.40, sy, "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE, [], [])
	_add_unified_rect_deck(g, "SummitDeckSouthW", summit_sw_rects, sy - 0.95, sy, "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE, [], summit_north_rects)
	_add_unified_rect_deck(g, "SummitDeckSouthE", summit_se_rects, sy - 0.95, sy, "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE, [], summit_north_rects)

	# Recessed Solid Terraced Cliff Cores (inset >= 0.4m from deck edges, seated flush under South wings)
	_box(g, "SummitCliffUpper", Vector3(0.0, 38.05, -91.15), Vector3(188.6, 11.1, 40.9), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "SummitCliffLower", Vector3(0.0, 27.0, -91.5), Vector3(189.4, 11.4, 42.6), "cliff_rock_strata", 10.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "SummitCliffWingW", Vector3(-50.8, 38.80, -69.0), Vector3(87.4, 12.6, 1.2), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "SummitCliffWingE", Vector3(46.85, 38.80, -69.0), Vector3(95.3, 12.6, 1.2), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)

	# Central Ceremonial Plaza Medallion & Compass Rose (>= 0.022m clean stepping, clear of SummitStairFlight2!)
	_box(g, "SummitPlazaCeremonial", Vector3(0.0, sy + 0.013, -84.1), Vector3(48.0, 0.026, 27.8), "cobble_street", 4.5, Color(0.97, 0.95, 0.91), false, LAYER_WALKABLE)
	_box(g, "CompassRoseOuter", Vector3(0.0, sy + 0.037, -76.0), Vector3(7.4, 0.022, 7.4), "plaza_flagstone", 4.0, Color(0.96, 0.94, 0.90), false, LAYER_WALKABLE)
	_add_xform_box(g, "CompassRoseStarA", Vector3(0.0, sy + 0.059, -76.0), Vector3(0.0, 45.0, 0.0), Vector3(5.2, 0.022, 5.2), "curb_stone", 2.5, Color(1.06, 1.02, 0.94))
	_box(g, "CompassRoseCenter", Vector3(0.0, sy + 0.081, -76.0), Vector3(2.4, 0.022, 2.4), "plaza_flagstone", 2.0, Color(1.08, 1.04, 0.96), false, LAYER_WALKABLE)

	# Citadel Stair Approaches (flush north of SummitPlazaCeremonial at Z=-98, zero XZ overlap!)
	_box(g, "CitadelApproachWalkW", Vector3(-18.0, sy + 0.013, -100.0), Vector3(5.6, 0.026, 4.0), "cobble_street", 3.5, Color(1.0, 0.97, 0.92), false, LAYER_WALKABLE)
	_box(g, "CitadelApproachWalkE", Vector3( 18.0, sy + 0.013, -100.0), Vector3(5.6, 0.026, 4.0), "cobble_street", 3.5, Color(1.0, 0.97, 0.92), false, LAYER_WALKABLE)

	for side_tag: Array in [["West", -1.0], ["East", 1.0]]:
		var tag := str(side_tag[0])
		var sgn := float(side_tag[1])
		# Non-overlapping cobble promenades (+0.026m) & raised Windmill Aprons (+0.048m)
		_box(g, "HighlandWalkEW_Inner_%s" % tag, Vector3(sgn * 38.7, sy + 0.013, -84.0), Vector3(29.4, 0.026, 4.6), "cobble_street", 3.5, Color(1.01, 0.98, 0.92), false, LAYER_WALKABLE)
		_box(g, "HighlandWalkEW_Outer_%s" % tag, Vector3(sgn * 72.3, sy + 0.013, -84.0), Vector3(27.4, 0.026, 4.6), "cobble_street", 3.5, Color(1.01, 0.98, 0.92), false, LAYER_WALKABLE)
		_box(g, "HighlandWalkMinor_%s" % tag, Vector3(sgn * 56.0, sy + 0.013, -85.85), Vector3(5.2, 0.026, 8.3), "cobble_street", 3.5, Color(1.01, 0.98, 0.92), false, LAYER_WALKABLE)
		_mats.add_cylinder_pillar(g, "HighlandWindmillApron_%s" % tag, Vector3(sgn * 56.0, sy, -96.0), 7.2, 0.048, "cobble_street", 16, 3.0, Color(1.03, 0.99, 0.93), false, LAYER_WALKABLE)
		_box(g, "HighlandOverlookDeck_%s" % tag, Vector3(sgn * 74.0, sy + 0.013, -74.0), Vector3(24.0, 0.026, 6.8), "cobble_street", 3.5, Color(1.02, 0.98, 0.92), false, LAYER_WALKABLE)

		# Curbed Wildflower Rockeries & Outcrops
		_add_curbed_wildflower_bed(g, "HighlandRockBedA_%s" % tag, Vector3(sgn * 34.0, sy, -76.0), Vector2(9.0, 5.5), 30 + (1 if sgn > 0.0 else 0), true)
		_add_curbed_wildflower_bed(g, "HighlandRockBedB_%s" % tag, Vector3(sgn * 35.0, sy, -96.5), Vector2(10.5, 6.8), 32 + (1 if sgn > 0.0 else 0), true)
		_add_curbed_wildflower_bed(g, "HighlandRockBedC_%s" % tag, Vector3(sgn * 74.0, sy, -94.0), Vector2(11.0, 7.2), 34 + (1 if sgn > 0.0 else 0), true)
		_add_curbed_wildflower_bed(g, "HighlandRockBedD_%s" % tag, Vector3(sgn * 52.0, sy, -75.5), Vector2(8.5, 5.0), 36 + (1 if sgn > 0.0 else 0), false)

		# Scenic Overlook Picnic Table + Feast + Pergola Beams
		var pt_pos := Vector3(sgn * 72.0, sy, -74.0)
		_box(g, "PicnicTableTop_%s" % tag, pt_pos + Vector3(0.0, 0.74, 0.0), Vector3(2.2, 0.14, 1.05), "wood_oak_furniture", 2.0)
		_box(g, "PicnicTableLegs_%s" % tag, pt_pos + Vector3(0.0, 0.36, 0.0), Vector3(1.7, 0.72, 0.72), "timber_beam_dark", 2.0)
		_record_audit("highland_picnic_table_%s" % tag, "prop", pt_pos, Vector3(2.2, 0.85, 1.05), sy, g)
		R27Props3D.add_3d_food_feast(g, _mats, "PicnicFeast_%s" % tag, pt_pos + Vector3(0.0, 0.81, 0.0), 0.92, 12.0)
		_add_bench(g, "PicnicBenchS_%s" % tag, pt_pos + Vector3(0.0, 0.0, 1.05), 0.0, 2.0)
		_add_bench(g, "PicnicBenchN_%s" % tag, pt_pos + Vector3(0.0, 0.0, -1.05), 0.0, 2.0)
		_add_windbell_festival_arch(g, "HighlandWingArch_%s" % tag, Vector3(sgn * 38.0, sy, -84.0), 5.0, 3.8, 90.0, sgn * 1.1)

	# Perimeter Balustrades across [-96..+96, -114..-68] (leaving Summit Stair [-6.6..-1.4] & Twin Citadel Stairs cleanly open!)
	_add_balustrade_segment(g, "SummitBal_SW", Vector3(-95.8, sy, -68.2), Vector3(-6.6, sy, -68.2), 1.05)
	_add_balustrade_segment(g, "SummitBal_NotchW", Vector3(-6.6, sy, -70.0), Vector3(-6.6, sy, -68.2), 1.05)
	_add_balustrade_segment(g, "SummitBal_NotchE", Vector3(-1.4, sy, -70.0), Vector3(-1.4, sy, -68.2), 1.05)
	_add_balustrade_segment(g, "SummitBal_SE", Vector3(-1.4, sy, -68.2), Vector3(95.8, sy, -68.2), 1.05)
	_add_balustrade_segment(g, "SummitBal_W", Vector3(-95.8, sy, -113.8), Vector3(-95.8, sy, -68.2), 1.05)
	_add_balustrade_segment(g, "SummitBal_E", Vector3(95.8, sy, -113.8), Vector3(95.8, sy, -68.2), 1.05)
	_add_balustrade_segment(g, "SummitBal_NW", Vector3(-95.8, sy, -113.8), Vector3(-20.8, sy, -113.8), 1.05)
	_add_balustrade_segment(g, "SummitBal_NM", Vector3(-15.2, sy, -113.8), Vector3(15.2, sy, -113.8), 1.05)
	_add_balustrade_segment(g, "SummitBal_NE", Vector3(20.8, sy, -113.8), Vector3(95.8, sy, -113.8), 1.05)

	for bx: float in [-14.0, 6.5, 14.5, -82.0, 82.0]:
		_add_bench(g, "SummitBench_%.1f" % bx, Vector3(bx, sy, -71.5), 0.0, 2.1)

	for lp: Vector3 in [
		Vector3(-82.0, sy, -70.2), Vector3(-62.0, sy, -70.2),
		Vector3(-42.0, sy, -70.2), Vector3(-22.0, sy, -70.2),
		Vector3(-8.5, sy, -70.2), Vector3(5.5, sy, -70.2),
		Vector3(22.0, sy, -70.2), Vector3(42.0, sy, -70.2),
		Vector3(62.0, sy, -70.2), Vector3(82.0, sy, -70.2),
		Vector3(-18.0, sy, -86.0), Vector3(18.0, sy, -86.0),
		Vector3(-46.0, sy, -87.0), Vector3(46.0, sy, -87.0),
	]:
		_add_stone_lantern(g, "SummitBeacon_%.0f_%.0f" % [lp.x, lp.z], lp, 1.65, 11.5, lp.x * 0.22)

	for wx: float in [-6.8, 6.8, -48.5, 48.5, -83.0, 83.0]:
		var wz := -83.0 if absf(wx) < 12.0 else -89.5
		var wpos := Vector3(wx, sy, wz)
		var wn := R27Props3D.add_3d_wheat_sheaf(g, _mats, "SummitWheat_%.1f" % wx, wpos, 1.15, wx * 8.0)
		var wsb := StaticBody3D.new()
		wsb.name = "WheatCol"
		wsb.collision_layer = LAYER_SOLID
		wsb.collision_mask = 0
		var wcs := CollisionShape3D.new()
		var wcy := CylinderShape3D.new()
		wcy.radius = 0.45
		wcy.height = 1.35
		wcs.shape = wcy
		wcs.position = Vector3(0.0, 0.68, 0.0)
		wsb.add_child(wcs)
		wn.add_child(wsb)
		_mats._register_collider_for_batch(wsb, true)


# ---------------------------------------------------------------------------
# 6. Central Colossal Windmill (0, 46, -88) — Clearance >= 5.0m Preserved!
# ---------------------------------------------------------------------------
func _build_colossal_rotating_windmill() -> void:
	var g := _make_group("Tier4_ColossalWindmill")
	var wm := WINDMILL_POS

	_mats.add_cylinder_pillar(g, "WindmillStonePlinth", wm, 5.2, 1.2, "curb_stone", 12, 4.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "WindmillStoneBase", wm + Vector3(0.0, 1.2, 0.0), 4.5, 6.4, "stone_foundation", 12, 4.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "WindmillUpperDrum", wm + Vector3(0.0, 7.6, 0.0), 3.7, 12.2, "plaster_timber_cream", 12, 4.0, Color.WHITE, true, LAYER_SOLID)

	_mats.add_cylinder_pillar(g, "WindmillGalleryDeck", wm + Vector3(0.0, 11.8, 0.0), 4.35, 0.38, "timber_beam_dark", 12, 3.0, Color.WHITE, false, LAYER_SOLID)
	var gal_r := 4.18
	for gi in range(12):
		var a := float(gi) * TAU / 12.0
		var a_mid := (float(gi) + 0.5) * TAU / 12.0
		var yaw_p := rad_to_deg(-a)
		var yaw_r := rad_to_deg(-a_mid)
		_add_xform_box(g, "WindmillGalleryPost_%d" % gi, wm + Vector3(cos(a) * gal_r, 12.48, sin(a) * gal_r), Vector3(0.0, yaw_p, 0.0), Vector3(0.16, 0.98, 0.16), "timber_beam_dark", 2.0)
		_add_xform_box(g, "WindmillGalleryBrace_%d" % gi, wm + Vector3(cos(a) * 3.85, 11.18, sin(a) * 3.85), Vector3(0.0, yaw_p, -38.0), Vector3(0.18, 1.25, 0.18), "timber_beam_dark", 2.0)
		var seg_l := (TAU * gal_r / 12.0) * 1.06
		_add_xform_box(g, "WindmillGalleryRailTop_%d" % gi, wm + Vector3(cos(a_mid) * gal_r, 12.92, sin(a_mid) * gal_r), Vector3(0.0, yaw_r, 0.0), Vector3(0.14, 0.14, seg_l), "wood_oak_furniture", 2.0)
		_add_xform_box(g, "WindmillGalleryRailMid_%d" % gi, wm + Vector3(cos(a_mid) * gal_r, 12.45, sin(a_mid) * gal_r), Vector3(0.0, yaw_r, 0.0), Vector3(0.10, 0.10, seg_l), "timber_beam_dark", 2.0)

	R27Props3D.add_3d_conical_turret(
		g, _mats, "WindmillConicalCrown",
		wm + Vector3(0.0, 19.65, 0.0), Vector3(1.72, 1.45, 1.72), 22.5,
		"roof_terracotta", Color(1.0, 0.94, 0.88)
	)

	_panel(g, "WindmillEntryDoor", wm + Vector3(0.0, 1.65, 4.48), Vector3(2.2, 3.1, 0.16), "door_oak_arched", 2.2, 3.1, Color.WHITE, 0.0, true, LAYER_SOLID)
	R27Props3D.add_3d_chapel_banner(g, _mats, "WindmillBannerL", wm + Vector3(-2.0, 2.0, 4.55), 0.72, 1.65, 0.0, true)
	R27Props3D.add_3d_chapel_banner(g, _mats, "WindmillBannerR", wm + Vector3(2.0, 2.0, 4.55), 0.72, 1.65, 0.0, true)
	for wy: float in [5.5, 9.6, 14.2]:
		var wz := 3.72 if wy > 7.0 else 4.48
		_panel(g, "WindmillWinS_%.1f" % wy, wm + Vector3(0.0, wy, wz), Vector3(1.5, 1.9, 0.16), "window_warm_leaded", 1.5, 1.9, Color(1.0, 0.96, 0.88), 0.32, false, LAYER_SOLID)
		_panel(g, "WindmillWinN_%.1f" % wy, wm + Vector3(0.0, wy, -wz), Vector3(1.5, 1.9, 0.16), "window_warm_leaded", 1.5, 1.9, Color(1.0, 0.96, 0.88), 0.32, false, LAYER_SOLID)
	for wy_lat: float in [5.5, 14.2]:
		var wx := 3.72 if wy_lat > 7.0 else 4.48
		_panel(g, "WindmillWinE_%.1f" % wy_lat, wm + Vector3(wx, wy_lat, 0.0), Vector3(0.16, 1.9, 1.5), "window_warm_leaded", 1.5, 1.9, Color(1.0, 0.96, 0.88), 0.32, false, LAYER_SOLID)
		_panel(g, "WindmillWinW_%.1f" % wy_lat, wm + Vector3(-wx, wy_lat, 0.0), Vector3(0.16, 1.9, 1.5), "window_warm_leaded", 1.5, 1.9, Color(1.0, 0.96, 0.88), 0.32, false, LAYER_SOLID)

	_windmill_pivot = Node3D.new()
	_windmill_pivot.name = "ColossalWindmillRotor"
	_windmill_pivot.position = wm + WINDMILL_HUB_LOCAL
	_windmill_pivot.rotation_degrees = Vector3(0.0, 0.0, 22.0)
	_windmill_pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	g.add_child(_windmill_pivot)
	_mats.mark_no_batch(_windmill_pivot)

	_box(_windmill_pivot, "RotorAxle", Vector3(0.0, 0.0, -0.75), Vector3(1.10, 1.10, 2.60), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID, false)
	_box(_windmill_pivot, "RotorHubCap", Vector3(0.0, 0.0, 0.65), Vector3(1.30, 1.30, 0.45), "wood_oak_furniture", 1.4, Color(1.30, 1.02, 0.50), false, LAYER_SOLID, false)
	var hub_beacon := OmniLight3D.new()
	hub_beacon.name = "WindmillHubBeacon"
	hub_beacon.position = Vector3(0.0, 0.0, 1.2)
	hub_beacon.light_color = Color("#FFDC8A")
	hub_beacon.light_energy = 2.4
	hub_beacon.omni_range = 16.0
	hub_beacon.shadow_enabled = false
	hub_beacon.distance_fade_enabled = true
	hub_beacon.distance_fade_begin = 95.0
	hub_beacon.distance_fade_length = 30.0
	_windmill_pivot.add_child(hub_beacon)

	for bi in range(4):
		var blade := Node3D.new()
		blade.name = "GiantSailBlade_%d" % bi
		blade.rotation_degrees.z = float(bi) * 90.0
		_windmill_pivot.add_child(blade)

		_box(blade, "MainSpar", Vector3(0.0, 6.75, 0.25), Vector3(0.38, WINDMILL_SAIL_RADIUS, 0.38), "timber_beam_dark", 3.0, Color.WHITE, false, LAYER_SOLID, false)
		for ri in range(6):
			var ry := 2.8 + float(ri) * 2.02
			_box(blade, "CrossRung_%d" % ri, Vector3(0.85, ry, 0.28), Vector3(2.40, 0.14, 0.12), "wood_oak_furniture", 2.0, Color.WHITE, false, LAYER_SOLID, false)
		_add_xform_box(blade, "CanvasSail", Vector3(0.95, 7.9, 0.34), Vector3(0.0, 8.0, 0.0), Vector3(2.25, 10.6, 0.08), "sail_cloth_cream", 2.5, Color(1.04, 1.01, 0.96), true, false, LAYER_SOLID, false)

	_record_audit("landmark_colossal_windmill", "landmark", wm, Vector3(10.0, 25.0, 10.0), SUMMIT_Y, g)


# ---------------------------------------------------------------------------
# 6B. Flanking 14m Rustic Secondary Windmills at (+-56, 46, -96) — Clearance = 5.2m!
# ---------------------------------------------------------------------------
func _build_flanking_rustic_windmills() -> void:
	var g := _make_group("Tier4_FlankingRusticWindmills")
	var specs := [
		["WestMinorWindmill", WEST_MINOR_WINDMILL_POS, -18.0, "roof_slate_blue", Color(0.92, 0.95, 1.0)],
		["EastMinorWindmill", EAST_MINOR_WINDMILL_POS, -16.0, "roof_terracotta", Color(1.0, 0.94, 0.88)],
	]
	for sp in specs:
		var sa := sp as Array
		var wname := str(sa[0])
		var wp := sa[1] as Vector3
		var wg := Node3D.new()
		wg.name = wname
		g.add_child(wg)

		_mats.add_cylinder_pillar(wg, wname + "_Plinth", wp, 3.2, 0.85, "curb_stone", 8, 3.0, Color.WHITE, true, LAYER_SOLID)
		_mats.add_cylinder_pillar(wg, wname + "_StoneBase", wp + Vector3(0.0, 0.85, 0.0), 2.7, 3.8, "stone_foundation", 8, 3.5, Color.WHITE, true, LAYER_SOLID)
		_mats.add_cylinder_pillar(wg, wname + "_TimberDrum", wp + Vector3(0.0, 4.65, 0.0), 2.25, 7.2, "plaster_warm_ochre", 8, 3.5, Color.WHITE, true, LAYER_SOLID)
		_mats.add_cylinder_pillar(wg, wname + "_GalleryCollar", wp + Vector3(0.0, 8.2, 0.0), 2.65, 0.28, "timber_beam_dark", 8, 2.5, Color.WHITE, false, LAYER_SOLID)

		R27Props3D.add_3d_conical_turret(
			wg, _mats, wname + "_RoofCap",
			wp + Vector3(0.0, 11.8, 0.0), Vector3(1.12, 0.85, 1.12), 22.5,
			str(sa[3]), sa[4] as Color
		)
		_panel(wg, wname + "_Door", wp + Vector3(0.0, 1.35, 2.72), Vector3(1.5, 2.4, 0.14), "door_oak_arched", 1.5, 2.4, Color.WHITE, 0.0, true, LAYER_SOLID)
		_panel(wg, wname + "_WinS", wp + Vector3(0.0, 6.2, 2.28), Vector3(1.1, 1.4, 0.14), "window_warm_leaded", 1.1, 1.4, Color(1.0, 0.96, 0.88), 0.32, false, LAYER_SOLID)
		_panel(wg, wname + "_WinN", wp + Vector3(0.0, 6.2, -2.28), Vector3(1.1, 1.4, 0.14), "window_warm_leaded", 1.1, 1.4, Color(1.0, 0.96, 0.88), 0.32, false, LAYER_SOLID)

		var rotor := Node3D.new()
		rotor.name = wname + "_Rotor"
		rotor.position = wp + MINOR_HUB_LOCAL
		rotor.rotation_degrees = Vector3(0.0, 0.0, 15.0 if wp.x < 0.0 else 38.0)
		rotor.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		wg.add_child(rotor)
		_mats.mark_no_batch(rotor)

		_box(rotor, "Axle", Vector3(0.0, 0.0, -0.45), Vector3(0.62, 0.62, 1.5), "timber_beam_dark", 1.5, Color.WHITE, false, LAYER_SOLID, false)
		_box(rotor, "HubCap", Vector3(0.0, 0.0, 0.38), Vector3(0.76, 0.76, 0.30), "wood_oak_furniture", 1.0, Color(1.26, 1.0, 0.48), false, LAYER_SOLID, false)

		for bi in range(4):
			var blade := Node3D.new()
			blade.name = "MinorBlade_%d" % bi
			blade.rotation_degrees.z = float(bi) * 90.0
			rotor.add_child(blade)
			_box(blade, "Spar", Vector3(0.0, MINOR_SAIL_RADIUS * 0.5, 0.16), Vector3(0.24, MINOR_SAIL_RADIUS, 0.24), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID, false)
			for ri in range(4):
				var ry := 1.4 + float(ri) * 1.15
				_box(blade, "Rung_%d" % ri, Vector3(0.45, ry, 0.18), Vector3(1.30, 0.10, 0.08), "wood_oak_furniture", 1.5, Color.WHITE, false, LAYER_SOLID, false)
			_add_xform_box(blade, "Sail", Vector3(0.50, 3.45, 0.22), Vector3(0.0, 8.0, 0.0), Vector3(1.18, 4.6, 0.06), "sail_cloth_cream", 2.0, Color(1.04, 1.0, 0.94), true, false, LAYER_SOLID, false)

		_minor_windmill_pivots.append({"node": rotor, "speed_deg": float(sa[2])})
		_record_audit("landmark_" + wname.to_lower(), "landmark", wp, Vector3(6.4, 15.0, 6.4), SUMMIT_Y, wg)


# ---------------------------------------------------------------------------
# 6C. NEW Tier 5 Twin Citadel Ceremonial Stairs (+46.0m -> +54.0m)
# ---------------------------------------------------------------------------
func _build_tier5_citadel_stairs() -> void:
	var g := _make_group("Tier5_CitadelStairs")
	for s_info: Array in [["West", -18.0], ["East", 18.0]]:
		var stag := str(s_info[0])
		var sx := float(s_info[1])
		var p_bot := Vector3(sx, SUMMIT_Y, -102.0)
		var p_top := Vector3(sx, CITADEL_Y - 0.020, -114.06)

		_stair(g, "CitadelStair_%s" % stag, p_bot, p_top, 5.2, 28, "plaza_flagstone", "stone_foundation", 4.0)
		# 3 stepped stone/cliff buttresses strictly below the stair slope (>= 0.78m clear below treads!)
		_box(g, "CitadelStairButtress_%s_0" % stag, Vector3(sx, 46.80, -109.86), Vector3(5.48, 1.60, 8.52), "cliff_rock_strata", 6.0, Color.WHITE, true, LAYER_SOLID)
		_box(g, "CitadelStairButtress_%s_1" % stag, Vector3(sx, 48.50, -111.28), Vector3(5.36, 1.80, 5.76), "cliff_rock_strata", 6.0, Color.WHITE, true, LAYER_SOLID)
		_box(g, "CitadelStairButtress_%s_2" % stag, Vector3(sx, 50.30, -112.70), Vector3(5.12, 1.80, 3.00), "cliff_rock_strata", 6.0, Color.WHITE, true, LAYER_SOLID)

		_add_stair_side_railing(g, "CitadelRailW_%s" % stag, p_bot, p_top, Vector3(-2.78, 0.0, 0.0))
		_add_stair_side_railing(g, "CitadelRailE_%s" % stag, p_bot, p_top, Vector3( 2.78, 0.0, 0.0))

		_add_windbell_festival_arch(g, "CitadelStairArchBot_%s" % stag, p_bot + Vector3(0.0, 0.0, -0.3), 5.6, 3.9, 0.0, sx * 0.1)
		_add_windbell_festival_arch(g, "CitadelStairArchTop_%s" % stag, Vector3(sx, CITADEL_Y, -114.1), 5.6, 3.9, 0.0, sx * 0.1 + 1.2)
		_add_stone_lantern(g, "CitadelLampBotW_%s" % stag, p_bot + Vector3(-3.3, 0.0, 0.6), 1.60, 10.5, 0.4)
		_add_stone_lantern(g, "CitadelLampBotE_%s" % stag, p_bot + Vector3( 3.3, 0.0, 0.6), 1.60, 10.5, 1.4)


# ---------------------------------------------------------------------------
# 6D. NEW Tier 5 +54.0m Royal Sky-Observatory Citadel (X in [-36, +36], Z in [-146, -112])
# ---------------------------------------------------------------------------
func _build_tier5_royal_sky_observatory() -> void:
	var g := _make_group("Tier5_RoyalSkyObservatory")
	var ty := CITADEL_Y
	var op := OBSERVATORY_POS  # (0.0, 54.0, -132.5)

	# 1. Citadel Plateau Deck & Recessed Solid Cliff Cores down to Tier 4 (+46m) / Tier 3 (+34m)
	_box(g, "CitadelDeckMain", Vector3(0.0, ty - 1.20, -130.0), Vector3(72.0, 2.40, 32.0), "plaza_flagstone", 4.0, Color(1.02, 0.99, 0.94), true, LAYER_WALKABLE)
	_box(g, "CitadelCliffUpper", Vector3(0.0, 49.0, -130.0), Vector3(69.2, 8.0, 29.8), "cliff_rock_strata", 8.0, Color.WHITE, true, LAYER_SOLID)
	_box(g, "CitadelCliffLower", Vector3(0.0, 39.5, -130.0), Vector3(70.6, 11.4, 30.8), "cliff_rock_strata", 10.0, Color.WHITE, true, LAYER_SOLID)

	# Celestial Forecourt Medallion (cleanly spaced >= 0.025m vertically, clear of porch steps!)
	_mats.add_cylinder_pillar(g, "CitadelCelestialDisc", Vector3(0.0, ty, -117.2), 2.5, 0.025, "cobble_street", 16, 3.0, Color(1.04, 0.99, 0.90), false, LAYER_WALKABLE)
	_add_xform_box(g, "CitadelZodiacStar", Vector3(0.0, ty + 0.0375, -117.2), Vector3(0.0, 45.0, 0.0), Vector3(2.4, 0.025, 2.4), "curb_stone", 2.0, Color(1.12, 1.04, 0.88))

	# Perimeter Balustrades (leaving Twin Stairways [-20.8..-15.2] & [+15.2..+20.8] cleanly open!)
	_add_balustrade_segment(g, "CitadelBal_W", Vector3(-35.8, ty, -145.8), Vector3(-35.8, ty, -114.2), 1.10)
	_add_balustrade_segment(g, "CitadelBal_E", Vector3( 35.8, ty, -145.8), Vector3( 35.8, ty, -114.2), 1.10)
	_add_balustrade_segment(g, "CitadelBal_N", Vector3(-35.8, ty, -145.8), Vector3( 35.8, ty, -145.8), 1.10)
	_add_balustrade_segment(g, "CitadelBal_SW", Vector3(-35.8, ty, -114.2), Vector3(-20.8, ty, -114.2), 1.10)
	_add_balustrade_segment(g, "CitadelBal_SM", Vector3(-15.2, ty, -114.2), Vector3( 15.2, ty, -114.2), 1.10)
	_add_balustrade_segment(g, "CitadelBal_SE", Vector3( 20.8, ty, -114.2), Vector3( 35.8, ty, -114.2), 1.10)

	# 2. Octagonal Royal Sky-Observatory Citadel Structure at (0.0, 54.0, -132.5)
	_mats.add_cylinder_pillar(g, "ObservatoryPlinth", op, 10.6, 0.72, "curb_stone", 8, 4.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "ObservatoryLowerHall", op + Vector3(0.0, 0.72, 0.0), 8.8, 6.8, "stone_foundation", 8, 4.0, Color(1.03, 1.0, 0.96), true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "ObservatoryCornice", op + Vector3(0.0, 7.5, 0.0), 9.4, 0.50, "plaza_flagstone", 8, 3.0, Color.WHITE, false, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "ObservatoryUpperDrum", op + Vector3(0.0, 8.0, 0.0), 6.5, 4.8, "plaster_timber_cream", 12, 3.5, Color(1.02, 1.0, 0.95), true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "ObservatoryGalleryRim", op + Vector3(0.0, 12.6, 0.0), 7.2, 0.36, "timber_beam_dark", 12, 3.0, Color.WHITE, false, LAYER_SOLID)

	# Crown Slate Observatory Dome + Gilded Crown Base Collar + Golden Brass Astrolabe Spire
	R27Props3D.add_3d_conical_turret(
		g, _mats, "ObservatoryRoyalDome",
		op + Vector3(0.0, 12.85, 0.0), Vector3(2.90, 1.85, 2.90), 15.0,
		"roof_slate_blue", Color(0.92, 0.96, 1.02)
	)
	_mats.add_cylinder_pillar(g, "AstrolabeCrownPlinth", op + Vector3(0.0, 18.50, 0.0), 1.80, 0.55, "stone_foundation", 12, 2.0, Color(1.04, 1.00, 0.94), false, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "AstrolabeCrownGildCollar", op + Vector3(0.0, 18.95, 0.0), 1.48, 0.72, "wood_oak_furniture", 12, 1.5, Color(1.36, 1.08, 0.44), false, LAYER_SOLID)

	# Flying Stone Buttresses (shifted 0.15m inward to eliminate coplanar X with ObservatoryLowerHall + solid colliders!)
	var buttress_glb := R28_MESH_DIR.path_join("arch_buttress_stone.glb")
	if _mats.has_r27_glb(buttress_glb):
		var b_mat := _mats.get_world_mat("stone_foundation", Vector2.ONE, Color(1.02, 1.00, 0.95), true, false)
		_mats.add_r27_glb_instance(g, "ObservatoryButtressW", buttress_glb, op + Vector3(-8.65, 0.0, 0.0), Vector3(0.54, 0.56, 0.54), -90.0, {"_all": b_mat}, true, true)
		_mats.add_r27_glb_instance(g, "ObservatoryButtressE", buttress_glb, op + Vector3( 8.65, 0.0, 0.0), Vector3(0.54, 0.56, 0.54),  90.0, {"_all": b_mat}, true, true)
		_mats.add_world_collider_box(g, "ObservatoryButtressW_Col", op + Vector3(-10.05, 3.9, 0.0), Vector3(2.8, 7.8, 6.4), 0.0, LAYER_SOLID | 128, true)
		_mats.add_world_collider_box(g, "ObservatoryButtressE_Col", op + Vector3( 10.05, 3.9, 0.0), Vector3(2.8, 7.8, 6.4), 0.0, LAYER_SOLID | 128, true)

	# Twin Flanking Watchtower Spires
	for wt_sgn: float in [-1.0, 1.0]:
		var wt_pos := op + Vector3(wt_sgn * 11.0, 0.0, -5.5)
		var wt_tag := "W" if wt_sgn < 0.0 else "E"
		_mats.add_cylinder_pillar(g, "CitadelTowerBase_%s" % wt_tag, wt_pos, 2.75, 11.4, "stone_foundation", 8, 3.5, Color.WHITE, true, LAYER_SOLID)
		_mats.add_cylinder_pillar(g, "CitadelTowerUpper_%s" % wt_tag, wt_pos + Vector3(0.0, 11.4, 0.0), 2.35, 3.2, "plaster_warm_ochre", 8, 3.0, Color.WHITE, true, LAYER_SOLID)
		R27Props3D.add_3d_conical_turret(g, _mats, "CitadelTowerSpire_%s" % wt_tag, wt_pos + Vector3(0.0, 14.5, 0.0), Vector3(1.10, 1.15, 1.10), 22.5, "roof_slate_blue", Color(0.92, 0.96, 1.0))
		_panel(g, "CitadelTowerGlass_%s" % wt_tag, wt_pos + Vector3(0.0, 7.6, 2.40), Vector3(1.2, 2.2, 0.14), "stained_glass_chapel", 1.2, 2.2, Color.WHITE, 0.40, false, LAYER_SOLID)
		_add_hanging_windbell(g, "CitadelTowerBell_%s" % wt_tag, wt_pos + Vector3(0.0, 14.2, 2.2), wt_sgn * 0.7, 0.95)

	# Rotating Golden Brass Astrolabe Armillary Sphere crowning the Observatory Dome!
	_astrolabe_pivot = Node3D.new()
	_astrolabe_pivot.name = "RoyalAstrolabePivot"
	_astrolabe_pivot.position = op + Vector3(0.0, 21.3, 0.0)
	_astrolabe_pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	g.add_child(_astrolabe_pivot)
	_mats.mark_no_batch(_astrolabe_pivot)
	_box(_astrolabe_pivot, "AstrolabeBaseCollar", Vector3(0.0, -2.15, 0.0), Vector3(1.56, 0.55, 1.56), "wood_oak_furniture", 1.2, Color(1.38, 1.10, 0.45), false, LAYER_SOLID, false)
	_box(_astrolabe_pivot, "AstrolabePedestal", Vector3(0.0, -1.25, 0.0), Vector3(1.06, 2.35, 1.06), "wood_oak_furniture", 1.2, Color(1.36, 1.08, 0.44), false, LAYER_SOLID, false)
	for ai in range(8):
		var a := float(ai) * TAU / 8.0
		var r_ring := 2.4
		_add_xform_box(_astrolabe_pivot, "AstrolabeRingOuter_%d" % ai, Vector3(cos(a) * r_ring, 0.0, sin(a) * r_ring), Vector3(0.0, rad_to_deg(-a), 0.0), Vector3(0.24, 0.28, 2.05), "wood_oak_furniture", 1.0, Color(1.38, 1.10, 0.46), false, false, LAYER_SOLID, false)
	_astrolabe_ring_b = Node3D.new()
	_astrolabe_ring_b.name = "AstrolabeInnerRing"
	_astrolabe_ring_b.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_astrolabe_pivot.add_child(_astrolabe_ring_b)
	for bi in range(8):
		var b_a := float(bi) * TAU / 8.0
		var r_in := 1.75
		_add_xform_box(_astrolabe_ring_b, "AstrolabeRingInner_%d" % bi, Vector3(0.0, cos(b_a) * r_in, sin(b_a) * r_in), Vector3(rad_to_deg(b_a), 0.0, 0.0), Vector3(0.22, 0.22, 1.50), "wood_oak_furniture", 1.0, Color(1.42, 1.15, 0.50), false, false, LAYER_SOLID, false)
	_panel(_astrolabe_pivot, "AstrolabeSunCore", Vector3.ZERO, Vector3(0.95, 0.95, 0.95), "stained_glass_chapel", 1.0, 1.0, Color(1.25, 1.08, 0.65), 1.10, false, LAYER_SOLID, false)

	var astro_beacon := OmniLight3D.new()
	astro_beacon.name = "RoyalAstrolabeBeacon"
	astro_beacon.position = Vector3.ZERO
	astro_beacon.light_color = Color("#FFDF90")
	astro_beacon.light_energy = 2.6
	astro_beacon.omni_range = 18.0
	astro_beacon.shadow_enabled = false
	astro_beacon.distance_fade_enabled = true
	astro_beacon.distance_fade_begin = 110.0
	astro_beacon.distance_fade_length = 35.0
	_astrolabe_pivot.add_child(astro_beacon)

	# South Portico & Clerestory Windows (ObservatoryPorchDeck flush south of Plinth, PorchSteps pulled south!)
	for wa in range(5):
		var ang_w := deg_to_rad(-115.0 + float(wa) * 57.5)
		var wp_s := op + Vector3(sin(ang_w) * 8.4, 4.2, cos(ang_w) * 8.4)
		_panel(g, "ObservatoryGlass_%d" % wa, wp_s, Vector3(1.8, 3.2, 0.22), "stained_glass_chapel", 1.8, 3.2, Color.WHITE, 0.40, false, LAYER_SOLID)
	_box(g, "ObservatoryPorchDeck", Vector3(0.0, ty + 0.36, -121.20), Vector3(6.2, 0.72, 1.40), "plaza_flagstone", 3.0, Color.WHITE, true, LAYER_WALKABLE)
	_box(g, "ObservatoryPorchGuardW", Vector3(-2.75, ty + 0.675, -122.17), Vector3(0.80, 1.35, 0.90), "stone_foundation", 2.5, Color.WHITE, true, LAYER_SOLID)
	_box(g, "ObservatoryPorchGuardE", Vector3( 2.75, ty + 0.675, -122.17), Vector3(0.80, 1.35, 0.90), "stone_foundation", 2.5, Color.WHITE, true, LAYER_SOLID)
	_stair(g, "ObservatoryPorchSteps", Vector3(0.0, ty, -119.93), Vector3(0.0, ty + 0.70, -120.53), 5.0, 4, "plaza_flagstone", "stone_foundation", 3.0)
	_mats.add_arch_opening(g, "ObservatoryPorticoArch", Vector3(0.0, ty + 0.72, -121.20), 4.2, 4.4, 1.0, 0.0, "stone_foundation", "timber_beam_dark", 3.5, true)
	_panel(g, "ObservatoryPortalDoor", op + Vector3(0.0, 2.45, 8.65), Vector3(3.0, 3.6, 0.18), "door_oak_arched", 3.0, 3.6, Color.WHITE, 0.0, true, LAYER_SOLID)

	# Courtyard Lanterns, Telescope Plinth & Alpine Gardens
	_add_curbed_wildflower_bed(g, "CitadelSkyGardenW", Vector3(-24.5, ty, -131.5), Vector2(9.5, 6.2), 51, true)
	_add_curbed_wildflower_bed(g, "CitadelSkyGardenE", Vector3( 24.5, ty, -131.5), Vector2(9.5, 6.2), 52, true)
	for bpos: Array in [
		[Vector3(-10.5, ty, -115.6), 0.0],
		[Vector3( 10.5, ty, -115.6), 0.0],
		[Vector3(-29.0, ty, -118.0), 90.0],
		[Vector3( 29.0, ty, -118.0), 90.0],
	]:
		_add_bench(g, "CitadelBench_%.0f_%.0f" % [(bpos[0] as Vector3).x, (bpos[0] as Vector3).z], bpos[0] as Vector3, float(bpos[1]), 2.1)

	for lp: Vector3 in [
		Vector3(-26.0, ty, -115.6), Vector3(-13.5, ty, -115.6),
		Vector3( -5.2, ty, -115.6), Vector3(  5.2, ty, -115.6),
		Vector3( 13.5, ty, -115.6), Vector3( 26.0, ty, -115.6),
		Vector3(-18.0, ty, -142.5), Vector3( 18.0, ty, -142.5),
	]:
		_add_stone_lantern(g, "CitadelBeacon_%.0f_%.0f" % [lp.x, lp.z], lp, 1.70, 12.0, lp.x * 0.25)

	_record_audit("bld_royal_observatory", "landmark", op, Vector3(24.0, 24.0, 20.0), ty, g)


# ---------------------------------------------------------------------------
# 6E. Sculpted Stratified Cliffs (Staggered non-coplanar + Solid Colliders), R28 3D Trees, Vines & God-Rays
# ---------------------------------------------------------------------------
func _build_tier3_cliffs_foliage_and_godrays() -> void:
	var g := _make_group("Tier3_SculptedCliffsFoliageAndRays")
	var cliff_mat := _mats.get_triplanar_cliff_mat(0.60, Color(0.92, 0.90, 0.88), Color(0.66, 0.86, 0.48), 1.6)

	# 1. Stratified Cliffs (all staggered in X/Z/scale so ZERO coplanar faces + solid colliders!)
	var cliff_specs := [
		# Tier 3 South face (strictly clear of West Stair [-43.8..-38.2], NE Stair [17.4..22.6], & Tier 2 X=-84.5 seam!)
		["MonasteryCliffS_W",  "cliff_strata_b.glb", Vector3(-96.30, 22.0, -44.28), Vector3(1.13, 0.92, 0.56),   0.0],
		["MonasteryCliffS_E",  "cliff_strata_a.glb", Vector3(-73.00, 22.0, -44.12), Vector3(0.84, 0.92, 0.58),   0.0],
		["CloisterCliffS_W",   "cliff_strata_a.glb", Vector3(-54.20, 24.0, -45.26), Vector3(0.92, 0.75, 0.56),   0.0],
		["CloisterCliffS_M1",  "cliff_strata_b.glb", Vector3(-28.00, 24.0, -45.08), Vector3(0.91, 0.75, 0.54),   0.0],
		["CloisterCliffS_M2",  "cliff_strata_c.glb", Vector3( -4.20, 24.0, -45.32), Vector3(0.84, 0.75, 0.57),   0.0],
		["ChapelCliffS_W2",    "cliff_strata_b.glb", Vector3( 10.80, 24.0, -45.10), Vector3(0.56, 0.75, 0.55),   0.0],
		["ChapelCliffS_E1",    "cliff_strata_c.glb", Vector3( 31.80, 24.0, -45.28), Vector3(0.84, 0.75, 0.56),   0.0],
		["EastLawnCliffS_E2",  "cliff_strata_a.glb", Vector3( 52.00, 24.0, -45.08), Vector3(0.96, 0.75, 0.54),   0.0],
		["EastLawnCliffS_E3",  "cliff_strata_b.glb", Vector3( 66.20, 24.0, -45.26), Vector3(0.52, 0.75, 0.57),   0.0],
		["ChimeCliffS_W",      "cliff_strata_c.glb", Vector3( 86.00, 22.0, -43.26), Vector3(1.05, 0.92, 0.56),   0.0],
		["ChimeCliffS_E",      "cliff_strata_a.glb", Vector3(106.00, 22.0, -43.10), Vector3(0.85, 0.92, 0.58),   0.0],
		# Tier 3 Outer West & East Flanks (lower tiers staggered outward 0.18m to eliminate coplanar U/L faces!)
		["MonasteryCliffW_U",  "cliff_strata_b.glb", Vector3(-111.00, 22.0, -61.00), Vector3(1.45, 0.92, 0.68), -90.0],
		["MonasteryCliffW_L",  "cliff_strata_c.glb", Vector3(-111.18, 11.0, -61.24), Vector3(1.48, 0.96, 0.70), -90.0],
		["ChimeCliffE_U",      "cliff_strata_a.glb", Vector3( 115.00, 22.0, -60.00), Vector3(1.40, 0.92, 0.68),  90.0],
		["ChimeCliffE_L",      "cliff_strata_b.glb", Vector3( 115.18, 11.0, -60.24), Vector3(1.43, 0.96, 0.70),  90.0],
		# Tier 4 South face (strictly clear of Summit Stair [-12.5..-1.4]!)
		["SummitCliffS_W0",    "cliff_strata_b.glb", Vector3(-78.00, 34.0, -68.86), Vector3(1.30, 0.92, 0.54),   0.0],
		["SummitCliffS_W1",    "cliff_strata_a.glb", Vector3(-48.00, 34.0, -68.68), Vector3(1.10, 0.92, 0.56),   0.0],
		["SummitCliffS_W2",    "cliff_strata_c.glb", Vector3(-25.50, 34.0, -68.92), Vector3(0.96, 0.92, 0.53),   0.0],
		["SummitCliffS_E1",    "cliff_strata_b.glb", Vector3( 11.40, 34.0, -68.70), Vector3(1.18, 0.92, 0.56),   0.0],
		["SummitCliffS_E2",    "cliff_strata_a.glb", Vector3( 42.00, 34.0, -68.88), Vector3(1.20, 0.92, 0.54),   0.0],
		["SummitCliffS_E3",    "cliff_strata_c.glb", Vector3( 76.00, 34.0, -68.66), Vector3(1.32, 0.92, 0.55),   0.0],
		# Tier 4 Outer Flanks & North Mountain Wall (staggered & inset from Z=-68.0 deck face!)
		["SummitCliffW_S",     "cliff_strata_c.glb", Vector3(-94.82, 34.0, -79.25), Vector3(1.06, 0.92, 0.70), -90.0],
		["SummitCliffW_N",     "cliff_strata_a.glb", Vector3(-95.12, 34.0,-101.15), Vector3(1.16, 0.92, 0.72), -90.0],
		["SummitCliffE_S",     "cliff_strata_a.glb", Vector3( 94.82, 34.0, -79.25), Vector3(1.06, 0.92, 0.70),  90.0],
		["SummitCliffE_N",     "cliff_strata_b.glb", Vector3( 95.12, 34.0,-101.15), Vector3(1.16, 0.92, 0.72),  90.0],
		["SummitCliffN_W",     "cliff_strata_a.glb", Vector3(-68.00, 34.0,-113.28), Vector3(1.90, 0.92, 0.68), 180.0],
		["SummitCliffN_E",     "cliff_strata_c.glb", Vector3( 68.00, 34.0,-113.10), Vector3(1.90, 0.92, 0.66), 180.0],
		# Tier 5 +54m Citadel Cliffs (clear of Twin Stairs at X=+-18 & inset from +-35.0!)
		["CitadelCliffS_W",    "cliff_strata_b.glb", Vector3(-28.35, 46.0,-114.68), Vector3(0.63, 0.58, 0.45),   0.0],
		["CitadelCliffS_M",    "cliff_strata_c.glb", Vector3(  0.00, 46.0,-114.52), Vector3(1.15, 0.58, 0.47),   0.0],
		["CitadelCliffS_E",    "cliff_strata_a.glb", Vector3( 28.35, 46.0,-114.70), Vector3(0.63, 0.58, 0.44),   0.0],
		["CitadelCliffW",      "cliff_strata_c.glb", Vector3(-35.24, 46.0,-130.00), Vector3(1.30, 0.58, 0.62), -90.0],
		["CitadelCliffE",      "cliff_strata_b.glb", Vector3( 35.24, 46.0,-130.00), Vector3(1.30, 0.58, 0.62),  90.0],
		["CitadelCliffN_W",    "cliff_strata_a.glb", Vector3(-18.00, 44.0,-145.26), Vector3(1.45, 0.75, 0.66), 180.0],
		["CitadelCliffN_E",    "cliff_strata_b.glb", Vector3( 18.00, 44.0,-145.10), Vector3(1.45, 0.75, 0.64), 180.0],
	]
	for cs in cliff_specs:
		var ca := cs as Array
		var cname := str(ca[0])
		var cpos := ca[2] as Vector3
		var csc := ca[3] as Vector3
		var cyaw := float(ca[4])
		_mats.add_r27_glb_instance(
			g, cname, str(ca[1]),
			cpos, csc, cyaw,
			{"_all": cliff_mat}, true, true
		)
		_mats.add_world_collider_box(
			g, cname + "_Col",
			cpos + Vector3(0.0, 5.8 * csc.y, 0.0),
			Vector3(19.2 * csc.x, 11.4 * csc.y, 5.2 * csc.z),
			cyaw, LAYER_SOLID | 128, true
		)

	# 2. Alpine Conifer Pines across Chapel, Highlands & Royal Citadel (R28Trees w/ solid TrunkCol + >= 3.5m clear of stairs & lanterns!)
	var pine_specs := [
		["ChapelPine_SW",     Vector3(-17.5, CHAPEL_Y,  -46.4), 1.08,  14.0, false, Color(0.97, 1.02, 0.94)],
		["ChapelPine_WMid",   Vector3(-21.0, CHAPEL_Y,  -55.5), 1.02, -32.0, true,  Color(0.95, 1.00, 0.95)],
		["ChapelPine_SE",     Vector3( 30.8, CHAPEL_Y,  -46.5), 1.12,  45.0, false, Color(0.99, 1.03, 0.94)],
		["ChapelPine_EMid",   Vector3( 35.8, CHAPEL_Y,  -52.8), 1.04, -18.0, true,  Color(0.96, 1.01, 0.93)],
		["ChapelPine_E",      Vector3( 35.8, CHAPEL_Y,  -60.5), 1.15,  62.0, false, Color(1.01, 1.02, 0.94)],
		["ChapelPine_NE",     Vector3( 34.35, CHAPEL_Y, -66.0), 1.00, -48.0, true,  Color(0.98, 1.01, 0.96)],
		["ChapelPine_NW",     Vector3(  2.5, CHAPEL_Y,  -65.5), 1.10,  28.0, false, Color(0.96, 1.02, 0.95)],
		# Expanded Summit Highland Pines
		["SummitPine_WOuterS",Vector3(-90.5, SUMMIT_Y,  -74.0), 1.16, -24.0, false, Color(0.97, 1.02, 0.95)],
		["SummitPine_WOuterN",Vector3(-90.5, SUMMIT_Y, -106.0), 1.18,  32.0, true,  Color(0.95, 1.00, 0.94)],
		["SummitPine_WFarS",  Vector3(-66.5, SUMMIT_Y,  -76.5), 1.12, -16.0, false, Color(1.00, 1.03, 0.95)],
		["SummitPine_WFarN",  Vector3(-67.0, SUMMIT_Y, -106.5), 1.16,  42.0, true,  Color(0.96, 1.01, 0.93)],
		["SummitPine_MidW",   Vector3(-23.5, SUMMIT_Y,  -75.0), 1.06,  35.0, true,  Color(0.98, 1.02, 0.95)],
		["SummitPine_MidNW",  Vector3(-25.5, SUMMIT_Y, -106.0), 1.14, -28.0, false, Color(0.96, 1.00, 0.96)],
		["SummitPine_MidNE",  Vector3( 25.5, SUMMIT_Y, -106.0), 1.14,  24.0, false, Color(0.97, 1.02, 0.94)],
		["SummitPine_MidE",   Vector3( 23.5, SUMMIT_Y,  -75.0), 1.06, -38.0, true,  Color(1.01, 1.03, 0.94)],
		["SummitPine_EFarS",  Vector3( 66.5, SUMMIT_Y,  -76.5), 1.12,  28.0, false, Color(0.96, 1.01, 0.95)],
		["SummitPine_EFarN",  Vector3( 67.0, SUMMIT_Y, -106.5), 1.16, -44.0, true,  Color(0.99, 1.02, 0.93)],
		["SummitPine_EOuterS",Vector3( 90.5, SUMMIT_Y,  -74.0), 1.16,  18.0, false, Color(0.95, 1.01, 0.94)],
		["SummitPine_EOuterN",Vector3( 90.5, SUMMIT_Y, -106.0), 1.18, -32.0, true,  Color(0.98, 1.03, 0.95)],
		# Tier 5 +54m Citadel Pines
		["CitadelPine_NW",    Vector3(-31.5, CITADEL_Y,-141.0), 1.14,  18.0, false, Color(0.96, 1.01, 0.96)],
		["CitadelPine_NE",    Vector3( 31.5, CITADEL_Y,-141.0), 1.14, -22.0, false, Color(0.98, 1.02, 0.95)],
		["CitadelPine_SW",    Vector3(-32.2, CITADEL_Y,-120.5), 1.04,  34.0, true,  Color(0.95, 1.00, 0.94)],
		["CitadelPine_SE",    Vector3( 32.2, CITADEL_Y,-120.5), 1.04, -36.0, true,  Color(1.00, 1.02, 0.95)],
	]
	for ps in pine_specs:
		var pa := ps as Array
		var is_cluster := bool(pa[4])
		var sc := float(pa[2])
		var pos_v := pa[1] as Vector3
		var tint := pa[5] as Color
		var pnode := (
			R28Trees.add_3d_pine_cluster(g, _mats, str(pa[0]), pos_v, sc, float(pa[3]), tint)
			if is_cluster
			else R28Trees.add_3d_pine_tall(g, _mats, str(pa[0]), pos_v, sc, float(pa[3]), tint)
		)
		_record_audit(str(pa[0]), "tree", pos_v, Vector3(3.6 * sc, (7.5 if is_cluster else 8.5) * sc, 3.6 * sc), pos_v.y, pnode)

	# 3. Cliff Vines draping cleanly off Tier 3, Tier 4 & Tier 5 outer ledges (clear of East Conservatory sightline)
	var vine_specs := [
		["MonasteryVine_SW", Vector3(-92.0, CHAPEL_Y - 0.35, -42.75), Vector3(1.18, 1.15, 1.0), 0.0],
		["CloisterVine_SW",  Vector3(-52.0, CHAPEL_Y - 0.35, -43.68), Vector3(1.15, 1.10, 1.0), 0.0],
		["CloisterVine_SE",  Vector3(-24.0, CHAPEL_Y - 0.35, -43.68), Vector3(1.10, 1.05, 1.0), 0.0],
		["ChapelVine_SW",    Vector3( -8.0, CHAPEL_Y - 0.35, -43.68), Vector3(1.15, 1.10, 1.0), 0.0],
		["ChapelVine_SM",    Vector3(  4.0, CHAPEL_Y - 0.35, -43.68), Vector3(1.05, 1.00, 1.0), 0.0],
		["ChimeVine_SE",     Vector3( 96.0, CHAPEL_Y - 0.35, -41.72), Vector3(1.18, 1.15, 1.0), 0.0],
		["SummitVine_WFar",  Vector3(-74.0, SUMMIT_Y - 0.35, -67.68), Vector3(1.18, 1.15, 1.0), 0.0],
		["SummitVine_SW",    Vector3(-34.0, SUMMIT_Y - 0.35, -67.68), Vector3(1.18, 1.15, 1.0), 0.0],
		["SummitVine_SM",    Vector3(-17.0, SUMMIT_Y - 0.35, -67.68), Vector3(1.15, 1.15, 1.0), 0.0],
		["SummitVine_SE",    Vector3( 22.0, SUMMIT_Y - 0.35, -67.68), Vector3(1.20, 1.15, 1.0), 0.0],
		["SummitVine_EFar",  Vector3( 76.0, SUMMIT_Y - 0.35, -67.68), Vector3(1.18, 1.15, 1.0), 0.0],
		["CitadelVine_W",    Vector3(-28.0, CITADEL_Y - 0.35, -113.68), Vector3(1.10, 1.05, 1.0), 0.0],
		["CitadelVine_M",    Vector3(  0.0, CITADEL_Y - 0.35, -113.68), Vector3(1.15, 1.10, 1.0), 0.0],
		["CitadelVine_E",    Vector3( 28.0, CITADEL_Y - 0.35, -113.68), Vector3(1.10, 1.05, 1.0), 0.0],
	]
	for vs in vine_specs:
		var va := vs as Array
		R28Trees.add_3d_cliff_vine(g, _mats, str(va[0]), va[1] as Vector3, va[2] as Vector3, float(va[3]), Color(0.95, 1.0, 0.92))

	# 4. Sunset God-Ray Shafts over Chapel, West Monastery, East Chime, Highlands & Royal Citadel
	var ray_dir := Vector3(0.62, -0.34, -0.71).normalized()
	var ray_specs := [
		["SummitGodRay_Overlook", Vector3(-34.0, 68.0,  -64.0), 26.0, 1.35, 3.85, 0.15],
		["SummitGodRay_Chapel",   Vector3(  2.0, 52.0,  -45.0), 22.0, 1.10, 3.20, 0.15],
		["CloisterGodRay_West",   Vector3(-76.0, 54.0,  -48.0), 24.0, 1.20, 3.50, 0.14],
		["ChimeGodRay_East",      Vector3( 86.0, 54.0,  -50.0), 24.0, 1.20, 3.50, 0.14],
		["CitadelGodRay_Crown",   Vector3( -8.0, 80.0, -114.0), 28.0, 1.45, 4.20, 0.16],
	]
	for rs in ray_specs:
		var ra := rs as Array
		var mi := _mats.add_godray_beam(
			g, str(ra[0]), ra[1] as Vector3,
			float(ra[2]), float(ra[3]), float(ra[4]), ray_dir, float(ra[5])
		)
		if mi != null and mi.material_override is ShaderMaterial:
			_godray_mats.append(mi.material_override as ShaderMaterial)


# ---------------------------------------------------------------------------
# 7. NPCs & Interactive Anchors (12 NPCs & 7 Interact Anchors across Tiers 3, 4, 5)
# ---------------------------------------------------------------------------
func _register_anchors() -> void:
	_npc_anchors = [
		{
			"id": "clara", "name": "圣堂修女 克拉拉", "name_zh": "圣堂修女 克拉拉", "char_key": "clara",
			"role": "晨风圣堂司铎", "service": "", "tier": "+34m",
			"pos": Vector3(15.2, CHAPEL_Y, -49.5), "yaw_deg": -20.0,
			"lines": [
				"愿晨风的暖阳与清脆风铃护佑远行之人。站在这座 +34m 圣堂高台前，五重山城与东西两翼风铃院落尽收眼底呢。",
				"穿过盘山石阶可登上 +46m 三风车高地公园，再沿双神殿阶梯向上便是全新的 +54m 皇家天空观星塔堡垒。",
			],
		},
		{
			"id": "cloister_sister", "name": "回廊修女 艾琳", "name_zh": "回廊修女 艾琳", "char_key": "clara",
			"role": "西回廊司仪", "service": "", "tier": "+34m",
			"pos": Vector3(-34.0, CHAPEL_Y, -54.5), "yaw_deg": -25.0,
			"line": "西圣堂回廊里摆着先民留下来的风铃纪念碑，再往西穿过风铃石门就是西山修道院与钟声庭园了。",
		},
		{
			"id": "abbess", "name": "西山修道院院长 塞西莉亚", "name_zh": "西山修道院院长 塞西莉亚", "char_key": "abbess",
			"role": "西修道院院长", "service": "", "tier": "+34m",
			"pos": Vector3(-88.0, CHAPEL_Y, -51.5), "yaw_deg": 12.0,
			"line": "西山修道院的排钟架终日与山谷西风共鸣，站在草坪前还能远望下方的晨风铃院学术广场呢。",
		},
		{
			"id": "bell_keeper", "name": "守钟修士 马修", "name_zh": "守钟修士 马修", "char_key": "patron_a",
			"role": "东亭守钟人", "service": "", "tier": "+34m",
			"pos": Vector3(51.5, CHAPEL_Y, -54.5), "yaw_deg": -45.0,
			"line": "东礼仪草坪穿过东侧石门就是新扩建的编钟倒影水池园，那里的青铜编钟阁可漂亮了。",
		},
		{
			"id": "chime_keeper", "name": "东亭编钟乐师 悠兰", "name_zh": "东亭编钟乐师 悠兰", "char_key": "chime_keeper",
			"role": "编钟亭乐师", "service": "", "tier": "+34m",
			"pos": Vector3(84.5, CHAPEL_Y, -55.0), "yaw_deg": -30.0,
			"line": "轻风拂过翠绿水池上方的八角编钟亭时，铜铃和下方东崖石剧场的回声会叠成最温柔的和弦。",
		},
		{
			"id": "chapel_pilgrim_a", "name": "圣堂巡礼旅人", "name_zh": "圣堂巡礼旅人", "char_key": "villager_f",
			"role": "祈愿旅人", "service": "", "tier": "+34m",
			"pos": Vector3(-44.0, CHAPEL_Y, -51.0), "yaw_deg": 35.0,
			"line": "从钟楼广场一路走到西回廊、再到西修道院和东编钟水池，这一整层的景色太丰富了！",
		},
		{
			"id": "harold", "name": "风车守望者 哈罗德", "name_zh": "风车守望者 哈罗德", "char_key": "harold",
			"role": "峰顶守望者", "service": "", "tier": "+46m",
			"pos": Vector3(3.2, SUMMIT_Y, -72.0), "yaw_deg": -15.0,
			"lines": [
				"欢迎来到 +46m 三风车峰顶高地！二十二米高的中央巨风车与东西两翼十四米风车日夜守望着五点五倍大扩张的晨风王都。",
				"顺着左右双神殿石阶再往上八米，就是新筑成的 +54m 皇家天空观星塔堡垒啦！",
			],
		},
		{
			"id": "highland_miller", "name": "高地磨坊主 托马斯", "name_zh": "高地磨坊主 托马斯", "char_key": "merchant",
			"role": "西风车技师", "service": "", "tier": "+46m",
			"pos": Vector3(-53.0, SUMMIT_Y, -89.5), "yaw_deg": 25.0,
			"line": "西风车如今搬到开阔的西野花石园中央，风帆离地五米多高，连西谷海湾的风向都看得一清二楚！",
		},
		{
			"id": "wind_watcher", "name": "观风学士 莉迪亚", "name_zh": "观风学士 莉迪亚", "char_key": "villager_f",
			"role": "气象观测员", "service": "", "tier": "+46m",
			"pos": Vector3(52.0, SUMMIT_Y, -80.0), "yaw_deg": -35.0,
			"line": "在东高地石园和野餐长桌旁记下每天云海流向，晚上还能与皇家观星官校准星图呢。",
		},
		{
			"id": "summit_bard", "name": "峰顶诗人 塞巴斯", "name_zh": "峰顶诗人 塞巴斯", "char_key": "bard",
			"role": "云端吟游诗人", "service": "", "tier": "+46m",
			"pos": Vector3(-68.0, SUMMIT_Y, -78.0), "yaw_deg": 20.0,
			"line": "三座山巅风车加上西谷农庄水岸风车四翼同鸣，这才是真正的晨风大王都！",
		},
		{
			"id": "royal_astronomer", "name": "皇家首席观星官 奥瑞安", "name_zh": "皇家首席观星官 奥瑞安", "char_key": "royal_astronomer",
			"role": "皇家观星塔首席", "service": "", "tier": "+54m",
			"pos": Vector3(0.0, CITADEL_Y, -117.5), "yaw_deg": 0.0,
			"lines": [
				"欢迎登临晨风镇最高处——+54m 皇家天空观星塔堡垒！穹顶上方那具镀金黄铜星象仪正随天穹轨迹缓缓运转。",
				"从这里向南极目远眺，十四座城区、东港外海岬角要塞、西谷风车麦田与三百六十度雪峰海湾一览无余。",
			],
		},
		{
			"id": "citadel_guard", "name": "天台近卫骑士 雷恩", "name_zh": "天台近卫骑士 雷恩", "char_key": "sky_guard",
			"role": "观星堡垒近卫", "service": "", "tier": "+54m",
			"pos": Vector3(14.0, CITADEL_Y, -115.5), "yaw_deg": -25.0,
			"line": "左右双石阶直通皇家观星平台，八角主殿和东西双瞭望塔正护卫着晨风天际线。",
		},
	]

	_interact_anchors = [
		{
			"id": "chapel_sanctuary_bell", "kind": "chapel_lore", "name": "晨风圣堂祷告台",
			"label": "[E] 聆听圣堂风铃祷词",
			"pos": Vector3(18.0, CHAPEL_Y, -50.2), "radius": 2.6,
			"line": "彩绘玻璃窗透出琥珀与晴空的微光，圣堂塔楼的风铃随山谷微风清脆作响。",
		},
		{
			"id": "west_cloister_memorial", "kind": "chapel_lore", "name": "西回廊风铃纪念碑",
			"label": "[E] 瞻仰风铃纪念碑",
			"pos": WEST_CLOISTER_CENTER + Vector3(0.0, 0.0, 3.0), "radius": 2.8,
			"line": "碑身刻着建镇先民跨越西峡谷天堑、修筑七孔桥与四风车王都的誓言。",
		},
		{
			"id": "west_monastery_bell_rack", "kind": "chapel_lore", "name": "西修道院排钟架",
			"label": "[E] 敲响西山修道院排钟",
			"pos": Vector3(-88.0, CHAPEL_Y, -47.5), "radius": 2.8,
			"line": "青铜排钟荡出澄澈悠长的余韵，下方铃院广场的学生们抬首致敬。",
		},
		{
			"id": "east_gazebo_overlook", "kind": "chapel_lore", "name": "东亭观星风铃",
			"label": "[E] 摇响八角石亭风铃",
			"pos": EAST_GAZEBO_POS, "radius": 2.8,
			"line": "八角石亭下清风徐来，下方星光植物温室公园与东港灯塔的光芒遥遥相望。",
		},
		{
			"id": "east_chime_reflecting_pool", "kind": "chapel_lore", "name": "编钟倒影水池",
			"label": "[E] 聆听水上编钟回响",
			"pos": Vector3(86.0, CHAPEL_Y, -60.0), "radius": 2.8,
			"line": "清冽池水倒映着夕照金云与青铜编钟，水波与铃声交织成诗。",
		},
		{
			"id": "windmill_summit_plaque", "kind": "summit_lore", "name": "峰顶罗盘观景碑",
			"label": "[E] 查看峰顶三风车全景碑文",
			"pos": Vector3(0.0, SUMMIT_Y, -76.0), "radius": 2.6,
			"line": "石碑刻着：『五重崖城五点五倍大扩张，风帆下缘距高地五米有余，上承皇家观星塔，下贯十四繁华坊市。』",
		},
		{
			"id": "royal_observatory_astrolabe", "kind": "citadel_lore", "name": "皇家黄铜星象浑天仪碑",
			"label": "[E] 观测皇家天体星图",
			"pos": Vector3(0.0, CITADEL_Y, -117.6), "radius": 3.0,
			"line": "镀金铜盘细致镌刻着晨风海湾与四季风向星座，顶端浑天仪双环正迎着暮霞轻旋。",
		},
	]
