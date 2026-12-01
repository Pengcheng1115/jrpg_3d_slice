extends R38LightingRig
class_name R39LightingRig

## Round 39 Continental Horizon & South-Only Ocean Lighting Rig.
## - Preserves R34/R36/R37/R38 golden-hour sun/fill/bounce lighting, battle cinema
##   post-grading, South Bay island/peak clearance, and circling birds / godrays.
## - Replaces the 360-deg `OuterSea_Horizon360` ring with a South-only ocean sheet
##   covering `z >= +48.0m` outside harbor bay & continental shoreline.
## - Builds a vast green-and-golden continental plains & rolling hills backdrop across
##   East, North, and West (`r <= 1650m`, `+8.62m` beside E/W roads rising smoothly to
##   `+25.58m..+56m` alpine foothills north of `z=-470m`, flaring south coastline on far
##   E/W flanks so ZERO blue sea appears behind East/West/North World Gates -> 0 ZF2).
## - Pushes `OuterRollingHill_*` and `MountainPeak360_*` cleanly outside East Road (`x > 385`),
##   West Road (`x < -385`), and North World Gate (`z < -690`), and removes stray outer wheat.

var _r39_continental_plains_built: bool = false
var _r39_south_only_sea_built: bool = false
var _r39_pushed_east_hills: int = 0
var _r39_pushed_west_hills: int = 0
var _r39_pushed_north_hills: int = 0
var _r39_filtered_wheat_count: int = 0


func _configure_golden_hour_lighting() -> void:
	super._configure_golden_hour_lighting()
	if env != null:
		env.fog_depth_begin = 280.0
		env.fog_depth_end = 1350.0
		_base_fog_energy = env.fog_light_energy


func _build_horizon_backdrop(mats_obj: Object) -> void:
	if _backdrop_root != null and is_instance_valid(_backdrop_root):
		return
	super._build_horizon_backdrop(mats_obj)
	var mats: R27Mats = (mats_obj as R27Mats) if (mats_obj is R27Mats) else R30Materials.new()
	_replace_sea_with_south_only_and_continent(mats)


func _replace_sea_with_south_only_and_continent(mats: R27Mats) -> void:
	if _backdrop_root == null or not is_instance_valid(_backdrop_root):
		return

	# 1. Remove 360-deg horizon sea ring and replace with South-only ocean (`z >= +48.0m`)
	var old_sea: Node = _backdrop_root.get_node_or_null("OuterSea_Horizon360")
	if old_sea != null:
		_backdrop_root.remove_child(old_sea)
		old_sea.queue_free()

	_sea_mats.clear()
	var smat: ShaderMaterial = _make_horizon_water_mat(mats)
	smat.set_shader_parameter("mist_start_radius", 520.0)
	smat.set_shader_parameter("mist_end_radius", 1520.0)
	_sea_mats.append(smat)

	var south_sea: MeshInstance3D = MeshInstance3D.new()
	south_sea.name = "OuterSea_HorizonSouthOnly"
	south_sea.mesh = _build_south_only_sea_mesh(smat)
	south_sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	south_sea.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_backdrop_root.add_child(south_sea)
	mats.mark_no_batch(south_sea)
	_r39_south_only_sea_built = true

	# 2. Build continuous sunlit green continental plains & foothills across E/N/W (0 sky-blue haze)
	var plains_mat: Material = mats.get_triplanar_cliff_mat(
		0.05, Color("#6D7B68"), Color("#84B254"), -0.8, 0.0, Color("#9CBCD4"), 0.14, 0.0
	)
	var plains_mi: MeshInstance3D = MeshInstance3D.new()
	plains_mi.name = "ContinentalPlains_ENW_Backdrop"
	plains_mi.mesh = _build_continental_plains_mesh(plains_mat)
	plains_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plains_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	_backdrop_root.add_child(plains_mi)
	mats.mark_no_batch(plains_mi)
	_r39_continental_plains_built = true


