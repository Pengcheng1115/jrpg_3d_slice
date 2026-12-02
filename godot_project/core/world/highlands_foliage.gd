extends RefCounted

## Helper for HighlandsBuilder: MultiMesh grass/wheat/clover/windbell flowers,
## road/plaza edge skirts & pebbles, R36 northern skyline, and R37 perimeter trees.
## NOTE: Intentionally omits `class_name` to prevent cyclic preloads.

const _Props3D := preload("res://core/world/prop_3d_library.gd")
const _Trees3D := preload("res://core/world/tree_3d_library.gd")
const _Kit30 := preload("res://core/world/building_kit_r30.gd")

var _h: Node = null


func _init(host: Node = null) -> void:
	_h = host


func _build_outskirts_foliage_and_trees() -> void:
	var g: Node3D = _h._make_group("Outskirts_FoliageAndTrees")

	# 28 carefully spaced trees (>= 6.0m clear of highway, camp, brook bridge, vista, chests, and all 9 monster loops!)
	var tree_specs: Array[Array] = [
		# East Brook Woods - West Bank (varied olive-pine, sage-cypress, autumn-ochre oak, dark cedar)
		["pine_tall",    Vector3(30.5, _h.BASE_Y, -162.0), 1.08,  18.0, Color(0.80, 0.86, 0.74)],
		["oak_organic",  Vector3(37.5, _h.BASE_Y, -160.5), 1.14, -42.0, Color(0.96, 0.90, 0.72)],
		["pine_cluster", Vector3(33.5, _h.BASE_Y, -172.0), 0.94,  64.0, Color(0.74, 0.82, 0.70)],
		["cypress",      Vector3(42.5, _h.BASE_Y, -175.5), 1.18,  12.0, Color(0.76, 0.84, 0.72)],
		["oak_organic",  Vector3(28.0, _h.BASE_Y, -216.0), 1.04, 118.0, Color(1.00, 0.92, 0.70)],
		["pine_tall",    Vector3(39.5, _h.BASE_Y, -220.0), 1.22, -75.0, Color(0.82, 0.86, 0.75)],
		["pine_cluster", Vector3(24.5, _h.BASE_Y, -228.5), 0.88,  34.0, Color(0.74, 0.80, 0.68)],
		["pine_tall",    Vector3(41.0, _h.BASE_Y, -234.0), 1.12, 145.0, Color(0.84, 0.88, 0.76)],
		# East Brook Woods - East Bank
		["pine_tall",    Vector3(72.0, _h.BASE_Y, -160.5), 1.16, -28.0, Color(0.78, 0.84, 0.72)],
		["oak_organic",  Vector3(81.0, _h.BASE_Y, -166.0), 1.06,  82.0, Color(0.96, 0.91, 0.74)],
		["pine_cluster", Vector3(62.5, _h.BASE_Y, -175.0), 0.92, -110.0, Color(0.74, 0.82, 0.69)],
		["pine_tall",    Vector3(76.5, _h.BASE_Y, -178.0), 1.24,  46.0, Color(0.82, 0.87, 0.74)],
		["cypress",      Vector3(83.0, _h.BASE_Y, -189.0), 1.14,  15.0, Color(0.76, 0.84, 0.72)],
		["oak_organic",  Vector3(66.0, _h.BASE_Y, -188.5), 1.02, -64.0, Color(1.00, 0.91, 0.70)],
		["pine_tall",    Vector3(82.0, _h.BASE_Y, -206.0), 1.18, 130.0, Color(0.80, 0.85, 0.74)],
		["pine_cluster", Vector3(83.0, _h.BASE_Y, -224.0), 0.98, -45.0, Color(0.74, 0.81, 0.69)],
		["pine_tall",    Vector3(61.0, _h.BASE_Y, -236.0), 1.20,  92.0, Color(0.82, 0.87, 0.75)],
		["oak_organic",  Vector3(76.5, _h.BASE_Y, -238.0), 1.08,  24.0, Color(0.98, 0.90, 0.72)],
		["pine_tall",    Vector3(67.0, 11.60, -255.0),  1.15, -35.0, Color(0.80, 0.86, 0.74)],
		["pine_cluster", Vector3(45.0, 11.60, -254.0),  0.96,  72.0, Color(0.75, 0.82, 0.70)],
		# West Outskirts & Ruins Flanking Woods (organic staggered Mediterranean cluster visible from cam04)
		["oak_organic",  Vector3(-25.0, _h.BASE_Y, -159.8), 1.12,  42.0, Color(0.98, 0.91, 0.72)],
		["cypress",      Vector3( 19.6, _h.BASE_Y, -158.8), 1.20, -28.0, Color(0.76, 0.84, 0.72)],
		["oak_organic",  Vector3(-32.5, _h.BASE_Y, -162.4), 0.96,  54.0, Color(0.96, 0.89, 0.70)],
		["pine_tall",    Vector3(-47.0, _h.BASE_Y, -159.0), 1.18, -18.0, Color(0.78, 0.85, 0.73)],
		["pine_cluster", Vector3(-68.0, _h.BASE_Y, -159.5), 0.94, 112.0, Color(0.74, 0.82, 0.69)],
		["oak_organic",  Vector3(-81.0, _h.BASE_Y, -168.0), 1.16, -78.0, Color(0.98, 0.90, 0.72)],
		["cypress",      Vector3(-28.0, _h.RUINS_Y, -244.5), 1.12, 26.0, Color(0.76, 0.84, 0.72)],
		["oak_organic",  Vector3( 31.0, _h.RUINS_Y, -249.5), 1.24, -44.0, Color(0.97, 0.91, 0.73)],
		["pine_cluster", Vector3(-27.5, _h.RUINS_Y, -265.0), 0.96, 65.0, Color(0.74, 0.81, 0.69)],
		["pine_tall",    Vector3( 30.5, _h.RUINS_Y, -269.5), 1.26, -58.0, Color(0.80, 0.86, 0.74)],
		# NW Meadow Ridge behind Upper Wheat Terrace (blends NW ridge naturally into meadow & pines!)
		["pine_tall",    Vector3(-74.0, 12.60, -256.5), 1.16, 22.0, Color(0.80, 0.86, 0.74)],
		["oak_organic",  Vector3(-56.0, 12.60, -258.0), 1.12, -48.0, Color(0.98, 0.91, 0.72)],
		["pine_cluster", Vector3(-43.0, 12.60, -263.0), 0.96, 78.0, Color(0.74, 0.82, 0.69)],
		["pine_tall",    Vector3(-68.0, 12.60, -271.5), 1.20, -15.0, Color(0.82, 0.87, 0.75)],
		["oak_organic",  Vector3(-50.0, 12.60, -274.5), 1.04, 112.0, Color(0.98, 0.90, 0.72)],
		# North Pass Alpine Canyon Pines flanking the frontier gateway (staggered scale & placement)
		["pine_tall",    Vector3(-16.2, _h.PASS_Y + 2.08, -278.0), 1.08, -28.0, Color(0.76, 0.84, 0.72)],
		["pine_cluster", Vector3(-14.8, _h.PASS_Y + 2.08, -286.0), 0.96, 54.0, Color(0.74, 0.81, 0.70)],
		["cypress",      Vector3(-28.5, _h.PASS_Y, -283.0), 1.16, 18.0, Color(0.76, 0.84, 0.72)],
		["pine_tall",    Vector3( 15.0, _h.PASS_Y + 2.08, -281.5), 1.26, 36.0, Color(0.80, 0.86, 0.74)],
		["pine_cluster", Vector3( 16.2, _h.PASS_Y + 2.08, -289.5), 1.14, -48.0, Color(0.75, 0.82, 0.70)],
		["oak_organic",  Vector3( 26.5, _h.PASS_Y, -285.5), 1.18, -24.0, Color(0.96, 0.90, 0.73)],
	]
	for ti in range(tree_specs.size()):
		var ts: Array = tree_specs[ti]
		var kind: String = str(ts[0])
		var tp: Vector3 = ts[1] as Vector3
		var sc: float = float(ts[2])
		var yaw: float = float(ts[3])
		var tint: Color = ts[4] as Color
		var tn: Node3D
		if kind == "pine_tall":
			tn = _Trees3D.add_3d_pine_tall(g, _h._mats, "OutskirtsTree_%d" % ti, tp, sc, yaw, tint)
		elif kind == "pine_cluster":
			tn = _Trees3D.add_3d_pine_cluster(g, _h._mats, "OutskirtsTree_%d" % ti, tp, sc, yaw, tint)
		elif kind == "cypress":
			tn = _Trees3D.add_3d_cypress(g, _h._mats, "OutskirtsTree_%d" % ti, tp, sc, yaw, tint)
		else:
			tn = _Trees3D.add_3d_oak_organic(g, _h._mats, "OutskirtsTree_%d" % ti, tp, sc, yaw, tint)
		_h._upgrade_foliage_to_r29_low_sway(tn)
		_h._record_audit("outskirts_tree_%d" % ti, "tree", tp, Vector3(1.2, 5.0, 1.2), tp.y, tn)
	_h._tree_count = tree_specs.size()

	# Build ~3,200 chunked 3D swaying golden wheat stalks strictly inside wheat beds
	_build_outskirts_wheat_multimesh(g)

	# Build ~2,800 chunked 3D meadow grass & wildflower tufts
	_build_outskirts_grass_multimesh(g)


func _is_wheat_spot_excluded(x: float, z: float) -> bool:
	if z > -163.0 or x > -38.5:
		return true
	# Keep ramps, retaining walls, mill pad, miller & wheat chest clear
	if z >= -204.2 and z <= -195.8 and x >= -38.5:
		return true
	if z >= -233.6 and z <= -225.4 and x >= -52.5 and x <= -41.5:
		return true
	if Vector2(x, z).distance_to(Vector2(-58.0, -208.0)) < 5.6:
		return true
	if Vector2(x, z).distance_to(Vector2(-52.0, -203.0)) < 2.2:
		return true
	if Vector2(x, z).distance_to(Vector2(-65.5, -206.0)) < 2.0:
		return true
	if absf(x + 51.0) < 1.2 and z <= -215.5:
		return true
	if absf(z + 216.0) < 1.2 and x <= -50.5:
		return true
	if absf(z + 184.0) < 1.2:
		return true
	return false


