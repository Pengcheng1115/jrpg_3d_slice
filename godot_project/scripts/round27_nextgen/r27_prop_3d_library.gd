extends RefCounted
class_name R27Prop3DLibrary

## Round 27 Next-Gen True-3D Pixel-Textured & Blender-Sculpted Prop Library.
## Replaces ALL 2D black-outlined cardboard cutouts (trees, bushes, flower boxes,
## lanterns, barrels, ropes, wheat sheaves, mugs, food platters, potted plants,
## banners, garlands, herbs, elevator gears, shop signs, shields, crane hoists,
## bar bottles, bookshelf books, hearth flames, waterfall mist) with sculpted,
## faceted, multi-part TRUE 3D meshes textured via R27HD2DMaterials (`filter_nearest`).
## All static props automatically merge into the 40m Texture2DArray mega-batch chunks.

const R27Mats := preload("res://scripts/round27_nextgen/r27_hd2d_materials.gd")

static var _mesh_cache: Dictionary = {}


static func clear_cache() -> void:
	_mesh_cache.clear()


# ---------------------------------------------------------------------------
# Low-level Sculpted 3D Primitive Builders (Cached + Mega-Batchable)
# ---------------------------------------------------------------------------
static func _emit_tri(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, n: Vector3, u0: Vector2, u1: Vector2, u2: Vector2) -> void:
	st.set_normal(n)
	st.set_uv(u0)
	st.add_vertex(p0)
	st.set_normal(n)
	st.set_uv(u1)
	st.add_vertex(p1)
	st.set_normal(n)
	st.set_uv(u2)
	st.add_vertex(p2)


static func _emit_quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3, u0: Vector2, u1: Vector2, u2: Vector2, u3: Vector2) -> void:
	_emit_tri(st, p0, p1, p2, n, u0, u1, u2)
	_emit_tri(st, p0, p2, p3, n, u0, u2, u3)


static func _spawn_mesh(
	parent: Node3D,
	mats: R27Mats,
	node_name: String,
	mesh: ArrayMesh,
	pos: Vector3,
	rot_deg: Vector3 = Vector3.ZERO,
	cast_shadow: bool = true,
	static_batch: bool = true
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if cast_shadow
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	if not static_batch:
		mats.mark_no_batch(mi)
	return mi


## Sculpted faceted ellipsoid/dome (great for lush 3D pixel foliage canopies, bushes, blossoms, foam, fruit).
static func _get_faceted_blob_mesh(
	mats: R27Mats,
	radii: Vector3,
	rings: int,
	segs: int,
	tex_key: String,
	tile_m: float,
	tint: Color,
	emissive: float = 0.0
) -> ArrayMesh:
	var key := "BLOB|%.3f,%.3f,%.3f|%d|%d|%s|%.2f|%s|%.2f" % [
		radii.x, radii.y, radii.z, rings, segs, tex_key, tile_m, tint.to_html(true), emissive
	]
	if _mesh_cache.has(key):
		return _mesh_cache[key] as ArrayMesh

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var safe_t := maxf(0.2, tile_m)
	var u_sc := (TAU * maxf(radii.x, radii.z)) / safe_t
	var v_sc := (PI * radii.y) / safe_t

	for ri in range(rings):
		var v0 := float(ri) / float(rings)
		var v1 := float(ri + 1) / float(rings)
		var phi0 := v0 * PI
		var phi1 := v1 * PI
		var y0 := cos(phi0) * radii.y
		var y1 := cos(phi1) * radii.y
		var r0 := sin(phi0)
		var r1 := sin(phi1)

		for si in range(segs):
			var u0 := float(si) / float(segs)
			var u1 := float(si + 1) / float(segs)
			var th0 := u0 * TAU
			var th1 := u1 * TAU

			var p00 := Vector3(cos(th0) * r0 * radii.x, y0, sin(th0) * r0 * radii.z)
			var p10 := Vector3(cos(th1) * r0 * radii.x, y0, sin(th1) * r0 * radii.z)
			var p01 := Vector3(cos(th0) * r1 * radii.x, y1, sin(th0) * r1 * radii.z)
			var p11 := Vector3(cos(th1) * r1 * radii.x, y1, sin(th1) * r1 * radii.z)

			if ri > 0:
				var n_a := (p10 - p00).cross(p01 - p00).normalized()
				if n_a.length_squared() < 0.001:
					n_a = Vector3.UP
				_emit_tri(st, p00, p01, p10, n_a, Vector2(u0 * u_sc, v0 * v_sc), Vector2(u0 * u_sc, v1 * v_sc), Vector2(u1 * u_sc, v0 * v_sc))
			if ri < rings - 1:
				var n_b := (p11 - p10).cross(p01 - p10).normalized()
				if n_b.length_squared() < 0.001:
					n_b = Vector3.DOWN
				_emit_tri(st, p10, p01, p11, n_b, Vector2(u1 * u_sc, v0 * v_sc), Vector2(u0 * u_sc, v1 * v_sc), Vector2(u1 * u_sc, v1 * v_sc))

	st.generate_tangents()
	var mesh := st.commit()
	if mesh != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, mats.get_world_mat(tex_key, Vector2.ONE, tint, false, false, emissive))
	_mesh_cache[key] = mesh
	return mesh


## Sculpted multi-profile lathe/frustum along Y (great for barrels, pots, tankards, bottles, wheat sheaves, lantern hoods).
static func _get_lathe_mesh(
	mats: R27Mats,
	profile: Array, # Array of Vector2(radius, y) from bottom to top
	segs: int,
	tex_key: String,
	tile_m: float,
	tint: Color,
	emissive: float = 0.0,
	cap_bot: bool = true,
	cap_top: bool = true
) -> ArrayMesh:
	var p_sig := ""
	for pv in profile:
		var v := pv as Vector2
		p_sig += "%.3f:%.3f," % [v.x, v.y]
	var key := "LATHE|%s|%d|%s|%.2f|%s|%.2f|%s%s" % [
		p_sig, segs, tex_key, tile_m, tint.to_html(true), emissive, str(cap_bot), str(cap_top)
	]
	if _mesh_cache.has(key):
		return _mesh_cache[key] as ArrayMesh

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var safe_t := maxf(0.15, tile_m)
	var max_r := 0.1
	for pv in profile:
		max_r = maxf(max_r, (pv as Vector2).x)
	var u_max := maxf(0.5, (TAU * max_r) / safe_t)

	for pi in range(profile.size() - 1):
		var a := profile[pi] as Vector2
		var b := profile[pi + 1] as Vector2
		var v0 := a.y / safe_t
		var v1 := b.y / safe_t
		for si in range(segs):
			var t0 := float(si) / float(segs)
			var t1 := float(si + 1) / float(segs)
			var ang0 := t0 * TAU
			var ang1 := t1 * TAU
			var d0 := Vector3(cos(ang0), 0.0, sin(ang0))
			var d1 := Vector3(cos(ang1), 0.0, sin(ang1))
			var p0b := Vector3(d0.x * a.x, a.y, d0.z * a.x)
			var p1b := Vector3(d1.x * a.x, a.y, d1.z * a.x)
			var p0t := Vector3(d0.x * b.x, b.y, d0.z * b.x)
			var p1t := Vector3(d1.x * b.x, b.y, d1.z * b.x)
			var n := (p0t - p0b).cross(p1b - p0b).normalized()
			if n.length_squared() < 0.001:
				n = ((d0 + d1) * 0.5).normalized()
			# Ensure outward normal
			if n.dot((d0 + d1)) < 0.0:
				n = -n
			_emit_quad(st, p1b, p1t, p0t, p0b, n,
				Vector2(t1 * u_max, v0), Vector2(t1 * u_max, v1),
				Vector2(t0 * u_max, v1), Vector2(t0 * u_max, v0))

	if cap_top and profile.size() >= 1:
		var top_v := profile[profile.size() - 1] as Vector2
		if top_v.x > 0.004:
			var tc := Vector3(0.0, top_v.y, 0.0)
			for si in range(segs):
				var a0 := float(si) / float(segs) * TAU
				var a1 := float(si + 1) / float(segs) * TAU
				var p0 := Vector3(cos(a0) * top_v.x, top_v.y, sin(a0) * top_v.x)
				var p1 := Vector3(cos(a1) * top_v.x, top_v.y, sin(a1) * top_v.x)
				_emit_tri(st, tc, p0, p1, Vector3.UP, Vector2(0.5, 0.5), Vector2(0.5 + cos(a0) * 0.5, 0.5 + sin(a0) * 0.5), Vector2(0.5 + cos(a1) * 0.5, 0.5 + sin(a1) * 0.5))

	if cap_bot and profile.size() >= 1:
		var bot_v := profile[0] as Vector2
		if bot_v.x > 0.004:
			var bc := Vector3(0.0, bot_v.y, 0.0)
			for si in range(segs):
				var a0 := float(si) / float(segs) * TAU
				var a1 := float(si + 1) / float(segs) * TAU
				var p0 := Vector3(cos(a0) * bot_v.x, bot_v.y, sin(a0) * bot_v.x)
				var p1 := Vector3(cos(a1) * bot_v.x, bot_v.y, sin(a1) * bot_v.x)
				_emit_tri(st, bc, p1, p0, Vector3.DOWN, Vector2(0.5, 0.5), Vector2(0.5 + cos(a1) * 0.5, 0.5 + sin(a1) * 0.5), Vector2(0.5 + cos(a0) * 0.5, 0.5 + sin(a0) * 0.5))

	st.generate_tangents()
	var mesh := st.commit()
	if mesh != null and mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, mats.get_world_mat(tex_key, Vector2.ONE, tint, false, false, emissive))
	_mesh_cache[key] = mesh
	return mesh


