extends RefCounted

## BuildingKitR33 Shared Geometry Primitives, Rooftop Decks, Exterior/Interior Stairs & Furniture Helpers.

const Prop3DLib: GDScript = preload("res://core/world/prop_3d_library.gd")

const LAYER_WALKABLE: int = 1
const LAYER_SOLID: int = 2
const LAYER_NPC: int = 4
const LAYER_GUARDRAIL: int = 32
const LAYER_CAMERA_WALL: int = 128

const FLOOR_PLINTH_Y: float = 0.20
const FLOOR_SLAB_T: float = 0.16
const WALL_T: float = 0.32
const WAINSCOT_H: float = 0.52
const CUTCAP_H: float = 0.12

const DOOR_TRIGGER_DIST: float = 3.80
const DOOR_RELEASE_DIST: float = 4.60
const DOOR_OPEN_SEC: float = 0.22
const DOOR_CLOSE_SEC: float = 0.34
const CUTAWAY_FADE_SEC: float = 0.28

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


static func _make_body(parent: Node3D, bname: String, layer_bits: int, mats: Materials) -> StaticBody3D:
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
	mats: Materials,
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


static func _add_cutcap_box(
	parent: Node3D,
	mats: Materials,
	bname: String,
	local_center: Vector3,
	size: Vector3
) -> MeshInstance3D:
	if mats != null and mats.has_method("get_cutcap_dark_mat"):
		var cap_mat: Material = mats.call("get_cutcap_dark_mat") as Material
		if cap_mat != null:
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.name = bname
			mi.mesh = mats._build_uv_box_mesh(size, 2.0, 2.0, cap_mat)
			mi.position = local_center
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			parent.add_child(mi)
			mats.mark_no_batch(mi)
			return mi
	return _add_vis_box(parent, mats, bname, local_center, size, "timber_beam_dark", 2.0, Color(0.68, 0.64, 0.60))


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
	mats: Materials,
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




static func _build_5face_rug(
	parent: Node3D,
	mats: Materials,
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
# Segmented Unified Wall Builder (Supports 1F + 2F Cutcaps, lower_wall_tex & Clear Windows)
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
	mats: Materials,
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

	var corn_y: float = total_h - 0.285
	var corn_h: float = 0.16
	for sgn_z: float in [-1.0, 1.0]:
		_add_vis_box(deck_root, mats, "%s_CorniceZ_%d" % [bname, int(sgn_z)], Vector3(0.0, corn_y, sgn_z * (D * 0.5 + 0.105)), Vector3(W + 0.36, corn_h, 0.15), "timber_beam_dark", 2.4)
	for sgn_x: float in [-1.0, 1.0]:
		_add_vis_box(deck_root, mats, "%s_CorniceX_%d" % [bname, int(sgn_x)], Vector3(sgn_x * (W * 0.5 + 0.105), corn_y, 0.0), Vector3(0.15, corn_h, D + 0.06), "timber_beam_dark", 2.4)

	_build_5face_rug(deck_root, mats, bname + "_GardenTurf", Vector3(0.0, total_h, 0.0), Vector2(maxf(4.0, W - 3.4), maxf(3.6, D - 3.4)), 0.0, Color(0.62, 0.86, 0.52), "grass_terrace_wheat")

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
		var l_node: Node3D = Prop3DLib.add_3d_lantern(deck_root, mats, "%s_CornerLantern_%s" % [bname, ctag], Vector3(cx, total_h + ph + 0.26, cz), 0.34, 0.42, 1.55, false)
		if l_node != null:
			mats.mark_no_batch(l_node)
		var c_cs: CollisionShape3D = _add_cyl_col_shape(solid_body, "%s_CornerPostCol_%s" % [bname, ctag], Vector3(cx, total_h + (ph + 0.26) * 0.5, cz), 0.20, ph + 0.26)
		if c_cs != null:
			c_cs.set_meta(tag_meta, true)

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
	mats: Materials,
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
	mats: Materials,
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
	mats: Materials,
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
	mats: Materials,
	side: String,
	floor_y: float,
	center_s: float,
	length_m: float,
	depth_m: float = 2.4,
	rail_open_spans: Array = []
) -> Node3D:
	var ext_floors: Dictionary = bld.get("ext_floor_groups", {}) as Dictionary
	var target_parent: Node3D = ext_floors.get(1, bld.get("ext_decor_grp", null)) as Node3D
	if target_parent == null:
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
	# Note: local +X of bal_root is tang_dir! Wait: for east (out_yaw=90), tang_dir = (0,0,-1), so center_s in world Z needs care:
	# Keeping exact R32 formula: out_dir * (wall_face_dist + 0.03 + dp * 0.5) + tang_dir * center_s
	var base_origin: Vector3 = out_dir * (wall_face_dist + 0.03 + dp * 0.5) + tang_dir * center_s + Vector3(0.0, floor_y, 0.0)

	var bal_root: Node3D = Node3D.new()
	bal_root.name = "ExtBalcony2F_" + side_k.capitalize()
	bal_root.position = base_origin
	bal_root.rotation_degrees.y = out_yaw
	target_parent.add_child(bal_root)
	mats.mark_no_batch(bal_root)

	# Record exact local XZ AABB of balcony for facade clearance checks
	var bal_xf: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(out_yaw)), base_origin)
	var b_c0: Vector3 = bal_xf * Vector3(-L * 0.5, 0.0, -dp * 0.5)
	var b_c1: Vector3 = bal_xf * Vector3( L * 0.5, 0.0,  dp * 0.5)
	var b_spans: Array = bld.get("balcony_spans", []) as Array
	b_spans.append({
		"side": side_k,
		"min_x": minf(b_c0.x, b_c1.x) - 0.30,
		"max_x": maxf(b_c0.x, b_c1.x) + 0.30,
		"min_z": minf(b_c0.z, b_c1.z) - 0.30,
		"max_z": maxf(b_c0.z, b_c1.z) + 0.30,
		"y0": -plinth_y,
		"y1": floor_y + 1.4,
	})
	bld["balcony_spans"] = b_spans

	_add_vis_box(bal_root, mats, "BalconySlab", Vector3(0.0, -0.09, 0.0), Vector3(L, 0.18, dp), "wood_planks_oak", 2.4)
	_add_col_shape(
		walk_body, "BalconySlab_%s_WalkCol" % side_k,
		bal_xf * Vector3(0.0, -0.09, -0.04),
		Vector3(L + 0.16, 0.18, dp + 0.12),
		Vector3(0.0, out_yaw, 0.0)
	)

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
	mats: Materials,
	side: String,
	floor_y: float,
	center_s: float,
	length_m: float,
	depth_m: float = 2.4,
	_door_style: String = "tavern",
	rail_open_spans: Array = []
) -> Node3D:
	return add_2f_balcony(bld, mats, side, floor_y, center_s, length_m, depth_m, rail_open_spans)


