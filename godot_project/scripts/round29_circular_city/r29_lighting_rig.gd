extends R28HD2DLightingRig
class_name R29LightingRig

## Round 29 Circular Windbell Town Lighting Rig, Precision Camera Clip & 360-Degree Scenic Horizon.
## - Camera near = 0.45m, far = 1200.0m (2.1x depth precision vs R28).
## - Sun shadow cascade tuning: directional_shadow_blend_splits = true,
##   directional_shadow_max_distance = 135.0m, shadow_bias = 0.025,
##   shadow_normal_bias = 0.85, shadow_blur = 1.35, shadow_opacity = 0.64.
## - Builds 360-degree horizon backdrop strictly outside the R = 66m circular town:
##   * Deep seabed at Y = -5.60m (0.20m below harbor seabed -5.40m).
##   * Seamless emerald horizon sea at Y = -3.10m (strictly disjoint from South Harbor Bay
##     r = 57.6..135.0m, +42..+138 deg, eliminating any coplanar Z-fighting).
##   * Rolling green & golden-wheat outer hills strictly outside r >= 78m (W/N/E).
##   * 20-peak 360-degree alpine mountain ring at r = 265..415m + 6 southern coastal islands.

const R29_CAM_NEAR := 0.45
const R29_CAM_FAR := 1200.0


func setup_rig(p_cam: Camera3D = null, mats: Object = null) -> void:
	super.setup_rig(p_cam, mats)
	if hero_cam != null:
		hero_cam.near = R29_CAM_NEAR
		hero_cam.far = R29_CAM_FAR


func apply_hero_camera(pos: Vector3, tgt: Vector3, fov_deg: float = 48.0, preset_label: String = "custom") -> Dictionary:
	var res := super.apply_hero_camera(pos, tgt, fov_deg, preset_label)
	if hero_cam != null:
		hero_cam.near = R29_CAM_NEAR
		hero_cam.far = R29_CAM_FAR
	return res


func step_animations(dt: float) -> void:
	_step_particles(dt)


func _configure_golden_hour_lighting() -> void:
	super._configure_golden_hour_lighting()
	if sun_light != null:
		sun_light.directional_shadow_blend_splits = true
		sun_light.directional_shadow_max_distance = 135.0
		sun_light.shadow_bias = 0.025
		sun_light.shadow_normal_bias = 0.85
		sun_light.shadow_blur = 1.35
		sun_light.shadow_opacity = 0.64