## Box helper that supports full XYZ rotation & mega-batching.
static func _add_rot_box(
	parent: Node3D,
	mats: R27Mats,
	bname: String,
	pos: Vector3,
	size: Vector3,
	rot_deg: Vector3,
	tex_key: String,
	tile_m: float = 2.0,
	tint: Color = Color.WHITE,
	emissive: float = 0.0,
	cast_shadow: bool = true,
	static_batch: bool = true
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = bname
	if emissive > 0.001:
		mi.mesh = mats._build_uv_box_mesh(size, tile_m, tile_m, mats.get_world_mat(tex_key, Vector2.ONE, tint, false, false, emissive))
	else:
		mi.mesh = mats.make_box_mesh(size, tex_key, tile_m, tint)
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if cast_shadow
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	if not static_batch:
		mats.mark_no_batch(mi)
	return mi


# ---------------------------------------------------------------------------
# 1. TRUE 3D Pixel Oak Tree (Volumetric Multi-Lobe Faceted Canopy + Branches)
# ---------------------------------------------------------------------------
static func add_3d_oak_tree(
	parent: Node3D,
	mats: R27Mats,
	t_name: String,
	base_pos: Vector3,
	trunk_h: float = 2.7,
	canopy_scale: float = 1.0,
	yaw_deg: float = 0.0
) -> Node3D:
	var g := Node3D.new()
	g.name = t_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)

	var sc := canopy_scale
	# Mossy root mound + tapered sculpted 3D oak trunk
	var mound_m := _get_faceted_blob_mesh(mats, Vector3(0.75 * sc, 0.16 * sc, 0.75 * sc), 3, 8, "dirt_path_moss", 1.8, Color(0.86, 0.94, 0.80))
	_spawn_mesh(g, mats, "RootMound", mound_m, Vector3(0.0, 0.04, 0.0), Vector3.ZERO, false, true)

	var trunk_prof := [
		Vector2(0.36 * sc, 0.0),
		Vector2(0.25 * sc, trunk_h * 0.25),
		Vector2(0.21 * sc, trunk_h * 0.72),
		Vector2(0.26 * sc, trunk_h * 1.02),
	]
	var trunk_m := _get_lathe_mesh(mats, trunk_prof, 8, "timber_beam_dark", 1.6, Color(1.08, 0.95, 0.84))
	_spawn_mesh(g, mats, "Trunk", trunk_m, Vector3.ZERO, Vector3.ZERO, true, true)
	mats.add_world_collider_box(g, "TrunkCol", Vector3(0.0, trunk_h * 0.5, 0.0), Vector3(0.56 * sc, trunk_h, 0.56 * sc), 0.0, 2, true)

	# 4 angled oak boughs supporting the volumetric canopy
	for bi in range(4):
		var ba := float(bi) * TAU / 4.0 + 0.35
		var b_pos := Vector3(cos(ba) * 0.45 * sc, trunk_h + 0.05 * sc, sin(ba) * 0.45 * sc)
		_add_rot_box(g, mats, "Bough_%d" % bi, b_pos, Vector3(0.18 * sc, 0.95 * sc, 0.18 * sc), Vector3(0.0, rad_to_deg(-ba), -34.0), "timber_beam_dark", 1.5, Color(1.06, 0.94, 0.84), 0.0, true, true)

	# Volumetric Multi-Lobe 3D Faceted Pixel Foliage Canopy (9 layered shaded 3D domes!)
	var c_y := trunk_h + 0.55 * sc
	var deep_tint := Color(0.34, 0.62, 0.30)
	var mid_tint := Color(0.48, 0.78, 0.34)
	var sun_tint := Color(0.74, 0.94, 0.42)

	# Lower shade ring (4 broad lobes)
	var low_blob := _get_faceted_blob_mesh(mats, Vector3(1.15 * sc, 0.82 * sc, 1.08 * sc), 4, 8, "grass_terrace_wheat", 2.2, deep_tint)
	for li in range(4):
		var la := float(li) * TAU / 4.0 + 0.4
		_spawn_mesh(g, mats, "CanopyLow_%d" % li, low_blob, Vector3(cos(la) * 0.92 * sc, c_y + float(li % 2) * 0.14 * sc, sin(la) * 0.92 * sc), Vector3(0.0, float(li) * 45.0, 0.0), true, true)

	# Mid lush emerald crown (4 overlapping lobes)
	var mid_blob := _get_faceted_blob_mesh(mats, Vector3(1.22 * sc, 0.92 * sc, 1.15 * sc), 4, 8, "grass_terrace_wheat", 2.0, mid_tint)
	for mi_i in range(4):
		var ma := float(mi_i) * TAU / 4.0 + 1.15
		_spawn_mesh(g, mats, "CanopyMid_%d" % mi_i, mid_blob, Vector3(cos(ma) * 0.66 * sc, c_y + 0.58 * sc + float(mi_i % 2) * 0.12 * sc, sin(ma) * 0.66 * sc), Vector3(0.0, float(mi_i) * 52.0, 0.0), true, true)

	# Sunlit golden-green top dome + small side crown puff
	var top_blob := _get_faceted_blob_mesh(mats, Vector3(1.18 * sc, 0.88 * sc, 1.12 * sc), 4, 8, "grass_terrace_wheat", 2.0, sun_tint)
	_spawn_mesh(g, mats, "CanopyTop", top_blob, Vector3(0.12 * sc, c_y + 1.28 * sc, -0.08 * sc), Vector3(0.0, 22.0, 0.0), true, true)
	var accent_blob := _get_faceted_blob_mesh(mats, Vector3(0.72 * sc, 0.56 * sc, 0.72 * sc), 3, 7, "grass_terrace_wheat", 1.8, sun_tint)
	_spawn_mesh(g, mats, "CanopyAccent", accent_blob, Vector3(-0.62 * sc, c_y + 1.12 * sc, 0.48 * sc), Vector3(0.0, -30.0, 0.0), true, true)
	return g


# ---------------------------------------------------------------------------
# 2. TRUE 3D Pixel Flower Shrub / Bush Cluster
# ---------------------------------------------------------------------------
static func add_3d_shrub_flowers(
	parent: Node3D,
	mats: R27Mats,
	s_name: String,
	base_pos: Vector3,
	width_m: float = 1.4,
	height_m: float = 0.95,
	yaw_deg: float = 0.0
) -> Node3D:
	var g := Node3D.new()
	g.name = s_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)

	var rx := width_m * 0.34
	var ry := height_m * 0.48
	var main_m := _get_faceted_blob_mesh(mats, Vector3(rx, ry, rx * 0.92), 4, 8, "grass_terrace_wheat", 1.6, Color(0.44, 0.78, 0.34))
	var side_m := _get_faceted_blob_mesh(mats, Vector3(rx * 0.76, ry * 0.78, rx * 0.74), 3, 7, "grass_terrace_wheat", 1.6, Color(0.36, 0.68, 0.30))
	var top_m := _get_faceted_blob_mesh(mats, Vector3(rx * 0.68, ry * 0.65, rx * 0.66), 3, 7, "grass_terrace_wheat", 1.6, Color(0.62, 0.90, 0.38))

	_spawn_mesh(g, mats, "BushCore", main_m, Vector3(0.0, ry * 0.78, 0.0), Vector3.ZERO, true, true)
	_spawn_mesh(g, mats, "BushSideL", side_m, Vector3(-rx * 0.68, ry * 0.60, rx * 0.18), Vector3(0.0, 28.0, 0.0), true, true)
	_spawn_mesh(g, mats, "BushSideR", side_m, Vector3(rx * 0.66, ry * 0.62, -rx * 0.16), Vector3(0.0, -35.0, 0.0), true, true)
	_spawn_mesh(g, mats, "BushCrown", top_m, Vector3(0.05 * rx, ry * 1.18, 0.04 * rx), Vector3(0.0, 15.0, 0.0), true, true)

	# 3D Pixel Blossoms perched organically on the shrub lobes
	var flower_tints := [Color(1.08, 0.56, 0.52), Color(1.12, 0.96, 0.46), Color(0.66, 0.88, 1.12), Color(1.06, 0.96, 0.88)]
	var fl_pts := [
		Vector3(-rx * 0.75, ry * 0.92, rx * 0.38),
		Vector3(rx * 0.58, ry * 1.05, rx * 0.34),
		Vector3(-rx * 0.18, ry * 1.48, rx * 0.22),
		Vector3(rx * 0.78, ry * 0.88, -rx * 0.26),
		Vector3(-rx * 0.42, ry * 1.24, -rx * 0.35),
		Vector3(rx * 0.16, ry * 1.54, -rx * 0.18),
	]
	for fi in range(fl_pts.size()):
		var fm := _get_faceted_blob_mesh(mats, Vector3(0.11, 0.09, 0.11), 2, 6, "plaster_timber_cream", 0.6, flower_tints[fi % flower_tints.size()])
		_spawn_mesh(g, mats, "Blossom_%d" % fi, fm, fl_pts[fi], Vector3(0.0, float(fi) * 40.0, 0.0), false, true)
	return g


# ---------------------------------------------------------------------------
# 3. TRUE 3D Window & Deck Flower Box
# ---------------------------------------------------------------------------
static func add_3d_flower_box(
	parent: Node3D,
	mats: R27Mats,
	f_name: String,
	base_pos: Vector3,
	width_m: float = 1.35,
	height_m: float = 0.58,
	yaw_deg: float = 0.0,
	static_batch: bool = true
) -> Node3D:
	var g := Node3D.new()
	g.name = f_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	if not static_batch:
		mats.mark_no_batch(g)

	var box_h := clampf(height_m * 0.44, 0.20, 0.30)
	var box_d := clampf(width_m * 0.32, 0.32, 0.44)
	_add_rot_box(g, mats, "Trough", Vector3(0.0, box_h * 0.5, 0.0), Vector3(width_m, box_h, box_d), Vector3.ZERO, "wood_oak_furniture", 1.4, Color(0.94, 0.86, 0.76), 0.0, true, static_batch)
	_add_rot_box(g, mats, "Rim", Vector3(0.0, box_h, 0.0), Vector3(width_m + 0.06, 0.05, box_d + 0.05), Vector3.ZERO, "timber_beam_dark", 1.2, Color.WHITE, 0.0, false, static_batch)
	_add_rot_box(g, mats, "Soil", Vector3(0.0, box_h + 0.01, 0.0), Vector3(width_m - 0.08, 0.04, box_d - 0.08), Vector3.ZERO, "dirt_path_moss", 1.0, Color(0.55, 0.45, 0.36), 0.0, false, static_batch)

	var n_tufts := maxi(3, int(round(width_m / 0.36)))
	var leaf_m := _get_faceted_blob_mesh(mats, Vector3(0.22, 0.16, 0.19), 3, 6, "grass_terrace_wheat", 1.2, Color(0.46, 0.82, 0.34))
	var colors := [Color(1.10, 0.52, 0.48), Color(1.14, 0.96, 0.44), Color(0.72, 0.88, 1.12), Color(1.08, 0.72, 0.86)]
	for ti in range(n_tufts):
		var tx := lerpf(-width_m * 0.38, width_m * 0.38, float(ti) / float(maxi(1, n_tufts - 1)))
		var tz := (0.04 if (ti % 2 == 0) else -0.04)
		_spawn_mesh(g, mats, "Leaf_%d" % ti, leaf_m, Vector3(tx, box_h + 0.13, tz), Vector3(0.0, float(ti) * 38.0, 0.0), false, static_batch)
		var bl_m := _get_faceted_blob_mesh(mats, Vector3(0.095, 0.085, 0.095), 2, 6, "plaster_timber_cream", 0.5, colors[ti % colors.size()])
		_spawn_mesh(g, mats, "Bloom_%d" % ti, bl_m, Vector3(tx + (0.04 if ti % 2 == 0 else -0.04), box_h + 0.25, tz + 0.05), Vector3.ZERO, false, static_batch)
	return g