func _build_outskirts_wheat_multimesh(parent: Node3D) -> void:
	var tr_cfg: Dictionary = _h._contract.get("terrain_relief", {}) as Dictionary
	var target_wheat: int = clampi(int(tr_cfg.get("outskirts_wheat_tufts", 3200)), 2800, 3600)

	var beds: Array[Dictionary] = [
		{"x0": -83.5, "x1": -42.0, "z0": -181.5, "z1": -164.8, "y": _h.BASE_Y, "w": 0.22},
		{"x0": -83.5, "x1": -39.5, "z0": -213.8, "z1": -186.2, "y": _h.WHEAT_T1_Y, "w": 0.44},
		{"x0": -49.5, "x1": -39.5, "z0": -245.5, "z1": -217.0, "y": _h.WHEAT_T1_Y, "w": 0.12},
		{"x0": -83.5, "x1": -53.2, "z0": -245.5, "z1": -218.2, "y": _h.WHEAT_T2_Y, "w": 0.22},
	]
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 340911

	var xfs: Array[Transform3D] = []
	var customs: Array[Color] = []
	for bed in beds:
		var quota: int = int(round(float(target_wheat) * float(bed["w"])))
		var placed: int = 0
		var tries: int = 0
		while placed < quota and tries < quota * 6:
			tries += 1
			var wx: float = rng.randf_range(float(bed["x0"]), float(bed["x1"]))
			var wz: float = rng.randf_range(float(bed["z0"]), float(bed["z1"]))
			if _is_wheat_spot_excluded(wx, wz):
				continue
			# Plant in organic agricultural furrows along X
			var furrow_z: float = snappedf(wz, 0.85) + rng.randf_range(-0.18, 0.18)
			if _is_wheat_spot_excluded(wx, furrow_z):
				continue
			var wy: float = float(bed["y"])
			var sxz: float = rng.randf_range(0.90, 1.24)
			var sy: float = rng.randf_range(0.86, 1.18)
			var b: Basis = Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis(Vector3.RIGHT, deg_to_rad(rng.randf_range(-5.0, 5.0)))
			b = b.scaled(Vector3(sxz, sy, sxz))
			xfs.append(Transform3D(b, Vector3(wx, wy, furrow_z)))
			customs.append(Color(rng.randf(), rng.randf(), 0.0, rng.randf()))
			placed += 1

	var wheat_mesh: ArrayMesh = _build_wheat_clump_mesh()
	var wheat_mat: Material = _resolve_wheat_material()
	_spawn_chunked_multimeshes(parent, "R34_OutskirtsWheat3D_MMI", wheat_mesh, wheat_mat, xfs, customs, 26.0, 62.0)
	_h._wheat_tuft_count = xfs.size()


func _build_wheat_clump_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var angles: Array[float] = [0.0, 120.0, 240.0]
	var heights: Array[float] = [0.80, 0.74, 0.86]
	var leans: Array[float] = [0.16, 0.19, 0.14]
	var t_steps: Array[float] = [0.0, 0.56, 0.84, 1.0]
	var w_steps: Array[float] = [0.042, 0.032, 0.068, 0.0]

	for bi in range(3):
		var a_rad: float = deg_to_rad(angles[bi])
		var dx: float = cos(a_rad)
		var dz: float = sin(a_rad)
		var tx: float = -dz
		var tz: float = dx
		var bh: float = heights[bi]
		var lean: float = leans[bi]
		for si in range(t_steps.size() - 1):
			var t0: float = t_steps[si]
			var t1: float = t_steps[si + 1]
			var w0: float = w_steps[si]
			var w1: float = w_steps[si + 1]
			var y0: float = lerpf(-0.02, bh, t0)
			var y1: float = lerpf(-0.02, bh, t1)
			var off0: float = 0.04 + lean * (t0 * t0)
			var off1: float = 0.04 + lean * (t1 * t1)
			var c0: Vector3 = Vector3(dx * off0, y0, dz * off0)
			var c1: Vector3 = Vector3(dx * off1, y1, dz * off1)
			var nrm: Vector3 = Vector3(dx * 0.22, 0.96, dz * 0.22).normalized()
			var l0: Vector3 = c0 - Vector3(tx * w0, 0.0, tz * w0)
			var r0: Vector3 = c0 + Vector3(tx * w0, 0.0, tz * w0)
			var col0: Color = Color(t0, t0, t0, 1.0)
			var col1: Color = Color(t1, t1, t1, 1.0)
			if si == t_steps.size() - 2:
				st.set_normal(nrm); st.set_color(col0); st.set_uv(Vector2(0.0, t0)); st.add_vertex(l0)
				st.set_normal(nrm); st.set_color(col1); st.set_uv(Vector2(0.5, t1)); st.add_vertex(c1)
				st.set_normal(nrm); st.set_color(col0); st.set_uv(Vector2(1.0, t0)); st.add_vertex(r0)
			else:
				var l1: Vector3 = c1 - Vector3(tx * w1, 0.0, tz * w1)
				var r1: Vector3 = c1 + Vector3(tx * w1, 0.0, tz * w1)
				st.set_normal(nrm); st.set_color(col0); st.set_uv(Vector2(0.0, t0)); st.add_vertex(l0)
				st.set_normal(nrm); st.set_color(col1); st.set_uv(Vector2(0.0, t1)); st.add_vertex(l1)
				st.set_normal(nrm); st.set_color(col1); st.set_uv(Vector2(1.0, t1)); st.add_vertex(r1)
				st.set_normal(nrm); st.set_color(col0); st.set_uv(Vector2(0.0, t0)); st.add_vertex(l0)
				st.set_normal(nrm); st.set_color(col1); st.set_uv(Vector2(1.0, t1)); st.add_vertex(r1)
				st.set_normal(nrm); st.set_color(col0); st.set_uv(Vector2(1.0, t0)); st.add_vertex(r0)
	return st.commit()


func _resolve_wheat_material() -> Material:
	if _h._mats != null and _h._mats.has_method("get_wheat_blades_3d_mat"):
		var m: Variant = _h._mats.call("get_wheat_blades_3d_mat")
		if m is Material:
			return m as Material
	var std: StandardMaterial3D = StandardMaterial3D.new()
	std.cull_mode = BaseMaterial3D.CULL_DISABLED
	std.roughness = 0.85
	std.metallic = 0.0
	std.metallic_specular = 0.06
	std.albedo_color = Color(0.92, 0.72, 0.24)
	return std


func _build_wildflower_tuft_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for li in range(3):
		var a_rad: float = deg_to_rad(float(li) * 120.0 + 18.0)
		var dx: float = cos(a_rad)
		var dz: float = sin(a_rad)
		var tx: float = -dz
		var tz: float = dx
		var nrm: Vector3 = Vector3(dx * 0.28, 0.94, dz * 0.28).normalized()
		var p_base: Vector3 = Vector3(dx * 0.01, -0.01, dz * 0.01)
		var p_ml: Vector3 = Vector3(dx * 0.085 - tx * 0.050, 0.082, dz * 0.085 - tz * 0.050)
		var p_mr: Vector3 = Vector3(dx * 0.085 + tx * 0.050, 0.082, dz * 0.085 + tz * 0.050)
		var p_tip: Vector3 = Vector3(dx * 0.16, 0.13, dz * 0.16)
		st.set_normal(nrm); st.set_color(Color(0, 0, 0, 1)); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(p_base)
		st.set_normal(nrm); st.set_color(Color(0.26, 0.26, 0.26, 1)); st.set_uv(Vector2(0.0, 0.5)); st.add_vertex(p_ml)
		st.set_normal(nrm); st.set_color(Color(0.42, 0.42, 0.42, 1)); st.set_uv(Vector2(0.5, 0.85)); st.add_vertex(p_tip)
		st.set_normal(nrm); st.set_color(Color(0, 0, 0, 1)); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(p_base)
		st.set_normal(nrm); st.set_color(Color(0.42, 0.42, 0.42, 1)); st.set_uv(Vector2(0.5, 0.85)); st.add_vertex(p_tip)
		st.set_normal(nrm); st.set_color(Color(0.26, 0.26, 0.26, 1)); st.set_uv(Vector2(1.0, 0.5)); st.add_vertex(p_mr)
	for ss: Array in [[45.0, 0.29, 0.075], [170.0, 0.25, 0.085], [285.0, 0.31, 0.068]]:
		var a_r: float = deg_to_rad(float(ss[0]))
		var dx: float = cos(a_r)
		var dz: float = sin(a_r)
		var tx: float = -dz
		var tz: float = dx
		var top_c: Vector3 = Vector3(dx * float(ss[2]), float(ss[1]), dz * float(ss[2]))
		var stem_n: Vector3 = Vector3(dx * 0.20, 0.96, dz * 0.20).normalized()
		st.set_normal(stem_n); st.set_color(Color(0, 0, 0, 1)); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(Vector3(-tx * 0.017, 0.0, -tz * 0.017))
		st.set_normal(stem_n); st.set_color(Color(0.46, 0.46, 0.46, 1)); st.set_uv(Vector2(0.5, 0.8)); st.add_vertex(top_c + Vector3(0.0, 0.008, 0.0))
		st.set_normal(stem_n); st.set_color(Color(0, 0, 0, 1)); st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(Vector3(tx * 0.017, 0.0, tz * 0.017))
		for pi in range(3):
			var pa0: float = a_r + float(pi) * (TAU / 3.0)
			st.set_normal(Vector3.UP); st.set_color(Color(0.84, 0.84, 0.84, 1)); st.set_uv(Vector2(0.5, 0.88)); st.add_vertex(top_c + Vector3(0.0, -0.006, 0.0))
			st.set_normal(Vector3.UP); st.set_color(Color(1, 1, 1, 1)); st.set_uv(Vector2(0.2, 1.0)); st.add_vertex(top_c + Vector3(cos(pa0 - 0.46) * 0.074, 0.022, sin(pa0 - 0.46) * 0.074))
			st.set_normal(Vector3.UP); st.set_color(Color(1, 1, 1, 1)); st.set_uv(Vector2(0.8, 1.0)); st.add_vertex(top_c + Vector3(cos(pa0 + 0.46) * 0.074, 0.022, sin(pa0 + 0.46) * 0.074))
	return st.commit()


func _spawn_chunked_multimeshes(
	parent: Node3D, base_name: String, mesh: ArrayMesh, mat: Material,
	xfs: Array[Transform3D], customs: Array[Color], cell_size_m: float, fade_end_m: float
) -> void:
	if xfs.is_empty() or mesh == null:
		return
	var mm_mesh: ArrayMesh = mesh.duplicate() as ArrayMesh
	if mat != null and mm_mesh.get_surface_count() > 0:
		mm_mesh.surface_set_material(0, mat)

	var cells: Dictionary = {}
	for i in range(xfs.size()):
		var xf: Transform3D = xfs[i]
		var p: Vector3 = xf.origin
		var key: String = "%d,%d" % [int(floor(p.x / cell_size_m)), int(floor(p.z / cell_size_m))]
		if not cells.has(key):
			cells[key] = {"xfs": [] as Array[Transform3D], "cust": [] as Array[Color], "min": p, "max": p}
		var cd: Dictionary = cells[key] as Dictionary
		(cd["xfs"] as Array[Transform3D]).append(xf)
		(cd["cust"] as Array[Color]).append(customs[i])
		cd["min"] = (cd["min"] as Vector3).min(p)
		cd["max"] = (cd["max"] as Vector3).max(p)

	var keys: Array = cells.keys()
	keys.sort()
	var chunk_idx: int = 0
	for k_v in keys:
		var cd: Dictionary = cells[k_v] as Dictionary
		var cxfs: Array[Transform3D] = cd["xfs"] as Array[Transform3D]
		var ccust: Array[Color] = cd["cust"] as Array[Color]
		if cxfs.is_empty():
			continue
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = false
		mm.use_custom_data = true
		mm.instance_count = cxfs.size()
		mm.mesh = mm_mesh
		for ci in range(cxfs.size()):
			mm.set_instance_transform(ci, cxfs[ci])
			mm.set_instance_custom_data(ci, ccust[ci])
		var cell_aabb: AABB = AABB((cd["min"] as Vector3) - Vector3(0.5, 0.1, 0.5), ((cd["max"] as Vector3) - (cd["min"] as Vector3)) + Vector3(1.0, 1.0, 1.0))
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "%s_%d" % [base_name, chunk_idx]
		mmi.multimesh = mm
		mmi.custom_aabb = cell_aabb
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		mmi.visibility_range_end = fade_end_m + cell_aabb.size.length() * 0.5 + 3.0
		mmi.visibility_range_end_margin = 3.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		parent.add_child(mmi)
		_h._mats.mark_no_batch(mmi)
		_h._foliage_chunks.append(mmi)
		chunk_idx += 1


