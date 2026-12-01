extends R29LightingRig
class_name R30LightingRig

## Round 30 4-Tier Concentric Mountain Capital Lighting Rig & 360-Degree Scenic Horizon.
## - Matches R = 112m, 4-tier (0m / +9m / +18m / +24m) circular mountain capital.
## - Camera near = 0.45m, far = 1350.0m; directional_shadow_blend_splits = true,
##   directional_shadow_max_distance = 175.0m, shadow_bias = 0.025, shadow_normal_bias = 0.85.
## - Horizon sea at Y = -0.70m:
##   * Single welded 360-deg seamless ring r = 155.00..1500.0m outside terrain harbor/coastal water (r <= 154.96m)
##   * Deep ocean seabed at Y = -4.00m (0.20m below terrain seabed -3.80m -> zero Z-fight)
## - Rolling green & golden-wheat outer hills strictly outside r >= 124m (zero town overlap),
##   20 alpine mountain peaks at r = 320..480m, 6 southern coastal islands at r = 210..290m,
##   30 birds circling above +28..+42m, and subtle dust/petals over +24m/+18m/+9m/0m tiers.

const R30_CAM_NEAR: float = 0.45
const R30_CAM_FAR: float = 1350.0


func setup_rig(p_cam: Camera3D = null, mats: Object = null) -> void:
	super.setup_rig(p_cam, mats)
	if hero_cam != null:
		hero_cam.near = R30_CAM_NEAR
		hero_cam.far = R30_CAM_FAR


func apply_hero_camera(pos: Vector3, tgt: Vector3, fov_deg: float = 48.0, preset_label: String = "custom") -> Dictionary:
	var res: Dictionary = super.apply_hero_camera(pos, tgt, fov_deg, preset_label)
	if hero_cam != null:
		hero_cam.near = R30_CAM_NEAR
		hero_cam.far = R30_CAM_FAR
	return res


func _build_seamless_sea_ring_360(
	r_inner: float,
	r_outer: float,
	y_level: float,
	ang_segs: int,
	rad_rings: Array[float],
	mat: Material
) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_segs: int = maxi(16, ang_segs)
	var rings: Array[float] = [r_inner]
	for rr: float in rad_rings:
		if rr > r_inner + 1.0 and rr < r_outer - 1.0:
			rings.append(rr)
	rings.append(r_outer)

	for ri: int in range(rings.size() - 1):
		var r0: float = rings[ri]
		var r1: float = rings[ri + 1]
		for si: int in range(n_segs):
			var a0: float = float(si) / float(n_segs) * TAU
			var d0: Vector3 = Vector3(1.0, 0.0, 0.0) if si == 0 else Vector3(cos(a0), 0.0, sin(a0))
			var a1: float = float(si + 1) / float(n_segs) * TAU
			var d1: Vector3 = Vector3(1.0, 0.0, 0.0) if si == n_segs - 1 else Vector3(cos(a1), 0.0, sin(a1))

			var p00: Vector3 = Vector3(d0.x * r0, y_level, d0.z * r0)
			var p10: Vector3 = Vector3(d0.x * r1, y_level, d0.z * r1)
			var p11: Vector3 = Vector3(d1.x * r1, y_level, d1.z * r1)
			var p01: Vector3 = Vector3(d1.x * r0, y_level, d1.z * r0)

			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(p00.x * 0.02, p00.z * 0.02))
			st.add_vertex(p00)
			st.set_uv(Vector2(p10.x * 0.02, p10.z * 0.02))
			st.add_vertex(p10)
			st.set_uv(Vector2(p11.x * 0.02, p11.z * 0.02))
			st.add_vertex(p11)

			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(p00.x * 0.02, p00.z * 0.02))
			st.add_vertex(p00)
			st.set_uv(Vector2(p11.x * 0.02, p11.z * 0.02))
			st.add_vertex(p11)
			st.set_uv(Vector2(p01.x * 0.02, p01.z * 0.02))
			st.add_vertex(p01)

	var mesh: ArrayMesh = st.commit()
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)
	return mesh


