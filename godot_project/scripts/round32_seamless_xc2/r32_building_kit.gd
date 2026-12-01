extends RefCounted
class_name R32BuildingKit

## Round 32 Seamless In-Place Multi-Floor & Xenoblade-2 Verticality Building Kit.
## - Builds ONE unified in-place multi-floor building directly at `center` + `plinth_y` (0.20m)
##   rotated by `yaw_deg` toward `face_target_xz` (ZERO Y=-120 pockets, ZERO black screens).
## - Real 3D double doors (1F front door + optional 2F balcony doors via `cfg["door_2f"]`)
##   and real transparent clear/stained glass mullion windows (ZERO opaque sky backdrop!).
## - Supports B1 ground cutouts (Grand Tavern), exterior staircases, 2F exterior balconies,
##   and walkable rooftop garden terraces (`rooftop_grp`) with coffered ceilings underneath.
## - Runtime `update_building_state()` smoothly dissolves obstructing roof/upper floors/walls
##   via `GeometryInstance3D.transparency` (`0.28s`), NEVER moving `position` or `scale`.
## - Provides `add_cyl_furniture_col()` for smooth glide `CylinderShape3D` obstacle colliders.

const R27Props3D: GDScript = preload("res://scripts/round27_nextgen/r27_prop_3d_library.gd")
const R32MatsScript: GDScript = preload("res://scripts/round32_seamless_xc2/r32_materials.gd")

const LAYER_WALKABLE: int = 1
const LAYER_SOLID: int = 2
const LAYER_NPC: int = 4
const LAYER_GUARDRAIL: int = 32
const LAYER_CAMERA_WALL: int = 128

const FLOOR_PLINTH_Y: float = 0.20
const FLOOR_SLAB_T: float = 0.16
const WALL_T: float = 0.32
const WAINSCOT_H: float = 0.45
const CUTCAP_H: float = 0.09

const DOOR_TRIGGER_DIST: float = 3.40
const DOOR_RELEASE_DIST: float = 4.20
const DOOR_OPEN_SEC: float = 0.24
const DOOR_CLOSE_SEC: float = 0.34
const CUTAWAY_FADE_SEC: float = 0.28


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
	if v is Vector3:
		var p: Vector3 = v as Vector3
		return Rect2(p.x - 1.6, p.z - 1.6, 3.2, 3.2)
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


static func _side_out_yaw_deg(side_k: String) -> float:
	match side_k:
		"south":
			return 0.0
		"north":
			return 180.0
		"east":
			return 90.0
		"west":
			return -90.0
	return 0.0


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
) -> CollisionShape3D:
	if body == null:
		return null
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.name = cname
	var bx: BoxShape3D = BoxShape3D.new()
	bx.size = Vector3(maxf(0.04, size.x), maxf(0.04, size.y), maxf(0.04, size.z))
	cs.shape = bx
	cs.position = local_center
	cs.rotation_degrees = rot_deg
	body.add_child(cs)
	return cs


static func _add_cyl_col_shape(
	body: StaticBody3D,
	cname: String,
	local_center: Vector3,
	radius: float,
	height: float
) -> CollisionShape3D:
	if body == null:
		return null
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.name = cname
	var cy: CylinderShape3D = CylinderShape3D.new()
	cy.radius = maxf(0.04, radius)
	cy.height = maxf(0.04, height)
	cs.shape = cy
	cs.position = local_center
	body.add_child(cs)
	return cs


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
	_static_batch: bool = false,
	_cutaway_mat: bool = false,
	emissive: float = 0.0,
	cast_shadow: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = bname
	if emissive > 0.001:
		var m: ShaderMaterial = mats.get_world_mat(tex_key, Vector2.ONE, tint, false, false, emissive)
		mi.mesh = mats._build_uv_box_mesh(size, maxf(0.25, tile_m), maxf(0.25, tile_m), m)
	else:
		mi.mesh = mats.make_box_mesh(size, tex_key, tile_m, tint)
	mi.position = local_center
	mi.rotation_degrees.y = rot_y_deg
	mi.cast_shadow = cast_shadow
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	mats.mark_no_batch(mi)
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
	_static_batch: bool = false,
	_cutaway_mat: bool = false,
	emissive: float = 0.0,
	cast_shadow: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON,
	double_sided: bool = false
) -> MeshInstance3D:
	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	var mat: ShaderMaterial = mats.get_world_mat(tex_key, Vector2.ONE, tint, false, double_sided, emissive)
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = mname
	mi.mesh = mesh
	mi.cast_shadow = cast_shadow
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	mats.mark_no_batch(mi)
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

	var mi: MeshInstance3D = _commit_st_mesh(parent, mats, bname, st, wall_tex, tint, false, false)
	mi.position = local_center
	return mi


# ---------------------------------------------------------------------------
# Shared TRUE 3D Architectural Double-Leaf Door & Stone Surround
# ---------------------------------------------------------------------------
static func _build_3d_door_leaf(
	piv: Node3D,
	mats: R30Materials,
	leaf_prefix: String,
	side_sign: float,
	leaf_w: float,
	leaf_h: float,
	door_style: String
) -> void:
	var x_center: float = side_sign * (leaf_w * 0.5)
	var y_bot: float = 0.042
	var h_span: float = maxf(1.70, leaf_h - 0.025)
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

	var stile_w: float = clampf(leaf_w * 0.175, 0.15, 0.21)
	var rail_bot_h: float = 0.22
	var rail_mid_h: float = 0.14
	var rail_top_h: float = 0.18
	var inner_w: float = maxf(0.25, leaf_w - stile_w * 2.0)

	var has_cottage_glass: bool = (door_style == "cottage" or door_style == "balcony")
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
	_commit_st_mesh(piv, mats, leaf_prefix + "_Planks", st_planks, "wood_planks_oak", oak_tint)

	if has_cottage_glass:
		var glass_mi: MeshInstance3D = MeshInstance3D.new()
		glass_mi.name = leaf_prefix + "_Glass"
		var qm: QuadMesh = QuadMesh.new()
		qm.size = Vector2(win_w, win_h)
		glass_mi.mesh = qm
		if mats is R32MatsScript:
			glass_mi.material_override = (mats as R32MatsScript).get_clear_window_glass_mat()
		else:
			glass_mi.material_override = mats.get_glass_mat(Color(0.84, 0.93, 1.0, 0.14))
		glass_mi.position = Vector3(x_center, (win_y0 + win_y1) * 0.5, 0.0)
		glass_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piv.add_child(glass_mi)
		mats.mark_no_batch(glass_mi)

		var st_mull: SurfaceTool = SurfaceTool.new()
		st_mull.begin(Mesh.PRIMITIVE_TRIANGLES)
		_append_box_uv(st_mull, Vector3(x_center, (win_y0 + win_y1) * 0.5, 0.0), Vector3(0.055, win_h, 0.082), 0.6)
		var mull_left_w: float = maxf(0.08, (win_w - 0.055) * 0.5)
		_append_box_uv(st_mull, Vector3(x_center - (0.0275 + mull_left_w * 0.5), (win_y0 + win_y1) * 0.5, 0.0), Vector3(mull_left_w, 0.050, 0.068), 0.6)
		_append_box_uv(st_mull, Vector3(x_center + (0.0275 + mull_left_w * 0.5), (win_y0 + win_y1) * 0.5, 0.0), Vector3(mull_left_w, 0.050, 0.068), 0.6)
		_commit_st_mesh(piv, mats, leaf_prefix + "_WindowMullions", st_mull, "timber_beam_dark", frame_tint)

	var st_frame: SurfaceTool = SurfaceTool.new()
	st_frame.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x_hinge_stile: float = side_sign * (stile_w * 0.5)
	var x_meet_stile: float = side_sign * (leaf_w - stile_w * 0.5)
	_append_box_uv(st_frame, Vector3(x_hinge_stile, y_bot + h_span * 0.5, 0.0), Vector3(stile_w, h_span, 0.130), 1.2)
	_append_box_uv(st_frame, Vector3(x_meet_stile, y_bot + h_span * 0.5, 0.0), Vector3(stile_w, h_span, 0.130), 1.2)
	var rail_w: float = inner_w + 0.11
	_append_box_uv(st_frame, Vector3(x_center, y_bot + rail_bot_h * 0.5, 0.0), Vector3(rail_w, rail_bot_h, 0.130), 1.2)
	_append_box_uv(st_frame, Vector3(x_center, y_top - rail_top_h * 0.5, 0.0), Vector3(rail_w, rail_top_h, 0.130), 1.2)
	var mid_rail_y: float = (win_y0 - rail_mid_h * 0.5) if has_cottage_glass else (y_bot + h_span * 0.44)
	_append_box_uv(st_frame, Vector3(x_center, mid_rail_y, 0.0), Vector3(rail_w, rail_mid_h, 0.130), 1.2)
	if has_cottage_glass:
		_append_box_uv(st_frame, Vector3(x_center, win_y1 + 0.0425, 0.0), Vector3(rail_w, 0.085, 0.130), 1.0)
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
	_commit_st_mesh(piv, mats, leaf_prefix + "_Frame", st_frame, "timber_beam_dark", frame_tint)

	var st_iron: SurfaceTool = SurfaceTool.new()
	st_iron.begin(Mesh.PRIMITIVE_TRIANGLES)
	var strap_heights: Array[float] = [y_bot + 0.37, y_bot + h_span * 0.50, y_top - 0.36]
	if has_cottage_glass:
		strap_heights = [y_bot + 0.37, mid_rail_y - 0.01, y_top - 0.13]
	var strap_len: float = clampf(leaf_w * 0.65, 0.35, leaf_w - 0.22)
	var strap_h: float = 0.082 if door_style == "smithy" else 0.068
	var strap_body_len: float = maxf(0.20, strap_len - 0.06)
	var strap_cx: float = side_sign * (0.090 + strap_body_len * 0.5)

	for sh_i: int in range(strap_heights.size()):
		var sy: float = strap_heights[sh_i]
		_append_box_uv(st_iron, Vector3(side_sign * 0.068, sy, 0.0), Vector3(0.044, strap_h + 0.04, 0.185), 0.6)
		_append_box_uv(st_iron, Vector3(strap_cx, sy, 0.0), Vector3(strap_body_len, strap_h, 0.175), 0.6)
		var tip_x: float = side_sign * (0.090 + strap_body_len + 0.04)
		_append_box_uv(st_iron, Vector3(tip_x, sy, 0.0), Vector3(0.08, strap_h * 1.45, 0.175), 0.6)
		for ri: int in range(3):
			var rx_local: float = 0.145 + float(ri) * ((strap_body_len - 0.09) * 0.5)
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

	_commit_st_mesh(piv, mats, leaf_prefix + "_Iron", st_iron, "curb_stone", iron_tint)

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

	_commit_st_mesh(piv, mats, leaf_prefix + "_Brass", st_brass, "plaster_warm_ochre", brass_tint)


static func _build_3d_portal_surround(
	door_frame_node: Node3D,
	solid_body: StaticBody3D,
	mats: R30Materials,
	pname: String,
	local_base_center: Vector3,
	out_yaw_deg: float,
	width_m: float,
	height_m: float,
	door_style: String,
	wall_thick: float = WALL_T
) -> void:
	var jamb_w: float = 0.20
	var jamb_d: float = wall_thick + 0.14
	var jamb_h: float = height_m - 0.05
	var jamb_tex: String = "curb_stone" if door_style != "smithy" else "stone_foundation"
	var jamb_tint: Color = Color(1.04, 1.00, 0.94) if door_style == "cathedral" else (Color(0.76, 0.76, 0.80) if door_style == "smithy" else Color(0.96, 0.93, 0.88))
	var lintel_tex: String = "curb_stone" if door_style == "cathedral" else "timber_beam_dark"
	var lintel_tint: Color = jamb_tint if door_style == "cathedral" else Color.WHITE
	var frame_xf: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(out_yaw_deg)), local_base_center)

	for sgn: float in [-1.0, 1.0]:
		var jx: float = sgn * (width_m * 0.5 - jamb_w * 0.5)
		var j_tag: String = "L" if sgn < 0.0 else "R"
		var st_jamb: SurfaceTool = SurfaceTool.new()
		st_jamb.begin(Mesh.PRIMITIVE_TRIANGLES)
		_append_box_uv(st_jamb, Vector3(jx, jamb_h * 0.5, 0.0), Vector3(jamb_w, jamb_h, jamb_d), 1.8)
		_append_box_uv(st_jamb, Vector3(jx, 0.17, 0.0), Vector3(jamb_w + 0.07, 0.30, jamb_d + 0.08), 1.4)
		_append_box_uv(st_jamb, Vector3(jx, height_m - 0.125, 0.0), Vector3(jamb_w + 0.08, 0.23, jamb_d + 0.08), 1.4)
		_commit_st_mesh(door_frame_node, mats, "%s_StoneJamb%s" % [pname, j_tag], st_jamb, jamb_tex, jamb_tint)

		if solid_body != null:
			var col_pos: Vector3 = frame_xf * Vector3(jx + sgn * 0.06, height_m * 0.5, 0.0)
			_add_col_shape(
				solid_body, "%s_JambCol_%d" % [pname, int(sgn)],
				col_pos,
				Vector3(jamb_w + 0.28, height_m, jamb_d + 0.12),
				Vector3(0.0, out_yaw_deg, 0.0)
			)

	var half_wt: float = wall_thick * 0.5
	var emit_wall_relief: Callable = func(st_r: SurfaceTool, cx: float, cy: float, sx: float, sy: float, z_in: float, z_out: float, tile: float) -> void:
		var depth: float = z_out - z_in
		var mid: float = (z_in + z_out) * 0.5
		for z_sgn: float in [-1.0, 1.0]:
			_append_box_uv(st_r, Vector3(cx, cy, z_sgn * mid), Vector3(sx, sy, depth), tile)

	var st_arch: SurfaceTool = SurfaceTool.new()
	st_arch.begin(Mesh.PRIMITIVE_TRIANGLES)
	var key_bot_y: float = height_m + 0.06
	var key_top_y: float = height_m + (0.63 if door_style == "cathedral" else 0.55)
	emit_wall_relief.call(st_arch, 0.0, (key_bot_y + key_top_y) * 0.5, 0.34, key_top_y - key_bot_y, half_wt + 0.030, half_wt + 0.170, 1.2)
	for vs_sgn: float in [-1.0, 1.0]:
		var vx1: float = vs_sgn * (width_m * 0.22)
		var vx2: float = vs_sgn * (width_m * 0.40)
		var v1_bot: float = height_m + 0.07
		var v1_top: float = height_m + 0.51
		var v2_bot: float = height_m + 0.09
		var v2_top: float = height_m + 0.41
		emit_wall_relief.call(st_arch, vx1, (v1_bot + v1_top) * 0.5, 0.28, v1_top - v1_bot, half_wt + 0.030, half_wt + 0.140, 1.2)
		emit_wall_relief.call(st_arch, vx2, (v2_bot + v2_top) * 0.5, 0.26, v2_top - v2_bot, half_wt + 0.030, half_wt + 0.140, 1.2)

	if door_style == "cathedral":
		emit_wall_relief.call(st_arch, 0.0, height_m + 0.65, width_m * 0.58, 0.20, half_wt, half_wt + 0.080, 1.5)
		emit_wall_relief.call(st_arch, 0.0, height_m + 0.88, 0.20, 0.26, half_wt, half_wt + 0.120, 1.2)

	var clear_w_portal: float = maxf(0.80, width_m - jamb_w * 2.0)
	_commit_st_mesh(door_frame_node, mats, pname + "_StoneArchTop", st_arch, jamb_tex, jamb_tint)

	# Threshold sill strictly <= +0.022m above floor (no COL2) and >= 0.022m proud of floor (0 ZF2!)
	var st_thresh: SurfaceTool = SurfaceTool.new()
	st_thresh.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_box_uv(st_thresh, Vector3(0.0, -0.006, 0.0), Vector3(clear_w_portal, 0.056, wall_thick + 0.08), 1.4)
	_commit_st_mesh(door_frame_node, mats, pname + "_ThresholdSill", st_thresh, jamb_tex, jamb_tint)

	var st_lintel: SurfaceTool = SurfaceTool.new()
	st_lintel.begin(Mesh.PRIMITIVE_TRIANGLES)
	emit_wall_relief.call(st_lintel, 0.0, height_m + 0.16, width_m + 0.34, 0.26, half_wt, half_wt + 0.080, 1.8)
	emit_wall_relief.call(st_lintel, 0.0, height_m + 0.37, width_m + 0.52, 0.16, half_wt, half_wt + 0.110, 1.8)
	_append_box_uv(st_lintel, Vector3(0.0, height_m - 0.070, 0.0), Vector3(maxf(0.40, clear_w_portal - 0.12), 0.060, wall_thick + 0.08), 1.4)
	_commit_st_mesh(door_frame_node, mats, pname + "_PortalLintel", st_lintel, lintel_tex, lintel_tint)


static func _build_door_assembly(
	vis_parent: Node3D,
	solid_body: StaticBody3D,
	mats: R30Materials,
	dname: String,
	local_base_center: Vector3,
	side_k: String,
	width_m: float,
	height_m: float,
	door_style: String,
	floor_idx: int = 0,
	swing_sign: float = 1.0
) -> Dictionary:
	var out_yaw_deg: float = _side_out_yaw_deg(side_k)
	var root: Node3D = Node3D.new()
	root.name = dname
	root.position = local_base_center
	root.rotation_degrees.y = out_yaw_deg
	vis_parent.add_child(root)
	mats.mark_no_batch(root)

	_build_3d_portal_surround(root, solid_body, mats, dname, local_base_center, out_yaw_deg, width_m, height_m, door_style, WALL_T)

	var jamb_inset: float = 0.20
	var clear_w: float = maxf(1.20, width_m - jamb_inset * 2.0)
	var leaf_w: float = clear_w * 0.5 - 0.008
	var leaf_h: float = height_m - 0.085

	var piv_l: Node3D = Node3D.new()
	piv_l.name = "HingeL"
	piv_l.position = Vector3(-clear_w * 0.5, 0.0, 0.0)
	root.add_child(piv_l)
	mats.mark_no_batch(piv_l)
	_build_3d_door_leaf(piv_l, mats, "DoorLeafL", 1.0, leaf_w, leaf_h, door_style)

	var piv_r: Node3D = Node3D.new()
	piv_r.name = "HingeR"
	piv_r.position = Vector3(clear_w * 0.5, 0.0, 0.0)
	root.add_child(piv_r)
	mats.mark_no_batch(piv_r)
	_build_3d_door_leaf(piv_r, mats, "DoorLeafR", -1.0, leaf_w, leaf_h, door_style)

	var closed_body: StaticBody3D = _make_body(root, dname + "_ClosedCol", LAYER_SOLID, mats)
	_add_col_shape(closed_body, "Shape", Vector3(0.0, height_m * 0.5, 0.0), Vector3(clear_w, height_m, 0.24))

	return {
		"name": dname,
		"side": side_k,
		"floor_idx": floor_idx,
		"local_pos": local_base_center,
		"width": width_m,
		"height": height_m,
		"swing_sign": swing_sign,
		"piv_l": piv_l,
		"piv_r": piv_r,
		"closed_body": closed_body,
		"open_ratio": 0.0,
		"is_open": false,
	}


# ---------------------------------------------------------------------------
# True Transparent Clear / Stained Mullion Window (ZERO Sky Backdrop Box!)
# ---------------------------------------------------------------------------
static func _build_mullion_window(
	vis_parent: Node3D,
	solid_body: StaticBody3D,
	mats: R30Materials,
	wname: String,
	local_center: Vector3,
	width_m: float,
	height_m: float,
	along_x: bool,
	is_stained: bool,
	stained_tint: Color = Color(0.74, 0.86, 0.98, 0.36)
) -> void:
	var frame_d: float = 0.27
	var sill_h: float = 0.10
	var head_h: float = 0.09
	var jamb_w: float = 0.10
	var mull_t: float = 0.068

	var sill_top_y: float = -height_m * 0.5 + sill_h
	var head_bot_y: float = height_m * 0.5 - head_h
	var inner_w: float = maxf(0.30, width_m - jamb_w * 2.0)
	var inner_h: float = maxf(0.30, head_bot_y - sill_top_y)
	var inner_cy: float = (sill_top_y + head_bot_y) * 0.5

	var v_size: Callable = func(sw: float, sh: float, sd: float) -> Vector3:
		return Vector3(sw, sh, sd) if along_x else Vector3(sd, sh, sw)
	var s_off: Callable = func(ds: float, dy: float) -> Vector3:
		return local_center + (Vector3(ds, dy, 0.0) if along_x else Vector3(0.0, dy, ds))

	if is_stained:
		# 4 jewel-toned translucent stained glass quadrants separated cleanly behind mullions -> vivid color + real outdoor view!
		var qw: float = maxf(0.12, (inner_w - mull_t * 0.8) * 0.5)
		var qh: float = maxf(0.12, (inner_h - mull_t * 0.8) * 0.5)
		var qdx: float = (qw + mull_t * 0.6) * 0.5
		var qdy: float = (qh + mull_t * 0.6) * 0.5
		var jewel_defs: Array = [
			["NW", -qdx,  qdy, Color(0.24, 0.56, 0.96, 0.28)],
			["NE",  qdx,  qdy, Color(0.95, 0.64, 0.18, 0.28)],
			["SW", -qdx, -qdy, Color(0.84, 0.30, 0.50, 0.28)],
			["SE",  qdx, -qdy, Color(0.24, 0.78, 0.60, 0.28)],
		]
		for jd_v: Variant in jewel_defs:
			var jd: Array = jd_v as Array
			var qmi: MeshInstance3D = MeshInstance3D.new()
			qmi.name = "%s_WindowGlass_%s" % [wname, str(jd[0])]
			var qmesh: QuadMesh = QuadMesh.new()
			qmesh.size = Vector2(qw, qh)
			qmi.mesh = qmesh
			var qtint: Color = jd[3] as Color
			if mats is R32MatsScript:
				qmi.material_override = (mats as R32MatsScript).get_stained_glass_mat(qtint)
			else:
				qmi.material_override = mats.get_glass_mat(qtint)
			qmi.position = s_off.call(float(jd[1]), inner_cy + float(jd[2])) as Vector3
			if not along_x:
				qmi.rotation_degrees.y = 90.0
			qmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			vis_parent.add_child(qmi)
			mats.mark_no_batch(qmi)
	else:
		# Single-sheet QuadMesh with UNSHADED crystal-clear glass -> zero milky double-pane IBL wash!
		var glass_mi: MeshInstance3D = MeshInstance3D.new()
		glass_mi.name = wname + "_WindowGlass"
		var qm: QuadMesh = QuadMesh.new()
		qm.size = Vector2(inner_w, inner_h)
		glass_mi.mesh = qm
		if mats is R32MatsScript:
			glass_mi.material_override = (mats as R32MatsScript).get_clear_window_glass_mat()
		else:
			glass_mi.material_override = mats.get_glass_mat(Color(0.84, 0.93, 1.0, 0.14))
		glass_mi.position = s_off.call(0.0, inner_cy) as Vector3
		if not along_x:
			glass_mi.rotation_degrees.y = 90.0
		glass_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vis_parent.add_child(glass_mi)
		mats.mark_no_batch(glass_mi)

	_add_vis_box(vis_parent, mats, wname + "_Sill", s_off.call(0.0, -height_m * 0.5 + sill_h * 0.5) as Vector3, v_size.call(inner_w, sill_h, WALL_T + 0.16) as Vector3, "wood_oak_furniture", 2.0)
	_add_vis_box(vis_parent, mats, wname + "_Head", s_off.call(0.0, height_m * 0.5 - head_h * 0.5) as Vector3, v_size.call(inner_w, head_h, WALL_T + 0.12) as Vector3, "timber_beam_dark", 2.0)
	for sgn: float in [-1.0, 1.0]:
		_add_vis_box(vis_parent, mats, wname + "_Jamb_%d" % int(sgn), s_off.call(sgn * (width_m * 0.5 - jamb_w * 0.5), 0.0) as Vector3, v_size.call(jamb_w, height_m, frame_d) as Vector3, "timber_beam_dark", 2.0)
	_add_vis_box(vis_parent, mats, wname + "_VMull", s_off.call(0.0, inner_cy) as Vector3, v_size.call(mull_t, inner_h, 0.13) as Vector3, "timber_beam_dark", 1.5)
	_add_vis_box(vis_parent, mats, wname + "_HMull", s_off.call(0.0, inner_cy) as Vector3, v_size.call(inner_w, mull_t, 0.07) as Vector3, "timber_beam_dark", 1.5)

	_add_col_shape(solid_body, wname + "_Col", local_center, v_size.call(width_m, height_m, WALL_T) as Vector3)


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
	mats.mark_no_batch(mi)
	return mi