# ---------------------------------------------------------------------------
# E. 3 Outskirts Interactive Hinged Treasure Chests (Matching R32 Schema)
# ---------------------------------------------------------------------------


func _is_outskirts_grass_excluded(x: float, z: float) -> bool:
	# Keep cobble road center clear, while allowing grass tufts right up against curbs & gravel skirts!
	if absf(x) <= 3.45 and z >= -223.90:
		return true
	if absf(x) <= 12.15 and z >= -236.10 and z <= -223.70:
		return true
	if x >= 11.0 and x <= 27.5 and z >= -183.0 and z <= -163.0:
		return true
	if x >= -24.5 and x <= -11.5 and z >= -178.0 and z <= -163.5:
		return true
	if absf(x - _h._brook_cx(z)) < 2.95 and z >= -247.0:
		return true
	if x >= 44.0 and x <= 66.0 and z >= -165.0 and z <= -149.5:
		return true
	if x >= 44.0 and x <= 60.0 and z >= -199.0 and z <= -193.0:
		return true
	if x >= -38.5 and x <= -26.5 and z >= -204.0 and z <= -196.0:
		return true
	if absf(x) <= 24.15 and z >= -268.20 and z <= -235.80:
		return true
	return false


func _build_outskirts_grass_multimesh(parent: Node3D) -> void:
	var tr_cfg: Dictionary = _h._contract.get("terrain_relief", {}) as Dictionary
	var base_tufts: int = clampi(int(tr_cfg.get("outskirts_grass_tufts", 2800)) + 800, 3200, 3800)
	var target_flowers: int = int(round(float(base_tufts) * 0.22))
	var target_grass: int = base_tufts - target_flowers
	var target_clovers: int = 580

	var zones: Array[Dictionary] = [
		{"x0":  4.3, "x1": 46.5, "z0": -234.0, "z1": -155.0, "y": _h.BASE_Y, "w": 0.31},
		{"x0": 56.2, "x1": 85.0, "z0": -244.0, "z1": -165.0, "y": _h.BASE_Y, "w": 0.23},
		{"x0": -35.5, "x1": -4.3, "z0": -222.5, "z1": -155.0, "y": _h.BASE_Y, "w": 0.23},
		{"x0": -83.0, "x1": -36.5, "z0": -280.0, "z1": -250.5, "y": 12.60, "w": 0.09},
		{"x0": -33.0, "x1": -24.4, "z0": -274.5, "z1": -237.0, "y": _h.RUINS_Y, "w": 0.05},
		{"x0":  24.4, "x1":  33.0, "z0": -274.5, "z1": -237.0, "y": _h.RUINS_Y, "w": 0.05},
		{"x0": -23.0, "x1":  23.0, "z0": -274.8, "z1": -268.6, "y": _h.RUINS_Y, "w": 0.04},
	]

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 360922
	var flower_palette: Array[Color] = [
		Color(0.99, 0.84, 0.24, 1.0),
		Color(0.98, 0.78, 0.20, 1.0),
		Color(0.98, 0.95, 0.84, 1.0),
		Color(0.48, 0.76, 0.98, 1.0),
	]

	var grass_xfs: Array[Transform3D] = []
	var grass_customs: Array[Color] = []
	var flower_xfs: Array[Transform3D] = []
	var flower_customs: Array[Color] = []
	var clover_xfs: Array[Transform3D] = []
	var clover_customs: Array[Color] = []

	for z_d in zones:
		var qg: int = int(round(float(target_grass) * float(z_d["w"])))
		var qf: int = int(round(float(target_flowers) * float(z_d["w"])))
		var qc: int = int(round(float(target_clovers) * float(z_d["w"])))
		_scatter_tufts_in_rect(rng, z_d, qg, grass_xfs, grass_customs, 0.92, 1.28, 0.88, 1.24, Color.BLACK, false)
		_scatter_tufts_in_rect(rng, z_d, qf, flower_xfs, flower_customs, 0.92, 1.24, 0.88, 1.20, flower_palette[0], true, flower_palette)
		_scatter_tufts_in_rect(rng, z_d, qc, clover_xfs, clover_customs, 0.95, 1.35, 0.78, 1.05, Color.BLACK, false)

	# Extra dense border tufts (2,350+ inside existing MultiMeshes, 0 extra draw calls)
	# with 0.25..0.40m inward bleed onto the highway & apron cobble shoulders + outcrop shrub clusters
	for _ei in range(2350):
		var side: float = -1.0 if rng.randf() < 0.5 else 1.0
		var ex: float
		var ez: float
		var py: float = _h.BASE_Y
		var is_inward_bleed: bool = false
		if rng.randf() < 0.80:
			ez = rng.randf_range(-223.4, -154.6)
			if rng.randf() < 0.42:
				ex = side * rng.randf_range(2.84, 3.28)
				py = _h.BASE_Y + 0.024
				is_inward_bleed = true
			else:
				ex = side * rng.randf_range(3.56, 5.20)
		else:
			ez = rng.randf_range(-235.7, -224.0)
			if rng.randf() < 0.36:
				ex = side * rng.randf_range(11.62, 11.98)
				py = _h.BASE_Y + 0.024
				is_inward_bleed = true
			else:
				ex = side * rng.randf_range(12.06, 14.30)
		if not is_inward_bleed and _is_outskirts_grass_excluded(ex, ez):
			continue
		if absf(ex - _h._brook_cx(ez)) < 2.95 and ez >= -247.0:
			continue
		var bg: Basis = Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis(Vector3.RIGHT, deg_to_rad(rng.randf_range(-10.0, 10.0)))
		var sy_edge: float = rng.randf_range(0.62, 0.94) if is_inward_bleed else rng.randf_range(0.84, 1.20)
		bg = bg.scaled(Vector3(rng.randf_range(0.86, 1.22), sy_edge, rng.randf_range(0.86, 1.22)))
		if rng.randf() < 0.24:
			clover_xfs.append(Transform3D(bg, Vector3(ex, py, ez)))
			clover_customs.append(Color(rng.randf(), 0.0, 0.0, rng.randf()))
		elif rng.randf() < 0.22:
			var fc: Color = flower_palette[rng.randi() % flower_palette.size()]
			flower_xfs.append(Transform3D(bg, Vector3(ex, py, ez)))
			flower_customs.append(Color(fc.r, fc.g, fc.b, rng.randf()))
		else:
			grass_xfs.append(Transform3D(bg, Vector3(ex, py, ez)))
			grass_customs.append(Color(rng.randf(), 0.0, 0.0, rng.randf()))

	# Lush shrub/wildflower clusters hugging the 4 MeadowOutcrop boulder groups (0 extra draw calls)
	var shrub_anchors: Array[Vector2] = [
		Vector2(-10.5, -190.5), Vector2(-28.5, -206.0),
		Vector2( 10.5, -203.0), Vector2( 28.0, -184.5),
	]
	for sa: Vector2 in shrub_anchors:
		for _si: int in range(28):
			var ang_s: float = rng.randf_range(0.0, TAU)
			var rad_s: float = rng.randf_range(0.95, 2.05)
			var sx: float = sa.x + cos(ang_s) * rad_s
			var sz: float = sa.y + sin(ang_s) * rad_s
			if _is_outskirts_grass_excluded(sx, sz):
				continue
			var bs: Basis = Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis(Vector3.RIGHT, deg_to_rad(rng.randf_range(-10.0, 10.0)))
			bs = bs.scaled(Vector3(rng.randf_range(0.95, 1.35), rng.randf_range(0.95, 1.42), rng.randf_range(0.95, 1.35)))
			if rng.randf() < 0.25:
				var fc2: Color = flower_palette[rng.randi() % flower_palette.size()]
				flower_xfs.append(Transform3D(bs, Vector3(sx, _h.BASE_Y, sz)))
				flower_customs.append(Color(fc2.r, fc2.g, fc2.b, rng.randf()))
			elif rng.randf() < 0.22:
				clover_xfs.append(Transform3D(bs, Vector3(sx, _h.BASE_Y, sz)))
				clover_customs.append(Color(rng.randf(), 0.0, 0.0, rng.randf()))
			else:
				grass_xfs.append(Transform3D(bs, Vector3(sx, _h.BASE_Y, sz)))
				grass_customs.append(Color(rng.randf(), 0.0, 0.0, rng.randf()))

	var g_mesh: ArrayMesh = _build_r36_grass_tuft_mesh()
	var f_mesh: ArrayMesh = _build_wildflower_tuft_mesh()
	var c_mesh: ArrayMesh = _build_r36_clover_cluster_mesh()
	var g_mat: Material = _h._mats.get_outskirts_grass_blades_3d_mat(false) if _h._mats.has_method("get_outskirts_grass_blades_3d_mat") else _h._mats.get_grass_blades_3d_mat(false)
	var f_mat: Material = _h._mats.get_outskirts_grass_blades_3d_mat(true) if _h._mats.has_method("get_outskirts_grass_blades_3d_mat") else _h._mats.get_grass_blades_3d_mat(true)

	_spawn_chunked_multimeshes(parent, "R34_OutskirtsGrass3D_MMI", g_mesh, g_mat, grass_xfs, grass_customs, 52.0, 54.0)
	_spawn_chunked_multimeshes(parent, "R34_OutskirtsFlowers3D_MMI", f_mesh, f_mat, flower_xfs, flower_customs, 52.0, 54.0)
	_spawn_chunked_multimeshes(parent, "R36_OutskirtsClover3D_MMI", c_mesh, g_mat, clover_xfs, clover_customs, 52.0, 54.0)
	_h._grass_tuft_count = grass_xfs.size()
	_h._flower_tuft_count = flower_xfs.size()
	_h._clover_tuft_count = clover_xfs.size()


func _scatter_tufts_in_rect(
	rng: RandomNumberGenerator,
	z_d: Dictionary,
	quota: int,
	xfs: Array[Transform3D],
	customs: Array[Color],
	sxz_min: float,
	sxz_max: float,
	sy_min: float,
	sy_max: float,
	_def_col: Color,
	use_palette: bool,
	palette: Array[Color] = []
) -> void:
	var placed: int = 0
	var tries: int = 0
	var x0: float = float(z_d["x0"])
	var x1: float = float(z_d["x1"])
	var z0: float = float(z_d["z0"])
	var z1: float = float(z_d["z1"])
	var py: float = float(z_d["y"])
	while placed < quota and tries < quota * 6:
		tries += 1
		var px: float = rng.randf_range(x0, x1)
		var pz: float = rng.randf_range(z0, z1)
		if _is_outskirts_grass_excluded(px, pz):
			continue
		var b: Basis = Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis(Vector3.RIGHT, deg_to_rad(rng.randf_range(-8.0, 8.0)))
		var sxz: float = rng.randf_range(sxz_min, sxz_max)
		var sy: float = rng.randf_range(sy_min, sy_max)
		b = b.scaled(Vector3(sxz, sy, sxz))
		xfs.append(Transform3D(b, Vector3(px, py, pz)))
		if use_palette and not palette.is_empty():
			var fc: Color = palette[rng.randi() % palette.size()]
			customs.append(Color(fc.r, fc.g, fc.b, rng.randf()))
		else:
			customs.append(Color(rng.randf(), 0.0, 0.0, rng.randf()))
		placed += 1