static func _add_stair_antistuck_colliders(
	stair_root: Node3D,
	mats: Materials,
	bot_local: Vector3,
	yaw_rad: float,
	eff_w: float,
	rise: float,
	run: float,
	add_under_tiers: bool
) -> void:
	var yaw_basis: Basis = Basis(Vector3.UP, yaw_rad)

	# 1. Smooth CylinderShape3D bottom entry newel & lower-ramp post colliders (zero sharp entry corners!)
	var newel_body: StaticBody3D = _make_body(stair_root, "StairNewelCol", LAYER_SOLID, mats)
	for sgn: float in [-1.0, 1.0]:
		var sx: float = sgn * (eff_w * 0.5 + 0.08)
		var npos: Vector3 = bot_local + yaw_basis * Vector3(sx, 0.55, 0.0)
		_add_cyl_col_shape(newel_body, "BotNewel_%d" % int(sgn), npos, 0.13, 1.10)
		if run >= 1.2:
			for step_d: float in [minf(0.32, run * 0.16), minf(0.64, run * 0.32)]:
				var y_off: float = (step_d / run) * rise + 0.525
				var ppos: Vector3 = bot_local + yaw_basis * Vector3(sx, y_off, -step_d)
				_add_cyl_col_shape(newel_body, "EntryPost_%d_%d" % [int(sgn), int(step_d * 100.0)], ppos, 0.10, 1.05)

	# 2. Clean 3-tier vertical solid under-stair cheek/enclosure colliders (inset 0.06m, >= 0.18m below ramp)
	if add_under_tiers and rise > 0.40:
		var under_body: StaticBody3D = _make_body(stair_root, "UnderStairSolidCol", LAYER_SOLID, mats)
		under_body.position = bot_local
		under_body.rotation.y = yaw_rad
		var tier_w: float = maxf(0.24, eff_w - 0.12)
		var tier_spans: Array = [
			[0.16, 0.43],
			[0.43, 0.70],
			[0.70, 0.97],
		]
		for ti: int in range(tier_spans.size()):
			var sp: Array = tier_spans[ti] as Array
			var t0: float = float(sp[0])
			var t1: float = float(sp[1])
			var t_top: float = maxf(0.10, t0 * rise - 0.18)
			var t_len: float = maxf(0.12, (t1 - t0) * run)
			var t_mid_z: float = -((t0 + t1) * 0.5) * run
			_add_col_shape(under_body, "Tier_%d" % ti, Vector3(0.0, t_top * 0.5, t_mid_z), Vector3(tier_w, t_top, t_len))