func _configure_golden_hour_lighting() -> void:
	super._configure_golden_hour_lighting()
	if sun_light != null:
		sun_light.directional_shadow_blend_splits = true
		sun_light.directional_shadow_max_distance = 140.0
		sun_light.shadow_bias = 0.025
		sun_light.shadow_normal_bias = 0.85
		sun_light.shadow_blur = 1.35
		sun_light.shadow_opacity = 0.64
	if env != null:
		env.fog_depth_begin = 148.0
		env.fog_depth_end = 680.0
		env.fog_height = 10.0


func _build_horizon_backdrop(mats_obj: Object) -> void:
	if _backdrop_root != null and is_instance_valid(_backdrop_root):
		return
	var mats: R27Mats = (mats_obj as R27Mats) if (mats_obj is R27Mats) else R30Materials.new()

	_backdrop_root = Node3D.new()
	_backdrop_root.name = "R30Horizon360Backdrop"
	add_child(_backdrop_root)

	# 1. Deep ocean seabed at Y = -4.00m (strictly 0.20m below terrain seabed -3.80m -> zero Z-fight)
	var vf: MeshInstance3D = MeshInstance3D.new()
	vf.name = "ExtendedOceanSeabed"
	var vf_mesh: PlaneMesh = PlaneMesh.new()
	vf_mesh.size = Vector2(3200.0, 3200.0)
	vf.mesh = vf_mesh
	vf.material_override = mats.get_world_mat("water_stone_moss", Vector2(280.0, 280.0), Color("#1A2F36"), false, false)
	vf.position = Vector3(0.0, -4.00, 0.0)
	vf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vf.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	_backdrop_root.add_child(vf)
	mats.mark_no_batch(vf)

	# 1b. Single Welded 360-deg Seamless Emerald Horizon Sea at Y = -0.70m:
	#     r = 155.00..1500.0m strictly outside terrain 360-deg HarborBayWater (r_out = 154.96m -> zero Z-fight, zero 30/150 seam!)
	_sea_mats.clear()
	var rad_rings: Array[float] = [240.0, 500.0, 950.0]
	var smat: ShaderMaterial = _make_horizon_water_mat(mats)
	smat.set_shader_parameter("mist_start_radius", 420.0)
	smat.set_shader_parameter("mist_end_radius", 1250.0)
	_sea_mats.append(smat)
	var smi: MeshInstance3D = MeshInstance3D.new()
	smi.name = "OuterSea_Horizon360"
	smi.mesh = _build_seamless_sea_ring_360(155.00, 1500.0, -0.70, 96, rad_rings, smat)
	smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_backdrop_root.add_child(smi)
	mats.mark_no_batch(smi)

	# 2. Outer Rolling Green & Golden-Wheat Countryside Hills strictly OUTSIDE r >= 124m
	#    Center radii r = 172..226m with max half-diagonal ~37..46m keep all vertices >= 128m.
	var green_hill_mat: Material = mats.get_triplanar_cliff_mat(
		0.22, Color("#6D7B68"), Color("#68984E"), -0.8, 0.08, Color("#9CBCD4"), 0.14, 0.0
	)
	var wheat_hill_mat: Material = mats.get_triplanar_cliff_mat(
		0.32, Color("#88725C"), Color("#C4A44C"), -0.8, 0.08, Color("#9CBCD4"), 0.15, 0.0
	)

	var outer_hills: Array[Node3D] = []
	var wheat_hills: Array[Node3D] = []
	var hill_specs: Array = [
		# [ang_deg, radius_m, base_y, width_x, height_y, depth_z, yaw_deg, is_wheat]
		[162.0, 172.0, -1.6, 56.0, 19.0, 44.0,  18.0, true],
		[188.0, 180.0, -1.6, 62.0, 22.0, 48.0, -10.0, true],
		[214.0, 192.0, -1.6, 68.0, 26.0, 52.0,  32.0, false],
		[242.0, 200.0, -1.6, 72.0, 28.0, 54.0, -18.0, false],
		[270.0, 206.0, -1.6, 76.0, 30.0, 56.0,   4.0, false],
		[298.0, 198.0, -1.6, 70.0, 27.0, 54.0,  22.0, false],
		[326.0, 188.0, -1.6, 66.0, 24.0, 50.0, -28.0, true],
		[352.0, 178.0, -1.6, 60.0, 21.0, 48.0,  14.0, true],
		[378.0, 172.0, -1.6, 56.0, 18.0, 44.0, -20.0, false],
		[202.0, 226.0, -1.8, 82.0, 33.0, 66.0,  16.0, false],
		[338.0, 226.0, -1.8, 82.0, 32.0, 66.0, -16.0, false],
	]
	for hi: int in range(hill_specs.size()):
		var hs: Array = hill_specs[hi] as Array
		var ang: float = deg_to_rad(float(hs[0]))
		var rr: float = float(hs[1])
		var pos: Vector3 = Vector3(cos(ang) * rr, float(hs[2]), sin(ang) * rr)
		var sz: Vector3 = Vector3(float(hs[3]), float(hs[4]), float(hs[5]))
		var is_w: bool = bool(hs[7])
		var hmat: Material = wheat_hill_mat if is_w else green_hill_mat
		var glb: String = "wheat_hill_slope.glb" if is_w else "green_hill_slope.glb"
		var hn: Node3D = _spawn_sculpted_terrain_piece(
			mats, _backdrop_root, "OuterRollingHill_%d" % hi, glb,
			pos, sz, float(hs[6]), hmat, "wheat" if is_w else "mountain", 1010 + hi * 23, false
		)
		outer_hills.append(hn)
		if is_w:
			wheat_hills.append(hn)

	# 3. 20-Peak 360-Degree Alpine Mountain Ring at r = 320..480m
	var mtn_near_mat: Material = _make_alpine_mountain_mat(mats, 240.0, 640.0, 0.44, 34.0, 58.0)
	var mtn_mid_mat: Material = _make_alpine_mountain_mat(mats, 250.0, 680.0, 0.58, 36.0, 62.0)
	var mtn_far_mat: Material = _make_alpine_mountain_mat(mats, 265.0, 740.0, 0.68, 38.0, 66.0)

	var alpine_meshes: Array[String] = [
		R28_MESH_DIR.path_join("mountain_alpine_a.glb"),
		R28_MESH_DIR.path_join("mountain_alpine_b.glb"),
		R28_MESH_DIR.path_join("mountain_alpine_c.glb"),
	]
	for ri: int in range(20):
		var ang_deg: float = -90.0 + float(ri) * (360.0 / 20.0)
		var ang: float = deg_to_rad(ang_deg)
		var is_north: bool = absf(sin(ang) + 1.0) < 0.72 and sin(ang) < 0.0
		var is_south_gate: bool = sin(ang) > 0.55
		var rr: float = 442.0 if is_south_gate else (396.0 + float(ri % 3) * 32.0 if is_north else 334.0 + float(ri % 3) * 38.0)
		rr = clampf(rr, 320.0, 480.0)
		var sc_base: float = 1.98 if is_north else (1.58 if is_south_gate else 1.74)
		var sc_y: float = sc_base * (1.02 if not is_south_gate else 0.80)
		var m_mat: Material = mtn_far_mat if rr > 410.0 else (mtn_mid_mat if rr > 360.0 else mtn_near_mat)
		var pos: Vector3 = Vector3(cos(ang) * rr, -2.2, sin(ang) * rr)
		var yaw: float = -ang_deg + 90.0 + float((ri % 3) - 1) * 14.0
		_spawn_sculpted_terrain_piece(
			mats, _backdrop_root, "MountainPeak360_%d" % ri, alpine_meshes[ri % 3],
			pos, Vector3(sc_base, sc_y, sc_base * 0.94), yaw, m_mat,
			"mountain", 1600 + ri * 31, true
		)

	# 3b. 6 Southern Coastal Sea-Gate Rocky Headland Islands (r = 210..290m)
	var island_a: String = R28_MESH_DIR.path_join("coastal_island_a.glb")
	var island_b: String = R28_MESH_DIR.path_join("coastal_island_b.glb")
	var island_mat: Material = _make_alpine_mountain_mat(mats, 200.0, 560.0, 0.40, 24.0, 48.0)
	var island_angles: Array[float] = [36.0, 60.0, 84.0, 106.0, 128.0, 146.0]
	var island_radii: Array[float] = [216.0, 256.0, 286.0, 272.0, 242.0, 214.0]
	for isi: int in range(island_angles.size()):
		var ang: float = deg_to_rad(island_angles[isi])
		var rr: float = island_radii[isi]
		var pos: Vector3 = Vector3(cos(ang) * rr, -1.2, sin(ang) * rr)
		var sc: float = 1.18 + float(isi % 3) * 0.14
		_spawn_sculpted_terrain_piece(
			mats, _backdrop_root, "CoastalIsland_%d" % isi, island_a if (isi % 2 == 0) else island_b,
			pos, Vector3(sc, sc * 0.92, sc * 0.96), -island_angles[isi] + 18.0, island_mat,
			"mountain", 2700 + isi * 37, true
		)

	# 4. Swaying Golden Wheat Blades on Outer Wheat Hills (strictly r >= 142m)
	_build_r30_outer_wheat_field(wheat_hills)

	# 5. Circling Gulls above +28..+42m across the 4-tier Mountain Capital
	_build_r30_circling_birds()

	# 6. Golden-Hour Volumetric God-Ray Shafts around Tiered Capital Landmarks
	_build_r30_godrays(mats)


