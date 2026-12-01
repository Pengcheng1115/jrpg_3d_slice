extends Node3D
class_name R28Tier0HarborBuilder

## Round 28 Expanded Tier 0 (5.5x Grand Capital: 0m River Harbor, South Breakwater Crescent
## & 2 Grand 3-Masted Trading Galleons, West Riverside Farmstead + Covered Bridge + Windmill Valley
## & Vineyards, East Maritime Shipyard + 19m Lighthouse + Harbor Canal Bridge + Maritime Customs
## Hall + Open-Air Seafood Bazaar + Outer Cape Fortified Watchtower & Signal Brazier).

const R27Mats := preload("res://scripts/round27_nextgen/r27_hd2d_materials.gd")
const R27Props3D := preload("res://scripts/round27_nextgen/r27_prop_3d_library.gd")
const R28Trees := preload("res://scripts/round28_expanded_city/r28_tree_3d_library.gd")

const WATER_Y := -0.55
const BED_Y_TOP := -2.75
const SUN_RAY_DIR := Vector3(0.62, -0.34, -0.71)
const LAYER_WALKABLE := 1
const LAYER_SOLID := 2
const LAYER_GUARDRAIL := 32

var _mats: R27Mats = null
var _root: Node3D = null
var _water_mats: Array[ShaderMaterial] = []
var _godray_mats: Array[ShaderMaterial] = []
var _waterwheel_pivot: Node3D = null
var _valley_windmill_rotor: Node3D = null
var _wheel_droplets_mmi: MultiMeshInstance3D = null
var _wheel_droplets: Array[Dictionary] = []
var _farm_wheat_mmi: MultiMeshInstance3D = null
var _farm_wheat_mat: ShaderMaterial = null
var _sailboats: Array[Dictionary] = []
var _lantern_lights: Array[Dictionary] = []
var _anim_t: float = 0.0

var _mist_tex_cache: Texture2D = null
var _shop_anchors: Array[Dictionary] = []
var _npc_anchors: Array[Dictionary] = []
var _interact_anchors: Array[Dictionary] = []
var _audit_items: Array[Dictionary] = []


func build(parent: Node3D, mats: R27Mats) -> void:
	_mats = mats
	_clear_state()

	_root = Node3D.new()
	_root.name = "Tier0_ExpandedRiverHarborAndWings"
	parent.add_child(_root)

	_build_river_channels_and_quay()
	_build_cargo_piers_and_sailboats()
	_build_south_harbor_galleons_and_crescent()
	_build_waterwheel_mill()
	_build_harbor_market_arcade()
	_build_waterfall_plunge_pool()
	_build_west_switchback_stairway()
	_build_west_wheat_farmstead()
	_build_west_windmill_valley_and_vineyards()
	_build_east_maritime_shipyard_and_lighthouse()
	_build_east_customs_port_and_cape_fort()
	_build_harbor_godrays()
	_register_anchors()


func _clear_state() -> void:
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null
	_water_mats.clear()
	_godray_mats.clear()
	_waterwheel_pivot = null
	_valley_windmill_rotor = null
	_wheel_droplets_mmi = null
	_wheel_droplets.clear()
	_farm_wheat_mmi = null
	_farm_wheat_mat = null
	_sailboats.clear()
	_lantern_lights.clear()
	_shop_anchors.clear()
	_npc_anchors.clear()
	_interact_anchors.clear()
	_audit_items.clear()
	_anim_t = 0.0


func get_shop_anchors() -> Array[Dictionary]:
	return _shop_anchors.duplicate(true)


func get_npc_anchors() -> Array[Dictionary]:
	return _npc_anchors.duplicate(true)


func get_interact_anchors() -> Array[Dictionary]:
	return _interact_anchors.duplicate(true)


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
	if _farm_wheat_mat != null:
		_farm_wheat_mat.set_shader_parameter("u_anim_time", _anim_t)

	if _waterwheel_pivot != null and is_instance_valid(_waterwheel_pivot):
		_waterwheel_pivot.rotate_x(deg_to_rad(28.0) * dt)
	if _valley_windmill_rotor != null and is_instance_valid(_valley_windmill_rotor):
		_valley_windmill_rotor.rotate_z(deg_to_rad(-32.0) * dt)

	for bd in _sailboats:
		var node := bd["node"] as Node3D
		if node != null and is_instance_valid(node):
			var base_p := bd["base_pos"] as Vector3
			var base_yaw := float(bd["base_yaw"])
			var ph := float(bd["phase"])
			node.position = base_p + Vector3(0.0, sin(_anim_t * 1.45 + ph) * 0.065, 0.0)
			node.rotation_degrees = Vector3(
				sin(_anim_t * 1.15 + ph) * 1.3,
				base_yaw,
				cos(_anim_t * 1.35 + ph * 1.2) * 1.7
			)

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

	_mats.add_textured_box(g, "Plinth", Vector3(0.0, 0.22, 0.0), Vector3(0.38, 0.44, 0.38), "stone_foundation", 2.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "Post", Vector3(0.0, 0.44, 0.0), 0.09, 2.65, "timber_beam_dark", 8, 2.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "Arm", Vector3(0.0, 3.00, 0.0), Vector3(0.46, 0.12, 0.14), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)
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