# ---------------------------------------------------------------------------
# 4. TRUE 3D Wrought-Iron & Glowing Warm-Amber Glass Lantern
# ---------------------------------------------------------------------------
static func add_3d_lantern(
	parent: Node3D,
	mats: R27Mats,
	l_name: String,
	base_pos: Vector3,
	width_m: float = 0.46,
	height_m: float = 0.56,
	emissive: float = 1.45,
	static_batch: bool = true
) -> Node3D:
	var g := Node3D.new()
	g.name = l_name
	g.position = base_pos
	parent.add_child(g)
	if not static_batch:
		mats.mark_no_batch(g)

	var r := clampf(width_m * 0.36, 0.10, 0.24)
	var h := clampf(height_m, 0.30, 0.72)
	var iron := Color(0.28, 0.25, 0.24)
	var glass_tint := Color(1.18, 0.94, 0.56)

	# Bottom brass/iron plinth + tapered finial
	var bot_prof := [Vector2(0.02, 0.0), Vector2(r * 0.78, h * 0.16), Vector2(r * 0.92, h * 0.22)]
	_spawn_mesh(g, mats, "BaseCap", _get_lathe_mesh(mats, bot_prof, 6, "timber_beam_dark", 0.8, iron), Vector3.ZERO, Vector3.ZERO, false, static_batch)

	# Glowing 3D amber glass core (mega-batched with warm emissive!)
	var core_h := h * 0.48
	var core_prof := [Vector2(r * 0.66, h * 0.20), Vector2(r * 0.76, h * 0.20 + core_h)]
	_spawn_mesh(g, mats, "GlowCore", _get_lathe_mesh(mats, core_prof, 6, "plaster_timber_cream", 0.8, glass_tint, emissive), Vector3.ZERO, Vector3.ZERO, false, static_batch)

	# 4 slender wrought-iron cage ribs framing the glowing glass
	for ri in range(4):
		var a := float(ri) * PI * 0.5 + PI * 0.25
		_add_rot_box(g, mats, "Rib_%d" % ri, Vector3(cos(a) * r * 0.84, h * 0.20 + core_h * 0.5, sin(a) * r * 0.84), Vector3(0.032, core_h + 0.04, 0.032), Vector3.ZERO, "timber_beam_dark", 0.8, iron, 0.0, false, static_batch)

	# Conical wrought-iron hood + hanging top loop
	var hood_prof := [Vector2(r * 1.18, h * 0.66), Vector2(r * 0.56, h * 0.86), Vector2(r * 0.18, h * 0.96), Vector2(0.03, h)]
	_spawn_mesh(g, mats, "Hood", _get_lathe_mesh(mats, hood_prof, 6, "timber_beam_dark", 0.8, iron), Vector3.ZERO, Vector3.ZERO, false, static_batch)
	return g


# ---------------------------------------------------------------------------
# 5. TRUE 3D Bulged Oak Barrel + Crushed Ice + Silver-Blue Fish
# ---------------------------------------------------------------------------
static func add_3d_fish_barrel(
	parent: Node3D,
	mats: R27Mats,
	b_name: String,
	base_pos: Vector3,
	scale_m: float = 1.0,
	yaw_deg: float = 0.0,
	static_batch: bool = true
) -> Node3D:
	var g := Node3D.new()
	g.name = b_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	if not static_batch:
		mats.mark_no_batch(g)

	var s := scale_m
	var body_prof := [
		Vector2(0.32 * s, 0.0),
		Vector2(0.38 * s, 0.22 * s),
		Vector2(0.40 * s, 0.48 * s),
		Vector2(0.37 * s, 0.74 * s),
		Vector2(0.33 * s, 0.92 * s),
	]
	_spawn_mesh(g, mats, "Staves", _get_lathe_mesh(mats, body_prof, 10, "wood_oak_furniture", 1.2, Color(0.92, 0.82, 0.70)), Vector3.ZERO, Vector3.ZERO, true, static_batch)

	# Twin iron hoops
	for hi in [0.22, 0.72]:
		var hoop_prof := [Vector2(0.405 * s, (hi - 0.035) * s), Vector2(0.405 * s, (hi + 0.035) * s)]
		_spawn_mesh(g, mats, "Hoop_%.2f" % hi, _get_lathe_mesh(mats, hoop_prof, 10, "timber_beam_dark", 1.0, Color(0.34, 0.35, 0.38), 0.0, false, false), Vector3.ZERO, Vector3.ZERO, false, static_batch)

	# Crushed ice bed + 3 sculpted 3D silver-blue fish sticking out the top
	var ice_m := _get_faceted_blob_mesh(mats, Vector3(0.31 * s, 0.09 * s, 0.31 * s), 3, 8, "plaster_timber_cream", 0.8, Color(0.84, 0.96, 1.06))
	_spawn_mesh(g, mats, "IceBed", ice_m, Vector3(0.0, 0.88 * s, 0.0), Vector3.ZERO, false, static_batch)

	var fish_m := _get_faceted_blob_mesh(mats, Vector3(0.08 * s, 0.20 * s, 0.055 * s), 3, 6, "roof_slate_blue", 0.6, Color(0.84, 0.98, 1.14))
	var fish_specs := [
		[Vector3(-0.10 * s, 1.00 * s, 0.06 * s), Vector3(18.0, 20.0, 26.0)],
		[Vector3(0.11 * s, 1.02 * s, -0.05 * s), Vector3(-16.0, -35.0, -24.0)],
		[Vector3(0.01 * s, 1.04 * s, -0.10 * s), Vector3(-24.0, 65.0, 12.0)],
	]
	for fi in range(fish_specs.size()):
		var fs := fish_specs[fi] as Array
		_spawn_mesh(g, mats, "Fish_%d" % fi, fish_m, fs[0] as Vector3, fs[1] as Vector3, false, static_batch)
		_add_rot_box(g, mats, "FishTail_%d" % fi, (fs[0] as Vector3) + Vector3(0.0, 0.16 * s, 0.0), Vector3(0.12 * s, 0.09 * s, 0.03 * s), fs[1] as Vector3, "roof_slate_blue", 0.6, Color(0.76, 0.92, 1.08), 0.0, false, static_batch)
	return g


# ---------------------------------------------------------------------------
# 6. TRUE 3D Coiled Hemp Rope + Forged Ship Anchor
# ---------------------------------------------------------------------------
static func add_3d_anchor_rope(
	parent: Node3D,
	mats: R27Mats,
	a_name: String,
	base_pos: Vector3,
	scale_m: float = 1.0,
	yaw_deg: float = 0.0
) -> Node3D:
	var g := Node3D.new()
	g.name = a_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)

	var s := scale_m
	# 3 stacked coiled rope rings
	var rope_tint := Color(0.96, 0.84, 0.62)
	for ri in range(3):
		var ry := 0.08 * s + float(ri) * 0.12 * s
		var rr := (0.36 - float(ri) * 0.05) * s
		for si in range(8):
			var a := float(si) * TAU / 8.0
			_add_rot_box(g, mats, "Coil_%d_%d" % [ri, si], Vector3(cos(a) * rr, ry, sin(a) * rr), Vector3(0.11 * s, 0.10 * s, rr * 0.86), Vector3(0.0, rad_to_deg(-a), 0.0), "wood_planks_oak", 0.8, rope_tint, 0.0, true, true)

	# Forged dark-iron anchor leaning against the rope coil
	var iron := Color(0.32, 0.34, 0.38)
	var anc := Node3D.new()
	anc.name = "AnchorLean"
	anc.position = Vector3(0.18 * s, 0.0, 0.06 * s)
	anc.rotation_degrees = Vector3(14.0, 18.0, -24.0)
	g.add_child(anc)
	_add_rot_box(anc, mats, "Shank", Vector3(0.0, 0.48 * s, 0.0), Vector3(0.09 * s, 0.88 * s, 0.09 * s), Vector3.ZERO, "stone_foundation", 0.8, iron)
	_add_rot_box(anc, mats, "Stock", Vector3(0.0, 0.78 * s, 0.0), Vector3(0.56 * s, 0.09 * s, 0.10 * s), Vector3.ZERO, "timber_beam_dark", 0.8, Color(0.74, 0.58, 0.42))
	_add_rot_box(anc, mats, "TopRing", Vector3(0.0, 0.96 * s, 0.0), Vector3(0.18 * s, 0.16 * s, 0.06 * s), Vector3.ZERO, "stone_foundation", 0.6, iron)
	_add_rot_box(anc, mats, "ArmL", Vector3(-0.20 * s, 0.14 * s, 0.0), Vector3(0.36 * s, 0.09 * s, 0.09 * s), Vector3(0.0, 0.0, -34.0), "stone_foundation", 0.8, iron)
	_add_rot_box(anc, mats, "ArmR", Vector3(0.20 * s, 0.14 * s, 0.0), Vector3(0.36 * s, 0.09 * s, 0.09 * s), Vector3(0.0, 0.0, 34.0), "stone_foundation", 0.8, iron)
	_add_rot_box(anc, mats, "FlukeL", Vector3(-0.34 * s, 0.28 * s, 0.0), Vector3(0.14 * s, 0.16 * s, 0.08 * s), Vector3(0.0, 0.0, 22.0), "stone_foundation", 0.6, iron)
	_add_rot_box(anc, mats, "FlukeR", Vector3(0.34 * s, 0.28 * s, 0.0), Vector3(0.14 * s, 0.16 * s, 0.08 * s), Vector3(0.0, 0.0, -22.0), "stone_foundation", 0.6, iron)
	return g


# ---------------------------------------------------------------------------
# 7. TRUE 3D Tied Golden Wheat Sheaf
# ---------------------------------------------------------------------------
static func add_3d_wheat_sheaf(
	parent: Node3D,
	mats: R27Mats,
	w_name: String,
	base_pos: Vector3,
	scale_m: float = 1.0,
	yaw_deg: float = 0.0
) -> Node3D:
	var g := Node3D.new()
	g.name = w_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)

	var s := scale_m
	var wheat_prof := [
		Vector2(0.38 * s, 0.0),
		Vector2(0.28 * s, 0.24 * s),
		Vector2(0.19 * s, 0.50 * s),
		Vector2(0.34 * s, 0.88 * s),
		Vector2(0.42 * s, 1.06 * s),
		Vector2(0.22 * s, 1.18 * s),
	]
	_spawn_mesh(g, mats, "SheafBody", _get_lathe_mesh(mats, wheat_prof, 8, "grass_terrace_wheat", 1.1, Color(1.18, 0.96, 0.44)), Vector3.ZERO, Vector3.ZERO, true, true)
	var tie_prof := [Vector2(0.215 * s, 0.44 * s), Vector2(0.215 * s, 0.56 * s)]
	_spawn_mesh(g, mats, "WaistTie", _get_lathe_mesh(mats, tie_prof, 8, "awning_red_cream", 0.8, Color(0.92, 0.42, 0.28), 0.0, false, false), Vector3.ZERO, Vector3.ZERO, false, true)
	return g


