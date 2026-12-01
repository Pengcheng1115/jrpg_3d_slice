extends RefCounted
class_name R31BuildingKit

## Round 31 Permanent-Shell Exterior + Isolated Multi-Floor Interior Building Kit.
## - Exterior buildings are 100% static permanent medieval shells with inward-swinging
##   TRUE 3D double doors opening into a warm amber glowing doorway vestibule alcove
##   (ZERO wall sliding, ZERO wall stretching, ZERO black void).
## - Interiors live in isolated multi-floor architectural pockets (Y = -120.0) with:
##   * Arbitrary floors (B1, 1F, 2F) cleanly segmented around stair_openings & atriums
##   * Full 4 perimeter walls above permanent 0.45m wainscot base curbs
##   * Sunlit afternoon sky & warm town window backdrops (0.38m behind glass)
##   * Full vaulted/coffered ceiling_grp with rafters, tie beams, skylights & camera collider
##   * TRUE 3D interior exit double door on 1F South wall with sunlit exit alcove
##   * Pure visibility-only Mode A (overhead) / Mode B (free_3d) switching.

const R27Props3D: GDScript = preload("res://scripts/round27_nextgen/r27_prop_3d_library.gd")

const LAYER_WALKABLE: int = 1
const LAYER_SOLID: int = 2
const LAYER_GUARDRAIL: int = 32
const LAYER_CAMERA_WALL: int = 128

const WALL_T: float = 0.36
const WAINSCOT_H: float = 0.45
const CUTCAP_H: float = 0.06
const FLOOR_PLINTH_Y: float = 0.12
const FLOOR_SLAB_T: float = 0.24

const DOOR_TRIGGER_DIST: float = 3.30
const DOOR_RELEASE_DIST: float = 4.60
const DOOR_OPEN_SEC: float = 0.26
const DOOR_CLOSE_SEC: float = 0.32
const EXIT_DOOR_TRIGGER_DIST: float = 3.00
const EXIT_DOOR_RELEASE_DIST: float = 4.20


# ---------------------------------------------------------------------------
# Internal Parsing & Geometry Helpers
# ---------------------------------------------------------------------------
static func _to_vec3(v: Variant, def_v: Vector3) -> Vector3:
	if v is Vector3:
		return v as Vector3
	if v is Array and (v as Array).size() >= 3:
		var a: Array = v as Array
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return def_v


static func _to_vec2(v: Variant, def_v: Vector2) -> Vector2:
	if v is Vector2:
		return v as Vector2
	if v is Array and (v as Array).size() >= 2:
		var a: Array = v as Array
		return Vector2(float(a[0]), float(a[1]))
	return def_v


static func _to_rect2(v: Variant) -> Rect2:
	if v is Rect2:
		return v as Rect2
	if v is Array and (v as Array).size() >= 4:
		var a: Array = v as Array
		return Rect2(float(a[0]), float(a[1]), float(a[2]), float(a[3]))
	if v is Dictionary:
		var d: Dictionary = v as Dictionary
		if d.has("x") and d.has("z"):
			return Rect2(float(d.get("x", 0.0)), float(d.get("z", 0.0)), float(d.get("w", 0.0)), float(d.get("d", 0.0)))
		if d.has("x0") and d.has("x1"):
			var x0: float = float(d.get("x0", 0.0))
			var z0: float = float(d.get("z0", 0.0))
			return Rect2(x0, z0, float(d.get("x1", x0)) - x0, float(d.get("z1", z0)) - z0)
		return Rect2(float(d.get("x", 0.0)), float(d.get("y", 0.0)), float(d.get("w", 0.0)), float(d.get("h", 0.0)))
	return Rect2()


static func _normalize_wall_side(raw_side: String) -> String:
	var s: String = raw_side.to_lower().strip_edges()
	match s:
		"back", "n", "north":
			return "north"
		"front", "s", "south":
			return "south"
		"left", "w", "west":
			return "west"
		"right", "e", "east":
			return "east"
	return "north"


static func _make_body(parent: Node3D, bname: String, layer_bits: int, mats: R30Materials) -> StaticBody3D:
	var sb: StaticBody3D = StaticBody3D.new()
	sb.name = bname
	sb.collision_layer = layer_bits
	sb.collision_mask = 0
	parent.add_child(sb)
	mats.mark_no_batch(sb)
	return sb


static func _add_col_shape(
	body: StaticBody3D,
	cname: String,
	local_center: Vector3,
	size: Vector3,
	rot_deg: Vector3 = Vector3.ZERO
) -> void:
	if body == null:
		return
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.name = cname
	var bx: BoxShape3D = BoxShape3D.new()
	bx.size = Vector3(maxf(0.04, size.x), maxf(0.04, size.y), maxf(0.04, size.z))
	cs.shape = bx
	cs.position = local_center
	cs.rotation_degrees = rot_deg
	body.add_child(cs)


static func _add_cyl_col_shape(
	body: StaticBody3D,
	cname: String,
	local_center: Vector3,
	radius: float,
	height: float
) -> void:
	if body == null:
		return
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.name = cname
	var cy: CylinderShape3D = CylinderShape3D.new()
	cy.radius = maxf(0.04, radius)
	cy.height = maxf(0.04, height)
	cs.shape = cy
	cs.position = local_center
	body.add_child(cs)


static func _add_vis_box(
	parent: Node3D,
	mats: R30Materials,
	bname: String,
	local_center: Vector3,
	size: Vector3,
	tex_key: String,
	tile_m: float = 3.5,
	tint: Color = Color.WHITE,
	rot_y_deg: float = 0.0,
	static_batch: bool = true,
	cutaway_mat: bool = false,
	emissive: float = 0.0,
	cast_shadow: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = bname
	if cutaway_mat or emissive > 0.001:
		var m: ShaderMaterial = (
			mats.get_cutaway_world_mat(tex_key, Vector2.ONE, tint, false, emissive)
			if cutaway_mat
			else mats.get_world_mat(tex_key, Vector2.ONE, tint, false, false, emissive)
		)
		mi.mesh = mats._build_uv_box_mesh(size, maxf(0.25, tile_m), maxf(0.25, tile_m), m)
	else:
		mi.mesh = mats.make_box_mesh(size, tex_key, tile_m, tint)
	mi.position = local_center
	mi.rotation_degrees.y = rot_y_deg
	mi.cast_shadow = cast_shadow
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	mats._register_mesh_for_batch(mi, static_batch)
	return mi


static func _emit_quad(
	st: SurfaceTool,
	p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3,
	nrm: Vector3,
	u0: Vector2, u1: Vector2, u2: Vector2, u3: Vector2
) -> void:
	st.set_normal(nrm)
	st.set_uv(u0)
	st.add_vertex(p0)
	st.set_normal(nrm)
	st.set_uv(u1)
	st.add_vertex(p1)
	st.set_normal(nrm)
	st.set_uv(u2)
	st.add_vertex(p2)
	st.set_normal(nrm)
	st.set_uv(u0)
	st.add_vertex(p0)
	st.set_normal(nrm)
	st.set_uv(u2)
	st.add_vertex(p2)
	st.set_normal(nrm)
	st.set_uv(u3)
	st.add_vertex(p3)


static func _emit_tri(
	st: SurfaceTool,
	p0: Vector3, p1: Vector3, p2: Vector3,
	nrm: Vector3,
	u0: Vector2, u1: Vector2, u2: Vector2
) -> void:
	st.set_normal(nrm)
	st.set_uv(u0)
	st.add_vertex(p0)
	st.set_normal(nrm)
	st.set_uv(u1)
	st.add_vertex(p1)
	st.set_normal(nrm)
	st.set_uv(u2)
	st.add_vertex(p2)


static func _append_box_uv(st: SurfaceTool, center: Vector3, size: Vector3, tile_m: float, one_to_one: bool = false) -> void:
	var hx: float = maxf(0.002, size.x * 0.5)
	var hy: float = maxf(0.002, size.y * 0.5)
	var hz: float = maxf(0.002, size.z * 0.5)
	var st_m: float = maxf(0.15, tile_m)
	var ux: float = 1.0 if one_to_one else (size.x / st_m)
	var uy: float = 1.0 if one_to_one else (size.y / st_m)
	var uz: float = 1.0 if one_to_one else (size.z / st_m)

	var c: Array[Vector3] = [
		center + Vector3(-hx, -hy, -hz),
		center + Vector3( hx, -hy, -hz),
		center + Vector3( hx,  hy, -hz),
		center + Vector3(-hx,  hy, -hz),
		center + Vector3(-hx, -hy,  hz),
		center + Vector3( hx, -hy,  hz),
		center + Vector3( hx,  hy,  hz),
		center + Vector3(-hx,  hy,  hz),
	]
	_emit_quad(st, c[5], c[6], c[2], c[1], Vector3(1, 0, 0), Vector2(0.0, uy), Vector2(0.0, 0.0), Vector2(uz, 0.0), Vector2(uz, uy))
	_emit_quad(st, c[0], c[3], c[7], c[4], Vector3(-1, 0, 0), Vector2(0.0, uy), Vector2(0.0, 0.0), Vector2(uz, 0.0), Vector2(uz, uy))
	_emit_quad(st, c[3], c[2], c[6], c[7], Vector3(0, 1, 0), Vector2(0.0, 0.0), Vector2(ux, 0.0), Vector2(ux, uz), Vector2(0.0, uz))
	_emit_quad(st, c[4], c[5], c[1], c[0], Vector3(0, -1, 0), Vector2(0.0, 0.0), Vector2(ux, 0.0), Vector2(ux, uz), Vector2(0.0, uz))
	_emit_quad(st, c[4], c[7], c[6], c[5], Vector3(0, 0, 1), Vector2(0.0, uy), Vector2(0.0, 0.0), Vector2(ux, 0.0), Vector2(ux, uy))
	_emit_quad(st, c[1], c[2], c[3], c[0], Vector3(0, 0, -1), Vector2(0.0, uy), Vector2(0.0, 0.0), Vector2(ux, 0.0), Vector2(ux, uy))


static func _append_box_uv_rot90(st: SurfaceTool, center: Vector3, size: Vector3, tile_m: float, v_off: float = 0.0) -> void:
	var hx: float = maxf(0.002, size.x * 0.5)
	var hy: float = maxf(0.002, size.y * 0.5)
	var hz: float = maxf(0.002, size.z * 0.5)
	var st_m: float = maxf(0.15, tile_m)
	var ux: float = size.x / st_m
	var uy: float = size.y / st_m
	var uz: float = size.z / st_m

	var c: Array[Vector3] = [
		center + Vector3(-hx, -hy, -hz),
		center + Vector3( hx, -hy, -hz),
		center + Vector3( hx,  hy, -hz),
		center + Vector3(-hx,  hy, -hz),
		center + Vector3(-hx, -hy,  hz),
		center + Vector3( hx, -hy,  hz),
		center + Vector3( hx,  hy,  hz),
		center + Vector3(-hx,  hy,  hz),
	]
	_emit_quad(st, c[5], c[6], c[2], c[1], Vector3(1, 0, 0), Vector2(0.0, v_off), Vector2(uy, v_off), Vector2(uy, v_off + uz), Vector2(0.0, v_off + uz))
	_emit_quad(st, c[0], c[3], c[7], c[4], Vector3(-1, 0, 0), Vector2(0.0, v_off), Vector2(uy, v_off), Vector2(uy, v_off + uz), Vector2(0.0, v_off + uz))
	_emit_quad(st, c[3], c[2], c[6], c[7], Vector3(0, 1, 0), Vector2(0.0, 0.0), Vector2(ux, 0.0), Vector2(ux, uz), Vector2(0.0, uz))
	_emit_quad(st, c[4], c[5], c[1], c[0], Vector3(0, -1, 0), Vector2(0.0, 0.0), Vector2(ux, 0.0), Vector2(ux, uz), Vector2(0.0, uz))
	_emit_quad(st, c[4], c[7], c[6], c[5], Vector3(0, 0, 1), Vector2(0.0, v_off), Vector2(uy, v_off), Vector2(uy, v_off + ux), Vector2(0.0, v_off + ux))
	_emit_quad(st, c[1], c[2], c[3], c[0], Vector3(0, 0, -1), Vector2(0.0, v_off), Vector2(uy, v_off), Vector2(uy, v_off + ux), Vector2(0.0, v_off + ux))


static func _commit_st_mesh(
	parent: Node3D,
	mats: R30Materials,
	mname: String,
	st: SurfaceTool,
	tex_key: String,
	tint: Color,
	static_batch: bool,
	cutaway_mat: bool,
	emissive: float = 0.0,
	cast_shadow: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
) -> MeshInstance3D:
	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	var mat: ShaderMaterial = (
		mats.get_cutaway_world_mat(tex_key, Vector2.ONE, tint, false, emissive)
		if cutaway_mat
		else mats.get_world_mat(tex_key, Vector2.ONE, tint, false, false, emissive)
	)
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = mname
	mi.mesh = mesh
	mi.cast_shadow = cast_shadow
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	mats._register_mesh_for_batch(mi, static_batch)
	return mi


static func _build_wall_band_mesh(
	parent: Node3D,
	mats: R30Materials,
	bname: String,
	local_center: Vector3,
	size: Vector3,
	along_x: bool,
	rs0: float,
	rs1: float,
	uy0: float,
	uy1: float,
	base_h: float,
	wall_h: float,
	split_ys: Array[float],
	s_min: float,
	wall_tex: String,
	static_batch: bool,
	cutaway_mat: bool,
	tint: Color = Color.WHITE
) -> MeshInstance3D:
	var hx: float = maxf(0.002, size.x * 0.5)
	var hy: float = maxf(0.002, size.y * 0.5)
	var hz: float = maxf(0.002, size.z * 0.5)
	var y_mid: float = (uy0 + uy1) * 0.5
	var tile_m: float = 3.8
	var u0: float = (rs0 - s_min) / tile_m
	var u1: float = (rs1 - s_min) / tile_m
	var uz: float = (size.z if along_x else size.x) / tile_m
	var clean_border_band: bool = (wall_tex == "plaster_timber_cream")

	var tiers: Array[float] = [base_h]
	for sy: float in split_ys:
		if sy > base_h + 0.8 and sy < wall_h - 0.8:
			tiers.append(sy)
	tiers.append(wall_h)
	tiers.sort()

	var y_bands: Array[Array] = []
	if clean_border_band and tiers.size() >= 3:
		for ti: int in range(tiers.size() - 1):
			var t_lo: float = tiers[ti]
			var t_hi: float = tiers[ti + 1]
			var lo_w: float = maxf(uy0, t_lo)
			var hi_w: float = minf(uy1, t_hi)
			if hi_w - lo_w > 0.002:
				y_bands.append([lo_w, hi_w, t_lo, t_hi])
	else:
		y_bands.append([uy0, uy1, base_h, wall_h])

	var v_map: Callable = func(y_val: float, tier_lo: float, tier_hi: float) -> float:
		if clean_border_band:
			var t: float = clampf((y_val - tier_lo) / maxf(1.0, tier_hi - tier_lo), 0.0, 1.0)
			return lerpf(0.86, 0.14, t)
		return (wall_h - y_val) / tile_m

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for yb: Array in y_bands:
		var lo_w: float = float(yb[0])
		var hi_w: float = float(yb[1])
		var y_lo: float = lo_w - y_mid
		var y_hi: float = hi_w - y_mid
		var v_bot: float = v_map.call(lo_w, float(yb[2]), float(yb[3])) as float
		var v_top: float = v_map.call(hi_w, float(yb[2]), float(yb[3])) as float
		var b0: Vector3 = Vector3(-hx, y_lo, -hz)
		var b1: Vector3 = Vector3( hx, y_lo, -hz)
		var b2: Vector3 = Vector3( hx, y_hi, -hz)
		var b3: Vector3 = Vector3(-hx, y_hi, -hz)
		var b4: Vector3 = Vector3(-hx, y_lo,  hz)
		var b5: Vector3 = Vector3( hx, y_lo,  hz)
		var b6: Vector3 = Vector3( hx, y_hi,  hz)
		var b7: Vector3 = Vector3(-hx, y_hi,  hz)
		if along_x:
			_emit_quad(st, b4, b7, b6, b5, Vector3(0, 0, 1), Vector2(u0, v_bot), Vector2(u0, v_top), Vector2(u1, v_top), Vector2(u1, v_bot))
			_emit_quad(st, b1, b2, b3, b0, Vector3(0, 0, -1), Vector2(u0, v_bot), Vector2(u0, v_top), Vector2(u1, v_top), Vector2(u1, v_bot))
			_emit_quad(st, b5, b6, b2, b1, Vector3(1, 0, 0), Vector2(0.15, v_bot), Vector2(0.15, v_top), Vector2(0.15 + uz, v_top), Vector2(0.15 + uz, v_bot))
			_emit_quad(st, b0, b3, b7, b4, Vector3(-1, 0, 0), Vector2(0.15, v_bot), Vector2(0.15, v_top), Vector2(0.15 + uz, v_top), Vector2(0.15 + uz, v_bot))
		else:
			_emit_quad(st, b5, b6, b2, b1, Vector3(1, 0, 0), Vector2(u1, v_bot), Vector2(u1, v_top), Vector2(u0, v_top), Vector2(u0, v_bot))
			_emit_quad(st, b0, b3, b7, b4, Vector3(-1, 0, 0), Vector2(u0, v_bot), Vector2(u0, v_top), Vector2(u1, v_top), Vector2(u1, v_bot))
			_emit_quad(st, b4, b7, b6, b5, Vector3(0, 0, 1), Vector2(0.15, v_bot), Vector2(0.15, v_top), Vector2(0.15 + uz, v_top), Vector2(0.15 + uz, v_bot))
			_emit_quad(st, b1, b2, b3, b0, Vector3(0, 0, -1), Vector2(0.15, v_bot), Vector2(0.15, v_top), Vector2(0.15 + uz, v_top), Vector2(0.15 + uz, v_bot))

	var ct0: Vector3 = Vector3(-hx,  hy, -hz)
	var ct1: Vector3 = Vector3( hx,  hy, -hz)
	var ct2: Vector3 = Vector3( hx,  hy,  hz)
	var ct3: Vector3 = Vector3(-hx,  hy,  hz)
	var cb0: Vector3 = Vector3(-hx, -hy, -hz)
	var cb1: Vector3 = Vector3( hx, -hy, -hz)
	var cb2: Vector3 = Vector3( hx, -hy,  hz)
	var cb3: Vector3 = Vector3(-hx, -hy,  hz)
	var cv0: float = 0.25 if clean_border_band else 0.0
	var cv1: float = 0.35 if clean_border_band else (size.z / tile_m)
	_emit_quad(st, ct0, ct1, ct2, ct3, Vector3(0, 1, 0), Vector2(0.0, cv0), Vector2(size.x / tile_m, cv0), Vector2(size.x / tile_m, cv1), Vector2(0.0, cv1))
	_emit_quad(st, cb3, cb2, cb1, cb0, Vector3(0, -1, 0), Vector2(0.0, cv0), Vector2(size.x / tile_m, cv0), Vector2(size.x / tile_m, cv1), Vector2(0.0, cv1))

	var mi: MeshInstance3D = _commit_st_mesh(parent, mats, bname, st, wall_tex, tint, static_batch, cutaway_mat)
	mi.position = local_center
	return mi


# ---------------------------------------------------------------------------
# Shared Light-Tight TRUE 3D Architectural Double-Leaf Door & Stone Surround
# ---------------------------------------------------------------------------
static func _build_3d_door_leaf(
	piv: Node3D,
	mats: R30Materials,
	leaf_prefix: String,
	side_sign: float,
	leaf_w: float,
	leaf_h: float,
	door_style: String,
	static_batch: bool,
	cutaway_mat: bool
) -> void:
	var x_center: float = side_sign * (leaf_w * 0.5)
	var y_bot: float = 0.018
	var h_span: float = maxf(1.80, leaf_h)
	var y_top: float = y_bot + h_span

	var oak_tint: Color = Color(0.84, 0.66, 0.48)
	var frame_tint: Color = Color(0.90, 0.84, 0.78)
	var iron_tint: Color = Color(0.24, 0.26, 0.30)
	var brass_tint: Color = Color(1.30, 1.00, 0.42)
	if door_style == "cottage":
		oak_tint = Color(0.98, 0.80, 0.58)
		frame_tint = Color(0.94, 0.86, 0.76)
	elif door_style == "cathedral":
		oak_tint = Color(0.68, 0.50, 0.37)
		frame_tint = Color(0.74, 0.66, 0.58)
	elif door_style == "smithy":
		oak_tint = Color(0.50, 0.44, 0.40)
		frame_tint = Color(0.66, 0.62, 0.60)
		brass_tint = Color(1.16, 0.90, 0.42)

	var stile_w: float = clampf(leaf_w * 0.175, 0.160, 0.21)
	var rail_bot_h: float = 0.22
	var rail_mid_h: float = 0.14
	var rail_top_h: float = 0.18
	var inner_w: float = maxf(0.25, leaf_w - stile_w * 2.0)

	var has_cottage_glass: bool = (door_style == "cottage")
	var win_y0: float = y_bot + h_span * 0.52
	var win_y1: float = y_top - rail_top_h - 0.08
	var win_w: float = inner_w + 0.024
	var win_h: float = maxf(0.32, (win_y1 - win_y0) + 0.024)

	var plank_y0: float = y_bot + 0.08
	var plank_y1: float = (win_y0 - 0.08) if has_cottage_glass else (y_top - 0.08)
	var plank_h: float = maxf(0.45, plank_y1 - plank_y0)
	var st_planks: SurfaceTool = SurfaceTool.new()
	st_planks.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plank_cols: int = 4
	var seam_g: float = 0.010
	var p_w: float = (inner_w - 0.010 - seam_g * float(plank_cols - 1)) / float(plank_cols)
	var p_start: float = stile_w + 0.005
	for pi: int in range(plank_cols):
		var px_local: float = p_start + p_w * 0.5 + float(pi) * (p_w + seam_g)
		var px: float = side_sign * px_local
		_append_box_uv_rot90(st_planks, Vector3(px, plank_y0 + plank_h * 0.5, 0.0), Vector3(p_w, plank_h, 0.080), 0.72, float(pi) * 0.23)
	_append_box_uv_rot90(st_planks, Vector3(x_center, plank_y0 + plank_h * 0.5, 0.0), Vector3(inner_w + 0.05, plank_h, 0.036), 0.72, 0.11)
	_commit_st_mesh(piv, mats, leaf_prefix + "_Planks", st_planks, "wood_planks_oak", oak_tint, static_batch, cutaway_mat)

	if has_cottage_glass:
		var st_glass: SurfaceTool = SurfaceTool.new()
		st_glass.begin(Mesh.PRIMITIVE_TRIANGLES)
		_append_box_uv(st_glass, Vector3(x_center, (win_y0 + win_y1) * 0.5, 0.0), Vector3(win_w, win_h, 0.030), 1.0, true)
		_commit_st_mesh(
			piv, mats, leaf_prefix + "_Glass", st_glass, "window_warm_leaded",
			Color(1.06, 1.02, 0.95), static_batch, cutaway_mat, 0.42,
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)

		var st_mull: SurfaceTool = SurfaceTool.new()
		st_mull.begin(Mesh.PRIMITIVE_TRIANGLES)
		_append_box_uv(st_mull, Vector3(x_center, (win_y0 + win_y1) * 0.5, 0.0), Vector3(0.055, win_h, 0.076), 0.6)
		var mull_left_w: float = maxf(0.08, (win_w - 0.055) * 0.5)
		_append_box_uv(st_mull, Vector3(x_center - (0.0275 + mull_left_w * 0.5), (win_y0 + win_y1) * 0.5, 0.0), Vector3(mull_left_w, 0.050, 0.076), 0.6)
		_append_box_uv(st_mull, Vector3(x_center + (0.0275 + mull_left_w * 0.5), (win_y0 + win_y1) * 0.5, 0.0), Vector3(mull_left_w, 0.050, 0.076), 0.6)
		_commit_st_mesh(piv, mats, leaf_prefix + "_WindowMullions", st_mull, "timber_beam_dark", frame_tint, static_batch, cutaway_mat)

	var st_frame: SurfaceTool = SurfaceTool.new()
	st_frame.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x_hinge_stile: float = side_sign * (stile_w * 0.5)
	var x_meet_stile: float = side_sign * (leaf_w - stile_w * 0.5)
	_append_box_uv(st_frame, Vector3(x_hinge_stile, y_bot + h_span * 0.5, 0.0), Vector3(stile_w, h_span, 0.130), 1.2)
	_append_box_uv(st_frame, Vector3(x_meet_stile, y_bot + h_span * 0.5, 0.0), Vector3(stile_w, h_span, 0.130), 1.2)
	_append_box_uv(st_frame, Vector3(x_center, y_bot + rail_bot_h * 0.5, 0.0), Vector3(inner_w, rail_bot_h, 0.130), 1.2)
	_append_box_uv(st_frame, Vector3(x_center, y_top - rail_top_h * 0.5, 0.0), Vector3(inner_w, rail_top_h, 0.130), 1.2)
	var mid_rail_y: float = (win_y0 - rail_mid_h * 0.5) if has_cottage_glass else (y_bot + h_span * 0.44)
	_append_box_uv(st_frame, Vector3(x_center, mid_rail_y, 0.0), Vector3(inner_w, rail_mid_h, 0.130), 1.2)
	if has_cottage_glass:
		_append_box_uv(st_frame, Vector3(x_center, win_y1 + 0.0425, 0.0), Vector3(inner_w, 0.085, 0.130), 1.0)
	elif door_style == "cathedral":
		var rib_base_y: float = mid_rail_y + rail_mid_h * 0.5
		var rib_top_y: float = y_top - rail_top_h
		var rib_h: float = maxf(0.40, rib_top_y - rib_base_y)
		var rib_x0: float = side_sign * (stile_w + 0.06)
		var rib_x1: float = side_sign * (leaf_w - stile_w - 0.06)
		_append_box_uv(st_frame, Vector3(rib_x0, rib_base_y + rib_h * 0.32, 0.0), Vector3(0.065, rib_h * 0.64, 0.126), 1.0)
		_append_box_uv(st_frame, Vector3(rib_x1, rib_base_y + rib_h * 0.32, 0.0), Vector3(0.065, rib_h * 0.64, 0.126), 1.0)
		var arch_y: float = rib_base_y + rib_h * 0.80
		_append_box_uv(st_frame, Vector3(x_center, arch_y, 0.0), Vector3(maxf(0.18, inner_w - 0.14), 0.075, 0.128), 1.0)
	if side_sign > 0.0:
		_append_box_uv(st_frame, Vector3(leaf_w + 0.008, y_bot + h_span * 0.5, 0.0), Vector3(0.096, h_span, 0.178), 1.2)
	_commit_st_mesh(piv, mats, leaf_prefix + "_Frame", st_frame, "timber_beam_dark", frame_tint, static_batch, cutaway_mat)

	var st_iron: SurfaceTool = SurfaceTool.new()
	st_iron.begin(Mesh.PRIMITIVE_TRIANGLES)
	var strap_heights: Array[float] = [y_bot + 0.37, y_bot + h_span * 0.50, y_top - 0.36]
	if has_cottage_glass:
		strap_heights = [y_bot + 0.37, mid_rail_y - 0.01, y_top - 0.13]
	var strap_len: float = clampf(leaf_w * 0.65, 0.38, leaf_w - 0.24)
	var strap_h: float = 0.082 if door_style == "smithy" else 0.068
	var strap_body_len: float = maxf(0.22, strap_len - 0.06)
	var strap_cx: float = side_sign * (0.090 + strap_body_len * 0.5)

	for sh_i: int in range(strap_heights.size()):
		var sy: float = strap_heights[sh_i]
		_append_box_uv(st_iron, Vector3(side_sign * 0.068, sy, 0.0), Vector3(0.044, strap_h + 0.04, 0.185), 0.6)
		_append_box_uv(st_iron, Vector3(strap_cx, sy, 0.0), Vector3(strap_body_len, strap_h, 0.175), 0.6)
		var tip_x: float = side_sign * (0.090 + strap_body_len + 0.04)
		_append_box_uv(st_iron, Vector3(tip_x, sy, 0.0), Vector3(0.08, strap_h * 1.45, 0.175), 0.6)
		for ri: int in range(3):
			var rx_local: float = 0.150 + float(ri) * ((strap_body_len - 0.10) * 0.5)
			_append_box_uv(st_iron, Vector3(side_sign * rx_local, sy, 0.0), Vector3(0.042, 0.042, 0.220), 0.4)

	if door_style == "smithy":
		var plate_w: float = clampf(leaf_w * 0.22, 0.16, 0.24)
		var plate_h: float = 0.20
		var p_bot_y: float = y_bot + 0.13
		var p_top_y: float = y_top - 0.12
		var plate_cx: float = side_sign * (leaf_w - 0.068 - plate_w * 0.5)
		_append_box_uv(st_iron, Vector3(plate_cx, p_bot_y, 0.0), Vector3(plate_w, plate_h, 0.175), 0.5)
		_append_box_uv(st_iron, Vector3(plate_cx, p_top_y, 0.0), Vector3(plate_w, plate_h * 0.90, 0.175), 0.5)
		for p_sgn: float in [-1.0, 1.0]:
			_append_box_uv(st_iron, Vector3(plate_cx + p_sgn * plate_w * 0.28, p_bot_y, 0.0), Vector3(0.038, 0.038, 0.220), 0.4)
			_append_box_uv(st_iron, Vector3(plate_cx + p_sgn * plate_w * 0.28, p_top_y, 0.0), Vector3(0.038, 0.038, 0.220), 0.4)

	_commit_st_mesh(piv, mats, leaf_prefix + "_Iron", st_iron, "curb_stone", iron_tint, static_batch, cutaway_mat)

	var st_brass: SurfaceTool = SurfaceTool.new()
	st_brass.begin(Mesh.PRIMITIVE_TRIANGLES)
	var handle_x: float = side_sign * (leaf_w - clampf(stile_w * 0.62, 0.098, 0.128))
	var handle_y: float = y_bot + clampf(h_span * 0.39, 0.95, 1.25)
	_append_box_uv(st_brass, Vector3(handle_x, handle_y, 0.0), Vector3(0.072, 0.24, 0.175), 0.4)
	for f_sgn: float in [-1.0, 1.0]:
		_append_box_uv(st_brass, Vector3(handle_x, handle_y + 0.04, f_sgn * 0.105), Vector3(0.045, 0.045, 0.036), 0.3)
		_append_box_uv(st_brass, Vector3(handle_x, handle_y - 0.06, f_sgn * 0.132), Vector3(0.115, 0.028, 0.028), 0.3)
		_append_box_uv(st_brass, Vector3(handle_x - 0.048, handle_y - 0.01, f_sgn * 0.132), Vector3(0.024, 0.082, 0.028), 0.3)
		_append_box_uv(st_brass, Vector3(handle_x + 0.048, handle_y - 0.01, f_sgn * 0.132), Vector3(0.024, 0.082, 0.028), 0.3)

	if door_style == "cathedral":
		var crest_y: float = mid_rail_y + (y_top - rail_top_h - mid_rail_y) * 0.48
		_append_box_uv(st_brass, Vector3(x_center, crest_y, 0.0), Vector3(0.065, 0.42, 0.128), 0.4)
		_append_box_uv(st_brass, Vector3(x_center - 0.105, crest_y + 0.06, 0.0), Vector3(0.145, 0.062, 0.128), 0.4)
		_append_box_uv(st_brass, Vector3(x_center + 0.105, crest_y + 0.06, 0.0), Vector3(0.145, 0.062, 0.128), 0.4)
		_append_box_uv(st_brass, Vector3(x_center, crest_y + 0.06, 0.0), Vector3(0.11, 0.11, 0.175), 0.4)

	_commit_st_mesh(piv, mats, leaf_prefix + "_Brass", st_brass, "plaster_warm_ochre", brass_tint, static_batch, cutaway_mat)


static func _build_3d_portal_surround(
	vis_parent: Node3D,
	solid_body: StaticBody3D,
	mats: R30Materials,
	pname: String,
	local_base_center: Vector3,
	width_m: float,
	height_m: float,
	door_style: String,
	static_batch: bool,
	cutaway_mat: bool,
	wall_thick: float = WALL_T
) -> void:
	var jamb_w: float = 0.20
	var jamb_d: float = wall_thick + 0.14
	var jamb_h: float = height_m - 0.05
	var jamb_tex: String = "curb_stone" if door_style != "smithy" else "stone_foundation"
	var jamb_tint: Color = Color(1.04, 1.00, 0.94) if door_style == "cathedral" else (Color(0.76, 0.76, 0.80) if door_style == "smithy" else Color(0.96, 0.93, 0.88))
	var lintel_tex: String = "curb_stone" if door_style == "cathedral" else "timber_beam_dark"
	var lintel_tint: Color = jamb_tint if door_style == "cathedral" else Color.WHITE

	for sgn: float in [-1.0, 1.0]:
		var jx: float = local_base_center.x + sgn * (width_m * 0.5 - jamb_w * 0.5)
		var jz: float = local_base_center.z
		var j_tag: String = "L" if sgn < 0.0 else "R"
		var st_jamb: SurfaceTool = SurfaceTool.new()
		st_jamb.begin(Mesh.PRIMITIVE_TRIANGLES)
		_append_box_uv(st_jamb, Vector3(jx, local_base_center.y + jamb_h * 0.5, jz), Vector3(jamb_w, jamb_h, jamb_d), 1.8)
		_append_box_uv(st_jamb, Vector3(jx, local_base_center.y + 0.17, jz), Vector3(jamb_w + 0.07, 0.30, jamb_d + 0.08), 1.4)
		_append_box_uv(st_jamb, Vector3(jx, local_base_center.y + height_m - 0.125, jz), Vector3(jamb_w + 0.08, 0.23, jamb_d + 0.08), 1.4)
		_commit_st_mesh(vis_parent, mats, "%s_StoneJamb%s" % [pname, j_tag], st_jamb, jamb_tex, jamb_tint, static_batch, cutaway_mat)

		if solid_body != null:
			_add_col_shape(
				solid_body, "%s_JambCol_%d" % [pname, int(sgn)],
				Vector3(jx + sgn * 0.06, local_base_center.y + height_m * 0.5, jz),
				Vector3(jamb_w + 0.28, height_m, jamb_d + 0.12)
			)

	var st_arch: SurfaceTool = SurfaceTool.new()
	st_arch.begin(Mesh.PRIMITIVE_TRIANGLES)
	var key_bot_y: float = local_base_center.y + height_m + 0.06
	var key_top_y: float = local_base_center.y + height_m + (0.63 if door_style == "cathedral" else 0.55)
	_append_box_uv(st_arch, Vector3(local_base_center.x, (key_bot_y + key_top_y) * 0.5, local_base_center.z), Vector3(0.34, key_top_y - key_bot_y, wall_thick + 0.34), 1.2)
	for vs_sgn: float in [-1.0, 1.0]:
		var vx1: float = local_base_center.x + vs_sgn * (width_m * 0.22)
		var vx2: float = local_base_center.x + vs_sgn * (width_m * 0.40)
		var v1_bot: float = local_base_center.y + height_m + 0.07
		var v1_top: float = local_base_center.y + height_m + 0.51
		var v2_bot: float = local_base_center.y + height_m + 0.09
		var v2_top: float = local_base_center.y + height_m + 0.41
		_append_box_uv(st_arch, Vector3(vx1, (v1_bot + v1_top) * 0.5, local_base_center.z), Vector3(0.28, v1_top - v1_bot, wall_thick + 0.28), 1.2)
		_append_box_uv(st_arch, Vector3(vx2, (v2_bot + v2_top) * 0.5, local_base_center.z), Vector3(0.26, v2_top - v2_bot, wall_thick + 0.28), 1.2)

	if door_style == "cathedral":
		_append_box_uv(st_arch, Vector3(local_base_center.x, local_base_center.y + height_m + 0.65, local_base_center.z), Vector3(width_m * 0.58, 0.20, wall_thick + 0.16), 1.5)
		_append_box_uv(st_arch, Vector3(local_base_center.x, local_base_center.y + height_m + 0.88, local_base_center.z), Vector3(0.20, 0.26, wall_thick + 0.24), 1.2)

	var clear_w_portal: float = maxf(0.80, width_m - jamb_w * 2.0)
	_commit_st_mesh(vis_parent, mats, pname + "_StoneArchTop", st_arch, jamb_tex, jamb_tint, static_batch, cutaway_mat)

	# Separate threshold sill kept strictly below fy + 0.025m (no COL2) and >= 0.020m proud of y=0 (no ZF2!)
	var st_thresh: SurfaceTool = SurfaceTool.new()
	st_thresh.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_box_uv(st_thresh, Vector3(local_base_center.x, local_base_center.y - 0.008, local_base_center.z), Vector3(clear_w_portal, 0.056, wall_thick + 0.10), 1.4)
	_commit_st_mesh(vis_parent, mats, pname + "_ThresholdSill", st_thresh, jamb_tex, jamb_tint, static_batch, cutaway_mat)

	var st_lintel: SurfaceTool = SurfaceTool.new()
	st_lintel.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_box_uv(st_lintel, Vector3(local_base_center.x, local_base_center.y + height_m + 0.16, local_base_center.z), Vector3(width_m + 0.34, 0.26, wall_thick + 0.16), 1.8)
	_append_box_uv(st_lintel, Vector3(local_base_center.x, local_base_center.y + height_m + 0.37, local_base_center.z), Vector3(width_m + 0.52, 0.16, wall_thick + 0.22), 1.8)
	_append_box_uv(st_lintel, Vector3(local_base_center.x, local_base_center.y + height_m - 0.070, local_base_center.z), Vector3(maxf(0.40, clear_w_portal - 0.12), 0.060, wall_thick + 0.08), 1.4)
	_commit_st_mesh(vis_parent, mats, pname + "_PortalLintel", st_lintel, lintel_tex, lintel_tint, static_batch, cutaway_mat)


# ---------------------------------------------------------------------------
# Reusable 5-Face Woven Rug (Zero Bottom Face -> Zero Z-Fight!)
# ---------------------------------------------------------------------------
static func _build_5face_rug(
	parent: Node3D,
	mats: R30Materials,
	rname: String,
	local_base: Vector3,
	size_xz: Vector2,
	yaw_deg: float,
	tint: Color,
	static_batch: bool,
	tex_key: String = "rug_crimson_gold"
) -> MeshInstance3D:
	var hx: float = maxf(0.30, size_xz.x * 0.5)
	var hz: float = maxf(0.30, size_xz.y * 0.5)
	var top_y: float = 0.035
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var u: float = size_xz.x / 2.4
	var v: float = size_xz.y / 2.4
	var t00: Vector3 = Vector3(-hx, top_y, -hz)
	var t10: Vector3 = Vector3( hx, top_y, -hz)
	var t11: Vector3 = Vector3( hx, top_y,  hz)
	var t01: Vector3 = Vector3(-hx, top_y,  hz)
	var b00: Vector3 = Vector3(-hx, 0.0, -hz)
	var b10: Vector3 = Vector3( hx, 0.0, -hz)
	var b11: Vector3 = Vector3( hx, 0.0,  hz)
	var b01: Vector3 = Vector3(-hx, 0.0,  hz)
	_emit_quad(st, t00, t10, t11, t01, Vector3.UP, Vector2(0, 0), Vector2(u, 0), Vector2(u, v), Vector2(0, v))
	_emit_quad(st, b01, t01, t11, b11, Vector3(0, 0, 1), Vector2(0, 0.05), Vector2(0, 0), Vector2(u, 0), Vector2(u, 0.05))
	_emit_quad(st, b10, t10, t00, b00, Vector3(0, 0, -1), Vector2(0, 0.05), Vector2(0, 0), Vector2(u, 0), Vector2(u, 0.05))
	_emit_quad(st, b11, t11, t10, b10, Vector3(1, 0, 0), Vector2(0, 0.05), Vector2(0, 0), Vector2(v, 0), Vector2(v, 0.05))
	_emit_quad(st, b00, t00, t01, b01, Vector3(-1, 0, 0), Vector2(0, 0.05), Vector2(0, 0), Vector2(v, 0), Vector2(v, 0.05))
	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	var mat: ShaderMaterial = mats.get_world_mat(tex_key, Vector2.ONE, tint, false, false)
	if mesh != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, mat)

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = rname
	mi.mesh = mesh
	mi.position = local_base
	mi.rotation_degrees.y = yaw_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	mats._register_mesh_for_batch(mi, static_batch)
	return mi