static func _add_stair_rail_cols(
	rail_body: StaticBody3D,
	bot_local: Vector3,
	yaw_rad: float,
	stair_basis: Basis,
	eff_w: float,
	rise: float,
	run: float,
	pitch: float,
	slope_len: float
) -> void:
	# Pitch-compensated trim ensures even top handrail edge stops >= 0.18m behind bot_local (no entry beak!)
	var h_perp_ctr: float = 0.52
	var box_h: float = 1.08
	var y_perp_max: float = h_perp_ctr + box_h * 0.5
	var bot_trim: float = minf(slope_len * 0.42, y_perp_max * tan(pitch) + 0.24)
	var top_trim: float = minf(slope_len * 0.20, 0.22)
	var rail_col_len: float = maxf(0.4, slope_len - bot_trim - top_trim)
	var up_shift: float = (bot_trim - top_trim) * 0.5
	var mid_center: Vector3 = bot_local + Basis(Vector3.UP, yaw_rad) * Vector3(0.0, rise * 0.5, -run * 0.5) + stair_basis * Vector3(0.0, h_perp_ctr, -up_shift)
	var side_right: Vector3 = Basis(Vector3.UP, yaw_rad) * Vector3(1.0, 0.0, 0.0)
	for sgn: float in [-1.0, 1.0]:
		var sx: float = sgn * (eff_w * 0.5 + 0.08)
		var g_cs: CollisionShape3D = CollisionShape3D.new()
		g_cs.name = "RailCol_%d" % int(sgn)
		var g_bx: BoxShape3D = BoxShape3D.new()
		g_bx.size = Vector3(0.16, box_h, rail_col_len)
		g_cs.shape = g_bx
		g_cs.transform = Transform3D(stair_basis, mid_center + side_right * sx)
		rail_body.add_child(g_cs)


static func add_exterior_staircase(
	bld: Dictionary,
	mats: Materials,
	sname: String,
	bot_local: Vector3,
	top_local: Vector3,
	width_m: float = 2.0,
	steps: int = 12,
	step_tex: String = "stone_foundation",
	cheek_tex: String = "timber_beam_dark",
	attach_floor_idx: int = -99
) -> void:
	var fi: int = attach_floor_idx if attach_floor_idx != -99 else (1 if bot_local.y >= 3.2 else 0)
	var ext_floors: Dictionary = bld.get("ext_floor_groups", {}) as Dictionary
	var target_parent: Node3D = ext_floors.get(fi, bld.get("ext_decor_grp", null)) as Node3D
	if target_parent == null:
		return
	var eff_w: float = maxf(1.8, width_m)
	var n_steps: int = maxi(8, steps)

	var stair_root: Node3D = Node3D.new()
	stair_root.name = sname
	target_parent.add_child(stair_root)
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
	r_bx.size = Vector3(eff_w, ramp_thick, slope_len + 0.06)
	r_cs.shape = r_bx
	r_cs.position = Vector3(0.0, rise * 0.5, -run * 0.5) - ramp_n * (ramp_thick * 0.5 - 0.03)
	r_cs.rotation.x = pitch
	ramp_body.add_child(r_cs)

	var rail_body: StaticBody3D = _make_body(stair_root, "StairRailsCol", LAYER_GUARDRAIL, mats)
	_add_stair_rail_cols(rail_body, bot_local, yaw_rad, stair_basis, eff_w, rise, run, pitch, slope_len)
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

	_add_stair_antistuck_colliders(stair_root, mats, bot_local, yaw_rad, eff_w, rise, run, bot_local.y <= 0.6)

	var st_rects: Array = bld.get("ext_stair_rects", []) as Array
	var half_x_ext: float = eff_w * 0.5 + 0.35
	st_rects.append({
		"min_x": minf(bot_local.x, top_local.x) - half_x_ext,
		"max_x": maxf(bot_local.x, top_local.x) + half_x_ext,
		"min_z": minf(bot_local.z, top_local.z) - half_x_ext,
		"max_z": maxf(bot_local.z, top_local.z) + half_x_ext,
		"y0": minf(bot_local.y, top_local.y) - 0.30,
		"y1": maxf(bot_local.y, top_local.y) + 1.40,
	})
	bld["ext_stair_rects"] = st_rects

	var stairs_meta: Array = bld.get("stairs_meta", []) as Array
	stairs_meta.append({
		"name": sname,
		"is_exterior": true,
		"attach_floor_idx": fi,
		"from_floor": -99,
		"to_floor": -99,
		"bot_local": bot_local,
		"top_local": top_local,
		"width": eff_w,
	})


