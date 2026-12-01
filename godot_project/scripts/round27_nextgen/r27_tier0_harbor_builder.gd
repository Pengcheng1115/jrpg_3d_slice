extends Node3D
class_name R27Tier0HarborBuilder

## Round 27 Next-Gen Tier 0 (0m River Harbor, Deep Emerald Depth-Absorbing Water,
## Timber Cargo Piers, 3 Bobbing Sailboats, 16-Blade Rotating Waterwheel Mill + Euro Dormer,
## Harbor Market Arcade, Waterfall Plunge Pool with Real GPUParticles3D Mist & Boulders,
## Alpine Conifers, Organic Oaks, God-Rays, and West Switchback Grand Stone Stairway 0m -> +6m -> +12m).
## Preserves all R26 walkable decks, colliders, stairs, and clearances verbatim.

const R27Mats := preload("res://scripts/round27_nextgen/r27_hd2d_materials.gd")
const R27Props3D := preload("res://scripts/round27_nextgen/r27_prop_3d_library.gd")

const WATER_Y := -0.55
const BED_Y_TOP := -2.75
const SUN_RAY_DIR := Vector3(0.62, -0.34, -0.71)

var _mats: R27Mats = null
var _root: Node3D = null
var _water_mats: Array[ShaderMaterial] = []
var _godray_mats: Array[ShaderMaterial] = []
var _waterwheel_pivot: Node3D = null
var _wheel_droplets_mmi: MultiMeshInstance3D = null
var _wheel_droplets: Array[Dictionary] = []
var _sailboats: Array[Dictionary] = []
var _lantern_lights: Array[Dictionary] = []
var _anim_t: float = 0.0

var _mist_tex_cache: Texture2D = null
var _shop_anchors: Array[Dictionary] = []
var _npc_anchors: Array[Dictionary] = []
var _audit_items: Array[Dictionary] = []


func build(parent: Node3D, mats: R27Mats) -> void:
	_mats = mats
	_clear_state()

	_root = Node3D.new()
	_root.name = "Tier0_RiverHarborAndMill"
	parent.add_child(_root)

	_build_river_channels_and_quay()
	_build_cargo_piers_and_sailboats()
	_build_waterwheel_mill()
	_build_harbor_market_arcade()
	_build_waterfall_plunge_pool()
	_build_west_switchback_stairway()
	_build_harbor_godrays()
	_register_anchors()


func _clear_state() -> void:
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null
	_water_mats.clear()
	_godray_mats.clear()
	_waterwheel_pivot = null
	_wheel_droplets_mmi = null
	_wheel_droplets.clear()
	_sailboats.clear()
	_lantern_lights.clear()
	_shop_anchors.clear()
	_npc_anchors.clear()
	_audit_items.clear()
	_anim_t = 0.0


func get_shop_anchors() -> Array[Dictionary]:
	return _shop_anchors.duplicate(true)


func get_npc_anchors() -> Array[Dictionary]:
	return _npc_anchors.duplicate(true)


func get_interact_anchors() -> Array[Dictionary]:
	return []


func get_audit_items() -> Array[Dictionary]:
	return _audit_items.duplicate(true)


func step_animations(dt: float) -> void:
	_anim_t += dt
	for wm in _water_mats:
		if wm != null:
			wm.set_shader_parameter("u_anim_time", _anim_t)
	for gm in _godray_mats:
		if gm != null:
			gm.set_shader_parameter("u_anim_time", _anim_t)

	# 16-blade waterwheel smoothly turning around X axis into South-flowing millrace
	if _waterwheel_pivot != null and is_instance_valid(_waterwheel_pivot):
		_waterwheel_pivot.rotate_x(deg_to_rad(28.0) * dt)

	# 3 moored sailboats gently bobbing & rolling on river waves
	for bd in _sailboats:
		var node := bd["node"] as Node3D
		if node != null and is_instance_valid(node):
			var base_p := bd["base_pos"] as Vector3
			var base_yaw := float(bd["base_yaw"])
			var ph := float(bd["phase"])
			node.position = base_p + Vector3(0.0, sin(_anim_t * 1.45 + ph) * 0.065, 0.0)
			node.rotation_degrees = Vector3(
				sin(_anim_t * 1.15 + ph) * 1.4,
				base_yaw,
				cos(_anim_t * 1.35 + ph * 1.2) * 1.9
			)

	# Harbor lanterns warm flicker
	for ll in _lantern_lights:
		var ol := ll["light"] as OmniLight3D
		if ol != null and is_instance_valid(ol):
			var base_e := float(ll["base_energy"])
			var ph := float(ll["phase"])
			ol.light_energy = base_e * (0.94 + 0.06 * sin(_anim_t * 4.2 + ph))

	_step_wheel_droplets(dt)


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


func _make_group(gname: String) -> Node3D:
	var n := Node3D.new()
	n.name = gname
	_root.add_child(n)
	return n


func _get_soft_mist_texture() -> Texture2D:
	if _mist_tex_cache != null:
		return _mist_tex_cache
	var sz := 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz - 1) * 0.5
	for py in range(sz):
		for px in range(sz):
			var dx := (float(px) - half) / half
			var dy := (float(py) - half) / half
			var r2 := dx * dx + dy * dy
			var r := sqrt(r2)
			var edge_fade := 1.0 - smoothstep(0.62, 1.0, r)
			var a := clampf(exp(-r2 * 4.2) * edge_fade, 0.0, 1.0)
			img.set_pixel(px, py, Color(0.92, 0.99, 0.97, a))
	_mist_tex_cache = ImageTexture.create_from_image(img)
	return _mist_tex_cache


func _add_mist_gpu_particles(
	parent: Node3D,
	p_name: String,
	center_pos: Vector3,
	box_extents: Vector3,
	amount: int,
	scale_min: float = 0.65,
	scale_max: float = 2.05
) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.name = p_name
	particles.position = center_pos
	particles.amount = amount
	particles.lifetime = 1.8
	particles.preprocess = 1.5
	particles.explosiveness = 0.0
	particles.randomness = 0.55
	particles.emitting = true
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	particles.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = box_extents
	proc.direction = Vector3(0.0, 1.0, 0.35)
	proc.spread = 46.0
	proc.initial_velocity_min = 0.65
	proc.initial_velocity_max = 2.15
	proc.gravity = Vector3(0.0, -0.26, 0.0)
	proc.damping_min = 0.55
	proc.damping_max = 1.15
	proc.scale_min = scale_min
	proc.scale_max = scale_max

	var grad := Gradient.new()
	grad.set_color(0, Color(0.94, 1.0, 0.98, 0.0))
	grad.add_point(0.24, Color(0.90, 0.99, 0.97, 0.38))
	grad.add_point(0.68, Color(0.84, 0.97, 0.96, 0.22))
	grad.set_color(grad.get_point_count() - 1, Color(0.82, 0.96, 0.95, 0.0))
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad
	proc.color_ramp = grad_tex
	particles.process_material = proc

	var qm := QuadMesh.new()
	qm.size = Vector2(1.20, 1.20)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _get_soft_mist_texture()
	mat.albedo_color = Color(0.92, 0.99, 0.97, 0.38)
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	qm.material = mat
	particles.draw_pass_1 = qm

	parent.add_child(particles)
	_mats.mark_no_batch(particles)
	return particles


func _add_water_quad(
	parent: Node3D,
	w_name: String,
	center_pos: Vector3,
	size_xz: Vector2,
	radial: bool,
	flow_dir: Vector2,
	px_density: float,
	foam_w: float,
	alpha: float = 0.92
) -> MeshInstance3D:
	var pm := PlaneMesh.new()
	pm.size = size_xz
	pm.subdivide_width = maxi(1, int(floor(size_xz.x / 16.0)))
	pm.subdivide_depth = maxi(1, int(floor(size_xz.y / 16.0)))
	var mat := _mats.get_emerald_water_mat(radial, flow_dir, px_density, foam_w, alpha)
	_water_mats.append(mat)

	var mi := MeshInstance3D.new()
	mi.name = w_name
	mi.mesh = pm
	mi.material_override = mat
	mi.position = center_pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(mi)
	_mats.mark_no_batch(mi)
	return mi


func _add_harbor_lantern(parent: Node3D, l_name: String, base_pos: Vector3, energy: float = 1.25, range_m: float = 8.5, phase: float = 0.0) -> void:
	var g := Node3D.new()
	g.name = l_name
	g.position = base_pos
	parent.add_child(g)

	_mats.add_textured_box(g, "Plinth", Vector3(0.0, 0.22, 0.0), Vector3(0.38, 0.44, 0.38), "stone_foundation", 2.0, Color.WHITE, true, 2)
	_mats.add_cylinder_pillar(g, "Post", Vector3(0.0, 0.44, 0.0), 0.09, 2.65, "timber_beam_dark", 8, 2.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "Arm", Vector3(0.0, 3.00, 0.0), Vector3(0.46, 0.12, 0.14), "timber_beam_dark", 2.0, Color.WHITE, false, 2)
	R27Props3D.add_3d_lantern(g, _mats, "Lantern3D", Vector3(0.0, 2.45, 0.0), 0.46, 0.56, 1.45, true)

	var ol := OmniLight3D.new()
	ol.name = "WarmLampLight"
	ol.position = Vector3(0.0, 2.75, 0.0)
	ol.light_color = Color("#FFD288")
	ol.light_energy = energy
	ol.omni_range = range_m
	ol.omni_attenuation = 1.25
	ol.shadow_enabled = false
	g.add_child(ol)
	_lantern_lights.append({"light": ol, "base_energy": energy, "phase": phase})
	_record_audit(l_name, "prop", base_pos, Vector3(0.42, 3.1, 0.42), base_pos.y, g)