func _continental_coast_z(x: float) -> float:
	var ax: float = absf(x)
	if ax <= 138.0:
		return ax * 0.56 - 12.0
	return clampf(65.28 + pow((ax - 138.0) / 220.0, 1.32) * 140.0, 65.28, 350.0)


func _build_south_only_sea_mesh(mat: Material) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y_sea: float = -0.70
	var rings: Array[float] = [155.00, 240.0, 480.0, 920.0, 1620.0]
	var ang_segs: int = 44
	var ang0_deg: float = 12.0
	var ang1_deg: float = 168.0

	for ri: int in range(rings.size() - 1):
		var r0: float = rings[ri]
		var r1: float = rings[ri + 1]
		for si: int in range(ang_segs):
			var a0: float = deg_to_rad(lerpf(ang0_deg, ang1_deg, float(si) / float(ang_segs)))
			var a1: float = deg_to_rad(lerpf(ang0_deg, ang1_deg, float(si + 1) / float(ang_segs)))
			var mid_a: float = (a0 + a1) * 0.5
			var mid_r: float = (r0 + r1) * 0.5
			var mid_x: float = cos(mid_a) * mid_r
			var mid_z: float = sin(mid_a) * mid_r
			if mid_z < 48.0:
				continue
			if mid_r < 160.2 and (rad_to_deg(mid_a) < 32.0 or rad_to_deg(mid_a) > 148.0):
				continue
			if mid_z < _continental_coast_z(mid_x) - 6.0:
				continue
			var p00: Vector3 = Vector3(cos(a0) * r0, y_sea, sin(a0) * r0)
			var p10: Vector3 = Vector3(cos(a0) * r1, y_sea, sin(a0) * r1)
			var p11: Vector3 = Vector3(cos(a1) * r1, y_sea, sin(a1) * r1)
			var p01: Vector3 = Vector3(cos(a1) * r0, y_sea, sin(a1) * r0)
			st.set_normal(Vector3.UP)
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(p00.x * 0.02, p00.z * 0.02)); st.add_vertex(p00)
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(p10.x * 0.02, p10.z * 0.02)); st.add_vertex(p10)
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(p11.x * 0.02, p11.z * 0.02)); st.add_vertex(p11)
			st.set_normal(Vector3.UP)
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(p00.x * 0.02, p00.z * 0.02)); st.add_vertex(p00)
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(p11.x * 0.02, p11.z * 0.02)); st.add_vertex(p11)
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(p01.x * 0.02, p01.z * 0.02)); st.add_vertex(p01)

	var mesh: ArrayMesh = st.commit()
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)
	return mesh


func _continental_y(x: float, z: float) -> float:
	var r: float = sqrt(x * x + z * z)
	var undul: float = sin(x * 0.0085 + z * 0.0065) * 2.8 + cos(x * 0.0055 - z * 0.0105) * 2.1
	var outer_hill: float = clampf((r - 280.0) / 800.0, 0.0, 1.0) * 18.0 + pow(clampf((r - 450.0) / 1000.0, 0.0, 1.0), 1.35) * 16.0
	var north_lift: float = (1.0 - smoothstep(-470.0, -170.0, z)) * (25.58 - 8.62)

	var clear_town: float = smoothstep(162.0, 215.0, r)
	var ew_out: float = maxf(0.0, maxf(absf(z) - 44.0, absf(x) - 368.0))
	var clear_ew: float = smoothstep(0.0, 52.0, ew_out)
	var ngate_out: float = maxf(0.0, maxf(absf(x) - 32.0, maxf(-646.0 - z, z - (-458.0))))
	var clear_ngate: float = smoothstep(0.0, 52.0, ngate_out)

	var hill_amt: float = maxf(0.0, outer_hill + undul * 0.70 + 2.4) * clear_town * clear_ew * clear_ngate
	var y: float = 8.62 + north_lift + hill_amt

	# Strictly keep continental ground beneath R34 East Brook (7.20m) & R37 Highlands LakeBed (9.80m)
	if absf(x) < 126.0 and z > -464.0 and z < -140.0:
		var t_x: float = smoothstep(92.0, 126.0, absf(x))
		var ceiling_y: float = 5.80 if z > -294.0 else lerpf(7.60, 25.58, 1.0 - smoothstep(-464.0, -445.0, z))
		y = lerpf(minf(y, ceiling_y), y, t_x)

	var cz: float = _continental_coast_z(x)
	if z > cz - 18.0:
		var t_coast: float = smoothstep(cz - 18.0, cz + 4.0, z)
		y = lerpf(y, -2.45, t_coast)
	return y