# ---------------------------------------------------------------------------
# 8. TRUE 3D Tavern Frothy Beer Mugs (Pair of Tankards)
# ---------------------------------------------------------------------------
static func add_3d_beer_mugs(
	parent: Node3D,
	mats: R27Mats,
	m_name: String,
	base_pos: Vector3,
	scale_m: float = 1.0,
	yaw_deg: float = 0.0
) -> Node3D:
	var g := Node3D.new()
	g.name = m_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)

	var s := scale_m
	var mug_prof := [
		Vector2(0.095 * s, 0.0),
		Vector2(0.105 * s, 0.04 * s),
		Vector2(0.088 * s, 0.24 * s),
		Vector2(0.096 * s, 0.27 * s),
	]
	var mug_m := _get_lathe_mesh(mats, mug_prof, 8, "wood_oak_furniture", 0.6, Color(0.94, 0.78, 0.54))
	var band_prof := [Vector2(0.098 * s, 0.06 * s), Vector2(0.098 * s, 0.10 * s)]
	var band_m := _get_lathe_mesh(mats, band_prof, 8, "wood_oak_furniture", 0.5, Color(1.26, 1.04, 0.52), 0.0, false, false)
	var foam_m := _get_faceted_blob_mesh(mats, Vector3(0.095 * s, 0.065 * s, 0.095 * s), 3, 7, "plaster_timber_cream", 0.5, Color(1.06, 1.03, 0.96))

	var offs := [[Vector3(-0.12 * s, 0.0, 0.04 * s), 20.0], [Vector3(0.12 * s, 0.0, -0.05 * s), -125.0]]
	for mi_i in range(offs.size()):
		var op := offs[mi_i][0] as Vector3
		var oy := float(offs[mi_i][1])
		var mh := Node3D.new()
		mh.name = "Mug_%d" % mi_i
		mh.position = op
		mh.rotation_degrees.y = oy
		g.add_child(mh)
		_spawn_mesh(mh, mats, "Body", mug_m, Vector3.ZERO, Vector3.ZERO, false, true)
		_spawn_mesh(mh, mats, "BrassBand", band_m, Vector3.ZERO, Vector3.ZERO, false, true)
		_spawn_mesh(mh, mats, "Foam", foam_m, Vector3(0.0, 0.28 * s, 0.0), Vector3.ZERO, false, true)
		_add_rot_box(mh, mats, "Handle", Vector3(0.115 * s, 0.15 * s, 0.0), Vector3(0.06 * s, 0.13 * s, 0.03 * s), Vector3.ZERO, "timber_beam_dark", 0.5, Color.WHITE, 0.0, false, true)
	return g


# ---------------------------------------------------------------------------
# 9. TRUE 3D Tavern & Bakery Food Platter Feast
# ---------------------------------------------------------------------------
static func add_3d_food_feast(
	parent: Node3D,
	mats: R27Mats,
	f_name: String,
	base_pos: Vector3,
	scale_m: float = 1.0,
	yaw_deg: float = 0.0
) -> Node3D:
	var g := Node3D.new()
	g.name = f_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)

	var s := scale_m
	# Carved oak serving trencher platter
	_add_rot_box(g, mats, "Platter", Vector3(0.0, 0.025 * s, 0.0), Vector3(0.68 * s, 0.05 * s, 0.44 * s), Vector3.ZERO, "wood_oak_furniture", 1.0, Color(0.88, 0.74, 0.58), 0.0, false, true)
	# Golden roast meat / braided crusty loaf centerpiece
	var roast_m := _get_faceted_blob_mesh(mats, Vector3(0.18 * s, 0.12 * s, 0.12 * s), 3, 8, "plaster_warm_ochre", 0.8, Color(0.98, 0.62, 0.30))
	_spawn_mesh(g, mats, "RoastMain", roast_m, Vector3(-0.06 * s, 0.12 * s, 0.0), Vector3(0.0, 12.0, 0.0), false, true)
	# Crusty honey bread roll + golden cheese wedge + ruby apples
	var roll_m := _get_faceted_blob_mesh(mats, Vector3(0.10 * s, 0.075 * s, 0.08 * s), 3, 6, "plaster_warm_ochre", 0.6, Color(1.08, 0.84, 0.44))
	_spawn_mesh(g, mats, "BreadRoll", roll_m, Vector3(0.19 * s, 0.095 * s, 0.07 * s), Vector3(0.0, -25.0, 0.0), false, true)
	_add_rot_box(g, mats, "CheeseWedge", Vector3(0.18 * s, 0.09 * s, -0.10 * s), Vector3(0.15 * s, 0.09 * s, 0.12 * s), Vector3(0.0, 28.0, 0.0), "plaster_warm_ochre", 0.6, Color(1.16, 0.96, 0.38), 0.0, false, true)
	var apple_m := _get_faceted_blob_mesh(mats, Vector3(0.052 * s, 0.052 * s, 0.052 * s), 2, 6, "awning_red_cream", 0.5, Color(1.08, 0.34, 0.28))
	_spawn_mesh(g, mats, "AppleA", apple_m, Vector3(-0.24 * s, 0.085 * s, 0.10 * s), Vector3.ZERO, false, true)
	_spawn_mesh(g, mats, "AppleB", apple_m, Vector3(-0.21 * s, 0.085 * s, -0.09 * s), Vector3.ZERO, false, true)
	return g


# ---------------------------------------------------------------------------
# 10. TRUE 3D Terracotta Potted Fern / Palm Plant
# ---------------------------------------------------------------------------
static func add_3d_potted_plant(
	parent: Node3D,
	mats: R27Mats,
	p_name: String,
	base_pos: Vector3,
	scale_m: float = 1.0,
	yaw_deg: float = 0.0
) -> Node3D:
	var g := Node3D.new()
	g.name = p_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)

	var s := scale_m
	var pot_prof := [
		Vector2(0.17 * s, 0.0),
		Vector2(0.24 * s, 0.34 * s),
		Vector2(0.27 * s, 0.37 * s),
		Vector2(0.27 * s, 0.43 * s),
		Vector2(0.22 * s, 0.43 * s),
	]
	_spawn_mesh(g, mats, "TerracottaPot", _get_lathe_mesh(mats, pot_prof, 8, "roof_terracotta", 0.9, Color(1.02, 0.72, 0.54)), Vector3.ZERO, Vector3.ZERO, true, true)

	# 8 radiating arched 3D foliage fronds in 2 tiers
	for ti in range(2):
		var n_fronds := 5 if ti == 0 else 4
		var base_y := (0.44 + float(ti) * 0.16) * s
		var pitch := 42.0 if ti == 0 else 22.0
		var flen := (0.48 - float(ti) * 0.08) * s
		var tint := Color(0.42, 0.76, 0.34) if ti == 0 else Color(0.58, 0.88, 0.40)
		for fi in range(n_fronds):
			var a := float(fi) * TAU / float(n_fronds) + float(ti) * 0.45
			var f_pos := Vector3(cos(a) * 0.16 * s, base_y + flen * 0.38, sin(a) * 0.16 * s)
			_add_rot_box(g, mats, "Frond_%d_%d" % [ti, fi], f_pos, Vector3(0.14 * s, flen, 0.04 * s), Vector3(0.0, rad_to_deg(-a), -pitch), "grass_terrace_wheat", 1.0, tint, 0.0, false, true)
	return g


# ---------------------------------------------------------------------------
# 11. TRUE 3D Sculpted Hanging Pennant Banner (Crossbar + Thick Cloth + Crest)
# ---------------------------------------------------------------------------
static func add_3d_pennant_banner(
	parent: Node3D,
	mats: R27Mats,
	b_name: String,
	base_pos: Vector3, # bottom-center anchor (matches old add_prop_cutout convention!)
	width_m: float = 0.78,
	height_m: float = 1.35,
	yaw_deg: float = 0.0,
	color_style: String = "crimson_gold",
	static_batch: bool = true
) -> Node3D:
	var g := Node3D.new()
	g.name = b_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	if not static_batch:
		mats.mark_no_batch(g)

	var tex_k := "awning_red_cream"
	var cloth_tint := Color(1.02, 0.94, 0.88)
	var trim_tint := Color(1.28, 1.04, 0.50)
	if color_style == "chapel_blue":
		tex_k = "awning_blue_cream"
		cloth_tint = Color(0.96, 1.02, 1.10)
	elif color_style == "teal_festival":
		tex_k = "awning_teal_gold"
		cloth_tint = Color(0.98, 1.00, 0.96)

	var bar_y := height_m - 0.05
	_add_rot_box(g, mats, "Crossbar", Vector3(0.0, bar_y, 0.0), Vector3(width_m + 0.14, 0.07, 0.07), Vector3.ZERO, "timber_beam_dark", 1.0, Color.WHITE, 0.0, false, static_batch)
	for sgn in [-1.0, 1.0]:
		_add_rot_box(g, mats, "Finial_%.0f" % sgn, Vector3(sgn * (width_m * 0.5 + 0.09), bar_y, 0.0), Vector3(0.08, 0.09, 0.09), Vector3.ZERO, "wood_oak_furniture", 0.6, trim_tint, 0.0, false, static_batch)

	# Upper rectangular cloth body + lower tapered V-tail (true thick 3D cloth!)
	var upper_h := height_m * 0.66
	var tail_h := height_m * 0.28
	_add_rot_box(g, mats, "ClothMain", Vector3(0.0, bar_y - 0.04 - upper_h * 0.5, 0.0), Vector3(width_m, upper_h, 0.045), Vector3.ZERO, tex_k, 1.5, cloth_tint, 0.0, true, static_batch)
	_add_rot_box(g, mats, "ClothTail", Vector3(0.0, tail_h * 0.55, 0.0), Vector3(width_m * 0.62, tail_h, 0.042), Vector3.ZERO, tex_k, 1.5, cloth_tint, 0.0, false, static_batch)
	# Raised golden emblem medallion & bottom trim band
	_add_rot_box(g, mats, "GoldBand", Vector3(0.0, bar_y - 0.04 - upper_h, 0.0), Vector3(width_m + 0.02, 0.06, 0.06), Vector3.ZERO, "wood_oak_furniture", 0.6, trim_tint, 0.0, false, static_batch)
	_add_rot_box(g, mats, "CrestDiamond", Vector3(0.0, bar_y - upper_h * 0.48, 0.0), Vector3(width_m * 0.28, width_m * 0.28, 0.065), Vector3(0.0, 0.0, 45.0), "wood_oak_furniture", 0.5, trim_tint, 0.0, false, static_batch)
	return g