func _add_oak_tree(parent: Node3D, t_name: String, base_pos: Vector3, trunk_h: float = 2.6, canopy_scale: float = 1.0, yaw_deg: float = 0.0) -> void:
	var g := R27Props3D.add_3d_oak_organic(parent, _mats, t_name, base_pos, canopy_scale * 0.96, yaw_deg, Color(0.74, 0.94, 0.56))
	_mats.add_world_collider_box(g, "TrunkCol", Vector3(0.0, trunk_h * 0.5, 0.0), Vector3(0.56 * canopy_scale, trunk_h, 0.56 * canopy_scale), 0.0, 2, false)
	var cw := 3.6 * canopy_scale
	var ch := 3.2 * canopy_scale
	_record_audit(t_name, "tree", base_pos, Vector3(cw * 0.7, trunk_h + ch * 0.7, cw * 0.7), base_pos.y, g)


func _add_pine_tree(parent: Node3D, p_name: String, base_pos: Vector3, scale_f: float, yaw_deg: float, cluster: bool, tint: Color) -> void:
	var g := (
		R27Props3D.add_3d_pine_cluster(parent, _mats, p_name, base_pos, scale_f, yaw_deg, tint)
		if cluster
		else R27Props3D.add_3d_pine_tall(parent, _mats, p_name, base_pos, scale_f, yaw_deg, tint)
	)
	_record_audit(p_name, "tree", base_pos, Vector3(2.8 * scale_f, 7.8 * scale_f, 2.8 * scale_f), base_pos.y, g)


func _add_river_boulder(parent: Node3D, b_name: String, pos: Vector3, scale_v: Vector3, yaw_deg: float, large: bool, wet_y: float = 0.20) -> void:
	R27Props3D.add_3d_river_boulder(parent, _mats, b_name, pos, scale_v, yaw_deg, large, wet_y)