func _is_bay_or_city_cell(x0: float, x1: float, z0: float, z1: float) -> bool:
	var corners: Array[Vector2] = [
		Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1),
	]
	var all_in_city: bool = true
	var all_in_sea: bool = true
	for c: Vector2 in corners:
		if c.length() >= 146.0:
			all_in_city = false
		if c.y <= _continental_coast_z(c.x) + 12.0:
			all_in_sea = false
	return all_in_city or all_in_sea


func _build_continental_plains_mesh(mat: Material) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step: float = 32.0
	var min_x: float = -1632.0
	var max_x: float = 1632.0
	var min_z: float = -1632.0
	var max_z: float = 384.0
	var nx: int = int(round((max_x - min_x) / step))
	var nz: int = int(round((max_z - min_z) / step))

	for ix: int in range(nx):
		var x0: float = min_x + float(ix) * step
		var x1: float = x0 + step
		for iz: int in range(nz):
			var z0: float = min_z + float(iz) * step
			var z1: float = z0 + step
			var cx: float = (x0 + x1) * 0.5
			var cz: float = (z0 + z1) * 0.5
			if sqrt(cx * cx + cz * cz) > 1650.0:
				continue
			if _is_bay_or_city_cell(x0, x1, z0, z1):
				continue

			var p00: Vector3 = Vector3(x0, _continental_y(x0, z0), z0)
			var p10: Vector3 = Vector3(x1, _continental_y(x1, z0), z0)
			var p11: Vector3 = Vector3(x1, _continental_y(x1, z1), z1)
			var p01: Vector3 = Vector3(x0, _continental_y(x0, z1), z1)
			var n0: Vector3 = (p11 - p00).cross(p10 - p00).normalized()
			var n1: Vector3 = (p01 - p00).cross(p11 - p00).normalized()
			if n0.y < 0.0:
				n0 = -n0
			if n1.y < 0.0:
				n1 = -n1

			st.set_normal(n0)
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(p00.x * 0.025, p00.z * 0.025)); st.add_vertex(p00)
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(p10.x * 0.025, p10.z * 0.025)); st.add_vertex(p10)
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(p11.x * 0.025, p11.z * 0.025)); st.add_vertex(p11)

			st.set_normal(n1)
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(p00.x * 0.025, p00.z * 0.025)); st.add_vertex(p00)
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(p11.x * 0.025, p11.z * 0.025)); st.add_vertex(p11)
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(p01.x * 0.025, p01.z * 0.025)); st.add_vertex(p01)

	st.generate_tangents()
	var mesh: ArrayMesh = st.commit()
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)
	return mesh