func _build_r30_outer_wheat_field(wheat_hills: Array[Node3D]) -> void:
	if wheat_hills.is_empty():
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 30042

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blades: Array = [
		[0.0, 0.44, 0.78],
		[deg_to_rad(60.0), 0.40, 0.72],
		[deg_to_rad(120.0), 0.42, 0.75],
	]
	for b_v: Variant in blades:
		var ba: Array = b_v as Array
		var ang: float = float(ba[0])
		var hw: float = float(ba[1])
		var h: float = float(ba[2])
		var dx: float = cos(ang) * hw
		var dz: float = sin(ang) * hw
		var n: Vector3 = Vector3(-sin(ang), 0.45, cos(ang)).normalized()
		st.set_normal(n)
		st.set_uv(Vector2(0.0, 1.0))
		st.add_vertex(Vector3(-dx, 0.0, -dz))
		st.set_uv(Vector2(1.0, 1.0))
		st.add_vertex(Vector3(dx, 0.0, dz))
		st.set_uv(Vector2(1.0, 0.0))
		st.add_vertex(Vector3(dx * 0.65, h, dz * 0.65))
		st.set_normal(n)
		st.set_uv(Vector2(0.0, 1.0))
		st.add_vertex(Vector3(-dx, 0.0, -dz))
		st.set_uv(Vector2(1.0, 0.0))
		st.add_vertex(Vector3(dx * 0.65, h, dz * 0.65))
		st.set_uv(Vector2(0.0, 0.0))
		st.add_vertex(Vector3(-dx * 0.65, h, -dz * 0.65))

	var wheat_mesh: ArrayMesh = st.commit()
	_wheat_mat = ShaderMaterial.new()
	_wheat_mat.shader = WHEAT_SWAY_SHADER
	_wheat_mat.set_shader_parameter("u_wind_freq", 2.1)
	_wheat_mat.set_shader_parameter("u_tip_color", Color(0.66, 0.41, 0.085))
	if wheat_mesh != null and wheat_mesh.get_surface_count() > 0:
		wheat_mesh.surface_set_material(0, _wheat_mat)

	var transforms: Array[Transform3D] = []
	var hill_angles: Array[float] = [162.0, 188.0, 326.0, 352.0]
	for idx_i: int in range(440):
		var ha: float = deg_to_rad(hill_angles[idx_i % hill_angles.size()] + rng.randf_range(-11.0, 11.0))
		var hr: float = rng.randf_range(142.0, 206.0)
		var wx: float = cos(ha) * hr
		var wz: float = sin(ha) * hr
		var best_y: float = -1000.0
		for hn: Node3D in wheat_hills:
			var hy: float = _sample_node_surface_y(hn, wx, wz)
			if hy > best_y:
				best_y = hy
		if best_y < 0.20:
			continue
		var yaw: float = rng.randf_range(0.0, TAU)
		var sc: float = rng.randf_range(0.86, 1.28)
		var bs: Basis = Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc * rng.randf_range(0.85, 1.15), sc))
		transforms.append(Transform3D(bs, Vector3(wx, best_y - 0.05, wz)))

	if transforms.is_empty():
		return
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = transforms.size()
	mm.mesh = wheat_mesh
	for idx: int in range(transforms.size()):
		mm.set_instance_transform(idx, transforms[idx])

	_wheat_mmi = MultiMeshInstance3D.new()
	_wheat_mmi.name = "R30OuterWheatField"
	_wheat_mmi.multimesh = mm
	_wheat_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wheat_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_wheat_mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_backdrop_root.add_child(_wheat_mmi)