func _build_river_channels_and_quay() -> void:
	var g := _make_group("Tier0_HarborQuayAndRiver")

	# 1. Deep Riverbed Substrates (Y_top = -2.75m, ~2.20m below WATER_Y = -0.55m)
	#    so Beer-Lambert absorption in r27_hd2d_water_emerald.gdshader renders rich dark emerald!
	for rb in [
		["MainHarborRiverBed", Vector3(  60.0, -3.10, 198.0), Vector3(519.0, 0.70, 249.5)],
		["WestGorgeRiverBed",  Vector3(-120.0, -3.10, -38.5), Vector3(159.4, 0.70, 222.4)],
		["EastHarborSeaBed",   Vector3( 182.0, -3.10, -38.5), Vector3(279.4, 0.70, 222.4)],
		["MillraceBed",        Vector3( -24.0, -2.85,  66.4), Vector3(  3.6, 0.70,  15.2)],
		["PlungePoolBed",      Vector3(  37.5, -3.12,  60.0), Vector3( 10.2, 0.70,  13.0)],
	]:
		var rba := rb as Array
		var bed := _mats.add_textured_box(g, str(rba[0]), rba[1] as Vector3, rba[2] as Vector3, "water_stone_moss", 12.0, Color(0.42, 0.50, 0.48), false, 2)
		_mats.set_node_cast_shadow(bed, false)

	# 1b. Sloped Dark Stone Underwater Shore Banks (slope Y=-0.75m near wall down to Y=-2.6m in channel)
	#     creating natural jade/turquoise shallows and automatic depth-driven shore foam!
	var shore_banks := [
		["ShoreSlope_SeawallW",    Vector3(-33.9, -1.65, 75.4), Vector3(16.0, 0.42, 3.6), Vector3(34.0, 0.0, 0.0)],
		["ShoreSlope_SeawallMain", Vector3(  5.1, -1.65, 75.4), Vector3(54.4, 0.42, 3.6), Vector3(34.0, 0.0, 0.0)],
		["ShoreSlope_PlungeW",     Vector3( 33.4, -1.68, 60.0), Vector3( 2.8, 0.42, 12.6), Vector3(0.0, 0.0, -36.0)],
		["ShoreSlope_PlungeE",     Vector3( 41.2, -1.68, 60.0), Vector3( 2.8, 0.42, 12.6), Vector3(0.0, 0.0, 36.0)],
		["ShoreSlope_PlungeS",     Vector3( 37.5, -1.72, 66.2), Vector3( 9.2, 0.42, 2.8), Vector3(-34.0, 0.0, 0.0)],
		["ShoreSlope_GorgeEast",   Vector3(-41.2, -1.65,  7.5), Vector3( 3.8, 0.42, 128.0), Vector3(0.0, 0.0, 32.0)],
	]
	for sbi in shore_banks:
		var sba := sbi as Array
		var bank := _mats.add_textured_box(g, str(sba[0]), sba[1] as Vector3, sba[2] as Vector3, "water_stone_moss", 5.0, Color(0.45, 0.52, 0.48), false, 2)
		bank.rotation_degrees = sba[3] as Vector3
		_mats.set_node_cast_shadow(bank, false)

	# 2. Deep Emerald Depth-Absorbing River Channel + Western Gorge + East Sea (foam_w=0.0 -> zero white border seams!)
	_add_water_quad(g, "MainHarborRiver", Vector3(  60.0, WATER_Y, 198.0), Vector2(520.0, 250.0), false, Vector2(1.0, 0.15), 20.0, 0.0, 0.94)
	_add_water_quad(g, "WestGorgeRiver",  Vector3(-120.0, WATER_Y, -38.5), Vector2(160.0, 223.0), false, Vector2(0.08, 1.0), 18.0, 0.0, 0.94)
	_add_water_quad(g, "EastHarborSea",   Vector3( 182.0, WATER_Y, -38.5), Vector2(280.0, 223.0), false, Vector2(0.85, 0.25), 18.0, 0.0, 0.94)
	_add_water_quad(g, "MillraceCanal",   Vector3( -24.0, WATER_Y,  66.4), Vector2(  3.8,  15.2), false, Vector2(0.0, 1.0), 22.0, 0.0, 0.94)

	# 3. 0m Stone Harbor Quay (Y_top = 0.0) split cleanly with ZERO coplanar overlaps
	_mats.add_textured_box(g, "QuayDeckCenter", Vector3(-1.1, -0.90, 59.0), Vector3(42.2, 1.80, 30.0), "plaza_flagstone", 4.0, Color.WHITE, true, 1)
	_mats.add_textured_box(g, "QuayElevatorAlcove", Vector3(18.0, -0.90, 43.25), Vector3(4.0, 1.80, 1.50), "plaza_flagstone", 4.0, Color.WHITE, true, 1)
	_mats.add_textured_box(g, "QuayDeckEastBridgeStrip", Vector3(22.0, -0.90, 52.0), Vector3(4.0, 1.80, 8.0), "plaza_flagstone", 4.0, Color.WHITE, true, 1)
	_mats.add_textured_box(g, "QuayDeckEastNorth", Vector3(34.0, -0.90, 50.0), Vector3(20.0, 1.80, 12.0), "plaza_flagstone", 4.0, Color.WHITE, true, 1)
	_mats.add_textured_box(g, "QuayDeckEastSouth", Vector3(24.0, -0.90, 65.0), Vector3(8.0, 1.80, 18.0), "plaza_flagstone", 4.0, Color.WHITE, true, 1)
	_mats.add_textured_box(g, "QuayDeckEastSEStub", Vector3(30.25, -0.90, 70.0), Vector3(4.5, 1.80, 8.0), "plaza_flagstone", 4.0, Color.WHITE, true, 1)
	_mats.add_textured_box(g, "QuayElevatorPit", Vector3(22.0, -1.09, 46.0), Vector3(4.0, 1.42, 4.0), "stone_foundation", 3.0, Color(0.78, 0.76, 0.74), true, 1)

	_mats.add_textured_box(g, "QuayDeckWestNorth", Vector3(-32.1, -0.90, 51.0), Vector3(19.8, 1.80, 10.0), "plaza_flagstone", 4.0, Color.WHITE, true, 1)
	_mats.add_textured_box(g, "QuayDeckMillCulvertN", Vector3(-24.0, -0.90, 57.5), Vector3(3.6, 1.80, 3.0), "plaza_flagstone", 4.0, Color.WHITE, true, 1)
	_mats.add_textured_box(g, "QuayDeckMillBank", Vector3(-33.9, -0.90, 65.0), Vector3(16.2, 1.80, 18.0), "plaza_flagstone", 4.0, Color.WHITE, true, 1)

	# Wet Mossy Limestone Seawall Facing South along Z=74.0 (extended down to riverbed -2.8m)
	_mats.add_textured_box(g, "SeawallFace_W", Vector3(-33.9, -1.40, 74.15), Vector3(16.2, 2.75, 0.45), "water_stone_moss", 3.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "SeawallFace_Main", Vector3(5.1, -1.40, 74.15), Vector3(54.8, 2.75, 0.45), "water_stone_moss", 3.0, Color.WHITE, true, 2)
	var cop_w := _mats.add_textured_box(g, "SeawallCoping_W", Vector3(-33.9, 0.01, 73.75), Vector3(16.2, 0.03, 0.55), "curb_stone", 3.0, Color.WHITE, false, 1)
	_mats.set_node_cast_shadow(cop_w, false)
	var cop_m := _mats.add_textured_box(g, "SeawallCoping_M", Vector3(5.1, 0.01, 73.75), Vector3(54.8, 0.03, 0.55), "curb_stone", 3.0, Color.WHITE, false, 1)
	_mats.set_node_cast_shadow(cop_m, false)

	var cob := _mats.add_textured_box(g, "HarborCobbleBoulevard", Vector3(0.0, 0.007, 65.5), Vector3(40.0, 0.014, 6.2), "cobble_street", 4.0, Color(0.96, 0.94, 0.90), false, 1)
	_mats.set_node_cast_shadow(cob, false)

	# Millrace Channel Walls + Safe Guardrails + Arched Oak Footbridge at Z=60.2
	_mats.add_textured_box(g, "MillraceWallW", Vector3(-25.9, -1.25, 66.5), Vector3(0.32, 2.50, 15.0), "water_stone_moss", 3.0, Color.WHITE, true, 32)
	_mats.add_textured_box(g, "MillraceWallE", Vector3(-22.1, -1.25, 66.5), Vector3(0.32, 2.50, 15.0), "water_stone_moss", 3.0, Color.WHITE, true, 32)
	_mats.add_textured_box(g, "MillraceCulvertArchN", Vector3(-24.0, -1.25, 59.0), Vector3(3.8, 2.50, 0.32), "water_stone_moss", 3.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "MillFootbridgeDeck", Vector3(-24.0, -0.09, 60.2), Vector3(4.4, 0.18, 2.4), "harbor_wood_pier", 2.5, Color.WHITE, true, 1)
	_mats.add_textured_box(g, "MillFootbridgeRailN", Vector3(-24.0, 0.48, 59.05), Vector3(4.4, 0.96, 0.18), "timber_beam_dark", 2.0, Color.WHITE, true, 32)
	_mats.add_textured_box(g, "MillFootbridgeRailS", Vector3(-24.0, 0.48, 61.35), Vector3(4.4, 0.96, 0.18), "timber_beam_dark", 2.0, Color.WHITE, true, 32)
	_mats.add_textured_box(g, "MillraceRailW", Vector3(-25.9, 0.48, 67.6), Vector3(0.24, 0.96, 12.6), "timber_beam_dark", 2.5, Color.WHITE, true, 32)
	_mats.add_textured_box(g, "MillraceRailE", Vector3(-22.1, 0.48, 67.6), Vector3(0.24, 0.96, 12.6), "timber_beam_dark", 2.5, Color.WHITE, true, 32)

	# Perimeter Safety Guardrails along Quay Edges (leaving 3 Pier openings wide open!)
	_mats.add_textured_box(g, "QuayGuard_W", Vector3(-41.8, 0.52, 60.0), Vector3(0.32, 1.05, 28.0), "water_stone_moss", 3.0, Color.WHITE, true, 32)
	var quay_south_segs := [
		[-41.5, -26.0], [-22.0, -12.1], [-7.9, 1.7], [6.3, 16.0], [20.0, 32.4]
	]
	for si in range(quay_south_segs.size()):
		var seg := quay_south_segs[si] as Array
		var x0 := float(seg[0])
		var x1 := float(seg[1])
		var cx := (x0 + x1) * 0.5
		var w := x1 - x0
		_mats.add_textured_box(g, "QuaySouthRail_%d" % si, Vector3(cx, 0.46, 73.75), Vector3(w, 0.92, 0.24), "timber_beam_dark", 2.5, Color.WHITE, true, 32)
		var nb := maxi(2, int(floor(w / 5.0)))
		for bi in range(nb):
			var bx := lerpf(x0 + 0.8, x1 - 0.8, float(bi) / float(maxi(1, nb - 1)))
			_mats.add_cylinder_pillar(g, "QuayBollard_%d_%d" % [si, bi], Vector3(bx, 0.0, 73.45), 0.16, 0.55, "timber_beam_dark", 8, 1.5, Color(0.85, 0.82, 0.78), false, 2)

	# Harbor Lanterns
	var harbor_lamps := [
		Vector3(-18.0, 0.0, 70.5), Vector3(-6.0, 0.0, 70.5),
		Vector3(8.5, 0.0, 70.5), Vector3(22.0, 0.0, 70.5),
		Vector3(-29.2, 0.0, 57.6), Vector3(14.5, 0.0, 49.4),
	]
	for li in range(harbor_lamps.size()):
		_add_harbor_lantern(g, "HarborLamp_%d" % li, harbor_lamps[li], 1.25, 9.0, float(li) * 0.8)

	# Organic Sculpted Oaks + Alpine Pine Conifers (strictly off walkable paths!)
	_add_oak_tree(g, "HarborOak_NW", Vector3(-39.2, 0.0, 52.0), 2.8, 1.05, 20.0)
	_add_oak_tree(g, "HarborOak_Mid", Vector3(-13.8, 0.0, 59.5), 2.7, 1.02, 65.0)
	_add_oak_tree(g, "HarborOak_East", Vector3(31.2, 0.0, 51.0), 2.6, 0.98, -35.0)

	_add_pine_tree(g, "HarborPine_WestBankS", Vector3(-39.6, 0.0, 71.2), 1.08, 18.0, false, Color(0.42, 0.66, 0.38))
	_add_pine_tree(g, "HarborPine_WestBankN", Vector3(-39.2, 0.0, 60.2), 0.94, -42.0, true, Color(0.46, 0.70, 0.40))
	_add_pine_tree(g, "HarborPine_QuayNE", Vector3(30.5, 0.0, 48.0), 0.96, 35.0, false, Color(0.44, 0.68, 0.40))
	_add_pine_tree(g, "HarborPine_QuayCenterN", Vector3(-6.5, 0.0, 47.8), 0.90, -25.0, true, Color(0.48, 0.72, 0.42))

	# Sculpted Harbor Shore & Canal Bank River Boulders
	_add_river_boulder(g, "HarborBoulder_SW", Vector3(-43.6, -1.35, 72.5), Vector3(1.25, 1.20, 1.15), 25.0, true, 0.20)
	_add_river_boulder(g, "HarborBoulder_MillOut", Vector3(-27.8, -1.65, 76.0), Vector3(0.78, 0.72, 0.78), -32.0, false, 0.15)
	_add_river_boulder(g, "HarborBoulder_ShoreE", Vector3(11.8, -1.68, 75.6), Vector3(0.76, 0.68, 0.76), 52.0, false, 0.15)
	_add_river_boulder(g, "HarborBoulder_EastCliff", Vector3(45.0, -1.25, 72.0), Vector3(1.20, 1.35, 1.10), -18.0, true, 0.25)
	_add_river_boulder(g, "HarborBoulder_EastShore", Vector3(36.5, -1.60, 75.8), Vector3(0.90, 0.85, 0.85), 74.0, false, 0.15)