func _build_annular_sea_sector(
	r_inner: float,
	r_outer: float,
	y_level: float,
	ang0_deg: float,
	ang1_deg: float,
	ang_segs: int,
	rad_rings: Array[float],
	mat: Material
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a0_r := deg_to_rad(ang0_deg)
	var a1_r := deg_to_rad(ang1_deg)
	var rings: Array[float] = [r_inner]
	for rr in rad_rings:
		if rr > r_inner + 1.0 and rr < r_outer - 1.0:
			rings.append(rr)
	rings.append(r_outer)

	for ri in range(rings.size() - 1):
		var r0 := rings[ri]
		var r1 := rings[ri + 1]
		for si in range(ang_segs):
			var t0 := float(si) / float(ang_segs)
			var t1 := float(si + 1) / float(ang_segs)
			var a0 := lerpf(a0_r, a1_r, t0)
			var a1 := lerpf(a0_r, a1_r, t1)
			var d0 := Vector3(cos(a0), 0.0, sin(a0))
			var d1 := Vector3(cos(a1), 0.0, sin(a1))

			var p00 := Vector3(d0.x * r0, y_level, d0.z * r0)
			var p10 := Vector3(d0.x * r1, y_level, d0.z * r1)
			var p11 := Vector3(d1.x * r1, y_level, d1.z * r1)
			var p01 := Vector3(d1.x * r0, y_level, d1.z * r0)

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

	var mesh := st.commit()
	if mesh != null and mesh.get_surface_count() > 0 and mat != null:
		mesh.surface_set_material(0, mat)
	return mesh


func _build_horizon_backdrop(mats_obj: Object) -> void:
	if _backdrop_root != null and is_instance_valid(_backdrop_root):
		return
	var mats: R27Mats = (mats_obj as R27Mats) if (mats_obj is R27Mats) else R29Materials.new()

	_backdrop_root = Node3D.new()
	_backdrop_root.name = "R29Horizon360Backdrop"
	add_child(_backdrop_root)

	# 1. Deep ocean seabed at Y = -5.60m (strictly 0.20m below harbor seabed -5.40m -> zero Z-fight)
	var vf := MeshInstance3D.new()
	vf.name = "ExtendedOceanSeabed"
	var vf_mesh := PlaneMesh.new()
	vf_mesh.size = Vector2(3000.0, 3000.0)
	vf.mesh = vf_mesh
	vf.material_override = mats.get_world_mat("water_stone_moss", Vector2(260.0, 260.0), Color("#1A2F36"), false, false)
	vf.position = Vector3(0.0, -5.60, 0.0)
	vf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vf.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	_backdrop_root.add_child(vf)
	mats.mark_no_batch(vf)

	# 1b. Disjoint 360-deg Emerald Sea Horizon at Y = -3.10m:
	#     - South arc (+42..+138 deg): starts at r = 135.0m (flush outside South Harbor Bay r=57.6..135m)
	#     - W/N/E arc (+138..+402 deg): starts at r = 75.0m (outside circular town r<=68m)
	_sea_mats.clear()
	var sea_specs := [
		["OuterSea_SouthBayHorizon", 135.0, 1450.0, 42.0, 138.0, 24],
		["OuterSea_NorthEastWestRing", 75.0, 1450.0, 138.0, 402.0, 48],
	]
	for ss in sea_specs:
		var sa := ss as Array
		var smat := _make_horizon_water_mat(mats)
		_sea_mats.append(smat)
		var smi := MeshInstance3D.new()
		smi.name = str(sa[0])
		smi.mesh = _build_annular_sea_sector(
			float(sa[1]), float(sa[2]), -3.10, float(sa[3]), float(sa[4]),
			int(sa[5]), [220.0, 480.0, 920.0], smat
		)
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		smi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_backdrop_root.add_child(smi)
		mats.mark_no_batch(smi)

	# 2. Outer Rolling Green & Golden-Wheat Countryside Hills strictly OUTSIDE r >= 78m
	#    Arc: 152 deg (WSW) -> 180 (W) -> 270 (N) -> 360 (E) -> 388 deg (ESE), keeping South harbor open!
	var green_hill_mat := mats.get_triplanar_cliff_mat(
		0.22, Color("#6D7B68"), Color("#68984E"), -2.6, 0.08, Color("#9CBCD4"), 0.14, 0.0
	)
	var wheat_hill_mat := mats.get_triplanar_cliff_mat(
		0.32, Color("#88725C"), Color("#C4A44C"), -2.6, 0.08, Color("#9CBCD4"), 0.15, 0.0
	)

	var outer_hills: Array[Node3D] = []
	var wheat_hills: Array[Node3D] = []
	var hill_specs := [
		# [ang_deg, radius_m, base_y, width_x, height_y, depth_z, yaw_deg, is_wheat]
		[162.0, 128.0, -4.0, 56.0, 16.0, 48.0,  20.0, true],
		[186.0, 134.0, -4.0, 62.0, 19.0, 52.0, -10.0, true],
		[212.0, 146.0, -4.0, 68.0, 22.0, 58.0,  34.0, false],
		[238.0, 152.0, -4.0, 72.0, 24.0, 60.0, -18.0, false],
		[268.0, 158.0, -4.0, 76.0, 25.0, 62.0,   4.0, false],
		[298.0, 150.0, -4.0, 70.0, 23.0, 58.0,  22.0, false],
		[326.0, 144.0, -4.0, 66.0, 20.0, 54.0, -28.0, true],
		[354.0, 134.0, -4.0, 60.0, 18.0, 50.0,  14.0, true],
		[378.0, 128.0, -4.0, 56.0, 15.0, 46.0, -20.0, false],
		[200.0, 186.0, -4.0, 82.0, 28.0, 72.0,  16.0, false],
		[340.0, 188.0, -4.0, 82.0, 27.0, 72.0, -16.0, false],
	]
	for hi in range(hill_specs.size()):
		var hs := hill_specs[hi] as Array
		var ang := deg_to_rad(float(hs[0]))
		var rr := float(hs[1])
		var pos := Vector3(cos(ang) * rr, float(hs[2]), sin(ang) * rr)
		var sz := Vector3(float(hs[3]), float(hs[4]), float(hs[5]))
		var is_w := bool(hs[7])
		var hmat: Material = wheat_hill_mat if is_w else green_hill_mat
		var glb := "wheat_hill_slope.glb" if is_w else "green_hill_slope.glb"
		var hn := _spawn_sculpted_terrain_piece(
			mats, _backdrop_root, "OuterRollingHill_%d" % hi, glb,
			pos, sz, float(hs[6]), hmat, "wheat" if is_w else "mountain", 910 + hi * 23, false
		)
		outer_hills.append(hn)
		if is_w:
			wheat_hills.append(hn)

	# 3. 20-Peak 360-Degree Alpine Mountain Ring at r = 265..415m
	var mtn_near_mat := _make_alpine_mountain_mat(mats, 210.0, 560.0, 0.44, 30.0, 54.0)
	var mtn_mid_mat := _make_alpine_mountain_mat(mats, 220.0, 600.0, 0.58, 32.0, 58.0)
	var mtn_far_mat := _make_alpine_mountain_mat(mats, 240.0, 660.0, 0.68, 34.0, 62.0)

	var alpine_meshes: Array[String] = [
		R28_MESH_DIR.path_join("mountain_alpine_a.glb"),
		R28_MESH_DIR.path_join("mountain_alpine_b.glb"),
		R28_MESH_DIR.path_join("mountain_alpine_c.glb"),
	]
	for ri in range(20):
		var ang_deg := -90.0 + float(ri) * (360.0 / 20.0)
		var ang := deg_to_rad(ang_deg)
		var is_north := absf(sin(ang) + 1.0) < 0.72 and sin(ang) < 0.0
		var is_south_gate := sin(ang) > 0.55
		var rr := 378.0 if is_south_gate else (340.0 + float(ri % 3) * 34.0 if is_north else 278.0 + float(ri % 3) * 42.0)
		rr = clampf(rr, 265.0, 415.0)
		var sc_base := 1.78 if is_north else (1.42 if is_south_gate else 1.56)
		var sc_y := sc_base * (0.98 if not is_south_gate else 0.78)
		var m_mat := mtn_far_mat if rr > 350.0 else (mtn_mid_mat if rr > 305.0 else mtn_near_mat)
		var pos := Vector3(cos(ang) * rr, -4.4, sin(ang) * rr)
		var yaw := -ang_deg + 90.0 + float((ri % 3) - 1) * 14.0
		_spawn_sculpted_terrain_piece(
			mats, _backdrop_root, "MountainPeak360_%d" % ri, alpine_meshes[ri % 3],
			pos, Vector3(sc_base, sc_y, sc_base * 0.94), yaw, m_mat,
			"mountain", 1500 + ri * 31, true
		)

	# 3b. 6 Southern Coastal Sea-Gate Rocky Headland Islands (r = 185..248m)
	var island_a := R28_MESH_DIR.path_join("coastal_island_a.glb")
	var island_b := R28_MESH_DIR.path_join("coastal_island_b.glb")
	var island_mat := _make_alpine_mountain_mat(mats, 175.0, 520.0, 0.40, 22.0, 44.0)
	var island_angles: Array[float] = [38.0, 62.0, 86.0, 108.0, 128.0, 148.0]
	var island_radii: Array[float] = [195.0, 232.0, 248.0, 238.0, 214.0, 188.0]
	for isi in range(island_angles.size()):
		var ang: float = deg_to_rad(island_angles[isi])
		var rr: float = island_radii[isi]
		var pos := Vector3(cos(ang) * rr, -3.5, sin(ang) * rr)
		var sc := 1.08 + float(isi % 3) * 0.14
		_spawn_sculpted_terrain_piece(
			mats, _backdrop_root, "CoastalIsland_%d" % isi, island_a if (isi % 2 == 0) else island_b,
			pos, Vector3(sc, sc * 0.90, sc * 0.96), -island_angles[isi] + 18.0, island_mat,
			"mountain", 2600 + isi * 37, true
		)

	# 4. Swaying Golden Wheat Blades on Outer Wheat Hills (strictly r >= 88m)
	_build_outer_wheat_field(wheat_hills)

	# 5. Circling Gulls over Harbor Bay, Central Plaza & North Sanctuary
	_build_r29_circling_birds()

	# 6. Golden-Hour Volumetric God-Ray Shafts around Circular Town Landmarks
	_build_r29_godrays(mats)


func _build_outer_wheat_field(wheat_hills: Array[Node3D]) -> void:
	if wheat_hills.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 29042

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blades := [
		[0.0, 0.44, 0.78],
		[deg_to_rad(60.0), 0.40, 0.72],
		[deg_to_rad(120.0), 0.42, 0.75],
	]
	for b in blades:
		var ba := b as Array
		var ang := float(ba[0])
		var hw := float(ba[1])
		var h := float(ba[2])
		var dx := cos(ang) * hw
		var dz := sin(ang) * hw
		var n := Vector3(-sin(ang), 0.45, cos(ang)).normalized()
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

	var wheat_mesh := st.commit()
	_wheat_mat = ShaderMaterial.new()
	_wheat_mat.shader = WHEAT_SWAY_SHADER
	_wheat_mat.set_shader_parameter("u_wind_freq", 2.1)
	_wheat_mat.set_shader_parameter("u_tip_color", Color(0.66, 0.41, 0.085))
	if wheat_mesh != null and wheat_mesh.get_surface_count() > 0:
		wheat_mesh.surface_set_material(0, _wheat_mat)

	var transforms: Array[Transform3D] = []
	var hill_angles: Array[float] = [162.0, 186.0, 326.0, 354.0]
	for _i in range(420):
		var ha: float = deg_to_rad(hill_angles[_i % hill_angles.size()] + rng.randf_range(-12.0, 12.0))
		var hr := rng.randf_range(94.0, 152.0)
		var wx := cos(ha) * hr
		var wz := sin(ha) * hr
		var best_y := -1000.0
		for hn in wheat_hills:
			var hy := _sample_node_surface_y(hn, wx, wz)
			if hy > best_y:
				best_y = hy
		if best_y < -1.5:
			continue
		var yaw := rng.randf_range(0.0, TAU)
		var sc := rng.randf_range(0.84, 1.26)
		var bs := Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc * rng.randf_range(0.85, 1.15), sc))
		transforms.append(Transform3D(bs, Vector3(wx, best_y - 0.05, wz)))

	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = transforms.size()
	mm.mesh = wheat_mesh
	for idx in range(transforms.size()):
		mm.set_instance_transform(idx, transforms[idx])

	_wheat_mmi = MultiMeshInstance3D.new()
	_wheat_mmi.name = "R29OuterWheatField"
	_wheat_mmi.multimesh = mm
	_wheat_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wheat_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_wheat_mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_backdrop_root.add_child(_wheat_mmi)