static func _subtract_rects_from_rect(base: Rect2, holes: Array[Rect2], min_piece: float = 0.08) -> Array[Rect2]:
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
			if inter.position.x - p.position.x > min_piece:
				next_pieces.append(Rect2(p.position.x, p.position.y, inter.position.x - p.position.x, p.size.y))
			if p.end.x - inter.end.x > min_piece:
				next_pieces.append(Rect2(inter.end.x, p.position.y, p.end.x - inter.end.x, p.size.y))
			if inter.position.y - p.position.y > min_piece:
				next_pieces.append(Rect2(inter.position.x, p.position.y, inter.size.x, inter.position.y - p.position.y))
			if p.end.y - inter.end.y > min_piece:
				next_pieces.append(Rect2(inter.position.x, inter.end.y, inter.size.x, p.end.y - inter.end.y))
		pieces = next_pieces
	return pieces


static func _subtract_spans(base_s0: float, base_s1: float, gaps: Array[Vector2]) -> Array[Vector2]:
	var segs: Array[Vector2] = [Vector2(base_s0, base_s1)]
	for g: Vector2 in gaps:
		var g0: float = minf(g.x, g.y)
		var g1: float = maxf(g.x, g.y)
		if g1 - g0 <= 0.04:
			continue
		var next_s: Array[Vector2] = []
		for seg: Vector2 in segs:
			if g1 <= seg.x + 0.02 or g0 >= seg.y - 0.02:
				next_s.append(seg)
				continue
			if g0 - seg.x > 0.16:
				next_s.append(Vector2(seg.x, g0))
			if seg.y - g1 > 0.16:
				next_s.append(Vector2(g1, seg.y))
		segs = next_s
	return segs


# ---------------------------------------------------------------------------
# Segmented Unified Wall Builder (Supports 1F + 2F Doors & Clear Windows)
# ---------------------------------------------------------------------------
static func _build_segmented_wall(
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
	is_cathedral_stained: bool,
	skip_wainscot: bool = false,
	extend_col_bot_y: float = 0.0
) -> Array[Dictionary]:
	var base_side: String = _normalize_wall_side(side.split("_")[0])
	var along_x: bool = (base_side == "south" or base_side == "north")
	var base_cap_y: float = y_bot + WAINSCOT_H + CUTCAP_H
	var wain_y: float = y_bot + WAINSCOT_H

	var sorted_ops: Array = openings.duplicate()
	sorted_ops.sort_custom(func(a: Dictionary, c: Dictionary) -> bool:
		var ay: float = float(a["y0"])
		var cy: float = float(c["y0"])
		if absf(ay - cy) > 0.05:
			return ay < cy
		return float(a["s0"]) < float(c["s0"])
	)

	var emit_wall_rect: Callable = func(tag: String, rs0: float, rs1: float, ry0: float, ry1: float, add_col: bool) -> void:
		var span: float = rs1 - rs0
		var rh: float = ry1 - ry0
		if span < 0.025 or rh < 0.025:
			return
		var smid: float = (rs0 + rs1) * 0.5
		var pos_fn: Callable = func(ymid: float) -> Vector3:
			return Vector3(smid, ymid, perp_coord) if along_x else Vector3(perp_coord, ymid, smid)
		var sz_fn: Callable = func(thick: float, h_val: float) -> Vector3:
			return Vector3(span, h_val, thick) if along_x else Vector3(thick, h_val, span)

		var upper_start: float = y_bot if skip_wainscot else base_cap_y
		if not skip_wainscot:
			if ry0 < wain_y:
				var wy1: float = minf(ry1, wain_y)
				_add_vis_box(
					wain_parent, mats, "%s_%s_Wain" % [side, tag],
					pos_fn.call((ry0 + wy1) * 0.5) as Vector3,
					sz_fn.call(WALL_T, wy1 - ry0) as Vector3,
					plinth_tex, 3.0
				)
			if ry0 < base_cap_y and ry1 > wain_y:
				var cy0: float = maxf(ry0, wain_y)
				var cy1: float = minf(ry1, base_cap_y)
				var cap_s0: float = maxf(rs0, s_min + 0.06)
				var cap_s1: float = minf(rs1, s_max - 0.06)
				var cap_span: float = cap_s1 - cap_s0
				if cy1 - cy0 > 0.01 and cap_span > 0.025:
					var cap_smid: float = (cap_s0 + cap_s1) * 0.5
					var cap_pos: Vector3 = Vector3(cap_smid, (cy0 + cy1) * 0.5, perp_coord) if along_x else Vector3(perp_coord, (cy0 + cy1) * 0.5, cap_smid)
					var cap_sz: Vector3 = Vector3(cap_span, cy1 - cy0, WALL_T + 0.08) if along_x else Vector3(WALL_T + 0.08, cy1 - cy0, cap_span)
					_add_vis_box(
						wain_parent, mats, "%s_%s_Cap" % [side, tag],
						cap_pos, cap_sz, "timber_beam_dark", 2.0
					)

		if ry1 > upper_start:
			var uy0: float = maxf(ry0, upper_start)
			var uy1: float = ry1
			if uy1 - uy0 > 0.02:
				_build_wall_band_mesh(
					upper_parent, mats, "%s_%s_Upper" % [side, tag],
					pos_fn.call((uy0 + uy1) * 0.5) as Vector3,
					sz_fn.call(WALL_T, uy1 - uy0) as Vector3,
					along_x, rs0, rs1, uy0, uy1, upper_start, y_top, split_ys, s_min, wall_tex
				)

		if add_col and solid_body != null:
			var col_y0: float = extend_col_bot_y if (ry0 <= y_bot + 0.02 and extend_col_bot_y < ry0) else ry0
			var col_h: float = ry1 - col_y0
			_add_col_shape(
				solid_body, "%s_%s_Col" % [side, tag],
				pos_fn.call((col_y0 + ry1) * 0.5) as Vector3,
				sz_fn.call(WALL_T, col_h) as Vector3
			)

	# 2D exact rectangle subtraction across ALL floors/openings (0 doorway blocking, 0 overlapping wall ZF2!)
	var built_doors: Array[Dictionary] = []
	var op_holes: Array[Rect2] = []
	var op_idx: int = 0
	for op_v: Variant in sorted_ops:
		var od: Dictionary = op_v as Dictionary
		var os0: float = clampf(float(od["s0"]), s_min + 0.04, s_max - 0.14)
		var os1: float = clampf(float(od["s1"]), os0 + 0.10, s_max - 0.04)
		var oy0: float = clampf(float(od["y0"]), y_bot, y_top - 0.10)
		var oy1: float = clampf(float(od["y1"]), oy0 + 0.10, y_top)
		op_holes.append(Rect2(os0, oy0, os1 - os0, oy1 - oy0))

		var omid: float = (os0 + os1) * 0.5
		if str(od["kind"]) == "door":
			var base_pos: Vector3 = Vector3(omid, oy0, perp_coord) if along_x else Vector3(perp_coord, oy0, omid)
			var d_style: String = str(od.get("style", "tavern"))
			var dname: String = "%s_Door_%d_%d" % [side, int(od.get("floor_idx", 0)), op_idx]
			var d_ref: Dictionary = _build_door_assembly(
				upper_parent, solid_body, mats, dname, base_pos, base_side,
				os1 - os0, oy1 - oy0, d_style, int(od.get("floor_idx", 0)), float(od.get("swing_sign", 1.0))
			)
			built_doors.append(d_ref)
		else:
			var opos: Vector3 = Vector3(omid, (oy0 + oy1) * 0.5, perp_coord) if along_x else Vector3(perp_coord, (oy0 + oy1) * 0.5, omid)
			var wtex_s: String = str(od.get("tex", ""))
			var use_stained: bool = is_cathedral_stained or ("stained" in wtex_s)
			var st_tint: Color = Color(0.58, 0.78, 0.98, 0.36) if (op_idx % 2 == 0) else Color(0.96, 0.78, 0.46, 0.36)
			_build_mullion_window(
				upper_parent, solid_body, mats,
				"%s_Win_%d" % [side, op_idx],
				opos, os1 - os0, oy1 - oy0, along_x, use_stained, st_tint
			)
		op_idx += 1

	var wall_base_rect: Rect2 = Rect2(s_min, y_bot, s_max - s_min, y_top - y_bot)
	var wall_pieces: Array[Rect2] = _subtract_rects_from_rect(wall_base_rect, op_holes, 0.025)
	for pi: int in range(wall_pieces.size()):
		var pr: Rect2 = wall_pieces[pi]
		emit_wall_rect.call("Seg_%d" % pi, pr.position.x, pr.end.x, pr.position.y, pr.end.y, true)

	return built_doors


static func _generate_default_windows(
	W: float,
	D: float,
	floors: Array[Dictionary],
	door_x: float,
	door_w: float
) -> Array[Dictionary]:
	var wins: Array[Dictionary] = []
	for f: Dictionary in floors:
		var fi: int = int(f.get("idx", 0))
		if fi < 0:
			continue
		var fy: float = float(f.get("y_local", 0.0))
		var ch: float = float(f.get("ceil_h", 4.4))
		var wy: float = fy + clampf(ch * 0.48, 1.65, 2.25)
		var wh: float = clampf(ch * 0.38, 1.35, 1.85)
		if W >= 16.0:
			for ox: float in [-W * 0.30, 0.0, W * 0.30]:
				wins.append({"wall": "north", "offset": ox, "y": wy, "w": 1.80, "h": wh, "floor_idx": fi})
				if fi >= 1 or absf(ox - door_x) > door_w * 0.5 + 1.25:
					wins.append({"wall": "south", "offset": ox, "y": wy, "w": 1.75, "h": wh, "floor_idx": fi})
		else:
			for ox: float in [-W * 0.26, W * 0.26]:
				wins.append({"wall": "north", "offset": ox, "y": wy, "w": 1.65, "h": wh, "floor_idx": fi})
				if fi >= 1 or absf(ox - door_x) > door_w * 0.5 + 1.05:
					wins.append({"wall": "south", "offset": ox, "y": wy, "w": 1.55, "h": wh, "floor_idx": fi})
		for side: String in ["west", "east"]:
			if D >= 12.0:
				for oz: float in [-D * 0.24, D * 0.24]:
					wins.append({"wall": side, "offset": oz, "y": wy, "w": 1.70, "h": wh, "floor_idx": fi})
			else:
				wins.append({"wall": side, "offset": 0.0, "y": wy, "w": 1.70, "h": wh, "floor_idx": fi})
	return wins