func _build_cargo_piers_and_sailboats() -> void:
	var g := _make_group("Tier0_PiersAndSailboats")

	var pier_specs := [
		{"name": "Pier_West",   "x": -10.0, "w": 4.0, "z_end": 84.5},
		{"name": "Pier_Center", "x":   4.0, "w": 4.4, "z_end": 86.0},
		{"name": "Pier_East",   "x":  18.0, "w": 3.8, "z_end": 83.5},
	]
	for ps in pier_specs:
		var pname := str(ps["name"])
		var px := float(ps["x"])
		var pw := float(ps["w"])
		var z_start := 73.8
		var z_end := float(ps["z_end"])
		var plen := z_end - z_start
		var cz := (z_start + z_end) * 0.5

		# Timber plank deck flush at Y=0.0
		_mats.add_textured_box(g, pname + "_Deck", Vector3(px, -0.14, cz), Vector3(pw, 0.28, plen), "harbor_wood_pier", 3.0, Color.WHITE, true, 1)
		_mats.add_textured_box(g, pname + "_TrimL", Vector3(px - pw * 0.46, -0.10, cz), Vector3(0.22, 0.34, plen), "timber_beam_dark", 2.5, Color.WHITE, false, 2)
		_mats.add_textured_box(g, pname + "_TrimR", Vector3(px + pw * 0.46, -0.10, cz), Vector3(0.22, 0.34, plen), "timber_beam_dark", 2.5, Color.WHITE, false, 2)

		# Pilings grounded firmly into -2.75m riverbed
		var n_piles := 4
		for pi in range(n_piles):
			var pz := lerpf(z_start + 1.4, z_end - 0.6, float(pi) / float(n_piles - 1))
			_mats.add_cylinder_pillar(g, "%s_PileL_%d" % [pname, pi], Vector3(px - pw * 0.44, -2.90, pz), 0.18, 3.25, "timber_beam_dark", 8, 2.0, Color.WHITE, false, 2)
			_mats.add_cylinder_pillar(g, "%s_PileR_%d" % [pname, pi], Vector3(px + pw * 0.44, -2.90, pz), 0.18, 3.25, "timber_beam_dark", 8, 2.0, Color.WHITE, false, 2)

		_mats.add_world_collider_box(g, pname + "_GuardL", Vector3(px - pw * 0.50, 0.85, cz), Vector3(0.24, 1.7, plen), 0.0, 32)
		_mats.add_world_collider_box(g, pname + "_GuardR", Vector3(px + pw * 0.50, 0.85, cz), Vector3(0.24, 1.7, plen), 0.0, 32)
		_mats.add_world_collider_box(g, pname + "_GuardTip", Vector3(px, 0.85, z_end), Vector3(pw, 1.7, 0.28), 0.0, 32)

		R27Props3D.add_3d_fish_barrel(g, _mats, pname + "_FishBarrel3D", Vector3(px - pw * 0.25, 0.0, z_start + 3.2), 1.0, 15.0, true)
		R27Props3D.add_3d_anchor_rope(g, _mats, pname + "_AnchorRope3D", Vector3(px + pw * 0.26, 0.0, z_end - 2.0), 1.0, -20.0)
		_mats.add_textured_box(g, pname + "_Crate", Vector3(px - pw * 0.24, 0.34, z_end - 3.6), Vector3(0.75, 0.68, 0.75), "market_fruit_crates", 1.8, Color.WHITE, true, 2)
		_record_audit(pname + "_crate", "prop", Vector3(px - pw * 0.24, 0.0, z_end - 3.6), Vector3(0.75, 0.68, 0.75), 0.0, g)

	# Harbor Cargo Crane Hoist on Central Quay near Pier Center
	var crane_pos := Vector3(-1.5, 0.0, 72.2)
	_mats.add_textured_box(g, "HarborCranePlinth", crane_pos + Vector3(0.0, 0.25, 0.0), Vector3(1.1, 0.50, 1.1), "stone_foundation", 2.0, Color.WHITE, true, 2)
	_mats.add_cylinder_pillar(g, "HarborCraneMast", crane_pos + Vector3(0.0, 0.50, 0.0), 0.22, 4.2, "timber_beam_dark", 8, 2.0, Color.WHITE, true, 2)
	var boom := _mats.add_rotated_textured_box(g, "HarborCraneBoom", crane_pos + Vector3(0.0, 4.35, 1.30), Vector3(0.24, 0.26, 3.6), 0.0, "timber_beam_dark", 2.0, Color.WHITE, false, 2)
	boom.rotation_degrees.x = -18.0
	R27Props3D.add_3d_crane_hoist(g, _mats, "HarborCraneHoist3D", crane_pos + Vector3(0.0, 2.40, 2.6), 2.35)
	_record_audit("prop_harbor_crane", "prop", crane_pos, Vector3(1.2, 4.8, 1.2), 0.0, g)

	# 3 Moored Pixel Wooden Sailboats gently bobbing (dynamic static_batch = false!)
	var boat_specs := [
		{"name": "Sailboat_West",   "pos": Vector3(-14.6, WATER_Y + 0.22, 81.2), "yaw": 14.0,  "phase": 0.0, "scale": 1.00},
		{"name": "Sailboat_Center", "pos": Vector3(  8.8, WATER_Y + 0.22, 82.8), "yaw": -16.0, "phase": 2.1, "scale": 1.08},
		{"name": "Sailboat_East",   "pos": Vector3( 22.6, WATER_Y + 0.22, 80.5), "yaw": 10.0,  "phase": 4.2, "scale": 0.96},
	]
	for bs in boat_specs:
		var bnode := _build_pixel_sailboat(g, str(bs["name"]), bs["pos"] as Vector3, float(bs["yaw"]), float(bs["scale"]))
		_sailboats.append({
			"node": bnode,
			"base_pos": bs["pos"] as Vector3,
			"base_yaw": float(bs["yaw"]),
			"phase": float(bs["phase"]),
		})


func _emit_oriented_quad(
	st: SurfaceTool,
	p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3,
	outward_hint: Vector3,
	u0: Vector2, u1: Vector2, u2: Vector2, u3: Vector2
) -> void:
	var n := (p2 - p0).cross(p1 - p0).normalized()
	if n.length_squared() < 0.0001:
		n = outward_hint.normalized()
	if n.dot(outward_hint) < 0.0:
		n = -n
		st.set_normal(n)
		st.set_uv(u0); st.add_vertex(p0)
		st.set_uv(u3); st.add_vertex(p3)
		st.set_uv(u2); st.add_vertex(p2)
		st.set_normal(n)
		st.set_uv(u0); st.add_vertex(p0)
		st.set_uv(u2); st.add_vertex(p2)
		st.set_uv(u1); st.add_vertex(p1)
	else:
		st.set_normal(n)
		st.set_uv(u0); st.add_vertex(p0)
		st.set_uv(u1); st.add_vertex(p1)
		st.set_uv(u2); st.add_vertex(p2)
		st.set_normal(n)
		st.set_uv(u0); st.add_vertex(p0)
		st.set_uv(u2); st.add_vertex(p2)
		st.set_uv(u3); st.add_vertex(p3)