func _build_r30_circling_birds() -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b_pts: Array = [
		[Vector3( 0.00,  0.00, -0.22), Vector3( 0.00,  0.02,  0.14), Vector3(-0.32,  0.10,  0.03)],
		[Vector3(-0.32,  0.10,  0.03), Vector3( 0.00,  0.02,  0.10), Vector3(-0.62,  0.04,  0.18)],
		[Vector3( 0.00,  0.00, -0.22), Vector3( 0.32,  0.10,  0.03), Vector3( 0.00,  0.02,  0.14)],
		[Vector3( 0.32,  0.10,  0.03), Vector3( 0.62,  0.04,  0.18), Vector3( 0.00,  0.02,  0.10)],
	]
	for tri_v: Variant in b_pts:
		var t: Array = tri_v as Array
		st.set_normal(Vector3(0.0, 0.88, 0.16).normalized())
		st.add_vertex(t[0] as Vector3)
		st.add_vertex(t[1] as Vector3)
		st.add_vertex(t[2] as Vector3)

	var bird_mesh: ArrayMesh = st.commit()
	var bmat: StandardMaterial3D = StandardMaterial3D.new()
	bmat.albedo_color = Color("#BCC8D8")
	bmat.roughness = 0.65
	bmat.metallic_specular = 0.25
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	if bird_mesh != null and bird_mesh.get_surface_count() > 0:
		bird_mesh.surface_set_material(0, bmat)

	var bird_count: int = 30
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = bird_count
	mm.mesh = bird_mesh

	_bird_mmi = MultiMeshInstance3D.new()
	_bird_mmi.name = "TieredCapitalSoaringBirds"
	_bird_mmi.multimesh = mm
	_bird_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bird_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_bird_mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_backdrop_root.add_child(_bird_mmi)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 30180
	_bird_data.clear()
	var centers: Array[Vector3] = [
		Vector3(0.0, 35.0, 38.0),
		Vector3(10.0, 40.0, -10.0),
		Vector3(-56.0, 32.0, 22.0),
		Vector3(58.0, 33.0, -8.0),
		Vector3(0.0, 30.0, 96.0),
	]
	for i: int in range(bird_count):
		var c: Vector3 = centers[i % centers.size()]
		var off_y: float = rng.randf_range(-2.0, 2.5)
		var bird_y: float = clampf(c.y + off_y, 28.0, 42.0)
		_bird_data.append({
			"center": Vector3(c.x + rng.randf_range(-8.0, 8.0), bird_y, c.z + rng.randf_range(-8.0, 8.0)),
			"rx": rng.randf_range(18.0, 36.0),
			"rz": rng.randf_range(15.0, 30.0),
			"phase": rng.randf_range(0.0, TAU),
			"speed": rng.randf_range(0.20, 0.36) * (1.0 if (i % 2 == 0) else -1.0),
			"scale": rng.randf_range(0.46, 0.68),
			"bob_amp": rng.randf_range(0.6, 1.4),
		})