func _build_r36_grass_tuft_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blade_angles: Array[float] = [0.0, 72.0, 144.0, 216.0, 288.0]
	var blade_leans: Array[float] = [0.15, 0.17, 0.13, 0.16, 0.14]
	var blade_heights: Array[float] = [0.42, 0.36, 0.45, 0.34, 0.40]
	var base_half_w: float = 0.098
	var t_steps: Array[float] = [0.0, 0.48, 1.0]
	for bi: int in range(5):
		var a_rad: float = deg_to_rad(blade_angles[bi])
		var dx: float = cos(a_rad)
		var dz: float = sin(a_rad)
		var tx: float = -dz
		var tz: float = dx
		for si: int in range(2):
			var t0: float = t_steps[si]
			var t1: float = t_steps[si + 1]
			var w0: float = base_half_w * (1.0 - t0 * 0.78)
			var w1: float = 0.0 if si == 1 else base_half_w * (1.0 - t1 * 0.78)
			var c0: Vector3 = Vector3(dx * (0.036 + blade_leans[bi] * t0 * t0), lerpf(-0.015, blade_heights[bi], t0), dz * (0.036 + blade_leans[bi] * t0 * t0))
			var c1: Vector3 = Vector3(dx * (0.036 + blade_leans[bi] * t1 * t1), lerpf(-0.015, blade_heights[bi], t1), dz * (0.036 + blade_leans[bi] * t1 * t1))
			var nrm: Vector3 = Vector3(dx * 0.24, 0.95, dz * 0.24).normalized()
			var l0: Vector3 = c0 - Vector3(tx * w0, 0.0, tz * w0)
			var r0: Vector3 = c0 + Vector3(tx * w0, 0.0, tz * w0)
			var col0: Color = Color(t0, t0, t0, 1.0)
			var col1: Color = Color(t1, t1, t1, 1.0)
			if si == 1:
				st.set_normal(nrm); st.set_color(col0); st.set_uv(Vector2(0.0, t0)); st.add_vertex(l0)
				st.set_normal(nrm); st.set_color(col1); st.set_uv(Vector2(0.5, t1)); st.add_vertex(c1)
				st.set_normal(nrm); st.set_color(col0); st.set_uv(Vector2(1.0, t0)); st.add_vertex(r0)
			else:
				var l1: Vector3 = c1 - Vector3(tx * w1, 0.0, tz * w1)
				var r1: Vector3 = c1 + Vector3(tx * w1, 0.0, tz * w1)
				st.set_normal(nrm); st.set_color(col0); st.set_uv(Vector2(0.0, t0)); st.add_vertex(l0)
				st.set_normal(nrm); st.set_color(col1); st.set_uv(Vector2(0.0, t1)); st.add_vertex(l1)
				st.set_normal(nrm); st.set_color(col1); st.set_uv(Vector2(1.0, t1)); st.add_vertex(r1)
				st.set_normal(nrm); st.set_color(col0); st.set_uv(Vector2(0.0, t0)); st.add_vertex(l0)
				st.set_normal(nrm); st.set_color(col1); st.set_uv(Vector2(1.0, t1)); st.add_vertex(r1)
				st.set_normal(nrm); st.set_color(col0); st.set_uv(Vector2(1.0, t0)); st.add_vertex(r0)
	return st.commit()


func _build_r36_clover_cluster_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for li: int in range(5):
		var a_rad: float = deg_to_rad(float(li) * 72.0 + 14.0)
		var dx: float = cos(a_rad)
		var dz: float = sin(a_rad)
		var tx: float = -dz
		var tz: float = dx
		var nrm: Vector3 = Vector3(dx * 0.25, 0.96, dz * 0.25).normalized()
		var h_leaf: float = 0.095 + float(li % 2) * 0.035
		var p_base: Vector3 = Vector3(dx * 0.015, -0.01, dz * 0.015)
		var p_l: Vector3 = Vector3(dx * 0.11 - tx * 0.075, h_leaf, dz * 0.11 - tz * 0.075)
		var p_r: Vector3 = Vector3(dx * 0.11 + tx * 0.075, h_leaf, dz * 0.11 + tz * 0.075)
		var p_tip: Vector3 = Vector3(dx * 0.20, h_leaf * 1.15, dz * 0.20)
		st.set_normal(nrm); st.set_color(Color(0.05, 0.05, 0.05, 1.0)); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(p_base)
		st.set_normal(nrm); st.set_color(Color(0.62, 0.62, 0.62, 1.0)); st.set_uv(Vector2(0.0, 0.6)); st.add_vertex(p_l)
		st.set_normal(nrm); st.set_color(Color(0.92, 0.92, 0.92, 1.0)); st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(p_tip)
		st.set_normal(nrm); st.set_color(Color(0.05, 0.05, 0.05, 1.0)); st.set_uv(Vector2(0.5, 0.0)); st.add_vertex(p_base)
		st.set_normal(nrm); st.set_color(Color(0.92, 0.92, 0.92, 1.0)); st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(p_tip)
		st.set_normal(nrm); st.set_color(Color(0.62, 0.62, 0.62, 1.0)); st.set_uv(Vector2(1.0, 0.6)); st.add_vertex(p_r)
	return st.commit()


# ---------------------------------------------------------------------------
# 3. Road & Plaza Gravel Edge Transitions, Pebbles, Meadow Outcrops & Milestones
# ---------------------------------------------------------------------------


func _build_chamfered_patch_mesh(
	poly_xz: Array[Vector2],
	y_bot: float,
	y_top: float,
	bevel_expand_m: float,
	tile_m: float,
	mat: Material
) -> ArrayMesh:
	# Builds a closed chamfered polygonal pad: flat top at `y_top`, beveled skirt sloping
	# outward by `bevel_expand_m` down to `y_bot` (>= 14 deg slope so NEVER coplanar with floor).
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = poly_xz.size()
	if n < 3:
		return st.commit()

	var ctr: Vector2 = Vector2.ZERO
	for v: Vector2 in poly_xz:
		ctr += v
	ctr /= float(n)

	# Ensure clockwise winding when viewed from +Y so top faces & side skirts face outward.
	var signed_y: float = 0.0
	for i: int in range(n):
		var a: Vector2 = poly_xz[i] - ctr
		var b: Vector2 = poly_xz[(i + 1) % n] - ctr
		signed_y += b.y * a.x - b.x * a.y
	var ordered: Array[Vector2] = poly_xz.duplicate()
	if signed_y < 0.0:
		ordered.reverse()

	var top_pts: Array[Vector3] = []
	var bot_pts: Array[Vector3] = []
	for v: Vector2 in ordered:
		var dir: Vector2 = (v - ctr)
		var dir_n: Vector2 = dir.normalized() if dir.length_squared() > 0.0001 else Vector2(1.0, 0.0)
		var v_out: Vector2 = v + dir_n * bevel_expand_m
		top_pts.append(Vector3(v.x, y_top, v.y))
		bot_pts.append(Vector3(v_out.x, y_bot, v_out.y))

	var top_ctr: Vector3 = Vector3(ctr.x, y_top, ctr.y)
	var safe_tile: float = maxf(0.5, tile_m)
	var uv_top := func(p: Vector3) -> Vector2:
		return Vector2(p.x / safe_tile, p.z / safe_tile)

	for i: int in range(n):
		var j: int = (i + 1) % n
		# Top fan (+Y outward normal in Godot CW front-face convention)
		st.set_normal(Vector3.UP)
		st.set_uv(uv_top.call(top_ctr))
		st.add_vertex(top_ctr)
		st.set_uv(uv_top.call(top_pts[i]))
		st.add_vertex(top_pts[i])
		st.set_uv(uv_top.call(top_pts[j]))
		st.add_vertex(top_pts[j])

		# Beveled side skirt (clockwise from outside looking inward: p1 -> p0 -> p3 -> p2)
		var p0: Vector3 = top_pts[i]
		var p1: Vector3 = top_pts[j]
		var p2: Vector3 = bot_pts[j]
		var p3: Vector3 = bot_pts[i]
		var sn: Vector3 = (p3 - p1).cross(p0 - p1)
		if sn.length_squared() > 1e-8:
			sn = sn.normalized()
			_h._mats._emit_quad_uv(st, p1, p0, p3, p2, sn, uv_top.call(p1), uv_top.call(p0), uv_top.call(p3), uv_top.call(p2))

	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)
	return mesh


func _build_continuous_road_edge_mesh(
	x_in: float,
	sgn: float,
	z_start: float,
	z_end: float,
	steps: int,
	base_w: float,
	amp_w: float,
	freq: float,
	y_bot: float,
	y_top: float,
	bevel_out: float,
	tile_m: float,
	mat: Material
) -> ArrayMesh:
	# Builds ONE seamless welded undulating shoulder skirt along Z so adjacent segments never
	# intersect or Z-fight, with soft vertex-color blend into lush green meadow grass.
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var safe_tile: float = maxf(0.5, tile_m)
	var uv_p := func(p: Vector3) -> Vector2:
		return Vector2(p.x / safe_tile, p.z / safe_tile)
	var c_in: Color = Color(0.92, 0.94, 0.84, 1.0)
	var c_out: Color = Color(0.62, 0.82, 0.48, 1.0)

	for i: int in range(steps):
		var t0: float = float(i) / float(steps)
		var t1: float = float(i + 1) / float(steps)
		var z0: float = lerpf(z_start, z_end, t0)
		var z1: float = lerpf(z_start, z_end, t1)
		var w0: float = maxf(0.28, base_w + amp_w * sin(z0 * freq + sgn * 1.1) + (amp_w * 0.42) * cos(z0 * freq * 1.85 + 0.7))
		var w1: float = maxf(0.28, base_w + amp_w * sin(z1 * freq + sgn * 1.1) + (amp_w * 0.42) * cos(z1 * freq * 1.85 + 0.7))
		var xo0: float = x_in + sgn * w0
		var xo1: float = x_in + sgn * w1
		var xb0: float = xo0 + sgn * bevel_out
		var xb1: float = xo1 + sgn * bevel_out

		var ti0: Vector3 = Vector3(x_in, y_top, z0)
		var ti1: Vector3 = Vector3(x_in, y_top, z1)
		var to0: Vector3 = Vector3(xo0, y_top, z0)
		var to1: Vector3 = Vector3(xo1, y_top, z1)
		var tb0: Vector3 = Vector3(xb0, y_bot, z0)
		var tb1: Vector3 = Vector3(xb1, y_bot, z1)
		var tib0: Vector3 = Vector3(x_in - sgn * 0.04, y_bot, z0)
		var tib1: Vector3 = Vector3(x_in - sgn * 0.04, y_bot, z1)

		if sgn < 0.0:
			_emit_col_quad_uv(st, to1, ti1, ti0, to0, Vector3.UP, uv_p.call(to1), uv_p.call(ti1), uv_p.call(ti0), uv_p.call(to0), c_out, c_in, c_in, c_out)
			var sn_out: Vector3 = (tb0 - to1).cross(to0 - to1).normalized()
			_emit_col_quad_uv(st, to1, to0, tb0, tb1, sn_out, uv_p.call(to1), uv_p.call(to0), uv_p.call(tb0), uv_p.call(tb1), c_out, c_out, c_out, c_out)
			var sn_in: Vector3 = (tib1 - ti0).cross(ti1 - ti0).normalized()
			_emit_col_quad_uv(st, ti0, ti1, tib1, tib0, sn_in, uv_p.call(ti0), uv_p.call(ti1), uv_p.call(tib1), uv_p.call(tib0), c_in, c_in, c_in, c_in)
		else:
			_emit_col_quad_uv(st, ti1, to1, to0, ti0, Vector3.UP, uv_p.call(ti1), uv_p.call(to1), uv_p.call(to0), uv_p.call(ti0), c_in, c_out, c_out, c_in)
			var sn_out2: Vector3 = (tb1 - to0).cross(to1 - to0).normalized()
			_emit_col_quad_uv(st, to0, to1, tb1, tb0, sn_out2, uv_p.call(to0), uv_p.call(to1), uv_p.call(tb1), uv_p.call(tb0), c_out, c_out, c_out, c_out)
			var sn_in2: Vector3 = (tib0 - ti1).cross(ti0 - ti1).normalized()
			_emit_col_quad_uv(st, ti1, ti0, tib0, tib1, sn_in2, uv_p.call(ti1), uv_p.call(ti0), uv_p.call(tib0), uv_p.call(tib1), c_in, c_in, c_in, c_in)

	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)
	return mesh