func _add_rigging_line(parent: Node3D, rname: String, p_a: Vector3, p_b: Vector3, thick: float = 0.045) -> void:
	var d := p_b - p_a
	var len_m := maxf(0.05, d.length())
	var fwd := d / len_m
	var up_ref := Vector3.UP if absf(fwd.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var mi := MeshInstance3D.new()
	mi.name = rname
	mi.mesh = _mats.make_box_mesh(Vector3(thick, thick, len_m), "timber_beam_dark", 1.5, Color(0.74, 0.62, 0.46))
	mi.transform = Transform3D(Basis.looking_at(fwd, up_ref), (p_a + p_b) * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	_mats.mark_no_batch(mi)


func _build_pixel_sailboat(parent: Node3D, bname: String, pos: Vector3, yaw_deg: float, sc: float) -> Node3D:
	var b := Node3D.new()
	b.name = bname
	b.position = pos
	b.rotation_degrees.y = yaw_deg
	b.scale = Vector3.ONE * sc
	parent.add_child(b)
	_mats.mark_no_batch(b)

	var stations := [
		[-3.70, 0.96, 1.06, 0.34, -0.32],
		[-2.30, 1.38, 0.88, 0.06, -0.44],
		[-0.50, 1.50, 0.78, -0.04, -0.48],
		[ 1.40, 1.38, 0.80, 0.00, -0.46],
		[ 3.00, 0.95, 0.90, 0.14, -0.36],
		[ 4.30, 0.36, 1.08, 0.38, -0.15],
		[ 5.15, 0.05, 1.26, 0.76,  0.14],
	]

	var st_hull := SurfaceTool.new()
	st_hull.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_deck := SurfaceTool.new()
	st_deck.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring_pts := func(st_arr: Array) -> Array[Vector3]:
		var z := float(st_arr[0])
		var hw := float(st_arr[1])
		var yd := float(st_arr[2])
		var yb := float(st_arr[3])
		var yk := float(st_arr[4])
		return [
			Vector3(-hw, yd, z),
			Vector3(-hw * 0.74, yb, z),
			Vector3(0.0, yk, z),
			Vector3(hw * 0.74, yb, z),
			Vector3(hw, yd, z),
		]

	for si in range(stations.size() - 1):
		var a := ring_pts.call(stations[si] as Array) as Array[Vector3]
		var c := ring_pts.call(stations[si + 1] as Array) as Array[Vector3]
		var za := float((stations[si] as Array)[0])
		var zc := float((stations[si + 1] as Array)[0])
		var u0 := (za + 3.7) / 3.0
		var u1 := (zc + 3.7) / 3.0
		for j in range(4):
			var v0 := float(j) * 0.38
			var v1 := float(j + 1) * 0.38
			var mid := (a[j] + a[j + 1] + c[j] + c[j + 1]) * 0.25
			var out_dir := Vector3(mid.x, -0.45 if (j == 1 or j == 2) else 0.05, 0.15 if si >= 4 else 0.0)
			if out_dir.length_squared() < 0.01:
				out_dir = Vector3.DOWN
			_emit_oriented_quad(st_hull, a[j], a[j + 1], c[j + 1], c[j], out_dir, Vector2(u0, v0), Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0))

		var d_a_l := a[0] * 0.94 + Vector3(0.0, -0.01, 0.0)
		var d_a_r := a[4] * 0.94 + Vector3(0.0, -0.01, 0.0)
		var d_c_l := c[0] * 0.94 + Vector3(0.0, -0.01, 0.0)
		var d_c_r := c[4] * 0.94 + Vector3(0.0, -0.01, 0.0)
		d_a_l.z = za; d_a_r.z = za; d_c_l.z = zc; d_c_r.z = zc
		d_a_l.y = float((stations[si] as Array)[2]) - 0.04
		d_a_r.y = d_a_l.y
		d_c_l.y = float((stations[si + 1] as Array)[2]) - 0.04
		d_c_r.y = d_c_l.y
		_emit_oriented_quad(st_deck, d_a_l, d_a_r, d_c_r, d_c_l, Vector3.UP, Vector2(0.0, u0), Vector2(1.0, u0), Vector2(1.0, u1), Vector2(0.0, u1))

	var s0 := ring_pts.call(stations[0] as Array) as Array[Vector3]
	_emit_oriented_quad(st_hull, s0[0], s0[1], s0[3], s0[4], Vector3.BACK * -1.0, Vector2(0, 0), Vector2(0, 0.5), Vector2(0.7, 0.5), Vector2(0.7, 0))
	_emit_oriented_quad(st_hull, s0[1], s0[2], s0[3], s0[1], Vector3.BACK * -1.0, Vector2(0, 0.5), Vector2(0.35, 0.9), Vector2(0.7, 0.5), Vector2(0, 0.5))

	st_hull.generate_tangents()
	var hull_m := st_hull.commit()
	if hull_m != null and hull_m.get_surface_count() > 0:
		hull_m.surface_set_material(0, _mats.get_world_mat("harbor_wood_pier", Vector2.ONE, Color(0.96, 0.92, 0.86), false, false))
	var hull_mi := MeshInstance3D.new()
	hull_mi.name = "SculptedHull"
	hull_mi.mesh = hull_m
	hull_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	hull_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	b.add_child(hull_mi)
	_mats.mark_no_batch(hull_mi)

	st_deck.generate_tangents()
	var deck_m := st_deck.commit()
	if deck_m != null and deck_m.get_surface_count() > 0:
		deck_m.surface_set_material(0, _mats.get_world_mat("wood_planks_oak", Vector2.ONE, Color.WHITE, false, false))
	var deck_mi := MeshInstance3D.new()
	deck_mi.name = "SculptedDeck"
	deck_mi.mesh = deck_m
	deck_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	deck_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	b.add_child(deck_mi)
	_mats.mark_no_batch(deck_mi)

	for si in range(stations.size() - 1):
		var a_st := stations[si] as Array
		var b_st := stations[si + 1] as Array
		for sgn in [-1.0, 1.0]:
			var pa := Vector3(sgn * float(a_st[1]), float(a_st[2]) + 0.14, float(a_st[0]))
			var pb := Vector3(sgn * float(b_st[1]), float(b_st[2]) + 0.14, float(b_st[0]))
			_add_rigging_line(b, "Gunwale_%d_%.0f" % [si, sgn], pa, pb, 0.18)
	_add_rigging_line(b, "KeelSpine", Vector3(0.0, -0.48, -3.6), Vector3(0.0, -0.42, 3.2), 0.22)
	_add_rigging_line(b, "CutwaterStem", Vector3(0.0, -0.38, 3.2), Vector3(0.0, 1.28, 5.15), 0.20)
	_add_rigging_line(b, "BowspritSpar", Vector3(0.0, 1.12, 4.15), Vector3(0.0, 1.66, 6.20), 0.14)
	_mats.add_textured_box(b, "SternCabin", Vector3(0.0, 1.24, -2.75), Vector3(2.05, 0.68, 1.75), "wood_oak_furniture", 2.0, Color.WHITE, false, 2, false)
	_mats.add_textured_box(b, "SternRudder", Vector3(0.0, 0.25, -3.82), Vector3(0.14, 1.20, 0.55), "timber_beam_dark", 1.5, Color.WHITE, false, 2, false)

	_mats.add_cylinder_pillar(b, "MainMast", Vector3(0.0, 0.72, 0.35), 0.14, 6.65, "timber_beam_dark", 8, 2.5, Color.WHITE, false, 2, false)
	_mats.add_textured_box(b, "UpperYard", Vector3(0.0, 6.25, 0.52), Vector3(4.35, 0.15, 0.15), "timber_beam_dark", 2.0, Color.WHITE, false, 2, false)
	_mats.add_textured_box(b, "LowerBoom", Vector3(0.0, 2.30, 0.52), Vector3(3.90, 0.13, 0.13), "timber_beam_dark", 2.0, Color.WHITE, false, 2, false)

	var st_sail := SurfaceTool.new()
	st_sail.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 3
	var cols := 3
	var sail_pt := func(ci: int, ri: int) -> Vector3:
		var u := float(ci) / float(cols)
		var v := float(ri) / float(rows)
		var half_w := lerpf(2.05, 1.82, v)
		var sx := lerpf(-half_w, half_w, u)
		var sy := lerpf(6.20, 2.36, v)
		var belly := 0.82 * sin(u * PI) * sin(v * PI) + 0.12 * sin(v * PI)
		return Vector3(sx, sy, 0.56 + belly)

	for ri in range(rows):
		for ci in range(cols):
			var p00 := sail_pt.call(ci, ri) as Vector3
			var p10 := sail_pt.call(ci + 1, ri) as Vector3
			var p01 := sail_pt.call(ci, ri + 1) as Vector3
			var p11 := sail_pt.call(ci + 1, ri + 1) as Vector3
			var u0 := float(ci) / float(cols)
			var u1 := float(ci + 1) / float(cols)
			var v0 := float(ri) / float(rows)
			var v1 := float(ri + 1) / float(rows)
			_emit_oriented_quad(st_sail, p00, p01, p11, p10, Vector3.BACK, Vector2(u0, v0), Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0))

	st_sail.generate_tangents()
	var sail_m := st_sail.commit()
	if sail_m != null and sail_m.get_surface_count() > 0:
		sail_m.surface_set_material(0, _mats.get_world_mat("sail_cloth_cream", Vector2.ONE, Color(1.02, 1.0, 0.96), false, true))
	var sail_mi := MeshInstance3D.new()
	sail_mi.name = "CurvedConcaveSail"
	sail_mi.mesh = sail_m
	sail_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sail_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	b.add_child(sail_mi)
	_mats.mark_no_batch(sail_mi)

	_add_rigging_line(b, "Forestay", Vector3(0.0, 6.90, 0.35), Vector3(0.0, 1.62, 6.08), 0.045)
	_add_rigging_line(b, "Backstay", Vector3(0.0, 6.90, 0.35), Vector3(0.0, 1.56, -3.55), 0.045)
	_add_rigging_line(b, "ShroudL", Vector3(0.0, 6.50, 0.35), Vector3(-1.42, 0.94, -0.10), 0.042)
	_add_rigging_line(b, "ShroudR", Vector3(0.0, 6.50, 0.35), Vector3( 1.42, 0.94, -0.10), 0.042)
	_add_rigging_line(b, "YardLiftL", Vector3(0.0, 7.10, 0.35), Vector3(-1.95, 6.26, 0.52), 0.04)
	_add_rigging_line(b, "YardLiftR", Vector3(0.0, 7.10, 0.35), Vector3( 1.95, 6.26, 0.52), 0.04)

	R27Props3D.add_3d_pennant_banner(b, _mats, "MastPennant3D", Vector3(0.0, 7.20, 0.35), 0.72, 1.05, 18.0, "crimson_gold", false)
	R27Props3D.add_3d_fish_barrel(b, _mats, "CargoFish3D", Vector3(-0.48, 0.76, -0.55), 0.90, 15.0, false)
	_mats.add_cylinder_pillar(b, "BowLanternPost", Vector3(0.0, 1.05, 4.10), 0.055, 0.96, "timber_beam_dark", 6, 1.5, Color.WHITE, false, 2, false)
	R27Props3D.add_3d_lantern(b, _mats, "BowLantern3D", Vector3(0.0, 1.45, 4.10), 0.42, 0.52, 1.4, false)
	_mats.consolidate_rigid_group(b)
	return b