func _build_r30_godrays(mats: R27Mats) -> void:
	var ray_dir: Vector3 = SUN_RAY_DIR.normalized()
	_godray_mats.clear()
	var beams: Array = [
		["GodRay_CentralFountain",  Vector3(-10.0, 36.0,  46.0), 30.0, 2.4, 6.8, 0.13],
		["GodRay_CrownCathedral",   Vector3(-12.0, 44.0, -10.0), 32.0, 2.6, 7.2, 0.14],
		["GodRay_ColossalWindmill", Vector3( 20.0, 46.0, -16.0), 34.0, 2.8, 7.6, 0.14],
		["GodRay_WaterfallCascade", Vector3(-68.0, 26.0,  62.0), 32.0, 2.6, 7.2, 0.14],
		["GodRay_HarborWaterwheel", Vector3( 46.0, 24.0,  86.0), 30.0, 2.4, 6.6, 0.13],
		["GodRay_HarborLighthouse", Vector3(-52.0, 24.0,  84.0), 30.0, 2.4, 6.6, 0.13],
		["GodRay_UpperGuildHall",   Vector3( 42.0, 34.0,  16.0), 28.0, 2.4, 6.4, 0.12],
	]
	for bd_v: Variant in beams:
		var ba: Array = bd_v as Array
		var mi: MeshInstance3D = mats.add_godray_beam(
			_backdrop_root, str(ba[0]), ba[1] as Vector3,
			float(ba[2]), float(ba[3]), float(ba[4]), ray_dir, float(ba[5])
		)
		if mi.material_override is ShaderMaterial:
			_godray_mats.append(mi.material_override as ShaderMaterial)