# ---------------------------------------------------------------------------
# Unified Roof + Vaulted Interior Ceiling Builder (Zero Flat-Box Soffit!)
# ---------------------------------------------------------------------------
static func _build_pitched_roof_and_vaulted_ceiling(
	roof_ceiling_grp: Node3D,
	solid_body: StaticBody3D,
	mats: R30Materials,
	W: float, D: float, wall_top_y: float, roof_h: float, ceiling_ridge_h: float,
	roof_tex: String, wall_tex: String, rafter_tex: String, plinth_tex: String,
	has_dormers: bool, has_chimney: bool, chimney_xz: Vector2
) -> void:
	var over_w: float = W + 1.10
	var over_d: float = D + 1.10
	var ridge_along_x: bool = W >= D
	var ohx: float = over_w * 0.5
	var ohz: float = over_d * 0.5
	var roof_base_y: float = wall_top_y + 0.04

	# 1. Exterior Pitched Roof Slopes + Perimeter Eave Soffit (NO interior flat soffit covering rafters!)
	var st_roof: SurfaceTool = SurfaceTool.new()
	st_roof.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_gable_ext: SurfaceTool = SurfaceTool.new()
	st_gable_ext.begin(Mesh.PRIMITIVE_TRIANGLES)

	if ridge_along_x:
		var slope_len: float = sqrt(ohz * ohz + roof_h * roof_h)
		var u_w: float = over_w / 3.8
		var v_s: float = slope_len / 3.8
		var n_pos: Vector3 = Vector3(0.0, ohz, roof_h).normalized()
		var n_neg: Vector3 = Vector3(0.0, ohz, -roof_h).normalized()
		_emit_quad(st_roof, Vector3(-ohx, roof_base_y, ohz), Vector3(-ohx, roof_base_y + roof_h, 0.0), Vector3(ohx, roof_base_y + roof_h, 0.0), Vector3(ohx, roof_base_y, ohz), n_pos, Vector2(0, v_s), Vector2(0, 0), Vector2(u_w, 0), Vector2(u_w, v_s))
		_emit_quad(st_roof, Vector3(ohx, roof_base_y, -ohz), Vector3(ohx, roof_base_y + roof_h, 0.0), Vector3(-ohx, roof_base_y + roof_h, 0.0), Vector3(-ohx, roof_base_y, -ohz), n_neg, Vector2(0, v_s), Vector2(0, 0), Vector2(u_w, 0), Vector2(u_w, v_s))
		var gx: float = W * 0.5 - 0.02
		var gz_eave: float = ohz - 0.04
		_emit_tri(st_gable_ext, Vector3(gx, roof_base_y, gz_eave), Vector3(gx, roof_base_y + roof_h, 0.0), Vector3(gx, roof_base_y, -gz_eave), Vector3(1, 0, 0), Vector2(0, roof_h / 3.8), Vector2(gz_eave / 3.8, 0), Vector2(over_d / 3.8, roof_h / 3.8))
		_emit_tri(st_gable_ext, Vector3(-gx, roof_base_y, -gz_eave), Vector3(-gx, roof_base_y + roof_h, 0.0), Vector3(-gx, roof_base_y, gz_eave), Vector3(-1, 0, 0), Vector2(0, roof_h / 3.8), Vector2(gz_eave / 3.8, 0), Vector2(over_d / 3.8, roof_h / 3.8))
	else:
		var slope_len: float = sqrt(ohx * ohx + roof_h * roof_h)
		var u_d: float = over_d / 3.8
		var v_s: float = slope_len / 3.8
		var n_pos: Vector3 = Vector3(roof_h, ohx, 0.0).normalized()
		var n_neg: Vector3 = Vector3(-roof_h, ohx, 0.0).normalized()
		_emit_quad(st_roof, Vector3(ohx, roof_base_y, ohz), Vector3(0.0, roof_base_y + roof_h, ohz), Vector3(0.0, roof_base_y + roof_h, -ohz), Vector3(ohx, roof_base_y, -ohz), n_pos, Vector2(0, v_s), Vector2(0, 0), Vector2(u_d, 0), Vector2(u_d, v_s))
		_emit_quad(st_roof, Vector3(-ohx, roof_base_y, -ohz), Vector3(0.0, roof_base_y + roof_h, -ohz), Vector3(0.0, roof_base_y + roof_h, ohz), Vector3(-ohx, roof_base_y, ohz), n_neg, Vector2(0, v_s), Vector2(0, 0), Vector2(u_d, 0), Vector2(u_d, v_s))
		var gz: float = D * 0.5 - 0.02
		var gx_eave: float = ohx - 0.04
		_emit_tri(st_gable_ext, Vector3(-gx_eave, roof_base_y, gz), Vector3(0.0, roof_base_y + roof_h, gz), Vector3(gx_eave, roof_base_y, gz), Vector3(0, 0, 1), Vector2(0, roof_h / 3.8), Vector2(gx_eave / 3.8, 0), Vector2(over_w / 3.8, roof_h / 3.8))
		_emit_tri(st_gable_ext, Vector3(gx_eave, roof_base_y, -gz), Vector3(0.0, roof_base_y + roof_h, -gz), Vector3(-gx_eave, roof_base_y, -gz), Vector3(0, 0, -1), Vector2(0, roof_h / 3.8), Vector2(gx_eave / 3.8, 0), Vector2(over_w / 3.8, roof_h / 3.8))

	_commit_st_mesh(roof_ceiling_grp, mats, "MainGableRoof", st_roof, roof_tex, Color.WHITE, false, false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, true)
	_commit_st_mesh(roof_ceiling_grp, mats, "MainGableRoof_Gable", st_gable_ext, wall_tex, Color.WHITE)

	if ridge_along_x:
		_add_vis_box(roof_ceiling_grp, mats, "RoofRidgeCap", Vector3(0.0, roof_base_y + roof_h + 0.10, 0.0), Vector3(over_w + 0.12, 0.18, 0.36), roof_tex, 3.0)
		for sgn: float in [-1.0, 1.0]:
			_add_vis_box(roof_ceiling_grp, mats, "RoofEaveFascia_%d" % int(sgn), Vector3(0.0, wall_top_y - 0.04, sgn * ohz), Vector3(over_w + 0.12, 0.18, 0.14), rafter_tex, 3.0)
	else:
		_add_vis_box(roof_ceiling_grp, mats, "RoofRidgeCap", Vector3(0.0, roof_base_y + roof_h + 0.10, 0.0), Vector3(0.36, 0.18, over_d + 0.12), roof_tex, 3.0)
		for sgn: float in [-1.0, 1.0]:
			_add_vis_box(roof_ceiling_grp, mats, "RoofEaveFascia_%d" % int(sgn), Vector3(sgn * ohx, wall_top_y - 0.04, 0.0), Vector3(0.14, 0.18, over_d + 0.12), rafter_tex, 3.0)

	if has_dormers:
		var dx_off: float = minf(W * 0.28, 4.8)
		for sgn_x: float in [-1.0, 1.0]:
			for sgn_z: float in [-1.0, 1.0]:
				var yaw_d: float = 0.0 if sgn_z > 0.0 else 180.0
				var dorm: Node3D = R27Props3D.add_3d_roof_dormer(
					roof_ceiling_grp, mats, "RoofDormer_%d_%d" % [int(sgn_x), int(sgn_z)],
					Vector3(sgn_x * dx_off, wall_top_y + 0.34, sgn_z * (D * 0.32)), yaw_d, 1.08, roof_tex, wall_tex
				)
				if dorm != null:
					mats.mark_no_batch(dorm)

	if has_chimney:
		var cx: float = clampf(chimney_xz.x, -W * 0.5 + 0.70, W * 0.5 - 0.70)
		var cz: float = clampf(chimney_xz.y, -D * 0.5 + 0.70, D * 0.5 - 0.70)
		var ch_bot: float = wall_top_y + 0.08
		var ch_top: float = roof_base_y + roof_h + 1.15
		var ch_h: float = ch_top - ch_bot
		_add_vis_box(roof_ceiling_grp, mats, "RoofChimneyStack", Vector3(cx, ch_bot + ch_h * 0.5, cz), Vector3(0.96, ch_h, 0.96), "hearth_brick_stone", 2.5)
		_add_vis_box(roof_ceiling_grp, mats, "RoofChimneyCap", Vector3(cx, ch_top + 0.11, cz), Vector3(1.18, 0.22, 1.18), plinth_tex, 2.0)

	# 2. Interior Vaulted Timber Ceiling Deck, Tie Beams, Rafters & Skylights
	var chx: float = (W + 0.24) * 0.5
	var chz: float = (D + 0.24) * 0.5
	var deck_thick: float = 0.12

	var st_deck: SurfaceTool = SurfaceTool.new()
	st_deck.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_gable_int: SurfaceTool = SurfaceTool.new()
	st_gable_int.begin(Mesh.PRIMITIVE_TRIANGLES)

	if ridge_along_x:
		var slope_len: float = sqrt(chz * chz + ceiling_ridge_h * ceiling_ridge_h)
		var u_w: float = (W + 0.24) / 3.2
		var v_s: float = slope_len / 3.2
		var n_pos: Vector3 = Vector3(0.0, chz, ceiling_ridge_h).normalized()
		var n_neg: Vector3 = Vector3(0.0, chz, -ceiling_ridge_h).normalized()
		_emit_quad(st_deck, Vector3(chx, wall_top_y, chz), Vector3(chx, wall_top_y + ceiling_ridge_h, 0.0), Vector3(-chx, wall_top_y + ceiling_ridge_h, 0.0), Vector3(-chx, wall_top_y, chz), -n_pos, Vector2(u_w, v_s), Vector2(u_w, 0), Vector2(0, 0), Vector2(0, v_s))
		_emit_quad(st_deck, Vector3(-chx, wall_top_y, -chz), Vector3(-chx, wall_top_y + ceiling_ridge_h, 0.0), Vector3(chx, wall_top_y + ceiling_ridge_h, 0.0), Vector3(chx, wall_top_y, -chz), -n_neg, Vector2(0, v_s), Vector2(0, 0), Vector2(u_w, 0), Vector2(u_w, v_s))
		_emit_quad(st_deck, Vector3(-chx, wall_top_y + deck_thick, chz), Vector3(-chx, wall_top_y + ceiling_ridge_h + deck_thick, 0.0), Vector3(chx, wall_top_y + ceiling_ridge_h + deck_thick, 0.0), Vector3(chx, wall_top_y + deck_thick, chz), n_pos, Vector2(0, v_s), Vector2(0, 0), Vector2(u_w, 0), Vector2(u_w, v_s))
		_emit_quad(st_deck, Vector3(chx, wall_top_y + deck_thick, -chz), Vector3(chx, wall_top_y + ceiling_ridge_h + deck_thick, 0.0), Vector3(-chx, wall_top_y + ceiling_ridge_h + deck_thick, 0.0), Vector3(-chx, wall_top_y + deck_thick, -chz), n_neg, Vector2(0, v_s), Vector2(0, 0), Vector2(u_w, 0), Vector2(u_w, v_s))
		var gw_x: float = W * 0.5 - 0.30
		_emit_tri(st_gable_int, Vector3(gw_x, wall_top_y, -chz), Vector3(gw_x, wall_top_y + ceiling_ridge_h, 0.0), Vector3(gw_x, wall_top_y, chz), Vector3(-1, 0, 0), Vector2(0, 1), Vector2(0.5, 0), Vector2(1, 1))
		_emit_tri(st_gable_int, Vector3(-gw_x, wall_top_y, chz), Vector3(-gw_x, wall_top_y + ceiling_ridge_h, 0.0), Vector3(-gw_x, wall_top_y, -chz), Vector3(1, 0, 0), Vector2(0, 1), Vector2(0.5, 0), Vector2(1, 1))
	else:
		var slope_len: float = sqrt(chx * chx + ceiling_ridge_h * ceiling_ridge_h)
		var u_d: float = (D + 0.24) / 3.2
		var v_s: float = slope_len / 3.2
		var n_pos: Vector3 = Vector3(ceiling_ridge_h, chx, 0.0).normalized()
		var n_neg: Vector3 = Vector3(-ceiling_ridge_h, chx, 0.0).normalized()
		_emit_quad(st_deck, Vector3(chx, wall_top_y, -chz), Vector3(0.0, wall_top_y + ceiling_ridge_h, -chz), Vector3(0.0, wall_top_y + ceiling_ridge_h, chz), Vector3(chx, wall_top_y, chz), -n_pos, Vector2(u_d, v_s), Vector2(u_d, 0), Vector2(0, 0), Vector2(0, v_s))
		_emit_quad(st_deck, Vector3(-chx, wall_top_y, chz), Vector3(0.0, wall_top_y + ceiling_ridge_h, chz), Vector3(0.0, wall_top_y + ceiling_ridge_h, -chz), Vector3(-chx, wall_top_y, -chz), -n_neg, Vector2(0, v_s), Vector2(0, 0), Vector2(u_d, 0), Vector2(u_d, v_s))
		_emit_quad(st_deck, Vector3(chx, wall_top_y + deck_thick, chz), Vector3(0.0, wall_top_y + ceiling_ridge_h + deck_thick, chz), Vector3(0.0, wall_top_y + ceiling_ridge_h + deck_thick, -chz), Vector3(chx, wall_top_y + deck_thick, -chz), n_pos, Vector2(0, v_s), Vector2(0, 0), Vector2(u_d, 0), Vector2(u_d, v_s))
		_emit_quad(st_deck, Vector3(-chx, wall_top_y + deck_thick, -chz), Vector3(0.0, wall_top_y + ceiling_ridge_h + deck_thick, -chz), Vector3(0.0, wall_top_y + ceiling_ridge_h + deck_thick, chz), Vector3(-chx, wall_top_y + deck_thick, chz), n_neg, Vector2(0, v_s), Vector2(0, 0), Vector2(u_d, 0), Vector2(u_d, v_s))
		var gw_z: float = D * 0.5 - 0.30
		_emit_tri(st_gable_int, Vector3(chx, wall_top_y, gw_z), Vector3(0.0, wall_top_y + ceiling_ridge_h, gw_z), Vector3(-chx, wall_top_y, gw_z), Vector3(0, 0, -1), Vector2(0, 1), Vector2(0.5, 0), Vector2(1, 1))
		_emit_tri(st_gable_int, Vector3(-chx, wall_top_y, -gw_z), Vector3(0.0, wall_top_y + ceiling_ridge_h, -gw_z), Vector3(chx, wall_top_y, -gw_z), Vector3(0, 0, 1), Vector2(0, 1), Vector2(0.5, 0), Vector2(1, 1))

	_commit_st_mesh(roof_ceiling_grp, mats, "CeilingDeck", st_deck, "wood_planks_oak", Color(0.88, 0.74, 0.58), false, false, 0.08, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_commit_st_mesh(roof_ceiling_grp, mats, "CeilingGables", st_gable_int, wall_tex, Color(0.96, 0.92, 0.86), false, false, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

	if ridge_along_x:
		_add_vis_box(roof_ceiling_grp, mats, "CeilingRidgeBeam", Vector3(0.0, wall_top_y + ceiling_ridge_h - 0.16, 0.0), Vector3(W - 0.44, 0.28, 0.30), rafter_tex, 3.0)
		var n_trusses: int = maxi(3, int(round(W / 4.0)))
		var slope_rad: float = atan2(ceiling_ridge_h, chz)
		var rafter_len: float = sqrt(chz * chz + ceiling_ridge_h * ceiling_ridge_h) - 0.35
		for ti: int in range(n_trusses):
			var tx: float = lerpf(-W * 0.38, W * 0.38, float(ti) / float(maxi(1, n_trusses - 1)))
			_add_vis_box(roof_ceiling_grp, mats, "CeilingTieBeam_%d" % ti, Vector3(tx, wall_top_y - 0.16, 0.0), Vector3(0.24, 0.26, D - 0.78), rafter_tex, 3.0)
			var kp_bot: float = wall_top_y
			var kp_top: float = wall_top_y + ceiling_ridge_h - 0.34
			if kp_top - kp_bot > 0.20:
				_add_vis_box(roof_ceiling_grp, mats, "CeilingKingPost_%d" % ti, Vector3(tx, (kp_bot + kp_top) * 0.5, 0.0), Vector3(0.20, kp_top - kp_bot, 0.20), rafter_tex, 2.0)
			for sgn: float in [-1.0, 1.0]:
				var r_mi: MeshInstance3D = _add_vis_box(
					roof_ceiling_grp, mats, "CeilingRafter_%d_%d" % [ti, int(sgn)],
					Vector3(tx, wall_top_y + ceiling_ridge_h * 0.5 - 0.14, sgn * chz * 0.5),
					Vector3(0.18, 0.18, rafter_len), rafter_tex, 2.5
				)
				r_mi.rotation.x = sgn * slope_rad
		for si: int in range(n_trusses - 1):
			var x0: float = lerpf(-W * 0.38, W * 0.38, float(si) / float(maxi(1, n_trusses - 1)))
			var x1: float = lerpf(-W * 0.38, W * 0.38, float(si + 1) / float(maxi(1, n_trusses - 1)))
			var sx: float = (x0 + x1) * 0.5
			var bay_w: float = maxf(0.80, absf(x1 - x0) - 0.52)
			for sgn: float in [-1.0, 1.0]:
				var sk_mi: MeshInstance3D = _add_vis_box(
					roof_ceiling_grp, mats, "CeilingSkylight_%d_%d" % [si, int(sgn)],
					Vector3(sx, wall_top_y + ceiling_ridge_h * 0.60 - 0.07, sgn * chz * 0.40),
					Vector3(bay_w, 0.05, minf(1.80, chz * 0.46)),
					"window_warm_leaded", 1.6, Color(1.15, 1.06, 0.88), 0.0, false, false, 0.36,
					GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				)
				sk_mi.rotation.x = sgn * slope_rad
	else:
		_add_vis_box(roof_ceiling_grp, mats, "CeilingRidgeBeam", Vector3(0.0, wall_top_y + ceiling_ridge_h - 0.16, 0.0), Vector3(0.30, 0.28, D - 0.44), rafter_tex, 3.0)
		var n_trusses: int = maxi(3, int(round(D / 4.0)))
		var slope_rad: float = atan2(ceiling_ridge_h, chx)
		var rafter_len: float = sqrt(chx * chx + ceiling_ridge_h * ceiling_ridge_h) - 0.35
		for ti: int in range(n_trusses):
			var tz: float = lerpf(-D * 0.38, D * 0.38, float(ti) / float(maxi(1, n_trusses - 1)))
			_add_vis_box(roof_ceiling_grp, mats, "CeilingTieBeam_%d" % ti, Vector3(0.0, wall_top_y - 0.16, tz), Vector3(W - 0.78, 0.26, 0.24), rafter_tex, 3.0)
			var kp_bot: float = wall_top_y
			var kp_top: float = wall_top_y + ceiling_ridge_h - 0.34
			if kp_top - kp_bot > 0.20:
				_add_vis_box(roof_ceiling_grp, mats, "CeilingKingPost_%d" % ti, Vector3(0.0, (kp_bot + kp_top) * 0.5, tz), Vector3(0.20, kp_top - kp_bot, 0.20), rafter_tex, 2.0)
			for sgn: float in [-1.0, 1.0]:
				var r_mi: MeshInstance3D = _add_vis_box(
					roof_ceiling_grp, mats, "CeilingRafter_%d_%d" % [ti, int(sgn)],
					Vector3(sgn * chx * 0.5, wall_top_y + ceiling_ridge_h * 0.5 - 0.14, tz),
					Vector3(rafter_len, 0.18, 0.18), rafter_tex, 2.5
				)
				r_mi.rotation.z = -sgn * slope_rad
		for si: int in range(n_trusses - 1):
			var z0: float = lerpf(-D * 0.38, D * 0.38, float(si) / float(maxi(1, n_trusses - 1)))
			var z1: float = lerpf(-D * 0.38, D * 0.38, float(si + 1) / float(maxi(1, n_trusses - 1)))
			var sz: float = (z0 + z1) * 0.5
			var bay_d: float = maxf(0.80, absf(z1 - z0) - 0.52)
			for sgn: float in [-1.0, 1.0]:
				var sk_mi: MeshInstance3D = _add_vis_box(
					roof_ceiling_grp, mats, "CeilingSkylight_%d_%d" % [si, int(sgn)],
					Vector3(sgn * chx * 0.40, wall_top_y + ceiling_ridge_h * 0.60 - 0.07, sz),
					Vector3(minf(1.80, chx * 0.46), 0.05, bay_d),
					"window_warm_leaded", 1.6, Color(1.15, 1.06, 0.88), 0.0, false, false, 0.36,
					GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				)
				sk_mi.rotation.z = -sgn * slope_rad

	if solid_body != null:
		_add_col_shape(solid_body, "CeilingRidge_Col", Vector3(0.0, roof_base_y + roof_h * 0.55, 0.0), Vector3(W, roof_h * 0.70, D))


static func _build_flat_coffered_ceiling(
	roof_ceiling_grp: Node3D,
	mats: R30Materials,
	W: float, D: float, total_h: float, rafter_tex: String
) -> void:
	# Flat timber coffered ceiling tucked cleanly below the rooftop terrace slab (y <= total_h - 0.18)
	var deck_bot_y: float = total_h - 0.185
	var n_beams_x: int = maxi(3, int(round(W / 4.2)))
	var n_beams_z: int = maxi(3, int(round(D / 4.2)))
	for xi: int in range(n_beams_x):
		var tx: float = lerpf(-W * 0.38, W * 0.38, float(xi) / float(maxi(1, n_beams_x - 1)))
		_add_vis_box(
			roof_ceiling_grp, mats, "CeilingCofferedBeamX_%d" % xi,
			Vector3(tx, deck_bot_y - 0.12, 0.0),
			Vector3(0.24, 0.24, D - 0.74), rafter_tex, 3.0
		)
	for zi: int in range(n_beams_z):
		var tz: float = lerpf(-D * 0.38, D * 0.38, float(zi) / float(maxi(1, n_beams_z - 1)))
		_add_vis_box(
			roof_ceiling_grp, mats, "CeilingCofferedBeamZ_%d" % zi,
			Vector3(0.0, deck_bot_y - 0.12, tz),
			Vector3(W - 0.74, 0.16, 0.20), rafter_tex, 3.0
		)


# ---------------------------------------------------------------------------
# 1. UNIFIED IN-PLACE MULTI-FLOOR BUILDING API
# ---------------------------------------------------------------------------
static func build_in_place_building(parent: Node3D, mats: R30Materials, cfg: Dictionary) -> Dictionary:
	var bid: String = str(cfg.get("id", "building"))
	var name_zh: String = str(cfg.get("name_zh", bid))
	var ground_center: Vector3 = _to_vec3(cfg.get("center", Vector3.ZERO), Vector3.ZERO)
	var plinth_y: float = float(cfg.get("plinth_y", FLOOR_PLINTH_Y))
	var floor_center: Vector3 = ground_center + Vector3(0.0, plinth_y, 0.0)

	var yaw_deg: float = 0.0
	if cfg.has("face_target_xz"):
		var tgt: Vector2 = _to_vec2(cfg["face_target_xz"], Vector2.ZERO)
		yaw_deg = rad_to_deg(atan2(tgt.x - ground_center.x, tgt.y - ground_center.z))
	elif cfg.has("yaw_deg"):
		yaw_deg = float(cfg["yaw_deg"])
	else:
		yaw_deg = rad_to_deg(atan2(-ground_center.x, -ground_center.z))

	var def_sz: Vector3 = Vector3(20.0, 8.8, 16.0)
	var sz_vec: Vector3 = _to_vec3(cfg.get("size", cfg.get("int_size", cfg.get("ext_size", def_sz))), def_sz)
	var W: float = maxf(8.0, float(cfg.get("width", sz_vec.x)))
	var D: float = maxf(8.0, float(cfg.get("depth", sz_vec.z)))

	var floors: Array[Dictionary] = []
	var raw_floors: Variant = cfg.get("floors", [])
	if raw_floors is Array and not (raw_floors as Array).is_empty():
		for fv: Variant in (raw_floors as Array):
			if fv is Dictionary:
				floors.append((fv as Dictionary).duplicate())
	else:
		floors.append({"idx": 0, "code": "1F", "label_zh": "1F 大厅", "y_local": 0.0, "ceil_h": 4.4})
		floors.append({"idx": 1, "code": "2F", "label_zh": "2F 环廊", "y_local": 4.4, "ceil_h": 4.4})
	floors.sort_custom(func(a: Dictionary, c: Dictionary) -> bool: return int(a.get("idx", 0)) < int(c.get("idx", 0)))

	var top_floor_d: Dictionary = floors[floors.size() - 1]
	var max_floor_top: float = float(top_floor_d.get("y_local", 0.0)) + float(top_floor_d.get("ceil_h", 4.4))
	var total_h: float = maxf(float(cfg.get("total_h", sz_vec.y)), max_floor_top)

	var has_b1: bool = false
	var b1_y: float = -4.2
	var floor_2f_y: float = 4.4
	var has_2f: bool = false
	for f: Dictionary in floors:
		var f_i: int = int(f.get("idx", 0))
		if f_i < 0:
			has_b1 = true
			b1_y = float(f.get("y_local", -4.2))
		elif f_i == 1:
			has_2f = true
			floor_2f_y = float(f.get("y_local", 4.4))

	var has_basement_cutout: bool = bool(cfg.get("has_basement_cutout", has_b1))
	var has_rooftop_garden: bool = bool(cfg.get("has_rooftop_garden", false))
	var rooftop_label_zh: String = str(cfg.get("rooftop_label_zh", "顶楼空中花园"))
	var roof_h: float = maxf(2.6, float(cfg.get("roof_h", clampf(minf(W, D) * 0.22, 3.0, 4.2))))
	var ceiling_ridge_h: float = clampf(minf(W, D) * 0.11, 1.25, 1.75)

	var wall_tex: String = str(cfg.get("wall_tex", "plaster_timber_cream"))
	var plinth_tex: String = str(cfg.get("plinth_tex", "stone_foundation"))
	var roof_tex: String = str(cfg.get("roof_tex", "roof_terracotta"))
	var floor_tex: String = str(cfg.get("floor_tex", "wood_planks_oak"))
	var floor_2f_tex: String = str(cfg.get("floor_2f_tex", floor_tex))
	var basement_wall_tex: String = str(cfg.get("basement_wall_tex", "stone_foundation"))
	var basement_floor_tex: String = str(cfg.get("basement_floor_tex", "plaza_flagstone"))
	var roof_rafter_tex: String = str(cfg.get("roof_rafter_tex", "timber_beam_dark"))
	var is_cathedral_stained: bool = (str(cfg.get("door_style", "")) == "cathedral" or "chapel" in bid)

	var door_style: String = str(cfg.get("door_style", "tavern"))
	var door_w: float = maxf(2.2, float(cfg.get("door_width", 2.8)))
	var door_h: float = clampf(float(cfg.get("door_height", 3.0)), 2.50, floor_2f_y - 0.45 if has_2f else total_h - 0.65)
	var max_door_off: float = maxf(0.0, W * 0.5 - 0.80 - door_w * 0.5)
	var door_x: float = clampf(float(cfg.get("door_x", 0.0)), -max_door_off, max_door_off)

	var sign_kind: String = str(cfg.get("sign_kind", ""))
	if not cfg.has("sign_kind"):
		if "smithy" in bid:
			sign_kind = "forge"
		elif "bakery" in bid:
			sign_kind = "bakery"
		elif "alchemy" in bid or "atelier" in bid:
			sign_kind = "alchemy"
		elif "guild" in bid:
			sign_kind = "guild"
		elif "tavern" in bid:
			sign_kind = "tavern"

	var has_chimney: bool = bool(cfg.get("has_chimney", not ("chapel" in bid)))
	var default_chim_xz: Vector2 = Vector2(-W * 0.5 + 1.25, -D * 0.5 + 1.25)
	var chimney_local_xz: Vector2 = _to_vec2(cfg.get("chimney_local_xz", default_chim_xz), default_chim_xz)
	var has_dormers: bool = bool(cfg.get("has_dormers", (not has_rooftop_garden) and has_2f))

	var yaw_rad: float = deg_to_rad(yaw_deg)
	var xform: Transform3D = Transform3D(Basis(Vector3.UP, yaw_rad), floor_center)
	var inv_xform: Transform3D = xform.affine_inverse()
	var local_to_world: Callable = func(lp: Vector3) -> Vector3: return xform * lp
	var world_to_local: Callable = func(wp: Vector3) -> Vector3: return inv_xform * wp

	var root: Node3D = Node3D.new()
	root.name = "R32Building_" + bid
	root.position = floor_center
	root.rotation_degrees.y = yaw_deg
	parent.add_child(root)
	mats.mark_no_batch(root)

	var solid_body: StaticBody3D = _make_body(root, "SolidBody", LAYER_SOLID | LAYER_CAMERA_WALL, mats)
	var walk_body: StaticBody3D = _make_body(root, "WalkBody", LAYER_WALKABLE, mats)
	var rail_body: StaticBody3D = _make_body(root, "RailBody", LAYER_GUARDRAIL, mats)
	var cam_ceil_body: StaticBody3D = _make_body(root, "CeilingCameraBlocker", 0, mats)
	_add_col_shape(cam_ceil_body, "CeilingDeck_CamCol", Vector3(0.0, total_h - 0.08 if has_rooftop_garden else total_h + 0.16, 0.0), Vector3(W, 0.24, D))

	var floor_groups: Dictionary = {}
	for f: Dictionary in floors:
		var f_idx: int = int(f.get("idx", 0))
		var f_code: String = str(f.get("code", "1F"))
		var fg: Node3D = Node3D.new()
		fg.name = "FloorGroup_" + f_code
		root.add_child(fg)
		mats.mark_no_batch(fg)
		floor_groups[f_idx] = fg

	var wall_groups: Dictionary = {}
	var wall_groups_by_floor: Dictionary = {}
	var curb_groups: Dictionary = {}
	for side_k: String in ["north", "south", "east", "west"]:
		var wg: Node3D = Node3D.new()
		wg.name = "WallGroup_" + side_k.capitalize()
		root.add_child(wg)
		mats.mark_no_batch(wg)
		wall_groups[side_k] = wg
		var cg: Node3D = Node3D.new()
		cg.name = "CurbGroup_" + side_k.capitalize()
		root.add_child(cg)
		mats.mark_no_batch(cg)
		curb_groups[side_k] = cg
	for f: Dictionary in floors:
		var f_idx: int = int(f.get("idx", 0))
		var f_code: String = str(f.get("code", str(f_idx)))
		var f_walls: Dictionary = {}
		for side_k: String in ["north", "south", "east", "west"]:
			var wgf: Node3D = Node3D.new()
			wgf.name = "WallFloor_%s_%s" % [f_code, side_k.capitalize()]
			root.add_child(wgf)
			mats.mark_no_batch(wgf)
			f_walls[side_k] = wgf
		wall_groups_by_floor[f_idx] = f_walls

	var roof_ceiling_grp: Node3D = Node3D.new()
	roof_ceiling_grp.name = "RoofCeilingGroup"
	root.add_child(roof_ceiling_grp)
	mats.mark_no_batch(roof_ceiling_grp)

	var rooftop_grp: Node3D = Node3D.new()
	rooftop_grp.name = "RooftopGardenGroup"
	root.add_child(rooftop_grp)
	mats.mark_no_batch(rooftop_grp)

	var ext_decor_grp: Node3D = Node3D.new()
	ext_decor_grp.name = "ExtDecorGroup"
	root.add_child(ext_decor_grp)
	mats.mark_no_batch(ext_decor_grp)

	var all_lights: Array[OmniLight3D] = []
	var flicker_lights: Array[Dictionary] = []
	var porch_lights: Array[Dictionary] = []
	var doors_list: Array[Dictionary] = []
	var stairs_meta: Array[Dictionary] = []
	var audit_items: Array[Dictionary] = []

	# 1. Exterior Stone Foundation Skirt (flush at ground_center.y so 0 underground terrain seam ZF2!) + Front Porch Steps
	if not has_basement_cutout:
		var skirt_h: float = plinth_y
		var skirt_cy: float = -skirt_h * 0.5
		var skirt_t: float = WALL_T
		var f_skirt_l_w: float = (door_x - door_w * 0.5) - (-W * 0.5)
		if f_skirt_l_w > 0.2:
			_add_vis_box(ext_decor_grp, mats, "FoundationSkirt_FL", Vector3(-W * 0.5 + f_skirt_l_w * 0.5, skirt_cy, D * 0.5 - skirt_t * 0.5), Vector3(f_skirt_l_w, skirt_h, skirt_t), plinth_tex, 3.0)
		var f_skirt_r_w: float = (W * 0.5) - (door_x + door_w * 0.5)
		if f_skirt_r_w > 0.2:
			_add_vis_box(ext_decor_grp, mats, "FoundationSkirt_FR", Vector3(W * 0.5 - f_skirt_r_w * 0.5, skirt_cy, D * 0.5 - skirt_t * 0.5), Vector3(f_skirt_r_w, skirt_h, skirt_t), plinth_tex, 3.0)
		_add_vis_box(ext_decor_grp, mats, "FoundationSkirt_B", Vector3(0.0, skirt_cy, -D * 0.5 + skirt_t * 0.5), Vector3(W, skirt_h, skirt_t), plinth_tex, 3.0)
		_add_vis_box(ext_decor_grp, mats, "FoundationSkirt_L", Vector3(-W * 0.5 + skirt_t * 0.5, skirt_cy, 0.0), Vector3(skirt_t, skirt_h, maxf(0.4, D - skirt_t * 2.0)), plinth_tex, 3.0)
		_add_vis_box(ext_decor_grp, mats, "FoundationSkirt_R", Vector3(W * 0.5 - skirt_t * 0.5, skirt_cy, 0.0), Vector3(skirt_t, skirt_h, maxf(0.4, D - skirt_t * 2.0)), plinth_tex, 3.0)

	var porch_w: float = minf(W - 0.6, door_w + 1.80)
	_add_vis_box(ext_decor_grp, mats, "FrontPorchThreshold", Vector3(door_x, -0.105, D * 0.5 + 0.31), Vector3(porch_w - 0.04, 0.17, 0.58), "curb_stone", 2.5)
	_add_vis_box(ext_decor_grp, mats, "FrontPorchStepLower", Vector3(door_x, -0.1325, D * 0.5 + 0.89), Vector3(porch_w - 0.06, 0.135, 0.56), plinth_tex, 2.5)
	var ramp_run: float = 1.48
	var ramp_rise: float = plinth_y
	var ramp_len: float = sqrt(ramp_run * ramp_run + ramp_rise * ramp_rise)
	var ramp_pitch: float = atan2(ramp_rise, ramp_run)
	_add_col_shape(
		walk_body, "FrontPorch_RampCol",
		Vector3(door_x, -ramp_rise * 0.5 - 0.10, D * 0.5 + ramp_run * 0.5),
		Vector3(porch_w + 0.30, 0.22, ramp_len + 0.16),
		Vector3(rad_to_deg(ramp_pitch), 0.0, 0.0)
	)
	_add_col_shape(
		walk_body, "DoorThreshold_WalkCol",
		Vector3(door_x, -FLOOR_SLAB_T * 0.5, D * 0.5 - WALL_T * 0.5),
		Vector3(door_w + 0.40, FLOOR_SLAB_T, WALL_T + 0.30)
	)
	for sgn: float in [-1.0, 1.0]:
		var cx_p: float = door_x + sgn * (porch_w * 0.5 + 0.16)
		var cz_p: float = D * 0.5 + 0.56
		_add_vis_box(ext_decor_grp, mats, "PorchCheek_%d" % int(sgn), Vector3(cx_p, 0.03, cz_p), Vector3(0.32, 0.46, 1.08), plinth_tex, 2.0)
		_add_col_shape(solid_body, "PorchCheek_Col_%d" % int(sgn), Vector3(cx_p, 0.03, cz_p), Vector3(0.32, 0.46, 1.08))

	# 2. Floor Slabs (B1 / 1F / 2F) with stair_openings & atrium_rects cutouts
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

	var full_slab_rect: Rect2 = Rect2(-(W - 0.16) * 0.5, -(D - 0.16) * 0.5, W - 0.16, D - 0.16)
	var inner_slab_rect: Rect2 = Rect2(-(W * 0.5 - WALL_T), -(D * 0.5 - WALL_T), W - WALL_T * 2.0, D - WALL_T * 2.0)
	for f: Dictionary in floors:
		var fi: int = int(f.get("idx", 0))
		var fy: float = float(f.get("y_local", 0.0))
		var fg: Node3D = floor_groups[fi] as Node3D
		var slab_tex: String = basement_floor_tex if fi < 0 else (floor_2f_tex if fi >= 1 else floor_tex)
		var holes: Array[Rect2] = []
		for h_v: Variant in (openings_by_floor.get(fi, []) as Array):
			holes.append(h_v as Rect2)
		var base_rect: Rect2 = inner_slab_rect if fi >= 0 else full_slab_rect
		var strips: Array[Rect2] = _subtract_rects_from_rect(base_rect, holes)
		for si: int in range(strips.size()):
			var sr: Rect2 = strips[si]
			var s_ctr: Vector3 = Vector3(sr.position.x + sr.size.x * 0.5, fy - FLOOR_SLAB_T * 0.5, sr.position.y + sr.size.y * 0.5)
			var s_sz: Vector3 = Vector3(sr.size.x, FLOOR_SLAB_T, sr.size.y)
			_add_vis_box(fg, mats, "FloorSlab_%s_%d" % [str(f.get("code", fi)), si], s_ctr, s_sz, slab_tex, 3.4)
			_add_col_shape(walk_body, "FloorSlab_%s_%d_WalkCol" % [str(f.get("code", fi)), si], s_ctr, s_sz)

	# 3. Corner Posts (per floor!) + B1 Basement Stone Walls (if has_b1)
	var wall_top_y: float = (total_h - 0.18) if has_rooftop_garden else total_h
	var ag_floors: Array[Dictionary] = []
	for f: Dictionary in floors:
		if int(f.get("idx", 0)) >= 0:
			ag_floors.append(f)
	if ag_floors.is_empty():
		ag_floors.append({"idx": 0, "code": "1F", "y_local": 0.0, "ceil_h": wall_top_y})

	var floor_bands: Array[Dictionary] = []
	for ai: int in range(ag_floors.size()):
		var fi_b: int = int(ag_floors[ai].get("idx", 0))
		var code_b: String = str(ag_floors[ai].get("code", "1F"))
		var by0: float = 0.0 if ai == 0 else float(ag_floors[ai].get("y_local", 0.0))
		var by1: float = float(ag_floors[ai + 1].get("y_local", wall_top_y)) if (ai + 1 < ag_floors.size()) else wall_top_y
		floor_bands.append({"idx": fi_b, "code": code_b, "y0": by0, "y1": by1, "is_ground": (ai == 0)})

	var post_sz: float = 0.42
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
		var cg_corner: Node3D = curb_groups[target_side] as Node3D

		if has_b1:
			var b1_fg: Node3D = floor_groups[-1] as Node3D
			var b1_wg_corner: Node3D = (wall_groups_by_floor[-1] as Dictionary)[target_side] as Node3D
			var b1_wain_h: float = WAINSCOT_H + CUTCAP_H
			_add_vis_box(b1_fg, mats, "CornerB1Base_" + tag, Vector3(cx, b1_y + WAINSCOT_H * 0.5, cz), Vector3(post_sz, WAINSCOT_H, post_sz), basement_wall_tex, 2.5)
			_add_vis_box(b1_fg, mats, "CornerB1Cap_" + tag, Vector3(cx, b1_y + WAINSCOT_H + CUTCAP_H * 0.5, cz), Vector3(post_sz + 0.08, CUTCAP_H, post_sz + 0.08), "timber_beam_dark", 2.0)
			var b1_corner_top: float = -0.025
			var b1_up_h: float = b1_corner_top - (b1_y + b1_wain_h)
			if b1_up_h > 0.1:
				_add_vis_box(b1_wg_corner, mats, "CornerB1Upper_" + tag, Vector3(cx, b1_y + b1_wain_h + b1_up_h * 0.5, cz), Vector3(post_sz, b1_up_h, post_sz), basement_wall_tex, 2.8)
			_add_col_shape(solid_body, "CornerB1_Col_" + tag, Vector3(cx, b1_y * 0.5, cz), Vector3(post_sz, absf(b1_y), post_sz))

		_add_vis_box(cg_corner, mats, "CornerBase_" + tag, Vector3(cx, WAINSCOT_H * 0.5, cz), Vector3(post_sz, WAINSCOT_H, post_sz), plinth_tex, 2.5)
		_add_vis_box(cg_corner, mats, "CornerCap_" + tag, Vector3(cx, WAINSCOT_H + CUTCAP_H * 0.5, cz), Vector3(post_sz + 0.08, CUTCAP_H, post_sz + 0.08), "timber_beam_dark", 2.0)
		for band_i: int in range(floor_bands.size()):
			var fb: Dictionary = floor_bands[band_i]
			var f_bi: int = int(fb["idx"])
			var f_wg_c: Node3D = (wall_groups_by_floor[f_bi] as Dictionary)[target_side] as Node3D
			var up_y0: float = (WAINSCOT_H + CUTCAP_H) if bool(fb["is_ground"]) else (float(fb["y0"]) - 0.03)
			var up_y1: float = float(fb["y1"]) - (0.03 if (band_i + 1 < floor_bands.size()) else 0.0)
			var up_h: float = up_y1 - up_y0
			if up_h > 0.05:
				_add_vis_box(f_wg_c, mats, "CornerUpper_%s_%s" % [str(fb["code"]), tag], Vector3(cx, up_y0 + up_h * 0.5, cz), Vector3(post_sz, up_h, post_sz), roof_rafter_tex, 3.0)
		_add_col_shape(solid_body, "Corner_Col_" + tag, Vector3(cx, (wall_top_y - plinth_y) * 0.5, cz), Vector3(post_sz, wall_top_y + plinth_y, post_sz))

	var half_x_span: float = W * 0.5 - 0.40
	var half_z_span: float = D * 0.5 - 0.40

	if has_b1:
		var b1_fg: Node3D = floor_groups[-1] as Node3D
		var b1_wdict: Dictionary = wall_groups_by_floor[-1] as Dictionary
		var b1_specs: Array = [
			["north", -half_x_span, half_x_span, -D * 0.5 + WALL_T * 0.5],
			["south", -half_x_span, half_x_span,  D * 0.5 - WALL_T * 0.5],
			["west",  -half_z_span, half_z_span, -W * 0.5 + WALL_T * 0.5],
			["east",  -half_z_span, half_z_span,  W * 0.5 - WALL_T * 0.5],
		]
		for bs_v: Variant in b1_specs:
			var bs: Array = bs_v as Array
			var sname: String = str(bs[0])
			_build_segmented_wall(
				b1_fg, b1_wdict[sname] as Node3D, solid_body, mats,
				sname + "_B1", float(bs[1]), float(bs[2]), float(bs[3]),
				b1_y, 0.0, basement_wall_tex, basement_wall_tex,
				[], [], false, false, b1_y
			)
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
					Vector3(rx, -FLOOR_SLAB_T - 0.11, 0.0),
					Vector3(0.26, 0.22, D - 0.90),
					basement_wall_tex, 2.8, Color(0.92, 0.90, 0.86)
				)

	# 4. 1F Front Door + Optional 2F Balcony Doors + Clear/Stained Glass Windows
	var openings_by_wall: Dictionary = {"north": [], "south": [], "east": [], "west": []}
	(openings_by_wall["south"] as Array).append({
		"s0": door_x - door_w * 0.5, "s1": door_x + door_w * 0.5,
		"y0": 0.0, "y1": door_h, "kind": "door", "style": door_style,
		"floor_idx": 0, "swing_sign": 1.0,
	})

	var door_2f_raw: Variant = cfg.get("door_2f", null)
	var door_2f_cfgs: Array[Dictionary] = []
	if door_2f_raw is Dictionary and not (door_2f_raw as Dictionary).is_empty():
		door_2f_cfgs.append(door_2f_raw as Dictionary)
	elif door_2f_raw is Array:
		for d2_v: Variant in (door_2f_raw as Array):
			if d2_v is Dictionary and not (d2_v as Dictionary).is_empty():
				door_2f_cfgs.append(d2_v as Dictionary)
	for d2: Dictionary in door_2f_cfgs:
		var d2_side: String = _normalize_wall_side(str(d2.get("side", d2.get("wall", cfg.get("ext_stair_side", "east")))))
		var d2_max_s: float = (half_x_span if (d2_side == "north" or d2_side == "south") else half_z_span) - 0.45
		var d2_w: float = clampf(float(d2.get("width", d2.get("w", 2.2))), 1.6, maxf(1.8, d2_max_s * 1.4))
		var d2_y0: float = float(d2.get("y", d2.get("floor_y", floor_2f_y)))
		var d2_h: float = clampf(float(d2.get("height", d2.get("h", 2.65))), 2.1, maxf(2.15, wall_top_y - d2_y0 - 0.45))
		var d2_off: float = clampf(float(d2.get("offset", d2.get("center_s", d2.get("s", 0.0)))), -d2_max_s + d2_w * 0.5, d2_max_s - d2_w * 0.5)
		(openings_by_wall[d2_side] as Array).append({
			"s0": d2_off - d2_w * 0.5, "s1": d2_off + d2_w * 0.5,
			"y0": d2_y0, "y1": d2_y0 + d2_h, "kind": "door",
			"style": str(d2.get("style", d2.get("door_style", door_style))),
			"floor_idx": 1, "swing_sign": float(d2.get("swing_sign", 1.0)),
		})
		var d2_along_x: bool = (d2_side == "north" or d2_side == "south")
		var d2_perp: float = (D * 0.5 - WALL_T * 0.5) if d2_side == "south" else ((-D * 0.5 + WALL_T * 0.5) if d2_side == "north" else ((W * 0.5 - WALL_T * 0.5) if d2_side == "east" else (-W * 0.5 + WALL_T * 0.5)))
		var d2_wpos: Vector3 = Vector3(d2_off, d2_y0 - FLOOR_SLAB_T * 0.5, d2_perp) if d2_along_x else Vector3(d2_perp, d2_y0 - FLOOR_SLAB_T * 0.5, d2_off)
		var d2_wsz: Vector3 = Vector3(d2_w + 0.24, FLOOR_SLAB_T, WALL_T + 0.24) if d2_along_x else Vector3(WALL_T + 0.24, FLOOR_SLAB_T, d2_w + 0.24)
		_add_col_shape(walk_body, "Door2F_%s_WalkCol" % d2_side, d2_wpos, d2_wsz)

	var raw_wins: Array = cfg.get("windows", []) as Array
	var win_list: Array[Dictionary] = []
	if raw_wins.is_empty():
		win_list = _generate_default_windows(W, D, floors, door_x, door_w)
	else:
		for rw: Variant in raw_wins:
			if rw is Dictionary:
				win_list.append((rw as Dictionary).duplicate())

	for w: Dictionary in win_list:
		var side: String = _normalize_wall_side(str(w.get("wall", w.get("side", "north"))))
		var max_s: float = (half_x_span if (side == "north" or side == "south") else half_z_span) - 0.35
		var ww: float = clampf(float(w.get("w", 1.75)), 0.70, maxf(0.80, max_s * 1.5))
		var wh: float = clampf(float(w.get("h", 1.60)), 0.70, wall_top_y - 1.15)
		var off: float = clampf(float(w.get("offset", 0.0)), -max_s + ww * 0.5, max_s - ww * 0.5)
		var wy: float = clampf(float(w.get("y", 2.00)), 0.72 + wh * 0.5, wall_top_y - 0.42 - wh * 0.5)
		var cand_s0: float = off - ww * 0.5
		var cand_s1: float = off + ww * 0.5
		var cand_y0: float = wy - wh * 0.5
		var cand_y1: float = wy + wh * 0.5

		var clash: bool = false
		for ex: Variant in (openings_by_wall[side] as Array):
			var exd: Dictionary = ex as Dictionary
			var overlap_s: float = minf(cand_s1, float(exd["s1"])) - maxf(cand_s0, float(exd["s0"]))
			var overlap_y: float = minf(cand_y1, float(exd["y1"])) - maxf(cand_y0, float(exd["y0"]))
			if overlap_s > -0.26 and overlap_y > -0.26:
				clash = true
				break
		if not clash:
			(openings_by_wall[side] as Array).append({
				"s0": cand_s0, "s1": cand_s1, "y0": cand_y0, "y1": cand_y1,
				"kind": "window", "tex": str(w.get("tex", cfg.get("window_tex", ""))),
			})

	var split_ys: Array[float] = []
	for f: Dictionary in floors:
		var fy: float = float(f.get("y_local", 0.0))
		if fy > 1.0 and fy < wall_top_y - 0.5:
			split_ys.append(fy - 0.10)

	var wall_specs: Array = [
		["north", -half_x_span, half_x_span, -D * 0.5 + WALL_T * 0.5],
		["south", -half_x_span, half_x_span,  D * 0.5 - WALL_T * 0.5],
		["west",  -half_z_span, half_z_span, -W * 0.5 + WALL_T * 0.5],
		["east",  -half_z_span, half_z_span,  W * 0.5 - WALL_T * 0.5],
	]
	for fb: Dictionary in floor_bands:
		var f_bi: int = int(fb["idx"])
		var f_code: String = str(fb["code"])
		var by0: float = float(fb["y0"])
		var by1: float = float(fb["y1"])
		var is_gnd: bool = bool(fb["is_ground"])
		var f_wdict: Dictionary = wall_groups_by_floor[f_bi] as Dictionary
		var ext_col_bot: float = (0.0 if has_b1 else -plinth_y) if is_gnd else by0

		for ws_v: Variant in wall_specs:
			var ws: Array = ws_v as Array
			var sname: String = str(ws[0])
			var f_ops: Array = []
			for op_v: Variant in (openings_by_wall[sname] as Array):
				var od: Dictionary = (op_v as Dictionary).duplicate()
				var match_fi: int = int(od.get("floor_idx", -99))
				if match_fi == -99:
					var y_mid: float = (float(od["y0"]) + float(od["y1"])) * 0.5
					match_fi = int(floor_bands[floor_bands.size() - 1]["idx"])
					for cand_fb: Dictionary in floor_bands:
						if y_mid < float(cand_fb["y1"]):
							match_fi = int(cand_fb["idx"])
							break
				if match_fi == f_bi:
					od["y0"] = clampf(float(od["y0"]), by0, by1 - 0.15)
					od["y1"] = clampf(float(od["y1"]), float(od["y0"]) + 0.10, by1)
					f_ops.append(od)

			var up_parent: Node3D = f_wdict[sname] as Node3D
			var wn_parent: Node3D = (curb_groups[sname] as Node3D) if is_gnd else up_parent
			var band_label: String = sname if is_gnd else ("%s_%s" % [sname, f_code])
			var built_d: Array[Dictionary] = _build_segmented_wall(
				wn_parent, up_parent, solid_body, mats,
				band_label, float(ws[1]), float(ws[2]), float(ws[3]),
				by0, by1, wall_tex, plinth_tex,
				f_ops, [], is_cathedral_stained, not is_gnd, ext_col_bot
			)
			for bd_item: Dictionary in built_d:
				doors_list.append(bd_item)

	# 5. Front Porch Awning, Lanterns, Shop Hanging Sign (attached to 1F south wall so they fade cleanly on 1F & B1!)
	var south_wg: Node3D = (wall_groups_by_floor[int(floor_bands[0]["idx"])] as Dictionary)["south"] as Node3D
	var z_face: float = D * 0.5
	var aw_w: float = minf(W - 0.8, door_w + 1.85)
	var aw_y: float = minf(wall_top_y - 0.25, door_h + 0.86)
	var hw: float = aw_w * 0.5
	var z0: float = z_face + 0.06
	var z1: float = z_face + 1.44
	var y0_aw: float = aw_y
	var y1_aw: float = aw_y - 0.42

	if door_style == "cathedral" or "chapel" in bid:
		var cat_y0: float = minf(wall_top_y - 0.35, door_h + 1.12)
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
		var cat_mi: MeshInstance3D = _commit_st_mesh(south_wg, mats, "CathedralPorticoCanopy", st_cat, "roof_slate_blue", Color(0.92, 0.96, 1.02))
		cat_mi.position = Vector3(door_x, 0.0, 0.0)
		y1_aw = cat_y1
	else:
		var aw_tex: String = "awning_red_cream"
		if "alchemy" in bid or "atelier" in bid:
			aw_tex = "awning_teal_gold"
		elif "bakery" in bid or "harbor" in bid:
			aw_tex = "awning_blue_cream"
		var slab_t: float = 0.042
		var st_aw: SurfaceTool = SurfaceTool.new()
		st_aw.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n_top: Vector3 = Vector3(0.0, z1 - z0, y0_aw - y1_aw).normalized()
		var t0: Vector3 = Vector3(-hw, y1_aw, z1)
		var t1: Vector3 = Vector3(-hw, y0_aw, z0)
		var t2: Vector3 = Vector3( hw, y0_aw, z0)
		var t3: Vector3 = Vector3( hw, y1_aw, z1)
		var b0: Vector3 = Vector3(-hw, y1_aw - slab_t, z1)
		var b1: Vector3 = Vector3(-hw, y0_aw - slab_t, z0)
		var b2: Vector3 = Vector3( hw, y0_aw - slab_t, z0)
		var b3: Vector3 = Vector3( hw, y1_aw - slab_t, z1)
		_emit_quad(st_aw, t0, t1, t2, t3, n_top, Vector2(0, 1.4), Vector2(0, 0), Vector2(aw_w / 1.5, 0), Vector2(aw_w / 1.5, 1.4))
		_emit_quad(st_aw, b3, b2, b1, b0, -n_top, Vector2(aw_w / 1.5, 1.4), Vector2(aw_w / 1.5, 0), Vector2(0, 0), Vector2(0, 1.4))
		_emit_quad(st_aw, b0, t0, t3, b3, Vector3(0, 0, 1), Vector2(0, 0.08), Vector2(0, 0), Vector2(aw_w / 1.5, 0), Vector2(aw_w / 1.5, 0.08))
		_emit_quad(st_aw, b2, t2, t1, b1, Vector3(0, 0, -1), Vector2(0, 0.08), Vector2(0, 0), Vector2(aw_w / 1.5, 0), Vector2(aw_w / 1.5, 0.08))
		_emit_quad(st_aw, b1, t1, t0, b0, Vector3(-1, 0, 0), Vector2(0, 0.08), Vector2(0, 0), Vector2(1.4, 0), Vector2(1.4, 0.08))
		_emit_quad(st_aw, b3, t3, t2, b2, Vector3(1, 0, 0), Vector2(0, 0.08), Vector2(0, 0), Vector2(1.4, 0), Vector2(1.4, 0.08))
		var aw_mi: MeshInstance3D = _commit_st_mesh(south_wg, mats, "FrontDoorAwning", st_aw, aw_tex, Color.WHITE)
		aw_mi.position = Vector3(door_x, 0.0, 0.0)

	for sgn: float in [-1.0, 1.0]:
		var bx: float = door_x + sgn * (hw - 0.14)
		_add_vis_box(south_wg, mats, "AwningBracket_%d" % int(sgn), Vector3(bx, y1_aw - 0.10, (z0 + z1) * 0.5), Vector3(0.10, 0.10, 1.24), "timber_beam_dark", 1.0)
		var lx: float = door_x + sgn * (door_w * 0.5 + 0.56)
		var ly: float = minf(door_h - 0.15, 2.45)
		_add_vis_box(south_wg, mats, "PorchLampArm_%d" % int(sgn), Vector3(lx, ly + 0.24, z_face + 0.16), Vector3(0.06, 0.06, 0.28), "timber_beam_dark", 1.0)
		var l_node: Node3D = R27Props3D.add_3d_lantern(south_wg, mats, "PorchLantern_%d" % int(sgn), Vector3(lx, ly - 0.30, z_face + 0.28), 0.40, 0.50, 1.55, false)
		if l_node != null:
			mats.mark_no_batch(l_node)
		var pol: OmniLight3D = OmniLight3D.new()
		pol.name = "PorchOmni_%d" % int(sgn)
		pol.position = Vector3(lx, ly - 0.05, z_face + 0.55)
		pol.light_color = Color("#FFCD7A")
		pol.light_energy = 1.45
		pol.omni_range = 8.5
		pol.omni_attenuation = 1.35
		pol.shadow_enabled = false
		ext_decor_grp.add_child(pol)
		porch_lights.append({"light": pol, "base": 1.45, "phase": sgn * 1.1})

	if not sign_kind.is_empty():
		var sx: float = door_x + minf(W * 0.5 - 0.75, door_w * 0.5 + 1.28)
		var sy: float = minf(wall_top_y - 0.85, door_h + 0.24)
		var mapped_type: String = "tavern"
		if sign_kind == "smithy" or sign_kind == "forge":
			mapped_type = "forge"
		elif sign_kind == "bakery":
			mapped_type = "bakery"
		elif sign_kind == "alchemy":
			mapped_type = "alchemy"
		elif sign_kind == "guild":
			mapped_type = "guild"
		_add_vis_box(south_wg, mats, "ShopSignBracket", Vector3(sx, sy + 0.72, z_face + 0.42), Vector3(0.10, 0.10, 0.78), "timber_beam_dark", 1.0)
		add_shop_sign(south_wg, mats, "ShopHangingSign", Vector3(sx, sy - 0.18, z_face + 0.78), mapped_type, 1.15, 0.92, 0.0, false)

	if W >= 11.5:
		for sgn: float in [-1.0, 1.0]:
			var fx: float = clampf(door_x + sgn * (door_w * 0.5 + 2.35), -W * 0.5 + 1.05, W * 0.5 - 1.05)
			if absf(fx - door_x) > porch_w * 0.5 + 0.95:
				var fb_n: Node3D = R27Props3D.add_3d_flower_box(ext_decor_grp, mats, "ExtFrontFlower_%d" % int(sgn), Vector3(fx, -plinth_y - 0.02, z_face + 0.48), 1.15, 0.56, 0.0, false)
				if fb_n != null:
					mats.mark_no_batch(fb_n)
				_add_col_shape(solid_body, "ExtFrontFlower_Col_%d" % int(sgn), Vector3(fx, -plinth_y + 0.26, z_face + 0.48), Vector3(1.15, 0.56, 0.48))

	# 2F Exterior Belt Timber Beam (split around any 2F doors/openings intersecting belt height -> 0 jamb/sill ZF2!)
	if has_2f:
		var belt_y0: float = floor_2f_y - 0.15
		var belt_y1: float = floor_2f_y + 0.03
		var belt_specs: Array = [
			["south", true,  D * 0.5 + 0.04, W * 0.5 - 0.42],
			["north", true, -D * 0.5 - 0.04, W * 0.5 - 0.42],
			["east",  false, W * 0.5 + 0.04, D * 0.5 - 0.42],
			["west",  false,-W * 0.5 - 0.04, D * 0.5 - 0.42],
		]
		for bs_v: Variant in belt_specs:
			var bsa: Array = bs_v as Array
			var b_side: String = str(bsa[0])
			var along_x: bool = bool(bsa[1])
			var perp_v: float = float(bsa[2])
			var max_hs: float = float(bsa[3])
			var belt_gaps: Array[Vector2] = []
			for op_v: Variant in (openings_by_wall.get(b_side, []) as Array):
				var od: Dictionary = op_v as Dictionary
				var arch_pad: float = 0.62 if str(od.get("kind", "")) == "door" else 0.02
				if float(od["y0"]) <= belt_y1 + 0.06 and float(od["y1"]) >= belt_y0 - arch_pad:
					belt_gaps.append(Vector2(float(od["s0"]) - 0.07, float(od["s1"]) + 0.07))
			var b_segs: Array[Vector2] = _subtract_spans(-max_hs, max_hs, belt_gaps)
			var belt_fi: int = 1 if wall_groups_by_floor.has(1) else int(floor_bands[0]["idx"])
			var wg_b: Node3D = (wall_groups_by_floor[belt_fi] as Dictionary)[b_side] as Node3D
			for bi: int in range(b_segs.size()):
				var bs_seg: Vector2 = b_segs[bi]
				var b_len: float = bs_seg.y - bs_seg.x
				var b_mid: float = (bs_seg.x + bs_seg.y) * 0.5
				var b_pos: Vector3 = Vector3(b_mid, floor_2f_y - 0.06, perp_v) if along_x else Vector3(perp_v, floor_2f_y - 0.06, b_mid)
				var b_sz: Vector3 = Vector3(b_len, 0.18, 0.08) if along_x else Vector3(0.08, 0.18, b_len)
				_add_vis_box(wg_b, mats, "ExtBelt2F_%s_%d" % [b_side, bi], b_pos, b_sz, "timber_beam_dark", 3.0)

	# 6. Warm Interior Even Fill Lights (culled smoothly beyond 28m in update_building_state)
	var light_span: float = maxf(W, D)
	for f: Dictionary in floors:
		var fi: int = int(f.get("idx", 0))
		var fy: float = float(f.get("y_local", 0.0))
		var ch: float = float(f.get("ceil_h", 4.4))
		var fg: Node3D = floor_groups[fi] as Node3D
		var ly: float = fy + clampf(ch * 0.72, 2.55, 3.50)
		var l_col: Color = Color("#FFD492") if fi < 0 else Color("#FFE4B8")
		var main_e: float = 1.85 if fi < 0 else 1.75
		var corner_e: float = 1.45 if fi < 0 else 1.35

		var pts: Array = [
			["Center", Vector3(0.0, ly, 0.0), main_e + 0.15, maxf(12.5, light_span * 0.80)],
			["West", Vector3(-W * 0.27, ly - 0.15, 0.0), corner_e + 0.10, maxf(8.5, W * 0.45)],
			["East", Vector3( W * 0.27, ly - 0.15, 0.0), corner_e + 0.10, maxf(8.5, W * 0.45)],
		]
		for lp_v: Variant in pts:
			var lpa: Array = lp_v as Array
			var ol: OmniLight3D = OmniLight3D.new()
			ol.name = "FloorFill_%s_%s" % [str(f.get("code", fi)), str(lpa[0])]
			ol.position = lpa[1] as Vector3
			ol.light_color = l_col
			ol.light_energy = float(lpa[2])
			ol.omni_range = float(lpa[3])
			ol.omni_attenuation = 1.05
			ol.shadow_enabled = false
			ol.visible = false
			fg.add_child(ol)
			all_lights.append(ol)

	var entry_ol: OmniLight3D = OmniLight3D.new()
	entry_ol.name = "SouthEntryDaylightBounce"
	entry_ol.position = Vector3(door_x, 2.35, D * 0.5 - 1.65)
	entry_ol.light_color = Color("#FFF0D2")
	entry_ol.light_energy = 1.40
	entry_ol.omni_range = 10.5
	entry_ol.omni_attenuation = 1.15
	entry_ol.shadow_enabled = false
	entry_ol.visible = false
	(floor_groups[0] as Node3D).add_child(entry_ol)
	all_lights.append(entry_ol)

	# 7. Roof / Coffered Ceiling / Walkable Rooftop Garden Terrace
	if has_rooftop_garden:
		_build_flat_coffered_ceiling(roof_ceiling_grp, mats, W, D, total_h, roof_rafter_tex)
	else:
		_build_pitched_roof_and_vaulted_ceiling(
			roof_ceiling_grp, solid_body, mats, W, D, wall_top_y, roof_h, ceiling_ridge_h,
			roof_tex, wall_tex, roof_rafter_tex, plinth_tex, has_dormers, has_chimney, chimney_local_xz
		)

	audit_items.append({
		"id": "bld_" + bid,
		"category": "building",
		"pos": floor_center,
		"size": Vector3(W, wall_top_y, D),
		"floor_y": ground_center.y,
		"yaw": yaw_deg,
		"node": root,
	})

	var out_raw: Vector3 = local_to_world.call(Vector3(door_x, 0.0, D * 0.5 + 2.15)) as Vector3
	var door_outside_spawn: Vector3 = Vector3(out_raw.x, ground_center.y, out_raw.z)
	var door_world_pos: Vector3 = local_to_world.call(Vector3(door_x, 0.0, D * 0.5 - WALL_T * 0.5)) as Vector3

	var bld: Dictionary = {
		"id": bid,
		"name_zh": name_zh,
		"root": root,
		"center": ground_center,
		"floor_center": floor_center,
		"plinth_y": plinth_y,
		"yaw_deg": yaw_deg,
		"xform": xform,
		"inv_xform": inv_xform,
		"local_to_world": local_to_world,
		"world_to_local": world_to_local,
		"width": W,
		"depth": D,
		"wall_h": total_h,
		"total_h": total_h,
		"roof_h": roof_h,
		"ceiling_ridge_h": 0.0 if has_rooftop_garden else ceiling_ridge_h,
		"floors": floors,
		"solid_body": solid_body,
		"walk_body": walk_body,
		"rail_body": rail_body,
		"cam_ceil_body": cam_ceil_body,
		"floor_groups": floor_groups,
		"wall_groups": wall_groups,
		"wall_groups_by_floor": wall_groups_by_floor,
		"curb_groups": curb_groups,
		"roof_ceiling_grp": roof_ceiling_grp,
		"rooftop_grp": rooftop_grp,
		"ext_decor_grp": ext_decor_grp,
		"doors": doors_list,
		"stairs_meta": stairs_meta,
		"all_lights": all_lights,
		"flicker_lights": flicker_lights,
		"porch_lights": porch_lights,
		"door_outside_spawn": door_outside_spawn,
		"door_outside_yaw_deg": wrapf(yaw_deg, -180.0, 180.0),
		"door_world_pos": door_world_pos,
		"door_x": door_x,
		"door_width": door_w,
		"door_height": door_h,
		"entry_spawn_local": Vector3(door_x, 0.0, D * 0.5 - 2.35),
		"has_rooftop_garden": has_rooftop_garden,
		"rooftop_y_local": total_h,
		"rooftop_label_zh": rooftop_label_zh,
		"has_basement_cutout": has_basement_cutout,
		"has_chimney": has_chimney,
		"chimney_local_xz": chimney_local_xz,
		"plinth_tex": plinth_tex,
		"is_inside": false,
		"on_rooftop": false,
		"current_floor_idx": 0,
		"cutaway_alphas": {},
		"anim_t": 0.0,
		"audit_items": audit_items,
	}

	if has_rooftop_garden and bool(cfg.get("auto_rooftop_deck", true)):
		var r_ops: Array = cfg.get("rooftop_openings", []) as Array
		add_rooftop_garden_deck(bld, mats, "RooftopGarden", float(cfg.get("parapet_h", 0.95)), r_ops)

	return bld


# ---------------------------------------------------------------------------
# 2. ROOFTOP GARDEN DECK, PLANTERS, PERGOLA & 2F BALCONY / EXTERIOR STAIRS
# ---------------------------------------------------------------------------
static func _clear_tagged_children(parent: Node, tag_meta: StringName) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var to_free: Array[Node] = []
	for ch: Node in parent.get_children():
		if ch.has_meta(tag_meta):
			to_free.append(ch)
	for n: Node in to_free:
		parent.remove_child(n)
		n.queue_free()


static func _parse_rooftop_openings(opening_rects: Array, bld: Dictionary) -> Dictionary:
	var W: float = float(bld.get("width", 20.0))
	var D: float = float(bld.get("depth", 16.0))
	var total_h: float = float(bld.get("total_h", 8.8))
	var gaps: Dictionary = {"north": [], "south": [], "east": [], "west": []}
	var rects: Array[Rect2] = []

	for op_v: Variant in opening_rects:
		if op_v is Dictionary:
			var od: Dictionary = op_v as Dictionary
			if od.has("side"):
				var sk: String = _normalize_wall_side(str(od["side"]))
				var s0: float = float(od.get("s0", float(od.get("center", 0.0)) - float(od.get("width", 2.6)) * 0.5))
				var s1: float = float(od.get("s1", float(od.get("center", 0.0)) + float(od.get("width", 2.6)) * 0.5))
				(gaps[sk] as Array).append(Vector2(s0, s1))
				continue
		var r: Rect2 = _to_rect2(op_v)
		if r.size.x > 0.04 and r.size.y > 0.04:
			rects.append(r)

	# Auto-include openings for any exterior staircase reaching the rooftop level
	if opening_rects.is_empty():
		for sm_v: Variant in (bld.get("stairs_meta", []) as Array):
			if sm_v is Dictionary:
				var sm: Dictionary = sm_v as Dictionary
				if bool(sm.get("is_exterior", false)):
					var top_l: Vector3 = sm.get("top_local", Vector3.ZERO) as Vector3
					var sw: float = float(sm.get("width", 2.0))
					if top_l.y >= total_h - 0.55:
						rects.append(Rect2(top_l.x - sw * 0.70, top_l.z - sw * 0.70, sw * 1.40, sw * 1.40))

	var edge_x: float = W * 0.5 + 0.10
	var edge_z: float = D * 0.5 + 0.10
	for r: Rect2 in rects:
		if r.position.y <= -edge_z + 0.80 and r.end.y >= -edge_z - 0.80:
			(gaps["north"] as Array).append(Vector2(r.position.x, r.end.x))
		if r.position.y <= edge_z + 0.80 and r.end.y >= edge_z - 0.80:
			(gaps["south"] as Array).append(Vector2(r.position.x, r.end.x))
		if r.position.x <= -edge_x + 0.80 and r.end.x >= -edge_x - 0.80:
			(gaps["west"] as Array).append(Vector2(r.position.y, r.end.y))
		if r.position.x <= edge_x + 0.80 and r.end.x >= edge_x - 0.80:
			(gaps["east"] as Array).append(Vector2(r.position.y, r.end.y))
	return gaps


static func add_rooftop_garden_deck(
	bld: Dictionary,
	mats: R30Materials,
	bname: String = "RooftopGarden",
	parapet_h: float = 0.95,
	opening_rects: Array = []
) -> Node3D:
	var rooftop_grp: Node3D = bld.get("rooftop_grp", null) as Node3D
	if rooftop_grp == null:
		return null
	var walk_body: StaticBody3D = bld.get("walk_body", null) as StaticBody3D
	var rail_body: StaticBody3D = bld.get("rail_body", null) as StaticBody3D
	var solid_body: StaticBody3D = bld.get("solid_body", null) as StaticBody3D

	var tag_meta: StringName = &"_r32_rooftop_deck"
	_clear_tagged_children(rooftop_grp, tag_meta)
	_clear_tagged_children(walk_body, tag_meta)
	_clear_tagged_children(rail_body, tag_meta)
	_clear_tagged_children(solid_body, tag_meta)

	var W: float = float(bld.get("width", 20.0))
	var D: float = float(bld.get("depth", 16.0))
	var total_h: float = float(bld.get("total_h", 8.8))
	var plinth_tex: String = str(bld.get("plinth_tex", "stone_foundation"))

	var deck_root: Node3D = Node3D.new()
	deck_root.name = bname
	deck_root.set_meta(tag_meta, true)
	rooftop_grp.add_child(deck_root)
	mats.mark_no_batch(deck_root)

	# 1. Overhanging Walkable Terrace Slab (top at y_local = total_h, thickness = 0.18 -> bottom at total_h - 0.18)
	var over_w: float = W + 0.44
	var over_d: float = D + 0.44
	_add_vis_box(
		deck_root, mats, bname + "_Slab",
		Vector3(0.0, total_h - 0.09, 0.0), Vector3(over_w, 0.18, over_d),
		"plaza_flagstone", 3.4, Color(0.98, 0.96, 0.92)
	)
	var w_cs: CollisionShape3D = _add_col_shape(
		walk_body, bname + "_Slab_WalkCol",
		Vector3(0.0, total_h - 0.09, 0.0), Vector3(over_w, 0.18, over_d)
	)
	if w_cs != null:
		w_cs.set_meta(tag_meta, true)

	# Molded Cornice Ring strictly clear below slab bottom (0.025m) and proud of walls (0.03m)
	var corn_y: float = total_h - 0.285
	var corn_h: float = 0.16
	for sgn_z: float in [-1.0, 1.0]:
		_add_vis_box(deck_root, mats, "%s_CorniceZ_%d" % [bname, int(sgn_z)], Vector3(0.0, corn_y, sgn_z * (D * 0.5 + 0.105)), Vector3(W + 0.36, corn_h, 0.15), "timber_beam_dark", 2.4)
	for sgn_x: float in [-1.0, 1.0]:
		_add_vis_box(deck_root, mats, "%s_CorniceX_%d" % [bname, int(sgn_x)], Vector3(sgn_x * (W * 0.5 + 0.105), corn_y, 0.0), Vector3(0.15, corn_h, D + 0.06), "timber_beam_dark", 2.4)

	# Subtle stone garden border inlay on deck (+0.03m proud of slab top -> 0 ZF2)
	_build_5face_rug(deck_root, mats, bname + "_GardenTurf", Vector3(0.0, total_h, 0.0), Vector2(maxf(4.0, W - 3.4), maxf(3.6, D - 3.4)), 0.0, Color(0.62, 0.86, 0.52), "grass_terrace_wheat")

	# 2. Split Perimeter Parapet Balustrades (leaving clear openings for stair & sky-bridge landings!)
	var gaps_by_side: Dictionary = _parse_rooftop_openings(opening_rects, bld)
	var ph: float = clampf(parapet_h, 0.78, 1.25)
	var edge_x: float = W * 0.5 + 0.10
	var edge_z: float = D * 0.5 + 0.10
	var sides_cfg: Array = [
		["north", -edge_x + 0.16, edge_x - 0.16, -edge_z, true],
		["south", -edge_x + 0.16, edge_x - 0.16,  edge_z, true],
		["west",  -edge_z + 0.16, edge_z - 0.16, -edge_x, false],
		["east",  -edge_z + 0.16, edge_z - 0.16,  edge_x, false],
	]

	for sc_v: Variant in sides_cfg:
		var sc: Array = sc_v as Array
		var sk: String = str(sc[0])
		var s0_base: float = float(sc[1])
		var s1_base: float = float(sc[2])
		var perp: float = float(sc[3])
		var along_x: bool = bool(sc[4])
		var side_gaps: Array[Vector2] = []
		for g_v: Variant in (gaps_by_side.get(sk, []) as Array):
			side_gaps.append(g_v as Vector2)
		var segs: Array[Vector2] = _subtract_spans(s0_base, s1_base, side_gaps)
		for si: int in range(segs.size()):
			var seg: Vector2 = segs[si]
			var seg_len: float = seg.y - seg.x
			var seg_mid: float = (seg.x + seg.y) * 0.5
			var ctr_fn: Callable = func(dy: float) -> Vector3:
				return Vector3(seg_mid, total_h + dy, perp) if along_x else Vector3(perp, total_h + dy, seg_mid)
			var sz_fn: Callable = func(sl: float, h: float, th: float) -> Vector3:
				return Vector3(sl, h, th) if along_x else Vector3(th, h, sl)

			# Low stone curb + timber top rail + vertical balusters
			_add_vis_box(deck_root, mats, "%s_RailBase_%s_%d" % [bname, sk, si], ctr_fn.call(0.14) as Vector3, sz_fn.call(seg_len, 0.28, 0.20) as Vector3, "curb_stone", 2.0)
			_add_vis_box(deck_root, mats, "%s_Handrail_%s_%d" % [bname, sk, si], ctr_fn.call(ph - 0.05) as Vector3, sz_fn.call(seg_len, 0.10, 0.22) as Vector3, "wood_oak_furniture", 2.0)
			var n_posts: int = maxi(2, int(round(seg_len / 1.15)) + 1)
			var post_h: float = ph - 0.38
			for pi: int in range(n_posts):
				var ps: float = lerpf(seg.x + 0.10, seg.y - 0.10, float(pi) / float(maxi(1, n_posts - 1)))
				var ppos: Vector3 = Vector3(ps, total_h + 0.28 + post_h * 0.5, perp) if along_x else Vector3(perp, total_h + 0.28 + post_h * 0.5, ps)
				_add_vis_box(deck_root, mats, "%s_RailPost_%s_%d_%d" % [bname, sk, si, pi], ppos, Vector3(0.12, post_h, 0.12), "timber_beam_dark", 1.2)
			var r_cs: CollisionShape3D = _add_col_shape(
				rail_body, "%s_RailCol_%s_%d" % [bname, sk, si],
				ctr_fn.call(ph * 0.55) as Vector3,
				sz_fn.call(seg_len, ph + 0.12, 0.24) as Vector3
			)
			if r_cs != null:
				r_cs.set_meta(tag_meta, true)

	# 3. 4 Corner Stone Bollard Posts + Warm Lanterns (skipping any corner inside an opening gap)
	var corners: Array = [
		["NW", -edge_x, -edge_z, "north", "west"],
		["NE",  edge_x, -edge_z, "north", "east"],
		["SW", -edge_x,  edge_z, "south", "west"],
		["SE",  edge_x,  edge_z, "south", "east"],
	]
	for c_v: Variant in corners:
		var ca: Array = c_v as Array
		var ctag: String = str(ca[0])
		var cx: float = float(ca[1])
		var cz: float = float(ca[2])
		var blocked_corner: bool = false
		for g_v: Variant in (gaps_by_side.get(str(ca[3]), []) as Array):
			var g: Vector2 = g_v as Vector2
			if cx >= g.x - 0.35 and cx <= g.y + 0.35:
				blocked_corner = true
		for g_v: Variant in (gaps_by_side.get(str(ca[4]), []) as Array):
			var g: Vector2 = g_v as Vector2
			if cz >= g.x - 0.35 and cz <= g.y + 0.35:
				blocked_corner = true
		if blocked_corner:
			continue
		_add_vis_box(deck_root, mats, "%s_CornerPost_%s" % [bname, ctag], Vector3(cx, total_h + (ph + 0.26) * 0.5, cz), Vector3(0.30, ph + 0.26, 0.30), "curb_stone", 1.6)
		var l_node: Node3D = R27Props3D.add_3d_lantern(deck_root, mats, "%s_CornerLantern_%s" % [bname, ctag], Vector3(cx, total_h + ph + 0.26, cz), 0.34, 0.42, 1.55, false)
		if l_node != null:
			mats.mark_no_batch(l_node)
		var c_cs: CollisionShape3D = _add_cyl_col_shape(solid_body, "%s_CornerPostCol_%s" % [bname, ctag], Vector3(cx, total_h + (ph + 0.26) * 0.5, cz), 0.20, ph + 0.26)
		if c_cs != null:
			c_cs.set_meta(tag_meta, true)

	# 4. Corner Chimney (if enabled on rooftop building, grounded cleanly on NW parapet corner)
	if bool(bld.get("has_chimney", false)):
		var ch_x: float = -W * 0.5 + 0.72
		var ch_z: float = -D * 0.5 + 0.72
		var ch_h: float = 2.15
		_add_vis_box(deck_root, mats, bname + "_RooftopChimney", Vector3(ch_x, total_h + ch_h * 0.5, ch_z), Vector3(0.92, ch_h, 0.92), "hearth_brick_stone", 2.2)
		_add_vis_box(deck_root, mats, bname + "_RooftopChimneyCap", Vector3(ch_x, total_h + ch_h + 0.11, ch_z), Vector3(1.12, 0.22, 1.12), plinth_tex, 2.0)
		var ch_cs: CollisionShape3D = _add_col_shape(solid_body, bname + "_RooftopChimney_Col", Vector3(ch_x, total_h + ch_h * 0.5, ch_z), Vector3(0.98, ch_h + 0.20, 0.98))
		if ch_cs != null:
			ch_cs.set_meta(tag_meta, true)

	return deck_root


static func add_rooftop_planter(
	bld: Dictionary,
	mats: R30Materials,
	pname: String,
	local_base: Vector3,
	size_xz: Vector2 = Vector2(1.6, 0.7),
	yaw_deg: float = 0.0,
	bloom_tint: Color = Color(0.95, 0.56, 0.62)
) -> Node3D:
	var rooftop_grp: Node3D = bld.get("rooftop_grp", null) as Node3D
	if rooftop_grp == null:
		return null
	var solid_body: StaticBody3D = bld.get("solid_body", null) as StaticBody3D
	var total_h: float = float(bld.get("total_h", 8.8))
	var base: Vector3 = Vector3(local_base.x, total_h if absf(local_base.y) < 0.5 else local_base.y, local_base.z)

	var g: Node3D = Node3D.new()
	g.name = pname
	g.position = base
	g.rotation_degrees.y = yaw_deg
	rooftop_grp.add_child(g)
	mats.mark_no_batch(g)

	var pw: float = maxf(0.6, size_xz.x)
	var pd: float = maxf(0.45, size_xz.y)
	_add_vis_box(g, mats, "PlanterBox", Vector3(0.0, 0.24, 0.0), Vector3(pw, 0.48, pd), "wood_oak_furniture", 1.4)
	_add_vis_box(g, mats, "PlanterSoil", Vector3(0.0, 0.51, 0.0), Vector3(pw - 0.14, 0.06, pd - 0.14), "stone_foundation", 1.0, Color(0.36, 0.26, 0.18))
	_add_vis_box(g, mats, "PlanterFoliage", Vector3(0.0, 0.68, 0.0), Vector3(pw - 0.18, 0.26, pd - 0.18), "grass_terrace_wheat", 0.9, Color(0.56, 0.88, 0.44))
	_add_vis_box(g, mats, "PlanterBlooms", Vector3(0.0, 0.87, 0.0), Vector3(pw * 0.72, 0.12, pd * 0.62), "awning_red_cream", 0.7, bloom_tint)

	var r_col: float = maxf(pw, pd) * 0.50
	if pw > pd * 1.45:
		_add_col_shape(solid_body, pname + "_Col", base + Vector3(0.0, 0.47, 0.0), Vector3(pw + 0.06, 0.94, pd + 0.06), Vector3(0.0, yaw_deg, 0.0))
	else:
		_add_cyl_col_shape(solid_body, pname + "_Col", base + Vector3(0.0, 0.47, 0.0), r_col, 0.94)
	return g


static func add_rooftop_pergola(
	bld: Dictionary,
	mats: R30Materials,
	pname: String,
	local_base: Vector3,
	size_xz: Vector2 = Vector2(4.2, 3.2),
	height_m: float = 2.75,
	yaw_deg: float = 0.0
) -> Node3D:
	var rooftop_grp: Node3D = bld.get("rooftop_grp", null) as Node3D
	if rooftop_grp == null:
		return null
	var solid_body: StaticBody3D = bld.get("solid_body", null) as StaticBody3D
	var total_h: float = float(bld.get("total_h", 8.8))
	var base: Vector3 = Vector3(local_base.x, total_h if absf(local_base.y) < 0.5 else local_base.y, local_base.z)

	var g: Node3D = Node3D.new()
	g.name = pname
	g.position = base
	g.rotation_degrees.y = yaw_deg
	rooftop_grp.add_child(g)
	mats.mark_no_batch(g)

	var pw: float = maxf(2.4, size_xz.x)
	var pd: float = maxf(2.2, size_xz.y)
	var ph: float = maxf(2.45, height_m)
	var px_off: float = pw * 0.5 - 0.14
	var pz_off: float = pd * 0.5 - 0.14
	var by: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))

	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var lpos: Vector3 = Vector3(sx * px_off, ph * 0.5, sz * pz_off)
			_add_vis_box(g, mats, "PergolaPost_%d_%d" % [int(sx), int(sz)], lpos, Vector3(0.18, ph, 0.18), "timber_beam_dark", 1.8)
			_add_cyl_col_shape(solid_body, "%s_PostCol_%d_%d" % [pname, int(sx), int(sz)], base + by * lpos, 0.14, ph)

	for sz: float in [-1.0, 1.0]:
		_add_vis_box(g, mats, "PergolaBeamX_%d" % int(sz), Vector3(0.0, ph + 0.09, sz * pz_off), Vector3(pw + 0.36, 0.18, 0.22), "wood_oak_furniture", 2.2)
	var n_rafters: int = maxi(4, int(round(pw / 0.72)))
	for ri: int in range(n_rafters):
		var rx: float = lerpf(-pw * 0.46, pw * 0.46, float(ri) / float(maxi(1, n_rafters - 1)))
		_add_vis_box(g, mats, "PergolaRafter_%d" % ri, Vector3(rx, ph + 0.24, 0.0), Vector3(0.11, 0.12, pd + 0.42), "timber_beam_dark", 1.8)

	return g