func _emit_col_quad_uv(
	st: SurfaceTool,
	p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3,
	nrm: Vector3,
	uv0: Vector2, uv1: Vector2, uv2: Vector2, uv3: Vector2,
	c0: Color, c1: Color, c2: Color, c3: Color
) -> void:
	st.set_normal(nrm); st.set_color(c0); st.set_uv(uv0); st.add_vertex(p0)
	st.set_normal(nrm); st.set_color(c1); st.set_uv(uv1); st.add_vertex(p1)
	st.set_normal(nrm); st.set_color(c2); st.set_uv(uv2); st.add_vertex(p2)
	st.set_normal(nrm); st.set_color(c0); st.set_uv(uv0); st.add_vertex(p0)
	st.set_normal(nrm); st.set_color(c2); st.set_uv(uv2); st.add_vertex(p2)
	st.set_normal(nrm); st.set_color(c3); st.set_uv(uv3); st.add_vertex(p3)


func _build_chamfered_annulus_ring_mesh(
	center_xz: Vector2,
	r_in: float,
	r_out: float,
	y_bot: float,
	y_top: float,
	bevel_m: float,
	segs: int,
	tile_m: float,
	mat: Material
) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var safe_tile: float = maxf(0.5, tile_m)
	var uv_p := func(p: Vector3) -> Vector2:
		return Vector2(p.x / safe_tile, p.z / safe_tile)

	for i: int in range(segs):
		var a0: float = float(i) / float(segs) * TAU + deg_to_rad(22.5)
		var a1: float = float(i + 1) / float(segs) * TAU + deg_to_rad(22.5)
		var d0: Vector2 = Vector2(cos(a0), sin(a0))
		var d1: Vector2 = Vector2(cos(a1), sin(a1))
		var it0: Vector3 = Vector3(center_xz.x + d0.x * r_in, y_top, center_xz.y + d0.y * r_in)
		var it1: Vector3 = Vector3(center_xz.x + d1.x * r_in, y_top, center_xz.y + d1.y * r_in)
		var ot0: Vector3 = Vector3(center_xz.x + d0.x * r_out, y_top, center_xz.y + d0.y * r_out)
		var ot1: Vector3 = Vector3(center_xz.x + d1.x * r_out, y_top, center_xz.y + d1.y * r_out)
		var ib0: Vector3 = Vector3(center_xz.x + d0.x * (r_in - bevel_m), y_bot, center_xz.y + d0.y * (r_in - bevel_m))
		var ib1: Vector3 = Vector3(center_xz.x + d1.x * (r_in - bevel_m), y_bot, center_xz.y + d1.y * (r_in - bevel_m))
		var ob0: Vector3 = Vector3(center_xz.x + d0.x * (r_out + bevel_m), y_bot, center_xz.y + d0.y * (r_out + bevel_m))
		var ob1: Vector3 = Vector3(center_xz.x + d1.x * (r_out + bevel_m), y_bot, center_xz.y + d1.y * (r_out + bevel_m))

		_h._mats._emit_quad_uv(st, it0, ot0, ot1, it1, Vector3.UP, uv_p.call(it0), uv_p.call(ot0), uv_p.call(ot1), uv_p.call(it1))
		var sn_out: Vector3 = (ob0 - ot1).cross(ot0 - ot1).normalized()
		_h._mats._emit_quad_uv(st, ot1, ot0, ob0, ob1, sn_out, uv_p.call(ot1), uv_p.call(ot0), uv_p.call(ob0), uv_p.call(ob1))
		var sn_in: Vector3 = (ib1 - it0).cross(it1 - it0).normalized()
		_h._mats._emit_quad_uv(st, it0, it1, ib1, ib0, sn_in, uv_p.call(it0), uv_p.call(it1), uv_p.call(ib1), uv_p.call(ib0))

	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)
	return mesh


func _build_r36_road_and_plaza_edge_transitions() -> void:
	var g: Node3D = _h._make_group("R36_RoadAndMeadowDressing")
	var dirt_mat: ShaderMaterial = _h._mats.get_world_mat("r36_outskirts_dirt_edge", Vector2.ONE, Color(0.90, 0.94, 0.80), false, false)

	# 1. Seamless continuous undulating mossy-earth shoulder skirts along highway & ruins apron (0 Z-fighting!)
	_h._road_edge_skirt_count = 0
	for sgn: float in [-1.0, 1.0]:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "R36_RoadEdgeSlab_%s" % ("W" if sgn < 0.0 else "E")
		mi.mesh = _build_continuous_road_edge_mesh(
			sgn * 3.24, sgn, -154.5, -223.4, 44, 1.08, 0.92, 0.34,
			_h.BASE_Y - _h.R36_SKIRT_SLOPE_DY, _h.BASE_Y + 0.020, 0.32, 3.8, dirt_mat
		)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		g.add_child(mi)
		_h._mats.mark_no_batch(mi)
		_h._road_edge_skirt_count += 12

	# Ruins Foot Apron Plaza soft borders
	for sgn_a: float in [-1.0, 1.0]:
		var ami: MeshInstance3D = MeshInstance3D.new()
		ami.name = "R36_ApronEdgeSlab_%s" % ("W" if sgn_a < 0.0 else "E")
		ami.mesh = _build_continuous_road_edge_mesh(
			sgn_a * 12.04, sgn_a, -224.2, -235.6, 12, 1.12, 0.88, 0.42,
			_h.BASE_Y - _h.R36_SKIRT_SLOPE_DY, _h.BASE_Y + 0.020, 0.34, 3.8, dirt_mat
		)
		ami.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ami.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		g.add_child(ami)
		_h._mats.mark_no_batch(ami)
		_h._road_edge_skirt_count += 3

	# 2. MultiMesh weathered border cobbles & gravel stones hugging road/apron/boulder edges
	_build_r36_edge_pebbles_multimesh(g)

	# 2b. Recessed grass-seam under-slabs (-0.070m below ground, world-space UVs) filling R34's 0.04m slab gaps
	_build_r36_seam_fillers(g)

	# 3. Layered mossy stone boulder clusters (strictly outside patrol & combat lanes)
	var tri_outcrop: ShaderMaterial = _h._mats.get_triplanar_cliff_mat(
		0.64, Color(0.84, 0.86, 0.88), Color(0.56, 0.76, 0.42),
		_h.BASE_Y + 0.15, 0.0, Color(0.45, 0.58, 0.72), 0.32
	)
	var outcrop_specs: Array[Array] = [
		["R36_MeadowOutcrop_SW", Vector3(-10.5, _h.BASE_Y - 0.06, -190.5), Vector3(0.48, 0.44, 0.44), 24.0, false, Vector3(0.82, 0.0, 0.42)],
		["R36_MeadowOutcrop_NW", Vector3(-28.5, _h.BASE_Y - 0.06, -206.0), Vector3(0.54, 0.48, 0.48), -38.0, true, Vector3(-0.92, 0.0, 0.52)],
		["R36_MeadowOutcrop_SE", Vector3( 10.5, _h.BASE_Y - 0.06, -203.0), Vector3(0.46, 0.42, 0.42), 16.0, false, Vector3(-0.78, 0.0, -0.44)],
		["R36_MeadowOutcrop_NE", Vector3( 28.0, _h.BASE_Y - 0.06, -184.5), Vector3(0.52, 0.46, 0.46), -52.0, true, Vector3(0.86, 0.0, -0.48)],
	]
	for oc: Array in outcrop_specs:
		var oc_name: String = str(oc[0])
		var oc_pos: Vector3 = oc[1] as Vector3
		var oc_sc: Vector3 = oc[2] as Vector3
		var oc_yaw: float = float(oc[3])
		_h._add_outskirts_boulder(
			g, oc_name, oc_pos, oc_sc, oc_yaw, bool(oc[4]), _h.BASE_Y + 0.15, _h.BASE_Y
		)
		var sub_off: Vector3 = oc[5] as Vector3
		var sub_pos: Vector3 = Vector3(oc_pos.x + sub_off.x, _h.BASE_Y - 0.08, oc_pos.z + sub_off.z)
		var sub_inst: Node3D = _h._mats.add_r27_glb_instance(
			g, oc_name + "_Shoulder", "river_boulder_a.glb",
			sub_pos, oc_sc * Vector3(0.58, 0.50, 0.56), oc_yaw + 46.0, {"_all": tri_outcrop}, true, true
		)
		sub_inst.rotation_degrees = Vector3(12.0, oc_yaw + 46.0, -14.0)
		_h._mats.add_world_collider_box(
			g, oc_name + "_Shoulder_Col",
			Vector3(sub_pos.x, _h.BASE_Y + 0.24, sub_pos.z),
			Vector3(0.75, 0.55, 0.75), oc_yaw + 46.0, _h.LAYER_SOLID, true
		)

	# 4. Weathered timber milestones framing the wolf/slime encounter roads
	var milestone_specs: Array[Array] = [
		["R36_MeadowMilestone_SlimeW", Vector3(-6.2, _h.BASE_Y, -184.5), 18.0],
		["R36_MeadowMilestone_WolfE", Vector3(6.2, _h.BASE_Y, -212.5), -22.0],
		["R36_MeadowMilestone_RuinApproach", Vector3(-13.8, _h.BASE_Y, -226.5), 32.0],
	]
	for ms: Array in milestone_specs:
		var mname: String = str(ms[0])
		var mpos: Vector3 = ms[1] as Vector3
		var myaw: float = float(ms[2])
		var mn: Node3D = Node3D.new()
		mn.name = mname
		mn.position = mpos
		mn.rotation_degrees.y = myaw
		g.add_child(mn)
		_h._mats.add_solid_prop_box(mn, "StoneFoot", Vector3(0.0, 0.14, 0.0), Vector3(0.46, 0.32, 0.46), Vector3.ZERO, "r36_ruins_carved_stone", 1.8, Color(0.94, 0.92, 0.88), _h.LAYER_SOLID, true)
		_h._mats.add_solid_prop_box(mn, "TimberShaft", Vector3(0.0, 0.68, 0.0), Vector3(0.26, 0.92, 0.26), Vector3.ZERO, "timber_beam_dark", 1.6, Color.WHITE, _h.LAYER_SOLID, true)
		_h._mats.add_solid_prop_box(mn, "CapPlate", Vector3(0.0, 1.18, 0.0), Vector3(0.34, 0.14, 0.34), Vector3.ZERO, "r36_ruins_carved_stone", 1.4, Color(0.98, 0.95, 0.88), _h.LAYER_SOLID, true)
		_h._record_audit(mname.to_lower(), "prop", mpos, Vector3(0.48, 1.25, 0.48), _h.BASE_Y, mn)