func _build_dust_and_petals() -> void:
	if _dust_mmi != null and is_instance_valid(_dust_mmi):
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 30030

	var tier_boxes: Array = [
		[Vector3(-25.0, 24.8, -25.0), Vector3(25.0, 31.5, 25.0)],
		[Vector3(-54.0, 18.6, -54.0), Vector3(54.0, 25.0, 58.0)],
		[Vector3(-86.0,  9.6, -84.0), Vector3(86.0, 16.5, 86.0)],
		[Vector3(-74.0,  0.8,  44.0), Vector3(74.0,  7.5, 108.0)],
	]

	var dust_count: int = 96
	var dust_mm: MultiMesh = MultiMesh.new()
	dust_mm.transform_format = MultiMesh.TRANSFORM_3D
	dust_mm.instance_count = dust_count
	var dust_mesh: BoxMesh = BoxMesh.new()
	dust_mesh.size = Vector3(0.028, 0.028, 0.028)
	var dust_mat: StandardMaterial3D = StandardMaterial3D.new()
	dust_mat.albedo_color = Color("#FFE296", 0.42)
	dust_mat.emission_enabled = true
	dust_mat.emission = Color("#FFCA5C")
	dust_mat.emission_energy_multiplier = 0.45
	dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_mesh.material = dust_mat
	dust_mm.mesh = dust_mesh

	_dust_mmi = MultiMeshInstance3D.new()
	_dust_mmi.name = "R30GoldenDustMotes"
	_dust_mmi.multimesh = dust_mm
	_dust_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_dust_mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_dust_mmi)

	_dust_data.clear()
	for i: int in range(dust_count):
		var tb: Array = tier_boxes[i % tier_boxes.size()] as Array
		var bmin: Vector3 = tb[0] as Vector3
		var bmax: Vector3 = tb[1] as Vector3
		var p: Vector3 = Vector3(
			rng.randf_range(bmin.x, bmax.x),
			rng.randf_range(bmin.y, bmax.y),
			rng.randf_range(bmin.z, bmax.z)
		)
		_dust_data.append({
			"base": p,
			"phase": rng.randf_range(0.0, TAU),
			"speed": rng.randf_range(0.42, 0.88),
			"amp": rng.randf_range(0.22, 0.48),
			"scale": rng.randf_range(0.70, 1.15),
		})

	var petal_count: int = 36
	var petal_mm: MultiMesh = MultiMesh.new()
	petal_mm.transform_format = MultiMesh.TRANSFORM_3D
	petal_mm.instance_count = petal_count
	var petal_mesh: QuadMesh = QuadMesh.new()
	petal_mesh.size = Vector2(0.036, 0.024)
	var petal_mat: StandardMaterial3D = StandardMaterial3D.new()
	petal_mat.albedo_color = Color("#FFE4CA", 0.40)
	petal_mat.emission_enabled = true
	petal_mat.emission = Color("#FFCA9E")
	petal_mat.emission_energy_multiplier = 0.08
	petal_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	petal_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	petal_mesh.material = petal_mat
	petal_mm.mesh = petal_mesh

	_petal_mmi = MultiMeshInstance3D.new()
	_petal_mmi.name = "R30WindbellPetals"
	_petal_mmi.multimesh = petal_mm
	_petal_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_petal_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_petal_mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_petal_mmi)

	_petal_data.clear()
	for j: int in range(petal_count):
		var tb: Array = tier_boxes[j % tier_boxes.size()] as Array
		var bmin: Vector3 = tb[0] as Vector3
		var bmax: Vector3 = tb[1] as Vector3
		var pp: Vector3 = Vector3(
			rng.randf_range(bmin.x, bmax.x),
			rng.randf_range(bmin.y + 1.0, bmax.y + 1.5),
			rng.randf_range(bmin.z, bmax.z)
		)
		_petal_data.append({
			"pos": pp,
			"min_y": bmin.y,
			"max_y": bmax.y + 1.5,
			"min_x": bmin.x,
			"max_x": bmax.x,
			"phase": rng.randf_range(0.0, TAU),
			"vx": rng.randf_range(0.32, 0.78),
			"vy": rng.randf_range(-0.40, -0.18),
			"vz": rng.randf_range(-0.22, 0.22),
		})

	_step_particles(0.0)