func _add_bench(parent: Node3D, b_name: String, base_pos: Vector3, yaw_deg: float = 0.0) -> void:
	_mats.add_rotated_textured_box(parent, b_name + "_Seat", base_pos + Vector3(0.0, 0.44, 0.0), Vector3(2.0, 0.14, 0.56), yaw_deg, "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_rotated_textured_box(parent, b_name + "_Leg", base_pos + Vector3(0.0, 0.21, 0.0), Vector3(1.65, 0.42, 0.42), yaw_deg, "stone_foundation", 2.0, Color.WHITE, false, LAYER_SOLID)
	_record_audit(b_name, "prop", base_pos, Vector3(2.0, 0.52, 0.56), base_pos.y, parent)


func _add_oak_tree(parent: Node3D, t_name: String, base_pos: Vector3, trunk_h: float = 2.6, canopy_scale: float = 1.0, yaw_deg: float = 0.0) -> void:
	var g := R28Trees.add_3d_oak_organic(parent, _mats, t_name, base_pos, canopy_scale * 0.96, yaw_deg, Color(0.99, 1.01, 0.94))
	var cw := 3.6 * canopy_scale
	var ch := 3.2 * canopy_scale
	_record_audit(t_name, "tree", base_pos, Vector3(cw * 0.7, trunk_h + ch * 0.7, cw * 0.7), base_pos.y, g)


func _add_pine_tree(parent: Node3D, p_name: String, base_pos: Vector3, scale_f: float, yaw_deg: float, cluster: bool, _tint: Color = Color.WHITE) -> void:
	var bright_tint := Color(0.96, 1.02, 0.95) if cluster else Color(0.98, 1.02, 0.96)
	var g := (
		R28Trees.add_3d_pine_cluster(parent, _mats, p_name, base_pos, scale_f, yaw_deg, bright_tint)
		if cluster
		else R28Trees.add_3d_pine_tall(parent, _mats, p_name, base_pos, scale_f, yaw_deg, bright_tint)
	)
	_record_audit(p_name, "tree", base_pos, Vector3(2.8 * scale_f, 7.8 * scale_f, 2.8 * scale_f), base_pos.y, g)


func _add_river_boulder(parent: Node3D, b_name: String, pos: Vector3, scale_v: Vector3, yaw_deg: float, large: bool, wet_y: float = 0.20) -> void:
	var fn := "river_boulder_b.glb" if large else "river_boulder_a.glb"
	var tri := _mats.get_triplanar_cliff_mat(0.66, Color(0.86, 0.88, 0.90), Color(0.56, 0.76, 0.42), wet_y, 0.0, Color(0.45, 0.58, 0.72), 0.28)
	_mats.add_r27_glb_instance(parent, b_name, fn, pos, scale_v, yaw_deg, {"_all": tri}, true, true)
	var col_root := Node3D.new()
	col_root.name = b_name + "_ColRoot"
	col_root.position = pos
	col_root.rotation_degrees.y = yaw_deg
	parent.add_child(col_root)
	var sx := absf(scale_v.x)
	var sy := absf(scale_v.y)
	var sz := absf(scale_v.z)
	if large:
		_mats.add_world_collider_box(col_root, b_name + "_Col", Vector3(-0.22 * sx, 1.32 * sy, 0.04 * sz), Vector3(4.4 * sx, 2.65 * sy, 3.9 * sz), 0.0, LAYER_SOLID, true)
	else:
		_mats.add_world_collider_box(col_root, b_name + "_Col", Vector3(-0.08 * sx, 0.92 * sy, 0.04 * sz), Vector3(3.0 * sx, 1.85 * sy, 2.75 * sz), 0.0, LAYER_SOLID, true)


func _add_shore_slope(parent: Node3D, s_name: String, pos: Vector3, size: Vector3, rot_deg: Vector3) -> void:
	var bank := _mats.add_textured_box(parent, s_name, pos, size, "water_stone_moss", 5.0, Color(0.45, 0.52, 0.48), false, LAYER_SOLID)
	bank.rotation_degrees = rot_deg
	_mats.set_node_cast_shadow(bank, false)


func _add_guardrail_run(parent: Node3D, r_name: String, p0: Vector3, p1: Vector3, tex_key: String = "timber_beam_dark", h: float = 0.96, with_bollards: bool = false) -> void:
	var span := p1 - p0
	var length := span.length()
	if length < 0.2:
		return
	var mid := (p0 + p1) * 0.5
	var yaw := rad_to_deg(atan2(-span.z, span.x))
	_mats.add_rotated_textured_box(parent, r_name + "_Bar", mid + Vector3(0.0, h * 0.5, 0.0), Vector3(length, h, 0.24), yaw, tex_key, 2.5, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
	if with_bollards:
		var nb := maxi(2, int(floor(length / 5.0)))
		for bi in range(nb):
			var t := float(bi) / float(maxi(1, nb - 1))
			var bp := p0.lerp(p1, t)
			_mats.add_cylinder_pillar(parent, "%s_Bol_%d" % [r_name, bi], bp, 0.16, 0.55, "timber_beam_dark", 8, 1.5, Color(0.85, 0.82, 0.78), false, LAYER_SOLID)


func _build_river_channels_and_quay() -> void:
	var g := _make_group("Tier0_HarborQuayAndRiver")

	# 1. Deep Riverbed Substrates (Y_top = -2.75m, ~2.20m below WATER_Y = -0.55m)
	for rb in [
		["MainHarborRiverBed", Vector3(  60.0, -3.10, 198.0), Vector3(519.0, 0.70, 249.5)],
		["WestGorgeRiverBed",  Vector3(-118.0, -3.10, -38.5), Vector3(163.4, 0.70, 222.4)],
		["EastHarborSeaBed",   Vector3( 181.0, -3.10, -38.5), Vector3(277.4, 0.70, 222.4)],
		["MillraceBed",        Vector3( -24.0, -2.85,  70.5), Vector3(  3.8, 0.70,  23.4)],
		["PlungePoolBed",      Vector3(  37.8, -3.12,  66.5), Vector3( 11.2, 0.70,  26.0)],
	]:
		var rba := rb as Array
		var bed := _mats.add_textured_box(g, str(rba[0]), rba[1] as Vector3, rba[2] as Vector3, "water_stone_moss", 12.0, Color(0.42, 0.50, 0.48), false, LAYER_SOLID)
		_mats.set_node_cast_shadow(bed, false)

	# 1b. Sloped Dark Stone Underwater Shore Banks for natural jade shallows & depth-driven foam
	for sbi in [
		["ShoreSlope_SeawallW",    Vector3(-31.4, -1.65, 83.4), Vector3(11.6, 0.42, 3.6),   Vector3(34.0, 0.0, 0.0)],
		["ShoreSlope_SeawallMain", Vector3(  5.2, -1.65, 83.65), Vector3(54.4, 0.42, 3.6),   Vector3(34.0, 0.0, 0.0)],
		["ShoreSlope_ChannelW",    Vector3( 33.4, -1.68, 68.0), Vector3( 2.8, 0.42, 28.0),  Vector3(0.0, 0.0, -36.0)],
		["ShoreSlope_ChannelE",    Vector3( 41.8, -1.68, 68.0), Vector3( 2.8, 0.42, 28.0),  Vector3(0.0, 0.0,  36.0)],
		["ShoreSlope_GorgeEast",   Vector3(-37.8, -1.65, 16.0), Vector3( 3.6, 0.42, 130.0), Vector3(0.0, 0.0,  32.0)],
	]:
		var sba := sbi as Array
		_add_shore_slope(g, str(sba[0]), sba[1] as Vector3, sba[2] as Vector3, sba[3] as Vector3)

	# 2. Deep Emerald Depth-Absorbing River Channel + West Gorge + East Sea
	#    Exact outer boundary matches X in [-200..320], Z in [-150..323] for OuterSea_* flush join!
	_add_water_quad(g, "MainHarborRiver", Vector3(  60.0, WATER_Y, 198.0), Vector2(520.0, 250.0), false, Vector2(1.0, 0.15), 20.0, 0.0, 0.94)
	_add_water_quad(g, "WestGorgeRiver",  Vector3(-118.0, WATER_Y, -38.5), Vector2(164.0, 223.0), false, Vector2(0.08, 1.0), 18.0, 0.0, 0.94)
	_add_water_quad(g, "EastHarborSea",   Vector3( 181.0, WATER_Y, -38.5), Vector2(278.0, 223.0), false, Vector2(0.85, 0.25), 18.0, 0.0, 0.94)
	_add_water_quad(g, "MillraceCanal",   Vector3( -24.0, WATER_Y,  65.9), Vector2(  3.8,  14.2), false, Vector2(0.0, 1.0), 22.0, 0.0, 0.94)

	# 3. Central 0m Stone Harbor Quay expanded southward to Z=82.0 (Y in [-2.8, 0.0])
	_mats.add_textured_box(g, "QuayDeckCenter",          Vector3(-1.1, -1.40, 63.0), Vector3(42.2, 2.80, 38.0), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_mats.add_textured_box(g, "QuayElevatorAlcove",      Vector3(18.0, -1.40, 43.25), Vector3(4.0, 2.80, 1.50), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_mats.add_textured_box(g, "QuayDeckEastBridgeStrip", Vector3(22.0, -1.40, 52.0),  Vector3(4.0, 2.80, 8.0),  "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_mats.add_textured_box(g, "QuayDeckEastNorth",       Vector3(33.5, -1.40, 50.0),  Vector3(19.0, 2.80, 12.0),"plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_mats.add_textured_box(g, "QuayDeckEastSouth",       Vector3(24.0, -1.40, 69.0),  Vector3(8.0, 2.80, 26.0), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_mats.add_textured_box(g, "QuayDeckEastSEStub",      Vector3(30.25,-1.40, 75.0),  Vector3(4.5, 2.80, 14.0), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_mats.add_textured_box(g, "QuayElevatorPit",         Vector3(22.0, -1.59, 46.0),  Vector3(4.0, 2.42, 4.0),  "stone_foundation", 3.0, Color(0.78, 0.76, 0.74), true, LAYER_WALKABLE)

	_mats.add_textured_box(g, "QuayDeckWestNorth",       Vector3(-29.6,-1.40, 51.0),  Vector3(14.8, 2.80, 10.0), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_mats.add_textured_box(g, "QuayDeckMillCulvertN",    Vector3(-24.0,-1.40, 57.5),  Vector3(3.6,  2.80,  3.0), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_mats.add_textured_box(g, "QuayDeckMillBank",        Vector3(-31.4,-1.40, 69.0),  Vector3(11.2, 2.80, 26.0), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)

	# Wet Mossy Limestone Seawall along Z=82.0 + East Channel Edge X=32.5
	_mats.add_textured_box(g, "SeawallFace_W",    Vector3(-31.4, -1.40, 82.15), Vector3(11.2, 2.75, 0.45), "water_stone_moss", 3.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "SeawallFace_Main", Vector3(  5.2, -1.40, 82.15), Vector3(54.8, 2.75, 0.45), "water_stone_moss", 3.0, Color.WHITE, true, LAYER_SOLID)
	var cop_w := _mats.add_textured_box(g, "SeawallCoping_W", Vector3(-31.4, 0.015, 81.75), Vector3(11.2, 0.030, 0.55), "curb_stone", 3.0, Color.WHITE, false, LAYER_WALKABLE)
	_mats.set_node_cast_shadow(cop_w, false)
	var cop_m := _mats.add_textured_box(g, "SeawallCoping_M", Vector3(5.2, 0.015, 81.75), Vector3(54.8, 0.030, 0.55), "curb_stone", 3.0, Color.WHITE, false, LAYER_WALKABLE)
	_mats.set_node_cast_shadow(cop_m, false)

	# Broad 14m Harbor Boulevard Cobble Inlays (split around MillSouthBridgeDeck so 0 overlap!)
	var cob_n := _mats.add_textured_box(g, "HarborCobbleNorth", Vector3(0.0, 0.014, 65.5), Vector3(40.0, 0.028, 6.2), "cobble_street", 4.0, Color(0.96, 0.94, 0.90), false, LAYER_WALKABLE)
	_mats.set_node_cast_shadow(cob_n, false)
	var cob_sw := _mats.add_textured_box(g, "HarborCobbleBoulevardS_W", Vector3(-29.9, 0.014, 76.0), Vector3(7.2, 0.028, 8.8), "cobble_street", 4.0, Color(0.96, 0.94, 0.90), false, LAYER_WALKABLE)
	_mats.set_node_cast_shadow(cob_sw, false)
	var cob_se := _mats.add_textured_box(g, "HarborCobbleBoulevardS_E", Vector3(4.4, 0.014, 76.0), Vector3(52.2, 0.028, 8.8), "cobble_street", 4.0, Color(0.96, 0.94, 0.90), false, LAYER_WALKABLE)
	_mats.set_node_cast_shadow(cob_se, false)

	# Millrace Channel Walls + 2 Bridges over Millrace (Z=60.2 & South Boulevard Bridge Z=77.0)
	_mats.add_textured_box(g, "MillraceWallW", Vector3(-25.9, -1.25, 70.5), Vector3(0.32, 2.50, 23.0), "water_stone_moss", 3.0, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
	_mats.add_textured_box(g, "MillraceWallE", Vector3(-22.1, -1.25, 70.5), Vector3(0.32, 2.50, 23.0), "water_stone_moss", 3.0, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
	_mats.add_textured_box(g, "MillraceCulvertArchN", Vector3(-24.0, -1.25, 59.0), Vector3(3.8, 2.50, 0.32), "water_stone_moss", 3.0, Color.WHITE, true, LAYER_SOLID)

	_mats.add_textured_box(g, "MillFootbridgeDeck", Vector3(-24.0, -0.09, 60.2), Vector3(3.6, 0.18, 2.8), "harbor_wood_pier", 2.5, Color.WHITE, true, LAYER_WALKABLE)
	_mats.add_textured_box(g, "MillFootbridgeRailN", Vector3(-24.0, 0.48, 58.90), Vector3(4.4, 0.96, 0.18), "timber_beam_dark", 2.0, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
	_mats.add_textured_box(g, "MillFootbridgeRailS", Vector3(-24.0, 0.48, 61.50), Vector3(4.4, 0.96, 0.18), "timber_beam_dark", 2.0, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)

	# Wide South Waterfront Millrace Bridge (Z in [74.5, 79.5]) connecting South Boulevard smoothly across Millrace
	_mats.add_textured_box(g, "MillSouthBridgeDeck", Vector3(-24.0, -0.10, 77.0), Vector3(3.6, 0.20, 5.0), "harbor_wood_pier", 2.5, Color.WHITE, true, LAYER_WALKABLE)
	_mats.add_textured_box(g, "MillSouthBridgeRailN", Vector3(-24.0, 0.48, 74.60), Vector3(4.4, 0.96, 0.18), "timber_beam_dark", 2.0, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
	_mats.add_textured_box(g, "MillSouthBridgeRailS", Vector3(-24.0, 0.48, 79.40), Vector3(4.4, 0.96, 0.18), "timber_beam_dark", 2.0, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)

	for seg_z in [[61.6, 74.5], [79.5, 81.9]]:
		var z0 := float((seg_z as Array)[0])
		var z1 := float((seg_z as Array)[1])
		var cz := (z0 + z1) * 0.5
		var zl := z1 - z0
		_mats.add_textured_box(g, "MillraceRailW_%.1f" % z0, Vector3(-25.9, 0.48, cz), Vector3(0.24, 0.96, zl), "timber_beam_dark", 2.5, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
		_mats.add_textured_box(g, "MillraceRailE_%.1f" % z0, Vector3(-22.1, 0.48, cz), Vector3(0.24, 0.96, zl), "timber_beam_dark", 2.5, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)

	# Perimeter Safety Guardrails along Central Quay Edges (open at all 5 piers + West Arch Bridge + East Footbridge!)
	_add_guardrail_run(g, "QuayGuard_W_N", Vector3(-36.85, 0.0, 56.5), Vector3(-36.85, 0.0, 62.8), "water_stone_moss", 1.05, false)
	_add_guardrail_run(g, "QuayGuard_W_S", Vector3(-36.85, 0.0, 69.2), Vector3(-36.85, 0.0, 81.8), "water_stone_moss", 1.05, false)
	_add_guardrail_run(g, "QuayGuard_E_ChannelS", Vector3(32.35, 0.0, 76.2), Vector3(32.35, 0.0, 81.8), "timber_beam_dark", 0.96, false)

	var quay_south_segs := [
		[-36.8, -26.0], [-22.0, -18.0], [-14.0, -6.2], [-1.8, 5.8], [10.2, 17.9], [22.1, 27.1], [30.9, 32.4]
	]
	for si in range(quay_south_segs.size()):
		var seg := quay_south_segs[si] as Array
		_add_guardrail_run(g, "QuaySouthRail_%d" % si, Vector3(float(seg[0]), 0.0, 81.75), Vector3(float(seg[1]), 0.0, 81.75), "timber_beam_dark", 0.92, true)

	# Spacious Boulevard Cargo Plazas, Benches & Harbor Lanterns
	for bx in [-11.5, -1.0, 11.5, 24.5]:
		_add_bench(g, "BoulevardBench_%.0f" % bx, Vector3(bx, 0.0, 79.4), 0.0)
	for cpos in [Vector3(-19.5, 0.0, 78.8), Vector3(14.5, 0.0, 78.6)]:
		_mats.add_textured_box(g, "BoulevardCrate_%.0f" % cpos.x, cpos + Vector3(0.0, 0.42, 0.0), Vector3(0.88, 0.84, 0.88), "market_fruit_crates", 1.8, Color.WHITE, true, LAYER_SOLID)
		_record_audit("boulevard_crate_%.0f" % cpos.x, "prop", cpos, Vector3(0.88, 0.84, 0.88), 0.0, g)

	var harbor_lamps := [
		Vector3(-29.2, 0.0, 57.6), Vector3(-28.5, 0.0, 79.8),
		Vector3(-18.2, 0.0, 79.8), Vector3(-6.4, 0.0, 79.8),
		Vector3(5.6, 0.0, 79.8), Vector3(17.6, 0.0, 79.8),
		Vector3(26.8, 0.0, 79.8), Vector3(14.5, 0.0, 49.4),
	]
	for li in range(harbor_lamps.size()):
		_add_harbor_lantern(g, "HarborLamp_%d" % li, harbor_lamps[li], 1.25, 9.5, float(li) * 0.7)

	# Organic Sculpted Oaks + Alpine Conifers along Harbor Nooks (off walkways)
	_add_oak_tree(g, "HarborOak_Mid",  Vector3(-13.8, 0.0, 59.5), 2.7, 1.02, 65.0)
	_add_oak_tree(g, "HarborOak_East", Vector3( 31.2, 0.0, 51.0), 2.6, 0.98, -35.0)
	_add_pine_tree(g, "HarborPine_QuayNE",      Vector3( 30.5, 0.0, 48.0), 0.96,  35.0, false, Color(0.44, 0.68, 0.40))
	_add_pine_tree(g, "HarborPine_QuayCenterN", Vector3( -6.5, 0.0, 47.8), 0.90, -25.0, true,  Color(0.48, 0.72, 0.42))

	# Stepped stone seawall corner landings softening Quay SW/SE right-angle notches
	for cq in [
		["QuayCornerSW", Vector3(-36.0, -0.55, 83.0), Vector3(3.2, 0.70, 1.9)],
		["QuayCornerSE", Vector3( 32.1, -0.55, 83.0), Vector3(2.2, 0.70, 1.9)],
	]:
		var cqa := cq as Array
		_mats.add_textured_box(g, str(cqa[0]), cqa[1] as Vector3, cqa[2] as Vector3, "water_stone_moss", 2.5, Color.WHITE, false, LAYER_SOLID)

	# Sculpted River Boulders
	_add_river_boulder(g, "HarborBoulder_MillOut",   Vector3(-28.0, -1.65, 84.0), Vector3(0.78, 0.72, 0.78), -32.0, false, 0.15)
	_add_river_boulder(g, "HarborBoulder_ShoreE",    Vector3( 12.8, -1.68, 83.8), Vector3(0.76, 0.68, 0.76),  52.0, false, 0.15)
	_add_river_boulder(g, "HarborBoulder_ChannelN",  Vector3( 39.2, -1.55, 68.5), Vector3(0.75, 0.75, 0.75),  18.0, false, 0.15)


func _build_cargo_piers_and_sailboats() -> void:
	var g := _make_group("Tier0_PiersAndSailboats")

	# 5 Cargo Piers (including 2 extra long timber piers jutting south to Z=98.0!)
	var pier_specs := [
		{"name": "Pier_West",     "x": -16.0, "w": 4.0, "z_end": 94.0},
		{"name": "Pier_WestLong", "x":  -4.0, "w": 4.4, "z_end": 98.0},
		{"name": "Pier_Center",   "x":   8.0, "w": 4.4, "z_end": 95.0},
		{"name": "Pier_EastLong", "x":  20.0, "w": 4.2, "z_end": 98.0},
		{"name": "Pier_East",     "x":  29.0, "w": 3.8, "z_end": 92.5},
	]
	for ps in pier_specs:
		var pname := str(ps["name"])
		var px := float(ps["x"])
		var pw := float(ps["w"])
		var z_start := 82.0
		var z_end := float(ps["z_end"])
		var plen := z_end - z_start
		var cz := (z_start + z_end) * 0.5

		_mats.add_textured_box(g, pname + "_Deck", Vector3(px, -0.14, cz), Vector3(pw, 0.28, plen), "harbor_wood_pier", 3.0, Color.WHITE, true, LAYER_WALKABLE)
		_mats.add_textured_box(g, pname + "_TrimL", Vector3(px - pw * 0.46, -0.10, cz), Vector3(0.22, 0.34, plen), "timber_beam_dark", 2.5, Color.WHITE, false, LAYER_SOLID)
		_mats.add_textured_box(g, pname + "_TrimR", Vector3(px + pw * 0.46, -0.10, cz), Vector3(0.22, 0.34, plen), "timber_beam_dark", 2.5, Color.WHITE, false, LAYER_SOLID)
		# Soften rigid 90-degree rectangular wooden pier notches with stepped stone quay aprons & 45-deg angled timber jetties
		_mats.add_textured_box(g, pname + "_StoneApron1", Vector3(px, -0.45, z_start + 0.85), Vector3(pw + 1.85, 0.56, 1.75), "water_stone_moss", 2.6, Color.WHITE, false, LAYER_SOLID)
		_mats.add_textured_box(g, pname + "_StoneApron2", Vector3(px, -0.92, z_start + 1.25), Vector3(pw + 2.65, 0.68, 2.50), "stone_foundation", 2.8, Color(0.88, 0.86, 0.84), false, LAYER_SOLID)
		for sgn_j: float in [-1.0, 1.0]:
			_mats.add_rotated_textured_box(g, "%s_AngleJetty_%.0f" % [pname, sgn_j], Vector3(px + sgn_j * (pw * 0.5 + 0.52), -0.18, z_start + 0.95), Vector3(1.65, 0.24, 1.35), sgn_j * 45.0, "harbor_wood_pier", 2.0, Color(0.95, 0.92, 0.88), false, LAYER_SOLID)
			_mats.add_cylinder_pillar(g, "%s_FenderPile_%.0f" % [pname, sgn_j], Vector3(px + sgn_j * (pw * 0.5 + 0.72), -2.85, z_start + 1.55), 0.22, 3.15, "timber_beam_dark", 8, 1.8, Color.WHITE, false, LAYER_SOLID)

		var n_piles := 5 if z_end >= 96.0 else 4
		for pi in range(n_piles):
			var pz := lerpf(z_start + 1.4, z_end - 0.6, float(pi) / float(n_piles - 1))
			_mats.add_cylinder_pillar(g, "%s_PileL_%d" % [pname, pi], Vector3(px - pw * 0.44, -2.90, pz), 0.18, 3.25, "timber_beam_dark", 8, 2.0, Color.WHITE, false, LAYER_SOLID)
			_mats.add_cylinder_pillar(g, "%s_PileR_%d" % [pname, pi], Vector3(px + pw * 0.44, -2.90, pz), 0.18, 3.25, "timber_beam_dark", 8, 2.0, Color.WHITE, false, LAYER_SOLID)

		_mats.add_world_collider_box(g, pname + "_GuardL", Vector3(px - pw * 0.50, 0.85, cz), Vector3(0.24, 1.7, plen), 0.0, LAYER_SOLID | LAYER_GUARDRAIL)
		_mats.add_world_collider_box(g, pname + "_GuardR", Vector3(px + pw * 0.50, 0.85, cz), Vector3(0.24, 1.7, plen), 0.0, LAYER_SOLID | LAYER_GUARDRAIL)
		_mats.add_world_collider_box(g, pname + "_GuardTip", Vector3(px, 0.85, z_end), Vector3(pw, 1.7, 0.28), 0.0, LAYER_SOLID | LAYER_GUARDRAIL)

		R27Props3D.add_3d_fish_barrel(g, _mats, pname + "_FishBarrel3D", Vector3(px - pw * 0.25, 0.0, z_start + 3.2), 1.0, 15.0, true)
		R27Props3D.add_3d_anchor_rope(g, _mats, pname + "_AnchorRope3D", Vector3(px + pw * 0.26, 0.0, z_end - 2.0), 1.0, -20.0)
		_mats.add_textured_box(g, pname + "_Crate", Vector3(px - pw * 0.24, 0.34, z_end - 3.8), Vector3(0.75, 0.68, 0.75), "market_fruit_crates", 1.8, Color.WHITE, true, LAYER_SOLID)
		_record_audit(pname + "_crate", "prop", Vector3(px - pw * 0.24, 0.0, z_end - 3.8), Vector3(0.75, 0.68, 0.75), 0.0, g)

	# Harbor Cargo Crane Hoist on South Waterfront near Pier_WestLong
	var crane_pos := Vector3(-8.5, 0.0, 79.8)
	_mats.add_textured_box(g, "HarborCranePlinth", crane_pos + Vector3(0.0, 0.25, 0.0), Vector3(1.1, 0.50, 1.1), "stone_foundation", 2.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "HarborCraneMast", crane_pos + Vector3(0.0, 0.50, 0.0), 0.22, 4.2, "timber_beam_dark", 8, 2.0, Color.WHITE, true, LAYER_SOLID)
	var boom := _mats.add_rotated_textured_box(g, "HarborCraneBoom", crane_pos + Vector3(0.0, 4.35, 1.30), Vector3(0.24, 0.26, 3.6), 0.0, "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)
	boom.rotation_degrees.x = -18.0
	R27Props3D.add_3d_crane_hoist(g, _mats, "HarborCraneHoist3D", crane_pos + Vector3(0.0, 2.40, 2.6), 2.35)
	_record_audit("prop_harbor_crane", "prop", crane_pos, Vector3(1.2, 4.8, 1.2), 0.0, g)

	# 4 Moored Pixel Wooden Sailboats bobbing beside the expanded South piers
	var boat_specs := [
		{"name": "Sailboat_West",     "pos": Vector3(-21.2, WATER_Y + 0.22, 91.5), "yaw":  14.0, "phase": 0.0, "scale": 1.00},
		{"name": "Sailboat_CenterW",  "pos": Vector3( -9.8, WATER_Y + 0.22, 94.8), "yaw": -16.0, "phase": 1.9, "scale": 1.08},
		{"name": "Sailboat_CenterE",  "pos": Vector3( 13.8, WATER_Y + 0.22, 93.2), "yaw":  12.0, "phase": 3.6, "scale": 1.02},
		{"name": "Sailboat_East",     "pos": Vector3( 24.8, WATER_Y + 0.22, 91.0), "yaw": -10.0, "phase": 5.1, "scale": 0.96},
	]
	for bs in boat_specs:
		var bnode := _build_pixel_sailboat(g, str(bs["name"]), bs["pos"] as Vector3, float(bs["yaw"]), float(bs["scale"]), false)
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


func _add_curved_sail(parent: Node3D, sname: String, z_pos: float, y_top: float, y_bot: float, hw_top: float, hw_bot: float, belly_depth: float) -> void:
	var st_sail := SurfaceTool.new()
	st_sail.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 3
	var cols := 3
	var sail_pt := func(ci: int, ri: int) -> Vector3:
		var u := float(ci) / float(cols)
		var v := float(ri) / float(rows)
		var half_w := lerpf(hw_top, hw_bot, v)
		var sx := lerpf(-half_w, half_w, u)
		var sy := lerpf(y_top, y_bot, v)
		var belly := belly_depth * sin(u * PI) * sin(v * PI) + 0.12 * sin(v * PI)
		return Vector3(sx, sy, z_pos + belly)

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
	sail_mi.name = sname
	sail_mi.mesh = sail_m
	sail_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sail_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(sail_mi)
	_mats.mark_no_batch(sail_mi)


func _build_pixel_sailboat(parent: Node3D, bname: String, pos: Vector3, yaw_deg: float, sc: float, twin_masted: bool = false) -> Node3D:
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
		for sgn: float in [-1.0, 1.0]:
			var pa := Vector3(sgn * float(a_st[1]), float(a_st[2]) + 0.14, float(a_st[0]))
			var pb := Vector3(sgn * float(b_st[1]), float(b_st[2]) + 0.14, float(b_st[0]))
			_add_rigging_line(b, "Gunwale_%d_%.0f" % [si, sgn], pa, pb, 0.18)
	_add_rigging_line(b, "KeelSpine", Vector3(0.0, -0.48, -3.6), Vector3(0.0, -0.42, 3.2), 0.22)
	_add_rigging_line(b, "CutwaterStem", Vector3(0.0, -0.38, 3.2), Vector3(0.0, 1.28, 5.15), 0.20)
	_add_rigging_line(b, "BowspritSpar", Vector3(0.0, 1.12, 4.15), Vector3(0.0, 1.66, 6.20), 0.14)
	_mats.add_textured_box(b, "SternCabin", Vector3(0.0, 1.24, -2.75), Vector3(2.05, 0.68, 1.75), "wood_oak_furniture", 2.0, Color.WHITE, false, LAYER_SOLID, false)
	_mats.add_textured_box(b, "SternRudder", Vector3(0.0, 0.25, -3.82), Vector3(0.14, 1.20, 0.55), "timber_beam_dark", 1.5, Color.WHITE, false, LAYER_SOLID, false)

	var main_z := -0.35 if twin_masted else 0.35
	var main_h := 8.20 if twin_masted else 6.65
	_mats.add_cylinder_pillar(b, "MainMast", Vector3(0.0, 0.72, main_z), 0.15, main_h, "timber_beam_dark", 8, 2.5, Color.WHITE, false, LAYER_SOLID, false)
	_mats.add_textured_box(b, "UpperYard", Vector3(0.0, main_h - 0.40, main_z + 0.17), Vector3(4.55, 0.15, 0.15), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID, false)
	_mats.add_textured_box(b, "LowerBoom", Vector3(0.0, 2.30, main_z + 0.17), Vector3(4.00, 0.13, 0.13), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID, false)
	_add_curved_sail(b, "CurvedConcaveSail", main_z + 0.21, main_h - 0.45, 2.36, 2.15, 1.88, 0.84)

	if twin_masted:
		_mats.add_cylinder_pillar(b, "ForeMast", Vector3(0.0, 0.72, 2.35), 0.12, 6.40, "timber_beam_dark", 8, 2.5, Color.WHITE, false, LAYER_SOLID, false)
		_mats.add_textured_box(b, "ForeYard", Vector3(0.0, 6.50, 2.50), Vector3(3.30, 0.13, 0.13), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID, false)
		_mats.add_textured_box(b, "ForeBoom", Vector3(0.0, 2.50, 2.50), Vector3(2.90, 0.11, 0.11), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID, false)
		_add_curved_sail(b, "ForeCurvedSail", 2.54, 6.45, 2.56, 1.55, 1.35, 0.62)
		_add_rigging_line(b, "ForeMastStay", Vector3(0.0, 6.95, 2.35), Vector3(0.0, 1.62, 6.08), 0.045)
		_add_rigging_line(b, "TopStay", Vector3(0.0, main_h + 0.35, main_z), Vector3(0.0, 6.95, 2.35), 0.045)
		R27Props3D.add_3d_pennant_banner(b, _mats, "ForePennant3D", Vector3(0.0, 7.12, 2.35), 0.62, 0.90, 18.0, "teal_festival", false)
	else:
		_add_rigging_line(b, "Forestay", Vector3(0.0, 6.90, main_z), Vector3(0.0, 1.62, 6.08), 0.045)

	_add_rigging_line(b, "Backstay", Vector3(0.0, main_h + 0.25, main_z), Vector3(0.0, 1.56, -3.55), 0.045)
	_add_rigging_line(b, "ShroudL", Vector3(0.0, main_h - 0.15, main_z), Vector3(-1.42, 0.94, main_z - 0.3), 0.042)
	_add_rigging_line(b, "ShroudR", Vector3(0.0, main_h - 0.15, main_z), Vector3( 1.42, 0.94, main_z - 0.3), 0.042)
	_add_rigging_line(b, "YardLiftL", Vector3(0.0, main_h + 0.45, main_z), Vector3(-1.95, main_h - 0.38, main_z + 0.17), 0.04)
	_add_rigging_line(b, "YardLiftR", Vector3(0.0, main_h + 0.45, main_z), Vector3( 1.95, main_h - 0.38, main_z + 0.17), 0.04)

	R27Props3D.add_3d_pennant_banner(b, _mats, "MastPennant3D", Vector3(0.0, main_h + 0.55, main_z), 0.72, 1.05, 18.0, "crimson_gold", false)
	R27Props3D.add_3d_fish_barrel(b, _mats, "CargoFish3D", Vector3(-0.48, 0.76, -0.85), 0.90, 15.0, false)
	_mats.add_cylinder_pillar(b, "BowLanternPost", Vector3(0.0, 1.05, 4.10), 0.055, 0.96, "timber_beam_dark", 6, 1.5, Color.WHITE, false, LAYER_SOLID, false)
	R27Props3D.add_3d_lantern(b, _mats, "BowLantern3D", Vector3(0.0, 1.45, 4.10), 0.42, 0.52, 1.4, false)
	_mats.consolidate_rigid_group(b)
	return b


func _build_grand_3masted_galleon(parent: Node3D, gname: String, pos: Vector3, yaw_deg: float) -> Node3D:
	# Grand ~25.5m 3-masted ocean trading galleon (sculpted oak hull, raised forecastle & stern poop-deck, 5 billowed sails, consolidated draw calls)
	var b := Node3D.new()
	b.name = gname
	b.position = pos
	b.rotation_degrees.y = yaw_deg
	parent.add_child(b)
	_mats.mark_no_batch(b)

	var stations := [
		[-10.8, 2.25, 2.55, 0.72, -0.75],
		[ -6.8, 3.05, 1.95, 0.14, -1.05],
		[ -1.5, 3.35, 1.75, -0.08, -1.12],
		[  4.2, 3.10, 1.82, 0.04, -1.08],
		[  8.6, 2.05, 2.10, 0.34, -0.82],
		[ 11.8, 0.80, 2.50, 0.92, -0.25],
		[ 13.6, 0.10, 2.85, 1.75,  0.40],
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
			Vector3(-hw * 0.76, yb, z),
			Vector3(0.0, yk, z),
			Vector3(hw * 0.76, yb, z),
			Vector3(hw, yd, z),
		]

	for si in range(stations.size() - 1):
		var a := ring_pts.call(stations[si] as Array) as Array[Vector3]
		var c := ring_pts.call(stations[si + 1] as Array) as Array[Vector3]
		var za := float((stations[si] as Array)[0])
		var zc := float((stations[si + 1] as Array)[0])
		var u0 := (za + 10.8) / 4.2
		var u1 := (zc + 10.8) / 4.2
		for j in range(4):
			var v0 := float(j) * 0.45
			var v1 := float(j + 1) * 0.45
			var mid := (a[j] + a[j + 1] + c[j] + c[j + 1]) * 0.25
			var out_dir := Vector3(mid.x, -0.55 if (j == 1 or j == 2) else 0.08, 0.18 if si >= 4 else 0.0)
			if out_dir.length_squared() < 0.01:
				out_dir = Vector3.DOWN
			_emit_oriented_quad(st_hull, a[j], a[j + 1], c[j + 1], c[j], out_dir, Vector2(u0, v0), Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0))

		var d_a_l := Vector3(-float((stations[si] as Array)[1]) * 0.94, float((stations[si] as Array)[2]) - 0.08, za)
		var d_a_r := Vector3( float((stations[si] as Array)[1]) * 0.94, d_a_l.y, za)
		var d_c_l := Vector3(-float((stations[si + 1] as Array)[1]) * 0.94, float((stations[si + 1] as Array)[2]) - 0.08, zc)
		var d_c_r := Vector3( float((stations[si + 1] as Array)[1]) * 0.94, d_c_l.y, zc)
		_emit_oriented_quad(st_deck, d_a_l, d_a_r, d_c_r, d_c_l, Vector3.UP, Vector2(0.0, u0), Vector2(1.0, u0), Vector2(1.0, u1), Vector2(0.0, u1))

	var s0 := ring_pts.call(stations[0] as Array) as Array[Vector3]
	_emit_oriented_quad(st_hull, s0[0], s0[1], s0[3], s0[4], Vector3.FORWARD, Vector2(0, 0), Vector2(0, 0.6), Vector2(1.0, 0.6), Vector2(1.0, 0))
	_emit_oriented_quad(st_hull, s0[1], s0[2], s0[3], s0[1], Vector3.FORWARD, Vector2(0, 0.6), Vector2(0.5, 1.0), Vector2(1.0, 0.6), Vector2(0, 0.6))

	st_hull.generate_tangents()
	var hull_m := st_hull.commit()
	if hull_m != null and hull_m.get_surface_count() > 0:
		hull_m.surface_set_material(0, _mats.get_world_mat("harbor_wood_pier", Vector2.ONE, Color(0.88, 0.80, 0.72), false, false))
	var hull_mi := MeshInstance3D.new()
	hull_mi.name = "GalleonHull"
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
	deck_mi.name = "GalleonMainDeck"
	deck_mi.mesh = deck_m
	deck_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	deck_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	b.add_child(deck_mi)
	_mats.mark_no_batch(deck_mi)

	# Raised Forecastle & 2-Tier Stern Poop-Deck Castle + Gunwales
	for si in range(stations.size() - 1):
		var a_st := stations[si] as Array
		var b_st := stations[si + 1] as Array
		for sgn: float in [-1.0, 1.0]:
			_add_rigging_line(b, "GalGunwale_%d_%.0f" % [si, sgn], Vector3(sgn * float(a_st[1]), float(a_st[2]) + 0.24, float(a_st[0])), Vector3(sgn * float(b_st[1]), float(b_st[2]) + 0.24, float(b_st[0])), 0.26)
	_add_rigging_line(b, "GalKeel", Vector3(0.0, -1.15, -10.5), Vector3(0.0, -1.05, 8.6), 0.34)
	_add_rigging_line(b, "GalStem", Vector3(0.0, -0.95, 8.6), Vector3(0.0, 2.85, 13.6), 0.32)
	_add_rigging_line(b, "GalBowsprit", Vector3(0.0, 2.60, 10.6), Vector3(0.0, 4.10, 17.4), 0.22)

	_mats.add_textured_box(b, "GalForecastle", Vector3(0.0, 2.65, 8.2), Vector3(3.6, 1.15, 3.8), "wood_oak_furniture", 2.5, Color.WHITE, false, LAYER_SOLID, false)
	_mats.add_textured_box(b, "GalSternPoop1", Vector3(0.0, 2.85, -8.0), Vector3(4.5, 1.55, 5.2), "wood_oak_furniture", 2.8, Color.WHITE, false, LAYER_SOLID, false)
	_mats.add_textured_box(b, "GalSternPoop2", Vector3(0.0, 4.00, -9.2), Vector3(4.0, 1.10, 3.0), "plaster_warm_ochre", 2.5, Color(0.95, 0.90, 0.82), false, LAYER_SOLID, false)
	_mats.add_panel_box(b, "GalSternGallery", Vector3(0.0, 3.35, -10.72), Vector3(3.2, 1.35, 0.16), "window_warm_leaded", 3.2, 1.35, Color(1.16, 1.04, 0.86), 0.42, false, LAYER_SOLID, false)
	_mats.add_textured_box(b, "GalRudder", Vector3(0.0, 0.25, -11.0), Vector3(0.22, 2.4, 1.10), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID, false)

	# 3 Masts: Mizzen (-6.4m), Main (-0.4m), Fore (+6.0m) + Yards + 5 Curved Cream Sails
	var mast_specs := [
		{"name": "Mizzen", "z": -6.4, "y0": 3.55, "h": 11.4, "yw": 6.4,  "sh_t": 14.0, "sh_b": 6.8, "hw_t": 3.0, "hw_b": 2.6, "belly": 1.05, "upper": false},
		{"name": "Main",   "z": -0.4, "y0": 1.70, "h": 16.8, "yw": 9.6,  "sh_t": 17.6, "sh_b": 5.0, "hw_t": 4.4, "hw_b": 4.0, "belly": 1.45, "upper": true},
		{"name": "Fore",   "z":  6.0, "y0": 1.85, "h": 14.4, "yw": 8.0,  "sh_t": 15.6, "sh_b": 4.8, "hw_t": 3.7, "hw_b": 3.3, "belly": 1.25, "upper": true},
	]
	for ms in mast_specs:
		var mname := str(ms["name"])
		var mz := float(ms["z"])
		var y0 := float(ms["y0"])
		var mh := float(ms["h"])
		var yw := float(ms["yw"])
		_mats.add_cylinder_pillar(b, mname + "_Mast", Vector3(0.0, y0, mz), 0.24, mh, "timber_beam_dark", 8, 3.0, Color.WHITE, false, LAYER_SOLID, false)
		_mats.add_textured_box(b, mname + "_CrowsNest", Vector3(0.0, y0 + mh * 0.72, mz), Vector3(1.15, 0.36, 1.15), "wood_oak_furniture", 1.8, Color.WHITE, false, LAYER_SOLID, false)
		if bool(ms["upper"]):
			var mid_y := lerpf(float(ms["sh_b"]), float(ms["sh_t"]), 0.56)
			_mats.add_textured_box(b, mname + "_LowYard", Vector3(0.0, mid_y, mz + 0.26), Vector3(yw, 0.22, 0.22), "timber_beam_dark", 2.5, Color.WHITE, false, LAYER_SOLID, false)
			_mats.add_textured_box(b, mname + "_BotYard", Vector3(0.0, float(ms["sh_b"]) - 0.1, mz + 0.26), Vector3(yw * 0.88, 0.18, 0.18), "timber_beam_dark", 2.5, Color.WHITE, false, LAYER_SOLID, false)
			_mats.add_textured_box(b, mname + "_TopYard", Vector3(0.0, float(ms["sh_t"]), mz + 0.26), Vector3(yw * 0.74, 0.18, 0.18), "timber_beam_dark", 2.5, Color.WHITE, false, LAYER_SOLID, false)
			_add_curved_sail(b, mname + "_LowerSail", mz + 0.32, mid_y - 0.1, float(ms["sh_b"]), float(ms["hw_t"]), float(ms["hw_b"]), float(ms["belly"]))
			_add_curved_sail(b, mname + "_TopSail", mz + 0.32, float(ms["sh_t"]) - 0.1, mid_y + 0.45, float(ms["hw_t"]) * 0.72, float(ms["hw_t"]) * 0.92, float(ms["belly"]) * 0.72)
		else:
			_mats.add_textured_box(b, mname + "_Yard", Vector3(0.0, float(ms["sh_t"]), mz + 0.22), Vector3(yw, 0.18, 0.18), "timber_beam_dark", 2.5, Color.WHITE, false, LAYER_SOLID, false)
			_add_curved_sail(b, mname + "_Sail", mz + 0.28, float(ms["sh_t"]) - 0.1, float(ms["sh_b"]), float(ms["hw_t"]), float(ms["hw_b"]), float(ms["belly"]))
		for sgn_s: float in [-1.0, 1.0]:
			_add_rigging_line(b, "%s_Shroud_%.0f" % [mname, sgn_s], Vector3(0.0, y0 + mh * 0.85, mz), Vector3(sgn_s * 2.75, 2.05, mz - 0.6), 0.06)

	_add_rigging_line(b, "GalForestay", Vector3(0.0, 15.8, 6.0), Vector3(0.0, 4.05, 17.2), 0.075)
	_add_rigging_line(b, "GalMainTopStay", Vector3(0.0, 18.0, -0.4), Vector3(0.0, 15.8, 6.0), 0.07)
	_add_rigging_line(b, "GalMizzenStay", Vector3(0.0, 14.5, -6.4), Vector3(0.0, 17.6, -0.4), 0.065)
	_add_rigging_line(b, "GalBackstay", Vector3(0.0, 14.5, -6.4), Vector3(0.0, 4.55, -10.6), 0.065)

	R27Props3D.add_3d_pennant_banner(b, _mats, "GalMainPennant3D", Vector3(0.0, 18.6, -0.4), 1.05, 1.85, 18.0, "crimson_gold", false)
	R27Props3D.add_3d_pennant_banner(b, _mats, "GalForePennant3D", Vector3(0.0, 16.4, 6.0), 0.85, 1.45, 18.0, "teal_festival", false)
	for sgn_l: float in [-1.45, 1.45]:
		R27Props3D.add_3d_lantern(b, _mats, "GalSternLantern_%.0f" % sgn_l, Vector3(sgn_l, 4.55, -10.85), 0.46, 0.56, 1.55, false)
	R27Props3D.add_3d_fish_barrel(b, _mats, "GalDeckBarrelA3D", Vector3(-1.35, 1.75, 2.2), 1.05, 10.0, false)
	R27Props3D.add_3d_anchor_rope(b, _mats, "GalDeckRope3D", Vector3(1.45, 2.65, 8.6), 1.05, -20.0)
	_mats.consolidate_rigid_group(b)
	return b


func _build_south_harbor_galleons_and_crescent() -> void:
	var g := _make_group("Tier0_SouthHarborBreakwaterAndGalleons")

	# Sweeping Stepped Stone Breakwater Crescent framing South Harbor Entrance (kept clear of 02 foreground center!)
	var crescent_arms := [
		["CrescentArm_SW1", Vector3(-31.5, -1.35, 103.5), Vector3(13.6, 2.90, 4.4), 24.0],
		["CrescentArm_SW2", Vector3(-43.2, -1.38, 109.5), Vector3(12.2, 2.90, 4.6), 10.0],
		["CrescentArm_SE1", Vector3( 49.5, -1.35, 108.5), Vector3(14.6, 2.90, 4.6), -20.0],
		["CrescentArm_SE2", Vector3( 62.6, -1.38, 113.5), Vector3(12.6, 2.90, 4.6),  -6.0],
	]
	for ca in crescent_arms:
		var arr := ca as Array
		var cname := str(arr[0])
		var cpos := arr[1] as Vector3
		var csz := arr[2] as Vector3
		var cyaw := float(arr[3])
		_mats.add_rotated_textured_box(g, cname + "_Base", cpos, csz, cyaw, "water_stone_moss", 3.5, Color.WHITE, true, LAYER_SOLID)
		_mats.add_rotated_textured_box(g, cname + "_Step", cpos + Vector3(0.0, 1.55, 0.0), Vector3(csz.x * 0.96, 0.34, csz.z * 0.72), cyaw, "curb_stone", 3.0, Color.WHITE, false, LAYER_SOLID)

	for bld_spec in [
		["CrescentArmor_SW", Vector3(-47.5, -1.25, 110.5), Vector3(1.25, 1.35, 1.15), 22.0, true],
		["CrescentArmor_SW2", Vector3(-25.8, -1.30, 101.0), Vector3(1.05, 1.15, 1.05), -35.0, false],
		["CrescentArmor_SE", Vector3( 69.2, -1.25, 114.2), Vector3(1.25, 1.35, 1.15), -18.0, true],
		["CrescentArmor_SE2", Vector3( 43.0, -1.30, 105.5), Vector3(1.05, 1.15, 1.05), 42.0, false],
	]:
		var ba := bld_spec as Array
		_add_river_boulder(g, str(ba[0]), ba[1] as Vector3, ba[2] as Vector3, float(ba[3]), bool(ba[4]), 0.25)

	_add_harbor_lantern(g, "CrescentBeacon_SW", Vector3(-27.0, 0.25, 101.8), 1.40, 10.0, 0.5)
	_add_harbor_lantern(g, "CrescentBeacon_SE", Vector3( 45.0, 0.25, 106.5), 1.40, 10.0, 1.9)

	# 2 Grand ~25.5m 3-Masted Ocean Trading Galleons moored proudly at South Harbor Outer Berths
	for gs in [
		{"name": "SouthHarborGalleon_West", "pos": Vector3(-35.5, WATER_Y + 0.32, 115.5), "yaw":  64.0, "phase": 0.4},
		{"name": "SouthHarborGalleon_East", "pos": Vector3( 38.1, WATER_Y + 0.32, 113.9), "yaw": -62.0, "phase": 2.6},
	]:
		var gnode := _build_grand_3masted_galleon(g, str(gs["name"]), gs["pos"] as Vector3, float(gs["yaw"]))
		_sailboats.append({
			"node": gnode,
			"base_pos": gs["pos"] as Vector3,
			"base_yaw": float(gs["yaw"]),
			"phase": float(gs["phase"]),
		})


func _build_waterwheel_mill() -> void:
	var g := _make_group("Tier0_WaterwheelMill")
	var mp := Vector3(-30.0, 0.0, 66.0)

	_mats.add_textured_box(g, "MillStoneBase", mp + Vector3(0.0, 1.80, 0.0), Vector3(8.0, 3.60, 9.2), "water_stone_moss", 4.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "MillUpperStory", mp + Vector3(0.0, 5.25, 0.0), Vector3(8.4, 3.30, 9.6), "plaster_warm_ochre", 4.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_sloped_roof(g, "MillRoof", mp + Vector3(0.0, 6.90, 0.0), 9.4, 10.6, 2.9, 0.0, "roof_terracotta", 2.2, Color.WHITE, false, false, "plaster_timber_cream")
	_mats.add_textured_box(g, "MillChimney", mp + Vector3(-2.6, 8.2, -2.5), Vector3(1.1, 3.6, 1.1), "hearth_brick_stone", 3.0, Color.WHITE, false, LAYER_SOLID)
	_mats.add_textured_box(g, "MillChimneyCap", mp + Vector3(-2.6, 10.05, -2.5), Vector3(1.35, 0.24, 1.35), "curb_stone", 2.0, Color.WHITE, false, LAYER_SOLID)

	R27Props3D.add_3d_roof_dormer(g, _mats, "MillEastDormer3D", mp + Vector3(1.90, 7.65, 1.20), 90.0, 1.05, "roof_terracotta", "plaster_warm_ochre")

	_mats.add_textured_box(g, "HarborClothesPost", Vector3(-19.6, 4.10, 60.2), Vector3(0.24, 8.20, 0.24), "timber_beam_dark", 2.5, Color.WHITE, true, LAYER_SOLID)
	R27Props3D.add_3d_clothesline(g, _mats, "HarborMillClothesline3D", mp + Vector3(3.2, 7.90, -3.5), Vector3(-19.6, 7.90, 60.2), 0.38, 2701, true)

	_mats.add_panel_box(g, "MillFrontDoor", mp + Vector3(4.02, 1.25, -2.0), Vector3(0.18, 2.5, 1.75), "door_oak_arched", 1.75, 2.5, Color.WHITE, 0.0, false, LAYER_SOLID)
	_mats.add_panel_box(g, "MillSouthWin", mp + Vector3(0.0, 5.25, 4.82), Vector3(2.1, 1.85, 0.18), "window_warm_leaded", 2.1, 1.85, Color(1.06, 1.0, 0.92), 0.25, false, LAYER_SOLID)
	_mats.add_panel_box(g, "MillEastWin", mp + Vector3(4.22, 5.25, 0.0), Vector3(0.18, 1.85, 2.1), "window_warm_leaded", 2.1, 1.85, Color(1.06, 1.0, 0.92), 0.25, false, LAYER_SOLID)
	R27Props3D.add_3d_flower_box(g, _mats, "MillFlowerBox3D", mp + Vector3(4.36, 4.18, 0.0), 1.45, 0.65, -90.0, true)

	_mats.add_textured_box(g, "MillFlourPallet", mp + Vector3(2.8, 0.08, -4.0), Vector3(1.6, 0.16, 1.2), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "MillFlourSackA", mp + Vector3(2.5, 0.50, -4.0), Vector3(0.62, 0.68, 0.56), "plaster_timber_cream", 1.8, Color(0.96, 0.90, 0.76), true, LAYER_SOLID)
	_mats.add_textured_box(g, "MillFlourSackB", mp + Vector3(3.15, 0.45, -3.9), Vector3(0.56, 0.58, 0.52), "plaster_warm_ochre", 1.8, Color(0.98, 0.92, 0.78), true, LAYER_SOLID)
	R27Props3D.add_3d_wheat_sheaf(g, _mats, "MillWheatA3D", mp + Vector3(3.95, 0.0, -3.6), 1.0, -45.0)
	R27Props3D.add_3d_wheat_sheaf(g, _mats, "MillWheatB3D", mp + Vector3(-2.0, 0.0, 5.0), 1.0, 10.0)
	_record_audit("bld_waterwheel_mill", "building", mp, Vector3(8.0, 9.8, 9.2), 0.0, g)

	var wp := Vector3(-24.2, 1.3, 66.0)
	var axle := _mats.add_cylinder_pillar(g, "MillAxle", Vector3(-26.1, 1.3, 66.0), 0.24, 2.7, "timber_beam_dark", 8, 2.0, Color.WHITE, false, LAYER_SOLID)
	axle.rotation_degrees.z = -90.0

	_waterwheel_pivot = Node3D.new()
	_waterwheel_pivot.name = "Waterwheel16BladeRotor"
	_waterwheel_pivot.position = wp
	g.add_child(_waterwheel_pivot)
	_mats.mark_no_batch(_waterwheel_pivot)

	_mats.add_cylinder_pillar(_waterwheel_pivot, "WheelHub", Vector3(-0.35, 0.0, 0.0), 0.52, 0.70, "wood_oak_furniture", 10, 2.0, Color.WHITE, false, LAYER_SOLID, false).rotation_degrees.z = -90.0

	var wheel_r := 3.20
	var inner_r := 2.55
	var n_blades := 16
	for bi in range(n_blades):
		var a := float(bi) * TAU / float(n_blades)
		var cy := cos(a)
		var cz := sin(a)
		var rim_p := Vector3(0.0, cy * inner_r, cz * inner_r)
		var rim_seg := _mats.add_textured_box(_waterwheel_pivot, "WheelRim_%d" % bi, rim_p, Vector3(0.88, 0.22, 1.08), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID, false)
		rim_seg.rotation.x = -a

		var blade_p := Vector3(0.0, cy * (wheel_r - 0.30), cz * (wheel_r - 0.30))
		var blade := _mats.add_textured_box(_waterwheel_pivot, "WheelBlade_%d" % bi, blade_p, Vector3(1.06, 0.72, 0.12), "harbor_wood_pier", 2.0, Color.WHITE, false, LAYER_SOLID, false)
		blade.rotation.x = -a + deg_to_rad(18.0)

		if bi % 2 == 0:
			var spoke_p := Vector3(0.0, cy * (inner_r * 0.5), cz * (inner_r * 0.5))
			var spoke := _mats.add_textured_box(_waterwheel_pivot, "WheelSpoke_%d" % bi, spoke_p, Vector3(0.16, inner_r, 0.18), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID, false)
			spoke.rotation.x = -a

	_mats.consolidate_rigid_group(_waterwheel_pivot)
	_add_mist_gpu_particles(g, "WaterwheelOutflowMistGPU", Vector3(-24.0, WATER_Y + 0.45, 68.0), Vector3(0.85, 0.35, 1.45), 22, 0.70, 1.35)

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
	_mats.add_textured_box(g, "HarborArcadeBackWall", Vector3(17.0, 2.1, 56.5), Vector3(14.8, 4.2, 0.50), "plaster_timber_cream", 5.2, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "HarborArcadeUpper", Vector3(17.0, 5.4, 57.1), Vector3(14.8, 2.4, 2.4), "plaster_sage_trim", 4.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_sloped_roof(g, "HarborArcadeRoof", Vector3(17.0, 6.6, 58.5), 15.6, 5.6, 1.85, 0.0, "roof_slate_blue", 2.2, Color.WHITE, true, false, "plaster_timber_cream")

	for px in [9.8, 14.6, 19.4, 24.2]:
		_mats.add_textured_box(g, "HarborArcPostBase_%.1f" % px, Vector3(px, 0.22, 60.8), Vector3(0.46, 0.44, 0.46), "stone_foundation", 2.0, Color.WHITE, true, LAYER_SOLID)
		_mats.add_cylinder_pillar(g, "HarborArcPost_%.1f" % px, Vector3(px, 0.44, 60.8), 0.16, 3.16, "timber_beam_dark", 8, 2.0, Color.WHITE, true, LAYER_SOLID)

	var stall_specs := [
		{"name": "FishStall",  "x": 12.2, "awning": "awning_blue_cream", "tex": "market_fruit_crates"},
		{"name": "TradeStall", "x": 17.0, "awning": "awning_teal_gold",  "tex": "wood_oak_furniture"},
		{"name": "RopeStall",  "x": 21.8, "awning": "awning_red_cream",  "tex": "wood_oak_furniture"},
	]
	for ss in stall_specs:
		var sname := str(ss["name"])
		var sx := float(ss["x"])
		_mats.add_textured_box(g, sname + "_Counter", Vector3(sx, 0.45, 59.2), Vector3(3.4, 0.90, 1.05), str(ss["tex"]), 2.2, Color.WHITE, true, LAYER_SOLID)
		_mats.add_textured_box(g, sname + "_BackShelf", Vector3(sx, 1.15, 57.05), Vector3(3.6, 2.30, 0.65), "wood_oak_furniture", 2.4, Color.WHITE, true, LAYER_SOLID)
		var awn := _mats.add_rotated_textured_box(g, sname + "_Awning", Vector3(sx, 3.08, 61.2), Vector3(4.5, 0.08, 1.85), 0.0, str(ss["awning"]), 2.0, Color.WHITE, false, LAYER_SOLID, true)
		awn.rotation_degrees.x = 22.0
		_record_audit("harbor_" + sname.to_lower(), "stall", Vector3(sx, 0.0, 59.2), Vector3(3.6, 3.1, 2.6), 0.0, g)

	R27Props3D.add_3d_fish_barrel(g, _mats, "HarborStallFishA3D", Vector3(11.0, 0.0, 61.1), 1.0, 0.0, true)
	R27Props3D.add_3d_fish_barrel(g, _mats, "HarborStallFishB3D", Vector3(13.2, 0.0, 61.2), 0.95, 20.0, true)
	R27Props3D.add_3d_food_feast(g, _mats, "HarborStallTradeFood3D", Vector3(17.0, 0.90, 59.2), 1.05, 0.0)
	R27Props3D.add_3d_anchor_rope(g, _mats, "HarborStallAnchor3D", Vector3(22.9, 0.0, 61.0), 1.0, -15.0)
	R27Props3D.add_3d_hanging_herbs(g, _mats, "HarborStallHerbs3D", Vector3(17.0, 2.35, 60.6), 1.15, 0.85, 0.0)
	_mats.add_textured_box(g, "HarborStallLanternCord", Vector3(17.0, 2.86, 61.5), Vector3(0.05, 0.24, 0.05), "timber_beam_dark", 1.5, Color.WHITE, false, LAYER_SOLID)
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

	# Mossy Limestone Basin rimming X in [32.4, 43.2], Z in [53.0, 67.6] (open south outflow at Z=68..82 under Footbridge!)
	_mats.add_textured_box(g, "PlungeRimWest", Vector3(32.5, -0.55, 61.4), Vector3(0.65, 2.55, 16.8), "water_stone_moss", 3.5, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
	_mats.add_textured_box(g, "PlungeRimEast", Vector3(43.2, -0.35, 59.8), Vector3(2.8,  4.90, 14.4), "cliff_rock_strata", 5.0, Color.WHITE, true, LAYER_SOLID)

	_add_water_quad(g, "WaterfallPlungeWater", pc + Vector3(1.5, 0.04, 1.0), Vector2(10.5, 15.5), true, Vector2(0.0, 1.0), 24.0, 0.16, 0.94)
	_add_water_quad(g, "PlungeOutflowChannelWater", Vector3(37.15, WATER_Y, 66.0), Vector2(9.7, 14.0), false, Vector2(0.0, 1.0), 20.0, 0.0, 0.94)

	# Viewing Pier Deck along West side of Plunge Pool (X in [28.0, 32.5], Z in [56.0, 68.0], Y=0.0)
	_mats.add_textured_box(g, "PlungeViewingDeck", Vector3(30.25, -0.10, 62.0), Vector3(4.5, 0.20, 12.0), "harbor_wood_pier", 3.0, Color.WHITE, true, LAYER_WALKABLE)
	_mats.add_textured_box(g, "PlungeViewRail", Vector3(32.35, 0.50, 62.0), Vector3(0.20, 1.00, 12.0), "timber_beam_dark", 2.5, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
	R27Props3D.add_3d_lantern(g, _mats, "PlungeLantern3D", Vector3(32.35, 1.00, 56.25), 0.44, 0.54, 1.35, true)

	_add_river_boulder(g, "PlungeBoulder_NW", Vector3(33.5, -1.35, 53.6), Vector3(0.85, 0.90, 0.80),  22.0, false, 0.25)
	_add_river_boulder(g, "PlungeBoulder_NE", Vector3(40.6, -1.15, 54.4), Vector3(1.10, 1.25, 1.05), -40.0, true,  0.30)
	_add_river_boulder(g, "PlungeBoulder_E",  Vector3(41.2, -1.25, 60.5), Vector3(1.05, 1.15, 1.10),  65.0, true,  0.25)
	_add_river_boulder(g, "PlungeBoulder_SE", Vector3(41.4, -1.35, 66.8), Vector3(0.95, 1.00, 0.90), -12.0, false, 0.20)
	_add_river_boulder(g, "PlungeBoulder_SW", Vector3(33.4, -1.45, 67.2), Vector3(0.85, 0.85, 0.85),  48.0, false, 0.20)

	_add_pine_tree(g, "HarborPine_WaterfallE_A", Vector3(43.2, 2.10, 56.2), 1.12, -18.0, false, Color(0.42, 0.65, 0.38))
	_add_pine_tree(g, "HarborPine_WaterfallE_B", Vector3(43.2, 2.10, 63.2), 1.04,  34.0, true,  Color(0.45, 0.68, 0.40))

	_add_mist_gpu_particles(g, "PlungePoolMistGPU", Vector3(36.4, WATER_Y + 0.42, 55.8), Vector3(2.8, 0.35, 1.8), 44, 0.72, 2.25)


func _build_west_switchback_stairway() -> void:
	var g := _make_group("Tier0_WestSwitchbackStairway")
	var f1_p0 := Vector3(-22.2, 0.0, 54.6)
	var f1_p1 := Vector3(-31.8, 5.985, 54.6)
	_mats.add_stair_flight(g, "WestSwitchFlight1", f1_p0, f1_p1, 4.2, 20, "plaza_flagstone", "stone_foundation", 4.0, true)

	_mats.add_textured_box(g, "WestMidLandingDeckW", Vector3(-33.9, 1.48, 51.6), Vector3(4.2, 8.52, 10.4), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	var mid_pave_w := _mats.add_textured_box(g, "WestMidLandingPaveW", Vector3(-33.9, 5.88, 51.6), Vector3(4.2, 0.24, 10.4), "plaza_flagstone", 3.5, Color(1.04, 1.02, 0.98), true, LAYER_WALKABLE)
	_mats.set_node_cast_shadow(mid_pave_w, false)

	_mats.add_textured_box(g, "WestMidLandingDeckE", Vector3(-30.9, 2.36, 48.6), Vector3(1.8, 6.76, 4.4), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	var mid_pave_e := _mats.add_textured_box(g, "WestMidLandingPaveE", Vector3(-30.9, 5.88, 48.6), Vector3(1.8, 0.24, 4.4), "plaza_flagstone", 3.5, Color(1.04, 1.02, 0.98), true, LAYER_WALKABLE)
	_mats.set_node_cast_shadow(mid_pave_e, false)

	var f2_p0 := Vector3(-30.0, 6.0, 48.6)
	var f2_p1 := Vector3(-20.4, 11.985, 48.6)
	_mats.add_stair_flight(g, "WestSwitchFlight2", f2_p0, f2_p1, 4.2, 20, "plaza_flagstone", "stone_foundation", 4.0, true)

	_mats.add_textured_box(g, "WestArrivalBalconyDeck", Vector3(-18.0, 11.65, 48.5), Vector3(4.8, 0.70, 5.0), "wood_deck_bridge", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_mats.add_textured_box(g, "WestArrivalBalconyPier", Vector3(-18.0, 5.65, 48.5), Vector3(4.4, 11.3, 4.4), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_add_balustrade_seg(g, "WestArrivalBal_E", Vector3(-15.75, 12.0, 46.0), Vector3(-15.75, 12.0, 50.85), 1.05)
	_add_balustrade_seg(g, "WestArrivalBal_S", Vector3(-20.4, 12.0, 50.85), Vector3(-15.75, 12.0, 50.85), 1.05)

	_add_angled_stair_cheek(g, "WestFlight1_RailS", f1_p0, Vector3(-31.8, 6.0, 54.6), -2.25, 0.95)
	_add_angled_stair_cheek(g, "WestFlight1_RailN", f1_p0, Vector3(-31.8, 6.0, 54.6),  2.25, 0.95)
	_add_angled_stair_cheek(g, "WestFlight2_RailN", f2_p0, Vector3(-20.4, 12.0, 48.6), -2.25, 0.95)
	_add_angled_stair_cheek(g, "WestFlight2_RailS", f2_p0, Vector3(-20.4, 12.0, 48.6),  2.25, 0.95)

	_mats.add_textured_box(g, "WestMidParapetW", Vector3(-35.85, 6.525, 51.6), Vector3(0.30, 1.05, 10.4), "stone_foundation", 3.0, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
	_mats.add_textured_box(g, "WestMidParapetN", Vector3(-33.0, 6.525, 46.55), Vector3(6.0, 1.05, 0.30), "stone_foundation", 3.0, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
	_mats.add_textured_box(g, "WestMidParapetS", Vector3(-33.9, 6.525, 56.65), Vector3(4.2, 1.05, 0.30), "stone_foundation", 3.0, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
	_mats.add_textured_box(g, "WestMidParapetInnerE", Vector3(-31.65, 6.525, 51.525), Vector3(0.30, 1.05, 1.65), "stone_foundation", 3.0, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
	_mats.add_textured_box(g, "WestMidParapetInnerS", Vector3(-30.9, 6.525, 50.65), Vector3(1.8, 1.05, 0.30), "stone_foundation", 3.0, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)

	_add_harbor_lantern(g, "WestMidStairLamp", Vector3(-35.2, 6.0, 51.6), 1.35, 9.0, 2.2)
	R27Props3D.add_3d_flower_box(g, _mats, "WestMidFlowers3D", Vector3(-35.3, 6.0, 53.8), 1.35, 0.60, 90.0, true)
	_add_harbor_lantern(g, "WestBotStairLamp", Vector3(-21.2, 0.0, 57.3), 1.30, 8.5, 0.4)


func _build_west_wheat_farmstead() -> void:
	var g := _make_group("Tier0_WestWheatFarmstead")

	# 1. Millrace Stone Arch Bridge (X in [-43.0, -37.0], Z in [63.0, 69.0], Y=0.0, 6.0m clear width)
	_mats.add_textured_box(g, "MillraceBridgeDeck", Vector3(-40.0, -0.18, 66.0), Vector3(6.0, 0.36, 6.0), "cobble_street", 3.5, Color.WHITE, true, LAYER_WALKABLE)
	for sgn_z: float in [-1.0, 1.0]:
		var rz := 66.0 + sgn_z * 2.86
		_mats.add_textured_box(g, "MillraceBridgeParapet_%.0f" % sgn_z, Vector3(-40.0, 0.50, rz), Vector3(6.0, 1.00, 0.28), "stone_foundation", 3.0, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
		_mats.add_textured_box(g, "MillraceBridgeArchRing_%.0f" % sgn_z, Vector3(-40.0, -0.85, rz), Vector3(1.4, 1.70, 0.42), "curb_stone", 2.0, Color.WHITE, false, LAYER_SOLID)
	for px: float in [-42.6, -37.4]:
		_mats.add_textured_box(g, "MillraceBridgeAbut_%.1f" % px, Vector3(px, -1.59, 66.0), Vector3(0.95, 2.42, 6.2), "water_stone_moss", 3.5, Color.WHITE, true, LAYER_SOLID)
	_add_harbor_lantern(g, "MillraceBridgeLampW", Vector3(-43.2, 0.0, 63.3), 1.25, 9.0, 0.6)
	_add_harbor_lantern(g, "MillraceBridgeLampE", Vector3(-36.6, 0.0, 68.7), 1.25, 9.0, 1.4)

	# 2. Sunlit Meadow Plateau (extended west to X=-112.0 to meet Covered Bridge; X in [-112.0, -43.0], Z in [50.0, 96.0], Y_top = 0.0)
	_mats.add_textured_box(g, "WestFarmMeadowDeck", Vector3(-77.5, -1.40, 73.0), Vector3(69.0, 2.80, 46.0), "grass_terrace_wheat", 5.5, Color(0.96, 1.0, 0.88), true, LAYER_WALKABLE)
	_mats.add_textured_box(g, "WestFarmRimN", Vector3(-77.5, -1.40, 49.9), Vector3(69.2, 2.75, 0.45), "water_stone_moss", 3.5, Color.WHITE, false, LAYER_SOLID)
	_mats.add_textured_box(g, "WestFarmRimS", Vector3(-77.5, -1.40, 96.1), Vector3(69.2, 2.75, 0.45), "water_stone_moss", 3.5, Color.WHITE, false, LAYER_SOLID)
	_mats.add_textured_box(g, "WestFarmRimW", Vector3(-112.1, -1.40, 73.0), Vector3(0.45, 2.75, 46.4), "water_stone_moss", 3.5, Color.WHITE, false, LAYER_SOLID)
	_mats.add_textured_box(g, "WestFarmRimE", Vector3(-42.9, -1.40, 73.0), Vector3(0.45, 2.75, 46.4), "water_stone_moss", 3.5, Color.WHITE, false, LAYER_SOLID)

	# Sloped Underwater Banks around West Farmstead Peninsula
	_add_shore_slope(g, "ShoreSlope_FarmN", Vector3(-78.0, -1.65, 48.6), Vector3(68.2, 0.42, 3.6), Vector3(-34.0, 0.0, 0.0))
	_add_shore_slope(g, "ShoreSlope_FarmS", Vector3(-78.0, -1.65, 97.4), Vector3(68.2, 0.42, 3.6), Vector3( 34.0, 0.0, 0.0))
	_add_shore_slope(g, "ShoreSlope_FarmW1", Vector3(-113.4, -1.65, 59.5), Vector3(3.6, 0.42, 18.0), Vector3(0.0, 0.0,  34.0))
	_add_shore_slope(g, "ShoreSlope_FarmW2", Vector3(-113.4, -1.65, 85.8), Vector3(3.6, 0.42, 19.6), Vector3(0.0, 0.0,  34.0))
	_add_shore_slope(g, "ShoreSlope_FarmE", Vector3(-41.6, -1.65, 73.0), Vector3(3.6, 0.42, 46.6), Vector3(0.0, 0.0, -34.0))

	# Walkable Dirt & Stone Farm Lanes (trimmed flush edge-to-edge, 0 horizontal overlap!)
	for ln in [
		["FarmLane_BridgeApproach",     Vector3(-48.0, 0.014, 66.5),  Vector3(10.0, 0.028, 4.8),  0.0],
		["FarmLane_BridgeApproachSpur", Vector3(-50.5, 0.014, 69.45), Vector3( 5.0, 0.028, 1.1),  0.0],
		["FarmLane_MainEW",             Vector3(-82.5, 0.014, 72.5),  Vector3(59.0, 0.028, 5.0),  0.0],
		["FarmLane_CottageApron",       Vector3(-66.0, 0.014, 68.6),  Vector3( 8.8, 0.028, 2.8),  0.0],
		["FarmLane_OrchardSouth",       Vector3(-65.5, 0.014, 85.5),  Vector3( 5.0, 0.028, 21.0), 0.0],
	]:
		var lna := ln as Array
		var m := _mats.add_rotated_textured_box(g, str(lna[0]), lna[1] as Vector3, lna[2] as Vector3, float(lna[3]), "dirt_path_moss", 3.5, Color(1.04, 1.0, 0.94), false, LAYER_WALKABLE)
		_mats.set_node_cast_shadow(m, false)

	# Stone Pasture Walls around Farmstead Edges (open at Arch Bridge Z=63..69, Covered Bridge Z=69..75 & Fishing Pier X=-70..-66)
	_add_guardrail_run(g, "FarmWall_N",   Vector3(-111.6, 0.0, 50.4), Vector3(-43.4, 0.0, 50.4), "water_stone_moss", 0.92, false)
	_add_guardrail_run(g, "FarmWall_W_N", Vector3(-111.6, 0.0, 50.4), Vector3(-111.6, 0.0, 68.8), "water_stone_moss", 0.92, false)
	_add_guardrail_run(g, "FarmWall_W_S", Vector3(-111.6, 0.0, 75.2), Vector3(-111.6, 0.0, 95.6), "water_stone_moss", 0.92, false)
	_add_guardrail_run(g, "FarmWall_E_N", Vector3(-43.4, 0.0, 50.4), Vector3(-43.4, 0.0, 62.8), "water_stone_moss", 0.92, false)
	_add_guardrail_run(g, "FarmWall_E_S", Vector3(-43.4, 0.0, 69.2), Vector3(-43.4, 0.0, 95.6), "water_stone_moss", 0.92, false)
	_add_guardrail_run(g, "FarmWall_S_W", Vector3(-111.6, 0.0, 95.6), Vector3(-70.1, 0.0, 95.6), "water_stone_moss", 0.92, false)
	_add_guardrail_run(g, "FarmWall_S_E", Vector3(-65.9, 0.0, 95.6), Vector3(-43.4, 0.0, 95.6), "water_stone_moss", 0.92, false)

	# 3. Timber-Framed Farmstead Cottage at (-66.0, 0.0, 64.0)
	var cp := Vector3(-66.0, 0.0, 64.0)
	_mats.add_textured_box(g, "FarmCottagePlinth", cp + Vector3(0.0, 0.45, 0.0), Vector3(8.2, 0.90, 6.2), "stone_foundation", 3.5, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "FarmCottageBody",   cp + Vector3(0.0, 2.40, 0.0), Vector3(8.0, 3.00, 6.0), "plaster_timber_cream", 5.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_sloped_roof(g, "FarmCottageRoof",    cp + Vector3(0.0, 3.90, 0.0), 8.8, 6.8, 2.35, 0.0, "roof_slate_blue", 2.0, Color.WHITE, true, false, "plaster_timber_cream")
	_mats.add_textured_box(g, "FarmCottageChimney",cp + Vector3(-2.4, 5.20, -1.6), Vector3(0.90, 2.8, 0.90), "hearth_brick_stone", 2.5, Color.WHITE, false, LAYER_SOLID)
	R27Props3D.add_3d_roof_dormer(g, _mats, "FarmCottageDormer3D", cp + Vector3(0.4, 4.45, 1.95), 0.0, 1.0, "roof_slate_blue", "plaster_timber_cream")
	_mats.add_panel_box(g, "FarmCottageDoor", cp + Vector3(-1.4, 1.25, 3.04), Vector3(1.50, 2.45, 0.16), "door_oak_arched", 1.50, 2.45, Color.WHITE, 0.0, false, LAYER_SOLID)
	_mats.add_panel_box(g, "FarmCottageWinS", cp + Vector3(1.8, 2.10, 3.04),  Vector3(1.80, 1.45, 0.16), "window_warm_leaded", 1.80, 1.45, Color(1.06, 1.0, 0.92), 0.25, false, LAYER_SOLID)
	R27Props3D.add_3d_flower_box(g, _mats, "FarmCottageFlowers3D", cp + Vector3(1.8, 1.20, 3.24), 1.45, 0.58, 0.0, true)
	_add_bench(g, "FarmCottagePorchBench", cp + Vector3(1.8, 0.0, 3.75), 0.0)
	_record_audit("bld_farmstead_cottage", "building", cp, Vector3(8.2, 6.2, 6.2), 0.0, g)

	# 4. Spacious Red-Roof Timber Barn at (-84.0, 0.0, 74.0)
	var bp := Vector3(-84.0, 0.0, 74.0)
	_mats.add_textured_box(g, "FarmBarnPlinth", bp + Vector3(0.0, 0.55, 0.0), Vector3(8.8, 1.10, 11.4), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "FarmBarnBody",   bp + Vector3(0.0, 3.10, 0.0), Vector3(8.6, 4.00, 11.2), "plaster_warm_ochre", 4.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_sloped_roof(g, "FarmBarnRoof",    bp + Vector3(0.0, 5.10, 0.0), 9.4, 12.2, 3.10, 0.0, "roof_terracotta", 2.2, Color.WHITE, false, false, "plaster_timber_cream")
	R27Props3D.add_3d_roof_dormer(g, _mats, "FarmBarnDormer3D", bp + Vector3(2.4, 5.85, 0.0), 90.0, 1.15, "roof_terracotta", "plaster_warm_ochre")
	_mats.add_panel_box(g, "FarmBarnDoorE",  bp + Vector3(4.34, 1.65, 0.0), Vector3(0.18, 3.20, 3.20), "door_oak_arched", 3.20, 3.20, Color.WHITE, 0.0, false, LAYER_SOLID)
	_mats.add_panel_box(g, "FarmBarnWinS",   bp + Vector3(0.0, 3.10, 5.64), Vector3(2.20, 1.70, 0.16), "window_warm_leaded", 2.20, 1.70, Color(1.06, 1.0, 0.92), 0.25, false, LAYER_SOLID)
	_record_audit("bld_farmstead_barn", "building", bp, Vector3(8.8, 8.2, 11.4), 0.0, g)

	# 5. Hay Wagon + Stacked Wheat Sheaves
	var wp := Vector3(-76.5, 0.0, 66.5)
	_mats.add_textured_box(g, "HayWagonBed", wp + Vector3(0.0, 0.85, 0.0), Vector3(3.4, 0.36, 1.9), "wood_planks_oak", 2.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "HayWagonSideN", wp + Vector3(0.0, 1.25, -0.90), Vector3(3.4, 0.56, 0.12), "timber_beam_dark", 1.8, Color.WHITE, false, LAYER_SOLID)
	_mats.add_textured_box(g, "HayWagonSideS", wp + Vector3(0.0, 1.25,  0.90), Vector3(3.4, 0.56, 0.12), "timber_beam_dark", 1.8, Color.WHITE, false, LAYER_SOLID)
	_mats.add_textured_box(g, "HayWagonMound", wp + Vector3(0.0, 1.38, 0.0), Vector3(3.0, 0.78, 1.6), "grass_terrace_wheat", 1.6, Color(1.18, 0.96, 0.44), false, LAYER_SOLID)
	for wx_s: float in [-1.15, 1.15]:
		for wz_s: float in [-0.98, 0.98]:
			var wh := _mats.add_cylinder_pillar(g, "HayWagonWheel_%.1f_%.1f" % [wx_s, wz_s], wp + Vector3(wx_s, 0.46, wz_s), 0.46, 0.18, "timber_beam_dark", 10, 1.5, Color.WHITE, false, LAYER_SOLID)
			wh.rotation_degrees.x = 90.0
	_record_audit("prop_farm_hay_wagon", "prop", wp, Vector3(3.4, 1.8, 2.1), 0.0, g)

	for sh_pos in [Vector3(-78.5, 0.0, 79.2), Vector3(-77.2, 0.0, 79.5), Vector3(-60.2, 0.0, 68.2), Vector3(-47.5, 0.0, 62.5)]:
		R27Props3D.add_3d_wheat_sheaf(g, _mats, "FarmSheaf_%.0f_%.0f" % [sh_pos.x, sh_pos.z], sh_pos, 1.12, sh_pos.x * 11.0)
		_record_audit("farm_sheaf_%.0f_%.0f" % [sh_pos.x, sh_pos.z], "prop", sh_pos, Vector3(0.8, 1.2, 0.8), 0.0, g)

	# 6. Apple/Oak Orchard (around (-56.0, 0.0, 82.0), keeping N-S lane clear at X=-65.5)
	for o_idx in range(4):
		var ox := -59.5 if (o_idx % 2 == 0) else -50.5
		var oz := 79.5 if (o_idx < 2) else 88.5
		var op := Vector3(ox, 0.0, oz)
		_add_oak_tree(g, "OrchardAppleOak_%d" % o_idx, op, 2.6, 1.02, float(o_idx) * 42.0)
		_mats.add_textured_box(g, "OrchardCrate_%d" % o_idx, op + Vector3(1.15, 0.30, 0.55), Vector3(0.70, 0.60, 0.70), "market_fruit_crates", 1.6, Color(1.08, 0.94, 0.88), true, LAYER_SOLID)
	_add_pine_tree(g, "FarmPine_NW", Vector3(-108.5, 0.0, 53.8), 1.08, 18.0, false, Color(0.42, 0.66, 0.38))
	_add_pine_tree(g, "FarmPine_SW", Vector3(-108.5, 0.0, 92.2), 1.02, -32.0, true, Color(0.46, 0.70, 0.40))
	_add_pine_tree(g, "FarmPine_BankE", Vector3(-45.5, 0.0, 92.5), 1.05, 42.0, false, Color(0.44, 0.68, 0.40))
	_add_oak_tree(g, "FarmOak_NEBank", Vector3(-46.5, 0.0, 53.5), 2.7, 1.05, 20.0)

	# 7. West Riverside Fishing Pier at X=-68.0, Z in [95.8, 104.5]
	var fp_x := -68.0
	var fp_z0 := 96.0
	var fp_z1 := 104.5
	var fp_len := fp_z1 - fp_z0
	var fp_cz := (fp_z0 + fp_z1) * 0.5
	_mats.add_textured_box(g, "WestFishingPierDeck", Vector3(fp_x, -0.14, fp_cz), Vector3(3.8, 0.28, fp_len), "harbor_wood_pier", 3.0, Color.WHITE, true, LAYER_WALKABLE)
	for pi in range(3):
		var pz := lerpf(fp_z0 + 1.2, fp_z1 - 0.6, float(pi) / 2.0)
		_mats.add_cylinder_pillar(g, "WestFishingPileL_%d" % pi, Vector3(fp_x - 1.65, -2.90, pz), 0.16, 3.20, "timber_beam_dark", 8, 2.0, Color.WHITE, false, LAYER_SOLID)
		_mats.add_cylinder_pillar(g, "WestFishingPileR_%d" % pi, Vector3(fp_x + 1.65, -2.90, pz), 0.16, 3.20, "timber_beam_dark", 8, 2.0, Color.WHITE, false, LAYER_SOLID)
	_mats.add_world_collider_box(g, "WestFishingGuardL", Vector3(fp_x - 1.9, 0.85, fp_cz), Vector3(0.24, 1.7, fp_len), 0.0, LAYER_SOLID | LAYER_GUARDRAIL)
	_mats.add_world_collider_box(g, "WestFishingGuardR", Vector3(fp_x + 1.9, 0.85, fp_cz), Vector3(0.24, 1.7, fp_len), 0.0, LAYER_SOLID | LAYER_GUARDRAIL)
	_mats.add_world_collider_box(g, "WestFishingGuardTip", Vector3(fp_x, 0.85, fp_z1), Vector3(3.8, 1.7, 0.28), 0.0, LAYER_SOLID | LAYER_GUARDRAIL)
	R27Props3D.add_3d_fish_barrel(g, _mats, "WestFishingBarrel3D", Vector3(fp_x - 1.1, 0.0, fp_z1 - 2.4), 0.96, 15.0, true)
	_add_harbor_lantern(g, "WestFishingPierLamp", Vector3(fp_x + 1.4, 0.0, fp_z0 + 1.0), 1.20, 8.5, 2.1)

	# Farmstead Lamps
	_add_harbor_lantern(g, "FarmLaneLamp_E", Vector3(-53.5, 0.0, 69.8), 1.25, 9.0, 1.1)
	_add_harbor_lantern(g, "FarmLaneLamp_W", Vector3(-73.5, 0.0, 75.5), 1.25, 9.0, 2.5)

	# 8. Swaying MultiMesh Golden Wheat Fields (450 blades, NO discard, warm golden ochre)
	_build_farmstead_wheat_multimesh(g)


func _build_farmstead_wheat_multimesh(parent: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in [
		[0.0, 0.42, 0.86],
		[deg_to_rad(60.0), 0.38, 0.80],
		[deg_to_rad(120.0), 0.40, 0.82],
	]:
		var ba := b as Array
		var ang := float(ba[0])
		var hw := float(ba[1])
		var h := float(ba[2])
		var dx := cos(ang) * hw
		var dz := sin(ang) * hw
		var n := Vector3(-sin(ang), 0.45, cos(ang)).normalized()
		var p0 := Vector3(-dx, 0.0, -dz)
		var p1 := Vector3(dx, 0.0, dz)
		var p2 := Vector3(dx * 0.65, h, dz * 0.65)
		var p3 := Vector3(-dx * 0.65, h, -dz * 0.65)
		st.set_normal(n); st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p0)
		st.set_normal(n); st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p1)
		st.set_normal(n); st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p2)
		st.set_normal(n); st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p0)
		st.set_normal(n); st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p2)
		st.set_normal(n); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p3)

	var wheat_mesh := st.commit()
	var sh: Shader = preload("res://shaders/round28_expanded_city/r28_wheat_sway.gdshader")
	_farm_wheat_mat = ShaderMaterial.new()
	_farm_wheat_mat.shader = sh
	_farm_wheat_mat.set_shader_parameter("u_wind_freq", 2.2)
	_farm_wheat_mat.set_shader_parameter("u_tip_color", Color(0.68, 0.43, 0.090))
	if wheat_mesh != null and wheat_mesh.get_surface_count() > 0:
		wheat_mesh.surface_set_material(0, _farm_wheat_mat)

	var plots := [
		Rect2(-93.5, 52.5, 19.0, 11.5), # NW Farmstead golden wheat plot
		Rect2(-59.5, 52.5, 13.0,  8.5), # NE riverside wheat plot
		Rect2(-93.0, 82.0, 21.0, 11.0), # SW barn-south wheat plot
		Rect2(-110.0, 53.0, 14.5, 14.0), # Farmstead west annex wheat plot
		Rect2(-110.0, 77.5, 14.5, 14.5), # Farmstead SW brookside wheat plot
		Rect2(-152.5, 60.0, 20.0,  9.5), # West Valley north terrace wheat
		Rect2(-152.5, 81.5, 14.0, 10.5), # West Valley mid vineyard-edge wheat
		Rect2(-152.0, 103.0, 17.5, 13.0), # West Valley south windmill wheat
	]
	var counts := [170, 95, 135, 115, 115, 110, 95, 125] # 960 blades total (1 MultiMesh, shared r28_wheat_sway.gdshader!)
	var rng := RandomNumberGenerator.new()
	rng.seed = 28001

	var transforms: Array[Transform3D] = []
	for pi in range(plots.size()):
		var rc := plots[pi] as Rect2
		for _i in range(counts[pi]):
			var wx := rng.randf_range(rc.position.x, rc.end.x)
			var wz := rng.randf_range(rc.position.y, rc.end.y)
			var yaw := rng.randf_range(0.0, TAU)
			var sc := rng.randf_range(0.85, 1.24)
			var b := Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc * rng.randf_range(0.85, 1.15), sc))
			transforms.append(Transform3D(b, Vector3(wx, 0.0, wz)))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = transforms.size()
	mm.mesh = wheat_mesh
	for idx in range(transforms.size()):
		mm.set_instance_transform(idx, transforms[idx])

	_farm_wheat_mmi = MultiMeshInstance3D.new()
	_farm_wheat_mmi.name = "FarmsteadGoldenWheatField"
	_farm_wheat_mmi.multimesh = mm
	_farm_wheat_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_farm_wheat_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_farm_wheat_mmi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(_farm_wheat_mmi)


func _build_west_windmill_valley_and_vineyards() -> void:
	var g := _make_group("Tier0_WestWindmillValleyAndVineyards")

	# 1. Timber Covered Bridge at (-115.0, 0.0, 72.0) spanning 6m West Brook (X in [-118.0, -112.0], flush!)
	_mats.add_textured_box(g, "CoveredBridgeDeck", Vector3(-115.0, -0.18, 72.0), Vector3(6.0, 0.36, 6.0), "harbor_wood_pier", 3.2, Color.WHITE, true, LAYER_WALKABLE)
	for sx: float in [-117.5, -112.5]:
		_mats.add_textured_box(g, "CoveredBridgeAbut_%.1f" % sx, Vector3(sx, -1.59, 72.0), Vector3(1.10, 2.42, 6.4), "water_stone_moss", 3.5, Color.WHITE, true, LAYER_SOLID)
	for sgn_z: float in [-1.0, 1.0]:
		var rz := 72.0 + sgn_z * 2.84
		_mats.add_textured_box(g, "CoveredBridgeCurb_%.0f" % sgn_z, Vector3(-115.0, 0.50, rz), Vector3(6.4, 1.00, 0.28), "timber_beam_dark", 2.8, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
		for px: float in [-117.8, -115.0, -112.2]:
			_mats.add_cylinder_pillar(g, "CoveredBridgePost_%.1f_%.0f" % [px, sgn_z], Vector3(px, 0.90, rz), 0.14, 2.75, "timber_beam_dark", 8, 2.0, Color.WHITE, true, LAYER_SOLID)
		_mats.add_textured_box(g, "CoveredBridgePlate_%.0f" % sgn_z, Vector3(-115.0, 3.65, rz), Vector3(6.4, 0.28, 0.28), "timber_beam_dark", 2.8, Color.WHITE, true, LAYER_SOLID)
	_mats.add_sloped_roof(g, "CoveredBridgeRoof", Vector3(-115.0, 3.78, 72.0), 7.2, 6.8, 2.20, 0.0, "roof_slate_blue", 2.4, Color.WHITE, false, true, "plaster_timber_cream")
	_add_harbor_lantern(g, "CoveredBridgeLampE", Vector3(-111.2, 0.0, 69.2), 1.30, 9.0, 0.6)
	_add_harbor_lantern(g, "CoveredBridgeLampW", Vector3(-118.8, 0.0, 74.8), 1.30, 9.0, 1.4)
	_record_audit("bridge_west_covered", "landmark", Vector3(-115.0, 0.0, 72.0), Vector3(6.4, 5.8, 6.2), 0.0, g)

	# 2. West Windmill Valley Peninsula (X in [-156.0, -118.0], Z in [56.0, 124.0], Y=0.0, LAYER_WALKABLE)
	_mats.add_textured_box(g, "WestWindmillValleyDeck", Vector3(-137.0, -1.40, 90.0), Vector3(38.0, 2.80, 68.0), "grass_terrace_wheat", 5.5, Color(0.96, 1.0, 0.88), true, LAYER_WALKABLE)
	_mats.add_textured_box(g, "WestValleyRimN", Vector3(-137.0, -1.40, 55.9), Vector3(38.2, 2.75, 0.45), "water_stone_moss", 3.5, Color.WHITE, false, LAYER_SOLID)
	_mats.add_textured_box(g, "WestValleyRimS", Vector3(-137.0, -1.40, 124.1), Vector3(38.2, 2.75, 0.45), "water_stone_moss", 3.5, Color.WHITE, false, LAYER_SOLID)
	_mats.add_textured_box(g, "WestValleyRimW", Vector3(-156.1, -1.40, 90.0), Vector3(0.45, 2.75, 68.4), "water_stone_moss", 3.5, Color.WHITE, false, LAYER_SOLID)
	_mats.add_textured_box(g, "WestValleyRimE", Vector3(-117.9, -1.40, 90.0), Vector3(0.45, 2.75, 68.4), "water_stone_moss", 3.5, Color.WHITE, false, LAYER_SOLID)

	_add_shore_slope(g, "ShoreSlope_ValleyN", Vector3(-137.0, -1.65, 54.6), Vector3(37.2, 0.42, 3.6), Vector3(-34.0, 0.0, 0.0))
	_add_shore_slope(g, "ShoreSlope_ValleyS", Vector3(-137.0, -1.65, 125.4), Vector3(37.2, 0.42, 3.6), Vector3( 34.0, 0.0, 0.0))
	_add_shore_slope(g, "ShoreSlope_ValleyW", Vector3(-157.4, -1.65, 90.0), Vector3(3.6, 0.42, 68.4), Vector3(0.0, 0.0,  34.0))
	_add_shore_slope(g, "ShoreSlope_ValleyE", Vector3(-116.6, -1.65, 90.0), Vector3(3.6, 0.42, 68.4), Vector3(0.0, 0.0, -34.0))

	# Walkable Country Lanes connecting Covered Bridge (-118,0,72) -> Center Walk (-126,0,84) -> Stair (-124,0,62) & Sunset Pier (-126,0,126)
	for ln in [
		["ValleyLane_BridgeApron", Vector3(-119.6, 0.014, 72.0), Vector3(3.2, 0.028, 5.2), 0.0],
		["ValleyLane_NorthStair",  Vector3(-124.0, 0.014, 66.1), Vector3(5.6, 0.028, 19.8), 0.0],
		["ValleyLane_CenterPlaza", Vector3(-124.5, 0.014, 82.0), Vector3(9.5, 0.028, 12.0), 0.0],
		["ValleyLane_SouthAxis",   Vector3(-126.0, 0.014, 105.9), Vector3(5.4, 0.028, 35.8), 0.0],
	]:
		var lna := ln as Array
		var lm := _mats.add_rotated_textured_box(g, str(lna[0]), lna[1] as Vector3, lna[2] as Vector3, float(lna[3]), "dirt_path_moss", 3.5, Color(1.04, 1.0, 0.94), false, LAYER_WALKABLE)
		_mats.set_node_cast_shadow(lm, false)

	# Perimeter Stone Pasture Fences (open at West Valley Stair X in [-127.2, -120.8] on N, Covered Bridge Z in [69, 75] on E, Sunset Pier X in [-128.4, -123.6] on S!)
	_add_guardrail_run(g, "ValleyWall_NW", Vector3(-155.6, 0.0, 56.4), Vector3(-127.2, 0.0, 56.4), "water_stone_moss", 0.92, false)
	_add_guardrail_run(g, "ValleyWall_NE", Vector3(-120.8, 0.0, 56.4), Vector3(-118.4, 0.0, 56.4), "water_stone_moss", 0.92, false)
	_add_guardrail_run(g, "ValleyWall_W",  Vector3(-155.6, 0.0, 56.4), Vector3(-155.6, 0.0, 123.6), "water_stone_moss", 0.92, false)
	_add_guardrail_run(g, "ValleyWall_EN", Vector3(-118.4, 0.0, 56.4), Vector3(-118.4, 0.0, 68.8), "water_stone_moss", 0.92, false)
	_add_guardrail_run(g, "ValleyWall_ES", Vector3(-118.4, 0.0, 75.2), Vector3(-118.4, 0.0, 123.6), "water_stone_moss", 0.92, false)
	_add_guardrail_run(g, "ValleyWall_SW", Vector3(-155.6, 0.0, 123.6), Vector3(-128.4, 0.0, 123.6), "water_stone_moss", 0.92, false)
	_add_guardrail_run(g, "ValleyWall_SE", Vector3(-123.6, 0.0, 123.6), Vector3(-118.4, 0.0, 123.6), "water_stone_moss", 0.92, false)

	# 3. Country Windmill Granary at (-136.0, 0.0, 96.0) with Animated Rotating Canvas Sails!
	var wmp := Vector3(-136.0, 0.0, 96.0)
	_mats.add_cylinder_pillar(g, "ValleyWindmillPlinth", wmp, 3.60, 1.80, "stone_foundation", 8, 3.5, Color.WHITE, true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "ValleyWindmillLower",  wmp + Vector3(0.0, 1.80, 0.0), 3.15, 4.40, "stone_foundation", 8, 3.5, Color.WHITE, true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "ValleyWindmillUpper",  wmp + Vector3(0.0, 6.20, 0.0), 2.75, 4.20, "plaster_timber_cream", 8, 3.5, Color(1.04, 1.0, 0.94), true, LAYER_SOLID)
	R27Props3D.add_3d_conical_turret(g, _mats, "ValleyWindmillRoof", wmp + Vector3(0.0, 10.25, 0.0), Vector3(1.18, 1.15, 1.18), 22.5, "roof_slate_blue", Color.WHITE)
	_mats.add_panel_box(g, "ValleyWindmillDoorE", wmp + Vector3(3.12, 1.25, 0.0), Vector3(0.18, 2.35, 1.50), "door_oak_arched", 1.50, 2.35, Color.WHITE, 0.0, false, LAYER_SOLID)
	_mats.add_panel_box(g, "ValleyWindmillWinS",  wmp + Vector3(0.0, 7.60, 2.78), Vector3(1.50, 1.35, 0.18), "window_warm_leaded", 1.50, 1.35, Color(1.08, 1.0, 0.88), 0.30, false, LAYER_SOLID)
	# Attached Timber Granary Annex on West side (-141.5, 0, 96.0)
	_mats.add_textured_box(g, "ValleyGranaryPlinth", wmp + Vector3(-5.0, 0.40, 0.0), Vector3(5.6, 0.80, 6.8), "stone_foundation", 3.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "ValleyGranaryBody",   wmp + Vector3(-5.0, 2.15, 0.0), Vector3(5.4, 2.70, 6.6), "plaster_warm_ochre", 3.5, Color.WHITE, true, LAYER_SOLID)
	_mats.add_sloped_roof(g, "ValleyGranaryRoof",    wmp + Vector3(-5.0, 3.50, 0.0), 6.2, 7.4, 2.0, 0.0, "roof_terracotta", 2.0, Color.WHITE, false, false, "plaster_timber_cream")
	# Animated 4-Sail Rotor facing East-Southeast toward the city
	var axle_base := wmp + Vector3(0.0, 8.80, 0.0)
	var rotor_hub := Node3D.new()
	rotor_hub.name = "ValleyWindmillHubMount"
	rotor_hub.position = axle_base
	rotor_hub.rotation_degrees.y = 32.0
	g.add_child(rotor_hub)
	_mats.mark_no_batch(rotor_hub)
	var hub_shaft := _mats.add_cylinder_pillar(rotor_hub, "ValleyRotorShaft", Vector3(0.0, 0.0, 2.2), 0.24, 1.80, "timber_beam_dark", 8, 2.0, Color.WHITE, false, LAYER_SOLID, false)
	hub_shaft.rotation_degrees.x = 90.0
	_valley_windmill_rotor = Node3D.new()
	_valley_windmill_rotor.name = "ValleyWindmillSailRotor"
	_valley_windmill_rotor.position = Vector3(0.0, 0.0, 3.15)
	rotor_hub.add_child(_valley_windmill_rotor)
	_mats.mark_no_batch(_valley_windmill_rotor)
	for bi in range(4):
		var arm := Node3D.new()
		arm.name = "ValleySailArm_%d" % bi
		arm.rotation_degrees.z = float(bi) * 90.0 + 18.0
		_valley_windmill_rotor.add_child(arm)
		_mats.add_textured_box(arm, "Spar", Vector3(0.0, 2.95, 0.0), Vector3(0.20, 5.90, 0.20), "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID, false)
		_mats.add_textured_box(arm, "SailLattice", Vector3(0.62, 3.45, 0.08), Vector3(1.12, 4.30, 0.06), "sail_cloth_cream", 2.0, Color(1.02, 0.99, 0.92), false, LAYER_SOLID, false)
	_mats.consolidate_rigid_group(_valley_windmill_rotor)
	R27Props3D.add_3d_wheat_sheaf(g, _mats, "ValleyMillSheafA3D", wmp + Vector3(3.8, 0.0, 2.2), 1.15, 25.0)
	R27Props3D.add_3d_wheat_sheaf(g, _mats, "ValleyMillSheafB3D", wmp + Vector3(4.2, 0.0, -2.0), 1.08, -15.0)
	_record_audit("bld_valley_windmill", "landmark", wmp, Vector3(7.4, 14.2, 7.4), 0.0, g)

	# 4. Terraced Golden Vineyard Trellises (NW & SW slopes inside Valley Plateau)
	for vp_spec in [
		{"name": "VineyardN", "pos": Vector3(-144.0, 0.0, 74.5), "rows": 3},
		{"name": "VineyardS", "pos": Vector3(-142.0, 0.0, 114.5), "rows": 2},
	]:
		var vp := vp_spec["pos"] as Vector3
		var vname := str(vp_spec["name"])
		var nrows := int(vp_spec["rows"])
		for ri in range(nrows):
			var rz := vp.z - float(nrows - 1) * 1.65 + float(ri) * 3.30
			for px_off: float in [-4.5, 0.0, 4.5]:
				_mats.add_cylinder_pillar(g, "%s_Post_%d_%.0f" % [vname, ri, px_off], Vector3(vp.x + px_off, 0.0, rz), 0.10, 2.25, "timber_beam_dark", 6, 1.5, Color.WHITE, true, LAYER_SOLID)
			_mats.add_textured_box(g, "%s_Rail_%d" % [vname, ri], Vector3(vp.x, 2.20, rz), Vector3(10.0, 0.14, 0.18), "timber_beam_dark", 2.0, Color.WHITE, true, LAYER_SOLID)
			_mats.add_textured_box(g, "%s_Foliage_%d" % [vname, ri], Vector3(vp.x, 2.05, rz), Vector3(9.6, 0.65, 1.05), "grass_terrace_wheat", 2.5, Color(0.56, 0.80, 0.36), false, LAYER_SOLID)
			_mats.add_world_collider_box(g, "%s_TrellisCol_%d" % [vname, ri], Vector3(vp.x, 1.10, rz), Vector3(9.6, 2.20, 0.45), 0.0, LAYER_SOLID)
		R27Props3D.add_3d_fish_barrel(g, _mats, vname + "_WineCask3D", vp + Vector3(5.6, 0.0, 0.6), 1.02, -30.0, false)
		_record_audit("prop_" + vname.to_lower(), "prop", vp, Vector3(10.4, 2.4, float(nrows) * 3.4), 0.0, g)

	# 5. West Sunset Coastal Pier at (-126.0, 0.0, 126.0) jutting south Z in [123.8, 134.5]
	var wsp_x := -126.0
	_mats.add_textured_box(g, "WestSunsetPierDeck", Vector3(wsp_x, -0.14, 129.25), Vector3(4.4, 0.28, 10.5), "harbor_wood_pier", 3.0, Color.WHITE, true, LAYER_WALKABLE)
	_mats.add_textured_box(g, "WestSunsetPierApron", Vector3(wsp_x, -0.45, 124.6), Vector3(6.2, 0.56, 1.6), "water_stone_moss", 2.5, Color.WHITE, false, LAYER_SOLID)
	for pi in range(4):
		var pz := lerpf(125.0, 134.0, float(pi) / 3.0)
		_mats.add_cylinder_pillar(g, "WestSunsetPileL_%d" % pi, Vector3(wsp_x - 1.95, -2.90, pz), 0.18, 3.25, "timber_beam_dark", 8, 2.0, Color.WHITE, false, LAYER_SOLID)
		_mats.add_cylinder_pillar(g, "WestSunsetPileR_%d" % pi, Vector3(wsp_x + 1.95, -2.90, pz), 0.18, 3.25, "timber_beam_dark", 8, 2.0, Color.WHITE, false, LAYER_SOLID)
	_mats.add_world_collider_box(g, "WestSunsetGuardL", Vector3(wsp_x - 2.2, 0.85, 129.25), Vector3(0.24, 1.7, 10.5), 0.0, LAYER_SOLID | LAYER_GUARDRAIL)
	_mats.add_world_collider_box(g, "WestSunsetGuardR", Vector3(wsp_x + 2.2, 0.85, 129.25), Vector3(0.24, 1.7, 10.5), 0.0, LAYER_SOLID | LAYER_GUARDRAIL)
	_mats.add_world_collider_box(g, "WestSunsetGuardTip", Vector3(wsp_x, 0.85, 134.5), Vector3(4.4, 1.7, 0.28), 0.0, LAYER_SOLID | LAYER_GUARDRAIL)
	R27Props3D.add_3d_anchor_rope(g, _mats, "WestSunsetRope3D", Vector3(wsp_x + 1.3, 0.0, 132.5), 1.0, 20.0)
	var sunset_boat := _build_pixel_sailboat(g, "WestSunsetSailboat", Vector3(-133.5, WATER_Y + 0.22, 131.0), 28.0, 0.96, false)
	_sailboats.append({"node": sunset_boat, "base_pos": Vector3(-133.5, WATER_Y + 0.22, 131.0), "base_yaw": 28.0, "phase": 4.2})

	_add_oak_tree(g, "ValleyOak_N",  Vector3(-131.5, 0.0, 61.0), 2.6, 1.04, 18.0)
	_add_oak_tree(g, "ValleyOak_SE", Vector3(-121.0, 0.0, 99.0), 2.5, 0.98, -40.0)
	_add_pine_tree(g, "ValleyPine_NW", Vector3(-152.0, 0.0, 59.0), 1.10, 14.0, false, Color(0.42, 0.66, 0.38))
	_add_pine_tree(g, "ValleyPine_SW", Vector3(-151.5, 0.0, 120.5), 1.05, -24.0, true, Color(0.46, 0.70, 0.40))
	for lpos in [Vector3(-129.0, 0.0, 80.5), Vector3(-129.0, 0.0, 93.0), Vector3(-128.0, 0.0, 124.6), Vector3(-121.0, 0.0, 64.5)]:
		_add_harbor_lantern(g, "ValleyLamp_%.0f_%.0f" % [lpos.x, lpos.z], lpos, 1.30, 9.5, lpos.z * 0.2)


func _build_east_maritime_shipyard_and_lighthouse() -> void:
	var g := _make_group("Tier0_EastMaritimeAndLighthouse")

	# 1. 6.0m-wide Plunge-Pool Timber Footbridge (X in [32.5, 43.0], Z in [70.0, 76.0]) + chamfered bridgehead wings
	_mats.add_textured_box(g, "EastPlungeFootbridgeDeck", Vector3(37.75, -0.14, 73.0), Vector3(10.5, 0.28, 6.0), "harbor_wood_pier", 3.2, Color.WHITE, true, LAYER_WALKABLE)
	_mats.add_textured_box(g, "EastPlungeFootbridgeBeamN", Vector3(37.75, -0.34, 70.15), Vector3(10.5, 0.36, 0.30), "timber_beam_dark", 2.5, Color.WHITE, false, LAYER_SOLID)
	_mats.add_textured_box(g, "EastPlungeFootbridgeBeamS", Vector3(37.75, -0.34, 75.85), Vector3(10.5, 0.36, 0.30), "timber_beam_dark", 2.5, Color.WHITE, false, LAYER_SOLID)
	_add_guardrail_run(g, "EastPlungeBridgeRailN", Vector3(32.5, 0.0, 70.12), Vector3(43.0, 0.0, 70.12), "timber_beam_dark", 0.96, false)
	_add_guardrail_run(g, "EastPlungeBridgeRailS", Vector3(32.5, 0.0, 75.88), Vector3(43.0, 0.0, 75.88), "timber_beam_dark", 0.96, false)
	for bx_s: float in [33.1, 42.4]:
		for bz_s: float in [69.4, 76.6]:
			_mats.add_rotated_textured_box(g, "PlungeBridgeWing_%.1f_%.1f" % [bx_s, bz_s], Vector3(bx_s, -0.22, bz_s), Vector3(1.4, 0.26, 1.4), 45.0, "water_stone_moss", 2.0, Color.WHITE, false, LAYER_SOLID)
	for px: float in [35.4, 40.3]:
		for pz: float in [70.35, 75.65]:
			_mats.add_cylinder_pillar(g, "EastPlungeBridgePile_%.1f_%.1f" % [px, pz], Vector3(px, -2.90, pz), 0.20, 2.95, "timber_beam_dark", 8, 2.0, Color.WHITE, false, LAYER_SOLID)
	_add_harbor_lantern(g, "EastFootbridgeLampW", Vector3(32.3, 0.0, 69.8), 1.30, 9.0, 0.9)
	_add_harbor_lantern(g, "EastFootbridgeLampE", Vector3(43.4, 0.0, 69.8), 1.30, 9.0, 1.8)

	# 2. Sweeping East Maritime Seawall (X in [43.0, 92.0], Z in [54.0, 86.0], Y=0.0)
	_mats.add_textured_box(g, "EastMaritimeSeawallDeck", Vector3(67.5, -1.40, 70.0), Vector3(49.0, 2.80, 32.0), "plaza_flagstone", 4.5, Color.WHITE, true, LAYER_WALKABLE)
	var east_cob := _mats.add_textured_box(g, "EastMaritimeBoulevard", Vector3(67.5, 0.014, 78.5), Vector3(45.0, 0.028, 8.5), "cobble_street", 4.0, Color(0.96, 0.94, 0.90), false, LAYER_WALKABLE)
	_mats.set_node_cast_shadow(east_cob, false)
	var yard_cob := _mats.add_textured_box(g, "EastShipyardCobbleApron", Vector3(67.5, 0.014, 65.0), Vector3(43.0, 0.028, 16.0), "cobble_street", 4.5, Color(0.90, 0.87, 0.82), false, LAYER_WALKABLE)
	_mats.set_node_cast_shadow(yard_cob, false)
	_mats.add_textured_box(g, "EastSeawallFaceS", Vector3(67.5, -1.40, 86.15), Vector3(49.2, 2.75, 0.45), "water_stone_moss", 3.5, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "EastSeawallFaceE", Vector3(92.15, -1.40, 70.0), Vector3(0.45, 2.75, 32.2), "water_stone_moss", 3.5, Color.WHITE, true, LAYER_SOLID)
	_add_shore_slope(g, "ShoreSlope_EastSeawallS", Vector3(61.5, -1.65, 87.4), Vector3(36.0, 0.42, 3.6), Vector3(34.0, 0.0, 0.0))
	_add_shore_slope(g, "ShoreSlope_EastSeawallE_N", Vector3(93.4, -1.65, 63.8), Vector3(3.6, 0.42, 19.6), Vector3(0.0, 0.0, -34.0))
	_add_shore_slope(g, "ShoreSlope_EastSeawallE_S", Vector3(93.4, -1.65, 84.2), Vector3(3.6, 0.42, 3.6), Vector3(0.0, 0.0, -34.0))

	# Seawall Guardrails (leaving Footbridge Z=70..76, Breakwater Pier X=80..92 & Harbor Canal Bridge Z=74..82 open!)
	_add_guardrail_run(g, "EastSeawallRail_N",  Vector3(44.2, 0.0, 54.2), Vector3(91.8, 0.0, 54.2), "water_stone_moss", 1.00, false)
	_add_guardrail_run(g, "EastSeawallRail_E1", Vector3(91.8, 0.0, 54.2), Vector3(91.8, 0.0, 73.8), "timber_beam_dark", 0.94, true)
	_add_guardrail_run(g, "EastSeawallRail_E2", Vector3(91.8, 0.0, 82.2), Vector3(91.8, 0.0, 85.8), "timber_beam_dark", 0.94, false)
	_add_guardrail_run(g, "EastSeawallRail_W1", Vector3(43.2, 0.0, 67.6), Vector3(43.2, 0.0, 69.8), "timber_beam_dark", 0.94, false)
	_add_guardrail_run(g, "EastSeawallRail_W2", Vector3(43.2, 0.0, 76.2), Vector3(43.2, 0.0, 85.8), "timber_beam_dark", 0.94, true)
	_add_guardrail_run(g, "EastSeawallRail_S",  Vector3(43.2, 0.0, 85.8), Vector3(79.8, 0.0, 85.8), "timber_beam_dark", 0.94, true)

	# 3. Shipwright Drydock & Boatyard at (58.0, 0.0, 66.0)
	var sp := Vector3(58.0, 0.0, 66.0)
	_mats.add_textured_box(g, "DrydockCradleFloor", sp + Vector3(0.0, 0.14, 0.0), Vector3(11.0, 0.28, 7.6), "harbor_wood_pier", 3.0, Color(0.88, 0.84, 0.78), true, LAYER_SOLID)
	_mats.add_textured_box(g, "DrydockKeelBeam", sp + Vector3(0.0, 0.56, 0.0), Vector3(9.4, 0.52, 0.42), "timber_beam_dark", 2.5, Color.WHITE, true, LAYER_SOLID)
	for ri in range(7):
		var rx := lerpf(-4.2, 4.2, float(ri) / 6.0)
		var rib_w := 2.90 - absf(rx) * 0.34
		for sgn: float in [-1.0, 1.0]:
			var rib := _mats.add_rotated_textured_box(g, "DrydockRib_%d_%.0f" % [ri, sgn], sp + Vector3(rx, 1.35, sgn * rib_w * 0.52), Vector3(0.22, 1.95, 0.26), 0.0, "wood_oak_furniture", 1.8, Color.WHITE, true, LAYER_SOLID)
			rib.rotation_degrees.x = sgn * 28.0
	_record_audit("prop_shipwright_drydock", "landmark", sp, Vector3(11.0, 2.5, 7.6), 0.0, g)

	# Shipwright Office & Lumber Yard
	var off_p := Vector3(58.0, 0.0, 57.5)
	_mats.add_textured_box(g, "ShipwrightPlinth", off_p + Vector3(0.0, 0.45, 0.0), Vector3(9.0, 0.90, 5.4), "stone_foundation", 3.5, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "ShipwrightBody",   off_p + Vector3(0.0, 2.35, 0.0), Vector3(8.8, 2.90, 5.2), "plaster_warm_ochre", 4.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_sloped_roof(g, "ShipwrightRoof",    off_p + Vector3(0.0, 3.80, 0.0), 9.6, 6.0, 2.20, 0.0, "roof_slate_blue", 2.0, Color.WHITE, true, false, "plaster_timber_cream")
	R27Props3D.add_3d_roof_dormer(g, _mats, "ShipwrightDormer3D", off_p + Vector3(0.0, 4.35, 1.65), 0.0, 1.0, "roof_slate_blue", "plaster_warm_ochre")
	_mats.add_panel_box(g, "ShipwrightDoor", off_p + Vector3(-1.6, 1.25, 2.64), Vector3(1.5, 2.4, 0.16), "door_oak_arched", 1.5, 2.4, Color.WHITE, 0.0, false, LAYER_SOLID)
	_mats.add_panel_box(g, "ShipwrightWin",  off_p + Vector3(1.8, 2.05, 2.64),  Vector3(2.0, 1.45, 0.16), "window_warm_leaded", 2.0, 1.45, Color(1.06, 1.0, 0.92), 0.25, false, LAYER_SOLID)
	_record_audit("bld_shipwright_workshop", "building", off_p, Vector3(9.0, 6.0, 5.4), 0.0, g)

	# Lumber Stack + Boatyard Crane Hoist
	var lum_p := Vector3(71.0, 0.0, 64.0)
	for li in range(3):
		_mats.add_textured_box(g, "LumberTier_%d" % li, lum_p + Vector3(0.0, 0.24 + float(li) * 0.44, 0.0), Vector3(4.2 - float(li) * 0.35, 0.40, 1.8), "wood_planks_oak", 2.0, Color(0.95, 0.90, 0.82), true, LAYER_SOLID)
	_record_audit("prop_shipyard_lumber", "prop", lum_p, Vector3(4.2, 1.4, 1.8), 0.0, g)

	var ec_p := Vector3(66.5, 0.0, 72.0)
	_mats.add_textured_box(g, "EastCranePlinth", ec_p + Vector3(0.0, 0.25, 0.0), Vector3(1.0, 0.50, 1.0), "stone_foundation", 2.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "EastCraneMast", ec_p + Vector3(0.0, 0.50, 0.0), 0.20, 4.0, "timber_beam_dark", 8, 2.0, Color.WHITE, true, LAYER_SOLID)
	var ec_boom := _mats.add_rotated_textured_box(g, "EastCraneBoom", ec_p + Vector3(-1.2, 4.2, 0.0), Vector3(3.4, 0.24, 0.24), 0.0, "timber_beam_dark", 2.0, Color.WHITE, false, LAYER_SOLID)
	ec_boom.rotation_degrees.z = 16.0
	R27Props3D.add_3d_crane_hoist(g, _mats, "EastCraneHoist3D", ec_p + Vector3(-2.4, 2.2, 0.0), 2.35)
	_record_audit("prop_east_shipyard_crane", "prop", ec_p, Vector3(1.0, 4.5, 1.0), 0.0, g)

	for bi in range(2):
		var bp := Vector3(52.0 + float(bi) * 21.5, 0.0, 84.2)
		_add_bench(g, "EastSeawallBench_%d" % bi, bp, 0.0)
	R27Props3D.add_3d_anchor_rope(g, _mats, "EastSeawallAnchor3D", Vector3(76.5, 0.0, 84.4), 1.10, 25.0)
	R27Props3D.add_3d_fish_barrel(g, _mats, "EastSeawallBarrel3D", Vector3(49.0, 0.0, 84.4), 1.05, -20.0, true)

	# Rich Shipyard Clutter (02 blemish fix: coiled ropes, sawhorse workbenches, tar barrels, drying sails, fish/tackle stall, capstans!)
	for rpos in [Vector3(52.5, 0.0, 71.2), Vector3(63.6, 0.0, 71.0), Vector3(75.5, 0.0, 70.8)]:
		R27Props3D.add_3d_anchor_rope(g, _mats, "ShipyardRope_%.0f_%.0f" % [rpos.x, rpos.z], rpos, 1.05, rpos.x * 13.0)
	for bpos in [Vector3(53.5, 0.0, 60.5), Vector3(64.2, 0.0, 60.2), Vector3(74.8, 0.0, 67.8), Vector3(76.2, 0.0, 68.4)]:
		R27Props3D.add_3d_fish_barrel(g, _mats, "ShipyardTarBarrel_%.0f_%.0f" % [bpos.x, bpos.z], bpos, 1.02, bpos.z * 9.0, false)
	for cap_x in [57.5, 62.5, 70.5]:
		_mats.add_cylinder_pillar(g, "ShipyardCapstan_%.1f" % cap_x, Vector3(cap_x, 0.0, 84.6), 0.36, 0.95, "wood_oak_furniture", 8, 1.6, Color(0.86, 0.82, 0.76), true, LAYER_SOLID)
	# Sawhorse Shipwright Workbench
	var wb_p := Vector3(65.0, 0.0, 66.2)
	_mats.add_textured_box(g, "ShipyardWorkbenchTop", wb_p + Vector3(0.0, 0.84, 0.0), Vector3(2.8, 0.14, 1.05), "wood_planks_oak", 2.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "ShipyardWorkbenchLegL", wb_p + Vector3(-1.05, 0.40, 0.0), Vector3(0.24, 0.80, 0.85), "timber_beam_dark", 1.5, Color.WHITE, false, LAYER_SOLID)
	_mats.add_textured_box(g, "ShipyardWorkbenchLegR", wb_p + Vector3( 1.05, 0.40, 0.0), Vector3(0.24, 0.80, 0.85), "timber_beam_dark", 1.5, Color.WHITE, false, LAYER_SOLID)
	_record_audit("prop_shipyard_workbench", "prop", wb_p, Vector3(2.8, 0.95, 1.05), 0.0, g)
	# 2 Timber Sail-Drying Racks with draped billowed cream canvas
	for sdr in [
		{"name": "SailDryRack_W", "pos": Vector3(47.8, 0.0, 61.5), "yaw": 24.0},
		{"name": "SailDryRack_E", "pos": Vector3(79.5, 0.0, 62.5), "yaw": -18.0},
	]:
		var srp := sdr["pos"] as Vector3
		var srname := str(sdr["name"])
		var srn := Node3D.new()
		srn.name = srname
		srn.position = srp
		srn.rotation_degrees.y = float(sdr["yaw"])
		g.add_child(srn)
		for sx: float in [-1.8, 1.8]:
			_mats.add_cylinder_pillar(srn, "Post_%.1f" % sx, Vector3(sx, 0.0, 0.0), 0.12, 3.60, "timber_beam_dark", 6, 1.8, Color.WHITE, true, LAYER_SOLID)
		_mats.add_textured_box(srn, "CrossBar", Vector3(0.0, 3.45, 0.0), Vector3(4.0, 0.16, 0.16), "timber_beam_dark", 2.0, Color.WHITE, true, LAYER_SOLID)
		_mats.add_textured_box(srn, "DryingSailCloth", Vector3(0.0, 2.05, 0.14), Vector3(3.3, 2.55, 0.08), "sail_cloth_cream", 1.8, Color(1.02, 0.99, 0.93), true, LAYER_SOLID)
		_record_audit("prop_" + srname.to_lower(), "prop", srp, Vector3(4.0, 3.6, 0.8), 0.0, srn)
	# East Shipyard Tackle & Fish Stall at (84.6, 0.0, 62.8)
	var ts_p := Vector3(84.6, 0.0, 62.8)
	_mats.add_textured_box(g, "TackleStallCounter", ts_p + Vector3(0.0, 0.45, 0.0), Vector3(3.4, 0.90, 1.05), "wood_oak_furniture", 2.0, Color.WHITE, true, LAYER_SOLID)
	for sx: float in [-1.6, 1.6]:
		_mats.add_cylinder_pillar(g, "TackleStallPost_%.1f" % sx, ts_p + Vector3(sx, 0.0, -0.45), 0.10, 2.90, "timber_beam_dark", 6, 1.5, Color.WHITE, true, LAYER_SOLID)
	var ts_awn := _mats.add_rotated_textured_box(g, "TackleStallAwning", ts_p + Vector3(0.0, 2.95, 0.25), Vector3(4.0, 0.08, 1.75), 0.0, "awning_teal_gold", 2.0, Color.WHITE, false, LAYER_SOLID, true)
	ts_awn.rotation_degrees.x = 22.0
	R27Props3D.add_3d_food_feast(g, _mats, "TackleStallFishFood3D", ts_p + Vector3(-0.5, 0.90, 0.0), 0.95, 0.0)
	R27Props3D.add_3d_anchor_rope(g, _mats, "TackleStallRope3D", ts_p + Vector3(1.1, 0.0, 0.8), 0.95, 18.0)
	_record_audit("stall_east_shipyard_tackle", "stall", ts_p, Vector3(3.8, 3.1, 2.0), 0.0, g)

	# 2 Extra Tall-Masted Cargo Schooners moored south of the East Maritime Seawall
	for sc_spec in [
		{"name": "EastCargoSchooner_W", "pos": Vector3(54.0, WATER_Y + 0.24, 92.2), "yaw": 84.0,  "phase": 1.1, "scale": 1.24},
		{"name": "EastCargoSchooner_E", "pos": Vector3(70.5, WATER_Y + 0.24, 92.8), "yaw": 92.0,  "phase": 3.4, "scale": 1.30},
	]:
		var bnode := _build_pixel_sailboat(g, str(sc_spec["name"]), sc_spec["pos"] as Vector3, float(sc_spec["yaw"]), float(sc_spec["scale"]), true)
		_sailboats.append({
			"node": bnode,
			"base_pos": sc_spec["pos"] as Vector3,
			"base_yaw": float(sc_spec["yaw"]),
			"phase": float(sc_spec["phase"]),
		})

	# 4. Wide Stone Breakwater Pier leading to Iconic 19m Stone Lighthouse at (86.0, 0.0, 92.0)
	_mats.add_textured_box(g, "LighthouseBreakwaterDeck", Vector3(86.0, -1.40, 92.5), Vector3(13.0, 2.80, 13.0), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_mats.add_textured_box(g, "LighthouseBreakwaterWallS", Vector3(86.0, -1.40, 99.15), Vector3(13.2, 2.75, 0.45), "water_stone_moss", 3.5, Color.WHITE, true, LAYER_SOLID)
	_add_guardrail_run(g, "BreakwaterRail_W", Vector3(79.7, 0.0, 86.0), Vector3(79.7, 0.0, 98.8), "water_stone_moss", 0.96, false)
	_add_guardrail_run(g, "BreakwaterRail_S", Vector3(79.7, 0.0, 98.8), Vector3(92.3, 0.0, 98.8), "water_stone_moss", 0.96, false)
	_add_guardrail_run(g, "BreakwaterRail_E", Vector3(92.3, 0.0, 86.0), Vector3(92.3, 0.0, 98.8), "water_stone_moss", 0.96, false)

	_add_river_boulder(g, "BreakwaterArmor_SW", Vector3(78.0, -1.35, 98.2), Vector3(1.15, 1.25, 1.15),  14.0, true, 0.25)
	_add_river_boulder(g, "BreakwaterArmor_SE", Vector3(94.2, -1.25, 97.6), Vector3(1.20, 1.30, 1.10), -36.0, true, 0.25)
	_add_river_boulder(g, "BreakwaterArmor_E",  Vector3(94.4, -1.35, 90.0), Vector3(1.05, 1.15, 1.05),  55.0, false, 0.25)
	_add_river_boulder(g, "BreakwaterArmor_NE", Vector3(94.6, -1.45, 86.2), Vector3(0.95, 1.05, 0.95), -20.0, false, 0.20)

	# 19m-Tall East Harbor Stone Lighthouse centered at (86.0, 0.0, 92.0)
	var lp := Vector3(86.0, 0.0, 92.0)
	_mats.add_cylinder_pillar(g, "LighthousePlinth", lp, 3.85, 1.50, "stone_foundation", 8, 3.5, Color.WHITE, true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "LighthouseTier1_Stone",   lp + Vector3(0.0,  1.50, 0.0), 3.30, 3.20, "stone_foundation", 8, 3.5, Color.WHITE, true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "LighthouseTier2_Plaster", lp + Vector3(0.0,  4.70, 0.0), 2.95, 3.10, "plaster_timber_cream", 8, 3.5, Color(1.04, 1.0, 0.94), true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "LighthouseTier3_Stone",   lp + Vector3(0.0,  7.80, 0.0), 2.65, 3.00, "stone_foundation", 8, 3.2, Color.WHITE, true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "LighthouseTier4_Plaster", lp + Vector3(0.0, 10.80, 0.0), 2.38, 2.80, "plaster_timber_cream", 8, 3.0, Color(1.04, 1.0, 0.94), true, LAYER_SOLID)

	# Corbel Gallery Deck + Wrought-Iron Gallery Railing at Y=13.6..14.6m
	_mats.add_cylinder_pillar(g, "LighthouseGalleryCorbel", lp + Vector3(0.0, 13.50, 0.0), 2.88, 0.52, "curb_stone", 8, 2.8, Color(0.96, 0.94, 0.90), false, LAYER_SOLID)
	var gal_r := 2.75
	for gi in range(8):
		var a0 := float(gi) * TAU / 8.0
		var a_mid := (float(gi) + 0.5) * TAU / 8.0
		_mats.add_rotated_textured_box(g, "LighthouseGalPost_%d" % gi, lp + Vector3(cos(a0) * gal_r, 14.52, sin(a0) * gal_r), Vector3(0.12, 1.00, 0.12), -rad_to_deg(a0), "timber_beam_dark", 1.5, Color(0.28, 0.30, 0.34), false, LAYER_SOLID)
		var seg_l := (TAU * gal_r / 8.0) * 1.08
		_mats.add_rotated_textured_box(g, "LighthouseGalRail_%d" % gi, lp + Vector3(cos(a_mid) * gal_r, 14.96, sin(a_mid) * gal_r), Vector3(0.10, 0.12, seg_l), -rad_to_deg(a_mid), "timber_beam_dark", 1.5, Color(0.28, 0.30, 0.34), false, LAYER_SOLID)

	# Glowing Warm-Amber Lantern Room (Y=14.0..16.2m) + Conical Turret Spire reaching ~20m
	_mats.add_cylinder_pillar(g, "LighthouseLanternCore", lp + Vector3(0.0, 14.02, 0.0), 1.62, 2.15, "window_warm_leaded", 8, 2.0, Color(1.08, 0.94, 0.62), false, LAYER_SOLID)
	for li in range(8):
		var la := float(li) * TAU / 8.0
		_mats.add_rotated_textured_box(g, "LighthouseLanternMullion_%d" % li, lp + Vector3(cos(la) * 1.66, 15.10, sin(la) * 1.66), Vector3(0.14, 2.20, 0.14), -rad_to_deg(la), "timber_beam_dark", 1.5, Color(0.28, 0.30, 0.34), false, LAYER_SOLID)
	R27Props3D.add_3d_conical_turret(g, _mats, "LighthouseConicalCap", lp + Vector3(0.0, 16.05, 0.0), Vector3(1.06, 1.08, 1.06), 22.5, "roof_terracotta", Color(1.02, 0.94, 0.88))

	# Lighthouse Arched Entry Door facing West onto the Breakwater Pier + Slit Windows
	_mats.add_panel_box(g, "LighthouseDoorW", lp + Vector3(-3.34, 1.35, 0.0), Vector3(0.18, 2.40, 1.55), "door_oak_arched", 1.55, 2.40, Color.WHITE, 0.0, false, LAYER_SOLID)
	for wy in [6.2, 9.3, 12.2]:
		_mats.add_panel_box(g, "LighthouseSlitW_%.1f" % wy, lp + Vector3(-2.65, wy, 0.0), Vector3(0.18, 1.35, 0.72), "window_warm_leaded", 0.72, 1.35, Color(1.08, 1.0, 0.88), 0.35, false, LAYER_SOLID)
		_mats.add_panel_box(g, "LighthouseSlitS_%.1f" % wy, lp + Vector3(0.0, wy, 2.65), Vector3(0.72, 1.35, 0.18), "window_warm_leaded", 0.72, 1.35, Color(1.08, 1.0, 0.88), 0.35, false, LAYER_SOLID)

	var beacon := OmniLight3D.new()
	beacon.name = "LighthouseBeaconOmni"
	beacon.position = lp + Vector3(0.0, 15.10, 0.0)
	beacon.light_color = Color("#FFCC70")
	beacon.light_energy = 3.8
	beacon.omni_range = 32.0
	beacon.omni_attenuation = 1.15
	beacon.shadow_enabled = false
	g.add_child(beacon)
	_lantern_lights.append({"light": beacon, "base_energy": 3.8, "phase": 0.5})
	_record_audit("landmark_east_lighthouse", "landmark", lp, Vector3(7.7, 20.4, 7.7), 0.0, g)

	# East Maritime Perimeter Trees & Lamps
	_add_pine_tree(g, "EastSeawallPine_NW", Vector3(46.2, 0.0, 56.5), 1.08, -22.0, false, Color(0.42, 0.66, 0.38))
	_add_pine_tree(g, "EastSeawallPine_NE", Vector3(88.8, 0.0, 57.5), 1.02,  30.0, true,  Color(0.46, 0.70, 0.40))
	for lpos in [Vector3(53.0, 0.0, 74.0), Vector3(68.0, 0.0, 84.2), Vector3(79.8, 0.0, 84.2), Vector3(81.0, 0.0, 96.5)]:
		_add_harbor_lantern(g, "EastMaritimeLamp_%.0f_%.0f" % [lpos.x, lpos.z], lpos, 1.30, 9.5, lpos.x * 0.2)


func _build_east_customs_port_and_cape_fort() -> void:
	var g := _make_group("Tier0_EastCustomsPortAndCapeFort")

	# 1. Harbor Canal Stone Arch Bridge (X in [92.0, 102.0], Z in [74.0, 82.0], Y=0.0, flush at X=92!)
	_mats.add_textured_box(g, "HarborCanalBridgeDeck", Vector3(97.0, -0.22, 78.0), Vector3(10.0, 0.44, 8.0), "cobble_street", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	for sgn_z: float in [-1.0, 1.0]:
		var rz := 78.0 + sgn_z * 3.84
		_mats.add_textured_box(g, "CanalBridgeParapet_%.0f" % sgn_z, Vector3(97.0, 0.50, rz), Vector3(10.0, 1.00, 0.32), "stone_foundation", 3.5, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
		_mats.add_textured_box(g, "CanalBridgeKeystone_%.0f" % sgn_z, Vector3(97.0, -0.95, rz), Vector3(1.8, 1.80, 0.46), "curb_stone", 2.2, Color.WHITE, false, LAYER_SOLID)
		for bx: float in [92.35, 101.65]:
			_mats.add_textured_box(g, "CanalBridgeBollard_%.1f_%.0f" % [bx, sgn_z], Vector3(bx, 0.65, rz), Vector3(0.55, 1.30, 0.55), "curb_stone", 2.0, Color.WHITE, true, LAYER_SOLID)
	for ax: float in [92.8, 101.2]:
		_mats.add_textured_box(g, "CanalBridgeAbut_%.1f" % ax, Vector3(ax, -1.59, 78.0), Vector3(1.10, 2.42, 8.2), "water_stone_moss", 3.5, Color.WHITE, true, LAYER_SOLID)
	_add_harbor_lantern(g, "CanalBridgeLampW", Vector3(92.4, 0.0, 74.4), 1.35, 9.5, 0.5)
	_add_harbor_lantern(g, "CanalBridgeLampE", Vector3(101.6, 0.0, 81.6), 1.35, 9.5, 1.6)
	_record_audit("bridge_harbor_canal", "landmark", Vector3(97.0, 0.0, 78.0), Vector3(10.0, 1.4, 8.0), 0.0, g)

	# 2. East Customs Port & Seafood Bazaar Plateau (X in [102.0, 156.0], Z in [60.0, 124.0], Y=0.0)
	_mats.add_textured_box(g, "EastCustomsPortDeck", Vector3(129.0, -1.40, 92.0), Vector3(54.0, 2.80, 64.0), "plaza_flagstone", 5.0, Color.WHITE, true, LAYER_WALKABLE)
	_mats.add_textured_box(g, "EastCustomsRimN", Vector3(129.0, -1.40, 59.9), Vector3(54.2, 2.75, 0.45), "water_stone_moss", 3.5, Color.WHITE, false, LAYER_SOLID)
	_mats.add_textured_box(g, "EastCustomsRimS", Vector3(129.0, -1.40, 124.1), Vector3(54.2, 2.75, 0.45), "water_stone_moss", 3.5, Color.WHITE, false, LAYER_SOLID)
	_mats.add_textured_box(g, "EastCustomsRimW", Vector3(101.9, -1.40, 92.0), Vector3(0.45, 2.75, 64.4), "water_stone_moss", 3.5, Color.WHITE, false, LAYER_SOLID)
	_mats.add_textured_box(g, "EastCustomsRimE", Vector3(156.1, -1.40, 92.0), Vector3(0.45, 2.75, 64.4), "water_stone_moss", 3.5, Color.WHITE, false, LAYER_SOLID)

	_add_shore_slope(g, "ShoreSlope_CustomsN", Vector3(128.5, -1.65, 58.6), Vector3(53.4, 0.42, 3.6), Vector3(-34.0, 0.0, 0.0))
	_add_shore_slope(g, "ShoreSlope_CustomsS", Vector3(121.0, -1.65, 125.4), Vector3(38.0, 0.42, 3.6), Vector3( 34.0, 0.0, 0.0))
	_add_shore_slope(g, "ShoreSlope_CustomsE", Vector3(157.65, -1.65, 92.0), Vector3(3.6, 0.42, 63.8), Vector3(0.0, 0.0, -34.0))

	# Cobblestone Port & Bazaar Avenues (clear paths connecting Canal Bridge, East Coastal Stair (116,0,64), KEY_9 (116,0,88), Bazaar (124,0,96), Causeway (146,0,124)!)
	for cm in [
		["CustomsCob_MainEW",     Vector3(124.5, 0.014, 79.5),   Vector3(45.0, 0.028, 7.6)],
		["CustomsCob_StairApron", Vector3(114.0, 0.014, 69.1),   Vector3( 9.5, 0.028, 13.2)],
		["CustomsCob_BazaarNS",   Vector3(123.5, 0.014, 103.55), Vector3(15.0, 0.028, 40.5)],
		["CustomsCob_CapeWalk",   Vector3(139.5, 0.014, 118.0),  Vector3(17.0, 0.028, 7.2)],
	]:
		var ca := cm as Array
		var m := _mats.add_textured_box(g, str(ca[0]), ca[1] as Vector3, ca[2] as Vector3, "cobble_street", 4.0, Color(0.96, 0.94, 0.90), false, LAYER_WALKABLE)
		_mats.set_node_cast_shadow(m, false)

	# Guardrails (open at Canal Bridge Z=74..82 on W, East Coastal Stair X=112.5..119.5 on N, Bazaar Pier X=121.8..126.2 on S, Outer Cape Causeway X=142.8..149.2 on S!)
	_add_guardrail_run(g, "CustomsRail_NW", Vector3(102.4, 0.0, 60.4), Vector3(112.5, 0.0, 60.4), "water_stone_moss", 0.98, false)
	_add_guardrail_run(g, "CustomsRail_NE", Vector3(119.5, 0.0, 60.4), Vector3(155.6, 0.0, 60.4), "water_stone_moss", 0.98, false)
	_add_guardrail_run(g, "CustomsRail_E",  Vector3(155.6, 0.0, 60.4), Vector3(155.6, 0.0, 123.6), "water_stone_moss", 0.98, false)
	_add_guardrail_run(g, "CustomsRail_WN", Vector3(102.4, 0.0, 60.4), Vector3(102.4, 0.0, 73.8), "timber_beam_dark", 0.94, false)
	_add_guardrail_run(g, "CustomsRail_WS", Vector3(102.4, 0.0, 82.2), Vector3(102.4, 0.0, 123.6), "timber_beam_dark", 0.94, true)
	_add_guardrail_run(g, "CustomsRail_S1", Vector3(102.4, 0.0, 123.6), Vector3(121.8, 0.0, 123.6), "timber_beam_dark", 0.94, true)
	_add_guardrail_run(g, "CustomsRail_S2", Vector3(126.2, 0.0, 123.6), Vector3(142.8, 0.0, 123.6), "timber_beam_dark", 0.94, true)
	_add_guardrail_run(g, "CustomsRail_S3", Vector3(149.2, 0.0, 123.6), Vector3(155.6, 0.0, 123.6), "timber_beam_dark", 0.94, false)

	# 3. Maritime Customs Hall at (122.0, 0.0, 72.5) (facing South onto CustomsBoulevard; north apron clear for (116,0,64) stair!)
	var ch_p := Vector3(122.0, 0.0, 72.5)
	_mats.add_textured_box(g, "CustomsHallPlinth", ch_p + Vector3(0.0, 0.50, 0.0), Vector3(11.0, 1.00, 6.4), "stone_foundation", 4.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "CustomsHallBody1F", ch_p + Vector3(0.0, 2.50, 0.0), Vector3(10.6, 3.00, 6.0), "plaster_sage_trim", 4.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "CustomsHallBody2F", ch_p + Vector3(0.0, 5.10, 0.0), Vector3(10.8, 2.20, 6.2), "plaster_timber_cream", 5.2, Color.WHITE, true, LAYER_SOLID)
	_mats.add_sloped_roof(g, "CustomsHallRoof",    ch_p + Vector3(0.0, 6.20, 0.0), 11.6, 7.0, 2.50, 0.0, "roof_slate_blue", 2.2, Color.WHITE, true, false, "plaster_timber_cream")
	R27Props3D.add_3d_roof_dormer(g, _mats, "CustomsDormerL3D", ch_p + Vector3(-2.6, 6.80, 1.85), 0.0, 1.0, "roof_slate_blue", "plaster_timber_cream")
	R27Props3D.add_3d_roof_dormer(g, _mats, "CustomsDormerR3D", ch_p + Vector3( 2.6, 6.80, 1.85), 0.0, 1.0, "roof_slate_blue", "plaster_timber_cream")
	_mats.add_panel_box(g, "CustomsDoorS", ch_p + Vector3(-2.2, 1.35, 3.04), Vector3(1.65, 2.55, 0.16), "door_oak_arched", 1.65, 2.55, Color.WHITE, 0.0, false, LAYER_SOLID)
	for wx: float in [-2.4, 0.4, 3.0]:
		_mats.add_panel_box(g, "CustomsWin2F_%.1f" % wx, ch_p + Vector3(wx, 5.10, 3.14), Vector3(1.85, 1.40, 0.16), "window_warm_leaded", 1.85, 1.40, Color(1.06, 1.0, 0.92), 0.25, false, LAYER_SOLID)
	_mats.add_panel_box(g, "CustomsWin1F_E", ch_p + Vector3(2.4, 2.20, 3.04), Vector3(2.10, 1.50, 0.16), "window_warm_leaded", 2.10, 1.50, Color(1.06, 1.0, 0.92), 0.25, false, LAYER_SOLID)
	R27Props3D.add_3d_pennant_banner(g, _mats, "CustomsBanner3D", ch_p + Vector3(-5.36, 4.2, 1.8), 0.85, 1.55, -90.0, "teal_festival", true)
	for c_off in [Vector3(-4.2, 0.0, 4.0), Vector3(4.2, 0.0, 4.0)]:
		_mats.add_textured_box(g, "CustomsCargoCrate_%.0f" % c_off.x, ch_p + c_off + Vector3(0.0, 0.44, 0.0), Vector3(0.92, 0.88, 0.92), "market_fruit_crates", 1.8, Color.WHITE, true, LAYER_SOLID)
	_record_audit("bld_maritime_customs_hall", "building", ch_p, Vector3(11.0, 8.7, 6.4), 0.0, g)

	# Maritime Cargo Warehouse East at (142.0, 0.0, 88.0)
	var wh_p := Vector3(142.0, 0.0, 88.0)
	_mats.add_textured_box(g, "EastWarehousePlinth", wh_p + Vector3(0.0, 0.45, 0.0), Vector3(9.4, 0.90, 7.6), "stone_foundation", 3.5, Color.WHITE, true, LAYER_SOLID)
	_mats.add_textured_box(g, "EastWarehouseBody",   wh_p + Vector3(0.0, 2.55, 0.0), Vector3(9.2, 3.30, 7.4), "plaster_warm_ochre", 4.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_sloped_roof(g, "EastWarehouseRoof",    wh_p + Vector3(0.0, 4.20, 0.0), 10.0, 8.2, 2.35, 0.0, "roof_terracotta", 2.2, Color.WHITE, false, false, "plaster_timber_cream")
	_mats.add_panel_box(g, "EastWarehouseDoorW", wh_p + Vector3(-4.64, 1.50, 0.0), Vector3(0.18, 2.90, 2.60), "door_oak_arched", 2.60, 2.90, Color.WHITE, 0.0, false, LAYER_SOLID)
	_record_audit("bld_east_cargo_warehouse", "building", wh_p, Vector3(9.4, 6.6, 7.6), 0.0, g)

	# 4. Open-Air Seafood Bazaar Courtyard framing (124.0, 0.0, 96.0) (wide 12m center lane clear!)
	for sb_spec in [
		{"name": "BazaarStall_NW", "pos": Vector3(114.2, 0.0,  92.5), "yaw":  90.0, "awning": "awning_blue_cream"},
		{"name": "BazaarStall_SW", "pos": Vector3(114.2, 0.0, 103.5), "yaw":  90.0, "awning": "awning_red_cream"},
		{"name": "BazaarStall_NE", "pos": Vector3(133.5, 0.0,  92.5), "yaw": -90.0, "awning": "awning_teal_gold"},
		{"name": "BazaarStall_SE", "pos": Vector3(133.5, 0.0, 103.5), "yaw": -90.0, "awning": "awning_blue_cream"},
	]:
		var bs_p := sb_spec["pos"] as Vector3
		var bs_n := str(sb_spec["name"])
		var bsn := Node3D.new()
		bsn.name = bs_n
		bsn.position = bs_p
		bsn.rotation_degrees.y = float(sb_spec["yaw"])
		g.add_child(bsn)
		_mats.add_textured_box(bsn, "Counter", Vector3(0.0, 0.45, 0.0), Vector3(3.8, 0.90, 1.05), "market_fruit_crates", 2.2, Color.WHITE, true, LAYER_SOLID)
		for sx: float in [-1.7, 1.7]:
			_mats.add_cylinder_pillar(bsn, "Post_%.1f" % sx, Vector3(sx, 0.0, -0.45), 0.10, 2.95, "timber_beam_dark", 6, 1.5, Color.WHITE, true, LAYER_SOLID)
		var bawn := _mats.add_rotated_textured_box(bsn, "Awning", Vector3(0.0, 3.00, 0.30), Vector3(4.3, 0.08, 1.80), 0.0, str(sb_spec["awning"]), 2.0, Color.WHITE, false, LAYER_SOLID, true)
		bawn.rotation_degrees.x = 22.0
		R27Props3D.add_3d_food_feast(bsn, _mats, "Food3D", Vector3(-0.4, 0.90, 0.0), 0.95, 0.0)
		R27Props3D.add_3d_fish_barrel(bsn, _mats, "Barrel3D", Vector3(1.5, 0.0, 0.9), 0.95, 15.0, true)
		_record_audit("stall_" + bs_n.to_lower(), "stall", bs_p, Vector3(4.0, 3.1, 2.0), 0.0, bsn)

	# East Bazaar Cargo Pier (X=124.0, Z in [123.8, 134.5]) + Moored Lugger
	_mats.add_textured_box(g, "BazaarPierDeck", Vector3(124.0, -0.14, 129.25), Vector3(4.4, 0.28, 10.5), "harbor_wood_pier", 3.0, Color.WHITE, true, LAYER_WALKABLE)
	for pi in range(4):
		var pz := lerpf(125.0, 134.0, float(pi) / 3.0)
		_mats.add_cylinder_pillar(g, "BazaarPierPileL_%d" % pi, Vector3(122.05, -2.90, pz), 0.18, 3.25, "timber_beam_dark", 8, 2.0, Color.WHITE, false, LAYER_SOLID)
		_mats.add_cylinder_pillar(g, "BazaarPierPileR_%d" % pi, Vector3(125.95, -2.90, pz), 0.18, 3.25, "timber_beam_dark", 8, 2.0, Color.WHITE, false, LAYER_SOLID)
	_mats.add_world_collider_box(g, "BazaarPierGuardL", Vector3(121.8, 0.85, 129.25), Vector3(0.24, 1.7, 10.5), 0.0, LAYER_SOLID | LAYER_GUARDRAIL)
	_mats.add_world_collider_box(g, "BazaarPierGuardR", Vector3(126.2, 0.85, 129.25), Vector3(0.24, 1.7, 10.5), 0.0, LAYER_SOLID | LAYER_GUARDRAIL)
	_mats.add_world_collider_box(g, "BazaarPierGuardTip", Vector3(124.0, 0.85, 134.5), Vector3(4.4, 1.7, 0.28), 0.0, LAYER_SOLID | LAYER_GUARDRAIL)
	var east_lugger := _build_pixel_sailboat(g, "EastBazaarLugger", Vector3(114.5, WATER_Y + 0.24, 133.0), -34.0, 1.15, true)
	_sailboats.append({"node": east_lugger, "base_pos": Vector3(114.5, WATER_Y + 0.24, 133.0), "base_yaw": -34.0, "phase": 1.8})

	# 5. Outer Cape Fortified Watchtower & Signal Brazier at (146.0, 0.0, 132.0)
	_mats.add_textured_box(g, "OuterCapeCauseway", Vector3(146.0, -1.40, 126.0), Vector3(6.4, 2.80, 4.0), "plaza_flagstone", 3.5, Color.WHITE, true, LAYER_WALKABLE)
	_add_guardrail_run(g, "OuterCapeCauseRail_W", Vector3(142.95, 0.0, 123.6), Vector3(142.95, 0.0, 128.0), "water_stone_moss", 0.96, false)
	_add_guardrail_run(g, "OuterCapeCauseRail_E", Vector3(149.05, 0.0, 123.6), Vector3(149.05, 0.0, 128.0), "water_stone_moss", 0.96, false)

	_mats.add_textured_box(g, "OuterCapeFortDeck", Vector3(147.0, -1.40, 137.0), Vector3(20.0, 2.80, 18.0), "plaza_flagstone", 4.0, Color.WHITE, true, LAYER_WALKABLE)
	_add_guardrail_run(g, "OuterCapeFortRail_NW", Vector3(137.3, 0.0, 128.3), Vector3(142.9, 0.0, 128.3), "water_stone_moss", 1.05, false)
	_add_guardrail_run(g, "OuterCapeFortRail_NE", Vector3(149.1, 0.0, 128.3), Vector3(156.7, 0.0, 128.3), "water_stone_moss", 1.05, false)
	_add_guardrail_run(g, "OuterCapeFortRail_W",  Vector3(137.3, 0.0, 128.3), Vector3(137.3, 0.0, 145.7), "water_stone_moss", 1.05, false)
	_add_guardrail_run(g, "OuterCapeFortRail_S",  Vector3(137.3, 0.0, 145.7), Vector3(156.7, 0.0, 145.7), "water_stone_moss", 1.05, false)
	_add_guardrail_run(g, "OuterCapeFortRail_E",  Vector3(156.7, 0.0, 128.3), Vector3(156.7, 0.0, 145.7), "water_stone_moss", 1.05, false)
	_add_river_boulder(g, "OuterCapeBoulder_SW", Vector3(135.4, -1.25, 145.2), Vector3(1.25, 1.35, 1.20), 22.0, true, 0.25)
	_add_river_boulder(g, "OuterCapeBoulder_SE", Vector3(158.2, -1.25, 145.0), Vector3(1.30, 1.40, 1.25), -40.0, true, 0.25)

	var ft_p := Vector3(147.8, 0.0, 137.5)
	_mats.add_cylinder_pillar(g, "CapeFortTowerBase",  ft_p, 3.65, 4.80, "stone_foundation", 8, 3.8, Color.WHITE, true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "CapeFortTowerShaft", ft_p + Vector3(0.0, 4.80, 0.0), 3.10, 6.20, "stone_foundation", 8, 3.6, Color(0.95, 0.93, 0.90), true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "CapeFortTowerCorbel",ft_p + Vector3(0.0, 10.90, 0.0), 3.45, 0.65, "curb_stone", 8, 3.0, Color.WHITE, false, LAYER_SOLID)
	for mi in range(8):
		var ma := float(mi) * TAU / 8.0
		_mats.add_rotated_textured_box(g, "CapeFortMerlon_%d" % mi, ft_p + Vector3(cos(ma) * 3.22, 11.95, sin(ma) * 3.22), Vector3(0.55, 0.85, 0.95), -rad_to_deg(ma), "stone_foundation", 2.0, Color.WHITE, false, LAYER_SOLID)
	R27Props3D.add_3d_conical_turret(g, _mats, "CapeFortConicalRoof", ft_p + Vector3(0.0, 11.55, 0.0), Vector3(1.35, 1.25, 1.35), 22.5, "roof_slate_blue", Color.WHITE)
	_mats.add_panel_box(g, "CapeFortDoorNW", ft_p + Vector3(-2.85, 1.30, -1.65), Vector3(0.18, 2.40, 1.45), "door_oak_arched", 1.45, 2.40, Color.WHITE, 0.0, false, LAYER_SOLID)
	R27Props3D.add_3d_pennant_banner(g, _mats, "CapeFortBanner3D", ft_p + Vector3(-3.2, 7.6, 0.0), 0.95, 1.70, -90.0, "crimson_gold", true)
	_record_audit("landmark_outer_cape_fort", "landmark", ft_p, Vector3(7.3, 17.0, 7.3), 0.0, g)

	# Glowing Iron Signal Brazier at (141.0, 0.0, 132.5)
	var bz_p := Vector3(141.0, 0.0, 132.5)
	_mats.add_cylinder_pillar(g, "CapeBrazierPedestal", bz_p, 0.88, 1.25, "stone_foundation", 8, 2.0, Color.WHITE, true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "CapeBrazierBowl",     bz_p + Vector3(0.0, 1.25, 0.0), 1.05, 0.42, "timber_beam_dark", 8, 1.8, Color(0.28, 0.30, 0.34), true, LAYER_SOLID)
	_mats.add_cylinder_pillar(g, "CapeBrazierEmbers",   bz_p + Vector3(0.0, 1.60, 0.0), 0.72, 0.55, "window_warm_leaded", 8, 1.5, Color(1.45, 0.90, 0.38), false, LAYER_SOLID)
	var bz_light := OmniLight3D.new()
	bz_light.name = "CapeBrazierLight"
	bz_light.position = bz_p + Vector3(0.0, 2.25, 0.0)
	bz_light.light_color = Color("#FFAE48")
	bz_light.light_energy = 3.2
	bz_light.omni_range = 24.0
	bz_light.shadow_enabled = false
	g.add_child(bz_light)
	_lantern_lights.append({"light": bz_light, "base_energy": 3.2, "phase": 1.1})
	_record_audit("prop_outer_cape_brazier", "prop", bz_p, Vector3(1.8, 2.2, 1.8), 0.0, g)

	_add_pine_tree(g, "CustomsPortPine_NW", Vector3(105.5, 0.0, 64.0), 1.05, 18.0, false, Color(0.42, 0.66, 0.38))
	_add_pine_tree(g, "CustomsPortPine_NE", Vector3(151.5, 0.0, 64.5), 1.08, -28.0, true, Color(0.46, 0.70, 0.40))
	_add_oak_tree(g, "CustomsPortOak_SE", Vector3(146.5, 0.0, 108.0), 2.6, 1.02, 30.0)
	for lpos in [
		Vector3(108.5, 0.0, 75.5), Vector3(120.5, 0.0, 65.5), Vector3(119.0, 0.0, 86.0),
		Vector3(129.0, 0.0, 86.0), Vector3(119.0, 0.0, 114.0), Vector3(141.5, 0.0, 121.0),
		Vector3(139.0, 0.0, 143.0),
	]:
		_add_harbor_lantern(g, "EastCustomsLamp_%.0f_%.0f" % [lpos.x, lpos.z], lpos, 1.32, 9.5, lpos.x * 0.15)


func _build_harbor_godrays() -> void:
	var g := _make_group("Tier0_HarborGodRays")
	var dir := SUN_RAY_DIR.normalized()
	for sd in [
		["GodRay_HarborQuay",         Vector3(-18.0, 21.0, 86.0), 34.0, 2.0, 5.5, 0.14],
		["GodRay_PlungeSpray",        Vector3( 18.0, 18.0, 78.0), 30.0, 1.8, 5.2, 0.16],
		["GodRay_WestFarmstead",      Vector3(-76.0, 22.0, 76.0), 32.0, 2.2, 5.8, 0.14],
		["GodRay_WestValleyWindmill", Vector3(-136.0, 24.0, 96.0), 34.0, 2.2, 5.8, 0.14],
		["GodRay_EastLighthouse",     Vector3( 72.0, 24.0, 92.0), 34.0, 2.2, 5.8, 0.14],
		["GodRay_EastCustomsBazaar",  Vector3(124.0, 24.0, 96.0), 34.0, 2.2, 5.8, 0.14],
	]:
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
	_mats.add_rotated_textured_box(parent, b_name + "_Base", mid + Vector3(0.0, 0.14, 0.0), Vector3(length, 0.28, 0.34), yaw, "stone_foundation", 3.0, Color.WHITE, false, LAYER_SOLID | LAYER_GUARDRAIL)
	_mats.add_rotated_textured_box(parent, b_name + "_Rail", mid + Vector3(0.0, height - 0.09, 0.0), Vector3(length, 0.18, 0.38), yaw, "plaza_flagstone", 3.0, Color(1.05, 1.03, 1.0), false, LAYER_SOLID | LAYER_GUARDRAIL)
	var n_posts := maxi(2, int(ceil(length / 2.6)) + 1)
	for i in range(n_posts):
		var t := float(i) / float(n_posts - 1)
		var pp := p0.lerp(p1, t)
		_mats.add_rotated_textured_box(parent, "%s_Post_%d" % [b_name, i], pp + Vector3(0.0, height * 0.5, 0.0), Vector3(0.28, height, 0.30), yaw, "stone_foundation", 2.0, Color.WHITE, false, LAYER_SOLID | LAYER_GUARDRAIL)
	_mats.add_world_collider_box(parent, b_name + "_Col", mid + Vector3(0.0, 1.15, 0.0), Vector3(length + 0.25, 2.3, 0.45), yaw, LAYER_SOLID | LAYER_GUARDRAIL)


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

	var rail := _mats.add_textured_box(parent, cname, mid, Vector3(0.30, rail_h + 0.20, maxf(0.3, slope_len - 0.15)), "stone_foundation", 3.0, Color.WHITE, true, LAYER_SOLID | LAYER_GUARDRAIL)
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
			"pos": Vector3(2.8, 0.0, 72.0),
			"yaw_deg": 180.0,
			"shop_id": "",
			"dialogue_id": "owen_harbor_talk",
			"line": "扩建后的南港大道宽敞吧！往西走石拱桥就是大片金色麦田农庄，往东走瀑布木桥直达造船坞和十九米灯塔！",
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
			"pos": Vector3(-16.0, 0.0, 86.2),
			"yaw_deg": 180.0,
			"shop_id": "",
			"dialogue_id": "harbor_angler_talk",
			"line": "新修的五座长栈桥一直伸到深海湾里，连远航大纵帆船都能在东港安全靠泊！",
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
			"line": "西岸麦田刚收的新麦跨过水车石拱桥就送到我们磨坊，每天磨出的面粉够全城吃呢！",
		},
		# 4 West Farmstead NPCs
		{
			"id": "farmstead_farmer",
			"char_key": "patron_a",
			"name": "老农夫托马斯",
			"name_zh": "老农夫托马斯",
			"role": "西岸麦田庄主",
			"service": "",
			"pos": Vector3(-65.0, 0.0, 68.5),
			"yaw_deg": 0.0,
			"shop_id": "",
			"dialogue_id": "farmstead_farmer_talk",
			"lines": ["今年河风温润，西岸三块金麦田穗子沉甸甸的！装上干草马车就能顺着石拱桥送进晨风镇。"],
		},
		{
			"id": "farmstead_hand",
			"char_key": "patron_b",
			"name": "麦田农工小杰",
			"name_zh": "麦田农工小杰",
			"role": "红顶谷仓管理员",
			"service": "",
			"pos": Vector3(-78.0, 0.0, 72.5),
			"yaw_deg": 90.0,
			"shop_id": "",
			"dialogue_id": "farmstead_hand_talk",
			"lines": ["红屋顶大谷仓里堆满了新打的麦束和饲料，站在旁边就能望见头顶的七孔高架石桥。"],
		},
		{
			"id": "farmstead_orchardist",
			"char_key": "villager_f",
			"name": "果园园丁莉莉",
			"name_zh": "果园园丁莉莉",
			"role": "苹果橡树园丁",
			"service": "",
			"pos": Vector3(-55.0, 0.0, 82.0),
			"yaw_deg": -90.0,
			"shop_id": "",
			"dialogue_id": "farmstead_orchard_talk",
			"lines": ["苹果树和老橡树底下摆了满满的果箱，每天清晨水车旁的风铃一响，果园里都是果香。"],
		},
		{
			"id": "farmstead_angler",
			"char_key": "patron_a",
			"name": "西河钓客贝克",
			"name_zh": "西河钓客贝克",
			"role": "西岸垂钓者",
			"service": "",
			"pos": Vector3(-68.0, 0.0, 100.8),
			"yaw_deg": 180.0,
			"shop_id": "",
			"dialogue_id": "farmstead_angler_talk",
			"lines": ["西河渔人栈桥的水最清了，顺着峡谷流下来的翡翠河水里经常有银鳟鱼跃出水面。"],
		},
		# 4 East Maritime & Lighthouse NPCs
		{
			"id": "east_shipwright",
			"char_key": "patron_b",
			"name": "船坞大工匠修斯",
			"name_zh": "船坞大工匠修斯",
			"role": "风铃造船坞主事",
			"service": "",
			"pos": Vector3(62.5, 0.0, 71.5),
			"yaw_deg": 180.0,
			"shop_id": "",
			"dialogue_id": "east_shipwright_talk",
			"lines": ["这具橡木龙骨和七对弧形船肋用的是北山冷杉和硬橡木，下水后能扛住最猛烈的远洋风浪！"],
		},
		{
			"id": "east_lighthouse_keeper",
			"char_key": "patron_a",
			"name": "灯塔守望者奥尔",
			"name_zh": "灯塔守望者奥尔",
			"role": "东港灯塔看守人",
			"service": "",
			"pos": Vector3(81.2, 0.0, 88.8),
			"yaw_deg": -45.0,
			"shop_id": "",
			"dialogue_id": "east_keeper_talk",
			"lines": ["这座十九米高的条纹石灯塔日夜亮着暖琥珀灯火，方圆十里海面上的商船都能认准晨风港的方向。"],
		},
		{
			"id": "east_dock_foreman",
			"char_key": "patron_b",
			"name": "东港副港监布莱恩",
			"name_zh": "东港副港监布莱恩",
			"role": "远洋货船调度官",
			"service": "",
			"pos": Vector3(68.0, 0.0, 82.0),
			"yaw_deg": 180.0,
			"shop_id": "",
			"dialogue_id": "east_foreman_talk",
			"lines": ["两艘双桅大纵帆船刚补满橡木桶装货，正等着潮位涨稳就起锚驶向南方的群岛呢！"],
		},
		{
			"id": "east_sailor_girl",
			"char_key": "villager_f",
			"name": "东港水手露娜",
			"name_zh": "东港水手露娜",
			"role": "瀑布木桥见习水手",
			"service": "",
			"pos": Vector3(47.2, 0.0, 76.5),
			"yaw_deg": -90.0,
			"shop_id": "",
			"dialogue_id": "east_sailor_talk",
			"lines": ["走过瀑布出水口那座六米宽木桥就是东港船坞啦，听着瀑布水雾轰鸣修船可真带劲！"],
		},
		# 3 West Windmill Valley & Vineyard NPCs
		{
			"id": "valley_miller",
			"char_key": "patron_a",
			"name": "西谷风车磨坊主霍华德",
			"name_zh": "西谷风车磨坊主霍华德",
			"role": "风车谷仓主事",
			"service": "",
			"pos": Vector3(-130.5, 0.0, 94.0),
			"yaw_deg": 90.0,
			"shop_id": "",
			"dialogue_id": "valley_miller_talk",
			"lines": ["穿过有顶木桥就能望见这座西谷大风车，九百余株金色麦穗把海风都染成了麦香！"],
		},
		{
			"id": "vineyard_vintner",
			"char_key": "villager_f",
			"name": "葡萄梯田酿酒师艾米莉",
			"name_zh": "葡萄梯田酿酒师艾米莉",
			"role": "梯田葡萄园园主",
			"service": "",
			"pos": Vector3(-136.5, 0.0, 76.5),
			"yaw_deg": 180.0,
			"shop_id": "",
			"dialogue_id": "vineyard_vintner_talk",
			"lines": ["阳光洒满西谷葡萄棚架，新酿的橡木桶金葡萄酒一半送往晨风大酒馆，一半运给东岸酒廊。"],
		},
		{
			"id": "west_sunset_sailor",
			"char_key": "patron_b",
			"name": "西湾守望水手迪恩",
			"name_zh": "西湾守望水手迪恩",
			"role": "日落长栈桥舵手",
			"service": "",
			"pos": Vector3(-126.0, 0.0, 128.5),
			"yaw_deg": 180.0,
			"shop_id": "",
			"dialogue_id": "west_sunset_sailor_talk",
			"lines": ["傍晚坐在西湾长栈桥边看三桅大帆船落锚，远山披着金雾，海天一色望不到边呢！"],
		},
		# 3 East Maritime Customs Port & Outer Cape Sea-Fortress NPCs
		{
			"id": "east_customs_officer",
			"char_key": "patron_b",
			"name": "海关检验官兰斯",
			"name_zh": "海关检验官兰斯",
			"role": "东港海事关务官",
			"service": "",
			"pos": Vector3(119.5, 0.0, 77.5),
			"yaw_deg": -90.0,
			"shop_id": "",
			"dialogue_id": "east_customs_talk",
			"lines": ["过八米宽海港石拱桥就是东港海事关署，南来北往的香料与丝绸货船都在这里清点入库。"],
		},
		{
			"id": "seafood_bazaar_vendor",
			"char_key": "villager_f",
			"name": "海鲜集市摊主玛丽",
			"name_zh": "海鲜集市摊主玛丽",
			"role": "东港海鲜集市店主",
			"service": "",
			"pos": Vector3(119.0, 0.0, 95.0),
			"yaw_deg": 90.0,
			"shop_id": "",
			"dialogue_id": "seafood_bazaar_talk",
			"lines": ["刚从南湾两艘三桅大商船卸下的龙虾与海贝还带着海风凉气，顺手带几串尝尝鲜吧！"],
		},
		{
			"id": "cape_fort_sentinel",
			"char_key": "guard_rain",
			"name": "海角堡垒哨兵格雷",
			"name_zh": "海角堡垒哨兵格雷",
			"role": "东岬要塞烽火卫兵",
			"service": "",
			"pos": Vector3(143.0, 0.0, 130.5),
			"yaw_deg": 0.0,
			"shop_id": "",
			"dialogue_id": "cape_fort_talk",
			"lines": ["东岬石堡和铁质烽火台守卫着晨风港外海航道，夜里与内港十九米灯塔遥相呼应。"],
		},
	]

	_interact_anchors = [
		{
			"id": "farmstead_harvest_ledger",
			"kind": "guild_lore",
			"name": "西岸麦田农庄收获簿",
			"label": "[E] 翻阅西岸麦田收获账簿",
			"pos": Vector3(-69.5, 0.0, 68.2),
			"radius": 2.6,
			"line": "账簿上写着：『西岸三片麦田丰收金穗四百六十余簇，配水车磨坊日产新麦粉，供应全城面包坊与船队。』",
		},
		{
			"id": "millrace_bridge_plaque",
			"kind": "guild_lore",
			"name": "水车石拱桥纪念铭文",
			"label": "[E] 查看水车石拱桥碑文",
			"pos": Vector3(-44.8, 0.0, 63.6),
			"radius": 2.6,
			"line": "石碑刻着：『水车石拱桥宽六米，东连十六叶水车磨坊，西通绿野农庄、红顶谷仓与河畔果园。』",
		},
		{
			"id": "east_drydock_blueprint",
			"kind": "guild_lore",
			"name": "东港造船坞纵帆船图纸",
			"label": "[E] 查看双桅纵帆船龙骨图纸",
			"pos": Vector3(58.0, 0.0, 70.6),
			"radius": 2.6,
			"line": "图纸标示：『晨风号双桅远洋纵帆船，橡木龙骨长十四米，配套东港船坞吊机与储木场精工打造。』",
		},
		{
			"id": "east_lighthouse_log",
			"kind": "summit_lore",
			"name": "东港十九米石灯塔航标志",
			"label": "[E] 查看东港石灯塔航标日志",
			"pos": Vector3(82.2, 0.0, 92.0),
			"radius": 2.8,
			"line": "灯塔日志记着：『八角石白条纹灯塔通高十九米余，琥珀航标灯守望整片翡翠海湾与进港白帆。』",
		},
		{
			"id": "valley_windmill_ledger",
			"kind": "guild_lore",
			"name": "西谷风车谷仓与葡萄园风物簿",
			"label": "[E] 查看西谷风车与葡萄园志",
			"pos": Vector3(-131.5, 0.0, 96.0),
			"radius": 2.6,
			"line": "记录写着：『西谷风车日夜碾磨九百簇金麦，北登石梯通往+12m西境商队驿城，南临葡萄梯田与日落栈桥。』",
		},
		{
			"id": "outer_cape_brazier_plaque",
			"kind": "summit_lore",
			"name": "东岬要塞烽火台铭牌",
			"label": "[E] 查看外海角要塞烽火台碑文",
			"pos": Vector3(141.0, 0.0, 130.5),
			"radius": 2.8,
			"line": "碑文刻着：『东岬石堡立于外海长堤尽头，北登沿海石阶通达+12m东崖酒廊，西望两艘三桅远洋大盖伦帆船。』",
		},
	]