static func add_rooftop_tea_table(
	bld: Dictionary,
	mats: R30Materials,
	tname: String,
	local_base: Vector3,
	yaw_deg: float = 0.0,
	cushion_tint: Color = Color(0.90, 0.64, 0.34)
) -> Node3D:
	var rooftop_grp: Node3D = bld.get("rooftop_grp", null) as Node3D
	if rooftop_grp == null:
		return null
	var solid_body: StaticBody3D = bld.get("solid_body", null) as StaticBody3D
	var total_h: float = float(bld.get("total_h", 8.8))
	var base: Vector3 = Vector3(local_base.x, total_h if absf(local_base.y) < 0.5 else local_base.y, local_base.z)

	var g: Node3D = Node3D.new()
	g.name = tname
	g.position = base
	g.rotation_degrees.y = yaw_deg
	rooftop_grp.add_child(g)
	mats.mark_no_batch(g)

	_add_vis_box(g, mats, "TableTop", Vector3(0.0, 0.75, 0.0), Vector3(1.18, 0.08, 1.18), "wood_oak_furniture", 1.6)
	_add_vis_box(g, mats, "TableBase", Vector3(0.0, 0.355, 0.0), Vector3(0.30, 0.71, 0.30), "timber_beam_dark", 1.4)
	_add_vis_box(g, mats, "TeaPot", Vector3(0.0, 0.87, 0.0), Vector3(0.22, 0.16, 0.22), "roof_slate_blue", 0.8, Color(0.96, 1.02, 1.10))
	_add_cyl_col_shape(solid_body, tname + "_TableCol", base + Vector3(0.0, 0.42, 0.0), 0.64, 0.84)

	var by: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	for sgn: float in [-1.0, 1.0]:
		var cp: Vector3 = Vector3(sgn * 0.94, 0.0, 0.0)
		_add_vis_box(g, mats, "Seat_%d" % int(sgn), cp + Vector3(0.0, 0.24, 0.0), Vector3(0.46, 0.48, 0.46), "wood_oak_furniture", 1.2)
		_add_vis_box(g, mats, "Cushion_%d" % int(sgn), cp + Vector3(0.0, 0.515, 0.0), Vector3(0.40, 0.07, 0.40), "rug_crimson_gold", 1.0, cushion_tint)
		_add_cyl_col_shape(solid_body, "%s_SeatCol_%d" % [tname, int(sgn)], base + by * (cp + Vector3(0.0, 0.29, 0.0)), 0.30, 0.58)

	return g