func _build_waterwheel_mill() -> void:
	var g := _make_group("Tier0_WaterwheelMill")
	var mp := Vector3(-30.0, 0.0, 66.0)

	_mats.add_textured_box(g, "MillStoneBase", mp + Vector3(0.0, 1.80, 0.0), Vector3(8.0, 3.60, 9.2), "water_stone_moss", 4.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "MillUpperStory", mp + Vector3(0.0, 5.25, 0.0), Vector3(8.4, 3.30, 9.6), "plaster_warm_ochre", 4.0, Color.WHITE, true, 2)
	_mats.add_sloped_roof(g, "MillRoof", mp + Vector3(0.0, 6.90, 0.0), 9.4, 10.6, 2.9, 0.0, "roof_terracotta", 2.2, Color.WHITE, false, false, "plaster_timber_cream")
	_mats.add_textured_box(g, "MillChimney", mp + Vector3(-2.6, 8.2, -2.5), Vector3(1.1, 3.6, 1.1), "hearth_brick_stone", 3.0, Color.WHITE, false, 2)
	_mats.add_textured_box(g, "MillChimneyCap", mp + Vector3(-2.6, 10.05, -2.5), Vector3(1.35, 0.24, 1.35), "curb_stone", 2.0, Color.WHITE, false, 2)

	# European Half-Timber Roof Dormer projecting onto the East slope facing Harbor Camera
	R27Props3D.add_3d_roof_dormer(g, _mats, "MillEastDormer3D", mp + Vector3(1.90, 7.65, 1.20), 90.0, 1.05, "roof_terracotta", "plaster_warm_ochre")

	# Overhead Harbor Clothesline strung high (>= 6.8m) between Mill Roof eave and grounded Quay Post north of Footbridge
	_mats.add_textured_box(g, "HarborClothesPost", Vector3(-19.6, 4.10, 60.2), Vector3(0.24, 8.20, 0.24), "timber_beam_dark", 2.5, Color.WHITE, true, 2)
	R27Props3D.add_3d_clothesline(g, _mats, "HarborMillClothesline3D", mp + Vector3(3.2, 7.90, -3.5), Vector3(-19.6, 7.90, 60.2), 0.38, 2701, true)

	# Doors & Glowing Leaded Windows
	_mats.add_panel_box(g, "MillFrontDoor", mp + Vector3(4.02, 1.25, -2.0), Vector3(0.18, 2.5, 1.75), "door_oak_arched", 1.75, 2.5, Color.WHITE, 0.0, false, 2)
	_mats.add_panel_box(g, "MillSouthWin", mp + Vector3(0.0, 5.25, 4.82), Vector3(2.1, 1.85, 0.18), "window_warm_leaded", 2.1, 1.85, Color(1.06, 1.0, 0.92), 0.25, false, 2)
	_mats.add_panel_box(g, "MillEastWin", mp + Vector3(4.22, 5.25, 0.0), Vector3(0.18, 1.85, 2.1), "window_warm_leaded", 2.1, 1.85, Color(1.06, 1.0, 0.92), 0.25, false, 2)
	R27Props3D.add_3d_flower_box(g, _mats, "MillFlowerBox3D", mp + Vector3(4.36, 4.18, 0.0), 1.45, 0.65, -90.0, true)

	_mats.add_textured_box(g, "MillFlourPallet", mp + Vector3(2.8, 0.08, -4.0), Vector3(1.6, 0.16, 1.2), "wood_oak_furniture", 2.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "MillFlourSackA", mp + Vector3(2.5, 0.50, -4.0), Vector3(0.62, 0.68, 0.56), "plaster_timber_cream", 1.8, Color(0.96, 0.90, 0.76), true, 2)
	_mats.add_textured_box(g, "MillFlourSackB", mp + Vector3(3.15, 0.45, -3.9), Vector3(0.56, 0.58, 0.52), "plaster_warm_ochre", 1.8, Color(0.98, 0.92, 0.78), true, 2)
	R27Props3D.add_3d_wheat_sheaf(g, _mats, "MillWheatA3D", mp + Vector3(3.95, 0.0, -3.6), 1.0, -45.0)
	R27Props3D.add_3d_wheat_sheaf(g, _mats, "MillWheatB3D", mp + Vector3(-2.0, 0.0, 5.0), 1.0, 10.0)
	_record_audit("bld_waterwheel_mill", "building", mp, Vector3(8.0, 9.8, 9.2), 0.0, g)

	# Large Smoothly Rotating 16-Blade Wooden Waterwheel at (-24.2, 1.3, 66.0), R = 3.2m
	var wp := Vector3(-24.2, 1.3, 66.0)
	var axle := _mats.add_cylinder_pillar(g, "MillAxle", Vector3(-26.1, 1.3, 66.0), 0.24, 2.7, "timber_beam_dark", 8, 2.0, Color.WHITE, false, 2)
	axle.rotation_degrees.z = -90.0

	_waterwheel_pivot = Node3D.new()
	_waterwheel_pivot.name = "Waterwheel16BladeRotor"
	_waterwheel_pivot.position = wp
	g.add_child(_waterwheel_pivot)
	_mats.mark_no_batch(_waterwheel_pivot)

	_mats.add_cylinder_pillar(_waterwheel_pivot, "WheelHub", Vector3(-0.35, 0.0, 0.0), 0.52, 0.70, "wood_oak_furniture", 10, 2.0, Color.WHITE, false, 2, false).rotation_degrees.z = -90.0

	var wheel_r := 3.20
	var inner_r := 2.55
	var n_blades := 16
	for bi in range(n_blades):
		var a := float(bi) * TAU / float(n_blades)
		var cy := cos(a)
		var cz := sin(a)
		var rim_p := Vector3(0.0, cy * inner_r, cz * inner_r)
		var rim_seg := _mats.add_textured_box(_waterwheel_pivot, "WheelRim_%d" % bi, rim_p, Vector3(0.88, 0.22, 1.08), "timber_beam_dark", 2.0, Color.WHITE, false, 2, false)
		rim_seg.rotation.x = -a

		var blade_p := Vector3(0.0, cy * (wheel_r - 0.30), cz * (wheel_r - 0.30))
		var blade := _mats.add_textured_box(_waterwheel_pivot, "WheelBlade_%d" % bi, blade_p, Vector3(1.06, 0.72, 0.12), "harbor_wood_pier", 2.0, Color.WHITE, false, 2, false)
		blade.rotation.x = -a + deg_to_rad(18.0)

		if bi % 2 == 0:
			var spoke_p := Vector3(0.0, cy * (inner_r * 0.5), cz * (inner_r * 0.5))
			var spoke := _mats.add_textured_box(_waterwheel_pivot, "WheelSpoke_%d" % bi, spoke_p, Vector3(0.16, inner_r, 0.18), "timber_beam_dark", 2.0, Color.WHITE, false, 2, false)
			spoke.rotation.x = -a

	_mats.consolidate_rigid_group(_waterwheel_pivot)

	# Real GPUParticles3D Rising Spray & Mist Plume at Waterwheel Outflow (amount=22, lifetime=1.8, preprocess=1.5)
	_add_mist_gpu_particles(g, "WaterwheelOutflowMistGPU", Vector3(-24.0, WATER_Y + 0.45, 68.0), Vector3(0.85, 0.35, 1.45), 22, 0.70, 1.35)

	# Animated Pixel Water Spray Droplets off the turning wheel paddles
	var d_count := 36
	var d_mm := MultiMesh.new()
	d_mm.transform_format = MultiMesh.TRANSFORM_3D
	d_mm.instance_count = d_count
	var d_quad := QuadMesh.new()
	d_quad.size = Vector2(0.08, 0.08)
	var d_mat := StandardMaterial3D.new()
	d_mat.albedo_color = Color("#E8FBFF")
	d_mat.emission_enabled = true
	d_mat.emission = Color("#A8F2FF")
	d_mat.emission_energy_multiplier = 1.15
	d_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	d_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	d_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	d_quad.material = d_mat
	d_mm.mesh = d_quad

	_wheel_droplets_mmi = MultiMeshInstance3D.new()
	_wheel_droplets_mmi.name = "WaterwheelSprayDroplets"
	_wheel_droplets_mmi.multimesh = d_mm
	_wheel_droplets_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wheel_droplets_mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	g.add_child(_wheel_droplets_mmi)

	var rng := RandomNumberGenerator.new()
	rng.seed = 26001
	_wheel_droplets.clear()
	for i in range(d_count):
		var start_z := wp.z + rng.randf_range(-2.6, 2.8)
		var start_y := WATER_Y + rng.randf_range(0.15, 2.2)
		_wheel_droplets.append({
			"origin": Vector3(wp.x + rng.randf_range(-0.55, 0.55), start_y, start_z),
			"vel": Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(0.9, 1.9), rng.randf_range(0.8, 2.0)),
			"phase": rng.randf_range(0.0, 1.0),
			"period": rng.randf_range(0.55, 0.95),
			"scale": rng.randf_range(0.75, 1.35),
		})
	_step_wheel_droplets(0.0)


func _step_wheel_droplets(dt: float) -> void:
	if _wheel_droplets_mmi == null or _wheel_droplets_mmi.multimesh == null:
		return
	var mm := _wheel_droplets_mmi.multimesh
	for i in range(_wheel_droplets.size()):
		var d := _wheel_droplets[i]
		var ph := fmod(float(d["phase"]) + dt / float(d["period"]), 1.0)
		d["phase"] = ph
		var orig := d["origin"] as Vector3
		var vel := d["vel"] as Vector3
		var t := ph * float(d["period"])
		var pos := orig + vel * t + Vector3(0.0, -5.2 * t * t, 0.0)
		pos.y = maxf(WATER_Y + 0.05, pos.y)
		var sc := float(d["scale"]) * (1.0 - ph * 0.3)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * sc), pos))