func _build_r29_circling_birds() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b_pts := [
		[Vector3( 0.00,  0.00, -0.22), Vector3( 0.00,  0.02,  0.14), Vector3(-0.32,  0.10,  0.03)],
		[Vector3(-0.32,  0.10,  0.03), Vector3( 0.00,  0.02,  0.10), Vector3(-0.62,  0.04,  0.18)],
		[Vector3( 0.00,  0.00, -0.22), Vector3( 0.32,  0.10,  0.03), Vector3( 0.00,  0.02,  0.14)],
		[Vector3( 0.32,  0.10,  0.03), Vector3( 0.62,  0.04,  0.18), Vector3( 0.00,  0.02,  0.10)],
	]
	for tri in b_pts:
		var t := tri as Array
		st.set_normal(Vector3(0.0, 0.88, 0.16).normalized())
		st.add_vertex(t[0] as Vector3)
		st.add_vertex(t[1] as Vector3)
		st.add_vertex(t[2] as Vector3)

	var bird_mesh := st.commit()
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color("#BCC8D8")
	bmat.roughness = 0.65
	bmat.metallic_specular = 0.25
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	if bird_mesh != null and bird_mesh.get_surface_count() > 0:
		bird_mesh.surface_set_material(0, bmat)

	var bird_count := 28
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = bird_count
	mm.mesh = bird_mesh

	_bird_mmi = MultiMeshInstance3D.new()
	_bird_mmi.name = "CircularTownSoaringBirds"
	_bird_mmi.multimesh = mm
	_bird_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bird_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_bird_mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_backdrop_root.add_child(_bird_mmi)

	var rng := RandomNumberGenerator.new()
	rng.seed = 29180
	_bird_data.clear()
	var centers := [
		Vector3(0.0, 26.0, 0.0),
		Vector3(0.0, 30.0, -50.0),
		Vector3(43.0, 32.0, -46.0),
		Vector3(0.0, 18.0, 62.0),
		Vector3(-46.0, 22.0, -14.0),
	]
	for i in range(bird_count):
		var c := centers[i % centers.size()] as Vector3
		_bird_data.append({
			"center": c + Vector3(rng.randf_range(-8.0, 8.0), rng.randf_range(-3.0, 6.0), rng.randf_range(-8.0, 8.0)),
			"rx": rng.randf_range(16.0, 34.0),
			"rz": rng.randf_range(14.0, 28.0),
			"phase": rng.randf_range(0.0, TAU),
			"speed": rng.randf_range(0.20, 0.36) * (1.0 if (i % 2 == 0) else -1.0),
			"scale": rng.randf_range(0.45, 0.68),
			"bob_amp": rng.randf_range(0.7, 1.8),
		})