static func add_2f_balcony(
	bld: Dictionary,
	mats: R30Materials,
	side: String,
	floor_y: float,
	center_s: float,
	length_m: float,
	depth_m: float = 2.4,
	rail_open_spans: Array = []
) -> Node3D:
	var ext_decor_grp: Node3D = bld.get("ext_decor_grp", null) as Node3D
	if ext_decor_grp == null:
		return null
	var walk_body: StaticBody3D = bld.get("walk_body", null) as StaticBody3D
	var rail_body: StaticBody3D = bld.get("rail_body", null) as StaticBody3D
	var solid_body: StaticBody3D = bld.get("solid_body", null) as StaticBody3D

	var W: float = float(bld.get("width", 20.0))
	var D: float = float(bld.get("depth", 16.0))
	var plinth_y: float = float(bld.get("plinth_y", FLOOR_PLINTH_Y))
	var side_k: String = _normalize_wall_side(side)
	var out_yaw: float = _side_out_yaw_deg(side_k)
	var L: float = maxf(2.2, length_m)
	var dp: float = maxf(1.6, depth_m)

	var wall_face_dist: float = (D * 0.5) if (side_k == "south" or side_k == "north") else (W * 0.5)
	var out_dir: Vector3 = Basis(Vector3.UP, deg_to_rad(out_yaw)) * Vector3(0.0, 0.0, 1.0)
	var tang_dir: Vector3 = Basis(Vector3.UP, deg_to_rad(out_yaw)) * Vector3(1.0, 0.0, 0.0)
	var base_origin: Vector3 = out_dir * (wall_face_dist + 0.03 + dp * 0.5) + tang_dir * center_s + Vector3(0.0, floor_y, 0.0)

	var bal_root: Node3D = Node3D.new()
	bal_root.name = "ExtBalcony2F_" + side_k.capitalize()
	bal_root.position = base_origin
	bal_root.rotation_degrees.y = out_yaw
	ext_decor_grp.add_child(bal_root)
	mats.mark_no_batch(bal_root)

	# Walkable wood deck slab (top at floor_y, 0.03m clear of exterior wall face -> 0 ZF2)
	_add_vis_box(bal_root, mats, "BalconySlab", Vector3(0.0, -0.09, 0.0), Vector3(L, 0.18, dp), "wood_planks_oak", 2.4)
	var bal_xf: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(out_yaw)), base_origin)
	_add_col_shape(
		walk_body, "BalconySlab_%s_WalkCol" % side_k,
		bal_xf * Vector3(0.0, -0.09, -0.04),
		Vector3(L + 0.16, 0.18, dp + 0.12),
		Vector3(0.0, out_yaw, 0.0)
	)

	# Grounded Support Posts + Ledger Beams underneath (flush at ground_center.y -> 0 terrain seam ZF2!)
	var post_bot_y: float = -floor_y - plinth_y
	var post_shaft_bot: float = post_bot_y + 0.44
	var post_top_y: float = -0.18
	var post_h: float = maxf(0.4, post_top_y - post_shaft_bot)
	var full_col_h: float = maxf(0.4, post_top_y - post_bot_y)
	for sgn: float in [-1.0, 1.0]:
		var px: float = sgn * (L * 0.5 - 0.18)
		var pz: float = dp * 0.5 - 0.18
		_add_vis_box(bal_root, mats, "BalconyPost_%d" % int(sgn), Vector3(px, (post_shaft_bot + post_top_y) * 0.5, pz), Vector3(0.24, post_h, 0.24), "timber_beam_dark", 2.0)
		_add_vis_box(bal_root, mats, "BalconyPostPlinth_%d" % int(sgn), Vector3(px, post_bot_y + 0.22, pz), Vector3(0.34, 0.44, 0.34), "stone_foundation", 1.6)
		_add_col_shape(solid_body, "BalconyPost_%s_Col_%d" % [side_k, int(sgn)], bal_xf * Vector3(px, (post_bot_y + post_top_y) * 0.5, pz), Vector3(0.28, full_col_h, 0.28), Vector3(0.0, out_yaw, 0.0))
		var lz0: float = -dp * 0.5 + 0.06
		var lz1: float = pz - 0.125
		if lz1 - lz0 > 0.12:
			_add_vis_box(bal_root, mats, "BalconyLedgerZ_%d" % int(sgn), Vector3(px, -0.26, (lz0 + lz1) * 0.5), Vector3(0.18, 0.16, lz1 - lz0), "timber_beam_dark", 2.0)
	var lx_span: float = maxf(0.4, L - 0.62)
	_add_vis_box(bal_root, mats, "BalconyLedgerX", Vector3(0.0, -0.26, dp * 0.5 - 0.18), Vector3(lx_span, 0.16, 0.18), "timber_beam_dark", 2.0)

	# Perimeter Guardrails (outer +Z face, -X side, +X side), skipping rail_open_spans
	var rh: float = 0.96
	var outer_gaps: Array[Vector2] = []
	var left_gaps: Array[Vector2] = []
	var right_gaps: Array[Vector2] = []
	for op_v: Variant in rail_open_spans:
		if op_v is Dictionary:
			var od: Dictionary = op_v as Dictionary
			var edge: String = str(od.get("edge", "front")).to_lower()
			var gs: Vector2 = Vector2(float(od.get("s0", -1.2)), float(od.get("s1", 1.2)))
			if edge == "left" or edge == "west":
				left_gaps.append(gs)
			elif edge == "right" or edge == "east":
				right_gaps.append(gs)
			else:
				outer_gaps.append(gs)
		elif op_v is Vector2:
			outer_gaps.append(op_v as Vector2)

	var emit_bal_rail: Callable = func(tag: String, p0: Vector3, p1: Vector3) -> void:
		var delta: Vector3 = p1 - p0
		var rlen: float = Vector2(delta.x, delta.z).length()
		if rlen < 0.22:
			return
		var mid: Vector3 = (p0 + p1) * 0.5
		var ryaw: float = rad_to_deg(atan2(delta.x, delta.z))
		_add_vis_box(bal_root, mats, "BalconyHandrail_" + tag, mid + Vector3(0.0, rh - 0.05, 0.0), Vector3(0.14, 0.10, rlen), "wood_oak_furniture", 1.8, Color.WHITE, ryaw)
		_add_vis_box(bal_root, mats, "BalconyShoeRail_" + tag, mid + Vector3(0.0, 0.06, 0.0), Vector3(0.12, 0.12, rlen), "timber_beam_dark", 1.8, Color.WHITE, ryaw)
		var np: int = maxi(2, int(round(rlen / 1.05)) + 1)
		var is_side_front_corner: bool = (not tag.begins_with("Front")) and p1.z >= dp * 0.5 - 0.25
		var p_post_end: Vector3 = (p1 - delta.normalized() * 0.18) if (is_side_front_corner and rlen > 0.42) else p1
		for pi: int in range(np):
			if is_side_front_corner and rlen <= 0.42 and pi == np - 1:
				continue
			var pt: Vector3 = p0.lerp(p_post_end, float(pi) / float(maxi(1, np - 1)))
			_add_vis_box(bal_root, mats, "BalconyRailPost_%s_%d" % [tag, pi], pt + Vector3(0.0, (rh - 0.14) * 0.5 + 0.10, 0.0), Vector3(0.10, rh - 0.20, 0.10), "timber_beam_dark", 1.2, Color.WHITE, ryaw)
		_add_col_shape(
			rail_body, "BalconyRail_%s_%s_Col" % [side_k, tag],
			bal_xf * (mid + Vector3(0.0, rh * 0.55, 0.0)),
			Vector3(0.20, rh + 0.12, rlen),
			Vector3(0.0, out_yaw + ryaw, 0.0)
		)

	var f_segs: Array[Vector2] = _subtract_spans(-L * 0.5 + 0.08, L * 0.5 - 0.08, outer_gaps)
	for i: int in range(f_segs.size()):
		var sg: Vector2 = f_segs[i]
		emit_bal_rail.call("Front_%d" % i, Vector3(sg.x, 0.0, dp * 0.5 - 0.08), Vector3(sg.y, 0.0, dp * 0.5 - 0.08))
	var l_segs: Array[Vector2] = _subtract_spans(-dp * 0.5 + 0.06, dp * 0.5 - 0.16, left_gaps)
	for i: int in range(l_segs.size()):
		var sg: Vector2 = l_segs[i]
		emit_bal_rail.call("Left_%d" % i, Vector3(-L * 0.5 + 0.08, 0.0, sg.x), Vector3(-L * 0.5 + 0.08, 0.0, sg.y))
	var r_segs: Array[Vector2] = _subtract_spans(-dp * 0.5 + 0.06, dp * 0.5 - 0.16, right_gaps)
	for i: int in range(r_segs.size()):
		var sg: Vector2 = r_segs[i]
		emit_bal_rail.call("Right_%d" % i, Vector3(L * 0.5 - 0.08, 0.0, sg.x), Vector3(L * 0.5 - 0.08, 0.0, sg.y))

	return bal_root