func _build_r36_seam_fillers(parent: Node3D) -> void:
	# Recessed grass & ruins under-slabs (`y_top = ground_y - 0.025m`, >0.015m below top slabs,
	# `col_layer = 0`) filling the 0.04m construction seams between adjacent R34 terrain slabs.
	var seam_specs: Array[Array] = [
		["R36_SeamFillSlab_W1", -36.80, -3.26, -184.04, -183.92, _h.BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_W2", -36.80, -12.06, -223.88, -223.76, _h.BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EW1", 3.26, 47.60, -163.58, -163.46, _h.BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EE1", 64.56, 87.90, -163.58, -163.46, _h.BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EW2a", 3.26, 11.40, -166.08, -165.96, _h.BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EW2b", 17.60, 47.60, -166.08, -165.96, _h.BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EE2a", 52.40, 78.20, -166.08, -165.96, _h.BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EE2b", 83.80, 87.90, -166.08, -165.96, _h.BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EW3a", 3.26, 17.40, -173.08, -172.96, _h.BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EW3b", 23.60, 30.20, -173.08, -172.96, _h.BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EW3c", 36.80, 48.20, -173.08, -172.96, _h.BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EE3", 57.20, 87.90, -173.08, -172.96, _h.BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EW4a", 3.26, 20.40, -180.08, -179.96, _h.BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EW4b", 26.60, 47.20, -180.08, -179.96, _h.BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EE4", 54.40, 87.90, -180.08, -179.96, _h.BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EW5", 3.26, 49.60, -184.04, -183.92, _h.BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EE5", 54.40, 87.90, -184.04, -183.92, _h.BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EW6", 12.10, 49.60, -223.88, -223.76, _h.BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_EE6", 57.20, 79.80, -223.88, -223.76, _h.BASE_Y, "r36_outskirts_meadow_grass", Color(0.98, 1.02, 0.94)],
		["R36_SeamFillSlab_RN", -22.20, 22.20, -268.08, -267.96, _h.RUINS_Y, "r36_outskirts_meadow_grass", Color(0.96, 1.00, 0.92)],
		["R36_SeamFillSlab_RW", -24.08, -23.96, -263.50, -243.50, _h.RUINS_Y, "r36_outskirts_meadow_grass", Color(0.96, 1.00, 0.92)],
		["R36_SeamFillSlab_RE",  23.96,  24.08, -263.50, -243.50, _h.RUINS_Y, "r36_outskirts_meadow_grass", Color(0.96, 1.00, 0.92)],
	]
	for sp: Array in seam_specs:
		var y_top: float = float(sp[5]) - 0.025
		var y_bot: float = float(sp[5]) - 0.14
		var mi: MeshInstance3D = _h._add_grounded_box(
			parent, str(sp[0]),
			float(sp[1]), float(sp[2]), float(sp[3]), float(sp[4]),
			y_bot, y_top, str(sp[6]), 4.4, sp[7] as Color, 0
		)
		_h._outskirts._remap_slab_mesh_world_uv(mi, 4.4)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_r36_edge_pebbles_multimesh(parent: Node3D) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 360441
	var pebble_mat: ShaderMaterial = _h._mats.get_world_mat("r36_outskirts_cliff_rock", Vector2(0.8, 0.8), Color(0.92, 0.92, 0.89), false, false)

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = [
		Vector3(-0.14, -0.02, -0.10), Vector3(0.14, -0.02, -0.11),
		Vector3(0.15, -0.02, 0.11), Vector3(-0.13, -0.02, 0.12),
		Vector3(-0.09, 0.06, -0.06), Vector3(0.09, 0.065, -0.07),
		Vector3(0.10, 0.06, 0.07), Vector3(-0.08, 0.055, 0.08),
	]
	var quads: Array[Array] = [
		[4, 5, 6, 7],
		[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7],
	]
	for q: Array in quads:
		var p0: Vector3 = pts[int(q[0])]
		var p1: Vector3 = pts[int(q[1])]
		var p2: Vector3 = pts[int(q[2])]
		var p3: Vector3 = pts[int(q[3])]
		var nrm: Vector3 = (p2 - p0).cross(p1 - p0).normalized()
		_h._mats._emit_quad_uv(st, p0, p1, p2, p3, nrm, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	st.generate_tangents()
	var pmesh: ArrayMesh = st.commit()
	if pmesh != null and pmesh.get_surface_count() > 0:
		pmesh.surface_set_material(0, pebble_mat)

	var xfs: Array[Transform3D] = []
	for _pi: int in range(320):
		var side: float = -1.0 if rng.randf() < 0.5 else 1.0
		var px: float
		var pz: float
		if rng.randf() < 0.72:
			px = side * rng.randf_range(3.38, 4.35)
			pz = rng.randf_range(-223.2, -154.8)
		else:
			px = side * rng.randf_range(12.10, 13.45)
			pz = rng.randf_range(-235.6, -224.2)
		var b: Basis = Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis(Vector3.RIGHT, deg_to_rad(rng.randf_range(-6.0, 6.0)))
		b = b.scaled(Vector3(rng.randf_range(0.75, 1.65), rng.randf_range(0.65, 1.35), rng.randf_range(0.75, 1.55)))
		xfs.append(Transform3D(b, Vector3(px, _h.BASE_Y + 0.012, pz)))

	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = xfs.size()
	mm.mesh = pmesh
	for i: int in range(xfs.size()):
		mm.set_instance_transform(i, xfs[i])

	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "R36_EdgePebbles_MMI"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mmi.visibility_range_end = 56.0
	mmi.visibility_range_end_margin = 4.0
	mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(mmi)
	_h._mats.mark_no_batch(mmi)


# ---------------------------------------------------------------------------
# 4. Zone 4 Ancient Ruins Courtyard Boss Arena Upgrade
# ---------------------------------------------------------------------------


func _build_r36_northern_skyline_framing() -> void:
	var g: Node3D = _h._make_group("R36_NorthSkylineFraming")

	var ridge_rocks: Array[Array] = [
		["R36_NorthRidgeRock_W1", Vector3(-44.0, 12.60 - 0.15, -283.5), Vector3(1.55, 1.45, 1.40), 18.0, true, 12.60],
		["R36_NorthRidgeRock_W2", Vector3(-60.0, 12.60 - 0.15, -284.5), Vector3(1.85, 1.70, 1.55), -26.0, false, 12.60],
		["R36_NorthRidgeRock_W3", Vector3(-76.0, 12.60 - 0.15, -281.5), Vector3(1.70, 1.55, 1.50), 34.0, true, 12.60],
		["R36_NorthRidgeRock_W4", Vector3(-83.0, 12.60 - 0.15, -264.0), Vector3(1.40, 1.30, 1.60), -12.0, false, 12.60],
		["R36_NorthRidgeRock_E1", Vector3( 44.0, 11.60 - 0.15, -283.5), Vector3(1.55, 1.40, 1.40), -18.0, true, 11.60],
		["R36_NorthRidgeRock_E2", Vector3( 60.0, 11.60 - 0.15, -284.5), Vector3(1.85, 1.65, 1.55), 24.0, false, 11.60],
		["R36_NorthRidgeRock_E3", Vector3( 76.0, 11.60 - 0.15, -281.5), Vector3(1.70, 1.50, 1.50), -34.0, true, 11.60],
		["R36_NorthRidgeRock_E4", Vector3( 83.0, 11.60 - 0.15, -264.0), Vector3(1.40, 1.25, 1.60), 14.0, false, 11.60],
	]
	for rr: Array in ridge_rocks:
		var fy: float = float(rr[5])
		_h._add_outskirts_boulder(
			g, str(rr[0]), rr[1] as Vector3, rr[2] as Vector3,
			float(rr[3]), bool(rr[4]), fy + 0.35, fy
		)

	var skyline_trees: Array[Array] = [
		["cypress",      Vector3(-37.5, 12.60, -281.0), 1.32,  14.0, Color(0.75, 0.83, 0.71)],
		["pine_tall",    Vector3(-52.0, 12.60, -279.0), 1.36, -32.0, Color(0.80, 0.85, 0.74)],
		["pine_cluster", Vector3(-68.5, 12.60, -279.5), 1.28,  52.0, Color(0.74, 0.81, 0.69)],
		["cypress",      Vector3(-81.5, 12.60, -272.0), 1.30, -18.0, Color(0.76, 0.84, 0.72)],
		["cypress",      Vector3( 37.5, 11.60, -281.0), 1.32, -14.0, Color(0.75, 0.83, 0.71)],
		["pine_tall",    Vector3( 52.0, 11.60, -279.0), 1.36,  32.0, Color(0.80, 0.85, 0.74)],
		["pine_cluster", Vector3( 68.5, 11.60, -279.5), 1.28, -52.0, Color(0.74, 0.81, 0.69)],
		["cypress",      Vector3( 81.5, 11.60, -272.0), 1.30,  18.0, Color(0.76, 0.84, 0.72)],
		["cypress",      Vector3(-31.5, _h.PASS_Y, -281.0), 1.26,  24.0, Color(0.76, 0.84, 0.72)],
		["cypress",      Vector3( 31.5, _h.PASS_Y, -281.0), 1.26, -24.0, Color(0.76, 0.84, 0.72)],
	]
	for sti: int in range(skyline_trees.size()):
		var st_d: Array = skyline_trees[sti]
		var kind: String = str(st_d[0])
		var tp: Vector3 = st_d[1] as Vector3
		var sc: float = float(st_d[2])
		var yaw: float = float(st_d[3])
		var tint: Color = st_d[4] as Color
		var tn: Node3D
		if kind == "pine_tall":
			tn = _Trees3D.add_3d_pine_tall(g, _h._mats, "R36_SkylineTree_%d" % sti, tp, sc, yaw, tint)
		elif kind == "pine_cluster":
			tn = _Trees3D.add_3d_pine_cluster(g, _h._mats, "R36_SkylineTree_%d" % sti, tp, sc, yaw, tint)
		else:
			tn = _Trees3D.add_3d_cypress(g, _h._mats, "R36_SkylineTree_%d" % sti, tp, sc, yaw, tint)
		_h._upgrade_foliage_to_r29_low_sway(tn)
		_h._record_audit("r36_skyline_tree_%d" % sti, "tree", tp, Vector3(1.2, 5.2, 1.2), tp.y, tn)
	_h._tree_count += skyline_trees.size()


func _build_r37_perimeters_and_trees() -> void:
	var g: Node3D = _h._make_group("R37_PerimetersAndTrees")

	# Safety split-rail cliff guardrails on side/west rims + OPEN carved stone balustrade on +26m North Cliff Vista!
	_h._add_split_rail_fence(g, "R37_AltarWestFence", Vector3(-37.2, _h.H_Z9_ALTAR_Y, -455.2), Vector3(-37.2, _h.H_Z9_ALTAR_Y, -406.8))
	_h._add_split_rail_fence(g, "R37_AltarEastFence", Vector3( 37.2, _h.H_Z9_ALTAR_Y, -455.2), Vector3( 37.2, _h.H_Z9_ALTAR_Y, -406.8))
	_h._add_split_rail_fence(g, "R37_T3WestFence", Vector3(-87.2, _h.H_T3_Y, -405.2), Vector3(-87.2, _h.H_T3_Y, -328.8))
	_h._add_split_rail_fence(g, "R37_EastRimFence", Vector3( 87.2, _h.H_BASE_Y, -327.2), Vector3(87.2, _h.H_BASE_Y, -290.8))

	# Open Carved Stone North Balustrade (`z = -455.20, x = -36.8..+36.8`) opening 85% view to sky & Alpine peaks!
	_h._mats.add_solid_prop_box(
		g, "R37_AltarNorthBalustrade_GuardrailSill", Vector3(0.0, _h.H_Z9_ALTAR_Y + 0.12, -455.20),
		Vector3(73.60, 0.24, 0.46), Vector3.ZERO, "r36_ruins_carved_stone", 3.2, Color(0.89, 0.87, 0.82), _h.LAYER_SOLID | _h.LAYER_GUARDRAIL, true
	)
	_h._mats.add_world_collider_box(
		g, "R37_AltarNorthBalustrade_Guard22", Vector3(0.0, _h.H_Z9_ALTAR_Y + 1.10, -455.20),
		Vector3(74.40, 2.20, 0.50), 0.0, _h.LAYER_GUARDRAIL, true
	)
	_h._mats.add_solid_prop_box(
		g, "R37_AltarNorthBalustrade_Handrail", Vector3(0.0, _h.H_Z9_ALTAR_Y + 0.94, -455.20),
		Vector3(73.60, 0.14, 0.38), Vector3.ZERO, "r36_ruins_carved_stone", 3.2, Color(0.92, 0.90, 0.85), _h.LAYER_SOLID | _h.LAYER_GUARDRAIL, true
	)
	for b_i: int in range(31):
		var bx_s: float = -34.8 + float(b_i) * 2.32
		var is_sentinel: bool = (absf(absf(bx_s) - 14.0) < 1.0 or absf(absf(bx_s) - 25.5) < 1.0)
		if is_sentinel:
			var sh_p: float = 2.15 if absf(bx_s) > 20.0 else 1.72
			_h._mats.add_solid_prop_box(
				g, "R37_NorthVistaSentinel_%d" % b_i, Vector3(bx_s, _h.H_Z9_ALTAR_Y + 0.24 + sh_p * 0.5, -455.20),
				Vector3(0.68, sh_p, 0.68), Vector3.ZERO, "r36_ruins_carved_stone", 2.0, Color(0.88, 0.86, 0.81), _h.LAYER_SOLID | _h.LAYER_GUARDRAIL, true
			)
			_h._mats.add_solid_prop_box(
				g, "R37_NorthVistaSentinelCap_%d" % b_i, Vector3(bx_s, _h.H_Z9_ALTAR_Y + 0.24 + sh_p + 0.12, -455.20),
				Vector3(0.84, 0.24, 0.84), Vector3.ZERO, "r36_ruins_carved_stone", 1.6, Color(0.58, 0.46, 0.28), _h.LAYER_SOLID | _h.LAYER_GUARDRAIL, true
			)
		else:
			_h._mats.add_solid_prop_box(
				g, "R37_NorthBaluster_%d" % b_i, Vector3(bx_s, _h.H_Z9_ALTAR_Y + 0.55, -455.20),
				Vector3(0.24, 0.64, 0.24), Vector3.ZERO, "r36_ruins_carved_stone", 1.4, Color(0.90, 0.88, 0.83), _h.LAYER_SOLID | _h.LAYER_GUARDRAIL, true
			)

	# Mossy Cliff Crags framing the +26m Altar wings & North Cliff edge (strictly outside arena lanes!)
	for ab_spec: Array in [
		["R37_AltarCrag_NW", Vector3(-31.5, _h.H_Z9_ALTAR_Y - 0.14, -451.5), Vector3(1.65, 1.85, 1.60),  28.0, true],
		["R37_AltarCrag_NE", Vector3( 31.5, _h.H_Z9_ALTAR_Y - 0.14, -451.5), Vector3(1.65, 1.85, 1.60), -28.0, false],
		["R37_AltarCrag_SW", Vector3(-32.8, _h.H_Z9_ALTAR_Y - 0.14, -412.5), Vector3(1.50, 1.70, 1.50), -36.0, false],
		["R37_AltarCrag_SE", Vector3( 32.8, _h.H_Z9_ALTAR_Y - 0.14, -412.5), Vector3(1.50, 1.70, 1.50),  36.0, true],
	]:
		_h._add_outskirts_boulder(g, str(ab_spec[0]), ab_spec[1] as Vector3, ab_spec[2] as Vector3, float(ab_spec[3]), bool(ab_spec[4]), _h.H_Z9_ALTAR_Y + 0.4, _h.H_Z9_ALTAR_Y)

	var tree_specs: Array[Array] = [
		["pine_tall",    Vector3(-22.2, 17.10, -304.0), 1.24,  22.0, Color(0.78, 0.85, 0.72)],
		["cypress",      Vector3( 22.2, 17.10, -304.0), 1.24, -18.0, Color(0.75, 0.83, 0.71)],
		["pine_cluster", Vector3(-22.6, 15.85, -319.5), 1.04,  48.0, Color(0.74, 0.81, 0.69)],
		["pine_tall",    Vector3( 22.6, 15.85, -319.5), 1.20, -40.0, Color(0.80, 0.86, 0.74)],
		["cypress",      Vector3(-18.2, _h.H_BASE_Y, -325.8), 1.16,  30.0, Color(0.76, 0.84, 0.72)],
		["oak_organic",  Vector3( 18.2, _h.H_BASE_Y, -325.8), 1.12, -28.0, Color(0.96, 0.90, 0.72)],
		["pine_tall",    Vector3( 15.5, _h.H_BASE_Y, -342.0), 1.18,  34.0, Color(0.80, 0.86, 0.74)],
		["cypress",      Vector3( 16.0, _h.H_BASE_Y, -374.0), 1.22, -16.0, Color(0.76, 0.84, 0.72)],
		["oak_organic",  Vector3( 36.0, _h.H_BASE_Y, -398.5), 1.14,  84.0, Color(0.98, 0.90, 0.72)],
		["pine_tall",    Vector3( 62.5, _h.H_BASE_Y, -399.5), 1.20, -52.0, Color(0.80, 0.86, 0.74)],
		["cypress",      Vector3( 52.0, _h.H_BASE_Y, -312.0), 1.18,  14.0, Color(0.75, 0.83, 0.71)],
		["pine_cluster", Vector3( 72.0, _h.H_BASE_Y, -310.0), 1.00,  68.0, Color(0.74, 0.81, 0.69)],
		["pine_tall",    Vector3(-68.0, _h.H_BASE_Y, -312.0), 1.18, -32.0, Color(0.80, 0.86, 0.74)],
		["oak_organic",  Vector3(-38.0, _h.H_T2_Y,   -334.0), 1.12,  28.0, Color(0.98, 0.91, 0.72)],
		["cypress",      Vector3(-82.0, _h.H_T3_Y,   -394.0), 1.26,  16.0, Color(0.76, 0.84, 0.72)],
		["pine_tall",    Vector3(-72.0, _h.H_T3_Y,   -400.0), 1.22, -44.0, Color(0.80, 0.86, 0.74)],
		["pine_cluster", Vector3(-68.0, _h.H_T3_Y,   -365.0), 1.06,  26.0, Color(0.74, 0.82, 0.70)],
		["cypress",      Vector3(-82.5, _h.H_T3_Y,   -354.0), 1.22, -20.0, Color(0.76, 0.84, 0.72)],
		["cypress",      Vector3(-32.5, _h.H_Z9_ALTAR_Y, -418.0), 1.24,  24.0, Color(0.75, 0.83, 0.71)],
		["cypress",      Vector3( 32.5, _h.H_Z9_ALTAR_Y, -418.0), 1.24, -24.0, Color(0.75, 0.83, 0.71)],
		["pine_cluster", Vector3(-28.5, _h.H_Z9_ALTAR_Y, -432.0), 1.08,  38.0, Color(0.74, 0.81, 0.69)],
		["pine_cluster", Vector3( 28.5, _h.H_Z9_ALTAR_Y, -432.0), 1.08, -38.0, Color(0.74, 0.81, 0.69)],
		["pine_tall",    Vector3(-33.5, _h.H_Z9_ALTAR_Y, -445.0), 1.26,  52.0, Color(0.80, 0.86, 0.74)],
		["pine_tall",    Vector3( 33.5, _h.H_Z9_ALTAR_Y, -445.0), 1.26, -52.0, Color(0.80, 0.86, 0.74)],
		["cypress",      Vector3(-23.0, _h.H_Z9_ALTAR_Y, -451.0), 1.14,  18.0, Color(0.76, 0.84, 0.72)],
		["cypress",      Vector3( 23.0, _h.H_Z9_ALTAR_Y, -451.0), 1.14, -18.0, Color(0.76, 0.84, 0.72)],
		["pine_cluster", Vector3( 82.8, 24.40, -385.5), 1.12,  38.0, Color(0.74, 0.82, 0.69)],
		["cypress",      Vector3( 82.8, 24.40, -366.5), 1.22, -26.0, Color(0.76, 0.84, 0.72)],
	]
	_h._r37_tree_count = 0
	for ti: int in range(tree_specs.size()):
		var ts: Array = tree_specs[ti]
		var kind: String = str(ts[0])
		var tp: Vector3 = ts[1] as Vector3
		var sc: float = float(ts[2])
		var yaw: float = float(ts[3])
		var tint: Color = ts[4] as Color
		var tn: Node3D
		if kind == "pine_tall":
			tn = _Trees3D.add_3d_pine_tall(g, _h._mats, "R37_Tree_%d" % ti, tp, sc, yaw, tint)
		elif kind == "pine_cluster":
			tn = _Trees3D.add_3d_pine_cluster(g, _h._mats, "R37_Tree_%d" % ti, tp, sc, yaw, tint)
		elif kind == "cypress":
			tn = _Trees3D.add_3d_cypress(g, _h._mats, "R37_Tree_%d" % ti, tp, sc, yaw, tint)
		else:
			tn = _Trees3D.add_3d_oak_organic(g, _h._mats, "R37_Tree_%d" % ti, tp, sc, yaw, tint)
		_h._upgrade_foliage_to_r29_low_sway(tn)
		_h._record_audit("r37_tree_%d" % ti, "tree", tp, Vector3(1.2, 5.2, 1.2), tp.y, tn)
		_h._r37_tree_count += 1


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
	var g: Node3D = _h._make_group("R37_WindbellFlowerMeadows")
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
		{"x0": -28.0, "x1": -13.0, "z0": -401.0, "z1": -330.0, "y": _h.H_T1_Y, "w": 0.15},
		{"x0": -58.0, "x1": -31.5, "z0": -358.0, "z1": -330.0, "y": _h.H_T2_Y, "w": 0.21},
		{"x0": -46.5, "x1": -31.5, "z0": -401.0, "z1": -372.0, "y": _h.H_T2_Y, "w": 0.14},
		{"x0": -85.5, "x1": -61.5, "z0": -358.0, "z1": -330.0, "y": _h.H_T3_Y, "w": 0.15},
		{"x0": -85.5, "x1": -49.5, "z0": -403.0, "z1": -362.0, "y": _h.H_T3_Y, "w": 0.19},
		{"x0": -18.5, "x1": -5.0,  "z0": -326.0, "z1": -298.0, "y": _h.H_BASE_Y, "w": 0.05},
		{"x0":   5.0, "x1": 18.5,  "z0": -326.0, "z1": -298.0, "y": _h.H_BASE_Y, "w": 0.04},
		{"x0": -36.5, "x1": -25.0, "z0": -452.5, "z1": -408.0, "y": _h.H_Z9_ALTAR_Y, "w": 0.035},
		{"x0":  25.0, "x1":  36.5, "z0": -452.5, "z1": -408.0, "y": _h.H_Z9_ALTAR_Y, "w": 0.035},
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
	var amber_mat: ShaderMaterial = _h._mats.get_highlands_flower_blades_3d_mat("amber")
	var sky_mat: ShaderMaterial = _h._mats.get_highlands_flower_blades_3d_mat("sky")
	var grass_mat: ShaderMaterial = _h._mats.get_highlands_flower_blades_3d_mat("meadow")

	var c_before: int = _h._foliage_chunks.size()
	_spawn_chunked_multimeshes(g, "R37_AmberWindbells3D_MMI", flower_mesh, amber_mat, amber_xfs, amber_cust, 56.0, 86.0)
	_spawn_chunked_multimeshes(g, "R37_SkyWindbells3D_MMI", flower_mesh, sky_mat, sky_xfs, sky_cust, 56.0, 86.0)
	_spawn_chunked_multimeshes(g, "R37_HighlandGrass3D_MMI", grass_mesh, grass_mat, grass_xfs, grass_cust, 56.0, 86.0)

	# Clustered mossy field rocks & Mediterranean shrubs breaking bare plateaus (0 shadow pass, <=82m cull)
	var rock_xfs: Array[Transform3D] = []
	var rock_cust: Array[Color] = []
	var shrub_xfs: Array[Transform3D] = []
	var shrub_cust: Array[Color] = []
	var extra_zones: Array[Dictionary] = flower_zones.duplicate()
	extra_zones.append({"x0": 26.0, "x1": 84.0, "z0": -325.0, "z1": -294.0, "y": _h.H_BASE_Y, "w": 0.14})
	extra_zones.append({"x0": -84.0, "x1": -26.0, "z0": -325.0, "z1": -294.0, "y": _h.H_BASE_Y, "w": 0.14})
	for zd_e: Dictionary in extra_zones:
		var qr: int = int(round(260.0 * float(zd_e["w"])))
		var qs2: int = int(round(320.0 * float(zd_e["w"])))
		_scatter_r37_tufts(rng, zd_e, qr, rock_xfs, rock_cust, 0.36, 0.92, 0.24, 0.62, false, [])
		_scatter_r37_tufts(rng, zd_e, qs2, shrub_xfs, shrub_cust, 0.66, 1.24, 0.44, 0.80, false, [])
	var rock_src: Material = _h._mats.get_world_mat("r36_outskirts_cliff_rock", Vector2.ONE, Color.WHITE, false, false)
	var rock_mesh: ArrayMesh = _build_wilderness_rock_mesh(rock_src)
	var rock_mat: Material = rock_mesh.surface_get_material(0)
	var shrub_mesh: ArrayMesh = _build_wilderness_shrub_mesh()
	var shrub_mat: StandardMaterial3D = StandardMaterial3D.new()
	var grass_src: Material = _h._mats.get_world_mat("r36_outskirts_meadow_grass", Vector2.ONE, Color.WHITE, false, false)
	if grass_src is ShaderMaterial:
		shrub_mat.albedo_texture = (grass_src as ShaderMaterial).get_shader_parameter("albedo_tex") as Texture2D
	elif grass_src is StandardMaterial3D:
		shrub_mat.albedo_texture = (grass_src as StandardMaterial3D).albedo_texture
	shrub_mat.albedo_color = Color(0.68, 0.90, 0.44)
	shrub_mat.roughness = 0.94
	shrub_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	shrub_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	shrub_mat.vertex_color_use_as_albedo = true
	shrub_mat.uv1_scale = Vector3(2.4, 2.4, 1.0)
	_spawn_chunked_multimeshes(g, "R37_WildernessRocks_MMI", rock_mesh, rock_mat, rock_xfs, rock_cust, 36.0, 56.0)
	_spawn_chunked_multimeshes(g, "R37_WildernessShrubs_MMI", shrub_mesh, shrub_mat, shrub_xfs, shrub_cust, 36.0, 56.0)

	while _h._foliage_chunks.size() > c_before:
		var popped: MultiMeshInstance3D = _h._foliage_chunks.pop_back() as MultiMeshInstance3D
		if popped != null:
			_h._r37_foliage_chunks.append(popped)

	_h._r37_amber_flower_count = amber_xfs.size()
	_h._r37_sky_flower_count = sky_xfs.size()
	_h._r37_grass_count = grass_xfs.size()


func _emit_smooth_dome(
	st: SurfaceTool, ctr: Vector3, rx: float, ry: float, rz: float,
	rings: int, segs: int, col_bot: Color, col_top: Color, up_bias: float,
	crag_amp: float = 0.14, phase_seed: float = 0.0
) -> void:
	for r: int in range(rings):
		var v0: float = float(r) / float(rings)
		var v1: float = float(r + 1) / float(rings)
		var phi0: float = v0 * PI * 0.56
		var phi1: float = v1 * PI * 0.56
		var y0: float = cos(phi0)
		var y1: float = cos(phi1)
		var r0: float = sin(phi0)
		var r1: float = sin(phi1)
		var c0: Color = col_top.lerp(col_bot, v0)
		var c1: Color = col_top.lerp(col_bot, v1)
		for s: int in range(segs):
			var u0: float = float(s) / float(segs)
			var u1: float = float(s + 1) / float(segs)
			var th0: float = u0 * TAU
			var th1: float = u1 * TAU
			var j00: float = 1.0 + crag_amp * sin(th0 * 5.0 + float(r) * 1.4 + phase_seed) * cos(th0 * 2.0 - phase_seed * 0.7)
			var j10: float = 1.0 + crag_amp * sin(th1 * 5.0 + float(r) * 1.4 + phase_seed) * cos(th1 * 2.0 - phase_seed * 0.7)
			var j01: float = 1.0 + crag_amp * sin(th0 * 5.0 + float(r + 1) * 1.4 + phase_seed) * cos(th0 * 2.0 - phase_seed * 0.7)
			var j11: float = 1.0 + crag_amp * sin(th1 * 5.0 + float(r + 1) * 1.4 + phase_seed) * cos(th1 * 2.0 - phase_seed * 0.7)
			var n00: Vector3 = Vector3(r0 * cos(th0), y0, r0 * sin(th0)).lerp(Vector3.UP, up_bias).normalized()
			var n10: Vector3 = Vector3(r0 * cos(th1), y0, r0 * sin(th1)).lerp(Vector3.UP, up_bias).normalized()
			var n01: Vector3 = Vector3(r1 * cos(th0), y1, r1 * sin(th0)).lerp(Vector3.UP, up_bias).normalized()
			var n11: Vector3 = Vector3(r1 * cos(th1), y1, r1 * sin(th1)).lerp(Vector3.UP, up_bias).normalized()
			var p00: Vector3 = ctr + Vector3(r0 * cos(th0) * rx * j00, y0 * ry, r0 * sin(th0) * rz * j00)
			var p10: Vector3 = ctr + Vector3(r0 * cos(th1) * rx * j10, y0 * ry, r0 * sin(th1) * rz * j10)
			var p01: Vector3 = ctr + Vector3(r1 * cos(th0) * rx * j01, y1 * ry, r1 * sin(th0) * rz * j01)
			var p11: Vector3 = ctr + Vector3(r1 * cos(th1) * rx * j11, y1 * ry, r1 * sin(th1) * rz * j11)
			st.set_color(c0); st.set_normal(n00); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_color(c1); st.set_normal(n01); st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
			st.set_color(c1); st.set_normal(n11); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			if r > 0:
				st.set_color(c0); st.set_normal(n00); st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
				st.set_color(c1); st.set_normal(n11); st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
				st.set_color(c0); st.set_normal(n10); st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)