static func add_3d_chapel_banner(
	parent: Node3D,
	mats: R27Mats,
	b_name: String,
	base_pos: Vector3,
	width_m: float = 0.78,
	height_m: float = 1.85,
	yaw_deg: float = 0.0,
	static_batch: bool = true
) -> Node3D:
	return add_3d_pennant_banner(parent, mats, b_name, base_pos, width_m, height_m, yaw_deg, "chapel_blue", static_batch)


# ---------------------------------------------------------------------------
# 12. TRUE 3D Catenary Braided Leafy Windbell Arch Garland
# ---------------------------------------------------------------------------
static func add_3d_windbell_arch_garland(
	parent: Node3D,
	mats: R27Mats,
	g_name: String,
	base_pos: Vector3, # bottom-center anchor
	width_m: float = 2.6,
	height_m: float = 1.15,
	yaw_deg: float = 0.0
) -> Node3D:
	var g := Node3D.new()
	g.name = g_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)

	var n_segs := 7
	var leaf_m := _get_faceted_blob_mesh(mats, Vector3(width_m / float(n_segs) * 0.62, 0.16, 0.16), 3, 6, "grass_terrace_wheat", 1.0, Color(0.42, 0.78, 0.34))
	var flower_m := _get_faceted_blob_mesh(mats, Vector3(0.09, 0.09, 0.09), 2, 6, "plaster_timber_cream", 0.5, Color(1.14, 0.94, 0.44))
	var brass_tint := Color(1.30, 1.04, 0.50)

	for i in range(n_segs):
		var t := float(i) / float(n_segs - 1)
		var x := lerpf(-width_m * 0.46, width_m * 0.46, t)
		var sag := sin(t * PI) * (height_m * 0.52)
		var y := height_m - sag
		_spawn_mesh(g, mats, "Vine_%d" % i, leaf_m, Vector3(x, y, 0.0), Vector3(0.0, float(i) * 28.0, 0.0), false, true)
		if i % 2 == 1:
			_spawn_mesh(g, mats, "GarlandBloom_%d" % i, flower_m, Vector3(x, y + 0.08, 0.10), Vector3.ZERO, false, true)
			# Small 3D hanging brass bell under garland swag
			_add_rot_box(g, mats, "MiniBell_%d" % i, Vector3(x, y - 0.24, 0.0), Vector3(0.12, 0.15, 0.12), Vector3.ZERO, "wood_oak_furniture", 0.5, brass_tint, 0.0, false, true)
			_add_rot_box(g, mats, "MiniTag_%d" % i, Vector3(x, y - 0.42, 0.0), Vector3(0.07, 0.18, 0.025), Vector3.ZERO, "awning_red_cream", 0.6, Color.WHITE, 0.0, false, true)
	return g


# ---------------------------------------------------------------------------
# 13. TRUE 3D Hanging Dried Herb Bundles
# ---------------------------------------------------------------------------
static func add_3d_hanging_herbs(
	parent: Node3D,
	mats: R27Mats,
	h_name: String,
	base_pos: Vector3,
	width_m: float = 1.15,
	height_m: float = 0.85,
	yaw_deg: float = 0.0
) -> Node3D:
	var g := Node3D.new()
	g.name = h_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)

	var bar_y := height_m * 0.88
	_add_rot_box(g, mats, "DryRack", Vector3(0.0, bar_y, 0.0), Vector3(width_m, 0.06, 0.06), Vector3.ZERO, "timber_beam_dark", 1.0, Color.WHITE, 0.0, false, true)
	var tints := [Color(0.46, 0.78, 0.36), Color(0.74, 0.58, 0.92), Color(0.56, 0.82, 0.40), Color(0.96, 0.76, 0.36)]
	var n := 4
	for i in range(n):
		var bx := lerpf(-width_m * 0.36, width_m * 0.36, float(i) / float(n - 1))
		var h_len := (0.46 + float(i % 2) * 0.12) * (height_m / 0.85)
		var prof := [Vector2(0.11, bar_y - h_len), Vector2(0.08, bar_y - h_len * 0.5), Vector2(0.03, bar_y - 0.04)]
		_spawn_mesh(g, mats, "Bundle_%d" % i, _get_lathe_mesh(mats, prof, 6, "grass_terrace_wheat", 0.8, tints[i % tints.size()]), Vector3(bx, 0.0, 0.0), Vector3.ZERO, false, true)
	return g


# ---------------------------------------------------------------------------
# 14. TRUE 3D Toothed Brass Mechanical Elevator Cogwheel
# ---------------------------------------------------------------------------
static func add_3d_elevator_gear(
	parent: Node3D,
	mats: R27Mats,
	g_name: String,
	center_pos: Vector3, # CENTER of rotation (NOT bottom!)
	radius_m: float = 0.90,
	thick_m: float = 0.14,
	yaw_deg: float = 0.0,
	static_batch: bool = false
) -> Node3D:
	var g := Node3D.new()
	g.name = g_name
	g.position = center_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	if not static_batch:
		mats.mark_no_batch(g)

	var brass := Color(1.24, 0.98, 0.46)
	var bronze := Color(0.86, 0.66, 0.34)
	var r := radius_m

	# Central hub & axle cap (oriented along Z axis so rotate_z spins the gear!)
	var hub_m := _get_lathe_mesh(mats, [Vector2(r * 0.28, -thick_m * 0.65), Vector2(r * 0.28, thick_m * 0.65)], 10, "wood_oak_furniture", 0.8, bronze)
	_spawn_mesh(g, mats, "Hub", hub_m, Vector3.ZERO, Vector3(90.0, 0.0, 0.0), true, static_batch)

	# 6 heavy spokes + 12 outer rim segments + 12 protruding 3D gear teeth!
	for si in range(6):
		var sa := float(si) * TAU / 6.0
		_add_rot_box(g, mats, "Spoke_%d" % si, Vector3(cos(sa) * r * 0.46, sin(sa) * r * 0.46, 0.0), Vector3(r * 0.72, r * 0.14, thick_m * 0.72), Vector3(0.0, 0.0, rad_to_deg(sa)), "wood_oak_furniture", 0.8, bronze, 0.0, false, static_batch)

	var n_teeth := 12
	var rim_r := r * 0.80
	var seg_len := TAU * rim_r / float(n_teeth) * 1.12
	for ti in range(n_teeth):
		var a := float(ti) * TAU / float(n_teeth)
		var deg_a := rad_to_deg(a)
		_add_rot_box(g, mats, "Rim_%d" % ti, Vector3(cos(a) * rim_r, sin(a) * rim_r, 0.0), Vector3(r * 0.18, seg_len, thick_m), Vector3(0.0, 0.0, deg_a), "wood_oak_furniture", 0.8, brass, 0.0, true, static_batch)
		_add_rot_box(g, mats, "Tooth_%d" % ti, Vector3(cos(a) * (r * 0.98), sin(a) * (r * 0.98), 0.0), Vector3(r * 0.20, r * 0.16, thick_m * 0.92), Vector3(0.0, 0.0, deg_a), "wood_oak_furniture", 0.6, brass, 0.0, true, static_batch)
	return g


# ---------------------------------------------------------------------------
# 15. TRUE 3D Sculpted Shop Hanging Signboard (Tavern / Forge / Bakery / Alchemy)
# ---------------------------------------------------------------------------
static func add_3d_shop_sign(
	parent: Node3D,
	mats: R27Mats,
	s_name: String,
	base_pos: Vector3,
	sign_type: String,
	width_m: float = 1.15,
	height_m: float = 0.95,
	yaw_deg: float = 0.0,
	static_batch: bool = true
) -> Node3D:
	var g := Node3D.new()
	g.name = s_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)
	if not static_batch:
		mats.mark_no_batch(g)

	var iron := Color(0.28, 0.28, 0.30)
	var brass := Color(1.28, 1.04, 0.50)
	var board_h := height_m * 0.72
	var board_y := height_m * 0.42

	# Iron hanging bracket + twin chains
	_add_rot_box(g, mats, "IronBracket", Vector3(0.0, height_m * 0.92, 0.0), Vector3(width_m + 0.18, 0.07, 0.07), Vector3.ZERO, "timber_beam_dark", 1.0, iron, 0.0, false, static_batch)
	for sgn in [-1.0, 1.0]:
		_add_rot_box(g, mats, "Chain_%.0f" % sgn, Vector3(sgn * width_m * 0.36, height_m * 0.82, 0.0), Vector3(0.04, height_m * 0.18, 0.04), Vector3.ZERO, "stone_foundation", 0.6, iron, 0.0, false, static_batch)

	# Beveled dark-oak frame + warm cream signboard slab
	_add_rot_box(g, mats, "BoardFrame", Vector3(0.0, board_y, 0.0), Vector3(width_m, board_h, 0.09), Vector3.ZERO, "timber_beam_dark", 1.2, Color.WHITE, 0.0, true, static_batch)
	_add_rot_box(g, mats, "BoardFace", Vector3(0.0, board_y, 0.0), Vector3(width_m - 0.14, board_h - 0.14, 0.115), Vector3.ZERO, "plaster_timber_cream", 1.2, Color(1.04, 0.98, 0.88), 0.18, false, static_batch)

	# Raised 3D Sculpted Icon Emblem on BOTH sides of signboard!
	if sign_type == "forge":
		_add_rot_box(g, mats, "AnvilBase", Vector3(0.0, board_y - 0.10, 0.0), Vector3(width_m * 0.42, 0.16, 0.16), Vector3.ZERO, "stone_foundation", 0.8, Color(0.45, 0.48, 0.54), 0.0, false, static_batch)
		_add_rot_box(g, mats, "SwordBlade", Vector3(0.0, board_y + 0.08, 0.0), Vector3(width_m * 0.58, 0.09, 0.17), Vector3(0.0, 0.0, 32.0), "curb_stone", 0.8, Color(0.95, 0.98, 1.05), 0.0, false, static_batch)
		_add_rot_box(g, mats, "SwordGuard", Vector3(-0.14, board_y - 0.02, 0.0), Vector3(0.07, 0.24, 0.18), Vector3(0.0, 0.0, 32.0), "wood_oak_furniture", 0.6, brass, 0.0, false, static_batch)
	elif sign_type == "bakery":
		var loaf_m := _get_faceted_blob_mesh(mats, Vector3(width_m * 0.26, 0.14, 0.10), 3, 7, "plaster_warm_ochre", 0.8, Color(1.12, 0.82, 0.36))
		_spawn_mesh(g, mats, "BreadRelief", loaf_m, Vector3(0.0, board_y, 0.0), Vector3(0.0, 0.0, 12.0), false, static_batch)
		_add_rot_box(g, mats, "WheatStalk", Vector3(0.0, board_y + 0.14, 0.0), Vector3(width_m * 0.48, 0.06, 0.16), Vector3(0.0, 0.0, -14.0), "grass_terrace_wheat", 0.8, Color(1.18, 0.98, 0.44), 0.0, false, static_batch)
	elif sign_type == "alchemy":
		var flask_m := _get_faceted_blob_mesh(mats, Vector3(0.18, 0.18, 0.11), 3, 7, "plaster_sage_trim", 0.7, Color(0.42, 1.05, 0.72), 0.55)
		_spawn_mesh(g, mats, "PotionBulb", flask_m, Vector3(0.0, board_y - 0.06, 0.0), Vector3.ZERO, false, static_batch)
		_add_rot_box(g, mats, "PotionNeck", Vector3(0.0, board_y + 0.14, 0.0), Vector3(0.09, 0.14, 0.15), Vector3.ZERO, "plaster_timber_cream", 0.6, Color(0.86, 0.98, 0.94), 0.0, false, static_batch)
	else: # tavern
		_add_rot_box(g, mats, "MugIcon", Vector3(0.0, board_y - 0.03, 0.0), Vector3(0.28, 0.32, 0.17), Vector3.ZERO, "wood_oak_furniture", 0.8, brass, 0.0, false, static_batch)
		var foam_m := _get_faceted_blob_mesh(mats, Vector3(0.17, 0.10, 0.11), 3, 6, "plaster_timber_cream", 0.5, Color(1.08, 1.04, 0.96))
		_spawn_mesh(g, mats, "MugFoam", foam_m, Vector3(0.0, board_y + 0.16, 0.0), Vector3.ZERO, false, static_batch)
	return g


