extends R30TieredTerrainBuilder
class_name R31TieredTerrainBuilder

## Round 31 Concentric 4-Tier Mountain Capital Terrain Extension.
## Inherits all R30 terrain, waterways, landmarks, groves, and animations, and adds
## `HarborWaterwheel_WaterSluice`:
##   - Mossy-stone cliff outlet headwall & spout on the +9m Harbor Cliff (+57.2 deg)
##   - Two grounded stone aqueduct piers on the 0m Harbor Quay
##   - Sloped oak flume aqueduct trough feeding directly into the Harbor Waterwheel Raceway
##   - Bright blue-white flowing water stream ribbon + overshot cascade sheet + splash mist
## Zero ZF2, zero COL2, zero floating items.

var _sluice_built: bool = false


func setup(world_root: Node3D, mats: R30Materials, contract: Dictionary) -> void:
	_mats = mats
	_contract = contract
	_sluice_built = false
	_clear_state()
	_root = Node3D.new()
	_root.name = "R31TieredTerrain"
	world_root.add_child(_root)


func build_all() -> void:
	if _root == null or not is_instance_valid(_root):
		return
	if _sluice_built:
		return
	var parent_n: Node3D = _root.get_parent() as Node3D
	if parent_n != null:
		build(parent_n, _mats, _contract)


func build(world_root: Node3D, mats: R30Materials, contract: Dictionary) -> void:
	_sluice_built = false
	super.build(world_root, mats, contract)
	_build_harbor_waterwheel_sluice()