func _step_particles(dt: float) -> void:
	super._step_particles(dt)
	var vp: Viewport = get_viewport()
	var vp_cam: Camera3D = vp.get_camera_3d() if vp != null else null
	var active_cam: Camera3D = vp_cam if (vp_cam != null and is_instance_valid(vp_cam) and vp_cam.is_inside_tree()) else hero_cam
	if active_cam == null or not is_instance_valid(active_cam) or not active_cam.is_inside_tree():
		return
	var cam_pos: Vector3 = active_cam.global_position
	var near_r2: float = 12.25 # 3.5m * 3.5m near-lens exclusion radius
	if _dust_mmi != null and _dust_mmi.multimesh != null:
		var dmm: MultiMesh = _dust_mmi.multimesh
		for i: int in range(dmm.instance_count):
			var xf: Transform3D = dmm.get_instance_transform(i)
			if xf.origin.distance_squared_to(cam_pos) < near_r2:
				dmm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.0001), xf.origin))
	if _petal_mmi != null and _petal_mmi.multimesh != null:
		var pmm: MultiMesh = _petal_mmi.multimesh
		for j: int in range(pmm.instance_count):
			var xf: Transform3D = pmm.get_instance_transform(j)
			if xf.origin.distance_squared_to(cam_pos) < near_r2:
				pmm.set_instance_transform(j, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.0001), xf.origin))