func _build_r29_godrays(mats: R27Mats) -> void:
	var ray_dir := SUN_RAY_DIR.normalized()
	_godray_mats.clear()
	var beams := [
		["GodRay_CentralFountain", Vector3(-16.0, 26.0,  16.0), 30.0, 2.4, 6.8, 0.14],
		["GodRay_NorthChapel",     Vector3(-34.0, 30.0, -34.0), 30.0, 2.6, 7.0, 0.14],
		["GodRay_WindmillBastion", Vector3( 26.0, 34.0, -30.0), 34.0, 2.8, 7.6, 0.15],
		["GodRay_HarborBay",       Vector3(-18.0, 24.0,  64.0), 32.0, 2.6, 7.2, 0.14],
		["GodRay_Lighthouse",      Vector3(-42.0, 26.0,  56.0), 30.0, 2.4, 6.6, 0.14],
		["GodRay_EastArena",       Vector3( 36.0, 26.0,  28.0), 28.0, 2.4, 6.4, 0.13],
		["GodRay_WestOrchard",     Vector3(-62.0, 26.0,  -4.0), 28.0, 2.4, 6.4, 0.13],
	]
	for bd in beams:
		var ba := bd as Array
		var mi := mats.add_godray_beam(
			_backdrop_root, str(ba[0]), ba[1] as Vector3,
			float(ba[2]), float(ba[3]), float(ba[4]), ray_dir, float(ba[5])
		)
		if mi.material_override is ShaderMaterial:
			_godray_mats.append(mi.material_override as ShaderMaterial)