# ---------------------------------------------------------------------------
# 16. TRUE 3D Heraldic Wall Shield & Crossed Broadswords
# ---------------------------------------------------------------------------
static func add_3d_wall_shield(
	parent: Node3D,
	mats: R27Mats,
	w_name: String,
	base_pos: Vector3,
	width_m: float = 1.05,
	height_m: float = 1.22,
	yaw_deg: float = 0.0
) -> Node3D:
	var g := Node3D.new()
	g.name = w_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)

	var cy := height_m * 0.5
	var steel := Color(0.86, 0.90, 0.96)
	var brass := Color(1.28, 1.04, 0.48)
	# Twin crossed broadswords behind shield
	for sgn in [-1.0, 1.0]:
		_add_rot_box(g, mats, "SwordBlade_%.0f" % sgn, Vector3(0.0, cy, -0.02), Vector3(0.09, height_m * 1.18, 0.04), Vector3(0.0, 0.0, sgn * 36.0), "curb_stone", 0.8, steel, 0.0, false, true)
		_add_rot_box(g, mats, "SwordGuard_%.0f" % sgn, Vector3(-sgn * 0.24, cy + 0.32, -0.01), Vector3(0.28, 0.06, 0.06), Vector3(0.0, 0.0, sgn * 36.0), "wood_oak_furniture", 0.5, brass, 0.0, false, true)

	# Sculpted kite shield body + beveled rim + central brass boss
	_add_rot_box(g, mats, "ShieldUpper", Vector3(0.0, cy + 0.10, 0.05), Vector3(width_m * 0.66, height_m * 0.48, 0.09), Vector3.ZERO, "roof_slate_blue", 1.0, Color(0.84, 0.92, 1.05), 0.0, true, true)
	_add_rot_box(g, mats, "ShieldLower", Vector3(0.0, cy - 0.22, 0.05), Vector3(width_m * 0.44, height_m * 0.32, 0.085), Vector3(0.0, 0.0, 45.0), "roof_slate_blue", 1.0, Color(0.84, 0.92, 1.05), 0.0, false, true)
	var boss_m := _get_faceted_blob_mesh(mats, Vector3(0.14, 0.14, 0.09), 3, 8, "wood_oak_furniture", 0.6, brass)
	_spawn_mesh(g, mats, "ShieldBoss", boss_m, Vector3(0.0, cy + 0.04, 0.10), Vector3.ZERO, false, true)
	return g


# ---------------------------------------------------------------------------
# 17. TRUE 3D Harbor Crane Pulley Block & Suspended Cargo Crate
# ---------------------------------------------------------------------------
static func add_3d_crane_hoist(
	parent: Node3D,
	mats: R27Mats,
	c_name: String,
	base_pos: Vector3, # bottom of suspended crate
	height_m: float = 2.25
) -> Node3D:
	var g := Node3D.new()
	g.name = c_name
	g.position = base_pos
	parent.add_child(g)

	# Rope line + wooden pulley block + iron hook + suspended bound crate
	_add_rot_box(g, mats, "HoistRope", Vector3(0.0, height_m * 0.62, 0.0), Vector3(0.06, height_m * 0.78, 0.06), Vector3.ZERO, "wood_planks_oak", 0.8, Color(0.95, 0.84, 0.62), 0.0, false, true)
	_add_rot_box(g, mats, "PulleyBlock", Vector3(0.0, height_m * 0.94, 0.0), Vector3(0.28, 0.34, 0.22), Vector3.ZERO, "timber_beam_dark", 0.8, Color.WHITE, 0.0, false, true)
	_add_rot_box(g, mats, "CargoCrate", Vector3(0.0, 0.42, 0.0), Vector3(0.86, 0.78, 0.86), Vector3.ZERO, "market_fruit_crates", 1.4, Color.WHITE, 0.0, true, true)
	_add_rot_box(g, mats, "SlingFrameA", Vector3(0.0, 0.42, 0.0), Vector3(0.92, 0.84, 0.09), Vector3.ZERO, "timber_beam_dark", 0.8, Color(0.88, 0.76, 0.56), 0.0, false, true)
	_add_rot_box(g, mats, "SlingFrameB", Vector3(0.0, 0.42, 0.0), Vector3(0.09, 0.84, 0.92), Vector3.ZERO, "timber_beam_dark", 0.8, Color(0.88, 0.76, 0.56), 0.0, false, true)
	return g


# ---------------------------------------------------------------------------
# 18. TRUE 3D Tavern Bar Shelves with Sculpted Colored Glass Bottles & Tankards
# ---------------------------------------------------------------------------
static func add_3d_bar_bottles_cabinet(
	parent: Node3D,
	mats: R27Mats,
	base_pos: Vector3, # center-bottom of cabinet face (world coords)
	length_z: float = 8.0,
	facing_x_sign: float = -1.0 # -1 means facing West (-X) into Tavern hall
) -> Node3D:
	var g := Node3D.new()
	g.name = "Bar3DBottlesDisplay"
	g.position = base_pos
	parent.add_child(g)

	var bottle_prof := [
		Vector2(0.055, 0.0),
		Vector2(0.058, 0.16),
		Vector2(0.025, 0.24),
		Vector2(0.024, 0.31),
		Vector2(0.028, 0.33),
	]
	var jug_prof := [
		Vector2(0.062, 0.0),
		Vector2(0.082, 0.11),
		Vector2(0.040, 0.21),
		Vector2(0.036, 0.26),
	]
	var palette := [
		Color(0.24, 0.38, 0.24), # deep olive wine
		Color(0.68, 0.44, 0.16), # warm amber whiskey
		Color(0.46, 0.16, 0.18), # deep burgundy port
		Color(0.24, 0.34, 0.48), # muted slate-cobalt glass
		Color(0.72, 0.62, 0.48), # warm stoneware jug
	]

	var shelf_ys := [1.12, 1.66, 2.20, 2.74]
	for si in range(shelf_ys.size()):
		var sy: float = shelf_ys[si]
		# Real protruding 3D oak shelf plank
		_add_rot_box(g, mats, "ShelfPlank_%d" % si, Vector3(facing_x_sign * 0.16, sy - 0.03, 0.0), Vector3(0.36, 0.06, length_z), Vector3.ZERO, "wood_oak_furniture", 2.0, Color(0.94, 0.84, 0.72), 0.0, false, true)
		var n_items := 20
		for bi in range(n_items):
			var bz := lerpf(-length_z * 0.45, length_z * 0.45, float(bi) / float(n_items - 1))
			if (bi + si * 3) % 7 == 0:
				continue # natural rhythmic spacing
			var tint: Color = palette[(bi * 3 + si * 2) % palette.size()] as Color
			var em := 0.0
			var prof := jug_prof if ((bi + si) % 5 == 0) else bottle_prof
			var b_m := _get_lathe_mesh(mats, prof, 6, "plaster_timber_cream", 0.5, tint, em)
			var bx := facing_x_sign * (0.14 + float((bi + si) % 2) * 0.06)
			_spawn_mesh(g, mats, "Bot_%d_%d" % [si, bi], b_m, Vector3(bx, sy, bz), Vector3.ZERO, false, true)
	return g


# ---------------------------------------------------------------------------
# 19. TRUE 3D Bookshelf Relief (3D Shelves + Colorful Leather Books & Scrolls)
# ---------------------------------------------------------------------------
static func add_3d_bookshelf_books(
	parent: Node3D,
	mats: R27Mats,
	s_name: String,
	front_center: Vector3, # center of bookshelf front face
	width_m: float,
	height_m: float,
	facing_yaw_deg: float = 0.0 # 0 = facing +Z, -90 = facing -X
) -> Node3D:
	var g := Node3D.new()
	g.name = s_name
	g.position = front_center
	g.rotation_degrees.y = facing_yaw_deg
	parent.add_child(g)

	var book_tints := [
		Color(0.84, 0.30, 0.26), # crimson leather
		Color(0.28, 0.54, 0.78), # navy tome
		Color(0.36, 0.68, 0.40), # forest ledger
		Color(0.98, 0.78, 0.34), # ochre scroll case
		Color(0.68, 0.44, 0.30), # walnut volume
		Color(0.96, 0.90, 0.76), # parchment roll
	]
	var n_rows := maxi(3, int(floor(height_m / 0.58)))
	var y_bot := -height_m * 0.44
	var y_top := height_m * 0.42
	for ri in range(n_rows):
		var ry := lerpf(y_bot, y_top, float(ri) / float(maxi(1, n_rows - 1)))
		_add_rot_box(g, mats, "RowShelf_%d" % ri, Vector3(0.0, ry - 0.025, 0.06), Vector3(width_m, 0.05, 0.22), Vector3.ZERO, "wood_oak_furniture", 1.5, Color(0.90, 0.78, 0.64), 0.0, false, true)
		var cursor_x := -width_m * 0.44
		var bi := 0
		while cursor_x < width_m * 0.42:
			var bw := 0.075 + float((bi + ri) % 3) * 0.025
			var bh := 0.26 + float((bi * 2 + ri) % 4) * 0.045
			var bd := 0.16 + float((bi + ri) % 2) * 0.03
			var lean := (12.0 if ((bi + ri) % 7 == 5) else 0.0)
			var col: Color = book_tints[(bi * 5 + ri * 3) % book_tints.size()] as Color
			_add_rot_box(g, mats, "Bk_%d_%d" % [ri, bi], Vector3(cursor_x + bw * 0.5, ry + bh * 0.5, 0.06), Vector3(bw, bh, bd), Vector3(0.0, 0.0, lean), "plaster_timber_cream", 0.8, col, 0.0, false, true)
			cursor_x += bw + (0.045 if ((bi + ri) % 5 == 0) else 0.012)
			bi += 1
	return g