static func seal_wall_stair_crevice(
	bld: Dictionary,
	mats: Materials,
	cname: String,
	local_center: Vector3,
	size: Vector3,
	tex_key: String = "stone_foundation",
	attach_floor_idx: int = 0
) -> void:
	var ext_floors: Dictionary = bld.get("ext_floor_groups", {}) as Dictionary
	var target_parent: Node3D = ext_floors.get(attach_floor_idx, bld.get("ext_decor_grp", null)) as Node3D
	if target_parent == null:
		return
	var solid_body: StaticBody3D = bld.get("solid_body", null) as StaticBody3D
	var plinth_y: float = float(bld.get("plinth_y", FLOOR_PLINTH_Y))

	var eff_ctr: Vector3 = local_center
	var eff_sz: Vector3 = size
	var bot_y: float = eff_ctr.y - eff_sz.y * 0.5
	if bot_y > -0.05 and bot_y <= 0.10:
		var extra_h: float = bot_y + plinth_y
		eff_sz.y += extra_h
		eff_ctr.y -= extra_h * 0.5

	_add_vis_box(target_parent, mats, cname, eff_ctr, eff_sz, tex_key, 2.4)
	_add_col_shape(solid_body, cname + "_Col", eff_ctr, eff_sz)
	var st_rects: Array = bld.get("ext_stair_rects", []) as Array
	st_rects.append({
		"min_x": eff_ctr.x - eff_sz.x * 0.5,
		"max_x": eff_ctr.x + eff_sz.x * 0.5,
		"min_z": eff_ctr.z - eff_sz.z * 0.5,
		"max_z": eff_ctr.z + eff_sz.z * 0.5,
		"y0": eff_ctr.y - eff_sz.y * 0.5,
		"y1": eff_ctr.y + eff_sz.y * 0.5,
	})
	bld["ext_stair_rects"] = st_rects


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
	mats: Materials,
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
	r_bx.size = Vector3(eff_w, ramp_thick, slope_len + 0.06)
	r_cs.shape = r_bx
	r_cs.position = Vector3(0.0, rise * 0.5, -run * 0.5) - ramp_n * (ramp_thick * 0.5 - 0.03)
	r_cs.rotation.x = pitch
	ramp_body.add_child(r_cs)

	var rail_body: StaticBody3D = _make_body(stair_root, "StairRailsCol", LAYER_GUARDRAIL, mats)
	_add_stair_rail_cols(rail_body, bot_local, yaw_rad, stair_basis, eff_w, rise, run, pitch, slope_len)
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

	_add_stair_antistuck_colliders(stair_root, mats, bot_local, yaw_rad, eff_w, rise, run, true)

	stair_root.set_meta(&"_r33_occ_local_center", (bot_local + top_local) * 0.5)
	stair_root.set_meta(&"_r33_occ_bot", bot_local)
	stair_root.set_meta(&"_r33_occ_top", top_local)
	stair_root.set_meta(&"_r33_floor_idx", from_floor)
	stair_root.set_meta(&"_r33_occ_floor", from_floor)
	var occ_arr: Array = bld.get("occluder_nodes", []) as Array
	occ_arr.append(stair_root)
	bld["occluder_nodes"] = occ_arr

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
	mats: Materials,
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

	var ch: Node3D = Prop3DLib.add_3d_wrought_chandelier(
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
	mats: Materials,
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
	mats: Materials,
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
	mats: Materials,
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
	mats: Materials,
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
		var mugs: Node3D = Prop3DLib.add_3d_beer_mugs(fg, mats, tname + "_Mugs", Vector3(tw * 0.18, 0.80, 0.0), 0.95, 15.0)
		if mugs != null:
			mats.mark_no_batch(mugs)
		var candle: Node3D = Prop3DLib.add_3d_lantern(fg, mats, tname + "_Candle", Vector3(-tw * 0.22, 0.80, 0.0), 0.30, 0.38, 1.35, false)
		if candle != null:
			mats.mark_no_batch(candle)


static func _add_3d_bookshelf_books(
	parent: Node3D,
	mats: Materials,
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
		_append_box_uv(st_shelves, Vector3(0.0, ry - 0.025, 0.06), Vector3(width_m, 0.05, 0.26), 1.5)
		var cursor_x: float = -width_m * 0.44
		var bi: int = 0
		while cursor_x < width_m * 0.40:
			var bw: float = 0.075 + float((bi + ri) % 3) * 0.025
			var bh: float = 0.26 + float((bi * 2 + ri) % 4) * 0.045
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
	mats: Materials,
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
	mats: Materials,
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
	mats: Materials,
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
	mats: Materials,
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
	mats: Materials,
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
	mats: Materials,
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

	var hf: Node3D = Prop3DLib.add_3d_hearth_fire(fg, mats, "HearthFire3D", Vector3(0.0, 0.14, 0.25 * s), s, 0.0)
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
	mats: Materials,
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
	mats: Materials,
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
	mats: Materials,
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
	mats: Materials,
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
	mats: Materials,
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
	elif sign_type == "chapel":
		# Sculpted 3D golden windbell emblem (strictly non-overlapping Y tiers & >= 0.02m Z steps -> 0 ZF2)
		var aged_gold: Color = Color(1.04, 0.84, 0.38)
		_add_vis_box(g, mats, "Sign_BellRing", Vector3(0.0, board_y + 0.195, 0.0), Vector3(0.08, 0.06, 0.22), "wood_oak_furniture", 0.5, aged_gold)
		_add_vis_box(g, mats, "Sign_BellCrown", Vector3(0.0, board_y + 0.090, 0.0), Vector3(0.19, 0.14, 0.27), "wood_oak_furniture", 0.6, aged_gold)
		_add_vis_box(g, mats, "Sign_BellSkirt", Vector3(0.0, board_y - 0.045, 0.0), Vector3(0.28, 0.12, 0.31), "wood_oak_furniture", 0.7, aged_gold)
		var clapper: MeshInstance3D = _add_vis_box(g, mats, "Sign_BellClapper", Vector3(0.0, board_y - 0.155, 0.0), Vector3(0.08, 0.08, 0.23), "curb_stone", 0.5, Color(0.95, 0.88, 0.68))
		clapper.rotation_degrees.z = 45.0
	elif sign_type == "mayor":
		# Sculpted 3D neoclassical navy & bronze-gold civic crest + balance scales + laurel wings + crown (symmetric +-Z, >= 0.02m Z relief -> 0 ZF2)
		var civic_gold: Color = Color(1.15, 0.90, 0.36)
		_add_vis_box(g, mats, "Sign_MayorShield", Vector3(0.0, board_y - 0.04, 0.0), Vector3(0.46, 0.38, 0.22), "roof_slate_blue", 0.7, Color(0.20, 0.34, 0.66))
		_add_vis_box(g, mats, "Sign_MayorCrown", Vector3(0.0, board_y + 0.185, 0.0), Vector3(0.32, 0.07, 0.27), "wood_oak_furniture", 0.5, civic_gold)
		_add_vis_box(g, mats, "Sign_MayorScaleBar", Vector3(0.0, board_y + 0.045, 0.0), Vector3(0.32, 0.05, 0.28), "wood_oak_furniture", 0.5, civic_gold)
		var civic_seal: MeshInstance3D = _add_vis_box(g, mats, "Sign_MayorSeal", Vector3(0.0, board_y - 0.105, 0.0), Vector3(0.16, 0.16, 0.32), "wood_oak_furniture", 0.5, civic_gold)
		civic_seal.rotation_degrees.z = 45.0
		for wsgn: float in [-1.0, 1.0]:
			var wing: MeshInstance3D = _add_vis_box(g, mats, "Sign_MayorWing_%d" % int(wsgn), Vector3(wsgn * 0.28, board_y - 0.04, 0.0), Vector3(0.10, 0.26, 0.26), "wood_oak_furniture", 0.5, civic_gold)
			wing.rotation_degrees.z = -wsgn * 20.0
	else:
		_add_vis_box(g, mats, "Sign_MugIcon", Vector3(0.0, board_y - 0.04, 0.0), Vector3(0.25, 0.28, 0.23), "wood_oak_furniture", 0.8, brass)
		_add_vis_box(g, mats, "Sign_MugFoam", Vector3(0.0, board_y + 0.145, 0.0), Vector3(0.29, 0.09, 0.31), "plaster_timber_cream", 0.5, Color(1.06, 1.02, 0.94))
	return g


# ---------------------------------------------------------------------------
# 4. TRUE-3D FUNCTIONAL ARCHITECTURAL FACADE CRAFT (ALL 7 STYLES)
# ---------------------------------------------------------------------------