func _build_dust_and_petals() -> void:
	if _dust_mmi != null and is_instance_valid(_dust_mmi):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 29029

	var tier_boxes := [
		[Vector3(-24.0, 0.6, -24.0), Vector3(24.0, 8.5, 24.0)],
		[Vector3(-48.0, 0.6, -32.0), Vector3(48.0, 9.0, 32.0)],
		[Vector3(-46.0, 4.0, -60.0), Vector3(46.0, 12.0, -36.0)],
		[Vector3(-44.0, -2.0, 36.0), Vector3(44.0, 6.5, 62.0)],
	]

	var dust_count := 320
	var dust_mm := MultiMesh.new()
	dust_mm.transform_format = MultiMesh.TRANSFORM_3D
	dust_mm.instance_count = dust_count
	var dust_mesh := BoxMesh.new()
	dust_mesh.size = Vector3(0.028, 0.028, 0.028)
	var dust_mat := StandardMaterial3D.new()
	dust_mat.albedo_color = Color("#FFE296", 0.78)
	dust_mat.emission_enabled = true
	dust_mat.emission = Color("#FFCA5C")
	dust_mat.emission_energy_multiplier = 1.25
	dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_mesh.material = dust_mat
	dust_mm.mesh = dust_mesh

	_dust_mmi = MultiMeshInstance3D.new()
	_dust_mmi.name = "R29GoldenDustMotes"
	_dust_mmi.multimesh = dust_mm
	_dust_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_dust_mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_dust_mmi)

	_dust_data.clear()
	for i in range(dust_count):
		var tb := tier_boxes[i % tier_boxes.size()] as Array
		var bmin := tb[0] as Vector3
		var bmax := tb[1] as Vector3
		var p := Vector3(
			rng.randf_range(bmin.x, bmax.x),
			rng.randf_range(bmin.y, bmax.y),
			rng.randf_range(bmin.z, bmax.z)
		)
		_dust_data.append({
			"base": p,
			"phase": rng.randf_range(0.0, TAU),
			"speed": rng.randf_range(0.45, 0.95),
			"amp": rng.randf_range(0.24, 0.55),
			"scale": rng.randf_range(0.70, 1.20),
		})

	var petal_count := 110
	var petal_mm := MultiMesh.new()
	petal_mm.transform_format = MultiMesh.TRANSFORM_3D
	petal_mm.instance_count = petal_count
	var petal_mesh := QuadMesh.new()
	petal_mesh.size = Vector2(0.055, 0.036)
	var petal_mat := StandardMaterial3D.new()
	petal_mat.albedo_color = Color("#FFE4CA", 0.78)
	petal_mat.emission_enabled = true
	petal_mat.emission = Color("#FFCA9E")
	petal_mat.emission_energy_multiplier = 0.25
	petal_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	petal_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	petal_mesh.material = petal_mat
	petal_mm.mesh = petal_mesh

	_petal_mmi = MultiMeshInstance3D.new()
	_petal_mmi.name = "R29WindbellPetals"
	_petal_mmi.multimesh = petal_mm
	_petal_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_petal_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_petal_mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_petal_mmi)

	_petal_data.clear()
	for j in range(petal_count):
		var tb := tier_boxes[j % tier_boxes.size()] as Array
		var bmin := tb[0] as Vector3
		var bmax := tb[1] as Vector3
		var pp := Vector3(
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
			"vx": rng.randf_range(0.35, 0.85),
			"vy": rng.randf_range(-0.42, -0.20),
			"vz": rng.randf_range(-0.25, 0.25),
		})

	_step_particles(0.0)