# ---------------------------------------------------------------------------
# 20. TRUE 3D Hearth Logs, Glowing Embers & Volumetric Pixel Flame Plumes
# ---------------------------------------------------------------------------
static func add_3d_hearth_fire(
	parent: Node3D,
	mats: R27Mats,
	f_name: String,
	base_pos: Vector3,
	scale_m: float = 1.0,
	yaw_deg: float = 0.0
) -> Node3D:
	var g := Node3D.new()
	g.name = f_name
	g.position = base_pos
	g.rotation_degrees.y = yaw_deg
	parent.add_child(g)

	var s := scale_m
	# Crossed 3D charred oak logs (static)
	_add_rot_box(g, mats, "LogA", Vector3(0.0, 0.10 * s, 0.0), Vector3(0.82 * s, 0.16 * s, 0.16 * s), Vector3(0.0, 16.0, 6.0), "timber_beam_dark", 1.0, Color(0.36, 0.20, 0.12), 0.0, false, true)
	_add_rot_box(g, mats, "LogB", Vector3(0.0, 0.14 * s, 0.04 * s), Vector3(0.76 * s, 0.15 * s, 0.15 * s), Vector3(0.0, -22.0, -8.0), "timber_beam_dark", 1.0, Color(0.32, 0.18, 0.11), 0.0, false, true)
	# Glowing 3D coal bed
	var ember_m := _get_faceted_blob_mesh(mats, Vector3(0.38 * s, 0.10 * s, 0.24 * s), 3, 7, "hearth_brick_stone", 0.8, Color(1.18, 0.42, 0.12), 1.45)
	_spawn_mesh(g, mats, "EmberBed", ember_m, Vector3(0.0, 0.08 * s, 0.0), Vector3.ZERO, false, true)

	# Animated 3D volumetric flame cluster (returned so builder pulses scale cleanly!)
	var flame_root := Node3D.new()
	flame_root.name = "FlamePlumes3D"
	flame_root.position = Vector3(0.0, 0.16 * s, 0.0)
	g.add_child(flame_root)
	mats.mark_no_batch(flame_root)

	var outer_prof := [Vector2(0.28 * s, 0.0), Vector2(0.32 * s, 0.22 * s), Vector2(0.18 * s, 0.56 * s), Vector2(0.02, 0.82 * s)]
	var inner_prof := [Vector2(0.16 * s, 0.0), Vector2(0.18 * s, 0.18 * s), Vector2(0.09 * s, 0.42 * s), Vector2(0.01, 0.58 * s)]
	var side_prof := [Vector2(0.16 * s, 0.0), Vector2(0.14 * s, 0.24 * s), Vector2(0.02, 0.50 * s)]
	_spawn_mesh(flame_root, mats, "FlameOuter", _get_lathe_mesh(mats, outer_prof, 6, "plaster_warm_ochre", 0.6, Color(1.18, 0.52, 0.12), 1.85), Vector3.ZERO, Vector3.ZERO, false, false)
	_spawn_mesh(flame_root, mats, "FlameInner", _get_lathe_mesh(mats, inner_prof, 6, "plaster_timber_cream", 0.5, Color(1.24, 0.94, 0.36), 2.15), Vector3(0.0, 0.04 * s, 0.04 * s), Vector3.ZERO, false, false)
	_spawn_mesh(flame_root, mats, "FlameSideL", _get_lathe_mesh(mats, side_prof, 5, "plaster_warm_ochre", 0.5, Color(1.15, 0.64, 0.18), 1.75), Vector3(-0.22 * s, 0.0, 0.02 * s), Vector3(0.0, 0.0, 12.0), false, false)
	_spawn_mesh(flame_root, mats, "FlameSideR", _get_lathe_mesh(mats, side_prof, 5, "plaster_warm_ochre", 0.5, Color(1.15, 0.64, 0.18), 1.75), Vector3(0.21 * s, 0.0, -0.02 * s), Vector3(0.0, 0.0, -14.0), false, false)
	return flame_root


# ---------------------------------------------------------------------------
# 21. TRUE 3D Volumetric Waterfall Mist & Foam Cluster (No Black-Outline Cards!)
# ---------------------------------------------------------------------------
static func add_3d_mist_cluster(
	parent: Node3D,
	mats: R27Mats,
	m_name: String,
	center_pos: Vector3,
	scale_m: float = 1.0
) -> Node3D:
	var g := Node3D.new()
	g.name = m_name
	g.position = center_pos
	parent.add_child(g)
	mats.mark_no_batch(g)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.90, 0.98, 1.0, 0.42)
	mat.emission_enabled = true
	mat.emission = Color(0.76, 0.95, 1.0)
	mat.emission_energy_multiplier = 0.28
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.95
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	var specs := [
		[Vector3(0.0, 0.0, 0.0), Vector3(0.95, 0.55, 0.85) * scale_m],
		[Vector3(-0.55 * scale_m, 0.12 * scale_m, 0.22 * scale_m), Vector3(0.68, 0.42, 0.62) * scale_m],
		[Vector3(0.58 * scale_m, 0.08 * scale_m, -0.18 * scale_m), Vector3(0.72, 0.45, 0.64) * scale_m],
		[Vector3(0.08 * scale_m, 0.34 * scale_m, 0.05 * scale_m), Vector3(0.58, 0.38, 0.52) * scale_m],
	]
	for si in range(specs.size()):
		var sm := SphereMesh.new()
		sm.radial_segments = 8
		sm.rings = 4
		sm.radius = 1.0
		sm.height = 2.0
		sm.material = mat
		var mi := MeshInstance3D.new()
		mi.name = "Puff_%d" % si
		mi.mesh = sm
		mi.position = specs[si][0] as Vector3
		mi.scale = specs[si][1] as Vector3
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		g.add_child(mi)
	return g


# ---------------------------------------------------------------------------
# Round 27 Next-Gen Blender Sculpted Foliage, Rocks, Architectural Accents & Interior Hero Props
# ---------------------------------------------------------------------------
static func add_3d_pine_tall(
	parent: Node3D,
	mats: R27Mats,
	pname: String,
	pos: Vector3,
	scale_f: float = 1.0,
	yaw_deg: float = 0.0,
	foliage_tint: Color = Color(0.42, 0.64, 0.38)
) -> Node3D:
	var ov := {
		"mat_pine_bark": mats.get_world_mat("timber_beam_dark", Vector2(1.0, 2.0), Color(0.72, 0.58, 0.46), false, false),
		"mat_pine_foliage": mats.get_world_mat("grass_terrace_wheat", Vector2(2.0, 2.0), foliage_tint, false, true),
	}
	return mats.add_r27_glb_instance(parent, pname, "pine_tree_tall.glb", pos, Vector3.ONE * scale_f, yaw_deg, ov, true, false)


static func add_3d_pine_cluster(
	parent: Node3D,
	mats: R27Mats,
	pname: String,
	pos: Vector3,
	scale_f: float = 1.0,
	yaw_deg: float = 0.0,
	foliage_tint: Color = Color(0.40, 0.62, 0.36)
) -> Node3D:
	var ov := {
		"mat_pine_bark": mats.get_world_mat("timber_beam_dark", Vector2(1.0, 2.0), Color(0.72, 0.58, 0.46), false, false),
		"mat_pine_foliage": mats.get_world_mat("grass_terrace_wheat", Vector2(2.0, 2.0), foliage_tint, false, true),
	}
	return mats.add_r27_glb_instance(parent, pname, "pine_tree_cluster.glb", pos, Vector3.ONE * scale_f, yaw_deg, ov, true, false)


static func add_3d_oak_organic(
	parent: Node3D,
	mats: R27Mats,
	pname: String,
	pos: Vector3,
	scale_f: float = 1.0,
	yaw_deg: float = 0.0,
	foliage_tint: Color = Color(0.70, 0.92, 0.56)
) -> Node3D:
	var ov := {
		"mat_pine_bark": mats.get_world_mat("timber_beam_dark", Vector2(1.2, 2.0), Color(0.78, 0.62, 0.48), false, false),
		"mat_oak_foliage": mats.get_world_mat("grass_terrace_wheat", Vector2(2.2, 2.2), foliage_tint, false, true),
	}
	return mats.add_r27_glb_instance(parent, pname, "oak_tree_organic.glb", pos, Vector3.ONE * scale_f, yaw_deg, ov, true, false)


static func add_3d_river_boulder(
	parent: Node3D,
	mats: R27Mats,
	pname: String,
	pos: Vector3,
	scale_v: Vector3 = Vector3.ONE,
	yaw_deg: float = 0.0,
	large: bool = false,
	wet_y: float = 1.8
) -> Node3D:
	var fn := "river_boulder_b.glb" if large else "river_boulder_a.glb"
	var tri := mats.get_triplanar_cliff_mat(0.66, Color(0.86, 0.88, 0.90), Color(0.56, 0.76, 0.42), wet_y, 0.0, Color(0.45, 0.58, 0.72), 0.28)
	return mats.add_r27_glb_instance(parent, pname, fn, pos, scale_v, yaw_deg, {"_all": tri}, true, false)


static func add_3d_cliff_vine(
	parent: Node3D,
	mats: R27Mats,
	pname: String,
	pos: Vector3,
	scale_v: Vector3 = Vector3.ONE,
	yaw_deg: float = 0.0,
	vine_tint: Color = Color(0.46, 0.74, 0.38)
) -> Node3D:
	var ov := {
		"mat_vine_leaf": mats.get_world_mat("grass_terrace_wheat", Vector2(1.5, 2.5), vine_tint, false, true),
	}
	return mats.add_r27_glb_instance(parent, pname, "cliff_vine_drape.glb", pos, scale_v, yaw_deg, ov, false, false)