func _reposition_northern_outer_hills() -> void:
	super._reposition_northern_outer_hills()
	if _backdrop_root == null or not is_instance_valid(_backdrop_root):
		return

	_r39_pushed_east_hills = 0
	_r39_pushed_west_hills = 0
	_r39_pushed_north_hills = 0

	for ch: Node in _backdrop_root.get_children():
		if not (ch is Node3D):
			continue
		var nm: String = String(ch.name)
		if not (nm.begins_with("OuterRollingHill_") or nm.begins_with("MountainPeak360_")):
			continue
		var hn: Node3D = ch as Node3D
		var p: Vector3 = hn.position
		if p.z > 135.0 and absf(p.x) < 280.0:
			continue # Keep R38 southern ocean horizon peaks/islands untouched

		var is_peak: bool = nm.begins_with("MountainPeak360_")
		var changed: bool = false

		# North World Gate & Extended Highway clearance (strictly z <= -690 inside corridor |x| < 280)
		if p.z < -80.0 and absf(p.x) < 280.0 and p.z > -690.0:
			var n_dir: Vector2 = Vector2(p.x, p.z).normalized()
			if n_dir.length_squared() < 0.0001:
				n_dir = Vector2(0.0, -1.0)
			var n_r: float = 805.0 if is_peak else 715.0
			p.x = n_dir.x * n_r
			p.z = minf(-692.0 - float(_r39_pushed_north_hills % 3) * 18.0, n_dir.y * n_r)
			_r39_pushed_north_hills += 1
			changed = true

		# East Royal Trade Road & Extended clearance (x > 385)
		if p.x > 65.0 and p.z > -200.0 and p.z < 120.0 and p.x < 395.0:
			var min_ex: float = 470.0 if is_peak else 390.0
			p.x = min_ex + float(_r39_pushed_east_hills % 3) * 18.0
			_r39_pushed_east_hills += 1
			changed = true

		# West Emerald Forest Avenue & Extended clearance (x < -385)
		if p.x < -65.0 and p.z > -200.0 and p.z < 120.0 and p.x > -395.0:
			var min_wx: float = -470.0 if is_peak else -390.0
			p.x = min_wx - float(_r39_pushed_west_hills % 3) * 18.0
			_r39_pushed_west_hills += 1
			changed = true

		if changed or p.z <= 120.0:
			p.y = maxf(p.y, _continental_y(p.x, p.z) - 2.4)
			hn.position = p


func _filter_outer_wheat_instances() -> void:
	super._filter_outer_wheat_instances()
	_r39_filtered_wheat_count = 0
	if _wheat_mmi == null or not is_instance_valid(_wheat_mmi):
		return
	var old_mm: MultiMesh = _wheat_mmi.multimesh
	if old_mm == null or old_mm.instance_count <= 0:
		return

	var kept: Array[Transform3D] = []
	for i: int in range(old_mm.instance_count):
		var xf: Transform3D = old_mm.get_instance_transform(i)
		var o: Vector3 = xf.origin
		var r_xz: float = Vector2(o.x, o.z).length()
		var drop: bool = false
		if r_xz >= 88.0 and r_xz <= 165.0 and o.z <= 86.0:
			drop = true
		elif o.x >= 88.0 and o.x <= 362.0 and absf(o.z) <= 44.0:
			drop = true
		elif o.x <= -88.0 and o.x >= -362.0 and absf(o.z) <= 44.0:
			drop = true
		elif absf(o.x) <= 34.0 and o.z >= -646.0 and o.z <= -450.0:
			drop = true
		if drop:
			_r39_filtered_wheat_count += 1
			continue
		kept.append(xf)

	if _r39_filtered_wheat_count == 0:
		return
	if kept.is_empty():
		_wheat_mmi.visible = false
		return

	var new_mm: MultiMesh = MultiMesh.new()
	new_mm.transform_format = MultiMesh.TRANSFORM_3D
	new_mm.instance_count = kept.size()
	new_mm.mesh = old_mm.mesh
	for idx: int in range(kept.size()):
		new_mm.set_instance_transform(idx, kept[idx])
	_wheat_mmi.multimesh = new_mm


func get_lighting_summary() -> Dictionary:
	var summary: Dictionary = super.get_lighting_summary()
	summary["r39_continental_plains_built"] = _r39_continental_plains_built
	summary["r39_south_only_sea_built"] = _r39_south_only_sea_built
	summary["r39_pushed_east_hills"] = _r39_pushed_east_hills
	summary["r39_pushed_west_hills"] = _r39_pushed_west_hills
	summary["r39_pushed_north_hills"] = _r39_pushed_north_hills
	summary["r39_wheat_filtered"] = _r39_filtered_wheat_count
	summary["fog_depth_end"] = snappedf(env.fog_depth_end, 0.1) if env != null else 0.0
	return summary