func _build_harbor_waterwheel_sluice() -> void:
	if _root == null or _mats == null or _sluice_built:
		return
	_sluice_built = true

	var g: Node3D = Node3D.new()
	g.name = "HarborWaterwheel_WaterSluice"
	_root.add_child(g)

	# 1. Exact world coordinates linking HarborCliffWall (+57.2 deg, r=92.1m, y=5.42m)
	#    to the -Z inlet of Harbor_WaterwheelFishMarket's RacewayFlumeBed!
	var m_xf: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(-32.0)), WATERWHEEL_MARKET_POS)
	var flume_inlet_w: Vector3 = m_xf * Vector3(3.15, 3.95, -1.94)
	var cliff_ang_deg: float = 57.2
	var cliff_r_center: float = 92.10
	var cliff_xz: Vector2 = _polar_xz(cliff_r_center, cliff_ang_deg)
	var cliff_spout_w: Vector3 = Vector3(cliff_xz.x, 5.42, cliff_xz.y)

	var span_vec: Vector3 = flume_inlet_w - cliff_spout_w
	var horiz_vec: Vector2 = Vector2(span_vec.x, span_vec.z)
	var horiz_len: float = maxf(2.0, horiz_vec.length())
	var dir_xz: Vector2 = horiz_vec / horiz_len
	var yaw_rad: float = atan2(-dir_xz.x, -dir_xz.y)
	var yaw_deg: float = rad_to_deg(yaw_rad)
	var pitch_rad: float = atan2(span_vec.y, horiz_len)

	# 2. Mossy Stone Cliff Outlet Headwall + Arched Dark-Mouthed Masonry Culvert Outlet (`HarborSluice_CulvertOutlet`)
	var head_pos: Vector3 = Vector3(cliff_xz.x, 3.12, cliff_xz.y)
	_mats.add_solid_prop_box(
		g, "SluiceCliffHeadwall", head_pos, Vector3(2.20, 6.50, 1.50),
		Vector3(0.0, yaw_deg, 0.0), "water_stone_moss", 3.2, Color(0.88, 0.92, 0.90), LAYER_SOLID, true
	)
	_mats.add_solid_prop_box(
		g, "SluiceCliffCap", Vector3(cliff_xz.x, 6.49, cliff_xz.y), Vector3(2.44, 0.24, 1.72),
		Vector3(0.0, yaw_deg, 0.0), "curb_stone", 2.6, Color(0.95, 0.94, 0.90), LAYER_SOLID, true
	)

	# Protruding masonry arched culvert portal projecting from Headwall downstream face (-Z = +dir_xz, 0.03m clear of Headwall!)
	var culvert: Node3D = Node3D.new()
	culvert.name = "HarborSluice_CulvertOutlet"
	culvert.transform = Transform3D(Basis(Vector3.UP, yaw_rad), Vector3(cliff_xz.x, 0.0, cliff_xz.y))
	g.add_child(culvert)

	# Lower apron & spillway sill bed (z in [-1.34, -0.78] -> 0.03m clear of Headwall -0.75)
	_mats.add_solid_prop_box(
		culvert, "CulvertBaseApron", Vector3(0.0, 4.69, -1.06), Vector3(2.12, 0.26, 0.56),
		Vector3.ZERO, "water_stone_moss", 2.4, Color(0.88, 0.92, 0.90), LAYER_SOLID, true
	)
	_mats.add_solid_prop_box(
		culvert, "CulvertSpillwayBed", Vector3(0.0, 5.02, -1.06), Vector3(1.16, 0.40, 0.56),
		Vector3.ZERO, "curb_stone", 2.2, Color(0.86, 0.89, 0.90), LAYER_SOLID, true
	)
	# Deep shadowed inner water-mouth cave backplate & wet basalt arch lining (0 ZF2!)
	_mats.add_solid_prop_box(
		culvert, "CulvertDarkBack", Vector3(0.0, 5.65, -0.83), Vector3(0.96, 0.86, 0.10),
		Vector3.ZERO, "curb_stone", 1.8, Color(0.06, 0.08, 0.11), LAYER_SOLID, true
	)
	_mats.add_solid_prop_box(
		culvert, "CulvertTunnelRoof", Vector3(0.0, 6.17, -1.06), Vector3(1.24, 0.18, 0.56),
		Vector3.ZERO, "curb_stone", 1.8, Color(0.16, 0.18, 0.22), LAYER_SOLID, true
	)
	for sgn: float in [-1.0, 1.0]:
		_mats.add_solid_prop_box(
			culvert, "CulvertTunnelSide_%d" % int(sgn), Vector3(sgn * 0.55, 5.65, -1.06), Vector3(0.14, 0.86, 0.56),
			Vector3.ZERO, "curb_stone", 1.8, Color(0.20, 0.23, 0.27), LAYER_SOLID, true
		)
		_mats.add_solid_prop_box(
			culvert, "CulvertCheek_%d" % int(sgn), Vector3(sgn * 0.84, 5.57, -1.06), Vector3(0.44, 1.50, 0.56),
			Vector3.ZERO, "water_stone_moss", 2.6, Color(0.90, 0.93, 0.91), LAYER_SOLID, true
		)
		# Front pilaster & stepped arch voussoir framing the dark culvert mouth
		_mats.add_solid_prop_box(
			culvert, "CulvertPilaster_%d" % int(sgn), Vector3(sgn * 0.84, 5.36, -1.38), Vector3(0.38, 1.08, 0.08),
			Vector3.ZERO, "curb_stone", 2.0, Color(0.94, 0.94, 0.92), LAYER_SOLID, true
		)
		_mats.add_solid_prop_box(
			culvert, "CulvertArchHaunch_%d" % int(sgn), Vector3(sgn * 0.64, 6.10, -1.39), Vector3(0.40, 0.36, 0.10),
			Vector3.ZERO, "curb_stone", 2.0, Color(0.96, 0.95, 0.92), LAYER_SOLID, true
		)
		_mats.add_solid_prop_box(
			culvert, "CulvertArchCrown_%d" % int(sgn), Vector3(sgn * 0.31, 6.24, -1.39), Vector3(0.26, 0.36, 0.10),
			Vector3.ZERO, "curb_stone", 2.0, Color(0.96, 0.95, 0.92), LAYER_SOLID, true
		)
	_mats.add_solid_prop_box(
		culvert, "CulvertArchKeystone", Vector3(0.0, 6.28, -1.41), Vector3(0.36, 0.52, 0.14),
		Vector3.ZERO, "curb_stone", 1.8, Color(1.00, 0.98, 0.94), LAYER_SOLID, true
	)

	# 3. Elevated Sloped Oak Aqueduct Flume Bed + Side Channels + Timber Straps (starts right at culvert mouth!)
	var t_start: float = 0.12
	var t_end: float = 1.00
	var p0: Vector3 = cliff_spout_w.lerp(flume_inlet_w, t_start)
	var p1: Vector3 = cliff_spout_w.lerp(flume_inlet_w, t_end)
	var trough_mid: Vector3 = (p0 + p1) * 0.5
	var trough_len: float = p0.distance_to(p1)
	var trough_basis: Basis = Basis(Vector3.UP, yaw_rad) * Basis(Vector3.RIGHT, pitch_rad)

	var trough_grp: Node3D = Node3D.new()
	trough_grp.name = "SluiceOakAqueduct"
	trough_grp.transform = Transform3D(trough_basis, trough_mid)
	g.add_child(trough_grp)

	# Flume Bed & Side Walls (100% solid collided!)
	_mats.add_solid_prop_box(
		trough_grp, "SluiceFlumeBed", Vector3(0.0, -0.07, 0.0), Vector3(0.86, 0.14, trough_len),
		Vector3.ZERO, "harbor_wood_pier", 2.4, Color(0.94, 0.88, 0.80), LAYER_SOLID, true
	)
	for sgn: float in [-1.0, 1.0]:
		_mats.add_solid_prop_box(
			trough_grp, "SluiceFlumeSide_%d" % int(sgn), Vector3(sgn * 0.37, 0.16, 0.0), Vector3(0.12, 0.32, trough_len),
			Vector3.ZERO, "timber_beam_dark", 2.0, Color.WHITE, LAYER_SOLID, true
		)
	# Transverse oak bracing yokes strictly midway between piers (0.0 / 0.34 / 0.68 / 1.0 -> 0 ZF2!)
	var yoke_ts: Array[float] = [-0.36, 0.0, 0.36]
	for yi: int in range(yoke_ts.size()):
		var z_y: float = yoke_ts[yi] * trough_len
		_mats.add_solid_prop_box(
			trough_grp, "SluiceYoke_%d" % yi, Vector3(0.0, -0.22, z_y), Vector3(1.12, 0.16, 0.22),
			Vector3.ZERO, "timber_beam_dark", 1.8, Color.WHITE, LAYER_SOLID, true
		)

	# 4. Two Grounded Mossy-Stone Aqueduct Support Piers rising from HARBOR_Y (0.0m) up to trough underside!
	for pi_idx: int in range(2):
		var pt_t: float = 0.34 if pi_idx == 0 else 0.68
		var pt_w: Vector3 = cliff_spout_w.lerp(flume_inlet_w, pt_t)
		var pier_top_y: float = pt_w.y - 0.14 - 0.03  # 0.03m clear below flume bed
		var pier_bot_y: float = HARBOR_Y - 0.12
		var pier_h: float = pier_top_y - pier_bot_y
		var pier_cy: float = (pier_top_y + pier_bot_y) * 0.5
		_mats.add_solid_prop_box(
			g, "SluicePierShaft_%d" % pi_idx, Vector3(pt_w.x, pier_cy, pt_w.z), Vector3(0.92, pier_h, 0.92),
			Vector3(0.0, yaw_deg, 0.0), "water_stone_moss", 3.0, Color(0.92, 0.95, 0.93), LAYER_SOLID, true
		)
		_mats.add_solid_prop_box(
			g, "SluicePierPlinth_%d" % pi_idx, Vector3(pt_w.x, HARBOR_Y + 0.14, pt_w.z), Vector3(1.22, 0.36, 1.22),
			Vector3(0.0, yaw_deg, 0.0), "curb_stone", 2.4, Color(0.96, 0.95, 0.92), LAYER_SOLID, true
		)
		_mats.add_solid_prop_box(
			g, "SluicePierCap_%d" % pi_idx, Vector3(pt_w.x, pier_top_y - 0.12, pt_w.z), Vector3(1.18, 0.22, 1.18),
			Vector3(0.0, yaw_deg, 0.0), "curb_stone", 2.4, Color(0.96, 0.95, 0.92), LAYER_SOLID, true
		)
		_record_audit("landmark_sluice_pier_%d" % pi_idx, "landmark", Vector3(pt_w.x, HARBOR_Y, pt_w.z), Vector3(1.22, pier_h, 1.22), HARBOR_Y, g)

	# 5. Bright Blue-White Animated Flowing Water Ribbon along Aqueduct + Overshot Cascade onto Waterwheel!
	var sluice_water_mat: ShaderMaterial = _mats.get_waterfall_mat(1.75)
	_water_mats.append(sluice_water_mat)

	var st_stream: SurfaceTool = SurfaceTool.new()
	st_stream.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sw_hw: float = 0.28
	var sl_z_back: float = trough_len * 0.5 + 0.48   # starts directly against CulvertDarkBack inside cave
	var sl_z_front: float = trough_len * 0.5 + 0.12  # bridges cleanly into RacewayFlumeBed water
	var stream_y: float = 0.07  # 0.07m above flume bed top (0.0)
	_emit_sluice_quad(
		st_stream,
		Vector3(-sw_hw, stream_y,  sl_z_back),
		Vector3(-sw_hw, stream_y, -sl_z_front),
		Vector3( sw_hw, stream_y, -sl_z_front),
		Vector3( sw_hw, stream_y,  sl_z_back),
		Vector3.UP,
		Vector2(0.0, trough_len * 0.48), Vector2(0.0, 0.0),
		Vector2(1.0, 0.0), Vector2(1.0, trough_len * 0.48)
	)
	_emit_sluice_quad(
		st_stream,
		Vector3( sw_hw, stream_y - 0.03,  sl_z_back),
		Vector3( sw_hw, stream_y - 0.03, -sl_z_front),
		Vector3(-sw_hw, stream_y - 0.03, -sl_z_front),
		Vector3(-sw_hw, stream_y - 0.03,  sl_z_back),
		Vector3.DOWN,
		Vector2(1.0, trough_len * 0.48), Vector2(1.0, 0.0),
		Vector2(0.0, 0.0), Vector2(0.0, trough_len * 0.48)
	)
	st_stream.generate_tangents()
	var stream_mesh: ArrayMesh = st_stream.commit()
	if stream_mesh != null and stream_mesh.get_surface_count() > 0:
		stream_mesh.surface_set_material(0, sluice_water_mat)
	var stream_mi: MeshInstance3D = MeshInstance3D.new()
	stream_mi.name = "SluiceFlowWaterRibbon"
	stream_mi.mesh = stream_mesh
	stream_mi.transform = Transform3D(trough_basis, trough_mid)
	stream_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stream_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	g.add_child(stream_mi)
	_mats.mark_no_batch(stream_mi)

	# Curved Overshot Cascade Ribbon pouring off the +Z lip of RacewayFlumeBed over HarborWaterwheel14Paddle & into Basin!
	var cascade_mat: ShaderMaterial = _mats.get_waterfall_mat(2.05)
	_water_mats.append(cascade_mat)
	var st_cas: SurfaceTool = SurfaceTool.new()
	st_cas.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cas_segs: int = 8
	var cw_hw: float = 0.25
	for ci: int in range(cas_segs):
		var ct0: float = float(ci) / float(cas_segs)
		var ct1: float = float(ci + 1) / float(cas_segs)
		var pt_c0: Vector3 = Vector3(0.0, lerpf(4.06, 0.24, ct0 * ct0 * 0.72 + ct0 * 0.28), 1.82 + sin(ct0 * PI * 0.65) * 0.42)
		var pt_c1: Vector3 = Vector3(0.0, lerpf(4.06, 0.24, ct1 * ct1 * 0.72 + ct1 * 0.28), 1.82 + sin(ct1 * PI * 0.65) * 0.42)
		var seg_d: Vector3 = (pt_c1 - pt_c0).normalized()
		var n_front: Vector3 = Vector3(0.0, -seg_d.z, seg_d.y).normalized()
		if n_front.z < 0.0:
			n_front = -n_front
		_emit_sluice_quad(
			st_cas,
			pt_c0 + Vector3(-cw_hw, 0.0, 0.0),
			pt_c0 + Vector3( cw_hw, 0.0, 0.0),
			pt_c1 + Vector3( cw_hw, 0.0, 0.0),
			pt_c1 + Vector3(-cw_hw, 0.0, 0.0),
			n_front,
			Vector2(0.0, ct0 * 1.6), Vector2(1.0, ct0 * 1.6),
			Vector2(1.0, ct1 * 1.6), Vector2(0.0, ct1 * 1.6)
		)
		_emit_sluice_quad(
			st_cas,
			pt_c0 + Vector3( cw_hw, 0.0, -0.04),
			pt_c0 + Vector3(-cw_hw, 0.0, -0.04),
			pt_c1 + Vector3(-cw_hw, 0.0, -0.04),
			pt_c1 + Vector3( cw_hw, 0.0, -0.04),
			-n_front,
			Vector2(1.0, ct0 * 1.6), Vector2(0.0, ct0 * 1.6),
			Vector2(0.0, ct1 * 1.6), Vector2(1.0, ct1 * 1.6)
		)
	st_cas.generate_tangents()
	var cas_mesh: ArrayMesh = st_cas.commit()
	if cas_mesh != null and cas_mesh.get_surface_count() > 0:
		cas_mesh.surface_set_material(0, cascade_mat)
	var cas_mi: MeshInstance3D = MeshInstance3D.new()
	cas_mi.name = "WheelCascadeWaterRibbon"
	cas_mi.mesh = cas_mesh
	cas_mi.transform = m_xf * Transform3D(Basis.IDENTITY, Vector3(3.15, 0.0, 0.0))
	cas_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cas_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	g.add_child(cas_mi)
	_mats.mark_no_batch(cas_mi)

	# Bright blue-white Splash Foam & Mist Clusters at Top Paddle Spillway & Bottom Catch-Basin
	var top_splash_w: Vector3 = m_xf * Vector3(3.15, 3.68, 1.98)
	var bot_splash_w: Vector3 = m_xf * Vector3(3.15, 0.42, 1.95)
	R27Props3D.add_3d_mist_cluster(g, _mats, "SluiceWheelTopSplashMist", top_splash_w, 0.48)
	R27Props3D.add_3d_mist_cluster(g, _mats, "SluiceWheelBasinSplashMist", bot_splash_w, 0.72)
	_add_mist_gpu_particles(g, "SluiceWheelSprayGPU", bot_splash_w + Vector3(0.0, 0.25, 0.0), Vector3(0.65, 0.28, 0.75), 8, 0.55, 1.05)

	_record_audit("landmark_harbor_waterwheel_sluice", "landmark", Vector3(cliff_xz.x, HARBOR_Y, cliff_xz.y), Vector3(2.4, 6.5, 1.8), HARBOR_Y, g)


func _emit_sluice_quad(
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