static func add_2f_balcony_and_door(
	bld: Dictionary,
	mats: R30Materials,
	side: String,
	floor_y: float,
	center_s: float,
	length_m: float,
	depth_m: float = 2.4,
	_door_style: String = "tavern",
	rail_open_spans: Array = []
) -> Node3D:
	return add_2f_balcony(bld, mats, side, floor_y, center_s, length_m, depth_m, rail_open_spans)


static func add_exterior_staircase(
	bld: Dictionary,
	mats: R30Materials,
	sname: String,
	bot_local: Vector3,
	top_local: Vector3,
	width_m: float = 2.0,
	steps: int = 12,
	step_tex: String = "stone_foundation",
	cheek_tex: String = "timber_beam_dark"
) -> void:
	var ext_decor_grp: Node3D = bld.get("ext_decor_grp", null) as Node3D
	if ext_decor_grp == null:
		return
	var eff_w: float = maxf(1.8, width_m)
	var n_steps: int = maxi(8, steps)

	var stair_root: Node3D = Node3D.new()
	stair_root.name = sname
	ext_decor_grp.add_child(stair_root)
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
		_append_box_uv(st_steps, Vector3(0.0, step_top_local - tread_h * 0.5, -t_mid * run), Vector3(eff_w, tread_h, step_run + 0.04), 1.8)
		var base_h: float = maxf(0.18, step_top_local - tread_h) if bot_local.y <= 0.6 else maxf(0.16, step_rise * 1.45)
		var base_cy: float = (base_h * 0.5) if bot_local.y <= 0.6 else (step_top_local - tread_h - base_h * 0.5)
		_append_box_uv(st_base, Vector3(0.0, base_cy, -t_mid * run), Vector3(eff_w - 0.08, base_h, step_run), 2.0)

	var mi_treads: MeshInstance3D = _commit_st_mesh(stair_root, mats, "Treads", st_steps, step_tex, Color.WHITE)
	mi_treads.position = bot_local
	mi_treads.rotation.y = yaw_rad

	var mi_base: MeshInstance3D = _commit_st_mesh(stair_root, mats, "Underbody", st_base, cheek_tex, Color(0.95, 0.92, 0.88))
	mi_base.position = bot_local
	mi_base.rotation.y = yaw_rad

	var ramp_thick: float = 0.28
	var ramp_n: Vector3 = Vector3(0.0, cos(pitch), sin(pitch))
	var ramp_body: StaticBody3D = _make_body(stair_root, "RampCol", LAYER_WALKABLE, mats)
	ramp_body.position = bot_local
	ramp_body.rotation.y = yaw_rad
	var r_cs: CollisionShape3D = CollisionShape3D.new()
	r_cs.name = "Shape"
	var r_bx: BoxShape3D = BoxShape3D.new()
	r_bx.size = Vector3(eff_w, ramp_thick, slope_len + 0.24)
	r_cs.shape = r_bx
	r_cs.position = Vector3(0.0, rise * 0.5, -run * 0.5) - ramp_n * (ramp_thick * 0.5 - 0.03)
	r_cs.rotation.x = pitch
	ramp_body.add_child(r_cs)

	var rail_body: StaticBody3D = _make_body(stair_root, "StairRailsCol", LAYER_GUARDRAIL, mats)
	for sgn: float in [-1.0, 1.0]:
		var sx: float = sgn * (eff_w * 0.5 + 0.08)
		var stringer_len: float = maxf(0.4, slope_len - 0.18) if bot_local.y <= 0.6 else (slope_len + 0.14)
		var stringer_y: float = (rise * 0.5 + 0.16) if bot_local.y <= 0.6 else (rise * 0.5 - 0.06)
		var stringer_h: float = 0.18 if bot_local.y <= 0.6 else 0.24
		var stringer_mi: MeshInstance3D = MeshInstance3D.new()
		stringer_mi.name = "StairRailStringer_%d" % int(sgn)
		stringer_mi.mesh = mats.make_box_mesh(Vector3(0.17, stringer_h, stringer_len), cheek_tex, 2.0, Color.WHITE)
		stringer_mi.transform = Transform3D(stair_basis, bot_local + Basis(Vector3.UP, yaw_rad) * Vector3(sx, stringer_y, -run * 0.5))
		stringer_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		stair_root.add_child(stringer_mi)
		mats.mark_no_batch(stringer_mi)

		var rail_mi: MeshInstance3D = MeshInstance3D.new()
		rail_mi.name = "Handrail_%d" % int(sgn)
		rail_mi.mesh = mats.make_box_mesh(Vector3(0.16, 0.12, slope_len + 0.18), cheek_tex, 2.0, Color.WHITE)
		rail_mi.transform = Transform3D(stair_basis, bot_local + Basis(Vector3.UP, yaw_rad) * Vector3(sx, rise * 0.5 + 0.94, -run * 0.5))
		rail_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		stair_root.add_child(rail_mi)
		mats.mark_no_batch(rail_mi)

		for pi: int in range(4):
			var pt: float = float(pi) / 3.0
			var p_pos: Vector3 = bot_local + Basis(Vector3.UP, yaw_rad) * Vector3(sx, pt * rise + 0.46, -pt * run)
			_add_vis_box(stair_root, mats, "GuardrailPost_%d_%d" % [int(sgn), pi], p_pos, Vector3(0.10, 0.92, 0.10), cheek_tex, 1.4, Color.WHITE, yaw_deg)

		var g_cs: CollisionShape3D = CollisionShape3D.new()
		g_cs.name = "RailCol_%d" % int(sgn)
		var g_bx: BoxShape3D = BoxShape3D.new()
		g_bx.size = Vector3(0.16, 1.50, slope_len + 0.36)
		g_cs.shape = g_bx
		g_cs.transform = Transform3D(stair_basis, bot_local + Basis(Vector3.UP, yaw_rad) * Vector3(sx, rise * 0.5 + 0.44, -run * 0.5))
		rail_body.add_child(g_cs)

	var stairs_meta: Array = bld.get("stairs_meta", []) as Array
	stairs_meta.append({
		"name": sname,
		"is_exterior": true,
		"from_floor": -99,
		"to_floor": -99,
		"bot_local": bot_local,
		"top_local": top_local,
		"width": eff_w,
	})


# ---------------------------------------------------------------------------
# 3. INTERIOR STAIRCASE, SMOOTH CYLINDER COLLIDER, PROPS & DECOR HELPERS
# ---------------------------------------------------------------------------
static func _get_floor_parent(bld: Dictionary, floor_idx: int) -> Node3D:
	var fgroups: Dictionary = bld.get("floor_groups", {}) as Dictionary
	if fgroups.has(floor_idx):
		return fgroups[floor_idx] as Node3D
	if floor_idx >= 2 and bool(bld.get("has_rooftop_garden", false)):
		var rtg: Node3D = bld.get("rooftop_grp", null) as Node3D
		if rtg != null:
			return rtg
	if fgroups.has(0):
		return fgroups[0] as Node3D
	return bld.get("root", bld.get("pocket_root", null)) as Node3D


static func _get_interior_col_body(bld: Dictionary, col_layer: int) -> StaticBody3D:
	if col_layer == LAYER_WALKABLE:
		return bld["walk_body"] as StaticBody3D
	if col_layer == LAYER_GUARDRAIL:
		return bld["rail_body"] as StaticBody3D
	return bld["solid_body"] as StaticBody3D


static func add_cyl_furniture_col(
	bld: Dictionary,
	cname: String,
	local_center: Vector3,
	radius: float,
	height: float,
	col_layer: int = LAYER_SOLID
) -> void:
	var body: StaticBody3D = _get_interior_col_body(bld, col_layer)
	_add_cyl_col_shape(body, cname, local_center, radius, height)


static func _get_ceiling_y_at(bld: Dictionary, lx: float, lz: float) -> float:
	var total_h: float = float(bld.get("total_h", 8.8))
	if bool(bld.get("has_rooftop_garden", false)):
		return total_h - 0.18
	var W: float = float(bld.get("width", 20.0))
	var D: float = float(bld.get("depth", 16.0))
	var ridge_h: float = float(bld.get("ceiling_ridge_h", 1.50))
	var ridge_along_x: bool = W >= D
	var span_half: float = (D * 0.5 + 0.12) if ridge_along_x else (W * 0.5 + 0.12)
	var coord: float = absf(lz) if ridge_along_x else absf(lx)
	var t: float = clampf(1.0 - coord / maxf(1.0, span_half), 0.0, 1.0)
	return total_h + ridge_h * t