func _build_harbor_market_arcade() -> void:
	var g := _make_group("Tier0_HarborMarketArcade")
	# Covered Harbor Market Arcade shifted South-West (X in [9.2, 24.8], Z in [55.7, 61.3])
	# so it sits flush behind HarborCobbleBoulevard, keeps Elevator (22, 46) clear, AND gives
	# >11m horizontal clearance + clean unobstructed sightline to WaterfallLowerSheet in Showcase 04!
	_mats.add_textured_box(g, "HarborArcadeBackWall", Vector3(17.0, 2.1, 56.5), Vector3(14.8, 4.2, 0.50), "plaster_timber_cream", 4.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "HarborArcadeUpper", Vector3(17.0, 5.4, 57.1), Vector3(14.8, 2.4, 2.4), "plaster_sage_trim", 4.0, Color.WHITE, true, 2)
	_mats.add_sloped_roof(g, "HarborArcadeRoof", Vector3(17.0, 6.6, 58.5), 15.6, 5.6, 1.85, 0.0, "roof_slate_blue", 2.2, Color.WHITE, true, false, "plaster_timber_cream")

	for px in [9.8, 14.6, 19.4, 24.2]:
		_mats.add_textured_box(g, "HarborArcPostBase_%.1f" % px, Vector3(px, 0.22, 60.8), Vector3(0.46, 0.44, 0.46), "stone_foundation", 2.0, Color.WHITE, true, 2)
		_mats.add_cylinder_pillar(g, "HarborArcPost_%.1f" % px, Vector3(px, 0.44, 60.8), 0.16, 3.16, "timber_beam_dark", 8, 2.0, Color.WHITE, true, 2)

	var stall_specs := [
		{"name": "FishStall",  "x": 12.2, "awning": "awning_blue_cream", "tex": "market_fruit_crates"},
		{"name": "TradeStall", "x": 17.0, "awning": "awning_teal_gold",  "tex": "wood_oak_furniture"},
		{"name": "RopeStall",  "x": 21.8, "awning": "awning_red_cream",  "tex": "wood_oak_furniture"},
	]
	for ss in stall_specs:
		var sname := str(ss["name"])
		var sx := float(ss["x"])
		_mats.add_textured_box(g, sname + "_Counter", Vector3(sx, 0.45, 59.2), Vector3(3.4, 0.90, 1.05), str(ss["tex"]), 2.2, Color.WHITE, true, 2)
		_mats.add_textured_box(g, sname + "_BackShelf", Vector3(sx, 1.15, 57.05), Vector3(3.6, 2.30, 0.65), "wood_oak_furniture", 2.4, Color.WHITE, true, 2)
		var awn := _mats.add_rotated_textured_box(g, sname + "_Awning", Vector3(sx, 3.08, 61.2), Vector3(4.5, 0.08, 1.85), 0.0, str(ss["awning"]), 2.0, Color.WHITE, false, 2, true)
		awn.rotation_degrees.x = 22.0
		_record_audit("harbor_" + sname.to_lower(), "stall", Vector3(sx, 0.0, 59.2), Vector3(3.6, 3.1, 2.6), 0.0, g)

	R27Props3D.add_3d_fish_barrel(g, _mats, "HarborStallFishA3D", Vector3(11.0, 0.0, 61.1), 1.0, 0.0, true)
	R27Props3D.add_3d_fish_barrel(g, _mats, "HarborStallFishB3D", Vector3(13.2, 0.0, 61.2), 0.95, 20.0, true)
	R27Props3D.add_3d_food_feast(g, _mats, "HarborStallTradeFood3D", Vector3(17.0, 0.90, 59.2), 1.05, 0.0)
	R27Props3D.add_3d_anchor_rope(g, _mats, "HarborStallAnchor3D", Vector3(22.9, 0.0, 61.0), 1.0, -15.0)
	R27Props3D.add_3d_hanging_herbs(g, _mats, "HarborStallHerbs3D", Vector3(17.0, 2.35, 60.6), 1.15, 0.85, 0.0)
	_mats.add_textured_box(g, "HarborStallLanternCord", Vector3(17.0, 2.86, 61.5), Vector3(0.05, 0.24, 0.05), "timber_beam_dark", 1.5, Color.WHITE, false, 2)
	R27Props3D.add_3d_lantern(g, _mats, "HarborStallLantern3D", Vector3(17.0, 2.25, 61.5), 0.46, 0.56, 1.45, true)

	var stall_light := OmniLight3D.new()
	stall_light.name = "HarborMarketLight"
	stall_light.position = Vector3(17.0, 2.55, 61.2)
	stall_light.light_color = Color("#FFD68E")
	stall_light.light_energy = 1.25
	stall_light.omni_range = 9.5
	stall_light.shadow_enabled = false
	g.add_child(stall_light)
	_lantern_lights.append({"light": stall_light, "base_energy": 1.25, "phase": 1.4})


func _build_waterfall_plunge_pool() -> void:
	var g := _make_group("Tier0_WaterfallPlungePool")
	var pc := Vector3(36.0, WATER_Y, 60.0)

	# Carved Mossy Limestone Basin rimming X in [32.4, 44.5], Z in [53.0, 68.0]
	_mats.add_textured_box(g, "PlungeRimWest", Vector3(32.5, -0.55, 60.5), Vector3(0.65, 2.55, 15.0), "water_stone_moss", 3.5, Color.WHITE, true, 32)
	_mats.add_textured_box(g, "PlungeRimEast", Vector3(43.2, -0.35, 60.5), Vector3(2.8, 4.90, 16.0), "cliff_rock_strata", 5.0, Color.WHITE, true, 2)
	_mats.add_textured_box(g, "PlungeRimSouth", Vector3(37.8, -0.65, 68.0), Vector3(11.2, 1.80, 1.0), "water_stone_moss", 3.5, Color.WHITE, true, 32)

	# Deep Emerald Radial Plunge Pool
	_add_water_quad(g, "WaterfallPlungeWater", pc + Vector3(1.5, 0.04, 0.0), Vector2(10.5, 13.5), true, Vector2(0.0, 1.0), 24.0, 0.16, 0.94)

	# Wooden Viewing Pier Deck along West side of Plunge Pool (X in [28.0, 32.5], Z in [56.0, 66.0], Y=0.0)
	_mats.add_textured_box(g, "PlungeViewingDeck", Vector3(30.25, -0.10, 61.0), Vector3(4.5, 0.20, 10.0), "harbor_wood_pier", 3.0, Color.WHITE, true, 1)
	_mats.add_textured_box(g, "PlungeViewRail", Vector3(32.35, 0.50, 61.0), Vector3(0.20, 1.00, 10.0), "timber_beam_dark", 2.5, Color.WHITE, true, 32)
	R27Props3D.add_3d_lantern(g, _mats, "PlungeLantern3D", Vector3(32.35, 1.00, 56.25), 0.44, 0.54, 1.35, true)

	# Sculpted River Boulders framing the Plunge Pool Rim
	_add_river_boulder(g, "PlungeBoulder_NW", Vector3(33.5, -1.35, 53.6), Vector3(0.85, 0.90, 0.80), 22.0, false, 0.25)
	_add_river_boulder(g, "PlungeBoulder_NE", Vector3(40.6, -1.15, 54.4), Vector3(1.10, 1.25, 1.05), -40.0, true, 0.30)
	_add_river_boulder(g, "PlungeBoulder_E",  Vector3(41.2, -1.25, 60.5), Vector3(1.05, 1.15, 1.10), 65.0, true, 0.25)
	_add_river_boulder(g, "PlungeBoulder_SE", Vector3(40.8, -1.40, 66.8), Vector3(0.95, 1.00, 0.90), -12.0, false, 0.20)
	_add_river_boulder(g, "PlungeBoulder_SW", Vector3(33.4, -1.45, 67.2), Vector3(0.85, 0.85, 0.85), 48.0, false, 0.20)

	# Alpine Pines seated solidly on PlungeRimEast (Y_top = 2.10) framing the waterfall
	_add_pine_tree(g, "HarborPine_WaterfallE_A", Vector3(43.2, 2.10, 56.5), 1.12, -18.0, false, Color(0.42, 0.65, 0.38))
	_add_pine_tree(g, "HarborPine_WaterfallE_B", Vector3(43.2, 2.10, 64.0), 1.04, 34.0, true, Color(0.45, 0.68, 0.40))

	# Real GPUParticles3D Rising Spray Plume at Waterfall Plunge Impact (amount=44, lifetime=1.8, preprocess=1.5)
	_add_mist_gpu_particles(g, "PlungePoolMistGPU", Vector3(36.4, WATER_Y + 0.42, 55.8), Vector3(2.8, 0.35, 1.8), 44, 0.72, 2.25)