static func add_3d_roof_dormer(
	parent: Node3D,
	mats: R27Mats,
	pname: String,
	pos: Vector3,
	yaw_deg: float = 0.0,
	scale_f: float = 1.0,
	roof_tex: String = "roof_slate_blue",
	wall_tex: String = "plaster_timber_cream"
) -> Node3D:
	var rk := roof_tex.trim_suffix(".png")
	if rk == "roof_terracotta_tile":
		rk = "roof_terracotta"
	var wk := wall_tex.trim_suffix(".png")
	var glass_mat := mats.get_world_mat("window_warm_leaded", Vector2.ONE, Color(1.18, 1.04, 0.80), false, false, 0.85, Color(1.0, 0.76, 0.36))
	var ov := {
		"mat_dormer_wall": mats.get_world_mat(wk, Vector2(1.0, 1.0), Color(0.96, 0.92, 0.86), false, false),
		"mat_dormer_roof": mats.get_world_mat(rk, Vector2(1.5, 1.5), Color(0.92, 0.92, 0.96), false, false),
		"mat_dormer_glass": glass_mat,
	}
	return mats.add_r27_glb_instance(parent, pname, "roof_dormer_euro.glb", pos, Vector3.ONE * scale_f, yaw_deg, ov, true, false)


static func add_3d_conical_turret(
	parent: Node3D,
	mats: R27Mats,
	pname: String,
	pos: Vector3,
	scale_v: Vector3 = Vector3.ONE,
	yaw_deg: float = 0.0,
	roof_tex: String = "roof_slate_blue",
	roof_tint: Color = Color(0.92, 0.95, 1.0)
) -> Node3D:
	var rk := roof_tex.trim_suffix(".png")
	if rk == "roof_terracotta_tile":
		rk = "roof_terracotta"
	var ov := {
		"mat_turret_roof": mats.get_world_mat(rk, Vector2(2.5, 2.0), roof_tint, false, false),
		"mat_turret_finial": mats.get_world_mat("wood_oak_furniture", Vector2.ONE, Color(1.22, 0.96, 0.44), false, false, 0.14, Color(1.0, 0.82, 0.42)),
	}
	return mats.add_r27_glb_instance(parent, pname, "conical_turret_roof.glb", pos, scale_v, yaw_deg, ov, true, false)


static func add_3d_wrought_chandelier(
	parent: Node3D,
	mats: R27Mats,
	pname: String,
	ceiling_pos: Vector3,
	drop_h: float = 1.75,
	radius_m: float = 1.40,
	with_light: bool = true,
	light_energy: float = 2.6,
	light_range: float = 14.0,
	static_batch: bool = false
) -> Node3D:
	var root := Node3D.new()
	root.name = pname
	root.position = ceiling_pos
	parent.add_child(root)
	if not static_batch:
		mats.mark_no_batch(root)

	var iron_col := Color(0.28, 0.30, 0.35)
	var brass_col := Color(1.18, 0.92, 0.44)
	var wax_col := Color(1.04, 0.96, 0.80)
	var flame_col := Color(1.05, 0.84, 0.46)

	_add_rot_box(root, mats, "MainChain", Vector3(0.0, -drop_h * 0.5, 0.0), Vector3(0.08, drop_h, 0.08), Vector3.ZERO, "curb_stone", 1.0, iron_col, 0.0, false, static_batch)
	_add_rot_box(root, mats, "CrownHub", Vector3(0.0, -drop_h, 0.0), Vector3(0.28, 0.22, 0.28), Vector3.ZERO, "wood_oak_furniture", 1.0, brass_col, 0.0, false, static_batch)

	var ring_y := -drop_h
	var segs := 12
	var seg_len := (TAU * radius_m / float(segs)) * 1.08
	for i in range(segs):
		var a := (float(i) + 0.5) * TAU / float(segs)
		var rpos := Vector3(cos(a) * radius_m, ring_y, sin(a) * radius_m)
		_add_rot_box(root, mats, "Ring_%d" % i, rpos, Vector3(0.10, 0.14, seg_len), Vector3(0.0, -rad_to_deg(a), 0.0), "curb_stone", 1.0, iron_col, 0.0, false, static_batch)

	for j in range(4):
		var a := float(j) * PI * 0.5 + PI * 0.25
		var mid := Vector3(cos(a) * radius_m * 0.5, ring_y, sin(a) * radius_m * 0.5)
		_add_rot_box(root, mats, "Spoke_%d" % j, mid, Vector3(radius_m, 0.06, 0.06), Vector3(0.0, -rad_to_deg(a), 0.0), "curb_stone", 1.0, iron_col, 0.0, false, static_batch)
		var c_mid := Vector3(cos(a) * radius_m * 0.48, -drop_h * 0.54, sin(a) * radius_m * 0.48)
		var tilt := rad_to_deg(atan2(radius_m * 0.85, drop_h * 0.88))
		_add_rot_box(root, mats, "GuyChain_%d" % j, c_mid, Vector3(0.04, sqrt(radius_m * radius_m + drop_h * drop_h) * 0.90, 0.04), Vector3(0.0, -rad_to_deg(a), tilt), "curb_stone", 1.0, iron_col, 0.0, false, static_batch)

	for c in range(8):
		var ca := float(c) * TAU / 8.0
		var cp := Vector3(cos(ca) * (radius_m + 0.04), ring_y + 0.16, sin(ca) * (radius_m + 0.04))
		_add_rot_box(root, mats, "Cup_%d" % c, cp + Vector3(0.0, -0.06, 0.0), Vector3(0.14, 0.04, 0.14), Vector3.ZERO, "wood_oak_furniture", 1.0, brass_col, 0.0, false, static_batch)
		_add_rot_box(root, mats, "Candle_%d" % c, cp + Vector3(0.0, 0.08, 0.0), Vector3(0.065, 0.22, 0.065), Vector3.ZERO, "plaster_timber_cream", 1.0, wax_col, 0.0, false, static_batch)
		_add_rot_box(root, mats, "Flame_%d" % c, cp + Vector3(0.0, 0.23, 0.0), Vector3(0.048, 0.095, 0.048), Vector3(0.0, 45.0, 0.0), "plaster_timber_cream", 1.0, flame_col, 1.65, false, static_batch)

	if with_light:
		var l := OmniLight3D.new()
		l.name = "ChandelierLight"
		l.position = Vector3(0.0, ring_y - 0.15, 0.0)
		l.light_color = Color("#FFAF52")
		l.light_energy = light_energy
		l.omni_range = light_range
		l.omni_attenuation = 1.35
		l.shadow_enabled = false
		root.add_child(l)
	return root


static func add_3d_hearth_kettle(
	parent: Node3D,
	mats: R27Mats,
	pname: String,
	pos: Vector3,
	static_batch: bool = true
) -> Node3D:
	var root := Node3D.new()
	root.name = pname
	root.position = pos
	parent.add_child(root)
	if not static_batch:
		mats.mark_no_batch(root)

	_add_rot_box(root, mats, "HookBar", Vector3(0.0, 1.35, 0.0), Vector3(1.15, 0.07, 0.07), Vector3.ZERO, "curb_stone", 1.0, Color(0.28, 0.30, 0.34), 0.0, false, static_batch)
	_add_rot_box(root, mats, "HookChain", Vector3(0.0, 1.02, 0.0), Vector3(0.05, 0.66, 0.05), Vector3.ZERO, "curb_stone", 1.0, Color(0.28, 0.30, 0.34), 0.0, false, static_batch)
	var pot_prof: Array = [
		Vector2(0.0, 0.0),
		Vector2(0.26, 0.02),
		Vector2(0.36, 0.18),
		Vector2(0.34, 0.38),
		Vector2(0.28, 0.46),
		Vector2(0.32, 0.50),
	]
	var pot_mesh := _get_lathe_mesh(mats, pot_prof, 10, "curb_stone", 0.9, Color(0.24, 0.25, 0.30), 0.0, true, true)
	_spawn_mesh(root, mats, "Cauldron", pot_mesh, Vector3(0.0, 0.34, 0.0), Vector3.ZERO, true, static_batch)
	_add_rot_box(root, mats, "LidKnob", Vector3(0.0, 0.84, 0.0), Vector3(0.22, 0.06, 0.22), Vector3.ZERO, "wood_oak_furniture", 1.0, Color(1.05, 0.66, 0.34), 0.0, false, static_batch)
	return root


static func add_3d_clothesline(
	parent: Node3D,
	mats: R27Mats,
	pname: String,
	p_start: Vector3,
	p_end: Vector3,
	sag_m: float = 0.52,
	seed_val: int = 1,
	static_batch: bool = true
) -> Node3D:
	var root := Node3D.new()
	root.name = pname
	parent.add_child(root)
	if not static_batch:
		mats.mark_no_batch(root)

	var cloth_colors: Array[Color] = [
		Color(0.95, 0.88, 0.74),
		Color(0.78, 0.32, 0.28),
		Color(0.32, 0.54, 0.78),
		Color(0.88, 0.70, 0.32),
		Color(0.46, 0.66, 0.44),
		Color(0.86, 0.52, 0.36),
	]
	var segs := 8
	var span_v := p_end - p_start
	var line_yaw := rad_to_deg(atan2(span_v.x, span_v.z))
	for i in range(segs):
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var a := p_start.lerp(p_end, t0) - Vector3(0.0, sin(t0 * PI) * sag_m, 0.0)
		var b := p_start.lerp(p_end, t1) - Vector3(0.0, sin(t1 * PI) * sag_m, 0.0)
		var mid := (a + b) * 0.5
		var seg_d := b - a
		var slen := seg_d.length()
		var pitch := rad_to_deg(atan2(-seg_d.y, maxf(0.01, Vector2(seg_d.x, seg_d.z).length())))
		_add_rot_box(root, mats, "Rope_%d" % i, mid, Vector3(0.035, 0.035, slen + 0.04), Vector3(pitch, line_yaw, 0.0), "wood_planks_oak", 1.0, Color(0.64, 0.54, 0.38), 0.0, false, static_batch)

	var cloth_count := 6
	for ci in range(cloth_count):
		var tc := (float(ci) + 0.75) / float(cloth_count + 0.5)
		var anchor := p_start.lerp(p_end, tc) - Vector3(0.0, sin(tc * PI) * sag_m, 0.0)
		var cw := 0.52 + float((ci * 7 + seed_val) % 4) * 0.11
		var ch := 0.62 + float((ci * 5 + seed_val) % 3) * 0.16
		var col: Color = cloth_colors[(ci + seed_val) % cloth_colors.size()] as Color
		var swing := sin(float(ci * 2 + seed_val)) * 12.0
		_add_rot_box(root, mats, "Cloth_%d" % ci, anchor + Vector3(0.0, -ch * 0.5 - 0.03, 0.0), Vector3(0.04, ch, cw), Vector3(0.0, line_yaw + swing, 0.0), "sail_cloth_cream", 1.2, col, 0.0, false, static_batch)
	return root