static func add_interior_staircase(
	bld: Dictionary,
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
	var parent_fg: Node3D = _get_floor_parent(bld, from_floor)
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

	var mi_treads: MeshInstance3D = _commit_st_mesh(stair_root, mats, "Treads", st_steps, step_tex, Color.WHITE)
	mi_treads.position = bot_local
	mi_treads.rotation.y = yaw_rad

	var mi_base: MeshInstance3D = _commit_st_mesh(stair_root, mats, "Underbody", st_base, cheek_tex, Color(0.95, 0.92, 0.88))
	mi_base.position = bot_local
	mi_base.rotation.y = yaw_rad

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

	var rail_body: StaticBody3D = _make_body(stair_root, "StairRailsCol", LAYER_GUARDRAIL, mats)
	for sgn: float in [-1.0, 1.0]:
		var sx: float = sgn * (eff_w * 0.5 + 0.08)
		var stringer_mi: MeshInstance3D = MeshInstance3D.new()
		stringer_mi.name = "StairRailStringer_%d" % int(sgn)
		stringer_mi.mesh = mats.make_box_mesh(Vector3(0.17, 0.22, slope_len + 0.12), cheek_tex, 2.0, Color.WHITE)
		stringer_mi.transform = Transform3D(stair_basis, bot_local + Basis(Vector3.UP, yaw_rad) * Vector3(sx, rise * 0.5 - 0.06, -run * 0.5))
		stringer_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		stair_root.add_child(stringer_mi)
		mats.mark_no_batch(stringer_mi)

		var rail_mi: MeshInstance3D = MeshInstance3D.new()
		rail_mi.name = "Handrail_%d" % int(sgn)
		rail_mi.mesh = mats.make_box_mesh(Vector3(0.16, 0.11, slope_len + 0.18), cheek_tex, 2.0, Color.WHITE)
		rail_mi.transform = Transform3D(stair_basis, bot_local + Basis(Vector3.UP, yaw_rad) * Vector3(sx, rise * 0.5 + 0.94, -run * 0.5))
		rail_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		stair_root.add_child(rail_mi)
		mats.mark_no_batch(rail_mi)

		for pi: int in range(4):
			var pt: float = float(pi) / 3.0
			var p_pos: Vector3 = bot_local + Basis(Vector3.UP, yaw_rad) * Vector3(sx, pt * rise + 0.46, -pt * run)
			_add_vis_box(stair_root, mats, "GuardrailPost_%d_%d" % [int(sgn), pi], p_pos, Vector3(0.10, 0.92, 0.10), cheek_tex, 1.4, Color.WHITE, yaw_deg)

		var g_cs: CollisionShape3D = CollisionShape3D.new()
		g_cs.name = "RailCol_%d" % int(sgn)
		var g_bx: BoxShape3D = BoxShape3D.new()
		g_bx.size = Vector3(0.16, 1.50, slope_len + 0.36)
		g_cs.shape = g_bx
		g_cs.transform = Transform3D(stair_basis, bot_local + Basis(Vector3.UP, yaw_rad) * Vector3(sx, rise * 0.5 + 0.44, -run * 0.5))
		rail_body.add_child(g_cs)

	var stairs_meta: Array = bld.get("stairs_meta", []) as Array
	stairs_meta.append({
		"name": sname,
		"is_exterior": false,
		"from_floor": from_floor,
		"to_floor": to_floor,
		"bot_local": bot_local,
		"top_local": top_local,
		"width": eff_w,
	})


static func add_ceiling_chandelier(
	bld: Dictionary,
	mats: R30Materials,
	cname: String,
	local_pos: Vector3,
	drop_h: float,
	radius: float,
	light_energy: float = 2.4,
	light_range: float = 16.0
) -> void:
	var ceiling_grp: Node3D = bld.get("roof_ceiling_grp", bld.get("ceiling_grp", null)) as Node3D
	if ceiling_grp == null:
		return
	var wall_top_y: float = float(bld.get("total_h", 8.8))
	var deck_y: float = _get_ceiling_y_at(bld, local_pos.x, local_pos.z)

	var anchor_y: float = local_pos.y
	var eff_drop: float = maxf(0.65, drop_h)
	if local_pos.y < wall_top_y - 0.65:
		anchor_y = deck_y + 0.02
		eff_drop = maxf(0.80, anchor_y - local_pos.y)
	else:
		anchor_y = minf(local_pos.y, deck_y)
		if deck_y - 0.085 > anchor_y:
			var stem_bot: float = anchor_y - 0.04
			var stem_top: float = deck_y - 0.075
			var stem_h: float = stem_top - stem_bot
			_add_vis_box(
				ceiling_grp, mats, cname + "_CeilingStem",
				Vector3(local_pos.x, (stem_bot + stem_top) * 0.5, local_pos.z),
				Vector3(0.15, stem_h, 0.15), "curb_stone", 1.0, Color(0.28, 0.30, 0.35)
			)

	_add_vis_box(
		ceiling_grp, mats, cname + "_CeilingRosette",
		Vector3(local_pos.x, deck_y - 0.03, local_pos.z),
		Vector3(0.36, 0.14, 0.36), "curb_stone", 1.0, Color(0.28, 0.30, 0.35)
	)

	var ch: Node3D = R27Props3D.add_3d_wrought_chandelier(
		ceiling_grp, mats, cname, Vector3(local_pos.x, anchor_y, local_pos.z),
		eff_drop, maxf(0.65, radius), true, light_energy, light_range, false
	)
	if ch != null:
		mats.mark_no_batch(ch)
		var ol: OmniLight3D = ch.get_node_or_null("ChandelierLight") as OmniLight3D
		if ol != null:
			ol.visible = false
			(bld["all_lights"] as Array).append(ol)
			(bld["flicker_lights"] as Array).append({
				"light": ol,
				"base": light_energy,
				"phase": local_pos.x * 0.6 + local_pos.z * 0.8,
			})


static func add_floor_prop_box(
	bld: Dictionary,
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
	var fg: Node3D = _get_floor_parent(bld, floor_idx)
	var mi: MeshInstance3D = _add_vis_box(
		fg, mats, pname, local_center, size, tex_key, tile_m, tint, yaw_deg, false, false, emissive
	)
	if add_col:
		var body: StaticBody3D = _get_interior_col_body(bld, col_layer)
		_add_col_shape(body, pname + "_Col", local_center, size, Vector3(0.0, yaw_deg, 0.0))
	return mi


static func add_floor_rug(
	bld: Dictionary,
	mats: R30Materials,
	floor_idx: int,
	rname: String,
	local_pos: Vector3,
	size_xz: Vector2,
	yaw_deg: float,
	tint: Color
) -> void:
	var fg: Node3D = _get_floor_parent(bld, floor_idx)
	_build_5face_rug(fg, mats, rname, local_pos, size_xz, yaw_deg, tint)


static func get_wall_parent(bld: Dictionary, wall_side: String, floor_idx: int = 0) -> Node3D:
	var side_k: String = _normalize_wall_side(wall_side)
	var by_fl: Variant = bld.get("wall_groups_by_floor", null)
	if by_fl is Dictionary:
		var fld: Dictionary = by_fl as Dictionary
		if fld.has(floor_idx) and fld[floor_idx] is Dictionary:
			var sd: Dictionary = fld[floor_idx] as Dictionary
			if sd.has(side_k):
				return sd[side_k] as Node3D
	var wgroups: Dictionary = bld.get("wall_groups", {}) as Dictionary
	return wgroups.get(side_k, _get_floor_parent(bld, floor_idx)) as Node3D


static func _infer_floor_idx_for_y(bld: Dictionary, local_y: float) -> int:
	var floors: Array = bld.get("floors", []) as Array
	var best_fi: int = 0
	for fv: Variant in floors:
		if fv is Dictionary:
			var fd: Dictionary = fv as Dictionary
			var fi: int = int(fd.get("idx", 0))
			var fy: float = float(fd.get("y_local", 0.0))
			if local_y >= fy - 0.15:
				best_fi = fi
	return best_fi


static func add_floor_wall_sconce(
	bld: Dictionary,
	mats: R30Materials,
	floor_idx: int,
	wall_side: String,
	sname: String,
	local_pos: Vector3,
	yaw_deg: float,
	energy: float = 1.9,
	range_m: float = 13.0
) -> void:
	var fg: Node3D = _get_floor_parent(bld, floor_idx)
	var vis_parent: Node3D = get_wall_parent(bld, wall_side, floor_idx)

	var g: Node3D = Node3D.new()
	g.name = sname
	g.position = local_pos
	g.rotation_degrees.y = yaw_deg
	vis_parent.add_child(g)
	mats.mark_no_batch(g)

	var iron: Color = Color(0.28, 0.30, 0.34)
	var brass: Color = Color(1.22, 0.96, 0.44)
	_add_vis_box(g, mats, "Backplate", Vector3(0.0, 0.0, 0.03), Vector3(0.16, 0.34, 0.05), "curb_stone", 0.8, iron)
	_add_vis_box(g, mats, "BracketArm", Vector3(0.0, 0.02, 0.14), Vector3(0.06, 0.06, 0.22), "curb_stone", 0.6, iron)
	_add_vis_box(g, mats, "Cup", Vector3(0.0, 0.06, 0.24), Vector3(0.14, 0.05, 0.14), "wood_oak_furniture", 0.6, brass)
	_add_vis_box(g, mats, "Candle", Vector3(0.0, 0.17, 0.24), Vector3(0.065, 0.18, 0.065), "plaster_timber_cream", 0.6, Color(1.06, 0.98, 0.84))
	_add_vis_box(g, mats, "Flame", Vector3(0.0, 0.30, 0.24), Vector3(0.06, 0.10, 0.06), "plaster_timber_cream", 0.6, Color(1.08, 0.86, 0.44), 45.0, false, false, 1.75, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)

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
	(bld["all_lights"] as Array).append(ol)
	(bld["flicker_lights"] as Array).append({
		"light": ol,
		"base": energy,
		"phase": local_pos.x * 0.8 + local_pos.z * 0.6,
	})


static func add_oak_table_set(
	bld: Dictionary,
	mats: R30Materials,
	floor_idx: int,
	tname: String,
	local_base: Vector3,
	size_xz: Vector2,
	yaw_deg: float = 0.0,
	with_benches: bool = true,
	with_mugs: bool = false
) -> void:
	var fg_parent: Node3D = _get_floor_parent(bld, floor_idx)
	var solid_body: StaticBody3D = bld["solid_body"] as StaticBody3D
	var fg: Node3D = Node3D.new()
	fg.name = tname
	fg.position = local_base
	fg.rotation_degrees.y = yaw_deg
	fg_parent.add_child(fg)
	mats.mark_no_batch(fg)

	var tw: float = maxf(0.80, size_xz.x)
	var td: float = maxf(0.80, size_xz.y)
	var basis_y: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))

	_add_vis_box(fg, mats, "TableTop", Vector3(0.0, 0.76, 0.0), Vector3(tw, 0.08, td), "wood_oak_furniture", 2.0)
	var lx: float = maxf(0.24, tw * 0.5 - 0.16)
	var lz: float = maxf(0.24, td * 0.5 - 0.16)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_add_vis_box(fg, mats, "Leg_%d_%d" % [int(sx), int(sz)], Vector3(sx * lx, 0.36, sz * lz), Vector3(0.11, 0.72, 0.11), "timber_beam_dark", 1.2)

	if absf(tw - td) <= 0.30 and tw <= 1.40:
		_add_cyl_col_shape(solid_body, tname + "_TableCol", local_base + basis_y * Vector3(0.0, 0.40, 0.0), maxf(tw, td) * 0.50, 0.80)
	else:
		_add_col_shape(solid_body, tname + "_TableCol", local_base + basis_y * Vector3(0.0, 0.40, 0.0), Vector3(tw, 0.80, td), Vector3(0.0, yaw_deg, 0.0))

	if with_benches:
		var along_x: bool = tw >= td
		var blen: float = (tw * 0.90) if along_x else (td * 0.90)
		var b_off: float = (td * 0.5 + 0.36) if along_x else (tw * 0.5 + 0.36)
		for sgn: float in [-1.0, 1.0]:
			var bpos: Vector3 = Vector3(0.0, 0.0, sgn * b_off) if along_x else Vector3(sgn * b_off, 0.0, 0.0)
			var bsz: Vector3 = Vector3(blen, 0.08, 0.36) if along_x else Vector3(0.36, 0.08, blen)
			_add_vis_box(fg, mats, "BenchSeat_%d" % int(sgn), bpos + Vector3(0.0, 0.44, 0.0), bsz, "wood_oak_furniture", 2.0)
			var leg_span: float = maxf(0.20, blen * 0.5 - 0.14)
			for ls: float in [-1.0, 1.0]:
				var lpos: Vector3 = bpos + (Vector3(ls * leg_span, 0.20, 0.0) if along_x else Vector3(0.0, 0.20, ls * leg_span))
				var lsz: Vector3 = Vector3(0.10, 0.40, 0.28) if along_x else Vector3(0.28, 0.40, 0.10)
				_add_vis_box(fg, mats, "BenchLeg_%d_%d" % [int(sgn), int(ls)], lpos, lsz, "timber_beam_dark", 1.2)
			var bcol_sz: Vector3 = Vector3(blen, 0.48, 0.36) if along_x else Vector3(0.36, 0.48, blen)
			_add_col_shape(solid_body, "%s_BenchCol_%d" % [tname, int(sgn)], local_base + basis_y * (bpos + Vector3(0.0, 0.24, 0.0)), bcol_sz, Vector3(0.0, yaw_deg, 0.0))

	if with_mugs:
		var mugs: Node3D = R27Props3D.add_3d_beer_mugs(fg, mats, tname + "_Mugs", Vector3(tw * 0.18, 0.80, 0.0), 0.95, 15.0)
		if mugs != null:
			mats.mark_no_batch(mugs)
		var candle: Node3D = R27Props3D.add_3d_lantern(fg, mats, tname + "_Candle", Vector3(-tw * 0.22, 0.80, 0.0), 0.30, 0.38, 1.35, false)
		if candle != null:
			mats.mark_no_batch(candle)


static func _add_3d_bookshelf_books(
	parent: Node3D,
	mats: R30Materials,
	s_name: String,
	front_center: Vector3,
	width_m: float,
	height_m: float
) -> Node3D:
	var g: Node3D = Node3D.new()
	g.name = s_name
	g.position = front_center
	parent.add_child(g)
	mats.mark_no_batch(g)

	var book_tints: Array[Color] = [
		Color(0.84, 0.30, 0.26),
		Color(0.28, 0.54, 0.78),
		Color(0.36, 0.68, 0.40),
		Color(0.98, 0.78, 0.34),
		Color(0.68, 0.44, 0.30),
		Color(0.96, 0.90, 0.76),
	]
	var st_shelves: SurfaceTool = SurfaceTool.new()
	st_shelves.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_books: Array[SurfaceTool] = []
	for ti: int in range(book_tints.size()):
		var stb: SurfaceTool = SurfaceTool.new()
		stb.begin(Mesh.PRIMITIVE_TRIANGLES)
		st_books.append(stb)
	var st_has_verts: Array[bool] = [false, false, false, false, false, false]

	var n_rows: int = maxi(3, int(floor(height_m / 0.58)))
	var y_bot: float = -height_m * 0.44
	var y_top: float = height_m * 0.42
	for ri: int in range(n_rows):
		var ry: float = lerpf(y_bot, y_top, float(ri) / float(maxi(1, n_rows - 1)))
		# Shelf extends 0.035m proud in front (+0.19) and back (-0.07) of books -> 0.035m ZF2 clearance!
		_append_box_uv(st_shelves, Vector3(0.0, ry - 0.025, 0.06), Vector3(width_m, 0.05, 0.26), 1.5)
		var cursor_x: float = -width_m * 0.44
		var bi: int = 0
		while cursor_x < width_m * 0.40:
			var bw: float = 0.075 + float((bi + ri) % 3) * 0.025
			var bh: float = 0.26 + float((bi * 2 + ri) % 4) * 0.045
			# Strictly >= 0.030m spine depth difference (0.13 vs 0.19 -> 0.030m per face) -> 0 ZF2!
			var bd: float = 0.13 if ((bi + ri) % 2 == 0) else 0.19
			var tint_idx: int = (bi * 5 + ri * 3) % book_tints.size()
			_append_box_uv(st_books[tint_idx], Vector3(cursor_x + bw * 0.5, ry + bh * 0.5, 0.06), Vector3(bw, bh, bd), 0.8)
			st_has_verts[tint_idx] = true
			cursor_x += bw + (0.050 if ((bi + ri) % 5 == 0) else 0.026)
			bi += 1

	_commit_st_mesh(g, mats, "RowShelves", st_shelves, "wood_oak_furniture", Color(0.90, 0.78, 0.64))
	for ti: int in range(book_tints.size()):
		if st_has_verts[ti]:
			_commit_st_mesh(g, mats, "BooksBatch_%d" % ti, st_books[ti], "plaster_timber_cream", book_tints[ti])
	return g


static func add_bookshelf(
	bld: Dictionary,
	mats: R30Materials,
	floor_idx: int,
	sname: String,
	local_base: Vector3,
	width: float,
	height: float,
	yaw_deg: float = 0.0
) -> void:
	var fg_parent: Node3D = _get_floor_parent(bld, floor_idx)
	var solid_body: StaticBody3D = bld["solid_body"] as StaticBody3D
	var fg: Node3D = Node3D.new()
	fg.name = sname
	fg.position = local_base
	fg.rotation_degrees.y = yaw_deg
	fg_parent.add_child(fg)
	mats.mark_no_batch(fg)

	var depth: float = 0.52
	_add_vis_box(fg, mats, "CaseFrame", Vector3(0.0, height * 0.5, -0.06), Vector3(width, height, depth - 0.12), "wood_oak_furniture", 2.2)
	_add_vis_box(fg, mats, "Cornice", Vector3(0.0, height + 0.09, 0.0), Vector3(width + 0.12, 0.12, depth + 0.08), "timber_beam_dark", 2.0)
	_add_3d_bookshelf_books(fg, mats, "Books3D", Vector3(0.0, height * 0.5 - 0.10, depth * 0.5 - 0.12), maxf(0.6, width - 0.14), maxf(0.6, height - 0.56))
	var basis_y: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	_add_col_shape(solid_body, sname + "_Col", local_base + basis_y * Vector3(0.0, (height + 0.15) * 0.5, 0.0), Vector3(width + 0.08, height + 0.15, depth + 0.06), Vector3(0.0, yaw_deg, 0.0))


static func add_crate_stack(
	bld: Dictionary,
	mats: R30Materials,
	floor_idx: int,
	cname: String,
	local_base: Vector3,
	yaw_deg: float = 0.0,
	tex_key: String = "market_fruit_crates",
	crate_tint: Color = Color.WHITE
) -> void:
	var fg_parent: Node3D = _get_floor_parent(bld, floor_idx)
	var solid_body: StaticBody3D = bld["solid_body"] as StaticBody3D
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
		_add_vis_box(fg, mats, "Crate_%d" % i, pos, sz, str(ca[3]), 1.6, crate_tint, cy)
		_add_col_shape(solid_body, "%s_Col_%d" % [cname, i], local_base + basis_y * pos, sz, Vector3(0.0, yaw_deg + cy, 0.0))


static func add_bed(
	bld: Dictionary,
	mats: R30Materials,
	floor_idx: int,
	bname: String,
	local_base: Vector3,
	yaw_deg: float = 0.0,
	quilt_tint: Color = Color.WHITE
) -> void:
	var fg_parent: Node3D = _get_floor_parent(bld, floor_idx)
	var solid_body: StaticBody3D = bld["solid_body"] as StaticBody3D
	var fg: Node3D = Node3D.new()
	fg.name = bname
	fg.position = local_base
	fg.rotation_degrees.y = yaw_deg
	fg_parent.add_child(fg)
	mats.mark_no_batch(fg)

	_add_vis_box(fg, mats, "BedFrame", Vector3(0.0, 0.21, 0.06), Vector3(1.32, 0.42, 1.94), "wood_oak_furniture", 2.0)
	_add_vis_box(fg, mats, "Headboard", Vector3(0.0, 0.62, -0.97), Vector3(1.38, 1.24, 0.12), "timber_beam_dark", 2.0)
	_add_vis_box(fg, mats, "Quilt", Vector3(0.0, 0.49, 0.24), Vector3(1.24, 0.14, 1.50), "bed_quilt_plaid", 1.8, quilt_tint)
	_add_vis_box(fg, mats, "Pillow", Vector3(0.0, 0.50, -0.68), Vector3(0.96, 0.16, 0.34), "plaster_timber_cream", 1.0, Color(1.02, 1.00, 0.96))

	var basis_y: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	_add_col_shape(solid_body, bname + "_BaseCol", local_base + basis_y * Vector3(0.0, 0.30, 0.06), Vector3(1.32, 0.60, 1.94), Vector3(0.0, yaw_deg, 0.0))
	_add_col_shape(solid_body, bname + "_HeadCol", local_base + basis_y * Vector3(0.0, 0.62, -0.97), Vector3(1.38, 1.24, 0.14), Vector3(0.0, yaw_deg, 0.0))


static func add_counter(
	bld: Dictionary,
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
	var fg_parent: Node3D = _get_floor_parent(bld, floor_idx)
	var solid_body: StaticBody3D = bld["solid_body"] as StaticBody3D
	var fg: Node3D = Node3D.new()
	fg.name = cname
	fg.position = local_base
	fg.rotation_degrees.y = yaw_deg
	fg_parent.add_child(fg)
	mats.mark_no_batch(fg)

	var body_h: float = maxf(0.30, height - 0.09)
	_add_vis_box(fg, mats, "CounterBody", Vector3(0.0, body_h * 0.5, 0.0), Vector3(length, body_h, depth), "tavern_wood_wainscot", 2.5)
	_add_vis_box(fg, mats, "CounterTop", Vector3(0.0, body_h + 0.045, 0.0), Vector3(length + 0.14, 0.09, depth + 0.14), tex_key, 2.5)
	var basis_y: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	_add_col_shape(solid_body, cname + "_Col", local_base + basis_y * Vector3(0.0, height * 0.5, 0.0), Vector3(length + 0.14, height, depth + 0.14), Vector3(0.0, yaw_deg, 0.0))


static func add_barrel_cluster(
	bld: Dictionary,
	mats: R30Materials,
	floor_idx: int,
	cname: String,
	local_base: Vector3,
	count: int = 3,
	yaw_deg: float = 0.0
) -> void:
	var fg_parent: Node3D = _get_floor_parent(bld, floor_idx)
	var solid_body: StaticBody3D = bld["solid_body"] as StaticBody3D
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
		_add_vis_box(fg, mats, bn + "_Body", off + Vector3(0.0, 0.45, 0.0), Vector3(0.66, 0.90, 0.66), "wood_oak_furniture", 1.5, Color(0.92, 0.84, 0.74), float(i * 22))
		_add_vis_box(fg, mats, bn + "_HoopLo", off + Vector3(0.0, 0.22 + hoop_shift, 0.0), Vector3(0.73, 0.08, 0.73), "curb_stone", 1.0, Color(0.32, 0.34, 0.38), float(i * 22))
		_add_vis_box(fg, mats, bn + "_HoopHi", off + Vector3(0.0, 0.72 - hoop_shift, 0.0), Vector3(0.73, 0.08, 0.73), "curb_stone", 1.0, Color(0.32, 0.34, 0.38), float(i * 22))
		_add_cyl_col_shape(solid_body, "%s_Col_%d" % [cname, i], local_base + basis_y * (off + Vector3(0.0, 0.45, 0.0)), 0.39, 0.90)


static func add_hearth_fireplace(
	bld: Dictionary,
	mats: R30Materials,
	floor_idx: int,
	hname: String,
	local_base: Vector3,
	yaw_deg: float = 0.0,
	scale_f: float = 1.0,
	hood_top_y: float = -999.0
) -> OmniLight3D:
	var fg_parent: Node3D = _get_floor_parent(bld, floor_idx)
	var solid_body: StaticBody3D = bld["solid_body"] as StaticBody3D
	var fg: Node3D = Node3D.new()
	fg.name = hname
	fg.position = local_base
	fg.rotation_degrees.y = yaw_deg
	fg_parent.add_child(fg)
	mats.mark_no_batch(fg)

	var s: float = maxf(0.65, scale_f)
	var basis_y: Basis = Basis(Vector3.UP, deg_to_rad(yaw_deg))
	_add_vis_box(fg, mats, "Apron", Vector3(0.0, 0.07, 0.27 * s), Vector3(2.20 * s, 0.14, 1.60 * s), "stone_foundation", 2.5)
	var box_h: float = 2.10 * s - 0.14
	_add_vis_box(fg, mats, "BackWall", Vector3(0.0, 0.14 + box_h * 0.5, -0.335 * s), Vector3(2.10 * s, box_h, 0.39 * s), "hearth_brick_stone", 2.5)
	for sgn: float in [-1.0, 1.0]:
		_add_vis_box(fg, mats, "Pier_%d" % int(sgn), Vector3(sgn * 0.80 * s, 0.14 + box_h * 0.5, 0.30 * s), Vector3(0.50 * s, box_h, 0.88 * s), "hearth_brick_stone", 2.5)
	_add_vis_box(fg, mats, "Mantel", Vector3(0.0, 2.22 * s, 0.24 * s), Vector3(2.36 * s, 0.24 * s, 1.15 * s), "timber_beam_dark", 2.2)

	var target_top: float = hood_top_y if hood_top_y > local_base.y + 2.5 * s else (local_base.y + 4.10)
	var hood_h: float = maxf(1.00, (target_top - local_base.y) - 2.34 * s)
	_add_vis_box(fg, mats, "ChimneyHood", Vector3(0.0, 2.34 * s + hood_h * 0.5, -0.05 * s), Vector3(1.65 * s, hood_h, 0.85 * s), "hearth_brick_stone", 3.0)

	var hf: Node3D = R27Props3D.add_3d_hearth_fire(fg, mats, "HearthFire3D", Vector3(0.0, 0.14, 0.25 * s), s, 0.0)
	if hf != null:
		mats.mark_no_batch(hf)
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
	(bld["all_lights"] as Array).append(hl)
	(bld["flicker_lights"] as Array).append({"light": hl, "base": 3.2, "phase": local_base.x * 0.7 + local_base.z * 0.5})
	return hl


static func add_pennant_banner(
	bld_or_parent: Variant,
	mats: R30Materials,
	wall_side_or_name: String,
	bname_or_pos: Variant,
	pos_or_w: Variant = 0.78,
	w_or_h: Variant = 1.35,
	h_or_yaw: Variant = 0.0,
	yaw_or_style: Variant = "crimson_gold",
	color_style: String = "crimson_gold",
	_static_batch: bool = false
) -> Node3D:
	var parent_node: Node3D = null
	var b_name: String = ""
	var base_pos: Vector3 = Vector3.ZERO
	var width_m: float = 0.78
	var height_m: float = 1.35
	var yaw_deg: float = 0.0
	var style_s: String = color_style

	if bld_or_parent is Dictionary:
		var bld: Dictionary = bld_or_parent as Dictionary
		b_name = str(bname_or_pos)
		base_pos = pos_or_w as Vector3
		width_m = float(w_or_h)
		height_m = float(h_or_yaw)
		yaw_deg = float(yaw_or_style)
		style_s = color_style
		parent_node = get_wall_parent(bld, wall_side_or_name, _infer_floor_idx_for_y(bld, base_pos.y))
	else:
		parent_node = bld_or_parent as Node3D
		b_name = wall_side_or_name
		base_pos = bname_or_pos as Vector3
		width_m = float(pos_or_w)
		height_m = float(w_or_h)
		yaw_deg = float(h_or_yaw)
		style_s = str(yaw_or_style)

	return _build_pennant_banner_node(parent_node, mats, b_name, base_pos, width_m, height_m, yaw_deg, style_s)


static func _build_pennant_banner_node(
	parent: Node3D,
	mats: R30Materials,
	b_name: String,
	base_pos: Vector3,
	width_m: float,
	height_m: float,
	yaw_deg: float,
	color_style: String
) -> Node3D:
	var g: Node3D = Node3D.new()
	g.name = "Banner_" + b_name if not b_name.begins_with("Banner_") else b_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	mats.mark_no_batch(g)

	var tex_k: String = "awning_red_cream"
	var cloth_tint: Color = Color(1.02, 0.94, 0.88)
	var trim_tint: Color = Color(1.24, 1.00, 0.48)
	if color_style == "chapel_blue":
		tex_k = "awning_blue_cream"
		cloth_tint = Color(0.96, 1.02, 1.10)
	elif color_style == "teal_festival" or color_style == "teal_gold":
		tex_k = "awning_teal_gold"
		cloth_tint = Color(0.98, 1.00, 0.96)

	var bar_y: float = height_m - 0.05
	_add_vis_box(g, mats, "Banner_Crossbar", Vector3(0.0, bar_y, 0.0), Vector3(width_m + 0.12, 0.07, 0.07), "timber_beam_dark", 1.0)
	for sgn: float in [-1.0, 1.0]:
		_add_vis_box(g, mats, "Banner_Finial_%d" % int(sgn), Vector3(sgn * (width_m * 0.5 + 0.105), bar_y, 0.0), Vector3(0.09, 0.11, 0.11), "wood_oak_furniture", 0.6, trim_tint)

	var upper_h: float = height_m * 0.62
	var upper_top: float = bar_y - 0.035
	var upper_bot: float = upper_top - upper_h
	var tail_top: float = maxf(0.08, upper_bot - 0.04)
	_add_vis_box(g, mats, "Banner_ClothMain", Vector3(0.0, (upper_top + upper_bot) * 0.5, 0.0), Vector3(width_m, upper_h, 0.04), tex_k, 1.5, cloth_tint)
	_add_vis_box(g, mats, "Banner_ClothTail", Vector3(0.0, tail_top * 0.5, 0.0), Vector3(width_m * 0.62, tail_top, 0.04), tex_k, 1.5, cloth_tint)
	_add_vis_box(g, mats, "Banner_GoldBand", Vector3(0.0, (upper_bot + tail_top) * 0.5, 0.0), Vector3(width_m + 0.06, 0.09, 0.12), "wood_oak_furniture", 0.6, trim_tint)
	var crest: MeshInstance3D = _add_vis_box(g, mats, "Banner_CrestDiamond", Vector3(0.0, upper_bot + upper_h * 0.54, 0.0), Vector3(width_m * 0.25, width_m * 0.25, 0.12), "wood_oak_furniture", 0.5, trim_tint)
	crest.rotation_degrees.z = 45.0
	return g


static func add_weapon_shield_trophy(
	bld: Dictionary,
	mats: R30Materials,
	wall_side: String,
	wname: String,
	local_base: Vector3,
	width_m: float = 1.05,
	height_m: float = 1.22,
	yaw_deg: float = 0.0
) -> Node3D:
	var parent_grp: Node3D = get_wall_parent(bld, wall_side, _infer_floor_idx_for_y(bld, local_base.y))
	return add_wall_shield(parent_grp, mats, "Banner_" + wname, local_base, width_m, height_m, yaw_deg, false)


static func add_wall_shield(
	parent: Node3D,
	mats: R30Materials,
	w_name: String,
	base_pos: Vector3,
	width_m: float = 1.05,
	height_m: float = 1.22,
	yaw_deg: float = 0.0,
	_static_batch: bool = false
) -> Node3D:
	var g: Node3D = Node3D.new()
	g.name = w_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	mats.mark_no_batch(g)

	var cy: float = height_m * 0.5
	var steel: Color = Color(0.86, 0.90, 0.96)
	var brass: Color = Color(1.22, 0.98, 0.46)

	for sgn: float in [-1.0, 1.0]:
		var bz: float = -0.055 if sgn < 0.0 else -0.015
		var blade: MeshInstance3D = _add_vis_box(g, mats, "Banner_SwordBlade_%d" % int(sgn), Vector3(0.0, cy, bz), Vector3(0.09, height_m * 1.15, 0.036), "curb_stone", 0.8, steel)
		blade.rotation_degrees.z = sgn * 36.0
		var guard: MeshInstance3D = _add_vis_box(g, mats, "Banner_SwordGuard_%d" % int(sgn), Vector3(-sgn * 0.24, cy + 0.32, bz), Vector3(0.28, 0.06, 0.115), "wood_oak_furniture", 0.5, brass)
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
	_commit_st_mesh(g, mats, "Banner_ShieldBody", st, "roof_slate_blue", Color(0.84, 0.92, 1.05))
	_add_vis_box(g, mats, "Banner_ShieldBoss", Vector3(0.0, cy + 0.04, 0.17), Vector3(0.16, 0.16, 0.08), "wood_oak_furniture", 0.6, brass)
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
	_static_batch: bool = false
) -> Node3D:
	var g: Node3D = Node3D.new()
	g.name = s_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	mats.mark_no_batch(g)

	var iron: Color = Color(0.28, 0.28, 0.30)
	var brass: Color = Color(1.22, 0.98, 0.48)
	var board_h: float = height_m * 0.72
	var board_y: float = height_m * 0.42

	_add_vis_box(g, mats, "Sign_IronBracket", Vector3(0.0, height_m * 0.92, 0.0), Vector3(width_m + 0.18, 0.07, 0.07), "timber_beam_dark", 1.0, iron)
	var ch_top: float = height_m * 0.92 - 0.035
	var ch_bot: float = board_y + board_h * 0.5
	var ch_h: float = maxf(0.04, ch_top - ch_bot)
	for sgn: float in [-1.0, 1.0]:
		_add_vis_box(g, mats, "Sign_Chain_%d" % int(sgn), Vector3(sgn * width_m * 0.36, (ch_top + ch_bot) * 0.5, 0.0), Vector3(0.04, ch_h, 0.04), "stone_foundation", 0.6, iron)

	_add_vis_box(g, mats, "Sign_BoardFrame", Vector3(0.0, board_y, 0.0), Vector3(width_m, board_h, 0.08), "timber_beam_dark", 1.2)
	_add_vis_box(g, mats, "Sign_BoardFace", Vector3(0.0, board_y, 0.0), Vector3(width_m - 0.16, board_h - 0.16, 0.15), "plaster_timber_cream", 1.2, Color(1.04, 0.98, 0.88), 0.0, false, false, 0.16)

	if sign_type == "forge":
		_add_vis_box(g, mats, "Sign_AnvilBase", Vector3(0.0, board_y - 0.12, 0.0), Vector3(width_m * 0.40, 0.13, 0.23), "stone_foundation", 0.8, Color(0.45, 0.48, 0.54))
		var blade: MeshInstance3D = _add_vis_box(g, mats, "Sign_SwordBlade", Vector3(0.04, board_y + 0.09, 0.0), Vector3(width_m * 0.52, 0.08, 0.23), "curb_stone", 0.8, Color(0.95, 0.98, 1.05))
		blade.rotation_degrees.z = 26.0
		var guard: MeshInstance3D = _add_vis_box(g, mats, "Sign_SwordGuard", Vector3(-0.14, board_y + 0.01, 0.0), Vector3(0.06, 0.20, 0.31), "wood_oak_furniture", 0.6, brass)
		guard.rotation_degrees.z = 26.0
	elif sign_type == "bakery":
		var loaf: MeshInstance3D = _add_vis_box(g, mats, "Sign_BreadLoaf", Vector3(0.0, board_y - 0.05, 0.0), Vector3(width_m * 0.42, 0.14, 0.23), "plaster_warm_ochre", 0.8, Color(1.10, 0.82, 0.36))
		loaf.rotation_degrees.z = 10.0
		var stalk: MeshInstance3D = _add_vis_box(g, mats, "Sign_WheatStalk", Vector3(0.0, board_y + 0.13, 0.0), Vector3(width_m * 0.46, 0.06, 0.24), "grass_terrace_wheat", 0.8, Color(1.16, 0.96, 0.44))
		stalk.rotation_degrees.z = -12.0
	elif sign_type == "alchemy":
		var bulb: MeshInstance3D = _add_vis_box(g, mats, "Sign_PotionBulb", Vector3(0.0, board_y - 0.08, 0.0), Vector3(0.21, 0.21, 0.23), "plaster_sage_trim", 0.7, Color(0.42, 1.04, 0.72), 0.0, false, false, 0.45)
		bulb.rotation_degrees.z = 45.0
		_add_vis_box(g, mats, "Sign_PotionNeck", Vector3(0.0, board_y + 0.14, 0.0), Vector3(0.09, 0.11, 0.23), "plaster_timber_cream", 0.6, Color(0.86, 0.98, 0.94))
	elif sign_type == "guild":
		var star: MeshInstance3D = _add_vis_box(g, mats, "Sign_GuildCrestDiamond", Vector3(0.0, board_y, 0.0), Vector3(0.26, 0.26, 0.23), "wood_oak_furniture", 0.6, brass)
		star.rotation_degrees.z = 45.0
		_add_vis_box(g, mats, "Sign_GuildCrestCore", Vector3(0.0, board_y, 0.0), Vector3(0.12, 0.12, 0.31), "roof_slate_blue", 0.5, Color(0.76, 0.92, 1.12))
	else:
		_add_vis_box(g, mats, "Sign_MugIcon", Vector3(0.0, board_y - 0.04, 0.0), Vector3(0.25, 0.28, 0.23), "wood_oak_furniture", 0.8, brass)
		_add_vis_box(g, mats, "Sign_MugFoam", Vector3(0.0, board_y + 0.145, 0.0), Vector3(0.29, 0.09, 0.31), "plaster_timber_cream", 0.5, Color(1.06, 1.02, 0.94))
	return g