func _build_west_switchback_stairway() -> void:
	var g := _make_group("Tier0_WestSwitchbackStairway")
	var f1_p0 := Vector3(-22.2, 0.0, 54.6)
	var f1_p1 := Vector3(-31.8, 5.985, 54.6)
	_mats.add_stair_flight(g, "WestSwitchFlight1", f1_p0, f1_p1, 4.2, 20, "plaza_flagstone", "stone_foundation", 4.0, true)

	_mats.add_textured_box(g, "WestMidLandingDeckW", Vector3(-33.9, 2.48, 51.6), Vector3(4.2, 7.0, 10.4), "stone_foundation", 4.0, Color.WHITE, true, 1)
	var mid_pave_w := _mats.add_textured_box(g, "WestMidLandingPaveW", Vector3(-33.9, 5.992, 51.6), Vector3(4.05, 0.016, 10.25), "plaza_flagstone", 3.5, Color(1.04, 1.02, 0.98), false, 1)
	_mats.set_node_cast_shadow(mid_pave_w, false)

	_mats.add_textured_box(g, "WestMidLandingDeckE", Vector3(-30.9, 2.48, 48.6), Vector3(1.8, 7.0, 4.4), "stone_foundation", 4.0, Color.WHITE, true, 1)
	var mid_pave_e := _mats.add_textured_box(g, "WestMidLandingPaveE", Vector3(-30.9, 5.992, 48.6), Vector3(1.8, 0.016, 4.25), "plaza_flagstone", 3.5, Color(1.04, 1.02, 0.98), false, 1)
	_mats.set_node_cast_shadow(mid_pave_e, false)

	var f2_p0 := Vector3(-30.0, 6.0, 48.6)
	var f2_p1 := Vector3(-20.4, 11.985, 48.6)
	_mats.add_stair_flight(g, "WestSwitchFlight2", f2_p0, f2_p1, 4.2, 20, "plaza_flagstone", "stone_foundation", 4.0, true)

	_mats.add_textured_box(g, "WestArrivalBalconyDeck", Vector3(-18.0, 11.65, 48.5), Vector3(4.8, 0.70, 5.0), "wood_deck_bridge", 4.0, Color.WHITE, true, 1)
	_mats.add_textured_box(g, "WestArrivalBalconyPier", Vector3(-18.0, 5.65, 48.5), Vector3(4.4, 11.3, 4.4), "stone_foundation", 4.0, Color.WHITE, true, 2)
	_add_balustrade_seg(g, "WestArrivalBal_E", Vector3(-15.75, 12.0, 46.0), Vector3(-15.75, 12.0, 50.85), 1.05)
	_add_balustrade_seg(g, "WestArrivalBal_S", Vector3(-20.4, 12.0, 50.85), Vector3(-15.75, 12.0, 50.85), 1.05)

	_add_angled_stair_cheek(g, "WestFlight1_RailS", f1_p0, Vector3(-31.8, 6.0, 54.6), -2.25, 0.95)
	_add_angled_stair_cheek(g, "WestFlight1_RailN", f1_p0, Vector3(-31.8, 6.0, 54.6),  2.25, 0.95)
	_add_angled_stair_cheek(g, "WestFlight2_RailN", f2_p0, Vector3(-20.4, 12.0, 48.6), -2.25, 0.95)
	_add_angled_stair_cheek(g, "WestFlight2_RailS", f2_p0, Vector3(-20.4, 12.0, 48.6),  2.25, 0.95)

	_mats.add_textured_box(g, "WestMidParapetW", Vector3(-35.85, 6.525, 51.6), Vector3(0.30, 1.05, 10.4), "stone_foundation", 3.0, Color.WHITE, true, 32)
	_mats.add_textured_box(g, "WestMidParapetN", Vector3(-33.0, 6.525, 46.55), Vector3(6.0, 1.05, 0.30), "stone_foundation", 3.0, Color.WHITE, true, 32)
	_mats.add_textured_box(g, "WestMidParapetS", Vector3(-33.9, 6.525, 56.65), Vector3(4.2, 1.05, 0.30), "stone_foundation", 3.0, Color.WHITE, true, 32)
	_mats.add_textured_box(g, "WestMidParapetInnerE", Vector3(-31.65, 6.525, 51.525), Vector3(0.30, 1.05, 1.65), "stone_foundation", 3.0, Color.WHITE, true, 32)
	_mats.add_textured_box(g, "WestMidParapetInnerS", Vector3(-30.9, 6.525, 50.65), Vector3(1.8, 1.05, 0.30), "stone_foundation", 3.0, Color.WHITE, true, 32)

	_add_harbor_lantern(g, "WestMidStairLamp", Vector3(-35.2, 6.0, 51.6), 1.35, 9.0, 2.2)
	R27Props3D.add_3d_flower_box(g, _mats, "WestMidFlowers3D", Vector3(-35.3, 6.0, 53.8), 1.35, 0.60, 90.0, true)
	_add_harbor_lantern(g, "WestBotStairLamp", Vector3(-21.2, 0.0, 57.3), 1.30, 8.5, 0.4)


func _build_harbor_godrays() -> void:
	var g := _make_group("Tier0_HarborGodRays")
	var dir := SUN_RAY_DIR.normalized()
	var shafts := [
		["GodRay_HarborQuay", Vector3(-18.0, 21.0, 86.0), 34.0, 2.0, 5.5, 0.14],
		["GodRay_PlungeSpray", Vector3(18.0, 18.0, 78.0), 30.0, 1.8, 5.2, 0.16],
	]
	for sd in shafts:
		var sa := sd as Array
		var mi := _mats.add_godray_beam(g, str(sa[0]), sa[1] as Vector3, float(sa[2]), float(sa[3]), float(sa[4]), dir, float(sa[5]))
		if mi != null and mi.material_override is ShaderMaterial:
			_godray_mats.append(mi.material_override as ShaderMaterial)


func _add_balustrade_seg(parent: Node3D, b_name: String, p0: Vector3, p1: Vector3, height: float = 1.05) -> void:
	var span := p1 - p0
	var length := span.length()
	if length < 0.2:
		return
	var mid := (p0 + p1) * 0.5
	var yaw := rad_to_deg(atan2(-span.z, span.x))
	_mats.add_rotated_textured_box(parent, b_name + "_Base", mid + Vector3(0.0, 0.14, 0.0), Vector3(length, 0.28, 0.34), yaw, "stone_foundation", 3.0, Color.WHITE, false, 32)
	_mats.add_rotated_textured_box(parent, b_name + "_Rail", mid + Vector3(0.0, height - 0.09, 0.0), Vector3(length, 0.18, 0.38), yaw, "plaza_flagstone", 3.0, Color(1.05, 1.03, 1.0), false, 32)
	var n_posts := maxi(2, int(ceil(length / 2.6)) + 1)
	for i in range(n_posts):
		var t := float(i) / float(n_posts - 1)
		var pp := p0.lerp(p1, t)
		_mats.add_rotated_textured_box(parent, "%s_Post_%d" % [b_name, i], pp + Vector3(0.0, height * 0.5, 0.0), Vector3(0.28, height, 0.30), yaw, "stone_foundation", 2.0, Color.WHITE, false, 32)
	_mats.add_world_collider_box(parent, b_name + "_Col", mid + Vector3(0.0, 1.15, 0.0), Vector3(length + 0.25, 2.3, 0.45), yaw, 32)


func _add_angled_stair_cheek(parent: Node3D, cname: String, p0: Vector3, p1: Vector3, side_offset: float, rail_h: float) -> void:
	var delta := p1 - p0
	var horiz := Vector2(delta.x, delta.z)
	var run := maxf(0.25, horiz.length())
	var fwd := Vector3(horiz.x, 0.0, horiz.y).normalized()
	var right := Vector3(-fwd.z, 0.0, fwd.x).normalized()
	var slope_len := delta.length()
	var yaw_rad := atan2(-fwd.x, -fwd.z)
	var pitch := atan2(delta.y, run)
	var mid := (p0 + p1) * 0.5 + right * side_offset + Vector3(0.0, rail_h * 0.45, 0.0)

	var rail := _mats.add_textured_box(parent, cname, mid, Vector3(0.30, rail_h + 0.20, maxf(0.3, slope_len - 0.15)), "stone_foundation", 3.0, Color.WHITE, true, 32)
	rail.rotation = Vector3(pitch, yaw_rad, 0.0)


func _register_anchors() -> void:
	_shop_anchors = [
		{
			"id": "harbor_market",
			"name": "海港贸易与鲜鱼市集",
			"title": "海港贸易与鲜鱼市集",
			"service": "item_shop",
			"shop_type": "item",
			"pos": Vector3(17.0, 0.0, 61.6),
			"yaw_deg": 0.0,
			"npc_id": "harbor_merchant",
			"radius": 2.9,
			"label": "[E] 海港贸易摊（旅途补给与航海干粮）",
			"prompt": "[E] 海港贸易摊 · 购买补给",
		},
	]

	_npc_anchors = [
		{
			"id": "owen",
			"char_key": "owen",
			"name": "水手欧文",
			"name_zh": "水手欧文",
			"role": "河港码头主管",
			"service": "",
			"pos": Vector3(2.8, 0.0, 69.2),
			"yaw_deg": 180.0,
			"shop_id": "",
			"dialogue_id": "owen_harbor_talk",
			"line": "风铃河港今天水位正好！三艘商船刚刚卸完小麦和海盐，东边还能乘升降机直达 +12m 崖壁和 +24m 主城哦。",
		},
		{
			"id": "harbor_merchant",
			"char_key": "merchant",
			"name": "海港商贩凯尔",
			"name_zh": "海港商贩凯尔",
			"role": "河港商贩",
			"service": "item_shop",
			"pos": Vector3(17.0, 0.0, 60.2),
			"yaw_deg": 0.0,
			"shop_id": "harbor_market",
			"dialogue_id": "harbor_trade_talk",
			"line": "刚靠岸的新鲜海货、风干果脯和回复药水应有尽有，要不要带点上山？",
		},
		{
			"id": "harbor_angler",
			"char_key": "patron_a",
			"name": "码头老渔夫",
			"name_zh": "码头老渔夫",
			"role": "河港渔夫",
			"service": "",
			"pos": Vector3(-10.0, 0.0, 79.2),
			"yaw_deg": 180.0,
			"shop_id": "",
			"dialogue_id": "harbor_angler_talk",
			"line": "听见东边瀑布的水声了吗？水流从 +24m 悬崖飞泻下来，连水车磨坊都转得格外欢快！",
		},
		{
			"id": "mill_apprentice",
			"char_key": "villager_f",
			"name": "磨坊学徒小艾",
			"name_zh": "磨坊学徒小艾",
			"role": "水车磨坊学徒",
			"service": "",
			"pos": Vector3(-26.8, 0.0, 61.5),
			"yaw_deg": 90.0,
			"shop_id": "",
			"dialogue_id": "mill_apprentice_talk",
			"line": "这座十六叶木水车磨出来的面粉，每天都要送去 +24m 集市上米娅的面包坊呢！",
		},
	]