# ---------------------------------------------------------------------------
# 1. EXTERIOR PERMANENT MEDIEVAL SHELL API (ZERO WALL SLIDING / STRETCHING!)
# ---------------------------------------------------------------------------
static func build_exterior_shell(parent: Node3D, mats: R30Materials, cfg: Dictionary) -> Dictionary:
	var bid: String = str(cfg.get("id", "building"))
	var name_zh: String = str(cfg.get("name_zh", bid))
	var ground_center: Vector3 = _to_vec3(cfg.get("center", Vector3.ZERO), Vector3.ZERO)
	var floor_center: Vector3 = ground_center + Vector3(0.0, FLOOR_PLINTH_Y, 0.0)

	var yaw_deg: float = 0.0
	if cfg.has("face_target_xz"):
		var tgt: Vector2 = _to_vec2(cfg["face_target_xz"], Vector2.ZERO)
		yaw_deg = rad_to_deg(atan2(tgt.x - ground_center.x, tgt.y - ground_center.z))
	elif cfg.has("yaw_deg"):
		yaw_deg = float(cfg["yaw_deg"])
	else:
		yaw_deg = rad_to_deg(atan2(-ground_center.x, -ground_center.z))

	var def_sz: Vector3 = Vector3(18.0, 6.8, 14.0)
	var sz_vec: Vector3 = _to_vec3(cfg.get("ext_size", cfg.get("size", def_sz)), def_sz)
	var W: float = maxf(6.0, float(cfg.get("width", sz_vec.x)))
	var wall_h: float = maxf(4.6, float(cfg.get("wall_h", sz_vec.y)))
	var D: float = maxf(6.0, float(cfg.get("depth", sz_vec.z)))
	var roof_h: float = maxf(2.4, float(cfg.get("roof_h", clampf(minf(W, D) * 0.22, 2.8, 4.2))))

	var floors_raw: Variant = cfg.get("floors", 2)
	var floors_count: int = 2
	if floors_raw is Array:
		floors_count = (floors_raw as Array).size()
	elif floors_raw is int or floors_raw is float:
		floors_count = int(floors_raw)
	else:
		floors_count = int(cfg.get("floors_count", 2))
	var has_2f: bool = (floors_count >= 2) or (wall_h >= 6.2)
	var floor_2f_y: float = float(cfg.get("floor_2f_y", clampf(wall_h * 0.50, 3.4, 4.4)))

	var wall_tex: String = str(cfg.get("wall_tex", "plaster_timber_cream"))
	var plinth_tex: String = str(cfg.get("plinth_tex", "stone_foundation"))
	var roof_tex: String = str(cfg.get("roof_tex", "roof_terracotta"))
	var window_tex: String = str(cfg.get("window_tex", "window_warm_leaded"))
	if window_tex.is_empty():
		window_tex = "window_warm_leaded"

	var door_style: String = str(cfg.get("door_style", "tavern"))
	var door_w: float = maxf(2.2, float(cfg.get("door_width", 2.8)))
	var door_h: float = clampf(float(cfg.get("door_height", 3.0)), 2.60, wall_h - 0.85)
	var max_door_off: float = maxf(0.0, W * 0.5 - 0.80 - door_w * 0.5)
	var door_x: float = clampf(float(cfg.get("door_x", 0.0)), -max_door_off, max_door_off)
	var sign_kind: String = str(cfg.get("sign_kind", ""))
	var has_chimney: bool = bool(cfg.get("has_chimney", true))
	var default_chim_xz: Vector2 = Vector2(-W * 0.5 + 1.25, -D * 0.5 + 1.25)
	var chimney_local_xz: Vector2 = _to_vec2(cfg.get("chimney_local_xz", default_chim_xz), default_chim_xz)
	var has_dormers: bool = bool(cfg.get("has_dormers", has_2f))

	var yaw_rad: float = deg_to_rad(yaw_deg)
	var xform: Transform3D = Transform3D(Basis(Vector3.UP, yaw_rad), floor_center)
	var inv_xform: Transform3D = xform.affine_inverse()
	var local_to_world: Callable = func(lp: Vector3) -> Vector3: return xform * lp
	var world_to_local: Callable = func(wp: Vector3) -> Vector3: return inv_xform * wp

	var root: Node3D = Node3D.new()
	root.name = "R31Building_Ext_" + bid
	root.position = floor_center
	root.rotation_degrees.y = yaw_deg
	parent.add_child(root)

	var solid_body: StaticBody3D = _make_body(root, "ExtSolidBody", LAYER_SOLID | LAYER_CAMERA_WALL, mats)
	var walk_body: StaticBody3D = _make_body(root, "ExtWalkBody", LAYER_WALKABLE, mats)

	var audit_items: Array[Dictionary] = []

	# 1. Stone Foundation Skirt + Front Porch Steps + Vestibule Floor
	var skirt_h: float = 0.34
	var skirt_cy: float = -0.20
	var skirt_t: float = 0.34
	var f_skirt_l_w: float = (door_x - door_w * 0.5) - (-W * 0.5)
	if f_skirt_l_w > 0.2:
		_add_vis_box(root, mats, "FoundationSkirt_FL", Vector3(-W * 0.5 + f_skirt_l_w * 0.5, skirt_cy, D * 0.5 - skirt_t * 0.5), Vector3(f_skirt_l_w, skirt_h, skirt_t), plinth_tex, 3.0)
	var f_skirt_r_w: float = (W * 0.5) - (door_x + door_w * 0.5)
	if f_skirt_r_w > 0.2:
		_add_vis_box(root, mats, "FoundationSkirt_FR", Vector3(W * 0.5 - f_skirt_r_w * 0.5, skirt_cy, D * 0.5 - skirt_t * 0.5), Vector3(f_skirt_r_w, skirt_h, skirt_t), plinth_tex, 3.0)
	_add_vis_box(root, mats, "FoundationSkirt_B", Vector3(0.0, skirt_cy, -D * 0.5 + skirt_t * 0.5), Vector3(W, skirt_h, skirt_t), plinth_tex, 3.0)
	_add_vis_box(root, mats, "FoundationSkirt_L", Vector3(-W * 0.5 + skirt_t * 0.5, skirt_cy, 0.0), Vector3(skirt_t, skirt_h, maxf(0.4, D - skirt_t * 2.0)), plinth_tex, 3.0)
	_add_vis_box(root, mats, "FoundationSkirt_R", Vector3(W * 0.5 - skirt_t * 0.5, skirt_cy, 0.0), Vector3(skirt_t, skirt_h, maxf(0.4, D - skirt_t * 2.0)), plinth_tex, 3.0)

	var porch_w: float = minf(W - 0.6, door_w + 1.80)
	_add_vis_box(root, mats, "FrontPorchThreshold", Vector3(door_x, -0.11, D * 0.5 + 0.30), Vector3(porch_w - 0.04, 0.18, 0.60), "curb_stone", 2.5)
	_add_vis_box(root, mats, "FrontPorchStepLower", Vector3(door_x, -0.1325, D * 0.5 + 0.88), Vector3(porch_w - 0.06, 0.135, 0.56), plinth_tex, 2.5)
	var ramp_run: float = 1.48
	var ramp_rise: float = FLOOR_PLINTH_Y
	var ramp_len: float = sqrt(ramp_run * ramp_run + ramp_rise * ramp_rise)
	var ramp_pitch: float = atan2(ramp_rise, ramp_run)
	_add_col_shape(
		walk_body, "FrontPorch_RampCol",
		Vector3(door_x, -ramp_rise * 0.5 - 0.11, D * 0.5 + ramp_run * 0.5),
		Vector3(porch_w + 0.30, 0.22, ramp_len + 0.16),
		Vector3(rad_to_deg(ramp_pitch), 0.0, 0.0)
	)
	for sgn: float in [-1.0, 1.0]:
		var cx: float = door_x + sgn * (porch_w * 0.5 + 0.16)
		var cz: float = D * 0.5 + 0.55
		_add_vis_box(root, mats, "PorchCheek_%d" % int(sgn), Vector3(cx, 0.03, cz), Vector3(0.32, 0.46, 1.10), plinth_tex, 2.0)
		_add_col_shape(solid_body, "PorchCheek_Col_%d" % int(sgn), Vector3(cx, 0.03, cz), Vector3(0.32, 0.46, 1.10))

	# 2. Corner Posts (full permanent height, 0.42m square, disjoint from walls!)
	var post_sz: float = 0.42
	var cap_y0: float = WAINSCOT_H - 0.03
	var cap_y1: float = WAINSCOT_H + CUTCAP_H + 0.03
	var cap_h: float = cap_y1 - cap_y0
	var upper_h: float = wall_h - cap_y1
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var cx: float = sx * (W * 0.5 - 0.19)
			var cz: float = sz * (D * 0.5 - 0.19)
			var tag: String = "%s%s" % [("N" if sz < 0.0 else "S"), ("W" if sx < 0.0 else "E")]
			_add_vis_box(root, mats, "CornerBase_" + tag, Vector3(cx, cap_y0 * 0.5, cz), Vector3(post_sz, cap_y0, post_sz), plinth_tex, 2.5)
			_add_vis_box(root, mats, "CornerCap_" + tag, Vector3(cx, (cap_y0 + cap_y1) * 0.5, cz), Vector3(post_sz + 0.08, cap_h, post_sz + 0.08), "timber_beam_dark", 2.0)
			_add_vis_box(root, mats, "CornerUpper_" + tag, Vector3(cx, cap_y1 + upper_h * 0.5, cz), Vector3(post_sz, upper_h, post_sz), "timber_beam_dark", 3.0)
			_add_col_shape(solid_body, "Corner_Col_" + tag, Vector3(cx, wall_h * 0.5, cz), Vector3(post_sz, wall_h, post_sz))

	# 3. Auto Exterior Windows (1F + 2F for multi-floor silhouette)
	var raw_wins: Array = cfg.get("windows", []) as Array
	var win_list: Array[Dictionary] = []
	if raw_wins.is_empty():
		win_list = _generate_exterior_windows(W, D, wall_h, door_x, door_w, has_2f, floor_2f_y)
	else:
		for rw: Variant in raw_wins:
			if rw is Dictionary:
				win_list.append((rw as Dictionary).duplicate())

	# 4. Permanent Segmented Exterior Walls + Window Mullions + TRUE 3D Front Double Door
	var door_refs: Dictionary = _build_exterior_walls_and_door(
		root, solid_body, mats, W, D, wall_h, has_2f, floor_2f_y,
		wall_tex, plinth_tex, door_x, door_w, door_h, door_style, win_list, window_tex
	)

	# 5. Warm Glowing Recessed Doorway Vestibule Alcove behind the inward-swinging 3D double doors
	var clear_w: float = maxf(1.20, door_w - 0.40)
	var leaf_w: float = clear_w * 0.5 - 0.008
	var alcove_back_z: float = D * 0.5 - maxf(1.55, leaf_w + 0.42)
	var alcove_front_z: float = D * 0.5 - 0.56  # >= 0.03m behind StoneArchTop (D*0.5 - 0.53) & PortalLintel (D*0.5 - 0.47)
	var alcove_span_z: float = maxf(0.75, alcove_front_z - alcove_back_z)
	var alcove_mid_z: float = (alcove_front_z + alcove_back_z) * 0.5
	var alcove_side_h: float = minf(wall_h - 0.14, door_h + 0.28)
	var alcove_ceil_y0: float = minf(wall_h - 0.34, door_h + 0.08)

	# Warm amber emissive back wall inside doorway alcove (ZERO black void, extends >= 0.06m beyond sides & ceiling)
	_add_vis_box(
		root, mats, "VestibuleAlcoveBackWall",
		Vector3(door_x, (alcove_side_h + 0.06) * 0.5, alcove_back_z - 0.14),
		Vector3(clear_w + 0.68, alcove_side_h + 0.06, 0.28),
		"plaster_warm_ochre", 2.0, Color(1.18, 0.96, 0.66), 0.0, true, false, 0.68,
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	_add_col_shape(
		solid_body, "VestibuleAlcoveBack_Col",
		Vector3(door_x, (alcove_side_h + 0.06) * 0.5, alcove_back_z - 0.08),
		Vector3(clear_w + 0.68, alcove_side_h + 0.06, 0.40)
	)
	# Warm timber dado + framed picture accent inside alcove back wall (>= 0.02m proud)
	_add_vis_box(
		root, mats, "VestibuleAlcoveDado",
		Vector3(door_x, 0.45, alcove_back_z + 0.045),
		Vector3(clear_w - 0.08, 0.90, 0.05),
		"wood_oak_furniture", 1.8, Color(1.06, 0.92, 0.72), 0.0, true, false, 0.24
	)
	_add_vis_box(
		root, mats, "VestibuleAlcoveHearthGlow",
		Vector3(door_x, 1.72, alcove_back_z + 0.055),
		Vector3(minf(1.30, clear_w * 0.55), 1.05, 0.06),
		"window_warm_leaded", 1.2, Color(1.22, 1.02, 0.72), 0.0, true, false, 0.78,
		GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)

	# Left & Right Vestibule Alcove Side Walls (solid collided)
	for sgn: float in [-1.0, 1.0]:
		var sx: float = door_x + sgn * (clear_w * 0.5 + 0.14)
		_add_vis_box(
			root, mats, "VestibuleAlcoveSide_%d" % int(sgn),
			Vector3(sx, alcove_side_h * 0.5, alcove_mid_z),
			Vector3(0.24, alcove_side_h, alcove_span_z),
			"wood_planks_oak", 1.8, Color(1.04, 0.92, 0.76), 0.0, true, false, 0.30
		)
		_add_col_shape(
			solid_body, "VestibuleAlcoveSide_Col_%d" % int(sgn),
			Vector3(sx, alcove_side_h * 0.5, alcove_mid_z),
			Vector3(0.24, alcove_side_h, alcove_span_z)
		)

	# Alcove Ceiling & Floor + Welcome Rug (Ceiling/Floor cleanly tucked BETWEEN Side_-1 and Side_+1 -> 0 ZF2!)
	var alcove_ceil_h: float = maxf(0.16, alcove_side_h - alcove_ceil_y0)
	_add_vis_box(
		root, mats, "VestibuleAlcoveCeiling",
		Vector3(door_x, alcove_ceil_y0 + alcove_ceil_h * 0.5, alcove_mid_z),
		Vector3(clear_w + 0.04, alcove_ceil_h, alcove_span_z),
		"wood_oak_furniture", 1.8, Color(1.05, 0.94, 0.78), 0.0, true, false, 0.26
	)
	var vest_fl_z0: float = alcove_back_z
	var vest_fl_z1: float = D * 0.5 - 0.41
	_add_vis_box(
		root, mats, "VestibuleAlcoveFloor",
		Vector3(door_x, -0.05, (vest_fl_z0 + vest_fl_z1) * 0.5),
		Vector3(clear_w + 0.04, 0.10, maxf(0.50, vest_fl_z1 - vest_fl_z0)),
		"wood_planks_oak", 1.8, Color(1.02, 0.94, 0.82), 0.0, true
	)
	_add_col_shape(
		walk_body, "VestibuleAlcoveFloor_WalkCol",
		Vector3(door_x, -0.05, (alcove_back_z + D * 0.5 - 0.02) * 0.5),
		Vector3(clear_w + 0.40, 0.10, maxf(0.80, (D * 0.5 - 0.02) - alcove_back_z))
	)
	var rug_z0: float = alcove_back_z + 0.08
	var rug_z1: float = D * 0.5 - 0.48
	_build_5face_rug(
		root, mats, "VestibuleWelcomeRug",
		Vector3(door_x, 0.0, (rug_z0 + rug_z1) * 0.5),
		Vector2(maxf(0.90, clear_w - 0.24), maxf(0.50, rug_z1 - rug_z0)),
		0.0, Color(0.84, 0.28, 0.22), true
	)

	var vest_light: OmniLight3D = OmniLight3D.new()
	vest_light.name = "VestibuleGlowLight"
	vest_light.position = Vector3(door_x, minf(door_h - 0.35, 2.35), D * 0.5 - 0.95)
	vest_light.light_color = Color("#FFD088")
	vest_light.light_energy = 2.6
	vest_light.omni_range = 6.5
	vest_light.omni_attenuation = 1.2
	vest_light.shadow_enabled = false
	root.add_child(vest_light)

	# 6. Porch Canopy / Awning, Porch Lanterns, Hanging Signboard & Planters
	var porch_lights: Array[Dictionary] = _build_exterior_porch_and_sign(
		root, solid_body, mats, W, D, wall_h, door_x, door_w, door_h, door_style, sign_kind, bid
	)

	# 7. Permanent Pitched Roof, Fascia, Dormers & Chimney
	_build_exterior_roof_and_chimney(
		root, mats, W, D, wall_h, roof_h, roof_tex, wall_tex, plinth_tex, has_dormers, has_chimney, chimney_local_xz
	)

	# 8. Horizontal 2F Exterior Belt Timber Beam on Front/Back/Sides for crisp 2F silhouette
	if has_2f:
		for sgn_z: float in [-1.0, 1.0]:
			_add_vis_box(root, mats, "ExtBelt2F_Z_%d" % int(sgn_z), Vector3(0.0, floor_2f_y - 0.06, sgn_z * (D * 0.5 + 0.04)), Vector3(W - 0.84, 0.18, 0.08), "timber_beam_dark", 3.0)
		for sgn_x: float in [-1.0, 1.0]:
			_add_vis_box(root, mats, "ExtBelt2F_X_%d" % int(sgn_x), Vector3(sgn_x * (W * 0.5 + 0.04), floor_2f_y - 0.06, 0.0), Vector3(0.08, 0.18, D - 0.84), "timber_beam_dark", 3.0)

	audit_items.append({
		"id": "ext_bld_" + bid,
		"category": "building",
		"pos": floor_center,
		"size": Vector3(W, wall_h, D),
		"floor_y": ground_center.y,
		"yaw": yaw_deg,
		"node": root,
	})

	var out_raw: Vector3 = local_to_world.call(Vector3(door_x, 0.0, D * 0.5 + 2.15)) as Vector3
	var door_outside_spawn: Vector3 = Vector3(out_raw.x, ground_center.y, out_raw.z)
	var door_world_pos: Vector3 = local_to_world.call(Vector3(door_x, 0.0, D * 0.5 - WALL_T * 0.5)) as Vector3
	var door_trigger_world_pos: Vector3 = local_to_world.call(Vector3(door_x, 0.0, D * 0.5 - 0.15)) as Vector3

	return {
		"id": bid,
		"name_zh": name_zh,
		"root": root,
		"local_to_world": local_to_world,
		"world_to_local": world_to_local,
		"door_world_pos": door_world_pos,
		"door_outside_spawn": door_outside_spawn,
		"door_outside_yaw_deg": wrapf(yaw_deg, -180.0, 180.0),
		"door_trigger_world_pos": door_trigger_world_pos,
		"door_piv_l": door_refs["piv_l"],
		"door_piv_r": door_refs["piv_r"],
		"door_closed_body": door_refs["closed_body"],
		"door_is_open": false,
		"door_open_ratio": 0.0,
		"door_x": door_x,
		"door_width": door_w,
		"door_height": door_h,
		"width": W,
		"depth": D,
		"wall_h": wall_h,
		"roof_h": roof_h,
		"yaw_deg": yaw_deg,
		"center_world": floor_center,
		"ground_center_world": ground_center,
		"porch_lights": porch_lights,
		"anim_t": 0.0,
		"audit_items": audit_items,
	}


static func update_exterior_door(
	ext_b: Dictionary,
	player_pos: Vector3,
	party_pos: Array,
	dt: float
) -> Dictionary:
	var step_dt: float = clampf(dt, 0.0, 0.1)
	var anim_t: float = float(ext_b.get("anim_t", 0.0)) + step_dt
	ext_b["anim_t"] = anim_t

	var pl_arr: Array = ext_b.get("porch_lights", []) as Array
	for pl_v: Variant in pl_arr:
		var pd: Dictionary = pl_v as Dictionary
		var ol: OmniLight3D = pd.get("light", null) as OmniLight3D
		if ol != null and is_instance_valid(ol):
			ol.light_energy = float(pd.get("base", 1.45)) * (0.95 + 0.05 * sin(anim_t * 5.0 + float(pd.get("phase", 0.0))))

	var dpos: Vector3 = ext_b.get("door_world_pos", Vector3.ZERO) as Vector3
	var was_open: bool = bool(ext_b.get("door_is_open", false))
	var trig_dist: float = DOOR_RELEASE_DIST if was_open else DOOR_TRIGGER_DIST

	var all_actors: Array[Vector3] = [player_pos]
	for pp_v: Variant in party_pos:
		if pp_v is Vector3:
			all_actors.append(pp_v as Vector3)

	var near_door: bool = false
	for ap: Vector3 in all_actors:
		if absf(ap.y - dpos.y) <= 2.40 and Vector2(ap.x - dpos.x, ap.z - dpos.z).length() <= trig_dist:
			near_door = true
			break
	ext_b["door_is_open"] = near_door

	var ratio: float = float(ext_b.get("door_open_ratio", 0.0))
	if dt >= 0.45:
		ratio = 1.0 if near_door else 0.0
	else:
		var rate: float = step_dt / (DOOR_OPEN_SEC if near_door else DOOR_CLOSE_SEC)
		ratio = move_toward(ratio, 1.0 if near_door else 0.0, rate)
	ext_b["door_open_ratio"] = ratio

	var ease: float = ratio * ratio * (3.0 - 2.0 * ratio)
	var swing_sign: float = -1.0  # Inward into glowing doorway vestibule alcove
	var open_rad: float = deg_to_rad(88.0) * ease * swing_sign
	var piv_l: Node3D = ext_b.get("door_piv_l", null) as Node3D
	var piv_r: Node3D = ext_b.get("door_piv_r", null) as Node3D
	if piv_l != null and is_instance_valid(piv_l):
		piv_l.rotation.y = open_rad
	if piv_r != null and is_instance_valid(piv_r):
		piv_r.rotation.y = -open_rad

	var cbody: StaticBody3D = ext_b.get("door_closed_body", null) as StaticBody3D
	if cbody != null and is_instance_valid(cbody):
		cbody.collision_layer = LAYER_SOLID if ratio < 0.25 else 0

	var wtl: Callable = ext_b["world_to_local"] as Callable
	var p_loc: Vector3 = wtl.call(player_pos) as Vector3
	var D: float = float(ext_b.get("depth", 14.0))
	var door_x: float = float(ext_b.get("door_x", 0.0))
	var door_w: float = float(ext_b.get("door_width", 2.6))
	var entered_threshold: bool = (
		ratio >= 0.55
		and p_loc.z <= D * 0.5 + 0.10
		and p_loc.z >= D * 0.5 - 2.30
		and absf(p_loc.x - door_x) <= door_w * 0.48
		and absf(p_loc.y) <= 2.40
	)

	return {
		"near_door": near_door,
		"open_ratio": ratio,
		"entered_threshold": entered_threshold,
	}


static func _generate_exterior_windows(
	W: float, D: float, wall_h: float, door_x: float, door_w: float, has_2f: bool, floor_2f_y: float
) -> Array[Dictionary]:
	var wins: Array[Dictionary] = []
	var win_y1: float = 2.00
	var win_h1: float = clampf(wall_h * 0.28, 1.40, 1.85)
	if has_2f:
		win_y1 = 1.95
		win_h1 = minf(1.55, floor_2f_y - 1.30)
	win_h1 = maxf(0.90, win_h1)

	var left_space: float = (door_x - door_w * 0.5) - (-W * 0.5 + 0.65)
	if left_space >= 2.2:
		var ox: float = (-W * 0.5 + 0.65 + door_x - door_w * 0.5) * 0.5
		wins.append({"wall": "front", "offset": ox, "y": win_y1, "w": minf(1.85, left_space - 0.85), "h": win_h1})
	var right_space: float = (W * 0.5 - 0.65) - (door_x + door_w * 0.5)
	if right_space >= 2.2:
		var ox: float = (door_x + door_w * 0.5 + W * 0.5 - 0.65) * 0.5
		wins.append({"wall": "front", "offset": ox, "y": win_y1, "w": minf(1.85, right_space - 0.85), "h": win_h1})

	if W >= 15.0:
		for ox: float in [-W * 0.30, 0.0, W * 0.30]:
			wins.append({"wall": "back", "offset": ox, "y": win_y1, "w": 1.85, "h": win_h1})
	else:
		for ox: float in [-W * 0.24, W * 0.24]:
			wins.append({"wall": "back", "offset": ox, "y": win_y1, "w": 1.70, "h": win_h1})

	for wside: String in ["left", "right"]:
		if D >= 11.0:
			for oz: float in [-D * 0.23, D * 0.23]:
				wins.append({"wall": wside, "offset": oz, "y": win_y1, "w": 1.75, "h": win_h1})
		else:
			wins.append({"wall": wside, "offset": 0.0, "y": win_y1, "w": 1.80, "h": win_h1})

	if has_2f and wall_h >= floor_2f_y + 2.1:
		var win_y2: float = floor_2f_y + 1.55
		var win_h2: float = minf(1.48, wall_h - floor_2f_y - 0.85)
		if win_h2 >= 0.85:
			for ox: float in [-W * 0.30, 0.0, W * 0.30]:
				wins.append({"wall": "front", "offset": ox, "y": win_y2, "w": 1.65, "h": win_h2})
				wins.append({"wall": "back", "offset": ox, "y": win_y2, "w": 1.65, "h": win_h2})
			for wside: String in ["left", "right"]:
				for oz: float in [-D * 0.23, D * 0.23]:
					wins.append({"wall": wside, "offset": oz, "y": win_y2, "w": 1.55, "h": win_h2})
	return wins


static func _build_exterior_walls_and_door(
	root: Node3D,
	solid_body: StaticBody3D,
	mats: R30Materials,
	W: float, D: float, wall_h: float, has_2f: bool, floor_2f_y: float,
	wall_tex: String, plinth_tex: String, door_x: float, door_w: float, door_h: float,
	door_style: String, win_list: Array[Dictionary], window_tex: String
) -> Dictionary:
	var half_x_span: float = W * 0.5 - 0.40
	var half_z_span: float = D * 0.5 - 0.40

	var openings_by_wall: Dictionary = {"front": [], "back": [], "left": [], "right": []}
	(openings_by_wall["front"] as Array).append({
		"s0": door_x - door_w * 0.5, "s1": door_x + door_w * 0.5,
		"y0": 0.0, "y1": door_h, "kind": "door", "style": door_style
	})

	for w: Dictionary in win_list:
		var side: String = str(w.get("wall", "back"))
		if side == "south":
			side = "front"
		elif side == "north":
			side = "back"
		elif side == "west":
			side = "left"
		elif side == "east":
			side = "right"
		if not openings_by_wall.has(side):
			continue
		var max_s: float = (half_x_span if (side == "front" or side == "back") else half_z_span) - 0.30
		var ww: float = clampf(float(w.get("w", 1.65)), 0.70, maxf(0.80, max_s * 1.6))
		var wh: float = clampf(float(w.get("h", 1.50)), 0.70, wall_h - 1.10)
		var off: float = clampf(float(w.get("offset", 0.0)), -max_s + ww * 0.5, max_s - ww * 0.5)
		var wy: float = clampf(float(w.get("y", 1.95)), 0.72 + wh * 0.5, wall_h - 0.45 - wh * 0.5)
		var cand_s0: float = off - ww * 0.5
		var cand_s1: float = off + ww * 0.5
		var cand_y0: float = wy - wh * 0.5
		var cand_y1: float = wy + wh * 0.5

		var clash: bool = false
		for ex: Variant in (openings_by_wall[side] as Array):
			var exd: Dictionary = ex as Dictionary
			var overlap_s: float = minf(cand_s1, float(exd["s1"])) - maxf(cand_s0, float(exd["s0"]))
			var overlap_y: float = minf(cand_y1, float(exd["y1"])) - maxf(cand_y0, float(exd["y0"]))
			if overlap_s > -0.24 and overlap_y > -0.24:
				clash = true
				break
		if not clash:
			(openings_by_wall[side] as Array).append({
				"s0": cand_s0, "s1": cand_s1, "y0": cand_y0, "y1": cand_y1,
				"kind": "window", "tex": str(w.get("tex", window_tex)),
			})

	var split_ys: Array[float] = []
	if has_2f:
		split_ys.append(clampf(floor_2f_y - 0.10, WAINSCOT_H + CUTCAP_H + 0.5, wall_h - 0.5))

	var door_refs: Dictionary = {}
	var wall_specs: Array = [
		["front", -half_x_span, half_x_span, D * 0.5 - WALL_T * 0.5],
		["back", -half_x_span, half_x_span, -D * 0.5 + WALL_T * 0.5],
		["left", -half_z_span, half_z_span, -W * 0.5 + WALL_T * 0.5],
		["right", -half_z_span, half_z_span, W * 0.5 - WALL_T * 0.5],
	]
	for ws_v: Variant in wall_specs:
		var ws: Array = ws_v as Array
		var side_name: String = str(ws[0])
		var d_res: Dictionary = _build_segmented_wall_generic(
			root, root, solid_body, mats,
			side_name, float(ws[1]), float(ws[2]), float(ws[3]),
			0.0, wall_h, wall_tex, plinth_tex,
			openings_by_wall[side_name] as Array,
			split_ys, true, false, false, true
		)
		if not d_res.is_empty():
			door_refs = d_res
	return door_refs


static func _build_exterior_porch_and_sign(
	root: Node3D,
	solid_body: StaticBody3D,
	mats: R30Materials,
	W: float, D: float, wall_h: float,
	door_x: float, door_w: float, door_h: float,
	door_style: String, sign_kind: String, bid: String
) -> Array[Dictionary]:
	var porch_lights: Array[Dictionary] = []
	var z_face: float = D * 0.5
	var aw_w: float = minf(W - 0.8, door_w + 1.85)
	var aw_y: float = minf(wall_h - 0.25, door_h + 0.86)
	var hw: float = aw_w * 0.5
	var z0: float = z_face + 0.06
	var z1: float = z_face + 1.44
	var y0: float = aw_y
	var y1: float = aw_y - 0.42

	if door_style == "cathedral" or "chapel" in bid:
		var cat_y0: float = minf(wall_h - 0.35, door_h + 1.12)
		var cat_y1: float = cat_y0 - 0.48
		var slab_t: float = 0.042
		var st_cat: SurfaceTool = SurfaceTool.new()
		st_cat.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n_cat: Vector3 = Vector3(0.0, z1 - z0, cat_y0 - cat_y1).normalized()
		var t0: Vector3 = Vector3(-hw, cat_y1, z1)
		var t1: Vector3 = Vector3(-hw, cat_y0, z0)
		var t2: Vector3 = Vector3( hw, cat_y0, z0)
		var t3: Vector3 = Vector3( hw, cat_y1, z1)
		var b0: Vector3 = Vector3(-hw, cat_y1 - slab_t, z1)
		var b1: Vector3 = Vector3(-hw, cat_y0 - slab_t, z0)
		var b2: Vector3 = Vector3( hw, cat_y0 - slab_t, z0)
		var b3: Vector3 = Vector3( hw, cat_y1 - slab_t, z1)
		_emit_quad(st_cat, t0, t1, t2, t3, n_cat, Vector2(0, 1.4), Vector2(0, 0), Vector2(aw_w / 2.2, 0), Vector2(aw_w / 2.2, 1.4))
		_emit_quad(st_cat, b3, b2, b1, b0, -n_cat, Vector2(aw_w / 2.2, 1.4), Vector2(aw_w / 2.2, 0), Vector2(0, 0), Vector2(0, 1.4))
		_emit_quad(st_cat, b0, t0, t3, b3, Vector3(0, 0, 1), Vector2(0, 0.08), Vector2(0, 0), Vector2(aw_w / 2.2, 0), Vector2(aw_w / 2.2, 0.08))
		_emit_quad(st_cat, b2, t2, t1, b1, Vector3(0, 0, -1), Vector2(0, 0.08), Vector2(0, 0), Vector2(aw_w / 2.2, 0), Vector2(aw_w / 2.2, 0.08))
		_emit_quad(st_cat, b1, t1, t0, b0, Vector3(-1, 0, 0), Vector2(0, 0.08), Vector2(0, 0), Vector2(1.4, 0), Vector2(1.4, 0.08))
		_emit_quad(st_cat, b3, t3, t2, b2, Vector3(1, 0, 0), Vector2(0, 0.08), Vector2(0, 0), Vector2(1.4, 0), Vector2(1.4, 0.08))
		var cat_mi: MeshInstance3D = _commit_st_mesh(root, mats, "CathedralPorticoCanopy", st_cat, "roof_slate_blue", Color(0.92, 0.96, 1.02), true, false)
		cat_mi.position = Vector3(door_x, 0.0, 0.0)
		y1 = cat_y1
	else:
		var aw_tex: String = "awning_red_cream"
		if "alchemy" in bid or "atelier" in bid:
			aw_tex = "awning_teal_gold"
		elif "bakery" in bid or "harbor" in bid:
			aw_tex = "awning_blue_cream"

		var slab_t: float = 0.042
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n_top: Vector3 = Vector3(0.0, z1 - z0, y0 - y1).normalized()
		var t0: Vector3 = Vector3(-hw, y1, z1)
		var t1: Vector3 = Vector3(-hw, y0, z0)
		var t2: Vector3 = Vector3( hw, y0, z0)
		var t3: Vector3 = Vector3( hw, y1, z1)
		var b0: Vector3 = Vector3(-hw, y1 - slab_t, z1)
		var b1: Vector3 = Vector3(-hw, y0 - slab_t, z0)
		var b2: Vector3 = Vector3( hw, y0 - slab_t, z0)
		var b3: Vector3 = Vector3( hw, y1 - slab_t, z1)
		_emit_quad(st, t0, t1, t2, t3, n_top, Vector2(0, 1.4), Vector2(0, 0), Vector2(aw_w / 1.5, 0), Vector2(aw_w / 1.5, 1.4))
		_emit_quad(st, b3, b2, b1, b0, -n_top, Vector2(aw_w / 1.5, 1.4), Vector2(aw_w / 1.5, 0), Vector2(0, 0), Vector2(0, 1.4))
		_emit_quad(st, b0, t0, t3, b3, Vector3(0, 0, 1), Vector2(0, 0.08), Vector2(0, 0), Vector2(aw_w / 1.5, 0), Vector2(aw_w / 1.5, 0.08))
		_emit_quad(st, b2, t2, t1, b1, Vector3(0, 0, -1), Vector2(0, 0.08), Vector2(0, 0), Vector2(aw_w / 1.5, 0), Vector2(aw_w / 1.5, 0.08))
		_emit_quad(st, b1, t1, t0, b0, Vector3(-1, 0, 0), Vector2(0, 0.08), Vector2(0, 0), Vector2(1.4, 0), Vector2(1.4, 0.08))
		_emit_quad(st, b3, t3, t2, b2, Vector3(1, 0, 0), Vector2(0, 0.08), Vector2(0, 0), Vector2(1.4, 0), Vector2(1.4, 0.08))
		var aw_mi: MeshInstance3D = _commit_st_mesh(root, mats, "FrontDoorAwning", st, aw_tex, Color.WHITE, true, false)
		aw_mi.position = Vector3(door_x, 0.0, 0.0)

	for sgn: float in [-1.0, 1.0]:
		var bx: float = door_x + sgn * (hw - 0.14)
		_add_vis_box(root, mats, "AwningBracket_%d" % int(sgn), Vector3(bx, y1 - 0.10, (z0 + z1) * 0.5), Vector3(0.10, 0.10, 1.24), "timber_beam_dark", 1.0)
		var lx: float = door_x + sgn * (door_w * 0.5 + 0.56)
		var ly: float = minf(door_h - 0.15, 2.45)
		_add_vis_box(root, mats, "PorchLampArm_%d" % int(sgn), Vector3(lx, ly + 0.24, z_face + 0.16), Vector3(0.06, 0.06, 0.28), "timber_beam_dark", 1.0)
		R27Props3D.add_3d_lantern(root, mats, "PorchLantern_%d" % int(sgn), Vector3(lx, ly - 0.30, z_face + 0.28), 0.40, 0.50, 1.55, false)
		var pol: OmniLight3D = OmniLight3D.new()
		pol.name = "PorchOmni_%d" % int(sgn)
		pol.position = Vector3(lx, ly - 0.05, z_face + 0.55)
		pol.light_color = Color("#FFCD7A")
		pol.light_energy = 1.45
		pol.omni_range = 8.5
		pol.omni_attenuation = 1.35
		pol.shadow_enabled = false
		root.add_child(pol)
		porch_lights.append({"light": pol, "base": 1.45, "phase": sgn * 1.1})

	if not sign_kind.is_empty():
		var sx: float = door_x + minf(W * 0.5 - 0.75, door_w * 0.5 + 1.28)
		var sy: float = minf(wall_h - 0.85, door_h + 0.24)
		var mapped_type: String = "tavern"
		if sign_kind == "smithy" or sign_kind == "forge":
			mapped_type = "forge"
		elif sign_kind == "bakery":
			mapped_type = "bakery"
		elif sign_kind == "alchemy":
			mapped_type = "alchemy"
		elif sign_kind == "guild":
			mapped_type = "guild"
		_add_vis_box(root, mats, "ShopSignBracket", Vector3(sx, sy + 0.72, z_face + 0.42), Vector3(0.10, 0.10, 0.78), "timber_beam_dark", 1.0)
		add_shop_sign(root, mats, "ShopHangingSign", Vector3(sx, sy - 0.18, z_face + 0.78), mapped_type, 1.15, 0.92, 0.0, true)

	if W >= 11.5:
		var porch_w: float = minf(W - 0.6, door_w + 1.80)
		for sgn: float in [-1.0, 1.0]:
			var fx: float = clampf(door_x + sgn * (door_w * 0.5 + 2.35), -W * 0.5 + 1.05, W * 0.5 - 1.05)
			if absf(fx - door_x) > porch_w * 0.5 + 0.95:
				R27Props3D.add_3d_flower_box(root, mats, "ExtFrontFlower_%d" % int(sgn), Vector3(fx, -FLOOR_PLINTH_Y - 0.03, z_face + 0.48), 1.15, 0.56, 0.0, true)
				_add_col_shape(solid_body, "ExtFrontFlower_Col_%d" % int(sgn), Vector3(fx, -FLOOR_PLINTH_Y + 0.25, z_face + 0.48), Vector3(1.15, 0.56, 0.48))

	return porch_lights


static func _build_exterior_roof_and_chimney(
	root: Node3D,
	mats: R30Materials,
	W: float, D: float, wall_h: float, roof_h: float,
	roof_tex: String, wall_tex: String, plinth_tex: String,
	has_dormers: bool, has_chimney: bool, chimney_xz: Vector2
) -> void:
	var over_w: float = W + 1.10
	var over_d: float = D + 1.10
	var ridge_along_x: bool = W >= D

	var r_mi: MeshInstance3D = mats.add_sloped_roof(
		root, "MainGableRoof", Vector3(0.0, wall_h + 0.04, 0.0),
		over_w, over_d, roof_h, 0.0, roof_tex, 3.8, Color.WHITE, ridge_along_x, false, wall_tex, false
	)
	mats._register_mesh_for_batch(r_mi, true)
	for ch: Node in r_mi.get_children():
		if ch is MeshInstance3D:
			mats._register_mesh_for_batch(ch as MeshInstance3D, true)

	if ridge_along_x:
		_add_vis_box(root, mats, "RoofRidgeCap", Vector3(0.0, wall_h + roof_h + 0.14, 0.0), Vector3(over_w + 0.12, 0.18, 0.36), roof_tex, 3.0)
		for sgn: float in [-1.0, 1.0]:
			_add_vis_box(root, mats, "RoofEaveFascia_%d" % int(sgn), Vector3(0.0, wall_h - 0.04, sgn * (over_d * 0.5)), Vector3(over_w + 0.12, 0.18, 0.14), "timber_beam_dark", 3.0)
	else:
		_add_vis_box(root, mats, "RoofRidgeCap", Vector3(0.0, wall_h + roof_h + 0.14, 0.0), Vector3(0.36, 0.18, over_d + 0.12), roof_tex, 3.0)
		for sgn: float in [-1.0, 1.0]:
			_add_vis_box(root, mats, "RoofEaveFascia_%d" % int(sgn), Vector3(sgn * (over_w * 0.5), wall_h - 0.04, 0.0), Vector3(0.14, 0.18, over_d + 0.12), "timber_beam_dark", 3.0)

	if has_dormers:
		var dx_off: float = minf(W * 0.28, 4.8)
		for sgn_x: float in [-1.0, 1.0]:
			for sgn_z: float in [-1.0, 1.0]:
				var yaw_d: float = 0.0 if sgn_z > 0.0 else 180.0
				R27Props3D.add_3d_roof_dormer(
					root, mats, "RoofDormer_%d_%d" % [int(sgn_x), int(sgn_z)],
					Vector3(sgn_x * dx_off, wall_h + 0.34, sgn_z * (D * 0.32)), yaw_d, 1.08, roof_tex, wall_tex
				)

	if has_chimney:
		var cx: float = clampf(chimney_xz.x, -W * 0.5 + 0.70, W * 0.5 - 0.70)
		var cz: float = clampf(chimney_xz.y, -D * 0.5 + 0.70, D * 0.5 - 0.70)
		var ch_bot: float = wall_h - 0.10
		var ch_top: float = wall_h + roof_h + 1.15
		var ch_h: float = ch_top - ch_bot
		_add_vis_box(root, mats, "RoofChimneyStack", Vector3(cx, ch_bot + ch_h * 0.5, cz), Vector3(0.96, ch_h, 0.96), "hearth_brick_stone", 2.5)
		_add_vis_box(root, mats, "RoofChimneyCap", Vector3(cx, ch_top + 0.11, cz), Vector3(1.18, 0.22, 1.18), plinth_tex, 2.0)


# ---------------------------------------------------------------------------
# Shared Segmented Wall Builder (Used by Exterior Shell & Isolated Interior)
# ---------------------------------------------------------------------------
static func _build_segmented_wall_generic(
	wain_parent: Node3D,
	upper_parent: Node3D,
	solid_body: StaticBody3D,
	mats: R30Materials,
	side: String,
	s_min: float,
	s_max: float,
	perp_coord: float,
	y_bot: float,
	y_top: float,
	wall_tex: String,
	plinth_tex: String,
	openings: Array,
	split_ys: Array[float],
	static_batch: bool,
	cutaway_mat: bool,
	with_sky_backdrop: bool,
	is_exterior_front_or_back_naming: bool = false
) -> Dictionary:
	var base_side: String = side.split("_")[0]
	var along_x: bool = (
		base_side == "front" or base_side == "back"
		or base_side == "south" or base_side == "north"
	)
	var base_cap_y: float = y_bot + WAINSCOT_H + CUTCAP_H
	var wain_y: float = y_bot + WAINSCOT_H

	var sorted_ops: Array = openings.duplicate()
	sorted_ops.sort_custom(func(a: Dictionary, c: Dictionary) -> bool: return float(a["s0"]) < float(c["s0"]))

	var cols: Array[Dictionary] = []
	for op_v: Variant in sorted_ops:
		var op: Dictionary = op_v as Dictionary
		var os0: float = clampf(float(op["s0"]), s_min + 0.05, s_max - 0.15)
		var os1: float = clampf(float(op["s1"]), os0 + 0.10, s_max - 0.05)
		if cols.is_empty() or os0 >= float(cols[cols.size() - 1]["s1"]) - 0.02:
			cols.append({"s0": os0, "s1": os1, "ops": [op]})
		else:
			var last_c: Dictionary = cols[cols.size() - 1]
			last_c["s1"] = maxf(float(last_c["s1"]), os1)
			(last_c["ops"] as Array).append(op)

	var emit_wall_rect: Callable = func(tag: String, rs0: float, rs1: float, ry0: float, ry1: float, add_col: bool) -> void:
		var span: float = rs1 - rs0
		var rh: float = ry1 - ry0
		if span < 0.04 or rh < 0.04:
			return
		var smid: float = (rs0 + rs1) * 0.5
		var pos_fn: Callable = func(ymid: float) -> Vector3:
			return Vector3(smid, ymid, perp_coord) if along_x else Vector3(perp_coord, ymid, smid)
		var sz_fn: Callable = func(thick: float, h_val: float) -> Vector3:
			return Vector3(span, h_val, thick) if along_x else Vector3(thick, h_val, span)

		if ry0 < wain_y:
			var wy1: float = minf(ry1, wain_y)
			_add_vis_box(
				wain_parent, mats, "%s_%s_Wain" % [side, tag],
				pos_fn.call((ry0 + wy1) * 0.5) as Vector3,
				sz_fn.call(WALL_T, wy1 - ry0) as Vector3,
				plinth_tex, 3.0, Color.WHITE, 0.0, static_batch, cutaway_mat
			)
		if ry0 < base_cap_y and ry1 > wain_y:
			var cy0: float = maxf(ry0, wain_y)
			var cy1: float = minf(ry1, base_cap_y)
			var cap_s0: float = maxf(rs0, s_min + 0.06)
			var cap_s1: float = minf(rs1, s_max - 0.06)
			var cap_span: float = cap_s1 - cap_s0
			if cy1 - cy0 > 0.01 and cap_span > 0.04:
				var cap_smid: float = (cap_s0 + cap_s1) * 0.5
				var cap_pos: Vector3 = Vector3(cap_smid, (cy0 + cy1) * 0.5, perp_coord) if along_x else Vector3(perp_coord, (cy0 + cy1) * 0.5, cap_smid)
				var cap_sz: Vector3 = Vector3(cap_span, cy1 - cy0, WALL_T + 0.08) if along_x else Vector3(WALL_T + 0.08, cy1 - cy0, cap_span)
				_add_vis_box(
					wain_parent, mats, "%s_%s_Cap" % [side, tag],
					cap_pos, cap_sz,
					"timber_beam_dark", 2.0, Color.WHITE, 0.0, static_batch, cutaway_mat
				)

		if ry1 > base_cap_y:
			var uy0: float = maxf(ry0, base_cap_y)
			var uy1: float = ry1
			if uy1 - uy0 > 0.02:
				_build_wall_band_mesh(
					upper_parent, mats, "%s_%s_Upper" % [side, tag],
					pos_fn.call((uy0 + uy1) * 0.5) as Vector3,
					sz_fn.call(WALL_T, uy1 - uy0) as Vector3,
					along_x, rs0, rs1, uy0, uy1, base_cap_y, y_top, split_ys, s_min,
					wall_tex, static_batch, cutaway_mat
				)

		if add_col and solid_body != null:
			_add_col_shape(
				solid_body, "%s_%s_Col" % [side, tag],
				pos_fn.call((ry0 + ry1) * 0.5) as Vector3,
				sz_fn.call(WALL_T, rh) as Vector3
			)

	var door_refs: Dictionary = {}
	var cursor: float = s_min
	var pier_idx: int = 0
	for col: Dictionary in cols:
		var cs0: float = float(col["s0"])
		var cs1: float = float(col["s1"])
		if cs0 - cursor > 0.04:
			emit_wall_rect.call("Pier_%d" % pier_idx, cursor, cs0, y_bot, y_top, true)
			pier_idx += 1

		var col_ops: Array = (col["ops"] as Array).duplicate()
		col_ops.sort_custom(func(a: Dictionary, c: Dictionary) -> bool: return float(a["y0"]) < float(c["y0"]))

		var y_cur: float = y_bot
		var op_idx: int = 0
		for op_v: Variant in col_ops:
			var od: Dictionary = op_v as Dictionary
			var oy0: float = float(od["y0"])
			var oy1: float = float(od["y1"])
			var os0: float = float(od["s0"])
			var os1: float = float(od["s1"])
			if oy0 - y_cur > 0.04:
				emit_wall_rect.call("Spandrel_%d_%d" % [pier_idx, op_idx], cs0, cs1, y_cur, oy0, true)
			if os0 - cs0 > 0.04:
				emit_wall_rect.call("SideL_%d_%d" % [pier_idx, op_idx], cs0, os0, oy0, oy1, true)
			if cs1 - os1 > 0.04:
				emit_wall_rect.call("SideR_%d_%d" % [pier_idx, op_idx], os1, cs1, oy0, oy1, true)

			var omid: float = (os0 + os1) * 0.5
			var opos: Vector3 = Vector3(omid, (oy0 + oy1) * 0.5, perp_coord) if along_x else Vector3(perp_coord, (oy0 + oy1) * 0.5, omid)
			if str(od["kind"]) == "door":
				var base_pos: Vector3 = Vector3(omid, oy0, perp_coord) if along_x else Vector3(perp_coord, oy0, omid)
				var d_style: String = str(od.get("style", "tavern"))
				var dname: String = "%s_AutoDoor_%d" % [side, op_idx]
				door_refs = _build_door_assembly(
					upper_parent, solid_body, mats, dname, base_pos,
					os1 - os0, oy1 - oy0, d_style, static_batch, cutaway_mat,
					is_exterior_front_or_back_naming
				)
			else:
				var out_sign: float = 1.0 if (base_side == "front" or base_side == "south" or base_side == "right" or base_side == "east") else -1.0
				_build_mullion_window_with_sky(
					upper_parent, solid_body, mats,
					"%s_Win_%d_%d" % [side, pier_idx, op_idx],
					opos, os1 - os0, oy1 - oy0, along_x,
					str(od.get("tex", "")), static_batch, cutaway_mat,
					with_sky_backdrop, out_sign
				)

			y_cur = maxf(y_cur, oy1)
			op_idx += 1

		if y_top - y_cur > 0.04:
			emit_wall_rect.call("Lintel_%d" % pier_idx, cs0, cs1, y_cur, y_top, true)
		cursor = cs1
		pier_idx += 1

	if s_max - cursor > 0.04:
		emit_wall_rect.call("PierEnd_%d" % pier_idx, cursor, s_max, y_bot, y_top, true)

	return door_refs


static func _build_door_assembly(
	vis_parent: Node3D,
	solid_body: StaticBody3D,
	mats: R30Materials,
	dname: String,
	local_base_center: Vector3,
	width_m: float,
	height_m: float,
	door_style: String,
	static_batch: bool,
	cutaway_mat: bool,
	is_ext: bool
) -> Dictionary:
	var root: Node3D = Node3D.new()
	root.name = dname
	root.position = local_base_center
	vis_parent.add_child(root)
	mats.mark_no_batch(root)

	_build_3d_portal_surround(vis_parent, solid_body, mats, dname, local_base_center, width_m, height_m, door_style, static_batch, cutaway_mat, WALL_T)

	var jamb_inset: float = 0.20
	var clear_w: float = maxf(1.20, width_m - jamb_inset * 2.0)
	var leaf_w: float = clear_w * 0.5 - 0.008
	var leaf_h: float = height_m - 0.080

	var piv_l: Node3D = Node3D.new()
	piv_l.name = "HingeL"
	piv_l.position = Vector3(-clear_w * 0.5, 0.0, 0.0)
	root.add_child(piv_l)
	mats.mark_no_batch(piv_l)
	_build_3d_door_leaf(piv_l, mats, "DoorLeafL", 1.0, leaf_w, leaf_h, door_style, false, cutaway_mat)

	var piv_r: Node3D = Node3D.new()
	piv_r.name = "HingeR"
	piv_r.position = Vector3(clear_w * 0.5, 0.0, 0.0)
	root.add_child(piv_r)
	mats.mark_no_batch(piv_r)
	_build_3d_door_leaf(piv_r, mats, "DoorLeafR", -1.0, leaf_w, leaf_h, door_style, false, cutaway_mat)

	var col_parent: Node3D = vis_parent.get_parent() as Node3D if not is_ext and vis_parent.get_parent() != null else vis_parent
	var closed_body: StaticBody3D = _make_body(col_parent, dname + "_ClosedCol", LAYER_SOLID, mats)
	_add_col_shape(closed_body, "Shape", local_base_center + Vector3(0.0, height_m * 0.5, 0.0), Vector3(clear_w, height_m, 0.24))

	return {
		"piv_l": piv_l,
		"piv_r": piv_r,
		"closed_body": closed_body,
	}


static func _build_mullion_window_with_sky(
	vis_parent: Node3D,
	solid_body: StaticBody3D,
	mats: R30Materials,
	wname: String,
	local_center: Vector3,
	width_m: float,
	height_m: float,
	along_x: bool,
	win_tex: String,
	static_batch: bool,
	cutaway_mat: bool,
	with_sky_backdrop: bool,
	out_sign: float
) -> void:
	var frame_d: float = 0.28
	var sill_h: float = 0.10
	var head_h: float = 0.09
	var jamb_w: float = 0.10
	var mull_t: float = 0.07

	var sill_top_y: float = -height_m * 0.5 + sill_h
	var head_bot_y: float = height_m * 0.5 - head_h
	var inner_w: float = maxf(0.30, width_m - jamb_w * 2.0)
	var inner_h: float = maxf(0.30, head_bot_y - sill_top_y)
	var inner_cy: float = (sill_top_y + head_bot_y) * 0.5
	var glass_sz: Vector3 = Vector3(inner_w, inner_h, 0.02) if along_x else Vector3(0.02, inner_h, inner_w)

	var v_size: Callable = func(sw: float, sh: float, sd: float) -> Vector3:
		return Vector3(sw, sh, sd) if along_x else Vector3(sd, sh, sw)
	var s_off: Callable = func(ds: float, dy: float) -> Vector3:
		return local_center + (Vector3(ds, dy, 0.0) if along_x else Vector3(0.0, dy, ds))

	var glass_mi: MeshInstance3D = MeshInstance3D.new()
	glass_mi.name = wname + "_WindowGlass"
	var bm: BoxMesh = BoxMesh.new()
	bm.size = glass_sz
	glass_mi.mesh = bm
	if not win_tex.is_empty():
		var w_em: float = 0.38 if with_sky_backdrop else 0.45
		glass_mi.material_override = (
			mats.get_cutaway_world_mat(win_tex, Vector2.ONE, Color(1.08, 1.04, 0.98), false, w_em)
			if cutaway_mat
			else mats.get_world_mat(win_tex, Vector2.ONE, Color(1.06, 1.02, 0.96), false, false, 0.45)
		)
	else:
		glass_mi.material_override = mats.get_glass_mat(Color(0.86, 0.94, 0.98, 0.24))
	glass_mi.position = s_off.call(0.0, inner_cy) as Vector3
	glass_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vis_parent.add_child(glass_mi)
	mats._register_mesh_for_batch(glass_mi, static_batch)

	_add_vis_box(vis_parent, mats, wname + "_Sill", s_off.call(0.0, -height_m * 0.5 + sill_h * 0.5) as Vector3, v_size.call(inner_w, sill_h, WALL_T + 0.16) as Vector3, "wood_oak_furniture", 2.0, Color.WHITE, 0.0, static_batch, cutaway_mat)
	_add_vis_box(vis_parent, mats, wname + "_Head", s_off.call(0.0, height_m * 0.5 - head_h * 0.5) as Vector3, v_size.call(inner_w, head_h, WALL_T + 0.12) as Vector3, "timber_beam_dark", 2.0, Color.WHITE, 0.0, static_batch, cutaway_mat)
	for sgn: float in [-1.0, 1.0]:
		_add_vis_box(vis_parent, mats, wname + "_Jamb_%d" % int(sgn), s_off.call(sgn * (width_m * 0.5 - jamb_w * 0.5), 0.0) as Vector3, v_size.call(jamb_w, height_m, frame_d) as Vector3, "timber_beam_dark", 2.0, Color.WHITE, 0.0, static_batch, cutaway_mat)
	_add_vis_box(vis_parent, mats, wname + "_VMull", s_off.call(0.0, inner_cy) as Vector3, v_size.call(mull_t, inner_h, 0.11) as Vector3, "timber_beam_dark", 1.5, Color.WHITE, 0.0, static_batch, cutaway_mat)
	_add_vis_box(vis_parent, mats, wname + "_HMull", s_off.call(0.0, inner_cy) as Vector3, v_size.call(inner_w, mull_t, 0.07) as Vector3, "timber_beam_dark", 1.5, Color.WHITE, 0.0, static_batch, cutaway_mat)

	_add_col_shape(solid_body, wname + "_Col", local_center, v_size.call(width_m, height_m, WALL_T) as Vector3)

	if with_sky_backdrop:
		# Sunlit Afternoon Sky & Warm Town Backdrop mounted 0.38m outside wall centerline (>= 0.18m clear of outer wall face!)
		var off_vec: Vector3 = Vector3(0.0, 0.0, out_sign * 0.38) if along_x else Vector3(out_sign * 0.38, 0.0, 0.0)
		var sky_pos: Vector3 = local_center + off_vec
		var sky_w: float = width_m + 0.85
		var sky_h: float = height_m + 0.85
		var sky_sz: Vector3 = v_size.call(sky_w, sky_h, 0.04) as Vector3
		var sky_mi: MeshInstance3D = _build_sunlit_sky_backdrop_box(
			vis_parent, mats, wname + "_WindowGlassSkyBackdrop", sky_pos, sky_sz, along_x, static_batch
		)
		if sky_mi != null:
			_add_col_shape(solid_body, wname + "_SkyBackdrop_Col", sky_pos, sky_sz)


static func _build_sunlit_sky_backdrop_box(
	parent: Node3D,
	mats: R30Materials,
	bname: String,
	local_center: Vector3,
	size: Vector3,
	_along_x: bool,
	static_batch: bool
) -> MeshInstance3D:
	var hx: float = maxf(0.02, size.x * 0.5)
	var hy: float = maxf(0.02, size.y * 0.5)
	var hz: float = maxf(0.02, size.z * 0.5)
	var col_bot: Color = Color(1.12, 0.98, 0.74)  # Warm golden town bounce
	var col_top: Color = Color(0.84, 0.96, 1.12)  # Sunlit afternoon azure cream sky

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var emit_grad_quad: Callable = func(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, nrm: Vector3, c0: Color, c1: Color, c2: Color, c3: Color) -> void:
		st.set_normal(nrm)
		st.set_color(c0)
		st.set_uv(Vector2(0.25, 0.75))
		st.add_vertex(p0)
		st.set_normal(nrm)
		st.set_color(c1)
		st.set_uv(Vector2(0.25, 0.25))
		st.add_vertex(p1)
		st.set_normal(nrm)
		st.set_color(c2)
		st.set_uv(Vector2(0.75, 0.25))
		st.add_vertex(p2)
		st.set_normal(nrm)
		st.set_color(c0)
		st.set_uv(Vector2(0.25, 0.75))
		st.add_vertex(p0)
		st.set_normal(nrm)
		st.set_color(c2)
		st.set_uv(Vector2(0.75, 0.25))
		st.add_vertex(p2)
		st.set_normal(nrm)
		st.set_color(c3)
		st.set_uv(Vector2(0.75, 0.75))
		st.add_vertex(p3)

	var c: Array[Vector3] = [
		Vector3(-hx, -hy, -hz),
		Vector3( hx, -hy, -hz),
		Vector3( hx,  hy, -hz),
		Vector3(-hx,  hy, -hz),
		Vector3(-hx, -hy,  hz),
		Vector3( hx, -hy,  hz),
		Vector3( hx,  hy,  hz),
		Vector3(-hx,  hy,  hz),
	]
	emit_grad_quad.call(c[5], c[6], c[2], c[1], Vector3(1, 0, 0), col_bot, col_top, col_top, col_bot)
	emit_grad_quad.call(c[0], c[3], c[7], c[4], Vector3(-1, 0, 0), col_bot, col_top, col_top, col_bot)
	emit_grad_quad.call(c[3], c[2], c[6], c[7], Vector3(0, 1, 0), col_top, col_top, col_top, col_top)
	emit_grad_quad.call(c[4], c[5], c[1], c[0], Vector3(0, -1, 0), col_bot, col_bot, col_bot, col_bot)
	emit_grad_quad.call(c[4], c[7], c[6], c[5], Vector3(0, 0, 1), col_bot, col_top, col_top, col_bot)
	emit_grad_quad.call(c[1], c[2], c[3], c[0], Vector3(0, 0, -1), col_bot, col_top, col_top, col_bot)

	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	var mat: ShaderMaterial = mats.get_world_mat(
		"plaster_timber_cream", Vector2.ONE, Color(1.06, 1.02, 0.96), false, false, 0.68, Color(1.0, 0.94, 0.80)
	)
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = bname
	mi.mesh = mesh
	mi.position = local_center
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	mats._register_mesh_for_batch(mi, static_batch)
	return mi


# ---------------------------------------------------------------------------
# 2. ISOLATED ENCLOSED MULTI-FLOOR INTERIOR SHELL API (Y = -120.0)
# ---------------------------------------------------------------------------
static func _subtract_rects_from_rect(base: Rect2, holes: Array[Rect2]) -> Array[Rect2]:
	var pieces: Array[Rect2] = [base]
	for hole: Rect2 in holes:
		if hole.size.x <= 0.04 or hole.size.y <= 0.04:
			continue
		var next_pieces: Array[Rect2] = []
		for p: Rect2 in pieces:
			if not p.intersects(hole):
				next_pieces.append(p)
				continue
			var inter: Rect2 = p.intersection(hole)
			if inter.size.x <= 0.01 or inter.size.y <= 0.01:
				next_pieces.append(p)
				continue
			# Left strip
			if inter.position.x - p.position.x > 0.08:
				next_pieces.append(Rect2(p.position.x, p.position.y, inter.position.x - p.position.x, p.size.y))
			# Right strip
			if p.end.x - inter.end.x > 0.08:
				next_pieces.append(Rect2(inter.end.x, p.position.y, p.end.x - inter.end.x, p.size.y))
			# North (-Z) strip
			if inter.position.y - p.position.y > 0.08:
				next_pieces.append(Rect2(inter.position.x, p.position.y, inter.size.x, inter.position.y - p.position.y))
			# South (+Z) strip
			if p.end.y - inter.end.y > 0.08:
				next_pieces.append(Rect2(inter.position.x, inter.end.y, inter.size.x, p.end.y - inter.end.y))
		pieces = next_pieces
	return pieces


static func _get_ceiling_y_at(hall: Dictionary, lx: float, lz: float) -> float:
	var W: float = float(hall.get("width", 20.0))
	var D: float = float(hall.get("depth", 16.0))
	var wall_top_y: float = float(hall.get("total_h", 9.0))
	var ridge_h: float = float(hall.get("ceiling_ridge_h", 1.55))
	var ridge_along_x: bool = W >= D
	var span_half: float = (D * 0.5 + 0.25) if ridge_along_x else (W * 0.5 + 0.25)
	var coord: float = absf(lz) if ridge_along_x else absf(lx)
	var t: float = clampf(1.0 - coord / maxf(1.0, span_half), 0.0, 1.0)
	return wall_top_y + ridge_h * t


static func build_isolated_interior_shell(parent: Node3D, mats: R30Materials, cfg: Dictionary) -> Dictionary:
	var bid: String = str(cfg.get("id", "interior"))
	var name_zh: String = str(cfg.get("name_zh", bid))
	var pocket_origin: Vector3 = _to_vec3(cfg.get("pocket_origin", Vector3(0.0, -120.0, 0.0)), Vector3(0.0, -120.0, 0.0))
	var int_sz: Vector3 = _to_vec3(cfg.get("int_size", cfg.get("size", Vector3(20.0, 8.8, 16.0))), Vector3(20.0, 8.8, 16.0))
	var W: float = maxf(8.0, float(cfg.get("width", int_sz.x)))
	var D: float = maxf(8.0, float(cfg.get("depth", int_sz.z)))

	var floors: Array[Dictionary] = []
	var raw_floors: Variant = cfg.get("floors", [])
	if raw_floors is Array and not (raw_floors as Array).is_empty():
		for fv: Variant in (raw_floors as Array):
			if fv is Dictionary:
				floors.append((fv as Dictionary).duplicate())
	else:
		floors.append({"idx": 0, "code": "1F", "label_zh": "1F 大厅", "y_local": 0.0, "ceil_h": 4.4})
		floors.append({"idx": 1, "code": "2F", "label_zh": "2F 环廊", "y_local": 4.4, "ceil_h": 4.2})
	floors.sort_custom(func(a: Dictionary, c: Dictionary) -> bool: return int(a.get("idx", 0)) < int(c.get("idx", 0)))

	var min_floor_y: float = float(floors[0].get("y_local", 0.0))
	var top_floor_d: Dictionary = floors[floors.size() - 1]
	var max_floor_top: float = float(top_floor_d.get("y_local", 0.0)) + float(top_floor_d.get("ceil_h", 4.4))
	var total_h: float = maxf(float(cfg.get("total_h", int_sz.y)), max_floor_top)

	var wall_tex: String = str(cfg.get("wall_tex", "plaster_timber_cream"))
	var plinth_tex: String = str(cfg.get("plinth_tex", "stone_foundation"))
	var floor_tex: String = str(cfg.get("floor_tex", "wood_planks_oak"))
	var floor_2f_tex: String = str(cfg.get("floor_2f_tex", floor_tex))
	var basement_wall_tex: String = str(cfg.get("basement_wall_tex", "stone_foundation"))
	var basement_floor_tex: String = str(cfg.get("basement_floor_tex", "plaza_flagstone"))
	var roof_rafter_tex: String = str(cfg.get("roof_rafter_tex", "timber_beam_dark"))
	var window_tex: String = str(cfg.get("window_tex", "window_warm_leaded"))
	if window_tex.is_empty():
		window_tex = "window_warm_leaded"

	var door_style: String = str(cfg.get("door_style", "tavern"))
	var door_w: float = maxf(2.2, float(cfg.get("door_width", 2.8)))
	var door_h: float = clampf(float(cfg.get("door_height", 3.0)), 2.60, 3.80)

	var pocket_root: Node3D = Node3D.new()
	pocket_root.name = "R31InteriorPocket_" + bid
	pocket_root.position = pocket_origin
	pocket_root.visible = false
	parent.add_child(pocket_root)
	mats.mark_no_batch(pocket_root)

	var local_to_world: Callable = func(lp: Vector3) -> Vector3: return lp + pocket_origin
	var world_to_local: Callable = func(wp: Vector3) -> Vector3: return wp - pocket_origin

	var solid_body: StaticBody3D = _make_body(pocket_root, "IntSolidBody", LAYER_SOLID | LAYER_CAMERA_WALL, mats)
	var walk_body: StaticBody3D = _make_body(pocket_root, "IntWalkBody", LAYER_WALKABLE, mats)
	var rail_body: StaticBody3D = _make_body(pocket_root, "IntRailBody", LAYER_GUARDRAIL, mats)

	var floor_groups: Dictionary = {}
	for f: Dictionary in floors:
		var f_idx: int = int(f.get("idx", 0))
		var f_code: String = str(f.get("code", "1F"))
		var fg: Node3D = Node3D.new()
		fg.name = "FloorGroup_" + f_code
		pocket_root.add_child(fg)
		mats.mark_no_batch(fg)
		floor_groups[f_idx] = fg

	var wall_groups: Dictionary = {}
	var curb_groups: Dictionary = {}
	for side_k: String in ["north", "south", "east", "west"]:
		var wg: Node3D = Node3D.new()
		wg.name = "WallGroup_" + side_k.capitalize()
		pocket_root.add_child(wg)
		mats.mark_no_batch(wg)
		wall_groups[side_k] = wg
		var cg: Node3D = Node3D.new()
		cg.name = "CurbGroup_" + side_k.capitalize()
		pocket_root.add_child(cg)
		mats.mark_no_batch(cg)
		curb_groups[side_k] = cg

	var ceiling_grp: Node3D = Node3D.new()
	ceiling_grp.name = "CeilingGroup"
	pocket_root.add_child(ceiling_grp)
	mats.mark_no_batch(ceiling_grp)

	# Collect stair_openings + optional atrium cutouts per floor_idx
	var openings_by_floor: Dictionary = {}
	for f: Dictionary in floors:
		openings_by_floor[int(f.get("idx", 0))] = []
	for so_v: Variant in (cfg.get("stair_openings", []) as Array):
		if so_v is Dictionary:
			var so: Dictionary = so_v as Dictionary
			var fi: int = int(so.get("floor_idx", 1))
			var rect: Rect2 = _to_rect2(so.get("rect_xz", so.get("rect", Rect2())))
			if rect.size.x > 0.05 and rect.size.y > 0.05:
				if not openings_by_floor.has(fi):
					openings_by_floor[fi] = []
				(openings_by_floor[fi] as Array).append(rect)

	if cfg.has("atrium_rect_xz"):
		var ar: Rect2 = _to_rect2(cfg["atrium_rect_xz"])
		if ar.size.x > 0.05 and ar.size.y > 0.05:
			for f: Dictionary in floors:
				var fi: int = int(f.get("idx", 0))
				if fi >= 1:
					(openings_by_floor[fi] as Array).append(ar)
	for ar_v: Variant in (cfg.get("atrium_rects", []) as Array):
		var ar2: Rect2 = _to_rect2(ar_v)
		if ar2.size.x > 0.05 and ar2.size.y > 0.05:
			for f: Dictionary in floors:
				var fi: int = int(f.get("idx", 0))
				if fi >= 1:
					(openings_by_floor[fi] as Array).append(ar2)

	# 1. Build Segmented Floor Slabs (B1 / 1F / 2F) + B1 Basement Vaulted Ribs & 1F Wainscot Curb
	var full_slab_rect: Rect2 = Rect2(-(W - 0.12) * 0.5, -(D - 0.12) * 0.5, W - 0.12, D - 0.12)
	var b1_inner_slab_rect: Rect2 = Rect2(-(W * 0.5 - WALL_T), -(D * 0.5 - WALL_T), W - WALL_T * 2.0, D - WALL_T * 2.0)
	var has_b1: bool = false
	var b1_y: float = -4.2
	for f: Dictionary in floors:
		if int(f.get("idx", 0)) < 0:
			has_b1 = true
			b1_y = float(f.get("y_local", -4.2))
			break
	for f: Dictionary in floors:
		var fi: int = int(f.get("idx", 0))
		var fy: float = float(f.get("y_local", 0.0))
		var fg: Node3D = floor_groups[fi] as Node3D
		var slab_tex: String = basement_floor_tex if fi < 0 else (floor_2f_tex if fi >= 1 else floor_tex)
		var holes: Array[Rect2] = []
		for h_v: Variant in (openings_by_floor.get(fi, []) as Array):
			holes.append(h_v as Rect2)
		var base_rect: Rect2 = b1_inner_slab_rect if (has_b1 and fi == 0) else full_slab_rect
		var strips: Array[Rect2] = _subtract_rects_from_rect(base_rect, holes)
		for si: int in range(strips.size()):
			var sr: Rect2 = strips[si]
			var s_ctr: Vector3 = Vector3(sr.position.x + sr.size.x * 0.5, fy - FLOOR_SLAB_T * 0.5, sr.position.y + sr.size.y * 0.5)
			var s_sz: Vector3 = Vector3(sr.size.x, FLOOR_SLAB_T, sr.size.y)
			_add_vis_box(fg, mats, "FloorSlab_%s_%d" % [str(f.get("code", fi)), si], s_ctr, s_sz, slab_tex, 3.4, Color.WHITE, 0.0, false)
			_add_col_shape(walk_body, "FloorSlab_%s_%d_WalkCol" % [str(f.get("code", fi)), si], s_ctr, s_sz)

	# 2. Corner Posts + B1 Basement Stone Walls (if B1 exists) + 1F/2F Continuous Perimeter Walls
	var post_sz: float = 0.42
	var b1_wall_top: float = 0.0  # Flush with 1F wainscot base since FloorSlab_1F ends at inner wall face when has_b1
	var corner_coords: Array = [
		["NW", -1.0, -1.0, "north"],
		["NE",  1.0, -1.0, "north"],
		["SW", -1.0,  1.0, "south"],
		["SE",  1.0,  1.0, "south"],
	]
	for cc_v: Variant in corner_coords:
		var cc: Array = cc_v as Array
		var tag: String = str(cc[0])
		var sx: float = float(cc[1])
		var sz: float = float(cc[2])
		var target_side: String = str(cc[3])
		var cx: float = sx * (W * 0.5 - 0.19)
		var cz: float = sz * (D * 0.5 - 0.19)
		var wg_corner: Node3D = wall_groups[target_side] as Node3D
		var cg_corner: Node3D = curb_groups[target_side] as Node3D

		if has_b1:
			var b1_fg: Node3D = floor_groups[-1] as Node3D
			var b1_wain_h: float = WAINSCOT_H + CUTCAP_H
			_add_vis_box(b1_fg, mats, "CornerB1Base_" + tag, Vector3(cx, b1_y + WAINSCOT_H * 0.5, cz), Vector3(post_sz, WAINSCOT_H, post_sz), basement_wall_tex, 2.5, Color.WHITE, 0.0, false)
			_add_vis_box(b1_fg, mats, "CornerB1Cap_" + tag, Vector3(cx, b1_y + WAINSCOT_H + CUTCAP_H * 0.5, cz), Vector3(post_sz + 0.08, CUTCAP_H, post_sz + 0.08), "timber_beam_dark", 2.0, Color.WHITE, 0.0, false)
			var b1_corner_top: float = -0.025  # 0.025m clear below 1F FloorSlab top (0.0) at 4cm corner touch
			var b1_up_h: float = b1_corner_top - (b1_y + b1_wain_h)
			if b1_up_h > 0.1:
				_add_vis_box(wg_corner, mats, "CornerB1Upper_" + tag, Vector3(cx, b1_y + b1_wain_h + b1_up_h * 0.5, cz), Vector3(post_sz, b1_up_h, post_sz), basement_wall_tex, 2.8, Color.WHITE, 0.0, false)
			_add_col_shape(solid_body, "CornerB1_Col_" + tag, Vector3(cx, (b1_y + 0.0) * 0.5, cz), Vector3(post_sz, absf(b1_y), post_sz))

		_add_vis_box(cg_corner, mats, "CornerBase_" + tag, Vector3(cx, WAINSCOT_H * 0.5, cz), Vector3(post_sz, WAINSCOT_H, post_sz), plinth_tex, 2.5, Color.WHITE, 0.0, false)
		_add_vis_box(cg_corner, mats, "CornerCap_" + tag, Vector3(cx, WAINSCOT_H + CUTCAP_H * 0.5, cz), Vector3(post_sz + 0.08, CUTCAP_H, post_sz + 0.08), "timber_beam_dark", 2.0, Color.WHITE, 0.0, false)
		var up_y0: float = WAINSCOT_H + CUTCAP_H
		var up_h: float = total_h - up_y0
		_add_vis_box(wg_corner, mats, "CornerUpper_" + tag, Vector3(cx, up_y0 + up_h * 0.5, cz), Vector3(post_sz, up_h, post_sz), roof_rafter_tex, 3.0, Color.WHITE, 0.0, false)
		_add_col_shape(solid_body, "Corner_Col_" + tag, Vector3(cx, total_h * 0.5, cz), Vector3(post_sz, total_h, post_sz))

	var half_x_span: float = W * 0.5 - 0.40
	var half_z_span: float = D * 0.5 - 0.40

	# B1 Stone Vaulted Walls (if B1 floor exists)
	if has_b1:
		var b1_fg: Node3D = floor_groups[-1] as Node3D
		var b1_specs: Array = [
			["north", -half_x_span, half_x_span, -D * 0.5 + WALL_T * 0.5],
			["south", -half_x_span, half_x_span,  D * 0.5 - WALL_T * 0.5],
			["west",  -half_z_span, half_z_span, -W * 0.5 + WALL_T * 0.5],
			["east",  -half_z_span, half_z_span,  W * 0.5 - WALL_T * 0.5],
		]
		for bs_v: Variant in b1_specs:
			var bs: Array = bs_v as Array
			var sname: String = str(bs[0])
			_build_segmented_wall_generic(
				b1_fg, wall_groups[sname] as Node3D, solid_body, mats,
				sname + "_B1", float(bs[1]), float(bs[2]), float(bs[3]),
				b1_y, b1_wall_top, basement_wall_tex, basement_wall_tex,
				[], [], false, false, false
			)
		# B1 perimeter stone vault ceiling ribs under 1F slab (skipping B1->1F stair_openings!)
		var fg_1f_ribs: Node3D = floor_groups[0] as Node3D
		var b1_holes: Array = openings_by_floor.get(0, []) as Array
		var n_ribs: int = maxi(2, int(round(W / 4.8)))
		for ri: int in range(n_ribs):
			var rx: float = lerpf(-W * 0.34, W * 0.34, float(ri) / float(maxi(1, n_ribs - 1)))
			var hits_hole: bool = false
			for hr_v: Variant in b1_holes:
				var hr: Rect2 = hr_v as Rect2
				if rx >= hr.position.x - 0.45 and rx <= hr.end.x + 0.45:
					hits_hole = true
					break
			if not hits_hole:
				_add_vis_box(
					fg_1f_ribs, mats, "B1CeilingVaultBeam_%d" % ri,
					Vector3(rx, -FLOOR_SLAB_T - 0.14, 0.0),
					Vector3(0.26, 0.22, D - 0.90),
					basement_wall_tex, 2.8, Color(0.92, 0.90, 0.86), 0.0, false
				)

	# 3. 1F/2F Windows + 1F South Exit 3D Double Door + Sunlit Sky Backdrops
	var openings_by_wall: Dictionary = {"north": [], "south": [], "east": [], "west": []}
	var exit_door_local: Vector3 = Vector3(0.0, 0.0, D * 0.5 - WALL_T * 0.5)
	(openings_by_wall["south"] as Array).append({
		"s0": -door_w * 0.5, "s1": door_w * 0.5,
		"y0": 0.0, "y1": door_h, "kind": "door", "style": door_style
	})

	var raw_wins: Array = cfg.get("windows", []) as Array
	var win_list: Array[Dictionary] = []
	if raw_wins.is_empty():
		win_list = _generate_interior_windows(W, D, floors, door_w)
	else:
		for rw: Variant in raw_wins:
			if rw is Dictionary:
				win_list.append((rw as Dictionary).duplicate())

	for w: Dictionary in win_list:
		var side: String = _normalize_wall_side(str(w.get("wall", "north")))
		var max_s: float = (half_x_span if (side == "north" or side == "south") else half_z_span) - 0.35
		var ww: float = clampf(float(w.get("w", 1.75)), 0.70, maxf(0.80, max_s * 1.5))
		var wh: float = clampf(float(w.get("h", 1.65)), 0.70, total_h - 1.20)
		var off: float = clampf(float(w.get("offset", 0.0)), -max_s + ww * 0.5, max_s - ww * 0.5)
		var wy: float = clampf(float(w.get("y", 2.05)), 0.75 + wh * 0.5, total_h - 0.50 - wh * 0.5)
		var cand_s0: float = off - ww * 0.5
		var cand_s1: float = off + ww * 0.5
		var cand_y0: float = wy - wh * 0.5
		var cand_y1: float = wy + wh * 0.5

		var clash: bool = false
		for ex: Variant in (openings_by_wall[side] as Array):
			var exd: Dictionary = ex as Dictionary
			var overlap_s: float = minf(cand_s1, float(exd["s1"])) - maxf(cand_s0, float(exd["s0"]))
			var overlap_y: float = minf(cand_y1, float(exd["y1"])) - maxf(cand_y0, float(exd["y0"]))
			if overlap_s > -0.24 and overlap_y > -0.24:
				clash = true
				break
		if not clash:
			(openings_by_wall[side] as Array).append({
				"s0": cand_s0, "s1": cand_s1, "y0": cand_y0, "y1": cand_y1,
				"kind": "window", "tex": str(w.get("tex", window_tex)),
			})

	var split_ys: Array[float] = []
	for f: Dictionary in floors:
		var fy: float = float(f.get("y_local", 0.0))
		if fy > 1.0:
			split_ys.append(fy - 0.12)

	var int_wall_specs: Array = [
		["north", -half_x_span, half_x_span, -D * 0.5 + WALL_T * 0.5],
		["south", -half_x_span, half_x_span,  D * 0.5 - WALL_T * 0.5],
		["west",  -half_z_span, half_z_span, -W * 0.5 + WALL_T * 0.5],
		["east",  -half_z_span, half_z_span,  W * 0.5 - WALL_T * 0.5],
	]
	var exit_door_refs: Dictionary = {}
	var fg_0: Node3D = floor_groups[0] as Node3D
	for iws_v: Variant in int_wall_specs:
		var iws: Array = iws_v as Array
		var sname: String = str(iws[0])
		var d_res: Dictionary = _build_segmented_wall_generic(
			curb_groups[sname] as Node3D, wall_groups[sname] as Node3D, solid_body, mats,
			sname, float(iws[1]), float(iws[2]), float(iws[3]),
			0.0, total_h, wall_tex, plinth_tex,
			openings_by_wall[sname] as Array,
			split_ys, false, false, true, false
		)
		if sname == "south" and not d_res.is_empty():
			exit_door_refs = d_res

	# 4. Sunlit Exterior Exit Alcove behind 1F South Exit Door (ZERO black void, ZERO ZF2!)
	var south_wg: Node3D = wall_groups["south"] as Node3D
	var clear_w: float = maxf(1.20, door_w - 0.40)
	var leaf_w: float = clear_w * 0.5 - 0.008
	var out_alcove_d: float = maxf(1.50, leaf_w + 0.42)
	var out_z_start: float = D * 0.5 + 0.20  # >= 0.03m clear behind StoneArchTop (+0.17) & PortalLintel (+0.11)
	var out_z_back: float = D * 0.5 + out_alcove_d
	var out_mid_z: float = (out_z_start + out_z_back) * 0.5
	var out_span_z: float = out_z_back - out_z_start
	var out_side_h: float = door_h + 0.28
	var out_ceil_y0: float = door_h + 0.08
	var out_ceil_h: float = out_side_h - out_ceil_y0

	_build_sunlit_sky_backdrop_box(
		south_wg, mats, "ExitDoor_WindowGlassSkyBackdrop",
		Vector3(0.0, (out_side_h + 0.06) * 0.5, out_z_back + 0.04),
		Vector3(clear_w + 0.80, out_side_h + 0.24, 0.08), true, false
	)
	_add_col_shape(
		solid_body, "ExitDoorAlcoveBack_Col",
		Vector3(0.0, (out_side_h + 0.06) * 0.5, out_z_back + 0.10),
		Vector3(clear_w + 0.80, out_side_h + 0.24, 0.20)
	)
	for sgn: float in [-1.0, 1.0]:
		_add_vis_box(
			south_wg, mats, "ExitAlcoveSide_%d" % int(sgn),
			Vector3(sgn * (clear_w * 0.5 + 0.14), out_side_h * 0.5, out_mid_z),
			Vector3(0.24, out_side_h, out_span_z),
			plinth_tex, 2.0, Color(1.04, 1.00, 0.92), 0.0, false, false, 0.22
		)
		_add_col_shape(
			solid_body, "ExitAlcoveSide_Col_%d" % int(sgn),
			Vector3(sgn * (clear_w * 0.5 + 0.14), out_side_h * 0.5, out_mid_z),
			Vector3(0.24, out_side_h, out_span_z)
		)
	_add_vis_box(
		south_wg, mats, "ExitAlcoveCeiling",
		Vector3(0.0, out_ceil_y0 + out_ceil_h * 0.5, out_mid_z),
		Vector3(clear_w + 0.04, out_ceil_h, out_span_z),
		"wood_oak_furniture", 1.8, Color(1.06, 0.98, 0.86), 0.0, false, false, 0.30
	)
	var porch_fl_z0: float = D * 0.5 + 0.05
	_add_vis_box(
		south_wg, mats, "ExitAlcovePorchFloor",
		Vector3(0.0, -0.05, (porch_fl_z0 + out_z_back) * 0.5),
		Vector3(clear_w + 0.04, 0.10, maxf(0.60, out_z_back - porch_fl_z0)),
		"plaza_flagstone", 2.0, Color(1.06, 1.02, 0.94), 0.0, false, false, 0.22
	)
	_build_5face_rug(
		fg_0, mats, "ExitThresholdWelcomeRug",
		Vector3(0.0, 0.0, D * 0.5 - 0.92),
		Vector2(maxf(1.50, clear_w), 1.15),
		0.0, Color(0.84, 0.28, 0.22), false
	)

	# 5. Full Architectural Vaulted & Coffered Ceiling Group (ceiling_grp) + Ceiling Camera Collider
	var ceiling_ridge_h: float = clampf(minf(W, D) * 0.11, 1.25, 1.85)
	_build_interior_ceiling_group(
		ceiling_grp, solid_body, mats, W, D, total_h, ceiling_ridge_h, roof_rafter_tex, wall_tex
	)

	# 6. Warm Even Ambient & Corner Fill Lights in floor_groups[f_idx] (Mode A bright, 0 black voids!)
	var all_lights: Array[OmniLight3D] = []
	var flicker_lights: Array[Dictionary] = []
	var light_span: float = maxf(W, D)
	for f: Dictionary in floors:
		var fi: int = int(f.get("idx", 0))
		var fy: float = float(f.get("y_local", 0.0))
		var ch: float = float(f.get("ceil_h", 4.4))
		var fg: Node3D = floor_groups[fi] as Node3D
		var ly: float = fy + clampf(ch * 0.72, 2.55, 3.60)
		var l_col: Color = Color("#FFD492") if fi < 0 else Color("#FFE4B8")
		var main_e: float = 1.85 if fi < 0 else 1.75
		var corner_e: float = 1.45 if fi < 0 else 1.35

		var pts: Array = [
			["Center", Vector3(0.0, ly, 0.0), main_e],
			["NW", Vector3(-W * 0.28, ly - 0.20, -D * 0.25), corner_e],
			["NE", Vector3( W * 0.28, ly - 0.20, -D * 0.25), corner_e],
			["SW", Vector3(-W * 0.28, ly - 0.20,  D * 0.24), corner_e],
			["SE", Vector3( W * 0.28, ly - 0.20,  D * 0.24), corner_e],
		]
		for lp_v: Variant in pts:
			var lpa: Array = lp_v as Array
			var ol: OmniLight3D = OmniLight3D.new()
			ol.name = "FloorFill_%s_%s" % [str(f.get("code", fi)), str(lpa[0])]
			ol.position = lpa[1] as Vector3
			ol.light_color = l_col
			ol.light_energy = float(lpa[2])
			ol.omni_range = maxf(13.0, light_span * 0.85)
			ol.omni_attenuation = 1.05
			ol.shadow_enabled = false
			ol.visible = false
			fg.add_child(ol)
			all_lights.append(ol)

	# Warm sunlit entrance light inside 1F South exit doorway
	var entry_ol: OmniLight3D = OmniLight3D.new()
	entry_ol.name = "SouthEntryDaylightBounce"
	entry_ol.position = Vector3(0.0, 2.35, D * 0.5 - 1.65)
	entry_ol.light_color = Color("#FFF0D2")
	entry_ol.light_energy = 1.40
	entry_ol.omni_range = 10.5
	entry_ol.omni_attenuation = 1.15
	entry_ol.shadow_enabled = false
	entry_ol.visible = false
	fg_0.add_child(entry_ol)
	all_lights.append(entry_ol)

	var stairs_meta: Array[Dictionary] = []
	var audit_items: Array[Dictionary] = []

	return {
		"id": bid,
		"name_zh": name_zh,
		"pocket_root": pocket_root,
		"pocket_origin": pocket_origin,
		"width": W,
		"depth": D,
		"total_h": total_h,
		"ceiling_ridge_h": ceiling_ridge_h,
		"floors": floors,
		"floor_groups": floor_groups,
		"wall_groups": wall_groups,
		"curb_groups": curb_groups,
		"ceiling_grp": ceiling_grp,
		"solid_body": solid_body,
		"walk_body": walk_body,
		"rail_body": rail_body,
		"exit_door_local": Vector3(0.0, 0.0, D * 0.5 - 0.16),
		"entry_spawn_local": Vector3(0.0, 0.0, D * 0.5 - 2.35),
		"exit_piv_l": exit_door_refs.get("piv_l", null),
		"exit_piv_r": exit_door_refs.get("piv_r", null),
		"exit_closed_body": exit_door_refs.get("closed_body", null),
		"exit_open_ratio": 0.0,
		"exit_is_open": false,
		"door_width": door_w,
		"current_floor_idx": 0,
		"stairs_meta": stairs_meta,
		"flicker_lights": flicker_lights,
		"all_lights": all_lights,
		"anim_t": 0.0,
		"audit_items": audit_items,
		"local_to_world": local_to_world,
		"world_to_local": world_to_local,
	}


static func _generate_interior_windows(W: float, D: float, floors: Array[Dictionary], door_w: float) -> Array[Dictionary]:
	var wins: Array[Dictionary] = []
	for f: Dictionary in floors:
		var fi: int = int(f.get("idx", 0))
		if fi < 0:
			continue
		var fy: float = float(f.get("y_local", 0.0))
		var ch: float = float(f.get("ceil_h", 4.4))
		var wy: float = fy + clampf(ch * 0.46, 1.65, 2.25)
		var wh: float = clampf(ch * 0.38, 1.35, 1.95)
		if W >= 16.0:
			for ox: float in [-W * 0.30, 0.0, W * 0.30]:
				wins.append({"wall": "north", "offset": ox, "y": wy, "w": 1.80, "h": wh, "floor_idx": fi})
				if fi >= 1 or absf(ox) > door_w * 0.5 + 1.2:
					wins.append({"wall": "south", "offset": ox, "y": wy, "w": 1.70, "h": wh, "floor_idx": fi})
		else:
			for ox: float in [-W * 0.26, W * 0.26]:
				wins.append({"wall": "north", "offset": ox, "y": wy, "w": 1.65, "h": wh, "floor_idx": fi})
				wins.append({"wall": "south", "offset": ox, "y": wy, "w": 1.55, "h": wh, "floor_idx": fi})
		for side: String in ["west", "east"]:
			if D >= 12.0:
				for oz: float in [-D * 0.24, D * 0.24]:
					wins.append({"wall": side, "offset": oz, "y": wy, "w": 1.70, "h": wh, "floor_idx": fi})
			else:
				wins.append({"wall": side, "offset": 0.0, "y": wy, "w": 1.75, "h": wh, "floor_idx": fi})
	return wins


static func _build_interior_ceiling_group(
	ceiling_grp: Node3D,
	solid_body: StaticBody3D,
	mats: R30Materials,
	W: float, D: float, wall_top_y: float, ridge_h: float,
	rafter_tex: String, wall_tex: String
) -> void:
	# Sloped coffered ceiling deck rising from wall_top_y at eaves to wall_top_y + ridge_h at center ridge
	var ridge_along_x: bool = W >= D
	var span_x: float = W + 0.40
	var span_z: float = D + 0.40
	var hx: float = span_x * 0.5
	var hz: float = span_z * 0.5
	var deck_thick: float = 0.14

	var st_deck: SurfaceTool = SurfaceTool.new()
	st_deck.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_gable: SurfaceTool = SurfaceTool.new()
	st_gable.begin(Mesh.PRIMITIVE_TRIANGLES)

	if ridge_along_x:
		var slope_len: float = sqrt(hz * hz + ridge_h * ridge_h)
		var u_w: float = span_x / 3.2
		var v_s: float = slope_len / 3.2
		var n_pos: Vector3 = Vector3(0.0, hz, ridge_h).normalized()
		var n_neg: Vector3 = Vector3(0.0, hz, -ridge_h).normalized()
		# Underside visible inside room + topside to keep solid ceiling volume
		_emit_quad(st_deck, Vector3( hx, wall_top_y,  hz), Vector3( hx, wall_top_y + ridge_h, 0.0), Vector3(-hx, wall_top_y + ridge_h, 0.0), Vector3(-hx, wall_top_y,  hz), -n_pos, Vector2(u_w, v_s), Vector2(u_w, 0), Vector2(0, 0), Vector2(0, v_s))
		_emit_quad(st_deck, Vector3(-hx, wall_top_y, -hz), Vector3(-hx, wall_top_y + ridge_h, 0.0), Vector3( hx, wall_top_y + ridge_h, 0.0), Vector3( hx, wall_top_y, -hz), -n_neg, Vector2(0, v_s), Vector2(0, 0), Vector2(u_w, 0), Vector2(u_w, v_s))
		_emit_quad(st_deck, Vector3(-hx, wall_top_y + deck_thick,  hz), Vector3(-hx, wall_top_y + ridge_h + deck_thick, 0.0), Vector3( hx, wall_top_y + ridge_h + deck_thick, 0.0), Vector3( hx, wall_top_y + deck_thick,  hz), n_pos, Vector2(0, v_s), Vector2(0, 0), Vector2(u_w, 0), Vector2(u_w, v_s))
		_emit_quad(st_deck, Vector3( hx, wall_top_y + deck_thick, -hz), Vector3( hx, wall_top_y + ridge_h + deck_thick, 0.0), Vector3(-hx, wall_top_y + ridge_h + deck_thick, 0.0), Vector3(-hx, wall_top_y + deck_thick, -hz), n_neg, Vector2(0, v_s), Vector2(0, 0), Vector2(u_w, 0), Vector2(u_w, v_s))
		# Gable wall infill triangles (inward normals)
		var gw_x: float = W * 0.5 - 0.16
		_emit_tri(st_gable, Vector3( gw_x, wall_top_y, -hz), Vector3( gw_x, wall_top_y + ridge_h, 0.0), Vector3( gw_x, wall_top_y,  hz), Vector3(-1, 0, 0), Vector2(0, 1), Vector2(0.5, 0), Vector2(1, 1))
		_emit_tri(st_gable, Vector3(-gw_x, wall_top_y,  hz), Vector3(-gw_x, wall_top_y + ridge_h, 0.0), Vector3(-gw_x, wall_top_y, -hz), Vector3( 1, 0, 0), Vector2(0, 1), Vector2(0.5, 0), Vector2(1, 1))
	else:
		var slope_len: float = sqrt(hx * hx + ridge_h * ridge_h)
		var u_d: float = span_z / 3.2
		var v_s: float = slope_len / 3.2
		var n_pos: Vector3 = Vector3(ridge_h, hx, 0.0).normalized()
		var n_neg: Vector3 = Vector3(-ridge_h, hx, 0.0).normalized()
		_emit_quad(st_deck, Vector3( hx, wall_top_y, -hz), Vector3(0.0, wall_top_y + ridge_h, -hz), Vector3(0.0, wall_top_y + ridge_h,  hz), Vector3( hx, wall_top_y,  hz), -n_pos, Vector2(u_d, v_s), Vector2(u_d, 0), Vector2(0, 0), Vector2(0, v_s))
		_emit_quad(st_deck, Vector3(-hx, wall_top_y,  hz), Vector3(0.0, wall_top_y + ridge_h,  hz), Vector3(0.0, wall_top_y + ridge_h, -hz), Vector3(-hx, wall_top_y, -hz), -n_neg, Vector2(0, v_s), Vector2(0, 0), Vector2(u_d, 0), Vector2(u_d, v_s))
		_emit_quad(st_deck, Vector3( hx, wall_top_y + deck_thick,  hz), Vector3(0.0, wall_top_y + ridge_h + deck_thick,  hz), Vector3(0.0, wall_top_y + ridge_h + deck_thick, -hz), Vector3( hx, wall_top_y + deck_thick, -hz), n_pos, Vector2(0, v_s), Vector2(0, 0), Vector2(u_d, 0), Vector2(u_d, v_s))
		_emit_quad(st_deck, Vector3(-hx, wall_top_y + deck_thick, -hz), Vector3(0.0, wall_top_y + ridge_h + deck_thick, -hz), Vector3(0.0, wall_top_y + ridge_h + deck_thick,  hz), Vector3(-hx, wall_top_y + deck_thick,  hz), n_neg, Vector2(0, v_s), Vector2(0, 0), Vector2(u_d, 0), Vector2(u_d, v_s))
		var gw_z: float = D * 0.5 - 0.16
		_emit_tri(st_gable, Vector3( hx, wall_top_y,  gw_z), Vector3(0.0, wall_top_y + ridge_h,  gw_z), Vector3(-hx, wall_top_y,  gw_z), Vector3(0, 0, -1), Vector2(0, 1), Vector2(0.5, 0), Vector2(1, 1))
		_emit_tri(st_gable, Vector3(-hx, wall_top_y, -gw_z), Vector3(0.0, wall_top_y + ridge_h, -gw_z), Vector3( hx, wall_top_y, -gw_z), Vector3(0, 0,  1), Vector2(0, 1), Vector2(0.5, 0), Vector2(1, 1))

	_commit_st_mesh(ceiling_grp, mats, "CeilingDeck", st_deck, "wood_planks_oak", Color(0.88, 0.74, 0.58), false, false, 0.08, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_commit_st_mesh(ceiling_grp, mats, "CeilingGables", st_gable, wall_tex, Color(0.96, 0.92, 0.86), false, false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	# Heavy Oak Ridge Beam + Tie Beams + King Posts + Angled Rafters + Warm Skylight Bays
	if ridge_along_x:
		_add_vis_box(ceiling_grp, mats, "CeilingRidgeBeam", Vector3(0.0, wall_top_y + ridge_h - 0.16, 0.0), Vector3(W - 0.44, 0.28, 0.30), rafter_tex, 3.0, Color.WHITE, 0.0, false)
		var n_trusses: int = maxi(3, int(round(W / 4.0)))
		var slope_rad: float = atan2(ridge_h, hz)
		var rafter_len: float = sqrt(hz * hz + ridge_h * ridge_h) - 0.35
		for ti: int in range(n_trusses):
			var tx: float = lerpf(-W * 0.38, W * 0.38, float(ti) / float(maxi(1, n_trusses - 1)))
			_add_vis_box(ceiling_grp, mats, "CeilingTieBeam_%d" % ti, Vector3(tx, wall_top_y - 0.16, 0.0), Vector3(0.24, 0.26, D - 0.78), rafter_tex, 3.0, Color.WHITE, 0.0, false)
			var kp_bot: float = wall_top_y
			var kp_top: float = wall_top_y + ridge_h - 0.34
			if kp_top - kp_bot > 0.20:
				_add_vis_box(ceiling_grp, mats, "CeilingKingPost_%d" % ti, Vector3(tx, (kp_bot + kp_top) * 0.5, 0.0), Vector3(0.20, kp_top - kp_bot, 0.20), rafter_tex, 2.0, Color.WHITE, 0.0, false)
			for sgn: float in [-1.0, 1.0]:
				var r_mi: MeshInstance3D = _add_vis_box(
					ceiling_grp, mats, "CeilingRafter_%d_%d" % [ti, int(sgn)],
					Vector3(tx, wall_top_y + ridge_h * 0.5 - 0.14, sgn * hz * 0.5),
					Vector3(0.18, 0.18, rafter_len), rafter_tex, 2.5, Color.WHITE, 0.0, false
				)
				r_mi.rotation.x = sgn * slope_rad
		# Warm Skylight Glow Coffer Panels tucked cleanly between trusses
		for si: int in range(n_trusses - 1):
			var x0: float = lerpf(-W * 0.38, W * 0.38, float(si) / float(maxi(1, n_trusses - 1)))
			var x1: float = lerpf(-W * 0.38, W * 0.38, float(si + 1) / float(maxi(1, n_trusses - 1)))
			var sx: float = (x0 + x1) * 0.5
			var bay_w: float = maxf(0.80, absf(x1 - x0) - 0.52)
			for sgn: float in [-1.0, 1.0]:
				var sk_mi: MeshInstance3D = _add_vis_box(
					ceiling_grp, mats, "CeilingSkylight_%d_%d" % [si, int(sgn)],
					Vector3(sx, wall_top_y + ridge_h * 0.60 - 0.07, sgn * hz * 0.40),
					Vector3(bay_w, 0.05, minf(1.80, hz * 0.46)),
					"window_warm_leaded", 1.6, Color(1.15, 1.06, 0.88), 0.0, false, false, 0.36,
					GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				)
				sk_mi.rotation.x = sgn * slope_rad
	else:
		_add_vis_box(ceiling_grp, mats, "CeilingRidgeBeam", Vector3(0.0, wall_top_y + ridge_h - 0.16, 0.0), Vector3(0.30, 0.28, D - 0.44), rafter_tex, 3.0, Color.WHITE, 0.0, false)
		var n_trusses: int = maxi(3, int(round(D / 4.0)))
		var slope_rad: float = atan2(ridge_h, hx)
		var rafter_len: float = sqrt(hx * hx + ridge_h * ridge_h) - 0.35
		for ti: int in range(n_trusses):
			var tz: float = lerpf(-D * 0.38, D * 0.38, float(ti) / float(maxi(1, n_trusses - 1)))
			_add_vis_box(ceiling_grp, mats, "CeilingTieBeam_%d" % ti, Vector3(0.0, wall_top_y - 0.16, tz), Vector3(W - 0.78, 0.26, 0.24), rafter_tex, 3.0, Color.WHITE, 0.0, false)
			var kp_bot: float = wall_top_y
			var kp_top: float = wall_top_y + ridge_h - 0.34
			if kp_top - kp_bot > 0.20:
				_add_vis_box(ceiling_grp, mats, "CeilingKingPost_%d" % ti, Vector3(0.0, (kp_bot + kp_top) * 0.5, tz), Vector3(0.20, kp_top - kp_bot, 0.20), rafter_tex, 2.0, Color.WHITE, 0.0, false)
			for sgn: float in [-1.0, 1.0]:
				var r_mi: MeshInstance3D = _add_vis_box(
					ceiling_grp, mats, "CeilingRafter_%d_%d" % [ti, int(sgn)],
					Vector3(sgn * hx * 0.5, wall_top_y + ridge_h * 0.5 - 0.14, tz),
					Vector3(rafter_len, 0.18, 0.18), rafter_tex, 2.5, Color.WHITE, 0.0, false
				)
				r_mi.rotation.z = -sgn * slope_rad
		for si: int in range(n_trusses - 1):
			var z0: float = lerpf(-D * 0.38, D * 0.38, float(si) / float(maxi(1, n_trusses - 1)))
			var z1: float = lerpf(-D * 0.38, D * 0.38, float(si + 1) / float(maxi(1, n_trusses - 1)))
			var sz: float = (z0 + z1) * 0.5
			var bay_d: float = maxf(0.80, absf(z1 - z0) - 0.52)
			for sgn: float in [-1.0, 1.0]:
				var sk_mi: MeshInstance3D = _add_vis_box(
					ceiling_grp, mats, "CeilingSkylight_%d_%d" % [si, int(sgn)],
					Vector3(sgn * hx * 0.40, wall_top_y + ridge_h * 0.60 - 0.07, sz),
					Vector3(minf(1.80, hx * 0.46), 0.05, bay_d),
					"window_warm_leaded", 1.6, Color(1.15, 1.06, 0.88), 0.0, false, false, 0.36,
					GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				)
				sk_mi.rotation.z = -sgn * slope_rad

	# Solid Ceiling Camera Blocker (LAYER_CAMERA_WALL only -> keeps Free 3D upward camera strictly inside!)
	var cam_ceil_body: StaticBody3D = _make_body(ceiling_grp, "CeilingCameraBlocker", LAYER_CAMERA_WALL, mats)
	_add_col_shape(cam_ceil_body, "CeilingDeck_CamCol", Vector3(0.0, wall_top_y + 0.16, 0.0), Vector3(W, 0.28, D))
	if solid_body != null:
		_add_col_shape(solid_body, "CeilingRidge_Col", Vector3(0.0, wall_top_y + ridge_h + 0.20, 0.0), Vector3(W, 0.20, D))


# ---------------------------------------------------------------------------
# 3. INTERIOR STAIRCASE, CHANDELIER, PROPS & DECOR HELPERS
# ---------------------------------------------------------------------------
static func _get_floor_parent(hall: Dictionary, floor_idx: int) -> Node3D:
	var fgroups: Dictionary = hall.get("floor_groups", {}) as Dictionary
	if fgroups.has(floor_idx):
		return fgroups[floor_idx] as Node3D
	if fgroups.has(0):
		return fgroups[0] as Node3D
	return hall.get("pocket_root", null) as Node3D


static func _get_interior_col_body(hall: Dictionary, col_layer: int) -> StaticBody3D:
	if col_layer == LAYER_WALKABLE:
		return hall["walk_body"] as StaticBody3D
	if col_layer == LAYER_GUARDRAIL:
		return hall["rail_body"] as StaticBody3D
	return hall["solid_body"] as StaticBody3D


static func add_interior_staircase(
	hall: Dictionary,
	mats: R30Materials,
	sname: String,
	from_floor: int,
	to_floor: int,
	bot_local: Vector3,
	top_local: Vector3,
	width_m: float,
	steps: int,
	step_tex: String = "wood_oak_furniture",
	cheek_tex: String = "timber_beam_dark"
) -> void:
	var parent_fg: Node3D = _get_floor_parent(hall, from_floor)
	var eff_w: float = maxf(2.2, width_m)
	var n_steps: int = maxi(8, steps)

	var stair_root: Node3D = Node3D.new()
	stair_root.name = sname
	parent_fg.add_child(stair_root)
	mats.mark_no_batch(stair_root)

	var delta: Vector3 = top_local - bot_local
	var rise: float = delta.y
	var horiz: Vector2 = Vector2(delta.x, delta.z)
	var run: float = maxf(0.5, horiz.length())
	var fwd: Vector3 = Vector3(horiz.x, 0.0, horiz.y).normalized()
	var yaw_rad: float = atan2(-fwd.x, -fwd.z)
	var yaw_deg: float = rad_to_deg(yaw_rad)
	var pitch: float = atan2(rise, run)
	var slope_len: float = sqrt(run * run + rise * rise)
	var stair_basis: Basis = Basis(Vector3.UP, yaw_rad) * Basis(Vector3.RIGHT, pitch)

	# Build Treads & Underbody cleanly inside stair_root (automatically picked up by g_stairs!)
	var step_rise: float = rise / float(n_steps)
	var step_run: float = run / float(n_steps)
	var tread_h: float = clampf(step_rise * 0.48, 0.08, 0.14)

	var st_steps: SurfaceTool = SurfaceTool.new()
	st_steps.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_base: SurfaceTool = SurfaceTool.new()
	st_base.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i: int in range(n_steps):
		var t_mid: float = (float(i) + 0.5) / float(n_steps)
		var step_top_local: float = float(i + 1) * step_rise
		var base_top_local: float = maxf(0.02, step_top_local - tread_h)
		_append_box_uv(st_steps, Vector3(0.0, step_top_local - tread_h * 0.5, -t_mid * run), Vector3(eff_w, tread_h, step_run + 0.04), 1.8)
		_append_box_uv(st_base, Vector3(0.0, base_top_local * 0.5, -t_mid * run), Vector3(eff_w - 0.06, base_top_local, step_run), 2.0)

	var mi_treads: MeshInstance3D = _commit_st_mesh(stair_root, mats, "Treads", st_steps, step_tex, Color.WHITE, false, false)
	mi_treads.position = bot_local
	mi_treads.rotation.y = yaw_rad

	var mi_base: MeshInstance3D = _commit_st_mesh(stair_root, mats, "Underbody", st_base, cheek_tex, Color(0.95, 0.92, 0.88), false, false)
	mi_base.position = bot_local
	mi_base.rotation.y = yaw_rad

	# Smooth walkable RampCol StaticBody3D on LAYER_WALKABLE directly inside stair_root
	var ramp_thick: float = 0.28
	var ramp_n: Vector3 = Vector3(0.0, cos(pitch), sin(pitch))
	var ramp_body: StaticBody3D = _make_body(stair_root, "RampCol", LAYER_WALKABLE, mats)
	ramp_body.position = bot_local
	ramp_body.rotation.y = yaw_rad
	var r_cs: CollisionShape3D = CollisionShape3D.new()
	r_cs.name = "Shape"
	var r_bx: BoxShape3D = BoxShape3D.new()
	r_bx.size = Vector3(eff_w, ramp_thick, slope_len + 0.20)
	r_cs.shape = r_bx
	r_cs.position = Vector3(0.0, rise * 0.5, -run * 0.5) - ramp_n * (ramp_thick * 0.5 - 0.03)
	r_cs.rotation.x = pitch
	ramp_body.add_child(r_cs)

	# Side Timber Stringers, Posts, Solid Handrails & Guardrail Colliders
	var rail_body: StaticBody3D = _make_body(stair_root, "StairRailsCol", LAYER_GUARDRAIL, mats)
	for sgn: float in [-1.0, 1.0]:
		var sx: float = sgn * (eff_w * 0.5 + 0.08)
		var stringer_mi: MeshInstance3D = MeshInstance3D.new()
		stringer_mi.name = "StairRailStringer_%d" % int(sgn)
		stringer_mi.mesh = mats.make_box_mesh(Vector3(0.14, 0.22, slope_len + 0.12), cheek_tex, 2.0, Color.WHITE)
		stringer_mi.transform = Transform3D(stair_basis, bot_local + Basis(Vector3.UP, yaw_rad) * Vector3(sx, rise * 0.5 - 0.06, -run * 0.5))
		stringer_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		stair_root.add_child(stringer_mi)
		mats.mark_no_batch(stringer_mi)

		var rail_mi: MeshInstance3D = MeshInstance3D.new()
		rail_mi.name = "Handrail_%d" % int(sgn)
		rail_mi.mesh = mats.make_box_mesh(Vector3(0.11, 0.11, slope_len + 0.18), cheek_tex, 2.0, Color.WHITE)
		rail_mi.transform = Transform3D(stair_basis, bot_local + Basis(Vector3.UP, yaw_rad) * Vector3(sx, rise * 0.5 + 0.94, -run * 0.5))
		rail_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		stair_root.add_child(rail_mi)
		mats.mark_no_batch(rail_mi)

		for pi: int in range(4):
			var pt: float = float(pi) / 3.0
			var p_pos: Vector3 = bot_local + Basis(Vector3.UP, yaw_rad) * Vector3(sx, pt * rise + 0.46, -pt * run)
			_add_vis_box(stair_root, mats, "Post_%d_%d" % [int(sgn), pi], p_pos, Vector3(0.11, 0.92, 0.11), cheek_tex, 1.4, Color.WHITE, yaw_deg, false)

		var g_cs: CollisionShape3D = CollisionShape3D.new()
		g_cs.name = "RailCol_%d" % int(sgn)
		var g_bx: BoxShape3D = BoxShape3D.new()
		g_bx.size = Vector3(0.16, 1.45, slope_len + 0.14)
		g_cs.shape = g_bx
		g_cs.transform = Transform3D(stair_basis, bot_local + Basis(Vector3.UP, yaw_rad) * Vector3(sx, rise * 0.5 + 0.44, -run * 0.5))
		rail_body.add_child(g_cs)

	var stairs_meta: Array = hall.get("stairs_meta", []) as Array
	stairs_meta.append({
		"name": sname,
		"from_floor": from_floor,
		"to_floor": to_floor,
		"bot_local": bot_local,
		"top_local": top_local,
		"width": eff_w,
	})


static func add_ceiling_chandelier(
	hall: Dictionary,
	mats: R30Materials,
	cname: String,
	local_pos: Vector3,
	drop_h: float,
	radius: float,
	light_energy: float = 2.4,
	light_range: float = 16.0
) -> void:
	var ceiling_grp: Node3D = hall["ceiling_grp"] as Node3D
	var wall_top_y: float = float(hall.get("total_h", 9.0))
	var deck_y: float = _get_ceiling_y_at(hall, local_pos.x, local_pos.z)

	# Determine ceiling anchor & ring height so chain ALWAYS extends cleanly INTO ceiling beam/deck!
	var anchor_y: float = local_pos.y
	var eff_drop: float = maxf(0.65, drop_h)
	if local_pos.y < wall_top_y - 0.65:
		# Caller passed target ring height (local_pos.y) -> span all the way from ceiling deck down to local_pos.y
		anchor_y = deck_y + 0.04
		eff_drop = maxf(0.80, anchor_y - local_pos.y)
	else:
		# Caller passed beam/ceiling mount height -> add upper iron stem from anchor_y up into deck_y + 0.12
		anchor_y = local_pos.y
		if deck_y + 0.10 > anchor_y:
			var stem_h: float = (deck_y + 0.12) - (anchor_y - 0.04)
			_add_vis_box(
				ceiling_grp, mats, cname + "_CeilingStem",
				Vector3(local_pos.x, (anchor_y - 0.04 + deck_y + 0.12) * 0.5, local_pos.z),
				Vector3(0.10, stem_h, 0.10), "curb_stone", 1.0, Color(0.28, 0.30, 0.35), 0.0, false
			)

	# Solid iron ceiling rosette bracket embedded into ceiling deck (ZERO floating apexes!)
	_add_vis_box(
		ceiling_grp, mats, cname + "_CeilingRosette",
		Vector3(local_pos.x, deck_y - 0.03, local_pos.z),
		Vector3(0.36, 0.14, 0.36), "curb_stone", 1.0, Color(0.28, 0.30, 0.35), 0.0, false
	)

	var ch: Node3D = R27Props3D.add_3d_wrought_chandelier(
		ceiling_grp, mats, cname, Vector3(local_pos.x, anchor_y, local_pos.z),
		eff_drop, maxf(0.65, radius), true, light_energy, light_range, false
	)
	var ol: OmniLight3D = ch.get_node_or_null("ChandelierLight") as OmniLight3D
	if ol != null:
		ol.visible = false
		(hall["all_lights"] as Array).append(ol)
		(hall["flicker_lights"] as Array).append({
			"light": ol,
			"base": light_energy,
			"phase": local_pos.x * 0.6 + local_pos.z * 0.8,
		})


static func add_floor_prop_box(
	hall: Dictionary,
	mats: R30Materials,
	floor_idx: int,
	pname: String,
	local_center: Vector3,
	size: Vector3,
	tex_key: String,
	tile_m: float = 1.6,
	tint: Color = Color.WHITE,
	yaw_deg: float = 0.0,
	add_col: bool = true,
	col_layer: int = LAYER_SOLID,
	emissive: float = 0.0
) -> MeshInstance3D:
	var fg: Node3D = _get_floor_parent(hall, floor_idx)
	var mi: MeshInstance3D = _add_vis_box(
		fg, mats, pname, local_center, size, tex_key, tile_m, tint, yaw_deg, false, false, emissive
	)
	if add_col:
		var body: StaticBody3D = _get_interior_col_body(hall, col_layer)
		_add_col_shape(body, pname + "_Col", local_center, size, Vector3(0.0, yaw_deg, 0.0))
	return mi


static func add_floor_rug(
	hall: Dictionary,
	mats: R30Materials,
	floor_idx: int,
	rname: String,
	local_pos: Vector3,
	size_xz: Vector2,
	yaw_deg: float,
	tint: Color
) -> void:
	var fg: Node3D = _get_floor_parent(hall, floor_idx)
	_build_5face_rug(fg, mats, rname, local_pos, size_xz, yaw_deg, tint, false)


static func add_floor_wall_sconce(
	hall: Dictionary,
	mats: R30Materials,
	floor_idx: int,
	wall_side: String,
	sname: String,
	local_pos: Vector3,
	yaw_deg: float,
	energy: float = 1.9,
	range_m: float = 13.0
) -> void:
	var side_k: String = _normalize_wall_side(wall_side)
	var wgroups: Dictionary = hall.get("wall_groups", {}) as Dictionary
	var fg: Node3D = _get_floor_parent(hall, floor_idx)
	var vis_parent: Node3D = wgroups.get(side_k, fg) as Node3D

	var g: Node3D = Node3D.new()
	g.name = sname
	g.position = local_pos
	g.rotation_degrees.y = yaw_deg
	vis_parent.add_child(g)
	mats.mark_no_batch(g)

	var iron: Color = Color(0.28, 0.30, 0.34)
	var brass: Color = Color(1.22, 0.96, 0.44)
	_add_vis_box(g, mats, "Backplate", Vector3(0.0, 0.0, 0.03), Vector3(0.16, 0.34, 0.05), "curb_stone", 0.8, iron, 0.0, false)
	_add_vis_box(g, mats, "BracketArm", Vector3(0.0, 0.02, 0.14), Vector3(0.06, 0.06, 0.22), "curb_stone", 0.6, iron, 0.0, false)
	_add_vis_box(g, mats, "Cup", Vector3(0.0, 0.06, 0.24), Vector3(0.14, 0.05, 0.14), "wood_oak_furniture", 0.6, brass, 0.0, false)
	_add_vis_box(g, mats, "Candle", Vector3(0.0, 0.17, 0.24), Vector3(0.065, 0.18, 0.065), "plaster_timber_cream", 0.6, Color(1.06, 0.98, 0.84), 0.0, false)
	_add_vis_box(g, mats, "Flame", Vector3(0.0, 0.30, 0.24), Vector3(0.06, 0.10, 0.06), "plaster_timber_cream", 0.6, Color(1.08, 0.86, 0.44), 45.0, false, false, 1.75, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	# Put the warm sconce light inside floor_groups[floor_idx] so rotating walls in Mode A never dims the room!
	var basis_y: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var ol: OmniLight3D = OmniLight3D.new()
	ol.name = sname + "_Light"
	ol.position = local_pos + basis_y * Vector3(0.0, 0.24, 0.55)
	ol.light_color = Color("#FFBF6E")
	ol.light_energy = energy
	ol.omni_range = range_m
	ol.omni_attenuation = 1.25
	ol.shadow_enabled = false
	ol.visible = false
	fg.add_child(ol)
	(hall["all_lights"] as Array).append(ol)
	(hall["flicker_lights"] as Array).append({
		"light": ol,
		"base": energy,
		"phase": local_pos.x * 0.8 + local_pos.z * 0.6,
	})


# ---------------------------------------------------------------------------
# Reusable Floor- & Wall-Scoped Furniture / Prop Helpers
# ---------------------------------------------------------------------------
static func add_oak_table_set(
	hall: Dictionary,
	mats: R30Materials,
	floor_idx: int,
	tname: String,
	local_base: Vector3,
	size_xz: Vector2,
	yaw_deg: float = 0.0,
	with_benches: bool = true,
	with_mugs: bool = false
) -> void:
	var fg_parent: Node3D = _get_floor_parent(hall, floor_idx)
	var solid_body: StaticBody3D = hall["solid_body"] as StaticBody3D
	var fg: Node3D = Node3D.new()
	fg.name = tname
	fg.position = local_base
	fg.rotation_degrees.y = yaw_deg
	fg_parent.add_child(fg)
	mats.mark_no_batch(fg)

	var tw: float = maxf(0.80, size_xz.x)
	var td: float = maxf(0.80, size_xz.y)
	var basis_y: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))

	_add_vis_box(fg, mats, "TableTop", Vector3(0.0, 0.76, 0.0), Vector3(tw, 0.08, td), "wood_oak_furniture", 2.0, Color.WHITE, 0.0, false)
	var lx: float = maxf(0.24, tw * 0.5 - 0.16)
	var lz: float = maxf(0.24, td * 0.5 - 0.16)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_add_vis_box(fg, mats, "Leg_%d_%d" % [int(sx), int(sz)], Vector3(sx * lx, 0.36, sz * lz), Vector3(0.11, 0.72, 0.11), "timber_beam_dark", 1.2, Color.WHITE, 0.0, false)
	_add_col_shape(solid_body, tname + "_TableCol", local_base + basis_y * Vector3(0.0, 0.40, 0.0), Vector3(tw, 0.80, td), Vector3(0.0, yaw_deg, 0.0))

	if with_benches:
		var along_x: bool = tw >= td
		var blen: float = (tw * 0.90) if along_x else (td * 0.90)
		var b_off: float = (td * 0.5 + 0.36) if along_x else (tw * 0.5 + 0.36)
		for sgn: float in [-1.0, 1.0]:
			var bpos: Vector3 = Vector3(0.0, 0.0, sgn * b_off) if along_x else Vector3(sgn * b_off, 0.0, 0.0)
			var bsz: Vector3 = Vector3(blen, 0.08, 0.36) if along_x else Vector3(0.36, 0.08, blen)
			_add_vis_box(fg, mats, "BenchSeat_%d" % int(sgn), bpos + Vector3(0.0, 0.44, 0.0), bsz, "wood_oak_furniture", 2.0, Color.WHITE, 0.0, false)
			var leg_span: float = maxf(0.20, blen * 0.5 - 0.14)
			for ls: float in [-1.0, 1.0]:
				var lpos: Vector3 = bpos + (Vector3(ls * leg_span, 0.20, 0.0) if along_x else Vector3(0.0, 0.20, ls * leg_span))
				var lsz: Vector3 = Vector3(0.10, 0.40, 0.28) if along_x else Vector3(0.28, 0.40, 0.10)
				_add_vis_box(fg, mats, "BenchLeg_%d_%d" % [int(sgn), int(ls)], lpos, lsz, "timber_beam_dark", 1.2, Color.WHITE, 0.0, false)
			var bcol_sz: Vector3 = Vector3(blen, 0.48, 0.36) if along_x else Vector3(0.36, 0.48, blen)
			_add_col_shape(solid_body, "%s_BenchCol_%d" % [tname, int(sgn)], local_base + basis_y * (bpos + Vector3(0.0, 0.24, 0.0)), bcol_sz, Vector3(0.0, yaw_deg, 0.0))

	if with_mugs:
		R27Props3D.add_3d_beer_mugs(fg, mats, tname + "_Mugs", Vector3(tw * 0.18, 0.80, 0.0), 0.95, 15.0)
		R27Props3D.add_3d_lantern(fg, mats, tname + "_Candle", Vector3(-tw * 0.22, 0.80, 0.0), 0.30, 0.38, 1.35, false)


static func add_bookshelf(
	hall: Dictionary,
	mats: R30Materials,
	floor_idx: int,
	sname: String,
	local_base: Vector3,
	width: float,
	height: float,
	yaw_deg: float = 0.0
) -> void:
	var fg_parent: Node3D = _get_floor_parent(hall, floor_idx)
	var solid_body: StaticBody3D = hall["solid_body"] as StaticBody3D
	var fg: Node3D = Node3D.new()
	fg.name = sname
	fg.position = local_base
	fg.rotation_degrees.y = yaw_deg
	fg_parent.add_child(fg)
	mats.mark_no_batch(fg)

	var depth: float = 0.52
	_add_vis_box(fg, mats, "CaseFrame", Vector3(0.0, height * 0.5, -0.06), Vector3(width, height, depth - 0.12), "wood_oak_furniture", 2.2, Color.WHITE, 0.0, false)
	_add_vis_box(fg, mats, "Cornice", Vector3(0.0, height + 0.09, 0.0), Vector3(width + 0.12, 0.12, depth + 0.08), "timber_beam_dark", 2.0, Color.WHITE, 0.0, false)
	R27Props3D.add_3d_bookshelf_books(fg, mats, "Books3D", Vector3(0.0, height * 0.5 - 0.10, depth * 0.5 - 0.12), maxf(0.6, width - 0.14), maxf(0.6, height - 0.56), 0.0)
	var basis_y: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	_add_col_shape(solid_body, sname + "_Col", local_base + basis_y * Vector3(0.0, (height + 0.15) * 0.5, 0.0), Vector3(width + 0.08, height + 0.15, depth + 0.06), Vector3(0.0, yaw_deg, 0.0))


static func add_crate_stack(
	hall: Dictionary,
	mats: R30Materials,
	floor_idx: int,
	cname: String,
	local_base: Vector3,
	yaw_deg: float = 0.0,
	tex_key: String = "market_fruit_crates",
	crate_tint: Color = Color.WHITE
) -> void:
	var fg_parent: Node3D = _get_floor_parent(hall, floor_idx)
	var solid_body: StaticBody3D = hall["solid_body"] as StaticBody3D
	var fg: Node3D = Node3D.new()
	fg.name = cname
	fg.position = local_base
	fg.rotation_degrees.y = yaw_deg
	fg_parent.add_child(fg)
	mats.mark_no_batch(fg)

	var basis_y: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var t0: String = "wood_oak_furniture" if tex_key == "market_fruit_crates" else tex_key
	var t2: String = "harbor_wood_pier" if tex_key == "market_fruit_crates" else tex_key
	var crates: Array = [
		[Vector3(-0.36, 0.36, 0.0), Vector3(0.72, 0.72, 0.72), 4.0, t0],
		[Vector3( 0.42, 0.34, 0.14), Vector3(0.68, 0.68, 0.68), -8.0, tex_key],
		[Vector3(-0.04, 1.02, 0.06), Vector3(0.60, 0.60, 0.60), 14.0, t2],
	]
	for i: int in range(crates.size()):
		var ca: Array = crates[i] as Array
		var pos: Vector3 = ca[0] as Vector3
		var sz: Vector3 = ca[1] as Vector3
		var cy: float = float(ca[2])
		_add_vis_box(fg, mats, "Crate_%d" % i, pos, sz, str(ca[3]), 1.6, crate_tint, cy, false)
		_add_col_shape(solid_body, "%s_Col_%d" % [cname, i], local_base + basis_y * pos, sz, Vector3(0.0, yaw_deg + cy, 0.0))


static func add_bed(
	hall: Dictionary,
	mats: R30Materials,
	floor_idx: int,
	bname: String,
	local_base: Vector3,
	yaw_deg: float = 0.0,
	quilt_tint: Color = Color.WHITE
) -> void:
	var fg_parent: Node3D = _get_floor_parent(hall, floor_idx)
	var solid_body: StaticBody3D = hall["solid_body"] as StaticBody3D
	var fg: Node3D = Node3D.new()
	fg.name = bname
	fg.position = local_base
	fg.rotation_degrees.y = yaw_deg
	fg_parent.add_child(fg)
	mats.mark_no_batch(fg)

	_add_vis_box(fg, mats, "BedFrame", Vector3(0.0, 0.21, 0.06), Vector3(1.32, 0.42, 1.94), "wood_oak_furniture", 2.0, Color.WHITE, 0.0, false)
	_add_vis_box(fg, mats, "Headboard", Vector3(0.0, 0.62, -0.97), Vector3(1.38, 1.24, 0.12), "timber_beam_dark", 2.0, Color.WHITE, 0.0, false)
	_add_vis_box(fg, mats, "Quilt", Vector3(0.0, 0.49, 0.24), Vector3(1.24, 0.14, 1.50), "bed_quilt_plaid", 1.8, quilt_tint, 0.0, false)
	_add_vis_box(fg, mats, "Pillow", Vector3(0.0, 0.50, -0.68), Vector3(0.96, 0.16, 0.34), "plaster_timber_cream", 1.0, Color(1.02, 1.00, 0.96), 0.0, false)

	var basis_y: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	_add_col_shape(solid_body, bname + "_BaseCol", local_base + basis_y * Vector3(0.0, 0.30, 0.06), Vector3(1.32, 0.60, 1.94), Vector3(0.0, yaw_deg, 0.0))
	_add_col_shape(solid_body, bname + "_HeadCol", local_base + basis_y * Vector3(0.0, 0.62, -0.97), Vector3(1.38, 1.24, 0.14), Vector3(0.0, yaw_deg, 0.0))


static func add_counter(
	hall: Dictionary,
	mats: R30Materials,
	floor_idx: int,
	cname: String,
	local_base: Vector3,
	length: float,
	depth: float,
	height: float,
	yaw_deg: float = 0.0,
	tex_key: String = "wood_oak_furniture"
) -> void:
	var fg_parent: Node3D = _get_floor_parent(hall, floor_idx)
	var solid_body: StaticBody3D = hall["solid_body"] as StaticBody3D
	var fg: Node3D = Node3D.new()
	fg.name = cname
	fg.position = local_base
	fg.rotation_degrees.y = yaw_deg
	fg_parent.add_child(fg)
	mats.mark_no_batch(fg)

	var body_h: float = maxf(0.30, height - 0.09)
	_add_vis_box(fg, mats, "CounterBody", Vector3(0.0, body_h * 0.5, 0.0), Vector3(length, body_h, depth), "tavern_wood_wainscot", 2.5, Color.WHITE, 0.0, false)
	_add_vis_box(fg, mats, "CounterTop", Vector3(0.0, body_h + 0.045, 0.0), Vector3(length + 0.14, 0.09, depth + 0.14), tex_key, 2.5, Color.WHITE, 0.0, false)
	var basis_y: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	_add_col_shape(solid_body, cname + "_Col", local_base + basis_y * Vector3(0.0, height * 0.5, 0.0), Vector3(length + 0.14, height, depth + 0.14), Vector3(0.0, yaw_deg, 0.0))


static func add_barrel_cluster(
	hall: Dictionary,
	mats: R30Materials,
	floor_idx: int,
	cname: String,
	local_base: Vector3,
	count: int = 3,
	yaw_deg: float = 0.0
) -> void:
	var fg_parent: Node3D = _get_floor_parent(hall, floor_idx)
	var solid_body: StaticBody3D = hall["solid_body"] as StaticBody3D
	var fg: Node3D = Node3D.new()
	fg.name = cname
	fg.position = local_base
	fg.rotation_degrees.y = yaw_deg
	fg_parent.add_child(fg)
	mats.mark_no_batch(fg)

	var offsets: Array[Vector3] = [
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.94, 0.0, 0.18),
		Vector3(0.42, 0.0, -0.92),
		Vector3(-0.92, 0.0, -0.24),
		Vector3(0.04, 0.90, 0.03),
	]
	var basis_y: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	var n: int = clampi(count, 1, offsets.size())
	for i: int in range(n):
		var off: Vector3 = offsets[i]
		var bn: String = "Barrel_%d" % i
		var hoop_shift: float = 0.0 if (i == 0 or i == 4) else (0.045 if (i % 2 == 1) else -0.045)
		_add_vis_box(fg, mats, bn + "_Body", off + Vector3(0.0, 0.45, 0.0), Vector3(0.66, 0.90, 0.66), "wood_oak_furniture", 1.5, Color(0.92, 0.84, 0.74), float(i * 22), false)
		_add_vis_box(fg, mats, bn + "_HoopLo", off + Vector3(0.0, 0.22 + hoop_shift, 0.0), Vector3(0.73, 0.08, 0.73), "curb_stone", 1.0, Color(0.32, 0.34, 0.38), float(i * 22), false)
		_add_vis_box(fg, mats, bn + "_HoopHi", off + Vector3(0.0, 0.72 - hoop_shift, 0.0), Vector3(0.73, 0.08, 0.73), "curb_stone", 1.0, Color(0.32, 0.34, 0.38), float(i * 22), false)
		_add_cyl_col_shape(solid_body, "%s_Col_%d" % [cname, i], local_base + basis_y * (off + Vector3(0.0, 0.45, 0.0)), 0.39, 0.90)


static func add_hearth_fireplace(
	hall: Dictionary,
	mats: R30Materials,
	floor_idx: int,
	hname: String,
	local_base: Vector3,
	yaw_deg: float = 0.0,
	scale_f: float = 1.0,
	hood_top_y: float = -999.0
) -> OmniLight3D:
	var fg_parent: Node3D = _get_floor_parent(hall, floor_idx)
	var solid_body: StaticBody3D = hall["solid_body"] as StaticBody3D
	var fg: Node3D = Node3D.new()
	fg.name = hname
	fg.position = local_base
	fg.rotation_degrees.y = yaw_deg
	fg_parent.add_child(fg)
	mats.mark_no_batch(fg)

	var s: float = maxf(0.65, scale_f)
	var basis_y: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	_add_vis_box(fg, mats, "Apron", Vector3(0.0, 0.07, 0.25 * s), Vector3(2.20 * s, 0.14, 1.65 * s), "stone_foundation", 2.5, Color.WHITE, 0.0, false)
	var box_h: float = 2.10 * s - 0.14
	_add_vis_box(fg, mats, "BackWall", Vector3(0.0, 0.14 + box_h * 0.5, -0.35 * s), Vector3(2.10 * s, box_h, 0.42 * s), "hearth_brick_stone", 2.5, Color.WHITE, 0.0, false)
	for sgn: float in [-1.0, 1.0]:
		_add_vis_box(fg, mats, "Pier_%d" % int(sgn), Vector3(sgn * 0.80 * s, 0.14 + box_h * 0.5, 0.30 * s), Vector3(0.50 * s, box_h, 0.88 * s), "hearth_brick_stone", 2.5, Color.WHITE, 0.0, false)
	_add_vis_box(fg, mats, "Mantel", Vector3(0.0, 2.22 * s, 0.24 * s), Vector3(2.36 * s, 0.24 * s, 1.15 * s), "timber_beam_dark", 2.2, Color.WHITE, 0.0, false)

	var target_top: float = hood_top_y if hood_top_y > local_base.y + 2.5 * s else (local_base.y + 4.10)
	var hood_h: float = maxf(1.00, (target_top - local_base.y) - 2.34 * s)
	_add_vis_box(fg, mats, "ChimneyHood", Vector3(0.0, 2.34 * s + hood_h * 0.5, -0.05 * s), Vector3(1.65 * s, hood_h, 0.85 * s), "hearth_brick_stone", 3.0, Color.WHITE, 0.0, false)

	R27Props3D.add_3d_hearth_fire(fg, mats, "HearthFire3D", Vector3(0.0, 0.14, 0.25 * s), s, 0.0)
	_add_col_shape(solid_body, hname + "_Col", local_base + basis_y * Vector3(0.0, 1.50 * s, 0.18 * s), Vector3(2.20 * s, 3.00 * s, 1.50 * s), Vector3(0.0, yaw_deg, 0.0))
	_add_col_shape(solid_body, hname + "_HoodCol", local_base + basis_y * Vector3(0.0, 2.34 * s + hood_h * 0.5, -0.05 * s), Vector3(1.65 * s, hood_h, 0.85 * s), Vector3(0.0, yaw_deg, 0.0))

	var hl: OmniLight3D = OmniLight3D.new()
	hl.name = hname + "_Omni"
	hl.position = Vector3(0.0, 1.15 * s, 1.05 * s)
	hl.light_color = Color("#FF8C36")
	hl.light_energy = 3.2
	hl.omni_range = 12.0
	hl.omni_attenuation = 1.22
	hl.shadow_enabled = false
	hl.visible = false
	fg.add_child(hl)
	(hall["all_lights"] as Array).append(hl)
	(hall["flicker_lights"] as Array).append({"light": hl, "base": 3.2, "phase": local_base.x * 0.7 + local_base.z * 0.5})
	return hl


static func add_pennant_banner(
	hall_or_parent: Variant,
	mats: R30Materials,
	wall_side_or_name: String,
	bname_or_pos: Variant,
	pos_or_w: Variant = 0.78,
	w_or_h: Variant = 1.35,
	h_or_yaw: Variant = 0.0,
	yaw_or_style: Variant = "crimson_gold",
	color_style: String = "crimson_gold",
	static_batch: bool = false
) -> Node3D:
	# Supports BOTH:
	#   1) R31 hall-scoped: add_pennant_banner(hall, mats, wall_side, bname, local_base, width_m, height_m, yaw_deg, color_style)
	#   2) Legacy Node3D-parented: add_pennant_banner(parent, mats, b_name, base_pos, width_m, height_m, yaw_deg, color_style, static_batch)
	var parent_node: Node3D = null
	var b_name: String = ""
	var base_pos: Vector3 = Vector3.ZERO
	var width_m: float = 0.78
	var height_m: float = 1.35
	var yaw_deg: float = 0.0
	var style_s: String = color_style
	var batch_f: bool = static_batch

	if hall_or_parent is Dictionary:
		var hall: Dictionary = hall_or_parent as Dictionary
		var side_k: String = _normalize_wall_side(wall_side_or_name)
		var wgroups: Dictionary = hall.get("wall_groups", {}) as Dictionary
		parent_node = wgroups.get(side_k, hall.get("pocket_root", null)) as Node3D
		b_name = str(bname_or_pos)
		base_pos = pos_or_w as Vector3
		width_m = float(w_or_h)
		height_m = float(h_or_yaw)
		yaw_deg = float(yaw_or_style)
		style_s = color_style
		batch_f = false
	else:
		parent_node = hall_or_parent as Node3D
		b_name = wall_side_or_name
		base_pos = bname_or_pos as Vector3
		width_m = float(pos_or_w)
		height_m = float(w_or_h)
		yaw_deg = float(h_or_yaw)
		style_s = str(yaw_or_style)
		batch_f = static_batch

	return _build_pennant_banner_node(parent_node, mats, b_name, base_pos, width_m, height_m, yaw_deg, style_s, batch_f)


static func _build_pennant_banner_node(
	parent: Node3D,
	mats: R30Materials,
	b_name: String,
	base_pos: Vector3,
	width_m: float,
	height_m: float,
	yaw_deg: float,
	color_style: String,
	static_batch: bool
) -> Node3D:
	var g: Node3D = Node3D.new()
	g.name = "Banner_" + b_name if not b_name.begins_with("Banner_") else b_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	if not static_batch:
		mats.mark_no_batch(g)

	var tex_k: String = "awning_red_cream"
	var cloth_tint: Color = Color(1.02, 0.94, 0.88)
	var trim_tint: Color = Color(1.24, 1.00, 0.48)
	if color_style == "chapel_blue":
		tex_k = "awning_blue_cream"
		cloth_tint = Color(0.96, 1.02, 1.10)
	elif color_style == "teal_festival":
		tex_k = "awning_teal_gold"
		cloth_tint = Color(0.98, 1.00, 0.96)

	var bar_y: float = height_m - 0.05
	_add_vis_box(g, mats, "Crossbar", Vector3(0.0, bar_y, 0.0), Vector3(width_m + 0.12, 0.07, 0.07), "timber_beam_dark", 1.0, Color.WHITE, 0.0, static_batch)
	for sgn: float in [-1.0, 1.0]:
		_add_vis_box(g, mats, "Finial_%d" % int(sgn), Vector3(sgn * (width_m * 0.5 + 0.105), bar_y, 0.0), Vector3(0.09, 0.11, 0.11), "wood_oak_furniture", 0.6, trim_tint, 0.0, static_batch)

	var upper_h: float = height_m * 0.62
	var upper_top: float = bar_y - 0.035
	var upper_bot: float = upper_top - upper_h
	var tail_top: float = maxf(0.08, upper_bot - 0.04)
	_add_vis_box(g, mats, "ClothMain", Vector3(0.0, (upper_top + upper_bot) * 0.5, 0.0), Vector3(width_m, upper_h, 0.04), tex_k, 1.5, cloth_tint, 0.0, static_batch)
	_add_vis_box(g, mats, "ClothTail", Vector3(0.0, tail_top * 0.5, 0.0), Vector3(width_m * 0.62, tail_top, 0.04), tex_k, 1.5, cloth_tint, 0.0, static_batch)
	_add_vis_box(g, mats, "GoldBand", Vector3(0.0, (upper_bot + tail_top) * 0.5, 0.0), Vector3(width_m + 0.06, 0.09, 0.12), "wood_oak_furniture", 0.6, trim_tint, 0.0, static_batch)
	var crest: MeshInstance3D = _add_vis_box(g, mats, "CrestDiamond", Vector3(0.0, upper_bot + upper_h * 0.54, 0.0), Vector3(width_m * 0.25, width_m * 0.25, 0.12), "wood_oak_furniture", 0.5, trim_tint, 0.0, static_batch)
	crest.rotation_degrees.z = 45.0
	return g


static func add_weapon_shield_trophy(
	hall: Dictionary,
	mats: R30Materials,
	wall_side: String,
	wname: String,
	local_base: Vector3,
	width_m: float = 1.05,
	height_m: float = 1.22,
	yaw_deg: float = 0.0
) -> Node3D:
	var side_k: String = _normalize_wall_side(wall_side)
	var wgroups: Dictionary = hall.get("wall_groups", {}) as Dictionary
	var parent_grp: Node3D = wgroups.get(side_k, hall.get("pocket_root", null)) as Node3D
	return add_wall_shield(parent_grp, mats, "Banner_" + wname, local_base, width_m, height_m, yaw_deg, false)


static func add_wall_shield(
	parent: Node3D,
	mats: R30Materials,
	w_name: String,
	base_pos: Vector3,
	width_m: float = 1.05,
	height_m: float = 1.22,
	yaw_deg: float = 0.0,
	static_batch: bool = true
) -> Node3D:
	var g: Node3D = Node3D.new()
	g.name = w_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	if not static_batch:
		mats.mark_no_batch(g)

	var cy: float = height_m * 0.5
	var steel: Color = Color(0.86, 0.90, 0.96)
	var brass: Color = Color(1.22, 0.98, 0.46)

	for sgn: float in [-1.0, 1.0]:
		var bz: float = -0.055 if sgn < 0.0 else -0.015
		var blade: MeshInstance3D = _add_vis_box(g, mats, "SwordBlade_%d" % int(sgn), Vector3(0.0, cy, bz), Vector3(0.09, height_m * 1.15, 0.036), "curb_stone", 0.8, steel, 0.0, static_batch)
		blade.rotation_degrees.z = sgn * 36.0
		var guard: MeshInstance3D = _add_vis_box(g, mats, "SwordGuard_%d" % int(sgn), Vector3(-sgn * 0.24, cy + 0.32, bz), Vector3(0.28, 0.06, 0.115), "wood_oak_furniture", 0.5, brass, 0.0, static_batch)
		guard.rotation_degrees.z = sgn * 36.0

	var hw: float = width_m * 0.34
	var y_top: float = cy + height_m * 0.35
	var y_mid: float = cy - height_m * 0.05
	var y_tip: float = cy - height_m * 0.44
	var zf: float = 0.13
	var zb: float = 0.04
	var pts: Array[Vector2] = [
		Vector2(-hw, y_top),
		Vector2( hw, y_top),
		Vector2( hw * 0.86, y_mid),
		Vector2(0.0, y_tip),
		Vector2(-hw * 0.86, y_mid),
	]
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cf: Vector3 = Vector3(0.0, cy, zf)
	var cb: Vector3 = Vector3(0.0, cy, zb)
	for i: int in range(pts.size()):
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[(i + 1) % pts.size()]
		_emit_tri(st, cf, Vector3(p0.x, p0.y, zf), Vector3(p1.x, p1.y, zf), Vector3(0, 0, 1), Vector2(0.5, 0.5), Vector2(p0.x + 0.5, p0.y), Vector2(p1.x + 0.5, p1.y))
		_emit_tri(st, cb, Vector3(p1.x, p1.y, zb), Vector3(p0.x, p0.y, zb), Vector3(0, 0, -1), Vector2(0.5, 0.5), Vector2(p1.x + 0.5, p1.y), Vector2(p0.x + 0.5, p0.y))
		var edge_n: Vector3 = Vector3(p0.y - p1.y, p1.x - p0.x, 0.0).normalized()
		_emit_quad(st, Vector3(p0.x, p0.y, zb), Vector3(p1.x, p1.y, zb), Vector3(p1.x, p1.y, zf), Vector3(p0.x, p0.y, zf), edge_n, Vector2(0, 0), Vector2(0.4, 0), Vector2(0.4, 0.1), Vector2(0, 0.1))
	_commit_st_mesh(g, mats, "ShieldBody", st, "roof_slate_blue", Color(0.84, 0.92, 1.05), static_batch, false)
	_add_vis_box(g, mats, "ShieldBoss", Vector3(0.0, cy + 0.04, 0.17), Vector3(0.16, 0.16, 0.08), "wood_oak_furniture", 0.6, brass, 0.0, static_batch)
	return g


static func add_shop_sign(
	parent: Node3D,
	mats: R30Materials,
	s_name: String,
	base_pos: Vector3,
	sign_type: String,
	width_m: float = 1.15,
	height_m: float = 0.95,
	yaw_deg: float = 0.0,
	static_batch: bool = true
) -> Node3D:
	var g: Node3D = Node3D.new()
	g.name = s_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	if not static_batch:
		mats.mark_no_batch(g)

	var iron: Color = Color(0.28, 0.28, 0.30)
	var brass: Color = Color(1.22, 0.98, 0.48)
	var board_h: float = height_m * 0.72
	var board_y: float = height_m * 0.42

	_add_vis_box(g, mats, "IronBracket", Vector3(0.0, height_m * 0.92, 0.0), Vector3(width_m + 0.18, 0.07, 0.07), "timber_beam_dark", 1.0, iron, 0.0, static_batch)
	var ch_top: float = height_m * 0.92 - 0.035
	var ch_bot: float = board_y + board_h * 0.5
	var ch_h: float = maxf(0.04, ch_top - ch_bot)
	for sgn: float in [-1.0, 1.0]:
		_add_vis_box(g, mats, "Chain_%d" % int(sgn), Vector3(sgn * width_m * 0.36, (ch_top + ch_bot) * 0.5, 0.0), Vector3(0.04, ch_h, 0.04), "stone_foundation", 0.6, iron, 0.0, static_batch)

	_add_vis_box(g, mats, "BoardFrame", Vector3(0.0, board_y, 0.0), Vector3(width_m, board_h, 0.08), "timber_beam_dark", 1.2, Color.WHITE, 0.0, static_batch)
	_add_vis_box(g, mats, "BoardFace", Vector3(0.0, board_y, 0.0), Vector3(width_m - 0.16, board_h - 0.16, 0.15), "plaster_timber_cream", 1.2, Color(1.04, 0.98, 0.88), 0.0, static_batch, false, 0.16)

	if sign_type == "forge":
		_add_vis_box(g, mats, "AnvilBase", Vector3(0.0, board_y - 0.12, 0.0), Vector3(width_m * 0.40, 0.13, 0.23), "stone_foundation", 0.8, Color(0.45, 0.48, 0.54), 0.0, static_batch)
		var blade: MeshInstance3D = _add_vis_box(g, mats, "SwordBlade", Vector3(0.04, board_y + 0.09, 0.0), Vector3(width_m * 0.52, 0.08, 0.23), "curb_stone", 0.8, Color(0.95, 0.98, 1.05), 0.0, static_batch)
		blade.rotation_degrees.z = 26.0
		var guard: MeshInstance3D = _add_vis_box(g, mats, "SwordGuard", Vector3(-0.14, board_y + 0.01, 0.0), Vector3(0.06, 0.20, 0.31), "wood_oak_furniture", 0.6, brass, 0.0, static_batch)
		guard.rotation_degrees.z = 26.0
	elif sign_type == "bakery":
		var loaf: MeshInstance3D = _add_vis_box(g, mats, "BreadLoaf", Vector3(0.0, board_y - 0.05, 0.0), Vector3(width_m * 0.42, 0.14, 0.23), "plaster_warm_ochre", 0.8, Color(1.10, 0.82, 0.36), 0.0, static_batch)
		loaf.rotation_degrees.z = 10.0
		var stalk: MeshInstance3D = _add_vis_box(g, mats, "WheatStalk", Vector3(0.0, board_y + 0.13, 0.0), Vector3(width_m * 0.46, 0.06, 0.24), "grass_terrace_wheat", 0.8, Color(1.16, 0.96, 0.44), 0.0, static_batch)
		stalk.rotation_degrees.z = -12.0
	elif sign_type == "alchemy":
		var bulb: MeshInstance3D = _add_vis_box(g, mats, "PotionBulb", Vector3(0.0, board_y - 0.08, 0.0), Vector3(0.21, 0.21, 0.23), "plaster_sage_trim", 0.7, Color(0.42, 1.04, 0.72), 0.0, static_batch, false, 0.45)
		bulb.rotation_degrees.z = 45.0
		_add_vis_box(g, mats, "PotionNeck", Vector3(0.0, board_y + 0.14, 0.0), Vector3(0.09, 0.11, 0.23), "plaster_timber_cream", 0.6, Color(0.86, 0.98, 0.94), 0.0, static_batch)
	elif sign_type == "guild":
		var star: MeshInstance3D = _add_vis_box(g, mats, "GuildCrestDiamond", Vector3(0.0, board_y, 0.0), Vector3(0.26, 0.26, 0.23), "wood_oak_furniture", 0.6, brass, 0.0, static_batch)
		star.rotation_degrees.z = 45.0
		_add_vis_box(g, mats, "GuildCrestCore", Vector3(0.0, board_y, 0.0), Vector3(0.12, 0.12, 0.31), "roof_slate_blue", 0.5, Color(0.76, 0.92, 1.12), 0.0, static_batch)
	else:
		_add_vis_box(g, mats, "MugIcon", Vector3(0.0, board_y - 0.04, 0.0), Vector3(0.25, 0.28, 0.23), "wood_oak_furniture", 0.8, brass, 0.0, static_batch)
		_add_vis_box(g, mats, "MugFoam", Vector3(0.0, board_y + 0.145, 0.0), Vector3(0.29, 0.09, 0.31), "plaster_timber_cream", 0.5, Color(1.06, 1.02, 0.94), 0.0, static_batch)
	return g


# ---------------------------------------------------------------------------
# 4. PURE VISIBILITY-ONLY MULTI-FLOOR INTERIOR STATE UPDATER
# ---------------------------------------------------------------------------
static func update_interior_state(
	hall: Dictionary,
	active: bool,
	cam_mode: String,
	player_pos: Vector3,
	cam_pos: Vector3,
	dt: float
) -> Dictionary:
	var pocket_root: Node3D = hall.get("pocket_root", null) as Node3D
	var all_lights: Array = hall.get("all_lights", []) as Array

	if not active:
		if pocket_root != null and is_instance_valid(pocket_root):
			pocket_root.visible = false
		for ol_v: Variant in all_lights:
			var ol: OmniLight3D = ol_v as OmniLight3D
			if ol != null and is_instance_valid(ol):
				ol.visible = false
		return {}

	if pocket_root != null and is_instance_valid(pocket_root):
		pocket_root.visible = true
	for ol_v: Variant in all_lights:
		var ol: OmniLight3D = ol_v as OmniLight3D
		if ol != null and is_instance_valid(ol):
			ol.visible = true

	var step_dt: float = clampf(dt, 0.0, 0.1)
	var anim_t: float = float(hall.get("anim_t", 0.0)) + step_dt
	hall["anim_t"] = anim_t
	for fl_v: Variant in (hall.get("flicker_lights", []) as Array):
		var fld: Dictionary = fl_v as Dictionary
		var ol: OmniLight3D = fld.get("light", null) as OmniLight3D
		if ol != null and is_instance_valid(ol):
			ol.light_energy = float(fld.get("base", 2.0)) * (0.95 + 0.05 * sin(anim_t * 5.2 + float(fld.get("phase", 0.0))))

	var wtl: Callable = hall["world_to_local"] as Callable
	var p_loc: Vector3 = wtl.call(player_pos) as Vector3
	var cam_loc: Vector3 = wtl.call(cam_pos) as Vector3

	# Determine current_floor_idx smoothly with hysteresis
	var floors: Array = hall.get("floors", []) as Array
	var cur_idx: int = int(hall.get("current_floor_idx", 0))
	var valid_idx: bool = false
	for fv: Variant in floors:
		if int((fv as Dictionary).get("idx", 0)) == cur_idx:
			valid_idx = true
			break
	if not valid_idx and not floors.is_empty():
		cur_idx = int((floors[0] as Dictionary).get("idx", 0))

	for i: int in range(floors.size() - 1):
		var f_lo: Dictionary = floors[i] as Dictionary
		var f_hi: Dictionary = floors[i + 1] as Dictionary
		var idx_lo: int = int(f_lo.get("idx", 0))
		var idx_hi: int = int(f_hi.get("idx", 0))
		var y_hi: float = float(f_hi.get("y_local", 0.0))
		if cur_idx <= idx_lo and p_loc.y >= y_hi - 0.65:
			cur_idx = idx_hi
		elif cur_idx >= idx_hi and p_loc.y <= y_hi - 1.25:
			cur_idx = idx_lo
	hall["current_floor_idx"] = cur_idx

	var floor_code: String = "1F"
	var floor_label_zh: String = "1F 大厅"
	for fv: Variant in floors:
		var fd: Dictionary = fv as Dictionary
		if int(fd.get("idx", 0)) == cur_idx:
			floor_code = str(fd.get("code", "1F"))
			floor_label_zh = str(fd.get("label_zh", floor_code))
			break

	# Pure visibility switching (ZERO position / scale changes!)
	var ceiling_grp: Node3D = hall.get("ceiling_grp", null) as Node3D
	var floor_groups: Dictionary = hall.get("floor_groups", {}) as Dictionary
	var wall_groups: Dictionary = hall.get("wall_groups", {}) as Dictionary
	var curb_groups: Dictionary = hall.get("curb_groups", {}) as Dictionary
	var W: float = float(hall.get("width", 20.0))
	var D: float = float(hall.get("depth", 16.0))

	if cam_mode == "free_3d":
		if ceiling_grp != null and is_instance_valid(ceiling_grp):
			ceiling_grp.visible = true
		for side_k: Variant in wall_groups.keys():
			var wg: Node3D = wall_groups[side_k] as Node3D
			if wg != null and is_instance_valid(wg):
				wg.visible = true
		for side_c: Variant in curb_groups.keys():
			var cg: Node3D = curb_groups[side_c] as Node3D
			if cg != null and is_instance_valid(cg):
				cg.visible = true
		for f_k: Variant in floor_groups.keys():
			var fg: Node3D = floor_groups[f_k] as Node3D
			if fg != null and is_instance_valid(fg):
				fg.visible = true
	else:
		if ceiling_grp != null and is_instance_valid(ceiling_grp):
			ceiling_grp.visible = false
		for f_k: Variant in floor_groups.keys():
			var fg: Node3D = floor_groups[f_k] as Node3D
			if fg != null and is_instance_valid(fg):
				fg.visible = (int(f_k) <= cur_idx)

		var cam_vec: Vector2 = Vector2(cam_loc.x - p_loc.x, cam_loc.z - p_loc.z)
		var cam_dir: Vector2 = cam_vec.normalized() if cam_vec.length() > 0.01 else Vector2(0.0, 1.0)
		var wall_dots: Dictionary = {
			"south": cam_dir.y,
			"north": -cam_dir.y,
			"east": cam_dir.x,
			"west": -cam_dir.x,
		}
		var wall_outside: Dictionary = {
			"south": cam_loc.z > D * 0.5 - 0.45,
			"north": cam_loc.z < -D * 0.5 + 0.45,
			"east": cam_loc.x > W * 0.5 - 0.45,
			"west": cam_loc.x < -W * 0.5 + 0.45,
		}
		for side_k: String in ["north", "south", "east", "west"]:
			var wg: Node3D = wall_groups.get(side_k, null) as Node3D
			var cg: Node3D = curb_groups.get(side_k, null) as Node3D
			var dv: float = float(wall_dots[side_k])
			var is_out: bool = bool(wall_outside[side_k])
			var hide_wall: bool = (dv > 0.35) or (is_out and dv > 0.05)
			if wg != null and is_instance_valid(wg):
				wg.visible = not hide_wall
			if cg != null and is_instance_valid(cg):
				# Keep all 1F 0.45m wainscot curbs visible on 1F/2F; on B1 hide only the camera-facing curb so visible walls have 0 sky gap!
				cg.visible = (cur_idx >= 0) or (not hide_wall)

	# Animate 1F South Exit 3D Double Door
	var exit_local: Vector3 = hall.get("exit_door_local", Vector3(0.0, 0.0, D * 0.5 - 0.16)) as Vector3
	var dist_exit: float = Vector2(p_loc.x - exit_local.x, p_loc.z - exit_local.z).length()
	var on_1f: bool = absf(p_loc.y) <= 2.20
	var was_open: bool = bool(hall.get("exit_is_open", false))
	var trig_dist: float = EXIT_DOOR_RELEASE_DIST if was_open else EXIT_DOOR_TRIGGER_DIST
	var open_want: bool = on_1f and dist_exit <= trig_dist
	hall["exit_is_open"] = open_want

	var ratio: float = float(hall.get("exit_open_ratio", 0.0))
	if dt >= 0.45:
		ratio = 1.0 if open_want else 0.0
	else:
		var rate: float = step_dt / (DOOR_OPEN_SEC if open_want else DOOR_CLOSE_SEC)
		ratio = move_toward(ratio, 1.0 if open_want else 0.0, rate)
	hall["exit_open_ratio"] = ratio

	var ease: float = ratio * ratio * (3.0 - 2.0 * ratio)
	var swing_sign: float = 1.0  # Swings outward (+Z) into sunlit exit vestibule
	var open_rad: float = deg_to_rad(88.0) * ease * swing_sign
	var ep_l: Node3D = hall.get("exit_piv_l", null) as Node3D
	var ep_r: Node3D = hall.get("exit_piv_r", null) as Node3D
	if ep_l != null and is_instance_valid(ep_l):
		ep_l.rotation.y = open_rad
	if ep_r != null and is_instance_valid(ep_r):
		ep_r.rotation.y = -open_rad

	var ecbody: StaticBody3D = hall.get("exit_closed_body", null) as StaticBody3D
	if ecbody != null and is_instance_valid(ecbody):
		ecbody.collision_layer = LAYER_SOLID if ratio < 0.25 else 0

	var door_w: float = float(hall.get("door_width", 2.8))
	var near_exit: bool = on_1f and dist_exit <= 2.55
	var exit_triggered: bool = (
		on_1f
		and ratio >= 0.45
		and p_loc.z >= D * 0.5 - 0.80
		and absf(p_loc.x - exit_local.x) <= door_w * 0.52
	)

	return {
		"floor_idx": cur_idx,
		"floor_code": floor_code,
		"floor_label_zh": floor_label_zh,
		"near_exit": near_exit,
		"exit_triggered": exit_triggered,
		"wall_slide_offset": 0.0,
	}