# ---------------------------------------------------------------------------
# 4. RUNTIME IN-PLACE SEAMLESS CUTAWAY, DOORS & LIGHTING UPDATER
# ---------------------------------------------------------------------------
static func _apply_group_alpha(
	bld: Dictionary,
	key: String,
	grp: Node3D,
	target_alpha: float,
	step_dt: float,
	snap: bool
) -> void:
	if grp == null or not is_instance_valid(grp):
		return
	var alphas: Dictionary = bld["cutaway_alphas"] as Dictionary
	var prev_alpha: float = float(alphas.get(key, 1.0))
	var next_alpha: float = target_alpha if snap else move_toward(prev_alpha, target_alpha, step_dt / CUTAWAY_FADE_SEC)
	alphas[key] = next_alpha

	var last_applied: float = float(grp.get_meta(&"_r32_last_alpha", -1.0))
	if absf(next_alpha - last_applied) < 0.0005:
		return
	grp.set_meta(&"_r32_last_alpha", next_alpha)

	var vis: bool = next_alpha > 0.01
	if vis and not grp.visible:
		grp.visible = true
	var transp: float = clampf(1.0 - next_alpha, 0.0, 1.0)
	var allow_shadow: bool = (next_alpha >= 0.995)

	var stack: Array[Node] = [grp]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		for ch: Node in cur.get_children():
			stack.append(ch)
		if cur is GeometryInstance3D:
			var gi: GeometryInstance3D = cur as GeometryInstance3D
			if not gi.has_meta(&"_r32_orig_shadow"):
				gi.set_meta(&"_r32_orig_shadow", int(gi.cast_shadow))
			var orig_sh: GeometryInstance3D.ShadowCastingSetting = int(gi.get_meta(&"_r32_orig_shadow")) as GeometryInstance3D.ShadowCastingSetting
			gi.transparency = transp
			gi.visible = vis
			gi.cast_shadow = orig_sh if allow_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _get_light_floor_idx(bld: Dictionary, ol: OmniLight3D) -> int:
	if ol.has_meta(&"_r32_floor_idx"):
		return int(ol.get_meta(&"_r32_floor_idx"))
	var root: Node = bld.get("root", null) as Node
	var floor_groups: Dictionary = bld.get("floor_groups", {}) as Dictionary
	var wall_groups_by_floor: Dictionary = bld.get("wall_groups_by_floor", {}) as Dictionary
	var roof_ceiling_grp: Node = bld.get("roof_ceiling_grp", null) as Node
	var rooftop_grp: Node = bld.get("rooftop_grp", null) as Node

	var top_fi: int = 0
	for fk: Variant in floor_groups.keys():
		top_fi = maxi(top_fi, int(fk))

	var resolved_fi: int = -999
	var cur: Node = ol.get_parent()
	while cur != null and cur != root:
		if cur == roof_ceiling_grp or cur == rooftop_grp:
			resolved_fi = top_fi
			break
		for fk: Variant in floor_groups.keys():
			if cur == floor_groups[fk]:
				resolved_fi = int(fk)
				break
		if resolved_fi != -999:
			break
		for wfk: Variant in wall_groups_by_floor.keys():
			var wdict: Dictionary = wall_groups_by_floor[wfk] as Dictionary
			for side_n: Variant in wdict.values():
				if cur == side_n:
					resolved_fi = int(wfk)
					break
			if resolved_fi != -999:
				break
		if resolved_fi != -999:
			break
		cur = cur.get_parent()

	if resolved_fi == -999:
		var local_y: float = ol.position.y
		if ol.is_inside_tree() and bld.has("world_to_local"):
			var wtl: Callable = bld["world_to_local"] as Callable
			local_y = (wtl.call(ol.global_position) as Vector3).y
		resolved_fi = _infer_floor_idx_for_y(bld, local_y)

	ol.set_meta(&"_r32_floor_idx", resolved_fi)
	return resolved_fi


static func update_building_state(
	bld: Dictionary,
	cam_mode: String,
	player_pos: Vector3,
	party_pts: Array,
	cam_pos: Vector3,
	dt: float
) -> Dictionary:
	var step_dt: float = clampf(dt, 0.0, 0.12)
	var snap: bool = (dt >= 0.45)
	var anim_t: float = float(bld.get("anim_t", 0.0)) + step_dt
	bld["anim_t"] = anim_t

	var wtl: Callable = bld["world_to_local"] as Callable
	var p_loc: Vector3 = wtl.call(player_pos) as Vector3
	var cam_loc: Vector3 = wtl.call(cam_pos) as Vector3

	var W: float = float(bld.get("width", 20.0))
	var D: float = float(bld.get("depth", 16.0))
	var total_h: float = float(bld.get("total_h", 8.8))
	var has_rooftop: bool = bool(bld.get("has_rooftop_garden", false))
	var floors: Array = bld.get("floors", []) as Array
	var min_floor_y: float = float((floors[0] as Dictionary).get("y_local", 0.0)) if not floors.is_empty() else 0.0

	var was_inside: bool = bool(bld.get("is_inside", false))
	var margin_in: float = 0.10 if was_inside else 0.15
	var in_horiz: bool = (absf(p_loc.x) <= W * 0.5 - margin_in) and (absf(p_loc.z) <= D * 0.5 - margin_in)
	var on_rooftop: bool = (
		has_rooftop
		and (absf(p_loc.x) <= W * 0.5 + 0.35)
		and (absf(p_loc.z) <= D * 0.5 + 0.35)
		and p_loc.y >= total_h - 0.35
		and p_loc.y <= total_h + 6.5
	)
	var is_inside: bool = (not on_rooftop) and in_horiz and (p_loc.y >= min_floor_y - 0.50) and (p_loc.y < total_h - 0.25)
	bld["is_inside"] = is_inside
	bld["on_rooftop"] = on_rooftop

	# 1. Floor index detection with smooth stair hysteresis
	var cur_idx: int = int(bld.get("current_floor_idx", 0))
	var valid_idx: bool = false
	for fv: Variant in floors:
		if int((fv as Dictionary).get("idx", 0)) == cur_idx:
			valid_idx = true
			break
	if not valid_idx and not floors.is_empty():
		cur_idx = int((floors[0] as Dictionary).get("idx", 0))

	if is_inside:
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
		bld["current_floor_idx"] = cur_idx
	elif not on_rooftop:
		cur_idx = 0
		bld["current_floor_idx"] = 0

	var floor_code: String = ""
	var floor_label_zh: String = ""
	if on_rooftop:
		var top_idx: int = int((floors[floors.size() - 1] as Dictionary).get("idx", 1)) if not floors.is_empty() else 1
		cur_idx = top_idx + 1
		floor_code = "RF"
		floor_label_zh = str(bld.get("rooftop_label_zh", "顶楼空中花园"))
	elif is_inside:
		floor_code = "1F"
		floor_label_zh = "1F 大厅"
		for fv: Variant in floors:
			var fd: Dictionary = fv as Dictionary
			if int(fd.get("idx", 0)) == cur_idx:
				floor_code = str(fd.get("code", "1F"))
				floor_label_zh = str(fd.get("label_zh", floor_code))
				break

	# 2. Animate ALL 3D double doors (1F front + 2F balcony)
	var actors_local: Array[Vector3] = [p_loc]
	for pp_v: Variant in party_pts:
		if pp_v is Vector3:
			actors_local.append(wtl.call(pp_v as Vector3) as Vector3)

	var near_door: bool = false
	var door_open_max: float = 0.0
	for d_v: Variant in (bld.get("doors", []) as Array):
		var dd: Dictionary = d_v as Dictionary
		var d_loc: Vector3 = dd.get("local_pos", Vector3.ZERO) as Vector3
		var was_open: bool = bool(dd.get("is_open", false))
		var trig_dist: float = DOOR_RELEASE_DIST if was_open else DOOR_TRIGGER_DIST
		var open_want: bool = false
		for ap_l: Vector3 in actors_local:
			if absf(ap_l.y - d_loc.y) <= 2.40 and Vector2(ap_l.x - d_loc.x, ap_l.z - d_loc.z).length() <= trig_dist:
				open_want = true
				break
		if absf(p_loc.y - d_loc.y) <= 2.40 and Vector2(p_loc.x - d_loc.x, p_loc.z - d_loc.z).length() <= trig_dist:
			near_door = true
		dd["is_open"] = open_want

		var ratio: float = float(dd.get("open_ratio", 0.0))
		if snap:
			ratio = 1.0 if open_want else 0.0
		else:
			var rate: float = step_dt / (DOOR_OPEN_SEC if open_want else DOOR_CLOSE_SEC)
			ratio = move_toward(ratio, 1.0 if open_want else 0.0, rate)
		dd["open_ratio"] = ratio
		door_open_max = maxf(door_open_max, ratio)

		var ease: float = ratio * ratio * (3.0 - 2.0 * ratio)
		var swing_sign: float = float(dd.get("swing_sign", 1.0))
		var open_rad: float = deg_to_rad(88.0) * ease * swing_sign
		var piv_l: Node3D = dd.get("piv_l", null) as Node3D
		var piv_r: Node3D = dd.get("piv_r", null) as Node3D
		if piv_l != null and is_instance_valid(piv_l):
			piv_l.rotation.y = open_rad
		if piv_r != null and is_instance_valid(piv_r):
			piv_r.rotation.y = -open_rad

		var cbody: StaticBody3D = dd.get("closed_body", null) as StaticBody3D
		if cbody != null and is_instance_valid(cbody):
			cbody.collision_layer = LAYER_SOLID if ratio < 0.25 else 0

	# 3. Seamless Transparency Cutaway (ZERO position / scale changes!)
	var roof_ceiling_grp: Node3D = bld.get("roof_ceiling_grp", null) as Node3D
	var rooftop_grp: Node3D = bld.get("rooftop_grp", null) as Node3D
	var floor_groups: Dictionary = bld.get("floor_groups", {}) as Dictionary
	var wall_groups: Dictionary = bld.get("wall_groups", {}) as Dictionary
	var wall_groups_by_floor: Dictionary = bld.get("wall_groups_by_floor", {}) as Dictionary
	var curb_groups: Dictionary = bld.get("curb_groups", {}) as Dictionary

	var do_overhead_cut: bool = is_inside and (cam_mode != "free_3d")
	_apply_group_alpha(bld, "roof_ceiling", roof_ceiling_grp, 0.0 if do_overhead_cut else 1.0, step_dt, snap)
	_apply_group_alpha(bld, "rooftop", rooftop_grp, 0.0 if do_overhead_cut else 1.0, step_dt, snap)

	for f_k: Variant in floor_groups.keys():
		var fi: int = int(f_k)
		var target_fa: float = 0.0 if (do_overhead_cut and fi > cur_idx) else 1.0
		_apply_group_alpha(bld, "floor_%d" % fi, floor_groups[f_k] as Node3D, target_fa, step_dt, snap)

	if do_overhead_cut:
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
		var hide_by_side: Dictionary = {}
		for side_k: String in ["north", "south", "east", "west"]:
			var dv: float = float(wall_dots[side_k])
			var is_out: bool = bool(wall_outside[side_k])
			var hide_wall: bool = (dv > 0.35) or (is_out and dv > 0.015)
			hide_by_side[side_k] = hide_wall
			var keep_legacy_wg: bool = (cur_idx >= 0) and (not hide_wall)
			_apply_group_alpha(bld, "wall_" + side_k, wall_groups.get(side_k, null) as Node3D, 1.0 if keep_legacy_wg else 0.0, step_dt, snap)
			var keep_curb: bool = (cur_idx >= 0) or (not hide_wall)
			_apply_group_alpha(bld, "curb_" + side_k, curb_groups.get(side_k, null) as Node3D, 1.0 if keep_curb else 0.0, step_dt, snap)
		for wf_k: Variant in wall_groups_by_floor.keys():
			var wfi: int = int(wf_k)
			var wdict: Dictionary = wall_groups_by_floor[wf_k] as Dictionary
			for side_k: String in ["north", "south", "east", "west"]:
				var hide_wf: bool = (wfi > cur_idx) or bool(hide_by_side.get(side_k, false))
				_apply_group_alpha(bld, "wall_f%d_%s" % [wfi, side_k], wdict.get(side_k, null) as Node3D, 0.0 if hide_wf else 1.0, step_dt, snap)
	else:
		for side_k: String in ["north", "south", "east", "west"]:
			_apply_group_alpha(bld, "wall_" + side_k, wall_groups.get(side_k, null) as Node3D, 1.0, step_dt, snap)
			_apply_group_alpha(bld, "curb_" + side_k, curb_groups.get(side_k, null) as Node3D, 1.0, step_dt, snap)
		for wf_k: Variant in wall_groups_by_floor.keys():
			var wfi: int = int(wf_k)
			var wdict: Dictionary = wall_groups_by_floor[wf_k] as Dictionary
			for side_k: String in ["north", "south", "east", "west"]:
				_apply_group_alpha(bld, "wall_f%d_%s" % [wfi, side_k], wdict.get(side_k, null) as Node3D, 1.0, step_dt, snap)

	# 4. Ceiling Camera Blocker (ONLY active inside in free_3d mode)
	var cam_ceil_body: StaticBody3D = bld.get("cam_ceil_body", null) as StaticBody3D
	if cam_ceil_body != null and is_instance_valid(cam_ceil_body):
		cam_ceil_body.collision_layer = LAYER_CAMERA_WALL if (is_inside and cam_mode == "free_3d") else 0

	# 5. Floor-scoped & fade-budgeted Interior OmniLight3Ds (prevents Forward+ transparent overdraw spikes during 0.28s cutaway)
	var fc_world: Vector3 = bld.get("floor_center", Vector3.ZERO) as Vector3
	var dist_to_bld: float = player_pos.distance_to(fc_world)
	var lights_on: bool = is_inside or (dist_to_bld <= 28.0)
	var any_cut_fading: bool = false
	if do_overhead_cut:
		var cut_alphas: Dictionary = bld.get("cutaway_alphas", {}) as Dictionary
		for a_v: Variant in cut_alphas.values():
			var av: float = float(a_v)
			if av > 0.01 and av < 0.99:
				any_cut_fading = true
				break

	for ol_v: Variant in (bld.get("all_lights", []) as Array):
		var ol: OmniLight3D = ol_v as OmniLight3D
		if ol == null or not is_instance_valid(ol):
			continue
		if not lights_on:
			ol.visible = false
			continue
		var ol_name: String = String(ol.name)
		if not is_inside:
			# Outdoors within 28m: keep compact center/entry window glow ON without burning 20+ hidden room lights
			var out_keep: bool = ("_Center" in ol_name) or ("SouthEntry" in ol_name) or ("Hearth" in ol_name) or ("Forge" in ol_name) or ("Oven" in ol_name)
			ol.visible = out_keep
		elif do_overhead_cut:
			var ol_fi: int = _get_light_floor_idx(bld, ol)
			if ol_fi > cur_idx:
				ol.visible = false
			elif ol_fi < cur_idx:
				# Lower floor lights off during cutaway fade (keeps Chapel 1F altar visible from 2F once fade finishes)
				ol.visible = (not any_cut_fading) and ("Altar" in ol_name)
			else:
				# Active floor: mute redundant lateral FloorFill_W/E ONLY during the 0.28s alpha-fade frames
				var is_lat_fill: bool = ("FloorFill_" in ol_name) and not ("_Center" in ol_name)
				ol.visible = (not any_cut_fading) or (not is_lat_fill)
		else:
			ol.visible = true

	if lights_on:
		for fl_v: Variant in (bld.get("flicker_lights", []) as Array):
			var fld: Dictionary = fl_v as Dictionary
			var ol: OmniLight3D = fld.get("light", null) as OmniLight3D
			if ol != null and is_instance_valid(ol) and ol.visible:
				ol.light_energy = float(fld.get("base", 2.0)) * (0.95 + 0.05 * sin(anim_t * 5.2 + float(fld.get("phase", 0.0))))

	var porch_on: bool = dist_to_bld <= 32.0
	for pl_v: Variant in (bld.get("porch_lights", []) as Array):
		var pd: Dictionary = pl_v as Dictionary
		var ol: OmniLight3D = pd.get("light", null) as OmniLight3D
		if ol != null and is_instance_valid(ol):
			ol.visible = porch_on
			if porch_on:
				ol.light_energy = float(pd.get("base", 1.45)) * (0.95 + 0.05 * sin(anim_t * 5.0 + float(pd.get("phase", 0.0))))

	return {
		"id": str(bld.get("id", "")),
		"is_inside": is_inside,
		"on_rooftop": on_rooftop,
		"floor_idx": cur_idx,
		"floor_code": floor_code,
		"floor_label_zh": floor_label_zh,
		"near_door": near_door,
		"door_open_max": door_open_max,
		"wall_slide_offset": 0.0,
		"cam_mode": cam_mode,
	}