func _build_wilderness_rock_mesh(mat: Material) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_emit_smooth_dome(st, Vector3(-0.04, -0.02, 0.0), 0.45, 0.23, 0.37, 4, 8, Color(0.58, 0.60, 0.54), Color(0.98, 0.96, 0.90), 0.24, 0.16, 0.4)
	_emit_smooth_dome(st, Vector3(0.22, -0.03, 0.12), 0.30, 0.17, 0.27, 4, 7, Color(0.56, 0.58, 0.52), Color(0.96, 0.94, 0.88), 0.24, 0.18, 1.9)
	var rock_std: StandardMaterial3D = StandardMaterial3D.new()
	if mat is ShaderMaterial:
		rock_std.albedo_texture = (mat as ShaderMaterial).get_shader_parameter("albedo_tex") as Texture2D
	elif mat is StandardMaterial3D:
		rock_std.albedo_texture = (mat as StandardMaterial3D).albedo_texture
	rock_std.albedo_color = Color(0.88, 0.85, 0.78)
	rock_std.roughness = 0.94
	rock_std.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	rock_std.vertex_color_use_as_albedo = true
	rock_std.uv1_scale = Vector3(1.8, 1.8, 1.0)
	st.set_material(rock_std)
	return st.commit()


func _build_wilderness_shrub_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_emit_smooth_dome(st, Vector3(0.0, 0.01, 0.0), 0.46, 0.25, 0.44, 4, 8, Color(0.62, 0.68, 0.56), Color(1.00, 1.00, 0.94), 0.52, 0.18, 0.8)
	for li: int in range(3):
		var la: float = float(li) * (TAU / 3.0) + 0.35
		_emit_smooth_dome(
			st, Vector3(cos(la) * 0.28, -0.02, sin(la) * 0.28),
			0.36, 0.19, 0.35, 4, 8, Color(0.60, 0.66, 0.54), Color(0.98, 0.99, 0.92), 0.52, 0.18, float(li) * 2.1
		)
	return st.commit()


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
